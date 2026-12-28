-- Dhiya Ledger: schema, authorization, audit trail and shared ledger logic.
--
-- Sign convention, used by every client:
--   debit  = you gave   -> the customer owes you more
--   credit = you got    -> the customer owes you less
--   balance = total debit - total credit
--     > 0  the customer owes you (outstanding)
--     < 0  the customer has paid in advance
--
-- A payment is a credit row with source = 'payment'. There is no second payments
-- table, so a payment can never disagree with the ledger.

create extension if not exists pg_trgm with schema extensions;

create type public.txn_type as enum ('credit', 'debit');
create type public.txn_source as enum ('entry', 'payment');
create type public.payment_mode as enum ('cash', 'upi', 'bank_transfer', 'other');

-- ------------------------------------------------------------------ tables

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  business_name text not null default 'My Business'
    check (char_length(btrim(business_name)) between 1 and 80),
  phone text check (phone ~ '^\+?[0-9]{8,15}$'),
  customer_seq integer not null default 0,
  created_at timestamptz not null default now()
);

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  code text not null,
  name text not null check (char_length(btrim(name)) between 1 and 100),
  mobile text not null check (mobile ~ '^\+?[0-9]{8,15}$'),
  address text not null default '' check (char_length(address) <= 300),
  email text check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 254),
  is_active boolean not null default true,
  search_text text generated always as (lower(name || ' ' || mobile || ' ' || code)) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (owner_id, code),
  unique (id, owner_id)
);
create unique index customers_owner_mobile_key on public.customers (owner_id, mobile)
  where deleted_at is null;
create index customers_owner_created_idx on public.customers (owner_id, created_at desc)
  where deleted_at is null;
create index customers_search_idx on public.customers
  using gin (search_text extensions.gin_trgm_ops);

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  customer_id uuid not null,
  type public.txn_type not null,
  source public.txn_source not null default 'entry',
  amount numeric(14, 2) not null check (amount > 0),
  occurred_at timestamptz not null default now(),
  payment_mode public.payment_mode,
  reference text check (char_length(btrim(reference)) between 1 and 64),
  notes text not null default '' check (char_length(notes) <= 500),
  -- Generated once per form by the client. A retry or double tap repeats the key
  -- and is rejected by the unique constraint below.
  request_id uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (customer_id, owner_id) references public.customers (id, owner_id) on delete cascade,
  constraint transactions_request_key unique (owner_id, request_id),
  constraint payment_is_credit check (source = 'entry' or (type = 'credit' and payment_mode is not null))
);
create index transactions_customer_idx on public.transactions (customer_id, occurred_at, created_at, id)
  where deleted_at is null;
create index transactions_owner_idx on public.transactions (owner_id, occurred_at desc)
  where deleted_at is null;
-- The same UTR / reference cannot be recorded twice.
create unique index transactions_reference_key
  on public.transactions (owner_id, lower(btrim(reference)))
  where deleted_at is null and reference is not null;

create table public.reminders (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  customer_id uuid not null,
  description text not null check (char_length(btrim(description)) between 1 and 300),
  amount numeric(14, 2) check (amount > 0),
  due_at timestamptz not null,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (customer_id, owner_id) references public.customers (id, owner_id) on delete cascade
);
create index reminders_customer_idx on public.reminders (customer_id, due_at) where deleted_at is null;
create index reminders_owner_due_idx on public.reminders (owner_id, due_at)
  where deleted_at is null and completed_at is null;

create table public.audit_log (
  id bigint generated always as identity primary key,
  owner_id uuid not null references auth.users (id) on delete cascade,
  actor_id uuid,
  entity text not null,
  entity_id uuid not null,
  customer_id uuid not null,
  action text not null check (action in ('created', 'updated', 'deleted')),
  old_data jsonb,
  new_data jsonb,
  created_at timestamptz not null default now()
);
create index audit_customer_idx on public.audit_log (customer_id, id desc);
create index audit_entity_idx on public.audit_log (entity_id, id desc);
create index audit_owner_idx on public.audit_log (owner_id);

-- ---------------------------------------------------------------- triggers

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, business_name)
  values (new.id, coalesce(nullif(left(btrim(new.raw_user_meta_data ->> 'business_name'), 80), ''), 'My Business'));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;
create trigger customers_touch before update on public.customers
  for each row execute function public.touch_updated_at();
create trigger transactions_touch before update on public.transactions
  for each row execute function public.touch_updated_at();
create trigger reminders_touch before update on public.reminders
  for each row execute function public.touch_updated_at();

-- The row lock on profiles makes numbering safe when two devices add at once.
create function public.assign_customer_code() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  update public.profiles set customer_seq = customer_seq + 1
   where id = new.owner_id returning customer_seq into n;
  if n is null then
    raise exception 'Account profile not found' using errcode = 'P0001';
  end if;
  new.code := 'CUS-' || lpad(n::text, greatest(4, length(n::text)), '0');
  return new;
