extends SceneTree

## Drives one scene and saves screenshots -- for checking a game's screens
## and buttons without a phone. Needs a window (not --headless):
##
##   godot --path . --resolution 720x1280 --script res://tools/shot.gd -- \
##       res://scenes/games/<id>/<id>.tscn <out_dir> step step ...
##
## Steps:  shot:<name>   save <out_dir>/<name>.png
##         wait:<frames> let the game run
##         vscroll:<px>  scroll every visible ScrollContainer to that offset
##         press:<text>  press the topmost visible button whose text contains <text>
##         try:<text>    the same, but nothing happens when the button is not there (an intro film's Skip)
##         buttons       print every visible button's text
##         boxes[:<name>] print the STANDARDS 19f box count (and each box); the name labels it for `hub.py boxes`
##         back          the Android back / Esc request (during play: opens the pause menu, rule N4)
##         scale         print the content scale and canvas size
##         close_info    close GameInfo's first-play card if it's open
##         until:<method> let the game run until this method of the scene returns true, 90 s at most (a world that is being built)
##         call:<method> call a method of the scene without arguments (e.g. a result screen: call:_game_over)
##         tap:<x>,<y>   a mouse click at that fraction of the window (0..1)
##         kit:setup_solo / kit:setup_multi   open the Landing kit's "Choose how to play" screen for the
##                       solo / multiplayer ways to play. A game without one (no such modes, or no Landing
##                       button that opens it) prints SKIP, and the steps up to and including the next
##                       `back` are skipped too (so a skipped screen is not counted and `back` does not
##                       leave the Landing).
##         skip_film     end the game's intro film; no film = nothing happens
##         dialog:<var>  show the Control held in the scene's variable <var> (an end dialog, a pop-up)
##         inset:l,t,r,b nothing here -- use VOODOO_SAFE_INSET for that
## Anything a step can't find prints "STEP FAILED" so a caller can grep it.
## Tests share the PC build's user data -- back it up first (CLAUDE.md).

var out_dir := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <scene> <out_dir> steps...")
		quit(2)
		return
	out_dir = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run(args[0], args.slice(2))

