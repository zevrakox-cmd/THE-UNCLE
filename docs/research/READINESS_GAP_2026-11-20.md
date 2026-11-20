# THE UNCLE: test readiness against shipped horror games (20 Nov 2026)

## What this compares against
- **Mobile horror:** Granny, Evil Nun, Ice Scream, Mr. Meat.
- **PC horror:** Resident Evil 7 and Village, Outlast, Visage, Phasmophobia.

## How to read the tables
- **Status:** **HAVE** = in the game and working. **PART** = there but thinner than in those games. **MISSING** = not there yet.
- **Owner:** **C** = Claude (engine / 3D). **S** = Sol (UI). **H** = Hydrogen (audio). **D** = the developer (store, legal, devices).

## 1. Settings and controls
| Feature | Big games | Us | Owner |
|---|---|---|---|
| Graphics presets | Low to Ultra, with per-option overrides | **HAVE**: phones auto-tuned per chip | |
| Render scale and dynamic resolution | Yes | **HAVE**: phones hold 40-60 fps by 3D scale only | |
| Frame-rate cap 30 / 60 / max | Every mobile game; "battery saver" | **PART**: engine done today (`GraphicsSettings.fps_cap`, option key `fps_cap` 0/1/2); no Settings row | S |
| FOV slider | Every PC game | **PART**: engine done today (`A11y.fov_deg`, `player.apply_fov_setting()`); no slider | S |
| Touch HUD editor (move / resize / opacity) | PUBG-style mobile games; Granny has size | **MISSING** | S |
| Brightness calibration on first launch | RE, Outlast ("barely visible" logo) | **PART**: a slider only | S |
| Key rebinding, invert Y, sensitivity, toggles | Yes | **HAVE** | |
| Gamepad support | PC standard | **VERIFY**: the input map has keys and touch; joypad mapping not checked | C |
| Subtitles: size, background, speaker names | Yes | **HAVE** | |
| Accessibility: colour-blind, flashing, scares, gore, motion, haptics, one-handed | RE / TLOU level | **HAVE**: more than most mobile horror games | |
| Pause on mobile, skip conversations | Yes | **HAVE** (fixed 20 Nov) | |
| Loading screen with art and tips | RE style | **PART**: prompt written (`SOL_MOBILE_UI_2026-11-20.md`) | S |

## 2. World, graphics and performance
| Feature | Big games | Us | Owner |
|---|---|---|---|
| Texture variation / anti-tiling | Macro variation, decals, vertex painting | **PART**: forest floor macro layer and per-tree tint added today; house walls and floors still one tile each | C |
| LOD and visibility ranges | Yes | **HAVE**: imported mesh LODs, threshold per tier; forest chunks fade | |
| Batching and occlusion | Yes | **HAVE**: static batcher (fixed today for phones); occluders on PC | |
| Shader pre-compilation (no first-use stutter) | Pipeline caches, warm-up screens | **HAVE**: phones now warm 110 materials, not 36 | |
| Light budget on weak GPUs | Clustered / forward+ budgets | **HAVE**: phones light only the lamps that matter (today) | |
| Baked light / AO | Lightmaps everywhere | **PART**: house baked; captive house and forest real-time | C |
| Weather and lightning | Yes | **HAVE**: shader rain, lit lightning, thunder by distance | |
| Foliage wind | Yes | **HAVE** | |
| Particles (dust, sparks) | Everywhere | **REMOVED** on the developer's call (performance) | |
| Character animation: gait, faces | Mocap, IK hands | **PART**: Chachu gait, face rig, lip envelopes; no IK (hands on handles, feet on stairs) | C |
| Real-device performance numbers | Profiled on every target | **MISSING**: the POCO C75 still has to report (three-finger fps readout) | D |

## 3. Game flow and content
| Feature | Big games | Us | Owner |
|---|---|---|---|
| Multiple routes and endings | RE / Outlast: 1-3 endings; Granny: 3 escapes | **HAVE**: 5 endings; braided forest roads with 4 route scares (today) | |
| Checkpoints, autosave, Continue | Yes | **HAVE**: three restore bugs fixed today (front door, shotgun line, new-game flags) | |
| Difficulty | Yes | **HAVE**: selected on New Game | |
| Achievements / Play Games / cloud save | Store standard | **MISSING**: local achievements only | D |
| Crash reporting | Yes | **PART**: local crash handler; no upload | D |

## 4. Store readiness (planned for mid-January 2027, per the release timeline)
- **Assets and accounts:** icon, feature graphic, screenshots, privacy policy, age rating and Play Console. Owner: **D**.
- **Licence audit:** CC-BY credits are in the game, and a final pass is still needed. Owner: **D** with **C**.
- **Device matrix:** a budget, a mid-range and a flagship Android, plus Windows. Owner: **D**.

## 5. Next engine work, by value
1. Real POCO numbers. Then tune the light budget and the dynamic-resolution target from them.
2. Anti-tiling for the house walls and floors: the same macro layer as the forest floor, on the house's largest materials.
3. Bake the captive house's light, as the main house already is. That house is real-time lit today.
4. A gamepad map, then a check pass.