end $$;
create trigger customers_code before insert on public.customers
  for each row execute function public.assign_customer_code();

create function public.check_child_row() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    -- Lock the customer so a concurrent delete cannot strand this row.
    perform 1 from public.customers c
      where c.id = new.customer_id and c.owner_id = new.owner_id and c.deleted_at is null
      for share;
    if not found then
      raise exception 'Customer not found or deleted' using errcode = 'P0001';
    end if;
  end if;
  if tg_table_name = 'transactions' then
    if new.occurred_at > now() + interval '1 day' then
      raise exception 'Transaction date cannot be in the future' using errcode = 'P0001';
    end if;
  end if;
  return new;
end $$;
create trigger transactions_check before insert or update on public.transactions
  for each row execute function public.check_child_row();
create trigger reminders_check before insert or update on public.reminders
  for each row execute function public.check_child_row();

create function public.write_audit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  o jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) - 'updated_at' - 'search_text' end;
  n jsonb := to_jsonb(new) - 'updated_at' - 'search_text';
  act text := 'created';
begin
  if tg_op = 'UPDATE' then
    if o = n then return null; end if;
    act := case when old.deleted_at is null and new.deleted_at is not null then 'deleted' else 'updated' end;
  end if;
  insert into public.audit_log (owner_id, actor_id, entity, entity_id, customer_id, action, old_data, new_data)
  values (new.owner_id, auth.uid(), tg_argv[0], new.id,
          case when tg_argv[0] = 'customer' then new.id else (n ->> 'customer_id')::uuid end,
          act, o, n);
  return null;
end $$;
create trigger customers_audit after insert or update on public.customers
  for each row execute function public.write_audit('customer');
create trigger transactions_audit after insert or update on public.transactions
  for each row execute function public.write_audit('transaction');
create trigger reminders_audit after insert or update on public.reminders
  for each row execute function public.write_audit('reminder');

-- ----------------------------------------------------------- authorization
-- Row policies limit every account to its own rows. Column grants stop a client
-- from changing ownership, customer codes, sources or deletion markers.

alter table public.profiles enable row level security;
alter table public.customers enable row level security;
alter table public.transactions enable row level security;
alter table public.reminders enable row level security;
alter table public.audit_log enable row level security;

create policy own_read on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy own_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy own_read on public.audit_log for select to authenticated using (owner_id = (select auth.uid()));

do $$
declare t text;
begin
  foreach t in array array['customers', 'transactions', 'reminders'] loop
    execute format('create policy own_read on public.%I for select to authenticated using (owner_id = (select auth.uid()))', t);
    execute format('create policy own_insert on public.%I for insert to authenticated with check (owner_id = (select auth.uid()))', t);
    execute format('create policy own_update on public.%I for update to authenticated using (owner_id = (select auth.uid()) and deleted_at is null) with check (owner_id = (select auth.uid()))', t);
  end loop;
end $$;

revoke all on public.profiles, public.customers, public.transactions, public.reminders, public.audit_log
  from anon, authenticated;
grant select on public.profiles, public.customers, public.transactions, public.reminders, public.audit_log
  to authenticated;
grant update (business_name, phone) on public.profiles to authenticated;
grant insert (name, mobile, address, email, is_active),
      update (name, mobile, address, email, is_active) on public.customers to authenticated;
grant insert (customer_id, type, source, amount, occurred_at, payment_mode, reference, notes, request_id),
      update (type, amount, occurred_at, payment_mode, reference, notes) on public.transactions to authenticated;
grant insert (customer_id, description, amount, due_at),
      update (description, amount, due_at, completed_at) on public.reminders to authenticated;

-- ------------------------------------------------------------------- views

-- The window runs over the customer's whole ledger before any outer filter, so
-- the running balance stays right when a client filters by date or type.
create view public.ledger_entries with (security_invoker = true) as
select t.id, t.customer_id, t.type, t.source, t.amount, t.occurred_at, t.payment_mode,
       t.reference, t.notes, t.created_at, t.updated_at,
       sum(case when t.type = 'debit' then t.amount else -t.amount end) over (
         partition by t.customer_id order by t.occurred_at, t.created_at, t.id
         rows unbounded preceding
       ) as running_balance
from public.transactions t
where t.deleted_at is null;

create view public.customer_balances with (security_invoker = true) as
select c.id, c.code, c.name, c.mobile, c.address, c.email, c.is_active, c.search_text,
       c.created_at, c.updated_at,
       s.total_credit, s.total_debit, s.total_received,
       s.total_debit - s.total_credit as balance,
       s.last_transaction_at
