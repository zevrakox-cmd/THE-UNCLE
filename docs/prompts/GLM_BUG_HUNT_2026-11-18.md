# Prompt for GLM 5.3 Flash (or DeepSeek): find and fix the bugs before the friends' review build

Paste everything below the line. Run it after the verify-and-commit prompt
(`docs/prompts/VERIFY_AND_COMMIT_2026-11-17.md`) has committed.

---

You are a bug hunter on THE UNCLE, a first-person PSX-style horror game in Godot 4.7.2 (GDScript) at
`G:\Games For Playstore\the-uncle`, branch `feature/phase-c-gameplay-quality`. In a few days the developer gives a
Windows build to friends for reviews. Your job: find the bugs a player would notice, fix the ones you can fix safely,
prove each fix, and write everything down. Work through the tasks in order; finish each one before the next.

## Rules (hard)
- Never print or write API keys or personal data. Never push. Commit only at the end, as described in "Hand over".
- One Godot process at a time: run `tasklist | findstr /i godot_v` before every run; if one is running, wait. Never kill
  another process.
- Do not edit `project.godot`, `default_bus_layout.tres` or any `.tscn`. GDScript warnings are errors: give every
  Variant `:=` an explicit type (`var x: Variant = ...`). After adding a new `class_name`, run
  `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` once.
- After every code change: `python tools/run_godot_check.py p_<n> res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`
  must pass, and `python tools/audit/bug_hunt.py` must stay at HIGH 0 MED 0.
- Measure with log numbers first; take screenshots only to confirm. LOOK at every screenshot you take: build a
  4-column contact sheet with Python PIL and read it, never just count files.
- Small, targeted fixes, each with a short comment saying why (date 18 Nov). No rewrites, no new features.
- Never `python -` (stdin scripts hang): write scripts to a file and run them with `< /dev/null`.

## How the test harness works
`python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout <s> --args <mode> [extra]` runs
`debug_tools/c1_harness.gd` in a window. Output: `evidence/shots/<name>.console.txt` (all prints; harness lines start
with `[C1]`), screenshots `evidence/shots/<prefix>_NN_<label>.png`. Modes are `func run_<mode>()` in the harness: read
a few (`run_arrival`, `run_startle`, `run_census`, `run_posefade`, `run_lookspot`) and copy their style for new ones.
Useful extra args: `noshots` (skip screenshots), `seed=<n>` (replay one captive-house item layout), `textmode`
(voices off, the shipped default). The full playthrough is `--args full` (25-40 min, ends with
`[C1-RESULT] failures=0 actual_ending=true`).

## Tasks

### 1. Item layouts: no seed may soft-lock the escape
The captive house places 13 items at random (`scripts/systems/escape_house.gd`, `_place_items`, `_pick_spot`,
`_reachable`). On seed 41504827 the wire cutters landed where nobody could take them (fixed 18 Nov). Make sure no other
seed does this:
- Add a harness mode `seedsweep` that, for 40 seeds, builds the captive layout (see `run_lookspot` for how to start
  the captive chapter) and, for every placed item, runs the harness's `find_reach_cell(proxy, 2.4)` on that item's
  interactable. Log `SWEEP seed=<s> item=<id> reachable=<bool>`. Use `noshots`.
- For every unreachable item: find out why (screenshot from the nearest floor point with `_place_and_shot`), fix the
  placement rule in `_reachable` / `_pick_spot` (not the harness), and re-sweep until all 40 seeds are fully reachable.

### 2. "The ground and background suddenly go fully black"
Reported by the developer, never reproduced. Likely suspects: the per-frame light fader in `scripts/systems/perf_tuner.gd`
(lights_faded), visibility ranges on the ground meshes, the occluder in `scripts/systems/occluder_builder.gd`
(Forward+ only), or the black fade rect not being cleared after a cut (`_fade_rect` in
`scripts/systems/story_quest_director.gd`).
- Write a mode that walks the outdoor areas (driveway, garden, the captive house yard, the escape track) while
  sampling the screen each 0.25 s: `get_viewport().get_texture().get_image()`, downscale to 32×18 and compute the mean
  brightness. Log any frame whose mean drops below 15 % of the previous second's mean, with position, camera
  direction and which fade/overlay nodes are visible. Screenshot those frames.
- Fix the cause you find and prove it with the same mode.

### 3. Real stutter (release-like)
The debug perf monitor's hitches are fixed; the developer still feels a stutter on scene changes. Measure on an idle
PC only (nothing else heavy running). Write a mode that logs every frame longer than 40 ms with the current story
stage and the last `[STORY]` line, during: the station → house hand-over, the first dinner, the blackout, the cellar
reveal → captive house. For each hitch, find what runs in that frame (a `find_children` over the whole tree, a
synchronous `load()` of a big resource, a node tree being built or freed in one frame) and spread or pre-load it
(`ResourceLoader.load_threaded_request`, build over several frames with `await get_tree().process_frame`, free
large subtrees in chunks). Report before/after frame times.

### 4. Falling through the road / out of the world
The developer reported falling through the road in the forest drive and the escape track. Add a mode that drives the
escape car route and walks the forest track edges in a grid (1 m steps), dropping a test body (or casting rays down
from 2 m) at each point: log every point with no floor within 3 m. Add collision where it is missing (follow the
existing `_build_track` code in `scripts/systems/escape_house.gd`) or a safe catch plane that returns the player to
the last safe spot (the player already has `reset_safe_spot`).

### 5. No HUD over cutscenes
During every cinematic (car drive in, door greeting, dinner, the startle zoom, sleep / wake, the cellar reveal, the
car escape, the endings) no objective, prompt, crosshair or phone icon may show. Write a mode that, at each
cinematic, logs which HUD controls are visible (`find_children` on the HUD canvas layers, `visible and
modulate.a > 0.05`). Hide what should not be there through the existing HUD functions in `story_quest_director.gd` /
`game_manager.gd` (`_hide_objective`, `set_prompt("")`, the crosshair helpers).

### 6. One full playthrough in text mode (the shipped default)
`--args full textmode` must end `failures=0 actual_ending=true`. Then read EVERY screenshot of the run (contact
sheets) and list anything that looks broken or unfinished: clipping, wrong text, English where Urdu was chosen,
empty panels, characters in walls, frames that are black for no story reason.

## Hand over
- Write `docs/GLM_BUG_HUNT_REPORT_2026-11-18.md`: for every task what you found (with log lines), what you changed
  (file, function, why), the before/after numbers, and anything you could not fix.
- Add every bug you found to the "Open bugs" table in `docs/POLISH_WORK_PLAN.md` with its status.
- If the final `full textmode` run passes and bug_hunt is HIGH 0 MED 0, commit only your own changes:
  `git add debug_tools scripts docs` then
  `git commit -m "fix: pre-review bug hunt (item reachability sweep, black-screen, stutter, fall-through, HUD over cutscenes)"`.
  Do not add the art folders, zips or `GEMINI_*.md` files.
