"""Turned (3D, id turned2): paints every surface of Vellmoor in numpy (self-made, no source pictures).

    python tools/turned2_textures.py [layer ...] [--sheet out.jpg]

Each layer is a seamless 1024 px tile: picture A = colour + height, picture B = normal x, normal y,
roughness, ambient occlusion. All layers go into one file, games/turned2/tex/surfaces.pak (webp inside),
which turned2_mats.gd turns into two Texture2DArrays, so one material draws the whole town.
The order of LAYERS is the layer number: append only, turned2_mats.gd names them in the same order.
Drafts of single layers are kept in the temp folder so one can be repainted without the others.
"""
import argparse
import io
import os
import struct
import sys
import tempfile

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "games", "turned2", "tex", "surfaces.pak")
TMP = os.path.join(tempfile.gettempdir(), "turned2_layers")
N = 1024
Y, X = np.mgrid[0:N, 0:N] / N


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]) ** 1.0


def noise(beta=1.8, seed=0, lo=1, hi=512, ax=1.0, ay=1.0):
    """Seamless spectral noise, 0..1, mean 0.5. beta: larger = softer. ax / ay stretch it."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)).astype("f4"))
    ky = np.fft.fftfreq(N, 1 / N)[:, None] * ay
    kx = np.fft.rfftfreq(N, 1 / N)[None, :] * ax
    k = np.sqrt(kx * kx + ky * ky)
    a = np.where((k >= lo) & (k <= hi), 1 / np.maximum(k, 1e-6) ** beta, 0)
    v = np.fft.irfft2(f * a, s=(N, N))
    return np.clip(0.5 + v / (v.std() * 5.0), 0, 1)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, s):
    return nd.gaussian_filter(a, s, mode="wrap")


def mix(a, b, m):
    m = m[..., None] if np.ndim(m) == 2 else m
    return a * (1 - m) + b * m


def flat(c):
    return np.ones((N, N, 3)) * (rgb(c) if isinstance(c, str) else c)


def blocks(rows, cols, stagger=0.5, gap=0.004, jitter=0.0, warp=0.0, seed=0, bond=None):
    """A wall of blocks: -> (distance to the edge in tile units, random number per block, rnd 2, u, v)."""
    r = np.random.default_rng(seed)
    x = (X + warp * (noise(1.6, seed + 91, 3, 60) - 0.5)) % 1
    y = (Y + warp * (noise(1.6, seed + 92, 3, 60) - 0.5)) % 1
    if jitter:
        ye = (np.arange(rows + 1) + np.concatenate([[0], r.uniform(-jitter, jitter, rows - 1), [0]])) / rows
    else:
        ye = np.arange(rows + 1) / rows
    ri = np.clip(np.searchsorted(ye, y.ravel(), "right") - 1, 0, rows - 1).reshape(N, N)
    d = np.zeros((N, N))
    idn, idm, uu, vv = (np.zeros((N, N)) for _ in range(4))
    for i in range(rows):
        m = ri == i
        n = cols if np.isscalar(cols) else int(r.integers(cols[0], cols[1] + 1))
        off = (stagger * (i % 2) if stagger is not None else r.random()) / n
        e = np.sort((np.arange(n) + r.uniform(-jitter, jitter, n)) / n + off)
        e = np.concatenate([[e[-1] - 1], e, [e[0] + 1]])
        xx = (x[m] - e[1]) % 1 + e[1]
        ci = np.searchsorted(e, xx, "right") - 1
        a, b = e[ci], e[ci + 1]
        dx = np.minimum(xx - a, b - xx)
        yy = y[m]
        dy = np.minimum(yy - ye[i], ye[i + 1] - yy)
        d[m] = np.minimum(dx, dy) - gap / 2
        ra, rb = r.random(n), r.random(n)
        idn[m], idm[m] = ra[ci % n], rb[ci % n]
        uu[m], vv[m] = (xx - a) / (b - a), (yy - ye[i]) / (ye[i + 1] - ye[i])
    return d, idn, idm, uu, vv


def cells(n, seed, jitter=1.0):
    """Seamless Voronoi: -> (F1, F2 - F1, random per cell)."""
    r = np.random.default_rng(seed)
    p = r.random((n, 2)) if jitter >= 1 else None
    if p is None:
        k = int(np.sqrt(n))
        g = np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2)
        p = ((g + 0.5 + (r.random(g.shape) - 0.5) * jitter) / k) % 1
    m = len(p)
    q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    keep = ((q > -0.3) & (q < 1.3)).all(1)
    idx = np.tile(np.arange(m), 9)[keep]
    d, i = cKDTree(q[keep]).query(np.stack([X.ravel(), Y.ravel()], 1).astype("f4"), 2)
    rnd = r.random(m)
    return d[:, 0].reshape(N, N), (d[:, 1] - d[:, 0]).reshape(N, N), rnd[idx[i[:, 0]]].reshape(N, N)


def grain(seed, along="x", fine=1.0):
    """Wood fibres."""
    a, b = (0.05, 1.0) if along == "y" else (1.0, 0.05)
    g = noise(1.1, seed, 2, 500, *( (a * 1.0, b) if along == "x" else (b, a) ))
    return g


# ------------------------------------------------------------------ the layers: -> colour, height, roughness, depth (m of relief per tile)

def cobble():
    """Street setts: worn round by wheels, each a slightly different stone, sand and moss in the joints."""
    d, a, b, u, v = blocks(17, 11, None, 0.009, 0.16, 0.012, 1)
    f, g = noise(0.6, 7, 60), noise(1.05, 8, 14, 300)
    d2 = d + 0.006 * (g - 0.5)
    top = ss(0, 0.012, d2)
    dome = 1 - ((u - 0.5) ** 2 + (v - 0.5) ** 2) * 1.6
    h = top * (0.56 + 0.22 * a) + 0.10 * (noise(1.5, 2, 6) - 0.5) + 0.15 * top * dome + 0.10 * (g - 0.5) * top
    c = mix(flat("#87827a"), flat("#6b6c6e"), a)
    c = mix(c, flat("#93806a"), ss(0.78, 0.95, b))
    c = mix(c, flat("#5a5654"), ss(0.16, 0.04, b))
    c = c * ((0.60 + 0.34 * noise(1.2, 3, 8) + 0.26 * g + 0.12 * f) * (0.80 + 0.22 * dome))[..., None]
    pit = ss(0.27, 0.16, noise(0.9, 9, 40, 380)) * top
    c = mix(c, c * 0.55, pit * 0.7)
    c = mix(flat("#453f36") * (0.6 + 0.6 * noise(0.8, 4, 20))[..., None], c, top)
    c = mix(c, flat("#474d34"), (1 - top) * ss(0.55, 0.75, noise(2, 5, 2, 40)) * 0.55)
    return c, h, 0.86 - 0.22 * top * noise(1.4, 6, 4), 0.030


def flagstone():
    d, a, b, u, v = blocks(6, (3, 4), None, 0.005, 0.12, 0.004, 11)
    n, f, g = noise(1.7, 12, 3), noise(0.7, 13, 40), noise(1.1, 16, 12)
    d2 = d + 0.010 * (noise(1.3, 17, 12, 200) - 0.5) * (0.4 + b)                  # worn, broken edges
    top = ss(0, 0.0045, d2)
    worn = ss(0.0, 0.05, d2)
    h = top * (0.62 + 0.14 * a + 0.10 * worn) + 0.16 * (n - 0.5) + 0.10 * (g - 0.5) + 0.05 * (f - 0.5)
    c = mix(mix(flat("#8e887c"), flat("#75736e"), a), flat("#7f7565"), ss(0.7, 0.9, b)) * (0.66 + 0.38 * n + 0.22 * g + 0.14 * f)[..., None]
    pit = ss(0.30, 0.18, noise(0.9, 18, 30, 300))
    c = mix(c, c * 0.55, pit * 0.7)
    c = mix(flat("#3a362f") * (0.7 + 0.6 * f)[..., None], c, top)
    crack = ss(0.008, 0.0, np.abs(noise(2.0, 15, 2, 60) - 0.5)) * (b > 0.7) * top
    return mix(c, c * 0.42, crack), h - crack * 0.2 - pit * 0.06, 0.84 - 0.14 * n + 0.08 * pit, 0.014


def drip(seed, long=0.07):
    """What the rain leaves on a wall: thin runs that go DOWN (x changes fast, y slowly)."""
    v = noise(1.35, seed, 2, 320, 1.0, 1.0)
    f = np.fft.rfft2(np.random.default_rng(seed).standard_normal((N, N)))
    ky = np.fft.fftfreq(N, 1 / N)[:, None] / long
    kx = np.fft.rfftfreq(N, 1 / N)[None, :]
    k = np.sqrt(kx * kx + ky * ky)
    v = np.fft.irfft2(f * np.where((k >= 3) & (k <= 420), 1 / np.maximum(k, 1e-6) ** 1.25, 0), s=(N, N))
    return np.clip(0.5 + v / (v.std() * 5.0), 0, 1)


def brick(c1, c2, c3, c4, mortar, seed):
    """Hand-made brick in lime mortar: no two the same colour, corners knocked off, soot from a hundred chimneys."""
    d, a, b, u, v = blocks(26, 8, 0.5, 0.0044, 0.0, 0.0030, seed)
    f, n, m = noise(0.55, seed + 3, 60), noise(1.5, seed + 2, 4), noise(1.0, seed + 1, 25, 260)
    d2 = d + 0.0060 * (m - 0.5) + 0.0016 * (f - 0.5)
    top = ss(0, 0.0036, d2)
    c = mix(flat(c1), flat(c2), ss(0.15, 0.75, a))
    c = mix(c, flat(c3), ss(0.80, 0.90, b))
    c = mix(c, flat(c4), ss(0.20, 0.10, b))
    fire = noise(1.2, seed + 6, 10, 120)                                                # burnt darker on one side
    c = c * (0.62 + 0.30 * n + 0.26 * f + 0.28 * m)[..., None]
    c = mix(c, c * rgb("#8c7a78") * 1.1, ss(0.52, 0.75, fire + 0.25 * (u - 0.5)) * 0.55)
    pit = ss(0.26, 0.16, noise(0.8, seed + 7, 60, 400)) * top
    c = mix(c, c * 0.50, pit * 0.8)
    mo = flat(mortar) * (0.62 + 0.40 * f + 0.34 * m)[..., None]
    c = mix(mo, c, top)
    soot = np.clip(ss(0.48, 0.85, noise(2.2, seed + 4, 1, 12)) * 0.75 + ss(0.56, 0.86, drip(seed + 5)) * 0.35, 0, 1)
    c = mix(c, c * rgb("#4d4a48") * 1.3, soot * 0.62)
    lime = ss(0.74, 0.90, noise(1.9, seed + 8, 2, 60)) * ss(0.35, 0.65, m)              # salts coming out
    c = mix(c, flat("#b9b0a2"), lime * 0.22)
    h = top * (0.60 + 0.20 * a) + 0.12 * (f - 0.5) * (0.6 + top) + 0.16 * (m - 0.5) * top - 0.16 * pit
    return c, h, 0.92 - 0.12 * a * top, 0.013


def ashlar():
    """Dressed stone: every block sawn from another bed, its edge worked with a chisel, black where the rain does not wash it."""
    d, a, b, u, v = blocks(8, (4, 5), None, 0.0030, 0.0, 0.0010, 41)
    n, f, g = noise(1.7, 42, 3), noise(0.55, 43, 70), noise(1.05, 45, 14, 300)
    d2 = d + 0.0044 * (g - 0.5) + 0.0010 * (f - 0.5)
    top = ss(0, 0.0034, d2)
    rim = ss(0.017, 0.013, d) * top                                                      # the chiselled border
    c = mix(flat("#938a7b"), flat("#7d776e"), ss(0.1, 0.8, a))
    c = mix(c, flat("#a2967f"), ss(0.78, 0.95, b))
    c = mix(c, flat("#6f6b65"), ss(0.22, 0.08, b))
    bed = noise(1.5, 46, 3, 200, 0.35, 1.0)                                              # faint layers of the quarry
    bed = bed[(Y * N).astype(int) - 0, ((X * N).astype(int) + (a * 911).astype(int)) % N]
    c = c * (0.66 + 0.24 * n + 0.22 * g + 0.12 * f + 0.16 * (bed - 0.5))[..., None]
    c = mix(c, c * 1.12, rim * 0.6)
    pit = ss(0.27, 0.15, noise(0.85, 47, 40, 380)) * top
    c = mix(c, c * 0.52, pit * 0.8)
    c = mix(flat("#4d483f") * (0.6 + 0.5 * f + 0.3 * g)[..., None], c, top)
    runs = drip(44)
    soot = np.clip(ss(0.50, 0.86, runs) * 0.55 + ss(0.52, 0.80, noise(2.1, 48, 1, 14)) * 0.45, 0, 1)
    c = mix(c, c * rgb("#56524f") * 1.25, soot * 0.72)
    c = mix(c, c * 0.72, ss(0.10, 0.0, v) * top * 0.6)                                   # under the joint above
    tool = 0.5 + 0.5 * np.sin(X * N * 0.42 + 9 * g)
    return c, top * (0.66 + 0.10 * a) + 0.10 * (n - 0.5) + 0.20 * (g - 0.5) * top + 0.07 * (f - 0.5) - 0.12 * pit + 0.02 * tool * rim, 0.90 - 0.06 * n, 0.016


def rubble():
    f1, e, r = cells(90, 51, 0.8)
    w, n, f, g = noise(1.4, 52, 8), noise(1.5, 53, 6), noise(0.6, 55, 60), noise(1.05, 56, 16, 300)
    e2 = e + 0.016 * (w - 0.5) + 0.010 * (g - 0.5)
    top = ss(0.008, 0.022, e2)
    dome = ss(0.0, 0.075, e2)
    c = mix(mix(flat("#857d6e"), flat("#67645f"), r), flat("#776a58"), ss(0.75, 0.9, (r * 7.3) % 1)) * (0.52 + 0.34 * n + 0.34 * g + 0.20 * f)[..., None]
    pit = ss(0.27, 0.15, noise(0.9, 57, 30, 380)) * top
    c = mix(c, c * 0.5, pit * 0.7)
    c = mix(flat("#4a453b") * (0.6 + 0.5 * w + 0.4 * f)[..., None], c, top)
    moss = ss(0.56, 0.72, noise(2.0, 54, 2, 60) + 0.10 * (g - 0.5) + 0.06 * (1 - top))
    c = mix(c, mix(flat("#363b24"), flat("#565a38"), g) * (0.6 + 0.7 * f)[..., None], moss * 0.55)
    return c, top * (0.36 + 0.24 * r) + 0.30 * dome + 0.22 * (g - 0.5) + 0.12 * (n - 0.5) - 0.10 * pit + 0.06 * moss * f, 0.93, 0.050


def damp(seed, lo=0.60):
    """Old water marks: cloudy patches with a darker rim where they dried."""
    q = noise(2.1, seed, 1, 90)
    return ss(lo, lo + 0.10, q) * 0.45 + ss(0.030, 0.0, np.abs(q - lo - 0.02)) * 0.55


def plaster():
    n, m, f = noise(2.0, 61, 1, 80), noise(1.0, 62, 10), noise(0.6, 67, 60)
    c = flat("#c9bfa8") * (0.76 + 0.22 * n + 0.12 * m + 0.05 * f)[..., None]
    q = noise(1.7, 63, 2)
    fall = ss(0.735, 0.755, q)
    d, a, b, u, v = blocks(26, 8, 0.5, 0.0055, 0.0, 0.003, 64)
    br = mix(flat("#6b6357"), mix(flat("#6d4436"), flat("#7f5a45"), a) * (0.6 + 0.3 * m + 0.3 * f)[..., None], ss(0, 0.004, d + 0.004 * (m - 0.5)))
    c = mix(c, c * rgb("#84745a") * 1.25, np.clip(damp(65, 0.58), 0, 1) * 0.55)
    c = mix(c, c * rgb("#847762") * 1.25, ss(0.60, 0.88, drip(68)) * 0.45)
    c = mix(c, br, fall)
    c = mix(c, c * 0.55, ss(0.030, 0.0, np.abs(q - 0.745)) * 0.5)                         # the broken edge
    crack = ss(0.005, 0.0, np.abs(noise(1.9, 66, 2, 90) - 0.5)) * ss(0.45, 0.6, n)
    c = mix(c, c * 0.5, crack)
    return c, 0.70 + 0.10 * (n - 0.5) + 0.08 * (m - 0.5) + 0.03 * (f - 0.5) - 0.35 * fall + 0.12 * fall * ss(0, 0.004, d) - 0.2 * crack, 0.92 - 0.0 * n, 0.014


def planks(c1, c2, seed, rows, wear, gapc="#0d0a08", rough=0.62, cols=2, relief=0.006, nails=True):
    d, a, b, u, v = blocks(rows, cols, None, 0.0032, 0.0, 0.0008, seed)
    top = ss(0, 0.0030, d)
    # every board its own piece of wood
    g = noise(1.15, seed + 1, 3, 500, 0.07, 1.0)
    sh = (a * 997).astype(int)
    g2 = g[(np.arange(N)[:, None] + sh * 37) % N, (np.arange(N)[None, :] + sh * 71) % N]
    rings = 0.5 + 0.5 * np.sin((g2 * 34 + (v - 0.5) * 3) * 2.2)
    c = mix(flat(c1), flat(c2), np.clip(a * 0.55 + rings * 0.30 + (g2 - 0.5) * 0.9, 0, 1)) * (0.78 + 0.30 * b)[..., None]
    w = ss(0.45, 0.8, noise(1.8, seed + 2, 2, 60)) * wear
    c = mix(c, c.mean(2, keepdims=True) * rgb("#c9c0b2") * 1.5, w * 0.6)
    if nails:
        nl = (np.minimum(u, 1 - u) < 0.012) & (np.abs(np.abs(v - 0.5) - 0.27) < 0.05)
        c = mix(c, flat("#1b1714"), blur(nl.astype("f8"), 1.0))
    c = mix(flat(gapc), c, top)
    h = top * (0.72 + 0.10 * b) + (g2 - 0.5) * 0.30 + (rings - 0.5) * 0.05
    return c, h, np.clip(rough + 0.22 * (g2 - 0.5) + 0.2 * w, 0.2, 1), relief


def paintwood():
    g = noise(1.2, 95, 3, 500, 1.0, 0.06)
    n = noise(1.8, 96, 2, 60)
    c = flat("#d6d6d6") * (0.88 + 0.12 * g + 0.10 * (n - 0.5))[..., None]
    chip = ss(0.80, 0.83, noise(1.3, 97, 4) * 0.7 + g * 0.35)
    c = mix(c, flat("#6d5a45") * (0.6 + 0.6 * g)[..., None], chip)
    return c, 0.6 + 0.16 * (g - 0.5) - 0.18 * chip, 0.52 + 0.16 * n + 0.25 * chip, 0.003


def slate():
    d, a, b, u, v = blocks(14, 9, 0.5, 0.0030, 0.0, 0.003, 101)
    n = noise(1.4, 102, 4)
    step = v                                       # each tile lies over the next row
    c = mix(flat("#454b55"), flat("#34383f"), a)
    c = mix(c, flat("#584f55"), ss(0.82, 0.95, b)) * (0.7 + 0.55 * n)[..., None]
    c = mix(c, flat("#4b5338") * (0.6 + 0.7 * n)[..., None], ss(0.62, 0.80, noise(1.9, 103, 2, 60)) * 0.55)
    top = ss(0, 0.004, d)
    c = mix(c * 0.25, c, np.minimum(top, 0.35 + 0.65 * ss(0.0, 0.10, v)))
    return c, top * (0.30 + 0.50 * step + 0.08 * a) + 0.10 * (n - 0.5), 0.62 + 0.2 * n, 0.030


def damask():
    """Wallpaper: a mirrored flourish, printed in a satin tone on tone (tinted by the wall)."""
    k = 4
    x = np.abs(((X * k) % 1) - 0.5) * 2
    row = np.floor(X * k) % 2
    y = ((Y * k * 0.75 * 4 / 3 + 0.5 * row) % 1)
    yy = y - 0.5
    leaf = lambda cx, cy, r, sq, rot: (((x - cx) * np.cos(rot) + (yy - cy) * np.sin(rot)) / r) ** 2 + ((-(x - cx) * np.sin(rot) + (yy - cy) * np.cos(rot)) / (r * sq)) ** 2
    m = np.zeros((N, N))
    for cx, cy, r, sq, rot in ((0, 0, .20, 1.7, 0), (.30, -.10, .22, .36, -.8), (.30, .16, .24, .33, .7), (.16, -.30, .20, .40, -1.2), (.16, .34, .18, .42, 1.2),
                               (.56, 0.02, .16, .45, 0), (.62, .26, .15, .4, .9), (.62, -.24, .15, .4, -.9), (.94, .46, .14, 1.2, 0), (.94, -.46, .14, 1.2, 0)):
        e = leaf(cx, cy, r, sq, rot)
        m = np.maximum(m, ss(1.0, 0.86, e) - 0.65 * ss(0.50, 0.42, e) * ss(0.18, 0.26, e))
    m = blur(m, 0.8)
    n = noise(1.9, 111, 2, 80)
    c = mix(flat("#a8a8a8"), flat("#dcdcdc"), m) * (0.84 + 0.30 * n)[..., None]
    age = ss(0.55, 0.9, noise(1.7, 112, 1, 60, 1, 0.15))
    c = mix(c, c * rgb("#b09a72") * 1.25, age * 0.6)
    return c, 0.5 + 0.10 * m + 0.05 * noise(0.5, 113, 100), 0.78 - 0.32 * m, 0.0016


def checker():
    k = 6
    d, a, b, u, v = blocks(k, k, 0.0, 0.006, 0.0, 0.0004, 121)
    chk = (np.floor(X * k) + np.floor(Y * k)) % 2
    top = ss(0, 0.004, d)
    vein = ss(0.030, 0.0, np.abs(noise(1.8, 122, 2) - 0.5))
    n = noise(1.6, 123, 3)
    c = mix(flat("#cfc9bc"), flat("#26282b"), chk) * (0.86 + 0.16 * a + 0.12 * (n - 0.5))[..., None]
    c = mix(c, mix(flat("#8f8a82"), flat("#7d7f82"), chk), vein * 0.45)
    c = mix(flat("#4a443a"), c, top)
    return c, top * (0.8 + 0.03 * a), np.where(top > 0.5, 0.20 + 0.25 * n, 0.9), 0.004


def flowerpaper():
    k = 5
    c = flat("#b9ad92") * (0.88 + 0.22 * noise(1.9, 131, 2, 80))[..., None]
    st = ss(0.06, 0.04, np.abs((X * k % 1) - 0.0)) + ss(0.06, 0.04, np.abs((X * k % 1) - 1.0))
    c = mix(c, flat("#8d8468"), np.clip(st, 0, 1) * 0.5)
    r = np.random.default_rng(3)
    for i in range(k):
        for j in range(6):
            cx, cy = (i + 0.5) / k, (j + 0.5 * (i % 2)) / 6
            dx, dy = ((X - cx + 0.5) % 1) - 0.5, ((Y - cy + 0.5) % 1) - 0.5
            rr, th = np.hypot(dx, dy), np.arctan2(dy, dx)
            for q in range(3):
                an = r.uniform(0, 6.28)
                lx, ly = dx - 0.035 * np.cos(an), dy - 0.035 * np.sin(an)
                e = ((lx * np.cos(an) + ly * np.sin(an)) / 0.024) ** 2 + ((-lx * np.sin(an) + ly * np.cos(an)) / 0.009) ** 2
                c = mix(c, flat("#5f6b4c"), ss(1.1, 0.8, e) * 0.75)
            pet = 0.020 * (1 + 0.22 * np.cos(5 * th))
            c = mix(c, flat("#8e4c4a"), ss(1.05, 0.85, rr / pet) * 0.8)
            c = mix(c, flat("#c58a78"), ss(1.0, 0.6, rr / (pet * 0.5)) * 0.7)
    age = ss(0.5, 0.9, noise(1.7, 132, 1, 60, 1, 0.15))
    return mix(c, c * rgb("#a8906a") * 1.3, age * 0.6), 0.5 + 0.04 * noise(0.5, 133, 100), 0.88 + 0 * X, 0.001


def rug(field, border, accent, light, seed, long=False):
    """One whole Persian rug over the tile (not repeated)."""
    ax, ay = X, Y
    ed = np.minimum(np.minimum(ax, 1 - ax), np.minimum(ay, 1 - ay))
    c = flat(field)
    mx, my = np.abs(ax - 0.5) * 2, np.abs(ay - 0.5) * 2
    k = 9
    fx, fy = np.abs(((mx * k) % 1) - 0.5) * 2, np.abs(((my * k) % 1) - 0.5) * 2
    dia = np.abs(fx) + np.abs(fy)
    alt = (np.floor(mx * k) + np.floor(my * k)) % 2
    c = mix(c, flat(accent), ss(0.62, 0.52, dia) * (alt > 0.5) * 0.9)
    c = mix(c, flat(light), ss(0.28, 0.20, dia) * 0.85)
    c = mix(c, flat(border), ss(0.08, 0.05, np.abs(dia - 0.95)) * 0.6)
    med = (mx / 0.62) + (my / 0.62)
    for lim, col in ((1.0, border), (0.93, light), (0.88, accent), (0.70, field), (0.62, light), (0.57, border), (0.35, accent), (0.22, light)):
        c = mix(c, flat(col), ss(lim + 0.012, lim - 0.012, med + 0.05 * np.cos(np.arctan2(my, mx) * 16)))
    b1 = ed < 0.135
    t = np.where(np.minimum(ax, 1 - ax) < np.minimum(ay, 1 - ay), ay, ax) * 22
    zz = np.abs((t % 1) - 0.5) * 2
    bc = mix(flat(border), flat(light), ss(0.10, 0.04, np.abs(ed - 0.07 - 0.022 * (zz - 0.5))))
    bc = mix(bc, flat(accent), ss(0.34, 0.24, np.hypot((zz - 0.5) * 1.0, (ed - 0.07) * 18)) * 0.9)
    c = np.where(b1[..., None], bc, c)
    for e0 in (0.022, 0.128):
        c = mix(c, flat(light), ss(0.006, 0.003, np.abs(ed - e0)))
    c = np.where((ed < 0.012)[..., None], rgb(light) * 0.8, c)
    kn = noise(0.2, seed, 120)
    c = c * (0.70 + 0.35 * kn + 0.22 * noise(1.8, seed + 1, 2, 60))[..., None]
    worn = ss(0.60, 0.85, noise(1.9, seed + 2, 2, 40))
    return mix(c, c * 0.75 + 0.08, worn * 0.6), 0.5 + 0.35 * (kn - 0.5) + 0.10 * (c.mean(2) - 0.3), 0.96 + 0 * X, 0.004


def dirt():
    n, m = noise(1.7, 161, 2), noise(0.8, 162, 20)
    f1, e, r = cells(700, 163)
    peb = ss(0.013, 0.008, f1) * (r > 0.55)
    c = mix(flat("#4a3d2e"), flat("#6b5a44"), n) * (0.75 + 0.5 * m)[..., None]
    c = mix(c, flat("#77736b") * (0.6 + 0.6 * r)[..., None], peb)
    leaf1, _, lr = cells(260, 164)
    lf = ss(0.020, 0.015, leaf1 * (1 + 0.5 * noise(1, 165, 20))) * (lr > 0.72)
    c = mix(c, mix(flat("#6a3f1f"), flat("#7d6a2f"), lr) * (0.5 + 0.8 * m)[..., None], lf * 0.85)
    return c, 0.35 + 0.5 * (n - 0.5) + 0.20 * (m - 0.5) + 0.35 * peb * (1 - (f1 / 0.013) ** 2).clip(0, 1) + 0.10 * lf, 0.95 - 0.0 * n, 0.050


def grass():
    n = noise(1.6, 171, 2)
    bl = noise(0.7, 172, 12, 500, 1.0, 0.28)
    b2 = noise(0.7, 173, 12, 500, 0.28, 1.0)
    g = np.maximum(bl, b2 * 0.95)
    c = mix(flat("#27301c"), flat("#5b6a35"), ss(0.42, 0.80, g)) * (0.65 + 0.6 * n)[..., None]
    c = mix(c, flat("#7c7142"), ss(0.60, 0.80, noise(1.4, 174, 6)) * 0.45)
    c = mix(c, flat("#3e3122"), ss(0.62, 0.72, noise(1.9, 175, 2, 60)) * 0.7)
    return c, g * 0.8 + 0.2 * n, 0.95 + 0 * X, 0.045


def bark():
    n = noise(1.3, 181, 2, 400, 1.0, 0.16)
    rid = np.abs(noise(1.5, 182, 3, 120, 1.0, 0.14) - 0.5) * 2
    h = ss(0.0, 0.35, rid) * 0.8 + 0.3 * (n - 0.5)
    c = mix(flat("#1f1a16"), flat("#5c5148"), ss(0.05, 0.5, rid)) * (0.6 + 0.75 * n)[..., None]
    c = mix(c, flat("#4d5a3a"), ss(0.60, 0.78, noise(1.8, 183, 2, 60)) * 0.5)
    return c, h, 0.95 + 0 * X, 0.050


def cloth():
    w = 0.5 + 0.25 * np.sin(X * N / 4 * np.pi) + 0.25 * np.sin(Y * N / 4 * np.pi)
    n = noise(1.4, 191, 3)
    c = flat("#d0d0d0") * (0.80 + 0.12 * w + 0.22 * (n - 0.0))[..., None] * 0.9
    return c, 0.4 + 0.25 * w + 0.35 * (n - 0.5), 0.90 - 0.1 * n, 0.003


def iron():
    n, m = noise(1.0, 201, 8), noise(1.7, 202, 2)
    c = flat("#3a3b3e") * (0.6 + 0.6 * n)[..., None]
    c = mix(c, flat("#5a3a26") * (0.5 + 0.9 * n)[..., None], ss(0.62, 0.78, m) * 0.7)
    return c, 0.5 + 0.35 * (n - 0.5), 0.48 + 0.35 * ss(0.5, 0.8, m), 0.004


def varnish():
    g = noise(1.15, 211, 2, 500, 1.0, 0.055)
    r = 0.5 + 0.5 * np.sin((g * 30 + noise(2.2, 212, 1, 8) * 10) * 2.0)
    c = mix(flat("#8c8c8c"), flat("#dedede"), np.clip(0.55 * r + 0.8 * (g - 0.3), 0, 1))
    pore = ss(0.72, 0.82, noise(0.6, 213, 20, 500, 1.0, 0.04))
    return mix(c, c * 0.6, pore), 0.6 + 0.10 * (g - 0.5) - 0.12 * pore, 0.34 + 0.22 * g, 0.002


def ivy():
    f1, e, r = cells(520, 221, 1.0)
    f2, e2, r2 = cells(420, 222, 1.0)
    n = noise(1.5, 223, 4)
    lf = ss(0.0, 0.010, e)
    h = lf * (0.35 + 0.6 * r) * (1 - f1 * 12).clip(0, 1) + 0.1 * n
    c = mix(flat("#1b2614"), flat("#4e6430"), r) * (0.45 + 0.9 * n)[..., None]
    c = mix(c, flat("#7a3a24"), ss(0.86, 0.96, r2) * 0.6)
    vein = ss(0.0016, 0.0, np.abs(e2 - 0.004)) * 0.3
    c = mix(flat("#0c1009"), mix(c, flat("#8a9a5a"), vein), np.clip(lf * 1.2 - 0.2 * (f1 / 0.03), 0, 1))
    return c, h, 0.62 + 0.25 * n, 0.060


def porcelain():
    n = noise(1.9, 231, 1, 60)
    cr = ss(0.004, 0.0, np.abs(noise(1.6, 232, 4, 200) - 0.5)) * 0.25
    c = flat("#e9e6dd") * (0.92 + 0.10 * n)[..., None]
    return mix(c, flat("#9a917c"), cr), 0.6 + 0.02 * n, 0.10 + 0.12 * n, 0.001


def books():
    """A shelf of spines: two rows in the tile."""
    r = np.random.default_rng(5)
    c, h, ro = flat("#120d0a"), np.zeros((N, N)), np.full((N, N), 0.8)
    pal = ["#5a2420", "#2c3a2a", "#23303f", "#6a5326", "#3d2a1c", "#4c2b3a", "#7a6a4c", "#1f2023", "#5d3318"]
    for row in range(3):
        y0 = row / 3
        x = 0.0
        while x < 0.995:
            w = min(r.uniform(0.018, 0.044), 1 - x)
            tall = r.uniform(0.72, 0.95)
            x0, x1 = int(x * N), int((x + w) * N) - 1
            ya, yb = int((y0 + (1 - tall) / 3) * N), int((y0 + 0.330) * N)
            if x1 - x0 > 5:
                u = np.linspace(-1, 1, x1 - x0)[None, :]
                bc = rgb(pal[r.integers(len(pal))]) * r.uniform(0.7, 1.25)
                sh = 1 - 0.55 * np.abs(u) ** 3
                c[ya:yb, x0:x1] = bc * sh[..., None]
                h[ya:yb, x0:x1] = 0.4 + 0.5 * np.sqrt(np.clip(1 - u * u, 0, 1))
                ro[ya:yb, x0:x1] = 0.55
                gold = rgb("#b8923f")
                for g in r.choice([0.08, 0.12, 0.3, 0.36, 0.78, 0.86, 0.92], 4, replace=False):
                    a = int(ya + g * (yb - ya))
                    c[a:a + 3, x0:x1] = gold * sh[..., None]
                if r.random() > 0.4:
                    a = int(ya + 0.17 * (yb - ya))
                    c[a:a + int(0.09 * (yb - ya)), x0 + 3:x1 - 3] = rgb("#171210")
                    c[a + 5:a + 8, x0 + 6:x1 - 6] = gold
                    c[a + 13:a + 15, x0 + 7:x1 - 7] = gold
            x += w
    n = noise(1.0, 241, 6)
    return c * (0.72 + 0.5 * n)[..., None], h, ro, 0.030


def sack():
    w = 0.5 + 0.25 * np.sign(np.sin(X * 90 * np.pi)) * np.abs(np.sin(X * 90 * np.pi)) ** 0.5 + 0.25 * np.sign(np.sin(Y * 90 * np.pi)) * np.abs(np.sin(Y * 90 * np.pi)) ** 0.5
    n = noise(1.6, 251, 2)
    return flat("#8d7750") * (0.45 + 0.5 * w + 0.35 * (n - 0.3))[..., None], 0.3 + 0.4 * w + 0.4 * (n - 0.5), 0.95 + 0 * X, 0.010


def leaves():
    """Hanging tobacco leaves / heaps of autumn leaves."""
    f1, e, r = cells(230, 261, 1.0)
    n = noise(1.3, 262, 4, 400, 1.0, 0.3)
    c = mix(flat("#5a3b1c"), flat("#8a6630"), r) * (0.45 + 0.85 * n)[..., None]
    lf = ss(0.0, 0.012, e)
    c = mix(flat("#1c120a"), c, lf)
    return c, lf * (0.3 + 0.6 * r) + 0.25 * (n - 0.5), 0.75 + 0.2 * n, 0.050


def gravel():
    f1, e, r = cells(1500, 271, 1.0)
    n = noise(1.6, 272, 2)
    top = ss(0.002, 0.010, e)
    c = mix(flat("#7a766d"), flat("#57564f"), r) * (0.6 + 0.6 * n)[..., None]
    c = mix(flat("#2f2a22"), c, top)
    return c, top * (0.4 + 0.5 * r) + 0.2 * (n - 0.5), 0.92 + 0 * X, 0.030


LIB = "D:/dev/3d/quaternius/fantasypropsmegakit/Exports/glTF/"


def limewash():
    """Plaster that somebody still whitens now and then: soft clouds of smoke, hair cracks, an old water mark, no holes. Walls and
    ceilings share it, so nothing in it runs one way."""
    n, m, f = noise(2.0, 71, 1, 60), noise(1.0, 72, 10), noise(0.6, 73, 60)
    c = flat("#cfc6b1") * (0.82 + 0.16 * n + 0.08 * m + 0.04 * f)[..., None]
    c = mix(c, c * rgb("#a8987a") * 1.22, np.clip(damp(75, 0.66), 0, 1) * 0.40)
    c = mix(c, c * rgb("#93897a") * 1.2, ss(0.50, 0.85, noise(2.3, 78, 1, 10)) * 0.40)
    crack = ss(0.0030, 0.0, np.abs(noise(1.9, 76, 2, 80) - 0.5)) * ss(0.52, 0.66, noise(2.0, 77, 1, 30))
    c = mix(c, c * 0.62, crack * 0.8)
    return c, 0.70 + 0.12 * (n - 0.5) + 0.08 * (m - 0.5) + 0.03 * (f - 0.5) - 0.12 * crack, 0.90, 0.007


def paint():
    """A wall somebody has painted in one colour: only the faint drag of the brush and the grain of the plaster under it."""
    f, g = noise(0.6, 81, 60), noise(1.2, 82, 8)
    c = flat("#cbc6ba") * (0.985 + 0.02 * f + 0.01 * g)[..., None]
    return c, 0.5 + 0.30 * (f - 0.5) + 0.25 * (g - 0.5), 0.84, 0.0016


def paintings():
    """The canvases in the gilt frames: cuts from the owner's own paintings of Turned 2D (games/turned/art), so the pictures
    on Vellmoor's walls show places she will walk to. A sheet of 1024: five wide ones (512 x 341), two portraits (256 x 341)."""
    art = os.path.join(ROOT, "games", "turned", "art")
    har, road = (Image.open(os.path.join(art, "rooms", n + ".webp")).convert("RGB") for n in ("harbor", "night_road"))
    hall = Image.open(os.path.join(ROOT, "reference", "art", "turned", "gen", "SC-05.jpg")).convert("RGB")
    cuts = [(har, (1310, 90, 2110, 623), 0, 0, 512, 1.0), (har, (2400, 90, 2870, 403), 512, 0, 512, 1.0), (road, (3130, 250, 3930, 783), 0, 341, 512, 1.15),
            (road, (4010, 250, 4760, 750), 512, 341, 512, 1.15), (road, (5480, 230, 6140, 670), 0, 682, 512, 1.15),
            (hall, (1064, 221, 1162, 341), 512, 682, 256, 3.4), (hall, (1112, 240, 1166, 312), 768, 682, 256, 3.4)]
    im = np.zeros((N, N, 3))
    for src, box, x, y, w, k in cuts:
        c = np.asarray(src.crop(box).resize((w, 342), Image.LANCZOS), "f8")[:N - y] / 255
        yy, xx = np.mgrid[0:c.shape[0], 0:w]
        edge = 1 - 0.45 * ss(0.62, 1.05, np.hypot(xx / w - 0.5, yy / 342 - 0.5) * 1.5)
        im[y:y + c.shape[0], x:x + w] = np.clip(c * k, 0, 1) ** 0.86 * edge[..., None]
    im = im * rgb("#fff0cf") * 1.12                                      # the varnish has gone yellow
    g = im.mean(2)
    weave = 0.5 + 0.25 * np.sin(X * N * 2.1) + 0.25 * np.sin(Y * N * 2.1)
    crack = ss(0.0030, 0.0, np.abs(noise(1.6, 96, 6, 200) - 0.5)) * ss(0.45, 0.62, noise(2.0, 97, 3, 30))
    im = im * (1 - 0.35 * crack)[..., None]
    return im, blur(g, 1.2) * 0.6 + 0.10 * weave + 0.15 * noise(1.2, 98, 40, 400) - 0.10 * crack, 0.42, 0.004


