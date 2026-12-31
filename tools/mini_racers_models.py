"""Mini Racers: sculpts the convertibles, the driver, the giant beasts and the round toys (own work, no library models).

    python tools/mini_racers_models.py [name ...]   -> games/mini_racers/models/parts.bin   (names: only those again)

Shapes are distance functions melted into each other and turned into meshes by surface nets; the helpers are Throttle's
(tools/throttle_models.py). Space: forward = -z, up = +y, in game units (a car is about 3 long; 1 metre of house = 50).
Every corner carries a SLOT; the part's own colours stand in the header, and slots 0-5 are repainted by the game
(mini_racers_cars.gd: MAIN, SECOND, SEAT, SHIRT, CAP, SKIN).

File: b"MRCP", uint32 length of a JSON header {name: [first corner, corners, first index, indices, scale, [colours]]},
then all corners (int16 x y z, int8 nx ny nz, uint8 slot = 10 bytes), then all indices (uint32, counted inside the part).
Kept between runs: games/mini_racers/models/parts.bin itself (a run with names replaces only those).
"""
import json
import struct
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import throttle_models as tm
from throttle_models import ball, box, cap, carve, egg, flip, join, melt, mirror, rx, rz, tube, v

tm.K = 1.0
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games/mini_racers/models/parts.bin"

MAIN, SECOND, SEAT, SHIRT, CAP, SKIN, INK, CHROME, LAMP, TAIL, AMBER, A, B, C, D, E = range(16)
COLS = {MAIN: "2458c8", SECOND: "f4f4f0", SEAT: "b3231d", SHIRT: "e9e4d6", CAP: "d8342a", SKIN: "e8b48c", INK: "1b1b22", CHROME: "ccd2da",
        LAMP: "fff6d8", TAIL: "e0201c", AMBER: "ff9a1e"}
PARTS = {}


def solid(fn, lo, hi, cell, slot):
    return tm.solid(fn, lo, hi, cell, slot)


def both(m):
    return join(m, flip(m))


def put(name, cols, *ms):
    PARTS[name] = (join(*ms), {**COLS, **cols})


