"""Ball Climb (id bouncy_ball): paints the walls, ledges and grounds of its 20 places in numpy (self-made, no source pictures).

    python tools/ball_climb_textures.py [layer ...] [--sheet out.jpg]

Uses the painter of Turned 3D (tools/turned2_textures.py: noise, blocks, cells). Cartoon look: big blocks,
bevels, strong colour. Each layer is a seamless 512 px tile:
  picture A = colour + glow mask (alpha), picture B = normal x, normal y, roughness, ambient occlusion.
All go into games/bouncy_ball/tex/places.pak (a JSON index, then the webp files), read by bouncy_ball_mats.gd,
which only unpacks the ones a place needs. Drafts are kept in the temp folder, so one layer can be repainted.
"""
import argparse
import io
import json
import os
import struct
import sys
import tempfile
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import turned2_textures as T

N = T.N = 512
T.Y, T.X = np.mgrid[0:N, 0:N] / N
X, Y = T.X, T.Y
from turned2_textures import blocks, blur, cells, flat, mix, noise, rgb, ss  # noqa: E402  (after N is set)

OUT = os.path.join(T.ROOT, "games", "bouncy_ball", "tex", "places.pak")
TMP = os.path.join(tempfile.gettempdir(), "ball_climb_layers")


def lum(c, v):
    return c * (v[..., None] if np.ndim(v) == 2 else v)


def chunky(rows, cols, cs, seed, gap=0.012, bevel=0.022, jitter=0.10, mortar="#2a2440", warp=0.006, grad=0.22):
    """Big cartoon blocks: rounded edges, a lit top edge, a darker foot, colours picked per block."""
    d, a, b, u, v = blocks(rows, cols, None, gap, jitter, warp, seed)
    n, f = noise(1.6, seed + 1, 3, 60), noise(0.9, seed + 2, 12, 200)
    d2 = d + 0.006 * (f - 0.5)
    top = ss(0, 0.006, d2)
    dome = ss(0, bevel, d2)
    c = flat(cs[0])
    for i, k in enumerate(cs[1:]):
        c = mix(c, flat(k), (a > (i + 1) / len(cs)).astype("f8"))
    c = lum(c, 0.80 + 0.22 * b + 0.22 * (n - 0.5) + 0.10 * (f - 0.5) + grad * (0.5 - v))
    c = mix(c, c * 1.35, (1 - ss(0.0, 0.10, v)) * top * 0.8)
    c = mix(c, c * 0.62, ss(0.90, 1.0, v) * top * 0.8)
    chip = ss(0.70, 0.74, noise(1.5, seed + 3, 4, 40)) * ss(0.045, 0.01, d) * top
    c = mix(c, c * 0.7, chip * 0.8)
    c = mix(flat(mortar), c, top)
    h = 0.75 * dome + 0.10 * a * top + 0.10 * (n - 0.5) + 0.05 * (f - 0.5) - 0.18 * chip
    return c, h, d, a, b, u, v, top


def castle():
    c, h, *_ = chunky(6, (3, 4), ["#7276c4", "#6468b4", "#8286d0", "#7a6cc0"], 1)
    return c, h, 0.86, 0.09


def town():
    d, a, b, u, v = blocks(16, 6, 0.5, 0.010, 0.0, 0.003, 10)
    n, f = noise(1.6, 11, 2, 40), noise(0.9, 12, 20)
    top, dome = ss(0, 0.005, d), ss(0, 0.012, d)
    c = mix(mix(flat("#c4583c"), flat("#a8432f"), a), flat("#d9774e"), ss(0.8, 0.86, b))
    c = mix(c, flat("#8a3a34"), ss(0.14, 0.08, b))
    c = lum(c, 0.84 + 0.30 * (n - 0.5) + 0.16 * (f - 0.5) + 0.12 * (0.5 - v))
    c = mix(flat("#d8c4a4") * 0.82, c, top)
    return c, 0.7 * dome + 0.1 * a, 0.9, 0.03


def moss():
    c, h, d, a, b, u, v, top = chunky(6, (3, 4), ["#6f8f76", "#5f7d68", "#86a083", "#7a8a6a"], 20, mortar="#1c2c20")
    g, k = noise(0.8, 25, 16), noise(1.9, 24, 2, 30)
    m = ss(0.50, 0.58, k + 0.16 * (g - 0.5) + 0.12 * (1 - v) * top - 0.03)
    c = mix(c, lum(mix(flat("#3f8a34"), flat("#8fd04a"), g), 0.7 + 0.5 * g), m)
    return c, h + 0.22 * m + 0.14 * m * (g - 0.5), 0.92, 0.10


