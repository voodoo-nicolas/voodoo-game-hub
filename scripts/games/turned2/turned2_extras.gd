extends Node3D

## Turned (3D): what lives in a place besides its walls and its people: the golden lights over the things of the
## mission, the real mirror in the bathroom, the shopkeeper's lamp, the things people hold while they talk, the
## carriage horse and the street dog, chimney smoke and the sounds of the place.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Market = preload("res://scripts/games/turned2/turned2_market.gd")
const BEASTS := "res://games/turned2/beasts/"

const MOTE := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform float clock = 0.0;
uniform float k = 1.0;
varying float v_d;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	v_d = length(CAMERA_POSITION_WORLD - w);
	VERTEX *= clamp(v_d * 0.22, 0.55, 3.2);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float beat = 0.82 + 0.18 * sin(clock * 2.4);
	float core = smoothstep(0.11 * beat, 0.03, r);
	float glow = pow(max(0.0, 1.0 - r), 3.0) * 0.55 * beat;
	float ray = pow(max(0.0, 1.0 - abs(p.x) * 26.0), 2.0) * pow(max(0.0, 1.0 - abs(p.y)), 1.6);
	ray += 0.6 * pow(max(0.0, 1.0 - abs(p.y) * 30.0), 2.0) * pow(max(0.0, 1.0 - abs(p.x) * 1.6), 2.0);
	float sp = 0.0;
	for (int i = 0; i < 5; i++) {            // sparks that rise round it
		float f = float(i);
		float t = fract(clock * 0.21 + f * 0.2);
		vec2 q = vec2(sin(f * 2.4 + clock * 0.9) * 0.26 * (0.4 + t), mix(-0.25, 0.85, t) * -1.0);
		sp += smoothstep(0.045, 0.0, length(p - q)) * sin(t * PI);
	}
	vec3 gold = vec3(1.0, 0.72, 0.28);
	ALBEDO = (gold * (glow + ray * 0.7 + sp) + vec3(1.0, 0.93, 0.74) * core * 1.8) * k;
}
"

const GLASS := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D view : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float on = 0.0;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // the piece of the glass that the reflection covers
void fragment() {
	vec2 uv = (UV - part.xy) / part.zw;
	uv.x = 1.0 - uv.x;
	float n = texture(noise_tex, UV * vec2(1.4, 1.9)).r;
	vec3 seen = on > 0.5 ? textureLod(view, uv, 0.0).rgb : vec3(0.0);      // (never read before it is drawn: it holds whatever the chip's memory held)
	vec2 e = min(UV, 1.0 - UV);
	float old = smoothstep(0.09, 0.0, min(e.x, e.y) + (n - 0.5) * 0.10);        // the silver goes dark at the edges
	float spots = smoothstep(0.78, 0.9, n) * 0.5;
	vec3 c = mix(vec3(0.05, 0.055, 0.055), seen * vec3(0.93, 0.98, 0.96), on);
	c = mix(c, vec3(0.03, 0.028, 0.024), clamp(old * 0.85 + spots * 0.6, 0.0, 1.0));
	ALBEDO = c + vec3(0.010, 0.012, 0.012);
}
"

const SMOKE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec3 col = vec3(0.30, 0.31, 0.32);
varying float v_a;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	v_a = COLOR.a;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = col;
	ALPHA = pow(max(0.0, 1.0 - r), 1.6) * v_a * 0.5;
}
"

## Mist that lies on the water: thick before the sun is up, thin by day. It only covers the canal, so it costs next to nothing.
const MIST := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 col = vec3(0.3);
uniform float k = 0.3;
uniform float clock = 0.0;
uniform float seed = 0.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = texture(noise_tex, wp.xz * vec2(0.021, 0.037) + vec2(clock * 0.0052 + seed, clock * 0.0014)).r;
	float b = texture(noise_tex, wp.xz * vec2(0.055, 0.083) - vec2(clock * 0.0085, clock * 0.0021 + seed)).r;
	vec2 e = smoothstep(vec2(0.0), vec2(0.07, 0.24), UV) * smoothstep(vec2(1.0), vec2(0.93, 0.76), UV);
	float near = smoothstep(1.5, 6.0, length(VERTEX));
	ALBEDO = col;
	ALPHA = clamp(smoothstep(0.42, 1.02, a * 0.75 + b * 0.55) * e.x * e.y * near * k, 0.0, 0.9);
}
"
## Birds over the roofs by day, bats round the lamps by night: a flock is one drawing, the shader flies it.
const FLOCK := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
uniform float clock = 0.0;
uniform vec3 mid = vec3(0.0);
uniform vec3 wide = vec3(20.0, 4.0, 16.0);
uniform float size = 0.5;
uniform float fast = 0.25;
uniform float flit = 0.0;           // 1: a bat, never straight on
uniform vec3 tone = vec3(0.02);
vec3 way(float t, float id) {
	float a = t * fast * (1.0 + 0.10 * sin(id * 5.3)) + id * mix(0.30, 1.9, flit);
	float r = 0.62 + 0.30 * sin(t * 0.13 + id * 1.7) + 0.08 * sin(t * 0.41 + id * 3.1);
	vec3 p = mid + vec3(cos(a) * r * wide.x, sin(t * 0.23 + id * 2.3) * wide.y, sin(a) * r * wide.z);
	return p + flit * vec3(sin(t * 3.3 + id * 7.0) + 0.5 * sin(t * 7.1 + id), 0.55 * sin(t * 5.1 + id * 4.0), cos(t * 2.7 + id * 5.0) + 0.5 * cos(t * 6.3 + id * 2.0)) * 0.9;
}
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 v = VERTEX;
	vec3 p = way(clock, id);
	vec3 f = normalize(way(clock + 0.10, id) - p + vec3(0.0001));
	vec3 s = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 u = cross(f, s);
	float beat = sin(clock * mix(8.0, 21.0, flit) + id * 2.1) * mix(smoothstep(-0.5, 0.4, sin(clock * 0.7 + id * 3.0)), 1.0, flit);
	float w = abs(v.x);
	float far = max(1.0, length(p - CAMERA_POSITION_WORLD) / 42.0);
	VERTEX = p + (s * v.x * (1.0 - 0.22 * abs(beat) * w) + f * v.z + u * (w * w * (0.62 * beat + 0.16) - 0.10 * w)) * size * far;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() { ALBEDO = tone; }
