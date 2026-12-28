extends RefCounted

## Road Rage: the neon city's buildings (2026-12-28, owner: "go over the graphics. make it better").
## Before: one dark 10 m box with four glowing bars, strewn at random and stretched: black lumps over black ground.
## Now the land beside the road is a city on a grid (blocks of CELL metres with streets between, the same grid the
## ground shader draws its streets, lamps and car lights on: Fx GROUND_SHADER kind 4). A block holds one great tower
## or four smaller buildings. Windows, lit floors and shop fronts are worked out per pixel (TOWER_SHADER), so a
## building is a few boxes; its neon (edges, signs, beacon) is a second small mesh in the world's glow material.
## A wall that should carry no windows (ledges, roofs, masts) has alpha 0 in its colour.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

const CELL := 46.0        # a block and its street (also in GROUND_SHADER)
const BLOCK := 18.5       # half a block without the street
const REACH := 135.0      # how far from the road the city is built
const KINDS := 4

const TOWER_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 warm : source_color = vec3(1.0, 0.78, 0.42);
uniform vec3 cool : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 odd : source_color = vec3(1.0, 0.35, 0.75);
uniform float power = 1.0;
varying vec3 lp;
varying vec3 ln;
varying vec3 sc;
varying flat float seed;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	seed = hash(MODEL_MATRIX[3].xz * 0.37);
}
void fragment() {
	vec3 wall = pow(COLOR.rgb, vec3(2.2));
	vec3 em = vec3(0.0);
	vec3 an = abs(ln);
	float high = lp.y * sc.y;
	if (COLOR.a > 0.5 && an.y < 0.5) {
		bool xface = an.x > an.z;
		float u = xface ? lp.z * sc.z : lp.x * sc.x;
		float face = xface ? (ln.x > 0.0 ? 1.0 : 2.0) : (ln.z > 0.0 ? 3.0 : 4.0);
		vec2 g = vec2(u / 2.05 + 0.5, high / 2.9);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		vec2 fw = fwidth(g);
		float far = clamp(max(fw.x, fw.y) * 1.5, 0.0, 1.0);          // 1 = a window is a dot: show the average
		if (cell.y < 1.0) {
			// the street floor: shop fronts, each its own colour
			float shop = hash(vec2(floor(g.x / 2.0), seed * 71.0 + face));
			vec3 tone = shop < 0.4 ? odd : (shop < 0.75 ? cool : warm);
			float open = step(0.2, shop);
			float pane = step(0.06, fract(g.x / 2.0)) * step(fract(g.x / 2.0), 0.94) * step(0.1, f.y) * step(f.y, 0.78);
			float sign_ = step(0.84, f.y) * step(f.y, 0.97);
			em = tone * open * mix(pane * 0.75 + sign_ * 1.2, 0.6, far);
			wall = mix(wall, vec3(0.02, 0.03, 0.05), pane);
		} else {
			float win = step(0.15, f.x) * step(f.x, 0.85) * step(0.2, f.y) * step(f.y, 0.8);
			float pick = hash(cell + vec2(face * 17.0, seed * 91.0));
			float row = hash(vec2(cell.y, seed * 53.0 + face));
			float lit = step(0.64 - 0.38 * step(0.82, row) + 0.3 * step(row, 0.12), pick);      // some floors all lit, some dark
			float hue = hash(cell.yx + vec2(seed * 13.0, face));
			vec3 tone = hue < 0.55 ? warm : (hue < 0.9 ? cool : odd);
			float bright = 0.45 + 0.55 * hash(cell + 9.1);
			em = mix(tone * lit * win * bright, mix(warm, cool, 0.4) * 0.11, far);
			wall = mix(wall, vec3(0.015, 0.02, 0.045), win * (1.0 - lit) * (1.0 - far));
		}
	}
	// the glow of the street on the lowest floors
	em += mix(odd, cool, seed) * 0.07 * exp(-max(high, 0.0) / 8.0);
	ALBEDO = wall;
	ROUGHNESS = 0.85;
	EMISSION = em * power;
}
"""

static var _mat: ShaderMaterial = null
static var _mat_skull := false

static func material(w) -> ShaderMaterial:
	var skull: bool = w._voodoo()
	if _mat == null or _mat_skull != skull:
		_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = TOWER_SHADER
		_mat.shader = sh
		_mat_skull = skull
		if skull:
			_mat.set_shader_parameter("warm", Color("39ff14"))
			_mat.set_shader_parameter("cool", Color("b48cff"))
			_mat.set_shader_parameter("odd", Color("7dff5a"))
	_mat.set_shader_parameter("power", 1.25 if w.quality > 0 else 0.9)
	return _mat

## Walls with windows.
static func _w(c: String) -> Color:
	return Color(c)

## Walls without (alpha 0 tells the shader).
static func _p(c: String) -> Color:
	var col := Color(c)
	col.a = 0.0
	return col

## Building `kind`, standing on y = 0, at most 16 m wide: [its walls, its neon].
static func _building(w, kind: int, skull: bool) -> Array:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var pink := Color("ff3fa4") if not skull else Color("39ff14")
	var cyan := Color("29d9ff") if not skull else Color("b48cff")
	var gold := Color("ffd23f") if not skull else Color("7dff5a")
	match kind:
		0:      # a slab with a crown
			w.box(st, w.at(0, 21, 0), Vector3(15, 42, 15), _w("2b3160"))
			w.box(st, w.at(0, 42.3, 0), Vector3(15.8, 0.6, 15.8), _p("3c4480"))
			w.box(st, w.at(0, 44.0, 0), Vector3(8, 3, 8), _p("232850"))
			w.cyl(st, w.at(0, 45.5, 0), 0.25, 0.06, 9.0, _p("4a5078"), 4)
			w.ball(gl, w.at(0, 54.7, 0), 0.5, Color("ff3a4a"), 5, 3)
			for sx in [-1.0, 1.0]:
				w.box(gl, w.at(sx * 7.62, 21, 7.62), Vector3(0.28, 42, 0.28), cyan * 0.75)
			w.box(gl, w.at(0, 42.75, 7.95), Vector3(15.8, 0.22, 0.12), pink * 0.8)
			w.box(gl, w.at(0, 42.75, -7.95), Vector3(15.8, 0.22, 0.12), pink * 0.8)
		1:      # three steps and a spire
			w.box(st, w.at(0, 9, 0), Vector3(16, 18, 16), _w("332a5c"))
			w.box(st, w.at(0, 18.25, 0), Vector3(16.6, 0.5, 16.6), _p("4a3d80"))
			w.box(st, w.at(0, 25.5, 0), Vector3(11.5, 14, 11.5), _w("2f2a60"))
			w.box(st, w.at(0, 32.75, 0), Vector3(12.1, 0.5, 12.1), _p("4a3d80"))
			w.box(st, w.at(0, 39, 0), Vector3(7, 12, 7), _w("2b2a66"))
			w.cyl(st, w.at(0, 45, 0), 2.2, 0.0, 9.0, _p("3a3670"), 4)
			for ledge in [[8.3, 18.6], [6.05, 33.1]]:
				for face in 4:
					var b := Basis(Vector3.UP, face * PI / 2.0)
					w.box(gl, Transform3D(b, b * Vector3(0, float(ledge[1]), float(ledge[0]))), Vector3(float(ledge[0]) * 2.0, 0.2, 0.12), pink * 0.8)
			w.ball(gl, w.at(0, 54.2, 0), 0.45, gold, 5, 3)
		2:      # a low block: a great sign on the roof, tanks and coolers
			w.box(st, w.at(0, 7.5, 0), Vector3(15, 15, 15), _w("23344f"))
			w.box(st, w.at(0, 15.2, 0), Vector3(15.6, 0.4, 15.6), _p("36507a"))
			w.cyl(st, w.at(4.0, 15.4, -3.5), 1.6, 1.6, 2.6, _p("3a3f60"), 8)
			w.box(st, w.at(-4.0, 16.0, 3.0), Vector3(3.2, 1.3, 2.4), _p("262b48"))
			for sx in [-1.0, 1.0]:      # the frame the sign hangs in
				w.box(st, w.at(sx * 5.6, 18.6, 6.6), Vector3(0.3, 6.6, 0.3), _p("1a1d33"))
			w.box(st, w.at(0, 19.2, 6.5), Vector3(11.6, 5.0, 0.2), _p("0d0f20"))
			for edge in [[0, 21.75, 11.8, 0.22], [0, 16.65, 11.8, 0.22]]:
				w.box(gl, w.at(float(edge[0]), float(edge[1]), 6.66), Vector3(float(edge[2]), float(edge[3]), 0.08), cyan * 0.85)
			for sx in [-1.0, 1.0]:
				w.box(gl, w.at(sx * 5.8, 19.2, 6.66), Vector3(0.22, 5.1, 0.08), cyan * 0.85)
			# what it shows: a sun over three bars (no letters: it must read in any language)
			w.cyl(gl, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-3.3, 19.3, 6.62)), 1.5, 1.5, 0.08, gold * 0.8, 12)
			for k in 3:
				w.box(gl, w.at(1.9, 20.5 - k * 1.25, 6.66), Vector3(5.6 - k * 1.3, 0.55, 0.08), pink * 0.85)
		_:      # two slim towers and a bridge between them
			for sx in [-1.0, 1.0]:
				w.box(st, w.at(sx * 5.0, 15 + sx * 3.0, 0), Vector3(6, 30 + sx * 6.0, 13), _w("28305a" if sx < 0.0 else "2c2a5e"))
				w.box(st, w.at(sx * 5.0, 30.3 + sx * 6.0, 0), Vector3(6.6, 0.6, 13.6), _p("404a86"))
				w.box(gl, w.at(sx * 8.07, 15 + sx * 3.0, 6.57), Vector3(0.24, 30 + sx * 6.0, 0.24), (pink if sx < 0.0 else cyan) * 0.75)
			w.box(st, w.at(0, 17, 0), Vector3(4.2, 2.6, 4.0), _p("1e2244"))
			for sz in [-1.0, 1.0]:
				w.box(gl, w.at(0, 17, sz * 2.05), Vector3(4.0, 1.2, 0.08), gold * 0.55)
			w.ball(gl, w.at(5.0, 37.2, 0), 0.45, Color("ff3a4a"), 5, 3)
	return [st.commit(), gl.commit()]

## The city for samples i0..i1 of the lap: every block of the grid within REACH of them that is clear of the road,
## the shortcuts and whatever reserved its place (billboards, the great sight, spectators).
static func scenery(w, rng: RandomNumberGenerator, i0: int = 0, i1: int = -1) -> void:
	var tr: Dictionary = w.track
	var n: int = tr.n
	if i1 < 0:
		i0 = int(w._span[0])
		i1 = int(w._span[1]) if int(w._span[1]) >= 0 else n - 1
	var cells := {}       # block -> [nearest sample, its distance squared]
	for i in range(i0, i1 + 1, 4):
		var p: Vector3 = tr.pos[i]
		var here := Vector2(p.x, p.z)
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var k := c + Vector2i(dx, dz)
				var d := ((Vector2(k) + Vector2(0.5, 0.5)) * CELL).distance_squared_to(here)
				if d < REACH * REACH and (not cells.has(k) or d < float(cells[k][1])):
					cells[k] = [i, d]
	var order: Array = cells.keys()
	order.sort_custom(func(a, b): return int(cells[a][0]) < int(cells[b][0]) or (int(cells[a][0]) == int(cells[b][0]) and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	var lists: Array = []
	for k in KINDS:
		lists.append([])
	var limit: float = float(tr.limit) + 13.0        # shops and lamps stand in the first metres beside the wall
	var y: float = w.pal.floor
	for k in order:
		var mid: Vector2 = (Vector2(k) + Vector2(0.5, 0.5)) * CELL
		var far := clampf(sqrt(float(cells[k][1])) / REACH, 0.0, 1.0)
		var turn := Basis(Vector3.UP, (rng.randi() % 4) * PI / 2.0)
		if rng.randf() < 0.3 and w._clear_of_road(mid, limit + 20.0):
			# one great tower: taller the further from the road, so they stand in tiers
			var wide := rng.randf_range(1.6, 1.85)
			var tall := lerpf(0.9, 2.3, far) * rng.randf_range(0.8, 1.35)
			lists[rng.randi() % 2].append(Transform3D(turn.scaled(Vector3(wide, tall, wide)), Vector3(mid.x, y, mid.y)))
			continue
		for q in 4:
			var at := mid + Vector2(-9.25 if q % 2 == 0 else 9.25, -9.25 if q < 2 else 9.25)
			var kind := rng.randi() % KINDS
			var wide := rng.randf_range(0.82, 0.92)
			var tall := lerpf(0.55, 1.5, far) * rng.randf_range(0.7, 1.4) * (1.5 if kind == 2 else 1.0)
			var quarter := Basis(Vector3.UP, (rng.randi() % 4) * PI / 2.0)
			if rng.randf() < 0.12 or not w._clear_of_road(at, limit + 10.5):
				continue        # a square, or the road is in the way
			lists[kind].append(Transform3D(quarter.scaled(Vector3(wide, tall, wide)), Vector3(at.x, y, at.y)))
	var was: bool = w.whole
	w.whole = true           # never simplified: they are a few boxes already
	for kind in KINDS:
		if (lists[kind] as Array).is_empty():
			continue
		var pair: Array = w.Fx.keep("neon|%d|%s" % [kind, w._voodoo()], _building.bind(w, kind, w._voodoo()))
		w._place(pair[0], null, lists[kind], material(w))
		w._place(null, pair[1], lists[kind])
	w.whole = was
