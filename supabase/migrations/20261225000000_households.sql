-- Sharing with the household: people who live with the same animals see and keep
-- the same records.
--
-- A household is only a set of accounts. A pet stays its owner's: joining gives
-- access to everyone's pets, leaving takes it back both ways, and nothing is
-- copied or moved.

-- Not one of the schemas the API serves: the app only goes through the functions
-- below.
create schema if not exists private;
grant usage on schema private to authenticated;

create table private.household_members (
  -- One household each.
  user_id uuid primary key references auth.users (id) on delete cascade,
  household_id uuid not null,
  joined_at timestamptz not null default now()
);
create index household_members_household_id_idx on private.household_members (household_id);

create table private.household_invitations (
  code text primary key,
  household_id uuid not null,
  created_by uuid not null references auth.users (id) on delete cascade,
  expires_at timestamptz not null
);
create index household_invitations_created_by_idx on private.household_invitations (created_by);

-- Whoever shares their pets with the caller, and the caller. Security definer:
-- nobody can read the table itself.
create function private.household_user_ids()
  returns setof uuid
  language sql
  stable
  security definer
  set search_path = ''
as $$
  select auth.uid()
  union
  select other.user_id
  from private.household_members mine
  join private.household_members other using (household_id)
  where mine.user_id = auth.uid();
$$;
revoke execute on function private.household_user_ids() from public;
grant execute on function private.household_user_ids() to authenticated;

-- Pets: everyone in the household sees and edits them, only the owner deletes
-- them.
drop policy "pets_owner_all" on public.pets;
create policy "pets_household_select" on public.pets
  for select to authenticated
  using (owner_id in (select private.household_user_ids()));
create policy "pets_household_update" on public.pets
  for update to authenticated
  using (owner_id in (select private.household_user_ids()))
  with check (owner_id in (select private.household_user_ids()));
create policy "pets_owner_insert" on public.pets
  for insert to authenticated
  with check (owner_id = (select auth.uid()));
create policy "pets_owner_delete" on public.pets
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- Editing somebody's pet must not be a way to take it.
create function private.keep_pet_owner()
  returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  if new.owner_id <> old.owner_id then
    raise exception 'A pet keeps its owner';
  end if;
  return new;
end;
$$;
create trigger pets_keep_owner
  before update of owner_id on public.pets
  for each row execute function private.keep_pet_owner();

-- Records follow the pet: the subquery only finds the pets the caller can see.
drop policy "vaccinations_owner_all" on public.vaccinations;
create policy "vaccinations_household_all" on public.vaccinations
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

drop policy "weight_entries_owner_all" on public.weight_entries;
create policy "weight_entries_household_all" on public.weight_entries
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

drop policy "treatments_owner_all" on public.treatments;
create policy "treatments_household_all" on public.treatments
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

drop policy "vet_visits_owner_all" on public.vet_visits;
create policy "vet_visits_household_all" on public.vet_visits
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

drop policy "documents_owner_all" on public.documents;
create policy "documents_household_all" on public.documents
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

-- Vets are the household's too: a visit has to show whom it is with.
drop policy "favorite_vets_owner_all" on public.favorite_vets;
create policy "favorite_vets_household_all" on public.favorite_vets
  for all to authenticated
  using (owner_id in (select private.household_user_ids()))
  with check (owner_id in (select private.household_user_ids()));

-- Files are kept in the folder of the pet's owner, whoever sends them: they stay
-- with the pet when a household splits.
drop policy "pet_photos_owner_all" on storage.objects;
create policy "pet_photos_household_all" on storage.objects
  for all to authenticated
  using (
    bucket_id = 'pet-photos'
    and (storage.foldername(name))[1] in (select id::text from private.household_user_ids() id)
  )
  with check (
    bucket_id = 'pet-photos'
    and (storage.foldername(name))[1] in (select id::text from private.household_user_ids() id)
  );

