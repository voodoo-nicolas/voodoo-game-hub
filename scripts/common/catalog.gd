extends Node

## Autoload `Catalog`: the game list plus everything about getting a game's
## .pck onto the device and mounted. The hub is only UI on top of this.
##
## Why an autoload rather than hub.gd state: the hub scene is freed every time
## a game starts, but "which packs are mounted in this process" and "did we
## already fetch the manifest / check for an app update" must survive that.
##
## Catalog source, best first:
##   1. the live manifest.json from GitHub (fetched in the background),
##   2. user://manifest_cache.json (the last live copy that parsed cleanly),
##   3. res://manifest.json bundled into the APK (so a first launch offline
##      still shows every game).
## Adding a game to manifest.json therefore shows it in already-installed apps
## without an APK update -- see "min_build" below for when that's unsafe.
##
## Archived games (since v0.29, HUB_V2_PLAN §6): a category or game with
## "archived": true stays in manifest.json -- packs, ids and saves are kept --
## but is dropped here, so the hub never lists, launches, resumes or accepts
## invites for it. Apps before v0.29 ignore the flag and still list it.

const Config = preload("res://scripts/common/config.gd")
const Version = preload("res://scripts/common/version.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")

const HubLayout = preload("res://scripts/common/hub_layout.gd")
const CoreUpdate = preload("res://scripts/common/core_update.gd")

const BUNDLED_MANIFEST := "res://manifest.json"
const CACHED_MANIFEST := "user://manifest_cache.json"
## hub_layout.json (hub_layout.gd): banner, Home rows, category changes. Same three sources.
const BUNDLED_LAYOUT := "res://hub_layout.json"
const CACHED_LAYOUT := "user://hub_layout_cache.json"
const PACK_VERSIONS_PATH := "user://pack_versions.json"
const PACKS_DIR := "user://packs"
const PACK_MAGIC := "GDPC"

## Tile states, see state_of().
const STATE_SOON := "soon"
const STATE_READY := "ready"
const STATE_DOWNLOAD := "download"
const STATE_NEEDS_APP_UPDATE := "needs_app_update"

## Emitted when `categories` changed (a newer live manifest arrived).
signal catalog_changed

## [{name, icon, games: [game]}]. A game is {title, icon} for a "coming soon"
## placeholder, or {id, title, icon, scene, version, url, min_build}.
var categories: Array = []
## The hub's hidden "dev" category (games not finished yet) is shown only to accounts listed in
## the Supabase `testers` table (supabase/migrations/20261130000000_testers.sql). HubData.sync_tester()
## sets this after sign-in; the answer is cached in user://tester.json so it also works offline.
const DEV_CATEGORY := "dev"
const TESTER_PATH := "user://tester.json"
var dev_access := false
var _games_by_id: Dictionary = {}
## Ids of archived games (see the header), for screens that list games from
## saved stats rather than from `categories`.
var archived_ids: Dictionary = {}

## Games whose scene already existed before this process mounted anything --
## i.e. running from the editor or a full desktop build. Those launch straight
## from local source instead of downloading the published pack over it.
var _bundled: Dictionary = {}
## Packs mounted in this process. A mounted pack is never re-downloaded until
## the next app start: Godot reads a mounted .pck lazily by file offset, so
## overwriting it underneath would feed the game corrupt data.
var _mounted: Dictionary = {}
var _downloads: Dictionary = {}  # pack id -> HTTPRequest in flight

## PC build (Windows export, not the editor; since 2026-11-05): every game is
## bundled, but a game published after the build was made is downloaded like
## on the phone and laid over the bundled copy ("overlay", see
## _mount_overlay), so the PC no longer lags behind the phone between app
## releases. The editor keeps playing local source.
var _pc_overlay := false
## id -> the version in the manifest this build shipped with (its bundled copy).
var _bundled_version: Dictionary = {}
const OVERLAY_DIR := "user://packs/pc"

var _fetch_in_flight := false
var _last_fetch_ok_msec := -1
var _manifest_waiters: Array[Callable] = []

## Set once the hub has checked GitHub for a newer APK this session, so
## returning to the hub doesn't re-hit the rate-limited API or re-nag.
var app_update_checked := false
## The manifest's top-level "store" block (read by the Store autoload).
var store_config: Dictionary = {}
## Layout D (v0.43): Home banner picks and the first-launch "Start here" row (manifest top level).
var featured: Array = []
var starter: Array = []
const Categories = preload("res://scripts/hub/categories.gd")
## The layout file, cleaned by HubLayout.parse(); {} = none, the hub's built-in Home.
var layout: Dictionary = {}
var _manifest_featured: Array = []   # the manifest's own picks: used when the layout names none
var _manifest_starter: Array = []
## The core pack downloader (core_update.gd) and the manifest's last "core" value.
var _core: Node = null
var _core_raw: Variant = null

## Age ratings (since v0.35, compliance pack Task 4). Each manifest game has
## "content": {"min_age", "descriptors", "notes"}. When the manifest carries any
## content block at all, a game WITHOUT one counts as 18+ (fail closed) and is
## hidden; an old manifest with none at all is left alone, so an outdated cache
## can't blank the hub. `categories` holds only the games this player's age
## bracket allows (see refilter); `show_locked` also lists the rest, marked
## game.locked, which can't be opened or downloaded.
## Owner 2026-11-13: locked games stay in the list, greyed out with a padlock.
# var show_locked := false
var show_locked := true
var _all_categories: Array = []
var _ratings_active := false

