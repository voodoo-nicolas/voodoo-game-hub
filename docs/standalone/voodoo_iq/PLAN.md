# IQ Test standalone (Google Play, `com.viral.iqtest`)

State 2026-12-23: code and bundle built, **not uploaded** (chat does the Play Console steps on the owner's word).
**Not phone-tested. The guest test was never run against the live server** (two switches are still off, see
"Before it works"). Rules: STANDARDS §21, board line "HUB MONEY MODEL, FINAL". Game notes: `docs/claude/voodoo-iq.md`.

## Decisions (owner, 2026-12-23)
| What | Value |
|---|---|
| Play app | "IQ Test", package `com.viral.iqtest`, Game, Free (created by chat) |
| Declared to Google | no ads, no advertising ID, no health features, no player-to-player interaction, no location sharing, digital purchases yes; Everyone / PEGI 3 |
| Model | one free test, then a ONE-TIME unlock |
| Free | ONE complete scored test (all sections mixed) with its FULL result, no account; Practice without limit |
| Full | scored tests without limit, scored one-section tests, the Speed Round |
| Unlock | in-app product `iqtest_unlock`, bought once, **USD 4.99** (set in Play Console; the app shows Play's price) |
| Hub subscribers and comp accounts | full version while subscribed / listed (sign in with the hub account) |
| Helps | none: a hint would make the score meaningless (Practice shows the answers and reasons) |
| Leaderboards | kept (owner: "keep boards, flag to chat") |
| Ads | none. One first-party door to the hub ("More games" on the home screen; repeated on the unlock screen) |
| Version | 1.0.0, version code 1 |

## Go / no-go (skill §1)
Content depth 4 (9 sections, dozens of question types, made fresh each test) · replay 4 (retests combine, section
tests, Speed Round, medals) · art identity 3 · competition 2 (many free IQ apps; ours shows the whole result free
and has no ads) · polish gap 4 · policy risk 4 (no health claims; store text says "not a clinical assessment") =
**21 / 30: go**.

## What the app is
- The audited game (hub pack v25 + this work) with its own shell: no hub screens, no other game's code or pictures.
- Portrait. Android back: test -> pause card -> home -> leaves the app.
- Needs a connection to take a test: the server makes and marks every question (answers never reach the phone).
- Permissions: INTERNET, VIBRATE, and Play's BILLING. Target API and ABIs as Ink Ninja (same preset base).

## Free and full
- Starting is never blocked at launch. The unlock screen opens only when a locked thing is started: a second scored
  test, a scored one-section test, the Speed Round. Never during a test.
- The free test counts as used once a scored test ends with a result (leaving at question 2 with nothing scored does
  not use it). Kept on the device (`user://voodoo_iq_tier.json`): a reinstall gives the free test again.
- The result of the free test is shown whole. "Share my result" makes a picture (overall number, range, one bar per
  section) and opens the phone's own share sheet; the picture is also kept in Pictures/IQ Test.
- The unlock screen: what the full version adds, "Unlock the full game · <Play's price>", "One payment. Yours for
  good. No subscription, no ads.", Restore purchase, hub member sign-in, More games, and a button back to Practice.
- NOT on it: the hub's 15-day trial with its price. Play only gives an app the prices of its OWN products, so the
  standalone cannot read the hub's offer text from Play. It names the hub and links to its Play page instead (the
  trial text there is Play's). Inside the hub the game opens the hub's own paywall, which has that text.

## Guest (no account)
- With nobody signed in the game makes a nameless guest on our server (Supabase anonymous sign-in): no email, no
  name, no form. The guest's scored test is off the boards and shows no answers on the way; the result is complete.
- A guest cannot rank. Signing in (Options -> Account) starts on that account; the guest's result is not moved.
- Old guests can be cleared with `supabase/checks/iq_guest_cleanup.sql`.

## Before it works (owner / chat)
1. **Supabase dashboard**, hub project: Authentication -> Sign In / Providers -> **Allow anonymous sign-ins: ON**.
   Without it the free test answers "Couldn't reach the server" for players with no account.
2. **Deploy the functions** `session-start item-answer session-finish blitz-submit` (guest + exam code).
3. **SQL editor**: run `supabase/migrations/20261223000000_store_comp.sql`, then the private
   `C:\Users\nick_\code\COMP_ACCOUNTS_load.sql` (33 addresses; never committed).
4. Also redeploy `purchase-verify` and `delete-account` (they read the comp list / remove a deleted account from it).
5. Hub: mark `voodoo_iq` free in the hub's catalog when the pack with this code is published, so the hub lets
   everyone in and the game locks inside (pack publish: ask the owner).

## Reviewer way in (Google will not buy the unlock)
Two ways, both built:
1. **Hidden code (STANDARDS §21.8, shared `solo.gd`; works with no server step):** Options -> Account -> tap the
   version line 7 times -> type the code -> the full version opens on that phone. Only the code's hash is in the
   app (`Config.SOLO` "review"); the code itself is in the owner's private file
   `C:\Users\nick_\Android\Keystore\solo-review-codes.txt`. The owner puts these steps and the code into Play
   Console "App access". Never in the repo, a doc or the board. Test: `tools/test_solo_review.gd`.
2. **Comp account:** an email + password account whose address is on the comp list
   (`insert into public.store_comp (email) values (lower('<address>'));`), signed in at Options -> Account.
   Needs "Before it works" steps 2-3 first.

## Sign-in on the phone
Email + password works inside the app. Google / Facebook sign-in ends on the web page whose "Return to the app"
link opens the HUB app (`com.viral.gamehub`), not this one: the player switches back by hand (the code is on the
clipboard). Fixing it needs a second return link on `docs/auth-callback.html` and that page's address in the
Supabase redirect list: not done. This matters for the comp list: the 33 comp addresses are Google accounts.

## History
An earlier build the same day (branch `claude/ink-ninja-standalone-play-89a19e`, commit e7079cd0) had other free
rules (account needed; one ranked 15-minute test per account, a daily 2-minute Speed Round). The owner's later
brief (money model of 2026-12-23 19:10: one free test, no account, whole result) replaces it; this branch has that
branch merged in and keeps its shared parts (reviewer code, debug symbols in the bundle, store pictures of
questions).

## Data safety form (answers)
- **Ads: none.** No advertising SDK, no analytics SDK, no crash-report SDK. No advertising ID.
- **Collected without an account** (this differs from Ink Ninja): a random guest id, and App activity = the answers,
  timings and results of the tests taken (to make and mark the test). No name, no email, no device id.
- **With the optional account** (the same Viral account as the hub): email address, display name, user ID;
  nickname; **age bracket** (the app asks birth year and month, keeps only the bracket) and, if the player gives
  them, country and province (typed by the player, never read from the device); test results, scores, statistics,
  achievements; the terms / privacy acceptance record.
- Shown to other players on the leaderboards: nickname, age bracket, country, score. No chat, no messages.
- Purchases: handled by Google Play. Purchase history is not sent to our server.
- Not shared with third parties, not sold. Encrypted in transit (HTTPS).
- Deletion: in the app (Options -> Account -> Delete my account) and at
  https://voodoo-nicolas.github.io/voodoo-game-hub/delete-account.html
- Privacy policy: https://voodoo-nicolas.github.io/voodoo-game-hub/legal/privacy.html (the hub's; a line naming the
  standalone games and the guest test should be added to the owner's legal text: proposed, not changed).

## For chat to double-check against the declared answers
- **Player-to-player interaction "no"**: the leaderboards show other players' nicknames (free text, 2-18 characters)
  and a player card (scores). No chat. If Google counts a visible nickname as interaction, the answer changes or
  the boards go from the app (owner's call).
- **Under-13s**: rated Everyone, and the app asks birth year. Under 13 = practice only, 13-15 = Junior board. The
  target audience in Play should stay 13+ (as the hub) so the Families policy does not apply.
- **Share**: uses the phone's own share sheet and writes one picture to Pictures/IQ Test (no permission needed on
  Android 10+).

## Store assets (`docs/standalone/voodoo_iq/store/`)
- `icon_512.png` and the launcher icons (`solo/voodoo_iq/launcher/`): a square cut of the brain from the owner's
  Landing picture, made by `tools/iq_icons.py` (the picture itself is untouched). **Owner OK needed.**
- `feature_1024x500.png`: the owner's hub teaser picture scaled to the width (a thin strip off top and bottom).
- `screenshots/`: real screens from the standalone build's code (question pictures from the earlier build, unchanged screens).
- `listing_en.md`, `listing_es.md`: drafts; **the owner approves the text.**

## Play Console steps (chat, on the owner's word)
1. Internal testing: upload the `.aab`. Then Monetize -> Products -> In-app products: create `iqtest_unlock`
   (one-time), USD 4.99, activate (possible only after a bundle with the billing permission is uploaded).
2. Licence testers; then closed testing (12 testers, 14 days) before production.
3. Store listing from `store/`; Data safety from the answers above; App access = the reviewer account.

## Not done / not tested
- Not phone-tested: the bundle was never installed. Real Play Billing (price, purchase, restore, refund) can only be
  tried from a Play test track; on the PC only test billing ran.
- The guest sign-in and a guest's test against the live server: never run (anonymous sign-ins are off; functions
  not deployed). Server logic is covered by a handler test.
- The share sheet (Android code through JavaClassWrapper): never run on a phone. PC path (save to Pictures) not run
  either; the picture itself was rendered and checked.
- Hub-subscriber / comp unlock: not tried live (SQL not run).
- The intro film plays at every start of the app (as when opened from the hub); skippable. Not changed.
- No adaptive-icon monochrome layer. No credits screen of its own.
- The free-test count is per device, not per account.
