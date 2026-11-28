# 01 - Mobile GPU/CPU rendering performance (Godot 4.7.2, Android)

Target: 30-60 fps on 4 GB phones (Helio G81 / Mali-G52 MC2, Snapdragon 680 / Adreno 610). Read-only review, 27 Nov 2026.
Web search failed during this pass; engine facts below come from the 4.7 docs cited in `docs/research/MOBILE_PERF.md`
(optimizing_3d_performance, renderers) plus prior knowledge. Items marked (verify) need a check on a device or in the docs.

## 1. Current state

**Renderer.** `project.godot`: desktop uses Forward+ (D3D12 on Windows); `renderer/rendering_method.mobile="gl_compatibility"`.
Phones run GLES3 Compatibility. Its main limits: no automatic instancing, no SSAO/SSR/SSIL/volumetric fog, no Decal
nodes, lights are per object (forward), and shadowed lights draw extra passes. Compatibility can draw LightmapGI and glow
(4.3+). Baking needs the Forward+/Mobile editor (verify).

**Measured (git log):**
- `9e1c9bb4`: phone path porch 404 -> 308 draws, 137k -> 51k tris; captive house 126k -> 43k tris.
- `5b119f77`: in a 2-core Compatibility simulation, scripts ~1.6 ms and physics 0.4 ms. The GPU is the limit, and lights are
  ~70 % of the GPU frame. Halving the 3D resolution saved 0 %. 35 omni lights in the living room; 32-34 lit -> 5.
- `6afb3b1c`: 54-55 fps at the porch in rain, indoors and in the captive house, Medium, 1600x720, 2 pinned cores (PC GPU, not a Mali).
- `534dfe1b`: captive glass 84 transparent draws -> 6. `docs/PERF_BASELINE.md` (older): Compatibility peaks of 1,068 draws,
  695 in the captive house, station logs up to 7.6k draws, 253.9 MB VRAM.
- None of these numbers come from a Mali-G52 or Adreno 610. All of them are PC or emulator figures.

**Systems in place:**
- `scripts/systems/graphics_settings.gd`. Presets Low..Ultra (`PRESET_VALUES`); a budget phone starts on Medium (`phone_preset()` -> [1,2,2]).
  It sets MSAA 0/2x/4x by `aa`, `screen_space_aa` off, and anisotropy by tier. The shadow atlas is 512-2048 on phones.
  `mesh_lod_threshold` is [4,2,1,0.5]. `apply_scale()` sets bilinear 3D scaling (nearest on PSX Low).
  `mobile_light_budget()` turns off every shadow except the torch on High+ and disables sky reflections. Brightness is a full-screen
  `hint_screen_texture` canvas pass (around line 451), hidden when brightness is 1.0.
- `scripts/systems/light_budget.gd`. On phones, 4 times a second it lights only the N best omni/spot lights (`BUDGETS [4,5,6,6]`) and sets
  the rest to `light_cull_mask=0`. It casts one ray per candidate. Lights within 3 m, the torch and vehicles are exempt.
- `scripts/systems/dynamic_resolution.gd`. A governor that changes only `scaling_3d_scale`. Target 40 fps on budget phones and 50
  on others, a floor of 0.65x, and a "heat" level from an fps proxy only (not the OS thermal state).
- `scripts/systems/static_geometry_batcher.gd`. Merges static meshes by material into 8 m / 40 m cells (this replaces auto-instancing).
- `scripts/systems/occluder_builder.gd`. Occlusion culling is PC only: it crashed with a SIGSEGV on the Android GL thread
  (MuMu / POCO C75). `project.godot` also sets `use_occlusion_culling.mobile=false`.
- `scripts/systems/atmosphere.gd`. AgX tonemap on every tier. Glow on phones from High (tier >= 2). SSAO on phones from Ultra, which
  Compatibility ignores. Volumetric fog is Forward+ only. Phones use mist cards and height fog.
- `scripts/systems/lightmap_setup.gd`. LightmapGI is enabled only when the renderer is `forward_plus` and the tier is >= 2. Both
  `assets/lightmaps/*.lmbake` are **385-byte empty placeholders**, so no project has baked light anywhere.
- `scripts/fx/shader_warmup.gd`. Precompiles 110 materials on phones (160 on PC).
- `scripts/systems/perf_monitor.gd`. A debug F1 overlay plus `[Perf]` / `[SPIKE]` logs (draws, prims, VRAM, lights). Release phone builds
  get a three-finger fps overlay (`scripts/ui/fps_overlay.gd`).
- `project.godot` limits: `max_renderable_lights.mobile=64`, `max_lights_per_object.mobile=8`, reflections 2. Jolt runs 8 solver
  iterations and 4 substeps at the default 60 Hz tick.
- Content: 74 `GPUParticles3D` and 21 `CPUParticles3D` references in scripts/scenes, 11 MultiMesh users (the forest has tinted instances),
  `visibility_range_end` in 8 files, and 32 project shaders (two use `discard`: forest_ground, ground_hole).

## 2. Risks before launch (highest first)

