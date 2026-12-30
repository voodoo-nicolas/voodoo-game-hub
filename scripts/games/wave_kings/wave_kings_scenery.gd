extends RefCounted

## Wave Kings: everything that stands in or beside the water: the race's own things (the gate, checkpoints, floating ramps,
## buoys, arrow boards, nitro cans, whirlpools, rocks), the people who watch (on the shore, or from their own boats out at
## sea), and the country: woods, palms, a town on its canals with bridges, cypresses, ice, sea stacks, a city at night.
## `w` = the world (shape helpers, _place), `l` = the land.

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Fx = preload("res://scripts/games/wave_kings/wave_kings_fx.gd")
const Plants = preload("res://scripts/games/wave_kings/wave_kings_plants.gd")
const Boats = preload("res://scripts/games/wave_kings/wave_kings_boats.gd")

## Houses and towers: the windows are painted by the shader, so a whole town is a handful of boxes.
const HOUSE := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
uniform float modern = 0.0;
uniform float dim = 0.0;
varying vec3 at;
varying vec3 nn;
varying float who;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * s;
	nn = NORMAL;
	who = h1(floor(MODEL_MATRIX[3].xz * 0.7));
}
void fragment() {
	bool wall = abs(nn.y) < 0.5;
	float x = abs(nn.x) > 0.5 ? at.z : at.x;
	vec2 cell = mix(vec2(2.3, 3.1), vec2(1.7, 3.0), modern);
	vec2 q = vec2(x, at.y - 0.5) / cell;
	vec2 id = floor(q);
	vec2 f = fract(q) - 0.5;
	vec3 paint;
	float g = texture(detail, vec2(x, at.y) * 0.07 + who).g;
	if (modern > 0.5) {
		paint = mix(vec3(0.07, 0.08, 0.13), vec3(0.14, 0.15, 0.2), who);
	} else {
		float k = floor(who * 6.0);
		paint = k < 1.0 ? vec3(0.78, 0.42, 0.24) : k < 2.0 ? vec3(0.82, 0.62, 0.32) : k < 3.0 ? vec3(0.76, 0.33, 0.26) : k < 4.0 ? vec3(0.84, 0.74, 0.56) : k < 5.0 ? vec3(0.48, 0.60, 0.56) : vec3(0.80, 0.56, 0.44);
		paint *= 0.82 + 0.36 * g;
		paint = mix(paint, vec3(0.55, 0.5, 0.42), smoothstep(1.6, 0.0, at.y + (g - 0.5) * 2.0) * 0.6);
	}
	float aa = clamp(fwidth(q.x) + fwidth(q.y), 0.001, 1.0);
	vec2 half_ = modern > 0.5 ? vec2(0.36, 0.34) : vec2(0.20, 0.27);
	float in_ = (1.0 - smoothstep(half_.x - aa, half_.x + aa, abs(f.x))) * (1.0 - smoothstep(half_.y - aa, half_.y + aa, abs(f.y)));
	float frame = (1.0 - smoothstep(half_.x + 0.06 - aa, half_.x + 0.06 + aa, abs(f.x))) * (1.0 - smoothstep(half_.y + 0.05 - aa, half_.y + 0.05 + aa, abs(f.y))) - in_;
	float shut = (1.0 - modern) * step(half_.x + 0.05, abs(f.x)) * (1.0 - step(half_.x + 0.21, abs(f.x))) * (1.0 - step(half_.y + 0.02, abs(f.y)));
	float on = step(mix(0.75, 0.42, night), h1(id + who * 91.0)) * night;
	vec3 lamp = mix(vec3(1.0, 0.72, 0.36), mix(vec3(0.55, 0.8, 1.0), vec3(1.0, 0.45, 0.8), step(0.75, h1(id.yx + who * 13.0))), modern * step(0.6, h1(vec2(who, 3.0))));
	vec3 glass = mix(vec3(0.10, 0.15, 0.20), vec3(0.30, 0.40, 0.48), clamp(f.y + 0.5, 0.0, 1.0)) * (1.0 - 0.75 * night);
	vec3 col = paint;
	vec3 sh = who > 0.5 ? vec3(0.16, 0.34, 0.26) : vec3(0.28, 0.20, 0.14);
	if (wall && at.y > 0.4) {
		col = mix(col, sh, shut * (1.0 - aa));
		col = mix(col, vec3(0.86, 0.82, 0.74) * (1.0 - 0.6 * night), clamp(frame, 0.0, 1.0) * (1.0 - modern));
		col = mix(col, glass, in_);
		EMISSION = lamp * on * in_ * (0.55 + 0.7 * h1(id * 1.7)) * (0.9 + 0.5 * modern);
	}
	if (!wall && modern < 0.5) col = vec3(0.55, 0.30, 0.20);
	ALBEDO = col * (1.0 - 0.72 * night) * (1.0 - dim);
	ROUGHNESS = 0.95;
}
"""

const WHIRL := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color;
uniform vec3 foam : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float arm = a * 3.0 / 6.2832 + log(max(r, 0.02)) * 1.5 + TIME * 0.9;
	float n = texture(ripple, vec2(arm, r * 0.8 - TIME * 0.12)).b;
	float s = smoothstep(0.35, 0.95, abs(fract(arm) * 2.0 - 1.0) * 0.7 + n * 0.55);
	ALBEDO = mix(deep, foam, s * smoothstep(0.05, 0.4, r));
	ALPHA = (1.0 - smoothstep(0.65, 1.0, r)) * mix(0.9, 0.35 + 0.6 * s, smoothstep(0.1, 0.5, r));
}
"""

var w
var l
var tr: Dictionary
var dim := 0.0
var night := false
var rng := RandomNumberGenerator.new()
var many := 1.0            # how much of it a device gets

func build(world) -> void:
	w = world
	l = w.land
	tr = w.track
	night = w.is_night()
	dim = 0.42 if w._voodoo() else (0.3 if tr.theme == "neon" else 0.0)
	rng.seed = 70 + int(tr.index)
	many = [0.6, 0.85, 1.35][w.quality]
	match str(tr.theme):
		"lake": _lake()
		"lagoon": _lagoon()
		"canal": _canal()
		"canyon": _canyon()
		"bayou": _bayou()
		"fjord": _fjord()
		"ocean": _ocean()
		"neon": _neon()
	_gate(0, "WAVE KINGS", true)
	if tr.way:
		_gate(int(tr.fin), "FINISH", false)
	_checks()
	_ramps()
	_rocks()
	_whirls()
	_cans()
	_bends()
	_watchers()

# ---------- where things may stand ----------

## `count` places between `near` and `far_` metres from the edge of the course, in the order of the lap.
func _spots(count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.6, opts: Dictionary = {}) -> Array:
	var got: Array = []
	var n: int = tr.n
	var limit: float = tr.limit
	var tries := 0
	count = int(count * many * (clampf(n / 1500.0, 1.0, 1.7) if opts.get("long", true) else 1.0))
	while got.size() < count and tries < count * 6:
		tries += 1
		var i := rng.randi() % n
		var u := rng.randf()
		var off := float(tr.lim[i]) + lerpf(near, far_, u * u if opts.get("close", true) else u)
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i]
		var x: float = c.x + rt.x * s * off + rng.randf_range(-3, 3)
		var z: float = c.z + rt.y * s * off + rng.randf_range(-3, 3)
		if not l.inside(x, z) or l.away(x, z) < limit + near - 0.6:
			continue
		var y: float = l.height(x, z)
		if y < l._read(l.lv, x, z) + float(opts.get("dry", 0.5)) or l.slope(x, z) > steep:
			continue
		var k := rng.randf_range(lo, hi)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * rng.randf_range(0.88, 1.14), k))
		got.append([i, Transform3D(b, Vector3(x, y - float(opts.get("sink", 0.15)) * k, z))])
	got.sort_custom(func(a, b): return a[0] < b[0])
	return got.map(func(q): return q[1])

## Plants of our own making (wave_kings_plants.gd): `make` gives the mesh for a seed and a fullness; `kinds` different ones.
func _grow(make: Callable, kinds: int, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.7, opts: Dictionary = {}) -> void:
	for k in kinds:
		var full: ArrayMesh = make.call(11 + k * 7, 1.0)
		var light = [make.call(11 + k * 7, 0.45), make.call(11 + k * 7, 0.1)] if opts.get("far", true) else null
		w._place(full, null, _spots(count / kinds, near, far_, lo, hi, steep, opts), w._leaf_mat, light, 10, bool(opts.get("shade", false)))

## Grass along the edge of the course, thick where the camera is.
func _meadow(count: int, h: float, col: Color, blooms: Array = [], far_: float = 11.0) -> void:
	var kinds := 3
	for k in kinds:
		var mesh := Plants.grass(31 + k, h, 1.0, [9, 15, 20][w.quality], col.lightened(0.05 * (k - 1)), blooms[k % blooms.size()] if k < blooms.size() else null)
		w._place(mesh, null, _spots(count / kinds, 0.2, far_, 0.75, 1.5, 0.95, {"sink": 0.02}), w._leaf_mat)

## Boulders, `kinds` different shapes, `h` metres big.
func _stones(kinds: int, h: float, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 1.4, flat_: float = 0.8) -> void:
	for k in kinds:
		var sd := 5 + k * 13 + int(h * 3.0)
		var a: Color = (w.pal.rock1 as Color).darkened(dim)
		var b: Color = (w.pal.rock2 as Color).darkened(dim)
		w._place(Plants.rock(sd, h, a, b, flat_), null, _spots(count / kinds, near, far_, lo, hi, steep, {"sink": h * 0.22}), w._stone_mat, Plants.rock(sd, h, a, b, flat_, 1), 10)

func _put(names: Array, h: float, count: int, near: float, far_: float, lo: float, hi: float, steep: float = 0.6, leaf = null, opts: Dictionary = {}) -> void:
	for name in names:
		var st: SurfaceTool = w.new_st()
		if w.plant(st, name, h, dim, (leaf as Color).lightened(0.0) if leaf != null else null):
			w._place(st, null, _spots(count / names.size(), near, far_, lo, hi, steep, opts))

func _firs(leaf: Color, trunk: Color, h: float, wide: float, snow: float = 0.0) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.fir(sd, h, wide, leaf, trunk, full, snow)

func _trees(leaf: Color, trunk: Color, h: float, slim: bool = false) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.tree(sd, h, leaf, trunk, full, slim)

func _shrubs(leaf: Color, h: float) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.bush(sd, h, leaf, full)

func _ferns(leaf: Color, h: float) -> Callable:
	return func(sd: int, full: float) -> ArrayMesh: return Plants.fern(sd, h, leaf, full)

