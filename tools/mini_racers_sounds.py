"""Mini Racers' own sounds, made from scratch (numpy; no recordings): a small buzzing engine at five states, tyres on
floorboards, and what lives in a big house: a cat's yowl and hiss, a spider's screech, a spring, a splat, a wind-up
key, soda, a whoosh, an ant's squeak. Writes games/mini_racers/sfx/*.ogg (mono, 32 kHz).

    python tools/mini_racers_sounds.py            all of them
    python tools/mini_racers_sounds.py splash slip     only the ones named
    python tools/mini_racers_sounds.py --check    also measures loudness and every loop's seam

The makers of engines, tyres, wind, nitro and bubbles are Road Rage's (tools/road_rage_sounds.py), fed other numbers:
REF in scripts/games/mini_racers/mini_racers_audio.gd = the firing frequencies here.
"""
import sys
from pathlib import Path

import numpy as np

import road_rage_sounds as rr
from road_rage_sounds import SR, band, bump, engine, fade, gravel, highpass, lowpass, norm, slow, squeal, swept, wind

rr.OUT = Path(__file__).resolve().parent.parent / "games/mini_racers/sfx"
rng = rr.rng


def ax(secs):
    n = int(secs * SR)
    return n, np.arange(n) / SR


def throat(note, breath, forms, n):
    """A voice: a buzz at `note` Hz (one value per sample) through moving formants. forms = [(Hz curve, width, gain)]."""
    ph = np.cumsum(note) / SR
    src = 2 * (ph % 1) - 1 + breath * rng.standard_normal(n)
    out = np.zeros(n)
    size, hop = 1024, 256
    win = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / SR)
    pad = np.concatenate([src, np.zeros(size)])
    acc = np.zeros(n + size)
    for at in range(0, n, hop):
        c = sum(g * bump(f, fc[min(at, n - 1)], w) for fc, w, g in forms) + 0.03
        acc[at:at + size] += np.fft.irfft(np.fft.rfft(pad[at:at + size] * win) * c * highpass(f, 120), size) * win
    out = acc[:n]
    return out / np.abs(out).max()


def meow():
    """An annoyed cat the size of a bus: a yowl that slides up and falls, then a hiss."""
    n, t = ax(1.15)
    u = t / t[-1]
    note = np.interp(u, [0, .18, .45, .7, 1], [330, 560, 610, 430, 300]) * (1 + 0.02 * np.sin(2 * np.pi * 27 * t))
    f1 = np.interp(u, [0, .25, .6, 1], [420, 950, 900, 450])
    f2 = np.interp(u, [0, .25, .6, 1], [2300, 1800, 1400, 900])
    v = throat(note, 0.25, [(f1, 130, 1.0), (f2, 220, 0.8), (np.full(n, 3300.0), 400, 0.35)], n) * np.interp(u, [0, .08, .5, .72, 1], [0, 1, .9, .3, 0])
    hiss = band(rng.standard_normal(n), lambda f: bump(f, 4200, 1800) + 0.4 * bump(f, 1800, 700))
    hiss /= np.abs(hiss).max()
    return fade(norm(v + 0.75 * hiss * np.interp(u, [0, .5, .62, .85, 1], [0, 0, 1, .7, 0]), -15), 0.01, 0.1)


def woof():
    """A dog as big as a house: two barks, felt as much as heard."""
    n, t = ax(0.85)
    x = np.zeros(n)
    for t0, g in ((0.0, 1.0), (0.36, 0.85)):
        on = t >= t0
        w = np.maximum(t - t0, 0)
        note = 95 + 150 * np.exp(-((w - 0.05) / 0.06) ** 2)
        v = throat(note, 0.9, [(np.full(n, 480.0), 160, 1.0), (np.full(n, 1050.0), 260, 0.7), (np.full(n, 2300.0), 500, 0.25)], n)
        x += on * g * (v * np.minimum(w * 60, 1) * np.exp(-w * 12) + 0.5 * np.sin(2 * np.pi * np.cumsum(60 + 90 * np.exp(-w * 20)) / SR) * np.exp(-w * 14))
    return fade(norm(x, -14), 0.002, 0.15)


