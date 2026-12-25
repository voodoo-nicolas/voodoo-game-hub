extends Control

## Shared extras for a puzzle / board / word game (Dec-2026 tier perks). The template is
## tools/templates/game_extras.gd: edit it there, `python tools/hub.py sync` copies it to every
## game that names it. What it does:
##   - backgrounds a subscriber can pick (looks only; the first one is everybody's)
##   - Skull mode's dark backdrop with a faint skull
##   - pauses when the app or window loses focus, and hides the puzzle while paused
##   - a wide window: the board on the left, the controls beside it (split())
##   - result cards with one boxed button (tidy()), bare buttons (bare())
## Use: `extras = Extras.new(HomeKit)` + add_child right after the game's own background, then
## `extras.setup(self, home, {...})` once the kit exists. cfg:
##   id          the game's id (the pick is kept in user://<id>_look.json)
##   looks       [[name, top colour, bottom colour], ...] after "Classic"
##   in_run      Callable -> bool: a game is on
##   hide        [controls] to hide while paused
##   skull       false = the game draws its own Skull mode backdrop
##   on_look     Callable(): called when the background changes

const SaveUtil = preload("res://scripts/common/save_util.gd")
const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const LOOKS := [["Sunset", Color("2a0f3a"), Color("8a3a32")], ["Sea", Color("04203a"), Color("0f6a70")]]

signal fitted(is_wide: bool, is_low: bool)

var game: Control
var home
var Kit
var cfg: Dictionary = {}
var look := 0
var dark := false            # Skull mode is on
var is_wide := false
var is_low := false          # a low window (large text on a sideways screen)
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var _split: Array = []       # [parent, board node, side nodes, hbox, side column, the order they had]

func _init(p_kit = null) -> void:
	Kit = p_kit
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_on_resized)

func setup(p_game: Control, p_home, p_cfg: Dictionary) -> void:
	game = p_game
	home = p_home
	cfg = p_cfg
	var d = SaveUtil.read(_path())
	if d is Dictionary:
		look = clampi(int(d.get("back", 0)), 0, _looks().size())
	queue_redraw()
	_on_resized()

func _path() -> String:
	return "user://%s_look.json" % str(cfg.get("id", "game"))

func _looks() -> Array:
	return cfg.get("looks", LOOKS)

# ---------- backgrounds ----------

## The background shown now: 0 = the game's own (free players, Skull mode).
func shown() -> int:
	return look if Kit and not dark and Kit.full_access() else 0

func set_dark(on: bool) -> void:
	dark = on
	if home:
		home._set_retro(false)   # the retro filter made small text and colours hard to read
	queue_redraw()

func _draw() -> void:
	var k := shown()
	if k > 0:
		_gradient(_looks()[k - 1][1], _looks()[k - 1][2])
	elif dark and cfg.get("skull", true):
		_gradient(Color("0a0212"), Color("2a0a3a"))
		if Voodoo:
			Voodoo.draw_skull(self, Vector2(size.x / 2.0, size.y * 0.4), minf(size.x, size.y) * 0.55, Color(Voodoo.BONE, 0.10), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.15))

func _gradient(top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top, top, bottom, bottom]))

## The game's `"options"` callable, or called from the game's own.
func options(body: Control) -> void:
	var sub: bool = Kit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Background"))
	var names: Array = [tr("Classic")]
	for l in _looks():
		names.append(tr(l[0]) if sub else "★ " + tr(l[0]))
	body.add_child(home.choice_row(names, look if sub else 0, pick))

func pick(i: int) -> void:
	if i > 0 and not Kit.full_access():
		home.open_offer({}, pick.bind(i))
		return
	look = i
	SaveUtil.write(_path(), {"back": i})
	_look_changed()

func _look_changed() -> void:
	queue_redraw()
	var f: Callable = cfg.get("on_look", Callable())
	if f.is_valid():
		f.call()

# ---------- pausing ----------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED:
			for c in cfg.get("hide", []):
				if is_instance_valid(c):
					(c as Control).modulate.a = 0.0 if what == NOTIFICATION_PAUSED else 1.0
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			var f: Callable = cfg.get("in_run", Callable())
			if home and is_inside_tree() and not get_tree().paused and not home.is_home_visible() and f.is_valid() and f.call():
				home.pause()

# ---------- layout ----------

## In a wide window `side` stands beside `board` instead of under it. All are children of one box.
func split(board: Control, side: Array, share: float = 0.8) -> void:
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = share
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split = [board.get_parent(), board, side, hb, col, board.get_parent().get_children()]
	hb.visible = false
	hb.add_child(col)

## Keypad buttons as wide as fit in `columns`, up to `max_size`; `low_h` high in a low window.
func pad_fit(buttons: Array, columns: int, max_size: Vector2, low_h: float, gap := 10.0) -> void:
	var w := minf(max_size.x, (side_width() - 24.0) / columns - gap)
	for b in buttons:
		(b as Control).custom_minimum_size = Vector2(w, low_h if is_low else max_size.y)