func _frame(i: int, d: float = 0.0, lift: float = 0.0) -> Transform3D:
	var si := posmod(i, int(tr.n))
	var td: Vector2 = tr.dir[si]
	return Transform3D(Basis.looking_at(Vector3(td.x, 0, td.y), Vector3.UP), Tracks.at(tr, si, d) + Vector3(0, lift, 0))

func _near(u: float, off: float, flat: float = 0.35) -> Vector3:
	for k in 60:
		var i := posmod(int(u * tr.fin) + k * 7, int(tr.n))
		for s in [1.0, -1.0]:
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var x: float = c.x + rt.x * s * off
			var z: float = c.z + rt.y * s * off
			if l.inside(x, z, 14.0) and l.away(x, z) > float(tr.limit) + off * 0.45 and l.slope(x, z) < flat and l.height(x, z) > l._read(l.lv, x, z) + 1.0:
				return Vector3(x, l.height(x, z), z)
	return Vector3.INF

func _closest(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in range(0, int(tr.n), 4):
		var d := Vector2(tr.pos[i].x - p.x, tr.pos[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best

## Tall thin towers of banded rock.
## Rock turned on a lathe: `rings` = [height, radius, colour of the bed above it] from the foot up. Fluted and dented by
## its seed so that no two sides are alike; closed with a flat top.
func _lathe(rings: Array, seg: int, seed_: int, dent: float = 0.15) -> ArrayMesh:
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_
	var ph := [r2.randf() * TAU, r2.randf() * TAU, r2.randf() * TAU]
	var lean := Vector2(r2.randf_range(-0.05, 0.05), r2.randf_range(-0.05, 0.05))
	var n := rings.size()
	var pts: Array = []
	for q in rings:
		var row := PackedVector3Array()
		var y: float = q[0]
		var jit := r2.randf_range(-0.04, 0.04)
		for s in seg:
			var a := TAU * s / seg
			var k := 1.0 + jit + dent * (0.55 * sin(a * 3.0 + ph[0] + y * 0.13) + 0.3 * sin(a * 5.0 + ph[1] - y * 0.21) + 0.15 * sin(a * 9.0 + ph[2]))
			row.append(Vector3(cos(a) * float(q[1]) * k + lean.x * y, y, sin(a) * float(q[1]) * k + lean.y * y))
		pts.append(row)
	var st: SurfaceTool = w.new_st()
	for i in n - 1:
		for s in seg:
			var s1 := (s + 1) % seg
			for c in [[i, s], [i, s1], [i + 1, s1], [i, s], [i + 1, s1], [i + 1, s]]:
				var ri: int = c[0]
				var si: int = c[1]
				var around: Vector3 = pts[ri][(si + 1) % seg] - pts[ri][(si + seg - 1) % seg]
				var rise: Vector3 = pts[mini(ri + 1, n - 1)][si] - pts[maxi(ri - 1, 0)][si]
				st.set_color(rings[i][2])
				st.set_normal(rise.cross(around).normalized())
				st.add_vertex(pts[ri][si])
	var top := Vector3(lean.x, 1.0, lean.y) * float(rings[n - 1][0])
	for s in seg:
		for v in [top, pts[n - 1][(s + 1) % seg], pts[n - 1][s]]:
			st.set_color((rings[n - 1][2] as Color).lightened(0.1))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func _gate(i0: int, text: String, lamps: bool) -> void:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var hw: float = float(tr.lim[i0]) + 0.6
	var hi := 7.6
	var c1 := Color("1577e8") if not w._voodoo() else Color("5a1a8a")
	var c2 := Color("1d1f27")
	var pts: Array = []
	for k in 21:                                # a rounded gate: up, over, down
		var u := k / 20.0
		var a := PI * u
		pts.append(Vector3(-cos(a) * hw * minf(1.0, 0.55 + 0.6 * sin(a)) if absf(cos(a)) < 0.999 else -cos(a) * hw, hi * pow(sin(a), 0.42), 0))
	pts[0] = Vector3(-hw, -1.0, 0)
	pts[20] = Vector3(hw, -1.0, 0)
	for k in 20:
		w.rod(st, pts[k], pts[k + 1], 0.95, c1 if k % 4 < 2 else Color("f2f5f9").darkened(dim), 12)
		w.ball(st, Transform3D(Basis.IDENTITY, pts[k + 1]), 0.95, c1 if k % 4 < 2 else Color("f2f5f9").darkened(dim), 10, 7)
	w.rbox(st, w.at(0, hi - 1.9, 0), Vector3(hw * 1.25, 1.9, 0.5), c2, 0.2)
	w.box(gl, w.at(0, hi - 0.92, 0), Vector3(hw * 1.2, 0.09, 0.54), w._neon() * 0.62)
	w.box(gl, w.at(0, hi - 2.88, 0), Vector3(hw * 1.2, 0.09, 0.54), w._neon() * 0.62)
	var xf := _frame(i0)
	w._mesh(st, w._lit).transform = xf
	w._mesh(gl, w._glow).transform = xf
	w.word(w.tr(text), xf * w.at(0, hi - 1.9, 0.3), 1.5, Color.WHITE)
	# the lamps of the gate
	for k in 3 if lamps else 0:
		var m: StandardMaterial3D = w._glow.duplicate()
		m.vertex_color_use_as_albedo = false
		m.albedo_color = Color(0.16, 0.05, 0.05)
		var b: SurfaceTool = w.new_st()
		w.ball(b, Transform3D.IDENTITY, 0.33, Color.WHITE, 12, 8)
		var mi: MeshInstance3D = w._mesh(b, m)
		mi.transform = xf * w.at((k - 1) * 1.1, hi - 3.5, 0.2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.start_lamps.append(m)
	var ch: SurfaceTool = w.new_st()                  # a chequered band under the name
	for a in 28:
		for b in 2:
			var x := (a - 13.5) * hw * 1.2 / 28.0
			w.box(ch, w.at(x, hi - 3.12 - b * 0.3, 0), Vector3(hw * 1.2 / 28.0, 0.3, 0.3), Color("f4f4f4") if (a + b) % 2 == 0 else Color("16171c"))
	w._mesh(ch, w._lit).transform = xf
	for sx in [-1.0, 1.0]:                            # what it stands on
		var raft: SurfaceTool = w.new_st()
		w.rbox(raft, w.at(0, 0.1, 0), Vector3(3.4, 0.5, 4.2), Color("d8dde4").darkened(dim), 0.12)
		w.rbox(raft, w.at(0, -0.15, 0), Vector3(3.8, 0.4, 4.6), Color("20232b"), 0.12)
		w._mesh(raft, w._lit).transform = xf * w.at(sx * (hw + 0.2), 0, 0)

## A cloth banner over the water at each checkpoint.
func _checks() -> void:
	for k in tr.checks.size():
		var xf := _frame(int(tr.checks[k]))
		var hw: float = float(tr.lim[int(tr.checks[k])]) + 0.7
		var st: SurfaceTool = w.new_st()
		for sx in [-hw, hw]:
			w.rod(st, Vector3(sx, -2.5, 0), Vector3(sx, 7.2, 0), 0.16, Color("d9dee6").darkened(dim), 8)
			w.cyl(st, w.at(sx, -0.5, 0), 0.75, 0.75, 0.85, Color("ff7a14").darkened(dim), 12)
			w.ball(st, w.at(sx, 7.25, 0), 0.2, Color("ffc81e").darkened(dim), 8, 5)
		var cloth := Color("1766d8") if not w._voodoo() else Color("3a1470")
		var prev := Vector3.ZERO
		for q in 13:
			var u := q / 12.0
			var p := Vector3(lerpf(-hw, hw, u), 7.0 - 0.55 * sin(PI * u), 0.14 * sin(u * 14.0))
			if q > 0:
				w.quad(st, prev, p, p - Vector3(0, 1.35, 0), prev - Vector3(0, 1.35, 0), cloth.lightened(0.06 * (q % 2)).darkened(dim * 0.5), Vector3(0, 0.3, 1))
			prev = p
		w._mesh(st, w._lit).transform = xf
		w.word("%d / %d" % [k + 1, tr.checks.size()], xf * w.at(0, 5.85, 0.3), 0.95, Color.WHITE)

func _cabin(u: float, wall: Color, roof: Color, snowy: bool) -> void:
	var p := _near(u, 24.0)
	if p == Vector3.INF:
		return
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var c := wall.darkened(dim)
	for k in 9:                                   # round logs
		for sz in [-2.6, 2.6]:
			w.rod(st, Vector3(-3.7, 0.2 + k * 0.36, sz), Vector3(3.7, 0.2 + k * 0.36, sz), 0.2, c.darkened(0.07 * (k % 2)), 7)
		for sx in [-3.4, 3.4]:
			w.rod(st, Vector3(sx, 0.2 + k * 0.36, -2.9), Vector3(sx, 0.2 + k * 0.36, 2.9), 0.2, c.darkened(0.07 * (k % 2)), 7)
	for s in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.68), Vector3(0, 4.45, s * 1.75)), Vector3(8.4, 0.28 if not snowy else 0.5, 4.7), roof.darkened(dim))
		for k in 5:
			w.box(st, w.at(s * 3.4, 3.4 + k * 0.42, 0), Vector3(0.2, 0.44, 4.8 - k * 1.0), c.darkened(0.1))
	w.box(st, w.at(1.9, 5.3, -1.0), Vector3(0.8, 2.6, 0.8), Color("8a8078").darkened(dim))
	w.box(st, w.at(-0.9, 1.3, 2.82), Vector3(1.2, 2.3, 0.12), Color("4a2e1a").darkened(dim))
	for sx in [-2.5, 1.2]:
		w.box(gl if w.is_night() or snowy else st, w.at(sx, 1.8, 2.84), Vector3(1.0, 0.95, 0.08), Color("ffcf70") * (0.6 if w.is_night() or snowy else 0.9))
		w.box(st, w.at(sx, 1.8, 2.86), Vector3(0.07, 1.0, 0.1), Color("f0e6d0").darkened(dim))
		w.box(st, w.at(sx, 1.27, 2.9), Vector3(1.2, 0.1, 0.2), Color("f0e6d0").darkened(dim))
	var i := _closest(p)
	var c0: Vector3 = tr.pos[i]
	var xf := Transform3D(Basis.looking_at(-Vector3(c0.x - p.x, 0, c0.z - p.z).normalized(), Vector3.UP), p - Vector3(0, 0.2, 0))
	w._mesh(st, w._lit).transform = xf
	w._mesh(gl, w._glow).transform = xf

# ---------- the race's own things ----------

## A ramp that floats: a curved deck with arrows on it, on two long floats.
func _ramps() -> void:
	for r in tr.ramps:
		var st: SurfaceTool = w.new_st()
		var hw: float = r.w
		var len_: float = Tracks.RAMP_L
		var c1 := (Color("ff7a14") if not w._voodoo() else Color("8a3ad0")).darkened(dim * 0.6)
		var c2 := Color("f4f6f8").darkened(dim * 0.6)
		var dark := Color("23262e")
		var steps := 16
		var top := func(u: float) -> float: return Tracks.ramp_h(float(r.h), u)
		for k in steps:
			var u0 := len_ * k / steps
			var u1 := len_ * (k + 1) / steps
			var y0: float = top.call(u0)
			var y1: float = top.call(u1)
			var n := Vector3(0, u1 - u0, y1 - y0).normalized()
			var cols := 10
			for q in cols:
				var x0 := lerpf(-hw, hw, float(q) / cols)
				var x1 := lerpf(-hw, hw, float(q + 1) / cols)
				var arrow := fposmod(u0 * 0.55 + absf(x0 + x1) * 0.5 * 0.62, 3.0) < 1.35
				w.quad(st, Vector3(x0, y0, -u0), Vector3(x1, y0, -u0), Vector3(x1, y1, -u1), Vector3(x0, y1, -u1), c1 if arrow else c2, n)
			for sx in [-hw, hw]:
				w.quad(st, Vector3(sx, y0, -u0), Vector3(sx, y1, -u1), Vector3(sx, y1 - 0.35, -u1), Vector3(sx, y0 - 0.35, -u0), dark, Vector3(signf(sx), 0, 0))
				if k % 3 == 1:
					w.rod(st, Vector3(sx * 0.94, -0.3, -u1), Vector3(sx * 0.94, y1 - 0.1, -u1), 0.07, Color("9aa2ad").darkened(dim), 6)
		var ht: float = top.call(len_)
		w.quad(st, Vector3(-hw, ht, -len_), Vector3(hw, ht, -len_), Vector3(hw, ht - 0.4, -len_), Vector3(-hw, ht - 0.4, -len_), Color("ffcc14").darkened(dim), Vector3(0, 0, -1))
		for sx in [-hw * 0.8, hw * 0.8]:
			w.rod(st, Vector3(sx, -0.05, -0.8), Vector3(sx, -0.05, -len_ + 0.3), 0.42, Color("2a6fd0").darkened(dim), 10)
			w.rod(st, Vector3(sx, ht, -len_ + 0.1), Vector3(sx, ht + 1.9, -len_ + 0.1), 0.04, Color("dfe4ea").darkened(dim), 5)
			w.quad(st, Vector3(sx, ht + 1.9, -len_ + 0.1), Vector3(sx + 0.9, ht + 1.65, -len_ + 0.1), Vector3(sx + 0.9, ht + 1.3, -len_ + 0.1), Vector3(sx, ht + 1.2, -len_ + 0.1), Color("ffcc14").darkened(dim * 0.5), Vector3(0, 0.2, 1))
		var td: Vector2 = r.dir
		var p: Vector2 = r.pos
		w._mesh(st, w._lit).transform = Transform3D(Basis.looking_at(Vector3(td.x, 0, td.y), Vector3.UP), Vector3(p.x, float(r.y), p.y))

## What stands in the way: rocks, piles, floes, dead trees, big buoys.
func _rocks() -> void:
	for r in tr.rocks:
		var p: Vector2 = r.pos
		var big: float = r.r
		var y: float = r.y
		var sd := int(r.i)
		var st: SurfaceTool = w.new_st()
		var at_ := Vector3(p.x, y, p.y)
		match r.kind:
			Tracks.ROCK:
				var a: Color = (w.pal.rock1 as Color).darkened(dim)
				var b: Color = (w.pal.rock2 as Color).darkened(dim)
				var mesh := Plants.rock(5 + sd % 9, big * 2.3, a, b, 1.25)
				var m: ShaderMaterial = w._stone_mat
				w._place(mesh, null, [Transform3D(Basis(Vector3.UP, sd * 1.7), at_ - Vector3(0, big * 0.5, 0)), Transform3D(Basis(Vector3.UP, sd * 0.7).scaled(Vector3.ONE * 0.45), at_ + Vector3(big * 0.8, -big * 0.35, big * 0.5))], m)
			Tracks.FLOE:
				var r2 := RandomNumberGenerator.new()
				r2.seed = sd
				var pts: Array = []
				for k in 9:
					var a := TAU * k / 9.0
					pts.append(Vector3(cos(a), 0, sin(a)) * big * r2.randf_range(0.92, 1.12))
				for k in 9:
					var a: Vector3 = pts[k]
					var b: Vector3 = pts[(k + 1) % 9]
					var up := Vector3(0, 0.55, 0)
					w.quad(st, Vector3.ZERO + up * 1.1, a * 0.94 + up, b * 0.94 + up, Vector3.ZERO + up * 1.1, Color("f4faff").darkened(dim), Vector3.UP)
					w.quad(st, a * 0.94 + up, b * 0.94 + up, b * 1.04 - up, a * 1.04 - up, Color("7fc4e0").darkened(dim), (a + b).normalized())
				for k in 3:
					w.ball(st, Transform3D(Basis.from_euler(Vector3(k, k * 2, 0)) * Basis.from_scale(Vector3(1, 0.7, 1.2)), Vector3(r2.randf_range(-0.4, 0.4), 0.3, r2.randf_range(-0.4, 0.4)) * big), big * 0.32, Color("dff1fb").darkened(dim), 5, 3)
				w._mesh(st, w.sea.float_material(0.7, 0.4)).transform = Transform3D(Basis.IDENTITY, at_)
			Tracks.POST:
				if night or tr.theme == "ocean":              # concrete, striped
					w.cyl(st, w.at(0, -3.0, 0), big, big * 0.94, 6.2, Color("8f96a0").darkened(dim), 14)
					for k in 3:
						w.cyl(st, w.at(0, 0.7 + k * 0.85, 0), big * 1.02, big * 1.0, 0.42, Color("ffcc14").darkened(dim * 0.6), 14)
				else:                                         # three piles bound together
					for k in 3:
						var a := TAU * k / 3.0
						var o := Vector3(cos(a), 0, sin(a)) * big * 0.5
						w.rod(st, o * 1.3 + Vector3(0, -3, 0), o * 0.7 + Vector3(0, 3.0 + 0.4 * k, 0), big * 0.42, Color("6a4a30").darkened(dim + 0.05 * k), 9, big * 0.38)
					w.cyl(st, w.at(0, 1.9, 0), big * 0.9, big * 0.88, 0.35, Color("2a2a2e"), 12)
					w.cyl(st, w.at(0, 0.9, 0), big * 0.98, big * 0.96, 0.4, Color("f2f2ee").darkened(dim), 12)
				w._mesh(st, w._lit).transform = Transform3D(Basis.IDENTITY, at_)
			Tracks.STUMP:
				var bark := Color("6a5a44").darkened(dim)
				w.rod(st, Vector3(0, -2, 0), Vector3(0.2, 1.4, 0.1), big * 0.95, bark, 11, big * 0.5)
				w.rod(st, Vector3(0.2, 1.4, 0.1), Vector3(0.5, 5.4, 0.3), big * 0.5, bark, 9, big * 0.26)
				for k in 6:
					var a := TAU * k / 6.0
					w.rod(st, Vector3(cos(a) * big * 1.15, -1.0, sin(a) * big * 1.15), Vector3(cos(a) * big * 0.35, 1.3, sin(a) * big * 0.35), big * 0.3, bark.darkened(0.1), 6, big * 0.12)
				for k in 4:
					var a := k * 1.9
					var o := Vector3(0.3, 2.6 + k * 0.75, 0.2)
					var e := o + Vector3(cos(a) * 1.7, 0.7, sin(a) * 1.7)
					w.rod(st, o, e, big * 0.13, bark, 5, 0.03)
					w.quad(st, o.lerp(e, 0.4), e, e - Vector3(0, 1.1, 0), o.lerp(e, 0.6) - Vector3(0, 0.8, 0), Color("8a9a68").darkened(dim + 0.05 * k), Vector3(0, 0.4, 1))
				w._mesh(st, w._lit).transform = Transform3D(Basis(Vector3.UP, sd * 1.0), at_)
			_:
				var c := Color("ff6a14") if not w._voodoo() else Color("39ff14")
				w.cyl(st, w.at(0, -0.4, 0), big * 0.95, big * 0.95, 1.1, c, 18)
				w.cyl(st, w.at(0, 0.7, 0), big * 0.95, 0.12, 1.7, c, 18)
				w.cyl(st, w.at(0, 1.15, 0), big * 0.62, big * 0.42, 0.42, Color("f6f6f6"), 18)
				w._mesh(st, w.sea.float_material(1.0, 0.4)).transform = Transform3D(Basis.IDENTITY, at_)

func _whirls() -> void:
	if tr.whirls.is_empty():
		return
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(WHIRL)
	m.set_shader_parameter("ripple", Fx.art("water"))
	m.set_shader_parameter("deep", (w.pal.deep as Color).darkened(0.35))
	m.set_shader_parameter("foam", Color(0.92, 0.97, 1.0) if not night else Color(0.5, 0.58, 0.74))
	for r in tr.whirls:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * float(r.r) * 2.6
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(r.pos.x, float(r.y) + 0.28, r.pos.y)
		mi.sorting_offset = -30.0
		w._root.add_child(mi)

## The nitro floats in a ring one drives through.
func _cans() -> void:
	var st: SurfaceTool = w.new_st()
	var gl := Color("2fd8ff") if not w._voodoo() else Color("39ff14")
	w.ring(st, w.at(0, 0.12, 0), 1.0, 0.26, Color("f6f8fa"), 20, 8)
	for k in 4:
		var a := TAU * k / 4.0
		w.box(st, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0.12, sin(a))), Vector3(0.56, 0.54, 0.5), gl)
	w.cyl(st, w.at(0, 0.25, 0), 0.34, 0.34, 1.0, gl, 14)
	w.ball(st, w.at(0, 1.25, 0), 0.34, gl.lightened(0.15), 14, 8)
	w.cyl(st, w.at(0, 1.5, 0), 0.11, 0.11, 0.22, Color("dfe4ea"), 8)
	w.cyl(st, w.at(0, 0.62, 0), 0.355, 0.355, 0.34, Color("ffffff"), 14)
	var mesh: ArrayMesh = Fx.sunny(st.commit())
	w.can_nodes.clear()
	for c in tr.nitro:
		var at_ := Tracks.at(tr, float(c.i), float(c.d))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = w.sea.float_material(1.0, 0.45)
		mi.position = at_
		mi.extra_cull_margin = 3.0
		w._root.add_child(mi)
		w.can_nodes.append(mi)

