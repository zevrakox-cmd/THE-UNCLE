shader_type sky;
// THE UNCLE - realistic night sky (all renderers, quality-scaled).
//   - a dark Rayleigh-style gradient with airglow at the horizon and sodium light pollution from the city
//   - Mie forward scattering around the moon (a soft corona plus a wide glow)
//   - round stars of different brightness and colour temperature, dimmed and reddened near the horizon
//   - the Milky Way: a faint band with dark dust lanes (High / Ultra)
//   - a real-looking moon: limb darkening, maria, a gibbous terminator, HDR bright (it blooms with glow on)
//   - a moonlit cloud layer projected on a plane (perspective-correct), drifting; silver edges toward the moon
// quality: 0 Low (no clouds detail, no Milky Way), 1 Medium, 2 High, 3 Ultra. The radiance cubemap pass is cheap.

uniform vec3 moon_dir = vec3(0.369, 0.60, 0.70);
uniform vec3 pollution_dir = vec3(-0.8, 0.0, 0.6);      // where the city glow sits (Karachi)
uniform float pollution = 1.0;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform vec2 wind = vec2(0.0030, 0.0011);   // visible drift (x2.75 of the over-slowed value); x1.8 more in the storm
uniform float storm : hint_range(0.0, 1.0) = 0.0;   // atmosphere.gd: 1 while storm.gd runs - a dark, heavy, low sky
uniform vec3 fog_col : source_color = vec3(0.04, 0.05, 0.075);   // the scene's fog colour: the horizon melts into it
uniform int quality : hint_range(0, 3) = 2;
uniform float brightness = 1.0;
uniform float lightning = 0.0;   // storm.gd: 0..1 while a bolt lights the clouds from inside

const vec3 ZENITH = vec3(0.0026, 0.0046, 0.0125);
const vec3 HORIZON = vec3(0.026, 0.038, 0.066);
const vec3 SODIUM = vec3(0.17, 0.085, 0.032);
const vec3 MOONLIGHT = vec3(0.78, 0.83, 0.95);

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm2(vec2 p, int oct) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		if (i >= oct) break;
		s += a * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}

float fbm3(vec3 p, int oct) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		if (i >= oct) break;
		s += a * noise3(p);
		p = p * 2.02 + vec3(5.3, 1.7, 9.1);
		a *= 0.5;
	}
	return s;
}

