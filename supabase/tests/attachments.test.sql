begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{}'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{}');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
insert into public.customers (name, mobile) values ('Ravi', '9876543210');
create temp table ids as select id as ravi from public.customers;

select lives_ok($$insert into public.attachments (customer_id, name, mime_type, size_bytes) select ravi, 'bill.pdf', 'application/pdf', 100 from ids$$, 'owner adds a file');
select throws_ok($$insert into public.attachments (customer_id, name, mime_type, size_bytes) select ravi, 'x.exe', 'application/x-msdownload', 100 from ids$$, '23514', null, 'other file types rejected');
select throws_ok($$insert into public.attachments (customer_id, name, mime_type, size_bytes) select ravi, 'big.pdf', 'application/pdf', 10485761 from ids$$, '23514', null, 'over 10 MB rejected');

insert into public.customers (name, mobile, description) values ('Meena', '9876543211', 'Rice shop');
select is((select description from public.customer_balances where name = 'Meena'), 'Rice shop', 'description is saved and listed');
select is((select description from public.customer_balances where name = 'Ravi'), '', 'description is optional');
insert into public.transactions (customer_id, type, amount, request_id) select ravi, 'debit', 5, '10000000-0000-0000-0000-000000000001' from ids;
select lives_ok($$insert into public.attachments (customer_id, transaction_id, name, mime_type, size_bytes) select t.customer_id, t.id, 'entry.jpg', 'image/jpeg', 100 from public.transactions t$$, 'a file can belong to an entry');
select throws_ok($$insert into public.attachments (customer_id, transaction_id, name, mime_type, size_bytes) select (select id from public.customers where name = 'Meena'), t.id, 'x.jpg', 'image/jpeg', 100 from public.transactions t$$, '23503', null, 'the entry must be of the same customer');
select lives_ok($$insert into storage.objects (bucket_id, name) values ('attachments', '00000000-0000-0000-0000-00000000000a/c/f')$$, 'owner uploads to own folder');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('attachments', '00000000-0000-0000-0000-00000000000b/c/f')$$, '42501', null, 'cannot upload to another folder');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.attachments), 0::bigint, 'other account sees no details');
select is((select count(*) from storage.objects where bucket_id = 'attachments'), 0::bigint, 'other account sees no files');
select throws_ok($$insert into public.attachments (customer_id, name, mime_type, size_bytes) select ravi, 'a.pdf', 'application/pdf', 1 from ids$$, 'P0001', null, 'cannot attach to another account''s customer');

set local role anon;
select throws_ok($$select * from public.attachments$$, '42501', null, 'signed-out users have no access');

select * from finish();
rollback;
