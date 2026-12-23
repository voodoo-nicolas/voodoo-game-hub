# Next app release: what goes in (started 2026-12-15, owner: "collect stuff to do for the app release")

Last release: **0.51.1 (build 75)**, 2026-12-16 (gamepad buttons fix). This file gathers everything that needs the
next APK (shared code in `scripts/common/`, `scripts/hub/`, `scripts/account/`, `project.godot`, hub art in `media/hub/`)
so it ships as ONE release. Packs need no app release; don't list them here.
Rules: **ask the owner before `release` / `bump-app`** (CLAUDE.md). One line per item: what, where it is (branch / commit), state.
When an item ships, move it to "Shipped" with the version, or delete the line.

## Ready (code done, waiting for the release)
- **The Runner 2's own hub pictures** (`media/hub/game_art/runner2/tile.webp`, `hero.webp`; on master with the step 8 commit): the release carries the files; AFTER it, point the manifest entry's `tile_art` / `hero_art` at them (they use The Runner's until then, so older apps keep a picture).

## On a branch, not merged to master yet (merge first, with the owner's OK)
- **Intro video starts on the tap** (`hub.gd` `_launch` / `_open_behind_intro`, `intro_video.gd`, `boot_cover.gd`): branch `claude/inspiring-mahavira-8f95cf`. The scene loads on its own thread behind the clip; first picture about 0.05 s after the tap instead of about 2 s (owner's PC, Air Hockey and Tic-Tac-Toe). Tested on PC only: try a few 3D games on a phone before releasing.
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
- **0.51.1 (build 75), 2026-12-16**: gamepad buttons reach games (0.51.0 pressed them a frame late: Beached 2's A/B/X/Y did
  nothing), LB / RB / LT / L3 / R3 mapped (`pad_lb` ... + per-game `joy_map`), pointer LB / RB page scroll. Owner-tested in
  Pad Lab on PC and on the phone (GameSir G7 SE, USB-C).
- **0.51.0 (build 74), 2026-12-15**: gamepad (Xbox / XInput) in every game (STANDARDS §19e; branch `claude/xbox-gamepad`).
  Checked before release and already on master: Neon Blast ES browser strings, Red Mist hub art.
