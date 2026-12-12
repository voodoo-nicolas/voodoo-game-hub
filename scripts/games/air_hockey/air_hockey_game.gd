extends Control

## Air Hockey: drag your mallet in your half and knock the puck into the
## other goal. Vs the computer (you're at the bottom) or two players on one
## phone, one at each end (multi-touch).

const AhEngine = preload("res://scripts/games/air_hockey/air_hockey_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S8 Diagonal Split (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/air_hockey/menu_styles.gd")
const HomeKit = preload("res://scripts/games/air_hockey/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/air_hockey/air_hockey_help.gd")
const TITLE_FOR_HOME := HELP.TITLE

const LEVELS := ["Easy", "Normal", "Hard"]
## You / bottom player red, computer / top player blue: both stand out on the white
## table (owner 2026-12-12: the cyan mallet matched the old blue table cover).
const P_COLORS := [Color("ff3048"), Color("2f7dff")]
const PUCK := Color("ffae2b")

## Recorded sounds from the shared library (puck hits, goals); walls stay synth.
const SoundLib = preload("res://scripts/games/air_hockey/sound_lib.gd")

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
## Skull mode: the puck is a skull with a psychedelic rainbow trail. Loaded, never
## preloaded: packs also run on apps without voodoo.gd (they keep the plain puck).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on: bool = false
var trail: Array = []  # recent puck positions (table units), newest last
var trail_hue: float = 0.0
const TRAIL_LEN := 28
var engine
var cpu_level: int = 1   # -1 = two players
var started := false
var result_recorded := false
var touches: Dictionary = {}  # touch index -> player
var touch_seen := false
var flash_t: float = 0.0
var flash_col := Color.WHITE

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/air_hockey/air_hockey_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = AhEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	_load_view()
	_build_ui()
	engine.reset()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	# The arcade room + table (static) and the pieces (moving) fill the screen;
	# the ⏸ / score bar floats over the top.
	bg = Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(_draw_bg)
	add_child(bg)
	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(_relayout)
	add_child(field)

	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("margin_top", 14)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "👥 2 Players", "sub": "One at each end of the phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S8 Diagonal Split; colours complementary red/cyan.
		"landing": "split",
		"landing_style": MenuStyles,
		"title_font": "res://games/air_hockey/title.ttf",
		"title_colors": [Color("ff3e5a"), Color("3ee8ff")],
		"landing_colors": [Color("060a14"), Color("101c30")],
		"menu_color": Color("3ee8ff"),
		# Was "retro": true (Classic = the kit's colour-snapping screen filter). The
		# drawn table has its own Classic look now (white table, red / blue mallets),
		# so the game takes the skin itself through _set_skin (owner 2026-12-12).
		"help": HELP,
		"info": info,
		"accent": P_COLORS[0],
		"solo_heading": "vs Computer",
		"subtitle": "Drag your mallet, smash the puck, first to 7.",
		"logo": _draw_home_logo,
		"modes": modes,
		"restart": _restart,
		"helps": [{"text": "⏪ Take back a goal", "how": "Takes one goal away from the computer.", "action": _help_goal}],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
		"options": _add_view_options,
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # right of the score, off the table
	add_child(drawer)

# ---------- flow ----------

func _new_game(level: int) -> void:
	cpu_level = level
	_restart()
	_relayout()  # 2 players always play top-down

func _restart() -> void:
	engine.reset()
	started = true
	result_recorded = false
	touches.clear()
	end_dialog.visible = false
	_update_score()

func _update_score() -> void:
	score_label.text = "%d  :  %d" % [engine.score[0], engine.score[1]]
	score_label.add_theme_color_override("font_color", Color(1, 1, 1))

func _process(delta: float) -> void:
	if not started:
		return
	delta = minf(delta, 0.05)
	if cpu_level >= 0:
		engine.aim(1, engine.cpu_target(cpu_level))
	var ev: Array = engine.step(delta)
	for e in ev:
		match e:
			"hit":
				SoundLib.play(self, "impact/generic_light")
			"wall":
				_sfx("tick")
			"goal1", "goal2":
				SoundLib.play(self, "impact/metal_heavy")
				flash_t = 0.6
				flash_col = P_COLORS[0] if e == "goal1" else P_COLORS[1]
				trail.clear()  # the puck jumps to the face-off spot
				_update_score()
	flash_t = maxf(0.0, flash_t - delta)
	# Puck trail: rainbow in Skull mode, a speed streak in Classic.
	trail.append(engine.puck)
	if trail.size() > TRAIL_LEN:
		trail.pop_front()
	if voodoo_on:
		trail_hue = fposmod(trail_hue + delta * 0.6, 1.0)
	if engine.winner != 0 and not result_recorded:
		_game_over()
	field.queue_redraw()

