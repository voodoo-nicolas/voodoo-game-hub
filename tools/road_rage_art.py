"""Road Rage's detail pictures, painted by code (numpy, no source pictures). Writes games/road_rage/art/:
  tar.webp     R fine stones, G soft blotches, B cracks and patches  (road shader)
  ground.webp  R grass blades, G soft blotches, B sand ripples        (ground shader)
  clouds.webp  a day sky wrapped round the horizon (grey on black, added to the sky's colours)

    python tools/road_rage_art.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "games/road_rage/art"
rng = np.random.default_rng(77)
N = 256


def noise(n, lo, hi, seed=None):
    """Tiling noise with features between n/hi and n/lo pixels, 0..1."""
    r = np.random.default_rng(seed) if seed is not None else rng
    f = np.fft.fftfreq(n) * n
    k = np.hypot(*np.meshgrid(f, f))
    s = np.fft.fft2(r.standard_normal((n, n))) * ((k >= lo) & (k <= hi)) / np.maximum(k, 1)
    x = np.fft.ifft2(s).real
    return (x - x.min()) / (x.max() - x.min())


def stretch(x, a, b):
    lo, hi = np.percentile(x, [a, b])
    return np.clip((x - lo) / (hi - lo), 0, 1)


def strokes(n, count, length, angle, spread, width):
    """Short brush strokes that wrap round the edges: blades of grass."""
    img = np.zeros((n, n))
    for _ in range(count):
        x, y = rng.uniform(0, n, 2)
        a = angle + rng.normal(0, spread)
        shade = rng.uniform(0.25, 1.0)
        m = int(length * rng.uniform(0.5, 1.3))
        for s in range(m):
            w = width * (1 - s / m)
            px, py = x + np.cos(a) * s, y + np.sin(a) * s
            for d in range(int(np.ceil(w))):
                ix, iy = int(px + d) % n, int(py) % n
                img[iy, ix] = img[iy, ix] * 0.35 + shade * 0.65
    return img


def tar():
    stones = 0.55 * noise(N, 30, 120) + 0.45 * rng.random((N, N))
    stones = stretch(stones, 2, 98)
    pale = rng.random((N, N)) > 0.988
    stones = np.where(pale, 1.0, stones * 0.8)
    crack = np.abs(noise(N, 2, 9, 5) - 0.5)
    crack = np.clip(1 - crack / 0.006, 0, 1) * (noise(N, 1, 3, 6) > 0.56)
    return stones, stretch(noise(N, 1, 6), 1, 99), crack


def ground():
    blades = strokes(N, 5200, 9, -np.pi / 2, 0.55, 2.0)
    blades = 0.8 * stretch(blades, 1, 99) + 0.2 * noise(N, 6, 40)
    y, x = np.mgrid[0:N, 0:N] / N
    warp = noise(N, 1, 5, 9)
    ripple = 0.5 + 0.5 * np.sin(2 * np.pi * (9 * y + 1.0 * x) + 9 * warp)
    ripple = 0.6 * ripple + 0.4 * rng.random((N, N)) ** 0.7
    return blades, stretch(noise(N, 1, 7), 1, 99), stretch(ripple, 1, 99)


def clouds(w=1024, h=512):
    """Heaps of cumulus: noise read on the sky's own dome (no seam), bright on top, greyer below."""
    grid = np.random.default_rng(12).random((48, 48, 48))

    def field(px, py, pz):
        out, amp, tot = 0, 1.0, 0
        for o in range(5):
            s = 2 ** o
            q = [np.mod(c * s + 11.3 * o, 48) for c in (px, py, pz)]
            i = [np.floor(c).astype(int) for c in q]
            f = [c - np.floor(c) for c in q]
            f = [t * t * (3 - 2 * t) for t in f]
            v = 0
            for dx in (0, 1):
                for dy in (0, 1):
                    for dz in (0, 1):
                        v = v + grid[(i[0] + dx) % 48, (i[1] + dy) % 48, (i[2] + dz) % 48] * (f[0] if dx else 1 - f[0]) * (f[1] if dy else 1 - f[1]) * (f[2] if dz else 1 - f[2])
            out = out + amp * v
            tot += amp
            amp *= 0.52
        return out / tot

    el = (0.5 - (np.arange(h // 2) + 0.5) / h) * np.pi
    az = 2 * np.pi * np.arange(w) / w
    el, az = np.meshgrid(el, az, indexing="ij")
    up = np.sin(el)
    # a flat cloud ceiling seen from below: the farther (lower), the smaller; heaps get taller near the horizon
    k = 1.0 / (up + 0.22)
    px, pz = np.cos(el) * np.cos(az) * k * 2.3 + 20, np.cos(el) * np.sin(az) * k * 2.3 + 20
    d = lambda lift: field(px, 8 + 3.2 * up + lift, pz)
    dens = d(0.0)
    body = np.clip((dens - 0.53) / 0.085, 0, 1)
    body = body * body * (3 - 2 * body)
    # light from above: compare with the cloud a little higher up the picture
    lit = np.clip(0.72 + (dens - np.roll(dens, 7, axis=0)) * 5.0 + 0.25 * np.clip((dens - 0.6) * 5, 0, 1), 0.42, 1.0)
    band = np.clip((el - 0.02) / 0.1, 0, 1) * np.clip((1.5 - el) / 0.5, 0.25, 1)
    img = np.zeros((h, w))
    img[: h // 2] = body * lit * band
    return img


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, chans in {"tar": tar(), "ground": ground()}.items():
        Image.fromarray((np.dstack(chans) * 255).astype("uint8")).save(OUT / f"{name}.webp", lossless=True, method=6)
    c = Image.fromarray((clouds() * 255).astype("uint8")).convert("RGB")
    c.save(OUT / "clouds.webp", quality=88, method=6)
    for f in sorted(OUT.glob("*.webp")):
        print(f.name, f.stat().st_size // 1024, "KB")
