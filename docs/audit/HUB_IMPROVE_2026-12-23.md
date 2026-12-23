# Hub improvement pass, 2026-12-23: fewer app updates

Branch `claude/game-hub-dynamic-categories-25bea5` (from master eaff6a80). Round 2 (same day): the open items below were finished; app version 0.52.0 (build 77).
Goal (owner): change the hub without posting a new app each time, and bundle the waiting fixes into ONE update.

## 1. What was built

| Piece | What it does | Where | Needs |
|---|---|---|---|
| Layout file | Banner, Start here, Home rows and their order, category changes, a game in more categories, dates | `hub_layout.json`, `scripts/common/hub_layout.gd`, Catalog, `categories.gd`, `layout_d.gd` | this app release, then never again |
| Core pack | The hub's shared code downloads like a game and replaces the app's copy at the next start | `scripts/common/boot.gd` (first autoload), `core_update.gd`, `hub.py export-core / publish-core / core-release` | this app release, then never again |
| Guards | Size + SHA-256 on download; a pack that fails to bring the hub up is dropped (2 strikes = never again); testers get a pack first | `boot.gd`, `core_update.gd` | |
| Lints | Layout file contents; Boot first; core entries; core rule the same in app and tool | `hub.py` `lint_hub_layout`, `lint_core` | |
| Docs | Which change needs which route | `docs/claude/core-pack.md`, STANDARDS §2L.15-16 | |

Hesperia: it was already in In development (commit 323e9da3). Leftovers cleaned: out of the banner list
(manifest + layout file) and out of the Leaderboards list (app-side). Apps older than 0.43 still list it under
Adventure: they read the manifest's old groups; moving it there would also move it for nothing newer.

## 2. Hub shell scan: top 10 (players affected x severity)

| # | Problem | State |
|---|---|---|
| 1 | The menu rebuilt itself several times after opening (every store reply, twice per manifest change); each rebuild closed an open game card and the search keyboard | FIXED: store replies no longer rebuild Layout D; rebuilds coalesced to one per frame. Open: reopen the game card after a rebuild; skip the rebuild before a launch |
| 2 | SUSPECTED: Android back in a game runs the game's handler and then quits the app (`quit_on_go_back` is true outside the hub) | FIXED in round 2 (code read, not a phone check): `hub.gd` no longer switches `quit_on_go_back` on when a game opens, so the game's own back handler is the only thing that runs. TO CHECK ON A PHONE: back on a game's Landing returns to the hub; back on Home leaves the app |
| 3 | Sign-in said "Invalid email or password." when offline | FIXED (sign in + sign up). Open: Supabase's own English messages reach Spanish players untranslated |
| 4 | A 429 / 408 on token refresh signed the player out and erased the remembered account | FIXED |
| 5 | `pack_versions.json` opened and parsed once per tile on every menu build (150+ reads) | FIXED: read once |
| 6 | A game with an update can't be played on a slow connection (download first, 180 s total limit, no resume) | FIXED in round 2: a "Play now, update later" button on the update bar plays the copy on the device. Updates in the background and resumable downloads: not built |
| 7 | Play build: "Get Update" opened the GitHub sideload page | FIXED: opens Google Play |
| 8 | Dev games leak: Leaderboards list; an invite or resume opened one for a non-tester; paywall says "All 153 games" (players see 146) | FIXED the first two. The count is store text: owner's call |
| 9 | A second `Catalog.download()` caller never got its reply: the hub's download bar froze | FIXED |
| 10 | Android back does nothing while a hub dialog or the download bar is open | FIXED in round 2: back cancels a download and closes the hub's newest dialog |

Smaller, fixed in round 2: `hub_data.gd` writes favorites / recent / play time through `SaveUtil`; a manifest that
changes only the banner or Start here refreshes the hub; an open game card survives a menu rebuild.
Smaller, not changed: paywall buttons are not really disabled while waiting for Google Play; a live manifest that
changes only `store` is adopted silently; `_row_games()` runs three times per Home row; the consent prompt can fire
over an open dialog; text-size change during a PC update aborts it. Spanish: no hub string is missing.

## 3. Shared kits: the seven reported defects

The kits are templates (`tools/templates/`) copied into every game; a fix reaches a game with its next pack.

