# Prompt for Hydrogen (Gemini, high thinking): finish the audio - wet footsteps, clean the unused files, and tune the text-only mix

Paste everything below the line.

---

Your audio work is in the game: an audit on 18 Nov (`docs/OPENCODE_PRIORITY_REPORT_2026-11-18.md`, task 4) found every
cue WIRED - monster voice, all footstep surfaces, breath, whispers, station loops, wipers, both Uncle motifs and the
Pakistani soundscape. Three jobs are left. Since 17 Nov **the game ships with the voices OFF by default**: characters
are silent and their lines type out on screen with a soft key-tick (`scripts/ui/typewriter.gd`,
`assets/audio/ui/text_tick_01..04.wav`); English or Urdu voices are an option. So most players now hear the game
WITHOUT dialogue - the world's sound has to carry the horror on its own.

## Rules
- Keys only from environment variables; never print or write one; no personal data in any request.
- Licences: CC0, or CC-BY with the credit written down; log anything new in `docs/ASSET_LICENSES.md` and
  `assets/licenses/GAME_CREDITS.txt`. No non-commercial sources.
- Edit only the files each part names. Never `project.godot`, `default_bus_layout.tres` or any `.tscn`.
- One Godot process at a time (`tasklist | findstr /i godot_v`; wait, never kill). GDScript warnings are errors.
- After every part: `python tools/run_godot_check.py h_parse res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`
  passes and `python tools/audit/bug_hunt.py` stays HIGH 0 MED 0. No git commits.

## Part 1 - wet footsteps (`scripts/player/player_controller.gd`, the footstep surface code only)
The 12 `assets/audio/footsteps/wet/*` takes are never played: the surface detection never returns `wet`. Outdoors
while it rains (the storm is on: `Engine.get_meta("storm_in_car", false)` is false and the rain system is active -
read how `scripts/world/storm.gd` / the rain code expose "raining"), steps on the driveway, porch, garden path,
patio, the captive house yard and the escape track use the wet set; the porch and patio tiles use it whenever
wet. Indoors never. Same rules as the other surfaces: cycle takes, never the same one twice in a row, ±4 % pitch.

## Part 2 - unused audio
The audit lists 48 files no script references. For each group decide and act:
- `voice/tape_*.ogg` (8) and anything else from the removed VHS tapes: tapes are cut from the game - move them to
  `G:/Games For Playstore/TheUncle_Assets/backups/unused_audio_20261118/` (keep the folder structure) and remove their
  `.import` files.
- `actor_boot` (5), the 4 old storm beds, the 7 stray UI takes: if a better place in the game exists for one (say
  so and wire it in the file that owns that moment), use it; otherwise move it to the same backup folder.
- Never delete; always move. Then re-run the audit's unused check and confirm 0 (or list what stays and why).
This shrinks the build; report the MB saved.

## Part 3 - the mix with the voices off (the default)
1. Record the full run in text mode:
   `python tools/run_godot_check.py hyd_text_movie res://debug_tools/c1_harness.tscn --timeout 9000 --movie evidence/video/full_playthrough_textmode.avi --args full textmode`
   then convert to MP4 with the ffmpeg from `imageio_ffmpeg` (H.264 CRF 26, AAC 128k) and delete the AVI.
2. Watch and listen to all of it. Write a timestamped review (`docs/HYDROGEN_TEXTMODE_MIX_REVIEW.md`): every moment
   that feels empty without the voice, too quiet, too loud, a sound in the wrong place, a typewriter tick that is
   annoying or inaudible, music that fights the text, a scare that lands flat without the line.
3. Fix what is yours: levels and ducking in `scripts/audio/audio_director.gd`, `scripts/systems/audio_manager.gd`
   (the mix code only), `scripts/audio/ambience_beds.gd`, `scripts/audio/night_audio.gd`; the tick level and
   per-speaker pitch in the `VOICES` table of `scripts/ui/typewriter.gd` (that table only). With voices off, the music
   and ambience should duck a little less on a typed line (there is no voice to make room for) - check
   `_begin_voice_duck` callers and make the duck depth depend on `I18N.voices_on()`.
4. Spot-check the voices-on mix too: `--args full` for the first 10 minutes (porch, dinner, TV) - nothing worse than
   before.

## Hand over
`docs/HYDROGEN_AUDIO_FINISH_REPORT.md`: per part what you changed (file, function, level), the files moved (with MB),
the review with timestamps and what you fixed for each, the check results. Tell the developer it is ready for Claude
to verify.
