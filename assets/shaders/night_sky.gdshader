shader_type sky;
// THE UNCLE night sky: deep blue gradient, twinkling stars, a visible moon with halo, faint cloud veil.

uniform vec3 moon_dir = vec3(0.369, 0.60, 0.70);
uniform vec3 top_color : source_color = vec3(0.012, 0.022, 0.055);
uniform vec3 horizon_color : source_color = vec3(0.075, 0.105, 0.19);
uniform vec3 ground_color : source_color = vec3(0.01, 0.014, 0.025);
uniform float star_density : hint_range(0.98, 0.9995) = 0.9972;
uniform float moon_size : hint_range(0.998, 0.99995) = 0.9992;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1, 0, 0));
	float n010 = hash13(i + vec3(0, 1, 0));
	float n110 = hash13(i + vec3(1, 1, 0));
	float n001 = hash13(i + vec3(0, 0, 1));
	float n101 = hash13(i + vec3(1, 0, 1));
	float n011 = hash13(i + vec3(0, 1, 1));
	float n111 = hash13(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 m = normalize(moon_dir);
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.45));
	} else {
		col = mix(horizon_color * 0.5, ground_color, clamp(-h * 3.0, 0.0, 1.0));
	}

	// stars (only above the horizon, fading toward it, dimmer near the moon)
	float above = smoothstep(0.02, 0.25, h);
	vec3 cell = floor(d * 260.0);
	float r = hash13(cell);
	float star = step(star_density, r);
	float tw = 0.65 + 0.35 * sin(TIME * (1.5 + r * 4.0) + r * 60.0);
	float md = dot(d, m);
	float moon_mask = 1.0 - smoothstep(0.90, 0.985, md);
	col += vec3(0.85, 0.9, 1.0) * star * tw * above * moon_mask * (0.6 + 1.4 * fract(r * 91.7));

	// faint milky veil
	float veil = noise3(d * 3.0 + vec3(0.0, TIME * 0.002, 0.0)) * noise3(d * 7.0);
	col += vec3(0.02, 0.03, 0.06) * veil * above;

	// slow clouds that catch moonlight
	float c = noise3(vec3(d.x * 2.2 + TIME * 0.004, d.y * 5.0, d.z * 2.2)) ;
	c = smoothstep(0.55, 0.85, c) * smoothstep(0.0, 0.35, h) * (1.0 - smoothstep(0.55, 0.9, h));
	col = mix(col, horizon_color * 0.8 + vec3(0.05, 0.06, 0.09) * smoothstep(0.7, 1.0, md), c * 0.45);

	// moon disc + halo
	float disc = smoothstep(moon_size, moon_size + 0.00025, md);
	float halo = pow(max(md, 0.0), 90.0) * 0.55 + pow(max(md, 0.0), 14.0) * 0.12;
	// subtle maria
	vec3 mp = d - m;
	float maria = 0.85 + 0.15 * noise3(mp * 160.0);
	col += vec3(0.95, 0.96, 1.0) * disc * maria * 1.8 + vec3(0.35, 0.45, 0.75) * halo;

	COLOR = col;
}
