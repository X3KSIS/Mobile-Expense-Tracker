-- Fixes from Supabase's Security Advisor (4 Dec 2026). Safe to run again.

-- sync_guard ran with the caller's search_path, so a schema earlier in
-- the path could shadow what it calls. It only uses built-ins
-- (clock_timestamp), which are always found, so pinning it changes nothing
-- else.
alter function public.sync_guard() set search_path = '';

-- handle_new_user runs as a trigger when an account is created. Nobody
-- needs to call it through the API; the trigger still fires without these
-- grants.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- Check: true, true when applied.
select
  (select proconfig @> array['search_path=""']
     from pg_proc where oid = 'public.sync_guard()'::regprocedure)
    as sync_guard_pinned,
  not has_function_privilege('authenticated', 'public.handle_new_user()', 'execute')
    and not has_function_privilege('anon', 'public.handle_new_user()', 'execute')
    as handle_new_user_private;
