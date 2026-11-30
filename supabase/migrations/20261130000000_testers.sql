-- Viral Gaming Hub: the hidden "In development" category (owner 2026-11-30). Games whose
-- manifest "category" is "dev" show only to accounts listed here.
-- Run once in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- Not run by Claude (no production DB access). Safe to run again.
--
-- Add a tester (by the email they signed up with), in the SQL Editor:
--   insert into public.testers (user_id, note)
--     select id, 'name or why' from auth.users where email = 'someone@example.com'
--     on conflict do nothing;
-- Remove one:
--   delete from public.testers where user_id = (select id from auth.users where email = 'someone@example.com');
--
-- The app calls am_tester() after sign-in; until this runs nobody sees the dev category.
-- Rows go when the account is deleted (on delete cascade; also listed in docs/ACCOUNT_DELETION.md).

create table if not exists public.testers (
  user_id    uuid        primary key references auth.users (id) on delete cascade,
  note       text        not null default '',
  added_at   timestamptz not null default now()
);

alter table public.testers enable row level security;
revoke all on public.testers from anon, authenticated;   -- only the dashboard / service role edits it

-- Am I a tester? true / false.
create or replace function public.am_tester()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (select 1 from public.testers where user_id = auth.uid());
$$;

revoke all on function public.am_tester() from public, anon;
grant execute on function public.am_tester() to authenticated;
