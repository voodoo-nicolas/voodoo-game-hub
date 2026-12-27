"""Paints the old man's list (Turned 3D, zoom card CD-08): a folded page on the shop's counter. Self-made, no writing:
the game writes the words over it (turned2_card_view.gd).   python tools/turned2_list_card.py"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
OUT = Path(__file__).resolve().parent.parent / "games/turned2/art/cards/CD-08.webp"
rng = np.random.default_rng(1874)


def noise(scale: int, stretch=(1, 1)) -> np.ndarray:
    h, w = max(2, N // (scale * stretch[1]) + 2), max(2, N // (scale * stretch[0]) + 2)
    im = Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32) / 255.0


# the counter: dark varnished boards, lit from the upper left
grain = 0.55 * noise(6, (30, 1)) + 0.3 * noise(3, (60, 1)) + 0.15 * noise(90)
y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
boards = np.abs(((y * 3.1) % 1.0) - 0.5) > 0.494
wood = np.stack([(0.20 + 0.13 * grain), (0.115 + 0.075 * grain), (0.07 + 0.045 * grain)], -1)
wood[boards] *= 0.35
lamp = np.clip(1.35 - 1.15 * np.hypot(x - 0.34, y - 0.24), 0.12, 1.4)[..., None]
wood = wood * lamp * np.array([1.12, 1.0, 0.82])
base = Image.fromarray((np.clip(wood, 0, 1) * 255).astype(np.uint8))

# the page: unfolded once down and twice across, worn at the folds
pw, ph = 610, 800
gx, gy = np.meshgrid(np.linspace(0, 1, pw, dtype=np.float32), np.linspace(0, 1, ph, dtype=np.float32))


def fit(a: np.ndarray) -> np.ndarray:
    return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((pw, ph), Image.BICUBIC), dtype=np.float32) / 255.0


fibre, blot, fine = fit(noise(40)), fit(noise(170)), fit(noise(3))
val = 0.90 + 0.05 * (fibre - 0.5) + 0.12 * (blot - 0.5) + 0.05 * (fine - 0.5)
for at, down in ((0.5, True), (1 / 3, False), (2 / 3, False)):
    d = (gx if down else gy) - at
    val += 0.055 * np.exp(-((d + 0.006) / 0.006) ** 2) - 0.13 * np.exp(-((d - 0.003) / 0.004) ** 2)
    val += np.where(d > 0, -0.035, 0.018) * np.exp(-np.abs(d) / 0.10)
edge = np.minimum(np.minimum(gx, 1 - gx) * pw, np.minimum(gy, 1 - gy) * ph)
val -= 0.20 * np.exp(-edge / 16.0) * (0.5 + fibre)
paper = np.stack([val * 0.905, val * 0.825, val * 0.655], -1)
ring = np.hypot((gx - 0.83) * pw, (gy - 0.88) * ph)                  # where a cup stood
paper *= 1 - 0.13 * np.exp(-((ring - 74) / 4.0) ** 2)[..., None] * (0.5 + blot)[..., None]
sheet = Image.fromarray((np.clip(paper, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
mask = Image.new("L", (pw, ph), 0)
pts, dr = [], ImageDraw.Draw(mask)
for a, b, n in (((4, 4), (pw - 5, 4), 40), ((pw - 5, 4), (pw - 5, ph - 5), 52), ((pw - 5, ph - 5), (4, ph - 5), 40), ((4, ph - 5), (4, 4), 52)):
    for i in range(n):
        t = i / n
        pts.append((a[0] + (b[0] - a[0]) * t + rng.normal(0, 1.1), a[1] + (b[1] - a[1]) * t + rng.normal(0, 1.1)))
dr.polygon(pts, fill=255)
sheet.putalpha(mask.filter(ImageFilter.GaussianBlur(0.8)))
turned = sheet.rotate(3.0, Image.BICUBIC, expand=True)
at = ((N - turned.width) // 2, (N - turned.height) // 2)
shadow = Image.new("L", (N, N), 0)
shadow.paste(turned.getchannel("A"), (at[0] + 14, at[1] + 18))
shadow = shadow.filter(ImageFilter.GaussianBlur(15)).point(lambda v: int(v * 0.72))
base.paste(Image.new("RGB", (N, N), (6, 4, 3)), (0, 0), shadow)
base.paste(turned, at, turned)
light = Image.fromarray((np.clip(np.clip(1.16 - 0.62 * np.hypot(x - 0.36, y - 0.28), 0.3, 1.12) / 1.12, 0, 1) * 255).astype(np.uint8))
out = np.asarray(base, dtype=np.float32) * (np.asarray(light, dtype=np.float32) / 255.0)[..., None] * 1.10
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(OUT, "WEBP", quality=86, method=6)
print(OUT, OUT.stat().st_size // 1024, "KB")
