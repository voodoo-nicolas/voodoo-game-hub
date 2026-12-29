"""Red Mist (id red_mist): the surfaces of its buildings, painted in numpy (self-made, no source pictures).

    python tools/red_mist_art.py [layer ...] [--sheet out.jpg]

Uses the painters of Turned 3D and Last Shift 3D (tools/turned2_textures.py, tools/last_shift2_textures.py) and
three of its own. Each layer is a seamless 512 px tile: colour (its own shade already in it) + height in alpha.
All go into games/red_mist/art/walls.pak, which scripts/games/red_mist/red_mist_mesh.gd turns into one
Texture2DArray. The order of LAYERS is the layer number (LAYER in red_mist_mesh.gd): append only. Pale layers are
tinted by the colour of whatever is built of them.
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
import last_shift2_textures as L
import turned2_textures as T
from turned2_textures import N, X, Y, blocks, flat, mix, noise, ss

OUT = os.path.join(T.ROOT, "games", "red_mist", "art", "walls.pak")
TMP = os.path.join(tempfile.gettempdir(), "red_mist_layers")
PX = 512


def grey(v):
    return np.ones((N, N, 3)) * (v[..., None] if np.ndim(v) == 2 else v)


def logs():
    """A wall of round logs, dry cracks along them, moss in the joints."""
    k = 6
    v = (Y * k) % 1.0
    row = np.floor(Y * k)
    round_ = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1))
    g = noise(1.0, 301, 3, 400, 1.0, 0.06)
    n = noise(1.8, 302, 1, 40)
    tone = np.array([0.0, 0.10, -0.06, 0.05, -0.09, 0.03])[row.astype(int) % k]
    c = grey(np.clip(0.62 + tone + 0.34 * (g - 0.5) + 0.14 * (n - 0.5), 0, 1)) * T.rgb("#ffeedd")
    crack = ss(0.05, 0.0, np.abs(noise(1.1, 303, 3, 300, 1.0, 0.05) - 0.42)) * ss(0.4, 0.8, round_)
    c = mix(c, c * 0.45, crack * 0.7)
    c = c * (0.30 + 0.70 * ss(0.05, 0.75, round_))[..., None]
    return c, round_ - 0.12 * crack, 0.9 + 0 * X, 0.10


def thatch():
    g = noise(0.75, 311, 4, 500, 0.05, 1.0)
    g2 = noise(1.2, 312, 3, 200, 0.10, 1.0)
    v = (Y * 4 + 0.10 * (noise(1.2, 313, 4, 60) - 0.5)) % 1.0
    lay = ss(0.0, 0.16, v)
    c = grey(np.clip(0.60 + 0.60 * (g - 0.5) + 0.25 * (g2 - 0.5), 0.1, 1)) * T.rgb("#fff0cf") * (0.45 + 0.55 * lay)[..., None]
    return c, 0.5 * g + 0.5 * (1 - v), 1 + 0 * X, 0.05


def rooftile():
    """Barrel tiles in rows."""
    rows, cols = 6, 8
    v = (Y * rows) % 1.0
    row = np.floor(Y * rows)
    u = (X * cols) % 1.0
    col = np.floor(X * cols)
    r = np.random.default_rng(321).random((rows, cols))
    a = r[row.astype(int) % rows, col.astype(int) % cols]
    hump = np.sin(np.pi * u) ** 0.6
    n = noise(1.6, 322, 2, 80)
    c = grey(np.clip(0.72 + 0.26 * (a - 0.5) + 0.22 * (n - 0.5), 0, 1))
    lip = ss(0.0, 0.10, v)
    c = c * (0.34 + 0.66 * ss(0.12, 0.7, hump) * lip + 0.10 * (1 - v))[..., None]
    return c, 0.6 * hump + 0.4 * v, 0.85 + 0 * X, 0.07


def by(mod, name):
    return dict(mod.LAYERS)[name]


LAYERS = [("concrete", by(L, "concrete")), ("asphalt", by(L, "asphalt")), ("paving", by(L, "paving")), ("blockwall", by(L, "blockwall")),
          ("facade", by(L, "facade")), ("corrugated", by(L, "corrugated")), ("metal", by(L, "metal")), ("fabric", by(L, "fabric")),
          ("deck", by(T, "deck")), ("paintwood", by(T, "paintwood")), ("brick", by(T, "brick_red")), ("ashlar", by(T, "ashlar")),
          ("rubble", by(T, "rubble")), ("plaster", by(T, "plaster")), ("slate", by(T, "slate")), ("sack", by(T, "sack")),
          ("iron", by(T, "iron")), ("logs", logs), ("thatch", thatch), ("rooftile", rooftile)]
T.METRES = dict(T.METRES, **L.METRES, brick=2.0, logs=1.8, thatch=2.0, rooftile=2.0)


def one(i):
    name, fn = LAYERS[i]
    a, b = [np.asarray(Image.open(io.BytesIO(d)).convert("RGBA").resize((PX, PX), Image.LANCZOS)).astype("f4") for d in T.bake(name, fn)]
    ao = 0.45 + 0.55 * b[..., 3:4] / 255.0
    im = Image.fromarray(np.clip(np.dstack([a[..., :3] * ao, a[..., 3:4]]), 0, 255).astype("u1"), "RGBA")
    p = os.path.join(TMP, name + ".webp")
    im.save(p, "webp", quality=80, method=4, alpha_quality=70, exact=True)
    m = a[..., :3].mean((0, 1)) / 255
    return name, os.path.getsize(p) // 1024, [round(float(v), 2) for v in m]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("layers", nargs="*")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    os.makedirs(TMP, exist_ok=True)
    todo = [i for i, (n, _) in enumerate(LAYERS) if n in a.layers or not os.path.exists(os.path.join(TMP, n + ".webp"))]
    with Pool(3) as pool:
        for r in pool.imap_unordered(one, todo):
            print(*r, flush=True)
    data = [open(os.path.join(TMP, n + ".webp"), "rb").read() for n, _ in LAYERS]
    with open(OUT, "wb") as f:
        f.write(struct.pack("<I", len(data)))
        f.write(b"".join(struct.pack("<I", len(d)) for d in data))
        f.write(b"".join(data))
    print(len(LAYERS), "layers,", os.path.getsize(OUT) // 1024, "KB")
    if a.sheet:
        S = 230
        im = Image.new("RGB", (S * 7, S * 3))
        for i, (n, _) in enumerate(LAYERS):
            im.paste(Image.open(os.path.join(TMP, n + ".webp")).convert("RGB").resize((S - 4, S - 4)), (S * (i % 7), S * (i // 7)))
        im.save(a.sheet, quality=88)


if __name__ == "__main__":
    sys.exit(main())
