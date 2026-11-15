"""Petrol-station branding: the pack's "6twelve" (a US convenience-store parody) -> "Al-Noor Filling Station" with
prices in PKR, drawn to the exact layout of the original 256x256 textures so the model's UVs stay right.
  6twelve.jpg            canopy logo   (the model maps it mirrored - the original art is stored mirrored: so is ours)
  6twelve_Sign.png       the price board (logo square + three price rows), not mirrored
  6twelve_Sign_Emissor.png  its glow map (lit = the same boxes)
Originals are kept in TheUncle_Assets/_orig_station_textures/ (outside the project, never exported).
    python tools/build/station_branding.py
"""
import os, shutil
from PIL import Image, ImageDraw, ImageFont

T = r"G:/Games For Playstore/the-uncle/assets/environment/gas_station/textures/"
ORIG = r"G:/Games For Playstore/TheUncle_Assets/_orig_station_textures/"   # pristine backups, outside the project
FONT_B = r"C:/Windows/Fonts/arialbd.ttf"
FONT_UR = r"G:/Games For Playstore/the-uncle/assets/ui/fonts/NotoNaskhArabic.ttf"

GREEN = (18, 120, 62)
GREEN_D = (10, 70, 38)
GOLD = (236, 190, 48)
WHITE = (250, 250, 246)


def font(path, size):
    for p in (path, FONT_B, r"C:/Windows/Fonts/arial.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def backup(name):
    src = T + name
    root, ext = os.path.splitext(name)
    dst = ORIG + root + "_orig" + ext
    if not os.path.exists(dst):
        shutil.copy2(src, dst)


def logo(size: int) -> Image.Image:
    """Square logo: a green drop of light with a gold crescent, AL-NOOR, and the Urdu name."""
    im = Image.new("RGB", (size, size), WHITE)
    d = ImageDraw.Draw(im)
    s = size / 256.0
    # the drop / flame
    d.ellipse([78 * s, 52 * s, 178 * s, 152 * s], fill=GREEN)
    d.polygon([(128 * s, 18 * s), (86 * s, 86 * s), (170 * s, 86 * s)], fill=GREEN)
    # crescent of light inside
    d.ellipse([100 * s, 74 * s, 156 * s, 130 * s], fill=GOLD)
    d.ellipse([112 * s, 70 * s, 166 * s, 124 * s], fill=GREEN)
    f = font(FONT_B, int(42 * s))
    txt = "AL-NOOR"
    w = d.textlength(txt, font=f)
    d.text(((size - w) / 2, 160 * s), txt, font=f, fill=GREEN_D)
    fu = font(FONT_UR, int(34 * s))
    ur = "النور"
    try:
        w2 = d.textlength(ur, font=fu)
        d.text(((size - w2) / 2, 200 * s), ur, font=fu, fill=GREEN, direction="rtl", language="ur")
    except Exception:
        w2 = d.textlength("FILLING STATION", font=font(FONT_B, int(18 * s)))
        d.text(((size - w2) / 2, 212 * s), "FILLING STATION", font=font(FONT_B, int(18 * s)), fill=GREEN)
    return im


def canopy_logo():
    backup("6twelve.jpg")
    src = Image.open(ORIG + "6twelve_orig.jpg")
    im = logo(src.size[0]).resize(src.size, Image.LANCZOS)
    im = im.transpose(Image.FLIP_LEFT_RIGHT)   # the model shows this texture mirrored
    im.save(T + "6twelve.jpg", quality=92)


def price_board():
    backup("6twelve_Sign.png")
    backup("6twelve_Sign_Emissor.png")
    base = Image.open(ORIG + "6twelve_Sign_orig.png").convert("RGB")
    emi = Image.open(ORIG + "6twelve_Sign_Emissor_orig.png").convert("RGB")
    W, H = base.size
    k = W / 256.0
    lg = logo(int(70 * k))
    rows = [("Petrol", "287.90"), ("HOBC", "312.50"), ("Diesel", "289.40")]
    fsm = font(FONT_B, max(8, int(9 * k)))
    frow = font(FONT_B, max(8, int(9 * k)))
    fnum = font(FONT_B, max(8, int(10 * k)))
    for img, lit in ((base, False), (emi, True)):
        d = ImageDraw.Draw(img)
        # logo square (93..163, 92..162 on the 256 map)
        img.paste(lg, (int(93 * k), int(92 * k)))
        # caption strip
        d.rectangle([int(88 * k), int(166 * k), int(168 * k), int(177 * k)], fill=(0, 0, 0) if lit else (60, 62, 64))
        cap = "PKR / LITRE"
        w = d.textlength(cap, font=fsm)
        d.text(((W - w) / 2, 167 * k), cap, font=fsm, fill=WHITE)
        for i, (name, price) in enumerate(rows):
            y0 = int((181 + i * 23) * k)
            d.rectangle([int(93 * k), y0, int(163 * k), y0 + int(19 * k)], fill=WHITE)
            d.rectangle([int(95 * k), y0 + int(2 * k), int(124 * k), y0 + int(17 * k)], fill=GREEN)
            d.rectangle([int(125 * k), y0 + int(2 * k), int(161 * k), y0 + int(17 * k)], fill=(28, 24, 22))
            d.text((int(96 * k), y0 + int(5 * k)), name, font=frow, fill=WHITE)
            d.text((int(127 * k), y0 + int(3 * k)), price, font=fnum, fill=(240, 92, 40))
    base.save(T + "6twelve_Sign.png")
    emi.save(T + "6twelve_Sign_Emissor.png")


if __name__ == "__main__":
    canopy_logo()
    price_board()
    print("station branding written")
