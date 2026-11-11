"""Generate a test index from executed result files; never invent missing passes."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / 'evidence/codex_2026_11_11'
CHECKS = [
    ('full_run_10_urdu','Graphical New Game to ending/menu; Urdu'),
    ('full_run_11_en','Graphical New Game to ending/menu; English, later fixes'),
    ('intro_vehicle_2','Actual arrival, transparent cabin, one car, exact parking handoff'),
    ('hiding_1','Real hide/reveal/exit, facing and closed-door witness occlusion'),
    ('mobile_9_ur','Synthetic multi-touch/look/actions/weapon/flash/accessibility/Urdu layout'),
    ('mobile_8_en','Synthetic English touch layout and desktop shared mouse-look regression'),
    ('weapon_8','Desktop gun regression after named touch actions/HUD changes'),
    ('dinner_face_2','Visual actual-light/shadow/unshaded jaw A/B; captures inspected'),
    ('final_import_2','Headless editor import; default audio bus preserved'),
    ('windows_export_6','Final Windows release-template export; terminal HUD/input/localization polish'),
    ('release_boot_6_ur','Final exported executable/resources/Urdu onboarding/menu'),
    ('release_cold_create_2','First executable process writes durable kitchen save fixture'),
    ('release_cold_continue_2','Fresh executable Continue restores save and advances food/oven objective'),
    ('release_full_2','Retained failed route: caught at gate; old driver stayed at respawn'),
    ('release_full_3','PCK5 full route PASS with real recovery/reacquired gate; before final ending UI polish'),
    ('ending_ui_1','Retained failed source fixture: compact Urdu overflow and profiler scene-transition access'),
    ('ending_ui_2','Source terminal screen EN/UR/800px, HUD/focus/Escape/next-player reset'),
    ('ending_ui_release_1','Actual release terminal screen EN/UR/800px, HUD/focus/Escape/reset'),
    ('release_full_4','Final PCK6 full route, actual ending/HUD/input/menu acceptance'),
    ('android_export_3','Android Review APK export; not a hardware run'),
    ('android_package_verification','APK signature v2/v3, 16K alignment, ABI/SDK/package; no device run'),
    ('android_resource_paths','Exact-case APK UID/import/texture targets for 154 house textures'),
    ('rain_1','World-space rain visibility and real roof collision at both houses'),
    ('act_transition_regression_5','Act transition/freeze regression'),
    ('smoke_8','Six-system integration suite; real inventory pickup/drop'),
    ('characters_sync_1','Actual English/Urdu speech-to-chin, upright actors'),
    ('animation_sweep_2','42 clips sampled and captured, prior hunter root fix'),
    ('monster_sweep_4','All hunter personas, 6 clips, corrected roots/crouch'),
    ('sleep_1','Actual entry/sleep/wake/control cleanup'),
    ('weapon_7','Two-handed gun/actual body shadow/fire/occlusion/cleanup'),
    ('flashlight_1','Real lens emitter, walls/closed doors, shadow/toggle'),
    ('doors_1','Physical hunter/door hinge/break/front gate and pickup occlusion'),
    ('flashing_1','Active flashes cancelled, steady candles/emergency'),
    ('graphics_1','Actual brightness pixels, HUD, AA/filter/scale/shadows'),
    ('ui_3','All tabs English/Urdu and compact viewport/focus/reset/rebind'),
    ('audio_settings_1','Bus preferences/duck/mute composition'),
    ('occlusion_1','Sight and grab respect walls, closed doors and hiding'),
    ('continue_1','Actual menu Continue into reconstructed kitchen scene'),
    ('story_save_regression_3','Kitchen/captive/gate state roundtrip'),
    ('save_atomic_regression','Atomic save/fallback fixture'),
    ('catch_route_1','Isolated encounter/recovery to actual ending/menu'),
    ('tube_1','Real glass fragments, collision/settling/idempotence'),
    ('render_filter_profile_1','Warmed render A/B; no quality cuts justified'),
]

def main():
    lines = ['# Executed validation index — 11 November 2026', '',
             'Generated from result JSON, not from narrative claims. Fixtures and input-driven route tests are separate from a human playthrough. Short-fixture shutdown leak warnings are counted separately from runtime failures. Earlier failed runs remain in evidence.', '',
             '| Check | Scope | Result | Runtime errors | Shutdown diagnostics |',
             '|---|---|---|---|---|']
    for name, scope in CHECKS:
        path = EVIDENCE / (name+'.result.json')
        if not path.exists() and name in ('android_package_verification','android_resource_paths'):
            path=EVIDENCE/(name+'.json')
        if not path.exists():
            log = EVIDENCE / (('save_atomic' if name == 'save_atomic_regression' else name)+'.log')
            if log.exists():
                content=log.read_text(encoding='utf8',errors='replace')
                if 'FINISHED failures=0' in content and 'SCRIPT ERROR:' not in content:
                    lines.append(f'| [{name}](../evidence/codex_2026_11_11/{log.name}) | {scope} | PASS (direct log; no wrapper JSON) | 0 | See log |')
                    continue
            lines.append(f'| {name} | {scope} | NOT RECORDED / pending | — | — |')
            continue
        result = json.loads(path.read_text(encoding='utf8'))
        outcome='PASS' if result.get('passed') else 'FAIL'
        known=len(result.get('known_editor_startup_diagnostics',[]))
        if known: outcome += f' ({known} known editor startup diagnostics)'
        errors=result.get('runtime_errors',result.get('fatal_errors',result.get('errors',[])))
        lines.append(f'| [{name}](../evidence/codex_2026_11_11/{path.name}) | {scope} | {outcome} | {len(errors)} | {len(result.get("shutdown_leaks",[]))} |')
    lines += ['', 'Historical failures retained: mobile1/2/4 exposed fixture/order defects later repaired; earlier route drivers failed after legitimate second catches; release_boot_4_ur exposed a missing on-disk audio UID even though export4 completed. Do not substitute a prior pass for the final artifact. See GODOT_EDITOR_UID_DIAGNOSTIC.md for the distinct pinned-engine editor startup race.', '', 'Device/audio limits: no Android device attached; no measured phone loudness, native Urdu proofreading or commercial voice clearance. A desktop background run does not establish mobile performance. See ASSET_LICENSES.md and FINAL_REVIEW_HANDOVER.md for remaining work.','']
    (ROOT/'docs/EXECUTED_VALIDATION.md').write_text('\n'.join(lines),encoding='utf8')
    print('Wrote docs/EXECUTED_VALIDATION.md from executed results.')

if __name__ == '__main__': main()
