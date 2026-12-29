"""Stonewater's sea sounds, made from scratch (numpy; no recordings): the surf on the Saltwind Shore, the quieter
water of the salt marsh, three gull cries and a seal's bark. Writes games/wolf_pack/sfx/*.ogg (mono, 32 kHz).

    python tools/wolf_pack_sounds.py            all of them
    python tools/wolf_pack_sounds.py --check    also measures loudness and every loop's seam

The filters, the writer and the checks are those of tools/road_rage_sounds.py. Every loop is built on a circle
(circular filters, wave times taken modulo the loop's length), so its end runs into its start without a click.
scripts/games/wolf_pack/wolf_pack_game.gd plays them (_update_sea_sound): the surf by the distance to the waterline.
"""
import sys
from pathlib import Path

import numpy as np

import road_rage_sounds as rr
from road_rage_sounds import SR, band, bump, fade, highpass, lowpass, norm, slow

rng = np.random.default_rng(20261229)
rr.rng = np.random.default_rng(20261230)
OUT = Path(__file__).resolve().parent.parent / "games/wolf_pack/sfx"
rr.OUT = OUT


def _circ(t, t0, length):
    """Time since t0 on a loop of `length` seconds, from -length/2 to +length/2."""
    return (t - t0 + length / 2) % length - length / 2


def surf(secs, rms):
    """Waves on a beach: each one gathers (a low rumble), breaks (a broad crash) and runs up the sand and back (a
    long hiss that thins out). Five waves of different sizes, unevenly spaced, over a far-off steady roar."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    far = band(rng.standard_normal(n), lambda f: lowpass(f, 700, 1) * highpass(f, 70)) * (0.8 + 0.2 * slow(n, 0.4))
    x = 0.55 * far / np.sqrt(np.mean(far ** 2))
    # (when it breaks, how big, how long its hiss lasts)
    for t0, size, tail in ((1.2, 1.0, 3.2), (6.9, 0.62, 2.4), (11.0, 0.85, 3.0), (16.3, 0.5, 2.0), (20.1, 0.74, 2.7)):
        d = _circ(t, t0, secs)
        gather = np.where(d < 0, np.exp(d / 1.5), np.exp(-d / 0.5))
        crash = np.where(d < 0, np.exp(d / 0.12), np.exp(-d / (0.9 + 0.5 * size)))
        hiss = np.where(d < 0, 0.0, (1 - np.exp(-d / 0.45)) * np.exp(-d / tail))
        low = band(rng.standard_normal(n), lambda f: lowpass(f, 300, 2) * highpass(f, 55))
        mid = band(rng.standard_normal(n), lambda f: bump(f, 800, 600) + 0.6 * bump(f, 2400, 1500))
        high = band(rng.standard_normal(n), lambda f: highpass(f, 2200, 2) * lowpass(f, 9000, 2))
        low, mid, high = (v / np.sqrt(np.mean(v ** 2)) for v in (low, mid, high))
        # the hiss fizzes: small bubbles bursting make it flicker rather than hold steady
        fizz = 0.75 + 0.25 * slow(n, 9.0)
        x += size * (1.5 * low * gather + 1.25 * mid * crash + 0.8 * high * hiss * fizz)
    return norm(x, rms)


def marsh(secs, rms):
    """Still water among the rushes: wind in the reeds, small waves lapping the mud, now and then a drip."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    reeds = band(rng.standard_normal(n), lambda f: bump(f, 3200, 1600) * highpass(f, 900)) * (0.55 + 0.45 * slow(n, 0.6)) ** 2
    x = 0.7 * reeds / np.sqrt(np.mean(reeds ** 2))
    wash = band(rng.standard_normal(n), lambda f: bump(f, 520, 300) * highpass(f, 120))
    wash /= np.sqrt(np.mean(wash ** 2))
    laps = np.zeros(n)
    at = 0.4
    while at < secs - 0.2:                     # a lap every second or two: a soft swell of low noise
        d = _circ(t, at, secs)
        laps += rng.uniform(0.5, 1.0) * np.where(d < 0, np.exp(d / 0.09), np.exp(-d / rng.uniform(0.25, 0.45)))
        at += rng.uniform(1.1, 2.1)
    x += 2.2 * wash * laps
    drips = np.zeros(n)
    for _ in range(int(secs * 0.5)):          # a drip: a short plop whose pitch rises as the bubble closes
        d = _circ(t, rng.uniform(0, secs), secs)
        f0 = rng.uniform(420, 760)
        drips += rng.uniform(0.4, 1.0) * np.sin(2 * np.pi * f0 * d * (1 + 0.9 * np.clip(d, 0, 0.2))) * np.where(d < 0, 0.0, np.exp(-d / rng.uniform(0.025, 0.05)))
    x += 0.12 * drips / (np.sqrt(np.mean(drips ** 2)) + 1e-9)
    return norm(x, rms)


