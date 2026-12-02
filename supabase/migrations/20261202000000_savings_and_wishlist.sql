-- Savings and the wishlist.
--
-- Savings: wallets gain the kind 'savings', the locked wallet the user can
-- set up (at most one each). The app opens it only with the phone's
-- fingerprint or screen lock.
--
-- Wishlist: things the user is saving up for, ticked off with the expense
-- that recorded the purchase.

alter table public.wallets drop constraint if exists wallets_kind_check;
alter table public.wallets add constraint wallets_kind_check
  check (kind in ('cash', 'mobileMoney', 'bank', 'savings'));

-- One savings wallet per user (deleted rows don't count).
create unique index wallets_one_savings_per_user
  on public.wallets (user_id)
  where kind = 'savings' and not deleted;

create table public.wish_items (
  user_id        uuid not null default auth.uid()
                   references auth.users (id) on delete cascade,
  id             text not null,
  name           text not null check (length(trim(name)) > 0),
  price          numeric(14, 2) not null check (price > 0),
  icon           text not null default 'wish',
  note           text,
  added_at       timestamptz not null,
  bought_at      timestamptz,
  transaction_id text,
  modified_at    timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  deleted        boolean not null default false,
  primary key (user_id, id)
);

create trigger wish_items_sync_guard before insert or update
  on public.wish_items for each row execute function public.sync_guard();

create index wish_items_user_updated on public.wish_items (user_id, updated_at);

alter table public.wish_items enable row level security;

-- This project grants nothing by default.
grant select, insert, update on public.wish_items to authenticated;

create policy "Own rows: read" on public.wish_items
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.wish_items
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.wish_items
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
