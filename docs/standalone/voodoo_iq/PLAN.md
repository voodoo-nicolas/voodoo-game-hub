# IQ Test standalone (Google Play, `com.viral.iqtest`)

State 2026-12-26: build 2 (replaces b1, which was never uploaded), **not uploaded**. **Not phone-tested.** Server side checked
from outside on 2026-12-26: anonymous sign-ins ON, all functions answer, the comp-list table exists. See "What build 2 adds". Rules: STANDARDS §21, board line "HUB MONEY MODEL, FINAL". Game notes: `docs/claude/voodoo-iq.md`.

## Decisions (owner, 2026-12-23)
| What | Value |
|---|---|
| Play app | "IQ Test", package `com.viral.iqtest`, Game, Free (created by chat) |
| Declared to Google | no ads, no advertising ID, no health features, no player-to-player interaction, no location sharing, digital purchases yes; Everyone / PEGI 3 |
| Model | one free test, then a ONE-TIME unlock |
| Free | ONE complete scored test (all sections mixed) with its FULL result, no account; Practice without limit |
| Full | scored tests without limit, scored one-section tests, the Speed Round |
| Unlock | in-app product `iqtest_unlock`, bought once, **USD 2.99** (owner 2026-12-26; was 4.99) (set in Play Console; the app shows Play's price) |
| Hub subscribers and comp accounts | full version while subscribed / listed (sign in with the hub account) |
| Helps | none: a hint would make the score meaningless (Practice shows the answers and reasons) |
| Leaderboards | kept (owner: "keep boards, flag to chat") |
| Ads | none. One first-party door to the hub ("More games" on the home screen; repeated on the unlock screen) |
| Google Play achievements | the game's 21 badges, 980 points (owner 2026-12-26: "make sure it has the achievements") |
| Version | 1.0.0, version code 2 |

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

## What build 2 adds (2026-12-26)
- **Google Play achievements** (same parts as Ink Ninja b3): `play_games/achievements.json` = the game's 21 badges with
  the same points; import file `play_games/voodoo_iq_achievements.zip`; icons drawn by `tools/iq_ach_icons.gd`.
  The shared bridge now also sends the badges a game pays itself (`CHALLENGES`: genius medals, Prepper, Fixer);
  before, only the counter badges would have reached Google.
- **Delete my account works inside the app** (type DELETE; same server function as the hub). The old button opened a
  web page whose steps name the hub's Profile screen. **Delete my test data** does the same for a guest.
- Google / Facebook sign-in: the web page's "Return to the app" button is no longer tied to the hub app
  (`docs/auth-callback.html`; live once it is on master). With the hub installed too, Android asks which app.
- **Credits & licences** in Options (engine MIT notice, sounds, fonts): shared, so Ink Ninja's next build gets it too.
- The unlock button breaks its line instead of running off the screen (Spanish, long local prices); the five pictures of
  a Top view question stay inside their buttons.
- Signing out in Options shows at once; the home line no longer offers a free test that is used up or a game that is
  bought; the home footer shows this app's version, not the hub pack's.

## Google Play achievements: Play Console steps
Order matters (learned with Ink Ninja): Grow users > Play Games Services > Setup and management > Configuration: link a
new, empty Google Cloud project -> Edit properties > Manage translations: add Spanish (Latin America) `es-419` and save
BEFORE the import -> OAuth consent screen (scopes `games`, `games_lite`), published -> Credentials: Android,
`com.viral.iqtest`, SHA-1 of the app signing key (Play Console > App signing), a second one with the upload key's SHA-1
-> Achievements > Import `voodoo_iq_achievements.zip` -> Get resources (XML) ->
`python tools/play_achievements.py ids voodoo_iq <file>`, the XML itself to `solo/voodoo_iq/games-ids.xml` ->
`python tools/hub.py solo voodoo_iq` -> publish the Play Games project before the release goes out.
Which Cloud project: a NEW empty one, not the one behind Google sign-in. That sign-in is a web login through Supabase
(client in project number 686070866747, shared by every Viral app) and has nothing to do with Play Games. Ink Ninja
has its own too (635190342219); one Cloud project serves one Play Games project.
A build without the ids works the same and carries no Google Play Games library.

## Before it works (owner / chat)
**Checked 2026-12-26: 1 is on; the table of 3 exists (the owner loaded the 33 addresses on 2026-12-26).**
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
Email + password works inside the app. Google / Facebook sign-in ends on a web page that copies a one-time code; its
"Return to the app" button opens the Viral app on the phone and the code is read by itself. Not tried on a phone.

## History
An earlier build the same day (branch `claude/ink-ninja-standalone-play-89a19e`, commit e7079cd0) had other free
rules (account needed; one ranked 15-minute test per account, a daily 2-minute Speed Round). The owner's later
brief (money model of 2026-12-23 19:10: one free test, no account, whole result) replaces it; this branch has that
branch merged in and keeps its shared parts (reviewer code, debug symbols in the bundle, store pictures of
questions).

## Data safety form (answers)
- **Ads: none.** No advertising SDK, no analytics SDK, no crash-report SDK. No advertising ID.
- **Google Play Games** (only in a build that carries the achievement ids): Google signs the player in by itself at the
  start. Google lists for its library: gamer profile, achievements, analytics and diagnostics; encrypted in transit.
  The app itself reads no player name or id.
- **Collected without an account** (this differs from Ink Ninja): a random guest id, and App activity = the answers,
  timings and results of the tests taken (to make and mark the test). No name, no email, no device id.
- **With the optional account** (the same Viral account as the hub): email address, display name, user ID;
  nickname; **age bracket** (the app asks birth year and month, keeps only the bracket) and, if the player gives
  them, country and province (typed by the player, never read from the device); test results, scores, statistics,
  achievements; the terms / privacy acceptance record.
- Shown to other players on the leaderboards: nickname, age bracket, country, score. No chat, no messages.
- Purchases: handled by Google Play. Purchase history is not sent to our server.
- Not shared with third parties, not sold. Encrypted in transit (HTTPS).
- Deletion: in the app (Options -> Account -> Delete my account, or Delete my test data for a guest) and at
  https://voodoo-nicolas.github.io/voodoo-game-hub/delete-account.html
- Privacy policy: https://voodoo-nicolas.github.io/voodoo-game-hub/legal/privacy.html (the hub's; it does not yet
  name the standalone games, the guest test or Play Games: text ready in `privacy_addition.md`, owner to approve).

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
- `screenshots/`: real screens of build 2, all 1080 wide, made by `tools/shot_solo_iq.gd` (`big` + an items file). The
  leaderboard names and all scores in them are made up.