def ry(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def at(z, *kv):
    """a smooth curve through (z, value) pairs"""
    k = np.array(kv, float)
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(k[:, 0], k[:, 1], extrapolate=False)(np.clip(z, k[0, 0], k[-1, 0]))


def hull(P, width, low, high, z0, z1, r):
    """a body given by its half width, underside and top along z; r = how round its edges are (share of the half height)"""
    z = P[:, 2]
    w, lo, hi = at(z, *width), at(z, *low), at(z, *high)
    hy = np.maximum((hi - lo) / 2, 0.02)
    rr = np.minimum(r, np.minimum(hy, w) * 0.98)
    qx = np.abs(P[:, 0]) - (w - rr)
    qy = np.abs(P[:, 1] - (lo + hi) / 2) - (hy - rr)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - rr
    end = np.abs(z - (z0 + z1) / 2) - (z1 - z0) / 2
    return -melt(-d, -end, 0.05)


def wells(P, d, wheels, inner):
    M = mirror(P)
    for z, y in wheels:
        c = np.maximum(np.hypot(P[:, 1] - y, P[:, 2] - z) - (y + 0.032), inner - M[:, 0])
        d = carve(d, c, 0.02)
    return d


def wheelbox(size):
    x, y, z0, z1 = size
    return (-x, 0.0, z0), (x, y, z1)


def seats(x, y, z, w=0.2, slot=SEAT):
    back = solid(lambda P: melt(box(P, (x, y + 0.2, z + 0.2), (w, 0.24, 0.05), 0.045, rx(0.16)), box(P, (x, y - 0.02, z), (w, 0.06, 0.2), 0.05), 0.05),
                 (x - w, y - 0.1, z - 0.22), (x + w, y + 0.48, z + 0.34), 0.042, slot)
    return back


def wheel_at(x, y, z, r=0.13):
    ring = [(x + np.cos(a) * r, y + np.sin(a) * r * 0.94, z + np.sin(a) * r * 0.35) for a in np.linspace(0, 2 * np.pi, 15)]
    return join(tube(ring, 0.018, INK, 5), tube([(x - r, y, z), (x + r, y, z)], 0.012, CHROME, 4), tube([(x, y, z), (x, y - 0.1, z - 0.3)], 0.016, INK, 4))


def lamp(x, y, z, r, slot=LAMP, rim=CHROME, tip=0.0):
    f = lambda P: egg(P, (x, y, z), (r, r, r * 0.55))
    s = lambda V, N: np.where(np.hypot(V[:, 0] - x, V[:, 1] - y) < r * 0.8, slot, rim)
    return solid(f, (x - r, y - r, z - r * 0.6), (x + r, y + r, z + r * 0.6), r * 0.32, s)


def screen(rows, name, frame=0.022):
    """a windscreen: the glass (its own see-through part) and its chrome frame"""
    g = tm.plate(rows, 0.012, LAMP, 8, 4)
    PARTS[name] = (g, {**COLS, LAMP: "cfeaf5"})
    top, foot = rows[0], rows[-1]
    line = [foot[0]] + [r[0] for r in rows[::-1][1:]] + top[1:] + [r[-1] for r in rows[1:]]
    P = np.array(line, float)
    fine = [tm._spline(P, u) for u in np.linspace(0, 1, 22)]
    return tube(fine, frame, CHROME, 5)


# ---------- the convertibles ----------
# (each: body sculpted, cockpit cut out, lamps, bumpers, seats, steering wheel; the four wheels are the game's own)

def car_stripe():
    """the star: a mid-sixties roadster: long bonnet, short tail, fat haunches, two stripes, side pipes, a roll hoop"""
    wh = [(-0.98, 0.31), (0.93, 0.33)]
    width = [(-1.56, 0.30), (-1.45, 0.47), (-1.2, 0.60), (-0.6, 0.585), (0.1, 0.56), (0.7, 0.62), (1.1, 0.60), (1.35, 0.50), (1.47, 0.34)]
    low = [(-1.56, 0.33), (-1.4, 0.25), (-1.0, 0.21), (1.0, 0.21), (1.3, 0.30), (1.47, 0.42)]
    high = [(-1.56, 0.52), (-1.42, 0.62), (-1.1, 0.695), (-0.6, 0.735), (-0.25, 0.755), (0.3, 0.72), (0.8, 0.755), (1.15, 0.72), (1.38, 0.64), (1.47, 0.55)]

    def body(P):
        M = mirror(P)
        d = hull(P, width, low, high, -1.56, 1.47, 0.24)
        d = melt(d, egg(M, (0.53, 0.50, -0.98), (0.225, 0.30, 0.52)), 0.13)
        d = melt(d, egg(M, (0.565, 0.53, 0.93), (0.245, 0.335, 0.56)), 0.14)
        d = melt(d, box(P, (0, 0.735, -0.86), (0.17, 0.055, 0.20), 0.05), 0.05)          # the scoop on the bonnet
        d = carve(d, box(P, (0, 0.755, -1.09), (0.125, 0.028, 0.08), 0.02), 0.01)
        d = carve(d, box(P, (0, 0.93, 0.27), (0.43, 0.40, 0.40), 0.13), 0.03)             # the cockpit
        d = carve(d, box(M, (0.62, 0.52, -0.44), (0.09, 0.085, 0.115), 0.02, rx(0.2)), 0.012)   # the vents behind the front wheels
        d = carve(d, box(M, (0.66, 0.56, 0.36), (0.07, 0.06, 0.10), 0.03), 0.02)             # and before the back ones
        return wells(P, d, wh, 0.40)

    def paint(V, N):
        x = np.abs(V[:, 0])
        s = np.full(len(V), MAIN)
        s[(x > 0.055) & (x < 0.205) & (N[:, 1] > -0.35)] = SECOND
        inside = (x < 0.425) & (V[:, 2] > -0.12) & (V[:, 2] < 0.665) & (V[:, 1] < 0.715)
        s[inside & (V[:, 1] > 0.25)] = INK
        for z, y in wh:
            s[(np.hypot(V[:, 1] - y, V[:, 2] - z) < y + 0.044) & (x < 0.70) & ((N[:, 1] * (V[:, 1] - y) + N[:, 2] * (V[:, 2] - z)) < 0)] = INK
        s[(V[:, 1] < 0.24) & (N[:, 1] < -0.3)] = INK
        s[(x > 0.52) & (np.abs(V[:, 1] - 0.52) < 0.085) & (np.abs(V[:, 2] + 0.44) < 0.12) & (np.abs(N[:, 0]) < 0.8)] = INK
        return s
    fit = [both(lamp(0.475, 0.575, -1.455, 0.115)), both(lamp(0.42, 0.42, -1.50, 0.055, AMBER))]
    fit += [both(lamp(0.50, 0.57, 1.465, 0.07, TAIL)), both(lamp(0.34, 0.545, 1.46, 0.05, AMBER))]
    fit.append(tube([(-0.34, 0.33, -1.52), (-0.26, 0.31, -1.60), (0.26, 0.31, -1.60), (0.34, 0.33, -1.52)], 0.030, CHROME, 6))
    fit.append(both(tube([(0.16, 0.31, -1.6), (0.17, 0.42, -1.625), (0.17, 0.5, -1.56)], 0.024, CHROME, 5)))
    fit.append(both(tube([(0.10, 0.36, 1.50), (0.22, 0.37, 1.51), (0.36, 0.40, 1.46), (0.45, 0.44, 1.37)], 0.03, CHROME, 6)))
    fit.append(both(tube([(0.60, 0.42, -0.50), (0.69, 0.33, -0.40), (0.715, 0.27, -0.2), (0.72, 0.265, 0.40), (0.72, 0.27, 0.46)], 0.05, CHROME, 7)))
    fit.append(tube([(-0.40, 0.62, 0.68), (-0.40, 0.93, 0.68), (-0.33, 1.05, 0.675), (-0.15, 1.09, 0.67), (0.15, 1.09, 0.67), (0.33, 1.05, 0.675), (0.40, 0.93, 0.68), (0.40, 0.62, 0.68)], 0.032, CHROME, 7))
    fit.append(screen([[(-0.36, 0.985, 0.0), (0, 1.005, -0.045), (0.36, 0.985, 0.0)], [(-0.44, 0.72, -0.13), (0, 0.74, -0.20), (0.44, 0.72, -0.13)]], "car_stripe_glass"))
    fit += [seats(-0.2, 0.42, 0.32, 0.17), seats(0.2, 0.42, 0.32, 0.17), wheel_at(-0.0, 0.72, 0.05)]
    fit.append(both(tube([(0.47, 0.75, -0.08), (0.55, 0.80, -0.08)], 0.014, CHROME, 4)))
    fit.append(both(solid(lambda P: egg(P, (0.59, 0.82, -0.08), (0.06, 0.045, 0.03)), (0.52, 0.77, -0.12), (0.66, 0.87, -0.04), 0.03, CHROME)))
    # the aerial with its red ball
    fit.append(tube([(0.50, 0.70, 1.05), (0.53, 1.05, 1.10), (0.58, 1.38, 1.20)], 0.010, INK, 4))
    fit.append(solid(lambda P: ball(P, (0.585, 1.42, 1.21), 0.055), (0.52, 1.36, 1.15), (0.65, 1.48, 1.27), 0.034, TAIL))
    # the grille: a part of its own (cut into the body its edge came out torn): dark oval, chrome rim, three thin bars
    face = lambda x, y: -1.604 + 0.62 * x * x + 0.5 * (y - 0.455) ** 2
    oval = [(np.cos(a) * 0.275, 0.455 + np.sin(a) * 0.098) for a in np.linspace(0, 2 * np.pi, 33)]
    grille = [solid(lambda P: egg(P, (0, 0.455, -1.505), (0.325, 0.128, 0.092)), (-0.34, 0.31, -1.61), (0.34, 0.60, -1.40), 0.024, INK),
              tube([(x, y, face(x, y)) for x, y in oval], 0.021, CHROME, 6)]
    for y in (0.405, 0.455, 0.505):
        w = 0.265 * np.sqrt(1 - ((y - 0.455) / 0.098) ** 2)
        grille.append(tube([(x, y, face(x, y) + 0.004) for x in np.linspace(-w, w, 9)], 0.008, CHROME, 4))
    fit += grille
    lo, hi = wheelbox((0.86, 0.9, -1.62, 1.52))
    put("car_stripe", {}, solid(body, lo, hi, 0.050, paint), *fit)
    put("car_stripe~", {}, solid(body, lo, hi, 0.078, paint), *fit[:2], *fit[2:4], fit[7], fit[8], fit[9], fit[10], *grille[:2])


def _car(name, wh, width, low, high, z0, z1, r, more, paint2, fit, winner, cock, cell=0.052, light=0.08):
    """the shared way to build the others: hull + own lumps, cockpit, wells; paint2(x, V, N, s) paints over MAIN"""
    def body(P):
        M = mirror(P)
        d = hull(P, width, low, high, z0, z1, r)
        d = more(P, M, d)
        d = carve(d, box(P, cock[0], cock[1], 0.1), 0.03)
        return wells(P, d, wh, winner)

    def paint(V, N):
        x = np.abs(V[:, 0])
        s = np.full(len(V), MAIN)
        paint2(x, V, N, s)
        c, h = cock[0], cock[1]
        s[(x < h[0] - 0.004) & (np.abs(V[:, 2] - c[2]) < h[2] - 0.004) & (V[:, 1] < at(V[:, 2], *high) - 0.03) & (V[:, 1] > 0.24)] = INK
        for z, y in wh:
            s[(np.hypot(V[:, 1] - y, V[:, 2] - z) < y + 0.044) & ((N[:, 1] * (V[:, 1] - y) + N[:, 2] * (V[:, 2] - z)) < 0)] = INK
        s[(N[:, 1] < -0.45)] = INK
        return s
    lo, hi = (-1.0, 0.05, z0 - 0.12), (1.0, 1.25, z1 + 0.12)
    put(name, {}, solid(body, lo, hi, cell, paint), *fit)
    put(name + "~", {}, solid(body, lo, hi, light, paint), *fit)


def car_bubble():
    """a tiny round fifties runabout"""
    wh = [(-0.80, 0.28), (0.78, 0.28)]
    width = [(-1.22, 0.34), (-1.1, 0.50), (-0.7, 0.60), (0.3, 0.63), (0.9, 0.58), (1.15, 0.46), (1.25, 0.32)]
    low = [(-1.22, 0.34), (-1.0, 0.24), (0.9, 0.24), (1.25, 0.38)]
    high = [(-1.22, 0.55), (-1.05, 0.72), (-0.6, 0.85), (-0.2, 0.90), (0.6, 0.90), (0.95, 0.82), (1.15, 0.68), (1.25, 0.55)]

    def more(P, M, d):
        d = melt(d, egg(M, (0.52, 0.42, -0.80), (0.20, 0.28, 0.42)), 0.1)
        return melt(d, egg(M, (0.54, 0.42, 0.78), (0.20, 0.28, 0.42)), 0.1)

    def paint2(x, V, N, s):
        s[V[:, 1] < 0.50] = SECOND
    fit = [both(lamp(0.40, 0.66, -1.12, 0.12)), both(lamp(0.40, 0.60, 1.18, 0.055, TAIL))]
    fit.append(tube([(-0.50, 0.40, -1.20), (-0.3, 0.36, -1.32), (0.3, 0.36, -1.32), (0.50, 0.40, -1.20)], 0.036, CHROME, 6))
    fit.append(tube([(-0.50, 0.42, 1.18), (-0.3, 0.38, 1.33), (0.3, 0.38, 1.33), (0.50, 0.42, 1.18)], 0.036, CHROME, 6))
    fit.append(tube([(0, 0.88, -0.45), (0, 0.80, -0.92), (0, 0.62, -1.2)], 0.02, CHROME, 5))
    # the folded roof behind the seats
    fit.append(solid(lambda P: melt(cap(P, (-0.44, 0.95, 0.66), (0.44, 0.95, 0.66), 0.075), cap(P, (-0.42, 0.93, 0.80), (0.42, 0.93, 0.80), 0.07), 0.05), (-0.55, 0.84, 0.55), (0.55, 1.05, 0.9), 0.055, SEAT))
    fit.append(screen([[(-0.38, 1.20, -0.22), (0, 1.22, -0.26), (0.38, 1.20, -0.22)], [(-0.50, 0.87, -0.36), (0, 0.89, -0.46), (0.50, 0.87, -0.36)]], "car_bubble_glass"))
    fit += [seats(-0.21, 0.55, 0.28, 0.18), seats(0.21, 0.55, 0.28, 0.18), wheel_at(0.0, 0.90, -0.06)]
    _car("car_bubble", wh, width, low, high, -1.22, 1.25, 0.26, more, paint2, fit, 0.38, ((0, 1.0, 0.16), (0.46, 0.42, 0.42)))


def car_cruiser():
    """a long fifties cruiser with fins"""
    wh = [(-1.05, 0.31), (1.0, 0.31)]
    width = [(-1.68, 0.50), (-1.55, 0.64), (-1.0, 0.68), (0.6, 0.68), (1.3, 0.66), (1.62, 0.60), (1.72, 0.52)]
    low = [(-1.68, 0.30), (-1.4, 0.23), (1.3, 0.23), (1.72, 0.34)]
    high = [(-1.68, 0.60), (-1.5, 0.70), (-1.0, 0.76), (-0.3, 0.80), (0.7, 0.78), (1.4, 0.72), (1.72, 0.62)]

    def more(P, M, d):
        fin = cap(M, (0.60, 0.74, 0.55), (0.62, 0.99, 1.62), 0.05, 0.035)
        fin = melt(fin, cap(M, (0.60, 0.66, 0.6), (0.62, 0.72, 1.66), 0.07), 0.12)
        fin = melt(fin, cap(M, (0.61, 0.72, 1.1), (0.62, 0.90, 1.60), 0.05), 0.1)
        d = melt(d, fin, 0.08)
        d = melt(d, cap(M, (0.56, 0.72, -1.52), (0.60, 0.74, -0.4), 0.10, 0.03), 0.12)
        return carve(d, box(P, (0, 0.50, -1.74), (0.42, 0.085, 0.12), 0.03), 0.02)

    def paint2(x, V, N, s):
        side = (np.abs(N[:, 0]) > 0.6) & (V[:, 1] > 0.40) & (V[:, 1] < 0.40 + 0.20 * np.clip((V[:, 2] + 0.7) / 1.6, 0, 1))
        s[side & (V[:, 2] > -0.65)] = SECOND
        s[(x < 0.41) & (V[:, 2] < -1.6) & (np.abs(V[:, 1] - 0.5) < 0.08)] = INK
    fit = [both(lamp(0.44, 0.62, -1.63, 0.085)), both(lamp(0.60, 0.64, -1.60, 0.07)), both(lamp(0.62, 0.86, 1.70, 0.065, TAIL)), both(lamp(0.62, 0.70, 1.74, 0.05, TAIL))]
    fit.append(tube([(-0.68, 0.36, -1.5), (-0.55, 0.34, -1.76), (0, 0.34, -1.82), (0.55, 0.34, -1.76), (0.68, 0.36, -1.5)], 0.055, CHROME, 7))
    fit.append(tube([(-0.66, 0.38, 1.55), (-0.52, 0.36, 1.80), (0, 0.36, 1.84), (0.52, 0.36, 1.80), (0.66, 0.38, 1.55)], 0.055, CHROME, 7))
    fit.append(both(tube([(0.70, 0.60, -1.45), (0.705, 0.58, -0.4), (0.70, 0.60, 0.4), (0.69, 0.64, 1.5)], 0.016, CHROME, 5)))
    for k in range(5):
        fit.append(tube([(-0.38 + k * 0.19, 0.43, -1.70), (-0.38 + k * 0.19, 0.57, -1.70)], 0.014, CHROME, 4))
    fit.append(solid(lambda P: melt(cap(P, (-0.46, 0.84, 0.80), (0.46, 0.84, 0.80), 0.08), cap(P, (-0.44, 0.82, 0.96), (0.44, 0.82, 0.96), 0.07), 0.06), (-0.6, 0.7, 0.68), (0.6, 0.95, 1.08), 0.055, SECOND))
    fit.append(screen([[(-0.46, 1.09, -0.20), (0, 1.12, -0.28), (0.46, 1.09, -0.20)], [(-0.58, 0.78, -0.34), (0, 0.80, -0.52), (0.58, 0.78, -0.34)]], "car_cruiser_glass"))
    fit += [seats(-0.25, 0.46, 0.20, 0.22), seats(0.25, 0.46, 0.20, 0.22), wheel_at(0.0, 0.80, -0.12)]
    _car("car_cruiser", wh, width, low, high, -1.68, 1.72, 0.18, more, paint2, fit, 0.44, ((0, 0.95, 0.16), (0.52, 0.45, 0.50)))


def car_buggy():
    """a beach buggy: a bathtub on fat wheels, engine out in the open"""
    wh = [(-0.95, 0.38), (0.85, 0.42)]
    width = [(-1.30, 0.22), (-1.15, 0.36), (-0.6, 0.44), (0.5, 0.50), (0.9, 0.44), (1.05, 0.36)]
    low = [(-1.30, 0.46), (-0.9, 0.30), (0.7, 0.28), (1.05, 0.40)]
    high = [(-1.30, 0.58), (-1.1, 0.70), (-0.6, 0.80), (-0.2, 0.83), (0.6, 0.86), (1.05, 0.80)]

    def more(P, M, d):
        for z, y, r in ((-0.95, 0.40, 0.45), (0.85, 0.44, 0.50)):
            ring = np.abs(np.hypot(P[:, 1] - y, P[:, 2] - z) - r) - 0.035
            wing = np.maximum(np.maximum(ring, np.abs(M[:, 0] - 0.60) - 0.20), y + 0.06 - P[:, 1])
            d = melt(d, wing, 0.08)
        return d

    def paint2(x, V, N, s):
        s[(x < 0.13) & (N[:, 1] > 0.2) & (V[:, 2] < -0.2)] = SECOND
    fit = [both(lamp(0.30, 0.86, -0.98, 0.12)), both(lamp(0.40, 0.72, 1.06, 0.05, TAIL))]
    fit.append(both(tube([(0.42, 0.7, 0.72), (0.40, 1.15, 0.62), (0.36, 1.28, 0.45), (0.38, 1.24, -0.2), (0.44, 0.84, -0.42)], 0.032, CHROME, 6)))
    fit.append(tube([(-0.36, 1.28, 0.45), (0.36, 1.28, 0.45)], 0.032, CHROME, 6))
    fit.append(tube([(-0.36, 0.36, -1.16), (-0.3, 0.42, -1.46), (0.3, 0.42, -1.46), (0.36, 0.36, -1.16)], 0.036, CHROME, 6))
    fit.append(solid(lambda P: melt(box(P, (0, 0.62, 1.16), (0.20, 0.13, 0.14), 0.04), cap(P, (-0.30, 0.62, 1.16), (0.30, 0.62, 1.16), 0.085), 0.03), (-0.42, 0.45, 0.98), (0.42, 0.8, 1.34), 0.055, INK))
    fit.append(both(tube([(0.26, 0.56, 1.22), (0.30, 0.58, 1.40), (0.31, 0.80, 1.48)], 0.045, CHROME, 7)))
    fit.append(screen([[(-0.34, 1.10, -0.26), (0, 1.12, -0.30), (0.34, 1.10, -0.26)], [(-0.40, 0.82, -0.36), (0, 0.84, -0.44), (0.40, 0.82, -0.36)]], "car_buggy_glass"))
    fit += [seats(-0.19, 0.48, 0.24, 0.17), seats(0.19, 0.48, 0.24, 0.17), wheel_at(0.0, 0.84, -0.06)]
    _car("car_buggy", wh, width, low, high, -1.30, 1.05, 0.16, more, paint2, fit, 0.50, ((0, 0.98, 0.16), (0.36, 0.46, 0.42)))


def car_scout():
    """a square open field car"""
    wh = [(-0.92, 0.36), (0.90, 0.36)]
    width = [(-1.34, 0.46), (-1.28, 0.48), (-0.3, 0.50), (-0.25, 0.60), (1.25, 0.60), (1.30, 0.58)]
    low = [(-1.34, 0.36), (1.30, 0.36)]
    high = [(-1.34, 0.80), (-1.28, 0.84), (-0.3, 0.90), (-0.2, 0.86), (1.30, 0.84)]

    def more(P, M, d):
        wing = box(M, (0.62, 0.80, -0.94), (0.16, 0.035, 0.42), 0.03)
        wing = melt(wing, box(M, (0.62, 0.68, -0.50), (0.16, 0.14, 0.035), 0.03, rx(-0.3)), 0.05)
        d = melt(d, wing, 0.04)
        d = melt(d, box(M, (0.64, 0.80, 0.90), (0.13, 0.035, 0.45), 0.03), 0.04)
        for k in range(6):
            d = carve(d, box(P, (-0.25 + k * 0.10, 0.62, -1.36), (0.026, 0.13, 0.05), 0.012), 0.008)
        return d

    def paint2(x, V, N, s):
        s[(x < 0.30) & (V[:, 2] < -1.30) & (np.abs(V[:, 1] - 0.62) < 0.13) & (np.abs(N[:, 2]) < 0.8)] = INK
        s[(x < 0.14) & (N[:, 1] > 0.6) & (V[:, 2] < -0.3)] = SECOND
    fit = [both(lamp(0.37, 0.66, -1.35, 0.09)), both(lamp(0.48, 0.70, 1.32, 0.05, TAIL))]
    fit.append(solid(lambda P: box(P, (0, 0.40, -1.46), (0.62, 0.06, 0.05), 0.03), (-0.65, 0.32, -1.53), (0.65, 0.48, -1.40), 0.055, CHROME))
    fit.append(tube([(-0.52, 0.84, 0.66), (-0.50, 1.30, 0.70), (-0.42, 1.38, 0.70), (0.42, 1.38, 0.70), (0.50, 1.30, 0.70), (0.52, 0.84, 0.66)], 0.036, INK, 6))
    spare = [(np.cos(a) * 0.25, 0.70 + np.sin(a) * 0.25, 1.42) for a in np.linspace(0, 2 * np.pi, 17)]
    fit.append(tube(spare, 0.10, INK, 7))
    fit.append(lamp(0, 0.70, 1.40, 0.18, CHROME))
    fit.append(screen([[(-0.46, 1.22, -0.18), (0, 1.22, -0.18), (0.46, 1.22, -0.18)], [(-0.50, 0.88, -0.26), (0, 0.88, -0.26), (0.50, 0.88, -0.26)]], "car_scout_glass", 0.028))
    fit += [seats(-0.24, 0.55, 0.26, 0.19), seats(0.24, 0.55, 0.26, 0.19), wheel_at(0.0, 0.88, -0.02)]
    _car("car_scout", wh, width, low, high, -1.34, 1.30, 0.05, more, paint2, fit, 0.46, ((0, 1.0, 0.36), (0.50, 0.48, 0.52)))


def car_slipper():
    """a bunny slipper on wheels: what the house had lying about"""
    def body(P):
        M = mirror(P)
        d = egg(P, (0, 0.50, -0.70), (0.64, 0.46, 0.82))
        d = melt(d, box(P, (0, 0.44, 0.45), (0.56, 0.24, 0.92), 0.2), 0.25)
        d = carve(d, box(P, (0, 0.95, 0.46), (0.40, 0.42, 0.56), 0.2), 0.08)
        d = melt(d, cap(M, (0.20, 0.86, -0.42), (0.40, 1.02, 0.42), 0.12, 0.085), 0.06)      # the ears, lying back
        d = melt(d, ball(P, (0, 0.52, 1.42), 0.17), 0.06)                                        # the tail
        d = d + 0.010 * np.sin(P[:, 0] * 34) * np.sin(P[:, 1] * 34) * np.sin(P[:, 2] * 34)     # plush
        return wells(P, d, wh, 0.42)
    wh = [(-0.80, 0.31), (0.86, 0.31)]

    def paint(V, N):
        x = np.abs(V[:, 0])
        s = np.full(len(V), MAIN)
        s[(x < 0.40) & (V[:, 1] < 0.66) & (np.abs(V[:, 2] - 0.46) < 0.56) & (V[:, 1] > 0.4)] = SECOND
        s[np.linalg.norm(V - v(0, 0.52, 1.42), axis=1) < 0.21] = SECOND
        for z, y in wh:
            s[(np.hypot(V[:, 1] - y, V[:, 2] - z) < y + 0.044) & ((N[:, 1] * (V[:, 1] - y) + N[:, 2] * (V[:, 2] - z)) < 0)] = INK
        s[V[:, 1] < 0.24] = INK
        return s
    fit = [both(solid(lambda P: ball(P, (0.25, 0.72, -1.30), 0.075), (0.16, 0.63, -1.4), (0.34, 0.81, -1.2), 0.04, INK))]
    fit.append(solid(lambda P: egg(P, (0, 0.60, -1.50), (0.085, 0.06, 0.05)), (-0.1, 0.52, -1.58), (0.1, 0.68, -1.42), 0.04, TAIL))
    for k in (-1, 0, 1):
        fit.append(both(tube([(0.10, 0.55 + k * 0.03, -1.48), (0.48, 0.55 + k * 0.10, -1.50)], 0.010, INK, 4)))
    fit.append(wheel_at(0, 0.88, 0.10))
    put("car_slipper", {}, solid(body, (-0.8, 0.0, -1.65), (0.8, 1.25, 1.7), 0.055, paint), *fit)
    put("car_slipper~", {}, solid(body, (-0.8, 0.0, -1.65), (0.8, 1.25, 1.7), 0.08, paint), *fit)


def driver():
    """a tiny toy driver from the waist up, both hands forward; origin = the seat, 0.9 tall"""
    def body(P):
        M = mirror(P)
        d = melt(egg(P, (0, 0.20, 0.0), (0.17, 0.25, 0.13)), egg(M, (0.12, 0.33, 0.0), (0.09, 0.08, 0.09)), 0.06)
        d = melt(d, cap(M, (0.17, 0.33, -0.01), (0.20, 0.20, -0.14), 0.055, 0.047), 0.03)
        return melt(d, cap(M, (0.20, 0.20, -0.14), (0.10, 0.24, -0.32), 0.047, 0.042), 0.03)
    shirt = solid(body, (-0.3, -0.06, -0.4), (0.3, 0.46, 0.2), 0.036, lambda V, N: np.where(V[:, 2] < -0.27, SKIN, SHIRT))

    def head(P):
        d = melt(egg(P, (0, 0.60, 0), (0.155, 0.165, 0.16)), cap(P, (0, 0.38, 0.01), (0, 0.5, 0), 0.055), 0.03)
        d = melt(d, ball(P, (0, 0.585, -0.165), 0.028), 0.02)
        return melt(d, egg(mirror(P), (0.155, 0.59, 0.01), (0.026, 0.04, 0.03)), 0.015)

    def face(V, N):
        s = np.full(len(V), SKIN)
        s[(V[:, 2] > 0.02) & (V[:, 1] > 0.50) & (np.abs(V[:, 0]) < 0.158)] = A
        return s
    h = solid(head, (-0.2, 0.36, -0.22), (0.2, 0.78, 0.2), 0.032, face)

    def caps(P):
        d = np.maximum(egg(P, (0, 0.625, 0.005), (0.178, 0.185, 0.185)), 0.655 - P[:, 1])
        d = melt(d, np.maximum(egg(P, (0, 0.665, -0.19), (0.13, 0.022, 0.13)), P[:, 2] + 0.10), 0.02)
        return melt(d, ball(P, (0, 0.815, 0), 0.025), 0.01)

    def cp(V, N):
        s = np.full(len(V), CAP)
        a = np.arctan2(V[:, 0], V[:, 2] + 1e-6)
        s[(V[:, 2] > -0.17) & (V[:, 1] > 0.67) & ((np.floor(a / (np.pi / 3) + 10) % 2) == 0)] = SECOND
        return s
    c = solid(caps, (-0.22, 0.62, -0.36), (0.22, 0.86, 0.22), 0.026, cp)
    eyes = both(solid(lambda P: egg(P, (0.058, 0.615, -0.148), (0.022, 0.032, 0.018)), (0.03, 0.57, -0.18), (0.09, 0.66, -0.12), 0.016, INK))
    scarf = solid(lambda P: melt(np.hypot(np.hypot(P[:, 0], P[:, 2]) - 0.085, P[:, 1] - 0.43) - 0.034, cap(P, (0.03, 0.42, 0.1), (0.07, 0.40, 0.34), 0.036, 0.03), 0.02), (-0.14, 0.36, -0.14), (0.14, 0.5, 0.4), 0.028, B)
    put("driver", {A: "5a3a22", B: "ffd23f"}, shirt, h, c, eyes, scarf)


# ---------- beasts ----------

def cat():
    """a huge sitting tabby; the body, the head (origin at its neck), the paw (origin at the shoulder) and the tail (a chain of links)"""
    cols = {MAIN: "e08a3c", SECOND: "fbeedd", A: "b86020", B: "f0a0a0", C: "a8d24a", INK: "1b1b22"}

    def tabby(V, N, white):
        s = np.full(len(V), MAIN)
        wave = np.sin(V[:, 1] * 0.95 + np.sin(V[:, 2] * 0.5) * 1.1 + np.abs(V[:, 0]) * 0.35)
        s[wave > 0.72] = A
        s[white] = SECOND
        return s

    def body(P):
        M = mirror(P)
        d = cap(P, (0, 9.5, 6.0), (0, 21.0, -1.5), 8.6, 5.8)
        d = melt(d, egg(P, (0, 7.6, 7.0), (9.6, 7.8, 9.0)), 4.0)
        d = melt(d, egg(M, (7.4, 6.4, 4.2), (4.6, 6.2, 7.6)), 2.2)                   # haunches
        d = melt(d, cap(M, (6.8, 1.6, 1.0), (7.0, 1.4, -5.0), 1.9, 1.7), 1.2)          # hind paws
        d = melt(d, egg(P, (0, 19.0, -4.0), (5.6, 6.5, 4.2)), 2.6)                       # chest
        return np.maximum(d, -P[:, 1])

    def leg(P):                                                                        # the front leg that stays down (left, x < 0)
        d = cap(P, (-3.6, 16.0, -5.0), (-3.3, 2.2, -6.8), 2.7, 1.9)
        return np.maximum(melt(d, egg(P, (-3.3, 1.5, -7.9), (2.3, 1.7, 2.9)), 1.0), -P[:, 1])
    b = solid(body, (-13.5, 0, -10), (13.5, 28, 17), 0.95, lambda V, N: tabby(V, N, (V[:, 2] < -4.6) & (np.abs(V[:, 0]) < 4.6) | (V[:, 1] < 3.2) & (V[:, 2] < 0)))
    l = solid(leg, (-7, 0, -12), (0, 19, -1), 0.75, lambda V, N: tabby(V, N, V[:, 1] < 4.5))
    put("cat_body", cols, b, l)

    def head(P):
        M = mirror(P)
        d = egg(P, (0, 4.2, -0.8), (6.9, 5.9, 5.9))
        d = melt(d, egg(M, (3.4, 2.4, -4.2), (3.4, 2.7, 2.8)), 1.6)                    # cheeks
        d = melt(d, egg(M, (1.35, 1.75, -6.2), (1.75, 1.35, 1.5)), 0.7)                # muzzle
        ear = np.maximum(cap(M, (4.2, 7.4, 0.0), (5.9, 12.6, 0.4), 3.1, 0.35), -(P[:, 2] + 2.4))
        ear = carve(ear, egg(M, (5.1, 9.2, -2.1), (1.7, 3.0, 1.7)), 0.4)
        return melt(d, ear, 0.8)

    def hp(V, N):
        s = np.full(len(V), MAIN)
        x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]
        s[(y > 6.6) & (z < 2.5) & (y < 9.6) & ((x < 0.55) | ((x > 1.5) & (x < 2.4)))] = A      # the M on the brow
        s[(x > 5.2) & (y < 6.0) & (np.sin(y * 2.6) > 0.55)] = A
        s[(z > 2.5) & (np.sin(y * 1.5) > 0.6)] = A
        s[(y < 2.6 + 0.3 * (3 - x)) & (z < -3.4) & (x < 4.6)] = SECOND
        s[(np.linalg.norm((np.stack([x, y, z], 1) - v(5.1, 9.4, -1.6)) / v(1.5, 2.8, 1.6), axis=1) < 1.0) & (N[:, 2] < 0.1)] = B
        return s
    h = solid(head, (-9.5, -2, -9), (9.5, 14, 6), 0.62, hp)
    eye = solid(lambda P: egg(P, (2.8, 5.0, -5.95), (1.75, 1.85, 1.15)), (0.9, 3.0, -7.3), (4.7, 7.0, -4.6), 0.36, C)
    slit = solid(lambda P: egg(P, (2.7, 5.0, -6.72), (0.48, 1.45, 0.52)), (2.1, 3.4, -7.4), (3.3, 6.6, -6.1), 0.2, INK)
    glint = solid(lambda P: ball(P, (3.15, 5.75, -6.95), 0.27), (2.8, 5.4, -7.3), (3.5, 6.1, -6.6), 0.16, SECOND)
    eye = join(eye, slit, glint)
    nose = solid(lambda P: egg(P, (0, 2.95, -7.0), (0.85, 0.6, 0.6)), (-1, 2.2, -7.8), (1, 3.7, -6.3), 0.3, B)
    wh = [tube([(2.2, 1.8 + k * 0.45, -6.6), (6.0, 1.7 + k * 1.0, -7.4), (9.6, 1.0 + k * 1.7, -6.6)], 0.075, SECOND, 4, 0.02) for k in range(3)]
    put("cat_head", cols, h, both(eye), nose, *[both(w) for w in wh])

    def paw(P):                                                                        # hangs down from the shoulder, 15 long
        d = cap(P, (0, 0, 0), (0.2, -12.8, -1.4), 2.7, 1.95)
        d = melt(d, egg(P, (0.2, -14.0, -2.5), (2.5, 1.9, 3.1)), 1.0)
        for k in (-1, 0, 1):
            d = melt(d, ball(P, (0.2 + k * 1.35, -14.4, -4.7), 1.0), 0.35)
        return d
    p = solid(paw, (-3.5, -17, -6.5), (3.5, 3.2, 3.2), 0.62, lambda V, N: tabby(V, N, V[:, 1] < -10.8))
    claws = [solid(lambda P, k=k: cap(P, (0.2 + k * 1.35, -14.5, -5.4), (0.2 + k * 1.35, -15.4, -6.5), 0.30, 0.06), (-2 + k * 1.35, -15.8, -7), (2.4 + k * 1.35, -14, -5), 0.22, SECOND) for k in (-1, 0, 1)]
    put("cat_paw", cols, p, *claws)
    put("cat_tail", cols, solid(lambda P: cap(P, (0, 0, 0), (0, 0, 4.4), 1.75, 1.65), (-2, -2, -2), (2, 2, 6.4), 0.62, lambda V, N: np.where(np.abs(V[:, 2] - 2.2) < 0.9, A, MAIN)))


