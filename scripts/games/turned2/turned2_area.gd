extends Node3D

## Turned (3D): one place of the story, ready to stand in. turned2_rooms.gd (inside) and turned2_town.gd
## (outside) fill it in; turned2_world.gd plays in it. Metres, y up, she starts looking along `yaw`.
##   plan(id)      describes the place with turned2_mesh.gd / turned2_kit.gd; no nodes, so a thread may do it
##   finish(mats)  makes the meshes, bodies and signs (main thread)

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")
const Kit = preload("res://scripts/games/turned2/turned2_kit.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")

var id := ""
var indoor := false
var under := false              # the sewer: a roof over it like a room (indoor), but as wide as a quarter, with people on their way
var close := false             # out of doors as far as light and sky go, but as narrow as a room (the greenhouse): the camera stays near
var spawns := {}               # name -> [Vector3, yaw]
var interacts: Array = []      # {"id", "pos", "r", "verb", "mark" (Vector3: where the golden light hangs)}
var extra: Array = []          # the same, for what is only there now and then (turned2_city.gd puts it in and takes it out)
var triggers: Array = []       # {"id", "box": AABB}
var spots := {}                # named points of the story and the people: name -> [Vector3, yaw]
var people: Array = []         # standing or strolling townsfolk: {"id" of turned2_npcs.json or "", "who", "at", "yaw", "clip", "path"}
var things := {}               # named single pieces kept as their own node (the coat, the scarf...): name -> Node3D
var look := {}                 # for turned2_look.gd set_area
var mirror := {}               # {"at": Vector3, "w", "h", "yaw"}
var paths := {}                # name -> PackedVector3Array (a walk to follow)
var bounds := AABB(Vector3(-5, -2, -5), Vector3(40, 10, 40))
var lamps: Array = []
var light := {}                # what turned2_air.gd read for this place (whoever plans it asks for it)
var smoke: Array = []
var doors := {}                # front doors with a name: name -> [where one stands before it, the way in (yaw), the middle of the door]
var signs: Array = []
var tris := 0
var b: Build
var k: Kit
var planner: Object = null    # the turned2_rooms.gd / turned2_town.gd that drew it (its height() is asked for the ground)
var rugs: Array = []           # Rect2 in x and z: softer steps
var lawns: Array = []          # Rect2 in x and z: grass underfoot, out of doors
var floors: Array = []         # [Rect2 in x and z, height]: where the ground is not at 0
var singles := {}              # name -> [Build, Transform3D]: pieces that become `things`
# a house with a ground floor under it (her house): one place, no loading on the stairs
var low := 0.0                 # the height of the ground floor (0 = there is only one floor)
var lift := 0.0                # while planning: what spawn, spot, use, trigger and single add to their height
var stairs := Rect2()          # in x and z: the hole in the upper floor, always the stairs
var stair_ways := []           # [top, foot]: where the stairs begin, for the light that shows the way
var rugs_low := 9999           # from this one on the rugs lie on the ground floor
var _groups := {}              # group -> [MeshInstance3D]
var _shown := {}

func start(p_id: String, seed_: int) -> void:
	id = p_id
	b = Build.new()
	k = Kit.new(b, seed_)

func spawn(n: String, x: float, z: float, yaw: float = 0.0, y: float = 0.0) -> void:
	spawns[n] = [Vector3(x, y + lift, z), yaw]

func spot(n: String, x: float, z: float, yaw: float = 0.0, y: float = 0.0) -> void:
	spots[n] = [Vector3(x, y + lift, z), yaw]

func use(iid: String, x: float, z: float, verb: String, r: float = 1.0, mark_y: float = 1.2, mark := Vector3.INF, y: float = 0.0) -> void:
	interacts.append({"id": iid, "pos": Vector3(x, y + lift, z), "r": r, "verb": verb, "mark": (mark if mark != Vector3.INF else Vector3(x, y + mark_y, z)) + Vector3(0, lift, 0)})

