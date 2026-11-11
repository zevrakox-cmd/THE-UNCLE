# THE UNCLE — handoff for a new chat (written 2026-11-11)

Project: `G:\Games For Playstore\the-uncle`, Godot **4.7.2** (exact), GL Compatibility, branch `feature/phase-c-gameplay-quality`. Engine: `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe`. PSX-style horror, English + Urdu, developer **ABDUL MUEED LASHARY (Mueed)**, Lashary Studio. Reply to the user in English (he writes Hindi/Hinglish, often in caps, wants action not questions, low on usage: keep reads small, one engine run at a time).

## Standing rules (do not break)
- Do NOT commit/push/reset/discard without the user saying so in chat. He once clicked "commit" by mistake: ask before any commit.
- No fake 3D objects, no flat "overlay" cards (he rejected the eyelid cards, the fake switch lever, a plate popping out of the microwave). Real model positions. Supplied assets first: `G:\Games For Playstore\TheUncle_Assets`; internet assets only if missing, with the licence recorded in `docs/ASSET_LICENSES.md`.
- No cassette/tape system (removed). Real chin/jaw geometry for speech only. Keep `default_bus_layout.tres` untouched. No credentials in files (ElevenLabs only via env var).
- Tests: one engine run at a time (shared userdata), offscreen, `tools/run_godot_check.py`. Say honestly what was run vs human-verified.

