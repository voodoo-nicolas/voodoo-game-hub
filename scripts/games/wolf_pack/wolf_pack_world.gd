extends Node3D

## Stonewater in 3D (owner 2026-12-12: "they shouldn't be 2D top down").
## The engine still runs the hunt on its flat map (world px); this node shows it:
## terrain mesh from the map's heights, the forest, animated wolves / elk / deer / bison
## (Quaternius CC0 models in games/wolf_pack/models, see media/CREDITS.json) and two cameras:
## 0 "Behind" = just above and behind the hero, 1 "High" = a steep view, north up.
## The 2D overlays (marks, scent trail, HUD) are projected through screen_xy().
##
## Look pass 2026-12-13 (owner: "do the terrain, the scenery... several wolves, several animals"):
## - ground = chunked mesh + GROUND_SHADER (grass / forest floor / trail / shore / rock on the
##   slopes, per map type palette in LOOKS), small bumps (ground_y), hills beyond the map edge (_build_rim)
## - water = one continuous sheet with ripples (WATER_SHADER), mist at the falls, mud draped on the ground
## - scenery = its own recipe (_build_scenery), no longer the 2D chunk list: groves of 2 tree kinds
##   per 32 m cell from BIOMES, rocks under the cliffs, logs, bushes, ferns, grass, flowers, reeds,
##   lily pads; leaves sway (LEAF_SHADER); far things show to VIS_FAR, ground cover to VIS_NEAR
## - animals = wolf coats (COATS), bite / graze / kick / death animations, a carcass that stays,
##   foxes that only live here (scenery: they run from the pack)

const MODELS := "res://games/wolf_pack/models/"
const S := 1.0 / 64.0          # metres per world px
const HS := 16.0               # metres from the lowest ground to the highest
const STEP := 96.0             # terrain mesh grid, world px
const TCHUNK := 32             # terrain mesh quads per chunk side
const CELL_M := 32.0           # scenery cell, metres
const VIS_FAR := 110.0         # trees and big rocks further than this are not drawn (fog hides the edge)
const VIS_NEAR := 38.0         # ground cover
# const VIS_END := 62.0        # (before 2026-12-13: one range for everything)
## Display settings (owner 2026-12-16: "in the display section of options, a way to adjust the graphics to improve
## game quality / not lose FPS (like lowering view distance)"). Quality: [name, ground cover range m, share of grass and
## flowers drawn, shadows (0 off, 1 near, 2 far), 3D render scale]. View distance: [name, trees and rocks m, camera m].
# const QUALITY := [["Low quality", 24.0, 0.45, 0, 0.75], ["Medium quality", 38.0, 1.0, 1, 1.0], ["High quality", 55.0, 1.0, 2, 1.0]]   # (before 2026-12-22)
## 2026-12-22 (speed pass): a sixth number = how far a tree is drawn as its full model (m); beyond it a cheap stand-in
## shape is drawn (see _stand_in). Shadows 1 = one near sheet (45 m), 2 = four sheets to 90 m.
# const QUALITY := [["Low quality", 24.0, 0.45, 0, 0.75, 30.0], ["Medium quality", 38.0, 1.0, 1, 1.0, 42.0], ["High quality", 55.0, 1.0, 2, 1.0, 58.0]]   # (before the look pass, 2026-12-22)
## 2026-12-22 (look pass): a fourth tier, "Ultra quality" (shadows 3). It is High plus the costly screen and light
## effects of the PC renderer (light bounced off the land = SDFGI, soft contact shade = SSAO, fog with depth and light
## shafts = volumetric fog, softer shadows). Phones (mobile renderer) and the web build cannot do those: there it is
## exactly High (see ultra_ok). Never picked by auto_gfx.
const QUALITY := [["Low quality", 24.0, 0.45, 0, 0.75, 30.0], ["Medium quality", 38.0, 1.0, 1, 1.0, 42.0], ["High quality", 55.0, 1.0, 2, 1.0, 58.0], ["Ultra quality", 55.0, 1.0, 3, 1.0, 58.0]]
const VIEW_DIST := [["Near", 75.0, 320.0], ["Medium", 110.0, 450.0], ["Far", 160.0, 650.0], ["Very far", 230.0, 950.0]]
var gfx_q := 1
var view_d := 1
var vis_far := VIS_FAR
var vis_near := VIS_NEAR
var cover_k := 1.0
var _aa_was: Array = []         # the view's MSAA and screen smoothing before this world changed them
var tree_near := 42.0           # full tree models nearer than this, stand-ins beyond (QUALITY's sixth number)
var _shadows := true            # the sun casts shadows at this quality
const SUB_M := 16.0             # trees are grouped in squares of this size (a quarter of a scenery cell) for the two tiers
var _cam_far := 450.0
var _alt_k := 1.0               # high on the mountain the haze thins and the camera sees further (_altitude)
var fog_b := 45.0                # the haze as the view distance and the height make it (m); the weather starts from it
var fog_e := 130.0
const ALT_FAR := 6.0            # at the summit the camera sees this many times further (2.6 at first: still a whiteout)
var _cell_props := {}           # Vector2i scenery cell -> [[model, map point, height m, turn]] built with that cell
const RIM_M := 150.0           # how far the backdrop hills reach past the map edge
const CARCASS_S := 30.0        # a dead animal stays this long
const OFF_SCREEN := Vector2(-20000, -20000)   # screen_xy() for a point the camera cannot see

# The sky until 2026-12-28 is kept below as SKY_SHADER_0 (flat clouds, one size of star, a plain moon disc).
# The new one (owner: "make the graphics better", second pass) has the SAME uniforms and still no TIME: every change
# of a sky value makes the engine work the sky's light out again (see sky_set), so nothing in it moves by itself.
# The clouds' drift is the shadows on the ground instead (GROUND_SHADER cloud_sh).
const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 cloud_color : source_color;
uniform float cloud_amt = 0.45;
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform sampler2D cloud_tex : repeat_enable, filter_linear;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	// The dome: horizon to zenith, a shade deeper right overhead, and a band of haze low down that glows toward the light.
	vec3 col = mix(horizon_color, top_color, pow(up, 0.5));
	col = mix(col, top_color * 0.8, smoothstep(0.4, 1.0, up) * 0.45);
	float low = pow(1.0 - up, 7.0);
	col += sun_color * low * (0.05 + 0.26 * pow(s, 3.0)) * (1.0 - 0.6 * moon);
	// The sun: a wide glow, a tight one, the disc.
	col += sun_color * (pow(s, 6.0) * 0.22 + pow(s, 60.0) * 0.4 + pow(s, 900.0) * 0.7) * (1.0 - moon);
	// The night's light is a full moon: a disc with seas and a darker limb, a halo round it.
	if (moon > 0.0) {
		col += sun_color * pow(s, 6.0) * 0.2 * moon;
		col += vec3(0.75, 0.8, 0.95) * (pow(s, 300.0) * 0.32 + pow(s, 40.0) * 0.06) * moon;
		float disc = smoothstep(0.99905, 0.99925, s);
		if (disc > 0.0) {
			vec3 mx = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.0)));
			vec3 my = cross(mx, LIGHT0_DIRECTION);
			vec2 mp = vec2(dot(d, mx), dot(d, my)) / 0.0412;
			float seas = texture(cloud_tex, mp * 0.21 + vec2(0.31, 0.62)).r;
			float face = mix(0.66, 1.0, smoothstep(0.38, 0.6, seas)) * mix(0.74, 1.0, sqrt(max(1.0 - dot(mp, mp), 0.0)));
			col = mix(col, vec3(0.98, 0.96, 0.86) * face * 1.25, disc * moon);
		}
	}
	if (d.y > 0.0) {
		float fade = smoothstep(0.02, 0.22, d.y);
		// Clouds: two sizes of puff; a third look a step toward the light tells which edge of a cloud faces it.
		vec2 uv = d.xz / (d.y + 0.18) * 0.11;
		float a = texture(cloud_tex, uv).r;
		float c0 = a * 0.65 + texture(cloud_tex, uv * 2.3 + 0.4).r * 0.35;
		float c = smoothstep(1.0 - cloud_amt, 1.25 - cloud_amt, c0) * fade;
		if (stars > 0.0) {
			float open = stars * (1.0 - c) * smoothstep(0.0, 0.25, d.y);
			// Bright stars, a few of them warm or blue; a dust of faint ones; the Milky Way as a pale band of more dust.
			vec2 g = d.xz / (d.y + 0.4) * 70.0;
			float h = hash(floor(g));
			vec3 tint = mix(vec3(1.0, 0.86, 0.7), vec3(0.75, 0.86, 1.0), fract(h * 91.7));
			col += tint * step(0.985, h) * smoothstep(0.5, 0.1, length(fract(g) - 0.5)) * (0.55 + 0.75 * fract(h * 37.3)) * open;
			float band = exp(-pow(dot(d, normalize(vec3(0.42, 0.5, 0.76))) * 4.5, 2.0));
			float dust = texture(cloud_tex, d.xz * 0.9 + vec2(0.13, 0.57)).r;
			band *= smoothstep(0.3, 0.75, dust);
			vec2 g2 = d.xz / (d.y + 0.4) * 190.0;
			float h2 = hash(floor(g2) + 17.0);
			col += vec3(0.85, 0.9, 1.0) * step(0.972 - 0.06 * band, h2) * smoothstep(0.42, 0.1, length(fract(g2) - 0.5)) * 0.4 * open;
			col += vec3(0.42, 0.47, 0.66) * band * 0.13 * open;
		}
		// High, thin streaks above the puffs (fair weather only).
		float ci = texture(cloud_tex, vec2(uv.x * 0.4 + uv.y * 0.12, uv.y * 2.1) + 0.7).r;
		ci = smoothstep(0.56, 0.92, ci) * fade * clamp(1.5 - cloud_amt * 1.9, 0.0, 1.0) * (1.0 - c);
		col = mix(col, mix(cloud_color, vec3(1.0), 0.25) + sun_color * 0.15 * pow(s, 4.0), ci * 0.26);
		if (c > 0.0) {
			vec2 to_sun = LIGHT0_DIRECTION.xz / (length(LIGHT0_DIRECTION.xz) + 0.001);
			float lit = clamp((a - texture(cloud_tex, uv + to_sun * 0.016).r) * 5.0 + 0.55, 0.0, 1.0);
			float core = smoothstep(1.08 - cloud_amt, 1.55 - cloud_amt, c0);
			vec3 dark = mix(cloud_color * 0.6, top_color, 0.12);
			vec3 bright = cloud_color * 1.06 + sun_color * 0.1 * (1.0 - moon);
			vec3 cc = mix(dark, bright, clamp(lit * (1.0 - core * 0.6), 0.0, 1.0));
			// A rim of light on the clouds near the sun or the moon; far clouds take the horizon's colour.
			cc += sun_color * pow(s, 9.0) * (1.0 - core) * 0.55;
			cc = mix(horizon_color, cc, 0.45 + 0.55 * smoothstep(0.03, 0.4, d.y));
			col = mix(col, cc, c * 0.88);
		}
	}
	COLOR = col;
}
"""

const SKY_SHADER_0 := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 cloud_color : source_color;
uniform float cloud_amt = 0.45;
uniform float stars = 0.0;
uniform float moon = 0.0;
uniform sampler2D cloud_tex : repeat_enable, filter_linear;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR;
	vec3 col = mix(horizon_color, top_color, pow(clamp(d.y, 0.0, 1.0), 0.5));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(s, 6.0) * 0.25 + pow(s, 90.0) * 0.8);
	// A night's light is a full moon: a crisp disc with a halo.
	col += vec3(0.96, 0.95, 0.86) * (smoothstep(0.99905, 0.99925, s) + pow(s, 700.0) * 0.5) * moon;
	if (d.y > 0.0) {
		if (stars > 0.0) {
			vec2 g = d.xz / (d.y + 0.4) * 70.0;
			float h = hash(floor(g));
			col += vec3(0.9, 0.95, 1.0) * step(0.985, h) * smoothstep(0.5, 0.1, length(fract(g) - 0.5)) * stars * smoothstep(0.0, 0.25, d.y);
		}
		vec2 uv = d.xz / (d.y + 0.18) * 0.11;
		float c = texture(cloud_tex, uv).r * 0.65 + texture(cloud_tex, uv * 2.3 + 0.4).r * 0.35;
		c = smoothstep(1.0 - cloud_amt, 1.25 - cloud_amt, c) * smoothstep(0.02, 0.22, d.y);
		col = mix(col, cloud_color, c * 0.85);
	}
	COLOR = col;
}
"""

## Ground: colours from where the fragment is (info picture: r water, g trail, b forest) and how steep it is.
const GROUND_SHADER := """
shader_type spatial;
uniform sampler2D info_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 grid;             // info picture size in cells
uniform float cell_m;          // metres per cell
uniform vec3 grass_a : source_color;
uniform vec3 grass_b : source_color;
uniform vec3 forest_c : source_color;
uniform vec3 dirt_c : source_color;
uniform vec3 shore_c : source_color;
uniform vec3 rock_a : source_color;
uniform vec3 rock_b : source_color;
uniform vec3 snow_c : source_color = vec3(0.9, 0.93, 0.97);
uniform float shore_rough = 1.0;
// The season (2026-12-22, the open world: late autumn turning to winter). season_tex: r = cold (the snow and a wide
// band round it), g = the dry steppe, b = a slow patch noise. season = 0 on every other map (nothing changes there).
uniform sampler2D season_tex : filter_linear, repeat_disable;
uniform float season = 0.0;
uniform vec2 land_m = vec2(1000.0, 1000.0);   // the season picture's span in metres
uniform float season_half = 0.0;              // half a texel of it, metres
uniform vec3 aut_a : source_color = vec3(0.4, 0.43, 0.19);
uniform vec3 aut_b : source_color = vec3(0.6, 0.52, 0.24);
uniform vec3 litter_a : source_color = vec3(0.34, 0.2, 0.1);
uniform vec3 litter_b : source_color = vec3(0.6, 0.36, 0.13);
uniform vec3 steppe_a : source_color = vec3(0.66, 0.56, 0.3);
uniform vec3 steppe_b : source_color = vec3(0.8, 0.7, 0.42);
uniform vec3 frost_c : source_color = vec3(0.68, 0.72, 0.66);
// Look pass 2026-12-22: detail = 1 (Medium and up) nudges the light with a bump picture (grass tufts, leaf litter,
// rock grain); snow has blue hollows and smoother, glinting tops.
uniform sampler2D nrm_tex : filter_linear_mipmap, repeat_enable;
uniform float detail = 1.0;
// The Saltwind Shore (2026-12-28). coast_tex: r = sand, g = salt marsh, one texel per terrain cell like info_tex.
// coast = 0 on every map without a shore.
uniform sampler2D coast_tex : filter_linear, repeat_disable;
uniform float coast = 0.0;
uniform float coast_z0 = 0.0;
uniform float isle_sea_y = 0.0;   // the sea's mean level, metres (sea rock is dark and wet near it)
uniform float isle_z0 = 1000000.0;   // where the Far Isles begin, metres south: from there coast_tex g = heath, not marsh
uniform vec3 sand_a : source_color = vec3(0.87, 0.79, 0.6);
uniform vec3 sand_b : source_color = vec3(0.74, 0.64, 0.45);
uniform vec3 marsh_a : source_color = vec3(0.36, 0.4, 0.2);
uniform vec3 marsh_b : source_color = vec3(0.56, 0.42, 0.22);
// Look pass 2026-12-28: the shadows of the clouds drift over the land (0 = none: night, a grey sky, indoors).
uniform float cloud_sh = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n1 = texture(noise_tex, wp.xz * 0.031).r;
	float n2 = texture(noise_tex, wp.xz * 0.17 + 0.37).r;
	float n3 = texture(noise_tex, wp.xz * 0.83 + 0.11).r;
	vec2 uv = (wp.xz / cell_m + 0.5 + (vec2(n2, n1) - 0.5) * 0.8) / grid;
	vec4 inf = texture(info_tex, uv);
	vec3 info = inf.rgb;
	vec3 g = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1 * 0.65 + n2 * 0.35));
	g *= 0.86 + 0.28 * n3;
	vec3 fl = forest_c * (0.8 + 0.4 * n2);
	float fmask = smoothstep(0.12, 0.55, info.b + (n2 - 0.5) * 0.3);
	float cold = 0.0;
	if (season > 0.0) {
		vec3 se = texture(season_tex, (wp.xz + season_half + (vec2(n2, n1) - 0.5) * 14.0) / land_m).rgb;
		cold = se.r * season;
		float dry = se.g * (1.0 - smoothstep(0.3, 0.7, cold));
		float warm = season * (1.0 - smoothstep(0.08, 0.5, se.r)) * (1.0 - dry);
		// Warm lands: the grass has gone olive and straw, the forest floor is a carpet of fallen leaves
		// (russet to gold in slow patches, speckled), and leaves lie scattered out past the trees' edge.
		vec3 ga = mix(aut_a, aut_b, smoothstep(0.25, 0.7, n1 * 0.5 + n2 * 0.25 + se.b * 0.25)) * (0.84 + 0.32 * n3);
		g = mix(g, ga, warm * 0.9);
		vec3 lit = mix(litter_a, litter_b, smoothstep(0.35, 0.8, n3 * 0.5 + n2 * 0.2 + se.b * 0.3)) * (0.8 + 0.4 * n2);
		fl = mix(fl, lit, warm * 0.85);
		fmask = max(fmask, warm * smoothstep(0.03, 0.3, info.b) * smoothstep(0.52, 0.66, n3));
		// The steppe: dry gold grass.
		vec3 st = mix(steppe_a, steppe_b, smoothstep(0.3, 0.7, n1 * 0.6 + n3 * 0.4)) * (0.86 + 0.28 * n2);
		g = mix(g, st, season * dry);
		fl = mix(fl, st * 0.8, season * dry * 0.6);
	}
	g = mix(g, fl, fmask);
	g = mix(g, dirt_c * (0.85 + 0.3 * n3), smoothstep(0.3, 0.7, info.g + (n2 - 0.5) * 0.25));
	float sh = smoothstep(0.0, 0.07, info.r);
	g = mix(g, shore_c * (0.85 + 0.3 * n2), sh);
	float sandk = 0.0;
	float wetk = 0.0;
	float isle_rk = 0.0;   // the Far Isles (2026-12-29): bare rock on the skerries and sea stacks (coast_tex a)
	if (coast > 0.5 && wp.z > coast_z0) {
		// vec3 cs = texture(coast_tex, uv).rgb;
		vec4 cs = texture(coast_tex, uv);
		isle_rk = smoothstep(0.3, 0.62, cs.a + (n2 - 0.5) * 0.3);
		if (wp.z > isle_z0) {
			// The islands' own ground (look pass 2026-12-29): heather moor in purple and olive with peat showing
			// through, or short green sea turf; never the mainland's straw.
			float hk = cs.g;
			cs.g = 0.0;
			float purple = smoothstep(0.42, 0.6, n1 * 0.5 + n3 * 0.5) * smoothstep(0.6, 0.9, hk);
			vec3 hc = mix(vec3(0.3, 0.4, 0.19), vec3(0.4, 0.42, 0.22), n3);
			// hc = mix(hc, vec3(0.44, 0.25, 0.36), purple) * (0.84 + 0.32 * n2);
			hc = mix(hc, vec3(0.34, 0.19, 0.3), purple * 0.85) * (0.84 + 0.32 * n2);   // (the first purple read as pink in the haze)
			hc = mix(hc, vec3(0.19, 0.16, 0.11), smoothstep(0.7, 0.82, n2 * 0.7 + n1 * 0.3) * smoothstep(0.6, 0.9, hk) * 0.55);
			g = mix(g, hc, clamp(hk * 1.7, 0.0, 0.88) * (1.0 - fmask) * (1.0 - smoothstep(0.3, 0.7, info.g)));
		}
		// Salt marsh: grey-green heath going rust in patches, dark wet hollows between the tussocks.
		float mk = cs.g * (1.0 - sh);
		vec3 mc = mix(marsh_a, marsh_b, smoothstep(0.35, 0.7, n1 * 0.55 + n3 * 0.45)) * (0.84 + 0.3 * n2);
		g = mix(g, mc, mk * 0.85);
		g = mix(g, vec3(0.2, 0.19, 0.13), mk * smoothstep(0.6, 0.72, n2 * 0.6 + n1 * 0.4) * 0.65);
		// Sand: pale and dry up the beach with the wind's ripples in it, dark and smooth where the sea wets it.
		sandk = smoothstep(0.25, 0.6, cs.r + (n2 - 0.5) * 0.3);
		// vec3 sc = mix(sand_a, sand_b, smoothstep(0.3, 0.7, n1 * 0.5 + n2 * 0.5));
		// float rip = sin(wp.x * 2.1 + wp.z * 5.3 + n1 * 14.0) * 0.5 + 0.5;
		// sc *= 0.93 + 0.09 * rip * (1.0 - sh) + 0.08 * (n3 - 0.5);
		// sc = mix(sc, sc * vec3(0.62, 0.6, 0.58), sh);
		// (first try: the mid-size noise made the sand blotchy and the ripples were too faint to see)
		// Wide slow changes of tone, crisp wind ripples near the camera (they fade out before they can shimmer), a
		// dark shining band where the last wave ran up, and a thread of weed along its top.
		vec3 sc = mix(sand_a, sand_b, smoothstep(0.2, 0.8, n1 * 0.8 + n3 * 0.2));
		float nearv = 1.0 - smoothstep(14.0, 48.0, length(VERTEX));
		float rip = sin(wp.x * 1.7 + wp.z * 6.1 + n1 * 18.0 + n2 * 4.0) * 0.5 + 0.5;
		wetk = max(sh, smoothstep(0.25, 0.8, cs.b + (n2 - 0.5) * 0.35) * sandk);
		sc *= 0.9 + 0.2 * rip * rip * nearv * (1.0 - wetk) + 0.05 * (n2 - 0.5);
		sc = mix(sc, sc * vec3(0.6, 0.6, 0.6), wetk);
		float line = smoothstep(0.1, 0.22, cs.b + (n2 - 0.5) * 0.35) * (1.0 - smoothstep(0.22, 0.4, cs.b + (n2 - 0.5) * 0.35));
		sc = mix(sc, vec3(0.2, 0.19, 0.12), line * smoothstep(0.45, 0.7, n3) * 0.55 * nearv);
		g = mix(g, sc, sandk);
	}
	float rk = smoothstep(0.13, 0.25, 1.0 - normalize(wn).y + (n2 - 0.5) * 0.07);
	float strata = texture(noise_tex, vec2(wp.y * 0.45, (wp.x + wp.z) * 0.04)).r;
	vec3 rock = mix(rock_a, rock_b, n1) * (0.72 + 0.56 * strata);
	float isle_wet = 0.0;
	if (isle_rk > 0.0) {
		// Sea rock: darker and wetter low down where the swell reaches, a pale crust of salt and lichen higher up,
		// white streaks under the birds' ledges.
		// float lowk = 1.0 - smoothstep(0.3, 2.2, wp.y - isle_sea_y);
		// vec3 srock = mix(rock, rock * vec3(0.5, 0.52, 0.5), lowk * 0.85);
		// srock = mix(srock, vec3(0.63, 0.6, 0.45), smoothstep(0.58, 0.78, n3 * 0.6 + n2 * 0.4) * (1.0 - lowk) * 0.5);
		// srock = mix(srock, vec3(0.9, 0.9, 0.86), smoothstep(0.7, 0.82, texture(noise_tex, vec2((wp.x + wp.z) * 0.21, wp.y * 0.018)).r) * smoothstep(3.0, 7.0, wp.y - isle_sea_y) * 0.6);
		// (first try: a flat grey with a dark foot. Look pass 2026-12-29: blocks and joints, the tide's bands.)
		float hsea = wp.y - isle_sea_y;
		// Broken into blocks: two sets of joints, dark in the cracks.
		float cr1 = texture(noise_tex, wp.xz * 0.045 + vec2(wp.y * 0.03)).r;
		float cr2 = texture(noise_tex, wp.xz * 0.17 + vec2(0.5, wp.y * 0.05)).r;
		float crack = smoothstep(0.03, 0.0, abs(cr1 - 0.5)) * 0.7 + smoothstep(0.035, 0.0, abs(cr2 - 0.52)) * 0.4;
		// vec3 srock = mix(vec3(0.4, 0.4, 0.39), vec3(0.6, 0.57, 0.52), smoothstep(0.3, 0.7, cr1 * 0.6 + n1 * 0.4)) * (0.72 + 0.56 * strata);
		// (too pale: in the sea haze the stacks read as icebergs) Darker stone, and on the faces upright joints
		// like columns, cut across by the beds.
		// vec3 srock = mix(vec3(0.27, 0.27, 0.29), vec3(0.47, 0.44, 0.4), smoothstep(0.3, 0.7, cr1 * 0.6 + n1 * 0.4)) * (0.66 + 0.68 * strata);
		// (still pale on a flat skerry: these numbers are light values, not screen colours, and 0.47 shows as 0.71)
		vec3 srock = mix(vec3(0.14, 0.14, 0.16), vec3(0.29, 0.27, 0.24), smoothstep(0.3, 0.7, cr1 * 0.6 + n1 * 0.4)) * (0.66 + 0.68 * strata);
		float face = smoothstep(0.25, 0.6, 1.0 - normalize(wn).y);
		float col1 = texture(noise_tex, vec2((wp.x - wp.z) * 0.11, wp.y * 0.006)).r;
		crack += smoothstep(0.05, 0.0, abs(fract(col1 * 9.0) - 0.5)) * face * 0.8;
		srock *= 1.0 - min(crack, 1.0) * 0.55;
		// Lichen on the dry rock: mustard crusts and pale grey-green ones.
		float lich = smoothstep(0.58, 0.72, n3 * 0.5 + cr2 * 0.5) * smoothstep(1.3, 2.6, hsea);
		srock = mix(srock, mix(vec3(0.74, 0.6, 0.18), vec3(0.6, 0.67, 0.55), step(0.5, n2)), lich * 0.6);
		// White under the birds' ledges on the high rocks.
		// float guano = smoothstep(0.6, 0.78, texture(noise_tex, vec2((wp.x + wp.z) * 0.23, wp.y * 0.02)).r) * smoothstep(4.0, 8.0, hsea);
		// srock = mix(srock, vec3(0.93, 0.93, 0.89), guano * 0.65);
		// (that whitewashed the whole stack) Thin streaks running down from a few ledges, high up only.
		float guano = smoothstep(0.71, 0.8, texture(noise_tex, vec2((wp.x + wp.z) * 0.31, wp.y * 0.014)).r) * smoothstep(7.0, 13.0, hsea) * (0.35 + 0.65 * face);
		srock = mix(srock, vec3(0.86, 0.86, 0.82), guano * 0.5);
		// The tide's bands: black weed at the foot, a pale belt of barnacles over it.
		float band = hsea + (n2 - 0.5) * 0.5;
		// srock = mix(srock, vec3(0.74, 0.72, 0.64), (1.0 - smoothstep(0.85, 1.4, band)) * 0.5);
		// srock = mix(srock, vec3(0.64, 0.62, 0.55), (1.0 - smoothstep(0.85, 1.4, band)) * 0.34);   // (a low skerry was all pale)
		srock = mix(srock, vec3(0.4, 0.38, 0.32), (1.0 - smoothstep(0.85, 1.4, band)) * 0.34);
		srock = mix(srock, vec3(0.09, 0.11, 0.07), 1.0 - smoothstep(0.1, 0.6, band));
		isle_wet = isle_rk * (1.0 - smoothstep(0.2, 0.9, band)) * (1.0 - sandk);
		// Rock pools on the low flat shelves: dark still water in the hollows, shining.
		float pool = smoothstep(0.6, 0.66, cr1 * 0.45 + n3 * 0.55) * (1.0 - smoothstep(0.7, 1.9, hsea)) * (1.0 - face);
		srock = mix(srock, vec3(0.03, 0.06, 0.07), pool * 0.85);
		isle_wet = max(isle_wet, pool * isle_rk * (1.0 - sandk));
		rock = mix(rock, srock, isle_rk);
		rk = max(rk, isle_rk * (1.0 - sandk));
	}
	// Snow lying in patches (the open world's North, info alpha): white ground, rock dusted where it is less steep.
	float sn = smoothstep(0.3, 0.7, inf.a + (n1 - 0.5) * 0.35);
	if (cold > 0.0) {
		// Toward the snow line: the ground pales with frost, then the first snow lies in thin patches.
		// g = mix(g, frost_c * (0.88 + 0.2 * n3), smoothstep(0.1, 0.5, cold) * 0.5);
		// sn = max(sn, smoothstep(0.5, 0.68, n2 * 0.5 + n3 * 0.5 + (cold - 0.4) * 0.55) * smoothstep(0.1, 0.3, cold) * 0.85);
		// 2026-12-23: the first snow lay as small hard-edged splotches on mint-green grass. The grass now goes to a
		// dull frosted straw, and the patches are larger drifts with soft edges (the wide noise leads).
		g = mix(g, vec3(0.7, 0.69, 0.6) * (0.88 + 0.2 * n3), smoothstep(0.1, 0.5, cold) * 0.72);
		sn = max(sn, smoothstep(0.44, 0.74, n1 * 0.5 + n2 * 0.35 + n3 * 0.15 + (cold - 0.4) * 0.55) * smoothstep(0.1, 0.3, cold) * 0.9);
	}
	// g = mix(g, snow_c * (0.9 + 0.12 * n3), sn);
	vec3 drift = mix(vec3(0.74, 0.81, 0.93), vec3(0.97, 0.97, 0.96), smoothstep(0.25, 0.75, n1 * 0.6 + n2 * 0.4));
	g = mix(g, snow_c * drift * (0.92 + 0.1 * n3), sn);
	rock = mix(rock, snow_c * (0.82 + 0.1 * strata), sn * smoothstep(0.45, 0.2, 1.0 - normalize(wn).y) * 0.85);
	ALBEDO = mix(g, rock, rk);
	// ROUGHNESS = mix(1.0, shore_rough, sh * (1.0 - rk));
	ROUGHNESS = mix(mix(1.0, shore_rough, sh * (1.0 - rk)), 0.62, sn * (1.0 - rk) * 0.7);
	// ROUGHNESS = mix(ROUGHNESS, 0.32, sandk * sh * (1.0 - rk));   // wet sand shines
	ROUGHNESS = mix(ROUGHNESS, 0.26, sandk * wetk * (1.0 - rk));   // wet sand shines
	ROUGHNESS = mix(ROUGHNESS, 0.22, isle_wet);                    // and so does the weed at the foot of a sea rock
	SPECULAR = 0.25;
	if (cloud_sh > 0.0) {
		vec2 cu = wp.xz * 0.0045 + TIME * vec2(0.0062, 0.0035);
		float cl = texture(noise_tex, cu).r * 0.65 + texture(noise_tex, cu * 2.1 + 0.3).r * 0.35;
		ALBEDO *= 1.0 - cloud_sh * smoothstep(0.47, 0.68, cl);
	}
	if (detail > 0.5) {
		vec3 d1 = texture(nrm_tex, wp.xz * 0.61).rgb * 2.0 - 1.0;
		vec3 d2 = texture(nrm_tex, wp.xz * 0.097 + 0.3).rgb * 2.0 - 1.0;
		float amt = mix(mix(0.3, 0.16, sn), 0.55, rk) * (1.0 - sh * 0.6);
		vec3 nb = normalize(normalize(wn) + vec3(d1.x + d2.x * 0.7, 0.0, d1.y + d2.y * 0.7) * amt);
		NORMAL = normalize((VIEW_MATRIX * vec4(nb, 0.0)).xyz);
	}
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D nrm_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color;
uniform vec3 deep : source_color;
// Look pass 2026-12-22: seen at a low angle the water takes the sky's colour and hides its bed (Fresnel);
// straight down it is clear. sky_c follows the hour (_apply_sky).
uniform vec3 sky_c : source_color = vec3(0.75, 0.85, 0.92);
// The sea (2026-12-28, the Saltwind Shore): its sheet's corners carry red = 0 (lakes and rivers 1). A long slow swell
// under the ripples, green shallows going to deep blue, lines of surf that run in to the beach and a wash of foam
// at the water's edge that comes and goes.
// uniform vec3 sea_shallow : source_color = vec3(0.2, 0.6, 0.58);
// uniform vec3 sea_deep : source_color = vec3(0.05, 0.25, 0.42);
uniform vec3 sea_shallow : source_color = vec3(0.13, 0.6, 0.58);
uniform vec3 sea_deep : source_color = vec3(0.02, 0.19, 0.4);
// The tide (2026-12-29): the sea's corners lie at one level, sea_y, which the game moves up and down; each corner
// carries the height of the bed under it (UV.x), so how deep the sea is here, and where its edge is, follow the level.
uniform float sea_y = -1000.0;
varying vec3 wp;
varying float sea;
varying float bed;
void vertex() {
	if (COLOR.r < 0.5) {
		VERTEX.y = sea_y;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sea = 1.0 - COLOR.r;
	bed = UV.x;
}
void fragment() {
	float w = COLOR.a;
	if (sea > 0.01) {
		float over = sea_y - bed;
		w = mix(w, clamp(0.1 + over / 0.36, 0.0, 1.0) * smoothstep(0.0, 0.03, over), sea);
	}
	vec2 uv = wp.xz * 0.11;
	vec3 a = texture(nrm_tex, uv + TIME * vec2(0.03, 0.017)).rgb;
	vec3 b = texture(nrm_tex, uv * 1.7 - TIME * vec2(0.021, 0.03)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.7;
	vec3 col = mix(shallow, deep, smoothstep(0.2, 0.9, w));
	float foam = smoothstep(0.3, 0.14, w) * smoothstep(0.52, 0.6, texture(noise_tex, wp.xz * 0.6 + TIME * vec2(0.04, 0.02)).r);
	if (sea > 0.01) {
		vec3 sw = texture(nrm_tex, wp.xz * 0.027 + TIME * vec2(0.004, 0.021)).rgb;
		NORMAL_MAP = mix(NORMAL_MAP, sw, 0.45 * sea);
		NORMAL_MAP_DEPTH = mix(0.7, 1.1, sea);
		col = mix(col, mix(sea_shallow, sea_deep, smoothstep(0.12, 0.95, w)), sea);
		float nn = texture(noise_tex, wp.xz * 0.045 + vec2(TIME * 0.01, 0.0)).r;
		float crumble = smoothstep(0.35, 0.6, texture(noise_tex, wp.xz * 0.9 + TIME * vec2(0.03, 0.05)).r);
		float line = smoothstep(0.8, 0.98, sin(w * 9.0 + TIME * 0.55 + nn * 5.0)) * smoothstep(0.96, 0.55, w) * smoothstep(0.1, 0.25, w);
		float wash = smoothstep(0.32 + 0.1 * sin(TIME * 0.6 + nn * 6.0), 0.12, w);
		float caps = step(0.97, w) * smoothstep(0.7, 0.78, nn) * smoothstep(0.6, 0.72, texture(noise_tex, wp.xz * 0.31 - TIME * vec2(0.02, 0.012)).r) * 0.6;
		foam = mix(foam, max(max(line * crumble, wash * (0.55 + 0.45 * crumble)), caps), sea);
	}
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	// col = mix(col, sky_c, fr * 0.55);
	// The sea keeps more of its own colour at a low angle (with the sky's pale haze over all of it, it read as ice).
	col = mix(col, sky_c, fr * mix(0.55, 0.3, sea));
	ALBEDO = mix(col, vec3(0.92), foam * 0.6);
	// ALPHA = clamp(w * 2.4, 0.0, 0.86);
	ALPHA = clamp(w * 2.4, 0.0, 0.86) * mix(0.82, 1.12, fr);
	// The sea hides its bed a few steps out (the pale sand showed through the whole sheet).
	ALPHA = mix(ALPHA, clamp(w * 4.5, 0.0, 0.97), sea);
	// ROUGHNESS = 0.07;
	// ROUGHNESS = 0.05;
	ROUGHNESS = mix(0.05, 0.13, sea);
	// SPECULAR = 0.6;
	SPECULAR = 0.7;
}
"""

