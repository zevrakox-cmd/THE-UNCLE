# Codex → Claude: current engineering handoff

11 November 2026. Current request transfers **all** remaining development to Claude, including menu and audio. Codex is not retaining a parallel coding assignment. No message has been sent to a separate Claude account; `CLAUDE_CONTINUATION_PROMPT.md` is the copyable transfer prompt.

## Current truth

The game is unfinished. The earlier exported Windows route reached the authored ending, but the subsequent user playthrough revealed real visual, interaction, pacing and exploration failures. Earlier `FINAL_REVIEW_HANDOVER.md` and `EXECUTED_VALIDATION.md` describe historical tests, not acceptance of the latest requirements. Do not re-run only the old shortest route and declare success.

Original workspace `G:/Games For Playstore/the-uncle`, branch `feature/phase-c-gameplay-quality`, recorded HEAD `613116018924197d3862ac5920254ba37f95cf23`; many pre-existing tracked/untracked modifications. Staged deletions of `scripts/ui/credits.gd` and `scripts/ui/main_menu.gd` must be preserved. The live menu is **`scenes/ui/main_menu.gd`**. No commit/reset/upgrade/desktop takeover was performed.

Engine: `C:/Users/error/godot_bin/Godot_v4.7.2-stable_win64_console.exe`, exact 4.7.2.stable.official.ed1daf0bf, GL Compatibility, RX560. Blender: `C:/Program Files/Blender Foundation/Blender 5.2/blender.exe`. Godot AI MCP last returned `PLUGIN_DISCONNECTED`; that is not a working editor connection. Native CLI/offscreen captures work. Do not kill unrelated MCP/helper Python processes.

Manual-feedback baseline: **306 source/document files** archived externally in `G:/Games For Playstore/TheUncle_Backups/manual-feedback-2026-11-11/before_repairs.zip`, with `source_hashes.json` and `git_status.txt`. Pointer: `evidence/manual_feedback_2026_11_11/baseline.json`. Keep this backup and the older review archive intact.

## Latest completed fixes — preserve

### Authored story no longer dispatches legacy exploration endings

Owner: `scripts/systems/game_manager.gd`.

The old clock handler had already been guarded, but `_process` still ticked walking/stillness/flashlight/specialized endings. Public queue/registry/cinematic entry points also bypassed the clock guard. This explains the user's random Ending AA while exploring or trying to sleep.

Added `is_authored_story_active()` based on the existing `story_director` group. It guards legacy time-of-day atmosphere and legacy flow ticks, ending queues/show/replay, watcher/list/light/wait/walk variations, specialized triggers and morning dispatch. Catch escalation/ending thresholds and StoryQuestDirector's actual narrative ending are unchanged.

`debug_tools/manual_baseline_probe.gd/.tscn`: actual house, practice difficulty, controlled elapsed/counter fixture above old thresholds; attempts direct dispatch, variations, queues and large elapsed processing. `baseline_1.result.json` **PASS**, no runtime/shutdown errors. This is **not a natural one-kilometre wandering test**. Extended exploration remains required. House inventory generated: **1,234 meshes** in `house_inventory.json`.

### See-through kitchen geometry fixed at the batcher

Owner: `scripts/systems/static_geometry_batcher.gd`.

Imported radio, kitchen counter and microwave meshes have mirrored transforms. SurfaceTool.append_from transformed vertex positions without correcting mirrored triangle winding; it also did not apply inverse-transpose normals for nonuniform scale. The old batched meshes rendered inside-out. Raw unbatched geometry had the missing faces.

Added `bake_surface`: transform vertices; inverse-transpose/normalize normals; transform and orthogonalize tangents; reverse mirrored triangle winding and tangent handedness; support absent normals/tangents/indices. Append the baked surface at identity. Existing materials, UVs, source nodes and collisions are retained. Primary source confirming append behavior: <https://raw.githubusercontent.com/godotengine/godot/4.7/scene/resources/surface_tool.cpp>.

`manual_material_probe.gd/.tscn`: native real-house captures from wide/radio/microwave/counter positions, batched and raw. `material_old_1` and `material_fixed_1` completed cleanly, eight captures each, visually inspected radio/counter restoration. Batched-vs-raw mean pixel difference: microwave **48.303 → 0.0198**, counter **32.060 → 0.0369**. `material_comparison.json` has measurements. Files `material_fixed_batched_*.png` show the correction. Dark lighting remains a separate defect.