func _game_over() -> void:
	result_recorded = true
	started = false
	var w: int = engine.winner
	var msg: String
	if cpu_level >= 0:
		msg = tr("You win!") if w == 1 else tr("The computer wins!")
		if info:
			info.result("win" if w == 1 else "loss")
			if w == 1:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			msg += "\n" + info.summary(["Wins", "Losses", "Best streak"])
	else:
		msg = tr("Bottom player wins!") if w == 1 else tr("Top player wins!")
		if info:
			info.add("2-player games")
			info.celebrate(msg)
	msg = "%d : %d\n" % [engine.score[0], engine.score[1]] + msg
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- input ----------

## _to_world (screen -> table) lives with the camera code under "drawing".

func _player_for(p: Vector2) -> int:
	var w := _to_world(p)
	var who := 0 if w.y > AhEngine.H / 2.0 else 1
	if cpu_level >= 0:
		who = 0
	return who

func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventScreenTouch:
		touch_seen = true
		if event.pressed:
			touches[event.index] = _player_for(event.position)
			engine.aim(touches[event.index], _to_world(event.position))
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		touch_seen = true
		if touches.has(event.index):
			engine.aim(touches[event.index], _to_world(event.position))
	elif not touch_seen:
		# Mouse on a PC: drag the bottom mallet (or whichever half you click).
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			touches[-1] = _player_for(event.position)
			engine.aim(touches[-1], _to_world(event.position))
		elif event is InputEventMouseButton and not event.pressed:
			touches.erase(-1)
		elif event is InputEventMouseMotion and touches.has(-1):
			engine.aim(touches[-1], _to_world(event.position))

# ---------- drawing ----------

## Owner 2026-12-12: "the paddle colour matches the table cover", "not a view from
## above... more 1st person, more 3d", "make something for the background", "make the
## board bigger". The engine still plays on the flat W x H table; only the drawing
## changed. Against the computer a pinhole camera sits behind your mallet (3D); two
## players keep a top-down view (fair to both ends), also picked in ⚙ Options.
## Every fill goes through Tris: one triangle array per layer, because each
## draw_circle / draw_colored_polygon is its own costly draw call (CLAUDE.md gotchas).

const VIEW_FILE := "user://air_hockey_view.json"
const HUD_H := 96.0      # the ⏸ / score bar over the top of the field (px)
const RAIL_W := 6.0      # table rails (world units, like the engine)
const RAIL_H := 5.0
const APRON := 30.0      # the table's near side, below the near rail
const MALLET_H := 3.2    # mallet base disc
const KNOB_H := 8.5      # mallet grip
const PUCK_H := 1.8
const CAM_D := 150.0     # 3D: camera distance behind the near end
const LIFT := 0.3        # top-down: height drawn as a small upward shift
const PUCK_SIDE := Color("0b0c10")
const PUCK_TOP := Color("262a33")
const CABINET_COLORS := [Color("ff2bd6"), Color("29e6ff"), Color("ffae2b"), Color("7dff3a")]

var view_3d := true      # saved choice (vs the computer); 2 players: always top-down
var bg: Control          # room + table: redrawn only on resize / skin / view change
var _3d := true
var _laid_out := false
var _f := 1.0            # 3D camera: focal length (px), height, centre x, horizon y
var _ch := 1.0
var _cx := 0.0
var _hy := 0.0
var _k := 1.0            # top-down: px per world unit, table origin
var _o := Vector2.ZERO

## Triangles collected for one triangle-array draw call (painter's order kept).
class Tris extends RefCounted:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	## Convex polygon (a fan from its first point): one colour, or one per point.
	func poly(p: PackedVector2Array, c: Variant) -> void:
		var base := pts.size()
		pts.append_array(p)
		for i in p.size():
			cols.append(c[i] if c is PackedColorArray else c)
		for i in range(1, p.size() - 1):
			idx.append_array([base, base + i, base + i + 1])

	func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Variant) -> void:
		poly(PackedVector2Array([a, b, c, d]), col)

	## Filled ellipse; rim_alpha < 1 fades it towards the edge (a soft glow).
	func ellipse(at: Vector2, rx: float, ry: float, col: Color, rim_alpha: float = 1.0, seg: int = 28) -> void:
		var base := pts.size()
		pts.append(at)
		cols.append(col)
		var rim := Color(col, col.a * rim_alpha)
		for i in seg:
			var a := TAU * i / seg
			pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
			cols.append(rim)
		for i in seg:
			idx.append_array([base, base + 1 + i, base + 1 + (i + 1) % seg])

	## Elliptical band: rx / ry its outer edge, w its width as a fraction of the radius.
	func ring(at: Vector2, rx: float, ry: float, w: float, col: Color, seg: int = 28) -> void:
		var base := pts.size()
		for i in seg:
			var a := TAU * i / seg
			var d := Vector2(cos(a) * rx, sin(a) * ry)
			pts.append(at + d)
			pts.append(at + d * (1.0 - w))
			cols.append(col)
			cols.append(col)
		for i in seg:
			var j := (i + 1) % seg
			idx.append_array([base + 2 * i, base + 2 * i + 1, base + 2 * j, base + 2 * j, base + 2 * i + 1, base + 2 * j + 1])

	func flush(ci: CanvasItem) -> void:
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
		pts = PackedVector2Array()
		cols = PackedColorArray()
		idx = PackedInt32Array()

