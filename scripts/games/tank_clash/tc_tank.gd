extends RefCounted

## Tank Clash's tank, made in code (graphics pass 2026-12-30): sloped hull, tracks link by link, road wheels,
## turret with cupola, gun with sleeve and muzzle brake, tools, spare links, cloth flag. Three moving parts,
## one mesh each (hull, turret, gun). Sizes follow the engine's hit zones: tracks to TRACK_H, hull above, turret
## round TURRET_Y. Each corner carries UV = (what it is made of, how worn its edge is), colour = (shade, -, -, sway).

const Land = preload("res://scripts/games/tank_clash/tc_land.gd")
const PAINT := 0.0
const STEEL := 1.0
const RUBBER := 2.0
const TRIM := 3.0      # the tank's second colour, lit from inside
const LAMP := 4.0
const CANVAS := 5.0

const BODY := """
shader_type spatial;
render_mode diffuse_lambert;
uniform vec4 body : source_color;
uniform vec4 trim : source_color;
uniform vec4 mud : source_color;
uniform vec4 sky : source_color = vec4(0.6, 0.75, 0.9, 1.0);
uniform float camo = 1.0;      // 0 = one plain colour
uniform float shine = 0.0;     // 1 = gold plate, chrome
uniform float mud_y = 0.75;    // splashed up to here (own height)
uniform float burnt = 0.0;     // 0 whole .. 1 a wreck
uniform float ember = 0.0;     // how much still glows; goes out after a while
uniform float glow = 0.9;      // how bright the second colour is
uniform float rim = 0.3;
uniform float edge = 0.0;      // Skull mode: panel edges in the second colour
uniform float seed = 0.0;
#noise
varying vec3 op;
varying vec3 on;
varying vec2 what;
varying float tone;
void vertex() {
	op = VERTEX; on = NORMAL; what = UV; tone = COLOR.r;
	float s = (1.0 - COLOR.a);
	VERTEX.x += (sin(TIME * 3.1) * 0.05 + sin(TIME * 7.3) * 0.012) * s * s;   // the aerials
	VERTEX.z += sin(TIME * 2.3 + 1.0) * 0.06 * s * s;
}
void fragment() {
	vec3 b = abs(on); b *= b; b /= (b.x + b.y + b.z);
	vec3 q = op + seed;
	float big = tx(q.zy * 0.115) * b.x + tx(q.xz * 0.115) * b.y + tx(q.xy * 0.115) * b.z;
	float fine = tx(q.zy * 0.8) * b.x + tx(q.xz * 0.8) * b.y + tx(q.xy * 0.8) * b.z;
	float grit = tx((q.zy + q.xz + q.xy) * 1.7);
	int k = int(what.x + 0.5);
	vec3 col = body.rgb;
	float rough = 0.68;
	float metal = 0.0;
	vec3 lit = vec3(0.0);
	float worn = what.y * smoothstep(0.42, 0.62, fine + (grit - 0.5) * 0.5);
	if (k == 0 || k == 3) {
		// Three-tone camouflage out of the paint's own colour.
		vec3 dark = body.rgb * vec3(0.5, 0.47, 0.42);
		vec3 pale = mix(body.rgb * 1.35, vec3(0.62, 0.55, 0.4) * (0.4 + dot(body.rgb, vec3(0.6))), 0.4);
		float other = tx((q.zy * b.x + q.xz * b.y + q.xy * b.z) * 0.15 + 0.41);
		col = mix(col, dark, smoothstep(0.525, 0.545, big) * camo);
		col = mix(col, pale, smoothstep(0.55, 0.57, other) * (1.0 - smoothstep(0.525, 0.545, big)) * camo);
		if (k == 3) { col = trim.rgb; lit = trim.rgb * glow * (0.75 + 0.5 * fine); worn *= 0.4; }
		col *= 0.8 + 0.4 * fine;
		// Streaks of rain and dust down the sides, chipped paint along the edges.
		float run = tx(vec2((q.x + q.z) * 1.3, q.y * 0.12));
		col *= 1.0 - 0.3 * smoothstep(0.52, 0.7, run) * (1.0 - b.y);
		col = mix(col, vec3(0.44, 0.42, 0.4), worn * (1.0 - shine) * 0.85);
		metal = mix(worn * 0.6, 0.55, shine);
		if (shine > 0.0) {      // polished: the sky, the bright line of the horizon and the dark ground, seen in the plate
			vec3 m = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
			float up = m.y + (fine - 0.5) * 0.16;
			vec3 seen = mix(vec3(0.16, 0.13, 0.1), sky.rgb * 0.95, smoothstep(-0.12, 0.1, up));
			seen += vec3(1.0, 0.97, 0.9) * exp(-pow((up - 0.13) / 0.1, 2.0)) * 0.75 + vec3(0.35) * smoothstep(0.6, 1.0, up);
			vec3 tint = body.rgb / max(max(body.r, max(body.g, body.b)), 0.01);
			lit += seen * tint * tint * shine * (k == 0 ? 0.6 : 0.12);
			col *= 0.6;
		}
		rough = mix(0.66 - 0.2 * worn + 0.15 * (fine - 0.5), 0.24 + 0.3 * (fine - 0.3), shine);
	} else if (k == 1) {
		col = vec3(0.115, 0.115, 0.125) * (0.7 + 0.7 * fine) + worn * 0.2;
		metal = 0.6; rough = 0.5;
	} else if (k == 2) {
		col = vec3(0.05, 0.05, 0.052) * (0.7 + 0.8 * fine);
		rough = 0.95;
	} else if (k == 4) {
		float ring = 0.6 + 0.4 * sin(op.y * 160.0); col = vec3(0.34, 0.36, 0.37) * ring; lit = vec3(1.0, 0.8, 0.42) * (glow > 1.0 ? 1.2 : 0.16); rough = 0.12;
	} else {
		col = vec3(0.3, 0.27, 0.18) * (0.6 + 0.8 * fine) * (0.85 + 0.15 * sin(op.y * 60.0 + op.z * 60.0)); rough = 1.0;
	}
	col *= tone;
	float dirt = smoothstep(mud_y, mud_y - 0.6, op.y + (big - 0.5) * 1.1 + (fine - 0.5) * 0.4);
	dirt = max(dirt * 0.85, smoothstep(0.62, 0.8, big + (fine - 0.5) * 0.5) * b.y * 0.35 * step(on.y, 2.0));
	if (k == 4) { dirt *= 0.3; }
	col = mix(col, mud.rgb * (0.5 + 0.75 * grit), dirt);
	metal *= 1.0 - dirt;
	rough = mix(rough, 0.95, dirt);
	lit *= 1.0 - dirt * 0.8;
	// Fire damage: soot that spreads, then embers in the cracks.
	float soot = smoothstep(1.0 - burnt * 1.05, 1.18 - burnt * 1.05, big * 0.9 + fine * 0.35);
	col = mix(col, vec3(0.028, 0.025, 0.024) * (0.6 + fine), soot * 0.93);
	metal *= 1.0 - soot; rough = mix(rough, 0.92, soot); lit *= 1.0 - soot;
	lit += vec3(1.0, 0.24, 0.03) * ember * smoothstep(0.03, 0.0, abs(big - 0.5)) * smoothstep(0.45, 0.7, fine) * (0.7 + 0.5 * sin(TIME * 3.0 + op.x * 5.0));
	lit += trim.rgb * edge * what.y * 1.1 * (1.0 - soot);
	float back = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.12, 1.0);
	SPECULAR = 0.45;
	EMISSION = lit + sky.rgb * back * rim * (1.0 - 0.7 * soot);
}
"""
## The dark line round the tank, thicker far away: it has to stand out from the land (owner 2026-12-09).
const LINE := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 tone : source_color = vec4(0.03, 0.03, 0.04, 1.0);
void vertex() {
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	VERTEX += NORMAL * (0.006 + d * 0.00062);
}
void fragment() { ALBEDO = tone.rgb; }
"""
const CLOTH := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec4 c0 : source_color;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform int kind = 0;      // 0 stripes across, 1 stripes up, 2 chequered
uniform float blow = 1.0;
void vertex() {
	float d = UV.x;
	float w = sin(TIME * (4.0 + blow * 2.0) - d * 6.0) * 0.13 * d + sin(TIME * 9.0 - d * 11.0 + UV.y * 2.0) * 0.03 * d;
	VERTEX.x += w;
	VERTEX.y -= d * d * 0.16 / (0.5 + blow);
	NORMAL = normalize(vec3(1.0, 0.0, cos(TIME * (4.0 + blow * 2.0) - d * 6.0) * 0.7 * d));
}
void fragment() {
	vec3 c;
	if (kind == 2) {
		c = mod(floor(UV.x * 5.0) + floor(UV.y * 3.0), 2.0) < 0.5 ? c0.rgb : c1.rgb;
	} else {
		float t = (kind == 0 ? UV.y : UV.x) * 3.0;
		c = t < 1.0 ? c0.rgb : (t < 2.0 ? c1.rgb : c2.rgb);
	}
	ALBEDO = c * (0.86 + 0.14 * sin(UV.x * 90.0) * sin(UV.y * 60.0));
	ROUGHNESS = 0.95;
	BACKLIGHT = c * 0.45;
}
"""

