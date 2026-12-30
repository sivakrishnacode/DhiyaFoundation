-- Registration details belong to the customer, not to one of their entries.
alter table public.customers
  add column registration_name_1 text not null default '' check (char_length(registration_name_1) <= 100),
  add column registration_name_2 text not null default '' check (char_length(registration_name_2) <= 100);
grant update (registration_name_1, registration_name_2) on public.customers to authenticated;

-- Move what was already saved on entries. Triggers are off so this is not shown as an edit.
alter table public.customers disable trigger user;
update public.customers c
   set registration_name_1 = t.registration_name_1, registration_name_2 = t.registration_name_2
  from (select distinct on (customer_id) customer_id, registration_name_1, registration_name_2
          from public.transactions
         where deleted_at is null and registration_name_1 || registration_name_2 <> ''
         order by customer_id, updated_at desc, id) t
 where t.customer_id = c.id;
alter table public.customers enable trigger user;

alter table public.attachments disable trigger user;
alter table public.attachments drop constraint attachments_kind_entry;
drop index public.attachments_registration_key;
-- A customer has one registration photo. The newest stays; any others become register value photos.
update public.attachments a set kind = 'register_value'
 where a.kind = 'registration'
   and exists (select 1 from public.attachments b
                where b.customer_id = a.customer_id and b.kind = 'registration' and (b.created_at, b.id) > (a.created_at, a.id));
update public.attachments set transaction_id = null where kind <> 'file';
alter table public.attachments enable trigger user;
create unique index attachments_registration_key on public.attachments (customer_id) where kind = 'registration';

-- The same view with the two names added at the end.
create or replace view public.customer_balances with (security_invoker = true) as
select c.id, c.code, c.name, c.mobile, c.address, c.email, c.is_active, c.search_text,
       c.created_at, c.updated_at,
       s.total_credit, s.total_debit, s.total_received,
       s.total_debit - s.total_credit as balance,
       s.last_transaction_at,
       c.description, c.added_on, c.registration_name_1, c.registration_name_2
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
