import os
import subprocess
import glob

all_wavs = []
for root, dirs, files in os.walk("G:/Games For Playstore/the-uncle"):
    if ".godot" in root:
        continue
    for f in files:
        if f.lower().endswith(".wav"):
            all_wavs.append(os.path.join(root, f))

print(f"Total WAV files in project: {len(all_wavs)}")
bad = 0
for w in all_wavs:
    cmd = ["ffprobe", "-v", "error", "-show_entries", "stream=sample_rate,channels,codec_name", "-of", "default=noprint_wrappers=1", w]
    res = subprocess.run(cmd, capture_output=True, text=True)
    out = res.stdout.strip()
    if "pcm_s16le" not in out or "sample_rate=192000" in out:
        print(f"Non-standard: {w} -> {out.replace(chr(10), ' ')}")
        bad += 1

print(f"Total non-standard remaining: {bad}")
