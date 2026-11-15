"""Chacha's hunting barks: TheUncle_Assets/voice_gemini_<lang>/barks/*.wav -> assets/audio/voice_final/<lang>/barks/*.ogg

Loudness-matched (EBU R128, -19 LUFS like the dialogue), a gentle low cut, trimmed silence. Rerun any time: only new or
changed takes are converted.
    python tools/build/import_barks.py
"""
import pathlib, subprocess

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT.parent / "TheUncle_Assets"
FF = r"C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"

for lang in ("en", "ur"):
    src = SRC / f"voice_gemini_{lang}" / "barks"
    dst = ROOT / "assets/audio/voice_final" / lang / "barks"
    dst.mkdir(parents=True, exist_ok=True)
    for wav in sorted(src.glob("*.wav")):
        out = dst / (wav.stem + ".ogg")
        if out.exists() and out.stat().st_mtime >= wav.stat().st_mtime:
            continue
        af = ("silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,"
              "areverse,silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.15,areverse,"
              "highpass=f=80,loudnorm=I=-19:TP=-2:LRA=9")
        subprocess.run([FF, "-v", "error", "-y", "-i", str(wav), "-af", af, "-ar", "44100", "-ac", "1",
                        "-c:a", "libvorbis", "-q:a", "5", str(out)], check=True)
        print(lang, out.name)
