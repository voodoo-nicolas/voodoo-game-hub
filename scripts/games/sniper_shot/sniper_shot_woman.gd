extends Node3D

## Sniper Shot: one sniper. Quaternius' Universal Base Character (female, CC0) in an outfit painted by
## tools/sniper_shot_art.py, with hair, things to wear and a rifle built in code. She faces +z.
## pose(): what she does ("idle", "run", "crouch", "crouch_run", "prone", "crawl", "aim", "crouch_aim",
## "cheer", "dead"). The rifle hangs on her back unless she aims or cheers; then ArmIK puts both hands on it.
## look.outfit: a vanity outfit (Data.OUTFITS) painted over her bare skin, with its own things to wear.
## look.kit: gear levels that show (a vest, speed bands, and on the rifle a bigger scope, grip, bipod, barrel).

const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const DIR := "res://games/sniper_shot/models/"
const HAIR := {"long": ["hair_long", 2], "parted": ["hair_simpleparted", 1], "tail": ["hair_buzzedfemale", 1], "short": ["hair_simpleparted", 1]}
## pose -> [clip, speed]
const CLIPS := {"idle": ["Idle_Loop", 1.0], "run": ["Jog_Fwd_Loop", 1.0], "crouch": ["Crouch_Idle_Loop", 1.0], "crouch_run": ["Crouch_Fwd_Loop", 1.5],
	"prone": ["Swim_Fwd_Loop", 0.0], "crawl": ["Swim_Fwd_Loop", 0.9], "aim": ["Idle_Loop", 0.6], "crouch_aim": ["Crouch_Idle_Loop", 0.6],
	"cheer": ["Idle_Loop", 1.3], "dead": ["Death01", 1.0], "stand_proud": ["Idle_FoldArms_Loop", 1.0]}
const CLOTH_SHADER := "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D thick : filter_linear;
uniform sampler2D over : source_color, filter_linear_mipmap;
uniform float dressed = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rim = 0.38;
uniform vec4 sky : source_color = vec4(0.75, 0.82, 1.0, 1.0);
uniform float flash = 0.0;
void vertex() { VERTEX += NORMAL * textureLod(thick, UV, 0.0).r * 0.02; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec4 o = texture(over, UV);
	c = mix(c, o.rgb, o.a * dressed) * tint.rgb;
	ALBEDO = c;
	// skin has a soft sheen, cloth hardly any, leather and rubber (boots, gloves, belts: thick) a tighter one
	float th = texture(thick, UV).r;
	ROUGHNESS = th < 0.03 ? 0.52 : mix(0.86, 0.46, smoothstep(0.42, 0.60, th));
	SPECULAR = th < 0.03 ? 0.30 : mix(0.12, 0.42, smoothstep(0.42, 0.60, th));
	c *= 0.90 + 0.10 * clamp(NORMAL.y * 0.5 + 0.7, 0.0, 1.0);
	ALBEDO = c;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = mix(c, sky.rgb, 0.35) * f * rim + c * flash * 0.5 + vec3(1.0, 0.12, 0.05) * flash * smoothstep(0.0, 0.35, f) * 1.2;
}"

var look := {}
var rifle := {}
var skel: Skeleton3D
var ap: AnimationPlayer
var body_mat: ShaderMaterial
var gun: Node3D
var ik
var now := ""
var prone_k := 0.0        # 0 upright .. 1 lying down (eased)
var flash := 0.0
var stagger := 0.0        # 1 just hit .. 0 steady again
var push := Vector3.ZERO  # the way the bullet threw her (world)
var outfit := {}          # the vanity outfit she has on, {} = her own clothes
const STAGGER_T := 1.0
var _root: Node3D
var _hair_mat: StandardMaterial3D
static var _shader: Shader

