extends Node3D

## Turned (3D): light and air. The sky (clouds, stars, moon), sun and moon light, fog, the lamps, rain and
## drifting leaves, the lens picture over everything, and the four quality levels:
##   0 Low        phones and weak built-in chips: small pictures, few shadows, glow, painted halos round the lamps
##   1 Medium     the same on a sharper picture, softer shadows, dust and leaves
##   2 High       PC renderer: contact shade, light in the fog, reflections in the wet street, room reflections
##   3 Ultra      PC renderer: bounced light (SSIL; no SDFGI: it took all colour out of the street, docs/claude/turned2.md), stone with real depth, skin that lets light in, all lamps throw shadows
## The PC-only parts are left off by themselves on the phone renderer.

const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")

const Air = preload("res://scripts/games/turned2/turned2_air.gd")

const NAMES := ["Low", "Medium", "High", "Ultra"]

const SKY := "shader_type sky;
uniform float clock = 0.0;
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float moon = 0.0;
uniform float cover = 0.55;
uniform float bolt = 0.0;
uniform float indoor = 0.0;
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform vec3 moon_dir = vec3(-0.4, 0.6, -0.5);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D moon_tex : source_color, filter_linear_mipmap;
uniform sampler2D city_tex : filter_linear, repeat_enable;        // the rest of the city along the horizon (tools/turned2_skyline.py)
uniform float city = 0.0;
uniform float haze = 0.10;
float cloud(vec2 p) {
	float a = texture(noise_tex, p + vec2(clock * 0.0016, clock * 0.0005)).r;
	a += 0.50 * texture(noise_tex, p * 2.3 + vec2(clock * 0.0022, 0.3)).g;
	a += 0.22 * texture(noise_tex, p * 5.9 - vec2(clock * 0.0030, 0.0)).b;
	return a / 1.72;
}
void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 top = mix(vec3(0.006, 0.013, 0.024), vec3(0.105, 0.185, 0.255), day);
	vec3 low = mix(vec3(0.017, 0.032, 0.043), vec3(0.42, 0.47, 0.47), day);
	float toward = max(0.0, dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(sun_dir.x, 0.0, sun_dir.z))));
	low = mix(low, mix(vec3(0.20, 0.105, 0.10), vec3(0.92, 0.42, 0.16), toward * toward), dusk);
	top = mix(top, vec3(0.055, 0.075, 0.125), dusk * 0.7);
	vec3 c = mix(low, top, pow(up, 0.45));
	float sd = max(0.0, dot(d, sun_dir));
	c += vec3(1.0, 0.72, 0.42) * (pow(sd, 600.0) * 5.0 + pow(sd, 24.0) * 0.30 + pow(sd, 5.0) * 0.07) * max(day, dusk);
	// stars
	float dark = (1.0 - day) * (1.0 - dusk);
	if (dark > 0.02 && d.y > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 q = d * 190.0;
		vec3 id = floor(q);
		float r = fract(sin(dot(id, vec3(12.98, 78.23, 37.71))) * 43758.5453);
		float s = step(0.9965, r) * smoothstep(0.42, 0.05, length(fract(q) - 0.5));
		c += vec3(0.75, 0.86, 1.0) * s * (0.55 + 0.45 * sin(clock * (1.0 + r * 3.0) + r * 90.0)) * dark * smoothstep(0.02, 0.30, d.y) * 1.3;
	}
	// the moon
	float md = max(0.0, dot(d, moon_dir));
	vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
	vec3 my = cross(moon_dir, mx);
	vec2 mu = vec2(dot(d, mx), -dot(d, my)) / 0.085;
	vec4 mt = md > 0.9 ? texture(moon_tex, mu * 0.5 + 0.5) : vec4(0.0);
	float mk = moon * step(length(mu), 1.0) * mt.a;
	c = mix(c, mt.rgb * vec3(1.15, 1.18, 1.10) * 1.5, mk);
	c += vec3(0.42, 0.55, 0.66) * (pow(md, 220.0) * 0.55 + pow(md, 18.0) * 0.11) * moon * (1.0 - mk);
	// two sheets of torn cloud, lit from behind by whichever is up
	if (d.y > -0.02) {
		vec2 p = d.xz / (up + 0.16);
		float n1 = cloud(p * 0.115);
		float n2 = cloud(p * 0.115 + (moon_dir.xz * moon + sun_dir.xz * day) * 0.013);
		float k = smoothstep(1.0 - cover - 0.10, 1.0 - cover + 0.16, n1);
		float thin = clamp((n1 - n2) * 7.0 + 0.5, 0.0, 1.0);
		vec3 dayc = mix(vec3(0.20, 0.235, 0.26), vec3(0.66, 0.67, 0.64), thin);
		vec3 nightc = mix(vec3(0.010, 0.017, 0.024), vec3(0.050, 0.075, 0.092) + vec3(0.30, 0.40, 0.46) * pow(md, 6.0), thin * moon + 0.06);
		vec3 duskc = mix(vec3(0.075, 0.065, 0.095), mix(vec3(0.42, 0.20, 0.17), vec3(1.0, 0.48, 0.20), toward), thin);
		vec3 cc = mix(mix(nightc, dayc, day), duskc, dusk);
		cc += vec3(0.75, 0.85, 1.0) * bolt * (0.35 + thin);
		c = mix(c, cc, k * smoothstep(-0.02, 0.10, d.y) * 0.94);
	}
	// the far side of the city: two rows of roofs in the haze, the smoke of its chimneys, a light here and there
	if (city > 0.01 && d.y < 0.243) {
		vec2 cu = vec2(atan(d.x, d.z) * 0.15915494 + 0.5, 1.0 - clamp(d.y / (length(d.xz) * 0.2493), 0.003, 0.997));
		vec4 t = textureLod(city_tex, vec2(cu.x, cu.y * 0.5), 0.0);
		vec2 drift = (texture(noise_tex, vec2(cu.x * 9.0 - clock * 0.004, cu.y * 0.6 + clock * 0.002)).rg - 0.5) * vec2(0.0035, 0.05) * (1.0 - cu.y);
		float sm = textureLod(city_tex, vec2(cu.x, 0.5 + clamp(cu.y + drift.y, 0.004, 0.996) * 0.5) + vec2(drift.x, 0.0), 0.0).r;
		vec3 dark = mix(mix(vec3(0.006, 0.010, 0.016), vec3(0.115, 0.150, 0.185), day), vec3(0.060, 0.046, 0.075), dusk);
		vec3 air_c = mix(low, c, 0.35);
		c = mix(c, mix(dark * 1.5, air_c, 0.35), sm * 0.75 * city);
		c = mix(c, mix(dark, air_c, min(0.50 + haze, 0.95)), t.r * city);
		c = mix(c, mix(dark, air_c, min(0.26 + haze, 0.90)), t.g * city);
		c += vec3(1.0, 0.58, 0.22) * t.b * (0.65 - haze) * smoothstep(0.75, 0.15, day) * city;
	}
	c += vec3(0.5, 0.6, 0.75) * bolt * 0.25;
	if (d.y < 0.0) { c = mix(c, low * 0.45, smoothstep(0.0, -0.25, d.y)); }
	COLOR = c * (1.0 - indoor);
}
"

