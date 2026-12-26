"""Turned (3D): makes its own sounds of the places (games/turned2/audio/*.ogg), so nothing has to be licensed.
  python tools/turned2_audio.py
Loops are built from noise that repeats exactly (made in the frequency domain), so they have no seam."""
import subprocess
from pathlib import Path
import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "games" / "turned2" / "audio"
rng = np.random.default_rng(1886)


def noise(sec, lo, hi, tilt=0.0):
    """periodic noise between lo and hi Hz, falling by `tilt` powers of the frequency"""
    n = int(sec * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    a = np.zeros_like(f)
    k = (f > lo * 0.5) & (f < hi * 2)
    a[k] = (np.clip((f[k] - lo * 0.5) / (lo * 0.5 + 1e-6), 0, 1) * np.clip((hi * 2 - f[k]) / hi, 0, 1)) * np.maximum(f[k], 1) ** -tilt
    x = np.fft.irfft(a * np.exp(1j * rng.uniform(0, 2 * np.pi, len(f))), n)
    return x / (np.abs(x).max() + 1e-9)


def slow(sec, parts, lo=0.0, hi=1.0):
    """a slow curve that repeats"""
    t = np.arange(int(sec * SR)) / SR
    x = sum(np.sin(2 * np.pi * (k * t / sec) + rng.uniform(0, 6.28)) / (1 + 0.35 * k) for k in parts)
    x = (x - x.min()) / (x.max() - x.min())
    return lo + (hi - lo) * x


def put(x, at, y):
    """adds y into the loop x at second `at`, wrapping round the end"""
    i = (int(at * SR) + np.arange(len(y))) % len(x)
    x[i] += y


def env(sec, attack, decay):
    t = np.arange(int(sec * SR)) / SR
    return np.minimum(1, t / attack) * np.exp(-t / decay), t


def save(name, x, peak=0.7, q=3):
    x = x / (np.abs(x).max() + 1e-9) * peak
    OUT.mkdir(parents=True, exist_ok=True)
    ch = 1 if x.ndim == 1 else 2
    pcm = (np.clip(x, -1, 1) * 32700).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-c:a", "libvorbis", "-q:a", str(q),
                    str(OUT / (name + ".ogg"))], input=pcm, check=True)
    print(name, round(x.shape[0] / SR, 1), "s", (OUT / (name + ".ogg")).stat().st_size // 1024, "KB")


def wind(sec=16):
    def side():
        a = noise(sec, 90, 380, 0.7) * slow(sec, (1, 2, 3, 5), 0.25, 1)
        b = noise(sec, 420, 720, 0.2) * slow(sec, (2, 3, 4, 7), 0.0, 1) ** 2 * 0.42
        c = noise(sec, 1400, 4200, 0.6) * slow(sec, (1, 3, 5, 8), 0.05, 1) ** 2 * 0.16
        return a + b + c
    save("wind", np.stack([side(), side()], 1), 0.6)


def leaves(sec=12):
    def side():
        x = noise(sec, 2200, 7000, 0.4) * slow(sec, (2, 3, 5, 9, 13), 0.02, 1) ** 2.4
        return x + 0.3 * noise(sec, 900, 2000, 0.3) * slow(sec, (1, 4, 6), 0, 1) ** 2
    save("leaves", np.stack([side(), side()], 1), 0.45)


def fire(sec=11):
    x = noise(sec, 40, 170, 0.8) * slow(sec, (3, 5, 8, 11), 0.5, 1) * 0.45 + noise(sec, 700, 3000, 0.8) * slow(sec, (4, 7, 9), 0.2, 1) * 0.10
    for _ in range(int(sec * 13)):
        e, t = env(0.05, 0.0004, rng.uniform(0.002, 0.011))
        put(x, rng.uniform(0, sec), e * rng.normal(size=len(t)) * rng.uniform(0.05, 1.0) ** 2.2)
    for _ in range(int(sec * 0.7)):                       # a log that cracks
        e, t = env(0.16, 0.0006, 0.028)
        put(x, rng.uniform(0, sec), e * (rng.normal(size=len(t)) * 0.6 + np.sin(2 * np.pi * rng.uniform(260, 520) * t)) * 0.8)
    save("fire", x, 0.7)


def rain(sec=13):
    def side():
        x = noise(sec, 900, 8000, 0.35) * slow(sec, (1, 2, 4), 0.72, 1) * 0.5 + noise(sec, 180, 700, 0.5) * 0.16
        for _ in range(int(sec * 55)):
            e, t = env(0.03, 0.0005, rng.uniform(0.002, 0.007))
            f = rng.uniform(1300, 4200)
            put(x, rng.uniform(0, sec), e * np.sin(2 * np.pi * f * t * (1 + 2 * t)) * rng.uniform(0.02, 0.28))
        return x
    save("rain", np.stack([side(), side()], 1), 0.6)


def water(sec=15):
    x = noise(sec, 60, 420, 0.6) * slow(sec, (3, 4, 5), 0.12, 1) ** 1.6 * 0.6
    x += noise(sec, 500, 1900, 0.7) * slow(sec, (3, 5, 8), 0.0, 1) ** 2.6 * 0.42
    for _ in range(int(sec * 2.2)):                       # water slapping under the planks
        e, t = env(0.22, 0.008, 0.05)
        f = rng.uniform(240, 560)
        put(x, rng.uniform(0, sec), e * np.sin(2 * np.pi * (f * t + 420 * t * t)) * rng.uniform(0.08, 0.35))
    for at in (3.1, 9.7):                                 # a mooring rope that creaks
        t = np.arange(int(1.1 * SR)) / SR
        buzz = np.sign(np.sin(2 * np.pi * np.cumsum(26 + 14 * np.sin(2 * np.pi * 0.7 * t)) / SR)) * np.sin(np.pi * t / 1.1) ** 2
        f = np.fft.rfft(buzz)
        fr = np.fft.rfftfreq(len(buzz), 1 / SR)
        buzz = np.fft.irfft(f * (np.exp(-((fr - 620) / 160) ** 2) + 0.6 * np.exp(-((fr - 1350) / 200) ** 2)), len(buzz))
        put(x, at, buzz / np.abs(buzz).max() * 0.16)
    save("water", x, 0.6)


def clock(sec=8):
    x = noise(sec, 60, 200, 1.0) * 0.004
    for i in range(sec):
        e, t = env(0.22, 0.0006, 0.018)
        f = 1500 if i % 2 else 1180
        y = e * (np.sin(2 * np.pi * f * t) * 0.5 + np.sin(2 * np.pi * f * 2.31 * t) * 0.3 + rng.normal(size=len(t)) * 0.25)
        b, t = env(0.3, 0.002, 0.05)
        body = b * (np.sin(2 * np.pi * (185 if i % 2 else 160) * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * 0.45
        put(x, i, y)
        put(x, i, body)
    save("clock", x, 0.7)


def owl():
    t = np.arange(int(2.6 * SR)) / SR
    x = np.zeros_like(t)
    for at, ln, a in ((0.05, 0.42, 0.8), (0.95, 0.13, 0.6), (1.18, 0.13, 0.7), (1.42, 0.75, 1.0)):
        k = (t >= at) & (t < at + ln)
        u = (t[k] - at) / ln
        f = 372 + 26 * np.sin(np.pi * u) + 5 * np.sin(2 * np.pi * 13 * (t[k] - at)) * (u > 0.4)
        ph = 2 * np.pi * np.cumsum(f) / SR
        x[k] += a * np.sin(np.pi * u) ** 0.7 * (np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph))
    echo(x, "owl", 0.6)


def echo(x, name, peak, sec=1.6, wet=0.35):
    """a big dark space round a sound"""
    n = int(sec * SR)
    out = []
    for _ in range(2):
        ir = rng.normal(size=n) * np.exp(-np.arange(n) / SR / (sec * 0.24))
        f = np.fft.rfft(ir)
        fr = np.fft.rfftfreq(n, 1 / SR)
        ir = np.fft.irfft(f / (1 + (fr / 1500) ** 2), n)
        ir /= np.sqrt((ir ** 2).sum())
        m = len(x) + n
        y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m) * wet
        y[:len(x)] += x
        out.append(y)
    save(name, np.stack(out, 1), peak)


def bell_far():
    t = np.arange(int(5.5 * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * f * t + p) * np.exp(-t / d) for f, a, d, p in
            ((98, 0.5, 2.6, 0), (196, 1.0, 2.2, 1), (233, 0.7, 1.6, 2), (294, 0.5, 1.3, 0.5), (392, 0.55, 1.1, 1.2), (523, 0.25, 0.7, 0.2), (640, 0.16, 0.5, 2.2)))
    echo(x * np.minimum(1, t / 0.004), "bell_far", 0.6, 2.4, 0.6)


def horse():
    """hooves and a carriage a few streets away"""
    x = np.zeros(int(4.2 * SR))
    for i in range(14):
        e, t = env(0.09, 0.0008, 0.014)
        at = 0.15 + i * 0.27 + (0.075 if i % 2 else 0)
        a = np.sin(np.pi * (i + 1) / 15)
        f = (720, 610, 760, 580)[i % 4]
        y = e * (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.73 * t) + rng.normal(size=len(t)) * 0.2) * a
        x[int(at * SR):int(at * SR) + len(y)] += y
    roll = noise(4.2, 70, 420, 0.6) * np.sin(np.pi * np.arange(len(x)) / len(x)) * 0.22
    echo(x + roll[:len(x)], "horse", 0.5, 1.2, 0.5)


