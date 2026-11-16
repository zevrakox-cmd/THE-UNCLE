# THE UNCLE: AAA Polish Catalog (Godot 4.7, PS1-style horror)

Scope: a catalog of polish techniques for a small team building a PS1-style first-person horror game in Godot 4.7. PC uses Forward+; Android uses GL Compatibility. No code changes are implied by this document.

Priority key: **P1** must have, **P2** should have, **P3** nice to have.
Cost key: **PC** = Forward+ desktop, **Mob** = Android GL Compatibility (or Mobile renderer when noted).

## 0. Renderer constraints that shape every item

These come from the official Godot renderer and feature pages (verified in search results this session, see links in each section). Check them against the exact 4.7 release before committing to a feature.

| Feature | Forward+ (PC) | Mobile | GL Compatibility (Android) |
|---|---|---|---|
| Volumetric fog | Yes | No | No. Use depth/height fog (works on all three). |
| LightmapGI (baked GI) | Yes (bake on desktop) | Yes, bake on desktop; Android renders baked maps | Docs conflict by version. Bake on desktop and verify on device. |
| GPUParticles3D | Yes | Yes | Reports conflict (some say they silently fail). Use CPUParticles3D on Android. |
| Shader pipeline precompile | Yes | Yes | No. Warm up by rendering each material once during loading. |
| SCREEN_TEXTURE | Removed in 4.0. Use `uniform sampler2D screen_texture : hint_screen_texture;` | Same | Same |

Official pages: [Renderer overview](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html), [Volumetric fog](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html), [Pipeline compilations](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html).

---

## A. Scene transitions