## Things that hang in the air and never end: a box of n small cards that wraps round the camera.
const DRIFT := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, BLEND;
uniform float clock = 0.0;
uniform vec3 box = vec3(16.0, 9.0, 16.0);
uniform vec3 vel = vec3(0.3, -7.0, 0.1);
uniform float sway = 0.0;
uniform vec2 size = vec2(0.006, 0.40);
uniform vec4 col : source_color = vec4(0.6, 0.7, 0.75, 0.25);
uniform float spin = 0.0;
uniform float soft = 0.0;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float use_tex = 0.0;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform float light = 1.0;
varying vec2 v_uv;
varying float v_a;
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float r = INSTANCE_CUSTOM.w;
	vec3 p = seed * box + vel * clock * (0.75 + 0.5 * r);
	p.x += sin(clock * (0.6 + r) + r * 40.0) * sway;
	p.z += cos(clock * (0.5 + r) + r * 71.0) * sway;
	vec3 cam = CAMERA_POSITION_WORLD;
	p = cam + mod(p - cam, box) - box * 0.5;
	vec3 to = normalize(cam - p);
	vec3 up;
	vec3 side;
	if (spin > 0.0) {
		float a = clock * spin * (0.5 + r) + r * 60.0;
		up = normalize(vec3(sin(a), cos(a * 0.7), cos(a)));
		side = normalize(cross(up, vec3(0.3, 0.2, 0.9)));
	} else {
		up = length(size - size.yy) < 0.0001 ? INV_VIEW_MATRIX[1].xyz : normalize(vel);
		side = normalize(cross(up, to));
		up = length(size - size.yy) < 0.0001 ? up : up;
	}
	float s = 0.6 + 0.8 * r;
	VERTEX = p + side * VERTEX.x * size.x * s + up * VERTEX.y * size.y * s;
	v_uv = UV;
	float d = length(cam - p);
	v_a = smoothstep(box.x * 0.5, box.x * 0.32, d) * smoothstep(0.25, 0.8, d);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	float a = v_a * col.a;
	vec3 c = col.rgb;
	if (use_tex > 0.5) {
		vec4 t = texture(tex, cell.xy + v_uv * cell.zw);
		a *= t.a;
		c *= t.rgb;
	} else {
		vec2 q = abs(v_uv - 0.5) * 2.0;
		a *= soft > 0.5 ? smoothstep(1.0, 0.0, length(q)) : (1.0 - q.x) * (1.0 - q.y * q.y);
	}
	ALBEDO = c * light;
	ALPHA = a;
}
"

const HALO := "shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float clock = 0.0;
uniform float glow = 1.0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_c;
varying float v_k;
varying float v_r;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX *= s;
	v_c = COLOR.rgb;
	v_r = s * 0.34;
	float d = length(CAMERA_POSITION_WORLD - w);
	v_k = smoothstep(0.6, 2.6, d) * (0.9 + 0.1 * sin(clock * 7.0 + w.x * 3.0) * sin(clock * 3.1 + w.z));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(0.0, 1.0 - r), 2.4);
	// a ball of lit air, not a card: it thins out where the ground or a wall cuts into it
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	a *= smoothstep(-v_r * 2.4, v_r * 0.8, VERTEX.z - q.z / q.w);
	ALBEDO = v_c * a * v_k * glow;
	ALPHA = a;
}
"

