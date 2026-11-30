-- Delete account: the signed-in user deletes their own account.
--
-- The app checks the password first (by signing in again) and removes the
-- profile photo from storage, then calls delete_account. Deleting the
-- auth user removes every row of theirs, since each table references
-- auth.users with on delete cascade.

create or replace function public.delete_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'not_signed_in';
  end if;
  delete from auth.users where id = me;
end;
$$;

revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
