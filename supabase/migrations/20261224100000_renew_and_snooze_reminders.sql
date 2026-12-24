-- "Fait" and "Reporter" on a reminder.
--
-- Postponing keeps its own column: overwriting next_due_date would lose the
-- date the vaccination was really due, in the app and in the exports, and
-- would skew the interval proposed the next time.
alter table public.vaccinations add column snoozed_until date;
alter table public.treatments add column snoozed_until date;

-- Same view as before, except that a postponed reminder comes back on the
-- date it was postponed to. greatest() ignores nulls.
create or replace view public.upcoming_reminders
  with (security_invoker = true) as
  select
    v.pet_id,
    v.name as label,
    greatest(v.next_due_date, v.snoozed_until) as due_date,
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
    greatest(t.next_due_date, t.snoozed_until) as due_date,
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

-- "Fait": saves the new record and settles the reminder it answers, both or
-- neither. The view already hides a due date once a later record has the same
-- name; settling it explicitly also covers a renamed record, one dated before
-- today, and the hours when the server's date is not yet the user's.
--
-- Security invoker (the default, spelled out here): row level security applies
-- to both statements, so nobody can touch another owner's pets.
create function public.renew_vaccination(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.vaccinations
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.vaccinations (pet_id, name, date_administered, next_due_date, notes)
  select r.pet_id, r.name, r.date_administered, r.next_due_date, r.notes
  from jsonb_populate_record(null::public.vaccinations, renewed) r;
$$;

create function public.renew_treatment(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.treatments
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.treatments
    (pet_id, type, name, date_given, next_due_date, notes, reference)
  select r.pet_id, r.type, r.name, r.date_given, r.next_due_date, r.notes, r.reference
  from jsonb_populate_record(null::public.treatments, renewed) r;
$$;

revoke execute on function public.renew_vaccination(uuid, jsonb) from public, anon;
revoke execute on function public.renew_treatment(uuid, jsonb) from public, anon;
grant execute on function public.renew_vaccination(uuid, jsonb) to authenticated;
grant execute on function public.renew_treatment(uuid, jsonb) to authenticated;