func _ready() -> void:
	# Keep working while a game is paused (GameInfo pauses the tree).
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tcache = SaveUtil.read(TESTER_PATH)
	dev_access = tcache is Dictionary and bool(tcache.get("ok", false))
	var au := get_node_or_null("/root/Auth")
	if au != null and au.has_signal("signed_out"):
		au.signed_out.connect(_on_signed_out)
	DirAccess.make_dir_recursive_absolute(PACKS_DIR)
	_remove_partial_downloads()
	_core = CoreUpdate.new()
	_core.name = "CoreUpdate"
	add_child(_core)
	# The layout first: the manifest's games are sorted into its categories.
	var cached_layout = SaveUtil.read(CACHED_LAYOUT)
	var layout_usable: bool = cached_layout is Dictionary and int(cached_layout.get("_cached_by_build", 0)) >= Version.BUILD_NUMBER
	if not (layout_usable and _apply_layout(cached_layout)):
		_apply_layout(_read_json_file(BUNDLED_LAYOUT))

	# A cache written by an older APK is ignored: the newer bundled manifest
	# that shipped with this build is at least as fresh.
	var cached = SaveUtil.read(CACHED_MANIFEST)
	var cache_usable: bool = cached != null and int(cached.get("_cached_by_build", 0)) >= Version.BUILD_NUMBER
	if not (cache_usable and _apply_manifest(cached)):
		if not _apply_manifest(_read_json_file(BUNDLED_MANIFEST)):
			push_error("Catalog: bundled manifest.json is missing or malformed")

	if OS.has_feature("web"):  # the games come in their own files beside the hub's (web.gd)
		load("res://scripts/common/web.gd").mount_game_packs()
	for id in _games_by_id:
		if ResourceLoader.exists(_games_by_id[id].scene):
			_bundled[id] = true

	_pc_overlay = PcUpdater.is_supported()
	if _pc_overlay:
		_read_bundled_versions()
		_mount_ready_overlays()

	refresh_manifest()

# ---------- queries ----------

func get_game(id: String) -> Dictionary:
	return _games_by_id.get(id, {})

func is_archived(id: String) -> bool:
	return archived_ids.has(id)

func state_of(game: Dictionary) -> String:
	if not game.has("id"):
		return STATE_SOON
	if int(game.get("min_build", 0)) > Version.BUILD_NUMBER:
		return STATE_NEEDS_APP_UPDATE
	# The web build bundles every game it has and can't download packs
	# (GitHub's release downloads send no CORS headers): a game added since
	# it was built needs the newer page.
	if OS.has_feature("web") and not _bundled.has(game.id):
		return STATE_NEEDS_APP_UPDATE
	if _bundled.has(game.id) or _mounted.has(game.id) or is_downloaded(game.id):
		return STATE_READY
	return STATE_DOWNLOAD

func is_downloaded(id: String) -> bool:
	return FileAccess.file_exists(_pack_path(id))

func local_version(id: String) -> int:
	# var data = SaveUtil.read(PACK_VERSIONS_PATH)
	# return 0 if data == null else int(data.get(id, 0))
	return int(_pack_versions().get(id, 0))

## user://pack_versions.json, read once: every tile asks for its version on every menu build
## (150+ file reads and JSON parses per build until 2026-12-23).
var _versions: Dictionary = {}
var _versions_read := false

func _pack_versions() -> Dictionary:
	if not _versions_read:
		var data = SaveUtil.read(PACK_VERSIONS_PATH)
		_versions = data if data is Dictionary else {}
		_versions_read = true
	return _versions

## True if tapping this game must download before it can launch: never
## downloaded, or a newer version is published and it isn't mounted yet.
func needs_download(id: String) -> bool:
	if _overlays(id):
		# PC build: what the session mounted is a separate overlay copy (user://overlay), so the
		# downloaded pack can be replaced even while mounted; it applies at the next start. (A stale
		# pack mounted at startup used to block its own update for ever.)
		return int(get_game(id).get("version", 0)) > installed_version(id)
	if _mounted.has(id):
		return false
	if _bundled.has(id):
		return false
	if not is_downloaded(id):
		return true
	return int(get_game(id).get("version", 0)) > local_version(id)

## Downloaded games with a newer published pack: [id]. A pack mounted this
## session is left out unless `include_mounted` (it updates after the next app
## start); games running from local source (editor) never count.
func updates_available(include_mounted: bool = false) -> Array:
	var data = _pack_versions()
	var out: Array = []
	for id in _games_by_id:
		if _overlays(id):
			if (include_mounted or not _mounted.has(id)) and int(_games_by_id[id].get("version", 0)) > installed_version(id):
				out.append(id)
			continue
		if _bundled.has(id) or (_mounted.has(id) and not include_mounted) or not is_downloaded(id):
			continue
		var mine := 0 if data == null else int(data.get(id, 0))
		if int(_games_by_id[id].get("version", 0)) > mine:
			out.append(id)
	return out

## One game's check (tiles): its downloaded copy is older than the published pack.
func has_update(id: String) -> bool:
	if _overlays(id):
		return int(get_game(id).get("version", 0)) > installed_version(id)
	if _bundled.has(id) or not is_downloaded(id):
		return false
	return int(get_game(id).get("version", 0)) > local_version(id)

func is_mounted(id: String) -> bool:
	return _mounted.has(id)

## True on the PC build for a bundled game: a newer published pack is
## downloaded and laid over the bundled copy.
func _overlays(id: String) -> bool:
	return _pc_overlay and _bundled.has(id)

## The version this device plays: the downloaded pack's, or on the PC build
## the newer of the bundled copy and a downloaded pack.
func installed_version(id: String) -> int:
	if _overlays(id):
		return max(int(_bundled_version.get(id, 0)), local_version(id) if is_downloaded(id) else 0)
	return local_version(id)

## The hub's version line for a game: "Version 11", plus a note when a newer
## pack is out for the copy on this device. "" for a "coming soon" placeholder.
func version_text(game: Dictionary) -> String:
	if not game.has("id"):
		return ""
	var id := str(game.id)
	var published := int(game.get("version", 0))
	if not _overlays(id) and (_bundled.has(id) or not is_downloaded(id)):
		return tr("Version %d") % published
	var mine := installed_version(id)
	if published <= mine:
		return tr("Version %d") % mine
	if _mounted.has(id):
		return tr("Version %d · version %d is out: restart the app to get it") % [mine, published]
	return tr("Version %d · update to version %d: ▶ Play installs it") % [mine, published]

func is_downloading(id: String) -> bool:
	return _downloads.has(id)