def trim(name):
    """Quaternius' trim sheets (Fantasy Props MegaKit, CC0) for the props of tools/turned2_props.py."""
    def go():
        g = lambda k: np.asarray(Image.open(LIB + "T_Trim_%s_%s.png" % (name, k)).convert("RGB").resize((N, N), Image.LANCZOS), "f8") / 255
        return "ready", g("BaseColor"), g("Normal"), g("ORM")
    return go


LAYERS = [
    ("cobble", cobble), ("flagstone", flagstone), ("brick_red", lambda: brick("#74463b", "#875848", "#4b3532", "#93694f", "#968b7a", 21)),
    ("brick_brown", lambda: brick("#76624c", "#8a7458", "#4d4038", "#7a5642", "#8b8171", 31)), ("ashlar", ashlar), ("rubble", rubble), ("plaster", plaster),
    ("floor", lambda: planks("#3a2415", "#6b4527", 71, 12, 0.35, rough=0.46, relief=0.004)),
    ("deck", lambda: planks("#4b443b", "#7a7062", 81, 9, 0.8, rough=0.85, relief=0.014)),
    ("paintwood", paintwood), ("slate", slate), ("damask", damask), ("checker", checker), ("flowerpaper", flowerpaper),
    ("rug_red", lambda: rug("#6d1f1c", "#1d2340", "#8f5a24", "#c9ae7c", 141)), ("rug_green", lambda: rug("#20382f", "#4a1c1c", "#7d6a35", "#b9a97e", 151)),
    ("dirt", dirt), ("grass", grass), ("bark", bark), ("cloth", cloth), ("iron", iron), ("varnish", varnish), ("ivy", ivy),
    ("porcelain", porcelain), ("books", books), ("sack", sack), ("leaves", leaves), ("gravel", gravel),
    ("trim_furniture", trim("Furniture")), ("trim_metal", trim("Metal")), ("trim_props", trim("Props")), ("trim_cloth", trim("Cloth")),
    ("limewash", limewash), ("paintings", paintings), ("paint", paint),
]
METRES = {"cobble": 2.0, "flagstone": 2.4, "brick_red": 2.0, "brick_brown": 2.0, "ashlar": 3.0, "rubble": 2.6, "plaster": 3.0, "floor": 2.0, "deck": 2.0, "paintwood": 1.0,
          "slate": 2.6, "damask": 1.6, "checker": 1.8, "flowerpaper": 1.4, "rug_red": 1.0, "rug_green": 1.0, "dirt": 3.0, "grass": 2.6, "bark": 1.6, "cloth": 0.5, "iron": 0.7,
          "varnish": 1.2, "ivy": 1.6, "porcelain": 1.0, "books": 1.0, "sack": 0.6, "leaves": 1.4, "gravel": 2.0, "limewash": 3.0, "paintings": 1.0, "paint": 1.6}


