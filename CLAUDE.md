# Viral Gaming Hub — Claude Code instructions

Developer **Viral**; hub **"Viral Gaming Hub"** (renamed 2026-11-19; trademark filing name TBD; pending INPI/EUIPO check, `docs/HUB_V2_PLAN.md` §1). "Voodoo" is ONLY the neon-skull skin name.
Show the brand as much as you like, but always read it from `scripts/common/brand.gd` (`Brand.NAME` = hub, `Brand.DEVELOPER` = developer), never type it out: the name is still pending its trademark check, so a rename must stay a one-line change.
Free, ad-free (**no ads, ever**), ever-growing mini-game hub: Godot 4.7.2 / GDScript, no Gradle. Public repo https://github.com/voodoo-nicolas/voodoo-game-hub. ~100 games as downloadable `.pck` packs on GitHub Releases (tag `packs-v1`); goal: 100 games live before monetization ("a million games behind one icon"). Supabase: auth, leaderboards, friends/invites, Realtime rooms, entitlements. Bilingual EN/ES.
**Update 2026-12-15: the store is LIVE** (manifest `store.enabled` true since 2026-12-11, store code on master); hub `hub_monthly` **15-day free trial → $2.99/month for 3 months → $4.99/month** (owner), games $1/month (3-day trial). **Since app 0.53.0 (owner 2026-12-23): two tiers, no single-game sale, no 3-day trials** (docs/BILLING.md "Two tiers"): a game is free, or `"tier": "standalone"` (demo for everyone, full with the hub subscription; locks with `HomeKit.demo(id)` / `home.open_full(id)`). The two lines below are history.
Monetization is built but **not live**: `store.gd`, `store_billing.gd`, `paywall.gd` on branch `store` (worktree `../voodoo-game-hub-store`), not merged. Don't rebuild; integrate only when the owner says (2026-10-06: hub and games first). Plan `docs/monetization/PLAN.md`: 3-day trials for signed-in players, $0.99/game (Voodoo IQ $1.99), $4.99/month hub (7-day trial + $2.99 x 3 intro), 15 games always free.
**Update 2026-11-19:** the store is ported onto branch `feature/launch-billing` (not merged to master until the owner confirms; `store` is kept as an archive). Prices now: hub `hub_monthly` $4.99/month (Play offer: 7-day free trial + $2.99 x 3 periods), each paid game `game_<id>_monthly` $1/month (our 3-day trial). Product ids live only in `scripts/common/config.gd` (`STORE_*`), listed in `docs/BILLING.md`; `hub.py check` keeps hub.py and `_shared/store.ts` in step. PC test: `HUB_STORE=1 HUB_FAKE_BILLING=1`. Account deletion: `supabase/functions/delete-account` + `docs/ACCOUNT_DELETION.md` (any new table with user data goes in both).

## Owner
- Terse, often voice. Prefer doing over discussing. Ask only for **OPEN** plan decisions or conflicting standards.
- Checks precision: double-check counts, maths, versions, paths.
- **Never remove code/comments he marked `//`, `/* */`, `#`**; move, never delete.
- Cost-conscious: free/CC0/self-made assets first; record every asset's licence.
- Don't skip small steps. Changing a standard = update `docs/STANDARDS.md` in the same commit. If a request contradicts a standard, say so and propose the fix; don't silently pick.
- After each step: `python tools/hub.py check` + `python tools/hub.py test <id>` on touched games, commit, summarize in ≤ 5 lines.
- **Clean up when the work is finished** (owner 2026-12-30): once everything is committed and pushed, the last step is `python tools/hub.py tidy --apply` (in the background, it can take minutes): it removes old checkouts, PC test builds whose pack is live and this checkout's test leftovers; never unsaved work, store bundles or anything an open session uses. Also delete your own scratch folders under `D:\code\worktrees\`. Name PC test builds `pc-test/<game id or title>-v<pack>-test<n>`, or it cannot tell when they are published (docs/claude/build-ship.md "Tidy").
- The owner also works in Claude chat (Drive tracker, scheduled audit tasks, skills). When something you find or decide affects those, end your message with a block headed TELL CLAUDE CHAT: with ready-to-paste text.
- **Ask before**: `publish-packs`, `release`, `bump-app major`, deleting anything, Supabase schema changes, store-listing text.
- At the start of each v2 phase (`docs/HUB_V2_PLAN.md` §2) propose a task list and wait for OK.

