-- The reminders of those who follow them in their phone's calendar: a browser can't plan
-- a notification. The app writes the file each time they change.
--
-- Public, because a calendar app can't sign in: a file opens with its link, whose name
-- can't be guessed. Nobody can list the files of someone else. Stored under <user id>/.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('calendars', 'calendars', true, 524288, array['text/calendar'])
on conflict (id) do nothing;

create policy "calendars_owner_all" on storage.objects
  for all to authenticated
  using (bucket_id = 'calendars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'calendars' and (storage.foldername(name))[1] = auth.uid()::text);