def screech():
    """The spider: high strings bowed together that bend upward, over a rattle of legs."""
    n, t = ax(1.3)
    x = np.zeros(n)
    for k, f0 in enumerate((1180, 1251, 1405, 1690, 1772)):
        bend = f0 * (1 + 0.22 * np.minimum(t / 0.25, 1) + 0.03 * np.sin(2 * np.pi * (7 + k) * t))
        ph = np.cumsum(bend) / SR
        x += (2 * (ph % 1) - 1) * (0.7 + 0.3 * np.sin(2 * np.pi * 31 * t + k))
    x = band(x, lambda f: highpass(f, 800) * lowpass(f, 6500))
    x /= np.abs(x).max()
    legs = np.zeros(n)
    for k in range(46):
        at = int(rng.uniform(0.02, 1.0) * SR)
        m = int(0.006 * SR)
        legs[at:at + m] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.2)) * rng.uniform(0.3, 1)
    thud = np.sin(2 * np.pi * np.cumsum(45 + 80 * np.exp(-t * 18)) / SR) * np.exp(-t * 6)
    return fade(norm(x * np.exp(-t * 2.6) + 0.5 * legs + 0.9 * thud, -14), 0.002, 0.4)


def boing():
    n, t = ax(0.6)
    wob = 1 + 0.32 * np.sin(2 * np.pi * 13 * t) * np.exp(-t * 3)
    ph = 2 * np.pi * np.cumsum((190 + 260 * t) * wob) / SR
    return fade(norm((np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)) * np.exp(-t * 5.5), -16), 0.002, 0.2)


def splat():
    n, t = ax(0.45)
    wet = swept(n, 2400, 260, 1.4, lambda u: np.minimum(u * 2.4, 1))
    slap = band(rng.standard_normal(n), lambda f: bump(f, 900, 600))
    slap /= np.abs(slap).max()
    x = wet * np.exp(-t * 11) + slap * np.exp(-t * 60) + 0.8 * np.sin(2 * np.pi * np.cumsum(70 + 150 * np.exp(-t * 30)) / SR) * np.exp(-t * 18)
    return fade(norm(x, -15), 0.001, 0.15)


def squash():
    """An ant bowled over: a short squeak and a click of legs. (It gets up again.)"""
    n, t = ax(0.28)
    ph = 2 * np.pi * np.cumsum(1500 + 1100 * np.sin(np.pi * np.minimum(t / 0.2, 1))) / SR
    click = rng.standard_normal(n) * np.exp(-t * 130)
    return fade(norm(np.sin(ph) * np.exp(-t * 14) + 0.5 * click, -20), 0.002, 0.08)


def whoosh():
    n, t = ax(0.5)
    return fade(norm(swept(n, 300, 1700, 1.2, lambda u: np.sin(np.pi * u)) * np.sin(np.pi * t / t[-1]) ** 1.3, -20), 0.02, 0.15)


def growl():
    """The cat, deep in its chest: a slow rattle of the throat that swells, teeth bared at the end."""
    n, t = ax(1.35)
    note = 62 + 26 * np.sin(np.pi * t / t[-1]) + 3 * np.sin(2 * np.pi * 5 * t)
    x = throat(note, 0.55, [(np.full(n, 330.0), 170, 1.0), (np.full(n, 860.0), 260, 0.55), (np.full(n, 2300.0), 700, 0.22)], n)
    x *= 0.55 + 0.45 * np.abs(np.sin(np.pi * 23 * t + 1.5 * np.sin(2 * np.pi * 3 * t)))
    hiss = band(rng.standard_normal(n), lambda f: bump(f, 5200, 1900))
    hiss /= np.abs(hiss).max()
    swell = np.minimum(t / 0.35, 1) * np.minimum((t[-1] - t) / 0.35, 1)
    return fade(norm((x + 0.22 * hiss * (t > 0.7) * np.minimum((t - 0.7).clip(0) * 4, 1)) * swell, -15), 0.02, 0.2)


