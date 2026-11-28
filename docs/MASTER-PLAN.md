# The Uncle: master plan (single source of truth)

28 Nov 2026, branch `feature/phase-c-gameplay-quality`, head `13c473af`. This file replaces nothing: it merges and dedupes
`docs/IMPROVEMENT-PLAN.md`, `docs/research/01..10-*.md` and `docs/remake/TEAM-PLAN.md`, and from now on it wins where they
disagree. Those files stay as the evidence behind each item. Written from a static read of docs and source. Nothing was run.
Anything marked **(verify)** has not been confirmed in code, the 4.7 docs or on a device.

## 1. Goal and definition of done

**Goal.** A compact, Granny-type house-escape horror game with its own Pakistani "chilla" identity (40-day vigil lamps,
knotted thread, soot tally marks, taweez, diyas). It is mobile-first and has to hold an even 30 fps on a 4 GB Android phone
(POCO C75: Helio G81, Mali-G52 MC2, 1640x720), with 60 fps as an option on stronger phones. Memory use scales with
device RAM. Menus, settings and character motion should be as polished as current AAA survival horror (the Resident Evil
Requiem class), taking only that class's conventions, never its look. Every heavy AAA feature gets a lightweight mobile stand-in
with the same intent. The screen effects are clean (PSX/CRT were removed in `e3a54b9b`) and nothing stutters.

**Done means all of the following, measured on the POCO C75 with the release AAB:**
- From Enter House to the first input in 15 s or less. No frame over 100 ms after the loading cover lifts. No ANR.
- A 10-minute route on Medium: p95 frame 36 ms or less, p99 50 ms or less. After 30 minutes the fps is at least 90 % of the
  fps at 5 minutes.
- PSS (`dumpsys meminfo`) of 1.2 GB or less at every scene, and no lmkd kill in a 30-minute session with one app switch.
- Every ending can be reached with genuine input, with no soft-lock in 200 seed sweeps. Continue and Load Last Checkpoint
  restore every stage.
- Every menu works by pad only, touch only and keyboard only, in EN and UR. Every setting explains itself and shows its default.
- The AAB is signed with an upload key and its base is 200 MB or less. It passes Play pre-launch, and the closed test runs
  for 14 days with 12 or more testers.

## 2. Status snapshot

| Area | State | Evidence |
|---|---|---|
| Enter House stall | **Partial.** The worst frame went from ~2 s to ~0.17 s, measured headless on PC. One ~170 ms switch frame and ~10 frames of 35-64 ms remain. GPU shader compile time and the phone have never been measured. | `64a9e35a` (threaded start-up reads), `ca53f526` (props sliced), `b6e2f7f1` (drive sliced), `1b63cee6` (collision, forest road, station sliced), `17810d69` (batcher and late passes sliced), `13c473af` (old scene freed a frame early) |
| Windows shaders | Done. The Review export bakes them. | `5c4ef34e` |
| PSX/CRT effects | **Removed**, together with their settings. Leftover: `apply_texture_filter` still uses NEAREST on Low and on Medium "Filtered 4x". | `e3a54b9b`; `scripts/systems/graphics_settings.gd:313-323` |
| Title menu | Done (horror look, Urdu focus rule, phone title on debug PCs). The settings, overlays and pause screens are still "app" boxes. | `e2a1d9f5`, `e999ec41` |
| Opening drive | Wipers stay on the glass. The road verge blend and the grass colour map ship. | `524da247`, `a04bc9d7`, `e75f1413` |
| Guest fairness | A catch needs a clear line to a player who is not hidden or safe. | `3e05b5b8` |
| Audio | Captive barks duck under story lines. The bus layout path is explicit. | `aac90f72`, `02a419ff` |
| Runtime-verified gates | Only TAH-WIN-01 (Windows through the pay objective) and AYE-DEV-02 (the POCO, only as far as title/menu, on an older build). | `docs/remake/TEAM-PLAN.md`, `DONE.md` |
| Phone performance | **Unmeasured.** Every fps and draw figure comes from a PC or an emulator. The last POCO run hit a 47 s Enter House stall (old build). | research 01 §1 |
| Lighting | All real-time. `assets/lightmaps/*.lmbake` are 385-byte placeholders. | research 06 §1 |
| Release | Debug keystore, a dead autoload, no privacy policy. The last AAB (`build/the-uncle-m4b.aab`, 12 Nov) was 114 MB. The Review APK is 279 MB. | §3 |

## 3. Release blockers (all must be closed before any Play upload)

