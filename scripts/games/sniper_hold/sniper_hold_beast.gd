extends Node3D

## The Hunt: one animal to look at. The hide (its coat painted on, stripes and spots added here), and for the shot film
## the see-through hide with the skeleton and the organs inside. Its pose comes from a rig (sniper_hold_rig.gd).

const Rig = preload("res://scripts/games/sniper_hold/sniper_hold_rig.gd")
const DIR := "res://games/sniper_hold/beasts/"
const PATS := ["", "stripes", "rosette", "spots", "zebra", "dots", "thin", "flank", "patches", "ringtail"]
const ORGAN_MESH := ["heart", "lung", "liver", "stomach", "guts", "kidney", "brain"]
const ORGAN_COL := {"heart": "d8202c", "lung": "f08a98", "liver": "8a3324", "stomach": "caa078", "guts": "dc9480", "kidney": "96382e", "brain": "f2b4c4"}

const NOISE := """
float h3(vec3 p) { p = fract(p * 0.3183 + vec3(0.11, 0.17, 0.13)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
vec2 cell(vec3 x) {          // distance to the nearest and the second nearest point
	vec3 i = floor(x), f = fract(x); vec2 d = vec2(9.0);
	for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) for (int c = -1; c <= 1; c++) {
		vec3 g = vec3(float(a), float(b), float(c));
		vec3 o = 0.15 + 0.7 * vec3(h3(i + g), h3(i + g + 31.7), h3(i + g + 71.3));
		float l = length(g + o - f);
		if (l < d.x) { d.y = d.x; d.x = l; } else if (l < d.y) d.y = l;
	}
	return d;
}
vec3 coat(vec3 base, vec3 p, float m, int kind, vec3 ink, float scl, float low) {
	float side = abs(p.z);
	float k = 0.0;
	if (kind == 1) {            // tiger: thin leaning bars that fade out
		float w = n3(p * 5.0) * 1.7 + n3(p * 11.0) * 0.5;
		float s = sin(p.x * 34.0 * scl + (p.y - 0.7) * 5.0 + w * 2.6);
		k = smoothstep(0.52, 0.72, s - 0.35 * n3(p * vec3(3.0, 9.0, 3.0)));
	} else if (kind == 2) {     // jaguar, leopard: broken rings
		vec2 c = cell(vec3(p.xy, side) * 11.5 / scl);
		float ring = smoothstep(0.20, 0.27, c.x) * smoothstep(0.46, 0.38, c.x);
		ring *= smoothstep(0.22, 0.40, n3(vec3(p.xy, side) * 24.0));
		k = ring;
		base = mix(base, base * vec3(0.80, 0.68, 0.55), smoothstep(0.30, 0.20, c.x) * m);
	} else if (kind == 3) {     // lynx: small dark spots
		k = smoothstep(0.30, 0.20, cell(vec3(p.xy, side) * 13.0 / scl).x) * 0.8;
	} else if (kind == 4) {     // zebra: broad bars, lying down over the rump
		float r = smoothstep(-0.15, -0.55, p.x);
		float w = n3(p * 4.0) * 1.6;
		float a = mix(p.x * 42.0, p.y * 36.0 - p.x * 14.0, r);
		if (p.y < 0.52) a = p.y * 62.0;
		k = smoothstep(-0.12, 0.12, sin(a * scl + w * 2.0));
	} else if (kind == 5) {     // sika: white dots
		k = smoothstep(0.24, 0.16, cell(vec3(p.xy, side) * vec3(10.0, 11.0, 10.0) / scl).x) * 0.9;
	} else if (kind == 6) {     // kudu, gnu: a few thin lines down the side
		float s = sin(p.x * 30.0 * scl + n3(p * 4.0) * 1.4);
		k = smoothstep(0.93, 0.985, s) * 0.85;
	} else if (kind == 7) {     // springbok: a dark band low on the side
		float y = p.y - low - 0.105 - p.x * 0.05 + (n3(p * 9.0) - 0.5) * 0.03;
		k = smoothstep(0.045, 0.025, abs(y));
	} else if (kind == 8) {     // giraffe: patches with pale seams
		vec2 c = cell(p * vec3(5.2, 5.2, 6.0) * scl * 2.2);
		k = smoothstep(0.05, 0.12, c.y - c.x);
	} else if (kind == 9) {     // ringed tail
		k = smoothstep(0.0, 0.3, sin((p.x + p.y) * 46.0));
	}
	return mix(base, ink, k * m);
}
"""