def spider():
    """a house spider: body only; its legs are two links each, moved by the game"""
    cols = {MAIN: "4a3528", SECOND: "8a6a4c", A: "2c1d16", INK: "0c0c10", TAIL: "c8281e"}

    def body(P):
        M = mirror(P)
        d = egg(P, (0, 1.0, 4.6), (3.7, 3.4, 4.6))
        d = melt(d, egg(P, (0, 0.3, -1.7), (2.3, 1.7, 2.6)), 0.7)
        d = melt(d, cap(M, (0.75, 0.0, -3.9), (0.75, -1.3, -4.9), 0.75, 0.5), 0.3)
        return d + 0.10 * np.sin(P[:, 0] * 5) * np.sin(P[:, 1] * 5) * np.sin(P[:, 2] * 5)

    def bp(V, N):
        s = np.full(len(V), MAIN)
        x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]
        k = (z - 1.2) % 1.7
        s[(z > 1.0) & (N[:, 1] > 0.1) & (x < 2.0) & (np.abs(k - 0.85 - x * 0.45) < 0.27)] = SECOND
        s[(z < 0.6) & (x < 0.35) & (N[:, 1] > 0.3)] = SECOND
        s[y < -1.0] = A
        return s
    b = solid(body, (-4.4, -3, -6), (4.4, 5, 10), 0.42, bp)
    eyes = []
    for x, y, z, r in ((0.55, 0.95, -4.0, 0.52), (1.45, 1.0, -3.5, 0.34), (0.42, 1.65, -3.45, 0.30), (1.15, 1.7, -3.0, 0.25)):
        eyes.append(both(solid(lambda P, x=x, y=y, z=z, r=r: ball(P, (x, y, z), r), (x - r, y - r, z - r), (x + r, y + r, z + r), r * 0.42, lambda V, N: np.where((N[:, 1] > 0.55) & (N[:, 2] < -0.35), SECOND, TAIL if r > 0.5 else INK))))
    fangs = both(solid(lambda P: cap(P, (0.75, -1.2, -4.9), (0.5, -2.5, -5.0), 0.28, 0.05), (0, -2.8, -5.5), (1.2, -0.8, -4.4), 0.2, INK))
    put("spider_body", cols, b, *eyes, fangs)
    leg = solid(lambda P: cap(P, (0, 0, 0), (0, 1, 0), 0.055, 0.045) + 0.004 * np.sin(P[:, 1] * 40), (-0.08, -0.08, -0.08), (0.08, 1.08, 0.08), 0.036, lambda V, N: np.where((V[:, 1] % 0.5) < 0.13, SECOND, MAIN))
    put("spider_leg", cols, leg)


