"""City Defense RELOADED's effect pictures, made from noise (no outside art):
fire and boom (25 frames, coloured / grey), smoke (4 puffs), flame (16 frames), glow, ring, spark, streak, beam, clouds."""
from functools import lru_cache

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


@lru_cache(4)
def field3(shape, cells, seed, octaves=4):
    """A block of soft noise 0..1 to read from at any place (see at())."""
    f = fbm3(shape, cells, seed, octaves)
    lo, hi = np.percentile(f, (1, 99))
    return np.clip((f - lo) / (hi - lo), 0, 1).astype(np.float32)


def at(f, z, y, x):
    """The noise block at places given in blocks (it repeats)."""
    co = [(c * n) % n for c, n in zip((z, y, x), f.shape)]
    return nd.map_coordinates(f, np.broadcast_arrays(*co), order=1, mode="grid-wrap")


HEAT = np.array([[0, 0, 0], [0.30, 0.03, 0.0], [1.1, 0.20, 0.01], [1.7, 0.60, 0.04], [2.3, 1.35, 0.25], [2.8, 2.3, 1.1]])


def through(dens, light, glow, thick):
    """Looks through a block (z = towards the back): colour, how solid. `glow` adds its own light."""
    dz = thick / dens.shape[0]
    pas = np.exp(-dens * dz)
    front = np.concatenate([np.ones((1,) + dens.shape[1:]), np.cumprod(pas, 0)[:-1]])
    w = front * (1 - pas)
    a = w.sum(0)
    rgb = [(w * (light + (0 if glow is None else glow[c]))).sum(0) / np.maximum(a, 1e-3) for c in range(3)]
    return np.dstack(rgb), a


def boom(n=192, frames=25, seed=5, plain=False, only=None):
    """A fireball seen through its whole depth: white-hot heart, orange billows, then dark smoke lit from above.
    plain = in greys, so the game can colour it (the player's own bursts)."""
    v = ((np.arange(n) + 0.5) / n * 2 - 1).astype(np.float32)
    zz = ((np.arange(44) + 0.5) / 44 * 2 - 1).astype(np.float32)
    Z, Y, X = np.meshgrid(zz, v, v, indexing="ij")
    D = np.sqrt(X * X + Y * Y + Z * Z)
    f = field3((96, 96, 96), (4, 4, 4), seed, 4)
    out = []
    for i in range(frames) if only is None else only:
        t = i / (frames - 1)
        r = 0.30 + 0.50 * (1 - (1 - t) ** 2.8)
        q = 0.44 / r
        n1 = at(f, Z * q + 0.13, Y * q + 0.4 + t * 0.16, X * q + 0.7)
        bil = 1 - np.abs(2 * n1 - 1)                      # round heaps
        lump = at(f, Z * 0.2 + 0.5, Y * 0.2 + 0.1, X * 0.2 + 0.3) - 0.5     # no two sides alike
        e = 1.0 - D / r + lump * 1.1 + (bil - 0.55) * 0.95 - 0.55 * smooth(0.45, 1.0, t) * (1.2 - n1)
        dens = smooth(0.0, 0.32, e)
        temp = np.clip(1.28 - 0.62 * D / r + (n1 - 0.5) * 0.9 - 1.35 * t ** 1.05, 0, 1)
        k = temp * (len(HEAT) - 1)
        glow = [np.interp(k, np.arange(len(HEAT)), HEAT[:, c]) for c in range(3)]
        shade = np.exp(-np.cumsum(dens, 1) * (2 / n) * 5.0)            # daylight from above
        rgb, a = through(dens * 13.0, 0.10 + 0.30 * shade, glow, 2.0)
        a = a * (1 - smooth(0.62, 1.0, t)) * (1 - smooth(0.84, 1.0, np.hypot(*np.meshgrid(v, v))))
        rgb = 1 - np.exp(-1.7 * rgb)
        if plain:
            l = np.clip(rgb @ np.array([0.45, 0.4, 0.15]) * 1.12, 0, 1)
            rgb = np.dstack([0.25 + 0.75 * l] * 3)
        out.append(rgba(rgb, a))
    return out


def smoke(n=144, count=4, seed=60):
    v = ((np.arange(n) + 0.5) / n * 2 - 1).astype(np.float32)
    zz = ((np.arange(40) + 0.5) / 40 * 2 - 1).astype(np.float32)
    Z, Y, X = np.meshgrid(zz, v, v, indexing="ij")
    D = np.sqrt(X * X + Y * Y + Z * Z)
    out = []
    for i in range(count):
        f = field3((72, 72, 72), (3, 3, 3), seed + i * 9, 4)
        bil = 1 - np.abs(2 * at(f, Z * 0.55 + 0.2, Y * 0.55 + 0.3, X * 0.55 + 0.6) - 1)
        dens = smooth(0.0, 0.5, 0.72 - D + (bil - 0.5) * 0.95)
        shade = np.exp(-np.cumsum(dens, 1) * (2 / n) * 3.0)
        rgb, a = through(dens * 4.5, 0.42 + 0.62 * shade, None, 2.0)
        out.append(rgba(np.clip(rgb, 0, 1), a * 0.92 * (1 - smooth(0.8, 1.0, np.hypot(*np.meshgrid(v, v))))))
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