// one star per cell, at a jittered point: round, anti-aliased, a power-law brightness
vec3 star_layer(vec3 d, float res, float density, float size) {
	vec3 g = d * res;
	vec3 cell = floor(g);
	vec3 r = hash33(cell);
	if (r.x > density) return vec3(0.0);
	vec3 c = cell + 0.25 + r * 0.5;
	float dist = length(g - c);
	float mag = pow(hash13(cell + 7.3), 14.0) * 5.0 + 0.12;       // most stars faint, a few bright
	float core = 1.0 - smoothstep(0.0, size * (0.6 + mag * 0.3), dist);
	float tw = 0.82 + 0.18 * sin(TIME * (1.3 + r.y * 3.7) + r.z * 40.0);
	vec3 tint = mix(vec3(0.66, 0.78, 1.0), vec3(1.0, 0.84, 0.62), r.z);  // hot blue .. cool orange
	return tint * core * mag * tw;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 m = normalize(moon_dir);
	float h = d.y;
	float hp = max(h, 0.0);
	float md = dot(d, m);
	bool cheap = AT_CUBEMAP_PASS || quality <= 0;

	// ---- gradient: dark zenith, airglow at the horizon
	float grad = pow(1.0 - hp, 5.0);
	vec3 col = mix(ZENITH, HORIZON, grad);
	// sodium city glow low over one stretch of horizon + a faint ring all round
	vec2 dh = normalize(d.xz + vec2(1e-5));
	float lp = pow(max(dot(dh, normalize(pollution_dir.xz)), 0.0), 3.0);
	col += SODIUM * pollution * lp * exp(-hp * 9.0);
	col += vec3(0.012, 0.012, 0.016) * pollution * exp(-hp * 14.0);
	// moonlit sky: Mie forward scattering (corona + wide glow) and a little Rayleigh brightening
	float corona = exp((md - 1.0) * 900.0) * 0.9 + exp((md - 1.0) * 120.0) * 0.14 + exp((md - 1.0) * 12.0) * 0.035;
	col += MOONLIGHT * corona;
	col += vec3(0.006, 0.010, 0.022) * (0.5 + 0.5 * md) * (1.0 - grad * 0.5);

	float above = smoothstep(-0.01, 0.22, h);
	if (!cheap) {
		// ---- stars (extinction: fewer and redder toward the horizon; none in the moon's glare)
		float glare = 1.0 - smoothstep(0.93, 0.995, md);
		vec3 stars = star_layer(d, 300.0, 0.62, 0.32) + star_layer(d, 140.0, 0.30, 0.22) * 1.4;
		if (quality >= 2) stars += star_layer(d, 620.0, 0.75, 0.38) * 0.55;
		stars *= mix(vec3(1.0, 0.75, 0.55), vec3(1.0), smoothstep(0.05, 0.4, h));
		// ---- Milky Way: a band with dust lanes (and more faint stars inside it)
		if (quality >= 2) {
			vec3 n_mw = normalize(vec3(0.32, 0.55, -0.77));
			float bd = dot(d, n_mw);
			float band = exp(-bd * bd * 22.0);
			float dust = fbm3(d * 7.0, 4);
			float glow = band * (0.55 + 0.45 * fbm3(d * 18.0, 3)) * (1.0 - 0.8 * smoothstep(0.42, 0.66, dust));
			col += vec3(0.030, 0.034, 0.046) * glow * above * glare * (1.0 - storm);
			stars += star_layer(d, 900.0, 0.85 * band, 0.42) * 0.5 * band;
		}
		col += stars * above * glare * 0.9 * (1.0 - storm);   // nothing shines through a closed storm deck
	} else {
		col += vec3(0.6) * step(0.9975, hash13(floor(d * 260.0))) * above * (1.0 - storm);   // cheap stars (Low / cubemap)
	}

	// ---- the moon
	float mr = 0.0105;                                    // angular radius (a little larger than life, for the screen)
	float cosr = cos(mr);
	if (md > cos(mr * 1.15)) {
		vec3 t1 = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		vec3 t2 = cross(t1, m);
		vec2 uv = vec2(dot(d, t1), dot(d, t2)) / sin(mr);
		float rr = dot(uv, uv);
		float edge = 1.0 - smoothstep(0.92, 1.04, sqrt(rr));
		if (edge > 0.0) {
			vec3 nrm = vec3(uv, sqrt(max(1.0 - rr, 0.0)));
			float maria = fbm2(uv * 2.6 + 3.1, 4);
			float albedo = mix(0.62, 1.0, smoothstep(0.38, 0.62, maria));
			albedo *= 0.92 + 0.08 * noise2(uv * 22.0);                       // small craters
			float lit = clamp(dot(nrm, normalize(vec3(-0.55, 0.15, 0.82))) * 1.6 + 0.08, 0.0, 1.0);   // gibbous
			float limb = 0.62 + 0.38 * nrm.z;
			vec3 moon = vec3(1.0, 0.975, 0.92) * albedo * limb * lit * 2.6;
			col = mix(col, moon + col * 0.2, edge);
		}
	}

	// ---- clouds: a plane overhead, lit by the moon (silver edges toward it), warmer near the city glow
	vec2 wnd = wind * (1.0 + storm * 0.8);
	if (h > 0.0 && cloud_cover > 0.01) {
		vec2 p = d.xz / (h + 0.06) * 0.55 + wnd * TIME * 60.0;
		int oct = cheap ? 2 : (quality >= 3 ? 6 : (quality == 2 ? 5 : 3));
		float c = fbm2(p, oct);
		float thr = 1.0 - cloud_cover;
		float dens = smoothstep(thr * 0.75, thr * 0.75 + 0.32, c);
		dens *= smoothstep(0.0, 0.10, h);
		float thick = smoothstep(thr * 0.75 + 0.1, thr * 0.75 + 0.5, c);
		float silver = pow(max(md, 0.0), 6.0) * 0.55 + pow(max(md, 0.0), 60.0) * 1.6;
		// storm: the deck closes (cover > 0.9), the moon only bleeds through thin spots, the undersides are near black
		dens = mix(dens, max(dens, 0.82 + 0.18 * smoothstep(0.2, 0.7, c)), storm);
		thick = mix(thick, max(thick, 0.55 + 0.45 * smoothstep(0.3, 0.8, c)), storm);
		// [21 Nov] the storm deck tears open round the moon (a ragged window that drifts with the cloud noise): the
		// drive had no moon at all; now it hangs in a hole in the storm and silvers the cloud edges round it
		float hole = smoothstep(0.955, 0.992, md) * (0.75 + 0.25 * smoothstep(0.3, 0.7, c));
		dens *= 1.0 - hole * 0.92;
		thick *= 1.0 - hole;
		silver += hole * 0.9;
		silver *= 1.0 - storm * 0.85;
		vec3 dark = vec3(0.010, 0.012, 0.018) * (1.0 - storm * 0.45);
		vec3 lit = MOONLIGHT * (0.075 + silver * (1.0 - thick * 0.6)) * (1.0 - storm * 0.6) + SODIUM * pollution * lp * exp(-hp * 5.0) * 0.6;
		vec3 cloud = mix(lit, dark + lit * 0.25, thick);
		col = mix(col, cloud, dens * mix(0.95, 1.0, storm));
		// the low scud: ragged dark fragments under the deck, driven about 2.5x faster in another direction
		float scud = 0.0;
		if (storm > 0.01 && !cheap) {
			vec2 q = d.xz / (h + 0.03) * 1.15 + vec2(wnd.x * 2.6, -wnd.y * 1.4) * TIME * 60.0 + 13.7;
			float sc = fbm2(q, quality >= 2 ? 4 : 3);
			scud = smoothstep(0.48, 0.72, sc) * smoothstep(0.0, 0.08, h) * storm;
			col = mix(col, vec3(0.006, 0.007, 0.010), scud * 0.85);
		}
		// lightning: the deck lights up from within, brightest where it is thick; the scud stays a silhouette
		col += vec3(0.42, 0.48, 0.62) * lightning * (0.25 + dens * (0.6 + thick * 0.8)) * smoothstep(0.0, 0.25, h) * (1.0 - scud * 0.8);
	}
	if (h > 0.0) {
		col += vec3(0.05, 0.06, 0.085) * lightning;
	}

	// ---- below the horizon: the dark land (the fog takes over)
	if (h < 0.0) {
		col = mix(HORIZON * 0.55, vec3(0.006, 0.008, 0.012), smoothstep(0.0, 0.12, -h));
	}
	// in the storm the sky is never brighter than the lit road: dimmer overall, and the horizon melts into the fog colour
	// so the fogged tree lines and the sky meet without a bright seam
	col *= brightness * (1.0 - storm * 0.45);
	float band = 1.0 - smoothstep(-0.02, mix(0.10, 0.22, storm), h);
	col = mix(col, fog_col, band * mix(0.6, 0.95, storm));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility shades in sRGB space: the sky is authored in linear light, convert it (else the clouds vanish
	// into black and only the brightest stars survive as harsh dots)
	col = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2)) * 0.82;
#endif
	COLOR = col;
}
