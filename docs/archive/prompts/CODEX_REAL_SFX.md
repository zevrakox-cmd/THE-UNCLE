# Task for Codex / GPT-6.1 Sol (extra-high thinking): replace the code-generated sound effects with real recordings

Project: THE UNCLE, a Godot 4.7.2 (GL Compatibility, GDScript) PSX horror game for Android + PC at
`G:\Games For Playstore\the-uncle`. Reply in English.

## Why
Many sound effects are synthesized in code (`scripts/systems/audio_manager.gd` has many `_generate_*` functions and
`_ensure_audio_files()`, writing `AudioStreamWAV` resources such as `assets/audio/*.tres`: footsteps, creaks, drips,
heartbeats, door sounds, stingers, the Guest's breath / thump / weep, ambient layers like `amb_*.tres`, `click.tres`,
`lullaby.tres`, ...). They sound synthetic and cheap. Replace every synthesized SFX with a real recording. Music and
voices are out of scope.

## Rules
- Licences: CC0 first (Freesound CC0 filter, Kenney, OpenGameArt CC0, Sonniss GDC bundles are royalty-free but NOT CC0 -
  allowed only if their licence text permits shipping in a commercial game; note it). Log EVERY file in
  `docs/ASSET_LICENSES.md` (author, link, licence) like the existing rows. A Freesound API key is in the git-ignored
  file `.freesound_key` - read it from there, never print it, never write it anywhere else.
- Already in the project and usable: `assets/audio/ambience/*.ogg` (README there lists sources), `assets/audio/sfx/**`
  (Kenney impacts, footsteps, doors), `assets/models/vehicles/arrival_sedan/audio/*.ogg`. Prefer these when they fit.
- Processing (ffmpeg at `C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe`):
  trim silence, mono for positional sounds, 44.1 kHz, loudness-normalise per category (one-shots peak ~ -3 dBFS,
  loops ~ -20 LUFS), seamless loop points for loops, Ogg Vorbis q5. Keep files small (Android APK).
- Put new files under `assets/audio/real/<category>/`. Keep the old `.tres` files (do not delete) but make the game use
  the recordings: either change the paths in code, or make `audio_manager.gd` prefer `assets/audio/real/...` when it
  exists. Every place that loads one of the synthesized sounds must end up playing the recording.
- Also fix: on Android `_ensure_audio_files()` tries to create directories inside the read-only game package at every
  launch (errors "Could not create directory: assets/audio/music/" etc. in logcat) and spends CPU synthesizing. Make it
  never write or synthesize on Android / in exported builds (`OS.has_feature("editor")` is the only place it may).
- Do NOT edit: `scripts/cinematics/*`, `scripts/ui/phone_ui.gd`, `scripts/vehicles/*`, `scenes/*`, `project.godot`,
  `export_presets.cfg`, `default_bus_layout.tres` (another agent works there). Do NOT commit.
- Godot: one Godot process at a time - check that no `Godot_v4.7.2*` process is running before you start one. You may
  run `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` after adding audio
  files, and a parse check of scripts you changed. Then a smoke test:
  `python tools/run_godot_check.py sfx res://debug_tools/c1_harness.tscn --timeout 400 --args porch` must report no
  `SCRIPT ERROR`.

## Deliver
1. A table: old synthesized sound -> new recording file -> source / licence -> where it is used.
2. The list of code changes.
3. Anything you could not replace and why.
