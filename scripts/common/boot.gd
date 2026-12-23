extends Node

## Autoload `Boot`: FIRST in project.godot's [autoload] list (`hub.py check` lints the order).
##
## Mounts the downloaded "core pack" over the app's own shared code (scripts/common, scripts/hub,
## scripts/account, scenes/hub) before any other autoload's script is loaded, so the hub and its
## shared systems update like a game does: no new APK (owner 2026-12-23, docs/claude/core-pack.md).
## Godot loads autoload scripts one by one, each just before it is made, so a pack mounted in this
## script's _init() already serves Lang, Auth, Catalog... and everything they preload.
##
## The download happens in the running app (scripts/common/core_update.gd, started by Catalog);
## this script only decides, at the next start, whether to use what was downloaded.
##
## RULES for this file:
##   - It is never part of a core pack (the app's own copy always runs), and neither is
##     version.gd. Everything it needs must be in the APK: it loads no other script.
##   - Guard: a core pack that fails to bring the hub up is dropped. Each start with a pack
##     mounted writes tries = 1; the hub calls confirm() once its first screen is built. A start
##     that finds tries still 1 runs the app's own code instead and counts a strike; after
##     MAX_STRIKES that core version is marked bad for good (a newer one is tried again).
##
## Off in the editor and in headless tests (set HUB_CORE=1 to try it there), on the web (the
## page is the update) and in the dev apps that start in a game instead of the hub.

const Version = preload("res://scripts/common/version.gd")

const DIR := "user://core"
const STATE_PATH := "user://core/state.json"
const HUB_SCENE := "res://scenes/hub/hub.tscn"
const MAX_STRIKES := 2

## The core this session runs: the app's own (Version.CORE) or the mounted pack's.
var core := Version.CORE
## The mounted pack's version; 0 = the app's own code.
var mounted := 0
## This start skipped a downloaded pack because the last start with it never reached the hub.
var fell_back := false

func _init() -> void:
	if not enabled():
		return
	var st := read_state()
	var v := int(st.get("version", 0))
	var file := str(st.get("file", ""))
	_sweep(file if v > Version.CORE else "")
	if v <= 0 or file == "":
		return
	if v <= Version.CORE:
		# An app update brought newer code than the pack: the pack is done.
		write_state({"bad": st.get("bad", [])})
		return
	if not fits_build(st) or is_bad(st, v):
		return
	var path := DIR.path_join(file)
	if not _file_ok(path, int(st.get("size", 0))):
		write_state({"bad": st.get("bad", [])})
		return
	if int(st.get("tries", 0)) >= 1:
		fell_back = true
		st["tries"] = 0
		st["strikes"] = int(st.get("strikes", 0)) + 1
		if int(st["strikes"]) >= MAX_STRIKES:
			_mark_bad(st, v, path)
		write_state(st)
		return
	st["tries"] = 1
	write_state(st)
	if ProjectSettings.load_resource_pack(path, true):
		mounted = v
		core = v
	else:
		_mark_bad(st, v, path)
		st["tries"] = 0
		write_state(st)

## The hub's first screen is up: this core works. Reads the file again, because the running app
## may have downloaded a newer pack (for the next start) since _init().
func confirm() -> void:
	if mounted <= 0:
		return
	var st := read_state()
	if int(st.get("version", 0)) == mounted and (int(st.get("tries", 0)) != 0 or int(st.get("strikes", 0)) != 0):
		st["tries"] = 0
		st["strikes"] = 0
		write_state(st)

static func enabled() -> bool:
	var env := OS.get_environment("HUB_CORE")
	if env == "0" or OS.has_feature("web"):
		return false
	if OS.has_feature("editor") and env != "1":
		return false
	return str(ProjectSettings.get_setting("application/run/main_scene", "")) == HUB_SCENE

## {version, file, size, min_build, max_build, tries, strikes, bad: [versions]}; {} = none.
static func read_state() -> Dictionary:
	if not FileAccess.file_exists(STATE_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(STATE_PATH))
	return parsed if parsed is Dictionary else {}

static func write_state(st: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := STATE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(st))
	f.close()
	if FileAccess.file_exists(STATE_PATH):
		DirAccess.remove_absolute(STATE_PATH)
	DirAccess.rename_absolute(tmp, STATE_PATH)

## `st` (a state or a manifest "core" entry) is meant for this app build.
static func fits_build(st: Dictionary) -> bool:
	var lo := int(st.get("min_build", 0))
	var hi := int(st.get("max_build", 0))
	return Version.BUILD_NUMBER >= lo and (hi <= 0 or Version.BUILD_NUMBER <= hi)

static func is_bad(st: Dictionary, v: int) -> bool:
	var bad = st.get("bad", [])
	if bad is Array:
		for x in bad:
			if int(x) == v:
				return true
	return false

func _mark_bad(st: Dictionary, v: int, path: String) -> void:
	var bad: Array = st.get("bad", []) if st.get("bad", []) is Array else []
	if not is_bad(st, v):
		bad.append(v)
	st["bad"] = bad
	st["file"] = ""
	DirAccess.remove_absolute(path)

func _file_ok(path: String, size: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	f.close()
	return size <= 0 or n == size

## Old packs and half downloads: everything in the folder but the state and `keep`.
func _sweep(keep: String) -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file in DirAccess.get_files_at(DIR):
		if file != keep and (file.ends_with(".pck") or file.ends_with(".part")):
			DirAccess.remove_absolute(DIR.path_join(file))