| # | Defect | State |
|---|---|---|
| 1 | Corner Ghost ignores `art_title` (in fact no menu style reads it) | FIXED in round 2: `MenuLanding.painted_title_band()`; the text title hides while the painted one is whole (not Marquee / Brass), Corner Ghost rows start under it. Stonewater (the only user) looks as before: its start row sits about 4 px higher on wide screens |
| 2 | Menu styles ignore cfg "art" unless `landing_art` is set | FIXED in round 2: art named in cfg is drawn unless `"landing_art": false`. Only Minesweeper and Snake change: the owner's Landing pictures show for the first time (Minesweeper at 22% so its rows stay readable, Snake at the default 45%) |
| 3 | An empty `_set_skin` switches the Skull Mode badge on | FIXED in the kit: cfg `"skull": false` turns it off. No game sets it yet (Paint by Numbers is the one stub left; its menus may still restyle, so left alone) |
| 4 | Stock carousel base over the box budget (Landing 4, door screens 4-6) | FIXED in round 2: `unbox()` on corner / icon / door buttons, picked door underlined. Counts: chess Landing 6/4/4 -> 3/3/3, sudoku 5 -> 2, cannon_duel 6 -> 3; their door screens 4-5 -> 0. Not looked at: door screens of death, mini_golf, tank_clash, the_runner, water_flow, knot_untie, runner2; text size 1.4 |
| 5 | Holo: chips sat on top of the first rows | FIXED in the kit, and seen in round 2: phone at text 1.0 and 1.4 on gem_match, kakuro, hover_duel, hue_hunt: chips beside the rows, no row text cut |
| 6 | `boxes` step misses end dialogs and setup screens | FIXED in round 2: steps `kit:setup_solo`, `kit:setup_multi`, `dialog:<var>`; a see-through dim no longer hides the screen under it; games without their own steps get the setup screens counted. Kit setup screen: mode chips are bare (yacht, bunco 4 -> 1 box). End dialogs still need per-game steps |
| 7 | `hub.py boxes` and `contact-sheet` open windows on the live desktop | FIXED in round 2: both commands re-run themselves on a hidden desktop (`--show` to watch); `perf_game_open.py` uses the same helper. Not seen with the owner's eyes: inferred from the mechanism |

## 4. Paywall check (owner's Play Console change, 2026-12-23)
`store_billing.gd` already reads every pricing phase (free trial, discounted months, renewal) and nothing assumes
1.99. Fixed: the number of intro months now comes from the offer (`billing_cycle_count`), and the in-game promo
card no longer says "7 days free" (it asked for a product id that doesn't exist).

## 5. Tested / not tested (round 2, same day)
Run and passed:
- `hub.py check` OK at v0.52.0 (build 77); `tools/test_hub_lints.py` OK (45 tests).
- Hub tests through `hub.py`: `test_hub_layout.gd` ALL OK (45 checks), `test_layout_d.gd` 0 failures (57 checks),
  `test_pc_overlay.gd` OK (its Turned step skipped: no pack exported here), `test_game_updates.gd` OK.
- `hub.py test` on chess, sudoku, cannon_duel, geometry_wars, air_hockey, yacht, minesweeper, snake, wolf_pack, gem_match.
- Builds of 0.52.0: `builds/voodoo-v0.52.0.apk` (110,940,773 bytes, three ABIs, release-signed),
  `builds/viral-gamehub-v0.52.0-b77.aab` (111,505,142 bytes, zip intact, `jarsigner` verified, version code 77;
  the tool reported a time-out after the file was written: docs/claude/build-ship.md), PC build in
  `%LOCALAPPDATA%\VoodooGameHub`.
- Core pack end to end on the real app: `export-core` made core 3 (919,700 bytes, 204 files kept, 5 stripped);
  stripped the way a phone does it; the PC build of 0.52.0 started with it from a throwaway data folder, mounted it,
  reached the hub and cleared the crash guard, no script errors. The manifest entry was NOT kept (the pack holds
  the same code as the app; nothing to publish).
- Earlier, in a separate small project: bad pack falls back and is banned after two strikes; wrong size or build ignored.

Not tested:
- Nothing on a phone. First to check there: Android back (Landing -> hub, Home -> leaves the app), back on a hub
  dialog, "Play now, update later", the paywall texts against the live Play offer.
- No one looked at the hub by eye in the PC build (the run above had no window). The download of a core pack
  from GitHub (only the local steps after it), and a layout file change arriving live, were not exercised.
- The web (iPhone) build of 0.52.0 is not built.

## 6. Left open
1. RELEASED 2026-12-23 (owner: "Merge and release"): merged to master (9129d3c4), GitHub release v0.52.0 with the
   APK and the PC pack. Still to do: upload the Play bundle to Play Console (owner), the web (iPhone) build,
   a phone check. `publish-core` / `publish-packs`: nothing published.
2. The kit fixes reach a game only with its next pack (no pack was exported or bumped here).
3. Paywall says "All 153 games" (players see the public ones); Supabase's English error texts reach Spanish players.
4. Carousel games in landscape: the thread art sits on the title on door screens, and chess's Landing cuts MODES /
   LEARN at the bottom edge (both older than this pass).
5. From the first prompt, not done: SHARED SYSTEMS row 21 (Dice kit audit), the SHARED SYSTEMS tab of the game list
   sheet, board housekeeping of the TO CLAUDE CODE items.
6. Later: shared kits for all games at once through the core pack (today each game carries its own copy).
7. `tools/test_sticky_header.gd` deleted (owner): it tested the retired accordion menu.
