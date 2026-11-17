import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
lines = json.load(open(ROOT / "evidence/all_190_lines_dump.json", encoding="utf-8"))

for i, l in enumerate(lines):
    stem = l.get("stem") or l["id"]
    spk = l.get("speaker", "")
    en = l.get("en", "")
    ur = l.get("ur", "")
    kind = l.get("kind", "")
    sources = l.get("sources", [])
    print(f"{i:03d} | {stem[:28]:28} | {spk:18} | {kind:12} | {en}")
