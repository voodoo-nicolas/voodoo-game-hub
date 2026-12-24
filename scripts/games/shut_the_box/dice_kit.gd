extends RefCounted

## Dice kit: one good-looking die for every dice game (Dec-2026 audit).
## A shaded die with a soft shadow, a thick lower edge, round pips, a ring when it is
## held or picked, and a short tumble when it is rolled.
##
## GENERATED COPY: `python tools/hub.py sync` copies tools/templates/dice_kit.gd to
## scripts/games/<id>/dice_kit.gd for every game whose scripts mention it, so each pack
## carries its own copy and runs on any app version. Edit the template, never a copy.
##
##     const DiceKit = preload("res://scripts/games/<id>/dice_kit.gd")
##     DiceKit.draw(table, rect, 5, {"classic": _is_classic(), "mark": held, "t": DiceKit.left(shake, 0.4), "seed": i})
##
## Options (all optional):
##   classic  bool   true = solid die (Classic look); false = the neon outline die (Skull look)
##   body     Color  the die's colour (Classic), default ivory
##   pip      Color  pip colour (Classic), default dark ink
##   neon     Color  outline colour (Skull look), default cyan
##   mark     bool   held / picked: a ring around the die
##   mark_color Color  the ring's colour, default gold
##   dim      bool   set aside / lost: faded
##   blank    bool   no pips (not rolled yet, or hidden under a cup)
##   t        float  tumble left, 1 = just thrown, 0 = at rest (see left())
##   seed     int    which die this is, so dice tumble apart from each other
##
## tray(ci, rect, {classic, felt, rim, neon}) draws the rimmed felt tray the dice are thrown into.
##
## Each game picks its own body / pip / neon colours so no two dice games look the same.
##
## Dice colours for subscribers (tier perks 2026-12-24; looks only, Classic look): one pick for every
## dice game. `wear(HomeKit, body, pip)` gives the colours to draw with (the game's own for a free
## player); `add_options(home, HomeKit, box, body, pip)` adds the picker to ⚙ Options (cfg "options").
## Draw cost: pips are one cached disc texture (draw_texture_rect), never draw_circle.

const IVORY := Color("f6f1e6")
const INK := Color("1c1c22")
const GOLD := Color("ffc93a")
const CYAN := Color("29e6ff")
const PREFS_PATH := "user://fx.json"  # the app-wide "Reduce effects" choice (the effects kit)

## Pip places on a 3 x 3 grid, by face.
const PIPS := {1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]}

static var _disc: Texture2D = null
static var _reduce: int = -1

