-- How much to give at a time, in the words of whoever writes it: "1 comprimé",
-- "2 ml". It used to end up in the notes, which no reminder shows.
--
-- And more kinds of treatments, which all went under "other".
alter table public.treatments
  add column amount text,
  drop constraint treatments_type_check,
  add constraint treatments_type_check check (
    type in (
      'dewormer', 'antiparasitic', 'antibiotic', 'anti_inflammatory', 'supplement', 'other'
    )
  );

-- Same view as before, with the amount at the end: "create or replace" only lets
-- columns be added there.
create or replace view public.upcoming_reminders
  with (security_invoker = true) as
  select
    v.pet_id,
    v.name as label,
    greatest(v.next_due_date, v.snoozed_until) as due_date,
    'vaccination'::text as source,
    v.id as record_id,
    null::time as due_time,
    null::text as amount
  from public.vaccinations v
  where v.next_due_date is not null
    and not exists (
      select 1 from public.vaccinations later
      where later.pet_id = v.pet_id
        and lower(trim(later.name)) = lower(trim(v.name))
        and later.date_administered > v.date_administered
        and later.date_administered <= current_date
    )
  union all
  select
    t.pet_id,
    t.name as label,
    greatest(t.next_due_date, t.snoozed_until) as due_date,
    'treatment'::text as source,
    t.id as record_id,
    null::time as due_time,
    t.amount
  from public.treatments t
  where t.next_due_date is not null
    and not exists (
      select 1 from public.treatments later
      where later.pet_id = t.pet_id
        and lower(trim(later.name)) = lower(trim(t.name))
        and later.date_given > t.date_given
        and later.date_given <= current_date
    )
  union all
  select
    vv.pet_id,
    vv.reason as label,
    vv.visit_date as due_date,
    'vet_visit'::text as source,
    vv.id as record_id,
    vv.visit_time as due_time,
    null::text as amount
  from public.vet_visits vv;

-- Same as before, with the new column.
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
    (id, pet_id, type, name, date_given, next_due_date, notes, reference, amount, dose_times,
     last_day)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.type, r.name, r.date_given, r.next_due_date, r.notes, r.reference,
    r.amount, r.dose_times, r.last_day
  from jsonb_populate_record(null::public.treatments, renewed) r
  on conflict (id) do nothing;
$$;
