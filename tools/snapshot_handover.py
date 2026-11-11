"""Record source preservation and review artifact identity without committing."""
from pathlib import Path
import hashlib, json, subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'evidence/codex_2026_11_11'

def git(*args):
    return subprocess.check_output(['git',*args],cwd=ROOT,text=True,encoding='utf8',errors='replace').strip()

def main():
    baseline=json.loads((OUT/'baseline_sources.json').read_text(encoding='utf8'))
    rows=[]
    for item in baseline:
        file=ROOT/item['path']
        digest=hashlib.sha256(file.read_bytes()).hexdigest() if file.is_file() else None
        if digest != item['sha256']:
            rows.append({'path':item['path'],'takeover_sha256':item['sha256'],'current_sha256':digest,'state':'modified' if digest else 'missing'})
    artifacts=[]
    for name in ('TheUncle.exe','TheUncle.pck'):
        file=ROOT/'build/windows-review'/name
        if file.is_file(): artifacts.append({'path':file.relative_to(ROOT).as_posix(),'bytes':file.stat().st_size,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    apk=ROOT/'build/android-review/TheUncleReview.apk'
    if apk.is_file(): artifacts.append({'path':apk.relative_to(ROOT).as_posix(),'bytes':apk.stat().st_size,'sha256':hashlib.sha256(apk.read_bytes()).hexdigest()})
    # Current identity, not an assertion that every file was created by this run.
    inventory=[]
    for directory in ('scripts','scenes','data','assets/animations/retargeted','assets/models/vehicles/arrival_sedan','assets/characters','assets/player','assets/audio/voice_final'):
        for file in sorted((ROOT/directory).rglob('*')):
            if not file.is_file() or 'source_art' in file.parts or file.suffix.lower() not in ('.gd','.tscn','.json','.tres','.glb','.fbx','.png','.ogg'): continue
            inventory.append({'path':file.relative_to(ROOT).as_posix(),'bytes':file.stat().st_size,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    result={'branch':git('branch','--show-current'),'head':git('rev-parse','HEAD'),'committed_by_this_run':False,'baseline_source_count':len(baseline),'changed_recorded_sources':rows,'staged_user_changes':git('diff','--cached','--name-status').splitlines(),'artifacts':artifacts}
    result['current_implementation_inventory']=inventory
    result['inventory_attribution']='Current file identity; historical creation/ownership is not inferred from this inventory.'
    (OUT/'handover_manifest.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    (OUT/'handover_git_status.txt').write_text(git('status','--short')+'\n',encoding='utf8')
    print('Recorded',len(rows),'changed takeover sources and',len(artifacts),'build artifacts. No commit created.')

if __name__=='__main__': main()