## Leaves, grass, flowers: one colour, tinted per plant, swaying more the higher above the root.
## The season's leaf colours (2026-12-22), shared by the leaf shader and the far trees' shader: a plant's
## INSTANCE_CUSTOM carries g = where on the ramp (0 olive green, 0.2 straw, 0.4 gold, 0.6 orange, 0.8 red, 1 russet)
## and b = how far it has turned (0 = the model's own green, 1 = the ramp colour; below 0 = frosted that much).
const RAMP_GLSL := """
// uniform vec3 au0 : source_color = vec3(0.3, 0.38, 0.14);   (before the look pass)
uniform vec3 au0 : source_color = vec3(0.24, 0.31, 0.12);
uniform vec3 au1 : source_color = vec3(0.62, 0.53, 0.15);
uniform vec3 au2 : source_color = vec3(0.84, 0.54, 0.08);
uniform vec3 au3 : source_color = vec3(0.8, 0.33, 0.06);
uniform vec3 au4 : source_color = vec3(0.64, 0.13, 0.07);
uniform vec3 au5 : source_color = vec3(0.37, 0.16, 0.09);
uniform vec3 frost : source_color = vec3(0.66, 0.74, 0.74);
vec3 season_leaf(vec3 own, float hue, float turned, float shade_k) {
	float x = clamp(hue, 0.0, 1.0) * 5.0;
	vec3 c = mix(au0, au1, clamp(x, 0.0, 1.0));
	c = mix(c, au2, clamp(x - 1.0, 0.0, 1.0));
	c = mix(c, au3, clamp(x - 2.0, 0.0, 1.0));
	c = mix(c, au4, clamp(x - 3.0, 0.0, 1.0));
	c = mix(c, au5, clamp(x - 4.0, 0.0, 1.0));
	vec3 o = mix(own, c * shade_k, clamp(turned, 0.0, 1.0));
	return mix(o, frost * shade_k, clamp(-turned, 0.0, 1.0));
}
"""

const LEAF_SHADER := """
shader_type spatial;
render_mode CULL, world_vertex_coords;
uniform vec3 tint : source_color;
uniform float sway = 0.03;
uniform float base = 0.8;
uniform float shade = 1.0;
RAMP
varying vec3 leaf_c;
void vertex() {
	// The sway grows with the height above the plant's own foot (2026-12-17): the foot height comes in
	// INSTANCE_CUSTOM for a MultiMesh, else from MODEL_MATRIX (a lone prop). The offset is worked out in world space
	// and turned back into the mesh's space. (The bare-trunk trees the owner saw were level of detail: _keeps_detail.)
	// 2026-12-22: the shader works in world space (world_vertex_coords), so nothing is turned back any more
	// (it was an inverse(mat3(MODEL_MATRIX)) for every vertex of every leaf).
	float foot = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.r : MODEL_MATRIX[3].y;
	float h = clamp(VERTEX.y - foot - base, 0.0, 14.0);
	float ph = TIME * 1.3 + VERTEX.x * 0.35 + VERTEX.z * 0.27;
	VERTEX += vec3(sin(ph) * sway * h, 0.0, cos(ph * 0.83 + 1.7) * sway * 0.6 * h);
	leaf_c = INSTANCE_CUSTOM.a > 0.5 ? season_leaf(tint, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.b, shade) : tint;
}
void fragment() {
	// Next to the camera a plant thins out (screen-door), so it never hides the wolf.
	float near = smoothstep(NEAR_A, NEAR_B, -VERTEX.z);
	if (near < 1.0) {
		vec2 px = floor(FRAGCOORD.xy);
		float d = fract(dot(px, vec2(0.7548777, 0.5698403)));
		if (d > near) {
			discard;
		}
	}
	ALBEDO = leaf_c * COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
"""

## A far tree (2026-12-22): the stand-in shape of _stand_in, one plain solid material, nothing thrown away per pixel,
## no sway. UV.x = how much of this corner is leaf (the rest snow), UV.y = the leaf's shade, UV2.x = 1 on the trunk.
const FAR_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 tint : source_color;
uniform vec3 wood : source_color;
uniform vec3 snow : source_color = vec3(0.87, 0.9, 0.93);
uniform float shade = 1.0;
RAMP
varying vec3 col;
void vertex() {
	vec3 c = season_leaf(tint, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.b, shade) * UV.y;
	c = mix(snow, c, UV.x);
	col = mix(c, wood, UV2.x) * COLOR.rgb;
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
"""

## The shadow of a near tree is thrown by its stand-in shape (a hundred triangles instead of two thousand). Only
## the faces turned away from the sun are drawn into the shadow, so the tree's own lit side stays in the light.
const HULL_SHADER := """
shader_type spatial;
render_mode cull_front, unshaded;
void fragment() {
	ALBEDO = vec3(0.0);
}
"""


## ---------- look pass 2026-12-22: the shaders below replace LEAF_SHADER, FAR_SHADER and the plain
## StandardMaterial3D of trunks, rocks, logs and props (the old ones are kept above, unused) ----------

## Trees switch from the full model to the stand-in one by one, not a 16 m square at a time (Medium and up). Both
## tiers of a square are drawn across a band of distance, and in it each tree shows in exactly one of them: its own
## switch distance is tier_a plus up to TIER_BAND metres, picked by the tree's own numbers (the same in both tiers).
## A tree that is not shown has all its corners pulled into one point (nothing to fill). The camera's place comes in
## cam_at (not the built-in one: in the shadow pass that is the light). INSTANCE_CUSTOM.a = 2 marks a tree in tiers.
const TIER_BAND := 8.0
const TIER_GLSL := """
uniform vec3 cam_at;
uniform float tier_a = 100000.0;
float tier_far(vec3 origin, vec4 cu) {
	float d = distance(origin.xz, cam_at.xz);
	float h = fract(cu.r * 7.31 + cu.g * 3.7 + cu.b * 1.9);
	return step(tier_a + h * 8.0, d);
}
// 2026-12-23: what is kept of a pixel near the camera. Before, everything within a few metres thinned out
// (whole crowns and rocks became a mesh pattern). Now only a small round window opens on the wolf: what stands
// between the camera and the wolf, within the window, goes; the rest stays whole. na..nb = right at the lens.
uniform vec3 hero_at;
float see_keep(vec3 vpos, mat4 view, mat4 proj, float na, float nb) {
	if (proj[2][3] == 0.0) {
		return 1.0;   // the sun's shadow pass: no holes in shadows
	}
	float keep = smoothstep(na, nb, -vpos.z);
	vec3 hv = (view * vec4(hero_at, 1.0)).xyz;
	if (hv.z < -0.5 && -vpos.z < -hv.z - 0.7) {
		float r = length(vpos.xy / -vpos.z - hv.xy / -hv.z);
		keep = min(keep, smoothstep(0.13, 0.3, r));
	}
	return keep;
}
"""

## Leaves, grass, flowers (replaces LEAF_SHADER): the season ramp and the sway as before, plus gusts that cross the
## land, a crown that is darker underneath and low inside, light coming through the leaves from behind
## (BACKLIGHT), a soft rim, and (Medium and up) a mottle so a crown is not one flat colour.
const LEAF2_SHADER := """
shader_type spatial;
render_mode CULL, world_vertex_coords;
uniform vec3 tint : source_color;
uniform float sway = 0.03;
uniform float base = 0.8;
uniform float shade = 1.0;
uniform float crown = 1.0;
uniform float detail = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
RAMP
TIER
varying vec3 leaf_c;
varying vec3 wp;
void vertex() {
	bool inst = INSTANCE_CUSTOM.a > 0.5;
	float foot = inst ? INSTANCE_CUSTOM.r : MODEL_MATRIX[3].y;
	float up = VERTEX.y - foot;
	float h = clamp(up - base, 0.0, 14.0);
	float gust = 0.55 + 0.9 * (0.5 + 0.5 * sin(dot(VERTEX.xz, vec2(0.061, 0.043)) - TIME * 0.75));
	float ph = TIME * 1.3 + VERTEX.x * 0.35 + VERTEX.z * 0.27;
	VERTEX += vec3(sin(ph) * sway * h, 0.0, cos(ph * 0.83 + 1.7) * sway * 0.6 * h) * gust;
	vec3 c = inst ? season_leaf(tint, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.b, shade) : tint;
	// A crown: the undersides and the low inside are in its own shade, the top is open to the sky.
	// Ground cover: darker at the root.
	float k_crown = (0.66 + 0.34 * smoothstep(-0.75, 0.55, NORMAL.y)) * (0.84 + 0.16 * clamp(h * 0.25, 0.0, 1.0));
	float k_cover = 0.74 + 0.26 * clamp(up * 3.0, 0.0, 1.0);
	leaf_c = c * mix(k_cover, k_crown, crown);
	wp = VERTEX;
	if (INSTANCE_CUSTOM.a > 1.5 && tier_far(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM) > 0.5) {
		VERTEX = MODEL_MATRIX[3].xyz;
	}
}
void fragment() {
	// Next to the camera a plant thins out (screen-door), so it never hides the wolf.
	// float near = smoothstep(NEAR_A, NEAR_B, -VERTEX.z);   // (until 2026-12-23: everything near thinned out)
	float near = see_keep(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, NEAR_A, NEAR_B);
	if (near < 1.0) {
		vec2 px = floor(FRAGCOORD.xy);
		float d = fract(dot(px, vec2(0.7548777, 0.5698403)));
		if (d > near) {
			discard;
		}
	}
	vec3 c = leaf_c * COLOR.rgb;
	if (detail > 0.5) {
		c *= 0.82 + 0.36 * texture(noise_tex, wp.xz * 0.83 + wp.y * 0.47).r;
	}
	ALBEDO = c;
	BACKLIGHT = c * 0.5;
	ROUGHNESS = 0.88;
	SPECULAR = 0.12;
	RIM = 0.14;
	RIM_TINT = 0.65;
}
"""

## A far tree (replaces FAR_SHADER): the same stand-in shape, now shaded like a crown (darker underneath, lit
## from behind) and switched tree by tree with the full model (TIER_GLSL).
const FAR2_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 tint : source_color;
uniform vec3 wood : source_color;
uniform vec3 snow : source_color = vec3(0.87, 0.9, 0.93);
uniform float shade = 1.0;
RAMP
TIER
varying vec3 col;
varying float leafy;
void vertex() {
	vec3 c = season_leaf(tint, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.b, shade) * UV.y;
	// Snow lies on what faces the sky; the underside of a snowy crown is the tree's own dark, not a white slab.
	float sky = smoothstep(-0.2, 0.45, NORMAL.y);
	c = mix(mix(c * 0.8, snow, sky), c, UV.x);
	c *= 0.68 + 0.32 * smoothstep(-0.75, 0.55, NORMAL.y);
	col = mix(c, wood, UV2.x) * COLOR.rgb;
	leafy = (1.0 - UV2.x) * UV.x;
	if (INSTANCE_CUSTOM.a > 1.5 && tier_far(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM) < 0.5) {
		VERTEX = vec3(0.0);
	}
}
void fragment() {
	ALBEDO = col;
	BACKLIGHT = col * 0.45 * leafy;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
}
"""

## Trunks, rocks, logs, stumps and the props (replaces a plain one-colour material). In world space, so a rock
## turned or scaled keeps the same grain:
## - grain read on three sides and mixed by where the face points (triplanar), bark streaked along the trunk;
## - small bumps in the light (the normal is nudged by a bump picture; no tangents needed);
## - darker where it meets the ground; moss on the tops of stone and old wood in the warm lands; snow on whatever
##   faces the sky where it is cold (the season picture is read once per corner);
## - a soft rim against the light. detail = 0 (Low): no picture is read at all.
## kind: 0 stone, 1 wood, 2 snow, 3 anything else.
const SURF_SHADER := """
shader_type spatial;
render_mode cull_back, world_vertex_coords;
uniform vec3 tint : source_color;
uniform float kind = 0.0;
uniform float moss = 0.0;
uniform float detail = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D season_tex : filter_linear, repeat_disable;
uniform float season = 0.0;
uniform vec2 land_m = vec2(1000.0, 1000.0);
uniform float season_half = 0.0;
uniform vec3 snow_c : source_color = vec3(0.86, 0.9, 0.95);
uniform vec3 moss_c : source_color = vec3(0.27, 0.36, 0.13);
TIER
varying vec3 wp;
varying vec3 wn;
varying float cold;
varying float lift;
void vertex() {
	float foot = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.r : MODEL_MATRIX[3].y;
	lift = VERTEX.y - foot;
	wp = VERTEX;
	wn = NORMAL;
	cold = season > 0.5 ? textureLod(season_tex, (VERTEX.xz + season_half) / land_m, 0.0).r : 0.0;
	if (INSTANCE_CUSTOM.a > 1.5 && tier_far(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM) > 0.5) {
		VERTEX = MODEL_MATRIX[3].xyz;
	}
}
void fragment() {
	// float near = smoothstep(2.0, 5.5, -VERTEX.z);   // (until 2026-12-23)
	float near = see_keep(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, 0.5, 1.5);
	if (near < 1.0) {
		vec2 px = floor(FRAGCOORD.xy);
		float dd = fract(dot(px, vec2(0.7548777, 0.5698403)));
		if (dd > near) {
			discard;
		}
	}
	vec3 n = normalize(wn);
	vec3 col = tint * COLOR.rgb;
	float g = 0.5;
	float bark = step(0.5, kind) * step(kind, 1.5);
	if (detail > 0.5) {
		vec3 w = n * n;
		vec2 sc = mix(vec2(0.55, 0.55), vec2(2.3, 0.3), bark);
		g = texture(noise_tex, wp.zy * sc).r * w.x + texture(noise_tex, wp.xz * 0.55).r * w.y + texture(noise_tex, wp.xy * sc).r * w.z;
		vec2 uv = w.y > 0.5 ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
		float fine = texture(noise_tex, uv * mix(vec2(3.1, 3.1), vec2(7.0, 0.9), bark) + 0.31).r;
		col *= 0.74 + 0.34 * g + 0.3 * (fine - 0.5);
		vec3 d = texture(nrm_tex, uv * mix(vec2(1.3, 1.3), vec2(4.0, 0.6), bark)).rgb * 2.0 - 1.0;
		vec3 bump = w.y > 0.5 ? vec3(d.x, 0.0, d.y) : (w.x > w.z ? vec3(0.0, d.y, d.x) : vec3(d.x, d.y, 0.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump * 0.4), 0.0)).xyz);
	}
	col *= mix(0.7, 1.0, smoothstep(0.0, 0.55, lift));
	float ms = smoothstep(0.5, 0.85, n.y * 0.7 + g * 0.6) * (1.0 - smoothstep(0.1, 0.4, cold)) * moss * (0.4 + 0.6 * detail);
	col = mix(col, moss_c * (0.75 + 0.5 * g), ms * 0.75);
	float sn = smoothstep(0.35, 0.7, n.y + (g - 0.5) * 0.5) * smoothstep(0.3, 0.62, cold + (g - 0.5) * 0.2);
	sn *= 1.0 - step(1.5, kind) * step(kind, 2.5);
	col = mix(col, snow_c, sn * 0.9);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.8, 0.98, g), 0.6, max(sn, step(1.5, kind) * step(kind, 2.5)) * 0.7);
	SPECULAR = 0.2;
	RIM = 0.2;
	RIM_TINT = 0.35;
}
"""

## Model material name -> colour (the pack's own colours are dull). Names not here keep their colour.
const PALETTE := {
	"Green": "5a9a3a", "DarkGreen": "3d7a38", "Wood": "6e4b3a", "LightWood": "a57c5c", "Rock": "8b8f96",
	"Snow": "dfe6ee", "Yellow": "d2bd55", "Pink": "e274a6", "Cyan": "5fb6e8", "Orange": "d07a2c",
	"White": "dcdfd8", "Black": "3b3b3b", "Berry": "c22a3a", "Mushroom_Top": "b5523c", "Mushroom_Bottom": "d9cdbb",
}
## These materials are leaves (they sway and are lit softly).
const LEAFY := ["Green", "DarkGreen", "Yellow", "Pink", "Cyan", "Orange", "Berry"]
## Per-model leaf colour (else the PALETTE one): pines darker, willows olive, reeds straw.
const MODEL_GREEN := {"PineTree": "39713a", "Willow": "6f9a45", "Grass": "6aa340", "Plant": "4f8f3c", "Bush": "4c8a36", "Lilypad": "4a9a4a"}

## Ground colours and sky per map type.
const LOOKS := {
	"hills": {"grass_a": "467a33", "grass_b": "689241", "forest": "3f5a2c", "dirt": "8a6a44", "shore": "a89a72", "rock_a": "7f8288", "rock_b": "9a958a"},
	"valleys": {"grass_a": "437a36", "grass_b": "639445", "forest": "38562c", "dirt": "86643e", "shore": "a39468", "rock_a": "7b7f84", "rock_b": "938c80"},
	"highlands": {"grass_a": "7c9a52", "grass_b": "a3ad68", "forest": "4c5f38", "dirt": "8f7a5a", "shore": "a8a088", "rock_a": "858991", "rock_b": "a7a39b"},
	"marsh": {"grass_a": "5c7c3a", "grass_b": "7d8e46", "forest": "3a4a2a", "dirt": "5e4a32", "shore": "5a4c36", "rock_a": "6f7168", "rock_b": "86806e"},
	"badlands": {"grass_a": "a8964e", "grass_b": "c2a85c", "forest": "7a6a3c", "dirt": "9a6a40", "shore": "b89a68", "rock_a": "9a5f44", "rock_b": "b8805a"},
	"tundra": {"grass_a": "c3d0dd", "grass_b": "dde6ee", "forest": "a9b9c8", "dirt": "9fa9b4", "shore": "a9cfe6", "rock_a": "70757e", "rock_b": "8d9199", "ice": true},
	"ice": {"grass_a": "bfcddb", "grass_b": "d9e3ec", "forest": "a6b6c6", "dirt": "9ca6b2", "shore": "9cc8e4", "rock_a": "6c727c", "rock_b": "888d96", "ice": true},
}
## Trees per map type: [model, weight, height m]. "water" = the kind that stands at the water's edge.
const BIOMES := {
	"hills": {"trees": [["PineTree_1", 3, 8.5], ["PineTree_2", 3, 9.5], ["PineTree_3", 3, 9.0], ["PineTree_4", 2, 10.0], ["PineTree_5", 2, 8.0],
		["CommonTree_1", 3, 6.5], ["CommonTree_2", 3, 7.0], ["CommonTree_3", 2, 7.5], ["BirchTree_1", 2, 7.5], ["BirchTree_2", 2, 8.0]], "water": ["Willow_1", "Willow_2"]},
	"valleys": {"trees": [["CommonTree_1", 4, 6.5], ["CommonTree_2", 4, 7.0], ["CommonTree_3", 3, 7.5], ["BirchTree_1", 3, 7.5], ["BirchTree_2", 3, 8.0],
		["BirchTree_3", 3, 8.0], ["PineTree_2", 2, 9.5], ["PineTree_5", 2, 8.0], ["CommonTree_Autumn_1", 1, 6.5]], "water": ["Willow_1", "Willow_2"]},
	"highlands": {"trees": [["PineTree_1", 3, 8.0], ["PineTree_4", 4, 10.0], ["PineTree_5", 3, 7.5], ["PineTree_3", 2, 8.5], ["BirchTree_Dead_1", 1, 5.0], ["CommonTree_Dead_2", 1, 6.0]], "water": []},
	"marsh": {"trees": [["Willow_1", 4, 6.0], ["Willow_2", 4, 6.8], ["CommonTree_Dead_1", 2, 5.5], ["CommonTree_Dead_2", 2, 6.0], ["BirchTree_Dead_1", 2, 5.0],
		["CommonTree_2", 2, 6.5], ["BirchTree_3", 1, 7.0]], "water": ["Willow_1", "Willow_2"]},
	"badlands": {"trees": [["CommonTree_Dead_1", 4, 5.5], ["CommonTree_Dead_2", 4, 6.0], ["BirchTree_Dead_1", 2, 5.0], ["PineTree_5", 1, 7.0]], "water": []},
	"tundra": {"trees": [["PineTree_Snow_1", 4, 8.5], ["PineTree_Snow_2", 4, 9.5], ["PineTree_Snow_3", 3, 9.0], ["BirchTree_Snow_1", 2, 7.5],
		["CommonTree_Snow_1", 1, 6.5], ["CommonTree_Dead_Snow_1", 1, 5.5]], "water": []},
	"ice": {"trees": [["PineTree_Snow_1", 2, 8.0], ["PineTree_Snow_3", 2, 8.5], ["CommonTree_Dead_Snow_1", 2, 5.5]], "water": []},
}
## Wolf coats [fur, light fur]: 0 the hero, then the pack in turn; rivals and the boss have their own.
const COATS := [["80837b", "c2c4ba"], ["4a4c52", "7d8086"], ["cfc8b6", "f1ede2"], ["8a6a4a", "c9b08c"], ["9da3a9", "dde1e4"], ["5f5548", "a3957f"]]
const COAT_RIVAL := ["3a3230", "6a5d56"]
const COAT_BOSS := ["1d1c20", "45434a"]

## Skies (2026-12-13, owner: "haze, mist, fog... make the graphics better"): a mission's "sky" key picks the
## hour. Keys left out keep the map type's daylight. sun = the light's turn in degrees (pitch, yaw),
## fog0 / fog1 = where the haze begins and where it is solid (m), mist = how much mist lies in the low
## ground (0..1), motes = what drifts in the air (wolf_pack_air.gd), dark = a night (pale prints, glowing eyes).
const SKIES := {
	"day": {},
	"dawn": {"top": "5f86bd", "hor": "f6cfae", "fog": "ecd3bf", "sun_c": "ffd2a2", "cloud": "ffe3d2", "cl": 0.5, "energy": 1.0, "amb": 0.55,
		"sun": Vector2(-15, -118), "fog0": 16.0, "fog1": 105.0, "mist": 0.95, "mist_color": "fbe9dc", "motes": ["pollen"]},
	"dusk": {"top": "33447c", "hor": "f2a468", "fog": "d9a682", "sun_c": "ffb070", "cloud": "f4b494", "cl": 0.45, "energy": 1.05, "amb": 0.5,
		"sun": Vector2(-12, 128), "fog0": 24.0, "fog1": 125.0, "mist": 0.4, "mist_color": "f6c9a8", "motes": ["fireflies", "pollen"]},
	"overcast": {"top": "8794a0", "hor": "c6cdd0", "fog": "bfc8ca", "sun_c": "e9eef2", "cloud": "aeb7bd", "cl": 0.9, "energy": 0.6, "amb": 0.85,
		"sun": Vector2(-60, -135), "fog0": 9.0, "fog1": 78.0, "mist": 1.0, "mist_color": "dfe6e8", "motes": ["leaves"]},
	"night": {"top": "060a1a", "hor": "1b2846", "fog": "121b30", "sun_c": "a9bcff", "cloud": "26324e", "cl": 0.4, "energy": 0.5, "amb": 0.55,
		"sun": Vector2(-27, -150), "fog0": 30.0, "mist": 0.6, "mist_color": "5f7096", "motes": ["fireflies"], "dark": true, "stars": 1.0},
}
const Air = preload("res://scripts/games/wolf_pack/wolf_pack_air.gd")
const Wild3D = preload("res://scripts/games/wolf_pack/wolf_pack_wild3d.gd")
const Meet3D = preload("res://scripts/games/wolf_pack/wolf_pack_meet3d.gd")
const Ravens = preload("res://scripts/games/wolf_pack/wolf_pack_ravens.gd")
const Warm = preload("res://scripts/games/wolf_pack/warm_start.gd")

var game                       # wolf_pack_game.gd (for the map and settings)
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var land: Node3D
var _scenes := {}
var _norm := {}                # model name -> scale that makes it 1 m long (animals) / tall (scenery)
var _mats := {}                # material key -> Material
var _noise_tex: ImageTexture
var _nrm_tex: ImageTexture
var _bump: FastNoiseLite
var _wl := PackedFloat32Array()   # (not filled since 2026-12-16: water levels are kept per corner in _wlc)
var _wnx := 0
var _wny := 0
var wolves: Array = []         # Node3D per pack wolf, then the hero, then rivals
var beasts := {}               # herd id -> Node3D
var foxes: Array = []          # {p, v, home, t, flee, n: Node3D}: scenery only, the engine does not know them
var cam_yaw := 0.0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var _warm := false              # badlands: every plant and rock is tinted dry and warm
var draws_mud := true          # the game skips its flat mud drawing when the world lays mud on the ground
var air: Node3D                # wolf_pack_air.gd: mist, motes, the scent plume, paw prints
var look := {}                 # this mission's sky (see SKIES)
var wild3d: Node3D             # wolf_pack_wild3d.gd: people's places, people, bears, scenery wildlife, weather
var ravens = null              # wolf_pack_ravens.gd: flocks over carcasses (2026-12-17)
var meet3d: Node3D             # wolf_pack_meet3d.gd: the encounters' scenes, den hollows (2026-12-16)
var sky_v := {}                # the sky values last set by the clock (the weather darkens them)
var _sat := 1.16               # colour strength now (SAT_BASE; 1.05 before the look pass) (Sense drains it: the nose takes over from the eyes)

func setup(g) -> void:
	game = g
	_bump = FastNoiseLite.new()
	_bump.seed = 77
	_bump.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bump.frequency = 0.16
	_bump.fractal_octaves = 2
	_patch = FastNoiseLite.new()
	_patch.seed = 4242
	_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patch.frequency = 0.011
	_patch.fractal_octaves = 2
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	nz.fractal_octaves = 4
	var img := nz.get_seamless_image(256, 256)
	img.generate_mipmaps()
	_noise_tex = ImageTexture.create_from_image(img)
	var nimg := nz.get_seamless_image(128, 128)
	nimg.bump_map_to_normal_map(6.0)
	nimg.generate_mipmaps()
	_nrm_tex = ImageTexture.create_from_image(nimg)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	Warm.code(sh, SKY_SHADER)
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("cloud_tex", _noise_tex)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	# env.tonemap_mode = Environment.TONE_MAPPER_FILMIC   # (before 2026-12-22)
	# Look pass 2026-12-22: AgX keeps the colour in bright things (snow in the sun, the sky by the sun went flat
	# white under Filmic) and rolls highlights off softly; it is a little flat on its own, so the grade adds
	# contrast and colour back. Godot before 4.4 has no AgX: ACES there.
	env.tonemap_mode = TONE_AGX if Engine.get_version_info().hex >= 0x040400 else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.35
	env.fog_sun_scatter = 0.22          # the haze glows toward the sun (all tiers: a few sums per pixel)
	env.adjustment_enabled = true
	# env.adjustment_contrast = 1.08
	# env.adjustment_saturation = 1.05
	env.adjustment_contrast = GRADE_CONTRAST
	env.adjustment_saturation = SAT_BASE
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_fade_start = 0.82
	sun.shadow_opacity = 0.84           # a shadow is never pitch black: the sky fills it a little (all tiers, free)
	sun.rotation_degrees = Vector3(-46, -135, 0)   # from the top-left, like the 2D look
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 420.0
	add_child(cam)
	cam.current = true
	# A weak graphics chip (2026-12-22, see auto_gfx): no MSAA at any quality (the game keeps whatever the view has when
	# it first applies the Display settings, which is after this), the cheap FXAA smoothing instead.
	if is_inside_tree():
		_aa_was = [get_viewport().msaa_3d, get_viewport().screen_space_aa]
	if weak_gpu() and is_inside_tree():
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	set_gfx(int(g.gfx_q) if "gfx_q" in g else 1, int(g.view_d) if "view_d" in g else 1)
	air = Air.new()
	add_child(air)
	air.setup(self)
	wild3d = Wild3D.new()
	add_child(wild3d)
	wild3d.setup(self)
	meet3d = Meet3D.new()
	add_child(meet3d)
	meet3d.setup(self)

## Applies the Display settings (picked in ⚙ Options). The plants near the wolf are built again when they change.
func set_gfx(q: int, vd: int) -> void:
	q = clampi(q, 0, QUALITY.size() - 1)
	vd = clampi(vd, 0, VIEW_DIST.size() - 1)
	var changed: bool = q != gfx_q or vd != view_d
	gfx_q = q
	view_d = vd
	var qq: Array = QUALITY[q]
	var vv: Array = VIEW_DIST[vd]
	vis_far = float(vv[1])
	vis_near = float(qq[1])
	cover_k = float(qq[2])
	_cam_far = float(vv[2])
	# cam.far = _cam_far * _alt_k   # (2026-12-22: _fog -> _haze_far sets it)
	var tn: float = float(qq[5]) if qq.size() > 5 else 42.0
	changed = changed or tn != tree_near or (int(qq[3]) > 0) != _shadows
	tree_near = tn
	_shadows = int(qq[3]) > 0
	sun.shadow_enabled = _shadows
	# sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(qq[3]) > 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# sun.directional_shadow_max_distance = 90.0 if int(qq[3]) > 1 else 60.0
	# 2026-12-22: Medium = one sheet over the near 45 m (was two to 60 m: every caster drawn twice); High as before.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(qq[3]) > 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0 if int(qq[3]) > 1 else 45.0
	_look_tier(q)
	if is_inside_tree():
		# get_viewport().scaling_3d_scale = float(qq[4])
		# On a weak chip Low draws the 3D picture smaller still (0.6 of the window) and smooths it with FXAA.
		var weak: bool = weak_gpu()
		# get_viewport().scaling_3d_scale = float(qq[4]) * (WEAK_SCALE / 0.75 if (weak and q == 0) else 1.0)
		# 2026-12-22 (look pass): on a weak chip Medium draws the 3D picture at WEAK_SCALE_MED of the window (FXAA
		# smooths it): that chip's frame is all pixel work, and Medium was three times Low's frame time.
		get_viewport().scaling_3d_scale = float(qq[4]) * (WEAK_SCALE / 0.75 if (weak and q == 0) else (WEAK_SCALE_MED if (weak and q == 1) else 1.0))
		# get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (weak or q == 0) else Viewport.SCREEN_SPACE_AA_DISABLED
		# FXAA stands in for MSAA on a weak chip at Medium and High. On Low it is off there: measured on the UHD 600
		# it cost about 4 ms of a 56 ms frame, and the small 3D picture is smoothed by being stretched anyway.
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (weak and q > 0) else Viewport.SCREEN_SPACE_AA_DISABLED
	if changed and is_instance_valid(land) and game.engine.terrain != null:
		_restream()
	_fog()

## A weak graphics chip: the integrated Intel ones ("UHD Graphics 600", "HD Graphics 520"; not Arc, not Iris Xe) and the
## software renderers. The owner's PC is one (UHD 600): two other 3D games there went 190 -> 50 ms a frame with a
## smaller 3D picture and FXAA instead of MSAA.
const WEAK_SCALE := 0.6
const WEAK_SCALE_MED := 0.8
const TONE_AGX := 4                 # Environment.TONE_MAPPER_AGX (Godot 4.4+)
const GRADE_CONTRAST := 1.1
const SAT_BASE := 1.16              # colour strength with nothing draining it (Sense drains it)
var detail_on := true               # Medium and up: the surface shaders read their detail textures
var _ultra := false
var _surf_mats: Array = []          # every shader material with a "detail" switch and the season's values

## The renderer that can do the Ultra tier's effects (the PC build's Forward+; not the phones' mobile renderer, not
## the web build's compatibility one).
static func ultra_ok() -> bool:
	if not RenderingServer.has_method("get_current_rendering_method"):
		return false
	return str(RenderingServer.call("get_current_rendering_method")) == "forward_plus"

## The light and screen effects of a quality tier (look pass 2026-12-22). What each tier gets:
## - every tier: AgX tone curve + grade, haze that glows toward the sun, rim light and leaf back-light in the
##   shaders (a few sums per pixel);
## - Medium and up: the surface shaders' detail (grain, small bumps, moss, bark), haze tinted by the sky behind it;
## - High and up, or Medium on a chip that is not weak: a soft glow round bright things (bloom);
## - Ultra, on the PC renderer only: bounced light (SDFGI), contact shade (SSAO), fog with depth, softer and
##   blended shadow sheets, a little far blur.
func _look_tier(q: int) -> void:
	var weak: bool = weak_gpu()
	detail_on = q > 0
	for m in _surf_mats:
		(m as ShaderMaterial).set_shader_parameter("detail", 1.0 if detail_on else 0.0)
	env.fog_aerial_perspective = 0.3 if q > 0 else 0.0
	var glow: bool = q >= 2 or (q == 1 and not weak)
	env.glow_enabled = glow
	if glow:
		env.glow_intensity = 0.55
		env.glow_strength = 0.9
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.05
		env.glow_hdr_scale = 1.6
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		for gi in 7:
			env.set_glow_level(gi, 0.7 if gi == 2 else (1.0 if gi == 4 else 0.0))
	_ultra = q >= 3 and ultra_ok()
	sun.directional_shadow_blend_splits = _ultra
	sun.light_angular_distance = 0.5 if _ultra else 0.0      # Ultra: shadows soften with distance from what throws them
	sun.shadow_blur = 1.4 if q >= 2 else 1.0
	# Bounced light. SDFGI, not VoxelGI: VoxelGI is baked for one fixed box, and this land is built as the wolf
	# walks (and is 2.5 km across); SDFGI follows the camera with nothing to bake.
	env.sdfgi_enabled = _ultra
	if _ultra:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.4
		env.sdfgi_use_occlusion = true
		env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
		env.sdfgi_energy = 0.6   # (1.0 washed the pines pale: the sky light is already in the ambient)
		env.sdfgi_read_sky_light = true
	env.ssao_enabled = _ultra
	if _ultra:
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.6
		env.ssao_power = 1.5
		env.ssao_light_affect = 0.15
	env.volumetric_fog_enabled = _ultra
	if _ultra:
		env.volumetric_fog_density = 0.004   # (0.012 greyed everything past 20 m)
		env.volumetric_fog_length = 96.0
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_gi_inject = 0.3
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_ambient_inject = 0.1
	_dof(q)

static func weak_gpu() -> bool:
	var n: String = RenderingServer.get_video_adapter_name().to_lower()
	if n.contains("llvmpipe") or n.contains("swiftshader") or n.contains("basic render"):
		return true
	if not n.contains("intel"):
		return false
	if n.contains("arc") or n.contains("iris"):
		return false
	return n.contains("hd graphics") or n.contains("uhd")

## The Display settings that suit this machine, for a first run (the game applies them when its settings file has
## no "gfx" yet): {quality: index into QUALITY, view: index into VIEW_DIST, scale: the 3D picture's share of the
## window, fxaa, weak}. A weak chip gets Low + Near; everything else the old defaults (Medium, Medium).
static func auto_gfx() -> Dictionary:
	if weak_gpu():
		return {"quality": 0, "view": 0, "scale": WEAK_SCALE, "fxaa": false, "weak": true}
	return {"quality": 1, "view": 1, "scale": 1.0, "fxaa": false, "weak": false}

## Haze: the sky's own begin / end, pushed out with the view distance and with height (the mountain's view).
func _fog() -> void:
	if sky_v.is_empty():
		return
	var fk: float = vis_far / VIS_FAR
	# High up the haze opens to (nearly) the far clip, so from the summit the whole land lies below, blue with distance.
	var a: float = high()
	fog_b = lerpf(float(sky_v.fog0) * fk, 140.0, a)
	# fog_e = lerpf(float(sky_v.fog1) * fk, cam.far * 0.97 if cam else float(sky_v.fog1) * fk, a)
	fog_e = lerpf(float(sky_v.fog1) * fk, _cam_far * _alt_k * 0.97, a)   # 2026-12-22: from the full view, cam.far now follows the haze
	env.fog_depth_begin = fog_b
	env.fog_depth_end = fog_e
	_haze_far()

## Nothing is drawn past where the haze is solid (2026-12-22): by day on the ground that is ~140 m, and the camera
## used to draw 450 m (most of the far ground squares in view were pure haze). The weather pulls the haze in after
## _fog (wolf_pack_wild3d.gd), so this is also called every frame, after it; high on the mountain the haze opens
## and the view grows with it as before.
func _haze_far() -> void:
	if cam == null:
		return
	var want: float = clampf(env.fog_depth_end * 1.06 + 10.0, 60.0, _cam_far * _alt_k)
	if absf(want - cam.far) > 1.0:
		cam.far = want

## 0 down in the land .. 1 at the summit: how far the high clear air has opened (the weather uses it too).
func high() -> float:
	return (_alt_k - 1.0) / (ALT_FAR - 1.0)

## High up (the Snowpeaks' great mountain, 2026-12-16) the air is clear: the haze moves out and the camera sees
## further, up to ALT_FAR (6x) at the top, the haze out to the far clip. Eased, so the view opens as the wolf climbs.
func _altitude(delta: float) -> void:
	var h: float = ground_y(game.engine.hero.p)
	var want: float = lerpf(1.0, ALT_FAR, smoothstep(40.0, 115.0, h))
	if absf(want - _alt_k) < 0.005:
		return
	_alt_k = move_toward(_alt_k, want, delta * 2.5)
	# cam.far = _cam_far * _alt_k
	_fog()   # (sets the camera's far end from the haze: _haze_far)

# ---------- building a map ----------

func _type() -> String:
	var ty := str(game.engine.mapd.get("type", "hills"))
	return ty if LOOKS.has(ty) else "hills"

## Building without a standstill (2026-12-31): while the loading card is up (`sliced`) every builder gives a frame back
## when it has had SLICE_US; otherwise (tests, tools, settings changed in play) breath() returns at once and everything
## is built in one go, as it always was.
const SLICE_US := 12000
var sliced := false
var _slice_t := 0
var built := 0                      # breaths taken, for the card's bar
var lt = null                       # the land the ground functions read: the one shown, or the one being made ahead
var pre = null                      # wolf_pack_prep.gd: shapes made ahead (null = work them out here)
static var kept := {}               # {t, coarse, rim, season, info, coast, map}: the shapes of the last land, for the next start of this session
signal left                         # never sent: what waits for it is over
func breath() -> void:
	built += 1
	if not sliced or Time.get_ticks_usec() - _slice_t < SLICE_US:
		return
	await get_tree().process_frame
	if not is_inside_tree():
		await left                  # the player left the game: nobody needs the rest
	_slice_t = Time.get_ticks_usec()

## The ground functions below read this land from now on.
func land_is(t) -> void:
	lt = t
	_wnx = int(ceil(t.world.x / STEP)) + 1
	_wny = int(ceil(t.world.y / STEP)) + 1

## The numbers the shapes depend on besides the scripts (none of them is a setting today).
func land_key() -> int:
	return hash([STEP, TCHUNK, COARSE, HS, S])

func squares() -> Vector2i:
	return Vector2i(ceili(float(_wnx - 1) / TCHUNK), ceili(float(_wny - 1) / TCHUNK))

## The shapes of one square, ground and water, as arrays for a mesh ([] = none). `store`: the caller's own water levels.
func square_arrays(c: Vector2i, full: bool, store: Dictionary) -> Array:
	var x0 := c.x * TCHUNK
	var y0 := c.y * TCHUNK
	var x1 := mini(x0 + TCHUNK, _wnx - 1)
	var y1 := mini(y0 + TCHUNK, _wny - 1)
	return [_chunk_arrays(x0, y0, x1, y1, 1 if full else COARSE, SKIRT if full else 0.0), _water_arrays(x0, y0, x1, y1, 1 if full else COARSE, store)]

static func _mesh_of(arr: Array) -> ArrayMesh:
	if arr.is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## The squares _stream builds in full round a spot.
func fine_round(at: Vector2) -> Array:
	var out: Array = []
	var hm: Vector2 = at * S
	var chunk_m: float = TCHUNK * STEP * S
	var rf: float = clampf(vis_far * 0.8, 60.0, 150.0)
	for cy in range(maxi(floori((hm.y - rf) / chunk_m), 0), floori((hm.y + rf) / chunk_m) + 1):
		for cx in range(maxi(floori((hm.x - rf) / chunk_m), 0), floori((hm.x + rf) / chunk_m) + 1):
			if cx * TCHUNK >= _wnx - 1 or cy * TCHUNK >= _wny - 1:
				continue
			var r := Rect2(Vector2(cx, cy) * chunk_m, Vector2(chunk_m, chunk_m))
			if hm.distance_to(hm.clamp(r.position, r.end)) <= rf:
				out.append(Vector2i(cx, cy))
	return out

func rebuild() -> void:
	_slice_t = Time.get_ticks_usec()
	built = 0
	if is_instance_valid(land):
		land.queue_free()
	for w in wolves:
		w.queue_free()
	wolves.clear()
	for b in beasts.values():
		b.queue_free()
	beasts.clear()
	for f in foxes:
		if f.n != null:
			f.n.queue_free()
	foxes.clear()
	for n in _fox_pool:
		n.queue_free()
	_fox_pool.clear()
	land = Node3D.new()
	add_child(land)
	var t = game.engine.terrain
	_clock_vals = {}
	_clock_was = -1.0
	land_is(t)
	if pre != null and pre.t != t:
		pre = null
	_mood(t.snowy, sky_id())
	await breath()
	await _build_ground(t)
	await _build_rim(t)
	_build_water(t)
	_build_sea(t)
	_build_horizon(t)
	_build_mud()
	await breath()
	await _build_places(t)
	await _build_poi(t)
	_build_scenery(t)
	await breath()
	await _build_extras(t)
	_streamed_at = game.engine.hero.p
	await _stream(true)
	await wild3d.rebuild(t)
	meet3d.rebuild(t)
	ravens = Ravens.new()
	ravens.setup(self)
	await breath()
	await _spawn_foxes(t)
	air.rebuild(look)
	await breath()
	if sliced:
		# The animals' models, one at a time: the first frame of play would read them all at once.
		for m in ["Wolf", "Deer", "Stag", "Bull", "Horse", "Cow"]:
			_scene(m)
			await breath()
	pre = null
	var h: Dictionary = game.engine.hero
	cam_yaw = atan2(h.face.x, h.face.y)
	snap()

## Which sky this mission is played under: its own "sky", else night for night maps and raids, else day.
func sky_id() -> String:
	var e = game.engine
	var id := str(e.mission.get("sky", e.mapd.get("sky", "")))
	if not SKIES.has(id):
		id = "night" if (bool(e.mapd.get("night", false)) or e.mission.has("waves")) else "day"
	return id

func is_dark() -> bool:
	return bool(look.get("dark", false))

## Sets this hour's look (and returns its numbers; apply = false only works them out, for set_clock).
func _mood(snowy: bool, sky: String, apply: bool = true) -> Dictionary:
	var top := Color("3f7fc8")
	var hor := Color("cfe2ee")
	var fog := Color("c3d6e2")
	var sun_c := Color("fff1dc")
	var cloud := Color("ffffff")
	var energy := 1.1
	var amb := 0.6
	var cl := 0.4
	var mist := 0.22
	var motes: Array = ["pollen"]
	var ty := _type()
	if snowy:
		top = Color("6f8db0"); hor = Color("d6e0ea"); fog = Color("cbd7e4"); cl = 0.62; energy = 0.9; amb = 0.42
		mist = 0.3
		motes = []
	match ty:
		"marsh":
			top = Color("6f8f9c"); hor = Color("cdd6cf"); fog = Color("b9c6bd"); cl = 0.6; energy = 1.05
			mist = 0.8
		"badlands":
			top = Color("4a86c4"); hor = Color("ecd9b8"); fog = Color("e2cfae"); sun_c = Color("ffe6c0"); cl = 0.3
			mist = 0.0
		"valleys":
			motes = ["pollen", "leaves"]
			mist = 0.3
	var sk: Dictionary = SKIES[sky]
	look = {"id": sky, "dark": bool(sk.get("dark", false)), "mist_color": fog.lerp(Color.WHITE, 0.55)}
	if sk.has("top"):
		top = Color(str(sk.top)); hor = Color(str(sk.hor)); fog = Color(str(sk.fog)); sun_c = Color(str(sk.sun_c)); cloud = Color(str(sk.cloud))
		energy = float(sk.energy); amb = float(sk.amb); cl = float(sk.cl)
		look.mist_color = Color(str(sk.mist_color))
		if snowy and not look.dark:
			# Snow under a coloured sky: keep the cold in it.
			fog = fog.lerp(Color("cbd7e4"), 0.45)
			energy *= 0.9
	if sk.has("mist"):
		mist = maxf(float(sk.mist), mist) if ty == "marsh" else float(sk.mist)
		if ty == "badlands":
			mist *= 0.35
	if sk.has("motes"):
		motes = (sk.motes as Array).duplicate()
		if ty == "badlands":
			motes = ["embers"]
		if snowy:
			motes.erase("pollen")
			motes.erase("leaves")
			motes.erase("fireflies")
	if str(game.engine.weather) == "blizzard":
		mist = 1.0
	look.mist = mist
	look.motes = motes
	var v := {"top": top, "hor": hor, "fog": fog, "sun_c": sun_c, "cloud": cloud, "cl": cl, "energy": energy, "amb": amb,
		"stars": float(sk.get("stars", 0.0)), "moon": 1.0 if look.dark else 0.0,
		# Depth fog: clear near the pack, hazy only where the forest stops being drawn (nearer under a heavy sky).
		"fog0": float(sk.get("fog0", 45.0)), "fog1": float(sk.get("fog1", VIS_FAR + 30.0)),
		"sun": sk.get("sun", Vector2(-46, -135)),   # from the top-left, like the 2D look
		"mist": mist, "mist_color": look.mist_color}
	if apply:
		_apply_sky(v)
	return v

## Sets a sky shader value only when it has really changed (2026-12-22): every change makes the engine work the
## sky's light out again, and the clock and the weather used to set seven of them many times a second, same or not.
var _sky_last := {}
func sky_set(name: String, v) -> void:
	if _sky_last.has(name):
		var o = _sky_last[name]
		if o is Color and v is Color:
			if absf(o.r - v.r) + absf(o.g - v.g) + absf(o.b - v.b) < 0.006:
				return
		elif not (o is Color) and not (v is Color) and absf(float(o) - float(v)) < 0.003:
			return
	_sky_last[name] = v
	sky_mat.set_shader_parameter(name, v)

func _apply_sky(v: Dictionary) -> void:
	sky_v = v
	# sky_mat.set_shader_parameter("top_color", v.top) ... (seven lines, before 2026-12-22): through sky_set now, and
	# where the weather runs (the open world) it owns the cloud, top and horizon values (wolf_pack_wild3d.gd _weather).
	if not (wild3d != null and wild3d.on() and is_instance_valid(wild3d.root)):
		sky_set("top_color", v.top)
		sky_set("horizon_color", v.hor)
		sky_set("cloud_amt", v.cl)
	sky_set("sun_color", v.sun_c)
	sky_set("cloud_color", v.cloud)
	sky_set("stars", v.stars)
	sky_set("moon", v.moon)
	if _water_mat != null:
		var wc: Color = (v.hor as Color).lerp(v.top, 0.35)
		if not wc.is_equal_approx(_water_sky):
			_water_sky = wc
			_water_mat.set_shader_parameter("sky_c", wc)
	env.fog_light_color = v.fog
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = v.fog0
	env.fog_depth_end = v.fog1
	_fog()   # the Display setting's view distance and the height move it out
	env.fog_density = 1.0
	sun.light_color = v.sun_c
	sun.light_energy = v.energy
	var sr: Vector2 = v.sun
	sun.rotation_degrees = Vector3(sr.x, sr.y, 0)
	# env.ambient_light_energy = v.amb
	# 2026-12-22: with the new tone curve the night forest went black at ground level (the wolf could not be
	# seen). Starlight lifts the fill light at night; the day is unchanged.
	env.ambient_light_energy = float(v.amb) * (1.0 + NIGHT_FILL * clampf(float(v.stars), 0.0, 1.0))

const NIGHT_FILL := 1.6

## The open world's day: the sky, light and haze move through dawn, day, dusk and night with the engine's
## clock (0 = sunrise). Each hour's look is the same one a mission's "sky" key picks; here two are mixed.
const CLOCK_KEYS := [[0.0, "dawn"], [0.08, "day"], [0.54, "day"], [0.61, "dusk"], [0.68, "night"], [0.93, "night"], [1.0, "dawn"]]
var _clock_vals := {}
var _clock_was: float = -1.0

func set_clock(c: float) -> void:
	if absf(c - _clock_was) < 0.0004 or sky_mat == null:
		return
	_clock_was = c
	if _clock_vals.is_empty():
		var keep: Dictionary = look
		for id in ["dawn", "day", "dusk", "night"]:
			_clock_vals[id] = _mood(game.engine.terrain.snowy, id, false)
		look = keep
	var k := 0
	while k < CLOCK_KEYS.size() - 2 and c >= float(CLOCK_KEYS[k + 1][0]):
		k += 1
	var a: Dictionary = _clock_vals[CLOCK_KEYS[k][1]]
	var b: Dictionary = _clock_vals[CLOCK_KEYS[k + 1][1]]
	var t: float = clampf((c - float(CLOCK_KEYS[k][0])) / (float(CLOCK_KEYS[k + 1][0]) - float(CLOCK_KEYS[k][0])), 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t)
	var v := {}
	for key in a:
		if a[key] is Color:
			v[key] = (a[key] as Color).lerp(b[key], t)
		elif a[key] is Vector2:
			v[key] = Vector2(lerpf(a[key].x, b[key].x, t), rad_to_deg(lerp_angle(deg_to_rad(a[key].y), deg_to_rad(b[key].y), t)))
		else:
			v[key] = lerpf(float(a[key]), float(b[key]), t)
	_apply_sky(v)
	var near: String = str(CLOCK_KEYS[k][1]) if t < 0.5 else str(CLOCK_KEYS[k + 1][1])
	look.id = near
	look.dark = float(v.moon) > 0.5
	look.mist = v.mist
	look.mist_color = v.mist_color

## Ground height in metres: the map's height plus small bumps (none in water, so beds stay under the sheet).
func ground_y(p: Vector2) -> float:
	var t = lt
	var b := _bump.get_noise_2d(p.x * S, p.y * S) * 0.22
	# return t.height_at(p) * HS + b * (1.0 - clampf(t.water_at(p) * 8.0, 0.0, 1.0))
	# 2026-12-29, the tide: the water as the land was made (a square built at high tide is the one built at low
	# tide), and no bumps on the strip the tide covers and uncovers (they are taller than the tide, 0.18 m: the
	# water's edge would break up into pools).
	var flat: float = clampf(t.water0_at(p) * 8.0, 0.0, 1.0)
	if int(t.shore_rows) > 0 and p.y >= float(t.shore_y0) * t.CELL:
		flat = maxf(flat, smoothstep(-0.075, -0.04, t.coast_soft(p)))
	return t.height_at(p) * HS + b * (1.0 - flat)

func to3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * S, ground_y(p) + up, p.y * S)

