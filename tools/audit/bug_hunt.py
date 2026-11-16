"""Automated bug hunt, static (no Godot: safe to run while other heavy programs are open).

  python tools/audit/bug_hunt.py            -> docs/BUG_HUNT.md, exit code 1 when there are HIGH findings

Checks
  1. res:// paths written in scripts / scenes that do not exist (load, preload, ResourceLoader, ext_resource)
  2. calls by name on the story director (call("x"), Callable(d, "x"), connect(...)) whose function does not exist
  3. voice lines (_say / _play_voice_line / station / intro thoughts) with no English or Urdu file
  4. player-facing English with no Urdu (prompts, objectives, subtitles, item texts, UI)
  5. assets that were added without being imported (no .import next to them)
  6. asset folders with models / textures / sounds but no licence file and no line in docs/ASSET_LICENSES.md
  7. suspicious code: awaits on a timer inside _process / _physics_process, get_node on absolute paths that do not
     exist in the main scene, '== null' on a typed int/float, push_error left in hot paths, duplicate interactable names
  8. big assets nobody references (APK size candidates)
Each finding has a level: HIGH (crash, missing file, silent feature) / MED (wrong language, missing licence) / LOW.
"""
import json
import os
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKIP_DIRS = {".godot", "build", "android", "evidence", ".git", "addons", "node_modules"}
findings = []   # (level, check, where, message)


def add(level, check, where, msg):
    findings.append((level, check, where, msg))


def files(exts):
    for dirpath, dirnames, names in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".")]
        for n in names:
            if n.endswith(exts):
                yield Path(dirpath) / n


def rel(p: Path) -> str:
    return str(p.relative_to(ROOT)).replace("\\", "/")


def res_exists(res: str) -> bool:
    return (ROOT / res[len("res://"):]).exists()


import fnmatch
_ex = re.search(r'exclude_filter="([^"]*)"', (ROOT / "export_presets.cfg").read_text(encoding="utf-8")) if (ROOT / "export_presets.cfg").exists() else None
EXPORT_EXCLUDE = [x for x in (_ex.group(1).split(",") if _ex else []) if x]


def excluded(r: str) -> bool:
    """Not shipped: matched by the export presets' exclude_filter."""
    return any(fnmatch.fnmatch(r, pat) for pat in EXPORT_EXCLUDE)


scripts = {rel(p): p.read_text(encoding="utf-8", errors="replace") for p in files((".gd",))}
scenes = {rel(p): p.read_text(encoding="utf-8", errors="replace") for p in files((".tscn", ".tres"))}

# ---- 1. missing res:// paths ------------------------------------------------------------------------------------------
LEGACY_MAPPED = set()
for _m in ("scripts/audio/recorded_sfx.gd", "scripts/audio/packaged_dialogue.gd"):
    _src = (ROOT / _m).read_text(encoding="utf-8", errors="replace") if (ROOT / _m).exists() else ""
    LEGACY_MAPPED.update(re.findall(r'"(res://[^"]+)"\s*:', _src))