| ID | Blocker | File | Fix | Check |
|---|---|---|---|---|
| RB-1 | Release signing uses `user://debug.keystore` / `androiddebugkey` / `android` | `export_presets.cfg:47-57` (and the second Android preset at :154) | Generate an upload key, enrol in Play App Signing, take passwords from `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars, and blank the passwords in the cfg | `apksigner verify --print-certs` shows the upload cert, and `git grep -n password export_presets.cfg` shows no secret |
| RB-2 | Autoload `_mcp_game_helper` points into `addons/godot_ai/`, which every preset's `exclude_filter` strips | `project.godot:43` | Remove it from `[autoload]` and add it at runtime only in debug builds (`OS.is_debug_build()` plus a file-exists check), or keep it in a separate editor-only override | A headless run of the exported pack logs no "autoload" error, and the boot log is clean |
| RB-3 | AAB size | `export_presets.cfg` exclude_filter | Exclude `assets/audio/voice_final/en_dg/*`, `assets/audio/voice_or/*` and legacy `assets/audio/voice/*` (verify unused), then build and measure | Base module 200 MB or less, as reported by bundletool `get-size total` |
| RB-4 | ANR and stalls | `scripts/ui/loading_screen.gd`, `scripts/systems/game_manager.gd`, `scripts/cinematics/intro_director.gd:2244` (synchronous `change_scene_to_file`, verify it is still on the live path) | P0-01 to P0-03 | No main-thread block of 1 s or more on the POCO. Play vitals ANR rate under 0.47 % |
| RB-5 | Privacy policy and store forms | Play Console (owner) | Host a policy (no data collected), and fill in Data Safety, IARC (horror/gore, expect 16-18), target audience 18+ and Ads = none | Console policy status is green |
| RB-6 | Closed testing | Play Console (owner) | 12 or more testers for 14 days on a new personal account | Production access is granted |
| RB-7 | Release logging | `project.godot` `debug/file_logging/enable_file_logging=true` | Off in release, or capped | No `user://logs` growth on the phone |
| RB-8 | Versioning | `project.godot:14`, `export_presets.cfg:36` | One source for `config/version`, `version/name` and `version/code`, and bump the code on every upload | The export script fails if the code is not higher than the last upload |
| RB-9 | `ModLoader` / `Leaderboard` network or storage access | `scripts/systems/mod_loader.gd`, `leaderboard.gd` | Gate them off on Android, or declare them in Data Safety | A grep for HTTPRequest/OS.get_external paths on the mobile path finds nothing |

## 4. Prioritized phases

The fields of each item are **Why** · **Files** · **Change** · **Effort** (S/M/L) · **Risk** · **Accept** (measurable) · **Deps**.
IDs are stable, so cite them in commits.

### P0: must land before the next phone build (stutter, crash, soft-lock, wrong defaults)

- **P0-01 Finish the Enter House switch frame.** Why: ~170 ms plus ~10 frames of 35-64 ms are still visible as a hitch.
  Files: `scripts/ui/loading_screen.gd`, `scripts/systems/house_builder.gd`, `static_geometry_batcher.gd`,
  `house_collision_builder.gd`, `story_quest_director.gd` (`_ready` chain). Change: profile the switch frame per call. Move the
  remaining `_ready` work into the existing slicer with a budget of 8 ms or less per frame, and keep the cover up until two
  consecutive frames finish in under 33 ms. Effort M. Risk Med (order-dependent start-up; keep the old order, as in `17810d69`).
  Accept: headless, the worst frame after the switch is 50 ms or less and no more than 2 frames go over 33 ms. On the POCO,
  no frame over 100 ms after the cover lifts. Deps: none.
- **P0-02 Free-before-load on every transition.** Why: peak RAM = old + new scene, which is when lmkd kills. Files:
  `loading_screen.gd`, `intro_director.gd:2244`, `game_manager.gd:783/4545`, `ending_card.gd:876`. Change: `13c473af` frees a
  frame early for Enter House. Route the intro, Load Last Checkpoint, ending restart and death reload through the same
  `loading_screen.go` path. Effort S. Risk Low. Accept: on every transition, `MEMORY_STATIC` peak is at most 1.15 x the
  larger scene alone (log it). Deps: P0-01.
- **P0-03 Phone shader compile stalls.** Why: Compatibility has no ubershader, and Mali compiles take 50-300 ms on first sight.
  Files: `scripts/fx/shader_warmup.gd`, 274 `StandardMaterial3D.new()` call sites. Change: warm up by shader and feature
  signature, not by instance. Warm the next area during the drive and the splash. Log every compile after the cover lifts as
  `[SPIKE] shader <name>`. Effort M. Risk Low. Accept: zero `[SPIKE] shader` lines in a 10-minute phone route, with the warm-up
  at 3 s or less on the POCO (verify that a compile hook exists in 4.7, otherwise count frames over 50 ms). Deps: none.
- **P0-04 Texture filter after the PSX removal.** Why: Medium (the POCO default) with "Filtered 4x" and all of Low still
  get `NEAREST_WITH_MIPMAPS`, so texels look blocky against the clean-look decision. Files: `graphics_settings.gd:313-323`.
  Change: LINEAR_WITH_MIPMAPS on tiers 0-1, anisotropic 2x or off on Mali G5x. Redefine Low now that it is no longer "PSX".
  Effort S. Risk Low. Accept: a unit test asserts no NEAREST mode at any tier/tex value. Deps: none.
- **P0-05 Device profile = GPU tier x RAM tier x micro-bench.** Why: false "high" matches (`mali-g71/g72`, Adreno 702/710),
  and RAM drives nothing. Files: `graphics_settings.gd` (`device_tier`, `phone_preset`), new `scripts/systems/memory_tier.gd`,
  `scripts/systems/first_run.gd` (verify path). Change: exact GPU tables (research 02 §4 and IMPROVEMENT §1.6), memory tier from
  `OS.get_memory_info().physical`, `final = min(gpu, mem, bench)`, a 2 s bench at first run and after an update, re-checking
  `available` on focus-in, and "Recommended: Medium (Mali-G52 MC2, 4 GB)" shown in Settings. Effort M. Risk Low. Accept: a table
  test of 20 adapter strings and RAM sizes against the expected presets. The POCO lands on Medium with mem tier "4 GB".
  Deps: none.
- **P0-06 Compress 3D textures.** Why: 677 imports are Lossless (RGBA8). On unified memory, VRAM is RAM. Files: `assets/**/*.import`
  (keep Lossless for UI/2D only), plus embedded GLB images (`Abandoned_House.glb`, `props/boards/*.glb`). Change: a script sets
  `compress/mode=2` and `normal_map=1` on 3D maps, `size_limit` 1024 (props 512), and extracts embedded images. Effort M.
  Risk Low (reimport time). Accept: `RENDER_TEXTURE_MEM_USED` drops 40 % or more at the porch and the living room, with no
  visible banding in A/B captures. Deps: none.
- **P0-07 Phone frame pacing defaults.** Why: 40-55 fps under vsync judders. MSAA resolve costs Mali bandwidth. Lamps pop
  at 4 Hz. Files: `graphics_settings.gd` (`fps_cap`, `PRESET_VALUES`), `light_budget.gd`, `project.godot`
  (`max_lights_per_object.mobile`). Change: phone cap 30 by default (60 opt-in, 40 only on 120 Hz), `aa=0` on phone presets,
  fade light energy over 0.3 s instead of flipping the cull mask, budgets [2,3,4,4], 4 lights per object on mobile. Effort S.
  Risk Low. Accept: the frame-time histogram on the POCO has more than 95 % of frames in 33.3 ± 2 ms, and a lamp pop is not
  visible in a 360-degree turn capture. Deps: P0-05.
- **P0-08 Lifecycle and memory warning.** Why: no `NOTIFICATION_OS_MEMORY_WARNING` handling, and it is unclear whether audio and
  the game pause on focus-out. Files: `game_manager.gd:7096-7120`, `audio_manager.gd`. Change: pause the tree and mute Master on
  PAUSED/FOCUS_OUT, and show the pause menu on resume (never auto-resume a chase). On a memory warning, drop the `lazy_node` and
  `random_events` caches and the voice cache. Effort S. Risk Low. Accept: on the POCO, Home during a chase brings you back to
  the pause menu with no sound while backgrounded, and `am send-trim-memory <pkg> RUNNING_CRITICAL` logs the cache drop.
  Deps: none.
- **P0-09 Soft-lock and fairness fixes.** Why: a re-hidden item can land behind a closed barrier, and the Nightmare chase is
  within 4 % of sprint. Files: `scripts/systems/escape_house.gd` (`on_caught`, `capture`), `scripts/enemy/guest_ai.gd`
  (`_effective_chase_speed`, `_catch_player`). Change: re-validate `_reachable` against the current barriers and the lock chain;
  clamp chase speed to at most 0.88 x the sprint speed; save `gate_used` including power and the barrier states in `capture()`;
  route every catch from stage 13 through the director, and drop the `Vector3(16,0.5,2)` fallback. Effort S-M. Risk Med.
  Accept: a 200-seed headless sweep finds no unreachable item after every catch/barrier combination, and the logged chase speed
  stays at or below 0.88 x sprint on all difficulties. Deps: none.
- **P0-10 Load Last Checkpoint proven.** Why: TAH-M1-02 failed on the stock build, and the `cb07decf` fix is untested. Files:
  `scripts/systems/story_checkpoint.gd`, `save_manager.gd`, new `debug_tools/checkpoint_roundtrip.gd`. Change: a headless
  round-trip harness for stages 0-24 and 26 (capture, reload, restore, assert stage, flags, props, objective and position), and
  save the escape and Guest memory for every stage of 21 or more. Effort M. Risk Med. Accept: the harness passes every stage,
  and one genuine-input Windows run of Pause > Load Last Checkpoint passes (TAH-M1-02). Deps: P0-02.
- **P0-11 Release blockers RB-1, RB-2, RB-3, RB-7 and RB-8** (§3). Effort S each. Deps: none (RB-3 after P0-06).

### P1: the quality bar (looks, feel, menus) and the remaining performance headroom

- **P1-01 LightmapGI on phones.** Why: the GPU frame is about 70 % lights. Baked bounce light and AO are the biggest single lever
  for both looks and fps. Files: `scripts/systems/lightmap_setup.gd` (Forward+ only today), `scenes/environment/house.tscn`,
  `captive_chapter.gd`, `story_quest_director.gd:394` (warm fill lights), `assets/lightmaps/`. Change: bake both houses (static
  lamps `BAKE_STATIC`, torch and flicker lamps dynamic), a probe grid, and a 1K/2K compressed atlas by tier. Allow it on
  `gl_compatibility`. Remove most fill lamps. No lamp shadows on phones. A second low-res bake for the blackout. Effort L.
  Risk Med (UV2, bake time; verify that baking needs the Forward+ editor). Accept: on the POCO in the living room, lit dynamic
  lights 3 or fewer, GPU frame (AGI) down 30 % or more, and corners visibly darker in A/B captures. Deps: P0-07.
- **P1-02 Bake the procedural house offline.** Why: it removes the runtime build entirely, which is the root of P0-01. Files:
  `house_builder.gd` (4502 lines), `room_builder.gd`, `house_model_setup.gd`, `static_geometry_batcher.gd`,
  `house_collision_builder.gd`, the `debug_tools/bake/` harness. Change: an editor/headless tool saves
  `assets/baked/house_built.scn` (meshes merged by room and material, collision, navmesh), and runtime instances it, keeping
  node names and groups. Effort L. Risk Med (story lookups by name). Accept: the switch frame drops to 30 ms or less headless,
  and a node-name diff between the runtime and baked trees is empty for every grouped node. Deps: P0-01.
- **P1-03 Split the intro from the house.** Why: forest, station and house are resident together (est. 80-150 MB). Files:
  `house.tscn` (`IntroLauncher`), `intro_launcher.gd`, `station_opening.gd`, `jungle_road.gd`. Change: make the intro a standalone
  scene, freed before the threaded house load behind the porch fade. Effort M. Risk Med (stage-0 porch saves). Accept: PSS in
  the house is 80 MB or more lower than today, and the stage-0 Continue still restores. Deps: P0-02, P0-10.
- **P1-04 Multi-knob governor with real thermal input.** Why: resolution saved 0 % (`5b119f77`), and the heat signal is only an
  fps proxy. Files: `scripts/systems/dynamic_resolution.gd`, `light_budget.gd`. Change: step through lamp budget -> torch shadow
  -> rain and particles -> 3D scale -> cap, with 2 s of hysteresis. Use `OS` thermal state or `PowerManager.getThermalHeadroom`
  via a plugin (verify). Effort M. Risk Low. Accept: a 30-minute soak at the porch in rain keeps fps at 90 % or more of the
  5-minute value, with no knob oscillation (at most 1 change per 20 s). Deps: P0-07.
- **P1-05 Menu grammar: prompt bar, context line, screen router.** Why: gaps G1, G2, G8, G9 (research 05). Files: new
  `scripts/ui/prompt_bar.gd`, `scripts/ui/screen_router.gd`, `scenes/ui/main_menu.gd`, `scripts/ui/pause_menu.gd`,
  `scripts/systems/gamepad.gd`. Change: a device-aware glyph bar, a one-line context line per focused item, one Back path
  (Esc, B, Android Back), 160-200 ms push/pop transitions (fades only with Reduce Motion), and a focus step-in equal to hover.
  Effort M. Risk Low. Accept: a headless focus walk reaches every item on title and pause by `ui_*` only, Back always returns
  focus to the opener, and no screen opens in a box. Deps: none.
- **P1-06 Settings v2 ("Ink and Lamplight").** Why: gaps G3-G7, G10-G14, and graphics options carry no description or cost.
  Files: `scripts/ui/settings_menu.gd`, `graphics_settings.gd` (expose `DESC` and `COST` tables), `scripts/ui/accessibility.gd`,
  new `data/settings_schema.json`. Change: a box-less 7/12 list with a 5/12 note pane (inline on phones); steppers that go both
  ways; the row as the focus target; a description and `Default: X` for every row; Graphics split from Display, preset first,
  turning "Custom"; cost dots `GPU ●●○ Battery ●○○`; LB/RB categories; reset per tab with a confirm (Cancel focused);
  "Keep these settings? 10 s" for window and resolution. Effort L. Risk Low-Med. Accept: a schema test finds no row without a
  description or default; pad-only, touch-only and keyboard-only passes at 1640x720 in EN and UR; no forward-only cycler left.
  Deps: P1-05, P0-05.
- **P1-07 Guest AnimationTree and animation LOD.** Why: discrete clips with a 0.22 s crossfade and no throttling are the main
  "cheap" tell. Files: `guest_ai.gd:3053-3330` (the clip bridge), new `scenes/characters/uncle_anim_tree.tres`, new
  `scripts/systems/anim_lod.gd`, new `tools/bake_retargets.gd`. Change: bake the retarget fixes offline (stop
  `_bake_zeroed_hips` at runtime); a state machine with a synced BlendSpace1D (idle 0 / walk 1.27 / run 2.94 m/s) and OneShots;
  keep `_play_clip_direct` as a facade; LOD T0-T3 (60/30/10 Hz/off by distance and on-screen state); load clips as one
  `AnimationLibrary` instead of instancing six GLBs (`guest_ai.gd:3090`). Effort M. Risk Med (catch timing). Accept: a headless
  test of the state-to-node mapping and one-shot completion; foot-slide under 5 cm per stride in a capture; skeleton CPU time
  off-screen under 0.05 ms. Deps: none (hand the guest_ai.gd hook to the W6 owner).
- **P1-08 Foot IK and root-motion one-shots.** Why: feet are not planted on stairs, and lunges and grabs slide. Files: new
  `scripts/characters/foot_ik.gd`, the tree from P1-07, `scripts/ai/hunter_body.gd`. Change: `TwoBoneIK3D` per leg, 2 rays per
  foot at 30 Hz or less, the pelvis clamped to 0.25 m, only at T0; root motion only on grab, lunge, door and stagger, applied
  through `velocity` + `move_and_slide`. Effort M. Risk Med. Accept: no foot penetration over 3 cm on the stairs in a capture;
  root motion never puts him off the navmesh in 50 grabs. Deps: P1-07.
- **P1-09 Guest audio cues and mix.** Why: Guest steps run on a timer, always wood, sharing the player's 3-voice pool; SFX is
  not ducked under dialogue; idle DSP is wasted. Files: `scripts/ai/guest_vocalizer.gd` (`_play_thump`),
  `scripts/audio/actor_footsteps.gd`, `scripts/systems/audio_manager.gd`, `scripts/audio/audio_director.gd`,
  `default_bus_layout.tres`, `project.godot` (`limits/max_voices`, `output_latency.android`). Change: stride-based Guest steps
  on their own player; separate NPC and player pools; a -4 dB SFX duck (never on Guest steps or barks); drop the zero-gain shelves
  and the flat EQ6; a voice budget of about 20 on mobile. Effort S-M. Risk Low. Accept: a blind headphone test points at the
  Guest 80 % or more of the time; active players stay at 24 or fewer at night in a storm (log count). Deps: none.
- **P1-10 Readable hiding, nights and mercy.** Why: being found while hidden is a 0.8-0.92 dice roll, and fatigue makes long
  sessions easier. Files: `guest_ai.gd` (`_tick_spot_check`, fatigue), `scripts/systems/story_hide_spot.gd`,
  `captive_chapter.gd`, HUD. Change: found only if seen entering, remembered, noise was made, or breath ran out (otherwise
  0.15 or less); a visible nights counter and exit list in pause; replace fatigue with a post-catch mercy window; Practice keeps
  a harmless Guest. Effort M. Risk Med. Accept: a 20-hide headless test finds an unseen hider 15 % or less of the time, and a
  seen one 80 % or more; no "OF 0" card. Deps: P0-09.
- **P1-11 Input-aware onboarding.** Why: touch players see "PRESS E", and the VHS hint is a leftover. Files:
  `scripts/ui/tutorial_overlay.gd`, `gamepad.gd` glyphs. Change: glyph or icon by device, delete `tape_pickup`, add hints for
  noise, "a catch costs the item", nights left and throwing. Effort M. Risk Low. Accept: a grep finds no key-name strings on the
  touch path; a first-time POCO tester hides, distracts and survives one catch within 10 minutes. Deps: P1-05.
- **P1-12 Touch, pad and haptics correctness.** Why: look speed depends on DPI, the stick has no deadzone, steering is twitchy,
  one haptic site ignores the toggle. Files: `scripts/ui/mobile_controls.gd` (`_handle_drag`, `_update_knob_pos`),
  `scripts/ui/touch_drive_hud.gd`, `scripts/ui/phone_ui.gd:1486`, `project.godot [input]` (deadzone 0.5 -> 0.2-0.25).
  Change: divide by `_dp`; a radial deadzone of 0.12 rescaled; `touch_look_y_ratio` 0.8; a steering deadzone of 0.06 with a
  1.5 curve; route haptics through `A11y`. Effort S. Risk Low. Accept: unit tests on the deadzone maths; equal cm-per-degree on a
  720p and a 1440p device (verify on the second device). Deps: none.
- **P1-13 Save robustness.** Why: no migration, unprotected NG+ and settings files, unchecked restore inputs. Files:
  `save_manager.gd` (`read_slot`, `ensure_save_dir`, `auto_save`, `death_save`), `story_checkpoint.gd` (`restore`),
  `scripts/systems/ng_plus.gd`, `accessibility.gd` (`save_settings`). Change: a `migrate()` chain; type-check restore and
  fall back to `.bak`; atomic writes for NG+ and settings; delete stale `.tmp` at boot; give the autosave its own slot or rotate
  it; delete or guard `death_save`; Continue checks for a restorable stage. Effort M. Risk Med. Accept: every item in research
  09 §4 that can run headless passes (truncation, version 99, wrong types, stale tmp). Deps: P0-10.
- **P1-14 Textures and clips: dedupe and externalize.** Why: 291 byte-identical copies (~46 MB), GLBs with embedded 1K PBR sets,
  `animation/import=true` on static props. Files: `assets/**`, `*.import` `_subresources`, a new `tools/dedupe_textures.py`.
  Change: rewire duplicates to one canonical file, external materials, ORM packing at 512, animation import off on static props.
  Effort M. Risk Low. Accept: the hash scan reports 0 duplicate groups, and the AAB shrinks by 30 MB or more. Deps: P0-06.
- **P1-15 First threat in 5 minutes.** Why: stages 0-12 are a long cold open (GAP_LIST D: no scare for 10+ minutes). Files:
  `story_quest_director.gd`, `ng_plus.gd`, `main_menu.gd`. Change: a telegraphed glimpse or near-miss before stage 12, and a
  Skip for the station and drive after the first finish. Effort M. Risk Med (story lane, Zainab). Accept: the time from New Game
  to the first Guest presence is 300 s or less on a timed route. Deps: none (story-lane review).
- **P1-16 Torch and storm look.** Why: the torch reads as a disc and lightning leaks through roofs on phones. Files:
  `scripts/player/player_controller.gd:846` (`_setup_flashlight`), `scripts/world/storm.gd`, `shader_warmup.gd`. Change: a
  projector cookie plus a faint additive cone card; on phones, unshadowed lights outside the windows or window-glass emission
  flashes instead of the indoor directional light. Effort S-M. Risk Low. Accept: no lightning light on indoor floors far from
  the windows (capture); the cookie and cone are in the warm-up list and add 1 ms or less of GPU time on the POCO. Deps: P0-03.
- **P1-17 First-run safety screen.** Why: no photosensitivity warning or brightness calibration was found. Files:
  `accessibility.gd` (`first_run_done`), the first-run scene. Change: a warning, a calibration image and a `reduce_flashing`
  offer. Effort M. Risk Low. Accept: shown once on a fresh install, reachable again from Settings. Deps: P1-05.
- **P1-18 One post pass.** Why: on Mali every `hint_screen_texture` costs a full-screen copy. Files: `graphics_settings.gd`
  (brightness pass, ~:451-469), `atmosphere.gd`. Change: brightness through `Environment.adjustment` or exposure (verify in
  Compatibility); glow only on Ultra on phones, with 2-3 levels; no SSAO request under Compatibility. Effort S. Risk Low.
  Accept: no screen-reading canvas pass in the phone frame (AGI), at any brightness. Deps: none.

### P2: depth and identity (after P1 proves the frame budget)

- **P2-01 Room visibility by door graph** (`occluder_builder.gd`, new `scripts/systems/room_visibility.gd`,
  `house_door_rig.gd`). Indoor draws ~300 -> 150. M, Med. Accept: draws in the living room are 150 or fewer with no pop in a
  doorway capture. Deps P1-02.
- **P2-02 Fog cards, vertex AO, blob shadows** (new `assets/shaders/fog_card.gdshader`, `baked_light.gd`, PSX-free opaque
  shaders). M. Accept: overdraw of 1 or less per card, and the GPU frame grows 1.5 ms or less on the POCO.
- **P2-03 Decal quads on phones** (new `scenes/fx/decal_quad.tscn`, `decal_fallback.gd`, `gore_fx.gd`). M. Accept: 16 quads
  max on Medium; Decal nodes only on Forward+.
- **P2-04 Chilla art layer** (hero props: tally marks, knotted thread, diyas, charpai, sandooq, taweez; 1K albedo + ORM). M.
  Risk: cultural review (Zainab). Accept: owner sign-off on 6 hero props, and texture memory up 12 MB or less.
- **P2-05 Chilla mechanic** (`escape_items.gd`, `hunter_director.gd`, `guest_behavior.gd`): snuffing a diya or cutting a knot
  makes noise, enrages him for 30 s, but dulls his sense in that room. M, cultural review. Deps P1-10.
- **P2-06 Notes reader pagination and Notes archive** (`game_manager.gd` `open_note`, new `scripts/ui/notes_archive.gd`,
  save flag "notes read"). M-L. Accept: the longest note (`lore_ravi_journal`) pages without clipping on the POCO in UR.
- **P2-07 Shared ScrollScreen**: credits from the title through `end_credits.gd`, a box-less endings gallery with locked
  silhouettes and "new" dots (`main_menu.gd`, `ending_card.gd`). M.
- **P2-08 Accessibility depth**: comfort presets with a confirm diff, subtitle background opacity and speaker colour, sound
  captions with a direction arrow, a global `ui_text_scale`, configurable Urdu multipliers with min-height buttons, pad remapping
  (`accessibility.gd`, `i18n.gd`, `chilla_ui.gd`). M each.
- **P2-09 Eyes, face and reactions** (`face_rig.gd`, one merged LookAt chain replacing `head_look.gd` +
  `hunter_head_look.gd`, directional flinch BlendSpace2D). M. Deps P1-07.
- **P2-10 First-person arms feel** (bake the hold pose to `.tres`, a spring lag, a fear tremor, hand-reach IK) in
  `viewmodel_grip.gd`, `player_controller.gd`. M. Deps P1-08.
- **P2-11 Audio timing and assets**: stinger scheduling through `AudioServer.get_output_latency()` plus a "Bluetooth audio"
  +150 ms setting; bake the procedural WAVs offline and stop writing to `res://`; QOA for one-shots under 1 s; a Chachu occlusion
  ray. M.
- **P2-12 Android polish**: Auto Backup with include rules (saves, NG+, settings), re-query the safe area on `size_changed`,
  a Back audit on every screen, tablet and foldable letterboxing (`export_presets.cfg`, `mobile_controls.gd`,
  `touch_drive_hud.gd`, `phone_ui.gd`). M.
- **P2-13 CPU trims**: physics interpolation plus a 30 Hz tick on Low (verify camera and car), remove the legacy autoloads `NGPlus`/
  `Challenge`/`Leaderboard`/`ModLoader` where unused, particle caps per tier, replace `discard` on `forest_ground` and
  `ground_hole`, verify the `rendering/driver/depth_buffer/*` keys. S each.
- **P2-14 Evaluate the Mobile (Vulkan) renderer** on the POCO and an SD680 phone (pacing, pipeline cache). M. Keep Compatibility
  unless Vulkan wins on both.

### P3: optional, owner-gated

- **P3-01 Touch HUD editor** (drag, scale, opacity; `mobile_controls.gd`, `extra_prefs`). L.
- **P3-02 HD texture pack** for phones with 6 GB or more (`load_resource_pack` / Play Asset Delivery). L. See open decision D3.
- **P3-03 "Chilla Nights" mode** that starts in the captive house from the menu. M. See D2.
- **P3-04 Mocap pass** for his limp (own Rokoko capture or CC0; licence row per clip in `docs/ASSET_LICENSES.md`). L.
- **P3-05 Extra exit (roof or water tank) plus 1-2 traps** via `captive_traps.gd`; surface the variant on the night card. M.
- **P3-06 Spring bones for the kurta and shawl** at 30 Hz, off on Low; colour-blind shape backups for colour cues. M.

## 5. Parallel workstreams

**Rules for every agent (no exceptions).**
1. Headless only: `godot --headless --path . <harness>`. Never open a window, the editor or the game UI. Never start the phone.
2. As few runs as possible: run static and parser checks first, then at most one headless run per change, plus one re-run only
   if an input changed. Never repeat a failing run unchanged.
3. Touch only the files in your ownership list. For a file owned by another stream, write the requested diff into your
   report instead of editing it.
4. Commit by explicit path (`git add <path> ...`; never `git add -A` or `.`). Never `git stash`. Never stage `refs/`, `build/`,
   `.godot/`, `addons/ziva_agent/` or untracked files of other streams.
5. Commit messages name the plan ID (e.g. "P0-04: ...") and end with the attribution line.
6. Report: the ID, the files changed, the exact headless command and its result, and what still needs the phone ((verify)).

Shared files have a single owner: `project.godot` and `export_presets.cfg` -> W1; `game_manager.gd` -> W2;
`graphics_settings.gd` -> W3; `accessibility.gd` -> W4; `guest_ai.gd` -> W6.

| WS | Name | Owns | Items |
|---|---|---|---|
| W1 | Release and build | `project.godot`, `export_presets.cfg`, `android/`, `scripts/systems/mod_loader.gd`, `leaderboard.gd` | P0-11, RB-1..9, P2-12 (export part), P2-13 (autoloads) |
| W2 | Loading and stutter | `scripts/ui/loading_screen.gd`, `game_manager.gd`, `house_builder.gd`, `room_builder.gd`, `house_model_setup.gd`, `static_geometry_batcher.gd`, `house_collision_builder.gd`, `scripts/cinematics/intro_*.gd`, `station_opening.gd`, `jungle_road.gd`, `scripts/fx/shader_warmup.gd`, `ending_card.gd` | P0-01, P0-02, P0-03, P0-08 (game_manager part), P1-02, P1-03 |
| W3 | Rendering and tiering | `graphics_settings.gd`, new `memory_tier.gd`, `light_budget.gd`, `dynamic_resolution.gd`, `perf_monitor.gd`, `fps_overlay.gd`, `atmosphere.gd`, `lightmap_setup.gd`, `baked_light.gd`, `occluder_builder.gd`, `scenes/environment/house.tscn` (lights/env only), `scripts/world/storm.gd`, `player_controller.gd` (torch only), `assets/shaders/`, `assets/lightmaps/` | P0-04, P0-05, P0-07, P1-01, P1-04, P1-16, P1-18, P2-01..03 |
| W4 | Menus and settings | `scenes/ui/main_menu.gd`, `scripts/ui/settings_menu.gd`, `pause_menu.gd`, `end_credits.gd`, `modal_focus_navigation.gd`, new `prompt_bar.gd`, `screen_router.gd`, `notes_archive.gd`, `scripts/ui/accessibility.gd`, `scripts/systems/gamepad.gd`, `i18n.gd`, `data/settings_schema.json` | P1-05, P1-06, P1-17, P2-06 (UI), P2-07, P2-08 |
| W5 | Saves | `save_manager.gd`, `story_checkpoint.gd`, `ng_plus.gd`, new `debug_tools/checkpoint_roundtrip.gd` | P0-10, P1-13 |
| W6 | Guest AI and loop | `guest_ai.gd`, `escape_house.gd`, `captive_chapter.gd`, `scripts/ai/hunter_*.gd`, `guest_behavior.gd`, `story_hide_spot.gd`, `tutorial_overlay.gd`, `story_quest_director.gd`, `escape_items.gd`, `captive_traps.gd` | P0-09, P1-10, P1-11, P1-15, P2-05 |
| W7 | Animation | new `uncle_anim_tree.tres`, `anim_lod.gd`, `foot_ik.gd`, `tools/bake_retargets.gd`, `assets/animations/retargeted/`, `scripts/characters/*.gd`, `viewmodel_grip.gd` | P1-07, P1-08, P2-09, P2-10 |
| W8 | Audio | `audio_manager.gd`, `scripts/audio/*.gd`, `scripts/ai/guest_vocalizer.gd`, `chacha_voice.gd`, `default_bus_layout.tres`, `data/audio_mix.json` | P0-08 (audio part), P1-09, P2-11 |
| W9 | Touch and input | `mobile_controls.gd`, `touch_drive_hud.gd`, `drive_pause_touch.gd`, `phone_ui.gd` | P1-12, P3-01 |
| W10 | Asset import | `assets/**/*.import`, `tools/dedupe_textures.py`, GLB `_subresources` | P0-06, P1-14 |

W3 and W10 both touch the look: W10 changes only import settings, W3 only runtime code. W7 delivers the `guest_ai.gd` hook as
a diff for W6 to apply.

**Subagent briefs (paste as-is, then add the item ID).**

- **W1 Release (Haiku).** You own `project.godot`, `export_presets.cfg` and `android/`. Do RB-2: remove the
  `_mcp_game_helper` autoload from `[autoload]` and add it only in debug builds when the file exists. Do RB-7 (release file
  logging off) and RB-8 (one version source). For RB-1, blank the release passwords and read them from
  `GODOT_ANDROID_KEYSTORE_RELEASE_*`; never create or commit a key. Add the audio exclusions from RB-3. Do not export, and do not
  run Godot except one headless parse. Commit by explicit path. Report what the owner must do in Play Console.
- **W2 Loading (Sonnet).** You own the files in W2. Goal P0-01: the worst frame after the Enter House switch is 50 ms or less
  headless, with 2 or fewer frames over 33 ms. Read commits `64a9e35a`, `ca53f526`, `b6e2f7f1`, `1b63cee6`, `17810d69` and
  `13c473af` first and keep their order rules. Add per-call timing to the switch frame, move the remaining work into the existing
  slicer with an 8 ms budget, and keep the cover up until two frames finish under 33 ms. One headless timing run before and one
  after, never a window. Then P0-02: route every transition through `loading_screen.go`. Commit by explicit path. Never stash.
- **W3 Rendering (Sonnet).** You own the W3 files. Do P0-04 (no NEAREST at any tier, `graphics_settings.gd:313`), P0-05 (GPU
  tables, a memory tier from `OS.get_memory_info()`, `final=min()`, a table test of 20 strings), then P0-07 (phone cap 30,
  MSAA off, light energy fades, budgets [2,3,4,4]). Use research 01/02/06 for the numbers. Ask W1 by diff to change
  `max_lights_per_object.mobile`. Headless unit tests only, one run each. Commit by explicit path. Mark anything that needs a
  Mali GPU (verify).
- **W4 Menus (Sonnet).** You own the W4 files. Build P1-05: `prompt_bar.gd` (device-aware through `Gamepad.device_changed`),
  a context line on the title and pause, and `screen_router.gd` with one Back path. Then P1-06 Settings v2 from research 05
  §4 ("Ink and Lamplight": a 7/12 list, a 5/12 note pane, steppers, a row focus wash, `Default: X`, cost dots). Copy no Requiem
  layout, glyph or wording. Add a headless focus-walk test. Never open a window, so check layouts with headless asserts on
  rects at 1640x720 and 1280x720. Commit by explicit path.
- **W5 Saves (Sonnet).** You own `save_manager.gd`, `story_checkpoint.gd` and `ng_plus.gd`. Write
  `debug_tools/checkpoint_roundtrip.gd`: for stages 0-24 and 26, capture, reload `house.tscn`, restore, and assert stage, flags,
  props, objective and position. Use only temp `user://` slots, and never touch real saves. Then P1-13 (migration, typed restore,
  atomic NG+ and settings through a diff to W4, stale `.tmp` cleanup). Use one headless run per change. Commit by explicit path.
