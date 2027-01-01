extends Node3D
## Stonewater's 3D for the open world's wild side (2026-12-16; the engine half is wolf_pack_wild.gd):
## - people's places, made here from boxes and roofs (no house in the model library fits: Kenney's town pieces
##   lose their colour sheet in our recolouring, the pirate houses are wrecks) with Kenney Nature Kit props
##   (tents, campfire, log stack, crops, pumpkins, sign, stump; CC0): the farm (house, barn, silo, fields,
##   pasture fence), the woodsman's cabin, the mill with its turning wheel, the hunters' camp and fire, the
##   watchtower, the bridge; windows light up at night, chimneys smoke;
## - the people (Quaternius Ultimate Animated Character, baked by tools/wolf_pack_people.gd; hunters carry a rifle),
##   the bears and the farm's sheep, boar and chickens (made here), the farm dogs (Quaternius Husky);
## - the den's things, lying out in the world and, once carried home, laid out in the den;
## - wildlife that is only scenery (owner: "a bird flying overhead, eagles, squirrels"): eagles circling, crows and
##   songbirds that burst up, squirrels that dash up trees, butterflies, ducks on the lakes, bats at night;
## - the weather's look: cloud, fog, rain streaks, lightning.

const PEOPLE := "res://games/wolf_pack/models/people/"
const TALL := 1.8
const SKIN := [Color(0.98, 0.8, 0.64), Color(0.86, 0.64, 0.47), Color(0.66, 0.46, 0.32), Color(0.47, 0.32, 0.23)]

var world
var game
var root: Node3D
var _mats := {}
var _people: Array = []        # Node3D per wild.people
var _bears: Array = []
var _dogs: Array = []
var _things_out := {}          # den thing id -> Node3D lying out in the world
var _things_den := {}          # den thing id -> Node3D laid in the den
var _win: StandardMaterial3D
var _flame: MeshInstance3D
var _fire_light: OmniLight3D
var _beacon: Array = []         # the Far Isles' beacon: [flame, light, its place] (it burns at night once found)
var _wheels: Array = []
var _beams: Array = []         # the lighthouse's lamp (2026-12-28): [turning Node3D, the two beams' material, OmniLight3D]
# Gulls (2026-12-28, the third look pass): a loose flock wheels over the waterline nearest the wolf while it is
# down by the sea, and drifts off upward when it goes inland. [node, angle, radius m, height m, speed, own number]
var _gulls: Array = []
var _gull_c := Vector3.ZERO
var _gull_want := Vector3.ZERO
var _gull_wide := 0.0        # m: a colony's rock, which the flock flies round (0 over a beach)
var _gull_wide_want := 0.0
var _gull_show := false
var _gull_on := 0.0
var _gull_t := 0.0
var _smoke: Array = []
var _flash: MeshInstance3D
var _lamps: Array = []          # world spots with lit windows or a fire at night: moths gather there
var _amb: Array = []           # {kind, n, p (Vector3), v, t, home, state}
var _rain: CPUParticles3D
var _rain_mat: StandardMaterial3D
var _wxv := {"cl": 0.0, "dark": 0.0, "fog": 0.0}
var _t := 0.0
var _sph: SphereMesh
var _cyl: CylinderMesh
var _box: BoxMesh

func setup(w) -> void:
	world = w
	game = w.game
	_sph = SphereMesh.new()
	_sph.radial_segments = 10
	_sph.rings = 6
	_cyl = CylinderMesh.new()
	_cyl.top_radius = 0.5
	_cyl.bottom_radius = 0.5
	_cyl.height = 1.0
	_cyl.radial_segments = 8
	_box = BoxMesh.new()

func on() -> bool:
	return game != null and game.engine != null and game.engine.wild != null

# ---------- small helpers ----------

func mat(hex: String, glow: float = 0.0) -> StandardMaterial3D:
	var key := hex + ":" + str(glow)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 0.9
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = Color(hex)
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]

func piece(parent: Node3D, mesh: Mesh, at: Vector3, sc: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation = rot
	mi.scale = sc
	mi.material_override = m
	parent.add_child(mi)
	return mi

func _roof(parent: Node3D, w: float, d: float, h: float, at: Vector3, m: Material) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(w, h, d)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = at + Vector3(0, h / 2.0, 0)
	mi.material_override = m
	parent.add_child(mi)

## A node standing on the ground at world point p, turned yaw.
## A round bar from a to b (a rib, a rail): the unit cylinder turned and stretched between the two points.
func _bar(parent: Node3D, a: Vector3, b: Vector3, thick: float, m: Material) -> MeshInstance3D:
	var mi := piece(parent, _cyl, (a + b) * 0.5, Vector3.ONE, m)
	var d := b - a
	mi.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(thick, d.length(), thick))
	return mi

func _site(p: Vector2, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = world.to3(p, -0.1)
	n.rotation.y = yaw
	root.add_child(n)
	return n

func _house(parent: Node3D, at: Vector3, w: float, d: float, h: float, wall: String, roof: String, windows: int) -> void:
	piece(parent, _box, at + Vector3(0, h / 2.0, 0), Vector3(w, h, d), mat(wall))
	_roof(parent, w + 0.8, d + 0.6, h * 0.55, at + Vector3(0, h, 0), mat(roof))
	piece(parent, _box, at + Vector3(0, h * 0.32, d / 2.0 + 0.02), Vector3(1.1, h * 0.62, 0.08), mat("4a3424"))
	for i in windows:
		var x: float = -w / 2.0 + w * (float(i) + 0.5) / float(windows)
		if absf(x) < 1.0:
			continue
		piece(parent, _box, at + Vector3(x, h * 0.58, d / 2.0 + 0.03), Vector3(0.9, 0.8, 0.06), _win)
		piece(parent, _box, at + Vector3(x, h * 0.58, -d / 2.0 - 0.03), Vector3(0.9, 0.8, 0.06), _win)

func _chimney_smoke(at: Vector3) -> void:
	var cp := CPUParticles3D.new()
	cp.amount = 14
	cp.lifetime = 5.0
	cp.direction = Vector3(0.2, 1, 0)
	cp.spread = 10.0
	cp.initial_velocity_min = 0.8
	cp.initial_velocity_max = 1.3
	cp.gravity = Vector3(0.25, 0.15, 0)
	cp.scale_amount_min = 0.8
	cp.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.2))
	cp.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	cp.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_texture = world.air.soft_texture()
	sm.albedo_color = Color(0.85, 0.85, 0.85, 0.35)
	sm.vertex_color_use_as_albedo = true
	cp.material_override = sm
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.7))
	g.set_color(1, Color(1, 1, 1, 0.0))
	cp.color_ramp = g
	cp.position = at
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cp)
	_smoke.append(cp)

func _fence(a: Vector2, b: Vector2) -> void:
	var n: int = maxi(1, int(a.distance_to(b) * world.S / 3.0))
	var post := mat("6b5038")
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		piece(root, _cyl, world.to3(p, 0.55), Vector3(0.14, 1.2, 0.14), post).visibility_range_end = 130.0   # 2026-12-22: fence posts and rails had no range
		if i < n:
			var q := a.lerp(b, (float(i) + 0.5) / float(n))
			var yaw := atan2((b - a).x, (b - a).y)
			for hy in [0.45, 0.95]:
				piece(root, _box, world.to3(q, hy), Vector3(0.07, 0.12, 3.05), post, Vector3(0, yaw, 0)).visibility_range_end = 130.0

# ---------- building ----------

func rebuild(t) -> void:
	for n in _people + _bears + _dogs:
		if is_instance_valid(n):
			n.queue_free()
	_people.clear()
	_bears.clear()
	_dogs.clear()
	_things_out.clear()
	_things_den.clear()
	_wheels.clear()
	_beams.clear()
	for g in _gulls:
		if is_instance_valid(g[0]):
			(g[0] as Node3D).queue_free()
	_gulls.clear()
	_gull_on = 0.0
	_gull_show = false
	_gull_t = 0.0
	if "shore_rows" in t and int(t.shore_rows) > 0:
		# for i in 7:
		for i in (11 if ("far_rows" in t and int(t.far_rows) > 0) else 7):   # 2026-12-29: a bigger flock for the colonies
			var gn: Node3D = _bird("dfe3e8", "f8f8f5", 1.15)   # ("aab2be" read as crows against the sky)
			gn.visible = false
			_gulls.append([gn, float(i) * 0.9, 7.0 + 2.6 * float(i), 8.0 + fmod(float(i) * 3.7, 8.0), (0.26 + 0.03 * float(i % 3)) * (1.0 if i % 3 != 1 else -1.0), float(i)])
	_smoke.clear()
	for a in _amb:
		if is_instance_valid(a.n):
			a.n.queue_free()
	_amb.clear()
	_lamps.clear()
	_flame = null
	_fire_light = null
	_beacon = []
	if not on():
		if _rain != null:
			_rain.emitting = false
		return
	root = Node3D.new()
	world.land.add_child(root)
	_win = StandardMaterial3D.new()
	_win.albedo_color = Color("3a3a40")
	_win.emission_enabled = true
	_win.emission = Color("ffc56a")
	_win.emission_energy_multiplier = 0.0
	var e = game.engine
	var sl: Dictionary = e.mapd.get("south_land", {})
	for pl in e.places:
		var id: String = str(pl.id)
		if id.begins_with("site_"):
			await world.breath()
			_build_site(str(pl.kind), pl.p, sl)
		elif str(pl.kind) == "bear":
			_bear_den(t, pl.p)
	# Crops in the fields (Kenney Nature Kit corn and wheat), pumpkins by the house.
	var fi := 0
	for fr in sl.get("fields", []):
		var r2 := fr as Rect2
		var by := {}
		var crop: String = "crops_cornStageD" if fi == 0 else "crops_wheatStageB"
		var step: float = 150.0
		var y := r2.position.y + step * 0.5
		while y < r2.end.y:
			await world.breath()
			var x := r2.position.x + step * 0.5
			while x < r2.end.x:
				var p := Vector2(x, y)
				# world._add(by, crop, world.to3(p, -0.05), 1.7 if fi == 0 else 0.9, fposmod(x * 0.37 + y, TAU), 1.0, 1.0)
				# 2026-12-22: a field is cut into 23 m blocks, each drawn to 85 m. It was one piece drawn whole to 160 m:
				# the corn field alone is 1,271 plants, 458,000 triangles, all of them whenever any of it was in view.
				var blk := Vector2i(floori(x / 1500.0), floori(y / 1500.0))
				if not by.has(blk):
					by[blk] = {}
				world._add(by[blk], crop, world.to3(p, -0.05), 1.7 if fi == 0 else 0.9, fposmod(x * 0.37 + y, TAU), 1.0, 1.0)
				x += step
			y += step * 0.7
		# for k in by:
		#	world._multi(k, by[k], 160.0, false)
		for blk in by:
			await world.breath()
			for k in by[blk]:
				world._multi(k, by[blk][k], 85.0, false)
		fi += 1
	# The den's things.
	for th in e.wild.things:
		await world.breath()
		var out := _thing_model(str(th.id))
		out.position = world.to3(th.p, 0.02)
		root.add_child(out)
		var glow := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.6
		cm.height = 4.0
		cm.radial_segments = 10
		cm.cap_top = false
		cm.cap_bottom = false
		glow.mesh = cm
		glow.position = Vector3(0, 2.0, 0)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.albedo_color = Color(1.0, 0.85, 0.55, 0.16)
		glow.material_override = gm
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(glow)
		_things_out[str(th.id)] = out
		var home := _thing_model(str(th.id))
		var a: float = float(e.wild.things.find(th)) / 8.0 * TAU + 0.3
		# home.position = world.to3((e.den as Vector2) + Vector2.from_angle(a) * 120.0, 0.02)
		# 2026-12-28: twelve things now. The first eight keep their ring; the shore's four lie between them, further out.
		var ti: int = e.wild.things.find(th)
		var tr: float = 120.0
		if ti >= 8:
			a = (float(ti - 8) + 0.5) / 4.0 * TAU + 0.3
			tr = 160.0
		if ti >= 12:   # 2026-12-29: sixteen. The Far Isles' four make a third ring.
			a = float(ti - 12) / 4.0 * TAU + 0.3 + TAU / 16.0
			tr = 205.0
		home.position = world.to3((e.den as Vector2) + Vector2.from_angle(a) * tr, 0.02)
		home.rotation.y = a
		home.scale = Vector3.ONE * 1.3
		root.add_child(home)
		_things_den[str(th.id)] = home
	for pp in e.wild.people:
		await world.breath()
		_people.append(_person(pp))
	for b in e.wild.bears:
		await world.breath()
		_bears.append(make(str(b.kind)))
	for dg in e.wild.dogs:
		await world.breath()
		var hn: Node3D = world._beast("Husky", 1.25)
		_dogs.append(hn)
	await world.breath()
	_flash = piece(root, _sph, Vector3.ZERO, Vector3.ONE * 0.5, mat("ffd27a", 6.0))
	_flash.visible = false
	_spawn_ambient()
	_make_rain()
	sync(0.0)