**A1. Fade-to-black with a CanvasLayer overlay** `P1`
- What: a full-screen ColorRect on a high CanvasLayer, alpha tweened 0 to 1 and back.
- Why: the cheapest transition that hides every scene cut; the base for everything else.
- How: CanvasLayer (layer 100) > ColorRect (full rect, mouse_filter Ignore) > Tween `modulate:a`. Use `create_tween().set_ease(Tween.EASE_IN_OUT)`. Tween with `process_mode = ALWAYS` if the game is paused.
- Cost: PC negligible. Mob negligible.
- Src: [Godot Tweens](https://docs.godotengine.org/en/stable/classes/class_tween.html)

**A2. Dip-to-black that holds black for N frames** `P1`
- What: hold the fully black frame for 2 to 4 rendered frames before the scene swap, then fade in after the new scene has rendered once.
- Why: removes the single-frame flash of the old or half-loaded scene that makes cuts look cheap.
- How: await `get_tree().process_frame` in a loop after alpha reaches 1; swap; await one process frame; fade in.
- Cost: PC/Mob: 2 to 4 frames of time. No GPU cost.

**A3. Threaded scene loading behind the black** `P1`
- What: load the next room in the background, show black only while the remaining work runs.
- Why: avoids main-thread hitches from `change_scene_to_file`.
- How: `ResourceLoader.load_threaded_request(path)`, poll `load_threaded_get_status()` each frame, then `instantiate()` in small slices.
- Cost: PC low. Mob low (memory spike on load is the real risk).
- Src: [Resources and ResourceLoader](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html)

**A4. Pre-instanced rooms with visibility toggles (seamless cuts)** `P2`
- What: keep adjacent rooms instanced but hidden; swap `visible` and `process_mode` at a door.
- Why: a door can be a true cut with zero load, the way many horror games hide loads in corridors.
- How: a Node3D per zone, `process_mode = PROCESS_MODE_DISABLED` for far zones, plus a portal trigger Area3D.
- Cost: PC: draw cost unchanged if culled. Mob: keep the instance count low (see J1).

**A5. Eye-blink lid transition** `P2`
- What: two-frame "blink" where a dark vignette closes and opens in about 0.25 s.
- Why: gives a diegetic reason to cut, such as sleep, faint, or a jump-scare reset.
- How: a shader on a fullscreen quad with a top and bottom lid mask (smoothstep on screen Y, animated `lid` uniform).
- Cost: PC/Mob negligible.

**A6. Dissolve wipe with noise threshold** `P2`
- What: the screen dissolves through a noise texture with a glowing edge.
- Why: a stylistic change for dream or memory sequences without a hard cut.
- How: `shader_type canvas_item;` with `uniform sampler2D screen_texture : hint_screen_texture;`, a noise texture, `if (n < progress) discard` style test with `smoothstep` for the edge glow. Tween `progress`.
- Cost: PC/Mob: one fullscreen pass for the duration. Keep it under 0.6 s.
- Src: [Universal Transition Shader (godotshaders.com)](https://godotshaders.com/shader/universal-transition-shader/), [Scene transition shaders forum thread](https://forum.godotengine.org/t/scene-transition-shaders-for-godot-4-iris-circle-wipe-pixel-dissolve-free-lite-pack-short-demo/145573)

**A7. Mask wipe (directional or iris)** `P3`
- What: a grayscale mask decides when each pixel reveals.
- How: same pattern as A6 with a luma mask texture or a radial distance mask for an iris.
- Src: [Super Mario World Transition (godotshaders.com)](https://godotshaders.com/shader/super-mario-world-transition/)

**A8. VHS / CRT glitch cut** `P2`
- What: 4 to 8 frames of horizontal slice displacement, RGB split, and noise bands at a cut.
- Why: signals a supernatural or tape-based jump, and hides cuts without a fade.
- How: post shader with `TIME` quantized to 1/12 s steps (`floor(TIME*12.0)`), random row offset from a hash of the row index, `hint_screen_texture` read. Enable only for the duration.
- Cost: PC: one pass, cheap. Mob: fold it into the existing post shader (C-section) instead of adding a pass.
- Src: [godotshaders.com tag: psx](https://godotshaders.com/shader-tag/psx), [Retro Shaders Pro (paid, includes VHS)](https://danielilett.itch.io/retro-shaders-pro-for-godot)

**A9. Match cut (pose and framing continuity)** `P2`
- What: the camera ends on a shape or light in a position that the next shot starts on.
- Why: makes a cut feel like one continuous action, the classic film technique that survival-horror games use for door and stair transitions.
- How: author the end pose of the outgoing camera and the start pose of the next scene as the same Transform3D marker. Keep FOV identical across the cut.
- Cost: none, design only.

**A10. Blackout-based jump cut for scares** `P2`
- What: a 0.1 s black, then the scare frame; no fade.
- Why: a black gap between two stares is more threatening than a fade.
- How: a single-frame ColorRect toggle synced with audio (see I1).
- Cost: none.

**A11. Sleep and wake sequence** `P3`
- What: a blur-in, fade, slow focus pull on wake.
- How: DOF or blur shader uniform tweened from high to zero, with fade (A1).
- Cost: PC: DOF cost. Mob: skip DOF, use a shader blur on the post pass only.

---

## B. Camera and motion

**B1. Interaction camera animation (AnimationPlayer on the camera pivot)** `P1`
- What: when the player opens a drawer or picks up an item, the camera follows an authored curve, then returns.
- Why: gives weight to every interaction. Polished games almost never let the player just snap to a target.
- How: AnimationPlayer on a Node3D `CameraPivot`; keyframes on position and rotation; a Call Method track to hand control back. Lock input during play.
- Cost: negligible.
- Src: [Godot AnimationPlayer](https://docs.godotengine.org/en/stable/tutorials/animation/introduction.html)

**B2. Vehicle get-in and get-out glide** `P1`
- What: the camera lerps from standing to a seat anchor with ease-in-out, collision disabled on the body.
- Why: a car or cart entrance that feels deliberate instead of a teleport.
- How: Marker3D `SeatAnchor`; Tween position and rotation over 0.6 to 1.0 s with `TRANS_CUBIC`; switch the collision shape of the player capsule to a seated shape during the move; freeze head bob.
- Cost: negligible.

**B3. Seated view with limited look range** `P2`
- What: while seated, the camera's yaw and pitch are clamped to a cone around the seat forward.
- Why: makes the seat feel like a place, not free-floating.
- How: clamp rotation in `_unhandled_input` relative to the seat transform; lerp the clamp back on stand-up.
- Cost: negligible.

**B4. Hiding (crouch under furniture) camera** `P1`
- What: the camera drops and tilts slightly, and the view is partly blocked by the furniture edge.
- Why: sells the hide state and makes hiding visually legible.
- How: a crouch state tweens `CameraPivot.position.y` down by 0.6 to 0.9 m; add a slight roll of 2 to 4 degrees; use a short-range lerp on FOV (minus 3 to 5 degrees) to tighten.
- Cost: negligible.

**B5. Breath and held-breath camera** `P2`
- What: during a hide or held breath, the view micro-sways with the breath rhythm, and the sway stops when breath is held.
- Why: makes stillness a mechanic the player can feel.
- How: sine sway on the pivot Y (0.6 Hz, 0.5 cm); multiply amplitude by `1 - held_breath`.
- Cost: negligible.

**B6. Stair and step camera** `P1`
- What: a small vertical dip on each step, with a slight forward bob.
- Why: the single biggest "this feels real" motion cue in first-person.
- How: detect the step by `is_on_floor()` transitions and vertical velocity; add a damped spring on the camera Y (k around 180, damping around 18); impulse on landing proportional to fall speed.
- Cost: negligible.
- Src: [Godot CharacterBody3D docs](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)

**B7. Head bob by distance travelled, not time** `P1`
- What: head bob phase advances with distance walked, so speed changes do not desync the bob.
- Why: removes the "floaty at high speed" feel.
- How: accumulate `phase += velocity.length() * delta / stride_length`; `y = sin(phase*2) * amp`, `x = cos(phase) * amp*0.5`; scale amp by speed and stance; add a toggle (K-section).
- Cost: negligible.

**B8. Recoil and impulse** `P2`
- What: a short pitch kick and return for any hit, shot, or heavy landing.
- How: a spring on the pivot rotation; add impulse on event; decay with a critically damped spring.
- Cost: negligible.

**B9. Lean around corners** `P2`
- What: the player leans left or right, with the camera offset and roll, blocked by a raycast so the camera does not clip.
- How: side raycasts from the head; lean offset = min(lean_target, clearance); roll 8 to 12 degrees; lerp with a 0.15 s time constant.
- Cost: 2 short raycasts per frame. PC/Mob low.

**B10. Motion-blur alternative for PS1 look** `P2`
- What: no per-pixel motion blur. Use a short afterimage or ghost frame on fast turns instead, or nothing.
- Why: real motion blur conflicts with the crisp PS1 look and is expensive on mobile. Xbox guidance says to avoid or offer a toggle.
- How: keep a blended copy of the last frame in a SubViewport and mix at 0 to 15 percent during a fast turn only.
- Cost: PC: one extra texture. Mob: skip it on Compatibility unless profiled.
- Src: [Xbox Accessibility Guideline 117](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117)

**B11. Camera shake with trauma model** `P1`
- What: a trauma value 0 to 1 that decays; shake = trauma squared times noise.
- Why: shake that scales with severity without looking cheap.
- How: `trauma = clamp(trauma - decay*delta, 0, 1)`; offset from smooth noise (FastNoiseLite) sampled by TIME; apply to pivot rotation, not position, to keep the PS1 look stable.
- Cost: negligible.
- Src: [Vlambeer "The Art of Screen Shake" (GDC talk, search for the title)](https://www.gdcvault.com/)

**B12. Sprint FOV kick** `P3`
- What: FOV widens 3 to 6 degrees while sprinting and returns.
- How: Tween `camera.fov`; make the amount an option (K-section).
- Cost: negligible.

**B13. Ladder and climbing camera** `P2`
- What: the camera locks facing the ladder, moves with climb steps, and the arms or hands occupy the lower view.
- How: a path on a Curve3D or stepped Tween through Marker3D nodes; lock yaw to ladder normal.
- Cost: negligible.

---

## C. Post-processing for PSX horror

Mobile rule of thumb: every full-screen pass costs fill-rate. Merge the PSX pass (dither, quantize, scanline, grain, vignette, CRT) into one canvas or spatial post shader.

**C1. Ordered (Bayer) dithering before color quantization** `P1`
- What: a 4x4 Bayer threshold added to each channel before rounding to fewer bits.
- Why: this is the PS1 gradient signature. Without it, quantized gradients band badly.
- How: post shader on a SubViewport or screen texture; `float b = bayer4(FRAGCOORD.xy)`; `c = floor(c * levels + b - 0.5) / levels`. Use 16 to 32 levels per channel for a PSX look.
- Cost: PC: one post pass. Mob: merge into the existing post pass.
- Src: [godotshaders.com tag: dither](https://godotshaders.com/shader-tag/dither), [Bit Depth / Posterize with optional dithering](https://godotshaders.com/?p=15134)

**C2. Color quantization (bit depth reduction)** `P1`
- What: 5 bits per channel (RGB555) or palette-based quantization.
- How: part of C1. For palette, sample a palette texture and pick nearest with a small LUT.
- Cost: negligible within the same pass.
- Src: [PixelDither (godotshaders.com tag: dither)](https://godotshaders.com/shader-tag/dither)

**C3. Vertex snapping (PS1 jitter)** `P1`
- What: vertices snap to a coarse grid in clip space, causing wobble on moving geometry.
- Why: the most recognizable PS1 cue; without it the 3D reads as modern.
- How: in a spatial shader `vertex()`, after computing `VERTEX` in clip space: `clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0); clip.xyz /= clip.w; clip.xy = floor(clip.xy * snap_res) / snap_res; clip.xyz *= clip.w; POSITION = clip;`. Snap resolution uniform ~ 160x120 to 320x240.
- Cost: negligible. Known issue: shadows can glitch with snapping in some setups. Test the shadow pass.
- Src: [PS1/PSX Model (godotshaders.com)](https://godotshaders.com/shader/ps1-psx-model/), [PSX Shader with vertex colors and corruption slider](https://godotshaders.com/shader/psx-shader-with-vertex-colors-and-corruption-slider/), [Godot PSX Style Demo (GitHub, MIT)](https://github.com/MenacingMecha/godot-psx-style-demo)

**C4. Affine texture warp** `P2`
- What: UVs interpolated without perspective correction, so textures swim on large triangles.
- Why: the second signature PS1 cue. Pairs with C3.
- How: do the UV divide manually. Pass `UV/w` and `1/w` (or use a `noperspective` varying if your 4.7 build accepts it; verify). In the fragment, `uv = uv_over_w / inv_w`. The MenacingMecha demo shows the working pattern.
- Cost: negligible. Triangles should be subdivided for the warp to show; budget extra triangles on large floors and walls (see J-section).
- Src: [PS1 Shader (godotshaders.com) with affine toggle](https://godotshaders.com/shader/ps1-shader), [Godot PSX Style Demo](https://github.com/MenacingMecha/godot-psx-style-demo)

**C5. Low-resolution render target with upscale** `P1`
- What: render the 3D world into a SubViewport at about 320x180 to 480x270, stretched to the window with nearest filtering.
- Why: the PS1 look is partly resolution. Also the biggest performance lever on phones.
- How: SubViewportContainer with `stretch = true`, SubViewport `size` set from a resolution setting; TextureFilter Nearest on the container's texture. Keep UI at native resolution in a separate CanvasLayer outside the SubViewport.
- Cost: PC and Mob: big saving. Pitfalls: UI and text pixelate if placed inside, and tween or particle motion looks jagged at low res.
- Src: [Forum: render game at lower resolution and post-processing at full resolution](https://forum.godotengine.org/t/render-game-at-a-lower-resolution-and-post-processing-at-full-resolution/79800), [Subviewport pixelization in the distance](https://forum.godotengine.org/t/subviewport-pixelization-gets-more-pixelized-in-the-distance/115701)

**C6. Scanlines and CRT mask** `P2`
- What: horizontal scanlines (darkening every other row), optional slot mask.
- How: `float s = 0.5 + 0.5*sin(UV.y * screen_height * PI)`; mix at 5 to 15 percent. Make intensity a setting.
- Cost: negligible within the post pass.
- Src: [CRT + VHS Effects (Compatibility Mode Safe), godotshaders.com/shader-tag/psx](https://godotshaders.com/shader-tag/psx)

**C7. Chromatic aberration (edge only)** `P2`
- What: RGB offset that grows toward the screen edges.
- Why: cheap-lens feel. Use only on edges, and only during tension beats.
- How: sample `screen_texture` three times with offset `(UV - 0.5) * strength * length(UV-0.5)`.
- Cost: three texture reads per pixel. Mob: keep strength at zero on low settings.

**C8. Film grain (animated noise)** `P2`
- What: animated noise at low amplitude.
- How: hash of `UV * res + floor(TIME*24.0)`; add at 2 to 6 percent; a setting for on and off.
- Cost: negligible.

**C9. Vignette with darkness pulse** `P2`
- What: darkening corners; a stronger vignette at low health or stress.
- How: `v = smoothstep(r0, r1, length(UV-0.5))`; drive r0 from a stress uniform.
- Cost: negligible.

**C10. Bloom and glow, used sparingly** `P3`
- What: only on emissive lights and screens, not the whole frame.
- How: WorldEnvironment glow with a high threshold on Forward+ or Mobile. Check Compatibility support before relying on it on Android.
- Cost: PC: moderate. Mob: skip or verify.
- Src: [Renderer overview](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)

**C11. Depth and height fog** `P1`
- What: distance and height-based fog for the PS1-era murk; the one fog that runs on every renderer.
- How: WorldEnvironment fog, Depth mode, with Height falloff. Tune density per zone with a Tween.
- Cost: PC low. Mob low.
- Src: [Volumetric fog page (lists depth fog as portable)](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html)

**C12. Color grading with a LUT or tint** `P2`
- What: a fixed grade per zone (cold blue hallway, sickly green basement, desaturated outdoor).
- How: on Forward+ or Mobile, a color correction LUT in WorldEnvironment. On Compatibility, a single `vec3` multiply and a saturation uniform in the post pass.
- Cost: negligible.

**C13. Sharpening** `P3`
- What: a light sharpen on the UI-free low-res image.
- Why: the upscale from C5 blurs; most PS1 looks are crisp. Usually leave it off; use nearest upscale instead.
- Cost: one more tap. Skip on Mobile.

**C14. Post-pass budget and merge** `P1`
- What: one fullscreen post shader containing dither, quantize, grain, vignette, scanline, CRT, and VHS toggles, driven by uniforms.
- Why: one pass costs about the same as three; each extra pass is a full-screen read and write.
- How: a single ShaderMaterial on a ColorRect or CanvasLayer; uniforms set from a settings singleton.
- Cost: this is the main mobile saving in the post stack.

---

## D. Lighting and atmosphere

**D1. Flashlight as a SpotLight3D with a cookie texture** `P1`
- What: a spotlight with a cookie that adds a real beam shape, falloff, and a lens ring.
- Why: a flashlight reads as a tool, and it is the core horror light. Amnesia-style games use the light as a risk resource.
- How: SpotLight3D with `light_projector` (a cookie texture); shadow on for PC only, off on Android; a slight flicker via noise on `light_energy`.
- Cost: PC: moderate (shadow). Mob: keep shadows off.
- Src: [Amnesia: The Bunker sound and light tension (GamesRadar)](https://gamesradar.com/amnesia-the-bunker-uses-a-sound-illusion-from-scary-movies-and-mario-64-to-quietly-stress-you-out)

**D2. Battery dimming** `P2`
- What: as battery drains, color shifts from white to yellow and energy drops.
- How: lerp `light_color` and `light_energy` with the battery value; a flicker threshold near empty.
- Cost: negligible.

**D3. Light flicker by noise, not random** `P1`
- What: flicker from smooth noise plus rare hard drops.
- Why: pure random flicker reads as a bug. Smooth noise with a rare drop reads as a failing bulb.
- How: FastNoiseLite sampled by time; energy = base * (0.85 + 0.15*n); a rare drop with a Timer and a short Tween.
- Cost: negligible. Photosensitivity: see K-section for a flash-rate limit.

**D4. Lightning flash** `P2`
- What: a multi-flash lightning burst with a short after-glow.
- How: AnimationPlayer with 2 to 4 short bright keyframes on a DirectionalLight3D or the sky energy; optional shader flash on the sky; stagger with a thunder delay.
- Cost: negligible.

**D5. Volumetric fog and light shafts** `P2` (PC only)
- What: fog that catches the flashlight beam.
- Why: very high impact for the PC build.
- How: Forward+ only: enable volumetric fog in WorldEnvironment; set Volume Size for detail vs cost (larger size is more detailed, smaller is faster); keep Volume Depth low.
- Cost: PC: moderate to high. Mob: unavailable; use D6 instead.
- Src: [Volumetric fog docs](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html)

**D6. Fake light shafts (Android fallback)** `P2`
- What: camera-facing additive cone meshes or quads that fade by depth and angle.
- Why: gives the beam look where volumetric fog is not available.
- How: a cone mesh with a fresnel-like alpha falloff; `blend_add`; `no_depth_test` off; render priority above the fog.
- Cost: low, but overdraw can add up. Keep the count under 6 visible shafts.

**D7. Baked lighting for static geometry** `P1`
- What: bake GI and shadows on static rooms; realtime for the flashlight and a few lights.
- Why: the best ratio of look to cost for a small team.
- How: LightmapGI bake on desktop with Forward+ or Mobile renderer; imported meshes only (CSG and primitive meshes cannot store UV2); increase UV2 padding if bleeding appears.
- Cost: PC: bake time. Mob: lightmap rendering is supported on Android when baked on desktop; Compatibility rendering of lightmaps is version-dependent, so test on device.
- Src: [Using LightmapGI (4.x docs)](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_lightmap_gi.html), [LightmapGI Compatibility PR 85120](https://github.com/godotengine/godot/pull/85120)

**D8. Vertex-colour lighting for props and characters** `P2`
- What: bake light and AO into vertex colours on props and characters.
- Why: PS1 games used per-vertex light. It matches the look and costs almost nothing.
- How: bake in Blender or the editor, store in COLOR, multiply in the spatial shader; Godot 4.4 added per-vertex lighting in the renderer, but check the 4.7 behavior.
- Cost: negligible.

**D9. Light probes and ambient fallback** `P3`
- What: ambient color and an environment sky light for dynamic objects.
- Why: dynamic props that sit in shadow still need a base.
- How: WorldEnvironment ambient source = Color or Sky, low energy, tint per zone. VoxelGI and SDFGI are Forward+ only; treat them as PC extras.
- Cost: PC moderate. Mob: use Color ambient.

**D10. Emissive tricks for screens, lamps, and eyes** `P2`
- What: emission on materials with a bloom-free glow, or a small omni light attached to the emissive part.
- Why: an emissive mesh reads bright without the cost of a light. Add a single small OmniLight only where it matters.
- How: StandardMaterial3D `emission_enabled` with `emission_energy_multiplier`; one OmniLight3D per lamp, shadows off.
- Cost: PC low. Mob low.

**D11. Light budget and culling** `P1`
- What: a cap on simultaneous lights per room and a range cap on each.
- Why: unbounded lights are the biggest cause of mobile frame drops.
- How: set `omni_range` and `spot_range` tight; disable shadows on anything beyond 6 m; use a manager that enables only nearby lights.
- Cost: PC and Mob: a clear saving.

**D12. Dark-zone exposure curve** `P3`
- What: a tone map and exposure that keeps dark zones readable only where the flashlight reaches.
- How: tonemap in WorldEnvironment (Filmic or Linear); lower ambient; use the flashlight to set local readability.
- Cost: negligible.

---

## E. Translucency and materials

**E1. Glass with fake reflection and dirt** `P1`
- What: a transparent spatial shader with a dirt mask and a reflection from a sky or probe.
- How: `render_mode blend_mix, cull_back`; roughness and dirt from a texture; reflection via `hint_screen_texture` or a ReflectionProbe on PC.
- Cost: PC: modest. Mob: keep the glass count low and avoid stacked panes.

**E2. Wet surfaces via roughness mask** `P1`
- What: puddles and wet floors with lower roughness and darker albedo.
- How: vertex-colour or texture mask drives `ROUGHNESS` and `ALBEDO` multiply; add a slight scroll-noise ripple on the normal.
- Cost: negligible.

**E3. Decals for grime and blood** `P1`
- What: stains, cracks, and blood on walls and floors.
- How: Forward+ has a Decal node; on Compatibility, use alpha quads placed with an offset, or a vertex-colour mask. Use a shared decal atlas.
- Cost: PC: decal cost scales with overlap. Mob: quads only.

**E4. Dirt and AO in vertex colours** `P2`
- What: darkening in corners and edges baked into vertex colours.
- Why: fake AO that works on every renderer.
- Cost: negligible.

**E5. Subsurface look for skin without SSS** `P2`
- What: a warm rim and wrap lighting that suggests skin translucency.
- How: a custom term in the spatial shader using `LIGHT` and `NORMAL` with a wrap value of about 0.3; a red tint on the rim.
- Cost: negligible.

**E6. Alpha scissor for foliage and grates, blend only for glass** `P1`
- What: alpha cutout (scissor) for vines, cloth, and fences; true blending only for glass and fog.
- Why: alpha blend causes sort issues and overdraw; scissor is opaque for sorting.
- How: `render_mode depth_draw_opaque`; `alpha_scissor_threshold`.
- Cost: scissor is cheap on PC and Mob. Blend is expensive.

**E7. Dithered transparency for camera-blocking geometry** `P2`
- What: when a wall or prop blocks the view, fade it with a screen-door dither, not alpha blend.
- Why: no sorting artifacts; cheap; matches the PS1 dither.
- How: spatial shader with `ALPHA` from a Bayer threshold compared with a distance value; `discard` below the threshold.
- Cost: negligible.

**E8. Sorting and render priority fixes** `P2`
- What: explicit render priority on translucent materials; order flames, smoke, and glass correctly.
- How: `render_priority` on materials; `sorting_offset` on particles; keep translucent counts low.
- Cost: negligible.

**E9. Normal-map budget for PSX** `P3`
- What: no normal maps on most surfaces; use a few on hero props only.
- Why: normal maps read as modern at PS1 resolution and cost sampling.
- Cost: saves bandwidth on Mob.

**E10. Texture resolution and filtering** `P1`
- What: 64x64 to 128x128 textures, nearest filtering, no mipmaps on the PSX pass.
- Why: the PS1 texture look. Mipmaps smooth the look away.
- How: import settings: Nearest filter; set Filter off for PSX materials only, mipmaps optional for distance.
- Cost: saves memory on Mob.
- Src: [Forum: disable texture filtering after shader](https://forum.godotengine.org/t/disable-texture-filtering-nearest-after-shader/85004)

**E11. Water surfaces (standing water, flooded floors)** `P3`
- What: a simple animated water plane with a scroll normal and a flat colour.
- How: spatial shader with `TIME` offset in UV; a fresnel rim; avoid screen reflection on Android.
- Cost: low.

---

## F. VFX (particles, flipbooks, breath, blood)

**F1. Dust motes in light beams** `P1`
- What: slow floating dust that catches the flashlight.
- How: CPUParticles3D with a few hundred particles, emission inside a box around the beam; small billboard quads; a shader that brightens particles inside the spot cone (check spot angle via dot product).
- Cost: PC: low. Mob: CPUParticles3D, low count (under 200 visible).

**F2. Rain on glass and rain sound-match** `P2`
- What: streak particles on windows, plus a screen-space drip overlay.
- How: CPUParticles3D on a window plane; a post overlay as a noise drip texture scrolled down.
- Cost: low on PC. On Mob, use the overlay only.
- Note: the project's own rain research should decide scope.

**F3. Breath fog in cold rooms** `P2`
- What: visible breath on cold rooms and during held breath.
- How: a billboard flipbook (4 to 8 frames) on the camera-facing point at the mouth; toggled by the cold zone flag.
- Cost: negligible.

**F4. Sparks** `P2`
- What: short bursts from electrical hits or metal scrapes.
- How: CPUParticles3D, 10 to 20 particles, lifetime 0.3 s, additive billboard quad; play on hit events.
- Cost: negligible.

**F5. Blood and gore splatter** `P1`
- What: decals and small particle bursts, not huge emitters.
- How: pooled quads (see J9) with a splatter flipbook; a 5 to 8 particle burst.
- Cost: PC low with pooling. Mob low with pooling.

**F6. Flipbook shader for any sprite effect** `P2`
- What: one shader that plays a sprite sheet with a frame index uniform.
- How: `vec2 uv = (UV + vec2(frame % cols, floor(frame / cols))) / vec2(cols, rows)`; frame = floor(TIME * fps) % total.
- Cost: negligible.

**F7. CPU vs GPU particles by platform** `P1`
- What: a rule for which particle system to use per renderer.
- Why: reports conflict on GPU particles under Compatibility; some say they silently fail.
- How: use CPUParticles3D on Android; GPUParticles3D on PC only; verify on device by counting visible particles in a debug overlay.
- Cost: CPU particles cost CPU time; keep counts low on Mob.
- Src: [Forum: GPUParticles vs CPUParticles for lower end devices](https://godotforums.org/d/37279-gpuparticles-vs-cpuparticles-for-lower-end-devices), [Renderer overview](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)

**F8. Particle emission budget and pooling** `P1`
- What: a cap on total visible particles and reuse of emitters.
- How: a manager that counts active emitters; a pool of 6 to 10 emitters reused for sparks, blood, and dust.
- Cost: saves CPU spikes on Mob.

**F9. Dust kicked up by footsteps and doors** `P3`
- What: small puffs on floor contact and door slams.
- How: one-shot CPUParticles3D, 8 to 12 particles, short lifetime.
- Cost: negligible.

---

## G. UI and motion graphics

**G1. Diegetic notes and documents** `P1`
- What: notes and papers are real objects in the world, read through the camera, not flat menus.
- Why: keeps the fiction intact and matches the story-first direction.
- How: a MeshInstance3D quad with a SubViewport texture of the note UI; inspect by moving the camera to a Marker3D; a Tween on position and rotation.
- Cost: a SubViewport per open note. Keep it to one live at a time on Mob.

**G2. Item inspection rotate** `P1`
- What: an inspected item rotates with mouse drag and returns to rest on exit.
- How: a pivot Node3D; rotate by mouse delta with inertia; clamp pitch; lerp back over 0.2 s.
- Cost: negligible.

**G3. HUD easing and timing** `P1`
- What: all HUD motion uses a short ease; no linear fades.
- Timing guide: 0.12 to 0.25 s for prompts and toasts; 0.3 to 0.5 s for panels; ease-out for entrances, ease-in for exits.
- How: Tween with `EASE_OUT` and `TRANS_CUBIC` or `TRANS_QUART`.
- Cost: negligible.

**G4. Context prompts that fade in on proximity** `P1`
- What: "Open" or "Pick up" prompts that appear only when the target is in reach and in view.
- How: an Area3D trigger plus a raycast check; prompt fades with a Tween; the icon matches the device (keyboard or controller glyph).
- Cost: negligible.
- Src: [Godot controller and gamepad docs](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)

**G5. Subtitles with speaker colour and typewriter pacing** `P2`
- What: subtitles that match speech tempo; speaker colour; a line hold time based on length.
- Why: readable subtitles are a key accessibility feature in polished horror.
- How: a Label with `visible_ratio` tweened; hold time = max(2.0, chars / 15) seconds.
- Cost: negligible.

**G6. Menu focus navigation and sound feedback** `P1`
- What: every menu item has a focus state, with a short sound and a small scale or outline.
- How: Control focus neighbours set in the editor; a Tween for a 1.03x scale; UI sounds on the UI bus.
- Cost: negligible.
- Src: [Godot Control focus](https://docs.godotengine.org/en/stable/tutorials/ui/gui_navigation.html)

**G7. Title card and chapter card** `P2`
- What: a black card with a single line of type, a slow fade, a 2 s hold, a fade out.
- How: a CanvasLayer with a Label and a ColorRect; a Tween sequence.
- Cost: negligible.

**G8. End credits as a scroll with ease** `P2`
- What: a scrolling credit list with a slow start and a stop on the final card.
- How: a Control with `position.y` tweened from below the screen; a final hold on a black frame; an option to skip.
- Cost: negligible.

**G9. Inventory grid with clear states** `P2`
- What: slots show held, empty, and selected states with a clean icon set.
- How: GridContainer with a custom theme; TextureRect icons; focus navigation.
- Cost: negligible.

**G10. Health and stress feedback in the world, not the HUD** `P2`
- What: heartbeat through the vignette and audio, not a bar.
- How: stress uniform (C9) and heartbeat audio (I-section).
- Cost: negligible.

**G11. Death and fail screens** `P2`
- What: a short fail beat (2 s), then reload, with the cause shown only in the diary or notes.
- How: a sequence of A1 and A2; no extra UI scene.
- Cost: negligible.

**G12. Hover tooltips and icon scale in 3D** `P3`
- What: a 3D hover highlight on interactable objects.
- How: outline shader on the mesh (inverted hull or fresnel rim) for the targeted item only.
- Cost: low.

---

## H. Animation

**H1. Animation blending with AnimationTree** `P1`
- What: walk, run, crouch, and hide blend smoothly.
- How: AnimationTree with a state machine and blend space; transitions with 0.15 to 0.25 s blend time.
- Cost: negligible.
- Src: [Godot AnimationTree docs](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html)

**H2. Enemy head and eye tracking** `P1`
- What: the enemy's head turns to the player when in view, with a delay.
- Why: a cheap, very readable "it noticed you" cue.
- How: SkeletonModifier3D look-at on the head bone with a lerp of 0.2 to 0.4 s; clamp angles; stop tracking when the player breaks line of sight.
- Cost: negligible.

**H3. Foot IK on uneven ground** `P2`
- What: feet placed on slopes and steps.
- How: TwoBoneIK3D on each leg with a raycast from the ankle; blend in and out with weight.
- Cost: two raycasts and two IK solvers per character. Mob: limit to the player and one enemy.

**H4. Procedural breathing and idle** `P2`
- What: sine-based chest and shoulder sway on idle.
- How: a SkeletonModifier3D or a bone position offset from a sine; amplitude scaled by fear.
- Cost: negligible.

**H5. Root motion for scripted enemy moves** `P2`
- What: lunges and grabs move the body with the animation, not with code guesses.
- How: AnimationTree root motion; use it only for scripted set pieces.
- Cost: negligible.

**H6. Facial animation with blend shapes** `P2`
- What: a few mouth and brow shapes for dialogue and screams.
- How: AnimationPlayer keys on `blend_shapes/*` of a MeshInstance3D; lip sync from audio amplitude (see H7).
- Cost: negligible per face. Mob: keep shapes under 8 per face.

**H7. Lip sync from audio amplitude** `P3`
- What: a mouth open driven by the RMS of the voice bus.
- How: AudioEffectCapture or a precomputed envelope curve stored with the line; map to one blend shape.
- Cost: low. Precomputed envelopes cost nothing at runtime.

**H8. Vertex animation for mass or crowd** `P3`
- What: a baked animation texture for many identical props or creatures.
- Why: avoids skeletons on mobile.
- How: bake per-vertex positions into a texture; read with a vertex shader; PS1 wobble suits it.
- Cost: low.

**H9. Animation stagger and anticipation** `P1`
- What: every enemy action starts with a short anticipation (150 to 300 ms) and a settle.
- Why: the difference between a jolt and a clear telegraph; also fair to the player.
- How: animation keys; audio cues placed on the anticipation frame.
- Cost: none.

---

## I. Audio-visual sync and feedback

**I1. Scare timing: audio first, visual second** `P1`
- What: the sound starts 80 to 150 ms before the visual, so the eye lands after the ear.
- Why: the brain reads an early sound as the threat; the visual confirms it. Lining up a scare on the same frame often reads as a flat cue.
- How: a scare controller that plays audio, then triggers the visual on a Timer; keep the delay as a constant.
- Cost: none.
- Src: [Gamesbeat: Handcrafting Scares with Horror Engineering (Glen Schofield)](https://gamesbeat.com/engineering-scares-with-glen-schofield/)

**I2. Scare spacing and breath room** `P1`
- What: a minimum gap between big scares (for example 40 to 90 s) with a quiet breather.
- Why: repeated scares lose impact; the breather is part of the rhythm.
- How: a tension director that tracks the last big scare time; use the director pattern in godot-genre-horror.
- Cost: none.
- Src: [Gamesbeat: horror engineering article](https://gamesbeat.com/engineering-scares-with-glen-schofield/)

**I3. Silence before a scare** `P1`
- What: a deliberate drop-out of ambience (0.5 to 2 s) before a scare.
- How: duck the ambient bus to -30 dB, then a fast restore on the scare.
- Cost: none.

**I4. Shepard-tone style rising tension** `P2`
- What: an endless rising or falling tone that builds dread under a scene.
- Why: used in Amnesia: The Bunker to build suspense.
- How: a looping pair of sine layers stepped in pitch; mix at low volume; stop on resolution.
- Cost: low audio CPU.
- Src: [Amnesia: The Bunker sound illusion (GamesRadar)](https://gamesradar.com/amnesia-the-bunker-uses-a-sound-illusion-from-scary-movies-and-mario-64-to-quietly-stress-you-out)

**I5. Screen shake and hit-stop for impacts** `P2`
- What: a 40 to 80 ms freeze on heavy hits and a trauma shake (B11).
- Why: makes impacts feel physical. Use sparingly in horror; horror prefers a stillness.
- How: `Engine.time_scale` tween to 0.05 for 2 to 4 frames, not a full pause; or freeze the player camera only.
- Cost: none.
- Src: [Game feel and juice overview (The Secret Sauce of Great Games)](https://www.slashskill.com/game-feel-and-juice-the-complete-guide-to-making-your-game-satisfying/)

**I6. Haptics on controllers** `P2`
- What: rumble on hits, heartbeat, and footsteps on rough ground.
- How: `Input.start_joy_vibration(device, weak, strong, duration)`; stop with `stop_joy_vibration`. Support is uneven, so test per controller family.
- Cost: none.
- Src: [Godot controllers and joysticks docs](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)

**I7. Phone vibration with the permission set** `P2`
- What: short buzz on scares and hits.
- How: `Input.vibrate_handheld(ms)`; on Android the VIBRATE permission must be set in the export preset before export. Skip on browsers that do not support it.
- Cost: none.
- Src: [Godot controllers and joysticks docs (vibrate_handheld section)](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)

**I8. Audio ducking for scares and dialogue** `P1`
- What: music and ambience duck by 6 to 12 dB under dialogue and the scare sting.
- How: a bus sidechain or a manual tween on bus volume with `AudioServer.set_bus_volume_db`.
- Cost: none.

**I9. Monster audio as a detection signal** `P1`
- What: an enemy's nearby sounds (scrapes, breathing) rise as it gets closer or notices the player.
- Why: Alien: Isolation made its creature readable through sound networks, and the stealth and threat parameters track awareness.
- How: distance and awareness drive a volume and filter (low-pass) on the enemy voice bus.
- Cost: low.
- Src: [Building Fear in Alien: Isolation (GDC Vault)](https://gdcvault.com/play/1021852/Building-Fear-in-Alien), [Creative Assembly sound and AI coverage (MCV/Develop)](https://mcvuk.com/development-news/the-music-of-alien-isolation/)

**I10. Flicker-to-audio sync** `P2`
- What: light flicker and a buzz or click share one event source.
- How: one event triggers both the light Tween and the AudioStreamPlayer3D.
- Cost: none.

---

## J. Performance tricks that keep quality

**J1. MultiMesh chunking** `P1`
- What: split large MultiMeshes into spatial chunks, each its own MultiMeshInstance3D.
- Why: frustum and occlusion culling work per node, not per instance; LOD is chosen once per MultiMesh.
- How: a chunk size of 8 to 16 m per node; rebuild on load.
- Cost: PC and Mob: a clear saving on many props.
- Src: [Optimizing 3D performance (4.x docs)](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

**J2. Mesh LOD on import** `P1`
- What: generate LOD meshes for props and far walls.
- How: import setting for LOD generation; tune Threshold Pixels; simpler material on the far LOD.
- Cost: saves triangles on both targets.
- Src: [Mesh level of detail (LOD)](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html)

**J3. Visibility ranges as a cheap LOD and impostor switch** `P1`
- What: switch a detailed mesh to a Sprite3D or simple mesh past a distance.
- How: `visibility_range_begin` and `visibility_range_end` on each LOD node, with a margin; the docs show the Sprite3D impostor pattern.
- Cost: low. Fading transparency has a cost; a dither fade (E7) is cheaper.
- Src: [Visibility ranges](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html)

**J4. Impostors for distant set dressing** `P2`
- What: pre-rendered views of a prop from several angles, swapped in at distance.
- How: render a prop to a texture atlas from 8 angles in the editor; a billboard shader picks the nearest view.
- Cost: saves triangles and draw calls on Mob.
- Src: [Optimizing 3D performance (impostor section)](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

**J5. Occlusion culling with occluders** `P1`
- What: occluder nodes placed on big walls and floors so hidden rooms do not draw.
- Why: the best way to keep a house-sized interior cheap.
- How: OccluderInstance3D with a box or polygon occluder; test with the debug view.
- Cost: PC: occlusion build cost in the editor. Mob: test; occlusion has CPU cost, so profile.
- Src: [Optimizing 3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

**J6. Texture atlases and material reuse** `P1`
- What: one atlas per room set; a shared material for props.
- Why: fewer material switches and draw calls.
- How: atlas in the editor; per-instance uniforms (`instance_uniform`) for colour and wear.
- Cost: saves on both.

**J7. Shader warm-up during loading (Compatibility)** `P1`
- What: render every material, shader, and particle system once during a loading screen.
- Why: Compatibility has no pipeline precompile; the first draw of each shader stutters.
- How: a warm-up scene that places a hidden instance of each material in the view frustum for one frame; wait for two frames before fade-in (A2).
- Cost: loading time only.
- Src: [Reducing stutter from shader (pipeline) compilations](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html), [Forum: particle shader compilation lag on web (Compatibility)](https://forum.godotengine.org/t/handling-particle-shader-compilation-lag-in-godot-4-web-compatibility-renderer/36170)

**J8. Threaded loading and chunked instancing** `P1`
- What: heavy scenes load in threads; instancing is spread across frames.
- How: see A3; a budget of 2 ms per frame for instance work.
- Cost: saves main-thread spikes on Mob.

**J9. Object pooling for effects and decals** `P1`
- What: reuse blood decals, sparks, and footstep dust.
- How: a pool array; `visible = false` instead of free; cap the pool size.
- Cost: removes allocation spikes on both.

**J10. Frame pacing and physics tick** `P2`
- What: a stable frame time over peak FPS.
- How: `Engine.max_fps` set for Android (30 or 60); physics tick at 60 Hz; keep the heavy work on alternate frames with a counter.
- Cost: none; improves smoothness.

**J11. Profiling by renderer on device** `P1`
- What: measure on the target device, not the editor.
- How: the Godot profiler on device via remote debug; watch draw calls, shader compiles, and CPU time per frame.
- Cost: none.
- Src: [Mobile optimization notes (slicker.me, secondary)](https://slicker.me/godot/mobile-optimization.html)

---

## K. Accessibility and options that polished games ship

**K1. Camera shake slider** `P1`
- What: shake intensity from 0 to 100 percent.
- Why: Xbox guideline 117 asks for an off option for camera shake, bob, and blur.
- How: a settings singleton multiplies trauma (B11) and head bob (B7).
- Cost: none.
- Src: [Xbox Accessibility Guideline 117](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117)

**K2. Head bob toggle and FOV slider** `P1`
- What: head bob on or off; FOV from 60 to 90 degrees.
- Why: standard in polished first-person; the PS1 look needs a wide FOV option.
- How: exposed in settings; clamp the range to the PSX look.
- Cost: none.

**K3. Motion blur and afterimage toggle** `P1`
- What: off by default on Android; optional on PC.
- Cost: none.

**K4. Photosensitivity: flash-rate limit** `P1`
- What: limit flashes (lightning, strobes, glitch cuts) to a safe rate. The general guidance is no more than 3 flashes per second in any one-second window.
- How: a global flash limiter that caps brightness changes; a setting to reduce or turn off lightning and VHS glitch.
- Cost: none.
- Src: Xbox Accessibility Guideline 118 (photosensitivity), listed in the [Xbox Accessibility Guidelines index](https://learn.microsoft.com/en-us/gaming/accessibility/guidelines). The 118 page itself was not opened this session.

**K5. Subtitle size, background, and speaker labels** `P1`
- What: subtitle scale 75 to 150 percent; a solid or semi-transparent background; a speaker name.
- Why: needed for a story-led horror game with voice work.
- How: Label theme overrides; a settings slider.
- Cost: none.

**K6. Sound cue captions** `P2`
- What: on-screen text for key sounds (footsteps in a room, a door, a monster close by).
- Why: deaf and hard-of-hearing players lose the main horror channel if sound is the only cue.
- How: a caption layer triggered from the same events as the audio.
- Cost: none.

**K7. Difficulty and scare intensity options** `P2`
- What: scare frequency and intensity options, and a "no jump scares" mode.
- How: a scare budget multiplier in the director (I2).
- Cost: none.

**K8. Remappable input and controller glyphs** `P1`
- What: rebind controls; show controller or keyboard icons based on the last device used.
- How: InputMap at runtime; a glyph set per device family.
- Cost: none.

**K9. Hold versus toggle crouch and sprint** `P1`
- What: a setting for each.
- Why: essential for players with motor limits.
- Cost: none.

**K10. Brightness and gamma calibration** `P2`
- What: a test image and a gamma slider, important because PS1 looks are dark.
- How: a gamma or exposure uniform in the post shader; a calibration screen with a shadow-detail pattern.
- Cost: negligible.

**K11. Haptics and vibration slider** `P2`
- What: separate sliders for controller rumble and phone vibration.
- Src: [Controllers docs (advises an in-game vibration slider)](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)

**K12. Cinematic skip and hold-to-skip confirm** `P2`
- What: skip for any cutscene, with a confirm when a plot beat would be lost.
- Cost: none.

---

## Reference games for an AI reviewer

Use these as "show this, match this" references. Search each title with the words in the "Watch for" column to find gameplay videos. I did not verify specific video URLs this session, so confirm the video before sharing it with the reviewer.

1. **Alien: Isolation** (Creative Assembly, 2014)
   - Why: best-in-class horror AI feedback, sound networks, and a camera that stays close to the player with a restrained shake.
   - Watch for: the motion tracker blip cadence, the pause before the creature reacts, the way the sound of a locker or vent cues an approach, how the view tightens when the creature is near. Search "Alien Isolation gameplay hide locker" and "Alien Isolation tracker sound".
   - Source: [Building Fear in Alien: Isolation (GDC Vault)](https://gdcvault.com/play/1021852/Building-Fear-in-Alien)

2. **Resident Evil 7: Biohazard** (Capcom, 2017)
   - Why: first-person survival-horror camera, interaction camera moves, and a lighting and grain style close to a realistic horror look. Good for a camera and interaction reference.
   - Watch for: how the camera moves when the player inspects or picks up items, how the flashlight reads in dark rooms, how the scene cuts between rooms, and how the screen reacts when hit. Search "Resident Evil 7 gameplay first person inspect item" and the GDC 2017 session by Koshi Nakanishi and Peter Fabiano on taking the series forward.
   - Source: [GDC 2017 session coverage (GDC)](https://gdconf.com/news/gdc-2017-see-capcom-took-resident-evil-7-forward-looking-back)

3. **Amnesia: The Bunker** (Frictional Games, 2023)
   - Why: a light-versus-noise resource loop, sound that tracks a hidden monster, and a fog and dark-zone look. The closest match to the flashlight and audio design goals here.
   - Watch for: how the flashlight and winding sound create risk, how the monster's crawl sound tells the player its position, how ambience drops out before a threat. Search "Amnesia The Bunker gameplay winding torch" and "Amnesia The Bunker sound".
   - Source: [Amnesia: The Bunker review coverage (GamesRadar)](https://gamesradar.com/amnesia-the-bunker-uses-a-sound-illusion-from-scary-movies-and-mario-64-to-quietly-stress-you-out)

4. **Mouthwashing** (Wrong Organ, 2024)
   - Why: a PS1-style low-fi 3D look with a desaturated palette, a close match for the post stack in section C and the transitions in section A. Secondary-source note: the look is described as drawing on original PlayStation games and built in Unity.
   - Watch for: the vertex wobble on moving characters and props, the dithering and palette limits in dark scenes, how lighting stays flat and readable, the transitions between rooms and time jumps. Search "Mouthwashing gameplay PS1 look" and "Mouthwashing ending transitions".
   - Source: [Mouthwashing PS1 horror analysis (Foro3D, secondary)](https://foro3d.com/en/2026/mayo/mouthwashing-como-el-terror-ps1-en-unity-redefine-la-baja-fidelidad.html)

---

## Source status and caveats

- Verified this session (appeared in search results or official docs pages returned by search): Godot renderer support tables (volumetric fog, LightmapGI, pipeline compilation, controllers and vibration, visibility ranges, optimization guide), godotshaders.com listings (PS1, dither, psx, transitions), the MenacingMecha PSX demo, GDC Vault listings for "Building Fear in Alien", the GDC 2017 Resident Evil 7 coverage, Xbox Accessibility Guideline 117, and the Amnesia: The Bunker and Mouthwashing coverage.
- Not verified this session: the Game Accessibility Guidelines site (search did not surface its pages), Granny and Faith: Fears to Fathom (no source returned), Signalis and Iron Lung developer details (no developer postmortems found), any r/PSX, r/godot, r/gamedev, r/IndieDev, or r/horrorgaming thread. The Reddit links that were returned were listing or aggregator pages, so no specific thread is cited here.
- Items marked as general practice (for example the scare timing values, the 3 flashes per second guideline, and the exact Godot 4.7 API names for affine and glow support) should be checked against the 4.7 docs and the target device before implementation.
- Renderer-dependent claims disagree across sources (GPU particles and LightmapGI under Compatibility). Treat them as "test on the Android device" items, not facts.
- Some sources are third-party blogs and forums (for example slicker.me and a 2026 strayspark article that was not used because it could not be checked). They are marked as secondary where cited.