## Width there is for the controls.
func side_width() -> float:
	return size.x * 0.44 - 24.0 if is_wide and not _split.is_empty() else size.x

func _on_resized() -> void:
	if game == null or not is_inside_tree():
		return
	is_wide = size.x > size.y * 1.15
	is_low = size.y < 620.0
	queue_redraw()
	_place.call_deferred()

func _place() -> void:
	if not _split.is_empty():
		var par: Control = _split[0]
		var board: Control = _split[1]
		var hb: Control = _split[3]
		var col: Control = _split[4]
		if is_wide != (board.get_parent() == hb):
			if is_wide:
				var at := board.get_index()
				if hb.get_parent() == null:
					par.add_child(hb)
				par.move_child(hb, at)
				board.reparent(hb, false)
				hb.move_child(board, 0)
				for c in _split[2]:
					c.reparent(col, false)
			else:
				for c in [board] + _split[2]:
					c.reparent(par, false)
				var k := 0
				for c in _split[5]:   # everything back in the order it had
					par.move_child(c, k)
					k += 1
			hb.visible = is_wide
	fitted.emit(is_wide, is_low)

## A Landing picture with its title painted at the top (kit cfg "art" + "compact" + "art_only_title"): in a
## wide window it hangs from the top edge beside the menu column, whole, instead of being cropped to its middle.
func art_beside(path: String) -> void:
	_art_path = path
	home.resized.connect(_fit_art)
	_fit_art.call_deferred()
	for b in home.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("←"):   # its box covered the painted title
			bare([b])

var _art_path := ""
var _art_fade: TextureRect
var _art_gap: Control

func _fit_art() -> void:
	var left := 0.0
	if home.size.x > home.size.y * 1.2:
		for b in home.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("▶") or (b as Button).text.begins_with("🎮"):
				left = (b as Control).get_global_rect().end.x - home.global_position.x
				break
	for t in home.find_children("*", "TextureRect", true, false):
		var tex: Texture2D = (t as TextureRect).texture
		if tex == null or tex.resource_path != _art_path:
			continue
		var ts := tex.get_size()
		var w: float = home.size.x - left
		var k: float = maxf(w / ts.x, home.size.y / ts.y)
		t.set_anchors_preset(Control.PRESET_TOP_LEFT)
		t.position = Vector2(left + (w - ts.x * k) / 2.0, 0.0)
		t.size = ts * k
		if _art_fade == null:
			var g := Gradient.new()   # plain ground under the column, melting into the picture
			g.set_color(0, Kit.BG)
			g.set_color(1, Color(Kit.BG, 0.0))
			g.add_point(0.8, Kit.BG)
			var gt := GradientTexture2D.new()
			gt.gradient = g
			_art_fade = TextureRect.new()
			_art_fade.texture = gt
			_art_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_art_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.add_sibling(_art_fade)
		_art_fade.visible = left > 0.0
		_art_fade.position = Vector2.ZERO
		_art_fade.size = Vector2(left * 1.25, home.size.y)
		if left == 0.0 and home.get("_art_title_gap") and home.get("_home_margin"):   # a phone: the menu starts under the painted title
			# Our own gap: the kit sets its own one back to 0 on a compact Landing.
			var g2: Control = home._art_title_gap
			if _art_gap == null:
				_art_gap = Control.new()
				_art_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				g2.add_sibling(_art_gap)
				g2.get_parent().sort_children.connect(_fit_art)
			var bottom: float = t.position.y + float(home.cfg.get("art_title", [0.0, 0.0])[1]) * ts.y * k
			var top: float = _art_gap.global_position.y - home._home_margin.global_position.y
			var need: float = maxf(0.0, bottom + 6.0 - g2.get_parent().get_theme_constant("separation") - top)
			if absf(_art_gap.custom_minimum_size.y - need) > 0.5:
				_art_gap.custom_minimum_size.y = need
		elif _art_gap:
			_art_gap.custom_minimum_size.y = 0.0
		return

# ---------- buttons and cards (STANDARDS §19f) ----------

## Bare glowing words instead of boxes.
func bare(buttons: Array, color: Color = Color.WHITE) -> void:
	for b in buttons:
		Kit.bare_button(b, color)
		for st in ["font_color", "font_focus_color"]:
			b.add_theme_color_override(st, color)
		b.add_theme_color_override("font_disabled_color", Color(color, 0.45))

## A UI.build_dialog card: only its first button keeps a box.
func tidy(dialog: Control) -> void:
	var all := dialog.find_children("*", "Button", true, false)
	bare(all.slice(1))

## The Landing's "← Hub" without its box (it covered the picture).
func bare_hub() -> void:
	for b in home.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("←"):
			bare([b])
