-- What a pet costs. Visits already have a price, and treatments since the last migration.
alter table public.vaccinations
  add column price numeric(8, 2) check (price >= 0);

-- Same as before, with the new column.
create or replace function public.renew_vaccination(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.vaccinations
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.vaccinations
    (id, pet_id, name, date_administered, next_due_date, notes, vet_id, price)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.name, r.date_administered, r.next_due_date, r.notes, r.vet_id, r.price
  from jsonb_populate_record(null::public.vaccinations, renewed) r
  on conflict (id) do nothing;
$$;

-- Everything else: food, insurance, grooming…
create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  spent_on date not null,
  -- 'food', 'grooming'… Not limited to a list here: the app has their names, and shows one
  -- it doesn't know among the others.
  kind text not null,
  -- "Croquettes 12 kg"
  label text,
  price numeric(8, 2) not null check (price >= 0),
  created_at timestamptz not null default now()
);

create index expenses_pet_id_idx on public.expenses (pet_id);

alter table public.expenses enable row level security;

-- Follows the pet, like every record.
create policy "expenses_household_all" on public.expenses
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.expenses to authenticated;