## Orange buoys along the inside of the bends, arrow boards on the outside of the hard ones.
func _bends() -> void:
	var small: SurfaceTool = w.new_st()
	var c := Color("ff6a14") if not w._voodoo() else Color("39ff14")
	w.ball(small, w.at(0, 0.18, 0), 0.52, c, 12, 8)
	w.cyl(small, w.at(0, 0.1, 0), 0.535, 0.535, 0.2, Color("f6f6f6"), 12)
	w.cyl(small, w.at(0, 0.6, 0), 0.1, 0.06, 0.35, Color("22242b"), 7)
	var balls: Array = []
	var boards: Array = [[], []]
	var i := 24
	var n: int = tr.n
	while i < (int(tr.fin) if tr.way else n - 20):
		var bend: float = tr.curv[i]
		if absf(bend) > 1.0 / 90.0:
			var s := signf(bend)
			balls.append(Transform3D(Basis.IDENTITY, Tracks.at(tr, i, s * float(tr.hw[i]))))
			if absf(bend) > 1.0 / 62.0 and i % 3 == 0:
				var free_ := true
				for r in tr.ramps:
					free_ = free_ and absi(int(r.i) - i) > 16
				if free_:
					var xf := _frame(i, -s * (float(tr.lim[i]) - 0.4))
					xf.basis = xf.basis * Basis(Vector3.UP, s * 0.9)
					boards[0 if s > 0.0 else 1].append(xf)
			i += 11
		else:
			i += 5
	w._place(small, null, balls, w.sea.float_material())
	for side in 2:
		var st: SurfaceTool = w.new_st()
		var dir := 1.0 if side == 0 else -1.0
		w.rbox(st, w.at(0, 0.05, 0), Vector3(3.0, 0.5, 1.1), Color("20232b"), 0.12)
		w.box(st, w.at(0, 1.35, 0), Vector3(2.9, 1.5, 0.12), Color("ffcc14").darkened(dim * 0.7))
		for k in 3:
			for h in [1.0, -1.0]:
				w.box(st, Transform3D(Basis(Vector3.BACK, dir * h * -0.72), Vector3((k - 1) * 0.92, 1.35 + h * 0.27, 0.08)), Vector3(0.80, 0.22, 0.05), Color("16171c"))
		w._place(st, null, boards[side], w.sea.float_material(0.9, 0.2))

