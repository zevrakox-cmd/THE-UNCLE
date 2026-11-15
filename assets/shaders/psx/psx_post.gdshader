shader_type canvas_item;
// THE UNCLE — lean PS1 post pass (replaces the old 25-layer CRT/VHS stack, which washed the image out).
// The 3D view already renders at low resolution with NEAREST upscale (graphics_settings.apply_scale);
// this pass only does what the PS1 itself did plus a little film: 15-bit colour with a 4x4 ordered dither on the
// 320x240 grid, light grain, a per-act tint, a vignette, and the jumpscare static / sync-loss bursts.
// Bayer matrix from psx_visuals_gd4 by Joschua Becker (MIT, see LICENSE_psx_visuals_gd4.txt).
// Uniform names match scripts/ui/psx_effects.gd; uniforms it sets that are not declared here are simply unused.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float time = 0.0;
uniform float dither_strength : hint_range(0.0, 0.5) = 0.10;
uniform float grain_strength : hint_range(0.0, 0.5) = 0.10;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.38;
uniform float color_temperature : hint_range(-0.1, 0.1) = 0.0;
uniform float phase_int : hint_range(0.0, 4.0) = 0.0;
uniform float dread_level : hint_range(0.0, 1.0) = 0.0;
uniform float flashlight_on : hint_range(0.0, 1.0) = 1.0;
uniform float static_amount : hint_range(0.0, 1.0) = 0.0;
uniform float sync_loss : hint_range(0.0, 1.0) = 0.0;
uniform float chromatic_aberration : hint_range(0.0, 0.02) = 0.0;
uniform float quantize_mix : hint_range(0.0, 1.0) = 1.0;
uniform vec3 cam_forward = vec3(0.0, 0.0, -1.0);

const float BAYER4[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// sync loss: the picture slips sideways for a moment (jumpscares / UI open)
	uv.x += (hash21(vec2(floor(time * 24.0), 3.1)) - 0.5) * sync_loss * 0.02;
	vec3 c = texture(screen_tex, uv).rgb;
	if (chromatic_aberration > 0.0001) {
		vec2 ca_off = (uv - vec2(0.5)) * chromatic_aberration * (1.0 + dread_level * 0.8);
		c.r = texture(screen_tex, clamp(uv + ca_off, vec2(0.001), vec2(0.999))).r;
		c.b = texture(screen_tex, clamp(uv - ca_off, vec2(0.001), vec2(0.999))).b;
	}

	// per-act tint, small and correct (0 cold, 1 sick green, 2 red dread, 3 red-mono, 4 morning)
	float p = phase_int;
	float a0 = 1.0 - step(0.5, p);
	float a1 = step(0.5, p) - step(1.5, p);
	float a2 = step(1.5, p) - step(2.5, p);
	float a3 = step(2.5, p) - step(3.5, p);
	float a4 = step(3.5, p);
	vec3 tint = vec3(1.0) + a0 * vec3(-0.02, 0.0, 0.03) + a1 * vec3(-0.02, 0.03, -0.02)
		+ a2 * vec3(0.05, -0.02, -0.03) + a4 * vec3(0.02, 0.01, 0.0);
	c *= tint;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(lum * 0.9, lum * 0.25, lum * 0.2), a3);           // act 4: red monochrome
	c.r *= 1.0 - max(-color_temperature, 0.0);
	c.b *= 1.0 + max(color_temperature, 0.0);

	// film grain: coarser on PS1 tiers, finer cinema grain on High/Ultra
	vec2 grain_grid = mix(vec2(640.0, 360.0), vec2(1280.0, 720.0), 1.0 - quantize_mix);
	vec2 g = floor(uv * grain_grid / mix(1.0, 1.5, 1.0 - flashlight_on));
	float grain = hash21(g + floor(time * 2.0)) - 0.5;   // changes twice a second: texture, not a crawling screen
	c += grain * grain_strength * (1.0 + dread_level * 0.5) * (0.35 + 0.65 * (1.0 - lum));

	// vignette that leans with the camera a little
	vec2 centre = vec2(0.5) + vec2(-cam_forward.x, clamp(-cam_forward.y * 0.3, -0.3, 0.3)) * 0.05;
	float d = length(uv - centre) * 1.35;
	c *= 1.0 - smoothstep(0.45, 1.05, d) * vignette_strength;

	// static burst (jumpscare)
	c = mix(c, vec3(hash21(uv * 800.0 + floor(time * 30.0))), static_amount * 0.7);
	c *= 1.0 - step(0.5, fract(uv.y * 80.0 + time * 6.0)) * sync_loss * 0.15;

	// PS1 colour: 5 bits per channel with Bayer ordered dither on Low/Medium; full smooth gradients on High/Ultra
	if (quantize_mix > 0.01) {
		ivec2 cell = ivec2(floor(uv * vec2(320.0, 240.0))) & ivec2(3);
		float bayer = BAYER4[cell.x + cell.y * 4] / 16.0;
		vec3 q = floor(clamp(c, 0.0, 1.0) * 31.0 + mix(0.5, bayer, clamp(dither_strength * 8.0, 0.0, 1.0))) / 31.0;
		c = mix(c, q, quantize_mix);
	}

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
