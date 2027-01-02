"""Mini Racers: the furniture of the v3 house (own work), at true size: 1 unit = 2 cm -> added to games/mini_racers/props.bin

    python tools/mini_racers_props_house.py [group ...]

Same helpers, same rules as mini_racers_props.py (up = +y, front = -z, origin = the middle of the foot, 16 colours each).
Nothing here is ever scaled up in a room: a mug is 9 cm high, a double bed two metres long (owner 2027-01-01).
"""
import sys

import numpy as np

import mini_racers_props as P
from mini_racers_props import (BLUE, CREAM, DARK, GRN, INK, ORG, PALE, PNK, PUR, RED, STEEL, TEAL, WHITE, WOOD, YEL, ball, box, cyl, cyl_z, join,
                               lathe, leaf, leg_, mv, put, ring, rr, slab, tube)

OAK, WALNUT, CHROME = "c99a62/s", "6e4a30/s", STEEL + "/m"


def legs(w, d, h, r, c, y=0):
    return [box(x, y, z, r, h, r, c, 0.2) for x in (-w / 2, w / 2) for z in (-d / 2, d / 2)]


def pillow(x, y, z, w, d, c, a=0.0):
    return mv(box(0, 0, 0, w, 6.5, d, c, 2.9), x, y, z, ax=a)