const HIDE := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform int pat = 0;
uniform vec3 pc : source_color;
uniform float ps = 1.0;
uniform float belly = 0.5;
uniform vec3 lit : source_color = vec3(1.0);       // 1 = in the sun
varying vec3 rp;
varying float mk;
varying float under;
""" + NOISE + """
void vertex() { rp = vec3(UV, UV2.x); mk = UV2.y; under = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	vec3 b = COLOR.rgb * COLOR.rgb * (COLOR.rgb * 0.305 + 0.682) + COLOR.rgb * 0.0125;
	float far = smoothstep(4.0, 0.6, length(fwidth(rp)) * 160.0);
	float fur = n3(rp * vec3(26.0, 60.0, 60.0)) * 0.6 + n3(rp * vec3(90.0, 190.0, 190.0)) * 0.4;
	b = coat(b, rp, mk, pat, pc, ps, belly);
	// hair lies along the body: fine streaks, and a coat that is not the same all over
	float hair = n3(rp * vec3(34.0, 210.0, 210.0));
	b *= 0.80 + 0.40 * mix(0.5, fur * 0.55 + hair * 0.45, far);
	b *= 0.90 + 0.20 * n3(rp * vec3(5.0, 7.0, 7.0));
	b = mix(vec3(dot(b, vec3(0.3, 0.55, 0.15))), b, 0.80);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	b *= 0.80 + 0.20 * smoothstep(-0.9, 0.1, under);                    // the belly gets less of the sky
	ALBEDO = b * (1.0 + rim * 0.7) * lit;
	EMISSION = (b * rim * 0.16 + vec3(0.030, 0.034, 0.042) * (0.35 + 0.65 * smoothstep(-0.6, 0.9, under)) * (0.5 + rim)) * lit;                                    // light caught in the hairs of its outline
	ROUGHNESS = 0.80;
	SPECULAR = 0.24;
}
"""

const GHOST := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_schlick_ggx;
uniform int pat = 0;
uniform vec3 pc : source_color;
uniform float ps = 1.0;
uniform float belly = 0.5;
uniform float ghost = 1.0;          // 0 solid .. 1 see-through
uniform vec4 edge : source_color = vec4(0.62, 0.88, 1.0, 1.0);
varying vec3 rp;
varying float mk;
""" + NOISE + """
void vertex() { rp = vec3(UV, UV2.x); mk = UV2.y; }
void fragment() {
	vec3 b = COLOR.rgb * COLOR.rgb;
	b = coat(b, rp, mk, pat, pc, ps, belly);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
	ALBEDO = mix(b, mix(b, edge.rgb, 0.35), ghost);
	EMISSION = edge.rgb * rim * 0.55 * ghost;
	ALPHA = mix(1.0, 0.13 + 0.60 * rim, ghost);
	ROUGHNESS = 0.8;
}
"""

