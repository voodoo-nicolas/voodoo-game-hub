# Next app release: what goes in (started 2026-12-15, owner: "collect stuff to do for the app release")

Last release: **0.53.0 (build 78)**, 2026-12-24 (two tiers, hub demos; GitHub only, Play upload is the owner's). This file gathers everything that needs the
next APK (shared code in `scripts/common/`, `scripts/hub/`, `scripts/account/`, `project.godot`, hub art in `media/hub/`)
so it ships as ONE release. Packs need no app release; don't list them here.
Rules: **ask the owner before `release` / `bump-app`** (CLAUDE.md). One line per item: what, where it is (branch / commit), state.
When an item ships, move it to "Shipped" with the version, or delete the line.

## Ready (code done, waiting for the release)
- **Chess 3D's own hub pictures** (owner 2026-12-31, "Copy the ones we are using now, for now"; branch `claude/3d-chess-audit-plan-6c7d2d`): `media/hub/game_art/chess_3d/` tile + hero, byte copies of the Chess ones. The manifest entry still names the Chess files (`tile_art` / `hero_art`), so today's apps keep showing a picture; once this release is on most phones, drop those two fields and the hub finds the game's own folder.
- **One-time items, owned games, codes** (2026-12-31, branch `claude/3d-chess-audit-plan-6c7d2d`, for Chess 3D's sets): `store.gd` (`owns_item`, `owns_game`, `item_price`, `want_prices`, `buy_item`, `report_purchase`, `redeem_code`, `items_fresh`), `config.gd` (`STORE_ITEM_PREFIXES`), `solo.gd` (tells the hub account about its purchase; "Code for <hub>" on the unlock card). Needs the server first: migration `20270101000000_store_items.sql` + functions `purchase-verify`, `play-rtdn`, `owned-code`, `delete-account` (docs/BILLING.md "One-time items", "Owned games"). Until this release, Chess 3D's Sets card sells nothing ("Buy it in the Google Play version") and sets open only by a badge. Tests: `tools/test_store.gd`, `supabase/functions/_tests/store_test.ts`. Could also go out as a core pack (store.gd and game_info.gd are shared code), on the owner's go.
- **A badge that opens something in another game: banner with a button** (2026-12-31, same branch): `game_info.gd` (`gifts_for`, `_open_gift`): a game's manifest entry may list `"gifts": [{"game", "flag", "name", "name_es"}]`; earning that badge shows "You unlocked the <name> chess set!" with "Open <game>". No game lists one until Chess 3D's extra sets are in its pack.
- **Mini Racers hub pictures** (2026-12-31, pack v1 live): `media/hub/game_art/mini_racers/` tile + hero, taken in the game (`tools/mini_racers_cover.py`), until the owner makes art. New pictures 2027-01-02 from the v4 bedroom (cat at its true size). Until then apps show its 🏎 icon.
- **Songs: next, more / less / never; no game suggestions during play** (UX sweep, 2026-12-31): `music.gd` (`rate_song`, `next_song`, `song_taste`, weighted `_pick_song`) and `game_info.gd` (promo card only while the player still looks at the result, STANDARDS §6.8). Packs with the new kit already do both by themselves on 0.53.0. Also (2027-01-01): the next song is never the one just playing, also right after a download.
- **34 hub tiles and teasers: the whole painted title shows** (owner 2026-12-30, "Move them down"): `media/hub/game_art/<id>/` tile + hero, same pictures moved down (`tools/hub_preview_art.py`; list: `docs/audit/title_check/LIST.md`). Until then apps show the cut titles.
- **Throttle, Wave King and Rust Pilot hub pictures** (owner art 2026-12-30): `media/hub/game_art/throttle/`, `wave_kings/`, `techwars/` tile + hero. Until then apps show their 🏍 🚤 🤖 icons.
- **Muddy Throttle hub pictures** (owner art 2027-01-01, replaces Throttle's): `media/hub/game_art/throttle/` tile + hero. Until then apps show the old "Throttle" picture beside the new name.
- **Karting Chaos hub pictures** (owner art 2027-01-01, replaces Road Rage's): `media/hub/game_art/road_rage/` tile + hero. Until then apps show the old "Road Rage" picture beside the new name.
- **More hub music from the music list** (2026-12-28, owner "tired of the music"): `music.gd` (`HUB_GENRE` "menu", `_hub_list()`, hub tracks play once then the next, another first track each start), `music_library.gd` (games never get `menu` tracks). Out as core pack 4 for build 78 since 2026-12-28. Test: `tools/test_music_split.gd` (its two pause checks failed before this change too).
- **Gamepad: Start pauses and the menu stays open** (2026-12-28, found in Turned): `scripts/common/gamepad_cursor.gd`. After a gamepad had worked a menu, the pointer took a Start still held from the game for its own "back" and closed the pause menu at once, in every Pad game. Test in `tools/test_gamepad.gd`. Turned (pack v4) works round it on 0.53.0.
- **Deadly Divas hub pictures** (2026-12-24, on master): `media/hub/game_art/sniper_shot/` tile + hero (the owner's picture, name lettered). Until then apps show its 🎯 icon.
- **Spanish word "Sports" = "Deportes"** (2026-12-24, on master): `scripts/common/strings_es.gd`, from the Party games audit (Charades category).
- **Bolt Towers hub pictures** (2026-12-24, branch `game/bolt-sort`): `media/hub/game_art/bolt_towers/` tile + hero, rendered from the game. Until then apps show its 🔩 icon.
- **Digit Danger hub picture** (2026-12-24): `media/hub/game_art/digit_danger/` (code-drawn, until the owner makes art). Apps without it show the game's icon.
- **Standalone apps: delete the account inside the app; game-paid badges reach Google Play** (2026-12-26, IQ Test b2): `solo.gd`, `play_games.gd`, one hook in `achievements.gd`. Nothing changes in the hub.
- **Google Play achievements, app side** (2026-12-25, branch `ink-ninja/play-achievements`): `play_games.gd` (new), hooks in `store.gd` / `game_info.gd` / `solo.gd`, `addons/viral_play_games` in `project.godot`. Only the standalone Ink Ninja uses it; in the hub the node does not exist and the export adds nothing.
- After 0.51.2: point The Runner 2's manifest entry `tile_art` / `hero_art` at its own pictures (`media/hub/game_art/runner2/`, in the app since 0.51.2). Apps older than that would lose the picture, so do it once most phones have updated.
- **Standalone apps, app side** (2026-12-23, branch `claude/ink-ninja-standalone-play-89a19e`): `scripts/common/solo.gd` (new),
- **IQ Test hub pack v26** (2026-12-24, LIVE): one scored test + Practice free, no account; more scored tests, section tests and the Speed Round with the subscription. Test: `tools/test_iq_hub_demo.gd`.
- **Standalone IQ Test, app side** (2026-12-23): `config.gd` `SOLO["voodoo_iq"]` (package `com.viral.iqtest`), `project.godot` main scene + portrait for `solo_voodoo_iq`, `hub.py` `STANDALONE` entry. Nothing changes in the hub app.
  `store.gd` / `store_billing.gd` (one-time products, `synced`), hub-scene links through `Solo.hub_scene()` (`ui.gd`,
  `settings_drawer.gd`, `social.gd`, `consent.gd`, account + consent screens), `config.gd` `SOLO`, `project.godot`
  (`solo_ink_ninja` main scene + landscape). Inside the hub nothing changes (`Solo.active()` is false). Hub tests: see the commit.

## On a branch, not merged to master yet (merge first, with the owner's OK)
(nothing)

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
- **0.53.0 (build 78), 2026-12-24**: two tiers. 137 free games, 11 premium games with a demo (Stonewater, the 12th, stays in
  the dev category until its playthrough, owner 2026-12-24), subscription-only paywall, Terms 1.2.0 (owner: ok to start the same
  day). Packs, live list and GitHub release (APK + PC) are out. Owed: Play upload + offer, web build, IQ Test's hub pack
  (until then IQ Test is open in full), phone test, a real purchase.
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
