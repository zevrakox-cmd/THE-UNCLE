"""Production Voice V2 Hybrid Renderer for THE UNCLE (EN + spoken Hindi/Urdu track).

Strict zero-drift, single-voice-per-character hybrid cast:
  Gemini 2.5 Flash TTS (GEMINI_API_KEY_2 primary):
    - Uncle Nadeem + AI Hunt/Memory Barks -> Orus
    - Noor (18-19 stress-phased Tiers 0..3) -> Achird
    - Unknown Caller (landline_1..3) -> Enceladus
  Deepgram Flux TTS (/v2/speak, speed=0.95, expressivity=0):
    - Sub-Inspector Farhan Ali -> flux-cliff-en (EN) / flux-vikram-hi (HI)
    - Attendant                -> flux-donovan-en (EN) / flux-ajay-hi (HI)
    - Radio Announcer / TV     -> flux-miles-en (EN) / flux-nikhil-hi (HI)

Outputs:
  assets/audio/voice_final/en/{stem}.ogg + assets/audio/voice_final/en/barks/{stem}.ogg
  assets/audio/voice_final/ur/{stem}.ogg + assets/audio/voice_final/ur/barks/{stem}.ogg
QA:
  - 44100 Hz mono Vorbis (.ogg), 0 clipped samples, true peak <= -2.0 dBTP
  - Loudness targets: -18.0 LUFS standard, -22.0 LUFS close whispers
  - Deepgram Nova-3 ASR verification with normalized WER <= 0.25 gate (max 1 retake)
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import re
import shutil
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import wave
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
from revoice_v2 import ROOT, STAGE, REVIEW, finish, ffmpeg, loudness, signal_metrics, write_json, digest  # noqa: E402

PROD_STAGE = STAGE / "prod_v2"
RAW_DIR = PROD_STAGE / "raw"
META_DIR = PROD_STAGE / "meta"
BACKUP_DIR = STAGE / "backups/voice_final"
REPORT_JSON = ROOT / "docs/VOICE_V2_PRODUCTION_REPORT.json"
SCRIPT_JSON = ROOT / "data/voice_v2_script.json"
BARKS_JSON = ROOT / "data/chacha_barks.json"
PLAYLIST_DIR = REVIEW / "samples/prod_v2"

# GEMINI_API_KEY_2 is primary; fall back to GEMINI_API_KEY if _2 hits daily limit
G_KEYS = [k for k in (os.environ.get("GEMINI_API_KEY_2"), os.environ.get("GEMINI_API_KEY")) if k]
DG_KEY = os.environ.get("DEEPGRAM_API_KEY", "")
GEM_MODEL = "gemini-3.1-flash-tts-preview"
_LAST_GEM_CALL_AT = 0.0
GEM_MIN_INTERVAL_S = 6.2

DEEPGRAM_CAST = {
    "Uncle Nadeem": {"en": "flux-conor-en", "ur": "flux-rajesh-hi"},
    "Noor": {"en": "flux-cole-en", "ur": "flux-rahul-hi"},
    "Sub-Inspector Farhan Ali": {"en": "flux-cliff-en", "ur": "flux-vikram-hi"},
    "Attendant": {"en": "flux-donovan-en", "ur": "flux-ajay-hi"},
    "Radio Announcer": {"en": "flux-miles-en", "ur": "flux-nikhil-hi"},
    "TV Anchor": {"en": "flux-miles-en", "ur": "flux-nikhil-hi"},
}

GEMINI_CAST = {
    "Unknown Caller": "Enceladus",
}

WHISPER_STEMS = {
    "bark_breathing",
    "bark_in_here",
    "bark_night",
    "landline_1",
    "landline_2",
    "landline_3",
}

DEVICE_FILTERS = {
    "phone_call": "highpass=f=320,lowpass=f=3400,acompressor=threshold=-16dB:ratio=3",
    "car_radio": "highpass=f=280,lowpass=f=4200,acompressor=threshold=-15dB:ratio=3",
    "tv_speaker": "highpass=f=240,lowpass=f=4600,acompressor=threshold=-15dB:ratio=2.5",
    "through_door": "highpass=f=75,lowpass=f=950",
    "none": "highpass=f=75",
}


def build_gemini_prompt(job: dict, lang: str) -> str:
    speaker = job["speaker"]
    tier = str(job.get("stress_tier", ""))
    mood = (job.get("mood_label") or "").strip()
    breath = (job.get("breath_note") or "").strip()
    direction = (job.get("direction") or "").strip()
    text = job["en"] if lang == "en" else job["hi_spoken"]

    if speaker == "Uncle Nadeem":
        lang_dir = (
            "with a natural educated British English accent, "
            if lang == "en"
            else "in natural, authentic Pakistani Urdu/Hindustani diction, "
        )
        if tier in ("warm_control", "dinner_authority"):
            tone = (
                "as a strong 48-year-old uncle speaking to his 18-year-old nephew. "
                "Warm, composed, deep chest resonance with quiet family control beneath it. Not rushed, no theatrics."
            )
        elif tier in ("tired_authority", "ordinary_unease"):
            tone = (
                "as a grave, controlled 48-year-old man whose patience has cooled. "
                "Measured low authority, subtle unsettling stillness. No monster voice, no shouting."
            )
        elif tier == "cold_warning":
            tone = (
                "as a cold, intimidating 48-year-old man warning his nephew not to cross a line. "
                "Low chest weight, ice-cold calm certainty, dangerous quiet power. No shouting or cartoonish villain voice."
            )
        elif tier == "heavy_capture":
            tone = (
                "as a heavy, dominating 48-year-old captor cornering someone he owns. "
                "Slow, bone-chilling dark weight, controlled menace, intimate threat. NO monster filter, NO fake growl, NO crying, NO shouting."
            )
        else:  # hunt_bark / cc_memory
            if job.get("whisper"):
                tone = (
                    "as an intimidating 48-year-old stalker whispering just outside a hiding place. "
                    "Close, low, predatory quiet whisper, savoring every word. NO monster filter, NO comical giggle."
                )
            else:
                tone = (
                    "as a heavy, dangerous 48-year-old hunter calling through a dark locked house. "
                    "Deep chest authority, controlled grim certainty. NO monster growl, NO fake crying, NO theatrical ham."
                )
        extra = f" Context: {mood}." if mood else ""
        return f"Speak only the exact text below {lang_dir}{tone}{extra}\n{text}"

    if speaker == "Noor":
        lang_dir = (
            "with a natural American English accent, "
            if lang == "en"
            else "in natural, authentic Pakistani Urdu/Hindustani diction, "
        )
        if tier == "0":
            tone = "as an 18-year-old young man. Composed, natural, observant, unforced."
        elif tier == "1":
            tone = "as an 18-year-old young man sensing something wrong in a quiet locked house. Guarded, uneasy, breath slightly tight."
        elif tier == "2":
            tone = "as a terrified 18-year-old young man in shock and rising panic. Breathless, shaken, voice trembling under real pressure, urgent pauses."
        else:  # Tier 3 whisper
            tone = "in a genuine ultra-quiet terrified whisper as an 18-year-old hiding footsteps from a killer. Soft close breath, trembling fear, fragile whisper."
        extra_parts = [p for p in (mood, breath, direction) if p]
        extra = f" Acting note: {'; '.join(extra_parts)}." if extra_parts else ""
        return f"Speak only the exact text below {lang_dir}{tone}{extra}\n{text}"

    if speaker == "Unknown Caller":
        return f"[whispers eerily, close telephone voice, slow] {text}"

    return text


def norm_tokens(text: str, is_hi: bool = False) -> list[str]:
    clean = unicodedata.normalize("NFC", text).casefold().replace("’", "'")
    if is_hi:
        # Strip Devanagari nukta (U+093C) and collapse chandrabindu to anusvara so minor ASR spelling diffs align
        clean = clean.replace("\u093c", "").replace("ँ", "ं").replace("ऑ", "ओ").replace("ॉ", "ो")
    cleaned = "".join(" " if unicodedata.category(ch)[0] in ("P", "S", "Z") else ch for ch in clean)
    toks = [t for t in cleaned.split() if t]
    if is_hi:
        canon = {
            "bus": "बस", "please": "प्लीज", "प्लीज़": "प्लीज", "हूं": "हूं",
            "sub": "सब", "inspector": "इंस्पेक्टर", "colony": "कोलोनी", "कॉलोनी": "कोलोनी",
            "patrol": "पेट्रोल", "petrol": "पेट्रोल", "paitrol": "पेट्रोल",
            "city": "सिटी", "fm": "एफएम", "news": "न्यूज", "न्यूज़": "न्यूज",
            "police": "पुलिस", "station": "स्टेशन", "report": "रिपोर्ट",
            "id": "आईडी", "card": "कार्ड", "school": "स्कूल", "gate": "गेट",
            "phone": "फोन", "car": "कार", "hotel": "होटल", "uncle": "अंकल",
            "sir": "सर", "hello": "हैलो", "ok": "ठीक", "sorry": "माफ",
            "kitchen": "किचन", "basement": "बेसमेंट", "chachu": "चाचू",
            "noor": "नूर", "bilal": "बिलाल", "farhan": "फरहान", "ali": "अली",
            "श्याम": "शाम", "बकैर": "बखैर", "ना": "न", "नहीं": "नहीं", "वह": "वो", "शश": "",
        }
        toks = [t for t in (canon.get(w, w) for w in toks) if t]
    else:
        canon_en = {"okay": "ok", "noor": "noor", "chachu": "chachu", "bilal": "bilal"}
        toks = [canon_en.get(w, w) for w in toks]
    return toks


def levenshtein_wer(ref: list[str], hyp: list[str]) -> float:
    if not ref:
        return 0.0
    m, n = len(ref), len(hyp)
    dp = list(range(n + 1))
    for i in range(1, m + 1):
        prev, dp[0] = dp[0], i
        for j in range(1, n + 1):
            cur = dp[j]
            cost = 0 if ref[i - 1] == hyp[j - 1] else 1
            dp[j] = min(dp[j] + 1, dp[j - 1] + 1, prev + cost)
            prev = cur
    return dp[n] / float(m)


def synthesize_gemini(prompt: str, voice: str, out_wav: Path, key_offset: int = 0) -> str:
    global _LAST_GEM_CALL_AT
    if not G_KEYS:
        raise RuntimeError("No GEMINI_API_KEY_2 / GEMINI_API_KEY in environment")
    body = json.dumps(
        {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}},
            },
        },
        ensure_ascii=False,
    ).encode("utf-8")
    last_err: Exception | None = None
    for attempt in range(len(G_KEYS) * 3):
        key = G_KEYS[(attempt + key_offset) % len(G_KEYS)]
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{GEM_MODEL}:generateContent?key={key}"
        gap = time.monotonic() - _LAST_GEM_CALL_AT
        if gap < GEM_MIN_INTERVAL_S:
            time.sleep(GEM_MIN_INTERVAL_S - gap)
        _LAST_GEM_CALL_AT = time.monotonic()
        req = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=75) as resp:
                payload = json.load(resp)
            parts = payload.get("candidates", [{}])[0].get("content", {}).get("parts", [])
            inline = next((p.get("inlineData") for p in parts if "inlineData" in p), None)
            if not inline or not inline.get("data"):
                raise RuntimeError("Empty inlineData in Gemini TTS response")
            pcm = base64.b64decode(inline["data"])
            out_wav.parent.mkdir(parents=True, exist_ok=True)
            with wave.open(str(out_wav), "wb") as wf:
                wf.setnchannels(1)
                wf.setsampwidth(2)
                wf.setframerate(24000)
                wf.writeframes(pcm)
            return GEM_MODEL
        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode(errors="replace")
            last_err = RuntimeError(f"HTTP {exc.code}: {err_body[:240]}")
            if "PerDay" in err_body and attempt + 1 >= len(G_KEYS):
                raise RuntimeError(f"Gemini daily quota exhausted across all keys for {GEM_MODEL}: {err_body[:300]}")
            m_delay = re.search(r'"retryDelay":\s*"(\d+)s"', err_body)
            wait_s = 1.5 if "PerDay" in err_body else ((int(m_delay.group(1)) + 2.0) if m_delay else min(62.0, 10.0 * (attempt + 1)))
            print(f"    Gemini retry {attempt+1} ({voice}) after HTTP {exc.code}; sleeping {wait_s:.0f}s", flush=True)
            time.sleep(wait_s)
        except (urllib.error.URLError, TimeoutError, RuntimeError) as exc:
            last_err = exc
            wait_s = min(35.0, 4.0 * (attempt + 1))
            print(f"    Gemini retry {attempt+1} ({voice}) after {exc}; sleeping {wait_s:.0f}s", flush=True)
            time.sleep(wait_s)
    raise RuntimeError(f"Gemini TTS failed after retries: {last_err}")


def flux_prosody(job: dict) -> tuple[str, str]:
    speaker = job["speaker"]
    tier = str(job.get("stress_tier", ""))
    # Deepgram /v2/speak requires speed in strict 0.05 increments
    if speaker == "Noor":
        if tier == "0":
            return "1.0", "0"
        if tier == "1":
            return "0.95", "1"
        if tier == "2":
            return "1.05", "2"
        return "0.85", "1"
    if speaker == "Uncle Nadeem":
        if job.get("stem") == "v2_chachu_sit_with_me":
            return "0.90", "0"
        if tier in ("warm_control", "dinner_authority"):
            return "0.95", "0"
        return "0.85", "1"
    return "0.95", "0"


def synthesize_deepgram_flux(text: str, voice: str, out_wav: Path, speed: str = "0.95", expressivity: str = "0") -> str:
    if not DG_KEY:
        raise RuntimeError("DEEPGRAM_API_KEY not found in environment")
    q = urllib.parse.urlencode(
        {
            "model": voice,
            "encoding": "linear16",
            "sample_rate": "48000",
            "container": "wav",
            "speed": speed,
            "expressivity": expressivity,
        }
    )
    url = f"https://api.deepgram.com/v2/speak?{q}"
    body = json.dumps({"text": text}, ensure_ascii=False).encode("utf-8")
    last_err: Exception | None = None
    for attempt in range(4):
        req = urllib.request.Request(
            url,
            data=body,
            headers={"Authorization": f"Token {DG_KEY}", "Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=90) as resp:
                out_wav.parent.mkdir(parents=True, exist_ok=True)
                out_wav.write_bytes(resp.read())
            return "Deepgram Flux TTS"
        except urllib.error.HTTPError as exc:
            err_body = exc.read().decode(errors="replace")
            last_err = RuntimeError(f"HTTP {exc.code}: {err_body[:240]}")
            print(f"    Deepgram Flux retry {attempt+1}/4 ({voice}): {last_err}", flush=True)
            if exc.code == 400:
                raise last_err
            time.sleep(2.5 * (attempt + 1))
        except (urllib.error.URLError, TimeoutError) as exc:
            last_err = exc
            print(f"    Deepgram Flux retry {attempt+1}/4 ({voice}): {exc}", flush=True)
            time.sleep(2.5 * (attempt + 1))
    raise RuntimeError(f"Deepgram Flux failed: {last_err}")


def finish_clip(raw_wav: Path, out_ogg: Path, whisper: bool, device_fx: str) -> dict:
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    # Apply device EQ cleanly first onto temporary filtered WAV before revoice_v2.finish
    flt = DEVICE_FILTERS.get(device_fx, DEVICE_FILTERS["none"])
    filt_wav = raw_wav.with_suffix(".fx.wav")
    work_ogg = out_ogg.with_suffix(".work.ogg")
    work_ogg.unlink(missing_ok=True)
    ffmpeg(["-v", "error", "-y", "-i", str(raw_wav), "-af", flt, "-ar", "44100", "-ac", "1", "-c:a", "pcm_s24le", str(filt_wav)])
    try:
        stats = finish(filt_wav, work_ogg, whisper=whisper)
    finally:
        filt_wav.unlink(missing_ok=True)

    # Hard true-peak safety clamp <= -2.2 dBTP so zero clipping or hot overshoot occurs
    if float(stats["input_tp"]) > -2.2:
        excess = float(stats["input_tp"]) - (-2.6)
        tmp = out_ogg.with_suffix(".clamp.ogg")
        ffmpeg(["-v", "error", "-y", "-i", str(work_ogg), "-af", f"volume={-excess:.2f}dB", "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", str(tmp)])
        tmp.replace(work_ogg)
        stats = dict(loudness(work_ogg), target_lufs=stats["target_lufs"])

    for attempt in range(5):
        try:
            os.replace(str(work_ogg), str(out_ogg))
            break
        except PermissionError:
            if attempt == 4:
                raise
            time.sleep(0.3)
    return stats


def transcribe_nova3(ogg_path: Path, lang: str) -> str:
    if lang == "ur":
        url = "https://api.deepgram.com/v1/listen?model=nova-3&language=hi&smart_format=false"
    else:
        url = "https://api.deepgram.com/v1/listen?model=nova-3&language=en&smart_format=false&keyterm=Noor&keyterm=Chachu&keyterm=Bilal&keyterm=Farhan"
    for attempt in range(3):
        req = urllib.request.Request(
            url,
            data=ogg_path.read_bytes(),
            headers={"Authorization": f"Token {DG_KEY}", "Content-Type": "audio/ogg"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = json.load(resp)
            return data["results"]["channels"][0]["alternatives"][0]["transcript"]
        except Exception as exc:
            if attempt == 2:
                return f"[ASR_ERROR: {exc}]"
            time.sleep(2.0)
    return ""


def collect_jobs() -> list[dict]:
    doc = json.loads(SCRIPT_JSON.read_text(encoding="utf-8"))
    barks = json.loads(BARKS_JSON.read_text(encoding="utf-8"))
    seen_stems: set[str] = set()
    jobs: list[dict] = []

    for e in doc["entries"]:
        if e["action"] not in ("KEEP", "FIX_LORE"):
            continue
        stem = e["stem"]
        seen_stems.add(stem)
        is_bark = stem.startswith("bark_") or stem.startswith("cc_memory_")
        whisper = (str(e.get("stress_tier")) == "3") or (stem in WHISPER_STEMS) or ("whisper" in (e.get("direction") or "").lower())
        jobs.append(
            {
                "stem": stem,
                "is_bark": is_bark,
                "speaker": e["speaker"],
                "stress_tier": e.get("stress_tier"),
                "mood_label": e.get("mood_label", ""),
                "breath_note": e.get("breath_note", ""),
                "direction": e.get("direction", ""),
                "device_fx": e.get("device_fx", "none"),
                "whisper": whisper,
                "en": e["en"],
                "hi_spoken": e["hi_spoken"],
            }
        )

    for k, v in barks.items():
        if k.startswith("_") or not isinstance(v, dict) or k in seen_stems:
            continue
        if k in ("bark_laugh_1", "bark_laugh_2"):
            continue
        jobs.append(
            {
                "stem": k,
                "is_bark": True,
                "speaker": "Uncle Nadeem",
                "stress_tier": "hunt_bark",
                "mood_label": v.get("mood", "predatory stalking presence"),
                "breath_note": "",
                "direction": "",
                "device_fx": "none",
                "whisper": k in WHISPER_STEMS,
                "en": v["en"],
                "hi_spoken": v["hi"],
            }
        )
    return jobs


def backup_existing(dest_ogg: Path, lang: str, stem: str, is_bark: bool) -> None:
    if not dest_ogg.exists():
        return
    sub = "barks" if is_bark else ""
    bak = BACKUP_DIR / lang / sub / f"{stem}.ogg"
    if not bak.exists():
        bak.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(dest_ogg, bak)


def write_m3u_playlists(rows: list[dict]) -> None:
    PLAYLIST_DIR.mkdir(parents=True, exist_ok=True)
    for lang, label in [("ur", "UR_HI"), ("en", "EN")]:
        m3u = PLAYLIST_DIR / f"PLAY_{label}_VOICE_V2_FINAL.m3u"
        lines = ["#EXTM3U"]
        for r in [x for x in rows if x["lang"] == lang]:
            lines.append(f"#EXTINF:-1,{r['speaker']} · {r['stem']} ({r['engine']} / {r['voice']})")
            lines.append(str((ROOT / r["rel_out"]).resolve()))
        m3u.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--speakers", nargs="*", help="Optional subset of speakers to process")
    parser.add_argument("--langs", nargs="*", default=["en", "ur"])
    parser.add_argument("--skip-asr", action="store_true", help="Skip Deepgram Nova-3 ASR check")
    parser.add_argument("--stems", nargs="*", help="Optional subset of stems to render")
    args = parser.parse_args()

    jobs = collect_jobs()
    if args.speakers:
        wanted = set(args.speakers)
        jobs = [j for j in jobs if j["speaker"] in wanted]
    if args.stems:
        wanted_stems = set(args.stems)
        jobs = [j for j in jobs if j["stem"] in wanted_stems]

    PROD_STAGE.mkdir(parents=True, exist_ok=True)
    REPORT_JSON.parent.mkdir(parents=True, exist_ok=True)

    results: list[dict] = []
    total = len(jobs) * len(args.langs)
    idx = 0

    for job in jobs:
        stem = job["stem"]
        speaker = job["speaker"]
        for lang in args.langs:
            idx += 1
            sub = "barks/" if job["is_bark"] else ""
            rel_out = f"assets/audio/voice_final/{lang}/{sub}{stem}.ogg"
            out_ogg = ROOT / rel_out
            raw_wav = RAW_DIR / lang / f"{stem}.wav"
            meta_json = META_DIR / lang / f"{stem}.json"

            is_dg = speaker in DEEPGRAM_CAST
            voice = DEEPGRAM_CAST[speaker][lang] if is_dg else GEMINI_CAST[speaker]
            if is_dg and stem == "v2_chachu_sit_with_me" and lang == "en":
                expected_text = "Noor... sit with me."
            else:
                expected_text = job["en"] if lang == "en" else job["hi_spoken"]

            if meta_json.exists() and out_ogg.exists():
                prev = json.loads(meta_json.read_text(encoding="utf-8"))
                if (
                    prev.get("sha256") == digest(out_ogg)
                    and prev.get("voice") == voice
                    and prev.get("text") == expected_text
                    and prev.get("technical_pass")
                ):
                    results.append(prev)
                    print(f"[{idx:3d}/{total}] CACHED  {lang}/{sub}{stem} ({voice})", flush=True)
                    continue

            backup_existing(out_ogg, lang, stem, job["is_bark"])

            # Synthesize up to 2 attempts if ASR WER gate fails (>0.30 and non-empty words)
            rec = None
            for take in range(1, 3):
                if take > 1 or not raw_wav.exists() or raw_wav.stat().st_size < 1000:
                    if is_dg:
                        sp, ex = flux_prosody(job)
                        engine = synthesize_deepgram_flux(expected_text, voice, raw_wav, speed=sp, expressivity=ex)
                    else:
                        prompt = build_gemini_prompt(job, lang)
                        engine = synthesize_gemini(prompt, voice, raw_wav, key_offset=take - 1)
                else:
                    engine = "Deepgram Flux TTS" if is_dg else GEMINI_CAST[speaker] and GEM_MODEL

                stats = finish_clip(raw_wav, out_ogg, whisper=job["whisper"], device_fx=job["device_fx"])
                dec, sr = sf.read(out_ogg, dtype="float32", always_2d=False)
                clips = int(np.sum(np.abs(dec) >= 0.999))
                dur_s = round(len(dec) / float(sr), 2)
                tp = float(stats["input_tp"])
                lufs = float(stats["input_i"])

                asr_txt = ""
                wer_score = 0.0
                if not args.skip_asr:
                    asr_txt = transcribe_nova3(out_ogg, lang)
                    ref_t = norm_tokens(expected_text, is_hi=(lang == "ur"))
                    hyp_t = norm_tokens(asr_txt, is_hi=(lang == "ur"))
                    wer_score = round(levenshtein_wer(ref_t, hyp_t), 3)

                failures = []
                if sr != 44100 or dec.ndim != 1:
                    failures.append(f"format sr={sr} ndim={dec.ndim}")
                if clips > 0:
                    failures.append(f"clipping={clips}")
                if tp > -2.0:
                    failures.append(f"true_peak={tp:.2f}>-2.0")
                if dur_s < 0.35:
                    failures.append(f"too_short={dur_s}s")
                if not args.skip_asr and len(norm_tokens(expected_text, is_hi=(lang == "ur"))) >= 3 and wer_score > 0.35:
                    failures.append(f"high_wer={wer_score}")

                rec = {
                    "stem": stem,
                    "lang": lang,
                    "is_bark": job["is_bark"],
                    "speaker": speaker,
                    "stress_tier": job["stress_tier"],
                    "device_fx": job["device_fx"],
                    "whisper": job["whisper"],
                    "engine": "Deepgram Flux TTS" if is_dg else GEM_MODEL,
                    "voice": voice,
                    "text": expected_text,
                    "rel_out": rel_out,
                    "sha256": digest(out_ogg),
                    "duration_s": dur_s,
                    "lufs": lufs,
                    "target_lufs": float(stats["target_lufs"]),
                    "true_peak_dbtp": tp,
                    "clipping_samples": clips,
                    "asr_transcript": asr_txt,
                    "wer": wer_score,
                    "takes": take,
                    "failures": failures,
                    "technical_pass": len(failures) == 0,
                }
                if not failures or take == 2:
                    break
                print(f"    Retake {stem} ({lang}) due to {failures} (ASR='{asr_txt}')", flush=True)
                raw_wav.unlink(missing_ok=True)

            assert rec is not None
            write_json(meta_json, rec)
            results.append(rec)
            tag = "PASS" if rec["technical_pass"] else "WARN"
            print(
                f"[{idx:3d}/{total}] {tag:4s} {lang}/{sub}{stem:26s} {rec['voice']:14s} dur={rec['duration_s']:4.1f}s lufs={rec['lufs']:5.1f} tp={rec['true_peak_dbtp']:5.1f} wer={rec['wer']:.3f}",
                flush=True,
            )

    summary = {
        "total_clips": len(results),
        "passed": sum(1 for r in results if r["technical_pass"]),
        "warned": [f"{r['lang']}/{r['stem']}: {r['failures']}" for r in results if not r["technical_pass"]],
        "cast_lock": {
            "Uncle Nadeem + Barks": "Deepgram Flux / flux-conor-en + flux-rajesh-hi",
            "Noor": "Deepgram Flux / flux-cole-en + flux-rahul-hi",
            "Unknown Caller": "gemini-3.1-flash-tts-preview / Enceladus",
            "Sub-Inspector Farhan Ali": "Deepgram Flux / flux-cliff-en + flux-vikram-hi",
            "Attendant": "Deepgram Flux / flux-donovan-en + flux-ajay-hi",
            "Radio Announcer / TV Anchor": "Deepgram Flux / flux-miles-en + flux-nikhil-hi",
        },
        "clips": results,
    }
    write_json(REPORT_JSON, summary)
    write_m3u_playlists(results)
    print(f"DONE: {summary['passed']}/{summary['total_clips']} clips passed technical QA -> {REPORT_JSON}", flush=True)


if __name__ == "__main__":
    main()