func build(p_look: Dictionary, p_rifle: Dictionary) -> void:
	look = p_look
	rifle = p_rifle
	for c in get_children():
		c.queue_free()
	now = ""
	_root = (load(DIR + "body.gltf") as PackedScene).instantiate()
	add_child(_root)
	skel = _find_skel(_root)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CLOTH_SHADER
	body_mat = ShaderMaterial.new()
	body_mat.shader = _shader
	body_mat.set_shader_parameter("tex", load(DIR + "tex/%s.webp" % look.id))
	body_mat.set_shader_parameter("thick", load(DIR + "tex/%s_t.png" % look.id))
	outfit = {}
	var oid := str(look.get("outfit", ""))
	var skin := DIR + "tex/%s_skin.webp" % look.id
	if oid != "" and ResourceLoader.exists(skin) and ResourceLoader.exists(DIR + "tex/o_%s.webp" % oid):
		outfit = Data.find(Data.OUTFITS, oid)
		body_mat.set_shader_parameter("tex", load(skin))
		body_mat.set_shader_parameter("thick", load(DIR + "tex/o_%s_t.png" % oid))
		body_mat.set_shader_parameter("over", load(DIR + "tex/o_%s.webp" % oid))
		body_mat.set_shader_parameter("dressed", 1.0)
	_hair_mat = StandardMaterial3D.new()
	_hair_mat.albedo_color = Color(str(look.hair_col))
	_hair_mat.albedo_texture = load(DIR + "tex/hair%d.png" % HAIR[look.hair][1])
	_hair_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hair_mat.roughness = 0.55
	_hair_mat.metallic_specular = 0.35
	var brow := StandardMaterial3D.new()
	brow.albedo_color = Color(str(look.hair_col)).darkened(0.35)
	brow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var eye := StandardMaterial3D.new()
	eye.albedo_texture = load(DIR + "tex/eye.png")
	eye.roughness = 0.2
	for mi in _meshes(_root):
		var n := str(mi.name)
		mi.material_override = brow if n.begins_with("Eyebrow") else (eye if n.begins_with("Eyes") else body_mat)
	var hair: Node3D = (load(DIR + str(HAIR[look.hair][0]) + ".gltf") as PackedScene).instantiate()
	for mi in _meshes(hair):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.material_override = _hair_mat
	hair.free()
	for w in (outfit.wear if not outfit.is_empty() else look.wear):
		if not (str(w) == "bun" and look.hair == "tail"):
			_wear(str(w))
	if look.hair == "tail":
		_ponytail()
	if not outfit.is_empty() and not outfit.skirt.is_empty():
		_skirt(float(outfit.skirt[0]), Color(str(outfit.skirt[1])), float(outfit.skirt[2]))
	var kit: Dictionary = look.get("kit", {})
	if outfit.is_empty() or bool(look.get("kit_show", false)):
		if int(kit.get("vest", 0)) > 0:
			_vest(int(kit.vest))
		if int(kit.get("boots", 0)) > 0:
			_speed_bands(int(kit.boots))
	ap = AnimationPlayer.new()
	_root.add_child(ap)
	ap.root_node = ap.get_path_to(skel.get_parent())
	ap.add_animation_library("", load(DIR + "anims.res"))
	gun = Node3D.new()
	add_child(gun)
	gun.add_child(make_rifle(rifle, look.get("kit", {})))
	ik = ArmIK.new()
	ik.woman = self
	skel.add_child(ik)
	pose("idle")

## Weak chips have no real shadows: this material lays her own shape on the ground (null = off).
func lay_shadow(m: Material) -> void:
	for mi in _meshes(skel) + _meshes(gun):
		var big: Vector3 = mi.get_aabb().size * mi.scale
		mi.material_overlay = m if maxf(big.x, maxf(big.y, big.z)) > 0.16 else null

func set_rifle(r: Dictionary) -> void:
	rifle = r
	for c in gun.get_children():
		c.queue_free()
	gun.add_child(make_rifle(r, look.get("kit", {})))

## Everything that changes how she is built: a new key means build() again.
static func key_of(p_look: Dictionary, p_rifle: Dictionary) -> String:
	return "%s|%s|%s|%s|%s" % [p_look.get("id", ""), p_look.get("outfit", ""), p_look.get("kit", {}), p_look.get("kit_show", false), p_rifle.get("id", "")]

func pose(p: String, blend: float = 0.18) -> void:
	if now == p or ap == null:
		return
	now = p
	var c: Array = CLIPS[p]
	ap.play(c[0], blend, c[1])
	if p == "prone":
		ap.seek(0.36, true)      # the moment of the stroke with both hands out in front

## A bullet or a blast got her. p_push: the way it threw her, in the world (zero = straight back).
func hit(head: bool, p_push: Vector3 = Vector3.ZERO) -> void:
	flash = 1.0
	stagger = 1.0
	push = p_push if p_push.length() > 0.01 else -global_transform.basis.z
	push.y = 0.0
	push = push.normalized()
	if now in ["prone", "crawl", "dead"]:
		return
	now = "hit"
	ap.play("Hit_Head" if head else "Hit_Chest", 0.05, 0.85)

## Still reeling: she cannot run yet.
func reeling() -> bool:
	return stagger > 0.5 and now != "dead"

func aiming() -> bool:
	return now in ["aim", "crouch_aim"]

func _process(dt: float) -> void:
	if skel == null:
		return
	if flash > 0.0:
		flash = maxf(0.0, flash - dt * 2.2)
		body_mat.set_shader_parameter("flash", flash)
	# Lying down: the swim clip is already flat but hangs at swimming height; bring it to the ground.
	prone_k = move_toward(prone_k, 1.0 if now in ["prone", "crawl"] else 0.0, dt * 5.0)
	_root.position.y = prone_k * (0.19 - bone_pos("spine_02").y + _root.position.y)
	_reel(dt)

