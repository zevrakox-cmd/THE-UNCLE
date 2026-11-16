"""Voice reels for review (Hydrogen / the developer): every voiced line of data/dialogue_master.json, in story order, one
file per voice set, with a spoken-order index.

  evidence/video/voice_reel_en.mp3   + voice_reel_en_index.json / .txt
  evidence/video/voice_reel_ur.mp3   + voice_reel_ur_index.json / .txt

Each index row: start (s), id, speaker, the English text, the Urdu text, the file. 0.7 s of silence between lines.
Run tools/build_dialogue_master.py first. Uses the ffmpeg that ships with imageio-ffmpeg (no ffmpeg on PATH needed).

Run:  python tools/build_voice_reel.py
"""
import json
import pathlib
import subprocess
import sys

import imageio_ffmpeg

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "evidence" / "video"
FF = imageio_ffmpeg.get_ffmpeg_exe()
SR = 44100
GAP_S = 0.7


def decode(path: pathlib.Path) -> bytes:
    r = subprocess.run([FF, "-v", "error", "-i", str(path), "-f", "s16le", "-ac", "1", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    return r.stdout


def reel(lang_keys: list, name: str, lines: list) -> None:
    pcm = bytearray()
    index = []
    gap = b"\x00\x00" * int(SR * GAP_S)
    for e in lines:
        takes = e.get("takes", {})
        f = next((takes[k] for k in lang_keys if k in takes), None)
        if f is None:
            continue
        try:
            data = decode(ROOT / f)
        except subprocess.CalledProcessError:
            print("skip (decode failed):", f)
            continue
        index.append({"start_s": round(len(pcm) / 2 / SR, 2), "id": e["id"], "speaker": e["speaker"], "en": e["en"],
                      "ur": e.get("ur", ""), "file": f, "sources": e.get("sources", [])[:2]})
        pcm += data + gap
    raw = OUT / f"{name}.raw"
    raw.write_bytes(bytes(pcm))
    mp3 = OUT / f"{name}.mp3"
    subprocess.run([FF, "-v", "error", "-y", "-f", "s16le", "-ac", "1", "-ar", str(SR), "-i", str(raw), "-b:a", "96k",
                    str(mp3)], check=True)
    raw.unlink()
    (OUT / f"{name}_index.json").write_text(json.dumps(index, ensure_ascii=False, indent=1), encoding="utf-8")
    txt = [f"{int(r['start_s'] // 60):02d}:{r['start_s'] % 60:05.2f}  [{r['id']}] {r['speaker']}: {r['en']}" +
           (f"\n           UR: {r['ur']}" if r["ur"] else "") for r in index]
    (OUT / f"{name}_index.txt").write_text("\n".join(txt), encoding="utf-8")
    print(f"{name}: {len(index)} lines, {len(pcm) / 2 / SR / 60:.1f} min -> {mp3.relative_to(ROOT)}")


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    master = json.loads((ROOT / "data/dialogue_master.json").read_text(encoding="utf-8"))
    lines = master["lines"]
    reel(["en_dg", "en"], "voice_reel_en", lines)
    reel(["ur"], "voice_reel_ur", lines)
    return 0


if __name__ == "__main__":
    sys.exit(main())
