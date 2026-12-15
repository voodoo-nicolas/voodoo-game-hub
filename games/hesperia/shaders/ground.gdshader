shader_type canvas_item;
// Hesperia outdoor ground (2026-12-12, owner: "a world that appears more natural", like Thrust / Stonewater).
// One full-map quad painted per screen pixel instead of 16 px tile pictures: the map's letters become two
// small mask textures (one texel per tile, game/ground.gd), read through a noise warp so every border between
// grass, sand, sea, marsh and rock is an irregular natural line, never a row of squares. Collision is still
// the tile grid (area.gd); the picture strays at most ~3 px from it.
// mask_a: R sand, G sea, B marsh water, A mud.   mask_b: R rock, G worn dirt, B sea depth, A tree shade.

uniform sampler2D mask_a : filter_linear, repeat_disable;
uniform sampler2D mask_b : filter_linear, repeat_disable;
uniform vec2 map_px = vec2(512.0, 512.0);
uniform sampler2D land : filter_linear, repeat_disable;   // terrain generator: R height, G water flow, B relief shade / 1.4
uniform float land_k = 0.0;        // 1 = the map has generated land (ground.gd), 0 = flat as before
uniform float snap = 0.0;          // 1 = paint on the 1 px world grid (chunky pixels)

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + vec2(41.3, 17.9)));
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
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v / 0.875;
}

// 0..1 across a mask border, with a ragged 1-2 px fringe.
float edge(float m, float rag) {
	return smoothstep(0.46, 0.54, m + rag);
}

