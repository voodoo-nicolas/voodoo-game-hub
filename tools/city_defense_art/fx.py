"""City Defense RELOADED's effect pictures, made from noise (no outside art):
boom (25 frames), smoke (4 puffs), flame (16 frames), glow, ring, spark, streak, beam, clouds."""
import numpy as np
from PIL import Image
from scipy import ndimage as nd


def noise3(shape, cells, seed):
    """Smooth looping noise 0..1."""
    r = np.random.default_rng(seed)
    g = r.random(cells)
    co = np.meshgrid(*[np.arange(s) * c / s for s, c in zip(shape, cells)], indexing="ij")
    return nd.map_coordinates(g, co, order=2, mode="grid-wrap")


def fbm3(shape, cells, seed, octaves=4):
    t, a, tot = np.zeros(shape), 1.0, 0.0
    for o in range(octaves):
        t += a * noise3(shape, tuple(max(1, c * 2 ** o) for c in cells), seed + o)
        tot += a
        a *= 0.55
    t /= tot
    return (t - t.min()) / (t.max() - t.min())


def grid(n):
    v = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(v, v)
    return x, y, np.hypot(x, y)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rgba(rgb, a):
    return Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def grey(v, a):
    return rgba(np.dstack([v] * 3), a)


def boom(n=144, frames=25, seed=5):
    """A fireball: bright core that breaks up into lumps. White, so the game can colour it. Alpha = light."""
    x, y, d = grid(n)
    big = fbm3((frames, n, n), (3, 5, 5), seed, 4)
    ang = fbm3((frames, n, n), (2, 9, 9), seed + 20, 3)
    out = []
    for f in range(frames):
        t = f / (frames - 1)
        r = 0.3 + 0.62 * (1 - (1 - t) ** 3)
        edge = d / r + (big[f] - 0.5) * 1.1 + (ang[f] - 0.5) * 0.35
        body = 1 - smooth(0.62, 1.0, edge)
        hole = smooth(0.15 + 0.9 * (1 - t), 1.25 * (1 - t) + 0.35, 1.15 - ang[f] * 0.9 - (1 - d) * 0.25 * t)
        a = body * (1 - hole * smooth(0.25, 0.9, t)) * (1 - smooth(0.7, 1.0, t))
        core = np.clip(1.25 - edge * 0.75 - t * 0.55, 0, 1)
        v = 0.42 + 0.58 * core
        a *= 1 - smooth(0.86, 1.0, d)
        out.append(grey(v, a * (0.55 + 0.45 * core)))
    return out


def smoke(n=144, count=4, seed=60):
    x, y, d = grid(n)
    out = []
    for i in range(count):
        f = fbm3((n, n), (4, 4), seed + i * 9, 5)
        edge = d * 1.15 + (f - 0.5) * 0.9
        a = (1 - smooth(0.35, 0.95, edge)) * (1 - smooth(0.8, 1.0, d))
        h = nd.gaussian_filter(1 - edge, 6)
        gy, gx = np.gradient(h)
        lit = np.clip(0.72 + (gy * 0.8 + gx * 0.45) * n * 0.12, 0.42, 1.0)   # light from the upper left
        out.append(grey(lit, a * 0.9))
    return out


def flame(w=72, h=112, frames=16, seed=90):
    """Licking fire that loops. Coloured."""
    ys = (np.arange(h) + 0.5) / h                 # 0 = tip, 1 = foot
    xs = (np.arange(w) + 0.5) / w * 2 - 1
    X, Y = np.meshgrid(xs, ys)
    big = fbm3((h * 2, w), (6, 3), seed, 4)
    fine = fbm3((h * 2, w), (12, 6), seed + 7, 3)
    out = []
    for f in range(frames):
        roll = int(f * h * 2 / frames)
        n1 = np.roll(big, -roll, 0)[:h]
        n2 = np.roll(fine, -roll, 0)[:h]
        up = 1 - Y
        wid = 0.78 * np.sqrt(np.clip(Y, 0, 1)) * (1 - 0.35 * smooth(0.8, 1.0, Y)) + 0.02
        e = np.abs(X + (n1 - 0.5) * 1.0 * up) / wid + (n2 - 0.5) * 0.9 * (0.4 + up) + up * 0.45
        a = 1 - smooth(0.7, 1.05, e)
        heat = np.clip(1.25 - e - up * 0.25, 0, 1)
        r = np.ones_like(heat)
        g = np.clip(0.22 + heat * 1.05, 0, 1)
        b = np.clip((heat - 0.55) * 1.7, 0, 1)
        a *= smooth(0.0, 0.18, Y) * smooth(0.0, 0.08, 1 - Y) * (1 - smooth(0.9, 1.0, np.abs(X)))
        out.append(rgba(np.dstack([r, g, b]), a))
    return out