func _relayout() -> void:
	_layout()
	bg.queue_redraw()
	field.queue_redraw()

## Fits the camera (3D) or the scale (top-down) to the field.
func _layout() -> void:
	var s: Vector2 = field.size
	if s.x < 10.0 or s.y < 10.0:
		return
	_laid_out = true
	var w := AhEngine.W
	var h := AhEngine.H
	var area_h := s.y - HUD_H
	_3d = view_3d and cpu_level >= 0
	if _3d:
		# Near rails span the width; the far end sits a fifth of the way down,
		# leaving the back wall of the arcade above it.
		_f = s.x * 0.93 * CAM_D / (w + RAIL_W * 2.0)
		var near_y := s.y - area_h * 0.11
		var far_y := HUD_H + area_h * 0.2
		_ch = clampf((near_y - far_y) / (_f * (1.0 / CAM_D - 1.0 / (CAM_D + h))), 60.0, 1200.0)
		_cx = s.x / 2.0
		_hy = near_y - _f * _ch / CAM_D
	else:
		# Bigger board: rails almost touch the screen sides.
		_k = minf(s.x / (w + RAIL_W * 2.0 + 3.0), (area_h - 12.0) / (h + RAIL_W * 2.0 + APRON * LIFT + 2.0))
		var size := Vector2(w, h) * _k
		_o = Vector2((s.x - size.x) / 2.0, HUD_H + (area_h - size.y - APRON * LIFT * _k) / 2.0 + RAIL_W * 0.5 * _k)

## Table point (x, y) at height h above the surface -> screen.
func _P(x: float, y: float, h: float = 0.0) -> Vector2:
	if _3d:
		var z := maxf(CAM_D + AhEngine.H - y, 1.0)
		return Vector2(_cx + _f * (x - AhEngine.W / 2.0) / z, _hy + _f * (_ch - h) / z)
	return _o + Vector2(x, y - h * LIFT) * _k

## Screen px per world unit across (x) and in depth (y), at table depth y, height h.
func _S(y: float, h: float = 0.0) -> Vector2:
	if _3d:
		var z := maxf(CAM_D + AhEngine.H - y, 1.0)
		return Vector2(_f / z, _f * (_ch - h) / (z * z))
	return Vector2(_k, _k)

## Screen -> point on the table surface (touch input).
func _to_world(p: Vector2) -> Vector2:
	if not _laid_out:
		_layout()
	if _3d:
		var z := _f * _ch / maxf(p.y - _hy, 1.0)
		return Vector2(AhEngine.W / 2.0 + (p.x - _cx) * z / _f, AhEngine.H - (z - CAM_D))
	return (p - _o) / _k

## Colours of the room and table for the current skin.
func _pal() -> Dictionary:
	if voodoo_on:
		return {"surf_far": Color("0b0916"), "surf_near": Color("17122c"), "lamp": Color("9b4dff", 0.10),
			"hole": Color("b48cff", 0.22), "line": Color("9b4dff", 0.75), "mid": Color("ff2bd6", 0.8),
			"rail_top": Color("0a0810"), "rail_in": Color("040307"), "apron": Color("07060c"), "edge": HomeKit.MAGENTA,
			"floor_top": Color("06040c"), "floor_bottom": Color("0e0818"), "wall_top": Color("050309"), "wall_bottom": Color("140a24")}
	# Classic: a white air table, so the red and blue mallets and the black puck stand out.
	return {"surf_far": Color("d7e0ea"), "surf_near": Color("f3f7fb"), "lamp": Color(1, 1, 1, 0.45),
		"hole": Color("8a9ab0", 0.75), "line": Color("6d7c99", 0.8), "mid": Color("8a5cff", 0.85),
		"rail_top": Color("2a3045"), "rail_in": Color("161a27"), "apron": Color("10131d"), "edge": HomeKit.PURPLE,
		"floor_top": Color("0b0818"), "floor_bottom": Color("1a1033"), "wall_top": Color("0a0718"), "wall_bottom": Color("2a1650")}

# ----- static layer: the arcade room and the table -----

