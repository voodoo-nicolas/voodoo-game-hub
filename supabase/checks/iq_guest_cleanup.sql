-- IQ Test guests (anonymous sign-ins made by the game for the free test, since 2026-12-23).
-- Optional housekeeping: removes guests not seen for 90 days, with their tests.
-- Run in the SQL editor when the guest rows pile up. Step 1 only counts.

-- 1. how many would go
select count(*) as old_guests from auth.users
 where is_anonymous and coalesce(last_sign_in_at, created_at) < now() - interval '90 days';

-- 2. remove them (answers, tests, profile, then the guest itself)
begin;
create temp table old_guests on commit drop as
  select id from auth.users
   where is_anonymous and coalesce(last_sign_in_at, created_at) < now() - interval '90 days';
delete from public.responses      where session_id in (select s.id from public.sessions s where s.user_id in (select id from old_guests));
delete from public.section_scores where user_id in (select id from old_guests);
delete from public.sessions       where user_id in (select id from old_guests);
delete from public.profiles       where id in (select id from old_guests);
delete from auth.users            where id in (select id from old_guests);
commit;
