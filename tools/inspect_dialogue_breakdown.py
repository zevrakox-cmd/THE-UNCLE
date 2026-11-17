import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
with open(ROOT / "data" / "dialogue_master.json", "r", encoding="utf-8") as f:
    data = json.load(f)

lines = data["lines"]
print(f"Total entries: {len(lines)}")
for idx, l in enumerate(lines):
    print(f"[{idx:03d}] id={l['id']} speaker={l.get('speaker')} kind={l.get('kind')} stem={l.get('stem')}")
    print(f"      en={l.get('en')}")
    print(f"      ur={l.get('ur')}")
    print(f"      sources={l.get('sources')}")
    print(f"      flags={l.get('flags')}")
