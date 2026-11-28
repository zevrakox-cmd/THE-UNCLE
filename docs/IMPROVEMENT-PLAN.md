# The Uncle: improvement plan (mobile first, premium horror bar)

27 Nov 2026. This is a read-only static review. I did not run the game or Godot. The numbers come from the git log, `docs/PERF_BASELINE.md` (15 Nov, from before the later perf passes), `docs/remake/TEAM-PLAN.md` and `docs/remake/DONE.md`. Re-measure every number on the POCO C75 (Helio G81, Mali-G52 MC2, 1640x720) before and after each item.
Target: a compact Granny-type escape with its own "chilla" identity, running at a stable 30 fps (60 fps on stronger phones) on a 4 GB Android phone, with memory that scales with the device, complete settings, and a menu and settings screens at the modern survival-horror bar. Take the conventions from that class of game, not its look.
Each item lists: **Files** · **Gain** · **Effort** S/M/L · **Risk**.

## 0. Top priorities (in order)
1. **P0 Load stall on phones.** On the POCO, Enter House took 47 s to the first loader callback and the cover was still up at 53 s (AYE-DEV-02). Bake the house, which is built procedurally at runtime, into a saved scene. Split the intro out of `house.tscn`. (§1.5 A1–A3)
2. **P0 Device tiering bugs and RAM scaling.** Fix the GPU tables, add a RAM tier, and run a first-run micro benchmark. (§1.6)
3. **P0 Medium shows blocky textures.** On the Medium preset (the POCO default) the "Filtered 4x" value gives NEAREST filtering. (§1.5 A6)
4. **P1 Lightmaps on phones.** Bake LightmapGI and render it in Compatibility, then remove most of the fill lamps. This is the biggest win for both looks and fps. (§2 G1)
5. **P1 Settings v2.** Categories, a live preview, a description and cost hint per option, and full pad/touch navigation. (§3)
6. **P1 Guest animation.** Move to an AnimationTree with speed-matched locomotion and foot IK, throttled with distance. (§5)
7. **P1 First threat sooner.** Make the Granny loop (the captive house) the heart of the game, with nights, and offer a quick-escape entry. (§4)
8. **P2** Merge the post passes, dedupe textures, a notes archive, scroll screens, and the chilla art layer.

## 1. Mobile performance and RAM

### 1.1 What the systems do today
- `scripts/systems/graphics_settings.gd` (531 lines). Stores everything in `user://video.cfg`. Has 4 presets plus Custom: shadows, AA, texture filter, render scale and PSX level, plus fps cap (30/60/max), view distance and tree distance.
  - Phones are auto-tuned once from `device_tier()`. Its inputs are the GPU name substring, `OS.get_memory_info().physical`, and core count.
  - `phone_preset()` maps tier 0/1/2 to Medium/High/High. Phones never start on Low, because Low is the "Strong PSX" look at 0.5x res with NEAREST filtering.
  - On phones or Compatibility, `mobile_light_budget()` turns off every shadow except the torch (torch shadow on High and up only) and disables sky reflections.
  - It adds `LightBudget`, `DynamicResolution` and, in release, `FpsOverlay` to the root.
  - `mesh_lod_threshold` is 4/2/1/0.5 by tier.
- `scripts/systems/light_budget.gd`. Runs at 4 Hz and keeps the N best-scored omni/spot lights lit: 4/5/6/6 by preset. Score is distance over range, with penalties for being off-frustum and for one occlusion ray. The rest get `light_cull_mask = 0`. Torch, vehicles, lights within 3 m and the group `light_budget_keep` are exempt.
- `scripts/systems/dynamic_resolution.gd`. Runs once a second and steps `scaling_3d_scale` down 0.07 or up 0.04, never below 0.65 of the preset scale. Target is 40 fps on tier 0 and 50 on others, under a 60 cap.
  - It has a "heat" proxy based on FPS only: after 20 s at the floor it drops one lamp, then caps at 30 fps.
  - Commit `5b119f77` measured that the phone is light-bound, not pixel-bound ("halving 3D resolution saved 0%"), so this governor's main knob is weak.
