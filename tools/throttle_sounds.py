"""Throttle's bike sounds, made from scratch (numpy; no recordings): a big single-cylinder engine at five states,
dirt under the tyres, mud, water, wind, a skidding wheel, the clatter over rocks, the crowd at the fence, and the splash,
whoosh, thump, crash, brush, thud, nitro, backfire, the crowd's cheer, the start lights and the checkpoint chime. Writes
games/throttle/sfx/*.ogg (mono, 32 kHz).

    python tools/throttle_sounds.py            all of them
    python tools/throttle_sounds.py --check    also measures loudness and every loop's seam

The filters, the loop maker and the checks are those of tools/road_rage_sounds.py. One cylinder fires once every two
turns, so its note is far lower than a car's: the thump between bangs is what makes it a dirt bike.
scripts/games/throttle/throttle_audio.gd plays and mixes them: REF there = the firing frequencies here.
"""
import sys
from pathlib import Path

import numpy as np

import road_rage_sounds as rr
from road_rage_sounds import SR, band, bump, fade, highpass, lowpass, norm, slow, swept

rng = np.random.default_rng(20261227)
rr.rng = np.random.default_rng(20261228)
OUT = Path(__file__).resolve().parent.parent / "games/throttle/sfx"
rr.OUT = OUT


def thumper(fire_hz, secs, load, rough, rms):
    """One cylinder: a hard bang, the pipe ringing after it, then nothing until the next one."""
    fires = int(round(fire_hz * secs))
    n = int(round(fires * SR / fire_hz))
    per = n / fires
    x = np.zeros(n)
    env = np.zeros(n)
    m = int(min(per * 2.2, SR * 0.09))
    t = np.arange(m) / SR
    # the bang (sharper with an open throttle) and the exhaust answering it a moment later
    bang = np.exp(-t * (260 + 240 * load)) * np.minimum(t * SR / (14 - 8 * load), 1)
    bang = bang - 0.55 * np.exp(-((t - 0.0065) / 0.0021) ** 2) + 0.22 * np.exp(-((t - 0.0125) / 0.003) ** 2)
    ring = np.exp(-t * 62) * (np.sin(2 * np.pi * 168 * t) + 0.6 * np.sin(2 * np.pi * 355 * t + 0.7) + (0.25 + 0.5 * load) * np.sin(2 * np.pi * 760 * t + 1.9))
    for k in range(fires):
        at = k * per + rng.normal(0, rough * 0.035) * per
        amp = (1 + rng.normal(0, rough)) * (1.0 if k % 2 == 0 else 0.9)
        idx = (int(at) + np.arange(m)) % n
        x[idx] += amp * (bang + 0.42 * ring)
        env[idx] += amp * np.exp(-t * 95)
    gas = band(rng.standard_normal(n), lambda f: highpass(f, 420) * lowpass(f, 5200)) * env
    x = x / np.sqrt(np.mean(x ** 2)) + (0.28 + 0.75 * load) * gas / np.sqrt(np.mean(gas ** 2) + 1e-9) * 0.5
    x = band(x, lambda f: (0.55 + 1.3 * bump(f, 150, 60) + 1.2 * bump(f, 360, 110) + (0.7 + 1.0 * load) * bump(f, 820, 230)
                           + (0.2 + 1.2 * load) * bump(f, 1750, 480) + 0.6 * load * bump(f, 3000, 700))
             * lowpass(f, 2300 + 3600 * load) * highpass(f, 55) * (np.maximum(f, 90) / 90) ** 0.62)
    x = x / np.sqrt(np.mean(x ** 2))
    x = np.tanh(x * (0.45 + 0.4 * load)) + 0.1 * load * np.tanh(3 * x)
    # the valve gear ticks over it, once a turn
    tick = np.zeros(n)
    for k in range(fires * 2):
        idx = (int((k + 0.31) * per / 2) + np.arange(90)) % n
        tick[idx] += rng.standard_normal(90) * np.exp(-np.arange(90) / 16) * (0.6 + 0.4 * (k % 2))
    tick = band(tick, lambda f: bump(f, 3400, 1300))
    x = x + 0.09 * tick / np.sqrt(np.mean(tick ** 2)) * np.sqrt(np.mean(x ** 2)) * 3
    return norm(band(x, lambda f: highpass(f, 42) * lowpass(f, 8200)), rms)


def dirt(secs, rms):
    """Knobbly tyres clawing at loose ground."""
    x = rr.gravel(secs, rms)
    n = len(x)
    claw = np.zeros(n)
    for k in range(int(secs * 34)):
        m = int(SR * 0.017)
        idx = (int(k * n / int(secs * 34)) + np.arange(m)) % n
        claw[idx] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.3)) * rng.uniform(0.5, 1.0)
    claw = band(claw, lambda f: bump(f, 420, 260) + 0.4 * bump(f, 1700, 800))
    return norm(x / np.sqrt(np.mean(x ** 2)) + 0.8 * claw / np.sqrt(np.mean(claw ** 2)), rms)


