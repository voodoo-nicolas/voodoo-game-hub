extends Node3D

## Stonewater's encounters and den hollows in 3D (2026-12-16, third round; owner: "fix what's missing").
## - Encounters: each of the 30 is a little scene at its spot (the animals and things its story card tells of),
##   built only while the wolf is near. Until it is met the animals stay there (grazing, perched, circling);
##   once it is met they walk or fly off and are gone, and the things stay where they lie.
## - Hollows (engine.hollows): the home den, the old dens and the big land's hidden caves are chambers in a rock
##   mound with one mouth. Step inside and the roof lifts off so you see the room: earth floor, a warm glow, and
##   what the den holds (the home den's things lie inside already, see wolf_pack_wild3d.gd).
## Everything here is made in code or from the game's own model library; nothing new to credit.

var world
var game
var w3                             # wolf_pack_wild3d.gd (made-here animals, mat(), piece())
var root: Node3D
var scenes := {}                   # place id -> {node, cast: [{n, kind, at (px), yaw, mobile}], gone, leave_t}
var mounds := {}                   # hollow id -> {node, lid, light}
var _t := 0.0
var _check_t := 0.0

const S := 1.0 / 64.0              # metres per world px (as wolf_pack_world.gd)
const BUILD_M := 40.0              # build a scene this many metres beyond the view distance
const LEAVE_S := 7.0               # a met encounter's animals walk off for this long, then they are gone
const GREY := ["8a8a86", "c8c4ba"]

## The cast of each encounter (same order as Places.ENCOUNTERS): [kind, dx m, dz m, yaw, size].
const CAST := [
	[["wolf_lie", 0, 0, 0.6, 2.1]],                                                     # The Lone Elder
	[["fawn", 0, 0, 1.2, 1.1]],                                                         # A Fawn Alone
	[["raven", 0, 0, 0.0, 1.0], ["stump", 2.2, -1.0, 0.0, 0.9]],                        # The Raven's Gift
	[["fox", 0, 0, 2.0, 1.0], ["snare", 0.5, 0.2, 0.0, 1.0]],                           # The Snared Fox
	[["eagle", 0, 0, 0.4, 1.0], ["hare_dead", 0.8, 0.2, 0.0, 1.0], ["rock", 0, -0.4, 0.0, 1.1]],   # The Eagle's Kill
	[["grizzly", 0, 0, 2.6, 1.1]],                                                      # The Hermit Bear
	[["wolf", 0, 0, 0.3, 0.8]],                                                         # The Lost Pup
	[["ice", 0, 0, 0.0, 1.0]],                                                          # The Singing Ice
	[["trap", 0, 0, 0.0, 1.0], ["bones", 0.8, 0.5, 0.0, 0.8]],                          # The Old Trap
	[["stag", -1.5, 0, PI * 0.5, 2.3], ["stag", 1.5, 0, -PI * 0.5, 2.3]],               # Two Stags Fighting
	[["hare_white", 0, 0, 0.9, 1.0]],                                                   # The White Hare
	[["badger", 0, 0, 1.7, 1.0], ["mound", -0.9, -0.6, 0.0, 1.0]],                      # The Badger's Warning
	[["cart", 0, 0, 0.5, 1.0]],                                                         # The Drowned Cart
	[["dead_oak", 0, 0, 0.0, 1.0], ["bees", 0, 0, 0.0, 1.0]],                           # The Storm Oak
	[["stone_ring", 0, 0, 0.0, 1.0]],                                                   # The Howling Stones
	[["husky", 0, 0, 2.4, 1.25]],                                                       # The Runaway Dog
	[["fish", 0, 0, 0.0, 1.0]],                                                         # The Salmon Leap
	[["dead_tree", 0, 0, 0.0, 1.0], ["moths", 0, 0, 0.0, 1.0]],                         # The Moth Cloud
	[["calf", 0, 0, 1.0, 1.3]],                                                         # The Lost Calf
	[["bones_curled", 0, 0, 0.0, 1.0]],                                                 # The Sleeping Bones
	[["smoke", 0, 0, 0.0, 1.0]],                                                        # The Smell of Smoke
	[["grouse", -0.8, 0, 0.0, 1.0], ["grouse", 0.7, 0.5, 2.0, 1.0], ["grouse", 0.2, -0.8, 4.0, 1.0]],   # The Grouse Dance
	[["hawk", 0, 0, 0.0, 1.0], ["snake", 0.9, 0.3, 0.0, 1.0], ["rock", 0, -0.5, 0.0, 1.3]],   # The Hawk and the Snake
	[["cub", -0.6, 0, 0.5, 1.0], ["cub", 0.6, 0.3, 2.5, 1.0], ["black", 0, -4.0, 0.0, 1.0], ["berries", 0, 0.8, 0.0, 1.0]],   # The Bear Cubs
	[["bell", 0, 0, 0.0, 1.0]],                                                         # The Shepherd's Bell
	[["aurora", 0, 0, 0.0, 1.0]],                                                       # The Northern Lights
	[["otter", -0.6, 0, 0.3, 1.0], ["otter", 0.7, 0.4, 2.2, 1.0]],                      # The Otter Slide
	[["deer_lie", -1.6, 0, 0.0, 1.9], ["deer_lie", 1.6, 0.4, 2.1, 1.9], ["deer_lie", 0, 1.8, 4.2, 1.9], ["fawn_lie", 0, 0.1, 1.0, 1.0]],   # The Resting Herd
	[["tusk", 0, 0, 0.4, 1.0]],                                                         # The Melting Bank
	[["paw_stones", 0, 0, 0.0, 1.0]],                                                   # The Worn Stones
]
## Kinds that walk or fly off once the encounter is met.
const MOBILE := ["wolf", "wolf_lie", "fawn", "fawn_lie", "raven", "fox", "eagle", "grizzly", "stag", "hare_white", "badger",
	"husky", "calf", "grouse", "hawk", "cub", "black", "otter", "deer_lie", "moths", "bees", "fish", "snake"]

