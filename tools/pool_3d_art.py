"""Draws the pictures of Pool's 3D table and pool hall (2026-12-30): everything here is made by this code,
no outside source. The digits on the balls are set in Russo One (OFL, games/checkers/title.ttf).

    python tools/pool_3d_art.py        # writes games/pool/tex/*

wood.jpg   polished rail wood, grain along v, tiles both ways
floor.jpg  floor boards along v, tiles both ways
cloth.jpg  the weave and fluff of the cloth, grey (multiplied in), tiles both ways
balls.png  the numbers 1-15, a 4 x 4 grid (cell = number), white on black
sign_*.png the neon sign's glass tube and its glow, white, shape in the alpha (letters: Lobster, OFL, games/pool/title.ttf)
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "pool" / "tex"
rng = np.random.default_rng(8)


def noise(n: int, fx: int, fy: int) -> np.ndarray:
    """Smooth noise 0..1, n x n, fx / fy cells across, seamless at the edges."""
    g = rng.random((fy, fx))
    ys, xs = np.arange(n) * fy / n, np.arange(n) * fx / n
    y0, x0 = ys.astype(int), xs.astype(int)
    ty, tx = ys - y0, xs - x0
    ty, tx = (ty * ty * (3 - 2 * ty))[:, None], (tx * tx * (3 - 2 * tx))[None, :]
    y1, x1 = (y0 + 1) % fy, (x0 + 1) % fx
    a, b = g[np.ix_(y0, x0)], g[np.ix_(y0, x1)]
    c, d = g[np.ix_(y1, x0)], g[np.ix_(y1, x1)]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def ramp(t: np.ndarray, stops: list) -> np.ndarray:
    t = np.clip(t, 0, 1)
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][k] for s in stops]) for k in range(3)], axis=-1)


def wood(n: int) -> np.ndarray:
    """0 (dark) .. 1 (light): long streaks with a wavy figure and fine pores."""
    x = np.arange(n)[None, :] / n
    bend = noise(n, 3, 2) * 0.10 + noise(n, 7, 4) * 0.03
    rings = 0.5 + 0.5 * np.sin((x + bend) * 2 * np.pi * 7)
    streak = noise(n, 64, 3) * 0.5 + noise(n, 170, 5) * 0.5
    pores = (noise(n, 256, 22) > 0.80) * noise(n, 200, 9)
    return np.clip(0.18 + rings * 0.34 + streak * 0.46 - pores * 0.22, 0, 1)


def save(name: str, a: np.ndarray, **kw) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(OUT / name, **kw)
    print(name, (OUT / name).stat().st_size // 1024, "KB")


RED = [(0, (44, 14, 8)), (0.45, (98, 34, 18)), (0.8, (142, 58, 30)), (1, (176, 82, 44))]
OAK = [(0, (38, 24, 15)), (0.5, (84, 55, 34)), (1, (128, 90, 58))]
save("wood.jpg", ramp(wood(512), RED), quality=88)

n = 512
floor = np.zeros((n, n, 3))
for i in range(4):
    a, b = i * n // 4, (i + 1) * n // 4
    w = wood(n)[:, a:b] * 0.75 + 0.05 + rng.random() * 0.22
    joint = int(rng.random() * n)           # where this board ends and the next begins
    w[max(0, joint - 2):joint + 2, :] *= 0.25
    w[:, :3] *= 0.3
    floor[:, a:b] = ramp(w, OAK)
save("floor.jpg", floor, quality=86)

n = 256
yy, xx = np.mgrid[0:n, 0:n]
thread = 0.5 + 0.25 * np.sin(xx * 2 * np.pi / 4) * np.sin(yy * 2 * np.pi / 4) + 0.12 * np.sin((xx + yy) * 2 * np.pi / 8)
fluff = noise(n, 128, 128) * 0.35 + noise(n, 40, 48) * 0.22 + noise(n, 9, 9) * 0.18
cl = thread * 0.45 + fluff
cl = 0.5 + (cl - cl.mean()) / cl.std() * 0.13
save("cloth.jpg", cl * 255, quality=84)

cell = 256
sheet = Image.new("L", (cell * 4, cell * 4), 0)
d = ImageDraw.Draw(sheet)
for k in range(1, 16):
    f = ImageFont.truetype(str(ROOT / "games/checkers/title.ttf"), 190 if k < 10 else 150)
    cx, cy = (k % 4 + 0.5) * cell, (k // 4 + 0.5) * cell
    d.text((cx, cy), str(k), font=f, fill=255, anchor="mm")
    if k in (6, 9):
        d.rounded_rectangle((cx - 46, cy + 80, cx + 46, cy + 94), 5, fill=255)
sheet.save(OUT / "balls.png", optimize=True)
print("balls.png", (OUT / "balls.png").stat().st_size // 1024, "KB")

# The owner's skull V, cut out of his two tables (games/pool/table_*.jpg): 320 x 320 table units round the middle spot.
for look in ("classic", "voodoo"):
    t = Image.open(ROOT / "games" / "pool" / f"table_{look}.jpg").convert("RGB")
    cx, cy = t.width // 2, t.height // 2
    t.crop((cx - 256, cy - 256, cx + 256, cy + 256)).save(OUT / f"logo_{look}.jpg", quality=92)
    print(f"logo_{look}.jpg", (OUT / f"logo_{look}.jpg").stat().st_size // 1024, "KB")

# The neon sign on the wall, one per language.
for lang, word in (("en", "Pool"), ("es", "Billar")):
    size = (640, 320)
    f = ImageFont.truetype(str(ROOT / "games/pool/title.ttf"), 190 if lang == "en" else 170)
    tube = Image.new("L", size, 0)
    ImageDraw.Draw(tube).text((320, 160), word, font=f, fill=255, anchor="mm")
    halo = np.zeros((size[1], size[0]))
    for blur, k in ((4, 0.55), (14, 0.65), (34, 0.75), (60, 0.6)):
        halo += np.asarray(tube.filter(ImageFilter.GaussianBlur(blur)), dtype=float) * k
    yy2, xx2 = np.mgrid[0:size[1], 0:size[0]]
    rim = np.clip(np.minimum.reduce([xx2, size[0] - 1 - xx2, yy2, size[1] - 1 - yy2]) / 40, 0, 1)   # gone before the picture ends
    for name, a in (("tube", np.asarray(tube)), ("glow", np.clip(halo * rim, 0, 255))):
        img = Image.new("RGBA", size, (255, 255, 255, 0))
        img.putalpha(Image.fromarray(a.astype("uint8")))
        img.save(OUT / f"sign_{name}_{lang}.png", optimize=True)

# Seen in 3D from far and near: mipmaps on; no switch to another format behind our back.
for f in sorted(OUT.glob("*.jpg")) + sorted(OUT.glob("*.png")):
    imp = f.with_name(f.name + ".import")
    if not imp.exists():
        imp.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=1\n'
                       'compress/lossy_quality=0.85\nmipmaps/generate=true\ndetect_3d/compress_to=0\n', encoding="utf-8")
