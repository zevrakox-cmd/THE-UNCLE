"""Noor's phone - a parody "Samtong" Android handset. Original synthesized sounds (a phone's UI is electronic anyway):
    unlock / lock clicks, the "Samtong - Drop" notification tone (an original three-note marimba figure, not any real
    brand's tone), and a real-feeling double vibration (motor + the rattle of the case), heard from a jeans pocket.
    python tools/build/make_phone_sfx.py       -> assets/audio/phone/*.ogg
"""
import os
import subprocess
import wave

import numpy as np

FF = r"C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
OUT = r"G:/Games For Playstore/the-uncle/assets/audio/phone/"
SR = 44100
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def onepole_lp(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def hp(x, fc):
    return x - onepole_lp(x, fc)


def click(freq, dur=0.012, noise=0.5, body=0.0):
    n = t(dur)
    env = np.exp(-n * 900)
    s = np.sin(2 * np.pi * freq * n) * env
    s += hp(rng.standard_normal(len(n)), 2500) * env * noise
    if body:
        s += np.sin(2 * np.pi * body * n) * np.exp(-n * 160) * 0.6
    return s


def place(buf, sig, at):
    i = int(at * SR)
    buf[i:i + len(sig)] += sig[:max(0, len(buf) - i)]
    return buf


def marimba(f, dur=0.55, amp=1.0):
    n = t(dur)
    s = np.sin(2 * np.pi * f * n) * np.exp(-n * 7.5)
    s += 0.35 * np.sin(2 * np.pi * f * 3.93 * n) * np.exp(-n * 28)   # the bar's bright overtone, gone fast
    s += 0.12 * np.sin(2 * np.pi * f * 9.2 * n) * np.exp(-n * 60)
    att = np.minimum(n / 0.003, 1.0)
    return s * att * amp


def speaker(x):
    # a small phone speaker: no lows, a little honk around 2-3 kHz, softened top
    y = hp(hp(x, 420), 420)
    y = onepole_lp(y, 7000)
    return y


def vibrate_pulse(dur):
    n = t(dur)
    f = 168 + 6 * np.sin(2 * np.pi * 3 * n)                       # motor spin-up wobble
    ph = 2 * np.pi * np.cumsum(f) / SR
    motor = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sign(np.sin(ph)) * 0.4
    rattle = hp(rng.standard_normal(len(n)), 900) * (0.5 + 0.5 * np.sin(ph)) ** 6 * 0.5   # the case against keys / denim
    env = np.minimum(n / 0.025, 1.0) * np.minimum((dur - n) / 0.03, 1.0)
    return (motor * 0.6 + rattle) * env


def write(name, x, peak=0.7):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    tmp = OUT + name + ".wav"
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run([FF, "-y", "-hide_banner", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "6", OUT + name + ".ogg"], check=True)
    os.remove(tmp)
    print("built", name)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    # unlock: the side key's dull press, then the screen's crisp double tick
    b = np.zeros(int(SR * 0.16))
    place(b, click(900, 0.02, 0.25, body=210), 0.0)
    place(b, click(3200, 0.010, 0.6) * 0.55, 0.055)
    place(b, click(4100, 0.008, 0.5) * 0.4, 0.085)
    write("unlock", speaker(b) * 0.6 + b * 0.4, 0.6)
    # lock: one lower tick and the key
    b = np.zeros(int(SR * 0.12))
    place(b, click(2300, 0.012, 0.5) * 0.7, 0.0)
    place(b, click(700, 0.02, 0.2, body=170), 0.018)
    write("lock", speaker(b) * 0.6 + b * 0.4, 0.55)
    # key tap (typing a reply)
    b = np.zeros(int(SR * 0.05))
    place(b, click(5200, 0.006, 0.7) * 0.5, 0.0)
    write("key_tap", speaker(b), 0.35)
    # "Samtong - Drop": an original rising-then-settling figure, A5 - E6 - C#6
    b = np.zeros(int(SR * 0.95))
    place(b, marimba(880.0, 0.6, 0.9), 0.0)
    place(b, marimba(1318.5, 0.6, 1.0), 0.11)
    place(b, marimba(1108.7, 0.7, 0.8), 0.22)
    write("notify_tone", onepole_lp(speaker(b), 2600) * 0.8 + speaker(b) * 0.2, 0.55)   # muffled: it is in his pocket
    # the vibration: buzz - buzz, like a real handset (pattern 220 ms on, 110 ms off, 220 ms on)
    b = np.zeros(int(SR * 0.62))
    place(b, vibrate_pulse(0.22), 0.0)
    place(b, vibrate_pulse(0.22), 0.33)
    write("notify_vibrate", onepole_lp(b, 1800), 0.75)
