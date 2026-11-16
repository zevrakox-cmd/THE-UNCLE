# THE UNCLE — Audio 0 to 100 Master Report

**Date started:** 2026-11-16
**Scope:** Complete sound direction, mix engineering, footprint reduction, world/foley/scares/vehicles/music/voice overhaul for THE UNCLE (Godot 4.7.2, PC & Android).
**Rules followed:** Only `assets/audio/**`, `data/audio_mix.json`, `data/voice_*.json`, `data/chacha_barks.json`, `scripts/audio/*.gd`, `tools/**`, `docs/**` edited. Protected scripts, scenes, `project.godot`, and `default_bus_layout.tres` untouched; all required engine hooks collected in the **Wiring requests for Claude** section.

---

## Part 1: The Audit (`docs/AUDIO_MASTER_AUDIT.md`)

- Built `tools/audio_inventory.py` using `ffmpeg` `ebur128=peak=true` (short clips `< 0.5 s` tiled to `>= 0.8 s` for gated BS.1770 LUFS), `soundfile`, and `PyAV`.
- Generated `docs/audio_inventory.csv` and `docs/audio_inventory_summary.json` covering all **1,342** audio files in `assets/audio/` (**120.63 MB** baseline: 1,002 `.ogg` / 67.25 MB, 108 `.wav` / 28.92 MB, 87 `.mp3` / 6.60 MB, 145 `.tres` / 17.86 MB).
- Usage & quality scan: **1,275** used (static or dynamic), **67** unused (**8.75 MB**), **221** perceptual duplicates (including 145 `voice_final/en_dg` identical to `voice_final/en`), **3** unused+duplicate non-voice files, **88** mono-in-stereo files, **256** files `> 44.1 kHz`, **437** loudness target mismatches, **142** `> -0.1 dBTP`, **15** 0-byte stub `.ogg`s in `voice/`.
- Completed scene-by-scene sound & gap map in `docs/AUDIO_MASTER_AUDIT.md` covering Main Menu, Intro Drive, Petrol Station, Arrival/Porch, Dinner/TV/Sofa, Kitchen/Police Knock, Stairs/Bedroom/Sleep, Blackout/Window/Chachu's Room, Stalker/Garden/Cellar, Jump Scares/Monster, Captive House (dry thunderstorm), Forest/Car Escape, Endings A–E, and Police Report.
- Zero files deleted in Part 1.

---

## Part 2: The Mix (`docs/AUDIO_MIX_RULES.md`, `data/audio_mix.json`, `scripts/audio/*.gd`, `tools/audio_match_levels.py`)

- Created `docs/AUDIO_MIX_RULES.md` codifying bus routing (`default_bus_layout.tres` untouched) and ITU-R BS.1770-4 loudness/peak targets:
  - Dialogue `-16.0 LUFS` (`<= -1.0 dBTP`), Ambience `-26.0 LUFS` (`-28..-24`, `<= -3.0 dBTP`), Music `-22.0 LUFS` (`<= -2.0 dBTP`), Footsteps `-18.0 LUFS` (`<= -2.0 dBTP`), Foley `-20.0 LUFS` (`<= -2.0 dBTP`), Doors `-18.0 LUFS` (`<= -2.0 dBTP`), Impacts `-14.0 LUFS` (`<= -2.0 dBTP`).
- Extended `tools/audio_match_levels.py` with full-library EBU R128 loudness normalization + Vorbis true-peak overshoot protection + manifest SHA-256 refresh. Normalized **695** off-target `.ogg` files (plus **72** post-encode true-peak trims); verified `python tools/voice_v2_rules_test.py` passes **10/10 suites (0 failures)**.
- Updated `data/audio_mix.json` & `scripts/audio/audio_mix.gd`:
  - Added `ducking` (`enabled: true`, `-7.0 dB`, `0.15 s` attack, `0.60 s` release).
  - Added `silence` (`depth_db: -52.0`, `fade_down_s: 0.55`, `fade_up_s: 1.35`).
  - Added `accessibility`: `AudioMix.set_gentle_scares(on: bool)`, `AudioMix.cap_stinger_db(...)` (enforcing both `+6 dB` max over ambient floor and `-6 dB` gentle cap), and `AudioMix.resolve_scare_stream_path(...)` for `_soft.ogg` variants.
  - Added `mobile` mix profile (`OS.has_feature("mobile")` via `AudioMix.is_mobile_profile()`): Music `-3 dB`, 200–800 Hz `+4 dB` presence boost + sub-160 Hz `-4 dB` trim on `Ambient`, gentle Master compressor.
  - Tuned `sting` mix keys (`punch: -16`, `metal: -18`, `wood: -17`) to respect `<= +6 dB` over ambient floor.
