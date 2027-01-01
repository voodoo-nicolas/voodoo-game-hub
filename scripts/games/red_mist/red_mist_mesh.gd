extends RefCounted

## Red Mist: shapes made in code. One Maker collects boxes, walls, roofs, tubes and sacks into one mesh; one shader
## draws every building from one stack of surface pictures (games/red_mist/art/walls.pak, tools/red_mist_art.py).
## Every corner carries: UV in tiles, UV2 = (which surface, what kind), COLOR = tint, alpha = how much light gets there.
## Kinds: 0 plain, 1 metal, 2 a light that burns when it is dark, 3 a light that always burns, 4 glass.
## Surface WINDOWS: UV counts windows, the shader paints them; UV2.y = kind 5 + 8 * the wall's surface.

const Warm = preload("res://scripts/games/red_mist/warm_start.gd")
const Land = preload("res://scripts/games/red_mist/red_mist_land.gd")
const PAK := "res://games/red_mist/art/walls.pak"
const ART := "res://games/red_mist/art/"
## Append only: the order of LAYERS in tools/red_mist_art.py.
enum {CONCRETE, ASPHALT, PAVING, BLOCK, PANEL, CORRU, METAL, CLOTH, DECK, PAINTWOOD, BRICK, ASHLAR, RUBBLE, PLASTER, SLATE, SACK, IRON, LOGS, THATCH, ROOFTILE, WINDOWS = 30, PLAIN = 31}
const METRES := [4.0, 4.0, 2.0, 2.0, 4.0, 1.5, 1.5, 0.8, 2.0, 1.4, 2.0, 3.0, 2.6, 3.0, 2.6, 0.6, 0.9, 1.8, 2.0, 2.0]

