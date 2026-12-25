-- Who ticked a dose, and when: in a household, whether the other one already gave the
-- tablet is the question.
--
-- Filled in by the database, so that versions of the app from before get it too. In two
-- steps: with its default from the start, a column would say "now" of the doses already
-- there, which nobody knows about.
alter table public.treatment_doses
  add column given_by uuid references auth.users (id) on delete set null,
  add column given_at timestamptz;
alter table public.treatment_doses
  alter column given_by set default auth.uid(),
  alter column given_at set default now();

create index treatment_doses_given_by_idx on public.treatment_doses (given_by);
