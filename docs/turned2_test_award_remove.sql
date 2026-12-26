-- For the owner to run by hand (Supabase > SQL editor). Optional.
-- 2026-12-25: a test bot for the new 3D game "Turned" (id turned2) ran on the owner's PC while signed in, so one badge
-- ("Clues found: 1") was sent to the owner's account. The game is not released, so no real player can have a turned2 badge yet:
-- run this BEFORE the first release of turned2, never after.

-- 1. look first: this should show one row
select user_id, game_id, challenge_id, title, xp, earned_at from public.player_awards where game_id = 'turned2';

-- 2. take it out and set that account's Viral XP right again
with gone as (
  delete from public.player_awards where game_id = 'turned2' returning user_id
), who as (
  select distinct user_id from gone
)
update public.player_cards c
   set viral_power = (select coalesce(sum(a.xp), 0) from public.player_awards a where a.user_id = c.user_id and a.game_id <> 'turned2')
  from who
 where c.user_id = who.user_id;