func _shader_mat(key: String, code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _mats.has("sh:" + key):
		var sh := Shader.new()
		Warm.code(sh, code)
		_mats["sh:" + key] = sh
	else:
		Warm.need(_mats["sh:" + key])
	m.shader = _mats["sh:" + key]
	Warm.watch(m)
	return m

func _far_code() -> String:
	return FAR2_SHADER.replace("RAMP", RAMP_GLSL).replace("TIER", TIER_GLSL)

func _leaf_code(cover: bool) -> String:
	return LEAF2_SHADER.replace("RAMP", RAMP_GLSL).replace("TIER", TIER_GLSL).replace("CULL", "cull_disabled" if cover else "cull_back").replace("NEAR_A", "0.4" if cover else "0.6").replace("NEAR_B", "1.1" if cover else "1.8")

func _surf_code() -> String:
	return SURF_SHADER.replace("TIER", TIER_GLSL)

# ---------- one of everything, for a first start (2026-12-31) ----------

## warm_start.gd prepares these behind the menu (wolf_pack_game.gd _prep_ahead): the same shaders on the same kinds of
## shape as the world will have, never seen, so PLAY does not wait for the driver. One missing here only means that the
## card stays a few seconds longer. `plain` = the game's list of StandardMaterial3D kinds.
var _ones: Node3D = null
func ones() -> Node3D:
	return _ones

func ones_steps(plain: Array) -> Array:
	_ones = Node3D.new()
	_ones.visible = false
	add_child(_ones)
	var out: Array = [_one_land, _one_wood.bind("surf", false), _one_wood.bind("surf", true), _one_wood.bind("leaf2", false), _one_wood.bind("leaf2", true), _one_wood.bind("leaf2_cover", false), _one_wood.bind("leaf2_cover", true), _one_far, _one_air]
	for name in ["Wolf", "Deer"]:
		out.append(_one_beast.bind(name))
	out.append(_one_plain.bind(plain))
	return out

## A single triangle with the parts `bits` (Mesh.ARRAY_FORMAT_*) says.
func _one_tri(bits: int, packed: bool) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 1)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	if bits & Mesh.ARRAY_FORMAT_COLOR:
		a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	if bits & Mesh.ARRAY_FORMAT_TEX_UV:
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)])
	if bits & Mesh.ARRAY_FORMAT_TEX_UV2:
		a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)])
	if bits & Mesh.ARRAY_FORMAT_INDEX:
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if packed else 0)
	return m

func _one(mesh: Mesh, mat: Material, many: bool = false) -> GeometryInstance3D:
	var n: GeometryInstance3D
	if many:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		n = MultiMeshInstance3D.new()
		n.multimesh = mm
	else:
		n = MeshInstance3D.new()
		n.mesh = mesh
	n.material_override = mat
	_ones.add_child(n)
	return n

func _one_land() -> void:
	_one(_one_tri(Mesh.ARRAY_FORMAT_INDEX, false), _shader_mat("ground", GROUND_SHADER))
	_one(_one_tri(Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV, false), _shader_mat("water", WATER_SHADER))

func _one_wood(key: String, many: bool) -> void:
	var m := _shader_mat(key, _surf_code() if key == "surf" else _leaf_code(key == "leaf2_cover"))
	for packed in [false, true]:
		_one(_one_tri(Mesh.ARRAY_FORMAT_INDEX, packed), m, many)
	if key == "surf":
		_one(_one_tri(Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_TEX_UV, true), m, many)

