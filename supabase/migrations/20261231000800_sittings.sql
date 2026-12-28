-- For whoever looks after some pets while their people are away: a link, which opens their page
-- in a browser, without an account. Joining the household gives everything, and has no end.
--
-- Nothing here lets a sitter read a table. Their page is made by sitter_sheet(), and what they
-- tick goes through the functions after it: each looks at the link again first.
create table public.sittings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- What the link ends with. Whoever has it has the access, and it can't be guessed.
  secret uuid not null unique default gen_random_uuid(),
  -- What the household calls whoever has the link.
  sitter text not null check (length(sitter) between 1 and 40),
  -- Both included.
  from_day date not null,
  until_day date not null,
  pet_ids uuid[] not null check (cardinality(pet_ids) between 1 and 30),
  -- Whom they should call. Null for none.
  vet_id uuid references public.favorite_vets (id) on delete set null,
  created_at timestamptz not null default now(),
  -- Longer than that, it is somebody of the household.
  check (until_day between from_day and from_day + 100)
);

create index sittings_owner_id_idx on public.sittings (owner_id);
create index sittings_vet_id_idx on public.sittings (vet_id);

alter table public.sittings enable row level security;

create policy "sittings_household_select" on public.sittings
  for select to authenticated
  using (owner_id in (select private.household_user_ids()));
create policy "sittings_owner_insert" on public.sittings
  for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and pet_ids <@ array(select id from public.pets)
  );
create policy "sittings_household_update" on public.sittings
  for update to authenticated
  using (owner_id in (select private.household_user_ids()))
  with check (
    owner_id in (select private.household_user_ids())
    and pet_ids <@ array(select id from public.pets)
  );
create policy "sittings_household_delete" on public.sittings
  for delete to authenticated
  using (owner_id in (select private.household_user_ids()));

-- The secret is only ever chosen here.
revoke all on public.sittings from anon, authenticated;
grant select, delete on public.sittings to authenticated;
grant insert (sitter, from_day, until_day, pet_ids, vet_id) on public.sittings to authenticated;
grant update (sitter, from_day, until_day, pet_ids, vet_id) on public.sittings to authenticated;

-- Who looked after somebody's pets last year is of no use to anyone.
create function private.forget_old_sittings()
  returns trigger
  language plpgsql
  security definer
  set search_path = ''
as $$
begin
  delete from public.sittings s
  where s.owner_id = new.owner_id and s.until_day < current_date - 30 and s.id <> new.id;
  return null;
end;
$$;
revoke execute on function private.forget_old_sittings() from public, anon, authenticated;

create trigger forget_old_sittings
  after insert on public.sittings
  for each row execute function private.forget_old_sittings();

-- What a sitter ticked has their name instead of an account: the name stays once the access is
-- over.
alter table public.moments add column sitter text check (length(sitter) between 1 and 40);
alter table public.treatment_doses add column sitter text check (length(sitter) between 1 and 40);

-- The stay that a link is about, until it is over. Nobody told the database where they live:
-- its last day has to be over everywhere, which is early in the afternoon of the next day in
-- France.
create function private.open_sitting(link uuid)
  returns setof public.sittings
  language sql
  stable
  set search_path = ''
as $$
  select s.*
  from public.sittings s
  where s.secret = link
    and s.until_day >= (now() at time zone 'Etc/GMT+12')::date;
$$;

-- Its pets. The other half of the household may have left with theirs since, and one may have
-- died.
create function private.sitting_pets(sitting public.sittings)
  returns setof public.pets
  language sql
  stable
  set search_path = ''
as $$
  select p.*
  from public.pets p
  where p.id = any (sitting.pet_ids)
    and p.died_on is null
    and (
      p.owner_id = sitting.owner_id
      or exists (
        select 1
        from private.household_members mine
        join private.household_members other using (household_id)
        where mine.user_id = sitting.owner_id and other.user_id = p.owner_id
      )
    );
$$;

-- The pets a link lets its sitter tick something for: the page can be read as soon as it is
-- sent, to ask questions in time, but there is nothing to tick before the first day.
create function private.pets_to_tick(link uuid)
  returns table (pet_id uuid, sitter text)
  language sql
  stable
  set search_path = ''
as $$
  select p.id, s.sitter
  from private.open_sitting(link) s
  cross join lateral private.sitting_pets(s) p
  where s.from_day <= (now() at time zone 'Etc/GMT-14')::date;
$$;

create function private.first_name(person uuid)
  returns text
  language sql
  stable
  set search_path = ''
