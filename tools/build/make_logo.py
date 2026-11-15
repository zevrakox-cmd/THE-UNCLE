"""Logo, launcher icons and boot splash from the game's own Uncle face render (assets/characters/source_art/face_monster.png).
    python tools/build/make_logo.py
"""
import pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps, ImageEnhance
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
FACE = ROOT / "assets/characters/source_art/face_monster.png"
FONT = str(ROOT / "assets/ui/fonts/IMFellEnglishSC-Regular.ttf")
BONE = (219, 212, 194)
BLOOD = (170, 18, 16)


def graded_face(size):
    im = Image.open(FACE).convert("RGB")
    w, h = im.size
    # square crop on the face: forehead to chin
    cx, top = w // 2, int(h * 0.20)
    side = int(h * 0.74)
    im = im.crop((cx - side // 2, top, cx + side // 2, top + side)).resize((size, size), Image.LANCZOS)
    g = ImageOps.grayscale(im)
    g = ImageEnhance.Contrast(g).enhance(1.45)
    a = np.asarray(g).astype(np.float32) / 255.0
    # cold, sickly grade: shadows blue-black, highlights bone
    r = np.clip(a * 0.92, 0, 1); gg = np.clip(a * 0.88, 0, 1); b = np.clip(a * 0.80 + 0.03, 0, 1)
    # light from below-left (horror): darken the top and right
    yy, xx = np.mgrid[0:size, 0:size] / float(size)
    light = np.clip(1.25 - 0.85 * (1 - yy) * 0.9 - 0.35 * xx, 0.15, 1.15)
    # vignette
    d = np.sqrt((xx - 0.5) ** 2 + (yy - 0.55) ** 2)
    vig = np.clip(1.25 - d * 2.1, 0, 1) ** 1.6
    k = light * vig
    rgb = np.stack([r * k, gg * k, b * k], axis=-1)
    out = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
    # the eyes catch a faint red
    e = Image.new("RGB", (size, size), (0, 0, 0))
    ed = ImageDraw.Draw(e)
    for ex in (0.385, 0.615):
        x, y, rr = ex * size, 0.43 * size, 0.011 * size
        ed.ellipse((x - rr, y - rr * 0.7, x + rr, y + rr * 0.7), fill=(70, 6, 4))
    e = e.filter(ImageFilter.GaussianBlur(size * 0.006))
    return Image.fromarray(np.clip(np.asarray(out).astype(np.int16) + np.asarray(e).astype(np.int16), 0, 255).astype(np.uint8))


def icon(size):
    face = graded_face(size)
    img = Image.new("RGB", (size, size), (6, 6, 9))
    img.paste(face, (0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, int(size * 0.94), size, size), fill=BLOOD)   # a thin blood bar along the bottom
    return img


def text_w(d, t, f):
    b = d.textbbox((0, 0), t, font=f)
    return b[2] - b[0], b[3] - b[1]


def logo(w=2200, h=560):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    face = graded_face(h).convert("RGBA")
    # fade the face's edges into transparency
    m = Image.new("L", (h, h), 0)
    ImageDraw.Draw(m).ellipse((h * 0.06, h * 0.02, h * 0.94, h * 1.02), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(h * 0.08))
    face.putalpha(m)
    img.alpha_composite(face, (0, 0))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, int(h * 0.30))
    t = "THE UNCLE"
    tw, th = text_w(d, t, f)
    x = int(h * 0.82)
    y = int(h * 0.30)
    d.text((x + 4, y + 5), t, font=f, fill=(0, 0, 0, 220))
    d.text((x, y), t, font=f, fill=BONE + (255,))
    d.rectangle((x, y + th + int(h * 0.12), x + tw, y + th + int(h * 0.12) + 5), fill=BLOOD + (255,))
    f2 = ImageFont.truetype(FONT, int(h * 0.075))
    d.text((x, y + th + int(h * 0.17)), "12 BRIAR LANE  ·  FAMILY STAYS", font=f2, fill=(150, 140, 128, 255))
    return img.crop((0, 0, min(w, x + tw + 40), h))


def main():
    lg = logo()
    lg.save(ROOT / "assets/ui/logo/the_uncle_logo.png")
    # store icon + launcher icons
    icon(512).save(ROOT / "assets/store_assets/icon_512.png")
    icon(1024).save(ROOT / "assets/icons/main_1024x1024.png")
    icon(192).save(ROOT / "assets/icons/main_192x192.png")
    # adaptive: background solid, foreground = face inside the 66 % safe zone, monochrome = face luminance as alpha
    Image.new("RGB", (432, 432), (6, 6, 9)).save(ROOT / "assets/icons/adaptive_background_432x432.png")
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    f = graded_face(300).convert("RGBA")
    m = Image.new("L", (300, 300), 0)
    ImageDraw.Draw(m).ellipse((8, 2, 292, 300), fill=255)
    f.putalpha(m.filter(ImageFilter.GaussianBlur(10)))
    fg.alpha_composite(f, (66, 66))
    fg.save(ROOT / "assets/icons/adaptive_foreground_432x432.png")
    lum = ImageOps.grayscale(graded_face(300))
    lum = ImageEnhance.Contrast(lum).enhance(1.8)
    mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    white = Image.new("RGBA", (300, 300), (255, 255, 255, 255))
    white.putalpha(Image.fromarray((np.asarray(lum) > 70).astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(1)))
    mono.alpha_composite(white, (66, 66))
    mono.save(ROOT / "assets/icons/adaptive_monochrome_432x432.png")
    # boot splash (shown by Android/Godot while the engine starts): logo centred on black, 1920x1080
    sp = Image.new("RGB", (1920, 1080), (2, 2, 4))
    lw = 1100
    l2 = lg.resize((lw, int(lg.height * lw / lg.width)), Image.LANCZOS)
    sp.paste(l2, ((1920 - lw) // 2, (1080 - l2.height) // 2), l2)
    sp.save(ROOT / "assets/ui/logo/boot_splash.png")
    print("ok", lg.size)


if __name__ == "__main__":
    main()