def canyon():
    w = noise(1.9, 31, 1, 12)
    y = (Y + 0.07 * (w - 0.5)) % 1
    band = np.floor(y * 11)
    r = np.random.default_rng(32).random(12)
    bv = r[band.astype(int) % 11]
    fr = (y * 11) % 1
    n, f = noise(1.5, 33, 3, 80, 0.5, 1.0), noise(0.9, 34, 14)
    c = mix(mix(flat("#d4683a"), flat("#b04a2c"), bv), flat("#f0a060"), ss(0.78, 0.86, bv))
    c = mix(c, flat("#8c3a2a"), ss(0.16, 0.10, bv))
    c = lum(c, 0.80 + 0.40 * (n - 0.5) + 0.20 * (f - 0.5) + 0.22 * (0.5 - fr))
    edge = ss(0.10, 0.0, np.minimum(fr, 1 - fr))
    f1, e, q = cells(26, 35)
    crack = ss(0.012, 0.0, e + 0.05 * (n - 0.5)) * ss(0.42, 0.6, noise(1.8, 36, 2, 20))
    c = mix(c, c * 0.5, np.clip(edge * 0.55 + crack, 0, 1))
    return c, 0.55 * bv + 0.35 * (n - 0.5) + 0.18 * (1 - fr) - 0.35 * crack - 0.25 * edge + 0.08 * f, 0.95, 0.22


def rivets(u, v, m=0.07, r=0.028, asp=1.0):
    x, y = np.minimum(u, 1 - u) - m, (np.minimum(v, 1 - v) - m) * asp
    return ss(r, r * 0.55, np.sqrt(x * x + y * y))


def brass():
    d, a, b, u, v = blocks(4, 3, 0.5, 0.008, 0.0, 0.0, 40)
    n, br = noise(1.7, 41, 2, 40), noise(1.0, 42, 4, 240, 1.0, 0.06)
    top = ss(0, 0.004, d)
    rv = rivets(u, v, asp=0.75)
    c = mix(mix(flat("#c8923c"), flat("#a8702c"), a), flat("#8c5a3a"), ss(0.75, 0.8, b))
    c = mix(c, flat("#5a8a78"), ss(0.60, 0.74, noise(1.8, 43, 2, 30)) * 0.55)      # verdigris
    c = lum(c, 0.86 + 0.26 * (n - 0.5) + 0.16 * (br - 0.5) + 0.20 * (0.5 - v))
    rim = ss(0.018, 0.012, d) * top
    c = mix(c, c * 1.3, rim * 0.5)
    c = mix(c, c * 1.5 + 0.05, rv * 0.7)
    c = mix(flat("#2c1c10"), c, top)
    return c, 0.6 * top + 0.12 * rim + 0.35 * rv, 0.40 + 0.2 * n, 0.05


def glass():
    d, a, b, u, v = blocks(4, 4, 0.0, 0.022, 0.0, 0.0, 50)
    pane = ss(0, 0.003, d)
    n = noise(2.0, 51, 1, 14)
    sheen = ss(0.10, 0.0, np.abs(((u * 0.7 + v) % 1) - 0.45) - 0.06) * 0.5
    c = mix(flat("#1d3a6e"), flat("#3f8fd0"), np.clip(1 - v + 0.5 * (n - 0.5), 0, 1))
    c = lum(c, 0.8 + 0.3 * a) + sheen[..., None] * 0.16
    lit = (b > 0.66) * pane
    blind = ss(0.02, 0.0, np.abs(((v * 9) % 1) - 0.5) - 0.42) * (a > 0.5)
    c = mix(c, mix(flat("#ffd98a"), flat("#fff0c8"), a) * (1 - 0.35 * blind[..., None]), lit * 0.9)
    c = mix(flat("#8fa0b8") * (0.8 + 0.2 * n[..., None]), c, pane)
    glow = lit * (0.55 + 0.45 * a) * (1 - 0.4 * blind)
    return c, 0.5 * (1 - pane), np.where(pane > 0.5, 0.12, 0.5), 0.05, glow


