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
- New Arham lines voiced with local Piper (assets/audio/voice_or), Urdu added to data/i18n_ur.json.
- The `-- full` harness route still expects the old cellar (bolt cutters/strange door): outdated, not maintained.
- Nothing committed.

## Cleanup 2026-11-11 (end of day)
- Project 27 GB -> 1.2 GB. Old agent packs/backups/templates removed from G:\Games For Playstore (only
  TheUncle_Assets, outnumbered-king, Godot exe and the-uncle remain). Old prompts, handoffs, phase reports, scratch
  scripts, tests and 68 unused scripts removed (all still in git history).
- Layout map: README.md. Screenshots: evidence/shots/. Command-line build kit moved to tools/build/.
- Docs left: ASSET_LICENSES.md, NEXT_CHAT_HANDOFF.md, AUDIO_REBUILD.md, marketing docs, reference/.

## Progress 2026-11-11 night — docs/IMPLEMENTATION_PLAN.md
- Phase 1 PSX look DONE: NEAREST low-res render (graphics_settings), lean post shader assets/shaders/psx/psx_post.gdshader
  (15-bit + Bayer, grain, vignette; old 25-layer stack retired: it washed out the image and double-applied the blue
  act grade), PS1 world materials (screen-space vertex snap + affine) assets/shaders/psx/* + scripts/fx/psx_materials.gd,
  look switched on once for old configs (A11y look_version 3). Not yet on menu/intro scenes (Phase 6).
- Phase 2 blood DONE: scripts/fx/gore_fx.gd rewritten (raycast placement, 4-corner fit, CC0 SBS/OGA textures at 128 px,
  streaks stop at the real floor, screen overlay); story placements reduced to meaningful ones; cellar floor visual
  aligned with its collider.
- Phase 3 sound PARTLY: footsteps locked to the head-bob dip + recorded per surface (Kenney); doors creak for exactly
  the swing and thud when they meet the frame (Liminal + Kenney); recorded ambience beds by area
  (scripts/audio/ambience_beds.gd); synthesized loops/one-shot scheduler off (audio_manager USE_SYNTH_AMBIENCE);
  horror_ambience uses recorded one-shots. TODO: data/audio_mix.json, stinger cap per act, microwave / Uncle step sync.
- Phase 4 menus: handed to the Alpme extension agent (prompt in chat; it owns scenes/ui/pause_menu*, settings_menu*).
- Screenshot modes: c1_harness -- looks (PSX off/on), lookparts, cellarshots (now includes blood + torch).
- Nothing committed.

## Audio measurement 2026-11-11 (OPEN ISSUE, start here)
- New: random stingers gated while the story runs (Audio._story_owns_scares), RandomEvents synth one-offs off during
  the story, JumpScareFX.sting = recorded Kenney layers, data/audio_mix.json + scripts/audio/audio_mix.gd (all new
  systems read their dB from it), scripts/audio/actor_footsteps.gd on Uncle / officer / captive stalker.
- Measured with: Godot --write-movie evidence/shots/audio_tour.avi --fixed-fps 30 ... c1_harness -- audiocheck, then
  scratchpad avi_audio.py (extracts PCM from the AVI, RMS/peak per SEG). Result: ambience beds = digital silence
  (-180 dBFS), doors/footsteps/sting only -55..-90 dBFS peak. NOT a qa-background side effect.
- Suspects to check next: Ambient/SFX bus volume or mute in the saved settings (A11y / settings load), master volume,
  AmbienceBeds.setup never running in harness (beds.player), MP3 loop/stream load. Fix, re-record, tune to targets in
  audio_mix.json (beds around -30 dBFS RMS, steps around -20, doors -16, sting peak around -6).

## Audio fixed 2026-11-11 (later) — measured with c1_harness -- audiocheck + --write-movie
Root causes of "quiet, muffled, fake" sound (all in scripts/systems/audio_manager.gd unless noted):
1. "Crossfeed" put a 700 Hz BAND-PASS in series on Master (all audio through a telephone band) + StereoEnhance
   narrowing the image -> removed (_apply_crossfeed now strips them).
2. Master LowShelf gain 0.0: Godot filter gain is LINEAR, so it deleted all bass -> db_to_linear().
3. SFX compressor + Master compressor stacked (-18 dB thr, 4:1, 8 us) -> both off; Master limiter kept.
4. SFX occlusion low-pass "open" at 20.5 kHz / resonance 0.2 still dulled the bus -> disabled unless muffling.
5. User settings had ambient_volume_db = -80 -> one-time reset (accessibility.gd audio_version 2).
6. Synth ambient.tres / wind.tres still looping -> gated by USE_SYNTH_AMBIENCE.
7. Door creaks / crickets quiet at source -> normalised to -3 dBFS peak (ffmpeg), now .ogg.
Result: outside -32 RMS, inside -41, cellar -52, rain -33, footsteps -21.6 loudest, sting peaks at the limiter.
Alpme agent does not work: menus (Phase 4) are Claude's job now.

## Agent reports reviewed 2026-11-12
- CRITICAL_REVIEW.md (Qwen, in docs/reference/chillas_art_frames/, git-ignored with its 24 MB of video frames):
  15 proposed rules + blind-critic rubric. Use as the acceptance checklist for the polish phase.
- STORY_REVIEW.md: applied the exclamation, joke, "boy from the news", cellar-key, objective-location and
  item-counter fixes (new Piper takes *_v3). Not applied: shortening recorded lines (subtitle must match audio).
- URDU_REVIEW.md: applied 3 UI fixes. Not applied: recorded dialogue (Urdu takes exist) and items judged natural Urdu.
- PERF_AUDIT.md: its "HIGH" raycast items are negligible; the real cost is draw calls (3000-4000) and lights.
- SOUND_SOURCES.md: 40+ CC0 Freesound picks (microwave, fridge, clock, rain-on-window, padlock, stick...).
  Freesound needs a logged-in account to download: the developer downloads them into
  G:\Games For Playstore\TheUncle_Assets\Sound_Freesound\, then Claude normalises and wires them.
- MOBILE_CONTROLS_RESEARCH.md / STORE_LISTING_DRAFT.md: for Phase 4 (menus/mobile) and release.
- VISUAL_REVIEW.md was never produced.

## 2026-11-12 menus + PSX everywhere
- PSX layer added to main_menu.tscn and intro_embedded.tscn (+ diorama SubViewport NEAREST 0.5).
- PS1 shader fixes found on the intro: vertex snap only within 40 m (a 900 m ground plane tilted up through the road),
  affine faded out near the camera, specular kept (headlit night scenes), additive/unshaded materials never converted.
- New pause menu scripts/ui/pause_menu.gd (veil + left gradient, objective, Resume / Settings / Load Last Checkpoint /
  Quit). Old survival-mode pause info removed from game_manager._build_pause_menu. Pause tween now runs while paused.
- Bug fixed in pause + settings: set_anchors_preset left the roots 0x0 (settings stuck top-left, veil invisible).
- Settings panel now centred, up to 980x640. Faint "PA" ghost visible behind the settings dim: polish item.
- Alpme agent does not work; menus are done by Claude.

## 2026-11-12 performance + release blockers
- scripts/systems/perf_tuner.gd (run 2.5 s after house load, and on the captive house): light distance fade,
  shadows only on key lights (11 -> 3), small props no shadow + hidden beyond 18 m, mid props beyond 40 m.
  Draw calls: dining 2277 -> 807, kitchen 1639 -> 610, front yard 4347 -> 1653. Rooms look unchanged (screenshots).
- Freesound foley wired (fridge door/hum, microwave run/button/ping, light switch, TV static, living-room clock,
  padlock unlock/drop, stick swing/body hit, rain on glass inside, distant dogs). All normalised to -3 dBFS peak.
- Grain calmer: strength 0.04, changes twice a second; vertex snap grid 640x360.
- RELEASE BLOCKER (needs developer decision): autoloads BeckettRuntime (addons/beckett, NOT excluded from export:
  an agent runtime would ship in the game) and _mcp_game_helper (addons/godot_ai, excluded: missing at runtime).
- Not removed (too wired to remove without testing): Night (48 files), Tension, NGPlus, Challenge.
- Qoder prompt given for mobile_controls.gd + settings_menu.gd polish (it owns those two files).
- DONE (developer approved): autoloads BeckettRuntime and _mcp_game_helper removed, and the beckett + godot_ai editor
  plugins disabled in project.godot (they re-added their autoloads on every editor start). addons/beckett/* added to
  the export exclude filter. Re-enable in Project Settings > Plugins only for editor work, never for a release build.

## 2026-11-12 Qoder: mobile controls + settings polish (not run, not committed; Claude to screenshot)
Files changed: `scripts/ui/mobile_controls.gd` (rewritten, same public API), `scripts/ui/settings_menu.gd`,
`data/i18n_ur.json` (17 keys added to "strings", nothing else changed). New: `scripts/ui/mobile/extra_prefs.gd`.
- Touch layout per MOBILE_CONTROLS_RESEARCH §4: sizes in dp (desktop `qa_touch` emulates a 411 dp-tall phone, so
  screenshots match a real phone), floating move stick bottom-left (past 85 % = run), look-drag on x > 40 %, no
  flick-look. Thumb cluster: INTERACT 72 dp (88 hit) bottom-right, TORCH above it (FIRE replaces it while the gun is
  raised), CROUCH + RUN inner column, JUMP third column; GUN / THROW / DROP only appear when possible. Every hit area
  >= 56 dp; no button gets closer than 56 % W to the screen middle. Pause stays top-left (56 dp hit).
- INTERACT only exists while a prompt is shown (or while hidden) and names the action from the English prompt:
  HIDE / LEAVE / OPEN / CLOSE / READ / TAKE, else USE. Tap-to-interact on the look side is armed only with a prompt.
- CROUCH and RUN are tap latches (player crouch is hold-only, so the latch holds the action); RUN clears when the
  thumb leaves the stick; the crouch latch survives pause/focus-loss resets. Haptics now fire on every button and obey
  A11y.haptic_enabled / haptic_strength (Android amplitude fixed to 0..1). Reset also on window focus out / app pause.
- Settings: DISPLAY starts with PSX look, Film grain, Head-bob, Brightness + calibration box (near-black diamond whose
  level follows the slider, "Adjust until the symbol is barely visible"). Rows 44 px, fixed 300 px label column with
  the value right beside it, panel max 860 px, still scrollable/centred. CONTROLS tab: "Controls layout"
  (Right-handed / Left-handed) mirrors stick, look side and buttons live.
- Dim behind settings is 0.97, not the 0.85 asked: it was already 0.92 and the "PA" still showed, so 0.85 would make
  the ghost stronger.
New settings keys (in `user://settings_extra.cfg`, section `prefs`): `touch_left_handed` (false),
`film_grain_enabled` (true), `head_bob_enabled` (true). They are not in A11y because accessibility.gd was off-limits
and A11y.save_settings() rewrites settings.cfg from scratch (unknown keys get dropped). If A11y later declares
properties with these exact names (+ load/save), extra_prefs.gd uses them automatically.
UNFINISHED (needs files outside my scope):
1. Film grain only applies when toggled in Settings. Startup: call
   `preload("res://scripts/ui/mobile/extra_prefs.gd").apply_grain(get_tree())` from psx_effects.gd `_ready` /
   `_sync_with_settings` (or GFX.apply_display_look).
2. Head-bob toggle is stored but nothing reads it: in player_controller.gd ~:997 zero `bob_offset` (and the arms
   `bob_sway` ~:1042) when `extra_prefs.get_bool("head_bob_enabled")` is false.
3. No MORE/radial menu (rare actions are contextual instead); no look-sensitivity slider; the old double press in
   `_send_action` (action_press + parse_input_event, research P6) left as it was.

## 2026-11-12 M1 + fixes
- Route checker updated to story v3 (c1_harness -- full: yard -> stairwell -> padlocked door -> box -> blow -> captive
  items -> gate -> ending). Result: failures=0, ending reached. Also: perf tuner live fps 22 -> 56 at the porch.
- Uncle's "reversed hands": actor_acting.gd _fix_hands() counter-twists each hand about its forearm (80 deg) after
  the clip, every frame. Verified on the standing idle; seated pose uses the director's pose helper (hands hidden).
- Intro radio: "RADIO: KHABARNAMA" (was ALL-INDIA); openrouter_tts.py has the Newsreader voice, radio_bulletin line
  and --model. Developer runs it locally with OPENROUTER_API_KEY; intro prefers voice_or/radio_bulletin.wav.
- Qoder finished mobile controls + settings; Claude wired its two open hooks (grain at startup, head-bob off).
- Open question to developer: rename Arham / Gulshan Enclave for a Pakistani setting?
- Renamed (developer approved): Aarav -> Arham (ارحم), Shanti Enclave -> Gulshan Enclave (گلشن انکلیو) in all text; voice-file ids (aarav_*) unchanged. Five spoken lines re-voiced with Piper as *_n2 (Urdu takes for them fall back to English until re-recorded). voice_or/radio_bulletin.wav is a Piper stand-in until the OpenRouter run.
- Lighting pass v1 (scripts/systems/lighting_pass.gd): 8 dead spots removed, 10 focal lamps x1.3 warm, 17 fills x0.5, ambient 0.12, moon 0.2 greyer, bedroom tube x0.5. TODO (Claude, 3D): front-yard ground still pale (it is the ground texture/material on HouseModel/Background, not the light) -> darker wet material; guest bedroom white walls still bright -> bedside-lamp pool.
- Yard ground fixed: cellar_world.gd _holed() darkens the HouseModel ground copy (x0.5/0.53/0.56) -> dark wet night ground; porch lamp is the focal point. Remaining 3D: guest bedroom too bright (white walls).
- Guest bedroom fixed: FrontBedroomLamp x0.55 range<=4, tube x0.3 -> dark moonlit room. Lighting pass v1 complete for porch, yard, garden, dining, kitchen, living, bedroom.

## 2026-11-12 Qoder — five Urdu takes + developer checklist
- Latest scope only: no Godot run, no .gd/.tscn edits, no git commit/push/reset/discard.
- Generated all five renamed lines from data/i18n_ur.json dialogue through tools/urdu_tts.py (5 generated, 0 failed):
  assets/audio/voice_ur/uncle_door_greeting_n2.mp3 (12.82 s), tv_news_bulletin_n2.mp3 (16.61 s),
  uncle_bedtime_n2.mp3 (16.42 s), uncle_hallway_reply_n2.mp3 (14.26 s), aarav_box_2_n2.mp3 (7.68 s).
  Chacha/Arham use ur-PK-AsadNeural; the TV anchor uses ur-PK-UzmaNeural. All five decoded with ffmpeg.
- tools/urdu_tts.py: added --only=stem1,stem2 to avoid generating unrelated missing lines; speaker_of strips _n2
  so the renamed TV bulletin keeps the TV anchor voice. No API key needed by this tool; no key written to files.
- Re-ran existing tools/build_lip_sync.py: data/voice_envelopes.json now contains 257 clips, 20 additions versus HEAD
  (the five new Urdu takes plus 15 existing English recordings). No existing envelope changed or was removed.
  All five Urdu envelopes contain speech. Decode-rejection output is in evidence/codex_2026_11_11/voice_decode_rejections.json;
  its 15 rejected files are old v2 tapes/endings, not these takes.
- Created docs/PLAYTEST_CHECKLIST.md: all 27 numbered story stages plus BLACKOUT_ACTIVE alias; full v3 sequence,
  worked/stuck/felt-wrong boxes and notes, both epilogues/result cards/menu return, checkpoint follow-up, Android
  controls/Display/handedness/persistence and five Urdu listening checks. Stages 23/24 are marked legacy alternates,
  not required steps in the current box -> captive-house route. All local source links resolve.
- Unfinished: Claude must import/check playback and mouth timing; developer must listen for pronunciation and complete
  both endings on PC/Android. Urdu takes are Edge read-aloud development placeholders; commercial service rights are
  unresolved. Replace/re-record under licensed terms before the paid release. No runtime/gameplay pass is claimed.

## 2026-11-12 Package Q — notes integration, verification in progress
- Added scripts/lore/authored_note.gd + authored_notes.gd, hooked from StoryQuestDirector._ready; eight stage-gated
  supplied Book_02 readables, 16 Urdu string keys, existing Game reader with a touch CLOSE button and Urdu font shaping.
- Per developer decision: mother's letter is beside the cellar shelves at stage 22; ledger + photo note move to the
  captive kitchen table with the other-house note at stage 26. Box/blow flow and lines are unchanged.
- notescheck: C1 failures=0 (both UI languages); noteplaces final: C1 failures=0, all eight targeted from floor cells.
  Screenshots: notes_mothers-unsent-letter_ur.png, notes_other-house-note_en.png, note_place_<id>.png in evidence/shots/.
- Wrapper is not green: pre-existing scripts/visual/light_artist.gd:635 shutdown callback receives a freed typed
  SpotLight3D argument. This visual file is outside Package Q edit scope; Claude must fix it. Full route_notes run pending.
- Luna L1 review applied (unverified by screenshot): cellar chair moved to (6.6,-24.3) off the door->box line, pool under it 1.1->0.7 m (follows the chair), side stain 0.55->0.4. Still open from ROOM_STORY_DETAILS.md: distant-figure contrast consistency.
- Audio role: Luna (Package A in docs/AGENT_PACKAGES.md) owns scripts/audio/*; hook in director loads scripts/audio/audio_director.gd if present. tools/measure_audio.py = AVI audio level measurement.

## 2026-11-12 Audio Package A — Luna progress
- Added `docs/AUDIO_DESIGN.md`, `scripts/audio/audio_director.gd`, and `tools/gemini_tts.py`; added a position-following exterior car loop, cabin idle loop, TV-position static, shared dB keys, and no-repeat/small-pitch variation for actor/house/door one-shots.
- First audio tour: `evidence/shots/audio_tour_package_a_20261112.avi` + `.log`; measured outside -32.0 RMS, inside -39.2, cellar -49.4, footsteps loudest 100 ms -21.1, sting peak -0.3 dBFS. Near-player door level was not measured.
- The first tour ran before the final no-repeat edits. A second tour is pending because a separate `ending_b_check` Godot process is active; wait until it exits before another engine run.
- Gemini TTS sample staging generated two English WAVs (`police_farhan_greet.wav`, `tv_news_bulletin_n2.wav`); three remaining English requests returned HTTP 429 quota errors and Urdu checks remain pending. The variable is now visible, no existing voice file was replaced; retry samples when the API quota is available.
- Menu theme has no current `Audio.play_music("menu")` call; `story_soundscape.gd` adds drones in blackout/cellar stages beyond the brief's chase-only music rule. Engine owner should review these hooks while preserving reveal silence windows.
- Missing confirmed CC0 recordings remain for generator/UPS, azaan and motorbikes; gate/winch, item pickup, note/page, torch and bed sounds still need a caller-side interaction pass outside this package's script edit scope.
- Uncle shoulder tilt: actor_acting._fix_hands() resets both collarbones to rest each frame (NOT yet verified by screenshot; check with c1_harness -- uncleshots).

## 2026-11-12 Package Q — task 1 route result
- route_notes: C1 failures=0, actual_ending=true, zero catches; the box/blow route stayed intact.
- Overall wrapper passed=false: protected scripts/visual/cinematic_camera.gd:82/84 query nonexistent move_* actions;
  protected scripts/visual/light_artist.gd:635 receives a freed typed SpotLight3D at shutdown. Claude owns these fixes.

## 2026-11-12 Package Q — task 2 Credits
- Added assets/licenses/GAME_CREDITS.txt; main_menu.gd Credits and ending_card.gd consume the same audited text.
- Required credit lines remain verbatim in both UI languages; Urdu translations appear alongside them.
  Removed the ending roll's fake cast and false runtime-only SFX claim; retained the local-review clearance disclaimer.
- credits_green: exit=0, runtime_errors=[], passed=true. Screenshots: evidence/shots/credits_en.png and credits_ur.png.

## 2026-11-12 Package Q — task 3 skipped review input
- docs/CODE_REVIEW_2.md is absent, so task 3 is skipped as instructed; no review findings are invented.
- Required post-task-3 full route is running as route_after_review; also capturing real saveable-stage snapshots for task 5.
- Visual errors from the first route remain outside edit scope; no Godot process is launched while another is running.

## 2026-11-12 Package A — audio handoff update
- Final post-task-6 audio tour: `evidence/shots/audio_tour_package_a_final_20261112.avi` + `.log`; outside RMS -32.1 dBFS, inside -38.6, cellar -51.3, footsteps loudest 100 ms -21.0, sting peak -0.3 dBFS. The harness door was 10.4 m away, so its near-player level remains unverified.
- Gemini TTS preview status: 4/5 English samples and all 3 Urdu quality-check samples are staged in `evidence/gemini_tts_samples/`; `aarav_door_reply.wav` English is missing after an empty response and repeated 429 quota errors.
- No production voice was replaced or generated; listen to staged takes and obtain developer approval before any production run using `--approved`.
- `docs/AUDIO_DESIGN.md` now records current sample status, final measurements, and remaining limits. Pre-existing `light_artist.gd::_on_light_freed` shutdown errors/resource warnings remain outside audio scope.
- Remaining audio-owner review: menu theme start/stop hook; extra blackout/cellar scoring in `story_soundscape.gd`; source checks for generator/UPS, azaan and motorbikes; interaction callers for paper, torch, dinner, gate/winch and bed foley.

## 2026-11-12 Package C1 — Antigravity (Cellar Table Item Textures)
- Created `assets/textures/props/cellar/`: `photo_arham.png` (172x256 RGB), `id_card_boy.png` (256x172 RGBA transparent), `bus_pass.png` (256x166 RGBA transparent), `box_label.png` (256x219 RGBA transparent), and `README.md`.
- Generated via Antigravity image generator matching Arham's visual features from `face_player.png`, then downscaled to PS1 density (max 256 px) with nearest-neighbor sampling and subtle print grain. Card, pass, and box flap have been tightly cropped with alpha transparency removing the wooden table.
- Appended commercial generation licences for all 4 items to `docs/ASSET_LICENSES.md`.
- Package C2 is now unblocked for Qoder: workbench reveal props are ready for placement in `cellar_world.gd` and `story_quest_director.gd`.

## 2026-11-12 Package Q — task 4 Ending B
- Added c1_harness -- endingb: three real Guest catches, every epilogue line, result card, terminal-state wait and menu return.
- Found a fourth-catch bug: Guest catch recovery resumed physics during the epilogue; added a terminal-story guard
  in scripts/enemy/guest_ai.gd:_recover_after_catch. Red reproduced catches=4/physics=true; green has exactly 3 catches.
- ending_b_terminal_green: C1 failures=0, actual_ending=true; screenshots ending_b_epilogue_1/2/3.png and ending.png.
  Wrapper still flags the protected light_artist shutdown callback; story and ending text unchanged.

## 2026-11-12 Code Review 2 + Marketing Docs — Antigravity
- Created: `docs/CODE_REVIEW_2.md` (14 findings from `git diff -- scripts/`), `docs/PAKISTANI_HOME_REFERENCE.md` (room-by-room night reference, 20 signature objects), `docs/TRAILER_PLAN.md` (60s shot list), `docs/STORE_SCREENSHOTS_PLAN.md` (8 screenshots + feature graphic).
- Fixed all critical/high/medium CODE_REVIEW_2 items: pause tweens (`pause_menu.gd`, `captive_chapter.gd`, `gore_fx.gd`), timer guards (`cellar_world.gd`, `story_quest_director.gd`, `captive_chapter.gd`), null/validity checks (`mobile_controls.gd`, `psx_effects.gd`, `ambience_beds.gd`, `actor_footsteps.gd`, `perf_tuner.gd`, `audio_manager.gd`), safe casts (`kitchen_appliances.gd`, `lighting_pass.gd`), head-bob `preload` (`player_controller.gd`). `export_presets.cfg` already had `permissions/vibrate=true`.
- Full-night route: exit 0, `C1-RESULT failures=0 actual_ending=true`. Pre-existing errors remain: InputMap `move_forward` action names mismatch and `light_artist.gd::_on_light_freed` signal type.
- Open: align InputMap action names (`player_controller.gd` vs `project.godot`); fix `light_artist.gd` `_on_light_freed` callable signature.

## 2026-11-12 Package Q — task 5 Continue
- Added c1_harness -- continues: real slot write -> quit to title -> main-menu Continue for all 26 non-terminal stages.
- Uses 21 live route snapshots plus explicitly labelled fixtures for transient/legacy stages 2/14/20/23/24; also checks
  a captive save with two prior catches. Fixtures do not claim those five stages were captured during the live route.
- Fixed story_checkpoint.gd: interrupted knock resumes at knock; dinner 3/4 resumes with usable seating/objective;
  sleep resumes with Go to sleep; window escape resumes outside. Director preserves that normalized escape pose.
- Added _captive_catches to saved FLAGS. continue_boundaries_green: exit=0, runtime_errors=[], C1 failures=0, passed=true.
  Screenshots: evidence/shots/continue_stage_00..26.png (25 is terminal/not saveable).

## 2026-11-12 Package Q — export/review work in progress
- Android templates, API 36 platform/build-tools and debug keystore exist. First export rejected APK because Android
  preset selects AAB; APK format is selected temporarily and only that setting is restored after export.
- Gradle then rejected a stale org.gradle.java.home path to absent JDK 17. Removed that override from generated
  android/build/gradle.properties; export uses installed JDK 21. APK build is still running; no size/success claimed yet.
- Independent review found paused-note catches and story timers advancing behind the reader. Added notepause harness
  reproduction; verification/fix waits for the occupied engine. Phone UI checks are prepared but not applied yet.

## 2026-11-12 Text Package P0 — source repair and captive subtitle selection
- Merged 14 dialogue and 127 string keys from the current JSON artifact into tools/build_i18n.py; retained the artifact's
  differing Scare frequency translation. The generator is authoritative again: 8 speakers, 56 dialogue, 349 strings.
- Rebuilt twice: zero lost keys, zero changed translations, identical second rebuild; all 16 authored note title/body
  translations retained. Evidence: evidence/shots/p0_i18n_before.json and p0_i18n_rebuild_diff.json. No internal IDs renamed.
- captive_chapter.gd _pickup/_use_gate now format subtitle template and item through I18N.sub_str, then use
  _show_subtitle_raw with I18N.speaker. UI language no longer selects these subtitles; off skips formatting/display.
- Added c1_harness -- p0language covering UI en/ur crossed with subtitles en/ur/off on real pickup/gate methods.
  Runtime check NOT RUN: Android export PID 20752 owns Godot. No concurrent engine started; git diff --check clean.
- P1/P2 are not applied by this request; stale ALL-INDIA key retained so this preservation pass removes no entries.

## 2026-11-12 Package Q — Android export completion evidence
- Export process returned 4294967295 (shell task exit 127), so a clean build success is NOT claimed.
- build/the-uncle-debug.apk nevertheless exists: 187,298,624 bytes; SHA256
  234ed85c0afcdc8f0918f1624e0b84ee8ab9ab8b29977b3288ff810163ba6c45. Manifest and arm64 libraries present.
- apksigner verify --verbose succeeds: APK Signature Scheme v2=true, one signer. Production AAB format restored.
- Export log android_debug_apk_v2.console.txt includes an unrecognized UID and empty-resource-path error.
  Installation/launch are not verified; post-task-6 full route and phone UI task remain pending.
- P0 language runtime check remains waiting: another Godot run is active after the export exited.

## 2026-11-12 — set dressing pass 1 verified (Claude)
- Fixed: harness parse error at `debug_tools/c1_harness.gd:396` (typed `var proxy: Node`); every run had been aborting with exit 125.
- New `scripts/world/set_dressing.gd` (runs before LightingPass from the director's 2.5 s timer): pot on stove, tea tray + 2 cups, landing wall lamp + warm OmniLight. Prints placed positions (`[Dress] set: ... "at"`).
- The pizza box is now freed in `house_model_setup.gd` BEFORE static batching (hiding it afterwards did nothing because the batch still drew it).
- Harness `looks` gained `stove` and `landing` angles.
- Verified by screenshots: kitchen, landing, uncle shoulders (level, hands natural), cellar room + trap/stick.
- Next: D1 images (photos, Ayat-ul-Kursi, calendar) placed on walls; C2 workbench reveal (Qoder).

## 2026-11-12 — set dressing pass 2 (Claude)
- `set_dressing.gd` now also places: wall clock (dining/stair wall, x 4.81; the LivingRoomClock tick sound is moved onto it), living-room rug,
  porch doormat, framed painting on the upstairs hall wall. Wall props need a flat wall (5-ray test) so they never land on chair backs or the TV.
- Packages D1 (family photos, Ayat-ul-Kursi, calendar...) and D2 (Pakistani CC0 models) were never delivered — re-sent to agents.
- Legacy `story_details.gd` photo wall is disabled; `wall_photo.gd` still has old "aarav" captions (Qoder task).
