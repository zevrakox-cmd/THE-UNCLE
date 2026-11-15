shader_type spatial;
// Low ground mist: soft vertical cards along the tree lines and across the road ahead/behind (jungle_road.gd places
// them in one MultiMesh). Dense at the ground, thinning upward, slowly drifting; it fades out near the camera so the car
// never visibly drives through a card. Cheap: one draw call, works on Compatibility (phones) where there is no
// volumetric fog.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 mist_color : source_color = vec4(0.11, 0.13, 0.17, 1.0);
uniform float density = 0.42;
uniform float near_fade = 9.0;
uniform float drift = 0.02;

varying float v_dist;
varying vec3 v_world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_dist = length(v_world - CAMERA_POSITION_WORLD);
}

void fragment() {
	// UV.y: 0 top .. 1 bottom of the card
	float h = 1.0 - UV.y;
	float vertical = pow(1.0 - h, 2.2);                           // thick at the ground
	float sides = smoothstep(0.0, 0.25, UV.x) * (1.0 - smoothstep(0.75, 1.0, UV.x));
	vec2 p = vec2(v_world.x + v_world.z, v_world.y * 2.0) * 0.18 + vec2(TIME * drift, 0.0);
	float n = noise(p) * 0.6 + noise(p * 2.7 + 5.3) * 0.4;
	float a = density * vertical * sides * mix(0.45, 1.0, n);
	a *= smoothstep(near_fade * 0.5, near_fade, v_dist);
	ALBEDO = mist_color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
