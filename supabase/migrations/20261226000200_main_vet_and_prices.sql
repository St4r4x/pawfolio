-- What a visit cost, in euros.
alter table public.vet_visits
  add column price numeric(8, 2) check (price >= 0);

-- Who gave a vaccine, as for a visit.
alter table public.vaccinations
  add column vet_id uuid references public.favorite_vets (id) on delete set null;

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
    (id, pet_id, name, date_administered, next_due_date, notes, vet_id)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.name, r.date_administered, r.next_due_date, r.notes, r.vet_id
  from jsonb_populate_record(null::public.vaccinations, renewed) r
  on conflict (id) do nothing;
$$;

-- The clinic to offer first.
alter table public.favorite_vets add column is_main boolean not null default false;

-- Makes a clinic the main one, or none of them with null. There is one for the whole
-- household, whose members may each have added a copy of the same clinic: all of its
-- copies are marked, and no other. Row security keeps this to vets the caller can see.
create function public.set_main_vet(main_place_id text)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.favorite_vets
  set is_main = not is_main
  where is_main <> coalesce(place_id = main_place_id, false);
$$;
revoke execute on function public.set_main_vet(text) from public, anon;
grant execute on function public.set_main_vet(text) to authenticated;