def ice():
    c, h, d, a, b, u, v, top = chunky(5, (3, 3), ["#a4dcf8", "#8cc8f0", "#c0ecff", "#9ad0ff"], 60, mortar="#e8faff", gap=0.010, bevel=0.035, grad=0.30)
    f1, e, q = cells(40, 61)
    cr = ss(0.006, 0.0, e) * ss(0.5, 0.62, noise(1.8, 62, 2, 20))
    c = mix(c, flat("#ffffff"), np.clip(cr * 0.7 + ss(0.62, 0.70, noise(1.7, 63, 3, 40)) * 0.4 + ss(0.10, 0.0, v) * top * 0.6, 0, 1))
    return c, h, 0.22 + 0.3 * (1 - top), 0.06


def books():
    rows = 4
    row = np.floor(Y * rows).astype(int) % rows
    v = (Y * rows) % 1
    r = np.random.default_rng(70)
    pal = [rgb(k) for k in ("#8c2f39", "#2f5d8c", "#3f7a4a", "#b5823a", "#5a3a7a", "#7a4a2a", "#c9b48a", "#2c3e50", "#a04a68", "#3a8a8a")]
    c, h = flat("#140c08"), np.zeros((N, N))
    for i in range(rows):
        x = 0.0
        while x < 0.995:
            w = min(r.uniform(0.022, 0.052), 1 - x)
            if 1 - x - w < 0.02:
                w = 1 - x
            tall = r.uniform(0.62, 0.86)
            m = (row == i) & (X >= x) & (X < x + w) & (v > 0.90 - tall) & (v < 0.90)
            uu = (X - x) / w
            rnd = 1 - (2 * uu - 1) ** 2
            col = pal[r.integers(len(pal))] * r.uniform(0.8, 1.15)
            q = np.ones((N, N, 3)) * col * (0.55 + 0.55 * np.sqrt(np.clip(rnd, 0, 1)))[..., None]
            vv = (v - 0.90 + tall) / tall
            for y0 in ((0.12, 0.86) if r.random() < 0.6 else (0.2, 0.28, 0.8)):
                q = mix(q, flat("#e8c76a") * (0.6 + 0.5 * np.clip(rnd, 0, 1))[..., None], (np.abs(vv - y0) < 0.016).astype("f8"))
            if r.random() < 0.4:
                q = mix(q, flat("#f0e2c0") * 0.8, ((np.abs(vv - 0.45) < 0.10) & (np.abs(uu - 0.5) < 0.34)).astype("f8"))
            c = np.where(m[..., None], q, c)
            h = np.where(m, 0.45 + 0.3 * np.sqrt(np.clip(rnd, 0, 1)), h)
            x += w
    g = noise(1.1, 71, 3, 300, 1.0, 0.07)
    shelf = (v >= 0.90) | (v < 0.03)
    c = np.where(shelf[..., None], flat("#7a4a28") * (0.7 + 0.6 * g)[..., None] * np.where(v < 0.03, 0.55, 1.1)[..., None], c)
    c = c * np.where(v < 0.16, 0.45 + 0.55 * v / 0.16, 1.0)[..., None]
    post = (np.minimum(X, 1 - X) < 0.022)
    c = np.where(post[..., None], flat("#8a5630") * (0.7 + 0.6 * g.T)[..., None], c)
    h = np.where(shelf | post, 1.0, h)
    return c, blur(h, 0.7), 0.7, 0.10


def basalt():
    f1, e, q = cells(36, 80, 0.7)
    n, f = noise(1.6, 81, 3, 60), noise(0.9, 82, 12)
    e2 = e + 0.02 * (n - 0.5)
    top = ss(0.006, 0.030, e2)
    c = lum(mix(flat("#4c3a40"), flat("#38303a"), q), 0.75 + 0.5 * (n - 0.5) + 0.25 * f)
    hot = ss(0.50, 0.64, noise(1.9, 83, 1, 10))
    glow = (1 - top) * hot
    c = mix(flat("#1a1014"), c, top)
    c = mix(c, mix(flat("#ff4a10"), flat("#ffd040"), ss(0.4, 1.0, glow)), np.clip(glow * 1.2, 0, 1))
    return c, 0.7 * ss(0.0, 0.07, e2) + 0.14 * q + 0.12 * (f - 0.5), 0.8, 0.12, np.clip(glow, 0, 1)


