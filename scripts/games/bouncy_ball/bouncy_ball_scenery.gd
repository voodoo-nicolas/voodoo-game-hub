extends Node3D

## Ball Climb: the world round the climb. The land far below, a drawn skyline (in the sky shader), tall things you
## climb past (towers, trees, mesas, cranes, planets...), clouds, things in the air (snow, leaves, embers, rain)
## and things that fly by (balloons, airships, gulls). One set per place, kept while the place stays.
## Tall things stand 24 m out or more: the camera goes round the tower at 16 m.

const Geo = preload("res://scripts/games/bouncy_ball/bouncy_ball_geo.gd")
const Mats = preload("res://scripts/games/bouncy_ball/bouncy_ball_mats.gd")

## [how many, nearest, farthest, smallest, biggest] ; "up" = floats at any height up to this
const TALL := {
	"keep": [5, 34, 80, 0.8, 1.7], "pine": [70, 24, 75, 0.7, 1.5], "rockspire": [9, 34, 85, 0.6, 1.5], "house": [34, 26, 95, 0.9, 1.6], "watertower": [5, 30, 70, 0.9, 1.3],
	"jungle": [46, 25, 80, 0.8, 1.9], "palm": [26, 23, 60, 0.8, 1.4], "ruin": [6, 28, 60, 0.8, 1.4], "mesa": [9, 38, 95, 0.7, 1.5], "cactus": [26, 22, 60, 0.7, 1.5], "arch": [2, 34, 60, 0.9, 1.4],
	"chimney": [9, 28, 80, 0.8, 1.6], "bigear": [6, 26, 60, 0.7, 1.4], "skyscraper": [20, 30, 100, 0.7, 1.7], "snowpine": [44, 24, 75, 0.7, 1.7], "icespire": [10, 32, 85, 0.6, 1.5],
	"column": [14, 24, 60, 0.9, 1.2], "bookcase": [10, 26, 50, 0.9, 1.3], "chandelier": [9, 20, 45, 0.9, 1.3], "basaltspire": [9, 30, 85, 0.6, 1.5],
	"biglolly": [12, 26, 80, 0.7, 2.0], "bigcane": [10, 24, 70, 0.8, 1.8], "cupcake": [7, 26, 60, 0.8, 1.7], "pyramid": [4, 55, 105, 0.8, 1.6], "obelisk": [6, 26, 60, 0.8, 1.4],
	"searock": [10, 26, 85, 0.7, 1.7], "sailboat": [6, 30, 85, 0.9, 1.3], "planet": [2, 85, 110, 0.8, 1.3], "asteroid": [22, 28, 80, 0.5, 2.2], "satellite": [4, 30, 60, 0.9, 1.4],
	"gianttree": [8, 34, 85, 0.8, 1.5], "bigshroom": [12, 23, 50, 0.7, 1.7], "crane": [4, 30, 65, 0.9, 1.4], "frame": [4, 34, 70, 0.8, 1.3], "floatisle": [14, 28, 75, 0.7, 1.8],
}
const FLOATS := {"chandelier": 100.0, "planet": 90.0, "asteroid": 110.0, "satellite": 100.0, "floatisle": 105.0}
const FLYERS := {"Red Brick Row": "balloon", "Red Canyon": "balloon", "Clockwork Tower": "airship", "Storm Lighthouse": "gull", "Giant Dam": "gull", "Candy Castle": "balloon", "Star Station": "rocket",
	"Building Site": "balloon", "Emerald Spire": "gull", "Desert Temple": "balloon", "Golden Summit": "airship", "Cloud Temple": "gull"}

var env: Environment
var sky_mat: ShaderMaterial
var ground: MeshInstance3D
var stuff: Node3D                    # tall things, clouds, flyers of this place
var air: CPUParticles3D
var flyers: Array = []               # [node, radius, height, speed, phase]
var key := ""

func setup(e: Environment) -> void:
	env = e
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = Mats.shader(Mats.SKY)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	ground = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 520)
	pm.subdivide_width = 7
	pm.subdivide_depth = 7
	ground.mesh = pm
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	air = CPUParticles3D.new()
	air.local_coords = false
	air.emitting = false
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(air)

## The colours of the place now: {top, hor, ambient, sun, sun_k, stars, moon, tint}. Night and Skull Mode change them.
static func mood(place: Dictionary, night: bool, skull: bool) -> Dictionary:
	var m := {"top": Color(place.sky[0]), "hor": Color(place.sky[1]), "ambient": Color(place.ambient), "sun": Color(place.sun[0]), "sun_k": float(place.sun[1]),
		"stars": float(place.stars), "moon": 0.0, "moon_col": Color("fff4dc"), "tint": Color.WHITE, "clouds": 0.55}
	if skull:
		m.merge({"top": Color("050003"), "hor": Color("5a0c16"), "ambient": Color("c06a6a"), "sun": Color("ffb0a0"), "sun_k": 0.95, "stars": 0.8, "moon": 1.0,
			"moon_col": Color("ff3a24"), "tint": Color("866068"), "clouds": 0.15}, true)
	elif night and float(place.stars) < 0.4:
		m.top = (m.top as Color).lerp(Color("050a26"), 0.86)
		m.hor = (m.hor as Color).lerp(Color("2a3a7a"), 0.78)
		m.ambient = (m.ambient as Color).lerp(Color("6a7ad0"), 0.6)
		m.sun = Color("b8c8ff")
		m.sun_k = 0.75
		m.stars = 1.0
		m.moon = 1.0
		m.clouds = 0.3
	elif night:   # places that are dark already see the dawn
		m.top = (m.top as Color).lerp(Color("4a78c8"), 0.55)
		m.hor = (m.hor as Color).lerp(Color("ffb890"), 0.7)
		m.ambient = (m.ambient as Color).lerp(Color("ffd8d0"), 0.4)
		m.sun = Color("ffd8b0")
		m.sun_k = 1.25
		m.stars = m.stars * 0.3
	elif float(place.stars) >= 0.4 and place.far != "space":
		m.moon = 1.0
	return m

func show_place(place: Dictionary, night: bool, skull: bool, closed: bool) -> void:
	var k := "%s %s %s" % [place.name, night, skull]
	if k == key:
		return
	key = k
	var m := mood(place, night, skull)
	for p in [["top", m.top], ["hor", m.hor], ["far_col", Color(place.far_col).lerp(m.top, 0.65 if night or skull else 0.0)], ["lit", Color(place.win)], ["stars", m.stars], ["moon", m.moon],
			["moon_col", m.moon_col], ["clouds", 0.0 if place.far in ["space", "hall"] else m.clouds], ["far_kind", Mats.FAR[place.far]]]:
		sky_mat.set_shader_parameter(p[0], p[1])
	env.fog_light_color = m.hor
	_ground(place, m)
	if stuff:
		stuff.queue_free()
	stuff = Node3D.new()
	add_child(stuff)
	flyers.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(place.name)
	var tint: Color = m.tint
	if night:
		tint = Color("8a94d0")
	var done := {}
	for t in place.tall:
		done[t] = int(done.get(t, 0)) + 1
	for t in done:
		_tall(t, done[t], place, tint, rng, closed)
	if place.shape != "well" and not place.far in ["space", "hall"]:
		_clouds(m, rng)
	if FLYERS.has(place.name) and not skull:
		_flyers(FLYERS[place.name], tint, rng)
	_air(str(place.air), m)

