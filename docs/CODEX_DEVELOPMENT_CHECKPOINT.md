# THE UNCLE — Claude continuation checkpoint

11 November 2026. Developer: **ABDUL MUEED LASHARY (Mueed)**, Lashary Studio.

## Active state — unfinished; all remaining work transfers to Claude

The user requested that **all remaining development be handed to Claude**, including main menu and sound. The earlier split in the screenshot is superseded. Codex is not continuing a parallel coding assignment. Paste `docs/CLAUDE_CONTINUATION_PROMPT.md` into Claude and read `docs/CODEX_TO_CLAUDE_HANDOFF.md` before editing. Those files plus `docs/MANUAL_PLAYTHROUGH_REPAIR_PLAN.md` describe the latest priorities. No direct message to a Claude account was sent.

The user's subsequent manual playthrough found major unresolved kitchen/collision/appliance/door/lighting/character/flashlight/menu/audio/progression defects and changed the meal/sleep/wake direction. **The game is not complete or currently accepted.** Historical automated route success below does not validate those cases. No new build/export was made after the manual-feedback fixes; the review ZIP is historical.

Latest completed production changes:

- `scripts/systems/game_manager.gd`: guards old walking/stillness/flashlight/variation/morning-ending ticks and dispatch during authored story, including legacy time-of-day overrides. Actual story ending and catch thresholds untouched. Native `baseline_1` PASS with zero runtime/shutdown errors; controlled thresholds/elapsed fixture, not a natural long walk.
- `scripts/systems/static_geometry_batcher.gd`: fixes mirrored triangle winding, inverse-transpose normals and tangent handedness when baking imported geometry; preserves UVs/source geometry. Radio/counter/microwave rendering restored in native captures. `material_old_1` and `material_fixed_1` clean; microwave mean pixel difference versus raw geometry 48.303→0.0198, counter32.060→0.0369. Lighting still needs repair.
- `debug_tools/batch_surface_regression.gd`: final `batch_surface_handoff_2` **44/44 checks PASS**, exit0, no runtime errors or shutdown leaks. First run failed four overly strict exact-component normal comparisons; retained as failed evidence. Final test uses a direction tolerance for packed normals.
- `tools/run_godot_check.py`: supports `--evidence-dir` and deliberate `--allow-autosave`, preserving/restoring personal settings and all save-slot variants. One engine at a time.
- Existing generated normal/monster Nadeem, player and officer art is available and connected. `docs/GENERATED_ART_HANDOFF.json` records dimensions/hashes/consumers. No new image generation during transfer; current rig/animation presentation still needs user-feedback repairs.

Evidence and current selected source hashes: `evidence/manual_feedback_2026_11_11/claude_handoff_state.json`. External 306-file source baseline: `G:/Games For Playstore/TheUncle_Backups/manual-feedback-2026-11-11/`. The previous checkpoint is retained as `evidence/manual_feedback_2026_11_11/checkpoint_before_claude_return.md`.

Next unfinished implementation: actual kitchen collision/appliance door/cook interlocks, correct island/prop placement, then story/save integration for the revised meal/sleep/wake flow; interleave independent character, lighting, menu and audio work. Detailed actual mesh names/transforms and known mistakes are in the handoff. No latest-feedback menu or audio repair has been completed.

Speech status: ephemeral authenticated worker65377 was explicitly closed. No successful sample generated. `tools/speech_session.py` still requests MP3; HeyGen free endpoint returned HTTP400 requiring PCM. Claude must implement validated PCM handling, recheck zero pricing/rights, and listen to EN/UR before adopting recordings. No credential was saved into source/docs/artifacts. Do not copy secrets out of old transcripts. No Codex-owned engine/export/test remains pending; unrelated MCP/helper services were left untouched. Last Godot AI connection attempt was `PLUGIN_DISCONNECTED`; CLI checks worked.

## Historical review checkpoint — before the new manual feedback

At that earlier milestone, the Windows review build completed the authored Normal New Game route through the captive-house ending and returned to the main menu. This was a desktop automated review milestone, **not a commercially cleared release, human exploration acceptance or verified Android-device build**. Its source/build state predates the new manual-feedback repairs. Older chronological checkpoint text is preserved in `evidence/codex_2026_11_11/checkpoint_history_before_review_handover.md`; its running-session statements are historical.