# ---------- the people who watch ----------

## On the shore where there is one; from anchored boats where there is only water.
func _watchers() -> void:
	var groups: Array = [[], [], []]
	var afloat: Array = [[], [], []]
	var n: int = tr.n
	var spots: Array = []
	for i in range(-40, 48, 8):
		spots.append(posmod(i, n))
	for r in tr.ramps:
		for k in [8, 18, 28, 38]:
			spots.append(posmod(int(r.i) + k, n))
	for i in n:
		if absf(tr.curv[i]) > 1.0 / 55.0 and i % 17 == 0:
			spots.append(i)
	if tr.way:
		for i in range(-24, 30, 8):
			spots.append(int(tr.fin) + i)
	for i in spots:
		for s in [-1.0, 1.0]:
			if rng.randf() > 0.6 * many + 0.12:
				continue
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var there := false
			for off in [3.2, 6.0, 9.5] if not tr.walls else [3.0]:
				var x: float = c.x + rt.x * s * (float(tr.lim[i]) + off)
				var z: float = c.z + rt.y * s * (float(tr.lim[i]) + off)
				var h: float = l.height(x, z) - l._read(l.lv, x, z)
				if l.away(x, z) > float(tr.limit) + 1.8 and l.slope(x, z) < 0.6 and h > 0.45 and h < 5.0:
					var to := Vector3(c.x - x, 0, c.z - z).normalized()
					var y: float = l.height(x, z) - 0.06 if not tr.walls else c.y + l.QUAY + 0.02
					groups[rng.randi() % 3].append(Transform3D(Basis.looking_at(-to, Vector3.UP), Vector3(x, y, z)))
					there = true
					break
			if there or not l.lay.open or i % 2 == 1:
				continue
			var off2 := float(tr.lim[i]) + rng.randf_range(6.0, 9.5)
			var x2: float = c.x + rt.x * s * off2
			var z2: float = c.z + rt.y * s * off2
			if l.away(x2, z2) > float(tr.limit) + 5.0 and l.height(x2, z2) < c.y - 1.0:
				var td: Vector2 = tr.dir[i]
				afloat[rng.randi() % 3].append(Transform3D(Basis.looking_at(Vector3(td.x, 0, td.y), Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(x2, c.y, z2)))
	for g in 3:
		var pair: Array = Fx.keep("fans|%d|%.2f" % [g, dim], Fx._people.bind(w, 4 + g, 91 + g, dim, false))
		w._place(pair[0], null, groups[g], Fx._cheer(w), pair[1])
		if not afloat[g].is_empty():
			var both: Array = Fx.keep("cruiser|%d|%.2f" % [g, dim], _cruiser.bind(g))
			w._place(both[0], null, _spread(afloat[g], 13.0), w.sea.float_material(0.8, 0.3), both[1])

## Only those that keep their distance from each other.
func _spread(xfs: Array, least: float) -> Array:
	var out: Array = []
	for x in xfs:
		if out.all(func(q): return (q as Transform3D).origin.distance_to(x.origin) > least):
			out.append(x)
	return out

## Somebody's own boat with people on it: a launch with a cabin, a little sailing boat, an open boat.
func _cruiser(kind: int) -> Array:
	var got: Array = []
	for fine in [true, false]:
		var st: SurfaceTool = w.new_st()
		var far: SurfaceTool = w.new_st()
		var r2 := RandomNumberGenerator.new()
		r2.seed = 40 + kind
		var col: Color = [Color("f4f6f8"), Color("e9ecef"), Color("2f7fd0")][kind].darkened(dim)
		var trim: Color = [Color("1b4f9a"), Color("c8362a"), Color("f4f6f8")][kind].darkened(dim)
		var secs := Boats.sections({"z0": 3.4, "z1": -3.9, "beam": 1.35, "keel": -0.5, "chine": -0.2, "side": 0.75, "sheer": 0.4, "rise": 0.9, "fine": 0.7, "pit": [-0.4, 2.6, 0.95, 0.25]}, 11 if fine else 6)
		Boats.loft(st, secs, func(k: int, _i: int) -> Color: return trim if k in [0, 4] else (col if k < 6 else Color("b98a58").darkened(dim)), Vector3.ZERO, col.darkened(0.1))
		if kind == 0:
			w.rbox(st, w.at(0, 1.55, 0.1), Vector3(1.8, 1.1, 1.8), col, 0.15)
			w.box(st, w.at(0, 1.7, -0.81), Vector3(1.5, 0.5, 0.06), Color("20364a"))
			for sx in [-0.91, 0.91]:
				w.box(st, w.at(sx, 1.7, 0.1), Vector3(0.05, 0.45, 1.2), Color("20364a"))
			w.box(st, w.at(0, 2.16, 0.1), Vector3(2.1, 0.08, 2.2), trim)
		elif kind == 1:
			w.rod(st, Vector3(0, 0.5, -0.8), Vector3(0, 8.2, -0.7), 0.06, Color("c8ccd2").darkened(dim), 6)
			w.rod(st, Vector3(0, 1.7, -0.7), Vector3(0, 1.7, 2.9), 0.05, Color("c8ccd2").darkened(dim), 6)
			for k in 6:
				var a := k / 6.0
				var b := (k + 1) / 6.0
				w.quad(st, Vector3(0.18 * sin(a * PI), 1.8 + 6.2 * a, -0.65), Vector3(0.18 * sin(b * PI), 1.8 + 6.2 * b, -0.65), Vector3(0.45 * sin(b * PI), 1.8 + 6.2 * b, -0.65 + 3.4 * (1.0 - b)), Vector3(0.45 * sin(a * PI), 1.8 + 6.2 * a, -0.65 + 3.4 * (1.0 - a)), Color("fdfcf6").darkened(dim + (0.0 if k != 4 else 0.12)), Vector3(1, 0.2, 0))
			w.quad(st, Vector3(0, 7.2, -0.75), Vector3(0, 1.2, -3.6), Vector3(0.25, 1.5, -1.0), Vector3(0, 7.2, -0.75), Color("f0f3f6").darkened(dim), Vector3(1, 0.2, 0))
		else:
			for k in 2:
				w.rbox(st, w.at(0, 0.6, 0.2 + k * 1.2), Vector3(1.8, 0.14, 0.4), Color("c89a62").darkened(dim), 0.04)
		for k in 3:
			Fx.person(w, st, far, Vector3([-0.5, 0.5, 0.0][k], 0.3, [1.6, 1.9, 1.0 if kind != 0 else 2.4][k]), r2, dim)
		got.append(Fx.sunny(st.commit()))
	return got

# ---------- the countries ----------

func _reeds(count: int, col: Color, h: float = 1.5) -> void:
	for k in 2:
		w._place(Plants.grass(51 + k, h, 1.1, [10, 16, 22][w.quality], col.darkened(dim), Color("7a5230").darkened(dim) if k == 0 else null), null, _spots(count / 2, 0.0, 9.0, 0.7, 1.3, 1.2, {"sink": 0.1, "dry": -0.55}), w._leaf_mat)

func _lake() -> void:
	var bark := Color("6a4a32")
	_grow(_firs(Color("2f7440"), bark, 11.0, 2.7), 2, 620, 5.0, 100.0, 0.7, 1.5, 0.9, {"shade": true, "dry": 1.0})
	_grow(_firs(Color("235c3a"), bark, 15.0, 3.1), 2, 260, 9.0, 110.0, 0.8, 1.4, 0.9, {"dry": 1.6})
	_grow(_trees(Color("86b53c"), Color("d9d4c8"), 8.5, true), 1, 130, 3.0, 60.0, 0.8, 1.3, 0.6)
	_grow(_trees(Color("5f9a36"), bark, 8.5), 1, 130, 4.0, 60.0, 0.8, 1.4, 0.6)
	_grow(_shrubs(Color("4f9a3a"), 1.3), 2, 300, 2.0, 40.0, 0.6, 1.4, 0.8)
	_meadow(1500, 0.42, Color("6fa03a"), [Color("f4f0e0"), Color("ffd23f"), Color("b48ae0")], 30.0)
	_reeds(700, Color("7a9a42"))
	_stones(3, 1.6, 260, 1.0, 40.0, 0.3, 2.2, 1.4)
	_cabin(0.30, Color("7a4e2c"), Color("8a3a2a"), false)
	_cabin(0.72, Color("6a4830"), Color("3f5a4a"), false)
	_jetties(5, Color("8a6a48"))

func _lagoon() -> void:
	var trunk := Color("9a7a56")
	for h in [8.5, 11.0]:
		_grow(func(sd: int, full: float) -> ArrayMesh: return Plants.palm(sd, h, Color("4fae3a"), trunk, full), 2, 260, 5.0, 100.0, 0.75, 1.3, 0.7, {"shade": true, "dry": 0.8})
	_grow(func(sd: int, full: float) -> ArrayMesh: return Plants.broad(sd, 1.7, Color("3f9a3c"), full), 2, 300, 7.0, 90.0, 0.7, 1.4, 0.8, {"dry": 1.3})
	_grow(_shrubs(Color("58a83c"), 1.4), 2, 220, 7.0, 90.0, 0.6, 1.4, 0.8, {"dry": 1.3})
	_meadow(700, 0.45, Color("86b84a"), [Color("ff6fa0"), Color("ffd23f")], 60.0)
	_stones(2, 1.5, 170, 1.0, 60.0, 0.3, 2.0, 1.4)
	_huts(9)
	_jetties(6, Color("b08a5c"))

func _canyon() -> void:
	_put(["Cactus_1"], 4.2, 150, 6.0, 90.0, 0.6, 1.4, 0.5, Color("5f9a45"), {"dry": 4.0})
	_stones(3, 2.6, 420, 0.5, 70.0, 0.25, 2.4, 0.75)
	_stones(2, 0.6, 500, 0.2, 5.0, 0.4, 1.8, 1.1, 0.6)
	_grow(_shrubs(Color("8a9a4a"), 1.0), 1, 260, 1.0, 70.0, 0.5, 1.3, 1.0)
	_reeds(420, Color("a0a050"), 1.2)
	for k in 3:
		var r1: Color = (w.pal.rock1 as Color).darkened(dim + 0.06)
		var r2c: Color = (w.pal.rock2 as Color).darkened(dim)
		var big := 5.0 + k * 1.6
		var rings := [[-6.0, big * 1.5, r2c], [2.0, big * 1.25, r1], [7.0, big * 1.0, r1.lightened(0.14)], [9.0, big * 0.92, r2c], [15.0, big * 0.78, r1], [21.0, big * 0.7, r1.lightened(0.12)], [23.5, big * 0.66, r2c], [26.0 + k * 5.0, big * 0.82, r1.lightened(0.05)], [28.0 + k * 5.0, big * 0.76, r1.lightened(0.2)]]
		w._place(_lathe(rings, 15, 7 + k), null, _spots(7, 26.0, 75.0, 0.7, 1.3, 9.0, {"close": false, "sink": 1.0, "dry": 3.0}), w._stone_mat, _lathe(rings, 8, 7 + k), 2)
	for u in [0.3, 0.66]:
		_arch(u, false)

func _bayou() -> void:
	var bark := Color("7a6a54")
	_grow(func(sd: int, full: float) -> ArrayMesh: return Plants.giant(sd, 17.0, Color("5a7a34"), bark, full), 2, 230, 3.0, 85.0, 0.7, 1.25, 2.0, {"shade": true, "dry": -1.2})
	_put(["Willow_2"], 9.5, 210, 2.0, 60.0, 0.7, 1.3, 1.2, Color("7a9440"), {"dry": 0.0})
	_grow(_shrubs(Color("5f7f34"), 1.5), 2, 420, 0.4, 40.0, 0.6, 1.5, 1.2, {"dry": 0.1})
	_grow(_ferns(Color("6f9a3c"), 0.9), 2, 420, 0.2, 26.0, 0.6, 1.4, 1.2, {"dry": 0.1})
	_reeds(1500, Color("8a9a48"), 1.7)
	_put(["TreeStump"], 1.1, 90, 0.4, 20.0, 0.8, 1.5, 1.0, null, {"dry": -0.4})
	_shacks(7)
	_gators(10)

func _fjord() -> void:
	var bark := Color("5a4638")
	_grow(_firs(Color("2f5f4a"), bark, 11.0, 2.6, 0.75), 2, 520, 3.0, 90.0, 0.7, 1.5, 1.3, {"shade": true, "dry": 1.2})
	_grow(_firs(Color("28503f"), bark, 14.0, 3.0, 0.6), 2, 220, 6.0, 100.0, 0.8, 1.4, 1.3, {"dry": 2.0})
	_stones(3, 2.8, 420, 0.0, 60.0, 0.3, 2.4, 1.0)
	_stones(2, 0.8, 420, 0.0, 6.0, 0.4, 1.8, 1.2, 0.6)
	_cabin(0.34, Color("8a2f24"), Color("e8f0f9"), true)
	_cabin(0.6, Color("9a5a2a"), Color("e8f0f9"), true)
	# loose ice against both shores
	var r2 := RandomNumberGenerator.new()
	r2.seed = int(tr.index)
	for k in 3:
		var st: SurfaceTool = w.new_st()
		var pts: Array = []
		for q in 7:
			var a := TAU * q / 7.0
			pts.append(Vector3(cos(a), 0, sin(a)) * r2.randf_range(0.8, 1.2) * (1.1 + 0.5 * k))
		for q in 7:
			var a: Vector3 = pts[q]
			var b: Vector3 = pts[(q + 1) % 7]
			var up := Vector3(0, 0.22 + 0.1 * k, 0)
			w.quad(st, up, a + up, b + up, up, Color("f2f9ff").darkened(dim), Vector3.UP)
			w.quad(st, a + up, b + up, b * 1.05 - up, a * 1.05 - up, Color("86c4de").darkened(dim), (a + b).normalized())
		var xfs: Array = []
		var i := 10 + k * 5
		while i < int(tr.n) - 10:
			var s := -1.0 if r2.randf() < 0.5 else 1.0
			xfs.append(Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3.ONE * r2.randf_range(0.6, 1.3)), Tracks.at(tr, i, s * (float(tr.lim[i]) + r2.randf_range(-0.6, 1.4)))))
			i += r2.randi_range(7, 22)
		w._place(st, null, xfs, w.sea.float_material(0.8, 0.4))
	_arch(0.5, true)