func manifest_is_fresh(max_age_sec: int = Config.MANIFEST_MAX_AGE_SEC) -> bool:
	return _last_fetch_ok_msec >= 0 and Time.get_ticks_msec() - _last_fetch_ok_msec < max_age_sec * 1000

# ---------- manifest ----------

## Fetches the live manifest unless one fetched within max_age_sec is already
## in hand. on_done(ok: bool) always fires exactly once (deferred when there's
## nothing to fetch), even offline -- callers then just use what they have.
func refresh_manifest(max_age_sec: int = 0, on_done: Callable = Callable()) -> void:
	if max_age_sec > 0 and manifest_is_fresh(max_age_sec):
		if on_done.is_valid():
			_safe_call.call_deferred(on_done, [true])
		return
	if on_done.is_valid():
		_manifest_waiters.append(on_done)
	if _fetch_in_flight:
		return
	_fetch_in_flight = true
	_get_json(Config.MANIFEST_URL, _on_manifest_fetched)
	_get_json(Config.LAYOUT_URL, _on_layout_fetched)

## The live hub_layout.json. A bad or missing file changes nothing (the last good one stays).
func _on_layout_fetched(parsed: Variant) -> void:
	if not (parsed is Dictionary):
		return
	var before := JSON.stringify([layout, featured, starter])
	if not _apply_layout(parsed):
		return
	var to_cache: Dictionary = parsed.duplicate()
	to_cache["_cached_by_build"] = Version.BUILD_NUMBER
	SaveUtil.write(CACHED_LAYOUT, to_cache)
	if JSON.stringify([layout, featured, starter]) != before:
		categories = refiltered()
		catalog_changed.emit()

## Adopts a layout file; false (nothing changed) when it isn't one this app understands.
func _apply_layout(raw: Variant) -> bool:
	var parsed := HubLayout.parse(raw)
	if parsed.is_empty():
		return false
	layout = parsed
	Categories.apply(layout.categories, layout.order)
	_resolve_categories()
	_refresh_picks()
	return true

## Each game's category id: its own when the category exists (app list + layout file), else the
## old group's, else the fallback. Run again whenever the manifest or the layout changes.
func _resolve_categories() -> void:
	for cat in _all_categories:
		for g in cat.games:
			var want := str(g.get("category_raw", ""))
			g["category"] = want if Categories.is_valid(want) else str(Categories.FROM_OLD.get(str(cat.get("name", "")), Categories.FALLBACK))

## Banner and Start here: the layout file's picks that are on today, else the manifest's.
func _refresh_picks() -> void:
	var today := HubLayout.today()
	if bool(layout.get("has_banner", false)):
		featured = _id_list(layout.banner.filter(func(e): return HubLayout.active(e, today)).map(func(e): return e.id))
	else:
		featured = _manifest_featured
	starter = _id_list(layout.starter) if bool(layout.get("has_starter", false)) else _manifest_starter

## The banner's small line for a game: the layout file's own ("New"), else "" (the hub then
## writes "Featured").
func banner_tag(id: String) -> String:
	for e in layout.get("banner", []):
		if str(e.id) == id:
			var es := TranslationServer.get_locale().begins_with("es")
			return str(e.tag_es) if es and str(e.tag_es) != "" else str(e.tag)
	return ""

## Home's rows under Continue playing, as keys for the hub: "new", "updated", "favs",
## "cat:<id>", "row:<id>". `shown_categories`: the rail's categories, in its order.
func home_rows(shown_categories: Array) -> Array:
	var keys: Array = []
	if not bool(layout.get("has_home", false)):
		keys = ["new", "updated", "favs"]
		for c in shown_categories:
			keys.append("cat:" + str(c))
		return keys
	var today := HubLayout.today()
	var placed := {}
	for row in layout.home:
		if str(row.key).begins_with("cat:"):
			placed[str(row.key).trim_prefix("cat:")] = true
	for row in layout.home:
		var key := str(row.key)
		if key == "cats":
			for c in shown_categories:
				if not placed.has(str(c)):
					keys.append("cat:" + str(c))
		elif key.begins_with("cat:"):
			if shown_categories.has(key.trim_prefix("cat:")):
				keys.append(key)
		elif HubLayout.active(row, today):
			keys.append(key)
	return keys

## A layout row ("row:<id>"): {title, games: [game]}; {} when the file has no such row.
func layout_row(key: String) -> Dictionary:
	for row in layout.get("home", []):
		if str(row.key) != key:
			continue
		var es := TranslationServer.get_locale().begins_with("es")
		var games: Array = []
		for id in row.get("games", []):
			var g := get_game(str(id))
			if not g.is_empty():
				games.append(g)
		var tag := str(row.get("tag", ""))
		if tag != "":
			for g in all_games():
				if (g.get("tags", []) as Array).has(tag) and not games.has(g):
					games.append(g)
		return {"title": str(row.title_es) if es and str(row.get("title_es", "")) != "" else str(row.title), "games": games}
	return {}

func _on_manifest_fetched(parsed: Variant) -> void:
	_fetch_in_flight = false
	var ok := false
	if typeof(parsed) == TYPE_DICTIONARY:
		# var before := JSON.stringify(categories)
		# 2026-12-23: the banner and Start here picks count too (a manifest that changed only
		# those was adopted silently and the banner stayed stale until the next start).
		var before := JSON.stringify([categories, featured, starter])
		ok = _apply_manifest(parsed)
		if ok:
			_last_fetch_ok_msec = Time.get_ticks_msec()
			_check_core()
			var to_cache: Dictionary = parsed.duplicate()
			to_cache["_cached_by_build"] = Version.BUILD_NUMBER
			SaveUtil.write(CACHED_MANIFEST, to_cache)
			if JSON.stringify([categories, featured, starter]) != before:
				catalog_changed.emit()
	var waiters := _manifest_waiters
	_manifest_waiters = []
	for cb in waiters:
		_safe_call(cb, [ok])