func trigger(tid: String, x0: float, z0: float, x1: float, z1: float) -> void:
	triggers.append({"id": tid, "box": AABB(Vector3(x0, -3, z0), Vector3(x1 - x0, 9, z1 - z0))})

## A piece of its own (it can be hidden or taken): draw into the builder that comes back, round (0, 0, 0).
func single(n: String, at: Vector3, yaw: float = 0.0) -> Array:
	var nb := Build.new()
	nb.cell = 0.0
	var nk := Kit.new(nb, hash(n))
	singles[n] = [nb, Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, lift, 0)), nk]
	return [nb, nk]

func finish(mats: Mats, sign_font: Font, far: float = 0.0) -> void:
	while not finish_some(mats, sign_font, far):
		pass

## finish() a piece at a time: true when the place is ready (turned2_world.gd makes the next quarter while she walks towards it).
func finish_some(mats: Mats, sign_font: Font, far: float = 0.0) -> bool:
	if b == null:
		return true
	if _step == 0:
		name = "Area_" + id
		_mats = mats
		tris = b.tris
		_step = 1
	if _step == 1:
		if not b.finish_some(self, mats.by_kind, far):
			return false
		for c in get_children():
			if c.has_meta("group"):
				var g: String = c.get_meta("group")
				_groups[g] = _groups.get(g, []) + [c]
				_shown[g] = true
		_step = 2
	if _step == 2:
		if not singles.is_empty():
			var n = singles.keys()[0]
			var h := Node3D.new()
			h.name = str(n).capitalize().replace(" ", "")
			h.transform = singles[n][1]
			add_child(h)
			(singles[n][0] as Build).finish(h, mats.by_kind)
			_write(h, singles[n][2], sign_font)
			things[n] = h
			singles.erase(n)
			return false
		_step = 3
	if _step == 3:
		_step = 4
		if indoor:
			for c in get_children():
				if c is MeshInstance3D and c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			var skin: ArrayMesh = k.shade()
			if skin != null:
				var both := StandardMaterial3D.new()
				both.cull_mode = BaseMaterial3D.CULL_DISABLED
				var s := MeshInstance3D.new()
				s.mesh = skin
				s.material_override = both
				s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				add_child(s)
		lamps.append_array(k.lamps)
		smoke = k.smoke
		rugs = k.rugs
		doors = k.doors
	if not k.signs.is_empty():
		_write(self, k, sign_font, 1)
		return false
	b = null
	k = null
	return true

var _step := 0
var _mats: Mats = null
var _gilt := {}                      # colour -> the material of raised letters
func _write(on: Node3D, kit, sign_font: Font, most: int = 9999) -> void:
	var bold := FontVariation.new()
	bold.base_font = sign_font
	bold.variation_embolden = 0.55
	while not kit.signs.is_empty() and most > 0:
		most -= 1
		var s: Dictionary = kit.signs.pop_front()
		if float(s.size) >= 0.18 and _mats != null:              # over a shop: letters of wood, gilt, raised from the board
			var t := TextMesh.new()
			t.text = tr(s.text)
			t.font = bold
			t.font_size = 32
			t.pixel_size = float(s.size) * 1.22 / 32.0
			t.depth = float(s.size) * 0.09
			t.curve_step = 1.6
			var c: Color = s.color
			if not _gilt.has(c):
				_gilt[c] = _mats.make(Mats.SIGN)
				_gilt[c].set_shader_parameter("paint", c)
			t.material = _gilt[c]
			var mi := MeshInstance3D.new()
			mi.mesh = t
			mi.transform = s.xf
			mi.layers = Mats.Air.LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 70.0 if _mats.level > 0 else clampf(float(s.size) * 110.0, 24.0, 70.0)      # (level 0: until they are three pixels high)
			on.add_child(mi)
			var gr: String = s.get("group", "")
			if gr != "":
				_groups[gr] = _groups.get(gr, []) + [mi]
				_shown[gr] = true
			continue
		var l := Label3D.new()
		l.text = tr(s.text)
		l.font = bold
		l.font_size = 96
		l.pixel_size = float(s.size) / 96.0
		l.modulate = s.color
		l.outline_size = 10
		l.outline_modulate = Color(0.02, 0.015, 0.01, 0.85)
		l.shaded = true
		l.double_sided = false
		l.transform = s.xf
		if _mats != null and _mats.level == 0:
			l.visibility_range_end = clampf(float(s.size) * 150.0, 9.0, 60.0)
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		on.add_child(l)
		var g: String = s.get("group", "")
		if g != "":                                          # (a sign goes with the walls it hangs on)
			_groups[g] = _groups.get(g, []) + [l]
			_shown[g] = true

