-- A pet that died keeps its page. Null for the others.
alter table public.pets add column died_on date;

-- Same view as before, without the pets that died: nothing is left to do for them.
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
  join public.pets p on p.id = v.pet_id
  where p.died_on is null
    and v.next_due_date is not null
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
  join public.pets p on p.id = t.pet_id
  where p.died_on is null
    and t.next_due_date is not null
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
  from public.vet_visits vv
  join public.pets p on p.id = vv.pet_id
  where p.died_on is null;
