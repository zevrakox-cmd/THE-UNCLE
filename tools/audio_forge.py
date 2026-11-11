#!/usr/bin/env python3
"""audio_forge: offline DSP that rebuilds the game's procedural audio at higher quality.

The original in-engine generators produced harsh white-noise ambiences (spectral centroid ~5.5 kHz), a clipped intro theme
(50 % of samples at full scale), and thin synth music. This tool renders replacements with proper filtering, detuned pads,
FM bells, synthetic-room reverb and seamless loops, and writes them as AudioStreamWAV .tres files with the SAME names, so
audio_manager.gd (which only generates a stream when the file is missing) picks them up unchanged.

    python tools/audio_forge.py            # render everything
    python tools/audio_forge.py music      # only music
    python tools/audio_forge.py amb sfx    # groups: music, amb, weather, steps, sfx, fix
Audit the result with: python tools/audio_audit.py assets/audio
"""
import base64, os, sys, re, glob
import numpy as np
from scipy import signal as sg

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUD = os.path.join(ROOT, "assets", "audio")
SR = 32000
RNG = np.random.default_rng(20261110)


# ---------------------------------------------------------------- io
def write_tres(rel, x, sr=SR, loop=False, peak=0.88):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) + 1e-12
    x = x / m * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype('<i2').tobytes()
    path = os.path.join(AUD, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    s = '[gd_resource type="AudioStreamWAV" format=4]\n\n[resource]\n'
    s += 'data = PackedByteArray("%s")\n' % base64.b64encode(pcm).decode()
    s += 'format = 1\n'
    if loop:
        s += 'loop_mode = 1\nloop_end = %d\n' % len(x)
    s += 'mix_rate = %d\n' % sr
    open(path, 'w', encoding='utf-8', newline='\n').write(s)
    print("  wrote %-34s %5.1fs %s" % (rel, len(x) / sr, "loop" if loop else ""))


# ---------------------------------------------------------------- dsp helpers
def t_(dur, sr=SR): return np.arange(int(dur * sr)) / sr
def lp(x, fc, sr=SR, order=3): return sg.sosfilt(sg.butter(order, min(fc, sr * 0.45), 'low', fs=sr, output='sos'), x)
def hp(x, fc, sr=SR, order=2): return sg.sosfilt(sg.butter(order, fc, 'high', fs=sr, output='sos'), x)
def bp(x, lo, hi, sr=SR, order=2): return sg.sosfilt(sg.butter(order, [lo, min(hi, sr * 0.45)], 'band', fs=sr, output='sos'), x)
def white(n): return RNG.standard_normal(n)
def pink(n):
    f = np.fft.rfftfreq(n); f[0] = 1
    X = np.fft.rfft(white(n)) / np.sqrt(f)
    X[0] = 0
    y = np.fft.irfft(X, n); return y / (np.std(y) + 1e-9)
def brown(n):
    y = np.cumsum(white(n)); y -= np.linspace(y[0], y[-1], n); return y / (np.std(y) + 1e-9)
def norm(x): return x / (np.max(np.abs(x)) + 1e-12)
def fade(x, a=0.01, b=0.01, sr=SR):
    x = x.copy(); na, nb = int(a * sr), int(b * sr)
    if na: x[:na] *= np.linspace(0, 1, na)
    if nb: x[-nb:] *= np.linspace(1, 0, nb)
    return x
def midi(n): return 440.0 * 2 ** ((n - 69) / 12.0)
def lfo(t, f, depth=1.0, phase=0.0): return 0.5 + 0.5 * depth * np.sin(2 * np.pi * f * t + phase) - 0.5 * (depth - 1) * 0 if depth <= 1 else np.sin(2 * np.pi * f * t + phase)

def reverb(x, sr=SR, t60=2.6, wet=0.3, pre=0.02, damp=4500):
    n = int(t60 * sr)
    tt = np.arange(n) / sr
    ir = white(n) * np.exp(-6.9 * tt / t60)
    ir = lp(ir, damp, sr, 2)
    ir[:int(pre * sr)] = 0
    for d, g in [(0.013, .5), (0.021, .42), (0.034, .35), (0.047, .28)]:   # early reflections
        ir[int(d * sr)] += g * 3
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    y = sg.fftconvolve(x, ir)[:len(x) + n]
    y = y / (np.std(y) + 1e-9) * np.std(x)
    out = np.zeros(len(y)); out[:len(x)] += x * (1 - wet); out += y * wet
    return out

def loopify(x, xf=2.0, sr=SR):
    """Render with a tail longer than the loop; fold the tail onto the head with an equal-power crossfade."""
    n = int(xf * sr)
    body, tail = x[:-n], x[-n:]
    ramp = np.linspace(0, 1, n)
    body = body.copy()
    body[:n] = body[:n] * np.sin(ramp * np.pi / 2) + tail * np.cos(ramp * np.pi / 2)
    return body

def saw_voice(f, t, nh=14, detune_cents=(-7, 0, 6)):
    y = np.zeros_like(t)
    for c in detune_cents:
        ff = f * 2 ** (c / 1200.0)
        ph = 2 * np.pi * np.cumsum(np.full_like(t, ff)) / SR + RNG.uniform(0, 6.28)
        for k in range(1, nh + 1):
            if ff * k > 6000: break
            y += np.sin(k * ph) / k
    return y / len(detune_cents)

def bell(f, dur, ratio=3.5, idx=2.2, tau=1.2, sr=SR):
    t = t_(dur, sr)
    return np.sin(2 * np.pi * f * t + idx * np.exp(-t / (tau * 0.4)) * np.sin(2 * np.pi * f * ratio * t)) * np.exp(-t / tau)

def epiano(f, dur, sr=SR):
    t = t_(dur, sr)
    return (np.sin(2 * np.pi * f * t + 1.4 * np.exp(-t / 0.25) * np.sin(2 * np.pi * f * t)) * np.exp(-t / 1.6)
            + 0.25 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.5))