## How the Shop paints wear: "camo" 0..1, "shine" 1 = polished metal. By paint id; the rest are camo 1.
const LOOKS := {"arctic": {"camo": 0.55}, "black": {"camo": 0.5}, "pink": {"camo": 0.45}, "gold": {"camo": 0.0, "shine": 1.0}, "chrome": {"camo": 0.0, "shine": 1.0}, "rust": {"camo": 0.8}}

static var _parts: Dictionary = {}

## A box with its edges cut off, so they catch the light: middle, half sizes, cut.
static func _bevel(g, at: Vector3, half: Vector3, cut: float, what: float, tone := 1.0, b := Basis.IDENTITY) -> void:
	var col := Color(tone, 1, 1, 1)
	var h := half - Vector3.ONE * cut
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[i] = s
			var q: Array = []
			for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[i] = s * half[i]; p[j] = e[0] * h[j]; p[k] = e[1] * h[k]
				q.append(at + b * p)
			g.quad(q[0], q[1], q[2], q[3], b * n, col, Vector2(what, 0.0))
			for t in [-1.0, 1.0]:          # the cut edge between faces i and j
				var n2 := n
				n2[j] = t
				var r: Array = []
				for e in [-1.0, 1.0]:
					var p := Vector3.ZERO
					p[i] = s * half[i]; p[j] = t * h[j]; p[k] = e * h[k]
					var p2 := Vector3.ZERO
					p2[i] = s * h[i]; p2[j] = t * half[j]; p2[k] = e * h[k]
					r.append([at + b * p, at + b * p2])
				g.quad(r[0][0], r[1][0], r[1][1], r[0][1], b * n2, col, Vector2(what, 1.0))
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				g.face(at + b * Vector3(x * half.x, y * h.y, z * h.z), at + b * Vector3(x * h.x, y * half.y, z * h.z), at + b * Vector3(x * h.x, y * h.y, z * half.z), b * Vector3(x, y, z), col, Vector2(what, 1.0))

