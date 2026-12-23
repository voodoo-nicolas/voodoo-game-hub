-- Viral Gaming Hub: every account that exists TODAY gets the whole hub free for 1 year
-- (owner, 2026-12-11). Claude has no production DB access: run it yourself in the
-- Supabase dashboard (SQL Editor -> New query -> paste -> Run).
--
-- RUN FIRST (once): supabase/migrations/20261005000000_store.sql. It creates the
-- store_entitlements / store_trials tables this file writes to. Without it you get
-- "relation public.store_entitlements does not exist" (seen 2026-12-11: the store
-- migration had never been run). That file is safe to run again.
--
-- What it does: one store_entitlements row per account, kind 'hub', source 'grant',
-- product 'grant_all_1y', expiring one year from the moment you run it. The app already
-- unlocks every game while a live hub entitlement exists (Store.access), and it ends by
-- itself on expires_at. No schema change. Plays nicely with a real subscription (both
-- rows can exist; either one unlocks).
--
-- Safe to run again: accounts that already have the grant are skipped (it never
-- extends or duplicates it).
--
-- STEP 1 (preview, changes nothing): how many accounts would get it?
--   select count(*) from auth.users u
--   where not exists (select 1 from public.store_entitlements e
--                     where e.user_id = u.id and e.product_id = 'grant_all_1y');
--
-- STEP 2: the grant.
insert into public.store_entitlements (user_id, product_id, kind, state, expires_at, source)
select u.id, 'grant_all_1y', 'hub', 'active', now() + interval '1 year', 'grant'
from auth.users u
where not exists (select 1 from public.store_entitlements e
                  where e.user_id = u.id and e.product_id = 'grant_all_1y');

-- STEP 3 (check): the count should match step 1.
--   select count(*), min(expires_at), max(expires_at) from public.store_entitlements
--   where product_id = 'grant_all_1y';
--
-- Undo (everything this file granted):
--   delete from public.store_entitlements where product_id = 'grant_all_1y';
--
-- NOT covered: accounts created AFTER you run this get nothing. Giving every future
-- signup a free year would need a trigger on auth.users (a schema change: ask first).
