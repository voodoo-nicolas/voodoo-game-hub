"""Last Shift 3D (id last_shift2): paints the building's surfaces in numpy (self-made, no source pictures).

    python tools/last_shift2_textures.py [layer ...] [--sheet out.jpg]

Uses the painter of Turned 3D (tools/turned2_textures.py: noise, blocks, cells, bake). Each layer is a
seamless tile: picture A = colour + height, picture B = normal x, normal y, roughness, ambient occlusion.
All go into games/last_shift2/tex/surfaces.pak, which last_shift2_mats.gd turns into two Texture2DArrays.
The order of LAYERS is the layer number (LAYERS in last_shift2_mesh.gd): append only. Most layers are pale
greys: the room's theme tints them.
Also writes tex/noise.webp, tex/blood.webp (4 x 2 atlas of splats, pools and smears) and tex/puff.webp.
"""
import argparse
import io
import os
import struct
import sys
import tempfile
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import turned2_textures as T
from turned2_textures import N, X, Y, blocks, blur, cells, flat, mix, noise, rgb, ss

TEX = os.path.join(T.ROOT, "games", "last_shift2", "tex")
OUT = os.path.join(TEX, "surfaces.pak")
TMP = os.path.join(tempfile.gettempdir(), "last_shift2_layers")
PX = 512


def grey(v):
    return np.ones((N, N, 3)) * (v[..., None] if np.ndim(v) == 2 else v)


def concrete():
    """A sealed plant floor: cast in bays, oil stains, scuffs."""
    n, m, f = noise(2.0, 1, 1, 60), noise(1.1, 2, 6), noise(0.5, 3, 60)
    c = grey(0.60 + 0.16 * n + 0.10 * (m - 0.5) + 0.06 * (f - 0.5)) * rgb("#fffaf2")
    joint = ss(0.0022, 0.0012, np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y)))
    oil = ss(0.66, 0.80, noise(1.9, 4, 2, 40))
    c = mix(c, c * rgb("#8a7a6a"), oil * 0.7)
    crack = ss(0.0022, 0.0, np.abs(noise(1.8, 5, 2, 90) - 0.5)) * ss(0.55, 0.7, noise(2, 6, 1, 20))
    c = mix(c, c * 0.4, np.maximum(joint, crack * 0.8))
    return c, 0.7 + 0.12 * (m - 0.5) - 0.5 * joint - 0.25 * crack, np.clip(0.62 - 0.22 * n - 0.20 * oil + 0.10 * f, 0.15, 1), 0.006


def vinyl():
    """Security floor: 60 cm vinyl tiles, waxed, with wear paths."""
    d, a, b, u, v = blocks(4, 4, 0.0, 0.0012, 0.0, 0.0, 11)
    n, f = noise(1.8, 12, 1, 50), noise(0.45, 13, 80)
    fleck = ss(0.70, 0.78, f) - ss(0.30, 0.22, f)
    c = grey(0.66 + 0.05 * (a - 0.5) + 0.10 * (n - 0.5) + 0.10 * fleck)
    c = mix(grey(0.22), c, ss(0, 0.0012, d))
    scuff = ss(0.012, 0.0, np.abs(noise(1.6, 14, 3, 200, 1.0, 0.25) - 0.5)) * ss(0.6, 0.75, noise(1.6, 15, 2, 30))
    c = mix(c, c * 0.55, scuff * 0.6)
    return c, 0.7 * ss(0, 0.0012, d) + 0.03 * a, 0.26 + 0.24 * n + 0.2 * scuff, 0.002


def carpet():
    """Office carpet tiles, quarter-turned."""
    d, a, b, u, v = blocks(4, 4, 0.0, 0.0008, 0.0, 0.0, 21)
    turn = ((np.floor(X * 4) + np.floor(Y * 4)) % 2) > 0.5
    r1, r2 = noise(0.35, 22, 40, 512, 1.0, 0.25), noise(0.35, 23, 40, 512, 0.25, 1.0)
    g = np.where(turn, r1, r2)
    n = noise(1.9, 24, 1, 40)
    c = grey(0.52 + 0.42 * (g - 0.5) + 0.12 * (n - 0.5) + 0.05 * (a - 0.5))
    stain = ss(0.70, 0.80, noise(1.9, 25, 2, 40))
    c = mix(c, c * rgb("#8d7a6a"), stain * 0.55)
    c = mix(c * 0.55, c, ss(0, 0.0015, d))
    return c, 0.5 + 0.7 * (g - 0.5), 0.97 + 0 * X, 0.006


