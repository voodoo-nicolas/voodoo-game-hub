# Ink Ninja standalone (Google Play, `com.viral.inkninja`)

State 2026-12-23: bundle built, **not uploaded** (chat does the Play Console steps on the owner's word).
**Not phone-tested.** Rules: STANDARDS §21. Build notes: `docs/claude/build-ship.md` "Standalone apps".

## Decisions (owner, 2026-12-23)
| What | Value |
|---|---|
| Play app | "Ink Ninja", package `com.viral.inkninja`, Game, Free; Play automatic protection ON |
| Model | free first levels, then a ONE-TIME unlock (price test) |
| Free | Act 1 = missions 1-4, the first boss (Gate Warden) included; no account, no purchase |
| Unlock | in-app product `inkninja_unlock`, bought once, **USD 3.99** (owner 2026-12-23 18:29; was 1.99; set in Play Console; the app shows Play's price) |
| Hub subscribers | play the full game free while subscribed (sign in with the hub account) |
| Ads | none. One first-party door to the hub ("More games →" on the Landing; repeated on the unlock card) |
| Play Games Services | achievements only, from b3 (owner 2026-12-25); b1 / b2: no |
| Version | b2 = 1.0.0, code 2 (launch build: reviewer unlock, native debug symbols); b3 = 1.1.0, code 3 (Google achievements, mission-start card) |

## Go / no-go (skill §1)
Content depth 4 (24 missions, 3 difficulties) · replay 3 (daily / weekly objectives, Hard, records) · art identity 5
(owner's ink art) · competition 3 · polish gap 4 · policy risk 5 (cartoon violence, no blood) = **24 / 30: go**.

## What the app is
- The audited game (hub pack v24) + the boss fixes of 2026-12-23, with its own shell: the Viral splash, the game's
  intro film, its Landing. No hub screens, no other game's code or pictures in the bundle (`hub.py solo` checks).
- Shared code it keeps: Landing kit, sound library, music, Settings, account + consent screens, CloudSave, GameInfo
  (records, achievements, leaderboard), the on-screen pad, gamepad support.
- Also inside: `manifest.json` (the hub's catalog text; the shared code reads it at start), the hub's brand art and
  account-screen backgrounds. No other game's art.
- Landscape (as in the hub). Android back: play -> pause -> Landing -> leaves the app.
- Works offline after install: the game, its music and sounds are in the bundle. Sign-in, cloud save, the
  leaderboard and buying need a connection.
- Target API 36 (Play's rule since 2026-08-31, checked 2026-12-23), min API 24. Permissions: INTERNET, VIBRATE,
  and Play's BILLING (added by the billing library). arm64-v8a, armeabi-v7a, x86_64.

## The unlock
- Missions 5+ are locked until bought (or a hub subscription). Three ways in, all gated: finishing mission 4,
  Resume, and the Missions list. Each lands on the Landing with the card "The road goes on".
- The card: what was free and what the full game holds, one main button "Unlock the full game · <Play's price>",
  "One payment. Yours for good. No subscription, no ads.", then Restore purchase / hub member sign-in / More games.
- Purchase: Play Billing (library 9.1 through the plugin already in the hub), product type in-app, confirmed
  (acknowledged) from the app. No server step, nothing stored on our side. A refund is noticed at the next start
  (Play no longer lists the purchase) and the game locks again.
- Restore: Play lists the Google account's purchases; also runs quietly at every start and resume.
- ⚙ Options has the account section: sign in / create account, sign out, delete my account (web page), restore
  purchase, privacy policy.

## Hub-subscriber unlock (how it works, what it needs)
Play purchases belong to one app, so the standalone cannot see the hub's subscription through Play. It asks our
server instead: signed in with the hub account, it calls the hub's existing `store_status` and opens the full game
while a live `hub` entitlement is there (cached, so it keeps working offline). No new server code, no schema
change. It is **in v1**, switch `Config.SOLO_HUB_UNLOCK`.
- Needs: the player signs in inside Ink Ninja (email + password works today).
- To check before relying on it: Google / Facebook sign-in finishes on the web page with a "Return to the app"
  link `viralgaminghub://signin`; with both apps installed Android will ask which app to open. The code can still
  be pasted by hand. Not tested on a phone.
- Not built: the other direction (buying Ink Ninja's unlock does nothing inside the hub).

## Data safety form (answers)
- **Ads: none.** No advertising SDK, no analytics SDK, no crash-report SDK. No advertising ID.
- **Without an account** nothing personal is collected. The app fetches public files from GitHub (the catalog and
  music list) and talks to Google Play Billing.
- **With the optional account** (the same Viral account as the hub), sent to our Supabase project:
  - Personal info: email address, display name, user ID (account management, app functionality)
  - App activity: game progress (cloud save), scores, statistics and achievements; the terms / privacy
    acceptance record (app functionality)
  - Sign-in with Google or Facebook, if chosen, goes through that provider
- Purchases: handled by Google Play. Purchase history is not sent to our server.
- Collected data is **not shared** with third parties and not sold. Encrypted in transit: yes (HTTPS).
- Deletion: yes. In the app: ⚙ Options -> Account -> Delete my account; on the web:
  https://voodoo-nicolas.github.io/voodoo-game-hub/delete-account.html
- Data collection is optional (the game plays without an account).
- Not for children: content rating as in the hub (12+, cartoon violence); target audience 13+.

## Privacy policy URL
https://voodoo-nicolas.github.io/voodoo-game-hub/legal/privacy.html (the hub's; the app links it in ⚙ Options).
It describes the same account, the same server and the same data, so it covers this app's practices. It names the
hub as the app: a line "this policy also covers the standalone games by Viral" in `legal/privacy_policy.*.md` would
make that explicit (owner's legal text: proposed, not changed).

## Store assets (`docs/standalone/ink_ninja/store/`)
- `icon_512.png`: a square window on the ninja from the owner's Landing picture (the picture itself is untouched;
  the cut exists only as the icon). The launcher icons in `solo/ink_ninja/launcher/` come from the same picture.
- `feature_1024x500.png`: the owner's hub teaser picture, whole (title included), the narrow side strips filled
  with its own mirrored edges.
- `screenshots/`: real play captured from the standalone build's code (1280x720), plus the Landing and the unlock card.
- `listing_en.md`, `listing_es.md`: title, short and full description (drafts; the owner approves the text).

## Play Console steps (chat, on the owner's word)
1. Monetize -> Products -> In-app products: create `inkninja_unlock` (one-time), USD 3.99, activate. It can only be
   created after the first bundle with the billing permission is uploaded.
2. Closed testing: upload the `.aab`, add the testers' list (12 opted in for 14 days), add licence testers.
3. Store listing from `store/`; Data safety from the answers above; content rating; target audience 13+.
4. Sign-in providers (only if Google / Facebook sign-in should work from this app): nothing per package today,
   the flow goes through the web page.

## Not done / not tested
- Not phone-tested: the bundle was never installed. Play Billing itself (real price, purchase, restore, refund)
  can only be tried from a Play test track.
- The purchase flow was tried on the PC with test billing only.
- No adaptive-icon monochrome layer (themed icons fall back to the normal icon).
- No Viral intro before the game beyond the boot splash; no credits screen of its own (asset credits ship in
  `media/CREDITS.json`, not shown in the app).
- Achievements still pay more than the 1000-point cap (old hub note).

## Reviewer unlock (2026-12-23, STANDARDS §21.8)
Options > Account: tap the version line 7 times, a field appears, type the code, OK. The full game opens on that
phone (same effect as the purchase; Play Billing is not changed, licence testers still buy with test cards). The
code is not in the repo (only its SHA-256): the owner has it (`solo-review-codes.txt` beside the keystores) and
types it into Play Console "App access". Tested on PC (`tools/test_solo_review.gd`), not on a phone.

## Google Play achievements (b3, owner 2026-12-25)
- The game's 24 badges are mirrored to Google Play Games: same names, same points (1000; Google's most is 2000). One
  way: the game's badges stay the truth. `scripts/common/play_games.gd` (node `/root/Store/PlayGames`), Android side
  `addons/viral_play_games` (source `tools/play_games_plugin`, Google's `play-services-games-v2`), Options > Account >
  "Google Play achievements". No saved games, no Google leaderboard, no player name or id read by the app.
- Off until `solo/ink_ninja/play_games.json` holds the project id: a build without it carries no Google library.
- List: `play_games/achievements.json`. Import file: `play_games/ink_ninja_achievements.zip`
  (`python tools/play_achievements.py zip ink_ninja`; icons = the game's own pictures in an ink ring).
- Play Console, in this order: Grow users > Play Games Services > Setup and management > Configuration: link a new,
  empty Google Cloud project made for this game (one Cloud project serves one Play Games project) -> Edit properties >
  Manage translations: add Spanish (Latin America) `es-419` and save, **before** the import (else "Locale not
  supported"; translations cannot be imported later for achievements that already exist) -> OAuth consent screen (scopes `games`,
  `games_lite`), published -> Credentials: Android, `com.viral.inkninja`, SHA-1 of the **app signing key** (Play
  Console > App signing), a second one with the upload key's SHA-1 for builds installed by hand -> Achievements >
  Import -> Get resources (XML) -> `python tools/play_achievements.py ids ink_ninja <file>` -> build -> testers ->
  publish the Play Games project before the release goes out.
- **Data safety changes with b3**: Google signs the player in by itself at the start, so with b3 "nothing is collected
  without an account" is no longer true. Google lists for its library: gamer profile, achievements, analytics and
  diagnostics; encrypted in transit. Update the form and the privacy policy (legal text: owner) with that release.
- Test: `tools/test_play_games.gd` (list = the game's badges and points; nothing sent before sign-in, each badge once).
