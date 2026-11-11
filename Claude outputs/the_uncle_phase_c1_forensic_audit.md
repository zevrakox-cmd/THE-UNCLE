# THE UNCLE — Phase C.1 Forensic Audit Report

Audit date: 2026-11-09. Mode: strictly read-only. No project file was modified.
Method limits: no shell on the user's machine. `git`, `ffprobe` and `ffmpeg` could NOT be run. Evidence = Git metadata files (reflog, refs, HEAD), file sizes/mtimes, source code, existing screenshots.

## 1. Actual Git state

| Item | Finding | Source |
|---|---|---|
| Branch | `feature/phase-c-gameplay-quality` | `.git/HEAD` |
| HEAD | `613116018924197d3862ac5920254ba37f95cf23` (short `6131160`) | `.git/refs/heads/...` |
| Reported baseline | `fd89169a9744de76bb870b49c997a199507d5427` exists; HEAD is exactly 1 commit after it | reflog lines 18-20 |
| HEAD commit message | "feat(gameplay): implement grounded skeletal Uncle acting, natural seating, wall occlusion, and domestic pacing" | `COMMIT_EDITMSG` |
| Commit time | epoch 1794206388 (about 06:19 UTC) | reflog |
| Author | "Antigravity Assistant" | reflog |

Files with mtime AFTER the 6131160 commit (probably uncommitted):

| File | Modified (UTC) | Note |
|---|---|---|
| `scripts/systems/story_quest_director.gd` | ~08:15 | ~32 min after commit; core Phase C.1 logic |
| `debug_tools/record_master_gameplay_opening.gd` | ~08:16 | recorder edited after the MP4 was produced |
| `scripts/systems/house_builder.gd` | ~07:17 | |
| `project.godot`, `default_bus_layout.tres`, `.mcp.json` | ~06:25-06:30 | |
| `.git/index` | 06:26 | staging changed after commit |

Unexpected scratch/diagnostic files in project root (most likely untracked; `git ls-files --others` not run): `scratch_*.gd/.tscn`, `test_arms_camera*.gd`, `test_arms_flashlight*.gd`, `check_*.gd`, `inspect_*.gd`, `measure_arms.gd`, `print_bones.gd`, `render_test_arms.gd`, `test_e2e_systems.*`, `_apply_variants*.py`, `_swap_endings.py`, `clean_house.py`, `fix_trees.py`, `patch_*.py`, `update_*.py`, `map_report.txt`, `reach_report.txt`, `scratch_dump.txt`, `walk_report.txt`, `_new_block.txt`, `capture_doors.tscn`. `debug_tools/` holds many more (`apply_phase_c1_fixes.py`, probe `.txt` files).

NOT VERIFIED: `git status`, `git diff --stat`, `git diff --check`, `git ls-files --others`, `git diff fd89169`. Git verdict: UNVERIFIED, tree almost certainly dirty.

## 2. Video forensics

| File | Size | mtime (UTC) | Notes |
|---|---|---|---|
| `evidence/baseline/master_gameplay_opening.mp4` | 27,945,532 B | 07:43 | predates `story_quest_director.gd` (08:15) and recorder (08:16) edits |
| `evidence/baseline/master_gameplay_opening.avi` | 23,838,973,952 B (23.8 GB) | 17:35 | written ~22 min before audit start; far larger than other captures (scenes 1-3 AVI = 194 MB) |
| `evidence/baseline/phase_c_1..5_*.png` | 0.37-0.97 MB | 07:43 | same time as MP4 |
| `proof_*.png` | NOT FOUND in project | | verifier script saves them to `C:/Users/error/.gemini/antigravity/brain/...` (outside project) |
| `artifacts/` folder | does not exist | | |

- Expected duration from recorder phase timers: 117.4 s plus frame slop, consistent with the claimed 117.75 s. This is a script-derived expectation, not a measurement.
- Measured duration, codec, fps, frame count, audio, resolution: UNVERIFIED (no ffprobe).
- AVI size is roughly 10x what a 7,065-frame MJPEG capture would normally be, so it is either uncompressed/oversized or recording far beyond the script's intended length. Complete vs still-being-written could not be established (a second size sample was not possible).
- The MP4 does NOT correspond to the latest code. Treat it as stale.