- `scripts/systems/perf_monitor.gd` (autoload `Perf`). F1 or three-finger overlay showing FPS, draws, primitives, memory and a light census. Logs once a second to `user://perf.log` and keeps a spike log (≥33 ms ×3). The budget labels are tuned for Adreno 640/G57 at 60 fps; the POCO (G52 MC2) is weaker.
- Related systems:
  - `perf_tuner.gd`: light distance fade, small-prop culling, camera far 85 m on phones.
  - `occluder_builder.gd`: PC only, because a runtime ArrayOccluder3D crashed Android (SIGSEGV).
  - `static_geometry_batcher.gd`: GDScript mesh merging at load time, 8–18 s on PC in the baseline.
  - `baked_light.gd`: vertex AO, skipped on phones.
  - `lightmap_setup.gd`: Forward+ High and up only.
  - `shader_warmup.gd`: 110 materials on phones.
  - `atmosphere.gd`: tier bundle. SSAO is on for mobile tier 3 but does nothing in Compatibility.

### 1.2 Draw calls and scene size (from the git log)
- House before the tuning (`perf_tuner.gd` header): 1306 meshes, 42 lights (11 shadowed), 1600–4300 draws, 14–30 fps on desktop. Without an occluder: 600–1700 draws.
- `9e1c9bb4` phone path: porch 404→308 draws and 137k→51k triangles; captive house 126k→43k triangles.
- `534dfe1b`: 84 transparent glass draws → 6. Drive in mobile GL: 76 visible draws. Baseline: captive house 554–695 draws on Compatibility (633 raw meshes), and station peaks of 1.6k–7.6k draws before `PerfTuner` runs.
- `scenes/environment/house.tscn` is only 14 KB (56 nodes, 10 omni lights, 2 AreaLight3D). The real house is `House.fbx` (6.2 MB) plus `house_builder.gd` (4502 lines), `room_builder.gd`, `story_quest_director.gd` (6130 lines) and batching, all built at runtime. The same scene also holds `IntroLauncher` (drive, forest, station), so intro and house are resident together.
- Shipped size: `build/android-review/TheUncleReview.apk` is 279 MB, arm64 only, `export_filter=all_resources`.

### 1.3 Textures (all 1735 images and `.import` files scanned)
- 1061 are VRAM-compressed (`compress/mode=2`) and 693 are lossless (665 of those are UI, 16 are story art). All have `high_quality=false`, so phones get **ETC2**, not ASTC. Both `import_etc2_astc` and `import_s3tc_bptc` are enabled.
- Only 2 textures are 4096² (`assets/items/keys/key_*_texture_k1.png`), and both are already limited to 512. Almost everything else is 1K or less, and 186 use `size_limit=512`. **Sizes are fine.**
- **Duplicates are the real problem:** 119 groups and 291 extra byte-identical copies (≈46 MB of source). Examples: `archBrick_albedo.png` ×10, `Metal063_1K` ×8, and one `guest_*_Character_01.png` per Guest clip GLB. Each copy is a separate texture resource, so it adds VRAM, APK size and import time. Many prop GLBs embed a full 1K PBR set (`plank_single.glb` is 4.1 MB).
- Lossless UI and story art: `newspaper_daily_awaz.png` (2.0 MB), `menu_bg_mobile.png`, `phone_wallpaper.png`, polaroids. These are full RGBA in RAM.

### 1.4 Mesh, LOD and occlusion
- All 287 scene imports have `generate_lods=true`, `create_shadow_meshes=true`, `light_baking=1` and also `animation/import=true`, which is wasted on static props.
- Occlusion culling is off on mobile (`project.godot` `occlusion_culling/use_occlusion_culling.mobile=false`, plus the crash guard).
- `visibility_range_end` is used on forest, station and abandoned-house props.
- `max_lights_per_object.mobile=8`. In Compatibility each extra light that touches an object is another pass, so roughly draws ≈ objects × (1 + lights).

### 1.5 Changes to hold 30–60 FPS on a 4 GB phone
- **A1 P0: bake the procedural house offline.** Add an editor tool (pattern: the `bakelight` harness mode) that runs `house_builder`, `room_builder`, `house_collision_builder`, `StaticGeometryBatcher`, navmesh and occluder build once. It saves the result as `assets/baked/house_built.scn` with meshes merged by material and room; runtime then just instances it.
  - Files: `scripts/systems/house_builder.gd`, `house_model_setup.gd`, `static_geometry_batcher.gd`, `captive_chapter.gd:454` (the same treatment for the captive house).
  - Gain: removes most of the 8–18 s GDScript batching and the 2.1 s `_ready` chain. Expect tens of seconds less on the POCO.
  - Effort: L. Risk: Med (story code looks up nodes by name; keep names and groups).