def place(buf, x, at, sr=SR, gain=1.0):
    i = int(at * sr); j = min(len(buf), i + len(x))
    if i < len(buf): buf[i:j] += x[:j - i] * gain

def pad_chord(notes, dur, cutoff=(500, 1400), sweep_hz=0.05, gain=1.0):
    t = t_(dur)
    y = sum(saw_voice(midi(n), t) for n in notes) / len(notes)
    a, b = lp(y, cutoff[0]), lp(y, cutoff[1])
    m = (0.5 + 0.5 * np.sin(2 * np.pi * sweep_hz * t))
    z = a * (1 - m) + b * m
    env = np.minimum(1, np.minimum(t / (dur * 0.35), (dur - t) / (dur * 0.35)))
    return z * env * gain

def sub_drone(f, dur, trem=0.08, depth=0.25):
    t = t_(dur)
    return np.sin(2 * np.pi * f * t) * (1 - depth + depth * np.sin(2 * np.pi * trem * t)) + 0.3 * np.sin(2 * np.pi * 2 * f * t + 0.3)


# ---------------------------------------------------------------- music
def render_music(dur, key, chords, melody=None, pulse=None, dread=0.0, pad_gain=1.0, bells=0.0, wet=0.35, seed=0):
    """key: midi root; chords: list of (offsets list, seconds); melody: (scale_offsets, density, octave)"""
    r = np.random.default_rng(seed + 11)
    total = dur + 3.0
    buf = np.zeros(int(total * SR) + SR * 4)
    at = 0.0
    while at < total:
        for offs, secs in chords:
            notes = [key + o for o in offs]
            place(buf, pad_chord(notes, secs + 3.0, sweep_hz=0.04 + 0.02 * r.random(), cutoff=(450 + 250 * dread, 1300 + 900 * dread)), at, gain=0.5 * pad_gain)
            at += secs
            if at >= total: break
    t = t_(total + 4)
    place(buf, sub_drone(midi(key - 24), total + 3.0), 0, gain=0.55)
    if dread > 0:   # unsettling beating partial a semitone-and-a-bit above the root, slowly breathing
        beat = np.sin(2 * np.pi * midi(key - 12 + 1) * t[:int(total * SR)]) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * t[:int(total * SR)]))
        place(buf, lp(beat, 900), 0, gain=0.12 * dread)
    if melody is not None:
        scale, density, octv = melody
        tt = 2.0
        while tt < total - 2:
            note = key + octv * 12 + scale[r.integers(len(scale))]
            place(buf, bell(midi(note), 4.0, tau=1.6) * 0.5 if bells else epiano(midi(note), 4.0) * 0.5, tt, gain=0.5)
            tt += r.choice([2.0, 3.0, 4.5, 6.0]) / max(density, 0.2)
    if pulse is not None:
        bpm, accent = pulse
        step = 60.0 / bpm
        k = 0.0
        while k < total - 1:
            tt = t_(0.35)
            kick = np.sin(2 * np.pi * (48 + 60 * np.exp(-tt / 0.04)) * tt) * np.exp(-tt / 0.14)
            place(buf, kick, k, gain=0.9 * (1.0 if int(k / step) % 4 == 0 else 0.55) * accent)
            if int(k / step) % 2 == 1:
                place(buf, bp(white(len(tt)), 2500, 7000) * np.exp(-tt / 0.03) * 0.25, k + step * 0.5, gain=accent * 0.5)
            k += step
    y = buf[:int(total * SR)]
    y = reverb(y, t60=3.0, wet=wet)[:int(total * SR)]
    y = loopify(y, 3.0)[:int(dur * SR)]
    return hp(y, 28) * 1.0

