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

	_pin(st)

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

## Safety lock (STANDARDS §2, owner 2026-12-14).
func _pin(st: Node) -> void:
	st.clear_safety_pin()
	st.set_safety("occult", true)
	st.set_safety("max_age", 12)
	ok(not st.safety_needs_pin("occult", false), "no lock: nothing asks for a PIN")
	st.set_safety_pin("4071")
	ok(st.has_safety_lock(), "PIN set: locked")
	var saved := FileAccess.get_file_as_string(st.PATH)
	ok(saved.find("4071") < 0, "the digits are never saved")
	ok(st.safety_needs_pin("occult", false), "switching occult off asks")
	ok(not st.safety_needs_pin("gambling", true), "switching gambling on never asks")
	ok(st.safety_needs_pin("max_age", 16) and st.safety_needs_pin("max_age", 0), "a higher or no age limit asks")
	ok(not st.safety_needs_pin("max_age", 7), "a lower age limit never asks")
	st._load()
	ok(st.has_safety_lock() and st.check_safety_pin("4071"), "the lock survives a reload; right PIN passes")
	for i in 4:
		ok(not st.check_safety_pin("0000"), "wrong PIN %d refused" % (i + 1))
	ok(st.pin_wait_left() == 0, "4 wrong: no wait yet")
	st.check_safety_pin("0000")
	ok(st.pin_wait_left() > 50, "5th wrong PIN: about a minute's wait")
	ok(not st.check_safety_pin("4071"), "during the wait even the right PIN is refused")
	st.safety_pin["wait_until"] = 0
	ok(st.check_safety_pin("4071"), "after the wait the right PIN passes")
	st.clear_safety_pin()
	ok(not st.has_safety_lock() and st.safety_on("occult") and st.safety_max_age() == 12, "clearing the PIN keeps Safety as it was")
	const Pad = preload("res://scripts/hub/safety_pin.gd")
	ok(Pad.number_words(47, false) == "forty-seven" and Pad.number_words(47, true) == "cuarenta y siete", "number words EN/ES")
	ok(Pad.number_words(23, true) == "veintitrés" and Pad.number_words(31, false) == "thirty-one", "number words 20s/30s")