- **W6 Guest (Sonnet).** You own the W6 files. Do P0-09: re-validate the re-hide against the barriers and the lock chain, clamp
  chase speed to 0.88 x sprint, add the gate power and barriers to `capture()`, and use one catch path from stage 13. Write a
  200-seed headless sweep that fails on any unreachable item. Then P1-10 (deterministic hide checks, mercy window). Keep
  `3e05b5b8`'s line-of-sight rule. Run headless only, as few times as possible. Commit by explicit path.
- **W7 Animation (Sonnet).** You own the W7 files and no others. Build `tools/bake_retargets.gd`, which bakes the hips and
  facing fixes into `assets/animations/retargeted/*.tres`, then `uncle_anim_tree.tres` (a synced BlendSpace1D 0/1.27/2.94,
  OneShots) and `anim_lod.gd` (T0-T3). Check every class name against the 4.7 reference first. Deliver the `guest_ai.gd`
  integration as a diff in your report for W6. Write a headless test of the state-to-node mapping. Commit by explicit path.
- **W8 Audio (Haiku).** You own the W8 files. Do P1-09: stride-based Guest steps on their own player (reuse
  `actor_footsteps.gd`), separate NPC and player footstep pools, a -4 dB SFX duck that skips Guest steps and barks, and remove
  the zero-gain LowShelfs and the flat EQ6. Do the P0-08 audio part: mute Master on PAUSED/FOCUS_OUT. Ask W1 by diff to drop
  `limits/max_voices`. Run one headless check of the bus layout. Commit by explicit path.
