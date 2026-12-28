"""Road Rage's car sounds, made from scratch (numpy; no recordings): engine at five states, tyre
squeal, gravel, wind, nitro, backfire, bubble, and the crowd cheering at the podium. Writes games/road_rage/sfx/*.ogg (mono, 32 kHz).

    python tools/road_rage_sounds.py            all of them
    python tools/road_rage_sounds.py --check    also measures loudness and every loop's seam
    python tools/road_rage_sounds.py crowd_cheer   only the ones named

Loops are built from whole engine cycles and filtered in the frequency domain (circular), so the
last sample runs into the first. scripts/games/road_rage/road_rage_audio.gd plays and mixes them:
REF there = the firing frequencies here.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "games/road_rage/sfx"
rng = np.random.default_rng(20261226)


def band(x, curve):
    """Circular filter: `curve(freqs)` = gain per frequency."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), len(x))


def bump(f, centre, width):
    return np.exp(-0.5 * ((f - centre) / width) ** 2)


def lowpass(f, cut, order=2):
    return 1 / np.sqrt(1 + (f / cut) ** (2 * order))


def highpass(f, cut, order=2):
    return 1 - lowpass(f, cut, order)


def slow(n, hz, depth=1.0):
    """Slow random wobble that loops (about `hz` changes a second), roughly -1..1."""
    x = band(rng.standard_normal(n), lambda f: (f > 0) * np.exp(-((f / hz) ** 2)))
    return depth * x / (np.abs(x).max() + 1e-9)


def norm(x, rms_db, peak=0.92):
    x = x - x.mean()
    x = x * (10 ** (rms_db / 20) / np.sqrt(np.mean(x ** 2)))
    top = np.abs(x).max()
    return np.tanh(x / peak) * peak if top > peak else x


def engine(fire_hz, secs, load, rough, rms):
    """A small four-stroke: one pressure pulse per firing through an exhaust pipe's resonances.
    Neighbouring firings differ (a repeating 4-beat pattern = the growl under the note) and every
    firing a little at random (`rough`). `load` 0..1 opens the top end and drives it harder."""
    fires = int(round(fire_hz * secs / 4)) * 4
    n = int(round(fires * SR / fire_hz))
    pulse = np.zeros(n)
    beat = [1.0, 0.72, 0.9, 0.66]
    per = n / fires
    t_ax = np.arange(int(per * 1.6)) / per
    shape = np.where(t_ax < 0.12, t_ax / 0.12, np.exp(-(t_ax - 0.12) * (6.0 - 2.5 * load)))   # the bang and its tail
    shape = shape - 0.35 * np.exp(-((t_ax - 0.55) / 0.13) ** 2)                                 # the wave coming back up the pipe
    env = np.zeros(n)
    for k in range(fires):
        at = k * per + rng.normal(0, rough * 0.05) * per
        amp = beat[k % 4] * (1 + rng.normal(0, rough))
        idx = (int(at) + np.arange(len(shape))) % n
        pulse[idx] += amp * shape
        env[idx] += amp * np.exp(-t_ax * 3.5)
    noise = rng.standard_normal(n) * env                        # gas noise, louder at every bang
    src = pulse + 0.10 * (0.4 + load) * band(noise, lambda f: highpass(f, 350) * lowpass(f, 5000))
    # pipe and body resonances; an open throttle lets the upper ones through
    pipe = lambda f: ((0.5 + 1.5 * bump(f, 105, 45) + 1.5 * bump(f, 240, 80) + (0.8 + load) * bump(f, 520, 150)
                      + (0.3 + 1.1 * load) * bump(f, 1150, 300) + 0.9 * load * bump(f, 2300, 600)) * lowpass(f, 2000 + 3600 * load, 2) * highpass(f, 60)
                      * (np.maximum(f, 90) / 90) ** (0.75 + 0.2 * load))   # tilted up: a phone's speaker plays nothing under 300 Hz
    x = band(src - src.mean(), pipe)
    x = x / np.sqrt(np.mean(x ** 2))
    x = np.tanh(x * (0.35 + 0.35 * load)) + 0.08 * load * np.tanh(3 * x)   # the exhaust rasps when pushed
    whine = 0.035 * load * np.sin(2 * np.pi * np.arange(n) * (fires * 7 / 2) / n + 0.6 * slow(n, 3))   # gears
    return norm(band(x, lambda f: highpass(f, 38) * lowpass(f, 7500)) + whine, rms)


