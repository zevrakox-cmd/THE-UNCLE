"""Verify an existing local APK; never install, upload or expose signing keys."""
from pathlib import Path
import hashlib, json, os, subprocess, sys

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'evidence/codex_2026_11_11'
SDK=Path.home()/'AppData/Local/Android/Sdk'
BUILD=SDK/'build-tools/36.0.0'
APK=ROOT/'build/android-review/TheUncleReview.apk'

def run(cmd,env):
    result=subprocess.run([str(item) for item in cmd],cwd=ROOT,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120,creationflags=subprocess.CREATE_NO_WINDOW)
    return result.returncode,result.stdout+result.stderr

def main():
    env=os.environ.copy()
    env['JAVA_HOME']=r'C:\Program Files\Microsoft\jdk-21.0.12.101-hotspot'
    sign_code,sign=run([BUILD/'apksigner.bat','verify','--verbose',APK],env)
    badge_code,badging=run([BUILD/'aapt.exe','dump','badging',APK],env)
    align_code,align=run([BUILD/'zipalign.exe','-c','-P','16','-v','4',APK],env)
    device_code,devices=run([SDK/'platform-tools/adb.exe','devices','-l'],env)
    rows=[row for row in devices.splitlines() if '\tdevice' in row]
    result={'passed':sign_code==0 and badge_code==0 and align_code==0 and "name='com.theuncle.review'" in badging and "native-code: 'arm64-v8a'" in badging,
            'apk_sha256':hashlib.sha256(APK.read_bytes()).hexdigest(),'signature_exit_code':sign_code,'signature':sign.strip(),'alignment_exit_code':align_code,
            'alignment_result':align.strip().splitlines()[-1] if align.strip() else '',
            'badging':[row for row in badging.splitlines() if row.startswith(('package:','sdkVersion:','targetSdkVersion:','native-code:','uses-permission:','application-label:'))],
            'adb_exit_code':device_code,'attached_device_count':len(rows),'configured_avds':[p.stem for p in (Path.home()/'.android/avd').glob('*.ini')],
            'installed_or_run_on_device':False,'signing':'development debug key; not store signing'}
    (OUT/'android_package_verification.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    print(json.dumps(result,indent=2))
    return 0 if result['passed'] else 1

if __name__=='__main__': sys.exit(main())