def tile(rows, cols, seed, gap, dirt, stagger=0.0):
    d, a, b, u, v = blocks(rows, cols, stagger, gap, 0.0, 0.0, seed)
    top = ss(0, 0.0016, d)
    n, m = noise(1.8, seed + 1, 1, 60), noise(1.0, seed + 2, 10)
    c = grey(0.82 + 0.06 * (a - 0.5) + 0.05 * (n - 0.5))
    grime = ss(0.012, 0.0, d) * (0.35 + 0.6 * n) * dirt
    c = mix(c, c * rgb("#a08c70"), grime)
    drip = ss(0.58, 0.88, noise(1.3, seed + 3, 2, 300, 1.0, 0.07)) * dirt
    c = mix(c, c * rgb("#9a8a70"), drip * 0.6)
    chip = (b > 0.93) * ss(0.55, 0.6, m)
    c = mix(c, grey(0.55) * rgb("#e8d8c0"), chip * 0.8)
    c = mix(grey(0.34) * rgb("#fff0dd") * (0.7 + 0.6 * m)[..., None], c, top)
    return c, top * (0.8 + 0.05 * a) - 0.3 * chip, np.clip(0.75 - 0.60 * top + 0.35 * grime + 0.5 * chip + 0.10 * n, 0.08, 1), 0.0045


def ceramic():
    return tile(7, 7, 31, 0.007, 0.9)


def stone():
    """Polished lobby stone: big slabs, veins."""
    d, a, b, u, v = blocks(2, 2, 0.5, 0.0014, 0.0, 0.0, 41)
    sh = (a * 997).astype(int)
    base = noise(1.9, 42, 1, 200)
    n = base[(np.arange(N)[:, None] + sh * 37) % N, (np.arange(N)[None, :] + sh * 71) % N]
    vein = ss(0.028, 0.0, np.abs(n - 0.5)) * 0.8 + ss(0.010, 0.0, np.abs(n - 0.58)) * 0.6
    f = noise(0.5, 43, 60)
    c = grey(0.55 + 0.16 * (n - 0.5) + 0.07 * (a - 0.5) + 0.10 * (f - 0.5)) * rgb("#f6f2ff")
    c = mix(c, grey(0.86) * rgb("#fff6e8"), np.clip(vein, 0, 1) * 0.42)
    c = mix(grey(0.18), c, ss(0, 0.0010, d))
    return c, 0.7 * ss(0, 0.0012, d), 0.13 + 0.10 * noise(1.5, 44, 2, 80), 0.0012


def asphalt():
    f1, e, r = cells(5200, 51, 1.0)
    n = noise(1.9, 52, 1, 50)
    top = ss(0.0015, 0.006, e)
    c = grey(0.36 + 0.20 * (r - 0.5) + 0.16 * (n - 0.5))
    c = mix(grey(0.15), c, top)
    crack = ss(0.0035, 0.0, np.abs(noise(1.75, 53, 2, 110) - 0.5)) * ss(0.45, 0.62, noise(2, 54, 1, 16))
    seal = ss(0.012, 0.008, np.abs(noise(2.1, 55, 1, 14) - 0.47)) * ss(0.5, 0.52, noise(2.2, 56, 1, 10))
    c = mix(c, grey(0.10), np.maximum(crack, seal * 0.85))
    return c, top * (0.35 + 0.5 * r) * (1 - seal) + 0.4 * seal - 0.4 * crack, 0.92 - 0.45 * seal - 0.12 * n, 0.010