def squeal(secs, base, rms):
    """Rubber stuttering over tar: a few buzzing notes close together that wander, over a hiss."""
    n = int(secs * SR)
    x = np.zeros(n)
    for ratio, gain in ((1.0, 1.0), (1.17, 0.55), (1.52, 0.4)):
        cyc = round(base * ratio * secs)
        ph = 2 * np.pi * cyc * np.arange(n) / n
        ph = ph + 38.0 * slow(n, 1.8) + 2.6 * slow(n, 11)        # the pitch wanders and flutters (loops, so no drift)
        note = np.sin(ph) + 0.55 * np.sin(2 * ph + 0.7) + 0.32 * np.sin(3 * ph + 1.9) + 0.05 * np.sin(4 * ph)
        x += gain * note * (0.7 + 0.3 * slow(n, 14))
    hiss = band(rng.standard_normal(n), lambda f: bump(f, 1900, 900) + 0.5 * bump(f, 500, 220))
    x = x / np.sqrt(np.mean(x ** 2)) + 0.75 * hiss / np.sqrt(np.mean(hiss ** 2)) * (0.8 + 0.2 * slow(n, 20))
    return norm(band(x, lambda f: highpass(f, 260) * lowpass(f, 5200)), rms)


def gravel(secs, rms):
    n = int(secs * SR)
    x = 0.9 * band(rng.standard_normal(n), lambda f: bump(f, 90, 60) + 0.12 * bump(f, 900, 700)) * 6
    grain = np.zeros(n)
    for _ in range(int(secs * 170)):     # stones under the floor
        m = int(SR * rng.uniform(0.002, 0.007))
        idx = (rng.integers(n) + np.arange(m)) % n
        grain[idx] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.25)) * rng.uniform(0.2, 1.0) ** 2
    grain = band(grain, lambda f: highpass(f, 500) * lowpass(f, 4200))
    x = x / np.sqrt(np.mean(x ** 2)) + 0.75 * grain / np.sqrt(np.mean(grain ** 2))
    return norm(x * (0.85 + 0.15 * slow(n, 9)), rms)


def wind(secs, rms):
    n = int(secs * SR)
    x = band(rng.standard_normal(n), lambda f: (bump(f, 380, 260) + 0.35 * bump(f, 1300, 700)) * highpass(f, 90))
    return norm(x * (0.85 + 0.15 * slow(n, 1.5)), rms)


def fade(x, a, r):
    e = np.ones(len(x))
    na, nr = int(a * SR), int(r * SR)
    e[:na] = np.linspace(0, 1, na) ** 1.5
    e[-nr:] *= np.linspace(1, 0, nr) ** 2
    return x * e


def swept(n, lo, hi, q, curve):
    """Noise through a band whose centre slides from lo to hi Hz."""
    x = rng.standard_normal(n + 2)
    u = curve(np.linspace(0, 1, n))
    fc = lo * (hi / lo) ** u
    y = np.zeros(n)
    s1 = s2 = 0.0
    for i in range(n):          # a state-variable filter, sample by sample
        g = 2 * np.sin(np.pi * min(fc[i], SR / 7) / SR)
        s2 += g * s1
        hp = x[i] - s2 - s1 / q
        s1 += g * hp
        y[i] = s1
    return y / np.abs(y).max()


def nitro():
    n = int(1.25 * SR)
    t = np.arange(n) / SR
    jet = swept(n, 350, 2600, 1.6, lambda u: np.minimum(u * 3.2, 1) * (1 - 0.45 * u))
    low = band(rng.standard_normal(n), lambda f: bump(f, 85, 45)); low /= np.abs(low).max()
    spool = np.sin(2 * np.pi * np.cumsum(700 + 1900 * (1 - np.exp(-t * 5))) / SR) * np.exp(-t * 2.4) * 0.16
    kick = np.sin(2 * np.pi * np.cumsum(50 + 110 * np.exp(-t * 26)) / SR) * np.exp(-t * 9)
    x = 0.8 * jet * np.exp(-t * 1.7) + 0.7 * low * np.exp(-t * 2.2) + spool + 0.9 * kick
    return fade(norm(x, -16), 0.006, 0.4)