## The lens over the finished 3D picture (put on the SubViewportContainer by turned2_world.gd).
const LENS := "shader_type canvas_item;
uniform float clock = 0.0;
uniform float vignette = 0.42;
uniform float grain = 0.045;
uniform float hunger = 0.0;
uniform float throb = 0.0;
uniform float burn = 0.0;
uniform float sense = 0.0;
uniform float blur = 0.0;
uniform float lids = 0.0;
uniform float black = 0.0;
uniform float cold = 0.0;
uniform float pop = 1.0;           // how much of the colour below: none on an old screen test, all of it in play
uniform vec3 shade_c = vec3(0.965, 1.0, 1.055);      // what the hour makes of the shade, and of the light
uniform vec3 light_c = vec3(1.045, 1.0, 0.935);
uniform float flip = 0.0;          // under the photographer's cloth everything hangs upside down
uniform sampler2D glow_tex : filter_linear, repeat_disable;
uniform float glow_on = 0.0;
uniform float glow_k = 1.0;
uniform float step_ = 1.0;         // one drawn pixel of the 3D picture, in pixels of the screen
void fragment() {
	vec2 c = UV - 0.5;
	float r2 = dot(c, c);
	vec2 off = c * r2 * (0.010 + throb * 0.05 + hunger * 0.02);
	vec2 uv = (flip > 0.5 ? vec2(1.0) - UV : UV) + c * throb * 0.012 * sin(clock * 9.0);
	if (burn > 0.01) { uv += vec2(sin(UV.y * 60.0 + clock * 9.0), cos(UV.x * 50.0 + clock * 7.0)) * 0.0016 * burn * smoothstep(0.02, 0.25, r2); }
#ifdef LOW
	vec3 col = texture(TEXTURE, uv).rgb;
	// the picture is drawn small and blown up: this brings the edges back, never past what stands next to them
	vec2 e = TEXTURE_PIXEL_SIZE * step_;
	vec3 s1 = texture(TEXTURE, uv + vec2(e.x, e.y * 0.35)).rgb;
	vec3 s2 = texture(TEXTURE, uv - vec2(e.x, e.y * 0.35)).rgb;
	vec3 s3 = texture(TEXTURE, uv + vec2(-e.x * 0.35, e.y)).rgb;
	vec3 s4 = texture(TEXTURE, uv - vec2(-e.x * 0.35, e.y)).rgb;
	vec3 lo = min(min(s1, s2), min(s3, s4));
	vec3 hi = max(max(s1, s2), max(s3, s4));
	vec3 room = (hi - lo) * 0.18;
	col = clamp(col + (col * 4.0 - s1 - s2 - s3 - s4) * 0.30, min(lo, col) - room, max(hi, col) + room);
	// the glow, put together small beforehand (turned2_glow.gd)
	vec3 g1 = texture(glow_tex, uv).rgb * glow_on;
	col += g1 * 0.72 * glow_k * (1.0 - min(col, vec3(1.0)));
#else
	vec3 col = vec3(texture(TEXTURE, uv + off).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - off).b);
#endif
	if (blur > 0.01) {
		vec3 s = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 2.399;
			s += texture(TEXTURE, uv + vec2(cos(a), sin(a) * 1.6) * sqrt(float(i) + 0.5) * 0.0060 * blur).rgb;
		}
		col = mix(col, s / 12.0, min(1.0, blur * 1.5));
	}
	float g = dot(col, vec3(0.30, 0.59, 0.11));
	// hunger takes the colour out of everything but red
	if (hunger > 0.004) {
	float red = smoothstep(0.02, 0.22, col.r - max(col.g, col.b));
	col = mix(col, vec3(g) * vec3(1.02, 0.94, 0.94) + vec3(red * 0.35, 0.0, 0.0), hunger * (1.0 - red * 0.6) * 0.75);
	}
	// the senses: the dark opens, cold and clear, and lamps burn
	if (sense > 0.004) col = mix(col, pow(max(col, vec3(0.0)), vec3(0.72)) * vec3(0.92, 1.05, 1.10) + smoothstep(0.6, 1.0, g) * vec3(0.25, 0.15, 0.05), sense * 0.6);
	col *= mix(vec3(1.0), vec3(0.88, 0.97, 1.10), cold);
	float v = 1.0 - smoothstep(0.10, 0.62, r2 * (1.0 + throb * 0.8)) * (vignette + throb * 0.5 + hunger * 0.25);
	col *= v;
	if (throb > 0.004) col += vec3(0.75, 0.04, 0.03) * throb * smoothstep(0.12, 0.5, r2) * 0.55;
	if (burn > 0.004) col = mix(col, col * vec3(1.5, 0.85, 0.6) + vec3(0.55, 0.16, 0.02) * smoothstep(0.08, 0.45, r2), burn * 0.8);
	float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy) + floor(clock * 61.0) * 5.588238, vec2(0.06711056, 0.00583715)))) - 0.5;
	col += n * grain * (1.0 - 0.5 * g);
	// warm where the light falls, cool in the shade; what is dull gets more colour than what has plenty; a painter's contrast round the middle
	col *= mix(shade_c, light_c, smoothstep(0.06, 0.60, g));
	float hi_ = max(col.r, max(col.g, col.b));
	float dull = 1.0 - clamp((hi_ - min(col.r, min(col.g, col.b))) / max(hi_, 0.05), 0.0, 1.0);
	col = max(mix(vec3(dot(col, vec3(0.30, 0.59, 0.11))), col, 1.0 + 0.42 * pop * dull * (1.0 - hunger)), vec3(0.0));
	vec3 x_ = min(col, vec3(1.0));
	col = mix(col, x_ * x_ * (3.0 - 2.0 * x_) * 0.90 + x_ * 0.16, 0.40 * pop * smoothstep(0.02, 0.42, g));
	col += shade_c * 0.020 * pop * (1.0 - smoothstep(0.0, 0.16, g)) * (1.0 - black);
	// eyelids
	float open_ = mix(0.80, 0.0, lids) * (1.0 - 1.15 * c.x * c.x);
	col *= smoothstep(open_ + 0.05, open_ - 0.05, abs(c.y) - 0.0) * (1.0 - black);
	COLOR = vec4(col, 1.0);
}
"

var level := 1
var forward := false            # the PC renderer (Forward+): the only one that has the costly parts
var env: Environment
var world_env: WorldEnvironment
var lens: ShaderMaterial = null  # the screen shader: it gets the colours of the hour (set_time)
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var dome: MeshInstance3D = null # levels 0 and 1: the sky you see is a mesh; the Sky that lights the place then stands still
var _sky_key := []
var mats: Mats
var clock := 0.0
var indoor := false
var night := 0.0
var sense := 0.0
var clear_eyes := 0.0               # Santa Lucia (phase 3): the night stands open for her, 0..1
var glow_k := 1.0
var rain := 0.0
var wet := 0.0
var bolt := 0.0
var fog_base := 0.012
var lamps: Array = []           # {"light": OmniLight3D, "energy", "kind", "seed", "halo"}
var _lamp_root: Node3D
var _halo_mat: ShaderMaterial
var _drifts := {}               # name -> [MultiMeshInstance3D, ShaderMaterial]
var _sun_dir := Vector3(0.4, 0.5, 0.3)
var _cfg := {}
var _sky_wait := 0.0
var _next_bolt := 20.0