def blockwall():
    """Painted concrete block: the plant's walls."""
    d, a, b, u, v = blocks(10, 5, 0.5, 0.0070, 0.0, 0.0006, 61)
    top = ss(0, 0.0050, d)
    n, f = noise(1.7, 62, 2), noise(0.6, 63, 50)
    c = grey(0.76 + 0.05 * (a - 0.5) + 0.12 * (n - 0.5) + 0.05 * (f - 0.5))
    peel = ss(0.74, 0.76, noise(1.4, 64, 3))
    c = mix(c, grey(0.52) * rgb("#fff2e0") * (0.8 + 0.4 * f)[..., None], peel)
    run = ss(0.60, 0.90, noise(1.3, 65, 2, 300, 1.0, 0.06))
    c = mix(c, c * rgb("#9c7f62"), run * 0.65)
    c = mix(c * 0.72, c, top)
    return c, top * 0.75 + 0.16 * (f - 0.5) + 0.05 * n - 0.10 * peel, 0.66 + 0.18 * peel + 0.12 * n, 0.010


def drywall():
    n, r = noise(2.0, 71, 1, 40), noise(0.35, 72, 30, 300)
    c = grey(0.82 + 0.06 * (n - 0.5) + 0.025 * (r - 0.5))
    scuff = ss(0.62, 0.86, noise(1.4, 73, 2, 200, 0.12, 1.0)) * ss(0.45, 0.6, noise(1.8, 74, 2, 20))
    c = mix(c, c * 0.72, scuff * 0.45)
    hand = ss(0.70, 0.86, noise(1.9, 75, 3, 60))
    c = mix(c, c * rgb("#b09a80"), hand * 0.35)
    return c, 0.6 + 0.35 * (r - 0.5), 0.80 + 0.08 * n, 0.0022


def walltile():
    return tile(10, 10, 81, 0.0035, 0.8)


def panels():
    """Pressed metal wall panels with screws: the security floor."""
    d, a, b, u, v = blocks(2, 2, 0.0, 0.006, 0.0, 0.0, 91)
    top = ss(0, 0.004, d)
    n, g = noise(1.8, 92, 1, 60), noise(1.0, 93, 4, 500, 1.0, 0.05)
    c = grey(0.70 + 0.06 * (a - 0.5) + 0.10 * (n - 0.5) + 0.04 * (g - 0.5))
    du, dv = np.minimum(u, 1 - u) * 0.5, np.minimum(v, 1 - v) * 0.5
    screw = ss(0.0065, 0.0050, np.hypot(du - 0.022, dv - 0.022))
    c = mix(c, grey(0.42), screw)
    scr = ss(0.0030, 0.0, np.abs(noise(1.4, 94, 3, 200, 0.4, 1.0) - 0.5)) * ss(0.62, 0.7, noise(1.7, 95, 2, 30))
    c = mix(c, grey(0.9), scr * 0.5)
    c = mix(grey(0.12), c, top)
    return c, top * 0.8 + 0.12 * screw, 0.42 + 0.20 * n, 0.008


def ceiling():
    """Acoustic ceiling tiles in their rails."""
    d, a, b, u, v = blocks(4, 4, 0.0, 0.010, 0.0, 0.0, 101)
    pit = ss(0.62, 0.72, noise(0.55, 102, 30, 400))
    n = noise(2.0, 103, 1, 30)
    c = grey(0.80 + 0.05 * (a - 0.5) + 0.05 * (n - 0.5)) * (1 - 0.35 * pit)[..., None]
    f1, _, r = cells(30, 104)
    ring = ss(0.085, 0.075, f1) * (r > 0.86) * (0.35 + 0.65 * ss(0.055, 0.080, f1))
    c = mix(c, c * rgb("#a88c5e"), ring * 0.8)
    rail = 1 - ss(0, 0.0012, d)
    c = mix(c, grey(0.86), rail)
    return c, (0.55 - 0.4 * pit) * (1 - rail) + 0.95 * rail, 0.95 - 0.35 * rail, 0.010