- **W9 Touch (Haiku).** You own `mobile_controls.gd`, `touch_drive_hud.gd`, `drive_pause_touch.gd` and `phone_ui.gd`. Do
  P1-12: divide the look delta by `_dp`, a 0.12 radial deadzone with rescale, `touch_look_y_ratio` (ask W4 by diff to add the
  setting), a 0.06 steering deadzone with a 1.5 curve, and route the haptics at `phone_ui.gd:1486` through `A11y`. Add pure-maths
  unit tests and run them headless once. Commit by explicit path.
- **W10 Import (Haiku).** You own `*.import` files and `tools/dedupe_textures.py`. For P0-06: list every `compress/mode=0`
  import that is not UI or 2D, and switch those to mode 2 with `normal_map=1` for normal maps and a `size_limit` of 1024 (props
  512). Do not reimport in the editor; report the reimport as an owner step. For P1-14: hash-scan for duplicates and write a
  rewire plan before you change any reference. Commit by explicit path. Never stage `.godot/`.

## 6. Preventive checks (add these so problems fail in CI, not on players)

Each one is a headless harness under `debug_tools/` that exits non-zero on failure (see the `godot-gdscript-headless-testing` pattern).
1. **Frame-spike gate**: the Enter House, intro -> house, Load Checkpoint and ending-restart transitions, each logging the
   worst frame and the count over 33 ms. Fail if the worst is over 50 ms or more than 2 frames go over 33 ms. (W2)
