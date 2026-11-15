shader_type spatial;
// Rainwater running along the kerb: a thin strip (UV.x along the flow, UV.y across) with moving ripples. It is lit, so
// street lamps and headlights glint on it; the gloss does the work, no reflections needed (cheap on every tier).
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.05, 0.06, 0.07, 0.55);
uniform float flow_speed = 0.55;   // m/s
uniform float length_m = 10.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float flow(vec2 p, float t) {
	vec2 q = vec2(p.x * length_m - t * flow_speed, p.y * 0.35) * vec2(1.6, 9.0);
	return noise(q) * 0.6 + noise(q * 2.3 + vec2(3.7, 1.1)) * 0.4;
}

void fragment() {
	float t = TIME;
	float h = flow(UV, t);
	float e = 0.004;
	float hx = flow(UV + vec2(e, 0.0), t);
	float hy = flow(UV + vec2(0.0, e), t);
	// edges: the water thins out onto the asphalt and against the kerb
	float edge = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	NORMAL_MAP = normalize(vec3((h - hx) * 6.0, (h - hy) * 6.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ALBEDO = water_color.rgb;
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	METALLIC = 0.0;
	ALPHA = water_color.a * edge * mix(0.75, 1.0, h);
}
