extends Control

## Turned (3D): the map in her notebook (owner 2026-12-28: "Add in a map"). The picture (tex/map.webp) is drawn from the real city by
## tools/turned2_map.py and has no words in it; this writes the names over it, and what changes: where she stands and looks (red), where
## the story goes on (gold), the errands (silver), who has something for her (a ring), and what she has found in each quarter.
## A quarter she has never been to is only a faint drawing without a name. A tap (A, Enter) brings the map nearer and lets it go again,
## the wheel does it by degrees, a drag or the arrows move it.

const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const City = preload("res://scripts/games/turned2/turned2_city.gd")
const Shelters = preload("res://scripts/games/turned2/turned2_shelters.gd")
const Hatches = preload("res://scripts/games/turned2/turned2_hatches.gd")
const PIC := "res://games/turned2/tex/map.webp"
const SHEET := Vector2(2816, 2030)
## Place -> [metres of its corner, pixels of its corner, pixels to the metre]: the numbers of turned2_map.py. The four quarters lie
## in the same metres; the harbor and the sewer are insets beside them.
const CITY := [Vector2(-122.0, -102.0), Vector2(10, 12), 7.8]
const FRAMES := {"street": CITY, "works": CITY, "hill": CITY, "rail": CITY, "harbor": [Vector2(-8.0, -13.5), Vector2(1974, 1700), 7.1], "sewer": [Vector2(-95.0, -93.0), Vector2(1974, 12), 3.3]}
const KEY := Rect2(2310, 950, 480, 560)               # beside the compass rose: what the marks mean
## Quarter -> [place, Rect2 in metres, where its name stands (metres)].
const QUARTERS := {
	"market": ["street", Rect2(-63, 2, 59.5, 54), Vector2(-25.0, 36.5)],
	"park": ["street", Rect2(30.0, 7.4, 21.0, 36), Vector2(41.0, 40.4)],
	"yard": ["street", Rect2(108.2, -21.5, 18.0, 9.2), Vector2(116.5, -10.6)],
	"street": ["street", Rect2(-4.0, -22.0, 130.0, 60.0), Vector2(28.0, 0.3)],
	"works": ["works", Rect2(58.6, 31.5, 70.0, 74.0), Vector2(86.0, 62.0)],
	"harbor": ["harbor", Rect2(-8, -13.5, 116, 34), Vector2(50.0, -0.6)],
	"hill": ["hill", Rect2(-122.0, -102.0, 250.0, 78.0), Vector2(-5.0, -45.0)],
	"rail": ["rail", Rect2(-122.0, 66.0, 119.0, 88.0), Vector2(-52.0, 108.0)],
	"sewer": ["sewer", Rect2(-95.0, -93.0, 248.0, 242.0), Vector2(70.0, 118.0)],
}
## The other half of the new quarter: Mill Street.
const MILL := Rect2(4.6, 61.6, 55.4, 44.0)
## ... and the gasworks, west of the market.
const GAS := Rect2(-122.0, 0.0, 58.0, 68.0)
## Houses with a name: id -> [place, metres, needs this to be known].
const HOUSES := {
	"home": ["street", Vector2(8.2, -8.6), "street"], "bar": ["street", Vector2(57.2, -8.6), "bar"], "bakery": ["street", Vector2(27.6, -8.6), "bakery"],
	"apothecary": ["street", Vector2(46.8, -8.6), "apothecary"], "church": ["street", Vector2(110.0, -23.0), "church"], "greenhouse": ["street", Vector2(41.4, 29.0), "greenhouse"],
	"tower": ["street", Vector2(-42.6, 25.4), "market"], "theatre": ["street", Vector2(-54.0, 34.0), "market"], "hall": ["street", Vector2(-25.0, 26.2), "market"],
	"cigar_shop": ["harbor", Vector2(89.5, -9.4), "cigar_shop"],
	"library": ["works", Vector2(72.0, 36.6), "works"], "institute": ["works", Vector2(82.6, 78.0), "works"], "sanatorium": ["works", Vector2(112.6, 57.4), "works"],
	"mill": ["works", Vector2(39.0, 69.6), "works"], "foundry": ["works", Vector2(14.0, 97.2), "works"], "match": ["works", Vector2(44.4, 92.0), "works"],
	"cathedral": ["hill", Vector2(-5.0, -76.0), "hill"], "archive": ["hill", Vector2(-44.0, -84.0), "hill"], "cemetery": ["hill", Vector2(80.0, -72.0), "hill"],
	"station": ["rail", Vector2(-52.0, 122.0), "rail"], "gas": ["rail", Vector2(-106.0, 92.0), "rail"],
}
## Where a room is: she stands at its door on the map.
const IN := {"house": "home", "bar": "bar", "bakery": "bakery", "apothecary": "apothecary", "church": "church", "greenhouse": "greenhouse", "cigar_shop": "cigar_shop",
	"library": "library", "institute": "institute", "sanatorium": "sanatorium", "mill": "mill"}
