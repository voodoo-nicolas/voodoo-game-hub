extends Node

## The download half of the core pack (docs/claude/core-pack.md): a child of the Catalog
## autoload. When a fresh live manifest names a core pack newer than the code this app runs, it
## is downloaded in the background, checked (size + SHA-256), stripped to the files a core pack
## may carry, and noted in user://core/state.json. scripts/common/boot.gd mounts it at the NEXT
## app start; nothing changes in the running session.
##
## Manifest (top level): "core": {entry} or [{entry}, ...], an entry being
##   {"version": 3, "url": "https://.../core-v3.pck", "sha256": "<hex>", "size": 1234567,
##    "min_build": 77, "max_build": 0, "testers": false}
## version   rises with every core pack and every app release (Version.CORE).
## min_build / max_build   the app builds this pack was made for (0 = no upper limit): a pack
##           can't change what only an APK carries (project settings, native plugins).
## testers   true = only accounts in the Supabase `testers` table take it (Catalog.dev_access).
## Several entries serve several app generations; the app takes the highest version that fits.

const Config = preload("res://scripts/common/config.gd")
const Version = preload("res://scripts/common/version.gd")

## A core pack may only carry shared code. Never the loader or the version (boot.gd), and never
## what Godot adds to every pack by itself (project.binary, the class and uid caches).
const KEEP_DIRS := ["scripts/common/", "scripts/hub/", "scripts/account/", "scenes/hub/", ".godot/exported/"]
const NEVER := ["scripts/common/boot.", "scripts/common/version."]

## A newer core is on the device and starts with the next launch.
signal ready_for_next_start(version: int)

var _http: HTTPRequest = null
var _entry: Dictionary = {}

static func keeps(path: String) -> bool:
	for n in NEVER:
		if path.begins_with(n):
			return false
	for d in KEEP_DIRS:
		if path.begins_with(d):
			return true
	return false

static func _entries(raw: Variant) -> Array:
	if raw is Dictionary:
		return [raw]
	return raw if raw is Array else []

## The entry this app should run next, or {}: the highest version above `have` that fits this
## build, is allowed for this player and was not marked bad on this device.
static func pick(raw: Variant, have: int, build: int, tester: bool, bad: Array = []) -> Dictionary:
	var best := {}
	for e in _entries(raw):
		if not (e is Dictionary):
			continue
		var v := int(e.get("version", 0))
		var url := str(e.get("url", ""))
		var sha := str(e.get("sha256", ""))
		if v <= have or not url.begins_with("https://") or sha.length() != 64 or int(e.get("size", 0)) <= 0:
			continue
		var lo := int(e.get("min_build", 0))
		var hi := int(e.get("max_build", 0))
		if build < lo or (hi > 0 and build > hi):
			continue
		if bool(e.get("testers", false)) and not tester:
			continue
		if bad.any(func(x): return int(x) == v):
			continue
		if best.is_empty() or v > int(best.version):
			best = e
	return best

func _boot() -> Node:
	return get_node_or_null("/root/Boot")

## "" = core packs are off here (editor, web, an app from before core packs).
func status_text() -> String:
	var boot := _boot()
	if boot == null:
		return ""
	var st: Dictionary = boot.read_state()
	var waiting := int(st.get("version", 0))
	if waiting > int(boot.core) and str(st.get("file", "")) != "":
		return tr("Hub code %d · %d starts with the next launch") % [int(boot.core), waiting]
	return tr("Hub code %d") % int(boot.core)

## Called by Catalog with the live manifest's "core" value.
func check(raw: Variant, tester: bool) -> void:
	var boot := _boot()
	if boot == null or not boot.enabled() or _http != null:
		return
	var st: Dictionary = boot.read_state()
	var have: int = max(int(boot.core), int(st.get("version", 0)) if str(st.get("file", "")) != "" else 0)
	var bad: Array = st.get("bad", []) if st.get("bad", []) is Array else []
	var e := pick(raw, have, Version.BUILD_NUMBER, tester, bad)
	if e.is_empty():
		return
	_entry = e
	DirAccess.make_dir_recursive_absolute(boot.DIR)
	_http = HTTPRequest.new()
	_http.download_file = _part()
	_http.timeout = Config.DOWNLOAD_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_done)
	if _http.request(str(e.url)) != OK:
		_finish()

func _part() -> String:
	return "user://core/core.v%d.part" % int(_entry.get("version", 0))

func _finish() -> void:
	if _http != null:
		_http.queue_free()
	_http = null
	DirAccess.remove_absolute(_part())
	_entry = {}

func _on_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var e := _entry
	var part := _part()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not _verified(part, e):
		_finish()
		return
	var v := int(e.version)
	var file := "core.v%d.pck" % v
	var final := "user://core/" + file
	DirAccess.remove_absolute(final)
	# The same directory rewrite as the PC build's game overlays, with the core's own rule.
	var catalog := get_parent()
	if catalog == null or not catalog.has_method("write_overlay") or catalog.write_overlay(part, final, keeps) != "":
		DirAccess.remove_absolute(final)
		_finish()
		return
	var f := FileAccess.open(final, FileAccess.READ)
	var size := 0 if f == null else f.get_length()
	if f != null:
		f.close()
	var boot := _boot()
	if boot == null or size <= 0:
		_finish()
		return
	var old: Dictionary = boot.read_state()
	boot.write_state({"version": v, "file": file, "size": size, "min_build": int(e.get("min_build", 0)),
		"max_build": int(e.get("max_build", 0)), "tries": 0, "strikes": 0, "bad": old.get("bad", [])})
	_finish()
	ready_for_next_start.emit(v)

func _verified(path: String, e: Dictionary) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	f.close()
	return n == int(e.get("size", 0)) and FileAccess.get_sha256(path).to_lower() == str(e.get("sha256", "")).to_lower()
