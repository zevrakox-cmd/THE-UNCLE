"""Bake per-recording speech envelopes, including silence; no network or credentials.

Each face samples the playing recording's timeline, so mute/volume/language do
not change mouth timing. Run again when voice recordings change.
"""
import array
import json
import math
import pathlib
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
HZ = 50


def main():
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        supplied = pathlib.Path(r'C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe')
        ffmpeg = str(supplied) if supplied.is_file() else None
    if not ffmpeg:
        try:
            import imageio_ffmpeg
            ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
        except Exception:
            ffmpeg = None
    if not ffmpeg:
        raise SystemExit('ffmpeg is required to decode the supplied WAV/MP3 recordings')
    clips = {}
    rejected = []
    for folder in ('voice', 'voice_or', 'voice_ur', 'voice_final'):
        for path in sorted((ROOT / 'assets/audio' / folder).rglob('*')):
            if path.suffix.lower() not in ('.wav', '.mp3', '.ogg'):
                continue
            decoded = subprocess.run([ffmpeg, '-v', 'error', '-i', str(path), '-f', 's16le', '-ac', '1', '-ar', '16000', '-'], capture_output=True)
            if decoded.returncode:
                rejected.append(path.relative_to(ROOT).as_posix())
                continue
            raw = decoded.stdout
            samples = array.array('h', raw)
            step = 16000 // HZ
            rms = [math.sqrt(sum(v*v for v in samples[i:i+step]) / max(1, len(samples[i:i+step]))) / 32768 for i in range(0, len(samples), step)]
            peak = max(rms, default=0.01)
            values = [round(min(1, max(0, (v - 0.004) / max(0.02, peak * 0.7))), 3) for v in rms]
            clips['res://' + path.relative_to(ROOT).as_posix()] = values
    target = ROOT / 'data/voice_envelopes.json'
    target.write_text(json.dumps({'hz': HZ, 'clips': clips}, separators=(',', ':')), encoding='utf-8')
    evidence = ROOT / 'evidence/voice_horror_checks'
    evidence.mkdir(parents=True, exist_ok=True)
    (evidence / 'voice_decode_rejections.json').write_text(json.dumps(rejected, indent=2), encoding='utf-8')
    print(f'Baked {len(clips)} recordings into {target.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
