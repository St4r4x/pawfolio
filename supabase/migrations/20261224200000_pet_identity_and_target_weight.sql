-- What a vet asks for first, and the healthy range for a pet's weight. The app
-- never suggests a range: it comes from the owner or their vet.
alter table public.pets
  add column sex text check (sex in ('male', 'female')),
  add column neutered boolean,
  add column microchip text,
  add column allergies text,
  add column target_weight_min numeric,
  add column target_weight_max numeric,
  add constraint pets_target_weight_check check (
    (target_weight_min is null) = (target_weight_max is null)
    and target_weight_min > 0
    and target_weight_min <= target_weight_max
  );