def bake(name, fn):
    got = fn()
    if got[0] is not None and isinstance(got[0], str):
        c, nm, orm = got[1:]
        return [webp(np.dstack([c, np.full((N, N), 0.5)]), 86), webp(np.dstack([nm[..., 0], nm[..., 1], orm[..., 1], orm[..., 0]]), 90)]
    c, h, r, depth = got
    h = np.clip(h, -0.2, 1.3)
    lo, hi = np.percentile(h, 0.2), np.percentile(h, 99.8)
    hn = np.clip((h - lo) / max(hi - lo, 1e-6), 0, 1)
    s = depth * (hi - lo) / METRES[name] * N
    gx = (np.roll(hn, -1, 1) - np.roll(hn, 1, 1)) * 0.5 * s
    gy = (np.roll(hn, -1, 0) - np.roll(hn, 1, 0)) * 0.5 * s
    ln = np.sqrt(gx * gx + gy * gy + 1)
    nx, ny = -gx / ln, gy / ln                                     # OpenGL style, y up
    real = np.clip(depth * (hi - lo) / 0.010, 0.05, 1)             # a crack of 1 cm is dark; the grain of paper is not
    ao = np.clip(1 - (2.4 * np.clip(blur(hn, 9) - hn, 0, 1) + 1.0 * np.clip(blur(hn, 28) - hn, 0, 1)) * real, 0.15, 1)
    A = np.dstack([np.clip(c, 0, 1), hn])
    B = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(np.broadcast_to(r, (N, N)), 0.03, 1), ao])
    return [webp(A, 84), webp(B, 86)]