func setup(w) -> void:
	world = w
	game = w.game
	w3 = w.wild3d

func rebuild(_t) -> void:
	if is_instance_valid(root):
		root.queue_free()
	root = Node3D.new()
	add_child(root)
	scenes.clear()
	mounds.clear()
	_check_t = 0.0

func sync(delta: float) -> void:
	var e = game.engine
	if e == null or not is_instance_valid(root):
		return
	_t += delta
	_check_t -= delta
	var hp: Vector2 = e.hero.p
	if _check_t <= 0.0:
		_check_t = 0.5
		var near_px: float = (float(world.vis_far) + BUILD_M) / S
		for pl in e.places:
			if str(pl.kind) != "encounter":
				continue
			var d: float = (pl.p as Vector2).distance_to(hp)
			var id := str(pl.id)
			if d < near_px and not scenes.has(id):
				_build_scene(pl)
			elif d > near_px * 1.4 and scenes.has(id):
				(scenes[id].node as Node3D).queue_free()
				scenes.erase(id)
		for h in e.hollows:
			var dh: float = (h.c as Vector2).distance_to(hp)
			var hid := str(h.id)
			if dh < near_px and not mounds.has(hid):
				_build_mound(h)
			elif dh > near_px * 1.4 and mounds.has(hid):
				(mounds[hid].node as Node3D).queue_free()
				mounds.erase(hid)
	for id in scenes:
		_tick_scene(scenes[id], delta, hp)
	# Inside a hollow the roof lifts off; its glow is brighter at night.
	var inside: Dictionary = e.hollow_at(hp)
	var dark: bool = world.is_dark()
	for hid in mounds:
		var m: Dictionary = mounds[hid]
		var lid: Node3D = m.lid
		var want: float = 0.0 if (not inside.is_empty() and str(inside.id) == hid) else 1.0
		var k: float = move_toward(float(m.get("k", 1.0)), want, delta * 3.0)
		m["k"] = k
		lid.visible = k > 0.02
		lid.scale = Vector3(1.0, maxf(0.05, k), 1.0)
		(m.light as OmniLight3D).light_energy = (1.2 if dark else 0.45) * (1.25 - 0.25 * k)

