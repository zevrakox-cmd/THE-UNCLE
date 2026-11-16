#!/usr/bin/env python3
"""Part 8 Voice & Dialogue Audit, Missing EN/UR & Whisper Generator for THE UNCLE.

1. Audits all 133 data/voice_v2_script.json entries and all escape_house.gd spoken strings
   (including EMPTY_LINES, LOCKED_LINE, CHAIN_LINES).
2. Generates missing UR lines (`aarav_cellar_key_v3`, `aarav_hungry_v3`, and any missing esc_*)
   plus stealth `<stem>_whisper.ogg` variants (EN + UR) via Gemini TTS (`Achird`).
3. Trims excess head/tail silence (> 0.15 s) and levels generated files to -16 LUFS, <= -1.0 dBTP, mono 44.1 kHz.
4. Syncs new EN takes to voice_final/en_dg/ and logs generated audio in ASSET_LICENSES.md / GAME_CREDITS.txt.
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import os
import re
import shutil
import subprocess
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
SR = 44100
MODELS = ["gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts", "gemini-2.5-pro-preview-tts"]


def get_keys() -> list[str]:
    found: list[str] = []
    for name in ["GEMINI_API_KEY"] + [f"GEMINI_API_KEY_{i}" for i in range(2, 10)]:
        v = os.environ.get(name, "").strip()
        if v and v not in found:
            found.append(v)
    if not found:
        raise RuntimeError("No GEMINI_API_KEY found")
    return found


def esc_stem(line: str) -> str:
    words = re.findall(r"[a-z0-9]+", line.lower())
    return "esc_" + "_".join(words[:7])


def trim_silence(y: np.ndarray, sr: int, pad_s: float = 0.08) -> np.ndarray:
    nz = np.where(np.abs(y) > 0.006)[0]
    if len(nz) == 0:
        return y
    pad = int(pad_s * sr)
    s = max(0, int(nz[0]) - pad)
    e = min(len(y), int(nz[-1]) + 1 + pad)
    seg = y[s:e].copy()
    fi = min(int(0.01 * sr), len(seg) // 6)
    fo = min(int(0.025 * sr), len(seg) // 4)
    if fi > 1:
        seg[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    if fo > 1:
        seg[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return seg


def tighten_pcm(pcm: np.ndarray, sr: int = 24000) -> np.ndarray:
    fr = sr // 50
    n = len(pcm) // fr
    if n < 6:
        return pcm
    quiet = [float(np.sqrt(np.mean(pcm[i * fr : (i + 1) * fr] ** 2))) < 0.012 for i in range(n)]
    keep = [True] * n
    i = 0
    while i < n:
        if not quiet[i]:
            i += 1
            continue
        j = i
        while j < n and quiet[j]:
            j += 1
        if i == 0:
            for k in range(i, max(i, j - 4)):
                keep[k] = False
        elif j == n:
            for k in range(min(j, i + 4), j):
                keep[k] = False
        elif j - i > 24:
            for k in range(i + 8, j - 8):
                keep[k] = False
        i = j
    chunks = [pcm[k * fr : (k + 1) * fr] for k in range(n) if keep[k]]
    if n * fr < len(pcm):
        chunks.append(pcm[n * fr :])
    return np.concatenate(chunks) if chunks else pcm


def save_voice_ogg(y: np.ndarray, sr: int, out_path: Path, whisper: bool = False) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    y = trim_silence(y, sr, 0.08)
    tmp_wav = out_path.with_name(out_path.stem + ".__p8__.wav")
    sf.write(str(tmp_wav), np.clip(y, -0.99, 0.99), sr, subtype="PCM_16")
    res_m = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -22.0
    # Whisper takes intentionally sit ~4 dB softer than room speech so sneaking feels intimate
    target_lufs = -20.0 if whisper else -16.0
    gain_db = max(-20.0, min(24.0, target_lufs - cur_lufs))
    lim_lin = 10.0 ** (-2.6 / 20.0)
    tone = "highpass=f=140,lowpass=f=4800" if whisper else "highpass=f=75"
    af = f"dcshift=shift=0,{tone},volume={gain_db:.2f}dB,alimiter=limit={lim_lin:.4f}:attack=2:release=40:level=disabled"
    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(tmp_wav), "-af", af, "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "4.0", str(out_path)],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


_KEY_CURSOR = 0

def gemini_tts(text: str, lang: str, direction: str, keys: list[str], voice: str = "Achird") -> tuple[np.ndarray, str]:
    global _KEY_CURSOR
    lang_note = (
        "Speak natural Pakistani Urdu exactly as written in Urdu script, with Pakistani pronunciation; do not add words or translate."
        if lang == "ur"
        else "Speak English with a natural Pakistani accent, exact words only."
    )
    ordered_keys = keys[_KEY_CURSOR % len(keys) :] + keys[: _KEY_CURSOR % len(keys)]
    _KEY_CURSOR += 1
    for rnd in range(3):
        for model in MODELS:
            if model.startswith("gemini-2.5"):
                said = (
                    f"You are voice-acting Noor, a tense 22-year-old Pakistani man in a horror game. "
                    f"Delivery: {direction}. {lang_note}\n\nText:\n{text}"
                )
            else:
                tongue = "natural Pakistani Urdu" if lang == "ur" else "English with a natural Pakistani accent"
                said = f"Say in {tongue}, as a tense young Pakistani man, {direction}. Speak only these words, then stop: {text}"
            body = {
                "contents": [{"parts": [{"text": said}]}],
                "generationConfig": {
                    "responseModalities": ["AUDIO"],
                    "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}},
                },
            }
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
            for k in ordered_keys:
                try:
                    req = urllib.request.Request(
                        url,
                        data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
                        headers={"x-goog-api-key": k, "Content-Type": "application/json"},
                        method="POST",
                    )
                    with urllib.request.urlopen(req, timeout=90) as r:
                        payload = json.loads(r.read().decode("utf-8"))
                    for part in payload.get("candidates", [{}])[0].get("content", {}).get("parts", []):
                        inl = part.get("inlineData") or part.get("inline_data") or {}
                        if inl.get("data"):
                            raw = base64.b64decode(inl["data"])
                            if raw[:4] == b"RIFF":
                                w = wave.open(io.BytesIO(raw))
                                raw = w.readframes(w.getnframes())
                            pcm = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
                            return tighten_pcm(pcm, 24000), model
                except urllib.error.HTTPError as e:
                    if e.code in (429, 503):
                        time.sleep(3)
                        continue
                    raise
        time.sleep(62)
    raise RuntimeError("Gemini TTS exhausted")


def collect_escape_lines() -> list[str]:
    esc = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")
    lines: list[str] = []
    for m in re.finditer(r'_say\(\s*"([^"]+)"\s*(?:,|\))', esc):
        lines.append(m.group(1))
    # Also scan LOCKED_LINE, CHAIN_LINES, EMPTY_LINES string literals
    for block_name in ("LOCKED_LINE", "CHAIN_LINES", "EMPTY_LINES"):
        m_blk = re.search(rf'const {block_name}[^=]*=\s*\{{(.*?)\}}', esc, re.S)
        if m_blk:
            for mm in re.finditer(r':\s*(?:\[([^\]]+)\]|"([^"]+)")', m_blk.group(1)):
                if mm.group(2):
                    lines.append(mm.group(2))
                elif mm.group(1):
                    for qm in re.finditer(r'"([^"]+)"', mm.group(1)):
                        lines.append(qm.group(1))
    return list(dict.fromkeys(lines))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--audit", action="store_true")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args()

    v2 = json.load(open(ROOT / "data/voice_v2_script.json", encoding="utf-8"))
    by_stem = {r["stem"]: r for r in v2.get("entries", []) if "stem" in r}
    ur_sub = json.load(open(ROOT / "data/i18n_ur.json", encoding="utf-8"))

    # 1. Check all escape_house lines
    esc_lines = collect_escape_lines()
    missing_esc = []
    for line in esc_lines:
        st = esc_stem(line)
        for lang in ("en", "ur"):
            if not (ROOT / f"assets/audio/voice_final/{lang}/{st}.ogg").exists():
                missing_esc.append((lang, st, line))

    # 2. Check all voice_v2 excess silence (> 0.16s) and missing UR (`aarav_cellar_key_v3`, `aarav_hungry_v3`)
    excess_sil: list[tuple[str, str, float, float]] = []
    for stem in by_stem:
        if stem.startswith("bark_"):
            continue
        for lang in ("en", "ur"):
            p = ROOT / f"assets/audio/voice_final/{lang}/{stem}.ogg"
            if p.exists():
                y, sr = sf.read(str(p), dtype="float32")
                if y.ndim > 1:
                    y = np.mean(y, axis=1)
                nz = np.where(np.abs(y) > 0.008)[0]
                hs = float(nz[0]) / sr if len(nz) else len(y) / sr
                ts = float(len(y) - 1 - nz[-1]) / sr if len(nz) else len(y) / sr
                if hs > 0.16 or ts > 0.16:
                    excess_sil.append((lang, stem, hs, ts))

    print(f"Escape lines: {len(esc_lines)} total | Missing EN/UR esc_*: {len(missing_esc)}")
    for item in missing_esc:
        print("  MISSING ESC:", item)
    print(f"Excess silence (>0.16s) in voice_v2: {excess_sil}")

    if not args.apply:
        return

    keys = get_keys()
    created_logs: list[tuple[str, str]] = []
    sub_ur_map = ur_sub.get("strings", {})
    dlg_ur_map = ur_sub.get("dialogue", {})

    # Trim the excess silence files cleanly first
    for lang, stem, _hs, _ts in excess_sil:
        p = ROOT / f"assets/audio/voice_final/{lang}/{stem}.ogg"
        y, sr = sf.read(str(p), dtype="float32")
        save_voice_ogg(y, sr, p, whisper=False)
        print(f"TRIMMED silence on {lang}/{stem}.ogg", flush=True)

    # Fix missing UR in voice_v2 (`aarav_cellar_key_v3`, `aarav_hungry_v3`)
    for stem in ("aarav_cellar_key_v3", "aarav_hungry_v3"):
        out_p = ROOT / f"assets/audio/voice_final/ur/{stem}.ogg"
        if not out_p.exists():
            txt_ur = by_stem[stem].get("ur") or dlg_ur_map.get(stem, "")
            pcm, mdl = gemini_tts(txt_ur, "ur", "low, uneasy, quiet realization in a cold house", keys)
            save_voice_ogg(pcm, 24000, out_p, whisper=False)
            created_logs.append((f"assets/audio/voice_final/ur/{stem}.ogg", f"Gemini TTS (Achird, {mdl}) Pakistani Urdu fill"))
            print(f"GENERATED ur/{stem}.ogg [{mdl}]", flush=True)
            time.sleep(10.0)

    # Stealth whisper variants (`<stem>_whisper.ogg`, EN + UR) for hiding/stealth moments
    whisper_targets = [
        ("aarav_wake_captive_v3", by_stem["aarav_wake_captive_v3"]["en"], dlg_ur_map["aarav_wake_captive_v3"]),
        ("aarav_box_1_v3", by_stem["aarav_box_1_v3"]["en"], dlg_ur_map["aarav_box_1_v3"]),
        ("aarav_uncle_room_empty", by_stem["aarav_uncle_room_empty"]["en"], dlg_ur_map["aarav_uncle_room_empty"]),
        ("aarav_blood_trail", by_stem["aarav_blood_trail"]["en"], dlg_ur_map["aarav_blood_trail"]),
        (
            "esc_the_screen_went_black_hide_just_hide",
            "The screen went black. Hide. Just hide until they come.",
            sub_ur_map.get("The screen went black. Hide. Just hide until they come.", "اسکرین کالی ہو گئی۔ چھپو۔ بس تب تک چھپو جب تک وہ آ نہ جائیں۔"),
        ),
    ]
    for stem, en_t, ur_t in whisper_targets:
        for lang, txt in (("en", en_t), ("ur", ur_t)):
            out_p = ROOT / f"assets/audio/voice_final/{lang}/{stem}_whisper.ogg"
            if out_p.exists():
                continue
            pcm, mdl = gemini_tts(txt, lang, "barely audible terrified breathy whisper while hiding inside a dark cupboard so the hunter does not hear", keys)
            save_voice_ogg(pcm, 24000, out_p, whisper=True)
            if lang == "en":
                shutil.copy2(out_p, ROOT / f"assets/audio/voice_final/en_dg/{stem}_whisper.ogg")
            created_logs.append((f"assets/audio/voice_final/{lang}/{stem}_whisper.ogg", f"Gemini TTS (Achird, {mdl}) stealth whisper variant ({lang})"))
            print(f"GENERATED WHISPER {lang}/{stem}_whisper.ogg [{mdl}]", flush=True)
            time.sleep(10.0)

    # Fix all remaining missing esc_* container search lines
    for lang, st, line in missing_esc:
        out_p = ROOT / f"assets/audio/voice_final/{lang}/{st}.ogg"
        if out_p.exists():
            continue
        text = line if lang == "en" else (sub_ur_map.get(line) or dlg_ur_map.get(st) or "")
        if not text:
            print(f"SKIP missing UR translation for {st}: {line}", flush=True)
            continue
        pcm, mdl = gemini_tts(text, lang, "tense, hushed urgency while searching a dark room", keys)
        save_voice_ogg(pcm, 24000, out_p, whisper=False)
        if lang == "en":
            shutil.copy2(out_p, ROOT / f"assets/audio/voice_final/en_dg/{st}.ogg")
        created_logs.append((f"assets/audio/voice_final/{lang}/{st}.ogg", f"Gemini TTS (Achird, {mdl}) escape line ({lang})"))
        print(f"GENERATED {lang}/{st}.ogg [{mdl}]", flush=True)
        time.sleep(10.0)

    if created_logs:
        lic_p = ROOT / "docs/ASSET_LICENSES.md"
        cred_p = ROOT / "assets/licenses/GAME_CREDITS.txt"
        lt = lic_p.read_text(encoding="utf-8") if lic_p.exists() else ""
        ct = cred_p.read_text(encoding="utf-8") if cred_p.exists() else ""
        nl = [f"| `{r}` | {d} |" for r, d in created_logs if r not in lt]
        nc = [f"- {r}: {d}" for r, d in created_logs if r not in ct]
        if nl:
            lic_p.write_text(lt.rstrip() + "\n" + "\n".join(nl) + "\n", encoding="utf-8")
        if nc:
            cred_p.write_text(ct.rstrip() + "\n" + "\n".join(nc) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