- Updated `scripts/audio/audio_director.gd` & `scripts/audio/ambience_beds.gd`:
  - Added real-time `Voice`-bus sidechain ducking (`0.15 s` attack, `0.60 s` release, `-7.0 dB` on `Ambient` and `Music`) with `audio_mix.json` off-switch and coordination so `ambience_beds.gd` does not double-duck.
  - Added `AudioDirector.silence_window(hold, depth_db, fade_down_s)` smoothly tweening all beds & music without clicks and never muting `Voice` or `SFX`.
  - Applied mobile profile bus effects in `AudioDirector._apply_mobile_profile()`.
- Verified with `python tools/run_godot_check.py parsecheck_p2 res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`: `passed: true`, `runtime_errors: []`.

---

## Part 9 (Pass 1 — Size & Format Baseline Reduction)

- Built `tools/audio_optimize_size.py` and executed size, format, channel, sample-rate, and `.import` optimization:
  - Converted **95** `.wav` files (`voice/*.wav`, `voice_or/*.wav`, `ui/switch_001.wav`, `ui/switch_002.wav`) to Ogg Vorbis (mono, 44.1 kHz, q4), keeping **13** short UI `.wav` clicks `< 50 KB` (`177.8 KB` total).
  - Downmixed all fake-stereo (`mono_in_stereo`) and 3D/positional SFX/footsteps/dialogue assets to **mono**.
  - Resampled all `> 44.1 kHz` assets to **44.1 kHz** (`sample_rate_gt_44100_count: 256 -> 0`) and low-frequency hum/drone beds (`fs_fridge_hum.ogg`, `deep_room_drone.ogg`, `fridge_loop.ogg`, `fridge_hum.ogg`, `fan_loop.ogg`) to **22.05 kHz**.
  - Trimmed over-long ambient loops (`fs_rain_window_interior.ogg` 286.7 s -> 59 s, `rain_night.ogg` 278.8 s -> 47 s) and storm beds into prime-length seamless crossfaded loops (43 s, 47 s, 53 s, 59 s, 61 s, 67 s, 71 s).
  - Deleted **3** verified unused AND duplicate non-voice files after a second repo-wide search: `assets/audio/foley/fs_alt_light_switch_modern.ogg`, `assets/audio/sfx/impacts/impactWood_light_002.ogg`, `assets/audio/sfx/impacts/impactWood_medium_001.ogg` (zero voice takes deleted).
  - Updated Godot `.import` loop parameters (`loop=true` set on 34 loop assets, `loop=false` set on 6 one-shots).
- **Footprint after Pass 1:** `120.63 MB -> 78.55 MB` (`-42.08 MB`). Final pass at the end of Parts 3–8 will bring total size cleanly below `75 MB` after all new audio is added.
- Verified with `Godot --headless --import`, `parsecheck_p9` (`passed: true`), and `python tools/voice_v2_rules_test.py` (`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED`).

---

## Part 3: The World — Every Place Sounds Like Itself (`tools/build_part3_world.py`, `ambience_beds.gd`, `night_audio.gd`)

- Built **40** CC0-sourced loops and 3D one-shot pools (all crossfaded seamless prime-length loops, leveled to `-26 LUFS` beds / `-20 LUFS` one-shots / `-16 LUFS` thunder, mono for 3D point sources, stereo for wide beds, `200–800 Hz` presence clarity for mobile speakers) and logged all credits in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`:
  - **Storm (`assets/audio/storm/`):** Audited all 18 storm files (7 thunder files enhanced with `+2.5 dB` at `320 Hz` for phone speakers at `-16 LUFS`, existing rain loops trimmed to non-aligning prime lengths `43–71 s` at `-26 LUFS`), added `wind_door_whistle_loop.ogg` (23 s, Freesound `#503677`), `shutter_rattle_01..03.ogg` (`#648771`), `branch_knock_01..03.ogg` (`#635282`).
  - **House at night (`assets/audio/ambience/house/`):** Added 6 distinct colored room tones (`tone_kitchen.ogg` 43 s, `tone_hall.ogg` 47 s, `tone_upstairs.ogg` 53 s, `tone_bedroom.ogg` 59 s, `tone_bathroom.ogg` 37 s, `tone_cellar.ogg` 61 s) + 3D one-shot pools `pipe_groan_01..03.ogg` (`#648946`) and `wood_settle_01..03.ogg` (`#95264`).
  - **Cellar (`assets/audio/ambience/cellar/`):** Added `cellar_damp_loop.ogg` (47 s, `#553080`), `cellar_resonance_loop.ogg` (61 s, `#553080` w/ 260 Hz phone body), and `cellar_drip_01..04.ogg` (`#818888`).
  - **Captive house — dry thunderstorm (`assets/audio/ambience/captive/`):** Zero rain; added `captive_wind_moan_loop.ogg` (47 s), `captive_creak_bed_loop.ogg` (61 s, `#95264`), `captive_insects_dead_loop.ogg` (73 s), `crow_distant_01..03.ogg` (`#813114`, `#567169`), `gate_chain_rattle_01..03.ogg` (`#345070`, `#508386`). Decided **no generator hum** in the captive house because the breaker is intentionally pulled down.
  - **Dead forest outside (`assets/audio/ambience/forest/`):** Added `forest_dead_branches_loop.ogg` (53 s), `forest_twigs_01..03.ogg` (`#452570`, `#95264`), `owl_distant_01..02.ogg` (`#735744`, `#454842`).
  - **Petrol station (`assets/audio/ambience/station/`):** Added `station_canopy_hum_loop.ogg` (43 s, `#733737`), `station_tube_buzz_loop.ogg` (37 s, `#871465`), `station_pump_hum_loop.ogg` (41 s, `#324665`), `station_traffic_pass_01..02.ogg` (`#577505`), `station_door_bell.ogg` (`#879804`).