def thunder():
    t = np.arange(int(6 * SR)) / SR
    x = noise(6, 24, 120, 0.5) * np.exp(-t / 1.7) * np.minimum(1, t / 0.05) * (0.6 + 0.4 * slow(6, (5, 8, 13, 17)))
    x += noise(6, 200, 1400, 0.7) * np.exp(-t / 0.28) * np.minimum(1, t / 0.01) * 0.4
    save("thunder", x, 0.85)


def piano():
    """two keys that nobody has tuned for years"""
    t = np.arange(int(3.4 * SR)) / SR
    x = np.zeros_like(t)
    for at, f0 in ((0.0, 220.0), (0.42, 261.0), (0.9, 207.0)):
        u = np.clip(t - at, 0, None)
        for det in (-0.9, 0.0, 1.3):
            for h in range(1, 9):
                f = (f0 + det) * h * np.sqrt(1 + 0.0004 * h * h)
                x += (t >= at) * np.sin(2 * np.pi * f * u) * np.exp(-u / (1.3 / h ** 0.7)) / h ** 1.35 * np.minimum(1, u / 0.003)
        k = int(at * SR)
        x[k:k + 900] += rng.normal(size=900) * np.exp(-np.arange(900) / 160) * 0.35
    echo(x, "piano", 0.6, 1.6, 0.3)


if __name__ == "__main__":
    for f in (wind, leaves, fire, rain, water, clock, owl, bell_far, horse, thunder, piano):
        f()