# ---------- encounters ----------

func _build_scene(pl: Dictionary) -> void:
	var n: int = int(pl.get("n", -1))
	if n < 0 or n >= CAST.size():
		return
	var node := Node3D.new()
	root.add_child(node)
	var sc := {"node": node, "cast": [], "gone": bool(pl.found), "leave_t": 0.0, "id": str(pl.id), "p": pl.p}
	var c: Vector2 = pl.p
	for ent in CAST[n]:
		var kind: String = ent[0]
		var at: Vector2 = c + Vector2(float(ent[1]), float(ent[2])) / S
		var mobile: bool = kind in MOBILE
		if mobile and bool(pl.found):
			continue   # met already: only the things are still there
		var b: Node3D = _make(kind, float(ent[4]), at)
		if b == null:
			continue
		if b.get_parent() != null:
			b.get_parent().remove_child(b)
		node.add_child(b)
		b.position = world.to3(at)
		b.rotation.y = float(ent[3])
		sc.cast.append({"n": b, "kind": kind, "at": at, "yaw": float(ent[3]), "mobile": mobile, "home": at})
	scenes[str(pl.id)] = sc

func _tick_scene(sc: Dictionary, delta: float, hp: Vector2) -> void:
	var e = game.engine
	var met := false
	for pl in e.places:
		if str(pl.id) == str(sc.id):
			met = bool(pl.found)
			break
	if met and not bool(sc.gone):
		sc.leave_t = float(sc.leave_t) + delta
		if float(sc.leave_t) > LEAVE_S:
			sc.gone = true
	var i := 0
	for a in sc.cast:
		var b: Node3D = a.n
		if not is_instance_valid(b):
			continue
		i += 1
		var kind: String = a.kind
		if bool(a.mobile) and bool(sc.gone):
			b.visible = false
			continue
		var leaving: bool = bool(a.mobile) and met
		var at: Vector2 = a.at
		var v := Vector2.ZERO
		var face: Vector2 = Vector2.from_angle(PI * 0.5 - float(a.yaw))
		if leaving:
			var away: Vector2 = (at - hp)
			if away.length() < 1.0:
				away = Vector2.RIGHT
			v = away.normalized() * (260.0 if kind in ["fox", "hare_white", "grouse", "otter"] else 150.0)
			at = e.terrain.dry_spot(at + v * delta) if kind != "fish" else at
			a.at = at
			face = v
		_pose(b, kind, at, v, face, delta, i, leaving, float(sc.leave_t))

