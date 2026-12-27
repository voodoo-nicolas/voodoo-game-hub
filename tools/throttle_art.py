"""Throttle's detail pictures, painted by code (numpy, no source pictures). Writes games/throttle/art/:
  trail.webp   R clods and grit, G pebbles, B soft patches   (trail and terrain shaders, throttle_land.gd)
ground.webp and clouds.webp are the ones tools/road_rage_art.py paints for Road Rage (the same code, copied files).

    python tools/throttle_art.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "games/throttle/art"
rng = np.random.default_rng(12)
N = 512


def noise(lo, hi, seed):
    """Tiling noise with features between N/hi and N/lo pixels, 0..1."""
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f))
    s = np.fft.fft2(np.random.default_rng(seed).standard_normal((N, N))) * ((k >= lo) & (k <= hi)) / np.maximum(k, 1) ** 0.8
    x = np.fft.ifft2(s).real
    lo_, hi_ = np.percentile(x, [1, 99])
    return np.clip((x - lo_) / (hi_ - lo_), 0, 1)


def pebbles(cells):
    """Rounded stones, tightly packed: the distance to the nearest of jittered points, tiling."""
    pts = np.array([[(x + rng.uniform(0.15, 0.85)) / cells, (y + rng.uniform(0.15, 0.85)) / cells] for y in range(cells) for x in range(cells)])
    tone = rng.uniform(0.55, 1.0, len(pts))
    g = (np.arange(N) + 0.5) / N
    best = np.full((N, N), 9.0)
    second = np.full((N, N), 9.0)
    shade = np.zeros((N, N))
    for (px, py), t in zip(pts, tone):
        dx = np.abs(g - px)
        dy = np.abs(g - py)
        dx = np.minimum(dx, 1 - dx)
        dy = np.minimum(dy, 1 - dy)
        near = dx < 3 / cells
        ny = dy < 3 / cells
        ix = np.where(near)[0]
        iy = np.where(ny)[0]
        d = np.hypot(dx[ix][None, :], dy[iy][:, None])
        b = best[np.ix_(iy, ix)]
        s = second[np.ix_(iy, ix)]
        c = shade[np.ix_(iy, ix)]
        win = d < b
        second[np.ix_(iy, ix)] = np.where(win, b, np.minimum(s, d))
        best[np.ix_(iy, ix)] = np.where(win, d, b)
        shade[np.ix_(iy, ix)] = np.where(win, t, c)
    edge = np.clip((second - best) * cells / 0.5, 0, 1)
    return edge ** 0.6 * shade


def main():
    grit = 0.5 * noise(20, 90, 1) + 0.3 * noise(60, 230, 2) + 0.2 * rng.random((N, N))
    clods = pebbles(26)
    r = np.clip(0.62 * grit + 0.38 * clods, 0, 1)
    r = (r - r.min()) / (r.max() - r.min())
    g = pebbles(34)
    b = noise(2, 14, 3)
    img = Image.fromarray((np.dstack([r, g, b]) * 255).astype(np.uint8))
    img.save(OUT / "trail.webp", quality=88, method=6)
    print("trail.webp", (OUT / "trail.webp").stat().st_size)


if __name__ == "__main__":
    main()
