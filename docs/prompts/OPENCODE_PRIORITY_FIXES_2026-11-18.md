# Prompt for an OpenCode model (recommended: DeepSeek V4.1 Flash; second choice: Nemotron 3.5 Super): the four most important fixes before more friends play

Paste everything below the line.

---

You are fixing THE UNCLE, a first-person PSX-style horror game in Godot 4.7.2 (GDScript) at
`G:\Games For Playstore\the-uncle`, branch `feature/phase-c-gameplay-quality`. A review build went to the developer's
friends today. Do the four tasks below in order, prove each one with numbers, and write a report.

## Rules (hard)
- Never print or write API keys or personal data. Never push.
- One Godot process at a time: `tasklist | findstr /i godot_v` before every run; wait if one is running; never kill one.
- Do not edit `project.godot`, `default_bus_layout.tres` or any `.tscn`. GDScript warnings are errors: give every
  Variant `:=` an explicit type. After adding a `class_name`, run once:
  `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
- After every code change: `python tools/run_godot_check.py p_<n> res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`
  passes, and `python tools/audit/bug_hunt.py` stays HIGH 0 MED 0.
- Small, targeted fixes with a one-line comment saying why (date 18 Nov). No rewrites, no new features.
- Never `python -` (stdin scripts hang): write scripts to a file and run them with `< /dev/null`.
- Look at every screenshot you take (4-column contact sheet with Python PIL, then read it).

## Test harness
`python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout <s> --args <mode> [extra]` runs a
`func run_<mode>()` in `debug_tools/c1_harness.gd`. Logs go to `evidence/shots/<name>.console.txt`, screenshots to
`evidence/shots/`. Useful modes: `arrival`, `census` (draw counts by owner), `spikehunt`, `startle`; extra args
`noshots`, `watch` (the brightness sampler GLM added: logs `BLACKWATCH` lines), `textmode`, `seed=<n>`. Full run:
`--args full textmode` (25-40 min) must end `[C1-RESULT] failures=0 actual_ending=true`. Read the "Open bugs" table
in `docs/POLISH_WORK_PLAN.md` and `docs/GLM_BUG_HUNT_REPORT_2026-11-18.md` first.

## Task 1 - the black screen at the start of the game (B22, the developer's "ground goes black")
When the house scene starts, the picture stays fully black for about 5 s (mean luminance 0.0000-0.0098) while the
camera's auto-exposure ramps up from dark. Find where exposure is set: the `WorldEnvironment` / `Environment` and any
`CameraAttributesPractical` / `auto_exposure` settings in `scripts/` (grep `auto_exposure`, `exposure`,
`CameraAttributes`, `tonemap_exposure`). Fix it so the first gameplay frame already has the settled brightness:
start the exposure at its settled value (or turn auto-exposure off until the first frame after the load and then
blend it in over 0.5 s). Do not change the night look. Prove it with `--args arrival watch noshots`: no frame under
15 % brightness after the scene's own fade-in, and one screenshot at 0.5 s showing the porch lit as usual.

## Task 2 - the hitch when the petrol station hands over to the house (plan item 9d)
At the hand-over, the station's whole node tree is freed in one frame and the arms and torch are drawn for the first
time. Measure first: log every frame over 40 ms with the story stage, using a mode based on `run_arrival` (no
screenshots). Then:
- free the station tree in chunks (`queue_free` a few children per frame with `await get_tree().process_frame`) - see
  `shut_down()` in `scripts/cinematics/station_opening.gd`;
- warm up the first-person arms and torch before the hand-over: make them visible for one frame off-screen or include
  their materials in the shader warm-up `scripts/fx/shader_warmup.gd`.
Report the before / after worst frame and the count of frames over 40 ms.

## Task 3 - fewer things drawn inside the house (B8, J5)
From the driveway the game draws the furnished interior: ~865 nodes, 1440 surfaces, 1293 casting shadows
(`census` mode). `scripts/systems/occluder_builder.gd` builds one occluder from the house shells (PC only).
- Measure `census` and frame time at three spots: the driveway, the dining room, the upstairs hall.
- Turn off `cast_shadow` on small interior props (largest side under 0.6 m: cups, books, plates, small decor) - shadow
  passes are not occlusion-culled, so these are pure cost. Do it where the house props are set up (find where
  `HouseModel` children get their materials; `scripts/systems/perf_tuner.gd` already toggles `casters_off`).
- Check that only the lamp nearest the player in each room keeps `shadow_enabled` (light count was "RED 14 of 47").
- Report draws and frame time before / after at the three spots. Nothing may visibly change except fewer tiny shadows.

## Task 4 - did Hydrogen wire its sounds? (plan item 13; check only, change nothing)
For each item, grep the code and say WIRED (file:line where it plays) or NOT WIRED:
1. Monster voice: `assets/audio/real/monster/` files (`monster_idle_breath`, `monster_click_breath`,
   `monster_search_growl`, `monster_spot`, `monster_chase_scream`, `monster_lose_hiss`, `monster_catch_shift`) in
   `scripts/ai/guest_vocalizer.gd` / `scripts/enemy/guest_ai.gd`.
2. Footsteps by surface (`wood`, `tile`, `carpet`, `concrete`, `cellar_stone`, `grass`, `gravel`, `mud`) and
   `crouch_`, `run_`, `stairs/`, `landing/`, breath states, `cloth_crouch`, `stumble` in `scripts/player/player_controller.gd`.
3. Whisper takes (`*_whisper.ogg`) while hiding, in `_play_voice_line` (story director) and the escape house `_say`.
4. Petrol station loops (canopy hum, tube buzz, pump, passing vehicles, shop door bell) in `scripts/cinematics/station_opening.gd`.
5. Intro wipers (`wiper_swish.ogg` per stroke) in `scripts/cinematics/intro_director.gd`.
6. `motif_uncle_warm.ogg` and `motif_uncle_broken.ogg` in `scripts/systems/story_quest_director.gd`.
7. The Pakistani soundscape (`assets/audio/pakistani/`: rickshaw, horns, dogs, generator, shop radio, fan, wall
   clock, water pump, dawn birds) in `scripts/audio/ambience_beds.gd` / `scripts/audio/night_audio.gd`.
Also list any audio file under `assets/audio/` that no script or `.tres` references (unused).

## Hand over
1. One full run: `--args full textmode` → `failures=0 actual_ending=true`; read every screenshot of it.
2. Write `docs/OPENCODE_PRIORITY_REPORT_2026-11-18.md`: per task what you found (log lines), what you changed
   (file, function, why), before / after numbers; for task 4 the WIRED / NOT WIRED table and the unused-files list.
3. Update the "Open bugs" table in `docs/POLISH_WORK_PLAN.md`.
4. If the full run passed and bug_hunt is HIGH 0 MED 0, commit only your changes:
   `git add scripts debug_tools docs` then
   `git commit -m "fix: start-of-game black screen, station hand-over hitch, fewer interior draws; audio wiring audit"`.
   Do not add art folders, zips or `GEMINI_*.md`.