def bubbles(secs, count, lo, hi, rms, hiss, body):
    """Wet ground: many short drops whose pitch rises as they close, over a soft wash."""
    n = int(secs * SR)
    x = np.zeros(n)
    for _ in range(int(secs * count)):
        m = int(SR * rng.uniform(0.018, 0.06))
        t = np.arange(m) / SR
        f0 = lo * (hi / lo) ** rng.uniform()
        note = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.8 * t / t[-1])) / SR) * np.sin(np.pi * np.arange(m) / m) ** 1.5
        x[(rng.integers(n) + np.arange(m)) % n] += note * rng.uniform(0.2, 1.0) ** 2
    wash = band(rng.standard_normal(n), lambda f: bump(f, body, body * 0.6) + 0.35 * bump(f, body * 4, body * 2.5))
    return norm(x / np.sqrt(np.mean(x ** 2)) + hiss * wash / np.sqrt(np.mean(wash ** 2)) * (0.8 + 0.2 * slow(n, 8)), rms)


def splash():
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    slap = band(rng.standard_normal(n), lambda f: bump(f, 260, 170)); slap /= np.abs(slap).max()
    spray = swept(n, 3800, 1100, 0.9, lambda u: u)
    drops = np.zeros(n)
    for _ in range(46):
        at = int(SR * (0.12 + 0.8 * rng.uniform() ** 1.4))
        m = int(SR * rng.uniform(0.012, 0.035))
        if at + m < n:
            tt = np.arange(m) / SR
            drops[at:at + m] += np.sin(2 * np.pi * rng.uniform(700, 2300) * tt * (1 + 6 * tt)) * np.sin(np.pi * np.arange(m) / m) * rng.uniform(0.1, 0.5)
    x = 0.9 * slap * np.exp(-t * 13) + 0.85 * spray * np.minimum(t * 40, 1) * np.exp(-t * 5.2) + 0.55 * drops
    return fade(norm(x, -17), 0.002, 0.3)


def whoosh():
    n = int(0.55 * SR)
    u = np.arange(n) / n
    x = swept(n, 420, 1900, 1.4, lambda v: np.sin(np.pi * v) ** 1.2) * np.sin(np.pi * u) ** 2
    return fade(norm(x, -20), 0.02, 0.15)


def land():
    """Two wheels and the springs under them: a thud, the fork's hiss, a rattle of plastic."""
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * np.cumsum(58 + 95 * np.exp(-t * 34)) / SR) * np.exp(-t * 15)
    dirt_ = band(rng.standard_normal(n), lambda f: bump(f, 480, 330)); dirt_ /= np.abs(dirt_).max()
    rattle = band(rng.standard_normal(n), lambda f: bump(f, 2300, 800)); rattle /= np.abs(rattle).max()
    second = np.where(t > 0.045, np.exp(-(t - 0.045) * 22), 0)
    x = thud + 1.1 * dirt_ * np.exp(-t * 20) + 0.7 * dirt_ * second + 0.32 * rattle * np.exp(-t * 26) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t))
    return fade(norm(x, -16), 0.001, 0.15)


def crash():
    n = int(1.3 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for at, amp in ((0.0, 1.0), (0.21, 0.55), (0.46, 0.42), (0.74, 0.24)):      # it tumbles
        u = np.maximum(t - at, 0)
        on = t >= at
        body = band(rng.standard_normal(n), lambda f: bump(f, 330, 220) + 0.35 * bump(f, 1500, 700)); body /= np.abs(body).max()
        ring = sum(g * np.sin(2 * np.pi * f * u + p) * np.exp(-u * d) for f, g, p, d in ((612, .3, 0, 15), (1087, .24, 1, 19), (1733, .16, 2, 24), (2590, .1, 3, 30)))
        x += on * amp * (0.9 * body * np.exp(-u * 17) + np.sin(2 * np.pi * 66 * u) * np.exp(-u * 20) + ring)
    scrape = band(rng.standard_normal(n), lambda f: bump(f, 950, 520)); scrape /= np.abs(scrape).max()
    x += 0.35 * scrape * np.minimum(t * 5, 1) * np.exp(-t * 3.2)
    return fade(norm(x, -16), 0.001, 0.35)


def brush():
    """Along the bales and bushes beside the trail."""
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    x = band(rng.standard_normal(n), lambda f: bump(f, 700, 420) + 0.6 * bump(f, 3100, 1500))
    x *= (0.55 + 0.45 * np.abs(slow(n, 60))) * np.minimum(t * 60, 1) * np.exp(-t * 8)
    return fade(norm(x, -19), 0.003, 0.15)


def _voices(n, count, lo, hi, wobble):
    """Many throats at once: each a band of noise shaped like an open vowel, coming and going on its own. Loops."""
    x = np.zeros(n)
    f = np.fft.rfftfreq(n, 1 / SR)
    for _ in range(count):
        pitch = rng.uniform(lo, hi)
        v = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * (bump(f, pitch, pitch * 0.16) + 0.7 * bump(f, pitch * 1.75, pitch * 0.22) + 0.3 * bump(f, pitch * 3.6, pitch * 0.5)), n)
        x += v / np.sqrt(np.mean(v ** 2)) * (0.55 + 0.45 * slow(n, wobble)) ** 2 * rng.uniform(0.4, 1.0)
    return x


