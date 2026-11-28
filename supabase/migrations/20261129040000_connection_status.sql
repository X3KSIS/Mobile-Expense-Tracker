-- Connection status preference: whether Home shows if the app can reach
-- the account (a green or red mark next to the name).

alter table public.profiles
  add column show_connection_status boolean not null default true;
