"""Turned (3D, id turned2): the small pictures: noise.webp, leaves.webp (alpha atlas), soft.webp, moon.webp.

    python tools/turned2_decals.py

Everything is drawn here in code (self-made). leaves.webp is a 4 x 2 atlas of 512 px cells:
0 autumn oak spray, 1 ivy spray, 2 bare twigs, 3 grass tuft, 4 fern, 5 fallen leaves, 6 crow, 7 smoke puff.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import turned2_textures as tx

OUT = os.path.join(tx.ROOT, "games", "turned2", "tex")
C = 512
rng = np.random.default_rng(8)


def leaf(d, x, y, a, ln, col, kind):
    """One leaf as a filled outline with a lighter vein."""
    pts = []
    n = 26
    for i in range(n):
        t = i / (n - 1)
        if kind == "oak":
            w = 0.30 * math.sin(math.pi * min(1, t * 1.05)) ** 0.8 * (0.78 + 0.30 * abs(math.sin(t * 11)))
        elif kind == "ivy":
            w = 0.52 * (1 - t) ** 0.8 * (0.62 + 0.5 * abs(math.cos(t * 6.6))) * min(1, t * 9)
        else:
            w = 0.16 * math.sin(math.pi * t) ** 0.7
        pts.append((t * ln, w * ln))
    out = pts + [(u, -v) for u, v in reversed(pts)]
    ca, sa = math.cos(a), math.sin(a)
    tr = lambda u, v: (x + u * ca - v * sa, y + u * sa + v * ca)
    d.polygon([tr(*p) for p in out], fill=col + (255,))
    lite = tuple(min(255, int(c * 1.35 + 12)) for c in col)
    d.line([tr(0, 0), tr(ln * 0.95, 0)], fill=lite + (255,), width=max(1, int(ln / 22)))
    for s in (1, -1):
        for t in (0.3, 0.5, 0.7):
            d.line([tr(ln * t, 0), tr(ln * (t + 0.16), s * ln * 0.13)], fill=lite + (255,), width=1)


def cell(fn):
    im = Image.new("RGBA", (C * 2, C * 2), (60, 45, 25, 0))
    fn(ImageDraw.Draw(im))
    return im.resize((C, C), Image.LANCZOS)


def pick(cols, k=0.25):
    c = np.array([int(cols[rng.integers(len(cols))][i:i + 2], 16) for i in (1, 3, 5)], "f8") * rng.uniform(1 - k, 1 + k) + rng.uniform(-5, 5, 3)
    return tuple(int(v) for v in np.clip(c, 0, 255))


def spray(kind, cols, n, size):
    def go(d):
        S = C * 2
        twigs = []
        for i in range(9):
            a = rng.uniform(0, 6.28)
            r = rng.uniform(0.25, 0.42) * S
            p = (S / 2 + math.cos(a) * r, S / 2 + math.sin(a) * r)
            d.line([(S / 2, S / 2), p], fill=(48, 36, 26, 255), width=7)
            twigs.append((a, r))
        for i in range(n):
            a, r = twigs[rng.integers(len(twigs))]
            r = r * rng.uniform(0.15, 1.05)
            leaf(d, S / 2 + math.cos(a) * r, S / 2 + math.sin(a) * r, a + rng.uniform(-1.3, 1.3), rng.uniform(*size), pick(cols), kind)
    return go


def twigs(d):
    S = C * 2

    def branch(x, y, a, ln, w):
        if w < 1.2 or ln < 14:
            return
        n = 5
        for i in range(n):
            x2, y2 = x + math.cos(a) * ln / n, y + math.sin(a) * ln / n
            d.line([(x, y), (x2, y2)], fill=(46, 38, 32, 255), width=max(2, int(w)))
            x, y, a = x2, y2, a + rng.uniform(-0.22, 0.22)
            if rng.random() < 0.55:
                branch(x, y, a + rng.choice([-1, 1]) * rng.uniform(0.4, 0.9), ln * rng.uniform(0.45, 0.7), w * 0.62)
        branch(x, y, a + rng.uniform(-0.3, 0.3), ln * 0.7, w * 0.7)
    for k in range(3):
        branch(S * (0.5 + 0.1 * (k - 1)), S * 0.99, -1.57 + 0.5 * (k - 1), S * 0.40, 15)


def tuft(d):
    S = C * 2
    for i in range(170):
        x = S * (0.5 + rng.normal(0, 0.15))
        h, b = S * rng.uniform(0.35, 0.93), rng.normal(0, 0.16) * S
        col = pick(["#5d6b34", "#74743c", "#8a7b45", "#43522a"])
        p = [(x + b * t * t, S * 0.995 - h * t) for t in np.linspace(0, 1, 9)]
        w = rng.uniform(4, 8)
        d.polygon([(q[0] - w * (1 - i_ / 8), q[1]) for i_, q in enumerate(p)] + [(q[0] + w * (1 - i_ / 8), q[1]) for i_, q in reversed(list(enumerate(p)))], fill=col + (255,))


def fern(d):
    S = C * 2
    for k in range(9):
        a = -1.57 + (k - 4) * 0.30 + rng.uniform(-0.08, 0.08)
        ln = S * rng.uniform(0.60, 0.90)
        for i in range(30):
            t = i / 29
            aa = a + (k - 4) * 0.10 * t * t
            x, y = S / 2 + math.cos(aa) * ln * t, S * 0.98 + math.sin(aa) * ln * t
            col = pick(["#4f5d2a", "#6f6a30", "#7f5f2a"], 0.15)
            for s in (1, -1):
                leaf(d, x, y, aa + s * 1.1, S * 0.12 * (1 - t) ** 0.7 + 4, col, "thin")


def ground(d):
    S = C * 2
    for i in range(130):
        leaf(d, rng.uniform(0.08, 0.92) * S, rng.uniform(0.08, 0.92) * S, rng.uniform(0, 6.28), rng.uniform(60, 120), pick(["#8a4a1c", "#a8652a", "#6b3a1e", "#8f7a35", "#5a3520"]), "oak")


def crow(d):
    S = C * 2
    b = (16, 17, 20, 255)
    d.ellipse([S * .28, S * .42, S * .68, S * .64], fill=b)
    d.ellipse([S * .60, S * .30, S * .78, S * .48], fill=b)
    d.polygon([(S * .75, S * .36), (S * .92, S * .41), (S * .75, S * .43)], fill=(40, 38, 36, 255))
    d.polygon([(S * .34, S * .50), (S * .04, S * .62), (S * .08, S * .68), (S * .42, S * .62)], fill=b)
    d.polygon([(S * .30, S * .46), (S * .58, S * .44), (S * .40, S * .66), (S * .14, S * .66)], fill=(26, 28, 34, 255))
    for x in (.46, .53):
        d.line([(S * x, S * .62), (S * x, S * .82)], fill=(36, 33, 30, 255), width=9)
        d.line([(S * (x - .03), S * .82), (S * (x + .06), S * .82)], fill=(36, 33, 30, 255), width=8)
    d.ellipse([S * .705, S * .355, S * .725, S * .375], fill=(190, 180, 150, 255))


def bleed(im):
    """Spreads the colours under the see-through part, so far-away mipmaps get no dark rims."""
    a = np.asarray(im, "f8")
    c, m = a[..., :3], a[..., 3:] / 255
    num, den = c * m, m.copy()
    for s in (2, 6, 18, 50):
        k = np.dstack([np.asarray(Image.fromarray(np.uint8(np.clip(num[..., i], 0, 255))).filter(ImageFilter.GaussianBlur(s)), "f8") for i in range(3)])
        w = np.asarray(Image.fromarray(np.uint8(den[..., 0] * 255)).filter(ImageFilter.GaussianBlur(s)), "f8")[..., None] / 255
        fill = k / np.maximum(w, 1e-3)
        c = np.where((m < 0.5) & (w > 0.02) & (den < 0.5), fill, c)
        den = np.maximum(den, (w > 0.02).astype("f8"))
        num = c * den
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), a[..., 3]]).astype("u1"), "RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    tx.N = 512
    tx.Y, tx.X = np.mgrid[0:512, 0:512] / 512
    ch = [tx.noise(1.7, 301, 1, 40), tx.noise(1.55, 302, 2, 70), tx.noise(1.25, 303, 4, 200), tx.noise(0.6, 304, 20, 255)]
    Image.fromarray((np.dstack(ch) * 255).astype("u1"), "RGBA").save(os.path.join(OUT, "noise.webp"), quality=88, method=4, exact=True)
    oak = ["#8a4a1c", "#a8652a", "#93581f", "#7a7430", "#6b3a1e"]
    ivy = ["#33472a", "#41582f", "#2a3a22", "#56663a", "#6a3a28"]
    puff = Image.new("RGBA", (C, C), (255, 255, 255, 0))
    yy, xx = np.mgrid[0:C, 0:C] / C - 0.5
    r = np.hypot(xx, yy) * 2
    a = np.clip(1 - r, 0, 1) ** 1.3 * np.clip(0.15 + 1.2 * tx.noise(1.8, 305, 2, 60), 0, 1)
    puff = Image.fromarray(np.dstack([np.full((C, C, 3), 235), a * 255]).astype("u1"), "RGBA")
    cells = [cell(spray("oak", oak, 150, (95, 165))), cell(spray("ivy", ivy, 150, (90, 150))), cell(twigs), cell(tuft), cell(fern), cell(ground), cell(crow), puff]
    at = Image.new("RGBA", (C * 4, C * 2), (60, 45, 25, 0))
    for i, c in enumerate(cells):
        at.paste(bleed(c) if i < 7 else c, (C * (i % 4), C * (i // 4)))
    at.save(os.path.join(OUT, "leaves.webp"), quality=86, method=4, alpha_quality=88, exact=True)
    # the moon, with its seas
    n = 256
    yy, xx = (np.mgrid[0:n, 0:n] / n - 0.5) * 2.1
    r = np.hypot(xx, yy)
    sea = np.asarray(Image.fromarray((tx.noise(2.2, 306, 1, 20) * 255).astype("u1")).resize((n, n), Image.BICUBIC), "f8") / 255
    fine = np.asarray(Image.fromarray((tx.noise(1.2, 307, 6, 120) * 255).astype("u1")).resize((n, n), Image.BICUBIC), "f8") / 255
    v = (0.66 + 0.34 * tx.ss(0.42, 0.60, sea)) * (0.86 + 0.28 * fine) * (0.75 + 0.25 * np.sqrt(np.clip(1 - r * r, 0, 1)))
    al = np.clip((1 - r) * 60, 0, 1)
    Image.fromarray((np.clip(np.dstack([v, v * 0.985, v * 0.94, al]), 0, 1) * 255).astype("u1"), "RGBA").save(os.path.join(OUT, "moon.webp"), quality=90, exact=True)
    print([(f, os.path.getsize(os.path.join(OUT, f)) // 1024) for f in os.listdir(OUT)])
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", at.size, (90, 100, 110, 255))
        bg.alpha_composite(at)
        bg.convert("RGB").resize((1024, 512)).save(sys.argv[1], quality=88)


if __name__ == "__main__":
    main()
