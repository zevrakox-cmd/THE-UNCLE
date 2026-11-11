"""ElevenLabs line generator for the key English dialogue (Uncle Nadeem, Sub-Inspector Farhan Ali).
Key is read from the ELEVENLABS_API_KEY environment variable only (never written to disk or logs).
Usage: python tools/eleven_tts.py [--only stem,stem] [--dry]
Output: assets/audio/voice_or/<stem>.wav (24 kHz mono 16-bit), trimmed, dry, loudness-matched. Piper originals are backed up
to evidence/voice_piper_backup/ (a .gdignore keeps Godot from importing them).
"""
import os, re, sys, json, struct, wave, shutil, urllib.request
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEY = os.environ["ELEVENLABS_API_KEY"]
MODEL = "eleven_multilingual_v2"
VOICES = {"Uncle": ("pqHfZKP75CvOlQylNhV4", "Bill"), "Sub": ("onwK4e9ZLuTAKqWW03F9", "Daniel")}
SETTINGS = {"stability": 0.5, "similarity_boost": 0.8, "style": 0.25, "use_speaker_boost": True}
TARGET_RMS_DB = -21.0


def lines():
    s = "\n".join(open(os.path.join(ROOT, path), encoding="utf-8").read() for path in ["scripts/systems/story_quest_director.gd", "scripts/systems/captive_chapter.gd"])
    seen, out = set(), []
    for stem, spk, txt in re.findall(r'voice/([a-z0-9_]+)\.wav", "([^"]+)", "([^"]*)"', s):
        if stem in seen:
            continue
        seen.add(stem)
        for k in VOICES:
            if spk.startswith(k):
                out.append((stem, k, txt))
    return out


def tts(voice_id, text):
    body = json.dumps({"text": text, "model_id": MODEL, "voice_settings": SETTINGS}).encode()
    req = urllib.request.Request("https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=pcm_24000" % voice_id, data=body,
                                 headers={"xi-api-key": KEY, "Content-Type": "application/json", "Accept": "audio/pcm"})
    return urllib.request.urlopen(req, timeout=120).read()


def process(pcm):
    x = np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768.0
    # trim silence (> -45 dBFS) keeping 80 ms lead / 220 ms tail
    thr = 10 ** (-45 / 20)
    idx = np.where(np.abs(x) > thr)[0]
    if len(idx):
        a = max(0, idx[0] - int(0.08 * 24000)); b = min(len(x), idx[-1] + int(0.22 * 24000))
        x = x[a:b]
    # gentle high-pass (rumble) via first-order filter
    y = np.zeros_like(x); prev_x = 0.0; prev_y = 0.0; a_hp = 0.985
    for i in range(len(x)):
        prev_y = a_hp * (prev_y + x[i] - prev_x); prev_x = x[i]; y[i] = prev_y
    x = y
    rms = np.sqrt(np.mean(x ** 2) + 1e-12)
    g = 10 ** (TARGET_RMS_DB / 20) / rms
    x = x * g
    peak = np.max(np.abs(x))
    if peak > 0.89:
        x = np.tanh(x / 0.89 * 1.2) / np.tanh(1.2) * 0.89   # soft limit, no hard clipping
    # 12 ms fades
    n = int(0.012 * 24000)
    x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n)
    return (np.clip(x, -1, 1) * 32767).astype("<i2")


def main():
    only = None
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
    dst = os.path.join(ROOT, "assets/audio/voice_or")
    bak = os.path.join(ROOT, "evidence/voice_piper_backup")
    os.makedirs(bak, exist_ok=True)
    open(os.path.join(bak, ".gdignore"), "w").close()
    total = 0
    for stem, who, txt in lines():
        if only and stem not in only:
            continue
        total += len(txt)
        if "--dry" in sys.argv:
            print(stem, who, len(txt)); continue
        out = os.path.join(dst, stem + ".wav")
        if os.path.exists(out) and not os.path.exists(os.path.join(bak, stem + ".wav")):
            shutil.copy2(out, os.path.join(bak, stem + ".wav"))
        pcm = tts(VOICES[who][0], txt)
        data = process(pcm)
        with wave.open(out, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000); w.writeframes(data.tobytes())
        print("%s %s %.1fs" % (stem, VOICES[who][1], len(data) / 24000.0))
    print("chars", total)


if __name__ == "__main__":
    main()