func _ocean() -> void:
	_stones(3, 7.0, 90, 14.0, 90.0, 0.6, 2.0, 9.0, 1.5)
	_stones(3, 2.4, 260, 6.0, 80.0, 0.3, 2.2, 9.0)
	_grow(_shrubs(Color("5f8a3c"), 1.3), 2, 260, 14.0, 100.0, 0.6, 1.4, 1.2, {"dry": 4.0})
	_meadow(900, 0.5, Color("86a04c"), [Color("f4f0e0")], 90.0)
	_lighthouse(0.12)
	if tr.id == "oilrig":
		for u in [0.2, 0.46, 0.78]:
			_rig(u)
	else:
		_rig(0.55)
	_ships()

func _neon() -> void:
	_town(true)
	_bridges([0.22, 0.52, 0.8])
	_cranes()

func _canal() -> void:
	_town(false)
	_bridges([0.12, 0.26, 0.4, 0.55, 0.68, 0.8, 0.92] if tr.id == "bridges" else [0.2, 0.47, 0.8])
	_grow(_trees(Color("6f9a3c"), Color("6a4a32"), 6.0), 1, 70, 4.5, 8.0, 0.8, 1.2, 9.0, {"dry": 0.5, "close": false})
	_lampposts()

# ---------- what people have built ----------

## Is a box of ground (half sizes hx along the course, hz away from it) free of water?
func _firm(c: Vector3, along: Vector2, out: Vector2, hx: float, hz: float, room: float) -> bool:
	for q in [[-1, -1], [1, -1], [1, 1], [-1, 1], [0, 1], [0, -1]]:
		var x: float = c.x + along.x * hx * q[0] + out.x * hz * q[1]
		var z: float = c.z + along.y * hx * q[0] + out.y * hz * q[1]
		if not l.inside(x, z) or l.away(x, z) < float(tr.limit) + room:
			return false
	return true