def well():
    f1, e, q = cells(60, 90, 0.75)
    n, f = noise(1.5, 91, 4, 60), noise(0.9, 92, 14)
    e2 = e + 0.016 * (n - 0.5)
    top, dome = ss(0.006, 0.018, e2), ss(0.0, 0.07, e2)
    c = lum(mix(mix(flat("#6a7a88"), flat("#546270"), q), flat("#7a7a70"), ss(0.75, 0.85, (q * 7.3) % 1)), 0.62 + 0.4 * dome + 0.3 * (f - 0.5))
    m = ss(0.52, 0.62, noise(1.8, 93, 2, 30) + 0.12 * (f - 0.5) + 0.08 * (1 - dome))
    c = mix(flat("#1c2630"), c, top)
    c = mix(c, lum(mix(flat("#2f7a4a"), flat("#6fc06a"), f), 0.6 + 0.6 * f), m)
    return c, 0.75 * dome + 0.14 * m + 0.1 * (f - 0.5), 0.45 + 0.4 * m, 0.11


def candy():
    st = (X * 2 + Y * 2) % 1
    n = noise(1.8, 100, 1, 20)
    k = ss(0.0, 0.03, st) * ss(0.5, 0.47, st)
    c = mix(flat("#fff4fa"), flat("#ff6fae"), k)
    line = ss(0.03, 0.0, np.abs(st - 0.75)) + 0
    c = mix(c, flat("#8ae6ff"), line)
    r = np.random.default_rng(101)
    h = 0.5 + 0.25 * k
    for i in range(46):                                              # sprinkles
        x0, y0, an, col = r.random(), r.random(), r.uniform(0, np.pi), rgb(("#ffd23d", "#5ad8ff", "#7ae05a", "#b06aff", "#ff9a3c")[r.integers(5)])
        dx, dy = (X - x0 + 0.5) % 1 - 0.5, (Y - y0 + 0.5) % 1 - 0.5
        p, q = dx * np.cos(an) + dy * np.sin(an), -dx * np.sin(an) + dy * np.cos(an)
        dd = np.sqrt(np.maximum(np.abs(p) - 0.016, 0) ** 2 + q ** 2)
        m = ss(0.0085, 0.0065, dd)
        c = mix(c, np.ones((N, N, 3)) * col, m)
        h = np.maximum(h, h * (1 - m) + (0.75 + 0.25 * ss(0.0085, 0, dd)) * m)
    return lum(c, 0.94 + 0.12 * (n - 0.5)), h, 0.28, 0.04


def temple():
    c, h, d, a, b, u, v, top = chunky(5, (2, 3), ["#e8bc74", "#d8a45c", "#f0cc8c", "#cc9a58"], 110, mortar="#7a4e28", gap=0.008, bevel=0.014, jitter=0.0, warp=0.002)
    # every few blocks carry a carving: rings, waves, steps (plain ornaments)
    pick = (b * 6).astype(int)
    x, y = (u - 0.5) * 1.6, v - 0.5
    r = np.sqrt(x * x + y * y)
    carve = np.zeros((N, N))
    ln = lambda q, w=0.035: ss(w, w * 0.5, np.abs(q))
    carve = np.where(pick == 0, np.maximum(ln(r - 0.28), ln(r - 0.12)), carve)
    carve = np.where(pick == 1, ln(y - 0.16 * np.sin(u * 4 * np.pi * 2)) * (np.abs(x) < 0.66), carve)
    carve = np.where(pick == 2, np.maximum(ln(np.abs(x) + np.abs(y) - 0.32), ln(np.abs(x) + np.abs(y) - 0.12)), carve)
    carve = carve * ss(0.02, 0.03, d)
    c = mix(c, c * 0.55, carve)
    return c, h - 0.35 * carve, 0.9, 0.06


def light():
    n, f = noise(1.8, 120, 2, 60), noise(0.9, 121, 12)
    band = ss(0.245, 0.25, np.abs(Y - 0.5))                          # red half, white half
    c = mix(flat("#d83a34"), flat("#f6f2e8"), band)
    d, a, b, u, v = blocks(14, 5, 0.5, 0.005, 0.0, 0.002, 122)
    top = ss(0, 0.006, d)
    c = lum(c, 0.90 + 0.16 * (n - 0.5) + 0.06 * a) * (0.80 + 0.20 * top)[..., None]
    chip = ss(0.72, 0.745, noise(1.4, 123, 3, 80))
    c = mix(c, lum(flat("#a89a88"), 0.7 + 0.5 * f), chip)
    rust = ss(0.62, 0.85, T.drip(124)) * 0.35
    c = mix(c, flat("#a06a44"), rust)
    return c, 0.6 * top + 0.05 * (n - 0.5) - 0.2 * chip, 0.6 + 0.3 * chip, 0.025


