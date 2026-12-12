extends RefCounted

## Moon Lander RELOADED look: a camera that follows the lander (zooming out high
## up), a layered sky in the world's colours (gradient, nebula clouds, stars,
## the world's sky body: Earth, moons, a ringed planet, suns, a giant), four
## parallax ridges fading into haze, shaded rock with
## strata, regolith specks, pads with blinking lights and a beacon beam,
## exhaust and dust particles, a ground shadow and a minimap.
## Cheap draw calls only for the many small things (rects, one polyline / polygon
## per layer): circles cost ~0.1 ms each in Godot 4.7 (CLAUDE.md gotchas).

const RIDGES := 4
# World colours (set from the engine's world() in setup()).
var SKY_TOP := Color("02030a")
var SKY_LOW := Color("0d1330")
var ROCK_TOP := Color("9a96a8")
var ROCK_DEEP := Color("221f2e")
var RIM := Color("e8e6f2")
var HAZE := Color("3a4a8a")
var NEBULA := Color("3b3f9a")
var ridge_cols: Array = []
var body := "earth"
var nebulae: Array = []        # [Vector2 0..1, radius k, alpha]
const PAD := Color("7dff3a")
const FOIL := Color("e0a93a")
const HULL := Color("d9dde8")
const MAX_PARTS := 220
## Per-world surface and air detail (owner 2026-12-12: "the planets need more detail").
## pits: dimples in the rock face; pockets: glowing seeps (+ bubbles); spikes: crystals /
## shards / obsidian on the surface; fissures: cracks in the rock; caps: snow on the
## ridge line; ripples: wind-sculpted sand lines; sparkles: glints; devils: dust
## whirls; amb: drifting air (snow, dust, spores, rain, ash); fog: extra haze;
## aurora / storm: sky shows. Colours are hex (8 digits = with alpha).
const DETAIL := {
	"The Moon": {"pits": 46, "pit": "05050c"},
	"Mars": {"pits": 34, "pit": "2a0c06", "fissures": 46, "fissure_col": "1a060288", "ripples": "ffb48a",
		"devils": 5, "amb": "dust", "amb_col": "e8a070", "fog": 0.10,
		"spikes": 26, "spike_col": "b4562e", "spike_h": 0.55},
	"Ice Moon": {"pits": 14, "pit": "10304a", "fissures": 60, "fissure_col": "e8faffa0", "caps": "f4fbff",
		"spikes": 90, "spike_col": "bfe6ff", "spike_h": 0.9, "pockets": 22, "pocket_col": "9fe8ff",
		"sparkles": 140, "amb": "snow", "amb_col": "ffffff", "fog": 0.05, "aurora": true},
	"Lava World": {"pits": 10, "pit": "060202", "fissures": 70, "spikes": 50, "spike_col": "2a1a1a", "spike_h": 0.8,
		"pockets": 26, "pocket_col": "ff6a1a", "bubbles": true, "amb": "ash", "amb_col": "6a5a5a", "fog": 0.08},
	"Dune World": {"pits": 8, "pit": "4a2a0c", "fissures": 20, "fissure_col": "4a2a1060", "ripples": "fff0c8",
		"devils": 6, "amb": "dust", "amb_col": "f0c88a", "fog": 0.12, "sparkles": 60, "sparkle_col": "fff6d8"},
	"Crystal World": {"pits": 8, "pit": "12082a", "spikes": 150, "spike_col": "c08aff", "spike_h": 1.3,
		"pockets": 28, "pocket_col": "ff5ae0", "sparkles": 160, "sparkle_col": "ffe8ff",
		"amb": "spores", "amb_col": "ff9af0", "fog": 0.04},
	"Toxic World": {"pits": 20, "pit": "0a1604", "fissures": 40, "fissure_col": "9aff3a70", "spikes": 34,
		"spike_col": "5a7a2a", "spike_h": 0.6, "pockets": 34, "pocket_col": "9aff3a", "bubbles": true,
		"amb": "spores", "amb_col": "caff6a", "fog": 0.14},
	"Storm Moon": {"pits": 22, "pit": "05060a", "spikes": 60, "spike_col": "3a4252", "spike_h": 1.0,
		"amb": "rain", "amb_col": "b4ccff", "fog": 0.08, "storm": true},
}