## The stumble after a hit: thrown back a step or two and bent away from the shot, a wobble, then back on her
## feet. Only how she is drawn: the rules keep her where she was. Dead: she stays where it threw her.
func _reel(dt: float) -> void:
	if stagger <= 0.0 and _root.position.x == 0.0 and _root.position.z == 0.0:
		return
	stagger = maxf(0.0, stagger - dt / STAGGER_T)
	var u := 1.0 - stagger
	var out := sin(minf(1.0, u / 0.2) * PI * 0.5)
	var back := 1.0 - smoothstep(0.5, 1.0, u)
	var k := out * (1.0 if now == "dead" else back)
	var flat := prone_k > 0.5
	var local := global_transform.basis.inverse() * push
	local.y = 0.0
	var reach := 0.14 if flat else (0.34 if now.begins_with("crouch") else 0.5)
	_root.position.x = local.x * k * reach
	_root.position.z = local.z * k * reach
	var axis := Vector3.UP.cross(local)
	if axis.length() < 0.01 or stagger <= 0.0:
		_root.basis = Basis()
		if stagger <= 0.0 and now != "dead":
			_root.position.x = 0.0
			_root.position.z = 0.0
		return
	var lean := out * back * (0.12 if flat else 0.34) + sin(u * 21.0) * 0.07 * back * (1.0 - u)
	_root.basis = Basis(axis.normalized(), lean) * Basis(Vector3.UP, sin(u * 13.0) * 0.16 * back * (0.3 if flat else 1.0))

## A bone's place in this node's space.
func bone_pos(b: String) -> Vector3:
	var i := skel.find_bone(b)
	return _to_me() * skel.get_bone_global_pose(i).origin

func _to_me() -> Transform3D:
	var x := skel.transform
	var n: Node = skel.get_parent()
	while n != self and n is Node3D:
		x = (n as Node3D).transform * x
		n = n.get_parent()
	return x

static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null:
			return r
	return null

static func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

# ---------- things she wears: placed in the rest pose (metres, head top at 1.77), carried by a bone ----------

func _on_bone(bone: String) -> Node3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	skel.add_child(a)
	var h := Node3D.new()
	h.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse()
	a.add_child(h)
	return h

