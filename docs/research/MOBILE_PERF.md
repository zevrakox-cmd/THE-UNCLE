# THE UNCLE: Mobile performance and APK size research

Scope: Godot 4.7.2, Android on GL Compatibility, APK about 415 MB, PC pack about 370 MB.
Project state skimmed from `export_presets.cfg` (preset.0 Android AAB, preset.2 Android Review APK with `compress_native_libraries=false`), `project.godot` (`forward_plus` on desktop, `gl_compatibility` for mobile), and the summary tables in `docs/PERF_BASELINE.md` and `docs/GRAPHICS_PERF_REPORT.md`. Those reports show peak draw calls around 1,068 on Compatibility before the batching pass, and about 695 to 281 draws in the captive house after it. Compatibility VRAM was 253.9 to 236.6 MB at medium.

## 1. Compatibility renderer: frame cost levers

- **Draw calls.** Automatic instancing is Forward+ only, not Mobile or Compatibility. The static batcher and MultiMesh are therefore the main draw-call tools on Android. MultiMesh suits many identical objects. Official docs: "This is only implemented in the Forward+ renderer, not Mobile or Compatibility." [optimizing_3d_performance](https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html)
- **Lights.** Compatibility allows 8 OmniLights and 8 SpotLights per mesh (adjustable). Shadowed lights use a multi-pass approach with less accurate blending. Directional lights cap at 8 in every renderer. Reflection probes: 2 per mesh. [renderers](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html) Practical rule: keep shadowed lights to 1 or 2 per room on Android, and set non-shadow fills to Static bake mode where possible (inferred).
- **Shadows.** Dynamic shadows are the most expensive light cost. Set `light_bake_mode` to Static for lamps that do not move, and keep the sun shadow on outdoor scenes only (the project already does this on PC, per the graphics report).
- **Overdraw and transparency.** Depth prepass is on by default in Forward+ and Compatibility, so hidden geometry costs less shading. Transparent objects cannot be sorted by material, so keep glass, rain sheets, and fog cards few and small. Split partly transparent meshes into separate surfaces. [optimizing_3d_performance](https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html)
- **MSAA.** 3D MSAA is supported in Compatibility. 2D MSAA is not. MSAA costs bandwidth on mobile GPUs, so FXAA-style or no AA is usually the better trade (inferred).
- **Resolution scale.** Compatibility uses bilinear 3D scaling; FSR 1 is Forward+ only and mipmap bias is not available (search snippet of the resolution-scaling docs, not fetched). Set `rendering/scaling_3d/mode` to bilinear and `scaling_3d_scale` below 1.0 on Android. Expect a large GPU gain at 0.6 to 0.75 scale (inferred).
- **Shader cost.** The PS1 vertex-snap and fragment shaders are cheap, but the shader rain and any screen-read effects cost fill-rate. Keep screen-read shaders off on Android.
- **Frame pacing.** Cap with `Engine.max_fps` and set VSync off or to adaptive on Android (inferred names; verify in project settings). A stable 30 fps often feels better than a jumpy 40 to 60.
- **Physics tick.** Lower `physics/common/physics_ticks_per_second` only if the game logic tolerates it. Test on device (inferred).
- **Numbers.** Godot's own docs give no frame-time budget for Compatibility. Forum and blog figures put a safe target at under 100 to 500 draw calls on mid-range Android (unverified; the sources disagree). Measure on device with Android GPU Inspector and `RenderingServer.get_rendering_info(RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)`.

## 2. APK size

