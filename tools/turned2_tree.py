"""Turned (3D, id turned2): paints the family tree that hangs in the church's book room (games/turned2/tex/family_tree.webp, self-made).

    python tools/turned2_tree.py [--sheet out.jpg]

It hangs the wrong way up for a tree, like a willow: the one name at the top, black and burnt but for its first and its last letter
(L, H), and everything comes down from it. The names are a hand nobody can read (the story never says them); two of them are real
places the game looks at: his on the left (LEFT), hers on the right (RIGHT). The alpha channel is no transparency: 0.5 = nothing, 1 =
the way from those two names up to where they meet and on to the top (turned2_mats.gd PICTURE lets it light up from below).
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "games", "turned2", "tex", "family_tree.webp")
W, H, K = 1024, 1792, 2                      # the picture, and how much larger it is drawn
LEVELS = 9
rng = np.random.default_rng(1644)


def noise(h, w, beta, seed, lo=1.0):
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((h, w)))
    k = np.hypot(np.fft.fftfreq(h, 1 / h)[:, None] * w / h, np.fft.rfftfreq(w, 1 / w)[None])
    v = np.fft.irfft2(f * np.where(k >= lo, 1 / np.maximum(k, 1e-6) ** beta, 0), s=(h, w))
    return np.clip(0.5 + v / (v.std() * 5), 0, 1)


def hand(d, x, y, w, h, col, seed, wide=1.0):
    """A name in an old hand: loops, stems and a flourish, no letters."""
    r = np.random.default_rng(seed)
    pts, px = [], x - w / 2
    n = max(4, int(w / (h * 0.62)))
    step = w / n
    for i in range(n):
        kind = r.integers(0, 5) if i else 5
        up = h * (1.0 if kind in (1, 5) else 0.46)
        lo = h * (0.42 if kind == 2 else 0.0)
        for q in range(7):
            t = q / 6 * 2 * math.pi
            bx = px + step * (q / 6) + math.sin(t) * step * (0.34 if kind != 3 else 0.12)
            by = y + h * 0.25 - (0.5 - 0.5 * math.cos(t)) * up + (lo if q == 5 else 0)
            pts.append((bx, by))
        px += step
    d.line(pts, fill=col, width=max(1, round(h * 0.085 * wide)), joint="curve")
    d.line([(x - w * 0.52, y + h * 0.40), (x - w * 0.1, y + h * 0.47), (x + w * 0.54, y + h * 0.36)], fill=col, width=max(1, round(h * 0.05 * wide)))


def curve(p, q, bend, n=26):
    """From p (above) down to q: it leaves straight down and arrives straight down."""
    out = []
    for i in range(n + 1):
        t = i / n
        a = (p[0], p[1] + (q[1] - p[1]) * 0.55)
        c = (q[0] + bend, q[1] - (q[1] - p[1]) * 0.50)
        x = (1 - t) ** 3 * p[0] + 3 * (1 - t) ** 2 * t * a[0] + 3 * (1 - t) * t * t * c[0] + t ** 3 * q[0]
        y = (1 - t) ** 3 * p[1] + 3 * (1 - t) ** 2 * t * a[1] + 3 * (1 - t) * t * t * c[1] + t ** 3 * q[1]
        out.append((x, y))
    return out


class Node:
    def __init__(self, x0, x1, lv, up=None):
        self.x0, self.x1, self.lv, self.up = x0, x1, lv, up
        self.x = (x0 + x1) / 2 + (rng.uniform(-0.10, 0.10) * (x1 - x0) if lv else 0)
        self.y = YS[lv] + (rng.uniform(-0.010, 0.010) if lv > 1 else 0)
        self.kids = []
        self.seed = int(rng.integers(1 << 30))


YS = [0.115, 0.215, 0.310, 0.402, 0.492, 0.580, 0.666, 0.750, 0.832, 0.908]


def grow():
    root = Node(0.075, 0.925, 0)
    row, rows = [root], [[root]]
    for lv in range(1, LEVELS + 1):
        new = []
        for a in row:
            room = a.x1 - a.x0
            most = max(1, int(room / [1, 0.8, 0.40, 0.20, 0.105, 0.068, 0.046, 0.034, 0.027, 0.022][lv]))
            n = min(most, 1 if lv == 1 else 2 if lv in (2, 3) else int(rng.integers(1, 4)))
            if n == 0 or lv > 5 and rng.random() < 0.09:
                continue
            cuts = np.cumsum(np.concatenate([[0], rng.uniform(0.7, 1.3, n)]))
            cuts = a.x0 + room * cuts / cuts[-1]
            for i in range(n):
                k = Node(cuts[i], cuts[i + 1], lv, a)
                a.kids.append(k)
                new.append(k)
        rows.append(new)
        row = new
    return root, rows


def count(a):
    a.n = 1 + sum(count(k) for k in a.kids)
    return a.n


def line_of(a):
    out = []
    while a:
        out.append(a)
        a = a.up
    return out


def main():
    root, rows = grow()
    count(root)
    w, h = W * K, H * K
    low = rows[-1]
    left = min(low, key=lambda a: abs(a.x - 0.215))
    right = min(low, key=lambda a: abs(a.x - 0.775))
    # the ground: chalk and glue on oak, gone the colour of tea
    big, mid, fine = noise(H, W, 1.7, 3, 1), noise(H, W, 1.2, 4, 6), noise(H, W, 0.5, 5, 60)
    base = np.array([0.80, 0.70, 0.50])[None, None] * (0.80 + 0.26 * big + 0.14 * (mid - 0.5) + 0.05 * (fine - 0.5))[..., None]
    yy, xx = np.mgrid[0:H, 0:W]
    edge = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)) / W
    base *= (0.62 + 0.38 * np.clip(edge / 0.16, 0, 1) ** 0.7)[..., None]
    im = Image.fromarray((np.clip(base, 0, 1) * 255).astype("u1")).resize((w, h), Image.BICUBIC)
    d = ImageDraw.Draw(im)
    way = Image.new("L", (w, h), 0)
    dw = ImageDraw.Draw(way)
    P = lambda a: (a.x * w, a.y * h)
    marked = set(line_of(left)) | set(line_of(right))

    def limb(pts, r0, r1, col, on=d):
        for i in range(len(pts) - 1):
            t = i / max(1, len(pts) - 2)
            r = (r0 + (r1 - r0) * t)
            on.line([pts[i], pts[i + 1]], fill=col, width=max(1, round(r * 2)))
            on.ellipse([pts[i + 1][0] - r, pts[i + 1][1] - r, pts[i + 1][0] + r, pts[i + 1][1] + r], fill=col)
    thick = lambda n: K * (0.8 + 1.55 * n ** 0.52)
    lines = []
    for row in rows[1:]:
        for a in row:
            lines.append((a, curve(P(a.up), P(a), rng.uniform(-0.012, 0.012) * w)))
    for dark, off, add in (((58, 42, 26), 0, 1.6 * K), ((104, 78, 48), -0.7 * K, 0), ((136, 106, 66), -1.8 * K, None)):     # its edge, its body, the light on its left
        for a, pts in lines:
            r0, r1 = min(thick(a.up.n) * 0.72, thick(a.n) * 1.5), thick(a.n)
            if add is None:
                r0, r1, q = r0 * 0.26, r1 * 0.26, [(x - r0 * 1.1, y) for x, y in pts]
            else:
                r0, r1, q = r0 + add, r1 + add, pts
            limb(q, r0, r1, dark)
    for a, pts in lines:
        if a in marked:
            limb(pts, 3.4 * K, 3.4 * K, 255, dw)
    # leaves on the thinner twigs
    for a, pts in lines:
        for _ in range(7 + (a.lv > 4) * 4):
            x, y = pts[int(rng.integers(4, len(pts)))]
            t, s = rng.uniform(0, 2 * math.pi), K * rng.uniform(5.0, 9.0)
            c = [(74, 92, 54), (92, 104, 58), (58, 78, 52), (118, 104, 52), (132, 82, 40)][int(rng.integers(0, 5))]
            x += math.cos(t) * s * 1.2
            y += math.sin(t) * s * 1.2
            q = [(x + math.cos(t + k) * s * r, y + math.sin(t + k) * s * r) for k, r in ((0, 1.25), (0.9, 0.52), (2.2, 0.55), (math.pi, 1.0), (-2.2, 0.55), (-0.9, 0.52))]
            d.polygon(q, fill=c, outline=(44, 50, 32))
            d.line([q[3], q[0]], fill=(44, 50, 32), width=1)
    # the names, each on its slip
    for lv, row in enumerate(rows):
        if lv == 0:
            continue
        ph = K * [0, 17, 15, 13, 11.5, 10, 8.6, 7.4, 6.4, 5.8][lv]
        for a in row:
            pw = min((a.x1 - a.x0) * w * 0.47, ph * 4.6)
            x, y = P(a)
            t = 0.05 * math.sin(a.seed)
            c, s_ = math.cos(t), math.sin(t)
            box = [(x + u * c - v * s_, y + u * s_ + v * c) for u, v in ((-pw, -ph), (-pw * 0.93, 0), (-pw, ph), (pw, ph), (pw * 0.93, 0), (pw, -ph))]
            d.polygon([(u + K * 1.6, v + K * 2.2) for u, v in box], fill=(70, 52, 32))
            d.polygon(box, fill=(226, 208, 162), outline=(92, 66, 36))
            if a in marked:
                dw.polygon(box, fill=200)
            hand(d, x, y, pw * 1.42, ph * 1.05, (52, 32, 22), a.seed, 1.25)
    # the one at the top: a cartouche, gilt, and the fire that somebody held to it
    x, y = P(root)
    pw, ph = 0.262 * w, 0.040 * h
    for g, col in ((10, (66, 46, 24)), (6, (170, 128, 58)), (2, (96, 70, 34)), (0, (222, 202, 152))):
        g *= K
        d.rounded_rectangle([x - pw - g, y - ph - g, x + pw + g, y + ph + g], radius=ph * 0.8 + g, fill=col)
    dw.rounded_rectangle([x - pw, y - ph, x + pw, y + ph], radius=ph * 0.8, fill=200)
    f = ImageFont.truetype(os.path.join(ROOT, "games", "turned2", "art", "title.ttf"), int(ph * 1.62))
    for ch, u in (("L", -0.735), ("H", 0.735)):
        d.text((x + pw * u + 2 * K, y + 2 * K), ch, font=f, fill=(120, 88, 40), anchor="mm")
        d.text((x + pw * u, y), ch, font=f, fill=(62, 24, 18), anchor="mm")
    # the border: a dark green band between two gilt lines
    m = 0.030 * w
    for g, col, t in ((0, (44, 58, 44), m * 0.86), (m * 0.86, (178, 138, 66), K * 4), (m * 0.02, (150, 112, 52), K * 5)):
        for i in range(int(t)):
            d.rectangle([g + i, g + i, w - 1 - g - i, h - 1 - g - i], outline=col)
    a = np.asarray(im.resize((W, H), Image.LANCZOS), "f8") / 255
    # the burn
    X, Y = (xx / W - root.x) / 0.200, (yy / H - root.y) / 0.030
    r = np.hypot(X, Y) + (noise(H, W, 1.3, 9, 8) - 0.5) * 1.1
    char = np.clip((1.02 - r) / 0.30, 0, 1)[..., None]
    brown = np.clip((1.62 - r) / 0.75, 0, 1)[..., None]
    a = a * (1 - brown * np.array([0.42, 0.62, 0.78]))
    a = a * (1 - char) + char * np.array([0.030, 0.026, 0.026]) * (0.6 + 0.9 * fine[..., None])
    # varnish, cracks, fly spots
    crack = np.clip(1 - np.abs(noise(H, W, 1.5, 12, 14) - 0.5) / 0.0035, 0, 1) * (noise(H, W, 2.0, 13, 3) > 0.50)
    a = a * (1 - 0.42 * crack)[..., None]
    spots = nd.gaussian_filter((rng.random((H, W)) > 0.99997).astype("f8"), 1.2)
    a = a * (1 - np.clip(spots * 9, 0, 0.6))[..., None]
    a = np.clip(a * (0.93 + 0.14 * mid)[..., None], 0, 1)
    m_ = np.asarray(way.filter(ImageFilter.GaussianBlur(1.5 * K)).resize((W, H), Image.LANCZOS), "f8") / 255
    out = np.dstack([a, 0.5 + 0.5 * m_])
    pic = Image.fromarray((out * 255 + 0.5).astype("u1"), "RGBA")
    pic.save(OUT, "webp", quality=86, method=5, exact=True)
    print("family_tree.webp", os.path.getsize(OUT) // 1024, "KB,", sum(map(len, rows)), "names; LEFT %.3f %.3f RIGHT %.3f %.3f" % (left.x, left.y, right.x, right.y),
          "MEET %.3f %.3f" % next((q.x, q.y) for q in line_of(left) if q in line_of(right)))
    if len(sys.argv) > 2 and sys.argv[1] == "--sheet":
        s = Image.new("RGB", (W * 2, H))
        s.paste(pic.convert("RGB"), (0, 0))
        s.paste(Image.fromarray((m_ * 255).astype("u1")), (W, 0))
        s.save(sys.argv[2], quality=88)


if __name__ == "__main__":
    main()
