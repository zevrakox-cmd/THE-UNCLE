"""Match key production assets to supplied files by content, never by claim alone."""
from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parents[1]
SUPPLIED = ROOT.parent / 'TheUncle_Assets'
SOURCES = [SUPPLIED / '01_House', SUPPLIED / '02_Characters', SUPPLIED / '08_Abandoned House', SUPPLIED / '14_PSX Shotgun Asset-Pack [FIXED]']
TARGETS = [ROOT / 'assets/characters/aarav/Character_12.fbx', ROOT / 'assets/characters/police/Character_17_Police.fbx', ROOT / 'assets/environment/house/Models/House.fbx', ROOT / 'assets/models/weapons/SawedOffDoubleBarrelShotgun.fbx']
TARGETS += list((ROOT / 'assets/environment/abandoned').glob('*.fbx'))
TARGETS += list((ROOT / 'assets/environment/abandoned').glob('*.glb'))

def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def main():
    candidates = [f for source in SOURCES for f in source.rglob('*') if f.is_file() and f.suffix.lower() in ('.fbx','.glb')]
    rows = []
    for target in TARGETS:
        digest = sha(target)
        matches = [str(f) for f in candidates if f.stat().st_size == target.stat().st_size and sha(f) == digest]
        rows.append({'project_asset':target.relative_to(ROOT).as_posix(),'sha256':digest,'bytes':target.stat().st_size,'exact_supplied_matches':matches})
    out = ROOT / 'evidence/codex_2026_11_11/supplied_asset_matches.json'
    out.write_text(json.dumps(rows,indent=2),encoding='utf8')
    for row in rows:
        print(row['project_asset'], 'MATCH' if row['exact_supplied_matches'] else 'NO EXACT MATCH', *row['exact_supplied_matches'])

if __name__ == '__main__':
    main()
