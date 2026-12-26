-- Wakes the "push" function when there is something to announce, every five minutes: a dose is
-- announced on time, and nothing runs for nothing.
create extension if not exists pg_cron;
create extension if not exists pg_net;

create function private.wake_push_sender()
  returns void
  language sql
  security definer
  set search_path = ''
as $$
  -- It takes no order and gives nothing away: it needs no password.
  select net.http_post(url := s.url)
  from private.push_sender s
  where exists (select 1 from private.push_notices n where n.at <= now());
$$;

revoke execute on function private.wake_push_sender() from public, anon, authenticated;

select cron.schedule('push-notices', '*/5 * * * *', 'select private.wake_push_sender()');
