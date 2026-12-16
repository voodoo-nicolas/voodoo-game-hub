extends Control

## Crab Whack: the game on the Beach Arcade (Grand Project GP11, 2026-12-16). Nine holes in the sand;
## crabs pop up and duck again, faster as the round goes on. Tap a crab: +1. A golden crab: +3.
## A round lasts D.ARCADE_SECONDS. Emits `finished(score)` once when time is up.
## Drawn with draw_texture_rect / draw_rect only (cheap on phones; see the draw-cost gotcha in CLAUDE.md).

signal finished(score: int)

const D = preload("res://scripts/games/beached2/beached2_data.gd")
const CRAB := "res://games/beached2/art/crab_0.png"

var score := 0
var left := D.ARCADE_SECONDS
var _holes: Array = []        # per hole: {"until": crab ducks at, "gold": bool, "bonk": squashed until}
var _t := 0.0
var _next := 0.6
var _over := false
var _crab: Texture2D
var _hole_tex: Texture2D

func _ready() -> void:
	custom_minimum_size = Vector2(520, 400)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(CRAB):
		_crab = load(CRAB)
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.1, 0.05, 1.0))
	g.set_color(1, Color(0.42, 0.3, 0.16, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_hole_tex = gt
	for i in 9:
		_holes.append({"until": 0.0, "gold": false, "bonk": 0.0})

func _process(dt: float) -> void:
	if _over:
		return
	_t += dt
	left = maxf(left - dt, 0.0)
	var pace := clampf(_t / D.ARCADE_SECONDS, 0.0, 1.0)      # 0 at the start, 1 at the end: faster crabs
	_next -= dt
	if _next <= 0.0:
		_next = lerpf(0.75, 0.32, pace) * randf_range(0.8, 1.2)
		var free: Array = []
		for i in 9:
			if _holes[i].until <= _t and _holes[i].bonk <= _t:
				free.append(i)
		if not free.is_empty():
			var h: Dictionary = _holes[free[randi() % free.size()]]
			h.until = _t + lerpf(1.25, 0.6, pace)
			h.gold = randf() < 0.08
	if left <= 0.0:
		_over = true
		finished.emit(score)
	queue_redraw()

func _cell(i: int) -> Rect2:
	var w := size.x / 3.0
	var h := (size.y - 44.0) / 3.0
	return Rect2(Vector2(w * (i % 3), 44.0 + h * (i / 3)), Vector2(w, h))

func _gui_input(ev: InputEvent) -> void:
	# taps come as MouseButton (phones send a touch and an emulated mouse click: handle the mouse only)
	if _over or not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in 9:
		var h: Dictionary = _holes[i]
		if h.until > _t and _cell(i).grow(-6.0).has_point(ev.position):
			score += 3 if h.gold else 1
			h.until = 0.0
			h.bonk = _t + 0.18
			_sfx("tap")
			accept_event()
			return

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s and s.has_method("play"):
		s.play(n)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.86, 0.74, 0.5))      # sand
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 40.0)), Color(0.12, 0.25, 0.3))
	var bar := left / D.ARCADE_SECONDS
	draw_rect(Rect2(Vector2(0, 36), Vector2(size.x * bar, 4)), Color(0.3, 0.95, 0.8))
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(12, 28), tr("Crabs: %d") % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.95, 0.8))
	draw_string(f, Vector2(size.x - 140, 28), "%d s" % int(ceil(left)), HORIZONTAL_ALIGNMENT_RIGHT, 128, 22, Color(1, 0.95, 0.8))
	for i in 9:
		var c := _cell(i)
		var hole := Rect2(c.position + Vector2(c.size.x * 0.15, c.size.y * 0.55), Vector2(c.size.x * 0.7, c.size.y * 0.32))
		draw_texture_rect(_hole_tex, hole, false)
		var h: Dictionary = _holes[i]
		if _crab == null:
			continue
		var up: bool = h.until > _t
		var bonked: bool = h.bonk > _t
		if up or bonked:
			var cw := c.size.x * 0.55
			var ch := cw * 0.8
			if bonked:
				ch *= 0.45      # squashed
			var r := Rect2(Vector2(c.position.x + (c.size.x - cw) / 2.0, hole.position.y + hole.size.y * 0.5 - ch), Vector2(cw, ch))
			var tint := Color(1.0, 0.82, 0.25) if h.gold else Color(1.0, 0.55, 0.45)
			draw_texture_rect(_crab, r, false, tint)