- **Play limits (read, current Google Play help page).** Base module 500 MB; feature module 500 MB; individual asset pack 1.5 GB; install-time total 4 GB; on-demand plus fast-follow 30 GB cumulative. Limits apply to compressed download size. Legacy APK uploads are capped at 100 MB, so the 415 MB APK is a sideload or PC-review build, not a Play upload. Apps over 200 MB get a non-blocking mobile-data warning. [Play size limits](https://support.google.com/googleplay/android-developer/answer/9859372)
  - Note: an earlier search result said 200 MB for the base module. The fetched page says 500 MB. Use 500 MB and recheck the Play Console.
- **Texture formats.** ETC2 is supported by nearly all Android devices (>95%) and is the default. ASTC reaches >80% and gives better quality per byte. Google's delivery model serves one format per device when the AAB is split by texture format (`#tcf_astc` directories, `bundle.texture.enableSplit`). [texture-compression](https://developer.android.com/guide/playcore/asset-delivery/texture-compression) Godot's exporter does not expose per-format AAB splitting that I could verify, so the practical step is to keep ETC2 only and check whether an ASTC option lowers size on your build (inferred from docs and forum anecdote; one Unity case showed ASTC increasing APK size).
- **Architectures.** Dropping 32-bit ARM (`armeabi-v7a`) roughly halves native library size, per Godot forum and export-doc guidance (search snippet). Play requires 64-bit native code (inferred from the Play 64-bit policy; verify). Keep `arm64-v8a` only. Keep `compress_native_libraries=true` on the AAB preset.
- **Engine size.** Custom export templates with unused modules disabled are the big engine-side lever. One forum user reported about 30 MB down to 7 MB (anecdote, not fetched). Fetching the official "Optimizing a build for size" page returned 404.
- **Audio.** Ogg Vorbis 128 kb/s stereo is about 16 KB per second of audio; 96 kb/s is about 12 KB per second (Godot 4.7 import docs, search snippet). Mono for voices halves size. Voices above 11 kHz rarely help. Use WAV only for very short repeated SFX. Music can be 96 kb/s mono.
- **Textures.** Use mipmaps for world textures, a per-texture max size of 1024 for props and 512 for small details, and VRAM compression on import. Textures are usually the largest size driver; check the import panel for `compress/mode` and `mipmaps/generate`.
- **Meshes and exclusions.** Merge static props at build time rather than shipping duplicates. `export_presets.cfg` already excludes source folders; confirm `assets/characters/source_art/`, `tools/`, `debug_tools/` and `evidence/` stay excluded.

## 3. PS1-style cost cuts

- Render at low internal resolution and upscale with a nearest or bilinear filter. This is the cheapest look-correct trade for PS1 style (inferred).
- Nearest filtering and no anisotropic filtering on world textures. Anisotropy costs fill-rate on mobile.
- Vertex lighting or baked lighting instead of per-pixel lights on props. Baked lighting is recommended on mobile in the Godot docs (`optimizing_3d_performance`).
- Fog to cut draw distance. Visibility ranges on props (the project already uses `visibility_range_end`) shrink draws.
- Keep PS1 vertex snapping; it costs little.

## 4. Recommended plan for THE UNCLE

Ordered by impact over effort. Gains are inferred unless noted.

1. **Measure on a real mid-range phone first.** Expected gain: none directly, but it fixes the target. Use Android GPU Inspector and a draw-count overlay. Risk: none.
2. **Set `rendering/scaling_3d/scale` to 0.67 on Android only** (bilinear). Gain: about 20 to 40% GPU time (inferred). Set in `graphics_settings.gd` behind an `OS.has_feature("mobile")` check. Risk: softer image; PS1 style often tolerates it.
3. **Enable a frame cap (`Engine.max_fps = 30`) on Android** and check the physics tick. Gain: stable pacing and lower heat. Risk: players may want 60; offer a setting.
4. **Drop 32-bit ARM from the Android presets.** Keep `arm64-v8a` only. Gain: about half the native library size (documented as halving; verify). Risk: none on current phones. Edit `export_presets.cfg` architecture options for presets 0 and 2.
5. **Audit textures on the Android import path.** Set mipmaps on, max size 1024 for props, 512 for small details, and ETC2 compression. Gain: likely the largest APK saving; magnitude unmeasured. Risk: visible blur if the max is too low; check hero props.
6. **Convert music and long ambience to Ogg Vorbis 96 kb/s mono where stereo is not needed.** Convert SFX under 1 s to WAV or keep Ogg with `loop` settings. Gain: tens of MB (inferred from the bitrate numbers above). Risk: quality loss in horror music; test the audio on device.
7. **Mono voices and 22 kHz max sample rate.** Gain: about 50% on voice files (docs for mono; sample-rate saving inferred). Risk: lower voice fidelity; check Urdu VO especially.
8. **Cut shadowed lights on Android to 1 or 2 per room, and bake the rest.** Gain: large GPU saving in lit rooms (inferred). Risk: lighting looks flatter; test the two houses.
9. **Set static lamps to `light_bake_mode = Static` on mobile** and keep dynamic only for the torch and switches. Gain: removes per-frame shadow work. Risk: none beyond lighting changes.
10. **Tighten `visibility_range_end` on props and the outer static batch on Android.** Gain: fewer draws in the house at distance. Risk: pop-in; use a short fade.
11. **Move the second house and captive chapter into fast-follow packs** if the base AAB approaches 200 MB (Play warning threshold). Gain: smaller install. Risk: a download step mid-game; plan a loading screen. Use the Play Asset Delivery API.
12. **Build a custom Android export template** with unused modules disabled (scons `module_*_enabled=no`, `optimize=size`) once the feature set is frozen. Gain: reported 10s of MB (anecdote). Risk: a long build chain and a maintenance cost on every Godot patch. Do this last.
13. **Check MSAA is off on Android** and FXAA or no AA is used. Gain: bandwidth saving (inferred). Risk: jaggies on thin props; PS1 style hides this.
14. **Re-test the Mobile (Vulkan) renderer on a sample set of devices.** Gain: possible better batching and lights per mesh (256 per view vs 8 per mesh). Risk: higher, unknown device support; Google and Meta are pushing Vulkan, but Godot's docs still recommend Compatibility for older Android. Keep Compatibility as the default until proven.
15. **Add a debug overlay** showing draw calls, VRAM, and frame time per build, and log them with the `[Perf]` line already used on PC. Gain: no direct gain; faster future tuning. Risk: none.

## Sources

Read (full page fetched):
- https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html
- https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html
- https://developer.android.com/guide/playcore/asset-delivery/texture-compression
- https://support.google.com/googleplay/android-developer/answer/9859372
- https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html (read; no size details)

Search snippets only (not fetched):
- https://forum.godotengine.org/t/the-effect-of-etc2-atsc-compression/87984
- https://forum.godotengine.org/t/game-size-too-big-compared-to-apk/39416
- https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/importing_audio_samples.html
- https://docs.godotengine.org/en/4.6/tutorials/3d/resolution_scaling.html
- https://forum.godotengine.org/t/quest-3-standalone-forward-mobile-or-compatibility-for-a-3d-vr-project-in-godot-4-6/136328

Failed (404): optimizing-for-size and multiple_resolutions pages on docs.godotengine.org, and w4games.com article.

Local files skimmed: `export_presets.cfg`, `project.godot`, `docs/PERF_BASELINE.md`, `docs/GRAPHICS_PERF_REPORT.md`. PERF_AUDIT.md was not read.
