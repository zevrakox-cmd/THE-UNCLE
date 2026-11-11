# THE UNCLE — review handover, 11 November 2026

> Historical build/test milestone. The user's later manual playthrough exposed substantial defects and new requirements; the game is **unfinished**. The review archive below predates the latest manual-feedback fixes. Current ownership, exact repaired source state and remaining work are in `CODEX_TO_CLAUDE_HANDOFF.md`, `MANUAL_PLAYTHROUGH_REPAIR_PLAN.md` and `CODEX_DEVELOPMENT_CHECKPOINT.md`. All remaining work, including menu/audio, now transfers to Claude.

Created for **ABDUL MUEED LASHARY (Mueed)**, Lashary Studio. Project updated in place at `G:/Games For Playstore/the-uncle`, branch `feature/phase-c-gameplay-quality`. Engine remains **Godot 4.7.2.stable.official.ed1daf0bf, GL Compatibility**. No commits, reset, engine upgrade or user-work discard occurred.

**Windows review build verified through the actual ending and menu return.** The final PCK6 executable passed the Normal New Game route, terminal UI and fresh-process Continue checks with zero runtime errors or shutdown leaks. An arm64 Android review APK was built and its signature/alignment/resources checked; it has not run on hardware. Commercial release clearance, final voice approval and physical-device acceptance remain outstanding.

## What was recovered from Claude

The project-specific complete local JSONL transcript (~100 MB), queued feedback and three memory files were recovered chronologically. See [CLAUDE_HANDOVER_RECONCILIATION.md](CLAUDE_HANDOVER_RECONCILIATION.md) for exact session location and stop point. No separate authenticated online Claude history was available. The original transcript was not redistributed; it contains sensitive historical tool data.

Claude had already built the house, rewritten Nadeem/missing-residents/police/cellar/captive-house story, dinner/TV/kitchen/police/stairs/blackout sequences, menus/accessibility/localization, sleeping/tube/rain systems, firearms, enemy and gate mechanics. These were retained. Its latest run reached the captive house without proving the current ending. Its primitive ordinary-player shadow and fake mouth presentation did not satisfy the latest feedback. Historical reports were not treated as current runtime proof.

## What changed after takeover

| Workstream | Retained from Claude | Subsequently implemented or repaired |
|---|---|---|
| Characters and animation | Supplied humanoids, established dialogue/story poses, good lying/sleep shot | Character_12 actual player body/shadow; generated fictional appearances baked onto supplied UVs; 36 retargeted supplied clips; corrected wrist/root/foot transforms and blend transitions; upright normal and hunter roots; actual skinned chin/jaw motion, reactions/blinks and per-recording speech envelopes. No mouth card or added teeth/cavity. |
| Arrival car | Existing authored drive/arrival/exit story | Supplied GGBot Car05 brown sedan with supplied Red SUV cabin; ~4.42 m long ×1.78 m wide ×1.45 m high; seats/dashboard/pedals/steering, transparent windows, real hinged driver door/wheels, smooth path/braking, exact parked handoff and single visible parked copy. Original source packs retained. |
| Sleep, hands and camera | Original bed geometry/cushions and good lying pose; conversation/window beats | Natural entry/wake body choreography and camera ownership cleanup, no added bed blobs or duplicate shadow; actual supplied FP arms hold torch; post-animation two-hand shotgun grip; emitter/wall/door checks; smooth control return. |
| Audio and pacing | Established story/voices and procedural sound library | 76 final English/Urdu OGG streams normalized from existing takes, per-take jaw envelopes, composed volume/duck/mute preferences; bus routing for vehicle sound; domestic quiet, sensory chase/relief music policy; fewer unrelated legacy interruptions. Recordings retain their original licensing limits. |
| Environment and effects | House/captive art, cellar/blood work, rain, lighting | Rounded tube and collision-respecting glass; reduced-flash cancellation; dark chin lighting correction; nearest/aniso PSX filtering, actual world brightness under HUD; static batching with interaction/collision nodes preserved; rain visibility follows player across both houses and remains roof-occluded. |
| Gameplay and AI | Rewritten objectives, physical world, original catch escalation/ending thresholds | Act-transition wall clock fixes zero-time freeze; bounded photo setup loop; real closed-door sight/grab/pickup occlusion; hunter door swing/break and navigation ordering; fair closet witnesses/search distance; catch recovery; actual captive item/gate/ending progression. No gameplay cassette collection reintroduced. |
| Saves, UI and accessibility | Existing menu/HUD identity, six settings tabs, Urdu fonts/data | Real Continue using static SaveManager; format-3 atomic saves/backups and story reconstruction; menu focus/layout/reset/rebind/volume fixes; mixed RTL/number handling; anchored numeric gun ammo; independent per-finger move/look/actions, reachable pause and secondary controls, opt-in gyro and safe-area/large-button layout. |
| Build and validation | Existing Godot architecture and Android store preset | Separate Windows/Android Review presets; excluded local server credentials, QA/source tools and unnecessary editor helpers; external release verification; protected user settings/slots during tests; baseline SHA-256 archive, executed-test index and final artifact manifest. |