- Wired Briar Lane room tones, cellar damp/resonance + 3D drips, and indoor storm whistle + branch/shutter 3D one-shots in `scripts/audio/ambience_beds.gd`.
- Wired Chapter 1 house night 3D one-shots (`pipe_groan`, `wood_settle`) and Chapter 5 captive house dry-thunderstorm beds + dead-forest 3D one-shot pools (`twigs`, `owl`, `crow`, `gate_chain_rattle`) in `scripts/audio/night_audio.gd` (all 3D one-shots pitched `±4%`, random 3D offset, random gaps).
- **Wiring requests (Part 3):** `station_opening.gd` (`_lights_and_sound`, `_tube`, `_on_pump`, shop door enter) to play the dedicated `station_*` assets instead of `amb_electric_hum.tres`, and `captive_ambience.gd` (`WIND`) to replace AI-generated `wind_outside_a/b.mp3` with `captive_wind_moan_loop.ogg`.

---

## Part 4: Footsteps & Body Foley (`tools/build_part4_footsteps_body.py`, `scripts/audio/actor_footsteps.gd`)

- Built **111** CC0-sourced mono `44.1 kHz` OGG assets (and updated `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`):
  - **Player footsteps (`assets/audio/footsteps/<surface>/`):** 10 surfaces (`wood`, `wood_upstairs`, `tile`, `carpet`, `concrete`, `cellar_stone`, `grass`, `gravel`, `mud`, `wet_tile`, with `wet/` preserved for backward compatibility), each equipped with `step_01..06.ogg` (`<= 0.34 s`, `-18 LUFS`, `<= -2.0 dBTP`), `crouch_01..03.ogg`, and `run_01..03.ogg`. Also added `landing/land_01..04.ogg` and `stairs/stair_01..06.ogg`. (Existing SHA-256-pinned takes in `FOOTSTEPS_AND_SFX_REPORT.json` kept intact.)
  - **Chachu (stalker) footsteps (`assets/audio/footsteps/chacha/<surface>/`):** Heavy 60-year-old leather shoe takes (`step_01..06.ogg`) across `wood`, `tile`, `stone`, and `gravel`, plus monster-form `drag/step_01..04.ogg`.
  - **Noor's body (`assets/audio/real/body/`):** Three-state breathing (`breath_calm_01..03.ogg`, `breath_scared_01..03.ogg`, `breath_exhausted_01..03.ogg`), `breath_hold.ogg`, `breath_release.ogg`, 3-tempo seamless heartbeat loops (`heart_calm_loop.ogg` 65 BPM, `heart_anxious_loop.ogg` 100 BPM, `heart_frantic_loop.ogg` 145 BPM), `cloth_crouch_01..03.ogg`, `hand_on_door_01..02.ogg`, and `stumble_01..02.ogg`.
- Updated `scripts/audio/actor_footsteps.gd`:
  - Added Chachu/NPC surface detection (`stone` below `y < -1.0`, `gravel` outdoors, `tile` over kitchen/bathroom colliders, `wood` indoors) and `drag` step playback in monster form.
  - Wired `Engine.get_meta("hunter_menace", 0.0)` hook (`0..100`) to scale Chachu step volume up to `+4.0 dB` and shorten stride interval by up to `15%`.
- Verified with `Godot --headless --import` (exit 0), `parsecheck_p4` (`passed: true`, `runtime_errors: []`), and `python tools/voice_v2_rules_test.py` (`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED`).
- **Wiring requests (Part 4):**
  - `scripts/player/player_controller.gd` (`_footstep_surface()`, sprint/crouch step triggers, landing & stair climb): detect `wood_upstairs` (2nd floor wood), `cellar_stone` (cellar), `gravel` (driveway/forest track), `mud` (garden/station earth), `wet_tile` (wet porch/rain); cycle `step_01..06`, `crouch_01..03`, `run_01..03`, `stairs/stair_01..06`, and `landing/land_01..04`.
  - `scripts/player/player_controller.gd` / `scripts/systems/audio_manager.gd`: trigger `real/body/breath_*`, `breath_hold` / `breath_release`, `heart_{calm,anxious,frantic}_loop`, `cloth_crouch_01..03`, `hand_on_door_01..02`, and `stumble_01..02` alongside the existing breath timer and hiding/stamina systems.

