begin;
create extension if not exists pgtap with schema extensions;
select plan(34);

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{"business_name":"Alpha"}'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{}');
select is((select business_name from public.profiles where id = '00000000-0000-0000-0000-00000000000a'), 'Alpha', 'signup creates profile');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.customers (name, mobile) values ('Ravi', '9876543210'), ('Meena', '9876543211');
select is((select code from public.customers where name = 'Ravi'), 'CUS-0001', 'first code');
select is((select code from public.customers where name = 'Meena'), 'CUS-0002', 'second code');
select throws_ok($$insert into public.customers (name, mobile) values ('Dup', '9876543210')$$, '23505', null, 'duplicate mobile rejected');
select throws_ok($$insert into public.customers (name, mobile) values ('Bad', '12')$$, '23514', null, 'invalid mobile rejected');
select throws_ok($$insert into public.customers (name, mobile, owner_id) values ('X', '9876543299', '00000000-0000-0000-0000-00000000000b')$$, '42501', null, 'cannot set owner');

create temp table ids as select id as ravi from public.customers where name = 'Ravi';

insert into public.transactions (customer_id, type, amount, occurred_at, request_id)
  select ravi, 'debit', 1000.10, now() - interval '3 days', '10000000-0000-0000-0000-000000000001' from ids;
insert into public.transactions (customer_id, type, source, amount, occurred_at, payment_mode, reference, request_id)
  select ravi, 'credit', 'payment', 400.05, now() - interval '1 day', 'upi', 'UTR1', '10000000-0000-0000-0000-000000000002' from ids;
-- back-dated entry added last
insert into public.transactions (customer_id, type, amount, occurred_at, request_id)
  select ravi, 'debit', 50, now() - interval '2 days', '10000000-0000-0000-0000-000000000003' from ids;

select results_eq($$select running_balance from public.ledger_entries order by occurred_at$$,
  $$values (1000.10::numeric), (1050.10), (650.05)$$, 'running balance handles back-dated rows');
select results_eq($$select running_balance from public.ledger_entries where type = 'credit'$$,
  $$values (650.05::numeric)$$, 'running balance survives filtering');
select is((select balance from public.customer_balances where name = 'Ravi'), 650.05, 'customer balance');
select is((select total_received from public.customer_balances where name = 'Ravi'), 400.05, 'total received');
select is((select balance from public.customer_balances where name = 'Meena'), 0::numeric, 'no entries is zero');

select throws_ok($$insert into public.transactions (customer_id, type, amount, request_id) select ravi, 'debit', 5, '10000000-0000-0000-0000-000000000001' from ids$$, '23505', null, 'repeated request rejected');
select throws_ok($$insert into public.transactions (customer_id, type, source, amount, payment_mode, reference, request_id) select ravi, 'credit', 'payment', 5, 'upi', ' utr1 ', gen_random_uuid() from ids$$, '23505', null, 'repeated UTR rejected');
select throws_ok($$insert into public.transactions (customer_id, type, amount, request_id) select ravi, 'debit', 0, gen_random_uuid() from ids$$, '23514', null, 'zero amount rejected');
select throws_ok($$insert into public.transactions (customer_id, type, amount, request_id) select ravi, 'debit', -5, gen_random_uuid() from ids$$, '23514', null, 'negative amount rejected');
select throws_ok($$insert into public.transactions (customer_id, type, amount, occurred_at, request_id) select ravi, 'debit', 5, now() + interval '3 days', gen_random_uuid() from ids$$, 'P0001', null, 'future date rejected');
select throws_ok($$insert into public.transactions (customer_id, type, source, amount, payment_mode, request_id) select ravi, 'debit', 'payment', 5, 'cash', gen_random_uuid() from ids$$, '23514', null, 'payment must be credit');
select throws_ok($$update public.transactions set deleted_at = now()$$, '42501', null, 'cannot set deleted_at directly');

select is((public.customer_statement((select ravi from ids), now() - interval '60 hours', null) ->> 'opening_balance')::numeric, 1000.10, 'statement opening');
select is((public.customer_statement((select ravi from ids), now() - interval '60 hours', null) ->> 'closing_balance')::numeric, 650.05, 'statement closing');
select is(jsonb_array_length(public.customer_statement((select ravi from ids), now() - interval '60 hours', null) -> 'entries'), 2, 'statement range');
select is(jsonb_array_length(public.customer_statement((select id from public.customers where name = 'Meena')) -> 'entries'), 0, 'empty statement has no entries');

insert into public.reminders (customer_id, description, due_at) select ravi, 'Late', now() - interval '1 hour' from ids;
insert into public.reminders (customer_id, description, due_at) select ravi, 'Soon', now() + interval '1 day' from ids;
select results_eq($$select status from public.reminder_items order by due_at$$, $$values ('overdue'), ('pending')$$, 'reminder status');
update public.reminders set completed_at = now() where description = 'Late';
select is((select status from public.reminder_items where description = 'Late'), 'completed', 'completed status');

select is((public.dashboard_summary() ->> 'total_outstanding')::numeric, 650.05, 'dashboard outstanding');

update public.transactions set amount = 60 where amount = 50;
select is((select (new_data ->> 'amount')::numeric from public.audit_log where entity = 'transaction' and action = 'updated'), 60::numeric, 'audit records edit');
select public.delete_transaction((select id from public.transactions where amount = 60));
select is((select balance from public.customer_balances where name = 'Ravi'), 600.05, 'balance after delete');
select is((select count(*) from public.audit_log where entity = 'transaction' and action = 'deleted'), 1::bigint, 'audit records delete');

-- another account
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.customer_balances), 0::bigint, 'B cannot read A');
select throws_ok($$insert into public.transactions (customer_id, type, amount, request_id) select ravi, 'debit', 5, gen_random_uuid() from ids$$, 'P0001', null, 'B cannot write to A customer');
select throws_ok($$select public.delete_customer((select ravi from ids))$$, 'P0002', null, 'B cannot delete A customer');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select public.delete_customer((select ravi from ids));
select is((select count(*) from public.ledger_entries), 0::bigint, 'customer delete removes ledger');
select lives_ok($$insert into public.customers (name, mobile) values ('Ravi again', '9876543210')$$, 'mobile reusable after delete');

set local role anon;
select throws_ok($$select * from public.customers$$, '42501', null, 'anon has no access');
select * from finish();
rollback;