func _run(scene: String, steps: Array) -> void:
	# Change scene once the autoloads are listening, like the app does
	# (Settings fits each new screen on scene_changed).
	for i in 3:
		await process_frame
	change_scene_to_file(scene)
	for i in 20:
		await process_frame
	# A slow start opens the hub after this: go back to the asked scene (2026-12-24, busy PC).
	# It must stay open for 2 real seconds (frames are too short a wait here).
	var steady := Time.get_ticks_msec()
	var give_up := steady + 30000
	while Time.get_ticks_msec() < give_up and Time.get_ticks_msec() - steady < 2000:
		if current_scene != null and current_scene.scene_file_path != scene:
			change_scene_to_file(scene)
			steady = Time.get_ticks_msec()
		await process_frame
	var skipping := false
	for s in steps:
		var step := str(s)
		var arg := step.substr(step.find(":") + 1) if ":" in step else ""
		if skipping:
			skipping = step != "back"
			continue
		if step.begins_with("shot:"):
			await process_frame
			await process_frame
			var img := root.get_texture().get_image()
			img.save_png(out_dir.path_join(arg + ".png"))
			print("SHOT ", arg)
		elif step.begins_with("wait:"):
			for i in int(arg):
				await process_frame
		elif step.begins_with("vscroll:"):
			for sc in _all_scrolls(root):
				sc.scroll_vertical = int(arg)
			await process_frame
		elif step.begins_with("try:"):
			var maybe := _find_button(arg)
			if maybe != null:
				maybe.pressed.emit()
		elif step.begins_with("press:"):
			var b := _find_button(arg)
			if b == null:
				print("STEP FAILED: no button ", arg)
			else:
				print("PRESS ", b.text.replace("\n", " / "))
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				b.pressed.emit()
			for i in 12:
				await process_frame
		elif step == "scale":
			print("SCALE ", root.content_scale_factor, " visible ", root.get_visible_rect().size, " window ", DisplayServer.window_get_size())
		elif step == "buttons":
			for b in _buttons(root):
				print("  BUTTON [", b.text.replace("\n", " / "), "] ", b.get_global_rect())
		elif step == "boxes" or step.begins_with("boxes:"):
			# STANDARDS §19f: every framed or filled rectangle round a control that is on screen now.
			# `boxes:<screen>` names the count for `hub.py boxes` (BOXES <screen> <n>).
			var bx := _boxes()
			print("BOXES ", (arg + " ") if step.begins_with("boxes:") else "", bx.size())
			for c in bx:
				var t := str(c.get("text")).replace("\n", " / ") if "text" in c else ""
				print("  BOX ", c.get_class(), " [", t if t != "" else str(c.name), "] ", c.get_global_rect())
		elif step == "back":
			root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			for i in 12:
				await process_frame
		elif step == "skip_film":
			for v in root.find_children("*", "VideoStreamPlayer", true, false):
				(v as VideoStreamPlayer).finished.emit()   # the game's own way out (intro_film.gd)
			for i in 4:
				await process_frame
		elif step == "close_info":
			var gi := _find_info(root)
			if gi and gi.overlay and gi.overlay.visible:
				gi.close()
			for i in 4:
				await process_frame
		elif step.begins_with("until:"):
			var t0 := Time.get_ticks_msec()
			while not (current_scene.has_method(step.substr(6)) and bool(current_scene.call(step.substr(6)))) and Time.get_ticks_msec() - t0 < 90000:
				await process_frame
			if Time.get_ticks_msec() - t0 >= 90000:
				print("STEP FAILED: ", step, " did not come true in 90 s")
		elif step.begins_with("call:"):
			# "call:_end_match,0" passes values too (2026-12-24), so a result screen is reached with its real text.
			var bits := arg.split(",")
			if current_scene != null and current_scene.has_method(bits[0]):
				var vals: Array = []
				for i in range(1, bits.size()):
					vals.append(str_to_var(bits[i]))
				current_scene.callv(bits[0], vals)
			else:
				print("STEP FAILED: no method ", arg)
		elif step.begins_with("song:"):
			# The song title pop-up at "top" or "bottom", as a player who switched it on sees it.
			var sk := _find_kit(root)
			if sk == null or not sk.has_method("_show_song_name"):
				print("STEP FAILED: no song title")
			else:
				sk._on_song_names(1 if arg == "top" else 2)
				sk._show_song_name("Midnight over the Old Harbour")
		elif step == "options" or step.begins_with("options:"):
			# ⚙ Options of the kit, closed ("options") or with one section open ("options:audio"): display, text,
			# audio, controls, social, game. A game without that section: "SKIP".
			var ok := _find_kit(root)
			if ok == null or not ok.has_method("_opt_toggle"):
				print("STEP FAILED: no kit Options")
			else:
				if not is_instance_valid(ok._opt_overlay) or not ok._opt_overlay.is_visible_in_tree():
					ok._show_options()
				if arg != "" and ok._opt_open != arg:
					if not ok._opt_secs.any(func(o): return o.key == arg):
						print("SKIP options:", arg)
					ok._opt_toggle(arg)
				for i in 20:
					await process_frame
		elif step == "kit:setup_solo" or step == "kit:setup_multi":
			var multi := step.ends_with("multi")
			var kit := _find_kit(root)
			var modes: Variant = kit.get("_multi" if multi else "_solo") if kit != null else null
			if kit == null or not kit.has_method("_open_setup") or not (modes is Array) or (modes as Array).is_empty():
				print("SKIP ", step, ": no such ways to play")
				skipping = true
			elif not _opens_setup(kit, multi):
				print("SKIP ", step, ": no Landing button opens that screen")
				skipping = true
			else:
				kit.call("_open_setup", multi)
				print("KIT ", step)
				for i in 12:
					await process_frame
		elif step.begins_with("dialog:"):
			var dlg: Variant = current_scene.get(arg) if current_scene != null else null
			if dlg is Control and is_instance_valid(dlg):
				(dlg as Control).visible = true
				for i in 12:
					await process_frame
			else:
				print("STEP FAILED: no Control in ", arg)
		elif step.begins_with("tap:"):
			# Fractions of the window (0..1), so steps work at any --resolution.
			var p := arg.split(",")
			var pos := Vector2(float(p[0]), float(p[1])) * Vector2(DisplayServer.window_get_size())
			for pressed in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = pressed
				ev.position = pos
				ev.global_position = pos
				root.push_input(ev)
				await process_frame
			for i in 10:
				await process_frame
		else:
			print("STEP FAILED: unknown step ", step)
	print("DONE")
	paused = false
	quit(0)

