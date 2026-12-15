shader_type canvas_item;

// Stonewater terrain: Thrust's lit heightmap shader (hover_duel_terrain.gdshader,
// copied: packs can't share game files) taught rivers at many heights.
// TEXTURE / height_tex = height (R, 0..1, terraced ledges). info_tex: R water
// depth, G dirt trail, B forest floor. Same light, cast shadows, elevation
// paint and water look as Thrust; plus flowing water at any height, white
// waterfalls where water crosses a ledge, a trodden trail and dark forest floor.
// No lava / neon (Stonewater is Classic only).

uniform float t = 0.0;
uniform float sea = 0.3;
uniform float rock = 0.8;
uniform float relief = 90.0;      // how tall the hills look
uniform float face_k = 0.008;     // ledge drop per texel of rock wall (smaller = taller walls)
uniform float snowy = 0.0;       // 1 = snow lies on the ground (winter maps)
uniform float frozen = 0.0;      // 1 = water is ice
uniform float night = 0.0;       // 1 = moonlit
uniform float snow = 0.0;         // 1 = cap the high peaks with snow
uniform vec3 c_deep : source_color;
uniform vec3 c_shallow : source_color;
uniform vec3 c_shore : source_color;
uniform vec3 c_low : source_color;
uniform vec3 c_high : source_color;
uniform vec3 c_rock : source_color;

