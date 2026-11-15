shader_type spatial;
// One raindrop as the eye sees it at 1/30 s exposure: a thin, tapered, soft streak along its fall, turned to face the
// camera around its own axis. Each drop has its own length and brightness, close drops fade out (no bars sweeping past
// the lens) and far ones thin into the fog. It brightens with the lightning (storm.gd sets `flash`).
// Used by GPUParticles3D (Forward+) and by the MultiMesh drops (GL Compatibility), same look on both.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.68, 0.78, 1.0);
uniform float opacity = 0.22;
uniform float width = 0.0045;          // metres
uniform float length_m = 0.75;         // metres (fall speed x exposure)
uniform float near_fade = 1.6;         // drops closer than this fade (they would be fat smears)
uniform float far_fade = 26.0;
uniform float flash = 0.0;             // lightning 0..1

varying float v_along;   // 0 tail .. 1 head
varying float v_across;  // -1 .. 1
varying float v_alpha;

float h11(float x) {
	return fract(sin(x * 91.3458) * 47453.5453);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	float dist = length(to_cam);
	vec3 right = normalize(cross(up, to_cam / max(dist, 0.001)));
	float r = h11(float(INSTANCE_ID) + 0.37);
	float len = length_m * mix(0.55, 1.25, r);
	// thin streaks a few pixels wide stay at least ~1 px wide far away, so they do not shimmer into dots
	float w = max(width, dist * 0.0009);
	v_along = VERTEX.y + 0.5;
	v_across = sign(VERTEX.x);
	vec3 world = origin + right * VERTEX.x * 2.0 * w + up * VERTEX.y * len;
	v_alpha = opacity * mix(0.45, 1.0, h11(float(INSTANCE_ID) * 1.7 + 3.1))
		* smoothstep(near_fade * 0.4, near_fade, dist) * (1.0 - smoothstep(far_fade * 0.6, far_fade, dist));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	// tapered: brightest just behind the head, fading out along the tail (motion blur), soft across its width
	float along = smoothstep(0.0, 0.75, v_along) * (1.0 - smoothstep(0.9, 1.0, v_along));
	float across = 1.0 - abs(v_across) * 0.0;   // the quad is only ~1-2 px wide: the hardware AA does the softening
	ALBEDO = tint.rgb * (1.0 + flash * 2.5);
	ALPHA = clamp(v_alpha * along * across * (1.0 + flash * 1.5), 0.0, 1.0);
}
