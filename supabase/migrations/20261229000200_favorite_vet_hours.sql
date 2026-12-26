-- When a favorite clinic is open, to know it without searching again nor a connection.
--
-- In OpenStreetMap's own format, as the search found them. They grow old: the app says
-- since when they are known, and replaces them each time a search finds the clinic again.
alter table public.favorite_vets
  add column opening_hours text,
  add column takes_emergencies boolean not null default false,
  add column hours_seen_on date;
