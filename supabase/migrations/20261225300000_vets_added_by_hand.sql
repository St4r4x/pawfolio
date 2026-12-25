-- A clinic can be added by hand, when no search finds it. It then has no
-- position: its address is enough to get there.
alter table public.favorite_vets
  alter column latitude drop not null,
  alter column longitude drop not null,
  add constraint favorite_vets_position_check check ((latitude is null) = (longitude is null));
