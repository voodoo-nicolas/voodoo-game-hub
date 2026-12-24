-- Comp list (owner 2026-12-23): accounts that always have full access, in the hub and in
-- every standalone app, with no purchase. One server check answers "full access?":
-- store_status() now also returns a live 'hub' entitlement (product_id 'comp') when the
-- caller's email is on this list, so every app that already asks store_status (the hub's
-- store, the standalone apps' hub-member unlock) treats a comp account as a subscriber.
-- No app update is needed to add or remove an account.
--
-- The addresses are NOT in this file or anywhere in the repo. The owner loads them with the
-- private file next to the board (COMP_ACCOUNTS_load.sql), or by hand:
--   insert into public.store_comp (email) values (lower('someone@example.com')) on conflict do nothing;
--   delete from public.store_comp where email = lower('someone@example.com');
-- Emails are kept lower-case and matched lower-case. An account does not have to exist yet:
-- the comp starts the moment someone signs in with a listed address.
--
-- Run once in the SQL editor (safe to run again).

create table if not exists public.store_comp (
  email    text primary key check (email = lower(email)),
  note     text,
  added_at timestamptz not null default now()
);
-- Nobody reads or writes it from an app: no policies. Only the SQL editor (owner) and the
-- security-definer function below see it.
alter table public.store_comp enable row level security;
revoke all on table public.store_comp from anon, authenticated;

create or replace function public.store_status()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'now', extract(epoch from now())::bigint,
    'trials', coalesce((
      select jsonb_object_agg(game, extract(epoch from started_at)::bigint)
      from store_trials where user_id = auth.uid()), '{}'::jsonb),
    'entitlements', coalesce((
      select jsonb_agg(jsonb_build_object(
               'product_id', product_id, 'kind', kind, 'game', game, 'state', state,
               'expires', case when expires_at is null then null
                               else extract(epoch from expires_at)::bigint end))
      from store_entitlements
      where user_id = auth.uid()
        and (state = 'grace'
             or (state in ('active', 'canceled') and (expires_at is null or expires_at > now())))),
      '[]'::jsonb)
      || case when exists (
                select 1 from auth.users u join store_comp c on c.email = lower(u.email)
                where u.id = auth.uid())
              then jsonb_build_array(jsonb_build_object(
                     'product_id', 'comp', 'kind', 'hub', 'game', null, 'state', 'active', 'expires', null))
              else '[]'::jsonb end
  );
$$;

revoke all on function public.store_status() from public, anon;
grant execute on function public.store_status() to authenticated;
