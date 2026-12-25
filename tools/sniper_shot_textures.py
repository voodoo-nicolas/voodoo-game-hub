"""Sniper Shot: the small surface pictures of the world, drawn from noise (no outside art).
   python tools/sniper_shot_textures.py  -> games/sniper_shot/models/world/*.webp"""
import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
OUT = Path(__file__).resolve().parent.parent / "games/sniper_shot/models/world"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(5)

def noise(n, octaves):
    """seamless value noise 0..1: sums of blurred random grids, wrapped"""
    out = np.zeros((n, n))
    amp = 1.0; tot = 0.0
    for o in octaves:
        g = rng.random((o, o))
        ix = np.arange(n) * o / n
        i0 = ix.astype(int); f = ix - i0; f = f * f * (3 - 2 * f); i1 = (i0 + 1) % o
        a = g[np.ix_(i0, i0)]; b = g[np.ix_(i0, i1)]; c = g[np.ix_(i1, i0)]; d = g[np.ix_(i1, i1)]
        out += amp * ((a * (1 - f) + b * f) * (1 - f)[:, None] + (c * (1 - f) + d * f) * f[:, None])
        tot += amp; amp *= 0.62
    return out / tot

def save(a, name, q=88):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).save(OUT / name, quality=q)

# ground: grey grain, tinted per arena (mid grey 0.8)
g = noise(256, [4, 9, 21, 47, 128])
save(np.repeat((0.62 + 0.5 * (g - 0.5) + 0.25 * noise(256, [128, 256]))[..., None], 3, 2), "ground.webp")
# brick: worn face with a soft dark edge (one brick = the whole picture, 2:1)
n = 128
b = 0.74 + 0.45 * (noise(n, [4, 8, 19, 64]) - 0.5)
y, x = np.mgrid[0:n, 0:n] / (n - 1)
edge = np.minimum(np.minimum(x, 1 - x) * 2.0, np.minimum(y, 1 - y)) * n / 9
b *= 0.62 + 0.38 * np.clip(edge, 0, 1)
save(np.repeat(b[..., None], 3, 2), "brick.webp")
# crate: planks, frame, a cross board, nails
im = Image.new("RGB", (256, 256), (150, 104, 60)); d = ImageDraw.Draw(im)
for i in range(6):
    c = 150 + (i * 37 % 28) - 14
    d.rectangle([0, i * 43, 256, i * 43 + 42], fill=(c, int(c * .69), int(c * .40)))
    d.line([0, i * 43, 256, i * 43], fill=(70, 44, 24), width=4)
d.line([20, 236, 236, 20], fill=(70, 44, 24), width=46); d.line([20, 236, 236, 20], fill=(172, 122, 72), width=36)
for r in ([0, 0, 256, 34], [0, 222, 256, 256], [0, 0, 34, 256], [222, 0, 256, 256]):
    d.rectangle(r, fill=(178, 126, 74), outline=(74, 46, 24), width=3)
for px in (17, 239):
    for py in (17, 239):
        d.ellipse([px - 5, py - 5, px + 5, py + 5], fill=(60, 58, 60))
a = np.asarray(im).astype(float) / 255
grain = noise(256, [8, 32, 128])[:, :, None]
save(a * (0.8 + 0.4 * grain), "crate.webp")
# barrel (wraps round): red tin, two ribs, a yellow band with a flame drop
im = Image.new("RGB", (512, 256), (196, 44, 30)); d = ImageDraw.Draw(im)
d.rectangle([0, 84, 512, 172], fill=(246, 194, 48))
for k in range(-2, 20):
    d.polygon([(k * 40, 98), (k * 40 + 18, 98), (k * 40 + 6, 84), (k * 40 - 12, 84)], fill=(34, 28, 26))
    d.polygon([(k * 40, 172), (k * 40 + 18, 172), (k * 40 + 6, 158), (k * 40 - 12, 158)], fill=(34, 28, 26))
for cx in (64, 192, 320, 448):
    d.polygon([(cx, 102), (cx + 15, 128), (cx + 12, 146), (cx, 154), (cx - 12, 146), (cx - 15, 128)], fill=(34, 28, 26))
    d.polygon([(cx + 1, 124), (cx + 7, 138), (cx, 149), (cx - 6, 138)], fill=(246, 194, 48))
for yy in (12, 70, 184, 244):
    d.rectangle([0, yy, 512, yy + 9], fill=(120, 24, 18)); d.rectangle([0, yy, 512, yy + 2], fill=(236, 110, 84))
a = np.asarray(im).astype(float) / 255
gr = np.hstack([noise(256, [6, 20, 64]), noise(256, [6, 20, 64])])[:, :, None]
save(a * (0.78 + 0.42 * gr), "barrel.webp")
# windows for the city: lit and dark panes
rng2 = np.random.default_rng(9)
w = np.zeros((256, 128, 3)); w[:] = (0.05, 0.05, 0.09)
for r in range(16):
    for c in range(8):
        lit = rng2.random()
        col = np.array([[1.0, .78, .42], [.45, .85, 1.0], [1.0, .42, .78]][rng2.integers(0, 3)]) * (0.35 + 0.65 * rng2.random()) if lit < .34 else np.array([.09, .10, .17])
        w[r * 16 + 4:r * 16 + 13, c * 16 + 3:c * 16 + 13] = col
save(w, "windows.webp")
print("world pictures:", sorted(p.name for p in OUT.iterdir()))
