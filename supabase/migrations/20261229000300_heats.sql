-- When a female that isn't neutered was in heat, to know when it may be again.
create table public.heats (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  started_on date not null,
  -- Null while it goes on, or when nobody noted it.
  ended_on date,
  notes text,
  created_at timestamptz not null default now(),
  check (ended_on >= started_on)
);

create index heats_pet_id_idx on public.heats (pet_id);

alter table public.heats enable row level security;

-- Follows the pet, like every record.
create policy "heats_household_all" on public.heats
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.heats to authenticated;