- **A2 P0: split the intro from the house.** Make `scenes/cinematics/` a standalone scene: station, drive, forest. Free it, then threaded-load the house behind the porch fade (`loading_screen.gd` already uses `load_threaded_request`).
  - Files: `house.tscn` (`IntroLauncher`), `intro_launcher.gd`, `station_opening.gd`, `jungle_road.gd`.
  - Gain: peak RAM and VRAM no longer hold forest, station and house at once (est. −80–150 MB). Shorter first load.
  - Effort: M. Risk: Med (saves restore stage 0 at the porch).
- **A3 P0: shader permutations.** There are 274 `StandardMaterial3D.new()` call sites in scripts, and Compatibility has no shader baker or ubershader.
  - Build a shared material library (`res://assets/materials/*.tres`, keyed by look) and reuse it.
  - Run `shader_warmup.gd` over permutations, not instances (the baseline found instance-level dedup). Run it during the drive and the studio splash.
  - Gain: fewer compile stalls (baseline: 4–10 s hitches at captive entry) and better batching. Effort: M. Risk: Low.
- **A4 P1: multi-knob governor.** On a light-bound GPU, resolution is the weakest knob. Change `_evaluate_fps` to step through:
  1. the lamp budget (−1 at a time down to 3),
  2. torch shadow off,
  3. rain sheets and particles,
  4. then 3D scale,
  5. then the 30 fps cap.

  Make the target either a stable 30 or 60. A 40–50 fps target on a 60 Hz panel judders; 40 only makes sense on 120 Hz.
  - Files: `dynamic_resolution.gd`, `light_budget.gd`, `graphics_settings.gd`. Gain: steadier frames and less heat. Effort: M. Risk: Low.
- **A5 P1: room visibility instead of occlusion.** A Granny-sized house suits manual cells. Tag the room roots, and when the player is in room R, show R plus the rooms behind open doors (signals from `house_door_rig.gd`). Optionally retry a *baked* `OccluderInstance3D` saved in the scene. The crash happened with a runtime-built one.
  - Files: `occluder_builder.gd`, new `scripts/systems/room_visibility.gd`.
  - Gain: indoor draws roughly halved (est. 300 → 150). Effort: M. Risk: Med (pop-in through doorways, so use generous portals).
- **A6 P0: texture filter bug.** In `apply_texture_filter`, tier 1 with `tex=1` ("Filtered 4x", which is the Medium preset value) keeps `NEAREST_WITH_MIPMAPS`. So budget phones show pixelated texels, against the "PSX off by default" decision. Use LINEAR_WITH_MIPMAPS on Medium. On Mali G5x, cap anisotropy at 2x or off.
  - Files: `graphics_settings.gd:351-382`. Effort: S. Risk: Low.
- **A7 P1: dedupe textures and GLB materials.** Run a script (the hash scan above) that rewires the duplicates to one canonical file, and set GLBs to external textures and materials (`_subresources` in `.import`). Pack roughness, metal and AO into one ORM texture at 512.
  - Gain: −46 MB source, a smaller APK, less VRAM when props share sets. Effort: M. Risk: Low.
- **A8 P1: Guest clip loading.** `guest_ai.gd:3090` `_load_enemy_clip` *instantiates six full character GLBs*, each with its own mesh and texture, just to copy their animations. Save the clips once as `.tres` or an `AnimationLibrary` (like `assets/animations/retargeted/`) and load only that. Set `animation/import=false` on static props.
  - Gain: load time and RAM. Effort: S. Risk: Low.
- **A9 P1: post passes.** `WorldBrightness` (a screen-texture canvas pass), the `psx_effects` CanvasLayer and the menu storm each read the screen. On Mali, every `hint_screen_texture` costs a full-screen copy. Merge brightness, grade, vignette and grain into one pass, or move brightness into `Environment.adjustment` / tonemap exposure where Compatibility supports it in 4.7. Skip the pass entirely when its values are neutral.
  - Files: `graphics_settings.gd:469`, `scripts/ui/psx_effects.gd`. Effort: S–M. Risk: Low.