def _claps(n, a_second, seed_gain=1.0):
    x = np.zeros(n)
    for _ in range(int(n / SR * a_second)):
        m = int(SR * rng.uniform(0.006, 0.014))
        x[(rng.integers(n) + np.arange(m)) % n] += rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.28)) * rng.uniform(0.3, 1.0)
    return band(x, lambda f: bump(f, 1500, 700) + 0.5 * bump(f, 3200, 1200)) * seed_gain


def crowd(secs, rms):
    """People along the fence: a murmur of many voices, a few hands clapping, a shout now and then."""
    n = int(secs * SR)
    talk = _voices(n, 46, 380, 900, 3.0)
    claps = _claps(n, 9)
    x = talk / np.sqrt(np.mean(talk ** 2)) + 0.35 * claps / np.sqrt(np.mean(claps ** 2) + 1e-9)
    return norm(band(x, lambda f: highpass(f, 180) * lowpass(f, 5200)), rms)


def cheer():
    """They saw that: the crowd rises, whistles over it, and settles again."""
    n = int(2.6 * SR)
    u = np.arange(n) / n
    swell = np.minimum(u * 7, 1) ** 1.5 * np.exp(-np.maximum(u - 0.3, 0) * 3.4)
    roar = _voices(n, 60, 520, 1250, 5.0)
    roar = roar / np.sqrt(np.mean(roar ** 2))
    claps = _claps(n, 60)
    claps = claps / np.sqrt(np.mean(claps ** 2))
    t = np.arange(n) / SR
    whistle = np.zeros(n)
    for at, f0, f1 in ((0.18, 1900, 2700), (0.62, 2300, 3100), (1.05, 2000, 2500)):
        m = int(0.42 * SR)
        tt = np.arange(m) / SR
        note = np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * (tt / tt[-1]) ** 0.6 + 26 * np.sin(2 * np.pi * 7 * tt)) / SR) * np.sin(np.pi * np.arange(m) / m) ** 0.7
        whistle[int(at * SR):int(at * SR) + m] += note
    x = (roar * (0.75 + 0.25 * np.sin(2 * np.pi * 0.9 * t + 1.0)) + 0.6 * claps + 0.2 * whistle) * swell
    return fade(norm(band(x, lambda f: highpass(f, 200) * lowpass(f, 6500)), -17), 0.01, 0.5)


