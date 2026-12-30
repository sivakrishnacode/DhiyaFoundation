begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{}'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{}');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.customers (name, mobile) values ('Today', '9876543210');
select is((select added_on from public.customer_balances), (now() at time zone 'Asia/Kolkata')::date, 'a customer belongs to today unless a date is chosen');
select lives_ok($$update public.customers set added_on = '2026-10-31'$$, 'the date can be changed');
insert into public.transactions (customer_id, type, amount, request_id) select id, 'debit', 100, gen_random_uuid() from public.customers;
select is((select count(*) from public.loan_bill('2026-09-30T18:30:00Z', '2026-10-31T18:30:00Z')), 1::bigint, 'the bill of the chosen month has the customer');
select is((select count(*) from public.loan_bill('2026-10-31T18:30:00Z', now() + interval '2 days')), 0::bigint, 'later months do not');

select lives_ok($$insert into public.sanctions (sanctioned_on, reference, applicant, co_applicant, registration_name, flat, sanction_amount, disbursement_amount) values ('2026-12-01', 'HLC', 'Ravi', 'Meena', 'Meena', 'A-1', 5000000, null)$$, 'a sanction is added before it is disbursed');
select throws_ok($$insert into public.sanctions (sanctioned_on, applicant, sanction_amount) values ('2026-12-01', ' ', 1)$$, '23514', null, 'an applicant is needed');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.sanctions), 0::bigint, 'other account sees no sanctions');
set local role anon;
select throws_ok($$select * from public.sanctions$$, '42501', null, 'signed-out users have no access');
select * from finish();
rollback;