def dam():
    d, a, b, u, v = blocks(3, 2, 0.0, 0.008, 0.0, 0.0, 130)
    n, f, st = noise(1.7, 131, 2, 60), noise(0.9, 132, 14), T.drip(133)
    top = ss(0, 0.005, d)
    c = lum(mix(flat("#a8b0b4"), flat("#98a4ac"), a), 0.86 + 0.26 * (n - 0.5) + 0.12 * (f - 0.5))
    c = mix(c, c * rgb("#6a8078"), ss(0.52, 0.85, st) * 0.6)
    c = mix(c, flat("#5f9a5a"), ss(0.60, 0.70, noise(1.9, 134, 1, 30) + 0.1 * (f - 0.5)) * 0.35)
    hole = ss(0.020, 0.013, np.sqrt((np.minimum(u, 1 - u) - 0.12) ** 2 + ((np.minimum(v, 1 - v) - 0.18) * 0.66) ** 2))
    c = mix(flat("#50585c"), c, top)
    c = mix(c, c * 0.45, hole)
    return c, 0.6 * top - 0.4 * hole + 0.12 * (n - 0.5) + 0.05 * f, 0.88, 0.03


def crystal():
    f1, e, q = cells(44, 140)
    g1, e1, q1 = cells(14, 141)
    n = noise(1.5, 142, 3, 60)
    r = np.random.default_rng(143)
    # facets: every cell a tilted plane
    ang = q * 2 * np.pi
    tilt = np.cos(ang) * noise(2.4, 144, 1, 6) + np.sin(ang) * noise(2.4, 145, 1, 6)
    c = mix(mix(flat("#4a3f9a"), flat("#6a4cc0"), q), flat("#2f5fb0"), ss(0.75, 0.8, (q * 5.7) % 1))
    c = lum(c, 0.62 + 0.55 * q1 * 0.6 + 0.4 * tilt + 0.2 * (n - 0.5))
    seam = ss(0.010, 0.0, e)
    gem = ((q * 13.7) % 1 > 0.88) * ss(0.004, 0.014, e)
    c = mix(c, c * 0.45, seam)
    c = mix(c, mix(flat("#5ff0ff"), flat("#ff7af0"), (q1 > 0.5).astype("f8")), gem * 0.85)
    return c, 0.35 * q + 0.9 * tilt * 0.5 + 0.25 * gem - 0.2 * seam, 0.35 + 0.3 * n, 0.14, gem * 0.9


def station():
    d, a, b, u, v = blocks(5, (2, 4), None, 0.007, 0.12, 0.0, 150)
    n = noise(1.8, 151, 2, 40)
    top = ss(0, 0.004, d)
    c = mix(mix(flat("#c8d2e0"), flat("#a4b0c4"), a), flat("#5a6a8a"), ss(0.80, 0.82, b))
    c = mix(c, flat("#e8893a"), (ss(0.90, 0.91, a) * ss(0.25, 0.27, v) * ss(0.75, 0.73, v)))
    vent = ((b > 0.55) & (b < 0.72) & (np.abs(u - 0.5) < 0.32) & (np.abs(v - 0.5) < 0.28)) * (((v * 9) % 1) > 0.5)
    c = lum(c, 0.90 + 0.14 * (n - 0.5) + 0.12 * (0.5 - v))
    c = mix(c, flat("#28303e"), vent * 0.9)
    lamp = ((b < 0.22) & (np.abs(v - 0.80) < 0.045) & (np.abs(u - 0.5) < 0.30)).astype("f8")
    lamp = blur(lamp, 0.8)
    c = mix(c, flat("#7af0ff"), lamp)
    rv = rivets(u, v, 0.06, 0.02) * (a > 0.4)
    c = mix(flat("#1c2430"), c * (1 - 0.25 * rv[..., None]), top)
    return c, 0.6 * top - 0.25 * vent + 0.12 * rv, 0.38 + 0.15 * n, 0.03, lamp


def bark():
    w = noise(1.9, 160, 1, 10, 1.0, 1.0)
    x = X + 0.05 * (w - 0.5)
    r1 = noise(1.35, 161, 3, 120, 0.12, 1.0)
    ridge = np.abs(((x * 9 + 2.2 * (r1 - 0.5)) % 1) - 0.5) * 2
    n, f = noise(1.3, 162, 6, 200, 0.2, 1.0), noise(0.9, 163, 14)
    hgt = ss(0.0, 0.7, ridge)
    cross = ss(0.03, 0.0, np.abs(noise(1.6, 164, 4, 80, 1.0, 0.5) - 0.5)) * hgt
    c = mix(flat("#4a2c1c"), mix(flat("#a06c40"), flat("#8a5a3a"), w), hgt)
    c = lum(c, 0.72 + 0.6 * (n - 0.5) + 0.35 * f)
    c = mix(c, c * 0.6, cross * 0.8)
    m = ss(0.58, 0.68, noise(1.8, 165, 1, 24) + 0.1 * (f - 0.5))
    c = mix(c, lum(mix(flat("#4a8a34"), flat("#9ad04a"), f), 0.8), m * 0.8)
    return c, 0.9 * hgt + 0.3 * (n - 0.5) - 0.2 * cross + 0.1 * m, 0.95, 0.16


