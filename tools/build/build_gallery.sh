#!/usr/bin/env bash
# build_gallery.sh — compose the 8 marketing screenshots into a single
# 4x2 grid PNG with a title bar.
#
# Inputs (already produced by run_demo.sh):
#   marketing/screenshots/01_*.png
#   marketing/screenshots/02_*.png
#   ...
#   marketing/screenshots/08_*.png
#
# Output:
#   marketing/screenshots/gallery.png  (1920x1080, Steam library hero)
#
# Requirements: ImageMagick (`magick` or `convert`).
# If ImageMagick isn't available we fall back to Pillow.

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCREEN_DIR="${ROOT_DIR}/marketing/screenshots"
GALLERY="${SCREEN_DIR}/gallery.png"
TITLE="THE UNCLE - THE STORY UNFOLDS"
TITLE_BAR_H=96
COLS=4
ROWS=2
CANVAS_W=1920
CANVAS_H=1080

if [[ ! -d "${SCREEN_DIR}" ]]; then
	echo "[build_gallery] FATAL: ${SCREEN_DIR} not found; run run_demo.sh first" >&2
	exit 1
fi

# Collect the 8 screenshots in order. Filenames are NN_<state>.png so a
# natural sort keeps them in numeric order.
mapfile -t SHOTS < <(ls "${SCREEN_DIR}"/[0-9][0-9]_*.png 2>/dev/null | sort)
if [[ ${#SHOTS[@]} -lt 8 ]]; then
	echo "[build_gallery] FATAL: only ${#SHOTS[@]} / 8 screenshots present in ${SCREEN_DIR}" >&2
	exit 1
fi

# Tile area below the title bar
TILE_AREA_W=$((CANVAS_W))
TILE_AREA_H=$((CANVAS_H - TITLE_BAR_H))
TILE_W=$((TILE_AREA_W / COLS))
TILE_H=$((TILE_AREA_H / ROWS))

# Detect the composition tool. Pillow is checked first so the Windows
# `convert.exe` in System32 (which is a file-system tool, not ImageMagick)
# doesn't get picked up by mistake.
PYTHON_BIN=""
if command -v python >/dev/null 2>&1; then
	PYTHON_BIN="$(command -v python)"
fi
if [[ -n "${PYTHON_BIN}" ]] && "${PYTHON_BIN}" -c "import PIL" 2>/dev/null; then
	IM_CMD="python-pillow"
elif command -v magick >/dev/null 2>&1; then
	IM_CMD="magick"
elif command -v convert >/dev/null 2>&1 && convert --version 2>/dev/null | grep -qi ImageMagick; then
	IM_CMD="convert"
else
	echo "[build_gallery] FATAL: no Pillow or ImageMagick available" >&2
	exit 2
fi

echo "[build_gallery] composing 4x2 grid -> ${GALLERY}"

if [[ "${IM_CMD}" == "python-pillow" ]]; then
	python - "$TITLE" "$CANVAS_W" "$CANVAS_H" "$TITLE_BAR_H" \
		"${SHOTS[0]}" "${SHOTS[1]}" "${SHOTS[2]}" "${SHOTS[3]}" \
		"${SHOTS[4]}" "${SHOTS[5]}" "${SHOTS[6]}" "${SHOTS[7]}" \
		"${GALLERY}" <<'PY'
import sys
from PIL import Image, ImageDraw, ImageFont
title = sys.argv[1]
W = int(sys.argv[2])
H = int(sys.argv[3])
bar = int(sys.argv[4])
shots = sys.argv[5:13]
out = sys.argv[13]
canvas = Image.new("RGB", (W, H), (8, 6, 10))
draw = ImageDraw.Draw(canvas)
draw.rectangle([0, 0, W, bar], fill=(14, 10, 16))
font = None
for cand in [
    "C:/Windows/Fonts/seguisb.ttf",
    "C:/Windows/Fonts/segoeuib.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]:
    try:
        font = ImageFont.truetype(cand, 44)
        break
    except Exception:
        continue
if font is None:
    font = ImageFont.load_default()
bbox = draw.textbbox((0, 0), title, font=font)
tw = bbox[2] - bbox[0]
th = bbox[3] - bbox[1]
draw.text(((W - tw) // 2, (bar - th) // 2 - 4), title, fill=(232, 218, 196), font=font)
cols, rows = 4, 2
tile_w = W // cols
tile_h = (H - bar) // rows
for i, path in enumerate(shots[:cols*rows]):
    img = Image.open(path).convert("RGB")
    img.thumbnail((tile_w, tile_h))
    cx = (i % cols) * tile_w + (tile_w - img.width) // 2
    cy = bar + (i // cols) * tile_h + (tile_h - img.height) // 2
    canvas.paste(img, (cx, cy))
canvas.save(out)
print(f"[build_gallery] wrote {out} ({W}x{H})")
PY
	echo "[build_gallery] gallery built with Pillow"
	exit 0
fi

# ImageMagick path. Build a montage, then place it under the title bar.
MONTAGE="${SCREEN_DIR}/.gallery_montage.png"
"${IM_CMD}" montage \
	"${SHOTS[0]}" "${SHOTS[1]}" "${SHOTS[2]}" "${SHOTS[3]}" \
	"${SHOTS[4]}" "${SHOTS[5]}" "${SHOTS[6]}" "${SHOTS[7]}" \
	-tile "${COLS}x${ROWS}" \
	-geometry "${TILE_W}x${TILE_H}+0+0" \
	-background "rgb(8,6,10)" \
	"${MONTAGE}"

# Compose the final canvas with title bar + montage.
"${IM_CMD}" -size "${CANVAS_W}x${TITLE_BAR_H}" "xc:rgb(14,10,16)" \
	"${SCREEN_DIR}/.gallery_bar.png"

"${IM_CMD}" -background "rgb(8,6,10)" \
	"${SCREEN_DIR}/.gallery_bar.png" \
	"${MONTAGE}" \
	-append \
	"${GALLERY}"

# Overlay title text.
"${IM_CMD}" "${GALLERY}" \
	-font "Segoe-UI-Bold" \
	-pointsize 44 \
	-fill "rgb(232,218,196)" \
	-gravity North \
	-annotate +0+18 "${TITLE}" \
	"${GALLERY}"

rm -f "${MONTAGE}" "${SCREEN_DIR}/.gallery_bar.png"

echo "[build_gallery] gallery built -> ${GALLERY}"
exit 0