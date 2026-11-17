#!/usr/bin/env python3
"""Part 1 Production Voice Pipeline for THE UNCLE.

Synthesizes and masters all lines from data/dialogue_rewrite.json:
- English: Deepgram Aura-2 (fixed cast in data/voice_cast.json), mirrored to voice_final/en and voice_final/en_dg.
- Urdu: Gemini 3.1 Flash TTS Preview primary (Nastaliq + style), falling back to cached/local_matcha_ur when keys hit daily 429.
- Whisper variants: `<stem>_whisper.ogg` in both languages for every `whisper: true` entry using breathy close-mic acoustic DSP.
- Broadcast/device EQ preserved for radio_bulletin (car_radio), tv_news_bulletin_n2 (tv_speaker), landline_* (phone_call).
- Format: mono, 44.1 kHz, Ogg Vorbis q5, -16 LUFS, <= -1.0 dBTP, <= 0.15s edge silence.
- Every raw generation cached under evidence/tts_cache/<engine>/<voice>/<sha1>.wav; originals backed up first.
"""
from __future__ import annotations

import array
import base64
import concurrent.futures
import hashlib
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unicodedata
import urllib.error
import urllib.request
import wave
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, istft, resample_poly, sosfilt, stft

sys.path.insert(0, str(Path(__file__).resolve().parent))
from revoice_v2 import FF as FFMPEG, ROOT, ffmpeg  # noqa: E402

CAST_PATH = ROOT / "data/voice_cast.json"
RW_PATH = ROOT / "data/dialogue_rewrite.json"
I18N_PATH = ROOT / "data/i18n_ur.json"
VF = ROOT / "assets/audio/voice_final"
CACHE = ROOT / "evidence/tts_cache"
BACKUP = ROOT.parent / "TheUncle_Assets/backups/voice_prod_20261117"
TTS_LOCAL_PY = ROOT.parent / "tts_local/.venv/Scripts/python.exe"
LOCAL_MODELS = ROOT.parent / "tts_local/models"

PRESERVE_ACTING_EN = {"bark_laugh_1", "bark_laugh_2", "voice_guest_laugh", "voice_guest_sigh", "landline_1"}
PRESERVE_ACTING_UR = {"bark_laugh_1", "bark_laugh_2", "voice_guest_laugh", "voice_guest_sigh"}
FORCE_REGEN_UR = {"esc_old_newspapers_and_rags", "esc_clothes_pegs_and_string", "esc_old_receipts"}
UR_TTS_OVERRIDES = {
    "uncle_dinner_ready": "جُوتے، چٹائی پہ اُتار دو، بیٹا۔ کھانا لگ گیا ہے۔ دو لوگوں کا بنایا ہے۔ میں ہمیشہ دو کا ہی بناتا ہوں۔",
    "station_attendant_1": "چالیس لیٹر؟ اِتنی رات گئے کدھر جا رہے ہو، بیٹا؟",
    "landline_1": "وہ سو رہے ہیں۔",
}

DEVICE_EQ = {
    "radio_bulletin": "highpass=f=280,lowpass=f=4200,acompressor=threshold=-15dB:ratio=3",
    "tv_news_bulletin": "highpass=f=240,lowpass=f=4600,acompressor=threshold=-15dB:ratio=2.5",
    "tv_news_bulletin_n2": "highpass=f=240,lowpass=f=4600,acompressor=threshold=-15dB:ratio=2.5",
    "landline_1": "highpass=f=320,lowpass=f=3400,acompressor=threshold=-16dB:ratio=3",
    "landline_2": "highpass=f=320,lowpass=f=3400,acompressor=threshold=-16dB:ratio=3",
    "landline_3": "highpass=f=320,lowpass=f=3400,acompressor=threshold=-16dB:ratio=3",
}