## A white disc with a soft rim: tinted per pip.
static func disc() -> Texture2D:
	if _disc == null:
		var n := 48
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n, n) / 2.0
		for y in n:
			for x in n:
				var d := (Vector2(x + 0.5, y + 0.5) - c).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(n / 2.0 - 0.5 - d, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	return _disc

## True when the player (or the device) asked for fewer effects: the die then only
## flickers its face, without turning or hopping.
static func reduced() -> bool:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var s: Node = (loop as SceneTree).root.get_node_or_null("Settings")
		if s != null and "reduce_motion" in s and bool(s.get("reduce_motion")):
			return true
	if _reduce < 0:
		_reduce = 1 if (OS.has_feature("web") or OS.get_processor_count() <= 4) else 0
		var parsed: Variant = null
		if FileAccess.file_exists(PREFS_PATH):
			parsed = JSON.parse_string(FileAccess.get_file_as_string(PREFS_PATH))
		if parsed is Dictionary and parsed.has("reduce"):
			_reduce = 1 if bool(parsed["reduce"]) else 0
	return _reduce == 1

## Tumble left (1..0) from a game's own count-down timer.
static func left(timer: float, duration: float) -> float:
	return clampf(timer / maxf(duration, 0.001), 0.0, 1.0)

## A face to show while a die is still tumbling (changes about 14 times a second).
static func tumble_face(i: int) -> int:
	return 1 + absi(hash(i * 7919 + int(Time.get_ticks_msec() / 70))) % 6

## Draws one die in `r` on `ci` (inside its _draw). `v` = 1..6.
static func draw(ci: CanvasItem, r: Rect2, v: int, o: Dictionary = {}) -> void:
	var s := r.size.x
	var classic: bool = o.get("classic", true)
	var dim: bool = o.get("dim", false)
	var mark: bool = o.get("mark", false)
	var blank: bool = o.get("blank", false)
	var t: float = clampf(float(o.get("t", 0.0)), 0.0, 1.0)
	var seed_i: int = int(o.get("seed", 0))
	var mark_col: Color = o.get("mark_color", GOLD)
	var calm := reduced()

	# Tumble: a hop, a turn that settles, a small squash on landing.
	var angle := 0.0
	var hop := 0.0
	var scale := 1.0
	if t > 0.0 and not calm:
		var dir := 1.0 if seed_i % 2 == 0 else -1.0
		angle = dir * t * t * (2.4 + (seed_i % 3) * 0.7)
		hop = -sin(t * PI) * s * 0.22
		scale = 1.0 + 0.06 * sin(t * PI)
	elif mark and not calm:
		hop = -s * 0.04  # a held die sits a little proud of the table

	var half := Vector2(s, s) / 2.0
	var rr := Rect2(-half, Vector2(s, s))
	var radius := int(s * 0.17)

	# Shadow on the table (stays put while the die hops).
	if classic:
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(0, 0, 0, 0.0)
		sh.set_corner_radius_all(radius)
		sh.shadow_color = Color(0, 0, 0, 0.32 if not dim else 0.16)
		sh.shadow_size = int(maxf(3.0, s * 0.07 - hop * 0.15))
		sh.shadow_offset = Vector2(s * 0.03, s * 0.06 - hop * 0.35)
		ci.draw_style_box(sh, Rect2(r.position + Vector2(s * 0.04, s * 0.04), r.size - Vector2(s * 0.08, s * 0.08)))

	ci.draw_set_transform(r.position + half + Vector2(0, hop), angle, Vector2(scale, scale))

	if mark:
		var ring := StyleBoxFlat.new()
		ring.bg_color = Color(mark_col, 0.0)
		ring.set_corner_radius_all(radius + 4)
		ring.border_color = mark_col
		ring.set_border_width_all(maxi(3, int(s * 0.045)))
		ring.shadow_color = Color(mark_col, 0.45)
		ring.shadow_size = int(s * 0.1)
		ci.draw_style_box(ring, rr.grow(s * 0.05))

	var pip_col: Color
	if classic:
		var body: Color = o.get("body", IVORY)
		if dim:
			body = body.darkened(0.22).lerp(Color(0.5, 0.5, 0.5), 0.25)
		# The thick lower edge, then the face a little shorter on top of it.
		var edge := StyleBoxFlat.new()
		edge.bg_color = body.darkened(0.3)
		edge.set_corner_radius_all(radius)
		ci.draw_style_box(edge, rr)
		var face := StyleBoxFlat.new()
		face.bg_color = body
		face.set_corner_radius_all(radius)
		face.border_color = body.lightened(0.35)
		face.border_width_top = maxi(1, int(s * 0.02))
		face.border_width_left = maxi(1, int(s * 0.012))
		ci.draw_style_box(face, Rect2(rr.position, Vector2(s, s * 0.94)))
		# A soft sheen across the top third.
		var sheen := StyleBoxFlat.new()
		sheen.bg_color = Color(1, 1, 1, 0.16 if not dim else 0.06)
		sheen.set_corner_radius_all(int(radius * 0.8))
		ci.draw_style_box(sheen, Rect2(rr.position + Vector2(s * 0.06, s * 0.05), Vector2(s * 0.88, s * 0.3)))
		pip_col = o.get("pip", INK)
		if dim:
			pip_col = Color(pip_col, 0.6)
	else:
		var col: Color = mark_col if mark else o.get("neon", CYAN)
		var box := StyleBoxFlat.new()
		box.bg_color = Color(col, 0.22 if mark else 0.1)
		box.set_corner_radius_all(radius)
		box.border_color = Color(col, 0.4 if dim else 1.0)
		box.set_border_width_all(maxi(2, int(s * 0.03)))
		if not dim:
			box.shadow_color = Color(col, 0.4)
			box.shadow_size = int(s * 0.09)
		ci.draw_style_box(box, rr)
		pip_col = Color(1, 1, 1, 0.45 if dim else 1.0)

	if not blank:
		var face_v := clampi(v, 1, 6)
		if t > 0.0:
			face_v = tumble_face(seed_i)
		var tex := disc()
		var pr := s * 0.09
		for sp in PIPS[face_v]:
			var p := rr.position + Vector2(0.23 + sp[0] * 0.27, 0.215 + sp[1] * 0.27) * s
			if classic:
				# A pip is a small dent: a light lower rim under the dark disc.
				ci.draw_texture_rect(tex, Rect2(p - Vector2(pr, pr) + Vector2(0, s * 0.012), Vector2(pr, pr) * 2.0), false, Color(1, 1, 1, 0.45))
			ci.draw_texture_rect(tex, Rect2(p - Vector2(pr, pr), Vector2(pr, pr) * 2.0), false, pip_col)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A dice tray: a rim with felt inside (Classic) or a faint neon panel (Skull look).
## Options: classic bool, felt Color, rim Color, neon Color.
static func tray(ci: CanvasItem, r: Rect2, o: Dictionary = {}) -> void:
	var k := minf(r.size.x, r.size.y)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(clampf(k * 0.12, 14.0, 44.0)))
	if o.get("classic", true):
		var rim: Color = o.get("rim", Color("5b3a21"))
		sb.bg_color = o.get("felt", Color("1d5b3c"))
		sb.border_color = rim
		sb.set_border_width_all(int(clampf(k * 0.045, 6.0, 16.0)))
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 4)
		ci.draw_style_box(sb, r)
		# The rim's inner shade, so the felt sits below it.
		var inner := StyleBoxFlat.new()
		inner.bg_color = Color(0, 0, 0, 0.0)
		inner.set_corner_radius_all(int(clampf(k * 0.09, 10.0, 34.0)))
		inner.border_color = Color(0, 0, 0, 0.28)
		inner.set_border_width_all(3)
		var bw := float(sb.border_width_left)
		ci.draw_style_box(inner, r.grow(-bw))
	else:
		var col: Color = o.get("neon", CYAN)
		sb.bg_color = Color(col, 0.05)
		sb.border_color = Color(col, 0.55)
		sb.set_border_width_all(2)
		sb.shadow_color = Color(col, 0.18)
		sb.shadow_size = 10
		ci.draw_style_box(sb, r)

