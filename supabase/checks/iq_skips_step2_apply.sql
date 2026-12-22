-- STEP 2 of 3: take the skipped Music / Body sections listed by step 1 off the boards.
-- Deletes only those section_scores rows. Tests and answers stay; step 3 puts the rows back.
delete from public.section_scores ss using iq_skips_20261222.removed r
where ss.session_id = r.session_id and ss.sec = r.sec
returning (select nick from public.profiles where id = ss.user_id) as nick, ss.sec, ss.day, ss.n;
