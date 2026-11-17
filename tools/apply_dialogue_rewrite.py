#!/usr/bin/env python3
"""Part 2: Apply data/dialogue_rewrite.json to game scripts, dialogue JSONs, i18n_ur.json, and renamed esc_* stems.

Usage:
  python tools/apply_dialogue_rewrite.py --dry-run
  python tools/apply_dialogue_rewrite.py --apply
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
RW_PATH = ROOT / "data/dialogue_rewrite.json"
VS_PATH = ROOT / "data/voice_v2_script.json"
BARKS_PATH = ROOT / "data/chacha_barks.json"
PHONE_PATH = ROOT / "data/phone_replies.json"
I18N_PATH = ROOT / "data/i18n_ur.json"
CAST_PATH = ROOT / "data/voice_cast.json"
VF = ROOT / "assets/audio/voice_final"

ALLOWED_SCRIPTS = [
    "scripts/systems/story_quest_director.gd",
    "scripts/systems/escape_house.gd",
    "scripts/systems/captive_chapter.gd",
    "scripts/cinematics/intro_director.gd",
    "scripts/cinematics/station_opening.gd",
    "scripts/ai/chacha_voice.gd",
    "scripts/world/cellar_world.gd",
]


def gd_escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def bark_stem(line: str) -> str:
    words = re.findall(r"[a-z0-9]+", line.lower())[:7]
    return "esc_" + "_".join(words)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="Write changes to disk (default is dry-run)")
    ap.add_argument("--dry-run", action="store_true", help="Print planned changes without modifying files")
    args = ap.parse_args()
    do_apply = bool(args.apply)

    rw = json.loads(RW_PATH.read_text(encoding="utf-8"))
    entries = rw.get("lines", []) + rw.get("extra_in_game_lines", [])

    # 1. Load allowed scripts into memory lines for exact literal replacements
    script_lines: dict[str, list[str]] = {}
    for rel in ALLOWED_SCRIPTS:
        p = ROOT / rel
        if p.exists():
            script_lines[rel] = p.read_text(encoding="utf-8").splitlines(keepends=True)

    changes_log: list[str] = []

    def replace_literal_near(rel: str, target_line: int | None, old_en: str, new_en: str, stem: str = "") -> int:
        lines = script_lines.get(rel)
        if lines is None or not old_en:
            return 0
        q_old = '"' + gd_escape(old_en) + '"'
        q_new = '"' + gd_escape(new_en) + '"'
        if q_old == q_new:
            return 0

        # Prioritize window near source line if provided, then scan entire file for remaining exact occurrences
        indices: list[int] = list(range(len(lines)))
        if target_line is not None and 1 <= target_line <= len(lines):
            window = sorted(range(len(lines)), key=lambda i: abs((i + 1) - target_line))
            indices = window

        hits = 0
        for idx in indices:
            if lines[idx].lstrip().startswith("#"):
                continue
            if q_old in lines[idx]:
                lines[idx] = lines[idx].replace(q_old, q_new)
                changes_log.append(f"[SCRIPT] {rel}:{idx + 1} ({stem or 'text'}): {old_en!r} -> {new_en!r}")
                hits += 1
            elif ('\\"' + gd_escape(old_en) + '\\"') in lines[idx]:
                # Wrapped subtitle literal e.g. Noor: "\"That's comforting.\""
                old_w = '\\"' + gd_escape(old_en) + '\\"'
                new_w = '\\"' + gd_escape(new_en) + '\\"'
                lines[idx] = lines[idx].replace(old_w, new_w)
                changes_log.append(f"[SCRIPT-WRAP] {rel}:{idx + 1} ({stem}): {old_en!r} -> {new_en!r}")
                hits += 1
            elif stem == "radio_bulletin" and "Newsreader:" in lines[idx]:
                m_nr = re.search(r'"Newsreader:\s*\\"([^\\]+)\\""', lines[idx])
                if m_nr:
                    old_wrapped = m_nr.group(0)
                    new_wrapped = '"Newsreader: \\"' + gd_escape(new_en) + '\\""'
                    lines[idx] = lines[idx].replace(old_wrapped, new_wrapped)
                    changes_log.append(f"[SCRIPT-WRAP] {rel}:{idx + 1} ({stem}): Newsreader subtitle updated")
                    hits += 1

        # Stem-based fallback ONLY for known lines slightly modified post-rewrite-generation
        if hits == 0 and stem in ("uncle_door_greeting_n2", "uncle_catch_whisper") and target_line is not None:
            pat = re.compile(rf'(\b(?:_say|_play_voice_line)\("res://assets/audio/voice/{re.escape(stem)}\.\w+",\s*"[^"]+",\s*)"((?:[^"\\]|\\.)*)"')
            for idx in indices[:60]:
                m = pat.search(lines[idx])
                if m:
                    lines[idx] = lines[idx][:m.start(2)] + gd_escape(new_en) + lines[idx][m.end(2):]
                    changes_log.append(f"[SCRIPT-STEM] {rel}:{idx + 1} ({stem}): {m.group(2)!r} -> {new_en!r}")
                    hits += 1
                    break
        return hits

    # Build map of source-directed and whole-script exact replacements
    replaced_pairs: set[tuple[str, str]] = set()
    for e in entries:
        eo = e.get("en_old", "")
        en = e.get("en", "")
        st = e.get("stem") or e.get("stem_old") or e.get("id", "")
        if not eo or eo == en:
            continue
        # First pass: explicit script sources with line hints
        for src in e.get("sources", []):
            if src.startswith("scripts/"):
                parts = src.split(":", 1)
                rel = parts[0]
                ln = int(parts[1]) if len(parts) > 1 and parts[1].isdigit() else None
                if rel in script_lines:
                    replace_literal_near(rel, ln, eo, en, st)
                    replaced_pairs.add((rel, eo))

    # Second pass: all remaining exact literal occurrences across the 7 allowed scripts
    for rel in ALLOWED_SCRIPTS:
        for e in entries:
            eo = e.get("en_old", "")
            en = e.get("en", "")
            st = e.get("stem") or e.get("stem_old") or e.get("id", "")
            if not eo or eo == en:
                continue
            replace_literal_near(rel, None, eo, en, st)

    # 2. Update data/voice_v2_script.json
    vs = json.loads(VS_PATH.read_text(encoding="utf-8"))
    by_stem = {}
    for e in entries:
        st = e.get("stem") or e.get("stem_new") or e.get("id")
        if st:
            by_stem[st] = e
    vs_changed = 0
    for ent in vs.get("entries", []):
        st = ent.get("stem", "")
        had_hi = "hi_spoken" in ent
        ent.pop("hi_spoken", None)
        if st in by_stem:
            rw_e = by_stem[st]
            if ent.get("en") != rw_e["en"] or ent.get("ur_caption") != rw_e["ur"] or had_hi:
                changes_log.append(f"[VOICE_V2] {st}: en={rw_e['en']!r} (dropped hi_spoken={had_hi})")
                ent["en"] = rw_e["en"]
                ent["ur_caption"] = rw_e["ur"]
                vs_changed += 1
        elif had_hi:
            changes_log.append(f"[VOICE_V2] {st}: dropped hi_spoken")
            vs_changed += 1

    # 3. Update data/chacha_barks.json
    barks = json.loads(BARKS_PATH.read_text(encoding="utf-8"))
    bark_changed = 0
    for k, v in barks.items():
        if not isinstance(v, dict) or "en" not in v:
            continue
        had_hi = "hi" in v
        v.pop("hi", None)
        if k in by_stem:
            rw_e = by_stem[k]
            if v.get("en") != rw_e["en"] or v.get("ur") != rw_e["ur"] or had_hi:
                changes_log.append(f"[BARKS] {k}: en={rw_e['en']!r} (removed hi={had_hi})")
                v["en"] = rw_e["en"]
                v["ur"] = rw_e["ur"]
                bark_changed += 1

    # 4. Update data/phone_replies.json
    phone = json.loads(PHONE_PATH.read_text(encoding="utf-8"))
    phone_changed = 0
    for e in entries:
        for src in e.get("sources", []):
            m = re.match(r"data/phone_replies\.json/(\w+)\[(\d+)\]", src)
            if m and m.group(1) in phone:
                lst = phone[m.group(1)]
                idx = int(m.group(2))
                if idx < len(lst) and lst[idx] != e["en"]:
                    changes_log.append(f"[PHONE] {m.group(1)}[{idx}]: {lst[idx]!r} -> {e['en']!r}")
                    lst[idx] = e["en"]
                    phone_changed += 1

    # 5. Compute esc_* stem renames
    stem_renames: list[tuple[str, str]] = []
    for e in entries:
        eo = e.get("en_old", "")
        en = e.get("en", "")
        st_old = e.get("stem_old") or e.get("stem") or ""
        if (st_old.startswith("esc_") or any("escape_house.gd" in s for s in e.get("sources", []))) and eo != "Still locked: %s.":
            so = bark_stem(eo)
            sn = bark_stem(en)
            if so != sn and ((VF / "en" / f"{so}.ogg").exists() or (VF / "ur" / f"{so}.ogg").exists()):
                stem_renames.append((so, sn))
                changes_log.append(f"[RENAME] {so} -> {sn}")

    # 6. Update data/i18n_ur.json
    i18n = json.loads(I18N_PATH.read_text(encoding="utf-8"))
    dlg = i18n.setdefault("dialogue", {})
    strs = i18n.setdefault("strings", {})

    rename_map = dict(stem_renames)
    for so, sn in stem_renames:
        if so in dlg:
            dlg.pop(so)

    old_en_candidates: set[str] = set()
    for e in entries:
        st = e.get("stem_new") or e.get("stem") or e.get("id", "")
        if st and not st.startswith("line_") and st != "AMMI_MESSAGE":
            final_stem = rename_map.get(st, st)
            if e.get("stem_old") == "esc_still_locked_s":
                final_stem = "esc_still_locked_s"
            elif (e.get("stem_old") or "").startswith("esc_") or any("escape_house.gd" in s for s in e.get("sources", [])):
                if e.get("en_old") != "Still locked: %s.":
                    final_stem = bark_stem(e["en"])
            if dlg.get(final_stem) != e["ur"]:
                changes_log.append(f"[I18N-DLG] {final_stem}")
                dlg[final_stem] = e["ur"]
        if e.get("en") and e.get("ur"):
            if strs.get(e["en"]) != e["ur"]:
                changes_log.append(f"[I18N-STR] +{e['en'][:50]!r}")
                strs[e["en"]] = e["ur"]
        if e.get("en_old") and e["en_old"] != e.get("en"):
            old_en_candidates.add(e["en_old"])

    # Determine which en_old strings are still used ANYWHERE in updated scripts or data/*.json
    corpus_parts: list[str] = []
    for p in (ROOT / "scripts").rglob("*.gd"):
        rel = p.relative_to(ROOT).as_posix()
        if rel in script_lines:
            corpus_parts.append("".join(script_lines[rel]))
        else:
            corpus_parts.append(p.read_text(encoding="utf-8", errors="ignore"))
    corpus_parts.append(json.dumps(vs, ensure_ascii=False))
    corpus_parts.append(json.dumps(barks, ensure_ascii=False))
    corpus_parts.append(json.dumps(phone, ensure_ascii=False))
    for dp in (ROOT / "data").glob("*.json"):
        if dp.name in ("dialogue_rewrite.json", "dialogue_master.json", "i18n_ur.json", "voice_v2_script.json", "chacha_barks.json", "phone_replies.json", "voice_cast.json", "voice_envelopes.json"):
            continue
        corpus_parts.append(dp.read_text(encoding="utf-8", errors="ignore"))
    full_corpus = "\n".join(corpus_parts)

    pruned_old_en = 0
    for eo in sorted(old_en_candidates):
        if eo in strs and gd_escape(eo) not in full_corpus and eo not in full_corpus:
            changes_log.append(f"[I18N-DEL] -{eo[:60]!r}")
            strs.pop(eo)
            pruned_old_en += 1

    print(f"Summary ({'APPLY' if do_apply else 'DRY-RUN'}):")
    print(f"  Total logged changes: {len(changes_log)}")
    print(f"  voice_v2_script updated: {vs_changed}")
    print(f"  chacha_barks updated: {bark_changed}")
    print(f"  phone_replies updated: {phone_changed}")
    print(f"  esc_* stem renames: {len(stem_renames)}")
    print(f"  Unused old i18n strings removed: {pruned_old_en}")
    for line in changes_log:
        print(" ", line)

    if not do_apply:
        return 0

    for rel, lines in script_lines.items():
        (ROOT / rel).write_text("".join(lines), encoding="utf-8")
    VS_PATH.write_text(json.dumps(vs, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    BARKS_PATH.write_text(json.dumps(barks, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    PHONE_PATH.write_text(json.dumps(phone, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    I18N_PATH.write_text(json.dumps(i18n, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Execute esc_* stem file renames across en, en_dg, ur (+ _whisper) + voice_cast.json
    for so, sn in stem_renames:
        for lang in ("en", "en_dg", "ur"):
            for suf in ("", "_whisper"):
                src_f = VF / lang / f"{so}{suf}.ogg"
                dst_f = VF / lang / f"{sn}{suf}.ogg"
                if src_f.exists():
                    if dst_f.exists():
                        dst_f.unlink()
                    src_f.replace(dst_f)

    if CAST_PATH.exists():
        cast = json.loads(CAST_PATH.read_text(encoding="utf-8"))
        takes = cast.get("takes", {})
        for so, sn in stem_renames:
            if so in takes:
                takes[sn] = takes.pop(so)
        fb = []
        for fpath in cast.get("local_fallback_files", []):
            for so, sn in stem_renames:
                fpath = fpath.replace(f"/{so}.ogg", f"/{sn}.ogg").replace(f"/{so}_whisper.ogg", f"/{sn}_whisper.ogg")
            fb.append(fpath)
        cast["local_fallback_files"] = sorted(fb)
        CAST_PATH.write_text(json.dumps(cast, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print("Applied all Part 2 changes cleanly.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