## A side view (z, y) pulled out across x0..x1, edges worn.
static func _slab(g, side: Array, x0: float, x1: float, what: float, tone := 1.0) -> void:
	var col := Color(tone, 1, 1, 1)
	var mid := Vector2.ZERO
	for p in side:
		mid += (p as Vector2) / side.size()
	var cut := 0.035
	for k in side.size():
		var a: Vector2 = side[k]
		var b: Vector2 = side[(k + 1) % side.size()]
		var out := (a + b) * 0.5 - mid
		var nn := Vector2(b.y - a.y, a.x - b.x).normalized()
		if nn.dot(out) < 0.0:
			nn = -nn
		var o3 := Vector3(0, nn.y, nn.x)
		g.quad(Vector3(x0 + cut, a.y, a.x), Vector3(x1 - cut, a.y, a.x), Vector3(x1 - cut, b.y, b.x), Vector3(x0 + cut, b.y, b.x), o3, col, Vector2(what, 0.0))
		var ia := a + (mid - a).normalized() * cut
		var ib := b + (mid - b).normalized() * cut
		for s in [[x0, x0 + cut, -1.0], [x1, x1 - cut, 1.0]]:
			g.quad(Vector3(s[1], a.y, a.x), Vector3(s[1], b.y, b.x), Vector3(s[0], ib.y, ib.x), Vector3(s[0], ia.y, ia.x), o3 + Vector3(s[2], 0, 0), col, Vector2(what, 1.0))
			if k > 0 and k < side.size() - 1:
				var f: Vector2 = side[0] + (mid - side[0]).normalized() * cut
				g.face(Vector3(s[0], f.y, f.x), Vector3(s[0], ia.y, ia.x), Vector3(s[0], ib.y, ib.x), Vector3(s[2], 0, 0), col, Vector2(what, 0.0))

## A shape turned round an axis: rings = [[along, radius, material, tone, worn], ...].
static func _turned(g, at: Vector3, axis: Vector3, rings: Array, segs: int, smooth := true) -> void:
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var dl: float = b[0] - a[0]
		var dr: float = b[1] - a[1]
		var tilt := Vector2(dl, -dr).normalized()     # radial, along
		if tilt == Vector2.ZERO:
			continue
		var t := Vector2(b[2], b[4] if b.size() > 4 else 0.0)
		var col := Color(b[3], 1, 1, 1)
		for k in segs:
			var d0 := x * cos(TAU * k / segs) + y * sin(TAU * k / segs)
			var d1 := x * cos(TAU * (k + 1) / segs) + y * sin(TAU * (k + 1) / segs)
			var p := [at + axis * a[0] + d0 * a[1], at + axis * a[0] + d1 * a[1], at + axis * b[0] + d1 * b[1], at + axis * b[0] + d0 * b[1]]
			var n0 := d0 * tilt.x + axis * tilt.y
			var n1 := d1 * tilt.x + axis * tilt.y
			if not smooth:
				n0 = (n0 + n1).normalized()
				n1 = n0
			var nn := [n0, n1, n1, n0]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var cr: Vector3 = (p[tri[2]] - p[tri[0]]).cross(p[tri[1]] - p[tri[0]])
				if cr.length_squared() < 1e-14:
					continue
				var o: Array = tri if cr.dot(n0 + n1) > 0.0 else [tri[0], tri[2], tri[1]]
				for q in o:
					g.corner(p[q], nn[q], col, t)

## The mesh as [what is drawn, the same skin with soft normals for the dark line round it].
static func _finish(g) -> Array:
	var sum: Dictionary = {}
	for i in g.v.size():
		var key: Vector3 = (g.v[i] as Vector3).snappedf(0.004)
		sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + g.n[i]
	var line = Land.Geo.new()
	for i in g.v.size():
		var nn: Vector3 = (sum[(g.v[i] as Vector3).snappedf(0.004)] as Vector3).normalized()
		line.corner(g.v[i], nn if nn != Vector3.ZERO else g.n[i], Color.WHITE)
	return [g.mesh(), line.mesh()]

static func part(name: String, engine) -> Array:
	if not _parts.has(name):
		var g = Land.Geo.new()
		match name:
			"hull":
				_make_hull(g, engine)
			"turret":
				_make_turret(g, engine)
			"gun":
				_make_gun(g)
			"drone":
				_make_drone(g)
		_parts[name] = _finish(g)
	return _parts[name]

