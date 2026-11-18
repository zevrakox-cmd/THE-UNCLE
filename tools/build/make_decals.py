"""Build the captive-house blood and damp-grime decal textures.

All pixels are procedurally synthesized here with NumPy and Pillow; no source
images or third-party assets are used. The output is released as CC0 1.0.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "decals"
SIZE = 512


def _noise(rng: np.random.Generator, width: int, height: int, grid: int) -> np.ndarray:
    small = rng.random((grid, grid), dtype=np.float32)
    image = Image.fromarray(np.uint8(small * 255.0), mode="L")
    large = image.resize((width, height), Image.Resampling.BICUBIC)
    return np.asarray(large, dtype=np.float32) / 255.0


def _write(name: str, rgb: tuple[int, int, int], mask: np.ndarray, seed: int) -> None:
    rng = np.random.default_rng(seed)
    detail = _noise(rng, SIZE, SIZE, 64) * 0.54 + _noise(rng, SIZE, SIZE, 18) * 0.46
    alpha = np.clip(mask * (0.76 + detail * 0.48), 0.0, 1.0)
    shade = 0.78 + detail * 0.36
    color = np.zeros((SIZE, SIZE, 4), dtype=np.uint8)
    for channel, base in enumerate(rgb):
        color[:, :, channel] = np.uint8(np.clip(base * shade, 0, 255))
    color[:, :, 3] = np.uint8(alpha * 255.0)
    Image.fromarray(color, mode="RGBA").save(OUT / name, optimize=True)


def _drag_smear() -> None:
    rng = np.random.default_rng(101)
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    xn = (x - SIZE * 0.5) / (SIZE * 0.5)
    yn = (y - SIZE * 0.5) / (SIZE * 0.5)
    center = 0.045 * np.sin(xn * 8.0) + 0.025 * np.sin(xn * 19.0)
    width = 0.19 + 0.055 * np.sin(xn * 5.2 + 1.1) + 0.025 * np.sin(xn * 14.0)
    width = np.maximum(width, 0.105)
    along = np.clip((1.0 - np.abs(xn) ** 3.4) * 4.0, 0.0, 1.0)
    edge = np.clip((1.0 - np.abs(yn - center) / width) * 7.0, 0.0, 1.0)
    mask = along * edge
    streaks = np.zeros((SIZE, SIZE), dtype=np.float32)
    for _ in range(45):
        start = int(rng.integers(12, SIZE - 90))
        length = int(rng.integers(24, 150))
        row = int(rng.integers(120, 392))
        thickness = int(rng.integers(1, 6))
        end = min(SIZE - 1, start + length)
        streaks[max(0, row - thickness):row + thickness, start:end] = float(rng.uniform(0.22, 0.72))
    mask = np.maximum(mask, streaks * along)
    edge_noise = _noise(rng, SIZE, SIZE, 96)
    mask *= np.clip((edge_noise - 0.12) * 1.55, 0.0, 1.0)
    mask = np.asarray(Image.fromarray(np.uint8(mask * 255.0), mode="L").filter(ImageFilter.GaussianBlur(1.4)), dtype=np.float32) / 255.0
    _write("drag_smear.png", (145, 36, 29), mask, 102)


def _handprint() -> None:
    rng = np.random.default_rng(203)
    mask_image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(mask_image)
    palm = (169, 195, 342, 378)
    draw.ellipse(palm, fill=255)
    finger_bases = [179, 225, 273, 318]
    heights = [183, 140, 151, 190]
    widths = [31, 34, 35, 32]
    for base, height, width in zip(finger_bases, heights, widths):
        draw.rounded_rectangle((base - width // 2, 350 - height, base + width // 2, 358), radius=width // 2, fill=255)
        draw.ellipse((base - width // 2, 350 - height - width // 2, base + width // 2, 350 - height + width // 2), fill=255)
    thumb = [(187, 255), (163, 229), (130, 207), (103, 198), (86, 214), (94, 244), (127, 281), (160, 316)]
    draw.polygon(thumb, fill=255)
    draw.ellipse((82, 191, 119, 230), fill=255)
    mask_image = mask_image.filter(ImageFilter.GaussianBlur(5.0))
    base_mask = np.asarray(mask_image, dtype=np.float32) / 255.0
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    streaks = np.zeros((SIZE, SIZE), dtype=np.float32)
    for _ in range(35):
        cx = int(rng.integers(95, 345))
        cy = int(rng.integers(130, 385))
        length = int(rng.integers(10, 68))
        thickness = int(rng.integers(1, 4))
        sign = -1 if rng.random() < 0.5 else 1
        x0 = max(0, cx - thickness)
        x1 = min(SIZE, cx + thickness + 1)
        y0 = max(0, cy)
        y1 = min(SIZE, cy + sign * length) if sign > 0 else min(SIZE, cy + 1)
        y0 = max(0, cy - length) if sign < 0 else y0
        if y1 > y0:
            streaks[y0:y1, x0:x1] = float(rng.uniform(0.25, 0.65))
    texture = _noise(rng, SIZE, SIZE, 72)
    mask = np.clip(base_mask * (0.55 + texture * 0.58) + streaks * base_mask, 0.0, 1.0)
    mask *= np.clip((_noise(rng, SIZE, SIZE, 104) - 0.10) * 1.7, 0.0, 1.0)
    mask = np.asarray(Image.fromarray(np.uint8(mask * 255.0), mode="L").filter(ImageFilter.GaussianBlur(1.1)), dtype=np.float32) / 255.0
    _write("handprint.png", (135, 32, 27), mask, 204)


def _grime() -> None:
    rng = np.random.default_rng(305)
    image = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(image)
    for _ in range(110):
        cx = int(rng.normal(SIZE * 0.5, SIZE * 0.17))
        cy = int(rng.normal(SIZE * 0.5, SIZE * 0.17))
        rx = int(rng.integers(8, 58))
        ry = int(rng.integers(7, 47))
        opacity = int(rng.integers(65, 205))
        draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=opacity)
    image = image.filter(ImageFilter.GaussianBlur(8.0))
    base_mask = np.asarray(image, dtype=np.float32) / 255.0
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    radial = np.clip(1.20 - np.sqrt(((x - 256.0) / 305.0) ** 2 + ((y - 256.0) / 285.0) ** 2), 0.0, 1.0)
    noise = _noise(rng, SIZE, SIZE, 96) * 0.58 + _noise(rng, SIZE, SIZE, 22) * 0.42
    mask = np.clip(base_mask * radial * (0.60 + noise * 0.60), 0.0, 1.0)
    _write("grime.png", (76, 88, 55), mask, 306)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    _drag_smear()
    _handprint()
    _grime()
    for path in sorted(OUT.glob("*.png")):
        with Image.open(path) as image:
            print(f"{path.relative_to(ROOT)} {image.size} {image.mode} {path.stat().st_size} bytes")


if __name__ == "__main__":
    main()
