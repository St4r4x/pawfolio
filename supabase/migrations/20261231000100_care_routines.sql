-- What a pet's people do for it again and again: its nails, its coat, its litter… The next
-- time is worked out by the app, as for the weighings: that long after the last one, and never
-- before due_from, the day it was added, then the one it is postponed to.
create table public.care_routines (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  -- See lib/models/care_routine.dart. Not checked: older versions of the app make do with one
  -- they don't know.
  kind text not null check (length(kind) between 1 and 30),
  -- What it is called, when it isn't one of the app's own.
  name text check (length(name) between 1 and 80),
  every smallint not null check (every between 1 and 365),
  unit text not null check (unit in ('day', 'week', 'month')),
  due_from date not null,
  -- Null until it is done once.
  done_on date,
  done_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create index care_routines_pet_id_idx on public.care_routines (pet_id);
create index care_routines_done_by_idx on public.care_routines (done_by);

alter table public.care_routines enable row level security;

-- Follows the pet, like every record.
create policy "care_routines_household_all" on public.care_routines
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.care_routines to authenticated;

-- The notifications of the web version know about them too. The rest is as it was.
create or replace function private.is_still_due(part jsonb, person uuid)
  returns boolean
  language sql
  stable
  set search_path = ''
as $$
  select case
    -- About no pet in particular.
    when part ->> 'pet' is null then true
    when not exists (
      select 1 from public.pets p
      where p.id = (part ->> 'pet')::uuid
        and p.died_on is null
        and (
          p.owner_id = person
          or exists (
            select 1
            from private.household_members mine
            join private.household_members other using (household_id)
            where mine.user_id = person and other.user_id = p.owner_id
          )
        )
    ) then false
    when part ->> 'number' is not null then
      exists (select 1 from public.treatments t where t.id = (part ->> 'record')::uuid)
      and not exists (
        select 1 from public.treatment_doses d
        where d.treatment_id = (part ->> 'record')::uuid
          and d.day = (part ->> 'due')::date
          and d.number = (part ->> 'number')::smallint
      )
    -- Not weighed lately, compared with how often it is.
    when part ->> 'source' = 'weighing' then exists (
      select 1 from public.pets p
      where p.id = (part ->> 'pet')::uuid
        and p.weighing_from <= (part ->> 'due')::date
        and not exists (
          select 1 from public.weight_entries w
          where w.pet_id = p.id
            and w.recorded_at > (part ->> 'due')::date
              - case p.weigh_every when 'week' then 3 when 'month' then 15 else 45 end
        )
    )
    when part ->> 'source' = 'stock' then exists (
      select 1 from public.treatments t
      where t.id = (part ->> 'record')::uuid
        and t.stock <= coalesce((part ->> 'stock')::numeric, t.stock)
    )
    -- Neither done nor postponed since: the next time is still that day. The greatest of two
    -- dates ignores one that is missing.
    when part ->> 'source' = 'routine' then exists (
      select 1 from public.care_routines r
      where r.id = (part ->> 'record')::uuid
        and greatest(
          r.due_from,
          (r.done_on + r.every * ('1 ' || r.unit)::interval)::date
        ) = (part ->> 'due')::date
    )
    else exists (
      select 1 from public.upcoming_reminders r
      where r.source = part ->> 'source'
        and r.record_id = (part ->> 'record')::uuid
        and r.due_date = (part ->> 'due')::date
    )
  end;
$$;