func floor_at(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	floors.append([Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)), y])

## Is this point on the ground floor of a house with two?
func below(p: Vector3) -> bool:
	return low < 0.0 and p.y < low * 0.5

## Are these two on the same floor? (the stairs belong to both)
func same_floor(p: Vector3, q: Vector3) -> bool:
	return low >= 0.0 or absf(p.y - q.y) < 1.9

## Leaves out what cannot be seen from where the camera is (a storey is a lot of furniture to draw behind a floor).
func seen_from(c: Vector3) -> void:
	if _groups.is_empty() or planner == null or not planner.has_method("in_view"):
		return
	for g in _groups:
		var on: bool = planner.in_view(g, c)
		if on != _shown[g]:
			_shown[g] = on
			for m in _groups[g]:
				m.visible = on

## The height she stands at here.
func ground(p: Vector3) -> float:
	if low < 0.0:
		return planner.floor_height(p)
	if planner != null and planner.has_method("height") and not indoor:
		var h: float = planner.height(p.x, p.z)
		if h > -50.0:
			return h
	var y := 0.0
	for f in floors:
		if (f[0] as Rect2).has_point(Vector2(p.x, p.z)):
			y = maxf(y, f[1])
	return y

## The sound of a step here (a name in turned2_sfx.gd).
func step_sound(p: Vector3) -> String:
	if under:
		return "step_stone"
	if indoor:
		if low < 0.0 and stairs.has_point(Vector2(p.x, p.z)):
			return "step_carpet"
		for i in rugs.size():
			if (rugs[i] as Rect2).has_point(Vector2(p.x, p.z)) and (low >= 0.0 or (i >= rugs_low) == below(p)):
				return "step_carpet"
		return "step"
	if id == "night_road" and p.x > 42.0 and absf(p.x - 91.0) > 3.6:
		return "step_grass"
	if id == "night_road" and p.x > 42.0:
		return "step"
	for r in lawns:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return "step_grass"
	return "step_stone"

func trigger_at(p: Vector3) -> String:
	for t in triggers:
		if (t.box as AABB).has_point(p + Vector3(0, 0.5, 0)):
			return str(t.id)
	return ""

func interact(iid: String) -> Dictionary:
	for q in interacts:
		if q.id == iid:
			return q
	for q in extra:
		if q.id == iid:
			return q
	return {}

## Is this point out of the sun? (a ray from the chest to the sun against walls, roofs and awnings)
func in_shade(p: Vector3, sun_dir: Vector3) -> bool:
	if indoor:
		return true
	if sun_dir.y <= 0.03 or not is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.3, 0), p + Vector3(0, 1.3, 0) + sun_dir * 80.0, 2)
	q.hit_back_faces = true
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func is_free(p: Vector3, r: float = 0.32) -> bool:
	if not is_inside_tree():
		return true
	var s := SphereShape3D.new()
	s.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.75, 0))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## The nearest free place in the shade within `reach_m` metres (Vector3.INF = none).
func nearest_shade(p: Vector3, reach_m: float, sun_dir: Vector3) -> Vector3:
	var r := 0.0
	while r <= reach_m:
		var n := maxi(1, int(r * 6.0))
		for i in n:
			var a := TAU * i / float(n)
			var q := p + Vector3(cos(a), 0, sin(a)) * r
			if bounds.has_point(q + Vector3(0, 0.5, 0)) and in_shade(q, sun_dir) and is_free(q):
				return q
		r += 0.5
	return Vector3.INF
