shader_type spatial;
// The forest floor and the dirt track outside the captive house (escape_house.gd). One shader, two materials, and only
// textures the game already has in memory (Ground054 mud, Grass001): no new VRAM. World-space UVs, so the big strips and
// the track tile the same and never stretch.
//   is_track = 0: mud and patches of dead grass, broken up by a cheap value noise
//   is_track = 1: two wet tyre ruts (dark, glossy: they catch the headlights), a grass hump between them, ragged edges
//                 that dither into the forest floor below (alpha scissor, no transparency sort)
render_mode cull_back, depth_draw_opaque;

uniform sampler2D mud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_m = 2.6;              // metres per texture repeat
uniform float is_track = 0.0;
uniform float track_width = 4.2;         // metres (the mesh is a little wider; the edge is ragged)
uniform vec3 tint : source_color = vec3(0.72, 0.74, 0.66);

varying vec3 wpos;
varying vec2 luv;   // x across the track (-0.5 .. 0.5 of the mesh), y along

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	luv = UV - vec2(0.5);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = wpos.xz / tile_m;
	vec3 mud = texture(mud_tex, uv).rgb;
	vec3 grass = texture(grass_tex, uv * 1.3 + 0.37).rgb * vec3(0.62, 0.58, 0.42);   // dead, late-autumn grass
	float n = vnoise(wpos.xz * 0.18) * 0.65 + vnoise(wpos.xz * 0.9) * 0.35;
	float g = smoothstep(0.48, 0.68, n);
	float rough = 0.95;
	vec3 col = mix(mud, grass, g * 0.8);
	if (is_track > 0.5) {
		float x = luv.x * 1.15;   // mesh-relative across (the mesh is 15% wider than the track)
		float edge = 0.5 + (vnoise(wpos.xz * 1.7) - 0.5) * 0.12;
		if (abs(x) > edge) {
			discard;
		}
		float rut = exp(-pow((abs(x) - 0.23) / 0.07, 2.0));   // two ruts at +-0.23 of the width
		float hump = 1.0 - smoothstep(0.06, 0.14, abs(x));
		col = mix(mud * 0.85, grass, hump * 0.75);
		col = mix(col, mud * 0.42, rut * 0.9);                // wet, packed, dark
		rough = mix(0.9, 0.28, rut);                          // puddled: a glint in the headlights
	}
	ALBEDO = col * tint;
	NORMAL_MAP = texture(mud_nrm, uv).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