## Validates and adopts a manifest. Returns false (and changes nothing) if it
## doesn't look right, so one bad push to manifest.json can't blank the hub.
func _apply_manifest(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var raw_games = data.get("games")
	var raw_categories = data.get("categories")
	if typeof(raw_games) != TYPE_DICTIONARY or typeof(raw_categories) != TYPE_ARRAY or raw_categories.is_empty():
		return false

	var games_by_id := {}
	for id in raw_games:
		var entry = raw_games[id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		games_by_id[str(id)] = {
			"id": str(id),
			"version": int(entry.get("version", 1)),
			"url": str(entry.get("url", Config.PACK_BASE_URL + str(id) + ".pck")),
			"scene": str(entry.get("scene", "res://scenes/games/%s/%s.tscn" % [id, id])),
			"min_build": int(entry.get("min_build", 0)),
			# Since v0.43 (Layout D): when the pack version last changed (Home "Recently updated").
			"updated": str(entry.get("updated", "")),
		}

	var archived := {}
	for raw_cat in raw_categories:
		if typeof(raw_cat) != TYPE_DICTIONARY or typeof(raw_cat.get("games")) != TYPE_ARRAY:
			continue
		for raw_game in raw_cat.games:
			if typeof(raw_game) == TYPE_DICTIONARY and raw_game.get("id", "") != "" \
					and (raw_cat.get("archived", false) == true or raw_game.get("archived", false) == true):
				archived[str(raw_game.id)] = true
	for id in archived:
		games_by_id.erase(id)

	var new_categories := []
	var ratings_seen := false
	for raw_cat in raw_categories:
		if typeof(raw_cat) != TYPE_DICTIONARY or typeof(raw_cat.get("games")) != TYPE_ARRAY:
			continue
		if raw_cat.get("archived", false) == true:
			continue
		var cat_games := []
		for raw_game in raw_cat.games:
			if typeof(raw_game) != TYPE_DICTIONARY:
				continue
			if archived.has(str(raw_game.get("id", ""))):
				continue
			var title := str(raw_game.get("title", "?"))
			var icon := str(raw_game.get("icon", "🎮"))
			var id := str(raw_game.get("id", ""))
			var game: Dictionary = games_by_id[id] if id != "" and games_by_id.has(id) else {}
			game["title"] = title
			game["icon"] = icon
			_copy_localized(raw_game, game, "title")
			# Since v0.25, for the Multiplayer and Leaderboards screens:
			# "modes" ("online,local,cpu,party") and "board" (the stat its
			# leaderboard ranks; "none" = no board).
			game["modes"] = str(raw_game.get("modes", ""))
			game["board"] = str(raw_game.get("board", "Best score"))
			# Since v0.32 (STANDARDS §15): what the game teaches, e.g.
			# ["vocab", "math"]; empty = nothing in particular.
			var learn = raw_game.get("learn", [])
			game["learn"] = learn if learn is Array else []
			# Since v0.34, Game Browser filters: "quick" = a round fits in ~5
			# minutes, "original" = a Viral original (not a classic).
			game["quick"] = raw_game.get("quick", false) == true
			game["original"] = raw_game.get("original", false) == true
			# Since v0.35: similar games sit together ("Sudoku", "Solitaire"...);
			# a category lists by family, then title (_family_less below).
			game["family"] = str(raw_game.get("family", ""))
			# Since v0.36, new Game Browser: optional one-line description
			# ("desc" + "desc_<lang>") and art paths (res://...); see hub_art.gd.
			game["desc"] = str(raw_game.get("desc", ""))
			_copy_localized(raw_game, game, "desc")
			game["tile_art"] = str(raw_game.get("tile_art", ""))
			game["hero_art"] = str(raw_game.get("hero_art", ""))
			var content = raw_game.get("content", null)
			game["has_content"] = typeof(content) == TYPE_DICTIONARY
			game["min_age"] = int(content.get("min_age", 18)) if typeof(content) == TYPE_DICTIONARY else 18
			game["descriptors"] = content.get("descriptors", []) if typeof(content) == TYPE_DICTIONARY and content.get("descriptors", []) is Array else []
			game["content_notes"] = str(content.get("notes", "")) if typeof(content) == TYPE_DICTIONARY else ""
			if typeof(content) == TYPE_DICTIONARY:
				ratings_seen = true
			# Store (docs/monetization/PLAN.md): free forever, no trial needed.
			game["free"] = bool(raw_game.get("free", false))
			# Since 0.53.0, two tiers (owner 2026-12-23): "standalone" = a demo for everyone, the full
			# game with the hub subscription; anything else = free. "free" above is what older apps read.
			game["tier"] = str(raw_game.get("tier", ""))
			# Since v0.43, Layout D (scripts/hub/categories.gd): the game's category id (unknown
			# or missing = the fallback; older apps read the old groups instead), lowercase
			# tags for search and its filter chips, and the date it was added (Home "New").
			var cat_id := str(raw_game.get("category", ""))
			game["category_raw"] = cat_id   # _resolve_categories() runs again when the layout file changes
			game["category"] = cat_id if Categories.is_valid(cat_id) else str(Categories.FROM_OLD.get(str(raw_cat.get("name", "")), Categories.FALLBACK))
			var tags = raw_game.get("tags", [])
			game["tags"] = tags.map(func(x): return str(x).to_lower()) if tags is Array else []
			game["added"] = str(raw_game.get("added", ""))
			cat_games.append(game)
		cat_games.sort_custom(_family_less)
		var category := {
			"name": str(raw_cat.get("name", "")),
			"icon": str(raw_cat.get("icon", "")),
			"games": cat_games,
		}
		_copy_localized(raw_cat, category, "name")
		new_categories.append(category)
	if new_categories.is_empty():
		return false

	# No content block while the manifest has any = unrated = hidden for everyone.
	for cat in new_categories:
		for g in cat.games:
			g["unrated"] = ratings_seen and not bool(g.get("has_content", false))
	_all_categories = new_categories
	_ratings_active = ratings_seen
	categories = refiltered()
	_games_by_id = games_by_id
	archived_ids = archived
	# The Store autoload's switch: {"enabled", "trial_days", "promos"}; missing = off.
	store_config = data.get("store") if data.get("store") is Dictionary else {}
	# Layout D Home: the owner's picks (manifest top level; missing / archived ids are skipped).
	_manifest_featured = _id_list(data.get("featured"))
	_manifest_starter = _id_list(data.get("starter"))
	_refresh_picks()
	_core_raw = data.get("core")
	return true

func _id_list(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			if typeof(x) == TYPE_STRING and not archived_ids.has(x) and _games_by_id.has(x) and not out.has(x):
				out.append(x)
	return out

## Every listed game the player may see (age filter applied), each once, in category order.
func all_games() -> Array:
	var out: Array = []
	var seen := {}
	for cat in categories:
		for g in cat.games:
			var id := str(g.get("id", ""))
			if id != "" and not seen.has(id):
				if not dev_access and str(g.get("category", "")) == DEV_CATEGORY:
					continue   # unfinished games: testers only
				seen[id] = true
				out.append(g)
	return out

## A game in the hidden "dev" category. Owner rule 2026-12-14 (STANDARDS §2): it shows only in
## In development, never in another list (New, Recently updated, Continue playing, Favorites, the
## banner, search, Multiplayer...).
func is_dev(g: Dictionary) -> bool:
	return str(g.get("category", "")) == DEV_CATEGORY

func set_dev_access(ok: bool) -> void:
	if ok == dev_access:
		return
	dev_access = ok
	_check_core()   # a tester may now be offered a core pack that is still testers-only
	catalog_changed.emit()

func _on_signed_out() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TESTER_PATH))
	set_dev_access(false)

## The games of one Layout D category id, in the old groups' order (family, then title). The
## layout file may add games from other categories ("also_in") and put some first ("first").
## A game in development never shows anywhere else, and nothing is added to In development.
func games_in(category_id: String) -> Array:
	var also: Dictionary = layout.get("also_in", {})
	var out: Array = all_games().filter(func(g):
		if str(g.get("category", "")) == category_id:
			return true
		return category_id != DEV_CATEGORY and not is_dev(g) and (also.get(str(g.get("id", "")), []) as Array).has(category_id))
	var lead: Array = Categories.first(category_id)
	if not lead.is_empty():
		var head: Array = []
		for id in lead:
			for g in out:
				if str(g.get("id", "")) == str(id):
					head.append(g)
		out = head + out.filter(func(g): return not head.has(g))
	return out

## Core pack (boot.gd, core_update.gd): only ever from a live manifest, never the cache.
func _check_core() -> void:
	if _core != null and _last_fetch_ok_msec >= 0:
		_core.check(_core_raw, dev_access)

## Options > About: "Hub code 3" (and what waits for the next start); "" where core packs are off.
func core_text() -> String:
	return "" if _core == null else _core.status_text()

## Category order: by family (a game without one counts as its own family),
## then title; "coming soon" placeholders (no id) last. English titles, so the
## order doesn't change with the language.
func _family_less(a: Dictionary, b: Dictionary) -> bool:
	var a_real: bool = a.has("id")
	var b_real: bool = b.has("id")
	if a_real != b_real:
		return a_real
	var ka: String = str(a.get("family", "")) if str(a.get("family", "")) != "" else str(a.get("title", ""))
	var kb: String = str(b.get("family", "")) if str(b.get("family", "")) != "" else str(b.get("title", ""))
	var c := ka.naturalnocasecmp_to(kb)
	if c != 0:
		return c < 0
	return str(a.get("title", "")).naturalnocasecmp_to(str(b.get("title", ""))) < 0

## The oldest game rating this player's account allows (from the age bracket they
## gave; guests and unknown ages get the youngest account's limit).
func max_age() -> int:
	return preload("res://scripts/common/consent.gd").max_game_age()

## True if the game's rating is above what this player's account allows, or
## Options > Safety hides it (safety_reason).
func is_age_locked(game: Dictionary) -> bool:
	if not game.has("id"):
		return false
	if safety_reason(game) != "":
		return true
	if not _ratings_active:
		return false
	return bool(game.get("unrated", false)) or int(game.get("min_age", 18)) > max_age()

## Options > Safety (owner 2026-11-13). Games of a kind the descriptors don't
## cover are listed by id here (APK-side, so no manifest change is needed).
const SAFETY_IDS := {
	"occult": ["spirit_board", "tarot", "fortune_ball"],
	"gambling": ["blackjack", "video_poker"],
	"horror": [],
	"violence": [],
}
## Manifest content descriptors that also count for a Safety switch.
const SAFETY_DESCRIPTORS := {
	"gambling": ["simulated_gambling"],
	"horror": ["horror"],
	"violence": ["violence_cartoon", "violence_realistic", "blood"],
}

## The Safety switch that hides this game, translated ("" = none).
func safety_reason(game: Dictionary) -> String:
	var st = get_node_or_null("/root/Settings")
	if st == null or not st.has_method("safety_on"):
		return ""
	var id := str(game.get("id", ""))
	var lim: int = st.safety_max_age()
	if lim > 0 and int(game.get("min_age", 3)) > lim:
		return tr("Safety: over ages %d+") % lim
	var desc: Array = game.get("descriptors", [])
	var names := {"occult": tr("Safety: occult themes"), "gambling": tr("Safety: gambling"),
		"horror": tr("Safety: horror"), "violence": tr("Safety: violence")}
	for key in names:
		if not st.safety_on(key):
			continue
		if id in SAFETY_IDS.get(key, []):
			return names[key]
		for d in SAFETY_DESCRIPTORS.get(key, []):
			if d in desc:
				return names[key]
	return ""

## Options > Safety > online play off: no lobbies, invites or Multiplayer.
func online_blocked() -> bool:
	var st = get_node_or_null("/root/Settings")
	return st != null and st.has_method("safety_on") and st.safety_on("online")

## "Ages 7+ · Cartoon violence" for the Landing's rating line; "" when the game has
## no content block (or the manifest has no ratings at all).
func rating_text(game: Dictionary) -> String:
	if game.is_empty() or not bool(game.get("has_content", false)):
		return ""
	var parts := PackedStringArray([tr("Ages %d+") % int(game.get("min_age", 3))])
	for d in game.get("descriptors", []):
		match str(d):
			"violence_cartoon": parts.append(tr("Cartoon violence"))
			"violence_realistic": parts.append(tr("Realistic violence"))
			"blood": parts.append(tr("Blood"))
			"horror": parts.append(tr("Horror themes"))
			"simulated_gambling": parts.append(tr("Simulated gambling"))
			"alcohol_reference": parts.append(tr("Alcohol references"))
			"drug_reference": parts.append(tr("Drug references"))
			"crude_humor": parts.append(tr("Crude humour"))
			"strong_language": parts.append(tr("Strong language"))
			"sexual_content": parts.append(tr("Sexual content"))
			"online_interaction": parts.append(tr("Online interaction"))
			"user_generated_content": parts.append(tr("User-generated content"))
	return " · ".join(parts)

## "Ages 16+" (translated) for a locked game.
func age_reason(game: Dictionary) -> String:
	var why := safety_reason(game)
	if why != "":
		return why
	if bool(game.get("unrated", false)):
		return tr("Not rated")
	return tr("Ages %d+") % int(game.get("min_age", 18))

## `_all_categories` minus the games the player's age bracket doesn't allow
## (kept, marked locked, when show_locked is on).
func refiltered() -> Array:
	var out: Array = []
	for cat in _all_categories:
		var kept: Array = []
		for g in cat.games:
			var locked := is_age_locked(g)
			if locked and not show_locked:
				continue
			g["locked"] = locked
			kept.append(g)
		var copy: Dictionary = cat.duplicate()
		copy["games"] = kept
		out.append(copy)
	return out

## How many games the player's age bracket hides.
func locked_count() -> int:
	var n := 0
	for cat in _all_categories:
		for g in cat.games:
			if is_age_locked(g):
				n += 1
	return n

## Re-applies the age limit (after the player gave their age, or toggled show_locked).
func refilter() -> void:
	if _all_categories.is_empty():
		return
	categories = refiltered()
	catalog_changed.emit()

## Carries "<field>_<lang>" translations (e.g. "title_es") from the manifest
## into the entry; Lang.pick() chooses between them at display time.
func _copy_localized(from: Dictionary, to: Dictionary, field: String) -> void:
	for key in from:
		if str(key).begins_with(field + "_"):
			to[str(key)] = str(from[key])

# ---------- download + mount ----------

## Downloads a game's pack to a temp file, checks it really is a .pck, then
## swaps it in. on_done(error: String) -- "" on success. Returns the
## HTTPRequest so the caller can poll progress; null if it couldn't start.
func download(id: String, on_done: Callable) -> HTTPRequest:
	var game := get_game(id)
	if game.is_empty():
		_safe_call.call_deferred(on_done, [tr("This game isn't in the catalog.")])
		return null
	if is_age_locked(game):  # a game above the player's age bracket is never downloaded
		_safe_call.call_deferred(on_done, [age_reason(game)])
		return null
	if _downloads.has(id):
		# A second caller (Options is updating this game, the player taps its tile) gets the
		# result too; its callback used to be dropped, which froze the hub's download bar.
		(_download_waiters[id] as Array).append(on_done)
		return _downloads[id]
	_download_waiters[id] = []

	var part_path := _pack_path(id) + ".part"
	var http := HTTPRequest.new()
	http.download_file = part_path
	http.timeout = Config.DOWNLOAD_TIMEOUT
	add_child(http)
	_downloads[id] = http
	http.request_completed.connect(_on_download_completed.bind(id, int(game.version), part_path, http, on_done))
	if http.request(game.url) != OK:
		_on_download_completed(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), id, int(game.version), part_path, http, on_done)
		return null
	return http