as $$
  select nullif(trim(raw_user_meta_data ->> 'first_name'), '') from auth.users where id = person;
$$;

revoke execute on function private.open_sitting(uuid) from public, anon, authenticated;
revoke execute on function private.sitting_pets(public.sittings) from public, anon, authenticated;
revoke execute on function private.pets_to_tick(uuid) from public, anon, authenticated;
revoke execute on function private.first_name(uuid) from public, anon, authenticated;

-- Everything a sitter's page shows, or null once the access is over. Only what is written
-- here: not what the pets weigh or cost, nor their past, nor their documents.
--
-- Rows are named as in their tables, for the app to read them the same way. Except who ticked
-- something: "given_by" and "noted_by" say "me" for the sitter, and "sitter" is a first name for
-- anyone else.
create function public.sitter_sheet(link uuid)
  returns jsonb
  language sql
  stable
  security definer
  set search_path = ''
as $$
  select jsonb_build_object(
    'sitter', s.sitter,
    'from_day', s.from_day,
    'until_day', s.until_day,
    'host', private.first_name(s.owner_id),
    'vet', (
      select jsonb_build_object(
        'id', v.id, 'place_id', v.place_id, 'name', v.name, 'address', v.address,
        'latitude', v.latitude, 'longitude', v.longitude,
        'phone', v.phone, 'on_call_phone', v.on_call_phone, 'website', v.website,
        'opening_hours', v.opening_hours, 'hours_seen_on', v.hours_seen_on,
        'takes_emergencies', v.takes_emergencies
      )
      from public.favorite_vets v
      where v.id = s.vet_id
    ),
    'pets', (
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id, 'name', p.name, 'species', p.species, 'breed', p.breed,
          'birth_date', p.birth_date, 'birth_date_approximate', p.birth_date_approximate,
          'photo_url', p.photo_url, 'sex', p.sex, 'neutered', p.neutered,
          'microchip', p.microchip, 'tattoo', p.tattoo,
          'allergies', p.allergies, 'conditions', p.conditions,
          'meals', p.meals, 'habits', p.habits, 'care_contact', p.care_contact,
          'meals_per_day', (select r.meals from public.rations r where r.pet_id = p.id),
          'moments', (
            select coalesce(
              jsonb_agg(
                jsonb_build_object(
                  'id', m.id, 'pet_id', m.pet_id, 'kind', m.kind, 'happened_at', m.happened_at,
                  'noted_by', case when m.noted_by is null and m.sitter = s.sitter then 'me' end,
                  'sitter', coalesce(m.sitter, private.first_name(m.noted_by))
                )
                order by m.happened_at desc
              ),
              '[]'
            )
            from public.moments m
            where m.pet_id = p.id and m.happened_at > now() - interval '3 days'
          ),
          -- Those given over several days, and those to give once during the stay.
          'treatments', (
            select coalesce(
              jsonb_agg(
                jsonb_build_object(
                  'id', t.id, 'pet_id', t.pet_id, 'type', t.type, 'name', t.name,
                  'amount', t.amount, 'notes', t.notes, 'date_given', t.date_given,
                  'dose_times', t.dose_times, 'spaced_times', t.spaced_times,
                  'every_days', t.every_days, 'weekdays', t.weekdays, 'last_day', t.last_day,
                  'treatment_doses', (
                    select coalesce(
                      jsonb_agg(
                        jsonb_build_object(
                          'day', d.day, 'number', d.number, 'given_at', d.given_at,
                          'given_by',
                          case when d.given_by is null and d.sitter = s.sitter then 'me' end,
                          'sitter', coalesce(d.sitter, private.first_name(d.given_by))
                        )
                      ),
                      '[]'
                    )
                    from public.treatment_doses d
                    where d.treatment_id = t.id and d.day >= current_date - 2
                  )
                )
                order by t.name
              ),
              '[]'
            )
            from public.treatments t
            where t.pet_id = p.id
              and (
                num_nonnulls(t.dose_times, t.spaced_times) = 1
                and coalesce(t.last_day, s.until_day) >= s.from_day
                or exists (
                  select 1 from public.upcoming_reminders due
                  where due.source = 'treatment' and due.record_id = t.id
                    and due.due_date between s.from_day and s.until_day
                )
              )
          ),
          -- Not its vaccines, which can wait for its people.
          'reminders', (
            select coalesce(
              jsonb_agg(
                jsonb_build_object(
                  'pet_id', due.pet_id, 'label', due.label, 'due_date', due.due_date,
                  'due_time', due.due_time, 'source', due.source, 'record_id', due.record_id,
                  'amount', due.amount
                )
              ),
              '[]'
            )
            from public.upcoming_reminders due
            where due.pet_id = p.id
              and due.source in ('treatment', 'vet_visit')
              and due.due_date between s.from_day and s.until_day
          ),
          'routines', (
            select coalesce(
              jsonb_agg(
                jsonb_build_object(
                  'id', c.id, 'pet_id', c.pet_id, 'kind', c.kind, 'name', c.name,
                  'every', c.every, 'unit', c.unit, 'due_from', c.due_from, 'done_on', c.done_on
                )
                order by c.created_at
              ),
              '[]'
            )
            from public.care_routines c
            where c.pet_id = p.id and c.unit <> 'month'
          )
        )
        order by p.name, p.id
      )
      from private.sitting_pets(s) p
    )
  )
  from private.open_sitting(link) s;
