# Prompt for Hydrogen (Gemini 4, high thinking): production - re-voice the whole game, put the new dialogue in, wire every sound you made, and give the world a Pakistani soundscape

Paste everything below the line into Hydrogen. This is a **production** job: every part ends in new files in the game
and code that plays them, verified in the running game. Not a review, not a report-only pass. Work in order, keep
`docs/HYDROGEN_PRODUCTION_REPORT.md` up to date as you go, and finish every part.

---

You did the QA pass, the bake-off and the dialogue rewrite (`data/dialogue_rewrite.json`, 190 lines, 174 changed).
Claude verified and committed your fixes (it replaced the box-shaped cellar shoes with modelled ones and cached the
microwave's director lookup). Now the work that is still missing: **the new dialogue is not in the game and not
voiced**, and **many of the sounds you built in the audio pass still do not play** because their hooks were never
wired. You are allowed to edit the scripts named in each part below this time; everything else stays as it is.

## Rules
- Keys only from environment variables (`GEMINI_API_KEY`, `GEMINI_API_KEY_2`, `DEEPGRAM_API_KEY`,
  `ELEVENLABS_API_KEY`, `OPENROUTER_API_KEY`). Never print or write a key; never ask for one. No personal data of the
  developer in any request.
- **Quota**: Gemini TTS free tier is ~10 requests/day per key. Use both keys, batch several lines per request where the
  API allows (multi-speaker / long text, then split on silence), cache every result on disk
  (`evidence/tts_cache/<engine>/<voice>/<sha1 of text+style>.wav`) so nothing is ever generated twice, and when a key
  is exhausted switch engine per the plan in Part 1 instead of stopping.
- Licences: generated audio logged in `docs/ASSET_LICENSES.md` + `assets/licenses/GAME_CREDITS.txt`; any sound from
  outside: CC0 only (or CC-BY with the credit written down). No non-commercial model or sound.
- Only edit the files each part names. Never `project.godot`, `default_bus_layout.tres` or any `.tscn`.
- One Godot process at a time: `tasklist | findstr /i godot_v` before every run; wait if one is running; never kill
  another. GDScript warnings are errors (give a Variant `:=` an explicit type).
- After every part: `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`
  must pass. No git commits (the developer commits).

## Part 1 - re-voice every line (the new text from `data/dialogue_rewrite.json`)
Engines, from your own bake-off:
- **English**: Deepgram Aura-2 (it was clean). One fixed voice per character for the whole game - pick and write
  them in `data/voice_cast.json` (character → engine, voice id, style). Noor young and tired; Chachu warm, old, a
  little too warm; Farhan a Pakistani police officer; the attendant an older Pakistani man; newsreader and TV anchor
  broadcast style.
- **Urdu**: Gemini `gemini-3.1-flash-tts-preview` (your bake-off: clean Pakistani Urdu, ق/خ/غ/ز/ف kept) with the same
  voice per character as before (Noor `Achird`, Chachu `Orus`, Farhan `Charon`...). Feed **Nastaliq**, put the accent
  and emotion in the system/style instruction (never in the spoken text - your test showed the 3.8 models read the
  instructions aloud). When both keys are exhausted for the day, continue with `local_matcha_ur` **only** for short
  barks and whispers where your listening test said it is good; mark every such file in the cast file so the
  developer can hear them first.
- Every voiced line in `data/dialogue_rewrite.json` → English and Urdu takes; every `whisper: true` line → also a
  `<stem>_whisper.ogg` in both languages (half-voice, close, breathy; not just quieter).
- Files: `assets/audio/voice_final/en/<stem>.ogg` **and** `voice_final/en_dg/<stem>.ogg` (the game reads both
  names), `voice_final/ur/<stem>.ogg`, barks in `voice_final/{en,ur}/barks/`. Mono, 44.1 kHz, Ogg q5, -16 LUFS,
  ≤ -1 dBTP, ≤ 0.15 s silence each end. Back up every file you replace to
  `G:/Games For Playstore/TheUncle_Assets/backups/voice_prod_20261117/` first.
- Radio / TV lines keep the speaker EQ you made. Listen to every take (you have audio input); redo any with a wrong
  word, a Hindi pronunciation, clipped ends or a flat read.
- Then `python tools/build_lip_sync.py` and `python tools/build_dialogue_master.py`: zero `no_en_take` / `no_ur_take`.

## Part 2 - put the new dialogue into the game
Write `tools/apply_dialogue_rewrite.py` and run it:
- For every entry: replace the **English string literal** of that line at each place in `sources`
  (`scripts/...gd:LINE` - find the exact old string on or near that line; never a fuzzy replace), in
  `data/voice_v2_script.json` (`en`, `ur_caption`; drop `hi_spoken`), `data/chacha_barks.json` (`en`, `ur`, and remove
  any `hi`), and `data/i18n_ur.json` (`dialogue[stem]` = new Urdu; `strings[new English]` = new Urdu; delete the
  entry for the old English when nothing uses it any more).
- Lines in the escape house use the stem rule `esc_` + the first seven words of the English: when the English changes,
  the stem changes - rename the take files to the new stem in the same run so they keep matching (list old → new).
- Keep `timing_critical` lines within ±25 % of the old length; if a new take is longer, shorten the line, don't stretch
  the scene.
- Dry-run first (print every change), then apply. Then parsecheck, `python tools/audit/bug_hunt.py` (HIGH 0, MED 0)
  and `python tools/audit/voice_and_urdu_gaps.py` (no voice 0, no Urdu 0).
- You may edit the string literals of spoken lines in: `scripts/systems/story_quest_director.gd`,
  `scripts/systems/escape_house.gd`, `scripts/systems/captive_chapter.gd`, `scripts/cinematics/intro_director.gd`,
  `scripts/cinematics/station_opening.gd`, `scripts/ai/chacha_voice.gd`, `scripts/world/cellar_world.gd`.
  Nothing else in those files.

## Part 3 - wire the sounds you made in the audio pass (they are on disk, the game does not play them yet)
Each one: make it play in the right moment, at the right level, then prove it (a harness log line or a capture).
1. **Chachu's monster voice** (`assets/audio/real/monster/`): in `scripts/ai/guest_vocalizer.gd` replace the old /
   procedural tones with `RecordedSFX.play_at(body, ...)` for `monster_idle_breath`, `monster_click_breath` (near,
   searching), `monster_search_growl` (searching), `monster_spot` (the moment he sees you), `monster_chase_scream`
   (chase start, not every second), `monster_lose_hiss` (he loses you). Rate-limit each cue (min gaps), never two at
   once. In `scripts/enemy/guest_ai.gd` play `monster_catch_shift` at the catch - add only that one call, in the catch
   function, nothing else in that file.
2. **The player's footsteps and body** (`scripts/player/player_controller.gd`, only the footstep / breath / landing
   code): detect the surfaces `wood`, `wood_upstairs` (y > 3 in the house), `tile` (kitchen, bathroom), `carpet`,
   `concrete`, `cellar_stone` (the cellar), `grass`, `gravel` (the forest track, the driveway), `mud`, `wet_tile`;
   cycle `step_01..06`, `crouch_01..03` when crouching, `run_01..03` when sprinting, `stairs/stair_01..06` on stairs,
   `landing/land_01..04` after a fall/jump; never the same take twice in a row; ±4 % pitch. Breath states
   (`breath_calm/scared/exhausted`), `breath_hold` / `breath_release` with the existing hold-breath system,
   `cloth_crouch` on crouch, `stumble` when stamina runs out.
