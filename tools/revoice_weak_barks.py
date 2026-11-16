#!/usr/bin/env python3
"""Audit all 22 EN + 22 UR barks in data/chacha_barks.json, re-voice flat/weak/overlong takes
with Gemini TTS (Orus), and level/trim all 44 barks to -16 LUFS, <= -1.0 dBTP, <= 0.15s head/tail silence.
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import os
import re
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
STAGE = ROOT.parent / "TheUncle_Assets/voice_gemini_barks_p5"
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
SR = 44100
MODELS = ["gemini-2.5-flash-preview-tts", "gemini-2.5-pro-preview-tts"]


def get_keys() -> list[str]:
    found: list[str] = []
    for name in ["GEMINI_API_KEY"] + [f"GEMINI_API_KEY_{i}" for i in range(2, 10)]:
        v = os.environ.get(name, "").strip()
        if v and v not in found:
            found.append(v)
    if not found:
        raise RuntimeError("No GEMINI_API_KEY found in environment")
    return found


def bark_metrics(path: Path) -> dict:
    y, sr = sf.read(str(path), dtype="float32")
    if y.ndim > 1:
        y = np.mean(y, axis=1)
    dur = len(y) / float(sr)
    fr = int(0.04 * sr)
    rms_list = [float(np.sqrt(np.mean(y[i : i + fr] ** 2))) for i in range(0, max(1, len(y) - fr), fr)]
    db_list = [20.0 * np.log10(max(1e-6, r)) for r in rms_list]
    active = [d for d in db_list if d > -42.0]
    active_std = float(np.std(active)) if len(active) > 1 else 0.0
    nz = np.where(np.abs(y) > 0.008)[0]
    head_sil = float(nz[0]) / sr if len(nz) else dur
    tail_sil = float(len(y) - 1 - nz[-1]) / sr if len(nz) else dur
    return {"dur": dur, "active_std": active_std, "head_sil": head_sil, "tail_sil": tail_sil}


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


def save_voice_ogg(y: np.ndarray, sr: int, out_path: Path) -> None:
    y = trim_silence(y, sr, 0.08)
    tmp_wav = out_path.with_name(out_path.stem + ".__bv__.wav")
    sf.write(str(tmp_wav), np.clip(y, -0.99, 0.99), sr, subtype="PCM_16")
    res_m = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -20.0
    gain_db = max(-18.0, min(22.0, -16.0 - cur_lufs))
    lim_lin = 10.0 ** (-2.5 / 20.0)
    af = f"dcshift=shift=0,highpass=f=75,volume={gain_db:.2f}dB,alimiter=limit={lim_lin:.4f}:attack=2:release=40:level=disabled"
    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(tmp_wav), "-af", af, "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "4.0", str(out_path)],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def gemini_tts(text: str, lang: str, mood: str, keys: list[str]) -> bytes:
    who = (
        "Chachu Nadeem, a Pakistani man in his late forties. Heavy, warm, slow voice; a calm that feels wrong. "
        "Real breaths, subtle menace, natural expressive cadence."
    )
    lang_note = (
        "Speak natural Pakistani Urdu exactly as written in Urdu script, with authentic Pakistani pronunciation; do not add words or switch to Hindi."
        if lang == "ur"
        else "Speak English with a natural Pakistani accent, exact words only."
    )
    said = f"You are voice-acting a creepy hunting bark in a psychological horror game. {who} Delivery: {mood}. {lang_note}\n\nText:\n{text}"
    body = {
        "contents": [{"parts": [{"text": said}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": "Orus"}}},
        },
    }
    for model in MODELS:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
        for k in keys:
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
                        return raw
            except urllib.error.HTTPError as e:
                if e.code in (429, 503):
                    time.sleep(8)
                    continue
                raise
    raise RuntimeError("All Gemini TTS models/keys exhausted")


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
        elif j - i > 20:
            for k in range(i + 6, j - 6):
                keep[k] = False
        i = j
    chunks = [pcm[k * fr : (k + 1) * fr] for k in range(n) if keep[k]]
    if n * fr < len(pcm):
        chunks.append(pcm[n * fr :])
    return np.concatenate(chunks) if chunks else pcm


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--audit", action="store_true")
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--only", default="", help="Comma list like en/bark_see,en/bark_in_here")
    args = ap.parse_args()

    barks = json.load(open(ROOT / "data/chacha_barks.json", encoding="utf-8"))
    keys = [k for k in barks if not k.startswith("_")]

    # Weak/flat/weirdly padded barks flagged by spectral/dynamic inspection + manual review
    to_revoice = {
        ("en", "bark_there"),
        ("en", "bark_breathing"),
        ("en", "bark_see"),
        ("en", "bark_in_here"),
        ("en", "bark_laugh_1"),
        ("en", "bark_laugh_2"),
        ("ur", "bark_laugh_1"),
        ("ur", "bark_laugh_2"),
        ("ur", "bark_hear_2"),
        ("ur", "bark_house"),
        ("ur", "bark_in_here"),
    }

    for k in keys:
        for lang in ("en", "ur"):
            p = ROOT / f"assets/audio/voice_final/{lang}/barks/{k}.ogg"
            m = bark_metrics(p)
            flag = "REVOICE" if (lang, k) in to_revoice else ("TRIM" if m["head_sil"] > 0.15 or m["tail_sil"] > 0.15 else "OK")
            if m["active_std"] < 4.5 and (lang, k) not in to_revoice:
                flag = "LOW_STD"
            if args.audit:
                print(f"{lang} {k:16s} dur={m['dur']:5.2f}s std={m['active_std']:4.1f}dB sil=({m['head_sil']:.2f},{m['tail_sil']:.2f}) [{flag}]")

    if not args.apply:
        return

    api_keys = get_keys()
    STAGE.mkdir(parents=True, exist_ok=True)
    revoiced = 0
    only_set = {tuple(x.strip().split("/")) for x in args.only.split(",") if "/" in x}
    target_barks = sorted(only_set) if only_set else sorted(to_revoice)
    for lang, k in target_barks:
        entry = barks[k]
        mood = entry.get("mood", "cold, knowing and sinister, spoken softly")
        if only_set:
            mood += "; speak briskly and concisely with no trailing sighs"
        raw = gemini_tts(entry[lang], lang, mood, api_keys)
        pcm = tighten_pcm(np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0, 24000)
        # Keep tight laugh/bark <= 4.0s
        if k.startswith("bark_laugh") and len(pcm) > int(3.8 * 24000):
            pcm = pcm[: int(3.8 * 24000)]
        out_p = ROOT / f"assets/audio/voice_final/{lang}/barks/{k}.ogg"
        save_voice_ogg(pcm, 24000, out_p)
        m2 = bark_metrics(out_p)
        print(f"REVOICED {lang}/{k}: dur={m2['dur']:.2f}s std={m2['active_std']:.1f}dB")
        revoiced += 1
        time.sleep(3.0)

    # Normalize & silence-trim all remaining barks
    trimmed = 0
    if not only_set:
        for k in keys:
            for lang in ("en", "ur"):
                if (lang, k) in to_revoice:
                    continue
                p = ROOT / f"assets/audio/voice_final/{lang}/barks/{k}.ogg"
                y, sr = sf.read(str(p), dtype="float32")
                save_voice_ogg(y, sr, p)
                trimmed += 1

    print(f"Done: {revoiced} re-voiced via Gemini TTS (Orus), {trimmed} existing barks leveled/trimmed.")


if __name__ == "__main__":
    main()