MINOR = [0, 3, 7, 10]
def gen_music():
    print("music:")
    am = (45, [([0, 7, 12, 15], 8), ([-4, 3, 8, 12], 8), ([-2, 5, 10, 14], 8), ([-5, 2, 7, 11], 8)])   # Am - F - G - E-ish
    write_tres("music/menu_theme.tres", render_music(32, 57, am[1], melody=([0, 3, 7, 10, 12, 15], 0.9, 1), bells=1.0, dread=0.0, wet=0.4, seed=1), loop=True)
    dm = [([0, 7, 12, 15], 9), ([-2, 5, 9, 12], 9), ([-4, 3, 7, 12], 9), ([-7, 0, 5, 9], 9)]
    write_tres("music/intro_theme.tres", render_music(45, 50, dm, melody=([0, 2, 3, 7, 10], 0.7, 1), bells=0.0, dread=0.0, wet=0.42, seed=2), loop=True)
    a1 = [([0, 7, 14], 10), ([-5, 2, 10], 10), ([-2, 5, 12], 10)]
    write_tres("music/act1_theme.tres", render_music(60, 45, a1, melody=([0, 3, 7, 10], 0.45, 2), bells=1.0, dread=0.15, wet=0.5, seed=3), loop=True)
    a2 = [([0, 6, 13], 8), ([1, 7, 12], 8), ([-1, 5, 11], 8), ([0, 7, 13], 8)]
    write_tres("music/act2_theme.tres", render_music(60, 43, a2, melody=([0, 1, 6, 7], 0.35, 2), bells=1.0, dread=0.8, pad_gain=0.9, wet=0.45, seed=4), loop=True)
    a3 = [([0, 7, 12], 8), ([-1, 6, 12], 8), ([0, 7, 13], 8), ([-2, 5, 12], 8)]
    write_tres("music/act3_theme.tres", render_music(60, 43, a3, pulse=(96, 1.0), dread=0.9, pad_gain=0.8, wet=0.35, seed=5), loop=True)
    a4 = [([0, 7, 12, 15], 8), ([5, 12, 17, 20], 8), ([3, 10, 15, 19], 8), ([-2, 5, 10, 17], 8)]
    write_tres("music/act4_theme.tres", render_music(60, 45, a4, pulse=(112, 1.1), dread=1.0, pad_gain=1.1, wet=0.35, seed=6), loop=True)
    ea = [([0, 4, 7, 12], 8), ([5, 9, 12, 16], 8), ([7, 11, 14, 19], 8), ([0, 4, 7, 12], 8)]
    write_tres("music/ending_a_theme.tres", render_music(32, 57, ea, melody=([0, 4, 7, 9, 12], 0.8, 1), bells=1.0, wet=0.5, seed=7), loop=True)
    write_tres("music/ending_b_theme.tres", render_music(20, 50, dm[:2], melody=([0, 3, 7], 0.5, 1), bells=0.0, dread=0.2, wet=0.5, seed=8), loop=True)
    write_tres("music/ending_c_theme.tres", render_music(20, 52, [([0, 7, 12], 10), ([2, 9, 14], 10)], melody=([0, 2, 7, 9], 0.6, 1), bells=1.0, wet=0.5, seed=9), loop=True)
    write_tres("music/ending_d_theme.tres", render_music(20, 48, [([0, 7, 10, 15], 10), ([-2, 5, 10, 14], 10)], melody=([0, 3, 7, 10], 0.5, 1), bells=0.0, wet=0.5, seed=10), loop=True)
    # dynamic tension layers (volume-ridden by tension_manager)
    t = t_(33)
    drone = (sub_drone(midi(33), 33, 0.05, 0.3) + 0.5 * lp(saw_voice(midi(45), t), 380))
    write_tres("music/calm_drone.tres", loopify(lp(drone, 900), 3)[:30 * SR], loop=True)
    tense = lp(saw_voice(midi(43), t) + 0.8 * saw_voice(midi(43) * 2 ** (1 / 12), t), 700) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.31 * t))
    write_tres("music/tense_hum.tres", loopify(tense, 3)[:30 * SR], loop=True)
    strings = lp(saw_voice(midi(69), t, 10) + saw_voice(midi(70), t, 10) + saw_voice(midi(76), t, 10), 3400) * (0.55 + 0.45 * np.sin(2 * np.pi * 6.2 * t + 1.0 * np.sin(2 * np.pi * 0.2 * t))) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.11 * t))
    write_tres("music/panic_strings.tres", loopify(reverb(strings, wet=0.3)[:len(t)], 3)[:30 * SR], loop=True)
    write_tres("music/dyn/breath_drone.tres", loopify(lp(brown(len(t)) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.22 * t)) + 0.5 * sub_drone(midi(36), 33), 500), 3)[:30 * SR], loop=True)
    glass = sum(np.sin(2 * np.pi * midi(n) * t + i) * (0.5 + 0.5 * np.sin(2 * np.pi * (0.07 + 0.03 * i) * t + i)) for i, n in enumerate([81, 84, 88, 91]))
    write_tres("music/dyn/glass_choir.tres", loopify(reverb(lp(glass, 5000), wet=0.5)[:len(t)], 3)[:30 * SR], loop=True)
    pulse = np.zeros(len(t)); beat = 60 / 62
    for k in np.arange(0, 33, beat):
        tt = t_(0.5); place(pulse, np.sin(2 * np.pi * (45 + 40 * np.exp(-tt / 0.05)) * tt) * np.exp(-tt / 0.2), k)
    write_tres("music/dyn/pulse_pad.tres", loopify(lp(pulse, 300) + 0.4 * lp(saw_voice(midi(38), t), 500), 3)[:30 * SR], loop=True)
    # one-shot music spike
    tt = t_(1.2); sw = np.sin(2 * np.pi * (80 + 40 * tt) * tt) * np.exp(-tt / 0.6) + lp(white(len(tt)), 1800) * np.exp(-tt / 0.25) * 0.5
    write_tres("music/stinger_music.tres", fade(sw, 0.004, 0.2))


