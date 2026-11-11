#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate the Urdu voice lines with edge-tts (Microsoft neural voices ur-PK-AsadNeural / ur-PK-UzmaNeural, Pakistani Urdu).
Run with a Python that has edge-tts installed:  python tools/urdu_tts.py [--force] [--only=stem1,stem2]
Output: assets/audio/voice_ur/<stem>.mp3 (the game plays these when Voice language = Urdu).
NOTE (licensing): edge-tts uses Microsoft's Edge read-aloud service without an Azure subscription. Treat these files as development
placeholders and re-record or re-generate with a licensed TTS / voice actors before a commercial release."""
import asyncio, json, os, sys
import edge_tts
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "voice_ur")
TTS = {
    "Uncle Nadeem": ("ur-PK-AsadNeural", "-14%", "-9Hz", "+0%"),
    "Arham": ("ur-PK-AsadNeural", "+0%", "+5Hz", "+0%"),
    "Sub-Inspector Farhan Ali": ("ur-PK-AsadNeural", "-4%", "-3Hz", "+0%"),
    "TV Anchor": ("ur-PK-UzmaNeural", "-2%", "+0Hz", "+0%"),
    "Recorded Tape": ("ur-PK-UzmaNeural", "-16%", "-4Hz", "-25%"),
    "Police Log": ("ur-PK-AsadNeural", "-6%", "-5Hz", "+0%"),
    "Newsreader": ("ur-PK-UzmaNeural", "-2%", "+0Hz", "+0%"),
}
def speaker_of(stem):
    stem = stem.removesuffix("_n2")  # re-voiced renames keep the original line's speaker
    if stem.startswith("uncle_"): return "Uncle Nadeem"
    if stem.startswith("police_farhan"): return "Sub-Inspector Farhan Ali"
    if stem == "tv_news_bulletin": return "TV Anchor"
    if stem == "tape1_audio": return "Recorded Tape"
    if stem == "tape2_audio": return "Police Log"
    if stem == "radio_bulletin": return "Newsreader"
    return "Arham"
async def main(force, only):
    data = json.load(open(os.path.join(ROOT, "data", "i18n_ur.json"), encoding="utf-8"))
    os.makedirs(OUT, exist_ok=True)
    ok = fail = 0
    for stem, text in data["dialogue"].items():
        if only and stem not in only:
            continue
        path = os.path.join(OUT, stem + ".mp3")
        if os.path.exists(path) and not force:
            continue
        voice, rate, pitch, vol = TTS[speaker_of(stem)]
        try:
            await edge_tts.Communicate(text, voice, rate=rate, pitch=pitch, volume=vol).save(path)
            print("OK  %-26s %-26s %6d bytes" % (stem, voice, os.path.getsize(path))); ok += 1
        except Exception as e:
            print("FAIL", stem, e); fail += 1
        await asyncio.sleep(0.3)
    print("done: %d generated, %d failed" % (ok, fail))
only = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")), [])
asyncio.run(main("--force" in sys.argv, set(only)))
