-- Many older dogs and cats have a tattoo and no microchip: it identifies them in France just
-- as well. Letters and digits only, without spaces.
alter table public.pets
  add column tattoo text check (tattoo ~ '^[A-Z0-9]{3,12}$');

-- The clinic's own site, or the page where appointments are taken.
alter table public.favorite_vets
  add column website text check (website ~ '^https?://' and length(website) <= 500);
