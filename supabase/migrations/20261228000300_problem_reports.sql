-- What went wrong in the app: a message from "Signaler un problème", or an error it
-- noted by itself. Without this, a crash at someone else's goes unnoticed.
--
-- Write-only: nobody reads it from the app, not even who wrote it. It is read in the
-- project's dashboard.
create table public.problem_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Null for an error noted by the app.
  message text check (length(message) between 1 and 4000),
  -- The errors, as the app describes them.
  details text check (length(details) <= 12000),
  -- "1.6.0", and "android" or "web, iOS".
  version text check (length(version) <= 40),
  platform text check (length(platform) <= 40),
  created_at timestamptz not null default now(),
  constraint problem_reports_content_check check (message is not null or details is not null)
);

create index problem_reports_user_id_idx on public.problem_reports (user_id);

alter table public.problem_reports enable row level security;

create policy "problem_reports_own_insert" on public.problem_reports
  for insert to authenticated
  with check (user_id = (select auth.uid()));

revoke all on public.problem_reports from anon, authenticated;
grant insert on public.problem_reports to authenticated;