# ---------------------------------------------------------------- ambience / weather
def rain(dur, density, brightness, seed_gain=1.0):
    n = int(dur * SR)
    base = pink(n)
    wash = bp(base, 350, brightness) * 1.0
    drops = np.zeros(n)
    for _ in range(int(dur * density)):
        i = RNG.integers(0, n - 1200); d = bell(RNG.uniform(1800, 5200), 0.03, 1.5, 1.0, 0.008)
        drops[i:i + len(d)] += d * RNG.uniform(0.05, 0.25)
    return norm(lp(wash, brightness) + 0.5 * drops * seed_gain)

def wind(dur, gust_hz, lo, hi, body=1.0):
    n = int(dur * SR); t = t_(dur)
    g = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(2 * np.pi * gust_hz * t + 1.3 * np.sin(2 * np.pi * gust_hz * 0.37 * t)))
    y = bp(pink(n), lo, hi) * g
    y += 0.4 * body * lp(brown(n), 160) * g
    return norm(y)

def gen_ambience():
    print("ambience:")
    write_tres("amb_rain_roof.tres", loopify(rain(32, 90, 4200), 2)[:30 * SR], loop=True)
    write_tres("amb_rain_window.tres", loopify(rain(26, 40, 2600), 2)[:24 * SR], loop=True)
    write_tres("amb_wind_trees.tres", loopify(wind(24, 0.11, 180, 1800), 2)[:22 * SR], loop=True)
    write_tres("amb_wind_chimney.tres", loopify(wind(32, 0.07, 120, 900, 1.4), 2)[:30 * SR], loop=True)
    write_tres("wind.tres", loopify(wind(32, 0.09, 150, 1400), 2)[:30 * SR], loop=True)
    t = t_(20)
    hum = sum(np.sin(2 * np.pi * 60 * k * t + k) / k ** 1.3 for k in range(1, 7)) * (0.9 + 0.1 * np.sin(2 * np.pi * 0.4 * t))
    write_tres("amb_electric_hum.tres", loopify(lp(hum, 700) + 0.05 * lp(pink(len(t)), 1200), 2)[:18 * SR], loop=True)
    t = t_(18)
    fan = lp(pink(len(t)), 900) * (0.7 + 0.3 * np.sin(2 * np.pi * 3.0 * t)) + 0.3 * lp(brown(len(t)), 220)
    write_tres("amb_fan_hum.tres", loopify(fan, 2)[:16 * SR], loop=True)
    t = t_(20)
    fridge = lp(sum(np.sin(2 * np.pi * 50 * k * t) / k for k in range(1, 5)), 380) + 0.25 * lp(pink(len(t)), 600)
    fridge *= (0.8 + 0.2 * np.sin(2 * np.pi * 0.09 * t))
    write_tres("amb_fridge_drone.tres", loopify(fridge, 2)[:18 * SR], loop=True)
    t = t_(22); n = len(t)
    pipes = lp(pink(n), 500) * 0.4
    for _ in range(9):
        place(pipes, bell(RNG.uniform(150, 420), 0.5, 2.2, 1.4, 0.18) * RNG.uniform(0.3, 0.8), RNG.uniform(0, 20))
    write_tres("amb_pipes_rattle.tres", loopify(reverb(pipes, wet=0.3)[:n], 2)[:20 * SR], loop=True)
    t = t_(22)
    stream = bp(pink(len(t)), 300, 3200) * (0.7 + 0.3 * lp(white(len(t)), 8))
    write_tres("amb_water_stream.tres", loopify(norm(stream), 2)[:20 * SR], loop=True)
    chimes = np.zeros(int(14 * SR))
    for k in range(10):
        place(chimes, bell(midi(RNG.choice([84, 86, 89, 91, 93])), 3.0, 3.76, 0.8, 1.4) * 0.5, RNG.uniform(0, 11))
    write_tres("amb_wind_chimes.tres", loopify(reverb(chimes, wet=0.3)[:len(chimes)], 2)[:12 * SR], loop=True)
    for name, secs in (("amb_clock_hall", 5.5), ("amb_clock_kitchen", 7.0), ("amb_clock_parlor", 6.2), ("amb_clock_grandma", 5.0)):
        buf = np.zeros(int(secs * SR)); tick = lp(white(int(0.02 * SR)), 3000) * np.exp(-t_(0.02) / 0.004)
        tick += 0.7 * np.sin(2 * np.pi * 900 * t_(0.02)) * np.exp(-t_(0.02) / 0.006)
        for k in range(int(secs)):
            place(buf, tick, k + 0.0, gain=1.0 if k % 2 == 0 else 0.8)
        write_tres(name + ".tres", reverb(buf, wet=0.15, t60=0.8)[:len(buf)], loop=True)
    print("weather:")
    write_tres("weather_rain_heavy.tres", loopify(rain(6, 260, 5200), 1)[:4 * SR], loop=True)
    write_tres("weather_rain_light.tres", loopify(rain(6, 60, 3600), 1)[:4 * SR], loop=True)
    write_tres("weather_snow.tres", loopify(wind(8, 0.2, 300, 1100, 0.6) * 0.6, 1)[:6 * SR], loop=True)
    write_tres("weather_fog.tres", loopify(lp(pink(10 * SR), 900) * 0.6 + sub_drone(midi(36), 10) * 0.2, 2)[:8 * SR], loop=True)
    write_tres("weather_leaves.tres", loopify(bp(pink(5 * SR), 800, 4200) * (0.4 + 0.6 * np.abs(lp(white(5 * SR), 12))), 1)[:3 * SR], loop=True)
    write_tres("weather_wind_storm.tres", loopify(wind(8, 0.25, 120, 2600, 1.2), 1)[:6 * SR], loop=True)
    tt = t_(2.6)
    thunder = lp(brown(len(tt)), 220) * np.exp(-tt / 0.9) * (1 + 1.5 * np.exp(-((tt - 0.05) / 0.04) ** 2)) + 0.4 * lp(white(len(tt)), 1200) * np.exp(-tt / 0.12)
    write_tres("weather_thunder.tres", fade(reverb(thunder, wet=0.35)[:len(tt)], 0.003, 0.4))


