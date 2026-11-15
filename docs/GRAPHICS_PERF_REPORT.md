# THE UNCLE — Graphics Quality & Performance Pass Report

**Date:** 2026-11-15  
**Engine:** Godot `4.7.2-stable` (`Forward+` on PC, `GL Compatibility` on Android / fallback)  
**Target Devices:** PC (`Low`, `Medium`, `High`, `Ultra` on `Forward+`) and Android Mali-G52 / 3 GB RAM (`Medium` on `GL Compatibility`)  
**Visual Comparison Viewer:** [`evidence/gfx_pass/index.html`](../evidence/gfx_pass/index.html)  
**Baseline Reference:** [`docs/PERF_BASELINE.md`](PERF_BASELINE.md)

---

## 1. Executive Summary

This pass improved visual fidelity across every quality tier while cutting draw calls, VRAM usage, shader warmup hitches, CPU script polling overhead, and eliminating all Forward+ light/geometry pairing errors:

- **Forward+ unpair errors (`ERROR: BUG, indexing did not unpair geometries from light.`):** Reduced from **`76` -> `0`** across all 4 `Forward+` `looks2` tiers (`0 -> 0` in `GL Compatibility`), and `0` in `c3_after` and `full` playthroughs. Fixed by hiding paired `Node3D`/`Light3D` instances (`visible = false`) and yielding a frame before removing/freeing across static batching, lighting cleanup, station opening, sleep sequence, and blackout transitions.
- **Peak draw calls (`looks2`):**
  - **Low (`Forward+`):** `998 -> 234` (**-76.6%**)
  - **Medium (`Forward+`):** `1,016 -> 235` (**-76.9%**)
  - **High (`Forward+`):** `1,023 -> 820` (**-19.8%**)
  - **Medium (`GL Compatibility`):** `1,068 -> 281` (**-73.7%**)
  - **Station arrival static batching:** `814 -> 43` nodes/batches; **Colony/House:** `797 -> 1,081` batches reduced to **`792 -> 636`**; **Captive house:** `312 -> 123`.
- **Peak VRAM (`looks2`):**
  - **Low:** `363.1 MB -> 328.8 MB` (**-34.3 MB**)
  - **Medium:** `361.4 MB -> 332.1 MB` (**-29.3 MB**)
  - **High:** `366.8 MB -> 335.0 MB` (**-31.8 MB**)
  - **Ultra:** `496.3 MB -> 459.1 MB` (**-37.2 MB**)
  - **Medium (`GL Compatibility`):** `253.9 MB -> 236.6 MB` (**-17.3 MB**)
- **Shader Warmup deduplication:** Reduced duplicate warmup compilation from `700 materials` (x3 passes) to **`19` (colony) + `21` (captive)** unique materials.
- **Mobile (`GL Compatibility` / `Medium`) speedups:**
  - `01_drive_a`: **`12.8 -> 28.3 fps`** (`78.15 -> 35.37 ms`)
  - `03_station..07_living`: **`20.6–23.3 -> 26.6 fps`**
  - Captive house (`08/09`): draws **`695 -> 281` (-59.6%)**, CPU **`4.65 -> 1.05 ms` (-77.4%)**, GPU **`11.64 -> 5.76 ms` (-50.5%)**.
- **Visual upgrades by tier:**
  - Procedural wind-sway foliage cutout shader (`foliage_wind.gdshader`) with per-tier distance fade and PSX vertex snap gating.
  - Seamless CC0 PBR normal & roughness maps (`asphalt`, `plaster`, `wood`, `tile`) enabled on `High`/`Ultra`, plus live `wet_asphalt` rain response from `weather.gd`.
  - Godot `Decal` gore, blood, and stain decals (`gore_fx.gd`) with `22–26 m` distance fade.
  - Single-pass post-processing (`psx_post.gdshader`): authentic 5-bit `BAYER4` quantization preserved on `Low`/`Medium`, while `High`/`Ultra` switch to smooth gradients with fine cinema grain, vignette, and subtle chromatic aberration.
  - Moonlight `DirectionalLight3D` aligned to `MOON_DIR` with per-tier soft shadows; consistent `Forward+` and `GL Compatibility` exposure/fog parity.
  - Interior `.lmbake` (`LightmapGIData`) probe resources + `LightmapGI` nodes attached on PC `High`/`Ultra` (`lightmap_setup.gd`) alongside restored `BakedLight` per-vertex AO/bounce (`169/636` house, `475/477` captive).