$$;

-- Notes that a pet was just fed or taken out. Null when the link doesn't allow it, or no longer
-- does.
create function public.sitter_note_moment(link uuid, pet uuid, what text)
  returns uuid
  language sql
  security definer
  set search_path = ''
as $$
  insert into public.moments (pet_id, kind, noted_by, sitter)
  select allowed.pet_id, what, null, allowed.sitter
  from private.pets_to_tick(link) allowed
  where allowed.pet_id = pet
    -- Nobody eats that often: the link has ended up somewhere.
    and (
      select count(*) from public.moments m
      where m.pet_id = pet and m.sitter is not null and m.happened_at > now() - interval '1 day'
    ) < 40
  returning id;
$$;

-- Takes that back. Only what the same sitter noted.
create function public.sitter_forget_moment(link uuid, moment uuid)
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  delete from public.moments m
  using private.pets_to_tick(link) allowed
  where m.id = moment
    and m.pet_id = allowed.pet_id
    and m.noted_by is null
    and m.sitter = allowed.sitter;
$$;

-- Notes that a dose was given: which one of which day, as in treatment_doses. False when
-- somebody had already, which the sitter has to know, and null when the link doesn't allow it.
create function public.sitter_give_dose(link uuid, treatment uuid, on_day date, dose smallint)
  returns boolean
  language sql
  security definer
  set search_path = ''
as $$
  with allowed as (
    select t.id, a.sitter
    from private.pets_to_tick(link) a
    join public.treatments t using (pet_id)
    where t.id = treatment
      and dose between 0 and cardinality(coalesce(t.dose_times, t.spaced_times)) - 1
      -- Yesterday's last one can be given after midnight, and it isn't the same day
      -- everywhere.
      and on_day between (now() at time zone 'Etc/GMT+12')::date - 1
        and (now() at time zone 'Etc/GMT-14')::date
      and on_day between t.date_given and coalesce(t.last_day, on_day)
  ),
  added as (
    insert into public.treatment_doses (treatment_id, day, number, given_by, sitter)
    select allowed.id, on_day, dose, null, allowed.sitter from allowed
    on conflict (treatment_id, day, number) do nothing
    returning 1
  )
  select exists (select 1 from added) from allowed;
$$;

create function public.sitter_take_back_dose(link uuid, treatment uuid, on_day date, dose smallint)
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  delete from public.treatment_doses d
  using private.pets_to_tick(link) allowed, public.treatments t
  where d.treatment_id = treatment
    and d.day = on_day
    and d.number = dose
    and t.id = d.treatment_id
    and t.pet_id = allowed.pet_id
    and d.given_by is null
    and d.sitter = allowed.sitter;
$$;

-- For anyone, signed in or not: the link is what they are asked for.
revoke execute on function public.sitter_sheet(uuid) from public;
revoke execute on function public.sitter_note_moment(uuid, uuid, text) from public;
revoke execute on function public.sitter_forget_moment(uuid, uuid) from public;
revoke execute on function public.sitter_give_dose(uuid, uuid, date, smallint) from public;
revoke execute on function public.sitter_take_back_dose(uuid, uuid, date, smallint) from public;
grant execute on function public.sitter_sheet(uuid) to anon, authenticated;
grant execute on function public.sitter_note_moment(uuid, uuid, text) to anon, authenticated;
grant execute on function public.sitter_forget_moment(uuid, uuid) to anon, authenticated;
grant execute on function public.sitter_give_dose(uuid, uuid, date, smallint)
  to anon, authenticated;
grant execute on function public.sitter_take_back_dose(uuid, uuid, date, smallint)
  to anon, authenticated;
