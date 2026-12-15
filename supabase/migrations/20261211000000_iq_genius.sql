-- Voodoo IQ: the permanent genius star (owner, 2026-12-11).
-- Run once in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- Not run by Claude (no production DB access). Safe to run again.
--
-- Ranks count only the last 3 ranked tests of the last 90 days, but the ★130+ genius
-- star, once earned, stays. This table remembers it: one row per player and board
-- ('LOG', 'SPA', ... a section code, or 'VIQ' = Voodoo IQ, 'NINE' = 9-Mind), written by
-- the Edge Functions (session-finish / leaderboard) the first time the board's own
-- genius check passes with a score of 130+. Rows are only ever added (the best score
-- is kept); the account deletion removes them (docs/ACCOUNT_DELETION.md).
-- Deploy the functions first or after: they ignore the table while it does not exist.

create table if not exists public.iq_genius (
  user_id   uuid        not null references auth.users (id) on delete cascade,
  board     text        not null check (char_length(board) between 2 and 8),
  score     integer     not null,
  earned_at timestamptz not null default now(),
  primary key (user_id, board)
);

-- Only the Edge Functions (service role) read and write it.
alter table public.iq_genius enable row level security;
revoke all on public.iq_genius from anon, authenticated;