## 3. Code findings

### Verified from source (code defects / facts)

1. **Recorder is not real gameplay.** `record_master_gameplay_opening.gd` teleports the player every frame to hard-coded coordinates (phases 5-12) and calls `_on_player_entered_foyer()`, `advance_to_dinner()`, `_stand_up_from_table()` directly. The recording therefore cannot prove porch collision, door interaction, foyer traversal, stairs or occlusion. It proves only scripted cinematography.
2. **Height ladder:** porch/player 1.102, foyer 0.704, hallway 0.642, dining floor 0.6114, driveway 0.40. Porch to foyer is a 0.40 m drop; recorder lerps it over 2.5 s, so a visible ramp or float is likely in the video. Actual `house.tscn` collision heights were not read (UNVERIFIED).
3. **Seated camera:** `_seat_player_camera()` sets `Head.position.y` 1.65 then tweens to 1.20. With floor Y 0.6114 this is 1.20 m above floor and 1.81 m world. The "1.46 m world" comment is stale. The proof camera in the verifier uses Y 1.82, matching 1.81. (Assumes `Head` is a direct child of the Player at feet origin.)
4. **Uncle orientation:** seated at (6.386, 0.6114, -6.888) with `rotation_degrees = (0,0,0)`. The comment says this faces +X toward Aarav, but in Godot an unrotated node faces -Z, and the existing `phase_c_4` screenshot shows him side-on. Probable defect; the facing depends on the model's forward axis (unverified in the model).
5. **Uncle seated pose:** hips -0.44 m, both upper legs +85 deg, lower legs -85 deg, forearms +55 deg, spine -6 deg, head +6 deg, all about the X axis only. No foot IK or ground check. The left/right legs are rotated identically (no mirrored axis check). Foot grounding is UNVERIFIED and an unverified-bone-axis risk.
6. **Objective HUD:** container 440x100, label 420 min width, no background (Control, no StyleBox), auto-fade at `_obj_timer = 5.0` with 0.6 s fade, TAB recall sets 6.0 s.
   - **Probable defect:** fade is skipped while `_objective_visible_manually` is true. After a TAB recall the HUD may never fade. `set_objective` body was not fully read.
7. **Subtitles:** container offsets top -140, bottom -36 (104 px high, 36 px bottom margin), left/right 120 px, so width = viewport - 240 (1040 px only at 1280 wide). No fixed width, no clip handling beyond autowrap. Font 15, outline 3.
8. **Interaction occlusion:** `interact_ray` mask 1|8 (World + Interactables), probe mask 8, line-of-sight ray mask 1 with 5 cm tolerance, and a layer-1 wall hit suppresses the probe. Walls therefore block interaction in code. Whether closed doors are on layer 1 is UNVERIFIED.
9. **Audio:** dialogue player on bus "Voice" at +4 dB; cutlery -12 or -6 dB on Master; ambience -8 dB on Master (not on the "Ambient" bus, which is -4 dB). Ducking calls `audio_mgr._begin_voice_duck(duration)`; its effect and depth were not read. The master bus has compressor + EQ + limiter. No loudness measurement exists.
10. **Lighting (fallback defaults in story script):** foyer 1.35, dining chandelier 1.50. Scene-level lights (`DoorGreetingKeyLight`, `UncleDiningKeyLight`), sun and ambient energy live in `house.tscn`/`house_builder.gd` and were not confirmed.
11. **Obsolete or conflicting logic:** `verify_phase_c1_visuals.gd` writes proofs to another user's profile path outside the project; many one-off fix scripts (`apply_phase_c_story_fixes.py`, `apply_phase_c1_fixes.py`) overlap in purpose.

### Screenshot interpretation (all taken ~07:43 UTC, before the latest code edits)