def sail():
    """One windmill sail, foot at the top, 16 x 78 game units: a pole, cloth and its laths."""
    from PIL import ImageDraw
    q = 12                                        # drawn large, then shrunk: soft edges
    im = Image.new("RGBA", (20 * q, 80 * q), (74, 52, 38, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([6 * q, 15 * q, 18 * q, 77 * q], fill=(222, 204, 172, 240))
    d.rectangle([6 * q, 15 * q, 9 * q, 77 * q], fill=(196, 172, 138, 240))
    for j in range(6):
        d.rectangle([5 * q, int((15 + j * 12.2) * q), 18.6 * q, int((16.3 + j * 12.2) * q)], fill=(98, 68, 48, 255))
    d.rectangle([int(17.2 * q), 15 * q, int(18.6 * q), int(77.3 * q)], fill=(98, 68, 48, 255))
    d.rectangle([int(3.4 * q), q, int(6.2 * q), 79 * q], fill=(70, 48, 35, 255))
    return im.resize((40, 160), Image.LANCZOS)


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
    return {"sail": sail(), "glow": glow, "ring": ring, "spark": spark, "streak": streak, "beam": beam, "disc": disc, "rotor": rotor}


def clouds(seed=140, only=None):
    """Six heaped cloud banks, looked through like the fireballs: grey = how much light reaches it (the game's
    cloud shader turns that into the lit and the shaded colour of the mission)."""
    w, h = 500, 200
    out = []
    X1 = ((np.arange(w) + .5) / w * 2 - 1).astype(np.float32) * 2.5       # one unit = 100 dots
    Y1 = ((np.arange(h) + .5) / h * 2 - 1).astype(np.float32)
    Z1 = ((np.arange(36) + .5) / 36 * 2 - 1).astype(np.float32)
    Z, Y, X = np.meshgrid(Z1, Y1, X1, indexing="ij")
    for i in range(6) if only is None else only:
        r = np.random.default_rng(seed + i)
        f = field3((80, 80, 80), (4, 4, 4), seed + i * 11, 5)
        shape = np.full(X.shape, -9.0, np.float32)
        for j in range(11):                         # heaps on a flat base
            cx = r.uniform(-1.65, 1.65)
            s = r.uniform(0.34, 0.68) * (1.12 - 0.4 * abs(cx) / 1.65)
            cy, cz = 0.42 - s * r.uniform(0.35, 0.9), r.uniform(-0.3, 0.3)
            shape = np.maximum(shape, 1 - np.sqrt((X - cx) ** 2 * 0.72 + (Y - cy) ** 2 + (Z - cz) ** 2) / s)
        n1 = at(f, Z * 0.42, Y * 0.42, X * 0.42)
        n2 = at(f, Z * 1.5 + 0.3, Y * 1.5, X * 1.5)
        e = shape + (1 - np.abs(2 * n1 - 1) - 0.55) * 0.75 + (n2 - 0.5) * 0.26
        e -= smooth(0.22, 0.86, Y + (n1 - 0.5) * 0.5 + (n2 - 0.5) * 0.12) * 1.5 + smooth(2.05, 2.45, np.abs(X)) * 1.5
        dens = smooth(0.0, 0.45, e)
        shade = np.exp(-np.cumsum(dens, 1) * (2 / h) * 2.7)
        side = np.exp(-np.cumsum(dens, 2) * (5 / w) * 1.6)
        rgb, a = through(dens * 7.0, 0.10 + 0.72 * shade + 0.24 * side, None, 2.0)
        edge = (1 - smooth(0.9, 1.0, np.abs(np.linspace(-1, 1, w))))[None] * (1 - smooth(0.88, 1.0, np.abs(np.linspace(-1, 1, h))))[:, None]
        out.append(grey(np.clip(rgb[..., 0], 0, 1), a * edge))
    return out


def _part(job):
    kind, i = job
    if kind == "fire":
        return boom(only=[i])[0]
    if kind == "boom":
        return boom(n=144, seed=31, plain=True, only=[i])[0]
    return clouds(only=[i])[0]


def heavy() -> dict:
    """The pictures that take long (fire, boom, clouds), on three processor cores."""
    from concurrent.futures import ProcessPoolExecutor
    import hashlib
    import pickle
    from pathlib import Path
    text = Path(__file__).read_text(encoding="utf-8")
    now = hashlib.md5((text[:text.index("def flame(")] + text[text.index("def clouds("):text.index("def _part(")]).encode()).hexdigest()
    keep = Path("D:/code/worktrees/_cd_art/heavy.pkl")       # made again only when their recipe changed
    if keep.exists():
        old = pickle.loads(keep.read_bytes())
        if old["key"] == now:
            return old["out"]
    jobs = [("fire", i) for i in range(25)] + [("boom", i) for i in range(25)] + [("cloud", i) for i in range(6)]
    out = {"fire": [], "boom": [], "cloud": []}
    with ProcessPoolExecutor(3) as ex:
        for (kind, _), im in zip(jobs, ex.map(_part, jobs)):
            out[kind].append(im)
    keep.write_bytes(pickle.dumps({"key": now, "out": out}))
    return out
