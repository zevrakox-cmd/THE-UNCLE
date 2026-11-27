shader_type spatial;
// Foliage cutout + gentle wind sway shader (CC0/MIT, written for THE UNCLE).
// Works on both Forward+ and GL Compatibility.
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_albedo_tex = true;
uniform bool use_vertex_color = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float roughness_v : hint_range(0.0, 1.0) = 0.88;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
uniform float wind_speed = 1.6;
uniform float wind_strength = 0.055;

// [20 Nov] per-tree colour variety: a MultiMesh forest passes a tint in INSTANCE_CUSTOM (alpha 1 = use it), so no two
// trees of a type are the same green; anything else (custom data 0) is untouched
varying vec3 inst_tint;

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	vec3 pos = VERTEX;
	float sway_w = clamp(max(pos.y, 0.0) * 0.35, 0.0, 1.0);
	vec3 wpos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	float phase = TIME * wind_speed + wpos.x * 0.43 + wpos.z * 0.37;
	pos.x += sin(phase) * wind_strength * sway_w;
	pos.z += cos(phase * 0.83) * wind_strength * 0.7 * sway_w;
	VERTEX = pos;
	inst_tint = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	vec2 uv = UV;
	vec4 c = albedo_color;
	if (has_albedo_tex) {
		c *= texture(albedo_tex, uv, -0.4);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb * inst_tint;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = roughness_v;
	METALLIC = 0.0;
}
