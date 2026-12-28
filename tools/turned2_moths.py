"""Turned (3D): paints the eight moths of the city (docs/turned2/CITY_SCRIPT.md, M.1-M.8), seen from above with their wings open.
  python tools/turned2_moths.py [--sheet out.jpg]
Writes games/turned2/tex/moths.webp: 4 x 2 cells of 256 pixels, in the order of MOTHS in turned2_text.gd. Our own drawing, nothing licensed."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "games" / "turned2" / "tex" / "moths.webp"
C = 256
S = 4                       # drawn four times as large
N = C * S
rng = np.random.default_rng(1900)


def curve(pts, n=14):
    """a closed smooth line through the points (Catmull-Rom); units: half the cell = 1, the body is at x 0, y runs down"""
    p = np.array(pts, float)
    out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out)


def px(p):
    return [((x + 1) * N / 2, (y + 1) * N / 2) for x, y in np.asarray(p)]


def mask(poly):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(px(poly), fill=255)
    return m


def speck(scale, lo, hi):
    n = max(4, N // scale)
    a = Image.fromarray((rng.random((n, n)) * 255).astype("uint8")).resize((N, N), Image.BICUBIC)
    return np.asarray(a, float)[..., None] / 255 * (hi - lo) + lo


FORE = [(0.02, -0.30), (0.34, -0.52), (0.72, -0.66), (0.90, -0.62), (0.86, -0.38), (0.72, -0.12), (0.40, -0.02), (0.06, -0.06)]
HIND = [(0.04, -0.10), (0.34, -0.08), (0.62, 0.02), (0.66, 0.24), (0.50, 0.46), (0.28, 0.50), (0.10, 0.34), (0.02, 0.10)]


class Moth:
    def __init__(self, fore=FORE, hind=HIND, size=1.0, wide=1.0):
        self.im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        k = np.array([size * wide, size])
        self.k = k
        self.fore, self.hind = curve(np.array(fore) * k), curve(np.array(hind) * k)

    def wing(self, which, base, edge, vein=0.25, grain=0.16):
        poly = getattr(self, which)
        m = mask(poly)
        a = np.zeros((N, N, 3)) + np.array(base, float)
        near = np.asarray(m.filter(ImageFilter.GaussianBlur(N * 0.030)), float)[..., None] / 255
        a = a * near ** 0.8 + np.array(edge, float) * (1 - near ** 0.8)              # darker to the edge
        a *= speck(8, 1 - grain, 1 + grain) * speck(40, 1 - grain, 1 + grain)
        w = Image.fromarray(np.clip(a, 0, 255).astype("uint8"), "RGB").convert("RGBA")
        d = ImageDraw.Draw(w, "RGBA")
        root = np.array([0.03, -0.18 if which == "fore" else 0.02]) * self.k
        for i in range(0, len(poly), 9):                                                 # the veins
            d.line(px([root, root + (poly[i] - root) * 0.96]), fill=(0, 0, 0, int(255 * vein * 0.35)), width=S)
        w.putalpha(m)
        self.im.alpha_composite(w)
        return m

    def on(self, m, draw):
        """draws a pattern that stays inside a wing"""
        w = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        draw(ImageDraw.Draw(w, "RGBA"))
        w = w.filter(ImageFilter.GaussianBlur(S * 0.5))
        al = np.minimum(np.asarray(w.getchannel("A")), np.asarray(m))
        w.putalpha(Image.fromarray(al))
        self.im.alpha_composite(w)

    def p(self, *q):
        return px([np.array(a) * self.k for a in q])

    def blob(self, d, x, y, rx, ry, c):
        (a, b), = self.p((x, y))
        rx, ry = rx * self.k[0] * N / 2, ry * self.k[1] * N / 2
        d.ellipse([a - rx, b - ry, a + rx, b + ry], fill=c)

    def wave(self, d, which, k, c, w, amp=0.02, n=5):
        """a wavy band across a wing, k of the way out"""
        a, b = ([(0.02, -0.30), (0.90, -0.62)], [(0.04, -0.05), (0.80, -0.14)]) if which == "fore" else ([(0.04, -0.10), (0.70, 0.0)], [(0.02, 0.12), (0.36, 0.54)])
        p0 = np.array(a[0]) + (np.array(a[1]) - a[0]) * k
        p1 = np.array(b[0]) + (np.array(b[1]) - b[0]) * k
        t = np.linspace(-0.08, 1.08, 60)[:, None]
        l = p0 + (p1 - p0) * t
        l[:, 0] += amp * np.sin(t[:, 0] * n * 6.28) + 0.05 * np.sin(t[:, 0] * 3.14)
        d.line(px(l * self.k), fill=c, width=int(w * S * 2), joint="curve")

    def done(self, body, stripe, skull=False, fat=1.0, feather=False):
        im = np.asarray(self.im).copy()
        half = N // 2
        im[:, :half] = im[:, half:][:, ::-1]                                             # the other side is the same
        out = Image.fromarray(im, "RGBA")
        d = ImageDraw.Draw(out, "RGBA")
        kx = self.k[1]
        for s in (-1, 1):                                                                # feelers
            q = curve([(0.02 * s, -0.40), (0.10 * s, -0.55), (0.22 * s, -0.66), (0.10 * s, -0.55)])[:28] * kx
            d.line(px(q), fill=tuple(int(v * 0.6) for v in body) + (255,), width=int(S * 1.6))
            if feather:
                for i in range(4, 28, 3):
                    a = q[i]
                    d.line(px([a - np.array([0.03 * s, -0.02]), a, a + np.array([-0.005 * s, -0.045])]), fill=tuple(int(v * 0.6) for v in body) + (255,), width=S)
        for i in range(26):                                                              # the body: rings
            t = i / 25
            y = (-0.34 + 0.76 * t) * kx
            r = fat * kx * (0.115 * np.sin(np.pi * min(1, 0.18 + t * 1.9)) ** 0.6 if t < 0.42 else 0.085 * (1 - ((t - 0.42) / 0.60) ** 2.2))
            r = max(r, 0.012)
            c = stripe if i % 4 == 0 and t > 0.42 else body
            f = 0.86 + 0.26 * ((i * 7) % 5) / 5
            (a, b), = px([(0, y)])
            R = r * N / 2
            d.ellipse([a - R, b - R * 0.62, a + R, b + R * 0.62], fill=tuple(int(min(255, v * f)) for v in c) + (255,))
        (a, b), = px([(0, -0.38 * kx)])
        R = 0.055 * fat * kx * N / 2
        d.ellipse([a - R, b - R, a + R, b + R], fill=tuple(int(v * 0.75) for v in body) + (255,))
        for s in (-1, 1):
            d.ellipse([a + s * R * 0.8 - R * 0.35, b - R * 0.5, a + s * R * 0.8 + R * 0.35, b + R * 0.2], fill=(12, 8, 6, 255))
        if skull:                                                                        # what she is named after
            (a, b), = px([(0, -0.225 * kx)])
            R = 0.075 * kx * N / 2
            d.ellipse([a - R, b - R, a + R, b + R * 0.8], fill=(214, 186, 120, 255))
            d.rectangle([a - R * 0.55, b + R * 0.4, a + R * 0.55, b + R * 1.2], fill=(206, 176, 110, 255))
            for s in (-1, 1):
                d.ellipse([a + s * R * 0.42 - R * 0.26, b - R * 0.35, a + s * R * 0.42 + R * 0.26, b + R * 0.25], fill=(24, 15, 10, 255))
                d.line([a + s * R * 0.2, b + R * 0.6, a + s * R * 0.2, b + R * 1.2], fill=(60, 40, 24, 255), width=S)
        return out.resize((C, C), Image.LANCZOS)


def hawk():
    f = [(0.02, -0.30), (0.40, -0.52), (0.84, -0.60), (0.98, -0.52), (0.82, -0.26), (0.56, -0.04), (0.28, 0.02), (0.05, -0.04)]
    h = [(0.04, -0.06), (0.28, 0.00), (0.52, 0.10), (0.48, 0.28), (0.30, 0.36), (0.12, 0.28), (0.02, 0.10)]
    m = Moth(f, h)
    a = m.wing("hind", (206, 150, 44), (150, 96, 26))
    m.on(a, lambda d: (m.wave(d, "hind", 0.52, (40, 24, 14, 235), 5), m.wave(d, "hind", 0.80, (40, 24, 14, 235), 7)))
    a = m.wing("fore", (62, 44, 32), (24, 17, 14), grain=0.30)
    m.on(a, lambda d: (m.wave(d, "fore", 0.34, (150, 116, 70, 170), 3, 0.03), m.wave(d, "fore", 0.60, (20, 13, 10, 200), 5, 0.03), m.wave(d, "fore", 0.70, (160, 122, 76, 170), 3, 0.03), m.blob(d, 0.44, -0.34, 0.018, 0.018, (232, 206, 140, 255))))
    return m.done((58, 40, 28), (200, 148, 46), skull=True, fat=1.5)


def peppered():
    m = Moth(size=0.94, wide=1.04)
    for w in ("hind", "fore"):
        a = m.wing(w, (46, 43, 42), (22, 20, 20), grain=0.22)
        m.on(a, lambda d: [m.blob(d, *q, r, r, (196, 192, 184, 210)) for q, r in zip(rng.uniform((0.1, -0.6), (0.85, 0.45), (46, 2)), rng.uniform(0.004, 0.011, 46))])
        m.on(a, lambda d: (m.wave(d, w, 0.42, (12, 11, 11, 190), 3, 0.03, 4), m.wave(d, w, 0.72, (12, 11, 11, 190), 3, 0.03, 4)))
    return m.done((40, 37, 36), (92, 88, 84), feather=True)


def tiger():
    m = Moth(size=0.98)
    a = m.wing("hind", (232, 106, 26), (190, 66, 14), vein=0.1)
    m.on(a, lambda d: [(m.blob(d, x, y, r * 1.25, r * 1.25, (30, 18, 14, 240)), m.blob(d, x, y, r, r, (38, 62, 120, 255))) for x, y, r in [(0.26, 0.10, 0.055), (0.46, 0.14, 0.065), (0.34, 0.32, 0.055), (0.54, 0.30, 0.035)]])
    a = m.wing("fore", (84, 48, 26), (52, 28, 16), vein=0.0)

    def lace(d):
        c = (238, 226, 200, 255)
        w = int(S * 7)
        for q in [[(0.10, -0.36), (0.26, -0.22), (0.16, -0.04)], [(0.30, -0.52), (0.46, -0.30), (0.40, 0.0)], [(0.26, -0.22), (0.46, -0.30), (0.70, -0.40), (0.88, -0.50)],
                  [(0.60, -0.66), (0.70, -0.40), (0.80, -0.14)], [(0.46, -0.30), (0.62, -0.12)]]:
            d.line(m.p(*q), fill=c, width=w, joint="curve")
    m.on(a, lace)
    return m.done((120, 62, 26), (226, 112, 30), fat=1.35)


def swallow():
    f = [(0.02, -0.30), (0.36, -0.58), (0.78, -0.78), (0.94, -0.76), (0.80, -0.44), (0.66, -0.14), (0.38, -0.02), (0.06, -0.06)]
    h = [(0.04, -0.10), (0.36, -0.10), (0.62, 0.02), (0.60, 0.24), (0.56, 0.60), (0.44, 0.44), (0.24, 0.40), (0.02, 0.12)]
    m = Moth(f, h, size=0.98)
    a = m.wing("hind", (238, 232, 172), (220, 210, 140), grain=0.06)
    m.on(a, lambda d: (m.wave(d, "hind", 0.55, (176, 158, 92, 220), 2, 0.0), m.blob(d, 0.52, 0.42, 0.02, 0.02, (140, 70, 40, 255)), m.blob(d, 0.46, 0.40, 0.012, 0.012, (120, 60, 34, 255))))
    a = m.wing("fore", (240, 235, 178), (222, 213, 146), grain=0.06)
    m.on(a, lambda d: (m.wave(d, "fore", 0.36, (176, 158, 92, 220), 2, 0.0), m.wave(d, "fore", 0.70, (176, 158, 92, 220), 2, 0.0)))
    return m.done((236, 230, 190), (222, 214, 168), fat=0.8)


def brass():
    m = Moth(size=0.86, wide=1.04)
    m.wing("hind", (128, 108, 92), (84, 68, 56))
    a = m.wing("fore", (104, 70, 44), (66, 42, 28))

    def shine(d):
        for q in [[(0.08, -0.34), (0.30, -0.50), (0.34, -0.06), (0.10, -0.06)], [(0.50, -0.60), (0.76, -0.66), (0.72, -0.16), (0.52, -0.08), (0.44, -0.28)]]:
            d.polygon(px(curve(np.array(q) * m.k)), fill=(214, 172, 62, 255))
            c = np.array(q).mean(0)
            d.polygon(px(curve((c + (np.array(q) - c) * 0.62) * m.k)), fill=(246, 222, 122, 255))
    m.on(a, shine)
    return m.done((112, 74, 46), (150, 112, 76), fat=1.2)


def clothes():
    f = [(0.02, -0.26), (0.34, -0.36), (0.74, -0.38), (0.88, -0.30), (0.72, -0.18), (0.36, -0.10), (0.04, -0.08)]
    h = [(0.04, -0.10), (0.34, -0.10), (0.66, -0.02), (0.62, 0.10), (0.34, 0.16), (0.10, 0.12)]
    m = Moth(f, h, size=0.72)
    a = m.wing("hind", (176, 156, 116), (148, 128, 92), grain=0.10)

    def fringe(d):
        for i in range(60):
            t = i / 59
            x = 0.30 + 0.40 * t
            d.line(m.p((x, 0.06), (x + 0.03, 0.24 - 0.10 * t)), fill=(190, 172, 132, 130), width=S)
    fr = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    fringe(ImageDraw.Draw(fr, "RGBA"))
    m.im.alpha_composite(fr)
    m.wing("fore", (214, 184, 112), (182, 146, 78), grain=0.10)
    return m.done((206, 172, 104), (176, 144, 86), fat=0.8)


def silver_y():
    m = Moth(size=0.90)
    a = m.wing("hind", (150, 132, 112), (74, 60, 52))
    m.on(a, lambda d: m.wave(d, "hind", 0.86, (56, 44, 38, 220), 9))
    a = m.wing("fore", (110, 96, 90), (58, 48, 46), grain=0.28)

    def letter(d):
        m.wave(d, "fore", 0.28, (54, 42, 40, 200), 4)
        m.wave(d, "fore", 0.66, (54, 42, 40, 200), 4)
        c = (250, 248, 236, 255)
        d.line(m.p((0.38, -0.40), (0.46, -0.30), (0.44, -0.18)), fill=c, width=int(S * 5.5), joint="curve")
        d.line(m.p((0.46, -0.30), (0.55, -0.40)), fill=c, width=int(S * 5.5))
    m.on(a, letter)
    return m.done((104, 88, 80), (150, 132, 116), fat=1.15)


def old_lady():
    f = [(0.02, -0.32), (0.36, -0.54), (0.74, -0.62), (0.94, -0.54), (0.90, -0.26), (0.78, -0.02), (0.42, 0.06), (0.06, -0.02)]
    m = Moth(f, size=1.0, wide=1.03)
    for w in ("hind", "fore"):
        a = m.wing(w, (74, 54, 42), (40, 28, 22), grain=0.26)
        m.on(a, lambda d: [m.wave(d, w, k, c, t, 0.03, 6) for k, c, t in [(0.24, (30, 20, 16, 200), 3), (0.36, (132, 108, 84, 190), 2), (0.56, (26, 17, 14, 210), 4), (0.66, (142, 118, 92, 190), 2), (0.84, (30, 20, 16, 200), 3)]])
    a = mask(m.fore)
    m.on(a, lambda d: (m.blob(d, 0.52, -0.34, 0.050, 0.060, (20, 13, 11, 230)), m.blob(d, 0.52, -0.34, 0.030, 0.040, (112, 88, 66, 230))))
    return m.done((66, 47, 36), (96, 74, 58), fat=1.3)


sheet = Image.new("RGBA", (C * 4, C * 2), (0, 0, 0, 0))
for i, f in enumerate([hawk, peppered, tiger, swallow, brass, clothes, silver_y, old_lady]):
    sheet.paste(f(), ((i % 4) * C, (i // 4) * C))
# colour runs on under the edge, so no dark rim shows where the picture is drawn small
a = np.asarray(sheet, float)
fat = np.asarray(sheet.filter(ImageFilter.GaussianBlur(5)), float)
k = a[..., 3:] / 255
fill = fat[..., :3] / np.maximum(fat[..., 3:] / 255, 0.02)
rgb = np.where(a[..., 3:] > 200, a[..., :3], np.clip(fill, 0, 255) * (1 - k) + a[..., :3] * k)
Image.fromarray(np.dstack([rgb, a[..., 3:]]).clip(0, 255).astype("uint8"), "RGBA").save(OUT, quality=88, method=6, exact=True)
print(OUT.name, OUT.stat().st_size // 1024, "KB")
if "--sheet" in sys.argv:
    bg = Image.new("RGB", sheet.size, (120, 118, 110))
    bg.paste(sheet, (0, 0), sheet)
    bg.save(sys.argv[sys.argv.index("--sheet") + 1], quality=90)
