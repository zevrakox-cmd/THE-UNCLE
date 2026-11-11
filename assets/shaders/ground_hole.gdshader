shader_type spatial;
// Copy of a plain StandardMaterial3D (albedo texture/colour, uv scale/offset, roughness) that discards every fragment inside a
// world-space XZ rectangle near ground level: the real opening of the cellar stairwell in the house-model yard ground.
// Used by scripts/world/cellar_world.gd (cut_ground_hole).
render_mode cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool has_tex = true;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float roughness_v = 1.0;
uniform bool alpha_cut = false;
uniform vec4 hole_rect = vec4(0.0); // x0, z0, x1, z1 (world)
uniform float hole_y_min = -0.8;
uniform float hole_y_max = 1.0;

varying vec3 world_pos;

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_pos.x > hole_rect.x && world_pos.x < hole_rect.z && world_pos.z > hole_rect.y && world_pos.z < hole_rect.w
			&& world_pos.y > hole_y_min && world_pos.y < hole_y_max) {
		discard;
	}
	vec4 c = albedo_color;
	if (has_tex) {
		c *= texture(albedo_tex, UV);
	}
	if (alpha_cut && c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_v;
}
