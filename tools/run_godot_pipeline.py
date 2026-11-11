"""Bounded, low-priority headless import/export with complete logs."""
from pathlib import Path
import argparse, hashlib, json, subprocess, sys

ROOT = Path(__file__).resolve().parents[1]
ENGINE = Path(r'C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe')
OUT = ROOT/'evidence/codex_2026_11_11'

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('step',choices=['import','export','android'])
    parser.add_argument('name')
    opt=parser.parse_args()
    cmd=[str(ENGINE),'--headless','--path',str(ROOT),'--log-file',str(OUT/(opt.name+'.log'))]
    if opt.step=='import': cmd += ['--editor','--quit']
    elif opt.step=='export':
        (ROOT/'build/windows-review').mkdir(parents=True,exist_ok=True)
        cmd += ['--export-release','Windows Review',str(ROOT/'build/windows-review/TheUncle.exe')]
    else:
        (ROOT/'build/android-review').mkdir(parents=True,exist_ok=True)
        cmd += ['--export-debug','Android Review',str(ROOT/'build/android-review/TheUncleReview.apk')]
    flags=subprocess.BELOW_NORMAL_PRIORITY_CLASS|subprocess.CREATE_NO_WINDOW if sys.platform=='win32' else 0
    bus_file=ROOT/'default_bus_layout.tres'
    bus_before=hashlib.sha256(bus_file.read_bytes()).hexdigest()
    if 'uid="uid://bhfkshffh5qdv"' not in bus_file.read_text(encoding='utf8').splitlines()[0]:
        raise RuntimeError('Default bus header UID missing on disk; export refused.')
    timed_out=False
    with (OUT/(opt.name+'.console.txt')).open('w',encoding='utf8') as log:
        child=subprocess.Popen(cmd,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,creationflags=flags)
        try: code=child.wait(timeout=900)
        except subprocess.TimeoutExpired:
            timed_out=True
            subprocess.run(['taskkill','/PID',str(child.pid),'/T','/F'],capture_output=True)
            code=child.wait()
    console=(OUT/(opt.name+'.console.txt')).read_text(encoding='utf8',errors='replace')
    errors=[line for line in console.splitlines() if any(key in line for key in ('SCRIPT ERROR:','ERROR:','SHADER ERROR:'))]
    # Godot #117362: editor audio-bus autosave can race UID-cache loading.
    # Keep the exact diagnostics visible; do not confuse this reproduced
    # upstream startup issue with a failed artifact or a runtime clean pass.
    known=[]
    uid_line='ERROR: Unrecognized UID: "uid://bhfkshffh5qdv".'
    save_line="ERROR: Can't save resource to empty path. Provide non-empty path or a Resource with non-empty resource_path."
    startup='\n'.join(console.splitlines()[:200])
    if uid_line in startup and save_line in startup:
        known=[line for line in errors if line in (uid_line,save_line)]
    fatal=[line for line in errors if line not in known]
    if hashlib.sha256(bus_file.read_bytes()).hexdigest() != bus_before:
        fatal.append('Default audio resource changed during editor pipeline; inspect exact diff.')
    result={'step':opt.step,'exit_code':code,'timed_out':timed_out,'errors':errors,'known_editor_startup_diagnostics':known,'fatal_errors':fatal,'passed':code==0 and not timed_out and not fatal}
    if opt.step=='export':
        result['artifacts']=[]
        for file in (ROOT/'build/windows-review').glob('TheUncle.*'):
            if file.is_file(): result['artifacts'].append({'file':file.name,'bytes':file.stat().st_size,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
        result['passed']=result['passed'] and all((ROOT/'build/windows-review'/name).is_file() for name in ('TheUncle.exe','TheUncle.pck'))
    elif opt.step=='android':
        file=ROOT/'build/android-review/TheUncleReview.apk'
        result['passed']=result['passed'] and file.is_file()
        result['artifacts']=[{'file':file.name,'bytes':file.stat().st_size,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()}] if file.is_file() else []
    (OUT/(opt.name+'.result.json')).write_text(json.dumps(result,indent=2),encoding='utf8')
    print(json.dumps(result,indent=2))
    sys.exit(0 if result['passed'] else 1)

if __name__=='__main__': main()
