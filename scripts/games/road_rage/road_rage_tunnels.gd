extends RefCounted

## Road Rage: everything you drive THROUGH (2026-12-27, owner: "I haven't seen any driving through tunnels / sewers").
##  - the tunnels of the main road (road_rage_tracks.gd TUNNELS): a lining with ribs and lamps, a portal at both ends,
##    a hill (or a city block, or a crust of lava rock) on top
##  - the roofs of the long shortcuts: sewer pipes, brick drains, caves, ice, cut sandstone, lava tubes
## What a tunnel looks like comes from the theme of the stretch it lies in (THEME). `w` is the world, as everywhere.
## The inside is not lit by the sun: its colours are painted darker and lighter by the distance to the lamps and to the
## daylight at the ends (bright()), which costs nothing and looks the same on every device. The road's shader gets the
## same light through its vertex colours (road_light()).

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

const LAMP_EVERY := 10       # samples
const VH := 2.6              # how high the walls go straight up
const CROWN := 7.6           # the middle of the roof (the camera flies 3.3 m high)

## kind (of wall, see SHADER): 0 concrete, 1 brick, 2 rock, 3 tiles, 4 ice, 5 big blocks.
const STYLES := {
	"brick": {"kind": 1, "wall": Color("b0664a"), "rib": Color("d9ccb4"), "lamp": Color("ffcf8a"), "face": Color("c2ab8c"), "fit": "lamp", "rough": 0.0, "hill": 5.0},
	"vault": {"kind": 5, "wall": Color("cdb78e"), "rib": Color("eadcbc"), "lamp": Color("ffb060"), "face": Color("e2d4b0"), "fit": "torch", "rough": 0.0, "hill": 4.0},
	"souk": {"kind": 5, "wall": Color("d9a868"), "rib": Color("2f8f94"), "lamp": Color("ffb85a"), "face": Color("ecd2a0"), "fit": "lantern", "rough": 0.0, "hill": 3.0},
	"tomb": {"kind": 5, "wall": Color("d8b070"), "rib": Color("2f62b0"), "lamp": Color("ffa845"), "face": Color("e8cd94"), "fit": "torch", "rough": 0.0, "hill": 16.0},
	"rock": {"kind": 2, "wall": Color("8d8780"), "rib": Color("7a5a3c"), "lamp": Color("ffd9a0"), "face": Color("a49c90"), "fit": "lamp", "rough": 0.7, "hill": 15.0},
	"shrine": {"kind": 2, "wall": Color("857a78"), "rib": Color("d8342a"), "lamp": Color("ff9a5a"), "face": Color("a8a09a"), "fit": "lantern", "rough": 0.5, "hill": 8.0},
	"ice": {"kind": 4, "wall": Color("7cc4ee"), "rib": Color("dff5ff"), "lamp": Color("bfeaff"), "face": Color("cfe9fb"), "fit": "crystal", "rough": 0.8, "hill": 11.0},
	"tile": {"kind": 3, "wall": Color("f0ead8"), "rib": Color("2f7a5a"), "lamp": Color("fff0c8"), "face": Color("8f8a86"), "fit": "tube", "rough": 0.0, "hill": 0.0},
	"neon": {"kind": 0, "wall": Color("4a5080"), "rib": Color("ff3fa4"), "lamp": Color("7ad8ff"), "face": Color("2a2d4a"), "fit": "hoop", "rough": 0.0, "hill": 3.0},
	"lava": {"kind": 2, "wall": Color("6a4238"), "rib": Color("8a3a1c"), "lamp": Color("ff7a2a"), "face": Color("3a2824"), "fit": "vein", "rough": 0.8, "hill": 5.0},
	"sea": {"kind": 2, "wall": Color("6f9a98"), "rib": Color("a8d8c8"), "lamp": Color("9affe8"), "face": Color("8aa098"), "fit": "crystal", "rough": 0.7, "hill": 8.0},
	"sewer": {"kind": 0, "wall": Color("8a9486"), "rib": Color("6c7668"), "lamp": Color("d8ff9a"), "face": Color("9aa096"), "fit": "cage", "rough": 0.0, "hill": 0.8},
	"drain": {"kind": 1, "wall": Color("a87a58"), "rib": Color("c8b08a"), "lamp": Color("ffb870"), "face": Color("cbb48c"), "fit": "torch", "rough": 0.0, "hill": 0.8},
}
const THEME := {"meadow": "brick", "desert": "souk", "snow": "ice", "city": "neon", "lava": "lava", "tropical": "sea", "mountain": "rock", "japan": "shrine",
	"newyork": "tile", "rome": "vault", "egypt": "tomb", "france": "brick", "viral": "neon"}