def _legs(rows, r, slot):
    """insect legs: each row = hip, knee, foot"""
    out = []
    for hip, knee, foot in rows:
        out.append(both(join(tube([hip, knee], r, slot, 5, r * 0.8), tube([knee, foot], r * 0.8, slot, 5, r * 0.35))))
    return out


def insects():
    # the legs' corners go to slot E so the game's shader can make them walk
    ant = {MAIN: "8a2a18", A: "4a140c", E: "5a1a10", INK: "0c0c10"}

    def ab(P):
        d = egg(P, (0, 1.25, 1.75), (0.85, 0.8, 1.15))
        d = melt(d, egg(P, (0, 1.15, 0.2), (0.45, 0.42, 0.75)), 0.2)
        d = melt(d, egg(P, (0, 1.25, -1.15), (0.72, 0.62, 0.72)), 0.16)
        return melt(d, cap(mirror(P), (0.35, 1.05, -1.7), (0.12, 0.92, -2.15), 0.14, 0.05), 0.05)
    a = solid(ab, (-1, 0.3, -2.4), (1, 2.2, 3.0), 0.17, lambda V, N: np.where((V[:, 2] > 0.9) & (np.sin(V[:, 2] * 7) > 0.2), A, MAIN))
    eye = both(solid(lambda P: ball(P, (0.52, 1.42, -1.45), 0.17), (0.3, 1.2, -1.7), (0.75, 1.65, -1.2), 0.1, INK))
    fee = both(tube([(0.25, 1.65, -1.6), (0.65, 2.25, -2.0), (0.8, 1.85, -2.8)], 0.06, E, 4, 0.04))
    legs = _legs([((0.3, 1.0, -0.2), (1.2, 1.6, -0.9), (1.8, 0, -1.6)), ((0.35, 1.0, 0.2), (1.4, 1.65, 0.3), (2.1, 0, 0.4)), ((0.3, 1.0, 0.6), (1.25, 1.6, 1.4), (1.9, 0, 2.3))], 0.10, E)
    put("ant", ant, a, eye, fee, *legs)

    roach = {MAIN: "7a3f1c", SECOND: "a8642c", A: "4a2410", E: "5a2c12", INK: "0c0c10"}

    def rb(P):
        d = egg(P, (0, 0.95, 0.5), (1.55, 0.62, 3.0))
        d = melt(d, egg(P, (0, 1.12, -1.75), (1.32, 0.5, 0.95)), 0.12)
        d = melt(d, egg(P, (0, 0.8, -2.6), (0.62, 0.42, 0.55)), 0.1)
        groove = np.abs(P[:, 0]) - 0.03
        return np.where((P[:, 2] > -0.7) & (P[:, 1] > 1.0), np.maximum(d, -np.maximum(groove, 1.25 - P[:, 1])), d)

    def rp(V, N):
        s = np.full(len(V), MAIN)
        s[(V[:, 2] < -0.95) & (np.abs(V[:, 0]) > 0.95)] = SECOND
        s[(V[:, 2] < -1.2) & (np.abs(V[:, 0]) < 0.62) & (V[:, 1] > 1.2)] = A
        s[(V[:, 2] > -0.9) & (np.sin(np.abs(V[:, 0]) * 9 + V[:, 2] * 0.8) > 0.86)] = SECOND
        s[V[:, 1] < 0.7] = A
        return s
    b = solid(rb, (-1.8, 0.2, -3.3), (1.8, 1.9, 3.7), 0.2, rp)
    fee = both(tube([(0.25, 0.95, -3.0), (0.9, 1.9, -4.2), (1.9, 1.7, -6.2), (2.8, 1.0, -7.6)], 0.055, E, 4, 0.02))
    eye = both(solid(lambda P: ball(P, (0.48, 0.95, -2.85), 0.16), (0.3, 0.75, -3.05), (0.7, 1.15, -2.6), 0.1, INK))
    legs = _legs([((0.7, 0.7, -1.7), (1.9, 1.1, -2.5), (2.5, 0, -3.5)), ((0.9, 0.7, -0.5), (2.3, 1.2, -0.2), (3.1, 0, -0.3)), ((0.9, 0.7, 0.8), (2.4, 1.3, 1.9), (3.3, 0, 3.6))], 0.10, E)
    put("roach", roach, b, fee, eye, *legs)

    beetle = {MAIN: "1f6a4a", SECOND: "58c890", A: "12241c", E: "101a16", INK: "0c0c10"}

    def bb(P):
        d = np.maximum(egg(P, (0, 1.0, 0.8), (2.5, 2.7, 3.1)), 0.7 - P[:, 1])
        d = melt(d, np.maximum(egg(P, (0, 1.0, -2.0), (1.9, 1.7, 1.3)), 0.6 - P[:, 1]), 0.12)
        d = melt(d, egg(P, (0, 1.2, -3.2), (1.0, 0.8, 0.8)), 0.12)
        d = melt(d, cap(P, (0, 1.6, -3.5), (0, 3.4, -5.0), 0.38, 0.14), 0.25)              # the horn
        return np.where((P[:, 2] > -0.8) & (P[:, 1] > 1.5), np.maximum(d, -np.maximum(np.abs(P[:, 0]) - 0.05, 2.0 - P[:, 1])), d)

    def bp(V, N):
        s = np.full(len(V), MAIN)
        s[(N[:, 1] > 0.80) & (np.abs(V[:, 0]) > 0.5) & (V[:, 2] > -0.6)] = SECOND
        s[(V[:, 2] < -2.6) | (V[:, 1] < 0.85)] = A
        return s
    b = solid(bb, (-2.8, 0.4, -5.4), (2.8, 4.0, 4.2), 0.28, bp)
    eye = both(solid(lambda P: ball(P, (0.72, 1.55, -3.55), 0.24), (0.4, 1.25, -3.85), (1.0, 1.85, -3.25), 0.14, SECOND))
    legs = _legs([((1.2, 0.9, -2.0), (2.6, 1.3, -2.9), (3.1, 0, -3.9)), ((1.7, 0.9, -0.2), (3.2, 1.4, -0.2), (3.9, 0, -0.4)), ((1.6, 0.9, 1.6), (3.1, 1.4, 2.4), (3.9, 0, 3.5))], 0.2, E)
    put("beetle", beetle, b, eye, *legs)

    snail = {MAIN: "c98a4a", SECOND: "8a4f24", A: "b9ad8e", INK: "0c0c10"}

    def slug(P):
        d = np.maximum(cap(P, (0, 0.6, -3.2), (0, 0.5, 4.2), 1.05, 0.3), -P[:, 1])
        d = melt(d, cap(P, (0, 0.8, -3.0), (0, 2.6, -4.2), 0.85, 0.8), 0.5)
        return melt(d, cap(mirror(P), (0.35, 3.0, -4.4), (0.85, 4.7, -5.0), 0.22, 0.15), 0.2)

    def shell(P):
        y, z = P[:, 1] - 3.2, P[:, 2] - 0.4
        r = np.hypot(y, z)
        a = np.arctan2(y, z)
        d = egg(P, (0, 3.2, 0.4), (2.1, 3.1, 3.1))
        return d + 0.16 * np.cos(r * 5.0 - a) * np.clip(r / 1.2, 0, 1)
    s1 = solid(slug, (-1.4, 0, -5.4), (1.4, 5.0, 4.8), 0.26, A)
    s2 = solid(shell, (-2.4, 0, -3), (2.4, 6.5, 3.8), 0.26, lambda V, N: np.where(np.cos(np.hypot(V[:, 1] - 3.2, V[:, 2] - 0.4) * 5.0 - np.arctan2(V[:, 1] - 3.2, V[:, 2] - 0.4)) > 0.45, SECOND, MAIN))
    e = both(solid(lambda P: ball(P, (0.87, 4.8, -5.05), 0.27), (0.5, 4.4, -5.4), (1.2, 5.2, -4.7), 0.15, INK))
    put("snail", snail, s1, s2, e)

    lady = {MAIN: "d8281e", A: "15151a", E: "15151a", SECOND: "f4f4f0"}

    def lb(P):
        d = np.maximum(ball(P, (0, 0.4, 0.3), 2.0), 0.45 - P[:, 1])
        return melt(d, egg(P, (0, 0.9, -1.7), (0.95, 0.8, 0.7)), 0.1)

    def lp(V, N):
        s = np.full(len(V), MAIN)
        s[(V[:, 2] < -1.35) | (V[:, 1] < 0.6) | (np.abs(V[:, 0]) < 0.07)] = A
        X = np.stack([np.abs(V[:, 0]), V[:, 1], V[:, 2]], 1)
        for c in ((0.8, 2.1, -0.5), (1.55, 1.4, 0.4), (0.8, 2.0, 1.2)):
            s[np.linalg.norm(X - v(*c), axis=1) < 0.42] = A
        return s
    put("ladybug", lady, solid(lb, (-2.2, 0.3, -2.6), (2.2, 2.6, 2.5), 0.22, lp), both(solid(lambda P: ball(P, (0.5, 1.3, -2.2), 0.22), (0.2, 1, -2.5), (0.8, 1.6, -1.9), 0.13, SECOND)),
        *_legs([((0.8, 0.6, -1.0), (1.9, 0.7, -1.4), (2.3, 0, -1.8)), ((1.0, 0.6, 0.2), (2.2, 0.7, 0.3), (2.7, 0, 0.3)), ((0.9, 0.6, 1.2), (1.9, 0.7, 1.8), (2.3, 0, 2.3))], 0.12, E))