1. **No real Mali/Adreno measurement.** Every figure is from a PC GPU or an emulator. A PC GPU has no tile memory or bandwidth limits.
   A Mali-G52 MC2 has roughly 1/15 of the fill rate and bandwidth of a desktop GPU. The "54 fps" figure may be 20-30 fps on the target.
2. **Lighting is all dynamic per-pixel forward lighting on phones.** The design depends on ~40 lamps per room, and the budget clamps that to
   4-6 by cull mask. Lamps pop as the budget re-ranks them every 0.25 s (visible in a horror game). Each lit light still costs a
   full shading pass on every mesh it touches. Up to 8 per object with exemptions is too many for a Mali-G52.
3. **Empty lightmaps.** Baked GI is the single biggest mobile-quality lever (AAA-mobile horror relies on baked light plus a torch). The
   project ships none, and the code path refuses Compatibility.
4. **Thermal throttling.** A 30-minute session on a Helio G81 normally loses 20-40 % of clock speed (typical SoC behaviour). The governor's
   heat signal is an fps proxy only. Its floor is 0.65x scale, and that does not help when lights, not pixels, are the bottleneck.
   Risk: oscillation (scale down -> no gain -> cap 30) and 60 fps targets that drain battery and heat the phone.
5. **The 60 fps default on phones** (`fps_cap` default index 1 on mobile). Uneven 40-55 fps under vsync paces badly (jitter between
   16.6 ms and 33 ms frames). A locked 30 or 40 (on 120 Hz screens) feels smoother and runs cooler.
6. **Full-screen passes on a tile GPU.** The brightness pass reads `hint_screen_texture`, which forces a framebuffer resolve and copy each
   frame when brightness != 1.0. That adds glow on High, MSAA 2x on High (`aa=1`), and the PSX post shader if enabled. Each resolve costs
   bandwidth that the Mali-G52 lacks.
7. **Draw calls are still 300-700**, and station logs went past 1k. Compatibility on GLES3 Mali drivers is CPU-bound around 300-500 draws
   on an A55-class core (forum figures, verify). The Helio G81 has only 2 big A75 cores.
8. **Occlusion culling is off on phones** because of the crash. The house relies on frustum culling and cell batches only. Rooms behind
   walls are still drawn when they are in the frustum.
9. **Shader compile hitches.** Compatibility has no ubershader fallback, so any material outside the 110 warmed ones compiles on first
   sight (Mali compiles take 50-300 ms). The older baseline showed 4-10 s warm-up hitches and duplicate warm-ups.
10. **Overdraw.** Rain sheets, mist cards, 74 GPUParticles users, glass and `discard` shaders on the forest floor. `discard` on a large
    ground plane defeats early-Z/HSR on Mali/Adreno.
11. **Settings that may not exist.** `rendering/driver/depth_buffer/*` (depth_fallback, depth_texture, resolve_effects, use_24_bit_depth)
    in `project.godot` are not names I can confirm for 4.7. Commit `5b119f77` already found phone limits using names Godot does not
    read (verify each in the 4.7 ProjectSettings reference).
12. **Drift between budgets.** `light_budget.gd` uses [4,5,6,6], the header of commit `5b119f77` says 3/5/7/9, `perf_monitor.gd` uses
    `LIGHT_BUDGET=4`, and it flags draws > 80 as RED (always RED). The tooling misreports the state.

## 3. Prioritized fixes

