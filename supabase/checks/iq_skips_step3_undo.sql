-- STEP 3 of 3, ONLY IF NEEDED: undo step 2 (puts every removed row back exactly as it was).
insert into public.section_scores select * from iq_skips_20261222.removed
on conflict (session_id, sec) do nothing
returning session_id, sec;
