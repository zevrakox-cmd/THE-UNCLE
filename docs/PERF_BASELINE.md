# THE UNCLE — Graphics & Performance Baseline

Measured before any optimization or visual edits on **2026-11-15** via `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout 240 --args looks2 <tier>` (plus `--method gl_compatibility` for phone emulation on PC).

## Test Hardware & Renderers
- **Engine**: Godot `v4.7.2.stable.official.ed1daf0bf`
- **GPU**: `AMD Radeon RX 560 Series`
- **PC Renderer**: `D3D12 12_0 - Forward+` (`looks_low`, `looks_medium`, `looks_high`, `looks_ultra`)
- **Mobile Renderer Check**: `OpenGL 3.3.0 Core Profile - Compatibility` (`looks_compat` at `medium` preset)

> **Sampling cadence note**: `[PerfMonitor]` emits `[Perf]` + `[RenderCost]` every 60 frames (~1 s), whereas `looks2` teleports across adjacent shots (`03_station`–`07_living`, `08_captive_yard`–`09_captive_room`) faster than 60 frames in some segments. Each table row records the exact most recent `[Perf]` and `[RenderCost]` sample active at that shot.

---

## Summary Across Tiers

| Run | Renderer / Tier | StaticBatch Time | Captive Build | Peak Draw | Peak VRAM | Max Frame Hitch | Unpair Errors |
|---|---|---|---|---:|---:|---:|---:|
| `looks_low` | Forward+ / Low | `8,212 ms` (`797 -> 1081`) | `2,048 ms` | `998` | `363.1 MB` | `8,430.13 ms` | `76` |
| `looks_medium` | Forward+ / Medium | `8,673 ms` (`797 -> 1081`) | `910 ms` | `1,016` | `361.4 MB` | `10,083.08 ms` | `76` |
| `looks_high` | Forward+ / High | `8,089 ms` (`797 -> 1081`) | `702 ms` | `1,023` | `366.8 MB` | `5,312.95 ms` | `76` |
| `looks_ultra` | Forward+ / Ultra | `18,771 ms` (`797 -> 1081`) | `1,192 ms` | `1,022` | `496.3 MB` | `7,259.75 ms` | `76` |
| `looks_compat` | Compatibility / Medium | `9,113 ms` (`797 -> 1081`) | `406 ms` | `1,068` | `253.9 MB` | `4,127.23 ms` | `0` |

---

## Per-View Baseline Measurements

### 1. Forward+ Low (`looks_low`)
| Shot | FPS | Frame ms (max) | Draw | Verts | VRAM MB | Lights (vis/pool) | CPU ms | GPU ms | Setup ms |
|---|---:|---:|---:|---:|---:|---|---:|---:|---:|
| `01_drive_a` | 50.7 | 19.74 (273.60) | 162 | 15,005 | 322.1 | `3.0/57.0 (OK)` | 0.93 | 5.61 | 0.09 |
| `02_drive_b` | 67.1 | 14.90 (133.21) | 125 | 13,904 | 296.4 | `3.0/62.0 (OK)` | 0.78 | 3.12 | 0.10 |
| `03_station` | 68.1 | 14.69 (118.40) | 317 | 29,532 | 298.7 | `7.0/58.0 (RED)` | 1.13 | 7.23 | 0.04 |
| `04_bilal` | 68.1 | 14.69 (118.40) | 317 | 29,532 | 298.7 | `7.0/58.0 (RED)` | 1.13 | 7.23 | 0.04 |
| `05_street` | 46.4 | 21.57 (310.55) | 287 | 30,226 | 299.0 | `4.5/58.0 (RED)` | 1.69 | 5.14 | 0.05 |
| `06_sky` | 46.4 | 21.57 (310.55) | 287 | 30,226 | 299.0 | `4.5/58.0 (RED)` | 1.69 | 5.14 | 0.05 |
| `07_living` | 46.4 | 21.57 (310.55) | 287 | 30,226 | 299.0 | `4.5/58.0 (RED)` | 1.69 | 5.14 | 0.05 |
| `08_captive_yard` | 61.6 | 16.23 (161.12) | 554 | 47,972 | 363.1 | `10.7/90.0 (RED)` | 4.48 | 1.93 | 0.09 |
| `09_captive_room` | 61.6 | 16.23 (161.12) | 554 | 47,972 | 363.1 | `10.7/90.0 (RED)` | 4.48 | 1.93 | 0.09 |

