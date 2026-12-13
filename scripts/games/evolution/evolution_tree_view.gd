extends Control

## The evolution tree as a map (like a skill tree): your creature at the top, the branches growing
## downward (owner 2026-11-01; it grew to the right before). The data keeps the DNA tree editor's layout: a node's
## `x` is its depth (drawn as rows going down), `y` its lane (drawn as columns side by side).
##
## 2026-12-13 rework (docs/claude/evolution.md "Tree screen"): every trait has its own icon (evolution_icons.gd;
## body plans are drawn as the animal) and its name under it; a trait you can afford pulses green with its
## price, one you can't yet shows the price in amber, one you must grow for has a lock; the map zooms (pinch,
## mouse wheel, the + / - buttons) as well as drags; `focus()` / `focus_branch()` glide to a place. The Growth
## traits are not on the map: the screen shows them as one "Grow to size N" button (evolution_screens.gd).
## Lines join each trait to the ones it needs (some need several) and to the ones it opens.

const Art = preload("res://scripts/games/evolution/evolution_art.gd")
const Data = preload("res://scripts/games/evolution/evolution_data.gd")
const Icons = preload("res://scripts/games/evolution/evolution_icons.gd")

signal selected(id: String)

const CELL := Vector2(124.0, 150.0)   # x: between lanes (side by side), y: between depths (going down)
const PAD := 70.0
const ROOT_Y := 90.0
const NODE_R := 32.0
const ZOOM_MIN := 0.42
const ZOOM_MAX := 1.5
const GO := Color("3dff8a")
const AMBER := Color("ffc24a")
const INK := Color(0.03, 0.05, 0.1)

var engine
var color := Color("29e6ff")
var col2 := Color("ffd23f")
var col3 := Color("ff4f9a")
var voodoo := false
var selected_id := ""
var pan := Vector2.ZERO
var zoom := 0.9
var _t := 0.0
var _press := Vector2.ZERO
var _pressing := false
var _dragged := false
var _touch_seen := false
var _touches := {}            # finger index -> position (two fingers = pinch)
var _pinch_d := 0.0
var _glide_to := Vector2.INF  # pan target of a focus() glide
var _pop := {}                # trait id -> seconds since it was bought (a ring pops out)
var _lane0 := 0.0             # the left-most lane of the data (lanes may be negative)
var _lanes := 1.0
var _depths := 1.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var lo := 1.0e9
	var hi := -1.0e9
	var deep := 0.0
	for n in Data.NODES:
		if n.branch == "growth":
			continue
		lo = minf(lo, float(n.y))
		hi = maxf(hi, float(n.y))
		deep = maxf(deep, float(n.x))
	_lane0 = lo
	_lanes = hi - lo + 1.0
	_depths = deep

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	for id in _pop.keys():
		_pop[id] += delta
		if _pop[id] > 0.7:
			_pop.erase(id)
	if _glide_to != Vector2.INF:
		pan = pan.lerp(_glide_to, clampf(delta * 9.0, 0.0, 1.0))
		if pan.distance_to(_glide_to) < 1.0:
			pan = _glide_to
			_glide_to = Vector2.INF
	queue_redraw()

## A trait on the map? Not the Growth chain (the screen has a button for it), not what your body plan closed.
func shown(n: Dictionary) -> bool:
	return n.branch != "growth" and not engine.node_hidden(n.id)

## Size of the whole map in map units (before zoom).
func map_size() -> Vector2:
	return Vector2(_lanes * CELL.x + PAD * 2.0, ROOT_Y + (_depths + 0.6) * CELL.y + PAD)

func root_pos() -> Vector2:
	return Vector2(map_size().x * 0.5, ROOT_Y)

func node_pos(n: Dictionary) -> Vector2:
	return Vector2(PAD + (float(n.y) - _lane0) * CELL.x + CELL.x * 0.5, ROOT_Y + float(n.x) * CELL.y + CELL.y * 0.55)

func _to_screen(p: Vector2) -> Vector2:
	return p * zoom + pan

# ---------- moving around ----------