## Where the game is
Committed (`8bf1ed7`, cleanup `a951951`): intro (procedural forest road, car already rolling, radio bulletin, player gets the wheel with W/S/A/D, autopilot after 4.5 s idle, auto-park, chase camera; `scripts/cinematics/intro_director.gd`, `jungle_road.gd`); CC0 GGBot wagon (`assets/models/vehicles/ggbot_wagon`, no interior); Uncle route planning (`_plan_walk_path`), TV evening (sofa, remote, news bulletin texture `scripts/fx/tv_news_screen.gd`), kitchen fridge/microwave (`scripts/systems/kitchen_appliances.gd`), 3D house main menu, tube light, bed sleep/wake, catch shows the grab first.
UNCOMMITTED (working tree): police-door fix in `story_quest_director.gd` (front door disabled as soon as the officer starts walking up, only the story's own door prompt answers); `Audio.silence_window()` in `scripts/systems/audio_manager.gd` + `_silence_before_reveal()` hooks (window figure, cellar-key scare, catch) — UNTESTED; eyelid cards removed from `scripts/characters/face_rig.gd`; harness updates `debug_tools/c1_harness.gd` (modes: tvscene, policetest, scout, cmap, probe_*, topdown, groundline, full...).
Last verified: `test_e2e_systems.tscn` 6/6 pass (before the latest edits). Full New Game -> ending run (`-- full`) was failing at the police scene; cause found (door could be opened while the officer was still approaching) and fixed; run 5 (`evidence/claude_2026_11_11/log_full_run5.txt`) was in progress — check its result first (`grep C1-RESULT`).

## Direction the user wants now
"Go the easier way like other games": a Chilla's Art style — mostly text lines, inner monologue, fixed interaction prompts, hard cuts/fades, a few static figures, ONE earned jump scare per act, engineered silence, a bitter erasure ending. Stop building heavy scripted acting (sit poses, carrying props, multi-step appliance sequences, long NPC walks) — each is expensive and a bug source. Keep the 3D house, story and endings.
Reference docs (read FOR_THE_UNCLE.md first, long reviews only for a timestamp): `docs/reference/stigmatized_property/FOR_THE_UNCLE.md`, `Qwen_4_Max+MiniMax.md` (reliable: full-video sheets + measured audio), `GEMINI_4_ARGON_REVIEW.md` (story detail only, unverified, contradicts Qwen on scare/shrine counts). Qwen (Qoder) is doing text tasks from `docs/reference/QWEN_TASK_1.md` (epilogue texts in `data/epilogue_texts.json`, `docs/reference/URDU_REVIEW.md`, `docs/reference/SCARE_BEAT_SHEET.md`) — do not edit scripts concurrently with him, he must not run Godot.

## Suggested plan
1. Read the run-5 result; fix anything left in the New Game -> ending route.
2. List every scripted sequence in `story_quest_director.gd` (~3400 lines) and mark each: keep / replace by "text line + cut or fade". Start with TV evening and kitchen/microwave.
3. Test and tune `silence_window` hooks; cap stingers per act in `scripts/systems/scare_scheduler.gd`.
4. Add 2-3 "seen once, gone on look-back" figures in the calm middle; bitter epilogue text for the good ending (use Qwen's file).
5. Remaining old TODO: bathroom switches, audio pass (quiet pacing, no irritating procedural ambience), clocks, perf, Windows review build, update `docs/DEV_REPORT.md`, `docs/MANUAL_TEST_ROUTE.md`, `docs/CODEX_DEVELOPMENT_CHECKPOINT.md`.

## Key facts (not obvious from code)
- Story stages live in `scripts/systems/story_quest_director.gd` (single owner); `story_checkpoint.gd` saves/restores flags — keep both in sync when changing flow.
- Uncle rig faces +X at yaw 0; seated pose helper `_apply_uncle_seated_pose`; house floor y ~0.65; colony road is left-hand traffic.
- Static batching (`static_geometry_batcher.gd`) hides originals of batched meshes: names containing door/tv/screen/control/etc. are excluded; add a name if you animate a house mesh.
- Harness: `Godot ... --path . res://debug_tools/c1_harness.tscn -- <mode>`; screenshots go to `evidence/codex_2026_11_11/`; logs to `evidence/claude_2026_11_11/`. `evidence/` and `build/` are git-ignored (25 GB).
- Models for reviews: GPT-6 Luna / 6.1 Sol = text+image only (no video); Qwen3.8 Flash/Max, MiniMax M3, Gemini take video.

## Update 2026-11-11 (later the same day) — working phase, story v3
- User rule: NO test runs any more (no e2e, no `-- full`). Build only; check visuals with screenshots
  (`c1_harness -- cellarshots`, `-- carshots`). He tests manually when the game is complete.
- Story bible rewritten: `data/story.md` v3 ("Family stays"). v2 (Ravi/VHS) is retired. Qwen's QWEN_TASK_1 epilogue
  work should follow v3: the endings' text now lives in `ENDING_A_LINES` / `ENDING_B_LINES` in story_quest_director.gd.
- Built: TV/bedtime/kitchen are hard cuts; cellar rebuilt from the retro pack (`scripts/world/cellar_world.gd`,
  real ground hole via `assets/shaders/ground_hole.gdshader`, padlocked door at the bottom); no chase before the
  cellar (still Uncle at the window gate and the garden fence, gone on look-back); the cellar box -> stick blow ->
  captive house; captive catches = CAUGHT card, 3 catches = Ending B; escape = text epilogue + Ending A.
- Parked wagon lowered to the visible driveway (y 0.08 in house.tscn); intro path end eased to the same height.
- New Aarav lines voiced with local Piper (assets/audio/voice_or), Urdu added to data/i18n_ur.json.
- The `-- full` harness route still expects the old cellar (bolt cutters/strange door): outdated, not maintained.
- Nothing committed.

## Cleanup 2026-11-11 (end of day)
- Project 27 GB -> 1.2 GB. Old agent packs/backups/templates removed from G:\Games For Playstore (only
  TheUncle_Assets, outnumbered-king, Godot exe and the-uncle remain). Old prompts, handoffs, phase reports, scratch
  scripts, tests and 68 unused scripts removed (all still in git history).
- Layout map: README.md. Screenshots: evidence/shots/. Command-line build kit moved to tools/build/.
- Docs left: ASSET_LICENSES.md, NEXT_CHAT_HANDOFF.md, AUDIO_REBUILD.md, marketing docs, reference/.
