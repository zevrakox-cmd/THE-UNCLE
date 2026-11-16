# Rain research for THE UNCLE

Status: research only. No project files were changed. Items marked (inferred) are my engineering judgement, not sourced facts. Primary Resident Evil sources could not be reached (see "Resident Evil").

## Summary: the recommended design

- Replace the GPU particle rain (about 1300 drops, heightfield collision, splash sub-emitters, rain-shield boxes) with camera-attached rain only. Remove the rain shields entirely.
- Build the falling rain from an inside-out cylinder (radius about 8 m, camera at its centre), attached to the camera each frame (inferred; a cylinder must clear the camera's orbit radius or the rain looks too distant, per forum reports).
- Use 3 streak layers on that cylinder: near about 2.5 m, mid about 6 m, far about 12 m (inferred; the Remember Me reference used 4 layers near to far).
- All layers share one 512x512 streak texture (drops on alpha, RGB white), sampled with scrolling UVs. Far layers use a larger UV scale (more drops) and a slower scroll for parallax (per the Remember Me description).
- Fall speed: about 7 m/s for storm drops (inferred; the source gives 3 m/s for 1 mm drops and 9 m/s for drops over 4 mm).
- Wind slant: a fixed angle of roughly 10-15 degrees, driven by one global shader value (inferred).
- Shader: spatial, `unshaded`, `cull_disabled`, depth test on, depth write off, alpha blend (blend_mix) or additive for brightness. Use one material for all three layers.
- Near-camera fade: fade alpha to 0 within about 1 m of the lens, so drops do not appear as blocks on the screen (inferred).
- Intensity: a single global shader parameter (`rain_intensity` 0-1) scales alpha and scroll; rain cost stays constant with intensity because it is texture-based (per the fxguide texture-approach note).
- Indoor rule: an Area3D volume per building (or per room where needed). Inside a volume, a global shelter value lerps to 0 over about 0.5 s and hides the cylinder. Backup: one upward raycast from the camera every 0.2 s; a hit means the player is under cover and rain alpha goes to 0 (inferred).
- Splashes and ripples: no splash particles. Ground puddles use a procedural ripple function in the ground shader (rings from hashed grid cells), with `ripple_max_radius` set to 1 (9 cells) rather than 5 (121 cells). Ripples are masked to puddle areas by a vertex colour or mask texture (inferred).
- Window rain: a separate glass shader with a sliding droplet texture sampled twice at different scales, driving a small UV distortion (per the fxguide glass description). Only on window panes near the player.
- Lightning: one global flash value, applied to the sky and rain alpha.
- Cost budget (inferred targets, measure on a phone): under 6 draw calls for all rain (3 streak layers, glass, ripple ground pass merged into existing materials), under 1 ms GPU on a mid-range Android phone, no per-frame CPU collision work.
- Compatibility renderer: stick to features that work there. Avoid particle collision, depth-based splash placement, and compute. Global shader parameters work (per Godot docs).

## Resident Evil

What could not be verified:
- RE7 (Baker house), RE Village, RE2/RE4 remake rain techniques: no GDC talk, Capcom technical write-up, or Digital Foundry rain breakdown was found in search. Treat any claim about these games' internal rain as unknown.
- PS1 RE2 (1998) and RE3 (1999): no rain technique source found. Sources describe pre-rendered backgrounds with fixed camera angles, so rain there was most likely baked into the background art (inferred).

What the search did show:
- RE4 remake (2023): fans said the rain looked like milk drops, and Capcom said a day-one patch would dial back the aggressive weather effects (search snippets from GGRecon/PushSquare/MP1st; the PushSquare page returned HTTP 403 when fetched).
- RE4 remake: TechRadar notes that puddles and water trenches in the village stand out with ray tracing, with inconsistent performance (search snippet only).
- RE2 remake: fans cited it as handling rain better than RE4 (search snippet, forum comment; weak source).

Practical takeaway: Capcom's own lesson from RE4 was that heavy, bright, high-density rain reads as "milk". Keep drops sparse, thin and dim, and let the streak texture carry the density.

## Mobile / PSX techniques

- Camera-attached cylinder with scrolling streak textures: the common method for cheap rain. Forum and practitioner sources report one or two scrolling layers plus a few hundred camera-centred particles. Sources: Panda3D forum thread (https://discourse.panda3d.org/t/rain-effect/8373) and gamedev.net threads (search only; not read).
- Multi-layer parallax with one texture: Remember Me used four layers near to far on a camera-attached cylinder/cone, rendered from inside, with per-layer UV translation and non-uniform scale; far layers used a larger scale for more drops; a cyclic rotation simulated wind. Layers 1-2 ran occlusion tests at lower resolution, layers 3-4 used distance and depth-mask fade. Cost: about 1.7 ms on PS3, 1.7 ms on Xbox 360, constant across rain strength (source: fxguide Part B).
- Flight Simulator 2004: four textures on a double cone, each scaled down and scrolled slower for parallax (same fxguide source).
- Toy Shop demo: one fullscreen post-process with several moving layers. Looks flat when the camera looks down or moves (same fxguide source). Avoid for our case.
- Screen-space rain overlay: a post-process that ray-traces vertical planes in front of the camera with scrolling drops (gamedev.net anecdote; not read). Cheap but breaks when the camera looks up or down.
- Splashes: placed from a top-down depth map (256x256 over a 20 m x 20 m orthographic frustum, about 7.8 cm per cell), sampled at random positions, with splashes spawned only near the screen. Splash lifetime 10-20 ms. Cost 0.25-0.33 ms on PS3/360 (fxguide Part B). Too heavy for us; we can instead pre-bake splash spots or use ripples only (inferred).
- Sky/rain occlusion: the same top-down depth map reused with a shadow-map-style comparison (fxguide Part B). Our raycast version is the cheap equivalent (inferred).
- Camera droplets: particles on the near plane, linked to the camera transform, cost about 0.3-0.5 ms on last-gen consoles (fxguide Part B).
- Wet surfaces: darken diffuse and boost specular; rough porous surfaces darken most; puddles are blended by height; ripples appear only where water has collected and scale with rain intensity (fxguide Part C, "Game environments - Part C: making wet environments"). Wet albedo rule of thumb: Nakamae asphalt uses diffuse x 0.1-0.3 and specular x 5-10 (cited there).
- Puddle breakup: water collects in low spots first, which breaks up repeating ground textures (fxguide Part C).
- Glass: running water is a sliding texture sampled twice at different translations and scales, driving distortion (fxguide Part B).
- Pragmatic note from PC Gamer's developer roundup (title only; body not retrieved): keep rain layered, use splashes on impact, and reduce scene light because rain darkens the sky.

## Numbers

| Item | Value | Source / status |
|---|---|---|
| Drop size | 0.5-10 mm | fxguide Part B |
| Fall speed | ~3 m/s (1 mm) to ~9 m/s (over 4 mm) | fxguide Part B |
| Storm fall speed for us | ~7 m/s | inferred |
| Cylinder radius | ~8 m | inferred from forum advice |
| Streak layers | 3 (4 in Remember Me) | inferred / fxguide |
| Layer distances | 2.5 m, 6 m, 12 m | inferred |
| Streak texture | 512x512, one shared | inferred |
| Wind slant | 10-15 degrees | inferred |
| Near fade | 0 at 0 m, full by ~1 m | inferred |
| Splash depth map | 256x256, 20 m x 20 m | fxguide Part B (not recommended) |
| Ripple radius | 1 (9 cells) vs 5 (121 cells) | Godot shader page; cost scales with radius squared |
| Indoor shelter fade | 0.5 s | inferred |
| Raycast interval | 0.2 s | inferred |
| Remember Me rain cost | ~1.7 ms (PS3/360) | fxguide Part B |
| Particle rain (current project) | ~1300 GPU particles | project note |

## Godot 4 notes

Spatial shader for the streak cylinder (inferred syntax, check in editor):

```glsl
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D streak_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float scroll_speed = 7.0;
uniform float uv_scale = 2.0;
uniform float layer_scroll = 0.0;
global uniform float rain_intensity;
global uniform float shelter;

void fragment() {
    vec2 uv = UV * uv_scale;
    uv.y += TIME * scroll_speed * 0.05 + layer_scroll;
    float a = texture(streak_tex, uv).a;
    float fade = smoothstep(0.5, 2.0, length(VERTEX));
    ALBEDO = vec3(0.8, 0.85, 0.95);
    ALPHA = a * rain_intensity * (1.0 - shelter) * fade * 0.35;
}
```

- Scrolling per layer: use a separate instance of the same material with a different `layer_scroll` and `uv_scale` (keep to shared texture and one material to limit state changes).
- Global values: set with `RenderingServer.global_shader_parameter_set("rain_intensity", value)` (Godot docs confirm this method exists for shared values such as wind and rain intensity).
- Depth sampling: the shading-language reference lists `uniform sampler2D depth_tex : hint_depth_texture;`. It does not say which renderers support it. Test on Compatibility before relying on it (inferred).
- Discard cost: the reference warns that `discard` prevents the depth prepass from being effective. Use alpha instead of discard for drops.
- Ripple function (from a Godot shader page, procedural, no texture): hash a grid cell, expanding sine rings using `fract(ripple_speed * TIME + hash)`, gradient by finite difference, accumulate over neighbours, subtract from the normal. Set `ripple_max_radius` = 1 and apply only on puddle mask (inferred port).
- Compatibility renderer (from Godot docs): no volumetric fog, no screen-space reflections, no SSIL/SDFGI, no particle trails, no particle SDF collision, no compute, no normal/roughness buffer. RGBA8 colour and 24-bit depth without reverse Z. Per-instance uniforms cap at 16 per shader and cannot be textures or arrays. `hint_normal_roughness_texture` is Forward+ only. SSAO is supported.
- Note the Godot renderer doc says Mobile is the default mobile renderer and lists Compatibility for web. The project uses Compatibility on Android, so the feature limits above apply.

## Sources

Read (fetched successfully):
- https://www.fxguide.com/?p=42356 (Game environments - Part B: rain)
- https://www.fxguide.com/?p=43362 (Game environments - Part C: making wet environments)
- https://80.lv/articles/how-rain-works-in-video-games (partial; no extra numbers)
- https://godotshaders.com/shader/rain-puddles-with-ripples-and-reflection/
- https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html

Fetched but no usable content:
- https://www.pcgamer.com/how-developers-make-perfect-rain-in-games (only title returned)
- https://advances.realtimerendering.com/s2006/Chapter3-Artist-Directable_Real-Time_Rain_Rendering_in_City_Environments.pdf (binary PDF, not decoded)
- https://www.pushsquare.com/news/2023/03/resident-evil-4s-aggressive-weather-effects-will-be-dialled-back-in-day-one-patch (HTTP 403)

Seen in search results only (not read):
- https://discourse.panda3d.org/t/rain-effect/8373
- https://gamedev.net/forums/topic/641737-rain/5052846/
- https://www.techradar.com/features/you-should-play-resident-evil-4-with-ray-tracing-heres-why
- https://www.thegamer.com/resident-evil-4-remake-gta-trilogy-definitive-edition-rain/
- https://mp1st.com/news/resident-evil-4-remake-rain-effect-issues-to-be-addressed-in-day-one-patch
- https://kotaku.com/resident-evil-4-remake-rain-raindrops-re4-gta-trilogy-1850066682
- https://godotshaders.com/shader/rain-and-snow-with-parallax-scrolling-effect/
- https://godotshaders.com/shader/rain-drop-floor-effect/
- https://godotshaders.com/shader/rain-on-glass/