func _draw_bg() -> void:
	if not _laid_out:
		_layout()
	var s: Vector2 = bg.size
	var pal := _pal()
	var t := Tris.new()
	var w := AhEngine.W
	var h := AhEngine.H
	# Arcade carpet: dark floor with neon confetti (cheap rects and lines).
	t.quad(Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y),
		PackedColorArray([pal.floor_top, pal.floor_top, pal.floor_bottom, pal.floor_bottom]))
	t.flush(bg)
	_draw_carpet(s)
	if _3d:
		_draw_wall(t, s, pal)
	# Table rim (dark metal with a bright edge), then the ice surface with a
	# centre-bright pool of lamp light.
	var gl := (w - AhEngine.GOAL_W) / 2.0
	var gr := (w + AhEngine.GOAL_W) / 2.0
	t.quad(_P(0, 0), _P(w, 0), _P(w, h), _P(0, h), PackedColorArray([pal.surf_far, pal.surf_far, pal.surf_near, pal.surf_near]))
	_table_disc(t, w / 2.0, h / 2.0, 62.0, pal.lamp, 0.0)
	t.flush(bg)
	# Faint puck-hole dots (air table) in a grid
	for gx in range(1, 16):
		for gy in range(1, 30):
			var y := gy * h / 30.0
			var at := _P(gx * w / 16.0, y)
			var d := maxf(1.0, 0.42 * _S(y).x)
			bg.draw_rect(Rect2(at - Vector2(d, d) * 0.5, Vector2(d, d)), pal.hole)
	# Markings: centre line + circle + dot, face-off dots, goal creases
	t.quad(_P(0, h / 2.0 - 0.7), _P(w, h / 2.0 - 0.7), _P(w, h / 2.0 + 0.7), _P(0, h / 2.0 + 0.7), pal.mid)
	_table_ring(t, w / 2.0, h / 2.0, 18.0, 1.1, pal.line)
	_table_disc(t, w / 2.0, h / 2.0, 2.8, pal.mid)
	for fy in [0.25, 0.75]:
		for fx in [0.22, 0.78]:
			_table_disc(t, w * fx, h * fy, 2.0, pal.mid)
			_table_ring(t, w * fx, h * fy, 8.5, 0.7, Color(pal.line, 0.45))
	_table_ring(t, w / 2.0, 0.0, AhEngine.GOAL_W * 0.62, 1.0, pal.line, 0.0, PI)
	_table_ring(t, w / 2.0, h, AhEngine.GOAL_W * 0.62, 1.0, pal.line, PI, TAU)
	# Rails: inner faces you can see (sides, far end), then the tops.
	var rin: Color = pal.rail_in
	var rtop: Color = pal.rail_top
	t.quad(_P(0, 0, RAIL_H), _P(0, h, RAIL_H), _P(0, h, 0), _P(0, 0, 0), rin)
	t.quad(_P(w, 0, RAIL_H), _P(w, h, RAIL_H), _P(w, h, 0), _P(w, 0, 0), rin)
	for seg in [[0.0, gl], [gr, w]]:
		t.quad(_P(seg[0], 0, RAIL_H), _P(seg[1], 0, RAIL_H), _P(seg[1], 0, 0), _P(seg[0], 0, 0), rin)
	t.quad(_P(-RAIL_W, -RAIL_W, RAIL_H), _P(0, -RAIL_W, RAIL_H), _P(0, h + RAIL_W, RAIL_H), _P(-RAIL_W, h + RAIL_W, RAIL_H), rtop)
	t.quad(_P(w, -RAIL_W, RAIL_H), _P(w + RAIL_W, -RAIL_W, RAIL_H), _P(w + RAIL_W, h + RAIL_W, RAIL_H), _P(w, h + RAIL_W, RAIL_H), rtop)
	for seg in [[0.0, gl], [gr, w]]:
		t.quad(_P(seg[0], -RAIL_W, RAIL_H), _P(seg[1], -RAIL_W, RAIL_H), _P(seg[1], 0, RAIL_H), _P(seg[0], 0, RAIL_H), rtop)
		t.quad(_P(seg[0], h, RAIL_H), _P(seg[1], h, RAIL_H), _P(seg[1], h + RAIL_W, RAIL_H), _P(seg[0], h + RAIL_W, RAIL_H), rtop)
	# The near side of the table (its apron) with the puck-return slot: nearest
	# of all, so it goes over the surface and its markings.
	t.quad(_P(-RAIL_W, h + RAIL_W, RAIL_H), _P(w + RAIL_W, h + RAIL_W, RAIL_H), _P(w + RAIL_W, h + RAIL_W, -APRON), _P(-RAIL_W, h + RAIL_W, -APRON), pal.apron)
	t.quad(_P(gl + 3, h + RAIL_W, -5), _P(gr - 3, h + RAIL_W, -5), _P(gr - 3, h + RAIL_W, -15), _P(gl + 3, h + RAIL_W, -15), Color("02040a"))
	# Goal slots (dark mouth in the rim + neon line)
	t.quad(_P(gl, -RAIL_W, RAIL_H), _P(gr, -RAIL_W, RAIL_H), _P(gr, 0, 0), _P(gl, 0, 0), Color("02040a"))
	t.quad(_P(gl, h, 0), _P(gr, h, 0), _P(gr, h + RAIL_W, RAIL_H), _P(gl, h + RAIL_W, RAIL_H), Color("02040a"))
	t.flush(bg)
	var edge: Color = pal.edge
	for x in [0.0, w]:
		bg.draw_line(_P(x, 0, RAIL_H), _P(x, h, RAIL_H), Color(edge, 0.9), 2.0)
	for seg in [[0.0, gl], [gr, w]]:
		bg.draw_line(_P(seg[0], 0, RAIL_H), _P(seg[1], 0, RAIL_H), Color(edge, 0.9), 2.0)
		bg.draw_line(_P(seg[0], h, RAIL_H), _P(seg[1], h, RAIL_H), Color(edge, 0.9), 2.0)
	HomeKit.glow_line(bg, _P(-RAIL_W, h + RAIL_W, -3), _P(w + RAIL_W, h + RAIL_W, -3), edge, 2.5)
	HomeKit.glow_line(bg, _P(gl, 0), _P(gr, 0), P_COLORS[1], 4.0)
	HomeKit.glow_line(bg, _P(gl, h), _P(gr, h), P_COLORS[0], 4.0)