## Where the story goes on, when she is indoors and the place she is in cannot say it: goal -> a house (HOUSES) or [place, metres].
const GOAL_AT := {
	"go_bar": "bar", "go_home": "home", "see_coat": "home", "home_list": "home", "home_fed": "home", "lock_door": "home", "knock": "home", "knock3": "home", "dose3": "home",
	"shade_home": "home", "home_sun": "home", "name": "home", "cigar": "cigar_shop", "priest": "cigar_shop", "to_shop": "cigar_shop", "church": "church", "tree": "church",
	"healer": "apothecary", "rest_of_list": "apothecary", "greenhouse": "greenhouse", "ask_flower": ["street", Vector2(-38.0, 31.2)], "first_light": ["street", Vector2(-24.2, 41.3)],
	"clock_nine": ["street", Vector2(-39.4, 28.6)], "clock3": ["street", Vector2(-39.4, 28.6)], "blood3": ["street", Vector2(-6.0, 24.7)], "water3": ["street", Vector2(-26.2, 41.35)],
	"bench": ["street", Vector2(98.0, 0.0)], "noon": ["street", Vector2(98.0, 3.2)],
}
const INK := Color("2a1c14")
const RED := Color("a3211c")
const PAPER := Color("efe4c8")
const GOLD := Color("d9a02c")
const SILVER := Color("6f8595")
const SHADER := """shader_type canvas_item;
render_mode blend_mul, unshaded;
uniform vec4 box[12];
uniform float veil[12];
uniform float px = 0.002;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float v = 0.0;
	for (int i = 0; i < 12; i++) {
		vec2 a = smoothstep(vec2(-0.004), vec2(0.008), UV - box[i].xy) * smoothstep(vec2(-0.004), vec2(0.008), box[i].zw - UV);
		v = max(v, a.x * a.y * veil[i]);
	}
	COLOR = vec4(mix(c, vec3(1.0), v), 1.0);
}"""

var hud = null
var zoom := 1.0
var _to := 1.0
var _mid := SHEET * 0.5                               # what lies in the middle, in pixels of the sheet
var _mid_to := SHEET * 0.5
var _pic: Control
var _over: Control
var _mat: ShaderMaterial
var _tex: Texture2D
var _held := Vector2.INF
var _moved := 0.0
var _touch := {}
var _t := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pic = Control.new()
	_over = Control.new()
	for c in [_pic, _over]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_pic.material = _mat
	_pic.draw.connect(_draw_pic)
	_over.draw.connect(_draw_over)
	resized.connect(_fresh)

func _world():
	return hud.world if hud != null else null

func open() -> void:
	if _tex == null and ResourceLoader.exists(PIC):
		_tex = load(PIC)
	zoom = 1.0
	_to = 1.0
	_mid = SHEET * 0.5
	_mid_to = _mid
	_held = Vector2.INF
	_touch.clear()
	var boxes := PackedVector4Array()
	var veil := PackedFloat32Array()
	for q in QUARTERS:
		if q == "street":
			continue
		for r in {"works": [QUARTERS[q][1], MILL], "rail": [QUARTERS[q][1], GAS]}.get(q, [QUARTERS[q][1]]):
			var a := sheet(QUARTERS[q][0], r.position) / SHEET
			var b := sheet(QUARTERS[q][0], r.end) / SHEET
			boxes.append(Vector4(a.x, a.y, b.x, b.y))
			veil.append(0.0 if known(q) else 0.80)
	while boxes.size() < 12:
		boxes.append(Vector4())
		veil.append(0.0)
	_mat.set_shader_parameter("box", boxes)
	_mat.set_shader_parameter("veil", veil)
	_fresh()