def webp(a, q):
    f = io.BytesIO()
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1"), "RGBA").save(f, "webp", quality=q, method=2, alpha_quality=75, exact=True)
    return f.getvalue()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("layers", nargs="*")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    os.makedirs(TMP, exist_ok=True)
    names = [n for n, _ in LAYERS]
    for n, fn in LAYERS:
        p = [os.path.join(TMP, "%s_%s.webp" % (n, k)) for k in "ab"]
        if (a.layers and n in a.layers) or not all(os.path.exists(q) and os.path.getsize(q) for q in p):
            for q, d in zip(p, bake(n, fn)):
                open(q, "wb").write(d)
            print(n, [os.path.getsize(q) // 1024 for q in p], "KB", flush=True)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    data = []
    for n in names:                                                  # the drafts are kept fine; the file that ships is packed tighter
        for k, q in (("a", 76), ("b", 70)):
            f = io.BytesIO()
            Image.open(os.path.join(TMP, "%s_%s.webp" % (n, k))).save(f, "webp", quality=q, method=4, alpha_quality=60, exact=True)
            data.append(f.getvalue())
    with open(OUT, "wb") as f:
        f.write(struct.pack("<I", len(data)))
        for d in data:
            f.write(struct.pack("<I", len(d)))
        for d in data:
            f.write(d)
    print(len(names), "layers,", os.path.getsize(OUT) // 1024, "KB")
    if a.sheet:
        S = 190
        im = Image.new("RGB", (S * 10, S * 3 * 2))
        for i, n in enumerate(names):
            for k, q in enumerate("ab"):
                t = Image.open(os.path.join(TMP, "%s_%s.webp" % (n, q))).convert("RGB").resize((S - 4, S - 4))
                im.paste(t, (S * (i % 10), S * (i // 10 + 3 * k)))
        im.save(a.sheet, quality=88)


if __name__ == "__main__":
    sys.exit(main())
