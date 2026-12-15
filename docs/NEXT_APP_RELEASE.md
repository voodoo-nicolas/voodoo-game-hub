# Next app release: what goes in (started 2026-12-15, owner: "collect stuff to do for the app release")

Last release: **0.50.0 (build 73)**, 2026-12-15 (`a21fb9d1`, shared systems audit). This file gathers everything that needs the
next APK (shared code in `scripts/common/`, `scripts/hub/`, `scripts/account/`, `project.godot`, hub art in `media/hub/`)
so it ships as ONE release. Packs need no app release; don't list them here.
Rules: **ask the owner before `release` / `bump-app`** (CLAUDE.md). One line per item: what, where it is (branch / commit), state.
When an item ships, move it to "Shipped" with the version, or delete the line.

## Ready (code done, waiting for the release)
- **Gamepad (Xbox / XInput) in every game** (STANDARDS §19e): Pad games get sticks + buttons, every other screen a pointer.
  Branch `claude/xbox-gamepad` (79d900c3). Headless tests pass; **owner testing on PC 2026-12-15** with a real controller.

## On a branch, not merged to master yet (merge first, with the owner's OK)
- **Trial days fallback 7 -> 15 + refreshed legal text** (`game_info.gd`, `legal_text.gd`): branch `claude/cranky-pare-9f3355`
  (PR that also holds `grant_one_year_free.sql`, not run). Check the legal text against master's before merging.
- **Red Mist hub tile / preview art**: master already has `media/hub/game_art/red_mist/`; the game code is on `red-mist/look`
  (memory says the art needed that branch: re-check before release, may already be done).
- **Neon Blast browser description in Spanish** (`scripts/common/strings_es.gd`, +2 lines): branch `neon-blast-audit`.

## To check before releasing
- `python tools/hub.py check` green (2026-12-15 it has 2 errors already on master: hub rating 16+ note; `beached2/models/mix/mixamo.res`
  listed in CREDITS but missing).
- Release also rebuilds PC (`builds/voodoo-pc-v<version>.pck`) and web (`hub.py web`, split build) from the same commit.
- Owner-only, outside the code: Play Console hub offer (15-day trial, $2.99 x 3, then $4.99/mo) still to set (HUB_BOARD).

## Ideas waiting for a decision (not built)
- Gamepad extras: on-screen A/B button pictures, rumble, right-stick camera for 3D games without the Pad, 2-player local with two controllers.

## Shipped
- (nothing yet since 0.50.0)
