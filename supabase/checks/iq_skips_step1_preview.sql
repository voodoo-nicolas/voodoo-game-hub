-- IQ Test: Music / Body sections that were SKIPPED but scored as all wrong. STEP 1 of 3: preview.
-- Changes no score. Run by the owner in the Supabase SQL editor (Claude has no production access).
--
-- Until pack v25 (2026-12-22) "Skip musical / body questions" sent each question as unanswered and
-- the server scored it wrong. Those automatic skips are stored with ms = 0. A section is listed when
-- it is in a ranked all-mixed test, NOTHING in it was right, and from the first 0 ms answer on every
-- answer is wrong at 0 ms (Body: 2 or more, and only since 2026-11-30, when its Skip button came:
-- a real false start can also read 0 ms). Sections with some right answers are never touched.
-- The list is kept in the private schema iq_skips_20261222, which the app can't reach.
begin;
create schema iq_skips_20261222;
revoke all on schema iq_skips_20261222 from public;
create table iq_skips_20261222.removed as
with a as (
  select r.session_id, r.sec, r.seq, r.u, r.ms, s.started_at,
         min(r.seq) filter (where r.u = 0 and r.ms = 0) over (partition by r.session_id, r.sec) as z
  from public.responses r join public.sessions s on s.id = r.session_id
  where s.mode = 'iq' and s.ranked and s.scope = 'ALL' and s.status <> 'live'
    and r.sec in ('MUS', 'KIN') and r.answered_at is not null
), hit as (
  select session_id, sec from a group by session_id, sec, started_at
  having sum(u) = 0 and count(*) filter (where ms = 0) >= case when sec = 'KIN' then 2 else 1 end
     and bool_and(z is not null and (seq < z or ms = 0))
     and (sec = 'MUS' or started_at >= '2026-11-30')
)
select ss.* from public.section_scores ss join hit using (session_id, sec);
commit;

-- Each player and section: tests to take out, and the board score before and after (empty = no
-- longer on that board until they play the section)
with rows_ as (
  select ss.*, r.session_id is not null as gone
  from public.section_scores ss left join iq_skips_20261222.removed r on r.session_id = ss.session_id and r.sec = ss.sec
  where exists (select 1 from iq_skips_20261222.removed x where x.user_id = ss.user_id and x.sec = ss.sec)
), v as (
  select 'before' as w, * from rows_ union all select 'after', * from rows_ where not gone
), k as (
  select *, row_number() over (partition by w, user_id, sec order by created_at desc) as rn from v where not coalesce(flagged, false)
), c as (  -- irt.ts combine(), last 3 tests
  select w, user_id, sec, round((100 + 15 * sum(theta::float8 / se::float8 ^ 2) / (1 + sum(greatest(0, 1 / se::float8 ^ 2 - 1))))::numeric)::int as iq
  from k where rn <= 3 group by w, user_id, sec
)
select p.nick, r.sec, count(*) as tests_removed, sum(r.n) as skipped_answers,
       max(b.iq) as board_before, max(f.iq) as board_after
from iq_skips_20261222.removed r join public.profiles p on p.id = r.user_id
left join c b on b.w = 'before' and b.user_id = r.user_id and b.sec = r.sec
left join c f on f.w = 'after' and f.user_id = r.user_id and f.sec = r.sec
group by p.nick, r.user_id, r.sec order by p.nick, r.sec;