## Docs (not auto-loaded; read before the work they cover)
- **Any game menu screen (Landing, modes, setup, level select, records, options, pause): use the `menu-redesign` skill** (`.claude/skills/menu-redesign/SKILL.md`).
- **Creating/modifying a game: use the `viral-minigame` skill** (checklist: `.claude/skills/viral-minigame/SKILL.md`). **`docs/STANDARDS.md`: full rules; read for hub screens or when the skill is unclear.** Digest below.
- `docs/HUB_V2_PLAN.md` roadmap/decisions/open questions · `docs/IP_AUDIT.md` · `reference/art/ART_STYLE.md` (+ `skins/`) · `docs/KICKOFF_PROMPT.md` (owner's v2 kickoff 2026-10-06).
- `docs/claude/` topic notes — read the one(s) for what you touch:
  - `build-ship.md`: architecture, hub.py, shipping steps, signing, local tool paths, rename safety
  - `core-pack.md`: changing the hub without an app update: the layout file (`hub_layout.json`: banner, Home rows, categories) and the core pack (shared code as a download, `boot.gd`); which change needs which route
  - `landing-styles.md`: other Landing layouts (round floating "orbs", prototype on Tarot), `fx_lib.gd` smoke/glitter + Reduce effects; pack-only, no app release
  - `menu-styles.md`: the six MENU_STYLES layouts (`menu_styles.gd`), title fonts, which game uses which
  - `landing-kit-skins.md`: Landing/Home kit, skins, Voodoo Mode, Options/Settings, text size, safe area, orientation, resume
  - `i18n-gameinfo-sfx.md`: es.json/i18n, GameInfo (How to Play, stats), Sfx, shared sound library (+ `sfx-library.md` catalog)
  - `music.md`: Music autoload, music library, Viral Music Drop
  - `accounts-online.md`: Auth, OnlineMatch/lobby, friends/invites, leaderboards, achievements
  - `hub-v2.md`: hub home/browser/profile, brand, learning hooks, hub look
  - `web-build.md`: iPhone/Safari build (no threads!)
  - `games-notes.md`: adding a game, catalog conventions, per-game notes, arcade batch, test gotchas
  - `evolution.md`: Evolution (microbe pond: engine, endless mode, owner's trait list, what is not built)
  - `turned.md`: TURNED 2D (id `turned`, was "Turned" until 2026-12-25; gothic vampire story game; the owner's story bible, brief and decisions are in `docs/turned/`; first slice = Prologue + Day 1; progressive-reveal rule)
  - `turned2.md`: Turned (id `turned2`, dev; the same story in 3D: world built in code, quality levels, asset tools, the bot)
  - `last_shift2.md`: Last Shift 3D (id `last_shift2`, dev; the rules of Last Shift run flat and unseen, a 3D view draws them; rooms and furniture built in code, own people, private Mixamo motions)
  - `wilson.md`: Beached (castaway sim on the real clock: engine, sky, debug panel, tests; decisions in `docs/wilson/`)
  - `beached2.md`: Beached (id `beached2`, back in dev since 2026-12-26, owner; was "Beached 2" until 2026-12-23, the old flat game `wilson` is now "Beached 2D" in dev: Beached remade in 3D; island units, 3D world / castaway / models files, asset tools, what is not built)
  - `the-runner.md`: The Runner (space smuggling: data file, engine, map / dock / Menu screens, 10,000-trip economy test; brief + decisions in `docs/runner/`)
  - `runner2.md`: The Runner (id `runner2`, in development since 2026-12-26; was "The Runner 2" until 2026-12-23, the old flat game `the_runner` is now "The Runner 2D" in dev: The Runner in 3D on foot; text-map places, walk view, baked sci-fi models, shop screens; story proposal in `docs/runner2/`)
  - `camera-hunter.md`: Camera Hunter (id `hue_hunt`: colour engine, room state machine, power-ups, Object rounds + ObjectJudge, shared CameraService; decisions in `docs/hue_hunt/`)
  - `stonewater.md`: Stonewater (id `wolf_pack`: the 3D world over the flat engine, ground / water shaders, scenery recipe, coats, foxes, model library `D:/dev/3d`)
  - `ink-ninja.md`: Ink Ninja (round 11: structures, lakes + drawbridge, spike boards, night stages, torch, secrets)
  - `moon-lander.md`: Moon Lander (id `moon_lander`: Classic stays as it is; RELOADED in 3D with campaign, expedition, rescue, races, daily, hangar)
  - `death.md`: DEATH (id `death`: skeleton artillery; sprite bake from the 3D skeleton, map maker, terrain shader, computer player, milestones M0-M4)
  - `road-rage.md`: Karting Chaos (id `road_rage`, "Road Rage" until 2027-01-01: 3D kart racing with items; track data, race engine, 3D world, computer drivers, what is not built)
  - `throttle.md`: Muddy Throttle (id `throttle`, "Throttle" until 2027-01-01: 3D dirt-bike racing built on Road Rage; courses, jump and trick physics, land shader, practice medals, what is not built)
  - `wave-kings.md`: Wave King (id `wave_kings`, "Wave Kings" until 2026-12-30: 3D powerboat racing built on Throttle; water and waves shared by engine and shader, three hulls, river runs, tests)
  - `mini-racers.md`: Mini Racers (id `mini_racers`: tiny convertibles in a giant house, built on Road Rage; courses and animals as data, sculpted shapes, shaders, tools, tests)
  - `chess-3d.md`: Chess 3D (id `chess_3d`, dev: chess against the computer whose pieces walk and fight; moves as timed plans, baked figures, tests)
  - `sniper-shot.md`: Deadly Divas (id `sniper_shot`, was "Sniper Shot": 1v1 sniper duel, breaking cover, shop, online; rules engine, 3D world, painted women, tests)
  - `the-hunt.md`: The Hunt (id `sniper_hold`, Adventure, free: hunts on foot in seven regions; animals with bones and organs, see-through shot film, shop, Guide; engine, 3D, tools)
  - `red-mist.md`: Red Mist (id `red_mist`: sniper contracts; flat rules engine under a 3D world, land and line of sight, quality levels, firefight and marksman, tools)
  - `techwars.md`: Rust Pilot (id `techwars`, was "TechWars" until 2026-12-30, Adventure since 2026-12-30 (owner): first-person robot armor, missions as chains of objectives; rules engine, online battles, 3D world and robots built in code, HUD, tools)
  - `neon-blast.md` (+ Sky Strike) · `poker.md` · `voodoo-iq.md` · `trace-it.md` · `creation.md` (alchemy game: data pipeline, tiers, monetization seam)
  - `menu-carousel.md`: the shared carousel menu base (`menu_carousel.gd`: screens, title, doors, layout, kit card look); with the `menu-redesign` skill
  - `model-library.md`: the 3D model library (owner's disk `D:/dev/3d`, 43 packs: Quaternius, Kenney, KayKit, Sketchfab; every model by pack, licences, which packs may not go in the repo); search with `python tools/model_lib.py find <words>`
  - `pad.md`: the shared on-screen controller (`scripts/common/pad/`: layouts, looks, options) and the dev-only Pad Lab app; read before writing any touch controls
  - Hub shell internals (hub.gd, Catalog): `scripts/hub/CLAUDE.md`. Working on one game: you shouldn't need `hub.gd`; working on the hub: shouldn't need `scripts/games/`.

## Standing rules (add a matching lint to `hub.py check` when checkable)
- Every new/modified game meets "Definition of done" below.
- **Game gaps (owner, 2026-12-01)**: when starting work on a game, run `python tools/hub.py todo <id>` and tell the owner in one line what it still lacks (tile/preview pictures, designed Landing, Skull mode, sound library, cloud save, description, kit features not yet published such as the Skull Mode badge). "Which games need work?" = `python tools/hub.py todo` (or `--item <key>`). A new hub-wide standard gets a line in `todo_items()`; a kit feature that reaches games pack by pack gets an entry in `tools/kit_rollout.json` (no sweep across games: it ships with each game's next pack).
- Only the Landing links to the hub; every other game screen has 🏠 Home → Landing.
- Packs must work on older APKs: guard every call into APK systems (`get_node_or_null()`, `ResourceLoader.exists()`, `load()` never `preload()` for APK-side scripts); `"min_build": <BUILD_NUMBER>` on the `games` entry only if unavoidable (older apps then show "Update app").
- Never overwrite a mounted `.pck`. Never delete owner comments.
- EN + ES for every string (`tools/i18n/es.json`, then `python tools/hub.py i18n`).
- Learning hook where natural (STANDARDS §15). **No alcohol *promotion* anywhere (owner, 2026-10-26: the rule exists because the old Drinking Games made drinking the consequence of play; an incidental glass with an amber drink as background scenery is fine, never a feature, label or mechanic; be responsible, follow local laws). Alcohol as a story setting only in Turned (owner, 2026-10-23: a bar; STANDARDS Game Browser section).**
- Every asset: `media/CREDITS.json` entry + licence proof in `media/licenses/`; OGG pre-encoded (~96 kbps music). Never NC/ND licences.
- Music: only from the shared `Music` autoload (docs/claude/music.md).
- Recorded sound effects: from the shared sound library `media/common/sfx/` via the game's `sound_lib.gd` (catalog `docs/claude/sfx-library.md`, rules in `docs/claude/i18n-gameinfo-sfx.md`); existing games switch with their next update.
- Ready-made sprites (space, smoke, iso dungeon/library, gothic, village, forest, characters...): shared sprite library `media/common/sprites/` via the game's `sprite_lib.gd` (catalog `docs/claude/sprite-library.md`, pictures `docs/claude/sprite-sheets/`, usage in the header of `tools/templates/sprite_lib.gd`; add art with `python tools/sprite_import.py D:/dev/sprites`).
- 3D models: from the model library (`docs/claude/model-library.md`, `python tools/model_lib.py find <words>`); copy only what the game uses into `games/<id>/models/` (shrunk, base-colour pictures only; `tools/hesperia_models.py` is the example), credit as any asset. Packs marked "Repo = no" there never go into the public repo.
- `manifest.json` is committed last.

## STANDARDS digest (full text: docs/STANDARDS.md)
- **v3 (2026-12-21)**: every rule has an id (`§8.6`, N1-N8) and a check tag. One game: `python tools/hub.py check <id>` (only its lines) and `python tools/hub.py boxes <id>` (§19f count at phone / sideways / PC, steps in `tools/box_steps.json`). Lint tests: `python tools/test_hub_lints.py`. Old wording and history: `docs/STANDARDS_HISTORY.md`. Owner art: never change landing art, `tile.webp`, `hero.webp` (§9.1; approvals in `tools/owner_art_ok.json`).
- N1 only the Landing has "← Hub"; N2 every other screen 🏠 Home (deeper ones also ‹ Back); N3 selecting a game anywhere opens its Landing; N4 Android back = one step up (Landing → Hub; during play → pause menu); N5 leaving play saves via `SaveUtil`; N6 Landing → play ≤ 2 screens, Resume/Quick Play 1 tap; N7 navigation lives in the Landing kit.
- Pause menu (redesigned games): RESUME dominant / [helps] / Restart / 🏆 Records / ⚙ Options / 🏠 Home, ❓ 📸 corner icons (old games: Resume / [helps] / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ Options / 🏠 Home).
- Landing (redesigned games): one PLAY + ≤ 2 secondary + 🏆 RECORDS + ⚙ OPTIONS + ← Hub; setup one decision per slide; no vertical scroll on navigation screens. Floating SettingsDrawer retired (stub for old packs; never delete the class).
- Helps (§17): every game offers 💡/❤/⏭... from one kit pool per game: 3 max, one back 24 h after the LAST use; exemptions only in `hub.py` `NO_HELPS` with a reason.
- Skins: Classic default, Voodoo opt-in. Kit buttons one blue colour, green only for Start/Resume off the Landing. **The Landing's PLAY/Resume is never the big green button (owner 2026-12-29, §9.8a)**: a kit look (cfg `play_look`/`play_color`, else picked from the game id) or the game's own design; check it when making or editing a game. Arcade games keep their own backgrounds.
- Layout: inside safe area, fit viewport width, test text scale 1.0 and 1.4.
- Don't market as kids' education (Google Play Families policy conflicts with Drinking Games).

## Definition of done (any game you touch)
Every applicable STANDARDS section: navigation rules, Landing, setup screens, pause/save/resume, options, 🏆 RECORDS (leaderboard + achievements + stats tabs), menu contact sheet reviewed (menu-redesign skill §6), both skins (or documented why not), safe area, text scale 1.0–1.4, EN+ES complete, shared media tiers where possible, `CREDITS.json`, IP checklist, `hub.py check` green. Modify an old game → bring it to standard or tell the owner what's missing. Sweeps across games are allowed when the owner approves them (first: the Dec-2026 audit, skills `shared-systems-audit-dec-2026` + `game-audit-dec-2026`), as long as games stay varied: each keeps or picks its own layout/menu style from the templates (`docs/MENU_STYLES.md`, landing styles), no two games in a category end up looking the same, and the carousel design ideas apply where they fit (one big image, short headline, few words, lots of air, a thread across screens: `D:/Dev/menu-redesign/SKILL.md` §1-2). Otherwise apply as each game is touched.

## Build / ship / architecture (read `docs/claude/build-ship.md` before exporting, shipping, signing or touching APK-side code)
Covers: architecture (Option B packs, manifest, autoloads), `tools/hub.py` commands, the 8-step shipping flow, app signing, local tool paths, rename safety. Hard rules that stay here:
- APK holds only shared code (`scripts/common/`, `scripts/hub/`, `scripts/account/`); games live in packs and never reference hub internals.
- Any APK-side change (or hub art in `media/hub/`) adds one line to `docs/NEXT_APP_RELEASE.md` (the list the next app release ships from).
- What goes where in the hub (banner, Home rows, categories) is `hub_layout.json`: no release. Shared code can ship as a core pack (`hub.py export-core`, testers first) once the app with `Boot` is out; **ask before `publish-core` / `core-release`**. `Boot` stays the first autoload; `boot.gd` and `version.gd` never go in a pack (docs/claude/core-pack.md).
- Package ID `com.viral.voodoo`, keystore `voodoo-release.*`, repo name, tag `packs-v1`, game ids, Supabase names, save keys: NEVER rename. Never commit the keystore or print its password.
- `python tools/hub.py check` is read-only: run before committing. Set `PYTHONIOENCODING=utf-8` before `hub.py` in Bash.
- `manifest.json` is committed last, only after packs are uploaded.

## Gotchas (don't reintroduce)
- `font_color` override does nothing on a disabled Button: use `font_disabled_color`.
- `window/stretch/aspect` must be `"expand"` (`"keep"` letterboxes).
- `--export-pack`: CLI path always wins over the preset's `export_path`; pass the exact path (`hub.py export` does).
- Nested Dictionary inside a top-level `const Array` is read-only: `.duplicate()` before mutating.
- Preset 0 needs `architectures/armeabi-v7a=true` (else 32-bit phones rejected).
- Godot force-includes the project icon and autoload scripts in every `.pck`; presets carry the `game_pack` feature (`project.godot` has `config/icon.game_pack=""`) and exclude shared folders (`sync` generates). A tiny game pack is ~10 KB.
- **`queue_free()` not `free()`** when rebuilding nodes inside their own signal handler (free is refused, node leaks, container ends a child short).
- **Never connect a lambda to an autoload's long-lived signal** (stale connections error "Lambda capture ... was freed"): connect a method, `.unbind(n)` to drop args (`Auth.signed_in.connect(_update.unbind(2))`).
- Every `HTTPRequest` needs `timeout` = `Config.HTTP_TIMEOUT` (default 0 waits forever).
- Phones send every tap twice (`ScreenTouch` + emulated `MouseButton`, mouse first): single taps handle `MouseButton` only; real multi-touch games (Speed, Air Hockey) ignore mouse when `DisplayServer.is_touchscreen_available()`.
- `get_tree().create_timer(t)` keeps running while paused: pass `create_timer(t, false)` or use the scene's tween.
- `await get_tree().create_timer()` resumes into a freed scene: use tween / child `Timer`.
- `set_anchors_preset()` on a node already in the tree keeps its size: use `set_anchors_and_offsets_preset()`.
- `Auth.reconcile_stat` and `Catalog` skip callbacks whose object is freed via `Callable.is_valid()`: pass methods, not lambdas.
- Never use Unicode die glyphs (missing on phones); draw dice.
- PC build = Forward+ renderer (`WindowsTest` preset feature `pc_build`, `project.godot` `renderer/rendering_method.pc_build`; lint): Godot 4.7's mobile renderer froze 3D games for good while building shaders the first time on the owner's Intel UHD 600 PC (Vulkan and D3D12 alike). Phones and web keep theirs (docs/claude/build-ship.md "PC renderer").
- Godot 4.7: each `draw_circle` / `draw_arc` / `draw_polyline` / `draw_colored_polygon` call costs 60-110 µs (own GPU buffer); `draw_texture_rect` / `draw_rect` / `draw_line` ~0.5 µs, `draw_multiline` ~12 µs. Hundreds per frame = lag (also when only stored: each stays its own draw call every frame): use a disc texture / multiline (Evolution's `Art.disc` / `arc` / `strip`; batched lines + triangle array: Neon Blast `arena_canvas.gd`, Gem Match). Antialiased see-through multilines are costly; stacked near-screen-size see-through shapes cost GPU fill (docs/claude/games-notes.md draw-cost audit).
- Worktrees share one Godot import cache (`.godot/imported` junction to `<code>/.godot-shared/imported`, built into `hub.py`; `hub.py cache` = status): never delete `.godot-shared`; run Godot through `hub.py` (it locks; docs/claude/build-ship.md).
- Bash heredocs mangle `\\`; headless tests and `hub.py test` share and modify the user's real saves (docs/claude/games-notes.md).
