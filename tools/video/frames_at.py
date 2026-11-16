"""Cut frames out of a gameplay video around given times and lay them out as one labelled sheet per moment.

Claude cannot watch video; a sheet of 10-15 frames per second over a few seconds shows motion (clipping, popping,
sliding feet, snapping poses). Times come from Argon's review table or the command line.

  python tools/video/frames_at.py VIDEO --review docs/ARGON_VIDEO_REVIEW.md            # every row of the table
  python tools/video/frames_at.py VIDEO --at 12:41 --window 3 --fps 12                 # one moment
  python tools/video/frames_at.py VIDEO --review docs/ARGON_VIDEO_REVIEW.md --rows 3,7  # some rows

Output: evidence/video/<video name>/row<NN>_<mm-ss>.png (sheet) and its frames in a folder beside it.
ffmpeg: from imageio-ffmpeg (pip), or FFMPEG=<path>, or on the PATH.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def ffmpeg_exe() -> str:
    if os.environ.get("FFMPEG"):
        return os.environ["FFMPEG"]
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        pass
    found = shutil.which("ffmpeg")
    if found:
        return found
    sys.exit("ffmpeg not found: pip install imageio-ffmpeg, or set FFMPEG=<path to ffmpeg.exe>")


def to_seconds(t: str) -> float:
    parts = [float(p) for p in t.strip().split(":")]
    s = 0.0
    for p in parts:
        s = s * 60.0 + p
    return s


def label(sec: float) -> str:
    m, s = divmod(sec, 60.0)
    h, m = divmod(m, 60.0)
    return (f"{int(h)}:{int(m):02d}:{s:05.2f}" if h else f"{int(m):02d}:{s:05.2f}")


def read_review(path: Path) -> list:
    """Rows of Argon's table: (row number, time, window, text)."""
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 5 or not re.fullmatch(r"\d+", cells[0]):
            continue
        if not re.fullmatch(r"\d{1,2}(:\d{1,2}){1,2}(\.\d+)?", cells[1]):
            continue
        try:
            window = float(cells[2])
        except ValueError:
            window = 3.0
        rows.append((int(cells[0]), cells[1], window, " | ".join(cells[3:5])))
    return rows


def cut(video: Path, at: float, window: float, fps: float, out_dir: Path) -> list:
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("f_*.png"):
        old.unlink()
    start = max(0.0, at - window / 2.0)
    cmd = [ffmpeg_exe(), "-hide_banner", "-loglevel", "error", "-ss", f"{start:.3f}", "-i", str(video),
           "-t", f"{window:.3f}", "-vf", f"fps={fps},scale=480:-2", str(out_dir / "f_%03d.png")]
    subprocess.run(cmd, check=True, stdin=subprocess.DEVNULL)
    frames = sorted(out_dir.glob("f_*.png"))
    return [(f, start + i / fps) for i, f in enumerate(frames)]


def sheet(frames: list, title: str, out_png: Path, cols: int = 5) -> None:
    from PIL import Image, ImageDraw
    if not frames:
        return
    first = Image.open(frames[0][0])
    w, h = first.size
    rows = (len(frames) + cols - 1) // cols
    head = 34
    img = Image.new("RGB", (cols * w, head + rows * (h + 22)), (18, 18, 20))
    d = ImageDraw.Draw(img)
    d.text((10, 10), title[:220], fill=(235, 235, 235))
    for i, (f, t) in enumerate(frames):
        x = (i % cols) * w
        y = head + (i // cols) * (h + 22)
        img.paste(Image.open(f), (x, y + 20))
        d.text((x + 6, y + 4), f"#{i + 1}  {label(t)}", fill=(255, 210, 120))
    img.save(out_png)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("video")
    ap.add_argument("--review", help="Argon's docs/ARGON_VIDEO_REVIEW.md")
    ap.add_argument("--rows", help="comma-separated row numbers from the review")
    ap.add_argument("--at", action="append", default=[], help="a time (mm:ss or h:mm:ss); repeatable")
    ap.add_argument("--window", type=float, default=3.0, help="seconds around each time (default 3)")
    ap.add_argument("--fps", type=float, default=10.0, help="frames per second in the sheet (default 10)")
    a = ap.parse_args()
    video = Path(a.video)
    if not video.exists():
        sys.exit(f"no such video: {video}")
    jobs = []
    if a.review:
        want = {int(r) for r in a.rows.split(",")} if a.rows else None
        for n, t, win, text in read_review(Path(a.review)):
            if want is None or n in want:
                jobs.append((f"row{n:02d}", t, win, f"row {n} @ {t}: {text}"))
    for t in a.at:
        jobs.append((f"at_{t.replace(':', '-')}", t, a.window, f"@ {t}"))
    if not jobs:
        sys.exit("nothing to cut: give --review and/or --at")
    base = ROOT / "evidence" / "video" / video.stem
    for tag, t, win, title in jobs:
        sec = to_seconds(t)
        name = f"{tag}_{t.replace(':', '-')}" if tag.startswith("row") else tag
        frames = cut(video, sec, max(win, 0.5), a.fps, base / name)
        sheet(frames, title, base / f"{name}.png")
        print(f"{name}: {len(frames)} frames -> {base / (name + '.png')}")


if __name__ == "__main__":
    main()
