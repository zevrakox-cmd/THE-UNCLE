# Phase C.2 Report — post-dinner repair & validation
Nothing committed. Harness: `debug_tools/c1_harness.tscn -- <mode>` (modes `post`, `story`, `guestanim`, `unclestairs`, ...). Evidence: `evidence/phase_c1/` (`log_post_dinner_replay.txt`, `log_story_natural_playthrough.txt`, `post_*.png`, `guest_*_mid.png`).

## Step 1 — Door_008 (and the tests behind it)
**Outdated test, not a gameplay regression.** Real play targets Door_008 fine ("Open Door" from both sides). Three test bugs, fixed without removing assertions:
1. Door meshes are imported rotated -90° about X, so the test's `basis.z` offsets were *vertical*.
2. `cam.look_at()` is overwritten by the controller and earlier tests left a local rotation on the Camera3D (fwd was ~40° off). Test now clears it and aims with `look_at_target()`.
3. Pickup test matched `DoorGreetingKeyLight` (an OmniLight) by name; it now finds a real enabled "Pick up" interactable, checks `tapes_found` for the tape, and exercises inventory pickup/drop with a real `PickupItem`.
Result: `test_e2e_systems.tscn` → ALL SYSTEMS INTEGRATION TESTS PASSED (6/6), re-run after the last code change.

## Step 2 — post-dinner replay (real walking/E presses; only stage setup at dinner start is scripted)
Passes end to end: dinner → stand → TV → bedtime → kitchen → police → deadbolt → oven → real stair climb → startle → bed → blackout → flashlight (`log_post_dinner_replay.txt`).
Defects found and fixed:
* Uncle left the table straight through the table/sofa and stood inside the sofa collider → capsule-BFS route planner (`_plan_walk_path`), TV spot moved to (8.6,-3.3).
* Uncle "climbed" beside the stairs floating up to 1 m → waypoints re-derived from collision probes (flight 1 z -6.2..-7.0, flight 2 z -5.0..-5.8). Max |y−floor| now 0.18.
* **Fridge/oven prompts unreachable or misplaced**: fridge box was inside the counter run (real fridge x 8.7-9.5, z -9.75..-8.77); oven box shielded by counter collider → re-fit boxes.
* **Bed + flashlight were behind a wall with no bed mesh** (2.4/3.2,-11.8) → moved to the real front-bedroom bed (bed_03), flashlight proxy enlarged so the bed collider can't shield it.
* Blackout only killed 4 of 33 lights → all house lamps off, faint cool glow by the bed.
* Sleep froze nothing and the head tween was overwritten → uses `set_seated`.
* TV/police/hallway voice chains used fixed timers shorter than the audio → TV, police and porch/dinner chains are sequential `await _say()`; all other lines queue (no cut-offs). Uncle/officer floors fixed (officer y 0.45→0.72, porch descent waypoints).
Verified: subtitles follow real stream length (`[STORY] t=… len` lines), queue empty at ends, uncle never below floor, doors opened by real `E`.

## Step 3 — enemy animation
* `guest_attack`/`guest_lurk`: hips tracks are real (not zeroed); attack hips 0.77-0.87 m, lurk 0.75-0.88 m, ankles within ±0.09 of floor in all 6 clips (`guestanim`). They were **never loaded**; now loaded (`attack`, `lurk`) but not wired to AI states.
* **idle/walk clips have a zeroed pelvis** — Guest only worked if the director had sanitised the shared Animation first. `guest_ai.gd` now bakes the rest hips into any all-zero hips track itself (verified with Guest.tscn alone: hips 0.91-1.05, ankles 0.05).
* **Model faced +X while the body moves along −Z** (walked/chased sideways) → model yawed +90° (dot(face, body −Z) = 1.00).
## Step 4 — lighting & composition
Porch lamp (earlier), ambient 0.12→0.2, moon 0.04→0.12, foyer ceiling 0.35→0.7, door key light 0.38→0.55 (`house.tscn`). Porch/steps/door now readable (`porch_lit_approach.png`). The bowl hiding Uncle's chest was the house model's `Cereal_bowl_001` (TableDressing meshes sit *under* the table top) → moved to the table's north side; head and shoulders now clear (`seat_aarav_view.png`). Camera unchanged.
## Files modified (C.2)
story_quest_director.gd, guest_ai.gd, test_e2e_systems.gd, house.tscn (lighting values), plus C.1 files; new: docs/PHASE_C2_REPORT.md, harness modes.
## Remaining / not verified
* AI chase/patrol could not be driven (Guest resets to DORMANT without live game conditions) – attack/lurk clips are not triggered by any state; stealth/cellar/gate/ending scenes (after FLASHLIGHT_ACQUIRED) were **not replayed** and still reference the old (1.6-3.2,-11.8) bedroom (wardrobe, teleports, uncle-room check).
* Uncle's seated chest is still partly hidden by the table edge (table top 1.5 m vs seat); capsule clip at the chair when standing up.
* Startle Uncle is placed (teleported) at (5.5,4.06,-9.5) by design; upstairs lighting not tuned. Master loudness still unmeasured. Capture runs at 1440x900 window, not 1280x720 hardware.
