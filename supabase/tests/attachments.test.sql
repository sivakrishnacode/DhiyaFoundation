begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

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