# ---------------------------------------------------------------- footsteps + sfx
def step(kind):
    dur = 0.3; t = t_(dur); n = len(t)
    if kind == "wood":   body = np.sin(2 * np.pi * (95 + 80 * np.exp(-t / 0.03)) * t) * np.exp(-t / 0.06); click = bp(white(n), 700, 2600) * np.exp(-t / 0.012)
    elif kind == "tile": body = np.sin(2 * np.pi * (140 + 90 * np.exp(-t / 0.02)) * t) * np.exp(-t / 0.04); click = bp(white(n), 1500, 5500) * np.exp(-t / 0.008)
    elif kind == "carpet": body = np.sin(2 * np.pi * (70 + 40 * np.exp(-t / 0.03)) * t) * np.exp(-t / 0.05); click = lp(white(n), 600) * np.exp(-t / 0.02)
    else:                body = np.sin(2 * np.pi * (85 + 70 * np.exp(-t / 0.03)) * t) * np.exp(-t / 0.055); click = bp(white(n), 500, 3200) * np.exp(-t / 0.014)
    return norm(fade(body * 0.9 + click * 0.45, 0.001, 0.06))

def gen_steps_sfx():
    print("steps / sfx:")
    for nm, kind in (("footstep", "stone"), ("footstep_b", "wood"), ("footstep_wood", "wood"), ("footstep_tile", "tile"), ("footstep_carpet", "carpet")):
        write_tres(nm + ".tres", step(kind), sr=SR, peak=0.8)
    # metal clank (bell cluster + noise tick), no clipping
    t = t_(0.9)
    cl = sum(bell(f, 0.9, 2.76, 1.2, 0.12 + 0.05 * i) for i, f in enumerate([410, 667, 1013, 1620])) + bp(white(len(t)), 1500, 6000) * np.exp(-t / 0.01)
    write_tres("sfx/metal_clank.tres", fade(cl, 0.001, 0.15), peak=0.8)
    # clock chime / stingers that used to clip
    ch = sum(bell(f, 2.2, 2.0, 0.6, 0.9) for f in (523, 659, 784)) * 0.5
    write_tres("stinger_clock_chime.tres", fade(reverb(ch, wet=0.3)[:len(ch)], 0.002, 0.3), peak=0.85)
    tt = t_(0.5); hs = (np.sin(2 * np.pi * 52 * tt) * np.exp(-tt / 0.18) + 0.5 * np.sin(2 * np.pi * 40 * tt) * np.exp(-tt / 0.3))
    write_tres("stinger_heart_stop.tres", fade(hs, 0.003, 0.1), peak=0.85)
    tt = t_(0.9); ph = 0
    ring = (np.sin(2 * np.pi * 440 * tt) + np.sin(2 * np.pi * 480 * tt)) * (np.sin(2 * np.pi * 20 * tt) > 0) * 0.5
    write_tres("stinger_phone_ring_loud.tres", fade(lp(ring, 3200), 0.003, 0.05), peak=0.85)
    tt = t_(0.35); dr = bell(1500, 0.35, 1.4, 0.8, 0.07) + 0.4 * bell(2300, 0.35, 1.2, 0.5, 0.05)
    write_tres("stinger_drip_2.tres", fade(dr, 0.001, 0.05), peak=0.8)