static func _make_hull(g, engine) -> void:
	var th: float = engine.TRACK_H
	var top: float = th + engine.HULL.y          # 1.15
	# Lower hull between the tracks, upper hull over them with a long sloped nose.
	_slab(g, [Vector2(-1.55, 0.24), Vector2(-1.68, 0.62), Vector2(1.72, 0.62), Vector2(1.8, 0.5), Vector2(1.4, 0.22)], -0.82, 0.82, PAINT, 0.75)
	_slab(g, [Vector2(-1.72, 0.62), Vector2(-1.68, 0.98), Vector2(-1.5, top - 0.02), Vector2(0.72, top), Vector2(1.82, 0.74), Vector2(1.74, 0.62)], -1.06, 1.06, PAINT)
	for sx in [-1.0, 1.0]:
		var tx: float = sx * 1.12
		# Boxes over the tracks, the track guards and their flaps.
		_slab(g, [Vector2(-1.5, 0.66), Vector2(-1.5, 0.92), Vector2(-1.38, 0.97), Vector2(0.35, 0.97), Vector2(0.62, 0.8), Vector2(0.62, 0.66)], sx * 1.05 if sx > 0.0 else -1.36, 1.36 if sx > 0.0 else -1.05, PAINT, 0.96)
		_bevel(g, Vector3(tx + sx * 0.02, 0.645, 0.0), Vector3(0.3, 0.025, 1.78), 0.012, PAINT, 0.9)
		for e in [[1.86, 0.5], [-1.86, -0.5]]:
			_bevel(g, Vector3(tx + sx * 0.02, 0.57, e[0]), Vector3(0.3, 0.02, 0.15), 0.01, PAINT, 0.85, Basis(Vector3.RIGHT, e[1]))
		# Side plates, one lost.
		for k in 4:
			if not (sx > 0.0 and k == 3):
				_bevel(g, Vector3(sx * 1.42, 0.5, -1.17 + k * 0.78), Vector3(0.02, 0.15, 0.37), 0.012, PAINT, 0.92, Basis(Vector3.BACK, sx * 0.07))
		# The stripe in the tank's second colour.
		g.box(Vector3(sx * 1.365, 0.695, -0.52), Vector3(0.012, 0.022, 0.84), Basis.IDENTITY, Color(1, 1, 1, 1), Vector2(TRIM, 0.3))
		# The track: links on a loop round the wheels.
		var loop := _track_loop()
		var links := 50
		var long := 0.0
		for k in loop.size() - 1:
			long += (loop[k + 1] as Vector2).distance_to(loop[k])
		for k in links:
			var here := _along(loop, long * k / links)
			var next := _along(loop, long * (k + 0.5) / links)
			var d := (next - here).normalized()
			var up := Vector2(-d.y, d.x)
			var b := Basis(Vector3.RIGHT, Vector3(0, up.y, up.x), Vector3(0, d.y, d.x))
			g.box(Vector3(tx, here.y, here.x), Vector3(0.265, 0.022, long / links * 0.43), b, Color(0.9 if k % 2 == 0 else 0.75, 1, 1, 1), Vector2(STEEL, 0.5))
			var out := here + up * 0.034
			g.box(Vector3(tx, out.y, out.x), Vector3(0.25, 0.018, 0.018), b, Color(0.6, 1, 1, 1), Vector2(STEEL, 1.0))
		# Wheels: rubber tyre, dished steel, hub.
		for w in 5:
			_wheel(g, Vector3(tx, 0.25, -1.06 + w * 0.53), sx, 0.205, PAINT)
		_wheel(g, Vector3(tx, 0.33, 1.5), sx, 0.22, STEEL)
		_wheel(g, Vector3(tx, 0.33, -1.5), sx, 0.22, STEEL)
		for w in 3:
			_turned(g, Vector3(tx - sx * 0.2, 0.52, -0.8 + w * 0.8), Vector3(sx, 0, 0), [[0.0, 0.0, STEEL, 0.8], [0.0, 0.06, STEEL, 0.8], [0.4, 0.06, STEEL, 0.8], [0.4, 0.0, STEEL, 0.9]], 8)
		# Headlamp with its guard, tow hook, exhaust with a burnt end, rear lamp.
		_turned(g, Vector3(sx * 0.86, 1.0, 1.24), Vector3(0, 0, 1), [[-0.08, 0.0, STEEL, 0.9], [-0.06, 0.07, STEEL, 0.9], [0.05, 0.095, STEEL, 0.9, 1.0], [0.05, 0.08, LAMP, 1.0], [0.065, 0.0, LAMP, 1.0]], 12)
		for s in [-0.13, 0.13]:
			g.bar(Vector3(sx * 0.86 + s, 0.9, 1.35), Vector3(sx * 0.86 + s, 1.13, 1.33), 0.012, 0.012, 5, Color(1, 1, 1, 1), Vector2(STEEL, 0.6))
		g.bar(Vector3(sx * 0.86 - 0.13, 1.13, 1.33), Vector3(sx * 0.86 + 0.13, 1.13, 1.33), 0.012, 0.012, 5, Color(1, 1, 1, 1), Vector2(STEEL, 0.6))
		_turned(g, Vector3(sx * 0.55, 0.52, 1.84), Vector3(sx, 0, 0), [[-0.05, 0.03, STEEL, 0.8], [-0.05, 0.08, STEEL, 0.9, 1.0], [0.05, 0.08, STEEL, 0.9], [0.05, 0.03, STEEL, 0.8, 1.0]], 10)
		_turned(g, Vector3(sx * 0.62, 0.9, -1.62), Vector3(0, 0.35, -1).normalized(), [[0.0, 0.1, STEEL, 0.8], [0.3, 0.1, STEEL, 0.7, 1.0], [0.3, 0.075, STEEL, 0.3], [0.1, 0.07, STEEL, 0.1]], 12)
		g.box(Vector3(sx * 0.98, 0.86, -1.72), Vector3(0.05, 0.03, 0.02), Basis.IDENTITY, Color(1, 1, 1, 1), Vector2(TRIM, 0.0))
		# Jerrycans at the back.
		_bevel(g, Vector3(sx * 0.26, 0.84, -1.8), Vector3(0.15, 0.2, 0.08), 0.025, PAINT, 0.7)
		g.box(Vector3(sx * 0.26, 0.84, -1.885), Vector3(0.09, 0.02, 0.006), Basis(Vector3.BACK, 0.7), Color(0.6, 1, 1, 1), Vector2(PAINT, 1.0))
	# Engine deck: grilles; driver's hatch; spare links and a tow cable on the nose; tools along the side.
	for sx in [-0.42, 0.42]:
		_bevel(g, Vector3(sx, top + 0.012, -1.02), Vector3(0.34, 0.025, 0.34), 0.012, PAINT, 0.95)
		for k in 7:
			g.box(Vector3(sx, top + 0.043, -1.27 + k * 0.083), Vector3(0.28, 0.01, 0.022), Basis(Vector3.RIGHT, 0.5), Color(0.55, 1, 1, 1), Vector2(STEEL, 0.7))
	_turned(g, Vector3(0.5, 1.0, 0.98), Vector3(0, 0.95, 0.35).normalized(), [[0.0, 0.21, PAINT, 0.9], [0.07, 0.2, PAINT, 0.95, 1.0], [0.09, 0.16, PAINT, 1.0], [0.09, 0.0, PAINT, 1.0]], 14)
	var slope := Basis(Vector3.RIGHT, 0.355)
	for k in 4:
		_bevel(g, Vector3(-0.72 + k * 0.17, 0.985, 1.19), Vector3(0.075, 0.03, 0.15), 0.012, STEEL, 0.9, slope)
	var rope: Array = [Vector3(-0.95, 0.77, 1.76), Vector3(-0.6, 0.83, 1.62), Vector3(0.0, 0.85, 1.58), Vector3(0.6, 0.83, 1.62), Vector3(0.95, 0.77, 1.76)]
	for k in rope.size() - 1:
		g.bar(rope[k], rope[k + 1], 0.022, 0.022, 6, Color(1.1, 1, 1, 1), Vector2(STEEL, 0.8))
	g.bar(Vector3(-0.98, 1.0, -1.2), Vector3(-0.98, 1.0, 0.15), 0.02, 0.02, 6, Color(1, 1, 1, 1), Vector2(CANVAS, 0.0))
	_bevel(g, Vector3(-0.98, 1.0, 0.24), Vector3(0.08, 0.015, 0.13), 0.008, STEEL, 1.0)
	_bevel(g, Vector3(1.21, 1.03, -0.95), Vector3(0.12, 0.08, 0.3), 0.03, CANVAS, 1.0)
	g.bar(Vector3(-1.21, 1.04, -1.25), Vector3(-1.21, 1.04, -0.45), 0.085, 0.085, 8, Color(0.9, 1, 1, 1), Vector2(CANVAS, 0.0), true)