## A filled circle lying on the table (projected point by point).
func _table_disc(t: Tris, x: float, y: float, r: float, col: Color, rim_alpha: float = 1.0) -> void:
	var p := PackedVector2Array([_P(x, y)])
	var c := PackedColorArray([col])
	for i in 33:
		var a := TAU * i / 32.0
		p.append(_P(x + cos(a) * r, y + sin(a) * r))
		c.append(Color(col, col.a * rim_alpha))
	t.poly(p, c)

## A painted ring (or arc from a0 to a1) on the table, w world units wide.
func _table_ring(t: Tris, x: float, y: float, r: float, w: float, col: Color, a0: float = 0.0, a1: float = TAU) -> void:
	var n := 40
	for i in n:
		var a := lerpf(a0, a1, float(i) / n)
		var b := lerpf(a0, a1, float(i + 1) / n)
		var da := Vector2(cos(a), sin(a))
		var db := Vector2(cos(b), sin(b))
		var oa := Vector2(x, y) + da * (r + w / 2.0)
		var ia := Vector2(x, y) + da * (r - w / 2.0)
		var ob := Vector2(x, y) + db * (r + w / 2.0)
		var ib := Vector2(x, y) + db * (r - w / 2.0)
		t.quad(_P(oa.x, oa.y), _P(ob.x, ob.y), _P(ib.x, ib.y), _P(ia.x, ia.y), col)