func _ground(place: Dictionary, m: Dictionary) -> void:
	var g: String = place.ground
	ground.visible = g != "none"
	ground.position.y = -0.62 if g != "clouds" else -7.0
	var mt := ShaderMaterial.new()
	mt.shader = Mats.shader(Mats.GROUND)
	var kind: int = {"water": 1, "lava": 2, "clouds": 3}.get(g, 0)
	if not kind in [1, 3]:
		mt.set_shader_parameter("tex_a", Mats.pictures(g)[0])
		mt.set_shader_parameter("size", Mats.metres(g))
	mt.set_shader_parameter("kind", kind)
	mt.set_shader_parameter("tint", Color(place.ground_tint) * m.tint)
	mt.set_shader_parameter("haze", m.hor)
	mt.set_shader_parameter("sky_top", m.top)
	ground.material_override = mt

func _spots(count: int, r0: float, r1: float, rng: RandomNumberGenerator, taken: Array, gap: float) -> Array:
	var out: Array = []
	for i in count:
		for tries in 12:
			var a := rng.randf() * TAU
			var r := lerpf(r0, r1, sqrt(rng.randf()))
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var ok := true
			for q in taken:
				if p.distance_to(q[0]) < gap + float(q[1]):
					ok = false
					break
			if ok:
				out.append(p)
				taken.append([p, gap])
				break
	return out

var _taken: Array = []

func _tall(kind: String, times: int, place: Dictionary, tint: Color, rng: RandomNumberGenerator, _closed: bool) -> void:
	var d: Array = TALL[kind]
	if stuff.get_child_count() == 0:
		_taken = []
	var variants := 2 if kind in ["house", "skyscraper", "jungle", "mesa", "keep", "biglolly", "asteroid", "planet", "rockspire", "icespire", "basaltspire", "floatisle"] else 1
	var room: float = {"pine": 1.6, "snowpine": 1.8, "cactus": 1.5, "palm": 2.0, "jungle": 2.6, "house": 5.0, "skyscraper": 6.5, "mesa": 9.0, "pyramid": 16.0, "keep": 6.0, "gianttree": 8.0}.get(kind, 4.0)
	var spots := _spots(int(d[0]) * (1 if times == 1 else 1 + times / 2), d[1], d[2], rng, _taken, room)
	for v in variants:
		var mesh := Geo.mesh(_build(kind, v, place, tint))
		var list: Array = []
		for i in spots.size():
			if i % variants == v:
				list.append(spots[i])
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var k := rng.randf_range(d[3], d[4])
			var p: Vector3 = list[i]
			p.y = -0.6
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			if kind in ["house", "skyscraper", "frame"]:
				turn = Basis(Vector3.UP, roundf(rng.randf() * 4.0) * PI / 2.0)
			if FLOATS.has(kind):
				p.y = lerpf(-4.0, FLOATS[kind], (i + rng.randf()) / list.size())
				if kind == "asteroid":
					turn = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0))
			mm.set_instance_transform(i, Transform3D(turn.scaled(Vector3(k, k * rng.randf_range(0.85, 1.25) if not FLOATS.has(kind) else k, k)), p))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stuff.add_child(mi)

