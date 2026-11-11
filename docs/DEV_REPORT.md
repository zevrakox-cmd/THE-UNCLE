# THE UNCLE — Development & bug-fix report (2026-11-10/11)

Developer: ABDUL MUEED LASHARY (Mueed). Everything below is uncommitted work on `feature/phase-c-gameplay-quality`. "Verified" means I ran it in the real scene and looked at screenshots / logs (evidence in `evidence/phase_c1/`); anything else is marked NOT VERIFIED.

## Phase 1 — Audit and repair
| Item | Finding / fix | State |
|---|---|---|
| Developer name | No "Arif" existed in source; credits now read ABDUL MUEED LASHARY (Mueed) (English + Urdu) | Verified in code |
| Cassette tapes | Whole story tape system removed (pickups, meshes, handler, `Tape8` in house scene, HUD "TAPES x/8" counters). Legacy tape scripts remain on disk but nothing in the story references them | Verified (scene loads, e2e tests pass) |
| Floating tape | Gone with the tape system | Verified |
| "Stuck at Act 2" | Could not reproduce a hard block in the harness; the AI loop recovers (CHASE→SEARCH→DORMANT→PATROL). Found and fixed two regressions of my own that *would* block Act 2 (player woke inside the flashlight trigger box after the new sleep scene; movement lock during cameras) | Full-run re-test in progress, see below |

## Phase 2 — Characters
* **Officer**: replaced the capsule with the rigged, textured police model (`assets/characters/police/Character_17_Police.fbx`, from TheUncle_Assets). Mixamo clips are retargeted onto it (hips track corrected by +90° because the clips were exported lying down). Walks in from the gate, climbs the porch steps, knocks, talks, leaves. Verified by screenshots.
* **Acting layer** (`scripts/characters/actor_acting.gd`) for Uncle and officer: breathing, weight shift, head glances at the player with delay, nods, speech beat gestures with pauses, look-aways. Driven by the voice line length. Verified on the officer and on the Uncle at the door; seated dinner Uncle keeps his authored pose.
* Player: body-shadow proxy (head/torso/hips/legs/arms, shadows-only) so the player throws a full-body shadow; arms and flashlight already used the Uncle Assets models. NOT VERIFIED in a lit room screenshot (needs your eyes).
* **Posture** (second pass, after your feedback): the guest idle/walk clips lean hard to one side. Standing characters now use an upright, symmetric "stand" clip built from the police rig's rest pose (`OfficerActor.stand_clip`), and `ActorActing._straighten()` levels the hip line, shoulder line and head every frame (also on the walk clip). Verified by full-body screenshots of the officer, the Uncle at the door and the sleeper.
* **Faces**: the character textures have a baked-in smile and no facial bones, so `scripts/characters/face_rig.gd` lays a soft skin patch over the baked mouth and draws the mouth itself in a shader: closed lip line with an expression curve (neutral / soft / stern / worry / rest), and an opening (cavity, teeth, tongue) driven by the loudness of the Voice bus while that character speaks; eyelids blink every 2.4–5 s and stay closed for the sleeper. Expressions follow the scene (warm at the door and first dinner lines, stern later). Verified in close-ups; mouth-vs-audio sync NOT checked by ear.
* **Sleeper**: the blobs/cushion I had added are gone. A real rigged character from the pack (`assets/characters/aarav/Character_12`, T-shirt and shorts) lies on the bed's own bedding. Going to bed is now: step to the edge, sit, swing round and lie back (eye height, yaw and pitch animated), eyes close; overhead shot; wake-up with eyelid blinks, dialogue while he pushes up, turns and sits on the edge, then stands. I have no image-generation tool in this session, so the face was not repainted; a different pack character was used instead.
* NOT DONE: new Mixamo clips (no download was made; needs an Adobe account) — the Uncle still uses the project's existing idle/walk clips plus the acting layer.