func _build_site(kind: String, p: Vector2, sl: Dictionary) -> void:
	if kind in ["farm", "cabin", "mill", "camp", "hut", "lighthouse"]:
		_lamps.append(p)
	match kind:
		# 2026-12-29, the Far Isles: the beacon on Stormwatch's hill, the hermit's roofless chapel, the great whale.
		"beacon":
			var bc := _site(p, 0.3)
			var st := mat("8a8478")
			var st2 := mat("6f6a60")
			# A round tower of dry stone, broken off at the top, wider at the foot.
			for k in 3:
				var cm0 := CylinderMesh.new()
				cm0.bottom_radius = 2.5 - 0.22 * float(k)
				cm0.top_radius = 2.5 - 0.22 * float(k + 1)
				cm0.height = 1.7
				cm0.radial_segments = 12
				piece(bc, cm0, Vector3(0, 0.85 + 1.7 * float(k), 0), Vector3.ONE, st if k != 1 else st2)
			for k in 7:   # what is left of the rim
				var a0: float = float(k) / 12.0 * TAU + 0.4
				piece(bc, _box, Vector3(cos(a0) * 1.6, 5.3 + 0.2 * sin(float(k) * 1.9), sin(a0) * 1.6), Vector3(0.8, 0.5 + 0.35 * absf(sin(float(k) * 2.3)), 0.55), st2, Vector3(0, -a0, 0))
			piece(bc, _box, Vector3(0, 1.0, 2.36), Vector3(1.0, 2.0, 0.3), mat("2a2622"))   # the doorway
			for k in 9:   # stone steps winding up the outside
				var a2: float = 0.9 + float(k) * 0.36
				piece(bc, _box, Vector3(cos(a2) * 2.8, 0.3 + 0.52 * float(k), sin(a2) * 2.8), Vector3(1.0, 0.24, 0.75), st2, Vector3(0, -a2, 0))
			# The fire basket on its iron post.
			var iron := mat("2e2c2c")
			piece(bc, _cyl, Vector3(0, 6.0, 0), Vector3(0.2, 2.0, 0.2), iron)
			piece(bc, _cyl, Vector3(0, 7.0, 0), Vector3(1.5, 0.1, 1.5), iron)
			for k in 8:
				var a3: float = float(k) / 8.0 * TAU
				_bar(bc, Vector3(cos(a3) * 0.7, 7.0, sin(a3) * 0.7), Vector3(cos(a3) * 0.9, 7.9, sin(a3) * 0.9), 0.07, iron)
			piece(bc, _cyl, Vector3(0, 7.9, 0), Vector3(1.85, 0.07, 1.85), iron)
			for k in 3:
				piece(bc, _cyl, Vector3(0, 7.25, 0), Vector3(0.22, 1.2, 0.22), mat("3a2a20"), Vector3(PI / 2.0, float(k) * 1.05, 0))
			var bfl := piece(bc, _sph, Vector3(0, 8.0, 0), Vector3(1.2, 1.9, 1.2), mat("ffa040", 5.0))
			var bli := OmniLight3D.new()
			bli.light_color = Color("ffa050")
			bli.omni_range = 16.0
			bli.position = Vector3(0, 8.4, 0)
			bc.add_child(bli)
			var bpl: Dictionary = {}
			for pl0 in game.engine.places:
				if str(pl0.id) == "site_beacon":
					bpl = pl0
			_beacon = [bfl, bli, bpl]
			bfl.visible = false
			bli.visible = false
			world._prop("Rock_Moss_3", p + Vector2(380, 260), 1.2, 0.7)
			world._prop("WoodLog", p + Vector2(-330, 180), 0.5, 1.6)
		"hermitage":
			var hm := _site(p, 0.9)
			var hs := mat("8f897c")
			var hs2 := mat("77726a")
			# The chapel: thick walls, no roof, both gables still standing; a door in one, a window slit in the other.
			for sx in [-1.0, 1.0]:
				piece(hm, _box, Vector3(sx * 2.2, 1.2, 0), Vector3(0.7, 2.4, 6.4), hs)
				piece(hm, _box, Vector3(sx * 2.2, 2.55, -0.6 * sx), Vector3(0.7, 0.35, 3.2), hs2)   # a course or two left on top
			for sz in [-1.0, 1.0]:
				for sx in [-1.0, 1.0]:
					piece(hm, _box, Vector3(sx * 1.45, 1.2, sz * 3.2), Vector3(1.6, 2.4, 0.7), hs2)
				piece(hm, _box, Vector3(0, 2.75, sz * 3.2), Vector3(4.5, 0.7, 0.7), hs)
				piece(hm, _box, Vector3(0, 3.45, sz * 3.2), Vector3(3.1, 0.7, 0.7), hs2)
				piece(hm, _box, Vector3(0, 4.1, sz * 3.2), Vector3(1.7, 0.6, 0.7), hs)
			piece(hm, _box, Vector3(0, 0.75, -3.2), Vector3(1.3, 1.5, 0.7), hs)
			piece(hm, _box, Vector3(0, 4.95, -3.2), Vector3(0.2, 1.1, 0.2), hs2)   # the cross on the east gable
			piece(hm, _box, Vector3(0, 5.15, -3.2), Vector3(0.75, 0.2, 0.2), hs2)
			piece(hm, _box, Vector3(0, 0.5, -2.3), Vector3(1.6, 1.0, 0.9), hs2)    # the altar stone
			# His cell: a beehive of flat stones, a low door.
			for k in 5:
				var cm1 := CylinderMesh.new()
				cm1.bottom_radius = 1.7 - 0.3 * float(k)
				cm1.top_radius = 1.7 - 0.3 * float(k + 1) + 0.05
				cm1.height = 0.55
				cm1.radial_segments = 10
				piece(hm, cm1, Vector3(5.6, 0.27 + 0.55 * float(k), 1.4), Vector3.ONE, hs if k % 2 == 0 else hs2)
			piece(hm, _box, Vector3(5.6, 0.45, 3.0), Vector3(0.7, 0.9, 0.3), mat("2a2622"))
			# A standing cross in the yard, and the wall of his garden.
			piece(hm, _box, Vector3(-4.8, 1.1, 2.4), Vector3(0.36, 2.2, 0.26), hs2, Vector3(0, 0, 0.05))
			piece(hm, _box, Vector3(-4.8, 1.65, 2.4), Vector3(1.15, 0.3, 0.26), hs2, Vector3(0, 0, 0.05))
			for k in 9:
				var a4: float = PI + float(k) * 0.2
				piece(hm, _box, Vector3(cos(a4) * 8.5, 0.3, sin(a4) * 8.5 + 1.0), Vector3(1.8, 0.6 + 0.2 * sin(float(k) * 2.1), 0.5), hs2, Vector3(0, -a4 + PI / 2.0, 0))
			world._prop("Rock_Moss_3", p + Vector2(-420, -330), 1.1, 0.4)
		"whale":
			var wh := _site(p, 0.5)
			var bn := mat("e6dfcc")
			var bn2 := mat("cfc6b0")
			# The spine: high over the ribs, sinking into the sand toward the tail.
			for k in 18:
				var z0: float = 8.0 - 1.05 * float(k)
				var tall0: float = 2.4 * sin(PI * (float(k) + 2.0) / 12.0) if k <= 9 else 0.0
				var ys: float = 0.4 + tall0 if k <= 9 else maxf(0.22, 1.0 - 0.1 * float(k - 9))
				piece(wh, _sph, Vector3(0, ys, z0), Vector3(0.6, 0.55, 1.0) * (1.0 if k <= 9 else 0.9 - 0.05 * float(k - 9)), bn if k % 2 == 0 else bn2)
				if k > 9:
					continue
				# A pair of ribs: out from the spine, round, and down into the sand.
				var wd: float = 0.75 + tall0 * 0.72
				for sx in [-1.0, 1.0]:
					var p0 := Vector3(0, ys, z0)
					var p1 := Vector3(sx * wd * 0.7, ys - 0.1 * tall0, z0 - 0.1)
					var p2 := Vector3(sx * wd, ys * 0.5, z0 - 0.2)
					var p3 := Vector3(sx * wd * 0.82, -0.2, z0 - 0.25)
					_bar(wh, p0, p1, 0.2, bn)
					_bar(wh, p1, p2, 0.18, bn2)
					_bar(wh, p2, p3, 0.15, bn)
			# The skull: a great wedge, the long upper jaw and the two bows of the lower one.
			piece(wh, _sph, Vector3(0, 1.3, 9.6), Vector3(2.3, 1.6, 3.4), bn)
			_bar(wh, Vector3(0, 1.4, 10.4), Vector3(0, 0.45, 15.6), 0.75, bn2)
			for sx in [-1.0, 1.0]:
				_bar(wh, Vector3(sx * 1.25, 0.45, 9.3), Vector3(sx * 1.6, 0.3, 12.6), 0.34, bn)
				_bar(wh, Vector3(sx * 1.6, 0.3, 12.6), Vector3(sx * 0.35, 0.25, 15.8), 0.3, bn)
				piece(wh, _sph, Vector3(sx * 0.95, 1.45, 9.2), Vector3(0.5, 0.42, 0.6), mat("3a3630"))   # the eye sockets
			world._prop("WoodLog_Moss", p + Vector2(640, 280), 0.5, 0.5)
		# 2026-12-28, the Saltwind Shore: the old lighthouse on its headland, the fisher's hut, the wreck on the sand.
		"lighthouse":
			var lh := _site(p, 0.4)
			var white := mat("ece8dc")
			var red := mat("b03a2c")
			# The tower: a tapered stack, white with two red bands.
			for k in 5:
				var cm := CylinderMesh.new()
				cm.bottom_radius = 2.6 - 0.26 * float(k)
				cm.top_radius = 2.6 - 0.26 * float(k + 1)
				cm.height = 3.2
				cm.radial_segments = 14
				piece(lh, cm, Vector3(0, 1.6 + 3.2 * float(k), 0), Vector3.ONE, red if (k == 1 or k == 3) else white)
			piece(lh, _cyl, Vector3(0, 16.15, 0), Vector3(4.4, 0.3, 4.4), mat("3a3a40"))          # the gallery
			for k in 10:
				piece(lh, _cyl, Vector3(2.05, 16.8, 0).rotated(Vector3.UP, float(k) / 10.0 * TAU), Vector3(0.08, 1.0, 0.08), mat("3a3a40"))
			piece(lh, _cyl, Vector3(0, 17.3, 0), Vector3(4.25, 0.08, 4.25), mat("3a3a40"))
			piece(lh, _cyl, Vector3(0, 17.4, 0), Vector3(2.3, 2.2, 2.3), _win)                      # the lamp room
			var cap := CylinderMesh.new()
			cap.top_radius = 0.05
			cap.bottom_radius = 1.5
			cap.height = 1.5
			cap.radial_segments = 12
			piece(lh, cap, Vector3(0, 19.25, 0), Vector3.ONE, red)
			piece(lh, _box, Vector3(0, 1.1, 2.6), Vector3(1.1, 2.2, 0.2), mat("4a3424"))            # the door
			for k in 3:
				piece(lh, _box, Vector3(0, 5.0 + 4.0 * float(k), 2.25 - 0.3 * float(k)), Vector3(0.6, 0.9, 0.12), _win)
			# The keeper's cottage, long empty.
			_house(lh, Vector3(6.5, 0, -1.0), 6.0, 4.6, 2.9, "ddd6c6", "5a4a44", 2)
			piece(lh, _box, Vector3(8.6, 4.4, -1.0), Vector3(0.7, 1.8, 0.7), mat("807468"))
			# The lamp: two beams that sweep round at night.
			var turn := Node3D.new()
			turn.position = Vector3(0, 17.5, 0)
			lh.add_child(turn)
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			bm.cull_mode = BaseMaterial3D.CULL_DISABLED
			bm.albedo_color = Color(1.0, 0.93, 0.7, 0.0)
			bm.disable_fog = true
			for sgn in [-1.0, 1.0]:
				var bc := CylinderMesh.new()
				bc.top_radius = 0.35
				bc.bottom_radius = 5.5
				bc.height = 70.0
				bc.radial_segments = 12
				bc.cap_top = false
				bc.cap_bottom = false
				var bmi := piece(turn, bc, Vector3(sgn * 35.5, -1.2, 0), Vector3.ONE, bm, Vector3(0, 0, sgn * (PI / 2.0 - 0.035)))
				bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ll := OmniLight3D.new()
			ll.light_color = Color("ffe9b0")
			ll.omni_range = 26.0
			ll.light_energy = 0.0
			ll.position = Vector3(0, 17.5, 0)
			lh.add_child(ll)
			_beams.append([turn, bm, ll])
			world._prop("Rock_Moss_1", p + Vector2(-380, 260), 2.2, 0.7)
			world._prop("Rock_Moss_2", p + Vector2(330, 330), 1.8, 2.1)
		"hut":
			var hu := _site(p, -0.7)
			# On short stilts above the tide, tarred planks, a tin roof; a boat pulled up beside it, nets on a rack.
			for sx in [-1.9, 1.9]:
				for sz in [-1.5, 1.5]:
					piece(hu, _cyl, Vector3(sx, 0.4, sz), Vector3(0.28, 1.0, 0.28), mat("4a3a2c"))
			piece(hu, _box, Vector3(0, 0.95, 0.4), Vector3(5.0, 0.16, 5.0), mat("6b5a48"))
			_house(hu, Vector3(0, 1.0, 0), 4.4, 3.4, 2.3, "4f463e", "7a8088", 1)
			piece(hu, _box, Vector3(0, 0.5, 3.3), Vector3(1.2, 0.12, 1.4), mat("6b5a48"), Vector3(0.45, 0, 0))   # the step
			# The boat: a hull of three planks a side, thwarts across.
			var boat := Node3D.new()
			boat.position = Vector3(5.4, 0.35, 1.2)
			boat.rotation = Vector3(0, 0.5, 0.22)
			hu.add_child(boat)
			piece(boat, _box, Vector3(0, 0, 0), Vector3(1.1, 0.12, 4.2), mat("3f6a78"))
			for sx in [-1.0, 1.0]:
				piece(boat, _box, Vector3(sx * 0.68, 0.3, 0), Vector3(0.1, 0.62, 4.3), mat("3f6a78"), Vector3(0, 0, -sx * 0.4))
			piece(boat, _box, Vector3(0, 0.3, 2.2), Vector3(0.8, 0.6, 0.12), mat("356070"), Vector3(-0.3, 0, 0))
			piece(boat, _box, Vector3(0, 0.3, -2.15), Vector3(1.3, 0.6, 0.12), mat("356070"))
			for sz in [-0.8, 0.7]:
				piece(boat, _box, Vector3(0, 0.34, sz), Vector3(1.3, 0.07, 0.3), mat("8a7458"))
			# The drying rack.
			for sx in [-1.6, 1.6]:
				piece(hu, _cyl, Vector3(-5.0 + sx, 0.9, 1.0), Vector3(0.12, 1.9, 0.12), mat("6b5038"))
			piece(hu, _cyl, Vector3(-5.0, 1.8, 1.0), Vector3(0.1, 3.5, 0.1), mat("6b5038"), Vector3(0, 0, PI / 2.0))
			piece(hu, _box, Vector3(-5.0, 1.15, 1.0), Vector3(2.9, 1.25, 0.04), mat("3f5a4a"))
			for k in 4:
				piece(hu, _sph, Vector3(-6.1 + 0.75 * float(k), 0.5, 1.0), Vector3(0.2, 0.2, 0.2), mat("d9702a"))
			world._prop("WoodLog_Moss", p + Vector2(-240, -330), 0.45, 0.9)
		"wreck":
			var wr := _site(p, 1.1)
			var hull := Node3D.new()
			hull.position = Vector3(0, 0.5, 0)
			hull.rotation = Vector3(0.05, 0, 0.36)   # lying over on its side, half in the sand
			wr.add_child(hull)
			var oak := mat("5a4636")
			var oak2 := mat("6f5a46")
			piece(hull, _box, Vector3(0, 0, 0), Vector3(0.5, 0.5, 17.0), oak)                      # the keel
			piece(hull, _box, Vector3(0, 1.6, 8.9), Vector3(0.45, 3.6, 0.5), oak, Vector3(0.35, 0, 0))   # the stem
			piece(hull, _box, Vector3(0, 1.4, -8.6), Vector3(0.45, 3.0, 0.5), oak, Vector3(-0.2, 0, 0))  # the sternpost
			for k in 9:
				var z: float = -7.0 + 1.75 * float(k)
				var wide: float = 2.7 * sin(PI * (float(k) + 1.0) / 10.0) + 0.5
				for sx in [-1.0, 1.0]:
					# A rib in two pieces: out along the bottom, then up.
					piece(hull, _box, Vector3(sx * wide * 0.45, 0.35, z), Vector3(wide * 0.95, 0.22, 0.24), oak2, Vector3(0, 0, sx * 0.35))
					piece(hull, _box, Vector3(sx * wide * 0.95, 1.6, z), Vector3(0.22, 2.3, 0.24), oak2, Vector3(0, 0, -sx * 0.22))
			# What is left of the planking, on the side that lies in the sand.
			for k in 4:
				piece(hull, _box, Vector3(-3.0 + 0.12 * float(k), 0.75 + 0.55 * float(k), -0.4), Vector3(0.1, 0.5, 13.0 - 1.5 * float(k)), oak, Vector3(0, 0, 0.22))
			# The mast, snapped, and a rag of sail.
			piece(hull, _cyl, Vector3(0.3, 3.6, 1.0), Vector3(0.42, 7.5, 0.42), mat("7a644c"), Vector3(0.1, 0, -0.2))
			piece(hull, _cyl, Vector3(0.9, 6.2, 1.2), Vector3(0.16, 6.0, 0.16), mat("7a644c"), Vector3(0, 0, PI / 2.0 - 0.15))
			piece(hull, _box, Vector3(1.4, 4.9, 1.25), Vector3(3.6, 2.4, 0.05), mat("d8d0b8"), Vector3(0.06, 0, -0.15))
			world._prop("Rock_Moss_3", p + Vector2(520, -260), 1.4, 0.4)
			world._prop("WoodLog_Moss", p + Vector2(-600, 300), 0.5, 2.2)
		"farm":
			var n := _site(p, 0.2)
			_house(n, Vector3(0, 0, 0), 9.0, 7.0, 4.2, "e8e0cc", "8a3a2c", 4)
			piece(n, _box, Vector3(2.6, 6.2, -1.0), Vector3(0.8, 2.6, 0.8), mat("7a6a5a"))
			_chimney_smoke(n.position + Vector3(2.6, 7.8, -1.0).rotated(Vector3.UP, 0.2))
			# The barn, red with a white-framed door, and a silo.
			_house(n, Vector3(15.0, 0, 3.0), 11.0, 9.0, 6.0, "9c3424", "4a3a34", 0)
			piece(n, _box, Vector3(15.0, 2.2, 7.56), Vector3(4.2, 4.4, 0.1), mat("f0ece0"))
			piece(n, _box, Vector3(15.0, 2.2, 7.6), Vector3(3.8, 4.0, 0.1), mat("7a2a1c"))
			piece(n, _cyl, Vector3(22.5, 5.0, -2.0), Vector3(3.6, 10.0, 3.6), mat("b8b8b0"))
			piece(n, _sph, Vector3(22.5, 10.0, -2.0), Vector3(3.7, 2.4, 3.7), mat("7a8088"))
			for i in 5:
				world._prop("crop_pumpkin", p + Vector2(-300 + i * 70, 420), 0.55, i * 1.3)
			world._prop("fence_simple", p + Vector2(-500, 200), 1.0, 0.0)
		"cabin":
			var n2 := _site(p, -0.4)
			piece(n2, _box, Vector3(0, 1.6, 0), Vector3(7.0, 3.2, 5.5), mat("6a4a30"))
			for ly in 6:
				piece(n2, _cyl, Vector3(0, 0.3 + ly * 0.52, 2.78), Vector3(0.5, 7.2, 0.5), mat("7d5838"), Vector3(0, 0, PI / 2.0))
			_roof(n2, 8.2, 6.6, 2.4, Vector3(0, 3.2, 0), mat("3d3a34"))
			piece(n2, _box, Vector3(0, 1.0, 2.9), Vector3(1.0, 2.0, 0.1), mat("3a2a1c"))
			piece(n2, _box, Vector3(2.2, 1.7, 2.9), Vector3(0.9, 0.8, 0.06), _win)
			piece(n2, _box, Vector3(-2.6, 5.0, 0.0), Vector3(0.8, 2.4, 0.8), mat("807468"))
			_chimney_smoke(n2.position + Vector3(-2.6, 6.4, 0.0).rotated(Vector3.UP, -0.4))
			world._prop("log_stackLarge", p + Vector2(420, 120), 1.2, 0.3)
			world._prop("stump_round", p + Vector2(300, 330), 0.6, 1.0)
		"mill":
			var n3 := _site(p, 0.0)
			_house(n3, Vector3.ZERO, 7.0, 7.0, 7.0, "a8a090", "5a4a3a", 2)
			var wheel := Node3D.new()
			wheel.position = Vector3(0, 3.0, 4.6)
			n3.add_child(wheel)
			piece(wheel, _cyl, Vector3.ZERO, Vector3(6.0, 0.6, 6.0), mat("5a4230"), Vector3(PI / 2.0, 0, 0))
			for k in 8:
				piece(wheel, _box, Vector3(0, 0, 0).rotated(Vector3(0, 0, 1), k * TAU / 8.0), Vector3(0.4, 6.6, 0.9), mat("6b5038"), Vector3(0, 0, k * TAU / 8.0))
			_wheels.append(wheel)
		"camp":
			world._prop("tent_detailedOpen", p + Vector2(-260, -100), 2.4, 0.6)
			world._prop("tent_smallClosed", p + Vector2(250, -160), 2.0, -0.5)
			world._prop("campfire_logs", p + Vector2(0, 120), 0.6, 0.0)
			world._prop("WoodLog_Moss", p + Vector2(-170, 200), 0.5, 1.2)
			world._prop("WoodLog_Moss", p + Vector2(170, 220), 0.5, 2.0)
			_flame = piece(root, _sph, world.to3(p + Vector2(0, 120), 0.5), Vector3(0.7, 1.1, 0.7), mat("ff9a3a", 4.0))
			_fire_light = OmniLight3D.new()
			_fire_light.light_color = Color("ffa050")
			_fire_light.omni_range = 9.0
			_fire_light.position = world.to3(p + Vector2(0, 120), 1.2)
			root.add_child(_fire_light)
		"tower":
			var n4 := _site(p, 0.5)
			var wood := mat("6b5038")
			for sx in [-1.4, 1.4]:
				for sz in [-1.4, 1.4]:
					piece(n4, _cyl, Vector3(sx, 3.5, sz), Vector3(0.25, 7.0, 0.25), wood)
			piece(n4, _box, Vector3(0, 7.0, 0), Vector3(3.6, 0.25, 3.6), wood)
			for k in 4:
				piece(n4, _box, Vector3(0, 7.6, 1.75).rotated(Vector3.UP, k * PI / 2.0), Vector3(3.6, 0.9, 0.12), wood, Vector3(0, k * PI / 2.0, 0))
			_roof(n4, 4.4, 4.4, 1.6, Vector3(0, 8.9, 0), mat("4a3a2c"))
			for k in 4:
				piece(n4, _cyl, Vector3(1.4, 8.45, 1.4).rotated(Vector3.UP, k * PI / 2.0), Vector3(0.15, 1.0, 0.15), wood)
			piece(n4, _box, Vector3(0, 3.5, 1.9), Vector3(0.6, 7.0, 0.1), mat("5a4230"), Vector3(-0.25, 0, 0))
		"bridge":
			# Across the river, along the road.
			var dir := Vector2(0, 1)
			for rd in sl.get("road", []):
				var pts: Array = rd
				for i in pts.size() - 1:
					var a2: Vector2 = pts[i]
					var b2: Vector2 = pts[i + 1]
					if Geometry2D.get_closest_point_to_segment(p, a2, b2).distance_to(p) < 200.0:
						dir = (b2 - a2).normalized()
			var yaw := atan2(dir.x, dir.y)
			var hy: float = maxf(world.ground_y(p - dir * 700.0), world.ground_y(p + dir * 700.0))
			var n5 := Node3D.new()
			n5.position = Vector3(world.to3(p).x, hy + 0.15, world.to3(p).z)
			n5.rotation.y = yaw
			root.add_child(n5)
			var wood2 := mat("7a5a3e")
			piece(n5, _box, Vector3(0, 0, 0), Vector3(4.2, 0.35, 24.0), wood2)
			for sx in [-2.0, 2.0]:
				piece(n5, _box, Vector3(sx, 0.9, 0), Vector3(0.15, 0.15, 24.0), wood2)
				for k in 7:
					piece(n5, _box, Vector3(sx, 0.45, -11.0 + k * 3.66), Vector3(0.18, 0.9, 0.18), wood2)
			for sz in [-6.0, 0.0, 6.0]:
				piece(n5, _cyl, Vector3(0, -1.6, sz), Vector3(0.5, 3.2, 0.5), mat("5a4230"))
		"pasture":
			var half := Vector2(560, 380)
			var c := [p + Vector2(-half.x, -half.y), p + Vector2(half.x, -half.y), p + Vector2(half.x, half.y), p + Vector2(-half.x, half.y)]
			for i in 4:
				if i == 3:
					# A gap for the gate.
					_fence(c[3], c[3].lerp(c[0], 0.4))
					_fence(c[3].lerp(c[0], 0.6), c[0])
				else:
					_fence(c[i], c[(i + 1) % 4])
	# A signpost where the road forks.
	if kind == "farm":
		var roads: Array = sl.get("road", [])
		if roads.size() > 0 and (roads[0] as Array).size() > 0:
			var cross: Vector2 = (roads[0] as Array)[(roads[0] as Array).size() - 1]
			world._prop("sign", cross + Vector2(120, 60), 1.6, 0.6)