## Opens zoomed so a trait is easy to tap, on the trait given (or the first one you can buy, or the creature).
func reset_view(id: String = "") -> void:
	zoom = clampf(size.y / 680.0, 0.62, 0.95)
	var at := root_pos() + Vector2(0.0, CELL.y * 1.1)
	var n := Data.node_of(id) if id != "" else _first_buyable()
	if not n.is_empty():
		at = node_pos(n)
	pan = size * 0.5 - at * zoom
	_glide_to = Vector2.INF
	_clamp_pan()
	queue_redraw()

func _first_buyable() -> Dictionary:
	var best := {}
	for n in Data.NODES:
		if shown(n) and engine.can_buy(n.id) and (best.is_empty() or int(engine.cost_of(n.id)) < int(engine.cost_of(best.id))):
			best = n
	return best

func _clamp_pan() -> void:
	pan = _clamped(pan)

func _clamped(p: Vector2) -> Vector2:
	var m := map_size() * zoom
	var slack := size * 0.35          # the map may leave this much of the view empty at an edge
	var out := p
	out.x = clampf(p.x, minf(size.x - m.x - slack.x, (size.x - m.x) * 0.5), maxf(slack.x, (size.x - m.x) * 0.5))
	out.y = clampf(p.y, minf(size.y - m.y - slack.y, (size.y - m.y) * 0.5), maxf(slack.y * 0.3, (size.y - m.y) * 0.5))
	return out

## Glides so the map point `p` sits in the middle of the view.
func _glide(p: Vector2) -> void:
	_glide_to = _clamped(size * 0.5 - p * zoom)

func focus(id: String) -> void:
	var n := Data.node_of(id)
	if not n.is_empty() and n.branch != "growth":
		_glide(node_pos(n))

## Glides to a branch: the middle of its traits you can see, zoomed so they are easy to tap.
func focus_branch(b: String) -> void:
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := Vector2(-1.0e9, -1.0e9)
	for n in Data.NODES:
		if n.branch == b and shown(n) and (b == "plan" or engine.node_state(n.id) != "locked"):
			var p := node_pos(n)
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	if lo.x > 1.0e8:
		return
	zoom = maxf(zoom, 0.72)
	_glide((lo + hi) * 0.5)

## Zooms by `f` around a point of the view (the middle when none is given).
func zoom_by(f: float, at: Vector2 = Vector2.INF) -> void:
	if at == Vector2.INF:
		at = size * 0.5
	var before := (at - pan) / zoom
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	pan = at - before * zoom
	_glide_to = Vector2.INF
	_clamp_pan()
	queue_redraw()

## The whole tree in view.
func fit() -> void:
	var m := map_size()
	zoom = clampf(minf(size.x / m.x, size.y / m.y), ZOOM_MIN, ZOOM_MAX)
	pan = (size - m * zoom) * 0.5
	_glide_to = Vector2.INF
	_clamp_pan()
	queue_redraw()

## A trait was just bought: a ring pops out of it.
func note_bought(id: String) -> void:
	_pop[id] = 0.0

# ---------- input ----------

## Touch screens: drag with one finger, pinch with two (the emulated mouse is ignored once a real touch is seen).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_touch_seen = true
		var inside := get_global_rect().has_point(event.position)
		if event.pressed:
			if inside:
				_touches[event.index] = event.position - global_position
				if _touches.size() == 1:
					_pressing = true
					_dragged = false
					_press = _touches[event.index]
				else:
					_dragged = true              # a second finger: this is a pinch, never a tap
					_pinch_d = _finger_gap()
		else:
			if _touches.has(event.index):
				_touches.erase(event.index)
				if _touches.is_empty():
					if _pressing and not _dragged:
						_tap(event.position - global_position)
					_pressing = false
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position - global_position
		if _touches.size() >= 2:
			var gap := _finger_gap()
			if _pinch_d > 1.0 and gap > 1.0:
				zoom_by(gap / _pinch_d, _finger_mid())
			_pinch_d = gap
		else:
			if not _dragged and _touches[event.index].distance_to(_press) > 12.0:
				_dragged = true
			if _dragged:
				pan += event.relative
				_glide_to = Vector2.INF
				_clamp_pan()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT:
				pan.x += 80.0
			KEY_RIGHT:
				pan.x -= 80.0
			KEY_UP:
				pan.y += 80.0
			KEY_DOWN:
				pan.y -= 80.0
			KEY_EQUAL, KEY_KP_ADD:
				zoom_by(1.2)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_by(1.0 / 1.2)
		_clamp_pan()