# ---------- dice colours for subscribers (looks only) ----------

const COLOUR_PATH := "user://dice_colour.json"  # one pick for all dice games
## The first is the game's own dice (free, always); then [body, pips].
const COLOURS := [[], [Color("22335f"), Color("ffd76a")], [Color("1f8a5b"), Color("f4f1dc")],
	[Color("6b3fa0"), Color("ffffff")], [Color("e0ac2e"), Color("3a2408")]]
static var _pick := -1

static func picked() -> int:
	if _pick < 0:
		_pick = 0
		if FileAccess.file_exists(COLOUR_PATH):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(COLOUR_PATH))
			if d is Dictionary:
				_pick = clampi(int(d.get("pick", 0)), 0, COLOURS.size() - 1)
	return _pick

## [body, pips] to draw with. The pick is kept while a subscription is off, just not worn.
static func wear(kit, body: Color, pip: Color) -> Array:
	var i := picked()
	return COLOURS[i] if i > 0 and kit.full_access() else [body, pip]

static func _on_pick(i: int, home, kit, row: Control) -> void:
	if i > 0 and not kit.full_access():
		home.open_offer()
		return
	_pick = i
	var f := FileAccess.open(COLOUR_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"pick": i}))
	_redraw_row(row)

static func _redraw_row(row: Control) -> void:
	for c in row.get_children():
		if c is Control:
			c.queue_redraw()

## Five dice to tap, no frames (§19f). On an app with no subscription to offer, only subscribers see them.
static func add_options(home, kit, box: VBoxContainer, body: Color, pip: Color, title := "Dice colour") -> void:
	if not kit.full_access() and not kit.can_offer():
		return
	box.add_child(home.section(title))
	var row := HBoxContainer.new()
	row.name = "DiceColours"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	for i in COLOURS.size():
		var b := Button.new()
		b.name = "Dice%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(88, 104)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(_draw_swatch.bind(b, i, kit, body, pip))
		b.pressed.connect(_on_pick.bind(i, home, kit, row))
		row.add_child(b)
	var t := Timer.new()   # a purchase on the offer card shows within a blink
	t.wait_time = 0.4
	t.autostart = true
	t.timeout.connect(_redraw_row.bind(row))
	row.add_child(t)
	if not kit.full_access():
		box.add_child(kit.label(home.tr("★ Subscribers choose the colour."), 21, Color(0.75, 0.8, 0.9), true))