def metal():
    """Powder-coated steel: lockers, cabinets, frames."""
    n, f = noise(1.8, 111, 1, 60), noise(0.45, 112, 60, 400)
    c = grey(0.80 + 0.07 * (n - 0.5) + 0.03 * (f - 0.5))
    scr = ss(0.0022, 0.0, np.abs(noise(1.35, 113, 3, 240, 0.25, 1.0) - 0.5)) * ss(0.58, 0.68, noise(1.7, 114, 2, 30))
    c = mix(c, grey(0.55), scr * 0.55)
    chip = ss(0.80, 0.815, noise(1.25, 115, 5))
    c = mix(c, grey(0.34) * rgb("#ffd9b8"), chip)
    return c, 0.6 + 0.16 * (f - 0.5) - 0.2 * chip, 0.40 + 0.16 * n + 0.35 * chip, 0.0016


def corrugated():
    w = 0.5 + 0.5 * np.sin(X * 2 * np.pi * 10)
    s = ss(0.15, 0.85, w)
    n = noise(1.7, 121, 2)
    c = grey(0.70 + 0.16 * (n - 0.5)) * (0.82 + 0.18 * s)[..., None]
    rust = ss(0.62, 0.80, noise(1.4, 122, 2, 300, 1.0, 0.12))
    c = mix(c, rgb("#7a4a2c") * (0.6 + 0.7 * n)[..., None], rust * 0.55)
    return c, s, 0.45 + 0.35 * rust + 0.1 * n, 0.030


def wood():
    """Laminate and veneer."""
    g = noise(1.15, 131, 2, 500, 1.0, 0.045)
    r = 0.5 + 0.5 * np.sin((g * 26 + noise(2.2, 132, 1, 8) * 9) * 2.0)
    c = mix(grey(0.62), grey(0.88), np.clip(0.5 * r + 0.8 * (g - 0.3), 0, 1))
    pore = ss(0.72, 0.82, noise(0.6, 133, 20, 500, 1.0, 0.04))
    return mix(c, c * 0.72, pore), 0.6 + 0.06 * (g - 0.5), 0.42 + 0.16 * g, 0.0012


def fabric():
    w = 0.5 + 0.25 * np.sin(X * N / 4 * np.pi) + 0.25 * np.sin(Y * N / 4 * np.pi)
    n = noise(1.5, 141, 2)
    return grey(0.68 + 0.14 * w + 0.16 * (n - 0.5)), 0.4 + 0.3 * w + 0.3 * (n - 0.5), 0.93 + 0 * X, 0.003


def plastic():
    n, f = noise(1.9, 151, 1, 40), noise(0.4, 152, 60, 400)
    return grey(0.84 + 0.05 * (n - 0.5)), 0.6 + 0.4 * (f - 0.5), 0.46 + 0.08 * n, 0.0014


def facade():
    """Precast concrete panels of the front."""
    d, a, b, u, v = blocks(3, 2, 0.0, 0.006, 0.0, 0.0, 161)
    top = ss(0, 0.004, d)
    n, f = noise(1.8, 162, 1, 80), noise(0.6, 163, 50)
    c = grey(0.76 + 0.05 * (a - 0.5) + 0.12 * (n - 0.5) + 0.07 * (f - 0.5)) * rgb("#fff9ee")
    run = ss(0.58, 0.88, noise(1.35, 164, 2, 300, 1.0, 0.05))
    c = mix(c, c * 0.62, run * 0.55)
    hole = ss(0.007, 0.005, np.hypot(np.abs(u - 0.5) * 0.5 - 0.15, np.abs(v - 0.5) * 0.333 - 0.09))
    c = mix(c, c * 0.35, hole)
    return mix(grey(0.2), c, top), top * 0.8 + 0.10 * (f - 0.5) - 0.4 * hole, 0.88 + 0 * X, 0.010