## Arcade carpet confetti: the same pattern every time (seeded).
func _draw_carpet(s: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7041
	var cols := [HomeKit.CYAN, HomeKit.MAGENTA, HomeKit.LIME, HomeKit.GOLD, HomeKit.PURPLE]
	for i in int(s.x * s.y / 5200.0):
		var at := Vector2(rng.randf() * s.x, rng.randf() * s.y)
		var k := (0.45 + 0.55 * at.y / s.y) if _3d else 1.0  # smaller far away
		var col: Color = Color(cols[rng.randi() % cols.size()], 0.32)
		var sz := rng.randf_range(5.0, 11.0) * k
		match rng.randi() % 3:
			0:
				bg.draw_rect(Rect2(at, Vector2(sz, sz) * 0.6), col)
			1:
				var z := PackedVector2Array([at, at + Vector2(sz * 0.5, -sz * 0.5), at + Vector2(sz, 0), at + Vector2(sz * 1.5, -sz * 0.5)])
				bg.draw_multiline(PackedVector2Array([z[0], z[1], z[1], z[2], z[2], z[3]]), col, 2.0)
			_:
				bg.draw_line(at, at + Vector2(sz, sz * 0.4), col, 2.5)

## 3D only: the back wall above the far end: a neon sign, arcade cabinets, string lights.
func _draw_wall(t: Tris, s: Vector2, pal: Dictionary) -> void:
	var w := AhEngine.W
	var wall_y := _P(w / 2.0, -RAIL_W, RAIL_H).y + (s.y - HUD_H) * 0.035
	t.quad(Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, wall_y), Vector2(0, wall_y),
		PackedColorArray([pal.wall_top, pal.wall_top, pal.wall_bottom, pal.wall_bottom]))
	# Wall panels
	for i in 6:
		var x := s.x * (i + 0.5) / 6.0
		t.quad(Vector2(x - 1, HUD_H * 0.5), Vector2(x + 1, HUD_H * 0.5), Vector2(x + 1, wall_y), Vector2(x - 1, wall_y), Color(1, 1, 1, 0.03))
	var band := wall_y - HUD_H
	# Arcade cabinets on both sides of the table's far end.
	var far_l := _P(-RAIL_W, -RAIL_W, RAIL_H).x
	var space := far_l - 14.0
	var cab_w := minf(space / 2.0 - 8.0, band * 0.3)
	if cab_w > 24.0:
		var cab_h := cab_w * 2.3
		var ci := 0
		for side in [-1.0, 1.0]:
			for n in 2:
				var x0 := 10.0 + n * (cab_w + 10.0)
				if side > 0.0:
					x0 = s.x - x0 - cab_w
				_cabinet(t, Rect2(x0, wall_y - cab_h, cab_w, cab_h), CABINET_COLORS[ci % CABINET_COLORS.size()])
				ci += 1
	# Skirting strip where the wall meets the floor.
	t.quad(Vector2(0, wall_y - 3), Vector2(s.x, wall_y - 3), Vector2(s.x, wall_y), Vector2(0, wall_y), Color(pal.edge, 0.6))
	t.flush(bg)
	# Neon sign with the game's name.
	var title := tr(TITLE_FOR_HOME).to_upper()
	var fs := int(clampf(minf(s.x * 0.075, band * 0.2), 18.0, 64.0))
	var sign_c := Vector2(s.x / 2.0, HUD_H + band * 0.3)
	var tw := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	HomeKit.glow_rect(bg, Rect2(sign_c - Vector2(tw / 2.0 + fs * 0.5, fs * 0.85), Vector2(tw + fs, fs * 1.7)), HomeKit.MAGENTA, 2.0, 0.08)
	HomeKit.glow_text(bg, sign_c, title, fs, HomeKit.CYAN)
	# String lights just under the score bar.
	var lights := PackedVector2Array()
	var y0 := HUD_H + 6.0
	var n_l := 12
	for i in n_l + 1:
		var u := float(i) / n_l
		# Three sagging garlands.
		lights.append(Vector2(s.x * u, y0 + 10.0 * (1.0 - pow(2.0 * fmod(u * 3.0, 1.0) - 1.0, 2.0))))
	bg.draw_polyline(lights, Color(1, 1, 1, 0.25), 1.5)
	for i in lights.size():
		var c: Color = CABINET_COLORS[i % CABINET_COLORS.size()]
		bg.draw_rect(Rect2(lights[i] + Vector2(-3, 1), Vector2(6, 7)), c)
		bg.draw_rect(Rect2(lights[i] + Vector2(-7, -3), Vector2(14, 14)), Color(c, 0.15))

## One arcade cabinet: body, glowing marquee, screen, control panel.
func _cabinet(t: Tris, r: Rect2, c: Color) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var y := r.position.y
	var hh := r.size.y
	t.quad(Vector2(x0 - 6, y - 6), Vector2(x1 + 6, y - 6), Vector2(x1 + 6, y + hh * 0.2), Vector2(x0 - 6, y + hh * 0.2), Color(c, 0.12))
	t.quad(Vector2(x0, y), Vector2(x1, y), Vector2(x1, r.end.y), Vector2(x0, r.end.y), PackedColorArray([Color("1e1538"), Color("150d29"), Color("0c0718"), Color("140c26")]))
	t.quad(Vector2(x0 + 3, y + 3), Vector2(x1 - 3, y + 3), Vector2(x1 - 3, y + hh * 0.13), Vector2(x0 + 3, y + hh * 0.13), Color(c, 0.9))
	t.quad(Vector2(x0 + 5, y + hh * 0.18), Vector2(x1 - 5, y + hh * 0.18), Vector2(x1 - 7, y + hh * 0.5), Vector2(x0 + 7, y + hh * 0.5),
		PackedColorArray([Color(c, 0.55), Color(c.darkened(0.5), 0.6), Color(c.darkened(0.7), 0.7), Color(c, 0.35)]))
	t.quad(Vector2(x0 - 3, y + hh * 0.56), Vector2(x1 + 3, y + hh * 0.56), Vector2(x1 + 3, y + hh * 0.64), Vector2(x0 - 3, y + hh * 0.64), Color("2b2050"))
	for k in 3:
		var bx := x0 + (x1 - x0) * (0.3 + 0.2 * k)
		t.quad(Vector2(bx - 2, y + hh * 0.585), Vector2(bx + 2, y + hh * 0.585), Vector2(bx + 2, y + hh * 0.615), Vector2(bx - 2, y + hh * 0.615), CABINET_COLORS[(k + 1) % CABINET_COLORS.size()])
	t.quad(Vector2(x0 + (x1 - x0) * 0.4, y + hh * 0.75), Vector2(x0 + (x1 - x0) * 0.6, y + hh * 0.75), Vector2(x0 + (x1 - x0) * 0.6, y + hh * 0.82), Vector2(x0 + (x1 - x0) * 0.4, y + hh * 0.82), Color(c, 0.5))