func _fresh() -> void:
	if is_visible_in_tree():
		_pic.queue_redraw()
		_over.queue_redraw()

# ---------------------------------------------------------------- where things are

## Metres of a place -> pixels of the sheet.
static func sheet(place: String, p: Vector2) -> Vector2:
	return (p - (FRAMES[place][0] as Vector2)) * float(FRAMES[place][2]) + (FRAMES[place][1] as Vector2)

func _fit() -> float:
	return minf(size.x / SHEET.x, size.y / SHEET.y)

func _s() -> float:
	return _fit() * zoom

func _on_page(p: Vector2) -> Vector2:
	return (p - _mid) * _s() + size * 0.5

## Has she been there? (A game saved before there was a map: what the story has passed by.)
func known(q: String) -> bool:
	var e = hud.engine
	if e == null:
		return true
	if e.has_flag("been_" + q):
		return true
	match q:
		"street":
			return true
		"sewer":                                                # (an inset like the harbor: it is a blank until she has been there)
			return false
		"bar", "harbor", "cigar_shop", "greenhouse", "park", "bakery":
			return e.path != ""
		"church", "apothecary", "market", "yard":
			return e.has_flag("part3_over")
	return false

## Where she is: [place, Vector2] ("" = nowhere on this map: the night road).
func her() -> Array:
	var w = _world()
	if w == null or w.area == null or w.player == null:
		return ["", Vector2.ZERO]
	var id: String = w.area.id
	if FRAMES.has(id):
		return [id, Vector2(w.player.position.x, w.player.position.z)]
	if Shelters.ALL.has(id):                                   # (in the crypt, the sleeping car ...)
		return Shelters.DOOR[id]
	if IN.has(id):
		return [HOUSES[IN[id]][0], HOUSES[IN[id]][1]]
	var f = w.act2.city.folk if w.act2 != null else null
	if f != null and f.mine(id):                                 # in somebody's home, or a place that has no name on the map
		var door: String = f.door_here()
		if f.house_in(door) != "":
			return [f.house_in(door), f.node_at(door)]
	return ["", Vector2.ZERO]

# ---------------------------------------------------------------- hands

## Nearer to this point of the page, or back to the whole sheet.
func toggle(p := Vector2.INF) -> void:
	if _to > 1.05:
		_to = 1.0
		_mid_to = SHEET * 0.5
		return
	var h := her()
	var at: Vector2 = (sheet(h[0], h[1]) if h[0] != "" else _mid) if p == Vector2.INF else (p - size * 0.5) / _s() + _mid
	_go(at, clampf(1.0 / _fit() * 1.05 * minf(1.6, maxf(1.0, hud._k())), 2.0, 5.0))

func _go(at: Vector2, z: float) -> void:
	_to = clampf(z, 1.0, 5.0)
	var half := size * 0.5 / (_fit() * _to)
	for i in 2:
		at[i] = SHEET[i] * 0.5 if half[i] * 2.0 >= SHEET[i] else clampf(at[i], half[i], SHEET[i] - half[i])
	_mid_to = at

## A gamepad: the left stick moves the sheet, the right one (y) brings it nearer or takes it away. From the whole sheet it comes to her.
var _hers := true
func steer(v: Vector2, away: float, dt: float) -> void:
	if _to <= 1.05:
		_hers = true
	if v.length() > 0.1 and _to > 1.05:
		_hers = false
		_go(_mid_to + v * 620.0 * dt / (_fit() * _to), _to)
	if away != 0.0:
		var h := her()
		_go(sheet(h[0], h[1]) if _hers and h[0] != "" else _mid_to, _to * pow(4.0, -away * dt))

