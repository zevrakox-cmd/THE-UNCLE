# Hydrogen audio finish report — 18 Nov 2026

## Part 1 — wet footsteps

**Changed:** `scripts/player/player_controller.gd`, `_footstep_surface()` / `_wet_outside()` only. Outdoor rain state uses `storm_active` (set by `Storm.set_raining()`), `storm_area == "outside"`, `storm_in_car == false`, and excludes cellar height. Driveway/gravel/track/forest, porch/concrete/paving, mud, grass/garden, and outdoor tile or patio colliders route to the wet set while those conditions hold; interior floors retain their dry sets and the bath keeps `wet_tile`. Existing per-surface take cycling, consecutive-repeat avoidance, and ±4% pitch variation are retained.

**Checks after the patio alias:** `h_parse res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck` passed with no runtime errors or shutdown leaks; `python tools/audit/bug_hunt.py` reported HIGH 0, MED 0, LOW 13.

## Part 2 — unused audio

Moved 36 files (1,815,351 bytes; **1.815 MB / 1.731 MiB**) from `assets/audio/` to `G:/Games For Playstore/TheUncle_Assets/backups/unused_audio_20261118/assets/audio/`, preserving folder structure, and removed their project `.import` sidecars. The eight tape OGGs were empty (0 bytes each). No new audio was added or licensed. The existing procedural tape-rewind cue remains because it is used by the current tape interaction; no replacement cue from these unused files was needed.

Moved files:

- `real/body/`: `hand_on_door_01.ogg`, `hand_on_door_02.ogg`, `heart_anxious_loop.ogg`, `heart_calm_loop.ogg`, `heart_frantic_loop.ogg`
- `real/doors/`: `door_creak_0.ogg`, `door_creak_1.ogg`, `door_creak_2.ogg`
- `real/horror/`: `actor_boot_0.ogg` through `actor_boot_4.ogg`, `car_gentle_rev.ogg`, `car_stop.ogg`
- `storm/`: `gutter_drip.ogg`, `rain_roof_tile.ogg`, `rain_window_b.ogg`, `storm_drain.ogg`
- `ui/`: `click_001.wav`, `close_001.wav`, `glitch_001.wav`, `open_001.wav`, `switch_001.ogg`, `tick_001.wav`, `tick_002.wav`
- `ui_horror/`: `ui_phone_close.ogg`, `ui_phone_open.ogg`
- `voice/`: `tape_birthday.ogg`, `tape_dinner1998.ogg`, `tape_dinner2023.ogg`, `tape_for_aarav.ogg`, `tape_funeral.ogg`, `tape_hospital.ogg`, `tape_promise.ogg`, `tape_watch1979.ogg`

The exact target unused-file audit returned **0 remaining** after the moves. The post-cleanup parsecheck passed with no runtime errors; bug hunt reported HIGH 0, MED 0.

The audit's other 12 files were the wet-footstep set. They were retained and are now referenced by Part 1's `wet` surface routing. I reran the audio inventory's runtime-usage scanner against the current audio tree: all 12 wet takes are referenced, so the original 48-file list resolves to **36 moved, 12 wired, 0 unused remaining**. No additional audio files stay unused.

## Part 3 — text-only mix

**Full capture:** `python tools/run_godot_check.py hyd_text_movie res://debug_tools/c1_harness.tscn --timeout 9000 --movie evidence/video/full_playthrough_textmode.avi --args full textmode` completed with exit code 0, no runtime errors, and `timed_out=false`. Converted through `imageio_ffmpeg` to H.264 CRF 26 + AAC 128 kb/s at `evidence/video/full_playthrough_textmode.mp4` (13:46.53, 1280×720, 30 fps); the source AVI was deleted after conversion. The AAC track measures −22.5 LUFS integrated. Godot reported 105 ObjectDB instances and 30 resources still in use at shutdown.

The complete video was reviewed visually in VLC. The desktop playback surface supplied video frames but no audio samples to the review, so this is not represented as subjective listening. Timestamped scene notes and listening items for Claude are in [HYDROGEN_TEXTMODE_MIX_REVIEW.md](HYDROGEN_TEXTMODE_MIX_REVIEW.md).

**Mix changes:**

- `scripts/systems/audio_manager.gd`, `_begin_voice_duck()`: preserve the voices-on music duck at **−8 dB**; use **−3 dB** while voices are off.
- `scripts/audio/audio_director.gd`, `_tick_sidechain_ducking()`: scale dialogue sidechain depth to **45%** while voices are off, retaining the existing voice-on depth and attack/release timing.
- `scripts/audio/ambience_beds.gd`, `_target_for_layer()`: apply the same **45%** sidechain depth in its fallback path.
- `scripts/ui/typewriter.gd`, `VOICES` table only: ticks lowered 2 dB for Chachu, Noor, Farhan, attendant, broadcast, and default (levels now −23, −25, −24, −24, −29, and −25 dB respectively). Pitch multipliers are 0.72, 1.12, 0.88, 0.83, 1.08, and 1.0. Speaking rates are unchanged.
- `scripts/audio/night_audio.gd`: no change; it has no dialogue duck path to tune.

**Voices-on spot-check:** `hyd_voice_mix_spotcheck` ran with `--args full` and completed with exit code 0, `timed_out=false`, `aborted_on_error=false`, `runtime_errors=[]`, and `passed=true`. Its first 10 minutes include station dialogue, porch arrival (game time 347.8s), dinner (394.6s onward), sofa and TV bulletin (508.1–533.5s), and police arrival at the 10-minute mark (599.8s). The later route also ran to completion. Godot reported 43 ObjectDB instances leaked at shutdown. This is a route/compatibility check, not subjective mix listening.

**Checks:** Part 3 parsecheck passed with no runtime errors; bug hunt reported HIGH 0, MED 0, LOW 13. The Part 1 parsecheck and bug hunt were rerun after the patio alias and passed (HIGH 0, MED 0, LOW 13).

## Handoff

The implementation and capture are ready for Claude to verify. Please listen to the MP4 and the matching voices-on porch/dinner/TV spans, then resolve the listening items in the review before treating subjective balance as approved. No commits were made.