## Houses along the quays, a second and third row behind them; by night towers.
func _town(tall: bool) -> void:
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(HOUSE)
	m.set_shader_parameter("detail", Fx.art("ground"))
	m.set_shader_parameter("night", 1.0 if night else 0.0)
	m.set_shader_parameter("modern", 1.0 if tall else 0.0)
	m.set_shader_parameter("dim", 0.0 if not w._voodoo() else 0.25)
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	var arr := bx.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k] += Vector3(0, 0.5, 0)
	arr[Mesh.ARRAY_VERTEX] = v
	var unit := ArrayMesh.new()
	unit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var roof: SurfaceTool = w.new_st()                        # a roof with four slopes and an eave
	var tile := Color("b4583a").darkened(dim)
	for q in [[Vector3(-0.54, 0, 0.54), Vector3(0.54, 0, 0.54), Vector3(0.25, 1, 0.0), Vector3(-0.25, 1, 0.0), Vector3(0, 0.6, 1)], [Vector3(0.54, 0, -0.54), Vector3(-0.54, 0, -0.54), Vector3(-0.25, 1, 0.0), Vector3(0.25, 1, 0.0), Vector3(0, 0.6, -1)],
			[Vector3(0.54, 0, 0.54), Vector3(0.54, 0, -0.54), Vector3(0.25, 1, 0.0), Vector3(0.25, 1, 0.0), Vector3(1, 0.6, 0)], [Vector3(-0.54, 0, -0.54), Vector3(-0.54, 0, 0.54), Vector3(-0.25, 1, 0.0), Vector3(-0.25, 1, 0.0), Vector3(-1, 0.6, 0)]]:
		w.quad(roof, q[0], q[1], q[2], q[3], tile, (q[4] as Vector3).normalized())
	w.box(roof, w.at(0.22, 0.75, 0.12), Vector3(0.09, 0.8, 0.09), Color("8a5a44").darkened(dim))
	var xfs: Array = []
	var tops: Array = []
	var n: int = tr.n
	var rows := [[9.0, 0], [24.0, 1], [40.0, 2]] if w.quality > 0 else [[9.0, 0], [24.0, 1]]
	for row in rows:
		for side in [-1.0, 1.0]:
			var i := 4 + int(row[1]) * 5
			while i < n - 4:
				var wide := rng.randf_range(8.0, 13.0) if not tall else rng.randf_range(12.0, 20.0)
				var deep := rng.randf_range(9.0, 12.0) if not tall else rng.randf_range(11.0, 15.0)
				var j := posmod(i + int(wide / 2.0), n)
				var rt: Vector2 = tr.right[j] * side
				var c: Vector3 = tr.pos[j]
				var off: float = float(tr.lim[j]) + float(row[0]) + deep / 2.0
				var p := Vector3(c.x + rt.x * off, c.y + l.QUAY - 0.3, c.z + rt.y * off)
				var skip := rng.randf() < (0.10 if int(row[1]) == 0 else 0.2)
				if not skip and _firm(p, tr.dir[j], rt, wide / 2.0, deep / 2.0, 7.0):
					var near_it := false
					for q in xfs:
						if Vector2(q.origin.x - p.x, q.origin.z - p.z).length() < (wide + deep) * 0.44:
							near_it = true
							break
					if not near_it:
						var high := rng.randf_range(7.5, 14.0) + 2.0 * int(row[1]) if not tall else rng.randf_range(10.0, 26.0) + 24.0 * int(row[1]) * rng.randf()
						var b := Basis.looking_at(Vector3(rt.x, 0, rt.y), Vector3.UP)
						xfs.append(Transform3D(b.scaled_local(Vector3(wide - 0.4, high, deep)), p))
						tops.append(Transform3D(b.scaled_local(Vector3(wide - 0.4, rng.randf_range(2.0, 3.4), deep)), p + Vector3(0, high, 0)))
				i += int(wide) + (1 if not tall else 3)
	w._place(unit, null, xfs, m)
	if not tall:
		w._place(roof, null, tops)
		_awnings(xfs)
	else:
		_signs(xfs)
	# far off the town goes on
	var ring: Array = []
	for k in 70 if w.quality > 0 else 40:
		var a := TAU * k / (70.0 if w.quality > 0 else 40.0) + rng.randf() * 0.05
		var r: float = float(l.span) + rng.randf_range(125.0, 230.0)
		var high := rng.randf_range(12.0, 26.0) if not tall else rng.randf_range(35.0, 130.0)
		ring.append(Transform3D(Basis(Vector3.UP, -a + rng.randf_range(-0.2, 0.2)).scaled_local(Vector3(rng.randf_range(16, 30), high, rng.randf_range(18, 34))), Vector3(l.mid.x + cos(a) * r, 0, l.mid.y + sin(a) * r)))
	w._place(unit, null, ring, m)
	if not tall:
		w._place(roof, null, ring.map(func(q: Transform3D): return Transform3D(q.basis * Basis.from_scale(Vector3(1, 5.0 / q.basis.y.length(), 1)), q.origin + Vector3(0, q.basis.y.length(), 0))))
		_dome()

func _awnings(houses: Array) -> void:
	for k in 3:
		var st: SurfaceTool = w.new_st()
		var c: Color = [Color("c8362a"), Color("2f7f5a"), Color("2a5fa8")][k].darkened(dim)
		for q in 8:
			var x0 := -2.4 + q * 0.6
			w.quad(st, Vector3(x0, 3.1, 0), Vector3(x0 + 0.6, 3.1, 0), Vector3(x0 + 0.6, 2.4, 1.6), Vector3(x0, 2.4, 1.6), c if q % 2 == 0 else Color("f4f0e6").darkened(dim), Vector3(0, 0.8, 0.5))
		for q in 3:                                            # tables under it
			w.cyl(st, w.at(-1.6 + q * 1.6, 0.0, 1.6), 0.04, 0.04, 0.75, Color("3a3a40"), 5)
			w.cyl(st, w.at(-1.6 + q * 1.6, 0.75, 1.6), 0.42, 0.42, 0.05, Color("f0ece0").darkened(dim), 10)
		var xfs: Array = []
		for i in houses.size():
			if i % 6 == k * 2:
				var h: Transform3D = houses[i]
				var b := h.basis.orthonormalized()
				xfs.append(Transform3D(b.rotated(Vector3.UP, 0.0), h.origin + b.z * h.basis.z.length() * 0.5 + Vector3(0, 0.36, 0)))
		w._place(st, null, xfs)

## Neon: outlines of roofs, tall signs, all in light.
func _signs(houses: Array) -> void:
	var tints := [Color("ff2f8f"), Color("21d4ff"), Color("ffb020"), Color("8a4dff")] if not w._voodoo() else [Color("39ff14"), Color("b45cff"), Color("39ff14"), Color("ff4dd8")]
	for k in 4:
		var c: Color = tints[k]
		var a: SurfaceTool = w.new_st()
		for e in [[0, 0.5, 1.0, 0.0], [0, -0.5, 1.0, 0.0], [0.5, 0, 0.0, 1.0], [-0.5, 0, 0.0, 1.0]]:       # round the top of a tower
			w.box(a, w.at(e[0], 1.0, e[1]), Vector3(0.012 + e[2], 0.012, 0.012 + e[3]), c)
		var b: SurfaceTool = w.new_st()
		w.box(b, w.at(0, 0, 0), Vector3(1.9, 8.4, 0.2), Color("10131f"))
		for q in 5:
			w.box(b, w.at(0, 3.2 - q * 1.6, 0.14), Vector3(1.2 - 0.5 * (q % 2), 0.55, 0.08), c)
		for sx in [-0.95, 0.95]:
			w.box(b, w.at(sx, 0, 0.12), Vector3(0.09, 8.4, 0.09), tints[(k + 1) % 4])
		var tops: Array = []
		var walls: Array = []
		for i in houses.size():
			var h: Transform3D = houses[i]
			if i % 4 == k:
				tops.append(h)
			if i % 5 == k and h.basis.y.length() > 13.0:
				var o := h.basis.orthonormalized()
				walls.append(Transform3D(o, h.origin + o.z * (h.basis.z.length() * 0.5 + 0.15) + o.x * h.basis.x.length() * 0.3 + Vector3(0, 8.0, 0)))
		w._place(null, a, tops)
		w._place(null, b, walls)

func _dome() -> void:
	var st: SurfaceTool = w.new_st()
	var stone := Color("d8c8a4").darkened(dim)
	w.cyl(st, w.at(0, 0, 0), 11.0, 11.0, 17.0, stone, 24)
	for k in 12:
		var a := TAU * k / 12.0
		w.cyl(st, w.at(cos(a) * 11.6, 0, sin(a) * 11.6), 0.7, 0.6, 16.0, stone.lightened(0.15), 8)
	w.cyl(st, w.at(0, 17, 0), 12.6, 12.2, 1.4, stone.lightened(0.1), 24)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 1.15, 1)), Vector3(0, 18.2, 0)), 10.6, Color("5a9a86").darkened(dim), 24, 14)
	w.cyl(st, w.at(0, 30.0, 0), 1.6, 1.4, 4.0, stone, 10)
	w.cyl(st, w.at(0, 34.0, 0), 1.7, 0.0, 3.6, Color("5a9a86").darkened(dim), 10)
	var bell: SurfaceTool = w.new_st()
	w.box(bell, w.at(0, 16, 0), Vector3(7, 32, 7), Color("b8683e").darkened(dim))
	w.box(bell, w.at(0, 35, 0), Vector3(7.6, 6, 7.6), stone.lightened(0.1))
	w.cyl(bell, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 38, 0)), 5.4, 0.0, 9.0, Color("5a9a86").darkened(dim), 4)
	var a0: float = 0.9 + tr.index
	var r: float = float(l.span) + 92.0
	w._mesh(st, w._lit).position = Vector3(l.mid.x + cos(a0) * r, 0, l.mid.y + sin(a0) * r)
	w._mesh(bell, w._lit).position = Vector3(l.mid.x + cos(a0 + 0.13) * r, 0, l.mid.y + sin(a0 + 0.13) * r)

## A stretch where something may span the course: straight, no jump landing here, no other gate near.
func _plain(i: int) -> bool:
	var n: int = tr.n
	for k in range(-10, 12, 2):
		if absf(tr.curv[posmod(i + k, n)]) > 0.014:
			return false
	for r in tr.ramps:
		var past := posmod(i - int(r.i), n)
		if past < 105 or past > n - 14:
			return false
	for f in tr.falls:
		if absi(int(f.i) - i) < 24:
			return false
	for c in tr.checks:
		if absi(int(c) - i) < 16:
			return false
	return i > 44 and i < (int(tr.fin) if tr.way else n) - 44

func _find_plain(u: float) -> int:
	var i := int(u * float(tr.fin if tr.way else tr.n))
	for k in 90:
		var j := i + (k / 2) * (1 if k % 2 == 0 else -1) * 2
		if j > 0 and j < int(tr.n) and _plain(j):
			return j
	return -1

func _bridges(us: Array) -> void:
	var was: Array = []
	for u in us:
		var i := _find_plain(float(u))
		if i < 0 or was.any(func(q): return absi(int(q) - i) < 40):
			continue
		was.append(i)
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		var half: float = float(tr.lim[i]) + 7.5
		var hi := 7.4 if not night else 8.6
		var c := Color("d2bd96").darkened(dim) if not night else Color("4a5164")
		var arch := func(x: float) -> float: return l.QUAY + 0.2 + (hi - l.QUAY) * maxf(0.0, 1.0 - pow(absf(x) / half, 2.0))      # the underside
		var steps := 18
		var wide := 2.6
		for k in steps:
			var x0 := lerpf(-half, half, float(k) / steps)
			var x1 := lerpf(-half, half, float(k + 1) / steps)
			var a0: float = arch.call(x0)
			var a1: float = arch.call(x1)
			for z in [-wide, wide]:
				w.quad(st, Vector3(x0, a0 - 0.55, z), Vector3(x1, a1 - 0.55, z), Vector3(x1, a1 + 1.25, z), Vector3(x0, a0 + 1.25, z), c.darkened(0.05 * (k % 2)), Vector3(0, 0, signf(z)))
				if night:
					w.quad(gl, Vector3(x0, a0 - 0.55, z * 1.03), Vector3(x1, a1 - 0.55, z * 1.03), Vector3(x1, a1 - 0.40, z * 1.03), Vector3(x0, a0 - 0.40, z * 1.03), w._neon() if k % 6 < 3 else Color("ff2f8f"), Vector3(0, 0, signf(z)))
				w.box(st, w.at((x0 + x1) / 2.0, (a0 + a1) / 2.0 + 1.3, z), Vector3(absf(x1 - x0) + 0.1, 0.22, 0.5), c.lightened(0.12))
			w.quad(st, Vector3(x0, a0 - 0.55, -wide), Vector3(x1, a1 - 0.55, -wide), Vector3(x1, a1 - 0.55, wide), Vector3(x0, a0 - 0.55, wide), c.darkened(0.35), Vector3.DOWN)
			w.quad(st, Vector3(x0, a0 + 0.3, -wide), Vector3(x1, a1 + 0.3, -wide), Vector3(x1, a1 + 0.3, wide), Vector3(x0, a0 + 0.3, wide), c.darkened(0.1), Vector3.UP)
		for sx in [-1.0, 1.0]:
			w.box(st, w.at(sx * (half - 1.2), l.QUAY + 0.6, 0), Vector3(3.4, 3.4, wide * 2.0 + 1.0), c.darkened(0.08))
		w._mesh(st, w._lit).transform = _frame(i)
		w._mesh(gl, w._glow).transform = _frame(i)