def bedroom():
    Q, Q2 = "7f9fc4", "f4f1ea"
    put("bigbed", *legs(84, 96, 12, 4.5, WALNUT), box(0, 11, 0, 92, 7, 104, WALNUT, 0.8), box(0, 11, 51, 96, 46, 4, WALNUT, 1.0), *[box(x, 20, 48.6, 27, 32, 1.4, "84593a/s", 0.8) for x in (-30, 0, 30)],
        box(0, 17, -1, 88, 12, 99, Q2, 2.0), box(0, 18, -13, 92, 12.2, 80, Q, 1.4), box(0, 29.2, 24, 92.4, 1.6, 15, "dfe7f0", 0.7), *[pillow(x, 29, 39, 36, 17, WHITE, -0.16) for x in (-22, 22)], *[pillow(x, 30.5, 33, 26, 12, "e0a25a", -0.42) for x in (-20, 20)])
    put("nightstand", *legs(20, 15, 5, 1.6, WALNUT), box(0, 5, 0, 24, 20, 19, WALNUT, 0.5), *[box(0, y, -9.6, 21, 8, 0.8, "84593a/s", 0.3) for y in (6.4, 15.4)], *[ball(0, y, -10.4, 0.8, "d8b04a/m", 9) for y in (10.4, 19.4)], box(0, 25, 0, 25, 1.2, 20, WALNUT, 0.3))
    put("dresser", *legs(60, 18, 5, 2.0, WALNUT), box(0, 5, 0, 66, 34, 23, WALNUT, 0.6), *[box(x, y, -11.7, 30.5, 9.6, 0.9, "84593a/s", 0.3) for x in (-16, 16) for y in (6.6, 17.4, 28.2)], *[ball(x + s, y, -12.6, 0.8, "d8b04a/m", 9) for x in (-16, 16) for s in (-8, 8) for y in (11.4, 22.2, 33)], box(0, 39, 0, 68, 1.4, 24, WALNUT, 0.3),
        *[box(x, 40, 9, 2, 48, 2, WALNUT, 0.4) for x in (-22, 22)], box(0, 43, 9, 46, 44, 2, WALNUT, 0.6), box(0, 45, 7.8, 41, 40, 0.4, "b9d6e6/g", 0))
    W = "e9e4d8/s"
    put("wardrobe", box(0, 0, 0, 90, 4, 27, "b9b2a2", 0.2), box(0, 4, 0, 92, 104, 29, W, 0.6), *[box(x, 7, -14.8, 29, 98, 0.9, "f3efe5/s", 0.3) for x in (-30.2, 0, 30.2)], *[box(x, 11, -15.3, 23, 90, 0.4, W, 0.3) for x in (-30.2, 0, 30.2)], *[box(x, 46, -16, 0.9, 14, 1, CHROME, 0.3) for x in (-18, -12, 18)], box(0, 108, 0, 94, 3, 31, W, 0.5))
    cols = ["2f4f7f", "c8402c", "f0ead8", "3a7a5a", "8a4f8f", "e0a83a", "30343f", "d88aa0", "5f93b8", "7a5236"]
    cl = []
    for i, c in enumerate(cols):
        x, L = -50 + i * 11.2, (30, 52, 27, 46, 58, 26, 50, 34, 29, 56)[i]
        cl += [mv(slab([(-9, 0), (9, 0), (10.5, 5), (4, 8), (2, 7), (-2, 7), (-4, 8), (-10.5, 5)], 2.6, c), x - 1.3, 74 - 7.6, 0, ax=-np.pi / 2, ay=np.pi / 2), mv(lathe([(0, 0), (5.2 if L > 40 else 4.4, 0), (4.4, L * 0.4), (4.9, L)], c, 10), x, 67 - L, 0, k=1.0)]
    put("clothesrail", tube([(-60, 78, 0), (60, 78, 0)], 0.9, CHROME, 8), *[box(x, 0, 0, 2.4, 92, 26, W, 0.3) for x in (-61, 61)], box(0, 88, 0, 124, 2.4, 26, W, 0.3), *cl)
    shoe = lambda x, y, z, c, a=0.0: mv(join(mv(box(0, 0, 0, 4.4, 1.0, 13.5, "3a2a20/s", 0.4)), box(0, 0.9, -3.6, 4.2, 2.6, 6.2, c + "/s", 1.2), box(0, 0.9, 3.0, 4.2, 4.6, 7.2, c + "/s", 1.2), box(0, 5.2, 3.2, 2.6, 0.5, 4.6, INK, 0.2)), x, y, z, ay=a)
    heel = lambda x, y, z, c, a=0.0: mv(join(mv(box(0, 0, 0, 3.4, 0.7, 7.4, c + "/g", 0.3), 0, 0.1, -3.4), mv(box(0, 0, 0, 3.0, 0.8, 7.6, c + "/g", 0.35), 0, 2.4, 2.6, ax=-0.62), mv(box(0, 0, 0, 3.3, 2.0, 4.0, c + "/g", 0.9), 0, 0.6, -4.9), lathe([(0.35, 0), (0.45, 2), (1.1, 4.6)], c + "/g", 8, 0, 5.5), box(0, 4.6, 5.2, 3.0, 2.6, 2.4, c + "/g", 0.8)), x, y, z, ay=a)
    put("shoerack", *[box(x, 0, 0, 1.6, 32, 17, W, 0.2) for x in (-37, 37)], *[box(0, y, 0, 74, 1.4, 17, W, 0.2) for y in (1, 12, 23)], *[shoe(-32 + i * 6.2 + (i // 2) * 1.4, 2.4, 0, c) for i, c in enumerate(("7a3a1e", "7a3a1e", "30343f", "30343f", "f4f4f4", "f4f4f4", "3a7fd0", "3a7fd0", "c8402c", "c8402c"))], *[heel(-32 + i * 5.6 + (i // 2) * 1.6, 13.4, 0, c) for i, c in enumerate((RED, RED, INK, INK, "3a7fd0", "3a7fd0"))], *[shoe(6 + i * 6.2, 13.4, 0, c) for i, c in enumerate(("7a3a1e", "7a3a1e", "f4f4f4", "f4f4f4"))], *[shoe(-28 + i * 6.3 + (i // 2) * 3, 24.4, 0, c) for i, c in enumerate(("30343f", "30343f", "c8402c", "c8402c"))])
    put("heels", heel(-3, 0, 0, RED, 0.35), mv(heel(0, 0, 0, RED), 4, 1.7, 2, az=1.35, ay=-0.9))
    put("sneakers", shoe(-3.6, 0, 0, "f4f4f4", 0.2), shoe(4, 0, 2, "f4f4f4", -0.35))
    put("suitcase", box(0, 1.4, 0, 36, 48, 15, "2f7f8a/s", 2.4), *[box(x, 4, -7.6, 1.2, 43, 0.8, "27707a/s", 0.3) for x in (-12, -4, 4, 12)], *[cyl(x, 0, z, 1.3, 1.6, INK, seg=10) for x in (-14, 14) for z in (-5, 5)], tube([(-7, 49, 2), (-7, 55, 2), (7, 55, 2), (7, 49, 2)], 0.7, CHROME, 7))
    put("slipper", *[mv(join(slab(rr(5.4, 13.6, 2.6), 1.1, "d9c9a8"), mv(ball(0, 0, 0, 3.0, c, 14, 0.9), 0, 1.0, -3.0), mv(ball(0, 0, 0, 1.3, WHITE, 9), 0, 3.6, -3.4)), x, 0, z, ay=a) for x, z, a, c in ((-4, 0, 0.2, PNK), (4.4, 1.6, -0.3, PNK))])
    put("glasses", *[ring(x, 1.7, 0, 1.5, 0.16, INK, 18, 5, np.pi / 2) for x in (-1.9, 1.9)], box(0, 1.9, 0, 0.9, 0.25, 0.25, INK, 0), *[tube([(x, 1.9, 0), (x * 0.96, 1.9, 6), (x * 0.96, 0.4, 7)], 0.14, INK, 5) for x in (-3.4, 3.4)])
    put("perfume", box(0, 0, 0, 3.4, 4.6, 2.2, "e8a0b8/g", 0.5), cyl(0, 4.6, 0, 0.6, 0.8, CHROME, seg=10), ball(0, 6.2, 0, 1.1, "e8c35a/m", 12))
    put("mat", box(0, 0, 0, 60, 0.5, 36, "b8455a", 0.2), *[box(0, 0.42, z, 56, 0.16, 2, "f0dfc0", 0) for z in (-13, 13)], *[box(x, 0.1, z, 0.5, 0.2, 3, "f0dfc0", 0) for x in np.linspace(-29, 29, 30) for z in (-19, 19)])
    put("teddybed", *legs(44, 92, 15, 3.4, "f2f2ee/s"), box(0, 14, 0, 48, 5, 100, "f2f2ee/s", 0.6), *[box(0, 14, s * 49, 50, h, 3, "f2f2ee/s", 1.0) for s, h in ((1, 30), (-1, 17))], box(0, 18.6, 0, 45, 9, 95, WHITE, 1.6), box(0, 19, -12, 47.4, 9.6, 72, "ef6a5a", 1.2), *[mv(ball(0, 0, 0, 2.6, YEL, 12, 0.1), x, 28.7, z) for x in (-16, 0, 16) for z in (-38, -24, -10, 4)], pillow(0, 27.6, 37, 34, 16, "fff3c8", -0.14))


def office():
    put("desk", box(0, 35.4, 0, 84, 1.8, 40, OAK, 0.3), box(-32, 2, 2, 18, 33.4, 34, "f0ede6/s", 0.4), *[box(-32, y, -15.3, 16, h, 0.8, "e2ddd2/s", 0.3) for y, h in ((3.4, 13), (17.4, 8), (26.4, 8))], *[box(-32, y, -16, 6, 0.8, 0.8, CHROME, 0.2) for y in (13, 23, 32)], *[box(39, 0, z, 3, 35.6, 3, "f0ede6/s", 0.3) for z in (-16, 16)], box(39, 2, 0, 1.6, 2, 32, "f0ede6/s", 0.2), box(4, 20, 18.6, 68, 15, 1.0, "e2ddd2/s", 0.2))
    spokes = [mv(join(box(0, 3.0, -7.5, 2.4, 1.8, 15, INK + "/s", 0.5), cyl(0, 0, -14, 1.5, 3.0, "3a3d46", seg=10)), 0, 0, 0, ay=a) for a in np.linspace(0, 2 * np.pi, 6)[:-1]]
    put("officechair", *spokes, cyl(0, 4, 0, 1.5, 17, CHROME, seg=12), box(0, 21, -1, 25, 4.6, 24, "2c3240", 1.8), mv(box(0, 0, 0, 23, 32, 3.6, "2c3240", 1.7), 0, 28, 12, ax=0.12), box(0, 20, 12.5, 4, 14, 2, INK, 0.4), *[join(box(x, 24, 0, 1.6, 10, 2, INK, 0.3), box(x, 33.6, -2, 3, 1.4, 13, INK, 0.6)) for x in (-13.6, 13.6)])
    put("monitor", box(0, 0, 0, 13, 0.7, 9, "b9bec8/m", 0.2), box(0, 0.5, 1.4, 3, 10, 1.4, "b9bec8/m", 0.3), box(0, 7, 0, 31, 18.6, 1.4, INK + "/s", 0.4), box(0, 7.9, -0.72, 29.6, 16.8, 0.14, "2f62b8/e", 0), box(-5, 11, -0.84, 15, 10, 0.06, "e8eef6/e", 0), *[box(-7, 18.6 - i * 1.5, -0.9, w, 0.5, 0.04, c, 0) for i, (w, c) in enumerate(((9, "2a5fb0"), (10, "9aa4b4"), (8, "9aa4b4"), (10.4, "9aa4b4"), (6, "9aa4b4")))], box(9, 12, -0.84, 7, 6, 0.06, "ffb23a/e", 0))
    put("keyboard", box(0, 0, 0, 22, 0.7, 7, "d9dde3/s", 0.25), *[box(-10 + c * 1.43, 0.66, -2.4 + r * 1.28, 1.16, 0.34, 1.0, "fbfbfb/s", 0.08) for r in range(4) for c in range(15)], box(-0.6, 0.66, 2.7, 9, 0.34, 1.0, "fbfbfb/s", 0.08))
    put("mouse", mv(ball(0, 0, 0, 2.7, "e9ecef/g", 16, 0.62), 0, 0.5, 0), box(0, 1.9, -1.2, 0.34, 0.5, 1.2, INK, 0.1))
    put("printer", box(0, 0, 0, 24, 9, 19, "e6e8ec/s", 0.9), box(0, 9, 1, 24, 2, 17, "3a3f4a/s", 0.5), box(0, 2.4, -9.6, 17, 3, 0.4, INK, 0), box(0, 2.2, -13, 14, 0.15, 9, WHITE, 0), mv(box(0, 0, 0, 15, 11, 0.3, WHITE, 0), 0, 11, 7.4, ax=0.35), box(8, 11, -5, 4, 0.3, 2.4, "4ad07a/e", 0))
    put("cabinet", box(0, 0, 0, 22, 1, 27, INK, 0.1), box(0, 1, 0, 23, 52, 28, "8a97a6/s", 0.4), *[box(0, y, -14.3, 21, 16, 0.8, "9aa8b8/s", 0.3) for y in (2, 19, 36)], *[box(0, y, -15.2, 7, 1.2, 1.4, CHROME, 0.3) for y in (13, 30, 47)], *[box(0, y, -14.85, 5, 2.4, 0.2, WHITE, 0) for y in (9, 26, 43)])
    put("binders", *[mv(join(box(0, 0, 0, 3.8, 15.6, 13.6, c + "/s", 0.15), box(0, 8, -6.9, 2.6, 5, 0.1, WHITE, 0), mv(cyl(0, 0, 0, 0.8, 0.2, INK, seg=10), 0, 3.4, -6.8, ax=-np.pi / 2)), -8 + i * 4.0 + (0.9 if i == 4 else 0), 0, 0, az=-0.13 if i == 4 else 0) for i, c in enumerate((RED, BLUE, "2f8a5a", INK, "e0a52a"))])
    rng = np.random.default_rng(3)
    put("papers", *[mv(box(0, 0, 0, 10.5, 0.16, 14.8, WHITE if i % 3 else CREAM, 0), rng.uniform(-0.4, 0.4), i * 0.17, rng.uniform(-0.4, 0.4), ay=rng.uniform(-0.09, 0.09)) for i in range(13)], *[box(-0.6, 2.2, -5 + i * 1.3, 7 - (i % 3), 0.05, 0.4, "8a94a6", 0) for i in range(8)])
    put("sheet", box(0, 0, 0, 10.5, 0.1, 14.8, WHITE, 0), *[box(-0.6 - (0.6 if i % 4 == 3 else 0), 0.06, -5.6 + i * 1.25, 7.4 - 1.6 * (i % 4 == 3), 0.06, 0.34, "7a86a0", 0) for i in range(9)])
    put("pencup", lathe([(0, 0), (2.0, 0), (2.1, 0.2), (2.1, 5), (1.8, 5), (1.8, 0.6), (0, 0.5)], "3a3f4a/m", 18), *[mv(cyl(0, 0, 0, 0.3, 8.6, c, 0.26, 7), np.cos(a) * 1.1, 0.7, np.sin(a) * 1.1, ax=np.sin(a) * 0.2, az=-np.cos(a) * 0.2) for a, c in ((0.3, YEL), (1.5, RED), (2.6, BLUE), (3.9, GRN), (5.1, INK))])
    put("stapler", box(0, 0, 0, 2.2, 0.8, 8, INK, 0.3), mv(box(0, 0, 0, 2.0, 1.5, 7.6, RED + "/g", 0.5), 0, 1.4, 0.2, ax=-0.16), box(0, 0.8, 3, 1.8, 1.4, 1.4, CHROME, 0.2))
    put("tape", ring(0, 1.6, 0, 2.0, 0.85, "d8e6ee/g", 24, 8, np.pi / 2), mv(slab([(-3.6, 0), (4.4, 0), (4.4, 1.2), (1.6, 2.2), (-2.4, 2.2)], 2.0, INK + "/s"), 0, 0, 1, ax=-np.pi / 2))
    put("notes", *[box(0.06 * i, i * 0.5, 0.05 * i, 3.8, 0.48, 3.8, c, 0.02) for i, c in enumerate(("ffe45a", "ff9ac0", "8ad8f0", "ffe45a"))])
    put("calculator", mv(join(box(0, 0, 0, 4.4, 0.8, 7.6, "3a3f4a/s", 0.3), box(0, 0.8, -2.5, 3.6, 0.1, 1.5, "b8d0a8/g", 0), *[box(-1.3 + c * 0.87, 0.75, -0.9 + r * 0.95, 0.66, 0.3, 0.7, ORG if c == 3 else "e6e8ec", 0.08) for r in range(5) for c in range(4)]), 0, 0, 0))
    put("bin", lathe([(0, 0), (5, 0), (5.2, 0.4), (6.8, 15), (7.1, 15.2), (6.6, 15.4), (5, 1.0), (0, 0.8)], "4a5260/m", 20), *[ball(x, y, z, r, c, 7) for x, y, z, r, c in ((1, 13, 1, 3, WHITE), (-2.6, 13.6, -1, 2.6, CREAM), (1.4, 15, -2.4, 2.4, WHITE))])
    put("crumpled", ball(0, 1.9, 0, 2.0, WHITE, 7), ball(0.5, 2.0, 0.3, 1.8, "e6e4dc", 5))
    put("desklamp", cyl(0, 0, 0, 4.4, 1.0, "2f8f6a/g", seg=22), tube([(0, 1, 0), (-4, 12, 0), (5, 21, 0)], 0.5, CHROME, 7), mv(lathe([(4.4, 0), (1.6, 5), (1.2, 6.4), (0, 6.6)], "2f8f6a/g", 20), 7.6, 17.0, 0, az=0.5), mv(ball(0, 0, 0, 1.7, "fff0c0/e", 10), 8.0, 17.6, 0))
    put("boxfile", box(0, 0, 0, 16, 5, 12, "3a7fb0/s", 0.2), box(0, 1.2, -6.1, 6, 2.4, 0.2, WHITE, 0))
    put("headset", tube([(np.cos(a) * 4.6, 2.2 + np.sin(a) * 4.8, 0) for a in np.linspace(0, np.pi, 11)], 0.45, INK + "/s", 7), *[mv(cyl(0, 0, 0, 2.2, 1.6, "3a7fb0/s", seg=16, bev=0.4), x, 2.2, 0, az=np.pi / 2) for x in (-3.9, 5.4)])


def dining():
    put("diningtable", box(0, 35, 0, 112, 2.2, 54, "b3763f/s", 0.5), *[box(0, 31, z, 100, 4, 1.6, "9a6232/s", 0.2) for z in (-22, 22)], *[box(x, 31, 0, 1.6, 4, 43, "9a6232/s", 0.2) for x in (-50, 50)], *[lathe([(0, 0), (1.3, 0), (1.5, 0.5), (2.3, 31), (2.3, 35)], "9a6232/s", 12, x, z) for x in (-50, 50) for z in (-22, 22)])
    plate = lambda: lathe([(0, 0), (3.8, 0), (6.4, 0.7), (6.7, 0.9), (6.5, 1.0), (4.4, 0.4), (0, 0.35)], "fbfaf6/g", 30)
    rim = lambda: ring(0, 0.92, 0, 6.3, 0.09, "3a78b0/g", 30, 4)
    rng = np.random.default_rng(8)
    sp = []
    for i in range(20):
        a, r = rng.uniform(0, 6.28), rng.uniform(0.6, 2.8)
        sp.append(tube([(np.cos(a + t * 2.2) * r * (1 + 0.14 * np.sin(t * 5)), 0.7 + 1.3 * (1 - r / 3.4) + 0.3 * np.sin(t * 4 + i), np.sin(a + t * 2.2) * r) for t in np.linspace(0, 2.2, 8)], 0.19, "f0cf7a/s" if i % 2 else "e6bf62/s", 5, caps=False))
    put("dinner_a", plate(), rim(), mv(ball(0, 0, 0, 2.9, "e9c46a/s", 14, 0.45), 0, 0.8, 0), *sp, mv(ball(0, 0, 0, 1.9, "b8261a/g", 12, 0.4), 0, 2.1, 0), *[ball(np.cos(a) * r, 2.5, np.sin(a) * r, 0.85, "7a3a20/s", 10) for a, r in ((0.3, 1.0), (2.4, 1.2), (4.4, 1.0))], *[mv(leaf(1.0, 0.45, "3f9a3a"), 0.2, 3.1, 0, ay=a) for a in (0.5, 2.6, 4.6)])
    egg = lambda x, z: join(mv(ball(0, 0, 0, 2.1, "fffdf4/g", 14, 0.12), x, 0.62, z), mv(ball(0, 0, 0, 1.3, "fffdf4/g", 12, 0.14), x + 1.2, 0.62, z + 0.8), mv(ball(0, 0, 0, 0.82, "ffb420/g", 12, 0.7), x, 0.95, z))
    put("dinner_b", plate(), rim(), egg(-1.6, -1.2), egg(1.5, 1.9), *[tube([(x + 0.3 * np.sin(t * 2.4), 0.8 + 0.22 * np.sin(t * 3.6), -2.9 + t * 1.5) for t in np.linspace(0, 3, 9)], 0.34, c, 6) for x, c in ((2.4, "b23a26/s"), (3.3, "c8553a/s"))], mv(slab([(-1.9, -1.9), (1.9, -1.9), (1.9, 1.9)], 0.5, "c58544"), -2.6, 0.5, 2.2, ay=0.4))
    put("dinner_c", lathe([(0, 0), (1.9, 0), (2.0, 0.4), (4.4, 2.0), (5.4, 4.4), (5.2, 4.5), (4.2, 2.6), (0, 1.4)], "e9eef0/g", 26), mv(ball(0, 0, 0, 4.4, "3f8f34", 14, 0.4), 0, 3.0, 0), *[mv(leaf(3.0, 1.5, c, 0.5, c2), np.cos(a) * r, 3.7, np.sin(a) * r, ay=-a + 1.57) for a, r, c, c2 in [(i * 1.05, 1.0 + 1.1 * (i % 2), ("5fb84a", "86cf5e")[i % 2], "4a9a3a") for i in range(12)]], *[mv(ball(0, 0, 0, 0.95, "d8281f/g", 10), np.cos(a) * 2.3, 4.5, np.sin(a) * 2.3) for a in (0.4, 2.0, 3.7, 5.2)], *[mv(cyl(0, 0, 0, 1.1, 0.3, "d9efb8/s", seg=14), np.cos(a) * 1.4, 4.9, np.sin(a) * 1.4, ax=0.4, ay=a) for a in (1.2, 4.4)])
    put("pancakes", plate(), *[mv(cyl(0, 0, 0, 3.6 - 0.08 * i, 0.75, "d9964a" if i % 2 else "e3a65a", seg=22, bev=0.3), 0.14 * np.sin(i * 2), 0.5 + i * 0.72, 0.14 * np.cos(i * 3)) for i in range(5)], mv(ball(0, 0, 0, 2.9, "9a4a10/g", 16, 0.1), 0, 4.2, 0), *[tube([(np.cos(a) * 2.7, 4.2, np.sin(a) * 2.7), (np.cos(a) * 3.7, 3.7, np.sin(a) * 3.7), (np.cos(a) * 3.75, 1.4 + 0.5 * k, np.sin(a) * 3.75)], 0.28, "9a4a10/g", 6) for k, a in enumerate((0.3, 1.7, 2.9, 4.3, 5.5))], box(0.2, 4.35, 0, 1.5, 0.6, 1.5, "fff0a0/s", 0.15))
    for n, c, h in (("a", "ffa21f", 5.2), ("b", "f7f4ea", 4.6), ("c", "7ac8e8", 4.0)):
        put("glass_" + n, lathe([(0, 0), (1.5, 0), (1.6, 0.2), (1.62, 0.6, c + "/g"), (1.62 + h * 0.045, h), (1.62 + h * 0.045, h + 0.01, "dfeef4/g"), (1.98, 7.2), (1.86, 7.2), (1.5 + h * 0.045, h + 0.1, c + "/g"), (0, h + 0.1)], "dfeef4/g", 22))
    # a glass that fell over, its mouth to the front: the spill on the track beside it is a "spot" of the course
    put("spilt", mv(lathe([(0, 0), (1.5, 0), (1.6, 0.2), (1.98, 7.2), (1.86, 7.2), (1.5, 0.5), (0, 0.5)], "dfeef4/g", 22), 0, 1.95, 3.6, ax=-np.pi / 2), mv(ball(0, 0, 0, 1.5, "ffa21f/g", 14, 0.3), 0, 0.6, -2.0), mv(ball(0, 0, 0, 3.4, "ffa21f/g", 18, 0.04), 0, 0.08, -5.6), mv(ball(0, 0, 0, 2.4, "ffa21f/g", 16, 0.05), 1.6, 0.08, -8.0))
    put("teacup", lathe([(0, 0), (3.2, 0.3), (4.0, 0.9), (3.8, 1.0), (1.6, 0.5), (0, 0.5)], "f6f2ea/g", 24), lathe([(0, 0.5), (1.1, 0.5), (1.2, 0.9), (2.2, 2.2), (2.4, 3.6), (2.25, 3.6), (2.05, 3.0, "9a5418/g"), (0, 3.0)], "f6f2ea/g", 22), tube([(2.2, 3.1, 0), (3.3, 3.0, 0), (3.2, 1.9, 0), (2.1, 1.7, 0)], 0.22, "f6f2ea/g", 7, caps=False), ring(0, 3.55, 0, 2.33, 0.07, "d88aa0/g", 24, 4))
    put("teapot", lathe([(0, 0), (2.8, 0), (3.0, 0.4), (4.4, 2.4), (4.6, 4.4), (3.4, 6.8), (2.2, 7.4), (2.0, 7.9, "d88aa0/g"), (0.7, 8.4), (0.5, 8.7), (0.9, 9.2), (0, 9.8)], "f6f2ea/g", 24), tube([(4.0, 3.0, 0), (6.0, 4.4, 0), (7.0, 6.8, 0)], 0.85, "f6f2ea/g", 9, 0.5), tube([(-3.9, 5.8, 0), (-6.4, 5.8, 0), (-6.6, 3.0, 0), (-4.3, 2.4, 0)], 0.4, "f6f2ea/g", 8, caps=False))
    put("jug", lathe([(0, 0), (2.8, 0), (3.0, 0.3), (3.3, 1, "ffb42e/g"), (3.3, 8), (3.3, 8.01, "dfeef4/g"), (2.7, 10.4), (3.2, 12.4), (3.0, 12.4), (2.5, 10.4), (3.0, 8.1, "ffb42e/g"), (0, 8.1)], "dfeef4/g", 24), tube([(-3.0, 11, 0), (-5.4, 10.4, 0), (-5.4, 5, 0), (-3.2, 4, 0)], 0.42, "dfeef4/g", 8, caps=False))
    put("knife", mv(slab(rr(0.9, 5.4, 0.3), 0.24, CHROME), 0, 0.15, 2.9), mv(slab([(-0.5, 0), (0.5, 0), (0.55, 4.4), (0.1, 5.8), (-0.5, 5.2)], 0.14, CHROME), 0, 0.2, 0.3, ay=np.pi))
    put("placemat", slab(rr(21, 15, 1.0), 0.16, "3f8a8a"), slab(rr(19.4, 13.4, 0.8), 0.06, "56a5a2", 0, 0.16), *[box(0, 0.2, z, 19, 0.05, 0.22, "3f8a8a", 0) for z in np.linspace(-5.6, 5.6, 9)])
    put("napkin", mv(slab([(-3.4, -3.4), (3.4, -3.4), (3.4, 3.4), (-3.4, 3.4)], 0.3, "e8503c"), 0, 0, 0, ay=0.1), mv(slab([(-3.2, -3.2), (3.2, -3.2), (3.2, 3.2)], 0.3, "f06a54"), 0, 0.3, 0, ay=0.12))
    put("breadbasket", lathe([(0, 0), (4.6, 0), (4.9, 0.4), (6.4, 4.2), (6.9, 4.4), (6.5, 4.8), (4.6, 0.9), (0, 0.8)], "b98a4e", 22), *[ring(0, y, 0, 4.9 + y * 0.38, 0.3, "a37540", 24, 5) for y in (0.9, 1.9, 2.9, 3.9)], *[mv(ball(0, 0, 0, 2.3, c, 12, 0.72), x, y, z, ay=a) for x, y, z, a, c in ((-2, 3.4, 1, 0, "d9964a"), (2.2, 3.5, 1.2, 1, "c9843a"), (0.1, 3.6, -2.3, 2, "d9964a"), (0.2, 5.0, 0.2, 0, "e0a558"))])
    fr = [(-2.8, 3.6, -1.6, "orange"), (2.6, 3.7, -1.9, "apple"), (0, 3.7, 2.6, "orange"), (0.1, 6.0, -0.1, "apple")]
    put("fruitbowl", lathe([(0, 0), (3.2, 0), (3.0, 1.0), (5.6, 2.6), (7.6, 5.0), (7.3, 5.2), (5.2, 3.2), (0, 2.0)], "4a90c0/g", 28), *[mv(ball(0, 0, 0, 2.0, "ff8f1f/s" if k == "orange" else "d8242a/g", 14, 0.96), x, y, z) for x, y, z, k in fr], tube([(-4.4, 5.6, 2.0), (-2.6, 7.4, 3.2), (0.4, 7.6, 3.9), (3.0, 6.0, 3.4)], 0.8, "ffd83a/s", 9, 0.4))
    # oranges in a heap: the one on top is missing (it is the one that rolls)
    heap = [(x * 4.0 + (r % 2) * 2.0 * 0 - 6 + y * 2.0, 1.95 + y * 3.1, r * 3.9 - 5.9 + y * 2.0) for y, n in ((0, 4), (1, 3), (2, 2)) for x in range(n) for r in range(n)]
    put("orangeheap", *[ball(x, y, z, 1.97, "ff8f1f/s" if (i * 7) % 5 else "ffa038/s", 11, 0.97) for i, (x, y, z) in enumerate(heap)])
    put("appleheap", *[ball(x, y, z, 1.97, "d8242a/g" if (i * 7) % 4 else "9ac83a/g", 11, 0.95) for i, (x, y, z) in enumerate(heap)])
    C = "4f6f78/s"
    put("sinkunit", box(0, 0, 1.5, 60, 4.2, 25, "2c3a40", 0), box(0, 4, 0, 60, 39, 28, C, 0.3), *[box(x, 6, -14.2, 18.8, 35, 0.9, "5f828c/s", 0.4) for x in (-19.8, 0, 19.8)], *[box(x, 36, -15, 6, 0.9, 0.9, CHROME, 0.3) for x in (-19.8, 0, 19.8)], box(-22.5, 43, 0, 15, 1.8, 31, "ece6da/g", 0.3), box(22.5, 43, 0, 15, 1.8, 31, "ece6da/g", 0.3), *[box(0, 43, z, 31, 1.8, 4.6, "ece6da/g", 0.3) for z in (-13.2, 13.2)], box(0, 36, 0, 30, 0.6, 22, CHROME, 0), *[box(x, 36, 0, 0.6, 8.6, 22, CHROME, 0) for x in (-15, 15)], *[box(0, 36, z, 30, 8.6, 0.6, CHROME, 0) for z in (-11, 11)], tube([(0, 44.6, 12.6), (0, 57, 12.6), (0, 60, 9), (0, 59, 4), (0, 56, 3)], 0.8, CHROME, 9), *[cyl(x, 44.8, 12.6, 0.9, 3, CHROME, seg=10) for x in (-5, 5)])
    put("counter", box(0, 0, 1.5, 60, 4.2, 25, "2c3a40", 0), box(0, 4, 0, 60, 39, 28, C, 0.3), *[box(x, 6, -14.2, 18.8, 35, 0.9, "5f828c/s", 0.4) for x in (-19.8, 0, 19.8)], *[box(x, 36, -15, 6, 0.9, 0.9, CHROME, 0.3) for x in (-19.8, 0, 19.8)], box(0, 43, 0, 60, 1.8, 31, "ece6da/g", 0.3))
    put("wallcupboard", box(0, 0, 0, 60, 32, 16, C, 0.3), *[box(x, 1, -8.3, 18.8, 30, 0.8, "5f828c/s", 0.4) for x in (-19.8, 0, 19.8)], *[box(x, 3, -9, 6, 0.9, 0.9, CHROME, 0.3) for x in (-19.8, 0, 19.8)])
    put("hood", lathe([(15, 0), (15, 2), (6, 12), (6, 40), (0, 40)], CHROME, 4), box(0, 0.2, 0, 22, 0.4, 22, INK, 0))
    put("shoppingbag", box(0, 0, 0, 15, 20, 9, "c89a62", 0.2), mv(leaf(13, 2.0, "4a9a3a", 0.1, "6fb84a"), -3, 17, 0, ax=-1.4), mv(leaf(12, 2.0, "4a9a3a", 0.1, "6fb84a"), -1, 17, 1, ax=-1.2, ay=0.6), mv(cyl(0, 0, 0, 1.5, 15, "d9964a", 1.2, 10, 1.0), 3.6, 15, 0, az=-0.16))


def yard():
    put("lounger", *[box(x, 0, z, 2, 14, 2, WHITE + "/s", 0.3) for x in (-15, 15) for z in (-34, 6, 40)], box(-15, 13.4, 3, 2.4, 2, 82, WHITE + "/s", 0.4), box(15, 13.4, 3, 2.4, 2, 82, WHITE + "/s", 0.4), box(0, 14.6, -14, 29, 3, 50, "2f9fc8", 1.2), mv(box(0, 0, 0, 29, 3, 38, "2f9fc8", 1.2), 0, 21.6, 26.4, ax=-0.46), *[box(0, 17.5, z, 29.2, 0.2, 2.4, WHITE, 0) for z in (-34, -24, -14, -4, 6)], mv(box(0, 0, 0, 20, 4, 9, WHITE, 1.8), 0, 31.6, 38, ax=-0.46))
    sg, seg = [], 8
    for i in range(seg):
        a0, a1 = 2 * np.pi * i / seg, 2 * np.pi * (i + 1) / seg
        c = "e8503c" if i % 2 else "fbf6e8"
        for y, flip in ((0, 1), (-0.5, -1)):
            p = [np.array((0, 118 + y, 0.0)), np.array((np.cos(a0) * 62, 98 + y, np.sin(a0) * 62)), np.array((np.cos(a1) * 62, 98 + y, np.sin(a1) * 62))]
            n = np.cross(p[2] - p[0], p[1] - p[0]) * flip
            sg.append((np.array(p), np.array([n / np.linalg.norm(n)] * 3), np.full(3, P.ink(c)), np.array([[0, 1, 2] if flip > 0 else [0, 2, 1]])))
    put("parasol", cyl(0, 0, 0, 13, 4, "8a8f98", seg=22), tube([(0, 3, 0), (0, 120, 0)], 1.2, PALE, 10), *sg, *[tube([(0, 108, 0), (np.cos(a) * 60, 98, np.sin(a) * 60)], 0.4, PALE, 5) for a in np.linspace(0, 2 * np.pi, 9)[:-1]])
    put("patiotable", *[tube([(x, 0, z), (x * 0.5, 34, z * 0.5)], 1.1, WHITE + "/s", 8) for x in (-17, 17) for z in (-17, 17)], cyl(0, 34, 0, 29, 2, WHITE + "/s", seg=32))
    put("patiochair", *legs(18, 18, 20, 1.4, WHITE + "/s"), box(0, 20, 0, 21, 1.6, 21, WHITE + "/s", 0.5), *[box(x, 22, 10, 2.2, 24, 1.2, WHITE + "/s", 0.3) for x in (-8, -4, 0, 4, 8)], box(0, 44, 10, 21, 2.4, 1.6, WHITE + "/s", 0.6), *[box(x, 32, 0, 1.8, 1.4, 20, WHITE + "/s", 0.5) for x in (-10, 10)], box(0, 21.6, -0.5, 18, 2.4, 18, "ffb83a", 1.0))
    put("barbecue", *[tube([(x, 0, z), (x * 0.6, 30, z * 0.6)], 0.9, CHROME, 7) for x, z in ((-13, -8), (13, -8), (0, 13))], lathe([(0, 26), (7, 27), (13, 32), (14, 37), (14.4, 37.4, "c8332a/g"), (13.6, 42), (9, 47), (3, 49), (0, 49.4)], "c8332a/g", 26), tube([(-3, 49, 0), (-3, 51.4, 0), (3, 51.4, 0), (3, 49, 0)], 0.5, WOOD, 7), box(22, 34, 0, 15, 1.4, 14, WOOD + "/s", 0.3))
    for n, c, c2 in (("a", "ff6a8a", "ffe066"), ("b", "3ab0e0", WHITE)):
        ms = []
        for i in range(12):
            a = np.linspace(2 * np.pi * i / 12, 2 * np.pi * (i + 1) / 12, 3)
            ms.append(P.tm.tube([(np.cos(q) * 18, 4.4, np.sin(q) * 18) for q in a], 4.8, P.ink((c if i % 2 else c2) + "/g"), 12))
        put("swimring_" + n, *ms)
    hoop = [P.tm.tube([(np.cos(q) * 24, 28.6 + np.sin(q) * 24, 0) for q in np.linspace(2 * np.pi * i / 14, 2 * np.pi * (i + 1) / 14, 3)], 4.8, P.ink(("ff6a8a" if i % 2 else "ffe066") + "/g"), 12) for i in range(14)]
    put("hoop", *hoop, *[box(x, 0, 0, 4, 8, 14, "3a8fe0/s", 0.8) for x in (-12, 12)])
    put("airbed", *[mv(cyl(0, 0, 0, 2.6, 92, c + "/g", seg=12, bev=1.2), -14 + i * 4.7, 2.5, -46, ax=np.pi / 2) for i, c in enumerate(("ffcf3a", "ff8a3a") * 3 + ("ffcf3a",))], mv(box(0, 0, 0, 34, 6, 13, "ff8a3a/g", 2.8), 0, 4, 39))
    bb = []
    for i in range(6):
        a0 = 2 * np.pi * i / 6
        V, N, S, T = ball(0, 10, 0, 10, (RED, WHITE, BLUE, WHITE, YEL, WHITE)[i] + "/g", 24)
        an = np.arctan2(V[T].mean(1)[:, 2], V[T].mean(1)[:, 0]) % (2 * np.pi)
        bb.append((V, N, S, T[(an >= a0) & (an < a0 + np.pi / 3)]))
    put("beachball", *bb)
    put("poolladder", *[tube([(x, -22, -4), (x, 13, -4), (x, 18, 0), (x, 15, 8), (x, 0, 9)], 0.9, CHROME, 9) for x in (-9, 9)], *[box(0, y, -4, 18, 1, 3, CHROME, 0.3) for y in (-18, -10, -2)])
    G = "3f9a4a/g"
    put("wheelbarrow", mv(ring(0, 0, 0, 7.2, 2.0, INK, 24, 9, 0, np.pi / 2), 0, 9.2, -30), cyl_z(0, 9.2, -31, 2.0, CHROME), P.tm.join(*[box(0, 17, -4, 25, 1.4, 34, G, 0.4), *[mv(box(0, 0, 0, 1.4, 15, 42, G, 0.4), x, 18, -4, az=-np.sign(x) * 0.28) for x in (-14, 14)], mv(box(0, 0, 0, 30, 14, 1.4, G, 0.4), 0, 18, -23, ax=-0.45), mv(box(0, 0, 0, 30, 13, 1.4, G, 0.4), 0, 18, 14.5, ax=0.2)]), *[tube([(x * 0.5, 9.2, -30), (x, 16, 0), (x * 1.1, 24, 40)], 1.1, WOOD, 8) for x in (-12, 12)], *[tube([(x, 17, 8), (x * 1.1, 0, 12)], 1.0, CHROME, 7) for x in (-12, 12)], *[mv(ball(0, 0, 0, r, "5b3d28", 10, 0.55), x, 27, z) for x, z, r in ((0, -6, 11), (-4, 4, 8), (4, -14, 8))])
    put("melon", ball(0, 7.4, 0, 7.6, "3f8a3a/s", 20, 0.95), *[tube([(np.cos(a) * np.sin(p) * 7.65, 7.4 - np.cos(p) * 7.3, np.sin(a) * np.sin(p) * 7.65) for p in np.linspace(0.25, 2.9, 9)], 0.5, "245f26/s", 5, caps=False) for a in np.linspace(0, 2 * np.pi, 10)[:-1]])
    put("pumpkin", *[mv(ball(0, 0, 0, 4.6, "f07a1a/s", 12, 1.25), np.cos(a) * 4.0, 5.7, np.sin(a) * 4.0) for a in np.linspace(0, 2 * np.pi, 10)[:-1]], tube([(0, 10.4, 0), (0.5, 12.6, 0), (1.8, 14, 0)], 0.9, "5a7a2a", 7, 0.6))
    BR = "9a5a3a"
    put("doghouse", box(0, 0, 3, 42, 2, 46, "7a4a2e", 0.2), *[box(x, 2, 3, 2, 26, 44, "c8553a", 0.2) for x in (-20, 20)], box(0, 2, 24, 40, 26, 2, "c8553a", 0.2), *[box(x, 2, -19, 10, 26, 2, "c8553a", 0.2) for x in (-15, 15)], box(0, 24, -19, 22, 4, 2, "c8553a", 0.2), *[mv(slab([(-21, 0), (21, 0), (0, 17)], 2, "c8553a"), 0, 28, z, ax=-np.pi / 2) for z in (-18, 25)], *[mv(box(0, 0, 0, 30, 2, 52, "4a6a8a", 0.3), s * 12.2, 35.2, 3, az=-s * 0.68) for s in (-1, 1)], box(0, 30, -20.4, 12, 4, 0.5, CREAM, 0.1), box(0, 2, 3, 38, 0.6, 40, "3a2a20", 0))
    put("gardenbench", *[box(x, 0, z, 2.6, 21, 2.6, WOOD, 0.3) for x in (-32, 32) for z in (-9, 9)], *[box(0, 20, z, 72, 1.6, 5, WOOD, 0.3) for z in (-8, -2, 4)], *[mv(box(0, 0, 0, 72, 4, 1.4, WOOD, 0.3), 0, y, 9 + (y - 24) * 0.14) for y in (26, 33, 40)], *[box(x, 20, 10, 2.4, 25, 2, WOOD, 0.3) for x in (-32, 32)])
    put("drainpipe", tube([(0, 11, 0), (0, 190, 0)], 3.2, "8f9aa4/s", 14, caps=False), tube([(0, 13, 0), (0, 8, -1), (0, 5.4, -5), (0, 4.6, -12)], 3.2, "8f9aa4/s", 14, caps=False), ring(0, 4.6, -12, 3.2, 0.4, "7c8791/s", 18, 6, np.pi / 2), mv(cyl(0, 0, 0, 2.9, 0.1, "15181c", seg=14, bev=0), 0, 4.6, -11.7, ax=-np.pi / 2), *[box(0, y, 2.4, 9, 2, 3, "7c8791/s", 0.3) for y in (40, 100, 160)])
    rng = np.random.default_rng(21)
    lf = []
    for i in range(70):
        u, a = 1 - 1.5 * (i + 0.5) / 70, i * 2.39996
        q = np.array((np.cos(a) * np.sqrt(max(0, 1 - u * u)), u, np.sin(a) * np.sqrt(max(0, 1 - u * u)))) * 22
        lf.append(mv(leaf(9, 3.4, ("3f8f3a/s", "56a845/s")[i % 2], 0.35, "3a7a34", 3), q[0], 50 + q[1] * 0.8, q[2], ay=rng.uniform(0, 6.28), ax=rng.uniform(-0.5, 0.6)))
    put("orangetree", lathe([(0, 0), (11, 0), (11.6, 0.8), (14, 20), (15, 20.4), (15, 23), (13, 23), (12.6, 21.4, "4a3222"), (0, 21.6)], "c8683c", 24), tube([(0, 21, 0), (0.6, 32, 0), (0, 42, 0)], 1.5, "7a5a3a", 8, 1.1), mv(ball(0, 0, 0, 17, "2f6f2e", 14, 0.82), 0, 50, 0), *lf, *[ball(np.cos(a) * r, y, np.sin(a) * r, 1.95, "ff8f1f/s", 11) for a, r, y in ((0.4, 20, 44), (1.5, 21, 52), (2.7, 20.5, 46), (3.9, 21, 55), (4.8, 20, 45), (5.7, 19, 60))])
    put("rocks", *[mv(ball(0, 0, 0, r, c, 8, 0.66), x, r * 0.4, z, ay=a) for x, z, r, a, c in [(rng.uniform(-9, 9), rng.uniform(-7, 7), rng.uniform(1.6, 4.4), rng.uniform(0, 6), ("8f8b82", "a39e92", "77756f", "b3a894")[i % 4]) for i in range(17)]])
    put("gatepost", box(0, 0, 0, 9, 78, 9, "e8e2d2", 0.6), box(0, 78, 0, 11.5, 3, 11.5, "d4ccb8", 0.5), ball(0, 85, 0, 4.6, "d4ccb8", 14))
    put("sprinkler", box(0, 0, 0, 9, 1, 3, "3a8fe0/s", 0.4), box(0, 0, 0, 3, 1, 12, "3a8fe0/s", 0.4), cyl(0, 1, 0, 1.3, 4, YEL + "/s", seg=12), mv(box(0, 0, 0, 9, 1, 1, YEL + "/s", 0.4), 0, 5, 0))
    B = "b0583c"
    put("chimney", box(0, -30, 0, 34, 74, 26, B, 0.3), *[box(0, y, 0, 34.4, 0.5, 26.4, "d9c9b4", 0) for y in range(-6, 42, 6)], box(0, 44, 0, 39, 4, 31, "cfc6b6", 0.5), *[cyl(x, 48, 0, 5, 13, "c8683c", 4.4, 16) for x in (-8, 8)])
    put("antenna", tube([(0, -10, 0), (0, 70, 0)], 0.9, CHROME, 7), tube([(-26, 64, 0), (26, 64, 0)], 0.6, CHROME, 6), *[tube([(x, 64, -h), (x, 64, h)], 0.4, CHROME, 5) for x, h in ((-24, 13), (-15, 11), (-6, 9), (3, 8), (12, 7), (22, 6))])
    put("birdhouse", box(0, 0, 0, 12, 14, 12, "d8b070", 0.3), *[mv(box(0, 0, 0, 11, 1.2, 15, "c8402c", 0.2), s * 3.7, 15.8, 0, az=-s * 0.72) for s in (-1, 1)], mv(cyl(0, 0, 0, 2.3, 0.2, INK, seg=16, bev=0), 0, 8.4, -6.1, ax=-np.pi / 2), tube([(0, 4.6, -6), (0, 4.6, -9)], 0.45, WOOD, 7))


def hall():
    put("console", *legs(50, 12, 36, 2, WALNUT), box(0, 36, 0, 56, 2, 17, WALNUT, 0.4), box(0, 29, 0, 52, 7, 14, WALNUT, 0.3), box(0, 30, -7.3, 22, 5, 0.6, "84593a/s", 0.2), ball(0, 32.5, -8.2, 0.8, "d8b04a/m", 9))
    put("umbrellas", lathe([(0, 0), (6, 0), (6.3, 0.5), (7, 24), (6.5, 24), (5.8, 1.4), (0, 1)], "3f6f8a/g", 20), *[mv(join(lathe([(0.3, 0), (1.9, 20), (1.2, 30), (0, 31)], c, 9), tube([(0, 30, 0), (0, 42, 0), (1.6, 44, 0), (3, 42, 0)], 0.5, DARK, 6)), x, 2, z, az=a) for x, z, a, c in ((-2, 1, 0.12, RED), (2.4, -1, -0.16, INK))])
    put("fireplace", *[box(x, 0, 0, 14, 52, 16, "efe8da", 0.5) for x in (-30, 30)], box(0, 40, 0, 50, 13, 16, "efe8da", 0.4), box(0, 53, -1.5, 82, 4, 22, "fbf7ee", 0.8), box(0, 0, 7, 48, 41, 2, "3a2a26", 0), box(0, 0, -4, 60, 2, 26, "7a7670", 0.3), *[mv(cyl(0, 0, 0, 2.4, 30, "6a4226", seg=10), -15, 4 + y, z, az=-np.pi / 2) for y, z in ((0, -1), (0, 4), (4, 1.5))], *[mv(lathe([(0, 0), (2.6, 3), (1.8, 8), (0, 14)], c + "/e", 9), x, 8, 1.5) for x, c in ((-7, "ff8a1f"), (0, "ffc23a"), (7, "ff7a1a"))])
    put("sideboard", *legs(74, 16, 7, 2, WALNUT), box(0, 7, 0, 80, 26, 21, OAK, 0.5), *[box(x, 9, -10.7, 24.6, 22, 0.8, "d6aa74/s", 0.3) for x in (-26, 0, 26)], *[box(x, 19, -11.5, 0.9, 6, 0.9, CHROME, 0.2) for x in (-16, 10, 36)])
    put("bathmat", slab(rr(40, 26, 5), 1.0, "4fa8b8"), slab(rr(34, 20, 4), 0.25, "7cc8d4", 0, 1.0))
    put("hairdryer", mv(join(cyl(0, 0, 0, 2.4, 10, PNK + "/g", 1.9, 16, 0.8), cyl(0, 10, 0, 1.6, 2, INK, seg=14)), 0, 2.4, 3, ax=-np.pi / 2), mv(box(0, 0, 0, 2, 7, 2, PNK + "/g", 0.7), 0.4, 1.0, 2.4, az=-1.45))
    put("bathshelf", *[box(x, 0, 0, 1.6, 62, 13, WHITE + "/s", 0.3) for x in (-14, 14)], *[box(0, y, 0, 28, 1.4, 13, WHITE + "/s", 0.2) for y in (4, 22, 40, 60)], *[box(-5, 5.4 + i * 3.2, 0, 15, 3.1, 11, c, 1.1) for i, c in enumerate(("5ab8d8", WHITE, "ff8a6a", "5ab8d8"))], *[lathe([(0, 23.4), (1.8, 23.4), (2, 30), (1, 32), (1, 34), (0, 34)], c + "/g", 12, x) for x, c in ((-8, "ff7aa8"), (-3, "3ac0b0"), (2.4, "8f6fe0"))], *[box(3, 41.4 + i * 3.2, 0, 15, 3.1, 11, c, 1.1) for i, c in enumerate(("ffd05a", WHITE))])


G = {"bedroom": bedroom, "office": office, "dining": dining, "yard": yard, "hall": hall}

if __name__ == "__main__":
    P.GROUPS.update(G)
    sys.argv[1:] = sys.argv[1:] or list(G)
    P.main()