## §19f box count: buttons, panels and text fields drawn with a filled or framed style box, that are on
## screen and not under a full-screen layer above them (a see-through dim, a ColorRect under 90%, is not
## such a layer: what shows through it is counted with the pop-up, §19f.1). An underline (bottom border only) is not a box;
## a panel that fills most of the screen is a backdrop. Things a game draws itself (dice, boards) are
## not seen here: count those on the picture.
func _boxes() -> Array:
	var all: Array = []
	_controls(root, all)
	var vp := root.get_visible_rect()
	var out: Array = []
	var pieces := 0
	for i in all.size():
		var c: Control = all[i]
		var r := c.get_global_rect()
		if r.size.x < 8 or r.size.y < 8 or not vp.intersects(r):
			continue
		if c.has_meta("piece"):   # 2026-12-24: a game piece that is a Button (Solitaire's cards, Memory's tiles): content, §19f
			continue
		if r.size.x >= vp.size.x * 0.8 and r.size.y >= vp.size.y * 0.6:
			continue
		var sb: StyleBox = null
		if c is BaseButton:
			if c is Button and not (c.flat and not c.button_pressed):   # a flat button draws no frame
				if c.get_parent() != null and c.get_parent().has_meta("game_pieces"):
					pieces += 1   # board squares: content, not boxes (owner 2026-12-21); shown as PIECES
					continue
				sb = c.get_theme_stylebox("disabled" if c.disabled else "normal")
		elif c is PanelContainer or c is Panel:
			sb = c.get_theme_stylebox("panel")
		elif c is LineEdit:
			sb = c.get_theme_stylebox("normal")
		if not _is_box(sb) or _alpha(c) < 0.15:
			continue
		if (c is PanelContainer or c is Panel) and (c.has_meta("game_pieces") or c.get_parent().has_meta("game_pieces")):
			pieces += 1   # the board itself and its tiles
			continue
		var covered := false
		# var mid := r.get_center()
		# 2026-12-23: the middle of the part on screen. A button under the Landing that pokes a few pixels in at
		# the bottom edge (Minesweeper's keys, sideways) has its own middle off screen and was never seen as covered.
		var mid := r.intersection(vp).get_center()
		for j in range(i + 1, all.size()):
			var o: Control = all[j]
			if o.mouse_filter != Control.MOUSE_FILTER_STOP or c.is_ancestor_of(o) or o.is_ancestor_of(c):
				continue
			var orr := o.get_global_rect()
			# §19f.1: a pop-up and the screen under it count together. A see-through dim hides nothing
			# (2026-12-23); the kit's pause card at 94% does.
			if o is ColorRect and (o as ColorRect).color.a * _alpha(o) < 0.9:
				continue
			if orr.size.x >= vp.size.x * 0.8 and orr.size.y >= vp.size.y * 0.6 and orr.has_point(mid) and not _shares_screen(o, c):
				covered = true
				break
		if not covered:
			out.append(c)
	if pieces > 0:
		print("  PIECES ", pieces, " (board squares, not counted)")
	return out