def cinder():
    d, a, b, u, v = blocks(8, 4, 0.5, 0.008, 0.0, 0.001, 170)
    n, f = noise(1.6, 171, 2, 60), noise(0.7, 172, 40)
    top = ss(0, 0.005, d)
    c = lum(mix(flat("#b4aea4"), flat("#9c988f"), a), 0.84 + 0.3 * (n - 0.5) + 0.22 * (f - 0.5))
    c = mix(c, flat("#c86a44"), ss(0.90, 0.905, b) * 0.85)
    c = mix(flat("#d8d2c6") * 0.9, c, top)
    blob = ss(0.64, 0.70, noise(1.6, 173, 4, 60)) * ss(0.02, 0.0, d - 0.006)       # squeezed-out mortar
    c = mix(c, flat("#dcd6ca"), blob * 0.7)
    return c, 0.6 * top + 0.35 * blob + 0.06 * f, 0.95, 0.03


def marble():
    d, a, b, u, v = blocks(4, 3, 0.5, 0.007, 0.0, 0.0, 180)
    w = noise(1.9, 181, 1, 40)
    vein = ss(0.030, 0.0, np.abs(noise(1.9, 182, 1, 60) - 0.5)) * ss(0.35, 0.7, w)
    top = ss(0, 0.004, d)
    c = lum(mix(flat("#fbf6ee"), flat("#e8e6f0"), a), 0.92 + 0.14 * (w - 0.5) + 0.08 * (0.5 - v))
    c = mix(c, flat("#a8a4c0"), vein * 0.6)
    gold = ss(0.022, 0.019, np.abs(d - 0.040)) * (b > 0.62)
    c = mix(c, flat("#e8b84a"), gold)
    c = mix(flat("#9a92a8"), c, top)
    return c, 0.6 * top + 0.16 * gold, 0.25 + 0.2 * (1 - top), 0.03


def gold():
    k = 3
    u, v = (X * k) % 1 - 0.5, (Y * k) % 1 - 0.5
    alt = (np.floor(X * k) + np.floor(Y * k)) % 2
    r, an = np.sqrt(u * u + v * v), np.arctan2(v, u)
    ray = 0.30 + 0.07 * np.cos(an * 12)
    sun = np.maximum(ss(0.02, 0.0, np.abs(r - ray) - 0.012), ss(0.16, 0.14, r))
    dia = np.abs(u) + np.abs(v)
    lat = np.maximum(ss(0.02, 0.008, np.abs(dia - 0.42)), ss(0.02, 0.008, np.abs(dia - 0.20)))
    m = np.where(alt > 0, sun, lat)
    edge = ss(0.030, 0.018, np.minimum(0.5 - np.abs(u), 0.5 - np.abs(v)))
    m = np.maximum(m, edge)
    n = noise(1.7, 191, 2, 50)
    c = mix(mix(flat("#a8242c"), flat("#1f5a8c"), alt), flat("#ffcf52"), m)
    c = lum(c, 0.88 + 0.22 * (n - 0.5))
    return c, blur(m, 1.0) * 0.8 + 0.1 * n, 0.55 - 0.25 * m, 0.05


# --- ledges (pale: the place tints them) and grounds

def tile():
    d, a, b, u, v = blocks(3, 3, 0.5, 0.014, 0.0, 0.004, 200)
    n, f = noise(1.6, 201, 3, 60), noise(0.9, 202, 14)
    top, dome = ss(0, 0.006, d), ss(0, 0.03, d)
    c = lum(flat("#f0f0f0"), 0.80 + 0.14 * a + 0.24 * (n - 0.5) + 0.10 * (f - 0.5))
    c = mix(c, c * 1.12, ss(0.05, 0.02, d) * top)
    return mix(flat("#707070"), c, top), 0.8 * dome + 0.1 * (n - 0.5), 0.8, 0.05


def plank():
    c, h, r, dd = T.planks("#b07a48", "#8a5a32", 210, 5, 0.4, gapc="#2c1a0e", cols=2, relief=0.02)
    return np.clip(c * 1.15, 0, 1), h, r, 0.03