static func _draw_swatch(b: Button, i: int, kit, body: Color, pip: Color) -> void:
	var full: bool = kit.full_access()
	var c: Array = COLOURS[i] if i > 0 else [body, pip]
	var s := 56.0
	draw(b, Rect2(Vector2((b.size.x - s) / 2.0, 12.0), Vector2(s, s)), 5, {"body": c[0], "pip": c[1]})
	if i == (picked() if full else 0):
		b.draw_rect(Rect2(b.size.x / 2.0 - 26.0, b.size.y - 12.0, 52.0, 6.0), kit.GO)
	elif i > 0 and not full:   # a small lock under a colour that isn't yours
		var l := Vector2(b.size.x / 2.0, b.size.y - 16.0)
		b.draw_arc(l + Vector2(0, -2), 6.0, PI, TAU, 10, Color(1, 1, 1, 0.9), 3.0)
		b.draw_rect(Rect2(l + Vector2(-9, -2), Vector2(18, 14)), Color(1, 1, 1, 0.9))

# ---------- small shared pieces for the dice games ----------

## §19f: on a UI.build_dialog card only the first button keeps its box; the others are bare words.
## `under` = the game's own buttons and "your turn" lines behind the card: dead while it shows, so they
## are out of sight then (faded, not hidden: the layout must not jump).
static func plain_dialog(dlg: Control, kit, under: Array = []) -> void:
	var first := true
	for b in dlg.find_children("*", "Button", true, false):
		if not first:
			kit.bare_button(b, Color(0.8, 0.95, 1.0))
		else:
			# "See board" is added to the card later, by the app
			b.get_parent().child_entered_tree.connect(func(c: Node) -> void:
				if c is Button and c != b:
					kit.bare_button(c, Color(0.8, 0.95, 1.0)))
		first = false
	dlg.visibility_changed.connect(func() -> void:
		var msg = dlg.get_meta("message_label", null)
		if dlg.visible and msg is Label and dlg.size.x > dlg.size.y * 1.15:
			msg.text = msg.text.replace("\n\n", "\n")   # a low window: the card ran off the top
		for c in under:
			c.modulate.a = 0.0 if dlg.visible else 1.0)

## Helps are for games against the computer (or alone): people passing one phone play on equal terms
## (a subscriber's 5 helps must not beat a friend), so their pause menu has no help button.
static func show_helps(home, on: bool) -> void:
	if home == null:
		return
	for e in home._help_btns:
		if is_instance_valid(e[0]):
			e[0].visible = on

## Wide window (PC, §8.6): `board` on the left, `parts` (labels, buttons) stacked on the right.
## On a phone everything goes back under `root` in the order it was built. Call it once, after the
## screen is built; `share` is the width of the right side next to a board of 1.
static func side_by_side(host: Control, root: Container, board: Control, parts: Array, share := 0.55) -> void:
	var order: Array = root.get_children()
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	row.visible = false
	root.add_child(row)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = share
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 10)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var fit := func() -> void:
		var wide: bool = host.size.x > host.size.y * 1.15
		if wide == row.visible:
			return
		row.visible = wide
		if wide:
			board.reparent(row, false)
			row.move_child(board, 0)
			for p in parts:
				p.reparent(side, false)
				if p is MarginContainer and p.has_theme_constant_override("margin_bottom"):   # a phone's gesture bar
					p.set_meta("phone_bottom", p.get_theme_constant("margin_bottom"))
					p.add_theme_constant_override("margin_bottom", 8)
		else:
			for i in order.size():
				if order[i].get_parent() != root:
					order[i].reparent(root, false)
				root.move_child(order[i], i)
			for p in parts:
				if p.has_meta("phone_bottom"):
					p.add_theme_constant_override("margin_bottom", p.get_meta("phone_bottom"))
	host.resized.connect(func() -> void: fit.call_deferred())
	fit.call_deferred()


## The font size (at most `fs`) at which `text` fits in `w`: a long Spanish word under a small die lost its last letter.
static func fit_size(font: Font, text: String, w: float, fs: int) -> int:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return fs if tw <= w else maxi(11, int(floor(fs * w / tw)) - 1)