func _lampposts() -> void:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var iron := Color("23322c")
	w.cyl(st, w.at(0, 0, 0), 0.16, 0.10, 0.5, iron, 8)
	w.rod(st, Vector3(0, 0.4, 0), Vector3(0, 3.6, 0), 0.055, iron, 6)
	w.rod(st, Vector3(-0.45, 3.4, 0), Vector3(0.45, 3.4, 0), 0.03, iron, 5)
	for sx in [-0.45, 0.45]:
		w.ball(gl, w.at(sx, 3.62, 0), 0.18, Color("fff0c8") * (0.95 if night else 0.62), 9, 6)
	var xfs: Array = []
	for i in range(8, int(tr.n) - 6, 22):
		for s in [-1.0, 1.0]:
			xfs.append(_frame(i, s * (float(tr.lim[i]) + 1.5), l.QUAY))
	w._place(st, gl, xfs)

## A gate of rock, or of ice, over the river.
func _arch(u: float, ice: bool) -> void:
	var i := _find_plain(u)
	if i < 0:
		return
	var st: SurfaceTool = w.new_st()
	var hw: float = float(tr.lim[i]) + 4.0
	var r2 := RandomNumberGenerator.new()
	r2.seed = i
	var c1: Color = (w.pal.rock1 as Color) if not ice else Color("a8d8ee")
	var c2: Color = (w.pal.rock2 as Color) if not ice else Color("dff3fb")
	for k in 23:
		var a := PI * k / 22.0
		var p := Vector3(-cos(a) * hw * 1.08, sin(a) * 12.0 - 1.4, r2.randf_range(-0.6, 0.6))
		var big := (2.7 + 2.0 * absf(cos(a))) * r2.randf_range(0.85, 1.15)
		var bs := Basis.from_euler(Vector3(r2.randf() * 0.5, r2.randf() * TAU, r2.randf() * 0.5)) * Basis.from_scale(Vector3(1.0, 0.85, 1.35))
		w.ball(st, Transform3D(bs, p), big, (c1.lerp(c2, r2.randf())).darkened(dim), 6, 4)
	var mi: MeshInstance3D = w._mesh(st, w._stone_mat if not ice else w._lit)
	mi.transform = _frame(i)

## Wooden jetties from the shore out towards the course, a rowing boat beside each.
func _jetties(count: int, wood: Color) -> void:
	var st: SurfaceTool = w.new_st()
	var c := wood.darkened(dim)
	for k in 14:
		w.box(st, w.at(0, 0.75, -6.4 + k * 0.92), Vector3(1.9, 0.09, 0.84), c.darkened(0.08 * (k % 3)))
	for k in 5:
		for sx in [-0.95, 0.95]:
			w.cyl(st, w.at(sx, -2.5, -6.2 + k * 3.0), 0.13, 0.12, 3.7, c.darkened(0.3), 7)
	var boat: SurfaceTool = w.new_st()
	var secs := Boats.sections({"z0": 1.7, "z1": -1.9, "beam": 0.72, "keel": -0.2, "chine": -0.1, "side": 0.38, "sheer": 0.15, "rise": 0.35, "fine": 0.6, "pit": [-1.0, 1.3, 0.56, 0.0]}, 7)
	Boats.loft(boat, secs, func(k: int, _i: int) -> Color: return Color("c8362a").darkened(dim) if k < 4 else Color("e6dcc6").darkened(dim), Vector3.ZERO, Color("a82a20").darkened(dim))
	for k in 2:
		w.box(boat, w.at(0, 0.26, -0.3 + k * 0.9), Vector3(1.2, 0.06, 0.26), Color("c89a62").darkened(dim))
	var xfs: Array = []
	var by: Array = []
	var tries := 0
	while xfs.size() < count and tries < 900:
		tries += 1
		var i := rng.randi() % int(tr.n)
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		var c0: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i] * s
		for off in range(9, 34, 2):
			var a := float(tr.lim[i]) + off
			var x: float = c0.x + rt.x * a
			var z: float = c0.z + rt.y * a
			if l.height(x, z) > c0.y + 0.15:                 # the waterline: the jetty starts here
				var p := Vector3(x - rt.x * 4.5, c0.y, z - rt.y * 4.5)
				if off > 9 and l.away(p.x - rt.x * 7.0, p.z - rt.y * 7.0) > float(tr.limit) + 2.0 and xfs.all(func(q): return q.origin.distance_to(p) > 60.0):
					var b := Basis.looking_at(Vector3(-rt.x, 0, -rt.y), Vector3.UP)
					xfs.append(Transform3D(b, p))
					by.append(Transform3D(b.rotated(Vector3.UP, 0.1), p + b * Vector3(2.0, 0.05, -4.2)))
				break
	w._place(st, null, xfs)
	w._place(boat, null, by, w.sea.float_material(1.0, 0.2))

## Beach huts with roofs of palm leaves, parasols and boards in the sand.
func _huts(count: int) -> void:
	var st: SurfaceTool = w.new_st()
	var straw := Color("c8a45c").darkened(dim)
	for sx in [-1.7, 1.7]:
		for sz in [-1.5, 1.5]:
			w.rod(st, Vector3(sx, -0.8, sz), Vector3(sx, 2.7, sz), 0.09, Color("7a5a3a").darkened(dim), 6)
	for k in 3:
		w.cyl(st, w.at(0, 2.45 + k * 0.62, 0), 3.0 - k * 0.8, 1.9 - k * 0.75, 0.85, straw.darkened(0.07 * k), 14)
	w.box(st, w.at(0, 0.55, 1.3), Vector3(3.2, 1.1, 0.35), Color("a8743e").darkened(dim))
	w.box(st, w.at(0, 1.14, 1.3), Vector3(3.6, 0.1, 0.7), Color("e0c08a").darkened(dim))
	for k in 3:
		w.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(2.6 + k * 0.62, 1.1, -0.9)), Vector3(0.5, 2.3, 0.08), [Color("ff5a7a"), Color("21c4d8"), Color("ffcc14")][k].darkened(dim), 0.04)
	w._place(st, null, _spread(_spots(count, 5.0, 70.0, 0.9, 1.1, 0.4, {"dry": 0.8}), 26.0))
	for k in 3:
		var p: SurfaceTool = w.new_st()
		var c: Color = [Color("ff4a3a"), Color("ffc41e"), Color("2a8fe0")][k].darkened(dim)
		w.rod(p, Vector3(0, -0.5, 0), Vector3(0, 2.3, 0), 0.035, Color("f0f0ec").darkened(dim), 5)
		for q in 10:
			var a0 := TAU * q / 10.0
			var a1 := TAU * (q + 1) / 10.0
			w.quad(p, Vector3(0, 2.4, 0), Vector3(cos(a0) * 1.5, 1.9, sin(a0) * 1.5), Vector3(cos(a1) * 1.5, 1.9, sin(a1) * 1.5), Vector3(0, 2.4, 0), c if q % 2 == 0 else Color("fbfaf4").darkened(dim), Vector3(cos(a0), 1.6, sin(a0)).normalized())
		w.box(p, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.9, 0.25, 0.2)), Vector3(0.7, 0.1, 1.9), c.lightened(0.3))
		w._place(p, null, _spots(16, 3.0, 40.0, 0.9, 1.1, 0.4, {"dry": 0.45}))

## Huts on stilts in the swamp, a lamp in the window.
func _shacks(count: int) -> void:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var c := Color("7a6248").darkened(dim)
	for sx in [-2.3, 0.0, 2.3]:
		for sz in [-1.9, 1.9]:
			w.rod(st, Vector3(sx, -2.5, sz), Vector3(sx, 1.7, sz), 0.13, c.darkened(0.3), 6)
	w.box(st, w.at(0, 1.7, 0.4), Vector3(5.6, 0.16, 5.4), c.darkened(0.1))
	for k in 9:
		w.box(st, w.at(-2.1 + k * 0.525, 3.0, 1.6), Vector3(0.5, 2.5, 0.12), c.darkened(0.1 * (k % 3)))
		w.box(st, w.at(-2.1 + k * 0.525, 3.0, -1.7), Vector3(0.5, 2.5, 0.12), c.darkened(0.1 * (k % 2)))
	for sx in [-2.35, 2.35]:
		w.box(st, w.at(sx, 3.0, -0.05), Vector3(0.12, 2.5, 3.3), c.darkened(0.12))
	for s in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, s * 0.5), Vector3(0, 4.85, s * 1.15 - 0.05)), Vector3(5.6, 0.1, 2.9), Color("8a5a40").darkened(dim + 0.05 * s))
	w.box(gl, w.at(-1.0, 3.2, 1.68), Vector3(0.9, 0.8, 0.05), Color("ffc860") * 0.85)
	w.box(st, w.at(1.0, 2.8, 1.68), Vector3(0.95, 2.0, 0.06), Color("4a3624").darkened(dim))
	var xfs: Array = []
	for q in _spread(_spots(count * 3, 6.0, 26.0, 1.0, 1.0, 2.0, {"dry": -1.6, "sink": 0.0}), 55.0).slice(0, count):
		var p: Vector3 = q.origin
		var c0: Vector3 = tr.pos[_closest(p)]
		xfs.append(Transform3D(Basis.looking_at(-Vector3(c0.x - p.x, 0, c0.z - p.z).normalized(), Vector3.UP), Vector3(p.x, l._read(l.lv, p.x, p.z), p.z)))
	w._place(st, gl, xfs)

