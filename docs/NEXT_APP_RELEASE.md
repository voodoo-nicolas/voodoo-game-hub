# Next app release: what goes in (started 2026-12-15, owner: "collect stuff to do for the app release")

Last release: **0.52.0 (build 77)**, 2026-12-23 (layout file + core pack: fewer app updates). This file gathers everything that needs the
next APK (shared code in `scripts/common/`, `scripts/hub/`, `scripts/account/`, `project.godot`, hub art in `media/hub/`)
so it ships as ONE release. Packs need no app release; don't list them here.
Rules: **ask the owner before `release` / `bump-app`** (CLAUDE.md). One line per item: what, where it is (branch / commit), state.
When an item ships, move it to "Shipped" with the version, or delete the line.

## Ready (code done, waiting for the release)
- **Bolt Towers hub pictures** (2026-12-24, branch `game/bolt-sort`): `media/hub/game_art/bolt_towers/` tile + hero, rendered from the game. Until then apps show its 🔩 icon.
- After 0.51.2: point The Runner 2's manifest entry `tile_art` / `hero_art` at its own pictures (`media/hub/game_art/runner2/`, in the app since 0.51.2). Apps older than that would lose the picture, so do it once most phones have updated.
- **Standalone apps, app side** (2026-12-23, branch `claude/ink-ninja-standalone-play-89a19e`): `scripts/common/solo.gd` (new),
- **Standalone IQ Test, app side** (2026-12-23): `config.gd` `SOLO["voodoo_iq"]` (package `com.viral.iqtest`), `project.godot` main scene + portrait for `solo_voodoo_iq`, `hub.py` `STANDALONE` entry. Nothing changes in the hub app.
  `store.gd` / `store_billing.gd` (one-time products, `synced`), hub-scene links through `Solo.hub_scene()` (`ui.gd`,
  `settings_drawer.gd`, `social.gd`, `consent.gd`, account + consent screens), `config.gd` `SOLO`, `project.godot`
  (`solo_ink_ninja` main scene + landscape). Inside the hub nothing changes (`Solo.active()` is false). Hub tests: see the commit.

## On a branch, not merged to master yet (merge first, with the owner's OK)
- **0.53.0 (build 78): two tiers** (branch `claude/hub-v78-two-tiers`): `store.gd` (states free / demo, `demo(id)`, game counts
  without dev games), `paywall.gd` (subscription only; buttons really off while Google Play works), Membership, tile and promo
  texts, sign-in errors in Spanish, Terms 1.2.0 (15-day trial, two tiers: every player is asked to accept again), kit
  `HomeKit.demo()` / `open_full()`. Replaces the text fix on `claude/cranky-pare-9f3355` (do not merge that branch).
  Order: 12 demo packs -> `hub.py tiers --apply` pushed -> this app.
  State 2026-12-24: 11 demo packs built and tested, NOT published (IQ Test waits for the owner: Supabase anonymous sign-ins). Tiers and
  Stonewater public are committed on the branch only. 137 free games are already live for build 73 (master de207828).
  Open for the owner: Terms 1.2.0 promise 30 days' notice of changes but start the same day; Play offer (15 days, $2.99 x 3, $4.99).

## To check before releasing
- Play bundle b78+: `hub.py aab` now adds the native debug symbols and signs the bundle again; check its log line
  "native debug symbols added for 6 libraries" and, after the upload, that Play Console no longer warns. The "no
  deobfuscation file" warning stays (minify is off). docs/claude/build-ship.md "Play Console warnings on the bundle".
- `python tools/hub.py check` green (2026-12-15 it has 2 errors already on master: hub rating 16+ note; `beached2/models/mix/mixamo.res`
  listed in CREDITS but missing).
- Release also rebuilds PC (`builds/voodoo-pc-v<version>.pck`) and web (`hub.py web`, split build) from the same commit.
- Owner-only, outside the code: Play Console hub offer (15-day trial, $2.99 x 3, then $4.99/mo) still to set (HUB_BOARD).

## Ideas waiting for a decision (not built)
- **STANDARDS §19f in app-side Options panels** (not built): the kit's Options card is bare since 14b13bfe, but the APK-side 🎮 Controls (`scripts/common/pad/` options) and 🔊 Sound panels still draw a box per button; make them bare text (`HomeKit.bare_button` look) in the next release.
- Gamepad extras: on-screen A/B button pictures, rumble, right-stick camera for 3D games without the Pad, 2-player local with two controllers.

## Shipped
- **0.52.0 (build 77), 2026-12-23**: the "fewer app updates" release. Layout file `hub_layout.json` (banner, Start
  here, Home rows, categories; STANDARDS §2L.15) and the core pack (`Boot` autoload, `core_update.gd`; §2L.16,
  docs/claude/core-pack.md; `Version.CORE` 2): from this version on, hub changes can ship without an app release.
  Android back inside a game no longer quits the app; back closes hub dialogs / cancels a download; "Play now,
  update later"; menu rebuilds once per change; pack versions read once; download reply fix; dev games out of
  Leaderboards; Play build's "Get Update" opens Google Play; offline sign-in message; 429 / 408 no longer signs
  out; paywall intro months from Play's offer; favorites via `SaveUtil`; Road Rage hub pictures. Report:
  docs/audit/HUB_IMPROVE_2026-12-23.md. Not phone-tested before release. Web (iPhone) build of 0.52.0 NOT made yet.
- **0.51.2 (build 76), 2026-12-23**: the intro video starts on the tap, the game loads behind it (first picture about 0.05 s instead of
  about 2 s on the owner's PC); The Runner 2's own hub pictures are in the app. Not phone-tested before release.
- **0.51.1 (build 75), 2026-12-16**: gamepad buttons reach games (0.51.0 pressed them a frame late: Beached 2's A/B/X/Y did
  nothing), LB / RB / LT / L3 / R3 mapped (`pad_lb` ... + per-game `joy_map`), pointer LB / RB page scroll. Owner-tested in
  Pad Lab on PC and on the phone (GameSir G7 SE, USB-C).
- **0.51.0 (build 74), 2026-12-15**: gamepad (Xbox / XInput) in every game (STANDARDS §19e; branch `claude/xbox-gamepad`).
  Checked before release and already on master: Neon Blast ES browser strings, Red Mist hub art.