- `listing_en.md`, `listing_es.md`: drafts; **the owner approves the text.**

## Play Console steps (chat, on the owner's word)
1. Internal testing: upload the `.aab`. Then Monetize -> Products -> In-app products: create `iqtest_unlock`
   (one-time), USD 2.99, activate (possible only after a bundle with the billing permission is uploaded).
2. Licence testers; then closed testing (12 testers, 14 days) before production.
3. Store listing from `store/`; Data safety from the answers above; App access = the reviewer account.

## Not done / not tested
- Not phone-tested: the bundle was never installed. Real Play Billing (price, purchase, restore, refund) can only be
  tried from a Play test track; on the PC only test billing ran.
- Live server, 2026-12-26 (owner's OK): a guest signed in, a scored unranked test started and showed its first question,
  the server closed it, and the guest was deleted (`tools/test_iq_hub_demo.gd ... live`, run on the PC in the hub flavor).
  Not covered live: answering a whole test to its result.
- The share sheet (Android code through JavaClassWrapper): never run on a phone. PC path (save to Pictures) not run
  either; the picture itself was rendered and checked.
- Hub-subscriber / comp unlock: not tried live (comp list loaded 2026-12-26, 33 addresses).
- The intro film plays at every start of the app (as when opened from the hub); skippable. Not changed.
- No adaptive-icon monochrome layer.
- The free-test count is per device, not per account.
