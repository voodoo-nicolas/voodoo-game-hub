-- IQ Test: reset Lujan6666's Existential (EXI), Spatial (SPA) and Body (KIN) scores (owner, 2026-12-22:
-- the player says someone else played those tests). Run once in the Supabase SQL editor.
--
-- Takes ALL their saved scores in those 3 sections off the boards, old ones too, so each starts fresh.
-- No other player or section is touched; the tests and answers stay. Voodoo IQ needs Spatial, so it
-- is empty until they play Spatial again. The rows are kept in the private schema iq_reset_20261222
-- (the app can't reach it); iq_reset_lujan6666_undo.sql puts them back.
-- Result: one line per section, rows removed and rows left (left must be 0 for EXI, KIN, SPA).
begin;
do $$ begin
  if (select count(*) from public.profiles where nick = 'Lujan6666') <> 1 then
    raise exception 'Expected exactly one player called Lujan6666: nothing was changed';
  end if;
end $$;
create schema iq_reset_20261222;
revoke all on schema iq_reset_20261222 from public;
create table iq_reset_20261222.removed as
select ss.* from public.section_scores ss join public.profiles p on p.id = ss.user_id
where p.nick = 'Lujan6666' and ss.sec in ('EXI', 'SPA', 'KIN');
delete from public.section_scores ss using iq_reset_20261222.removed r
where ss.session_id = r.session_id and ss.sec = r.sec;
commit;

select s.sec,
       (select count(*) from iq_reset_20261222.removed r where r.sec = s.sec) as removed,
       (select count(*) from public.section_scores ss join public.profiles p on p.id = ss.user_id
        where p.nick = 'Lujan6666' and ss.sec = s.sec) as left_
from unnest(array['EXI','KIN','SPA','INT','LIN','LOG','MUS','NAT','SELF']) with ordinality as s(sec, o)
order by s.o;