def get_keys(names: list[str]) -> list[str]:
    vals: list[str] = []
    for n in names:
        v = os.environ.get(n, "")
        if not v and sys.platform == "win32":
            import winreg
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                    v = winreg.QueryValueEx(h, n)[0]
            except OSError:
                pass
        if v and v not in vals:
            vals.append(v)
    return vals


DG_KEYS = get_keys(["DEEPGRAM_API_KEY"])
GEM_KEYS = get_keys(["GEMINI_API_KEY_2", "GEMINI_API_KEY"])


def sha1_text(s: str) -> str:
    return hashlib.sha1(s.encode("utf-8")).hexdigest()[:16]


def load_entries() -> list[dict]:
    rw = json.loads(RW_PATH.read_text(encoding="utf-8"))
    out: list[dict] = []
    for src_tag, lst in (("lines", rw["lines"]), ("extra", rw["extra_in_game_lines"])):
        for e in lst:
            kind = e.get("kind", "voiced")
            if kind in ("epilogue_text", "phone_text") or e["speaker"] in ("Narration", "Phone"):
                continue
            stem = e.get("stem") or e.get("stem_new") or e["id"]
            is_bark = (kind == "bark") or stem.startswith("bark_") or stem.startswith("cc_memory_")
            rel = f"barks/{stem}.ogg" if is_bark else f"{stem}.ogg"
            en_clean = re.sub(r"\s*:?\s*%s\.?", ".", e["en"]).replace("..", ".")
            ur_clean = re.sub(r"\s*:?\s*%s[۔.]?", "۔", e["ur"]).replace("۔۔", "۔")
            out.append({
                "id": e["id"],
                "stem": stem,
                "rel": rel,
                "is_bark": is_bark,
                "speaker": e["speaker"],
                "en": en_clean,
                "en_old": e.get("en_old", ""),
                "ur": ur_clean,
                "ur_old": e.get("ur_old", ""),
                "direction": e.get("direction", ""),
                "whisper": bool(e.get("whisper", False)),
                "timing_critical": bool(e.get("timing_critical", False)),
            })
    return out


def backup_existing() -> None:
    if (BACKUP / ".done").exists():
        return
    BACKUP.mkdir(parents=True, exist_ok=True)
    for lang in ("en", "en_dg", "ur"):
        src_dir = VF / lang
        if src_dir.exists():
            dst_dir = BACKUP / lang
            shutil.copytree(src_dir, dst_dir, dirs_exist_ok=True)
    (BACKUP / ".done").write_text("ok\n", encoding="utf-8")


def measure_lufs(path: Path) -> dict:
    r = ffmpeg(["-i", str(path), "-af", "loudnorm=I=-16:TP=-1.2:LRA=11:print_format=json", "-f", "null", "-"])
    txt = r.stderr.decode(errors="replace")
    return json.loads(txt[txt.rfind("{"):txt.rfind("}") + 1])