var cam := Vector2.ZERO
var zoom := 1.0
var stars: Array = []          # [Vector2 0..1, size, parallax]
var far: Array = []            # RIDGES ridges far → near: PackedVector2Array in layer units
var specks := PackedVector2Array()
var parts: Array = []          # [pos, vel, life, max_life, color, size]
## More detail (owner 2026-12-11): boulders on the surface (one triangle array, lit
## from above) and, on worlds with "lava", glowing cracks in the rock and rising embers.
var boulder_pts := PackedVector2Array()
var boulder_cols := PackedColorArray()
var boulder_idx := PackedInt32Array()
var lava := false
var cracks := PackedVector2Array()   # segment pairs for draw_multiline
var embers: Array = []               # [Vector2 world pos, speed, phase]
var wname := ""
var d := {}                          # this world's DETAIL
var decal_pts := PackedVector2Array()   # pits + seeps: one soft triangle array
var decal_cols := PackedColorArray()
var decal_idx := PackedInt32Array()
var bubbles: Array = []              # [x, y of seep, y of ground, phase]
var sparkles: Array = []             # [Vector2 world pos, phase]
var devils: Array = []               # [x, phase, speed]
var amb: Array = []                  # [Vector2 0..1, speed k, size]
var amb_off := Vector2.ZERO
var amb_v := Vector2.ZERO
var t := 0.0

func setup(eng) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4242 + eng.level
	var w: Dictionary = eng.world() if eng.has_method("world") else {}
	if not w.is_empty():
		SKY_TOP = Color(w.sky[0])
		SKY_LOW = Color(w.sky[1])
		ROCK_TOP = Color(w.rock[0])
		ROCK_DEEP = Color(w.rock[1])
		RIM = Color(w.rim)
		HAZE = Color(w.haze)
		NEBULA = Color(w.nebula)
		body = w.body
		ridge_cols = []
		for c in w.ridges:
			ridge_cols.append(Color(c))
	var jag: float = w.get("jag", 0.4)
	stars.clear()
	for i in 220:
		stars.append([Vector2(r.randf(), r.randf()), r.randf_range(1.0, 2.8), r.randf_range(0.01, 0.06)])
	nebulae.clear()
	for i in 7:
		nebulae.append([Vector2(r.randf(), r.randf_range(0.05, 0.5)), r.randf_range(0.15, 0.35), r.randf_range(0.05, 0.12)])
	# Far ridges: smooth and tall far away, jagged and low up close.
	far.clear()
	var nz := FastNoiseLite.new()
	nz.seed = r.randi()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.fractal_octaves = 3
	for layer in RIDGES:
		nz.frequency = 0.0025 + layer * 0.0012
		var pts := PackedVector2Array()
		var x := 0.0
		var amp := lerpf(170.0, 90.0, layer / float(RIDGES - 1))
		while x <= 5200.0:
			var y := nz.get_noise_2d(x, layer * 500.0) * amp - absf(nz.get_noise_2d(x * 3.0, layer * 900.0)) * amp * jag
			pts.append(Vector2(x, y))
			x += lerpf(40.0, 22.0, layer / float(RIDGES - 1))
		far.append(pts)
	_build_detail(eng, r, w)
	specks = PackedVector2Array()
	for i in 700:
		var sx: float = r.randf() * eng.size.x
		specks.append(Vector2(sx, eng.ground_at(sx) + r.randf_range(6.0, 140.0)))
	parts.clear()
	cam = eng.pos
	zoom = 0.8

func _build_detail(eng, r: RandomNumberGenerator, w: Dictionary) -> void:
	boulder_pts = PackedVector2Array()
	boulder_cols = PackedColorArray()
	boulder_idx = PackedInt32Array()
	var lit := ROCK_TOP.lerp(RIM, 0.25)
	var dark := ROCK_DEEP.lerp(ROCK_TOP, 0.25)
	for i in 160:
		var x: float = r.randf() * eng.size.x
		var on_pad := false
		for p in eng.pads:
			if x > p.x0 - 20.0 and x < p.x1 + 20.0:
				on_pad = true
		if on_pad:
			continue
		var gy: float = eng.ground_at(x)
		var rad := r.randf_range(4.0, 13.0)
		var c := Vector2(x, gy + rad * 0.35)
		var base := boulder_pts.size()
		boulder_pts.append(c)
		boulder_cols.append(dark.lerp(lit, 0.45))
		for k in 7:
			var a := PI + PI * k / 6.0          # upper half-dome, left to right
			var rr := rad * r.randf_range(0.75, 1.1)
			boulder_pts.append(c + Vector2(cos(a) * rr * 1.3, sin(a) * rr))
			boulder_cols.append(lit if k >= 2 and k <= 4 else dark)
		for k in 6:
			boulder_idx.append_array([base, base + 1 + k, base + 2 + k])
	lava = bool(w.get("lava", false))
	cracks = PackedVector2Array()
	embers.clear()
	_build_world_detail(eng, r, w)
	for i in int(d.get("fissures", 0)):
		var x0: float = r.randf() * eng.size.x
		var p := Vector2(x0, eng.ground_at(x0) + r.randf_range(14.0, 160.0))
		var dir := Vector2.RIGHT.rotated(r.randf_range(-0.6, 0.6)) * (1.0 if r.randf() < 0.5 else -1.0)
		for k in r.randi_range(3, 6):
			var q := p + dir.rotated(r.randf_range(-0.7, 0.7)) * r.randf_range(10.0, 26.0)
			q.y = maxf(q.y, eng.ground_at(q.x) + 8.0)
			cracks.append(p)
			cracks.append(q)
			p = q
	if not lava:
		return
	for i in 40:
		var x: float = r.randf() * eng.size.x
		embers.append([Vector2(x, eng.ground_at(x)), r.randf_range(18.0, 45.0), r.randf() * 10.0])