# ----- moving layer: pieces, shadows, puck trail, goal flash -----

func _draw_field() -> void:
	if not _laid_out:
		_layout()
	var t := Tris.new()
	var w := AhEngine.W
	var h := AhEngine.H
	if flash_t > 0.0:
		t.quad(_P(0, 0), _P(w, 0), _P(w, h), _P(0, h), Color(flash_col, flash_t * 0.35))
	# Shadows under mallets and puck (and each mallet's coloured glow on the table)
	for p in 2:
		var m: Vector2 = engine.mallets[p]
		var s := _S(m.y)
		var r := AhEngine.MALLET_R
		t.ellipse(_P(m.x, m.y), r * 1.8 * s.x, r * 1.8 * s.y, Color(P_COLORS[p], 0.28), 0.0)
		t.ellipse(_P(m.x + 1.2, m.y + 1.8), r * 1.06 * s.x, r * 1.06 * s.y, Color(0, 0, 0, 0.3))
	var pk: Vector2 = engine.puck
	var ps := _S(pk.y)
	t.ellipse(_P(pk.x + 0.8, pk.y + 1.2), AhEngine.PUCK_R * 1.08 * ps.x, AhEngine.PUCK_R * 1.08 * ps.y, Color(0, 0, 0, 0.3))
	t.flush(field)
	_draw_trail()
	# Far to near, so nearer pieces cover farther ones.
	var order := [[engine.mallets[1].y, 1], [engine.mallets[0].y, 0], [pk.y, 2]]
	order.sort_custom(func(a, b): return a[0] < b[0])
	for it in order:
		if it[1] != 2:
			_draw_mallet(t, it[1])
		elif voodoo_on:
			t.flush(field)
			_draw_skull_puck()
		else:
			_draw_puck(t)
	t.flush(field)

## A disc standing on the table at (x, y): radius r, from height h0 to h1.
## Its side is lit on the left and shaded on the right.
func _cyl(t: Tris, x: float, y: float, r: float, h0: float, h1: float, side: Color, top: Color) -> void:
	var b := _P(x, y, h0)
	var u := _P(x, y, h1)
	var s0 := _S(y, h0)
	var s1 := _S(y, h1)
	var rx := r * s0.x
	t.ellipse(b, rx, r * s0.y, side.darkened(0.3))
	var lit := side.lightened(0.3)
	var dark := side.darkened(0.35)
	t.quad(Vector2(b.x - rx, u.y), Vector2(b.x, u.y), Vector2(b.x, b.y), Vector2(b.x - rx, b.y), PackedColorArray([side, lit, lit, side]))
	t.quad(Vector2(b.x, u.y), Vector2(b.x + rx, u.y), Vector2(b.x + rx, b.y), Vector2(b.x, b.y), PackedColorArray([lit, dark, dark, lit]))
	t.ellipse(u, r * s1.x, r * s1.y, top)

## Mallets: rim, body, grip knob, shine
func _draw_mallet(t: Tris, p: int) -> void:
	var m: Vector2 = engine.mallets[p]
	var col: Color = P_COLORS[p]
	var r := AhEngine.MALLET_R
	_cyl(t, m.x, m.y, r, 0.0, MALLET_H, col.darkened(0.35), col)
	var top := _P(m.x, m.y, MALLET_H)
	var s := _S(m.y, MALLET_H)
	t.ring(top, r * s.x, r * s.y, 0.14, col.lightened(0.35))
	t.ellipse(top, r * 0.72 * s.x, r * 0.72 * s.y, col.darkened(0.18))
	_cyl(t, m.x, m.y, r * 0.42, MALLET_H, MALLET_H + KNOB_H, col.darkened(0.2), col.lightened(0.12))
	var ks := _S(m.y, MALLET_H + KNOB_H)
	var kt := _P(m.x, m.y, MALLET_H + KNOB_H) + Vector2(-r * 0.12 * ks.x, -r * 0.12 * ks.y)
	t.ellipse(kt, r * 0.17 * ks.x, r * 0.13 * ks.y, Color(1, 1, 1, 0.65))

## Classic puck: black disc with an orange ring, easy to see on the white table.
func _draw_puck(t: Tris) -> void:
	var pk: Vector2 = engine.puck
	var r := AhEngine.PUCK_R
	_cyl(t, pk.x, pk.y, r, 0.0, PUCK_H, PUCK_SIDE, PUCK_TOP)
	var u := _P(pk.x, pk.y, PUCK_H)
	var s := _S(pk.y, PUCK_H)
	t.ring(u, r * 0.74 * s.x, r * 0.74 * s.y, 0.3, PUCK)
	t.ellipse(u + Vector2(-r * 0.35 * s.x, -r * 0.35 * s.y), r * 0.16 * s.x, r * 0.11 * s.y, Color(1, 1, 1, 0.5))

