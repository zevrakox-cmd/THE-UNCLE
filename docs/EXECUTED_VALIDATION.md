# Executed validation index — 11 November 2026

> Historical acceptance scope: the later user playthrough exposed additional defects that these fixtures did not establish as fixed. Do not use this index as current game-completion proof. Latest results are under `evidence/manual_feedback_2026_11_11/`; read `CODEX_TO_CLAUDE_HANDOFF.md` for the continuation state and remaining manual acceptance.

Generated from result JSON, not from narrative claims. Fixtures and input-driven route tests are separate from a human playthrough. Short-fixture shutdown leak warnings are counted separately from runtime failures. Earlier failed runs remain in evidence.

| Check | Scope | Result | Runtime errors | Shutdown diagnostics |
|---|---|---|---|---|
| [full_run_10_urdu](../evidence/codex_2026_11_11/full_run_10_urdu.result.json) | Graphical New Game to ending/menu; Urdu | PASS | 0 | 0 |
| [full_run_11_en](../evidence/codex_2026_11_11/full_run_11_en.result.json) | Graphical New Game to ending/menu; English, later fixes | PASS | 0 | 0 |
| [intro_vehicle_2](../evidence/codex_2026_11_11/intro_vehicle_2.result.json) | Actual arrival, transparent cabin, one car, exact parking handoff | PASS | 0 | 0 |
| [hiding_1](../evidence/codex_2026_11_11/hiding_1.result.json) | Real hide/reveal/exit, facing and closed-door witness occlusion | PASS | 0 | 2 |
| [mobile_9_ur](../evidence/codex_2026_11_11/mobile_9_ur.result.json) | Synthetic multi-touch/look/actions/weapon/flash/accessibility/Urdu layout | PASS | 0 | 0 |
| [mobile_8_en](../evidence/codex_2026_11_11/mobile_8_en.result.json) | Synthetic English touch layout and desktop shared mouse-look regression | PASS | 0 | 0 |
| [weapon_8](../evidence/codex_2026_11_11/weapon_8.result.json) | Desktop gun regression after named touch actions/HUD changes | PASS | 0 | 0 |
| [dinner_face_2](../evidence/codex_2026_11_11/dinner_face_2.result.json) | Visual actual-light/shadow/unshaded jaw A/B; captures inspected | PASS | 0 | 0 |
| [final_import_2](../evidence/codex_2026_11_11/final_import_2.result.json) | Headless editor import; default audio bus preserved | PASS | 0 | 0 |
| [windows_export_6](../evidence/codex_2026_11_11/windows_export_6.result.json) | Final Windows release-template export; terminal HUD/input/localization polish | PASS (2 known editor startup diagnostics) | 0 | 0 |
| [release_boot_6_ur](../evidence/codex_2026_11_11/release_boot_6_ur.result.json) | Final exported executable/resources/Urdu onboarding/menu | PASS | 0 | 0 |
| [release_cold_create_2](../evidence/codex_2026_11_11/release_cold_create_2.result.json) | First executable process writes durable kitchen save fixture | PASS | 0 | 0 |
| [release_cold_continue_2](../evidence/codex_2026_11_11/release_cold_continue_2.result.json) | Fresh executable Continue restores save and advances food/oven objective | PASS | 0 | 0 |
| [release_full_2](../evidence/codex_2026_11_11/release_full_2.result.json) | Retained failed route: caught at gate; old driver stayed at respawn | FAIL | 0 | 0 |
| [release_full_3](../evidence/codex_2026_11_11/release_full_3.result.json) | PCK5 full route PASS with real recovery/reacquired gate; before final ending UI polish | PASS | 0 | 0 |
| [ending_ui_1](../evidence/codex_2026_11_11/ending_ui_1.result.json) | Retained failed source fixture: compact Urdu overflow and profiler scene-transition access | FAIL | 1 | 0 |
| [ending_ui_2](../evidence/codex_2026_11_11/ending_ui_2.result.json) | Source terminal screen EN/UR/800px, HUD/focus/Escape/next-player reset | PASS | 0 | 0 |
| [ending_ui_release_1](../evidence/codex_2026_11_11/ending_ui_release_1.result.json) | Actual release terminal screen EN/UR/800px, HUD/focus/Escape/reset | PASS | 0 | 0 |
| [release_full_4](../evidence/codex_2026_11_11/release_full_4.result.json) | Final PCK6 full route, actual ending/HUD/input/menu acceptance | PASS | 0 | 0 |
| [android_export_3](../evidence/codex_2026_11_11/android_export_3.result.json) | Android Review APK export; not a hardware run | PASS (2 known editor startup diagnostics) | 0 | 0 |
| [android_package_verification](../evidence/codex_2026_11_11/android_package_verification.json) | APK signature v2/v3, 16K alignment, ABI/SDK/package; no device run | PASS | 0 | 0 |
| [android_resource_paths](../evidence/codex_2026_11_11/android_resource_paths.json) | Exact-case APK UID/import/texture targets for 154 house textures | PASS | 0 | 0 |
| [rain_1](../evidence/codex_2026_11_11/rain_1.result.json) | World-space rain visibility and real roof collision at both houses | PASS | 0 | 2 |
| [act_transition_regression_5](../evidence/codex_2026_11_11/act_transition_regression_5.log) | Act transition/freeze regression | PASS (direct log; no wrapper JSON) | 0 | See log |
| [smoke_8](../evidence/codex_2026_11_11/smoke_8.result.json) | Six-system integration suite; real inventory pickup/drop | PASS | 0 | 2 |
| [characters_sync_1](../evidence/codex_2026_11_11/characters_sync_1.result.json) | Actual English/Urdu speech-to-chin, upright actors | PASS | 0 | 0 |
| [animation_sweep_2](../evidence/codex_2026_11_11/animation_sweep_2.result.json) | 42 clips sampled and captured, prior hunter root fix | PASS | 0 | 0 |
| [monster_sweep_4](../evidence/codex_2026_11_11/monster_sweep_4.result.json) | All hunter personas, 6 clips, corrected roots/crouch | PASS | 0 | 0 |
| [sleep_1](../evidence/codex_2026_11_11/sleep_1.result.json) | Actual entry/sleep/wake/control cleanup | PASS | 0 | 0 |
| [weapon_7](../evidence/codex_2026_11_11/weapon_7.result.json) | Two-handed gun/actual body shadow/fire/occlusion/cleanup | PASS | 0 | 0 |
| [flashlight_1](../evidence/codex_2026_11_11/flashlight_1.result.json) | Real lens emitter, walls/closed doors, shadow/toggle | PASS | 0 | 2 |
| [doors_1](../evidence/codex_2026_11_11/doors_1.result.json) | Physical hunter/door hinge/break/front gate and pickup occlusion | PASS | 0 | 2 |
| [flashing_1](../evidence/codex_2026_11_11/flashing_1.result.json) | Active flashes cancelled, steady candles/emergency | PASS | 0 | 2 |
| [graphics_1](../evidence/codex_2026_11_11/graphics_1.result.json) | Actual brightness pixels, HUD, AA/filter/scale/shadows | PASS | 0 | 0 |
| [ui_3](../evidence/codex_2026_11_11/ui_3.result.json) | All tabs English/Urdu and compact viewport/focus/reset/rebind | PASS | 0 | 0 |
| [audio_settings_1](../evidence/codex_2026_11_11/audio_settings_1.result.json) | Bus preferences/duck/mute composition | PASS | 0 | 2 |
| [occlusion_1](../evidence/codex_2026_11_11/occlusion_1.result.json) | Sight and grab respect walls, closed doors and hiding | PASS | 0 | 2 |
| [continue_1](../evidence/codex_2026_11_11/continue_1.result.json) | Actual menu Continue into reconstructed kitchen scene | PASS | 0 | 2 |
| [story_save_regression_3](../evidence/codex_2026_11_11/story_save_regression_3.result.json) | Kitchen/captive/gate state roundtrip | PASS | 0 | 0 |
| [save_atomic_regression](../evidence/codex_2026_11_11/save_atomic.log) | Atomic save/fallback fixture | PASS (direct log; no wrapper JSON) | 0 | See log |
| [catch_route_1](../evidence/codex_2026_11_11/catch_route_1.result.json) | Isolated encounter/recovery to actual ending/menu | PASS | 0 | 0 |
| [tube_1](../evidence/codex_2026_11_11/tube_1.result.json) | Real glass fragments, collision/settling/idempotence | PASS | 0 | 0 |
| [render_filter_profile_1](../evidence/codex_2026_11_11/render_filter_profile_1.result.json) | Warmed render A/B; no quality cuts justified | PASS | 0 | 0 |

Historical failures retained: mobile1/2/4 exposed fixture/order defects later repaired; earlier route drivers failed after legitimate second catches; release_boot_4_ur exposed a missing on-disk audio UID even though export4 completed. Do not substitute a prior pass for the final artifact. See GODOT_EDITOR_UID_DIAGNOSTIC.md for the distinct pinned-engine editor startup race.

Device/audio limits: no Android device attached; no measured phone loudness, native Urdu proofreading or commercial voice clearance. A desktop background run does not establish mobile performance. See ASSET_LICENSES.md and FINAL_REVIEW_HANDOVER.md for remaining work.
