shader_type canvas_item;
// The view from a hiding place (story_hide_spot.gd): the screen is the inside of the closet or the space under the bed,
// and the world shows only through the gaps. One full-screen rect, no screen read: cheap on phones.
//   mode 0 (closet): horizontal louvre slats across a door-shaped opening, dark wood round it
//   mode 1 (bed): a long low slot between the floor and the bed frame, the rest the underside of the bed
uniform float mode = 0.0;
uniform float open_k : hint_range(0.0, 1.0) = 1.0;   // fades the mask in / out
uniform float breath : hint_range(0.0, 1.0) = 0.0;   // held breath: the gaps narrow and darken (tunnel)
uniform vec4 wood : source_color = vec4(0.02, 0.015, 0.01, 1.0);

float slats(vec2 uv) {
	// the opening: a soft rectangle, centre of the screen
	vec2 c = abs(uv - vec2(0.5, 0.48));
	float rect = (1.0 - smoothstep(0.30, 0.36, c.x)) * (1.0 - smoothstep(0.34, 0.40, c.y));
	// louvres: thin bright gaps between dark slats (angled boards: the gap is narrower at the top of each slat)
	float y = fract(uv.y * 14.0);
	float gap = smoothstep(0.50, 0.62, y) * (1.0 - smoothstep(0.86, 0.98, y));
	return rect * mix(0.18, 1.0, gap);
}

float under_bed(vec2 uv) {
	float band = smoothstep(0.42, 0.50, uv.y) * (1.0 - smoothstep(0.80, 0.90, uv.y));
	// the bed legs at both ends of the slot
	float legs = smoothstep(0.03, 0.06, abs(uv.x - 0.12)) * smoothstep(0.03, 0.06, abs(uv.x - 0.88));
	// a hanging blanket edge, uneven, over the top of the slot
	float hem = smoothstep(0.0, 0.03, uv.y - (0.50 + 0.03 * sin(uv.x * 23.0) + 0.02 * sin(uv.x * 57.0)));
	return band * legs * mix(0.3, 1.0, hem);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float see = mode < 0.5 ? slats(uv) : under_bed(uv);
	// a held breath narrows the world: vignette pulls in
	float vig = 1.0 - smoothstep(0.35 - 0.12 * breath, 0.75 - 0.2 * breath, length((uv - 0.5) * vec2(1.4, 1.0)));
	see *= mix(1.0, vig, 0.6 + 0.4 * breath);
	float a = (1.0 - see) * open_k;
	COLOR = vec4(wood.rgb, clamp(a, 0.0, 0.97));
}