### 2. Forward+ Medium (`looks_medium`)
| Shot | FPS | Frame ms (max) | Draw | Verts | VRAM MB | Lights (vis/pool) | CPU ms | GPU ms | Setup ms |
|---|---:|---:|---:|---:|---:|---|---:|---:|---:|
| `01_drive_a` | 42.1 | 23.73 (475.11) | 163 | 16,562 | 321.2 | `3.0/57.0 (OK)` | 0.90 | 11.40 | 0.09 |
| `02_drive_b` | 67.2 | 14.89 (122.60) | 118 | 13,749 | 300.1 | `3.0/62.0 (OK)` | 0.76 | 6.18 | 0.09 |
| `03_station` | 67.0 | 14.93 (122.62) | 312 | 29,706 | 302.7 | `7.0/58.0 (RED)` | 1.31 | 3.15 | 0.05 |
| `04_bilal` | 67.0 | 14.93 (122.62) | 312 | 29,706 | 302.7 | `7.0/58.0 (RED)` | 1.31 | 3.15 | 0.05 |
| `05_street` | 67.0 | 14.93 (122.62) | 312 | 29,706 | 302.7 | `7.0/58.0 (RED)` | 1.31 | 3.15 | 0.05 |
| `06_sky` | 67.0 | 14.93 (122.62) | 312 | 29,706 | 302.7 | `7.0/58.0 (RED)` | 1.31 | 3.15 | 0.05 |
| `07_living` | 29.1 | 34.35 (413.40) | 283 | 65,347 | 304.2 | `3.9/58.0 (OK)` | 1.35 | 4.24 | 0.06 |
| `08_captive_yard` | 41.6 | 24.02 (681.60) | 382 | 97,755 | 361.4 | `11.0/90.0 (RED)` | 1.12 | 7.15 | 0.11 |
| `09_captive_room` | 41.6 | 24.02 (681.60) | 382 | 97,755 | 361.4 | `11.0/90.0 (RED)` | 1.12 | 7.15 | 0.11 |

### 3. Forward+ High (`looks_high`)
| Shot | FPS | Frame ms (max) | Draw | Verts | VRAM MB | Lights (vis/pool) | CPU ms | GPU ms | Setup ms |
|---|---:|---:|---:|---:|---:|---|---:|---:|---:|
| `01_drive_a` | 49.4 | 20.22 (324.81) | 164 | 17,059 | 321.7 | `3.0/61.3 (OK)` | 1.08 | 5.84 | 0.10 |
| `02_drive_b` | 68.2 | 14.67 (115.40) | 106 | 13,029 | 299.4 | `3.0/57.0 (OK)` | 0.94 | 4.69 | 0.12 |
| `03_station` | 67.2 | 14.89 (122.13) | 307 | 30,097 | 301.3 | `7.0/58.0 (RED)` | 1.27 | 4.61 | 0.04 |
| `04_bilal` | 44.5 | 22.47 (410.88) | 262 | 25,040 | 302.0 | `5.5/58.0 (RED)` | 0.81 | 4.27 | 0.04 |
| `05_street` | 44.5 | 22.47 (410.88) | 262 | 25,040 | 302.0 | `5.5/58.0 (RED)` | 0.81 | 4.27 | 0.04 |
| `06_sky` | 44.5 | 22.47 (410.88) | 262 | 25,040 | 302.0 | `5.5/58.0 (RED)` | 0.81 | 4.27 | 0.04 |
| `07_living` | 44.5 | 22.47 (410.88) | 262 | 25,040 | 302.0 | `5.5/58.0 (RED)` | 0.81 | 4.27 | 0.04 |
| `08_captive_yard` | 67.2 | 14.88 (125.90) | 395 | 99,415 | 366.8 | `11.0/90.0 (RED)` | 1.17 | 4.90 | 0.03 |
| `09_captive_room` | 67.2 | 14.88 (125.90) | 395 | 99,415 | 366.8 | `11.0/90.0 (RED)` | 1.17 | 4.90 | 0.03 |

