extends SubViewport

## The rifle in the shooter's hands at the naked eye: built in code, lit by the place's own light and drawn ONCE into
## a see-through picture, which red_mist_game.gd lays over the view (so it costs nothing while playing).
## No real make. `muzzle` = where the barrel ends in that picture, 0..1.

const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const Warm = preload("res://scripts/games/red_mist/warm_start.gd")
const Look = preload("res://scripts/games/red_mist/red_mist_look.gd")
const Plants = preload("res://scripts/games/red_mist/red_mist_plants.gd")

## What the rifle is made of, by layer: PLAIN = blued steel (kind 1) or polymer, CLOTH = wrapped in camouflage, SACK = jute.
const GUN := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D stones : filter_linear_mipmap, repeat_enable;
uniform vec3 camo_a : source_color = vec3(0.30, 0.32, 0.22);
uniform vec3 camo_b : source_color = vec3(0.17, 0.19, 0.12);
uniform vec3 camo_c : source_color = vec3(0.50, 0.46, 0.33);
uniform float neon = 0.0;
varying vec3 at;
varying vec3 n0;
varying flat vec2 id;
void vertex() { at = VERTEX; n0 = NORMAL; id = UV2; }
vec3 wrap(sampler2D t, vec3 p, vec3 w) { return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z; }
void fragment() {
	float kind = floor(mod(id.y + 0.5, 8.0));
	vec3 w = pow(abs(normalize(n0)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec3 fine = wrap(detail, at * 9.0, w);
	vec3 mid = wrap(detail, at * 2.3 + 0.37, w);
	vec3 scar = wrap(stones, at * vec3(5.0, 5.0, 1.3), w);
	vec3 col = tint * (0.82 + 0.36 * fine.g);
	float rough = 0.62;
	float metal = 0.0;
	float bump = fine.r * 0.0002;
	if (kind == 1.0) {                      // steel: worn bright along the edges, oiled
		metal = 0.15;
		rough = 0.42 + 0.16 * mid.r;
		col = tint * (0.90 + 0.20 * mid.g);
		bump = 0.0;
		float edge = clamp(length(fwidth(normalize(n0))) * 1.4, 0.0, 1.0);
		col = mix(col, vec3(0.42, 0.42, 0.44), edge * 0.45 * smoothstep(0.35, 0.6, scar.g));
	}
	if (kind == 5.0) {                      // painted by hand in three colours, over cloth tape
		float a = mid.g * 0.65 + fine.g * 0.35;
		vec3 c = mix(camo_a, camo_b, smoothstep(0.50, 0.53, a));
		c = mix(c, camo_c, smoothstep(0.55, 0.58, mid.b * 0.7 + fine.r * 0.3));
		float weave = sin(at.z * 1500.0) * sin((at.y + at.x) * 1500.0);
		float tape = smoothstep(0.90, 1.0, sin(at.z * 95.0 + (at.y + at.x) * 40.0));
		col = c * (0.86 + 0.20 * fine.b) * (1.0 + 0.10 * weave) * (1.0 - 0.35 * tape);
		rough = 0.92;
		bump = weave * 0.00008 + tape * 0.0006 + fine.r * 0.0001;
	}
	if (kind == 6.0) {                      // rubber and gloves: grain, no shine
		col = tint * (0.70 + 0.60 * scar.g);
		rough = 0.88;
		bump = scar.g * 0.0004;
	}
	if (kind == 4.0) { rough = 0.05; metal = 0.3; col = mix(tint, vec3(0.30, 0.16, 0.42), pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5)); }
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2));
	ALBEDO = mix(col, vec3(0.010, 0.006, 0.018), neon);
	ROUGHNESS = rough;
	METALLIC = metal * (1.0 - neon);
	SPECULAR = 0.5;
	AO = mix(0.35, 1.0, COLOR.a);
	AO_LIGHT_AFFECT = 0.5;
}
"""
const CAMO := {"alpine": ["c9ced2", "8d949a", "eef2f5"], "desert": ["b08a5a", "7c5c3a", "d0b080"], "harbour": ["5a6066", "33383d", "7f858a"],
	"canyon": ["9c6444", "5e3a28", "c49468"], "jungle": ["4c5e30", "28341c", "7c7a48"], "city": ["505458", "2c2f33", "74787c"]}

var muzzle := Vector2(0.2, 0.3)
var _key := ""

func _init() -> void:
	size = Vector2i(768, 768)
	transparent_bg = true
	own_world_3d = true
	Warm.smooth(self, Viewport.MSAA_4X)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	gui_disable_input = true

## `view` = red_mist_world.gd, already built; `kit` = the rifle's upgrades (a suppressor and a bigger scope show).
func make(view, kit: Dictionary) -> void:
	var e = view.engine
	var key := "%s|%s|%s|%s|%s" % [e.loc, e.tod, e.wx, view.skin, kit]
	if key == _key:
		return
	_key = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var neon: bool = view.neon()
	var l: Dictionary = Look.light(e.loc, e.tod, e.wx, view.skin, view.pal)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = l.amb
	env.ambient_light_energy = maxf(l.amb_e, 0.35)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 55.0
	cam.near = 0.03
	add_child(cam)
	cam.look_at_from_position(Vector3(-0.235, 0.20, 0.02), Vector3(-0.115, -0.045, -0.9), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.light_color = l.sun
	sun.light_energy = float(l.sun_e) * 1.1
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(-signf((l.dir as Vector3).x) * 0.5, -0.9, 0.35), Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_color = l.fill
	fill.light_energy = float(l.fill_e) * 1.3 + 0.15
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, Vector3(0.7, -0.35, -0.7), Vector3.UP)
	var rim := DirectionalLight3D.new()          # the sky ahead, along the top of the barrel
	rim.light_color = l.fog
	rim.light_energy = 0.55 if not view.pal.get("night", false) else 0.8
	rim.light_specular = 1.5
	add_child(rim)
	rim.look_at_from_position(Vector3.ZERO, Vector3(-0.25, -0.55, 0.8), Vector3.UP)

	var m := M.new()
	var camo: Array = []
	for q in CAMO[e.loc]:
		camo.append(Color(q))
	var iron := Color("565b62")
	var dark := Color("34383d")
	var stock := Color("7d7f60")
	var supp := int(kit.get("supp", 0))
	var glass := int(kit.get("scope", 0))
	# stock, a cheek piece, the forend; the barrel runs down -z
	m.box(Vector3(0, -0.085, 0.02), Vector3(0.050, 0.110, 0.20), M.PLAIN, stock, 5.0)
	m.box(Vector3(0, 0.010, 0.00), Vector3(0.040, 0.030, 0.15), M.PLAIN, stock.lightened(0.08), 5.0)
	m.box(Vector3(0, -0.055, -0.16), Vector3(0.044, 0.062, 0.18), M.PLAIN, stock, 5.0)
	m.rod(Vector3(0, -0.045, -0.20), Vector3(0, -0.150, -0.165), 0.022, M.PLAIN, stock.darkened(0.35), 5.0, 10, 0.019)
	m.box(Vector3(0, -0.045, -0.44), Vector3(0.052, 0.052, 0.42), M.PLAIN, stock, 5.0)
	m.box(Vector3(0, -0.052, -0.70), Vector3(0.044, 0.046, 0.12), M.PLAIN, stock.darkened(0.08), 5.0)
	# the works
	m.rod(Vector3(0, 0.022, -0.20), Vector3(0, 0.022, -0.52), 0.0215, M.PLAIN, iron, 1.0, 16)
	m.box(Vector3(0, -0.110, -0.36), Vector3(0.032, 0.070, 0.085), M.PLAIN, dark, 1.0)
	m.rod(Vector3(0.018, 0.020, -0.255), Vector3(0.068, -0.008, -0.238), 0.0062, M.PLAIN, iron.lightened(0.25), 1.0, 10)
	m.blob(Vector3(0.074, -0.012, -0.236), Vector3(0.026, 0.026, 0.026), M.PLAIN, dark, 0.0, 10, 8)
	# barrel, fluted by eye only; brake or suppressor
	m.rod(Vector3(0, 0.022, -0.52), Vector3(0, 0.022, -1.18), 0.0150, M.PLAIN, iron, 1.0, 14, 0.0105)
	var end := -1.25
	if supp > 0:
		end = -1.30 - 0.05 * supp
		m.rod(Vector3(0, 0.022, -1.10), Vector3(0, 0.022, end), 0.0215, M.PLAIN, dark, 1.0, 16)
	else:
		m.rod(Vector3(0, 0.022, -1.17), Vector3(0, 0.022, end), 0.0185, M.PLAIN, dark, 1.0, 12)
		for z in [-1.19, -1.215]:
			m.box(Vector3(0, 0.030, z), Vector3(0.039, 0.007, 0.010), M.PLAIN, Color("08090a"))
	# the scope on its rail
	m.box(Vector3(0, 0.042, -0.37), Vector3(0.022, 0.010, 0.30), M.PLAIN, dark, 1.0)
	for z in [-0.29, -0.45]:
		m.box(Vector3(0, 0.048, z), Vector3(0.036, 0.040, 0.022), M.PLAIN, iron, 1.0)
	var y := 0.088
	var bell := 0.029 + 0.002 * glass
	m.rod(Vector3(0, y, -0.20), Vector3(0, y, -0.56), 0.0165, M.PLAIN, dark, 1.0, 18)
	m.rod(Vector3(0, y, -0.245), Vector3(0, y, -0.165), 0.0165, M.PLAIN, dark, 1.0, 18, 0.0225)
	m.rod(Vector3(0, y, -0.165), Vector3(0, y, -0.150), 0.0235, M.PLAIN, Color("151617"), 0.0, 18)
	m.rod(Vector3(0, y, -0.50), Vector3(0, y, -0.56), 0.0165, M.PLAIN, dark, 1.0, 18, bell)
	m.rod(Vector3(0, y, -0.56), Vector3(0, y, -0.66), bell, M.PLAIN, dark, 1.0, 18)
	m.cyl(Vector3(0, y + 0.012, -0.37), 0.0135, 0.0130, 0.026, M.PLAIN, iron, 1.0, 14)
	m.rod(Vector3(-0.012, y, -0.37), Vector3(-0.040, y, -0.37), 0.0125, M.PLAIN, iron, 1.0, 12)
	# the eyepiece's glass
	m.rod(Vector3(0, y, -0.1505), Vector3(0, y, -0.1495), 0.0195, M.PLAIN, Color("28405a"), 4.0, 18)
	# the rail's teeth, the rings' screws, the turrets' grip, a sunshade
	for k in 15:
		m.box(Vector3(0, 0.049, -0.235 - k * 0.019), Vector3(0.024, 0.005, 0.009), M.PLAIN, iron, 1.0)
	for z in [-0.29, -0.45]:
		for s in [-1.0, 1.0]:
			m.rod(Vector3(0.017 * s, 0.070, z), Vector3(0.0215 * s, 0.070, z), 0.0042, M.PLAIN, iron.lightened(0.2), 1.0, 6)
		m.rod(Vector3(0, y, z + 0.012), Vector3(0, y, z - 0.012), 0.0195, M.PLAIN, iron, 1.0, 18)
	for k in 14:
		var a := TAU * k / 14.0
		m.box(Vector3(cos(a) * 0.0135, y + 0.017, -0.37 + sin(a) * 0.0135), Vector3(0.0022, 0.016, 0.0022), M.PLAIN, dark, 1.0, -a)
		m.rod(Vector3(-0.022, y + cos(a) * 0.0127, -0.37 + sin(a) * 0.0127), Vector3(-0.038, y + cos(a) * 0.0127, -0.37 + sin(a) * 0.0127), 0.0012, M.PLAIN, dark, 1.0, 4)
	m.rod(Vector3(0, y, -0.66), Vector3(0, y, -0.76), bell * 1.03, M.PLAIN, Color("26292c"), 6.0, 18)
	m.rod(Vector3(0, y, -0.225), Vector3(0, y, -0.215), 0.0200, M.PLAIN, Color("c02a1e"), 0.0, 18)
	# bolts along the works, the trigger guard, the magazine's ribs, a strap
	for z in [-0.26, -0.33, -0.41, -0.48]:
		m.rod(Vector3(-0.0235, 0.004, z), Vector3(-0.0275, 0.004, z), 0.0036, M.PLAIN, iron.lightened(0.15), 1.0, 6)
	m.rod(Vector3(0, -0.078, -0.215), Vector3(0, -0.098, -0.245), 0.0036, M.PLAIN, dark, 1.0, 6)
	m.rod(Vector3(0, -0.098, -0.245), Vector3(0, -0.094, -0.295), 0.0036, M.PLAIN, dark, 1.0, 6)
	for k in 4:
		m.box(Vector3(0, -0.100 + k * 0.015, -0.36), Vector3(0.0345, 0.004, 0.087), M.PLAIN, iron, 1.0)
	for k in 9:                             # a strap hanging under the forend
		var a := k / 9.0
		var b := (k + 1) / 9.0
		m.rod(Vector3(-0.024, -0.075 - 0.075 * sin(a * PI), -0.62 + a * 0.50), Vector3(-0.024, -0.075 - 0.075 * sin(b * PI), -0.62 + b * 0.50), 0.0065, M.PLAIN, stock.darkened(0.2), 6.0, 6)
	# strips of jute tied round the barrel and the forend: they break its line
	m.rng.seed = 5
	for k in 46:
		var z := m.rng.randf_range(-0.98, -0.50)
		var a := m.rng.randf_range(0.0, TAU)
		var rad := 0.030 if z > -0.76 else 0.017
		var o := Vector3(cos(a) * rad, (0.0 if z > -0.76 else 0.022) + sin(a) * rad - (0.02 if z > -0.76 else 0.0), z)
		var drop := Vector3(cos(a) * 0.012, -m.rng.randf_range(0.012, 0.050), m.rng.randf_range(-0.016, 0.016))
		m.rod(o, o + drop, 0.0034, M.PLAIN, [camo[0], camo[1], camo[2]][k % 3], 6.0, 4, 0.0012)
	for z in [-0.80, -0.86, -0.92, -0.98]:
		m.rod(Vector3(0, 0.022, z), Vector3(0, 0.022, z - 0.036), 0.0172, M.PLAIN, stock, 5.0, 14)
	# bipod
	for s in [-1.0, 1.0]:
		m.rod(Vector3(0.012 * s, -0.05, -0.73), Vector3(0.115 * s, -0.270, -0.77), 0.0075, M.PLAIN, iron, 1.0, 8)
		m.rod(Vector3(0.115 * s, -0.270, -0.77), Vector3(0.122 * s, -0.285, -0.772), 0.012, M.PLAIN, dark, 0.0, 8)
	# the right hand on the grip, gloved, and its sleeve
	var glove := Color("4a443a")
	var sleeve: Color = Color("7c8468")
	m.blob(Vector3(0.012, -0.095, -0.175), Vector3(0.080, 0.090, 0.095), M.PLAIN, glove, 0.2, 14, 9)
	for k in 3:
		m.rod(Vector3(0.036, -0.082 - k * 0.022, -0.185), Vector3(-0.022, -0.086 - k * 0.022, -0.222), 0.0115, M.PLAIN, glove.lightened(0.05), 6.0, 9)
	m.rod(Vector3(0.028, -0.058, -0.165), Vector3(0.032, -0.052, -0.262), 0.0105, M.PLAIN, glove.lightened(0.05), 6.0, 9)
	m.rod(Vector3(0.022, -0.110, -0.135), Vector3(0.110, -0.215, 0.06), 0.036, M.PLAIN, sleeve, 5.0, 14, 0.056)
	m.rod(Vector3(0.020, -0.106, -0.145), Vector3(0.030, -0.120, -0.118), 0.038, M.PLAIN, glove.darkened(0.2), 6.0, 14)
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh()
	mi.material_override = view._shader(GUN, {"detail": M.art("ground"), "stones": M.art("trail"), "camo_a": camo[0], "camo_b": camo[1], "camo_c": camo[2], "neon": 1.0 if neon else 0.0})
	add_child(mi)
	if neon:
		add_child(view.wires(m, Color("29e6ff"), 0.0004))
	if is_inside_tree():
		cam.current = true
		muzzle = cam.unproject_position(Vector3(0, 0.022, end)) / Vector2(size)
	render_target_update_mode = SubViewport.UPDATE_ONCE

# ---------- the edge of the hide ----------

## What you lie behind, out of focus along the foot of the picture: drawn once, small, and spread (that is the blur).
class Lip extends SubViewport:
	## Out of focus: what lies a hand's breadth away is spread wide.
	const BLUR := """