static func _wheel(g, at: Vector3, sx: float, rad: float, what: float) -> void:
	_turned(g, at, Vector3(sx, 0, 0), [[-0.2, 0.0, STEEL, 0.5], [-0.2, rad, RUBBER, 1.0], [0.22, rad, RUBBER, 1.0], [0.22, rad * 0.8, RUBBER, 1.2],
		[0.17, rad * 0.74, what, 0.6, 1.0], [0.19, rad * 0.42, what, 0.9], [0.25, rad * 0.32, what, 0.95, 1.0], [0.26, 0.0, what, 1.0]], 16)
	for k in 6:
		var a := TAU * k / 6.0
		g.box(at + Vector3(sx * 0.19, sin(a) * rad * 0.57, cos(a) * rad * 0.57), Vector3(0.012, 0.018, 0.018), Basis.IDENTITY, Color(0.8, 1, 1, 1), Vector2(STEEL, 1.0))

## The way of the track in side view (z, y), front wheel up and over the top to the back.
static func _track_loop() -> Array:
	var out: Array = [Vector2(-1.18, 0.035), Vector2(1.18, 0.035)]
	for k in 9:
		var a := lerpf(-PI / 2.0 + 0.5, PI / 2.0, k / 8.0)
		out.append(Vector2(1.5 + cos(a) * 0.255, 0.33 + sin(a) * 0.255))
	out.append(Vector2(0.8, 0.565))
	out.append(Vector2(0.4, 0.55))
	out.append(Vector2(0.0, 0.565))
	out.append(Vector2(-0.4, 0.55))
	out.append(Vector2(-0.8, 0.565))
	for k in 9:
		var a := lerpf(PI / 2.0, PI * 1.5 - 0.5, k / 8.0)
		out.append(Vector2(-1.5 + cos(a) * 0.255, 0.33 + sin(a) * 0.255))
	out.append(Vector2(-1.18, 0.035))
	return out

static func _along(loop: Array, d: float) -> Vector2:
	for k in loop.size() - 1:
		var s := (loop[k + 1] as Vector2).distance_to(loop[k])
		if d <= s:
			return (loop[k] as Vector2).lerp(loop[k + 1], d / maxf(s, 1e-5))
		d -= s
	return loop[loop.size() - 1]