var _download_waiters: Dictionary = {}   # pack id -> the callbacks of later download() callers

func _notify_all(error: String, callbacks: Array) -> void:
	for cb in callbacks:
		_safe_call(cb, [error])

func cancel_download(id: String) -> void:
	var http: HTTPRequest = _downloads.get(id)
	if http == null:
		return
	_download_waiters.erase(id)
	http.cancel_request()
	_downloads.erase(id)
	http.queue_free()
	DirAccess.remove_absolute(_pack_path(id) + ".part")

func _on_download_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray,
		id: String, version: int, part_path: String, http: HTTPRequest, on_done: Callable) -> void:
	if _downloads.get(id) != http:
		return  # cancelled
	_downloads.erase(id)
	http.queue_free()
	var others: Array = _download_waiters.get(id, [])
	_download_waiters.erase(id)
	on_done = _notify_all.bind([on_done] + others)

	var error := ""
	if result == HTTPRequest.RESULT_TIMEOUT:
		error = tr("The download timed out. Check your connection and try again.")
	elif result == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
		error = tr("Couldn't save the download. Check your free space.")
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		error = tr("Download failed. Check your connection and try again.")
	elif not _looks_like_pack(part_path):
		error = tr("The download was damaged. Please try again.")

	if error != "":
		DirAccess.remove_absolute(part_path)
		_safe_call(on_done, [error])
		return

	# Only now replace the old copy, so a failed or interrupted download never
	# destroys a working one. Safe: needs_download() never lets a mounted pack
	# get here.
	var final_path := _pack_path(id)
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	if DirAccess.rename_absolute(part_path, final_path) != OK:
		DirAccess.remove_absolute(part_path)
		_safe_call(on_done, [tr("Couldn't save the download. Check your free space.")])
		return
	_set_local_version(id, version)
	_safe_call(on_done, [""])