3. **Whispers while hiding**: when the player is hidden (`player.hidden_in_spot`), a spoken line plays its
   `<stem>_whisper.ogg` if it exists (in the voice-line player in `story_quest_director.gd` / `_play_voice_line`, and
   the escape house's `_say`).
4. **The petrol station** (`scripts/cinematics/station_opening.gd`, sound code only): the canopy hum, the buzzing
   tube, the pump, two passing vehicles that fade off, the shop door bell when the door opens - from your
   `assets/audio/ambience/station/` set, as 3D sources at their real places.
5. **The intro drive** (`scripts/cinematics/intro_director.gd`, sound code only): `wiper_swish.ogg` on every wiper
   stroke while the wipers run (`wagon_model.gd` has the phase - read it from the car, do not edit the car script).
6. **Uncle motif and endings** (`scripts/systems/story_quest_director.gd`, sound code only): `motif_uncle_warm.ogg`
   once, softly, when Noor first sees the family photo / at dinner; `motif_uncle_broken.ogg` at the cellar reveal.
   (The ending themes and the end-credits roll already play - leave them.)

## Part 4 - a Pakistani world you can hear
The game is set in Karachi-like Gulshan Enclave and is proudly made in Pakistan. Build (CC0 sources or your own
synthesis) and wire into `scripts/audio/ambience_beds.gd` / `scripts/audio/night_audio.gd`:
- the street before the storm peaks: a distant rickshaw two-stroke passing, a far horn or two, street dogs barking far
  off, a distant generator hum from a neighbour's house during the blackout (UPS / load-shedding is part of life);
- the petrol station: a small radio inside the shop playing faint, indistinct Urdu radio chatter (generated speech,
  not a real station, not music with lyrics), a ceiling fan;
- the house: a wall clock, the fridge, a ceiling fan in the bedroom (off during the blackout), the water tank pump
  starting once at night;
- dawn in the gate / police endings: birds (crows, mynas) waking. (No azaan unless the developer asks for it.)
Everything quiet, layered, 3D where it has a place, mono for point sources, -26 LUFS beds, never louder than the voices.

## Part 5 - prove it and hand over
1. `--import` once, parsecheck, then the full playthrough:
   `python tools/run_godot_check.py hyd_full res://debug_tools/c1_harness.tscn --timeout 2700 --args full` →
   `[C1-RESULT] failures=0 actual_ending=true`.
2. Record it: `python tools/run_godot_check.py hyd_movie res://debug_tools/c1_harness.tscn --timeout 9000 --movie evidence/video/full_playthrough_v2.avi --args full`,
   then convert to MP4 with the ffmpeg from `imageio_ffmpeg` (H.264 CRF 26, AAC 128k) and delete the AVI. Watch it and
   fix anything wrong you hear (wrong line, overlap, too loud / quiet, a sound in the wrong place). Re-run the voice
   reels: `python tools/build_voice_reel.py`.
3. `docs/HYDROGEN_PRODUCTION_REPORT.md`: per part what you made and wired (file, where it plays, level), the cast
   table, which takes are local-engine and need the developer's ear, old → new stems, every script change (file,
   function, what), the check results. Don't commit; tell the developer it is ready for Claude to verify.