| # | File | Change | Expected gain | Effort |
|---|------|--------|---------------|--------|
| 1 | new `docs/perf/device_matrix.md` + `perf_monitor.gd` | Run a 10-minute scripted route on a real Helio G81 phone and a real SD680 phone. Log p50/p95/p99 frame ms, draws, and the battery temperature (Android `BatteryManager` via JNI, or `adb shell dumpsys battery`). Use Android GPU Inspector / Arm Performance Studio for a GPU frame capture. | Real targets. Every later choice depends on it | M |
| 2 | `lightmap_setup.gd`, `assets/lightmaps/` | Bake real lightmaps for the house and the captive house (static lamps set to `BAKE_STATIC`, the torch and switchable lamps `BAKE_DYNAMIC`). Allow LightmapGI on `gl_compatibility` too (on all tiers). On phones, have the light budget skip lamps whose light is baked. Check the lightmap texture size (≤ 2048, ETC2). | The GPU frame is ~70 % lights, so cutting 5 dynamic lamps to 1-2 could halve GPU time and improve looks | L |
| 3 | `light_budget.gd` | Fade the energy over 0.3 s instead of switching `cull_mask` instantly (no pop). Lower phone budgets to [2,3,4,4]. Drop the "< 3 m exempt" rule beyond the budget. Use 8 Hz scoring while sprinting. Lower `max_lights_per_object.mobile` to 4. | No visible lamp popping, and 20-40 % less light shading on Low/Medium | S |
| 4 | `graphics_settings.gd` (`fps_cap`, `PRESET_VALUES`) | Phone default cap: 30 on tier 0, 40 on tier 1-2 if the display supports 120 Hz, otherwise 30. Offer 60 as an opt-in. Put `aa=0` (no MSAA) on every phone preset. | Even pacing, ~30 % less heat and power, and saved MSAA resolve bandwidth | S |
| 5 | `dynamic_resolution.gd` | Feed real thermal data: `OS.get_thermal_state()` if 4.7 exposes it (verify), otherwise Android `PowerManager.getThermalHeadroom()` through a small plugin. At headroom < 0.3, step the cap down and the light budget down before you lower the scale. Lower the floor to 0.55 on tier 0. Add 2 s of hysteresis. | Stable fps after 20+ minutes, no oscillation | M |
| 6 | `graphics_settings.gd` (brightness pass) | Apply brightness through `Environment.adjustment_brightness` (or tonemap exposure) instead of a `hint_screen_texture` canvas pass. | Removes a full-screen copy and resolve on every frame (~1-3 ms on a Mali-G52, estimate) | S |
| 7 | `atmosphere.gd` | On phones, glow only on Ultra, at a lower level count (levels 2-3). Don't set SSAO when Compatibility is active (no effect, clearer intent). | Fewer full-screen blur passes on High | S |
| 8 | `occluder_builder.gd` | Reproduce the GL-thread SIGSEGV on 4.7.2 with a minimal occluder. If it is fixed upstream, re-enable it for the house only. Otherwise, add **room portals by script**: hide each room's batch root (`visible=false`) when the player is in a room that cannot see it (a door-state graph). | Indoor draws ~300 -> ~120-150 | M |
| 9 | `static_geometry_batcher.gd`, `abandoned_house.gd`, `station_opening.gd` | Batch the captive house and the station too. Cache duplicated materials (`m.duplicate()` per surface). Convert repeated clutter to MultiMesh. Write the batches at import/bake time rather than at runtime (the older baseline: 8-18 s batching). | Draws < 250 everywhere and faster loads | M |
| 10 | `shader_warmup.gd` | Deduplicate by shader + feature signature instead of by material instance. Warm the materials of the *next* area while loading. Log first-sight compiles on phones as `[SPIKE]` with the material name. | No mid-play hitches > 50 ms | S |
| 11 | particle scripts (`weather.gd`, `rain_fx.gd`, `more_particles.gd`, ...) | On phones: cap the amounts by tier, use CPUParticles for small bursts (GLES3 GPU particles use transform feedback, which is slow on older Mali drivers, verify), shorten lifetimes, and use one rain sheet. | Less overdraw and fewer driver stalls | S |
| 12 | `assets/shaders/forest_ground.gdshader`, `ground_hole.gdshader` | Replace `discard` on large surfaces with geometry or alpha-scissor-only small cards. | Early-Z is kept on the largest surface | S |
| 13 | `project.godot` | Check each `rendering/driver/depth_buffer/*` key against the 4.7 docs and remove the ones Godot does not read. Consider a 30 Hz physics tick + `physics/common/physics_interpolation=true` on phones, and Jolt 4 solver iterations. | ~0.2-0.5 ms CPU, and correct config | S |
| 14 | `perf_monitor.gd` | Align `LIGHT_BUDGET` with `light_budget.gd` (read it from there). RED threshold for draws ≥ 300 on phones. Add p95/p99 frame time. | Tooling that tells the truth | S |
| 15 | evaluation only | Try the Mobile (Vulkan) renderer on the two target phones: Vulkan on a Mali-G52 / Adreno 610 is mature in 2025+ drivers. Godot's Android frame pacing (Swappy) and pipeline caching apply only to Vulkan (verify). Keep Compatibility as the default unless the Mobile renderer wins on both phones. | Possibly lower CPU per draw and better pacing | M |

Recommended order: 1 -> 4 -> 3 -> 6 -> 14 (one sprint, all S), then 2, 5, 8, 9, then the rest.

## 4. Preventive measures

- **Budgets in code, checked in CI.** For the phone path at fixed harness points (porch, living room, cellar, captive house, station):
  ≤ 250 draws, ≤ 80k triangles, ≤ 4 dynamic lights lit per view, 0 shadowed lights except the torch, ≤ 200 MB VRAM. Extend the existing
  `mobperf` harness mode to fail the run when a budget is exceeded (`RenderingServer.get_rendering_info`).
- **Measure on real phones every week.** Keep one Helio G81 phone and one SD680 phone as the reference. Record p95 frame ms and the
  temperature after 15 minutes. Emulator and PC numbers are for direction only, never for sign-off.
- **The scene authoring rule.** Every new light declares its bake mode. Every prop gets a `visibility_range_end` plus fade. No new
  `hint_screen_texture` / `hint_depth_texture` shader on the phone path without a profile. Transparent and `discard` materials need a review.
- **Warm-up coverage.** The harness logs any material compiled after the loading screen. The list must stay empty.
- **Thermal soak test** before each release: 30 minutes of play, then fps must be ≥ 90 % of the fps after 5 minutes, and nothing over the
  cap the governor chose.
- **Re-read the engine notes on each Godot patch** (4.7.x): Compatibility occlusion, lightmaps and GPU-particle fixes can make fixes 8, 11
  and 15 easy.