func _on_pad(eng, x: float, margin: float) -> bool:
	for p in eng.pads:
		if x > p.x0 - margin and x < p.x1 + margin:
			return true
	return false

## A soft ellipse (centre colour fading to the edge colour) into a triangle array.
func _ellipse(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, c: Vector2, rx: float, ry: float, c_in: Color, c_out: Color) -> void:
	var base := pts.size()
	pts.append(c)
	cols.append(c_in)
	for k in 17:
		var a := TAU * k / 16.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		cols.append(c_out)
	for k in 16:
		idx.append_array([base, base + 1 + k, base + 2 + k])

## Everything that makes each world look like itself (DETAIL table above).
func _build_world_detail(eng, r: RandomNumberGenerator, w: Dictionary) -> void:
	wname = String(w.get("name", ""))
	d = DETAIL.get(wname, {})
	decal_pts = PackedVector2Array()
	decal_cols = PackedColorArray()
	decal_idx = PackedInt32Array()
	bubbles.clear()
	sparkles.clear()
	devils.clear()
	amb.clear()
	amb_off = Vector2.ZERO
	if d.is_empty():
		return
	# Pits: soft dark dimples in the rock face (craters seen side-on).
	var pc := Color(String(d.get("pit", "000000")))
	for i in int(d.get("pits", 0)):
		var x: float = r.randf() * eng.size.x
		var rx := r.randf_range(10.0, 36.0)
		var c := Vector2(x, eng.ground_at(x) + r.randf_range(18.0, 100.0))
		_ellipse(decal_pts, decal_cols, decal_idx, c + Vector2(0, rx * 0.12), rx * 1.1, rx * 0.4, Color(RIM, 0.12), Color(RIM, 0.0))
		_ellipse(decal_pts, decal_cols, decal_idx, c, rx, rx * 0.36, Color(pc, 0.6), Color(pc, 0.0))
	# Seeps: glowing pockets in the rock (magma, acid, ice lenses, crystal veins).
	if d.has("pockets"):
		var sc := Color(String(d.pocket_col))
		for i in int(d.pockets):
			var x: float = r.randf() * eng.size.x
			var gy: float = eng.ground_at(x)
			var rx := r.randf_range(8.0, 24.0)
			var c := Vector2(x, gy + r.randf_range(26.0, 150.0))
			_ellipse(decal_pts, decal_cols, decal_idx, c, rx * 2.0, rx * 1.1, Color(sc, 0.22), Color(sc, 0.0))
			_ellipse(decal_pts, decal_cols, decal_idx, c, rx, rx * 0.42, Color(sc.lightened(0.3), 0.95), Color(sc, 0.0))
			if d.get("bubbles", false):
				bubbles.append([x, c.y, gy, r.randf()])
	# Spikes: crystals, ice shards, obsidian: two-facet triangles on the surface.
	if d.has("spikes"):
		var col := Color(String(d.spike_col))
		var hk := float(d.get("spike_h", 1.0))
		for i in int(d.spikes):
			var x: float = r.randf() * eng.size.x
			if _on_pad(eng, x, 30.0):
				continue
			for j in r.randi_range(2, 4):
				var bx := x + (j - 1.5) * r.randf_range(6.0, 10.0)
				if _on_pad(eng, bx, 18.0):
					continue
				var by: float = eng.ground_at(bx) + 6.0
				var hh := r.randf_range(22.0, 78.0) * hk
				var wd := r.randf_range(5.0, 11.0)
				var tip := Vector2(bx + r.randf_range(-0.25, 0.25) * hh, by - hh)
				var base := boulder_pts.size()
				boulder_pts.append_array(PackedVector2Array([Vector2(bx - wd, by), tip, Vector2(bx + wd * 0.1, by), Vector2(bx + wd, by)]))
				boulder_cols.append_array(PackedColorArray([col.lightened(0.15), col.lightened(0.55), col, col.darkened(0.5)]))
				boulder_idx.append_array([base, base + 1, base + 2, base + 2, base + 1, base + 3])
	for i in int(d.get("sparkles", 0)):
		var x: float = r.randf() * eng.size.x
		sparkles.append([Vector2(x, eng.ground_at(x) + r.randf_range(0.0, 60.0)), r.randf() * TAU])
	for i in int(d.get("devils", 0)):
		devils.append([r.randf() * eng.size.x, r.randf() * TAU, r.randf_range(14.0, 34.0)])
	if d.has("amb"):
		for i in 90:
			amb.append([Vector2(r.randf(), r.randf()), r.randf_range(0.6, 1.5), r.randf_range(1.5, 3.6)])