def singles():
    x, y, d = grid(128)
    g = np.clip(1 - d, 0, 1)
    glow = grey(np.ones_like(d), g ** 2.2)
    ring = grey(np.ones_like(d), np.exp(-((d - 0.82) / 0.055) ** 2) + 0.22 * smooth(0.35, 0.82, d) * (d < 0.82))
    star = np.clip(np.exp(-np.abs(x) * 26) * (1 - np.abs(y)) ** 2 + np.exp(-np.abs(y) * 26) * (1 - np.abs(x)) ** 2 + 0.9 * g ** 6, 0, 1)
    spark = grey(np.ones_like(d), star)
    w, h = 128, 32
    X, Y = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h * 2 - 1)
    streak = grey(np.ones_like(X), np.clip(1 - np.abs(Y), 0, 1) ** 1.6 * X ** 1.5 * (1 - smooth(0.93, 1.0, X)))   # tail left, head right
    X, Y = np.meshgrid((np.arange(64) + .5) / 64 * 2 - 1, (np.arange(256) + .5) / 256)
    beam = grey(np.ones_like(X), np.clip(1 - np.abs(X) / (0.12 + 0.86 * (1 - Y)), 0, 1) ** 1.3 * Y ** 1.4)          # foot at the bottom
    disc = grey(np.ones_like(d), 1 - smooth(0.93, 0.99, d))
    X, Y = np.meshgrid((np.arange(128) + .5) / 128 * 2 - 1, (np.arange(24) + .5) / 24 * 2 - 1)
    rr = np.hypot(X, Y)
    rotor = grey(np.ones_like(rr) * 0.9, (1 - smooth(0.9, 1.0, rr)) * (0.28 + 0.4 * smooth(0.55, 0.95, rr)))
    return {"glow": glow, "ring": ring, "spark": spark, "streak": streak, "beam": beam, "disc": disc, "rotor": rotor}


def clouds(seed=140):
    """Six lit cloud banks, white with a shaded belly."""
    out = []
    for i in range(6):
        w, h = 500, 200
        f = fbm3((h, w), (4, 9), seed + i * 11, 6)
        X, Y = np.meshgrid((np.arange(w) + .5) / w * 2 - 1, (np.arange(h) + .5) / h * 2 - 1)
        r = np.random.default_rng(seed + i)
        shape = np.zeros((h, w))
        for _ in range(9):                         # heaps on a flat base
            cx, s = r.uniform(-0.62, 0.62), r.uniform(0.16, 0.34)
            cy = 0.42 - s * r.uniform(0.6, 1.9) * (1 - abs(cx))
            shape = np.maximum(shape, 1 - np.hypot((X - cx) / s, (Y - cy) / (s * 1.7)) * 0.8)
        e = shape + (f - 0.5) * 0.85
        a = smooth(0.12, 0.62, e) * (1 - smooth(0.4, 0.75, Y + (f - 0.5) * 0.3)) * (1 - smooth(0.82, 1.0, np.abs(X))) * smooth(-1.0, -0.8, Y)
        hgt = nd.gaussian_filter(e, 3)
        gy, gx = np.gradient(hgt)
        v = np.clip(0.80 + (gy * 0.9 + gx * 0.4) * 11 - 0.22 * smooth(-0.3, 0.6, Y), 0.45, 1.0)
        out.append(grey(v, a * 0.92))
    return out
