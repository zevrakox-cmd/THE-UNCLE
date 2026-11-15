// PS1-style world material: screen-space vertex snapping ("wobble") + affine texture warp, nearest texels.
// Specular is kept (night scenes are lit by low lamps at grazing angles). Lighting stays per-pixel (this house has large triangles; vertex lighting would leave rooms dark).
// Approach adapted from psx_visuals_gd4 by Joschua Becker (MIT, see LICENSE_psx_visuals_gd4.txt):
// snapping is done after projection here (true PS1 behaviour) instead of in view space.
// Included by psx_opaque / psx_opaque_2s / psx_cutout / psx_cutout_2s. Materials are made by scripts/fx/psx_materials.gd.

global uniform vec2 psx_snap_res;      // virtual vertex grid, e.g. (426, 240); (0, 0) = no snapping
global uniform float psx_affine;       // 0 = perspective-correct, 1 = full PS1 affine warp

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_albedo_tex = true;
uniform bool use_vertex_color = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float roughness_v : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D emission_tex : source_color, hint_default_white, filter_nearest_mipmap;
uniform bool has_emission_tex = false;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

varying vec3 psx_affine_uv;   // (uv * w, w): interpolates to screen-linear UVs after the divide
varying float psx_aff_k;      // affine weight, faded out near the camera (big ground quads smear there)

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Only near vertices snap, fading out from 6 to 14 m. The snap error is in screen pixels, so in world units it grows
	// with distance: far away it opened hairline cracks between meshes (white / black lines on far houses that vanished
	// as you walked up) and tilted huge ground triangles through the road.
	if (psx_snap_res.x > 0.0 && clip.w > 0.0 && clip.w < 14.0) {
		vec2 grid = psx_snap_res * 0.5;
		vec2 snapped = round(clip.xy / clip.w * grid) / grid * clip.w;
		clip.xy = mix(snapped, clip.xy, smoothstep(6.0, 14.0, clip.w));
	}
	POSITION = clip;
	psx_affine_uv = vec3(UV * clip.w, clip.w);
	psx_aff_k = psx_affine * smoothstep(1.0, 4.0, clip.w);
}

vec4 psx_albedo(vec2 uv_in, vec4 vcol) {
	vec2 affine_uv = psx_affine_uv.xy / max(psx_affine_uv.z, 0.0001);
	vec2 uv = mix(uv_in, affine_uv, psx_aff_k);
	vec4 c = albedo_color;
	if (has_albedo_tex) {
		c *= texture(albedo_tex, uv, -0.6);   // a sharper mip: atlas neighbours no longer bleed in as lines at distance
	}
	if (use_vertex_color) {
		c *= vcol;
	}
	return c;
}

vec3 psx_emission(vec2 uv_in) {
	vec3 e = emission_color * emission_energy;
	if (has_emission_tex) {
		vec2 affine_uv = psx_affine_uv.xy / max(psx_affine_uv.z, 0.0001);
		e *= texture(emission_tex, mix(uv_in, affine_uv, psx_aff_k)).rgb;
	}
	return e;
}