## A plate seen from above (x, z), from y0 up to y1 where it is `top` times as wide.
static func _plate(g, plan: Array, y0: float, y1: float, top: float, back: float, what: float, tone := 1.0, lid := true) -> void:
	var col := Color(tone, 1, 1, 1)
	var n := plan.size()
	var lip := 0.03
	var at := func(p: Vector2, s: float, y: float) -> Vector3: return Vector3(p.x * s, y, p.y * s + back * (y - y0) / (y1 - y0))
	for k in n:
		var a: Vector2 = plan[k]
		var b: Vector2 = plan[(k + 1) % n]
		var m := (a + b) * 0.5
		var out := Vector3(m.x, 0.35, m.y)
		g.quad(at.call(a, 1.0, y0), at.call(b, 1.0, y0), at.call(b, top, y1 - lip), at.call(a, top, y1 - lip), out, col, Vector2(what, 0.0))
		g.quad(at.call(a, top, y1 - lip), at.call(b, top, y1 - lip), at.call(b, top * 0.95, y1), at.call(a, top * 0.95, y1), out + Vector3.UP, col, Vector2(what, 1.0))
		if lid:
			g.face(at.call(a, top * 0.95, y1), at.call(b, top * 0.95, y1), Vector3(0, y1 + 0.015, back), Vector3.UP, col, Vector2(what, 0.0))
		g.face(at.call(a, 1.0, y0), at.call(b, 1.0, y0), Vector3(0, y0, 0), Vector3.DOWN, Color(0.4, 1, 1, 1), Vector2(what, 0.0))

static func _make_turret(g, _engine) -> void:
	# (own height 0 = 1.25 m above the ground)
	_turned(g, Vector3(0, -0.12, 0), Vector3.UP, [[0.0, 0.74, STEEL, 0.7], [0.07, 0.74, STEEL, 0.8, 1.0]], 24)
	var plan: Array = [Vector2(0.36, 0.78), Vector2(0.74, 0.42), Vector2(0.8, -0.3), Vector2(0.62, -0.98), Vector2(-0.62, -0.98), Vector2(-0.8, -0.3), Vector2(-0.74, 0.42), Vector2(-0.36, 0.78)]
	_plate(g, plan, -0.05, 0.4, 0.76, -0.06, PAINT)
	# The band in the second colour, standing off the sides.
	for sx in [-1.0, 1.0]:
		g.quad(Vector3(sx * 0.775, 0.0, 0.3), Vector3(sx * 0.83, 0.0, -0.28), Vector3(sx * 0.79, 0.1, -0.29), Vector3(sx * 0.74, 0.1, 0.27), Vector3(sx, 0.3, 0), Color(1, 1, 1, 1), Vector2(TRIM, 0.3))
		# Smoke launchers.
		for k in 3:
			var p := Vector3(sx * (0.66 + 0.02 * k), 0.2, 0.4 - k * 0.13)
			_turned(g, p, Vector3(sx * 0.75, 0.55, 0.6).normalized(), [[0.0, 0.0, STEEL, 0.8], [0.0, 0.045, STEEL, 0.8], [0.2, 0.045, STEEL, 0.9, 1.0], [0.2, 0.03, STEEL, 0.2], [0.14, 0.0, STEEL, 0.1]], 8)
		# Grab rail.
		g.bar(Vector3(sx * 0.72, 0.3, -0.2), Vector3(sx * 0.6, 0.3, -0.75), 0.012, 0.012, 5, Color(1, 1, 1, 1), Vector2(STEEL, 0.7))
		# Aerials: base and whip (they sway: colour alpha runs out along them).
		var foot := Vector3(sx * 0.42, 0.38, -0.66)
		_turned(g, foot, Vector3.UP, [[0.0, 0.05, STEEL, 0.8], [0.1, 0.035, STEEL, 0.9, 1.0], [0.1, 0.0, STEEL, 0.9]], 8)
		var tall := 1.5 if sx > 0.0 else 1.05
		for q in 5:
			for w in 3:
				var d0 := Vector3(cos(TAU * w / 3.0), 0, sin(TAU * w / 3.0))
				var d1 := Vector3(cos(TAU * (w + 1) / 3.0), 0, sin(TAU * (w + 1) / 3.0))
				var u0 := q / 5.0
				var u1 := (q + 1) / 5.0
				var r0 := lerpf(0.014, 0.006, u0)
				var r1 := lerpf(0.014, 0.006, u1)
				var pts := [[d0 * r0, u0], [d1 * r0, u0], [d1 * r1, u1], [d0 * r0, u0], [d1 * r1, u1], [d0 * r1, u1]]
				if ((pts[2][0] + Vector3.UP * tall * u1 - pts[0][0] - Vector3.UP * tall * u0) as Vector3).cross(pts[1][0] - pts[0][0]).dot(d0 + d1) < 0.0:
					pts = [pts[0], pts[2], pts[1], pts[3], pts[5], pts[4]]
				for e in pts:
					g.corner(foot + Vector3(0, 0.1 + tall * float(e[1]), 0) + e[0], (d0 + d1).normalized(), Color(0.7, 1, 1, 1.0 - float(e[1])), Vector2(STEEL, 0.0))
	# Commander's cupola with vision blocks and an open-look lid, loader's hatch, sight, roof gun.
	_turned(g, Vector3(-0.3, 0.38, -0.24), Vector3.UP, [[0.0, 0.27, PAINT, 0.85], [0.12, 0.25, PAINT, 0.95, 1.0], [0.14, 0.21, PAINT, 1.0], [0.17, 0.2, PAINT, 0.9, 1.0], [0.19, 0.0, PAINT, 1.0]], 18)
	for k in 8:
		var a := TAU * k / 8.0
		g.box(Vector3(-0.3 + cos(a) * 0.262, 0.45, -0.24 + sin(a) * 0.262), Vector3(0.012, 0.028, 0.05), Basis(Vector3.UP, -a), Color(1, 1, 1, 1), Vector2(STEEL, 0.4))
	_turned(g, Vector3(0.32, 0.39, -0.34), Vector3.UP, [[0.0, 0.2, PAINT, 0.85], [0.05, 0.19, PAINT, 0.95, 1.0], [0.055, 0.0, PAINT, 1.0]], 16)
	_bevel(g, Vector3(0.34, 0.45, 0.2), Vector3(0.1, 0.09, 0.12), 0.02, PAINT, 0.9)
	g.box(Vector3(0.34, 0.47, 0.322), Vector3(0.07, 0.04, 0.004), Basis.IDENTITY, Color(1, 1, 1, 1), Vector2(TRIM, 0.0))
	g.bar(Vector3(0.32, 0.43, -0.3), Vector3(0.32, 0.6, -0.16), 0.02, 0.02, 6, Color(1, 1, 1, 1), Vector2(STEEL, 0.3))
	_bevel(g, Vector3(0.32, 0.63, -0.12), Vector3(0.035, 0.045, 0.16), 0.012, STEEL, 1.0)
	g.bar(Vector3(0.32, 0.64, 0.02), Vector3(0.32, 0.66, 0.5), 0.016, 0.013, 7, Color(1, 1, 1, 1), Vector2(STEEL, 0.6), true)
	_bevel(g, Vector3(0.23, 0.6, -0.1), Vector3(0.05, 0.05, 0.07), 0.01, CANVAS, 0.8)
	# The basket at the back with the crew's rolls.
	for y in [0.06, 0.2, 0.32]:
		for e in [[Vector3(-0.56, y, -1.0), Vector3(-0.56, y, -1.3)], [Vector3(-0.56, y, -1.3), Vector3(0.56, y, -1.3)], [Vector3(0.56, y, -1.3), Vector3(0.56, y, -1.0)]]:
			g.bar(e[0], e[1], 0.012, 0.012, 4, Color(0.9, 1, 1, 1), Vector2(STEEL, 0.5))
	for x in [-0.56, -0.28, 0.0, 0.28, 0.56]:
		g.bar(Vector3(x, 0.05, -1.3), Vector3(x, 0.33, -1.3), 0.01, 0.01, 4, Color(0.9, 1, 1, 1), Vector2(STEEL, 0.5))
	g.bar(Vector3(-0.5, 0.17, -1.15), Vector3(0.12, 0.17, -1.15), 0.12, 0.12, 9, Color(1.05, 1, 1, 1), Vector2(CANVAS, 0.0), true)
	_bevel(g, Vector3(0.34, 0.17, -1.15), Vector3(0.17, 0.12, 0.11), 0.03, CANVAS, 0.75)

