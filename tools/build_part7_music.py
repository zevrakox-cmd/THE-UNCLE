#!/usr/bin/env python3
"""Part 7 Music Builder for THE UNCLE (100% original compositions, zero borrowed melodies).

Generates:
  1. Adaptive 4-layer tension stems (matched 90 BPM / 32.0 s seamless loops):
     - assets/audio/music/adaptive/stem_drone.ogg       (menace 0..30, -22 LUFS)
     - assets/audio/music/adaptive/stem_pulse.ogg       (menace 30..60, -20 LUFS)
     - assets/audio/music/adaptive/stem_strings.ogg     (menace 60..90, -19 LUFS)
     - assets/audio/music/adaptive/stem_percussion.ogg  (chase state, -16 LUFS)
  2. Original Uncle motif (D4 -> F4 -> E4 -> Bb3 -> A3) in 3 moods:
     - assets/audio/music/motif_uncle_warm.ogg
     - assets/audio/music/motif_uncle_broken.ogg
     - assets/audio/music/motif_uncle_ending.ogg
  3. 5 original Ending Themes (64-72 s, each ending cleanly on dead silence):
     - assets/audio/music/endings/ending_a.ogg (64 s — Gate Dawn)
     - assets/audio/music/endings/ending_b.ogg (68 s — Side Door Solitude)
     - assets/audio/music/endings/ending_c.ogg (72 s — Car Escape Revelation)
     - assets/audio/music/endings/ending_d.ogg (72 s — Police Bitter Truth)
     - assets/audio/music/endings/ending_e.ogg (64 s — Caught Abyss)
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
SR = 44100

# Frequency helpers (A4 = 440 Hz)
NOTES = {
    "D2": 73.416, "E2": 82.407, "F2": 87.307, "G2": 97.999, "A2": 110.0, "Bb2": 116.541, "C3": 130.813,
    "D3": 146.832, "E3": 164.814, "F3": 174.614, "G3": 195.998, "A3": 220.0, "Bb3": 233.082, "C4": 261.626,
    "D4": 293.665, "Eb4": 311.127, "E4": 329.628, "F4": 349.228, "Fs4": 369.994, "G4": 391.995, "A4": 440.0, "Bb4": 466.164,
    "C5": 523.251, "D5": 587.330,
}


def save_ogg(
    pcm: np.ndarray,
    out_path: Path,
    target_lufs: float = -22.0,
    max_tp_db: float = -2.0,
    sr_out: int = 44100,
    q: float = 4.0,
    trim_tail_silence: bool = False,
) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    tmp_wav = out_path.with_name(out_path.stem + ".__p7__.wav")
    # Peak pre-scale so PCM_16 intermediate never clips
    mx = float(np.max(np.abs(pcm)))
    if mx > 0.90:
        pcm = pcm * (0.90 / mx)
    sf.write(str(tmp_wav), np.clip(pcm, -0.99, 0.99), SR, subtype="PCM_16")

    res_m = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -24.0
    gain_db = max(-24.0, min(26.0, target_lufs - cur_lufs))
    lim_lin = 10.0 ** ((max_tp_db - 1.5) / 20.0)
    af = f"dcshift=shift=0,highpass=f=28,volume={gain_db:.2f}dB,alimiter=limit={lim_lin:.4f}:attack=4:release=60:level=disabled"

    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_wav), "-af", af,
            "-ar", str(sr_out), "-ac", str(ch), "-c:a", "libvorbis", "-q:a", f"{q:.1f}",
            str(out_path),
        ],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def add_loop_note(buf: np.ndarray, start_s: float, sig: np.ndarray) -> None:
    """Place `sig` wrapping seamlessly around circular `buf` length."""
    n = len(buf)
    pos = int(round(start_s * SR)) % n
    end = pos + len(sig)
    if end <= n:
        buf[pos:end] += sig
    else:
        first = n - pos
        buf[pos:] += sig[:first]
        rem = min(pos, len(sig) - first)
        buf[:rem] += sig[first : first + rem]


def felt_piano_note(freq: float, dur_s: float, detune_cents: float = 0.0, flutter: float = 0.0, seed: int = 0) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    rng = np.random.default_rng(seed)
    f = freq * (2.0 ** (detune_cents / 1200.0))
    if flutter > 0.0:
        f_inst = f * (1.0 + flutter * np.sin(2.0 * np.pi * 1.45 * t + rng.uniform(0, 6.28)))
        phase = 2.0 * np.pi * np.cumsum(f_inst) / float(SR)
    else:
        phase = 2.0 * np.pi * f * t
    # Felt hammer envelope + warm inharmonic overtones
    attack = np.minimum(1.0, t / 0.022)
    decay = np.exp(-2.3 * t / max(0.8, dur_s))
    body = (
        np.sin(phase) * 0.62
        + np.sin(phase * 2.001) * 0.24 * np.exp(-1.5 * t)
        + np.sin(phase * 3.004) * 0.09 * np.exp(-3.2 * t)
        + np.sin(phase * 4.009) * 0.03 * np.exp(-5.0 * t)
    )
    # Soft felt thump
    thump = rng.normal(0.0, 0.04, n).astype(np.float32) * np.exp(-42.0 * t)
    sig = (body * attack * decay + thump).astype(np.float32)
    fo = min(int(0.18 * SR), n // 3)
    sig[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return sig


def harmonium_note(freq: float, dur_s: float, detune_cents: float = 0.0, flutter: float = 0.002) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    f = freq * (2.0 ** (detune_cents / 1200.0))
    f_inst = f * (1.0 + flutter * np.sin(2.0 * np.pi * 2.1 * t))
    ph = 2.0 * np.pi * np.cumsum(f_inst) / float(SR)
    ph2 = 2.0 * np.pi * np.cumsum(f_inst * 1.0035) / float(SR)  # dual-reed shimmer
    reed = (
        0.50 * np.sin(ph) + 0.24 * np.sin(2.0 * ph) + 0.14 * np.sin(3.0 * ph) + 0.06 * np.sin(5.0 * ph)
        + 0.42 * np.sin(ph2) + 0.18 * np.sin(2.0 * ph2)
    )
    env = np.minimum(1.0, t / 0.12) * np.exp(-0.55 * t / max(1.0, dur_s))
    fo = min(int(0.25 * SR), n // 3)
    env[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return (reed * env * 0.5).astype(np.float32)


def bowed_string_pad(freq: float, dur_s: float, vib_hz: float = 4.6, vib_depth: float = 0.0025, seed: int = 1) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    rng = np.random.default_rng(seed)
    acc = np.zeros(n, dtype=np.float32)
    for k, ratio in enumerate([0.996, 1.0, 1.0045]):
        lfo = np.sin(2.0 * np.pi * vib_hz * t + rng.uniform(0, 6.28)) * vib_depth
        f_inst = freq * ratio * (1.0 + lfo)
        ph = 2.0 * np.pi * np.cumsum(f_inst) / float(SR)
        # Bowed harmonic profile (fundamental + 2nd + 3rd + faint 4th)
        v = 0.55 * np.sin(ph) + 0.26 * np.sin(2.0 * ph) + 0.12 * np.sin(3.0 * ph) + 0.05 * np.sin(4.0 * ph)
        acc += v * (0.34 if k != 1 else 0.40)
    # Slow bow swell + release
    att = np.minimum(1.0, t / min(0.85, dur_s * 0.3))
    rel = np.minimum(1.0, (dur_s - t) / min(1.0, dur_s * 0.35))
    return (acc * np.maximum(0.0, att * rel)).astype(np.float32)


def integer_periodic_drone(dur_s: float, freq: float, harmonics: list[tuple[int, float]]) -> np.ndarray:
    """Exactly periodic over `dur_s` so loop seam is 0-sample phase-continuous."""
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    out = np.zeros(n, dtype=np.float32)
    for h, amp in harmonics:
        cycles = max(1, round(freq * h * dur_s))
        f_exact = cycles / dur_s
        # Slow harmonic amplitude breath locked to integer cycles over dur_s
        breath = 0.78 + 0.22 * np.sin(2.0 * np.pi * (max(1, h % 3) / dur_s) * t + h * 0.9)
        out += amp * breath * np.sin(2.0 * np.pi * f_exact * t)
    return out


def drum_hit(dur_s: float, f_start: float, f_end: float, noise_mix: float = 0.18, seed: int = 0) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    rng = np.random.default_rng(seed)
    f = f_end + (f_start - f_end) * np.exp(-26.0 * t)
    ph = 2.0 * np.pi * np.cumsum(f) / float(SR)
    thump = np.sin(ph) * np.exp(-9.0 * t) * np.minimum(1.0, t / 0.004)
    snap = rng.normal(0.0, 1.0, n).astype(np.float32) * np.exp(-38.0 * t) * noise_mix
    return (thump + snap).astype(np.float32)


def add_simple_reverb(sig: np.ndarray, decay: float = 0.42) -> np.ndarray:
    """Lightweight Schroeder comb/tap delay space without external deps."""
    out = sig.copy()
    taps = [(int(0.043 * SR), 0.26 * decay), (int(0.079 * SR), 0.20 * decay), (int(0.131 * SR), 0.15 * decay), (int(0.217 * SR), 0.10 * decay)]
    for d, g in taps:
        if d < len(out):
            out[d:] += sig[:-d] * g
    return out


def main() -> None:
    credits: list[tuple[str, str]] = []
    # =========================================================================
    # 1. ADAPTIVE 4-LAYER TENSION STEMS (90 BPM, 32.0 s seamless loops)
    # =========================================================================
    print("[1/3] Building 4 matched-tempo 32.0s adaptive tension stems (90 BPM, D minor)...")
    dur_stem = 32.0  # 48 beats @ 90 BPM = 12 bars of 4/4
    beat = 60.0 / 90.0  # 0.666667 s

    # Layer 1: Calm Drone (menace 0..30) - integer-periodic dark D2 + A2 + warm low-mid F3 shimmer
    drone = (
        integer_periodic_drone(dur_stem, NOTES["D2"], [(1, 0.42), (2, 0.34), (3, 0.18), (4, 0.08)])
        + integer_periodic_drone(dur_stem, NOTES["A2"], [(1, 0.25), (2, 0.16)])
        + integer_periodic_drone(dur_stem, NOTES["D3"], [(1, 0.12)])
    )
    out = "assets/audio/music/adaptive/stem_drone.ogg"
    save_ogg(drone, ROOT / out, -22.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python modal synthesis (Part 7 adaptive calm drone, 90 BPM / 32s)"))

    # Layer 2: Rising Pulse (menace 30..60) - 90 BPM heartbeat chest thump + dark piano bass pulse
    pulse = np.zeros(int(dur_stem * SR), dtype=np.float32)
    bass_cycle = ["D3", "D3", "F3", "E3", "D3", "D3", "Bb2", "A2"]
    for b_idx in range(48):
        t0 = b_idx * beat
        # Warm muted heartbeat thump on beats 1 & 3, subtle ghost on 2+
        amp_hit = 0.85 if (b_idx % 4 == 0) else (0.58 if (b_idx % 4 == 2) else 0.25)
        h = drum_hit(0.45, 118.0, 48.0, 0.08, seed=b_idx) * amp_hit
        add_loop_note(pulse, t0, h)
        # Subtle muted felt-piano eighth-note pulse every 2 beats
        if b_idx % 2 == 0:
            n_name = bass_cycle[(b_idx // 2) % len(bass_cycle)]
            p_n = felt_piano_note(NOTES[n_name], 1.25, detune_cents=-4.0, seed=b_idx + 100) * 0.45
            add_loop_note(pulse, t0, p_n)
    out = "assets/audio/music/adaptive/stem_pulse.ogg"
    save_ogg(add_simple_reverb(pulse, 0.35), ROOT / out, -20.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python modal synthesis (Part 7 adaptive rising pulse, 90 BPM / 32s)"))

    # Layer 3: Strings / Dread (menace 60..90) - tense minor second & tritone bowed swells
    strings = np.zeros(int(dur_stem * SR), dtype=np.float32)
    chord_bars = [
        (0.0, 8.0, ["D4", "Eb4", "A3"]),
        (8.0, 8.0, ["D4", "F4", "Bb3"]),
        (16.0, 8.0, ["Eb4", "E4", "A3"]),
        (24.0, 8.0, ["D4", "C4", "A3"]),
    ]
    for idx_c, (st, cdur, nlist) in enumerate(chord_bars):
        for j, nn in enumerate(nlist):
            pad = bowed_string_pad(NOTES[nn], cdur + 1.0, vib_hz=4.8 + j * 0.4, vib_depth=0.004, seed=idx_c * 10 + j)
            add_loop_note(strings, st, pad * 0.45)
    out = "assets/audio/music/adaptive/stem_strings.ogg"
    save_ogg(add_simple_reverb(strings, 0.45), ROOT / out, -19.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python modal synthesis (Part 7 adaptive dread strings, 90 BPM / 32s)"))

    # Layer 4: Chase Percussion (chase) - urgent 180 BPM double-time chest & metallic frame hits
    perc = np.zeros(int(dur_stem * SR), dtype=np.float32)
    step_s = beat * 0.5  # 180 BPM eighth notes (96 steps over 32 s)
    for k in range(96):
        tk = k * step_s
        if k % 4 == 0:
            hit = drum_hit(0.38, 165.0, 52.0, 0.28, seed=k) * 0.95
        elif k % 2 == 0:
            hit = drum_hit(0.28, 130.0, 58.0, 0.22, seed=k) * 0.65
        else:
            # Tense off-beat metallic tick
            hit = drum_hit(0.14, 520.0, 190.0, 0.55, seed=k + 300) * 0.42
        add_loop_note(perc, tk, hit)
        if k % 8 == 0:
            stab = felt_piano_note(NOTES["D3"], 0.45, detune_cents=8.0, seed=k + 500) * 0.55
            add_loop_note(perc, tk, stab)
    out = "assets/audio/music/adaptive/stem_percussion.ogg"
    save_ogg(add_simple_reverb(perc, 0.28), ROOT / out, -16.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python modal synthesis (Part 7 adaptive chase percussion, 90 BPM / 32s)"))

    # =========================================================================
    # 2. UNCLE MOTIF (4-6 NOTES: D4 -> F4 -> E4 -> Bb3 -> A3) IN 3 MOODS
    # =========================================================================
    print("[2/3] Building original 5-note Uncle motif in 3 moods (warm, broken, ending)...")
    motif_notes = [("D4", 0.5, 3.2), ("F4", 2.0, 3.0), ("E4", 3.4, 3.0), ("Bb3", 5.0, 3.4), ("A3", 6.6, 5.4)]

    # Warm: upright felt piano + gentle harmonium Fifth
    m_warm = np.zeros(int(13.5 * SR), dtype=np.float32)
    h_bed = harmonium_note(NOTES["D3"], 12.2, 0.0, 0.001) * 0.24 + harmonium_note(NOTES["A3"], 12.2, 0.0, 0.001) * 0.16
    m_warm[: len(h_bed)] += h_bed
    for i, (nn, t_s, ndur) in enumerate(motif_notes):
        sig = felt_piano_note(NOTES[nn], ndur, detune_cents=0.0, seed=i + 10)
        pos = int(t_s * SR)
        end = min(len(m_warm), pos + len(sig))
        m_warm[pos:end] += sig[: end - pos] * 0.72
    m_warm[-int(1.2 * SR) :] *= np.linspace(1.0, 0.0, int(1.2 * SR), dtype=np.float32)
    out = "assets/audio/music/motif_uncle_warm.ogg"
    save_ogg(add_simple_reverb(m_warm, 0.45), ROOT / out, -22.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python composition: Uncle 5-note motif (warm harmonium/piano)"))

    # Broken (House Evening — slightly wrong: detuned -18/+14 cents & slow tape flutter)
    m_brok = np.zeros(int(14.0 * SR), dtype=np.float32)
    h_br = harmonium_note(NOTES["D3"], 12.5, -14.0, 0.006) * 0.25 + harmonium_note(NOTES["Eb4"], 12.5, 12.0, 0.008) * 0.07
    m_brok[: len(h_br)] += h_br
    detunes = [0.0, -9.0, -18.0, +14.0, -22.0]
    for i, (nn, t_s, ndur) in enumerate(motif_notes):
        sig = felt_piano_note(NOTES[nn], ndur, detune_cents=detunes[i], flutter=0.0045, seed=i + 30)
        pos = int((t_s * 1.05) * SR)
        end = min(len(m_brok), pos + len(sig))
        m_brok[pos:end] += sig[: end - pos] * 0.72
    m_brok[-int(1.4 * SR) :] *= np.linspace(1.0, 0.0, int(1.4 * SR), dtype=np.float32)
    out = "assets/audio/music/motif_uncle_broken.ogg"
    save_ogg(add_simple_reverb(m_brok, 0.50), ROOT / out, -22.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python composition: Uncle 5-note motif (detuned house evening mood)"))

    # Ending motif (half-speed hollow mournful resolution fading to stillness)
    m_end = np.zeros(int(16.5 * SR), dtype=np.float32)
    slow_notes = [("D4", 0.5, 4.2), ("F4", 2.8, 4.0), ("E4", 5.2, 4.0), ("Bb3", 7.8, 4.4), ("A3", 10.6, 5.2)]
    for i, (nn, t_s, ndur) in enumerate(slow_notes):
        sig = felt_piano_note(NOTES[nn], ndur, detune_cents=-11.0 if i == 3 else 0.0, flutter=0.002, seed=i + 60)
        pos = int(t_s * SR)
        end = min(len(m_end), pos + len(sig))
        m_end[pos:end] += sig[: end - pos] * 0.65
        if i in (0, 4):
            pad = bowed_string_pad(NOTES["D3" if i == 0 else "A2"], 5.8, seed=i + 90)
            p_end = min(len(m_end), pos + len(pad))
            m_end[pos:p_end] += pad[: p_end - pos] * 0.35
    m_end[-int(1.8 * SR) :] *= np.linspace(1.0, 0.0, int(1.8 * SR), dtype=np.float32)
    out = "assets/audio/music/motif_uncle_ending.ogg"
    save_ogg(add_simple_reverb(m_end, 0.55), ROOT / out, -22.0, -2.0, 44100, 4.0)
    credits.append((out, "Original Python composition: Uncle 5-note motif (broken ending mood)"))

    # =========================================================================
    # 3. ENDING THEMES A-E (64-72 s, each ending cleanly on silence)
    # =========================================================================
    print("[3/3] Building 5 original Ending Themes (A-E, 64-72 s, fading to dead silence)...")

    def build_ending(dur_s: float, prog: list[tuple[float, float, list[str]]], motif_times: list[tuple[str, float, float]], dark_detune: float, seed_base: int) -> np.ndarray:
        n = int(dur_s * SR)
        left = np.zeros(n, dtype=np.float32)
        right = np.zeros(n, dtype=np.float32)
        for ci, (t0, cdur, chord) in enumerate(prog):
            for j, nn in enumerate(chord):
                pad_l = bowed_string_pad(NOTES[nn], cdur, vib_hz=4.2 + 0.3 * j, vib_depth=0.0025, seed=seed_base + ci * 10 + j)
                pad_r = bowed_string_pad(NOTES[nn], cdur, vib_hz=4.5 + 0.3 * j, vib_depth=0.0028, seed=seed_base + ci * 10 + j + 99)
                pos = int(t0 * SR)
                end = min(n, pos + len(pad_l))
                w_l = 0.38 if j % 2 == 0 else 0.25
                w_r = 0.25 if j % 2 == 0 else 0.38
                left[pos:end] += pad_l[: end - pos] * w_l
                right[pos:end] += pad_r[: end - pos] * w_r
        for mi, (nn, t0, mdur) in enumerate(motif_times):
            pn = felt_piano_note(NOTES[nn], mdur, detune_cents=dark_detune * (1.0 if mi % 2 else 0.3), flutter=0.0025 if dark_detune != 0 else 0.0, seed=seed_base + 500 + mi)
            pos = int(t0 * SR)
            end = min(n, pos + len(pn))
            pan = 0.45 + 0.1 * (mi % 3)
            left[pos:end] += pn[: end - pos] * pan
            right[pos:end] += pn[: end - pos] * (1.0 - pan) * 0.95
        left = add_simple_reverb(left, 0.48)
        right = add_simple_reverb(right, 0.48)
        stereo = np.stack([left, right], axis=1)
        # Strict silence tail (last 4.5 s fade out + last 1.5 s absolute zero)
        fade_len = int(3.5 * SR)
        zero_len = int(1.5 * SR)
        stereo[-(fade_len + zero_len) : -zero_len] *= np.linspace(1.0, 0.0, fade_len, dtype=np.float32)[:, None]
        stereo[-zero_len:] = 0.0
        return stereo

    # Ending A (Gate, 64s): Cold mist clearing into dawn A-major / D-major lift
    ea = build_ending(
        64.0,
        [
            (0.0, 16.0, ["D3", "A3", "F4"]),
            (14.0, 16.0, ["Bb2", "F3", "D4"]),
            (28.0, 16.0, ["C3", "G3", "E4"]),
            (42.0, 17.5, ["D3", "A3", "Fs4"]),  # Picardy third dawn resolution
        ],
        [
            ("D4", 3.0, 3.8), ("F4", 5.0, 3.5), ("E4", 7.0, 3.5), ("A3", 9.2, 4.5),
            ("D4", 20.0, 3.8), ("F4", 22.0, 3.5), ("E4", 24.0, 3.5), ("A3", 26.5, 4.5),
            ("D4", 44.0, 4.2), ("Fs4", 46.8, 4.5), ("A4", 50.0, 5.5),
        ],
        0.0, 100,
    )
    out = "assets/audio/music/endings/ending_a.ogg"
    save_ogg(ea, ROOT / out, -22.0, -2.0, 22050, 4.5)
    credits.append((out, "Original Python composition: Ending A Gate theme (64s, fades to silence)"))

    # Ending B (Side Door, 68s): Bare winter solitude
    eb = build_ending(
        68.0,
        [
            (0.0, 18.0, ["D3", "A3", "E4"]),
            (16.0, 18.0, ["G2", "D3", "Bb3"]),
            (32.0, 18.0, ["Bb2", "F3", "C4"]),
            (48.0, 15.0, ["D3", "A3"]),
        ],
        [
            ("D4", 4.0, 4.0), ("E4", 6.5, 4.0), ("Bb3", 9.0, 4.5), ("A3", 12.0, 5.0),
            ("D4", 34.0, 4.0), ("F4", 36.8, 4.0), ("E4", 39.5, 4.0), ("A3", 43.0, 5.0),
            ("D4", 51.0, 4.8),
        ],
        -6.0, 200,
    )
    out = "assets/audio/music/endings/ending_b.ogg"
    save_ogg(eb, ROOT / out, -22.0, -2.0, 22050, 4.5)
    credits.append((out, "Original Python composition: Ending B Side Door theme (68s, fades to silence)"))

    # Ending C (Car Escape, 72s): Racing pulse draining into stark desertion
    ec = build_ending(
        72.0,
        [
            (0.0, 18.0, ["D2", "D3", "F3", "A3"]),
            (16.0, 18.0, ["Eb4", "Bb3", "G2"]),
            (34.0, 18.0, ["C3", "G3", "Bb3"]),
            (50.0, 17.0, ["D2", "A2", "D3"]),
        ],
        [
            ("D4", 2.0, 3.0), ("F4", 3.5, 3.0), ("E4", 5.0, 3.0), ("Bb3", 6.8, 3.5), ("A3", 9.0, 4.0),
            ("D4", 22.0, 3.5), ("Eb4", 24.5, 3.5), ("A3", 27.5, 4.5),
            ("D4", 52.0, 4.2), ("A3", 55.5, 5.2),
        ],
        -10.0, 300,
    )
    out = "assets/audio/music/endings/ending_c.ogg"
    save_ogg(ec, ROOT / out, -22.0, -2.0, 22050, 4.5)
    credits.append((out, "Original Python composition: Ending C Car theme (72s, fades to silence)"))

    # Ending D (Police, 72s): Mournful harmonium & bowed grief for the real Nadeem
    ed = build_ending(
        72.0,
        [
            (0.0, 18.0, ["A2", "E3", "C4"]),
            (16.0, 18.0, ["D3", "A3", "F4"]),
            (34.0, 18.0, ["G2", "D3", "Bb3"]),
            (50.0, 17.0, ["D2", "A2", "F3"]),
        ],
        [
            ("D4", 5.0, 4.0), ("F4", 7.8, 4.0), ("E4", 10.6, 4.0), ("Bb3", 13.8, 4.4), ("A3", 17.0, 5.0),
            ("D4", 38.0, 4.0), ("F4", 41.0, 4.0), ("E4", 44.0, 4.0), ("A3", 47.5, 5.0),
            ("F4", 54.0, 4.5), ("E4", 57.5, 5.0),
        ],
        -4.0, 400,
    )
    out = "assets/audio/music/endings/ending_d.ogg"
    save_ogg(ed, ROOT / out, -22.0, -2.0, 22050, 4.5)
    credits.append((out, "Original Python composition: Ending D Police theme (72s, fades to silence)"))

    # Ending E (Caught, 64s): Collapsing sub dissonance & broken 2-note Uncle fragment
    ee = build_ending(
        64.0,
        [
            (0.0, 16.0, ["D2", "Eb4", "A2"]),
            (14.0, 18.0, ["D2", "Bb2", "E3"]),
            (32.0, 16.0, ["D2", "F2", "Bb2"]),
            (46.0, 13.0, ["D2"]),
        ],
        [
            ("D4", 3.0, 4.5), ("Eb4", 6.0, 5.0),
            ("D4", 20.0, 4.5), ("Bb3", 24.0, 5.0),
            ("D4", 42.0, 5.5), ("A3", 47.0, 6.0),
        ],
        -22.0, 500,
    )
    out = "assets/audio/music/endings/ending_e.ogg"
    save_ogg(ee, ROOT / out, -22.0, -2.0, 22050, 4.5)
    credits.append((out, "Original Python composition: Ending E Caught theme (64s, fades to silence)"))

    # Append licenses
    lic_path = ROOT / "docs/ASSET_LICENSES.md"
    cred_path = ROOT / "assets/licenses/GAME_CREDITS.txt"
    ltxt = lic_path.read_text(encoding="utf-8") if lic_path.exists() else ""
    ctxt = cred_path.read_text(encoding="utf-8") if cred_path.exists() else ""
    new_l = [f"| `{rel}` | {note} |" for rel, note in credits if rel not in ltxt]
    new_c = [f"- {rel}: {note}" for rel, note in credits if rel not in ctxt]
    if new_l:
        lic_path.write_text(ltxt.rstrip() + "\n" + "\n".join(new_l) + "\n", encoding="utf-8")
    if new_c:
        cred_path.write_text(ctxt.rstrip() + "\n" + "\n".join(new_c) + "\n", encoding="utf-8")

    print(f"Part 7 music complete: {len(credits)} original music tracks generated.")


if __name__ == "__main__":
    main()
