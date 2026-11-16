"""Light static audit (no Godot): which spoken lines in the scripts have no voice file, and which player-facing English
strings have no Urdu translation in data/i18n_ur.json.

  python tools/audit/voice_and_urdu_gaps.py            -> docs/AUDIT_VOICE_URDU_GAPS.md
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICE = ROOT / "assets/audio/voice_final"
SCRIPTS = ["scripts/systems/story_quest_director.gd", "scripts/systems/captive_chapter.gd", "scripts/systems/escape_house.gd",
           "scripts/cinematics/station_opening.gd", "scripts/cinematics/intro_director.gd", "scripts/systems/kitchen_appliances.gd",
           "scripts/ui/item_inspect.gd", "scripts/ui/police_report.gd", "scripts/systems/escape_items.gd"]

ur = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8"))
known = set()
for sec in ur.values():
    if isinstance(sec, dict):
        known.update(sec.keys())


def has_voice(stem: str) -> dict:
    return {lang: (VOICE / lang / f"{stem}.ogg").exists() for lang in ("en", "ur")}


def bark_stem(line: str) -> str:
    words = re.sub(r"[^a-z0-9 ]+", " ", line.lower()).split()
    return "esc_" + "_".join(words[:7])


no_voice = []
no_urdu = []
seen = set()
for rel in SCRIPTS:
    src = (ROOT / rel).read_text(encoding="utf-8")
    # _say / _play_voice_line("res://assets/audio/voice/<stem>.wav", "Speaker", "Text", ...)
    for m in re.finditer(r'(?:_say|_play_voice_line)\("res://assets/audio/voice/([a-z0-9_]+)\.(?:wav|mp3|ogg)",\s*"([^"]+)",\s*"([^"]+)"', src):
        stem, who, text = m.groups()
        hv = has_voice(stem)
        if not all(hv.values()):
            no_voice.append((rel, stem, who, text, hv))
        if text not in known:
            no_urdu.append((rel, "line", text))
    # escape barks, voiced by stem
    if rel.endswith("escape_house.gd"):
        for m in re.finditer(r'_say\("([^"%]+)"\)', src):
            text = m.group(1)
            hv = has_voice(bark_stem(text))
            if not all(hv.values()):
                no_voice.append((rel, bark_stem(text), "Noor", text, hv))
            if text not in known:
                no_urdu.append((rel, "bark", text))
    # subtitles and objectives, prompts, item texts
    for pat, kind in [(r'show_subtitle\("[^"]+",\s*"([^"%]+)"', "subtitle"), (r'set_objective\("([^"%]+)"', "objective"),
                      (r'set_meta\("prompt",\s*"([^"%]+)"', "prompt"), (r'_create_interactable\("[^"]+",[^"]*"([^"%]+)"', "prompt"),
                      (r'I18N\.t\("([^"%]+)"\)', "ui"), (r'"(?:name|desc)":\s*"([^"%]+)"', "item"),
                      (r'"(Open the [^"]+|Hide under the bed|Come out from under the bed|Close the Freezer|Open the Freezer)"', "prompt")]:
        for m in re.finditer(pat, src):
            text = m.group(1)
            if text and text not in known and (rel, kind, text) not in seen:
                seen.add((rel, kind, text))
                no_urdu.append((rel, kind, text))

out = ["# Audit: lines with no voice file, and text with no Urdu translation", "",
       "Made by `python tools/audit/voice_and_urdu_gaps.py` (static: reads the scripts, `assets/audio/voice_final` and",
       "`data/i18n_ur.json`; no Godot).", "", f"## No voice file ({len(no_voice)})", "",
       "| Script | Stem | Speaker | Line | en | ur |", "|---|---|---|---|---|---|"]
for rel, stem, who, text, hv in no_voice:
    out.append(f"| {Path(rel).name} | `{stem}` | {who} | {text} | {'yes' if hv['en'] else '**no**'} | {'yes' if hv['ur'] else '**no**'} |")
out += ["", f"## No Urdu translation ({len(no_urdu)})", "", "| Script | Kind | English |", "|---|---|---|"]
for rel, kind, text in no_urdu:
    out.append(f"| {Path(rel).name} | {kind} | {text} |")
(ROOT / "docs/AUDIT_VOICE_URDU_GAPS.md").write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"no voice: {len(no_voice)}  no urdu: {len(no_urdu)}  -> docs/AUDIT_VOICE_URDU_GAPS.md")