func _one_far() -> void:
	var tree := _one_tri(Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2, false)
	_one(tree, _shader_mat("far2", _far_code()), true)
	_one(tree, _hull_mat(), true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_one(QuadMesh.new(), _shader_mat("twinkle", TWINKLE_SHADER)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _mats.has("horizon_sh"):
		var sh := Shader.new()
		Warm.code(sh, HORIZON_SHADER)
		_mats["horizon_sh"] = sh
	var m := ShaderMaterial.new()
	m.shader = _mats["horizon_sh"]
	_one(QuadMesh.new(), Warm.watch(m)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The mist, prints and trail of the air (made with the world, drawn by shaders of their own).
func _one_air() -> void:
	if air == null:
		return
	for n in air.find_children("*", "GeometryInstance3D", true, false):
		if n.material_override is ShaderMaterial or (n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null and n.multimesh.mesh.get_surface_count() > 0 and n.multimesh.mesh.surface_get_material(0) is ShaderMaterial):
			_ones.add_child(n.duplicate(0))

func _one_beast(name: String) -> void:
	var b := _beast(name, 1.0)
	var ap = b.get_meta("ap") if b.has_meta("ap") else null
	if ap is AnimationMixer:
		(ap as AnimationMixer).active = false
	b.reparent(_ones, false)

func _one_plain(plain: Array) -> void:
	for q in plain:
		var m := StandardMaterial3D.new()
		for k in q:
			m.set(k, q[k])
		if int(q.get("billboard_mode", 0)) >= 2:
			var cp := CPUParticles3D.new()
			cp.emitting = false
			cp.amount = 1
			cp.mesh = QuadMesh.new()
			cp.material_override = m
			cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ones.add_child(cp)
			continue
		_one(SphereMesh.new(), m)
		if q.size() == 0 or q.has("rim_enabled") or q == {"cull_mode": 2}:      # fur and clothes: a body that bends
			var b := _beast("Fox", 1.0)
			for mi in b.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = m
			var ap = b.get_meta("ap") if b.has_meta("ap") else null
			if ap is AnimationMixer:
				(ap as AnimationMixer).active = false
			b.reparent(_ones, false)

func _ground_material(t) -> ShaderMaterial:
	var m := _shader_mat("ground", GROUND_SHADER)
	var lk: Dictionary = LOOKS[_type()]
	var info := ImageTexture.create_from_image(pre.info_img if pre != null and pre.info_img != null else t.info_image())
	m.set_shader_parameter("info_tex", info)
	m.set_shader_parameter("noise_tex", _noise_tex)
	m.set_shader_parameter("grid", Vector2(t.gw, t.gh))
	m.set_shader_parameter("cell_m", t.CELL * S)
	m.set_shader_parameter("grass_a", Color(str(lk.grass_a)))
	m.set_shader_parameter("grass_b", Color(str(lk.grass_b)))
	m.set_shader_parameter("forest_c", Color(str(lk.forest)))
	m.set_shader_parameter("dirt_c", Color(str(lk.dirt)))
	m.set_shader_parameter("shore_c", Color(str(lk.shore)))
	m.set_shader_parameter("rock_a", Color(str(lk.rock_a)))
	m.set_shader_parameter("rock_b", Color(str(lk.rock_b)))
	m.set_shader_parameter("shore_rough", 0.12 if lk.has("ice") else 0.85)
	_build_season(t)
	m.set_shader_parameter("season", 1.0 if _season else 0.0)
	# The picture's corners are SEASON_STEP cells apart: (wp / land_m) lands on the texel centres.
	m.set_shader_parameter("land_m", Vector2(_sea_w, _sea_h) * _sea_px * S if _season else (t.world as Vector2) * S)
	m.set_shader_parameter("season_half", _sea_px * S * 0.5 if _season else 0.0)
	if _season_tex != null:
		m.set_shader_parameter("season_tex", _season_tex)
	m.set_shader_parameter("nrm_tex", _nrm_tex)
	m.set_shader_parameter("detail", 1.0 if detail_on else 0.0)
	# The shore's sand and salt marsh (2026-12-28).
	var cimg: Image = pre.coast_img if pre != null and pre.info_img != null else (t.coast_image() if t.has_method("coast_image") else null)
	m.set_shader_parameter("coast", 1.0 if cimg != null else 0.0)
	if cimg != null:
		m.set_shader_parameter("coast_tex", ImageTexture.create_from_image(cimg))
		# Where the shore begins, metres south: the older lands' ground skips the sand and marsh sums altogether.
		m.set_shader_parameter("coast_z0", (float(t.shore_y0) - 3.0) * float(t.CELL) * S)
		m.set_shader_parameter("isle_sea_y", sea0_y())
		if "far_rows" in t and int(t.far_rows) > 0:
			m.set_shader_parameter("isle_z0", (float(t.far_y0) - 0.5) * float(t.CELL) * S)
	_cloud_sh = -1.0
	m.set_shader_parameter("cloud_sh", 0.0)
	if not (m in _surf_mats):
		_surf_mats.append(m)
	# The props' materials are shared by every map: they take this map's season picture too.
	for sm in _surf_mats:
		if sm != m:
			_season_to(sm)
	return m

## This map's season values into a surface material (SURF_SHADER reads how cold its spot is).
func _season_to(m: ShaderMaterial) -> void:
	var t = game.engine.terrain
	if t == null:
		return
	m.set_shader_parameter("season", 1.0 if _season else 0.0)
	m.set_shader_parameter("land_m", Vector2(_sea_w, _sea_h) * _sea_px * S if _season else (t.world as Vector2) * S)
	m.set_shader_parameter("season_half", _sea_px * S * 0.5 if _season else 0.0)
	if _season_tex != null:
		m.set_shader_parameter("season_tex", _season_tex)

## The season (owner 2026-12-22: "right in the change from autumn to winter... lots of color on the trees in the warmer
## section of the map, and in the colder areas, snow"). Only the open world has it (a map with lands). One small
## picture of the whole land, a corner every SEASON_STEP terrain cells: r = cold (1 where snow lies, falling away over
## ~80 m round it: the band where the first snow dusts the ground and the leaves are down), g = the dry steppe (the
## east), b = unused here (the shader's patch noise). The warm lands (the valley, the Westwood, Millbrook) are what
## is neither. The ground shader reads it; the plants ask _cold() / _dry() for their own spot.
const SEASON_STEP := 6
var _season := false
var _season_tex: ImageTexture
var _sea := PackedByteArray()
var _sea_w := 0
var _sea_h := 0
var _sea_px := 1.0
var _patch: FastNoiseLite             # (made in setup: the land's thread reads it too)

func _build_season(t) -> void:
	_season = _type() == "hills" and not (game.engine.mapd.get("regions", []) as Array).is_empty()
	_sea = PackedByteArray()
	if not _season:
		return
	_sea_w = int(ceil(float(t.gw) / SEASON_STEP)) + 1
	_sea_h = int(ceil(float(t.gh) / SEASON_STEP)) + 1
	_sea_px = float(t.CELL) * SEASON_STEP
	_sea = pre.season if pre != null and not pre.season.is_empty() else season_bytes(t, game.engine.mapd)
	var img := Image.create_from_data(_sea_w, _sea_h, false, Image.FORMAT_RGBA8, _sea)
	_season_tex = ImageTexture.create_from_image(img)

## The season's picture as bytes (empty = this map has none). wolf_pack_prep.gd works it out on its thread.
func season_bytes(t, map_d: Dictionary) -> PackedByteArray:
	var sea := PackedByteArray()
	if str(map_d.get("type", "hills")) != "hills" or (map_d.get("regions", []) as Array).is_empty():
		return sea
	var w := int(ceil(float(t.gw) / SEASON_STEP)) + 1
	var h := int(ceil(float(t.gh) / SEASON_STEP)) + 1
	var px := float(t.CELL) * SEASON_STEP
	var ex: float = 1e12
	for rg in map_d.get("regions", []):
		if str(rg.id) == "east":
			ex = (rg.rect as Rect2).position.x
	var ring: Array = []
	for i in 8:
		ring.append(Vector2.from_angle(TAU * float(i) / 8.0))
	sea.resize(w * h * 4)
	for y in h:
		for x in w:
			var p := Vector2(x, y) * px
			var c: float = float(t.snow_at(p))
			if c < 0.98:
				for d in ring:
					c = maxf(c, 0.72 * float(t.snow_at(p + (d as Vector2) * 1600.0)))
					c = maxf(c, 0.45 * float(t.snow_at(p + (d as Vector2).rotated(0.39) * 3300.0)))
					c = maxf(c, 0.2 * float(t.snow_at(p + (d as Vector2) * 5200.0)))
			var i4 := (y * w + x) * 4
			sea[i4] = int(clampf(c, 0.0, 1.0) * 255.0)
			sea[i4 + 1] = int(smoothstep(ex - 2600.0, ex + 3400.0, p.x) * 255.0)
			sea[i4 + 2] = int(clampf(_patch.get_noise_2d(p.x * S * 2.3 + 91.0, p.y * S * 2.3) * 0.9 + 0.5, 0.0, 1.0) * 255.0)
			sea[i4 + 3] = 255
	return sea

func _sea_at(p: Vector2, ch: int) -> float:
	if _sea.is_empty():
		return 0.0
	var fx: float = clampf(p.x / _sea_px, 0.0, float(_sea_w) - 1.001)
	var fy: float = clampf(p.y / _sea_px, 0.0, float(_sea_h) - 1.001)
	var x0 := int(fx)
	var y0 := int(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var i := (y0 * _sea_w + x0) * 4 + ch
	var a: float = lerpf(float(_sea[i]), float(_sea[i + 4]), tx)
	var b: float = lerpf(float(_sea[i + _sea_w * 4]), float(_sea[i + _sea_w * 4 + 4]), tx)
	return lerpf(a, b, ty) / 255.0

## 0..1: how cold a spot is (1 = under snow, falling to 0 some 80 m out into the warm land). 0 on maps without the season.
func cold_at(p: Vector2) -> float:
	return _sea_at(p, 0)

## 0..1: the dry steppe (0 on maps without the season).
func dry_at(p: Vector2) -> float:
	return _sea_at(p, 1)

## Is the season on (the open world), and is this spot in a warm land where the leaves have turned?
func warm_at(p: Vector2) -> float:
	if not _season:
		return 0.0
	return (1.0 - smoothstep(0.08, 0.5, _sea_at(p, 0))) * (1.0 - _sea_at(p, 1))

## A grid of heights -> one mesh (smooth normals from the neighbours).
func _grid_arrays(nx: int, ny: int, x0: int, y0: int, x1: int, y1: int, hs: PackedFloat32Array, origin: Vector2, step_m: float, skip: Callable = Callable()) -> Array:
	var w := x1 - x0 + 1
	var hgt := y1 - y0 + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(w * hgt)
	norms.resize(w * hgt)
	for y in hgt:
		for x in w:
			var gx := x0 + x
			var gy := y0 + y
			var i := gy * nx + gx
			verts[y * w + x] = Vector3(origin.x + gx * step_m, hs[i], origin.y + gy * step_m)
			var hl: float = hs[gy * nx + maxi(gx - 1, 0)]
			var hr: float = hs[gy * nx + mini(gx + 1, nx - 1)]
			var hu: float = hs[maxi(gy - 1, 0) * nx + gx]
			var hd: float = hs[mini(gy + 1, ny - 1) * nx + gx]
			norms[y * w + x] = Vector3(hl - hr, 2.0 * step_m, hu - hd).normalized()
	var idx := PackedInt32Array()
	for y in hgt - 1:
		for x in w - 1:
			if skip.is_valid() and skip.call(x0 + x, y0 + y):
				continue
			var a := y * w + x
			idx.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	if idx.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

## The ground (2026-12-16, the big land; owner: "the map needs to be DOUBLE the size... perhaps breaking it up into 5
## parts, that load individually"). Not five parts with a load between them: the land is cut into squares that load
## on their own, round the wolf, as it runs (`_stream`). The whole land is there once as a coarse mesh (a corner
## every COARSE grid steps: the far view, the view from the mountain); the full-detail ground, water and plants are
## built only in the squares near the wolf and dropped behind it. A full-detail square hides the coarse one under it
## (and hangs a short skirt round its edge, so no crack shows against its coarse neighbours).
var _ground_mat: ShaderMaterial
var _water_mat: ShaderMaterial
const COARSE := 4                 # the coarse ground: one corner every COARSE fine grid steps (6 m)
const SKIRT := 1.5                # m: the full-detail square's edge hangs this far down
var _coarse := {}                 # Vector2i square -> MeshInstance3D (coarse ground)
var _coarse_w := {}               # Vector2i square -> MeshInstance3D (coarse water)
var _fine := {}                   # Vector2i square -> [ground MeshInstance3D, water MeshInstance3D or null]
var _cells := {}                  # Vector2i scenery cell (CELL_M) -> Node3D with its plants and rocks
var _stream_t := 0.0
var _stream_busy := false         # squares still waiting to be built (stream again next frame)

## Ground height (m) at a corner of the fine grid.
func _gh(x: int, y: int) -> float:
	var t = lt
	return ground_y(Vector2(minf(x * STEP, t.world.x - 1.0), minf(y * STEP, t.world.y - 1.0)))

## The corners from a to b every `step` (b always included).
static func _steps(a: int, b: int, step: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var v := a
	while v < b:
		out.append(v)
		v += step
	out.append(b)
	return out

func _build_ground(t) -> void:
	# (_wnx and _wny, the fine grid's corners: land_is)
	_wlc.clear()
	_coarse.clear()
	_coarse_w.clear()
	_fine.clear()
	_cells.clear()
	_ground_mat = _ground_material(t)
	_water_mat = null
	await breath()
	for cy in range(0, _wny - 1, TCHUNK):
		for cx in range(0, _wnx - 1, TCHUNK):
			var c := Vector2i(cx / TCHUNK, cy / TCHUNK)
			var x1 := mini(cx + TCHUNK, _wnx - 1)
			var y1 := mini(cy + TCHUNK, _wny - 1)
			# var mesh := _chunk_mesh(cx, cy, x1, y1, COARSE, 0.0)
			await breath()
			var made: Array = pre.coarse.get(c, []) if pre != null else []
			var mesh := _mesh_of(made[0]) if not made.is_empty() else _chunk_mesh(cx, cy, x1, y1, COARSE, 0.0)
			if mesh != null:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.material_override = _ground_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				land.add_child(mi)
				_coarse[c] = mi
			var wm := _mesh_of(made[1]) if not made.is_empty() else _water_mesh(cx, cy, x1, y1, COARSE)
			if wm != null:
				_coarse_w[c] = _water_node(wm)

## One square of ground from fine grid corner (x0, y0) to (x1, y1), a corner every `step`; smooth normals from
## the neighbours (a ring of heights round the square, so squares meet without a seam in the light).
func _chunk_mesh(x0: int, y0: int, x1: int, y1: int, step: int, skirt: float) -> ArrayMesh:
	return _mesh_of(_chunk_arrays(x0, y0, x1, y1, step, skirt))

## Its arrays ([] = nothing there). No node and no mesh is touched here: wolf_pack_prep.gd runs it on its own thread.
func _chunk_arrays(x0: int, y0: int, x1: int, y1: int, step: int, skirt: float) -> Array:
	var xs := _steps(x0, x1, step)
	var ys := _steps(y0, y1, step)
	var w := xs.size()
	var hn := ys.size()
	if w < 2 or hn < 2:
		return []
	var rx := PackedInt32Array([maxi(xs[0] - step, 0)])
	rx.append_array(xs)
	rx.append(mini(xs[w - 1] + step, _wnx - 1))
	var ry := PackedInt32Array([maxi(ys[0] - step, 0)])
	ry.append_array(ys)
	ry.append(mini(ys[hn - 1] + step, _wny - 1))
	var rw := w + 2
	var hs := PackedFloat32Array()
	hs.resize(rw * (hn + 2))
	for j in hn + 2:
		for i in rw:
			hs[j * rw + i] = _gh(rx[i], ry[j])
	var sm := STEP * S
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(w * hn)
	norms.resize(w * hn)
	for j in hn:
		for i in w:
			var k := (j + 1) * rw + i + 1
			verts[j * w + i] = Vector3(xs[i] * sm, hs[k], ys[j] * sm)
			var dxm: float = maxf(float(rx[i + 2] - rx[i]) * sm, 0.01)
			var dym: float = maxf(float(ry[j + 2] - ry[j]) * sm, 0.01)
			norms[j * w + i] = Vector3((hs[k - 1] - hs[k + 1]) / dxm, 1.0, (hs[k - rw] - hs[k + rw]) / dym).normalized()
	var idx := PackedInt32Array()
	for j in hn - 1:
		for i in w - 1:
			var a := j * w + i
			idx.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	if skirt > 0.0:
		# The edge, walked round once; each edge corner gets a twin hung `skirt` m lower, joined both ways round.
		var ring := PackedInt32Array()
		for i in w:
			ring.append(i)
		for j in range(1, hn):
			ring.append(j * w + w - 1)
		for i in range(w - 2, -1, -1):
			ring.append((hn - 1) * w + i)
		for j in range(hn - 2, 0, -1):
			ring.append(j * w)
		var base := verts.size()
		for r in ring:
			verts.append(verts[r] - Vector3(0, skirt, 0))
			norms.append(norms[r])
		var rn := ring.size()
		for q in rn:
			var a: int = ring[q]
			var b: int = ring[(q + 1) % rn]
			var a2: int = base + q
			var b2: int = base + (q + 1) % rn
			idx.append_array(PackedInt32Array([a, b, a2, b, b2, a2, a, a2, b, b, a2, b2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

## Builds the full-detail ground and water of one square and hides the coarse square under it.
func _fine_chunk(c: Vector2i) -> void:
	var cx := c.x * TCHUNK
	var cy := c.y * TCHUNK
	var x1 := mini(cx + TCHUNK, _wnx - 1)
	var y1 := mini(cy + TCHUNK, _wny - 1)
	var g: MeshInstance3D = null
	var made: Array = pre.fine.get(c, []) if pre != null else []
	var mesh := _mesh_of(made[0]) if not made.is_empty() else _chunk_mesh(cx, cy, x1, y1, 1, SKIRT)
	if mesh != null:
		g = MeshInstance3D.new()
		g.mesh = mesh
		g.material_override = _ground_mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # 2026-12-22: 2,000+ triangles a square into every shadow sheet, for almost no shadow
		land.add_child(g)
	var wn: MeshInstance3D = null
	var wm := _mesh_of(made[1]) if not made.is_empty() else _water_mesh(cx, cy, x1, y1, 1)
	if wm != null:
		wn = _water_node(wm)
	_fine[c] = [g, wn]
	if _coarse.has(c):
		(_coarse[c] as Node3D).visible = false
	if _coarse_w.has(c):
		(_coarse_w[c] as Node3D).visible = false

func _drop_fine(c: Vector2i) -> void:
	for n in _fine[c]:
		if n != null:
			n.queue_free()
	_fine.erase(c)
	if _coarse.has(c):
		(_coarse[c] as Node3D).visible = true
	if _coarse_w.has(c):
		(_coarse_w[c] as Node3D).visible = true

## What is near the wolf gets built, what is far behind is dropped. `force`: build everything needed now (a new
## world, a jump across the map, new display settings); otherwise ~5 ms of building a frame, nearest first.
func _stream(force: bool) -> void:
	var t = game.engine.terrain
	if t == null or not is_instance_valid(land):
		return
	var hm: Vector2 = (game.engine.hero.p as Vector2) * S
	var chunk_m: float = TCHUNK * STEP * S
	var rf: float = clampf(vis_far * 0.8, 60.0, 150.0)
	var rc: float = vis_far + CELL_M * 0.75
	for c in _fine.keys():
		if Rect2(Vector2(c) * chunk_m, Vector2(chunk_m, chunk_m)).get_center().distance_to(hm) > rf + chunk_m + 30.0:
			_drop_fine(c)
	for c in _cells.keys():
		if Rect2(Vector2(c) * CELL_M, Vector2(CELL_M, CELL_M)).get_center().distance_to(hm) > rc + CELL_M + 30.0:
			(_cells[c] as Node3D).queue_free()
			_cells.erase(c)
	var want: Array = []
	var wm: Vector2 = t.world * S
	var a := Vector2i(floori((hm.x - rf) / chunk_m), floori((hm.y - rf) / chunk_m))
	var b := Vector2i(floori((hm.x + rf) / chunk_m), floori((hm.y + rf) / chunk_m))
	for cy in range(maxi(a.y, 0), b.y + 1):
		for cx in range(maxi(a.x, 0), b.x + 1):
			var c := Vector2i(cx, cy)
			if _fine.has(c) or cx * TCHUNK >= _wnx - 1 or cy * TCHUNK >= _wny - 1:
				continue
			var r := Rect2(Vector2(c) * chunk_m, Vector2(chunk_m, chunk_m))
			var d: float = hm.distance_to(hm.clamp(r.position, r.end))
			if d <= rf:
				want.append([d, 0, c])
	a = Vector2i(floori((hm.x - rc) / CELL_M), floori((hm.y - rc) / CELL_M))
	b = Vector2i(floori((hm.x + rc) / CELL_M), floori((hm.y + rc) / CELL_M))
	for cy in range(maxi(a.y, 0), b.y + 1):
		for cx in range(maxi(a.x, 0), b.x + 1):
			var c := Vector2i(cx, cy)
			if _cells.has(c) or cx * CELL_M >= wm.x or cy * CELL_M >= wm.y:
				continue
			var r := Rect2(Vector2(c) * CELL_M, Vector2(CELL_M, CELL_M))
			var d: float = hm.distance_to(hm.clamp(r.position, r.end))
			if d <= rc:
				want.append([d, 1, c])
	want.sort_custom(func(p, q): return p[0] < q[0])
	var t0 := Time.get_ticks_usec()
	_stream_busy = false
	for wv in want:
		if not force and Time.get_ticks_usec() - t0 > 5000:
			_stream_busy = true
			break
		if force:
			await breath()
		if int(wv[1]) == 0:
			_fine_chunk(wv[2])
		else:
			_build_cell(wv[2])

## Drops every full-detail square and plant cell and builds them again (display settings changed).
func _restream() -> void:
	for c in _fine.keys():
		_drop_fine(c)
	for c in _cells.keys():
		(_cells[c] as Node3D).queue_free()
	_cells.clear()
	_stream(true)

func _tick_stream(delta: float) -> void:
	_stream_t -= delta
	if _stream_busy or _stream_t <= 0.0:
		_stream_t = 0.25
		var far: bool = (game.engine.hero.p as Vector2).distance_to(_streamed_at) > 3840.0   # 60 m at once: a jump (a load, a test)
		_streamed_at = game.engine.hero.p
		_stream(far)
var _streamed_at := Vector2(-1e9, -1e9)

## Hills beyond the map edge, so the land does not end in sky: the edge's own height, rising outwards.
func _build_rim(t) -> void:
	for arr in (pre.rim if pre != null else rim_arrays(t, int(game.engine.seed_used))):
		await breath()
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_of(arr)
		mi.material_override = _ground_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.add_child(mi)

## Their shapes (wolf_pack_prep.gd works them out on its thread).
func rim_arrays(t, seed_v: int) -> Array:
	var out: Array = []
	var step_m := 8.0
	var wm: Vector2 = t.world * S
	var x_lo := -int(RIM_M / step_m)
	var y_lo := x_lo
	var nx := int(ceil(wm.x / step_m)) - x_lo * 2 + 1
	var ny := int(ceil(wm.y / step_m)) - y_lo * 2 + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * ny)
	var nz := FastNoiseLite.new()
	nz.seed = seed_v + 3
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_octaves = 3
	var origin := Vector2(x_lo, y_lo) * step_m
	var has_sea: bool = "shore_rows" in t and int(t.shore_rows) > 0
	for y in ny:
		for x in nx:
			var m := origin + Vector2(x, y) * step_m
			var inside := m.clamp(Vector2.ZERO, wm - Vector2(0.02, 0.02))
			var d := m.distance_to(inside)
			var rise := smoothstep(0.0, 90.0, d) * (16.0 + 26.0 * (nz.get_noise_2d(m.x, m.y) * 0.5 + 0.5)) + nz.get_noise_2d(m.x * 3.0, m.y * 3.0) * minf(d * 0.15, 3.0)
			if has_sea:
				# Past the shore's sea the bed runs on, flat and a little deeper (2026-12-28): open water, not hills.
				rise = lerpf(rise, -minf(d * 0.01, 0.5), smoothstep(-0.03, 0.01, float(t.coast_at(inside / S))))
			hs[y * nx + x] = ground_y(inside / S) + rise - (0.05 if d < 0.01 else 0.0)
	# Quads wholly inside the map are the real ground's job.
	var skip := func(gx: int, gy: int) -> bool:
		var a := origin + Vector2(gx, gy) * step_m
		var b := a + Vector2(step_m, step_m)
		return a.x >= 0.0 and a.y >= 0.0 and b.x <= wm.x and b.y <= wm.y
	# var mesh := _grid_mesh(nx, ny, 0, 0, nx - 1, ny - 1, hs, origin, step_m, skip)   # (one mesh of ~30,000 triangles: never culled)
	# 2026-12-22: in squares of RIM_CHUNK quads, so the part behind the camera or past the haze is not drawn.
	for cy in range(0, ny - 1, RIM_CHUNK):
		for cx in range(0, nx - 1, RIM_CHUNK):
			var arr := _grid_arrays(nx, ny, cx, cy, mini(cx + RIM_CHUNK, nx - 1), mini(cy + RIM_CHUNK, ny - 1), hs, origin, step_m, skip)
			if not arr.is_empty():
				out.append(arr)
	return out
const RIM_CHUNK := 16

## The open sea past the map's edge (2026-12-28, the Saltwind Shore): the map's own water stops at its last row, so
## from the beach the sea would end in a line 100 m out. Three flat sheets carry it on to the haze: one past the
## south edge, the whole width and more, and one past each side edge from where the coast meets that edge.
const SEA_OUT := 1400.0
const SEA_TILE := 140.0
func _build_sea(t) -> void:
	if not ("shore_rows" in t) or int(t.shore_rows) <= 0 or t.frozen:
		return
	var wm: Vector2 = t.world * S
	# var lvl := -INF
	# for k in 17:
	#	lvl = water_y(Vector2(t.world.x * (0.06 + 0.055 * float(k)), t.world.y - STEP * 2.0))
	#	if lvl != -INF:
	#		break
	# if lvl == -INF:
	#	return
	var lvl := sea0_y()   # 2026-12-29: the shader moves it with the tide (its corners are the sea's)
	var uvs := PackedVector2Array()
	# Where the coast meets each side edge (the first sea spot going south).
	var zs: Array = [wm.y, wm.y]
	for side in 2:
		var px: float = 40.0 if side == 0 else t.world.x - 40.0
		var py: float = float(t.shore_y0) * t.CELL
		while py < t.world.y:
			if float(t.coast_at(Vector2(px, py))) > 0.004:
				zs[side] = py * S
				break
			py += t.CELL
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var rects: Array = [Rect2(-SEA_OUT, wm.y, wm.x + SEA_OUT * 2.0, SEA_OUT),
		Rect2(-SEA_OUT, zs[0], SEA_OUT, wm.y - float(zs[0])), Rect2(wm.x, zs[1], SEA_OUT, wm.y - float(zs[1]))]
	for rc in rects:
		var r: Rect2 = rc
		if r.size.x <= 0.5 or r.size.y <= 0.5:
			continue
		var nx := int(ceil(r.size.x / SEA_TILE))
		var nz := int(ceil(r.size.y / SEA_TILE))
		for j in nz:
			for i in nx:
				var x0: float = r.position.x + r.size.x * float(i) / float(nx)
				var x1: float = r.position.x + r.size.x * float(i + 1) / float(nx)
				var z0: float = r.position.y + r.size.y * float(j) / float(nz)
				var z1: float = r.position.y + r.size.y * float(j + 1) / float(nz)
				for q in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z0), Vector2(x1, z1), Vector2(x0, z1)]:
					verts.append(Vector3(q.x, lvl, q.y))
					cols.append(Color(0, 1, 1, 1))
					uvs.append(Vector2(lvl - 2.0, 0.0))   # deep water
					norms.append(Vector3.UP)
					tans.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_water_node(mesh)

## The clouds' shadows on the ground (look pass 2026-12-28): strongest under a sky of broken cloud in full sun, none
## at night or under a grey sky. Looked at twice a second; the ground's material is told only when it has changed.
var _cloud_sh := -1.0
var _cloud_t := 0.0
func _tick_cloud_shadow(delta: float) -> void:
	_cloud_t -= delta
	if _cloud_t > 0.0 or _ground_mat == null or sky_v.is_empty():
		return
	_cloud_t = 0.5
	var cl: float = float(_sky_last.get("cloud_amt", sky_v.get("cl", 0.4)))
	var want: float = 0.3 * smoothstep(0.15, 0.4, cl) * (1.0 - smoothstep(0.62, 0.85, cl)) * clampf(float(sky_v.get("energy", 1.0)), 0.0, 1.0) * (1.0 - clampf(float(sky_v.get("moon", 0.0)), 0.0, 1.0))
	if not detail_on:
		want = 0.0   # Low quality: one texture read less per pixel of ground
	if absf(want - _cloud_sh) > 0.01:
		_cloud_sh = want
		_ground_mat.set_shader_parameter("cloud_sh", want)

## Water (2026-12-16: by square, like the ground). A wet corner's surface sits just above its bed; a dry corner next
## to water takes its wet neighbours' level, so the sheet has no steps. Levels are worked out when first asked for
## and kept (`_wlc`), so the coarse sheet, the full-detail squares and water_y() all agree.
var _wlc := {}                    # fine corner index -> water level (m), -INF = none

func _wet(x: int, y: int) -> float:
	var t = lt
	# return t.water_at(Vector2(minf(x * STEP, t.world.x - 1.0), minf(y * STEP, t.world.y - 1.0)))
	return t.water0_at(Vector2(minf(x * STEP, t.world.x - 1.0), minf(y * STEP, t.world.y - 1.0)))   # 2026-12-29: not the tide's

## Is this corner the sea's (2026-12-29): its water lies at the tide's level, not at its own bed's.
func _sea_corner(x: int, y: int) -> bool:
	var t = lt
	if int(t.shore_rows) <= 0 or t.frozen:
		return false
	var p := Vector2(minf(x * STEP, t.world.x - 1.0), minf(y * STEP, t.world.y - 1.0))
	return t.tidal(p) and (float(t.coast_at(p)) > -0.012 or float(t.water0_at(p)) <= 0.1)

# ---------- the far horizon (look pass 2026-12-29) ----------
# Nothing is drawn past the haze (about 140 m by day), so the Far Isles could not be seen from the shore, nor the
# shore's lighthouse from the isles, nor Skyfang from anywhere but its own foot. Each of those now has an outline
# on the horizon: one flat card a little inside the camera's far end, in the haze's own colour a shade darker,
# sized and placed so it covers exactly what the real thing would. It fades out as the real thing comes out of
# the haze, and in thick weather. The sky's own shader cannot do it: any change to a sky value makes the engine
# work the sky's light out again (sky_set).
const HORIZON_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(0.5, 0.56, 0.64);
uniform vec3 lit : source_color = vec3(0.9, 0.9, 0.9);
uniform float alpha = 0.0;
uniform float kind = 0.0;   // 0 an island, 1 sea stacks, 2 a mountain, 3 a tower, 4 a light at night
uniform float seed = 0.0;
uniform float snow = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float n = texture(noise_tex, vec2(UV.x * 0.31 + seed, seed * 0.73)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 1.7 + seed * 3.1, 0.37)).r;
	float h = 0.0;
	if (kind > 3.5) {
		// a far light: a bright core and a soft glow round it
		float r = length(vec2(x, y * 2.0 - 1.0));
		ALBEDO = col;
		ALPHA = (smoothstep(0.32, 0.1, r) + smoothstep(1.0, 0.0, r) * 0.35) * alpha;
	} else {
	if (kind < 0.5) {
		// an island: a long back, higher where the noise says, small bumps of trees and rock along it
		h = pow(max(1.0 - x * x, 0.0), 0.55) * (0.5 + 0.5 * smoothstep(0.25, 0.75, n)) * (0.9 + 0.1 * n2);
	} else if (kind < 1.5) {
		// four teeth of rock, each its own height
		vec4 cx = vec4(-0.62, -0.1, 0.33, 0.74);
		vec4 hh = vec4(0.55, 1.0, 0.75, 0.4);
		vec4 ww = vec4(0.16, 0.2, 0.15, 0.12);
		for (int i = 0; i < 4; i++) {
			h = max(h, hh[i] * smoothstep(ww[i], ww[i] * 0.45, abs(x - cx[i])) * (0.92 + 0.08 * n2));
		}
	} else if (kind < 2.5) {
		// a mountain: one great peak with shoulders, jagged
		h = pow(max(1.0 - abs(x), 0.0), 1.3) * (0.82 + 0.18 * n2) + 0.16 * pow(max(1.0 - x * x, 0.0), 0.5) * n;
	} else {
		// a tower: tapering, a gallery near the top, a pointed cap
		h = step(abs(x), mix(0.5, 0.3, y)) * 0.84;
		h = max(h, step(abs(x), 0.62) * step(0.78, y) * 0.86);
		h = max(h, (1.0 - abs(x) * 0.42) * step(abs(x), 0.4));
	}
	float a = smoothstep(h + 0.012, h - 0.012, y);
	vec3 c = col;
	if (snow > 0.0) {
		c = mix(c, lit, smoothstep(h * 0.42, h * 0.68, y + (n2 - 0.5) * 0.14) * snow);
	}
	ALBEDO = c;
	ALPHA = a * alpha * mix(0.4, 1.0, smoothstep(0.0, 0.3, y));
	}
}
"""
var _horizon: Array = []   # each: {n: the card, m: its material, c: its foot's middle (metres), w, h: metres, far: metres}

func _horizon_card(c: Vector3, w: float, h: float, kind: float, far: float, snow: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := ShaderMaterial.new()
	if not _mats.has("horizon_sh"):
		var sh := Shader.new()
		Warm.code(sh, HORIZON_SHADER)
		_mats["horizon_sh"] = sh
	m.shader = _mats["horizon_sh"]
	m.set_shader_parameter("noise_tex", _noise_tex)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", fposmod(c.x * 0.0137 + c.z * 0.0071, 1.0))
	m.set_shader_parameter("snow", snow)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	mi.visible = false
	land.add_child(mi)
	_horizon.append({"n": mi, "m": m, "c": c, "w": w, "h": h, "far": far})

## A light seen from far off at night (the lighthouse's lamp, the beacon's fire once it is found).
func _horizon_light(c: Vector3, col: Color, far: float, place: Dictionary = {}) -> void:
	_horizon_card(c, 7.0, 7.0, 4.0, far)
	var hz: Dictionary = _horizon.back()
	hz["light"] = col
	hz["place"] = place

func _build_horizon(t) -> void:
	_horizon = []
	if not ("far_rows" in t) or t.frozen:
		return
	var lvl: float = sea0_y()
	if int(t.far_rows) > 0:
		var teeth := Vector2.ZERO
		var teeth_n := 0
		var teeth_h := 0.0
		for isl in t.isles:
			var c2: Vector2 = isl.c
			if str(isl.kind) == "stack":
				teeth += c2
				teeth_n += 1
				teeth_h = maxf(teeth_h, float(isl.top))
			elif float(isl.top) >= 0.4:
				# (+ the trees on a wooded one)
				_horizon_card(Vector3(c2.x * S, lvl, c2.y * S), ((isl.r as Vector2).x + (isl.r as Vector2).y) * S * 1.05, float(isl.top) * HS * 1.1 + (5.0 if str(isl.kind) == "wood" else 1.0), 0.0, 2400.0)
		if teeth_n > 0:
			teeth /= float(teeth_n)
			_horizon_card(Vector3(teeth.x * S, lvl, teeth.y * S), 120.0, teeth_h * HS, 1.0, 1800.0)
	for pl in game.engine.places:
		if str(pl.id) == "site_light":
			_horizon_card(to3(pl.p), 9.0, 20.0, 3.0, 1100.0)
			_horizon_light(to3(pl.p, 17.5), Color(1.0, 0.93, 0.7), 2600.0)
		elif str(pl.id) == "site_beacon":
			_horizon_light(to3(pl.p, 8.0), Color(1.0, 0.6, 0.25), 2600.0, pl)
	if (t.peak as Vector2).x >= 0.0 and float(t.peak_r) > 0.0:
		# Skyfang: from its foot's level to its top.
		var foot: float = ground_y((t.peak as Vector2) + Vector2(float(t.peak_r) * 1.05, 0))
		var top: float = ground_y(t.peak)
		if top - foot > 30.0:
			_horizon_card(Vector3((t.peak as Vector2).x * S, foot, (t.peak as Vector2).y * S), float(t.peak_r) * S * 2.1, top - foot, 2.0, 6000.0, 1.0)

func _tick_horizon() -> void:
	if _horizon.is_empty() or cam == null or env == null:
		return
	var cp: Vector3 = cam.global_position
	var far_r: float = cam.far * 0.9
	var fog_e: float = env.fog_depth_end
	var clear: float = clampf((fog_e - 75.0) / 50.0, 0.0, 1.0)   # thick weather: no far outlines at all
	var fc: Color = env.fog_light_color
	# var col := Color(fc.r * 0.7, fc.g * 0.75, fc.b * 0.84)
	# var lit := fc.lerp(Color(1, 1, 1), 0.62)
	# (first try: too faint by day, and at night the peak's snow shone white in the dark)
	var col := Color(fc.r * 0.6, fc.g * 0.66, fc.b * 0.78)
	var lit := fc.lerp(Color(1, 1, 1), 0.6 * clampf(fc.v * 1.5, 0.12, 1.0))
	var clk: float = game.engine.clock
	var night: float = maxf(smoothstep(0.56, 0.62, clk), 1.0 - smoothstep(0.03, 0.07, clk))
	for hz in _horizon:
		var n: MeshInstance3D = hz.n
		var c: Vector3 = hz.c
		var to := Vector3(c.x - cp.x, 0.0, c.z - cp.z)
		var d: float = to.length()
		var edge: float = d - float(hz.w) * 0.4
		var a: float = smoothstep(fog_e * 0.9, fog_e * 1.45, edge) * (1.0 - smoothstep(float(hz.far) * 0.75, float(hz.far), d)) * clear
		if hz.has("light"):
			# Seen only by night, and a fire only once it is lit; never smaller than a point of light.
			a *= night
			if not (hz.place as Dictionary).is_empty() and not bool((hz.place as Dictionary).get("found", false)):
				a = 0.0
			if a >= 0.01 and d >= 1.0:
				var k4: float = far_r / d
				var sz: float = maxf(10.0 * k4, far_r * 0.03) * (1.0 + 0.08 * sin(game.engine.time * 9.0 + c.x))
				var dir4: Vector3 = to / d
				n.global_transform = Transform3D(Basis(Vector3(-dir4.z, 0.0, dir4.x) * sz, Vector3.UP * sz, dir4), Vector3(cp.x + dir4.x * far_r, cp.y + (c.y - cp.y) * k4, cp.z + dir4.z * far_r))
				n.visible = true
				(hz.m as ShaderMaterial).set_shader_parameter("alpha", a)
				(hz.m as ShaderMaterial).set_shader_parameter("col", hz.light)
			else:
				n.visible = false
			continue
		if a < 0.01 or d < 1.0:
			n.visible = false
			continue
		var k: float = far_r / d
		var dir: Vector3 = to / d
		var right := Vector3(-dir.z, 0.0, dir.x)
		var w: float = float(hz.w) * k
		var h: float = float(hz.h) * k
		var foot := Vector3(cp.x + dir.x * far_r, cp.y + (c.y - cp.y) * k, cp.z + dir.z * far_r)
		n.global_transform = Transform3D(Basis(right * w, Vector3.UP * h, dir), foot + Vector3.UP * h * 0.5)
		n.visible = true
		var m: ShaderMaterial = hz.m
		m.set_shader_parameter("alpha", a * 0.95)
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("lit", lit)

## The sea's level in metres: as the land was made (the mean tide), and now.
func sea0_y() -> float:
	return float(lt.sea0) * HS

func sea_y() -> float:
	return float(game.engine.terrain.sea_level()) * HS

## The tide in the picture: the water's material is told the sea's level when it has moved a few millimetres.
var _sea_y_was := -INF
func _tick_tide() -> void:
	var t = game.engine.terrain
	if _water_mat == null or int(t.shore_rows) <= 0:
		return
	var y := sea_y()
	if absf(y - _sea_y_was) > 0.003:
		_sea_y_was = y
		_water_mat.set_shader_parameter("sea_y", y)

func _wlevel(x: int, y: int, store: Dictionary = _wlc) -> float:
	x = clampi(x, 0, _wnx - 1)
	y = clampi(y, 0, _wny - 1)
	var i := y * _wnx + x
	if store.has(i):
		return store[i]
	if store.size() > 400000:
		store.clear()   # a long run across the land: start the store again rather than grow it for ever
	var v := -INF
	if not lt.frozen:
		if _wet(x, y) > 0.1:
			v = _gh(x, y) + 0.34
		else:
			var sum := 0.0
			var n := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var qx := x + dx
					var qy := y + dy
					if (dx != 0 or dy != 0) and qx >= 0 and qy >= 0 and qx < _wnx and qy < _wny and _wet(qx, qy) > 0.1:
						sum += _gh(qx, qy) + 0.34
						n += 1
			if n > 0:
				v = sum / n
	store[i] = v
	return v

## The water of one square (corners every `step`), or null when it has none.
func _water_mesh(x0: int, y0: int, x1: int, y1: int, step: int) -> ArrayMesh:
	return _mesh_of(_water_arrays(x0, y0, x1, y1, step, _wlc))

func _water_arrays(x0: int, y0: int, x1: int, y1: int, step: int, store: Dictionary) -> Array:
	if lt.frozen:
		return []
	var xs := _steps(x0, x1, step)
	var ys := _steps(y0, y1, step)
	var w := xs.size()
	var hn := ys.size()
	var wet := PackedFloat32Array()
	wet.resize(w * hn)
	var any := false
	for j in hn:
		for i in w:
			var v := _wet(xs[i], ys[j])
			wet[j * w + i] = v
			any = any or v > 0.1
	# if not any:
	#	return null   (2026-12-29: asked again below, once the sea's corners are known)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var sm := STEP * S
	var has_sea: bool = "shore_rows" in lt and int(lt.shore_rows) > 0
	# 2026-12-29, the tide: a corner of the sea (_sea_corner) lies at the sea's level and carries its bed's height;
	# the sea's sheet also covers the strip of beach a high tide reaches (it is under the sand until then).
	var seac := PackedByteArray()
	var beds := PackedFloat32Array()
	seac.resize(w * hn)
	beds.resize(w * hn)
	var any_sea := false
	var hi: float = 0.0
	if has_sea:
		hi = (float(lt.sea0) + float(lt.TIDE_H)) * HS + 0.03
		for j in hn:
			for i in w:
				seac[j * w + i] = 1 if _sea_corner(xs[i], ys[j]) else 0
				if seac[j * w + i] == 1:
					beds[j * w + i] = _gh(xs[i], ys[j])
					any_sea = true
	if not any and not any_sea:
		return []
	var lvl0: float = sea0_y() if has_sea else 0.0
	for j in hn - 1:
		for i in w - 1:
			var ids := [j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i]
			var mx := 0.0
			var tide_here := false
			var sea_any := false
			for k in ids:
				mx = maxf(mx, wet[k])
				if seac[k] == 1:
					sea_any = true
					tide_here = tide_here or beds[k] < hi
			# if mx <= 0.1:
			if mx <= 0.1 and not tide_here:
				continue
			var q := [Vector2i(xs[i], ys[j]), Vector2i(xs[i + 1], ys[j]), Vector2i(xs[i + 1], ys[j + 1]), Vector2i(xs[i], ys[j + 1])]
			var lv: Array = []
			var sea4: Array = []
			var ok := true
			for k in 4:
				if seac[ids[k]] == 1:
					lv.append(lvl0)
					sea4.append(true)
					continue
				var l := _wlevel(q[k].x, q[k].y, store)
				if l == -INF:
					# A dry corner up the beach in a square the sea reaches: the sea's too (its bed is above the tide).
					if not sea_any:
						ok = false
						break
					l = lvl0
					beds[ids[k]] = _gh(q[k].x, q[k].y)
					sea4.append(true)
				else:
					sea4.append(false)
				lv.append(l)
			if not ok:
				continue
			for k in [0, 1, 2, 0, 2, 3]:
				verts.append(Vector3(q[k].x * sm, lv[k], q[k].y * sm))
				var wv: float = wet[ids[k]]
				# cols.append(Color(1, 1, 1, clampf(wv, 0.0, 1.0) if wv > 0.1 else 0.0))
				# 2026-12-28: red 0 = the sea (its own colours and surf in the shader), 1 = a lake or river.
				# var fresh: float = 0.0 if (has_sea and float(lt.coast_at(Vector2(q[k]) * STEP)) > -0.012) else 1.0
				var fresh: float = 0.0 if bool(sea4[k]) else 1.0
				cols.append(Color(fresh, 1, 1, clampf(wv, 0.0, 1.0) if wv > 0.1 else 0.0))
				uvs.append(Vector2(beds[ids[k]] if bool(sea4[k]) else 0.0, 0.0))
				norms.append(Vector3.UP)
				tans.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
	if verts.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr

var _water_sky := Color(-1, -1, -1)
func _water_node(mesh: ArrayMesh) -> MeshInstance3D:
	if _water_mat == null:
		_water_mat = _shader_mat("water", WATER_SHADER)
		_water_sky = Color(-1, -1, -1)
		_water_mat.set_shader_parameter("nrm_tex", _nrm_tex)
		_water_mat.set_shader_parameter("noise_tex", _noise_tex)
		_sea_y_was = -INF
		if int(game.engine.terrain.shore_rows) > 0:
			_water_mat.set_shader_parameter("sea_y", sea_y())
		var marsh := _type() == "marsh"
		_water_mat.set_shader_parameter("shallow", Color("5a7a5c") if marsh else Color("3f8fa6"))
		_water_mat.set_shader_parameter("deep", Color("2c4a40") if marsh else Color("1a4a72"))
	var wm := MeshInstance3D.new()
	wm.mesh = mesh
	wm.material_override = _water_mat
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(wm)
	return wm

## The water is built square by square with the ground (_build_ground / _fine_chunk); here only the mist where a
## river drops over a ledge.
func _build_water(t) -> void:
	for f in t.falls:
		var cp := CPUParticles3D.new()
		cp.amount = 26
		cp.lifetime = 1.6
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		cp.emission_sphere_radius = 1.4
		cp.direction = Vector3.UP
		cp.spread = 40.0
		cp.initial_velocity_min = 0.6
		cp.initial_velocity_max = 1.8
		cp.gravity = Vector3(0, -0.6, 0)
		cp.scale_amount_min = 0.6
		cp.scale_amount_max = 1.5
		var qm := QuadMesh.new()
		qm.size = Vector2(1.2, 1.2)
		var pm := StandardMaterial3D.new()
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.albedo_color = Color(1, 1, 1, 0.16)
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 32
		gt.height = 32
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = gr
		pm.albedo_texture = gt
		qm.material = pm
		cp.mesh = qm
		cp.position = to3(f, 0.6)
		cp.visibility_range_end = vis_far
		land.add_child(cp)

## Water surface height at a map point (-INF where there is none).
func water_y(p: Vector2) -> float:
	if _wnx == 0:
		return -INF
	# 2026-12-29: the sea stands at the tide's level, and only where it is over its bed now.
	var t = game.engine.terrain
	if int(t.shore_rows) > 0 and not t.frozen and t.tidal(p) and (float(t.coast_at(p)) > -0.012 or float(t.water0_at(p)) <= 0.1):
		return sea_y() if float(t.sea_depth(p)) > 0.0 else -INF
	return _wlevel(int(round(p.x / STEP)), int(round(p.y / STEP)))

## Mud (slows everybody): a dark wet patch draped on the ground.
func _build_mud() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for r in game.engine.mud:
		var rr: Rect2 = r
		var n := maxi(2, int(ceil(maxf(rr.size.x, rr.size.y) / 80.0)))
		for y in n:
			for x in n:
				var q := []
				for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var f: Vector2 = (Vector2(x, y) + (o as Vector2)) / float(n)
					# Round the corners off: the alpha fades toward the rim.
					var e: float = (f - Vector2(0.5, 0.5)).length() * 2.0
					q.append([to3(rr.position + rr.size * f, 0.05), 1.0 - smoothstep(0.75, 1.05, e)])
				for j in [0, 1, 2, 0, 2, 3]:
					verts.append(q[j][0])
					norms.append(Vector3.UP)
					cols.append(Color(0.24, 0.17, 0.1, 0.9 * float(q[j][1])))
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.25
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(mi)

# ---------- scenery ----------

## Room for a plant: dry (reeds aside), not on the trail, off the den and Howl Point.
func _clear(t, p: Vector2, max_slope: float, max_trail: float) -> bool:
	if p.x < 40.0 or p.y < 40.0 or p.x > t.world.x - 40.0 or p.y > t.world.y - 40.0:
		return false
	return t.water0_at(p) < 0.03 and t.trail_at(p) < max_trail and t.slope_at(p) < max_slope \
		and p.distance_to(game.engine.den) > 560.0 and p.distance_to(game.engine.landmark) > 420.0

func _pick(r: RandomNumberGenerator, list: Array) -> Array:
	var total := 0.0
	for it in list:
		total += float(it[1])
	var x := r.randf() * total
	for it in list:
		x -= float(it[1])
		if x <= 0.0:
			return it
	return list[0]

## _pick with the dice already thrown (x = one r.randf()): the same throw can then be read against two lists.
func _pick_at(x01: float, list: Array) -> Array:
	var total := 0.0
	for it in list:
		total += float(it[1])
	var x := x01 * total
	for it in list:
		x -= float(it[1])
		if x <= 0.0:
			return it
	return list[0]

## A broadleaf's colour this season: Vector2(place on the leaf ramp, how far it has turned): see RAMP_GLSL. Groves
## lean one colour (a slow noise over the land), each plant strays from its grove (pj, pj2 = the plant's own two
## numbers 0..1), about one in nine is late and still green, toward the snow everything goes russet, on the dry
## steppe dull gold. lo / hi = the kind's own stretch of the ramp (a birch only goes yellow to gold).
func _turned(p: Vector2, pj: float, pj2: float, cold: float, dry: float, lo: float, hi: float) -> Vector2:
	var gn: float = clampf(0.5 + _patch.get_noise_2d(p.x * S, p.y * S) * 1.2, 0.0, 1.0)
	if pj2 < 0.11 and cold < 0.12 and dry < 0.3:
		# return Vector2(0.02 + 0.14 * pj, 0.7 + 0.3 * pj)
		# 2026-12-22 (look pass): the few still-green ones are a deep late-autumn green all the way (at 0.7 a third
		# of the model's summer lime showed through: the lime trees and bushes the owner's pictures still had).
		return Vector2(0.02 + 0.16 * pj, 0.94 + 0.06 * pj)
	var hue: float = lerpf(lo, hi, clampf(0.5 + (gn - 0.5) * 0.6 + (pj - 0.5) * 1.0, 0.0, 1.0))
	hue = lerpf(hue, 0.97, smoothstep(0.06, 0.42, cold) * 0.75)
	hue = lerpf(hue, 0.32, dry * 0.8)
	return Vector2(hue, 0.88 + 0.12 * pj2)

## The plants and rocks, from the map seed (same seed = same forest), one MultiMesh per model per 32 m cell so far
## cells drop out by distance. Each cell is a grove of two tree kinds. Since 2026-12-16 a cell is built only when the
## wolf comes near it (_stream -> _build_cell); what every cell needs is worked out once here.
var _scn := {}
func _build_scenery(t) -> void:
	var e = game.engine
	var snowy_all: bool = t.snowy
	var bio_all: Dictionary = BIOMES[_type()]
	var rocks_all := ["Rock_Snow_1", "Rock_Snow_2", "Rock_Snow_3"] if snowy_all else ["Rock_1", "Rock_2", "Rock_3", "Rock_4", "Rock_5", "Rock_6", "Rock_Moss_1", "Rock_Moss_2", "Rock_Moss_3"]
	var bushes_all := ["Bush_Snow_1", "Bush_Snow_2"] if snowy_all else ["Bush_1", "Bush_2"]   # BushBerries_1 is kept for the real berry bushes (the extras)
	var dry := _type() == "badlands"
	_warm = dry
	if dry:
		rocks_all = ["Rock_1", "Rock_2", "Rock_3", "Rock_4", "Rock_5", "Rock_6"]
	# Open ground round the extras (2026-12-16): no tree in front of the cave's mouth, an old kill or a find.
	var clear_spots: Array = []
	for pl in e.places:
		if str(pl.kind) == "cave":
			clear_spots.append([pl.p, 700.0])
		elif str(pl.kind) == "bear":
			clear_spots.append([pl.p, 750.0])
		elif str(pl.id).begins_with("site_"):
			# People's places (2026-12-16): the yard, the camp, the bridge ends kept open.
			clear_spots.append([pl.p, {"farm": 1500.0, "pasture": 900.0, "cabin": 650.0, "mill": 650.0, "camp": 650.0, "tower": 420.0, "bridge": 900.0, "lighthouse": 900.0, "hut": 650.0, "wreck": 900.0, "beacon": 420.0, "hermitage": 640.0, "whale": 700.0}.get(str(pl.kind), 500.0)])
		elif CLEAR_R.has(str(pl.kind)):
			clear_spots.append([pl.p, float(CLEAR_R[str(pl.kind)])])   # the big land's places (2026-12-16)
	if e.wild != null:
		for th in e.wild.things:
			clear_spots.append([th.p, 220.0])
	for cc in e.carcasses:
		clear_spots.append([cc.p, 320.0])
	for bb in e.berries:
		clear_spots.append([bb.p, 240.0])
	for fd in e.finds:
		clear_spots.append([fd.p, 220.0])
	_scn = {"snowy_all": snowy_all, "bio_all": bio_all, "rocks_all": rocks_all, "bushes_all": bushes_all, "dry": dry, "clear_spots": clear_spots}

## One scenery cell (cc in CELL_M squares) into its own node.
func _build_cell(cc: Vector2i) -> void:
	var t = game.engine.terrain
	var e = game.engine
	var snowy_all: bool = _scn.snowy_all
	var bio_all: Dictionary = _scn.bio_all
	var rocks_all: Array = _scn.rocks_all
	var bushes_all: Array = _scn.bushes_all
	var dry: bool = _scn.dry
	var clear_spots: Array = _scn.clear_spots
	var cell := CELL_M / S
	var cx := cc.x
	var cy := cc.y
	var node := Node3D.new()
	land.add_child(node)
	_cells[cc] = node
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(cx, cy, int(e.seed_used) + 4242))
	var far := {}      # big rocks: the whole cell, drawn to the view distance
	var trees := {}    # trees: full models near, stand-ins far, by quarter cell (_trees)
	var near := {}
	var o := Vector2(cx, cy) * cell
	# The open world's North (2026-12-16): a snowy cell takes the tundra's trees, snow rocks and bushes.
	# var snowy: bool = snowy_all or float(t.snow_at(o + Vector2(cell, cell) * 0.5)) > 0.5
	# var bio: Dictionary = bio_all if (snowy_all or not snowy) else BIOMES.tundra
	# var rocks: Array = rocks_all if (snowy_all or not snowy) else ["Rock_Snow_1", "Rock_Snow_2", "Rock_Snow_3"]
	# var bushes: Array = bushes_all if (snowy_all or not snowy) else ["Bush_Snow_1", "Bush_Snow_2"]
	# var grove := [_pick(r, bio.trees), _pick(r, bio.trees)]
	# 2026-12-22: snow is decided plant by plant (the snow at its own spot, a little luck added), not for the whole
	# 32 m cell: the snow line was a staircase of cells. The dice are thrown exactly as before (two throws for the
	# grove here, the same throws per plant below), so every plant stands where it stood; a throw is only read
	# against the snowy list or the green one (_pick_at).
	var sea: bool = _season
	# The Saltwind Shore (2026-12-28): a cell that reaches into it asks each plant's spot for sand and salt marsh.
	# No extra dice are thrown for it (the seam's cells hold old ground too, and every plant there keeps its place).
	var shore: bool = "shore_rows" in t and int(t.shore_rows) > 0 and o.y + cell >= float(t.shore_y0) * float(t.CELL)
	# The Far Isles (2026-12-29): out there every spot is "by the water", so no willows; no tree or grass on bare rock.
	var far_y: float = float(t.far_y0) * float(t.CELL) if (shore and "far_rows" in t and int(t.far_rows) > 0) else INF
	var snow_rocks := ["Rock_Snow_1", "Rock_Snow_2", "Rock_Snow_3"]
	var snow_bushes := ["Bush_Snow_1", "Bush_Snow_2"]
	var gx0 := r.randf()
	var gx1 := r.randf()
	var spots: Array = []
	var cell_r := Rect2(o, Vector2(cell, cell))
	for cs in clear_spots:
		if cell_r.grow(float(cs[1])).has_point(cs[0]):
			spots.append(cs)
	# Trees on a ~4.5 m grid: a wood you can run through.
	var tg := cell / 7.0
	for gy in 7:
		for gx in 7:
			var p := o + (Vector2(gx, gy) + Vector2(r.randf(), r.randf())) * tg
			var roll := r.randf()
			var k := r.randf()
			# var kind: Array = grove[0] if k < 0.6 else (grove[1] if k < 0.9 else _pick(r, bio.trees))
			var kx: float = gx0 if k < 0.6 else (gx1 if k < 0.9 else r.randf())
			var sc := r.randf_range(0.68, 1.05)
			var yaw := r.randf() * TAU
			var tint := r.randf_range(0.82, 1.08)
			if not _clear(t, p, 0.06, 0.3) or _in_spots(spots, p):
				continue
			# The beach and the first dunes: no tree stands in the salt spray (the sea counted as water to grow
			# willows by, and a few stood in the surf).
			var on_sand: bool = shore and float(t.sand_at(p)) > 0.3
			if on_sand and float(t.coast_at(p)) > -0.15:
				continue
			var isle: bool = p.y >= far_y
			if isle and (float(t.rock_at(p)) > 0.25 or float(t.coast_at(p)) > -0.2):
				continue
			var snowy: bool = snowy_all or float(t.snow_at(p)) + (fposmod(yaw * 3.3, 1.0) - 0.5) * 0.3 > 0.5
			var bio: Dictionary = bio_all if (snowy_all or not snowy) else BIOMES.tundra
			var kind: Array = _pick_at(kx, bio.trees)
			var kn: String = str(kind[0])
			var kh: float = float(kind[2])
			if shore and float(t.sand_at(p)) > 0.3:
				# The dunes' own trees: low wind-bent pines (no broadleaf roots in sand).
				kn = ["PineTree_5", "PineTree_1", "PineTree_3"][int(yaw * 7.0) % 3]
				kh = 6.2
			elif isle and fposmod(yaw * 5.3, 1.0) < 0.5:
				# The islands' woods: half of it wind-cut pine, lower than the mainland's.
				kn = ["PineTree_5", "PineTree_2", "PineTree_3", "PineTree_4"][int(yaw * 7.0) % 4]
				kh = 7.4
			var hue := 0.0
			var au := 0.0
			var wil := Vector2.ZERO
			if sea and not snowy:
				# The season: broadleaves blaze in the warm lands, some already bare; more bare ones and russet toward
				# the snow and on the steppe; pines stay deep green, frosted near the snow.
				var cold: float = cold_at(p)
				var dryt: float = dry_at(p)
				var pj: float = fposmod(tint * 53.7 + yaw * 1.37, 1.0)
				var pj2: float = fposmod(yaw * 7.13 + roll * 31.0, 1.0)
				if dryt > 0.5 and pj < 0.3:
					continue   # the steppe: fewer trees
				wil = _turned(p, pj, pj2, cold, dryt, 0.1, 0.42)
				# 2026-12-23: toward the snow the broad flat-crowned trees give way to pines and birches (their
				# crowns are slabs, which read as brown tables once the leaves turn russet against the white).
				if kn.begins_with("CommonTree") and pj < smoothstep(0.2, 0.55, cold) * 0.85:
					if pj2 < 0.6:
						kn = ["PineTree_1", "PineTree_4", "PineTree_5"][int(pj2 * 40.0) % 3]
						kh = 8.5
					else:
						kn = ["BirchTree_1", "BirchTree_2", "BirchTree_3"][int(pj2 * 40.0) % 3]
						kh = 7.8
				if kn.begins_with("PineTree"):
					au = -smoothstep(0.15, 0.5, cold) * 0.45
					# tint *= 0.86   # deep green beside the turned leaves
					tint *= 0.74   # (look pass 2026-12-22: 0.86 still read as summer green in the sun)
				elif pj2 > 1.0 - (0.03 + smoothstep(0.08, 0.5, cold) * 0.7 + dryt * 0.5):
					kn = "BirchTree_Dead_1" if kn.begins_with("Birch") else ("CommonTree_Dead_1" if pj < 0.5 else "CommonTree_Dead_2")
					kh *= 0.88
				else:
					# var tv: Vector2 = _turned(p, pj, pj2, cold, dryt, 0.2, 0.52) if kn.begins_with("Birch") else _turned(p, pj, pj2, cold, dryt, 0.3, 0.98)
					# 2026-12-22 (look pass): birches reach into orange, the others lean to orange and red (the Westwood
					# read as mostly yellow).
					var tv: Vector2 = _turned(p, pj, pj2, cold, dryt, 0.26, 0.68) if kn.begins_with("Birch") else _turned(p, pj, pj2, cold, dryt, 0.44, 1.0)
					hue = tv.x
					au = tv.y
			var fo: float = t.forest_at(p)
			var near_water: bool = not t.frozen and maxf(maxf(t.water0_at(p + Vector2(380, 0)), t.water0_at(p - Vector2(380, 0))), maxf(t.water0_at(p + Vector2(0, 380)), t.water0_at(p - Vector2(0, 380)))) > 0.1
			if on_sand or isle:
				near_water = false
			if near_water and (bio.water as Array).size() > 0 and roll < 0.3:
				_add(trees, str(bio.water[int(k * 97.0) % (bio.water as Array).size()]), to3(p, -0.15), 6.5 * sc, yaw, tint, 1.0, wil.x, wil.y * 0.85)
			# elif roll < fo * 0.72 or roll < 0.012:
			elif roll < fo * 0.72 or roll < (0.004 if isle else 0.012):
				_add(trees, kn, to3(p, -0.15), kh * sc, yaw, tint, 1.0, hue, au)
	# Rocks, logs, bushes and ground cover on a ~2 m grid.
	var ug := cell / 16.0
	for gy in 16:
		for gx in 16:
			var p := o + (Vector2(gx, gy) + Vector2(r.randf(), r.randf())) * ug
			var roll := r.randf()
			var v := r.randi()
			var sc := r.randf_range(0.75, 1.3)
			var yaw := r.randf() * TAU
			var tint := r.randf_range(0.8, 1.1)
			if p.x < 40.0 or p.y < 40.0 or p.x > t.world.x - 40.0 or p.y > t.world.y - 40.0:
				continue
			var snowy: bool = snowy_all or float(t.snow_at(p)) + (fposmod(yaw * 3.3, 1.0) - 0.5) * 0.3 > 0.5
			var rocks: Array = rocks_all if (snowy_all or not snowy) else snow_rocks
			var bushes: Array = bushes_all if (snowy_all or not snowy) else snow_bushes
			var turn: bool = sea and not snowy
			var cold: float = cold_at(p) if turn else 0.0
			var dryk: float = dry_at(p) if turn else 0.0
			var pj: float = fposmod(tint * 53.7 + yaw * 1.37, 1.0)
			var pj2: float = fposmod(yaw * 7.13 + roll * 31.0, 1.0)
			var w: float = t.water0_at(p)   # 2026-12-29: as the land was made, not the tide's
			if w >= 0.03:
				if t.frozen or snowy:
					continue
				if shore and float(t.coast_at(p)) > -0.012:
					continue   # the sea: no reeds in the surf, no lily pads on the waves
				if w < 0.22 and roll < 0.4 and t.trail_at(p) < 0.3:
					# reeds in the shallows (their green comes from the leaf ramp since 2026-12-22, not from the shared
					# material: that was set once, by the first map's type, and stuck for every later map)
					_add(near, "Wheat", to3(p, -0.1), 1.25 * sc, yaw, tint, 1.0, 0.2 + 0.1 * pj if turn else 0.06, 0.85 if turn else 1.0)
				elif w > 0.55 and roll < 0.035 and water_y(p) > -INF:
					var q := to3(p)
					q.y = water_y(p) + 0.02
					_add(near, "Lilypad", q, 0.16 * sc, yaw, tint, 1.0, 0.18, 0.55 if turn else 0.0)
				continue
			if not _clear(t, p, 0.1, 0.3) or _in_spots(spots, p):
				continue
			if p.y >= far_y and float(t.rock_at(p)) > 0.4:
				# Bare sea rock: loose boulders on the shelves, thrift in the cracks, nothing on the sheer faces.
				if float(t.slope_at(p)) < 0.07:
					if float(t.coast_at(p)) > -0.03 and roll > 0.8:
						# weed on the wet rock at the water's edge
						_add(near, ["Plant_3", "Plant_1"][v % 2], to3(p, -0.05), 0.16 * sc, yaw, 0.42 + 0.2 * pj, 2.4, 0.04 * pj, 1.0)
					elif roll < 0.012:
						_add(far, rocks[v % rocks.size()], to3(p, -0.3), 0.7 + 1.5 * pj, yaw, tint * 0.85)
					elif roll < 0.05:
						_add(near, rocks[v % rocks.size()], to3(p, -0.12), 0.25 + 0.4 * pj, yaw, tint * 0.85)
					elif roll < 0.075:
						_add(near, "Flowers", to3(p, -0.04), 0.32 * sc, yaw, 1.0, 1.4)
				continue
			if p.y >= far_y and float(t.sand_at(p)) < 0.3 and float(t.forest_at(p)) < 0.3 and float(t.slope_at(p)) <= 0.06:
				# The islands' open ground: heather in low clumps and thrift on the moor, short turf and flowers
				# on the bird isle (no tall meadow grass out here in the wind).
				var hk0: float = t.heath_at(p)
				if hk0 > 0.75:
					if roll < 0.05:
						_add(near, bushes[v % bushes.size()], to3(p, -0.22), 0.42 * sc, yaw, tint * 0.8, 1.3, 0.62 + 0.3 * pj, 0.95)
					elif roll < 0.2:
						_add(near, "Grass_Short", to3(p, -0.05), 0.3 * sc, yaw, tint, 3.0, 0.12, 0.6)
					elif roll < 0.235:
						_add(near, "Flowers", to3(p, -0.04), 0.4 * sc, yaw, 1.0, 1.4)
					continue
				elif hk0 > 0.3:
					if roll < 0.26:
						_add(near, "Grass_Short", to3(p, -0.05), 0.26 * sc, yaw, tint, 3.0, 0.02, 0.25)
					elif roll < 0.31:
						_add(near, "Flowers", to3(p, -0.04), 0.36 * sc, yaw, 1.0, 1.4)
					elif roll < 0.316:
						_add(far, rocks[v % rocks.size()], to3(p, -0.3), 0.6 + 1.0 * pj, yaw, tint)
					continue
			if shore:
				var sand_k: float = t.sand_at(p)
				if sand_k > 0.45:
					# Sand. Up on the dunes: marram grass in pale tufts, a low bush here and there. Down the beach:
					# bare, but for bleached driftwood and a stone now and then.
					var cs0: float = t.coast_at(p)
					if cs0 < -0.1:
						if roll < 0.14:
							_add(near, "Wheat", to3(p, -0.08), 0.8 * sc, yaw, tint, 1.0, 0.22 + 0.1 * pj, 0.8)
						elif roll < 0.17:
							_add(near, "Grass_Short", to3(p, -0.05), 0.32 * sc, yaw, tint, 3.0, 0.2, 0.75)
						elif roll < 0.176:
							_add(near, bushes[v % bushes.size()], to3(p, -0.15), 0.8 * sc, yaw, tint * 0.9, 1.0, 0.1, 0.9)
					elif roll < 0.004:
						_add(far, rocks[v % rocks.size()], to3(p, -0.35), 0.5 + 0.9 * pj, yaw, tint)
					elif roll < 0.011:
						_add(near, ["WoodLog", "TreeStump"][v % 2], to3(p, -0.04), 0.42 * sc, yaw, 1.35)
					elif cs0 > -0.052 and cs0 < -0.03 and roll < 0.3:
						# The wrack line (look pass 2026-12-29): dark weed the last high tide left along the top
						# of the wet sand, on every beach.
						_add(near, ["Plant_3", "Plant_1", "Grass_Short"][v % 3], to3(p, -0.06), [0.13, 0.15, 0.1][v % 3] * sc, yaw, 0.42 + 0.2 * pj, 2.6, 0.04 * pj, 1.0)   # (the plant's own green read as ferns on the sand, the ramp's red-brown end as blood: its dark olive end, and small)
					continue
				if float(t.salt_at(p)) > 0.45:
					# Salt marsh: rushes and tussocks thick underfoot, sea lavender in drifts.
					if roll < 0.2:
						_add(near, "Wheat", to3(p, -0.1), 1.0 * sc, yaw, tint, 1.0, 0.14 + 0.12 * pj, 0.85)
					elif roll < 0.37:
						_add(near, ["Grass", "Grass_2"][v % 2], to3(p, -0.05), 0.6 * sc, yaw, tint, 3.0, 0.08 + 0.24 * pj, 0.8)
					elif roll < 0.4:
						_add(near, "Flowers", to3(p, -0.04), 0.5 * sc, yaw, 1.0, 1.4)
					elif roll < 0.41:
						_add(near, bushes[v % bushes.size()], to3(p, -0.1), 0.9 * sc, yaw, tint, 1.0, 0.3, 0.9)
					continue
			var fo: float = t.forest_at(p)
			var slope: float = t.slope_at(p)
			var by_cliff: bool = maxf(maxf(t.slope_at(p + Vector2(0, -150)), t.slope_at(p + Vector2(0, 150))), maxf(t.slope_at(p + Vector2(150, 0)), t.slope_at(p + Vector2(-150, 0)))) > 0.1
			if by_cliff and roll < 0.3:
				var big := r.randf() < 0.35
				_add(far if big else near, rocks[v % rocks.size()], to3(p, -0.25), (r.randf_range(1.3, 2.6) if big else r.randf_range(0.4, 1.0)), yaw, tint)
			elif slope > 0.06:
				continue
			elif roll < 0.006:
				_add(far, rocks[v % rocks.size()], to3(p, -0.3), r.randf_range(1.0, 2.0), yaw, tint)
			elif fo > 0.3:
				if roll < 0.03:
					_add(near, ["WoodLog", "WoodLog_Moss", "TreeStump", "TreeStump_Moss"][v % 4] if not snowy else ["WoodLog_Snow", "TreeStump_Snow"][v % 2], to3(p, -0.05), 0.55 * sc, yaw, 1.0)
				elif roll < 0.09:
					var tb: Vector2 = _turned(p, pj, pj2, cold, dryk, 0.25, 0.95) if turn else Vector2.ZERO
					_add(near, bushes[v % bushes.size()], to3(p, -0.1), 1.0 * sc, yaw, tint, 1.0, tb.x, tb.y)
				elif roll < 0.2 and not snowy:
					# ferns: bracken goes rust in autumn
					var tf: Vector2 = _turned(p, pj, pj2, cold, dryk, 0.35, 1.0) if turn else Vector2.ZERO
					_add(near, ["Plant_1", "Plant_3", "Plant_3"][v % 3], to3(p, -0.05), 0.55 * sc, yaw, tint, 1.0, tf.x, tf.y * 0.9)
			elif fo > 0.05 and roll < 0.1:
				var tb2: Vector2 = _turned(p, pj, pj2, cold, dryk, 0.25, 0.95) if turn else Vector2.ZERO
				_add(near, bushes[v % bushes.size()], to3(p, -0.1), 1.1 * sc, yaw, tint, 1.0, tb2.x, tb2.y)
			elif not snowy:
				if dry:
					if roll < 0.12:
						_add(near, "Wheat", to3(p, -0.08), 0.7 * sc, yaw, tint)   # dry grass
				elif roll < 0.34:
					if turn and cold > 0.25 and pj < smoothstep(0.25, 0.5, cold) * 0.6:
						continue   # by the snow the grass is thin
					# the season: olive and straw grass, gold on the steppe (with tufts of dry grass), frosted by the snow
					var tgc: Vector2 = _turned(p, pj, 1.0, cold, dryk, 0.04, 0.34) if turn else Vector2.ZERO
					tgc.x = minf(tgc.x, 0.36)   # grass goes straw, never red
					if turn and cold > 0.2 and pj2 > 0.5:
						tgc = Vector2(0.2, -0.55 * smoothstep(0.2, 0.5, cold))
					if turn and dryk > 0.5 and pj2 < 0.3:
						_add(near, "Wheat", to3(p, -0.08), 0.7 * sc, yaw, tint)
					else:
						_add(near, ["Grass", "Grass_2", "Grass_Short", "Grass_Short"][v % 4], to3(p, -0.05), [0.55, 0.65, 0.3, 0.3][v % 4] * sc, yaw, tint, 3.0, tgc.x, tgc.y * 0.9)
				elif roll < 0.385:
					if turn and pj > 0.4:
						continue   # late in the year: few flowers left
					_add(near, ["Flowers", "Flowers", "Plant_5"][v % 3], to3(p, -0.04), [0.5, 0.5, 0.45][v % 3] * sc, yaw, 1.0, 1.4)
	_trees(trees, node)
	for name in far.keys():
		_multi(name, far[name], vis_far, true, node)
	for name in near.keys():
		var items: Array = near[name]
		if cover_k < 1.0 and (str(name).begins_with("Grass") or str(name).begins_with("Flowers") or str(name).begins_with("Plant")):
			# Display quality Low: fewer grass tufts and flowers (every plant keeps its place; some are left out).
			items = []
			for ii in (near[name] as Array).size():
				if fposmod(float(ii) * 0.618034, 1.0) < cover_k:
					items.append(near[name][ii])
		_multi(name, items, vis_near, false, node)
	for pr in _cell_props.get(cc, []):
		if str(pr[0]).begins_with("@"):
			_poi_special(str(pr[0]), pr[1], float(pr[3]), node)
		else:
			_prop(str(pr[0]), pr[1], float(pr[2]), float(pr[3]), node)
static func _in_spots(spots: Array, p: Vector2) -> bool:
	for cs in spots:
		if p.distance_to(cs[0]) < float(cs[1]):
			return true
	return false

## One plant for a cell's list: [where, height m, turn, brightness, width factor].
## 2026-12-22: + [place on the season's leaf ramp, how far turned] (0, 0 = the model's own green; see RAMP_GLSL).
func _add(by: Dictionary, name: String, at: Vector3, hgt: float, yaw: float, tint: float, wide: float = 1.0, hue: float = 0.0, turned: float = 0.0) -> void:
	if not by.has(name):
		by[name] = []
	by[name].append([at, hgt, yaw, tint, wide, hue, turned])

## One MultiMesh of `mesh` for a list of plants. `rel` = the mesh's own place inside its model.
func _fill(mesh: Mesh, items: Array, k: float, rel: Transform3D, tiered: bool = false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true   # r = the plant's foot height, a = 1 (the leaf shader's sway); g, b = its season colour
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		var it: Array = items[i]
		var sc: float = it[1] * k
		var wd: float = it[4]
		var b := Basis(Vector3.UP, it[2]).scaled(Vector3(sc * wd, sc, sc * wd))
		mm.set_instance_transform(i, Transform3D(b, it[0]) * rel)
		var v: float = it[3]
		var gk := 0.96 + 0.08 * fposmod(v * 7.0, 1.0)
		mm.set_instance_color(i, Color(v, v * gk * 0.88, v * 0.5) if _warm else Color(v, v * gk, v * 0.94))
		# mm.set_instance_custom_data(i, Color((it[0] as Vector3).y, float(it[5]) if it.size() > 5 else 0.0, float(it[6]) if it.size() > 6 else 0.0, 1.0))
		mm.set_instance_custom_data(i, Color((it[0] as Vector3).y, float(it[5]) if it.size() > 5 else 0.0, float(it[6]) if it.size() > 6 else 0.0, 2.0 if tiered else 1.0))   # a = 2: a tree in tiers (TIER_GLSL)
	return mm

## box (trees only): the two tiers of a tree group share it, so both measure the same distance to the camera and
## one shows exactly where the other stops.
func _multi(name: String, items: Array, vis: float, shadows: bool, parent: Node3D = null, box: AABB = AABB(), tiered: bool = false) -> void:
	var src := _scene(name)
	if src == null or items.is_empty():
		return
	var k: float = _norm.get(name + ":h", 1.0)
	for mi in _meshes(src):
		var mmi := MultiMeshInstance3D.new()
		# mmi.multimesh = _fill(mi[0], items, k, mi[1])
		mmi.multimesh = _fill(mi[0], items, k, mi[1], tiered)
		if _keeps_detail(name):
			mmi.lod_bias = 16.0
		mmi.visibility_range_end = vis
		mmi.visibility_range_end_margin = 6.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED   # fading made the whole forest see-through
		if box.size.y > 0.0:
			mmi.custom_aabb = box
			mmi.visibility_range_end_margin = TIER_MARGIN
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(parent if parent != null else land).add_child(mmi)

## Trees in two tiers (2026-12-22, the speed pass). A tree model is 1,500-2,900 triangles and a wood has over a
## thousand in view, each drawn again into the shadow sheets. Now: nearer than tree_near the full model, without a
## shadow of its own; beyond it a stand-in shape of about a hundred triangles (_stand_in: same outline, same colours),
## out to the view distance; and the near trees' shadows are thrown by the same stand-in shapes. Trees are grouped
## by quarter cell (SUB_M), so the change comes a few trees at a time.
const TIER_MARGIN := 2.0
const TIER_REACH := 11.5        # half the diagonal of a tree square's box (16 + 12 m wide), a little over
var _tier_a := 100000.0         # trees switch between this and TIER_BAND further (set by _trees, sent to the shaders)
var _tier_mats: Array = []      # the shader materials that switch trees (they get cam_at every frame)
var _tier_sent := -1.0
func _tier_tick() -> void:
	# The window on the wolf (see_keep): every plant, rock and trunk material knows where the wolf is.
	if game != null and game.engine != null and game.engine.hero != null:
		var hw: Vector3 = to3(game.engine.hero.p, 0.55)
		for m in _surf_mats:
			if is_instance_valid(m):
				(m as ShaderMaterial).set_shader_parameter("hero_at", hw)
	if gfx_q <= 0 or cam == null:
		return
	var cp: Vector3 = cam.global_position
	var retier: bool = absf(_tier_sent - _tier_a) > 0.01
	_tier_sent = _tier_a
	for m in _tier_mats:
		(m as ShaderMaterial).set_shader_parameter("cam_at", cp)
		if retier:
			(m as ShaderMaterial).set_shader_parameter("tier_a", _tier_a)

func _trees(by: Dictionary, parent: Node3D) -> void:
	for name in by.keys():
		var si: Array = _stand_in(str(name))
		if si.is_empty():
			_multi(str(name), by[name], vis_far, true, parent)
			continue
		var subs := {}
		for it in by[name]:
			var at: Vector3 = it[0]
			var key := Vector2i(floori(at.x / SUB_M), floori(at.z / SUB_M))
			if not subs.has(key):
				subs[key] = []
			(subs[key] as Array).append(it)
		var k: float = _norm.get(str(name) + ":h", 1.0)
		for key in subs.keys():
			var its: Array = subs[key]
			var lo := INF
			var hi := -INF
			for it in its:
				lo = minf(lo, (it[0] as Vector3).y)
				hi = maxf(hi, (it[0] as Vector3).y + float(it[1]))
			var box := AABB(Vector3(float(key.x) * SUB_M - 6.0, lo - 1.5, float(key.y) * SUB_M - 6.0), Vector3(SUB_M + 12.0, hi - lo + 4.0, SUB_M + 12.0))
			var near_m: float = minf(tree_near, vis_far - 8.0)
			# _multi(str(name), its, near_m, false, parent, box)
			# var mm := _fill(si[0], its, k, Transform3D.IDENTITY)
			# 2026-12-22 (look pass), Medium and up: the trees of a square switch one by one (TIER_GLSL). The square's
			# two tiers overlap by the band plus the square's own half-width each way (the engine measures to the
			# square's middle, the shader to each tree), so a tree is always in a tier that is being drawn.
			var tiered: bool = gfx_q > 0
			var far_from: float = near_m
			if tiered:
				_tier_a = near_m - TIER_BAND - 4.0   # a little nearer than the old switch: the full models are drawn across the whole band
				far_from = maxf(4.0, _tier_a - TIER_REACH)
				near_m = _tier_a + TIER_BAND + TIER_REACH
			_multi(str(name), its, near_m, false, parent, box, tiered)
			var mm := _fill(si[0], its, k, Transform3D.IDENTITY, tiered)
			var far_i := MultiMeshInstance3D.new()
			far_i.multimesh = mm
			far_i.material_override = si[1]
			far_i.custom_aabb = box
			# far_i.visibility_range_begin = near_m
			far_i.visibility_range_begin = far_from
			far_i.visibility_range_begin_margin = TIER_MARGIN
			far_i.visibility_range_end = vis_far
			far_i.visibility_range_end_margin = 6.0
			far_i.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			parent.add_child(far_i)
			if _shadows:
				var hull := MultiMeshInstance3D.new()
				hull.multimesh = mm
				hull.material_override = _hull_mat()
				hull.custom_aabb = box
				hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				hull.visibility_range_end = near_m
				hull.visibility_range_end_margin = TIER_MARGIN
				hull.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				parent.add_child(hull)

func _hull_mat() -> ShaderMaterial:
	if not _mats.has("hull"):
		_mats["hull"] = _shader_mat("hull", HULL_SHADER)
	return _mats["hull"]

## A tree's stand-in for the far tier: [ArrayMesh, material], or [] when the model gets none (then it is drawn whole
## at every distance, as before). Made once per model from the model's own corners:
## - a tree in leaf: the crown (leaves and snow) is cut into FAR_RINGS levels; at each level the furthest corner in
##   each of FAR_SIDES directions round the crown's middle gives a ring, the rings are skinned and capped: a pine
##   comes out a cone with its tiers, a broadleaf a lumpy ball, a willow a dome; a five-sided trunk goes under it;
## - a bare tree: the model's own coarsest ready-made level of detail of the wood (the import made it).
## The leaf colour, the shade of each ring and how much of it is snow ride in the UVs (FAR_SHADER).
# const FAR_RINGS := 7
const FAR_SLICES := 26
const FAR_RINGS_MAX := 13
const FAR_SIDES := 6
var _far := {}

static func _is_tree(name: String) -> bool:
	return name.contains("Tree") or name.begins_with("Willow")

func _stand_in(name: String) -> Array:
	if _far.has(name):
		return _far[name]
	var out: Array = []
	var src := _scene(name)
	if src != null and _is_tree(name):
		out = _make_stand_in(src)
	_far[name] = out
	return out

func _make_stand_in(src: Node3D) -> Array:
	var crown := PackedVector3Array()
	var c_leaf := PackedFloat32Array()    # per crown corner: 1 leaf, 0 snow
	var c_shade := PackedFloat32Array()
	var wood_v := PackedVector3Array()
	var tint := Color(0.3, 0.5, 0.2)
	var tint_n := 0
	var tint_shade := 1.0
	var wood_c := Color(0, 0, 0)
	var wood_n := 0
	var leaf_n := 0
	var solids: Array = []
	for mi in _meshes(src):
		var mesh: Mesh = mi[0]
		var xf: Transform3D = mi[1]
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m == null or not m.has_meta("swk"):
				continue
			var kind: String = str(m.get_meta("swk"))
			var col: Color = m.get_meta("swc")
			var vs: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			if kind == "leaf" or kind == "snow":
				var sh: float = float(m.get_meta("sws", 1.0))
				for v in vs:
					crown.append(xf * v)
					c_leaf.append(1.0 if kind == "leaf" else 0.0)
					c_shade.append(sh)
				if kind == "leaf":
					leaf_n += vs.size()
					if vs.size() > tint_n:
						tint_n = vs.size()
						tint = col
						tint_shade = sh
			if kind != "leaf":
				solids.append([mesh, s, xf, kind == "snow"])
			if kind == "solid":
				for v in vs:
					wood_v.append(xf * v)
				wood_c += col * float(vs.size())
				wood_n += vs.size()
	if wood_n > 0:
		wood_c = wood_c / float(wood_n)
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var smooth := true
	if leaf_n < 60:
		smooth = false
		if not _bare_shape(solids, verts, uv, uv2, idx):
			return []
	else:
		_crown_shape(crown, c_leaf, c_shade, tint_shade, wood_v, verts, uv, uv2, idx)
	if idx.size() < 12:
		return []
	# Faceted, like the models: every triangle gets its own three corners and its own normal (a face shows from the
	# side its corners run clockwise). The normal leans a little outward from the smooth one so the facets read
	# without the hard glitter a bare flat normal gives on so few faces.
	var smooth_n := PackedVector3Array()
	smooth_n.resize(verts.size())
	for i in range(0, idx.size(), 3):
		var n0: Vector3 = (verts[idx[i + 2]] - verts[idx[i]]).cross(verts[idx[i + 1]] - verts[idx[i]])
		for j in 3:
			smooth_n[idx[i + j]] += n0
	var fv := PackedVector3Array()
	var fn := PackedVector3Array()
	var fuv := PackedVector2Array()
	var fuv2 := PackedVector2Array()
	for i in range(0, idx.size(), 3):
		var nf: Vector3 = (verts[idx[i + 2]] - verts[idx[i]]).cross(verts[idx[i + 1]] - verts[idx[i]]).normalized()
		for j in 3:
			var vi: int = idx[i + j]
			fv.append(verts[vi])
			var ns: Vector3 = smooth_n[vi].normalized() if smooth_n[vi].length() > 0.0 else nf
			fn.append((nf * 0.7 + ns * 0.3).normalized() if smooth else nf)
			fuv.append(uv[vi])
			fuv2.append(uv2[vi])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = fv
	arr[Mesh.ARRAY_NORMAL] = fn
	arr[Mesh.ARRAY_TEX_UV] = fuv
	arr[Mesh.ARRAY_TEX_UV2] = fuv2
	var mesh2 := ArrayMesh.new()
	mesh2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# var fm := _shader_mat("far", FAR_SHADER.replace("RAMP", RAMP_GLSL))
	var fm := _shader_mat("far2", _far_code())
	_tier_mats.append(fm)
	fm.set_shader_parameter("tier_a", _tier_a)
	fm.set_shader_parameter("tint", tint)
	fm.set_shader_parameter("shade", tint_shade)
	fm.set_shader_parameter("wood", wood_c)
	return [mesh2, fm]

## Adds a triangle so that it shows from the side `out` points to.
static func _tri(verts: PackedVector3Array, idx: PackedInt32Array, a: int, b: int, c: int, out: Vector3) -> void:
	if (verts[b] - verts[a]).cross(verts[c] - verts[a]).dot(out) > 0.0:
		idx.append_array(PackedInt32Array([a, c, b]))
	else:
		idx.append_array(PackedInt32Array([a, b, c]))

func _crown_shape(crown: PackedVector3Array, c_leaf: PackedFloat32Array, c_shade: PackedFloat32Array, main_shade: float, wood_v: PackedVector3Array,
		verts: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array) -> void:
	var y0 := INF
	var y1 := -INF
	for v in crown:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	# var hw: float = maxf((y1 - y0) / float(FAR_RINGS - 1), 0.0001)
	# Where the rings go: the crown's outline is measured in FAR_SLICES thin slices (how far out it reaches in each);
	# a ring goes at the foot, at the top, at every slice where the outline turns (a pine's tiers: out, in, out, in),
	# and between rings that would be far apart. (Evenly spaced rings made a pine a smooth teardrop.)
	var sh_h: float = maxf((y1 - y0) / float(FAR_SLICES), 0.0001)
	var axis := Vector2.ZERO
	for v in crown:
		axis += Vector2(v.x, v.z)
	axis /= float(maxi(crown.size(), 1))
	var prof := PackedFloat32Array()
	prof.resize(FAR_SLICES)
	prof.fill(-1.0)
	for v in crown:
		var bi: int = clampi(int((v.y - y0) / sh_h), 0, FAR_SLICES - 1)
		prof[bi] = maxf(prof[bi], Vector2(v.x, v.z).distance_to(axis))
	for i in FAR_SLICES:
		if prof[i] < 0.0:
			prof[i] = prof[i - 1] if i > 0 else 0.0
	var pmax := 0.0
	for i in FAR_SLICES:
		pmax = maxf(pmax, prof[i])
	var lv: Array = [0]
	for i in range(1, FAR_SLICES - 1):
		var up: bool = prof[i] >= prof[i - 1] and prof[i] >= prof[i + 1] and (prof[i] - minf(prof[i - 1], prof[i + 1])) > pmax * 0.07
		var dn: bool = prof[i] <= prof[i - 1] and prof[i] <= prof[i + 1] and (maxf(prof[i - 1], prof[i + 1]) - prof[i]) > pmax * 0.07
		if (up or dn) and i - int(lv[lv.size() - 1]) >= 1:
			lv.append(i)
	if int(lv[lv.size() - 1]) != FAR_SLICES - 1:
		lv.append(FAR_SLICES - 1)
	var gap_max: int = FAR_SLICES / 5
	var li := 0
	while li < lv.size() - 1:
		if int(lv[li + 1]) - int(lv[li]) > gap_max:
			lv.insert(li + 1, (int(lv[li]) + int(lv[li + 1])) / 2)
		else:
			li += 1
	while lv.size() > FAR_RINGS_MAX:
		# too many: drop the ring that changes the outline least
		var drop := 1
		var least := INF
		for i in range(1, lv.size() - 1):
			var ch: float = absf(prof[int(lv[i])] - (prof[int(lv[i - 1])] + prof[int(lv[i + 1])]) * 0.5)
			if ch < least:
				least = ch
				drop = i
		lv.remove_at(drop)
	var rings: int = lv.size()
	var hw: float = sh_h
	# Per ring: its middle, the reach in each direction, how much of it is leaf, its shade.
	var mid: Array = []
	var reach: Array = []
	var leaf: Array = []
	var shade: Array = []
	var got: Array = []
	var ring_y := PackedFloat32Array()
	for j in rings:
		var yj: float = y0 + sh_h * (float(lv[j]) + 0.5)
		ring_y.append(yj)
		var c := Vector2.ZERO
		var n := 0
		var lf := 0.0
		var sh := 0.0
		var pts: Array = []
		for i in crown.size():
			if absf(crown[i].y - yj) <= hw * 0.75:
				pts.append(i)
				c += Vector2(crown[i].x, crown[i].z)
				n += 1
				lf += c_leaf[i]
				sh += c_shade[i] * c_leaf[i]
		var rr := PackedFloat32Array()
		rr.resize(FAR_SIDES)
		rr.fill(0.0)
		if n > 0:
			c /= float(n)
			for i in pts:
				var d := Vector2(crown[i].x, crown[i].z) - c
				var k := int(fposmod(d.angle(), TAU) / TAU * FAR_SIDES) % FAR_SIDES
				rr[k] = maxf(rr[k], d.length())
			var mean := 0.0
			var cnt := 0
			for k in FAR_SIDES:
				if rr[k] > 0.0:
					mean += rr[k]
					cnt += 1
			mean = mean / float(maxi(cnt, 1))
			for k in FAR_SIDES:
				# An empty direction takes its neighbours' reach, pulled in; a spike is pulled toward the ring's mean.
				if rr[k] <= 0.0:
					rr[k] = maxf(rr[(k + 1) % FAR_SIDES], rr[(k + FAR_SIDES - 1) % FAR_SIDES]) * 0.6
					if rr[k] <= 0.0:
						rr[k] = mean * 0.6
				rr[k] = lerpf(rr[k], mean, 0.25) * 0.92
		mid.append(c)
		reach.append(rr)
		leaf.append(lf / float(maxi(n, 1)))
		shade.append((sh / maxf(lf, 0.001)) / maxf(main_shade, 0.01) if lf > 0.0 else 1.0)
		got.append(n > 0)
	# A level with nothing on it (a gap between two tiers): a thin waist between its neighbours.
	for j in rings:
		if not got[j]:
			var a := j
			while a > 0 and not got[a]:
				a -= 1
			var b := j
			while b < rings - 1 and not got[b]:
				b += 1
			mid[j] = ((mid[a] as Vector2) + (mid[b] as Vector2)) * 0.5
			var rr2 := PackedFloat32Array()
			rr2.resize(FAR_SIDES)
			for k in FAR_SIDES:
				rr2[k] = minf((reach[a] as PackedFloat32Array)[k], (reach[b] as PackedFloat32Array)[k]) * 0.35
			reach[j] = rr2
			leaf[j] = leaf[a]
			shade[j] = shade[a]
	var base := verts.size()
	for j in rings:
		var yj: float = ring_y[j]
		var pull := 1.0
		if j == 0 or j == rings - 1:
			pull = 0.8
		for k in FAR_SIDES:
			var ang: float = (float(k) + 0.5) / float(FAR_SIDES) * TAU
			var rk: float = (reach[j] as PackedFloat32Array)[k] * pull
			verts.append(Vector3((mid[j] as Vector2).x + cos(ang) * rk, yj, (mid[j] as Vector2).y + sin(ang) * rk))
			uv.append(Vector2(leaf[j], shade[j]))
			uv2.append(Vector2.ZERO)
	for j in rings - 1:
		for k in FAR_SIDES:
			var a := base + j * FAR_SIDES + k
			var b := base + j * FAR_SIDES + (k + 1) % FAR_SIDES
			var c := a + FAR_SIDES
			var d := b + FAR_SIDES
			var out: Vector3 = (verts[a] + verts[d]) * 0.5 - Vector3((mid[j] as Vector2).x, (verts[a].y + verts[d].y) * 0.5, (mid[j] as Vector2).y)
			_tri(verts, idx, a, b, c, out)
			_tri(verts, idx, b, d, c, out)
	# Caps: a point under the lowest ring and one over the highest.
	for top in [false, true]:
		var j: int = rings - 1 if top else 0
		var tip := verts.size()
		verts.append(Vector3((mid[j] as Vector2).x, y1 if top else y0, (mid[j] as Vector2).y))
		uv.append(Vector2(leaf[j], shade[j] * (1.0 if top else 0.8)))
		uv2.append(Vector2.ZERO)
		for k in FAR_SIDES:
			_tri(verts, idx, tip, base + j * FAR_SIDES + k, base + j * FAR_SIDES + (k + 1) % FAR_SIDES, Vector3.UP if top else Vector3.DOWN)
	# The trunk: five sides from the model's foot up into the crown, as thick as the wood at the foot.
	if wood_v.size() > 0:
		var wy0 := INF
		for v in wood_v:
			wy0 = minf(wy0, v.y)
		var top_y: float = y0 + (y1 - y0) * 0.3
		var band: float = maxf((y1 - wy0) * 0.12, 0.0001)
		var fc := Vector2.ZERO
		var fn := 0
		for v in wood_v:
			if v.y < wy0 + band:
				fc += Vector2(v.x, v.z)
				fn += 1
		if fn > 0 and top_y > wy0:
			fc /= float(fn)
			var fr := 0.0
			for v in wood_v:
				if v.y < wy0 + band:
					fr += Vector2(v.x, v.z).distance_to(fc)
			fr = fr / float(fn) * 0.9
			var tc: Vector2 = mid[1]
			var tb := verts.size()
			for lvl in 2:
				for k in 5:
					var ang2: float = float(k) / 5.0 * TAU
					var cc2: Vector2 = fc if lvl == 0 else fc.lerp(tc, 0.7)
					var rr3: float = fr if lvl == 0 else fr * 0.6
					verts.append(Vector3(cc2.x + cos(ang2) * rr3, wy0 if lvl == 0 else top_y, cc2.y + sin(ang2) * rr3))
					uv.append(Vector2(0.0, 1.0))
					uv2.append(Vector2(1.0, 0.0))
			for k in 5:
				var a2 := tb + k
				var b2 := tb + (k + 1) % 5
				var out2: Vector3 = (verts[a2] + verts[b2]) * 0.5 - Vector3(fc.x, verts[a2].y, fc.y)
				_tri(verts, idx, a2, b2, a2 + 5, out2)
				_tri(verts, idx, b2, b2 + 5, a2 + 5, out2)

## A bare tree's far shape: the wood (and snow) surfaces at the model's own coarsest level of detail that still has
## BARE_MIN triangles. False when the model carries none.
const BARE_MIN := 140
func _bare_shape(solids: Array, verts: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array) -> bool:
	for so in solids:
		# 2026-12-22 (look pass): the snow on a bare tree's branches is left out of its far shape. At the coarse
		# level the many small caps were merged into one flat plate on top of the trunk (far snowy trees looked like
		# tables); a bare tree far off now reads as bare branches.
		if bool(so[3]):
			continue
		var mesh: Mesh = so[0]
		var xf: Transform3D = so[2]
		var sd: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), int(so[1]))
		var lods: Array = sd.get("lods", [])
		var vcount: int = int(sd.get("vertex_count", 0))
		var best := PackedByteArray()
		var best_n := 0
		for l in lods:
			var bytes: PackedByteArray = l.get("index_data", PackedByteArray())
			var n: int = bytes.size() / (2 if vcount <= 65536 else 4) / 3
			if n >= BARE_MIN and (best_n == 0 or n < best_n):
				best = bytes
				best_n = n
		if best_n == 0:
			if bool(so[3]):
				continue   # a snow cap with no coarse level: left out
			return false
		var src_v: PackedVector3Array = mesh.surface_get_arrays(int(so[1]))[Mesh.ARRAY_VERTEX]
		var remap := {}
		var wide: bool = vcount > 65536
		for i in best_n * 3:
			var vi: int = best.decode_u32(i * 4) if wide else best.decode_u16(i * 2)
			if vi >= src_v.size():
				return false
			if not remap.has(vi):
				remap[vi] = verts.size()
				verts.append(xf * src_v[vi])
				uv.append(Vector2(0.0, 1.0))
				uv2.append(Vector2(0.0 if bool(so[3]) else 1.0, 0.0))
			idx.append(remap[vi])
	return idx.size() >= 12

## The den (a ring of big boulders, a log and a stump) and Howl Point (a tall rock with two at its foot).
func _build_places(t) -> void:
	var den: Vector2 = game.engine.den
	# On the big land the den is a hollow in a rock mound (wolf_pack_meet3d.gd): the boulder ring would stand in it.
	for i in (0 if not game.engine.hollows.is_empty() else 5):
		var a := TAU * i / 5.0 + 0.4
		_prop(("Rock_%d" % (1 + i % 3)) if _warm else ("Rock_Moss_%d" % (1 + i % 3)) if not t.snowy else ("Rock_Snow_%d" % (1 + i % 3)), den + Vector2.RIGHT.rotated(a) * 270.0, 1.7 + 0.5 * (i % 2), a)
	var out_k: float = 2.2 if not game.engine.hollows.is_empty() else 1.0   # outside the hollow's wall
	_prop("WoodLog_Snow" if t.snowy else "WoodLog_Moss", den + Vector2(150, -120) * out_k, 0.6, 0.8)
	_prop("TreeStump_Snow" if t.snowy else "TreeStump_Moss", den + Vector2(-170, 110) * out_k, 0.55, 2.0)
	await breath()
	var lm: Vector2 = game.engine.landmark
	var spire := _prop("Rock_2" if not t.snowy else "Rock_Snow_2", lm, 7.5, 0.3)
	if spire:
		spire.scale.x *= 0.55
		spire.scale.z *= 0.55
	_prop("Rock_1" if not t.snowy else "Rock_Snow_1", lm + Vector2(-110, 70), 1.8, 1.0)
	_prop("Rock_3" if not t.snowy else "Rock_Snow_3", lm + Vector2(100, 60), 1.4, 2.0)
	# Scent posts: an old stump the wolves mark (the game hangs a paw over it).
	var pi := 0
	for po in game.engine.posts:
		_prop("TreeStump_Snow" if t.snowy else "TreeStump_Moss" if not _warm else "TreeStump", po.p, 0.95, pi * 1.9)
		pi += 1
		await breath()

## Open ground round the big land's places (2026-12-16), world px.
const CLEAR_R := {"landmark": 480.0, "lookout": 280.0, "oldden": 360.0, "spring": 240.0, "hcamp": 650.0, "peak": 320.0,
	"trailhead": 160.0, "plant": 120.0, "danger": 300.0, "cave": 380.0, "encounter": 380.0}   # cave + encounter: hollows and encounter scenes (2026-12-16)

## The big land's places in 3D (2026-12-16). Most are built with the scenery cell they stand in (_cell_props: they come
## and go with it); landmarks and the summit's cairn stand in the land itself, so they show from far and guide the eye.
func _build_poi(t) -> void:
	_cell_props.clear()
	for pl in game.engine.places:
		await breath()
		var p: Vector2 = pl.p
		var sn: bool = t.snowy or float(t.snow_at(p)) > 0.4
		var rk: String = "Rock_Snow_%d" if sn else ("Rock_%d" if _warm else "Rock_Moss_%d")
		var hv: int = absi(hash(str(pl.id)))
		var yaw: float = float(hv % 628) / 100.0
		var list: Array = []
		match str(pl.kind):
			"landmark":
				match hv % 4:
					0:   # a lone spire
						var sp := _prop(rk % 2, p, 9.5, yaw)
						if sp:
							sp.scale.x *= 0.55
							sp.scale.z *= 0.55
						_prop(rk % 1, p + Vector2(-140, 90), 2.2, yaw + 1.0)
					1:   # standing stones in a ring
						for i in 6:
							var a := TAU * i / 6.0 + yaw
							var st := _prop(rk % (1 + i % 3), p + Vector2.from_angle(a) * 300.0, 4.6 + 0.8 * (i % 2), a)
							if st:
								st.scale.x *= 0.45
								st.scale.z *= 0.45
					2:   # a great dead tree
						_prop("CommonTree_Dead_Snow_1" if sn else ("CommonTree_Dead_2" if hv % 8 < 4 else "CommonTree_Dead_1"), p, 15.0, yaw)
						_prop(rk % 3, p + Vector2(120, 80), 1.4, yaw)
					_:   # a heap of great boulders
						_prop(rk % 1, p, 7.0, yaw)
						_prop(rk % 2, p + Vector2(230, 60), 5.2, yaw + 2.0)
						_prop(rk % 3, p + Vector2(-180, 130), 4.0, yaw + 4.0)
			"peak":   # the summit cairn
				for i in 5:
					var a2 := TAU * i / 5.0
					_prop("Rock_Snow_%d" % (1 + i % 3), p + Vector2.from_angle(a2) * 120.0, 1.3, a2)
				var cairn := _prop("Rock_Snow_2", p, 3.4, 0.3)
				if cairn:
					cairn.scale.x *= 0.5
					cairn.scale.z *= 0.5
			"lookout":
				list.append([rk % 1, p, 3.2, yaw])
				list.append([rk % 3, p + Vector2(160, -90), 1.4, yaw + 1.0])
				list.append([rk % 2, p + Vector2(-150, 110), 1.1, yaw + 2.0])
			"oldden":
				# the old den itself is a hollow now (wolf_pack_meet3d.gd); the stones round it only on maps without
				for i in (0 if not game.engine.hollow_at(p).is_empty() else 4):
					var a3 := TAU * i / 4.0 + yaw
					list.append([rk % (1 + i % 3), p + Vector2.from_angle(a3) * 220.0, 1.6 + 0.4 * (i % 2), a3])
				list.append(["WoodLog_Snow" if sn else "WoodLog_Moss", p + Vector2(110, -60) * (3.3 if not game.engine.hollow_at(p).is_empty() else 1.0), 0.55, yaw])
			"spring":
				list.append(["@pool", p, 0.0, 0.0])
				for i in 5:
					var a4 := TAU * i / 5.0 + yaw
					list.append([rk % (1 + i % 3), p + Vector2.from_angle(a4) * 150.0, 0.55, a4])
			"plant":
				list.append(["@plant", p, 0.0, yaw])
			"hcamp":
				list.append(["tent_detailedOpen", p + Vector2(-220, -80), 2.3, yaw])
				list.append(["tent_smallClosed", p + Vector2(210, -140), 1.9, yaw + 1.2])
				list.append(["campfire_logs", p + Vector2(0, 110), 0.55, 0.0])
				list.append(["log_stackLarge", p + Vector2(260, 160), 1.0, yaw])
			"trailhead":
				list.append(["sign", p + Vector2(0, 60), 1.6, yaw])
		if list.is_empty():
			continue
		var c := Vector2i(floori(p.x * S / CELL_M), floori(p.y * S / CELL_M))
		if not _cell_props.has(c):
			_cell_props[c] = []
		(_cell_props[c] as Array).append_array(list)

## A spring's little pool, or a rare plant (flowers with a soft glow), in a scenery cell.
func _poi_special(kind: String, p: Vector2, yaw: float, node: Node3D) -> void:
	if kind == "@pool":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.7
		cm.bottom_radius = 1.5
		cm.height = 0.08
		cm.radial_segments = 18
		mi.mesh = cm
		if not _mats.has("spring"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("3f8fa6")
			m.metallic = 0.3
			m.roughness = 0.06
			_mats["spring"] = m
		mi.material_override = _mats["spring"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = to3(p, 0.03)
		node.add_child(mi)
	elif kind == "@plant":
		_prop("Flowers", p, 0.85, yaw, node)
		_prop("Plant_5", p + Vector2(45, 25), 0.55, yaw + 1.0, node)
		var gl := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.6, 1.6)
		gl.mesh = qm
		if not _mats.has("plant_glow"):
			var gm := StandardMaterial3D.new()
			gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var gt := GradientTexture2D.new()
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			var gr := Gradient.new()
			gr.set_color(0, Color(0.75, 1.0, 0.55, 0.55))
			gr.set_color(1, Color(0.75, 1.0, 0.55, 0.0))
			gt.gradient = gr
			gm.albedo_texture = gt
			_mats["plant_glow"] = gm
		gl.material_override = _mats["plant_glow"]
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gl.position = to3(p, 0.6)
		node.add_child(gl)

## One model standing on the ground at p, hgt metres tall.
func _prop(name: String, p: Vector2, hgt: float, yaw: float, parent: Node3D = null) -> Node3D:
	var src := _scene(name)
	if src == null:
		return null
	var n: Node3D = src.duplicate()
	var k: float = _norm.get(name + ":h", 1.0) * hgt
	n.scale = n.scale * k   # keeps the model's own axis turn
	n.rotate_y(yaw)
	n.position = to3(p, -0.2)
	if _keeps_detail(name):
		for mi in n.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).lod_bias = 16.0
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).lod_bias = 16.0
	# 2026-12-22: a small prop (a scent post, a stump, a log, a sign, a pumpkin) is not drawn from far; it had no
	# range at all. The tall ones (landmarks, spires, boulder heaps) show as far as the haze lets them.
	if hgt < 2.6:
		_near_only(n, clampf(45.0 + hgt * 30.0, 60.0, 120.0))
	(parent if parent != null else land).add_child(n)
	return n

## [mesh, transform relative to the model root] for every mesh in a model.
func _meshes(root: Node3D) -> Array:
	var out: Array = []
	# Start from the root's own transform: the FBX-converted models carry their axis turn there.
	var stack: Array = [[root, root.transform]]
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append([(root as MeshInstance3D).mesh, root.transform])
	while stack.size() > 0:
		var n = stack.pop_back()
		var node: Node = n[0]
		for ch in node.get_children():
			if ch is Node3D:
				var tr: Transform3D = (n[1] as Transform3D) * (ch as Node3D).transform
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					out.append([(ch as MeshInstance3D).mesh, tr])
				stack.append([ch, tr])
	return out

## Trees and bushes keep their whole shape (owner 2026-12-17: "some trees have the trunk but the leaves are at the
## bottom"): Godot's automatic level of detail cut the top tiers off these low-poly crowns a few tens of metres away and
## left the bare trunk standing. Grass, flowers and rocks still simplify with distance.
static func _keeps_detail(name: String) -> bool:
	return name.contains("Tree") or name.begins_with("Willow") or name.begins_with("Bush")

## A loaded model (kept, not in the tree: a template), with its size worked out once.
func _scene(name: String) -> Node3D:
	if _scenes.has(name):
		return _scenes[name]
	var path := MODELS + name + ".glb"
	var n: Node3D = null
	if ResourceLoader.exists(path):
		n = (load(path) as PackedScene).instantiate()
		var box := AABB()
		var first := true
		var animal := n.find_child("AnimationPlayer", true, false) != null
		for mi in _meshes(n):
			var bb: AABB = (mi[1] as Transform3D) * (mi[0] as Mesh).get_aabb()
			box = bb if first else box.merge(bb)
			first = false
			if not animal:
				_recolor(name, mi[0])
		_norm[name + ":h"] = 1.0 / maxf(box.size.y, 0.01)
		_norm[name + ":l"] = 1.0 / maxf(maxf(box.size.x, box.size.z), 0.01)
	_scenes[name] = n
	return n

var _raw_mats: Array = []             # the models' own materials, kept (see below)

## Swaps a scenery mesh's materials for ours: brighter colours, per-plant tint, swaying leaves.
func _recolor(model: String, mesh: Mesh) -> void:
	var cover := model.begins_with("Grass") or model.begins_with("Plant") or model.begins_with("Flowers") or model == "Wheat"
	for s in mesh.get_surface_count():
		var old := mesh.surface_get_material(s)
		if old == null or old.has_meta("sw"):
			continue
		var mname := old.resource_name
		var cut := mname.rfind("_")
		if cut > 0 and mname.substr(cut + 1).is_valid_int():
			mname = mname.substr(0, cut)
		var col: Color = (old as BaseMaterial3D).albedo_color if old is BaseMaterial3D else Color.WHITE
		if PALETTE.has(mname):
			col = Color(str(PALETTE[mname]))
		var leafy: bool = mname in LEAFY
		# 2026-12-22: moss on a rock, a log or a stump is not a leaf (it swayed in the wind with the leaf shader).
		if leafy and (model.begins_with("Rock") or model.begins_with("WoodLog") or model.begins_with("TreeStump")):
			leafy = false
			col = Color("58803a")
		if leafy and (mname == "Green" or mname == "DarkGreen"):
			for pre in MODEL_GREEN.keys():
				if model.begins_with(pre):
					col = Color(str(MODEL_GREEN[pre]))
					if mname == "DarkGreen":
						col = col.darkened(0.18)
		if leafy and model.contains("_Snow") and (mname == "Green" or mname == "DarkGreen"):
			col = Color("4e7458") if mname == "Green" else Color("3e5f49")   # frosted green under the snow (was the summer lime)
		# if model == "Wheat" and _type() != "badlands":
		#	col = Color("8aa04a")   # reeds
		# (2026-12-22: the mesh is shared by every map, so the first map's type decided the colour for good: reeds
		# stayed straw after a badlands mission, dry grass stayed green after any other. Wheat keeps its straw here;
		# reeds get their green per plant, from the leaf ramp: see _build_cell.)
		var shade: float = 0.82 if mname == "DarkGreen" else 1.0
		var key := "%s:%s:%s:%s" % [col.to_html(false), leafy, cover, mname]
		if not _mats.has(key):
			var m: Material
			if leafy:
				# var sm := _shader_mat("leaf_cover" if cover else "leaf", LEAF_SHADER.replace("RAMP", RAMP_GLSL).replace("CULL", "cull_disabled" if cover else "cull_back").replace("NEAR_A", "0.6" if cover else "2.5").replace("NEAR_B", "1.6" if cover else "6.5"))
				var sm := _shader_mat("leaf2_cover" if cover else "leaf2", _leaf_code(cover))   # (the look pass had 0.6 / 2.5 and 1.6 / 6.5: see see_keep)
				sm.set_shader_parameter("crown", 0.0 if cover else 1.0)
				sm.set_shader_parameter("noise_tex", _noise_tex)
				sm.set_shader_parameter("detail", 1.0 if detail_on else 0.0)
				_surf_mats.append(sm)
				if not cover:
					_tier_mats.append(sm)
					sm.set_shader_parameter("tier_a", _tier_a)
				sm.set_shader_parameter("tint", col)
				sm.set_shader_parameter("shade", shade)
				sm.set_shader_parameter("sway", 0.1 if cover else 0.028)
				sm.set_shader_parameter("base", 0.05 if cover else 0.9)
				m = sm
			else:
				# var st := StandardMaterial3D.new()
				# st.albedo_color = col
				# st.vertex_color_use_as_albedo = true
				# st.roughness = 0.95
				# st.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER   # trunks and rocks thin out next to the camera too
				# st.distance_fade_min_distance = 2.0
				# st.distance_fade_max_distance = 5.5
				# m = st
				# 2026-12-22 (look pass): the surface shader (grain, bumps, moss, snow, rim; it thins out next to the
				# camera the same way).
				var su := _shader_mat("surf", _surf_code())
				var stone: bool = mname == "Rock" or model.begins_with("Rock")
				var woody: bool = mname == "Wood" or mname == "LightWood"
				su.set_shader_parameter("tint", col)
				su.set_shader_parameter("kind", 2.0 if mname == "Snow" else (0.0 if stone else (1.0 if woody else 3.0)))
				# Moss: stone, and wood that lies on the ground; a standing trunk only a trace.
				su.set_shader_parameter("moss", 1.0 if stone else ((0.7 if (model.begins_with("WoodLog") or model.begins_with("TreeStump")) else 0.15) if woody else 0.0))
				su.set_shader_parameter("noise_tex", _noise_tex)
				su.set_shader_parameter("nrm_tex", _nrm_tex)
				su.set_shader_parameter("detail", 1.0 if detail_on else 0.0)
				su.set_shader_parameter("tier_a", _tier_a)
				_surf_mats.append(su)
				_tier_mats.append(su)
				_season_to(su)
				m = su
			m.set_meta("sw", true)
			# What the far trees' shapes are made from (_make_stand_in): leaf / snow / solid, its colour, its shade.
			m.set_meta("swk", "leaf" if leafy else ("snow" if mname == "Snow" else "solid"))
			m.set_meta("swc", col)
			m.set_meta("sws", shade)
			_mats[key] = m
		_raw_mats.append(old)          # thrown away while shaders are being made, it stops the picture until all are done (6 s)
		mesh.surface_set_material(s, _mats[key])

# ---------- animals ----------

## A live copy of an animated animal, scaled to len metres nose to tail.
func _beast(name: String, length: float) -> Node3D:
	var holder := Node3D.new()
	var src := _scene(name)
	if src != null:
		var n: Node3D = src.duplicate()
		var k: float = _norm.get(name + ":l", 1.0) * length
		n.scale = n.scale * k   # keeps the model's own axis turn
		holder.add_child(n)
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		if ap:
			for an in ap.get_animation_list():
				if an.begins_with("Gallop") or an.begins_with("Walk") or an == "Eating" or (an.begins_with("Idle") and not "HitReact" in an):
					ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			holder.set_meta("ap", ap)
	# Its float line (2026-12-29, _swim): a wolf swims with its back awash; deer, elk, moose and cattle stand taller.
	holder.set_meta("float", length * (0.36 if name == "Wolf" else 0.46))
	add_child(holder)
	return holder

## Fur colours for one animal: its "Main" / "Main_Light" surfaces (and glowing eyes when asked).
## 2026-12-22: `plain` = a model whose materials have no names of their own (Stag.glb: "Material" is the coat,
## "Material.003" the pale parts): the caribou's coat did nothing, so caribou looked like elk.
func _coat(b: Node3D, coat: Array, eyes: bool = false, plain: bool = false) -> void:
	var key := "%s:%s:%s" % [coat[0], coat[1], eyes]
	if b.get_meta("coat", "") == key:
		return
	b.set_meta("coat", key)
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var old := mesh.surface_get_material(s)
			if old == null:
				continue
			var nm := old.resource_name
			var col := ""
			if nm == "Main" or (plain and nm == "Material"):
				col = str(coat[0])
			elif nm == "Main_Light" or (plain and (nm == "Material.003" or nm == "Material_003")):
				col = str(coat[1])
			elif eyes and nm.begins_with("Eye"):
				col = "ffc23a"
			if col == "":
				continue
			var mk := "fur:" + col + (":e" if nm.begins_with("Eye") else "")
			if not _mats.has(mk):
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(col)
				m.roughness = 0.9
				# Look pass 2026-12-22: a soft rim of light round an animal's outline (it lifts it off the ground
				# behind it; lit by the sun and sky only, so it is dark at night).
				m.rim_enabled = true
				m.rim = 0.35
				m.rim_tint = 0.3
				if nm.begins_with("Eye"):
					m.emission_enabled = true
					m.emission = Color(col)
					m.emission_energy_multiplier = 1.6
				_mats[mk] = m
			(mi as MeshInstance3D).set_surface_override_material(s, _mats[mk])

## Swimming (2026-12-29, owner: "add swimming animals and a tide"): in deep water an animal that has a float line
## ("float": metres above its feet, at its own scale 1) rides with the water at that line, back awash and head up,
## with a slow bob and rings spreading from it while it moves. Returns how much it is swimming, 0..1.
## (Lakes and rivers are only 0.34 m deep in the picture: the legs go under the bed, where nobody sees them.)
func _swim(b: Node3D, p: Vector2, delta: float, moving: bool) -> float:
	if not b.has_meta("float"):
		return 0.0
	var t = game.engine.terrain
	var deep: float = 0.0 if t.frozen else smoothstep(0.4, 0.55, float(t.water_at(p)))
	var k: float = lerpf(float(b.get_meta("swim", 0.0)), deep, minf(1.0, delta * 5.0))
	b.set_meta("swim", k)
	if k < 0.01:
		return 0.0
	var top := water_y(p)
	if top == -INF:
		return 0.0
	var ph: float = float(b.get_instance_id() % 97)
	var tm: float = game.engine.time
	var line: float = top - float(b.get_meta("float")) * b.scale.y + sin(tm * 2.4 + ph) * 0.04
	# A seal rolls under now and then.
	if b.has_meta("dives"):
		line -= 0.3 * pow(maxf(0.0, sin(tm * 0.9 + ph)), 6.0)
	b.position.y = lerpf(b.position.y, line, k)
	if k > 0.6 and moving and p.distance_squared_to(game.engine.hero.p) < 3000.0 * 3000.0:
		var rt: float = float(b.get_meta("ring_t", 0.0)) - delta
		if rt <= 0.0:
			rt = 0.6
			_ripple(p, top)
		b.set_meta("ring_t", rt)
	return k

## A ring spreading on the water where something swims: sixteen flat hoops, used in turn.
const RIPPLES := 16
const RIPPLE_S := 1.3
var _ripples: Array = []          # [MeshInstance3D, age in seconds]
var _ripple_i := 0
func _ripple(p: Vector2, y: float) -> void:
	if _ripples.size() < RIPPLES:
		if not _mats.has("ripple"):
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1, 0.5)
			_mats["ripple"] = m
			var tm := TorusMesh.new()
			tm.inner_radius = 0.88
			tm.outer_radius = 1.0
			tm.rings = 28
			tm.ring_segments = 4
			_mats["ripple_mesh"] = tm
		var mi := MeshInstance3D.new()
		mi.mesh = _mats["ripple_mesh"]
		mi.material_override = _mats["ripple"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_ripples.append([mi, RIPPLE_S])
	var r: Array = _ripples[_ripple_i % _ripples.size()]
	_ripple_i += 1
	r[1] = 0.0
	(r[0] as MeshInstance3D).position = Vector3(p.x * S, y + 0.03, p.y * S)
	(r[0] as MeshInstance3D).visible = true

func _tick_ripples(delta: float) -> void:
	for r in _ripples:
		var mi: MeshInstance3D = r[0]
		if not mi.visible:
			continue
		r[1] = float(r[1]) + delta
		var k: float = float(r[1]) / RIPPLE_S
		if k >= 1.0:
			mi.visible = false
			continue
		var s: float = lerpf(0.35, 1.7, sqrt(k))
		mi.scale = Vector3(s, 0.04, s)
		mi.transparency = k

## act: "" (move by speed), "bite", "graze", "kick", "dead".
func _animate(b: Node3D, p: Vector2, v: Vector2, face: Vector2, act: String, delta: float) -> void:
	# The gait follows what the eye sees, not only the engine's velocity: herd animals are also nudged
	# along without one, and then slid over the grass standing still (owner 2026-12-13: "not all deer walk").
	var lp: Vector2 = b.get_meta("lp", p)
	b.set_meta("lp", p)
	var seen := 0.0
	var step := p - lp
	if delta > 0.0 and step.length() < 300.0:
		seen = lerpf(float(b.get_meta("sp", 0.0)), step.length() / delta, minf(1.0, delta * 8.0))
	b.set_meta("sp", seen)
	b.position = to3(p)
	var swim_k: float = _swim(b, p, delta, step.length() > 0.3) if act != "dead" else 0.0
	var d := v if v.length() > 8.0 else face
	if v.length() <= 8.0 and seen > 12.0 and step.length() > 0.01:
		d = step
	if d.length() > 0.01 and act != "dead":
		var want := atan2(d.x, d.y)
		b.rotation.y = lerp_angle(b.rotation.y, want, minf(1.0, delta * 10.0))
	# Lean with the slope a little, so nobody floats over a hillside.
	if act != "dead":
		var f2 := Vector2(sin(b.rotation.y), cos(b.rotation.y)) * 50.0
		var pitch := atan2(ground_y(p + f2) - ground_y(p - f2), 100.0 * S)
		# b.rotation.x = lerp_angle(b.rotation.x, clampf(-pitch, -0.5, 0.5), minf(1.0, delta * 8.0))
		# 2026-12-22: the eased slope pitch is kept apart ("px"), so a pose added on top of it afterwards (a lowered
		# head, a crouch) is not fed back into the easing and does not pile up frame after frame.
		var px: float = lerp_angle(float(b.get_meta("px", 0.0)), clampf(-pitch, -0.5, 0.5), minf(1.0, delta * 8.0))
		b.set_meta("px", px)
		# b.rotation.x = px
		b.rotation.x = px * (1.0 - swim_k)   # level in the water
	if not b.has_meta("ap"):
		return
	var ap: AnimationPlayer = b.get_meta("ap")
	var sp := maxf(v.length(), seen) if act != "dead" else 0.0
	var an := "Idle_2" if ap.has_animation("Idle_2") else "Idle_Headlow"
	if act == "dead":
		an = "Death"
	elif act == "jump":
		an = "Gallop_Jump" if ap.has_animation("Gallop_Jump") else "Gallop"
	elif act == "bite" and ap.has_animation("Attack"):
		an = "Attack"
	elif act == "held":
		# A held animal throws itself from side to side.
		an = "Idle_HitReact_Left" if fposmod(float(Time.get_ticks_msec()) / 1000.0, 1.1) < 0.55 else "Idle_HitReact_Right"
		if not ap.has_animation(an):
			an = "Idle_HitReact_Left" if ap.has_animation("Idle_HitReact_Left") else "Idle_2"
	elif act == "kick" and ap.has_animation("Attack_Kick"):
		an = "Attack_Kick"
	elif swim_k > 0.5 and sp > 10.0:
		an = "Walk"   # paddling: nobody gallops in deep water
	elif sp > 230.0 and act != "sneak":
		an = "Gallop"
	elif sp > 10.0:
		an = "Walk"
	elif act == "sneak" and ap.has_animation("Idle_2_HeadLow"):
		an = "Idle_2_HeadLow"
	elif act == "graze" and ap.has_animation("Eating"):
		an = "Eating"
	if ap.has_animation(an) and ap.assigned_animation != an:
		ap.play(an, 0.2 if an != "Attack" else 0.06)
	elif (an == "Attack" or act == "held") and not ap.is_playing():
		ap.play(an, 0.05)   # snap again while the bite goes on
	if an == "Walk":
		ap.speed_scale = clampf(sp / 140.0, 0.45, 1.6)
	elif an == "Gallop":
		ap.speed_scale = clampf(sp / 380.0, 0.7, 1.4)
	elif an == "Attack":
		ap.speed_scale = 1.9
	elif act == "held":
		ap.speed_scale = 1.6
	else:
		ap.speed_scale = 1.0

func _sync_animals(delta: float) -> void:
	var e = game.engine
	var night: bool = is_dark()
	# Wolves: the pack, the hero, then rivals; the list grows when raiders come.
	var want: Array = []
	var ci := 1
	for w in e.pack:
		want.append([w, 2.0, COATS[ci % COATS.size()], "bite" if bool(w.get("biting", false)) else ("sneak" if e.sneaking and (w.v as Vector2).length() < 440.0 else ""), false])
		ci += 1
	var sc: float = float(game.E.STAGES[e.stage].scale)
	# Sizes 2026-12-13 (owner: "the wolves are a bit small... a deer is huge compared to the grown wolf, and even bigger
	# compared to the cub"): wolves 1.6 -> 2.0 m, the hero 1.9 -> 2.2 m, a pup 0.55 -> 0.72 of that; deer 1.9 -> 1.7 m.
	want.append([e.hero, 2.2 * (0.38 + 0.62 * sc), COATS[0], "jump" if e.jump_t > 0.0 else "bite" if (e.hero_bite_t > 0.2 or e.hold_id != -1 or float(game.get("bite_pose")) > 0.0) else ("sneak" if e.sneaking else ""), false])
	for r in e.rivals:
		if r.has("lone"):
			# A lone wolf (the life layer, 2026-12-22): not an enemy, so a coat of its own and no glowing eyes.
			want.append([r, 1.9, COATS[2 + absi(hash(str(r.lone))) % (COATS.size() - 2)], "", false])
			continue
		# want.append([r, 2.7 if r.boss else 2.0, COAT_BOSS if r.boss else COAT_RIVAL, "bite" if float(r.get("bite_t", 0.0)) > 0.55 else "", true])
		# 2026-12-22: a rival winding up for a lunge crouches (the "sneak" pose); see the telegraph lines below.
		var rst: String = str(r.get("st", ""))
		want.append([r, 2.7 if r.boss else 2.0, COAT_BOSS if r.boss else COAT_RIVAL, "sneak" if rst == "windup" else ("bite" if (float(r.get("bite_t", 0.0)) > 0.55 or rst == "lunge") else ""), true])
	# The den's pups (life layer): small wolves that grow from a third of a wolf to nearly grown.
	var life = e.get("life")
	if life != null:
		for pb in life.pup_bodies:
			want.append([pb, 2.0 * lerpf(0.36, 0.82, float(pb.k)), COATS[absi(int(pb.wid)) % COATS.size()], "", false])
	while wolves.size() < want.size():
		wolves.append(_beast("Wolf", 1.0))
	for i in wolves.size():
		var b: Node3D = wolves[i]
		if i >= want.size():
			b.visible = false
			continue
		var d: Dictionary = want[i][0]
		var alive: bool = bool(d.get("alive", true))
		# 2026-12-22: a rival out of sight is hidden and its animation stopped, like the herds (the big land's rival
		# packs were posed and animated every frame wherever they were).
		if i > e.pack.size():
			var out_of_sight: bool = (d.p as Vector2).distance_squared_to(e.hero.p) > pow((vis_far + 40.0) / S, 2)
			if out_of_sight != bool(b.get_meta("far", false)):
				b.set_meta("far", out_of_sight)
				var apw = b.get_meta("ap") if b.has_meta("ap") else null
				if apw is AnimationMixer:
					(apw as AnimationMixer).active = not out_of_sight
			if out_of_sight:
				b.visible = false
				continue
		b.visible = alive or i < e.pack.size() + 1
		var k: float = want[i][1]
		# A sneaking wolf goes belly-low.
		var low: float = lerpf(float(b.get_meta("low", 1.0)), 0.8 if str(want[i][3]) == "sneak" else 1.0, minf(1.0, delta * 8.0))
		b.set_meta("low", low)
		b.scale = Vector3(k, k * low, k)
		# _coat(b, want[i][2], bool(want[i][4]) and (night or bool(d.get("boss", false))))
		# 2026-12-22: a rival's eyes also light up while it winds up for a lunge (its warning, with the crouch).
		var tele: float = float(d.get("tele", 0.0)) if str(d.get("st", "")) == "windup" else 0.0
		_coat(b, want[i][2], bool(want[i][4]) and (night or bool(d.get("boss", false)) or tele > 0.15))
		var face: Vector2 = d.get("face", Vector2.RIGHT) if d.has("face") else (d.v as Vector2)
		# The attack (owner 2026-12-13: "a better animation for when the wolf is actually attacking"): until now the
		# hero only played its bite against rival wolves. Now it turns on the animal it holds, snaps again and
		# again, and tugs at it; the animal struggles (see the herd below).
		var mv: Vector2 = d.v if float(d.get("down_t", 0.0)) <= 0.0 else Vector2.ZERO
		var held: Dictionary = e.animal(e.hold_id) if (i == e.pack.size() and e.hold_id != -1) else {}
		if not held.is_empty():
			face = ((held.p as Vector2) - (d.p as Vector2)).normalized()
			mv = Vector2.ZERO
		if tele > 0.0 and d.has("face_to"):
			# Winding up: it stands its ground and stares at what it is about to go for.
			var ft: Vector2 = (d.face_to as Vector2) - (d.p as Vector2)
			if ft.length() > 1.0:
				face = ft.normalized()
				mv = Vector2.ZERO
		_animate(b, d.p, mv, face, str(want[i][3]), delta)
		if i > e.pack.size() and d.has("st"):
			var st2: String = str(d.st)
			if tele > 0.0:
				# The telegraph: sinking lower and drawing back as the lunge loads, a quiver at the end.
				b.scale.y = k * lerpf(0.92, 0.7, tele)
				b.rotation.x += 0.22 * tele
				b.position -= to3(face * 16.0 * tele) - to3(Vector2.ZERO)
				b.rotation.y += sin(e.time * 38.0) * 0.05 * smoothstep(0.6, 1.0, tele)
			elif st2 == "lunge":
				b.rotation.x -= 0.28      # stretched out, nose first
				b.position.y += 0.18
			elif st2 == "recover":
				# Off balance after a miss: slumped to one side, head low (the moment to bite).
				b.rotation.z = lerp_angle(b.rotation.z, 0.2, minf(1.0, delta * 10.0))
				b.rotation.x += 0.16
			if st2 != "recover":
				b.rotation.z = lerp_angle(b.rotation.z, 0.0, minf(1.0, delta * 10.0))
			if float(d.get("stun_t", 0.0)) > 0.0:
				b.rotation.y += sin(e.time * 44.0) * 0.16   # flinching from a bite
				b.rotation.x -= 0.14
		if i == e.pack.size():
			# The hero leans into a turn and squashes for a moment on landing (engine: hero.lean, hero.land_t).
			var ln: float = lerpf(float(b.get_meta("lean", 0.0)), clampf(float(d.get("lean", 0.0)), -1.0, 1.0), minf(1.0, delta * 9.0))
			b.set_meta("lean", ln)
			b.rotation.z = ln * 0.24
			var lt: float = float(d.get("land_t", 9.0))
			if lt < 0.16 and e.jump_t <= 0.0:
				var sq: float = sin(lt / 0.16 * PI) * 0.15
				b.scale = Vector3(k * (1.0 + sq * 0.5), k * low * (1.0 - sq), k * (1.0 + sq * 0.5))
		if not held.is_empty():
			var tug: float = sin(e.time * 26.0)
			b.rotation.y += tug * 0.2
			b.position += to3(face * (14.0 + 10.0 * absf(tug))) - to3(Vector2.ZERO)
		# A jump (Bite with nothing in reach): up and over, nose first.
		if i == e.pack.size() and e.jump_t > 0.0:
			b.position.y += e.jump_h() * 1.25
			b.rotation.x = lerpf(-0.5, 0.45, clampf(1.0 - e.jump_t / e.JUMP_TIME, 0.0, 1.0))
		# The hero throws its head back to howl.
		# if i == e.pack.size() and float(game.get("howl_pose")) > 0.0:
		#	b.rotation.x = lerp_angle(b.rotation.x, -0.5, minf(1.0, delta * 14.0))
		if i == e.pack.size():
			var hw: float = move_toward(float(b.get_meta("howl_e", 0.0)), 1.0 if float(game.get("howl_pose")) > 0.0 else 0.0, delta * 7.0)
			b.set_meta("howl_e", hw)
			if hw > 0.0:
				b.rotation.x = lerp_angle(b.rotation.x, -0.5, smoothstep(0.0, 1.0, hw))
	# Herd: elk (bulls Stag, the weak Deer), deer, bison.
	var seen := {}
	# Only the animals in sight are made and moved (2026-12-17 frame-rate pass: the big land has ~250 of them and
	# moving every one each frame took ~20 ms on the owner's PC). One that leaves sight is hidden, its animation still.
	var hp0: Vector2 = e.hero.p
	var sight2: float = pow((vis_far + 40.0) / S, 2)
	for a in e.herd:
		var id: int = a.id
		seen[id] = true
		if (a.p as Vector2).distance_squared_to(hp0) > sight2:
			if beasts.has(id) and (beasts[id] as Node3D).visible:
				(beasts[id] as Node3D).visible = false
				var ap0 = (beasts[id] as Node3D).get_meta("ap") if (beasts[id] as Node3D).has_meta("ap") else null
				if ap0 is AnimationMixer:
					(ap0 as AnimationMixer).active = false
				beasts[id].set_meta("far", true)
			continue
		if beasts.has(id) and bool(beasts[id].get_meta("far", false)):
			beasts[id].set_meta("far", false)
			var ap1 = (beasts[id] as Node3D).get_meta("ap") if (beasts[id] as Node3D).has_meta("ap") else null
			if ap1 is AnimationMixer:
				(ap1 as AnimationMixer).active = true
			if not a.alive and float(beasts[id].get_meta("dead_t", 0.0)) <= 0.0:
				beasts[id].set_meta("dead_t", CARCASS_S)   # died out of sight: no carcass pops up later
		# if not beasts.has(id) and str(a.sp) in ["rabbit", "hare", "grouse", "sheep", "boar", "chicken"]:
		#	if str(a.sp) in ["sheep", "boar", "chicken"]:
		# if not beasts.has(id) and str(a.sp) in ["rabbit", "hare", "grouse", "sheep", "boar", "chicken", "seal", "crab"]:   # 2026-12-28: + the shore's
		#	if str(a.sp) in ["sheep", "boar", "chicken", "seal", "crab"]:
		if not beasts.has(id) and str(a.sp) in ["rabbit", "hare", "grouse", "sheep", "boar", "chicken", "seal", "crab", "goat", "walrus", "puffin"]:   # 2026-12-29: + the isles'
			if str(a.sp) in ["sheep", "boar", "chicken", "seal", "crab", "goat", "walrus", "puffin"]:
				beasts[id] = wild3d.make(str(a.sp))   # made here (2026-12-16): no sheep, boar or hen in the library
			else:
				beasts[id] = _grouse() if str(a.sp) == "grouse" else _rabbit(str(a.sp) == "hare")
			beasts[id].visible = a.alive
			beasts[id].set_meta("dead_t", 0.0 if a.alive else CARCASS_S)
			# Float lines (2026-12-29, _swim). A crab walks on the bed; a hen or a grouse flies.
			# var fl: float = float({"sheep": 0.5, "boar": 0.5, "seal": 0.5, "rabbit": 0.15, "hare": 0.17}.get(str(a.sp), 0.0))
			var fl: float = float({"sheep": 0.5, "boar": 0.5, "seal": 0.5, "rabbit": 0.15, "hare": 0.17, "goat": 0.6, "walrus": 1.0}.get(str(a.sp), 0.0))
			if fl > 0.0:
				beasts[id].set_meta("float", fl)
			# if str(a.sp) == "seal":
			if str(a.sp) == "seal" or str(a.sp) == "walrus":
				beasts[id].set_meta("dives", true)
		if not beasts.has(id):
			var m := "Stag"
			var ln := 2.5
			if str(a.sp) == "deer":
				m = "Deer"
				ln = 1.7
			elif str(a.sp) == "bison":
				m = "Bull"
				ln = 3.1
			elif str(a.sp) == "horse":
				m = "Horse"
				ln = 2.5
			elif str(a.sp) == "cow":
				m = "Cow"
				ln = 2.4
			elif str(a.sp) == "muskox":
				m = "Bull"
				ln = 2.3
			elif str(a.sp) == "caribou":
				m = "Stag"
				ln = 2.2
			elif str(a.sp) == "moose":
				# 2026-12-28: the biggest thing on four legs here. The bull carries the antlers; the weak one is a cow.
				m = "Deer" if a.weak else "Stag"
				ln = 2.9 if a.weak else 3.4
			elif a.weak:
				m = "Deer"
				ln = 2.1
			beasts[id] = _beast(m, ln)
			if str(a.sp) == "muskox":
				_coat(beasts[id], ["3a2e26", "6a5a48"])   # shaggy dark brown, pale saddle
			elif str(a.sp) == "moose":
				_coat(beasts[id], ["2e2620", "6e6052"], false, true)   # near black, pale legs
			elif str(a.sp) == "caribou":
					_coat(beasts[id], ["7a6a58", "e2dccd"], false, true)
			beasts[id].visible = a.alive   # one that was dead when the map came back has no carcass
			beasts[id].set_meta("dead_t", 0.0 if a.alive else CARCASS_S)
		var b: Node3D = beasts[id]
		if a.alive:
			b.visible = true
			b.set_meta("dead_t", 0.0)
			var act := ""
			if id == e.hold_id:
				act = "held"
			elif float(a.get("kick_t", 0.0)) > 0.0:
				act = "kick"
			elif not bool(a.get("flee", false)) and fposmod(e.time * 0.07 + float(id) * 0.37, 1.0) < 0.6:
				act = "graze"
			# _animate(b, a.p, a.v, Vector2.RIGHT.rotated(float(a.get("wander", 0.0))), act, delta)
			# 2026-12-22: the herd's leader stands a head taller; an animal about to charge turns on its target,
			# drops its head and paws the ground (dust), then comes head down.
			var pk: float = 1.14 if bool(a.get("prime", false)) else 1.0
			if absf(b.scale.x - pk) > 0.001:
				b.scale = Vector3.ONE * pk
			var chg: String = str(a.get("chg", ""))
			var bface: Vector2 = Vector2.RIGHT.rotated(float(a.get("wander", 0.0)))
			var bv: Vector2 = a.v
			if chg == "wind" and a.has("face_to"):
				var ft2: Vector2 = (a.face_to as Vector2) - (a.p as Vector2)
				if ft2.length() > 1.0:
					bface = ft2.normalized()
					bv = Vector2.ZERO
					act = ""
			_animate(b, a.p, bv, bface, act, delta)
			if chg == "wind":
				var tl: float = float(a.get("tele", 0.0))
				b.rotation.x += 0.12 + 0.2 * tl
				b.position += to3(bface * sin(e.time * 11.0) * 7.0) - to3(Vector2.ZERO)   # the pawing rocks it
				var paw_n: int = int(e.time * 2.6 + float(id) * 0.31)
				if paw_n != int(b.get_meta("paw_n", -1)):
					b.set_meta("paw_n", paw_n)
					burst("dodge", (a.p as Vector2) + bface * 40.0, -bface)
			elif chg == "run":
				b.rotation.x += 0.16
			if act == "held":
				b.rotation.y += sin(e.time * 19.0 + 1.3) * 0.12
			if b.has_meta("legs"):
				wild3d.swing(b, float(b.get_meta("sp", 0.0)), delta)
				if bool(a.get("rest", false)) and str(a.sp) == "sheep":
					b.position.y -= 0.2   # lying down
			if b.has_meta("rabbit"):
				var hop: float = clampf((a.v as Vector2).length() / 300.0, 0.0, 1.0)
				b.position.y += absf(sin(e.time * (9.0 + 5.0 * hop) + float(id))) * 0.32 * hop
			if b.has_meta("bird"):
				# A fleeing grouse bursts up and skims away low, wings beating; settled, it walks and pecks.
				var lift: float = lerpf(float(b.get_meta("lift", 0.0)), 1.4 if bool(a.get("flee", false)) else 0.0, minf(1.0, delta * 3.0))
				b.set_meta("lift", lift)
				b.position.y += lift
				var flap: float = sin(e.time * 34.0 + float(id)) * 0.9 * clampf(lift, 0.0, 1.0)
				for wg in b.get_children():
					if wg.has_meta("wing"):
						wg.rotation.z = float(wg.get_meta("wing")) * (0.25 + flap)
		elif b.visible:
			# The carcass stays where it fell for a while.
			var dt: float = float(b.get_meta("dead_t", 0.0)) + delta
			b.set_meta("dead_t", dt)
			_animate(b, a.p, Vector2.ZERO, Vector2.ZERO, "dead", delta)
			if dt > CARCASS_S or str(a.sp) in ["rabbit", "hare", "grouse", "crab", "puffin"]:   # small game is eaten on the spot
				b.visible = false
	for id in beasts.keys():
		if not seen.has(id):
			beasts[id].queue_free()
			beasts.erase(id)
	_tick_foxes(delta)

## A rabbit: body, head, two ears and a white tail, made here (no model in the library; self-made, no licence
## needed). It has no AnimationPlayer: it hops by its speed (see _tick_rabbit).
func _rabbit(hare: bool = false) -> Node3D:
	var holder := Node3D.new()
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color("f2f2f0") if (hare or (game.engine.terrain != null and game.engine.terrain.snowy)) else Color("9a7b5a")
	fur.roughness = 1.0
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f6f3ea")
	var parts := [[Vector3(0, 0.2, 0), Vector3(0.2, 0.19, 0.3), fur], [Vector3(0, 0.34, 0.24), Vector3(0.13, 0.13, 0.15), fur],
		[Vector3(-0.05, 0.52, 0.2), Vector3(0.035, 0.14, 0.05), fur], [Vector3(0.05, 0.52, 0.2), Vector3(0.035, 0.14, 0.05), fur],
		[Vector3(0, 0.22, -0.3), Vector3(0.07, 0.07, 0.07), white]]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		mi.position = pt[0]
		mi.scale = (pt[1] as Vector3) * 2.0
		mi.material_override = pt[2]
		holder.add_child(mi)
	holder.scale = Vector3.ONE * (1.75 if hare else 1.5)
	if hare:
		# A snow hare: longer ears with dark tips.
		var tip := StandardMaterial3D.new()
		tip.albedo_color = Color("2c2a28")
		for sx in [-0.05, 0.05]:
			var ear := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radial_segments = 8
			em.rings = 4
			ear.mesh = em
			ear.position = Vector3(sx, 0.7, 0.18)
			ear.scale = Vector3(0.05, 0.12, 0.06)
			ear.material_override = tip
			holder.add_child(ear)
	holder.set_meta("rabbit", true)
	add_child(holder)
	return holder

## A grouse: a round brown bird with a fan tail and a red brow, made here (no model in the library; self-made).
## Its wings are two flat discs that beat while it flies (see _sync_animals).
func _grouse() -> Node3D:
	var holder := Node3D.new()
	var snowy: bool = game.engine.terrain != null and game.engine.terrain.snowy
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("e9e6df") if snowy else Color("7a5d3e")
	body.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3b2c20")
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("c8342a")
	var parts := [[Vector3(0, 0.2, 0), Vector3(0.17, 0.15, 0.24), body], [Vector3(0, 0.36, 0.17), Vector3(0.09, 0.09, 0.09), body],
		[Vector3(0, 0.41, 0.2), Vector3(0.07, 0.025, 0.05), red], [Vector3(0, 0.27, -0.24), Vector3(0.16, 0.12, 0.04), dark],
		[Vector3(0, 0.35, 0.26), Vector3(0.02, 0.02, 0.04), dark]]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		mi.position = pt[0]
		mi.scale = (pt[1] as Vector3) * 2.0
		mi.material_override = pt[2]
		holder.add_child(mi)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.14, 0.26, 0.0)
		pivot.set_meta("wing", side)
		var wing := MeshInstance3D.new()
		var wm := SphereMesh.new()
		wm.radial_segments = 8
		wm.rings = 4
		wing.mesh = wm
		wing.position = Vector3(side * 0.16, 0, 0)
		wing.scale = Vector3(0.34, 0.04, 0.3)
		wing.material_override = body
		pivot.add_child(wing)
		holder.add_child(pivot)
	holder.scale = Vector3.ONE * 1.6
	holder.set_meta("bird", true)
	add_child(holder)
	return holder

# ---------- the extras: finds, old kills, berry bushes, the cave (2026-12-16) ----------
var _finds_n := {}             # find id -> Node3D
var _kills_n: Array = []       # per carcass: [Node3D bones, Node3D meat]
var _berry_n: Array = []       # per bush: [Node3D with berries, Node3D bare]
var _glint_t := 0.0

func _bone_mat() -> StandardMaterial3D:
	if not _mats.has("bone"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("e8dcc0")
		m.roughness = 0.8
		m.emission_enabled = true
		m.emission = Color("fff1c8")
		m.emission_energy_multiplier = 0.0
		_mats["bone"] = m
	return _mats["bone"]

func _piece(parent: Node3D, mesh: Mesh, at: Vector3, sc: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.scale = sc
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi

## One find, by its kind: antler, skull, feather or bone (simple shapes, self-made).
func _find_model(kind: String) -> Node3D:
	var n := Node3D.new()
	# Under Sense a soft pale glow rises from it (the nose finds it before the eyes).
	if not _mats.has("find_glow"):
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.albedo_color = Color(1.0, 0.93, 0.7, 0.0)
		gm.no_depth_test = false
		_mats["find_glow"] = gm
	var gl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.45
	cm.height = 3.0
	cm.radial_segments = 10
	cm.cap_top = false
	cm.cap_bottom = false
	gl.mesh = cm
	gl.position = Vector3(0, 1.5, 0)
	gl.material_override = _mats["find_glow"]
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(gl)
	var bone := _bone_mat()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 6
	var sph := SphereMesh.new()
	sph.radial_segments = 10
	sph.rings = 6
	match kind:
		"antler":
			_piece(n, cyl, Vector3(0, 0.08, 0), Vector3(0.07, 0.9, 0.07), Vector3(0, 0, PI / 2.0 - 0.15), bone)
			for k in 3:
				_piece(n, cyl, Vector3(-0.25 + k * 0.25, 0.25, 0), Vector3(0.05, 0.4, 0.05), Vector3(0.2, 0, -0.4 + k * 0.1), bone)
		"skull":
			_piece(n, sph, Vector3(0, 0.15, 0), Vector3(0.36, 0.26, 0.46), Vector3.ZERO, bone)
			_piece(n, sph, Vector3(0, 0.1, 0.32), Vector3(0.2, 0.15, 0.36), Vector3.ZERO, bone)
			var hole := StandardMaterial3D.new()
			hole.albedo_color = Color("2a2420")
			for sx in [-0.1, 0.1]:
				_piece(n, sph, Vector3(sx, 0.2, 0.2), Vector3(0.09, 0.08, 0.06), Vector3.ZERO, hole)
		"feather":
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color("6b5a49")
			fm.emission_enabled = true
			fm.emission = Color("fff1c8")
			fm.emission_energy_multiplier = 0.0
			_mats["feather%d" % _finds_n.size()] = fm
			_piece(n, sph, Vector3(0, 0.04, 0), Vector3(0.12, 0.015, 0.5), Vector3(0, 0.6, 0.1), fm)
			_piece(n, cyl, Vector3(0, 0.05, 0), Vector3(0.012, 0.6, 0.012), Vector3(PI / 2.0, 0.6, 0), bone)
		"horseshoe":
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color("6a625a")
			iron.metallic = 0.6
			iron.roughness = 0.5
			for k in 7:
				var a2 := -PI * 0.1 + float(k) / 6.0 * PI * 1.2
				_piece(n, cyl, Vector3(cos(a2) * 0.22, 0.03, sin(a2) * 0.22), Vector3(0.06, 0.14, 0.06), Vector3(PI / 2.0, -a2, 0), iron)
		"bell":
			var brass := StandardMaterial3D.new()
			brass.albedo_color = Color("c9a040")
			brass.metallic = 0.7
			brass.roughness = 0.35
			var bell := CylinderMesh.new()
			bell.top_radius = 0.1
			bell.bottom_radius = 0.2
			bell.height = 0.3
			_piece(n, bell, Vector3(0, 0.16, 0), Vector3.ONE, Vector3(0, 0, 1.2), brass)
			var strap := StandardMaterial3D.new()
			strap.albedo_color = Color("5a3a22")
			_piece(n, cyl, Vector3(-0.2, 0.03, 0), Vector3(0.06, 0.5, 0.04), Vector3(0, 0, PI / 2.0), strap)
		# 2026-12-28 (owner: "make more collectibles"): six more kinds.
		"shell":
			var sm := _find_mat("shell", Color("f1dccf"), 0.45, 0.0, 0.0)
			_piece(n, sph, Vector3(0, 0.07, 0), Vector3(0.34, 0.13, 0.3), Vector3.ZERO, sm)
			for k in 5:
				_piece(n, cyl, Vector3(0, 0.1, -0.02).rotated(Vector3.UP, 0.0), Vector3(0.02, 0.3, 0.05), Vector3(PI / 2.0 - 0.25, -0.7 + 0.35 * float(k), 0), _find_mat("shell_rib", Color("d9a89a"), 0.5, 0.0, 0.0))
			_piece(n, sph, Vector3(0, 0.05, -0.15), Vector3(0.12, 0.08, 0.1), Vector3.ZERO, sm)
		"glass":
			var gm2 := _find_mat("glass", Color(0.35, 0.78, 0.6, 0.72), 0.12, 0.0, 0.25)
			_piece(n, sph, Vector3(0, 0.05, 0), Vector3(0.24, 0.09, 0.17), Vector3(0, 0.5, 0), gm2)
			_piece(n, sph, Vector3(0.14, 0.04, 0.1), Vector3(0.11, 0.06, 0.09), Vector3(0, 1.3, 0), _find_mat("glass_b", Color(0.4, 0.62, 0.9, 0.72), 0.12, 0.0, 0.25))
		"relic":
			var br := _find_mat("brass", Color("c9a040"), 0.32, 0.75, 0.0)
			_piece(n, cyl, Vector3(0, 0.03, 0), Vector3(0.26, 0.035, 0.26), Vector3(0.12, 0, 0.08), br)
			_piece(n, cyl, Vector3(0, 0.05, 0), Vector3(0.17, 0.02, 0.17), Vector3(0.12, 0, 0.08), _find_mat("brass_d", Color("8a6a2a"), 0.4, 0.7, 0.0))
			_piece(n, cyl, Vector3(0.2, 0.03, 0.12), Vector3(0.12, 0.03, 0.12), Vector3(-0.1, 0, 0.2), br)
		"tooth":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.08
			cone.height = 0.42
			cone.radial_segments = 7
			_piece(n, cone, Vector3(0, 0.07, 0), Vector3.ONE, Vector3(PI / 2.0 - 0.12, 0.5, 0), bone)
			_piece(n, sph, Vector3(0, 0.07, -0.2).rotated(Vector3.UP, 0.5), Vector3(0.17, 0.13, 0.14), Vector3.ZERO, bone)
		# 2026-12-29 (owner: "make more items"): a pearl in its shell, old coins, a corked bottle with a letter.
		"pearl":
			var sh0 := _find_mat("oyster", Color("5c5964"), 0.5, 0.0, 0.0)
			_piece(n, sph, Vector3(0, 0.04, 0), Vector3(0.36, 0.1, 0.3), Vector3.ZERO, sh0)
			_piece(n, sph, Vector3(0, 0.07, 0), Vector3(0.28, 0.06, 0.23), Vector3.ZERO, _find_mat("nacre", Color("e9e2ee"), 0.2, 0.2, 0.15, Color("ffffff")))
			_piece(n, sph, Vector3(0, 0.15, -0.17), Vector3(0.34, 0.09, 0.28), Vector3(-0.9, 0, 0), sh0)
			_piece(n, sph, Vector3(0.02, 0.13, 0.02), Vector3(0.13, 0.13, 0.13), Vector3.ZERO, _find_mat("pearl", Color("fbf6f0"), 0.12, 0.35, 0.5, Color("fff4f8")))
		"coin":
			var gold := _find_mat("gold", Color("e6bd3a"), 0.22, 0.9, 0.3, Color("ffd860"))
			_piece(n, cyl, Vector3(0, 0.02, 0), Vector3(0.22, 0.025, 0.22), Vector3.ZERO, gold)
			_piece(n, cyl, Vector3(0.1, 0.045, 0.06), Vector3(0.22, 0.025, 0.22), Vector3(0.15, 0, 0.1), gold)
			_piece(n, cyl, Vector3(-0.18, 0.1, 0.1), Vector3(0.2, 0.025, 0.2), Vector3(1.1, 0.6, 0), _find_mat("silver", Color("cfd4da"), 0.25, 0.9, 0.2, Color("ffffff")))
		"bottle":
			var bg := _find_mat("bottle", Color(0.3, 0.62, 0.5, 0.6), 0.08, 0.0, 0.25)
			var bt := Node3D.new()
			bt.position = Vector3(0, 0.1, 0)
			bt.rotation = Vector3(PI / 2.0 - 0.12, 0.6, 0)
			n.add_child(bt)
			_piece(bt, cyl, Vector3(0, 0, 0), Vector3(0.17, 0.34, 0.17), Vector3.ZERO, bg)
			_piece(bt, sph, Vector3(0, 0.17, 0), Vector3(0.17, 0.12, 0.17), Vector3.ZERO, bg)
			_piece(bt, cyl, Vector3(0, 0.28, 0), Vector3(0.06, 0.14, 0.06), Vector3.ZERO, bg)
			_piece(bt, cyl, Vector3(0, 0.37, 0), Vector3(0.065, 0.06, 0.065), Vector3.ZERO, _find_mat("cork", Color("b08a5a"), 0.9, 0.0, 0.0))
			_piece(bt, cyl, Vector3(0, -0.02, 0), Vector3(0.07, 0.24, 0.07), Vector3.ZERO, _find_mat("paper", Color("f2e8cc"), 0.9, 0.0, 0.3, Color("fff4d0")))
		"amber":
			var am := _find_mat("amber", Color(1.0, 0.6, 0.12, 0.86), 0.1, 0.0, 0.55, Color("ff9a20"))
			_piece(n, sph, Vector3(0, 0.09, 0), Vector3(0.24, 0.18, 0.2), Vector3(0.2, 0.4, 0), am)
			_piece(n, sph, Vector3(0.13, 0.06, 0.08), Vector3(0.12, 0.1, 0.1), Vector3.ZERO, am)
		"crystal":
			var cr := _find_mat("crystal", Color(0.72, 0.88, 1.0, 0.8), 0.06, 0.0, 0.5, Color("9fd0ff"))
			var spike := CylinderMesh.new()
			spike.top_radius = 0.0
			spike.bottom_radius = 0.5
			spike.height = 1.0
			spike.radial_segments = 6
			for k in 4:
				# One six-sided column with a point, the middle one upright, the others leaning out from it.
				var ca: float = float(k) * 1.7
				var ch: float = [0.5, 0.34, 0.27, 0.2][k]
				var cn := Node3D.new()
				cn.position = Vector3(cos(ca), 0, sin(ca)) * 0.07 * float(mini(k, 1))
				cn.rotation = Vector3(sin(ca), 0, -cos(ca)) * 0.4 * float(mini(k, 1))
				n.add_child(cn)
				_piece(cn, cyl, Vector3(0, ch * 0.4, 0), Vector3(0.11, ch * 0.8, 0.11), Vector3.ZERO, cr)
				_piece(cn, spike, Vector3(0, ch * 0.8 + 0.07, 0), Vector3(0.11, 0.14, 0.11), Vector3.ZERO, cr)
		_:
			_piece(n, cyl, Vector3(0, 0.07, 0), Vector3(0.08, 0.7, 0.08), Vector3(PI / 2.0, 0.4, 0), bone)
			for sz in [-0.35, 0.35]:
				_piece(n, sph, Vector3(0, 0.07, sz).rotated(Vector3.UP, 0.4), Vector3(0.14, 0.12, 0.12), Vector3.ZERO, bone)
	# Look pass 2026-12-28: every few seconds a find catches the light (a small four-pointed star, by day or night),
	# so a wolf walking by has a chance to notice it without Sense.
	var tw := MeshInstance3D.new()
	var tq := QuadMesh.new()
	tq.size = Vector2(0.7, 0.7)
	tw.mesh = tq
	tw.position = Vector3(0, 0.28, 0)
	if not _mats.has("twinkle_m"):
		_mats["twinkle_m"] = _shader_mat("twinkle", TWINKLE_SHADER)
	tw.material_override = _mats["twinkle_m"]
	tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(tw)
	return n

const TWINKLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float tw;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tw = pow(max(0.0, sin(TIME * 1.7 + o.x * 0.71 + o.z * 1.37)), 8.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	VERTEX *= 0.6 + 0.8 * tw;
}
void fragment() {
	vec2 p = abs(UV - 0.5);
	float star = max(0.0, 1.0 - p.x * 16.0) * max(0.0, 1.0 - p.y * 2.2) + max(0.0, 1.0 - p.y * 16.0) * max(0.0, 1.0 - p.x * 2.2);
	star += max(0.0, 1.0 - length(p) * 9.0) * 0.8;
	ALBEDO = vec3(1.0, 0.95, 0.8);
	ALPHA = clamp(star, 0.0, 1.0) * tw * 0.85;
}
"""

## A find's own material, made once: colour (alpha below 1 = see-through), roughness, metal, and a glow of its own.
func _find_mat(key: String, col: Color, rough: float, metal: float, glow: float, glow_c: Color = Color.WHITE) -> StandardMaterial3D:
	var k := "find_" + key
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		if col.a < 0.99:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = glow_c if glow_c != Color.WHITE else Color(col.r, col.g, col.b)
			m.emission_energy_multiplier = glow
		_mats[k] = m
	return _mats[k]

## An old kill: a ribcage of bones, and a dark red heap of meat while any is left.
func _kill_model() -> Array:
	var n := Node3D.new()
	var bone := _bone_mat()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 6
	_piece(n, cyl, Vector3(0, 0.12, 0), Vector3(0.08, 1.4, 0.08), Vector3(PI / 2.0, 0, 0), bone)
	for k in 5:
		for side in [-1.0, 1.0]:
			_piece(n, cyl, Vector3(side * 0.18, 0.26, -0.45 + k * 0.22), Vector3(0.04, 0.55, 0.04), Vector3(0, 0, side * 0.55), bone)
	var meat_mat := StandardMaterial3D.new()
	meat_mat.albedo_color = Color("6e2420")
	meat_mat.roughness = 0.55
	var meat := Node3D.new()
	var sph := SphereMesh.new()
	sph.radial_segments = 10
	sph.rings = 6
	_piece(meat, sph, Vector3(0, 0.18, 0.1), Vector3(0.6, 0.3, 0.9), Vector3.ZERO, meat_mat)
	n.add_child(meat)
	return [n, meat]

func _build_extras(t) -> void:
	_finds_n.clear()
	_kills_n.clear()
	_berry_n.clear()
	var e = game.engine
	for fd in e.finds:
		await breath()
		var fm := _find_model(str(fd.kind))
		fm.position = to3(fd.p, 0.02)
		fm.rotation.y = float(hash(str(fd.id)) % 628) / 100.0
		fm.scale = Vector3.ONE * 1.4
		fm.visible = not bool(fd.got)
		land.add_child(fm)
		_near_only(fm, 70.0)   # 120 more of them since the big land (2026-12-16): small things, drawn only near
		_finds_n[fd.id] = fm
	for cc in e.carcasses:
		await breath()
		var km: Array = _kill_model()
		var kn: Node3D = km[0]
		kn.position = to3(cc.p, 0.0)
		kn.rotation.y = fposmod((cc.p as Vector2).x * 0.013, TAU)
		kn.scale = Vector3.ONE * (1.9 if str(cc.sp) == "bison" else 1.5)
		land.add_child(kn)
		_near_only(kn, 90.0)
		_kills_n.append(km)
	for bb in e.berries:
		await breath()
		var full := _prop("BushBerries_1", bb.p, 1.3, fposmod((bb.p as Vector2).y * 0.01, TAU))
		var bare := _prop("Bush_1", bb.p, 1.25, fposmod((bb.p as Vector2).y * 0.01, TAU))
		_near_only(full, 90.0)
		_near_only(bare, 90.0)
		_berry_n.append([full, bare])
	# The cave: a dark hollow under a heap of big snowy boulders, an opening facing south.
	for pl in e.places:
		if str(pl.kind) != "cave":
			continue
		await breath()
		if not e.hollow_at(pl.p).is_empty():
			continue   # the big land's hidden caves are hollows (wolf_pack_meet3d.gd)
		var c: Vector2 = pl.p
		# Boulders heaped round the north side; the mouth looks south, down the trail.
		var rk: String = "Rock_Snow_%d" if float(t.snow_at(c)) > 0.4 else "Rock_%d"   # Wind Hollow is out on the grass
		for i in 9:
			var a := -PI * 0.92 + float(i) / 8.0 * PI * 0.84
			_prop(rk % (1 + i % 3), c + Vector2.from_angle(a) * 300.0, 4.6 + 1.2 * (i % 2), a)
		_prop(rk % 2, c + Vector2(0, -230), 8.0, 0.4)
		_prop(rk % 1, c + Vector2(-150, -170), 6.0, 1.7)
		_prop(rk % 3, c + Vector2(160, -160), 6.2, 2.9)
		var hole := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radial_segments = 12
		hm.rings = 6
		hole.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color("0b0c10")
		hmat.roughness = 1.0
		hole.material_override = hmat
		hole.scale = Vector3(3.2, 2.4, 1.6)
		hole.position = to3(c + Vector2(0, -90), 0.6)
		land.add_child(hole)

## Everything drawn in n stops being drawn past `m` metres.
static func _near_only(n: Node, m: float) -> void:
	if n == null:
		return
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = m
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = m

## Finds vanish once kept and glint under Sense (the nose finds them before the eyes); meat goes as it is eaten;
## a bush shows its berries only while it has some.
func _sync_extras(delta: float) -> void:
	var e = game.engine
	_glint_t += delta
	var glint: float = float(game._focus()) if game.has_method("_focus") else 0.0
	var bm := _bone_mat()
	bm.emission_energy_multiplier = glint * (0.9 + 0.5 * sin(_glint_t * 5.0))
	if _mats.has("find_glow"):
		(_mats["find_glow"] as StandardMaterial3D).albedo_color.a = glint * (0.22 + 0.08 * sin(_glint_t * 3.0))
	for fd in e.finds:
		var n: Node3D = _finds_n.get(fd.id)
		if n != null:
			n.visible = not bool(fd.got)
	for i in mini(_kills_n.size(), e.carcasses.size()):
		var meat: Node3D = _kills_n[i][1]
		var k: float = clampf(float(e.carcasses[i].meat) / float(e.MEAT), 0.0, 1.0)
		meat.visible = k > 0.02
		meat.scale = Vector3.ONE * (0.4 + 0.6 * k)
		if bool(e.carcasses[i].get("dyn", false)):
			# Another hunter's kill (life layer): it lies where that hunter left it, and is gone once it is old or eaten.
			var kn2: Node3D = _kills_n[i][0]
			kn2.visible = k > 0.02
			if kn2.visible:
				kn2.position = to3(e.carcasses[i].p, 0.0)
	for i in mini(_berry_n.size(), e.berries.size()):
		var has: bool = int(e.berries[i].n) > 0
		if _berry_n[i][0] != null:
			_berry_n[i][0].visible = has
		if _berry_n[i][1] != null:
			_berry_n[i][1].visible = not has

## Foxes: part of the scenery (the engine does not know them). They potter about their own spot
## and bolt when a wolf comes near. White in the snow.
func _spawn_foxes(t) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(game.engine.seed_used) * 31 + 7
	var n := 3 + int(t.world.x * t.world.y / 9.0e7)
	for i in n:
		var p := Vector2(r.randf_range(0.08, 0.92), r.randf_range(0.08, 0.92)) * (t.world as Vector2)
		p = t.dry_spot(p)
		if p.distance_to(game.engine.den) < 1500.0:
			continue
		# var b := _beast("Fox", 0.95)   (2026-12-31: a hundred animals built, one or two ever seen at a time: see _fox_node)
		foxes.append({"p": p, "v": Vector2.ZERO, "home": p, "t": r.randf() * 3.0, "flee": 0.0, "dir": Vector2.from_angle(r.randf() * TAU), "walk": false, "n": null})
		await breath()
	for i in mini(3, foxes.size()):
		_fox_pool.append(_new_fox())
		await breath()

## A fox gets its body when it comes into sight and gives it back when it is out of it: a few are enough for all.
var _fox_pool: Array = []
func _new_fox() -> Node3D:
	var b := _beast("Fox", 0.95)
	_coat(b, ["e6e9ec", "fafbfc"] if game.engine.terrain.snowy else ["c9682c", "f0e6d6"])
	_fox_sleeps(b, true)
	return b

func _fox_sleeps(b: Node3D, on: bool) -> void:
	b.visible = not on
	var ap = b.get_meta("ap") if b.has_meta("ap") else null
	if ap is AnimationMixer:
		(ap as AnimationMixer).active = not on

func _fox_node(f: Dictionary) -> Node3D:
	var b: Node3D = _fox_pool.pop_back() if not _fox_pool.is_empty() else _new_fox()
	_fox_sleeps(b, false)
	for k in ["lp", "sp", "px"]:       # what _animate remembers of the last one
		if b.has_meta(k):
			b.remove_meta(k)
	b.rotation = Vector3(0.0, atan2((f.dir as Vector2).x, (f.dir as Vector2).y), 0.0)
	f.n = b
	return b

func _tick_foxes(delta: float) -> void:
	var e = game.engine
	var t = e.terrain
	# Only foxes in sight move (2026-12-17 frame-rate pass: 100 of them all over the big land took ~8 ms a frame);
	# one out of sight waits where it is, hidden, its animation still.
	var sight2: float = pow((vis_far + 40.0) / S, 2)
	for f in foxes:
		if (f.p as Vector2).distance_squared_to(e.hero.p) > sight2:
			if f.n != null:
				_fox_sleeps(f.n, true)
				_fox_pool.append(f.n)
				f.n = null
			continue
		if f.n == null:
			_fox_node(f)
		var near := INF
		var from := Vector2.ZERO
		var ws: Array = [e.hero]
		ws.append_array(e.pack)
		for w in ws:
			var d: float = (w.p as Vector2).distance_to(f.p)
			if d < near:
				near = d
				from = w.p
		if near < 620.0:
			f.flee = 2.5
			f.dir = (f.p - from).normalized() if near > 1.0 else Vector2.RIGHT
		f.t -= delta
		var speed := 0.0
		if f.flee > 0.0:
			f.flee -= delta
			speed = 440.0
			if f.flee <= 0.0:
				f.home = f.p   # it settles where it stopped
		elif f.t < 0.0:
			f.t = randf_range(2.0, 6.0)
			f.dir = Vector2.from_angle(randf() * TAU) if (f.p as Vector2).distance_to(f.home) < 500.0 else ((f.home as Vector2) - f.p).normalized()
			f.walk = randf() < 0.6
		elif bool(f.get("walk", false)):
			speed = 90.0
		var nxt: Vector2 = (f.p as Vector2) + (f.dir as Vector2) * speed * delta
		# Not into water, up a cliff or off the map: turn aside instead.
		if nxt.x < 80.0 or nxt.y < 80.0 or nxt.x > t.world.x - 80.0 or nxt.y > t.world.y - 80.0 or t.water_at(nxt) > 0.1 or absf(t.climb(f.p, nxt)) > 0.12:
			f.dir = (f.dir as Vector2).rotated(1.3)
			speed = 0.0
		else:
			f.p = nxt
		f.v = (f.dir as Vector2) * speed
		_animate(f.n, f.p, f.v, f.dir, "", delta)

# ---------- camera ----------

## Per-frame: animals follow the engine, the camera follows the hero.
func tick(delta: float, view: int, zoom: float) -> void:
	if game.engine.terrain == null or not is_instance_valid(land):
		return
	if game.engine.free:
		set_clock(game.engine.clock)
	_tick_stream(delta)
	_tick_tide()
	_tick_horizon()
	_tick_ripples(delta)
	_altitude(delta)
	_tick_cloud_shadow(delta)
	_sync_animals(delta)
	_sync_extras(delta)
	wild3d.sync(delta)
	_haze_far()
	_tier_tick()
	meet3d.sync(delta)
	if ravens != null:
		ravens.tick(delta)
	_camera(delta, view, zoom)
	air.tick(delta)
	# Sense: the colours drain (the eyes step back) and the scent in the air is what stands out.
	# var want_sat: float = lerpf(1.05, 0.3, air.sense_amount())
	var want_sat: float = lerpf(SAT_BASE, 0.3, air.sense_amount())
	if absf(want_sat - _sat) > 0.002:
		_sat = want_sat
		env.adjustment_saturation = _sat

func _camera(delta: float, view: int, zoom: float) -> void:
	var h: Dictionary = game.engine.hero
	var hp := to3(h.p, 0.9)
	var d: Vector2 = h.v if h.v.length() > 40.0 else h.face
	var want_pos: Vector3
	var want_look: Vector3
	if view == 0:
		if _orbit_t > 0.0:
			_orbit_t -= delta   # the player turned the camera: hold it a moment before easing back
		elif d.length() > 0.01:
			# 3.0 (was 2.2): the wolf now turns at a set speed (game TURNS), so the camera keeps up closer.
			cam_yaw = lerp_angle(cam_yaw, atan2(d.x, d.y), minf(1.0, delta * 3.0))
		var fwd := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		# Closer and lower than the first 3D pass (7.5 back, 4.4 up): the wolf was a speck.
		var small := clampf(0.45 + 0.55 * float(game.E.STAGES[game.engine.stage].scale), 0.6, 1.1)   # a pup gets a closer camera
		var dist := 5.8 / zoom * small
		want_pos = hp - fwd * dist + Vector3(0, (2.1 / zoom + 0.5) * small, 0)
		# Never inside a slope: clear the highest ground between the wolf and the camera.
		var top := -INF
		for i in 6:
			var q := hp.lerp(want_pos, float(i) / 5.0)
			top = maxf(top, ground_y(Vector2(q.x, q.z) / S))
		want_pos.y = maxf(want_pos.y, top + 1.3)
		want_look = hp + fwd * 4.0 + Vector3(0, 0.5, 0)
	else:
		var dist := 15.0 / zoom
		var ang := deg_to_rad(58.0)   # steep enough that trees near the camera hide less
		want_pos = hp + Vector3(0, sin(ang), cos(ang)) * dist
		want_look = hp
	# var k := minf(1.0, delta * 5.0)
	# cam_pos = cam_pos.lerp(want_pos, k)
	# cam_look = cam_look.lerp(want_look, k)
	# cam.position = cam_pos
	# if cam_pos.distance_to(cam_look) > 0.01:
	#	cam.look_at(cam_look, Vector3.UP)
	# Look pass 2026-12-22: the camera hangs on two springs (critically damped: they catch up fast and settle without
	# a wobble) instead of closing a fixed share of the gap each frame. What it looks at is stiffer than where it
	# sits, so the wolf stays framed while the camera itself swings out a little on a hard turn or a sudden stop.
	if _cam_snap or delta >= 0.5:
		cam_pos = want_pos
		cam_look = want_look
		_cam_v = Vector3.ZERO
		_look_v = Vector3.ZERO
	else:
		var a: Array = _spring(cam_pos, want_pos, _cam_v, CAM_STIFF, delta)
		cam_pos = a[0]
		_cam_v = a[1]
		a = _spring(cam_look, want_look, _look_v, LOOK_STIFF, delta)
		cam_look = a[0]
		_look_v = a[1]
		# The spring may not carry the camera into a hillside either.
		cam_pos.y = maxf(cam_pos.y, ground_y(Vector2(cam_pos.x, cam_pos.z) / S) + 0.6)
	cam.position = cam_pos
	if cam_pos.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look, Vector3.UP)
	# The view widens a little at a run (62 -> 69 degrees at a full sprint), eased both ways.
	var sp: float = (h.v as Vector2).length()
	var trot: float = float(game.engine.TROT)
	var want_fov: float = FOV_BASE + FOV_RUN * smoothstep(trot * 1.08, trot * float(game.engine.SPRINT_MULT) * 0.97, sp)
	if view != 0:
		want_fov = FOV_BASE
	_fov = lerpf(_fov, want_fov, minf(1.0, delta * (2.2 if want_fov > _fov else 3.2)))
	if absf(cam.fov - _fov) > 0.02:
		cam.fov = _fov
	# Shake: what a blow leaves in `_trauma` drains away; the picture moves by its square (small knocks barely
	# show, a heavy one jolts), as small turns of the camera, never a slide (so nothing clips the ground).
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * TRAUMA_FADE)
		var sk: float = _trauma * _trauma * (0.35 if _calm_fx else 1.0)
		_shake_t += delta * 28.0
		cam.rotation += Vector3(
			(_shake_n.get_noise_1d(_shake_t) if _shake_n else 0.0) * deg_to_rad(1.5),
			(_shake_n.get_noise_1d(_shake_t + 71.3) if _shake_n else 0.0) * deg_to_rad(1.5),
			(_shake_n.get_noise_1d(_shake_t + 190.7) if _shake_n else 0.0) * deg_to_rad(2.2)) * sk * 2.0

## A spring that settles without overshoot: [new value, new speed].
static func _spring(cur: Vector3, target: Vector3, vel: Vector3, stiff: float, delta: float) -> Array:
	var x: Vector3 = cur - target
	var ex: float = exp(-stiff * delta)
	var tmp: Vector3 = (vel + x * stiff) * delta
	return [target + (x + tmp) * ex, (vel - tmp * stiff) * ex]

const CAM_STIFF := 7.5          # the camera's seat (1/s; higher = tighter)
const LOOK_STIFF := 12.0        # what it looks at
const FOV_BASE := 62.0
const FOV_RUN := 7.0
const TRAUMA_FADE := 1.5        # a full jolt is gone in two thirds of a second
var _cam_v := Vector3.ZERO
var _look_v := Vector3.ZERO
var _cam_snap := false
var _fov := 62.0
var _trauma := 0.0
var _shake_t := 0.0
var _shake_n: FastNoiseLite
var _calm_fx := false           # the app's "Effects: Reduced" (or the web build): the shake is a third as strong

## A knock to the camera (the game calls it on bites, blows and hard landings): 0.2 a nip, 0.5 a solid hit, 0.9 a
## bear's swipe. Adds up to 1 and drains away.
func shake(trauma: float) -> void:
	if _shake_n == null:
		_shake_n = FastNoiseLite.new()
		_shake_n.seed = 9
		_shake_n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_shake_n.frequency = 0.9
		_calm_fx = OS.has_feature("web")
		var f := FileAccess.open("user://fx.json", FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			_calm_fx = _calm_fx or (d is Dictionary and bool((d as Dictionary).get("reduce", false)))
	_trauma = clampf(_trauma + trauma, 0.0, 1.0)

## A puff where something hit or landed: "hit" (fur and dust off a bite or a blow, thrown along dir), "heavy" (a big
## one), "land" (dust from under the paws), "dodge" (a light swirl). p = world px, dir = world px direction.
func burst(kind: String, p: Vector2, dir: Vector2 = Vector2.ZERO) -> void:
	if air != null and air.has_method("burst"):
		air.burst(kind, p, dir)

## Far blur (High and up, never on a weak chip): only what lies past FAR_BLUR_AT metres softens, and only a little,
## so the wolf, the pack and anything in reach of a bite or a charge (all within ~25 m) stay sharp.
const FAR_BLUR_AT := 60.0
func _dof(q: int) -> void:
	if cam == null:
		return
	var on: bool = q >= 2 and not weak_gpu()
	if not on:
		cam.attributes = null
		return
	var at := CameraAttributesPractical.new()
	at.dof_blur_far_enabled = true
	at.dof_blur_far_distance = FAR_BLUR_AT
	at.dof_blur_far_transition = 90.0
	at.dof_blur_amount = 0.045
	cam.attributes = at

func snap() -> void:
	_cam_snap = true
	_camera(1.0, game.view_i, float(game.ZOOMS[game.zoom_i]))
	for i in 3:
		_camera(1.0, game.view_i, float(game.ZOOMS[game.zoom_i]))
	_cam_snap = false

## The gamepad's right stick turns the camera round the wolf; it stays put ORBIT_HOLD seconds.
const ORBIT_HOLD := 1.4
var _orbit_t := 0.0
func orbit(dyaw: float) -> void:
	cam_yaw = wrapf(cam_yaw - dyaw, -PI, PI)
	_orbit_t = ORBIT_HOLD

## Ground-plane forward of the camera in world px axes (for camera-relative steering).
func forward2() -> Vector2:
	return Vector2(sin(cam_yaw), cos(cam_yaw))

## Where a map point (on the ground, lifted by up metres) is on screen; far off screen if behind.
func screen_xy(p: Vector2, up: float = 0.0) -> Vector2:
	var q := to3(p, up)
	# Behind the camera, or so close to its plane that the projection shoots off to millions of
	# px (the game's little marker triangles then failed: "triangulation failed").
	if cam.is_position_behind(q) or -(cam.global_transform.affine_inverse() * q).z < 0.4:
		return OFF_SCREEN
	return cam.unproject_position(q).clamp(OFF_SCREEN, -OFF_SCREEN)

## The model templates live outside the tree: free them with the world (else they leak at exit).
func _exit_tree() -> void:
	if is_inside_tree():
		get_viewport().scaling_3d_scale = 1.0   # the Display setting is this game's own; the hub draws at full size
		if _aa_was.size() == 2:   # and the smoothing as the view had it
			get_viewport().msaa_3d = _aa_was[0]
			get_viewport().screen_space_aa = _aa_was[1]
	for n in _scenes.values():
		if n != null and is_instance_valid(n):
			n.free()
	_scenes.clear()