2. **Scene budget gate** (extend the `mobperf` harness mode, verify the name): at the porch, living room, cellar, captive house
   and station on the phone path, 250 or fewer draws, 80k or fewer triangles, 4 or fewer lit dynamic lights, no shadowed lights
   except the torch, VRAM 200 MB or less. (W3)
3. **Late-compile gate**: any material compiled after the cover lifts fails the run. (W2)
4. **Memory peak gate**: the `MEMORY_STATIC` peak on each transition is at most 1.15 x the larger scene. (W2)
5. **Import lint**: no Lossless 3D texture, no unlimited 3D size, no duplicate hash group, `animation/import=false` on static
   props. (W10)
6. **Export lint**: no autoload path inside `exclude_filter`, no keystore password in the cfg, `version/code` higher than the last
   upload, release file logging off. (W1)
7. **Tier table test**: adapter strings and RAM values map to the expected presets, and no tier yields NEAREST filtering. (W3)
8. **Checkpoint round-trip** for every stage, plus the research 09 §4 corruption cases (truncation, version 99, wrong types,
   stale tmp). (W5)
9. **Seed sweep**: 200 seeds x every catch and barrier state finds every item and lock chain reachable. (W6)
10. **Fairness asserts**: chase speed at most 0.88 x sprint on every difficulty and catch count; one strike per catch; no catch
    while hidden, in the safe room or with UI open. (W6)