# ---------- things that stand about in the house ----------

def toys():
    # a fashion doll, standing (our own: no maker's face, hair or clothes), 24 tall
    doll = {MAIN: "e8459a", SECOND: "ffffff", SKIN: "eab892", A: "6a3a1e", INK: "2a1a1a", TAIL: "d0305a", B: "3a7ad0"}

    def flesh(P):
        M = mirror(P)
        d = egg(P, (0, 21.6, 0), (1.25, 1.6, 1.3))
        d = melt(d, cap(P, (0, 18.6, 0.1), (0, 20.6, 0), 0.42), 0.3)
        d = melt(d, cap(P, (0, 13.6, 0), (0, 17.6, 0), 1.05, 1.35), 0.6)
        d = melt(d, cap(M, (1.55, 17.7, 0), (2.7, 14.2, 0.1), 0.42, 0.33), 0.35)
        d = melt(d, cap(M, (2.7, 14.2, 0.1), (3.3, 11.2, -1.2), 0.33, 0.26), 0.1)
        d = melt(d, egg(M, (3.4, 10.7, -1.45), (0.3, 0.5, 0.35)), 0.15)
        d = melt(d, cap(M, (0.75, 12.0, 0), (0.7, 6.4, -0.2), 0.95, 0.6), 0.4)
        d = melt(d, cap(M, (0.7, 6.4, -0.2), (0.7, 1.4, 0.2), 0.6, 0.34), 0.2)
        return melt(d, cap(M, (0.7, 1.2, 0.2), (0.72, 0.45, -1.0), 0.34, 0.28), 0.15)

    def fp(V, N):
        s = np.full(len(V), SKIN)
        s[(V[:, 1] < 1.5)] = TAIL
        x, y = np.abs(V[:, 0]), V[:, 1]
        s[(V[:, 2] < -0.9) & (np.hypot((x - 0.46) / 1.3, y - 21.75) < 0.20)] = INK
        s[(V[:, 2] < -0.9) & (np.hypot(x / 1.6, y - 20.95) < 0.17)] = TAIL
        return s

    def dress(P):
        M = mirror(P)
        y = P[:, 1]
        r = at(y, (8.6, 4.4), (10.5, 3.5), (13.0, 1.75), (14.0, 1.3), (16.0, 1.5), (17.4, 1.5), (18.0, 1.2))
        fold = 0.32 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 11) * np.clip((13 - y) / 4, 0, 1)
        d = (np.hypot(P[:, 0], P[:, 2] * 1.12) - r - fold) * 0.72
        d = np.maximum(d, np.maximum(8.8 - y, y - 17.9))
        return melt(d, ball(M, (1.75, 17.4, 0), 0.75), 0.3)

    def dp(V, N):
        s = np.full(len(V), MAIN)
        s[np.abs(V[:, 1] - 13.7) < 0.4] = SECOND
        s[(V[:, 1] < 9.6)] = SECOND
        return s

    def hair(P):
        d = carve(egg(P, (0, 21.9, 0.25), (1.7, 1.95, 1.65)), egg(P, (0, 21.3, -1.5), (1.05, 1.75, 1.35)), 0.2)
        d = melt(d, cap(P, (0, 22.6, 1.6), (0, 19.0, 2.6), 1.05, 0.85), 0.4)
        d = melt(d, cap(P, (0, 19.0, 2.6), (0, 15.6, 2.0), 0.85, 0.3), 0.3)
        return d + 0.05 * np.sin(np.arctan2(P[:, 0], P[:, 2] - 0.5) * 16)
    put("doll", doll, solid(flesh, (-4, 0, -2), (4, 23.4, 1.8), 0.30, fp), solid(dress, (-5, 8.4, -5), (5, 18.6, 5), 0.42, dp), solid(hair, (-2, 15, -2), (2, 24.4, 4), 0.36, lambda V, N: np.where(np.abs(V[:, 1] - 21.9 - V[:, 2] * 0.25) < 0.17, MAIN, A)))

    # a teddy bear, sitting, 22 tall
    bear = {MAIN: "a8703c", SECOND: "e2bd86", INK: "1b1510", TAIL: "c8322a"}

    def tb(P):
        M = mirror(P)
        d = egg(P, (0, 7.0, 0.5), (5.6, 6.6, 5.0))
        d = melt(d, egg(P, (0, 15.8, -0.4), (4.9, 4.5, 4.3)), 0.8)
        d = melt(d, egg(P, (0, 14.7, -4.0), (2.2, 1.8, 1.9)), 0.5)
        d = melt(d, egg(M, (4.2, 19.4, 0), (1.9, 1.9, 1.1)), 0.4)
        d = melt(d, cap(M, (4.4, 10.6, -0.5), (7.6, 6.0, -3.4), 1.9, 1.75), 0.6)
        d = melt(d, cap(M, (3.4, 2.7, -1.5), (5.4, 2.3, -7.6), 2.4, 2.1), 0.8)
        d = melt(d, egg(M, (5.6, 2.9, -9.2), (2.1, 2.7, 1.3)), 0.4)
        return np.maximum(d + 0.09 * np.sin(P[:, 0] * 4) * np.sin(P[:, 1] * 4) * np.sin(P[:, 2] * 4), -P[:, 1])

    def tp(V, N):
        s = np.full(len(V), MAIN)
        x = np.abs(V[:, 0])
        s[(V[:, 2] < -3.6) & (np.hypot(x / 2.2, (V[:, 1] - 14.7) / 1.8) < 1)] = SECOND
        s[(V[:, 2] < -2.4) & (np.hypot(x / 3.6, (V[:, 1] - 6.8) / 4.4) < 1) & (V[:, 1] > 4.4)] = SECOND
        s[(V[:, 2] < -9.6) & (np.hypot((x - 5.6) / 1.4, (V[:, 1] - 2.9) / 1.9) < 1)] = SECOND
        s[(V[:, 2] < -0.4) & (np.hypot(x - 4.2, V[:, 1] - 19.4) < 1.15)] = SECOND
        return s
    eyes = both(solid(lambda P: ball(P, (1.75, 16.8, -4.25), 0.55), (1.1, 16.1, -5), (2.4, 17.5, -3.6), 0.28, INK))
    nose = solid(lambda P: egg(P, (0, 15.5, -5.75), (0.85, 0.6, 0.5)), (-1, 14.8, -6.4), (1, 16.2, -5.1), 0.3, INK)
    bow = both(solid(lambda P: melt(egg(P, (1.7, 11.5, -4.4), (1.5, 1.1, 0.6)), ball(P, (0, 11.5, -4.6), 0.6), 0.2), (-0.7, 10.2, -5.4), (3.4, 12.8, -3.6), 0.34, TAIL))
    put("teddy", bear, solid(tb, (-10, 0, -11), (10, 21.6, 6), 0.62, tp), eyes, nose, bow)

    # a rubber duck, 14 tall
    duck = {MAIN: "ffd21e", AMBER: "ff7a1a", INK: "15151a", SECOND: "ffffff"}

    def dk(P):
        M = mirror(P)
        d = np.maximum(egg(P, (0, 3.6, 1.0), (4.6, 4.0, 6.2)), -P[:, 1])
        d = melt(d, cap(P, (0, 5.4, 5.0), (0, 8.0, 7.6), 1.9, 0.5), 1.2)
        d = melt(d, ball(P, (0, 10.0, -2.6), 3.6), 1.2)
        return melt(d, egg(M, (4.2, 4.8, 1.2), (1.0, 2.0, 3.2)), 0.5)
    beak = solid(lambda P: melt(egg(P, (0, 9.6, -6.6), (1.8, 0.55, 1.6)), egg(P, (0, 8.8, -6.3), (1.4, 0.4, 1.2)), 0.2), (-2, 8.2, -8.4), (2, 10.4, -4.8), 0.34, AMBER)
    de = both(solid(lambda P: egg(P, (1.55, 11.1, -5.55), (0.62, 0.8, 0.5)), (0.8, 10.1, -6.3), (2.3, 12.1, -4.9), 0.24, lambda V, N: np.where(np.hypot(V[:, 0] - 1.65, V[:, 1] - 11.35) < 0.2, SECOND, INK)))
    put("duck", duck, solid(dk, (-5.6, 0, -6.4), (5.6, 14, 8.6), 0.55, MAIN), beak, de)

    # a garden gnome, 24 tall
    gnome = {MAIN: "2f6fc0", CAP: "d02a22", SKIN: "e8a888", SECOND: "f4f1ea", A: "6a4426", INK: "1b1b22", B: "8a5a30", AMBER: "ffc83a"}

    def gb(P):
        M = mirror(P)
        d = egg(P, (0, 7.2, 0), (4.4, 5.4, 3.8))
        d = melt(d, cap(M, (3.4, 9.6, 0), (4.6, 5.8, -2.4), 1.35, 1.15), 0.5)
        d = melt(d, cap(M, (1.8, 3.4, 0), (1.9, 1.4, 0), 1.5, 1.4), 0.5)
        d = melt(d, egg(M, (1.95, 1.0, -1.2), (1.5, 1.0, 2.5)), 0.4)
        d = melt(d, ball(P, (0, 13.0, 0), 2.7), 0.4)
        d = melt(d, ball(P, (0, 13.0, -2.9), 0.8), 0.2)
        return np.maximum(d, -P[:, 1])

    def gp(V, N):
        s = np.full(len(V), MAIN)
        s[V[:, 1] > 11.0] = SKIN
        s[V[:, 1] < 4.2] = B
        s[V[:, 1] < 2.2] = INK
        s[np.abs(V[:, 1] - 5.6) < 0.45] = A
        s[(np.abs(V[:, 0]) > 4.1) & (V[:, 1] < 6.3)] = SKIN
        return s

    def beard(P):
        d = cap(P, (0, 12.0, -1.9), (0, 7.4, -3.8), 2.1, 0.4)
        return melt(d, cap(mirror(P), (0.3, 12.4, -2.7), (1.8, 11.9, -2.7), 0.6, 0.3), 0.3) + 0.1 * np.sin(P[:, 0] * 6 + P[:, 1])
    hat = solid(lambda P: np.maximum(cap(P, (0, 14.2, 0.1), (0.6, 23.4, 1.6), 3.2, 0.3), 14.2 - P[:, 1]), (-3.6, 14, -3.4), (3.6, 24, 3.6), 0.5, CAP)
    ge = both(solid(lambda P: ball(P, (0.95, 13.6, -2.5), 0.32), (0.5, 13.1, -3), (1.4, 14.1, -2), 0.18, INK))
    put("gnome", gnome, solid(gb, (-6.4, 0, -4.6), (6.4, 16, 4), 0.5, gp), solid(beard, (-3, 6.6, -5), (3, 14.4, 0.6), 0.42, SECOND), hat, ge)

    # a sneaker the size of a bus, 17 tall, 30 long
    shoe = {MAIN: "2f62c8", SECOND: "f4f1ea", TAIL: "d8342a", INK: "22222a"}

    def sh(P):
        d = cap(P, (0, 3.6, -10.5), (0, 4.2, 9.0), 4.6, 4.4)
        d = melt(d, cap(P, (0, 5.0, 8.0), (0, 14.0, 9.6), 4.4, 3.9), 3.0)
        d = melt(d, egg(P, (0, 7.6, 0.5), (3.9, 4.4, 7.5)), 2.0)
        d = np.maximum(d, P[:, 1] - 14.6 + 0.12 * (P[:, 2] - 9))
        d = carve(d, cap(P, (0, 8.0, 8.8), (0, 18.0, 10.4), 2.9, 3.2), 0.4)
        sole = np.maximum(cap(P, (0, 1.2, -10.6), (0, 1.2, 9.6), 5.0, 4.8), np.maximum(P[:, 1] - 2.3, -P[:, 1]))
        return melt(np.maximum(d, -P[:, 1]), sole, 0.2)

    def sp(V, N):
        s = np.full(len(V), MAIN)
        s[(V[:, 2] < -9.8) & (V[:, 1] > 2.3)] = SECOND
        s[V[:, 1] < 2.45] = SECOND
        s[np.abs(V[:, 1] - 1.35) < 0.22] = TAIL
        s[(np.abs(V[:, 0]) < 2.2) & (V[:, 2] < 5.5) & (V[:, 2] > -7.4) & (N[:, 1] > 0.35)] = SECOND
        s[(np.hypot(V[:, 0], V[:, 2] - 9.6) < 3.1) & (V[:, 1] > 6) & (V[:, 1] < 14.0)] = INK
        return s
    lace = [tube([(-2.6, 7.3 + k * 1.12, -4.4 + k * 2.15), (0, 9.3 + k * 1.0, -4.9 + k * 2.1), (2.6, 7.3 + k * 1.12, -4.4 + k * 2.15)], 0.42, SECOND, 6) for k in range(5)]
    put("shoe", shoe, solid(sh, (-6, 0, -16), (6, 16, 15), 0.75, sp), *lace)

    # tomato, apple and orange share a lathe's roundness, but the fruit wants dimples
    def tom(P):
        a = np.arctan2(P[:, 0], P[:, 2])
        d = egg(P, (0, 2.7, 0), (3.3, 2.8, 3.3)) + 0.14 * np.abs(np.sin(a * 2.5)) * np.clip((P[:, 1] - 1.5) / 3, 0, 1)
        return carve(d, ball(P, (0, 6.5, 0), 1.4), 0.5)
    star = [solid(lambda P, k=k: egg(P @ ry(k * 2 * np.pi / 5), (0, 5.0, 1.0), (0.42, 0.14, 1.15)), (-2.4, 4.6, -2.4), (2.4, 5.4, 2.4), 0.3, A) for k in range(5)]
    put("tomato", {MAIN: "d92a1c", A: "3f8a2a"}, solid(tom, (-3.6, -0.2, -3.6), (3.6, 5.8, 3.6), 0.42, MAIN), *star, tube([(0, 4.9, 0), (0.1, 5.6, 0), (0.4, 6.1, 0.1)], 0.22, A, 6))