def beep(hz, secs):
    """The start lights: a horn-like note with a little edge, the last one higher and longer."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * hz * t) + 0.32 * np.sin(2 * np.pi * hz * 2 * t) + 0.16 * np.sin(2 * np.pi * hz * 3 * t + 0.5)
    return fade(norm(x * np.minimum(t * 300, 1), -18), 0.002, min(0.08, secs * 0.4))


def chime():
    """A checkpoint: two bright notes, the second a fourth above the first."""
    n = int(0.62 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for at, hz in ((0.0, 1175.0), (0.11, 1568.0)):
        u = np.maximum(t - at, 0)
        x += (t >= at) * (np.sin(2 * np.pi * hz * u) + 0.4 * np.sin(2 * np.pi * hz * 2.01 * u) + 0.2 * np.sin(2 * np.pi * hz * 3.02 * u)) * np.exp(-u * 9) * np.minimum(u * 500, 1)
    return fade(norm(x, -20), 0.001, 0.2)


def skid(secs, rms):
    """A locked or sliding back wheel ploughing loose ground: a hoarse scrape with the knobs chattering in it."""
    n = int(secs * SR)
    x = band(rng.standard_normal(n), lambda f: bump(f, 620, 380) + 0.7 * bump(f, 1500, 700) + 0.25 * bump(f, 3300, 1300))
    t = np.arange(n) / SR
    chatter = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * round(38 * secs) / secs / 2 * t))
    x = x * chatter * (0.7 + 0.3 * slow(n, 9))
    stones = _claps(n, 40)
    return norm(x / np.sqrt(np.mean(x ** 2)) + 0.3 * stones / np.sqrt(np.mean(stones ** 2)), rms)


def rattle(secs, rms):
    """Rocks under the wheels: the whole bike clatters, plastics, chain and spokes."""
    n = int(secs * SR)
    x = np.zeros(n)
    for _ in range(int(secs * 34)):
        m = int(SR * rng.uniform(0.02, 0.05))
        t = np.arange(m) / SR
        hz = rng.choice((410, 730, 1180, 1900, 2700)) * rng.uniform(0.93, 1.07)
        knock = (np.sin(2 * np.pi * hz * t) + 0.5 * rng.standard_normal(m)) * np.exp(-t * rng.uniform(70, 150))
        x[(rng.integers(n) + np.arange(m)) % n] += knock * rng.uniform(0.3, 1.0)
    low = band(rng.standard_normal(n), lambda f: bump(f, 95, 45)) * (0.6 + 0.4 * slow(n, 14))
    return norm(band(x, lambda f: highpass(f, 250) * lowpass(f, 5200)) / np.sqrt(np.mean(x ** 2)) + 0.5 * low / np.sqrt(np.mean(low ** 2)), rms)


def thud():
    """Into the logs, rocks or snow wall at the edge: a dull blow and what it shakes loose."""
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    blow = np.sin(2 * np.pi * np.cumsum(52 + 120 * np.exp(-t * 42)) / SR) * np.exp(-t * 17)
    crunch = band(rng.standard_normal(n), lambda f: bump(f, 380, 260) + 0.4 * bump(f, 1300, 600)); crunch /= np.abs(crunch).max()
    bits = _claps(n, 70); bits /= np.abs(bits).max() + 1e-9
    x = blow + 0.9 * crunch * np.exp(-t * 24) + 0.3 * bits * np.minimum(t * 30, 1) * np.exp(-t * 9)
    return fade(norm(x, -16), 0.001, 0.15)


LOOPS = {
    # firing frequency = REF in throttle_audio.gd
    "engine_idle": lambda: thumper(16, 2.5, 0.1, 0.17, -19),
    "engine_low": lambda: thumper(31, 2.1, 0.55, 0.09, -17),
    "engine_mid": lambda: thumper(54, 1.9, 0.85, 0.06, -17),
    "engine_high": lambda: thumper(86, 1.6, 1.0, 0.045, -17),
    "engine_off": lambda: thumper(46, 1.9, 0.0, 0.24, -18),
    "dirt": lambda: dirt(2.0, -18),
    "mud": lambda: bubbles(2.4, 60, 120, 420, -18, 0.8, 190),
    "water": lambda: bubbles(2.4, 95, 480, 1900, -18, 1.3, 620),
    "wind": lambda: rr.wind(3.0, -20),
}
SHOTS = {"nitro": rr.nitro, "backfire_1": lambda: rr.backfire(0), "backfire_2": lambda: rr.backfire(1), "backfire_3": lambda: rr.backfire(2),
         "splash": splash, "whoosh": whoosh, "land": land, "crash": crash, "brush": brush}
# pack v4. Made after the ones above, so those come out the same as before (they share one stream of random numbers).
LOOPS_2 = {"crowd": lambda: crowd(4.0, -22), "skid": lambda: skid(1.5, -19), "rattle": lambda: rattle(1.6, -20)}
SHOTS_2 = {"cheer": cheer, "beep": lambda: beep(660.0, 0.2), "beep_go": lambda: beep(1320.0, 0.7), "chime": chime, "thud": thud}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    bad = 0
    shots = {**SHOTS, **SHOTS_2}
    for name, make in {**LOOPS, **SHOTS, **LOOPS_2, **SHOTS_2}.items():
        x = make()
        rr.write(name, x)
        if "--check" in sys.argv:
            y = rr.read(name)
            step = np.abs(np.diff(y))
            seam = abs(y[0] - y[-1])
            ok = (abs(len(y) - len(x)) <= 128 if name in shots else len(y) == len(x)) and (name in shots or seam <= np.percentile(step, 99.9) * 1.3) and np.abs(y).max() < 0.999
            bad += not ok
            spec = np.abs(np.fft.rfft(y)) ** 2
            f = np.fft.rfftfreq(len(y), 1 / SR)
            print(f"{'ok ' if ok else 'BAD'} {name:12s} {len(y) / SR:4.2f} s  rms {20 * np.log10(np.sqrt(np.mean(y ** 2))):5.1f} dB  peak {np.abs(y).max():.2f}  over 300 Hz {100 * spec[f > 300].sum() / spec.sum():.0f}%"
                  + (f"  seam {seam:.4f} (biggest normal step {np.percentile(step, 99.9):.4f})" if name not in shots else ""))
    print("written:", sum(p.stat().st_size for p in OUT.glob("*.ogg")) // 1024, "KB", "" if not bad else f"{bad} BAD")
    sys.exit(1 if bad else 0)
