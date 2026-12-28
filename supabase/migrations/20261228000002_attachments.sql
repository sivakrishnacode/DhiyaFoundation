-- Photos and PDFs kept with a customer. The file is in the private 'attachments'
-- bucket at <owner_id>/<customer_id>/<attachment id>; this table holds its details.

create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  customer_id uuid not null,
  name text not null check (char_length(btrim(name)) between 1 and 200),
  mime_type text not null
    check (mime_type in ('image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf')),
  size_bytes integer not null check (size_bytes between 1 and 10485760),
  created_at timestamptz not null default now(),
  foreign key (customer_id, owner_id) references public.customers (id, owner_id) on delete cascade
);
create index attachments_customer_idx on public.attachments (customer_id, created_at desc);
create index attachments_owner_idx on public.attachments (owner_id);

create trigger attachments_check before insert on public.attachments
  for each row execute function public.check_child_row();

alter table public.attachments enable row level security;
create policy own_read on public.attachments for select to authenticated using (owner_id = (select auth.uid()));
create policy own_insert on public.attachments for insert to authenticated with check (owner_id = (select auth.uid()));
create policy own_delete on public.attachments for delete to authenticated using (owner_id = (select auth.uid()));

revoke all on public.attachments from anon, authenticated;
grant select, delete on public.attachments to authenticated;
grant insert (id, customer_id, name, mime_type, size_bytes) on public.attachments to authenticated;

-- ----------------------------------------------------------------- storage
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('attachments', 'attachments', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf']);

-- The first folder is the account id, so an account reaches only its own files.
create policy attachments_own_read on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy attachments_own_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy attachments_own_delete on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