def chomp():
    """Teeth meeting on tin, a second bite, and down it goes."""
    n, t = ax(1.05)
    x = np.zeros(n)
    for at, g in ((0.0, 1.0), (0.22, 0.7)):
        w = (t - at).clip(0)
        on = t >= at
        crack = band(rng.standard_normal(n) * np.exp(-w * 70) * on, lambda f: bump(f, 2600, 1500) + 0.5 * bump(f, 700, 300))
        x += g * crack / np.abs(crack).max()
        x += g * on * 0.8 * np.sin(2 * np.pi * np.cumsum(70 + 130 * np.exp(-w * 30)) / SR) * np.exp(-w * 20)
        for f0 in (1310, 2090, 3370):
            x += g * on * 0.10 * np.sin(2 * np.pi * f0 * w) * np.exp(-w * 22)
    w = (t - 0.55).clip(0)
    gulp_ = np.sin(2 * np.pi * np.cumsum(210 - 120 * np.minimum(w / 0.12, 1) + 190 * ((w - 0.14) / 0.12).clip(0, 1)) / SR)
    x += 0.9 * gulp_ * (t >= 0.55) * np.minimum(w * 60, 1) * np.exp(-((w - 0.12) / 0.11) ** 2)
    return fade(norm(x, -15), 0.001, 0.12)


def paws():
    """Two big soft feet landing, one just after the other."""
    n, t = ax(0.34)
    x = np.zeros(n)
    for at, g in ((0.0, 1.0), (0.085, 0.75)):
        w = (t - at).clip(0)
        on = t >= at
        pad = band(rng.standard_normal(n) * np.exp(-w * 45) * on, lambda f: bump(f, 260, 180))
        x += g * (on * np.sin(2 * np.pi * np.cumsum(44 + 70 * np.exp(-w * 35)) / SR) * np.exp(-w * 17) + 0.35 * pad / np.abs(pad).max())
    return fade(norm(x, -17), 0.002, 0.08)


def hiss():
    """The spider close by: a dry breath through its fangs and the ticking of eight feet."""
    n, t = ax(1.5)
    x = band(rng.standard_normal(n), lambda f: bump(f, 6800, 2600) + 0.35 * bump(f, 3100, 900))
    x /= np.abs(x).max()
    x *= np.minimum(t / 0.08, 1) * (0.65 + 0.35 * np.sin(2 * np.pi * 38 * t)) * np.exp(-t * 1.7)
    for k in range(34):
        at = int((0.05 + 0.041 * k + rng.uniform(-0.01, 0.01)) * SR)
        m = int(0.009 * SR)
        c = np.arange(m) / SR
        if at + m < n:
            x[at:at + m] += (np.sin(2 * np.pi * rng.uniform(1900, 3600) * c) + 0.5 * rng.standard_normal(m)) * np.exp(-c * 700) * rng.uniform(0.25, 0.6)
    return fade(norm(x, -18), 0.004, 0.3)


def splash():
    """A wheel into a puddle of juice: a slap, a spray, a few drops falling back."""
    n, t = ax(0.95)
    x = swept(n, 2600, 700, 1.1, lambda u: np.exp(-u * 7)) * np.minimum(t / 0.004, 1)
    x = x / np.abs(x).max() + 0.7 * np.sin(2 * np.pi * np.cumsum(70 + 160 * np.exp(-t * 30)) / SR) * np.exp(-t * 18)
    for k in range(11):
        at, f0 = rng.uniform(0.16, 0.75), rng.uniform(500, 1500)
        w = np.maximum(t - at, 0)
        x += (t >= at) * 0.28 * np.sin(2 * np.pi * (f0 * w + 2600 * w * w)) * np.exp(-w * 55)
    return fade(norm(x, -16), 0.001, 0.1)


def slip():
    """Small tyres that have lost the ground: a wet squeak that swings up and down."""
    n, t = ax(0.8)
    f0 = 900 + 260 * np.sin(2 * np.pi * 3.1 * t) + 90 * np.sin(2 * np.pi * 23 * t)
    ph = np.cumsum(f0) / SR
    x = 0.6 * np.sin(2 * np.pi * ph) + 0.3 * np.sin(4 * np.pi * ph) + 0.15 * np.sin(6 * np.pi * ph)
    x = x * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * t)) + 0.5 * band(rng.standard_normal(n), lambda f: bump(f, 2400, 900)) * 3
    return fade(norm(x * np.exp(-t * 2.4), -19), 0.01, 0.2)


def tumble():
    """A heap comes loose: thuds on wood, quicker and quicker, rolling away."""
    n, t = ax(1.3)
    x = np.zeros(n)
    at, gap = 0.0, 0.24
    while at < 1.1:
        w = np.maximum(t - at, 0)
        f0 = rng.uniform(85, 150)
        x += (t >= at) * (1 - at / 1.5) * (np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.6 * np.exp(-w * 60))) / SR) * np.exp(-w * 26) + 0.12 * rng.standard_normal(n) * np.exp(-w * 160))
        at += gap
        gap = max(0.055, gap * 0.82)
    return fade(norm(x, -16), 0.001, 0.25)


