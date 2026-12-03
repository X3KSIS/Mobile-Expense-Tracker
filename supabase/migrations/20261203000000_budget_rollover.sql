-- Budget rollover: when set, what is left of a budget at payday (or what
-- went over) carries into the next pay cycle's limit. Holds the start of
-- the pay cycle in which carrying over was switched on; null means the
-- budget starts fresh every cycle.

alter table public.budgets
  add column if not exists rollover_from timestamptz;
