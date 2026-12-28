"""Turned (3D): makes its own sounds of the places (games/turned2/audio/*.ogg), so nothing has to be licensed.
  python tools/turned2_audio.py [names: organs coo meow ...; nothing = all]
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


# ---- the barrel organ of the market (docs/turned2/CITY_SCRIPT.md, errand 4). Two tunes in the public domain, played by our own pipes:
# "Sobre las olas" (Juventino Rosas, 1888), first strain, and the "Wiegenlied" op. 49 no. 4 (Johannes Brahms, 1868).
# A tune is bars of three beats: "note beats" with commas; "-" is a rest. The chords are its left hand.
WAVES = """B3 3|A#3 1,B3 1,D4 1|G4 4,F#4 1,G4 1|A4 1,G4 1,F#4 1|G4 1,B3 1,D4 1|F#4 6|C4 3|B3 1,C4 1,D4 1|F#4 4,F4 1,F#4 1|G4 1,F#4 1,F4 1|F#4 1,C4 1,F#4 1|B3 6
|B3 3|A#3 1,B3 1,D4 1|G4 4,F#4 1,G4 1|A4 1,G4 1,F#4 1|G4 1,B3 1,D4 1|E4 6|E4 3|A4 1,C5 1,E5 1|D5 4,C5 1,B4 1|A4 1,G4 1,F#4 1|E4 1,F#4 1,A4 1|G4 6"""
WAVES_CHORDS = "G G G G G G D D D D D D D D G G G G G G G G C C A G G E A D G G".split()
LULLABY = """A4 .5,A4 .5|C5 2,A4 .5,A4 .5|C5 2,A4 .5,C5 .5|F5 1,E5 1.5,D5 .5|D5 1,C5 1,G4 .5,A4 .5|A#4 1,G4 1,G4 .5,A4 .5|A#4 2,G4 .5,A#4 .5|E5 .5,D5 .5,C5 1,E5 1|F5 2,F4 .5,F4 .5
|F5 2,D5 .5,A#4 .5|C5 2,A4 .5,F4 .5|A#4 1,C5 1,D5 1|C5 2,F4 .5,F4 .5|F5 2,D5 .5,A#4 .5|C5 2,A4 .5,F4 .5|A#4 1,A4 1,G4 1|F4 2"""
LULLABY_CHORDS = "F F F F C C C F A# F A# F A# F C F".split()
TRIAD = {"G": "G3 B3 D4", "D": "D3 F#3 C4", "C": "C3 E3 G3", "A": "A3 C4 E4", "E": "E3 G3 B3", "F": "F3 A3 C4", "A#": "A#2 D3 F3"}


def hz(n):
    k = "C C# D D# E F F# G G# A A# B".split().index(n[:-1])
    return 440.0 * 2 ** ((k - 9) / 12 + int(n[-1]) - 4)


def pipe(f, sec, soft=1.0):
    """one pipe: a few harmonics, a breath at the start, the shiver of the bellows"""
    t = np.arange(int((sec + 0.06) * SR)) / SR
    a = np.clip(t / 0.028, 0, 1) * np.clip((sec + 0.06 - t) / 0.055, 0, 1)
    wob = 0.0032 * np.sin(2 * np.pi * 5.6 * t)
    ph = 2 * np.pi * f * (t + wob / (2 * np.pi * 5.6) * 6)
    x = np.sin(ph) + 0.42 * np.sin(2 * ph) + 0.26 * np.sin(3 * ph) * soft + 0.10 * np.sin(4 * ph) * soft + 0.05 * np.sin(6 * ph) * soft
    x += 0.10 * rng.normal(size=len(t)) * np.exp(-t / 0.018)
    return x * a * (1 + 0.06 * np.sin(2 * np.pi * 5.6 * t))


def organ(name, tune, chords, beat, pickup=0.0, gaps=()):
    """the whole tune once, as a loop; gaps = [from, to] in beats where the leaf is missing"""
    end = pickup + len(chords) * 3 + 2.0
    x = np.zeros(int(end * beat * SR))
    def missing(b):
        return any(g[0] <= b < g[1] for g in gaps)
    b = 0.0
    for bar in tune.replace("\n", "").split("|"):
        for q in bar.split(","):
            n, d = q.split()
            d = float(d)
            if n != "-" and not missing(b):
                f = hz(n) * 2
                y = pipe(f, d * beat * 0.94) + 0.5 * pipe(f * 1.004, d * beat * 0.94, 0.6)
                put(x, b * beat, y * 0.55)
            b += d
    for i, c in enumerate(chords):
        at = pickup + i * 3
        notes = TRIAD[c].split()
        if not missing(at):
            put(x, at * beat, pipe(hz(notes[0]), beat * 0.8, 0.5) * 0.42)
        for k in (1, 2):
            if not missing(at + k):
                for n in notes[1:]:
                    put(x, (at + k) * beat, pipe(hz(n) * 2, beat * 0.42, 0.4) * 0.13)
    x += noise(len(x) / SR, 300, 1800, 0.4)[:len(x)] * 0.018               # the bellows
    save(name, x, 0.55, 2)


def organs():
    organ("organ_waves", WAVES, WAVES_CHORDS, 0.34)
    organ("organ_lullaby", LULLABY, LULLABY_CHORDS, 0.56, 1.0)
    organ("organ_broken", WAVES, WAVES_CHORDS, 0.36, 0.0, [[17, 31], [40, 52], [63, 80]])


