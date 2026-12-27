-- When a pet was fed or taken out, and by whom: in a household, whether someone already gave
-- it its dinner is the question.
create table public.moments (
  id uuid primary key default gen_random_uuid(),
  pet_id uuid not null references public.pets (id) on delete cascade,
  kind text not null check (kind in ('meal', 'walk')),
  happened_at timestamptz not null default now(),
  noted_by uuid default auth.uid() references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create index moments_pet_id_happened_at_idx on public.moments (pet_id, happened_at);
create index moments_noted_by_idx on public.moments (noted_by);

alter table public.moments enable row level security;

-- Follows the pet, like every record.
create policy "moments_household_all" on public.moments
  for all to authenticated
  using (pet_id in (select id from public.pets))
  with check (pet_id in (select id from public.pets));

grant select, insert, update, delete on public.moments to authenticated;

-- Last month's meals are of no use to anyone. The app shows seven days: one more, as it isn't
-- the same day everywhere.
create function private.forget_old_moments()
  returns trigger
  language plpgsql
  set search_path = ''
as $$
begin
  delete from public.moments m
  where m.pet_id = new.pet_id and m.happened_at < now() - interval '8 days';
  return null;
end;
$$;

revoke execute on function private.forget_old_moments() from public, anon, authenticated;

create trigger forget_old_moments
  after insert on public.moments
  for each row execute function private.forget_old_moments();
