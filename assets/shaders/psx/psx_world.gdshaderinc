// PS1-style world material: screen-space vertex snapping ("wobble") + affine texture warp, nearest texels.
// Specular is kept (night scenes are lit by low lamps at grazing angles). Lighting stays per-pixel (this house has large triangles; vertex lighting would leave rooms dark).
// Approach adapted from psx_visuals_gd4 by Joschua Becker (MIT, see LICENSE_psx_visuals_gd4.txt):
// snapping is done after projection here (true PS1 behaviour) instead of in view space.
// Included by psx_opaque / psx_opaque_2s / psx_cutout / psx_cutout_2s. Materials are made by scripts/fx/psx_materials.gd.

global uniform vec2 psx_snap_res;      // virtual vertex grid, e.g. (426, 240); (0, 0) = no snapping
global uniform float psx_affine;       // 0 = perspective-correct, 1 = full PS1 affine warp
global uniform float wet_asphalt;
global uniform float rain_clock;       // seconds of rain (rain_sheets.gd): drives the puddle ripples      // 0 = dry, 1 = rain-soaked outdoor asphalt / ground

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
// the same texture with smooth (anisotropic) filtering: Medium and up (graphics_settings psx_smooth = 1) - the blocky
// PS1 texels are the Low preset's look only
uniform sampler2D albedo_tex_smooth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float psx_smooth;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_albedo_tex = true;
uniform bool use_vertex_color = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float roughness_v : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;
uniform bool has_roughness_tex = false;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_enable;
uniform bool has_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.6;
uniform float pbr_enabled = 0.0;
uniform float is_outdoor_ground = 0.0;
uniform float psx_factor = 1.0;
uniform sampler2D emission_tex : source_color, hint_default_white, filter_nearest_mipmap;
uniform bool has_emission_tex = false;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

varying vec3 psx_affine_uv;   // (uv * w, w): interpolates to screen-linear UVs after the divide
varying float psx_aff_k;
varying vec2 psx_world_xz;     // world XZ for the rain ripples      // affine weight, faded out near the camera (big ground quads smear there)

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Only near vertices snap, fading out from 6 to 14 m. The snap error is in screen pixels, so in world units it grows
	// with distance: far away it opened hairline cracks between meshes (white / black lines on far houses that vanished
	// as you walked up) and tilted huge ground triangles through the road.
	if (psx_factor > 0.5 && psx_snap_res.x > 0.0 && clip.w > 0.0 && clip.w < 14.0) {
		vec2 grid = psx_snap_res * 0.5;
		vec2 snapped = round(clip.xy / clip.w * grid) / grid * clip.w;
		clip.xy = mix(snapped, clip.xy, smoothstep(6.0, 14.0, clip.w));
	}
	POSITION = clip;
	psx_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	psx_affine_uv = vec3(UV * clip.w, clip.w);
	psx_aff_k = psx_affine * psx_factor * smoothstep(1.0, 4.0, clip.w);
}

vec2 psx_uv(vec2 uv_in) {
	vec2 affine_uv = psx_affine_uv.xy / max(psx_affine_uv.z, 0.0001);
	return mix(uv_in, affine_uv, psx_aff_k);
}

vec4 psx_albedo(vec2 uv_in, vec4 vcol) {
	vec2 uv = psx_uv(uv_in);
	vec4 c = albedo_color;
	if (has_albedo_tex) {
		if (psx_smooth > 0.5) {
			c *= texture(albedo_tex_smooth, uv);
		} else {
			c *= texture(albedo_tex, uv, -0.6);   // a sharper mip: atlas neighbours no longer bleed in as lines at distance
		}
	}
	if (use_vertex_color) {
		c *= vcol;
	}
	return c;
}

// Wet ground: only the low spots of the roughness map pool into glossy puddles. The rest stays a damp, matte
// surface (darker, a little shinier). Before 16 Nov every wet surface was clamped to roughness 0.22 and
// specular 0.75, which turned grass, soil and tarmac into black mirrors.
float psx_puddle(vec2 uv_in) {
	return has_roughness_tex ? smoothstep(0.45, 0.85, 1.0 - texture(roughness_tex, psx_uv(uv_in)).r) : 0.0;
}

float psx_roughness(vec2 uv_in) {
	float r = roughness_v;
	vec2 uv = psx_uv(uv_in);
	if (pbr_enabled > 0.5 && has_roughness_tex) {
		r = clamp(roughness_v * texture(roughness_tex, uv).r, 0.06, 1.0);
	}
	float wet = clamp(wet_asphalt * is_outdoor_ground * pbr_enabled, 0.0, 1.0);
	float damp = max(r * 0.72, 0.42);
	return mix(r, mix(damp, 0.14, psx_puddle(uv_in)), wet);
}

// Rain ripples (16 Nov, replacing splash particles): expanding rings from random points on two offset grids, only in
// the puddles of wet outdoor ground. A few ALU ops per pixel; nothing on the CPU.
float psx_ripples(vec2 p) {
	float r = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = p * 1.6 + vec2(float(i) * 0.37, float(i) * 0.61);
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + float(i) * 4.1) * 43758.5453);
		vec2 c = vec2(0.3 + 0.4 * h, 0.3 + 0.4 * fract(h * 7.13));
		float t = fract(rain_clock * 0.85 + h);
		float d = length(f - c);
		float ring = 1.0 - smoothstep(0.0, 0.025, abs(d - t * 0.28));
		r += ring * (1.0 - t);
	}
	return clamp(r, 0.0, 1.0);
}

vec3 psx_wet_albedo(vec3 col, vec2 uv_in) {
	float wet = clamp(wet_asphalt * is_outdoor_ground * pbr_enabled, 0.0, 1.0);
	if (wet > 0.001) {
		float pud = psx_puddle(uv_in);
		col *= mix(1.0, 0.80 - 0.14 * pud, wet);
		if (pud > 0.05 && rain_clock > 0.0) {
			col += vec3(0.07, 0.075, 0.08) * psx_ripples(psx_world_xz) * pud * wet;
		}
	}
	return col;
}

float psx_specular() {
	float wet = clamp(wet_asphalt * is_outdoor_ground * pbr_enabled, 0.0, 1.0);
	return mix(0.45, 0.55, wet);
}

vec3 psx_normal(vec2 uv_in) {
	if (pbr_enabled > 0.5 && has_normal_tex) {
		return texture(normal_tex, psx_uv(uv_in)).rgb;
	}
	return vec3(0.5, 0.5, 1.0);
}

vec3 psx_emission(vec2 uv_in) {
	vec3 e = emission_color * emission_energy;
	if (has_emission_tex) {
		e *= texture(emission_tex, psx_uv(uv_in)).rgb;
	}
	return e;
}