- Project: `G:/Games For Playstore/the-uncle`.
- Branch: `feature/phase-c-gameplay-quality`; HEAD `613116018924197d3862ac5920254ba37f95cf23`.
- Engine: `C:/Users/error/godot_bin/Godot_v4.7.2-stable_win64_console.exe`, 4.7.2.stable.official.ed1daf0bf, GL Compatibility.
- Windows executable/PCK: `build/windows-review/TheUncle.exe` and adjacent `TheUncle.pck`.
- Android development-signed arm64 APK: `build/android-review/TheUncleReview.apk`, com.theuncle.review, min24/target36.
- Review archive: `build/TheUncle-Review-2026-11-11.zip`, 354,329,239 bytes, SHA256 `511346768ee3dcd7f4a9421dae97dbc534488388867864abb9bfea9941bfef38`.
- Archive contains81files; CRC verification and80listed member SHA256checks PASS. No private configuration, keys, personal saves or raw transcripts included. Details: `evidence/codex_2026_11_11/review_package.json` and `review_package_verification.json`.

## Final executed acceptance

- Windows export6: artifact/integrity PASS with the exact known pinned-engine editor UID/empty-path startup pair recorded separately. No other export errors. Do not claim every editor startup is clean.
- `release_boot_6_ur`, `ending_ui_release_1`, `release_cold_create_2`, `release_cold_continue_2`, `release_full_4`: all actual final PCK6 release executable checks PASS, zero runtime errors and zero shutdown leaks.
- `release_full_4`: real menu NewGame/Normal, supplied car, house/dinner/TV/kitchen/police/stairs/sleep/wake/window/blackout, natural catch/recovery, cellar/abduction/captive3items, physical gate crossing, actual ending, frozen movement, hidden gameplay HUD/terminal input ownership, menu return. Input-driven scripted aiming/waypoints, not a human exploration test.
- Earlier native `release_full_3` on PCK5 additionally caught the player at the captive gate, recovered with all3items, re-walked to it, applied actual3steps and reached ending/menu. `release_full_2` failed because its older QA driver kept pressing E at respawn; its failure remains in evidence. Do not relabel it as a pass.
- `ending_ui_2` source and `ending_ui_release_1` native:21checks for EN/UR,1280/800landscape, translated epilogue, compact font layout, hidden HUD/captions, focused action, Esc guard, actual menu return and new-player HUD reset. Final native ending screenshot42 reviewed, clean.
- Android export3 plus signaturev2/v3,16K alignment, package/ABI/SDK/audioUID and154canonicalhouse texture references/all3444ZIPentry exclusion audit PASS. No attached ADB device or configured emulator; no phone installation/run/performance/loudness claimed.
- Final desktop instrumented1440x900RX560/VSync-off house-stage median wall frames2.66–16.25ms, p95 up to27.51ms. Raw loading/capture/automation maxima retained; not a universal60FPS or mobile-performance claim.
- Extensive earlier focused character/jaw/hands/weapon/AI/door/hiding/save/graphics/audio/menu/tube/weather checks and source English/Urdu full routes: `docs/EXECUTED_VALIDATION.md`. Some short isolated fixtures retain shutdown diagnostics; final native acceptance is clean.

## Exact identities and preservation

- EXE SHA256 `0244ccc1a760278058457ec45284b68b1c10fab83fc365f56c7298885e0a53cb`.
- PCK6 SHA256 `7c380d60c002410dfb3a021c0cadc188e8b40faa8f6a62a5a65f77ca8e577cc8`.
- Android3 SHA256 `21be3f5387433b009f1b9f9d17a9051498d0deaeeaca6b5fb03f8d7e454d55df`.
- Original dirty/new source baseline255files archived with hashes/status. Final source/build inventory: `evidence/codex_2026_11_11/handover_manifest.json` (current identity, not wholesale attribution of pre-existing work).
- No commits, reset, user-work discard, engine upgrade, desktop Computer Use or external publishing. Existing staged deletions `scripts/ui/credits.gd` and `scripts/ui/main_menu.gd` remain staged. Active menu is `scenes/ui/main_menu.gd`.
- Exact default audio project UID and every bus/effect level preserved. A runtime re-save briefly stripped the disk header while cache checks passed; restored exact header and added disk/hash/native-pack guards. Runtime boot4 failure remains recorded. Separate engine editor race: `docs/GODOT_EDITOR_UID_DIAGNOSTIC.md`.

## Handover and next acceptance work

