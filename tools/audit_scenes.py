import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
lines = json.load(open(ROOT / "evidence/all_190_lines_dump.json", encoding="utf-8"))

out = []
for i, l in enumerate(lines):
    out.append(f"--- #{i+1} | ID: {l['id']} | SPK: {l.get('speaker')} | KIND: {l.get('kind')} | STEM: {l.get('stem')} ---")
    out.append(f"SRC: {', '.join(l.get('sources', []))}")
    out.append(f"DIR: {l.get('direction', '')}")
    out.append(f"EN : {l.get('en', '')}")
    out.append(f"UR : {l.get('ur', '')}")
    out.append(f"FLG: {l.get('flags', [])}")

(ROOT / "evidence/all_190_audit.txt").write_text("\n".join(out), encoding="utf-8")
print(f"Wrote {len(lines)} lines to evidence/all_190_audit.txt")
