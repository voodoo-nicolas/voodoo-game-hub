"""Mini Racers' surface picture, painted by code (numpy, no source pictures): games/mini_racers/art/detail.webp
  R fine grain (dust, soil, cloth), G big soft blotches, B long wood grain along x. It tiles.

    python tools/mini_racers_art.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "games/mini_racers/art"
N = 256


def noise(lo, hi, seed, squeeze=1.0):
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N) * N
    fx, fy = np.meshgrid(f, f)
    k = np.hypot(fx * squeeze, fy)
    s = np.fft.fft2(r.standard_normal((N, N))) * ((k >= lo) & (k <= hi)) / np.maximum(k, 1)
    x = np.fft.ifft2(s).real
    a, b = np.percentile(x, [1, 99])
    return np.clip((x - a) / (b - a), 0, 1)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    grain = 0.6 * noise(24, 110, 1) + 0.4 * np.random.default_rng(2).random((N, N))
    lo, hi = np.percentile(grain, [2, 98])
    grain = np.clip((grain - lo) / (hi - lo), 0, 1)
    wood = 0.65 * noise(6, 90, 4, 14.0) + 0.35 * noise(2, 14, 5, 9.0)
    im = np.stack([grain, noise(1, 6, 3), wood], axis=2)
    Image.fromarray((im * 255).astype(np.uint8)).save(OUT / "detail.webp", quality=90, method=6)
    print((OUT / "detail.webp").stat().st_size, "bytes")


if __name__ == "__main__":
    main()