func nudge(d: Vector2) -> void:
	if _to > 1.05:
		_go(_mid_to + d * 260.0 / _to, _to)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed:
				var under: Vector2 = (event.position - size * 0.5) / (_fit() * _to) + _mid_to
				var z := clampf(_to * (1.22 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.22), 1.0, 5.0)
				_go(under - (event.position - size * 0.5) / (_fit() * z), z)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_held = event.position
				_moved = 0.0
			elif _held != Vector2.INF:
				if _moved < 10.0 * hud._k():
					toggle(event.position)
				_held = Vector2.INF
			accept_event()
	elif event is InputEventMouseMotion and _held != Vector2.INF:
		_moved += event.relative.length()
		if _to > 1.05 and _touch.size() < 2:
			_go(_mid_to - event.relative / (_fit() * _to), _to)
			_mid = _mid_to
			_fresh()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch[event.index] = event.position
		else:
			_touch.erase(event.index)
	elif event is InputEventScreenDrag and _touch.has(event.index):
		if _touch.size() == 2:                          # two fingers: nearer and further
			var other: Vector2 = _touch[_touch.keys().filter(func(q): return q != event.index)[0]]
			var was: float = maxf(20.0, other.distance_to(_touch[event.index]))
			_go(_mid_to, _to * event.position.distance_to(other) / was)
			_moved = 999.0
		_touch[event.index] = event.position

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	var k := 1.0 - exp(-dt * 11.0)
	if absf(_to - zoom) > 0.002 or _mid.distance_to(_mid_to) > 0.3:
		zoom = lerpf(zoom, _to, k)
		_mid = _mid.lerp(_mid_to, k)
		_fresh()
	elif Engine.get_process_frames() % 3 == 0:          # (her mark and the gold one breathe)
		_over.queue_redraw()

# ---------------------------------------------------------------- the drawing

func _draw_pic() -> void:
	if _tex != null:
		_pic.draw_texture_rect(_tex, Rect2(_on_page(Vector2.ZERO), SHEET * _s()), false)

var _taken: Array = []                                  # Rect2 of what is written already

## Writes s round p where nothing stands yet: below, above, right, left. false = no room. `must` writes it all the same.
func _write(s: String, p: Vector2, font: Font, fs: int, col: Color, off: float, must: bool = false, centre: bool = false) -> bool:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var h := asc + font.get_descent(fs)
	var tries: Array = [Vector2(-w * 0.5, -h * 0.5)] if centre else [Vector2(-w * 0.5, off), Vector2(-w * 0.5, -off - h), Vector2(off, -h * 0.5), Vector2(-off - w, -h * 0.5)]
	var spot := Vector2.INF
	for q in tries:
		var r := Rect2(p + q, Vector2(w, h))
		if r.position.x < 0 or r.position.y < 0 or r.end.x > size.x or r.end.y > size.y:
			continue
		if not _taken.any(func(o): return (o as Rect2).intersects(r)):
			spot = q
			break
	if spot == Vector2.INF:
		if not must:
			return false
		spot = tries[0]
	var at := (p + spot).clamp(Vector2(4, 2), (size - Vector2(w + 4, h + 2)).max(Vector2(4, 2)))
	_taken.append(Rect2(at, Vector2(w, h)).grow(2.0))
	_over.draw_string_outline(font, at + Vector2(0, asc), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, int(fs * 0.34)), Color(PAPER, 0.88))
	_over.draw_string(font, at + Vector2(0, asc), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return true

func _mark(p: Vector2, r: float, col: Color) -> void:
	for q in [[r * 1.42, INK], [r, col]]:
		_over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q[0]), p + Vector2(q[0], 0), p + Vector2(0, q[0]), p + Vector2(-q[0], 0)]), q[1])

