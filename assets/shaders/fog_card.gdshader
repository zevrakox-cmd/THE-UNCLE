shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

// [P2-02] Cheap phone fog: a soft standing sheet of haze in a window or doorway opening. It stands in for volumetric
// fog on tiers without it. It reads no screen texture and no depth texture (both are full-screen copies on Mali), so
// its cost is only its own overdraw. Faded by its own edge and by camera distance instead of by depth.

uniform vec4 fog_color : source_color = vec4(0.42, 0.48, 0.58, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.12;
uniform float edge_softness : hint_range(0.05, 0.5) = 0.3;
uniform float drift_speed : hint_range(0.0, 0.2) = 0.02;   // set to 0 under Reduce Motion
uniform float near_fade : hint_range(0.0, 5.0) = 0.8;      // invisible right at the camera: no whiteout up close
uniform float far_fade : hint_range(1.0, 40.0) = 14.0;
instance uniform float seed = 0.0;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// stand the sheet up and turn it to face the camera around Y only (same idea as the ground mist cards)
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 d = cam - origin;
	d.y = 0.0;
	vec3 fwd = length(d) > 0.001 ? normalize(d) : vec3(0.0, 0.0, 1.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 world = origin + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	// soft rectangle: fade to nothing at all four edges so no hard quad edge shows
	vec2 ex = smoothstep(vec2(0.0), vec2(edge_softness), UV) * smoothstep(vec2(0.0), vec2(edge_softness), 1.0 - UV);
	float edge = ex.x * ex.y;
	// two octaves of slow drifting noise make the haze uneven
	vec2 p = UV * vec2(2.0, 3.0) + vec2(TIME * drift_speed, -TIME * drift_speed * 0.5) + vec2(seed);
	float n = value_noise(p) * 0.65 + value_noise(p * 2.7 + vec2(4.1, 1.3)) * 0.35;
	// view-space distance from the camera: nothing at the lens, nothing far away
	float dist = length(VERTEX);
	float near_k = smoothstep(near_fade, near_fade + 1.5, dist);
	float far_k = 1.0 - smoothstep(far_fade * 0.6, far_fade, dist);
	ALBEDO = fog_color.rgb;
	ALPHA = clamp(density * edge * smoothstep(0.25, 0.8, n) * near_k * far_k * 2.0, 0.0, 1.0);
}
