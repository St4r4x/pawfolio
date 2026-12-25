-- What someone looking after a pet has to know, kept from one stay to the next.
alter table public.pets
  add column meals text,
  add column habits text,
  add column care_contact text;