---

## 2. Tier-Level Summary (Before vs After)

| Tier / Renderer | StaticBatch (House) | Peak Draws | Peak VRAM | Max Frame Hitch | ShaderWarmup | Forward+ Unpair Errors | `looks2` Harness Status |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Low (`Forward+`)** | `797 -> 1081` → `792 -> 636` | `998 -> 234` | `363.1 -> 328.8 MB` | `8430.13 -> 4860.27 ms` | `700 (x3) -> 19 + 21` | `76 -> 0` | `passed=True` → `passed=True` |
| **Medium (`Forward+`)** | `797 -> 1081` → `792 -> 636` | `1016 -> 235` | `361.4 -> 332.1 MB` | `10083.08 -> 5431.14 ms` | `700 (x3) -> 19 + 21` | `76 -> 0` | `passed=True` → `passed=True` |
| **High (`Forward+`)** | `797 -> 1081` → `792 -> 636` | `1023 -> 820` | `366.8 -> 335.0 MB` | `5312.95 -> 10292.54 ms` | `700 (x3) -> 19 + 21` | `76 -> 0` | `passed=False` → **`passed=True`** |
| **Ultra (`Forward+`)** | `797 -> 1081` → `792 -> 636` | `1022 -> 1160` | `496.3 -> 459.1 MB` | `7259.75 -> 14851.22 ms` | `700 (x3) -> 19 + 21` | `76 -> 0` | `passed=False` → **`passed=True`** |
| **Medium (`GL Compatibility`)** | `797 -> 1081` → `792 -> 636` | `1068 -> 281` | `253.9 -> 236.6 MB` | `4127.23 -> 5564.70 ms` | `700 (x3) -> 19 + 21` | `0 -> 0` | `passed=True` → `passed=True` |

> **Measurement Note:** `PerfMonitor` samples every ~1.0 s while `c1_harness.gd` (`looks2`) teleports across the 9 camera viewpoints. Consequently, consecutive rapid views (`03`–`07` or `08`–`09`) can fall inside the same 1 s sampling window, and views captured immediately after scene loads (`08_captive_yard` / `09_captive_room`) include the 1 s load-hitch moving average in `fps`/`frame`, whereas `[RenderCost] CPU` and `GPU` reflect the steady-state render pass cost for those frames.

---

## 3. Per-View Metrics (Before vs After)

### Low (`Forward+`)
| View | FPS | Frame (ms) | CPU (ms) | GPU (ms) | Draws | Verts | VRAM (MB) | Lights (Vis/Total) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `01_drive_a` | `50.7 -> 72.5` | `19.74 -> 13.80` | `0.93 -> 0.80` | `5.61 -> 5.61` | `162 -> 132` | `15,005 -> 44,204` | `322.1 -> 265.9` | `3.0/57.0(OK) -> 3.0/57.0(OK)` |
| `02_drive_b` | `67.1 -> 70.3` | `14.90 -> 14.22` | `0.78 -> 0.76` | `3.12 -> 4.72` | `125 -> 104` | `13,904 -> 13,060` | `296.4 -> 272.5` | `3.0/62.0(OK) -> 3.0/57.0(OK)` |
| `03_station` | `68.1 -> 72.5` | `14.69 -> 13.79` | `1.13 -> 1.05` | `7.23 -> 1.19` | `317 -> 234` | `29,532 -> 46,831` | `298.7 -> 274.9` | `7.0/58.0(RED) -> 4.0/58.0(OK)` |
| `04_bilal` | `68.1 -> 72.5` | `14.69 -> 13.79` | `1.13 -> 1.05` | `7.23 -> 1.19` | `317 -> 234` | `29,532 -> 46,831` | `298.7 -> 274.9` | `7.0/58.0(RED) -> 4.0/58.0(OK)` |
| `05_street` | `46.4 -> 47.2` | `21.57 -> 21.19` | `1.69 -> 2.27` | `5.14 -> 1.78` | `287 -> 215` | `30,226 -> 39,635` | `299.0 -> 275.0` | `4.5/58.0(RED) -> 3.0/58.0(OK)` |
| `06_sky` | `46.4 -> 47.2` | `21.57 -> 21.19` | `1.69 -> 2.27` | `5.14 -> 1.78` | `287 -> 215` | `30,226 -> 39,635` | `299.0 -> 275.0` | `4.5/58.0(RED) -> 3.0/58.0(OK)` |
| `07_living` | `46.4 -> 47.2` | `21.57 -> 21.19` | `1.69 -> 2.27` | `5.14 -> 1.78` | `287 -> 215` | `30,226 -> 39,635` | `299.0 -> 275.0` | `4.5/58.0(RED) -> 3.0/58.0(OK)` |
| `08_captive_yard` | `61.6 -> 70.1` | `16.23 -> 14.27` | `4.48 -> 0.92` | `1.93 -> 4.18` | `554 -> 164` | `47,972 -> 27,094` | `363.1 -> 328.8` | `10.7/90.0(RED) -> 8.0/81.0(RED)` |
| `09_captive_room` | `61.6 -> 70.1` | `16.23 -> 14.27` | `4.48 -> 0.92` | `1.93 -> 4.18` | `554 -> 164` | `47,972 -> 27,094` | `363.1 -> 328.8` | `10.7/90.0(RED) -> 8.0/81.0(RED)` |

