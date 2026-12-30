"""The Hunt (id sniper_hold): the pictures its 3D world is made of, painted in code (self-made, no source pictures).

    python tools/hunt_art.py [leaves] [ground] [turf] [clouds] [--sheet out.jpg]

Writes games/sniper_hold/art/*.webp:
  leaves  4 x 2 cells of 512 px (order = CELL_* in sniper_hold_plants.gd). red = light, green = where snow lies,
          blue = a warmer leaf here and there, alpha = its shape
  ground  three soft noises (red, green, blue), seamless, the same in every direction (no bands)
  turf    what lies underfoot, seamless: red = grass from above, green = forest floor / soil, blue = rock
  clouds  once round the horizon, 0..50 degrees up: red = cloud, green = its light; blue = high thin cloud, seamless
"""
import argparse
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "games", "sniper_hold", "art")
C = 512          # one cell
S = 2            # painted this much bigger


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Cell:
    """A picture to paint leaves on: x to the right, y up from the foot, both 0..1."""

    def __init__(self, seed):
        self.n = C * S
        self.im = Image.new("RGBA", (self.n, self.n), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.r = np.random.default_rng(seed)

    def p(self, q):
        return (q[0] * self.n, (1 - q[1]) * self.n)

    def poly(self, pts, l, snow=0.0, warm=0.0):
        v = lambda k: int(np.clip(k, 0, 1) * 255)
        self.d.polygon([self.p(q) for q in pts], fill=(v(l), v(snow), v(warm), 255))

    def line(self, a, b, w0, w1, l, snow=0.0, warm=0.0):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        k = np.hypot(*d)
        if k < 1e-6:
            return
        s = np.array([-d[1], d[0]]) / k
        self.poly([a - s * w0, a + s * w0, b + s * w1, b - s * w1], l, snow, warm)

    def leaf(self, a, an, long_, wide, l, warm=0.0, snow=0.0):
        """One leaf from its stalk: two halves, one in the light."""
        o = np.array([np.cos(an), np.sin(an)])
        s = np.array([-o[1], o[0]])
        a = np.array(a, float)
        us = np.linspace(0, 1, 9)
        w = wide * np.sin(np.pi * us ** 0.8) ** 0.85
        mid = [a + o * long_ * u for u in us]
        up = [m + s * k for m, k in zip(mid, w)]
        dn = [m - s * k for m, k in zip(mid, w)]
        lit = 0.10 if s[1] > 0 else -0.10
        self.poly(mid + up[::-1], l + lit, snow, warm)
        self.poly(mid + dn[::-1], l - lit, snow, warm)
        self.line(mid[0], mid[-2], 0.0016, 0.0008, l + 0.16, snow, warm)

    def done(self):
        parts = [np.asarray(c).astype("f4") for c in self.im.split()]
        al = parts[3] / 255
        small = lambda x: np.asarray(Image.fromarray(x).resize((C, C), Image.BOX))
        sa = small(al)
        rgb = np.dstack([small(x * al) for x in parts[:3]])
        # the colour runs on past the edge, so that no dark rim shows when the picture is drawn small
        out = np.where(sa[..., None] > 0.02, rgb / np.maximum(sa, 0.02)[..., None], 0)
        have = sa > 0.02
        for k in (3, 12, 48):
            w = nd.gaussian_filter(sa, k)
            fill = np.dstack([nd.gaussian_filter(rgb[..., i], k) for i in range(3)]) / np.maximum(w, 1e-4)[..., None]
            take = ~have & (w > 1e-3)
            out[take] = fill[take]
            have |= take
        return Image.fromarray(np.clip(np.dstack([out, sa * 255]), 0, 255).astype("u1"), "RGBA")


def needles(c, a, b, long_, l, step=0.0052):
    """A twig from a to b, thick with needles."""
    a, b = np.array(a), np.array(b)
    d = b - a
    k = np.hypot(*d)
    an = np.arctan2(d[1], d[0])
    n = max(int(k / step), 3)
    for i in range(n):
        u = i / n
        q = a + d * u
        for s in (-1, 1):
            t = an + s * (0.62 + c.r.uniform(-0.16, 0.16)) * (1 - 0.35 * u)
            m = long_ * (1 - 0.35 * u) * c.r.uniform(0.8, 1.15)
            v = l + c.r.uniform(-0.10, 0.12) + 0.10 * u
            c.line(q, q + m * np.array([np.cos(t), np.sin(t)]), 0.0026, 0.0009, v, 0.45 + 0.55 * u if c.r.random() < 0.72 else 0.1, 0.25 * c.r.random())
    c.line(a, b, 0.0028, 0.0012, l - 0.22, 0.2)


def fir():
    """A bough: twigs with air between them, dark at the stem and light at the tips, so that it still reads from far off."""
    c = Cell(1)
    stem = lambda u: np.array([0.5 + 0.012 * np.sin(u * 5), 0.01 + 0.965 * u])
    n = 10
    for lay in range(2):
        for i in range(n if lay else n - 2):
            u = (i + (0.30 if lay else 0.85)) / n * 0.93
            wide = 0.47 * np.sin(np.pi * min(u * 0.80 + 0.17, 1.0)) ** 0.75 * (1 - 0.60 * u ** 2.2)
            for s in (-1, 1):
                an = np.pi / 2 - s * (1.02 - 0.40 * u + c.r.uniform(-0.09, 0.09))
                m = wide * c.r.uniform(0.80, 1.10) * (1.0 if lay else 0.62)
                a = stem(u)
                way = np.array([np.cos(an), np.sin(an)])
                l0, l1 = ((0.20, 0.30), (0.34, 0.92))[lay]
                parts = 5
                for k in range(parts):
                    q0, q1 = a + way * m * k / parts, a + way * m * (k + 1) / parts
                    l = l0 + (l1 - l0) * ((k + 0.5) / parts) ** 0.8 + c.r.uniform(-0.05, 0.05)
                    if k in (1, 2, 3):
                        for z in (-1, 1):
                            w = an + z * 0.66
                            needles(c, q0, q0 + m * (0.25 - 0.04 * k) * np.array([np.cos(w), np.sin(w)]), 0.021, l, 0.0085)
                    needles(c, q0, q1, 0.026, l, 0.0075)
        needles(c, stem(0.0), stem(1.0), 0.030, (0.24, 0.55)[lay])
    c.line(stem(0), stem(0.9), 0.0085, 0.003, 0.24)
    return c.done()


def spray():
    """Twigs full of small leaves: seen as a heap, not as single coins."""
    c = Cell(2)
    for lay, l0 in enumerate((0.36, 0.54, 0.74)):
        for i in range((190, 210, 170)[lay]):
            an = c.r.uniform(0, 2 * np.pi)
            lobe = 0.415 + 0.040 * np.sin(an * 5 + 1) + 0.03 * np.sin(an * 9)
            rad = lobe * np.sqrt(c.r.random()) * (1.04 - 0.05 * lay)
            a = np.array([0.5, 0.5]) + rad * np.array([np.cos(an), np.sin(an)])
            t = an + c.r.uniform(-1.0, 1.0)
            m = c.r.uniform(0.056, 0.084)
            a = a - 0.5 * m * np.array([np.cos(t), np.sin(t)])
            a = np.clip(a, 0.10, 0.90)
            v = l0 + 0.16 * (a[1] - 0.45) + c.r.uniform(-0.09, 0.11)
            c.leaf(a, t, m, m * c.r.uniform(0.24, 0.32), v, max(c.r.normal(0.12, 0.22), 0), 0.55 * (a[1] > 0.4) * lay * 0.5)
    return c.done()


def frond():
    """A feather of a palm or a fern, from its foot up."""
    c = Cell(3)
    n = 46
    for i in range(n):
        u = (i + 0.5) / n
        m = 0.47 * np.sin(np.pi * (0.10 + 0.86 * u)) ** 0.62
        for s in (-1, 1):
            an = np.pi / 2 - s * (1.18 - 0.72 * u + c.r.uniform(-0.05, 0.05))
            a = np.array([0.5, 0.03 + 0.84 * u])
            mm = m * c.r.uniform(0.90, 1.04) * (1 - 0.42 * u ** 3)
            mid = a + 0.55 * mm * np.array([np.cos(an), np.sin(an)])
            an2 = an - s * 0.22
            b = mid + 0.45 * mm * np.array([np.cos(an2), np.sin(an2)])
            l = 0.62 + (0.12 if s > 0 else -0.04) + c.r.uniform(-0.10, 0.10)
            w = c.r.random() * 0.4
            c.line(a, mid, 0.0062, 0.0098, l - 0.12, 0.3, w)
            c.line(mid, b, 0.0098, 0.0012, l + 0.06, 0.5, w)
    c.line((0.5, 0.0), (0.5, 0.90), 0.0100, 0.003, 0.86, 0.2)
    return c.done()


def bark():
    rng = np.random.default_rng(4)
    n = C
    y, x = np.mgrid[0:n, 0:n] / n
    f = lambda sx, sy, s: nd.gaussian_filter(np.random.default_rng(s).random((n, n)), (sy, sx), mode="wrap")
    nz = lambda a: (a - a.min()) / (a.max() - a.min())
    w = nz(f(9, 44, 11)) * 0.16
    ridge = np.abs(np.sin((x * 7 + w * 6) * np.pi))
    ridge2 = np.abs(np.sin((x * 13 + w * 9 + 0.3) * np.pi))
    h = 0.6 * ridge ** 0.55 + 0.4 * ridge2 ** 0.7
    h *= 0.72 + 0.5 * nz(f(4, 13, 12))
    crack = ss(0.42, 0.36, nz(f(15, 2.6, 13)))
    h = h * (1 - 0.45 * crack)
    gx = np.roll(h, -2, 1) - np.roll(h, 2, 1)
    l = np.clip(0.34 + 0.52 * h + 0.55 * gx + 0.16 * (nz(f(1.2, 3.0, 14)) - 0.5), 0.12, 1)
    a = np.dstack([l, 0.25 + 0 * l, 0 * l, 1 + 0 * l])
    m = 64                                            # the last corner holds one flower (trunks stop short of it)
    v, u = (np.mgrid[0:m, 0:m] + 0.5) / m * 2 - 1
    d, an = np.hypot(u, v), np.arctan2(v, u)
    petal = d < 0.52 + 0.36 * np.abs(np.cos(an * 2.5)) ** 0.7
    a[-m:, -m:, 0] = np.where(d < 0.24, 0.40, 0.52 + 0.34 * np.clip(d, 0, 1) - 0.10 * (np.abs(np.cos(an * 2.5)) < 0.3))
    a[-m:, -m:, 1] = 0
    a[-m:, -m:, 3] = petal
    return Image.fromarray((a * 255).astype("u1"), "RGBA")


def broad():
    c = Cell(5)
    us = np.linspace(0, 1, 60)
    wide = 0.43 * np.sin(np.pi * us ** 0.72) ** 0.72
    for s in (-1, 1):
        for i in range(59):
            if c.r.random() < 0.07 and 8 < i < 52:
                continue                          # torn by the wind
            u0, u1 = us[i], us[i + 1] + 0.004
            lift = 0.09
            y0, y1 = 0.05 + 0.90 * u0, 0.05 + 0.90 * u1
            e0, e1 = min(y0 + lift * np.sin(np.pi * u0), 0.985), min(y1 + lift * np.sin(np.pi * u1), 0.985)
            l = 0.66 + (0.10 if s > 0 else -0.08) + (0.07 if i % 3 == 0 else 0.0) + c.r.uniform(-0.025, 0.025)
            w0, w1 = wide[i] * c.r.uniform(0.97, 1.0), wide[i + 1]
            q = [(0.5, y0), (0.5, y1), (0.5 + s * w1 * 0.55, (y1 + e1) / 2), (0.5 + s * w0 * 0.55, (y0 + e0) / 2)]
            c.poly(q, l - 0.05, 0.3, 0.05)
            c.poly([q[3], q[2], (0.5 + s * w1, e1), (0.5 + s * w0, e0)], l + 0.05, 0.4, 0.22)
    c.line((0.5, 0.0), (0.5, 0.955), 0.013, 0.003, 0.95, 0.2)
    return c.done()


def tuft():
    c = Cell(6)
    for lay, l0 in enumerate((0.42, 0.60, 0.80)):
        for i in range((34, 34, 30)[lay]):
            x = 0.5 + np.clip(c.r.normal(0, 0.12), -0.27, 0.27)
            lean = np.clip((x - 0.5) * 0.9 + c.r.normal(0, 0.10), -0.47 - (x - 0.5), 0.47 - (x - 0.5))
            foot = 0.02 + 1.5 * (x - 0.5) ** 2 + c.r.uniform(0, 0.05)      # a tuft is round below, not cut off
            tall = c.r.uniform(0.50, 0.95) * (1 - 0.7 * abs(lean) ** 1.6)
            pts = [np.array([np.clip(x + lean * u ** 1.8, 0.015, 0.985), foot + (tall - foot) * u * (1 - 0.10 * abs(lean) * u)]) for u in np.linspace(0, 1, 8)]
            l = l0 + c.r.uniform(-0.08, 0.10)
            warm = c.r.random() ** 2
            for k in range(7):
                w = lambda j: 0.0078 * (1 - (j / 7) ** 1.7) + 0.0009
                c.line(pts[k], pts[k + 1], w(k), w(k + 1), l * (0.50 + 0.50 * (k / 6) ** 0.6), 0.3, warm)
            if lay == 2 and i % 5 == 0:             # an ear of seeds
                d = pts[7] - pts[6]
                d /= np.hypot(*d)
                for k in range(9):
                    q = pts[7] - d * 0.010 * k
                    if q[1] < 0.975:
                        c.line(q, q + 0.020 * np.array([d[0] + (0.6 if k % 2 else -0.6), d[1] + 0.3]), 0.0034, 0.001, 0.92, 0.5, 0.9)
    return c.done()


def whole_fir():
    """A fir as it looks from far away. Its foot is the foot of the picture."""
    c = Cell(7)
    c.line((0.5, 0.0), (0.5, 0.9), 0.020, 0.004, 0.24)
    n = 30
    for i in range(n):
        u = i / (n - 1)                             # from the foot up: the upper boughs lie over the lower ones
        y = 0.105 + 0.855 * u
        wide = 0.465 * (1 - u) ** 0.80 + 0.022
        for k in range(15):
            s = c.r.uniform(-1, 1)
            m = wide * abs(s) * c.r.uniform(0.82, 1.10)
            side = np.sign(s)
            droop = 0.050 * (1 - u) + 0.010
            a = np.array([0.5 + side * m * 0.10, y + 0.018])
            b = np.array([0.5 + side * m, y - droop * (0.5 + abs(s)) + c.r.uniform(-0.008, 0.008)])
            l = 0.26 + 0.16 * u + 0.34 * abs(s) ** 1.3 + 0.20 * (k / 15) * (i % 3 == 0) - 0.12 * (i % 3 == 1) + c.r.uniform(-0.08, 0.08)
            q = [a + (b - a) * t + np.array([0, 0.014 * np.sin(np.pi * t)]) for t in (0, 0.33, 0.66, 1)]
            for j in range(3):
                c.line(q[j], q[j + 1], (0.013, 0.012, 0.008)[j] * (1.2 - 0.5 * u), (0.012, 0.008, 0.002)[j] * (1.2 - 0.5 * u), l + 0.05 * j, (0.3, 0.7, 1.0)[j] * (c.r.random() < 0.7))
            for j in range(5):                      # twigs hang down from it
                t = c.r.uniform(0.25, 1.0)
                e = a + (b - a) * t
                c.line(e, e + np.array([side * 0.010, -0.026 * (1.1 - 0.6 * u)]), 0.0050, 0.001, l - 0.12)
    c.line((0.5, 0.93), (0.5, 0.992), 0.006, 0.001, 0.74, 0.8)
    return c.done()


def whole_crown():
    """The crown of a leafy tree from far away."""
    c = Cell(8)
    lobes = [(0.5, 0.56, 0.24), (0.27, 0.45, 0.17), (0.73, 0.47, 0.17), (0.36, 0.74, 0.17), (0.62, 0.78, 0.17), (0.47, 0.35, 0.15), (0.20, 0.62, 0.13), (0.81, 0.64, 0.13), (0.50, 0.62, 0.15), (0.64, 0.33, 0.13), (0.33, 0.58, 0.13), (0.68, 0.61, 0.14)]
    deep = [0.0, 0.04, 0.04, 0.02, 0.02, 0.08, 0.06, 0.06, 0.20, 0.08, 0.18, 0.18]           # how far each heap stands out to you
    pts = []
    for q, (x, y, r) in enumerate(lobes):
        for i in range(int(2600 * r * r / 0.05)):
            a, k = c.r.uniform(0, 2 * np.pi), np.sqrt(c.r.random())
            z = np.sqrt(max(1 - k * k, 0))
            up = np.sin(a) * k
            pts.append((deep[q] + z * r + c.r.uniform(-0.02, 0.02), x + np.cos(a) * k * r, y + up * r, up, z))
    pts.sort(key=lambda p: p[0])
    for d, x, y, up, z in pts:
        x += c.r.normal(0, 0.006)
        y += c.r.normal(0, 0.006)
        if not (0.02 < x < 0.98 and 0.02 < y < 0.98):
            continue
        l = 0.46 + 0.40 * up + 0.08 * z + 0.22 * (y - 0.5) + c.r.uniform(-0.09, 0.09) - 0.14 * (z < 0.45 and up < 0)
        an = c.r.uniform(0, 2 * np.pi)
        o = 0.0105 * np.array([np.cos(an), np.sin(an)])
        s = 0.42 * np.array([-o[1], o[0]])
        q = np.array([x, y])
        c.poly([q - o, q + s, q + o, q - s], l, 0.9 * (up > 0.25), max(c.r.normal(0.1, 0.2), 0))
    return c.done()


CELLS = [fir, spray, frond, bark, broad, tuft, whole_fir, whole_crown]


def cell(i):
    return CELLS[i]()


def leaves():
    with Pool(4) as pool:
        cells = pool.map(cell, range(8), 1)
    o = Image.new("RGBA", (C * 4, C * 2))
    for i, c in enumerate(cells):
        o.paste(c, (i % 4 * C, i // 4 * C))
    o.save(os.path.join(OUT, "flora.webp"), "webp", quality=88, alpha_quality=92, method=5, exact=True)


# ------------------------------------------------ seamless noise


def fbm(n, seed, first, octaves, gain=0.55):
    """Seamless noise, the same in every direction. `first` = how many waves fit across it."""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    k = np.hypot(*np.meshgrid(f, f))
    o = np.zeros((n, n))
    for i in range(octaves):
        c = first * 2 ** i
        band = np.exp(-((k - c) / (0.45 * c)) ** 2)
        a = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * band))
        o += a / a.std() * gain ** i
    return o / o.std()


def to01(a, wide=2.3):
    return np.clip(0.5 + a / (2 * wide), 0, 1)


def ground():
    n = 512
    a = np.dstack([to01(fbm(n, 21, 3, 6)), to01(fbm(n, 22, 4, 6, 0.6)), to01(fbm(n, 23, 6, 5, 0.75))])
    Image.fromarray((a * 255).astype("u1")).save(os.path.join(OUT, "grain.webp"), "webp", quality=90, method=5)


class Tile:
    def __init__(self, n, seed, base):
        self.n = n
        self.im = Image.new("L", (n, n), int(base * 255))
        self.d = ImageDraw.Draw(self.im)
        self.r = np.random.default_rng(seed)

    def poly(self, pts, l):
        pts = np.array(pts)
        lo, hi = pts.min(0), pts.max(0)
        for ox in (-self.n, 0, self.n):
            for oy in (-self.n, 0, self.n):
                if hi[0] + ox > 0 and lo[0] + ox < self.n and hi[1] + oy > 0 and lo[1] + oy < self.n:
                    self.d.polygon([(x + ox, y + oy) for x, y in pts], fill=int(np.clip(l, 0, 1) * 255))

    def blade(self, a, an, long_, wide, bend, l):
        us = np.linspace(0, 1, 5)
        mid = [np.array([a[0] + long_ * u * np.cos(an + bend * u), a[1] + long_ * u * np.sin(an + bend * u)]) for u in us]
        s = np.array([-np.sin(an), np.cos(an)])
        w = wide * (1 - us ** 1.6) + 0.4
        self.poly([m + s * k for m, k in zip(mid, w)] + [m - s * k for m, k in zip(mid, w)][::-1], l)


def relief(h, k):
    """Light from the upper left on a height."""
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return k * (gx * 0.6 + gy * 0.8)


def turf():
    n = 1024
    # grass from above: tufts that lean their own way, dark between them
    t = Tile(n, 31, 0.20)
    clump = fbm(n, 32, 14, 3)
    way = fbm(n, 33, 5, 2)
    m = 26000
    for i in range(m):
        u = i / m
        x, y = t.r.random(2) * n
        q = clump[int(y), int(x)]
        l = 0.16 + 0.58 * u + 0.11 * q * u + t.r.uniform(-0.08, 0.08)
        t.blade((x, y), way[int(y), int(x)] * 1.4 + t.r.normal(0, 0.9), t.r.uniform(16, 38), t.r.uniform(1.3, 2.4), t.r.uniform(-0.7, 0.7), l)
    grass = np.asarray(t.im.filter(ImageFilter.GaussianBlur(0.6))).astype("f4") / 255
    # the forest floor: earth, old leaves, needles, twigs, small stones
    e = to01(fbm(n, 34, 10, 6, 0.7))
    t = Tile(n, 35, 0.4)
    t.im = Image.fromarray((np.clip(0.30 + 0.34 * (e - 0.5) + relief(e, 2.2), 0.05, 0.9) * 255).astype("u1"))
    t.d = ImageDraw.Draw(t.im)
    for i in range(3400):
        x, y = t.r.random(2) * n
        l = t.r.uniform(0.20, 0.52)
        t.blade((x, y), t.r.uniform(0, 6.3), t.r.uniform(10, 26), 0.8, t.r.uniform(-0.4, 0.4), l)
    for i in range(1150):
        x, y = t.r.random(2) * n
        an, m_, l = t.r.uniform(0, 6.3), t.r.uniform(9, 19), 0.24 + 0.44 * (i / 1150) + t.r.uniform(-0.10, 0.12)
        o, s = np.array([np.cos(an), np.sin(an)]), np.array([-np.sin(an), np.cos(an)])
        a = np.array([x, y])
        us = np.linspace(-1, 1, 9)
        w = m_ * 0.42 * (1 - us ** 2) ** 0.7
        t.poly([a + o * m_ * u + s * k + 2.5 for u, k in zip(us, w)] + [a + o * m_ * u - s * k + 2.5 for u, k in zip(us, w)][::-1], 0.08)
        t.poly([a + o * m_ * u + s * k for u, k in zip(us, w)] + [a + o * m_ * u for u in us][::-1], l + 0.06)
        t.poly([a + o * m_ * u - s * k for u, k in zip(us, w)] + [a + o * m_ * u for u in us][::-1], l - 0.05)
    for i in range(46):
        x, y = t.r.random(2) * n
        an, m_ = t.r.uniform(0, 6.3), t.r.uniform(60, 170)
        b = t.r.uniform(-0.4, 0.4)
        t.blade((x + 3, y + 3), an, m_, 3.4, b, 0.10)
        t.blade((x, y), an, m_, 3.0, b, t.r.uniform(0.36, 0.56))
    floor = np.asarray(t.im.filter(ImageFilter.GaussianBlur(0.6))).astype("f4") / 255
    # rock: slabs broken along cracks, worn, speckled
    r = np.random.default_rng(36)
    pts = r.random((46, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n].astype("f4")
    wx, wy = xx + 26 * fbm(n, 37, 5, 4), yy + 26 * fbm(n, 38, 5, 4)
    best = np.full((3, n, n), 1e9, "f4")
    who = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs((wx - px + n / 2) % n - n / 2)
        dy = np.abs((wy - py + n / 2) % n - n / 2) * 1.35
        d = np.hypot(dx, dy)
        near = d < best[0]
        best[1] = np.where(near, best[0], np.minimum(best[1], d))
        best[0] = np.where(near, d, best[0])
        who = np.where(near, i, who)
    gap = best[1] - best[0]
    f = fbm(n, 39, 8, 7, 0.68)
    f2 = fbm(n, 40, 3, 4, 0.6)
    crack = ss(0, 9, gap + 5 * ss(-0.2, 1.0, f2))             # many cracks have closed
    h = 0.10 * crack + 0.30 * f + 0.22 * r.random(46)[who]
    h = nd.gaussian_filter(h, 1.0, mode="wrap")
    rock = 0.52 + 0.12 * (nd.gaussian_filter(r.random(46)[who], 5, mode="wrap") - 0.5) + 0.07 * f + 0.05 * f2 + np.clip(relief(h, 1.5), -0.24, 0.24)
    rock = rock * (0.55 + 0.45 * crack) + 0.03 * r.normal(size=(n, n))
    a = np.dstack([np.clip(grass, 0, 1), np.clip(floor, 0, 1), np.clip(rock, 0, 1)])
    a = np.clip(a / a.mean((0, 1)) * 0.5, 0, 1)                    # all three equally bright: colours come from the region
    print("turf mean", a.mean((0, 1)).round(2), "spread", a.std((0, 1)).round(2))
    Image.fromarray((a * 255).astype("u1")).save(os.path.join(OUT, "turf.webp"), "webp", quality=82, method=5)


# ------------------------------------------------ clouds


def clouds():
    W, H = 2048, 512                     # 360 x 50 degrees; row 0 = 50 degrees up
    r = np.random.default_rng(51)
    al, li = np.zeros((H, W), "f4"), np.zeros((H, W), "f4")
    n1 = [np.tile(np.repeat(fbm(1024, 60 + k, 9, 6, 0.62)[:512], 1, 0), (1, 2)).astype("f4") for k in range(3)]
    todo = []
    for lay, (cnt, lo, hi, big) in enumerate(((40, 0.6, 3.4, 9.0), (19, 4.5, 11.0, 19.0), (8, 14.0, 25.0, 32.0))):
        x0 = r.random() * 360
        for i in range(cnt):
            todo.append((x0 + (i + r.uniform(-0.36, 0.36)) * 360 / cnt, r.uniform(lo, hi), big * r.uniform(0.55, 1.35)))
    for x, base, wide in todo:            # degrees; far ones first
        px = W / 360.0
        py = H / 50.0
        w2 = wide * 0.5
        tall = wide * r.uniform(0.15, 0.27)
        heads = [(r.uniform(-0.72, 0.72), r.uniform(0.20, 0.45), r.uniform(0.45, 1.0)) for _ in range(r.integers(3, 7))]
        x0, x1 = int((x - w2 * 1.35) * px), int((x + w2 * 1.35) * px)
        y0, y1 = int(max(H - (base + tall * 1.7) * py, 0)), int(min(H - (base - tall * 0.35) * py, H))
        yy, xx = np.mgrid[y0:y1, x0:x1].astype("f4")
        k = [q[yy.astype(int) % H, xx.astype(int) % W] for q in n1]
        q = wide * 0.030
        ax = xx / px - x + q * k[0]
        ay = (H - yy) / py - base + q * 0.8 * k[1]
        z = np.full(ax.shape, -1.0, "f4")
        for i in range(int(60 + wide * 3.0)):
            hx, hw, hh = heads[r.integers(len(heads))]
            u = np.clip(hx + hw * np.clip(r.normal(0, 0.5), -1, 1), -1.05, 1.05)
            cap = tall * (0.16 + hh * max(1 - ((u - hx) / hw) ** 2, 0)) * (1 - 0.6 * abs(u) ** 3)
            v = cap * r.random() ** 0.7
            rad = wide * r.uniform(0.045, 0.095) * (1.15 - 0.50 * v / tall) * (1.1 - 0.45 * abs(u))
            d2 = rad ** 2 - (ax - u * w2) ** 2 - (ay - v - rad * 0.35) ** 2
            z = np.maximum(z, np.where(d2 > 0, np.sqrt(np.maximum(d2, 0)) + 0.5 * wide * 0.15 * r.random(), -1))
        a = ss(0.0, wide * 0.045, z + wide * 0.012 * k[2]) * ss(-0.10 * tall, 0.10 * tall, ay)
        a *= 0.75 + 0.25 * ss(-0.1, 0.6, ay / tall)
        zz = nd.gaussian_filter(np.maximum(z, 0), wide * 0.16)
        gy = (np.roll(zz, 1, 0) - np.roll(zz, -1, 0)) / (2 / py)        # leans up: lit
        gx = (np.roll(zz, 1, 1) - np.roll(zz, -1, 1)) / (2 / px)
        l = 0.60 + 0.24 * np.clip(-gy, -1.3, 1.3) + 0.07 * np.clip(gx, -1, 1) + 0.28 * (np.clip(ay / tall, 0, 1.1) - 0.5) + 0.05 * k[2]
        l = np.clip(l, 0.08, 1)
        ix, iy = xx.astype(int) % W, yy.astype(int)
        li[iy, ix] = li[iy, ix] * (1 - a) + l * a
        al[iy, ix] = al[iy, ix] * (1 - a) + a
    li = np.where(al > 0.01, li / np.maximum(al, 0.01), 0.7)
    for k in (3, 8):                                                   # its light runs on past the edge
        b = nd.gaussian_filter(li * al, k, mode=("nearest", "wrap")) / np.maximum(nd.gaussian_filter(al, k, mode=("nearest", "wrap")), 1e-3)
        li = np.where(al > 0.25, li, np.where(nd.gaussian_filter(al, k, mode=("nearest", "wrap")) > 0.01, b, li))
    # high thin cloud: streaks combed by the wind
    a, b = fbm(1024, 71, 4, 6, 0.6)[:512], fbm(1024, 72, 3, 3)[:512]
    f = np.fft.fft2(np.random.default_rng(73).normal(size=(H, W)))
    ky, kx = np.meshgrid(np.fft.fftfreq(H) * H, np.fft.fftfreq(W) * H, indexing="ij")
    st = np.real(np.fft.ifft2(f * np.exp(-((kx + 0.4 * ky) / 7.0) ** 2 - ((ky - 0.4 * kx) / 46.0) ** 2)))
    st /= st.std()
    b2 = np.real(np.fft.ifft2(np.fft.fft2(np.random.default_rng(74).normal(size=(H, W))) * np.exp(-(np.hypot(kx, ky) / 3.2) ** 2)))
    b2 /= b2.std()
    thin = ss(-0.1, 1.7, b2 + 0.55 * st) * (0.55 + 0.45 * ss(-1, 1.5, st))
    o = np.dstack([al, li, thin])
    Image.fromarray((np.clip(o, 0, 1) * 255).astype("u1")).save(os.path.join(OUT, "skies.webp"), "webp", quality=86, method=5)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("what", nargs="*")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    for f in (leaves, ground, turf, clouds):
        if not a.what or f.__name__ in a.what:
            f()
            p = os.path.join(OUT, f.__name__ + ".webp")
            print(f.__name__, os.path.getsize(p) // 1024, "KB", flush=True)
    if a.sheet:
        o = Image.new("RGB", (2048, 2176), (0, 0, 0))
        l = Image.open(os.path.join(OUT, "flora.webp")).convert("RGBA")
        v = np.asarray(l).astype("f4") / 255
        col = np.dstack([v[..., 0] * (0.36 + 0.3 * v[..., 2]), v[..., 0] * 0.58, v[..., 0] * 0.24, v[..., 3]])
        bg = Image.new("RGBA", l.size, (150, 185, 215, 255))
        bg.alpha_composite(Image.fromarray((col * 255).astype("u1"), "RGBA"))
        o.paste(bg.convert("RGB"), (0, 0))
        c = np.asarray(Image.open(os.path.join(OUT, "skies.webp")).convert("RGB")).astype("f4") / 255
        y = np.linspace(1, 0, 512)[:, None, None]
        sky = np.array([0.80, 0.88, 0.93]) * (1 - y) + np.array([0.25, 0.50, 0.80]) * y
        sky = sky * (1 - 0.6 * c[..., 2:3] * y) + 0.6 * c[..., 2:3] * y
        lit = np.array([0.62, 0.70, 0.80]) * (1 - c[..., 1:2]) + np.array([1.0, 0.99, 0.96]) * c[..., 1:2]
        sky = sky * (1 - c[..., :1]) + lit * c[..., :1]
        o.paste(Image.fromarray((np.clip(sky, 0, 1) * 255).astype("u1")), (0, 1024))
        t = Image.open(os.path.join(OUT, "turf.webp")).convert("RGB").split()
        for i, tint in enumerate(((0.62, 0.80, 0.36), (0.78, 0.62, 0.42), (0.84, 0.82, 0.78))):
            g = np.asarray(t[i].resize((640, 640))).astype("f4")[..., None] * 1.5 * np.array(tint)
            o.paste(Image.fromarray(np.clip(g, 0, 255).astype("u1")), (i * 640, 1536))
        o.save(a.sheet, quality=88)


if __name__ == "__main__":
    main()