func _bear_den(t, p: Vector2) -> void:
	var snowy: bool = float(t.snow_at(p)) > 0.4
	for i in 6:
		var a := -PI * 0.9 + float(i) / 5.0 * PI * 0.8
		world._prop(("Rock_Snow_%d" if snowy else "Rock_Moss_%d") % (1 + i % 3), p + Vector2.from_angle(a) * 230.0, 2.6 + 0.8 * (i % 2), a)
	var hole := MeshInstance3D.new()
	hole.mesh = _sph
	hole.material_override = mat("0b0c10")
	hole.scale = Vector3(3.0, 2.0, 1.4)
	hole.position = world.to3(p + Vector2(0, -120), 0.4)
	root.add_child(hole)
	world._prop("WoodLog_Moss" if not snowy else "WoodLog_Snow", p + Vector2(160, 110), 0.5, 0.7)

## Things for the den, small and made here.
func _thing_model(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"moss":
			for i in 5:
				piece(n, _sph, Vector3(cos(i * 1.3) * 0.35, 0.06, sin(i * 1.3) * 0.3), Vector3(0.6, 0.16, 0.5), mat("5f8a3a"))
		"boughs":
			for i in 3:
				piece(n, _sph, Vector3(-0.3 + i * 0.3, 0.08, 0), Vector3(0.28, 0.1, 1.1), mat("2f5a32"), Vector3(0, -0.4 + i * 0.4, 0))
		"stones":
			for i in 4:
				piece(n, _sph, Vector3(cos(i * 1.7) * 0.25, 0.08, sin(i * 1.7) * 0.25), Vector3(0.26, 0.16, 0.22), mat(["9aa0a6", "7d8288", "b8b0a4", "8a8478"][i]))
		"straw":
			piece(n, _cyl, Vector3(0, 0.25, 0), Vector3(0.5, 0.9, 0.5), mat("d9b85a"), Vector3(PI / 2.0, 0, 0))
			piece(n, _cyl, Vector3(0, 0.25, 0), Vector3(0.52, 0.1, 0.52), mat("8a6a3a"), Vector3(PI / 2.0, 0, 0))
		"fleece":
			for i in 5:
				piece(n, _sph, Vector3(cos(i * 1.2) * 0.25, 0.12, sin(i * 1.2) * 0.2), Vector3(0.4, 0.25, 0.35), mat("f2efe6"))
		"blanket":
			piece(n, _box, Vector3(0, 0.04, 0), Vector3(1.2, 0.08, 0.9), mat("8a2a2a"))
			for k in 3:
				piece(n, _box, Vector3(-0.4 + k * 0.4, 0.085, 0), Vector3(0.1, 0.02, 0.9), mat("2a2a3a"))
		"feathers":
			for i in 3:
				piece(n, _sph, Vector3(-0.15 + i * 0.15, 0.04, 0), Vector3(0.12, 0.02, 0.55), mat("5a4232" if i != 1 else "f0ece4"), Vector3(0, -0.4 + i * 0.4, 0))
		"hide":
			piece(n, _box, Vector3(0, 0.03, 0), Vector3(1.3, 0.05, 1.0), mat("6b4a30"), Vector3(0, 0.3, 0))
			piece(n, _box, Vector3(0, 0.06, 0), Vector3(0.8, 0.03, 1.4), mat("5a3c26"), Vector3(0, -0.2, 0))
		# 2026-12-28: the shore's four.
		"driftwood":
			piece(n, _cyl, Vector3(0, 0.1, 0), Vector3(0.18, 1.5, 0.18), mat("b4aca0"), Vector3(PI / 2.0, 0.3, 0))
			piece(n, _cyl, Vector3(0.25, 0.14, 0.2), Vector3(0.1, 0.8, 0.1), mat("a39a8c"), Vector3(PI / 2.0 - 0.5, 1.2, 0))
			piece(n, _cyl, Vector3(-0.2, 0.12, -0.3), Vector3(0.08, 0.6, 0.08), mat("c2bbb0"), Vector3(PI / 2.0 - 0.4, -0.9, 0))
		"sailcloth":
			piece(n, _box, Vector3(0, 0.05, 0), Vector3(1.3, 0.1, 0.9), mat("ddd6c0"), Vector3(0, 0.2, 0))
			piece(n, _box, Vector3(0.1, 0.12, 0.05), Vector3(0.9, 0.08, 0.6), mat("cfc7ae"), Vector3(0, -0.3, 0))
			piece(n, _box, Vector3(0.1, 0.165, 0.05), Vector3(0.9, 0.012, 0.12), mat("8a3a2c"), Vector3(0, -0.3, 0))
		"net":
			piece(n, _box, Vector3(0, 0.04, 0), Vector3(1.2, 0.07, 1.0), mat("3f5a4a"))
			for k in 4:
				piece(n, _box, Vector3(-0.45 + 0.3 * float(k), 0.08, 0), Vector3(0.03, 0.02, 1.0), mat("27382e"))
				piece(n, _box, Vector3(0, 0.08, -0.38 + 0.25 * float(k)), Vector3(1.2, 0.02, 0.03), mat("27382e"))
			for k in 3:
				piece(n, _sph, Vector3(-0.5 + 0.5 * float(k), 0.12, 0.5), Vector3(0.16, 0.14, 0.16), mat("d9702a"))
		"shells":
			for i in 5:
				piece(n, _sph, Vector3(cos(i * 1.3) * 0.22, 0.05, sin(i * 1.3) * 0.2), Vector3(0.2, 0.09, 0.16), mat(["f4e6dc", "e8b8a8", "f6f0e2", "d9a0a0", "efe2c8"][i]), Vector3(0, i * 0.9, 0))
		# 2026-12-29: the Far Isles' four.
		"whalebone":
			var wb := mat("e6dfcc")
			_bar(n, Vector3(-0.55, 0.0, 0), Vector3(-0.42, 0.62, 0), 0.13, wb)
			_bar(n, Vector3(-0.42, 0.62, 0), Vector3(-0.05, 1.02, 0), 0.12, wb)
			_bar(n, Vector3(-0.05, 1.02, 0), Vector3(0.5, 1.12, 0), 0.1, wb)
			piece(n, _sph, Vector3(-0.55, 0.06, 0), Vector3(0.24, 0.16, 0.2), wb)
		"lantern":
			var li := mat("2e2c2c")
			piece(n, _box, Vector3(0, 0.03, 0), Vector3(0.32, 0.06, 0.32), li)
			piece(n, _box, Vector3(0, 0.24, 0), Vector3(0.22, 0.36, 0.22), mat("ffe2a0", 0.8))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					piece(n, _box, Vector3(sx * 0.12, 0.24, sz * 0.12), Vector3(0.035, 0.38, 0.035), li)
			piece(n, _box, Vector3(0, 0.44, 0), Vector3(0.32, 0.05, 0.32), li)
			piece(n, _cyl, Vector3(0, 0.5, 0), Vector3(0.16, 0.09, 0.16), li)
			piece(n, _cyl, Vector3(0, 0.62, 0), Vector3(0.2, 0.02, 0.2), li, Vector3(PI / 2.0, 0, 0))
		"down":
			for i in 7:
				piece(n, _sph, Vector3(cos(i * 0.9) * 0.34, 0.07, sin(i * 0.9) * 0.3), Vector3(0.3, 0.13, 0.2), mat("6a5540" if i % 2 == 0 else "7c6650"), Vector3(0, -i * 0.9, 0))
			for i in 5:
				piece(n, _sph, Vector3(cos(i * 1.3) * 0.13, 0.13 + 0.02 * float(i % 2), sin(i * 1.3) * 0.12), Vector3(0.26, 0.17, 0.24), mat("f2efe6" if i % 2 == 0 else "ddd8cc"))
		"float":
			piece(n, _sph, Vector3(0, 0.27, 0), Vector3(0.5, 0.5, 0.5), mat("3fae84", 0.35))
			var rope := mat("6b5a3c")
			for k in 3:
				piece(n, _cyl, Vector3(0, 0.27, 0), Vector3(0.52, 0.025, 0.52), rope, Vector3(PI / 2.0, float(k) * PI / 3.0, 0))
			piece(n, _cyl, Vector3(0, 0.27, 0), Vector3(0.52, 0.025, 0.52), rope)
			piece(n, _cyl, Vector3(0, 0.55, 0), Vector3(0.09, 0.08, 0.09), rope)
		_:
			piece(n, _sph, Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.3), mat("aaaaaa"))
	return n