from public.customers c
cross join lateral (
  select coalesce(sum(t.amount) filter (where t.type = 'credit'), 0) as total_credit,
         coalesce(sum(t.amount) filter (where t.type = 'debit'), 0) as total_debit,
         coalesce(sum(t.amount) filter (where t.source = 'payment'), 0) as total_received,
         max(t.occurred_at) as last_transaction_at
  from public.transactions t
  where t.customer_id = c.id and t.deleted_at is null
) s
where c.deleted_at is null;

create view public.reminder_items with (security_invoker = true) as
select r.id, r.customer_id, c.name as customer_name, c.mobile as customer_mobile,
       r.description, r.amount, r.due_at, r.completed_at, r.created_at,
       case when r.completed_at is not null then 'completed'
            when r.due_at < now() then 'overdue'
            else 'pending' end as status
from public.reminders r
join public.customers c on c.id = r.customer_id
where r.deleted_at is null and c.deleted_at is null;

grant select on public.ledger_entries, public.customer_balances, public.reminder_items to authenticated;

-- --------------------------------------------------------------- functions

create function public.dashboard_summary() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'total_customers', count(*),
    'active_customers', count(*) filter (where b.is_active),
    'total_credit', coalesce(sum(b.total_credit), 0),
    'total_debit', coalesce(sum(b.total_debit), 0),
    'total_outstanding', coalesce(sum(b.balance) filter (where b.balance > 0), 0),
    'total_advance', coalesce(-sum(b.balance) filter (where b.balance < 0), 0),
    'payments_received', coalesce(sum(b.total_received), 0),
    'pending_customers', count(*) filter (where b.balance > 0),
    'upcoming_reminders', (select count(*) from public.reminder_items r where r.status = 'pending'),
    'overdue_reminders', (select count(*) from public.reminder_items r where r.status = 'overdue')
  )
  from public.customer_balances b;
$$;

-- One statement for screens, PDF and mobile. p_from is inclusive, p_to is
-- exclusive; either may be null for an open range.
create function public.customer_statement(
  p_customer_id uuid, p_from timestamptz default null, p_to timestamptz default null
) returns jsonb
language plpgsql stable security invoker set search_path = '' as $$
declare
  cust jsonb;
  opening numeric;
  result jsonb;
begin
  select to_jsonb(b) - 'search_text' into cust from public.customer_balances b where b.id = p_customer_id;
  if cust is null then
    raise exception 'Customer not found' using errcode = 'P0002';
  end if;
  select coalesce(sum(case when t.type = 'debit' then t.amount else -t.amount end), 0) into opening
    from public.transactions t
   where t.customer_id = p_customer_id and t.deleted_at is null
     and p_from is not null and t.occurred_at < p_from;
  select jsonb_build_object(
      'customer', cust,
      'business', (select jsonb_build_object('name', p.business_name, 'phone', p.phone)
                     from public.profiles p where p.id = auth.uid()),
      'from', p_from, 'to', p_to,
      'opening_balance', opening,
      'total_debit', coalesce(sum(e.amount) filter (where e.type = 'debit'), 0),
      'total_credit', coalesce(sum(e.amount) filter (where e.type = 'credit'), 0),
      'total_received', coalesce(sum(e.amount) filter (where e.source = 'payment'), 0),
      'closing_balance', opening + coalesce(sum(case when e.type = 'debit' then e.amount else -e.amount end), 0),
      'entries', coalesce(jsonb_agg(to_jsonb(e) order by e.occurred_at, e.created_at, e.id)
                          filter (where e.id is not null), '[]'::jsonb))
    into result
    from public.ledger_entries e
   where e.customer_id = p_customer_id
     and (p_from is null or e.occurred_at >= p_from)
     and (p_to is null or e.occurred_at < p_to);
  return result;
end $$;

-- Deletes are soft so the audit history stays complete. They run as definer
-- because clients have no grant on deleted_at; each checks ownership itself.
create function public.delete_transaction(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.transactions set deleted_at = now()
   where id = p_id and owner_id = auth.uid() and deleted_at is null;
  if not found then raise exception 'Transaction not found' using errcode = 'P0002'; end if;
end $$;

create function public.delete_reminder(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.reminders set deleted_at = now()
   where id = p_id and owner_id = auth.uid() and deleted_at is null;
  if not found then raise exception 'Reminder not found' using errcode = 'P0002'; end if;
end $$;

create function public.delete_customer(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.customers set deleted_at = now()
   where id = p_id and owner_id = auth.uid() and deleted_at is null;
  if not found then raise exception 'Customer not found' using errcode = 'P0002'; end if;
  update public.transactions set deleted_at = now() where customer_id = p_id and deleted_at is null;
  update public.reminders set deleted_at = now() where customer_id = p_id and deleted_at is null;
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.dashboard_summary(),
  public.customer_statement(uuid, timestamptz, timestamptz),
  public.delete_transaction(uuid), public.delete_reminder(uuid), public.delete_customer(uuid)
  to authenticated;

-- ---------------------------------------------------------------- realtime
alter publication supabase_realtime add table public.customers, public.transactions, public.reminders;
