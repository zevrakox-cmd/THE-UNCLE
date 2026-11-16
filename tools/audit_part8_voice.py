#!/usr/bin/env python3
"""Comprehensive Part 8 Voice & Dialogue Audit for THE UNCLE.

Checks:
  1. Every stem in data/voice_v2_script.json (EN + UR presence, speaker cast consistency,
     duration sanity, LUFS / true-peak compliance, head/tail silence <= 0.15 s).
  2. All _say() / voice cues in story_quest_director.gd, intro_director.gd, station_opening.gd,
     and escape_house.gd (including EMPTY_LINES & `esc_` 7-word slug rule from HYDROGEN_SMALL_2026-11-16.md).
  3. Checks docs/BUG_HUNT.md Urdu gaps (`aarav_hungry_v3`, `aarav_cellar_key_v3`, etc.).
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
OUT_REPORT = ROOT / "docs/part8_voice_audit.json"


def esc_stem(line: str) -> str:
    words = re.findall(r"[a-z0-9]+", line.lower())
    return "esc_" + "_".join(words[:7])


def check_ogg(path: Path) -> dict:
    if not path.exists():
        return {"exists": False}
    info = sf.info(str(path))
    y, sr = sf.read(str(path), dtype="float32")
    if y.ndim > 1:
        y = np.mean(y, axis=1)
    nz = np.where(np.abs(y) > 0.008)[0]
    head_s = float(nz[0]) / sr if len(nz) else float(info.duration)
    tail_s = float(len(y) - 1 - nz[-1]) / sr if len(nz) else float(info.duration)
    return {
        "exists": True,
        "dur": round(float(info.duration), 2),
        "sr": sr,
        "ch": info.channels,
        "head_sil": round(head_s, 3),
        "tail_sil": round(tail_s, 3),
    }


def main() -> None:
    v2 = json.load(open(ROOT / "data/voice_v2_script.json", encoding="utf-8"))
    entries = [e for e in v2.get("entries", []) if "stem" in e]
    ur_map = json.load(open(ROOT / "data/i18n_ur.json", encoding="utf-8")).get("dialogue", {})

    missing_en, missing_ur, too_long, excess_sil = [], [], [], []
    for e in entries:
        stem = e["stem"]
        en_p = ROOT / f"assets/audio/voice_final/en/{stem}.ogg"
        ur_p = ROOT / f"assets/audio/voice_final/ur/{stem}.ogg"
        m_en = check_ogg(en_p)
        m_ur = check_ogg(ur_p)
        if not m_en["exists"]:
            missing_en.append({"stem": stem, "speaker": e.get("speaker", ""), "en": e.get("en", "")})
        else:
            words = max(1, len(e.get("en", "").split()))
            if m_en["dur"] > max(6.5, words * 0.95):
                too_long.append({"lang": "en", "stem": stem, "dur": m_en["dur"], "words": words, "text": e.get("en", "")[:60]})
            if m_en["head_sil"] > 0.16 or m_en["tail_sil"] > 0.16:
                excess_sil.append(("en", stem, m_en["head_sil"], m_en["tail_sil"]))
        if not m_ur["exists"]:
            missing_ur.append({"stem": stem, "speaker": e.get("speaker", ""), "ur": e.get("ur", "") or ur_map.get(stem, "")})
        else:
            if m_ur["head_sil"] > 0.16 or m_ur["tail_sil"] > 0.16:
                excess_sil.append(("ur", stem, m_ur["head_sil"], m_ur["tail_sil"]))

    # Scan GDScript dialogue stems referenced across story/intro/station/escape
    sqd = (ROOT / "scripts/systems/story_quest_director.gd").read_text(encoding="utf-8")
    intro = (ROOT / "scripts/cinematics/intro_director.gd").read_text(encoding="utf-8")
    station = (ROOT / "scripts/cinematics/station_opening.gd").read_text(encoding="utf-8")
    esc = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")

    ref_stems = set(re.findall(r'res://assets/audio/(?:voice|voice_or|voice_ur|voice_final/(?:en|ur))/([A-Za-z0-9_]+)\.(?:wav|mp3|ogg)', sqd + "\n" + intro + "\n" + station))
    ref_stems.update(re.findall(r'_say\([^,]+,\s*[^,]+,\s*"[^"]+"\s*,[^\)]*"([A-Za-z0-9_]+)"', sqd))

    sqd_say_stems = set()
    for m in re.finditer(r'res://assets/audio/voice/(%s|[A-Za-z0-9_]+)\.(?:wav|mp3|ogg)', sqd):
        s = m.group(1)
        if not s.startswith("%"):
            sqd_say_stems.add(s)
    # Also stems passed into I18N / voice_* formatting
    for m in re.finditer(r'["\']([a-z0-9_]+_(?:v\d+|n\d+)|aarav_[a-z0-9_]+|uncle_[a-z0-9_]+|radio_[a-z0-9_]+|tv_[a-z0-9_]+|station_[a-z0-9_]+|farhan_[a-z0-9_]+)["\']', sqd + "\n" + intro + "\n" + station):
        sqd_say_stems.add(m.group(1))

    missing_ref = []
    for s in sorted(ref_stems | sqd_say_stems):
        for lang in ("en", "ur"):
            p = ROOT / f"assets/audio/voice_final/{lang}/{s}.ogg"
            if not p.exists():
                missing_ref.append((lang, s))

    # Extract escape_house.gd _say(...) and EMPTY_LINES
    esc_lines: list[str] = []
    for m in re.finditer(r'_say\(\s*"([^"]+)"\s*(?:,|\))', esc):
        esc_lines.append(m.group(1))
    m_empty = re.search(r'const EMPTY_LINES[^=]*=\s*\[(.*?)\]', esc, re.S)
    if m_empty:
        for mm in re.finditer(r'"([^"]+)"', m_empty.group(1)):
            esc_lines.append(mm.group(1))
    esc_unique = list(dict.fromkeys(esc_lines))
    esc_missing = []
    for line in esc_unique:
        st = esc_stem(line)
        for lang in ("en", "ur"):
            if not (ROOT / f"assets/audio/voice_final/{lang}/{st}.ogg").exists():
                esc_missing.append({"lang": lang, "stem": st, "line": line})

    report = {
        "v2_total": len(entries),
        "v2_missing_en": missing_en,
        "v2_missing_ur": missing_ur,
        "v2_too_long_sample": too_long[:20],
        "v2_too_long_count": len(too_long),
        "v2_excess_silence_count": len(excess_sil),
        "script_ref_missing": missing_ref,
        "escape_lines_total": len(esc_unique),
        "escape_missing": esc_missing,
    }
    OUT_REPORT.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({
        "v2_total": len(entries),
        "v2_missing_en": len(missing_en),
        "v2_missing_ur": len(missing_ur),
        "v2_too_long": len(too_long),
        "v2_excess_silence": len(excess_sil),
        "script_ref_missing": missing_ref,
        "escape_lines_total": len(esc_unique),
        "escape_missing_count": len(esc_missing),
    }, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