func reset_camera(eng) -> void:
	cam = eng.pos

## Particles + camera. flame: the engine is burning this frame.
func tick(eng, delta: float, flame: bool, field_size: Vector2) -> void:
	t += delta
	var wind: float = eng.wind_now() if eng.has_method("wind_now") else 0.0
	match String(d.get("amb", "")):
		"dust": amb_v = Vector2(0.12 + wind * 0.02, 0.004)
		"snow": amb_v = Vector2(wind * 0.012, 0.07)
		"spores": amb_v = Vector2(wind * 0.006, -0.04)
		"ash": amb_v = Vector2(wind * 0.01, 0.05)
		"rain": amb_v = Vector2(-0.16 + wind * 0.01, 1.1)
	amb_off += amb_v * delta
	var alt: float = eng.altitude()
	var want := lerpf(1.05, 0.62, clampf((alt - 80.0) / 600.0, 0.0, 1.0))
	zoom = lerpf(zoom, want, clampf(delta * 1.6, 0.0, 1.0))
	var look: Vector2 = eng.pos + Vector2(eng.vel.x * 0.6, eng.vel.y * 0.4 + 60.0)
	cam = cam.lerp(look, clampf(delta * 3.0, 0.0, 1.0))
	var half := field_size / (2.0 * zoom)
	cam.x = clampf(cam.x, half.x, maxf(half.x, eng.size.x - half.x))
	cam.y = clampf(cam.y, minf(half.y, eng.size.y - half.y), maxf(half.y, eng.size.y - half.y))
	if flame:
		var down := Vector2(-sin(eng.angle), cos(eng.angle))
		var nozzle: Vector2 = eng.pos + down * 10.0
		for i in 3:
			var v: Vector2 = eng.vel + down.rotated(randf_range(-0.25, 0.25)) * randf_range(120.0, 220.0)
			_add([nozzle, v, randf_range(0.25, 0.5), 0.5, Color(1.0, randf_range(0.6, 0.9), 0.3), randf_range(3.0, 6.0)])
		if alt < 140.0:
			var gx: float = eng.pos.x
			var gy: float = eng.ground_at(gx)
			for side in [-1, 1]:
				var v := Vector2(side * randf_range(80.0, 200.0) * (1.0 - alt / 140.0), randf_range(-40.0, -10.0))
				_add([Vector2(gx + side * randf_range(0, 14), gy - 2.0), v, randf_range(0.5, 1.0), 1.0, Color(0.75, 0.72, 0.8), randf_range(3.0, 7.0)])
	for p in parts:
		p[0] += p[1] * delta
		p[1] *= 1.0 - 1.8 * delta
		p[2] -= delta
	parts = parts.filter(func(p): return p[2] > 0.0)

func _add(p: Array) -> void:
	if parts.size() < MAX_PARTS:
		parts.append(p)

## Crash: a burst of hot debris and dust.
func burst(at: Vector2) -> void:
	for i in 60:
		var v := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 260.0)
		var hot := i % 2 == 0
		_add([at, v, randf_range(0.6, 1.6), 1.6, Color(1.0, 0.6, 0.2) if hot else Color(0.7, 0.68, 0.75), randf_range(3.0, 7.0)])

## Landing: a ring of dust.
func puff(at: Vector2) -> void:
	for i in 30:
		var side := -1 if i % 2 == 0 else 1
		_add([at, Vector2(side * randf_range(40.0, 160.0), randf_range(-30.0, -5.0)), randf_range(0.5, 1.2), 1.2, Color(0.75, 0.72, 0.8), randf_range(3.0, 6.0)])

## World -> field pixel.
func to_screen(p: Vector2, s: Vector2) -> Vector2:
	return (p - cam) * zoom + s / 2.0

