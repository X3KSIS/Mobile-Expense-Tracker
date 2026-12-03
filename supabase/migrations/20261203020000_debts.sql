-- Debt tracking: money the user owes and is owed, and the repayments.
-- Optional (profiles.debts_enabled); the app opens it only with the
-- phone's fingerprint or screen lock.

alter table public.profiles
  add column if not exists debts_enabled boolean not null default false;

create table public.debts (
  user_id     uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  id          text not null,
  person      text not null check (length(trim(person)) > 0),
  direction   text not null check (direction in ('iOwe', 'owedToMe')),
  amount      numeric(14, 2) not null check (amount > 0),
  started_at  timestamptz not null,
  due_date    timestamptz,
  note        text,
  closed_at   timestamptz,
  modified_at timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false,
  primary key (user_id, id)
);

create table public.debt_payments (
  user_id     uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  id          text not null,
  debt_id     text not null,
  amount      numeric(14, 2) not null check (amount > 0),
  date        timestamptz not null,
  note        text,
  modified_at timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted     boolean not null default false,
  primary key (user_id, id)
);

create trigger debts_sync_guard before insert or update
  on public.debts for each row execute function public.sync_guard();
create trigger debt_payments_sync_guard before insert or update
  on public.debt_payments for each row execute function public.sync_guard();

create index debts_user_updated on public.debts (user_id, updated_at);
create index debt_payments_user_updated
  on public.debt_payments (user_id, updated_at);

alter table public.debts enable row level security;
alter table public.debt_payments enable row level security;

-- This project grants nothing by default.
grant select, insert, update on public.debts to authenticated;
grant select, insert, update on public.debt_payments to authenticated;

create policy "Own rows: read" on public.debts
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.debts
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.debts
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Own rows: read" on public.debt_payments
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.debt_payments
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Own rows: update" on public.debt_payments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
