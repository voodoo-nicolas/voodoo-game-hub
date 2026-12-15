extends SceneTree

## STANDARDS §19d: the Landing's 💀 Skull Mode badge (tools/templates/home_kit.gd _SkullBadge) on a real game.
## One tap turns this game's Skull mode on (badge lit, look pushed to the game, no reload), another turns it
## off; Options > Safety > occult hides the badge and keeps the game Classic whatever it saved.
## Needs a window for the screenshots:
##   godot --path . --resolution 720x1280 --script res://tools/test_skull_badge.gd -- <out_dir> [scene]
## Saves user://landing_<id>.json and the Settings safety value first and puts them back.

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run()

func _find_kit(n: Node) -> Node:
	if n.has_method("_add_skull_badge") and n.has_method("skin_name"):
		return n
	for c in n.get_children():
		var k := _find_kit(c)
		if k != null:
			return k
	return null

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _tap(kit: Node) -> void:
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	kit._on_skull_badge(up)

func _shot(out_dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://skull_badge_shots"
	var scene: String = args[1] if args.size() > 1 else "res://scenes/games/sudoku/sudoku.tscn"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gid := scene.get_file().get_basename()
	var prefs_path := "user://landing_%s.json" % gid
	var had_prefs := FileAccess.file_exists(prefs_path)
	var saved_prefs := FileAccess.get_file_as_string(prefs_path) if had_prefs else ""
	await _frames(3)
	var st: Node = root.get_node_or_null("Settings")
	var saved_occult = st.safety.get("occult", false) if st != null else false
	if st != null:
		st.set_safety("occult", false)
	# start from Classic
	var f := FileAccess.open(prefs_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"skin": "classic"}))
	f.close()

	change_scene_to_file(scene)
	await _frames(60)
	var kit := _find_kit(root)
	ok(kit != null, "the game has the Landing kit")
	if kit != null:
		var badge: Control = kit._skull_badge
		ok(badge != null and badge.is_visible_in_tree(), "the badge is on the Landing")
		ok(badge != null and not badge.on, "Classic: the badge is not lit")
		await _shot(out_dir, "%s_badge_off" % gid)
		_tap(kit)
		await _frames(50)
		ok(kit._skin_on(), "one tap: Skull mode on for this game")
		ok(badge.on and badge.top_text == kit.tr("On"), "the badge is lit and says On")
		ok(_find_kit(root) == kit, "the same Landing: no reload")
		await _shot(out_dir, "%s_badge_on" % gid)
		_tap(kit)
		await _frames(50)
		ok(not kit._skin_on() and not badge.on, "a second tap: back to Classic, badge unlit")
	# Safety > occult: no badge, Classic whatever was saved
	f = FileAccess.open(prefs_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"skin": "voodoo"}))
	f.close()
	if st != null:
		st.set_safety("occult", true)
		change_scene_to_file(scene)
		await _frames(60)
		kit = _find_kit(root)
		ok(kit != null and kit._skull_badge == null, "occult safety: no badge")
		ok(kit != null and kit.skin_name() == "classic", "occult safety: Classic although this game saved Skull")
		st.set_safety("occult", saved_occult)
	# put the player's files back
	if had_prefs:
		f = FileAccess.open(prefs_path, FileAccess.WRITE)
		f.store_string(saved_prefs)
		f.close()
	elif FileAccess.file_exists(prefs_path):
		DirAccess.remove_absolute(prefs_path)
	print("test_skull_badge: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
