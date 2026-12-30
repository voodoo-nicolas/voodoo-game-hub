"""Wave Kings' water picture, painted by code (numpy, no source pictures). Writes games/wave_kings/art/:
  water.webp   R, G = which way the ripples lean (x, z), B = foam lace   (wave_kings_sea.gd)
ground.webp, trail.webp, leaves.webp and clouds.webp are copies of Throttle's (tools/throttle_art.py, throttle_leaves.py).

    python tools/wave_kings_art.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "games/wave_kings/art"
N = 256


def noise(lo, hi, seed, power=0.8, lean=None):
    """Tiling noise with features between N/hi and N/lo pixels; `lean` = ripples run mostly across this direction."""
    f = np.fft.fftfreq(N) * N
    kx, ky = np.meshgrid(f, f)
    k = np.hypot(kx, ky)
    w = ((k >= lo) & (k <= hi)) / np.maximum(k, 1) ** power
    if lean is not None:
        a = np.arctan2(ky, kx) - lean
        w = w * (0.25 + np.abs(np.cos(a)) ** 3)
    x = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((N, N))) * w).real
    return x / np.abs(x).max()


def lace(cells, seed):
    """The net of foam a boat leaves: bright where two bubbles meet. Tiling."""
    r = np.random.default_rng(seed)
    g = (np.arange(N) + 0.5) / N
    x, y = np.meshgrid(g, g)
    x = x + 0.018 * noise(2, 9, seed + 1)
    y = y + 0.018 * noise(2, 9, seed + 2)
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    for cy in range(cells):
        for cx in range(cells):
            px, py = (cx + r.uniform(0.1, 0.9)) / cells, (cy + r.uniform(0.1, 0.9)) / cells
            dx = np.abs(x - px) % 1.0
            dy = np.abs(y - py) % 1.0
            d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
            d2 = np.where(d < d1, d1, np.minimum(d2, d))
            d1 = np.minimum(d1, d)
    return np.clip(1.0 - (d2 - d1) * cells / 0.55, 0, 1)


def main():
    h = 1.0 * noise(3, 9, 5, 1.0, 0.6) + 0.42 * noise(8, 20, 6, 1.0, 1.1) + 0.10 * noise(18, 36, 7)
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    s = np.percentile(np.hypot(gx, gy), 97)
    foam = np.clip(0.75 * lace(9, 3) ** 1.6 + 0.45 * lace(17, 4) ** 2 + 0.25 * noise(4, 20, 9), 0, 1)
    rgb = np.dstack([0.5 + 0.5 * np.clip(gx / s, -1, 1), 0.5 + 0.5 * np.clip(gy / s, -1, 1), foam])
    Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), "RGB").save(OUT / "water.webp", lossless=True)
    print("water.webp", (OUT / "water.webp").stat().st_size)


if __name__ == "__main__":
    main()