`debug_tools/batch_surface_regression.gd` additionally covers mirrored/nonmirrored × indexed/unindexed × shaded/unshaded triangles, source immutability, world placement, UVs, winding, inverse-transpose normals and tangent basis. First run had four failed **overstrict component-equality checks** against packed ArrayMesh normals; do not relabel it as a pass. The corrected direction-tolerance run **passed44/44**, exit0, no runtime errors or shutdown leaks: `batch_surface_handoff_2.result.json` / `batch_surface_assertions.json`.

### Test wrapper

`tools/run_godot_check.py` now accepts `--evidence-dir` and `--allow-autosave`. It launches the actual engine offscreen at BelowNormal priority, gates console/log runtime errors, times out, and backs up/restores exact settings/video bytes plus all four save slots and their bak/tmp files. Run only **one engine/test at a time** because they share userdata. Default suppresses autosave; use `--allow-autosave` deliberately for persistence tests.

Example (PowerShell, from project):

```powershell
python tools/run_godot_check.py baseline_after_changes res://debug_tools/manual_baseline_probe.tscn --timeout 90 --evidence-dir evidence/manual_feedback_2026_11_11
python tools/run_godot_check.py batch_surface_check res://debug_tools/batch_surface_regression.gd --headless --timeout 60 --evidence-dir evidence/manual_feedback_2026_11_11
```

These fixtures do not validate the full revised game. Keep names unique so evidence is not silently overwritten.

## Image generation work already supplied

Generated fictional player, officer, normal Nadeem and transformed Nadeem appearance art already exists, UV-baked and connected. See `GENERATED_ART_HANDOFF.json` for exact files, sizes, SHA256, alpha checks and consumers; `ASSET_LICENSES.md` records source rights separately. No new image generation was needed during this transfer. Drafts are in `assets/characters/source_art/`, excluded with `.gdignore`; runtime assets are the four `_baked.png` atlases. Do not substitute the unbaked drafts for UV-correct atlases.

- Uncle: `assets/characters/Uncle_Nadeem_baked.png`, StoryQuestDirector actor/face.
- Monster: `assets/characters/Uncle_Nadeem_monster_baked.png`, GuestAI RAVI_TEXTURE_PATH.
- Player: `assets/characters/aarav/Character_12_aarav_baked.png`, player_body.
- Officer: `assets/characters/police/Character_17_farhan_baked.png`, officer_actor/face.
- Original projection data: `evidence/codex_2026_11_11/face_projection_{uncle,player,officer}.json`.
- Bake utility: `debug_tools/bake_face_atlases.gd`; it writes all four runtime atlases. Do not rerun casually; preserve working outputs first.
- Actual jaw system: `scripts/characters/face_rig.gd`, recording envelopes `data/voice_envelopes.json`. It morphs existing chin/lower-face vertices, not an added mouth. New recordings require fresh envelopes.

The historical model captures demonstrate texture application, **not approval of the user's rejected shoulders/poses or current animations**. Current defects need rig/motion/lighting fixes, not another fake mouth or broad texture replacement. If the car model changes, generate/recolor its actual UV atlas only after model selection, not the rejected sedan's atlas. The DissonantVoid interior pack has AI restrictions and was not sent to ImageGen.

## Concrete findings for the next implementation

### Kitchen physics and appliance ownership