func _finger_gap() -> float:
	var v: Array = _touches.values()
	return (v[0] as Vector2).distance_to(v[1]) if v.size() >= 2 else 0.0

func _finger_mid() -> Vector2:
	var v: Array = _touches.values()
	return ((v[0] as Vector2) + (v[1] as Vector2)) * 0.5 if v.size() >= 2 else size * 0.5

func _gui_input(event: InputEvent) -> void:
	if _touch_seen and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = true
				_dragged = false
				_press = event.position
			else:
				if _pressing and not _dragged:
					_tap(event.position)
				_pressing = false
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.12, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 1.12, event.position)
	elif event is InputEventMouseMotion and _pressing:
		if not _dragged and event.position.distance_to(_press) > 10.0:
			_dragged = true
		if _dragged:
			pan += event.relative
			_glide_to = Vector2.INF
			_clamp_pan()

## The trait nearest to the tap, if the tap is on or close to it.
func _tap(pos: Vector2) -> void:
	var hit := ""
	var best := maxf(NODE_R * zoom + 16.0, 46.0)
	for n in Data.NODES:
		if not shown(n):
			continue
		var d := _to_screen(node_pos(n)).distance_to(pos)
		if d <= best:
			best = d
			hit = n.id
	selected_id = hit
	selected.emit(hit)
	queue_redraw()

# ---------- drawing ----------

func _branch_col(n: Dictionary) -> Color:
	return Data.BRANCH[n.branch].col

func _map_xf() -> void:
	draw_set_transform(pan, 0.0, Vector2(zoom, zoom))

