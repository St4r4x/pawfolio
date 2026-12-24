-- Lets users delete their own account from the app, as Google Play requires.
-- Everything they own goes away with it, through "on delete cascade". Their
-- files don't: the app deletes them first, through the storage API, which is
-- the only way Supabase allows.
create function public.delete_account()
  returns void
  language sql
  -- Users have no rights on auth.users themselves. This only ever reaches the
  -- row of whoever is calling.
  security definer
  set search_path = ''
as $$
  delete from auth.users where id = auth.uid();
$$;

revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
