"""Wave Kings' sounds, made from scratch (numpy; no recordings): a big V8 with its exhausts at the waterline in five
states, the turbine whistle of a hydroplane, the hull hissing over the water, chop slapping under it, the wall of spray
of a power turn, rapids, wind; and the splash, whoosh, landing, wreck, rub, thud, nitro, backfire, crowd, start lights
and checkpoint chime. Writes games/wave_kings/sfx/*.ogg (mono, 32 kHz).

    python tools/wave_kings_sounds.py              all of them
    python tools/wave_kings_sounds.py --check      also measures loudness and every loop's seam
    python tools/wave_kings_sounds.py crowd land   only the ones named (each has its own random numbers)

Filters, loop maker and checks are those of tools/road_rage_sounds.py, the crowd and small hits those of
tools/throttle_sounds.py. scripts/games/wave_kings/wave_kings_audio.gd plays and mixes them: REF there = the firing
frequencies here.
"""
import sys
import zlib
from pathlib import Path

import numpy as np

import road_rage_sounds as rr
import throttle_sounds as th
from road_rage_sounds import SR, band, bump, fade, highpass, lowpass, norm, slow, swept

rng = np.random.default_rng(20261230)
OUT = Path(__file__).resolve().parent.parent / "games/wave_kings/sfx"
rr.OUT = OUT


def rms1(x):
    return x / np.sqrt(np.mean(x ** 2) + 1e-12)


def v8(fire_hz, secs, load, rough, rms, wet):
    """The engine of road_rage_sounds with its exhausts half under water: the note gurgles (`wet` 0..1), big soft bubbles
    burst in it, and the low end is fuller than a car's."""
    x = rms1(rr.engine(fire_hz, secs, load, rough, -17))
    n = len(x)
    gurgle = 1.0 + wet * 0.75 * slow(n, 17) + wet * 0.35 * slow(n, 6)
    blub = np.zeros(n)
    for _ in range(int(n / SR * (10 + 26 * wet))):
        m = int(SR * rng.uniform(0.03, 0.09))
        t = np.arange(m) / SR
        f0 = rng.uniform(90, 260)
        blub[(rng.integers(n) + np.arange(m)) % n] += np.sin(2 * np.pi * np.cumsum(f0 * (1 + 1.1 * t / t[-1])) / SR) * np.sin(np.pi * np.arange(m) / m) ** 1.3 * rng.uniform(0.3, 1.0)
    x = x * np.clip(gurgle, 0.15, 2.0) + 0.5 * wet * rms1(blub)
    x = band(x, lambda f: (0.7 + 0.6 * bump(f, 180, 90) + 1.0 * bump(f, 480, 170) + (0.4 + 0.9 * load) * bump(f, 1050, 380)) * (np.maximum(f, 90) / 90) ** 0.75)   # tilted up: a phone's speaker plays nothing under 300 Hz
    return norm(np.tanh(rms1(x) * 0.6), rms)


def turbine(secs, rms):
    """The whistle over a hydroplane's engine: a stack of close, steady tones and rushing air."""
    n = int(secs * SR)
    t = np.arange(n) / n
    x = np.zeros(n)
    for ratio, g in ((1.0, 1.0), (1.498, 0.45), (2.0, 0.4), (3.01, 0.16)):
        cyc = round(1450 * ratio * secs)
        x += g * np.sin(2 * np.pi * cyc * t + 1.4 * slow(n, 5) + ratio)
    air = band(rng.standard_normal(n), lambda f: bump(f, 2900, 1200) + 0.5 * bump(f, 900, 400))
    return norm(rms1(x) + 0.8 * rms1(air), rms)


def hull(secs, rms):
    """Planing: water torn along the bottom, a steady hiss with a rush under it."""
    n = int(secs * SR)
    hiss = band(rng.standard_normal(n), lambda f: bump(f, 2300, 1300) + 0.6 * bump(f, 4600, 1700))
    rush = band(rng.standard_normal(n), lambda f: bump(f, 420, 260) + 0.4 * bump(f, 160, 80))
    drops = th.bubbles(secs, 120, 700, 2600, -18, 0.2, 900)
    x = rms1(hiss) * (0.8 + 0.2 * slow(n, 12)) + 0.95 * rms1(rush) * (0.75 + 0.25 * slow(n, 5)) + 0.35 * rms1(drops)
    return norm(x, rms)