# ---------------------------------------------------------------- generic fixer: tame clipping / harshness in the rest
def load_tres(path):
    s = open(path, encoding='utf-8', errors='ignore').read()
    m = re.search(r'data = PackedByteArray\("([^"]+)"\)', s)
    if not m: return None
    raw = base64.b64decode(m.group(1))
    sr = int(re.search(r'mix_rate = (\d+)', s).group(1))
    loop = 'loop_mode = 1' in s
    x = np.frombuffer(raw[:len(raw) // 2 * 2], dtype='<i2').astype(np.float64) / 32768.0
    return x, sr, loop

def gen_fix():
    """Any remaining stream that clips (>0.05 % of samples at full scale) gets a soft limiter; any with a bright, hissy
    spectrum (>50 % of energy above 4 kHz, centroid > 4 kHz) gets a gentle low-pass."""
    print("fix pass:")
    for p in sorted(glob.glob(os.path.join(AUD, "**", "*.tres"), recursive=True)):
        r = load_tres(p)
        if r is None: continue
        x, sr, loop = r
        if len(x) < 512: continue
        n = min(len(x), 1 << 18); sp = np.abs(np.fft.rfft(x[:n] * np.hanning(n))); fr = np.fft.rfftfreq(n, 1 / sr)
        hi = sp[fr > 4000].sum() / (sp.sum() + 1e-9); cent = (sp * fr).sum() / (sp.sum() + 1e-9)
        clip = float((np.abs(x) > 0.985).mean())
        changed = False
        if hi > 0.5 and cent > 4000 and len(x) / sr > 0.15:
            x = lp(x, 3200, sr, 2) * 1.4; changed = True
        if clip > 0.0005 or np.max(np.abs(x)) > 0.98:
            x = np.tanh(x * 1.2) / np.tanh(1.2); changed = True
        if changed:
            write_tres(os.path.relpath(p, AUD).replace("\\", "/"), x, sr=sr, loop=loop, peak=0.88)


GROUPS = {"music": gen_music, "amb": gen_ambience, "weather": lambda: None, "steps": gen_steps_sfx, "sfx": lambda: None, "fix": gen_fix}

# ---------------------------------------------------------------- animals
def bark(f0=420.0, dur=0.22, bright=1.0):
    """Dog bark: falling-pitch glottal pulse train through two formants plus breath noise, with a sharp attack."""
    t = t_(dur); n = len(t)
    f = f0 * (1.0 - 0.45 * t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    src = sum(np.sin(k * ph) / k ** 0.9 for k in range(1, 18))
    form = bp(src, 650, 950) * 1.0 + bp(src, 1400, 2100) * 0.7 * bright + bp(white(n), 900, 3200) * 0.18
    env = np.minimum(t / 0.012, 1.0) * np.exp(-t / (dur * 0.45))
    return norm(form * env)

def gen_animals():
    print("animals:")
    buf = np.zeros(int(1.7 * SR))
    for k, (at, f0, d) in enumerate([(0.0, 430, 0.2), (0.42, 400, 0.22), (0.92, 380, 0.26)]):
        place(buf, bark(f0 * RNG.uniform(0.95, 1.05), d), at, gain=1.0 - 0.1 * k)
    near = reverb(lp(buf, 4200), wet=0.22, t60=1.1)[:len(buf)]
    write_tres("amb_dog_bark.tres", near, peak=0.8)
    far = reverb(lp(buf, 1500) * 0.8, wet=0.4, t60=1.8)[:len(buf)]
    write_tres("amb_dog_bark_far.tres", far, peak=0.6)

GROUPS["animals"] = gen_animals

if __name__ == "__main__":
    want = sys.argv[1:] or ["music", "amb", "steps", "fix"]
    for g in want:
        GROUPS[g]()