func _pose(b: Node3D, kind: String, at: Vector2, v: Vector2, face: Vector2, delta: float, i: int, leaving: bool, lt: float) -> void:
	match kind:
		"wolf", "wolf_lie", "fox", "fawn", "fawn_lie", "stag", "husky", "calf", "deer_lie":
			var act := ""
			if not leaving:
				act = "graze" if kind in ["fawn", "calf"] else ("sneak" if kind == "wolf_lie" else "")
			world._animate(b, at, v, face, act, delta)
			if kind in ["wolf_lie", "deer_lie", "fawn_lie"] and not leaving:
				b.position.y -= 0.35   # lying down
			if kind == "stag" and not leaving:
				# Two stags lock antlers: they shove, part and lock again.
				b.position += Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) * (0.25 * sin(_t * 3.1))
		"grizzly", "black", "cub", "badger", "otter":
			b.position = world.to3(at)
			if v.length() > 1.0:
				b.rotation.y = lerp_angle(b.rotation.y, atan2(v.x, v.y), minf(1.0, delta * 6.0))
			w3.swing(b, v.length(), delta)
			if kind == "cub" and not leaving:
				b.position.y += absf(sin(_t * 4.0 + i)) * 0.15   # tumbling
				b.rotation.z = sin(_t * 2.0 + i) * 0.4
			if kind == "otter" and not leaving:
				b.position += Vector3(sin(_t * 0.9 + i) * 0.6, 0, cos(_t * 0.7 + i) * 0.4)
		"raven", "eagle", "hawk":
			var up: float = 0.0
			if leaving:
				up = lt * 4.0
				w3._flap(b, sin(_t * 18.0) * 0.8)
			else:
				w3._flap(b, 0.15 + 0.1 * sin(_t * 1.3 + i) if fposmod(_t + i, 4.0) > 0.5 else sin(_t * 20.0) * 0.6)
			b.position = world.to3(at, 0.25 + up)
			if leaving and v.length() > 1.0:
				b.rotation.y = atan2(v.x, v.y)
		"hare_white", "grouse":
			b.position = world.to3(at)
			if v.length() > 1.0:
				b.rotation.y = atan2(v.x, v.y)
				b.position.y += absf(sin(_t * 12.0)) * 0.3
			elif kind == "grouse":
				# The dance: puff up, drum, turn about.
				b.rotation.y += delta * (1.5 if fposmod(_t + i, 3.0) < 1.0 else 0.0)
				b.scale = Vector3.ONE * (1.0 + 0.15 * maxf(0.0, sin(_t * 5.0 + i)))
		"moths", "bees":
			b.position = world.to3(at, 0.0 if not leaving else lt * 1.5)
			for k in b.get_child_count():
				var m: Node3D = b.get_child(k)
				var a: float = _t * (1.6 if kind == "moths" else 3.2) + k * 1.7
				var r: float = (1.4 if kind == "moths" else 0.8) + 0.4 * sin(_t * 0.7 + k)
				m.position = Vector3(cos(a) * r, (2.2 if kind == "moths" else 1.4) + 0.5 * sin(_t * 2.0 + k), sin(a) * r)
				m.rotation.y = -a
				w3._flap(m, sin(_t * (14.0 if kind == "moths" else 40.0) + k) * 0.7)
		"fish":
			b.position = world.to3(at)
			for k in b.get_child_count():
				var f: Node3D = b.get_child(k)
				var ph: float = fposmod(_t * 0.55 + k * 0.37, 1.0)
				f.visible = ph < 0.35
				var q: float = ph / 0.35
				f.position = Vector3(-1.2 + 2.4 * q + k * 0.5 - 0.5, 0.2 + sin(q * PI) * 1.4, k * 0.6 - 0.6)
				f.rotation.z = lerpf(0.8, -0.8, q)
		"snake":
			b.position = world.to3(at, 0.02)
			for k in b.get_child_count():
				(b.get_child(k) as Node3D).position.x = sin(_t * 3.0 + k * 0.9) * 0.12
		"smoke":
			var pf: Node3D = b.get_node_or_null("Puffs")
			for k in (pf.get_child_count() if pf else 0):
				var s: MeshInstance3D = pf.get_child(k)
				var ph2: float = fposmod(_t * 0.18 + k * 0.2, 1.0)
				s.position = Vector3(sin(k * 2.3) * 0.6 + ph2 * 1.5, 0.4 + ph2 * 7.0, cos(k * 1.7) * 0.6)
				s.scale = Vector3.ONE * (0.6 + ph2 * 2.4)
				s.transparency = clampf(0.35 + ph2 * 0.65, 0.0, 1.0)
		"aurora":
			for k in b.get_child_count():
				var q2: Node3D = b.get_child(k)
				q2.position.x = sin(_t * 0.25 + k * 1.3) * 6.0 + (k - 2) * 9.0
				q2.scale.y = 1.0 + 0.3 * sin(_t * 0.6 + k)
			b.visible = world.is_dark() or game.engine.terrain.snow_at(at) > 0.3