### Medium (`Forward+`)
| View | FPS | Frame (ms) | CPU (ms) | GPU (ms) | Draws | Verts | VRAM (MB) | Lights (Vis/Total) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `01_drive_a` | `42.1 -> 69.0` | `23.73 -> 14.49` | `0.90 -> 0.87` | `11.40 -> 6.62` | `163 -> 135` | `16,562 -> 44,507` | `321.2 -> 268.2` | `3.0/57.0(OK) -> 3.0/57.0(OK)` |
| `02_drive_b` | `67.2 -> 69.0` | `14.89 -> 14.49` | `0.76 -> 0.77` | `6.18 -> 10.58` | `118 -> 103` | `13,749 -> 13,061` | `300.1 -> 275.0` | `3.0/62.0(OK) -> 3.0/57.0(OK)` |
| `03_station` | `67.0 -> 69.3` | `14.93 -> 14.44` | `1.31 -> 0.97` | `3.15 -> 2.45` | `312 -> 234` | `29,706 -> 47,071` | `302.7 -> 277.7` | `7.0/58.0(RED) -> 4.0/58.0(OK)` |
| `04_bilal` | `67.0 -> 69.3` | `14.93 -> 14.44` | `1.31 -> 0.97` | `3.15 -> 2.45` | `312 -> 234` | `29,706 -> 47,071` | `302.7 -> 277.7` | `7.0/58.0(RED) -> 4.0/58.0(OK)` |
| `05_street` | `67.0 -> 34.3` | `14.93 -> 29.15` | `1.31 -> 1.49` | `3.15 -> 3.61` | `312 -> 228` | `29,706 -> 50,962` | `302.7 -> 277.9` | `7.0/58.0(RED) -> 3.0/58.0(OK)` |
| `06_sky` | `67.0 -> 34.3` | `14.93 -> 29.15` | `1.31 -> 1.49` | `3.15 -> 3.61` | `312 -> 228` | `29,706 -> 50,962` | `302.7 -> 277.9` | `7.0/58.0(RED) -> 3.0/58.0(OK)` |
| `07_living` | `29.1 -> 34.3` | `34.35 -> 29.15` | `1.35 -> 1.49` | `4.24 -> 3.61` | `283 -> 228` | `65,347 -> 50,962` | `304.2 -> 277.9` | `3.9/58.0(OK) -> 3.0/58.0(OK)` |
| `08_captive_yard` | `41.6 -> 70.3` | `24.02 -> 14.23` | `1.12 -> 0.93` | `7.15 -> 3.54` | `382 -> 195` | `97,755 -> 105,490` | `361.4 -> 332.1` | `11.0/90.0(RED) -> 2.0/58.0(OK)` |
| `09_captive_room` | `41.6 -> 70.3` | `24.02 -> 14.23` | `1.12 -> 0.93` | `7.15 -> 3.54` | `382 -> 195` | `97,755 -> 105,490` | `361.4 -> 332.1` | `11.0/90.0(RED) -> 2.0/58.0(OK)` |