Final ending polish after the successful PCK5 route: terminal input ownership hides gameplay/tutorial/ammo/exposure/caption canvases, blocks invisible pause/save overlays and focuses the menu action. Player registration resets this ownership for the next game. Explicit newline escapes fix the Urdu epilogue's translation-key mismatch; panel text uses the compact Urdu UI font and fits 800×450. A source-profiler guard prevents querying a player outside the scene tree during menu transitions. `ending_ui_2` passes 21 focused checks with clean shutdown; its English/Urdu captures were visually reviewed.

## Verification and its limits

The eight internal workstreams were continued without approval stops: (1) history/state recovery and posture repair, (2) player/sleep/hands/animation, (3) dialogue/audio/jaw/cameras, (4) supplied/generated art, lights/weather/effects, (5) physical interactions/collision/AI, (6) menus/accessibility/English/Urdu/input, (7) the preserved story through the actual captive-house ending, and (8) regression/export/handover. Implementation and desktop checks span all eight; phase 3 still needs final voice/Urdu listening acceptance, phase 6 needs phone input/device acceptance, and phase 8 cannot become a commercially cleared release while the limitations below remain.

[EXECUTED_VALIDATION.md](EXECUTED_VALIDATION.md) lists actual results and distinguishes source tests, exported-executable tests, fixtures and short-fixture shutdown diagnostics. Every failure remains in evidence. The full route drives real movement, physics, interaction targets and menu actions with scripted aiming/waypoints; it does not establish the experience of an unscripted human exploration pass. Cold-save fixtures deliberately construct a kitchen checkpoint, then test a fresh process and the real Continue/food/oven callbacks.

Graphical source routes in English and Urdu and an earlier native Windows release route reached the actual ending and returned to the menu with zero runtime errors/shutdown leaks. Focused tests cover all six settings tabs, character/jaw synchronization, sleep/control cleanup, 42 sampled animation clips, hunter personas, physical doors, hiding fairness, torch, two-hand weapon, tube fragments, graphics/accessibility, atomic saves and reconstructed captive gate state. Synthetic mobile tests cover independent fingers and compact EN/UR layouts; these are desktop tests, not phone hardware evidence.

`release_full_2` is a retained failed acceptance attempt on PCK5, with zero runtime errors/leaks: after a legitimate captive-house catch, all three items survived, but its old driver kept aiming at the distant gate from the recovery point. The external/source QA driver now waits for recovery and physically reacquires the gate on every attempt using real walking/sprint/actions. It fails unless the actual gate opens and ending occurs. This changed QA scripts only, with the same production PCK. The subsequent full-route result is listed separately; no failed result was rewritten.

The audio UID regression discovered during final packaging was a genuine failure: runtime ResourceSaver omitted the on-disk resource header UID while its cache still reported success. The exact original UID was restored, without altering the project setting or any bus/effect levels. Final export and native boot pass this disk/runtime check. The distinct intermittent pinned-engine editor startup race is documented in [GODOT_EDITOR_UID_DIAGNOSTIC.md](GODOT_EDITOR_UID_DIAGNOSTIC.md); older failures are retained.

Final artifact checks actually executed:

- `release_boot_6_ur`: actual PCK6 release/resources/76 streams/audio UID, Urdu onboarding and credits; clean PASS.
- `ending_ui_release_1`: 21 real terminal-panel checks in the release executable, English/Urdu at1280×720 and800×450, no gameplay HUD, focus/Escape/translation/reset/menu; clean PASS and captures inspected.
- `release_cold_create_2` then `release_cold_continue_2`: two separate executable processes, durable kitchen checkpoint, actual Continue, restored difficulty/objective and next food/oven callbacks; clean PASS.
- `release_full_4`: actual Normal New Game, supplied sedan, every authored house beat, natural hunter catch/recovery, cellar/abduction, all three captive items, physical gate crossing, actual ending, frozen movement/hidden HUD, menu return; clean PASS. The current build's exact PCK hash is in the result. The earlier PCK5 run additionally exercised recovery from a catch during the final gate approach and successfully re-walked to it.
- `android_export_3`, `android_package_verification.json`, `android_resource_paths.json`: APK created; v2/v3 signatures and16K ZIP alignment pass; arm64/minSDK24/target36/package identity, audio UID and154 house texture targets pass. All3444 APK ZIP entries inspected for excluded local configurations/tools/keys. No attached device or configured AVD.

