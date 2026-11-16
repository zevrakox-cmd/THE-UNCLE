# Top 10 rain techniques for THE UNCLE (light rain)

Research only. No project files changed. Ranking is by visual quality and believable motion at low cost, not popularity. Items marked (inferred) are my judgement. Only URLs I opened are listed as sources; search-only hits are noted at the end.

## Ranking

### 1. Layered camera-attached cylinder (Remember Me)
- URL: https://www.fxguide.com/?p=42356 (technique article, no code)
- Licence: unknown (article; no code given)
- Draws: four layers of falling streaks on an inside-out cylinder/cone around the camera, one texture.
- Why it looks good: per-layer UV translation and non-uniform scale; far layers use a larger scale (more drops) and slower scroll; a cyclic rotation fakes wind. Parallax comes from the layering.
- Cost: about 1.7 ms on PS3/360, constant regardless of rain strength (per source). Layers 1-2 used low-res occlusion tests, layers 3-4 distance and depth fade.
- Adoption: technique only. Use our planned 3-layer cylinder with this scroll/scale scheme.

### 2. Rain and Snow with Parallax (steampunkdemon, MIT)
- URL: https://godotshaders.com/shader/rain-and-snow-with-parallax-scrolling-effect/
- Licence: MIT (code header). Requires attribution in credits.
- Draws: procedural streaks, no texture, on a canvas item.
- Motion: each column gets `rn = fract(sin(uv.x * rain_amount))`, which sets its offset, speed (`base + additional * rn`), length, width and alpha. Near/far parameters are interpolated by `rn`, giving depth variety in one pass. Slant is `UV.y * slant`.
- Cost: one pass, no loops, a few sin/fract/step calls. Cheap per pixel, but as written it is a full-screen canvas overlay (overdraw on phone).
- Adoption: port the column maths to spatial UVs on the cylinder (inferred). Do not run it on a full-screen ColorRect.

### 3. Wet-surface material rules (fxguide Part C)
- URL: https://www.fxguide.com/?p=43362 (technique article)
- Licence: unknown (article)
- Draws: darker, glossier ground; puddles in low spots first; ripples only where water collects.
- Why it looks good: most of the "it is raining" read comes from the ground. Wet albedo about x0.1-0.3 and specular x5-10 (cited there for asphalt).
- Cost: near zero. Material values only.
- Adoption: technique only, add to existing ground materials. Highest value per millisecond on this list.

### 4. Procedural ground ripples (SEED, CC0)
- URL: https://godotshaders.com/shader/rain-drop-floor-effect/ and https://godotshaders.com/shader/rain-puddles-with-ripples-and-reflection/
- Licence: CC0 (page states it; the header also says "CC0 / MIT").
- Draws: expanding rings from jittered cells, offsetting a captured screen texture on a full-view ColorRect.
- Motion: each cell has a hashed centre and phase; age `t = fract(0.3*TIME + hash)`; amplitude fades with `(1-t)^2`. Rings are not synchronised, so they look organic.
- Cost: the main cost is a 25-cell loop (MAX_RADIUS 2) with two screen samples per pixel. Reduce MAX_RADIUS to 1 (9 cells) (inferred to be much cheaper). Mask it to puddle areas.
- Adoption: port into the ground spatial shader, restricted to a puddle mask. Not as a full-screen overlay.

### 5. Layered snow shader with depth blur (gerardogc2378, CC0)
- URL: https://godotshaders.com/shader/let-it-snow/
- Licence: CC0 (page states it). Origin is a Shadertoy piece; the original author/link is not given.
- Draws: 5 layers of cell-grid dots, scaled by (1 + i*0.5), so higher layers use larger cells. Slower fall for later layers (divisor 1 + i*0.015). Per-cell hashed jitter and brightness.
- Why it looks good: a clear depth ordering across layers. Stretch the cells vertically and the dots become streaks (inferred).
- Cost: one pass with 5 loop iterations; cheap. Full-screen canvas, so port it to the cylinder.
- Adoption: port the layer/scale/speed scheme for rain. Drop the focus blur on phone.

### 6. Glass with normal-map distortion (miskatonicstudio, CC0)
- URL: https://godotshaders.com/shader/raindrops-glass/
- Licence: CC0 (page states it; images/videos on the page are not covered).
- Draws: screen-texture distortion from a normal map. Drops are baked in Blender (video) or drawn in a viewport (particle trails).
- Cost: one screen-texture sample plus one normal sample per pixel. The baked version is cheap; the real-time viewport version adds a render pass each frame.
- Adoption: baked normal-map texture on window panes near the player only. Skip the real-time viewport.