"
## place: [night?, middle, how wide it flies, how many, wing in metres, speed, colour]
const FLOCKS := {
	"street": [[false, Vector3(-42.6, 27.0, 25.0), Vector3(26.0, 3.5, 20.0), 17, 0.42, 0.22, Color(0.035, 0.040, 0.050)], [false, Vector3(104.0, 25.0, -28.0), Vector3(20.0, 4.0, 16.0), 13, 0.42, 0.26, Color(0.035, 0.040, 0.050)],
		[true, Vector3(-30.0, 8.2, 26.0), Vector3(17.0, 1.6, 11.0), 9, 0.21, 0.42, Color(0.004, 0.005, 0.008)], [true, Vector3(110.0, 8.6, -9.0), Vector3(13.0, 1.8, 10.0), 8, 0.21, 0.45, Color(0.004, 0.005, 0.008)]],
	"harbor": [[false, Vector3(50.0, 9.5, 14.0), Vector3(27.0, 3.2, 12.0), 11, 0.55, 0.20, Color(0.62, 0.64, 0.64)], [true, Vector3(46.0, 7.6, 0.0), Vector3(20.0, 1.4, 6.0), 7, 0.21, 0.40, Color(0.004, 0.005, 0.008)]],
}
## Where: [middle, size]
const WATERS := {"street": [[Vector3(-30.0, -0.95, 48.8), Vector2(74.0, 12.4)]], "harbor": [[Vector3(50.0, -1.05, 24.0), Vector2(150.0, 38.0)]],
	"sewer": [[Vector3(40.0, 0.34, 30.0), Vector2(24.0, 24.0)]]}

## What people do with their hands, line by line: "scene:node" -> [who, action, ...]. Points are in the
## person's own space (x to their left, y up, z ahead).
const ACTS := {
	"coat:left": [["you", "show", "matchbox"]],
	"coat:right": [["you", "read", "note"]],
	"coat:right2": [["you", "read", "note"]],
	"coat:menu": [["you", "drop"]],
	"coat_grab:g1": [["you", "touch"]],
	"coat_grab:g1b": [["you", "touch"]],
	"coat_grab:g2": [["you", "show", "watch"]],
	"coat_grab:g3": [["you", "show", "watch"]],
	"follower_grab:n1": [["you", "collar"]],
	"follower_grab:n2": [["you", "rest"]],
	"follower_grab:s5": [["witness", "ask"]],
	"follower_grab:s6": [["you", "rest"], ["witness", "read", "note"]],
	"follower_grab:s7": [["witness", "both", "note"]],
	"follower_grab:s8": [["witness", "both", "note"]],
	"follower_grab:s10": [["witness", "drop"]],
	"witness_matches:n1": [["you", "give", "matchbox"]],
	"witness_matches:n2": [["you", "drop"], ["witness", "read", "matchbox"]],
	"witness_matches:n3": [["witness", "read", "matchbox"]],
	"witness_matches:n4": [["you", "pocket"]],
	"witness_matches:n5": [["witness", "drop"], ["you", "rest"]],
	"shop_visit:n4": [["witness", "give", "matchbox"]],
	"shop_visit:n6": [["witness", "drop"]],
	"shop_visit:n8": [["you", "brow"], ["", "dizzy", 0.8]],
	"shop_visit:n9": [["you", "brow"], ["", "dizzy", 0.7]],
	"shop_visit:n10": [["you", "rest"]],
	"shop_visit:n12": [["shopkeeper", "give", "glass"], ["", "dizzy", 0.75]],
	"shop_visit:n13": [["shopkeeper", "drop"], ["you", "drink", "glass"], ["", "dizzy", 1.0]],
	"storeroom_wake:n1": [["", "dizzy", 0.7]],
	"storeroom_wake:n2": [["", "dizzy", 0.35]],
	"storeroom_wake:n3": [["", "dizzy", 0.0]],
	"storeroom_wake:n5": [["shopkeeper", "ask"]],
	"storeroom_wake:n6": [["shopkeeper", "rest"]],
	"watch_show:n1": [["you", "pocket"]],
	"watch_show:n2": [["you", "give", "watch"]],
	"watch_show:n3": [["you", "let_fall", "watch"], ["", "burn"]],
	"watch_show:n4": [["you", "palm"]],
	"watch_show:n5": [["you", "palm"], ["shopkeeper", "pick"]],
	"watch_show:n6": [["shopkeeper", "show", "watch"]],
	"watch_show:n7": [["you", "rest"], ["shopkeeper", "show", "watch"]],
	"watch_show:n8": [["shopkeeper", "drop"]],
	"branch_arm:n4": [["shopkeeper", "cover"]],
	"branch_arm:see3": [["shopkeeper", "back"]],
	"branch_arm:cloth": [["shopkeeper", "cover"]],
	"branch_arm:end1": [["shopkeeper", "rest"]],
	"old_man:m1": [["oldman", "lift", "lamp"]],
	"old_man:m2": [["oldman", "drop"]],
	"old_man:w1": [["shopkeeper", "ask"]],
	"old_man:w2": [["shopkeeper", "rest"]],
	"old_man:w3": [["oldman", "touch"]],
	"old_man:w4": [["oldman", "rest"]],
	"old_man:b5": [["oldman", "ask"]],
	"old_man:b6": [["oldman", "rest"]],
	"old_man_talk:q2": [["you", "neck"]],
	"old_man_talk:q3": [["you", "rest"]],
	"shop_list:n10": [["shopkeeper", "give", "page"]],
	"shop_list:n11": [["shopkeeper", "drop"], ["you", "read", "page"]],
	"shop_list:n12": [["you", "drop"]],
	"shop_list:n15": [["shopkeeper", "give", "bundle"]],
	"shop_list:n16": [["shopkeeper", "drop"]],
	"home_garlic:n4": [["witness", "show", "garlic"]],
	"home_garlic:n6": [["witness", "show", "garlic"]],
	"home_garlic:p1": [["witness", "give", "garlic"]],
	"home_garlic:p2": [["witness", "drop"]],
	"home_garlic_eat:g1": [["you", "drink", "clove"], ["", "burn"]],
	"home_garlic_eat:g2": [["you", "drop"]],
	"home_garlic_eat:g7": [["you", "read", "page"]],
	"home_garlic_eat:g8": [["you", "show", "page"]],
	"home_garlic_eat:g9": [["you", "drop"]],
	"healer:n9": [["you", "give", "page"]],
	"healer:n10": [["you", "rest"]],
	"healer:n13": [["healer", "ask"]],
	"healer:n17": [["healer", "rest"]],
	"healer:n21": [["healer", "ask"]],
	"healer:n31": [["healer", "rest"]],
	"healer:n34": [["you", "drink", "leaf"], ["", "burn"]],
	"healer:n35": [["you", "read", "page"]],
	"healer:n36": [["you", "drop"]],
	"clerk_again:n24": [["clerk", "ask"]],
	"visit:n4": [["thin", "ask"]],
	"visit:n5": [["thin", "rest"]],
	"visit:n30": [["thin", "ask"]],
	"visit:n34": [["thin", "rest"]],
	"lesson:n1": [["thin", "ask"]],
	"lesson:n2": [["thin", "rest"]],
}

const POINTS := {
	"give": Vector3(-0.08, 1.16, 0.52), "ask": Vector3(-0.12, 1.12, 0.48), "show": Vector3(-0.07, 1.16, 0.33),
	"read": Vector3(-0.05, 1.20, 0.30), "collar": Vector3(-0.06, 1.30, 0.56), "brow": Vector3(-0.05, 1.56, 0.15),
	"pocket": Vector3(-0.22, 0.95, 0.08), "drink": Vector3(-0.02, 1.44, 0.16), "palm": Vector3(-0.10, 1.14, 0.30),
	"cover": Vector3(0.16, 1.05, 0.24), "touch": Vector3(-0.10, 1.05, 0.50),
	"lift": Vector3(-0.10, 1.66, 0.46),
}