- **A10 P2: physics and CPU.**
  - Enable `physics/common/physics_interpolation` and use 30 Hz ticks on the Low tier.
  - Remove the legacy autoloads `NGPlus`, `Challenge`, `Leaderboard` and `ModLoader` (flagged in `docs/GAP_LIST.md`).
  - The autoload `_mcp_game_helper` points into `addons/godot_ai`, which every preset's `exclude_filter` excludes. Exports will log a missing-autoload error, so drop it from release builds.
  - Effort: S. Risk: Low–Med (interpolation needs camera and car checks).
- **A11 P2: budgets in `perf_monitor.gd`.** Retune the RED/OK labels for the G52 MC2 at 30 fps: ≤200 draws including light passes, ≤80k primitives, ≤4 lit lights per object, `RENDER_VIDEO_MEM_USED` ≤300 MB. Log `OS.get_memory_info().available` too. Effort: S.

### 1.6 Picking settings from device RAM and GPU
Today, RAM only matters below 3.6 GB, and nothing in the game scales with memory. The GPU table has false "high" matches:
- `"mali-g71"` and `"mali-g72"` hit the 2016–17 Bifrost parts, such as the G72 MP3 in Helio P60/P70 4 GB phones.
- `"adreno (tm) 7"` also catches the entry-level Adreno 702/710.

Proposed `device_profile()` in `graphics_settings.gd`, called at first run and after an app update:
```
var m := OS.get_memory_info()                       # physical, free, available, stack (bytes)
var phys := m.physical / 2.0**30; var avail := m.available / 2.0**30
mem_tier = 0 if phys < 3.5 or avail < 1.0 else (1 if phys < 5.5 else 2)   # 3 GB / 4 GB / 6 GB+
gpu_tier = table(RenderingServer.get_video_adapter_name(), get_video_adapter_vendor(), OS.get_processor_name())
bench    = 2 s off-screen draw of the menu hallway at 0.7 scale during first_run.gd -> ms/frame
preset   = min(gpu_tier, bench_tier); budgets keyed by mem_tier (below)
```
- Use exact model tables: Mali-G52/G57/G51, Adreno 5xx/610/612/613/702 → Low/Medium. Mali-G68/G610/G615, Adreno 618–644/710 → Medium/High. Mali-G710+/Immortalis, Adreno 650+/730+, Xclipse → High.
- Keep the `as_tier=` harness argument.
- **Memory-scaled budgets.** These are read by the systems rather than spread across presets:

| knob | 3 GB (lean) | 4 GB (standard) | 6 GB+ (rich) |
|---|---|---|---|
| normal and ORM maps | stripped after load (refcount frees them) | 512 | as imported |
| intro kept resident after porch | no | no | optional |
| shader warm-up cap | 60 | 110 | 160 |
| Guest/actor clip libraries | idle, walk, run, grab only | all | all |
| inventory 3D preview | 256 px, no MSAA | 384 px | 512 px |
| rain sheets / particles | 1 / low | 2 / med | full |
| reflection probes | 0 | 0–2 (baked once) | 5 |
| view / tree distance default | Near / Short | Normal / Medium | Far / Full |

- Re-check `available` on `NOTIFICATION_APPLICATION_FOCUS_IN`. If it falls under 0.6 GB, drop one rung for the session and log it.
- Show the result in Settings: "Recommended for this device: Medium (Mali-G52 MC2, 4 GB)".
- Effort: M. Risk: Low. Verify the tables against real `get_video_adapter_name()` strings from testers.

## 2. Graphics wins that are cheap on mobile
- **G1 P1: LightmapGI on phones.** Compatibility renders lightmaps in 4.3+. Bake the two houses on PC and swap `LightmapGIData`. Bake indirect light, AO and the static lamps; keep the torch, flicker lamps and blackout lamps dynamic. Swap one lightmap for the blackout state (a second, low-res `.lmbake`). LightmapGI probes light the Guest and actors for free.
  - Then drop most of the "practical warm fill lights" that `story_quest_director.gd:394` adds (the living room had 35 omni lights).
  - Files: `lightmap_setup.gd` (`is_enabled` is Forward+ only), `baked_light.gd`, `story_quest_director.gd`.
  - Gain: corner contact shadows, warm bounce and fewer light passes. Better looks and fps at once. Effort: L. Risk: Med (bake time, UV2 on props: `light_baking=1` is already set).
