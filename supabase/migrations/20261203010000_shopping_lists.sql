-- Several shopping lists: lists the user adds next to the main one
-- ("Monthly shop", "Weekly top-up"). Items on the main list keep a null
-- list_id, so nothing already on the list moves.

create table public.shopping_lists (
  user_id     uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  id          text not null,
  name        text not null check (length(trim(name)) > 0),
  created_at  timestamptz not null,
  modified_at timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false,
  primary key (user_id, id)
);

create trigger shopping_lists_sync_guard before insert or update
  on public.shopping_lists for each row execute function public.sync_guard();

create index shopping_lists_user_updated
  on public.shopping_lists (user_id, updated_at);

alter table public.shopping_lists enable row level security;

-- This project grants nothing by default.
grant select, insert, update on public.shopping_lists to authenticated;

create policy "Own rows: read" on public.shopping_lists
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.shopping_lists
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.shopping_lists
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

alter table public.grocery_items add column if not exists list_id text;
