-- Treatments over several days that skip some, what is left of the box, and what it cost.

-- One day out of two, or some days of the week (1 is Monday). Their times are kept apart
-- from dose_times, which means "every day": a version of the app from before reads that
-- column alone, and would ask for a tablet on the days without one. It sees such a
-- treatment as given once, and asks for nothing.
alter table public.treatments
  add column spaced_times time[],
  add column every_days smallint check (every_days between 2 and 31),
  add column weekdays smallint[],
  add constraint treatments_spaced_times_check check (
    cardinality(spaced_times) between 1 and 6 and array_position(spaced_times, null) is null
  ),
  add constraint treatments_weekdays_check check (
    cardinality(weekdays) between 1 and 6
    and array_position(weekdays, null) is null
    and weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]
  ),
  -- Which days, in one way only, for the times that need it.
  add constraint treatments_days_check check (
    num_nonnulls(every_days, weekdays) = num_nonnulls(spaced_times)
    and num_nonnulls(dose_times, spaced_times) <= 1
  ),
  drop constraint treatments_last_day_check,
  add constraint treatments_last_day_check check (
    last_day is null
    or (num_nonnulls(dose_times, spaced_times) = 1 and last_day >= date_given)
  );

-- What is left, in whatever amount counts it: tablets, ml, or else doses. stock_per_dose is
-- how much of it goes each time.
alter table public.treatments
  add column stock numeric(6, 2) check (stock >= 0),
  add column stock_per_dose numeric(6, 2) not null default 1 check (stock_per_dose > 0),
  -- In euros.
  add column price numeric(8, 2) check (price >= 0);

-- Counted here rather than by the app: a dose is also ticked by the widget, by someone
-- else of the household, and by versions of the app that know nothing about stocks.
create function public.count_treatment_stock()
  returns trigger
  language plpgsql
  security invoker
  set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    -- Never below nothing: it was wrong, and the dose was given all the same.
    update public.treatments
    set stock = greatest(stock - stock_per_dose, 0)
    where id = new.treatment_id and stock is not null;
  else
    update public.treatments
    set stock = stock + stock_per_dose
    where id = old.treatment_id and stock is not null;
  end if;
  return null;
end;
$$;
revoke execute on function public.count_treatment_stock() from public, anon, authenticated;

create trigger treatment_doses_count_stock
  after insert or delete on public.treatment_doses
  for each row execute function public.count_treatment_stock();

-- Adds a box to what is left. In one step: a dose may be ticked at the same time.
create function public.restock_treatment(treatment uuid, bought numeric)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.treatments
  set stock = coalesce(stock, 0) + bought
  where id = treatment and bought > 0;
$$;
revoke execute on function public.restock_treatment(uuid, numeric) from public, anon;
grant execute on function public.restock_treatment(uuid, numeric) to authenticated;

-- Same as before, with the new columns.
create or replace function public.renew_treatment(previous_id uuid, renewed jsonb)
  returns void
  language sql
  security invoker
  set search_path = ''
as $$
  update public.treatments
  set next_due_date = null, snoozed_until = null
  where id = previous_id;

  insert into public.treatments
    (id, pet_id, type, name, date_given, next_due_date, notes, reference, amount, dose_times,
     last_day, spaced_times, every_days, weekdays, stock, stock_per_dose, price)
  select
    coalesce(r.id, gen_random_uuid()),
    r.pet_id, r.type, r.name, r.date_given, r.next_due_date, r.notes, r.reference,
    r.amount, r.dose_times, r.last_day, r.spaced_times, r.every_days, r.weekdays,
    r.stock, coalesce(r.stock_per_dose, 1), r.price
  from jsonb_populate_record(null::public.treatments, renewed) r
  on conflict (id) do nothing;
$$;
