# Core pack and layout file: changing the hub without an app update (owner 2026-12-23)

Three ways a change reaches phones, cheapest first. Pick the first one that can carry it.

| What changes | How | Command | Live |
|---|---|---|---|
| What goes where: banner, Start here, Home rows, categories | edit `hub_layout.json` | `hub.py check`, push master | minutes |
| A game, or a shared kit inside it (Landing kit, menu styles, carousel) | the game's pack | `export` + `publish-packs`, push manifest | next tap on the game |
| Hub screens and shared systems (`scripts/common`, `scripts/hub`, `scripts/account`, `scenes/hub`) | core pack | `export-core` + `publish-core`, push manifest | the start after the next |
| Engine, native plugins, permissions, project settings, icon, `boot.gd`, `version.gd` | app release | `bump-app`, `apk` / `aab`, `release` | store / APK |

## Layout file
`hub_layout.json` at the repo root; the format is the header of `scripts/common/hub_layout.gd`. Catalog reads the
live copy (`Config.LAYOUT_URL`), else `user://hub_layout_cache.json`, else the bundled copy. `Categories.apply()`
merges its category changes over `categories.gd`'s list. `hub.py check` validates it (`lint_hub_layout`); `sync`
copies today's banner and Start here into the manifest's `featured` / `starter` for apps from before the file.
A new category can use only icons already in the app (`media/hub/icons`) and borrows another category's pictures (`"art"`).

## Core pack: how it works
- `Boot` (`scripts/common/boot.gd`) is the FIRST autoload. Godot loads each autoload's script just before making
  it, so a pack mounted in Boot's `_init()` with replace_files already serves Lang, Auth, Catalog... and all they
  preload. Proved on Godot 4.7.2 with compiled scripts (a replaced autoload, a preloaded helper, the main scene's
  script and a new file all came from the pack).
- The running app downloads (`core_update.gd`, child of Catalog, after a live manifest): size + SHA-256 checked,
  then the pack's directory is rewritten to keep only shared code (`CoreUpdate.keeps`). State in
  `user://core/state.json`. Nothing changes in the running session.
- Next start: Boot mounts it when its number is above `Version.CORE` and its build range fits.
- **Guard**: a start with a pack mounted writes `tries = 1`; the hub's `_ready` ends with `Boot.confirm()`. A start
  that finds `tries` still 1 runs the app's own code and counts a strike; 2 strikes mark that version bad for good.
  A broken pack therefore costs a player at most two bad starts, each followed by a good one.
- **Testers first**: `export-core` writes the entry with `"testers": true`; only accounts in the Supabase `testers`
  table take it. `core-release` opens it to everyone.
- Options ▸ About shows "Hub code N" (and what waits for the next start).
- Off in the editor, headless tests (`HUB_CORE=1` forces it on), the web build (the page is the update) and dev
  apps that start in a game.

## Numbers
`Version.CORE` = the core the APK carries. `bump-app` raises it above every published core pack and rewrites
`tools/core_base.json` (the build core packs are made for, with a fingerprint of `project.godot` and the named
classes). `export-core` numbers the pack one above everything so far and refuses when the fingerprint changed
(a pack can't change autoloads, the input map, project settings or the app's class list: load new scripts by path).
Manifest `"core"`: one entry per app build; several entries serve several app generations.

## Rules
- Never put `boot.gd` or `version.gd` in a pack; never add a `class_name` in shared code between app releases.
- A core pack's code runs on the APK it names: guard every use of something a newer APK added, as packs do.
- Core file names carry their version (`core-v3.pck`) and are never overwritten.
- Play policy: the app must stay what its listing says. Payments, permissions, age rating, store text: app release.
- Ask the owner before `publish-core` and before `core-release`. `manifest.json` is committed last.
- Not built: shared kits for all games at once (each game still carries its own copy), hub art in the core pack.

## Sent so far
- **Core 4** (2026-12-28, the first one; for build 78 only, everyone): the hub's music change (`music.gd`, `music_library.gd`, docs/claude/music.md). Built from the build-78 commit (`bc1cbef5`) plus those two files in a side checkout, because master's `project.godot` had moved on (the Play Games plugin line) and `export-core` refuses then; `cmd_sync` was skipped there (the old checkout fails today's check). Tried on a built PC app first: mounted, hub up, start confirmed.

## Testing
`tools/test_hub_layout.gd` covers the rules (pick, keeps, state, directory rewrite). The start-up half needs a
built app: build the PC app, run `export-core`, put `builds/core/core-vN.pck` and a matching `state.json` in the
app's `user://core/`, start it, and read Options ▸ About. To see the guard, give it a pack whose hub script fails.