def backfire(seed):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(1 + seed % 3):
        t0 = 0.055 * k + 0.012 * seed * (k > 0)
        u = np.maximum(t - t0, 0)
        on = t >= t0
        crack = band(rng.standard_normal(n), lambda f: bump(f, 700 + 160 * seed, 520) + 0.3 * bump(f, 2600, 900))
        x += on * (1 - 0.3 * k) * (crack / np.abs(crack).max() * np.exp(-u * 48) + 0.8 * np.sin(2 * np.pi * (72 + 9 * seed) * u) * np.exp(-u * 26))
    return fade(norm(x, -17), 0.001, 0.12)


def bubble_on():
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    x = sum(g * np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.55 * (1 - np.exp(-t * 9)))) / SR + k) for k, (f0, g) in enumerate(((330, 1), (497, .6), (742, .4), (1180, .2))))
    return fade(norm(x * np.exp(-t * 4.5) * (1 + 0.25 * np.sin(2 * np.pi * 17 * t)), -20), 0.02, 0.3)


def bubble_out():
    """The bubble wearing off: the same chord sinking, its shimmer slowing down."""
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    x = sum(g * np.sin(2 * np.pi * np.cumsum(f0 * (1 - 0.42 * t / t[-1])) / SR + k) for k, (f0, g) in enumerate(((512, 1), (768, .55), (1150, .3))))
    return fade(norm(x * np.exp(-t * 2.2) * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(13 - 9 * t) / SR)), -22), 0.03, 0.5)


def bubble_pop():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    burst = band(rng.standard_normal(n), lambda f: bump(f, 2400, 1300)); burst /= np.abs(burst).max()
    x = burst * np.exp(-t * 34) + 0.8 * np.sin(2 * np.pi * np.cumsum(240 + 900 * np.exp(-t * 30)) / SR) * np.exp(-t * 15)
    return fade(norm(x, -18), 0.001, 0.12)


def crowd_cheer(secs=7.0, rms=-18):
    """A crowd cheering (owner 2026-12-28: the podium played a recording of people talking in a bar). Ninety
    voices, each a long open "aaay" / "wooo" on its own note that swells and drifts, over clapping hands and a
    few whistles. Its own random numbers, so the other sounds stay as they are. Loops."""
    r = np.random.default_rng(20261228)
    n = int(secs * SR)
    f = np.fft.rfftfreq(n, 1 / SR)

    def wob(hz):
        x = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * ((f > 0) * np.exp(-((f / hz) ** 2))), n)
        return x / (np.abs(x).max() + 1e-9)

    vowels = [[(730, 90), (1150, 110), (2500, 170)],      # aa
              [(560, 80), (1750, 130), (2550, 170)],      # ey
              [(400, 70), (850, 100), (2350, 170)]]       # oo
    out = np.zeros(n)
    for v in range(90):
        f0 = r.uniform(125, 235) if v % 3 else r.uniform(230, 430)          # men, and a third women and children
        note = f0 * (1 + 0.07 * wob(0.5) + 0.012 * np.sin(2 * np.pi * r.uniform(4.5, 6.5) * np.arange(n) / SR))
        ph = np.cumsum(note) / SR
        ph *= np.round(ph[-1]) / ph[-1]                                      # whole cycles: the loop closes
        src = 2 * (ph % 1) - 1 + 0.5 * r.standard_normal(n)                  # a buzz and breath: shouting is half noise
        fm = vowels[int(r.integers(0, 3))]
        shift = r.uniform(0.9, 1.15)
        curve = sum(bump(f, c * shift, w_) * g for (c, w_), g in zip(fm, [1.0, 0.7, 0.35])) * highpass(f, 180)
        voice = np.fft.irfft(np.fft.rfft(src) * curve, n)
        swell = np.clip(0.55 + 0.9 * wob(r.uniform(0.35, 0.9)), 0.0, None) ** 1.5     # each one shouts, breathes, shouts
        out += voice / np.sqrt(np.mean(voice ** 2)) * swell * r.uniform(0.5, 1.0)
    out /= np.sqrt(np.mean(out ** 2))
    # hands: thousands of short claps, thicker in waves
    claps = np.zeros(n)
    tail = np.exp(-np.arange(int(0.012 * SR)) / (0.0025 * SR))
    dens = np.clip(1.0 + 0.5 * wob(0.4), 0.3, None)
    dens /= dens.sum()
    for at in r.choice(n, size=int(secs * 420), p=dens):
        idx = (at + np.arange(len(tail))) % n
        claps[idx] += r.standard_normal(len(tail)) * tail * r.uniform(0.3, 1.0)
    claps = np.fft.irfft(np.fft.rfft(claps) * (bump(f, 1500, 700) + 0.5 * bump(f, 3200, 1100)), n)
    claps /= np.sqrt(np.mean(claps ** 2))
    # whistles: a note sliding up, with a flutter
    wh = np.zeros(n)
    for k in range(5):
        ln = int(r.uniform(0.35, 0.7) * SR)
        t = np.arange(ln) / SR
        tone = np.sin(2 * np.pi * np.cumsum(r.uniform(1700, 2100) + r.uniform(500, 900) * (t / t[-1]) ** 0.5 + 25 * np.sin(2 * np.pi * 9 * t)) / SR)
        idx = (int(r.integers(0, n)) + np.arange(ln)) % n
        wh[idx] += tone * np.clip(np.sin(np.pi * t / t[-1]), 0.0, None) ** 0.6 * r.uniform(0.5, 1.0)
    roar = 1.0 + 0.22 * wob(0.3)                                             # the whole crowd rises and sinks a little
    x = (out + 0.5 * claps + 0.11 * wh) * roar
    x = norm(np.fft.irfft(np.fft.rfft(x) * (highpass(f, 220) * lowpass(f, 6500)), n), rms)
    # it is a ring: cut it open at its calmest spot (claps make big steps; the first cut gave a seam bigger than any of them)
    calm = np.abs(x - np.roll(x, 1)) + np.abs(x) + np.abs(np.roll(x, 1))
    return np.roll(x, -int(np.argmin(calm)))