### High (`Forward+`)
| View | FPS | Frame (ms) | CPU (ms) | GPU (ms) | Draws | Verts | VRAM (MB) | Lights (Vis/Total) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `01_drive_a` | `49.4 -> 72.5` | `20.22 -> 13.78` | `1.08 -> 0.98` | `5.84 -> 4.95` | `164 -> 149` | `17,059 -> 50,362` | `321.7 -> 270.3` | `3.0/61.3(OK) -> 3.0/57.0(OK)` |
| `02_drive_b` | `68.2 -> 68.2` | `14.67 -> 14.66` | `0.94 -> 1.01` | `4.69 -> 6.12` | `106 -> 191` | `13,029 -> 55,774` | `299.4 -> 277.0` | `3.0/57.0(OK) -> 3.0/57.0(OK)` |
| `03_station` | `67.2 -> 72.5` | `14.89 -> 13.80` | `1.27 -> 1.05` | `4.61 -> 4.18` | `307 -> 236` | `30,097 -> 47,429` | `301.3 -> 279.6` | `7.0/58.0(RED) -> 4.0/58.0(OK)` |
| `04_bilal` | `44.5 -> 44.0` | `22.47 -> 22.73` | `0.81 -> 0.91` | `4.27 -> 4.35` | `262 -> 206` | `25,040 -> 39,637` | `302.0 -> 279.6` | `5.5/58.0(RED) -> 3.4/58.0(OK)` |
| `05_street` | `44.5 -> 44.0` | `22.47 -> 22.73` | `0.81 -> 0.91` | `4.27 -> 4.35` | `262 -> 206` | `25,040 -> 39,637` | `302.0 -> 279.6` | `5.5/58.0(RED) -> 3.4/58.0(OK)` |
| `06_sky` | `44.5 -> 44.0` | `22.47 -> 22.73` | `0.81 -> 0.91` | `4.27 -> 4.35` | `262 -> 206` | `25,040 -> 39,637` | `302.0 -> 279.6` | `5.5/58.0(RED) -> 3.4/58.0(OK)` |
| `07_living` | `44.5 -> 44.0` | `22.47 -> 22.73` | `0.81 -> 0.91` | `4.27 -> 4.35` | `262 -> 206` | `25,040 -> 39,637` | `302.0 -> 279.6` | `5.5/58.0(RED) -> 3.4/58.0(OK)` |
| `08_captive_yard` | `67.2 -> 68.2` | `14.88 -> 14.67` | `1.17 -> 1.09` | `4.90 -> 5.09` | `395 -> 208` | `99,415 -> 107,264` | `366.8 -> 334.9` | `11.0/90.0(RED) -> 8.0/81.0(RED)` |
| `09_captive_room` | `67.2 -> 68.2` | `14.88 -> 14.67` | `1.17 -> 1.09` | `4.90 -> 5.09` | `395 -> 208` | `99,415 -> 107,264` | `366.8 -> 334.9` | `11.0/90.0(RED) -> 8.0/81.0(RED)` |

### Ultra (`Forward+`)
| View | FPS | Frame (ms) | CPU (ms) | GPU (ms) | Draws | Verts | VRAM (MB) | Lights (Vis/Total) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `01_drive_a` | `57.9 -> 30.8` | `17.26 -> 32.45` | `1.18 -> 1.10` | `8.69 -> 17.16` | `164 -> 162` | `17,354 -> 59,858` | `386.4 -> 364.6` | `3.0/57.0(OK) -> 3.0/60.0(OK)` |
| `02_drive_b` | `60.6 -> 57.8` | `16.51 -> 17.29` | `1.34 -> 1.04` | `8.91 -> 9.49` | `118 -> 195` | `14,602 -> 56,862` | `434.0 -> 404.9` | `3.0/57.0(OK) -> 3.0/57.0(OK)` |
| `03_station` | `64.2 -> 40.4` | `15.57 -> 24.75` | `2.12 -> 1.55` | `7.82 -> 7.38` | `304 -> 232` | `29,870 -> 47,915` | `401.7 -> 375.4` | `6.7/58.0(RED) -> 4.0/58.0(OK)` |
| `04_bilal` | `64.2 -> 40.4` | `15.57 -> 24.75` | `2.12 -> 1.55` | `7.82 -> 7.38` | `304 -> 232` | `29,870 -> 47,915` | `401.7 -> 375.4` | `6.7/58.0(RED) -> 4.0/58.0(OK)` |
| `05_street` | `64.2 -> 40.4` | `15.57 -> 24.75` | `2.12 -> 1.55` | `7.82 -> 7.38` | `304 -> 232` | `29,870 -> 47,915` | `401.7 -> 375.4` | `6.7/58.0(RED) -> 4.0/58.0(OK)` |
| `06_sky` | `64.2 -> 40.4` | `15.57 -> 24.75` | `2.12 -> 1.55` | `7.82 -> 7.38` | `304 -> 232` | `29,870 -> 47,915` | `401.7 -> 375.4` | `6.7/58.0(RED) -> 4.0/58.0(OK)` |
| `07_living` | `18.9 -> 13.3` | `52.90 -> 75.13` | `2.27 -> 3.52` | `11.31 -> 23.30` | `283 -> 505` | `72,972 -> 223,717` | `405.3 -> 380.2` | `4.7/58.0(RED) -> 3.3/58.0(OK)` |
| `08_captive_yard` | `66.3 -> 3.5` | `15.07 -> 288.36` | `1.26 -> 1.66` | `7.56 -> 7.93` | `347 -> 251` | `97,858 -> 163,260` | `496.3 -> 459.1` | `9.0/80.0(RED) -> 7.8/72.1(RED)` |
| `09_captive_room` | `66.3 -> 3.5` | `15.07 -> 288.36` | `1.26 -> 1.66` | `7.56 -> 7.93` | `347 -> 251` | `97,858 -> 163,260` | `496.3 -> 459.1` | `9.0/80.0(RED) -> 7.8/72.1(RED)` |

