extends RefCounted

## Road Rage: mountains (2026-12-27, owner: "some of the mountains look horrible, they just look like rounded spikes").
## Before: cones. Now each one is a small piece of land: a main summit with one or two lower ones beside it, ridges and
## gullies running down, scree at the foot, snow lying where it is flat enough and bare rock where it is steep.
## A handful of shapes per look (`seed`), kept for the next race by Fx.keep, turned and scaled where they are placed.

## look: rock, rock2, snow, foot (colours); line = the share of the height where the snow begins; jag = how rough.
const LOOKS := {
	"alp": {"rock": Color("7d8592"), "rock2": Color("5a6270"), "snow": Color("f7faff"), "foot": Color("5b8a4c"), "line": 0.46, "jag": 1.0},
	"polar": {"rock": Color("7f93ad"), "rock2": Color("566a88"), "snow": Color("fbfdff"), "foot": Color("e6f0fb"), "line": 0.1, "jag": 1.0},
	"ice": {"rock": Color("7cc0ea"), "rock2": Color("4f98d0"), "snow": Color("f4fbff"), "foot": Color("dcebfa"), "line": 0.35, "jag": 1.5},
	"ash": {"rock": Color("3d2c2a"), "rock2": Color("241917"), "snow": Color("6b4a40"), "foot": Color("2a1c1a"), "line": 0.8, "jag": 1.5},
	"ink": {"rock": Color("6a6872"), "rock2": Color("3c3a44"), "snow": Color("e8e2d4"), "foot": Color("8a867e"), "line": 0.55, "jag": 1.2},
}

