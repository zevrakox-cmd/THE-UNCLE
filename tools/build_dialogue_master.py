"""Build data/dialogue_master.json: every spoken line of THE UNCLE in one place (the source of truth for the dialogue
rewrite and the TTS regeneration). No line may be missed, so it is gathered from every place a line can live:

  1. data/voice_v2_script.json      the voiced story lines (stem, speaker, en, ur caption, direction)
  2. data/chacha_barks.json         Chachu's hunting barks (en / ur / mood)
  3. data/phone_replies.json        phone message threads (text only, not voiced)
  4. GDScript calls                 _say(...), _play_voice_line(...), station _say(stem, speaker, text, secs) and
                                    escape_house _say("text") - the line text, its speaker and its voice stem
  5. GDScript line tables           const ..._LINES := [...] (e.g. escape_house EMPTY_LINES / CHAIN_LINES)
  6. voice files on disk            every stem in assets/audio/voice_final/{en,ur} (a take with no line = orphan)

Each entry: id (stem or a stable hash), speaker, en, ur (from the voice script, the barks, or data/i18n_ur.json),
sources [file:line], takes {en, en_dg, ur, ur_whisper...} present on disk, flags (no_ur_text, no_en_take, no_ur_take,
hindi_words). Also writes docs/DIALOGUE_MASTER_REPORT.md with the counts and every gap.

Run:  python tools/build_dialogue_master.py
"""
import hashlib
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT_JSON = ROOT / "data" / "dialogue_master.json"
OUT_MD = ROOT / "docs" / "DIALOGUE_MASTER_REPORT.md"
VF = ROOT / "assets" / "audio" / "voice_final"

# Hindi / Indian words that must not be in Pakistani Urdu (docs/research/PAKISTANI_URDU_DIALOGUE.md); Urdu script
# and Roman forms. A hit is a flag for the rewrite, not an automatic error.
HINDI_WORDS = ["नमस्ते", "नमस्कार", "धन्यवाद", "नमस्ते", "नमस्ते", "शुक्रिया", "namaste", "namaskar", "dhanyavaad",
               "نمستے", "نمسکار", "دھنیواد", "پرنتو", "کرپیا", "سمے", "پرشن", "اتّر", "اُتر", "وِشواس", "ششما"]

STR = r'"((?:[^"\\]|\\.)*)"'


def stem_takes(stem: str) -> dict:
    out = {}
    for lang in ["en", "en_dg", "ur"]:
        for suffix in ["", "_whisper"]:
            for sub in ["", "barks/"]:
                p = VF / lang / f"{sub}{stem}{suffix}.ogg"
                if p.exists() and lang + suffix not in out:
                    out[lang + suffix] = str(p.relative_to(ROOT)).replace("\\", "/")
    return out


def hid(*parts: str) -> str:
    return "line_" + hashlib.sha1("|".join(parts).encode("utf-8")).hexdigest()[:10]