## Makes the game's scene loadable. Returns "" on success or a message.
## A pack that fails to mount is deleted so the next tap re-downloads it
## instead of failing the same way forever.
func mount(id: String) -> String:
	var game := get_game(id)
	if game.is_empty():
		return tr("This game isn't in the catalog.")
	if _mounted.has(id):
		return ""
	if _overlays(id):
		# From now on this session plays this copy (bundled or overlay): a pack
		# downloaded later waits for the next start, as on the phone.
		_mounted[id] = true
		if _overlay_wanted(id) and _mount_overlay(id) != "":
			# A bad overlay never blocks play: drop it, play the bundled copy.
			push_warning("Catalog: overlay for %s failed; playing the bundled copy" % id)
			DirAccess.remove_absolute(_pack_path(id))
			_set_local_version(id, 0)
		return ""
	if _bundled.has(id):
		return ""
	if not is_downloaded(id):
		return tr("This game hasn't been downloaded yet.")
	# replace_files = false: a pack may only ADD its own files. Older packs
	# carry stray copies of shared scripts (auth.gd, project.binary...) that
	# must never shadow the versions this APK shipped with.
	if ProjectSettings.load_resource_pack(_pack_path(id), false) and ResourceLoader.exists(game.scene):
		_mounted[id] = true
		return ""
	DirAccess.remove_absolute(_pack_path(id))
	_set_local_version(id, 0)
	return tr("This game's files were damaged and have been removed. Tap it again to re-download.")

