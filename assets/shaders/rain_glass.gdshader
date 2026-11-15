shader_type spatial;
// Phones (GL Compatibility) and the Low tier: alpha glass, the drops bend the light (normal) and catch speculars.
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

#include "res://assets/shaders/rain_glass.gdshaderinc"

void fragment() {
	Wet r = wet_glass();
	vec3 ax = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(r.across_o, 0.0)).xyz);
	vec3 ay = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(r.up_o2, 0.0)).xyz);
	NORMAL = normalize(NORMAL - (ax * r.grad.x + ay * r.grad.y) * bump * 0.05);
	ALBEDO = tint.rgb + r.w * 0.08;
	ALPHA = clamp(tint.a + r.w * 0.22, 0.0, 0.8);
	ROUGHNESS = mix(0.08, 0.02, r.w);
	SPECULAR = mix(0.6, 1.0, r.w);
	METALLIC = 0.0;
}
