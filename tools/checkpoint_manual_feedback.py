"""Preserve the dirty review state before the manual-feedback repair pass."""
from pathlib import Path
import datetime, hashlib, json, subprocess, zipfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'evidence/manual_feedback_2026_11_11'
BACKUP=ROOT.parent/'TheUncle_Backups/manual-feedback-2026-11-11'

def main():
    OUT.mkdir(exist_ok=True,parents=True)
    BACKUP.mkdir(exist_ok=True,parents=True)
    archive=BACKUP/'before_repairs.zip'
    if archive.exists():
        print('Existing manual-feedback baseline preserved:',archive)
        return
    files=[]
    for directory in ('scripts','scenes','data','assets/shaders','tools','docs'):
        files += [p for p in (ROOT/directory).rglob('*') if p.is_file() and p.suffix.lower() in ('.gd','.tscn','.gdshader','.json','.py','.md') and 'claude_recovery' not in p.parts]
    files += [ROOT/'project.godot',ROOT/'default_bus_layout.tres',ROOT/'export_presets.cfg']
    records=[]
    with zipfile.ZipFile(archive,'x',compression=zipfile.ZIP_DEFLATED) as pack:
        for file in sorted(set(files)):
            relative=file.relative_to(ROOT).as_posix()
            data=file.read_bytes()
            pack.writestr(relative,data)
            records.append({'path':relative,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest()})
    (BACKUP/'source_hashes.json').write_text(json.dumps(records,indent=2),encoding='utf8')
    status=subprocess.check_output(['git','status','--short'],cwd=ROOT)
    (BACKUP/'git_status.txt').write_bytes(status)
    (OUT/'baseline.json').write_text(json.dumps({'archive':str(archive),'sha256':hashlib.sha256(archive.read_bytes()).hexdigest(),'source_files':len(records)},indent=2),encoding='utf8')
    print('Backed up',len(records),'current source/document files to',archive)

if __name__=='__main__': main()
