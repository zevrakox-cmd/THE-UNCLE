#!/usr/bin/env python3
"""Part 4: Synthesize authentic Pakistani soundscape audio assets (CC0/original DSP).

All outputs are mono, 44.1 kHz Ogg Vorbis (q5), mastered to -26 LUFS (beds) or -24 LUFS (events)
with <= -1.5 dBTP and zero harsh peaks so they sit warmly underneath dialogue.
"""
from __future__ import annotations

import json
import math
import pathlib
import random
import subprocess
import sys
import wave
import numpy as np
from scipy.signal import butter, resample_poly, sosfilt

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from revoice_v2 import ROOT, ffmpeg  # noqa: E402

OUT_DIR = ROOT / "assets/audio/pakistani"
TMP_DIR = ROOT / "evidence/tts_cache/_pak_sfx"
SR = 44100


def write_master_ogg(samples: np.ndarray, dst_ogg: pathlib.Path, target_lufs: float = -26.0, loop_fade: bool = True) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    wav_p = TMP_DIR / (dst_ogg.stem + ".wav")
    arr = samples.astype(np.float64)
    if loop_fade:
        # Crossfade 0.4s head/tail for seamless looping without clicks
        xf = min(len(arr) // 6, int(0.4 * SR))
        if xf > 32:
            ramp = np.linspace(0.0, 1.0, xf)
            head = arr[:xf].copy()
            tail = arr[-xf:].copy()
            mid = arr[xf:-xf]
            seam = tail * (1.0 - ramp) + head * ramp
            arr = np.concatenate([mid, seam])
    else:
        fade = min(len(arr) // 8, int(0.05 * SR))
        if fade > 16:
            arr[:fade] *= np.linspace(0.0, 1.0, fade)
            arr[-fade:] *= np.linspace(1.0, 0.0, fade)
    pk = float(np.max(np.abs(arr)))
    if pk > 1e-6:
        arr = arr / pk * 0.70
    pcm = np.clip(arr * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(wav_p), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

    r1 = ffmpeg(["-i", str(wav_p), "-af", f"loudnorm=I={target_lufs}:TP=-1.5:LRA=9:print_format=json", "-f", "null", "-"])
    txt = r1.stderr.decode(errors="replace")
    st = json.loads(txt[txt.rfind("{"):txt.rfind("}") + 1])
    norm = (
        f"loudnorm=I={target_lufs}:TP=-1.5:LRA=9:measured_I={st['input_i']}:"
        f"measured_TP={st['input_tp']}:measured_LRA={st['input_lra']}:"
        f"measured_thresh={st['input_thresh']}:offset={st['target_offset']}:linear=true"
    )
    tmp_ogg = TMP_DIR / dst_ogg.name
    ffmpeg(["-v", "error", "-y", "-i", str(wav_p), "-af", norm, "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", str(tmp_ogg)])
    dst_ogg.write_bytes(tmp_ogg.read_bytes())
    wav_p.unlink(missing_ok=True)
    tmp_ogg.unlink(missing_ok=True)


def make_rickshaw_pass() -> np.ndarray:
    """Two-stroke auto-rickshaw approaching & fading on distant colony street (8.5s)."""
    dur = 8.5
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(101)
    # Doppler distance curve: closest at t=4.2s
    vel_rel = -np.tanh((t - 4.2) * 0.65)
    doppler = 1.0 + 0.14 * vel_rel
    # Two-stroke firing rate rises & eases on gear shift (~28->44->36 Hz * doppler)
    gear_mod = 34.0 + 7.5 * np.sin(2.0 * np.pi * 0.14 * t)
    f_fire = gear_mod * doppler
    phase = 2.0 * np.pi * np.cumsum(f_fire) / SR
    # Sharp asymmetric combustion pulses (classic two-stroke putt-putt!)
    pop = np.maximum(0.0, np.sin(phase)) ** 5.0 - 0.35 * np.maximum(0.0, -np.sin(phase)) ** 3.0
    chug = np.sin(phase * 2.0) * 0.35 + np.sin(phase * 3.0) * 0.18
    mech_noise = sosfilt(butter(2, [180.0, 1400.0], btype="bandpass", fs=SR, output="sos"), rng.standard_normal(len(t)))
    raw = (pop * 0.65 + chug * 0.4 + mech_noise * 0.25)
    # Distance air attenuation & belly envelope
    dist_env = np.exp(-((t - 4.2) ** 2) / (2.0 * 1.95 ** 2))
    raw *= (0.12 + 0.88 * dist_env)
    sos_dist = butter(2, [95.0, 1350.0], btype="bandpass", fs=SR, output="sos")
    return sosfilt(sos_dist, raw)


def make_far_horn() -> np.ndarray:
    """Classic distant Pakistani double peep-peep vehicle horn (2.6s)."""
    dur = 2.6
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    sig = np.zeros_like(t)
    for start, d in [(0.35, 0.19), (0.68, 0.34)]:
        env = np.where((t >= start) & (t <= start + d), 1.0, 0.0)
        # Smooth attack/decay
        attack = np.clip((t - start) / 0.018, 0.0, 1.0)
        decay = np.clip((start + d - t) / 0.035, 0.0, 1.0)
        e = env * attack * decay
        h = (
            0.55 * np.sin(2.0 * np.pi * 415.0 * t)
            + 0.45 * np.sin(2.0 * np.pi * 523.0 * t)
            + 0.28 * np.sin(2.0 * np.pi * 830.0 * t)
            + 0.22 * np.sin(2.0 * np.pi * 1046.0 * t)
        )
        sig += h * e
    # Simple distant wall echo + air LPF
    delay = int(0.11 * SR)
    echo = np.zeros_like(sig)
    echo[delay:] = sig[:-delay] * 0.32
    out = sig + echo
    return sosfilt(butter(2, [280.0, 2200.0], btype="bandpass", fs=SR, output="sos"), out)


def make_street_dogs_far() -> np.ndarray:
    """Far-off street dogs barking in call-and-response across compound alleys (6.0s)."""
    dur = 6.0
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(202)
    sig = np.zeros_like(t)
    barks = [
        (0.45, 0.22, 340.0, 1.0),
        (0.82, 0.19, 365.0, 0.9),
        (1.22, 0.24, 330.0, 0.85),
        (2.80, 0.26, 260.0, 0.58),  # deeper second dog further away
        (3.25, 0.23, 275.0, 0.62),
        (4.55, 0.20, 350.0, 0.75),
    ]
    for st, bd, pitch0, amp in barks:
        idx0 = int(st * SR)
        bn = int(bd * SR)
        bt = np.linspace(0.0, bd, bn, endpoint=False)
        # Bark pitch arches up then falls sharply
        f0 = pitch0 * (1.0 + 0.38 * np.sin(np.pi * (bt / bd) ** 0.7))
        ph = 2.0 * np.pi * np.cumsum(f0) / SR
        glottal = np.sin(ph) + 0.6 * np.sin(2.0 * ph) + 0.35 * np.sin(3.0 * ph) + 0.2 * np.sin(4.0 * ph)
        noise = rng.standard_normal(bn) * 0.25
        env = (np.sin(np.pi * bt / bd) ** 0.8) * np.exp(-bt * 2.5)
        bark_wave = (glottal + noise) * env * amp
        # Formant shaping around 550-1200 Hz
        bark_wave = sosfilt(butter(2, [320.0, 1450.0], btype="bandpass", fs=SR, output="sos"), bark_wave)
        end = min(len(sig), idx0 + bn)
        sig[idx0:end] += bark_wave[:end - idx0]
    # Distant outdoor echo
    d1, d2 = int(0.09 * SR), int(0.19 * SR)
    out = sig.copy()
    out[d1:] += sig[:-d1] * 0.28
    out[d2:] += sig[:-d2] * 0.14
    return sosfilt(butter(2, [220.0, 1600.0], btype="bandpass", fs=SR, output="sos"), out)


def make_neighbour_generator() -> np.ndarray:
    """Neighbour's distant backup generator during load-shedding blackout (12.0s seamless)."""
    dur = 12.0
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(303)
    # 25 Hz firing pulse + 50 Hz alternator hum + slow load governor flutter
    flutter = 1.0 + 0.015 * np.sin(2.0 * np.pi * 0.5 * t)
    ph = 2.0 * np.pi * 25.0 * np.cumsum(flutter) / SR
    engine = (
        0.55 * np.sin(ph * 2.0)        # 50 Hz
        + 0.40 * np.sin(ph * 4.0)      # 100 Hz
        + 0.22 * np.sin(ph)            # 25 Hz thump
        + 0.14 * np.sin(ph * 6.0)      # 150 Hz
    )
    grit = sosfilt(butter(2, [80.0, 380.0], btype="bandpass", fs=SR, output="sos"), rng.standard_normal(len(t)))
    raw = engine + grit * 0.45
    return sosfilt(butter(2, [40.0, 420.0], btype="bandpass", fs=SR, output="sos"), raw)


def make_shop_radio_chatter() -> np.ndarray:
    """Small AM shop counter radio playing faint, indistinct Urdu chatter (no real station, no lyrics)."""
    dur = 14.0
    n_tot = int(SR * dur)
    rng = np.random.default_rng(404)
    # Harvest our own local TTS syllables/segments from tts_cache to ensure genuine Urdu vocal tract formants,
    # then time-slice into short overlapping micro-phrases and heavily AM-radio filter so words are indistinct murmur.
    src_clips = list((ROOT / "evidence/tts_cache/deepgram").rglob("*.wav"))[:18]
    rng.shuffle(src_clips)
    canvas = np.zeros(n_tot, dtype=np.float64)
    cursor = 0
    import soundfile as sf
    while cursor < n_tot - SR // 2 and src_clips:
        p = src_clips[rng.integers(0, len(src_clips))]
        a, sr = sf.read(p, dtype="float32", always_2d=True)
        m = a.mean(axis=1).astype(np.float64)
        if sr != SR:
            m = resample_poly(m, SR, sr)
        if len(m) < SR:
            continue
        # Reverse + pitch shift subtly (0.92..1.08) + chop 0.35-0.85s bursts so it is 100% unintelligible Murmur
        burst_len = int(rng.uniform(0.35, 0.85) * SR)
        off = int(rng.integers(0, max(1, len(m) - burst_len - 100)))
        seg = m[off:off + burst_len][::-1].copy()
        fade = int(0.03 * SR)
        seg[:fade] *= np.linspace(0.0, 1.0, fade)
        seg[-fade:] *= np.linspace(1.0, 0.0, fade)
        seg /= max(float(np.std(seg)), 1e-5)
        end = min(n_tot, cursor + len(seg))
        canvas[cursor:end] += seg[:end - cursor]
        cursor += burst_len + int(rng.uniform(0.08, 0.35) * SR)

    # Small transistor AM radio EQ (550-2400 Hz tinny speaker + mild static hiss)
    static = rng.standard_normal(n_tot) * 0.08
    radio_raw = canvas * 0.75 + static
    return sosfilt(butter(2, [520.0, 2350.0], btype="bandpass", fs=SR, output="sos"), radio_raw)


def make_ceiling_fan() -> np.ndarray:
    """Authentic bedroom/shop ceiling fan loop (rhythmic 4.6 Hz blade chop + soft 50 Hz motor hum)."""
    dur = 10.0
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(505)
    # Exact integer number of cycles in 10s for seamless looping (46 cycles = 4.6 Hz)
    blade_lfo = 0.65 + 0.35 * np.sin(2.0 * np.pi * 4.6 * t)
    wind_wash = sosfilt(butter(2, [110.0, 720.0], btype="bandpass", fs=SR, output="sos"), rng.standard_normal(len(t)))
    motor = 0.22 * np.sin(2.0 * np.pi * 50.0 * t) + 0.14 * np.sin(2.0 * np.pi * 100.0 * t) + 0.06 * np.sin(2.0 * np.pi * 150.0 * t)
    return wind_wash * blade_lfo * 0.85 + motor * 0.55


def make_water_tank_pump() -> np.ndarray:
    """Domestic water tank tullu pump starting once at night (9.0s one-shot)."""
    dur = 9.0
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(606)
    # Relay click at 0.2s & 8.4s, spin-up 0.2..1.0s, steady centrifugal hum + pipe rush 1.0..8.3s
    rpm = 50.0 * np.clip((t - 0.2) / 0.7, 0.15, 1.0) * np.where(t > 8.3, np.maximum(0.1, 1.0 - (t - 8.3) / 0.5), 1.0)
    ph = 2.0 * np.pi * np.cumsum(rpm) / SR
    hum = 0.45 * np.sin(ph) + 0.38 * np.sin(2.0 * ph) + 0.22 * np.sin(3.0 * ph) + 0.15 * np.sin(4.0 * ph)
    rush = sosfilt(butter(2, [280.0, 1800.0], btype="bandpass", fs=SR, output="sos"), rng.standard_normal(len(t)))
    env = np.clip((t - 0.2) / 0.35, 0.0, 1.0) * np.clip((8.6 - t) / 0.4, 0.0, 1.0)
    click1 = np.exp(-((t - 0.18) / 0.008) ** 2) * np.sin(2.0 * np.pi * 1100.0 * t) * 0.6
    click2 = np.exp(-((t - 8.35) / 0.008) ** 2) * np.sin(2.0 * np.pi * 950.0 * t) * 0.5
    raw = (hum * 0.65 + rush * 0.35) * env + click1 + click2
    return sosfilt(butter(2, [45.0, 2200.0], btype="bandpass", fs=SR, output="sos"), raw)


def make_dawn_birds() -> np.ndarray:
    """Morning crows (kawwa) and mynas waking in gulshan colony trees (14.0s bed)."""
    dur = 14.0
    n_tot = int(SR * dur)
    rng = np.random.default_rng(707)
    sig = np.zeros(n_tot, dtype=np.float64)

    # 1. House crow calls (kaaa-kaaa): gravelly nasal caw bursts ~850-1500 Hz
    crow_times = [0.6, 1.15, 4.2, 4.7, 8.9, 9.45, 9.95, 12.1]
    for ct in crow_times:
        cd = rng.uniform(0.28, 0.38)
        cn = int(cd * SR)
        idx0 = int(ct * SR)
        bt = np.linspace(0.0, cd, cn, endpoint=False)
        # Nasal pulsing fundamental ~210 Hz -> 165 Hz with harmonic buzz
        f0 = 225.0 - 55.0 * (bt / cd) ** 1.3 + 12.0 * np.sin(2.0 * np.pi * 38.0 * bt)
        ph = 2.0 * np.pi * np.cumsum(f0) / SR
        caw = np.sin(ph) + 0.8 * np.sin(3.0 * ph) + 0.7 * np.sin(5.0 * ph) + 0.5 * np.sin(7.0 * ph)
        caw = sosfilt(butter(2, [750.0, 1950.0], btype="bandpass", fs=SR, output="sos"), caw + rng.standard_normal(cn) * 0.15)
        env = np.sin(np.pi * bt / cd) ** 0.7
        end = min(n_tot, idx0 + cn)
        sig[idx0:end] += caw[:end - idx0] * env * 0.55

    # 2. Common Myna morning warbles & bright chirps (~1900-4400 Hz)
    myna_starts = [2.1, 2.35, 2.75, 5.8, 6.05, 6.45, 10.6, 10.85, 11.2, 13.0]
    for mt in myna_starts:
        md = rng.uniform(0.11, 0.19)
        mn = int(md * SR)
        idx0 = int(mt * SR)
        bt = np.linspace(0.0, md, mn, endpoint=False)
        f_base = rng.uniform(2100.0, 3400.0)
        f_sweep = f_base + rng.uniform(450.0, 950.0) * np.sin(2.0 * np.pi * (rng.uniform(2.0, 4.0) * bt / md))
        ph = 2.0 * np.pi * np.cumsum(f_sweep) / SR
        chirp = (np.sin(ph) + 0.35 * np.sin(2.0 * ph)) * (np.sin(np.pi * bt / md) ** 0.9)
        end = min(n_tot, idx0 + mn)
        sig[idx0:end] += chirp[:end - idx0] * 0.38

    # Gentle morning leaf air floor
    air = sosfilt(butter(2, [350.0, 3200.0], btype="bandpass", fs=SR, output="sos"), rng.standard_normal(n_tot)) * 0.04
    return sig + air


def main() -> None:
    write_master_ogg(make_rickshaw_pass(), OUT_DIR / "rickshaw_pass.ogg", target_lufs=-24.0, loop_fade=False)
    write_master_ogg(make_far_horn(), OUT_DIR / "far_horn.ogg", target_lufs=-24.0, loop_fade=False)
    write_master_ogg(make_street_dogs_far(), OUT_DIR / "street_dogs_far.ogg", target_lufs=-24.0, loop_fade=False)
    write_master_ogg(make_neighbour_generator(), OUT_DIR / "neighbour_generator_loop.ogg", target_lufs=-26.0, loop_fade=True)
    write_master_ogg(make_shop_radio_chatter(), OUT_DIR / "shop_radio_chatter_loop.ogg", target_lufs=-26.0, loop_fade=True)
    write_master_ogg(make_ceiling_fan(), OUT_DIR / "ceiling_fan_loop.ogg", target_lufs=-26.0, loop_fade=True)
    write_master_ogg(make_water_tank_pump(), OUT_DIR / "water_tank_pump.ogg", target_lufs=-24.0, loop_fade=False)
    write_master_ogg(make_dawn_birds(), OUT_DIR / "dawn_birds_pak.ogg", target_lufs=-26.0, loop_fade=True)
    print("Generated 8 Pakistani soundscape assets under assets/audio/pakistani/")


if __name__ == "__main__":
    main()
