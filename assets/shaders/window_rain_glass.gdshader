shader_type spatial;
// Window glass in the storm (16 Nov): drops sliding down the pane with a short trail, and small still beads. Procedural in
// world space (no texture, no screen copy), lit like glass, so the drops catch lamps and lightning. Phone-cheap.
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

global uniform float rain_clock;   // rain_sheets.gd: seconds of rain (stops when the rain stops)
uniform vec4 glass : source_color = vec4(0.70, 0.78, 0.86, 0.30);
uniform float scale = 9.0;          // drop columns per metre

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// along the pane (x or z, whichever the window runs along) and down it
	vec2 p = vec2(wpos.x + wpos.z, wpos.y) * scale;
	// sliding drops: a quarter of the columns carry one, at its own speed
	float col = floor(p.x);
	float h = hash(vec2(col, 0.0));
	float y = p.y * 0.25 + rain_clock * (0.25 + h * 0.45) + h * 10.0;
	float fy = fract(y);
	float fx = fract(p.x) - 0.5 - (h - 0.5) * 0.4;
	float on = step(0.72, h);
	float drop = (1.0 - smoothstep(0.05, 0.13, length(vec2(fx * 1.3, (fy - 0.15) * 2.4)))) * on;
	float trail = (1.0 - smoothstep(0.015, 0.05, abs(fx))) * smoothstep(0.15, 0.6, fy) * (1.0 - fy) * 0.6 * on;
	// still beads
	vec2 q = p * 1.8;
	vec2 bc = floor(q);
	vec2 bf = fract(q) - 0.5;
	float bh = hash(bc + 3.1);
	float bead = (1.0 - smoothstep(0.05, 0.14, length(bf - (vec2(bh, fract(bh * 9.1)) - 0.5) * 0.5))) * step(0.78, bh);
	float wet = clamp(drop + trail + bead * 0.7, 0.0, 1.0);
	ALBEDO = glass.rgb + vec3(0.16, 0.17, 0.19) * wet;   // water catches the light: a little brighter than the pane
	ALPHA = clamp(glass.a + wet * 0.45, 0.0, 1.0);
	ROUGHNESS = mix(0.08, 0.02, wet);
	SPECULAR = 0.5 + wet * 0.5;
	METALLIC = 0.0;
}