Start from `docs/FINAL_REVIEW_HANDOVER.md`, `docs/REVIEW_BUILD_MANUAL_ROUTE.md`, `docs/ASSET_LICENSES.md` and the executed validation index. Recovered Claude chronology/stop point: `docs/CLAUDE_HANDOVER_RECONCILIATION.md`; raw history stays private. Do not redo the audit or rebuild working features. Recheck live Git/files/build hashes before further consequential edits because this is a dirty shared checkout.

Remaining: human exploration/manual acceptance, native Urdu proofreading/listening and final cast approval, real phone touch/gyro/resume/rendering/memory/performance/audio-loudness testing, commercial clearance/regeneration of free-plan ElevenLabs and Urdu/model recordings, shotgun commercial terms/receipt and unresolved supplied arm/prop/environment-texture rights. All optional legacy modes/endings are not verified. No commercial release claim or purchase occurred.

User preferences persist: English replies, autonomous sensible development, supplied game assets first, game-specific skills instead of web UI guides, real humanoids and actual chin/jaw speech without fake mouths, original good lying sleep/bed geometry, no gameplay cassette system, preserved rewritten story, background/offscreen low-priority testing, no desktop takeover and no commit without explicit authorization.

Memory used for the preserved default-bus reference: rollout_summaries/2026-11-03T16-27-04-Ebkt-the_uncle_production_playability_readiness.md:13. Cite it if a final answer uses that recovered preference; no new memory note was requested.

## Claude progress log (after takeover, 11 Nov 2026)
Backups: `G:/Games For Playstore/TheUncle_Backups/claude-2026-11-11/before_claude_edits.zip` + hashes.json. Harness output folder is `evidence/codex_2026_11_11/` (c1_harness `OUT`). Modes added to `debug_tools/c1_harness.gd`: scout, cmap, probe_mesh/probe_nodes/probe_box, kitchen, patio, topdown, lightsw, sleep, police, uncle.
DONE (verified by captures): kitchen island moved by HouseModelSetup (-0.55 total, assembly) and collision matches; physical fridge door + shelves/food (`scripts/systems/kitchen_appliances.gd`), upper-right Microwave_02 state machine (open/place/close/start with door interlock, countdown on the door, lamp, tray/bowl when open), director `_microwave_interact`/`_micro_refresh`, checkpoint flags `fridge_door_open`,`micro_state` + `_appliances_restore`; patio slider = `garden_gate` west leaf slides east (`house_door_rig.gd`), Door_009 = hinged garage rear door; property walls + front gate prop/collider removed (far outer limits only); brighter interior ambient + kitchen/living/hall fill lights, ambient drops at blackout; supplied flashlight lies on south nightstand, pickup moved there; bowl mesh rounded.
TODO next: persistent objective HUD (no Tab) + duplicate overlay cleanup, Uncle visible bed entry, officer walks farther out of sight, tube from start with normal on/off, bathroom switches, meal-upstairs/TV/doze/static wake flow, torch/viewmodel shadow/bubble cleanup, catch grab/fade, car replacement, 3D house menu, audio pass, full validation + build + docs.

DONE since (Claude, same day, verified by captures unless stated): Uncle walks are collision-planned (`_plan_walk_path`, capsule 0.34; `debug_route_hits` validator, dining route 0 hits). TV evening is now a real sequence: Uncle walks to the sofa arm, picks up the remote (real `Control` mesh follows his right hand; `control` excluded from static batching), carries it to the three-seater, sits (tweened seated pose), points the remote and the living-room TV shows a live-rendered local news bulletin (`scripts/fx/tv_news_screen.gd`, SubViewport texture on the TV's screen surface only; same picture reused on the bedroom TV, static mode for the wake-up), turns it off, stands, leaves the remote on the seat. Intro remade: procedural forest road (`scripts/cinematics/jungle_road.gd`, supplied trees as chunked MultiMeshes with distance culling) ~500 m long, car already rolling, radio bulletin, wheel handed to the player before the colony (W/S/A/D via ui_* actions, lateral clamp to the road, 4.5 s idle -> autopilot, final 18 m auto-park exactly onto the parked CarModel pose), own kinematic controller replaces PathFollow tweens (yaw telemetry shows no sideways jump), chase camera. Car replaced by the CC0 GGBot wagon (`assets/models/vehicles/ggbot_wagon`, no interior -> chase cam). e2e systems 6/6 passed (`evidence/claude_2026_11_11`). NOT verified: a human driving with real keyboard input (only the autopilot path was exercised), touch controls for the drive, mobile performance of the forest.
