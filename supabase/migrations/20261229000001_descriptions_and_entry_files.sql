-- Customers get a description. Address and email stay in the table so nothing saved
-- is lost, but the apps no longer ask for them. A file can belong to one ledger entry.

alter table public.customers add column description text not null default ''
  check (char_length(description) <= 500);
grant insert (description), update (description) on public.customers to authenticated;

-- The same view with description added at the end.
create or replace view public.customer_balances with (security_invoker = true) as
select c.id, c.code, c.name, c.mobile, c.address, c.email, c.is_active, c.search_text,
       c.created_at, c.updated_at,
       s.total_credit, s.total_debit, s.total_received,
       s.total_debit - s.total_credit as balance,
       s.last_transaction_at,
       c.description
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

-- The key includes customer and owner, so a file cannot point at someone else's entry.
alter table public.transactions add constraint transactions_scope_key unique (id, customer_id, owner_id);
alter table public.attachments
  add column transaction_id uuid,
  add constraint attachments_transaction_fkey foreign key (transaction_id, customer_id, owner_id)
    references public.transactions (id, customer_id, owner_id) on delete cascade;
create index attachments_transaction_idx on public.attachments (transaction_id) where transaction_id is not null;
grant insert (transaction_id) on public.attachments to authenticated;
