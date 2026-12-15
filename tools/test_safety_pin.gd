extends SceneTree

## Options ▸ Safety lock on the real Options screen (STANDARDS §2, owner 2026-12-14): set a PIN, try to
## switch occult off (pad shows), wrong PIN, right PIN, Forgot PIN (grown-up check), age slider.
## Needs a window for the screenshots:
##   godot --path . --resolution 720x1280 --script res://tools/test_safety_pin.gd -- <out_dir>
## Puts the player's own user://settings.json back at the end.

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(out_dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))

func _pad() -> Node:
	for n in get_nodes_in_group("modal_overlay"):
		if n.has_method("number_words"):
			return n
	return null

func _type(pad: Node, digits: String) -> void:
	for c in digits:
		pad._on_key(c)
	await _frames(3)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://safety_pin_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var st: Node = root.get_node_or_null("Settings")
	var path: String = st.PATH
	var had := FileAccess.file_exists(path)
	var backup := FileAccess.get_file_as_string(path) if had else ""

	st.clear_safety_pin()
	st.set_safety("occult", true)
	st.set_safety("max_age", 7)
	change_scene_to_file("res://scenes/hub/options.tscn")
	await _frames(30)
	var opts := current_scene
	ok(opts != null and opts.has_method("_ask_pin"), "Options screen open")

	# turn the lock on: set mode, typed twice
	opts._on_safety_lock(true)
	await _frames(5)
	var pad := _pad()
	ok(pad != null and pad.mode == "set", "lock switch opens the pad in set mode")
	await _shot(out_dir, "pin_set")
	await _type(pad, "2580")
	ok(is_instance_valid(pad) and pad._step == "confirm", "asks for the PIN again")
	await _type(pad, "2580")
	await _frames(10)
	ok(st.has_safety_lock(), "PIN saved after typing it twice")
	opts = current_scene

	# occult off -> pad (check); wrong PIN keeps it on
	opts._on_safety(false, "occult")
	await _frames(5)
	pad = _pad()
	ok(pad != null and pad.mode == "check", "switching occult off asks for the PIN")
	await _type(pad, "1111")
	ok(is_instance_valid(pad) and st.safety_on("occult"), "wrong PIN: occult stays on, pad stays")
	await _shot(out_dir, "pin_wrong")
	await _type(pad, "2580")
	await _frames(10)
	ok(not st.safety_on("occult"), "right PIN: occult off")
	opts = current_scene

	# tightening never asks
	opts._on_safety(true, "occult")
	await _frames(10)
	ok(_pad() == null and st.safety_on("occult"), "switching occult back on: no PIN")
	opts = current_scene

	# age slider up asks; cancel keeps it
	opts._on_age_limit(float(opts.AGE_STEPS.find(16)))
	await _frames(5)
	pad = _pad()
	ok(pad != null and st.safety_max_age() == 7, "raising the age limit asks, limit unchanged so far")
	pad._finish(false)
	await _frames(10)
	ok(st.safety_max_age() == 7 and st.has_safety_lock(), "cancel: limit and lock unchanged")
	opts = current_scene

	# forgot PIN: grown-up check clears the lock, Safety stays
	opts._on_safety(false, "gambling") if st.safety_on("gambling") else opts._on_safety(false, "occult")
	await _frames(5)
	pad = _pad()
	pad._on_forgot()
	await _frames(3)
	await _shot(out_dir, "pin_forgot")
	ok(pad._msg.text.find(pad.number_words(pad._answer, pad._is_es())) >= 0, "grown-up check shows the number in words")
	await _type(pad, str(pad._answer))
	await _frames(10)
	ok(not st.has_safety_lock() and st.safety_on("occult"), "right answer: lock cleared, occult still on")

	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	else:
		DirAccess.remove_absolute(path)
	print("test_safety_pin: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