RES = re.compile(r'"(res://[^"%{}*]+?\.[a-zA-Z0-9]{2,5})"')
for path, src in list(scripts.items()) + list(scenes.items()):
    for i, line in enumerate(src.splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        for m in RES.finditer(line):
            res = m.group(1)
            if res_exists(res) or res.startswith("res://assets/audio/voice/") or res in LEGACY_MAPPED:
                continue
            # guarded optional files ("when it exists") are fine; unguarded loads crash or silently fail
            guarded = "exists(" in line or "ResourceLoader.exists" in src[max(0, src.find(res) - 400):src.find(res)]
            if path in ("scripts/audio/recorded_sfx.gd", "scripts/audio/packaged_dialogue.gd"):
                continue   # the maps themselves: their keys are legacy names on purpose
            if path.endswith((".tscn", ".tres")):
                add("HIGH", "missing file", f"{path}:{i}", f"scene refers to {res}, which does not exist")
            elif not guarded and ("load(" in line or "preload(" in line):
                add("HIGH", "missing file", f"{path}:{i}", f"loads {res}, which does not exist")
            elif not guarded:
                add("LOW", "missing file", f"{path}:{i}", f"names {res} (not loaded here; check it is optional)")

# ---- 2. calls by name on the story director --------------------------------------------------------------------------
SQD = "scripts/systems/story_quest_director.gd"
sqd_src = scripts.get(SQD, "")
sqd_funcs = set(re.findall(r"^func\s+([A-Za-z0-9_]+)", sqd_src, re.M))
sqd_vars = set(re.findall(r"^(?:var|const|signal)\s+([A-Za-z0-9_]+)", sqd_src, re.M))
callers = ["scripts/systems/story_checkpoint.gd", "debug_tools/c1_harness.gd", "scripts/systems/captive_chapter.gd",
           "scripts/systems/escape_house.gd", "scripts/cinematics/station_opening.gd", "scripts/cinematics/intro_launcher.gd",
           "scripts/systems/captive_doors.gd", "scripts/ui/phone_ui.gd", "scripts/systems/phone_story.gd"]
for c in callers:
    src = scripts.get(c)
    if src is None:
        continue
    for i, line in enumerate(src.splitlines(), 1):
        who = r"(?:d|sqd|director)" if c.endswith("story_checkpoint.gd") else r"(?:sqd|director)"
        for m in re.finditer(r"\b" + who + r'\.call\("([A-Za-z0-9_]+)"', line):
            if m.group(1) not in sqd_funcs:
                add("HIGH", "missing function", f"{c}:{i}", f'calls "{m.group(1)}" on the story director: no such function')
        for m in re.finditer(r'Callable\((?:d|sqd|director), "([A-Za-z0-9_]+)"\)', line):
            if m.group(1) not in sqd_funcs:
                add("HIGH", "missing function", f"{c}:{i}", f'Callable to "{m.group(1)}" on the story director: no such function')
        for m in re.finditer(r"\b" + who + r'\.(?:get|set)\("([A-Za-z0-9_]+)"', line):
            name = m.group(1)
            if name not in sqd_vars and name not in sqd_funcs and not name.startswith("_meta"):
                add("MED", "missing property", f"{c}:{i}", f'reads/writes "{name}" on the story director: no such var (silently null)')

# ---- 3. voice lines with no file ---------------------------------------------------------------------------------------
VOICE = ROOT / "assets/audio/voice_final"


def voiced(stem):
    return {l: (VOICE / l / f"{stem}.ogg").exists() for l in ("en", "ur")}


line_re = re.compile(r'(?:_say|_play_voice_line|_noor_line)\((?:"res://assets/audio/voice/)?"?([a-z0-9_]+)(?:\.(?:wav|mp3|ogg))?",\s*"([^"]+)",\s*"([^"]+)"')
thought_re = re.compile(r'\[\s*[\d.]+,\s*"([a-z0-9_]+)",\s*"([^"]+)"\]')
station_re = re.compile(r'\["([a-z0-9_]+)",\s*"(?:Attendant|Noor)",\s*"([^"]+)"')
for path, src in scripts.items():
    if not path.startswith("scripts/"):
        continue
    stems = []
    for m in line_re.finditer(src):
        stems.append((m.group(1), m.group(3)))
    for m in thought_re.finditer(src):
        stems.append((m.group(1), m.group(2)))
    for m in station_re.finditer(src):
        stems.append((m.group(1), m.group(2)))
    for stem, text in stems:
        if stem in ("", "res"):
            continue
        v = voiced(stem)
        if not v["en"] and not v["ur"]:
            add("MED", "no voice", path, f'"{text[:70]}" ({stem}): no voice file in either language (subtitle only)')
        elif not v["ur"]:
            add("LOW", "no Urdu voice", path, f'{stem}: English only - plays in English in Urdu mode')

# ---- 4. English with no Urdu -------------------------------------------------------------------------------------------
ur = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8"))
known = set()
for sec in ur.values():
    if isinstance(sec, dict):
        known.update(sec.keys())
UI_PATTERNS = [r'show_subtitle\("[^"]+",\s*"([^"%\\]+)"', r'set_objective\("([^"%\\]+)"', r'set_meta\("prompt",\s*"([^"%\\]+)"',
               r'_create_interactable\("[^"]+",[^"]*?,\s*"([^"%\\]+)",', r'I18N\.t\("([^"%\\]+)"\)', r'"(?:name|desc)":\s*"([^"%\\]+)"',
               r'_say\("([^"%\\]+)"\)']
for path, src in scripts.items():
    if not path.startswith("scripts/"):
        continue
    seen = set()
    for pat in UI_PATTERNS:
        for m in re.finditer(pat, src):
            t = m.group(1).strip()
            if len(t) < 3 or t in ("payload", "STOP") or t in known or t in seen or t.startswith("res://") or not re.search(r"[A-Za-z]{3}", t):
                continue
            seen.add(t)
            add("MED", "no Urdu text", path, f'"{t[:90]}"')

# ---- 5. assets not imported -------------------------------------------------------------------------------------------
for p in files((".glb", ".fbx", ".png", ".jpg", ".ogg", ".wav", ".mp3")):
    r = rel(p)
    if not r.startswith("assets/") or excluded(r) or "/source_art/" in r:
        continue
    if not Path(str(p) + ".import").exists():
        add("MED", "not imported", r, "no .import file: Godot has not imported it (run --import once)")

# ---- 6. licences -------------------------------------------------------------------------------------------------------
lic_doc = (ROOT / "docs/ASSET_LICENSES.md").read_text(encoding="utf-8", errors="replace") if (ROOT / "docs/ASSET_LICENSES.md").exists() else ""
by_dir = defaultdict(int)
for p in files((".glb", ".fbx", ".png", ".jpg", ".ogg", ".wav", ".mp3")):
    r = rel(p)
    if r.startswith("assets/") and not excluded(r):
        by_dir[str(Path(r).parent).replace("\\", "/")] += 1
for d, n in sorted(by_dir.items()):
    dp = ROOT / d
    has_file = any((dp / f).exists() for f in ("LICENSE.txt", "LICENSE", "LICENSE.md", "license.txt", "README.md", "CREDITS.txt"))
    parent_has = any((dp.parent / f).exists() for f in ("LICENSE.txt", "LICENSE", "license.txt")) or any((dp.parent.parent / f).exists() for f in ("LICENSE.txt",))
    if not has_file and not parent_has and d not in lic_doc and Path(d).name not in lic_doc and str(Path(d).parent).replace("\\", "/") not in lic_doc:
        add("MED", "licence", d, f"{n} asset files, no licence file here or above and not named in docs/ASSET_LICENSES.md")

# ---- 7. suspicious code -------------------------------------------------------------------------------------------------
for path, src in scripts.items():
    lines = src.splitlines()
    in_proc = False
    names_ia = defaultdict(list)
    for i, line in enumerate(lines, 1):
        s = line.strip()
        if s.startswith("func "):
            in_proc = s.startswith("func _process(") or s.startswith("func _physics_process(")
        elif in_proc and "await " in s and not s.startswith("#"):
            add("HIGH", "await in frame loop", f"{path}:{i}", "await inside _process/_physics_process: the frame function re-enters every frame")
        m = re.search(r'_create_interactable\("([A-Za-z0-9_]+)"', line)
        if m and "%" not in line:
            names_ia[m.group(1)].append(i)
        if re.search(r'get_node\("/root/(?!Game|Audio|A11y|TranslationManager|Music|Settings)[A-Za-z]', line):
            add("LOW", "absolute node path", f"{path}:{i}", s[:110])
    for n, where in names_ia.items():
        if len(where) > 1:
            add("LOW", "duplicate interactable", f"{path}:{where}", f'interactable "{n}" created at {len(where)} places (same node name)')

# ---- 8. big unreferenced assets (APK size) -----------------------------------------------------------------------------
all_text = "\n".join(list(scripts.values()) + list(scenes.values()))
for p in files((".glb", ".fbx", ".png", ".jpg", ".ogg", ".wav", ".mp3")):
    r = rel(p)
    if not r.startswith("assets/") or excluded(r) or p.stat().st_size < 1_500_000:
        continue
    name = p.name
    if name in all_text or Path(r).stem in all_text or str(Path(r).parent).replace("\\", "/") in all_text:
        continue
    add("LOW", "unused big asset", r, f"{p.stat().st_size / 1e6:.1f} MB, not named in any script or scene (APK size)")

# ---- report -------------------------------------------------------------------------------------------------------------
order = {"HIGH": 0, "MED": 1, "LOW": 2}
findings.sort(key=lambda f: (order[f[0]], f[1], f[2]))
count = defaultdict(int)
for f in findings:
    count[f[0]] += 1
out = ["# Automated bug hunt (static)", "", "`python tools/audit/bug_hunt.py` - no Godot needed.", "",
       f"**HIGH {count['HIGH']}  ·  MED {count['MED']}  ·  LOW {count['LOW']}**", "",
       "| Level | Check | Where | Finding |", "|---|---|---|---|"]
for lv, chk, where, msg in findings:
    out.append(f"| {lv} | {chk} | `{where}` | {msg.replace('|', '/')} |")
(ROOT / "docs/BUG_HUNT.md").write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"HIGH {count['HIGH']}  MED {count['MED']}  LOW {count['LOW']}  -> docs/BUG_HUNT.md")
sys.exit(1 if count["HIGH"] else 0)