func _draw_over() -> void:
	var w = _world()
	if w == null or hud.engine == null:
		return
	var k: float = hud._k()
	var title: Font = hud.title_font()
	var body: Font = hud.body_font()
	_taken.clear()
	var beat := 0.5 + 0.5 * sin(_t * 3.2)
	# first where the marks go: no name may lie on them
	var city = w.act2.city if w.act2 != null else null
	var sides: Array = city.on_map() if city != null else []
	var goals: Array = []
	if w.area.id in ["street", "harbor"]:
		for p in w.goal_points():
			goals.append(_on_page(sheet(w.area.id, Vector2(p.x, p.z))))
	if goals.is_empty() and GOAL_AT.has(hud.engine.mission):
		var g = GOAL_AT[hud.engine.mission]
		if g is String:
			g = [HOUSES[g][0], HOUSES[g][1]]
		if IN.get(w.area.id, "-") != str(GOAL_AT[hud.engine.mission]):           # (in that house already: her own mark says it)
			goals.append(_on_page(sheet(g[0], g[1])))
	var h := her()
	var me := _on_page(sheet(h[0], h[1])) if h[0] != "" else Vector2.INF
	for p in goals + ([me] if me != Vector2.INF else []):
		_taken.append(Rect2(p - Vector2.ONE * 11 * k, Vector2.ONE * 22 * k))
	for q in sides:
		if known(_quarter(q[0], q[1])):
			_taken.append(Rect2(_on_page(sheet(q[0], q[1])) - Vector2.ONE * 8 * k, Vector2.ONE * 16 * k))
	# the quarters, and what she has found in them
	for q in ["street", "works", "market", "harbor", "hill", "rail", "sewer", "park", "yard"]:
		if not known(q) or q in ["park", "yard"] and zoom < 1.5:
			continue
		var s: String = w.tr(Text.MAP[q])
		var big = not q in ["park", "yard"]
		var p := _on_page(sheet(QUARTERS[q][0], QUARTERS[q][2]))
		if not Rect2(Vector2.ZERO, size).has_point(p):             # (the map is near, and that quarter lies outside of it)
			continue
		if _write(s, p, title, hud._fs(21 if big else 17), INK, 4 * k, big, true) and city != null and city.finds_out():
			var n: Vector2i = city.found_in(q)
			if n.y > 0:
				_write("%d / %d" % [n.x, n.y], p + Vector2(0, (20 if big else 17) * k * hud.text_scale), body, hud._fs(15), Color(INK, 0.80), 3 * k, big, true)
	# the houses: those she needs first; what finds no room is there when the map is nearer
	for id in ["home", "bar", "cigar_shop", "church", "bakery", "apothecary", "library", "mill", "sanatorium", "institute", "theatre", "tower", "greenhouse", "foundry", "match", "hall", "cathedral", "station", "cemetery", "gas", "archive"]:
		var q: Array = HOUSES[id]
		if not known(q[2]):
			continue
		var p := _on_page(sheet(q[0], q[1]))
		_write(w.tr(Text.MAP[id]), p, body, hud._fs(15), Color(INK, 0.95), 1.0 * k, false, zoom < 1.5 and id in ["church", "tower", "cathedral", "station"])
	# the lids she knows (once she has been under the city), and where she has slept
	if known("sewer"):
		for id in Hatches.ALL:
			var q: Array = Hatches.ALL[id]
			if known(_quarter(q[0], q[1])):
				_lid(_on_page(sheet(q[0], q[1])), (3.4 if zoom < 1.5 else 5.0) * k)
				_lid(_on_page(sheet("sewer", q[3])), (3.4 if zoom < 1.5 else 5.0) * k)
	for id in Shelters.ALL:
		if Shelters.known(hud.engine, id):
			var p := _on_page(sheet(Shelters.DOOR[id][0], Shelters.DOOR[id][1]))
			_bed(p, 7.0 * k, hud.engine.shelter == id)
			_write(w.tr(Text.MAP.den if id == "den" else Text.PLACES[id]), p, body, hud._fs(15), Color(INK, 0.95), 8.0 * k, false)
	# the errands, and who would have one
	for q in sides:
		if not known(_quarter(q[0], q[1])):
			continue
		var p := _on_page(sheet(q[0], q[1]))
		if q[2] and not q[3]:                             # nobody there at this hour: only the shape of the mark
			_over.draw_polyline(PackedVector2Array([p + Vector2(0, -7) * k, p + Vector2(7, 0) * k, p + Vector2(0, 7) * k, p + Vector2(-7, 0) * k, p + Vector2(0, -7) * k]), Color(INK, 0.55), 1.8 * k, true)
		elif q[2]:
			_mark(p, 6.0 * k, Color("c9d6de"))
		else:
			_over.draw_circle(p, 5.6 * k, Color(PAPER, 0.9))
			_over.draw_arc(p, 5.6 * k, 0.0, TAU, 18, SILVER.darkened(0.25), 2.4 * k, true)
	for p in goals:
		_over.draw_circle(p, (14.0 + 5.0 * beat) * k, Color(GOLD, 0.16 + 0.16 * beat))
		_mark(p, 8.5 * k, Color("f2c14e"))
	if me != Vector2.INF:
		if FRAMES.has(w.area.id):
			var a: float = w.player.yaw
			var f := Vector2(sin(a), cos(a))
			var c := Vector2(-f.y, f.x)
			for q in [[1.42, Color(PAPER, 0.95)], [1.0, RED]]:
				var r: float = 11.0 * k * q[0]
				_over.draw_colored_polygon(PackedVector2Array([me + f * r * 1.15, me - f * r * 0.75 + c * r * 0.80, me - f * r * 0.30, me - f * r * 0.75 - c * r * 0.80]), q[1])
		else:
			_over.draw_circle(me, 8.0 * k, Color(PAPER, 0.95))
			_over.draw_circle(me, 5.5 * k, RED)
	_legend(w, body, k, h[0] == "")