static func forward_plus() -> bool:
	return RenderingServer.has_method("get_current_rendering_method") and str(RenderingServer.call("get_current_rendering_method")) == "forward_plus"

static func is_weak(gpu: String) -> bool:
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## The level a device starts on.
static func auto_level() -> int:
	var gpu := RenderingServer.get_video_adapter_name()
	if is_weak(gpu) or "llvmpipe" in gpu or "SwiftShader" in gpu:
		return 0
	if forward_plus():
		var kind := RenderingServer.get_video_adapter_type()
		if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return 3 if ("RTX" in gpu or "RX 6" in gpu or "RX 7" in gpu or "RX 9" in gpu or "Arc" in gpu) else 2
		return 1
	if "Adreno" in gpu:
		return 1 if gpu.to_int() >= 640 or gpu.get_slice("Adreno", 1).to_int() >= 640 else 0
	if "Mali" in gpu:
		return 1 if ("G7" in gpu or "G6" in gpu) else 0
	return 1

## The 3D window's own settings.
static func setup_view(v: SubViewport, lv: int) -> void:
	var fwd := forward_plus()
	var gpu := RenderingServer.get_video_adapter_name()
	v.own_world_3d = true
	v.msaa_3d = Viewport.MSAA_DISABLED           # loses the Vulkan device on older Adreno drivers (mini_golf_3d_game.gd)
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	v.use_taa = false
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	v.positional_shadow_atlas_size = [1024, 2048, 4096, 8192][lv]
	v.positional_shadow_atlas_16_bits = lv < 2
	v.mesh_lod_threshold = [2.5, 1.5, 1.0, 0.7][lv]
	match lv:
		0:
			v.scaling_3d_scale = 0.58 if is_weak(gpu) else 0.70
		1:
			v.scaling_3d_scale = 0.85
			if not "Adreno" in gpu:
				v.msaa_3d = Viewport.MSAA_2X
				v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		2:
			v.scaling_3d_scale = 1.0
			if fwd:
				v.use_taa = true
			else:
				v.msaa_3d = Viewport.MSAA_4X if not "Adreno" in gpu else Viewport.MSAA_DISABLED
			v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if fwd else Viewport.SCREEN_SPACE_AA_FXAA
		3:
			v.scaling_3d_scale = 1.0
			if fwd:
				v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
				v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			else:
				v.msaa_3d = Viewport.MSAA_4X if not "Adreno" in gpu else Viewport.MSAA_DISABLED
	v.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][lv]

func build(lv: int, m: Mats) -> void:
	level = lv
	mats = m
	forward = forward_plus()
	env = Environment.new()
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("noise_tex", m.noise)
	sky_mat.set_shader_parameter("moon_tex", load(Mats.TEX + "moon.webp"))
	sky_mat.set_shader_parameter("city_tex", load(Mats.TEX + "skyline.webp"))
	sky.sky_material = sky_mat
	sky.radiance_size = [Sky.RADIANCE_SIZE_32, Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_256][lv]
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	if lv < 2:
		# every change of a Sky's values makes Godot work out its light on everything again (100 ms on a small Intel chip:
		# docs/claude/beached2.md), and clouds move all the time: so they move on a dome, and the Sky only follows the hour
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		dome = _make_dome(m)
		add_child(dome)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.16
	env.glow_enabled = lv > 0                     # level 0: the lens has a small one of its own (18 ms cheaper on a UHD 600)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.95
	env.glow_hdr_scale = 2.0
	env.glow_intensity = 0.65
	env.glow_strength = 1.05
	env.glow_bloom = 0.03
	for i in 7:
		env.set_glow_level(i, [0.0, 0.5, 0.9, 0.7, 1.0, 0.4, 0.0][i])
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.35 if lv >= 1 else 0.0
	env.fog_sun_scatter = 0.10
	if forward:
		env.ssao_enabled = lv >= 2
		env.ssao_radius = 1.1
		env.ssao_intensity = 2.4
		env.ssao_power = 1.6
		env.ssao_detail = 0.6
		env.ssao_light_affect = 0.12
		env.ssil_enabled = lv >= 3
		env.ssil_intensity = 0.9
		env.ssil_radius = 4.0
		env.ssr_enabled = lv >= 2
		env.ssr_max_steps = 48 if lv == 2 else 96
		env.ssr_fade_in = 0.12
		env.ssr_fade_out = 2.2
		env.ssr_depth_tolerance = 0.35
		env.volumetric_fog_enabled = lv >= 2
		env.volumetric_fog_length = 64.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_anisotropy = 0.45
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_ambient_inject = 0.10
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if lv >= 3 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if lv >= 3 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		if lv >= 3:
			RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH)
	else:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if lv >= 1 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192][lv], lv < 3)
	sun = _directional(Color("ffe3b8"))
	moon = _directional(Color("8fb4d8"))
	# what the eye makes of the dark: a faint cool light that goes with her, so a path never turns to ink
	fill = OmniLight3D.new()
	fill.light_color = Color("7fa0b4")
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0        # it is no lamp: it must not light the air round her
	fill.omni_range = 9.0
	fill.omni_attenuation = 1.1
	fill.shadow_enabled = false
	add_child(fill)
	_halo_mat = m.make(HALO)
	_lamp_root = Node3D.new()
	add_child(_lamp_root)