func _draw() -> void:
	if engine == null:
		return
	var font := get_theme_default_font()
	_map_xf()
	var rp := root_pos()
	# lines first
	for n in Data.NODES:
		if not shown(n):
			continue
		var to := node_pos(n)
		var col := _branch_col(n)
		var sources: Array = []
		if n.req.is_empty():
			sources.append(["", 0])
		else:
			for r in n.req:
				sources.append(r)
		for r in sources:
			if r[0] != "" and engine.node_hidden(r[0]):
				continue
			var from := rp
			var lit: bool = engine.rank_of(n.id) > 0
			var open: bool = lit
			if r[0] != "":
				var fn: Dictionary = Data.node_of(r[0])
				from = node_pos(fn)
				open = engine.rank_of(r[0]) >= int(r[1])        # this prerequisite is met: the path is open
				lit = open and engine.rank_of(n.id) > 0
			else:
				open = true
			var mid := Vector2(to.x, (from.y + to.y) * 0.5)
			var pts := PackedVector2Array([from, Vector2(from.x, mid.y), mid, to]) if absf(from.x - to.x) > 4.0 else PackedVector2Array([from, to])
			if lit:
				Art.strip(self, pts, Color(col, 0.3), 10.0, true)
				Art.strip(self, pts, Color(col, 0.95), 4.0, true)
			else:
				Art.strip(self, pts, Color(col, 0.5) if open else Color(1, 1, 1, 0.13), 3.0, true)
	# the creature
	Art.disc(self, rp, 80.0, Color(color, 0.08))
	Art.arc(self, rp, 66.0, 0.0, TAU, 40, Color(color, 0.6), 3.0, true)
	var st := {"move_rank": engine.move_rank, "sight_rank": engine.sight_rank, "eye_open": 1.0, "owned": engine.owned, "specials": engine.specials, "speed": 0.0, "voodoo": voodoo, "col2": col2, "col3": col3, "plan": engine.plan(), "lvl": engine.level()}
	Art.draw_player(self, _to_screen(rp), 40.0 * zoom, color, 0.0, _t, st)
	# traits
	for n in Data.NODES:
		if shown(n):
			_draw_node(n)
	# words, straight on the screen so they stay sharp at every zoom
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if zoom >= 0.6:
		var fs := clampi(int(round(17.0 * zoom)), 13, 22)
		for n in Data.NODES:
			if not shown(n) or (engine.node_state(n.id) == "locked" and n.id != selected_id):
				continue
			if engine.node_state(n.id) == "locked":
				continue
			var label := tr(n.name)
			var known: bool = engine.rank_of(n.id) > 0 or engine.node_state(n.id) == "available"
			# a name wider than its column breaks at the space nearest its middle (neighbours ran into each other)
			var lines: Array = [label]
			if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > CELL.x * zoom - 8.0 and label.contains(" "):
				var best := -1
				var from := 0
				while true:
					var sp := label.find(" ", from)
					if sp < 0:
						break
					if best < 0 or absi(sp - label.length() / 2) < absi(best - label.length() / 2):
						best = sp
					from = sp + 1
				lines = [label.substr(0, best), label.substr(best + 1)]
			var base := _to_screen(node_pos(n) + Vector2(0.0, NODE_R + (30.0 if int(n.max) > 1 else 20.0)))
			for li in lines.size():
				var wd := font.get_string_size(lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var at := base + Vector2(-wd * 0.5, float(fs) * (0.5 + 1.05 * li))
				draw_string_outline(font, at, lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.85))
				draw_string(font, at, lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95 if known else 0.55))
	# branch titles: above the branch's first trait (the highest one, then the left-most): branches share lanes
	var tfs := clampi(int(round(19.0 * zoom)), 13, 24)
	for b in Data.BRANCH_ORDER:
		if b == "growth" or b == "plan":
			continue
		var top := Vector2(1.0e9, 1.0e9)
		for n in Data.NODES:
			var np := node_pos(n)
			if n.branch == b and shown(n) and (np.y < top.y - 1.0 or (absf(np.y - top.y) <= 1.0 and np.x < top.x)):
				top = np
		if top.x >= 1.0e8:
			continue
		var title := tr(Data.BRANCH[b].name).to_upper()
		var at2 := _to_screen(top + Vector2(12.0, -NODE_R - 16.0))      # just right of the line coming down into it (owner 2026-11-01)
		draw_string_outline(font, at2, title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, 6, Color(0, 0, 0, 0.85))
		draw_string(font, at2, title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(Data.BRANCH[b].col, 0.95))