## One tall thing: [[textured part, its material], [coloured part, its material]].
func _build(kind: String, v: int, place: Dictionary, tint: Color) -> Array:
	var g = Geo.new()                  # coloured
	var t = Geo.new()                  # with the picture `tex`
	var tex := ""
	var tex_tint := tint
	var W := Color.WHITE
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + v * 131
	var win := Color(place.win)
	match kind:
		"keep":
			tex = place.wall if place.wall in ["castle", "basalt", "gold"] else "castle"
			t.tile = 5.0
			var h := 26.0 + v * 12.0
			t.tube(Vector3(0, -3, 0), Vector3(0, h, 0), 3.4, 3.0, W, 14, false)
			t.tube(Vector3(0, h, 0), Vector3(0, h + 2.4, 0), 3.7, 3.7, W, 14)
			t.tube(Vector3(5.0, -3, 2), Vector3(5.0, h * 0.6, 2), 2.0, 1.8, W, 12, false)
			t.box(Vector3(2.6, h * 0.2, 1.2), Vector3(5, h * 0.42, 2.4), W)
			var rc := Color("5a3a9a") if place.wall == "castle" else (Color("7a2018") if place.wall == "basalt" else Color("c83a30"))
			g.tube(Vector3(0, h + 2.4, 0), Vector3(0, h + 9.5, 0), 4.2, 0.0, rc.darkened(0.15), 14, true, true, rc.lightened(0.25))
			g.tube(Vector3(5.0, h * 0.6, 2), Vector3(5.0, h * 0.6 + 5, 2), 2.6, 0.0, rc.darkened(0.15), 12, true, true, rc.lightened(0.25))
			g.tube(Vector3(0, h + 9.3, 0), Vector3(0, h + 12, 0), 0.08, 0.08, Color("d8c890"), 5)
			g.tri(Vector3(0, h + 11.8, 0), Vector3(0, h + 10.4, 0), Vector3(2.4, h + 11.1, 0), Color("ffc83c"), Vector3.BACK)
			for k in 10:
				var a := k * 2.4
				g.box(Vector3(cos(a) * 3.2, 5 + k * h / 11.0, sin(a) * 3.2), Vector3(0.5, 1.7, 0.8), Geo.glow(win, 0.9), Basis(Vector3.UP, -a))
		"pine", "snowpine":
			var snow := kind == "snowpine"
			g.tube(Vector3(0, -1, 0), Vector3(0, 2.4, 0), 0.32, 0.25, Color("5a4030"), 6, false)
			for k in 4:
				var y := 1.4 + k * 1.75
				var rr := 2.3 - k * 0.48
				var gc := (Color("2f6a5a") if snow else Color("2c5a7a")).lightened(k * 0.06)
				g.tube(Vector3(0, y, 0), Vector3(0, y + 2.9, 0), rr, 0.05, gc.darkened(0.25), 8, false, true, gc)
				if snow:
					g.tube(Vector3(0, y + 1.0, 0), Vector3(0, y + 2.95, 0), rr * 0.70, 0.05, Color("f4faff"), 8, false)
		"rockspire", "icespire", "basaltspire", "searock":
			var ice := kind == "icespire"
			var c1: Color = {"rockspire": Color("6a5aa0") if place.wall == "castle" else Color("8a8078"), "icespire": Color("9ad8ff"), "basaltspire": Color("3a2a30"), "searock": Color("4a5058")}[kind]
			if place.wall == "gold":
				c1 = Color("c87a50")
			tex = {"rockspire": "rock", "icespire": "ice", "basaltspire": "basalt", "searock": "rock"}[kind]
			t.tile = 8.0
			var hh: float = {"rockspire": 34.0, "icespire": 38.0, "basaltspire": 32.0, "searock": 9.0}[kind] * (1.0 + v * 0.7)
			var tw := c1.lightened(0.35) if tex == "rock" else W
			if kind == "searock":   # low and round, not a spire
				for q in [[0.0, 0.0, 1.0, 4.4], [4.6, 1.5, 0.55, 3.2], [-3.8, 3.0, 0.42, 3.0], [1.0, -4.4, 0.3, 2.6]]:
					t.ball(Vector3(q[0], hh * float(q[2]) * 0.25, q[1]), Vector3(q[3], hh * float(q[2]) * 0.75, float(q[3]) * 0.9), tw, 9, 6, 0.22, int(q[3] * 10.0) + v)
			for q in [] if kind == "searock" else [[0.0, 0.0, 1.0, 5.0], [4.5, 1.5, 0.62, 3.6], [-3.5, 3.0, 0.45, 3.4], [1.0, -4.2, 0.34, 3.0]]:
				var prev := Vector3(q[0], -3.0, q[1])
				var pr: float = q[3]
				for k in 4:
					var f := (k + 1) / 4.0
					var nr: float = q[3] * (1.0 - f * f * 0.92) * r.randf_range(0.9, 1.1)
					var nx := Vector3(q[0] + r.randf_range(-0.8, 0.8), hh * q[2] * f, q[1] + r.randf_range(-0.8, 0.8))
					t.tube(prev, nx, pr, nr if k < 3 else 0.15, tw, 7, false, false)
					prev = nx
					pr = nr
				if ice:
					g.tube(prev - Vector3(0, hh * 0.05, 0), prev + Vector3(0, 1.4, 0), 0.7, 0.0, Color("ffffff"), 6, false)
			if kind == "searock":
				g.ball(Vector3(1.5, -0.1, 0.5), Vector3(8.5, 0.35, 8.0), Color("e8f8ff"), 12, 4, 0.12, 4)
		"house":
			var hues := [Color("e8b078"), Color("d8685a"), Color("e8d8b0"), Color("8ab0b8")]
			var hh := 9.0 + v * 6.0
			tex = "town" if place.wall != "brass" else "town"
			t.tile = 3.2
			t.box(Vector3(0, hh / 2 - 1, 0), Vector3(7.5, hh + 2, 6.5), [W, Color("ffe8c8")][v])
			g.box(Vector3(0, hh + 0.1, 0), Vector3(8.1, 0.5, 7.1), Color("e8dcc0"))
			var roof: Color = [Color("7a4a5a"), Color("4a6a80")][v]
			if v == 0:
				g.quad(Vector3(-4.2, hh + 0.3, 3.6), Vector3(4.2, hh + 0.3, 3.6), Vector3(4.2, hh + 3.6, 0), Vector3(-4.2, hh + 3.6, 0), roof, Vector3(0, 0.7, 0.7))
				g.quad(Vector3(-4.2, hh + 0.3, -3.6), Vector3(4.2, hh + 0.3, -3.6), Vector3(4.2, hh + 3.6, 0), Vector3(-4.2, hh + 3.6, 0), roof.lightened(0.1), Vector3(0, 0.7, -0.7))
				for x in [-3.75, 3.75]:
					g.tri(Vector3(x, hh + 0.3, -3.3), Vector3(x, hh + 0.3, 3.3), Vector3(x, hh + 3.4, 0), hues[0], Vector3(signf(x), 0, 0))
				g.box(Vector3(2.2, hh + 3.0, 1.2), Vector3(0.9, 2.8, 0.9), Color("a8584a"))
			else:
				g.box(Vector3(0, hh + 0.8, 0), Vector3(7.7, 1.0, 6.7), hues[2])
				g.box(Vector3(0, hh + 0.95, 0), Vector3(7.0, 1.0, 6.0), roof)
				g.box(Vector3(-1.8, hh + 2.0, 1), Vector3(1.8, 1.8, 1.8), Color("b8b0a8"))
			for side in 4:
				var b := Basis(Vector3.UP, side * PI / 2)
				var off := 3.27 if side % 2 == 0 else 3.77
				for i in 3:
					for j in int(hh / 2.8):
						var lit := r.randf() < 0.4
						var p := b * Vector3((i - 1) * 2.1, 1.8 + j * 2.8, off)
						g.box(p, Vector3(1.1, 1.5, 0.08), Geo.glow(win, 0.75) if lit else Color("4a6888"), b)
						g.box(p - Vector3(0, 0.85, 0), Vector3(1.4, 0.16, 0.3), Color("f4ead4"), b)
		"watertower":
			for k in 4:
				var a := PI / 4 + k * PI / 2
				g.tube(Vector3(cos(a) * 2.2, -1, sin(a) * 2.2), Vector3(cos(a) * 1.5, 13, sin(a) * 1.5), 0.16, 0.14, Color("5a4a48"), 5, false)
			for y in [4.0, 8.5]:
				g.box(Vector3(0, y, 0), Vector3(3.4, 0.14, 3.4), Color("6a5850"))
			g.tube(Vector3(0, 13, 0), Vector3(0, 18, 0), 2.5, 2.3, Color("a8683c"), 14)
			for y in [13.6, 15.4, 17.2]:
				g.tube(Vector3(0, y, 0), Vector3(0, y + 0.2, 0), 2.56, 2.5, Color("4a3a38"), 14, false)
			g.tube(Vector3(0, 18, 0), Vector3(0, 20.4, 0), 2.8, 0.1, Color("7a5a50"), 14)
		"jungle":
			var h := 13.0 + v * 9.0
			g.tube(Vector3(0, -1, 0), Vector3(0.6, h, 0.2), 0.85, 0.4, Color("6a4a30"), 7, false)
			for k in 7:
				var a := k * 2.4
				var rr := 2.3 if k > 0 else 0.0
				var gc := Color("2c8a44").lerp(Color("8ad04a"), r.randf())
				g.ball(Vector3(cos(a) * rr + 0.6, h + r.randf_range(-0.8, 1.6), sin(a) * rr), Vector3(2.6, 1.7, 2.6) * r.randf_range(0.8, 1.15), gc.lightened(0.15), 8, 5, 0.18, k + v * 7, gc.darkened(0.45))
			for k in 4:
				var a := k * 1.6 + 0.4
				g.tube(Vector3(cos(a) * 2.4, h - 0.6, sin(a) * 2.4), Vector3(cos(a) * 2.5, h - 5.0 - k, sin(a) * 2.5), 0.05, 0.03, Color("4a7a34"), 4, false)
		"palm":
			var prev := Vector3(0, -1, 0)
			for k in 6:
				var f := (k + 1) / 6.0
				var nx := Vector3(1.6 * f * f, 8.0 * f, 0)
				g.tube(prev, nx, 0.36 - 0.03 * k, 0.31 - 0.03 * k, Color("a8784a").darkened(0.12 * (k % 2)), 7, false)
				prev = nx
			for k in 9:
				var a := TAU * k / 9.0
				var d := Vector3(cos(a), 0, sin(a))
				var sidev := Vector3(-sin(a), 0, cos(a)) * 0.42
				var p1 := prev + d * 1.7 + Vector3(0, 0.55, 0)
				var p2 := prev + d * 3.3 + Vector3(0, -0.9, 0)
				var gc := Color("3f9a48").lerp(Color("8ac84a"), r.randf())
				g.quad(prev, p1 - sidev, p2, p1 + sidev, gc, Vector3.UP)
			for k in 4:
				g.ball(prev + Vector3(cos(k * 1.6), -0.7, sin(k * 1.6)) * 0.4, Vector3.ONE * 0.26, Color("7a4a28"), 6, 4)
		"ruin":
			tex = "moss"
			t.tile = 4.0
			for k in 3:
				t.box(Vector3(0, 1.2 + k * 2.4, 0), Vector3(11 - k * 3.0, 2.6, 11 - k * 3.0), W)
			t.box(Vector3(0, 9.4, 0), Vector3(3.4, 3.0, 3.4), W)
			g.box(Vector3(0, 9.0, 1.72), Vector3(1.2, 2.0, 0.1), Color("1c2a24"))
			g.box(Vector3(0, 3.6, 4.7), Vector3(2.4, 7.4, 2.2), Color("8a9a80"), Basis(Vector3.RIGHT, -0.75))
		"mesa":
			tex = "canyon"
			t.tile = 9.0
			var hh := 30.0 + v * 22.0
			var prev := 9.5
			for k in 5:
				var nr: float = prev * [0.86, 0.94, 0.90, 0.97, 0.93][k]
				t.tube(Vector3(0, -3 + (hh + 3) * k / 5.0, 0), Vector3(0, -3 + (hh + 3) * (k + 1) / 5.0, 0), prev, nr, W, 9, true, false)
				prev = nr * [0.94, 0.86, 0.97, 0.9, 1.0][k]
			g.ball(Vector3(2, hh, 1), Vector3(1.3, 0.8, 1.3), Color("8a9a40"), 7, 4, 0.2, 3)
			g.ball(Vector3(-2.4, hh, -1), Vector3(1.0, 0.7, 1.0), Color("9aa848"), 7, 4, 0.2, 5)
		"arch":
			tex = "canyon"
			t.tile = 8.0
			for k in 12:
				var a0 := PI * k / 12.0
				var a1 := PI * (k + 1) / 12.0
				t.tube(Vector3(cos(a0) * 11, sin(a0) * 19 - 1, 0), Vector3(cos(a1) * 11, sin(a1) * 19 - 1, 0), 3.4 - 1.5 * sin(a0), 3.4 - 1.5 * sin(a1), W, 8, false, false)
		"cactus":
			var gc := Color("4a9a50")
			g.tube(Vector3(0, -0.5, 0), Vector3(0, 4.6, 0), 0.5, 0.46, gc, 9, false, true, gc.lightened(0.15))
			g.ball(Vector3(0, 4.6, 0), Vector3(0.46, 0.5, 0.46), gc.lightened(0.18), 9, 5)
			for s in [[1.0, 1.7, 3.6], [-1.0, 2.5, 4.2]]:
				g.tube(Vector3(0, s[1], 0), Vector3(s[0] * 1.35, s[1] + 0.2, 0), 0.3, 0.3, gc, 8, false)
				g.ball(Vector3(s[0] * 1.35, s[1] + 0.2, 0), Vector3.ONE * 0.31, gc, 8, 5)
				g.tube(Vector3(s[0] * 1.35, s[1] + 0.2, 0), Vector3(s[0] * 1.35, s[2], 0), 0.3, 0.28, gc, 8, false)
				g.ball(Vector3(s[0] * 1.35, s[2], 0), Vector3.ONE * 0.29, gc.lightened(0.15), 8, 5)
			g.ball(Vector3(0, 5.1, 0), Vector3(0.25, 0.16, 0.25), Color("ff6a9a"), 6, 4)
		"chimney":
			tex = "town"
			t.tile = 3.4
			t.tube(Vector3(0, -1, 0), Vector3(0, 34, 0), 2.6, 1.6, W, 14, false)
			g.tube(Vector3(0, 33, 0), Vector3(0, 35, 0), 2.0, 2.1, Color("6a3a2c"), 14)
			for y in [10.0, 21.0]:
				g.tube(Vector3(0, y, 0), Vector3(0, y + 0.7, 0), 2.6 - y * 0.029 + 0.15, 2.6 - y * 0.029 + 0.12, Color("c89a50"), 14, false)
			for k in 6:
				var gr := 0.72 + 0.04 * k
				g.ball(Vector3(1.2 * k + 0.4, 36.5 + k * 2.0, 0.5 * k), Vector3(1.6 + k * 0.6, 1.3 + k * 0.4, 1.5 + k * 0.55), Color(gr, gr * 0.96, gr * 0.9), 8, 5, 0.12, k)
		"bigear":
			var gc := Color("c8903c")
			g.tube(Vector3(0, -1, 0), Vector3(0, 13, 0), 0.9, 0.7, Color("6a4a30"), 8, false)
			g.tube(Vector3(0, 14, -0.6), Vector3(0, 14, 0.6), 5.6, 5.6, gc, 28)
			for k in 18:
				var a := TAU * k / 18.0
				g.box(Vector3(cos(a) * 6.0, 14 + sin(a) * 6.0, 0), Vector3(1.4, 1.1, 1.1), gc.darkened(0.12), Basis(Vector3.BACK, a))
			g.tube(Vector3(0, 14, -0.75), Vector3(0, 14, 0.75), 4.2, 4.2, gc.darkened(0.45), 24)
			for k in 6:
				g.box(Vector3(0, 14, 0), Vector3(8.6, 0.9, 1.7), gc.lightened(0.1), Basis(Vector3.BACK, k * PI / 6.0))
			g.tube(Vector3(0, 14, -1.1), Vector3(0, 14, 1.1), 1.3, 1.3, gc.lightened(0.3), 14)
		"skyscraper":
			tex = "glass"
			t.tile = 9.0
			var h := 46.0 + v * 26.0
			t.box(Vector3(0, h / 2 - 1, 0), Vector3(9, h + 2, 9), [W, Color("c8a8ff")][v])
			t.box(Vector3(0, h + 5, 0), Vector3(6, 12, 6), [W, Color("c8a8ff")][v])
			var nc: Color = [Color("ff4ad0"), Color("4af0ff")][v]
			for s in 4:
				var a := PI / 4 + s * PI / 2
				g.box(Vector3(cos(a) * 6.36, h / 2, sin(a) * 6.36), Vector3(0.24, h, 0.24), Geo.glow(nc, 0.9))
			g.box(Vector3(0, h, 0), Vector3(9.4, 0.4, 9.4), Geo.glow(nc, 0.8))
			g.tube(Vector3(0, h + 11, 0), Vector3(0, h + 22, 0), 0.3, 0.05, Color("8a90b0"), 5)
			g.ball(Vector3(0, h + 22, 0), Vector3.ONE * 0.45, Geo.glow(Color("ff3a4a"), 1.0), 6, 4)
		"column":
			tex = "marble" if place.wall == "marble" else "plank"
			t.tile = 4.0
			var h := 120.0
			t.tube(Vector3(0, -8, 0), Vector3(0, h, 0), 1.5, 1.4, W if place.wall == "marble" else Color("a87a58"), 14, false)
			for y in [0.6, 30.0, 60.0, 90.0]:
				g.tube(Vector3(0, y, 0), Vector3(0, y + 0.9, 0), 1.9, 1.9, Color("e0a840"), 14)
		"bookcase":
			tex = "books"
			t.tile = 5.0
			t.box(Vector3(0, 26, 0), Vector3(9, 54, 2.4), W)
			for x in [-4.7, 4.7]:
				g.box(Vector3(x, 26, 0), Vector3(0.6, 55, 2.9), Color("6a3c20"))
			g.box(Vector3(0, 53.6, 0), Vector3(10.6, 1.2, 3.4), Color("8a5630"))
		"chandelier":
			g.tube(Vector3(0, 0, 0), Vector3(0, 60, 0), 0.05, 0.05, Color("d8a840"), 4, false)
			for rr in [2.4, 1.4]:
				g.ring(Vector3(0, 0.0 if rr > 2 else 1.4, 0), Vector3.UP, rr, 0.09, Color("e8b84a"), 18, 5)
				for k in 8 if rr > 2 else 5:
					var a: float = TAU * k / (8.0 if rr > 2 else 5.0)
					var p := Vector3(cos(a) * rr, 0.05 if rr > 2 else 1.45, sin(a) * rr)
					g.tube(p, p + Vector3(0, 0.6, 0), 0.09, 0.08, Color("fff8e8"), 6)
					g.ball(p + Vector3(0, 0.85, 0), Vector3(0.13, 0.26, 0.13), Geo.glow(Color("ffd070"), 1.0), 6, 4)
			for k in 4:
				var a := k * PI / 2
				g.tube(Vector3(cos(a) * 2.4, 0, sin(a) * 2.4), Vector3(0, 3.2, 0), 0.04, 0.04, Color("e8b84a"), 4, false)
		"biglolly":
			var lc: Color = [Color("ff5a9a"), Color("5ac8ff")][v]
			var h := 17.0 + v * 9.0
			g.tube(Vector3(0, -1, 0), Vector3(0, h, 0), 0.5, 0.5, Color("fffaf4"), 8, false)
			g.tube(Vector3(0, h + 3.6, -0.7), Vector3(0, h + 3.6, 0.7), 4.6, 4.6, lc, 28)
			for s in [-1.0, 1.0]:
				for k in 34:
					var a := k * 0.5
					var b := (k + 1) * 0.5
					g.tube(Vector3(cos(a) * k * 0.128, h + 3.6 + sin(a) * k * 0.128, s * 0.72), Vector3(cos(b) * (k + 1) * 0.128, h + 3.6 + sin(b) * (k + 1) * 0.128, s * 0.72), 0.3, 0.3, Color.WHITE, 4, false)
			for s in [-1.0, 1.0]:
				g.ball(Vector3(s * 1.3, h - 1.6, 0), Vector3(1.3, 0.8, 0.5), Color("ffd84a"), 8, 5)
		"bigcane":
			for k in 22:
				var p := []
				for q in [k, k + 1]:
					var f: float = q / 22.0
					if f < 0.62:
						p.append(Vector3(0, -1 + f * 24.0, 0))
					else:
						var a := (f - 0.62) / 0.38 * PI * 1.05
						p.append(Vector3(2.4 - cos(a) * 2.4, 13.9 + sin(a) * 2.4, 0))
				g.tube(p[0], p[1], 0.75, 0.75, Color("f03a50") if k % 2 == 0 else Color.WHITE, 9)
		"cupcake":
			g.tube(Vector3(0, -1, 0), Vector3(0, 4.2, 0), 2.6, 3.7, Color("e8a860"), 16, false)
			for k in 16:
				var a := TAU * k / 16.0
				g.tube(Vector3(cos(a) * 2.6, -1, sin(a) * 2.6), Vector3(cos(a) * 3.72, 4.2, sin(a) * 3.72), 0.16, 0.2, Color("c87838"), 4, false)
			for k in 4:
				g.ball(Vector3(0, 4.6 + k * 1.5, 0), Vector3(4.3 - k * 1.05, 1.3, 4.3 - k * 1.05), Color("ffb8dc").lightened(0.1 * k), 14, 6)
			g.ball(Vector3(0, 10.2, 0), Vector3.ONE * 0.95, Color("e8203c"), 10, 7)
			for k in 26:
				var a := k * 2.4
				var kk := k % 3
				g.box(Vector3(cos(a) * (3.6 - kk * 1.0), 5.6 + kk * 1.5, sin(a) * (3.6 - kk * 1.0)), Vector3(0.5, 0.16, 0.16), [Color("ffd23d"), Color("5ad8ff"), Color("7ae05a"), Color("b06aff")][k % 4], Basis(Vector3.UP, a * 1.7))
		"pyramid":
			tex = "temple"
			t.tile = 9.0
			var n := 11
			for k in n:
				var w := 36.0 * (1.0 - k / float(n))
				t.box(Vector3(0, -1.0 + k * 2.3 + 1.15, 0), Vector3(w, 2.3, w), W)
			g.tube(Vector3(0, 24.2, 0), Vector3(0, 27.5, 0), 2.4, 0.0, Color("ffd048"), 4, true, false)
		"obelisk":
			tex = "temple"
			t.tile = 5.0
			t.box(Vector3(0, 0.4, 0), Vector3(4, 2.4, 4), W)
			t.tube(Vector3(0, 1.5, 0), Vector3(0, 19, 0), 1.6, 1.1, W, 4, false, false)
			g.tube(Vector3(0, 19, 0), Vector3(0, 21.4, 0), 1.15, 0.0, Color("ffd048"), 4, true, false)
		"sailboat":
			g.ball(Vector3(0, 0.4, 0), Vector3(3.6, 1.3, 1.3), Color("a8442c"), 10, 5)
			g.box(Vector3(0, 1.0, 0), Vector3(6.0, 0.3, 2.0), Color("e8c890"))
			g.tube(Vector3(0.2, 1, 0), Vector3(0.2, 9.5, 0), 0.12, 0.08, Color("7a5230"), 5)
			g.tri(Vector3(0.4, 1.9, 0), Vector3(3.4, 2.1, 0.5), Vector3(0.4, 9.2, 0), Color("fffaf0"), Vector3.BACK)
			g.tri(Vector3(0.0, 1.9, 0), Vector3(-3.0, 1.9, 0.4), Vector3(0.0, 8.4, 0), Color("ffe0d0"), Vector3.BACK)
		"planet":
			var pc: Color = [Color("e88a5a"), Color("5a9ae0")][v]
			for k in 7:
				pass
			g.ball(Vector3.ZERO, Vector3.ONE * 15, pc, 28, 18, 0.0, 1, pc.darkened(0.55))
			for k in 6:   # bands
				var y := -10.0 + k * 4.0
				var rr := sqrt(maxf(0.0, 225.0 - y * y)) + 0.12
				g.tube(Vector3(0, y, 0), Vector3(0, y + 1.3, 0), rr, sqrt(maxf(0.0, 225.0 - (y + 1.3) * (y + 1.3))) + 0.12, pc.lightened(0.12 + 0.12 * (k % 2)), 28, false)
			if v == 0:
				g.xf = Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), 0.42), Vector3.ZERO)
				for k in 5:
					g.ring(Vector3.ZERO, Vector3.UP, 20.0 + k * 1.7, 0.75, Color("f8d8a8").darkened(0.12 * (k % 2)), 40, 4)
				g.xf = Transform3D.IDENTITY
		"asteroid":
			g.ball(Vector3.ZERO, Vector3(1.7, 1.3, 1.5), Color("8a86a0"), 9, 6, 0.28, 3 + v * 5, Color("4a4668"))
			for k in 4:
				var d := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized()
				g.ball(d * 1.25, Vector3.ONE * r.randf_range(0.25, 0.45), Color("5a5674"), 6, 4)
		"satellite":
			g.box(Vector3.ZERO, Vector3(1.5, 1.8, 1.5), Color("e8c050"))
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 1.2, 0, 0), Vector3(1.0, 0.12, 0.12), Color("a8b0c0"))
				for k in 3:
					g.box(Vector3(s * (2.7 + k * 1.75), 0, 0), Vector3(1.6, 0.08, 2.0), Color("2a50d0").lightened(0.1 * (k % 2)), Basis(Vector3.RIGHT, 0.5))
			g.tube(Vector3(0, -0.9, 0), Vector3(0, -1.9, 0), 0.12, 0.9, Color("f0f4ff"), 12)
			g.ball(Vector3(0, 1.1, 0), Vector3.ONE * 0.2, Geo.glow(Color("ff4040"), 1.0), 6, 4)
		"gianttree":
			tex = "bark"
			t.tile = 6.0
			var h := 74.0
			t.tube(Vector3(0, -2, 0), Vector3(0, 8, 0), 6.2, 3.6, W, 12, false)
			t.tube(Vector3(0, 8, 0), Vector3(0, h, 0), 3.6, 2.2, W, 12, false)
			for k in 9:
				var a := k * 2.4
				var y := 20.0 + k * 6.6
				var d := Vector3(cos(a), 0.32, sin(a))
				t.tube(Vector3(0, y, 0), Vector3(0, y, 0) + d * 8.5, 0.9, 0.4, W, 6, false)
				for q in 3:
					var gc := Color("3f9a44").lerp(Color("b0d850"), r.randf())
					g.ball(Vector3(0, y + 1.4, 0) + d * (7.0 + q * 1.8) + Vector3(r.randf_range(-2, 2), r.randf_range(0, 1.8), r.randf_range(-2, 2)), Vector3(3.9, 2.3, 3.9) * r.randf_range(0.8, 1.15), gc.lightened(0.12), 8, 5, 0.18, k * 3 + q, gc.darkened(0.45))
			for k in 8:
				var a := k * 0.79
				var gc := Color("4aa448").lerp(Color("c0e058"), r.randf())
				g.ball(Vector3(cos(a) * 6.5, h + r.randf_range(-1, 3), sin(a) * 6.5), Vector3(6.2, 4.0, 6.2), gc.lightened(0.12), 9, 5, 0.18, k + 40, gc.darkened(0.45))
		"bigshroom":
			g.tube(Vector3(0, -1, 0), Vector3(0.4, 6, 0), 0.9, 0.7, Color("fff0d8"), 10, false)
			g.ball(Vector3(0.4, 6, 0), Vector3(3.4, 2.3, 3.4), Color("e84a3c"), 16, 8, 0.0, 1, Color("ffd8b8"))
			for k in 9:
				var a := k * 2.4
				var e := 0.45 + 0.35 * (k % 3) / 2.0
				g.ball(Vector3(0.4 + cos(a) * cos(e) * 3.3, 6 + sin(e) * 2.25, sin(a) * cos(e) * 3.3), Vector3(0.5, 0.3, 0.5), Color("fff8ea"), 7, 4)
		"crane":
			var yc := Color("f0b028")
			var h := 46.0
			var post := func(a: Vector3, b: Vector3, steps: int, w: float) -> void:
				var up := (b - a) / steps
				var s1 := up.normalized().cross(Vector3.BACK if absf(up.normalized().z) < 0.9 else Vector3.RIGHT).normalized() * w
				var s2 := up.normalized().cross(s1).normalized() * w
				for c in [s1 + s2, s1 - s2, -s1 - s2, -s1 + s2]:
					g.tube(a + c, b + c, 0.14, 0.14, yc, 4, false)
				for k in steps:
					var p: Vector3 = a + up * k
					g.tube(p + s1 + s2, p + up + s1 - s2, 0.08, 0.08, yc.darkened(0.15), 3, false)
					g.tube(p - s1 - s2, p + up - s1 + s2, 0.08, 0.08, yc.darkened(0.15), 3, false)
					g.tube(p + s1 - s2, p + up - s1 - s2, 0.08, 0.08, yc.darkened(0.15), 3, false)
					g.tube(p - s1 + s2, p + up + s1 + s2, 0.08, 0.08, yc.darkened(0.15), 3, false)
			post.call(Vector3(0, -1, 0), Vector3(0, h, 0), 16, 0.8)
			post.call(Vector3(-9, h + 1, 0), Vector3(25, h + 1, 0), 14, 0.6)
			g.box(Vector3(1.6, h - 0.6, 1.4), Vector3(2.0, 2.4, 1.8), Color("e8f0f4"))
			g.box(Vector3(-8, h - 0.6, 0), Vector3(3, 2.6, 2.2), Color("8a8a90"))
			g.tube(Vector3(0, h + 1, 0), Vector3(0, h + 7, 0), 0.5, 0.15, yc, 4)
			for x in [-8.0, 20.0]:
				g.tube(Vector3(0, h + 7, 0), Vector3(x, h + 1.5, 0), 0.06, 0.06, Color("4a4a50"), 3, false)
			g.tube(Vector3(17, h, 0), Vector3(17, h - 17, 0), 0.05, 0.05, Color("3a3a40"), 3, false)
			g.box(Vector3(17, h - 18, 0), Vector3(5, 0.8, 0.8), Color("d8603a"))
		"frame":
			for x in 4:
				for z in 3:
					g.box(Vector3(x * 4.0 - 6, 15, z * 4.0 - 4), Vector3(0.5, 32, 0.5), Color("b8604a"))
			for y in 8:
				g.box(Vector3(0, y * 4.2, 0), Vector3(13, 0.45, 9), Color("c8c0b4"))
			for k in 6:
				g.box(Vector3(-6 + k * 2.4, 31.2, 4.4), Vector3(0.1, 1.4, 0.1), Color("f0b028"))
			g.box(Vector3(0, 31.9, 4.4), Vector3(13, 0.12, 0.12), Color("f0b028"))
		"floatisle":
			tex = "rock"
			t.tile = 5.0
			t.ball(Vector3(0, -1.6, 0), Vector3(4.6, 0.9, 4.0), Color("f0d8c0"), 11, 5, 0.12, 3 + v)
			t.tube(Vector3(0, -1.7, 0), Vector3(0.6, -7.5, 0.3), 4.3, 0.3, Color("e0c8b8"), 10, false, false)
			g.ball(Vector3(0, -1.0, 0), Vector3(4.7, 0.75, 4.1), Color("8ad058"), 14, 6, 0.0, 1, Color("4a8a3a"))
			if v == 0:
				g.tube(Vector3(1, -0.4, 0), Vector3(1.2, 2.2, 0), 0.25, 0.18, Color("8a5a38"), 6, false)
				for k in 4:
					g.ball(Vector3(1.2 + cos(k * 1.6) * 0.8, 2.7 + 0.3 * (k % 2), sin(k * 1.6) * 0.8), Vector3(1.2, 0.9, 1.2), Color("ffb0c8"), 8, 5, 0.15, k, Color("c86a90"))
			else:
				for k in 5:
					var a := TAU * k / 5.0
					g.tube(Vector3(cos(a) * 1.9, -0.3, sin(a) * 1.9), Vector3(cos(a) * 1.9, 2.8, sin(a) * 1.9), 0.24, 0.2, Color("fffaf0"), 8)
				g.tube(Vector3(0, 2.8, 0), Vector3(0, 3.1, 0), 2.5, 2.5, Color("fffaf0"), 14)
				g.ball(Vector3(0, 3.1, 0), Vector3(2.1, 1.5, 2.1), Color("ffc84a"), 14, 7)
			for k in 3:
				g.tube(Vector3(cos(k * 2.1) * 3.6, -1.2, sin(k * 2.1) * 3.4), Vector3(cos(k * 2.1) * 3.7, -5.0 - k, sin(k * 2.1) * 3.5), 0.14, 0.03, Color("4a9a40"), 4, false)
	var out: Array = []
	if tex != "":
		out.append([t, Mats.surface(tex, tex_tint, {"far": true})])
	out.append([g, Mats.prop(tint, 1.5, 0.75, true)])
	return out