float hash(vec2 p) {
	// sin()-free hash: stays stable at large coordinates (no square artefacts).
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

uniform sampler2D height_tex : filter_linear, repeat_disable;   // same picture as TEXTURE
uniform sampler2D info_tex : filter_linear, repeat_disable;
uniform vec3 c_trail : source_color = vec3(0.47, 0.36, 0.22);
uniform vec3 c_forest : source_color = vec3(0.13, 0.24, 0.12);

float H(vec2 uv) {
	return texture(height_tex, uv).r;
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(height_tex, 0));
	vec2 grid = 1.0 / px;
	vec2 wp = UV * grid;                      // position in height texels
	float h = H(UV);
	vec4 inf = texture(info_tex, UV);
	float wet = inf.r + (fbm(wp * 0.7) - 0.5) * 0.08;
	float is_w = smoothstep(0.05, 0.1, wet);
	// Fine detail so close-up ground has texture, not flat colour.
	float detail = fbm(wp * 0.9) - 0.5;
	float hd = h + detail * 0.012;

	// Normal from the height field (land only; water is flat).
	float hl = H(UV - vec2(px.x, 0.0));
	float hr = H(UV + vec2(px.x, 0.0));
	float hu = H(UV - vec2(0.0, px.y));
	float hdn = H(UV + vec2(0.0, px.y));
	vec2 g = vec2(max(hr, sea) - max(hl, sea), max(hdn, sea) - max(hu, sea)) * 0.5;
	g += vec2(fbm(wp * 0.9 + vec2(0.31, 0.0)) - fbm(wp * 0.9 - vec2(0.31, 0.0)),
		fbm(wp * 0.9 + vec2(0.0, 0.31)) - fbm(wp * 0.9 - vec2(0.0, 0.31))) * 0.004;
	vec3 n = normalize(vec3(-g * relief, 1.0));
	float slope = 1.0 - n.z;

	vec3 sun = normalize(vec3(-0.55, -0.65, 0.55));
	float diff = max(dot(n, sun), 0.0);

	// Cast shadow: march toward the sun; if terrain rises above the ray we are shaded.
	float sh = 1.0;
	float base = max(h, sea);
	vec2 step2 = normalize(sun.xy) * px * 1.6;
	float rise = sun.z / length(sun.xy) * 1.6 / relief;
	for (int i = 1; i <= 14; i++) {
		float fi = float(i);
		float th = max(H(UV + step2 * fi), sea);
		float ray = base + rise * fi;
		sh = min(sh, clamp(1.0 - (th - ray) * 18.0, 0.0, 1.0));
	}
	sh = mix(0.45, 1.0, sh);

	// Cliff faces (2026-11-25, owner: taller cliffs): the map is seen a little from
	// the south, so under every ledge its rock wall shows, as tall as the drop.
	// A pixel is wall when ground up to 20 texels north stands higher than i * face_k.
	// Sampled every 2 texels (10 reads, phones). rim = texels up to the ledge's lip.
	float face = 0.0;
	float foot = 0.0;
	float rim = 99.0;
	for (int i = 1; i <= 10; i++) {
		float fi = float(i) * 2.0;
		float up = H(UV - vec2(0.0, px.y * fi)) - h;
		face = max(face, smoothstep(0.0, 0.012, up - fi * face_k));
		foot = max(foot, smoothstep(0.0, 0.02, up - 0.06) * (1.0 - fi / 21.0));
		if (rim > 98.0 && up > 0.04) {
			rim = fi;
		}
	}
	float face_raw = face;
	face *= 1.0 - is_w;
	vec3 col;
	if (is_w > 0.5 || h < sea) {
		float depth = clamp(max((sea - h) / 0.14, (wet - 0.05) * 1.3), 0.0, 1.0);
		if (false) {
			float churn = fbm(wp * 0.05 + vec2(t * 0.06, -t * 0.04));
			float crust = smoothstep(0.52, 0.68, fbm(wp * 0.09 - vec2(t * 0.02, t * 0.03)));
			vec3 hot = mix(c_shallow, vec3(1.0, 0.85, 0.35), churn * churn);
			col = mix(hot, c_deep * 0.5, crust * 0.8);
			col *= 1.0 + 0.25 * sin(t * 1.8 + churn * 8.0);
			sh = 1.0;
			diff = 1.0;
		} else {
			col = mix(c_shallow, c_deep, smoothstep(0.0, 1.0, depth));
			// Waves: perturbed normal, sun glints, fresnel-ish sky tint.
			vec2 wv = vec2(
				sin(wp.x * 0.35 + t * 1.6) + sin((wp.x + wp.y) * 0.21 + t * 1.1) + (fbm(wp * 0.25 + t * 0.2) - 0.5) * 2.0,
				sin(wp.y * 0.41 - t * 1.3) + sin((wp.x - wp.y) * 0.17 - t * 0.9) + (fbm(wp * 0.25 - t * 0.2) - 0.5) * 2.0);
			vec3 wn = normalize(vec3(wv * 0.08, 1.0));
			vec3 view = vec3(0.0, 0.0, 1.0);
			float spec = pow(max(dot(reflect(-sun, wn), view), 0.0), 60.0);
			col += vec3(1.0, 0.97, 0.88) * spec * 0.9 * sh;
			col += vec3(0.12, 0.16, 0.2) * (1.0 - wn.z) * 6.0;
			// Shore foam where it gets shallow.
			float foam = smoothstep(0.08, 0.0, depth) * (0.6 + 0.4 * sin(t * 2.0 + wp.x * 0.5 + wp.y * 0.3));
			col = mix(col, vec3(0.92, 0.96, 1.0), foam * 0.55);
			diff = 0.85 + 0.15 * wn.z;
			if (frozen > 0.5) {
				// Ice: pale blue glass, long cracks and a hard glint instead of waves and foam.
				float crack = smoothstep(0.012, 0.0, abs(fbm(wp * 0.05) - 0.5)) * 0.22 + smoothstep(0.008, 0.0, abs(fbm(wp * 0.11 + 4.0) - 0.5)) * 0.15;
				vec3 ice = mix(vec3(0.78, 0.88, 0.94), vec3(0.58, 0.74, 0.86), smoothstep(0.0, 1.0, depth) * 0.6);
				ice *= 0.92 + 0.12 * fbm(wp * 0.3);
				ice = mix(ice, vec3(0.95, 0.99, 1.0), crack);
				float gl = pow(max(dot(reflect(-sun, normalize(vec3((fbm(wp * 0.4) - 0.5) * 0.12, (fbm(wp * 0.4 + 7.0) - 0.5) * 0.12, 1.0))), view), 0.0), 40.0);
				col = ice + vec3(1.0) * gl * 0.5 * sh;
				diff = 0.9;
			}
			// Waterfall: water running down a ledge turns to white streaks falling south.
			float fall = max(smoothstep(0.25, 0.5, slope), face_raw);
			float streak = smoothstep(0.35, 0.8, fbm(vec2(wp.x * 2.2, wp.y * 0.35 - t * 3.0)));
			col = mix(col, vec3(0.93, 0.97, 1.0), fall * (0.55 + 0.45 * streak));
			sh = mix(sh, 1.0, fall * 0.6);
		}
	} else {
		float land = clamp((hd - sea) / max(rock - sea, 0.01), 0.0, 1.0);
		vec3 lowc = mix(c_low, c_high, smoothstep(0.05, 1.0, land));
		// Patches of lighter/darker vegetation or sand.
		lowc *= 0.9 + 0.2 * fbm(wp * 0.18);
		// Sunny yellow-green meadows and bare dirt patches (like a painted battle map).
		float mdw = smoothstep(0.55, 0.72, fbm(wp * 0.035 + vec2(3.1, 7.7)));
		lowc = mix(lowc, vec3(0.62, 0.66, 0.24), mdw * 0.6 * (1.0 - inf.b));
		float dirt = smoothstep(0.66, 0.74, fbm(wp * 0.11 + vec2(9.0, 1.0)));
		lowc = mix(lowc, c_trail * (0.85 + 0.3 * fbm(wp * 2.0)), dirt * 0.7);
		col = mix(c_shore, lowc, smoothstep(sea + 0.006, sea + 0.035, hd));
		// Rock: high ground and steep faces.
		float rk = max(smoothstep(rock - 0.03, rock + 0.01, hd), smoothstep(0.35, 0.6, slope) * 0.85);
		vec3 rc = c_rock * (0.82 + 0.3 * fbm(wp * 0.6));
		col = mix(col, rc, rk);
		// Snow on the highest peaks (and in every theme on the very top).
		float sn = smoothstep(rock + 0.06, rock + 0.12, hd) * (0.5 + 0.5 * snow);
		sn *= 1.0 - smoothstep(0.45, 0.7, slope);
		col = mix(col, vec3(0.95, 0.97, 1.0), sn);
		// Forest floor, the trodden trail, a dark wet edge along water.
		col = mix(col, c_forest * (0.85 + 0.3 * fbm(wp * 1.1)), inf.b * 0.75 * (1.0 - rk));
		float tr = smoothstep(0.35, 0.7, inf.g + (fbm(wp * 1.4) - 0.5) * 0.3);
		col = mix(col, c_trail * (0.8 + 0.35 * fbm(wp * 2.5)), tr * 0.9);
		col *= 1.0 - 0.2 * smoothstep(0.0, 0.05, wet);
		// Winter: snow lies on the flat ground, thinner on steep rock, in the trodden trail
		// and under the pines; drifts and wind ripples break it up.
		if (snowy > 0.5) {
			float drift = 0.88 + 0.12 * fbm(wp * 0.35) + 0.05 * sin(wp.x * 0.5 + fbm(wp * 0.2) * 6.0);
			float cover = 1.0 - smoothstep(0.35, 0.65, slope) * 0.75;
			cover *= 1.0 - tr * 0.55 - inf.b * 0.25;
			col = mix(col, vec3(0.93, 0.96, 1.0) * drift, clamp(cover, 0.0, 1.0) * 0.92);
		}
	}

	// Lighting: sun + sky ambient, with soft cast shadows.
	vec3 sky = vec3(0.55, 0.62, 0.75);
	vec3 lit = col * (sky * (0.38 + 0.22 * n.z) + vec3(1.0, 0.95, 0.85) * diff * 0.95 * sh);

	// The rock wall: vertical cracks and strata, warm stone, lit near the top and
	// darker toward the foot, a ragged fringe of grass hanging over the lip.
	if (face > 0.001) {
		float cracks = fbm(vec2(wp.x * 1.6, wp.y * 0.12));
		float strata = 0.5 + 0.5 * sin(wp.y * 1.3 + fbm(wp * 0.4) * 5.0);
		vec3 stone = mix(c_rock, vec3(0.62, 0.55, 0.46), 0.35 + 0.3 * fbm(wp * 0.07));
		vec3 wall = stone * (0.62 + 0.4 * cracks + 0.12 * strata);
		float depth = clamp((rim - 2.0) / 16.0, 0.0, 1.0);
		wall *= mix(1.08, 0.62, depth);
		// Moss and grass streaks running down from the top.
		float moss = smoothstep(0.55, 0.75, fbm(vec2(wp.x * 0.9, wp.y * 0.08))) * (1.0 - depth);
		wall = mix(wall, c_high * 0.8, moss * 0.6);
		vec3 wl = wall * (sky * 0.6 + vec3(1.0, 0.95, 0.85) * 0.45 * sh);
		// Grass lip: a jagged band hanging over the first texels below the edge.
		float lip = 1.0 - smoothstep(1.0, 3.5, rim + (fbm(wp * 1.7) - 0.5) * 4.0);
		vec3 grass = c_high * (0.75 + 0.3 * fbm(wp * 2.0)) * (sky * 0.5 + vec3(1.0, 0.95, 0.85) * 0.6);
		wl = mix(wl, grass, lip);
		lit = mix(lit, wl, face);
	}
	// Shade on the ground at the foot of a wall.
	lit *= 1.0 - 0.35 * foot * (1.0 - face);
	// Cloud shadows.
	vec2 cp = wp / 60.0;
	float cloud = smoothstep(0.55, 0.8, fbm(cp * 1.3 + vec2(t * 0.03, t * 0.012)));
	lit *= 1.0 - 0.16 * cloud;
	// Grade: a touch more saturation and contrast so ships and pickups pop.
	lit = mix(vec3(dot(lit, vec3(0.3, 0.59, 0.11))), lit, 1.2);
	lit = mix(lit, lit * lit * (3.0 - 2.0 * min(lit, vec3(1.0))), 0.35);

	vec2 q = SCREEN_UV - 0.5;
	lit *= (1.0 - 0.6 * dot(q, q)) * vec3(0.97, 0.99, 1.03);
	if (night > 0.5) {
		lit = mix(lit, vec3(dot(lit, vec3(0.3, 0.59, 0.11))) * vec3(0.55, 0.7, 1.15), 0.7) * 0.62;
	}
	COLOR = vec4(lit, 1.0);
}
