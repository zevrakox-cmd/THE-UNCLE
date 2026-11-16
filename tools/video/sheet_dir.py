"""Lay a folder of captured frames (c1_harness "capture" mode) out as labelled sheets, 20 frames per sheet.

  python tools/video/sheet_dir.py evidence/shots/capture_sofa --fps 8
Output: <folder>_sheet01.png, _sheet02.png, ... beside the folder.
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from frames_at import sheet  # noqa: E402


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--fps", type=float, default=8.0, help="the rate the frames were captured at")
    ap.add_argument("--per", type=int, default=20, help="frames per sheet")
    ap.add_argument("--width", type=int, default=480)
    a = ap.parse_args()
    from PIL import Image
    src = Path(a.folder)
    files = sorted(src.glob("f_*.png"))
    if not files:
        sys.exit(f"no frames in {src}")
    small = src / "small"
    small.mkdir(exist_ok=True)
    frames = []
    for i, f in enumerate(files):
        im = Image.open(f)
        im = im.resize((a.width, int(im.height * a.width / im.width)))
        out = small / f.name
        im.save(out)
        frames.append((out, i / a.fps))
    for k in range(0, len(frames), a.per):
        part = frames[k:k + a.per]
        png = src.parent / f"{src.name}_sheet{k // a.per + 1:02d}.png"
        sheet(part, f"{src.name}  frames {k + 1}-{k + len(part)}  ({a.fps:g} fps)", png)
        print(png)


if __name__ == "__main__":
    main()
