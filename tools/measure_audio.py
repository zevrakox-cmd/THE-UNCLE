"""Extract PCM audio from a Godot movie-maker AVI and report RMS / peak dBFS per segment.
Usage: python avi_audio.py <file.avi> <log with 'SEG name frame=N' lines> <fps>"""
import re, struct, sys, math
import numpy as np

path, log, fps = sys.argv[1], sys.argv[2], float(sys.argv[3])
data = open(path, "rb").read()
# audio format from the second stream's strf (WAVEFORMATEX)
fmt = None
for m in re.finditer(rb"strf", data[:20000]):
    size = struct.unpack("<I", data[m.end():m.end() + 4])[0]
    body = data[m.end() + 4:m.end() + 4 + size]
    if size in (16, 18) or (size < 64 and struct.unpack("<H", body[:2])[0] == 1):
        tag, ch, rate, _, align, bits = struct.unpack("<HHIIHH", body[:16])
        if tag == 1:
            fmt = (ch, rate, bits)
print("format", fmt)
ch, rate, bits = fmt
pcm = bytearray()
i = 0
while True:
    j = data.find(b"01wb", i)
    if j < 0:
        break
    size = struct.unpack("<I", data[j + 4:j + 8])[0]
    if 0 < size < 1_000_000:
        pcm += data[j + 8:j + 8 + size]
        i = j + 8 + size + (size & 1)
    else:
        i = j + 4
a = np.frombuffer(bytes(pcm[: len(pcm) - len(pcm) % (ch * bits // 8)]), dtype="<i2").astype(np.float64) / 32768.0
a = a.reshape(-1, ch).mean(axis=1)
print("seconds of audio", round(len(a) / rate, 2))
segs = [(m.group(1), int(m.group(2))) for m in re.finditer(r"SEG (\w+) frame=(\d+)", open(log, encoding="utf8", errors="ignore").read())]


def db(x):
    return 20 * math.log10(max(x, 1e-9))


for (name, f0), (_, f1) in zip(segs, segs[1:]):
    s0, s1 = int(f0 / fps * rate), int(f1 / fps * rate)
    seg = a[s0:s1]
    if len(seg) == 0:
        continue
    rms = math.sqrt(float(np.mean(seg ** 2)))
    peak = float(np.max(np.abs(seg)))
    # loudest 100 ms window, for one-shots
    w = int(rate * 0.1)
    loud = max((math.sqrt(float(np.mean(seg[k:k + w] ** 2))) for k in range(0, max(1, len(seg) - w), w)), default=0)
    print(f"{name:14s} {len(seg)/rate:5.1f}s  RMS {db(rms):6.1f} dBFS  loudest100ms {db(loud):6.1f}  peak {db(peak):6.1f}")