### 7. Camera-near lens droplets (fxguide Part B)
- URL: https://www.fxguide.com/?p=42356
- Licence: unknown (article)
- Draws: particles on the near plane, linked to the camera transform.
- Believability: adds a sense of wet lens. Cost about 0.3-0.5 ms on last-gen consoles (per source).
- Adoption: technique only. Use a few sprites, not particles, on phone (inferred).

### 8. Rain on glass, SDF drops with trails (Gerardo LCDF, MIT)
- URL: https://godotshaders.com/shader/rain-on-glass/
- Licence: MIT (the page links to the MIT text).
- Draws: running drops with tear-like tails, refraction, blur where trails are dense, blue tint, vignette.
- Why it looks good: the most convincing glass look of this group.
- Cost: heavy. Each pixel calls the drop function three times (colour plus two normal offsets), about six drop-layer evaluations plus a screen sample. Not for phones as is.
- Adoption: reference only. If used, one drop layer, no normal passes, one window.

### 9. Top-down depth map for splashes (fxguide Part B)
- URL: https://www.fxguide.com/?p=42356
- Licence: unknown (article)
- Draws: splashes at random points where a top-down depth map (256x256 over 20 m x 20 m, about 7.8 cm per cell) says there is ground. Splash lifetime 10-20 ms.
- Cost: 0.25-0.33 ms on PS3/360 (per source), plus a depth render.
- Adoption: skip the runtime version. Pre-place a few splash spots on puddles and reuse them (inferred).

### 10. GPU particle rain with wind and weather transitions (parachutino, MIT)
- URL: https://github.com/parachutino/godot-weather-2D
- Licence: MIT (page states it; full LICENSE not read).
- Draws: textured rain and snow particles with wind (-1 to 1), size, amount, darkening and transitions. Targets Godot 3.2 (inferred from example code).
- Why it is last: particle counts cost CPU/GPU per frame, and amount changes restart the emitter (page notes this "looks weird"). The useful part is the wind and transition logic, not the look.
- Adoption: borrow the wind and transition ideas only. Keep our shader-based rain.

## Recommended combination for THE UNCLE (light rain)

- Combine entries 1 + 2 + 3 + 4: layered cylinder (3 layers), column-hash streaks ported to spatial UVs, wet ground materials, and puddle-masked ripples with MAX_RADIUS 1. Add 6 for the one nearby window pane only.
- Targets (inferred, tune on a phone): 3 layers at about 2.5 m, 6 m and 12 m; column counts about 60, 120 and 200 per layer; near streak length about 0.2 and far about 0.1 in UV units (defaults from entry 2); alpha about 0.3-0.4 near, lower far; fall speed about 7 m/s for storm drops.
- Non-static motion: re-seed each column's hash with `floor(time / cycle)` so each streak picks a new phase, length and offset every cycle (inferred). A fixed hash per column is what makes the current rain look like repeating sheets.
- Per-drop variation: vary speed per column with `base + additional * rn` (entry 2) and give far layers a slower scroll (entry 1).
- Wind: one global slant value (default 0.2, entry 2), plus a slow gust `slant += 0.15 * sin(TIME * 0.05)` (inferred), with a small sway per column so streaks do not tilt in lockstep.
- Avoid: full-screen canvas rain overlays on phone; more than one drop-layer function per pixel (entry 8); 25-cell ripple loops at MAX_RADIUS 2; `discard` (use alpha); per-frame CPU collision for splashes; bright or dense drops (the RE4 "milk" complaint in RAIN_RESEARCH.md).
- Phone budget (inferred): under 1 ms GPU for all rain on a mid-range Android device, under 6 draw calls, no particles except optional sprites.

## Notes on sources

- Search-only (not opened, not ranked): Weather FX Free (CC-BY-4.0, Godot 4.3/4.7 per search snippet); Rain Puddles V3 (MIT per snippet); TCA Weather System (MIT per Asset Library, GPUParticles not confirmed). Check their pages before adopting.
- Already read in docs/RAIN_RESEARCH.md: fxguide Part B and Part C, godotshaders rain-puddles-with-ripples-and-reflection.
- Shadertoy default licence is CC BY-NC-SA 3.0 unless the author says otherwise (per a search snippet). Only use Shadertoy code with an explicit CC0/MIT tag.