def main() -> int:
    ur = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8"))
    ur_dlg = ur.get("dialogue", {})
    ur_str = ur.get("strings", {})
    speakers = set(ur.get("speakers", {}).keys()) | {"Noor", "Chachu", "Chachu Nadeem", "Uncle Nadeem", "Ammi",
                                                      "Attendant", "Farhan", "Officer", "Radio", "Newsreader"}
    lines: dict = {}

    def add(key: str, speaker: str, en: str, src: str, stem: str = "", ur_text: str = "", direction: str = "",
            kind: str = "voiced") -> None:
        en = en.replace('\\"', '"').strip()
        if not en:
            return
        k = stem or hid(speaker, en)
        e = lines.setdefault(k, {"id": k, "speaker": speaker, "en": en, "ur": "", "direction": "", "kind": kind,
                                 "sources": [], "stem": stem})
        if src not in e["sources"]:
            e["sources"].append(src)
        if not e["speaker"] and speaker:
            e["speaker"] = speaker
        if ur_text and not e["ur"]:
            e["ur"] = ur_text
        if direction and not e["direction"]:
            e["direction"] = direction

    # 1. voice script
    vs = json.loads((ROOT / "data/voice_v2_script.json").read_text(encoding="utf-8"))
    for ent in vs.get("entries", []):
        add(ent["stem"], ent.get("speaker", ""), ent.get("en", ""), "data/voice_v2_script.json", ent["stem"],
            ent.get("ur_caption", ""), ent.get("direction", ""))
    # 2. barks
    barks = json.loads((ROOT / "data/chacha_barks.json").read_text(encoding="utf-8"))
    for k, v in barks.items():
        if isinstance(v, dict) and "en" in v:
            add(k, "Chachu", v["en"], "data/chacha_barks.json", k, v.get("ur", ""), v.get("mood", ""), "bark")
    # 3. phone threads (text)
    pr = ROOT / "data/phone_replies.json"
    if pr.exists():
        def walk(o, path):
            if isinstance(o, dict):
                for kk, vv in o.items():
                    walk(vv, path + "/" + str(kk))
            elif isinstance(o, list):
                for i, vv in enumerate(o):
                    walk(vv, path + f"[{i}]")
            elif isinstance(o, str) and " " in o and not o.startswith("res://"):
                add("", "Phone", o, "data/phone_replies.json" + path, "", ur_str.get(o, ""), "", "phone_text")
        walk(json.loads(pr.read_text(encoding="utf-8")), "")
    # 4 + 5. code
    call = re.compile(r"\b(_say|_play_voice_line|_line|say_line)\(\s*(.*)")
    table = re.compile(r"const\s+(\w*LINES\w*)\s*(?::=|=)\s*\[")
    for gd in sorted((ROOT / "scripts").rglob("*.gd")):
        rel = str(gd.relative_to(ROOT)).replace("\\", "/")
        if rel.startswith("scripts/ui/") or rel.endswith("tv_news_screen.gd"):
            continue   # menus / screens: written UI text, not speech
        text = gd.read_text(encoding="utf-8", errors="replace").splitlines()
        in_table = ""
        for i, ln in enumerate(text, 1):
            src = f"{rel}:{i}"
            m = table.search(ln)
            if m:
                in_table = m.group(1)
            if in_table:
                for s in re.findall(STR, ln):
                    if " " in s and not s.startswith("res://") and "%s" not in s:
                        epi = in_table.startswith("ENDING")
                        add("", "Narration" if epi else "Noor", s, src, "", ur_str.get(s, ""), "",
                            "epilogue_text" if epi else "line_table")
                if "]" in ln and not m or (m and ln.rstrip().endswith("]")):
                    in_table = ""
                continue
            c = call.search(ln)
            if not c or ln.lstrip().startswith("func ") or ln.lstrip().startswith("#"):
                continue
            args = re.findall(STR, c.group(2))
            if not args:
                continue
            stem = ""
            speaker = ""
            en = ""
            for a in args:
                if a.startswith("res://") and re.search(r"\.(wav|ogg|mp3)$", a):
                    stem = pathlib.PurePosixPath(a).stem
                elif re.fullmatch(r"[a-z0-9_]+", a) and not stem:
                    stem = a
                elif a in speakers or (a and len(a) < 24 and a[:1].isupper() and " " not in a.strip()):
                    speaker = speaker or a
                elif " " in a or len(a) > 12:
                    en = en or a
            if not en and len(args) == 1 and " " in args[0]:
                en = args[0]
            if not en:
                continue
            if not speaker and "escape_house" in rel:
                speaker = "Noor"
            add(stem, speaker, en, src, stem if stem and (VF / "en" / f"{stem}.ogg").exists() or stem in ur_dlg else "",
                ur_dlg.get(stem, "") or ur_str.get(en, ""), "", "voiced" if stem else "text")
    # a line found in code with no stem (its path was in a variable): the voice script's line with the same text
    by_text = {ent.get("en", "").strip(): ent["stem"] for ent in vs.get("entries", [])}
    for k in list(lines.keys()):
        e = lines[k]
        if not e["stem"] and e["en"] in by_text and by_text[e["en"]] in lines and by_text[e["en"]] != k:
            tgt = lines[by_text[e["en"]]]
            tgt["sources"] += [x for x in e["sources"] if x not in tgt["sources"]]
            del lines[k]
    # fill Urdu text and takes
    for e in lines.values():
        if not e["ur"]:
            e["ur"] = ur_dlg.get(e["stem"], "") or ur_str.get(e["en"], "")
        if not e["stem"] and e["kind"] in ("line_table", "text") and "escape_house" in " ".join(e["sources"]):
            # escape barks are named esc_ + the first seven words (docs/prompts/HYDROGEN_SMALL_2026-11-16.md)
            words = re.findall(r"[a-z0-9]+", e["en"].lower())[:7]
            cand = "esc_" + "_".join(words)
            if (VF / "en" / f"{cand}.ogg").exists() or (VF / "ur" / f"{cand}.ogg").exists():
                e["stem"] = cand
        e["takes"] = stem_takes(e["stem"]) if e["stem"] else {}
        flags = []
        if not e["ur"]:
            flags.append("no_ur_text")
        if e["kind"] not in ("phone_text", "epilogue_text"):
            if "en" not in e["takes"] and "en_dg" not in e["takes"]:
                flags.append("no_en_take")
            if "ur" not in e["takes"]:
                flags.append("no_ur_take")
        low = (e["ur"] + " " + e["en"]).lower()
        if any(w.lower() in low for w in HINDI_WORDS):
            flags.append("hindi_words")
        e["flags"] = flags
    # orphan takes (a file nobody plays any more)
    known = {e["stem"] for e in lines.values() if e["stem"]}
    orphans = sorted({p.stem.removesuffix("_whisper") for p in (VF / "en").glob("*.ogg")} - known)
    ordered = sorted(lines.values(), key=lambda e: (e["sources"][0] if e["sources"] else "", e["id"]))
    OUT_JSON.write_text(json.dumps({"version": "dialogue_master_1", "count": len(ordered), "lines": ordered},
                                   ensure_ascii=False, indent=1), encoding="utf-8")
    from collections import Counter
    fl = Counter(f for e in ordered for f in e["flags"])
    kinds = Counter(e["kind"] for e in ordered)
    spk = Counter(e["speaker"] or "?" for e in ordered)
    md = ["# Dialogue master report", "", f"Generated by `tools/build_dialogue_master.py` -> `data/dialogue_master.json`.",
          "", f"**{len(ordered)} lines.** Kinds: " + ", ".join(f"{k} {v}" for k, v in kinds.most_common()),
          "", "Speakers: " + ", ".join(f"{k} {v}" for k, v in spk.most_common()), "",
          "Gaps: " + (", ".join(f"{k} {v}" for k, v in fl.most_common()) or "none"), "",
          f"Orphan English takes (on disk, not referenced by any line found): {len(orphans)}", ""]
    for flag in ["no_ur_text", "no_en_take", "no_ur_take", "hindi_words"]:
        rows = [e for e in ordered if flag in e["flags"]]
        if rows:
            md += [f"## {flag} ({len(rows)})", ""]
            md += [f"- `{e['id']}` {e['speaker']}: {e['en'][:90]}  ({e['sources'][0]})" for e in rows[:400]]
            md.append("")
    if orphans:
        md += ["## Orphan takes", ""] + [f"- `{o}`" for o in orphans[:300]] + [""]
    OUT_MD.write_text("\n".join(md), encoding="utf-8")
    print(f"{len(ordered)} lines; gaps: {dict(fl)}; orphans: {len(orphans)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