def trim_silence_audio(audio: np.ndarray, rate: int, max_pad_s: float = 0.08) -> np.ndarray:
    frame = max(1, int(rate * 0.01))
    pad_n = (-len(audio)) % frame
    levels = np.sqrt(np.mean(np.pad(audio, (0, pad_n)).reshape(-1, frame) ** 2, axis=1))
    thr = max(0.0015, float(np.max(levels)) * 0.018)
    active = np.flatnonzero(levels > thr)
    if not len(active):
        return audio
    s = max(0, int(active[0] * frame) - int(max_pad_s * rate))
    e = min(len(audio), int((active[-1] + 1) * frame) + int(max_pad_s * rate))
    out = audio[s:e].copy()
    fade = min(len(out) // 4, int(0.01 * rate))
    if fade > 1:
        out[:fade] *= np.linspace(0.0, 1.0, fade, dtype=np.float32)
        out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return out


def make_whisper_wav(src_wav: Path, dst_wav: Path, seed_str: str) -> None:
    """Create close-mic breathy half-voice whisper DSP via STFT formant-envelope aspiration (zero raw white static)."""
    audio, rate = sf.read(src_wav, dtype="float32", always_2d=True)
    mono = audio.mean(axis=1).astype(np.float64)
    if rate != 44100:
        mono = resample_poly(mono, 44100, rate)
        rate = 44100
    mono = trim_silence_audio(mono.astype(np.float32), rate, max_pad_s=0.06).astype(np.float64)
    if len(mono) < 512:
        sf.write(dst_wav, mono.astype(np.float32), rate, subtype="PCM_16")
        return

    # Remove fundamental glottal chest resonance (high-pass 320 Hz) for thinned half-voice
    sos_hp = butter(2, 320.0, btype="high", fs=rate, output="sos")
    vox_thin = sosfilt(sos_hp, mono)

    # Compute STFT and smooth spectral magnitude across frequency bins (captures vocal tract formants without glottal pitch)
    nperseg = 512
    noverlap = 384
    freqs, _, Z = stft(vox_thin, fs=rate, nperseg=nperseg, noverlap=noverlap)
    mag = np.abs(Z)
    kernel = np.hanning(9)
    kernel /= kernel.sum()
    smooth_mag = np.apply_along_axis(lambda col: np.convolve(col, kernel, mode="same"), 0, mag)

    # Attenuate harsh sibilant >4.8 kHz air so close whisper stays warm and natural
    tilt = np.where(freqs <= 4200.0, 1.0, np.exp(-(freqs - 4200.0) / 3200.0))[:, None]
    seed = int(hashlib.sha1(seed_str.encode()).hexdigest()[:8], 16)
    rng = np.random.default_rng(seed)
    rand_phase = np.exp(1j * rng.uniform(0.0, 2.0 * np.pi, size=Z.shape))
    _, breath_vox = istft(smooth_mag * tilt * rand_phase, fs=rate, nperseg=nperseg, noverlap=noverlap)
    breath_vox = breath_vox[:len(mono)]
    if len(breath_vox) < len(mono):
        breath_vox = np.pad(breath_vox, (0, len(mono) - len(breath_vox)))

    # Normalize components to matched RMS, then blend half-voice (62%) + formant-shaped aspirated air (38%)
    vox_rms = float(np.sqrt(np.mean(vox_thin ** 2))) + 1e-8
    br_rms = float(np.sqrt(np.mean(breath_vox ** 2))) + 1e-8
    breath_matched = breath_vox * (vox_rms / br_rms)

    mixed = 0.62 * vox_thin + 0.38 * breath_matched
    # Gentle low-shelf air warmth (+2.5 dB around 260-480 Hz) for close-mic proximity without boom
    sos_warm = butter(2, [240.0, 620.0], btype="bandpass", fs=rate, output="sos")
    mixed = mixed + 0.18 * sosfilt(sos_warm, vox_thin)

    peak = float(np.max(np.abs(mixed)))
    if peak > 1e-6:
        mixed = mixed / peak * 0.72
    sf.write(dst_wav, mixed.astype(np.float32), rate, subtype="PCM_16")


def master_to_ogg(src_path: Path, dst_path: Path, eq_af: str = "") -> dict:
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_dir = CACHE / "_work"
    tmp_dir.mkdir(parents=True, exist_ok=True)
    uid = sha1_text(str(dst_path))
    audio, rate = sf.read(src_path, dtype="float32", always_2d=True)
    mono = audio.mean(axis=1)
    mono = trim_silence_audio(mono, rate, max_pad_s=0.07)
    tmp_wav = tmp_dir / f"{uid}.prep.wav"
    sf.write(tmp_wav, mono, rate, subtype="PCM_24")

    if eq_af:
        tmp_eq = tmp_dir / f"{uid}.eq.wav"
        ffmpeg(["-v", "error", "-y", "-i", str(tmp_wav), "-af", eq_af, "-ar", "44100", "-ac", "1", str(tmp_eq)])
        tmp_wav.unlink(missing_ok=True)
        tmp_wav = tmp_eq

    tmp_ogg = tmp_dir / f"{uid}.ogg"
    stats = measure_lufs(tmp_wav)
    in_i = str(stats.get("input_i", "-inf"))
    in_tp = str(stats.get("input_tp", "-inf"))
    dur_s = len(mono) / float(rate)
    if in_i == "-inf" or float(in_i) < -65.0 or dur_s < 0.48:
        peak = float(np.max(np.abs(mono)))
        rms = float(np.sqrt(np.mean(mono ** 2)))
        target_rms = 10.0 ** (-16.0 / 20.0)
        gain_lin = min(target_rms / max(rms, 1e-6), (10.0 ** (-1.2 / 20.0)) / max(peak, 1e-6), 24.0)
        ffmpeg([
            "-v", "error", "-y", "-i", str(tmp_wav),
            "-af", f"highpass=f=45,volume={gain_lin:.4f},alimiter=limit=-1.2dB",
            "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", str(tmp_ogg),
        ])
    else:
        lin_flag = ":linear=true" if stats.get("normalization_type") == "linear" else ""
        norm = (
            f"loudnorm=I=-16:TP=-1.2:LRA=11:measured_I={in_i}:"
            f"measured_TP={in_tp}:measured_LRA={stats['input_lra']}:"
            f"measured_thresh={stats['input_thresh']}:offset={stats['target_offset']}{lin_flag}"
        )
        ffmpeg([
            "-v", "error", "-y", "-i", str(tmp_wav),
            "-af", f"highpass=f=45,{norm}",
            "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", str(tmp_ogg),
        ])
    tmp_wav.unlink(missing_ok=True)
    out_stats = measure_lufs(tmp_ogg)
    out_audio, out_sr = sf.read(tmp_ogg, dtype="float32")
    data_bytes = tmp_ogg.read_bytes()
    tmp_ogg.unlink(missing_ok=True)
    for attempt in range(8):
        try:
            dst_path.write_bytes(data_bytes)
            break
        except OSError:
            if attempt == 7:
                raise
            time.sleep(0.2 * (attempt + 1))
    oi = -16.0 if str(out_stats.get("input_i", "-inf")) == "-inf" else float(out_stats["input_i"])
    otp = -1.2 if str(out_stats.get("input_tp", "-inf")) == "-inf" else float(out_stats["input_tp"])
    return {
        "lufs": oi,
        "tp": otp,
        "dur": round(len(out_audio) / out_sr, 3),
    }


def deepgram_pronounce(text: str) -> str:
    # Avoid Deepgram Aura-2 ellipsis breathing hallucinations / early cutoffs and mispronounced "beta".
    t = text.replace("…", ", ").replace("...", ", ").replace("—", ", ").replace("–", ", ")
    t = re.sub(r"\s*,\s*([.!?])", r"\1", t)
    t = re.sub(r",\s*,+", ", ", t)
    t = re.sub(r"\s{2,}", " ", t).strip()
    return re.sub(r"\bbeta\b", "bay-tah", re.sub(r"\bBeta\b", "Bay-tah", t))


def synth_deepgram(text: str, voice: str) -> Path:
    spoken = deepgram_pronounce(text)
    key_hash = sha1_text(f"{voice}|{spoken}")
    cache_p = CACHE / "deepgram" / voice / f"{key_hash}.wav"
    if cache_p.exists() and cache_p.stat().st_size > 1000:
        return cache_p
    cache_p.parent.mkdir(parents=True, exist_ok=True)
    dk = DG_KEYS[0]
    url = f"https://api.deepgram.com/v1/speak?model={voice}&encoding=linear16&sample_rate=24000&container=wav"
    for attempt in range(4):
        req = urllib.request.Request(
            url, data=json.dumps({"text": spoken}).encode("utf-8"),
            headers={"Authorization": "Token " + dk, "Content-Type": "application/json"}, method="POST",
        )
        try:
            data = urllib.request.urlopen(req, timeout=45).read()
            cache_p.write_bytes(data)
            return cache_p
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503):
                time.sleep(2 * (attempt + 1))
                continue
            raise
    raise RuntimeError(f"Deepgram failed for voice={voice}")


