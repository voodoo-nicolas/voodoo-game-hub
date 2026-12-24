"""Draws Bolt Towers' own textures (own work, no outside source):
    python tools/bolt_towers_art.py
games/bolt_towers/marks.png   4 x 4 white marks: one per nut colour (0-13), "?" (14), skull (15)
games/bolt_towers/wood.png    the turntable's wood; games/bolt_towers/bench.png the bench's planks"""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).resolve().parent.parent / "games/bolt_towers"
S = 512  # drawn big, saved at 128 a cell


def poly(n, r, rot=-90.0, r2=None):
    pts = []
    for i in range(n * (2 if r2 else 1)):
        a = math.radians(rot + 360.0 * i / (n * (2 if r2 else 1)))
        q = r2 if r2 and i % 2 else r
        pts.append((S / 2 + math.cos(a) * q, S / 2 + math.sin(a) * q))
    return pts


def cell(i):
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    c, w = S / 2, 64
    if i == 0: d.ellipse((c - 150, c - 150, c + 150, c + 150), fill=255)                      # disc
    elif i == 1: d.rectangle((c - 135, c - 135, c + 135, c + 135), fill=255)                  # square
    elif i == 2: d.polygon(poly(3, 200), fill=255)                                            # triangle
    elif i == 3: d.polygon(poly(5, 205, -90, 88), fill=255)                                   # star
    elif i == 4: d.polygon(poly(4, 200), fill=255)                                            # diamond
    elif i == 5: d.ellipse((c - 165, c - 165, c + 165, c + 165), outline=255, width=w)        # ring
    elif i == 6:                                                                              # plus
        d.rectangle((c - 40, c - 170, c + 40, c + 170), fill=255); d.rectangle((c - 170, c - 40, c + 170, c + 40), fill=255)
    elif i == 7:                                                                              # heart
        d.ellipse((c - 165, c - 140, c + 5, c + 30), fill=255); d.ellipse((c - 5, c - 140, c + 165, c + 30), fill=255)
        d.polygon([(c - 152, c - 5), (c, c - 75), (c + 152, c - 5), (c, c + 175)], fill=255)
    elif i == 8:                                                                              # two bars
        d.rectangle((c - 160, c - 120, c + 160, c - 40), fill=255); d.rectangle((c - 160, c + 40, c + 160, c + 120), fill=255)
    elif i == 9:                                                                              # cross
        d.line((c - 130, c - 130, c + 130, c + 130), fill=255, width=w + 8); d.line((c + 130, c - 130, c - 130, c + 130), fill=255, width=w + 8)
    elif i == 10: d.polygon(poly(3, 200, 90), fill=255)                                       # triangle down
    elif i == 11:                                                                             # moon
        d.ellipse((c - 165, c - 165, c + 165, c + 165), fill=255); d.ellipse((c - 70, c - 190, c + 240, c + 120), fill=0)
    elif i == 12: d.line([(c - 170, c + 70), (c - 60, c - 80), (c + 60, c + 70), (c + 170, c - 80)], fill=255, width=w, joint="curve")  # zigzag
    elif i == 13:                                                                             # four dots
        for dx in (-85, 85):
            for dy in (-85, 85): d.ellipse((c + dx - 58, c + dy - 58, c + dx + 58, c + dy + 58), fill=255)
    elif i == 14:                                                                             # question mark
        d.arc((c - 110, c - 190, c + 110, c + 30), 170, 90, fill=255, width=w)
        d.rectangle((c - 32, c - 10, c + 32, c + 80), fill=255); d.ellipse((c - 40, c + 115, c + 40, c + 195), fill=255)
    else:                                                                                     # skull
        d.ellipse((c - 165, c - 185, c + 165, c + 90), fill=255); d.rounded_rectangle((c - 95, c + 20, c + 95, c + 180), 30, fill=255)
        d.ellipse((c - 115, c - 75, c - 25, c + 25), fill=0); d.ellipse((c + 25, c - 75, c + 115, c + 25), fill=0)
        d.polygon([(c, c + 25), (c - 26, c + 75), (c + 26, c + 75)], fill=0)
        for dx in (-45, 0, 45): d.line((c + dx, c + 115, c + dx, c + 180), fill=0, width=14)
    return im.resize((128, 128), Image.LANCZOS)


def marks():
    a = Image.new("L", (512, 512), 0)
    for i in range(16):
        a.paste(cell(i), (i % 4 * 128, i // 4 * 128))
    im = Image.new("RGBA", (512, 512), (255, 255, 255, 0))
    im.putalpha(a)
    im.save(OUT / "marks.png")


def noise(h, w, fy, fx, rng):
    """Smooth noise that repeats at the edges."""
    g = rng.random((fy, fx))
    ys, xs = np.arange(h) * fy / h, np.arange(w) * fx / w
    y0, x0 = ys.astype(int), xs.astype(int)
    ty, tx = ys - y0, xs - x0
    ty, tx = (ty * ty * (3 - 2 * ty))[:, None], (tx * tx * (3 - 2 * tx))[None, :]
    y1, x1 = (y0 + 1) % fy, (x0 + 1) % fx
    return (g[y0][:, x0] * (1 - tx) + g[y0][:, x1] * tx) * (1 - ty) + (g[y1][:, x0] * (1 - tx) + g[y1][:, x1] * tx) * ty


def grain(h, w, rng, rings=9):
    warp = noise(h, w, 4, 2, rng) * 0.6 + noise(h, w, 8, 3, rng) * 0.25
    y = np.arange(h)[:, None] / h
    v = 0.5 + 0.5 * np.sin((y * rings + warp * 2.2) * 2 * np.pi)
    fine = noise(h, w, 128, 6, rng) * 0.6 + noise(h, w, 256, 12, rng) * 0.4
    return np.clip(0.55 * v ** 1.6 + 0.45 * fine, 0, 1)


def tint(v, dark, light):
    a, b = np.array(dark, float), np.array(light, float)
    return (a + (b - a) * v[..., None])


def wood():
    rng = np.random.default_rng(7)
    Image.fromarray(tint(grain(512, 512, rng), (150, 92, 46), (222, 160, 96)).astype("uint8")).save(OUT / "wood.png")
    rows = []
    for k in range(4):
        p = tint(grain(128, 512, rng, 3), (46, 58, 74), (84, 102, 122)) * (0.88 + 0.08 * k % 0.2)
        p[:3] *= 0.35
        p[3:6] *= 1.12
        rows.append(np.roll(p, int(rng.integers(0, 512)), axis=1))
    Image.fromarray(np.clip(np.vstack(rows), 0, 255).astype("uint8")).save(OUT / "bench.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    marks()
    wood()
    im = Image.new("RGB", (1536, 512), (60, 60, 70))
    m = Image.open(OUT / "marks.png"); im.paste(m, (0, 0), m)
    im.paste(Image.open(OUT / "wood.png"), (512, 0)); im.paste(Image.open(OUT / "bench.png"), (1024, 0))
    import sys
    if len(sys.argv) > 1: im.save(sys.argv[1])