| Image | Observation |
|---|---|
| `phase_c_1_porch_knock` | Very dark; Uncle's head at the bottom-left corner; framing poor. |
| `phase_c_2_uncle_greeting` | View blocked by a dark door; Uncle not visible; objective text near top edge, header clipped. |
| `phase_c_3_uncle_step_aside` | Uncle's forearm and hand fill the lower foreground of the first-person view; interior lit warm. |
| `phase_c_4_dining_dinner` | Uncle side-on at the far end with arm extended, upper body above the table; subtitle readable at the bottom. |
| `phase_c_5_living_room_tv` | Readable low-key interior; subtitle readable. |

None can be used as proof for the post-08:15 code.

## 4. Acceptance matrix

| System | Result | Evidence | Remaining defect |
|---|---|---|---|
| Git integrity | UNVERIFIED | HEAD 6131160 (not fd89169); newer file mtimes | Git commands not run; likely uncommitted gameplay changes |
| Video integrity | UNVERIFIED | sizes/mtimes only | no ffprobe; MP4 stale; AVI 23.8 GB status unknown |
| Uncle seating | FAIL (screenshot) | `phase_c_4` | pose looks upright/leaning; foot grounding unverified |
| Uncle orientation | FAIL (screenshot) / probable code defect | rotation 0 vs side-on image | verify model forward axis |
| Player camera | UNVERIFIED | 1.20 m above floor / 1.81 m world | no screenshot from the real player camera |
| Porch collision | UNVERIFIED | recorder teleports; heights 1.102 / 0.704 | `house.tscn` not read; 0.40 m drop |
| Interaction occlusion | UNVERIFIED | masks and LOS read in code | closed-door layer unconfirmed; not run |
| HUD | UNVERIFIED | sizes correct in code | TAB fade defect likely; clipped header in old shots |
| Subtitles | PASS (code only, not visually current) | 104 px, 36 px margin | width is viewport - 240, not fixed 1040 |
| Lighting | UNVERIFIED | fallback values only | scene values and exposure unread |
| Audio | UNVERIFIED | bus/volume values only | no loudness or ducking measurement |

## 5. Verified defects, probable defects, unverified

- **Verified (from source):** recorder uses teleported player so recordings cannot prove gameplay; stale camera-height comment; subtitle width is not fixed 1040; proof images save outside the project; scratch files clutter the root.
- **Probable:** TAB-recalled objective never fades; Uncle faces the wrong way at the table; Uncle's forearm intrudes into first-person view; 0.40 m porch-to-foyer drop produces floating/ramping.
- **Unverified:** everything needing Git, ffprobe, ffmpeg, running the game, or `house.tscn`.

## 6. Recommended repair order (no repairs done)

| # | Task | Effort | Risk |
|---|---|---|---|
| 1 | Re-run Git forensic commands and ffprobe on the MP4 with a shell; confirm whether the AVI is finished | 15-30 min | none |
| 2 | Commit or park the uncommitted gameplay changes so the baseline is known | 30 min | low |
| 3 | Fix Uncle's seated orientation (confirm model forward axis; set rotation) and re-capture | 1-2 h | low-medium |
| 4 | Fix seated skeleton: verify bone axes, add foot grounding | 2-4 h | medium |
| 5 | Fix HUD TAB fade logic | 30 min | low |
| 6 | Resolve porch/foyer 0.40 m height step in `house.tscn` / door rig and verify collision | 2-4 h | medium-high |
| 7 | Clip Uncle's arm from the first-person camera (near-clip / layer) | 1 h | low |
| 8 | Replace teleport recorder with real controller input, or label it as cinematic-only | 3-6 h | medium |
| 9 | Re-record, ffprobe, loudness-measure, capture fresh screenshots tied to a commit | 1-2 h | low |

## 7. Phase C.1 final acceptance

NOT ready. Required evidence (Git state, video measurements, fresh visuals, audio measurements) is missing, and the available screenshots show at least two likely defects (Uncle orientation, arm intrusion).
