"""Storm audio: CC0 field recordings from Freesound (downloaded previews, see docs/ASSET_LICENSES.md) -> game-ready files.
Beds: loudness-matched, cut to <= 90 s and made seamless (the tail cross-faded into the head). Thunder: matched, trimmed.
    python tools/build/make_storm_audio.py <download_dir>      -> assets/audio/storm/*.ogg
"""
import os
import subprocess
import sys
import wave

import numpy as np

FF = r"C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
OUT = r"G:/Games For Playstore/the-uncle/assets/audio/storm/"
SR = 44100
BEDS = ["rain_ext_heavy", "rain_ext_night", "rain_forest_heavy", "rain_window_a", "rain_window_b", "rain_inside",
        "rain_roof_tile", "rain_car", "gutter_soft", "storm_drain", "gutter_drip"]
THUNDER = ["thunder_close_a", "thunder_close_b", "thunder_clap_c", "thunder_crack_d", "thunder_far_a", "thunder_far_b",
           "thunder_roll_c"]


def decode(src, lufs, max_s):
    tmp = OUT + "_tmp.wav"
    subprocess.run([FF, "-y", "-hide_banner", "-loglevel", "error", "-i", src, "-t", str(max_s), "-af",
                    f"loudnorm=I={lufs}:TP=-1.5:LRA=11", "-ar", str(SR), "-ac", "2", "-c:a", "pcm_s16le", tmp], check=True)
    with wave.open(tmp) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, 2).astype(np.float32) / 32768.0
    os.remove(tmp)
    return x


def encode(x, name, q):
    tmp = OUT + name + ".wav"
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    subprocess.run([FF, "-y", "-hide_banner", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q),
                    OUT + name + ".ogg"], check=True)
    os.remove(tmp)


def seamless(x, cf_s=2.5):
    cf = int(cf_s * SR)
    if len(x) < cf * 4:
        return x
    y = x[:-cf].copy()
    k = np.linspace(0.0, 1.0, cf, dtype=np.float32)[:, None]
    y[:cf] = y[:cf] * np.sqrt(k) + x[-cf:] * np.sqrt(1.0 - k)
    return y


if __name__ == "__main__":
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for n in BEDS:
        f = os.path.join(src, n + ".ogg")
        if os.path.exists(f):
            encode(seamless(decode(f, -24, 90)), n, 4)
            print("bed", n)
    for n in THUNDER:
        f = os.path.join(src, n + ".ogg")
        if os.path.exists(f):
            x = decode(f, -14 if "close" in n or "clap" in n or "crack" in n else -18, 30)
            fade = int(0.8 * SR)
            x[-fade:] *= np.linspace(1, 0, fade, dtype=np.float32)[:, None]
            encode(x, n, 5)
            print("thunder", n)