def paving():
    d, a, b, u, v = blocks(2, 2, 0.0, 0.010, 0.0, 0.0008, 171)
    top = ss(0, 0.006, d)
    n, f = noise(1.8, 172, 2), noise(0.55, 173, 50)
    c = grey(0.64 + 0.06 * (a - 0.5) + 0.14 * (n - 0.5) + 0.10 * (f - 0.5)) * rgb("#fff8ec")
    gum = ss(0.012, 0.010, cells(60, 174)[0]) * (cells(60, 174)[2] > 0.75)
    c = mix(c, grey(0.25), gum * 0.6)
    return mix(grey(0.24), c, top), top * 0.8 + 0.16 * (f - 0.5), 0.92 + 0 * X, 0.012


def hedge():
    f1, e, r = cells(1300, 181, 1.0)
    n = noise(1.6, 182, 2)
    lf = ss(0.0, 0.009, e)
    c = mix(flat("#24331b"), flat("#4f6b33"), r) * (0.55 + 0.8 * n)[..., None]
    c = mix(flat("#0c1209"), c, lf * ss(0.2, 0.45, r + 0.2))
    return c, lf * (0.2 + 0.8 * r), 0.75 + 0.2 * n, 0.10


def cardboard():
    n, g = noise(1.7, 191, 2), noise(0.8, 192, 6, 400, 0.05, 1.0)
    c = flat("#b08a5c") * (0.86 + 0.18 * n + 0.10 * (g - 0.5))[..., None]
    return c, 0.6 + 0.2 * (g - 0.5), 0.92 + 0 * X, 0.002


LAYERS = [("concrete", concrete), ("vinyl", vinyl), ("carpet", carpet), ("ceramic", ceramic), ("stone", stone), ("asphalt", asphalt),
          ("blockwall", blockwall), ("drywall", drywall), ("walltile", walltile), ("panels", panels), ("ceiling", ceiling), ("metal", metal),
          ("corrugated", corrugated), ("wood", wood), ("fabric", fabric), ("plastic", plastic), ("facade", facade), ("paving", paving),
          ("hedge", hedge), ("cardboard", cardboard), ("grass", T.grass), ("bark", T.bark)]
METRES = {"concrete": 4.0, "vinyl": 2.4, "carpet": 2.4, "ceramic": 1.4, "stone": 2.4, "asphalt": 4.0, "blockwall": 2.0, "drywall": 3.0, "walltile": 1.5,
          "panels": 2.4, "ceiling": 2.4, "metal": 1.5, "corrugated": 1.5, "wood": 1.4, "fabric": 0.5, "plastic": 1.0, "facade": 4.0, "paving": 2.0,
          "hedge": 1.6, "cardboard": 0.8, "grass": 2.6, "bark": 1.6}
T.METRES = dict(getattr(T, "METRES", {}), **METRES)


