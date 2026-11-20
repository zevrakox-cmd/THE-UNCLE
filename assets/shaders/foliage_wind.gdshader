shader_type spatial;
// Foliage cutout + gentle wind sway shader (CC0/MIT, written for THE UNCLE).
// Supports PSX vertex snap on Low/Medium via global psx_snap_res / psx_affine and works on both Forward+ and GL Compatibility.
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_schlick_ggx;

global uniform vec2 psx_snap_res;
global uniform float psx_affine;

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

varying vec3 psx_affine_uv;
varying float psx_aff_k;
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
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(pos, 1.0));
	if (psx_snap_res.x > 0.0 && clip.w > 0.0 && clip.w < 14.0) {
		vec2 grid = psx_snap_res * 0.5;
		vec2 snapped = round(clip.xy / clip.w * grid) / grid * clip.w;
		clip.xy = mix(snapped, clip.xy, smoothstep(6.0, 14.0, clip.w));
	}
	POSITION = clip;
	psx_affine_uv = vec3(UV * clip.w, clip.w);
	psx_aff_k = psx_affine * smoothstep(1.0, 4.0, clip.w);
	inst_tint = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	vec2 affine_uv = psx_affine_uv.xy / max(psx_affine_uv.z, 0.0001);
	vec2 uv = mix(UV, affine_uv, psx_aff_k);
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
