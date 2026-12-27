-- The bag of dry food a pet eats from, to say when to buy another one. How long it lasts is
-- worked out by the app, from the rations: see lib/food_bags.dart.
create table public.food_bags (
  pet_id uuid primary key references public.pets (id) on delete cascade,
  -- The other pets that eat from it. Nothing says they still exist: the app leaves out those
  -- it doesn't know.
  others uuid[] not null default '{}' check (cardinality(others) <= 20),
  -- What a full one weighs, to add when another one is bought.
  bag_grams integer not null check (bag_grams between 100 and 50000),
  -- What there was on that day. Several bags may be waiting in a cupboard.
  left_grams integer not null check (left_grams between 0 and 1000000),
  counted_on date not null,
  created_at timestamptz not null default now()
);

alter table public.food_bags enable row level security;

-- Follows the pet, like every record.
create policy "food_bags_household_all" on public.food_bags
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.food_bags to authenticated;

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
    -- Neither bought nor weighed up again since.
    when part ->> 'source' = 'food' then exists (
      select 1 from public.food_bags b
      where b.pet_id = (part ->> 'record')::uuid
        and b.counted_on = (part ->> 'since')::date
        and b.left_grams = (part ->> 'stock')::numeric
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
