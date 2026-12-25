-- Whom to call when the clinic is closed: its own on-call number, or the one its
-- answering machine gives.
alter table public.favorite_vets add column on_call_phone text;