func _directional(c: Color) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = c
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	l.shadow_enabled = true
	l.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][level]
	l.directional_shadow_max_distance = [28.0, 42.0, 70.0, 90.0][level]
	l.directional_shadow_blend_splits = level >= 3
	l.light_angular_distance = 0.6 if level >= 3 and forward else 0.0
	l.shadow_blur = 1.2
	l.shadow_bias = 0.05
	l.shadow_normal_bias = 1.6
	l.light_volumetric_fog_energy = 0.8
	add_child(l)
	return l

## cfg: indoor, fog (density), fog_col, mist (volumetric), cover (clouds), rain, wet, leaves, dust, ambient (Color), amb (energy), sky_amb,
## exposure, grade [contrast, saturation], sun_yaw
func set_area(cfg: Dictionary) -> void:
	_cfg = cfg
	indoor = bool(cfg.get("indoor", false))
	fog_base = float(cfg.get("fog", 0.012))
	for l in [sun, moon]:
		l.directional_shadow_max_distance = ([28.0, 42.0, 70.0, 90.0][level]) * (0.45 if indoor and level < 2 else (0.8 if level == 0 else 1.0))
		# indoors the walls are thin: a shadow that begins too far behind them leaves a bright line along every skirting
		l.shadow_bias = 0.02 if indoor else 0.05
		l.shadow_normal_bias = 0.35 if indoor else 1.6
	rain = float(cfg.get("rain", 0.0))
	wet = float(cfg.get("wet", 0.0))
	mats.put("wet", wet)
	mats.put("rain", rain)
	mats.put("wind", float(cfg.get("wind", 0.0 if indoor else 1.0)))
	_sky_put("cover", float(cfg.get("cover", 0.55)))
	_sky_put("city", 0.0 if indoor else float(cfg.get("city", 1.0)))
	_sky_put("haze", clampf(fog_base * 11.0, 0.05, 0.40))
	mats.put("bank", cfg.get("bank", Vector4.ZERO))
	_sky_key = []
	for k in _drifts:
		_drifts[k][0].queue_free()
	_drifts.clear()
	var n: int = [0, 1, 2, 3][level]
	if rain > 0.0:
		_drift("rain", [260, 700, 1600, 2600][level], {"box": Vector3(15, 9, 15), "vel": Vector3(0.7, -8.5, 0.35), "size": Vector2(0.0075, 0.42), "col": Color(0.62, 0.74, 0.80, 0.20 * rain)}, true)
	if cfg.get("leaves", 0.0) > 0.0 and n > 0:
		_drift("leaves", int([0, 26, 60, 110][level] * float(cfg.leaves)), {"box": Vector3(17, 7, 17), "vel": Vector3(0.75, -0.55, 0.25), "size": Vector2(0.10, 0.10), "col": Color(0.55, 0.42, 0.30, 1.0), "spin": 2.1, "sway": 0.55}, false)
	if cfg.get("dust", 0.0) > 0.0 and n > 0:
		_drift("dust", int([0, 60, 160, 260][level] * float(cfg.dust)), {"box": Vector3(6, 3.4, 6), "vel": Vector3(0.03, -0.015, 0.02), "size": Vector2(0.012, 0.012), "col": Color(1.0, 0.85, 0.62, 0.30), "sway": 0.10, "soft": 1.0}, true)