11. **Focus walk**: every menu and modal is reachable and escapable by `ui_*` only; Back returns focus to the opener; it also runs
    with the Urdu layout. (W4)
12. **Settings schema lint**: every row has a description and a default; graphics rows have a cost. (W4)
13. **Animation mapping test**: every AI state maps to a tree node; one-shots emit their completion; nothing is retargeted at
    runtime. (W7)
14. **Audio lint**: no zero-gain effect on a bus, no unknown project audio keys, no runtime write to `res://`. (W8)
15. **Static-file rule**: a new light must declare a bake mode, a new prop must have a `visibility_range_end`, and no new
    `hint_screen_texture` may appear on the phone path. Enforce it with a grep in the harness. (W3)

## 7. Device test gates (POCO C75, 4 GB; a second SD680/Adreno 610 phone when available)

Only the owner runs these, using the release-signed AAB of a pinned commit, with isolated QA saves (TEAM-PLAN rules). Each run
records: build hash, preset, mem tier, adapter string, ambient temperature and battery level at the start.

| Gate | When | Route | Metrics to record | Pass |
|---|---|---|---|---|
| G1 Boot and load | after P0-01..03 | cold start -> title -> New Game -> Enter House | time to the title; Enter House -> first input (s); worst frame after the cover lifts (ms); count of frames over 50 ms; `[SPIKE] shader` lines | title in 8 s or less; 15 s or less; 100 ms or less; 0 or fewer than 3; 0 |
| G2 Sustained frame | after P0-07 | 10 minutes: porch in rain, living room, cellar, captive chase, inventory | p50/p95/p99 frame ms (`perf.log`); draws; lit lights; `RENDER_VIDEO_MEM_USED` | p95 36 or less, p99 50 or less; draws 250 or fewer; lights 4 or fewer; VRAM 300 MB or less |
| G3 Thermal soak | after P1-04 | 30 minutes of mixed play | fps at 5 vs 30 minutes; battery temperature (`dumpsys battery`); governor changes logged | 90 % or more; under 42 °C (verify the limit); at most 1 change per 20 s |
| G4 Memory | after P0-02, P1-03 | every scene and transition, plus one app switch to the camera and back | PSS from `dumpsys meminfo <pkg>` per scene; `available` RAM; whether lmkd killed it | PSS 1.2 GB or less; no kill |
| G5 Lifecycle | after P0-08 | Home during a chase; an incoming call; screen off and on; rotate 180 degrees on the loading screen; `am send-trim-memory` | game paused, silent, pause menu on resume; cache drop logged; no lost progress | all pass |
| G6 GPU capture | after P1-01 | one AGI or Arm Performance Studio frame in the living room | GPU ms, light passes, full-screen copies, overdraw | GPU frame down 30 % or more vs the pre-lightmap capture; no screen copy |
| G7 Input feel | after P1-12 | look and stick on the POCO plus a high-DPI phone; drive start | degrees per cm of swipe; stick creep with a resting thumb; steering overshoot | within 10 % between phones; no creep |
| G8 Onboarding | after P1-11 | a fresh tester, no instructions, 10 minutes | where they stall; whether they hide, distract and survive a catch | all three within 10 minutes |
| G9 Release | before the closed test | install the AAB from internal testing | AAB size; pre-launch report crashes and ANRs; 14-day vitals | base 200 MB or less; 0 crashes; ANR under 0.47 % |