def slap(secs, rms):
    """The chop hitting the hull, one wave after the other, never quite in time."""
    n = int(secs * SR)
    x = np.zeros(n)
    hits = int(secs * 7.5)
    for k in range(hits):
        at = int((k + rng.uniform(-0.25, 0.25)) * n / hits) % n
        m = int(SR * 0.16)
        t = np.arange(m) / SR
        thump = np.sin(2 * np.pi * np.cumsum(75 + 90 * np.exp(-t * 60)) / SR) * np.exp(-t * 30)
        crack = band(rng.standard_normal(m), lambda f: bump(f, 850, 420) + 0.5 * bump(f, 2400, 900))
        x[(at + np.arange(m)) % n] += (thump + 0.8 * crack / np.abs(crack).max() * np.exp(-t * 45)) * rng.uniform(0.5, 1.0)
    wash = band(rng.standard_normal(n), lambda f: bump(f, 1500, 900))
    return norm(rms1(x) + 0.3 * rms1(wash), rms)


def spray(secs, rms):
    """The stern swinging out: a wall of water going up and raining down."""
    n = int(secs * SR)
    x = band(rng.standard_normal(n), lambda f: bump(f, 1300, 800) + 0.8 * bump(f, 3300, 1600) + 0.5 * bump(f, 300, 160))
    return norm(rms1(x) * (0.72 + 0.28 * slow(n, 15)) + 0.35 * rms1(th.bubbles(secs, 160, 500, 2200, -18, 0.1, 700)), rms)


def rapids(secs, rms):
    n = int(secs * SR)
    low = band(rng.standard_normal(n), lambda f: bump(f, 130, 90) + 0.6 * bump(f, 340, 200))
    top = band(rng.standard_normal(n), lambda f: bump(f, 1100, 800) + 0.35 * bump(f, 3000, 1500))
    return norm(rms1(low) * (0.7 + 0.3 * slow(n, 3)) + 0.7 * rms1(top) * (0.75 + 0.25 * slow(n, 6)), rms)


def splash():
    """A whole boat coming down: the slap, the sheet of water, then the rain."""
    n = int(1.5 * SR)
    t = np.arange(n) / SR
    boom = np.sin(2 * np.pi * np.cumsum(48 + 80 * np.exp(-t * 26)) / SR) * np.exp(-t * 11)
    flat = band(rng.standard_normal(n), lambda f: bump(f, 520, 320)); flat /= np.abs(flat).max()
    sheet = swept(n, 2600, 900, 0.8, lambda u: u ** 0.6)
    rain = th.bubbles(1.5, 170, 700, 2600, -18, 1.2, 1500)
    x = boom + 0.95 * flat * np.exp(-t * 15) + 0.9 * sheet * np.minimum(t * 26, 1) * np.exp(-t * 4.2) + 0.5 * rms1(rain) * 0.3 * np.minimum(np.maximum(t - 0.12, 0) * 5, 1) * np.exp(-t * 2.6)
    return fade(norm(x, -17), 0.002, 0.45)


def land():
    """A hull meeting the water flat: a hollow knock and a short hiss."""
    n = int(0.56 * SR)
    t = np.arange(n) / SR
    knock = np.sin(2 * np.pi * np.cumsum(62 + 110 * np.exp(-t * 40)) / SR) * np.exp(-t * 14) + 0.35 * np.sin(2 * np.pi * 233 * t) * np.exp(-t * 26)
    wet = band(rng.standard_normal(n), lambda f: bump(f, 700, 430) + 0.5 * bump(f, 2300, 1100)); wet /= np.abs(wet).max()
    return fade(norm(knock + 1.0 * wet * np.exp(-t * 13), -16), 0.001, 0.2)