func _drift(name_: String, n: int, u: Dictionary, add: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = n
	var r := RandomNumberGenerator.new()
	r.seed = hash(name_)
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	mm.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	var mat := mats.make(DRIFT.replace("BLEND", "blend_add" if add else "blend_mix"))
	for k in u:
		mat.set_shader_parameter(k, u[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = mm.custom_aabb
	add_child(mi)
	_drifts[name_] = [mi, mat]

## The light of the place that was worked out in advance (turned2_air.gd read()); {} = there is none: the plain way.
var air := {}
func set_light(a: Dictionary) -> void:
	air = a
	mats.put_air("air_on", 0.0 if a.is_empty() else 1.0)
	if a.is_empty():
		return
	for k in ["l", "s", "d", "e"]:
		if a.has(k):
			mats.put_air("air_" + k, a[k])
	mats.put_air("air_lo", a.lo)
	mats.put_air("air_size", a.size)
	mats.put_air("air_off", float(a.cell) * 0.62)
	mats.put_air("roofed", 1.0 if indoor else 0.0)
	mats.put_air("air_open", float(a.sky))
	_air_now()

## How strong lamps and sky are at this moment.
var _sky_c := Vector3.ONE
var _base_c := Vector3.ZERO
func _air_now() -> void:
	if air.is_empty():
		return
	var k := float(_cfg.get("lamps", 1.5 if indoor else 2.4)) * (1.0 + sense * 0.9) * (0.985 + 0.015 * sin(clock * 8.0) * sin(clock * 3.3))
	if not indoor and _gas:
		k *= clampf(night * 1.4, 0.0, 1.0)
	mats.put_air("lamp_k", Vector3(0.92, 1.0, 1.24) * k * float(air.lamp))        # the eye takes some of the orange out of lamplight
	mats.put_air("sky_k", (_sky_c + Vector3(0.55, 0.65, 0.8) * bolt * 0.5) * float(air.sky))
	mats.put_air("base_k", _base_c)

## The six lamps nearest to her: what wet stone and water mirror.
func _shine() -> void:
	var by: Array = []
	for l in lamps:
		if l.kind != "day" and l.kind != "moon" and (not l.later or burning.has(l.id)):
			by.append([l.light.position.distance_squared_to(eye), l])
	by.sort_custom(func(a, b): return a[0] < b[0])
	var at := PackedVector4Array()
	var c := PackedVector4Array()
	for i in 6:
		if i < by.size():
			var o: OmniLight3D = by[i][1].light
			var e: Color = o.light_color.srgb_to_linear() * float(by[i][1].energy) * (clampf(night * 1.4, 0.0, 1.0) if by[i][1].kind == "gas" and not indoor else 1.0)
			at.append(Vector4(o.position.x, o.position.y, o.position.z, 0.10))
			c.append(Vector4(e.r, e.g, e.b, 0) * smoothstep(1500.0, 700.0, float(by[i][0])))
		else:
			at.append(Vector4(0, -500, 0, 1))
			c.append(Vector4.ZERO)
	mats.put_air("shine_at", at)
	mats.put_air("shine_c", c)

## Who stands on the ground near her (feet), for the soft dark patch under them.
func stand(feet: Array) -> void:
	var v := PackedVector4Array()
	for i in 4:
		v.append(Vector4(feet[i].x, feet[i].y, feet[i].z, 0.72) if i < feet.size() else Vector4(0, -500, 0, 0))
	mats.put_air("folk", v)

## Real lights for the list a turned2_kit.gd made. shadows: how many of them may throw shadows.
var _gas := false
const REAL_OUT := 2.1            # levels 2 and 3: a street lamp against the sky's light of the grid (its glow in the fog stays as it was)
func set_lamps(list: Array, shadows: int) -> void:
	for c in _lamp_root.get_children():
		c.queue_free()
	lamps.clear()
	_lamp_wait = -999.0
	_gas = list.any(func(q): return q.kind == "gas")
	var grid := not air.is_empty()
	var whole: bool = grid and air.whole
	var i := 0
	for d in list:
		var o := OmniLight3D.new()
		o.position = d.pos
		o.light_color = d.color
		o.omni_range = d.range
		o.omni_attenuation = 1.25
		o.light_energy = d.energy
		o.light_specular = 0.7
		o.light_size = 0.06 if level >= 3 and forward else 0.0
		o.shadow_enabled = i < shadows and bool(d.get("shadow", true)) and (not whole or d.kind == "hand")
		if whole and d.kind != "hand" and not d.get("later", false):           # walls and people have its light from the grid; it is here for signs and small things
			o.light_cull_mask = 0xFFFFF & ~(Air.LAYER | 1 << 1)
		elif grid and d.kind == "day":           # (the grid knows better how a window lights a room)
			o.light_cull_mask = 0xFFFFF & ~(Air.LAYER | 1 << 1)
		o.shadow_bias = 0.06
		o.shadow_blur = 1.3
		o.light_volumetric_fog_energy = float(d.get("fog", 1.0)) / (REAL_OUT if grid and not whole and not indoor and d.kind == "gas" else 1.0)
		o.distance_fade_enabled = not indoor or _cfg.get("vast", false)
		o.distance_fade_begin = [20.0, 28.0, 42.0, 70.0][level]
		o.distance_fade_length = 8.0
		o.distance_fade_shadow = [8.0, 12.0, 20.0, 32.0][level]
		_lamp_root.add_child(o)
		var halo: MeshInstance3D = null
		var small: bool = level == 0 and d.kind in ["oil", "candle", "fire"]       # no glow on this level: the flame gets its own
		if d.get("halo", d.kind == "gas" or d.kind == "hand" or small):
			halo = MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			halo.mesh = q
			halo.material_override = _halo_mat
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halo.position = d.pos
			halo.scale = Vector3.ONE * (float(d.range) * (0.42 if not small else 0.11))
			# (the colour rides in the mesh: one small mesh for every lamp colour)
			halo.mesh = _halo_mesh(d.color * 0.16)
			if small:
				halo.visibility_range_end = 30.0       # (two pixels wide out there)
			_lamp_root.add_child(halo)
		lamps.append({"light": o, "energy": float(d.energy), "kind": str(d.kind), "seed": i * 1.7, "halo": halo, "night": bool(d.get("night", false)), "id": str(d.get("id", "")), "on": 1.0, "want": 1.0, "later": bool(d.get("later", false))})
		i += 1

static func _halo_mesh(c: Color) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([c, c, c, c])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## day 0..1, dusk 0..1, moon_k 0..1 and where the two stand in the sky.
func set_time(day: float, dusk: float, moon_k: float, sun_dir: Vector3, moon_dir: Vector3) -> void:
	night = 1.0 - day
	_sun_dir = sun_dir
	var vals := {"day": day * (1.0 - dusk * 0.55), "dusk": dusk, "moon": moon_k, "sun_dir": sun_dir, "moon_dir": moon_dir}
	for k in vals:
		_sky_put(k, vals[k])
	if dome != null:
		var key := [snappedf(day, 0.06), snappedf(dusk, 0.06), snappedf(moon_k, 0.2), sun_dir.snapped(Vector3.ONE * 0.12), _cfg.get("cover", 0.55), indoor]
		if key != _sky_key:
			_sky_key = key
			sky_mat.set_shader_parameter("cover", float(_cfg.get("cover", 0.55)))
			for k in vals:
				sky_mat.set_shader_parameter(k, vals[k])
	mats.put("night", clampf(1.0 - day * 1.1 + dusk * 0.6, 0.0, 1.0))
	# the sun in the panes: gold when it stands low
	mats.put("sun_at", sun_dir)
	mats.put("sun_c", Vector3(1.0, 0.86, 0.62).lerp(Vector3(1.0, 0.46, 0.16), dusk) * (0.0 if indoor else maxf(day, dusk) * float(_cfg.get("sun", 1.0))))
	if lens != null:
		var sh := Vector3(0.92, 0.995, 1.12).lerp(Vector3(0.985, 0.985, 1.055), day).lerp(Vector3(1.0, 0.945, 1.115), dusk)      # night blue, day neutral, dusk violet
		var li := Vector3(1.05, 1.0, 0.92).lerp(Vector3(1.045, 1.005, 0.940), day).lerp(Vector3(1.10, 0.99, 0.87), dusk)
		if indoor:
			sh = Vector3(0.955, 1.0, 1.06)
			li = Vector3(1.055, 1.0, 0.925)
		lens.set_shader_parameter("shade_c", sh)
		lens.set_shader_parameter("light_c", li)
		lens.set_shader_parameter("pop", 0.62 if indoor else 1.0)
		lens.set_shader_parameter("glow_k", 0.85 if indoor else lerpf(1.0, 0.50, dusk * minf(1.0, day * 2.5)))      # (the low sun fills the sky: all of it is bright)
	var se := maxf(day, dusk * 0.6) * float(_cfg.get("sun", 1.0))
	sun.visible = se > 0.02 and sun_dir.y > 0.02
	sun.light_energy = se * 3.5
	sun.light_color = Color("ffdcae").lerp(Color("ff9a4c"), dusk)
	if sun.visible:
		sun.look_at_from_position(sun_dir * 10.0, Vector3.ZERO, Vector3.UP if absf(sun_dir.y) < 0.98 else Vector3.RIGHT)
	moon.visible = not sun.visible
	_moon_e = (0.16 + 0.62 * moon_k) * float(_cfg.get("moon", 1.0))
	moon.light_energy = _moon_e
	if moon.visible:
		var md := moon_dir if moon_k > 0.02 else Vector3(0.3, 0.8, 0.35).normalized()
		moon.look_at_from_position(md * 10.0, Vector3.ZERO, Vector3.UP)
	var dayf := maxf(day, dusk * 0.4)
	# the sun lights one side of a street, and that side throws its light back into the shade: most of all when it stands low, morning
	# and late afternoon (the traced grid knows the sky and the lamps, not the sun: it moves)
	var low := (1.0 - smoothstep(0.35, 0.75, sun_dir.y)) * day
	var back := lerpf(0.75, 1.0, low) * day
	if indoor:
		env.background_mode = Environment.BG_SKY if dome == null else Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = (_cfg.get("ambient_night", Color("33404c")) as Color).lerp(_cfg.get("ambient", Color("8f9a9a")), dayf)
		env.ambient_light_energy = lerpf(float(_cfg.get("amb_night", 0.30)) * 1.9, float(_cfg.get("amb", 0.55)) * 1.7, dayf) * (1.45 if level == 0 else 1.0)      # for the lamps level 0 leaves out
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if level < 2 else Environment.REFLECTION_SOURCE_SKY
		env.fog_density = 0.0006
		env.fog_light_color = Color("20262a")
		env.fog_light_energy = 0.4
		if forward and level >= 2:
			env.volumetric_fog_density = float(_cfg.get("mist", 0.012))
			env.volumetric_fog_albedo = Color(0.9, 0.88, 0.84)
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if air.is_empty() else Environment.AMBIENT_SOURCE_COLOR      # (the grid has the sky's light in it)
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.55
		env.ambient_light_color = Color("27404c").lerp(Color("93a7a8"), dayf)
		env.ambient_light_energy = lerpf(float(_cfg.get("amb_out", 1.6)), 1.65, dayf)
		var fc: Color = (_cfg.get("fog_night", Color("16313a")) as Color).lerp(_cfg.get("fog_day", Color("a7a9aa")), dayf)
		env.fog_light_color = fc.lerp(Color("b58f78"), dusk * 0.40).lerp(Color("aab2b6"), back * 0.55)
		env.fog_light_energy = lerpf(0.55, 0.85, dayf)
		env.fog_sun_scatter = lerpf(0.055, 0.022, maxf(dusk, low))      # the low sun stands in the street: much of it in the fog is brown soup
		env.fog_density = fog_base * lerpf(1.35, float(_cfg.get("fog_day_k", 1.0)), dayf) * (1.0 - 0.45 * dusk * minf(1.0, day * 2.5))
		if forward and level >= 2:
			# at night only the lamps light the air: the sky's own light in it would turn the whole street to milk
			env.volumetric_fog_density = float(_cfg.get("mist", 0.018)) * lerpf(0.42, 0.75 * float(_cfg.get("fog_day_k", 1.0)), dayf)
			env.volumetric_fog_albedo = Color(0.82, 0.90, 0.94)
			env.volumetric_fog_ambient_inject = lerpf(0.02, 0.12, dayf)
			env.fog_density *= 0.75
	# what the grid's numbers are worth now: the sky's colour (outside), the windows' daylight (inside)
	if indoor:
		_sky_c = Vector3(0.98, 1.0, 0.98) * dayf * float(_cfg.get("window", 1.45))
		var am := (_cfg.get("ambient_night", Color("33404c")) as Color).lerp(_cfg.get("ambient", Color("8f9a9a")), dayf).srgb_to_linear()
		_base_c = Vector3(am.r, am.g, am.b) * lerpf(0.50, 0.34, dayf) * float(_cfg.get("least", 1.0))      # ("least" = how far a place is from black where no lamp reaches)
	else:
		_sky_c = (Vector3(0.044, 0.076, 0.104) * float(_cfg.get("amb_out", 1.6))).lerp(Vector3(1.10, 1.17, 1.24), day)
		_sky_c = _sky_c.lerp(Vector3(0.56, 0.42, 0.42), dusk * 0.7)
		if not air.is_empty() and not air.whole:
			_sky_c *= lerpf(0.62, 1.0, dayf)                # (fog lit by lamps and moon already lifts the night on these levels)
		_sky_c *= 1.0 + 0.90 * back
		_base_c = _sky_c * lerpf(0.34, 0.07 + 0.04 * back, dayf)          # no corner is ink
	_air_now()
	env.fog_height = float(_cfg.get("fog_height", 0.0))
	env.fog_height_density = float(_cfg.get("fog_low", 0.0))
	env.tonemap_exposure = float(_cfg.get("exposure", 1.0)) * lerpf(float(_cfg.get("night_exposure", 1.25)) * (1.0 + 0.22 * clear_eyes), 1.0, dayf) * (1.0 if indoor else 1.0 + 0.62 * maxf(dusk * minf(1.0, day * 2.5), maxf(low * 0.55, back * 0.24)))      # the low sun leaves the streets in shade: the eye opens

## Where the faint light of the dark hangs: above and a little on the camera's side of her (the world sets it).
var eye := Vector3.ZERO
var fill: OmniLight3D
var _moon_e := 0.1

func lightning() -> void:
	bolt = 1.0

## Every lamp costs time on every wall it reaches. On the lower levels only the few that matter most where she stands are
## lit; the others fade out, and back in as she comes near.
var burning := {}                 # the ids of the lamps that were out and have been lit (turned2_city.gd)
var _lamp_wait := 0.0
var _shine_wait := 0.0
var _lamp_eye := Vector3.INF
func _choose_lamps(delta: float) -> void:
	var most: int = 3 if not air.is_empty() and air.whole else [4, 9, 99, 99][level]
	if lamps.size() <= most:
		return
	_lamp_wait -= delta
	if _lamp_wait <= 0.0:
		var first := _lamp_wait < -900.0 or eye.distance_to(_lamp_eye) > 6.0      # a new place: no fading in
		_lamp_eye = eye
		_lamp_wait = 0.25
		var by: Array = []
		for l in lamps:
			var off: bool = l.night and night < 0.02 or l.kind == "day" and night > 0.98 or l.later and not burning.has(l.id)
			var d: float = (l.light as OmniLight3D).position.distance_to(eye)
			by.append([-1.0 if off else (99.0 if l.kind == "hand" or l.later and d < 24.0 else float(l.energy) * l.light.omni_range / (2.0 + d * d * 0.35)) + (0.02 if l.want > 0.5 else 0.0), l])
		by.sort_custom(func(a, b): return a[0] > b[0])
		for i in by.size():
			by[i][1].want = 1.0 if i < most and by[i][0] > 0.0 else 0.0
			if first:
				by[i][1].on = by[i][1].want
	for l in lamps:
		l.on = move_toward(l.on, l.want, delta * 1.6)

func _sky_put(what: String, v: Variant) -> void:
	(sky_mat if dome == null else dome.material_override as ShaderMaterial).set_shader_parameter(what, v)

static var _dome_shader: Shader = null
func _make_dome(m: Mats) -> MeshInstance3D:
	if _dome_shader == null:
		_dome_shader = Shader.new()
		_dome_shader.code = SKY.replace("\r", "").replace("shader_type sky;", "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;\nvarying vec3 v_dir;") \
			.replace("void sky() {\n\tvec3 d = EYEDIR;", "void vertex() {\n\tv_dir = VERTEX;\n\tPOSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 40.0, 1.0);\n\tPOSITION.z = POSITION.w * 0.000002;\n}\nvoid fragment() {\n\tvec3 d = normalize(v_dir);") \
			.replace(" && !AT_CUBEMAP_PASS", "").replace("COLOR = c * (1.0 - indoor);", "ALBEDO = c * (1.0 - indoor);")
	var mat := ShaderMaterial.new()
	mat.shader = _dome_shader
	mat.set_shader_parameter("noise_tex", m.noise)
	mat.set_shader_parameter("moon_tex", load(Mats.TEX + "moon.webp"))
	mat.set_shader_parameter("city_tex", load(Mats.TEX + "skyline.webp"))
	var out := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	out.mesh = ball
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
	return out

func tick(delta: float, hand: Vector3 = Vector3.INF) -> void:
	clock = fmod(clock + delta, 3600.0)
	mats.put("clock", clock)
	_sky_wait -= delta
	if _sky_wait <= 0.0:
		_sky_wait = 0.0
		_sky_put("clock", clock)
		_sky_put("bolt", bolt)
	bolt = maxf(0.0, bolt - delta * 3.2)
	if bolt > 0.0 and moon.visible:
		moon.light_energy = _moon_e + bolt * 2.2
	var dark := clampf(night * 1.4, 0.0, 1.0)
	mats.put("glow", glow_k * (1.0 + sense * 0.6))
	fill.position = eye
	fill.light_energy = (0.10 if indoor else 0.34) * (1.0 if air.is_empty() else 0.45) * (0.25 + 0.75 * dark) * (1.0 + sense)
	fill.visible = level > 0 or not indoor and dark > 0.05
	if not air.is_empty() and air.whole:                     # (the shaders add it themselves: turned2_mats.gd by_her)
		var fc := fill.light_color.srgb_to_linear() * (fill.light_energy if fill.visible else 0.0)
		mats.put_air("fill_at", Vector4(eye.x, eye.y, eye.z, fill.omni_range))
		mats.put_air("fill_c", Vector3(fc.r, fc.g, fc.b))
		fill.visible = false
	_choose_lamps(delta)
	_air_now()
	_shine_wait -= delta
	if _shine_wait <= 0.0:
		_shine_wait = 0.3
		_shine()
	var real_out: bool = not indoor and not air.is_empty() and not air.whole
	for l in lamps:
		var o: OmniLight3D = l.light
		var k: float = l.energy if not l.later or burning.has(l.id) else 0.0
		var s: float = l.seed
		match l.kind:
			"fire":
				k *= 0.82 + 0.13 * sin(clock * 9.0 + s) + 0.09 * sin(clock * 17.3 + s * 3.0) + 0.05 * sin(clock * 31.0)
			"candle", "hand", "oil":
				k *= 0.93 + 0.05 * sin(clock * 6.1 + s) + 0.03 * sin(clock * 14.7 + s * 2.0)
			"day":
				k *= 1.0 - night
			_:
				k *= 0.97 + 0.03 * sin(clock * 8.0 + s * 5.0)
		if l.night or not indoor and l.kind == "gas":
			k *= dark
			if l.halo:
				l.halo.visible = dark > 0.05 and k > 0.0
		if l.kind == "hand" and hand != Vector3.INF:
			o.position = hand
			if l.halo:
				l.halo.position = hand
		k *= l.on
		o.light_energy = k * (1.0 + sense * 0.9) * (REAL_OUT if real_out and l.kind == "gas" else 1.0)
		o.visible = k > 0.01