- `house_collision_builder.gd` currently makes **96 structure trimeshes + 373 furniture AABB boxes**. Mesh name filters omit some objects; giant AABBs may block usable gaps. Rebuild from physical geometry, respecting moving leaves.
- It also mutates the kitchen island **after** other setup by shifting Kitchen_01 and clutter 0.3 m in X. Move placement ownership into HouseModelSetup before collision generation/batching. Keep island + radio/blender/cutlery/pizza as an assembly. Do not simply undo 0.3 m: original center gives only about 0.4 m to the counter, less than the player's 0.56 m capsule diameter.
- Current island center `(6.6324,1.1449,-10.8777)`, size `(1.1516,1.0076,2.2561)`; static counter bounds min `(7.9114,0.6412,-13.5916)`, size `(1.6237,1.3994,3.8373)`. Inspect room bounds for a side/peninsula placement before choosing coordinates.
- Target upper-right appliance **Microwave_02**, center `(9.0883,1.80593,-10.0402)`, size `(0.67356,0.29669,0.62128)`.
- Child `Microwave_02/Microwave_door_02`, global origin `(9.231117,1.805934,-10.32423)`; likely hinge, imported leaf is angled. Inspect native basis/vertices to establish proper closed pose, do not guess a rotation under mirrored scales.
- Fridge `Refrigerator_001`, center `(9.12075,1.6960,-9.24033)`. Lower leaf `Refrigerator_Door_001` origin `(8.804429,1.41832,-9.700272)`; upper `Refrigerator_Door_01_001` origin `(8.804429,2.404709,-9.700272)`. Their current collision filters skip the leaves; no functioning physical door rig has been implemented.
- Story `_on_fridge_open` only plays a latch/spawns food; pickup does not depend on a physical open door. `_on_oven_place`/`_on_oven_timer_dial` are proxy/stage transitions, no real microwave bowl, door, lamp or turntable. Implement a reusable appliance controller/signals and bridge to StoryQuestDirector rather than introducing a second story owner.
- Remote names are `Control`, `Control_01`, `Control_02`, not “remote”. Living remote center `(6.15279,1.260055,-2.58814)`; upstairs `(7.221799,4.986277,-2.203811)`. Negative determinants mean the batcher fix likely restores their faces too; visually verify.

### Story and saves

`story_quest_director.gd` remains the authoritative story owner. Stage map: 8 hunger, 9 cooking, 10 police, 11 door locked, 12 food retrieved, 13 upstairs, 14 sleep, 15 wake, 16 torch, 17 Uncle check, 18 crash, 19 chained, 20 kitchen window, 21 stealth, 22 cellar, 23 cutters, 24 old gate, 25 complete, 26 captive chapter. Use names in source rather than spreading magic integers.

`story_checkpoint.gd` currently has story schema1 within outer save format3, flags/proxies/props. Additive appliance/meal/sleep state must be reconstructed on cold Continue with migration. Do not wipe personal slots or change ending thresholds. The new eating/TV/static wake direction is not implemented yet.

### Door, boundary and environment mistakes

- `house_door_rig.gd` treats **Door_009** as locked sliding Back Door, but the node is the garage solid rear door (center around `(0.362,1.418,-13.748)`). The kitchen patio glass slider is separate Windows geometry. Identify the actual leaf and animate it along its real track; user wants one leaf, not hinged/double movement.
- Audit HouseDoor's `_has_entered_house`/old front-door paths so legacy routing does not interfere with authored story locks/objectives. Moving leaf/proxy/ray target must remain reachable from both sides.
- Artificial 10 m property walls are created in `_add_ground_and_boundary`: front z6.5, back z-27, west x-11.5, east x17.5. Remove these exploration blockers/house-front fake gate, retain safe outer world limits/ground geometry and the separate captive gate. Existing ground extends x[-57,63], z[-68,52].
- Cellar visual entrance uses a black plane over uncut visual ground while collision has a shaft hole x[4,6], z[-23.2,-19.2]. Finish actual visible geometry/hole/stairs/materials, not just another black plane.
- Current ambient color `(0.04,0.05,0.1)` × energy0.3 is far too dark for the requested readable adjacent surfaces. Compatibility has no SDFGI. Use measured ambient/room fill/practical lights and appropriate reflection setup; do not promise unsupported GI. The new legacy-atmosphere guard prevents old day/night color overwrites.
- `_turn_on_tv_screen` overrides entire TV meshes with emissive material; target the screen surfaces only.

### Character, torch and HUD findings

- `_advance_to_bedtime` ends Uncle's path around `(6.42,4.06,-11.84)` then sets `uncle_actor.visible=false`. This is the reported vanishing; implement visible bed entry instead.
- Current `player_body.gd` primarily supplies shadow-only geometry. Proper first-person lower-body visibility/head-arm culling is still needed.
- FP hand setup already disables hand shadows, but held torch shadow/spot origin/orientation need inspection. A shadow-casting torch around the spotlight can cause the reported beam bubble. World pickup helper still creates primitive shapes; use the actual supplied flashlight consistently.
- `scripts/easter_eggs/flashlight_dots.gd` exists; check whether legacy additions cause reported lines/dots during authored gameplay.
- Story objectives currently fade and need Tab; user wants them persistent. Old autoload HUD components still risk duplicate prompts/clock/hints. Fix ownership without breaking pause/settings/mobile/accessibility.
- Do not trust a visible enemy flag: validate body/root/lighting/occlusion and actual grab/recovery on screen. Officer departure and natural bed choreography are unfinished.