def tread():
    k = 6
    u, v = (X * k) % 1 - 0.5, (Y * k) % 1 - 0.5
    alt = (np.floor(X * k) + np.floor(Y * k)) % 2
    p, q = np.where(alt > 0, u + v, u - v) * 0.707, np.where(alt > 0, u - v, u + v) * 0.707
    m = ss(1.0, 0.7, (p / 0.40) ** 2 + (q / 0.11) ** 2)
    n = noise(1.6, 221, 2, 60)
    c = lum(flat("#d8dce4"), 0.72 + 0.22 * m + 0.26 * (n - 0.5))
    return c, 0.7 * m, 0.45 + 0.15 * n, 0.02


def snow():
    n, f = noise(1.9, 230, 1, 40), noise(0.5, 231, 60)
    c = mix(flat("#dcecff"), flat("#ffffff"), n)
    c = mix(c, flat("#ffffff"), ss(0.80, 0.86, f))
    return c, 0.8 * n + 0.1 * f, 0.75 - 0.4 * ss(0.80, 0.86, f), 0.06


def grass():
    n, f, k = noise(1.8, 240, 1, 30), noise(0.8, 241, 24), noise(1.2, 242, 6, 160, 1.0, 0.5)
    c = mix(flat("#3f9a3a"), flat("#8ad04a"), np.clip(0.5 * n + 0.7 * (k - 0.2), 0, 1))
    c = lum(c, 0.8 + 0.35 * f)
    fl = ss(0.90, 0.93, noise(0.8, 243, 30, 120))
    c = mix(c, flat("#fff2a0"), fl * 0.8)
    return c, 0.6 * k + 0.4 * f, 0.95, 0.05


def sand():
    w = noise(1.9, 250, 1, 12)
    rp = 0.5 + 0.5 * np.sin((Y * 14 + 1.6 * (w - 0.5) * 4) * 2 * np.pi / 1.0)
    n, f = noise(1.6, 251, 2, 60), noise(0.5, 252, 60)
    c = lum(mix(flat("#e8b46a"), flat("#ffd894"), 0.6 * rp + 0.4 * n), 0.9 + 0.12 * (f - 0.5))
    return c, 0.6 * rp + 0.3 * n, 0.95, 0.03


def street():
    """A town seen from its roofs: paving with kerbs and lines."""
    d, a, b, u, v = blocks(12, 12, 0.5, 0.005, 0.0, 0.0, 260)
    n = noise(1.7, 261, 2, 60)
    c = lum(mix(flat("#a89c94"), flat("#948a88"), a), 0.86 + 0.24 * (n - 0.5))
    c = mix(flat("#6a6066"), c, ss(0, 0.004, d))
    return c, 0.5 * ss(0, 0.004, d), 0.9, 0.02


def lava():
    n1, n2 = noise(1.9, 270, 1, 20), noise(1.4, 271, 4, 80)
    f1, e, q = cells(24, 272)
    plate = ss(0.02, 0.07, e + 0.05 * (n2 - 0.5)) * ss(0.36, 0.46, n1)
    c = mix(mix(flat("#ff5a10"), flat("#ffc83a"), n2), lum(flat("#3a2228"), 0.7 + 0.6 * n2), plate)
    return c, 0.6 * plate + 0.1 * n2, 0.8, 0.06, (1 - plate) * (0.6 + 0.4 * n2)


def rock():
    f1, e, q = cells(30, 280)
    n, f = noise(1.6, 281, 2, 60), noise(0.9, 282, 14)
    c = lum(mix(flat("#a09a94"), flat("#86827e"), q), 0.7 + 0.5 * n + 0.2 * (f - 0.5))
    c = mix(c, c * 0.6, ss(0.02, 0.0, e))
    return c, 0.6 * n + 0.3 * ss(0, 0.05, e) + 0.1 * f, 0.92, 0.12


def parquet():
    d, a, b, u, v = blocks(8, 4, 0.5, 0.004, 0.0, 0.0, 290)
    g = noise(1.1, 291, 3, 300, 1.0, 0.07)
    c = lum(mix(flat("#a8683a"), flat("#7a4626"), a), 0.75 + 0.55 * g)
    return mix(flat("#2c1810"), c, ss(0, 0.003, d)), 0.5 * ss(0, 0.004, d) + 0.1 * g, 0.35 + 0.2 * g, 0.01