const AMBIENCE := {
	"house": [["wind", -23.0]],              # no clock and no fire: hers have both stopped
	"street": [["wind", -21.0]],
	"bar": [["fire", -20.0], ["chatter", -17.0]],
	"bakery": [["fire", -20.0]],
	"cigar_shop": [["rain", -29.0], ["clock", -24.0]],
	"harbor": [["rain", -16.0], ["water", -17.0]],
	"night_road": [["wind", -18.0], ["leaves", -24.0]],
	"priest_house": [["fire", -17.0], ["wind", -27.0]],
	"greenhouse": [["wind", -23.0], ["leaves", -27.0]],
	"apothecary": [["fire", -21.0], ["clock", -25.0]],
	"church": [["wind", -26.0]],
	"works": [["wind", -24.0]],
	"hill": [["wind", -18.0], ["leaves", -27.0]],
	"rail": [["wind", -20.0]],
	"sewer": [["water", -15.0], ["wind", -30.0]],
}

var world                            # turned2_world.gd
var dizzy := 0.0                     # the room tilts (0..1): the screen shader and the camera take it from here
var _dizzy_to := 0.0
var _marks: Array = []               # [MeshInstance3D, OmniLight3D or null, base Vector3]
var _mote: ShaderMaterial
var _here: Node3D                    # everything that belongs to the place
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _glass: ShaderMaterial
var _mirror_full := 0          # pictures of the room since the glass was last blank
var _mirror_n := 0
var _beasts: Array = []              # {"node", "ap", "path", "i", "wait", "yaw"}
var _loops: Array = []
var _props := {}                     # name -> Mesh parts, built once
var _call_t := 14.0                  # until the next far-off sound
var _burn := 0.0

func _ready() -> void:
	_mote = ShaderMaterial.new()
	_mote.shader = Mats.shader(MOTE)
	_here = Node3D.new()
	add_child(_here)

func clear() -> void:
	for c in _here.get_children():
		c.queue_free()
	_mirror = null
	_mirror_cam = null
	_glass = null
	_beasts = []
	_flocks = []
	_loops = []
	_mist = []
	set_marks([])

func fill(area) -> void:
	if not area.mirror.is_empty():
		_make_mirror(area.mirror)
	if area.id == "street":
		if area.spots.has("horse"):
			_beast("Horse", 2.05, area.spots["horse"][0], area.spots["horse"][1], PackedVector3Array())
		if area.spots.has("horse2"):                        # the cab's
			_beast("Horse", 2.05, area.spots["horse2"][0], area.spots["horse2"][1], PackedVector3Array())
		if area.paths.has("dog") and not world.act2.city.duke_away():
			_beast("Husky", 0.74, area.paths["dog"][0], 0.0, area.paths["dog"])
	if area.id == "harbor" and area.spots.has("horse2"):
		_beast("Horse", 2.05, area.spots["horse2"][0], area.spots["horse2"][1], PackedVector3Array())
	for i in area.smoke.size():
		if world.level > 0 or i % 3 == 0:
			_chimney(area.smoke[i])
	for q in WATERS.get(area.id, []):
		for i in [1, 2, 3, 3][world.level]:
			var sheet := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = q[1]
			sheet.mesh = pm
			var fm := ShaderMaterial.new()
			fm.shader = Mats.shader(MIST)
			fm.set_shader_parameter("noise_tex", world.mats.noise)
			fm.set_shader_parameter("seed", i * 0.37)
			sheet.material_override = fm
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheet.position = q[0] + Vector3(0, i * 0.06 - 0.10, 0)      # (low: the name on the barge stands above it)
			_here.add_child(sheet)
			_mist.append([sheet, fm])
	for q in FLOCKS.get(area.id, []):
		_flock(q)
	for q in AMBIENCE.get(area.id, []):
		if q[0] == "clock" and area.id == "cigar_shop" and world.engine.has_flag("watch_broken"):
			continue                                         # (his clock on the wall was taken for her broken watch, owner 2027-01-02)
		_loops.append(TSfx.loop(_here, q[0], q[1]))

var _flocks: Array = []              # [the drawing, its material, at night?]
static var _wing: ArrayMesh = null
func _flock(q: Array) -> void:
	if _wing == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in [-1.0, 1.0]:                                # two joints to a wing, so it bends
			for t in [[Vector3(0, 0, 0.30), Vector3(s * 0.52, 0, 0.26), Vector3(0, 0, -0.22)], [Vector3(s * 0.52, 0, 0.26), Vector3(s * 0.50, 0, -0.10), Vector3(0, 0, -0.22)],
					[Vector3(s * 0.52, 0, 0.26), Vector3(s, 0, -0.02), Vector3(s * 0.50, 0, -0.10)]]:
				for p in t:
					st.add_vertex(p)
		for t in [[Vector3(-0.09, 0, 0.1), Vector3(0, 0, 0.62), Vector3(0.09, 0, 0.1)], [Vector3(-0.09, 0, 0.1), Vector3(0.09, 0, 0.1), Vector3(0, 0, -0.3)], [Vector3(0, 0, -0.2), Vector3(-0.15, 0, -0.62), Vector3(0.15, 0, -0.62)]]:
			for p in t:
				st.add_vertex(p)
		_wing = st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _wing
	mm.instance_count = q[3]
	for i in q[3]:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var m := ShaderMaterial.new()
	m.shader = Mats.shader(FLOCK)
	var u := {"mid": q[1], "wide": q[2], "size": q[4], "fast": q[5], "flit": 1.0 if q[0] else 0.0, "tone": Vector3(q[6].r, q[6].g, q[6].b)}
	for k in u:
		m.set_shader_parameter(k, u[k])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(q[1] - q[2] - Vector3.ONE * 4.0, (q[2] + Vector3.ONE * 4.0) * 2.0)
	_here.add_child(n)
	_flocks.append([n, m, q[0]])

func _tick_flocks() -> void:
	var h: float = world.clock.hour
	for q in _flocks:
		q[0].visible = (h > 18.6 or h < 5.4) if q[2] else (h > 6.4 and h < 18.2)
		if q[0].visible:
			q[1].set_shader_parameter("clock", fmod(world._t, 3141.0))

# ---------------------------------------------------------------- the golden lights

func set_marks(pts: Array) -> void:
	for m in _marks:
		m[0].queue_free()
		if m[1] != null:
			m[1].queue_free()
	_marks = []
	for p in pts:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		mi.mesh = q
		mi.material_override = _mote
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var o: OmniLight3D = null
		if world.level > 0:
			o = OmniLight3D.new()
			o.light_color = Color(1.0, 0.74, 0.34)
			o.light_energy = 0.55
			o.omni_range = 1.7
			o.shadow_enabled = false
			add_child(o)
		_marks.append([mi, o, p])