## 2026-12-28 (owner: "the game throttle did really well with the graphics for mountains ... make this one better"):
## Throttle's mountains are smooth land whose rock, snow and shade are worked out per pixel; these were facets with one
## colour a triangle. Now the strewn ones are the same: a finer mesh with smooth normals, and this shader paints rock in
## layers, gullies, scree, grass at the foot and snow with a ragged edge (the relief picture the far ridges use).
## UV = (share of the height, 0), UV2 = the place on the mountain (-1..1), COLOR.r = how flat the land lies there.
const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform vec3 rock : source_color;
uniform vec3 rock2 : source_color;
uniform vec3 snow : source_color;
uniform vec3 snow_shade : source_color;
uniform vec3 foot : source_color;
uniform vec3 warm : source_color;
uniform float line = 0.45;
uniform float bands = 1.0;
varying float flat_;
void vertex() {
	flat_ = COLOR.r;
}
void fragment() {
	vec2 p = UV2 * 0.62 + vec2(0.31, 0.17);
	float h = texture(relief, p).r;
	float h2 = texture(relief, p + vec2(0.016, 0.01)).r;
	float f = texture(relief, p * 4.3).r;
	float f2 = texture(relief, p * 4.3 + vec2(0.03, 0.02)).r;
	float side = clamp(0.5 + (h - h2) * 5.0 + (f - f2) * 1.6, 0.0, 1.0);
	side = smoothstep(0.15, 0.85, side);
	float up = UV.x;
	float layer = 0.5 + 0.5 * sin(up * 52.0 + h * 11.0 + f * 3.0);
	vec3 col = mix(rock2, rock, clamp(0.12 + 0.7 * side + 0.22 * layer * bands, 0.0, 1.0));
	col = mix(col, warm, 0.5 * bands * smoothstep(0.45, 0.8, layer) * (1.0 - up * 0.6));      // warmer layers low down
	col *= 0.8 + 0.4 * f;
	// scree and grass at the foot, where it lies flat enough
	float low = (1.0 - smoothstep(0.04, 0.3, up + (h - 0.5) * 0.16)) * smoothstep(0.25, 0.62, flat_ + (f - 0.5) * 0.3);
	col = mix(col, foot * (0.85 + 0.3 * f), low);
	// snow: above the line everywhere it can lie, in the gullies a little below it
	float lies = smoothstep(0.5, 0.74, flat_ + (f - 0.5) * 0.36 + (h - 0.5) * 0.3 + 0.2 * smoothstep(line, 1.0, up));
	float s = smoothstep(-0.04, 0.05, up - line + (h - 0.5) * 0.36 + (f - 0.5) * 0.16) * lies;
	col = mix(col, mix(snow_shade, snow, 0.35 + 0.65 * side), s);
	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.55, s);
}
"""

## The material the strewn mountains of `look` wear (one for all of them).
static func material(w, look: String, dim: float) -> ShaderMaterial:
	return w.Fx.keep("peakmat|%s|%.2f|%s" % [look, dim, w._voodoo()], func() -> ShaderMaterial:
		var l: Dictionary = LOOKS[look]
		var m := ShaderMaterial.new()
		m.shader = w.Fx._shader(SHADER)
		m.set_shader_parameter("relief", w.Fx._relief_tex())
		m.set_shader_parameter("rock", (l.rock as Color).lightened(0.08).darkened(dim))
		m.set_shader_parameter("rock2", (l.rock2 as Color).darkened(dim))
		m.set_shader_parameter("snow", (l.snow as Color).darkened(dim))
		m.set_shader_parameter("snow_shade", (l.snow as Color).lerp(Color("7f9cc6"), 0.4).darkened(dim))
		m.set_shader_parameter("foot", (l.foot as Color).darkened(dim))
		m.set_shader_parameter("warm", (l.rock as Color).lerp(Color("a8906c"), 0.6).darkened(dim))
		m.set_shader_parameter("line", float(l.line))
		m.set_shader_parameter("bands", 1.0 if look in ["alp", "ink", "ash"] else 0.5)
		return m)

static func _noise(seed_: int, ridged: bool, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = 3
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if ridged else FastNoiseLite.FRACTAL_FBM
	return n

## A mountain `r` metres round and about `h` high, its foot at y = -3.
## `fine`: for the shader above (wear `material()`); without it the colours are in the triangles, for the world's own material.
static func mesh(w, look: String, seed_: int, r: float, h: float, dim: float, cells: int = 22, fine: bool = false) -> ArrayMesh:
	return w.Fx.keep("peak|%s|%d|%.0f|%.0f|%.2f|%d|%s" % [look, seed_, r, h, dim, cells, fine], func() -> ArrayMesh: return _make(w, LOOKS[look], seed_, r, h, dim, cells, fine))

static func _make(w, look: Dictionary, seed_: int, r: float, h: float, dim: float, cells: int, fine: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 77 + 5
	var ridge := _noise(seed_, true, 1.0)
	var rough := _noise(seed_ + 50, false, 3.4)
	var turn := _noise(seed_ + 90, false, 0.9)
	# its summits: [x, z, height, radius], all in shares
	var tops: Array = [[rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12), 1.0, 0.92]]
	var a := rng.randf() * TAU
	for k in 2 + seed_ % 2:
		var d := rng.randf_range(0.3, 0.46)
		tops.append([cos(a) * d, sin(a) * d, rng.randf_range(0.5, 0.78), rng.randf_range(0.45, 0.6)])
		a += rng.randf_range(1.6, 2.6)
	var jag: float = look.jag
	var high := func(x: float, z: float) -> float:
		var u := x + turn.get_noise_2d(x, z) * 0.16         # (bends the ridges: nothing runs dead straight)
		var v := z + turn.get_noise_2d(z + 7.0, x) * 0.16
		var y := 0.0
		for t in tops:
			var q := clampf(1.0 - Vector2(u - t[0], v - t[1]).length() / float(t[3]), 0.0, 1.0)
			y = maxf(y, float(t[2]) * pow(q, 1.35))
		var crest := ridge.get_noise_2d(u * 1.5, v * 1.5) * 0.5 + 0.5
		y *= 0.66 + 0.5 * crest * minf(jag, 1.15)
		y += rough.get_noise_2d(u, v) * 0.13 * jag * smoothstep(0.02, 0.3, y)
		return y * (1.0 - smoothstep(0.86, 1.0, Vector2(x, z).length()))
	var ps: Array = []
	for i in cells + 1:
		var row: Array = []
		for j in cells + 1:
			var x := (float(i) / cells * 2.0 - 1.0)
			var z := (float(j) / cells * 2.0 - 1.0)
			if i > 0 and j > 0 and i < cells and j < cells and not fine:
				x += rng.randf_range(-0.38, 0.38) * 2.0 / cells
				z += rng.randf_range(-0.38, 0.38) * 2.0 / cells
			row.append(Vector3(x * r, float(high.call(x, z)) * h - 3.0, z * r))
		ps.append(row)
	var ns: Array = []          # half the light follows the land, half each facet: rock, not crumpled paper
	for i in cells + 1:
		var row: Array = []
		for j in cells + 1:
			var x: Vector3 = ps[mini(i + 1, cells)][j] - ps[maxi(i - 1, 0)][j]
			var z: Vector3 = ps[i][mini(j + 1, cells)] - ps[i][maxi(j - 1, 0)]
			row.append(z.cross(x).normalized())
		ns.append(row)
	var st: SurfaceTool = w.new_st()
	for i in cells:
		for j in cells:
			var p0: Vector3 = ps[i][j]
			var p1: Vector3 = ps[i + 1][j]
			var p2: Vector3 = ps[i + 1][j + 1]
			var p3: Vector3 = ps[i][j + 1]
			if maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y)) < -2.2:
				continue
			# the cut runs along the crest, not across it
			var tris: Array = [[0, 1, 2], [0, 2, 3]] if absf(p0.y - p2.y) < absf(p1.y - p3.y) else [[0, 1, 3], [1, 2, 3]]
			var pts: Array = [p0, p1, p2, p3]
			var nrm: Array = [ns[i][j], ns[i + 1][j], ns[i + 1][j + 1], ns[i][j + 1]]
			for tri in tris:
				var t: Array = [pts[tri[0]], pts[tri[1]], pts[tri[2]]]
				var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				if n.y < 0.0:
					n = -n
				var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				var up := (mid.y + 3.0) / h
				var spot := rough.get_noise_2d(mid.x / r * 2.0, mid.z / r * 2.0)
				var col: Color = (look.rock2 as Color).lerp(look.rock, clampf(0.45 + spot * 1.3 + 0.4 * n.y, 0.0, 1.0))
				col = col.lerp(look.foot, (1.0 - smoothstep(0.05, 0.24, up + spot * 0.1)) * smoothstep(0.35, 0.7, n.y + 0.2))
				var lies := up > float(look.line) + spot * 0.25 and n.y > 0.5 - 0.2 * smoothstep(float(look.line), 1.0, up)
				if lies:
					col = (look.snow as Color).darkened(0.05 * clampf(0.5 - spot, 0.0, 1.0))
				col = col.darkened(dim)
				for v in 3:
					if fine:
						var sm: Vector3 = nrm[tri[v]]
						st.set_color(Color(clampf(sm.y, 0.0, 1.0), 0, 0))
						st.set_uv(Vector2(clampf((t[v].y + 3.0) / h, 0.0, 1.0), 0.0))
						st.set_uv2(Vector2(t[v].x / r, t[v].z / r))
						st.set_normal(sm.lerp(n, 0.12).normalized())
					else:
						st.set_color(col)
						st.set_normal(n.lerp(nrm[tri[v]], 0.55).normalized())
					st.add_vertex(t[v])
	return st.commit()

## Mountains along the lap: `kinds` shapes of one look, strewn like all scenery (`w._scatter`).
static func strew(w, look: String, r: float, h: float, every: int, chance: float, near: float, far: float, lo: float, hi: float, dim: float, rng: RandomNumberGenerator, kinds: int = 3, cells: int = 22) -> void:
	w.whole = true          # (the thinner versions other things get make lumps of a mountain)
	var fine: bool = w.quality > 0      # (the web build keeps the facets: no relief picture to pay for there)
	if fine:
		w.scatter_mat = material(w, look, dim)
	for k in kinds:
		w._scatter(mesh(w, look, 1 + k, r, h, dim, (cells * 3 / 2) if fine else cells, fine), null, every * kinds + k * 2, chance, near + r * lo * 0.8, far + r * lo * 0.8, lo, hi, "floor", rng)
	w.scatter_mat = null
	w.whole = false

## A stand of six-sided basalt columns, fire between some of them (the lava tracks; were cones too).
static func basalt(w, seed_: int, dim: float) -> Array:
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 300
	var rows := 2
	for q in range(-rows, rows + 1):
		for s in range(-rows, rows + 1):
			var p := Vector2(q * 1.75 + s * 0.875, s * 1.52)
			var d := p.length()
			if d > 3.9 or rng.randf() < 0.12:
				continue
			var tall := (15.0 - d * 2.6) * rng.randf_range(0.65, 1.25)
			var c := Color("3d2d2c").lerp(Color("241a1c"), rng.randf()).darkened(dim)
			w.cyl(st, w.at(p.x, -1.0, p.y), 1.0, 0.96, tall, c, 6)
			w.cyl(st, w.at(p.x, tall - 1.05, p.y), 0.9, 0.8, 0.12, c.lightened(0.16), 6)
	for k in 4:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * 3.6
		w.rod(gl, p + Vector3(0, -0.6, 0), p * 0.8 + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(2.5, 6.0), 0), 0.16, Color("ff6a1c") * (0.6 if dim < 0.3 else 0.4), 4, 0.03)
	return [st, gl]