const CUT_STYLE := {"sewer": "sewer", "drain": "drain", "cave": "rock", "ice": "ice", "tomb": "tomb", "lava": "lava"}

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int kind = 0;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec2 m = UV;
	vec3 d = texture(detail, m * 0.17).rgb;
	vec3 big = texture(detail, m.yx * 0.043).rgb;
	float p = 0.74 + 0.34 * d.r + 0.3 * (big.g - 0.5);
	float w = fwidth(m.x) + fwidth(m.y);
	if (kind == 1 || kind == 3 || kind == 5) {
		vec2 s = kind == 1 ? vec2(1.1, 0.42) : (kind == 3 ? vec2(0.7, 0.7) : vec2(2.4, 1.15));
		vec2 b = m / s;
		if (kind != 3) b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 g = (0.5 - abs(fract(b) - 0.5)) * s;
		float line = (1.0 - smoothstep(0.03, 0.06 + w, min(g.x, g.y))) * clamp(1.3 - w * 2.5, 0.0, 1.0);
		float r = fract(sin(dot(floor(b), vec2(12.9898, 78.233))) * 43758.5453);
		p *= (kind == 3 ? 0.93 : 0.8) + (kind == 3 ? 0.14 : 0.4) * mix(0.5, r, clamp(1.4 - w * 1.6, 0.0, 1.0));
		p *= 1.0 - 0.45 * line;
	} else if (kind == 0) {
		vec2 g = (0.5 - abs(fract(m / vec2(4.0, 3.1)) - 0.5)) * vec2(4.0, 3.1);
		p *= 1.0 - 0.4 * (1.0 - smoothstep(0.03, 0.07 + w, min(g.x, g.y)));
		p *= 1.0 - 0.3 * d.b;
	} else if (kind == 2) {
		p = 0.42 + 0.7 * d.g * (0.6 + 0.8 * big.g) + 0.3 * d.r - 0.5 * big.b;
	} else {
		p = 0.72 + 0.5 * big.g * big.g + 0.22 * d.g + 0.5 * big.b;
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * p * 1.55;
}
"""
static var _shader: Shader
static func _material(w, kind: int) -> Material:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("detail", w.Fx.art("tar"))
	return m

static func style_at(w, i: int) -> Dictionary:
	return STYLES[THEME.get(w.theme_at(i), "rock")]

# ---------- light ----------

## How much light there is `into` samples after one mouth and `left` before the other, at sample j: [level, daylight].
static func bright(j: int, into: float, left: float) -> Vector2:
	var near := minf(into, left)
	var day := exp(-maxf(near, 0.0) * 2.0 / 8.0)
	var off := absf(fposmod(float(j) + LAMP_EVERY / 2.0, LAMP_EVERY) - LAMP_EVERY / 2.0) * 2.0      # metres to the next lamp
	return Vector2(0.26 + 0.42 * exp(-off * off / 40.0), day)

static func _tone(sty: Dictionary, l: Vector2) -> Color:
	var c: Color = (sty.lamp as Color).lerp(Color.WHITE, 0.45) * l.x
	c = c.lerp(Color(0.95, 0.95, 0.95), l.y)
	c.a = 1.0
	return c

## The light on the road at sample i, for the road's vertex colours: white with alpha 1 = the sun does it.
static func road_light(w, i: int) -> Color:
	var tr: Dictionary = w.track
	var k := Tracks.tunnel_at(tr, i)
	if k < 0:
		return Color.WHITE
	var q: Dictionary = tr.tunnels[k]
	var l := bright(i, i - int(q.a), int(q.b) - i)
	var c := _tone(style_at(w, i), l) * 0.62        # (stored in a byte: the shader doubles it)
	c.a = clampf(1.0 - minf(i - int(q.a), int(q.b) - i) * 0.5, 0.0, 1.0)
	return c

# ---------- the inside ----------

static func _q(st: SurfaceTool, ps: Array, cs: Array, us: Array) -> void:
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(cs[k])
		st.set_uv(us[k])
		st.set_normal(Vector3.UP)
		st.add_vertex(ps[k])

## The cross-section: from the left foot up, over and down to the right foot, as [x, y].
static func _profile(wall: float, vh: float, crown: float, seg: int = 10) -> Array:
	var out: Array = [Vector2(-wall, -0.1), Vector2(-wall, vh * 0.55), Vector2(-wall, vh)]
	for k in range(1, seg):
		var a := PI - PI * k / seg
		out.append(Vector2(cos(a) * wall, vh + sin(a) * (crown - vh)))
	out.append(Vector2(wall, vh))
	out.append(Vector2(wall, vh * 0.55))
	out.append(Vector2(wall, -0.1))
	return out

static func _rand(a: int, b: int) -> float:
	return fposmod(sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453, 1.0)

## The lining between samples a and b. `P`(q, d) = the point d metres right of the line at sample q.
static func lining(w, P: Callable, a: int, b: int, wall: float, vh: float, crown: float, sty: Dictionary, road_half: float) -> void:
	var st: SurfaceTool = w.new_st()
	var glow: SurfaceTool = w.new_st()
	var prof := _profile(wall, vh, crown, 10 if w.quality > 0 else 8)
	var dim := 0.25 if w._voodoo() else 0.0
	var run := PackedFloat32Array([0.0])
	for k in range(1, prof.size()):
		run.append(run[k - 1] + (prof[k] as Vector2).distance_to(prof[k - 1]))
	var mid := wall * 0.0
	var put := func(q: float, v: Vector2, bump: float) -> Vector3:
		var c := Vector2(mid, vh * 0.6)
		var o := v + (v - c).normalized() * bump
		return (P.call(q, o.x) as Vector3) + Vector3(0, o.y, 0)
	var rough: float = sty.rough
	for i in range(a, b):
		var cols: Array = []
		for j in [i, i + 1]:
			cols.append(_tone(sty, bright(j, j - a, b - j)))
		for k in prof.size() - 1:
			var ps: Array = []
			var cs: Array = []
			var us: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var v: Vector2 = prof[c[1]]
				var open: bool = c[0] == a or c[0] == b or c[1] == 0 or c[1] == prof.size() - 1
				ps.append(put.call(c[0], v, 0.0 if open else rough * _rand(c[0], c[1])))
				# a darker foot, and the roof a little darker than the walls
				var shade := 0.7 + 0.3 * smoothstep(0.0, 1.6, v.y) - 0.22 * smoothstep(vh, crown, v.y) - (0.16 * _rand(c[0] * 3, c[1]) if rough > 0.0 else 0.0)
				var col: Color = (sty.wall as Color) * (cols[c[0] - i] as Color) * shade
				col = col.darkened(dim)
				col.a = 1.0
				cs.append(col)
				us.append(Vector2(c[0] * 2.0, run[c[1]]))
			_q(st, ps, cs, us)
		# the strip between the road and the wall
		if wall > road_half + 0.1:
			for s: float in [-1.0, 1.0]:
				var c0: Color = (sty.wall as Color).lightened(0.1) * (cols[0] as Color) * 0.8
				var c1: Color = (sty.wall as Color).lightened(0.1) * (cols[1] as Color) * 0.8
				_q(st, [P.call(i, s * road_half) + Vector3(0, 0.05, 0), P.call(i + 1, s * road_half) + Vector3(0, 0.05, 0), P.call(i + 1, s * wall) + Vector3(0, 0.12, 0), P.call(i, s * wall) + Vector3(0, 0.12, 0)],
					[c0, c1, c1, c0], [Vector2(i * 2, 0), Vector2(i * 2 + 2, 0), Vector2(i * 2 + 2, 1.5), Vector2(i * 2, 1.5)])
		# a rib half way between two lamps
		if posmod(i, LAMP_EVERY) == LAMP_EVERY / 2 and i > a + 1 and i < b - 2 and str(sty.fit) != "hoop":
			var rc: Color = (sty.rib as Color) * _tone(sty, bright(i, i - a, b - i)) * 1.35
			rc = rc.darkened(dim)
			rc.a = 1.0
			for k in prof.size() - 1:
				var v0: Vector2 = prof[k]
				var v1: Vector2 = prof[k + 1]
				var q0: Array = [put.call(i, v0, -0.32), put.call(i + 0.4, v0, -0.32), put.call(i + 0.4, v1, -0.32), put.call(i, v1, -0.32)]
				var uv: Array = [Vector2(0, run[k]), Vector2(0.8, run[k]), Vector2(0.8, run[k + 1]), Vector2(0, run[k + 1])]
				_q(st, q0, [rc, rc, rc, rc], uv)
				for e in [0.0, 0.4]:
					var dk := rc.darkened(0.3)
					_q(st, [put.call(i + e, v0, -0.32), put.call(i + e, v0, 0.0), put.call(i + e, v1, 0.0), put.call(i + e, v1, -0.32)], [dk, dk, dk, dk], uv)
		if posmod(i, LAMP_EVERY) == 0 and i > a + 1 and i < b - 1:
			_lamp(w, st, glow, put, i, prof, wall, vh, crown, sty)
	_mesh(w, st, _material(w, int(sty.kind))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(w, glow, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _lamp(w, st: SurfaceTool, glow: SurfaceTool, put: Callable, i: int, prof: Array, wall: float, vh: float, crown: float, sty: Dictionary) -> void:
	var lc: Color = sty.lamp
	if w._voodoo():
		lc = Color("39ff14")
	var fwd: Vector3 = ((put.call(i + 0.5, Vector2(0, 0), 0.0) as Vector3) - (put.call(i, Vector2(0, 0), 0.0) as Vector3)).normalized()
	var b := Basis.looking_at(fwd, Vector3.UP)
	var dark := Color(0.2, 0.17, 0.15)
	match str(sty.fit):
		"hoop":          # a hoop of light, pink and blue by turns
			var c := ([Color("ff3fa4"), Color("29d9ff"), Color("ffd23f")][posmod(i / LAMP_EVERY, 3)] as Color) if not w._voodoo() else Color("39ff14")
			for k in prof.size() - 1:
				w.quad(glow, put.call(i, prof[k], -0.14), put.call(i + 0.2, prof[k], -0.14), put.call(i + 0.2, prof[k + 1], -0.14), put.call(i, prof[k + 1], -0.14), c * 0.75, Vector3.UP)
		"tube", "lamp", "cage":      # one long lamp under the crown
			var p: Vector3 = put.call(i, Vector2(0, crown), -0.28)
			w.box(st, Transform3D(b, p + Vector3(0, 0.08, 0)), Vector3(0.9, 0.18, 2.3), dark)
			w.box(glow, Transform3D(b, p - Vector3(0, 0.05, 0)), Vector3(0.62, 0.12, 2.1), lc * 0.72)
			if str(sty.fit) == "cage":
				for k in 3:
					w.box(st, Transform3D(b, p - Vector3(0, 0.14, 0) + b * Vector3(0, 0, (k - 1) * 0.8)), Vector3(0.8, 0.08, 0.06), dark)
		"torch":
			for s: float in [-1.0, 1.0]:
				var p: Vector3 = put.call(i, Vector2(s * wall, vh + 0.2), -0.35)
				w.box(st, Transform3D(b, p + Vector3(0, -0.35, 0)), Vector3(0.16, 0.8, 0.16), dark)
				w.ball(glow, Transform3D(Basis.from_scale(Vector3(0.8, 1.5, 0.8)), p + Vector3(0, 0.3, 0)), 0.26, lc * 0.8, 6, 4)
				w.ball(glow, Transform3D(Basis.from_scale(Vector3(0.6, 1.3, 0.6)), p + Vector3(0, 0.24, 0)), 0.17, Color("fff3c0") * 0.95, 5, 3)
		"lantern":
			for s in [-0.42, 0.42]:
				var p: Vector3 = put.call(i, Vector2(s * wall, vh + (crown - vh) * 0.72), 0.0)
				w.box(st, Transform3D(b, p + Vector3(0, 0.5, 0)), Vector3(0.05, 0.9, 0.05), dark)
				w.ball(glow, Transform3D(Basis.from_scale(Vector3(1.0, 1.15, 1.0)), p), 0.42, lc * 0.62, 8, 5)
				w.box(st, Transform3D(b, p + Vector3(0, 0.46, 0)), Vector3(0.5, 0.1, 0.5), dark)
				w.box(st, Transform3D(b, p - Vector3(0, 0.46, 0)), Vector3(0.4, 0.08, 0.4), dark)
		"crystal":
			for s: float in [-1.0, 1.0]:
				var p: Vector3 = put.call(i, Vector2(s * wall, 0.0), -0.2)
				for k in 4:
					var tilt := Basis(b * Vector3(0, 0, 1), s * (0.25 + 0.35 * k)) * Basis(b * Vector3(1, 0, 0), 0.4 * (k - 1.5))
					w.cyl(glow, Transform3D(tilt, p + b * Vector3(0, 0, (k - 1.5) * 0.4)), 0.16, 0.02, 1.1 + 0.5 * (k % 2), lc * (0.45 + 0.08 * k), 5)
		"vein":          # cracks with fire in them
			for s: float in [-1.0, 1.0]:
				var at := 0.2
				for k in 5:
					var q0: Vector3 = put.call(i + sin(k * 2.1 + s) * 0.9, Vector2(s * wall, at), -0.03)
					var q1: Vector3 = put.call(i + sin((k + 1) * 2.1 + s) * 0.9, Vector2(s * wall, at + 0.55), -0.03)
					at += 0.55
					var t := b * Vector3(0, 0, 0.13)
					w.quad(glow, q0 - t, q0 + t, q1 + t, q1 - t, lc * 0.85, Vector3.UP)

# ---------- the outside ----------

## The height of the hill over a tunnel, above the road, `d` metres from the middle of the road, `near` samples from the
## nearer mouth.
static func _hump(d: float, near: float, wall: float, crown: float, hill: float, reach: float, i: int) -> float:
	var wide := lerpf(minf(8.0, reach), reach, smoothstep(0.0, 13.0, near))
	var s := 1.0 - smoothstep(0.0, 1.0, clampf((absf(d) - wall - 1.0) / wide, 0.0, 1.0))
	var grow := smoothstep(0.0, 20.0, near)
	var wave := sin(i * 0.21 + d * 0.09) * 0.5 + sin(i * 0.083 - d * 0.17 + 2.0) * 0.5
	return (crown + 1.5 + hill * grow * (1.0 + 0.3 * wave)) * s

## The hill, with a wall and an arch of stones at each end. `base`(i, d) = the land's height there without the hill.
static func hill(w, P: Callable, a: int, b: int, wall: float, vh: float, crown: float, sty: Dictionary, reach: float, base: Callable, ground: Callable, rocky: bool, snow: bool) -> void:
	var st: SurfaceTool = w.new_st()
	var cols: Array = [0.0]
	for u in [0.0, 0.08, 0.2, 0.34, 0.5, 0.68, 0.85, 1.0]:
		cols.append(wall + 1.0 + u * reach)
	var ds: Array = []
	for k in range(cols.size() - 1, 0, -1):
		ds.append(-float(cols[k]))
	ds.append_array(cols)
	var rows: Array = []
	for i in range(a, b + 1):
		var near := float(mini(i - a, b - i))
		var row: Array = []
		for k in ds.size():
			var d: float = ds[k]
			var p: Vector3 = P.call(i, d)
			var h := _hump(d, near, wall, crown, float(sty.hill), reach, i)
			p.y = float(base.call(i, d)) + h
			if rocky and near > 0.0 and k > 0 and k < ds.size() - 1:
				p.y += (0.5 + 0.09 * h) * _rand(i, k) * minf(near, 3.0) / 3.0
			row.append(p)
		rows.append(row)
	for r in rows.size() - 1:
		for k in ds.size() - 1:
			var q := [rows[r][k], rows[r + 1][k], rows[r + 1][k + 1], rows[r][k + 1]]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var n: Vector3 = (q[tri[1]] - q[tri[0]]).cross(q[tri[2]] - q[tri[0]]).normalized()
				if n.y < 0.0:
					n = -n
				var col: Color = ground.call(a + r)
				if rocky:
					var stone: Color = (sty.wall as Color).lerp(col, 0.25).darkened(0.12 * _rand(r, k))
					col = stone if n.y < 0.8 else col
					if snow and n.y > 0.62:
						col = Color("f2f7ff").darkened(0.05 * _rand(r, k) + (0.45 if w._voodoo() else 0.0))
				for v in tri:
					st.set_color(col)
					st.set_normal(n)
					st.add_vertex(q[v])
	# (its shadow falls on the karts inside: they stand in the dark)
	_mesh(w, st, w._ground)
	portal(w, P, a, -1.0, wall, vh, crown, sty, reach, base, rocky)
	portal(w, P, b, 1.0, wall, vh, crown, sty, reach, base, rocky)

## The wall round a mouth at sample i; `out` = +1 when it looks down the road, -1 when it looks back.
static func portal(w, P: Callable, i: int, out: float, wall: float, vh: float, crown: float, sty: Dictionary, reach: float, base: Callable, rocky: bool) -> void:
	var st: SurfaceTool = w.new_st()
	var dim := 0.4 if w._voodoo() else 0.0
	var face: Color = (sty.face as Color).darkened(dim)
	var fwd: Vector3 = ((P.call(i + 0.5, 0.0) as Vector3) - (P.call(i - 0.5, 0.0) as Vector3)) * Vector3(1, 0, 1)
	fwd = fwd.normalized() * out
	var mid: Vector3 = P.call(i, 0.0)
	var b := Basis.looking_at(-fwd, Vector3.UP)      # local +z looks out of the tunnel at whoever comes
	var side := (P.call(i, 1.0) as Vector3 - mid).normalized()
	var at := func(x: float, y: float, z: float) -> Vector3: return mid + side * x + Vector3(0, y, 0) + fwd * z
	var top := func(x: float) -> float: return float(base.call(i, x)) - mid.y + _hump(x, 0.0, wall, crown, 0.0, reach, i) + 0.7
	var prof := _profile(wall, vh, crown, 14)
	var big := crown > 6.5
	# over the arch
	for k in range(2, prof.size() - 3):
		var u: Vector2 = prof[k]
		var v: Vector2 = prof[k + 1]
		w.quad(st, at.call(u.x, u.y, 0.3), at.call(v.x, v.y, 0.3), at.call(v.x, float(top.call(v.x)), 0.3), at.call(u.x, float(top.call(u.x)), 0.3), face, fwd)
	# beside it, out to where the wall meets the land
	var steps := 7
	var wide := minf(8.0, reach) + 1.2
	for s: float in [-1.0, 1.0]:
		for k in steps:
			var x0: float = s * (wall + wide * k / steps)
			var x1: float = s * (wall + wide * (k + 1) / steps)
			var f0 := float(base.call(i, x0)) - mid.y - 1.0
			var f1 := float(base.call(i, x1)) - mid.y - 1.0
			w.quad(st, at.call(x0, f0, 0.3), at.call(x1, f1, 0.3), at.call(x1, float(top.call(x1)), 0.3), at.call(x0, float(top.call(x0)), 0.3), face.darkened(0.05 * (k % 2)), fwd)
	# a coping along its top
	var pts: Array = []
	for k in range(-steps - 1, steps + 2):
		var x: float = clampf(k, -1, 1) * wall + (k - clampf(k, -1, 1)) * wide / steps if absi(k) > 0 else 0.0
		pts.append(at.call(x, float(top.call(x)), 0.1))
	for k in pts.size() - 1:
		var c: Vector3 = (pts[k] + pts[k + 1]) / 2.0
		var run: Vector3 = pts[k + 1] - pts[k]
		var x := run.normalized()
		var z := fwd
		w.box(st, Transform3D(Basis(x, z.cross(x).normalized(), z).orthonormalized(), c), Vector3(run.length() + 0.1, 0.45 if big else 0.3, 1.1), face.lightened(0.18))
	# the arch: one stone beside the other, a bigger one at the top
	var stones := 17 if big else 11
	for k in stones:
		var a := PI - PI * (k + 0.5) / stones
		var p := Vector2(cos(a) * (wall + 0.35), vh + sin(a) * (crown - vh + 0.35))
		var tan_ := atan2(cos(a) * (crown - vh + 0.35), -sin(a) * (wall + 0.35))
		var key := k == stones / 2
		var arc := PI * (wall + crown - vh) * 0.5 / stones
		var x := side * cos(tan_) + Vector3.UP * sin(tan_)
		w.box(st, Transform3D(Basis(x, fwd.cross(x).normalized(), fwd).orthonormalized(), at.call(p.x, p.y + (0.15 if key else 0.0), 0.42)), Vector3(arc * 0.96, 1.5 if key else 1.05, 0.8 if key else 0.6),
			(sty.rib as Color).darkened(dim + (0.0 if k % 2 == 0 else 0.1)) if big else face.lightened(0.1 - 0.08 * (k % 2)))
	for s: float in [-1.0, 1.0]:
		for k in 3:
			w.box(st, Transform3D(b, at.call(s * (wall + 0.35), vh * (k + 0.5) / 3.0, 0.42)), Vector3(1.05, vh / 3.0 * 0.96, 0.6), face.lightened(0.12 - 0.08 * (k % 2)))
	_mesh(w, st, w._lit)
	if big:
		w.portals.append({"xf": Transform3D(b, at.call(0.0, crown + (float(top.call(0.0)) - crown) * 0.5, 0.36)), "wall": wall, "i": i, "into": out < 0.0})

## A city block astride a raised road: walls down to the street, towers on its roof.
static func block(w, a: int, b: int, wall: float, crown: float, sty: Dictionary, night: bool) -> void:
	var tr: Dictionary = w.track
	var P := func(q: float, d: float) -> Vector3: return Tracks.at(tr, q, d)
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var dim := 0.3 if w._voodoo() else 0.0
	var skin: Color = (sty.face as Color).darkened(dim)
	var floor_y: float = w.pal.floor
	var out := wall + 1.4
	for i in range(a, b):
		for s: float in [-1.0, 1.0]:
			var p0: Vector3 = P.call(i, s * out)
			var p1: Vector3 = P.call(i + 1, s * out)
			var n := Vector3(tr.right[i].x, 0, tr.right[i].y) * s
			var hi := Vector3(0, crown + 1.6, 0)
			w.quad(st, Vector3(p0.x, floor_y, p0.z), Vector3(p1.x, floor_y, p1.z), p1 + hi, p0 + hi, skin.darkened(0.08 * ((i / 3) % 2)), n)
			w.quad(st, p0 + hi, p1 + hi, P.call(i + 1, 0.0) + hi, P.call(i, 0.0) + hi, skin.lightened(0.1), Vector3.UP)
			if i % 3 != 0:      # windows in its sides
				for fl in 3:
					var y := 1.6 + fl * 2.7
					var lit := _rand(i, fl + int(s) * 7) < (0.6 if night else 0.12)
					var c := (([Color("ffd86b"), Color("6be3ff"), Color("ff6bd0")][(i + fl) % 3] as Color) * 0.55) if night else (Color("ffdf9a") if lit else Color("44607e"))
					var u0: Vector3 = p0.lerp(p1, 0.12) + n * 0.05 + Vector3(0, y, 0)
					var u1: Vector3 = p0.lerp(p1, 0.88) + n * 0.05 + Vector3(0, y, 0)
					if lit or not night:
						w.quad(gl if night else st, u0, u1, u1 + Vector3(0, 1.5, 0), u0 + Vector3(0, 1.5, 0), c, n)
	# towers on the roof, one after the other
	var rng := RandomNumberGenerator.new()
	rng.seed = a
	var i := a + 7
	while i < b - 6:
		var p: Vector3 = P.call(i, 0.0)
		var d: Vector2 = tr.dir[i]
		var bs := Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP)
		var h := rng.randf_range(12.0, 34.0)
		var wd := out * 2.0 - rng.randf_range(0.0, 4.0)
		var ln := rng.randf_range(16.0, 21.0)
		var c := p + Vector3(0, crown + 1.6, 0)
		var wallc: Color = ([Color("9a6a52"), Color("8f8a86"), Color("6f7f94")][rng.randi() % 3] as Color).darkened(dim) if not night else Color("23274a").lightened(0.06 * rng.randf())
		w.box(st, Transform3D(bs, c + Vector3(0, h / 2.0, 0)), Vector3(wd, h, ln), wallc)
		w.box(st, Transform3D(bs, c + Vector3(0, h + 0.3, 0)), Vector3(wd + 0.8, 0.6, ln + 0.8), wallc.lightened(0.2))
		w.box(st, Transform3D(bs, c + Vector3(1.0, h + 1.8, 0)), Vector3(4.0, 2.6, 4.0), wallc.darkened(0.15))
		for f in 4:
			var fb := bs * Basis(Vector3.UP, f * PI / 2.0)
			var fw := wd if f % 2 == 0 else ln
			var fd := ln if f % 2 == 0 else wd
			for fl in int(h / 3.0):
				for k in int(fw / 3.0):
					var lit := rng.randf() < (0.55 if night else 0.1)
					if night and not lit:
						continue
					var wc := (([Color("ffd86b"), Color("6be3ff"), Color("ff6bd0"), Color("fff2c0")][rng.randi() % 4] as Color) * 0.5) if night else (Color("ffdf9a") if lit else Color("4a6a8c").lightened(0.25 * rng.randf()))
					var x := (k + 0.5) * fw / int(fw / 3.0) - fw / 2.0
					var o := c + fb * Vector3(x, 1.9 + fl * 3.0, fd / 2.0 + 0.05)
					var hx := fb * Vector3(0.85, 0, 0)
					w.quad(gl if night else st, o - hx - Vector3(0, 0.85, 0), o + hx - Vector3(0, 0.85, 0), o + hx + Vector3(0, 0.85, 0), o - hx + Vector3(0, 0.85, 0), wc.darkened(dim), fb * Vector3.BACK)
		i += int(ln / 2.0) + 1
	_mesh(w, st, w._lit)
	_mesh(w, gl, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base := func(_i: int, _d: float) -> float: return (P.call(_i, 0.0) as Vector3).y - 0.5
	portal(w, P, a, -1.0, wall, VH, crown, sty, 2.0, base, false)
	portal(w, P, b, 1.0, wall, VH, crown, sty, 2.0, base, false)

# ---------- all of them ----------

const ROCKY := ["snow", "mountain", "lava", "tropical", "japan"]

static func build(w) -> void:
	var tr: Dictionary = w.track
	var floor_y: float = w.pal.floor
	var limit: float = tr.limit
	var P := func(q: float, d: float) -> Vector3: return Tracks.at(tr, q, d)
	for t in tr.tunnels:
		var a := int(t.a)
		var b := int(t.b)
		var theme: String = w.theme_at((a + b) / 2)
		var sty: Dictionary = STYLES[THEME.get(theme, "rock")]
		var wall: float = float(tr.half) + (Tracks.WALL_IN + 1.0 if tr.edge == "grass" else 1.1)     # (a kart's own width more than where it stops)
		var crown := CROWN + (0.6 if tr.edge == "wall" else 0.0)
		lining(w, P, a, b, wall, VH, crown, sty, tr.half)
		if tr.edge == "wall":
			block(w, a, b, wall, crown, sty, w.is_night())
			continue
		var base := func(i: int, d: float) -> float:
			var y: float = (P.call(i, 0.0) as Vector3).y
			return lerpf(y, floor_y, clampf((absf(d) - limit) / 34.0, 0.0, 1.0))
		var reach := limit + 34.0 - wall - 1.0
		if tr.edge == "fall":        # a crust of rock that stands in the lava
			reach = 13.0
			base = func(i: int, d: float) -> float:
				var y: float = (P.call(i, 0.0) as Vector3).y - 0.6
				return lerpf(y, floor_y - 0.5, clampf((absf(d) - wall - 1.0) / 12.0, 0.0, 1.0))
		var ground := func(i: int) -> Color: return w._pal_at(i).ground if tr.edge != "fall" else Color("2a1c1a")
		hill(w, P, a, b, wall, VH, crown, sty, reach, base, ground, theme in ROCKY, theme == "snow" or theme == "mountain")
		if theme == "egypt":
			_pyramid(w, P, a, b, crown)
		elif tr.edge == "grass":
			_wood(w, P, a, b, wall, crown, sty, reach, base, theme)

## Egypt: the road goes in under a pyramid.
static func _pyramid(w, P: Callable, a: int, b: int, crown: float) -> void:
	var st: SurfaceTool = w.new_st()
	var dim := 0.45 if w._voodoo() else 0.0
	var p: Vector3 = P.call((a + b) / 2, 0.0)
	var d: Vector2 = w.track.dir[(a + b) / 2]
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), Vector3(p.x, p.y + crown + 1.0, p.z))
	var layers := 15
	for k in layers:       # steps of stone, a golden tip
		var sz := 62.0 * (1.0 - float(k) / layers) + 1.0
		w.box(st, xf * Transform3D(Basis.IDENTITY, Vector3(0, k * 3.0 + 1.2, 0)), Vector3(sz * 0.86, 3.05, sz), Color("e6c57a").darkened(dim + 0.06 * (k % 2)) if k < layers - 2 else Color("ffd24a").darkened(dim))
	for s: float in [-1.0, 1.0]:      # its foot on both sides of the road
		var wide := 31.0 * 0.86 - 13.0
		w.box(st, xf * Transform3D(Basis.IDENTITY, Vector3(s * (13.0 + wide / 2.0), -5.5, 0)), Vector3(wide, 11.0, 63.0), Color("dfbd72").darkened(dim))
	_mesh(w, st, w._lit)

## Trees on the hill (the theme's own), so it belongs to the land round it.
static func _wood(w, P: Callable, a: int, b: int, wall: float, crown: float, sty: Dictionary, reach: float, base: Callable, theme: String) -> void:
	var dim := 0.45 if w._voodoo() else 0.0
	var pick: Array = {"meadow": ["CommonTree_3", 6.4, Color("3f9f3f")], "france": ["CommonTree_3", 6.0, Color("6fae3a")], "japan": ["CommonTree_3", 6.0, Color("ffb0cc")], "snow": ["PineTree_Snow_2", 7.0, Color("2f7a55")],
		"mountain": ["PineTree_2", 7.5, Color("2f7a48")], "tropical": ["PalmTree_2", 7.4, Color("3fae52")], "desert": ["PalmTree_2", 7.0, Color("3fae52")], "rome": ["PineTree_2", 7.0, Color("2f6a3e")]}.get(theme, [])
	if pick.is_empty():
		return
	var st: SurfaceTool = w.new_st()
	if not w.plant(st, pick[0], pick[1], dim, pick[2]):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = a
	var xfs: Array = []
	for i in range(a + 3, b - 2, 2):
		var d := rng.randf_range(-reach * 0.8, reach * 0.8)
		var p: Vector3 = P.call(i, d)
		p.y = float(base.call(i, d)) + _hump(d, mini(i - a, b - i), wall, crown, float(sty.hill), reach, i) - 0.3
		var s := rng.randf_range(0.8, 1.3)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	w._place(st, null, xfs)

## The roof over the middle of a long shortcut, and what lies on its floor.
static func over_cut(w, c: Dictionary) -> void:
	if str(c.kind) == "" or int(c.c1) - int(c.c0) < 12:
		return
	var a := int(c.c0)
	var b := int(c.c1)
	var tr: Dictionary = w.track
	var main := posmod(int(c.i0) + int(round(float(a + b) / 2.0 / (int(c.n) - 1) * int(c.span))), int(tr.n))
	var theme: String = w.theme_at(main)
	var sty: Dictionary = STYLES[CUT_STYLE.get(str(c.kind), "rock")]
	if str(c.kind) == "cave" and theme == "tropical":
		sty = STYLES.sea
	elif str(c.kind) == "cave" and theme == "japan":
		sty = STYLES.shrine
	var P := func(q: float, d: float) -> Vector3: return Tracks.at_cut(c, q, d)
	var half: float = c.half
	var wall := half + 0.75
	var vh := 1.5
	var crown := 5.9
	lining(w, P, a, b, wall, vh, crown, sty, half)
	# its floor
	var st: SurfaceTool = w.new_st()
	var wet: SurfaceTool = w.new_st()
	var slime := Color("6fcf3a") if not w._voodoo() else Color("b48cff")
	for j in range(a, b):
		var c0 := _tone(sty, bright(j, j - a, b - j))
		var c1 := _tone(sty, bright(j + 1, j + 1 - a, b - j - 1))
		var f0: Color = (sty.wall as Color) * c0 * 0.85
		var f1: Color = (sty.wall as Color) * c1 * 0.85
		f0.a = 1.0
		f1.a = 1.0
		_q(st, [P.call(j, -half) + Vector3(0, 0.09, 0), P.call(j, half) + Vector3(0, 0.09, 0), P.call(j + 1, half) + Vector3(0, 0.09, 0), P.call(j + 1, -half) + Vector3(0, 0.09, 0)], [f0, f0, f1, f1],
			[Vector2(j * 2.0, 20.0), Vector2(j * 2.0, 20.0 + half * 2.0), Vector2(j * 2.0 + 2.0, 20.0 + half * 2.0), Vector2(j * 2.0 + 2.0, 20.0)])
		if str(c.kind) in ["sewer", "drain"]:      # a gutter down the middle, pipes along the walls
			var g0 := 0.75 + 0.12 * sin(j * 0.9)
			var g1 := 0.75 + 0.12 * sin((j + 1) * 0.9)
			var k0: Color = slime * (0.22 + 0.4 * c0.g)
			w.quad(wet, P.call(j, -g0) + Vector3(0, 0.12, 0), P.call(j, g0) + Vector3(0, 0.12, 0), P.call(j + 1, g1) + Vector3(0, 0.12, 0), P.call(j + 1, -g1) + Vector3(0, 0.12, 0), k0, Vector3.UP)
			if str(c.kind) == "sewer":
				for pipe in [[-1.0, 1.7, 0.2, Color("b5602a")], [1.0, 2.2, 0.15, Color("4a8a9a")]]:
					var p0: Vector3 = P.call(j, float(pipe[0]) * (wall - 0.3)) + Vector3(0, pipe[1], 0)
					var p1: Vector3 = P.call(j + 1, float(pipe[0]) * (wall - 0.3)) + Vector3(0, pipe[1], 0)
					var pc: Color = (pipe[3] as Color) * c0
					pc.a = 1.0
					for e in 5:
						var e0 := TAU * e / 5.0
						var e1 := TAU * (e + 1) / 5.0
						var o0 := Vector3(0, sin(e0), 0) * float(pipe[2]) + (p1 - p0).normalized().cross(Vector3.UP) * cos(e0) * float(pipe[2])
						var o1 := Vector3(0, sin(e1), 0) * float(pipe[2]) + (p1 - p0).normalized().cross(Vector3.UP) * cos(e1) * float(pipe[2])
						var sh := pc.darkened(0.3 - 0.3 * sin(e0))
						_q(st, [p0 + o0, p1 + o0, p1 + o1, p0 + o1], [sh, sh, sh, sh], [Vector2.ZERO, Vector2(2, 0), Vector2(2, 0.3), Vector2(0, 0.3)])
	_mesh(w, st, _material(w, 0 if int(sty.kind) in [0, 3] else (5 if int(sty.kind) in [1, 5] else int(sty.kind)))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(w, wet, w._glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# over it
	var floor_y: float = w.pal.floor
	var base := func(j: int, d: float) -> float:
		var y: float = (P.call(j, 0.0) as Vector3).y
		return lerpf(y, floor_y, clampf((absf(d) - half) / 11.0, 0.0, 1.0))
	var reach := 11.0 - 0.75 - 1.0
	if tr.edge == "fall":
		reach = 4.0
		base = func(j: int, d: float) -> float: return (P.call(j, 0.0) as Vector3).y - 0.8 - clampf(absf(d) - wall, 0.0, 6.0) * 0.6
	elif tr.edge == "wall":
		reach = 7.0
		base = func(_j: int, _d: float) -> float: return floor_y
	var ground := func(j: int) -> Color:
		if tr.edge == "fall":
			return Color("2a1c1a")
		if tr.edge == "wall":      # a concrete back between the houses
			return (Color("7a7e88") if not w.is_night() else Color("2c3050")).darkened(0.3 if w._voodoo() else 0.0)
		return w._pal_at(posmod(int(c.i0) + int(round(float(j) / (int(c.n) - 1) * int(c.span))), int(tr.n))).ground
	hill(w, P, a, b, wall, vh, crown, sty, reach, base, ground, theme in ROCKY, theme == "snow" or theme == "mountain")

## A mesh of its own; on phones and weak PCs it is not drawn from the other side of the track.
static func _mesh(w, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = w._mesh(st, mat)
	if w.quality < 2 and mi.mesh != null:
		mi.visibility_range_end = mi.mesh.get_aabb().size.length() * 0.5 + 380.0
	return mi