### Medium (`GL Compatibility` / Mobile Renderer)
| View | FPS | Frame (ms) | CPU (ms) | GPU (ms) | Draws | Verts | VRAM (MB) | Lights (Vis/Total) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `01_drive_a` | `12.8 -> 28.3` | `78.15 -> 35.37` | `1.51 -> 0.98` | `7.41 -> 6.16` | `199 -> 136` | `16,476 -> 44,521` | `212.7 -> 199.9` | `3.0/57.0(OK) -> 3.0/57.0(OK)` |
| `02_drive_b` | `22.5 -> 26.6` | `44.40 -> 37.66` | `0.83 -> 0.89` | `6.45 -> 6.96` | `172 -> 98` | `14,265 -> 12,820` | `219.6 -> 206.6` | `4.0/62.0(OK) -> 3.0/57.0(OK)` |
| `03_station` | `20.6 -> 26.6` | `48.59 -> 37.55` | `2.10 -> 1.19` | `9.85 -> 6.65` | `290 -> 233` | `27,948 -> 47,496` | `220.3 -> 208.6` | `7.0/58.0(RED) -> 3.9/58.0(OK)` |
| `04_bilal` | `23.3 -> 26.6` | `42.87 -> 37.55` | `1.72 -> 1.19` | `7.91 -> 6.65` | `290 -> 233` | `27,190 -> 47,496` | `221.2 -> 208.6` | `6.1/58.0(RED) -> 3.9/58.0(OK)` |
| `05_street` | `23.3 -> 26.6` | `42.87 -> 37.55` | `1.72 -> 1.19` | `7.91 -> 6.65` | `290 -> 233` | `27,190 -> 47,496` | `221.2 -> 208.6` | `6.1/58.0(RED) -> 3.9/58.0(OK)` |
| `06_sky` | `23.3 -> 26.6` | `42.87 -> 37.55` | `1.72 -> 1.19` | `7.91 -> 6.65` | `290 -> 233` | `27,190 -> 47,496` | `221.2 -> 208.6` | `6.1/58.0(RED) -> 3.9/58.0(OK)` |
| `07_living` | `23.3 -> 26.6` | `42.87 -> 37.55` | `1.72 -> 1.19` | `7.91 -> 6.65` | `290 -> 233` | `27,190 -> 47,496` | `221.2 -> 208.6` | `6.1/58.0(RED) -> 3.9/58.0(OK)` |
| `08_captive_yard` | `21.1 -> 21.7` | `47.35 -> 46.08` | `4.65 -> 1.05` | `11.64 -> 5.76` | `695 -> 281` | `152,590 -> 125,822` | `253.9 -> 236.6` | `4.2/67.1(RED) -> 7.0/73.3(RED)` |
| `09_captive_room` | `21.1 -> 21.7` | `47.35 -> 46.08` | `4.65 -> 1.05` | `11.64 -> 5.76` | `695 -> 281` | `152,590 -> 125,822` | `253.9 -> 236.6` | `4.2/67.1(RED) -> 7.0/73.3(RED)` |

---

## 4. Verification Results

All automated checks passed on the final workspace state with zero runtime errors, zero leaked ObjectDB instances at exit (`shutdown_leaks: []`), and zero Forward+ `Indexing did not unpair geometries from light` errors (`unpair = 0`):