# ---------- made-here animals ----------

## A bear, a sheep, a boar or a chicken. Legs swing by speed (see swing()).
func make(kind: String) -> Node3D:
	var top := Node3D.new()
	var h := Node3D.new()   # the body turns on this (a bear rears up), the holder keeps the engine's heading
	top.add_child(h)
	top.set_meta("inner", h)
	var legs: Array = []
	var spec := {}
	match kind:
		"black":
			spec = {"fur": "2a2422", "light": "6a5040", "len": 1.5, "body": Vector3(0.95, 0.9, 1.7), "y": 1.0, "leg": 0.75, "head": 0.55}
		"grizzly":
			spec = {"fur": "6b4a2e", "light": "a07a52", "len": 1.85, "body": Vector3(0.95, 0.9, 1.7), "y": 1.0, "leg": 0.75, "head": 0.55, "hump": true}
		"sheep":
			spec = {"fur": "f0ece2", "light": "2a2624", "len": 0.75, "body": Vector3(0.75, 0.7, 1.05), "y": 0.62, "leg": 0.5, "head": 0.3, "dark_head": true}
		"boar":
			spec = {"fur": "4a3a2e", "light": "8a6a5a", "len": 0.85, "body": Vector3(0.6, 0.7, 1.25), "y": 0.55, "leg": 0.42, "head": 0.38, "tusks": true}
		# 2026-12-16 (encounters): a badger (grey, white face) and an otter (long, low, sleek brown).
		"badger":
			spec = {"fur": "5e5a54", "light": "eeeae2", "len": 0.75, "body": Vector3(0.7, 0.5, 1.2), "y": 0.34, "leg": 0.22, "head": 0.34}
		"otter":
			spec = {"fur": "5a3e28", "light": "a88a68", "len": 1.0, "body": Vector3(0.42, 0.36, 1.4), "y": 0.24, "leg": 0.16, "head": 0.26}
		"chicken":
			return _chicken()
		"seal":
			return _seal()
		"crab":
			return _crab()
		# 2026-12-29, the Far Isles: a shaggy goat with swept-back horns and a beard; the walrus and the puffin
		# have bodies of their own.
		"goat":
			spec = {"fur": "d6cfc0", "light": "8f8676", "len": 0.9, "body": Vector3(0.6, 0.66, 1.15), "y": 0.78, "leg": 0.6, "head": 0.3, "horns": true}
		"walrus":
			return _seal(true)
		"puffin":
			return _puffin()
	var s: float = float(spec.len)
	var fur := mat(str(spec.fur))
	var light := mat(str(spec.light))
	var by: float = float(spec.y)
	var bs: Vector3 = spec.body
	piece(h, _sph, Vector3(0, by, 0) * s, bs * s, fur)
	if spec.get("hump", false):
		piece(h, _sph, Vector3(0, by + 0.35, 0.45) * s, Vector3(0.7, 0.5, 0.7) * s, fur)
	var hd: float = float(spec.head)
	var head_c := Vector3(0, by + 0.12, bs.z * 0.5 + hd * 0.35) * s
	piece(h, _sph, head_c, Vector3(hd, hd * 0.9, hd * 1.05) * s, mat("2a2624") if spec.get("dark_head", false) else fur)
	piece(h, _sph, head_c + Vector3(0, -0.06, hd * 0.55) * s, Vector3(hd * 0.5, hd * 0.42, hd * 0.6) * s, light)
	piece(h, _sph, head_c + Vector3(0, -0.02, hd * 0.85) * s, Vector3(0.09, 0.07, 0.06) * s, mat("141010"))
	for sx in [-1.0, 1.0]:
		piece(h, _sph, head_c + Vector3(sx * hd * 0.36, hd * 0.42, -hd * 0.1) * s, Vector3(hd * 0.28, hd * 0.28, hd * 0.14) * s, mat("2a2624") if spec.get("dark_head", false) else fur)
		piece(h, _sph, head_c + Vector3(sx * hd * 0.28, hd * 0.12, hd * 0.4) * s, Vector3(0.05, 0.05, 0.05) * s, mat("0a0808"))
		if spec.get("tusks", false):
			piece(h, _cyl, head_c + Vector3(sx * 0.1, -0.05, hd * 0.7) * s, Vector3(0.035, 0.18, 0.035) * s, mat("f2ead8"), Vector3(-0.6, 0, sx * 0.3))
		if spec.get("horns", false):
			_bar(h, head_c + Vector3(sx * hd * 0.2, hd * 0.4, -hd * 0.05) * s, head_c + Vector3(sx * hd * 0.32, hd * 1.15, -hd * 0.5) * s, 0.07 * s, mat("4a4038"))
			_bar(h, head_c + Vector3(sx * hd * 0.32, hd * 1.15, -hd * 0.5) * s, head_c + Vector3(sx * hd * 0.5, hd * 1.3, -hd * 1.25) * s, 0.05 * s, mat("5a5046"))
	if spec.get("horns", false):
		piece(h, _sph, head_c + Vector3(0, -hd * 0.55, hd * 0.5) * s, Vector3(0.09, 0.22, 0.09) * s, light)   # the beard
		piece(h, _sph, Vector3(0, by + bs.y * 0.3, -bs.z * 0.52) * s, Vector3(0.1, 0.14, 0.16) * s, fur)       # the tail, up
	var lg: float = float(spec.leg)
	var leg_m := mat("2a2624") if kind == "sheep" else fur
	var k := 0
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var pv := Node3D.new()
			pv.position = Vector3(sx * bs.x * 0.3, by - bs.y * 0.15, sz * bs.z * 0.3) * s
			h.add_child(pv)
			piece(pv, _cyl, Vector3(0, -lg * 0.5, 0) * s, Vector3(0.22 if lg > 0.6 else 0.12, lg, 0.22 if lg > 0.6 else 0.12) * s, leg_m)
			legs.append([pv, PI * float(k % 2) + (0.0 if sz < 0 else PI * 0.5)])
			k += 1
	top.set_meta("legs", legs)
	world.add_child(top)
	return top

