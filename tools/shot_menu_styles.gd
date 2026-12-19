extends SceneTree

## Contact shots of every MenuStyles Landing layout (tools/templates/menu_styles.gd), for the
## style review (menu-redesign skill §6, STANDARDS §19f box budget). Run through
## `python tools/menu_styles_sheet.py` (it picks the window size, a throwaway user:// folder and
## tiles the sheet), not by hand:
##   godot --path . --resolution 405x720 --script res://tools/shot_menu_styles.gd -- <scene> <out_dir> [styles]
## Loads one game that uses the kit, then for text size 1.0 and 1.4, every style and three row
## counts ("full" = Resume + Quick Play + the ways to play, "two" = two rows, "one" = one row)
## rebuilds the Landing from the TEMPLATE (no sync needed) and saves
## <out_dir>/<scale>/<style>_<rows>.png plus boxes.json: per shot, how many framed or filled
## controls the style drew (row styleboxes + icon frames that draw a shape + the style's panel).

var out_dir := ""
var only: Array = []
var counts: Dictionary = {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("shot_menu_styles: need <scene> <out_dir> [styles]")
		quit(2)
		return
	out_dir = args[1]
	if args.size() > 2 and args[2] != "":
		only = Array(args[2].split(",", false))
	change_scene_to_file(args[0])
	_run.call_deferred()

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _find_kit(n: Node) -> Node:
	if n.name == "HomeKit" and n.has_method("go_screen"):
		return n
	for c in n.get_children():
		var k := _find_kit(c)
		if k:
			return k
	return null

func _run() -> void:
	await _wait(1.5)
	var game := current_scene
	for ch in game.get_children():
		if ch is CanvasLayer and ch.layer == 99:
			ch.queue_free()
	var kit := _find_kit(game)
	if kit == null or kit.home == null:
		push_error("shot_menu_styles: no kit Landing in this scene")
		quit(1)
		return
	var tmpl: GDScript = load("res://tools/templates/menu_styles.gd")
	var styles: Array = only if not only.is_empty() else Array(tmpl.STYLES)
	for pass_i in 2:
		var st := root.get_node_or_null("Settings")
		if st != null and st.has_method("set_text_size"):
			st.set_text_size(0 if pass_i == 0 else 2)
		await _wait(0.5)
		var scale := "1.0" if pass_i == 0 else "1.4"
		var dir := out_dir.path_join(scale)
		DirAccess.make_dir_recursive_absolute(dir)
		for style in styles:
			for rows in ["full", "two", "one"]:
				await _shoot(kit, tmpl, str(style), rows, dir, scale)
	var f := FileAccess.open(out_dir.path_join("boxes.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(counts, " "))
	f.close()
	quit(0)

func _shoot(kit: Node, tmpl: GDScript, style: String, rows: String, dir: String, scale: String) -> void:
	var home: Control = kit.home
	var at := home.get_child_count()
	if kit._style != null:
		at = kit._style.get_index()
		kit._style.free()
		kit._style = null
	kit.cfg["landing"] = style
	kit.cfg["landing_style"] = tmpl
	var node: Control = tmpl.build(kit, home)
	home.move_child(node, at)
	kit._style = node
	await process_frame
	node.refresh()
	var mains: Array = node.entries.filter(func(e): return e.kind in ["resume", "quick", "main"])
	for i in mains.size():
		var keep := true
		match rows:
			"full":
				keep = true
			"two":
				keep = i >= 1 and i <= 2      # Quick Play + one way to play
			"one":
				keep = i == 2                 # one way to play
		mains[i]["shown"] = keep
	node.sel = node._first_row()
	node._layout()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(dir.path_join("%s_%s.png" % [style, rows]))
	counts["%s %s %s" % [scale, style, rows]] = _count_boxes(node)

## Framed or filled controls on the Landing (STANDARDS §19f): a row whose normal stylebox draws
## something, an icon whose Frame draws a shape, plus the style's panel around the rows.
func _count_boxes(node: Control) -> int:
	var n := 0
	for e in node.entries:
		if not e.shown:
			continue
		var b: Button = e.btn
		if e.get("icon", false):
			var fr = e.get("frame", null)
			if fr != null and fr.kind in ["hex", "diamond", "chip", "round", "tile", "sticker"]:
				n += 1
			continue
		# the style's own override (the kit's theme may stand in a see-through box for every button)
		var sb: Variant = b.get("theme_override_styles/normal")
		# the kit may swap in a see-through StyleBoxFlat (tap floor): only one that draws counts
		if sb is StyleBoxFlat and ((sb as StyleBoxFlat).bg_color.a > 0.05 or
				((sb as StyleBoxFlat).border_width_left > 0 and (sb as StyleBoxFlat).border_color.a > 0.05)):
			n += 1
		elif e.has("row_frame") and e.row_frame.kind == "diamond_row" and e.row_frame.lit:
			n += 1   # S18: the glyph held in a diamond	if node.back.deco in ["holo", "tavern", "brass", "stagger"] and node.back.deco_rect.has_area():
		n += 1
	return n