- **G2 P1: vertex AO on phones without subdivision.** Bake AO on the original vertices (or as a 256² AO lightmap) instead of skipping it. Effort: S. Risk: Low.
- **G3: blob contact shadows.** One soft quad under the Guest, actors and big props (phones have no character shadows) or a drop shadow from the torch direction. Effort: S.
- **G4: fake volumetrics.** Additive light-shaft cards with depth fade (the depth texture is already enabled) at windows, the torch cone tip and lamps. Ground-mist cards on a noise texture. Effort: S–M.
- **G5: one grade pass.** A single LUT, with a "chilla" palette of soot, turmeric and dried henna red, plus vignette and grain in one pass (A9). It replaces `adjustment_*` and scanlines. Effort: S.
- **G6: glow on tier ≥1 phones.** Glow is cheap in Compatibility at low levels. Use emissive diyas, the TV and the fridge light as hero glows. `atmosphere.gd:141` currently requires tier ≥2 on mobile. Effort: S.
- **G7: wet and gloss surfaces.** Use a baked cubemap or matcap per house instead of SSR and runtime probes. Keep `reflection_probes.gd` for PC. Effort: S.
- **G8: chilla art layer.** Hero props with their own art: 40 soot-and-chalk tally marks of the chilla, knotted thread on the door frames, diya lamps, charpai and sandooq, taweez on the bed. These are high-quality 1K albedo + ORM decals, so they are cheap. Aftermath decals already use `decal_fallback.gd` quads. Effort: M. Risk: cultural review (Zainab lane).

## 3. Menu, settings and scrolling screens

### 3.1 Today
- `scenes/ui/main_menu.gd` (898 lines) builds everything in code: a left column in `IMFellEnglishSC` serif with a red focus rule, and footer fades.
  - Backdrop: a live 3D house diorama on PC (`menu_house_diorama.gd`) and a still plate `menu_bg_mobile.png` on phones, plus `menu_storm.gd` rain and lightning.
  - Overlays: Choose Night (difficulty + voices), Credits (a manual `ScrollContainer` reading `GAME_CREDITS.txt`), Endings (an `HFlowContainer` of cards), Quit. Fade-in is 1.2 s.
- `scripts/ui/settings_menu.gd` (624 lines): 6 tabs (DISPLAY, AUDIO, GAMEPLAY, ACCESS, CONTROLS, LANGUAGE) with rows built by `_toggle`, `_slider` and `_option` and an optional description *inside* the row.
  - Graphics options (preset, shadows, AA, filtering, scale, distances) have **no description and no cost information**, and they are mixed with display and PSX rows.
  - There is no preview, and no confirm or revert for window mode or resolution.
- Other screens: `end_credits.gd` (title cards, a 42 px/s roll, tap for 5×), `ending_card.gd`, `police_report.gd`, `pause_menu.gd`, `modal_focus_navigation.gd`. **There is no notes or journal archive.** Read notes cannot be re-read.

### 3.2 Redesign steps toward the premium bar
1. **S1 Screen router (M, Low).** New `scripts/ui/screen_router.gd`: a stack of screens with push and pop. It owns:
   - transitions: 200–280 ms fade with a 12–24 px slide, ease-out cubic;
   - focus memory per screen;
   - one Back path for Esc, the B button and Android Back;
   - a bottom prompt bar with glyphs that follow the last device: "A Select · B Back · LB/RB Category" on pad, icons on touch.

   Move the main-menu overlays, settings, pause, credits and endings onto it.
2. **S2 Title backdrop (M, Low).** Render a 2560×1440 key art of the real house at Ultra on PC: hall, stair, a diya, chilla tally marks. Ship it ETC2-compressed, not lossless.
   - Split it into 3 parallax layers with slow drift (≤6 px), plus an animated diya flicker card, rain-on-glass, and a dust card.
   - On PC the live diorama stays optional.
   - **New Game** pushes the camera into the plate (scale 1→1.08, 0.9 s) and crossfades into the loading screen.