## A seal (2026-12-28, the Saltwind Shore): a long grey body low on the sand, head up, flippers that row as it
## humps along (they are its "legs" for swing()).
## 2026-12-29: big = a walrus, the same body at twice the size in cinnamon brown, a broad whiskered muzzle and
## two long tusks.
func _seal(big: bool = false) -> Node3D:
	var top := Node3D.new()
	# var h := Node3D.new()
	# top.add_child(h)
	# top.set_meta("inner", h)
	var h0 := Node3D.new()
	top.add_child(h0)
	top.set_meta("inner", h0)
	var h := Node3D.new()   # the size sits on a node of its own, under the one the world turns
	h0.add_child(h)
	var fur := mat("70757a" if not big else "8a6650")
	var pale := mat("b9b6ac" if not big else "b08e74")
	var dark := mat("3c4044" if not big else "5a4234")
	if big:
		h.scale = Vector3(2.3, 2.1, 2.0)
		piece(h, _sph, Vector3(0, 0.6, 1.0), Vector3(0.3, 0.22, 0.2), pale)                 # the whisker pad
		for sx in [-1.0, 1.0]:
			_bar(h, Vector3(sx * 0.08, 0.56, 1.02), Vector3(sx * 0.1, 0.2, 1.1), 0.045, mat("f2ead8"))
	piece(h, _sph, Vector3(0, 0.3, 0.05), Vector3(0.62, 0.52, 1.35), fur)
	piece(h, _sph, Vector3(0, 0.24, 0.1), Vector3(0.5, 0.36, 1.1), pale)                     # the pale belly
	piece(h, _sph, Vector3(0, 0.24, -0.62), Vector3(0.4, 0.34, 0.75), fur)
	piece(h, _sph, Vector3(0, 0.5, 0.62), Vector3(0.36, 0.42, 0.5), fur, Vector3(-0.5, 0, 0))   # the neck
	piece(h, _sph, Vector3(0, 0.66, 0.82), Vector3(0.3, 0.28, 0.34), fur)
	piece(h, _sph, Vector3(0, 0.62, 0.97), Vector3(0.18, 0.15, 0.16), pale)
	piece(h, _sph, Vector3(0, 0.64, 1.05), Vector3(0.06, 0.05, 0.04), mat("141010"))
	for sx in [-1.0, 1.0]:
		piece(h, _sph, Vector3(sx * 0.1, 0.72, 0.93), Vector3(0.05, 0.05, 0.05), mat("0a0808"))
		piece(h, _sph, Vector3(sx * 0.13, 0.14, -1.05), Vector3(0.2, 0.05, 0.34), dark, Vector3(0, sx * 0.5, 0))   # the tail flippers
	var legs: Array = []
	var k := 0
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(sx * 0.27, 0.2, 0.3)
		h.add_child(pv)
		piece(pv, _sph, Vector3(sx * 0.14, -0.1, 0.05), Vector3(0.3, 0.06, 0.2), dark, Vector3(0, 0, -sx * 0.4))
		legs.append([pv, PI * float(k)])
		k += 1
	top.set_meta("legs", legs)
	world.add_child(top)
	return top

## A puffin (2026-12-29, the Far Isles): black back, white front and cheeks, a big orange bill, orange feet. Built
## like the world's grouse, so it lifts off and beats its wings the same way (meta "bird", wing pivots).
func _puffin() -> Node3D:
	var holder := Node3D.new()
	var black := mat("1f2226")
	var white := mat("f2f0ea")
	var orange := mat("f08a2a")
	piece(holder, _sph, Vector3(0, 0.2, 0), Vector3(0.3, 0.36, 0.38), black, Vector3(-0.35, 0, 0))
	piece(holder, _sph, Vector3(0, 0.18, 0.06), Vector3(0.25, 0.31, 0.3), white, Vector3(-0.35, 0, 0))
	piece(holder, _sph, Vector3(0, 0.43, 0.09), Vector3(0.2, 0.2, 0.21), black)
	piece(holder, _sph, Vector3(0, 0.25, -0.2), Vector3(0.14, 0.05, 0.14), black)
	piece(holder, _sph, Vector3(0, 0.4, 0.21), Vector3(0.06, 0.14, 0.15), orange)
	piece(holder, _sph, Vector3(0, 0.4, 0.17), Vector3(0.065, 0.13, 0.06), mat("4a5a78"))
	for sx in [-1.0, 1.0]:
		piece(holder, _sph, Vector3(sx * 0.07, 0.42, 0.13), Vector3(0.09, 0.13, 0.11), white)
		piece(holder, _sph, Vector3(sx * 0.075, 0.45, 0.17), Vector3(0.03, 0.03, 0.03), mat("0a0808"))
		piece(holder, _sph, Vector3(sx * 0.06, 0.015, 0.06), Vector3(0.09, 0.03, 0.13), orange)
		var pivot := Node3D.new()
		pivot.position = Vector3(sx * 0.14, 0.27, 0.0)
		pivot.set_meta("wing", sx)
		piece(pivot, _sph, Vector3(sx * 0.13, 0, 0), Vector3(0.28, 0.035, 0.2), black)
		holder.add_child(pivot)
	holder.scale = Vector3.ONE * 1.5
	holder.set_meta("bird", true)
	world.add_child(holder)
	return holder

## A shore crab: a flat red-brown shell, two claws held up, eight legs that scuttle.
func _crab() -> Node3D:
	var holder := Node3D.new()
	var top := Node3D.new()
	top.rotation.y = PI / 2.0   # a crab runs sideways: its body lies across the way it goes
	holder.add_child(top)
	var shell := mat("b4472c")
	var pale := mat("e8b48a")
	piece(top, _sph, Vector3(0, 0.1, 0), Vector3(0.36, 0.13, 0.27), shell)
	piece(top, _sph, Vector3(0, 0.075, 0), Vector3(0.3, 0.09, 0.22), pale)
	var legs: Array = []
	var k := 0
	for sx in [-1.0, 1.0]:
		piece(top, _cyl, Vector3(sx * 0.06, 0.17, 0.11), Vector3(0.018, 0.08, 0.018), shell)
		piece(top, _sph, Vector3(sx * 0.06, 0.22, 0.11), Vector3(0.035, 0.035, 0.035), mat("0a0808"))
		# The claw: an arm out and forward, the claw on its end.
		piece(top, _cyl, Vector3(sx * 0.2, 0.1, 0.15), Vector3(0.045, 0.16, 0.045), shell, Vector3(PI / 2.0, sx * 0.9, 0))
		piece(top, _sph, Vector3(sx * 0.27, 0.12, 0.23), Vector3(0.12, 0.08, 0.1), shell)
		piece(top, _sph, Vector3(sx * 0.27, 0.15, 0.29), Vector3(0.05, 0.035, 0.08), pale)
		for j in 4:
			var pv := Node3D.new()
			pv.position = Vector3(sx * 0.15, 0.09, 0.07 - 0.06 * float(j))
			pv.rotation.y = sx * (0.35 - 0.25 * float(j))
			top.add_child(pv)
			piece(pv, _cyl, Vector3(sx * 0.09, -0.02, 0), Vector3(0.022, 0.2, 0.022), shell, Vector3(0, 0, sx * 1.05))
			legs.append([pv, PI * float(k % 2) + 0.7 * float(j)])
			k += 1
	holder.set_meta("legs", legs)
	holder.set_meta("crab", true)
	world.add_child(holder)
	return holder

func _chicken() -> Node3D:
	var h := Node3D.new()
	var white := mat("f4f0e6")
	piece(h, _sph, Vector3(0, 0.32, 0), Vector3(0.28, 0.28, 0.38), white)
	piece(h, _sph, Vector3(0, 0.55, 0.15), Vector3(0.16, 0.18, 0.16), white)
	piece(h, _sph, Vector3(0, 0.66, 0.14), Vector3(0.05, 0.08, 0.12), mat("c8281e"))
	piece(h, _sph, Vector3(0, 0.54, 0.25), Vector3(0.05, 0.04, 0.08), mat("e8b030"))
	piece(h, _sph, Vector3(0, 0.4, -0.2), Vector3(0.12, 0.2, 0.12), white)
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.position = Vector3(sx * 0.13, 0.36, 0)
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.08, 0, 0), Vector3(0.16, 0.05, 0.28), white)
		piece(h, _cyl, Vector3(sx * 0.06, 0.1, 0), Vector3(0.025, 0.2, 0.025), mat("e8b030"))
	h.set_meta("bird", true)
	world.add_child(h)
	return h

## Leg swing by how fast the animal goes (sp in world px a second).
func swing(b: Node3D, sp: float, delta: float) -> void:
	var legs: Array = b.get_meta("legs", [])
	if legs.is_empty():
		return
	var ph: float = float(b.get_meta("ph", 0.0)) + delta * clampf(sp / 45.0, 0.0, 14.0)
	b.set_meta("ph", ph)
	var amp: float = clampf(sp / 300.0, 0.0, 0.7)
	for l in legs:
		(l[0] as Node3D).rotation.x = sin(ph + float(l[1])) * amp

# ---------- people ----------

func _person(pp: Dictionary) -> Node3D:
	var holder := Node3D.new()
	world.add_child(holder)
	var path: String = PEOPLE + str(pp.look) + ".scn"
	if not ResourceLoader.exists(path) or not ResourceLoader.exists(PEOPLE + "people_anims.res"):
		piece(holder, _cyl, Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5), mat("8a6a4a"))
		return holder
	var body: Node3D = (load(path) as PackedScene).instantiate()
	holder.add_child(body)
	var h: int = absi(str(pp.look).hash() + int(pp.id) * 7)
	var tint := {"Skin": SKIN[h % SKIN.size()], "Face": Color(0.1, 0.08, 0.07)}
	var lo := INF
	var hi := -INF
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for s in m3.mesh.get_surface_count():
			var src = m3.mesh.surface_get_material(s)
			if not (src is StandardMaterial3D):
				continue
			var col: Color = tint.get(String(src.resource_name), (src as StandardMaterial3D).albedo_color)
			var key := "folk:%d:%s" % [src.get_instance_id(), col.to_html()]
			if not _mats.has(key):
				var m: StandardMaterial3D = src.duplicate()
				m.albedo_color = col
				m.metallic = 0.0
				m.roughness = 0.85
				_mats[key] = m
			m3.set_surface_override_material(s, _mats[key])
		var xf := Transform3D()
		var nd: Node = m3
		while nd != null and nd != body:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var box: AABB = xf * m3.get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	var k: float = TALL / maxf(hi - lo, 0.01)
	body.scale = body.scale * k
	var ap := AnimationPlayer.new()
	body.add_child(ap)
	ap.add_animation_library("", load(PEOPLE + "people_anims.res"))
	ap.playback_default_blend_time = 0.2
	for an in ["idle", "walk", "run", "work", "sit"]:
		if ap.has_animation(an):
			ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	holder.set_meta("ap", ap)
	if str(pp.role) == "hunter":
		var sk: Skeleton3D = body.find_child("Skeleton3D", true, false)
		if sk != null and sk.find_bone("Fist.R") >= 0:
			var at := BoneAttachment3D.new()
			sk.add_child(at)
			at.bone_name = "Fist.R"
			var gun := Node3D.new()
			at.add_child(gun)
			gun.scale = Vector3.ONE / k
			piece(gun, _box, Vector3(0, 0.0, 0.35), Vector3(0.05, 0.06, 1.05), mat("2a2a2e"))
			piece(gun, _box, Vector3(0, -0.04, -0.12), Vector3(0.07, 0.14, 0.38), mat("6a4228"))
	return holder

