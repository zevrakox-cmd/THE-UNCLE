# Phase C.1 Repair Report — THE UNCLE

Branch `feature/phase-c-gameplay-quality`. Nothing committed. Checkpoint copies of the three most-edited files (pre-change) are in `evidence/phase_c1/_checkpoint/*.bak`.

## How it was tested
`debug_tools/c1_harness.tscn` (run: `Godot --path . res://debug_tools/c1_harness.tscn -- <mode>`) drives the REAL player controller through
input actions/events and real physics (grid-BFS over real collision for navigation, real `E` input events, real TAB key events, real story timers).
Modes: `story` (full natural run), `porch`, `visfloor`, `seat`, `hud`, `audio`, `dinner`, `chairray`, `doortarget`, `facing`, `voicelen`.
It does **not** teleport through the story; a few modes teleport the camera only for pose/lighting stills (`seat`, `foyer`, `porchlook`).
Logs + screenshots: `evidence/phase_c1/` (`log_story_natural_playthrough.txt` is the key one).

## Root causes found and fixed
| # | Defect (measured) | Fix |
|---|---|---|
| 1 | **Uncle stood waist-deep in the floor**: Mixamo clips bake hips position to (0,0,0); `_sanitize_animation_in_place` zeroed X/Z so pelvis == floor, feet 0.9 m underground | bake the skeleton's standing hips position into the clips (`story_quest_director.gd`) |
| 2 | Seated pose wrong: bone-local axes are Z-up, so "-0.44 hips" moved him backwards; rig faces **+X** at yaw 0 (measured from hip L-R vector), previous yaws faced him sideways/away | world-axis pose builder (`_apply_uncle_seated_pose`) on top of an idle-frame snapshot; feet auto-grounded to floor; yaw 0 faces Aarav; hands rest in lap (below table, clear of camera) |
| 3 | Uncle walked/faced wrong directions (guessed yaws) | `_uncle_walk_path` computes yaw from heading, snaps to real floor by raycast |
| 4 | **Seated camera height tween was overwritten every frame** by `_head_base_y` (eye stayed at standing height; player could also walk while "seated") | `PlayerController.set_seated()` – owns head height, freezes body, clamps yaw cone |
| 5 | **Player could never sit**: chair interact box lay entirely inside Chair_01's solid collider, so the ray never reached it | enlarged/raised box |
| 6 | **Player could never stand up** once movement was frozen (camera inside the interact box) | `E` handled directly while seated + moves player to a clear spot |
| 7 | Porch "0.40 m step": collision ramp climbed to Y=1.05, but the rendered deck is 0.75 (measured visual triangles: risers 0.45/0.595/0.75, deck 0.75 → foyer 0.73). Player walked ~0.35 m above the visible floor, then dropped | ramp collider re-fit to the real stair nosing; player now on floor at every step |
| 8 | Disabled story proxies kept a collider and shielded the real `HouseDoor` (front door untargetable after the knock scene) | proxy collision toggles with `enabled`; front door gated until greeting ends (no sequence-break) |
| 9 | Interact prompt rendered one character per line | gave the label a real width (`game_manager.gd`) |
| 10 | Objective HUD: TAB set a flag that permanently disabled auto-fade; overlapping tweens; fixed 440x100 box | auto-sizing, viewport-scaled layout; single fade tween; TAB recall auto-fades |
| 11 | Subtitles: fixed offsets, clipped at small sizes | bottom-anchored auto-height block, scales with viewport |
| 12 | Voice lines were 40-60% longer than scripted (e.g. 10.3 s audio vs 6.2 s) → lines cut off, subtitles vanish early | real stream length drives subtitle; lines queue; opening/dinner chains rewritten as sequential `await _say()` |
| 13 | Story SFX/ambience went to Master so ducking never touched them | routed to SFX/Ambient buses; ambience dips 6 dB under dialogue |
| 14 | Front door/porch pitch black | warm low-energy porch lamp |

## Verified (executed) results
* Natural run: spawn → real walk → **Knock prompt (not "Open Front Door")** → `E` → door opens → Uncle visible in foyer → walk in → foyer trigger → Uncle walks grounded to table (y 0.67→0.61) and sits at yaw 0 → player BFS-walks to chair → **"Sit Down for Dinner"** prompt → `E` → seated (eye 1.25 m above floor, world 1.861) → walking blocked (0.000 m) → full dinner dialogue sequenced (41 s) → `E` → stands, head 1.60, stage `TV_EVENING`, walks again.
* Floor: collision vs visual within 0.01 m on the deck; player `is_on_floor()` true at every porch waypoint (previously false at the threshold).
* Seated Uncle (measured): hips 0.64 m above floor, ankles 0.09–0.18 above floor, toes forward +X, hands 0.7 m above floor (lap), nothing within the camera line.
* HUD: objective/subtitle rects inside viewport at 1280x720, 960x540, 800x450, 640x360; fade/TAB/rapid-update/TAB-twice scenarios all returned expected alpha.
* Audio: second voice line queued (queue=1) and started 0.04 s after the first ended; Music ducked −7.97 dB, story ambience −6 dB, both restored after.
* Existing `test_e2e_systems.tscn`: Arms, flashlight and **front-door hinge/prompt** pass (test updated to lift the new story door gate).

## NOT verified / remaining
* **Master-bus peak numbers are unreliable** (−28 dBFS under this audio driver). Voice files peak −1.5 dBFS, master has compressor+limiter; real-device loudness and clipping were not measured.
* `test_e2e_systems.tscn` TEST 4 asserts `Interior door must be reachable: Door_008`. Not investigated; I did not prove it pre-existing (no baseline run) — treat as unknown.
* Scenes after dinner (TV, kitchen, police, upstairs, blackout…) were not re-played; they still use many scripted timers and (other than voice queueing) the old hard-coded durations. Uncle's `walk`/`guest_idle` hips fix applies to them, but guest/stalker clips (`guest_attack`, `guest_lurk`) were not checked for the same zero-hips baking.
* The centerpiece bowl hides Uncle's chest from Aarav's seat (head + shoulders visible only). Not moved.
* Lighting is still very dark outside the porch/foyer (earlier uncommitted edits dropped light energies to ~0.25); only the porch was lifted. No tonal pass on the other rooms.
* Camera standing eye height is 1.60 m above floor (world 2.0 at the driveway, 2.3 on the porch) — unchanged; judged fine.
* Window size tests used `content_scale_size` emulation, not a physical 1280x720/smaller display.

## Acceptance
Not ready for full acceptance. The opening → dinner → stand-up path (the scope of C.1 priorities 1–5) is working end to end under natural input; lighting/audio balance (6) and everything after dinner still need a pass and a device-level loudness check.