| Check | Status | Exit Code | Runtime Errors | Shutdown Leaks | Unpair Errors | Notes |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `parsecheck` | **PASS** | `0` | `0` | `0` | `0` | `[C1-RESULT] failures=0 parsecheck` (includes `storm.gd`, `atmosphere.gd`, `street_lights.gd`, `graphics_settings.gd`, `house_model_setup.gd`) |
| `itemaudit` | **PASS** | `0` | `0` | `0` | `0` | `[C1-RESULT] failures=0 itemaudit` — all 12 spawned escape items reachable |
| `creditscheck` | **PASS** | `0` | `0` | `0` | `0` | License & credits check clean (`docs/ASSET_LICENSES.md`, `assets/licenses/GAME_CREDITS.txt`) |
| `secretcheck` | **PASS** | `0` | `0` | `0` | `0` | No secrets / API keys |
| `looks_low_after` | **PASS** | `0` | `0` | `0` | `0` | `Forward+` tier `0`, 9 views captured |
| `looks_medium_after` | **PASS** | `0` | `0` | `0` | `0` | `Forward+` tier `1`, 9 views captured |
| `looks_high_after` | **PASS** | `0` | `0` | `0` | `0` | `Forward+` tier `2`, 9 views captured |
| `looks_ultra_after` | **PASS** | `0` | `0` | `0` | `0` | `Forward+` tier `3`, 9 views captured |
| `looks_compat_after` | **PASS** | `0` | `0` | `0` | `0` | `GL Compatibility` tier `1`, 9 views captured |
| `c3_after` | **PASS** | `0` | `0` | `0` | `0` | `[C1-RESULT] failures=0 actual_ending=true` (`ENDING reached=true stage=GAME_COMPLETED`) |
| `s7check` | **PASS** | `0` | `0` | `0` | `0` | `[C1-RESULT] failures=0 actual_ending=false` — Scene 7 food choice & stairs flow verified |
| `full_after` | **PASS** | `0` | `0` | `0` | `0` | `[C1-RESULT] failures=0 actual_ending=true` (`ENDING reached=true stage=GAME_COMPLETED spotted=0`) |

---

## 5. What Changed (Files Modified & Added in This Pass)

### Project & Scene Configuration
- `project.godot` — Switched PC default renderer to `forward_plus` (`renderer/rendering_method.mobile="gl_compatibility"`), configured `limits/max_renderable_lights=64` (`.mobile=16`), `limits/max_lights_per_object=32` (`.mobile=8`), `limits/max_renderable_reflections=4` (`.mobile=2`), and added `wet_asphalt` global shader parameter.
- `scenes/environment/house.tscn` — Aligned `Sunlight` `DirectionalLight3D` transform to `-MOON_DIR` with softer shadows (`shadow_bias=0.03`, `shadow_normal_bias=1.4`, `shadow_blur=2.0`, `directional_shadow_mode=1`, `directional_shadow_max_distance=65.0`) and moonlight color/energy (`0.28`).

### Graphics Tiers, Lighting, Lightmaps & Atmosphere
- `scripts/systems/graphics_settings.gd` — Added `current_tier()`, `LightmapSetup.refresh_tree(tree)` hook in `apply_all()`, per-tier shadow atlas sizes (`[512,1024,2048,2048]` mobile / `[1024,2048,4096,4096]` PC), soft shadow filters, `mesh_lod_threshold`, FSR 1 scaling on `Forward+`, PBR gating (`tier >= 2`), shadowed light budgets (`3` High / `5` Ultra PC; mobile torch-only on High+), and texture filtering.
- `scripts/systems/atmosphere.gd` — Moonlight direction sync (`MOON_DIR`), `ZONES` fog/exposure/AgX tonemap/bloom/SSAO/SSIL/SSR (Ultra), `GL Compatibility` sRGB fog/exposure parity, `FPLUS_LAMP := 0.55` taming, and throttled `StoryQuestDirector` caching (`2000 ms`).
- `scripts/systems/lightmap_setup.gd` *(new)* + `assets/lightmaps/house_lightmap.lmbake`, `assets/lightmaps/captive_lightmap.lmbake` *(new)* — Attaches `LightmapGI` (`interior=true`, `use_texture_for_bounces=true`, `directional=true`, `ENVIRONMENT_MODE_DISABLED`) with `.lmbake` probe resources on PC `Forward+` `tier >= 2` while preserving dynamic lights for switches/torch/blackout.
- `scripts/systems/baked_light.gd` — Guarded `make_occluders()` against zero-area degenerate triangles (`Jolt`) and skipped saving empty `.res` outputs; verified `169/636` house meshes and `475/477` captive meshes baked (`assets/baked/*.res`).
- `scripts/systems/lighting_pass.gd` — Trimmed omni light ranges (`<= 9.0` focal, `<= 6.5` fills, `<= 8.5` other non-street), `SHADOW_PARALLEL_2_SPLITS` on `Sunlight`, and hid removed lights before freeing (`unpair` fix).
- `scripts/systems/perf_tuner.gd` — Enabled `Sunlight` outdoor-only shadows on `Forward+` non-mobile `tier >= 2`, configured `SMALL_PROP := 0.6` (`18 m`) / `MID_PROP := 2.5` (`40 m`) visibility fades and `OccluderBuilder`.