3. **S3 Menu column (S).** Keep the left-aligned serif. Focus mark: an ink-bleed underline that animates in at 150 ms with a 1-step letter-spacing tighten. Disabled Continue shows the reason ("No save yet"). Show the version and studio small, at bottom left.
4. **S4 Settings v2 (L, Low–Med).** Replace the hand-built rows with a data-driven schema: `data/settings_schema.json` or `SettingDef` resources with `id, category, type, values, default, desc, cost, preview, applies (now / next load / restart), platforms`.
   - Layout: categories on the left (Graphics, Display, Audio, Controls, Touch, Accessibility, Language, Gameplay). The option list sits in the middle. The preview pane is on the right; on phones it sits above, collapsible.
   - A one-line description bar at the bottom updates on focus.
   - **Preset row.** Shows "Recommended: Medium for this phone" (§1.6). Each detail option carries a cost tag: `GPU ●●○`, `VRAM +40 MB`, `Battery`. Use a "Custom" badge. Reset per category.
   - **Live preview.**
     - Graphics on PC: a 480×270 `SubViewport` of a fixed hallway shot.
     - Graphics on phones: pre-rendered A/B stills per value (no extra 3D cost), swapped with a crossfade.
     - Brightness: the existing calibration symbols. Audio: a sample per bus. Subtitles: a sample line at the chosen size and language (Urdu Nastaliq line height). Touch: a mini HUD-layout editor. FOV: a frustum sketch.
   - **Safety.** Window mode and resolution get "Keep these settings? 10 s" with revert. Options that apply at the next load say so.
   - **Navigation.** Full D-pad and stick navigation; LB/RB switch category; sliders step 5% and hold to accelerate. Touch rows stay ≥48 dp with a swipe between categories. No mouse-only controls.
   - Files: `settings_menu.gd`, `graphics_settings.gd` (expose `COST` and `DESC` tables), `accessibility.gd`, `mobile/extra_prefs.gd`.
5. **S5 Shared ScrollScreen (M, Low).** One component for credits, endings, notes and the police report:
   - eased auto-scroll, drag or flick with inertia, right-stick and D-pad scrolling;
   - fade masks top and bottom, sticky section heads;
   - a position memory, and "hold to speed up".

   The credits roll syncs to the ending theme. Endings use cards with locked silhouettes and a one-line hint once a neighbour ending has been found.
6. **S6 Archive / Notes screen (M, Low).** Tabs for Notes, Photos, Tapes and Case file. Reading view: a paper texture, an EN/Urdu toggle, a read-aloud button (`authored_note.gd` already has the voice), and "new" pips. Files: new `scripts/ui/archive_screen.gd`, `scripts/lore/*`, `save_manager.gd` (flags already record what has been read).
7. **S7 Loading screen (S).** A tip or note excerpt over the blurred key art and a real progress bar. Keep `loading_screen.gd`'s `load_pending` gate.

## 4. Gameplay loop gaps against a Granny-type game
Source: TEAM-PLAN and DONE. Only the station pay objective (TAH-WIN-01) and the POCO title/menu (AYE-DEV-02) are runtime-verified. Everything after is source-only or blocked.

**Broken or unverified blockers.**
- **P0:**
  - TAH-M1-05 / AYE-DEV-02: the 47 s POCO stall (§1.5 A1–A3).
  - TAH-M1-02: Pause **Load Last Checkpoint** failed on the stock build. The reader fix in `cb07decf` is untested.
  - TAH-M1-03: the route after the pump is unproven. The automated run stopped at the pump fascia.
- **P1:**
  - HIR-M1-01 / TAH-M1-04: an already-open fridge door and its ray after Continue.
  - AYE-M1-03: two-finger driving and drive Pause/Back are source-only.
  - TAH-M3-01: none of the 5 endings is replayed on the current build.
  - AYE-M2-01: no sustained-performance traces on a phone.