## One cast member. Library animals come from world._beast, made-here ones from wild3d.
func _make(kind: String, size: float, at: Vector2) -> Node3D:
	var snowy: bool = float(game.engine.terrain.snow_at(at)) > 0.4
	match kind:
		"wolf", "wolf_lie":
			var b: Node3D = world._beast("Wolf", size * 1.5 if kind == "wolf" else size)   # the lost pup 1.2 m, the elder 2.1 m
			world._coat(b, GREY)
			return b
		"fox":
			return world._beast("Fox", 1.0 * size)
		"fawn", "fawn_lie":
			return world._beast("Deer", 1.1 * size)
		"deer_lie":
			return world._beast("Deer", size)
		"stag":
			return world._beast("Stag", size)
		"husky":
			return world._beast("Husky", size)
		"calf":
			var cf: Node3D = world._beast("Bull", size)
			world._coat(cf, ["7a5a3a", "a88a62"])
			return cf
		"grizzly", "black":
			return w3.make(kind)
		"cub":
			var cb: Node3D = w3.make("black")
			cb.scale = Vector3.ONE * 0.42
			return cb
		"badger", "otter":
			return w3.make(kind)
		"raven":
			return w3._bird("16161a", "24242c", 0.55)
		"eagle":
			return w3._bird("4a3424", "ece6d8", 0.95)
		"hawk":
			return w3._bird("6a4a30", "d0b890", 0.7)
		"hare_white":
			return world._rabbit(true)
		"grouse":
			return world._grouse()
		"moths", "bees":
			var g := Node3D.new()
			for k in (12 if kind == "moths" else 8):
				var m: Node3D = w3._moth() if kind == "moths" else w3._bee()
				if m.get_parent():
					m.get_parent().remove_child(m)
				g.add_child(m)
			return g
	# Things (they stay).
	var n := Node3D.new()
	match kind:
		"stump":
			_lib(n, "TreeStump_Snow" if snowy else "TreeStump_Moss", 0.9 * size, 0.0, 0.0)
		"rock":
			_lib(n, "Rock_Snow_1" if snowy else "Rock_Moss_1", 0.9 * size, 0.0)
		"dead_oak", "dead_tree":
			_lib(n, "CommonTree_Dead_Snow_1" if snowy else ("CommonTree_Dead_2" if kind == "dead_oak" else "BirchTree_Dead_1"), 7.0, 0.3)
			if kind == "dead_oak":
				w3.piece(n, w3._box, Vector3(0, 2.5, 0.2), Vector3(0.12, 3.5, 0.5), w3.mat("1a1410"))   # the lightning split
		"snare":
			w3.piece(n, w3._cyl, Vector3(0, 0.3, 0), Vector3(0.03, 0.6, 0.03), w3.mat("6a5a48"))
			w3.piece(n, w3._cyl, Vector3(0.2, 0.15, 0), Vector3(0.008, 0.5, 0.008), w3.mat("9aa0a6"), Vector3(0, 0, 1.2))
		"hare_dead":
			var hb: Node3D = world._rabbit(false)
			if hb.get_parent():
				hb.get_parent().remove_child(hb)
			n.add_child(hb)
			hb.rotation.z = PI * 0.5
			hb.position = Vector3(0, 0.1, 0)
		"ice":
			w3.piece(n, w3._box, Vector3(0, 0.05, 0), Vector3(5.0, 0.1, 2.2), w3.mat("d8eef8", 0.15))
			for k in 4:
				w3.piece(n, w3._box, Vector3(-1.8 + k * 1.2, 0.12, sin(k) * 0.5), Vector3(0.9, 0.04, 0.5), w3.mat("f4fbff", 0.3), Vector3(0, k * 0.7, 0.1))
		"trap":
			w3.piece(n, w3._cyl, Vector3(0, 0.05, 0), Vector3(0.7, 0.06, 0.7), w3.mat("5a3a22"))
			for sx in [-1.0, 1.0]:
				w3.piece(n, w3._box, Vector3(sx * 0.18, 0.12, 0), Vector3(0.06, 0.18, 0.6), w3.mat("6a4028"), Vector3(0, 0, sx * 0.5))
			w3.piece(n, w3._cyl, Vector3(0.1, 0.1, 0.1), Vector3(0.05, 0.25, 0.05), w3.mat("ece6d8"), Vector3(PI * 0.5, 0.4, 0))
		"bones", "bones_curled":
			var cnt: int = 5 if kind == "bones" else 11
			for k in cnt:
				var a: float = float(k) / float(cnt) * (TAU * 0.8 if kind == "bones_curled" else TAU)
				var r: float = 0.4 if kind == "bones" else 0.55 + 0.05 * k
				w3.piece(n, w3._cyl, Vector3(cos(a) * r, 0.05, sin(a) * r) * size, Vector3(0.05, 0.35, 0.05) * size, w3.mat("ece6d8"), Vector3(PI * 0.5, a, 0))
			if kind == "bones_curled":
				w3.piece(n, w3._sph, Vector3(0.6, 0.1, -0.2), Vector3(0.28, 0.2, 0.4), w3.mat("ece6d8"))   # the skull, nose to the north
		"mound":
			w3.piece(n, w3._sph, Vector3(0, 0, 0), Vector3(2.0, 0.8, 1.6), w3.mat("5a4632"))
			w3.piece(n, w3._sph, Vector3(0, 0.15, 0.7), Vector3(0.6, 0.5, 0.3), w3.mat("14100c"))
		"cart":
			w3.piece(n, w3._box, Vector3(0, 0.45, 0), Vector3(1.4, 0.6, 2.4), w3.mat("6a4a2a"), Vector3(0, 0, 0.5))
			for sz in [-0.7, 0.7]:
				w3.piece(n, w3._cyl, Vector3(-0.3, 0.6, sz), Vector3(1.0, 0.1, 1.0), w3.mat("4a3220"), Vector3(PI * 0.5, 0, 0.5))
			for k in 6:
				w3.piece(n, w3._sph, Vector3(1.0 + k * 0.35, 0.03, sin(k) * 0.4), Vector3(0.3, 0.05, 0.25), w3.mat("d8b860"))
		"stone_ring":
			for k in 7:
				var a2: float = TAU * k / 7.0
				w3.piece(n, w3._box, Vector3(cos(a2) * 3.2, 1.0, sin(a2) * 3.2), Vector3(0.6, 2.2 + 0.6 * (k % 3), 0.45), w3.mat("8a8a84" if not snowy else "c8ccd2"), Vector3(0, -a2, 0.05 * (k % 2)))
		"berries":
			_lib(n, "BushBerries_1", 1.0, 0.0)
		"bell":
			w3.piece(n, w3._cyl, Vector3(0, 0.12, 0), Vector3(0.18, 0.22, 0.18), w3.mat("c8a040", 0.2), Vector3(0.6, 0, 0.3))
			w3.piece(n, w3._box, Vector3(0.2, 0.03, 0.1), Vector3(0.5, 0.02, 0.05), w3.mat("4a3020"))
		"tusk":
			for k in 6:
				var q: float = float(k) / 5.0
				w3.piece(n, w3._cyl, Vector3(q * 1.4, 0.2 + sin(q * 2.4) * 1.2, 0), Vector3(0.28 - q * 0.15, 0.5, 0.28 - q * 0.15), w3.mat("efe6d2"), Vector3(0, 0, -0.9 + q * 1.6))
			w3.piece(n, w3._sph, Vector3(-0.6, 0.0, 0), Vector3(3.0, 0.9, 2.2), w3.mat("e6eef4" if snowy else "6a5a48"))
		"paw_stones":
			for k in 9:
				w3.piece(n, w3._box, Vector3(-4.0 + k * 1.0, 0.04, sin(k * 0.7) * 0.6), Vector3(0.95, 0.08, 0.9), w3.mat("7a7670"), Vector3(0, k * 0.2, 0))
				w3.piece(n, w3._sph, Vector3(-4.0 + k * 1.0, 0.09, sin(k * 0.7) * 0.6 + (0.15 if k % 2 == 0 else -0.15)), Vector3(0.14, 0.02, 0.18), w3.mat("2a2824"))
		"fish":
			for k in 3:
				var f := Node3D.new()
				n.add_child(f)
				w3.piece(f, w3._sph, Vector3.ZERO, Vector3(0.5, 0.16, 0.12), w3.mat("c0c8cc", 0.1))
				w3.piece(f, w3._sph, Vector3(-0.3, 0, 0), Vector3(0.14, 0.18, 0.03), w3.mat("8a6a6a"))
		"snake":
			for k in 7:
				w3.piece(n, w3._sph, Vector3(0, 0.05, -0.45 + k * 0.15), Vector3(0.09, 0.07, 0.18), w3.mat("4a4a2a" if k % 2 == 0 else "6a6a3a"))
		"smoke":
			_lib(n, "campfire_logs", 0.5, 0.0, -0.1)
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.45, 0.45, 0.47, 0.5)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var puffs := Node3D.new()
			puffs.name = "Puffs"
			n.add_child(puffs)
			for k in 5:
				var s2: MeshInstance3D = w3.piece(puffs, w3._sph, Vector3.ZERO, Vector3.ONE, sm)
				s2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"aurora":
			var am := StandardMaterial3D.new()
			am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			am.cull_mode = BaseMaterial3D.CULL_DISABLED
			am.albedo_color = Color(0.3, 1.0, 0.6, 0.16)
			for k in 5:
				var q3 := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(14.0, 26.0)
				q3.mesh = qm
				q3.material_override = am
				q3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				q3.position = Vector3((k - 2) * 9.0, 55.0, -30.0 + k * 3.0)
				q3.rotation.y = 0.3 * (k - 2)
				n.add_child(q3)
			_lib(n, "Rock_Snow_2" if snowy else "Rock_2", 1.6, 0.0)   # the bright ledge below
			return n
		_:
			return null
	return n