### Vehicle, menu, audio

- Supplied matching Red SUV `suv.glb` and `suvinterior.glb` exist under `19_Red Suv - PSX Car`. Current rejected car combines GGBot Car05 exterior with SUV cabin. Inspect matching model quality before replacing. Keep realism of scale and authored arrival/exit flow.
- Main menu still has the rejected 2D treatment. Build an actual-house 3D diorama/loop without running the entire story/physics/AI behind it; preserve settings/localization/focus/rebinding and reduced-flash behavior. No menu repair was completed after the latest feedback.
- Audio mix/SFX/voices remain unaccepted. Existing generated/procedural sounds and existing EN/UR recordings are not a final cast approval.
- OpenRouter's live catalog exposed zero-priced `heygen/heygen-voice-1-turbo:free` and `fish-audio/s2.1-pro-free:free`. HeyGen stock voices: nadine, tabitha, bram, gareth, noelle, meredith, sabrina, lucian, weston, vincent. Authentication succeeded, but **no audio was successfully produced**.
- Current `tools/speech_session.py` requests MP3. The provider returned **HTTP400: HeyGen Voice only supports response_format "pcm"**. Next fix is PCM response handling with actual sample-format/rate validation, then listening and EN/UR consistency checks. Do not guess sample rate, call a paid fallback, or claim natural Urdu/commercial permission from the catalog.
- Temporary credential was supplied separately in chat, never put in source/reports/artifacts; authenticated worker was explicitly closed at this transfer. Do not recover or copy keys from transcripts. Use approved secure local configuration if available. Do independent repairs if API access is unavailable.
- Primary provider refs: <https://openrouter.ai/docs/guides/overview/multimodal/tts>, <https://openrouter.ai/api/v1/models?output_modalities=speech>. Recheck current pricing/terms before any calls. Existing rights limitations are in `ASSET_LICENSES.md`; user approval does not override provider terms.

## Historical recovery, builds and remaining acceptance

Your earlier ~100 MB local transcript was recovered from `C:/Users/error/.claude/projects/G--Games-For-Playstore-the-uncle/dc105023-61e9-445f-b385-7572348ea841.jsonl`, all three project memory files read, with chronological indexes under `docs/claude_recovery/`. Previous stop was the five-hour usage limit at transcript line6836 while C8 run5 had reached the captive location but not the ending. No online Claude history was accessible; do not claim it was read. Raw transcripts remain private.

Codex then added actual humanoid shadow/jaw/retargeting/recording-envelope work, generated appearances, supplied hand/weapon/car integration, save/graphics/localization/AI/collision/performance repairs and extensive focused tests. Compare actual sources and `EXECUTED_VALIDATION.md`; this is not a blanket acceptance of every feature. The user's newest manual corrections explicitly reject parts of those implementations.

Previous Windows EXE+PCK6 and Android development APK remain in `build/windows-review/` and `build/android-review/`. Historical review ZIP: `build/TheUncle-Review-2026-11-11.zip`, SHA256 `511346768ee3dcd7f4a9421dae97dbc534488388867864abb9bfea9941bfef38`. It **does not contain the new manual-feedback fixes**. Do not hand it over as the newly repaired build.

Historical native PCK6 full run completed New Game → captive3items/gate → ending → menu; one cold save/continue route and ending UI checks also passed. They were input-driven automation, not the user's exploration route. Existing source fixtures are reusable, but update expectations for the new physical appliances and meal/sleep direction instead of restoring old wrong behavior to satisfy them.

No phone/AVD was available. No Android install/run/thermal/loudness validation. Known pinned-engine intermittent editor UID/empty-path startup pair is documented separately in `GODOT_EDITOR_UID_DIAGNOSTIC.md`; distinguish it from runtime/package failures and preserve exact audio resource header `uid://bhfkshffh5qdv`.

Continue with the ordered manual repair plan. First substantive unfinished implementation is physical kitchen collisions/appliances and their story/save interlocks; the plan may be interleaved with independent menu/audio/character work. Do not let a voice-provider or asset-rights blocker halt independent gameplay repairs. Final acceptance requires actual revised progression, long exploration and visual/listening checks, not only parse success or a report.
