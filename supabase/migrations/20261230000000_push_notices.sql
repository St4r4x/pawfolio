-- Notifications for the web version. A browser can't plan any by itself: the app leaves here
-- what to announce and when, as it plans them on Android, and the "push" function sends each
-- one in time.
--
-- Everything is out of reach of the API: it goes through the functions below.

-- What signs the notifications, filled in by the "push" function the first time it is asked
-- for its public key. Browsers only accept those signed with the key they were given.
create table private.push_sender (
  is_only boolean primary key default true check (is_only),
  -- Where the function is.
  url text not null,
  keys jsonb not null
);

create table private.push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  -- Where its browser listens, for whoever knows the address. Only at Apple's, Google's,
  -- Mozilla's and Microsoft's: the function must not be sent anywhere else.
  endpoint text not null unique check (
    length(endpoint) < 2000
    and endpoint ~ '^https://([a-z0-9-]+\.)*(push\.apple\.com|googleapis\.com|push\.services\.mozilla\.com|notify\.windows\.com)/'
  ),
  p256dh text not null check (length(p256dh) < 200),
  auth text not null check (length(auth) < 100),
  planned_at timestamptz not null default now()
);
create index push_devices_user_id_idx on private.push_devices (user_id);

create table private.push_notices (
  id bigint generated always as identity primary key,
  device_id uuid not null references private.push_devices (id) on delete cascade,
  at timestamptz not null,
  -- When it stops being true, for a dose.
  until timestamptz,
  title text not null check (length(title) < 200),
  -- What it announces: [{day, text, pet, source, record, due, number, stock}]. See
  -- lib/push_notices.dart.
  parts jsonb not null check (jsonb_typeof(parts) = 'array' and length(parts::text) < 10000)
);
create index push_notices_device_id_idx on private.push_notices (device_id);
create index push_notices_at_idx on private.push_notices (at);

-- Nobody reads them through the API, whose schemas don't include this one. Row level security
-- without a policy says it twice.
alter table private.push_sender enable row level security;
alter table private.push_devices enable row level security;
alter table private.push_notices enable row level security;

-- Replaces everything there is to announce on a browser, given as it describes itself:
-- {endpoint, keys: {p256dh, auth}}.
create function public.plan_push_notices(device jsonb, notices jsonb)
  returns void
  language plpgsql
  security definer
  set search_path = ''
as $$
declare
  this_device uuid;
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  insert into private.push_devices (user_id, endpoint, p256dh, auth)
  values (auth.uid(), device ->> 'endpoint', device #>> '{keys,p256dh}', device #>> '{keys,auth}')
  -- Someone else may have used this browser before.
  on conflict (endpoint) do update
    set user_id = excluded.user_id,
        p256dh = excluded.p256dh,
        auth = excluded.auth,
        planned_at = now()
  returning id into this_device;

  delete from private.push_notices n where n.device_id = this_device;
  insert into private.push_notices (device_id, at, until, title, parts)
  select this_device, n.at, n.until, n.title, n.parts
  from jsonb_to_recordset(notices) as n (at timestamptz, until timestamptz, title text, parts jsonb)
  order by n.at
  limit 300;

  -- More than anyone has.
  delete from private.push_devices d
  where d.user_id = auth.uid()
    and d.id not in (
      select kept.id from private.push_devices kept
      where kept.user_id = auth.uid()
      order by kept.planned_at desc, kept.id
      limit 10
    );
end;
$$;

-- When notifications are turned off, or the user signs out.
create function public.forget_push_device(device_endpoint text)
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  delete from private.push_devices
  where endpoint = device_endpoint and user_id = auth.uid();
$$;

-- Whether [part] of a notification is still to be said to [person]: nobody has dealt with it
-- since it was planned, whichever way they did.
create function private.is_still_due(part jsonb, person uuid)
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
    else exists (
      select 1 from public.upcoming_reminders r
      where r.source = part ->> 'source'
        and r.record_id = (part ->> 'record')::uuid
        and r.due_date = (part ->> 'due')::date
    )
  end;
$$;

-- Takes out what is to be sent now, and returns it as it is to be shown. Never twice: a
-- reminder that is missed is on the app's own list, one that keeps coming back is a nuisance.
create function public.take_due_push_notices()
  returns table (endpoint text, p256dh text, auth text, title text, body text, until timestamptz)
  language sql
  security definer
  set search_path = ''
as $$
  with taken as (
    delete from private.push_notices where at <= now() returning *
  ),
  lines as (
    select
      n.id,
      min(p.place) + case when p.part ->> 'day' is null then 0 else 1000 end as place,
      coalesce((p.part ->> 'day') || ' : ', '')
        || string_agg(p.part ->> 'text', ' · ' order by p.place) as line
    from taken n
    join private.push_devices d on d.id = n.device_id
    cross join lateral jsonb_array_elements(n.parts) with ordinality as p (part, place)
    where private.is_still_due(p.part, d.user_id)
    group by n.id, p.part ->> 'day'
  )
  select d.endpoint, d.p256dh, d.auth, n.title, string_agg(l.line, E'\n' order by l.place), n.until
  from taken n
  join private.push_devices d on d.id = n.device_id
  join lines l on l.id = n.id
  -- Supabase may have been stopped for a while.
  where n.at > now() - interval '3 hours' and (n.until is null or n.until > now())
  group by d.id, n.id, n.title, n.until, n.at
  order by n.at;
$$;

-- The key pair, kept the first time: whoever comes second gets the first one's.
create function public.keep_push_sender(sender_url text, sender_keys jsonb)
  returns jsonb
  language plpgsql
  security definer
  set search_path = ''
as $$
begin
  if sender_keys is not null then
    insert into private.push_sender (url, keys) values (sender_url, sender_keys)
    on conflict (is_only) do nothing;
  end if;
  return (select keys from private.push_sender);
end;
$$;

-- When a browser no longer wants any: it was uninstalled, or they were turned off in its
-- settings.
create function public.drop_push_device(device_endpoint text)
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  delete from private.push_devices where endpoint = device_endpoint;
$$;

revoke execute on function
  public.plan_push_notices(jsonb, jsonb),
  public.forget_push_device(text),
  public.take_due_push_notices(),
  public.keep_push_sender(text, jsonb),
  public.drop_push_device(text),
  private.is_still_due(jsonb, uuid)
  from public, anon, authenticated;
grant execute on function
  public.plan_push_notices(jsonb, jsonb),
  public.forget_push_device(text)
  to authenticated;
-- For the "push" function alone.
grant execute on function
  public.take_due_push_notices(),
  public.keep_push_sender(text, jsonb),
  public.drop_push_device(text)
  to service_role;
