# Prompt for a free model (ChatGPT 6 Luna / DeepSeek): the ending gallery

Paste everything below the line.

---

THE UNCLE (Godot 4.7.2, GDScript) at `G:\Games For Playstore\the-uncle`, branch `feature/phase-c-gameplay-quality`.
Add an ending gallery so players replay to find all five endings.

Rules: no keys / personal data; never push; one Godot at a time (`tasklist | findstr /i godot_v` first, never kill one);
don't edit `project.godot`, `default_bus_layout.tres`, `.tscn`; GDScript warnings are errors; after each change
`python tools/run_godot_check.py p_parse res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck` passes.
Don't touch `scripts/cinematics/intro_director.gd` or `scripts/cinematics/station_opening.gd` (Claude is editing them).
No full playthrough.

1. **Record**: in `scripts/systems/story_quest_director.gd`, where the ending plays (`_play_ending_theme()` /
   `_ending_route`, keys `gate`, `door`, `car`, `police`, `caught`), add the route to a saved list
   `endings_found: Array` in `scripts/ui/accessibility.gd` (add the var, `load_settings` / `save_settings` lines like
   `voices_on`, then `mark_dirty()` + `flush()`).
2. **Show**: in `scenes/ui/main_menu.gd` add an `ENDINGS 2/5` button under CREDITS (only when at least one is found)
   opening an overlay built with `_overlay()` like CREDITS: five cards in a row (wrap on phones). A found ending shows
   its title (`_ending_title` texts from the director's ending constants: find where `_ending_title` is set per route)
   in `UI.FONT_TITLE`, BONE colour, and one line of its epilogue (`ENDING_*_LINES[0]`); a locked one is a dark card with
   a large "?" and "Not found yet". Style only from `scripts/ui/chilla_ui.gd` (fonts, BONE / DIM / BLOOD_HI, `UI.flat`).
   Urdu: every new string through `I18N.t()` and added to `data/i18n_ur.json` `strings`.
3. **Check**: a harness mode in `debug_tools/c1_harness.gd` that sets `A11y.endings_found = ["gate", "car"]`, opens the
   main menu scene, presses the button and takes a screenshot; look at it; fix layout problems at 1280×720 and at a
   phone size (`--resolution 800x360`).
4. Commit only your files: `polish: ending gallery (5 endings, saved, main menu)`. Report what you made.