## A model from the game's library as a child of n, at its middle (n is placed by the caller).
func _lib(n: Node3D, name: String, hgt: float, yaw: float, dy: float = -0.2) -> void:
	var m: Node3D = world._prop(name, Vector2.ZERO, hgt, yaw, n)
	if m:
		m.position = Vector3(0, dy, 0)

# ---------- den hollows ----------

func _build_mound(h: Dictionary) -> void:
	var e = game.engine
	var c: Vector2 = h.c
	var snowy: bool = float(e.terrain.snow_at(c)) > 0.4
	var node := Node3D.new()
	root.add_child(node)
	var base: Vector3 = world.to3(c)
	node.position = base
	var ri: float = float(h.r_in) * S
	var ro: float = float(h.r_out) * S
	var rm: float = (ri + ro) * 0.5
	var mouth: float = h.mouth
	var mw: float = h.mw
	# The wall: big rocks shoulder to shoulder round the chamber, a gap at the mouth.
	var n_rocks := 10
	for k in n_rocks:
		var a: float = mouth + mw * 0.5 + 0.12 + (TAU - mw - 0.24) * float(k) / float(n_rocks - 1)
		var p: Vector2 = c + Vector2.from_angle(a) * rm / S
		var nm: String = ("Rock_Snow_%d" if snowy else ("Rock_Moss_%d" if str(h.kind) != "cave" else "Rock_%d")) % (1 + k % 3)
		var rk: Node3D = world._prop(nm, p, 2.3 + 0.4 * (k % 2), a, node)
		if rk:
			rk.position = world.to3(p, -0.3) - base
	# The roof: a low turf-topped rock dome that sits down on the wall, with a dark mouth; it lifts off while you are
	# inside (the whole lid hides).
	var lid := Node3D.new()
	node.add_child(lid)
	var rock_m: Material = w3.mat("e6ebf0" if snowy else ("7a7266" if str(h.kind) != "cave" else "6a6c72"))
	w3.piece(lid, w3._sph, Vector3(0, 0.4, 0), Vector3(rm * 2.05, 4.0, rm * 2.05), rock_m)
	if not snowy:
		w3.piece(lid, w3._sph, Vector3(0, 1.55, 0), Vector3(rm * 1.5, 1.5, rm * 1.5), w3.mat("5a7a3c"))   # turf on top
		w3.piece(lid, w3._sph, Vector3(rm * 0.3, 1.8, -rm * 0.2), Vector3(rm * 0.8, 1.0, rm * 0.7), w3.mat("4f6e34"))
	var mo := Vector2.from_angle(mouth)
	var mouth_n: MeshInstance3D = w3.piece(lid, w3._sph, Vector3(mo.x, 0, mo.y) * rm * 0.98 + Vector3(0, 0.55, 0), Vector3(2.6, 2.2, 0.7), w3.mat("0c0b0a"))
	mouth_n.rotation.y = atan2(mo.x, mo.y)
	# Inside: an earth floor, what lies there, and a warm glow.
	var fl: MeshInstance3D = w3.piece(node, w3._cyl, Vector3(0, 0.06, 0), Vector3(ri * 2.0, 0.05, ri * 2.0), w3.mat("4a3a2a" if str(h.kind) != "cave" else "3a3a3e"))
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# lie with the slope: tilt the floor to the ground under it
	var gx: float = world.ground_y(c + Vector2(ri / S, 0)) - world.ground_y(c - Vector2(ri / S, 0))
	var gz: float = world.ground_y(c + Vector2(0, ri / S)) - world.ground_y(c - Vector2(0, ri / S))
	fl.rotation = Vector3(-atan2(gz, ri * 2.0), 0, atan2(gx, ri * 2.0))
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(h.id))
	match str(h.kind):
		"den":
			# a bed of trodden grass in the middle (the den's things lie round it)
			w3.piece(node, w3._cyl, Vector3(0, 0.1, 0), Vector3(1.6, 0.06, 1.4), w3.mat("9a8a52"))
		"oldden":
			for k in 7:
				var a3: float = r.randf() * TAU
				var d3: float = r.randf_range(0.4, ri * 0.8)
				w3.piece(node, w3._cyl, Vector3(cos(a3) * d3, 0.1, sin(a3) * d3), Vector3(0.05, r.randf_range(0.2, 0.45), 0.05), w3.mat("e4dccb"), Vector3(PI * 0.5, r.randf() * TAU, 0))
			for k in 4:
				var a4: float = r.randf() * TAU
				w3.piece(node, w3._sph, Vector3(cos(a4) * 1.2, 0.1, sin(a4) * 1.2), Vector3(0.3, 0.08, 0.25), w3.mat("8a8680"))   # tufts of old fur
		"cave":
			for k in 9:
				var a5: float = r.randf() * TAU
				var d5: float = r.randf_range(0.5, ri * 0.85)
				var col: String = "dfeef8" if snowy else "8a8478"
				w3.piece(lid, w3._cyl, Vector3(cos(a5) * d5, -0.2, sin(a5) * d5), Vector3(0.12, r.randf_range(0.4, 1.0), 0.12), w3.mat(col, 0.1 if snowy else 0.0))   # icicles / drips
	var lt := OmniLight3D.new()
	lt.light_color = Color("ffb874") if str(h.kind) != "cave" else Color("a8c8ff")
	lt.omni_range = ri * 2.2
	lt.light_energy = 0.5
	lt.shadow_enabled = false
	lt.position = Vector3(0, 1.3, 0)
	node.add_child(lt)
	mounds[str(h.id)] = {"node": node, "lid": lid, "light": lt, "k": 1.0}
