import os
import subprocess
import glob

voice_dir = "G:/Games For Playstore/the-uncle/assets/audio/voice"
wavs = glob.glob(os.path.join(voice_dir, "*.wav"))
print(f"Found {len(wavs)} wav files in {voice_dir}")

fixed = 0
for w in wavs:
    # Check with ffprobe
    cmd = ["ffprobe", "-v", "error", "-show_entries", "stream=sample_rate,channels,codec_name", "-of", "default=noprint_wrappers=1", w]
    res = subprocess.run(cmd, capture_output=True, text=True)
    out = res.stdout.strip()
    # If sample_rate is 192000 or anything > 48000
    if "sample_rate=192000" in out or "sample_rate=96000" in out or "pcm_s16le" not in out:
        print(f"Resampling {os.path.basename(w)}: {out.replace(chr(10), ' ')}")
        tmp_w = w + ".tmp.wav"
        # Resample to 44100 Hz 16-bit PCM mono
        cvt_cmd = ["ffmpeg", "-y", "-i", w, "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", tmp_w]
        cvt_res = subprocess.run(cvt_cmd, capture_output=True, text=True)
        if cvt_res.returncode == 0:
            os.replace(tmp_w, w)
            fixed += 1
        else:
            print(f"Failed to convert {w}: {cvt_res.stderr}")

print(f"Resampled {fixed} wav files to 44100Hz 16-bit PCM.")