const ORGAN := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform vec3 col : source_color;
uniform float glow = 0.0;
uniform float ivory = 0.0;          // 1 = this is the skeleton (one shader for both: each one more is a second of loading)
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col * (0.75 + 0.5 * COLOR.r);
	EMISSION = col * (0.12 + rim * 0.25) + mix(col, vec3(1.0, 0.95, 0.8), 0.35) * glow;
	ROUGHNESS = 0.35;
	if (ivory > 0.5) {
		ALBEDO = COLOR.rgb * COLOR.rgb * vec3(0.92, 0.85, 0.72) * (1.0 - 0.45 * rim);          // old bone, darker as it turns away
		EMISSION = COLOR.rgb * vec3(0.07, 0.08, 0.10);
		ROUGHNESS = 0.7;
	}
}
"""

const LUNG := """
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_schlick_ggx;
uniform vec3 col : source_color;
uniform float glow = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = col * (0.75 + 0.5 * COLOR.r);
	EMISSION = col * (0.12 + rim * 0.3) + mix(col, vec3(1.0, 0.95, 0.8), 0.35) * glow;
	ALPHA = clamp(0.42 + rim * 0.5 + glow * 0.3, 0.0, 0.92);
	ROUGHNESS = 0.4;
}
"""

static var _sh: Dictionary = {}
static var _split: Dictionary = {}
static var _organs: Array = []

var rig: Rig
var skel := Skeleton3D.new()
var hide_mesh := MeshInstance3D.new()
var bones: MeshInstance3D
var ghost_mat: ShaderMaterial
var hide_mat: ShaderMaterial
var parts: Dictionary = {}          # organ key -> MeshInstance3D
var xray := 0.0
var dark: ShaderMaterial            # its shadow, a second skin laid flat on the ground (null where real shadows are drawn)
var _own := false

static func shader(name: String, code: String) -> Shader:
	if not _sh.has(name):
		var s := Shader.new()
		s.code = code
		_sh[name] = s
	return _sh[name]

## The hide and the bones as meshes of their own. The files are packed small (half the size); a mesh that bends must not be,
## so it is unpacked here, coarser levels and all.
static func meshes(id: String) -> Array:
	if not _split.has(id):
		var m: ArrayMesh = load(DIR + id + ".res")
		var o := []
		for i in 2:
			var a := ArrayMesh.new()
			var arr := m.surface_get_arrays(i)
			arr[Mesh.ARRAY_TANGENT] = null
			var lods := {}
			for l in RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []):
				var raw: PackedByteArray = l.index_data
				var idx := PackedInt32Array()
				idx.resize(raw.size() / 2)
				for k in idx.size():
					idx[k] = raw.decode_u16(k * 2)
				lods[float(l.edge_length)] = idx
			a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
			o.append(a)
		_split[id] = o
	return _split[id]

static func forget() -> void:
	_split.clear()
	_organs.clear()

static func organ_mesh(i: int) -> ArrayMesh:
	if _organs.is_empty():
		var m: ArrayMesh = load(DIR + "organs.res")
		for k in ORGAN_MESH.size():
			var a: ArrayMesh = m.duplicate()
			for s in range(ORGAN_MESH.size() - 1, -1, -1):
				if s != k:
					a.surface_remove(s)
			_organs.append(a)
	return _organs[i]

func setup(id: String, r: Rig = null) -> void:
	rig = r
	if rig == null:
		rig = Rig.new()
		rig.setup(id)
		_own = true
	for i in 20:
		skel.add_bone("b%d" % i)
	for i in 20:
		var p: int = Rig.PARENT[i]
		if p >= 0:
			skel.set_bone_parent(i, p)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, rig.rest[i] - (rig.rest[p] if p >= 0 else Vector3.ZERO)))
	skel.reset_bone_poses()
	add_child(skel)
	hide_mat = _paint("hide", HIDE)
	hide_mesh.mesh = meshes(id)[0]
	hide_mesh.material_override = hide_mat
	skel.add_child(hide_mesh)
	hide_mesh.skeleton = NodePath("..")
	hide_mesh.skin = skel.create_skin_from_rest_transforms()
	hide_mesh.extra_cull_margin = rig.h
	sync()

func throw_shadow(m: ShaderMaterial) -> void:
	dark = m

## `sun` 0..1 at its feet, `shade` = the light left in the shade, `foot` / `up` = the ground it stands on.
func light(sun: float, shade: Color, foot: Vector3, up: Vector3, near: bool) -> void:
	hide_mat.set_shader_parameter("lit", shade.lerp(Color.WHITE, sun))
	if dark == null:
		return
	var k := (0.62 * smoothstep(0.1, 0.8, sun)) if near and xray <= 0.0 else 0.0
	hide_mesh.material_overlay = dark if k > 0.02 else null
	if k > 0.02:
		dark.set_shader_parameter("foot", foot)
		dark.set_shader_parameter("nrm", up)
		dark.set_shader_parameter("power", k)

func _paint(name: String, code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(name, code)
	m.set_shader_parameter("pat", maxi(PATS.find(rig.info.pat), 0))
	var c := Color(rig.info.pc)
	m.set_shader_parameter("pc", c)
	m.set_shader_parameter("ps", float(rig.info.ps))
	m.set_shader_parameter("belly", float(rig.info.belly))
	return m

## Puts the skeleton where the rig says.
func sync() -> void:
	for i in 20:
		skel.set_bone_pose_rotation(i, rig.loc[i].get_rotation_quaternion())
	skel.set_bone_pose_position(0, rig.rest[0] + rig.root_off)
	for k in parts:
		var o: Array = rig.info.organs[k]
		var t := rig.moved(int(o[3])) * Transform3D(Basis(Vector3.BACK, float(o[2])), Rig.v3(o[0]))
		var s := Rig.v3(o[1])
		if parts[k].has_meta("beat"):
			s *= 1.0 + 0.10 * float(parts[k].get_meta("beat"))
		parts[k].transform = t * Transform3D(Basis.from_scale(s), Vector3.ZERO)

## 0 = the living animal, 1 = the hide turned to glass with the skeleton and the organs inside.
func set_xray(v: float) -> void:
	xray = v
	if v > 0.0:
		hide_mesh.material_overlay = null
	if v <= 0.0:
		hide_mesh.material_override = hide_mat
		if bones:
			bones.visible = false
		for k in parts:
			parts[k].visible = false
		return
	if ghost_mat == null:
		ghost_mat = _paint("ghost", GHOST)
		bones = MeshInstance3D.new()
		bones.mesh = meshes(rig.id)[1]
		var bm := ShaderMaterial.new()
		bm.shader = shader("organ", ORGAN)
		bm.set_shader_parameter("ivory", 1.0)
		bones.material_override = bm
		skel.add_child(bones)
		bones.skeleton = NodePath("..")
		bones.skin = hide_mesh.skin
		bones.extra_cull_margin = rig.h
		bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in rig.info.organs:
			var n: String = "lung" if k.begins_with("lung") else ("kidney" if k.begins_with("kidney") else k)
			var mi := MeshInstance3D.new()
			mi.mesh = organ_mesh(ORGAN_MESH.find(n))
			var om := ShaderMaterial.new()
			om.shader = shader("lung", LUNG) if n == "lung" else shader("organ", ORGAN)
			om.render_priority = -1 if n == "lung" else 0
			om.set_shader_parameter("col", Color(ORGAN_COL[n]))
			mi.material_override = om
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			parts[k] = mi
		sync()
	hide_mesh.material_override = ghost_mat
	ghost_mat.set_shader_parameter("ghost", v)
	bones.visible = v > 0.10              # not while the hide is still solid: a bent joint would look out of it
	for k in parts:
		parts[k].visible = v > 0.10

func glow(organ: String, v: float) -> void:
	for k in parts:
		var on := Rig._organ(k) == organ
		parts[k].material_override.set_shader_parameter("glow", v if on else 0.0)
		parts[k].set_meta("beat", v if on else 0.0)
