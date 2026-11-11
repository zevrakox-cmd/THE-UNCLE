#!/usr/bin/env python3
"""Offline dialogue generation with Piper (open-source TTS). Writes assets/audio/voice_or/<stem>.wav, which the story
director prefers over assets/audio/voice/<stem>.wav.
  python tools/piper_tts.py --piper C:/path/piper/piper.exe --voices C:/path/voices [--force]"""
import argparse, os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from openrouter_tts import extract_lines, OUT

# speaker -> (voice model, length_scale (>1 = slower), noise_scale, noise_w)
MAP = {
    "Uncle Nadeem": ("en_GB-alan-medium", 1.12, 0.60, 0.70),
    "Aarav": ("en_US-hfc_male-medium", 1.0, 0.667, 0.8),
    "Police Log": ("en_US-ryan-medium", 1.05, 0.6, 0.7),
    "Sub-Inspector Farhan Ali": ("en_US-ryan-medium", 1.0, 0.6, 0.7),
    "TV Anchor": ("en_US-lessac-medium", 0.95, 0.5, 0.6),
    "Recorded Tape": ("en_US-lessac-medium", 1.2, 0.8, 0.9),
}
ap = argparse.ArgumentParser()
ap.add_argument("--piper", required=True); ap.add_argument("--voices", required=True); ap.add_argument("--force", action="store_true")
a = ap.parse_args()
os.makedirs(OUT, exist_ok=True)
for stem, (speaker, text) in extract_lines().items():
    out = os.path.join(OUT, stem + ".wav")
    if os.path.exists(out) and not a.force:
        continue
    v, ls, ns, nw = MAP.get(speaker, MAP["Aarav"])
    cmd = [a.piper, "-m", os.path.join(a.voices, v + ".onnx"), "-f", out, "--length_scale", str(ls), "--noise_scale", str(ns), "--noise_w", str(nw), "--sentence_silence", "0.25"]
    r = subprocess.run(cmd, input=text.encode("utf-8"), capture_output=True)
    print("OK  " if r.returncode == 0 and os.path.exists(out) else "FAIL", stem, speaker, v)