void fragment() {
	vec2 wp = wpos;
	if (snap > 0.5) {
		wp = floor(wp) + 0.5;
	}
	float t = TIME;
	// the warp that makes tile borders wander
	vec2 warp = vec2(fbm(wp * 0.075), fbm(wp * 0.075 + vec2(31.7, 12.3))) - 0.5;
	vec2 fine2 = vec2(vnoise(wp * 0.42), vnoise(wp * 0.42 + vec2(9.1, 4.4))) - 0.5;
	vec2 uv = (wp + warp * 11.0 + fine2 * 2.6) / map_px;
	vec4 a = texture(mask_a, uv);
	vec4 b = texture(mask_b, uv);
	float rag = (vnoise(wp * 1.1) - 0.5) * 0.14;

	float big = fbm(wp * 0.017 + vec2(3.0, 8.0));
	float mid = fbm(wp * 0.06);
	float grain = vnoise(wp * vec2(2.3, 0.9));

	// ---- grass: darker clumps, sunny meadow patches, blades, flowers in the meadows
	vec3 col = mix(vec3(0.29, 0.54, 0.25), vec3(0.40, 0.65, 0.29), smoothstep(0.3, 0.7, mid));
	float meadow = smoothstep(0.5, 0.7, big);
	col = mix(col, vec3(0.55, 0.70, 0.30), meadow * 0.6);
	col *= 0.95 + 0.10 * grain;
	// generated land: lusher, darker grass where rain gathers, paler dry grass on the high ground
	vec3 ld = texture(land, (wp + warp * 5.0) / map_px).rgb;
	float lush = smoothstep(0.30, 0.62, ld.g + (mid - 0.5) * 0.25) * land_k;
	float high = smoothstep(0.52, 0.80, ld.r + (big - 0.5) * 0.2) * land_k;
	col = mix(col, vec3(0.21, 0.47, 0.23) * (0.94 + 0.12 * grain), lush * 0.6);
	col = mix(col, vec3(0.63, 0.68, 0.36), high * (1.0 - lush) * 0.55);
	{
		vec2 c = floor(wp / 6.0);
		vec2 r = hash2(c);
		vec2 d = wp - (c + 0.2 + 0.6 * r) * 6.0;
		float blade = step(abs(d.x - d.y * 0.25 * (r.x - 0.5) * 4.0), 0.55) * step(abs(d.y), 1.7) * step(0.45, hash(c + 5.0));
		col = mix(col, col * (r.y > 0.5 ? 1.15 : 0.86), blade);
		vec2 fc = floor(wp / 10.0);
		vec2 fr = hash2(fc + 77.0);
		vec2 fd = wp - (fc + 0.2 + 0.6 * fr) * 10.0;
		float chance = step(1.0 - (0.05 + 0.4 * meadow), hash(fc + 3.3)) * (1.0 - land_k);   // with generated land the flowers are the tile art (ground.gd)
		float pick = hash(fc + 9.9);
		vec3 petal = pick < 0.3 ? vec3(0.98, 0.96, 0.9) : (pick < 0.55 ? vec3(0.98, 0.82, 0.25) : (pick < 0.8 ? vec3(0.9, 0.3, 0.25) : vec3(0.68, 0.5, 0.9)));
		float fl = length(fd);
		col = mix(col, petal, chance * (1.0 - smoothstep(1.0, 1.5, fl)));
		col = mix(col, vec3(0.95, 0.7, 0.15), chance * (1.0 - smoothstep(0.3, 0.6, fl)) * step(pick, 0.3));
	}
	// worn dirt by doors and along the houses
	float wear = smoothstep(0.3, 0.62, b.g + (fbm(wp * 0.16 + 4.0) - 0.5) * 0.55);
	vec3 dirt = vec3(0.58, 0.47, 0.31) * (0.86 + 0.26 * fbm(wp * 0.5)) * (0.96 + 0.08 * grain);
	col = mix(col, dirt, wear * 0.88);
	// soft shade under the trees
	col *= 1.0 - 0.26 * smoothstep(0.15, 0.75, b.a);

	// ---- mud (marsh)
	float mudk = edge(a.a, rag);
	vec3 mud = mix(vec3(0.30, 0.25, 0.16), vec3(0.40, 0.33, 0.21), fbm(wp * 0.11 + 2.0));
	mud = mix(mud, vec3(0.26, 0.33, 0.20), smoothstep(0.55, 0.75, fbm(wp * 0.05 + 11.0)) * 0.6);   // moss
	mud *= 0.9 + 0.2 * grain;
	col = mix(col, mud, mudk);

	// ---- sand: wind ripples, speckles, a darker wet band by the water
	float sandk = edge(a.r, rag);
	vec3 sand = mix(vec3(0.84, 0.74, 0.50), vec3(0.93, 0.85, 0.62), fbm(wp * 0.05 + 6.0));
	float rip = sin(wp.y * 0.85 + fbm(wp * 0.04) * 9.0 + wp.x * 0.08);
	sand *= 1.0 - 0.05 * smoothstep(0.6, 1.0, rip);
	sand *= 0.96 + 0.08 * hash(floor(wp * 1.0));
	float wet = smoothstep(0.12, 0.46, a.g + 0.03 * sin(t * 1.1 + wp.x * 0.07));
	sand = mix(sand, vec3(0.66, 0.56, 0.40), wet * 0.75);
	col = mix(col, col * 0.78, sandk * (1.0 - smoothstep(0.5, 0.66, a.r + rag)) * (1.0 - mudk));   // turf lip shadow
	col = mix(col, sand, sandk * (1.0 - smoothstep(0.5, 0.66, a.r + rag) * 0.0));

	// relief from the generated heights: slopes facing the sun lighter, the far sides and hollows darker
	col *= mix(1.0, clamp(0.56 + 0.60 * ld.b * 1.4, 0.72, 1.22), land_k);

	// ---- marsh water: still, murky, slow rings of light
	float mwk = edge(a.b, rag * 0.6);
	vec3 mw = mix(vec3(0.17, 0.33, 0.33), vec3(0.24, 0.42, 0.40), fbm(wp * 0.06 + vec2(t * 0.03, 0.0)));
	mw += vec3(0.25, 0.3, 0.25) * smoothstep(0.72, 0.8, fbm(wp * 0.12 + vec2(-t * 0.05, t * 0.04))) * 0.35;
	mw = mix(mw, vec3(0.12, 0.2, 0.16), (1.0 - smoothstep(0.5, 0.7, a.b)) * 0.6);                 // dark bank
	col = mix(col, mw, mwk);

	// ---- sea: shallow turquoise to deep blue, swell lines rolling in, foam on the shore, sun glints
	float swash = 0.035 * sin(t * 1.15 + wp.x * 0.06 + fbm(wp * 0.03) * 5.0);
	float seak = smoothstep(0.47, 0.53, a.g + swash + rag * 0.4);
	float depth = clamp(b.b + (a.g - 0.75) * 0.2, 0.0, 1.0);
	vec3 sea = mix(vec3(0.24, 0.70, 0.72), vec3(0.07, 0.27, 0.56), smoothstep(0.0, 0.85, depth));
	sea *= 0.94 + 0.12 * fbm(wp * 0.09 + vec2(t * 0.12, -t * 0.07));
	float roll = sin(depth * 26.0 + t * 1.3 + fbm(wp * 0.035) * 7.0);
	float crest = smoothstep(0.82, 0.98, roll) * (1.0 - smoothstep(0.05, 0.6, depth)) * smoothstep(0.35, 0.6, fbm(wp * 0.2 + vec2(t * 0.2, 0.0)));
	sea = mix(sea, vec3(0.93, 0.98, 1.0), crest * 0.7);
	float fringe = 1.0 - smoothstep(0.5, 0.62 + swash, a.g + rag * 0.5);
	sea = mix(sea, vec3(0.95, 0.99, 1.0), fringe * (0.65 + 0.35 * vnoise(wp * 0.8 + vec2(t * 0.6, 0.0))));
	{
		vec2 gc = floor(wp / vec2(9.0, 5.0));
		float tw = sin(t * 2.2 + hash(gc) * 40.0);
		vec2 gd = wp - (gc + 0.2 + 0.6 * hash2(gc + 2.0)) * vec2(9.0, 5.0);
		float gl = step(0.9, tw) * step(abs(gd.y), 0.5) * step(abs(gd.x), 1.6) * step(0.7, hash(gc + 6.0));
		sea += vec3(0.9, 0.95, 0.85) * gl * 0.75;
	}
	col = mix(col, sea, seak);

	// ---- rock: raised stone with a lit north-west rim, a shaded wall to the south, cast shade on the ground
	float rk = edge(b.r, rag * 0.7);
	vec2 off = vec2(3.0, 3.0) / map_px;
	float e = texture(mask_b, uv + off).r - texture(mask_b, uv - off).r;
	float south = texture(mask_b, uv + vec2(0.0, 7.0) / map_px).r;
	vec3 stone = mix(vec3(0.47, 0.44, 0.42), vec3(0.62, 0.57, 0.50), fbm(wp * 0.09 + 21.0));
	float crack = smoothstep(0.03, 0.0, abs(fbm(wp * 0.07 + 5.0) - 0.5));
	stone *= 0.9 + 0.2 * grain;
	stone *= 1.0 - 0.3 * crack;
	stone = mix(stone, vec3(0.33, 0.47, 0.25), smoothstep(0.6, 0.78, fbm(wp * 0.045 + 40.0)) * 0.55);   // moss and scrub on top
	stone *= 1.0 + clamp(e * 1.6, -0.3, 0.35);
	float wall = (1.0 - smoothstep(0.42, 0.56, south + rag)) ;
	vec3 face = vec3(0.34, 0.31, 0.32) * (0.8 + 0.4 * fbm(vec2(wp.x * 0.9, wp.y * 0.12)));
	stone = mix(stone, face, wall);
	float cast = texture(mask_b, uv - vec2(5.0, 6.0) / map_px).r;
	col *= 1.0 - 0.3 * smoothstep(0.4, 0.7, cast) * (1.0 - rk);
	col = mix(col, stone, rk);

	COLOR = vec4(col, 1.0);
}
