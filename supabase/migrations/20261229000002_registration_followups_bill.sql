-- Registration details on loan entries, follow-up loans, and the monthly loan bill.

-- ------------------------------------------------------------ registration
alter table public.transactions
  add column registration_name_1 text not null default '' check (char_length(registration_name_1) <= 100),
  add column registration_name_2 text not null default '' check (char_length(registration_name_2) <= 100);
grant update (registration_name_1, registration_name_2) on public.transactions to authenticated;

-- The same view with the two names added at the end.
create or replace view public.ledger_entries with (security_invoker = true) as
select t.id, t.customer_id, t.type, t.source, t.amount, t.occurred_at, t.payment_mode,
       t.reference, t.notes, t.created_at, t.updated_at,
       sum(case when t.type = 'debit' then t.amount else -t.amount end) over (
         partition by t.customer_id order by t.occurred_at, t.created_at, t.id
         rows unbounded preceding
       ) as running_balance,
       t.registration_name_1, t.registration_name_2
from public.transactions t
where t.deleted_at is null;

-- 'registration' is the one registration photo; 'register_value' photos can be many.
alter table public.attachments
  add column kind text not null default 'file' check (kind in ('file', 'registration', 'register_value')),
  add constraint attachments_kind_entry check (kind = 'file' or transaction_id is not null);
create unique index attachments_registration_key on public.attachments (transaction_id) where kind = 'registration';
grant insert (kind) on public.attachments to authenticated;

-- --------------------------------------------------------- follow-up loans
-- Loans still being worked on. They are separate from customers and the ledger.
create table public.follow_up_loans (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  customer_name text not null check (char_length(btrim(customer_name)) between 1 and 100),
  project_name text not null default '' check (char_length(project_name) <= 150),
  loan_amount numeric(14, 2) not null check (loan_amount > 0),
  bank text not null default '' check (char_length(bank) <= 100),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index follow_up_loans_owner_idx on public.follow_up_loans (owner_id, created_at desc);
create trigger follow_up_loans_touch before update on public.follow_up_loans
  for each row execute function public.touch_updated_at();

alter table public.follow_up_loans enable row level security;
create policy own_read on public.follow_up_loans for select to authenticated using (owner_id = (select auth.uid()));
create policy own_insert on public.follow_up_loans for insert to authenticated with check (owner_id = (select auth.uid()));
create policy own_update on public.follow_up_loans for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy own_delete on public.follow_up_loans for delete to authenticated using (owner_id = (select auth.uid()));
revoke all on public.follow_up_loans from anon, authenticated;
grant select, delete on public.follow_up_loans to authenticated;
grant insert (customer_name, project_name, loan_amount, bank),
      update (customer_name, project_name, loan_amount, bank) on public.follow_up_loans to authenticated;
alter publication supabase_realtime add table public.follow_up_loans;

-- -------------------------------------------------------------- loan bill
-- One row per customer added in the period who has a loan. The loan is the debit entry that names
-- an RLMS or account number, or else the first debit. The first credit is the
-- first disbursement.
create function public.loan_bill(p_from timestamptz, p_to timestamptz)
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
   where c.deleted_at is null and c.created_at >= p_from and c.created_at < p_to
   order by c.created_at, c.id;
$$;
revoke execute on function public.loan_bill(timestamptz, timestamptz) from public, anon, authenticated;
grant execute on function public.loan_bill(timestamptz, timestamptz) to authenticated;
