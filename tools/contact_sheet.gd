extends SceneTree

## Renders every registered menu screen of one game (menu-redesign skill §6 step 5).
## Run by `python tools/hub.py contact-sheet <id> [--screens a,b]` (with a window: headless can't
## render), never by hand:
##   godot --path . --resolution 405x720 --script res://tools/contact_sheet.gd -- <scene> <shots_dir> <orient> [ids]
## One run shoots text size 1.0 into <shots_dir>/<orient>_1.0, then switches Settings to 1.4 and
## shoots again into <orient>_1.4 (one Godot start for both). Each folder gets NN_<screen>.png and
## metrics.json: kit.screen_metrics() plus layout measurements read by hub.py's MENU lints:
##   overflow (text wider than its box, or cut), small (tap targets under 48 dp), overlap (buttons
##   on top of each other), title_frac (biggest title text / screen height).
## [ids] (comma list) re-shoots only those screens; the other entries of metrics.json are kept.
## A game may define review_play() (start a typical game for the pause shot) and
## review_screen(id) (fill a screen with sample state before its shot).

const MIN_DP := 48.0

var shots_dir := ""
var orient := "portrait"
var only: Array = []
var kit: Node = null
var game: Node = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("contact_sheet: need <scene> <shots_dir> [orient] [ids]")
		quit(2)
		return
	shots_dir = args[1]
	if args.size() > 2:
		orient = args[2]
	if args.size() > 3 and args[3] != "":
		only = Array(args[3].split(",", false))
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

func _set_text_size(i: int) -> void:
	var st := root.get_node_or_null("Settings")
	if st != null and st.has_method("set_text_size"):
		st.set_text_size(i)

func _run() -> void:
	await _wait(1.5)
	game = current_scene
	# a world the Landing shows (Chess 3D) may still be making its shaders on a first start: the shots wait for it
	var from := Time.get_ticks_msec()
	while game and game.has_method("review_ready") and not game.review_ready() and Time.get_ticks_msec() - from < 90000:
		await process_frame
	# a game's intro film (intro_film.gd: a CanvasLayer on layer 99 over the Landing) would be all the shots show
	if game:
		for ch in game.get_children():
			if ch is CanvasLayer and ch.layer == 99:
				ch.queue_free()
	kit = _find_kit(game) if game else null
	if kit == null:
		push_error("contact_sheet: no menu-router kit (register_screen) in this game")
		quit(0)
		return
	for pass_i in 2:
		_set_text_size(0 if pass_i == 0 else 2)
		await _wait(0.6)
		var out := shots_dir.path_join("%s_%s" % [orient, "1.0" if pass_i == 0 else "1.4"])
		DirAccess.make_dir_recursive_absolute(out)
		await _shoot_all(out)
	quit(0)