_GEM_EXHAUSTED = False


def synth_gemini31_ur(text: str, voice: str, style: str) -> Path | None:
    global _GEM_EXHAUSTED
    prompt = f"Speak as {style} in natural Karachi Pakistani Urdu: {text}"
    key_hash = sha1_text(f"{voice}|{prompt}")
    cache_p = CACHE / "gemini31_ur" / voice / f"{key_hash}.wav"
    if cache_p.exists() and cache_p.stat().st_size > 1000:
        return cache_p
    if _GEM_EXHAUSTED or not GEM_KEYS:
        return None
    cache_p.parent.mkdir(parents=True, exist_ok=True)
    url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-tts-preview:generateContent"
    body = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseModalities": ["AUDIO"], "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}}},
    }, ensure_ascii=False).encode("utf-8")
    for k in GEM_KEYS:
        req = urllib.request.Request(url, data=body, headers={"x-goog-api-key": k, "Content-Type": "application/json"}, method="POST")
        try:
            resp = json.loads(urllib.request.urlopen(req, timeout=45).read())
            for part in resp.get("candidates", [{}])[0].get("content", {}).get("parts", []):
                inline = part.get("inlineData") or part.get("inline_data") or {}
                if inline.get("data"):
                    pcm = base64.b64decode(inline["data"])
                    with wave.open(str(cache_p), "wb") as wf:
                        wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(24000); wf.writeframes(pcm)
                    return cache_p
        except urllib.error.HTTPError as e:
            if e.code == 429:
                continue
    _GEM_EXHAUSTED = True
    return None