## Soft clouds at every height, drifting.
func _clouds(m: Dictionary, rng: RandomNumberGenerator) -> void:
	var g = Geo.new()
	for k in 7:
		var x := (k - 3) * 1.5
		var rr := 2.0 - absf(k - 3) * 0.42
		g.ball(Vector3(x, 0.25 * sin(k * 2.0), rng.randf_range(-0.8, 0.8)), Vector3(rr * 1.25, rr * 0.8, rr), Color.WHITE, 10, 6, 0.0, 1, Color(0.78, 0.8, 0.9))
	var cloud_col: Color = (m.hor as Color).lerp(Color.WHITE, 0.55 if m.moon < 0.5 else 0.1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Geo.mesh([[g, Mats.prop(cloud_col, 1.0, 1.0, true)]])
	mm.instance_count = 26
	for i in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(34.0, 78.0)
		var k := rng.randf_range(0.7, 2.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a + PI / 2).scaled(Vector3(k, k, k)), Vector3(cos(a) * d, 8.0 + (i + rng.randf()) * 5.0, sin(a) * d)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Clouds"
	stuff.add_child(mi)

func _flyers(kind: String, tint: Color, rng: RandomNumberGenerator) -> void:
	for i in 7:
		var g = Geo.new()
		match kind:
			"balloon":
				var c1: Color = [Color("ff5a5a"), Color("ffc83c"), Color("4ab8ff"), Color("8a6aff"), Color("5ad07a")][i % 5]
				for k in 12:   # striped gores
					var a0 := TAU * k / 12.0
					var a1 := TAU * (k + 1) / 12.0
					for j in 7:
						var p := func(q: int, a: float) -> Vector3:
							var th := PI * 0.86 * q / 7.0
							var rr := sin(th) * 2.4 * (1.0 if q < 5 else 0.92)
							return Vector3(cos(a) * rr, 3.0 + cos(th) * 2.7, sin(a) * rr)
						g.quad(p.call(j + 1, a0), p.call(j + 1, a1), p.call(j, a1), p.call(j, a0), c1 if k % 2 == 0 else Color("fffaf0"), Vector3(cos(a0 + 0.26), 0.8 - j * 0.28, sin(a0 + 0.26)))
				for k in 4:
					var a := PI / 4 + k * PI / 2
					g.tube(Vector3(cos(a) * 0.9, 0.7, sin(a) * 0.9), Vector3(cos(a) * 0.5, -0.9, sin(a) * 0.5), 0.02, 0.02, Color("6a4a30"), 3, false)
				g.box(Vector3(0, -1.3, 0), Vector3(1.0, 0.8, 1.0), Color("b07a44"))
				g.box(Vector3(0, -0.92, 0), Vector3(1.15, 0.12, 1.15), Color("7a4a28"))
			"airship":
				g.ball(Vector3(0, 0, 0), Vector3(5.2, 1.9, 1.9), Color("c86a48") if i % 2 == 0 else Color("4a7a90"), 16, 9)
				for x in [-2.6, 0.0, 2.6]:
					g.ring(Vector3(x, 0, 0), Vector3.RIGHT, 1.92 * sqrt(1.0 - x * x / 27.0), 0.09, Color("ffd060"), 18, 4)
				for b in 4:
					g.quad(Vector3(-3.8, 0, 0), Vector3(-5.8, 0, 0), Vector3(-6.0, cos(b * PI / 2) * 1.7, sin(b * PI / 2) * 1.7), Vector3(-4.6, cos(b * PI / 2) * 1.5, sin(b * PI / 2) * 1.5), Color("e8c050"), Vector3(0, -sin(b * PI / 2), cos(b * PI / 2)))
				g.box(Vector3(0.3, -2.3, 0), Vector3(3.0, 0.8, 1.0), Color("8a5a34"))
				for k in 4:
					g.box(Vector3(-0.8 + k * 0.7, -2.2, 0), Vector3(0.35, 0.3, 1.04), Geo.glow(Color("ffe08a"), 0.9))
			"gull":
				var wc := Color("ffffff")
				g.ball(Vector3.ZERO, Vector3(0.55, 0.16, 0.16), wc, 8, 5)
				for s in [-1.0, 1.0]:
					g.quad(Vector3(0.2, 0.05, 0), Vector3(-0.15, 0.05, 0), Vector3(-0.1, 0.38, s * 0.7), Vector3(0.18, 0.38, s * 0.7), wc, Vector3.UP)
					g.tri(Vector3(0.18, 0.38, s * 0.7), Vector3(-0.1, 0.38, s * 0.7), Vector3(-0.25, 0.22, s * 1.5), Color("8a94a0"), Vector3.UP)
				g.tube(Vector3(0.5, 0, 0), Vector3(0.72, -0.03, 0), 0.05, 0.0, Color("ffa030"), 5)
			"rocket":
				g.tube(Vector3(-1.6, 0, 0), Vector3(1.4, 0, 0), 0.6, 0.55, Color("f0f4ff"), 12)
				g.tube(Vector3(1.4, 0, 0), Vector3(2.7, 0, 0), 0.55, 0.0, Color("ff4a4a"), 12)
				g.tube(Vector3(-1.6, 0, 0), Vector3(-3.4, 0, 0), 0.45, 0.0, Geo.glow(Color("ffa030"), 1.0), 9, false)
				g.ball(Vector3(0.6, 0.36, 0), Vector3(0.36, 0.3, 0.36), Geo.glow(Color("6af0ff"), 0.6), 8, 5)
				for b in 3:
					var a := b * TAU / 3.0
					g.quad(Vector3(-0.6, cos(a) * 0.5, sin(a) * 0.5), Vector3(-1.7, cos(a) * 0.5, sin(a) * 0.5), Vector3(-2.2, cos(a) * 1.4, sin(a) * 1.4), Vector3(-1.5, cos(a) * 1.4, sin(a) * 1.4), Color("ff4a4a"), Vector3(0, -sin(a), cos(a)))
		var mi := MeshInstance3D.new()
		mi.mesh = Geo.mesh([[g, Mats.prop(tint, 1.5, 0.6, true)]])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stuff.add_child(mi)
		flyers.append([mi, rng.randf_range(24.0, 42.0), 5.0 + i * 16.0 + rng.randf() * 6.0, rng.randf_range(0.02, 0.05) * (3.0 if kind in ["gull", "rocket"] else 1.0) * (1.0 if i % 2 == 0 else -1.0), rng.randf() * TAU, kind])

func _air(kind: String, m: Dictionary) -> void:
	air.emitting = false
	if kind == "":
		return
	var q := QuadMesh.new()
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.billboard_keep_scale = true
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	mt.albedo_texture = dot
	# amount, life, size, direction, speed, spread, gravity, colours, add
	var d: Dictionary = {
		"leaves": [34, 6.0, 0.16, Vector3(0.6, -1, 0.2), 1.3, 40.0, Vector3(0.3, -0.3, 0), [Color("8ad04a"), Color("e8d84a"), Color("4aa84a")], false],
		"snow": [110, 5.0, 0.13, Vector3(0.2, -1, 0.1), 2.2, 25.0, Vector3(0, -0.2, 0), [Color(1, 1, 1, 0.95), Color(0.9, 0.96, 1, 0.8)], false],
		"dust": [40, 7.0, 0.09, Vector3(1, 0.1, 0.4), 0.5, 80.0, Vector3.ZERO, [Color(1, 0.92, 0.7, 0.7), Color(1, 0.85, 0.6, 0.4)], false],
		"embers": [60, 4.0, 0.10, Vector3(0.2, 1, 0), 1.6, 35.0, Vector3(0, 0.6, 0), [Color(1.0, 0.7, 0.2), Color(1.0, 0.35, 0.08)], true],
		"smoke": [14, 7.0, 1.6, Vector3(0.5, 1, 0), 0.6, 30.0, Vector3.ZERO, [Color(0.95, 0.88, 0.78, 0.16), Color(0.8, 0.72, 0.62, 0.12)], false],
		"drips": [40, 2.2, 0.07, Vector3(0, -1, 0), 4.0, 2.0, Vector3(0, -6, 0), [Color(0.8, 1, 1, 0.8), Color(0.6, 0.95, 0.9, 0.7)], false],
		"rain": [150, 1.2, 0.05, Vector3(0.18, -1, 0.05), 15.0, 2.0, Vector3(0, -8, 0), [Color(0.85, 0.93, 1, 0.55), Color(0.8, 0.9, 1, 0.35)], false],
		"mist": [12, 8.0, 2.6, Vector3(1, 0.2, 0), 0.4, 60.0, Vector3.ZERO, [Color(1, 1, 1, 0.12), Color(0.9, 0.98, 1, 0.09)], false],
		"sparks": [46, 5.0, 0.09, Vector3(0, 1, 0), 0.4, 90.0, Vector3.ZERO, [Color(0.8, 0.9, 1.0), Color(1.0, 0.7, 1.0), Color(1, 0.95, 0.6)], true],
	}
	if not d.has(kind):
		return
	var a: Array = d[kind]
	q.size = Vector2.ONE * float(a[2]) if kind != "rain" else Vector2(0.025, 0.75)
	if kind == "leaves":
		q.size = Vector2(0.24, 0.13)
		mt.albedo_texture = null
	if kind == "rain":
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mt.albedo_texture = null
	if a[8]:
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = mt
	air.mesh = q
	air.amount = a[0]
	air.lifetime = a[1]
	air.preprocess = a[1]
	air.direction = a[3]
	air.initial_velocity_min = float(a[4]) * 0.7
	air.initial_velocity_max = float(a[4]) * 1.3
	air.spread = a[5]
	air.gravity = a[6]
	air.angle_min = 0.0
	air.angle_max = 360.0 if kind == "leaves" else 0.0
	air.angular_velocity_min = -160.0 if kind == "leaves" else 0.0
	air.angular_velocity_max = 160.0 if kind == "leaves" else 0.0
	air.scale_amount_min = 0.6
	air.scale_amount_max = 1.4
	air.emission_box_extents = Vector3(9, 9, 9)
	var pick := Gradient.new()
	var n: int = a[7].size()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in n:
		offs.append(float(i) / maxf(1.0, n - 1))
		cols.append(a[7][i])
	pick.offsets = offs
	pick.colors = cols
	air.color_initial_ramp = pick
	air.restart()
	air.emitting = true

## Every frame: weather stays with the player, flyers go round, clouds drift.
func follow(at: Vector3, clock: float) -> void:
	air.position = at + Vector3(0, 3.0 if air.direction.y < 0.0 else -3.0, 0)
	if stuff == null:
		return
	var cl := stuff.get_node_or_null("Clouds") as Node3D
	if cl:
		cl.rotation.y = clock * 0.004
	for f in flyers:
		var a: float = f[4] + clock * f[3]
		var n: Node3D = f[0]
		n.position = Vector3(cos(a) * f[1], f[2] + sin(clock * 0.5 + f[4]) * 0.8, sin(a) * f[1])
		n.rotation.y = -a - PI / 2.0 * signf(f[3])
		if f[5] == "gull":
			n.scale.y = 0.6 + 0.7 * absf(sin(clock * 3.0 + f[4]))
