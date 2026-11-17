#!/usr/bin/env python3
"""Run local Apache-2.0 models (Kokoro-82M EN, Matcha-TTS UR) on the 20 bake-off lines."""
import json
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from local_tts import CAST, DEFAULT, Runtime, finish_audio

OUT = ROOT / "evidence" / "tts_bakeoff"
RW = json.loads((ROOT / "data/dialogue_rewrite.json").read_text(encoding="utf-8"))
LINES_BY_ID = {e["id"]: e for e in RW["lines"] + RW["extra_in_game_lines"]}

BAKEOFF_IDS = [
    "aarav_arrive_1",
    "aarav_door_reply",
    "aarav_hallway_startle_v3",
    "aarav_box_1_v3",
    "aarav_box_3",
    "v2_noor_hiding_whisper",
    "aarav_escape_success",
    "uncle_door_greeting_n2",
    "uncle_dinner_line3",
    "uncle_tv_react",
    "uncle_catch_whisper",
    "v2_chachu_rage_noor",
    "bark_breathing",
    "bark_laugh_1",
    "police_farhan_greet",
    "police_farhan_warn",
    "station_attendant_2",
    "station_attendant_4",
    "radio_bulletin",
    "tv_news_bulletin_n2",
]

def write_pcm16(path: Path, samples, rate=24000):
    import numpy as np
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = (np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(pcm)

def main():
    kok = Runtime("kokoro", "cpu", 4)
    for lid in BAKEOFF_IDS:
        item = LINES_BY_ID[lid]
        out = OUT / "local_kokoro_en" / f"{lid}.wav"
        if not out.exists():
            preset = CAST.get(item["speaker"], DEFAULT)
            samples, sr = kok.generate(item["en"], preset, "en")
            audio = finish_audio(samples, sr, preset["pitch"])
            write_pcm16(out, audio)
            print("  local_kokoro_en:", lid)

    mat = Runtime("matcha", "cpu", 4)
    for lid in BAKEOFF_IDS:
        item = LINES_BY_ID[lid]
        out = OUT / "local_matcha_ur" / f"{lid}.wav"
        if not out.exists():
            preset = CAST.get(item["speaker"], DEFAULT)
            # Matcha vocab check: strip non-Urdu punctuation like English/guillemets if needed
            try:
                samples, sr = mat.generate(item["ur"], preset, "ur")
                audio = finish_audio(samples, sr, preset["ur_pitch"])
                write_pcm16(out, audio)
                print("  local_matcha_ur:", lid)
            except Exception as e:
                print("  local_matcha_ur err:", lid, e)

if __name__ == "__main__":
    main()
