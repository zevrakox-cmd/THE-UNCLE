#!/usr/bin/env python3
"""Rescale every regenerated .tres stream to the RMS of its original (git HEAD) version, so the hand-tuned mix levels in
audio_manager.gd / tension_manager.gd keep their balance. Peak is limited to 0.95."""
import base64, os, re, subprocess, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def parse(s):
    m = re.search(r'data = PackedByteArray\("([^"]+)"\)', s)
    raw = base64.b64decode(m.group(1))
    return np.frombuffer(raw[:len(raw) // 2 * 2], dtype='<i2').astype(np.float64) / 32768.0, m
def main():
    files = subprocess.check_output(['git', 'diff', '--name-only', '--', 'assets/audio'], cwd=ROOT, text=True).split()
    for rel in files:
        if not rel.endswith('.tres'): continue
        try:
            old = subprocess.check_output(['git', 'show', 'HEAD:' + rel], cwd=ROOT, text=True, encoding='utf-8', errors='ignore')
        except subprocess.CalledProcessError:
            continue
        path = os.path.join(ROOT, rel)
        new = open(path, encoding='utf-8').read()
        xo, _ = parse(old); xn, m = parse(new)
        ro = float(np.sqrt((xo ** 2).mean())); rn = float(np.sqrt((xn ** 2).mean())) + 1e-9
        g = ro / rn
        pk = float(np.abs(xn).max()) * g
        if pk > 0.95: g *= 0.95 / pk
        y = np.clip(xn * g, -1, 1)
        pcm = (y * 32767).astype('<i2').tobytes()
        new = new[:m.start(1)] + base64.b64encode(pcm).decode() + new[m.end(1):]
        open(path, 'w', encoding='utf-8', newline='\n').write(new)
        print('%-40s rms %.3f -> %.3f (x%.2f)' % (rel.replace('assets/audio/', ''), rn, ro if pk <= 0.95 else rn * g, g))
main()
