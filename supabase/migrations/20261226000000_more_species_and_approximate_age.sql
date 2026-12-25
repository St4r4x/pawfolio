-- Rabbits, birds and rodents all went under "other". Versions of the app that don't
-- know them show the breed, or the word as it is here.
alter table public.pets
  drop constraint pets_species_check,
  add constraint pets_species_check check (
    species in ('dog', 'cat', 'rabbit', 'bird', 'rodent', 'other')
  );

-- After an adoption, often only the age is known, and roughly. birth_date then holds a
-- date worked out from it, which is good enough for an age but not for a birthday.
alter table public.pets
  add column birth_date_approximate boolean not null default false;
