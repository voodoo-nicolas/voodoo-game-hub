# Account deletion

Google Play requires that players can delete their account both in the app and
on the web. Since 2026-11-19 **we delete everything and keep nothing** (owner
decision: no purchases exist yet, so there are no tax or refund records to keep).

## How a player deletes their account
- **In the app:** Profile → scroll to the bottom → red **Delete account** →
  read what is deleted → (optional) **Open Google Play subscriptions** to cancel
  subscriptions → type `DELETE` → confirm. The app calls the `delete-account`
  Edge Function, signs out, clears this account's local files and goes back to
  the hub home. Offline or a server error shows the reason and a **Retry**.
- **Without the app:** https://viralgamehub.github.io/delete.html → email
  Viralgamingservice@gmail.com, subject "Delete account", from (or naming) the
  account's email. We process it within **30 days**, by running the same
  deletion (Supabase dashboard → Authentication → find the user → note the id →
  call the function as that user, or delete the rows below by hand + delete the user).

Deleting the account does **not** cancel Google Play subscriptions. Google
bills them, not us. The app and the web page both say this.

## What the function deletes (`supabase/functions/delete-account/handler.ts`)
For the caller's user id, in this order. Missing tables are skipped.

| Table | Column | What it held |
|---|---|---|
| `responses` | `session_id` (the user's sessions) | IQ test answers |
| `section_scores` | `session_id`, `user_id` | IQ section scores |
| `blitz_best` | `user_id` | IQ blitz bests |
| `daily` | `user_id` | IQ daily results |
| `duel_results` | `user_id` | IQ duel results |
| `duels` | `created_by` | IQ duels the player created |
| `certificates` | `user_id` | IQ result certificates |
| `scores` | `user_id` | leaderboard rows |
| `player_awards` | `user_id` | achievements earned |
| `iq_genius` | `user_id` | permanent ★130+ IQ genius stars |
| `game_progress` | `user_id` | cloud saves / progress |
| `completion_alerts` | `user_id` | 80 % completion alerts for the owner |
| `user_favorites` | `user_id` | ★ favorites across devices (since 2026-11-20; also cascades from `auth.users`) |
| `testers` | `user_id` | hidden "In development" category access (since 2026-11-30; cascades from `auth.users`) |
| `race_ghosts` | `user_id` | Road Rage: the best Time Trial run per track, raced by others as a ghost (since 2026-12-26; cascades from `auth.users`) |
| `dev_team` | `user_id` | marks the accounts of the dev team, for their ghost (since 2026-12-26; cascades from `auth.users`) |
| `friendships` | `requester` **and** `target` | friends and friend requests, both directions |
| `game_invites` | `sender` **and** `recipient` | online game invites / room invitations, both directions |
| `chess_daily` | `white`, `black` **and** `created_by` | Chess Daily (turn-based) games and challenges the player is in; the opponent loses that game too (since 2026-11-25; also cascades from `auth.users`) |
| `store_trials` | `user_id` | free-trial start dates |
| `store_entitlements` | `user_id` | subscriptions, grants, purchase tokens, order ids |
| `store_owned_codes` | `redeemed_by` | the code that carried "bought this game in its own app" to the account (since 2026-12-31); the purchase can then be carried to another account with a new code |
| `user_purchases`, `purchase_history` | `user_id` | legacy store tables (if they still exist) |
| `founders` | `email` | founder (lifetime) list entry, if any |
| `store_comp` | `email` | the owner's comp list entry (free full access), if any (since 2026-12-23) |
| `user_consents` | `user_id` | which Terms/Privacy versions were accepted |
| `client_reports` | `user_id` | bug/feedback reports sent from the app |
| `player_cards` | `user_id` | public player card (gamer tag, avatar, presence) |
| `sessions` | `user_id` | IQ test sessions |
| `profiles` | `id` | profile (nickname, age bracket, country, language) |
| `auth.users` | id | the sign-in itself (email, password hash, Google/Facebook links), via `auth.admin.deleteUser` |
| `testers` | `user_id` | hidden "In development" category access (since 2026-11-30; cascades from `auth.users`) |

Online rooms use Supabase Realtime channels only (no table); nothing is stored.

## What is kept
**Nothing.** Retention after the request: 0 days in the live database (deleted
at once). Any Supabase backups roll over in their normal cycle (owner: confirm
the plan's backup retention -- Pro keeps daily backups 7 days, Free none);
a deleted account is never restored from them.
Google Play keeps its own order records under Google's privacy policy.

## On the phone
After a successful deletion the app removes `user://store.json`,
`awards_synced.json`, `consent.json`, `online_room.json`, `online_table.json`,
`social_prefs.json` and the sign-in session. Game saves and stats on the phone
are not account data and stay (the player can clear them in Options → Storage
or by uninstalling).

## Deploying
```
supabase functions deploy delete-account
```
Keep JWT verification ON (the default). `SUPABASE_SERVICE_ROLE_KEY` is provided
by Supabase to every function; it is never in the APK. The old
`docs/delete_my_account.sql` RPC is superseded (leave it; old APKs may call it).

## Adding a table
Any new table holding player data goes into `USER_ROWS` and into this file in
the same commit (STANDARDS.md, "User data and account deletion").

## Guests (IQ Test's free test)
A player with no account takes the free IQ test as a nameless guest (a Supabase anonymous sign-in made by the game,
since 2026-12-23). A guest has no email and no name: only a `profiles` row with the nick "Guest" and the `sessions` /
`responses` of the tests taken. There is nothing to sign in to, so there is no delete button for it; the rows can be
removed by the owner with `supabase/checks/iq_guest_cleanup.sql` (guests not seen for 90 days, with their tests).