def one(i):
    name, fn = LAYERS[i]
    out = []
    for q, d in zip("ab", T.bake(name, fn)):
        im = Image.open(io.BytesIO(d)).resize((PX, PX), Image.LANCZOS)
        p = os.path.join(TMP, "%s_%s.webp" % (name, q))
        im.save(p, "webp", quality=82 if q == "a" else 78, method=4, alpha_quality=70, exact=True)
        out.append(os.path.getsize(p) // 1024)
    return name, out


def decals():
    """noise.webp (r soft, g mid, b fine), blood.webp (alpha atlas), puff.webp."""
    im = np.dstack([noise(1.9, 301, 1, 60), noise(1.5, 302, 2), noise(0.8, 303, 6)])
    Image.fromarray((im * 255).astype("u1")).resize((512, 512), Image.LANCZOS).save(os.path.join(TEX, "noise.webp"), quality=88)
    C = 256
    y, x = np.mgrid[0:C, 0:C] / C * 2 - 1
    atlas = np.zeros((C * 2, C * 4))
    r = np.random.default_rng(5)
    for k in range(8):
        a = np.zeros((C, C))
        ang = np.arctan2(y, x)
        if k < 3:                      # splats: a heart with thrown drops
            wob = sum(r.uniform(0.02, 0.07) * np.sin(ang * q + r.uniform(0, 6)) for q in (3, 5, 8, 13))
            a = np.maximum(a, ss(0.02, -0.02, np.hypot(x, y) - 0.34 - wob))
            for _ in range(46):
                t, d = r.uniform(0, 6.283), 0.36 + 0.55 * r.random() ** 1.4
                s = r.uniform(0.012, 0.055) * (1.15 - d)
                px, py = np.cos(t) * d, np.sin(t) * d
                u, v = (x - px) * np.cos(t) + (y - py) * np.sin(t), -(x - px) * np.sin(t) + (y - py) * np.cos(t)
                a = np.maximum(a, ss(1.15, 0.85, np.hypot(u / (s * r.uniform(1, 3.2)), v / s)))
        elif k < 5:                    # pools
            wob = sum(r.uniform(0.02, 0.10) * np.sin(ang * q + r.uniform(0, 6)) for q in (2, 3, 5, 7))
            a = ss(0.015, -0.015, np.hypot(x, y * 1.15) - 0.72 - wob)
        elif k < 7:                    # thrown one way (+x), drops and streaks
            for _ in range(60):
                d = r.random() ** 0.8 * 1.75 - 0.9
                py = r.normal() * 0.10 * (d + 1.35)
                s = r.uniform(0.012, 0.06) * (1.05 - 0.45 * (d + 0.9))
                a = np.maximum(a, ss(1.15, 0.85, np.hypot((x - d) / (s * r.uniform(1.5, 5)), (y - py) / s)) * (np.abs(x) < 0.97))
        else:                          # a drag smear along x
            st = np.interp(y[:, 0], np.linspace(-1, 1, 60), r.random(60))[:, None]
            a = ss(0.62, 0.48, np.abs(y + 0.08 * np.sin(x * 4))) * ss(1.0, 0.75, np.abs(x)) * np.clip(0.25 + 1.1 * st - 0.35 * (x + 1) * 0.5, 0, 1)
        a[:2], a[-2:], a[:, :2], a[:, -2:] = 0, 0, 0, 0
        atlas[(k // 4) * C:(k // 4 + 1) * C, (k % 4) * C:(k % 4 + 1) * C] = a
    out = np.dstack([np.ones_like(atlas)] * 3 + [atlas])
    Image.fromarray((np.clip(out, 0, 1) * 255).astype("u1"), "RGBA").save(os.path.join(TEX, "blood.webp"), quality=90, exact=True)
    y, x = np.mgrid[0:128, 0:128] / 64.0 - 1
    n = noise(1.5, 305, 2)[:512:4, :512:4]
    a = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.3 * (0.35 + 0.9 * n)
    Image.fromarray((np.clip(np.dstack([np.ones_like(a)] * 3 + [a]), 0, 1) * 255).astype("u1"), "RGBA").save(os.path.join(TEX, "puff.webp"), quality=88, exact=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("layers", nargs="*")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    os.makedirs(TMP, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    todo = [i for i, (n, _) in enumerate(LAYERS) if n in a.layers or not os.path.exists(os.path.join(TMP, n + "_b.webp"))]
    with Pool(3) as pool:
        for n, kb in pool.imap_unordered(one, todo):
            print(n, kb, "KB", flush=True)
    decals()
    data = [open(os.path.join(TMP, "%s_%s.webp" % (n, k)), "rb").read() for n, _ in LAYERS for k in "ab"]
    with open(OUT, "wb") as f:
        f.write(struct.pack("<I", len(data)))
        f.write(b"".join(struct.pack("<I", len(d)) for d in data))
        f.write(b"".join(data))
    print(len(LAYERS), "layers,", os.path.getsize(OUT) // 1024, "KB")
    if a.sheet:
        S = 200
        im = Image.new("RGB", (S * 8, S * 3 + S * 2))
        for i, (n, _) in enumerate(LAYERS):
            t = Image.open(os.path.join(TMP, n + "_a.webp")).convert("RGB").resize((S - 4, S - 4))
            im.paste(t, (S * (i % 8), S * (i // 8)))
        b = Image.open(os.path.join(TEX, "blood.webp")).split()[3].resize((S * 4, S * 2))
        im.paste(b, (0, S * 3))
        im.save(a.sheet, quality=88)


if __name__ == "__main__":
    sys.exit(main())
