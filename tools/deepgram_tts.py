#!/usr/bin/env python3
"""English voices with Deepgram Aura-2 (developer's key; DEEPGRAM_API_KEY from the environment or the user registry).

Deepgram has no Urdu and no style prompts: it is used for the English set only, kept apart from the originals so the game
can switch (Settings > Language > English voices). Output: TheUncle_Assets/voice_deepgram_en/<stem>.wav (resumable).

    python tools/deepgram_tts.py --compare      # a few lines x candidate voices -> evidence/tts_compare/ (+ A/B files)
    python tools/deepgram_tts.py                # every English line the game plays, with the chosen cast
    python tools/deepgram_tts.py --only uncle_tv_react
    python tools/deepgram_tts.py --stems station_attendant_1,aarav_station_reply   # new lines: no voice_final/en file yet
"""
import argparse, csv, json, os, re, sys, time, urllib.error, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT.parent / "TheUncle_Assets" / "voice_deepgram_en"
CMP = ROOT / "evidence" / "tts_compare"
API = "https://api.deepgram.com/v1/speak?model={model}&encoding=linear16&sample_rate=24000&container=wav"

CAST = {   # chosen after the comparison (calm baritones for Chacha, natural young voice for Arham)
    "Uncle Nadeem": "aura-2-draco-en",    # lowest, slowest, most pauses of the four (2026-11-13 measurement)
    "Arham": "aura-2-orion-en",           # younger, nervous, natural pauses
    "Sub-Inspector Farhan Ali": "aura-2-neptune-en",
    "TV Anchor": "aura-2-orpheus-en",
    "Newsreader": "aura-2-odysseus-en",
    "Attendant": "aura-2-jupiter-en",     # petrol-pump attendant: lowest (~91 Hz) and slowest of atlas/mars/pluto/saturn/jupiter
}
DEFAULT = "aura-2-arcas-en"
CANDIDATES = {
    "Uncle Nadeem": ["aura-2-pluto-en", "aura-2-zeus-en", "aura-2-mars-en", "aura-2-draco-en"],
    "Arham": ["aura-2-arcas-en", "aura-2-orion-en", "aura-2-apollo-en"],
    "Sub-Inspector Farhan Ali": ["aura-2-neptune-en", "aura-2-orpheus-en"],
    "Attendant": ["aura-2-atlas-en", "aura-2-mars-en", "aura-2-pluto-en", "aura-2-saturn-en", "aura-2-jupiter-en"],
}
COMPARE_STEMS = ["uncle_door_greeting_n2", "uncle_tv_react", "uncle_catch_whisper", "aarav_door_reply",
                 "aarav_hallway_startle_v3", "aarav_wake_captive_v3", "police_farhan_greet"]


def api_key() -> str:
    k = os.environ.get("DEEPGRAM_API_KEY", "")
    if not k and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                k = winreg.QueryValueEx(h, "DEEPGRAM_API_KEY")[0]
        except OSError:
            pass
    if not k:
        sys.exit("DEEPGRAM_API_KEY is not set")
    return k


def base_stem(stem):
    return re.sub(r"_(v\d+|n\d+)$", "", stem)


def lines():
    en, spk = {}, {}
    for r in csv.DictReader(open(ROOT / "docs/VOICE_LINES_FINAL.csv", encoding="utf-8")):
        en[r["stem"]] = r["english"]
        spk[r["stem"]] = r["speaker"]
    return en, spk


def text_for(stem, en):
    return en.get(stem) or next((v for k, v in en.items() if base_stem(k) == base_stem(stem)), "")


def speaker_for(stem, spk):
    return spk.get(stem) or next((v for k, v in spk.items() if base_stem(k) == base_stem(stem)), "")


def speak(text: str, model: str, key: str) -> bytes:
    # Aura-2 reads punctuation for pacing: keep the ellipses and dashes the script uses
    req = urllib.request.Request(API.format(model=model), data=json.dumps({"text": text}).encode("utf-8"),
                                 headers={"Authorization": "Token " + key, "Content-Type": "application/json"}, method="POST")
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(5 * (attempt + 1))
                continue
            raise RuntimeError(f"HTTP {e.code}: {e.read()[:200]!r}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--compare", action="store_true")
    ap.add_argument("--only")
    ap.add_argument("--stems", help="comma list of CSV stems to voice even without a voice_final/en file yet")
    a = ap.parse_args()
    key = api_key()
    en, spk = lines()
    if a.compare:
        for stem in COMPARE_STEMS:
            text, who = text_for(stem, en), speaker_for(stem, spk)
            for model in CANDIDATES.get(who, [CAST.get(who, DEFAULT)]):
                out = CMP / "deepgram" / model.replace("aura-2-", "").replace("-en", "") / f"{stem}.wav"
                if out.exists():
                    continue
                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_bytes(speak(text, model, key))
                print("CMP", model, stem, flush=True)
        return
    only = set(a.only.split(",")) if a.only else None
    ok = 0
    stems = [f.stem for f in sorted((ROOT / "assets/audio/voice_final/en").glob("*.ogg"))]
    if a.stems:
        stems = a.stems.split(",")
    for stem in stems:
        if only and stem not in only:
            continue
        out = OUT / f"{stem}.wav"
        if out.exists():
            continue
        text = text_for(stem, en)
        if not text:
            print("SKIP (no text)", stem)
            continue
        model = CAST.get(speaker_for(stem, spk), DEFAULT)
        OUT.mkdir(parents=True, exist_ok=True)
        out.write_bytes(speak(text, model, key))
        ok += 1
        print("OK", model, stem, flush=True)
    print("done:", ok)


if __name__ == "__main__":
    main()