### 4. Forward+ Ultra (`looks_ultra`)
| Shot | FPS | Frame ms (max) | Draw | Verts | VRAM MB | Lights (vis/pool) | CPU ms | GPU ms | Setup ms |
|---|---:|---:|---:|---:|---:|---|---:|---:|---:|
| `01_drive_a` | 57.9 | 17.26 (132.12) | 164 | 17,354 | 386.4 | `3.0/57.0 (OK)` | 1.18 | 8.69 | 0.09 |
| `02_drive_b` | 60.6 | 16.51 (138.13) | 118 | 14,602 | 434.0 | `3.0/57.0 (OK)` | 1.34 | 8.91 | 0.11 |
| `03_station` | 64.2 | 15.57 (119.82) | 304 | 29,870 | 401.7 | `6.7/58.0 (RED)` | 2.12 | 7.82 | 0.08 |
| `04_bilal` | 64.2 | 15.57 (119.82) | 304 | 29,870 | 401.7 | `6.7/58.0 (RED)` | 2.12 | 7.82 | 0.08 |
| `05_street` | 64.2 | 15.57 (119.82) | 304 | 29,870 | 401.7 | `6.7/58.0 (RED)` | 2.12 | 7.82 | 0.08 |
| `06_sky` | 64.2 | 15.57 (119.82) | 304 | 29,870 | 401.7 | `6.7/58.0 (RED)` | 2.12 | 7.82 | 0.08 |
| `07_living` | 18.9 | 52.90 (1153.12) | 283 | 72,972 | 405.3 | `4.7/58.0 (RED)` | 2.27 | 11.31 | 0.09 |
| `08_captive_yard` | 66.3 | 15.07 (141.99) | 347 | 97,858 | 496.3 | `9.0/80.0 (RED)` | 1.26 | 7.56 | 0.03 |
| `09_captive_room` | 66.3 | 15.07 (141.99) | 347 | 97,858 | 496.3 | `9.0/80.0 (RED)` | 1.26 | 7.56 | 0.03 |

### 5. GL Compatibility Medium (`looks_compat` — Phone Renderer on PC)
| Shot | FPS | Frame ms (max) | Draw | Verts | VRAM MB | Lights (vis/pool) | CPU ms | GPU ms | Setup ms |
|---|---:|---:|---:|---:|---:|---|---:|---:|---:|
| `01_drive_a` | 12.8 | 78.15 (989.52) | 199 | 16,476 | 212.7 | `3.0/57.0 (OK)` | 1.51 | 7.41 | 0.40 |
| `02_drive_b` | 22.5 | 44.40 (494.30) | 172 | 14,265 | 219.6 | `4.0/62.0 (OK)` | 0.83 | 6.45 | 0.16 |
| `03_station` | 20.6 | 48.59 (271.70) | 290 | 27,948 | 220.3 | `7.0/58.0 (RED)` | 2.10 | 9.85 | 0.04 |
| `04_bilal` | 23.3 | 42.87 (351.33) | 290 | 27,190 | 221.2 | `6.1/58.0 (RED)` | 1.72 | 7.91 | 0.05 |
| `05_street` | 23.3 | 42.87 (351.33) | 290 | 27,190 | 221.2 | `6.1/58.0 (RED)` | 1.72 | 7.91 | 0.05 |
| `06_sky` | 23.3 | 42.87 (351.33) | 290 | 27,190 | 221.2 | `6.1/58.0 (RED)` | 1.72 | 7.91 | 0.05 |
| `07_living` | 23.3 | 42.87 (351.33) | 290 | 27,190 | 221.2 | `6.1/58.0 (RED)` | 1.72 | 7.91 | 0.05 |
| `08_captive_yard` | 21.1 | 47.35 (386.26) | 695 | 152,590 | 253.9 | `4.2/67.1 (RED)` | 4.65 | 11.64 | 0.04 |
| `09_captive_room` | 21.1 | 47.35 (386.26) | 695 | 152,590 | 253.9 | `4.2/67.1 (RED)` | 4.65 | 11.64 | 0.04 |

---

## Top 10 Worst Costs Found

1. **Duplicate & Over-Budget Shader Warmup Stall (`4.1 s – 10.1 s` max frame hitches)**:
   - `scripts/systems/captive_chapter.gd:213` and `:410` both schedule `ShaderWarmupScript.run(sqd.get_parent())` 0.3s and 0.4s apart upon entering the captive chapter, logging `[ShaderWarmup] 700 materials` twice back-to-back.
   - `scripts/fx/shader_warmup.gd:95` deduplicates only by `material.get_instance_id()` instead of shader/feature permutation signature, compiling `700` material instances (`CAP := 700`) and triggering `5,312.95 ms`–`10,083.08 ms` `max=` hitches (`looks_compat` captive entry drops to `6.9 fps` / `144.26 ms` avg / `4,127.23 ms` max).
2. **`StaticGeometryBatcher` Slow & Fragmenting Batches (`8,089 – 18,771 ms`, `797 -> 1,081` batches)**:
   - `scripts/systems/static_geometry_batcher.gd` splits meshes into `CELL := 8.0` grid cells over the entire neighborhood and calls GDScript `bake_surface()` (`MeshDataTool` + `SurfaceTool`) in `10 ms` frame slices, taking `8,089 ms` (High), `8,673 ms` (Medium), `9,113 ms` (Compatibility), and `18,771 ms` (Ultra) while actually *increasing* batch count from `797` sources to `1,081` merged surfaces.