static func _mat(c: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	return m

static func _put(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s

static func _cyl(r0: float, r1: float, h: float, seg: int = 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func _ring(r0: float, r1: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r0
	t.outer_radius = r1
	t.rings = 24
	t.ring_segments = 8
	return t

func _wear(w: String) -> void:
	var h := _on_bone("Head")
	match w:
		"shades", "shades_up":
			var g := Node3D.new()
			h.add_child(g)
			g.position = Vector3(0, 1.657, 0.0) if w == "shades" else Vector3(0, 1.735, -0.028)
			g.rotation_degrees.x = 0.0 if w == "shades" else -32.0
			var lens := _mat(Color("141018"), 0.08, 0.5)
			var frame := _mat(Color("d8b45a") if w == "shades" else Color("1a1a1e"), 0.3, 0.6)
			for s in [-1.0, 1.0]:
				_put(g, _ball(0.027), lens, Vector3(s * 0.034, 0, 0.098), Vector3(1.05, 0.8, 0.28), Vector3(0, s * 14.0, 0))
				_put(g, _box(Vector3(0.004, 0.006, 0.11)), frame, Vector3(s * 0.069, 0.008, 0.04), Vector3.ONE, Vector3(0, s * -4.0, 0))
			_put(g, _box(Vector3(0.018, 0.004, 0.004)), frame, Vector3(0, 0.005, 0.105))
		"cap":
			var c := _mat(Color("3a4628"), 0.9)
			_put(h, _ball(0.112), c, Vector3(0, 1.705, -0.008), Vector3(0.94, 0.78, 1.08))
			_put(h, _cyl(0.085, 0.085, 0.008), c, Vector3(0, 1.713, 0.108), Vector3(0.95, 1, 0.95), Vector3(10, 0, 0))
		"beret":
			var c := _mat(Color("2f6fa8"), 0.95)
			_put(h, _ball(0.125), c, Vector3(0.022, 1.765, -0.02), Vector3(1.06, 0.36, 1.08), Vector3(-6, 0, -14))
			_put(h, _ring(0.092, 0.104), _mat(Color("1c2a3a"), 0.8), Vector3(0, 1.733, -0.008), Vector3(0.96, 1.4, 1.1), Vector3(-6, 0, -6))
			_put(h, _ball(0.012), _mat(Color("e8d08a"), 0.3, 0.8), Vector3(-0.045, 1.752, 0.09))
		"cowboy":
			var c := _mat(Color("8a5a32"), 0.85)
			_put(h, _cyl(0.2, 0.2, 0.012, 28), c, Vector3(0, 1.728, -0.005), Vector3(0.86, 1, 1.1), Vector3(-5, 0, 0))
			for s in [-1.0, 1.0]:     # the sides of the brim curl up
				_put(h, _cyl(0.15, 0.15, 0.011, 24), c, Vector3(s * 0.098, 1.744, -0.005), Vector3(0.62, 1, 1.22), Vector3(-5, 0, s * 20.0))
			_put(h, _cyl(0.108, 0.082, 0.12), c, Vector3(0, 1.785, -0.01), Vector3(0.95, 1, 1.12), Vector3(-5, 0, 0))
			_put(h, _cyl(0.111, 0.107, 0.022), _mat(Color("2a1a10")), Vector3(0, 1.745, -0.008), Vector3(0.95, 1, 1.12), Vector3(-5, 0, 0))
		"bandana":
			_put(h, _ring(0.084, 0.1), _mat(Color("d8342a"), 0.9), Vector3(0, 1.71, -0.012), Vector3(0.93, 2.2, 1.1), Vector3(-10, 0, 0))
			for s in [-1.0, 1.0]:
				_put(h, _box(Vector3(0.03, 0.09, 0.006)), _mat(Color("d8342a"), 0.9), Vector3(s * 0.022, 1.665, -0.135), Vector3.ONE, Vector3(18, 0, s * 18.0))
		"visor":
			var m := _mat(Color("b14cff"), 0.1, 0.3)
			m.emission_enabled = true
			m.emission = Color("a040ff")
			m.emission_energy_multiplier = 0.9
			_put(h, _ball(0.09), m, Vector3(0, 1.657, 0.022), Vector3(0.88, 0.26, 1.0))
			_put(h, _ring(0.088, 0.1), _mat(Color("15121e"), 0.4), Vector3(0, 1.672, -0.004), Vector3(0.93, 0.8, 1.06))
		"earrings":
			for s in [-1.0, 1.0]:
				_put(h, _ring(0.013, 0.017), _mat(Color("f0c65a"), 0.2, 0.9), Vector3(s * 0.083, 1.595, 0.0), Vector3.ONE, Vector3(0, 0, 90))
		# ---- what comes with the vanity outfits
		"nurse_cap":
			var c := _mat(Color("f6f3ee"), 0.8)
			var red := _mat(Color("d6202a"), 0.6)
			_put(h, _cyl(0.092, 0.080, 0.07, 18), c, Vector3(0, 1.775, 0.012), Vector3(1.0, 1, 0.82), Vector3(-14, 0, 0))
			_put(h, _box(Vector3(0.012, 0.042, 0.006)), red, Vector3(0, 1.768, 0.084), Vector3.ONE, Vector3(-14, 0, 0))
			_put(h, _box(Vector3(0.042, 0.012, 0.006)), red, Vector3(0, 1.768, 0.0845), Vector3.ONE, Vector3(-14, 0, 0))
		"specs":
			var frame := _mat(Color("16161a"), 0.3, 0.4)
			var glass := _mat(Color(0.75, 0.9, 1.0, 0.28), 0.05)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for s in [-1.0, 1.0]:
				_put(h, _ring(0.019, 0.0235), frame, Vector3(s * 0.034, 1.657, 0.101), Vector3(1.1, 1, 0.85), Vector3(90, s * 10.0, 0))
				_put(h, _cyl(0.02, 0.02, 0.002, 16), glass, Vector3(s * 0.034, 1.657, 0.101), Vector3(1.1, 1, 0.85), Vector3(90, s * 10.0, 0))
				_put(h, _box(Vector3(0.003, 0.004, 0.11)), frame, Vector3(s * 0.064, 1.662, 0.045), Vector3.ONE, Vector3(0, s * -4.0, 0))
			_put(h, _box(Vector3(0.018, 0.003, 0.003)), frame, Vector3(0, 1.662, 0.106))
		"bun":
			_put(h, _ball(0.052), _hair_mat, Vector3(0, 1.755, -0.085), Vector3(1.0, 0.9, 0.95))
			_put(h, _cyl(0.003, 0.003, 0.15, 6), _mat(Color("c9a24a"), 0.3, 0.7), Vector3(0, 1.76, -0.085), Vector3.ONE, Vector3(0, 0, 62))
		"maid_band":
			var c := _mat(Color("f6f3ee"), 0.85)
			_put(h, _ring(0.094, 0.106), c, Vector3(0, 1.67, -0.005), Vector3(0.95, 2.4, 1.16), Vector3(90, 0, 0))
			for i in 7:      # the frill along the top
				var a := deg_to_rad(-60.0 + i * 20.0)
				_put(h, _ball(0.02), c, Vector3(sin(a) * 0.098, 1.67 + cos(a) * 0.122, 0.006), Vector3(1.0, 1.0, 0.5))
		"officer_cap":
			var c := _mat(Color("1d2b4a"), 0.8)
			_put(h, _cyl(0.102, 0.124, 0.055, 22), c, Vector3(0, 1.785, -0.006), Vector3(0.95, 1, 1.08), Vector3(-7, 0, 0))
			_put(h, _cyl(0.103, 0.103, 0.026, 22), _mat(Color("0f1626"), 0.5), Vector3(0, 1.748, -0.006), Vector3(0.95, 1, 1.08), Vector3(-7, 0, 0))
			_put(h, _cyl(0.085, 0.085, 0.007, 20), _mat(Color("0c0d12"), 0.15, 0.3), Vector3(0, 1.728, 0.098), Vector3(0.98, 1, 0.8), Vector3(14, 0, 0))
			_put(h, _ball(0.017), _mat(Color("e8c45a"), 0.25, 0.9), Vector3(0, 1.776, 0.118), Vector3(1.0, 1.2, 0.45))
		"halo":
			var g := _mat(Color("ffe27a"), 0.2)
			g.emission_enabled = true
			g.emission = Color("ffd24a")
			g.emission_energy_multiplier = 2.2
			_put(h, _ring(0.082, 0.096), g, Vector3(0, 1.93, -0.01), Vector3(1.0, 0.7, 1.0), Vector3(-8, 0, 0))
		"horns":
			var c := _mat(Color("b3121c"), 0.35)
			for s in [-1.0, 1.0]:
				_put(h, _cyl(0.019, 0.011, 0.045, 12), c, Vector3(s * 0.058, 1.782, 0.035), Vector3.ONE, Vector3(-8, 0, s * -30.0))
				_put(h, _cyl(0.011, 0.001, 0.05, 12), c, Vector3(s * 0.078, 1.822, 0.03), Vector3.ONE, Vector3(-8, 0, s * -8.0))
		"wings":
			var b := _on_bone("spine_03")
			var c := _mat(Color("fbfaf4"), 0.9)
			c.emission_enabled = true
			c.emission = Color("fff6d8")
			c.emission_energy_multiplier = 0.12
			for s in [-1.0, 1.0]:
				for i in 5:      # feathers, fanned from the shoulder blade
					var a := deg_to_rad(-18.0 + i * 27.0)
					var long := 0.19 + 0.045 * sin(i * 0.8)
					var at := Vector3(s * (0.07 + sin(a) * long * 0.55 + 0.05), 1.36 + cos(a) * long * 0.55, -0.135 - i * 0.006)
					_put(b, _ball(1.0), c, at, Vector3(0.052, long, 0.014), Vector3(0, s * 24.0, -s * rad_to_deg(a)))
		"tail":
			var b := _on_bone("pelvis")
			var c := _mat(Color("b3121c"), 0.4)
			var p := [Vector3(0, 0.99, -0.13), Vector3(0.02, 0.93, -0.22), Vector3(0.06, 0.82, -0.3), Vector3(0.11, 0.74, -0.33), Vector3(0.17, 0.72, -0.31), Vector3(0.21, 0.78, -0.27), Vector3(0.22, 0.87, -0.25)]
			for i in p.size() - 1:
				for k in 4:
					_put(b, _ball(lerpf(0.02, 0.012, (i + k / 4.0) / p.size())), c, (p[i] as Vector3).lerp(p[i + 1], k / 4.0))
			_put(b, _cyl(0.034, 0.0, 0.07, 4), c, Vector3(0.222, 0.925, -0.245), Vector3(1.0, 1.0, 0.35), Vector3(0, 0, -4))

## A short skirt for an outfit: hangs from her hips (one piece, moves with the pelvis). hem: its lower edge
## (metres up from the ground in the rest pose), flare: 0 = straight down, 1 = wide.
func _skirt(hem: float, c: Color, flare: float) -> void:
	var b := _on_bone("pelvis")
	var rings := [[1.065, 0.160, 0.112, -0.006], [0.99, 0.196, 0.142, -0.03], [0.92, 0.218 + flare * 0.012, 0.150 + flare * 0.012, -0.036],
		[hem, 0.214 + flare * 0.07, 0.150 + flare * 0.07, -0.032]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for r in rings.size() - 1:
		for i in n:
			var q := []
			for d in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var ring: Array = rings[d[0]]
				var a: float = TAU * float(d[1]) / n
				# a wide skirt has soft pleats at the hem
				var wave: float = 1.0 + (0.035 * flare * sin(a * 8.0) if int(d[0]) == rings.size() - 1 else 0.0)
				q.append(Vector3(sin(a) * float(ring[1]) * wave, float(ring[0]), cos(a) * float(ring[2]) * wave + float(ring[3])))
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_smooth_group(0)
				st.add_vertex(q[t])
	st.generate_normals()
	var m := _mat(c, 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(b, st.commit(), m, Vector3.ZERO)

## Gear that shows: the Max HP vest (heavier with every level) and the Movement Speed bands on her ankles.
func _vest(level: int) -> void:
	var b := _on_bone("spine_03")
	var c := _mat(Color("3c4a36").lerp(Color("23262c"), clampf((level - 1) / 4.0, 0.0, 1.0)), 0.9)
	var trim := _mat(Color("16181c"), 0.7)
	_put(b, _ball(1.0), c, Vector3(0, 1.265, 0.062), Vector3(0.150, 0.175, 0.092))
	_put(b, _ball(1.0), c, Vector3(0, 1.275, -0.052), Vector3(0.150, 0.185, 0.078))
	for s in [-1.0, 1.0]:
		_put(b, _box(Vector3(0.05, 0.05, 0.19)), trim, Vector3(s * 0.088, 1.445, 0.0), Vector3.ONE, Vector3(0, 0, s * -8.0))
		_put(b, _box(Vector3(0.016, 0.21, 0.19)), c, Vector3(s * 0.142, 1.22, 0.004))
	for i in mini(level, 3):      # pouches on the front
		_put(b, _box(Vector3(0.058, 0.07, 0.035)), trim, Vector3((i - (mini(level, 3) - 1) / 2.0) * 0.072, 1.15, 0.136))
	if level >= 4:
		_put(b, _box(Vector3(0.12, 0.05, 0.012)), _mat(Color("c9a24a"), 0.3, 0.8), Vector3(0, 1.31, 0.152))

func _speed_bands(level: int) -> void:
	var g := _mat(Color("4fe0ff"), 0.3)
	g.emission_enabled = true
	g.emission = Color("2ab8ff")
	g.emission_energy_multiplier = 0.6 + level * 0.25
	for s in ["l", "r"]:
		var b := _on_bone("calf_" + s)
		var x := signf(skel.get_bone_global_rest(skel.find_bone("calf_" + s)).origin.x) * 0.113
		for i in mini(1 + level / 2, 3):
			_put(b, _ring(0.047, 0.057), g, Vector3(x, 0.24 + i * 0.05, -0.083), Vector3(1.0, 1.5, 1.05))

## A high ponytail: beads along a curve, swinging a little with her steps.
func _ponytail() -> void:
	var h := _on_bone("Head")
	_put(h, _ring(0.02, 0.034), _mat(Color("17171b")), Vector3(0, 1.735, -0.118), Vector3.ONE, Vector3(50, 0, 0))
	var p := [Vector3(0, 1.74, -0.12), Vector3(0, 1.755, -0.16), Vector3(0, 1.72, -0.2), Vector3(0, 1.65, -0.215), Vector3(0, 1.57, -0.205), Vector3(0, 1.49, -0.185), Vector3(0, 1.42, -0.17)]
	var r := [0.026, 0.036, 0.042, 0.043, 0.038, 0.028, 0.012]
	for i in p.size() - 1:
		for k in 3:
			var u := k / 3.0
			var q: Vector3 = (p[i] as Vector3).lerp(p[i + 1], u)
			_put(h, _ball(lerpf(r[i], r[i + 1], u)), _hair_mat, q, Vector3(1.0, 1.25, 0.85))

# ---------- the rifle: barrel along -z of its own node... here +z = where it points; the grip is the origin ----------

## kit: gear levels that show on it: scope (bigger glass), grips (a foregrip), bipod (legs), barrel (heavier).
static func make_rifle(r: Dictionary, kit: Dictionary = {}) -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(str(r.stock)), 0.55)
	var metal := _mat(Color(str(r.metal)), 0.35, 0.55)
	var dark := _mat(Color("15161a"), 0.5, 0.3)
	var kind := int(r.kind)
	var long := [0.62, 0.70, 0.60, 0.66][kind] as float
	_put(n, _box(Vector3(0.036, 0.055, 0.30)), metal, Vector3(0, 0.055, 0.06))                       # receiver
	_put(n, _box(Vector3(0.042, 0.045, 0.30)), wood, Vector3(0, 0.038, 0.30))                        # fore-end
	_put(n, _cyl(0.0105, 0.0125, long, 12), metal, Vector3(0, 0.062, 0.20 + long / 2.0), Vector3.ONE, Vector3(90, 0, 0))
	_put(n, _box(Vector3(0.03, 0.09, 0.034)), wood, Vector3(0, -0.012, -0.012), Vector3.ONE, Vector3(18, 0, 0))   # grip
	if kind == 0 or kind == 1:    # a classic stock (kind 1 = with a cut-out)
		_put(n, _box(Vector3(0.032, 0.035, 0.27)), wood, Vector3(0, 0.05, -0.20), Vector3.ONE, Vector3(-4 if kind == 0 else 0, 0, 0))
		_put(n, _box(Vector3(0.03, 0.03, 0.24)), wood, Vector3(0, -0.012, -0.19), Vector3.ONE, Vector3(-16, 0, 0))
		_put(n, _box(Vector3(0.034, 0.12, 0.03)), dark, Vector3(0, 0.005, -0.33))
	else:                          # a skeleton stock with a cheek pad
		_put(n, _box(Vector3(0.022, 0.022, 0.26)), metal, Vector3(0, 0.06, -0.20))
		_put(n, _box(Vector3(0.036, 0.03, 0.14)), wood, Vector3(0, 0.082, -0.20))
		_put(n, _box(Vector3(0.036, 0.14, 0.035)), wood, Vector3(0, 0.02, -0.33))
	_put(n, _box(Vector3(0.028, 0.09 if kind != 2 else 0.12, 0.07)), dark, Vector3(0, -0.005, 0.12), Vector3.ONE, Vector3(-8, 0, 0))  # magazine
	# scope
	_put(n, _cyl(0.016, 0.016, 0.24, 14), dark, Vector3(0, 0.118, 0.07), Vector3.ONE, Vector3(90, 0, 0))
	_put(n, _cyl(0.026, 0.019, 0.07, 14), dark, Vector3(0, 0.118, 0.21), Vector3.ONE, Vector3(-90, 0, 0))
	_put(n, _cyl(0.022, 0.018, 0.05, 14), dark, Vector3(0, 0.118, -0.07), Vector3.ONE, Vector3(90, 0, 0))
	_put(n, _ball(0.021), _mat(Color("6fb8ff"), 0.05, 0.4), Vector3(0, 0.118, 0.238), Vector3(1, 1, 0.3))
	for z in [0.0, 0.13]:
		_put(n, _box(Vector3(0.014, 0.03, 0.02)), dark, Vector3(0, 0.094, z))
	_put(n, _box(Vector3(0.05, 0.01, 0.012)), metal, Vector3(-0.03, 0.062, 0.0))                     # bolt
	_put(n, _ball(0.011), metal, Vector3(-0.056, 0.058, 0.0))
	# muzzle
	var tip := 0.20 + long
	if kind == 2:
		_put(n, _box(Vector3(0.05, 0.036, 0.075)), metal, Vector3(0, 0.062, tip))
	elif kind == 1:
		_put(n, _cyl(0.02, 0.02, 0.2, 14), dark, Vector3(0, 0.062, tip), Vector3.ONE, Vector3(90, 0, 0))
	else:
		_put(n, _cyl(0.017, 0.014, 0.05, 12), metal, Vector3(0, 0.062, tip), Vector3.ONE, Vector3(90, 0, 0))
	var up := int(kit.get("scope", 0))
	if up > 0:      # a longer tube, a wide front glass and its shade
		var big := 1.0 + up * 0.09
		_put(n, _cyl(0.019, 0.019, 0.10 + up * 0.012, 14), dark, Vector3(0, 0.118, 0.15), Vector3.ONE, Vector3(90, 0, 0))
		_put(n, _cyl(0.026 * big, 0.021, 0.09, 16), dark, Vector3(0, 0.118, 0.245 + up * 0.006), Vector3.ONE, Vector3(-90, 0, 0))
		_put(n, _cyl(0.027 * big, 0.027 * big, 0.03 + up * 0.008, 16), dark, Vector3(0, 0.118, 0.305 + up * 0.012), Vector3.ONE, Vector3(90, 0, 0))
		_put(n, _ball(0.024 * big), _mat(Color("ff7a4a") if up >= 4 else Color("6fb8ff"), 0.05, 0.5), Vector3(0, 0.118, 0.30 + up * 0.012), Vector3(1, 1, 0.25))
		_put(n, _cyl(0.012, 0.012, 0.03, 10), metal, Vector3(0, 0.146, 0.07))        # the turret
	if int(kit.get("grips", 0)) > 0:
		var tape := _mat(Color("2a2c30").lerp(Color("c9a24a"), clampf((int(kit.grips) - 3) / 2.0, 0.0, 1.0) * 0.6), 0.95)
		_put(n, _cyl(0.016, 0.019, 0.095, 12), tape, Vector3(0, -0.03, 0.36), Vector3.ONE, Vector3(-8, 0, 0))
		_put(n, _box(Vector3(0.034, 0.012, 0.05)), dark, Vector3(0, 0.014, 0.36))
		_put(n, _box(Vector3(0.034, 0.092, 0.038)), tape, Vector3(0, -0.012, -0.012), Vector3.ONE, Vector3(18, 0, 0))
	if int(kit.get("bipod", 0)) > 0:
		for s in [-1.0, 1.0]:
			_put(n, _cyl(0.006, 0.007, 0.20, 8), dark, Vector3(s * 0.03, -0.005, 0.50), Vector3.ONE, Vector3(68, 0, s * 9.0))
		_put(n, _box(Vector3(0.05, 0.018, 0.03)), dark, Vector3(0, 0.022, 0.42))
	if int(kit.get("barrel", 0)) > 0:
		var lv := int(kit.barrel)
		_put(n, _cyl(0.016, 0.017, long * 0.55, 12), metal, Vector3(0, 0.062, 0.20 + long * 0.30), Vector3.ONE, Vector3(90, 0, 0))
		for i in mini(lv, 4):      # cooling rings
			_put(n, _cyl(0.021, 0.021, 0.012, 12), dark, Vector3(0, 0.062, 0.24 + long * 0.5 + i * 0.03), Vector3.ONE, Vector3(90, 0, 0))
	if str(r.glow) != "":
		var g := _mat(Color(str(r.glow)), 0.3)
		g.emission_enabled = true
		g.emission = Color(str(r.glow))
		g.emission_energy_multiplier = 1.6
		for s in [-1.0, 1.0]:
			_put(n, _box(Vector3(0.003, 0.008, 0.34)), g, Vector3(s * 0.0215, 0.05, 0.27))
			_put(n, _box(Vector3(0.003, 0.02, 0.10)), g, Vector3(s * 0.0185, 0.062, 0.04))
	return n

## Where a held rifle's muzzle is, in the world.
func muzzle() -> Vector3:
	return gun.global_transform * Vector3(0, 0.062, 0.85)

## Runs after the clip each frame: where the rifle goes, then both arms to it.
class ArmIK extends SkeletonModifier3D:
	var woman
	var up := 0.0        # 0 = rifle on the back, 1 = in her hands
	var pitch := 0.0     # aiming up / down, radians

	func _process_modification_with_delta(dt: float) -> void:
		var s := get_skeleton()
		if s == null or woman == null or woman.gun == null:
			return
		var hold: bool = woman.now in ["aim", "crouch_aim", "cheer"]
		up = move_toward(up, 1.0 if hold else 0.0, maxf(dt, 0.001) * 4.0)
		var me: Transform3D = woman._to_me()
		var chest := s.get_bone_global_pose(s.find_bone("spine_03"))
		var rest := s.get_bone_global_rest(s.find_bone("spine_03"))
		# on the back: fixed to the chest bone, barrel up over her left shoulder
		var sling := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)).rotated(Vector3(0, 0, 1), deg_to_rad(-32)), Vector3(-0.09, 1.10, -0.17))
		var back := chest * rest.affine_inverse() * sling
		var sh := s.get_bone_global_pose(s.find_bone("upperarm_r")).origin
		var held: Transform3D
		if woman.now == "cheer":
			held = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-78), deg_to_rad(20), 0)), sh + Vector3(-0.06, 0.46, 0.10))
		else:
			held = Transform3D(Basis.from_euler(Vector3(-pitch, 0, 0)), sh + Vector3(0.075, 0.0, 0.31))
		var g := back.interpolate_with(held, smoothstep(0.0, 1.0, up))
		woman.gun.transform = me * g
		if up <= 0.01:
			return
		_reach(s, "r", g * Vector3(0, -0.02, -0.03), Vector3(-0.5, -1.0, -0.2), up)
		if woman.now == "cheer":
			_reach(s, "l", s.get_bone_global_pose(s.find_bone("upperarm_l")).origin + Vector3(0.20, 0.42, 0.06), Vector3(1.0, -0.2, 0.0), up)
		else:
			_reach(s, "l", g * Vector3(0.015, 0.0, 0.33), Vector3(0.55, -1.0, 0.1), up)
			# cheek to the stock
			var hi := s.find_bone("Head")
			var h := s.get_bone_global_pose(hi)
			h.basis = Basis(Vector3(0, 0, 1), deg_to_rad(9.0) * up) * Basis(Vector3(1, 0, 0), deg_to_rad(6.0) * up) * h.basis
			s.set_bone_global_pose(hi, h)

	## Two-bone reach: shoulder and elbow turn so the wrist lands on `to` (skeleton space).
	func _reach(s: Skeleton3D, side: String, to: Vector3, pole: Vector3, k: float) -> void:
		var iu := s.find_bone("upperarm_" + side)
		var il := s.find_bone("lowerarm_" + side)
		var ih := s.find_bone("hand_" + side)
		var u := s.get_bone_global_pose(iu)
		var l := s.get_bone_global_pose(il)
		var h := s.get_bone_global_pose(ih)
		var a := u.origin.distance_to(l.origin)
		var b := l.origin.distance_to(h.origin)
		to = h.origin.lerp(to, k)
		var d := to - u.origin
		var len := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.003)
		var dir := d.normalized()
		var x := (a * a - b * b + len * len) / (2.0 * len)
		var side_v := (pole - dir * pole.dot(dir)).normalized()
		var elbow := u.origin + dir * x + side_v * sqrt(maxf(0.0, a * a - x * x))
		var qu := Quaternion((l.origin - u.origin).normalized(), (elbow - u.origin).normalized())
		u.basis = Basis(qu) * u.basis
		s.set_bone_global_pose(iu, u)
		l = s.get_bone_global_pose(il)
		h = s.get_bone_global_pose(ih)
		var ql := Quaternion((h.origin - l.origin).normalized(), (u.origin + dir * len - l.origin).normalized())
		l.basis = Basis(ql) * l.basis
		s.set_bone_global_pose(il, l)
