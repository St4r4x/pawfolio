-- Prescriptions, test results and other papers, as photos or PDF files.
--
-- record_id points to the vaccination, treatment or visit named by source, but
-- is deliberately not a foreign key: a prescription outlives the record it came
-- with. Deleting that record leaves the document on the pet's Documents page,
-- and undoing the deletion, which restores the same id, links them again.
create table public.documents (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  source text check (source in ('vaccination', 'treatment', 'vet_visit')),
  record_id uuid,
  name text not null,
  path text not null,
  mime_type text not null,
  created_at timestamptz not null default now(),
  constraint documents_record_check check ((source is null) = (record_id is null))
);

create index documents_pet_id_idx on public.documents (pet_id);

alter table public.documents enable row level security;

create policy "documents_owner_all" on public.documents
  for all using (exists (select 1 from public.pets where pets.id = pet_id and pets.owner_id = auth.uid()))
  with check (exists (select 1 from public.pets where pets.id = pet_id and pets.owner_id = auth.uid()));

grant select, insert, update, delete on public.documents to authenticated;

-- Private, unlike pet-photos: files are only reachable by their owner, through
-- links that expire. Files are stored under <owner id>/<pet id>/.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'pet-documents', 'pet-documents', false, 10485760,
  array['image/jpeg', 'image/png', 'application/pdf']
)
on conflict (id) do nothing;

create policy "pet_documents_owner_all" on storage.objects
  for all to authenticated
  using (bucket_id = 'pet-documents' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'pet-documents' and (storage.foldername(name))[1] = auth.uid()::text);

-- "Fait" now accepts the new record's id, so that documents can be attached to
-- it before it is saved, and so that trying again after a lost answer doesn't
-- save it twice. Versions of the app that don't send one still get one.
create or replace function public.renew_vaccination(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.vaccinations
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.vaccinations (id, pet_id, name, date_administered, next_due_date, notes)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.name, r.date_administered, r.next_due_date, r.notes
  from jsonb_populate_record(null::public.vaccinations, renewed) r
  on conflict (id) do nothing;
$$;

create or replace function public.renew_treatment(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.treatments
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.treatments
    (id, pet_id, type, name, date_given, next_due_date, notes, reference)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.type, r.name, r.date_given, r.next_due_date, r.notes, r.reference
  from jsonb_populate_record(null::public.treatments, renewed) r
  on conflict (id) do nothing;
$$;