def chuff():
    """One breath of the toy train."""
    n, t = ax(0.34)
    x = band(rng.standard_normal(n), lambda f: bump(f, 900, 500) + 0.5 * bump(f, 260, 120))
    return fade(norm(x * np.minimum(t / 0.02, 1) * np.exp(-t * 11), -18), 0.002, 0.08)


def roar():
    """The cat behind you, mouth open: a yowl an octave too low over a growl."""
    n, t = ax(1.6)
    u = t / t[-1]
    note = np.interp(u, [0, .15, .4, .75, 1], [90, 190, 235, 150, 80]) * (1 + 0.05 * np.sin(2 * np.pi * 24 * t))
    f1 = np.interp(u, [0, .2, .6, 1], [380, 820, 760, 380])
    v = throat(note, 0.8, [(f1, 150, 1.0), (f1 * 1.9, 260, 0.7), (np.full(n, 2900.0), 600, 0.35)], n)
    deep = np.sin(2 * np.pi * np.cumsum(note / 2) / SR) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t))
    return fade(norm((v + 0.45 * deep) * np.interp(u, [0, .08, .6, 1], [0, 1, .85, 0]), -12), 0.01, 0.2)


def hoover(secs=2.0):
    """The robot vacuum, as a loop: a motor's whine over rushing air."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    x = sum(g * np.sin(2 * np.pi * f0 * t + p) for f0, g, p in ((120, .5, 0), (240, .35, 1), (361, .22, 2), (720, .16, .5), (1440.5, .1, 1.5)))
    x += 2.2 * band(rng.standard_normal(n), lambda f: bump(f, 1100, 900) * highpass(f, 200))
    return norm(x * (1 + 0.06 * slow(n, 2.0)), -19)


rr.LOOPS = {
    "engine_idle": lambda: engine(46, 2.2, 0.15, 0.12, -19),
    "engine_low": lambda: engine(92, 1.8, 0.55, 0.07, -17),
    "engine_mid": lambda: engine(160, 1.6, 0.8, 0.05, -17),
    "engine_high": lambda: engine(270, 1.4, 0.95, 0.04, -17),
    "engine_off": lambda: engine(140, 1.6, 0.05, 0.15, -18),
    "tyre_squeal": lambda: squeal(2.0, 1080, -19),
    "gravel": lambda: gravel(2.0, -18),
    "wind": lambda: wind(3.0, -20),
    "hoover": hoover,
}
rr.SHOTS = {"nitro": rr.nitro, "backfire_1": lambda: rr.backfire(0), 
            "meow": meow, "woof": woof, "screech": screech, "boing": boing, "splat": splat, "squash": squash, "whoosh": whoosh, "growl": growl, "chomp": chomp, "paws": paws, "hiss": hiss,
            "splash": splash, "slip": slip, "tumble": tumble, "chuff": chuff, "roar": roar}
rr.LATER = {"crowd_cheer": rr.crowd_cheer}

if __name__ == "__main__":
    rr.OUT.mkdir(parents=True, exist_ok=True)
    bad = 0
    only = [a for a in sys.argv[1:] if not a.startswith("-")]      # names: only those (the others keep the files they have)
    for name, make in {**rr.LOOPS, **rr.SHOTS, **rr.LATER}.items():
        if only and name not in only:
            continue
        x = make()
        rr.write(name, x)
        if "--check" in sys.argv:
            y = rr.read(name)
            loop = name in rr.LOOPS or name in rr.LATER
            step = np.percentile(np.abs(np.diff(y)), 99.9)
            ok = np.abs(y).max() < 0.999 and (not loop or (len(y) == len(x) and abs(y[0] - y[-1]) <= step * 1.3))
            bad += not ok
            print("ok " if ok else "BAD", f"{name:12s} {len(y) / SR:4.2f} s  rms {20 * np.log10(np.sqrt(np.mean(y ** 2))):5.1f} dB  peak {np.abs(y).max():.2f}")
    print("written:", sum(f.stat().st_size for f in rr.OUT.glob("*.ogg")) // 1024, "KB", f"{bad} BAD" if bad else "")
    sys.exit(1 if bad else 0)
