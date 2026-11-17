import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
report = (ROOT / "docs/DIALOGUE_MASTER_REPORT.md").read_text(encoding="utf-8")
m_sec = report.split("## Orphan takes")[1] if "## Orphan takes" in report else ""
orphans = re.findall(r"^- `([^`]+)`", m_sec, re.M)
print(f"Checking {len(orphans)} orphan takes...")

esc_gd = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")
esc_strings = re.findall(r'"((?:[^"\\]|\\.)*)"', esc_gd)
esc_stems = {}
for s in esc_strings:
    words = re.findall(r"[a-z0-9]+", s.lower())[:7]
    if words:
        esc_stems["esc_" + "_".join(words)] = s

script_hits = {}
for p in list((ROOT / "scripts").rglob("*.gd")) + list((ROOT / "data").rglob("*.json")):
    if p.name in ("dialogue_master.json", "voice_envelopes.json", "dialogue_rewrite.json"):
        continue
    rel = str(p.relative_to(ROOT)).replace("\\", "/")
    txt = p.read_text(encoding="utf-8", errors="replace")
    for o in orphans:
        if o in txt:
            script_hits.setdefault(o, []).append(rel)

for o in orphans:
    em = esc_stems.get(o)
    hits = script_hits.get(o, [])
    status = "USED (esc)" if em else ("REFERENCED" if hits else "TRUE ORPHAN")
    detail = em if em else ", ".join(hits)
    print(f"  {o:46} | {status:14} | {detail}")