3. **Unbatched Captive House Meshes (`347 – 695` draws, `98k – 153k` verts, `4.65 ms` CPU)**:
   - `scripts/systems/abandoned_house.gd` instantiates `633` raw meshes without running `StaticGeometryBatcher` or instancing yard clutter/grass, resulting in `554` draws on Low and `695` draws (`152,590` verts, `21.1 fps`, `11.64 ms` GPU) on GL Compatibility.
4. **Initial Load & Petrol Station Draw Spikes (`1,005 – 7,690` draws)**:
   - Arrival boot peaks at `998–1,068` draws in `looks2` before `PerfTuner` runs, and reaches `7,621–7,690` draws across earlier station/story logs (`story_id.console.txt`, `story_functional.console.txt`, `route_after_phone.console.txt` peaked at `5,348`, `station.console.txt` `1,610` draws / `271k` verts).
   - `scripts/cinematics/station_opening.gd:121` calls `m.duplicate()` per surface without a cache, preventing draw-call batching and shader sharing, and lacks distance culling on small station props; `jungle_road.gd` keeps `VIS_END := 230.0` (overly distant roadside foliage).
5. **Forward+ Engine Error: `BUG, indexing did not unpair geometries from light.` (`76` errors per run)**:
   - Present on every Forward+ run (`looks_low`, `medium`, `high`, `ultra`: `38` in `instance_set_scenario` + `38` in `instance_set_base`); absent on Compatibility (`0`).
   - Triggered when `static_geometry_batcher.gd:146` zeros `mi.layers = 0` on BVH-paired source meshes after frames have rendered, and when `lighting_pass.gd:31` / `station_opening.gd:110` / `abandoned_house.gd:74` free scenario-registered nodes without unpairing/hiding first.
6. **Captive House Light Over-Budget (`9.0 – 11.0 / 90.0 (RED)` visible/active lights)**:
   - `scripts/systems/abandoned_house.gd:99-108` spawns up to `14` `OmniLight3D` lamps with `omni_range = 7.0` and no distance fade alongside house/street lights, causing `lights=11.0/90.0(RED)` (Station also hits `7.0/58.0(RED)`).
7. **Baseline Texture Size Bloat & VRAM Pressure (up to `496.3 MB` Ultra, `253.9 MB` Compat)**:
   - `assets/environment/abandoned/Abandoned_House_Telefono.jpg` is only `148x256` px yet occupies **`3,886.1 KB`** (~3.8 MB) on disk due to embedded metadata/encoding bloat.
   - `assets/player/arms/arms_gloves_01.png` (`512x512`, `2,052.1 KB`), `assets/story_art/phone_wallpaper.png` (`720x1440`, `2,038.6 KB`), `assets/story_art/newspaper_daily_awaz.png` (`768x1024`, `1,943.0 KB`), and `assets/environment/house/Textures/plants_flowers.png` (`1104x559`, `1,495.3 KB`) plus multiple `1254x1254` character/vehicle PNGs inflate disk/VRAM footprint.
8. **Compatibility Post/Shader Overhead & Slow Frame Times (`12.8 – 23.3 fps`, `42.9 – 78.2 ms` on RX 560 GL Compatibility)**:
   - Every view in `looks_compat` runs below 24 fps (`01_drive_a` at `12.8 fps`, `78.15 ms` frame) due to un-batched draws (`695` in captive), full PSX shader uniformity pushing, `1,081` neighborhood batches, and un-throttled per-frame script work.
9. **Per-Frame Group & Scene Tree Scans**:
   - `scripts/systems/atmosphere.gd:232` calls `get_tree().root.find_child("StoryQuestDirector", true, false)` inside `_zone()` on every tick; `scripts/easter_eggs/door_stop.gd:29` polls `get_tree().get_nodes_in_group("door")` every frame despite aiming for 1 Hz; `scripts/ai/hunter_memory.gd:51`, `scripts/systems/game_manager.gd:1801`, `scripts/systems/paranoid_events.gd:785`, and `scripts/systems/audio_manager.gd` (`:1668`, `:2144`, `:5080`, `:7480`) run repeated group/tree queries without caching or throttling.
10. **Disabled Texture Filtering & Shadows / Visual Tier Differentiation**:
    - `scripts/systems/graphics_settings.gd:214` locks texture filter to `TEXTURE_FILTER_NEAREST_WITH_MIPMAPS(_ANISOTROPIC)` even on High and Ultra; `perf_tuner.gd:33` forces `Sunlight.shadow_enabled = false` across all tiers; `psx_post.gdshader:68` enforces 5-bit color banding unconditionally even on Ultra where crisp dark gradients and clean subtle grain/chromatic aberration should differentiate PC Ultra from Low/PS1.
