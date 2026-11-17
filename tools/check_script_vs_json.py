import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
vs = json.loads((ROOT / "data/voice_v2_script.json").read_text(encoding="utf-8"))
by_stem = {e["stem"]: e for e in vs.get("entries", [])}

call_re = re.compile(r'(?:_say|_play_voice_line|_noor_line)\(\s*"(?:res://assets/audio/voice/)?([a-z0-9_]+)(?:\.(?:wav|mp3|ogg))?"\s*,\s*(?:"([^"]+)"\s*,\s*)?"((?:[^"\\]|\\.)*)"')
for gd in sorted((ROOT / "scripts").rglob("*.gd")):
    rel = str(gd.relative_to(ROOT)).replace("\\", "/")
    txt = gd.read_text(encoding="utf-8", errors="replace")
    for m in call_re.finditer(txt):
        stem = m.group(1)
        gd_en = m.group(3)
        if stem in by_stem:
            vs_en = by_stem[stem]["en"]
            if gd_en.strip() != vs_en.strip():
                print(f"MISMATCH [{stem}] in {rel}:")
                print(f"  GD_SCRIPT : {gd_en}")
                print(f"  VOICE_JSON: {vs_en}")
