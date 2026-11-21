shader_type spatial;
// PC (Forward+, Medium and up): real wet glass. Each drop is a little lens that refracts and flips the view behind it,
// the streaks drops leave are slightly blurred, the dry glass stays clear, with a faint tint and a fresnel sheen.
// One screen read, no ray-march: cheap enough for every PC tier.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float refract_px = 0.010;     // how far a drop bends the view (screen fraction)
#include "res://assets/shaders/rain_glass.gdshaderinc"

void fragment() {
	Wet r = wet_glass();
	vec3 ax = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(r.across_o, 0.0)).xyz);
	vec3 ay = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(r.up_o2, 0.0)).xyz);
	vec3 bend = ax * r.grad.x + ay * r.grad.y;
	// a drop acts like a convex lens: the scene behind it shows displaced (and shrunk / flipped near its rim)
	vec2 off = -bend.xy * refract_px;
	float lod = clamp(r.w * 1.2 + length(r.grad) * 0.08, 0.0, 1.6);   // water smears the image a little
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, lod).rgb;
	vec3 vdir = normalize(VERTEX);
	vec3 nv = normalize(NORMAL - bend * 0.08);
	// [21 Nov] capped and much weaker: on the raked windscreen (and the drops' bent normals) the sheen reached ~1 and
	// every drop rendered as a white dot (it read as snow, measured in the running game: behind-only drops looked right)
	float fres = min(pow(1.0 - abs(dot(-vdir, nv)), 5.0), 0.5);
	vec3 col = mix(behind, tint.rgb, tint.a * 0.55);   // the glass itself: slightly dark and tinted
	col *= 1.0 - r.w * 0.12;                           // drops darken a touch (less light passes their rim)
	col += fres * (0.02 + r.w * 0.06);                 // a faint sheen, a little brighter on the wet bits
	// the screen copy is taken before the transparent pass, so the rain falling outside is not in it: the dry glass
	// blends (the drops behind it stay visible) and only the water lenses replace the view with the refracted copy
	float lens = smoothstep(0.03, 0.35, r.w);
	ALBEDO = mix(tint.rgb + fres * 0.03, col, lens);
	ALPHA = mix(tint.a * 0.7 + fres * 0.06, 1.0, lens);
}
