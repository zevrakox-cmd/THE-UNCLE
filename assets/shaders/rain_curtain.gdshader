shader_type spatial;
// The far rain: an open cylinder around the camera on which thousands of thin streaks scroll down. One draw call, no
// particles, so it carries the depth of a downpour on phones too (the near drops are real particles / instances).
// rain_fx.gd keeps it centred on the camera and fades it out indoors (`amount`). The scene fog applies, so the outer
// layer melts into the murk.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.60, 0.66, 0.76, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float columns = 700.0;       // streak columns around the circumference
uniform float speed = 1.6;           // texture lengths per second
uniform float streak = 0.22;         // fraction of a cycle that is lit
uniform float opacity = 0.10;
uniform float flash = 0.0;
uniform float seed = 0.0;

float h11(float x) {
	return fract(sin(x * 127.1 + seed * 13.7) * 43758.5453);
}

void fragment() {
	float u = UV.x * columns;
	float col = floor(u);
	float r = h11(col);
	float r2 = h11(col + 71.3);
	// the streak's own lateral jitter inside its column keeps the columns from reading as a grid
	float x = fract(u) - 0.5 - (r2 - 0.5) * 0.6;
	float aa = max(fwidth(u), 1e-4);
	float line = 1.0 - smoothstep(0.03, 0.03 + aa * 1.5, abs(x));
	float y = fract(UV.y * mix(5.0, 9.0, r) - TIME * speed * mix(0.85, 1.25, r2) + r * 7.0);
	float seg = smoothstep(0.0, streak, y) * (1.0 - step(streak, y));   // head at the bottom, fading tail above
	float edges = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	ALBEDO = tint.rgb * (1.0 + flash * 2.0);
	ALPHA = clamp(line * seg * edges * opacity * amount * mix(0.5, 1.0, r) * (1.0 + flash), 0.0, 1.0);
}
