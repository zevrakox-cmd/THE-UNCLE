// Shared by rain_glass.gdshader (phones: alpha glass) and rain_glass_pc.gdshader (PC: refracts the view behind it).
// Water on car glass: beads that appear and fade, drips that run down (held nearly still on the windscreen at speed), and the
// windscreen cleared by the two wiper blades (wagon_model.gd moves the real blades with the same phase).
// All in the glass mesh's own space, so the water stays on the glass while the car moves. Original code (the refraction
// idea is the common "screen-space rain on glass" technique; no third-party code).
// [21 Nov] alpha 0.32 -> 0.16: the glass draws both faces (cull_disabled) and the panes are two shells, so the view
// through the windscreen passed 3-4 tints (~21% of the light): the night road was black behind clean glass
uniform vec4 tint : source_color = vec4(0.10, 0.12, 0.14, 0.16);
uniform float wetness : hint_range(0.0, 1.0) = 1.0;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float drops_per_m = 19.0;
uniform float bump = 2.2;
// set by wagon_model.gd from the mesh (object space of the glass mesh)
uniform vec3 up_o = vec3(0.0, 1.0, 0.0);      // world up
uniform vec3 fwd_o = vec3(0.0, 0.0, 1.0);     // car forward
uniform vec3 right_o = vec3(1.0, 0.0, 0.0);   // car right
uniform float units_per_m = 1.0;               // raw mesh units per metre of car
// wipers: two pivots at the windscreen base, blades sweep lo..hi (radians in the pane plane, 0 = car right)
uniform vec3 ws_center = vec3(0.0);
uniform vec3 ws_up = vec3(0.0, 1.0, 0.0);      // up the pane
uniform vec3 pivot_a = vec3(0.0);
uniform vec3 pivot_b = vec3(0.0);
uniform float blade_len = 0.5;                 // raw units
uniform float sweep_lo = 0.15;
uniform float sweep_hi = 2.6;
uniform float wiper_phase = 0.0;               // 0..1 of a cycle (out and back)
uniform float wiper_period = 1.6;              // seconds per cycle
uniform float wipers_on = 0.0;

varying vec3 obj;
varying vec3 nrm;

void vertex() {
	obj = VERTEX;
	nrm = NORMAL;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float beads(vec2 uv, float t) {
	vec2 id = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float r = h21(id);
	vec2 c = vec2(h21(id + 3.1), h21(id + 7.7)) - 0.5;
	float life = fract(t * (0.05 + r * 0.08) + r);
	float size = mix(0.05, 0.20, h21(id + 1.3)) * smoothstep(0.40, 0.50, h21(id + 9.1)) * smoothstep(0.0, 0.15, life) * (1.0 - smoothstep(0.7, 1.0, life));
	float d = length((f - c * 0.6) * vec2(1.0, 1.15));
	// (a reversed smoothstep with equal edges is undefined in GLSL: it filled whole cells when size reached 0)
	return size > 0.002 ? 1.0 - smoothstep(size * 0.35, size, d) : 0.0;
}

float drips(vec2 uv, float t, float flow) {
	uv.x *= 0.5;
	float col = floor(uv.x);
	float r = h21(vec2(col, 11.0));
	float x = fract(uv.x) - 0.5 + (r - 0.5) * 0.5;
	x += sin(uv.y * 3.0 + r * 6.28) * 0.06;
	float y = fract(uv.y * 0.25 + t * flow * (0.25 + r * 0.35) + r);
	float head = 1.0 - smoothstep(0.03, 0.09, length(vec2(x * 1.2, (y - 0.5) * 4.0)));
	// the trail is a row of small beads left behind (smooth everywhere: hard edges turned into glitch lines in the lens)
	float beadrow = 1.0 - smoothstep(0.0, 0.35, abs(fract(uv.y * 3.0 + r) - 0.5) * 2.0 - 0.3);
	float trail = (1.0 - smoothstep(0.0, 0.035, abs(x))) * smoothstep(0.5, 0.95, y) * (1.0 - smoothstep(0.98, 1.0, y)) * beadrow;
	// a smooth fade at both ends of the head's cycle (fract() wrapped it abruptly)
	head *= smoothstep(0.0, 0.08, y) * (1.0 - smoothstep(0.92, 1.0, y));
	return max(head, trail * 0.45) * smoothstep(0.30, 0.40, r);
}

// seconds since the blade on this pivot last passed this point (large = never: outside its reach)
float since_wipe(vec3 p, vec3 pivot) {
	vec3 d = p - pivot;
	float x = dot(d, right_o);
	float y = dot(d, ws_up);
	float r = length(vec2(x, y));
	if (r > blade_len || y < -0.02 * units_per_m) {
		return 99.0;
	}
	float th = atan(y, x);
	float k = clamp((th - sweep_lo) / (sweep_hi - sweep_lo), 0.0, 1.0);
	// blade angle = lo + (hi - lo) * (0.5 - 0.5 cos(2 pi phase)): it passes k at p1 (going out) and 1 - p1 (coming back)
	float p1 = acos(1.0 - 2.0 * k) / 6.2831853;
	float p2 = 1.0 - p1;
	float ph = wiper_phase;
	float age = ph >= p2 ? ph - p2 : (ph >= p1 ? ph - p1 : ph + 1.0 - p2);
	return age * wiper_period;
}

// the water "height" at a point of the pane (0 dry .. 1 inside a drop)
float water_at(vec2 uv, float t, float flow, float spd) {
	float w = beads(uv, t) * (1.0 - spd * 0.6) + drips(uv * 0.7, t, flow);
	w += beads(uv * 2.3 + 17.0, t * 1.3) * 0.45;
	return clamp(w, 0.0, 1.0);
}

// everything a fragment needs: the water amount and its slope along the pane (across, up), plus the pane axes
struct Wet {
	float w;
	vec2 grad;
	vec3 across_o;
	vec3 up_o2;
};

Wet wet_glass() {
	Wet r;
	vec3 m = obj / units_per_m;
	vec3 n = normalize(nrm);
	vec3 across = cross(up_o, n);
	across = length(across) < 0.2 ? right_o : normalize(across);
	vec3 upp = normalize(cross(n, across));
	vec2 uv = vec2(dot(m, across), dot(m, up_o)) * drops_per_m;
	float windscreen = step(0.35, abs(dot(n, fwd_o))) * step(0.0, dot(obj - ws_center, fwd_o) + 0.05 * units_per_m);
	// positive flow = the drip falls (its trail stays above it). It was negated: at rest and while driving the drips ran
	// UP the glass (playtest 16 Nov). Driving: side glass runs faster (the wind), the windscreen is nearly held still.
	float flow = mix(1.0, mix(1.4, 0.25, windscreen), speed);
	float t = TIME;
	float w = water_at(uv, t, flow, speed);
	// a smooth slope from two extra samples (screen-space derivatives made the drops blocky)
	float e = 0.06;
	float wx = water_at(uv + vec2(e, 0.0), t, flow, speed);
	float wy = water_at(uv + vec2(0.0, e), t, flow, speed);
	vec2 g = vec2(wx - w, wy - w) / e;
	g = g / max(1.0, length(g) / 6.0);   // a drop's rim is steep, never a cliff
	float keep = 1.0;
	if (wipers_on > 0.5 && windscreen > 0.5) {
		float age = min(since_wipe(obj, pivot_a), since_wipe(obj, pivot_b));
		keep = smoothstep(0.0, 1.5, age);
	}
	r.w = w * keep * wetness;
	r.grad = g * keep * wetness;
	r.across_o = across;
	r.up_o2 = upp;
	return r;
}
