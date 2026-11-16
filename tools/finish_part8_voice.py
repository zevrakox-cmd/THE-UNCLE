#!/usr/bin/env python3
"""Part 8 Completer for THE UNCLE:
  1. Converts remaining 5 stealth `<stem>_whisper.ogg` variants directly from Noor's genuine Gemini `Achird`
     recordings via STFT spectral-envelope breath-whisper synthesis (exact actor timing/cadence, unvoiced breath).
  2. Generates the 19 missing English `EMPTY_LINES` container-search lines via Deepgram Aura-2 (`aura-2-orion-en`).
  3. Generates the 20 missing Pakistani Urdu `EMPTY_LINES` container-search lines via Gemini `gemini-3.1-flash-tts-preview`
     (`Achird`, alternating `GEMINI_API_KEY` / `GEMINI_API_KEY_2` at safe RPM pacing).
  4. Levels all files (`-16 LUFS` speech / `-20 LUFS` whisper, `<= -1.0 dBTP`, `<= 0.15s` head/tail silence),
     syncs `en` -> `en_dg`, logs provenance in ASSET_LICENSES.md / GAME_CREDITS.txt, and rebuilds lip-sync envelopes.
"""
from __future__ import annotations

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


def save_voice_ogg(y: np.ndarray, sr: int, out_path: Path, whisper: bool = False) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    y = trim_silence(y, sr, 0.08)
    tmp_wav = out_path.with_name(out_path.stem + ".__p8f__.wav")
    sf.write(str(tmp_wav), np.clip(y, -0.99, 0.99), sr, subtype="PCM_16")
    res_m = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -22.0
    target_lufs = -20.0 if whisper else -16.0
    gain_db = max(-20.0, min(24.0, target_lufs - cur_lufs))
    lim_lin = 10.0 ** (-2.6 / 20.0)
    tone = "highpass=f=240,lowpass=f=4800" if whisper else "highpass=f=75"
    af = f"dcshift=shift=0,{tone},volume={gain_db:.2f}dB,alimiter=limit={lim_lin:.4f}:attack=2:release=40:level=disabled"
    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(tmp_wav), "-af", af, "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "4.0", str(out_path)],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def make_spectral_whisper(src_path: Path) -> tuple[np.ndarray, int]:
    """Synthesize realistic breath-excited whisper matching the original speech formant envelope."""
    y, sr = sf.read(str(src_path), dtype="float32")
    if y.ndim > 1:
        y = np.mean(y, axis=1)
    n_fft = 1024
    hop = 256
    win = np.hanning(n_fft).astype(np.float32)
    rng = np.random.default_rng(42)
    # Mix soft unvoiced noise (88%) with faint pitched voice (12%) before formant shaping
    noise = rng.normal(0.0, 1.0, len(y)).astype(np.float32)
    out = np.zeros(len(y) + n_fft, dtype=np.float32)
    wsum = np.zeros(len(y) + n_fft, dtype=np.float32)
    y_pad = np.pad(y, (0, n_fft))
    n_pad = np.pad(noise, (0, n_fft))
    # High-shelf breathiness curve
    freqs = np.fft.rfftfreq(n_fft, 1.0 / sr)
    tilt = np.clip((freqs - 250.0) / 1400.0, 0.12, 1.35).astype(np.float32)

    for i in range(0, len(y), hop):
        frame = y_pad[i : i + n_fft] * win
        nf = n_pad[i : i + n_fft] * win
        F_sig = np.fft.rfft(frame)
        F_ns = np.fft.rfft(nf)
        mag = np.abs(F_sig)
        # Smooth spectral envelope (moving average across bins)
        env = np.convolve(mag, np.ones(9, dtype=np.float32) / 9.0, mode="same")
        F_ns_norm = F_ns / (np.mean(np.abs(F_ns)) + 1e-6)
        F_w = F_ns_norm * env * tilt * 0.86 + F_sig * 0.14
        synth_frame = np.fft.irfft(F_w, n=n_fft).astype(np.float32) * win
        out[i : i + n_fft] += synth_frame
        wsum[i : i + n_fft] += win ** 2

    out = out[: len(y)] / np.maximum(wsum[: len(y)], 1e-4)
    return out, sr