# ---------- PC overlay (see _pc_overlay) ----------

func _read_bundled_versions() -> void:
	var shipped = _read_json_file(BUNDLED_MANIFEST)
	var games = shipped.get("games") if typeof(shipped) == TYPE_DICTIONARY else null
	if typeof(games) != TYPE_DICTIONARY:
		return
	for id in games:
		if typeof(games[id]) == TYPE_DICTIONARY:
			_bundled_version[str(id)] = int(games[id].get("version", 1))

## At start, before anything loads a game's files (the hub reads help scripts
## for 🏅), so the bundled copy is never half-cached under the overlay.
func _mount_ready_overlays() -> void:
	for id in _bundled:
		if _overlay_wanted(id):
			_mounted[id] = true
			if _mount_overlay(id) != "":
				push_warning("Catalog: overlay for %s failed; playing the bundled copy" % id)
				DirAccess.remove_absolute(_pack_path(id))
				_set_local_version(id, 0)

## A downloaded pack newer than the bundled copy (an older one, e.g. after a
## PC self-update brought newer bundled games, is just ignored).
func _overlay_wanted(id: String) -> bool:
	return is_downloaded(id) and local_version(id) > int(_bundled_version.get(id, 0))

## Mounts a filtered copy of the downloaded pack with replace_files = true, so
## its files win over the bundled ones. The copy keeps only the game's own
## files (see _overlay_keeps): never project.binary, the global class cache
## or a stray shared script, which must stay the build's own.
## Returns "" or an error.
func _mount_overlay(id: String) -> String:
	var version := local_version(id)
	var dst := "%s/%s.v%d.pck" % [OVERLAY_DIR, id, version]
	if not FileAccess.file_exists(dst):
		DirAccess.make_dir_recursive_absolute(OVERLAY_DIR)
		for old in DirAccess.get_files_at(OVERLAY_DIR):
			if old.begins_with(id + ".v"):
				DirAccess.remove_absolute(OVERLAY_DIR.path_join(old))  # fails harmlessly if another window has it open
		var error := write_overlay(_pack_path(id), dst)
		if error != "":
			return error
	if not ProjectSettings.load_resource_pack(dst, true):
		DirAccess.remove_absolute(dst)
		return "mount failed"
	return ""

## Copies the pack at src to dst keeping only the directory entries
## _overlay_keeps accepts. The file data stays where it was (the directory is
## at the end of a Godot 4.4+ pack, format 3/4), so only the directory is
## rewritten. Returns "" or an error. Public for tools/test_pc_overlay.gd.
## `keep(path) -> bool` replaces the game rule (the core pack's own: CoreUpdate.keeps).
func write_overlay(src: String, dst: String, keep: Callable = Callable()) -> String:
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null:
		return "can't open"
	if f.get_length() < 40 or f.get_buffer(4).get_string_from_ascii() != PACK_MAGIC:
		return "not a pack"
	var fmt := f.get_32()
	f.get_32(); f.get_32(); f.get_32()  # engine version
	var flags := f.get_32()
	f.get_64()  # file base
	var dir_offset := f.get_64()
	if fmt < 3 or fmt > 4 or flags & 1 or dir_offset <= 0 or dir_offset >= f.get_length():
		return "unsupported pack (format %d, flags %d)" % [fmt, flags]
	f.seek(dir_offset)
	var count := f.get_32()
	var paths := PackedStringArray()
	var entries: Array[PackedByteArray] = []
	for i in count:
		var start := f.get_position()
		var plen := f.get_32()
		var raw := f.get_buffer(plen)
		var nul := raw.find(0)
		paths.append((raw.slice(0, nul) if nul >= 0 else raw).get_string_from_utf8())
		f.seek(f.get_position() + 8 + 8 + 16 + 4)  # offset, size, md5, flags
		if f.eof_reached():
			return "truncated directory"
		var end := f.get_position()
		f.seek(start)
		entries.append(f.get_buffer(end - start))
		f.seek(end)
	var skip_ctex := _shared_ctex_prefixes(paths)
	var out := FileAccess.open(dst + ".part", FileAccess.WRITE)
	if out == null:
		return "can't write"
	f.seek(0)
	var left := dir_offset
	while left > 0:
		var chunk := f.get_buffer(mini(left, 1 << 20))
		if chunk.is_empty():
			out.close()
			DirAccess.remove_absolute(dst + ".part")
			return "read failed"
		out.store_buffer(chunk)
		left -= chunk.size()
	var kept := 0
	for i in count:
		if (keep.call(paths[i]) if keep.is_valid() else _overlay_keeps(paths[i], skip_ctex)):
			kept += 1
	out.store_32(kept)
	for i in count:
		if (keep.call(paths[i]) if keep.is_valid() else _overlay_keeps(paths[i], skip_ctex)):
			out.store_buffer(entries[i])
	out.close()
	f.close()
	if DirAccess.rename_absolute(dst + ".part", dst) != OK:
		DirAccess.remove_absolute(dst + ".part")
		return "can't write"
	return ""