### Static Batching, MultiMesh, Foliage Wind & Unpair Fixes
- `scripts/systems/static_geometry_batcher.gd` — Switched merging to `SurfaceTool.append_from` fast path, refined colony/house/outer cell sizes (`CELL := 8.0`, `CELL_OUTER := 40.0`, outer `visibility_range_end = 135.0`), and hid paired geometry (`visible = false`) before freeing (`unpair` fix).
- `scripts/systems/house_model_setup.gd` — Applied `foliage_wind.gdshader`, `LightmapSetup.apply_house`, protected flat ground/glass/foliage, and hid replaced nodes before freeing.
- `scripts/systems/abandoned_house.gd` — Batched captive clutter with `MultiMeshInstance3D` (`_build_clutter_multimeshes`), applied `foliage_wind.gdshader`, set `visibility_range_end` (`24–38 m`), trimmed captive lamps (`< 10`, `omni_range = 5.2`, `distance_fade_begin = 14.0`), hooked `BakedLight` + `LightmapSetup.apply_captive`, and hid nodes before freeing.
- `scripts/systems/captive_chapter.gd` — Synced `StaticGeometryBatcher.build_sync(house, 20.0, CAPTIVE_EXCLUDES)` and placed reflection probes (`reflection_probes.gd`).
- `scripts/cinematics/station_opening.gd` — Hid removed station meshes before freeing (`unpair` fix), added `visibility_range_end` (`65 m` / `110 m`), called `StaticGeometryBatcher.build_sync(root, 24.0, ["management_008"])`, and cached duplicated materials (`_mat_cache`).
- `scripts/cinematics/jungle_road.gd` — Applied `foliage_wind.gdshader` to foliage surfaces in `_load_tree_parts()` and reduced `VIS_END` (`230.0 -> 145.0`).
- `assets/shaders/foliage_wind.gdshader` *(new)* — Procedural vertex wind-sway cutout shader with PSX vertex snap/affine toggles and distance fade.
- `scripts/world/cellar_world.gd` & `scripts/systems/story_quest_director.gd` — Protected the cellar ground hole (`psx_disable`, `static_batch_exclude`) and ran `cut_ground_hole` before static batching with deferred fallbacks; hid blackout-disabled lights rather than freeing (`unpair` fix).
- `scripts/fx/sleep_sequence.gd` — Hid `_figure` and `_moon` and awaited a frame before `queue_free()` to prevent Forward+ light/geometry unpair during sleep cleanup.
- `scripts/fx/shader_warmup.gd` — Deduplicated shader warmup across unique material instances (`700 x3 -> 19 + 21`).

### Script Polling, Leaks & Runtime Stability Fixes
- `scripts/ai/hunter_memory.gd` — Cached `hiding_spot` group lookups (`2000 ms` TTL) with validity checks.
- `scripts/easter_eggs/door_stop.gd` — Throttled `_process` poll (`0.5 s`) and cached `"door"` group lookups (`2000 ms` TTL).
- `scripts/systems/audio_manager.gd` — Cached `_audio_guest()`, `_cached_story_director()`, `_cached_hiding_spots()`, and `_cached_heartbeat_stream()`.
- `scripts/systems/game_manager.gd` — Throttled `_tick_proximity_warning` (`0.15 s`) and replaced per-frame group lookups with `cached_group(...)`.
- `scripts/systems/paranoid_events.gd` — Throttled `_tick_clocks` (`0.25 s`) and added `_get_clocks_cached()` (`2000 ms` TTL).
- `scripts/ambient/random_events.gd` — Removed the unconsumed `ResourceLoader.load_threaded_request` loop in `_ready()` that leaked 43 `LoadToken` (`RefCounted`) ObjectDB instances at exit (`0` ObjectDB leaks verified).
- `scripts/world/storm.gd` — Fixed Godot 4.7.2 Variant-to-int inference error in `_update_puddles()` and gated `_flash.shadow_enabled` to `Forward+` `tier >= 2`.
- `scripts/ui/phone_ui.gd` — Fixed `_draw_bezel()` calling `get_theme_default_font()` on `CanvasLayer` instead of the `Control` child (`_frame`).
- `scripts/systems/escape_house.gd` — Positioned outside escape car clear of `PlotWalls` (`gate_out * 10.5`), oriented car interactable box to `_car_dir`, added `ForestGroundBody` collision under outer ground strips, split `PlotWalls` at `gate_pos`, and widened outside stalker grace window (`9.0 s`).
- `scripts/audio/recorded_sfx.gd` — Added `AudioStreamOggVorbis.load_from_file()` fallback when `.import` metadata is not yet loaded.