func draw(c: Control, eng, flame: bool, show_lander: bool, draw_lander: Callable) -> void:
	var s := c.size
	# Sky: one gradient quad, then nebula clouds, stars and the world's sky body.
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW]))
	for nb in nebulae:
		var np: Vector2 = nb[0] * s - Vector2(cam.x * 0.02, cam.y * 0.01)
		np.x = fposmod(np.x, s.x * 1.4) - s.x * 0.2
		_glow(c, np, s.x * nb[1], Color(NEBULA, nb[2]))
	for st in stars:
		var p: Vector2 = st[0] * s - Vector2(cam.x * st[2], cam.y * st[2] * 0.5)
		p = Vector2(fposmod(p.x, s.x), fposmod(p.y, s.y))
		var tw := 0.45 + 0.35 * sin(t * 2.0 + st[0].x * 40.0)
		c.draw_rect(Rect2(p, Vector2(st[1], st[1])), Color(1, 1, 1, tw))
	_sky_body(c, s)
	_sky_shows(c, s)
	# Four ridges far → near: each moves more with the camera, a haze band between.
	var horizon: float = s.y * 0.5 - (cam.y - eng.size.y * 0.5) * 0.08 * zoom
	for layer in far.size():
		var k := layer / float(maxi(1, far.size() - 1))
		var par := lerpf(0.06, 0.45, k)
		var base: float = horizon + s.y * lerpf(0.04, 0.3, k) - (cam.y - eng.size.y * 0.5) * par * zoom
		var col: Color = ridge_cols[layer] if layer < ridge_cols.size() else Color("1a1d38")
		col = col.lerp(SKY_LOW, lerpf(0.45, 0.0, k))      # far ridges sink into the sky
		var ox := cam.x * par
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var src: PackedVector2Array = far[layer]
		for p in src:
			var x := p.x - ox
			if x < -60.0 or x > s.x + 60.0:
				continue
			pts.append(Vector2(x, base + p.y))
			cols.append(col.lightened(0.12 * (1.0 - k)))
		if pts.size() < 2:
			continue
		pts.append(Vector2(pts[pts.size() - 1].x, s.y))
		pts.append(Vector2(pts[0].x, s.y))
		cols.append(col.darkened(0.35))
		cols.append(col.darkened(0.35))
		c.draw_polygon(pts, cols)
		# Haze in front of this ridge's foot.
		var hz := Color(HAZE, 0.10 * (1.0 - k) + 0.03 + float(d.get("fog", 0.0)) * (1.0 - k * 0.5))
		c.draw_polygon(PackedVector2Array([Vector2(0, base - 40.0), Vector2(s.x, base - 40.0), Vector2(s.x, base + 120.0), Vector2(0, base + 120.0)]),
			PackedColorArray([Color(hz, 0.0), Color(hz, 0.0), hz, hz]))
	if eng.terrain.is_empty():
		return
	# World layer.
	c.draw_set_transform(s / 2.0 - cam * zoom, 0.0, Vector2(zoom, zoom))
	var x0 := cam.x - s.x / (2.0 * zoom) - 20.0
	var x1 := cam.x + s.x / (2.0 * zoom) + 20.0
	var bottom: float = eng.size.y + 400.0
	# Pad beacons behind the rock.
	for p in eng.pads:
		if p.x1 < x0 or p.x0 > x1:
			continue
		var mx: float = (p.x0 + p.x1) / 2.0
		var a := 0.07 + 0.04 * sin(t * 3.0)
		c.draw_rect(Rect2(mx - 10, p.y - 900, 20, 900), Color(PAD, a))
		c.draw_rect(Rect2(mx - 3, p.y - 900, 6, 900), Color(PAD, a * 1.6))
	var surf := PackedVector2Array()
	for p in eng.terrain:
		if p.x >= x0 - 12.0 and p.x <= x1 + 12.0:
			surf.append(p)
	if surf.size() >= 2:
		var poly := surf.duplicate()
		var cols := PackedColorArray()
		var top: float = eng.highest_point()
		for p in surf:
			cols.append(ROCK_TOP.lerp(ROCK_DEEP, clampf((p.y - top) / (eng.size.y - top) * 0.7, 0.0, 0.7)))
		poly.append(Vector2(surf[surf.size() - 1].x, bottom))
		poly.append(Vector2(surf[0].x, bottom))
		cols.append(ROCK_DEEP)
		cols.append(ROCK_DEEP)
		c.draw_polygon(poly, cols)
		# Strata bands under the surface.
		for k in [1, 2, 3]:
			var band := PackedVector2Array()
			for p in surf:
				band.append(p + Vector2(0, 26.0 * k + 10.0 * sin(p.x * 0.01 + k)))
			c.draw_polyline(band, Color(0, 0, 0, 0.16 - k * 0.03), 3.0)
		for sp in specks:
			if sp.x > x0 and sp.x < x1:
				c.draw_rect(Rect2(sp, Vector2(3, 3)), Color(0, 0, 0, 0.18))
		if d.has("ripples"):
			var rc := Color(String(d.ripples))
			for k in [1, 2, 3, 4]:
				var rip := PackedVector2Array()
				for p in surf:
					rip.append(p + Vector2(0, 12.0 * k + 5.0 * sin(p.x * 0.045 + k * 2.0)))
				c.draw_polyline(rip, Color(rc, 0.14 - k * 0.022), 2.0)
		if decal_idx.size() > 0:
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), decal_idx, decal_pts, decal_cols)
		for bb in bubbles:
			if bb[0] < x0 or bb[0] > x1:
				continue
			var life := fmod(t * 0.45 + float(bb[3]), 1.0)
			var by := lerpf(float(bb[1]), float(bb[2]), life)
			c.draw_rect(Rect2(bb[0] + sin(t * 3.0 + float(bb[3]) * 9.0) * 3.0, by, 3, 3), Color(Color(String(d.pocket_col)), 1.0 - life * 0.6))
		if cracks.size() > 0:
			if lava:
				var glow := 0.55 + 0.25 * sin(t * 1.7)
				c.draw_multiline(cracks, Color(1.0, 0.45, 0.1, glow * 0.5), 5.0)
				c.draw_multiline(cracks, Color(1.0, 0.85, 0.35, glow), 2.0)
			else:
				c.draw_multiline(cracks, Color(String(d.get("fissure_col", "00000070"))), 2.0)
		for sk in sparkles:
			if sk[0].x < x0 or sk[0].x > x1:
				continue
			var a := sin(t * 2.6 + float(sk[1]))
			if a > 0.55:
				var sc := Color(Color(String(d.get("sparkle_col", "ffffff"))), (a - 0.55) * 2.0)
				c.draw_rect(Rect2(sk[0] - Vector2(1, 4), Vector2(2, 8)), sc)
				c.draw_rect(Rect2(sk[0] - Vector2(4, 1), Vector2(8, 2)), sc)
		if d.has("caps"):
			var cap := Color(String(d.caps))
			var cp := PackedVector2Array()
			for p in surf:
				cp.append(p + Vector2(0, 4.0))
			c.draw_polyline(cp, Color(cap, 0.55), 9.0)
			c.draw_polyline(surf, Color(cap, 0.8), 4.0)
		if boulder_idx.size() > 0:
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), boulder_idx, boulder_pts, boulder_cols)
		c.draw_polyline(surf, Color(RIM, 0.85), 2.5)
		if lava:
			for em in embers:
				var life := fmod(t + float(em[2]), 4.0) / 4.0
				var ep: Vector2 = em[0] + Vector2(sin(t * 2.0 + float(em[2])) * 6.0, -life * float(em[1]) * 4.0)
				if ep.x > x0 and ep.x < x1:
					c.draw_rect(Rect2(ep, Vector2(3, 3)), Color(1.0, 0.7 - life * 0.4, 0.2, 1.0 - life))
	# Dust whirls standing on the ground.
	for dv in devils:
		var dx: float = fposmod(float(dv[0]) + t * float(dv[2]), eng.size.x)
		if dx < x0 - 60.0 or dx > x1 + 60.0:
			continue
		var dgy: float = eng.ground_at(dx)
		var dcol := Color(String(d.get("amb_col", "e8a070")))
		for i in 12:
			var wdt := 5.0 + i * 3.2
			var sx := sin(t * 2.4 + i * 0.7 + float(dv[1])) * i * 2.4
			c.draw_rect(Rect2(dx + sx - wdt / 2.0, dgy - 10.0 - i * 15.0, wdt, 9.0), Color(dcol, 0.30 - i * 0.02))
	# Pads: metal deck, struts, blinking lights, the multiplier.
	var font := ThemeDB.fallback_font
	for p in eng.pads:
		if p.x1 < x0 or p.x0 > x1:
			continue
		var w: float = p.x1 - p.x0
		c.draw_rect(Rect2(p.x0, p.y - 4, w, 8), Color("5b6170"))
		c.draw_rect(Rect2(p.x0, p.y - 5, w, 3), Color("c8cdd8"))
		for i in 4:
			var bx: float = p.x0 + 6 + (w - 12) * i / 3.0
			c.draw_rect(Rect2(bx - 2, p.y + 4, 4, 14), Color("3b404c"))
		var on := int(t * 2.5) % 2 == 0
		for ex in [p.x0, p.x1 - 6]:
			c.draw_rect(Rect2(ex, p.y - 10, 6, 6), PAD if on else Color(PAD, 0.25))
		c.draw_string(font, Vector2(p.x0, p.y + 40), "×%d" % p.mult, HORIZONTAL_ALIGNMENT_CENTER, w, 24, PAD)
	# Lander shadow on the ground below.
	if show_lander:
		var gy: float = eng.ground_at(eng.pos.x)
		var alt: float = eng.altitude()
		if alt < 500.0:
			var sw := 30.0 * (1.0 - alt / 700.0)
			c.draw_rect(Rect2(eng.pos.x - sw / 2.0, gy - 2, sw, 4), Color(0, 0, 0, 0.45 * (1.0 - alt / 500.0)))
	for p in parts:
		var a := clampf(p[2] / p[3], 0.0, 1.0)
		var sz: float = p[5] * (0.6 + a * 0.6)
		c.draw_rect(Rect2(p[0] - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), Color(p[4], a))
	if show_lander:
		draw_lander.call(c, eng.pos, eng.angle, 1.25, flame)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_air(c)
	_minimap(c, eng)

