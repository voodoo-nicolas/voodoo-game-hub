-- One-time items and owned games (owner 2026-12-31; docs/BILLING.md "One-time items", "Owned games").
-- First user: Chess 3D's sets.
--   kind 'item': a product bought once in the hub app and kept (chess_set_<id>). NOT part of the subscription.
--   kind 'solo': the full version of a game's own Play app (inkninja_unlock...), told to the hub account so
--                "owns this game" can open something in the hub (a chess set). It opens nothing else.
-- store_status() needs no change: it already returns every live row with its kind, and an app older than
-- these kinds ignores them (it only knows 'hub' and 'game').
-- A refund revokes the row by its purchase token (play-rtdn), for both kinds.
--
-- Run once in the SQL editor (safe to run again). Then deploy the functions:
--   supabase functions deploy purchase-verify play-rtdn owned-code delete-account

alter table public.store_entitlements drop constraint if exists store_entitlements_kind_check;
alter table public.store_entitlements add constraint store_entitlements_kind_check
  check (kind in ('game', 'hub', 'item', 'solo'));
-- the unnamed rule "a game row names its game" from the first store migration, now for both game kinds
do $$
declare c record;
begin
  for c in select conname from pg_constraint
           where conrelid = 'public.store_entitlements'::regclass and contype = 'c'
             and pg_get_constraintdef(oid) like '%game IS NOT NULL%' loop
    execute format('alter table public.store_entitlements drop constraint %I', c.conname);
  end loop;
end $$;
alter table public.store_entitlements add constraint store_entitlements_game_named
  check ((kind in ('game', 'solo')) = (game is not null));

-- Codes that carry "bought in the game's own app" to a hub account (function owned-code).
-- One row per purchase; redeemed by one account, for good.
create table if not exists public.store_owned_codes (
  code           text        primary key,
  product_id     text        not null,
  game           text        not null,
  purchase_token text        not null unique,
  order_id       text,
  created_at     timestamptz not null default now(),
  redeemed_by    uuid        references auth.users (id) on delete set null,
  redeemed_at    timestamptz
);
-- Only the Edge Functions (service role) read or write it: no policies.
alter table public.store_owned_codes enable row level security;
revoke all on table public.store_owned_codes from anon, authenticated;