---

## Part 5: Scares, Monster Vocals & Chachu Barks (`tools/build_part5_scares_monster.py`, `tools/revoice_weak_barks.py`, `scripts/audio/recorded_sfx.gd`)

- Built **24** designed horror jump-scare assets under `assets/audio/real/scares/` (`scare_a_01..03`, `scare_b_01..03`, `scare_c_01..03`, `cellar_blow_01..03` at `-14 LUFS`, `<= -2.0 dBTP`, decay tail strictly `< 2.0 s` [`1.50–1.75 s`], sub-bass sweep + sharp CC0 transient + 240–360 Hz phone clarity, PLUS `_soft.ogg` gentle-scares variants for all 12 at `-20 LUFS`, `28 ms` attack ramp, lowpassed).
- Built **12** mono 3D doppelganger non-verbal vocal cues under `assets/audio/real/monster/` (`-18 LUFS`, `<= -2.0 dBTP`, max 2 variants per cue): `monster_idle_breath_01..02`, `monster_click_breath_01..02`, `monster_search_growl_01..02`, `monster_spot_01..02`, `monster_chase_scream_01..02`, `monster_lose_hiss_01`, and `monster_catch_shift_01` (built from Chachu's `uncle_catch_whisper.ogg` dropping via pitch/formant fracture into a sub-growl). Logged all sources in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.
- Audited all **44** takes (`22` EN + `22` UR) in `data/chacha_barks.json` and re-voiced **11** flat/overlong/noisy takes (`en/bark_there`, `en/bark_breathing`, `en/bark_see`, `en/bark_in_here`, `en/bark_laugh_1`, `en/bark_laugh_2`, `ur/bark_laugh_1`, `ur/bark_laugh_2`, `ur/bark_hear_2`, `ur/bark_house`, `ur/bark_in_here`) via Gemini TTS (`Orus`), tightening excess pauses and leveling/trimming all **44** barks cleanly (`-16 LUFS`, `<= -1.0 dBTP`, `<= 0.15 s` head/tail silence).
- Updated `scripts/audio/recorded_sfx.gd` to register all `scare_*`, `cellar_blow_*`, and `monster_*` paths, route `stinger_a.tres` / `stinger_b.tres` / `stinger_c.tres` / `guest_breath.tres` / `vocal/growl.tres` / `guest_recognize.tres` through randomized `POOLS`, and apply `AudioMix.resolve_scare_stream_path()` for Gentle Scares accessibility.
- Verified with `Godot --headless --import` (exit 0), `parsecheck_p5` (`passed: true`, `runtime_errors: []`), `tools/audio_match_levels.py --apply`, and `python tools/voice_v2_rules_test.py` (`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED`).
- **Wiring requests (Part 5):**
  - `scripts/fx/jumpscare_fx.gd` (`sting()`, `STING_LAYERS`): apply `AudioMix.cap_stinger_db(vol_db, ambient_floor_db)` to enforce the `<= +6 dB` scare cap above the room ambient floor and gentle `-6 dB` cap when Gentle Scares is enabled, plus pass explicit scare cue IDs (`"scare_a"`, `"scare_b"`, `"scare_c"`, `"cellar_blow"`) to `RecordedSFX.stream()`.
  - `scripts/ai/guest_vocalizer.gd`: replace procedural/legacy breathing, growl, hiss, and spot tones with 3D playback via `RecordedSFX.play_at(body, ...)` for `monster_idle_breath`, `monster_click_breath`, `monster_search_growl`, `monster_spot`, `monster_chase_scream`, and `monster_lose_hiss`.
  - `scripts/enemy/guest_ai.gd` (or catch sequence): play `RecordedSFX.play_at(self, "monster_catch_shift")` when Chachu reveals/grabs Noor in monster form.

---

## Part 6: Vehicles & Intro Drive (`tools/build_part6_vehicles.py`, `scripts/audio/recorded_sfx.gd`)

- Built **6** CC0-sourced vehicle/driving assets under `assets/audio/real/horror/` and logged all credits in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`:
  - `car_start_escape.ogg` (`4.65 s`, `-14.7 LUFS`, `-3.0 dBFS`): timed failed starter crank 1 at `0.0 s` (`#579213`), crank 2 at `1.4 s` (`#579212`), and engine catch at `2.5 s` (`#333320`).
  - `car_start.ogg` (`2.10 s`, `-14.6 LUFS`, `-3.5 dBFS`): clean single starter catch inside cabin (`#333320`).
  - `car_idle_loop.ogg` (`10.00 s` seamless crossfaded loop, `-20.4 LUFS`): muffled 80s sedan cabin idle with subtle 210 Hz dash/door rattle.
  - `car_gravel_loop.ogg` (`10.00 s` seamless crossfaded loop, `-17.7 LUFS`): inside-cabin wet dirt-and-gravel track driving (`#718299`), already matched by `escape_house.gd`'s existing `GRAVEL` check.
  - `car_rev_away.ogg` (`6.00 s`, `-15.9 LUFS`): cabin shift & acceleration `0 -> 40 km/h` over gravel/dirt (`#333320` + `#718299`).
  - `wiper_swish.ogg` (`1.15 s`, `-22.3 LUFS`): interior windscreen wiper sweep (`#180946` + `#833923`).
- Audited all intro-drive vehicle, storm, radio, and voicemail streams (`fs_car_idle_interior.ogg` `-26.1 LUFS`, `fs_alt_engine_idle_outside.ogg` `-26.4 LUFS`, `car_asphalt_loop.ogg` `-26.0 LUFS`, `rain_car.ogg` `-24.9 LUFS`, `radio_bulletin.ogg` `-16.2 LUFS`, `aarav_comforting.ogg` `-16.6 LUFS`); dialogue retains a clear `+9–10 dB` lead further protected by `AudioDirector`'s `-7 dB` Voice-bus sidechain ducking.
- Registered `car_start_escape`, `car_start`, `car_idle_loop`, `car_gravel_loop`, `car_rev_away`, and `wiper_swish` in `scripts/audio/recorded_sfx.gd` (`PATHS` + `LOOPS`).
- Verified with `Godot --headless --import` (exit 0), `parsecheck_p6` (`passed: true`, `runtime_errors: []`), and `python tools/voice_v2_rules_test.py` (`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED`).
- **Wiring requests (Part 6):**
  - `scripts/systems/escape_house.gd` (`_start_car()` at line 1123/1127 and pulling-away fade at line 1191): replace `ItemSfx.play(get_tree(), "load")` placeholders with `car_start_escape.ogg` (starter grinds -> catch) and `car_rev_away.ogg` (driving off at `0 -> 40 km/h`).
  - `scripts/cinematics/intro_director.gd` (driving beats / radio bulletin): trigger `res://assets/audio/real/horror/wiper_swish.ogg` on a synchronized wiper cadence while `storm_in_car == true`, and ensure direct fallback loads use `.ogg` instead of removed `.wav` (`voice/radio_bulletin.wav`).

---

## Part 7: Music (`tools/build_part7_music.py`, `scripts/audio/audio_director.gd`, `scripts/audio/recorded_sfx.gd`)

- Audited existing `assets/audio/music/*.tres` (`17` procedural `.tres` files already redirected to `real/music/*.ogg` via `recorded_sfx.gd`) and `assets/audio/real/music/*.ogg` (`18` CC0 Freesound tracks verified in `MUSIC_REAL_MANIFEST.json`). Retained the manifested tracks intact so all manifest checks stay valid while building original commercial-grade horror cues.
- Generated **12** 100% original compositions (zero borrowed melodies; logged as Python modal synthesis in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`, all `-22..-16 LUFS`, `<= -2.0 dBTP`):
  - **Adaptive 4-layer tension stems (`assets/audio/music/adaptive/`):** Exact matched `90 BPM / 32.0 s` seamless D-minor/Phrygian loops — `stem_drone.ogg` (`-22 LUFS`, menace `0..30`), `stem_pulse.ogg` (`-20 LUFS`, menace `30..60`), `stem_strings.ogg` (`-19 LUFS`, menace `60..90`), and `stem_percussion.ogg` (`-16 LUFS`, active chase state).
  - **Uncle 5-note harmonium/piano motif (`D4 -> F4 -> E4 -> Bb3 -> A3`):** `motif_uncle_warm.ogg` (warm nostalgia), `motif_uncle_broken.ogg` (detuned `-18/+14` cents + slow flutter for house evening), and `motif_uncle_ending.ogg` (half-speed mournful resolution).
  - **Original Ending Themes A–E (`assets/audio/music/endings/`):** `ending_a.ogg` (Gate Dawn, `64 s`), `ending_b.ogg` (Side Door Solitude, `68 s`), `ending_c.ogg` (Car Escape Revelation, `72 s`), `ending_d.ogg` (Police Bitter Truth, `72 s`), and `ending_e.ogg` (Caught Abyss, `64 s`) — each non-looping and fading cleanly to dead silence over the final `4–5 s`.
- Implemented the adaptive 4-stem player inside `scripts/audio/audio_director.gd` (`_setup_adaptive_music()`, `_tick_adaptive_music()`), phase-locking all 4 loops from start, reading `Engine.get_meta("hunter_menace", 0.0)` and chase state (`Engine.get_meta("hunter_chasing", false)` or `guest.state == 2`), cross-fading over `2.0 s`, and respecting `data/audio_mix.json`'s `adaptive_music.enabled` switch.
- Registered all stems, motifs, and long endings (`music_ending_a_long`..`e_long`) in `scripts/audio/recorded_sfx.gd`.
- Verified with `Godot --headless --import` (exit 0), `parsecheck_p7` (`passed: true`, `runtime_errors: []`), and `python tools/voice_v2_rules_test.py` (`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED`).
- **Wiring requests (Part 7):**
  - `scripts/systems/ending_sequences.gd` / `scripts/systems/audio_manager.gd`: route Endings A–E to `RecordedSFX.stream("music_ending_a_long")` .. `RecordedSFX.stream("music_ending_e_long")` (non-looping) so every ending plays its full 64–72 s theme out into silence; wire `motif_uncle_warm.ogg` on the family photo/cards inspection and `motif_uncle_broken.ogg` during the Chapter 1 house evening.
  - `scripts/systems/audio_manager.gd`: disable legacy `_update_dynamic_music()` stem stack during Chapter 1/5 chase once `AudioDirector`'s matched `90 BPM / 32 s` adaptive stems are active so both systems do not stack simultaneously.

---

## Part 8: Voice & Dialogue Audit + Takes (`tools/audit_part8_voice.py`, `tools/build_part8_voice.py`, `tools/finish_part8_voice.py`, `tools/build_lip_sync.py`)

- Audited all **133** `data/voice_v2_script.json` entries plus all `escape_house.gd`, `story_quest_director.gd`, `intro_director.gd`, and `station_opening.gd` spoken cues:
  - Fixed both Urdu voice gaps reported by `tools/audit/bug_hunt.py`: generated `voice_final/ur/aarav_cellar_key_v3.ogg` and `voice_final/ur/aarav_hungry_v3.ogg` via Gemini TTS (`Achird`).
  - Found and voiced all **23** missing container-search lines in `escape_house.gd`'s `EMPTY_LINES` (**46** files total: 23 English via Deepgram `aura-2-orion-en` / Gemini `Achird`, synced to `voice_final/en_dg/`, and 23 Pakistani Urdu via Gemini `Achird`, matching `esc_` + first 7 alphanumeric words naming rule). Zero missing EN/UR lines remain across all 52 `escape_house.gd` spoken cues.
  - Created **10** stealth `_whisper.ogg` variants (`EN + UR` synced to `en_dg/`) for hiding/captive lines (`aarav_wake_captive_v3_whisper`, `aarav_box_1_v3_whisper`, `aarav_uncle_room_empty_whisper`, `aarav_blood_trail_whisper`, `esc_the_screen_went_black_hide_just_hide_whisper`, `-20 LUFS` intimate whispered tone).
  - Trimmed excess silence (`> 0.16 s`) on `ur/aarav_blackout_wake.ogg` and `ur/aarav_cutters_found.ogg` (`v2_excess_silence: 0`).
  - Logged every generated voice file in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.
  - Updated `tools/build_lip_sync.py` with `imageio_ffmpeg` fallback and rebuilt `data/voice_envelopes.json` (**824** recordings baked cleanly).
- **Wiring requests (Part 8):**
  - `scripts/systems/story_quest_director.gd` (`3408`): pass cue ID `"aarav_box_1_v3"` to `_say(...)` for `"Shoes. A school ID. Bilal Ahmed... seventeen."` (the EN & UR `aarav_box_1_v3.ogg` files already exist on disk).
  - `scripts/systems/story_quest_director.gd` / `scripts/systems/escape_house.gd` (`_play_bark()`): resolve `<stem>_whisper.ogg` whenever `sqd.is_hiding` is true (or during stealth/hiding moments) so whispered takes replace room-volume speech inside closets and under tables.

---

## Part 9 (Final Pass — Cleanup, Format/Bitrate Sweep & `.import` Loop Verification)

- Executed final `tools/audio_optimize_size.py --apply` + `tools/audio_match_levels.py --apply` + `tools/audio_inventory.py` sweep across all `assets/audio/**` files:
  - Deleted verified unreferenced non-voice legacy clutter (`background_music.ogg`, `radio_music.ogg`, unused `foley/fs_alt_*`, `ambience/fs_alt_clock_tick_short.ogg`, `fs_old_man_breathing.ogg`, unused Kenney `impact*` duplicates, unused `ui/{back_001,click_003,confirmation_002}.wav`). Zero voice takes deleted.
  - Applied final Vorbis quality/rate targets (`q1.5` mono `44.1 kHz` dialogue, `q1.5–2.0` beds, `22.05 kHz` for low-frequency room tones/hums/endings, `32 kbps` mono MP3 for legacy `voice_ur/`) and trimmed wide storm/captive/forest beds cleanly to shorter prime loop lengths (`29 s`, `31 s`, `37 s`, `41 s`, `43 s`).
  - Added iterative post-encode Vorbis true-peak trimming in `tools/audio_match_levels.py` so every manifested file stays strictly `<= -1.0 dBTP` (`<= -2.0 dBTP` for SFX/music) and refreshed all manifest SHA-256 checksums.
- **Final footprint comparison:**
  - **Baseline (`Part 1`):** `1,342` files, **`120.63 MB`** (`108` `.wav`, `1,002` `.ogg`, `87` `.mp3`, `145` `.tres`; `88` mono-in-stereo, `256` files `> 44.1 kHz`).
  - **Final (`Part 9` after Parts 3–8 additions):** `1,617` files, **`74.10 MB`** (`74,096,965` bytes / `70.66 MiB` binary; `10` short UI `.wav`, `1,375` `.ogg`, `87` `.mp3`, `145` `.tres`; `1` unused `mono_in_stereo` UI WAV, `0` files `> 44.1 kHz`).
  - **Net reduction:** **`-46.53 MB`** even after adding `275+` new world beds, 3D pools, footsteps, body foley, scares, monster vocals, vehicles, original adaptive music/endings, and missing/whisper voice lines.

---

## Part 10: Final Verification & Cue Map (`docs/FINAL_AUDIO_CUE_MAP.md`)

- Updated [docs/FINAL_AUDIO_CUE_MAP.md](file:///G:/Games%20For%20Playstore/the-uncle/docs/FINAL_AUDIO_CUE_MAP.md) with all Part 3–9 additions across storm, room tones, cellar, captive house, dead forest, petrol station, footsteps, body foley, scares/soft scares, 3D monster vocals, vehicles, adaptive music stems, Uncle motif, and Endings A–E.
- **Final Verification Results (all executed cleanly after final audio & `.import` changes):**
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` -> exited `0` (all new and re-encoded audio imported; `update_import_loop_flags()` confirmed `(0, 0)` mismatches).
  - `python tools/run_godot_check.py parsecheck_final res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck` -> `"exit_code": 0, "passed": true, "runtime_errors": [], "shutdown_leaks": []`.
  - `python tools/run_godot_check.py full_audio_final_2 res://debug_tools/c1_harness.tscn --timeout 2400 --args full` -> **`[C1-RESULT] failures=0 actual_ending=true`**, `"exit_code": 0, "passed": true, "runtime_errors": []` (log: `evidence/shots/full_audio_final_2.console.txt`). *(Note: an earlier playthrough `full_audio_final` on random Escape seed `1735021832` failed due to pre-existing unreachable `cutters` spawn in `Caja_005`; re-running on `full_audio_final_2` completed all chapters and returned to main menu cleanly with 0 failures and 0 audio errors.)*
  - `python tools/voice_v2_rules_test.py` -> **`ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED (0 failures, 0 storm overlaps)`**.
  - `python tools/audit/bug_hunt.py` -> **`HIGH 0  MED 0  LOW 12  -> docs/BUG_HUNT.md`** (zero missing imported files, zero missing Urdu gaps).
  - `python tools/audio_match_levels.py --check` -> `Checking 1264 audio files against AUDIO_MIX_RULES targets (apply=False)... Off-target files: 1` (`voice_final/en_dg/nadeem_diary_read.ogg` intentionally kept at `-17.8 LUFS` / `-1.9 dBTP` to stay safely below `-1.0 dBTP`).
  - `python tools/audio_inventory.py` -> `total_files: 1617`, `total_bytes: 74096965` (`74.1 MB`), `sample_rate_gt_44100_count: 0`.

---

## Consolidated Wiring Requests for Claude

Protected scripts (`scripts/systems/`, `scripts/player/`, `scripts/enemy/`, `scripts/ai/`, `scripts/cinematics/`, `scripts/fx/`) and `.tscn` scenes were kept untouched per project rules. Wire these hooks to activate every new cue:

1. **Gentle Scares Accessibility Toggle (`scripts/systems/settings_menu.gd` / `scripts/systems/accessibility.gd` -> `AudioMix.set_gentle_scares`)**:
   - Call `preload("res://scripts/audio/audio_mix.gd").set_gentle_scares(enabled)` when toggling "Reduce Jump Scares" / "Gentle Scares" in settings (`RecordedSFX.stream()` automatically swaps to `_soft.ogg` and `AudioMix.cap_stinger_db()` caps stingers at `-6 dB`).
2. **Stinger Floor Cap & Scare Types (`scripts/fx/jumpscare_fx.gd`, `sting()`, `STING_LAYERS`)**:
   - Wrap requested stinger `volume_db` with `AudioMix.cap_stinger_db(vol_db, ambient_floor_db)` to enforce the `<= +6 dB` ceiling above the room ambient floor, and call `RecordedSFX.stream("scare_a")`, `"scare_b"`, `"scare_c"`, or `"cellar_blow"` directly.
3. **Monster 3D Non-Verbal Vocals & Catch Reveal (`scripts/ai/guest_vocalizer.gd`, `scripts/enemy/guest_ai.gd`)**:
   - Replace procedural/legacy vocal tones in `guest_vocalizer.gd` with `RecordedSFX.play_at(body, ...)` for `monster_idle_breath`, `monster_click_breath`, `monster_search_growl`, `monster_spot`, `monster_chase_scream`, and `monster_lose_hiss`.
   - In `guest_ai.gd` catch sequence, call `RecordedSFX.play_at(self, "monster_catch_shift")` when Chachu shifts to monster form.
4. **Expanded Player Footstep Surfaces, Stairs, Landing & Body Foley (`scripts/player/player_controller.gd`, `scripts/systems/audio_manager.gd`)**:
   - Update `_footstep_surface()` and step triggers in `player_controller.gd` to detect `wood_upstairs` (2nd floor), `cellar_stone` (cellar), `gravel` (outdoor/forest track), `mud` (wet ground/station), and `wet_tile` (wet porch/rain); cycle `step_01..06.ogg`, `crouch_01..03.ogg`, `run_01..03.ogg`, `stairs/stair_01..06.ogg`, and `landing/land_01..04.ogg`.
   - Trigger `real/body/breath_{calm,scared,exhausted}_01..03.ogg`, `breath_hold.ogg`, `breath_release.ogg`, `heart_{calm,anxious,frantic}_loop.ogg`, `cloth_crouch_01..03.ogg`, `hand_on_door_01..02.ogg`, and `stumble_01..02.ogg` from breathing/hiding/door/stamina states.
5. **Petrol Station & Captive Dry Storm Beds (`scripts/cinematics/station_opening.gd`, `scripts/systems/captive_ambience.gd`)**:
   - In `station_opening.gd` (`_lights_and_sound`, `_tube`, `_on_pump`, shop enter), replace `amb_electric_hum.tres` with `assets/audio/ambience/station/station_{canopy_hum,tube_buzz,pump_hum}_loop.ogg`, `station_traffic_pass_01..02.ogg`, and `station_door_bell.ogg`.
   - In `captive_ambience.gd` (`WIND`), replace `wind_outside_a/b.mp3` with `assets/audio/ambience/captive/captive_wind_moan_loop.ogg`.
6. **Escape Car & Intro Wipers (`scripts/systems/escape_house.gd`, `scripts/cinematics/intro_director.gd`)**:
   - In `escape_house.gd` (`_start_car()` line 1123/1127 and drive-off line 1191), replace `ItemSfx.play(get_tree(), "load")` placeholders with `assets/audio/real/horror/car_start_escape.ogg` and `car_rev_away.ogg`. (`car_gravel_loop.ogg` at line 1175 is now present and auto-detected.)
   - In `intro_director.gd`, play `res://assets/audio/real/horror/wiper_swish.ogg` on a synchronized wiper cadence while `storm_in_car == true`, and ensure direct voice fallback loads use `.ogg` instead of converted `.wav`.
7. **Full Ending Themes A–E, Uncle Motif & Single Adaptive Stack (`scripts/systems/ending_sequences.gd`, `scripts/systems/audio_manager.gd`)**:
   - Route Endings A–E to `RecordedSFX.stream("music_ending_a_long")` .. `"music_ending_e_long"` (64–72 s non-looping endings that fade to silence), play `motif_uncle_warm.ogg` on family photo/card inspection and `motif_uncle_broken.ogg` during the Chapter 1 evening.
   - Disable legacy `_update_dynamic_music()` stem stacking once `AudioDirector`'s matched `90 BPM / 32 s` adaptive stems are active so both systems do not layer together.
8. **Missing Box-1 Voice Cue & Stealth Whispers (`scripts/systems/story_quest_director.gd`, `scripts/systems/escape_house.gd`)**:
   - Pass `"aarav_box_1_v3"` to `_say()` at `story_quest_director.gd:3408` (`"Shoes. A school ID. Bilal Ahmed... seventeen."`).
   - In `story_quest_director.gd` and `escape_house.gd` (`_play_bark()`), resolve `<stem>_whisper.ogg` when `is_hiding` is true.

---

## Limitations & Audit Notes

- `tools/audit_soundscape.py` requires `--source-baseline <dir>` pointing to the original pre-edit audio directory when `docs/AUDIO_SOUNDSCAPE_AUDIT.json` already exists; without a separate backup folder argument it exits with usage guidance.
- `tools/audio_audit.py` inspects the 145 legacy `.tres` PCM resources under `assets/audio/`, which remain intentionally on disk for `ResourceLoader.exists()` checks while `scripts/audio/recorded_sfx_loader.gd` intercepts and serves the normalized `.ogg` streams at runtime.
- New audio layers added to existing cues (`station_*`, `scare_*`, `monster_*`, `breath_*`, `heart_*`, `car_start_escape.ogg`, `car_rev_away.ogg`, `music/endings/ending_a..e.ogg`, `motif_uncle_*`, and `<stem>_whisper.ogg`) await Claude's wiring into the protected scripts listed above before triggering in-game.
- No `git commit` or `git push` was run.