func _draw_node(n: Dictionary) -> void:
	var c := node_pos(n)
	var col := _branch_col(n)
	var state: String = engine.node_state(n.id)
	var rank: int = engine.rank_of(n.id)
	var mx := int(n.max)
	var can: bool = engine.can_buy(n.id)
	var glow := 0.5 + 0.5 * sin(_t * 4.0)
	var font := get_theme_default_font()
	_map_xf()
	if state == "locked":
		# not found yet: a small "?" (you learn what it is when you own the trait before it)
		Art.disc(self, c, NODE_R * 0.7, Color(0.03, 0.05, 0.1, 0.9))
		Art.arc(self, c, NODE_R * 0.7, 0.0, TAU, 24, Color(1, 1, 1, 0.16), 2.0, true)
		draw_string(font, c + Vector2(-7.0, 9.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.32))
		if n.id == selected_id:
			Art.arc(self, c, NODE_R + 9.0, 0.0, TAU, 40, Color("ffd479"), 3.0, true)
		return
	var icon_col := Color.WHITE
	var icon_a := 1.0
	Art.disc(self, c, NODE_R, Color(0.03, 0.05, 0.1, 0.96))
	match state:
		"maxed":
			Art.disc(self, c, NODE_R + 8.0, Color(col, 0.2))
			Art.disc(self, c, NODE_R, Color(col.darkened(0.15), 0.92))
			Art.arc(self, c, NODE_R, 0.0, TAU, 32, col.lightened(0.5), 4.0, true)
			icon_col = INK
		"owned":
			Art.disc(self, c, NODE_R + 6.0, Color(col, 0.16))
			Art.disc(self, c, NODE_R, Color(col, 0.34))
			Art.arc(self, c, NODE_R, 0.0, TAU, 32, col, 3.5, true)
		"available":
			Art.disc(self, c, NODE_R, Color(col, 0.16))
		"closed":
			Art.arc(self, c, NODE_R, 0.0, TAU, 32, Color(1, 1, 1, 0.22), 2.0, true)
			icon_a = 0.22
		_:
			# "stage" / "plan": readable (the trait before it is owned), but you must grow first
			Art.arc(self, c, NODE_R, 0.0, TAU, 32, Color(col, 0.5), 2.5, true)
			Art.disc(self, c, NODE_R, Color(col, 0.07))
			icon_a = 0.45
	if can:
		# you can buy this right now: it pulses green
		Art.disc(self, c, NODE_R + 10.0 + 4.0 * glow, Color(GO, 0.10 + 0.10 * glow))
		Art.arc(self, c, NODE_R + 2.0, 0.0, TAU, 32, Color(GO, 0.7 + 0.3 * glow), 4.5, true)
	elif state == "available":
		Art.arc(self, c, NODE_R, 0.0, TAU, 32, Color(1, 1, 1, 0.7), 3.0, true)
	# the picture
	var at := _to_screen(c)
	if n.has("excl"):
		var pst := {"move_rank": 3, "sight_rank": 3, "eye_open": 1.0, "owned": {}, "speed": 0.2, "voodoo": voodoo, "col2": col2, "col3": col3, "plan": str(n.id).trim_prefix("plan_"), "lvl": 5}
		Art.draw_player(self, at, NODE_R * 0.5 * zoom, Color(color, icon_a) if icon_a < 1.0 else color, 0.0, _t, pst)
	else:
		draw_set_transform(at, 0.0, Vector2(zoom, zoom) * 1.12)
		Icons.draw(self, n.id, icon_col, icon_a)
	_map_xf()
	if state == "closed":
		draw_line(c + Vector2(-NODE_R, NODE_R) * 0.62, c + Vector2(NODE_R, -NODE_R) * 0.62, Color(1, 0.45, 0.45, 0.7), 4.0, true)
	elif state == "stage" or state == "plan":
		# a small padlock, bottom right
		var lp := c + Vector2(NODE_R * 0.74, NODE_R * 0.7)
		Art.disc(self, lp, 13.0, Color(0.03, 0.05, 0.1, 0.95))
		draw_rect(Rect2(lp + Vector2(-6.0, -2.0), Vector2(12.0, 9.0)), Color(1, 1, 1, 0.85))
		Art.arc(self, lp + Vector2(0.0, -2.0), 4.5, PI, TAU, 8, Color(1, 1, 1, 0.85), 2.5, true)
	# points: one pip per point
	if mx > 1:
		var w := float(mx - 1) * 13.0
		for i in mx:
			var p := c + Vector2(-w * 0.5 + float(i) * 13.0, NODE_R + 11.0)
			if i < rank:
				Art.disc(self, p, 4.5, col.lightened(0.2))
			else:
				Art.disc(self, p, 4.5, Color(0.03, 0.05, 0.1, 0.9))
				Art.arc(self, p, 4.5, 0.0, TAU, 10, Color(1, 1, 1, 0.55), 1.5, true)
	# the price, top right, while there is a point left to buy: green = you have the DNA, amber = not yet
	if state == "available" or (state == "owned" and rank < mx):
		var tp := c + Vector2(NODE_R * 0.78, -NODE_R * 0.74)
		var tag := GO if can else AMBER
		Art.disc(self, tp, 14.0, Color(0.03, 0.05, 0.1, 0.96))
		Art.arc(self, tp, 14.0, 0.0, TAU, 18, tag, 2.5, true)
		var price := str(engine.cost_of(n.id))
		var pw := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, tp + Vector2(-pw * 0.5, 6.5), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tag)
	if _pop.has(n.id):
		var k: float = _pop[n.id] / 0.7
		Art.arc(self, c, NODE_R + 60.0 * k, 0.0, TAU, 40, Color(col.lightened(0.4), 1.0 - k), 5.0 * (1.0 - k) + 1.0, true)
	if n.id == selected_id:
		Art.arc(self, c, NODE_R + 10.0, 0.0, TAU, 40, Color("ffd479"), 3.5, true)