# ---------------------------------------------------------------- the mirror

func _make_mirror(m: Dictionary) -> void:
	_mirror = SubViewport.new()
	var tall: int = [250, 440, 760, 1024][world.level]
	_mirror.size = Vector2i(int(tall * m.w / m.h), tall)
	_mirror.use_hdr_2d = true
	_mirror.positional_shadow_atlas_size = [0, 1024, 2048, 4096][world.level]
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_here.add_child(_mirror)
	_mirror_cam = Camera3D.new()
	_mirror.add_child(_mirror_cam)
	_mirror_cam.current = true
	_glass = ShaderMaterial.new()
	_glass.shader = Mats.shader(GLASS)
	_glass.set_shader_parameter("view", _mirror.get_texture())
	_mirror_full = 0
	_mirror_n = 0
	_glass.set_shader_parameter("noise_tex", world.mats.noise)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(m.w, m.h)
	mi.mesh = q
	mi.material_override = _glass
	mi.position = m.at
	mi.rotation.y = m.get("yaw", 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_here.add_child(mi)

## A thing or a light that goes when she leaves the place.
func put(n: Node3D) -> void:
	_here.add_child(n)

func _tick_mirror() -> void:
	if _mirror == null:
		return
	var m: Dictionary = world.area.mirror
	var at: Vector3 = m.at
	var c: Vector3 = world.rig.cam.global_position
	var near := c.z - at.z
	var cam: Camera3D = world.rig.cam
	var close: bool = world.mode == "closeup"
	var far := c.distance_to(at)
	var seen: bool = near > 0.12 and far < 6.2 and absf(c.y - at.y) < 2.4       # (from every corner of the bathroom)
	if seen and not close:                       # its middle alone is not enough: up close you look past it, and the glass froze
		seen = false
		for q in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
			seen = seen or cam.is_position_in_frustum(at + Vector3(q.x * m.w, q.y * m.h, 0.0))
	if not seen:
		_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_blank()
		return
	var tall: int = [250, 440, 760, 1024][world.level]
	var size := Vector2(m.w, m.h)
	var mid := at
	if close:                                    # the glass fills the picture now: only the piece in view, but sharp
		tall = [400, 620, 900, 1200][world.level]
		var f := -cam.global_basis.z
		mid = c + f * (near / maxf(0.2, -f.z))
		var hh := near * tan(deg_to_rad(cam.fov) * 0.5) * 1.15
		size = Vector2(hh * 2.0 * 16.0 / 9.0, hh * 2.0)
		var wide := cam.get_viewport().get_visible_rect().size
		if wide.y > 0.0 and wide.x / wide.y > 1.7:
			size.x = size.y * wide.x / wide.y
	var px := Vector2i(int(tall * size.x / size.y), tall)
	if (_mirror.size - px).length_squared() > 8:
		_mirror.size = px
		_blank()                                   # (a new size is new memory)
	if _mirror_cam.environment == null:
		var e: Environment = world.look.env.duplicate()
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.0
		e.glow_enabled = false
		e.adjustment_enabled = false
		e.sdfgi_enabled = false
		e.volumetric_fog_enabled = false
		e.ssr_enabled = false
		_mirror_cam.environment = e
	_mirror_n += 1
	if _mirror_full < 2 or _mirror_n % (1 if world.level > 0 else (2 if far < 3.0 else 3)) == 0:
		_mirror_cam.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, c.y, 2.0 * at.z - c.z))
		_mirror_cam.set_frustum(size.y, Vector2(-(mid.x - c.x), mid.y - c.y), near, 30.0)
		_glass.set_shader_parameter("part", Vector4((mid.x - at.x - size.x * 0.5) / m.w + 0.5, (at.y - mid.y - size.y * 0.5) / m.h + 0.5, size.x / m.w, size.y / m.h))
		_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
		_mirror_full += 1
		if _mirror_full == 2:                          # (asked for a picture ago, so now it is there)
			_glass.set_shader_parameter("on", 1.0)

## The glass is dull until the next picture of the room is in it. Owner 2027-01-02: coloured garbage in the bathroom mirror. It was
## the memory of a picture nobody had drawn yet.
func _blank() -> void:
	if _mirror_full > 0:
		_mirror_full = 0
		_glass.set_shader_parameter("on", 0.0)

# ---------------------------------------------------------------- beasts

func _beast(file: String, tall: float, at: Vector3, yaw: float, path: PackedVector3Array) -> void:
	if not ResourceLoader.exists(BEASTS + file + ".glb"):
		return
	var n: Node3D = (load(BEASTS + file + ".glb") as PackedScene).instantiate()
	var box := AABB()
	for mi in _meshes(n):
		var a: AABB = mi.mesh.get_aabb()
		box = a if box.size == Vector3.ZERO else box.merge(a)
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var s := StandardMaterial3D.new()
			s.albedo_color = (src.albedo_color if src != null else Color(0.2, 0.15, 0.1)).lerp(Color(0.05, 0.045, 0.04), 0.25)
			s.roughness = 0.72
			s.rim_enabled = true
			s.rim = 0.35
			s.rim_tint = 0.6
			mi.set_surface_override_material(i, s)
	_here.add_child(n)
	# (the skeleton of these models is a hundred times its size, so measure the figure in the world)
	var h := 0.0
	for sk in n.find_children("*", "Skeleton3D", true, false):
		for b in sk.get_bone_count():
			h = maxf(h, (n.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_rest(b).origin).y)
	n.scale = Vector3.ONE * tall / maxf(h * 1.04, 0.01)
	at.y = world.area.ground(at)
	n.position = at
	n.rotation.y = yaw
	var ap: AnimationPlayer = null
	for p in n.find_children("*", "AnimationPlayer", true, false):
		ap = p
	var b := {"node": n, "ap": ap, "path": path, "i": 1, "wait": 0.0, "yaw": yaw, "speed": 0.95}
	_beasts.append(b)
	_beast_clip(b, "Idle")

func _beast_clip(b: Dictionary, want: String) -> void:
	if b.ap == null or b.get("clip", "") == want:
		return
	b.clip = want
	for a in (b.ap as AnimationPlayer).get_animation_list():
		if str(a).get_slice("|", str(a).get_slice_count("|") - 1) == want:
			b.ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			b.ap.play(a, 0.3)
			return

func _tick_beasts(dt: float) -> void:
	for b in _beasts:
		var on: bool = world.act2.city.seen_from_here((b.node as Node3D).position, 60.0)
		if on != (b.node as Node3D).visible:
			b.node.visible = on
			b.node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		if not on and b.path.size() < 2:
			continue
		if b.wait > 0.0:
			b.wait -= dt
			continue
		if b.path.size() < 2:
			b.wait = randf_range(5.0, 11.0)
			_beast_clip(b, ["Idle", "Idle_2", "Idle_Headlow", "Eating"][randi() % 4])
			continue
		var n: Node3D = b.node
		var d: Vector3 = b.path[b.i] - n.position
		d.y = 0.0
		if d.length() < 0.25:
			b.i = (b.i + 1) % b.path.size()
			if randf() < 0.45:
				b.wait = randf_range(2.0, 6.0)
				_beast_clip(b, ["Idle", "Idle_2", "Eating"][randi() % 3])
			continue
		_beast_clip(b, "Walk")
		b.yaw = lerp_angle(b.yaw, atan2(d.x, d.z), 1.0 - exp(-5.0 * dt))
		n.rotation.y = b.yaw
		n.position += Vector3(sin(b.yaw), 0, cos(b.yaw)) * b.speed * dt
		n.position.y = lerpf(n.position.y, world.area.ground(n.position), 1.0 - exp(-12.0 * dt))