def deepgram_en_tts(text: str, key: str) -> tuple[np.ndarray, int]:
    url = "https://api.deepgram.com/v1/speak?model=aura-2-orion-en&encoding=linear16&sample_rate=24000&container=wav"
    req = urllib.request.Request(
        url,
        data=json.dumps({"text": text}).encode("utf-8"),
        headers={"Authorization": "Token " + key, "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        wav_bytes = r.read()
    w = wave.open(io.BytesIO(wav_bytes))
    raw = w.readframes(w.getnframes())
    pcm = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    return pcm, w.getframerate()


def tighten_ur(pcm: np.ndarray, sr: int = 24000) -> np.ndarray:
    fr = sr // 50
    n = len(pcm) // fr
    if n < 6:
        return pcm
    quiet = [float(np.sqrt(np.mean(pcm[i * fr : (i + 1) * fr] ** 2))) < 0.014 for i in range(n)]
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
            for k in range(i, max(i, j - 3)):
                keep[k] = False
        elif j == n:
            for k in range(min(j, i + 3), j):
                keep[k] = False
        elif j - i > 18:
            for k in range(i + 5, j - 5):
                keep[k] = False
        i = j
    chunks = [pcm[k * fr : (k + 1) * fr] for k in range(n) if keep[k]]
    if n * fr < len(pcm):
        chunks.append(pcm[n * fr :])
    return np.concatenate(chunks) if chunks else pcm


def gemini_ur_multi(text: str, keys: list[str], start_idx: int) -> tuple[np.ndarray, str] | tuple[None, None]:
    models = ["gemini-3.8-flash-lite-tts", "gemini-3.8-flash-tts", "gemini-3.1-flash-tts-preview"]
    ordered_keys = keys[start_idx % len(keys) :] + keys[: start_idx % len(keys)]
    said = f"Read aloud in natural Pakistani Urdu, brisk and hushed, zero sighs or extra words: {text}"
    body = {
        "contents": [{"parts": [{"text": said}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": "Achird"}}},
        },
    }
    for rnd in range(2):
        for model in models:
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
                            return tighten_ur(pcm, 24000), model
                except urllib.error.HTTPError as e:
                    if e.code in (429, 503, 404):
                        time.sleep(2)
                        continue
                    raise
        time.sleep(45)
    return None, None


def collect_escape_lines() -> list[str]:
    esc = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")
    lines: list[str] = []
    for m in re.finditer(r'_say\(\s*"([^"]+)"\s*(?:,|\))', esc):
        lines.append(m.group(1))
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


def append_license(rel: str, note: str) -> None:
    lic_p = ROOT / "docs/ASSET_LICENSES.md"
    cred_p = ROOT / "assets/licenses/GAME_CREDITS.txt"
    lt = lic_p.read_text(encoding="utf-8") if lic_p.exists() else ""
    ct = cred_p.read_text(encoding="utf-8") if cred_p.exists() else ""
    if rel not in lt:
        lic_p.write_text(lt.rstrip() + f"\n| `{rel}` | {note} |\n", encoding="utf-8")
    if rel not in ct:
        cred_p.write_text(ct.rstrip() + f"\n- {rel}: {note}\n", encoding="utf-8")


def main() -> None:
    # 1. Finish remaining stealth _whisper variants via STFT spectral whisper conversion
    whisper_stems = [
        ("ur", "aarav_uncle_room_empty"),
        ("en", "aarav_blood_trail"),
        ("ur", "aarav_blood_trail"),
        ("en", "esc_the_screen_went_black_hide_just_hide"),
        ("ur", "esc_the_screen_went_black_hide_just_hide"),
    ]
    for lang, stem in whisper_stems:
        out_p = ROOT / f"assets/audio/voice_final/{lang}/{stem}_whisper.ogg"
        if not out_p.exists():
            src_p = ROOT / f"assets/audio/voice_final/{lang}/{stem}.ogg"
            w_pcm, sr = make_spectral_whisper(src_p)
            save_voice_ogg(w_pcm, sr, out_p, whisper=True)
            if lang == "en":
                shutil.copy2(out_p, ROOT / f"assets/audio/voice_final/en_dg/{stem}_whisper.ogg")
            append_license(f"assets/audio/voice_final/{lang}/{stem}_whisper.ogg", "STFT breath-whisper variant of Noor Gemini TTS take")
            print(f"WHISPER {lang}/{stem}_whisper.ogg", flush=True)

    # 2. Ensure already-created Part 8 files are logged
    for p_rel in [
        "assets/audio/voice_final/ur/aarav_cellar_key_v3.ogg",
        "assets/audio/voice_final/ur/aarav_hungry_v3.ogg",
        "assets/audio/voice_final/en/aarav_wake_captive_v3_whisper.ogg",
        "assets/audio/voice_final/ur/aarav_wake_captive_v3_whisper.ogg",
        "assets/audio/voice_final/en/aarav_box_1_v3_whisper.ogg",
        "assets/audio/voice_final/ur/aarav_box_1_v3_whisper.ogg",
        "assets/audio/voice_final/en/aarav_uncle_room_empty_whisper.ogg",
    ]:
        if (ROOT / p_rel).exists():
            append_license(p_rel, "Gemini TTS (Achird)")

    # 3. Missing English & Urdu escape_house lines
    dg_key = os.environ.get("DEEPGRAM_API_KEY", "").strip()
    gem_keys = [os.environ.get(n, "").strip() for n in ("GEMINI_API_KEY", "GEMINI_API_KEY_2") if os.environ.get(n, "").strip()]
    ur_str = json.load(open(ROOT / "data/i18n_ur.json", encoding="utf-8")).get("strings", {})

    lines = collect_escape_lines()
    en_miss = [(esc_stem(l), l) for l in lines if not (ROOT / f"assets/audio/voice_final/en/{esc_stem(l)}.ogg").exists()]
    ur_miss = [(esc_stem(l), l) for l in lines if not (ROOT / f"assets/audio/voice_final/ur/{esc_stem(l)}.ogg").exists()]

    print(f"Generating {len(en_miss)} EN lines (Deepgram aura-2-orion-en) and {len(ur_miss)} UR lines (Gemini 3.1 Achird)...", flush=True)
    for st, line in en_miss:
        out_p = ROOT / f"assets/audio/voice_final/en/{st}.ogg"
        pcm, sr = deepgram_en_tts(line, dg_key)
        save_voice_ogg(pcm, sr, out_p, whisper=False)
        shutil.copy2(out_p, ROOT / f"assets/audio/voice_final/en_dg/{st}.ogg")
        append_license(f"assets/audio/voice_final/en/{st}.ogg", "Deepgram Aura-2 (aura-2-orion-en) container line")
        print(f"EN DG {st}.ogg", flush=True)
        time.sleep(0.25)

    for idx, (st, line) in enumerate(ur_miss):
        out_p = ROOT / f"assets/audio/voice_final/ur/{st}.ogg"
        txt_ur = ur_str.get(line, "")
        if not txt_ur:
            continue
        pcm, mdl = gemini_ur_multi(txt_ur, gem_keys, idx)
        if pcm is None:
            print(f"STOPPED on UR {st} (quota); remaining will wait for next quota window.", flush=True)
            break
        save_voice_ogg(pcm, 24000, out_p, whisper=False)
        append_license(f"assets/audio/voice_final/ur/{st}.ogg", f"Gemini TTS (Achird, {mdl}) Pakistani Urdu container line")
        print(f"UR GEM {st}.ogg [{mdl}] ({len(pcm)/24000:.2f}s)", flush=True)
        time.sleep(10.0)

    print("Part 8 voice generation pass done! Rebuilding lip-sync envelopes...", flush=True)
    subprocess.run(["python", str(ROOT / "tools/build_lip_sync.py")], check=True)


if __name__ == "__main__":
    main()
