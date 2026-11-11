shader_type spatial;
// PS1 world material (psx_opaque_2s). See psx_world.gdshaderinc.
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#include "res://assets/shaders/psx/psx_world.gdshaderinc"

void fragment() {
	vec4 c = psx_albedo(UV, COLOR);
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_v;
	METALLIC = 0.0;
	EMISSION = psx_emission(UV);
}