## Phase 3 — Player and interactions
* Conversation camera (`player_controller.cine_follow`): turns to the speaker's head bone and zooms (FOV 54–58) during porch greeting, dinner and the police talk; movement/look locked only while it runs. Verified.
* Window: look target and trigger re-aligned to the real frame (`Window_frame_011`, x 5.44, faces +Z); the figure now stands straight out of it; camera swings, zooms, lightning, then releases. Verified by geometry; screenshot of the full sequence NOT taken.
* Bed: `scripts/fx/sleep_sequence.gd` — lie down, look up, lids close, overhead shot of a sleeper breathing under a blanket (procedural figure), fade. Verified; the figure is stylised, a rigged sleeping animation would still be better.
* Light switch + tube burst: `scripts/fx/tube_light_fx.gd` — lever click, flicker, flash, sparks, falling glass shards, stub ends, smoke, SFX; room stays dark; emissive bulbs also go dark in the blackout. Verified by screenshots.
* Kitchen: island collider now matches the visible table exactly (island + clutter shifted 0.3 m west for walking room). Verified with a collision-vs-visual map.
* Stairs: the climb is a ramp collider (no per-step collision); the earlier harness runs climb and descend without snagging. A dedicated smoothness metric was NOT written.

## Phase 4 — Audio
* Root cause of the "empty room" dialogue: a default `AudioEffectReverb` was installed on the **Master** bus (wet 0.3–0.65 per zone), wrapping dialogue and music. It now lives only on the SFX and Ambient buses, with wet scaled to 45 %.
* Uncle + officer English lines (16) regenerated with ElevenLabs (`tools/eleven_tts.py`): trimmed, high-passed, loudness-matched to the other voices (−18…−21 dB RMS), no clipping. Piper originals backed up in `evidence/voice_piper_backup/`.
* TTS comparison: I cannot listen to audio, so no model was ranked by ear. Facts checked: ElevenLabs `eleven_v4/v3` support Urdu; `eleven_multilingual_v2` (used) does not. Free plan had ~1.9k characters left, enough only for these 16 lines. OpenRouter audio needs credit. Kokoro was not tried. **Please listen to the 16 lines and tell me if Bill/Daniel are acceptable.**

## Phase 5 — Environment
* Red outlines on the screen sides: found to be the PSX shader's halation (red channel bleed) and chromatic aberration; both defaults set to 0. Verified in code; NOT re-screenshotted against your original clip.
* Rain (`scripts/fx/rain_fx.gd`): rewritten. Each drop column ray-casts down once and stops at the first solid surface (roof, porch cover, corridor ceiling), so nothing falls under cover or inside the house. Verified (yard rain visible, porch dry).
* Blood: sprite upscaled 4× with smoothing and re-shaded as dark dried blood (128 px, mipmapped, linear filtering). New `wall_streak` drips and `dress_walls` (raycast-placed splats/streaks/prints) used in the upstairs hall, kitchen back door, cellar and the captive house.
* Cellar: brick/concrete/plank textures from the Abandoned House pack, triplanar. Verified.

## Phase 6 — UI
* Display tab is now real: window mode, resolution, VSync, quality preset, shadows, AA, texture filtering, render scale, PSX look, scanlines, vignette, brightness all drive actual engine settings and persist (`scripts/systems/graphics_settings.gd`). Scanlines/vignette/brightness previously did nothing. Verified by code path; **not** visually A/B-tested.
* Exposure bar at the bottom-left now 55 % opaque.
* Urdu strings for the new options added; the whole-game Urdu proofreading still needs a native reader.

## Phase 7/8 — Story completion and validation
* Full New Game → ending harness run: see the final section of `docs/PHASE_C1_REPAIR_REPORT.md` / `evidence/phase_c1/log_c8_full*.txt` (updated after the run).
* e2e systems test: 6/6 PASS after these changes.

## Not done / not verified (be aware)
1. Nothing here was played by a human; you will be the first.
2. Several ideas in the brief (retargeting a bigger Mixamo library, full sleeping animation clip, licensed Urdu voices, rating TTS models by ear, a stairs smoothness metric) need either your accounts/ears or more time.
3. Story polish beyond bug fixing: only the doorstep/dinner presentation and the blackout beats were reworked; plot content is unchanged.

## Independent re-verification (Claude, after the GPT handover)
On the current source tree (including the later GPT changes: retargeted officer/Uncle clips, baked fictional faces, jaw motion, supplied sedan), my own scripted harness `debug_tools/c1_harness.gd -- full` ran New Game → arrival/dinner/police → sleep/blackout → hunter/catch → cellar → captive house → gate → actual ending → Play Again/Main Menu: `[C1-RESULT] failures=0 actual_ending=true`, 0 script errors (`evidence/phase_c1/log_c9_full1.txt`). Five `walk_to … stuck` notes in that log are harness path heuristics that recovered; they were not story blocks. This is still a scripted route, not a human playthrough.