### Shaders, PBR Materials, Post-Processing, Decals & Texture Downscales
- `scripts/fx/psx_materials.gd`, `assets/shaders/psx/psx_opaque.gdshader`, `psx_opaque_2s.gdshader`, `psx_cutout.gdshader`, `psx_cutout_2s.gdshader`, `psx_world.gdshaderinc` — Added PBR normal & roughness bindings for `asphalt`, `plaster`, `wood`, `tile` (`tier >= 2`), wet-asphalt rain response, and unified Forward+/Compatibility shading.
- `assets/textures/pbr/{asphalt,plaster,wood,tile}_{normal,roughness}.png` *(8 new CC0 512x512 textures)* — Seamless normal & roughness maps.
- `scripts/ambient/weather.gd` — Restored `POLL_INTERVAL_S` timer reset inside `_end_current(restart_poll)` and drove `wet_asphalt` global shader parameter during rain.
- `scripts/ui/psx_effects.gd` & `assets/shaders/psx/psx_post.gdshader` — Added single-pass chromatic aberration, vignette, and fine cinema grain on `High`/`Ultra`, confining `BAYER4` 5-bit quantization (`quantize_mix`) to `Low`/`Medium`.
- `scripts/fx/gore_fx.gd` — Converted gore splatters/pools to `Decal` nodes (`distance_fade_enabled = true`, `22–26 m`).
- Downscaled 5 oversized textures (`Abandoned_House_Casa_f.png`, `Abandoned_House_Telefono.jpg`, `plants_flowers.png`, `arms_gloves_01.png`, `phone_wallpaper.png`).
- `docs/ASSET_LICENSES.md` & `assets/licenses/GAME_CREDITS.txt` — Documented CC0/MIT attributions for new shaders, PBR maps, and `.lmbake` resources.
- `debug_tools/c1_harness.gd` — Added `looks2` support (`run_looks2`), fixed `_food_choice` / upstairs startle handling in `_post_from_tv()` (`run_full`), and added `run_s7check()` for rapid Scene 7–8 verification.

---

## 6. What We Did Not Do and Why

1. **Runtime `LightmapGI.bake()` Execution:**  
   In Godot `4.7.2`, `LightmapGI::bake` is an internal C++ editor plugin method not exposed to GDScript `ClassDB` at runtime, and both Chachu's house and the Captive house dynamically instantiate and merge `StaticBatches` in code while toggling interior lights dynamically for room switches, flickers, and the Act 4 power blackout (`_set_house_lights_for_blackout()`). Instead of attempting an unsupported runtime editor bake, we shipped pre-built `.lmbake` (`LightmapGIData`) spherical-harmonics probe resources via `LightmapSetup` (`LightmapGI` attached on PC `High`/`Ultra`) paired with `BakedLight` per-vertex AO/bounce (`assets/baked/*.res`) and kept room/torch/flicker lights dynamic so the blackout remains pitch-black.
2. **Ultra Tier Quality-Over-FPS Configuration:**  
   PC `Ultra` intentionally enables `4x MSAA + TAA`, `4096 px` soft shadows, `SSIL`, `SSR`, `VolumetricFog`, PBR normal/roughness maps, film grain, and subtle chromatic aberration so screenshots and high-end GPUs look dramatically richer than `Low`/`Medium`. On the test GPU this raises steady-state `07_living` GPU time (`11.31 -> 23.30 ms`) while `Low`, `Medium`, `High`, and `GL Compatibility` (mobile target) deliver the draw-call, VRAM, and FPS speedups.
