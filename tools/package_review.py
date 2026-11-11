"""Package only verified local review artifacts and explicit safe documentation."""
from pathlib import Path
import hashlib, json, shutil, zipfile, ctypes, os
from summarize_validation import CHECKS as INDEXED_CHECKS

ROOT=Path(__file__).resolve().parents[1]
EVIDENCE=ROOT/'evidence/codex_2026_11_11'
DEST=ROOT/'build/TheUncle-Review-2026-11-11'
CHECKS=('windows_export_6','release_boot_6_ur','release_cold_create_2','release_cold_continue_2','ending_ui_release_1','release_full_4','android_export_3')

def digest(file): return hashlib.sha256(file.read_bytes()).hexdigest()

def main():
    if os.name=='nt': ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(),0x4000)
    for name in CHECKS:
        data=json.loads((EVIDENCE/(name+'.result.json')).read_text(encoding='utf8'))
        if not data.get('passed'): raise RuntimeError('Cannot package failed check: '+name)
    final=json.loads((EVIDENCE/'release_full_4.result.json').read_text(encoding='utf8'))
    if final.get('pck_sha256') != digest(ROOT/'build/windows-review/TheUncle.pck'):
        raise RuntimeError('Final route did not validate the current PCK.')
    android=json.loads((EVIDENCE/'android_package_verification.json').read_text(encoding='utf8'))
    if not android.get('passed') or android.get('apk_sha256') != digest(ROOT/'build/android-review/TheUncleReview.apk'):
        raise RuntimeError('APK signature/alignment identity not verified.')
    paths=json.loads((EVIDENCE/'android_resource_paths.json').read_text(encoding='utf8'))
    if not paths.get('passed') or paths.get('apk_sha256')!=android.get('apk_sha256'):
        raise RuntimeError('Exact-case Android resource UID audit missing or stale.')
    report=(ROOT/'docs/FINAL_REVIEW_HANDOVER.md').read_text(encoding='utf8')
    if 'still in progress' in report: raise RuntimeError('Handover has unresolved build-verification text.')
    written=set()
    def copy(source,relative):
        target=DEST/relative
        target.parent.mkdir(exist_ok=True,parents=True)
        shutil.copy2(ROOT/source,target)
        written.add(target)
    for file in ('TheUncle.exe','TheUncle.pck'): copy('build/windows-review/'+file,'Windows/'+file)
    copy('build/android-review/TheUncleReview.apk','Android/TheUncleReview.apk')
    for file in ('FINAL_REVIEW_HANDOVER.md','CLAUDE_HANDOVER_RECONCILIATION.md','EXECUTED_VALIDATION.md','REVIEW_BUILD_MANUAL_ROUTE.md','ASSET_LICENSES.md','GODOT_EDITOR_UID_DIAGNOSTIC.md'):
        copy('docs/'+file,'docs/'+file)
    copy('docs/claude_recovery/file_touch_index.json','docs/claude_recovery/file_touch_index.json')
    for file in ('THIRD_PARTY_NOTICES.txt','GODOT_LICENSE.txt'):
        copy('assets/licenses/'+file,'LICENSES/'+file)
    for file in ('IMFellEnglishSC-OFL.txt','Inter-OFL.txt','NotoNastaliqUrdu-OFL.txt','NotoNaskhArabic-OFL.txt'):
        copy('assets/ui/fonts/'+file,'LICENSES/'+file)
    copy('assets/animations/psx_library/LICENSE.txt','LICENSES/PSX-Animation-Library.txt')
    copy('assets/models/vehicles/arrival_sedan/ATTRIBUTION.txt','LICENSES/Arrival-Sedan.txt')
    copy('assets/audio/ui/LICENSE.txt','LICENSES/Kenney-Interface-Sounds.txt')
    for file in (*[name+'.result.json' for name in CHECKS],'android_package_verification.json','android_resource_paths.json','handover_manifest.json','release_qa/release_frame_times.json'):
        copy('evidence/codex_2026_11_11/'+file,'evidence/codex_2026_11_11/'+file)
    for name,_scope in INDEXED_CHECKS:
        file=EVIDENCE/(name+'.result.json')
        if file.is_file(): copy(str(file.relative_to(ROOT)),'evidence/codex_2026_11_11/'+file.name)
        else:
            log=EVIDENCE/(name+'.log')
            if log.is_file(): copy(str(log.relative_to(ROOT)),'evidence/codex_2026_11_11/'+log.name)
    copy('evidence/codex_2026_11_11/save_atomic.log','evidence/codex_2026_11_11/save_atomic.log')
    # Only actual release logs: source editor logs can contain local server tokens.
    for name in ('release_boot_6_ur','release_cold_create_2','release_cold_continue_2','ending_ui_release_1','release_full_2','release_full_3','release_full_4'):
        copy('evidence/codex_2026_11_11/'+name+'.console.txt','evidence/codex_2026_11_11/'+name+'.console.txt')
    for file in ('sedan_exterior.png','sedan_cabin.png','sedan_door_open.png','release_qa/release_boot_credits_ur.png','release_qa/c4_full_playthrough_42_ending.png'):
        copy('evidence/codex_2026_11_11/'+file,'screenshots/'+Path(file).name)
    copy('evidence/codex_2026_11_11/release_qa/c4_full_playthrough_03_intro_t12.png','screenshots/arrival_cabin_in_game.png')
    for file in ('ending_en_800.png','ending_ur_800.png'):
        copy('evidence/codex_2026_11_11/'+file,'screenshots/'+file)
    (DEST/'README.md').write_text('''# THE UNCLE — local review build

By ABDUL MUEED LASHARY (Mueed), Lashary Studio. Godot 4.7.2 / GL Compatibility.

Run **Windows/TheUncle.exe**, keeping TheUncle.pck beside it. WASD move, mouse look, E interact, Shift sprint, C crouch, F flashlight, Q throw, G drop, Tab objective, Esc pause. Optional shotgun: 2/middle mouse raises it, left mouse fires.

**Android/TheUncleReview.apk** is a development-signed arm64 review package (com.theuncle.review, Android 7/API24 minimum, target36). Signature/alignment verified; no device installation or performance test was possible. It is not a Play Store submission.

The updated source project remains at G:/Games For Playstore/the-uncle. No source history, credentials, personal saves or signing keys are included here. No commit or publication was performed.

Read **docs/FINAL_REVIEW_HANDOVER.md** for recovered Claude history, subsequent changes, executed tests and remaining limitations; follow **docs/REVIEW_BUILD_MANUAL_ROUTE.md** for the complete authored route to the ending. Source English/Urdu and packaged Windows route tests reached the actual ending. Automated movement and scripted aiming are separate from a human playthrough.

**Local review only: not commercially cleared.** Voice rights, the shotgun commercial licence and some supplied asset/texture provenance remain unresolved. Native Urdu listening/proofreading, real-device loudness and phone testing remain outstanding. See docs/ASSET_LICENSES.md and LICENSES/. Do not publish this package as a cleared commercial release.
''',encoding='utf8')
    written.add(DEST/'README.md')
    rows=[]
    for file in sorted(written): rows.append(digest(file)+'  '+file.relative_to(DEST).as_posix())
    (DEST/'SHA256SUMS.txt').write_text('\n'.join(rows)+'\n',encoding='utf8')
    written.add(DEST/'SHA256SUMS.txt')
    archive=DEST.with_suffix('.zip')
    with zipfile.ZipFile(archive,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as pack:
        for file in sorted(written): pack.write(file,arcname=DEST.name+'/'+file.relative_to(DEST).as_posix())
    with zipfile.ZipFile(archive) as pack:
        bad=pack.testzip()
        if bad: raise RuntimeError('Archive CRC failure: '+bad)
    result={'archive':str(archive),'bytes':archive.stat().st_size,'sha256':digest(archive),'files':len(rows)+1,'crc_verified':True,'commercially_cleared':False,'no_credentials_or_personal_saves':True}
    (EVIDENCE/'review_package.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    archive.with_suffix('.zip.sha256').write_text(result['sha256']+'  '+archive.name+'\n',encoding='utf8')
    print(json.dumps(result,indent=2))

if __name__=='__main__': main()
