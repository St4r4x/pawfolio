-- What happens between two visits: a symptom, or anything worth telling the vet.
create table public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  noted_on date not null,
  noted_at time,
  -- 'vomiting', 'limping'… Not limited to a list here: the app has their names, and shows
  -- one it doesn't know as an observation.
  kind text not null,
  notes text,
  created_at timestamptz not null default now()
);

create index journal_entries_pet_id_idx on public.journal_entries (pet_id);

alter table public.journal_entries enable row level security;

-- Follows the pet, like every record.
create policy "journal_entries_household_all" on public.journal_entries
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.journal_entries to authenticated;

-- With photos, kept with the pet's documents. Versions of the app from before show them
-- there, without what they came with.
alter table public.documents
  drop constraint documents_source_check,
  add constraint documents_source_check
    check (source in ('vaccination', 'treatment', 'vet_visit', 'journal'));
