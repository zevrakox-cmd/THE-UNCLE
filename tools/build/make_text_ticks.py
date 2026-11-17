"""Text-only dialogue ticks (17 Nov): the soft sound of words typing out when the voices are off.

Own synthesis, no outside source (CC0 by the developer). Each tick is a dull, close key-press: a short band of filtered
noise (the contact) over a faint low body (the felt pad of an old typewriter / a pencil tap on a desk), never sharp or
"game-y". Four takes so a line never sounds machine-gunned; the game varies pitch per speaker on top.

    python tools/build/make_text_ticks.py
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "ui"


def biquad_bandpass(x: np.ndarray, f0: float, q: float) -> np.ndarray:
    w0 = 2 * np.pi * f0 / SR
    alpha = np.sin(w0) / (2 * q)
    b0, b1, b2 = alpha, 0.0, -alpha
    a0, a1, a2 = 1 + alpha, -2 * np.cos(w0), 1 - alpha
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(x):
        yi = (b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y


def tick(seed: int, contact_hz: float, body_hz: float, length_s: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * length_s)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    contact = biquad_bandpass(noise, contact_hz, 1.6) * np.exp(-t / 0.0032)
    body = np.sin(2 * np.pi * body_hz * t * (1 - 0.18 * t / length_s)) * np.exp(-t / 0.011)
    air = biquad_bandpass(noise, 900.0, 0.8) * np.exp(-t / 0.007) * 0.35
    y = contact * 1.0 + body * 0.42 + air
    attack = np.clip(t / 0.0007, 0, 1)            # no click at sample 0
    fade = np.clip((length_s - t) / 0.004, 0, 1)  # no click at the end
    y *= attack * fade
    y /= np.max(np.abs(y)) + 1e-9
    return y * 10 ** (-6 / 20)                     # peak -6 dBFS; the game plays it far lower


def write(path: Path, y: np.ndarray) -> None:
    pcm = (np.clip(y, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    takes = [(11, 2600.0, 210.0, 0.032), (23, 3100.0, 190.0, 0.028), (37, 2300.0, 235.0, 0.034), (41, 2850.0, 200.0, 0.030)]
    for i, (seed, c, b, ln) in enumerate(takes, 1):
        p = OUT / f"text_tick_{i:02d}.wav"
        write(p, tick(seed, c, b, ln))
        print("wrote", p.name)


if __name__ == "__main__":
    main()
