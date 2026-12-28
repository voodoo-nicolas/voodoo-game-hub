"""Turned (3D): paints the far side of the city that stands along the horizon (the sky draws it: turned2_look.gd SKY).
  python tools/turned2_skyline.py [--sheet out.jpg]
Writes games/turned2/tex/skyline.webp, 4096 x 320, all the way round (left edge = north, a quarter = west, the middle = south, three quarters
= east), 14 degrees high. Upper half: red = the far roofs, green = the near ones, blue = windows with a light in them. Lower half: red = the
smoke of the chimneys. Our own drawing, nothing licensed."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "games" / "turned2" / "tex" / "skyline.webp"
W, H, S = 4096, 160, 3
D = W * S / 360.0                       # drawn pixels to a degree
rng = np.random.default_rng(1871)


class Layer:
    def __init__(self):
        self.im = Image.new("L", (W * S, H * S), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, v=255):          # degrees: x round the horizon, y up; drawn twice where it hangs over the seam
        for off in (-360.0, 0.0, 360.0):
            q = [((x + off) * D, H * S - y * D) for x, y in pts]
            if max(p[0] for p in q) > 0 and min(p[0] for p in q) < W * S:
                self.d.polygon(q, fill=v)

    def box(self, x0, x1, y0, y1, v=255):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], v)

    def dome(self, x, y, r, up, v=255):
        self.poly([(x - r * math.cos(a), y + up * math.sin(a)) for a in np.linspace(0, math.pi, 25)], v)

    def spire(self, x, y, w, h):
        self.poly([(x - w, y), (x + w, y), (x, y + h)])
        self.box(x - 0.018, x + 0.018, y + h - 0.05, y + h + 0.30)
        self.box(x - 0.075, x + 0.075, y + h + 0.13, y + h + 0.17)


def roofs(la, win, step, tall, pots, lights):
    x = 0.0
    while x < 360.0:
        w = rng.uniform(*step)
        h = rng.uniform(*tall) * (1.0 + 0.22 * math.sin(math.radians(x * 3.0 + 40.0)))
        kind = rng.integers(0, 4)
        rise = rng.uniform(0.25, 0.55) * w * (0.8 if w < 1.2 else 0.45)
        la.box(x, x + w + 0.05, -0.5, h)
        if kind == 0:                                            # its gable to us
            la.poly([(x - 0.03, h), (x + w + 0.03, h), (x + w * 0.5, h + rise * 1.2)])
        elif kind == 1:                                          # a mansard with dormers
            la.poly([(x, h), (x + w, h), (x + w - 0.12 * w, h + rise), (x + 0.12 * w, h + rise)])
            for i in range(max(1, int(w / 0.8))):
                c = x + w * (i + 0.5) / max(1, int(w / 0.8))
                la.poly([(c - 0.10, h), (c + 0.10, h), (c + 0.10, h + rise * 0.75), (c, h + rise * 1.05), (c - 0.10, h + rise * 0.75)])
        else:
            la.poly([(x, h), (x + w, h), (x + w, h + rise * 0.6), (x, h + rise * 0.6)] if kind == 2 else [(x, h), (x + w, h), (x + w, h + rise)])
        for i in range(rng.integers(0, pots)):                   # chimney stacks with their pots
            c = x + rng.uniform(0.1, 0.9) * w
            top = h + rise + rng.uniform(0.12, 0.34)
            la.box(c - 0.09, c + 0.09, h, top)
            for j in (-0.055, 0.0, 0.055):
                la.box(c + j - 0.016, c + j + 0.016, top, top + 0.09)
        if lights > 0:
            n, m = int(w / 0.34), int(h / 0.42)
            for i in range(n):
                for j in range(m):
                    if rng.random() < lights:
                        cx, cy = x + (i + 0.5) * w / n, 0.22 + j * 0.42
                        win.box(cx - 0.045, cx + 0.045, cy, cy + 0.13, int(rng.integers(120, 255)))
        x += w


def cathedral(la, win, x, k):                                    # a great dome on its drum, two bell towers before it
    la.box(x - 2.3 * k, x + 2.3 * k, -0.5, 2.3 * k)
    la.poly([(x - 2.4 * k, 2.3 * k), (x + 2.4 * k, 2.3 * k), (x + 1.6 * k, 2.75 * k), (x - 1.6 * k, 2.75 * k)])
    la.box(x - 0.95 * k, x + 0.95 * k, 2.3 * k, 3.7 * k)
    for i in range(9):                                           # the light between the columns of the drum
        c = x + (i - 4) * 0.21 * k
        la.box(c - 0.035 * k, c + 0.035 * k, 2.95 * k, 3.45 * k, 120)
    la.box(x - 1.04 * k, x + 1.04 * k, 3.66 * k, 3.78 * k)
    la.dome(x, 3.78 * k, 0.88 * k, 1.28 * k)
    la.box(x - 0.17 * k, x + 0.17 * k, 5.0 * k, 5.45 * k)
    la.dome(x, 5.45 * k, 0.17 * k, 0.20 * k)
    la.box(x - 0.022, x + 0.022, 5.6 * k, 6.25 * k)
    la.box(x - 0.10 * k, x + 0.10 * k, 5.98 * k, 6.03 * k)
    for s in (-1, 1):
        c = x + s * 1.95 * k
        la.box(c - 0.34 * k, c + 0.34 * k, 2.0 * k, 3.5 * k)
        la.box(c - 0.09 * k, c + 0.09 * k, 2.75 * k, 3.2 * k, 110)
        la.box(c - 0.40 * k, c + 0.40 * k, 3.42 * k, 3.52 * k)
        la.dome(c, 3.52 * k, 0.27 * k, 0.42 * k)
        la.spire(c, 3.9 * k, 0.05 * k, 0.40 * k)
    for i in range(5):
        win.box(x + (i - 2) * 0.8 * k - 0.05, x + (i - 2) * 0.8 * k + 0.05, 1.2 * k, 1.75 * k, 150)


def minster(la, x, k):                                           # twin spires with pinnacles, the long nave behind
    la.box(x - 0.9 * k, x + 4.2 * k, -0.5, 1.9 * k)
    la.poly([(x - 0.6 * k, 1.9 * k), (x + 4.3 * k, 1.9 * k), (x + 4.0 * k, 2.6 * k), (x - 0.3 * k, 2.6 * k)])
    for i in range(9):
        la.spire(x + 0.7 * k + i * 0.42 * k, 1.9 * k, 0.045 * k, 0.32 * k)
    for s in (-1, 1):
        c = x + s * 0.62 * k
        la.box(c - 0.42 * k, c + 0.42 * k, -0.5, 3.5 * k)
        la.box(c - 0.12 * k, c + 0.12 * k, 2.5 * k, 3.2 * k, 110)
        la.spire(c, 3.5 * k, 0.36 * k, 2.6 * k)
        for q in (-1, 1):
            la.spire(c + q * 0.36 * k, 3.5 * k, 0.07 * k, 0.65 * k)


def tower(la, win, x, k):                                        # a town hall's clock tower
    la.box(x - 0.42 * k, x + 0.42 * k, -0.5, 4.3 * k)
    la.box(x - 0.52 * k, x + 0.52 * k, 3.2 * k, 3.3 * k)
    la.box(x - 0.52 * k, x + 0.52 * k, 4.25 * k, 4.38 * k)
    la.poly([(x - 0.42 * k, 4.38 * k), (x + 0.42 * k, 4.38 * k), (x + 0.12 * k, 5.2 * k), (x - 0.12 * k, 5.2 * k)])
    la.box(x - 0.15 * k, x + 0.15 * k, 5.2 * k, 5.4 * k)
    la.spire(x, 5.4 * k, 0.15 * k, 0.75 * k)
    win.dome(x, 3.77 * k, 0.24 * k, 0.24 * k, 255)
    win.dome(x, 3.77 * k, 0.24 * k, -0.24 * k, 255)


def stack(la, smoke, x, h, lean):                                # a factory's chimney, its smoke pulled out by the wind
    la.poly([(x - 0.17, -0.5), (x + 0.17, -0.5), (x + 0.10, h), (x - 0.10, h)])
    la.box(x - 0.14, x + 0.14, h - 0.16, h)
    for i in range(170):
        t = i / 169.0
        r = 0.10 + 1.05 * t ** 0.9
        px = x + lean * (6.5 * t ** 1.4) + rng.normal(0, 0.16) * (0.3 + t * 2.0)
        py = h + 0.10 + 2.3 * t ** 0.62 + rng.normal(0, 0.12) * (0.2 + t * 1.6)
        r2 = r * rng.uniform(0.30, 0.62)
        v = int(64 * (1.0 - t) ** 0.7 + 8)
        for off in (-360.0, 0.0, 360.0):
            cx, cy = (px + off) * D, H * S - py * D
            if -200 < cx < W * S + 200:
                puff = Image.new("L", smoke.size, 0) if False else None
                smoke_d.append((cx, cy, r2 * D, v))


smoke_d = []


def main():
    far, near, win = Layer(), Layer(), Layer()
    roofs(far, win, (0.7, 1.9), (1.0, 1.75), 3, 0.0)
    cathedral(far, win, 86.0, 1.12)                              # west: the sun goes down behind it
    minster(far, 268.0, 1.0)                                     # east, at the end of the street
    tower(far, win, 214.0, 0.92)
    minster(far, 160.0, 0.72)
    cathedral(far, win, 322.0, 0.62)
    for q in ((30.0, 0.8), (118.0, 0.95), (196.0, 0.7), (246.0, 0.85), (300.0, 0.9), (345.0, 0.75)):      # parish churches
        far.box(q[0] - 0.26, q[0] + 0.26, -0.5, 2.6 * q[1])
        far.spire(q[0], 2.6 * q[1], 0.25, 1.9 * q[1])
    roofs(near, win, (1.3, 3.2), (0.55, 1.25), 4, 0.16)
    for q in ((52.0, 3.7), (55.2, 3.2), (104.5, 4.0), (139.0, 3.6), (142.0, 4.2), (145.0, 3.4), (182.0, 3.7), (233.0, 3.9), (236.0, 3.3), (284.5, 3.8), (311.0, 3.5), (336.0, 3.9), (10.0, 3.6)):
        stack(far if q[1] < 3.65 else near, None, q[0], q[1], 1.0)
    small = (W, H)
    smoke = np.zeros((H, W), np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    for cx, cy, r, v in smoke_d:
        cx, cy, r = cx / S, cy / S, max(r / S, 0.8)
        x0, x1, y0, y1 = max(0, int(cx - 2.6 * r)), min(W, int(cx + 2.6 * r) + 1), max(0, int(cy - 2.6 * r)), min(H, int(cy + 2.6 * r) + 1)
        if x0 < x1 and y0 < y1:
            q = np.exp(-(((xx[y0:y1, x0:x1] - cx) ** 2 + (yy[y0:y1, x0:x1] - cy) ** 2) / (r * r)))
            smoke[y0:y1, x0:x1] = 1.0 - (1.0 - smoke[y0:y1, x0:x1]) * (1.0 - q * v / 255.0)
    a = [np.asarray(l.im.resize(small, Image.BOX)) for l in (far, near, win)]
    top = np.dstack(a)
    low = np.dstack([(np.clip(smoke, 0, 1) * 255).astype(np.uint8)] + [np.zeros((H, W), np.uint8)] * 2)
    low[0] = 0
    Image.fromarray(np.vstack([top, low])).save(OUT, lossless=True, quality=100, method=6)
    print(OUT, OUT.stat().st_size, "bytes")
    if "--sheet" in sys.argv:
        t = top.astype(np.float32) / 255
        sky = np.linspace(0.45, 0.80, H)[:, None, None] * np.array([1.0, 0.72, 0.55])
        im = sky * (1 - smoke[..., None] * 0.5) + smoke[..., None] * 0.5 * np.array([0.35, 0.30, 0.34])
        im = im * (1 - t[..., :1]) + t[..., :1] * np.array([0.52, 0.38, 0.36])
        im = im * (1 - t[..., 1:2]) + t[..., 1:2] * np.array([0.24, 0.19, 0.23])
        im += t[..., 2:3] * np.array([0.9, 0.6, 0.25])
        im = (np.clip(im, 0, 1) * 255).astype(np.uint8)
        Image.fromarray(np.vstack([im[:, i * 1024:(i + 1) * 1024] for i in range(4)])).save(sys.argv[sys.argv.index("--sheet") + 1], quality=90)


main()