GROUPS = ["car_stripe", "car_bubble", "car_cruiser", "car_buggy", "car_scout", "car_slipper", "driver", "cat", "spider", "insects", "toys"]


def _run(name):
    globals()[name]()
    return PARTS


def read_old():
    if not OUT.exists():
        return {}
    b = OUT.read_bytes()
    n = struct.unpack("<I", b[4:8])[0]
    head = json.loads(b[8:8 + n])
    vc = sum(h[1] for h in head.values())
    vs, is_ = 8 + n, 8 + n + vc * 10
    return {k: (h, b[vs + h[0] * 10:vs + (h[0] + h[1]) * 10], b[is_ + h[2] * 4:is_ + (h[2] + h[3]) * 4]) for k, h in head.items()}


def main():
    want = [] if sys.argv[1:] == ["far"] else sys.argv[1:] or GROUPS          # "far": only the far-away versions again
    old = read_old() if sys.argv[1:] else {}
    with ProcessPoolExecutor(3) as pool:
        for got in pool.map(_run, want):
            PARTS.update(got)
    for name, ((V, N, S, T), cols) in PARTS.items():
        scale = float(np.abs(V).max()) / 32000.0
        rec = np.zeros(len(V), dtype=[("p", "<i2", 3), ("n", "i1", 3), ("s", "u1")])
        rec["p"] = np.round(V / scale)
        N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
        rec["n"] = np.round(N * 127)
        rec["s"] = S
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]      # Godot's front faces run clockwise
        fl = (np.cross(b - a, c - a) * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(axis=1) > 0
        T = np.where(fl[:, None], T[:, ::-1], T)
        old[name] = ([0, len(V), 0, int(T.size), scale, [cols.get(k, "ff00ff") for k in range(16)]], rec.tobytes(), T.astype("<u4").tobytes())
        print("%-18s %6d corners %6d triangles  %s .. %s" % (name, len(V), T.size // 3, np.round(V.min(axis=0), 2), np.round(V.max(axis=0), 2)))
    # "-" = the far-away version of what races (about a sixth of the triangles)
    for name, cell in [(k, 0.15) for k in list(old) if k.startswith("car_") and k.endswith("~")] + [("driver", 0.10)]:
        h, vv, ii = old[name]
        rec = np.frombuffer(vv, dtype=[("p", "<i2", 3), ("n", "i1", 3), ("s", "u1")])
        V, N, S, T = tm.thin((rec["p"] * h[4], rec["n"] / 127.0, rec["s"].astype(int), np.frombuffer(ii, "<u4").reshape(-1, 3).astype(int)), cell)
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        T = np.where(((np.cross(b - a, c - a) * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(axis=1) > 0)[:, None], T[:, ::-1], T)
        out = np.zeros(len(V), dtype=rec.dtype)
        out["p"], out["n"], out["s"] = np.round(V / h[4]), np.round(N * 127), S
        old[name.rstrip("~") + "-"] = ([0, len(V), 0, int(T.size), h[4], h[5]], out.tobytes(), T.astype("<u4").tobytes())
        print("%-18s %6d triangles" % (name.rstrip("~") + "-", T.size // 3))
    head, vb, ib, vc, ic = {}, b"", b"", 0, 0
    for name, (h, vv, ii) in sorted(old.items()):
        head[name] = [vc, h[1], ic, h[3], h[4], h[5]]
        vb += vv
        ib += ii
        vc += h[1]
        ic += h[3]
    j = json.dumps(head).encode()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(b"MRCP" + struct.pack("<I", len(j)) + j + vb + ib)
    print("total", vc, "corners", ic // 3, "triangles", OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
