extends RefCounted

## Turned (3D): the marks over people's heads on the road of the three (owner 2027-01-01: "make sure that the player can distinguish
## between important NPCs, and NPCs that are disposable"). A red drop: she may be fed on. The same drop, hollow: bitten in the last days,
## not again yet. A gold star: somebody the story, the law or the city needs, never prey. Two shapes, not only two colours.
## Little figures in the world, not on the screen: a wall hides them like anything else, and they cost next to nothing.

const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const NEAR := [13.0, 16.0, 19.0, 19.0]
const MOST := 12

var world                             # turned2_world.gd
var city                              # turned2_city.gd
var _on := {}                         # figure -> MeshInstance3D
var _kind := {}                       # figure -> "drop", "hollow", "star"
var _look := 0.0
static var _shapes := {}
static var _mat: StandardMaterial3D = null

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city

func clear() -> void:
	for n in _on:
		if is_instance_valid(_on[n]):
			_on[n].queue_free()
	_on = {}
	_kind = {}

## What she sees over somebody's head ("" = nothing).
func of(n) -> String:
	if n.id == "":
		return ""
	if not n.has_meta("pid"):
		return "star"
	var p: String = n.get_meta("pid")
	if not Data.PEOPLE[p].get("bite", false):
		return "star"
	return "hollow" if city.bite.bitten(p) else "drop"

func tick(dt: float) -> void:
	var show: bool = city.bite.on() and world.player != null and world.mode == "play" and world.area.id != "house"
	_look -= dt
	if _look <= 0.0 or not show and not _on.is_empty():
		_look = 0.25
		_choose(show)
	for n in _on:
		if is_instance_valid(n) and is_instance_valid(_on[n]):
			var h: Vector3 = n.who.head()
			var d: float = world.rig.cam.global_position.distance_to(h)
			_on[n].global_position = Vector3(h.x, h.y + 0.34 + d * 0.012, h.z)
			_on[n].scale = Vector3.ONE * clampf(d / 6.0, 0.75, 2.2)      # (no smaller on the screen because somebody is further off)

func _choose(show: bool) -> void:
	var near: Array = []
	if show:
		for n in world._npcs:
			if n.visible and n.id != "":
				var d: float = n.position.distance_to(world.player.position)
				if d < NEAR[world.level]:
					near.append([d, n])
		near.sort_custom(func(a, b): return a[0] < b[0])
		near.resize(mini(near.size(), MOST))
	var keep := {}
	for q in near:
		keep[q[1]] = of(q[1])
	for n in _on.keys():
		if not is_instance_valid(n) or keep.get(n, "") != _kind[n]:
			if is_instance_valid(_on[n]):
				_on[n].queue_free()
			_on.erase(n)
			_kind.erase(n)
	var seen := {}
	for n in keep:
		seen[keep[n]] = true
		if keep[n] == "" or _on.has(n):
			continue
		var m := MeshInstance3D.new()
		m.mesh = _shape(keep[n])
		m.top_level = true
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.area.add_child(m)
		_on[n] = m
		_kind[n] = keep[n]
	if seen.has("drop") and seen.has("star") and not world.engine.has_flag("marks_told") and city._lines.is_empty() and not world.hud.caption_busy():
		world.engine.set_flag("marks_told")
		city._lines.append([Text.DIALOGUE["sV_10"], ""])

# ---------------------------------------------------------------- the shapes: flat, always turned to the camera

static func _outline(kind: String, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if kind == "star":
		for i in 10:
			var r := (0.105 if i % 2 == 0 else 0.046) + k
			out.append(Vector2(sin(TAU * i / 10.0), cos(TAU * i / 10.0)) * r)
		return out
	for i in 24:                                                # a drop: round below, drawn up into a point
		var t := TAU * i / 24.0
		var p := Vector2(sin(t), cos(t)) * (0.072 + k)
		if p.y > 0.0:
			p.x *= 1.0 - pow(cos(t), 1.5) * 0.92
			p.y *= 1.95
		out.append(p + Vector2(0, -0.03))
	return out

static func _fan(st: SurfaceTool, pts: PackedVector2Array, z: float, c: Color, mid := Vector2.ZERO) -> void:
	for i in pts.size():
		for p in [mid, pts[i], pts[(i + 1) % pts.size()]]:
			st.set_color(c)
			st.add_vertex(Vector3(p.x, p.y, z))

static func _shape(kind: String) -> ArrayMesh:
	if _shapes.has(kind):
		return _shapes[kind]
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_mat.billboard_keep_scale = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.disable_fog = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.02, 0.008, 0.01)
	var full: Color = {"star": Color(0.95, 0.62, 0.12), "drop": Color(0.80, 0.015, 0.03), "hollow": Color(0.42, 0.05, 0.06)}[kind]
	_fan(st, _outline(kind, 0.017), 0.0, dark)
	_fan(st, _outline(kind, 0.0), 0.004, full)
	if kind == "hollow":
		_fan(st, _outline(kind, -0.020), 0.008, dark)
	elif kind == "drop":                                        # the light on it
		var g := PackedVector2Array()
		for i in 10:
			g.append(Vector2(-0.026, -0.040) + Vector2(cos(TAU * i / 10.0) * 0.011, sin(TAU * i / 10.0) * 0.020))
		_fan(st, g, 0.008, Color(1.0, 0.62, 0.58), Vector2(-0.026, -0.040))
	var m := st.commit()
	m.surface_set_material(0, _mat)
	_shapes[kind] = m
	return m
