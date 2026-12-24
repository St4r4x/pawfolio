-- The app now keeps overdue reminders visible instead of hiding them the day
-- after they were due, so the view must stop returning due dates that a later
-- record already took care of: once "Rage" has been given again, the previous
-- "Rage" due date is settled, not late.
--
-- A later record only counts once its own date has been reached — logging a
-- vaccination planned for next month must not silence today's reminder.
--
-- source lets the app tell a missed vaccination from a past appointment;
-- record_id points back to the row a reminder comes from. New columns are
-- appended last, as "create or replace view" requires.
create or replace view public.upcoming_reminders
  with (security_invoker = true) as
  select
    v.pet_id,
    v.name as label,
    v.next_due_date as due_date,
    'vaccination'::text as source,
    v.id as record_id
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
    t.next_due_date as due_date,
    'treatment'::text as source,
    t.id as record_id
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
    vv.id as record_id
  from public.vet_visits vv;