## Somebody is watching from the reeds.
func _gators(count: int) -> void:
	var st: SurfaceTool = w.new_st()
	var c := Color("4a5a34").darkened(dim)
	w.rbox(st, w.at(0, 0.0, 0.9), Vector3(0.62, 0.26, 1.9), c, 0.1)
	w.rbox(st, w.at(0, 0.05, -0.45), Vector3(0.44, 0.17, 1.1), c.lightened(0.05), 0.07)
	for sx in [-0.14, 0.14]:
		w.ball(st, w.at(sx, 0.19, -0.02), 0.09, c.lightened(0.1), 7, 5)
		w.ball(st, w.at(sx * 1.2, 0.22, -0.07), 0.04, Color("e8d23a"), 6, 4)
		w.ball(st, w.at(sx * 0.6, 0.15, -0.95), 0.045, c.darkened(0.3), 6, 4)
	for k in 7:
		w.cyl(st, w.at(0, 0.1, 0.25 + k * 0.3), 0.09, 0.0, 0.16, c.darkened(0.15), 4)
	var xfs: Array = []
	for k in count:
		var i := rng.randi() % int(tr.n)
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Tracks.at(tr, i, s * (float(tr.lim[i]) + rng.randf_range(0.3, 1.0)))))
	w._place(st, null, xfs, w.sea.float_material(1.0, 0.3))

## A place out in the open water, `room` metres from the course, near share `u` of the lap.
func _off(u: float, room: float) -> Vector3:
	for k in 80:
		var i := posmod(int(u * tr.n) + k * 9, int(tr.n))
		for s in [1.0, -1.0]:
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var x: float = c.x + rt.x * s * (float(tr.lim[i]) + room)
			var z: float = c.z + rt.y * s * (float(tr.lim[i]) + room)
			if l.inside(x, z, 18.0) and l.away(x, z) > float(tr.limit) + minf(room * 0.85, 40.0):
				return Vector3(x, 0, z)
	return Vector3.INF

func _lighthouse(u: float) -> void:
	var p := _near(u, 34.0, 1.2)
	if p == Vector3.INF:
		p = _off(u, 34.0)
		if p == Vector3.INF:
			return
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	for k in 6:
		w.cyl(st, w.at(0, -2.0 + k * 4.0, 0), 3.1 - k * 0.24, 2.86 - k * 0.24, 4.0, (Color("f4f4f0") if k % 2 == 0 else Color("d2362a")).darkened(dim), 20)
	w.cyl(st, w.at(0, 22, 0), 2.6, 2.6, 0.4, Color("2a2d36"), 20)
	w.cyl(gl, w.at(0, 22.4, 0), 1.3, 1.3, 2.2, Color("fff0b0"), 12)
	w.cyl(st, w.at(0, 24.6, 0), 1.9, 0.1, 1.8, Color("d2362a").darkened(dim), 16)
	for k in 12:
		var a := TAU * k / 12.0
		w.rod(st, Vector3(cos(a) * 2.5, 22.4, sin(a) * 2.5), Vector3(cos(a) * 2.5, 23.4, sin(a) * 2.5), 0.05, Color("2a2d36"), 4)
	w.ring(st, w.at(0, 23.4, 0), 2.5, 0.06, Color("2a2d36"), 20, 4)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.45, 1.0)), Vector3(0, -2.4, 0)), 9.0, (w.pal.rock1 as Color).darkened(dim), 9, 5)
	w._mesh(st, w._lit).position = p
	w._mesh(gl, w._glow).position = p

## A drilling platform on four legs.
func _rig(u: float) -> void:
	var p := _off(u, 26.0)
	if p == Vector3.INF:
		return
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var yel := Color("e8b21e").darkened(dim)
	var steel := Color("6a7280").darkened(dim)
	for sx in [-8.0, 8.0]:
		for sz in [-8.0, 8.0]:
			w.cyl(st, w.at(sx, -8, sz), 1.5, 1.3, 20.0, yel, 14)
			w.cyl(st, w.at(sx, 0.4, sz), 1.7, 1.7, 1.2, Color("3a3f48"), 14)
		w.rod(st, Vector3(sx, 2, -8), Vector3(sx, 11, 8), 0.3, steel, 6)
		w.rod(st, Vector3(sx, 11, -8), Vector3(sx, 2, 8), 0.3, steel, 6)
		w.rod(st, Vector3(-8, 2, sx), Vector3(8, 11, sx), 0.3, steel, 6)
		w.rod(st, Vector3(-8, 11, sx), Vector3(8, 2, sx), 0.3, steel, 6)
	w.box(st, w.at(0, 12.4, 0), Vector3(22, 1.2, 22), steel.darkened(0.2))
	w.box(st, w.at(0, 13.1, 0), Vector3(22.4, 0.3, 22.4), yel)
	w.box(st, w.at(-6, 16, 5), Vector3(8, 5.6, 9), Color("d8dde4").darkened(dim))
	w.box(st, w.at(6.5, 15, -6), Vector3(7, 3.6, 7), Color("c8502a").darkened(dim))
	for k in 6:
		w.box(gl, w.at(-9 + k * 1.2, 16.4, 9.56), Vector3(0.7, 0.8, 0.08), Color("ffdf9a") * 0.8)
	for k in 7:                                                 # the derrick
		var a := 3.0 - k * 0.38
		var b := 3.0 - (k + 1) * 0.38
		var y := 13.2 + k * 3.0
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			w.rod(st, Vector3(4 + q[0] * a, y, 3 + q[1] * a), Vector3(4 + q[0] * b, y + 3, 3 + q[1] * b), 0.16, Color("d2362a").darkened(dim) if k % 2 == 0 else Color("f0f0ec").darkened(dim), 5)
			w.rod(st, Vector3(4 + q[0] * a, y, 3 + q[1] * a), Vector3(4 - q[1] * b, y + 3, 3 + q[0] * b), 0.09, steel, 4)
	w.ball(gl, w.at(4, 34.6, 3), 0.4, Color("ff3a2a"), 8, 5)
	w.rod(st, Vector3(-10, 14, -10), Vector3(-19, 23, -17), 0.35, steel, 6)      # the flare
	w.cyl(gl, w.at(-19, 23, -17), 0.9, 0.0, 4.2, Color("ff9a2a"), 9)
	w._mesh(st, w._lit).position = p
	w._mesh(gl, w._glow).position = p

## Big ships on the horizon.
func _ships() -> void:
	var st: SurfaceTool = w.new_st()
	var secs := Boats.sections({"z0": 60.0, "z1": -66.0, "beam": 11.0, "keel": -3.0, "chine": -2.0, "side": 9.0, "sheer": 3.0, "rise": 3.0, "fine": 0.3}, 9)
	Boats.loft(st, secs, func(k: int, _i: int) -> Color: return Color("8a2a20").darkened(dim) if k < 2 else Color("23364a").darkened(dim), Vector3.ZERO, Color("23364a").darkened(dim))
	w.box(st, w.at(0, 19, 46), Vector3(18, 20, 9), Color("eceff2").darkened(dim))
	w.box(st, w.at(0, 24, 41.4), Vector3(17, 2.4, 0.4), Color("1c2a38"))
	var r2 := RandomNumberGenerator.new()
	r2.seed = 5
	for z in 6:
		for x in 4:
			for y in r2.randi_range(1, 4):
				w.box(st, w.at(-7.5 + x * 5.0, 11.4 + y * 2.7, -44 + z * 14.0), Vector3(4.7, 2.6, 13.0), [Color("c8362a"), Color("2a6fb0"), Color("e0a020"), Color("3a8a5a"), Color("d8dde2")][r2.randi() % 5].darkened(dim))
	var xfs: Array = []
	for k in 3:
		var a: float = 0.7 + k * 2.2 + tr.index
		var r: float = float(l.span) + 330.0 + 60.0 * k
		xfs.append(Transform3D(Basis(Vector3.UP, a * 1.7), Vector3(l.mid.x + cos(a) * r, 0, l.mid.y + sin(a) * r)))
	w._place(st, null, xfs)

func _cranes() -> void:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var c := Color("c8502a").darkened(dim)
	for sx in [-6.0, 6.0]:
		for sz in [-4.0, 4.0]:
			w.rod(st, Vector3(sx, 0, sz), Vector3(sx * 0.8, 24, sz * 0.8), 0.5, c, 6)
		w.rod(st, Vector3(sx, 9, -4), Vector3(sx, 9, 4), 0.35, c, 5)
	w.box(st, w.at(0, 24.5, -3), Vector3(11, 1.6, 34), c)
	w.box(st, w.at(0, 27.2, 6), Vector3(7, 4, 8), Color("d8dde4").darkened(dim))
	w.rod(st, Vector3(0, 25, 2), Vector3(0, 37, 2), 0.4, c, 5)
	w.rod(st, Vector3(0, 37, 2), Vector3(0, 25.4, -19), 0.14, Color("9aa2ad").darkened(dim), 4)
	w.ball(gl, w.at(0, 37.4, 2), 0.4, Color("ff3a2a"), 8, 5)
	for k in 5:
		w.ball(gl, w.at(0, 23.5, -18 + k * 7.0), 0.35, Color("fff0c8"), 7, 5)
	var box: SurfaceTool = w.new_st()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 9
	for x in 3:
		for y in 3 - x % 2:
			w.box(box, w.at(-2.6 + x * 2.6, 1.25 + y * 2.5, 0), Vector3(2.4, 2.4, 6.0), [Color("c8362a"), Color("2a6fb0"), Color("e0a020"), Color("3a8a5a")][r2.randi() % 4].darkened(dim * 0.6))
	var xfs: Array = []
	var stacks: Array = []
	for i in range(30, int(tr.n) - 20, 57):
		for s in [-1.0, 1.0]:
			var rt: Vector2 = tr.right[i] * s
			var c0: Vector3 = tr.pos[i]
			var off: float = float(tr.lim[i]) + 4.6
			var p := Vector3(c0.x + rt.x * off, c0.y + l.QUAY, c0.z + rt.y * off)
			if rng.randf() < 0.5:
				stacks.append(Transform3D(Basis.looking_at(Vector3(tr.dir[i].x, 0, tr.dir[i].y), Vector3.UP).rotated(Vector3.UP, PI / 2.0), p))
	for u in [0.1, 0.35, 0.6, 0.86]:
		var i := int(u * tr.n)
		for s in [-1.0, 1.0]:
			var rt: Vector2 = tr.right[i] * s
			var c0: Vector3 = tr.pos[i]
			var off: float = float(tr.lim[i]) + 22.0
			var p := Vector3(c0.x + rt.x * off, c0.y + l.QUAY, c0.z + rt.y * off)
			if l.inside(p.x, p.z) and l.away(p.x, p.z) > float(tr.limit) + 18.0:
				xfs.append(Transform3D(Basis.looking_at(Vector3(-rt.x, 0, -rt.y), Vector3.UP), p))
				break
	w._place(st, gl, xfs)
	w._place(box, null, stacks)
