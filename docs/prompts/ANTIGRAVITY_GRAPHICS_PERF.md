# Antigravity task (recommended model: **Orchestrator Argon**; use Opus 5.5 only for a stuck engine bug)
# THE UNCLE - graphics quality, performance and optimisation pass

You are working in `G:\Games For Playstore\the-uncle`, a Godot **4.7.2** GDScript first-person horror game (PS1-inspired,
set in Pakistan) shipping on **Android (paid)** and **PC**. Reply in English.

## Hard rules
- Godot binary: `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe`. **Only one Godot process at a time**
  (check the process list first). Never open the editor while a harness run is going.
- Do NOT commit. Do NOT touch `default_bus_layout.tres`. No API keys in files. Never send personal data anywhere.
- Every asset must be CC0 / MIT (CC-BY with credit), logged in `docs/ASSET_LICENSES.md` + `assets/licenses/GAME_CREDITS.txt`.
- Renderers: PC = **Forward+** (falls back to Compatibility on old GPUs), phones = **GL Compatibility**
  (`project.godot` `renderer/rendering_method(.mobile)`). Quality tiers 0 Low / 1 Medium / 2 High / 3 Ultra
  (`scripts/systems/graphics_settings.gd`); the PS1 look is strong only on Low.
- Read first: `scripts/systems/atmosphere.gd` (sky, fog by area, bloom, grade, SSAO/SSIL/SSR/volumetric fog by tier),
  `assets/shaders/night_sky_real.gdshader`, `scripts/systems/graphics_settings.gd`, `scripts/systems/static_geometry_batcher.gd`,
  `scripts/systems/baked_light.gd`, `scripts/systems/reflection_probes.gd`, `scripts/systems/perf_tuner.gd`,
  `scripts/systems/perf_monitor.gd`, `scripts/fx/psx_effects.gd`, `scripts/world/street_lights.gd`, `docs/GAP_LIST.md`.
- Test harness (no editor needed): `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout N --args <mode> [tier]`
  - `parsecheck` (compile), `looks2 low|medium|high|ultra` (8 fixed views + screenshots in `evidence/shots/look_<tier>_*`),
    add `--method gl_compatibility` to see the phone renderer on PC, `full` (20 min play-through, must end with
    `[C1-RESULT] failures=0 actual_ending=true`), `secretcheck`, `c3`. Console: `evidence/shots/<name>.console.txt`
    (`[Perf ...] fps= frame= draw= verts= vram= lights=` and `[RenderCost] CPU= GPU=` lines).

## Goal
The same game must look clearly better on every tier and run better: PC Ultra "crazy good", PC Low and a Mali-G52
phone (3 GB RAM, Medium) smooth. Measure before and after; never trade a crash or a visual regression for numbers.

## 1. Measure first (write `docs/PERF_BASELINE.md`)
Run `looks2` on all four tiers (Forward+) and `looks2 medium --method gl_compatibility`; record per view fps, draw calls,
vertices, VRAM, GPU ms. Find the worst 10 costs (the arrival at the station logged 7600 draws during loading; the
captive house 400-1300 draws with 6-7 visible lights).

## 2. Performance / optimisation
- Draw calls: MultiMesh for repeated foliage / rubbish / grass (the jungle road scatter `scripts/cinematics/jungle_road.gd`,
  the captive yard), visibility ranges (HLOD-style fade) on small props by tier, check the static batcher actually merges
  the colony and the captive house (and that nothing it merges loses collision or the ground-hole shader of the cellar,
  `scripts/world/cellar_world.gd cut_ground_hole`).
- LOD: confirm imported meshes have LODs (glTF import `generate_lods`), tune `mesh_lod_threshold` per tier.
- Lights: per-tier light budget (shadowed lights on PC High/Ultra only), omni ranges trimmed, no shadows on phone tiers
  except the torch on High; `limits/max_renderable_lights` sane for Forward+.
- Shadows: atlas sizes / soft filter per tier, directional distance and splits for the outdoor scenes.
- Textures: VRAM audit, mip / filter / compression (ETC2/ASTC on phones), downscale anything >1024 that is never seen close.
- Scripts: remove per-frame `find_children` / `get_nodes_in_group` in `_process` (cache), throttle ticks.
- **Investigate the Forward+ engine error** `BUG, indexing did not unpair geometries from light` (about 68 per
  play-through; first seen when PC switched to Forward+). Find which lights trigger it (lights freed / reparented /
  scenario changes - e.g. `lighting_pass.gd` removing lights, the static batcher, `story_quest_director`
  `_set_house_lights_for_blackout`) and stop it at the source (e.g. hide instead of free, or free deferred).

## 3. Graphics quality (by tier)
- PC High/Ultra: **LightmapGI** for the static interiors of Chachu's house (Briar Lane) and the captive house - baked on PC
  (Forward+ can bake), shipped as `.lmbake` resources, used on every tier where it is cheaper than the current per-vertex
  AO (`baked_light.gd`); keep dynamic lights for the torch, flickers and the story's blackout.
- Materials: PBR roughness / normal maps on the big surfaces (floors, walls, asphalt, wood) where CC0 textures exist
  (ambientCG / Poly Haven, 1K for phones, 2K PC); wet-asphalt roughness on the roads when it rains (`scripts/ambient/weather.gd`).
- Decals (Forward+ / Compatibility 4.7 supports them): dirt, stains, water marks, blood trails instead of geometry where better.
- Foliage: a wind sway vertex shader for trees / grass (cheap), distance fade.
- Post: keep the atmosphere.gd stack; add film grain + subtle chromatic aberration + vignette in the existing post pass
  (`psx_effects.gd`) for High/Ultra, never stacked twice.
- Night exteriors: moonlight directional light angle matching the moon in the sky shader (`moon_dir`), soft shadows.
- Keep the look consistent between Forward+ and Compatibility (Compatibility shades in sRGB: see how atmosphere.gd and
  the sky shader convert).

## 4. Deliver
`docs/GRAPHICS_PERF_REPORT.md`: before / after numbers per tier and renderer, screenshots side by side
(`evidence/gfx_pass/index.html`), what changed (file list), what you did not do and why. Finish with `parsecheck`,
`looks2` on all tiers + compat, and one `full` run (`failures=0 actual_ending=true`).
