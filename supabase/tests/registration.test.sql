begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '{}'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '{}');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
insert into public.customers (name, mobile) values ('Ravi', '9876543210');

select lives_ok($$update public.customers set registration_name_1 = 'Anbu', registration_name_2 = 'Meena'$$, 'names are saved on the customer');
select is((select registration_name_2 from public.customer_balances), 'Meena', 'names are listed');
select lives_ok($$insert into public.attachments (customer_id, kind, name, mime_type, size_bytes) select id, 'registration', 'r.jpg', 'image/jpeg', 1 from public.customers$$, 'one registration photo');
select throws_ok($$insert into public.attachments (customer_id, kind, name, mime_type, size_bytes) select id, 'registration', 'r2.jpg', 'image/jpeg', 1 from public.customers$$, '23505', null, 'a second one is refused');
select lives_ok($$insert into public.attachments (customer_id, kind, name, mime_type, size_bytes) select id, 'register_value', n, 'image/jpeg', 1 from public.customers, (values ('1.jpg'), ('2.jpg')) v(n)$$, 'many register value photos');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
update public.customers set registration_name_1 = 'X';
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select is((select registration_name_1 from public.customers), 'Anbu', 'another account cannot change them');
select * from finish();
rollback;
