shader_type spatial;
// Standing rainwater (the abandoned pool): dark, murky, glossy, with rain rings opening all over it. Procedural rings
// (one per cell, each on its own clock), turned into a normal, so lamps and lightning glint on the surface. Cheap enough
// for phones; no reflections needed.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.035, 0.045, 0.04, 0.88);
uniform float rings_per_m = 2.2;
uniform float rain = 1.0;

float h21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// height of the rings of one layer at p
float rings(vec2 p, float t) {
	vec2 id = floor(p);
	float hsum = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = id + vec2(float(x), float(y));
			float r = h21(c);
			vec2 o = c + vec2(h21(c + 7.1), h21(c + 3.7));
			float life = fract(t * (0.9 + r * 0.8) + r);
			float d = length(p - o);
			float rad = life * 0.55;
			float ring = exp(-pow((d - rad) * 26.0, 2.0)) * (1.0 - life) * (1.0 - life);
			hsum += ring * step(0.25, r);
		}
	}
	return hsum;
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz * rings_per_m;
	float t = TIME;
	float e = 0.03;
	float h = rings(p, t) + rings(p * 1.7 + 11.0, t * 1.3) * 0.6;
	float hx = rings(p + vec2(e, 0.0), t) + rings((p + vec2(e, 0.0)) * 1.7 + 11.0, t * 1.3) * 0.6;
	float hy = rings(p + vec2(0.0, e), t) + rings((p + vec2(0.0, e)) * 1.7 + 11.0, t * 1.3) * 0.6;
	vec2 g = vec2(hx - h, hy - h) / e * 0.06 * rain;
	NORMAL_MAP = normalize(vec3(-g.x, -g.y, 1.0)) * 0.5 + 0.5;
	ALBEDO = water_color.rgb;
	ALPHA = water_color.a;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	METALLIC = 0.0;
}