## True when `c` sits inside the same full-screen layer as `o`'s parent chain (so `o` is its backdrop sibling).
func _shares_screen(o: Control, c: Control) -> bool:
	var p := o.get_parent()
	return p != null and p != root and p.is_ancestor_of(c) and o.get_index() < _child_under(p, c).get_index()

func _child_under(p: Node, c: Node) -> Node:
	var n := c
	while n.get_parent() != p:
		n = n.get_parent()
	return n

func _alpha(c: Control) -> float:
	var a := 1.0
	var n: Node = c
	while n != null and n is CanvasItem:
		a *= (n as CanvasItem).modulate.a * (n as CanvasItem).self_modulate.a if n == c else (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a

func _is_box(sb: StyleBox) -> bool:
	if sb == null or sb is StyleBoxEmpty:
		return false
	if sb is StyleBoxFlat:
		var f := sb as StyleBoxFlat
		if f.draw_center and f.bg_color.a > 0.08:
			return true
		var sides := int(f.border_width_left > 0) + int(f.border_width_right > 0) + int(f.border_width_top > 0)
		return sides > 0 and f.border_color.a > 0.08
	return true

func _controls(n: Node, out: Array) -> void:
	if n is Control:
		if not (n as Control).is_visible_in_tree():
			return
		out.append(n)
	for ch in n.get_children():
		_controls(ch, out)

func _buttons(n: Node) -> Array:
	var out: Array = []
	if n is Button and n.is_visible_in_tree() and not n.disabled:
		out.append(n)
	for c in n.get_children():
		out.append_array(_buttons(c))
	return out

## Topmost = last in tree order.
func _all_scrolls(n: Node) -> Array:
	var out: Array = []
	if n is ScrollContainer and (n as ScrollContainer).is_visible_in_tree():
		out.append(n)
	for c in n.get_children():
		out += _all_scrolls(c)
	return out

func _find_button(text: String) -> Button:
	var found: Button = null
	for b in _buttons(root):   # the whole label first: "Play" is ⚔ PLAY, not ❓ How to Play
		var label: String = b.text.to_lower()
		while label != "" and label[0] == label[0].to_upper() and not label[0].is_valid_int():
			label = label.substr(1)
		if label == text.to_lower() or (label != "" and label == TranslationServer.translate(text).to_lower()):
			found = b
	if found != null:
		return found
	for b in _buttons(root):
		if text in b.text or text == b.name:
			found = b
	if found != null:
		return found
	# 2026-12-24: menus in capitals (S1, S7), and the same steps with the app in Spanish.
	var words := [text.to_lower()]
	for t in TranslationServer.find_translations("es", false) if TranslationServer.get_locale().begins_with("es") else []:
		for key in t.get_message_list():
			if text in key:
				var es := str(t.get_message(key)).to_lower()
				while es != "" and es[0] == es[0].to_upper() and not es[0].is_valid_int():   # the Landing draws the icon apart
					es = es.substr(1)
				words.append(es)
	for b in _buttons(root):
		for w in words:
			# the shortest match: "Play" is PLAY, not MULTIPLAYER
			if w != "" and w in b.text.to_lower() and (found == null or b.text.length() < found.text.length()):
				found = b
	return found

## The game's Landing kit (its copy of home_kit.gd).
func _find_kit(n: Node) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with("home_kit.gd"):
		return n
	for c in n.get_children():
		var r := _find_kit(c)
		if r:
			return r
	return null

## Is there a button on screen that opens the kit's setup screen for that group (kit._on_group)?
func _opens_setup(kit: Node, multi: bool) -> bool:
	for b in _buttons(root):
		for con in b.pressed.get_connections():
			var cb: Callable = con["callable"]
			if cb.get_object() == kit and str(cb.get_method()) == "_on_group" and cb.get_bound_arguments() == [multi]:
				return true
	return false

func _find_info(n: Node) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with("game_info.gd"):
		return n
	for c in n.get_children():
		var r := _find_info(c)
		if r:
			return r
	return null