def belt():
    """Conveyor rubber: chevrons pointing along +x (the game slides the picture)."""
    n = noise(1.6, 300, 2, 60)
    v = ((X * 2 - np.abs(Y - 0.5) * 1.1) % 1)
    m = ss(0.0, 0.03, v) * ss(0.42, 0.39, v)
    slat = ss(0.02, 0.0, np.abs(((X * 10) % 1) - 0.5) - 0.44) * 0
    c = mix(flat("#30343c"), flat("#ffc828"), m)
    c = lum(c, 0.86 + 0.26 * (n - 0.5)) * (1 - 0.35 * ss(0.10, 0.0, (X * 10) % 1))[..., None]
    return c, 0.5 + 0.2 * m - 0.4 * ss(0.10, 0.0, (X * 10) % 1) + slat, 0.75, 0.02


# name: (painter, metres one tile covers in the game)
LAYERS = {
    "castle": (castle, 4.2), "town": (town, 2.6), "moss": (moss, 4.2), "canyon": (canyon, 7.0), "brass": (brass, 3.6),
    "glass": (glass, 5.6), "ice": (ice, 4.6), "books": (books, 3.4), "basalt": (basalt, 5.0), "well": (well, 4.4),
    "candy": (candy, 3.6), "temple": (temple, 4.4), "light": (light, 6.4), "dam": (dam, 6.0), "crystal": (crystal, 5.0),
    "station": (station, 4.8), "bark": (bark, 5.0), "cinder": (cinder, 2.8), "marble": (marble, 4.6), "gold": (gold, 3.6),
    "tile": (tile, 1.8), "plank": (plank, 1.8), "tread": (tread, 1.6), "snow": (snow, 6.0), "grass": (grass, 7.0),
    "sand": (sand, 9.0), "street": (street, 9.0), "lava": (lava, 14.0), "rock": (rock, 9.0), "parquet": (parquet, 5.0), "belt": (belt, 1.6),
}


def webp(a, q):
    f = io.BytesIO()
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1"), "RGBA").save(f, "webp", quality=q, method=4, alpha_quality=70, exact=True)
    return f.getvalue()


def bake(name):
    fn, metres = LAYERS[name]
    got = fn()
    c, h, r, depth = got[:4]
    glow = got[4] if len(got) > 4 else np.zeros((N, N))
    s = depth / metres * N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * s
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * s
    ln = np.sqrt(gx * gx + gy * gy + 1)
    hn = (h - h.min()) / max(np.ptp(h), 1e-6)
    ao = np.clip(1 - 1.5 * np.clip(blur(hn, 6) - hn, 0, 1) - 0.6 * np.clip(blur(hn, 18) - hn, 0, 1), 0.25, 1)
    A = np.dstack([np.clip(c, 0, 1), np.clip(glow, 0, 1)])
    B = np.dstack([-gx / ln * 0.5 + 0.5, gy / ln * 0.5 + 0.5, np.clip(np.broadcast_to(r, (N, N)), 0.04, 1), ao])
    for k, a, q in (("a", A, 80), ("b", B, 74)):
        with open(os.path.join(TMP, f"{name}_{k}.webp"), "wb") as f:
            f.write(webp(a, q))
    return name


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("layers", nargs="*")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    os.makedirs(TMP, exist_ok=True)
    todo = [n for n in LAYERS if n in a.layers or not os.path.exists(os.path.join(TMP, n + "_b.webp"))]
    with Pool(2) as p:
        for n in p.imap_unordered(bake, todo):
            print(n, flush=True)
    index, blob = {}, b""
    for n, (_, m) in LAYERS.items():
        index[n] = {"m": m}
        for k in "ab":
            d = open(os.path.join(TMP, f"{n}_{k}.webp"), "rb").read()
            index[n][k] = [len(blob), len(d)]
            blob += d
    head = json.dumps(index).encode()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "wb") as f:
        f.write(struct.pack("<I", len(head)) + head + blob)
    print("places.pak", os.path.getsize(OUT) // 1024, "KB")
    if a.sheet:
        s = Image.new("RGB", (6 * 300, 6 * 300))
        for i, n in enumerate(LAYERS):
            im = Image.open(os.path.join(TMP, n + "_a.webp")).convert("RGB")
            two = Image.new("RGB", (N * 2, N * 2))
            for x in (0, N):
                for y in (0, N):
                    two.paste(im, (x, y))
            s.paste(two.resize((296, 296)), (i % 6 * 300, i // 6 * 300))
        s.save(a.sheet, quality=88)


if __name__ == "__main__":
    main()