shader_type canvas_item;
void fragment() {
	vec4 s = vec4(0.0);
	float n = 0.0;
	for (int i = 0; i < 10; i++) {
		float k = sqrt((float(i) + 0.5) / 10.0);
		vec2 o = vec2(cos(float(i) * 2.39996), sin(float(i) * 2.39996)) * k * vec2(0.0058, 0.0211);
		vec4 c = texture(TEXTURE, UV + o);
		s += vec4(c.rgb * c.a, c.a);
		n += 1.0;
	}
	COLOR = vec4(s.rgb / max(s.a, 0.001), s.a / n);
}
"""
	var _key := ""
	func _init() -> void:
		size = Vector2i(500, 138)
		transparent_bg = true
		own_world_3d = true
		Warm.smooth(self, Viewport.MSAA_4X)
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		gui_disable_input = true

	func make(view) -> void:
		var e = view.engine
		var key := "%s|%s|%s|%s" % [e.loc, e.tod, e.wx, view.skin]
		if key == _key:
			return
		_key = key
		for c in get_children():
			remove_child(c)
			c.queue_free()
		if view.neon():
			render_target_update_mode = SubViewport.UPDATE_ONCE
			return
		var l: Dictionary = Look.light(e.loc, e.tod, e.wx, view.skin, view.pal)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = l.amb
		env.ambient_light_energy = maxf(l.amb_e, 0.3) * 0.8
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_white = 1.6
		var cam := Camera3D.new()
		cam.environment = env
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = 4.0
		cam.position = Vector3(0, 0.55, 5)
		add_child(cam)
		for q in [[l.sun, float(l.sun_e), sun_way(l)], [l.fill, float(l.fill_e) + 0.15, Vector3(0.3, -0.5, -0.8)]]:
			var s := DirectionalLight3D.new()
			s.light_color = q[0]
			s.light_energy = q[1]
			add_child(s)
			s.look_at_from_position(Vector3.ZERO, q[2], Vector3.UP)
		var m := M.new()
		m.rng.seed = 3
		var g: Dictionary = Look.GROUND[e.loc]
		if e.loc in ["harbour", "city"]:        # a parapet
			m.box(Vector3(0, -0.7, 0), Vector3(4.6, 0.86, 0.5), M.CONCRETE, Color("8a8b8c"))
			m.box(Vector3(0, 0.16, 0.05), Vector3(4.6, 0.07, 0.6), M.CONCRETE, Color("a2a2a0"))
		else:                                   # sandbags
			m.sacks(Vector3(-1.1, -0.35, 0), 2.6, 0.62, (g.dirt as Color).lightened(0.12))
			m.sacks(Vector3(1.4, -0.42, 0.1), 2.6, 0.62, (g.dirt as Color).lightened(0.05))
		var mi := MeshInstance3D.new()
		mi.mesh = m.mesh()
		mi.material_override = view._walls()
		add_child(mi)
		if e.loc in ["jungle", "desert", "canyon", "alpine"]:
			var leaf: Color = {"jungle": Color("5a8a3c"), "desert": Color("b89c58"), "canyon": Color("b08c50"), "alpine": Color("a08e62")}[e.loc]
			for k in 5:
				var b := MeshInstance3D.new()
				b.mesh = Plants.fern(k, 0.9, leaf, 1.0) if e.loc == "jungle" and k % 2 == 0 else Plants.grass(k, 0.75, 1.0, 34, leaf)
				b.material_override = Plants.material(0.0)
				b.position = Vector3([-1.9, -1.45, -0.7, 0.45, 1.5][k], -0.22 + 0.05 * (k % 3), 0.35)
				add_child(b)
		if is_inside_tree():
			cam.current = true
		render_target_update_mode = SubViewport.UPDATE_ONCE

	func sun_way(l: Dictionary) -> Vector3:
		return -(l.dir as Vector3)