drop policy "pet_documents_owner_all" on storage.objects;
create policy "pet_documents_household_all" on storage.objects
  for all to authenticated
  using (
    bucket_id = 'pet-documents'
    and (storage.foldername(name))[1] in (select id::text from private.household_user_ids() id)
  )
  with check (
    bucket_id = 'pet-documents'
    and (storage.foldername(name))[1] in (select id::text from private.household_user_ids() id)
  );

-- Who is in the caller's household, themselves included, with nothing more than
-- a first name. Empty when they never shared anything.
create function public.household_people()
  returns table (user_id uuid, first_name text)
  language sql
  stable
  security definer
  set search_path = ''
as $$
  select members.user_id, nullif(trim(users.raw_user_meta_data ->> 'first_name'), '')
  from private.household_members mine
  join private.household_members members using (household_id)
  join auth.users users on users.id = members.user_id
  where mine.user_id = auth.uid()
  order by members.joined_at, members.user_id;
$$;

-- A code to give to one person, good for two days. The previous one stops
-- working.
create function public.invite_to_household()
  returns text
  language plpgsql
  security definer
  set search_path = ''
as $$
declare
  me constant uuid := auth.uid();
  -- 32 characters, without those that look alike (0 and O, 1 and I).
  alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  random_bytes constant bytea := uuid_send(gen_random_uuid());
  home uuid;
  new_code text;
begin
  insert into private.household_members (user_id, household_id)
  values (me, gen_random_uuid())
  on conflict (user_id) do nothing;

  select household_id into home from private.household_members where user_id = me;

  delete from private.household_invitations
  where household_id = home or expires_at < now();

  -- Bytes 6 and 8 of a random UUID are partly fixed.
  select string_agg(substr(alphabet, get_byte(random_bytes, i) % 32 + 1, 1), '')
  into new_code
  from unnest(array[0, 1, 2, 3, 4, 5, 9, 10]) i;

  insert into private.household_invitations (code, household_id, created_by, expires_at)
  values (new_code, home, me, now() + interval '2 days');
  return new_code;
end;
$$;

-- Uses up an invitation. The app knows these three messages.
create function public.join_household(invitation text)
  returns void
  language plpgsql
  security definer
  set search_path = ''
as $$
declare
  me constant uuid := auth.uid();
  current_home uuid;
  new_home uuid;
begin
  select household_id into current_home from private.household_members where user_id = me;

  select household_id into new_home
  from private.household_invitations
  where code = upper(regexp_replace(invitation, '[^0-9A-Za-z]', '', 'g'))
    and expires_at > now()
  for update;

  if new_home is null then
    raise exception 'invitation_unknown';
  elsif new_home = current_home then
    raise exception 'invitation_own';
  elsif exists (
    select 1 from private.household_members where household_id = current_home and user_id <> me
  ) then
    raise exception 'household_already_shared';
  end if;

  insert into private.household_members (user_id, household_id)
  values (me, new_home)
  on conflict (user_id) do update set household_id = excluded.household_id, joined_at = now();

  delete from private.household_invitations
  where household_id = current_home
    or code = upper(regexp_replace(invitation, '[^0-9A-Za-z]', '', 'g'));
end;
$$;

create function public.leave_household()
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  -- Those who stay invite again if they want to: whoever leaves may have been
  -- the one who sent the code.
  delete from private.household_invitations
  where household_id = (select household_id from private.household_members where user_id = auth.uid());

  delete from private.household_members where user_id = auth.uid();
$$;

revoke execute on function public.household_people() from public, anon;
revoke execute on function public.invite_to_household() from public, anon;
revoke execute on function public.join_household(text) from public, anon;
revoke execute on function public.leave_household() from public, anon;
grant execute on function public.household_people() to authenticated;
grant execute on function public.invite_to_household() to authenticated;
grant execute on function public.join_household(text) to authenticated;
grant execute on function public.leave_household() to authenticated;
