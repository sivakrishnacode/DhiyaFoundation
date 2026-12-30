-- The date a customer belongs to, chosen in the form, and a list of loan sanctions.

-- -------------------------------------------------------------- added_on
alter table public.customers
  add column added_on date not null default (now() at time zone 'Asia/Kolkata')::date;
grant insert (added_on), update (added_on) on public.customers to authenticated;

-- Existing customers: the day they were saved, or their first entry if that is earlier.
-- Triggers are off so this does not appear as an edit in anyone's history.
alter table public.customers disable trigger user;
update public.customers c
   set added_on = least((c.created_at at time zone 'Asia/Kolkata')::date,
                        (select min(t.occurred_at at time zone 'Asia/Kolkata')::date from public.transactions t
                          where t.customer_id = c.id and t.deleted_at is null));
alter table public.customers enable trigger user;
create index customers_owner_added_idx on public.customers (owner_id, added_on desc) where deleted_at is null;

-- The same view with added_on added at the end.
create or replace view public.customer_balances with (security_invoker = true) as
select c.id, c.code, c.name, c.mobile, c.address, c.email, c.is_active, c.search_text,
       c.created_at, c.updated_at,
       s.total_credit, s.total_debit, s.total_received,
       s.total_debit - s.total_credit as balance,
       s.last_transaction_at,
       c.description, c.added_on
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

-- The bill follows the same date as the customer list.
create or replace function public.loan_bill(p_from timestamptz, p_to timestamptz)
returns table (customer_name text, details text, loan_amount numeric, sanctioned_at timestamptz, disbursed_at timestamptz)
language sql stable security invoker set search_path = '' as $$
  select c.name, d.notes || E'\n' || c.description, d.amount, d.occurred_at,
         (select min(t.occurred_at) from public.transactions t
           where t.customer_id = c.id and t.deleted_at is null and t.type = 'credit')
    from public.customers c
    cross join lateral (
      select t.amount, t.notes, t.occurred_at from public.transactions t
       where t.customer_id = c.id and t.deleted_at is null and t.type = 'debit'
       order by (t.notes ~* '(rlms|\mlos\M|a\W?c\W*no)') desc, t.occurred_at, t.created_at, t.id
       limit 1
    ) d
   where c.deleted_at is null
     and c.added_on >= (p_from at time zone 'Asia/Kolkata')::date
     and c.added_on < (p_to at time zone 'Asia/Kolkata')::date
   order by c.added_on, c.created_at, c.id;
$$;

-- -------------------------------------------------------------- sanctions
-- Sanctioned loans. They are separate from customers and the ledger.
create table public.sanctions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  sanctioned_on date not null,
  reference text not null default '' check (char_length(reference) <= 100),
  applicant text not null check (char_length(btrim(applicant)) between 1 and 100),
  co_applicant text not null default '' check (char_length(co_applicant) <= 100),
  registration_name text not null default '' check (char_length(registration_name) <= 100),
  flat text not null default '' check (char_length(flat) <= 100),
  sanction_amount numeric(14, 2) not null check (sanction_amount > 0),
  disbursement_amount numeric(14, 2) check (disbursement_amount > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index sanctions_owner_idx on public.sanctions (owner_id, sanctioned_on desc);
create trigger sanctions_touch before update on public.sanctions
  for each row execute function public.touch_updated_at();

alter table public.sanctions enable row level security;
create policy own_read on public.sanctions for select to authenticated using (owner_id = (select auth.uid()));
create policy own_insert on public.sanctions for insert to authenticated with check (owner_id = (select auth.uid()));
create policy own_update on public.sanctions for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy own_delete on public.sanctions for delete to authenticated using (owner_id = (select auth.uid()));
revoke all on public.sanctions from anon, authenticated;
grant select, delete on public.sanctions to authenticated;
grant insert (sanctioned_on, reference, applicant, co_applicant, registration_name, flat, sanction_amount, disbursement_amount),
      update (sanctioned_on, reference, applicant, co_applicant, registration_name, flat, sanction_amount, disbursement_amount)
  on public.sanctions to authenticated;
alter publication supabase_realtime add table public.sanctions;