## Classic skin: a short orange streak behind a fast puck (cheap draw_line).
func _draw_trail() -> void:
	if voodoo_on:
		return
	var n := trail.size()
	var sp: float = engine.puck_v.length()
	if n < 2 or sp < 90.0:
		return
	var a := clampf((sp - 90.0) / 150.0, 0.0, 1.0)
	var first := maxi(1, n - 10)
	for i in range(first, n):
		var q := float(i - first + 1) / (n - first + 1)
		var p0: Vector2 = trail[i - 1]
		var p1: Vector2 = trail[i]
		field.draw_line(_P(p0.x, p0.y, PUCK_H * 0.5), _P(p1.x, p1.y, PUCK_H * 0.5), Color(PUCK, a * q * 0.45), AhEngine.PUCK_R * 1.6 * q * _S(p1.y).x)

## Skull puck: rainbow trail (cheap draw_line segments, hue cycling along the tail
## and over time), then a bone disc with a skull on it.
func _draw_skull_puck() -> void:
	var n := trail.size()
	var pk: Vector2 = engine.puck
	var r := AhEngine.PUCK_R * _S(pk.y).x
	for i in range(1, n):
		var t := float(i) / n
		var col := Color.from_hsv(fposmod(trail_hue + t * 0.8, 1.0), 0.9, 1.0, t * 0.85)
		var a: Vector2 = trail[i - 1]
		var b: Vector2 = trail[i]
		field.draw_line(_P(a.x, a.y, PUCK_H), _P(b.x, b.y, PUCK_H), col, AhEngine.PUCK_R * _S(b.y).x * 1.8 * t + 1.0)
	var pc := _P(pk.x, pk.y, PUCK_H)
	field.draw_circle(pc, r * 1.25, Color.from_hsv(trail_hue, 0.8, 1.0, 0.35))
	field.draw_circle(pc, r, Voodoo.INK)
	Voodoo.draw_skull(field, pc, r * 1.7, Voodoo.BONE, Voodoo.INK, Color(0, 0, 0, 0.6))

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 4.0, 40.0)
	var o := c.size / 2.0
	HomeKit.glow_rect(c, Rect2(o - Vector2(k * 1.6, k * 1.9), Vector2(k * 3.2, k * 3.8)), HomeKit.PURPLE, 2.0, 0.05)
	HomeKit.glow_circle(c, o + Vector2(-k * 0.5, k * 1.0), k * 0.5, P_COLORS[0], 2.5, 0.3)
	HomeKit.glow_circle(c, o + Vector2(k * 0.4, -k * 1.0), k * 0.5, P_COLORS[1], 2.5, 0.3)
	HomeKit.glow_circle(c, o + Vector2(k * 0.2, k * 0.1), k * 0.28, PUCK, 2.0, 0.6)
	for i in 3:
		c.draw_circle(o + Vector2(-k * 0.1 - i * k * 0.15, k * 0.35 + i * k * 0.2), 3.0, Color(PUCK, 0.6 - i * 0.18))

# ---------- view option (⚙ Options) ----------

func _load_view() -> void:
	var f := FileAccess.open(VIEW_FILE, FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			view_3d = bool(d.get("3d", true))

func _add_view_options(body: VBoxContainer) -> void:
	body.add_child(home._section(tr("🎥 View")))
	body.add_child(home.choice_row(["3D", "Top-down"], 0 if view_3d else 1, _pick_view))
	body.add_child(HomeKit.label(tr("3D puts the camera behind your mallet. Two-player games always use the top-down view."), 21, Color(0.75, 0.8, 0.9), true))

func _pick_view(i: int) -> void:
	view_3d = i == 0
	var f := FileAccess.open(VIEW_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"3d": view_3d}))
	_relayout()

# ---------- pause ----------

func _on_pause() -> void:
	touches.clear()
	home.pause()

## The kit's skin picker: "classic" (white table) or "voodoo" (dark neon table, skull puck).
func _set_skin(skin: String) -> void:
	_set_voodoo(skin == "voodoo")

## Called by the kit's skin picker (Classic / Skull); redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	trail.clear()
	if field:
		_relayout()

func _go_home() -> void:
	home.go_home()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## ⏪ help (against the computer): it loses a goal.
func _help_goal() -> bool:
	if not started or cpu_level < 0 or engine.winner != 0 or engine.score[1] <= 0:
		return false
	engine.score[1] -= 1
	score_label.text = "%d  :  %d" % [engine.score[0], engine.score[1]]
	return true
