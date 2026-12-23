"""Paints Archery Clash 2D's floating islands, armour, bows and icons (self-made, no source pictures).
Run: python tools/sky_archers_art.py   -> games/sky_archers/art/*.webp / *.png (about 40 s;
name regions to redraw only those: python tools/sky_archers_art.py meadow frost)
Islands: one per region (meadow, sunset, frost, ember) + skull, each wide (yours) and small (theirs).
The feet line sits FEET px from the top of the picture; 2 px = 1 world unit."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "games" / "sky_archers" / "art"
OUT.mkdir(parents=True, exist_ok=True)
FEET = 120


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def noise(rng, h, w, cell, octaves=4):
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for o in range(octaves):
        c = max(2, cell >> o)
        g = (rng.random((h // c + 3, w // c + 3)) * 255).astype(np.uint8)
        im = Image.fromarray(g).resize(((w // c + 3) * c, (h // c + 3) * c), Image.BICUBIC)
        out += amp * np.asarray(im, float)[:h, :w] / 255
        tot += amp
        amp *= .5
    return out / tot


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


REGIONS = {
    #          rock dark  rock mid   rock lit   grass dark grass mid  grass lit  rim light
    "meadow": ("131d3c", "33508a", "7fa6d8", "1c6b3c", "3fae4a", "a5ea6a", "6fc0ff"),
    "sunset": ("35152f", "8a4052", "f0a070", "8a5a1c", "d99a35", "ffe07a", "ffb070"),
    "frost":  ("16294a", "4d7fae", "b8e2f5", "7fb4dc", "dff2ff", "ffffff", "a0e8ff"),
    "ember":  ("160d12", "46303a", "8c6660", "3a2228", "6b4038", "c07050", "ff7a30"),
    "skull":  ("150d20", "3f3352", "8478a0", "33283c", "5e4f6e", "a090b4", "b060ff"),
}


def island(name, half, seed):
    rng = np.random.default_rng(seed)
    pal = [rgb(c) for c in REGIONS[name]]
    pad = 30
    w, depth = half * 4 + pad * 2, int(half * 2.35)
    h = FEET + depth + 50
    y, x = np.mgrid[0:h, 0:w].astype(float)
    u = (x - w / 2) / (half * 2)                 # -1..1 across the island
    v = (y - FEET) / depth                       # 0 at the feet line, 1 at the tip
    n1, n2, n3 = noise(rng, h, w, 64), noise(rng, h, w, 26, 3), noise(rng, h, w, 9, 2)
    # underside: several hanging teeth, not one cone
    edge = np.zeros(w)
    ux = u[0]
    for cx, wd, dp in [(-.05, .78, .92), (-.52, .42, .62), (.45, .5, .72), (.78, .24, .34), (-.84, .2, .3)]:
        t = np.clip(1 - np.abs((ux - cx) / wd), 0, 1)
        edge = np.maximum(edge, dp * t ** .72)
    jag = noise(rng, 4, w, 40, 4)[1] - .5
    edge = edge * (1 + .45 * jag) + .07
    edge *= smooth(1.0, .93, np.abs(ux))
    sil = smooth(0, .018, edge[None, :] - v) * smooth(-.03, -.01, v)
    # shading: facets (light from the upper left), strata, dark cracks, cooler and darker to the tip
    hgt = n1 * 1.0 + n2 * .55 + n3 * .12 + (1 - np.abs(u) ** 2) * .5
    facet = np.round((n1 * .6 + n2 * .4) * 9) / 9
    gy, gx = np.gradient(hgt * 26 + facet * 16)
    lit = np.clip(.60 - gx * .42 - gy * .34, 0, 1)
    strata = .5 + .5 * np.sin((v * 34 + n1 * 7 + u * 2.0))
    lit = np.clip(lit * .8 + strata * .13 - .04, 0, 1)
    under = np.clip(v / np.maximum(edge[None, :], .05), 0, 1)
    lit *= 1 - .55 * under ** 1.6
    lit *= 1 - .3 * smooth(-.2, 1, u)
    crack = smooth(.045, 0, np.abs(n2 - .5)) * smooth(.4, .6, n1)
    lit *= 1 - .55 * crack
    dk, md, lt = pal[0], pal[1], pal[2]
    t = lit[..., None]
    col = np.where(t < .5, dk + (md - dk) * t * 2, md + (lt - md) * (t - .5) * 2)
    # rim of light along the right / lower edge (sky glow), lava veins on ember, crystals of ice on frost
    e2 = smooth(.05, 0, edge[None, :] - v) * smooth(.1, .5, u + .5)
    col = col + pal[6] * (e2 * .55)[..., None]
    if name in ("ember", "skull"):
        vein = smooth(.028, 0, np.abs(n1 - .52)) * smooth(.05, .2, v) * (1 - under * .5)
        glow = smooth(.10, 0, np.abs(n1 - .52)) * smooth(.05, .2, v) * .35
        hot = rgb("ffb040") if name == "ember" else rgb("d08aff")
        col = col * (1 - vein[..., None]) + hot * vein[..., None] + pal[6] * glow[..., None] * .8
    # shadow under the turf lip, then the turf: hangs over the edge in blobs
    lip = .075 + .085 * noise(rng, 4, w, 30, 3)[2] + .035 * np.sin(ux * 40 + n1[0] * 9)
    lip = lip * smooth(1.02, .9, np.abs(ux))
    col *= (1 - .55 * smooth(lip + .09, lip, v) * smooth(lip - .02, lip, v))[..., None]
    turf = smooth(.012, 0, v - lip[None, :]) * smooth(-.03, -.012, v)
    g = np.clip(.62 - v / np.maximum(lip[None, :], .03) * .5 + (n3 - .5) * .9 + (n2 - .5) * .5, 0, 1)[..., None]
    gc = np.where(g < .5, pal[3] + (pal[4] - pal[3]) * g * 2, pal[4] + (pal[5] - pal[4]) * (g - .5) * 2)
    top = smooth(.02, -.012, v)[..., None]
    gc = gc * (1 - top * .7) + pal[5] * top * .7
    col = col * (1 - turf[..., None]) + gc * turf[..., None]
    a = np.maximum(sil, turf) * smooth(1.0, .985, np.abs(u))
    im = Image.fromarray((np.clip(np.dstack([col, a]), 0, 1) * 255).astype(np.uint8), "RGBA")
    # things on top, drawn 4x and shrunk
    S = 3
    big = Image.new("RGBA", (w * S, h * S))
    d = ImageDraw.Draw(big)
    c8 = lambda c, k=1.0, al=255: tuple(int(q) for q in np.clip(c * k * 255, 0, 255)) + (al,)
    P = lambda px, py: (px * S, py * S)
    clear = 62                                   # nothing tall in front of the archer in the middle
    for _ in range(int(half * 1.5)):             # grass blades
        px = rng.uniform(pad + 8, w - pad - 8)
        hh, lean = rng.uniform(5, 15), rng.uniform(-5, 5)
        d.polygon([P(px - 2, FEET + 3), P(px + 2, FEET + 3), P(px + lean, FEET - hh)], fill=c8(pal[4 if rng.random() < .5 else 5], rng.uniform(.75, 1.05)))
    side = -1 if seed % 2 else 1
    tx = w / 2 + side * half * 2 * .78
    if name in ("meadow", "sunset"):
        d.polygon([P(tx - 6, FEET + 2), P(tx + 6, FEET + 2), P(tx + 3, FEET - 46), P(tx - 3, FEET - 46)], fill=c8(rgb("5a3a28")))
        for k in range(46):
            an, rr = rng.uniform(0, 6.28), rng.uniform(0, 1) ** .6
            cx, cy = tx + np.cos(an) * rr * 32, FEET - 66 + np.sin(an) * rr * 28
            r = rng.uniform(8, 13)
            sh = np.clip(.62 - (cy - FEET + 66) / 80 - (cx - tx) / 130 + k / 150, .4, 1.15)
            d.ellipse([*P(cx - r, cy - r), *P(cx + r, cy + r)], fill=c8(pal[4] if name == "meadow" else rgb("e8703a"), sh))
        for k in range(7):
            px = rng.uniform(pad + 20, w - pad - 20)
            if abs(px - w / 2) > clear:
                fc = rgb(["ff8ac0", "ffe066", "ffffff"][k % 3])
                d.ellipse([*P(px - 4, FEET - 12), *P(px + 4, FEET - 4)], fill=c8(fc))
                d.ellipse([*P(px - 1.5, FEET - 9.5), *P(px + 1.5, FEET - 6.5)], fill=c8(rgb("c06020")))
    elif name == "frost":
        for k in range(3):                       # a fir with snow
            yy, ww = FEET - 14 - k * 22, 30 - k * 8
            d.polygon([P(tx - ww, yy), P(tx + ww, yy), P(tx, yy - 38)], fill=c8(rgb("2c6a86"), .9 + k * .1))
            d.polygon([P(tx - ww * .5, yy - 19), P(tx + ww * .4, yy - 15), P(tx, yy - 38)], fill=c8(rgb("f2fbff")))
        for k in range(9):                       # icicles under the lip
            px = rng.uniform(pad + 14, w - pad - 14)
            ln = rng.uniform(14, 38)
            d.polygon([P(px - 4, FEET + 18), P(px + 4, FEET + 18), P(px, FEET + 18 + ln)], fill=c8(rgb("d8f4ff"), 1, 215))
    elif name == "ember":
        for k, (ox, hh) in enumerate([(-14, 40), (0, 66), (15, 34)]):   # glowing crystals
            d.polygon([P(tx + ox - 8, FEET + 2), P(tx + ox + 8, FEET + 2), P(tx + ox + 6, FEET - hh * .7), P(tx + ox, FEET - hh), P(tx + ox - 6, FEET - hh * .7)], fill=c8(rgb("ff6a20")))
            d.polygon([P(tx + ox - 8, FEET + 2), P(tx + ox - 1, FEET + 2), P(tx + ox, FEET - hh), P(tx + ox - 6, FEET - hh * .7)], fill=c8(rgb("ffc060")))
    else:                                        # gravestone + bones
        d.rounded_rectangle([*P(tx - 20, FEET - 58), *P(tx + 20, FEET + 3)], 18 * S, fill=c8(rgb("8a82a0")))
        d.rounded_rectangle([*P(tx - 15, FEET - 53), *P(tx + 20, FEET + 3)], 15 * S, fill=c8(rgb("6a6280")))
        d.rectangle([*P(tx - 2.5, FEET - 44), *P(tx + 2.5, FEET - 14)], fill=c8(rgb("2a2432")))
        d.rectangle([*P(tx - 10, FEET - 36), *P(tx + 10, FEET - 31)], fill=c8(rgb("2a2432")))
    if name in ("meadow", "sunset", "skull"):    # vines / roots off the edge
        for k in range(8):
            px = rng.uniform(pad + 12, w - pad - 12)
            ln, sw = rng.uniform(24, 62), rng.uniform(-8, 8)
            pts = [P(px + np.sin(q * 2.2) * sw, FEET + 14 + ln * q) for q in np.linspace(0, 1, 9)]
            vc = pal[3] if name != "skull" else rgb("4a3a58")
            d.line(pts, fill=c8(vc, 1.05), width=int(2.4 * S), joint="curve")
            if name != "skull":
                for q in (3, 5, 7):
                    d.ellipse([pts[q][0] - 4 * S, pts[q][1] - 2.4 * S, pts[q][0] + 4 * S, pts[q][1] + 2.4 * S], fill=c8(pal[4], .9))
    im.alpha_composite(big.resize((w, h), Image.LANCZOS))
    im.save(OUT / f"island_{name}_{'big' if half > 120 else 'small'}.webp", quality=88, method=5)
    return im


# ---------- armour: five looks, three pieces, facing right ----------
TIERS = [("7a4a26", "b87a42", "e8b878", "3a2010"), ("8a4a1e", "d08a3e", "ffd090", "4a2408"), ("4a5262", "8c98ac", "dce6f4", "20242e"),
         ("3a5a86", "7eb0e0", "f0faff", "142840"), ("a86a08", "f4c02e", "fff4a8", "5a3400"), ("5a1030", "c8264a", "ff9a70", "1c0612")]
C, K = 128, 4


def shade(mask, tier, rng, light=(-.55, -.8)):
    """A rounded metal look from a flat shape: distance to the edge gives the bulge."""
    a = np.asarray(mask.resize((C, C), Image.LANCZOS), float) / 255
    b = np.zeros_like(a)
    for r in (2, 4, 7, 11):
        b += np.asarray(mask.resize((C, C), Image.LANCZOS).filter(ImageFilter.GaussianBlur(r)), float) / 255 * r
    gy, gx = np.gradient(b)
    lit = np.clip(.5 + (gx * -light[0] + gy * -light[1]) * .62, 0, 1)
    lit = np.clip(lit + (noise(rng, C, C, 16, 3) - .5) * (.28 if tier == 0 else .10), 0, 1)
    dk, md, lt, _ = [rgb(q) for q in TIERS[tier]]
    t = lit[..., None]
    col = np.where(t < .5, dk + (md - dk) * t * 2, md + (lt - md) * (t - .5) * 2)
    edge = smooth(.0, .5, a) - smooth(.75, 1, np.asarray(mask.resize((C, C), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.2)), float) / 255)
    col = col * (1 - .6 * np.clip(edge, 0, 1))[..., None]
    return Image.fromarray((np.clip(np.dstack([col, a]), 0, 1) * 255).astype(np.uint8), "RGBA")


def armour():
    sheet = Image.new("RGBA", (C * 3, C * len(TIERS)))
    for t in range(len(TIERS)):
        rng = np.random.default_rng(40 + t)
        ink = tuple(int(q * 255) for q in rgb(TIERS[t][3])) + (255,)
        hi = tuple(int(q * 255) for q in rgb(TIERS[t][2])) + (255,)
        md = tuple(int(q * 255) for q in rgb(TIERS[t][1])) + (255,)
        for p in range(3):
            m = Image.new("L", (C * K, C * K))
            d = ImageDraw.Draw(m)
            q = lambda *pts: [(x * K, y * K) for x, y in pts]
            over = Image.new("RGBA", (C * K, C * K))
            o = ImageDraw.Draw(over)
            if p == 0:      # helmet: dome, cheek guard, open to the right; plume from iron up
                d.pieslice([22 * K, 26 * K, 106 * K, 118 * K], 180, 360, fill=255)
                d.polygon(q((22, 71), (68, 71), (62, 86), (58, 104), (38, 108), (24, 92)), fill=255)
                d.rectangle([22 * K, 62 * K, 108 * K, 75 * K], fill=255)
                o.rectangle([22 * K, 63 * K, 109 * K, 74 * K], fill=ink)
                o.rectangle([23 * K, 64 * K, 108 * K, 71 * K], fill=hi)
                for x in (32, 50, 68, 86, 100):
                    o.ellipse([(x - 2) * K, 65.5 * K, (x + 2) * K, 69.5 * K], fill=ink)
                o.line(q((64, 27), (64, 62)), fill=ink, width=3 * K)
                if t in (1, 2, 3, 4):  # crest
                    cc = [None, (200, 60, 40), (60, 120, 210), (235, 235, 250), (220, 40, 60)][t]
                    pts = [(64 + np.cos(a) * r, 74 + np.sin(a) * r) for r, rev in ((66, 1), (45, -1)) for a in np.linspace(-2.7, -1.15, 20)[::rev]]
                    im2 = Image.new("RGBA", over.size)
                    d2 = ImageDraw.Draw(im2)
                    d2.polygon(q(*pts), fill=cc + (255,))
                    for a in np.linspace(-2.65, -1.2, 13):
                        d2.line(q((64 + np.cos(a) * 47, 74 + np.sin(a) * 47), (64 + np.cos(a) * 65, 74 + np.sin(a) * 65)), fill=tuple(int(v * .65) for v in cc) + (255,), width=2 * K)
                    over = Image.alpha_composite(im2, over)
                    o = ImageDraw.Draw(over)
                if t == 5:             # horns
                    d.polygon(q((30, 50), (6, 40), (2, 8), (16, 26), (44, 34)), fill=255)
                    d.polygon(q((80, 32), (98, 6), (100, 34), (98, 48)), fill=255)
            elif p == 1:    # chest plate with a shoulder guard
                d.polygon(q((30, 18), (98, 18), (106, 44), (96, 78), (90, 112), (38, 112), (32, 78), (22, 44)), fill=255)
                o.line(q((64, 24), (64, 108)), fill=ink, width=2 * K)
                o.line(q((34, 52), (64, 66), (94, 52)), fill=ink, width=3 * K, joint="curve")
                for yy in (80, 94):
                    o.line(q((35, yy), (92, yy)), fill=ink, width=2 * K)
                o.rectangle([36 * K, 105 * K, 92 * K, 113 * K], fill=hi, outline=ink, width=K)
                if t >= 2:
                    gem = [None, None, (90, 200, 255), (255, 210, 60), (230, 40, 60), (255, 150, 40)][t]
                    o.polygon(q((64, 34), (72, 44), (64, 56), (56, 44)), fill=gem + (255,), outline=ink)
                    o.polygon(q((64, 34), (68, 43), (61, 45)), fill=(255, 255, 255, 170))
            else:           # greave: one shin guard with a knee cap
                d.ellipse([38 * K, 8 * K, 90 * K, 52 * K], fill=255)
                d.polygon(q((42, 40), (86, 40), (80, 112), (92, 122), (46, 122), (48, 112)), fill=255)
                o.arc([40 * K, 12 * K, 88 * K, 52 * K], 10, 170, fill=ink, width=3 * K)
                o.line(q((64, 56), (64, 110)), fill=hi, width=3 * K)
                for yy in (66, 94):
                    o.line(q((45, yy), (83, yy)), fill=ink, width=2 * K)
            cell = shade(m, t, rng)
            cell.alpha_composite(over.resize((C, C), Image.LANCZOS))
            sheet.alpha_composite(cell, (p * C, t * C))
    sheet.save(OUT / "armor.webp", quality=90, method=5)
    return sheet


# ---------- icons: 128 px each, one row ----------
ICONS = ["arrow", "fire", "ice", "blast", "shield", "triple", "repair", "bow", "arm", "heart", "coin", "levels", "armory", "records", "options", "lock", "again"]


def icons():
    n = len(ICONS)
    sheet = Image.new("RGBA", (C * n, C))
    q = lambda *pts: [(x * K, y * K) for x, y in pts]
    INK = (16, 18, 34, 255)
    for i, name in enumerate(ICONS):
        im = Image.new("RGBA", (C * K, C * K))
        d = ImageDraw.Draw(im)

        def poly(pts, fill, w=4):
            d.polygon(q(*pts), fill=fill)
            d.line(q(*pts, pts[0], pts[1]), fill=INK, width=w * K, joint="curve")

        def shot(x0, y0, x1, y1, head, fl, wd=8):
            v = np.array([x1 - x0, y1 - y0], float); L = np.hypot(*v); v /= L; nn = np.array([-v[1], v[0]])
            a, b = np.array([x0, y0]), np.array([x1, y1])
            d.line(q(tuple(a), tuple(b)), fill=INK, width=(wd + 6) * K)
            d.line(q(tuple(a), tuple(b)), fill=(176, 122, 66, 255), width=wd * K)
            h = wd * 2.2
            poly([tuple(b + v * h * 1.3), tuple(b + nn * h - v * 4), tuple(b + v * 3), tuple(b - nn * h - v * 4)], head)
            for s in (-1, 1):
                poly([tuple(a - v * 4), tuple(a - v * 14 + nn * s * h * .9), tuple(a + v * 10 + nn * s * h * .9), tuple(a + v * 20)], fl, 3)
        steel, red = (222, 230, 244, 255), (232, 70, 60, 255)
        if name == "arrow":
            shot(26, 102, 92, 36, steel, red)
        elif name == "fire":
            poly([(34, 122), (10, 88), (22, 56), (34, 66), (40, 28), (62, 48), (84, 10), (92, 46), (112, 40), (112, 84), (90, 116), (62, 124)], (255, 110, 30, 255))
            d.polygon(q((40, 112), (32, 88), (46, 74), (58, 82), (76, 48), (84, 74), (96, 72), (90, 98), (66, 116)), fill=(255, 214, 80, 255))
            shot(38, 100, 86, 50, steel, red, 7)
        elif name == "ice":
            for a in range(6):
                an = a * np.pi / 3
                e = np.array([np.cos(an), np.sin(an)])
                for col, w in ((INK, 14), ((150, 230, 255, 255), 8)):
                    d.line(q((64, 64), tuple(64 + e * 52)), fill=col, width=w * K)
                    for s in (-.7, .7):
                        e2 = np.array([np.cos(an + s), np.sin(an + s)])
                        d.line(q(tuple(64 + e * 28), tuple(64 + e * 28 + e2 * 19)), fill=col, width=(w - 1) * K)
            d.ellipse([52 * K, 52 * K, 76 * K, 76 * K], fill=(235, 252, 255, 255))
        elif name == "blast":
            pts = [(64 + np.cos(a) * r, 64 + np.sin(a) * r) for a, r in [(k * np.pi / 9, 58 if k % 2 == 0 else 32) for k in range(18)]]
            poly(pts, (255, 74, 96, 255))
            d.polygon(q(*[(64 + (x - 64) * .6, 64 + (y - 64) * .6) for x, y in pts]), fill=(255, 214, 90, 255))
            d.ellipse([52 * K, 52 * K, 76 * K, 76 * K], fill=(255, 255, 255, 255))
        elif name == "shield":
            s = [(64, 8), (112, 24), (108, 72), (64, 120), (20, 72), (16, 24)]
            poly(s, (60, 190, 120, 255), 6)
            d.polygon(q((64, 18), (64, 108), (28, 68), (25, 31)), fill=(130, 240, 170, 255))
            poly([(64, 34), (73, 54), (94, 56), (78, 70), (83, 92), (64, 80), (45, 92), (50, 70), (34, 56), (55, 54)], (255, 214, 70, 255), 3)
        elif name == "triple":
            for k in (-1, 0, 1):
                shot(20, 64 + k * 14, 92, 64 + k * 36, steel, red, 6)
        elif name == "repair":
            d.line(q((30, 108), (78, 52)), fill=INK, width=20 * K)
            d.line(q((30, 108), (78, 52)), fill=(176, 122, 66, 255), width=13 * K)
            poly([(50, 34), (72, 12), (112, 48), (100, 62), (90, 54), (80, 66), (62, 50)], steel, 5)
            for x, y, r in ((30, 36, 11), (100, 96, 13), (18, 66, 7)):
                poly([(x, y - r), (x + r * .28, y - r * .28), (x + r, y), (x + r * .28, y + r * .28), (x, y + r), (x - r * .28, y + r * .28), (x - r, y), (x - r * .28, y - r * .28)], (255, 224, 90, 255), 1)
        elif name == "bow":
            for col, w in ((INK, 17), ((196, 120, 52, 255), 10)):
                d.arc([-30 * K, 8 * K, 98 * K, 120 * K], -62, 62, fill=col, width=w * K)
            d.line(q((62, 14), (62, 114)), fill=(240, 240, 250, 255), width=3 * K)
            shot(34, 64, 104, 64, steel, red, 6)
        elif name == "arm":           # quiver: draw faster
            for k in (-1, 0, 1):
                shot(64 + k * 18, 24, 64 + k * 10, 70, steel, [red, (255, 200, 60, 255), (70, 150, 255, 255)][k + 1], 6)
            poly([(36, 50), (94, 50), (84, 120), (46, 120)], (150, 88, 44, 255), 5)
            d.rectangle([40 * K, 58 * K, 90 * K, 68 * K], fill=(255, 206, 92, 255))
        elif name == "heart":
            t = np.linspace(0, 2 * np.pi, 60)
            pts = [(64 + 3.3 * 16 * np.sin(a) ** 3, 60 - 3.3 * (13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a))) for a in t]
            poly(pts, (240, 60, 80, 255), 6)
            d.ellipse([30 * K, 28 * K, 52 * K, 46 * K], fill=(255, 170, 180, 255))
        elif name == "coin":
            d.ellipse([10 * K, 10 * K, 118 * K, 118 * K], fill=INK)
            d.ellipse([15 * K, 15 * K, 113 * K, 113 * K], fill=(214, 140, 20, 255))
            d.ellipse([18 * K, 15 * K, 110 * K, 107 * K], fill=(255, 210, 58, 255))
            d.ellipse([30 * K, 28 * K, 98 * K, 96 * K], outline=(214, 140, 20, 255), width=5 * K)
            poly([(64, 38), (71, 55), (88, 56), (75, 68), (79, 85), (64, 76), (49, 85), (53, 68), (40, 56), (57, 55)], (255, 244, 170, 255), 1)
        elif name == "levels":        # two floating islands and a path of dots
            for x, y, r in ((38, 88, 32), (88, 44, 34)):
                poly([(x - r, y), (x + r, y), (x + r * .4, y + r * .6), (x, y + r), (x - r * .5, y + r * .5)], (80, 116, 190, 255), 4)
                poly([(x - r, y - 7), (x + r, y - 7), (x + r, y + 5), (x - r, y + 5)], (96, 214, 90, 255), 3)
            for x, y in ((30, 62), (36, 44), (48, 32)):
                d.ellipse([(x - 5) * K, (y - 5) * K, (x + 5) * K, (y + 5) * K], fill=(255, 214, 70, 255), outline=INK, width=K)
        elif name == "armory":
            pass                      # filled below from the armour sheet
        elif name == "records":
            for s in (-1, 1):
                for col, w in ((INK, 15), ((255, 190, 40, 255), 8)):
                    d.arc([(64 + s * 34 - 20) * K, 20 * K, (64 + s * 34 + 20) * K, 62 * K], 0, 360, fill=col, width=w * K)
            poly([(28, 12), (100, 12), (94, 56), (74, 76), (72, 96), (56, 96), (54, 76), (34, 56)], (255, 210, 58, 255), 5)
            poly([(38, 96), (90, 96), (94, 116), (34, 116)], (190, 110, 40, 255), 5)
            d.polygon(q((38, 18), (52, 18), (52, 64), (42, 52)), fill=(255, 244, 170, 255))
        elif name == "options":
            pts = []
            for k in range(8):
                a = k * np.pi / 4
                for da, r in ((-.24, 40), (-.17, 56), (.17, 56), (.24, 40)):
                    pts.append((64 + np.cos(a + da) * r, 64 + np.sin(a + da) * r))
            poly(pts, (170, 186, 214, 255), 5)
            d.ellipse([44 * K, 44 * K, 84 * K, 84 * K], fill=INK)
        elif name == "lock":
            for col, w in ((INK, 19), ((190, 200, 220, 255), 11)):
                d.arc([38 * K, 12 * K, 90 * K, 76 * K], 180, 360, fill=col, width=w * K)
            d.line(q((44, 44), (44, 60)), fill=(190, 200, 220, 255), width=11 * K)
            d.line(q((84, 44), (84, 60)), fill=(190, 200, 220, 255), width=11 * K)
            poly([(26, 56), (102, 56), (102, 114), (26, 114)], (255, 200, 60, 255), 5)
            d.ellipse([56 * K, 74 * K, 72 * K, 90 * K], fill=INK)
            d.rectangle([61 * K, 84 * K, 67 * K, 102 * K], fill=INK)
        elif name == "again":         # one more time: a round arrow
            for col, w in ((INK, 24), ((96, 214, 90, 255), 14)):
                d.arc([22 * K, 22 * K, 106 * K, 106 * K], -20, 265, fill=col, width=w * K)
            poly([(56, 6), (92, 28), (54, 54)], (96, 214, 90, 255), 5)
        cell = im.resize((C, C), Image.LANCZOS)
        if name == "armory":
            cell = Image.open(OUT / "armor.webp").convert("RGBA").crop((0, 3 * C, C, 4 * C))
        sheet.alpha_composite(cell, (i * C, 0))
    sheet.save(OUT / "icons.webp", quality=92, method=5)
    return sheet


if __name__ == "__main__":
    only = [q for q in sys.argv[1:] if not q.endswith(".png")]      # e.g. "meadow frost": just those islands
    sys.argv = sys.argv[:1] + [q for q in sys.argv[1:] if q.endswith(".png")]
    ims = []
    for i, nm in enumerate(REGIONS):
        if only and nm not in only:
            continue
        ims.append(island(nm, 140, 11 + i * 2))
        ims.append(island(nm, 110, 30 + i * 2))
    if only:
        if "icons" in only:
            icons()
        sys.exit()
    a, ic = armour(), icons()
    if len(sys.argv) > 1:   # a look-at-it sheet
        W = 1500
        pv = Image.new("RGBA", (W, 1500), (22, 48, 106, 255))
        x = y = 0
        for k, im in enumerate(ims):
            t = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
            pv.alpha_composite(t, ((k % 4) * 370, (k // 4) * 260))
        pv.alpha_composite(a, (0, 720))
        b = ic.crop((0, 0, 8 * C, C)); pv.alpha_composite(b, (420, 760))
        b = ic.crop((8 * C, 0, 16 * C, C)); pv.alpha_composite(b, (420, 920))
        pv.convert("RGB").save(sys.argv[1])