def coo():
    """a pigeon, and its wings"""
    t = np.arange(int(1.1 * SR)) / SR
    f = 390 + 60 * np.sin(2 * np.pi * 1.1 * t) + 14 * np.sin(2 * np.pi * 22 * t)
    a = np.clip(t / 0.08, 0, 1) * np.clip((1.1 - t) / 0.3, 0, 1) * (0.6 + 0.4 * np.sin(2 * np.pi * 2.2 * t) ** 2)
    save("coo", np.sin(2 * np.pi * np.cumsum(f) / SR) * a, 0.5)
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    x = noise(0.9, 500, 2600, 0.5)[:n] * np.clip(np.sin(2 * np.pi * 9.5 * t), 0, 1) ** 2 * np.exp(-t / 0.35)
    save("wings", x, 0.6)


def meow():
    n = int(0.62 * SR)
    t = np.arange(n) / SR
    f = 620 + 240 * np.sin(np.pi * np.clip(t / 0.55, 0, 1)) - 130 * t
    ph = 2 * np.pi * np.cumsum(f) / SR
    a = np.clip(t / 0.05, 0, 1) * np.clip((0.62 - t) / 0.22, 0, 1)
    m = np.sin(np.pi * np.clip(t / 0.5, 0, 1))
    x = (np.sin(ph) + (0.3 + 0.5 * m) * np.sin(2 * ph) + 0.35 * m * np.sin(3 * ph) + 0.12 * np.sin(4 * ph)) * a
    save("meow", x + 0.02 * rng.normal(size=n) * a, 0.5)
    n = int(0.9 * SR)                                        # ... and what he says to her on the other road
    t = np.arange(n) / SR
    x = noise(0.9, 1800, 7500, 0.1)[:n] * np.clip(t / 0.04, 0, 1) * np.clip((0.9 - t) / 0.4, 0, 1)
    save("hiss", x, 0.5)
    n = int(2.4 * SR)                                        # purring
    t = np.arange(n) / SR
    x = noise(2.4, 50, 260, 0.6)[:n] * (0.35 + 0.65 * np.clip(np.sin(2 * np.pi * 25 * t), 0, 1)) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 1.2))
    save("purr", x, 0.55)


def voice(f, n, vowel):
    """one voice: a buzz through two formants"""
    t = np.arange(n) / SR
    ph = np.cumsum(np.broadcast_to(f, n)) / SR
    x = 2 * (ph % 1) - 1
    X = np.fft.rfft(x)
    q = np.fft.rfftfreq(n, 1 / SR)
    g = sum(k * np.exp(-((q - c) / w) ** 2) for c, w, k in vowel)
    return np.fft.irfft(X * g, n)


def theatre():
    """a small house: it laughs, and it claps"""
    AH = ((720, 160, 1.0), (1180, 200, 0.6), (2600, 400, 0.12))
    sec = 2.6
    x = np.zeros(int(sec * SR))
    for i in range(22):
        man = i % 2
        f0 = rng.uniform(105, 150) if man else rng.uniform(210, 320)
        at = 0.05 + abs(rng.normal(0, 0.22))
        step = rng.uniform(0.15, 0.21)
        loud = rng.uniform(0.3, 1.0)
        for k in range(int(rng.integers(3, 8))):
            n = int(0.13 * SR)
            t = np.arange(n) / SR
            y = voice(f0 * (1.14 - 0.05 * k) * (1 + 0.10 * np.sin(np.pi * t / 0.13)), n, AH) * np.sin(np.pi * np.clip(t / 0.12, 0, 1)) ** 1.4
            y += 0.02 * rng.normal(size=n) * np.exp(-t / 0.03)
            if at + 0.14 < sec:
                put(x, at, y * loud * 0.86 ** k)
            at += step
    echo(x, "laugh", 0.6, 0.9, 0.5)
    sec = 4.6
    x = np.zeros(int(sec * SR))
    for i in range(46):                                      # each claps in a time of their own
        rate = rng.uniform(0.17, 0.27)
        at = rng.uniform(0, 0.9)
        stop = rng.uniform(2.6, 3.9)
        hz_, loud = rng.uniform(900, 2100), rng.uniform(0.25, 1.0)
        while at < stop:
            n = int(0.05 * SR)
            t = np.arange(n) / SR
            y = rng.normal(size=n) * np.exp(-t / 0.006) + 0.8 * np.sin(2 * np.pi * hz_ * t) * np.exp(-t / 0.010)
            put(x, at, y * loud * rng.uniform(0.7, 1.0) * min(1.0, (stop - at) / 0.8))
            at += rate * rng.uniform(0.92, 1.08)
    echo(x, "applause", 0.6, 0.9, 0.45)


def things():
    """a cuckoo clock that thinks it is five; the shutter of a big wooden camera"""
    x = np.zeros(int(5.4 * SR))
    for i in range(5):
        for f, at, ln in ((784.0, 0.0, 0.20), (622.3, 0.30, 0.34)):
            put(x, 0.25 + i * 0.98 + at, pipe(f, ln, 0.4) * 0.8)
        a, t = env(0.10, 0.001, 0.016)
        put(x, 0.18 + i * 0.98, a * rng.normal(size=len(t)) * 0.35)
    echo(x, "cuckoo", 0.5, 0.35, 0.15)
    x = np.zeros(int(0.7 * SR))
    for at, k in ((0.0, 1.0), (0.055, 0.5), (0.34, 0.8)):
        a, t = env(0.12, 0.0008, 0.012)
        put(x, at, k * a * (rng.normal(size=len(t)) * 0.6 + np.sin(2 * np.pi * 420 * t) + 0.5 * np.sin(2 * np.pi * 1330 * t)))
    save("shutter", x, 0.6)


if __name__ == "__main__":
    import sys
    for f in (wind, leaves, fire, rain, water, clock, owl, bell_far, horse, thunder, piano, organs, coo, meow, theatre, things):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