LOOPS = {
    # firing frequency = REF in road_rage_audio.gd
    "engine_idle": lambda: engine(34, 2.4, 0.15, 0.16, -19),
    "engine_low": lambda: engine(70, 2.0, 0.6, 0.09, -17),
    "engine_mid": lambda: engine(125, 1.7, 0.85, 0.06, -17),
    "engine_high": lambda: engine(215, 1.5, 1.0, 0.045, -17),
    "engine_off": lambda: engine(110, 1.8, 0.05, 0.2, -18),
    "tyre_squeal": lambda: squeal(2.2, 830, -18),
    "gravel": lambda: gravel(2.0, -18),
    "wind": lambda: wind(3.0, -20),
}
SHOTS = {"nitro": nitro, "backfire_1": lambda: backfire(0), "backfire_2": lambda: backfire(1), "backfire_3": lambda: backfire(2),
         "bubble_on": bubble_on, "bubble_out": bubble_out, "bubble_pop": bubble_pop}
LATER = {"crowd_cheer": crowd_cheer}       # loops with their own random numbers (after the rest: those stay byte for byte)


def write(name, x):
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4",
                    "-map_metadata", "-1", str(OUT / f"{name}.ogg")], input=raw, check=True)


def read(name):
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(OUT / f"{name}.ogg"), "-f", "s16le", "-ac", "1", "-"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, "<i2") / 32768


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    bad = 0
    only = [x for x in sys.argv[1:] if not x.startswith("--")]       # names: only those (an encoder update changes every file's bytes)
    for name, make in {**LOOPS, **SHOTS, **LATER}.items():
        if only and name not in only:
            continue
        x = make()
        write(name, x)
        if "--check" in sys.argv:
            y = read(name)
            step = np.abs(np.diff(y))
            seam = abs(y[0] - y[-1])
            ok = (abs(len(y) - len(x)) <= 128 if name in SHOTS else len(y) == len(x)) and (name in SHOTS or seam <= np.percentile(step, 99.9) * 1.3) and np.abs(y).max() < 0.999
            bad += not ok
            print(f"{'ok ' if ok else 'BAD'} {name:12s} {len(y) / SR:4.2f} s  rms {20 * np.log10(np.sqrt(np.mean(y ** 2))):5.1f} dB  peak {np.abs(y).max():.2f}"
                  + (f"  seam {seam:.4f} (biggest normal step {np.percentile(step, 99.9):.4f})" if name not in SHOTS else ""))
    print("written:", sum(f.stat().st_size for f in OUT.glob("*.ogg")) // 1024, "KB", "" if not bad else f"{bad} BAD")
    sys.exit(1 if bad else 0)
