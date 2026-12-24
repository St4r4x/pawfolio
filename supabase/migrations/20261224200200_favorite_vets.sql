-- The clinics an owner goes to. place_id is the id of the search result it was
-- added from. Everything else is copied, so that the phone number, which public
-- sources often lack, can be filled in by hand.
create table public.favorite_vets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  place_id text not null,
  name text not null,
  address text,
  phone text,
  latitude double precision not null,
  longitude double precision not null,
  created_at timestamptz not null default now(),
  unique (owner_id, place_id)
);

alter table public.favorite_vets enable row level security;

create policy "favorite_vets_owner_all" on public.favorite_vets
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

grant select, insert, update, delete on public.favorite_vets to authenticated;

alter table public.vet_visits
  add column vet_id uuid references public.favorite_vets (id) on delete set null;