## Beside the compass rose: what the marks mean. (It lies on the sheet, so it goes away when the map comes near.)
func _legend(w, body: Font, k: float, away: bool) -> void:
	if zoom > 1.3:
		return
	var left := _on_page(KEY.position)
	var room := KEY.size.x * _s() - 26 * k
	var rows: Array = [["you", RED], ["goal", Color("f2c14e")]]
	if away:
		rows.pop_front()
	if hud.world.act2 != null and hud.world.act2.city.finds_out():
		rows.append_array([["errand", Color("c9d6de")], ["asks", null]])
	if known("sewer"):
		rows.append(["lid", INK])
	if Shelters.ALL.keys().any(func(s): return Shelters.known(hud.engine, s)):
		rows.append(["shelter", INK])
	var fs: int = hud._fs(16)
	for q in rows:                                       # (one size for all of them, and none wider than its place)
		while fs > 8 and body.get_string_size(w.tr(Text.MAP[q[0]]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
	var step := minf(fs * 1.75, KEY.size.y * _s() / rows.size())
	for i in rows.size():
		var p := left + Vector2(8 * k, step * (i + 0.7))
		if rows[i][1] == null:
			_over.draw_arc(p, 5.0 * k, 0.0, TAU, 18, SILVER.darkened(0.25), 2.2 * k, true)
		elif rows[i][0] == "lid":
			_lid(p, 5.0 * k)
		elif rows[i][0] == "shelter":
			_bed(p, 6.0 * k, false)
		elif rows[i][0] == "you":
			_over.draw_circle(p, 5.0 * k, RED)
		else:
			_mark(p, 5.2 * k, rows[i][1])
		_over.draw_string(body, p + Vector2(15 * k, fs * 0.34), w.tr(Text.MAP[rows[i][0]]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)

## A round iron lid: a ring with a cross in it.
func _lid(p: Vector2, r: float) -> void:
	_over.draw_circle(p, r * 1.25, Color(PAPER, 0.9))
	_over.draw_arc(p, r, 0.0, TAU, 14, Color(INK, 0.9), r * 0.34, true)
	_over.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), Color(INK, 0.9), r * 0.26)
	_over.draw_line(p - Vector2(0, r), p + Vector2(0, r), Color(INK, 0.9), r * 0.26)

## A half moon: here she can lie down by day. Red = here she comes to when it has gone badly.
func _bed(p: Vector2, r: float, mine: bool) -> void:
	_over.draw_circle(p, r * 1.3, Color(PAPER, 0.92))
	var pts := PackedVector2Array()
	for i in 13:
		var t := lerpf(-PI * 0.5, PI * 0.5, i / 12.0)
		pts.append(p + Vector2(cos(t), sin(t)) * r)
	for i in range(1, 12):
		var t := lerpf(PI * 0.5, -PI * 0.5, i / 12.0)
		pts.append(p + Vector2(cos(t) * 0.35, sin(t)) * r)
	_over.draw_colored_polygon(pts, RED if mine else INK)

static func _quarter(place: String, p: Vector2) -> String:
	return City.quarter(place, p)