Both final exports retain the exact known editor UID/empty-path startup pair in their logs; no other export errors occurred and the bus-file integrity guards passed. The separately launched Windows runtime checks above have zero such errors. This distinction is explicit in the generated validation index.

Final uncapped instrumented desktop route on RX560 at1440×900: house-stage median wall frames2.66–16.25ms; stage p95 up to27.51ms. The raw maximum2.42s includes scene loading/capture/route-driver overhead and is retained in `release_qa/release_frame_times.json`; no claim of hitch-free loading or universal60FPS is made. This is not an Android performance test.

## Remaining acceptance and release limitations

1. No Android device or configured emulator was available. APK construction/signature checks do not prove installation, touch/gyro, interruptions/resume, GPU/memory, battery/thermal or audio behavior on a phone.
2. Human manual exploration, native Urdu proofreading/listening, consistent actor-quality approval and measured real-device loudness remain unverified. Urdu review takes use one neural voice with character-specific processing; they are not a cleared final cast.
3. Commercial release is blocked by free-plan ElevenLabs recordings (later payment is not retroactive), unresolved Urdu/model voice rights, the shotgun pack's commercial purchase requirement, and unresolved supplied arm/prop/environment-texture provenance. No purchase or account upgrade was made. See [ASSET_LICENSES.md](ASSET_LICENSES.md). Generated appearance textures do not clear underlying model restrictions.
4. Some short isolated fixtures report shutdown ObjectDB/resource diagnostics; clean full-route runs and clean release boots are recorded separately. This is not a claim that every editor/test utility is leak-free.
5. Horror pacing and visual/narrative quality still require the owner's manual acceptance. This handover does not claim a human playthrough, all optional modes/endings tested, real facial motion capture, phoneme-level lip-sync or universal device performance.
6. Android export prints an old lowercase FBX texture fallback warning from the editor's filesystem cache. The exact APK audit checks all 154 house-texture UID mappings and their case-sensitive ZIP import/texture targets, including AsphaltDamaged; all pass. The warning was not silently discarded, and hardware validation remains outstanding.

## Files, reproduction and manual route

| Artifact | SHA-256 |
|---|---|
| Windows `TheUncle.exe` (109,138,944 bytes) | `0244ccc1a760278058457ec45284b68b1c10fab83fc365f56c7298885e0a53cb` |
| Windows `TheUncle.pck` (169,188,868 bytes) | `7c380d60c002410dfb3a021c0cadc188e8b40faa8f6a62a5a65f77ca8e577cc8` |
| Android `TheUncleReview.apk` (184,408,880 bytes) | `21be3f5387433b009f1b9f9d17a9051498d0deaeeaca6b5fb03f8d7e454d55df` |

The authoritative updated Godot project remains in the original workspace. Run `build/windows-review/TheUncle.exe` with the adjacent `TheUncle.pck`. The review APK uses package `com.theuncle.review` and development signing; it is not a store submission. [REVIEW_BUILD_MANUAL_ROUTE.md](REVIEW_BUILD_MANUAL_ROUTE.md) gives controls, every authored story beat, save/reload detours and ending checks.

`tools/run_godot_check.py` runs the actual engine/executable offscreen at BelowNormal priority and restores exact user settings and all four save-slot primary/backup/temp files, including after failures. `tools/run_godot_pipeline.py` bounds import/export, checks actual diagnostics and hashes, and guards the default bus file. QA scripts and transcript recovery are excluded from distributed packs. No desktop Computer Use or external publication occurred.

Baseline preservation: `evidence/codex_2026_11_11/baseline_sources.zip` plus source/status/hash manifests. Final changed-source/build identity: `evidence/codex_2026_11_11/handover_manifest.json`. These describe the dirty checkout; changes from earlier agents were not attributed wholesale to this run. Existing staged deletions of `scripts/ui/credits.gd` and `scripts/ui/main_menu.gd` remain staged. Active menu: `scenes/ui/main_menu.gd`.
