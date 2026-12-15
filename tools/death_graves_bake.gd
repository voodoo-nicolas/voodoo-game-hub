extends SceneTree

## DEATH campaign cemetery bake (owner 2026-12-15: "there are 3d models for gravestones, bake a pic of
## those ... age them, give them cracks, dirt, plants ... like a cemetery, moving from one plot to the next").
## Run by tools/death_graves_bake.py in a throwaway project (a window opens briefly):
##   godot --path <tmp proj> -s death_graves_bake.gd -- <out dir> <models dir>
## Loads the Kenney Graveyard Kit models (CC0, D:/dev/3d/kenney/graveyard-kit), repaints them with an
## "aged" shader (weathered grey stone or darkened wood / iron, grain, rain streaks, moss on the tops and
## round the foot, lichen spots, dirt at the base), and photographs each one with an orthographic camera
## (three-quarter view, a little from above): <name>.png (colour) and <name>_n.png (view normals, so the
## python step can find the stone's flat face for the mission number). Python adds cracks, ivy, grass
## and the outline, then packs the atlas.

const CELL := Vector2i(360, 480)       # rendered at 2x, python shrinks
const PITCH := 12.0                    # camera looks down this much
const YAW := 24.0                      # model turned so a side shows

## name, model file, mode ("stone" weathered grey / "iron" near-black, rusty / "pine" dark needles /
## "wood" dark old wood / "keep" own colours, muted), seed, moss 0-1, dirt 0-1,
## px per unit (at 1x) so related things share a scale
const JOBS := [
	["stone_round", "gravestone-round", "stone", 1.0, 0.55, 0.6, 420.0],
	["stone_round_b", "gravestone-round", "stone", 2.0, 0.95, 0.8, 420.0],
	["stone_bevel", "gravestone-bevel", "stone", 3.0, 0.4, 0.5, 420.0],
	["stone_bevel_b", "gravestone-bevel", "stone", 4.0, 0.85, 0.9, 420.0],
	["stone_roof", "gravestone-roof", "stone", 5.0, 0.6, 0.6, 420.0],
	["stone_roof_b", "gravestone-roof", "stone", 6.0, 0.2, 0.4, 420.0],
	["stone_deco", "gravestone-decorative", "stone", 7.0, 0.5, 0.6, 420.0],
	["stone_deco_b", "gravestone-decorative", "stone", 8.0, 0.9, 0.7, 420.0],
	["stone_wide", "gravestone-wide", "stone", 9.0, 0.6, 0.7, 420.0],
	["stone_cross", "gravestone-cross", "stone", 10.0, 0.5, 0.6, 420.0],
	["stone_cross_l", "gravestone-cross-large", "stone", 11.0, 0.7, 0.7, 420.0],
	["stone_broken", "gravestone-broken", "stone", 12.0, 0.8, 0.9, 420.0],
	["obelisk", "pillar-obelisk", "stone", 13.0, 0.5, 0.7, 420.0],
	# the plot in front of each stone and the scenery round the path
	["mound", "grave", "stone", 20.0, 0.3, 1.0, 420.0],
	["border", "grave-border", "stone", 21.0, 0.6, 0.8, 420.0],
	["urn", "urn-round", "stone", 22.0, 0.6, 0.6, 420.0],
	["debris", "gravestone-debris", "stone", 23.0, 0.7, 0.8, 420.0],
	["rocks", "rocks", "stone", 24.0, 0.8, 0.6, 380.0],
	["cross_wood", "cross-wood", "wood", 25.0, 0.3, 0.8, 420.0],
	["candles", "candle-multiple", "keep", 26.0, 0.0, 0.3, 600.0],
	["lantern", "lantern-candle", "iron", 27.0, 0.2, 0.3, 480.0],
	["pine", "pine-crooked", "pine", 28.0, 0.0, 0.4, 200.0],
	["pine_b", "pine-fall-crooked", "pine", 29.0, 0.0, 0.4, 200.0],
	["fence", "iron-fence", "iron", 30.0, 0.2, 0.5, 300.0],
	["fence_broken", "iron-fence-damaged", "iron", 31.0, 0.3, 0.5, 300.0],
	["crypt", "crypt-small", "stone", 32.0, 0.6, 0.7, 300.0],
	["wall", "stone-wall-damaged", "stone", 33.0, 0.8, 0.8, 300.0],
	["lamp", "lightpost-single", "iron", 34.0, 0.1, 0.4, 330.0],
	["shovel", "shovel-dirt", "wood", 35.0, 0.0, 0.6, 400.0],
]

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform int mode = 0;          // 0 stone, 1 keep, 2 iron, 3 pine, 4 wood
uniform float seed = 1.0;
uniform float moss = 0.5;
uniform float dirt = 0.5;
uniform float height = 1.0;
uniform vec3 tint = vec3(1.0);
uniform bool normals_out = false;
varying vec3 lp;
varying vec3 ln;

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 5; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	if (normals_out) {   // unlit: black albedo, the view normal as light
		ALBEDO = vec3(0.0);
		EMISSION = NORMAL * 0.5 + 0.5;
	} else {
		vec3 base = texture(albedo, UV).rgb;
		float lum = dot(base, vec3(0.3, 0.59, 0.11));
		vec3 col;
		vec3 q = lp / max(height, 0.01);
		if (mode == 0) {
			col = mix(vec3(0.16, 0.16, 0.165), vec3(0.44, 0.43, 0.41), clamp(lum * 1.1, 0.0, 1.0)) * tint;
		} else if (mode == 2) {   // wrought iron: near black, rust in the noise
			col = mix(vec3(0.03, 0.03, 0.035), vec3(0.08, 0.08, 0.09), lum);
			col = mix(col, vec3(0.30, 0.15, 0.08), smoothstep(0.55, 0.8, fbm(lp * 30.0 + seed)) * 0.7);
		} else if (mode == 3) {   // dark pine needles, bark stays brown
			col = base.g > base.r ? mix(vec3(0.02, 0.05, 0.035), vec3(0.06, 0.10, 0.06), lum) : vec3(0.10, 0.07, 0.05) * (0.6 + lum);
		} else if (mode == 4) {   // old wood
			col = mix(vec3(0.12, 0.08, 0.06), vec3(0.34, 0.25, 0.18), lum);
		} else {
			col = mix(vec3(lum) * vec3(1.0, 0.95, 0.85), base, 0.3) * 0.85;   // candle wax, bone white
		}
		float g = fbm(q * 9.0 + seed);
		col *= 0.62 + 0.58 * g;                                           // grain and stains
		float streak = vnoise(vec3(q.x * 26.0 + q.z * 26.0, q.y * 1.6, seed));
		col *= 1.0 - 0.38 * smoothstep(0.5, 0.9, streak) * (mode == 0 ? 1.0 : 0.4);   // rain streaks
		float lich = smoothstep(0.84, 0.9, vnoise(q * 22.0 + seed * 3.1)) * (mode == 0 ? 1.0 : 0.0);
		col = mix(col, vec3(0.44, 0.44, 0.30), lich * 0.4);               // lichen spots
		float top = smoothstep(0.35, 0.85, ln.y);
		float foot = smoothstep(0.32, 0.0, q.y);
		float mn = fbm(q * 6.0 + seed + 7.0);
		float m = clamp((top * 0.9 + foot * 0.8) * smoothstep(0.42, 0.62, mn + moss * 0.25), 0.0, 1.0) * moss;
		vec3 mc = mix(vec3(0.16, 0.24, 0.10), vec3(0.32, 0.40, 0.16), vnoise(q * 50.0 + seed));
		col = mix(col, mc, m);                                            // moss
		float d = smoothstep(0.22, 0.0, q.y) * dirt * (0.6 + 0.4 * fbm(q * 14.0 + seed + 3.0));
		col = mix(col, vec3(0.16, 0.11, 0.08), d * 0.8);                  // dirt splashed up the foot
		ALBEDO = col;
	}
	ROUGHNESS = 0.95;
	SPECULAR = normals_out ? 0.0 : 0.15;
}
"""

var out_dir := ""
var models_dir := ""
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var mat_cache := {}
var shader: Shader
var ji := 0
var pass_no := 0
var wait := 0
var meta := {}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out_dir = a[0] if a.size() > 0 else "user://graves"
	models_dir = a[1] if a.size() > 1 else "D:/dev/3d/kenney/graveyard-kit/Models/GLB format"
	DirAccess.make_dir_recursive_absolute(out_dir)
	shader = Shader.new()
	shader.code = SHADER
	vp = SubViewport.new()
	vp.size = CELL * 2
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.74, 0.9)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()        # moonlight from the upper left
	key.rotation_degrees = Vector3(-38, -40, 0)
	key.light_energy = 1.15
	key.light_color = Color(0.92, 0.92, 1.0)
	key.shadow_enabled = true
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 150, 0)
	rim.light_energy = 0.45
	rim.light_color = Color(0.75, 0.6, 0.95)
	vp.add_child(rim)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)

func _load(job: Array) -> bool:
	for c in holder.get_children():
		c.queue_free()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(models_dir.path_join(str(job[1]) + ".glb"), st) != OK:
		push_error("cannot load " + str(job[1]))
		return false
	var m: Node3D = doc.generate_scene(st)
	m.rotation_degrees.y = YAW
	holder.add_child(m)
	# bounds (model turned), then a camera framing the foot at the bottom centre of the cell
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var hgt := maxf(box.size.y, 0.01)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var src = mi.get_active_material(si)
			var sm := ShaderMaterial.new()
			sm.shader = shader
			if src is BaseMaterial3D and src.albedo_texture != null:
				sm.set_shader_parameter("albedo", src.albedo_texture)
			sm.set_shader_parameter("mode", ["stone", "keep", "iron", "pine", "wood"].find(str(job[2])))
			sm.set_shader_parameter("seed", float(job[3]))
			sm.set_shader_parameter("moss", float(job[4]))
			sm.set_shader_parameter("dirt", float(job[5]))
			sm.set_shader_parameter("height", hgt)
			var warm := fposmod(float(job[3]) * 0.37, 1.0)
			sm.set_shader_parameter("tint", Color(0.97, 0.97, 1.0).lerp(Color(1.03, 0.99, 0.93), warm))
			mi.set_surface_override_material(si, sm)
	var ppu := float(job[6]) * 2.0   # rendered at 2x
	var need := maxf(box.size.y * ppu / (CELL.y * 2.0 * 0.86), maxf(box.size.x, box.size.z) * 1.15 * ppu / (CELL.x * 2.0 * 0.92))
	if need > 1.0:
		ppu /= need   # too big for the cell: shrink this one
	cam.size = float(CELL.y * 2) / ppu
	cam.rotation_degrees = Vector3(-PITCH, 0, 0)
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	# put the foot ~6% above the cell's bottom
	var up := cam.basis.y
	var drop := (float(CELL.y * 2) * 0.5 - float(CELL.y * 2) * 0.06) / ppu
	cam.position = foot + up * drop + cam.basis.z * 20.0
	meta[str(job[0])] = {"model": str(job[1]), "ppu": ppu / 2.0, "h": hgt}
	return true

func _set_normals(on: bool) -> void:
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var sm = mi.get_surface_override_material(si)
			if sm is ShaderMaterial:
				sm.set_shader_parameter("normals_out", on)

func _process(_dt: float) -> bool:
	if ji >= JOBS.size():
		var f := FileAccess.open(out_dir.path_join("bake.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, "\t"))
		f.close()
		print("baked %d" % JOBS.size())
		quit()
		return true
	var job: Array = JOBS[ji]
	if wait == 0 and pass_no == 0:
		if not _load(job):
			ji += 1
			return false
	wait += 1
	if wait < 4:
		return false
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(out_dir.path_join(str(job[0]) + ("_n" if pass_no == 1 else "") + ".png"))
	wait = 0
	if pass_no == 0:
		pass_no = 1
		_set_normals(true)
	else:
		pass_no = 0
		ji += 1
	return false