const OVERLAY_DIRS := ["games/", "scenes/games/", "scripts/games/", "media/games/", ".godot/exported/", ".godot/imported/"]

## Game-owned files only. Shared media (media/common) the build already has
## stays the build's own copy, along with its imported texture.
func _overlay_keeps(path: String, skip_ctex: PackedStringArray) -> bool:
	if path == ".godot/uid_cache.bin":
		return true
	if path.begins_with("media/common/"):
		return not FileAccess.file_exists("res://" + path)
	for d in OVERLAY_DIRS:
		if path.begins_with(d):
			if d == ".godot/imported/":
				for prefix in skip_ctex:
					if path.begins_with(prefix):
						return false
			return true
	return false

## ".godot/imported/<file>-<md5 of its res:// path>." for the shared media in
## this pack that the build already has (Godot names imported files that way).
func _shared_ctex_prefixes(paths: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for p in paths:
		if p.begins_with("media/common/") and p.ends_with(".import") and FileAccess.file_exists("res://" + p):
			var source := p.trim_suffix(".import")
			out.append(".godot/imported/%s-%s." % [source.get_file(), ("res://" + source).md5_text()])
	return out

# ---------- app update ----------

## on_newer(remote_version: String, apk_url: String) fires only if GitHub's
## latest release is newer than this build and has an APK attached.
## Otherwise on_none(reached: bool) fires, if given -- reached is false when
## GitHub couldn't be asked (offline). The Options screen's "Check for
## updates" uses it; the hub's silent launch check doesn't.
func check_app_update(on_newer: Callable, on_none: Callable = Callable()) -> void:
	app_update_checked = true
	if OS.has_feature("web") or OS.has_feature("play"):  # web: the page is the update; Play build: Google Play updates the app (policy forbids self-update)
		_safe_call.call_deferred(on_none, [true])
		return
	_get_json(Config.LATEST_RELEASE_API, func(parsed):
		if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("tag_name"):
			_safe_call(on_none, [false])
			return
		var remote_version: String = str(parsed.tag_name).trim_prefix("v")
		if is_newer_version(remote_version, Version.VERSION):
			# The Windows build updates from the release's voodoo-pc-v*.pck (PcUpdater),
			# every other build from the .apk. A release without the PC file reports
			# nothing on PC rather than sending it to an APK.
			var pc: bool = PcUpdater.is_supported()
			for asset in parsed.get("assets", []):
				if typeof(asset) != TYPE_DICTIONARY:
					continue
				var asset_name: String = str(asset.get("name", ""))
				if (pc and asset_name.begins_with("voodoo-pc-") and asset_name.ends_with(".pck")) \
						or (not pc and asset_name.ends_with(".apk")):
					_safe_call(on_newer, [remote_version, str(asset.get("browser_download_url", ""))])
					return
		_safe_call(on_none, [true])
	)

## Builds for the Play Store carry the "play" custom feature (its export
## preset): Play installs updates, so the GitHub release check is skipped.
static func is_play_build() -> bool:
	return OS.has_feature("play")

## Dotted versions compared numerically segment by segment ("0.10.0" > "0.9.1").
static func is_newer_version(remote: String, local: String) -> bool:
	var r := remote.split(".")
	var l := local.split(".")
	for i in range(max(r.size(), l.size())):
		var rv: int = r[i].to_int() if i < r.size() else 0
		var lv: int = l[i].to_int() if i < l.size() else 0
		if rv != lv:
			return rv > lv
	return false

# ---------- storage (Options → Storage, since v0.30) ----------

## Downloaded packs: [{id, bytes}], biggest first.
func downloaded_packs() -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(PACKS_DIR):
		if file.ends_with(".pck"):
			var id := file.trim_suffix(".pck")
			var f := FileAccess.open(_pack_path(id), FileAccess.READ)
			out.append({"id": id, "bytes": f.get_length() if f else 0})
	out.sort_custom(func(a, b): return a.bytes > b.bytes)
	return out

## A pack mounted this session is being read by Godot (lazily, by offset):
## it can only go after the next app start.
func can_remove(id: String) -> bool:
	return not _mounted.has(id) and is_downloaded(id)

## Deletes a downloaded pack (the game's saves and stats stay); the next tap
## downloads it again. Returns false if it's in use this session.
func remove_pack(id: String) -> bool:
	if not can_remove(id):
		return false
	DirAccess.remove_absolute(_pack_path(id))
	_set_local_version(id, 0)
	return true

# ---------- helpers ----------

func _pack_path(id: String) -> String:
	return "%s/%s.pck" % [PACKS_DIR, id]

func _set_local_version(id: String, version: int) -> void:
	var data := _pack_versions()
	if version <= 0:
		data.erase(id)
	else:
		data[id] = version
	SaveUtil.write(PACK_VERSIONS_PATH, data)

func _looks_like_pack(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 4:
		return false
	var magic := f.get_buffer(4).get_string_from_ascii()
	f.close()
	return magic == PACK_MAGIC

## Leftovers from a download the app was killed in the middle of.
func _remove_partial_downloads() -> void:
	for file in DirAccess.get_files_at(PACKS_DIR):
		if file.ends_with(".part"):
			DirAccess.remove_absolute(PACKS_DIR.path_join(file))

func _read_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## GET a JSON document; on_done(parsed) gets null on any failure. Timeout
## always set: a bare HTTPRequest waits forever on a dead connection.
func _get_json(url: String, on_done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = Config.HTTP_TIMEOUT
	add_child(http)
	http.request_completed.connect(func(result, code, _headers, body):
		http.queue_free()
		var parsed = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			parsed = JSON.parse_string(body.get_string_from_utf8())
		_safe_call(on_done, [parsed])
	)
	if http.request(url, ["User-Agent: Voodoo-App"]) != OK:
		http.queue_free()
		_safe_call.call_deferred(on_done, [null])

## Callers are often scenes that may have been freed (player left) by the
## time a network reply lands; calling into them then just logs errors.
static func _safe_call(cb: Callable, args: Array) -> void:
	if cb.is_valid():
		cb.callv(args)
