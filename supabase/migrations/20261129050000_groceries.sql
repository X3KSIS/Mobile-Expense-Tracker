-- Groceries: the shopping list, and what each item cost at a shop on a
-- day (the price tracker).

create table public.grocery_items (
  user_id     uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  id          text not null,
  name        text not null check (length(trim(name)) > 0),
  quantity    numeric(12, 3) not null default 1 check (quantity > 0),
  unit        text,
  checked     boolean not null default false,
  price       numeric(14, 2) check (price is null or price >= 0),
  added_at    timestamptz not null,
  modified_at timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false,
  primary key (user_id, id)
);

create table public.price_records (
  user_id        uuid not null default auth.uid()
                   references auth.users (id) on delete cascade,
  id             text not null,
  item_name      text not null check (length(trim(item_name)) > 0),
  item_key       text not null,
  shop           text not null,
  price          numeric(14, 2) not null check (price >= 0),
  quantity       numeric(12, 3) not null default 1 check (quantity > 0),
  unit           text,
  recorded_at    timestamptz not null,
  transaction_id text,
  modified_at    timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted        boolean not null default false,
  primary key (user_id, id)
);

create trigger grocery_items_sync_guard before insert or update
  on public.grocery_items for each row execute function public.sync_guard();
create trigger price_records_sync_guard before insert or update
  on public.price_records for each row execute function public.sync_guard();

create index grocery_items_user_updated on public.grocery_items (user_id, updated_at);
create index price_records_user_updated on public.price_records (user_id, updated_at);
create index price_records_user_item on public.price_records (user_id, item_key);

alter table public.grocery_items enable row level security;
alter table public.price_records enable row level security;

-- This project grants nothing by default.
grant select, insert, update on public.grocery_items to authenticated;
grant select, insert, update on public.price_records to authenticated;

create policy "Own rows: read" on public.grocery_items
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.grocery_items
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.grocery_items
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Own rows: read" on public.price_records
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.price_records
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.price_records
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
