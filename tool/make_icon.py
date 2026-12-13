#!/usr/bin/env python3
"""Simgeyi uygulamadaki pusulanın (aynı SVG koordinatları, renkler, harfler, Kâbe emojisi) birebir kopyası olarak üretir.
Gereken: pip install pillow ; Liberation Serif Bold ve Noto Color Emoji yazı tipleri."""
import math, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps

SERIF = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
EMOJI = "/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf"

GOOD, GOOD_SOFT = (0x35, 0xE5, 0x8B), (0xB9, 0xF5, 0xD4)   # index.html: --good / --good-soft
HUB, FACE_RING, LETTER = (245, 215, 110), (120, 145, 132), (168, 194, 179)
SS = 3


def radial(size, inner, outer):
    g = Image.radial_gradient("L").resize((size, size), Image.BICUBIC)
    return ImageOps.colorize(g, black=inner, white=outer).convert("RGBA")


def kaaba_glyph():
    """Orijinal buildKaaba algoritması: emojiyi çiz, görünen piksellere kırp, ağırlık merkeziyle ortala."""
    n = 240
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    f = ImageFont.truetype(EMOJI, 109)
    ImageDraw.Draw(im).text((n // 2, n // 2), "\U0001F54B", font=f, embedded_color=True, anchor="mm")
    px = im.load()
    x0 = y0 = n; x1 = y1 = -1; sx0 = sy0 = n; sx1 = sy1 = -1
    s = mx = my = 0.0
    for y in range(n):
        for x in range(n):
            a = px[x, y][3]
            if a < 24: continue
            x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
            s += a; mx += a * x; my += a * y
            if a >= 128:
                sx0, sx1, sy0, sy1 = min(sx0, x), max(sx1, x), min(sy0, y), max(sy1, y)
    cx = ((sx0 + sx1 + 1) / 2 + (mx / s + .5)) / 2
    cy = ((sy0 + sy1 + 1) / 2 + (my / s + .5)) / 2
    k = 27 / max(sx1 - sx0 + 1, sy1 - sy0 + 1)      # rozet birimi / piksel
    return im, (x0, y0, x1 - x0 + 1, y1 - y0 + 1), cx, cy, k


def render(S, k, with_bg):
    """S: tuval px, k: SVG birimi başına px (yüz yarıçapı 155 birim)."""
    W = S * SS; c = W / 2; K = k * SS
    img = radial(W, (28, 53, 41), (16, 28, 24)) if with_bg else Image.new("RGBA", (W, W), (0, 0, 0, 0))

    if with_bg:   # uygulamadaki drop-shadow(0 0 18px rgba(0,0,0,.55))
        sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse([c - 155 * K, c - 155 * K, c + 155 * K, c + 155 * K], fill=(0, 0, 0, 140))
        img = Image.alpha_composite(img, sh.filter(ImageFilter.GaussianBlur(18 * K * 0.5)))

    # yüz: radyal gradyan (#263d32 → #14251e) + #789184 halka (5 birim)
    face = radial(W, (38, 61, 50), (20, 37, 30))
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).ellipse([c - 155 * K, c - 155 * K, c + 155 * K, c + 155 * K], fill=255)
    img.paste(face, (0, 0), m)
    d = ImageDraw.Draw(img)
    ring = 3  # uygulamada 5; simgede daha ince
    d.ellipse([c - 156.5 * K, c - 156.5 * K, c + 156.5 * K, c + 156.5 * K], outline=FACE_RING, width=int(ring * K))

    # harfler (ekran görüntüsündeki yön: telefon 151.7°, iğne yukarıda)
    u = 151.7
    for lab, ang, size, col in (("N", 0, 25, GOOD), ("E", 90, 21, LETTER), ("S", 180, 21, LETTER), ("W", 270, 21, LETTER)):
        a = math.radians(ang - u)
        f = ImageFont.truetype(SERIF, int(size * K))
        d.text((c + 126 * K * math.sin(a), c - 126 * K * math.cos(a)), lab, font=f, fill=col, anchor="mm")

    # iğne
    P = lambda x, y: (c + x * K, c + y * K)
    d.polygon([P(0, -100), P(12, 0), P(0, -20), P(-12, 0)], fill=GOOD)
    d.polygon([P(0, 20), P(12, 0), P(0, 100), P(-12, 0)], fill=GOOD_SOFT)

    # rozet halkası (r=20, dolgu #14251e, çizgi 1.6)
    bx, by = c, c - 123 * K
    d.ellipse([bx - 20 * K, by - 20 * K, bx + 20 * K, by + 20 * K], fill=(20, 37, 30), outline=GOOD, width=max(2, int(1.6 * K)))

    # merkez
    d.ellipse([c - 11 * K, c - 11 * K, c + 11 * K, c + 11 * K], fill=HUB, outline=(255, 255, 255), width=int(3.2 * K))
    out = img.resize((S, S), Image.LANCZOS)

    # Kâbe emojisi: orijinaldeki gibi kırpılmış ve halkanın tam ortasında
    glyph, (gx, gy, gw, gh), cx, cy, gk = kaaba_glyph()
    crop = glyph.crop((gx, gy, gx + gw, gy + gh))
    sc = gk * k
    tw, th = max(1, round(gw * sc)), max(1, round(gh * sc))
    crop = crop.resize((tw, th), Image.LANCZOS)
    ox = S / 2 - (cx - gx) * sc
    oy = S / 2 - 123 * k - (cy - gy) * sc
    out.alpha_composite(crop, (round(ox), round(oy)))
    return out


if __name__ == "__main__":
    o = pathlib.Path(__file__).resolve().parent.parent / "assets/icon"
    o.mkdir(parents=True, exist_ok=True)
    render(1024, 3.05, True).convert("RGB").save(o / "icon.png")        # eski simge: tam büyük
    render(1024, 2.45, False).save(o / "icon_foreground.png")           # adaptif ön plan (güvenli bölge)
    print("ok")