func _person_anim(n: Node3D, act: String) -> void:
	if not n.has_meta("ap"):
		return
	var ap: AnimationPlayer = n.get_meta("ap")
	var an: String = {"walk": "walk", "run": "run", "aim": "aim", "work": "work", "sit": "sit", "shout": "cheer"}.get(act, "idle")
	if ap.has_animation(an) and ap.assigned_animation != an:
		ap.play(an)
	if an == "cheer" and not ap.is_playing():
		ap.play(an)

# ---------- per frame ----------

func sync(delta: float) -> void:
	if not on() or root == null or not is_instance_valid(root):
		return
	_t += delta
	var e = game.engine
	var w = e.wild
	var dark: bool = world.is_dark()
	_win.emission_energy_multiplier = lerpf(_win.emission_energy_multiplier, 2.4 if (dark or e.clock > 0.6) else 0.0, minf(1.0, delta * 1.5))
	for wh in _wheels:
		(wh as Node3D).rotate_z(delta * 0.6)
	# The lighthouse's lamp turns all the time; its beams and light show from dusk to dawn.
	for bq in _beams:
		(bq[0] as Node3D).rotate_y(delta * 0.5)
		var lit: float = 1.0 if (dark or e.clock > 0.6) else 0.0
		var bmat: StandardMaterial3D = bq[1]
		var ba: float = lerpf(bmat.albedo_color.a, 0.11 * lit, minf(1.0, delta * 1.5))
		if absf(ba - bmat.albedo_color.a) > 0.0005:
			bmat.albedo_color.a = ba
		(bq[0] as Node3D).visible = ba > 0.004
		(bq[2] as OmniLight3D).light_energy = ba * 30.0
		(bq[2] as OmniLight3D).visible = ba > 0.004
	_tick_gulls(delta, e)
	var fire_on: bool = e.clock > 0.58 or e.clock < 0.05
	if not _beacon.is_empty():
		# The beacon burns from dusk to dawn once the wolf has found it: a light to steer by, seen from the shore.
		var blit: bool = fire_on and bool((_beacon[2] as Dictionary).get("found", false))
		(_beacon[0] as Node3D).visible = blit
		(_beacon[1] as OmniLight3D).visible = blit
		if blit:
			(_beacon[0] as Node3D).scale = Vector3(1.2, 1.7 + 0.4 * sin(_t * 11.0) + 0.15 * sin(_t * 29.0), 1.2)
			(_beacon[1] as OmniLight3D).light_energy = 4.0 + 0.8 * sin(_t * 17.0)
	if _flame != null:
		_flame.visible = fire_on
		_flame.scale = Vector3(0.7, 1.0 + 0.25 * sin(_t * 13.0) + 0.1 * sin(_t * 31.0), 0.7)
		_fire_light.visible = fire_on
		_fire_light.light_energy = 2.2 + 0.4 * sin(_t * 17.0)
	# 2026-12-22: people, bears and dogs out of sight are hidden and their animation stopped (they were posed and
	# animated every frame, wherever on the land the wolf was).
	var hp0: Vector2 = e.hero.p
	var sight2: float = pow((float(world.vis_far) + 40.0) / world.S, 2)
	for i in mini(_people.size(), w.people.size()):
		var pp: Dictionary = w.people[i]
		var n: Node3D = _people[i]
		if _out_of_sight(n, (pp.p as Vector2).distance_squared_to(hp0) > sight2):
			continue
		n.visible = str(pp.act) != "inside"
		if not n.visible:
			continue
		n.position = world.to3(pp.p)
		var fc: Vector2 = pp.face
		n.rotation.y = lerp_angle(n.rotation.y, atan2(fc.x, fc.y), minf(1.0, delta * 8.0))
		_person_anim(n, str(pp.act))
	for i in mini(_bears.size(), w.bears.size()):
		var b: Dictionary = w.bears[i]
		var bn: Node3D = _bears[i]
		if _out_of_sight(bn, (b.p as Vector2).distance_squared_to(hp0) > sight2):
			continue
		bn.visible = true
		var mode: String = str(b.mode)
		world._animate(bn, b.p, b.v, b.face, "", delta)
		swing(bn, (b.v as Vector2).length() if mode != "sleep" else 0.0, delta)
		# Standing up to warn; curled low asleep.
		var up: float = lerpf(float(bn.get_meta("up", 0.0)), 1.0 if mode == "warn" else 0.0, minf(1.0, delta * 6.0))
		bn.set_meta("up", up)
		var inner: Node3D = bn.get_meta("inner")
		inner.rotation.x = -up * 1.0
		inner.position = Vector3(0, up * 0.9, -up * 0.6)
		inner.scale = Vector3(1.0, 0.72 if mode == "sleep" else 1.0, 1.0)
	for i in mini(_dogs.size(), w.dogs.size()):
		var dg: Dictionary = w.dogs[i]
		if _out_of_sight(_dogs[i], (dg.p as Vector2).distance_squared_to(hp0) > sight2):
			continue
		(_dogs[i] as Node3D).visible = true
		world._animate(_dogs[i], dg.p, dg.v, (dg.v as Vector2) if (dg.v as Vector2).length() > 1.0 else Vector2.DOWN, "bite" if float(dg.bite_t) > 0.7 else "", delta)
	for th in w.things:
		var o: Node3D = _things_out.get(str(th.id))
		if o != null:
			o.visible = int(th.state) == 0
		var hm: Node3D = _things_den.get(str(th.id))
		if hm != null:
			hm.visible = int(th.state) == 2
	# A muzzle flash at a hunter who just fired.
	_flash.visible = false
	for s in w.shots:
		if float(s[2]) < 0.12:
			var from: Vector2 = s[0]
			var to: Vector2 = s[1]
			_flash.position = world.to3(from + (to - from).normalized() * 80.0, 1.45)
			_flash.visible = true
	_tick_ambient(delta)
	_weather(delta)

## Hides an animal or a person that is out of sight and stops its animation; wakes it when it is back. True = out.
func _tick_gulls(delta: float, e) -> void:
	if _gulls.is_empty():
		return
	var t = e.terrain
	_gull_t -= delta
	if _gull_t <= 0.0:
		_gull_t = 1.5
		# The waterline straight south (or north) of the wolf, at most 100 m off: they wheel over that.
		var hp: Vector2 = e.hero.p
		_gull_show = false
		# 2026-12-29, the Far Isles: by the sea stacks or the bird isle the flock wheels round that rock's top (its
		# colony), high over the water.
		var colony := Vector2.INF
		var colony_d := 10500.0   # world px: about 165 m
		var colony_r := 0.0
		if "isles" in t and not world.is_dark():
			for isl in t.isles:
				if str(isl.kind) in ["stack", "cliff"] and (isl.c as Vector2).distance_to(hp) - (isl.r as Vector2).x < colony_d:
					colony_d = (isl.c as Vector2).distance_to(hp) - (isl.r as Vector2).x
					colony = isl.c
					colony_r = minf((isl.r as Vector2).x, (isl.r as Vector2).y)
		_gull_wide_want = 0.0
		if colony != Vector2.INF:
			_gull_show = true
			# _gull_want = world.to3(colony, -5.0)
			# (over the rock's top the flock was out of the picture) Round the rock, from the surf up its faces.
			_gull_want = Vector3(colony.x * world.S, world.sea_y() - 4.0, colony.y * world.S)
			_gull_wide_want = minf(colony_r * world.S * 0.8, 40.0)
			if _gull_on <= 0.0:
				_gull_c = _gull_want
				_gull_wide = _gull_wide_want
		elif hp.y > (float(t.shore_y0) + 0.3 * float(t.shore_rows)) * float(t.CELL) and not world.is_dark():
			var wet0: bool = float(t.coast_at(hp)) > -0.01
			var q := hp
			for k in 32:
				if (float(t.coast_at(q)) > -0.01) != wet0:
					_gull_show = true
					break
				q.y += -200.0 if wet0 else 200.0
				if q.y < 0.0 or q.y > float(t.world.y):
					break
			if _gull_show:
				_gull_want = world.to3(q, 0.0)
				if _gull_on <= 0.0:
					_gull_c = _gull_want
	_gull_on = move_toward(_gull_on, 1.0 if _gull_show else 0.0, delta * 0.4)
	_gull_c = _gull_c.lerp(_gull_want, minf(1.0, delta * 0.3))
	_gull_wide = lerpf(_gull_wide, _gull_wide_want, minf(1.0, delta * 0.3))
	for g in _gulls:
		var n: Node3D = g[0]
		n.visible = _gull_on > 0.01
		if not n.visible:
			continue
		var sp: float = g[4]
		g[1] = float(g[1]) + delta * sp
		var a: float = g[1]
		var own: float = g[5]
		# var r: float = float(g[2]) * (1.0 + 0.25 * sin(a * 0.37 + own))
		# n.position = _gull_c + Vector3(cos(a) * r, float(g[3]) + 1.8 * sin(a * 0.6 + own) + (1.0 - _gull_on) * 30.0, sin(a) * r * 0.7)
		var r: float = float(g[2]) * (1.0 + 0.25 * sin(a * 0.37 + own)) + _gull_wide
		var rz: float = float(g[2]) * (1.0 + 0.25 * sin(a * 0.37 + own)) * 0.7 + _gull_wide
		n.position = _gull_c + Vector3(cos(a) * r, float(g[3]) * (1.0 + _gull_wide * 0.03) + 1.8 * sin(a * 0.6 + own) + (1.0 - _gull_on) * 30.0, sin(a) * rz)
		n.rotation.y = atan2(-sin(a) * signf(sp), cos(a) * 0.7 * signf(sp))
		n.rotation.z = 0.3 * signf(sp)   # banked into its turn
		# Mostly gliding on stiff wings, a few slow beats now and then.
		var glide: float = smoothstep(0.1, 0.5, sin(_t * 0.5 + own * 2.1))
		_flap(n, lerpf(sin(_t * 5.0 + own * 1.7) * 0.5, 0.14, glide))

func _out_of_sight(n: Node3D, out: bool) -> bool:
	if out != bool(n.get_meta("far", false)):
		n.set_meta("far", out)
		var ap = n.get_meta("ap") if n.has_meta("ap") else null
		if ap is AnimationMixer:
			(ap as AnimationMixer).active = not out
	if out:
		n.visible = false
	return out

# ---------- wildlife that is only scenery ----------

func _bird(dark: String, light: String, span: float) -> Node3D:
	var h := Node3D.new()
	piece(h, _sph, Vector3.ZERO, Vector3(0.22, 0.2, 0.6) * span, mat(dark))
	piece(h, _sph, Vector3(0, 0.05, 0.32) * span, Vector3(0.16, 0.16, 0.18) * span, mat(light))
	piece(h, _sph, Vector3(0, -0.02, -0.4) * span, Vector3(0.26, 0.04, 0.24) * span, mat(dark))
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.55, 0, 0) * span, Vector3(1.1, 0.04, 0.34) * span, mat(dark))
	add_child(h)
	return h

func _squirrel() -> Node3D:
	var h := Node3D.new()
	var fur := mat("9a4a22")
	piece(h, _sph, Vector3(0, 0.12, 0), Vector3(0.14, 0.13, 0.24), fur)
	piece(h, _sph, Vector3(0, 0.2, 0.13), Vector3(0.1, 0.1, 0.1), fur)
	piece(h, _sph, Vector3(0, 0.3, -0.16), Vector3(0.14, 0.3, 0.12), mat("b0623a"), Vector3(-0.3, 0, 0))
	add_child(h)
	return h

func _bat() -> Node3D:
	var h := _bird("1c1a1e", "2a2428", 0.35)
	return h

func _butterfly() -> Node3D:
	var h := Node3D.new()
	var col: String = ["f2c232", "f08a2a", "eaeaf2", "6aa2e8"][randi() % 4]
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.09, 0, 0), Vector3(0.18, 0.01, 0.15), mat(col))
	add_child(h)
	return h

## Dragonflies, bees and moths (owner 2026-12-16: "add dragonflies, bees and moths too").
func _dragonfly() -> Node3D:
	var h := Node3D.new()
	var body: String = ["2a8a9a", "3a6ac8", "8a3a2a"][randi() % 3]
	piece(h, _sph, Vector3(0, 0, -0.05), Vector3(0.035, 0.035, 0.42), mat(body))
	piece(h, _sph, Vector3(0, 0, 0.17), Vector3(0.07, 0.06, 0.07), mat("1e2a2e"))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.85, 0.95, 1.0, 0.45)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.16, 0, 0.08), Vector3(0.32, 0.005, 0.06), wm)
		piece(wg, _sph, Vector3(sx * 0.15, 0, -0.02), Vector3(0.3, 0.005, 0.06), wm)
	add_child(h)
	return h

func _bee() -> Node3D:
	var h := Node3D.new()
	piece(h, _sph, Vector3.ZERO, Vector3(0.09, 0.08, 0.13), mat("e8b020"))
	piece(h, _sph, Vector3(0, 0, -0.03), Vector3(0.092, 0.082, 0.03), mat("1e1a14"))
	piece(h, _sph, Vector3(0, 0, 0.03), Vector3(0.092, 0.082, 0.025), mat("1e1a14"))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(1, 1, 1, 0.55)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.06, 0.05, 0), Vector3(0.1, 0.005, 0.05), wm)
	add_child(h)
	return h

