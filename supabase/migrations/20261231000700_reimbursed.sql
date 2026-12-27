-- What the insurance gave back on something paid. It comes weeks later, on a record that is
-- already there: a new one, and the functions that renew one, have nothing to say about it.
alter table public.expenses
  add column reimbursed numeric(8, 2) check (reimbursed >= 0);
alter table public.vet_visits
  add column reimbursed numeric(8, 2) check (reimbursed >= 0);
alter table public.vaccinations
  add column reimbursed numeric(8, 2) check (reimbursed >= 0);
alter table public.treatments
  add column reimbursed numeric(8, 2) check (reimbursed >= 0);