def crash():
    """Hull, water, hull again as it goes over."""
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for at, amp in ((0.0, 1.0), (0.27, 0.6), (0.62, 0.4)):
        u = np.maximum(t - at, 0)
        on = t >= at
        body = band(rng.standard_normal(n), lambda f: bump(f, 420, 260) + 0.4 * bump(f, 1700, 800)); body /= np.abs(body).max()
        shell = sum(g * np.sin(2 * np.pi * f * u + p) * np.exp(-u * d) for f, g, p, d in ((187, .5, 0, 13), (411, .3, 1, 18), (930, .15, 2, 26)))
        x += on * amp * (0.9 * body * np.exp(-u * 14) + np.sin(2 * np.pi * 58 * u) * np.exp(-u * 15) + shell)
    water = band(rng.standard_normal(n), lambda f: bump(f, 1500, 1000)); water /= np.abs(water).max()
    x += 0.7 * water * np.minimum(t * 8, 1) * np.exp(-t * 2.9)
    return fade(norm(x, -16), 0.001, 0.45)


LOOPS = {
    # firing frequency = REF in wave_kings_audio.gd
    "engine_idle": lambda: v8(30, 2.6, 0.12, 0.17, -19, 1.0),
    "engine_low": lambda: v8(62, 2.1, 0.55, 0.09, -17, 0.55),
    "engine_mid": lambda: v8(112, 1.8, 0.85, 0.06, -17, 0.28),
    "engine_high": lambda: v8(186, 1.6, 1.0, 0.045, -17, 0.12),
    "engine_off": lambda: v8(96, 1.9, 0.04, 0.2, -18, 0.8),
    "turbine": lambda: turbine(2.0, -20),
    "hull": lambda: hull(2.4, -18),
    "slap": lambda: slap(2.4, -18),
    "spray": lambda: spray(1.8, -18),
    "rapids": lambda: rapids(3.2, -18),
    "wind": lambda: rr.wind(3.0, -20),
    "crowd": lambda: th.crowd(4.0, -22),
}
SHOTS = {"nitro": rr.nitro, "backfire_1": lambda: rr.backfire(0), "backfire_2": lambda: rr.backfire(1), "backfire_3": lambda: rr.backfire(2),
         "splash": splash, "whoosh": th.whoosh, "land": land, "crash": crash, "brush": th.brush, "cheer": th.cheer,
         "beep": lambda: th.beep(587.0, 0.2), "beep_go": lambda: th.beep(1175.0, 0.75), "chime": th.chime, "thud": th.thud}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    bad = 0
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for name, make in {**LOOPS, **SHOTS}.items():
        if only and name not in only:
            continue
        seed = zlib.crc32(name.encode())
        rng = np.random.default_rng(seed)
        rr.rng = np.random.default_rng(seed + 1)
        th.rng = np.random.default_rng(seed + 2)
        x = make()
        rr.write(name, x)
        if "--check" in sys.argv:
            y = rr.read(name)
            step = np.abs(np.diff(y))
            seam = abs(y[0] - y[-1])
            ok = (abs(len(y) - len(x)) <= 128 if name in SHOTS else len(y) == len(x)) and (name in SHOTS or seam <= np.percentile(step, 99.9) * 1.3) and np.abs(y).max() < 0.999
            bad += not ok
            spec = np.abs(np.fft.rfft(y)) ** 2
            f = np.fft.rfftfreq(len(y), 1 / SR)
            print(f"{'ok ' if ok else 'BAD'} {name:12s} {len(y) / SR:4.2f} s  rms {20 * np.log10(np.sqrt(np.mean(y ** 2))):5.1f} dB  peak {np.abs(y).max():.2f}  over 300 Hz {100 * spec[f > 300].sum() / spec.sum():.0f}%"
                  + (f"  seam {seam:.4f} (biggest normal step {np.percentile(step, 99.9):.4f})" if name not in SHOTS else ""))
    print("written:", sum(p.stat().st_size for p in OUT.glob("*.ogg")) // 1024, "KB", "" if not bad else f"{bad} BAD")
    sys.exit(1 if bad else 0)
