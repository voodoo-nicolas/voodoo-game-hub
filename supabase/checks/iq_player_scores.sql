-- One player's IQ tests next to what the leaderboard makes of them. READ ONLY: changes nothing.
-- Run in the Supabase SQL editor (Claude has no production access). Put the nick on the next line;
-- it matches any nick that contains it, so a second account shows up too.
--
-- First the BOARD rows: the score the boards show now (VIQ = Logic + Spatial + Verbal), the same
-- maths as supabase/functions/_shared/standings.ts. Then every test and section, newest first:
--   on_board = this row is one of the 3 newest unflagged ranked tests of its section (what counts)
--   why_not  = why it does not count (practice, flagged, older than the last 3, no saved score)
--   right_ / answers = stored answers; fast_wrong = wrong in under 1.5 s (tapping through)
--   no_time  = wrong at or over the question's time limit; left_app / too_fast = whole-test counts
with who as (
  select id, nick from public.profiles where nick ilike '%lujan6666%'
),
saved as (
  select ss.*, row_number() over (partition by ss.user_id, ss.sec, coalesce(ss.flagged, false) order by ss.created_at desc) as rn
  from public.section_scores ss join who on who.id = ss.user_id
),
sec_now as (  -- irt.ts combine()
  select user_id, sec, count(*) as tests, sum(n) as n,
         sum(theta::float8 / (se::float8 ^ 2)) / (1 + sum(greatest(0, 1 / (se::float8 ^ 2) - 1))) as theta,
         1 / sqrt(1 + sum(greatest(0, 1 / (se::float8 ^ 2) - 1))) as se
  from saved where not coalesce(flagged, false) and rn <= 3 group by user_id, sec
),
viq_now as (  -- irt.ts composite(), r = 0.5
  select user_id, sum(tests) as tests, sum(n) as n, sum(theta) / sqrt(6) as theta, sqrt(sum(se * se)) / sqrt(6) as se
  from sec_now where sec in ('LOG', 'SPA', 'LIN') group by user_id having count(*) = 3
),
board as (
  select user_id, 'VIQ' as sec, tests, n, theta, se from viq_now
  union all select user_id, sec, tests, n, theta, se from sec_now
),
ans as (
  select r.session_id, r.sec, count(*) as answers, sum(r.u)::int as right_,
         count(*) filter (where r.u = 0 and r.ms < 1500) as fast_wrong,
         count(*) filter (where r.u = 0 and r.ms >= (r.answer_key->>'maxMs')::float8) as no_time
  from public.responses r join public.sessions s on s.id = r.session_id join who on who.id = s.user_id
  where r.answered_at is not null group by r.session_id, r.sec
),
shown as (  -- every section of every finished IQ test, practice too, as the results screen showed it
  select s.id as session_id, s.user_id, s.started_at, s.scope, s.dur_s, s.ranked, s.status, s.lang, s.flags, s.result, e.key as sec, e.value as r
  from public.sessions s join who on who.id = s.user_id
  cross join lateral jsonb_each(coalesce(s.result->'secs', '{}'::jsonb)) e
  where s.mode = 'iq'
)
select 'BOARD' as what, who.nick, null::text as started, b.sec, round((100 + 15 * b.theta)::numeric)::int as iq,
       round((15 * b.se)::numeric, 1) as plus_minus, b.n::int as n, null::int as right_, null::int as answers,
       null::int as fast_wrong, null::int as no_time, null::int as left_app, null::int as too_fast,
       null::boolean as on_board, b.tests || ' tests counted' as why_not, null::text as test, null::text as ended, null::text as session
from board b join who on who.id = b.user_id
union all
select 'TEST', who.nick, to_char(t.started_at, 'YYYY-MM-DD HH24:MI'), t.sec,
       round((100 + 15 * coalesce(v.theta::float8, (t.r->>'theta')::float8))::numeric)::int,
       round((15 * coalesce(v.se::float8, (t.r->>'se')::float8))::numeric, 1),
       coalesce(v.n, (t.r->>'n')::int), a.right_, a.answers::int, a.fast_wrong::int, a.no_time::int,
       (t.flags->>'hidden')::int, (t.flags->>'rapid')::int,
       v.session_id is not null and not coalesce(v.flagged, false) and v.rn <= 3,
       case when not t.ranked then 'practice' when v.session_id is null then 'no saved score'
            when v.flagged then 'flagged' || case when (t.r->>'misfit')::boolean then ' (odd pattern)' else '' end
            when v.rn > 3 then 'older than the last 3' else '' end,
       t.scope || ' ' || case when t.dur_s = 0 then 'endless' else t.dur_s || ' s' end || ' ' || t.lang,
       t.status || ' / ' || coalesce(t.result->>'reason', '?') || case when t.result ? 'rescored' then ' / rescored' else '' end,
       left(t.session_id::text, 8)
from shown t join who on who.id = t.user_id
left join saved v on v.session_id = t.session_id and v.sec = t.sec
left join ans a on a.session_id = t.session_id and a.sec = t.sec
order by 1, 2, 3 desc nulls first, 4;