## The gun, along +z from its pivot; the muzzle is where the engine lets the shell go.
static func _make_gun(g) -> void:
	_bevel(g, Vector3(0, 0.0, 0.4), Vector3(0.3, 0.2, 0.13), 0.05, PAINT, 0.88)
	_turned(g, Vector3.ZERO, Vector3(0, 0, 1), [[0.5, 0.2, PAINT, 0.85], [0.62, 0.15, PAINT, 0.9, 1.0], [0.66, 0.1, PAINT, 0.8], [1.02, 0.095, PAINT, 0.92],
		[1.03, 0.108, STEEL, 0.9, 1.0], [1.07, 0.108, STEEL, 0.9], [1.08, 0.093, PAINT, 0.9, 1.0], [1.2, 0.092, PAINT, 0.92], [1.24, 0.125, PAINT, 0.95], [1.5, 0.125, PAINT, 0.95], [1.54, 0.085, PAINT, 0.9, 1.0],
		[1.9, 0.078, PAINT, 0.9], [1.9, 0.12, STEEL, 0.9], [1.99, 0.125, STEEL, 0.9, 1.0], [2.0, 0.085, STEEL, 0.4], [2.05, 0.085, STEEL, 0.4], [2.06, 0.125, STEEL, 0.9], [2.17, 0.118, STEEL, 0.9, 1.0], [2.17, 0.066, STEEL, 0.5], [2.0, 0.06, STEEL, 0.05], [1.99, 0.0, STEEL, 0.05]], 18)
	_turned(g, Vector3(0.2, 0.04, 0), Vector3(0, 0, 1), [[0.5, 0.03, STEEL, 0.9], [0.78, 0.026, STEEL, 0.9, 1.0], [0.78, 0.0, STEEL, 0.2]], 8)   # the gun beside the gun
	for sx in [-1.0, 1.0]:
		_bevel(g, Vector3(sx * 0.31, 0, 0.36), Vector3(0.03, 0.09, 0.09), 0.02, STEEL, 0.9)

