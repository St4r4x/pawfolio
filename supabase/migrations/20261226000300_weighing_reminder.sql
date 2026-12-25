-- How often to weigh a pet, when its people want to be reminded. The next weighing is
-- due that long after the last one, and never before weighing_from: the day they asked
-- for it, then the one they postpone it to.
--
-- The app works it out by itself: upcoming_reminders can't have a kind of reminder that
-- older versions don't know.
alter table public.pets
  add column weigh_every text check (weigh_every in ('week', 'month', 'quarter')),
  add column weighing_from date,
  add constraint pets_weighing_check check ((weigh_every is null) = (weighing_from is null));
