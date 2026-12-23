-- ONLY IF NEEDED: undoes iq_reset_lujan6666.sql (puts every removed score back exactly as it was).
insert into public.section_scores select * from iq_reset_20261222.removed
on conflict (session_id, sec) do nothing
returning session_id, sec;