func _moth() -> Node3D:
	var h := Node3D.new()
	var col: String = ["c8bca0", "a89a80", "e0d8c8"][randi() % 3]
	piece(h, _sph, Vector3.ZERO, Vector3(0.05, 0.05, 0.14), mat("8a7a62"))
	for sx in [-1.0, 1.0]:
		var wg := Node3D.new()
		wg.set_meta("wing", sx)
		h.add_child(wg)
		piece(wg, _sph, Vector3(sx * 0.1, 0, -0.01), Vector3(0.2, 0.01, 0.15), mat(col, 0.25))
	add_child(h)
	return h

## A point on water near the hero (for dragonflies), or Vector2.INF.
func _water_near(hp: Vector2, t) -> Vector2:
	for i in 10:
		var q: Vector2 = hp + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 2200.0
		if float(t.water_at(q)) > 0.5:
			return q
	return Vector2.INF

## Fireflies (owner 2026-12-16): a soft light that blinks, drawn as a glow card that always faces the camera.
const FIREFLIES := 28

func _firefly() -> Node3D:
	if not _mats.has("firefly"):
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 1.0, 0.75, 1.0))
		g.add_point(0.12, Color(0.85, 1.0, 0.35, 0.7))
		g.set_color(g.get_point_count() - 1, Color(0.6, 0.9, 0.2, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 32
		gt.height = 32
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = false
		m.albedo_texture = gt
		m.albedo_color = Color(1, 1, 1, 1)
		_mats["firefly"] = m
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.55)
		_mats["firefly_q"] = q
	var h := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mats["firefly_q"]
	mi.material_override = _mats["firefly"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Glow"
	h.add_child(mi)
	add_child(h)
	return h

## A flying bug (butterfly, firefly, dragonfly, bee, moth) the wolf comes near: it flits round the spot it was on for a few
## seconds, then takes off fast, away from the wolf and up (owner 2026-12-16). A resting one gets up first.
func _bug_scare(a: Dictionary, h3: Vector3, hero_v: float, delta: float, near: float) -> void:
	var st := int(a.state)
	if (st == 1 or st == 4) and (a.p as Vector3).distance_to(h3) < near:
		a.state = 2
		a.home = a.p
		a.flit = randf_range(2.5, 4.5)
		a.chase = 0.0
	elif st == 2:
		a.flit = float(a.flit) - delta
		var k: float = float(a.t) * 5.0 + float(a.seed)
		var hm: Vector3 = a.home
		var want: Vector3 = hm + Vector3(sin(k) * 1.4 + sin(k * 2.3) * 0.5, 0.6 + 0.5 * sin(k * 1.7), cos(k * 0.9) * 1.4)
		a.p = (a.p as Vector3).lerp(want, clampf(delta * 6.0, 0.0, 1.0))
		if float(a.flit) <= 0.0:
			a.state = 3
			var aw: Vector3 = (a.p as Vector3) - h3
			aw.y = 0.0
			if aw.length() < 0.1:
				aw = Vector3(randf() - 0.5, 0, randf() - 0.5)
			a.v = aw.normalized() * randf_range(6.0, 8.0) + Vector3(0, randf_range(3.0, 4.5), 0)
	elif st == 3:
		a.p = (a.p as Vector3) + (a.v as Vector3) * delta
		if (a.p as Vector3).distance_to(h3) > 45.0:
			a.state = 0
	# A wolf on the move that stays on the bug's tail while it flits and flees: a chase.
	if int(a.state) >= 2 and int(a.state) <= 3 and a.kind == "butterfly" and not bool(a.get("chased", false)):
		if hero_v > 110.0 and (a.p as Vector3).distance_to(h3) < 4.5:
			a.chase = float(a.get("chase", 0.0)) + delta
			if float(a.chase) > 1.6:
				a.chased = true
				if game.has_method("butterfly_chased"):
					game.butterfly_chased()

func _spawn_ambient() -> void:
	for i in 2:
		_amb.append({"kind": "eagle", "n": _bird("4a3426", "f2ede4", 2.2), "p": Vector3.ZERO, "t": float(i) * 3.0, "c": Vector3.ZERO, "r": 30.0 + i * 12.0, "state": 0})
	for i in 6:
		var crow: bool = i < 3
		_amb.append({"kind": "bird", "n": _bird("1e1e22" if crow else "7a5a3a", "1e1e22" if crow else "c9a27a", 0.7 if crow else 0.45), "p": Vector3.ZERO, "v": Vector3.ZERO, "t": 0.0, "state": 0})
	for i in 3:
		_amb.append({"kind": "squirrel", "n": _squirrel(), "p": Vector3.ZERO, "v": Vector3.ZERO, "t": 0.0, "state": 0})
	for i in 6:
		_amb.append({"kind": "butterfly", "n": _butterfly(), "p": Vector3.ZERO, "t": randf() * 5.0, "state": 0})
	for i in 4:
		_amb.append({"kind": "duck", "n": _bird("5a4a3a", "2a6a3a", 0.55), "p": Vector3.ZERO, "v": Vector3.ZERO, "t": 0.0, "state": 0})
	for i in 4:
		_amb.append({"kind": "bat", "n": _bat(), "p": Vector3.ZERO, "t": randf() * 5.0, "state": 0})
	for i in 4:
		_amb.append({"kind": "dragonfly", "n": _dragonfly(), "p": Vector3.ZERO, "t": randf() * 5.0, "state": 0})
	for i in 8:
		_amb.append({"kind": "bee", "n": _bee(), "p": Vector3.ZERO, "t": randf() * 5.0, "state": 0})
	for i in 8:
		_amb.append({"kind": "moth", "n": _moth(), "p": Vector3.ZERO, "t": randf() * 5.0, "state": 0})
	for i in FIREFLIES:
		_amb.append({"kind": "firefly", "n": _firefly(), "p": Vector3.ZERO, "t": randf() * 9.0, "state": 0})
	for a in _amb:
		a.n.visible = false
		# 2026-12-22: birds, squirrels and bugs throw no shadow (each was drawn again into every shadow sheet).
		for g in (a.n as Node).find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _flap(n: Node3D, k: float) -> void:
	for wg in n.get_children():
		if wg.has_meta("wing"):
			wg.rotation.z = float(wg.get_meta("wing")) * k

## Scenery animals live round the hero: each one that falls too far behind is put down again ahead.
func _tick_ambient(delta: float) -> void:
	var e = game.engine
	var t = e.terrain
	var hp: Vector2 = e.hero.p
	var h3: Vector3 = world.to3(hp)
	var day: bool = e.clock > 0.02 and e.clock < 0.62
	var night: bool = e.is_night()
	var wx: String = str(e.wild.wx)
	var wet: bool = wx in ["rain", "storm", "fog"]
	var snowy: bool = float(t.snow_at(hp)) > 0.4
	var fwd: Vector2 = world.forward2()
	var hero_v: float = (e.hero.v as Vector2).length()
	for a in _amb:
		var n: Node3D = a.n
		a.t = float(a.t) + delta
		match str(a.kind):
			"eagle":
				var want: bool = day and not wet
				if not want:
					n.visible = false
					continue
				if not n.visible or (a.c as Vector3).distance_to(h3) > 140.0:
					a.c = h3 + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
					n.visible = true
				a.c = (a.c as Vector3).lerp(h3, delta * 0.02)
				var ang: float = float(a.t) * (12.0 / float(a.r))
				var pos: Vector3 = (a.c as Vector3) + Vector3(cos(ang), 0, sin(ang)) * float(a.r)
				pos.y = world.ground_y(hp) + 28.0 + float(a.r) * 0.2
				n.position = pos
				n.rotation = Vector3(0, -ang, -0.35)
				_flap(n, 0.1 + (0.6 * sin(float(a.t) * 9.0) if fposmod(float(a.t), 9.0) < 1.4 else 0.0))
			"bird":
				if not day or wx == "storm":
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 90.0:
					# Down on the ground a little way ahead.
					var p2: Vector2 = hp + fwd * randf_range(1500.0, 3000.0) + fwd.orthogonal() * randf_range(-1200.0, 1200.0)
					if float(t.water_at(p2)) > 0.1:
						continue
					a.p = world.to3(p2, 0.05)
					a.state = 1
					a.v = Vector3.ZERO
					n.visible = true
				if int(a.state) == 1:
					n.position = a.p
					_flap(n, 0.0)
					n.rotation = Vector3(0.25 * sin(float(a.t) * 4.0), float(a.t) * 0.3, 0)
					if (a.p as Vector3).distance_to(h3) < 9.0:
						a.state = 2
						var away: Vector3 = ((a.p as Vector3) - h3).normalized()
						a.v = Vector3(away.x, 0.6, away.z).normalized() * 9.0
				elif int(a.state) == 2:
					a.p = (a.p as Vector3) + (a.v as Vector3) * delta
					a.v = (a.v as Vector3) + Vector3(0, 1.0, 0) * delta
					n.position = a.p
					n.rotation = Vector3(-0.3, atan2((a.v as Vector3).x, (a.v as Vector3).z), 0)
					_flap(n, sin(float(a.t) * 30.0) * 0.9)
					if (a.p as Vector3).y > world.ground_y(hp) + 30.0:
						a.state = 0
			"squirrel":
				if not day or snowy:
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 70.0:
					var p3: Vector2 = hp + fwd * randf_range(1200.0, 2600.0) + fwd.orthogonal() * randf_range(-1400.0, 1400.0)
					if float(t.forest_at(p3)) < 0.3 or float(t.water_at(p3)) > 0.05:
						continue
					a.p = world.to3(p3)
					a.state = 1
					n.visible = true
				if int(a.state) == 1:
					# Nibbling, then a little scamper.
					if fposmod(float(a.t), 3.0) < 0.6:
						var dir := Vector2.from_angle(float(a.t) * 1.7)
						var np: Vector2 = Vector2((a.p as Vector3).x, (a.p as Vector3).z) / world.S + dir * 160.0 * delta
						a.p = world.to3(np)
						n.rotation.y = atan2(dir.x, dir.y)
					n.position = a.p
					if (a.p as Vector3).distance_to(h3) < 10.0:
						a.state = 2
				elif int(a.state) == 2:
					# Up a tree and gone.
					var away2: Vector3 = ((a.p as Vector3) - h3)
					away2.y = 0.0
					a.p = (a.p as Vector3) + away2.normalized() * 7.0 * delta + Vector3(0, 2.5 * delta, 0)
					n.position = a.p
					n.rotation = Vector3(-1.2, atan2(away2.x, away2.z), 0)
					if (a.p as Vector3).y > world.ground_y(hp) + 6.0:
						a.state = 0
						n.visible = false
			"butterfly":
				if not day or wet or snowy or wx == "cloudy":
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 40.0:
					# Put down a little way ahead: two in three rest on a flower, the rest drift about.
					var bp2: Vector2 = hp + fwd * randf_range(300.0, 2600.0) + fwd.orthogonal() * randf_range(-1300.0, 1300.0)
					if float(t.water_at(bp2)) > 0.05:
						continue
					a.p = world.to3(bp2, 0.2)
					a.state = 1 if randf() < 0.66 else 4
					a.seed = randf() * 10.0
					a.chased = false
					n.visible = true
				_bug_scare(a, h3, hero_v, delta, 6.0)
				match int(a.state):
					1:   # on a flower, wings slowly opening and closing
						n.position = a.p
						n.rotation = Vector3(0, float(a.seed), 0)
						_flap(n, 0.2 + 0.9 * absf(sin(float(a.t) * 1.3 + float(a.seed))))
					4:   # drifting lazily low over the grass
						var bp: Vector3 = a.p
						bp += Vector3(sin(float(a.t) * 0.9 + float(a.seed)) * 1.2, 0, cos(float(a.t) * 0.7 + float(a.seed)) * 1.2) * delta
						bp.y = world.ground_y(Vector2(bp.x, bp.z) / world.S) + 0.8 + 0.4 * sin(float(a.t) * 2.3)
						a.p = bp
						n.position = bp
						n.rotation = Vector3(0, float(a.t) * 0.8, 0)
						_flap(n, sin(float(a.t) * 26.0) * 1.1)
					2:   # flitting round its flower, quick and jerky
						n.position = a.p
						n.rotation = Vector3(0, float(a.t) * 4.0, 0.3 * sin(float(a.t) * 11.0))
						_flap(n, sin(float(a.t) * 34.0) * 1.2)
					3:   # off and away
						n.position = a.p
						n.rotation = Vector3(-0.4, atan2((a.v as Vector3).x, (a.v as Vector3).z), 0)
						_flap(n, sin(float(a.t) * 40.0) * 1.2)
			"dragonfly":
				# By day over water (lakes, rivers, the bog), darting and hovering; not in rain or on snow.
				if not day or wet or snowy:
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 40.0:
					var wq: Vector2 = _water_near(hp, t)
					if wq == Vector2.INF:
						n.visible = false
						continue
					a.home = Vector3(world.to3(wq).x, world.water_y(wq) + 0.7, world.to3(wq).z)
					a.p = a.home
					a.to = a.home
					a.state = 4
					a.seed = randf() * 10.0
					n.visible = true
				_bug_scare(a, h3, hero_v, delta, 5.0)
				if int(a.state) == 4:
					# Hover, then a quick dart to a new spot near home.
					if fposmod(float(a.t) + float(a.seed), 1.4) < delta * 1.5:
						a.to = (a.home as Vector3) + Vector3(randf_range(-2.5, 2.5), randf_range(-0.3, 0.4), randf_range(-2.5, 2.5))
					var old: Vector3 = a.p
					a.p = old.lerp(a.to, clampf(delta * 7.0, 0.0, 1.0))
					var mv: Vector3 = (a.p as Vector3) - old
					if mv.length() > 0.002:
						n.rotation.y = atan2(mv.x, mv.z)
				elif int(a.state) == 3:
					n.rotation.y = atan2((a.v as Vector3).x, (a.v as Vector3).z)
				n.position = a.p
				_flap(n, sin(float(a.t) * 55.0) * 0.35)
			"bee":
				# By day in meadows (not deep forest, not snow, not wet): buzzing round a flower.
				if not day or wet or snowy or wx == "cloudy":
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 35.0:
					var bq: Vector2 = hp + fwd * randf_range(250.0, 1800.0) + fwd.orthogonal() * randf_range(-1100.0, 1100.0)
					if float(t.water_at(bq)) > 0.05 or float(t.forest_at(bq)) > 0.5:
						continue
					a.home = world.to3(bq, 0.35)
					a.p = a.home
					a.state = 4
					a.seed = randf() * 10.0
					n.visible = true
				_bug_scare(a, h3, hero_v, delta, 4.0)
				if int(a.state) == 4:
					var kb: float = float(a.t) * 3.1 + float(a.seed)
					a.p = (a.home as Vector3) + Vector3(sin(kb) * 0.6 + sin(kb * 2.7) * 0.15, 0.15 + 0.2 * sin(kb * 1.9), cos(kb * 1.3) * 0.6)
					n.rotation.y = kb + PI * 0.5
				elif int(a.state) == 3:
					n.rotation.y = atan2((a.v as Vector3).x, (a.v as Vector3).z)
				n.position = a.p
				_flap(n, sin(float(a.t) * 70.0) * 0.6)
			"moth":
				# At night: round the lit windows and the campfire when one is near, else fluttering over the grass.
				if not night or wx in ["rain", "storm"] or snowy:
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 40.0:
					var lamp := Vector2.INF
					for lp in _lamps:
						if (lp as Vector2).distance_to(hp) < 2400.0:
							lamp = lp
							break
					if lamp != Vector2.INF:
						a.home = world.to3(lamp + Vector2(randf_range(-260.0, 260.0), randf_range(-260.0, 260.0)), 2.6)
					else:
						var mq: Vector2 = hp + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 1800.0
						a.home = world.to3(mq, 1.0)
					a.p = a.home
					a.state = 4
					a.seed = randf() * 10.0
					n.visible = true
				_bug_scare(a, h3, hero_v, delta, 4.0)
				if int(a.state) == 4:
					var km: float = float(a.t) * 2.2 + float(a.seed)
					a.p = (a.home as Vector3) + Vector3(cos(km) * 0.8 + sin(km * 3.3) * 0.3, 0.4 * sin(km * 2.1), sin(km) * 0.8 + cos(km * 2.9) * 0.3)
					n.rotation.y = -km
				elif int(a.state) == 3:
					n.rotation.y = atan2((a.v as Vector3).x, (a.v as Vector3).z)
				n.position = a.p
				_flap(n, sin(float(a.t) * 30.0) * 1.0)
			"firefly":
				# Out from dusk to the end of the night, not in rain, storms or on snow.
				if not (e.clock > 0.6 and e.clock < 0.97) or wx in ["rain", "storm"] or snowy:
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0 or (n.position as Vector3).distance_to(h3) > 35.0:
					var fp: Vector2 = hp + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 2400.0
					if float(t.water_at(fp)) > 0.05:
						continue
					a.p = world.to3(fp, randf_range(0.1, 0.3))
					a.state = 1 if randf() < 0.4 else 4
					a.seed = randf() * 10.0
					a.home = a.p
					n.visible = true
				_bug_scare(a, h3, hero_v, delta, 5.0)
				var fly: Vector3 = a.p
				if int(a.state) == 4:
					var hm2: Vector3 = a.home
					var k2: float = float(a.t) * 0.45 + float(a.seed)
					fly = hm2 + Vector3(sin(k2) * 2.5, 0.6 + 0.9 * (0.5 + 0.5 * sin(k2 * 1.3)), cos(k2 * 0.8) * 2.5)
					a.p = fly
				n.position = fly
				# The blink: a slow glow, dark for a while, brighter and faster when scared.
				var g: Node3D = n.get_node("Glow")
				var ph: float = fposmod(float(a.t) * (0.45 if int(a.state) == 1 or int(a.state) == 4 else 1.4) + float(a.seed), 1.0)
				var lit: float = clampf(sin(ph * PI / 0.35), 0.0, 1.0) if ph < 0.35 else 0.0
				var big: float = 0.05 + lit * (1.0 if int(a.state) != 1 else 0.7)
				if wx == "fog":
					big *= 1.4
				g.scale = Vector3.ONE * big
			"duck":
				if night or wx == "storm" or snowy:
					n.visible = false
					a.state = 0
					continue
				if int(a.state) == 0:
					var best: Dictionary = {}
					for lk in t.lakes:
						if (lk.c as Vector2).distance_to(hp) < 5000.0:
							best = lk
					if best.is_empty():
						n.visible = false
						continue
					var p4: Vector2 = (best.c as Vector2) + Vector2(randf_range(-0.45, 0.45) * (best.r as Vector2).x, randf_range(-0.45, 0.45) * (best.r as Vector2).y)
					if float(t.water_at(p4)) < 0.5:
						continue
					a.p = Vector3(world.to3(p4).x, world.water_y(p4) + 0.05, world.to3(p4).z)
					a.state = 1
					n.visible = true
				if int(a.state) == 1:
					var dp := Vector3(sin(float(a.t) * 0.2 + float(_amb.find(a))) * 0.3, 0, cos(float(a.t) * 0.17) * 0.3) * delta
					var q: Vector3 = (a.p as Vector3) + dp
					if float(t.water_at(Vector2(q.x, q.z) / world.S)) > 0.5:
						a.p = q
					n.position = a.p
					n.rotation = Vector3(0, atan2(dp.x, dp.z), 0)
					_flap(n, -0.1)
					if (a.p as Vector3).distance_to(h3) < 12.0:
						a.state = 2
						var aw: Vector3 = ((a.p as Vector3) - h3).normalized()
						a.v = Vector3(aw.x, 0.5, aw.z).normalized() * 10.0
				elif int(a.state) == 2:
					a.p = (a.p as Vector3) + (a.v as Vector3) * delta
					n.position = a.p
					_flap(n, sin(float(a.t) * 28.0) * 0.9)
					if (a.p as Vector3).distance_to(h3) > 80.0:
						a.state = 0
			"bat":
				if not night or wet:
					n.visible = false
					continue
				n.visible = true
				var r: float = 5.0 + 3.0 * sin(float(a.t) * 0.37)
				var an: float = float(a.t) * 1.9 + float(_amb.find(a)) * 1.6
				var bt: Vector3 = h3 + Vector3(cos(an) * r + sin(float(a.t) * 5.1) * 0.8, 4.0 + sin(float(a.t) * 3.3) * 1.2, sin(an) * r)
				n.position = bt
				n.rotation.y = -an
				_flap(n, sin(float(a.t) * 40.0) * 1.0)

# ---------- weather ----------

func _make_rain() -> void:
	if _rain != null:
		return
	_rain = CPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 0.9
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(18, 1, 18)
	_rain.direction = Vector3(0, -1, 0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 22.0
	_rain.initial_velocity_max = 26.0
	_rain.gravity = Vector3(0, -10, 0)
	_rain.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.7)
	_rain.mesh = q
	_rain_mat = StandardMaterial3D.new()
	_rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_rain_mat.albedo_color = Color(0.8, 0.86, 0.95, 0.38)
	_rain.material_override = _rain_mat
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)

## Over the sky the day's clock set (world._apply_sky keeps it in world.sky_v): cloud, darker light, fog closing
## in; rain streaks round the camera; lightning.
func _weather(delta: float) -> void:
	var e = game.engine
	var wx: String = str(e.wild.wx)
	var fall: String = str(e.weather)
	var want_cl: float = {"cloudy": 0.55, "fog": 0.5, "rain": 0.85, "storm": 1.0}.get(wx, 0.0)
	var want_dark: float = {"cloudy": 0.2, "fog": 0.25, "rain": 0.4, "storm": 0.58}.get(wx, 0.0)
	var want_fog: float = {"fog": 1.0, "rain": 0.45, "storm": 0.6, "cloudy": 0.1}.get(wx, 0.0)
	if fall == "blizzard":
		want_fog = 0.8
	var k: float = minf(1.0, delta * 0.25)
	_wxv.cl = lerpf(float(_wxv.cl), want_cl, k)
	_wxv.dark = lerpf(float(_wxv.dark), want_dark, k)
	_wxv.fog = lerpf(float(_wxv.fog), want_fog, k)
	var v: Dictionary = world.sky_v
	if not v.is_empty():
		# world.sky_mat.set_shader_parameter("cloud_amt", ...) / "top_color" / "horizon_color", every frame (before
		# 2026-12-22): each set made the engine work the sky's light out again, changed or not. world.sky_set only
		# passes a value on when it differs from the last one.
		var grey := Color(0.5, 0.53, 0.58)
		var top_c: Color = (v.top as Color).lerp(grey * (0.6 if world.is_dark() else 1.0), float(_wxv.cl) * 0.8)
		var hor_c: Color = (v.hor as Color).lerp(Color(0.72, 0.75, 0.78) * (0.4 if world.is_dark() else 1.0), float(_wxv.cl) * 0.7)
		if world.has_method("sky_set"):
			world.sky_set("cloud_amt", lerpf(float(v.cl), 1.0, float(_wxv.cl)))
			world.sky_set("top_color", top_c)
			world.sky_set("horizon_color", hor_c)
		else:
			world.sky_mat.set_shader_parameter("cloud_amt", lerpf(float(v.cl), 1.0, float(_wxv.cl)))
			world.sky_mat.set_shader_parameter("top_color", top_c)
			world.sky_mat.set_shader_parameter("horizon_color", hor_c)
		# From the world's haze (view distance + height, 2026-12-16; was the sky's own numbers, which undid both).
		# High on the mountain the wolf stands above the fog.
		var wf: float = float(_wxv.fog) * (1.0 - world.high()) if world.has_method("high") else float(_wxv.fog)
		var fb: float = float(world.get("fog_b")) if world.get("fog_b") != null else float(v.fog0)
		var fe: float = float(world.get("fog_e")) if world.get("fog_e") != null else float(v.fog1)
		# (2026-12-22: each of these only when it has changed)
		var f0: float = lerpf(fb, 4.0, wf)
		var f1: float = lerpf(fe, 42.0, wf)
		if absf(world.env.fog_depth_begin - f0) > 0.05:
			world.env.fog_depth_begin = f0
		if absf(world.env.fog_depth_end - f1) > 0.05:
			world.env.fog_depth_end = f1
		var fcol: Color = (v.fog as Color).lerp(Color(0.72, 0.75, 0.78) * (0.35 if world.is_dark() else 1.0), float(_wxv.fog) * 0.8)
		if not world.env.fog_light_color.is_equal_approx(fcol):
			world.env.fog_light_color = fcol
		var fl: float = float(e.wild.flash)
		var le: float = float(v.energy) * (1.0 - float(_wxv.dark)) + fl * 1.8
		if absf(world.sun.light_energy - le) > 0.002:
			world.sun.light_energy = le
		var ae: float = float(v.amb) * (1.0 - float(_wxv.dark) * 0.4) + fl * 1.5
		if absf(world.env.ambient_light_energy - ae) > 0.002:
			world.env.ambient_light_energy = ae
	var raining: bool = fall in ["rain", "storm"]
	if _rain != null:
		_rain.emitting = raining
		if raining:
			var amt: int = 1300 if fall == "storm" else 800
			if _rain.amount != amt:
				_rain.amount = amt   # setting it restarts the particles: only when it changes
			var c: Vector3 = world.cam.global_position
			_rain.global_position = c + Vector3(0, 9, 0) + (world.cam.global_basis.z * -8.0)
			var wv: Vector2 = e.wild.wind * float(e.wild.wind_k) * 9.0
			_rain.direction = Vector3(wv.x * 0.1, -1, wv.y * 0.1).normalized()
			_rain.gravity = Vector3(wv.x, -10, wv.y)