static func _meshes(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)

func _chimney(p: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.amount = 9 if world.level > 0 else 5
	c.lifetime = 6.0
	c.preprocess = 6.0
	c.direction = Vector3(0.5, 1, 0.1)
	c.spread = 8.0
	c.gravity = Vector3(0.12, 0.05, 0.0)
	c.initial_velocity_min = 0.55
	c.initial_velocity_max = 0.8
	c.scale_amount_min = 0.8
	c.scale_amount_max = 1.3
	var cu := Curve.new()
	cu.max_value = 3.0
	cu.add_point(Vector2(0, 0.35))
	cu.add_point(Vector2(1, 2.6))
	c.scale_amount_curve = cu
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	c.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	c.mesh = q
	var m := ShaderMaterial.new()
	m.shader = Mats.shader(SMOKE)
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.position = p
	_here.add_child(c)

# ---------------------------------------------------------------- things in hands

func _mat(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _part(n: Node3D, mesh: Mesh, m: Material, at: Vector3, turn := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = turn
	n.add_child(mi)

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _tube(r0: float, r1: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = 20
	return c

## The linen of a bandage, once round the arm: threads, and the blood that has soaked through it from the cut (u 0), its edge dried darker.
static var _linens := {}
func _stained(wet: bool) -> ImageTexture:
	if _linens.has(wet):
		return _linens[wet]
	const W := 128
	const H := 96
	var im := Image.create(W, H, false, Image.FORMAT_RGB8)
	var fray := FastNoiseLite.new()
	fray.seed = 7
	fray.frequency = 0.045
	var far := 0.74 if wet else 0.40
	for y in H:
		for x in W:
			var a := TAU * x / W
			var thread := 0.5 + 0.25 * sin(x * 2.2) + 0.25 * sin(y * 2.6)
			var c := Color(0.74, 0.70, 0.62) * (0.90 + 0.12 * thread)
			var u := minf(x, W - x) / float(W) * 2.7
			var v := (y / float(H) - 0.52) * 1.35
			var d := sqrt(u * u + v * v) + 0.30 * fray.get_noise_3d(cos(a) * 20.0, sin(a) * 20.0, y * 0.8)      # (the same on both sides of the seam)
			var soak := smoothstep(far, far * 0.45, d)
			var rim := smoothstep(far * 1.0, far * 0.86, d) * smoothstep(far * 0.62, far * 0.86, d)
			var red := Color(0.40, 0.060, 0.050) if wet else Color(0.38, 0.13, 0.085)
			c = c.lerp(red * (0.80 + 0.30 * thread), clampf(soak * (0.92 if wet else 0.66) + rim * 0.30, 0.0, 0.94))
			im.set_pixel(x, y, Color(c.r, c.g, c.b))
	im.generate_mipmaps()
	_linens[wet] = ImageTexture.create_from_image(im)
	return _linens[wet]

## An open parasol: eight ribs, the silk a little slack between them, a pale edge. It stands on its handle (0 = where the hand is).
func _parasol(n: Node3D) -> void:
	const R := 0.50
	var silk := _mat(Color(0.30, 0.13, 0.20), 0.80)
	var edge := _mat(Color(0.74, 0.66, 0.54), 0.90)
	silk.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	var seg := 48
	var at := func(i: int, r: float) -> Vector3:
		var a := TAU * i / seg
		var slack := absf(sin(a * 4.0))
		var q := r / R
		return Vector3(cos(a) * r * (1.0 - 0.055 * slack * q), 0.93 - 0.19 * pow(q, 1.8) - 0.018 * slack * q, sin(a) * r * (1.0 - 0.055 * slack * q))
	for part in [[silk, [0.0, 0.10, 0.20, 0.30, 0.40, 0.465]], [edge, [0.465, 0.50]]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array = part[1]
		for j in rings.size() - 1:
			for i in seg:
				var q := [at.call(i, rings[j]), at.call(i + 1, rings[j]), at.call(i + 1, rings[j + 1]), at.call(i, rings[j + 1])]
				for t in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(q[t])
		st.index()
		st.generate_normals()
		_part(n, st.commit(), part[0], Vector3.ZERO)
	var cane := _mat(Color(0.24, 0.14, 0.08), 0.5)
	_part(n, _tube(0.0085, 0.0075, 1.30), cane, Vector3(0, 0.33, 0))
	_part(n, _tube(0.013, 0.011, 0.16), _mat(Color(0.80, 0.76, 0.66), 0.4), Vector3(0, -0.03, 0))
	_part(n, _tube(0.004, 0.002, 0.05), _mat(Color(0.75, 0.60, 0.32), 0.35, 1.0), Vector3(0, 1.0, 0))

## The lady carries hers over her right shoulder, in the sun and at night.
func carry_parasol(w) -> void:
	var n := thing("parasol")
	n.position = Vector3(-0.17, 1.16, 0.22)
	n.rotation = Vector3(-0.24, 0.0, 0.05)
	w.add_child(n)
	w.who.reach("hand_r", Vector3(-0.17, 1.13, 0.20), 0.01)

## A small thing to hold: note, matchbox, watch, glass, lamp, page, bundle, garlic, clove, leaf; bandage and bandage_wet go on a forearm.
func thing(what: String) -> Node3D:
	var n := Node3D.new()
	n.name = what.capitalize()
	match what:
		"parasol":
			_parasol(n)
		"note":
			var paper := _mat(Color(0.80, 0.73, 0.58), 0.95)
			var ink := _mat(Color(0.13, 0.10, 0.09), 0.9)
			_part(n, _box(Vector3(0.105, 0.0012, 0.135)), paper, Vector3(0, 0.05, 0.03))
			for i in 6:
				_part(n, _box(Vector3(0.078 - 0.012 * (i % 3), 0.0004, 0.0035)), ink, Vector3(-0.004, 0.0509, -0.014 + i * 0.017))
		"matchbox":
			_part(n, _box(Vector3(0.060, 0.016, 0.040)), _mat(Color(0.42, 0.10, 0.07), 0.8), Vector3(0, 0.05, 0.03))
			_part(n, _box(Vector3(0.046, 0.0166, 0.027)), _mat(Color(0.72, 0.58, 0.30), 0.7), Vector3(0, 0.05, 0.03))
			_part(n, _box(Vector3(0.058, 0.013, 0.0406)), _mat(Color(0.16, 0.12, 0.10), 1.0), Vector3(0, 0.05, 0.03))
		"watch":
			var silver := _mat(Color(0.86, 0.87, 0.90), 0.22, 1.0)
			_part(n, _tube(0.0245, 0.0245, 0.010), silver, Vector3(0, 0.05, 0.03))
			_part(n, _tube(0.0205, 0.0205, 0.0106), _mat(Color(0.93, 0.91, 0.84), 0.5), Vector3(0, 0.05, 0.03))
			_part(n, _box(Vector3(0.0016, 0.0008, 0.015)), _mat(Color(0.05, 0.05, 0.06), 0.5), Vector3(0, 0.0558, 0.024))
			_part(n, _box(Vector3(0.010, 0.0008, 0.0018)), _mat(Color(0.05, 0.05, 0.06), 0.5), Vector3(0.004, 0.0558, 0.03))
			_part(n, _tube(0.004, 0.004, 0.008), silver, Vector3(0, 0.05, 0.001), Vector3(PI * 0.5, 0, 0))
			for i in 9:
				_part(n, _box(Vector3(0.0035, 0.0018, 0.006)), silver, Vector3(0.004 * sin(i * 1.3), 0.048 - i * 0.0062, -0.006 - 0.0015 * i), Vector3(0, 0, i * 1.57))
		"watch_back":                                                  # lying on its face in the cloth: the silver back, its ring, the chain
			var silver := _mat(Color(0.84, 0.87, 0.94), 0.27, 0.82)
			var worn := _mat(Color(0.50, 0.52, 0.58), 0.40, 0.8)
			_part(n, _tube(0.0250, 0.0250, 0.008), silver, Vector3(0, 0.005, 0))
			_part(n, _tube(0.0232, 0.0250, 0.002), silver, Vector3(0, 0.010, 0))
			_part(n, _tube(0.0186, 0.0186, 0.0004), worn, Vector3(0, 0.0112, 0))
			_part(n, _tube(0.0180, 0.0180, 0.0005), silver, Vector3(0, 0.0113, 0))
			_part(n, _tube(0.0045, 0.0045, 0.008), silver, Vector3(0, 0.005, -0.029), Vector3(PI * 0.5, 0, 0))
			for i in 15:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.0012
				ring.outer_radius = 0.0025
				ring.rings = 12
				ring.ring_segments = 6
				_part(n, ring, silver, Vector3(0.004 * sin(i * 1.3) - 0.003 - i * 0.0032, 0.0040, -0.037 + 0.0029 * i), Vector3(0.9 if i % 2 == 0 else -0.5, i * 0.5, 0))
		"glass":
			_part(n, _tube(0.027, 0.034, 0.10), _mat(Color(0.82, 0.92, 0.95, 0.28), 0.06), Vector3(0, 0.05, 0.03))
			_part(n, _tube(0.025, 0.030, 0.062), _mat(Color(0.62, 0.78, 0.84, 0.45), 0.02), Vector3(0, 0.036, 0.03))
		"lamp":
			var tin := _mat(Color(0.20, 0.17, 0.13), 0.45, 0.8)
			_part(n, _tube(0.062, 0.055, 0.045), tin, Vector3(0, -0.30, 0))
			_part(n, _tube(0.040, 0.060, 0.030), tin, Vector3(0, -0.115, 0))
			var g := _mat(Color(1.0, 0.72, 0.36, 0.35), 0.1)
			g.emission_enabled = true
			g.emission = Color(1.0, 0.56, 0.18)
			g.emission_energy_multiplier = 0.9
			_part(n, _tube(0.046, 0.046, 0.150), g, Vector3(0, -0.205, 0))
			var f := _mat(Color(1, 0.8, 0.4), 1.0)
			f.emission_enabled = true
			f.emission = Color(1.0, 0.72, 0.30)
			f.emission_energy_multiplier = 7.0
			_part(n, _tube(0.013, 0.002, 0.050), f, Vector3(0, -0.225, 0))
			for i in 4:
				var a := i * PI * 0.5 + 0.4
				_part(n, _box(Vector3(0.005, 0.165, 0.005)), tin, Vector3(cos(a) * 0.051, -0.205, sin(a) * 0.051))
			for i in 7:
				var a2 := PI * (i / 6.0)
				_part(n, _box(Vector3(0.012, 0.004, 0.004)), tin, Vector3(cos(a2) * 0.045, -0.095 + sin(a2) * 0.085, 0), Vector3(0, 0, a2 + PI * 0.5))
		"page":                                                 # the old man's list: written small, all the way down
			var sheet := _mat(Color(0.84, 0.78, 0.63), 0.95)
			var pen := _mat(Color(0.15, 0.11, 0.09), 0.9)
			_part(n, _box(Vector3(0.150, 0.0012, 0.205)), sheet, Vector3(0, 0.05, 0.05))
			for i in 13:
				_part(n, _box(Vector3(0.118 - 0.016 * ((i * 7) % 4), 0.0004, 0.0026)), pen, Vector3(-0.004, 0.0509, -0.036 + i * 0.0135))
		"notebook":                                             # the thin gentleman's, and his pencil
			_part(n, _box(Vector3(0.085, 0.010, 0.125)), _mat(Color(0.17, 0.10, 0.07), 0.6), Vector3(0, 0.046, 0.04))
			_part(n, _box(Vector3(0.080, 0.006, 0.120)), _mat(Color(0.82, 0.77, 0.64), 0.95), Vector3(0, 0.053, 0.04))
			for i in 6:
				_part(n, _box(Vector3(0.056 - 0.010 * (i % 3), 0.0004, 0.0024)), _mat(Color(0.16, 0.13, 0.12), 0.9), Vector3(-0.003, 0.0563, 0.0 + i * 0.013))
		"bundle":
			var rag := _mat(Color(0.55, 0.50, 0.41), 0.98)
			var lump := SphereMesh.new()
			lump.radius = 0.044
			lump.height = 0.062
			_part(n, lump, rag, Vector3(0, 0.055, 0.03))
			_part(n, _tube(0.012, 0.024, 0.034), rag, Vector3(0, 0.094, 0.03))
			_part(n, _tube(0.0135, 0.0135, 0.007), _mat(Color(0.34, 0.27, 0.18), 1.0), Vector3(0, 0.081, 0.03))
		"garlic":
			var wrap := _mat(Color(0.50, 0.38, 0.24), 0.95)
			_part(n, _tube(0.030, 0.082, 0.050), wrap, Vector3(0, 0.050, 0.03))
			for i in 3:
				var bulb := SphereMesh.new()
				bulb.radius = 0.027
				bulb.height = 0.047
				var a3 := i * TAU / 3.0
				_part(n, bulb, _mat(Color(0.90, 0.86, 0.79), 0.6), Vector3(cos(a3) * 0.030, 0.088, 0.03 + sin(a3) * 0.030))
				_part(n, _tube(0.007, 0.003, 0.030), _mat(Color(0.72, 0.64, 0.50), 0.9), Vector3(cos(a3) * 0.030, 0.121, 0.03 + sin(a3) * 0.030))
		"cutting":                                              # a piece out of the Courier: a picture, two columns, one torn side
			_cutting(n)
		"paper":                                                # the Courier in somebody's hand, folded once
			var page := Node3D.new()
			page.position = Vector3(0, 0.05, 0.06)
			page.scale = Vector3(1.75, 1.0, 1.75)
			n.add_child(page)
			_cutting(page)
			_part(page, _box(Vector3(0.150, 0.004, 0.196)), _mat(Color(0.70, 0.66, 0.55), 0.95), Vector3(0.004, -0.004, 0.003), Vector3(0, 0.03, 0))
		"music":                                                # a leaf for the barrel organ: stiff card, folded like a fan, square holes for notes
			var card := _mat(Color(0.74, 0.60, 0.38), 0.9)
			var hole := _mat(Color(0.05, 0.035, 0.025), 1.0)
			var r2 := RandomNumberGenerator.new()
			r2.seed = 5
			for i in 4:
				var fold := 0.13 if i % 2 == 0 else -0.13
				_part(n, _box(Vector3(0.094, 0.0022, 0.150)), card, Vector3(-0.138 + i * 0.092, 0.008, 0), Vector3(0, 0, fold))
				for j in 11:
					var at := Vector3(-0.138 + i * 0.092 + r2.randf_range(-0.036, 0.036), 0, r2.randf_range(-0.062, 0.062))
					at.y = 0.0094 + (at.x + 0.138 - i * 0.092) * tan(fold)
					_part(n, _box(Vector3([0.006, 0.012, 0.020][j % 3], 0.0008, 0.0062)), hole, at, Vector3(0, 0, fold))
		"watch_gift":                                           # the new one, in his handkerchief: lies on a palm that is held up
			var linen2 := _mat(Color(0.80, 0.79, 0.76), 0.95)
			linen2.cull_mode = BaseMaterial3D.CULL_DISABLED
			_part(n, _cloth(0.094, 0.031), linen2, Vector3(0, 0.004, 0), Vector3(0, 0.55, 0))
			var w2 := thing("watch")
			w2.position = Vector3(0, -0.038, -0.030)
			n.add_child(w2)
		"clove":
			var clove := SphereMesh.new()
			clove.radius = 0.009
			clove.height = 0.026
			_part(n, clove, _mat(Color(0.92, 0.88, 0.80), 0.5), Vector3(0, 0.09, 0.02))
		"leaf":
			_part(n, _tube(0.011, 0.0015, 0.115), _mat(Color(0.20, 0.30, 0.21), 0.35), Vector3(0.02, 0.09, 0.02), Vector3(0.5, 0, 0.9))
		"bandage", "bandage_wet":
			var wet: bool = what == "bandage_wet"                  # the blood is IN the linen (owner 2027-01-02: 'loose the bubbles, just turn reddish-stained')
			for i in 5:
				var linen := StandardMaterial3D.new()
				linen.albedo_texture = _stained(wet)
				linen.uv1_scale = Vector3(1, 0.4, 1)               # (every turn of it shows its own fifth of the picture)
				linen.uv1_offset = Vector3(0, (4 - i) * 0.2, 0)
				linen.roughness = 0.95
				linen.metallic_specular = 0.2
				_part(n, _tube(0.0555 + 0.0018 * i - 0.0015 * (i % 2), 0.0570 + 0.0018 * i - 0.0015 * ((i + 1) % 2), 0.032), linen, Vector3(0, 0.075 + i * 0.026, 0), Vector3(0.10 * (i % 2) - 0.05, 0, 0.07))
	for c in n.get_children():
		if c is MeshInstance3D and what != "lamp":
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if world.level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

## A square of linen that lies flat to `flat` from its middle and hangs in folds beyond it (half as wide as `r`).
func _cloth(r: float, flat: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 20
	for i in N + 1:
		for j in N + 1:
			var p := Vector3((i / float(N) * 2.0 - 1.0) * r, 0, (j / float(N) * 2.0 - 1.0) * r)
			var d := Vector2(p.x, p.z).length()
			var a := atan2(p.z, p.x)
			var over := maxf(d - flat, 0.0)
			var fold := sin(a * 7.0 + 0.6) * 0.5 + sin(a * 11.0 + 2.0) * 0.25
			p *= 1.0 - minf(over * 4.2, 0.36)
			p.y = -over * (0.62 + 0.30 * fold) + 0.0012 * sin(p.x * 160.0 + p.z * 90.0)
			st.add_vertex(p)
	for i in N:
		for j in N:
			var q := i * (N + 1) + j
			for k in [q, q + 1, q + N + 1, q + 1, q + N + 2, q + N + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()

func _cutting(n: Node3D) -> void:
	var sheet := _mat(Color(0.76, 0.72, 0.61), 0.95)
	var ink := _mat(Color(0.17, 0.15, 0.14), 0.95)
	var grey := _mat(Color(0.40, 0.38, 0.34), 0.95)
	_part(n, _box(Vector3(0.150, 0.0012, 0.190)), sheet, Vector3(0, 0.004, 0), Vector3(0.03, 0, 0.02))
	for i in 6:                                                 # torn along a ruler, and not quite
		_part(n, _box(Vector3(0.010 + 0.004 * (i % 3), 0.0011, 0.026)), sheet, Vector3(0.076, 0.0052, -0.080 + i * 0.032), Vector3(0, 0.12 * (i % 2 * 2 - 1), 0))
	_part(n, _box(Vector3(0.118, 0.0004, 0.010)), ink, Vector3(-0.004, 0.0060, -0.080), Vector3(0.03, 0, 0.02))
	_part(n, _box(Vector3(0.056, 0.0004, 0.052)), grey, Vector3(-0.036, 0.0062, -0.044), Vector3(0.03, 0, 0.02))
	_part(n, _box(Vector3(0.030, 0.0005, 0.024)), ink, Vector3(-0.038, 0.0065, -0.040), Vector3(0.03, 0.4, 0.02))
	for i in 21:
		var left := i < 8
		var z := (-0.008 + i * 0.0118) if left else (-0.064 + (i - 8) * 0.0118)
		_part(n, _box(Vector3(0.054 - 0.012 * float(i % 5 == 4), 0.0004, 0.0032)), ink, Vector3(-0.036 if left else 0.032, 0.0058, z), Vector3(0.03, 0, 0.02))

## The shopkeeper's oil lamp in his hand (its light is one of turned2_look.gd's, kind "hand").
func lamp_for(w) -> void:
	var l := thing("lamp")
	for c in l.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.who.hold("hand_l", l)
	var list: Array = world.area.lamps.duplicate()
	list.push_front({"pos": w.position + Vector3(0.3, 0.8, 0), "color": Color(1.0, 0.66, 0.34), "energy": T.f("road.lamp_energy"), "range": T.f("road.lamp_range_m"), "kind": "hand", "halo": true, "fog": 1.6})
	world.look.set_lamps(list, maxi(1, [0, 1, 4, 8][world.level]))

# ---------------------------------------------------------------- the acting

func on_dialogue(scene: String, node: String) -> void:
	if node == "":
		_dizzy_to = 0.0
		for id in ["you", "witness", "shopkeeper", "oldman", "healer", "clerk", "thin", "silver", "hurt", "grinder", "flowers", "boy", "thief", "dealer", "lamplighter"]:
			var w = world.speaker(id)
			if w != null:
				_rest(w)
		return
	for a in ACTS.get(scene + ":" + node, []):
		var w = world.speaker(a[0]) if a[0] != "" else null
		if a[0] != "" and (w == null or not is_instance_valid(w)):
			continue
		_act(w, a[1], a[2] if a.size() > 2 else null)

func _rest(w) -> void:
	for h in ["hand_r", "hand_l"]:
		if h == "hand_l" and w.id == "owner":
			continue                              # (he keeps the lamp)
		w.who.reach(h, null, 0.45)
		if h == "hand_r" or w.id != "owner":
			w.who.drop(h)

func _act(w, act: String, what) -> void:
	match act:
		"dizzy":
			_dizzy_to = float(what)
		"burn":
			_burn = 1.0
			world.rig.shake = 1.0
		"rest", "drop":
			_rest(w)
		"both":
			w.who.reach("hand_r", POINTS.read, 0.4)
			w.who.hold("hand_r", thing(what))
			w.who.reach("hand_l", Vector3(0.09, 1.19, 0.30), 0.5)
			w.who.hold("hand_l", thing(what))
		"let_fall":
			var at: Vector3 = w.who.bone("hand_r")
			w.who.drop("hand_r")
			w.who.reach("hand_r", Vector3(-0.20, 1.26, 0.14), 0.12)
			_fall(what, at)
		"drink":
			w.who.hold("hand_r", thing(what))
			w.who.reach("hand_r", POINTS.drink, 0.6)
		"pick":
			w.who.play("PickUp_Table", 0.2)
			for c in _here.get_children():
				if c.has_meta("fallen"):
					c.queue_free()
		"back":
			var away: Vector3 = (w.position - world.player.position)
			away.y = 0.0
			var to: Vector3 = w.position + away.normalized() * 0.9
			var tw := create_tween()
			tw.tween_property(w, "position", Vector3(to.x, world.area.ground(to), to.z), 0.9).set_trans(Tween.TRANS_SINE)
			w.who.reach("hand_r", POINTS.cover, 0.3)
		"neck":
			w.who.touch_self("neck_l", 0.6)
		"show", "give", "read", "lift":
			w.who.reach("hand_r", point(w, act), 0.5)
			if what != null:
				w.who.hold("hand_r", thing(what))
		_:
			w.who.reach("hand_r", point(w, act), 0.45)

## Where a hand goes, seen from the one it belongs to: lower for somebody who sits.
func point(w, act: String) -> Vector3:
	var sits: bool = w.seated or w == world.player and world._pose == "sitting"
	return POINTS[act] + (Vector3(0, -0.32, 0.06) if sits else Vector3.ZERO)

func _fall(what: String, from: Vector3) -> void:
	var n := thing(what)
	n.set_meta("fallen", true)
	_here.add_child(n)
	n.global_position = from
	var y: float = world.area.ground(from)
	var tw := n.create_tween()
	tw.tween_property(n, "position", Vector3(from.x + 0.06, y - 0.045, from.z + 0.10), 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "rotation", Vector3(0.0, 2.4, 0.0), 0.42)

# ---------------------------------------------------------------- the frame

func tick(dt: float) -> void:
	_mote.set_shader_parameter("clock", fmod(world._t, 628.0))
	for m in _marks:
		var p: Vector3 = m[2] + Vector3(0, 0.03 * sin(world._t * 1.7), 0)
		m[0].position = p
		m[0].visible = world.mode in ["play", "transition", "squeeze"]
		if m[1] != null:
			m[1].position = p
			m[1].visible = m[0].visible
	dizzy = move_toward(dizzy, _dizzy_to, dt * 0.55)
	_burn = move_toward(_burn, 0.0, dt * 0.9)
	if dizzy > 0.0 or _dizzy_to > 0.0:
		world._lens("blur", dizzy * (0.45 + 0.20 * sin(world._t * 1.6)))
		world.rig.cam.rotate_object_local(Vector3.FORWARD, sin(world._t * 0.9) * 0.05 * dizzy)
	if _burn > 0.0:
		world._lens("burn", _burn)
	_tick_mist()
	_tick_mirror()
	_tick_beasts(dt)
	_tick_far(dt)
	_tick_flocks()

var _mist: Array = []                # [sheet, its material]
func _tick_mist() -> void:
	if _mist.is_empty():
		return
	var on: bool = world.area.id != "street" or Market.market_side(world.rig.cam.position)
	var h: float = world.clock.hour
	var dawn := clampf(1.0 - absf(h - 6.0) / 1.9, 0.0, 1.0)
	var dark: float = clampf((h - 17.5) / 2.0, 0.0, 1.0) if h > 12.0 else clampf((7.0 - h) / 1.5, 0.0, 1.0)
	var k := 0.10 + 0.34 * dark + 0.24 * dawn
	var e: Environment = world.look.env
	var c := (e.fog_light_color as Color).lerp(Color(0.72, 0.76, 0.80), 0.22 + 0.10 * dawn).srgb_to_linear() * lerpf(1.0, 0.50, dark * (1.0 - dawn * 0.6))
	for m in _mist:
		m[0].visible = on
		if on:
			m[1].set_shader_parameter("clock", fmod(world._t, 6280.0))
			m[1].set_shader_parameter("k", k)
			m[1].set_shader_parameter("col", Vector3(c.r, c.g, c.b))

## Now and then something far off.
func _tick_far(dt: float) -> void:
	_call_t -= dt
	if _call_t > 0.0 or world.mode != "play":
		return
	_call_t = randf_range(16.0, 38.0)
	match world.area.id:
		"greenhouse":
			TSfx.play(self, "creak", -22.0, randf_range(1.2, 1.5))
		"church":
			TSfx.play(self, "creak", -20.0, randf_range(0.5, 0.65))
		"apothecary":
			TSfx.play(self, "creak", -27.0, randf_range(1.1, 1.3))
		"night_road":
			TSfx.play(self, "owl", -20.0, randf_range(0.92, 1.05))
		"harbor":
			TSfx.play(self, "bell_far", -24.0)
		"house":
			TSfx.play(self, "creak", -26.0, randf_range(0.7, 0.9))
		"hill":
			TSfx.play(self, "bell_far", -25.0, 0.8) if world.clock.intensity() > 0.2 else TSfx.play(self, "owl", -22.0)
		"rail":
			TSfx.play(self, "creak", -20.0, randf_range(0.6, 0.8))
		"sewer":
			TSfx.play(self, "water" if randf() < 0.6 else "creak", -20.0, randf_range(0.55, 0.75))
		"street":
			if world.clock.intensity() > 0.2:
				TSfx.play(self, "horse", -22.0)
			else:
				TSfx.play(self, "owl", -26.0)