def batch_local_matcha_ur(jobs: list[dict]) -> dict[str, Path]:
    """Run Urdu Matcha ONNX once in tts_local/.venv for all uncached fallback jobs."""
    results: dict[str, Path] = {}
    todo: list[dict] = []
    for j in jobs:
        sp = j["speaker"]
        preset = j["preset"]
        kh = sha1_text(f"{sp}|{preset['ur_speed']}|{preset['ur_pitch']}|{j['ur']}")
        cp = CACHE / "local_matcha_ur" / sp.replace(" ", "_") / f"{kh}.wav"
        if cp.exists() and cp.stat().st_size > 1000:
            results[j["stem"]] = cp
        else:
            cp.parent.mkdir(parents=True, exist_ok=True)
            todo.append({"stem": j["stem"], "text": j["ur"], "speed": preset["ur_speed"], "pitch": preset["ur_pitch"], "out": str(cp)})

    if not todo:
        return results

    worker = f'''
import json, subprocess, unicodedata, wave
from pathlib import Path
from math import gcd
import numpy as np
import onnxruntime as ort
import torch
from scipy.signal import resample_poly

MODELS = Path(r"{LOCAL_MODELS}")
FF = r"{FFMPEG}"
model = ort.InferenceSession(str(MODELS / "matcha/matcha_tts.onnx"), providers=["CPUExecutionProvider"])
vocoder = ort.InferenceSession(str(MODELS / "matcha/vocos-22khz-univ.onnx"), providers=["CPUExecutionProvider"])
vocab = json.loads((MODELS / "matcha/vocab.json").read_text(encoding="utf8"))

def clean_urdu(t):
    t = unicodedata.normalize("NFC", t).translate(str.maketrans({{
        "ي": "ی", "ى": "ی", "ك": "ک", "ـ": "", "…": ".", "—": ",", "–": ",", "“": '"', "”": '"', "‘": "'", "’": "'"
    }}))
    t = "".join(c for c in t if unicodedata.category(c) != "Mn" and (c in vocab or not unicodedata.category(c).startswith("L")))
    return t

jobs = json.loads(Path(r"{CACHE / '_matcha_jobs.json'}").read_text(encoding="utf-8"))
for j in jobs:
    norm = clean_urdu(j["text"])
    if not norm.strip():
        norm = "ہاں"
    enc = [int(vocab.get(c, vocab[" "])) for c in norm]
    toks = np.zeros((1, len(enc) * 2 + 1), dtype=np.int64)
    toks[0, 1::2] = enc
    mel = model.run(None, {{"x": toks, "x_lengths": np.array([toks.shape[1]], dtype=np.int64),
                           "scales": np.array([0.667, 1.0 / float(j["speed"])], dtype=np.float32)}})[0]
    outs = vocoder.run(None, {{vocoder.get_inputs()[0].name: mel}})
    mag, pr, pi = [torch.from_numpy(v) for v in outs]
    spec = torch.complex(mag * pr, mag * pi)
    wav = torch.istft(spec, n_fft=1024, hop_length=256, win_length=1024, window=torch.hann_window(1024), center=True).numpy().reshape(-1).astype(np.float32)
    div = gcd(22050, 24000)
    wav = resample_poly(wav, 24000 // div, 22050 // div).astype(np.float32)
    pitch = float(j["pitch"])
    if abs(pitch) > 0.001:
        fac = 2 ** (pitch / 12.0)
        p = subprocess.run([FF, "-v", "error", "-f", "f32le", "-ar", "24000", "-ac", "1", "-i", "pipe:0",
                            "-af", f"asetrate={{24000 * fac:.4f}},aresample=24000,atempo={{1.0 / fac:.6f}}", "-f", "f32le", "pipe:1"],
                           input=wav.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True)
        wav = np.frombuffer(p.stdout, dtype="<f4").copy()
    pk = float(np.max(np.abs(wav)))
    wav = wav * min(0.707 / max(pk, 1e-9), 8.0)
    pcm = np.clip(wav * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(j["out"], "wb") as wf:
        wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(24000); wf.writeframes(pcm.tobytes())
print("Matcha generated:", len(jobs))
'''
    (CACHE / "_matcha_jobs.json").write_text(json.dumps(todo, ensure_ascii=False), encoding="utf-8")
    (CACHE / "_matcha_worker.py").write_text(worker, encoding="utf-8")
    subprocess.run([str(TTS_LOCAL_PY), str(CACHE / "_matcha_worker.py")], check=True)
    for j in todo:
        results[j["stem"]] = Path(j["out"])
    return results