## 8. Open decisions for the owner

- **D1 Film grain and vignette on the splash, credits and epilogue.** With PSX/CRT removed, should these three non-gameplay
  screens get a light grain and vignette (folded into the one post pass, P1-18, so it costs a single pass), or stay clean?
  Recommendation: grain plus vignette on the epilogue and credits only, off with Reduce Motion, never in gameplay.
- **D2 A "Chilla Nights" mode (P3-03).** A menu entry that starts directly in the captive house as a replayable night loop.
  It gives a fast, Granny-style entry and helps retention, but it lets players skip the story's setup. Options: (a) unlocked after
  the first finish, (b) available from the start, (c) none. Recommendation: (a).
- **D3 An HD texture pack (P3-02).** A downloadable 2K pack for phones with 6 GB or more, via Play Asset Delivery. It costs L
  effort plus manual Gradle work and doubles the texture QA. Options: ship without it, or plan it for an update after launch.
  Recommendation: after launch.
- **D4 The voices-on-by-default patch.** Voices are off by default today (17 Nov decision, `docs/POLISH_WORK_PLAN.md:37`:
  silent characters plus a typewriter). A patch would make EN/UR voice acting the default. It raises the importance of P1-09
  ducking and of RB-3 (which voice sets ship). Decide: on by default for all, on by default by locale (UR voice when the UI is
  Urdu), or keep off. Recommendation: on by default with the voice language following the UI language, with the typewriter kept
  as an accessibility option (verify the patch's current state; it is not in `git log -15`).
- **D5 (smaller)** The Low preset's new look after the PSX removal (P0-04), and whether 60 fps stays an opt-in on the POCO.

## 9. Suggested order for the next 10 working sessions

1. **W1 + W3 quick fixes**: RB-2, RB-7, RB-8, P0-04 and the P0-05 table test. Mostly S work, few runs.
2. **W2**: P0-01 (switch frame) with preventive checks 1 and 3; at the same time **W10** builds the P0-06 import list.
3. **W2 + W8**: P0-02 (free-before-load everywhere) and P0-08 (lifecycle and mute); W3 does P0-07 (pacing defaults).
4. **W5 + W6**: P0-10 round-trip harness and P0-09 soft-lock and fairness, with checks 8, 9 and 10. Then W2 does P0-03 (shader warm-up).
5. **Owner**: reimport after P0-06, build the release AAB (RB-1, RB-3), then device gates **G1, G2, G4, G5**. Re-rank P1 from the numbers.
6. **W3**: P1-01 lightmaps (bake the house first), with check 2; W4 starts P1-05 (prompt bar, router).
7. **W2**: P1-02 offline house bake; W7 starts P1-07 (bake retargets, AnimationTree, LOD) in its own files.
8. **W4**: P1-06 Settings v2; W8 does P1-09; W9 does P1-12. Device gates **G6 and G7**.
9. **W6 + W7**: P1-10 hiding and mercy, the P1-07 integration hook, P1-08 foot IK; W6 does P1-11 onboarding; device gate **G8**.
10. **W1 + owner**: P1-13 saves pass, P1-03 intro split, then gates **G3 and G9**, the privacy policy and the closed test (RB-5, RB-6).

After session 10, take P2 in the order P2-01, P2-04/P2-05 (once D2 and the cultural review are settled), P2-06, P2-08, then the rest.
