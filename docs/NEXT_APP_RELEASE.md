# Next app release: what goes in (started 2026-12-15, owner: "collect stuff to do for the app release")

Last release: **0.51.2 (build 76)**, 2026-12-23 (intro video on the tap). This file gathers everything that needs the
next APK (shared code in `scripts/common/`, `scripts/hub/`, `scripts/account/`, `project.godot`, hub art in `media/hub/`)
so it ships as ONE release. Packs need no app release; don't list them here.
Rules: **ask the owner before `release` / `bump-app`** (CLAUDE.md). One line per item: what, where it is (branch / commit), state.
When an item ships, move it to "Shipped" with the version, or delete the line.

## Ready (code done, waiting for the release)
- **The "fewer app updates" release = 0.52.0 (build 77)** (branch `claude/game-hub-dynamic-categories-25bea5`,
  2026-12-23; version bumped, hub tests pass, builds: see docs/audit/HUB_IMPROVE_2026-12-23.md §5; NOT released,
  not phone-tested). All app-side:
  - Layout file `hub_layout.json` (banner, Start here, Home rows, categories; STANDARDS §2L.15).
  - Core pack: `Boot` autoload + `core_update.gd` (STANDARDS §2L.16, docs/claude/core-pack.md). `bump-app` sets
    `Version.CORE` and writes `tools/core_base.json`. After this release, shared-code changes can ship as core packs.
  - Paywall: intro months read from Play's offer; the in-game promo card showed "7 days free" (wrong product id).
  - Hub: one menu rebuild per change instead of several (store replies no longer rebuild it); pack versions file
    read once, not per tile; a second download request gets its reply (frozen bar); dev games out of Leaderboards
    and closed to non-testers; Play build's "Get Update" opens Google Play; sign-in says "No internet" when offline;
    a 429 / 408 on token refresh no longer signs the player out.
  - Round 2: Android back inside a game no longer quits the app (`quit_on_go_back` stays off; CHECK ON A PHONE:
    back on a Landing returns to the hub, back on Home leaves); back closes hub dialogs and cancels a download;
    "Play now, update later" on a game update; the open game card survives a menu rebuild; favorites / recent /
    play time written through `SaveUtil`; a banner-only manifest change refreshes the hub.
- Road Rage hub pictures (`media/hub/game_art/road_rage/tile.webp` + `hero.webp`, owner art 2026-12-23): the manifest already names them; phones show the thumbnail once an app release carries the files (until then the tile falls back to the icon).
- After 0.51.2: point The Runner 2's manifest entry `tile_art` / `hero_art` at its own pictures (`media/hub/game_art/runner2/`, in the app since 0.51.2). Apps older than that would lose the picture, so do it once most phones have updated.
- **Standalone apps, app side** (2026-12-23, branch `claude/ink-ninja-standalone-play-89a19e`): `scripts/common/solo.gd` (new),
  `store.gd` / `store_billing.gd` (one-time products, `synced`), hub-scene links through `Solo.hub_scene()` (`ui.gd`,
  `settings_drawer.gd`, `social.gd`, `consent.gd`, account + consent screens), `config.gd` `SOLO`, `project.godot`
  (`solo_ink_ninja` main scene + landscape). Inside the hub nothing changes (`Solo.active()` is false). Hub tests: see the commit.

## On a branch, not merged to master yet (merge first, with the owner's OK)
- **Trial days fallback 7 -> 15 + refreshed legal text** (`game_info.gd`, `legal_text.gd`): branch `claude/cranky-pare-9f3355`
  (PR that also holds `grant_one_year_free.sql`, not run). Check the legal text against master's before merging. Left out of 0.51.0.

## To check before releasing
- `python tools/hub.py check` green (2026-12-15 it has 2 errors already on master: hub rating 16+ note; `beached2/models/mix/mixamo.res`
  listed in CREDITS but missing).
- Release also rebuilds PC (`builds/voodoo-pc-v<version>.pck`) and web (`hub.py web`, split build) from the same commit.
- Owner-only, outside the code: Play Console hub offer (15-day trial, $2.99 x 3, then $4.99/mo) still to set (HUB_BOARD).

## Ideas waiting for a decision (not built)
- **STANDARDS §19f in app-side Options panels** (not built): the kit's Options card is bare since 14b13bfe, but the APK-side 🎮 Controls (`scripts/common/pad/` options) and 🔊 Sound panels still draw a box per button; make them bare text (`HomeKit.bare_button` look) in the next release.
- Gamepad extras: on-screen A/B button pictures, rumble, right-stick camera for 3D games without the Pad, 2-player local with two controllers.

## Shipped
- **0.51.2 (build 76), 2026-12-23**: the intro video starts on the tap, the game loads behind it (first picture about 0.05 s instead of
  about 2 s on the owner's PC); The Runner 2's own hub pictures are in the app. Not phone-tested before release.
- **0.51.1 (build 75), 2026-12-16**: gamepad buttons reach games (0.51.0 pressed them a frame late: Beached 2's A/B/X/Y did
  nothing), LB / RB / LT / L3 / R3 mapped (`pad_lb` ... + per-game `joy_map`), pointer LB / RB page scroll. Owner-tested in
  Pad Lab on PC and on the phone (GameSir G7 SE, USB-C).
- **0.51.0 (build 74), 2026-12-15**: gamepad (Xbox / XInput) in every game (STANDARDS §19e; branch `claude/xbox-gamepad`).
  Checked before release and already on master: Neon Blast ES browser strings, Red Mist hub art.
