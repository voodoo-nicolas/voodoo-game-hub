-- Viral Gaming Hub: racing ghosts (Road Rage first, 2026-12-26). A player's best Time Trial run on each track, so
-- that others can race the world's fastest and the dev team's fastest.
-- Run once in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- Not run by Claude (no production DB access). Safe to run again.
--
-- WHO IS ON THE DEV TEAM: add each account once (by the email it signed up with):
--   insert into public.dev_team (user_id, note)
--     select id, 'name' from auth.users where email = 'someone@example.com'
--     on conflict do nothing;
--
-- Clients never touch the tables (RLS on, no policies); they use two functions, as themselves:
--   race_ghost_put(game, track, ms, data) -> 'ok' | 'slower' | 'no'
--   race_ghosts_top(game, track)          -> {"world": {ms, data, name, me}, "dev": {...}, "mine": {ms, data}}
-- `data` is the run itself (places on the track, no personal data). The server cannot drive the run again, so a
-- cheater could send a made-up one: the length check below only stops the crude ones. To remove a run:
--   delete from public.race_ghosts where user_id = '...' and track = '...';
-- Rows go when the account is deleted (on delete cascade; also in delete-account and docs/ACCOUNT_DELETION.md).

create table if not exists public.dev_team (
  user_id   uuid        primary key references auth.users (id) on delete cascade,
  note      text        not null default '',
  added_at  timestamptz not null default now()
);
alter table public.dev_team enable row level security;
revoke all on public.dev_team from anon, authenticated;

create table if not exists public.race_ghosts (
  user_id     uuid        not null references auth.users (id) on delete cascade,
  game        text        not null check (char_length(game) between 1 and 40),
  track       text        not null check (char_length(track) between 1 and 40),
  ms          int         not null check (ms between 20000 and 1200000),
  data        text        not null check (char_length(data) between 20 and 90000),
  updated_at  timestamptz not null default now(),
  primary key (user_id, game, track)
);
create index if not exists race_ghosts_best_idx on public.race_ghosts (game, track, ms);
alter table public.race_ghosts enable row level security;
revoke all on public.race_ghosts from anon, authenticated;

create or replace function public.race_ghost_put(p_game text, p_track text, p_ms int, p_data text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid := auth.uid();
  bytes int;
begin
  if me is null or p_ms is null or p_ms not between 20000 and 1200000
     or p_game is distinct from 'road_rage' or p_track !~ '^[a-z]{2,20}/[0-9]{1,3}$'
     or p_data !~ '^[0-9]{2,6}:[A-Za-z0-9+/=]+$' or char_length(p_data) > 90000 then
    return 'no';
  end if;
  -- a point is 14 bytes, one every 0.2 s: the run must be as long as its time says
  bytes := split_part(p_data, ':', 1)::int;
  if abs(bytes / 14.0 * 200 - p_ms) > 1500 then
    return 'no';
  end if;
  insert into race_ghosts as g (user_id, game, track, ms, data) values (me, p_game, p_track, p_ms, p_data)
  on conflict (user_id, game, track) do update
    set ms = excluded.ms, data = excluded.data, updated_at = now()
    where g.ms > excluded.ms;
  return case when found then 'ok' else 'slower' end;
end;
$$;

create or replace function public.race_ghosts_top(p_game text, p_track text)
returns jsonb
language sql
security definer
set search_path = public
stable
as $$
  select jsonb_build_object(
    'world', (select jsonb_build_object('ms', g.ms, 'data', g.data, 'name', coalesce(c.display_name, 'Player'), 'me', g.user_id = auth.uid())
              from race_ghosts g left join player_cards c on c.user_id = g.user_id
              where g.game = p_game and g.track = p_track order by g.ms, g.updated_at limit 1),
    'dev',   (select jsonb_build_object('ms', g.ms, 'data', g.data, 'name', coalesce(c.display_name, 'Player'), 'me', g.user_id = auth.uid())
              from race_ghosts g join dev_team d on d.user_id = g.user_id left join player_cards c on c.user_id = g.user_id
              where g.game = p_game and g.track = p_track order by g.ms, g.updated_at limit 1),
    'mine',  (select jsonb_build_object('ms', g.ms, 'data', g.data)
              from race_ghosts g where g.game = p_game and g.track = p_track and g.user_id = auth.uid()));
$$;

revoke all on function public.race_ghost_put(text, text, int, text), public.race_ghosts_top(text, text) from public, anon;
grant execute on function public.race_ghost_put(text, text, int, text), public.race_ghosts_top(text, text) to authenticated;
