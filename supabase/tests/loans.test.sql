begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{}'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{}');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into public.customers (name, mobile) values ('Ravi', '9876543210');
create temp table ids as select id as ravi from public.customers;
insert into public.transactions (customer_id, type, amount, notes, occurred_at, request_id)
  select ravi, 'debit', 10, 'Fee', '2026-11-01T00:00:00Z', '10000000-0000-0000-0000-000000000001' from ids;
insert into public.transactions (customer_id, type, amount, notes, occurred_at, request_id)
  select ravi, 'debit', 1500000, 'Branch - Test Branch Loan A\c No- 10000000002 RLMS ID -500000000000002', '2026-11-12T00:00:00Z', '10000000-0000-0000-0000-000000000002' from ids;
insert into public.transactions (customer_id, type, amount, occurred_at, request_id)
  select ravi, 'credit', 500000, '2026-11-16T00:00:00Z', '10000000-0000-0000-0000-000000000003' from ids;

insert into public.customers (name, mobile) values ('No loan yet', '9876543211');
select is((select count(*) from public.loan_bill(now() - interval '1 day', now() + interval '1 day')), 1::bigint, 'customers without a loan are left out');
select is((select loan_amount from public.loan_bill(now() - interval '1 day', now() + interval '1 day')), 1500000::numeric, 'the entry with loan details is the loan');
select is((select sanctioned_at from public.loan_bill(now() - interval '1 day', now() + interval '1 day')), '2026-11-12T00:00:00Z'::timestamptz, 'sanction date');
select is((select disbursed_at from public.loan_bill(now() - interval '1 day', now() + interval '1 day')), '2026-11-16T00:00:00Z'::timestamptz, 'first credit is the disbursement');
select is((select count(*) from public.loan_bill(now() - interval '3 days', now() - interval '1 day')), 0::bigint, 'other months are left out');

select lives_ok($$update public.transactions set registration_name_1 = 'Anbu', registration_name_2 = 'Meena' where amount = 1500000$$, 'registration names are saved');
select is((select registration_name_2 from public.ledger_entries where amount = 1500000), 'Meena', 'registration names are listed');
select lives_ok($$insert into public.attachments (customer_id, transaction_id, kind, name, mime_type, size_bytes) select customer_id, id, 'registration', 'r.jpg', 'image/jpeg', 1 from public.transactions where amount = 1500000$$, 'one registration photo');
select throws_ok($$insert into public.attachments (customer_id, transaction_id, kind, name, mime_type, size_bytes) select customer_id, id, 'registration', 'r2.jpg', 'image/jpeg', 1 from public.transactions where amount = 1500000$$, '23505', null, 'a second registration photo is refused');
select lives_ok($$insert into public.attachments (customer_id, transaction_id, kind, name, mime_type, size_bytes) select customer_id, id, 'register_value', n, 'image/jpeg', 1 from public.transactions, (values ('1.jpg'), ('2.jpg')) v(n) where amount = 1500000$$, 'many register value photos');

select lives_ok($$insert into public.follow_up_loans (customer_name, project_name, loan_amount, bank) values ('Kumar', 'Green Park', 4500000, 'SBI')$$, 'follow-up loan is added');
select throws_ok($$insert into public.follow_up_loans (customer_name, loan_amount) values ('Kumar', 0)$$, '23514', null, 'zero loan amount rejected');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.follow_up_loans), 0::bigint, 'other account sees no follow-up loans');
select is((select count(*) from public.loan_bill(now() - interval '1 day', now() + interval '1 day')), 0::bigint, 'other account gets an empty bill');

set local role anon;
select throws_ok($$select * from public.follow_up_loans$$, '42501', null, 'signed-out users have no access');
select * from finish();
rollback;
