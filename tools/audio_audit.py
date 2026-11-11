#!/usr/bin/env python3
"""Audit the procedurally generated .tres audio streams: duration, peak, RMS, clipping, spectral centroid, noisiness."""
import base64, re, sys, glob, os
import numpy as np
def load(path):
    s = open(path, encoding='utf-8', errors='ignore').read()
    m = re.search(r'data = PackedByteArray\("([^"]+)"\)', s)
    if not m: return None
    raw = base64.b64decode(m.group(1))
    rate = int(re.search(r'mix_rate = (\d+)', s).group(1)) if 'mix_rate' in s else 44100
    fmt = int(re.search(r'format = (\d+)', s).group(1)) if re.search(r'^format = (\d+)', s, re.M) else 1
    stereo = 'stereo = true' in s
    if fmt == 0: x = np.frombuffer(raw, dtype=np.int8).astype(np.float32) / 128.0
    else:
        n = len(raw) // 2 * 2
        x = np.frombuffer(raw[:n], dtype='<i2').astype(np.float32) / 32768.0
    if stereo and len(x) % 2 == 0: x = x.reshape(-1, 2).mean(axis=1)
    return x, rate
def stats(path):
    r = load(path)
    if r is None: return None
    x, rate = r
    if len(x) < 256: return None
    n = min(len(x), 1 << 19)
    seg = x[:n] * np.hanning(n)
    sp = np.abs(np.fft.rfft(seg)); fr = np.fft.rfftfreq(n, 1.0 / rate)
    cent = float((sp * fr).sum() / (sp.sum() + 1e-9))
    flat = float(np.exp(np.mean(np.log(sp[1:] + 1e-9))) / (np.mean(sp[1:]) + 1e-9))   # spectral flatness: 1 = white noise
    hi = float(sp[fr > 4000].sum() / (sp.sum() + 1e-9))
    return dict(dur=len(x) / rate, rate=rate, peak=float(np.abs(x).max()), rms=float(np.sqrt((x ** 2).mean())),
                clip=float((np.abs(x) > 0.985).mean()), cent=cent, flat=flat, hi4k=hi, dc=float(x.mean()))
if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else 'assets/audio'
    rows = []
    for p in sorted(glob.glob(root + '/**/*.tres', recursive=True)):
        s = stats(p)
        if s: rows.append((p, s))
    print('%-46s %6s %6s %6s %7s %7s %6s %6s' % ('file', 'dur', 'peak', 'rms', 'clip%', 'cent', 'flat', 'hi4k'))
    for p, s in rows:
        flag = ''
        if s['clip'] > 0.001: flag += ' CLIP'
        if s['flat'] > 0.25 and s['dur'] > 5: flag += ' NOISY'
        if s['peak'] < 0.05: flag += ' QUIET'
        if s['hi4k'] > 0.5: flag += ' HARSH'
        print('%-46s %6.1f %6.2f %6.3f %7.3f %7.0f %6.2f %6.2f%s' % (os.path.relpath(p, root), s['dur'], s['peak'], s['rms'], s['clip'] * 100, s['cent'], s['flat'], s['hi4k'], flag))
