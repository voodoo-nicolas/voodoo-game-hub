# Hub improvement pass, 2026-12-23: fewer app updates

Branch `claude/game-hub-dynamic-categories-25bea5` (from master eaff6a80). Nothing is published or released.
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
| 2 | SUSPECTED: Android back in a game runs the game's handler and then quits the app (`quit_on_go_back` is true outside the hub) | NOT changed: check on the phone first (open a Landing, press back) |
| 3 | Sign-in said "Invalid email or password." when offline | FIXED (sign in + sign up). Open: Supabase's own English messages reach Spanish players untranslated |
| 4 | A 429 / 408 on token refresh signed the player out and erased the remembered account | FIXED |
| 5 | `pack_versions.json` opened and parsed once per tile on every menu build (150+ reads) | FIXED: read once |
| 6 | A game with an update can't be played on a slow connection (download first, 180 s total limit, no resume) | PROPOSAL: "Play now, update later" button; update in the background after play |
| 7 | Play build: "Get Update" opened the GitHub sideload page | FIXED: opens Google Play |
| 8 | Dev games leak: Leaderboards list; an invite or resume opened one for a non-tester; paywall says "All 153 games" (players see 146) | FIXED the first two. The count is store text: owner's call |
| 9 | A second `Catalog.download()` caller never got its reply: the hub's download bar froze | FIXED |
| 10 | Android back does nothing while a hub dialog or the download bar is open | PROPOSAL (small) |

Smaller, not changed: paywall buttons are not really disabled while waiting for Google Play; `hub_data.gd`
writes favorites without the safe writer (a kill mid-write empties them); a live manifest that changes only
`store` is adopted silently; `_row_games()` runs three times per Home row; the consent prompt can fire over an
open dialog; text-size change during a PC update aborts it. Spanish: no hub string is missing.

## 3. Shared kits: the seven reported defects

The kits are templates (`tools/templates/`) copied into every game; a fix reaches a game with its next pack.

| # | Defect | State |
|---|---|---|
| 1 | Corner Ghost ignores `art_title` (in fact no menu style reads it) | NOT changed. Fix designed (an `_art_band()` helper, rows start under the painted title); only Stonewater is affected. Needs the owner's eye |
| 2 | Menu styles ignore cfg "art" unless `landing_art` is set | NOT changed. FOUND: Minesweeper and Snake have had owner Landing pictures in their packs since 2026-11-30 that are never drawn. Proposal: draw "art" by default (those two change) + a lint |
| 3 | An empty `_set_skin` switches the Skull Mode badge on | FIXED in the kit: cfg `"skull": false` turns it off. No game sets it yet (Paint by Numbers is the one stub left; its menus may still restyle, so left alone) |
| 4 | Stock carousel base over the box budget (Landing 4, door screens 4-6) | NOT changed. Fix designed (bare corner / icon / door buttons, picked door underlined): Landing 1, doors 1. Ten carousel games would change look: needs the owner's eye. Geometry Wars duplicates a door box and must be checked first |
| 5 | Holo: chips sat on top of the first rows | FIXED in the kit: the rows make room for every chip column. Affects gem_match, hover_duel, hue_hunt, kakuro on their next pack; not screenshot-tested |
| 6 | `boxes` step misses end dialogs and setup screens | NOT changed. Design: `kit:setup_*` and `dialog:<var>` steps, see-through dims don't hide the screen under them, default steps for games without an entry. Yacht's 4 = three boxed player chips + Start (make the chips bare) |
| 7 | `hub.py boxes` and `contact-sheet` open windows on the live desktop | NOT changed. The only hidden-desktop code is `tools/perf_game_open.py`; move it into `hub.py`. `menu_styles_sheet.py` now runs silent |

## 4. Paywall check (owner's Play Console change, 2026-12-23)
`store_billing.gd` already reads every pricing phase (free trial, discounted months, renewal) and nothing assumes
1.99. Fixed: the number of intro months now comes from the offer (`billing_cycle_count`), and the in-game promo
card no longer says "7 days free" (it asked for a product id that doesn't exist).

## 5. Not tested
- A stuck Godot from another session (worktree `inspiring-mahavira-8f95cf`, started 03:18) held the shared lock
  for the whole pass, so NO Godot run through `hub.py` happened: `tools/test_hub_layout.gd`, `test_layout_d.gd`,
  the other hub tests, a PC build and `export-core` are all still to run.
- Run instead, in a separate small project (not the hub): `boot.gd`, `core_update.gd`, `hub_layout.gd` and
  `categories.gd` as written here, compiled and packed the way an app is. Results in the session report.
- Nothing is phone-tested. The Holo fix and the Skull switch have no screenshots.

## 6. For the owner to decide
1. Release this as the next app version (then core packs and the layout file work for everyone on it).
2. Kit proposals 1, 2, 4, 6 above (each changes how some games look).
3. Hub proposals 2, 6, 10 and the "All 153 games" count.
4. Later: shared kits for all games at once through the core pack (today each game carries its own copy).