**Design gaps** (Granny's loop is: wake → explore → noise brings the hunter → hide → catch costs a day → many multi-step exits):
- **L1 P1: time to first threat.** Station, drive, dinner, TV and police all come before the escape. The pay objective alone appeared at 105 s, and GAP_LIST D notes no scare in the first 10+ minutes. Do three things:
  - aim for a first real threat within 5 minutes;
  - make the drive and station skippable after the first finish;
  - add a main-menu **"Chilla Nights"** mode that starts in the captive house.

  Files: `story_quest_director.gd`, `captive_chapter.gd`, `main_menu.gd`. Effort: M. Risk: Med (story pacing; Zainab's lane).
- **L2 P1: nights as the life system.** The captive house already has 3 catches = bad ending, plus `hunter_memory.on_night`. Make each catch an explicit **night**: a short card "Night 2 of 5", house state kept, the item he takes moved. Use 5 nights on Normal and 3 on Hard, and drop the extra lives on the hardest difficulty. Files: `captive_chapter.gd:640-680`, `escape_house.gd`. Effort: S–M.
- **L3 P1: the chilla mechanic.** The Uncle keeps a 40-day chilla: lamps and knots placed around the house. Snuffing a diya or cutting a knot:
  - makes noise,
  - enrages him (a faster search for 30 s),
  - but disables his "sense" in that room, so hiding there is safer.

  This gives the game a Pakistani signature that also works as a real system. Files: `escape_items.gd`, `hunter_director.gd`, `guest_behavior.gd`. Effort: M. Risk: cultural review.
- **L4 P2: noise readability.** Add creaky floor tiles, dropped and thrown items, door slam vs ease, and an optional noise ring HUD (`Game.emit_noise` exists). Effort: S–M.
- **L5 P2: hiding variety.** Under the charpai, in the sandooq, in the almirah, behind a curtain, each with a peek view and hold-breath (already exists). Effort: M.
- **L6 P2: exits and traps.** There are gate, side door, car and police routes. Add one more short route (roof or water tank) and 1–2 traps (a bucket of water, glass on the floor) using `captive_traps.gd`. Keep the chains at 2–3 steps. Effort: M.
- **L7 P2: catch flow.** A ≤4 s catch cinematic, skippable after the first time, then the night card; never a black screen longer than 2 s. Files: `guest_ai.gd` catch path, `ending_sequences.gd`. Effort: S.

## 5. Animation and AAA feel on mobile

### 5.1 Today
- **Guest/Uncle** (`guest_ai.gd:3060-3310`): one `AnimationPlayer` with crossfades (0.22 s).
  - Clips: retargeted Mixamo `.tres` in `assets/animations/retargeted/` (idle, walk, run, crouch idle/walk, hit, open_door, pick_up, sit, talk, stand_up). It also has its own `guest_grab` and `guest_attack` GLBs.
  - `_bake_zeroed_hips` removes root motion: everything plays in place, and `speed_scale` follows `uncle_gait.step_scale()`.
  - Procedural layers, all `SkeletonModifier3D`: `head_look.gd` / `hunter_head_look.gd` (LookAtModifier3D: chase, search sweeps, "feels you" glances), `uncle_gait.gd` (limp, tilt, burst), `uncle_posture.gd`, `hunter_body.gd`, `hunter_breath.gd`, and `face_rig.gd` (jaw and expression blend shapes).
- **Actors:** `officer_actor.gd` (Farhan and the attendant: stand/idle/walk retargeted, with the hips rotated 90° to fix the lying-down export), `actor_acting.gd` (breathing, glances, speech gestures), `dinner_pose.gd`, `sleep_pose.gd`, `pose_fade.gd`.
- **Player:** `player_controller.gd` with `arms_rig` (grab_R/L, relax, rest, guard_idle), `viewmodel_grip.gd`, `fp_hide_bones.gd`, `player_body.gd`. Camera feel: `camera_shake.gd`, head-bob (a setting), `fear_breath.gd`. Doors: `door_open/close*.glb` plus `house_door_rig.gd`.
- **Missing:** an AnimationTree (none in the project), blend spaces, root motion, foot IK, hit and react variety, interaction hand IK, and animation LOD or update throttling (no `callback_mode_process` or visibility gating anywhere).

### 5.2 What to add
- **N1 P1: Guest AnimationTree (M, Med).**
  - A state machine: Idle, Locomotion (BlendSpace1D walk↔run keyed on *real* velocity, synced), Search (look-around one-shots), Chase, Grab, Attack, Stagger (gun hit, `gun_system.STAGGER_SECONDS`), DoorOpen, Hide-check.
  - Transitions of 0.15–0.3 s with an ease curve. Keep the procedural modifiers after the tree.
  - Matching speed to the blend kills foot sliding, the most visible "cheap" tell.
- **N2 P1: root motion for one-shots (M).** Grab, door open, stagger and hide-pull use `root_motion_track` and `get_root_motion_position()` to move the body. Locomotion stays in place with its speed matched.
- **N3 P1: foot and hand IK (M, Med).** Two-bone IK modifiers on the legs (the SkeletonModifier3D IK nodes in 4.6+; check the class names in the 4.7 docs). Raycast at 15 Hz for stairs and thresholds (A18 stair dip exists). Pelvis offset = the lower foot. Do the same for hand IK on door handles and the grab (player wrist).
- **N4 P2: eyes and face.** Saccades and blinks on `face_rig.gd` at 10–15 Hz. The eyes lead the head by about 120 ms in `head_look.gd`. On phones Low, keep jaw only.
- **N5 P2: hit and react and secondary motion.** Directional flinch (front/back), a door-bash, a stumble on the trap. Use SpringBoneSimulator3D for his kurta hem and shawl, off on Low.
- **N6 P2: mocap quality pass.** Replace the generic Mixamo idle, walk and run with captured or keyed clips for his limp, so the gait is in the data and `uncle_gait.gd` only adds a little. Use a CC0 or own capture (check `docs/ASSET_LICENSES.md`). Effort: L.
- **N7 P2: camera feel.** Hide-in camera with a lean and a breath sway. Catch camera framed on his face (≤4 s). A low-pass on the look input when hiding. A very slight FOV breathing when chased. Keep Reduce Motion support.

### 5.3 Cheap mobile techniques
- **Animation LOD.** Based on distance and on-screen state (a `VisibleOnScreenNotifier3D` or a frustum test):
  - <8 m: full rate with IK;
  - 8–20 m: tree at 30 Hz with IK off;
  - >20 m or off-screen: `callback_mode_process = MANUAL` with `advance()` at 10 Hz and the modifiers' `active = false`.

  The Guest is often heard but not seen, so off-screen him costs almost nothing.
- **Bones.** On Low, strip the finger and face bones (skeleton profile / bone map on import) and keep jaw only. Keep skin weights at 4. Reuse one AnimationLibrary resource across actors on the shared retarget rig.
- **Lighting for characters.** Baked lighting plus LightmapGI probes (G1) instead of runtime GI. Blob shadows (G3) instead of shadow maps.
- **Geometry.** Impostor cards for the forest and colony beyond 40 m (`jungle_road.gd` already culls with `visibility_range_end`). Keep the auto-LODs and raise `mesh_lod_threshold` on Low.
- **Texture streaming.** Godot 4.7 has none, so use budgets per scene: unload the intro (A2), the RAM tiers (§1.6), ORM packing (A7).

### 5.4 Heavy AAA feature → lightweight mobile alternative with the same look
| AAA feature | Mobile replacement | Where |
|---|---|---|
| Volumetric fog / god rays | shaft and mist cards with depth fade, height fog | G4, `atmosphere.gd` |
| SSAO / SSIL / real-time GI | lightmap AO + indirect, vertex AO, LightmapGI probes | G1, G2 |
| Many shadowed lamps | torch-only shadow, baked lamp shadows, blob shadows | `graphics_settings.gd`, G3 |
| SSR / real-time reflections | baked cubemap or matcap gloss, `UPDATE_ONCE` probes on PC | G7 |
| Decal blood / grime | textured quads (`decal_fallback.gd`) or vertex-colour masks | already present |
| Shader-based gore/wetness | albedo-swap decals and pre-authored wet masks | `gore_fx.gd` |
| Film post (DOF, motion blur, CA) | one LUT + vignette + grain pass, camera shake | A9, G5 |
| Cloth and hair sim | spring bones at 30 Hz, off on Low | N5 |
| Full mocap face | blend shapes at 15 Hz, jaw only on Low | N4 |
| Dense crowds and foliage | MultiMesh plus impostors and distance cull | `jungle_road.gd` |

## 6. How to prove each item
- Run the same build and commit on Windows and on the POCO, in isolated QA saves (TEAM-PLAN rules).
- Capture `perf.log` over 3 minutes each at the porch in rain, the living room, the captive chase and the inventory. Record median, p95 and worst frame, draws, `RENDER_VIDEO_MEM_USED` and `available` RAM.
- Pass criteria:
  - load from Enter House to first input ≤15 s on the POCO;
  - a sustained 30 fps p95 ≤36 ms on Medium;
  - no thermal step-down within 10 minutes;
  - RAM and VRAM within the §1.6 table.
- UI: pad-only, touch-only and keyboard-only passes on every screen. Urdu layout at 1640×720.
