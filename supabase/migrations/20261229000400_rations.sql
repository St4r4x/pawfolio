-- What a dog or a cat eats, to work out how much of it to give. The amount isn't kept: it
-- follows the pet's weight and age.
create table public.rations (
  pet_id uuid primary key references public.pets (id) on delete cascade,
  food text not null check (food in ('dry', 'wet', 'both')),
  food_name text,
  -- For 100 g. Null when it isn't known: the app then goes by an average.
  dry_kcal smallint check (dry_kcal between 200 and 600),
  wet_kcal smallint check (wet_kcal between 30 and 250),
  -- With both, so much wet food a day, and the rest dry.
  wet_grams smallint check (wet_grams between 5 and 3000),
  -- Null for a young one, whose growth matters more.
  activity text check (activity in ('calm', 'normal', 'active')),
  meals smallint not null check (meals between 1 and 6),
  -- In percent: what experience says of the calculation, for this pet.
  adjustment smallint not null default 0 check (adjustment between -50 and 50),
  created_at timestamptz not null default now(),
  check ((food = 'both') = (wet_grams is not null))
);

alter table public.rations enable row level security;

-- Follows the pet, like every record.
create policy "rations_household_all" on public.rations
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.rations to authenticated;