static func _make_drone(g) -> void:
	_bevel(g, Vector3.ZERO, Vector3(0.2, 0.09, 0.28), 0.05, STEEL, 1.6)
	_bevel(g, Vector3(0, 0.1, -0.04), Vector3(0.11, 0.04, 0.16), 0.03, PAINT, 1.0)
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var d := Vector3(cos(a), 0, sin(a))
		g.bar(d * 0.18, d * 0.6 + Vector3(0, 0.05, 0), 0.03, 0.022, 6, Color(1.2, 1, 1, 1), Vector2(STEEL, 0.5))
		_turned(g, d * 0.6, Vector3.UP, [[-0.02, 0.0, STEEL, 0.9], [-0.02, 0.05, STEEL, 0.9], [0.11, 0.045, STEEL, 1.0, 1.0], [0.11, 0.0, STEEL, 1.0]], 8)
	for sx in [-1.0, 1.0]:
		g.bar(Vector3(sx * 0.18, -0.24, -0.2), Vector3(sx * 0.18, -0.24, 0.2), 0.012, 0.012, 5, Color(1, 1, 1, 1), Vector2(STEEL, 0.4))
		g.bar(Vector3(sx * 0.13, -0.07, 0), Vector3(sx * 0.18, -0.24, 0), 0.012, 0.012, 5, Color(1, 1, 1, 1), Vector2(STEEL, 0.4))
	_turned(g, Vector3(0, -0.06, 0.22), Vector3(0, -0.4, 1).normalized(), [[0.0, 0.07, STEEL, 0.8], [0.09, 0.06, STEEL, 0.8, 1.0], [0.1, 0.045, TRIM, 1.0], [0.11, 0.0, TRIM, 1.0]], 10)

# ---------- putting one together ----------

static func material(land, pt: Dictionary, seed_: float) -> ShaderMaterial:
	var look: Dictionary = LOOKS.get(str(pt.get("id", "")), {})
	var skull: bool = land.skull
	return land.mat(BODY, {"body": pt.body, "trim": pt.trim, "mud": (land.mood.dirt as Color).darkened(0.12), "seed": seed_,
		"camo": 0.0 if skull else float(look.get("camo", 1.0)), "shine": float(look.get("shine", 0.0)), "sky": land.mood.tree_sky,
		"glow": 1.5 if skull else 0.55, "rim": 0.55 if skull else 0.2, "edge": 0.9 if skull else 0.0})

static func _piece(land, name: String, engine, parent: Node3D, m: Material, line: Material) -> MeshInstance3D:
	var both := part(name, engine)
	var mi := MeshInstance3D.new()
	mi.mesh = both[0]
	mi.material_override = m
	parent.add_child(mi)
	var ln := MeshInstance3D.new()
	ln.mesh = both[1]
	ln.material_override = line
	ln.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(ln)
	return mi

## Returns {"root", "turret", "gun" (turns up and down), "mats" (for `burnt`)}.
static func build(land, engine, pt: Dictionary, seed_: float) -> Dictionary:
	var root := Node3D.new()
	var hull := material(land, pt, seed_)
	var up := material(land, pt, seed_ + 3.3)
	up.set_shader_parameter("mud_y", -0.6)
	var line: ShaderMaterial = land.mat(LINE, {"tone": Color(0.03, 0.03, 0.04) if not land.skull else (pt.trim as Color).lerp(Color.WHITE, 0.15)})
	_piece(land, "hull", engine, root, hull, line)
	var turret := Node3D.new()
	turret.position = Vector3(0, engine.TURRET_Y - 0.2, 0)
	root.add_child(turret)
	_piece(land, "turret", engine, turret, up, line)
	var gun := Node3D.new()
	gun.position = Vector3(0, 0.25, 0.3)
	turret.add_child(gun)
	_piece(land, "gun", engine, gun, up, line)
	return {"root": root, "turret": turret, "gun": gun, "mats": [hull, up]}

## A cloth flag on a pole. fl = FLAGS entry.
static func flag(land, fl: Dictionary, blow: float) -> Array:
	var pole := Node3D.new()
	var g = Land.Geo.new()
	g.bar(Vector3.ZERO, Vector3(0, 2.15, 0), 0.024, 0.018, 7, Color(3.0, 1, 1, 1), Vector2(STEEL, 0.0))
	_turned(g, Vector3(0, 2.15, 0), Vector3.UP, [[-0.02, 0.0, STEEL, 4.0], [0.02, 0.04, STEEL, 4.0], [0.06, 0.0, STEEL, 4.0]], 8)
	var pm := MeshInstance3D.new()
	pm.mesh = g.mesh()
	pm.material_override = land.mat(BODY, {"body": Color.WHITE, "trim": Color.WHITE, "mud": Color.WHITE, "mud_y": -9.0})
	pole.add_child(pm)
	var c = Land.Geo.new()
	var nx := 12
	for i in nx:
		for j in 3:
			for e in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(i + e[0]) / nx
				var v := float(j + e[1]) / 3.0
				c.corner(Vector3(0, 0.3 - v * 0.6, -u * 0.95), Vector3.RIGHT, Color.WHITE, Vector2(u, v))
	var cols: Array = fl.cols
	var cloth := MeshInstance3D.new()
	cloth.mesh = c.mesh()
	cloth.material_override = land.mat(CLOTH, {"c0": cols[0], "c1": cols[1], "c2": cols[mini(2, cols.size() - 1)], "blow": blow,
		"kind": {"h": 0, "v": 1, "check": 2}[str(fl.kind)]})
	cloth.position = Vector3(0, 1.8, 0)
	pole.add_child(cloth)
	return [pole, cloth]