## Sky shows: aurora curtains (Ice Moon), storm clouds + lightning (Storm Moon).
func _sky_shows(c: Control, s: Vector2) -> void:
	if d.get("aurora", false):
		var cols := [Color(0.2, 1.0, 0.6), Color(0.3, 0.8, 1.0), Color(0.65, 0.5, 1.0)]
		for b in 3:
			var pts := PackedVector2Array()
			for k in 25:
				pts.append(Vector2(s.x * k / 24.0, s.y * (0.14 + 0.07 * b) + sin(k * 0.5 + t * 0.4 + b * 2.0) * s.y * 0.03))
			c.draw_polyline(pts, Color(cols[b], 0.07), 38.0)
			c.draw_polyline(pts, Color(cols[b], 0.14), 12.0)
			c.draw_polyline(pts, Color(cols[b], 0.28), 3.0)
	if d.get("storm", false):
		for i in 5:
			var cx := fposmod(s.x * i * 0.23 + t * 6.0 * (1.0 + i * 0.2), s.x * 1.4) - s.x * 0.2
			_glow(c, Vector2(cx, s.y * (0.05 + 0.05 * (i % 3))), s.x * 0.36, Color(0.03, 0.04, 0.09, 0.5))
		var cyc := fmod(t, 6.5)
		var flash := 0.0
		if cyc < 0.10:
			flash = 1.0 - cyc / 0.10
		elif cyc > 0.22 and cyc < 0.30:
			flash = 0.6 * (1.0 - (cyc - 0.22) / 0.08)
		if flash > 0.0:
			c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.75, 0.85, 1.0, 0.2 * flash))
			var lr := RandomNumberGenerator.new()
			lr.seed = int(t / 6.5) + 77
			var bx := lr.randf_range(0.1, 0.9) * s.x
			var bolt := PackedVector2Array()
			for k in 9:
				bolt.append(Vector2(bx + lr.randf_range(-26.0, 26.0) * (1.0 if k > 0 else 0.0), s.y * 0.58 * k / 8.0))
			c.draw_polyline(bolt, Color(0.92, 0.96, 1.0, flash), 3.0)