def _voice(freq, amp, formants, rough=0.0):
    """A bird's or beast's voice: a buzzing reed (many harmonics) at `freq` Hz per sample, shaped by formants
    [(centre, width, gain)]. `rough` shakes the pitch a little, as a hoarse throat does."""
    n = len(freq)
    if rough:
        freq = freq * (1 + rough * band(rng.standard_normal(n), lambda f: (f > 20) * lowpass(f, 140)) / 3)
    ph = 2 * np.pi * np.cumsum(freq) / SR
    x = np.zeros(n)
    top = float(freq.max())
    k = 1
    while k * top < SR * 0.42 and k <= 24:
        x += np.sin(k * ph) / k ** 0.8
        k += 1
    x *= amp
    pad = np.concatenate([x, np.zeros(SR // 4)])      # room for the filter's ring, so it does not wrap round
    y = band(pad, lambda f: sum(g * bump(f, c, w) for c, w, g in formants) * highpass(f, 250))
    return y[:n + SR // 8]


def gull(notes, rms, far=0.0):
    """A gull's call: `notes` = [(start s, length s, top Hz, how far it falls 0..1)]. Each note jumps up fast and
    slides down, nasal and a little hoarse. `far` 0..1 dulls it and adds the echo off the water."""
    total = max(s + ln for s, ln, _, _ in notes) + 0.45
    out = np.zeros(int(total * SR))
    for start, ln, top, fall in notes:
        m = int(ln * SR)
        u = np.arange(m) / m
        pitch = top * (0.72 + 0.28 * np.minimum(u / 0.12, 1.0)) * (1 - fall * np.maximum(u - 0.12, 0) ** 1.3)
        amp = np.minimum(u / 0.06, 1.0) * np.exp(-u * 1.1) * np.minimum((1 - u) / 0.18, 1.0)
        y = _voice(pitch, amp, [(1350, 420, 0.7), (2500, 520, 1.0), (3700, 700, 0.55)], rough=0.035)
        i = int(start * SR)
        out[i:i + len(y)] += y[:len(out) - i]
    if far:
        out = band(out, lambda f: lowpass(f, 5200 - 2400 * far, 1))
        k = int(0.19 * SR)
        out[k:] += 0.22 * far * out[:-k]
    return fade(norm(out, rms), 0.002, 0.2)


def gull_long():
    """The long call: a few slow notes, then a run of quick ones that winds down."""
    notes, at = [], 0.0
    for i, (ln, gap, top) in enumerate([(0.42, 0.16, 1150), (0.36, 0.12, 1220), (0.24, 0.07, 1300), (0.2, 0.06, 1320),
                                        (0.2, 0.06, 1300), (0.2, 0.07, 1260), (0.22, 0.09, 1200), (0.3, 0.0, 1120)]):
        notes.append((at, ln, top * (1 + 0.02 * rng.standard_normal()), 0.3 if i < 2 else 0.22))
        at += ln + gap
    return gull(notes, -20, 0.5)


def gull_mew():
    """One long falling cry."""
    return gull([(0.0, 0.85, 1250, 0.42)], -21, 0.7)


def gull_pair():
    """Two birds answering each other, the second further off."""
    a = gull([(0.0, 0.34, 1280, 0.3), (0.5, 0.4, 1200, 0.34)], -20, 0.4)
    b = gull([(0.0, 0.3, 1420, 0.28), (0.42, 0.3, 1380, 0.3)], -26, 1.0)
    out = np.zeros(len(a) + int(0.9 * SR))
    out[:len(a)] += a
    k = int(1.0 * SR)
    out[k:k + len(b)] += b[:len(out) - k]
    return fade(out, 0.002, 0.2)


def seal_bark():
    """A seal on the sand: two short hoarse barks, low and throaty."""
    out = np.zeros(int(1.1 * SR))
    for start, ln, top in ((0.0, 0.26, 330), (0.42, 0.3, 300)):
        m = int(ln * SR)
        u = np.arange(m) / m
        pitch = top * (0.8 + 0.2 * np.minimum(u / 0.15, 1.0)) * (1 - 0.3 * u ** 1.5)
        amp = np.minimum(u / 0.05, 1.0) * np.exp(-u * 1.6) * np.minimum((1 - u) / 0.2, 1.0)
        y = _voice(pitch, amp, [(620, 260, 1.0), (1250, 380, 0.8), (2300, 600, 0.3)], rough=0.12)
        breath = band(rng.standard_normal(len(y)), lambda f: bump(f, 900, 500)) * np.interp(np.arange(len(y)), np.arange(m), amp, right=0.0)
        y = y / (np.abs(y).max() + 1e-9) + 0.25 * breath / (np.abs(breath).max() + 1e-9)
        i = int(start * SR)
        out[i:i + len(y)] += y[:len(out) - i]
    return fade(norm(out, -19), 0.002, 0.15)


LOOPS = {"surf": lambda: surf(24.0, -20), "marsh": lambda: marsh(12.0, -24)}
SHOTS = {"gull_1": gull_long, "gull_2": gull_mew, "gull_3": gull_pair, "seal_bark": seal_bark}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    bad = 0
    for name, make in {**LOOPS, **SHOTS}.items():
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
            print(f"{'ok ' if ok else 'BAD'} {name:10s} {len(y) / SR:5.2f} s  rms {20 * np.log10(np.sqrt(np.mean(y ** 2))):5.1f} dB  peak {np.abs(y).max():.2f}"
                  f"  loudest at {f[np.argmax(spec)]:.0f} Hz  over 1 kHz {100 * spec[f > 1000].sum() / spec.sum():.0f}%"
                  + (f"  seam {seam:.4f} (biggest normal step {np.percentile(step, 99.9):.4f})" if name not in SHOTS else ""))
    print("written:", sum(p.stat().st_size for p in OUT.glob("*.ogg")) // 1024, "KB", "" if not bad else f"{bad} BAD")
    sys.exit(1 if bad else 0)