func _shoot_all(out: String) -> void:
	var old: Dictionary = {}
	if FileAccess.file_exists(out.path_join("metrics.json")):
		for sm in JSON.parse_string(FileAccess.get_file_as_string(out.path_join("metrics.json"))):
			old[str(sm.id)] = sm
	var metrics: Array = []
	var i := 0
	for id in kit.screen_ids():
		var s: Dictionary = kit.screens[id]
		if str(s.type) == "pause":
			continue
		if not only.is_empty() and not only.has(id):
			if old.has(id):
				metrics.append(old[id])
			i += 1
			continue
		kit.show_home()
		await _wait(0.3)
		if game.has_method("review_screen"):
			game.review_screen(id)
		if id != "landing":
			kit.go_screen(id)
		await _wait(0.9)
		metrics.append(await _shot(out, i, id))
		i += 1
		kit._close_overlays()
	# pause over live play last
	if kit.screens.has("pause"):
		if only.is_empty() or only.has("pause"):
			kit.show_home()
			await _wait(0.3)
			if game.has_method("review_play"):
				game.review_play()
			else:
				kit._on_quick()
			await _wait(1.2)
			kit._close_overlays()
			kit.pause()
			await _wait(0.6)
			metrics.append(await _shot(out, i, "pause"))
			kit.resume_play()
			await _wait(0.2)
			kit.show_home()
		elif old.has("pause"):
			metrics.append(old["pause"])
	var f := FileAccess.open(out.path_join("metrics.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(metrics, " "))
	f.close()

func _shot(out: String, i: int, id: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var name := "%02d_%s" % [i, id]
	img.save_png(out.path_join(name + ".png"))
	var m: Dictionary = kit.screen_metrics(id)
	m["shot"] = name
	var scr: Control = kit.screen_root(id) if kit.has_method("screen_root") else null
	if scr != null:
		_measure(scr, m)
	return m

# ---------- layout measurements (hub.py MENU007-MENU010) ----------

## The part of a control actually on screen: its rect cut by every ancestor that clips (a ScrollContainer).
func _shown(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p is Control:
		if (p as Control).clip_contents:
			r = r.intersection((p as Control).get_global_rect())
		p = p.get_parent()
	return r

func _measure(scr: Control, m: Dictionary) -> void:
	var vis := root.get_visible_rect()
	# a phone whose short side is 360 dp (sideways games: the height; it used the width, which made every
	# button of a landscape game measure ~27 dp); text size 1.4 shrinks the canvas, so this follows it
	var dp := minf(vis.size.x, vis.size.y) / 360.0
	var title_zone := 0.25 if vis.size.y >= vis.size.x else 0.4   # sideways, a card's title row sits lower
	var ctrls: Array = []
	_collect(scr, ctrls)
	var overflow: Array = []
	var small: Array = []
	var buttons: Array = []
	var title_px := 0.0
	for c in ctrls:
		var r: Rect2 = c.get_global_rect()
		if not r.intersects(vis) or not _shown(c).has_area():
			continue   # (also hidden by a scrolling list that clips it, 2026-12-15 DEATH CREATE GAME)
		var t := str(c.get("text")) if (c is Label or c is Button) else ""
		if t.strip_edges() != "":
			var why := _overflows(c, t, r)
			if why != "":
				overflow.append("%s \"%s\"" % [why, t.left(30)])
			if c is Label and r.position.y < vis.size.y * title_zone:
				title_px = maxf(title_px, float(c.get_theme_font_size("font_size")))
		# A title picture (the game's logo art, a TextureRect named "TitleArt"): its letters stand about
		# 0.7 of its height, as tall as text of that font size (2026-12-14, Archery Master).
		if c is TextureRect and str(c.name) == "TitleArt" and r.position.y < vis.size.y * title_zone:
			title_px = maxf(title_px, r.size.y * 0.7)
		if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and not c.disabled:
			buttons.append(c)
			if minf(r.size.x, r.size.y) < MIN_DP * dp - 0.5:
				small.append("\"%s\" %dx%d dp" % [t.left(20) if t != "" else c.name, int(r.size.x / dp), int(r.size.y / dp)])
	var overlap: Array = []
	for a in buttons.size():
		for b in range(a + 1, buttons.size()):
			var ba: Control = buttons[a]
			var bb: Control = buttons[b]
			if ba.is_ancestor_of(bb) or bb.is_ancestor_of(ba):
				continue
			var x := _shown(ba).intersection(_shown(bb))   # the parts on screen: a scroll list clips its rows
			if x.size.x > 4.0 and x.size.y > 4.0:
				overlap.append("\"%s\" / \"%s\"" % [str(ba.get("text")).left(16), str(bb.get("text")).left(16)])
	m["overflow"] = overflow
	m["small"] = small
	m["overlap"] = overlap
	m["title_frac"] = snappedf(title_px / vis.size.y, 0.001)

func _collect(n: Node, out: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is Control:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

## "" if the text fits its box; else why (one line too wide, a word wider than a wrapping box).
func _overflows(c: Control, t: String, r: Rect2) -> String:
	var font: Font = c.get_theme_font("font")
	var fs := c.get_theme_font_size("font_size")
	if font == null or fs <= 0:
		return ""
	var room := r.size.x
	if c is Button:
		var sb: StyleBox = c.get_theme_stylebox("normal")
		if sb:
			room -= sb.content_margin_left + sb.content_margin_right
		if c.icon != null:
			return ""
	var wraps: bool = c.get("autowrap_mode") != null and int(c.autowrap_mode) != TextServer.AUTOWRAP_OFF
	for line in t.split("\n"):
		if wraps:
			for w in line.split(" ", false):
				if font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room + 2.0:
					return "word too wide"
		elif font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room + 2.0:
			return "cut" if bool(c.get("clip_text")) else "too wide"
	return ""