## Drifting air in front of everything: snow, dust streaks, spores, ash, rain.
func _air(c: Control) -> void:
	if amb.is_empty():
		return
	var s := c.size
	var col := Color(String(d.get("amb_col", "ffffff")))
	var kind := String(d.get("amb", ""))
	var lines := PackedVector2Array()
	for a in amb:
		var q: Vector2 = a[0] + amb_off * float(a[1])
		var p := Vector2(fposmod(q.x, 1.0) * s.x, fposmod(q.y, 1.0) * s.y)
		if kind == "rain" or kind == "dust":
			var ln := 20.0 if kind == "rain" else 12.0 + absf(amb_v.x) * 40.0
			lines.append(p)
			lines.append(p - amb_v.normalized() * ln * float(a[1]))
		else:
			var z: float = a[2]
			c.draw_rect(Rect2(p, Vector2(z, z)), Color(col, 0.55 if kind != "ash" else 0.4))
	if lines.size() > 0:
		c.draw_multiline(lines, Color(col, 0.35 if kind == "rain" else 0.25), 1.5)

## A soft round glow from stacked rects is too many calls: one 16-sided fan with a clear rim.
func _glow(c: Control, at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([at])
	var cols := PackedColorArray([col])
	for i in 17:
		pts.append(at + Vector2.RIGHT.rotated(TAU * i / 16.0) * r)
		cols.append(Color(col, 0.0))
	var idx := PackedInt32Array()
	for i in 16:
		idx.append_array([0, i + 1, i + 2])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, cols)

