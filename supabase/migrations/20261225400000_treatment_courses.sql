-- Treatments given over several days: a tablet morning and evening for a week.
--
-- What makes one is the times it is given at, every day from date_given on.
-- Without a last day it goes on until one is chosen: some are for life.
alter table public.treatments
  add column dose_times time[],
  add column last_day date,
  add constraint treatments_dose_times_check check (
    cardinality(dose_times) between 1 and 6 and array_position(dose_times, null) is null
  ),
  add constraint treatments_last_day_check check (
    last_day is null or (dose_times is not null and last_day >= date_given)
  );

-- The doses that were given. A household shares them: nobody gives the evening
-- tablet a second time.
create table public.treatment_doses (
  treatment_id uuid not null references public.treatments (id) on delete cascade,
  day date not null,
  -- Which one of the day, from 0. Not its time: moving the evening dose from
  -- 20:00 to 21:00 doesn't take back the one already given.
  number smallint not null check (number between 0 and 5),
  primary key (treatment_id, day, number)
);

alter table public.treatment_doses enable row level security;

create policy "treatment_doses_household_all" on public.treatment_doses
  for all to authenticated
  using (treatment_id in (select id from public.treatments))
  with check (treatment_id in (select id from public.treatments));

grant select, insert, update, delete on public.treatment_doses to authenticated;

-- Same as before, with the new columns: a five-day dewormer done again is again
-- five days long.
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
    (id, pet_id, type, name, date_given, next_due_date, notes, reference, dose_times, last_day)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.type, r.name, r.date_given, r.next_due_date, r.notes, r.reference,
    r.dose_times, r.last_day
  from jsonb_populate_record(null::public.treatments, renewed) r
  on conflict (id) do nothing;
$$;
