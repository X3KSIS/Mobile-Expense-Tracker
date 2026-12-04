-- Fixed budgets: costs paid in one go each pay cycle (rent, Netflix,
-- Spotify). The app shows them as paid or not paid instead of spreading
-- them per day, and keeps what is still unpaid aside from what is safe to
-- spend until payday. Existing budgets stay day-to-day (false).

alter table public.budgets
  add column if not exists fixed boolean not null default false;