## The world's sky body: barely moves with the camera.
func _sky_body(c: Control, s: Vector2) -> void:
	var ep := Vector2(s.x * 0.78 - cam.x * 0.01, s.y * 0.16 - cam.y * 0.01)
	var er := minf(s.x, s.y) * 0.075
	match body:
		"earth":
			c.draw_circle(ep, er * 1.25, Color(0.3, 0.55, 1.0, 0.12))
			c.draw_circle(ep, er, Color("2d6fd6"))
			c.draw_circle(ep + Vector2(-er * 0.3, -er * 0.2), er * 0.45, Color("3f9c55"))
			c.draw_circle(ep + Vector2(er * 0.45, er * 0.05), er * 0.82, Color(0.01, 0.015, 0.05, 0.82))
		"moons":
			c.draw_circle(ep, er * 0.55, Color(RIM, 0.85))
			c.draw_circle(ep + Vector2(er * 0.2, -er * 0.1), er * 0.5, Color(SKY_TOP, 0.75))
			c.draw_circle(ep + Vector2(-er * 2.4, er * 0.9), er * 0.28, Color(RIM, 0.7))
		"ringed":
			var gp := ep + Vector2(-er * 0.5, er * 0.3)
			_glow(c, gp, er * 3.0, Color(HAZE, 0.18))
			c.draw_circle(gp, er * 1.6, Color(HAZE.darkened(0.2), 0.95))
			c.draw_circle(gp + Vector2(er * 0.5, er * 0.3), er * 1.4, Color(SKY_TOP, 0.55))
			c.draw_set_transform(gp, -0.25, Vector2(1.0, 0.28))
			c.draw_arc(Vector2.ZERO, er * 2.6, 0.0, TAU, 48, Color(RIM, 0.55), er * 0.35)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"sun":
			_glow(c, ep, er * 4.0, Color(HAZE, 0.35))
			c.draw_circle(ep, er * 0.9, Color(1.0, 0.85, 0.6))
		"twin_suns":
			_glow(c, ep, er * 4.5, Color(1.0, 0.9, 0.6, 0.35))
			c.draw_circle(ep, er * 0.8, Color(1.0, 0.95, 0.8))
			c.draw_circle(ep + Vector2(-er * 2.0, er * 0.6), er * 0.45, Color(1.0, 0.7, 0.4))
		"giant":
			var gp := Vector2(s.x * 0.2 - cam.x * 0.01, s.y * 0.2 - cam.y * 0.01)
			_glow(c, gp, er * 4.5, Color(NEBULA, 0.15))
			c.draw_circle(gp, er * 2.6, HAZE.darkened(0.35))
			c.draw_circle(gp + Vector2(er * 0.9, er * 0.4), er * 2.3, Color(SKY_TOP, 0.6))

## Top-right: the whole map, pads, the lander and the current view.
func _minimap(c: Control, eng) -> void:
	var s := c.size
	var w := minf(200.0, s.x * 0.3)
	var h: float = w * eng.size.y / eng.size.x
	var o := Vector2(s.x - w - 12.0, 100.0)  # below the top bar (the scene is full screen)
	c.draw_rect(Rect2(o, Vector2(w, h)), Color(0, 0, 0, 0.55))
	var k: float = w / eng.size.x
	var pts := PackedVector2Array()
	var stepn := maxi(1, int(eng.terrain.size() / 80.0))
	for i in range(0, eng.terrain.size(), stepn):
		pts.append(o + eng.terrain[i] * k)
	pts.append(o + eng.terrain[eng.terrain.size() - 1] * k)
	c.draw_polyline(pts, Color(RIM, 0.7), 1.5)
	for p in eng.pads:
		c.draw_rect(Rect2(o + Vector2(p.x0, p.y - 3) * k, Vector2(maxf(3.0, (p.x1 - p.x0) * k), 3)), PAD)
	var vw := c.size / zoom * k
	c.draw_rect(Rect2(o + cam * k - vw / 2.0, vw).intersection(Rect2(o, Vector2(w, h))), Color(1, 1, 1, 0.35), false, 1.0)
	c.draw_rect(Rect2(o + eng.pos * k - Vector2(2.5, 2.5), Vector2(5, 5)), Color("29e6ff"))
