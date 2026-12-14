extends SceneTree

## Settings autoload (scripts/common/settings.gd), audit 2026-12-14:
##   godot --headless --path . --script res://tools/test_settings.gd
## Saves and reloads user://settings.json, breaks it on purpose, then puts the player's own file back.

const SaveUtil = preload("res://scripts/common/save_util.gd")
var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var st: Node = root.get_node_or_null("Settings")
	ok(st != null, "Settings autoload is there")
	if st == null:
		quit(1)
		return
	var path: String = st.PATH
	var had := FileAccess.file_exists(path)
	var backup := FileAccess.get_file_as_string(path) if had else ""

	st.set_safety("occult", true)
	st.set_safety("max_age", 12)
	st.set_text_size(2)
	st.set_volume(37)
	st._load()
	ok(st.safety_on("occult") and st.safety_max_age() == 12, "Safety survives save + load")
	ok(st.text_size == 2 and st.volume == 37, "text size and volume survive save + load")
	ok(not FileAccess.file_exists(path + ".tmp"), "no .tmp left after a save")

	# a crash mid-rename on Windows leaves only the .tmp: settings must not reset
	DirAccess.rename_absolute(path, path + ".tmp")
	st.safety = {"max_age": 0}
	st._load()
	ok(st.safety_on("occult") and st.safety_max_age() == 12, "only the .tmp left: Safety still on")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"safety\": {\"occ")   # half-written file
	f.close()
	st.safety = {"max_age": 0}
	st._load()
	ok(st.safety_on("occult"), "a half-written file: read falls back to the .tmp")
	DirAccess.remove_absolute(path + ".tmp")

	# put the player's own settings back
	if had:
		f = FileAccess.open(path, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	else:
		DirAccess.remove_absolute(path)
	st._load()
	st._apply()
	print("test_settings: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
