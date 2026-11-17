# Prompt for a helper agent (DeepSeek Flash or any coding agent): verify the 17 Nov work, then commit

Paste everything below the line.

---

You are verifying THE UNCLE (Godot 4.7.2, GDScript) at `G:\Games For Playstore\the-uncle`, branch
`feature/phase-c-gameplay-quality`. Two agents changed the game today; your job is to run the checks, look at every
screenshot, and commit if all is clean. Do not change game code unless a check fails; if one fails, report the exact
log lines and stop.

Rules: never print or write API keys; never push; only one Godot process at a time
(`tasklist | findstr /i godot_v` first - if one is running, wait); never edit `default_bus_layout.tres`.

Already done (do not repeat): key/personal-data scan clean; `python tools/audit/bug_hunt.py` = HIGH 0, MED 0.

1. Parse check:
   `python tools/run_godot_check.py v_parse res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`
   → `"passed": true`.
2. Full playthrough (25-40 min), on the layout that failed last time (Claude fixed item placement on 18 Nov: an item
   can no longer land in a box hidden behind a bed's hide zone or out of reach):
   `python tools/run_godot_check.py v_full res://debug_tools/c1_harness.tscn --timeout 2700 --args full seed=41504827`
   (the log line `[Escape] item cutters at (349.46, 4.04, -128.28)` confirms the new placement)
   → `evidence/shots/v_full.console.txt` must contain `[C1-RESULT] failures=0 actual_ending=true` and no `SCRIPT ERROR`.
3. Look at EVERY new `evidence/shots/c4_full_playthrough_*.png` from this run (newest 50-60 files). Report anything
   wrong: camera inside walls / roof / bushes, characters through walls, black or empty frames, an empty pickup card,
   a mirrored or oversized dash flag, English text where Urdu was chosen, overlapping UI.
4. If 1-3 are clean, commit (do not add the zip, `GEMINI_*.md`, `THE_UNCLE_DIALOGUE_REWRITE_REPORT.md`, or Argon's
   untracked art: `assets/characters/*`, `assets/props/bedding|laundry|rail`, `assets/textures/house`,
   `docs/ARGON_ART_REPORT.md`):
   ```
   git add -A scripts scenes data debug_tools docs tools assets/audio assets/ui project.godot
   git reset -q docs/ARGON_ART_REPORT.md
   git commit -m "feat: voices off by default (typewriter dialogue, Off/English/Urdu choice), controller support, pose blend, Chachu walk/door fixes, car exit camera, dash flag, hall lighting, ending text; Hydrogen: re-voiced lines, new dialogue, monster/footstep/station/Pakistani audio" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
   ```
5. Report: the result line, the screenshot findings, and the commit hash.

Open item to tell the developer (not yours to fix): Hydrogen's 10 new ElevenLabs takes (`noor_meal_eat`,
`noor_meal_refuse`, `noor_after_meal_effect`, `noor_freezer_discovery`, `noor_gate_escape`, en + ur) are not logged
in `docs/ASSET_LICENSES.md`; if they came from a free ElevenLabs plan they are non-commercial and must be regenerated
(Deepgram / Gemini) before release.