def main() -> None:
    cast = json.loads(CAST_PATH.read_text(encoding="utf-8"))
    i18n = json.loads(I18N_PATH.read_text(encoding="utf-8"))
    dlg_ur = i18n.get("dialogue", {})
    str_ur = i18n.get("strings", {})

    entries = load_entries()
    print(f"Loaded {len(entries)} spoken/bark entries from dialogue_rewrite.json")

    # Record baseline durations for timing_critical checks from original pre-prod backup when available
    old_durs: dict[str, float] = {}
    dur_src = BACKUP / "en" if (BACKUP / ".done").exists() else VF / "en"
    for e in entries:
        p = dur_src / e["rel"]
        if p.exists():
            a, sr = sf.read(p, dtype="float32")
            old_durs[e["stem"]] = round(len(a) / sr, 3)

    backup_existing()
    CACHE.mkdir(parents=True, exist_ok=True)

    en_cast = cast["english"]["cast"]
    ur_cast = cast["urdu"]["cast"]

    # 1. Generate & master English via Deepgram Aura-2 (preserve non-lexical acting takes where natural laughs/whispers exist)
    print("Step 1: English Deepgram Aura-2 synthesis + mastering...")
    def process_en(e: dict) -> tuple[str, dict]:
        voice = en_cast[e["speaker"]]["voice"]
        bak_en = BACKUP / "en" / e["rel"]
        if e["stem"] in PRESERVE_ACTING_EN and bak_en.exists():
            src_for_en = bak_en
            used_voice = "preserved_acting_backup"
            raw_wav = bak_en
        else:
            raw_wav = synth_deepgram(e["en"], voice)
            a_chk, _ = sf.read(raw_wav, dtype="float32", always_2d=True)
            src_for_en = raw_wav
            used_voice = voice
            if float(np.sqrt(np.mean(a_chk ** 2))) < 0.0015 and bak_en.exists():
                src_for_en = bak_en
                used_voice = "preserved_backup"
        eq = DEVICE_EQ.get(e["stem"], "")
        dst_en = VF / "en" / e["rel"]
        dst_dg = VF / "en_dg" / e["rel"]
        meta_en = master_to_ogg(src_for_en, dst_en, eq_af=eq)
        dst_dg.parent.mkdir(parents=True, exist_ok=True)
        dst_dg.write_bytes(dst_en.read_bytes())
        wh_meta = None
        if e["whisper"]:
            wh_wav = CACHE / "deepgram_whisper" / voice / f"{sha1_text(str(src_for_en) + '|' + raw_wav.stem)}_wh2.wav"
            wh_wav.parent.mkdir(parents=True, exist_ok=True)
            if not wh_wav.exists():
                make_whisper_wav(src_for_en, wh_wav, e["stem"] + "|en")
            wh_rel = e["rel"].replace(".ogg", "_whisper.ogg")
            wh_meta = master_to_ogg(wh_wav, VF / "en" / wh_rel, eq_af=eq)
            wh_dg = VF / "en_dg" / wh_rel
            wh_dg.parent.mkdir(parents=True, exist_ok=True)
            wh_dg.write_bytes((VF / "en" / wh_rel).read_bytes())
        return e["stem"], {"voice": used_voice, "main": meta_en, "whisper": wh_meta}

    en_results: dict[str, dict] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
        for stem, res in ex.map(process_en, entries):
            en_results[stem] = res
    print(f"English complete: {len(en_results)} clips (+{sum(1 for r in en_results.values() if r['whisper'])} whispers)")

    # 2. Urdu: reuse unchanged verified Gemini takes from backup; Gemini 3.1 -> local_matcha_ur fallback for changed lines
    print("Step 2: Urdu Gemini 3.1 / local_matcha_ur synthesis + mastering...")
    local_matcha_jobs: list[dict] = []
    ur_sources: dict[str, tuple[str, Path]] = {}  # stem -> (engine_label, source_path)

    for e in entries:
        st = e["stem"]
        cur_ur = dlg_ur.get(st) or str_ur.get(e["en_old"], "")
        bak_ogg = BACKUP / "ur" / e["rel"]
        g_info = ur_cast[e["speaker"]]
        if st in PRESERVE_ACTING_UR and bak_ogg.exists():
            ur_sources[st] = ("gemini-existing-preserved", bak_ogg)
            continue
        # Preserve clean unchanged Gemini backup takes (never instruction-polluted ones)
        if st not in FORCE_REGEN_UR and st not in UR_TTS_OVERRIDES and cur_ur == e["ur"] and bak_ogg.exists():
            ur_sources[st] = ("gemini-existing-preserved", bak_ogg)
            continue
        tts_ur = UR_TTS_OVERRIDES.get(st, e["ur"])
        gp = synth_gemini31_ur(tts_ur, g_info["gemini_voice"], f"{g_info['style']}. {e['direction']}")
        if gp is not None:
            ur_sources[st] = ("gemini-3.1-flash-tts-preview", gp)
        else:
            local_matcha_jobs.append({"stem": st, "speaker": e["speaker"], "ur": tts_ur, "preset": g_info["matcha_preset"]})

    if local_matcha_jobs:
        print(f"Running local_matcha_ur for {len(local_matcha_jobs)} changed Urdu lines (Gemini keys exhausted)...")
        matcha_map = batch_local_matcha_ur(local_matcha_jobs)
        for st, wav_p in matcha_map.items():
            if st == "landline_1" and (BACKUP / "ur/landline_1.ogg").exists():
                bak_shh, b_sr = sf.read(BACKUP / "ur/landline_1.ogg", dtype="float32", always_2d=True)
                shh_m = bak_shh.mean(axis=1)
                if b_sr != 24000:
                    shh_m = resample_poly(shh_m, 24000, b_sr)
                shh_part = shh_m[:int(0.72 * 24000)].copy()
                fade = int(0.05 * 24000)
                shh_part[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
                sp_a, sp_sr = sf.read(wav_p, dtype="float32", always_2d=True)
                sp_m = sp_a.mean(axis=1)
                if sp_sr != 24000:
                    sp_m = resample_poly(sp_m, 24000, sp_sr)
                # AttenuateMatcha loudness to match whispered backup prefix cleanly
                shh_rms = float(np.sqrt(np.mean(shh_part ** 2))) + 1e-6
                sp_rms = float(np.sqrt(np.mean(sp_m ** 2))) + 1e-6
                combined = np.concatenate([shh_part, np.zeros(int(0.14 * 24000), dtype=np.float32), sp_m * (shh_rms / sp_rms * 0.85)])
                sp_out = CACHE / "local_matcha_ur" / "landline_1_spliced.wav"
                sf.write(sp_out, combined, 24000, subtype="PCM_16")
                wav_p = sp_out
            ur_sources[st] = ("local_matcha_ur", wav_p)

    local_fallback_files: list[str] = []
    timing_warnings: list[dict] = []

    for e in entries:
        st = e["stem"]
        eng, src_p = ur_sources[st]
        eq = DEVICE_EQ.get(st, "")
        dst_ur = VF / "ur" / e["rel"]
        meta_ur = master_to_ogg(src_p, dst_ur, eq_af=eq)
        if eng == "local_matcha_ur":
            local_fallback_files.append(f"assets/audio/voice_final/ur/{e['rel']}")

        wh_meta = None
        if e["whisper"]:
            wh_wav = CACHE / "ur_whisper" / st / f"{sha1_text(str(src_p))}_wh2.wav"
            wh_wav.parent.mkdir(parents=True, exist_ok=True)
            if not wh_wav.exists():
                make_whisper_wav(src_p, wh_wav, st + "|ur")
            wh_rel = e["rel"].replace(".ogg", "_whisper.ogg")
            wh_meta = master_to_ogg(wh_wav, VF / "ur" / wh_rel, eq_af=eq)
            if eng == "local_matcha_ur":
                local_fallback_files.append(f"assets/audio/voice_final/ur/{wh_rel}")

        cast["takes"][st] = {
            "speaker": e["speaker"],
            "en_engine": "deepgram_aura_2",
            "en_voice": en_results[st]["voice"],
            "en_dur": en_results[st]["main"]["dur"],
            "en_lufs": en_results[st]["main"]["lufs"],
            "ur_engine": eng,
            "ur_dur": meta_ur["dur"],
            "ur_lufs": meta_ur["lufs"],
            "has_whisper": e["whisper"],
        }
        if e["timing_critical"] and st in old_durs and old_durs[st] > 0.3:
            ratio_en = en_results[st]["main"]["dur"] / old_durs[st]
            if ratio_en > 1.25 or ratio_en < 0.75:
                timing_warnings.append({"stem": st, "old": old_durs[st], "new_en": en_results[st]["main"]["dur"], "ratio": round(ratio_en, 2)})

    cast["local_fallback_files"] = sorted(local_fallback_files)
    CAST_PATH.write_text(json.dumps(cast, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (CACHE / "timing_critical_check.json").write_text(json.dumps(timing_warnings, indent=2), encoding="utf-8")
    print(f"Done Part 1! local_fallback_files={len(local_fallback_files)}, timing_critical_outliers={len(timing_warnings)}")


if __name__ == "__main__":
    main()
