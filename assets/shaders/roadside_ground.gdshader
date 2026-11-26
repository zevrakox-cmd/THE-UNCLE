shader_type spatial;
render_mode cull_disabled;

uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patch_map : filter_linear_mipmap, repeat_enable;
uniform vec4 soil_tint : source_color = vec4(0.58, 0.59, 0.60, 1.0);
uniform vec4 grass_tint : source_color = vec4(0.76, 0.70, 0.80, 1.0);
uniform bool is_verge = false;

varying vec2 ground_xz;

void vertex() {
	ground_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// The road ribbons have no mesh tangents. Both surfaces use the same planar normal frame.
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float patches = texture(patch_map, ground_xz / 34.0).r;
	float edge = is_verge ? UV.x : 1.0;
	// On either shoulder UV.x runs from the asphalt to the forest. Drift the
	// transition with the patches, and reach the forest material before the seam.
	float disturbed_edge = edge + (patches - 0.5) * 0.75 * (1.0 - edge);
	float recovery = smoothstep(0.04, 0.84, disturbed_edge);
	float grass_density = mix(0.28, 0.98, smoothstep(0.27, 0.68, patches));
	float grass_cover = mix(0.06, grass_density, recovery);

	vec2 soil_uv = ground_xz / 3.5;
	vec3 soil = texture(soil_albedo, soil_uv).rgb * soil_tint.rgb;
	vec3 grass = texture(grass_albedo, ground_xz / 2.6).rgb * grass_tint.rgb;
	ALBEDO = mix(soil, grass, grass_cover) * mix(0.68, 1.11, patches);
	NORMAL_MAP = texture(soil_normal, soil_uv).rgb;
	NORMAL_MAP_DEPTH = mix(0.27, 0.13, grass_cover);
	ROUGHNESS = mix(0.83, 0.97, grass_cover);
	SPECULAR = mix(0.24, 0.16, grass_cover);
}