const WALL := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec4 cover : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // snow, sand or moss on whatever faces up
uniform vec3 stain : source_color = vec3(0.2, 0.17, 0.13);      // the dirt that splashes up the foot of a wall
uniform float wet = 0.0;
uniform float dark = 0.0;                                       // 1 = night: the lights are on
uniform float neon = 0.0;                                       // Skull mode
uniform float burnt = 0.0;
varying vec3 at;
varying vec3 up;
varying flat vec2 id;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	id = UV2;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float kind = floor(mod(id.y + 0.5, 8.0));
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec4 t = vec4(vec3(0.86), 0.5);
	vec3 big = texture(detail, at.xz * 0.045 + vec2(at.y * 0.061, at.y * 0.038)).rgb;
	float rough = 0.9;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	float relief = 0.02;
	if (id.x < 29.5) {
		t = texture(tex, vec3(UV, id.x));
	} else if (id.x < 30.5) {
		// a wall of windows
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		vec2 aa = fwidth(UV) + 0.004;
		t = texture(tex, vec3(UV * vec2(0.8, 0.85), floor(id.y / 8.0 + 0.01)));
		t.rgb = mix(t.rgb, vec3(dot(t.rgb, vec3(0.33)) * 0.4 + 0.42), 0.55);      // the stains of a slab would read as camouflage up there
		float r = h2(cell + floor(at.x * 0.01) * 7.0);
		float inx = smoothstep(0.20 - aa.x, 0.20 + aa.x, f.x) * (1.0 - smoothstep(0.80 - aa.x, 0.80 + aa.x, f.x));
		float iny = smoothstep(0.24 - aa.y, 0.24 + aa.y, f.y) * (1.0 - smoothstep(0.80 - aa.y, 0.80 + aa.y, f.y));
		float glass = inx * iny;
		float bar = smoothstep(0.018 + aa.x, 0.012, abs(f.x - 0.5)) + smoothstep(0.02 + aa.y, 0.012, abs(f.y - 0.40));
		float sill = smoothstep(0.74, 0.80, f.y) * (1.0 - smoothstep(0.84, 0.86, f.y)) * smoothstep(0.15, 0.18, f.x) * (1.0 - smoothstep(0.82, 0.85, f.x));
		vec3 pane = mix(vec3(0.020, 0.028, 0.036), vec3(0.09, 0.10, 0.11), smoothstep(0.25, 0.8, f.y) * h2(cell + 3.0));
		float blind = step(0.55, h2(cell + 9.0)) * step(f.y, 0.24 + 0.56 * h2(cell + 5.0));
		pane = mix(pane, vec3(0.30, 0.28, 0.24), blind * 0.8);
		pane = mix(pane, vec3(0.16), clamp(bar, 0.0, 1.0));
		float on = step(0.62, r) * dark;
		vec3 lamp = mix(vec3(1.0, 0.62, 0.26), vec3(0.75, 0.88, 1.0), step(0.86, h2(cell + 2.0)));
		glow = lamp * on * glass * (0.55 + 0.45 * f.y) * (1.0 - 0.6 * clamp(bar, 0.0, 1.0)) * mix(1.0, 0.45, blind) * (0.5 + 1.3 * h2(cell + 13.0));
		t.rgb = mix(t.rgb * (1.0 + 0.35 * sill), vec3(1.0), glass);
		tint = mix(tint, pane, glass);
		rough = mix(0.9, 0.08, glass * (1.0 - blind));
		relief = 0.02 * (1.0 - glass);
		kind = 0.0;
	}
	vec3 col = t.rgb * tint;
	col *= 0.78 + 0.44 * big.g;
	if (kind > 0.5 && kind < 1.5) { metal = 0.55; rough = 0.42 + 0.3 * big.r; }
	if (kind > 3.5 && kind < 4.5) { rough = 0.06; metal = 0.2; }
	float side = 1.0 - abs(up.y);
	col = mix(col, col * 0.55 + stain * 0.10, side * (1.0 - COLOR.a) * 0.9);
	float lies = cover.a * smoothstep(0.42, 0.74, up.y + (big.r - 0.5) * 0.35 + (t.a - 0.5) * 0.12);
	// snow and dust also catch on the ledges of a wall
	lies = max(lies, cover.a * 0.22 * side * smoothstep(0.60, 0.78, big.b * 0.6 + t.a * 0.4) * (1.0 - COLOR.a));
	if (kind > 1.5 && kind < 3.5) lies = 0.0;
	col = mix(col, cover.rgb * (0.86 + 0.24 * big.b), lies);
	rough = mix(rough, 0.95, lies);
	metal *= 1.0 - lies;
	rough = mix(rough, rough * 0.42, wet * (0.45 + 0.55 * smoothstep(0.4, 0.8, up.y)));
	col *= 1.0 - 0.32 * wet * (1.0 - metal);
	if (kind > 1.5 && kind < 3.5) {
		float burn = kind > 2.5 ? 1.0 : dark;
		glow = tint * burn * 2.4;
		col = tint * 0.5;
	}
	// the relief of the surface, from its height alone
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	float hh = t.a * relief * (1.0 - lies * 0.8);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g);
	col = mix(col, col * 0.10 + vec3(0.008) * big.r, burnt);
	ALBEDO = mix(col, vec3(0.010, 0.006, 0.018), neon);
	EMISSION = glow * mix(1.0, 0.7, neon);
	ROUGHNESS = rough;
	METALLIC = metal * (1.0 - neon);
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, COLOR.a);
	AO_LIGHT_AFFECT = 0.35;
}
"""

static var _shaders := {}
static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		Warm.code(s, code)       # may wait for its turn (warm_start.gd)
		_shaders[code] = s
	else:
		Warm.need(_shaders[code])
	return _shaders[code]

static func art(name: String) -> Texture2D:
	var path := ART + name + ".webp"
	return load(path) if ResourceLoader.exists(path) else null

static var _walls := {}
## The stack of surface pictures, `px` wide each (one size is kept).
static func walls(px: int) -> Texture2DArray:
	if _walls.has(px):
		return _walls[px]
	var f := FileAccess.open(PAK, FileAccess.READ)
	if f == null:
		return null
	var n := f.get_32()
	var lens: Array[int] = []
	for i in n:
		lens.append(f.get_32())
	var set_: Array[Image] = []
	for i in n:
		var im := Image.new()
		im.load_webp_from_buffer(f.get_buffer(lens[i]))
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != px:
			im.resize(px, px, Image.INTERPOLATE_BILINEAR)
		im.generate_mipmaps()
		set_.append(im)
	var t := Texture2DArray.new()
	t.create_from_images(set_)
	_walls = {px: t}
	return t

# ---------- the maker ----------

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var xf := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var lamps: Array = []            # [where (own space), colour, size, kind] -> the world hangs a light there

static func at(x: float, y: float, z: float, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

func _shade(p: Vector3) -> float:
	return clampf(0.45 + p.y * 0.22, 0.45, 1.0)

func _corner(p: Vector3, nn: Vector3, col: Color, a: float, u: Vector2, layer: int, kind: float) -> void:
	v.append(xf * p)
	n.append((xf.basis * nn).normalized())
	c.append(Color(col.r, col.g, col.b, a))
	uv.append(u)
	uv2.append(Vector2(layer, kind))

## A flat piece: a, b, c, d run round it as seen from the front (a = bottom left).
func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, layer: int, col: Color, kind: float = 0.0, ao := Vector2(-1, -1), nrm := Vector3.ZERO, u0 := Vector2.ZERO) -> void:
	var i := v.size()
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a)
		if nrm.length_squared() < 0.0000001:
			nrm = (cc - b).cross(d - b)
		nrm = nrm.normalized()
	var m: float = METRES[layer] if layer < METRES.size() else 1.0
	var w0 := a.distance_to(b)
	var w1 := d.distance_to(cc)
	var h0 := a.distance_to(d)
	var h1 := b.distance_to(cc)
	var off := (w0 - w1) * 0.5
	var low := ao.x if ao.x >= 0.0 else _shade(a)
	var top := ao.y if ao.y >= 0.0 else _shade(d)
	_corner(a, nrm, col, low, (u0 + Vector2(0, 0)) / m, layer, kind)
	_corner(b, nrm, col, low, (u0 + Vector2(w0, 0)) / m, layer, kind)
	_corner(cc, nrm, col, top, (u0 + Vector2(off + w1, -h1)) / m, layer, kind)
	_corner(d, nrm, col, top, (u0 + Vector2(off, -h0)) / m, layer, kind)
	idx.append_array([i, i + 2, i + 1, i, i + 3, i + 2])

func tri(a: Vector3, b: Vector3, cc: Vector3, layer: int, col: Color, kind: float = 0.0) -> void:
	var i := v.size()
	var nrm := (b - a).cross(cc - a).normalized()
	var m: float = METRES[layer] if layer < METRES.size() else 1.0
	var w := a.distance_to(b)
	var foot := (cc - a).dot((b - a) / maxf(w, 0.001))
	_corner(a, nrm, col, _shade(a), Vector2.ZERO, layer, kind)
	_corner(b, nrm, col, _shade(b), Vector2(w, 0) / m, layer, kind)
	_corner(cc, nrm, col, _shade(cc), Vector2(foot, -(cc - a - (b - a).normalized() * foot).length()) / m, layer, kind)
	idx.append_array([i, i + 2, i + 1])

## A box: `p` = the middle of its foot, turned by `yaw`. `skip`: faces left out ("b" back, "d" down, "u" up).
func box(p: Vector3, s: Vector3, layer: int, col: Color, kind: float = 0.0, yaw: float = 0.0, top_layer: int = -1, top_col = null, skip: String = "bd") -> void:
	var was := xf
	if yaw != 0.0 or true:
		xf = xf * at(p.x, 0.0, p.z, yaw)
	var x := s.x * 0.5
	var z := s.z * 0.5
	var y0 := p.y
	var y1 := p.y + s.y
	var r := Vector2(rng.randf() * 3.0, 0.0)
	quad(Vector3(-x, y0, z), Vector3(x, y0, z), Vector3(x, y1, z), Vector3(-x, y1, z), layer, col, kind, Vector2(-1, -1), Vector3.ZERO, r)
	quad(Vector3(x, y0, z), Vector3(x, y0, -z), Vector3(x, y1, -z), Vector3(x, y1, z), layer, col, kind, Vector2(-1, -1), Vector3.ZERO, r)
	quad(Vector3(-x, y0, -z), Vector3(-x, y0, z), Vector3(-x, y1, z), Vector3(-x, y1, -z), layer, col, kind, Vector2(-1, -1), Vector3.ZERO, r)
	if not skip.contains("b") or absf(yaw) > 0.5:
		quad(Vector3(x, y0, -z), Vector3(-x, y0, -z), Vector3(-x, y1, -z), Vector3(x, y1, -z), layer, col, kind, Vector2(-1, -1), Vector3.ZERO, r)
	if not skip.contains("u"):
		var tl := layer if top_layer < 0 else top_layer
		quad(Vector3(-x, y1, z), Vector3(x, y1, z), Vector3(x, y1, -z), Vector3(-x, y1, -z), tl, col if top_col == null else top_col, kind, Vector2(1, 1), Vector3.ZERO, r)
	if not skip.contains("d") or y0 > 1.5:
		quad(Vector3(-x, y0, -z), Vector3(x, y0, -z), Vector3(x, y0, z), Vector3(-x, y0, z), layer, col.darkened(0.3), kind, Vector2(0.4, 0.4))
	xf = was

## A round pillar, pipe end, tank or cone standing on p.
func cyl(p: Vector3, r0: float, r1: float, h: float, layer: int, col: Color, kind: float = 0.0, seg: int = 10, lid: bool = true, lid_col = null) -> void:
	var m: float = METRES[layer] if layer < METRES.size() else 1.0
	var i := v.size()
	var slope := (r0 - r1) / maxf(h, 0.001)
	for k in seg + 1:
		var a := TAU * k / seg
		var o := Vector3(sin(a), 0, cos(a))
		var u := roundf(TAU * maxf(r0, r1) / m + 0.5) * k / seg
		var nn := (o + Vector3(0, slope, 0)).normalized()
		_corner(p + o * r0, nn, col, _shade(p), Vector2(u, 0), layer, kind)
		_corner(p + o * r1 + Vector3(0, h, 0), nn, col, _shade(p + Vector3(0, h, 0)), Vector2(u, -h / m), layer, kind)
	for k in seg:
		var q := i + k * 2
		idx.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	if lid and r1 > 0.0:
		i = v.size()
		var lc: Color = col if lid_col == null else lid_col
		_corner(p + Vector3(0, h, 0), Vector3.UP, lc, 1.0, Vector2.ZERO, layer, kind)
		for k in seg + 1:
			var a := TAU * k / seg
			_corner(p + Vector3(sin(a) * r1, h, cos(a) * r1), Vector3.UP, lc, 1.0, Vector2(sin(a), cos(a)) * r1 / m, layer, kind)
		for k in seg:
			idx.append_array([i, i + 2 + k, i + 1 + k])

## A tube from a to b.
func rod(a: Vector3, b: Vector3, r: float, layer: int, col: Color, kind: float = 1.0, seg: int = 5, r2: float = -1.0) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized()
	var o := side.cross(d)
	var was := xf
	xf = xf * Transform3D(Basis(side, d, o), a)
	var i := v.size()
	var ln := a.distance_to(b)
	var m: float = METRES[layer] if layer < METRES.size() else 1.0
	var e := r if r2 < 0.0 else r2
	for k in seg + 1:
		var an := TAU * k / seg
		var q := Vector3(sin(an), 0, cos(an))
		var u := TAU * r * k / seg / m
		_corner(q * r, q, col, 0.9, Vector2(u, 0), layer, kind)
		_corner(q * e + Vector3(0, ln, 0), q, col, 0.9, Vector2(u, -ln / m), layer, kind)
	for k in seg:
		var q := i + k * 2
		idx.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	xf = was

## A square beam from a to b (wood, steel).
func beam(a: Vector3, b: Vector3, t: float, layer: int, col: Color, kind: float = 0.0) -> void:
	rod(a, b, t * 0.62, layer, col, kind, 4)

## Lattice: two uprights with crosses between them, from foot to top.
func lattice(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3, steps: int, t: float, layer: int, col: Color, kind: float = 1.0) -> void:
	for k in steps:
		var p := float(k) / steps
		var q := float(k + 1) / steps
		if k % 2 == 0:
			rod(a0.lerp(a1, p), b0.lerp(b1, q), t, layer, col, kind, 4)
		else:
			rod(b0.lerp(b1, p), a0.lerp(a1, q), t, layer, col, kind, 4)
		rod(a0.lerp(a1, q), b0.lerp(b1, q), t, layer, col, kind, 4)

## A pitched roof over a house w wide, deep deep, whose front is at z = 0. `ridge_x`: the ridge runs left to right.
func gable(y: float, w: float, deep: float, rise: float, over: float, layer: int, col: Color, wall_layer: int, wall_col: Color, ridge_x: bool = true) -> void:
	var t := 0.16
	if ridge_x:
		var zf := over
		var zb := -deep - over
		var x := w * 0.5 + over
		var zm := -deep * 0.5
		var k := rise / (deep * 0.5) * over
		quad(Vector3(-x, y - k, zf), Vector3(x, y - k, zf), Vector3(x, y + rise, zm), Vector3(-x, y + rise, zm), layer, col, 0.0, Vector2(0.9, 1))
		quad(Vector3(x, y - k, zb), Vector3(-x, y - k, zb), Vector3(-x, y + rise, zm), Vector3(x, y + rise, zm), layer, col, 0.0, Vector2(0.9, 1))
		for s in [-1.0, 1.0]:                    # the underside of what hangs over the end walls
			var x0: float = minf(w * 0.5 * s, x * s)
			var x1: float = maxf(w * 0.5 * s, x * s)
			quad(Vector3(x0, y + rise - t, zm), Vector3(x1, y + rise - t, zm), Vector3(x1, y - k - t, zf), Vector3(x0, y - k - t, zf), PAINTWOOD, col.darkened(0.6), 0.0, Vector2(0.4, 0.4))
			quad(Vector3(x0, y - k - t, zb), Vector3(x1, y - k - t, zb), Vector3(x1, y + rise - t, zm), Vector3(x0, y + rise - t, zm), PAINTWOOD, col.darkened(0.6), 0.0, Vector2(0.4, 0.4))
		quad(Vector3(-x, y - k - t, zf), Vector3(x, y - k - t, zf), Vector3(x, y - k, zf), Vector3(-x, y - k, zf), PAINTWOOD, col.darkened(0.35), 0.0, Vector2(0.8, 0.8))
		quad(Vector3(-x, y - k - t, 0), Vector3(x, y - k - t, 0), Vector3(x, y - k - t, zf), Vector3(-x, y - k - t, zf), PAINTWOOD, col.darkened(0.6), 0.0, Vector2(0.4, 0.4), Vector3.DOWN)
		for s in [-1.0, 1.0]:
			var q: float = w * 0.5 * s
			if s > 0.0:
				tri(Vector3(q, y, 0), Vector3(q, y, -deep), Vector3(q, y + rise, zm), wall_layer, wall_col)
			else:
				tri(Vector3(q, y, -deep), Vector3(q, y, 0), Vector3(q, y + rise, zm), wall_layer, wall_col)
			for e in [[zf, y - k], [zb, y - k]]:
				beam(Vector3(x * s, e[1] - 0.05, e[0]), Vector3(x * s, y + rise - 0.05, zm), 0.16, PAINTWOOD, col.darkened(0.35))
	else:
		var x := w * 0.5 + over
		var k := rise / (w * 0.5) * over
		var zf := over
		var zb := -deep - over
		quad(Vector3(-x, y - k, zb), Vector3(-x, y - k, zf), Vector3(0, y + rise, zf), Vector3(0, y + rise, zb), layer, col, 0.0, Vector2(0.9, 1))
		quad(Vector3(x, y - k, zf), Vector3(x, y - k, zb), Vector3(0, y + rise, zb), Vector3(0, y + rise, zf), layer, col, 0.0, Vector2(0.9, 1))
		tri(Vector3(-w * 0.5, y, 0), Vector3(w * 0.5, y, 0), Vector3(0, y + rise, 0), wall_layer, wall_col)
		for s in [-1.0, 1.0]:
			beam(Vector3(x * s, y - k - 0.05, zf), Vector3(0, y + rise - 0.05, zf), 0.2, PAINTWOOD, col.darkened(0.35))

## A window in the front wall: frame, panes, sill; it burns at night.
func window(p: Vector3, w: float, h: float, frame: Color, lit: bool = true, shutters = null) -> void:
	quad(p + Vector3(-w * 0.5, 0, 0.02), p + Vector3(w * 0.5, 0, 0.02), p + Vector3(w * 0.5, h, 0.02), p + Vector3(-w * 0.5, h, 0.02), PLAIN, Color("ffb05a") if lit else Color("1c242c"), 2.0 if lit else 4.0, Vector2(1, 1))
	var t := 0.09
	for e in [[-w * 0.5 - t, 0.0, t, h], [w * 0.5, 0.0, t, h], [-t * 0.35, 0.0, t * 0.7, h], [-w * 0.5 - t, h, w + t * 2.0, t], [-w * 0.5 - t * 1.6, -t * 1.4, w + t * 3.2, t * 1.4], [-w * 0.5, h * 0.55, w, t * 0.6]]:
		var a := p + Vector3(e[0], e[1], 0.0)
		box(a + Vector3(float(e[2]) * 0.5, 0, 0.05), Vector3(e[2], e[3], 0.12), PAINTWOOD, frame)
	if shutters != null:
		for s in [-1.0, 1.0]:
			box(p + Vector3(s * (w * 0.78 + t), 0, 0.04), Vector3(w * 0.48, h, 0.06), DECK, shutters)

func door(p: Vector3, w: float, h: float, col: Color, frame: Color, layer: int = DECK) -> void:
	quad(p + Vector3(-w * 0.5, 0, 0.03), p + Vector3(w * 0.5, 0, 0.03), p + Vector3(w * 0.5, h, 0.03), p + Vector3(-w * 0.5, h, 0.03), layer, col, 0.0, Vector2(0.7, 0.9))
	for s in [-1.0, 1.0]:
		box(p + Vector3(s * (w * 0.5 + 0.06), 0, 0.06), Vector3(0.12, h + 0.1, 0.14), PAINTWOOD, frame)
	box(p + Vector3(0, h, 0.06), Vector3(w + 0.26, 0.13, 0.14), PAINTWOOD, frame)
	box(p + Vector3(w * 0.34, h * 0.47, 0.06), Vector3(0.05, 0.12, 0.06), METAL, Color("9a8a5a"), 1.0)

func lamp(p: Vector3, col: Color, size: float, kind: String = "bulb") -> void:
	lamps.append([xf * p, col, size, kind])

## A soft-edged heap: a sack, a boulder, a bush of cloth. Squashed ball of `seg` sides.
func blob(p: Vector3, s: Vector3, layer: int, col: Color, yaw: float = 0.0, seg: int = 7, rings: int = 4) -> void:
	var was := xf
	xf = xf * Transform3D(Basis(Vector3.UP, yaw), p)
	var i := v.size()
	var m: float = METRES[layer] if layer < METRES.size() else 1.0
	for r in rings + 1:
		var a := PI * r / rings
		for k in seg + 1:
			var b := TAU * k / seg
			# a rounded box more than a ball
			var o := Vector3(sin(a) * sin(b), cos(a), sin(a) * cos(b))
			var q := Vector3(signf(o.x) * pow(absf(o.x), 0.72), signf(o.y) * pow(absf(o.y), 0.8), signf(o.z) * pow(absf(o.z), 0.72))
			_corner(q * s * 0.5, (o / s).normalized(), col, clampf(0.55 + 0.45 * o.y, 0.35, 1.0), Vector2(k * s.x * 2.4 / seg, r * s.y * 1.4 / rings) / m, layer, 0.0)
	for r in rings:
		for k in seg:
			var q := i + r * (seg + 1) + k
			idx.append_array([q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1])
	xf = was

func sacks(p: Vector3, w: float, h: float, col: Color, yaw: float = 0.0) -> void:
	var was := xf
	xf = xf * at(p.x, p.y, p.z, yaw)
	var rows := maxi(int(round(h / 0.22)), 1)
	var sw := 0.62
	box(Vector3(0, 0, -0.2), Vector3(w - 0.5, h - 0.16, 0.34), SACK, col.darkened(0.45))
	for r in rows:
		var cnt := int(w / sw)
		var off := 0.5 * sw if r % 2 == 1 else 0.0
		for k in cnt:
			var x := -w * 0.5 + sw * (k + 0.5) + off
			if x > w * 0.5 - 0.1:
				continue
			for deep in (2 if r < rows - 1 else 1):
				blob(Vector3(x, h / rows * (r + 0.5), -0.36 * deep + rng.randf_range(-0.03, 0.03)), Vector3(sw * 1.16, h / rows * 1.5, 0.46), SACK, col.lightened(rng.randf_range(-0.08, 0.1)) if rng.randf() > 0.3 else col.darkened(0.12), rng.randf_range(-0.12, 0.12), 6, 3)
	xf = was

func mesh() -> ArrayMesh:
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
