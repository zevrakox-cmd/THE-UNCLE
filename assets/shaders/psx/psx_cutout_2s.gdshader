shader_type spatial;
// PS1 world material (psx_cutout_2s). See psx_world.gdshaderinc.
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#include "res://assets/shaders/psx/psx_world.gdshaderinc"

void fragment() {
	vec4 c = psx_albedo(UV, COLOR);
	ALBEDO = psx_wet_albedo(c.rgb, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = psx_roughness(UV);
	SPECULAR = psx_specular();
	METALLIC = 0.0;
	if (pbr_enabled > 0.5 && has_normal_tex) {
		NORMAL_MAP = psx_normal(UV);
		NORMAL_MAP_DEPTH = normal_scale;
	}
	EMISSION = psx_emission(UV);
}
