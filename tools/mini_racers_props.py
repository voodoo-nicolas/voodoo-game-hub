"""Mini Racers: builds everything that stands about in the giant house (own work) -> games/mini_racers/props.bin

    python tools/mini_racers_props.py [name part ...]      names: only those groups again (see GROUPS)

1 unit = 2 cm of house, up = +y, origin = the middle of the foot. The file has the format of parts.bin
(tools/mini_racers_models.py); the 16 colours of a prop are "rrggbbaa", aa = how it takes light (read by
mini_racers_thing.gdshader): ff matt, aa satin, 60 glossy, 30 metal, 08 glows. No brand, no known toy: generic things.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import throttle_models as tm
from throttle_models import v

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games/mini_racers/props.bin"
PARTS, PAL = {}, []
FIN = {"": "ff", "s": "aa", "g": "60", "m": "30", "e": "08"}


def ink(c):
    """'c8402c' or 'c8402c/g' -> the number of that colour in this prop"""
    c, _, f = c.partition("/")
    c = c + FIN[f]
    if c not in PAL:
        PAL.append(c)
    assert len(PAL) <= 16, "more than 16 colours"
    return PAL.index(c)


def join(*ms):
    flat = []
    for m in ms:
        flat += m if isinstance(m, list) else [m]
    return tm.join(*flat)


def rot(ax, a):
    c, s = np.cos(a), np.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])


def mv(m, x=0, y=0, z=0, **r):
    """turns (x / y / z angles as ax, ay, az), then moves"""
    if isinstance(m, list):
        m = join(m)
    V, N, S, T = m
    k = r.get("k", 1.0)
    V = V * k
    for n in ("az", "ax", "ay"):
        if n in r:
            R = rot(n[1], r[n])
            V, N = V @ R.T, N @ R.T
    return V + v(x, y, z), N, S, T


def box(x, y, z, w, h, d, c, r=0.12):
    """a box with chamfered edges; (x, y, z) = middle of its foot"""
    s = ink(c)
    H = v(w, h, d) / 2
    r = min(r, H.min() * 0.9)
    I = H - r
    V, N, T = [], [], []
    for ax in range(3):
        u, q = (ax + 1) % 3, (ax + 2) % 3
        for sg in (-1, 1):
            b = len(V)
            n = np.zeros(3)
            n[ax] = sg
            for a, e in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3)
                p[ax], p[u], p[q] = sg * H[ax], a * I[u], e * I[q]
                V.append(p)
                N.append(n)
            T += [[b, b + 1, b + 2], [b, b + 2, b + 3]] if sg > 0 else [[b, b + 2, b + 1], [b, b + 3, b + 2]]
    if r > 0.03:
        for ax in range(3):                                       # the edges along ax
            u, q = (ax + 1) % 3, (ax + 2) % 3
            for a in (-1, 1):
                for e in (-1, 1):
                    b = len(V)
                    for t in (-1, 1):
                        for k in (0, 1):
                            p, n = np.zeros(3), np.zeros(3)
                            p[ax] = t * I[ax]
                            p[u], p[q] = (a * H[u], e * I[q]) if k == 0 else (a * I[u], e * H[q])
                            n[u if k == 0 else q] = a if k == 0 else e
                            V.append(p)
                            N.append(n)
                    T += [[b, b + 1, b + 3], [b, b + 3, b + 2]]
        for a in (-1, 1):
            for e in (-1, 1):
                for o in (-1, 1):
                    b = len(V)
                    g = v(a, e, o)
                    for ax in range(3):
                        p = g * I
                        p[ax] = g[ax] * H[ax]
                        n = np.zeros(3)
                        n[ax] = g[ax]
                        V.append(p)
                        N.append(n)
                    T.append([b, b + 1, b + 2])
    V = np.array(V) + v(x, y + h / 2, z)
    return V, np.array(N, float), np.full(len(V), s), np.array(T)


def lathe(pts, c, seg=16, x=0, z=0, y=0):
    """turns a profile [(radius, height[, colour from here up])] round the y axis; sharp corners stay sharp"""
    V, N, S, T = [], [], [], []
    col = c
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if len(a) > 2:
            col = a[2]
        s = ink(col)
        d = v(b[0] - a[0], b[1] - a[1])
        L = np.hypot(*d)
        if L < 1e-6:
            continue
        n = v(d[1], -d[0]) / L

        def side(j, k):                                            # the neighbour's normal, when the corner is soft
            if j < 0 or k >= len(pts):
                return n
            e = v(pts[k][0] - pts[j][0], pts[k][1] - pts[j][1])
            m = v(e[1], -e[0]) / max(np.hypot(*e), 1e-9)
            return (n + m) / np.linalg.norm(n + m) if n @ m > 0.72 else n
        na, nb = side(i - 1, i), side(i + 1, i + 2)
        base = len(V)
        for t in range(seg + 1):
            w = 2 * np.pi * t / seg
            co, si = np.cos(w), np.sin(w)
            for p, m in ((a, na), (b, nb)):
                V.append((p[0] * co, p[1], p[0] * si))
                N.append((m[0] * co, m[1], m[0] * si))
                S.append(s)
        for t in range(seg):
            q = base + t * 2
            if a[0] > 1e-6:
                T.append([q, q + 1, q + 2])
            if b[0] > 1e-6:
                T.append([q + 1, q + 3, q + 2])
    return np.array(V, float) + v(x, y, z), np.array(N, float), np.array(S), np.array(T)


def cyl(x, y, z, r, h, c, r2=None, seg=14, bev=0.1):
    r2 = r if r2 is None else r2
    b = min(bev, h * 0.3, max(r2, 0.02) * 0.4)
    return lathe([(0, 0), (r - b, 0), (r, b), (r2, h - b), (max(r2 - b, 0), h), (0, h)], c, seg, x, z, y)


def ball(x, y, z, r, c, seg=14, sy=1.0):
    k = max(5, seg // 2)
    return lathe([(np.sin(np.pi * i / k) * r, -np.cos(np.pi * i / k) * r * sy) for i in range(k + 1)], c, seg, x, z, y)


def tube(pts, r, c, seg=8, r2=None, caps=True):
    m = tm.tube(pts, r, ink(c), seg, r2)
    if caps:
        m = join(m, ball(*pts[0], r * 0.99, c, seg), ball(*pts[-1], (r if r2 is None else r2) * 0.99, c, seg))
    return m


def ring(x, y, z, R, r, c, seg=20, sides=8, ax=0.0, az=0.0):
    a = np.linspace(0, 2 * np.pi, seg + 1)
    return mv(tm.tube([(np.cos(q) * R, 0, np.sin(q) * R) for q in a], r, ink(c), sides), x, y, z, ax=ax, az=az)


def slab(outline, h, c, x=0, y=0, z=0):
    """a flat shape: outline [(x, z)] round its middle, h thick"""
    s = ink(c)
    P = np.array(outline, float)
    if np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]) < 0:
        P = P[::-1]
    n = len(P)
    m = P.mean(0)
    V, N, T = [], [], []
    for top in (1, 0):
        b = len(V)
        V.append((m[0], h * top, m[1]))
        N.append((0, 1 if top else -1, 0))
        for p in P:
            V.append((p[0], h * top, p[1]))
            N.append((0, 1 if top else -1, 0))
        T += [[b, b + 1 + i, b + 1 + (i + 1) % n] for i in range(n)]
    for i in range(n):
        a, e = P[i], P[(i + 1) % n]
        o = v(e[1] - a[1], 0, -(e[0] - a[0]))
        o /= max(np.linalg.norm(o), 1e-9)
        b = len(V)
        for p in (a, e):
            for q in (0, h):
                V.append((p[0], q, p[1]))
                N.append(o)
        T += [[b, b + 1, b + 3], [b, b + 3, b + 2]]
    return np.array(V, float) + v(x, y, z), np.array(N, float), np.full(len(V), s), np.array(T)


def rr(w, d, r, n=4):
    out = []
    for q, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(n + 1):
            a = (q + i / n) * np.pi / 2
            out.append((sx * (w / 2 - r) + np.cos(a) * r, sz * (d / 2 - r) + np.sin(a) * r))
    return out


def leaf(L, W, c, bend=0.3, c2=None, n=6):
    """a leaf lying along +z from the origin, bent; seen from both sides (n = steps along it)"""
    V, N, S, T = [], [], [], []
    for side in (1, -1):
        b = len(V)
        for i in range(n + 1):
            t = i / n
            w = W * np.sin(np.pi * min(1, t * 0.93 + 0.05)) ** 0.8 * (1 - 0.25 * t)
            y = bend * L * np.sin(t * np.pi * 0.62) - bend * 0.3 * L * t * t
            for s, up in ((-1, 0.12), (0, 0), (1, 0.12)):
                V.append((s * w, y + up * W, t * L))
                N.append((-s * 0.35 * side, 0.92 * side, -bend * side))
                S.append(ink(c if side > 0 or c2 is None else c2))
        for i in range(n):
            for k in range(2):
                q = b + i * 3 + k
                t = [[q, q + 3, q + 4], [q, q + 4, q + 1]]
                T += t if side > 0 else [x[::-1] for x in t]
    N = np.array(N, float)
    return np.array(V, float), N / np.linalg.norm(N, axis=1)[:, None], np.array(S), np.array(T)


def put(name, *ms):
    V, N, S, T = join(*ms)
    N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    PARTS[name] = (V, N, S, T, list(PAL))
    PAL.clear()


RED, BLUE, YEL, GRN, ORG, PUR, PNK, TEAL = "e0372c", "2a6fdc", "ffc928", "3aa845", "ff8a24", "8a4fd0", "f56ba6", "1fb5a8"
WOOD, DARK, PALE = "b97a45", "6f4426", "e0b67e"
WHITE, CREAM, INK, STEEL = "f6f3ea", "f3e3bd", "22222a", "c4cad2"


# ---------- small things: the bumpers, and what lies about everywhere ----------
def small():
    L = 9.0
    for n, c in (("a", "ffc51f"), ("b", "e0372c"), ("c", "2f7fe0")):
        body = lathe([(0, 0, c + "/s"), (0.42, 0), (0.42, 6.6, PALE), (0.13, 7.75, "2a2a30"), (0, 8.2)], c, 6)
        end = [cyl(0, -0.75, 0, 0.42, 0.75, STEEL + "/m", seg=10), cyl(0, -1.35, 0, 0.38, 0.7, "f08a9a", seg=10, bev=0.2)]
        put("pencil_" + n, mv(join(body, *end), 0, 0.42, -3.4, ax=np.pi / 2))
    for n, c in (("a", "ff5a3c"), ("b", "2fb56a"), ("c", "7a4fe0"), ("d", "ffb81f")):
        d = c + "/s"
        put("crayon_" + n, mv(lathe([(0, 0), (0.5, 0), (0.5, 0.5, "26262c"), (0.52, 0.5), (0.52, 0.8, c), (0.52, 4.4, "26262c"), (0.52, 4.7, d), (0.5, 4.7), (0.42, 5.0), (0.16, 6.0), (0, 6.0)], d, 10), 0, 0.52, -3.0, ax=np.pi / 2))
    dom = [box(0, 0, 0, 2.4, 1.25, 0.62, "f7f2e4/g", 0.12), box(0, 0.12, 0.3, 0.07, 1.0, 0.05, INK, 0)]
    put("domino", *dom, *[mv(cyl(0, 0, 0, 0.13, 0.05, INK, seg=8), x, y, 0.3, ax=np.pi / 2) for x, y in ((-0.85, 0.3), (-0.35, 0.95), (-0.6, 0.62), (0.35, 0.3), (0.85, 0.95))])
    for n, c in (("a", RED), ("b", BLUE), ("c", YEL), ("d", GRN)):
        put("brick_" + n, box(0, 0, 0, 3.2, 1.0, 1.6, c + "/g", 0.06), *[cyl(-1.2 + i * 0.8, 0.98, z, 0.25, 0.2, c + "/g", seg=10, bev=0.04) for i in range(4) for z in (-0.4, 0.4)])
    put("sugar", box(0, 0, 0, 1.1, 1.0, 1.1, "fbfaf6", 0.1), mv(box(0, 0, 0, 1.1, 1.0, 1.1, "f1eee4", 0.1), 1.35, 0, 0.1, ay=0.4), mv(box(0, 0, 0, 1.1, 1.0, 1.1, "fbfaf6", 0.1), 0.6, 1.0, 0, ay=0.2))
    put("cork", mv(lathe([(0, 0), (0.62, 0.05), (0.62, 1.5), (0.68, 2.6), (0, 2.65)], "c99a63", 12), 0, 0.66, -1.3, ax=np.pi / 2), mv(lathe([(0, 0), (0.62, 0.05), (0.62, 1.5), (0.68, 2.6), (0, 2.65)], "b98650", 12), 1.6, 0, 0.3))
    put("swab", tube([(-3.3, 0.3, 0), (3.3, 0.3, 0)], 0.12, "7fc4ee", 6), *[mv(ball(0, 0, 0, 0.34, "ffffff", 10, 1.7), x, 0.36, 0, az=np.pi / 2) for x in (-3.4, 3.4)])
    peg = [box(x, 0, 0, 0.42, 3.6, 0.55, "ddb27a", 0.06) for x in (-0.35, 0.35)]
    put("peg", mv(join(peg), 0, 0.3, -1.8, ax=np.pi / 2), mv(ring(0, 0, 0, 0.36, 0.09, STEEL + "/m", 10, 5), 0, 0.32, 0.3, ax=np.pi / 2))
    put("spool", *[cyl(0, y, 0, 1.0, 0.35, PALE, seg=14, bev=0.08) for y in (0, 2.05)], lathe([(0.78, 0.35, "e0372c"), (0.86, 0.6), (0.86, 1.8), (0.78, 2.05)], RED, 14))
    twig = "7a5533"
    put("twig", tube([(-3.4, 0.35, 0.2), (-1.2, 0.5, -0.1), (1.0, 0.42, 0.25), (3.4, 0.3, -0.2)], 0.36, twig, 7, 0.22), tube([(0.6, 0.45, 0.2), (1.6, 1.2, 1.0)], 0.16, twig, 5, 0.08))
    rng = np.random.default_rng(3)
    peb = []
    for i, c in enumerate(("9a958c", "b4aca0", "857f78", "c2b59d")):
        a = i * 1.7
        peb.append(mv(ball(0, 0, 0, 0.75 + 0.35 * rng.random(), c, 9, 0.62), np.cos(a) * 1.3 * (i > 0), 0.4, np.sin(a) * 1.1 * (i > 0), ay=a))
    put("pebbles", *peb)
    pip = lambda x, y, z: ball(x, y, z, 0.17, INK, 6)
    put("dice", box(0, 0, 0, 1.7, 1.7, 1.7, "e8322a/g", 0.28), *[cyl(x, 1.66, z, 0.19, 0.06, WHITE, seg=8, bev=0.01) for x, z in ((-0.45, -0.45), (0.45, 0.45), (0, 0), (-0.45, 0.45), (0.45, -0.45))],
        *[mv(cyl(0, 0, 0, 0.19, 0.06, WHITE, seg=8, bev=0.01), x, y, 0.82, ax=np.pi / 2) for x, y in ((-0.4, 1.25), (0.4, 0.45))])
    put("marble_a", ball(0, 1.6, 0, 1.6, "2f9fe8/g", 16), ring(0, 1.6, 0, 1.45, 0.28, "f4f4f0/g", 18, 6, 0.6, 0.4))
    put("marble_b", ball(0, 1.3, 0, 1.3, "38b86a/g", 16), ring(0, 1.3, 0, 1.18, 0.24, "ffd23f/g", 18, 6, 1.1, 0.2))
    put("button", lathe([(0, 0), (1.5, 0), (1.62, 0.2), (1.5, 0.45), (1.15, 0.4), (1.05, 0.28), (0, 0.28)], "3a9ad8/g", 18), *[cyl(x, 0.27, z, 0.2, 0.04, INK, seg=8, bev=0) for x in (-0.38, 0.38) for z in (-0.38, 0.38)])
    put("coin", lathe([(0, 0), (1.25, 0), (1.3, 0.08), (1.3, 0.24), (1.25, 0.32), (1.05, 0.32), (1.02, 0.26), (0, 0.26)], "e8b93a/m", 20))
    put("bolt", mv(join(cyl(0, 0, 0, 0.75, 0.6, STEEL + "/m", seg=6), cyl(0, 0.5, 0, 0.36, 3.2, "a8aeb8/m", seg=8)), 0, 0.68, -1.6, ax=np.pi / 2))
    put("crumbs", *[mv(box(0, 0, 0, 0.9 * k, 0.6 * k, 0.8 * k, c, 0.15), x, 0, z, ay=a) for x, z, k, c, a in ((0, 0, 1, "d99a4e", 0.3), (1.2, 0.5, 0.6, "c98640", 1.1), (-0.9, 0.9, 0.7, "e3ab62", 2), (0.4, -1.1, 0.5, "c98640", 0.7))])


# ---------- the kitchen ----------
def kitchen():
    def pack(name, w, h, d, c, band, pic):
        put(name, box(0, 0, 0, w, h, d, c + "/s", 0.1), box(0, h * 0.62, 0, w + 0.04, h * 0.24, d + 0.04, band + "/s", 0.05), *pic(d / 2 + 0.03))
    disc = lambda x, y, z, r, c: mv(cyl(0, 0, 0, r, 0.08, c, seg=18, bev=0.01), x, y, z, ax=np.pi / 2)
    pack("cereal", 10, 15.5, 3.6, "e8542e", "ffd23f", lambda z: [s for f in (1, -1) for s in ([disc(0, 4.6, f * z - (0.08 if f < 0 else 0), 3.4, WHITE)] + [disc(np.cos(a) * 1.6, 4.9 + np.sin(a) * 1.3, f * (z + 0.05) - (0.08 if f < 0 else 0), 0.62, c) for a, c in ((0, ORG), (1.6, PNK), (3.2, YEL), (4.8, GRN))])])
    pack("oats", 8.6, 13, 3.4, "3f86c8", "f6f3ea", lambda z: [s for f in (1, -1) for s in ([disc(0, 4.0, f * z - (0.08 if f < 0 else 0), 2.8, CREAM), disc(0, 4.0, f * (z + 0.05) - (0.08 if f < 0 else 0), 2.0, "c98640")])])
    put("milk", box(0, 0, 0, 4.8, 9.6, 4.8, "f4f6f8/s", 0.1), box(0, 3.0, 0, 4.86, 3.0, 4.86, "3a8fe0/s", 0.05), mv(slab([(-2.4, 0), (2.4, 0), (0, 2.6)], 4.8, "e6ebf0/s"), 0, 9.6, 2.4, ax=-np.pi / 2), box(0, 12.0, 0, 0.3, 1.1, 4.8, "3a8fe0/s", 0.05), mv(cyl(0, 0, 0, 0.75, 0.6, RED + "/g", seg=12), 1.2, 10.9, 0.6, az=-0.85))
    for n, c, l in (("a", "c8352c", "ffe9b8"), ("b", "2f8a4a", "fff1d0"), ("c", "e8a02a", "fdf6e6")):
        put("can_" + n, lathe([(0, 0, STEEL + "/m"), (1.8, 0), (1.9, 0.15), (1.9, 0.4), (1.82, 0.5, c + "/s"), (1.82, 1.6, l + "/s"), (1.82, 3.7, c + "/s"), (1.82, 5.0, STEEL + "/m"), (1.9, 5.1), (1.9, 5.4), (1.8, 5.5), (1.7, 5.3), (0, 5.3)], c, 20))
    for n, c in (("a", "b01d3a"), ("b", "e88a1a"), ("c", "7a2a7a")):
        put("jam_" + n, lathe([(0, 0), (1.9, 0), (2.1, 0.25), (2.1, 1.2, c + "/g"), (2.1, 1.3, CREAM), (2.12, 1.3), (2.12, 3.1, c + "/g"), (2.1, 3.1), (2.1, 4.2), (1.75, 4.7), (1.75, 4.8, "f4f0e6/s"), (1.98, 4.8), (1.98, 5.8), (1.85, 5.95), (0, 5.95)], c + "/g", 20))
    for n, c, k in (("a", "2f7a45", "e8c33a"), ("b", "7a3a1a", "d8322a")):
        put("bottle_" + n, lathe([(0, 0), (1.75, 0), (1.9, 0.3), (1.9, 2.4, "f6eeda/s"), (1.93, 2.4), (1.93, 6.2, c + "/g"), (1.9, 6.2), (1.9, 8.2), (1.5, 9.6), (0.75, 11), (0.68, 13.6), (0.82, 13.6, k + "/g"), (0.85, 14.8), (0.7, 15), (0, 15)], c + "/g", 18))
    for n, c in (("a", TEAL), ("b", "f4efe4"), ("c", "d8503a")):
        put("mug_" + n, lathe([(0, 0), (1.75, 0), (2.05, 0.3), (2.1, 4.6), (2.0, 4.75), (1.85, 4.6), (1.8, 3.9, "5a3019/g"), (0, 3.9)], c + "/g", 20), tube([(2.0, 3.9, 0), (3.1, 3.7, 0), (3.3, 2.4, 0), (2.7, 1.2, 0), (1.98, 1.1, 0)], 0.32, c + "/g", 8, caps=False))
    put("pepper", lathe([(0, 0), (1.5, 0), (1.6, 0.4), (1.1, 1.6), (1.5, 3.2), (1.0, 5.4), (0.85, 7.0, "e8d9b0"), (1.0, 7.1), (0.95, 7.4, DARK + "/g"), (1.4, 8.4), (1.2, 9.6), (0.5, 10.1), (0.55, 10.6), (0, 10.9)], DARK + "/g", 16))
    put("salt", lathe([(0, 0), (1.3, 0), (1.35, 0.2), (1.1, 3.2), (1.1, 3.3, STEEL + "/m"), (1.2, 3.3), (1.15, 4.0), (0.6, 4.5), (0, 4.6)], "fbfbfb/g", 14))
    put("eggcup", lathe([(0, 0), (1.3, 0), (1.35, 0.2), (0.5, 0.7), (0.5, 1.2), (1.35, 2.2), (1.4, 2.9), (1.2, 2.9), (0, 2.0)], "4aa0e0/g", 16), mv(ball(0, 0, 0, 1.12, "f0cda0", 14, 1.3), 0, 3.3, 0))
    put("plate", lathe([(0, 0), (3.6, 0), (6.2, 0.7), (6.4, 0.85), (6.2, 0.95), (3.9, 0.35), (3.7, 0.25, "6aa8d8/g"), (3.3, 0.25, "f7f7f3/g"), (0, 0.25)], "f7f7f3/g", 28))
    put("bowl", lathe([(0, 0), (1.9, 0), (2.0, 0.4), (3.6, 1.6), (4.2, 3.4), (4.05, 3.5), (3.4, 2.7, "fbf7ea"), (0, 2.7)], "f0b23a/g", 22), *[ring(np.cos(a) * r, 2.8, np.sin(a) * r, 0.42, 0.2, c, 10, 5) for a, r, c in ((0, 1.2, "e8b060"), (1.3, 2, "d99a4a"), (2.6, 1.4, "e8b060"), (3.9, 2.1, "d99a4a"), (5.0, 0.9, "e8b060"), (5.6, 2.2, "e8b060"))])
    put("orange", ball(0, 1.95, 0, 1.95, "ff8f1f/s", 16, 0.96), cyl(0, 3.75, 0, 0.18, 0.12, "4a7a2a", seg=6))
    put("apple", lathe([(0, 0.2), (0.6, 0), (1.5, 0.7), (1.95, 2.1), (1.6, 3.4), (0.8, 3.75), (0.15, 3.3), (0, 3.3)], "d8242a/g", 16), tube([(0, 3.3, 0), (0.15, 4.3, 0)], 0.1, DARK, 5), mv(leaf(1.3, 0.4, "5aa83a"), 0.1, 3.9, 0, ay=1.0))
    ban = [(np.cos(a) * 4.2, 0.75 + 0.1 * np.sin(a * 2), np.sin(a) * 4.2 - 3.0) for a in np.linspace(0.45, 2.7, 9)]
    put("banana", tube(ban[:2], 0.25, "6a5a2a", 7, 0.6), tube(ban[1:-1], 0.78, "ffd83a/s", 9), tube(ban[-2:], 0.6, "6a5a2a", 7, 0.25))
    put("cookie", lathe([(0, 0), (2.4, 0), (2.6, 0.3), (2.4, 0.6), (0, 0.78)], "d6964a", 18), *[ball(np.cos(a) * r, 0.68, np.sin(a) * r, 0.3, "4a2a16", 7) for a, r in ((0.2, 1.6), (1.4, 0.8), (2.4, 1.8), (3.6, 1.2), (4.7, 1.9), (5.6, 0.6))])
    bread = [(-2.4, -2.4), (2.4, -2.4), (2.4, 1.0), (2.8, 1.8), (2.2, 2.6), (0, 2.9), (-2.2, 2.6), (-2.8, 1.8), (-2.4, 1.0)]
    put("toast", slab(bread, 0.62, "b8743a"), slab([(x * 0.86, z * 0.86) for x, z in bread], 0.05, "f0cf92", 0, 0.62), box(0.3, 0.66, 0.1, 1.5, 0.45, 1.3, "ffe066/s", 0.12))
    m = STEEL + "/m"
    put("fork", mv(slab(rr(0.62, 6.6, 0.3), 0.2, m), 0, 0.2, 1.8), mv(slab(rr(1.5, 1.8, 0.4), 0.2, m), 0, 0.2, -2.0), *[box(x, 0.2, -3.9, 0.22, 0.2, 2.6, m, 0.03) for x in (-0.6, -0.2, 0.2, 0.6)])
    put("spoon", mv(slab(rr(0.62, 6.6, 0.3), 0.2, m), 0, 0.2, 1.8), mv(lathe([(0, 0), (0.7, 0.1), (1.05, 0.5), (0.95, 0.5), (0, 0.18)], m, 14), 0, 0.05, -2.8, k=1.0))
    put("wspoon", tube([(0, 0.5, -6), (0, 0.5, 6)], 0.36, PALE, 8), mv(ball(0, 0, 0, 1.35, PALE, 12, 0.42), 0, 0.6, -6.8))
    put("rolling", mv(join(cyl(0, 0, 0, 1.5, 12, PALE, seg=16), cyl(0, -2.6, 0, 0.6, 2.8, RED + "/s", seg=10, bev=0.3), cyl(0, 11.8, 0, 0.6, 2.8, RED + "/s", seg=10, bev=0.3)), 0, 1.5, -6, ax=np.pi / 2))
    put("kettle", lathe([(0, 0), (5, 0), (5.4, 0.6), (5.2, 4.5), (3.6, 7.6), (2.4, 8.2, "b82a22/g"), (2.2, 8.6), (0.6, 9.0), (0.5, 9.4, INK), (0.9, 9.9), (0.6, 10.4), (0, 10.5)], "d8362c/g", 24), tube([(4.6, 3.4, 0), (6.6, 5.6, 0), (7.6, 7.6, 0)], 1.0, "d8362c/g", 10, 0.55), tube([(-3.6, 7.6, 0), (-3.2, 11, 0), (0, 12.6, 0), (3.2, 11, 0), (3.6, 7.6, 0)], 0.42, INK + "/s", 8, caps=False))
    put("toaster", box(0, 0.5, 0, 14, 9, 8, "e6ebee/m", 1.4), box(0, 0, 0, 13, 0.8, 7, INK, 0.1), *[box(0, 9.42, z, 10, 0.12, 1.3, "18181c", 0) for z in (-1.7, 1.7)], *[mv(slab(bread, 0.7, "c07a3c"), x, 10.0, 1.7 - 0.35, ax=-np.pi / 2) for x in (-2.7,)], box(7.2, 6, 0, 0.8, 0.8, 1.8, INK, 0.1), mv(cyl(0, 0, 0, 0.8, 0.5, RED + "/g", seg=12), 6.9, 2.6, 2, az=-np.pi / 2))
    put("petbowl", lathe([(0, 0), (4.8, 0), (5.0, 0.3), (4.3, 2.6), (4.0, 2.8), (3.7, 2.4), (3.4, 1.9, "8a5a34"), (0, 2.1)], "e0483a/g", 24), *[ball(np.cos(a) * r, 2.1, np.sin(a) * r, 0.5, c, 7) for a, r, c in ((0.3, 2.2, "7a4a28"), (1.5, 1.2, "9a6a3a"), (2.7, 2.4, "7a4a28"), (3.8, 1.0, "9a6a3a"), (4.9, 2.3, "7a4a28"), (5.8, 1.4, "9a6a3a"))])
    leg = lambda x, z, h, r, c: lathe([(0, 0), (r * 0.8, 0), (r, 0.5), (r, h)], c, 10, x, z)
    CH = "c98a4e/s"
    put("chair", *[leg(x, z, 21, 1.1, CH) for x in (-9, 9) for z in (-9, 9)], box(0, 21, 0, 21, 1.6, 21, CH, 0.5), box(0, 22.5, 0, 18, 1.6, 18, "d8503a", 0.7), *[tube([(x, 22, 9.4), (x, 45, 11.4)], 0.9, CH, 8) for x in (-9, 9)], *[mv(box(0, 0, 0, 18, 3, 1.0, CH, 0.4), 0, y, 9.6 + (y - 22) * 0.08) for y in (30, 36, 42)], *[box(0, 7, z, 17, 1, 0.8, CH, 0.2) for z in (-9, 9)])
    T = "a8683a/s"
    put("tableleg", lathe([(0, 0), (1.5, 0), (1.7, 0.6), (1.4, 1.6), (2.0, 3.5), (1.5, 6), (1.7, 20), (2.4, 24), (1.8, 25), (2.6, 26.5), (2.6, 36)], T, 14))
    F = "eef1f3/s"
    put("fridge", box(0, 1.5, 0, 34, 88, 30, F, 1.5), box(0, 0, 1, 32, 1.6, 28, INK, 0.1), box(0, 56, -15.4, 33.4, 0.7, 0.8, "9aa0a8", 0), *[box(-14, y, -17, 1.2, h, 1.4, "b8bec6/m", 0.4) for y, h in ((36, 17), (60, 12))],
        *[mv(cyl(0, 0, 0, 1.4, 0.4, c + "/g", seg=12), x, y, -15.0, ax=-np.pi / 2) for x, y, c in ((6, 66, RED), (10, 72, YEL), (2, 74, BLUE))], mv(box(0, 0, 0, 7, 9, 0.15, "fff6d8", 0), 6.5, 62, -15.2), *[box(6.5 + dx, 64 + dy, -15.35, w, 0.4, 0.05, c, 0) for dx, dy, w, c in ((0, 4.6, 4.6, "e0483a"), (-0.4, 3.3, 3.8, "3a7fd0"), (0.2, 2.0, 4.4, "3aa845"))])
    put("stove", box(0, 2, 0, 30, 42, 30, F, 0.6), box(0, 0, 1, 29, 2.2, 28, INK, 0.1), box(0, 9, -15.1, 25, 21, 0.8, "2a2c34/g", 0.4), box(0, 32, -16.4, 23, 1, 1, STEEL + "/m", 0.3), *[mv(cyl(0, 0, 0, 1.3, 1.4, INK + "/s", seg=12), x, 38.5, -15, ax=-np.pi / 2) for x in (-11, -6.5, 6.5, 11)], box(0, 44, 0, 30, 0.6, 30, "3a3d46/g", 0.1), *[ring(x, 44.8, z, 3.8, 0.35, INK, 16, 5) for x in (-7.5, 7.5) for z in (-7, 7)])
    CB = "6fa3a0/s"
    put("cupboard", box(0, 4, 0, 40, 39, 28, "5f918e/s", 0.3), box(0, 0, 1.5, 40, 4.2, 25, "3a4a4a", 0), *[box(x, 6, -14.2, 18.6, 35, 0.9, CB, 0.5) for x in (-9.8, 9.8)], *[box(x, 9, -14.7, 13, 29, 0.4, "7fb3b0/s", 0.3) for x in (-9.8, 9.8)], *[ball(x, 24, -15.8, 0.9, "e8c35a/m", 10) for x in (-2.4, 2.4)], box(0, 43, -0.6, 40.4, 1.8, 30, "d9cfc0/g", 0.4))
    put("broom", tube([(0, 7, 0), (0, 72, 0)], 0.75, "3a8fe0/s", 8), box(0, 5.5, 0, 16, 2.6, 3, WOOD, 0.4), *[mv(box(0, 0, 0, 2.6, 6, 2.6, c, 0.1), x, -0.2, 0, az=x * 0.02) for x, c in ((-6.4, "e6c36a"), (-3.2, "d9b45a"), (0, "e6c36a"), (3.2, "d9b45a"), (6.4, "e6c36a"))])


# ---------- the living room and the attic ----------
def living():
    FAB, FA2 = "d9583f", "c24a34"
    put("sofa", box(0, 3, 0, 104, 12, 44, FA2, 2), *[box(x, 14, -2, 40, 8, 38, FAB, 3) for x in (-20.5, 20.5)], box(0, 12, 19, 100, 32, 10, FA2, 4), *[mv(box(0, 0, 0, 39, 22, 8, FAB, 3.5), x, 20, 13.5, ax=0.16) for x in (-20.5, 20.5)], *[box(x, 5, -1, 11, 26, 44, FA2, 4) for x in (-49, 49)], *[cyl(x, 0, z, 1.6, 3.4, DARK, seg=10) for x in (-46, 46) for z in (-18, 18)], mv(box(0, 0, 0, 17, 17, 5, "f0b23a", 2.4), -36, 21.5, 6, ax=0.3, ay=0.35), mv(box(0, 0, 0, 16, 16, 5, "3f8f9a", 2.4), 35, 21.5, 6, ax=0.3, ay=-0.4))
    put("armchair", box(0, 3, 0, 46, 11, 42, "2f7f86", 2), box(0, 13, -3, 30, 8, 34, "3a959c", 3), box(0, 12, 17, 44, 34, 9, "2f7f86", 4), *[box(x, 5, 0, 9, 24, 42, "2f7f86", 3.6) for x in (-20, 20)], *[cyl(x, 0, z, 1.4, 3.4, DARK, seg=10) for x in (-19, 19) for z in (-17, 17)])
    put("lamp", lathe([(0, 0), (8, 0), (8.4, 0.6), (7.6, 1.4), (1.2, 2.2), (0.8, 4), (0.8, 62), (0, 62)], "3a3a42/m", 18), lathe([(11, 58), (7, 76), (6.7, 76), (10.7, 58), (11, 58)], "ffe2a0/e", 20))
    put("tablelamp", lathe([(0, 0), (3.6, 0), (3.9, 0.6), (2.2, 1.6), (4.0, 5), (3.8, 8), (1.0, 11), (0.6, 14), (0, 14)], "4a9ac0/g", 18), lathe([(7.4, 12.5), (4.6, 21), (4.4, 21), (7.2, 12.5), (7.4, 12.5)], "ffe6b0/e", 18))
    put("tv", box(0, 0, 0, 70, 3, 26, DARK + "/s", 0.4), box(0, 14, 0, 70, 2, 26, DARK + "/s", 0.4), *[box(x, 0, 0, 2, 15, 26, DARK + "/s", 0.3) for x in (-34, 34, 0)], box(0, 16, 3, 16, 1, 9, INK, 0.2), box(0, 17, 4, 5, 4, 2, INK, 0.2), box(0, 20, 3, 62, 36, 2.4, INK + "/g", 0.6), box(0, 21.4, 1.7, 59, 33, 0.3, "4a8ae0/e", 0),
        box(-12, 24, 1.5, 22, 12, 0.2, "ff9a3a/e", 0), box(14, 30, 1.5, 18, 16, 0.2, "ffe066/e", 0), box(6, 24, 1.4, 30, 5, 0.2, "3ac07a/e", 0), box(18, 4, -4, 14, 4, 12, "2a2c34/s", 0.4), box(-18, 3, -2, 10, 6, 14, "c8503a", 0.3))
    rng = np.random.default_rng(5)
    cols = ["c8402c", "2f6fb0", "e0a83a", "3f8a5a", "7a4a8a", "d8d0bc", "b0603a", "2a3a5a"]
    books = []
    for sh in range(4):
        x = -21.5
        while x < 20:
            w, h = rng.uniform(1.5, 3.4), rng.uniform(13, 18.5)
            if rng.random() < 0.10:
                x += 4
                continue
            books.append(box(x + w / 2, 4 + sh * 23, -1, w, h, 12, cols[rng.integers(8)] + "/s", 0.2))
            x += w + 0.1
    W2 = "9a6236/s"
    put("bookcase", box(0, 0, 7.4, 50, 98, 1, "7a4a28", 0), *[box(x, 0, 0, 2, 98, 16, W2, 0.2) for x in (-24, 24)], *[box(0, y, 0, 48, 1.8, 16, W2, 0.2) for y in (2, 25, 48, 71, 96)], *books)
    for n, cs in (("a", ("c8402c", "2f6fb0", "e0a83a")), ("b", ("3f8a5a", "d8d0bc", "7a4a8a")), ("c", ("2a3a5a", "e06a3a", "3a9ab0"))):
        y, ms = 0, []
        for i, c in enumerate(cs):
            w, h, d, a = 12 - i * 1.0, 2.0 + 0.5 * ((i * 7) % 3), 9 - i * 0.6, (i - 1) * 0.16
            bk = [box(0, 0, 0, w, 0.3, d, c + "/s", 0.05), box(0, h - 0.3, 0, w, 0.3, d, c + "/s", 0.05), box(-w / 2 + 0.2, 0, 0, 0.45, h, d, c + "/s", 0.1), box(0.2, 0.3, 0, w - 0.6, h - 0.6, d - 0.5, "f2ead2", 0)]
            ms.append(mv(join(bk), 0.6 * (i - 1), y, 0, ay=a))
            y += h
        put("books_" + n, *ms)
    c = "2f6fb0"
    put("book_up", box(0, 0, 0, 2.6, 13, 9.4, "f2ead2", 0), box(-1.4, 0, 0, 0.3, 13.6, 10, c + "/s", 0.05), box(1.4, 0, 0, 0.3, 13.6, 10, c + "/s", 0.05), box(0, 0, -4.9, 3.0, 13.6, 0.4, c + "/s", 0.1), box(0, 9, -5.12, 2.2, 1.6, 0.1, YEL, 0), box(1.6, 7, 0, 0.1, 4, 5, YEL, 0))
    put("remote", mv(join(box(0, 0, 0, 2.6, 1.1, 9.4, "26282f/s", 0.4), *[cyl(x, 1.05, z, 0.32, 0.22, c, seg=8, bev=0.04) for x, z, c in ((-0.7, -3.6, RED), (0.7, -3.6, "8a8f9a"), (-0.7, -2.2, "8a8f9a"), (0, -2.2, "8a8f9a"), (0.7, -2.2, "8a8f9a"), (-0.7, -1.0, "8a8f9a"), (0, -1.0, "8a8f9a"), (0.7, -1.0, "8a8f9a"), (-0.7, 2.6, YEL), (0.7, 2.6, BLUE))], cyl(0, 1.0, 0.9, 0.95, 0.24, "8a8f9a", seg=14, bev=0.05))))
    st = []
    for i in range(12):
        a = 2 * np.pi * i / 12
        st.append(mv(box(0, 0, 0, 1.55, 9.5, 0.2, (RED if i % 2 else WHITE) + "/s", 0), np.sin(a) * 2.8, 0, np.cos(a) * 2.8, ax=0.16, ay=a))
    put("popcorn", *st, cyl(0, 0, 0, 2.7, 9, "f6eeda", 3.8, 12), *[ball(np.cos(a) * r, y, np.sin(a) * r, 1.0, c, 7) for a, r, y, c in [(i * 2.4, 0.7 * np.sqrt(i), 9.6 + 1.2 * (1 - i / 18), ("fff3c8", "ffe28a", "fffbe8")[i % 3]) for i in range(18)]], *[ball(np.cos(a) * r, 0.6, np.sin(a) * r, 0.8, "fff3c8", 7) for a, r in ((0.4, 6), (2.2, 7), (4.1, 6.4))])
    put("sodacup", lathe([(0, 0), (1.9, 0), (2.0, 0.2), (2.35, 3, WHITE + "/s"), (2.5, 4.6, "2a9fd8/s"), (2.9, 8.2), (3.1, 8.3, WHITE + "/g"), (3.1, 8.8), (2.6, 9.1), (0, 9.1)], "2a9fd8/s", 18), tube([(0.6, 9, 0), (0.9, 13, 0), (2.4, 14.4, 0)], 0.3, RED + "/g", 7))
    put("plant", lathe([(0, 0), (6, 0), (6.4, 0.6), (8.4, 13), (8.9, 13.2), (8.9, 15), (7.8, 15), (7.6, 13.6, "4a3020"), (0, 13.8)], "e8e0d0/g", 20), *[mv(leaf(30 + 8 * (i % 3), 5.4, "2f8a3f/s", 0.62, "57a84a"), 0, 13.6, 0, ax=-0.55 - 0.12 * (i % 3), ay=i * 0.79) for i in range(9)], *[tube([(0, 13, 0), (np.sin(i * 1.6) * 3, 30, np.cos(i * 1.6) * 3)], 0.35, "3f7a35", 5) for i in range(4)])
    put("vase", lathe([(0, 0), (2.8, 0), (3.2, 0.6), (4.6, 6), (4.2, 10), (1.9, 13.5), (1.8, 15), (2.7, 16.5), (2.4, 16.5), (1.5, 15), (0, 14)], "3a66b8/g", 20), ring(0, 6, 0, 4.5, 0.25, "f4f0e4/g", 24, 6), ring(0, 9.4, 0, 4.25, 0.2, "f4f0e4/g", 24, 6), *[tube([(0, 14, 0), (np.cos(a) * 3.4, 27 + i, np.sin(a) * 3.4)], 0.22, "3f8a3a", 5) for i, a in enumerate((0.3, 2.2, 4.4))], *[mv(join(ball(0, 0, 0, 1.1, YEL, 8), [mv(ball(0, 0, 0, 1.25, c, 8, 0.5), np.cos(b) * 1.8, 0, np.sin(b) * 1.8) for b in np.linspace(0, 5.03, 5)]), np.cos(a) * 3.5, 28 + i, np.sin(a) * 3.5, ax=0.5, ay=a) for i, (a, c) in enumerate(((0.3, PNK), (2.2, "ff7a5a"), (4.4, "ffffff")))])
    put("coffeetable", box(0, 19, 0, 60, 2.4, 34, WOOD + "/s", 0.6), box(0, 7, 0, 52, 1.4, 28, WOOD + "/s", 0.4), *[lathe([(0, 0), (1.0, 0), (1.3, 0.4), (1.9, 19)], WOOD + "/s", 10, x, z) for x in (-26, 26) for z in (-13, 13)])
    put("gamepad", box(0, 0.6, 0, 8, 2, 4.4, "3a3d4a/s", 0.9), *[mv(cyl(0, 0, 0, 1.5, 5, "3a3d4a/s", 1.1, 12, 0.7), x, 0.2, 1.0, ax=1.75, ay=x * 0.05) for x in (-3.6, 3.6)], *[cyl(x, 2.4, z, 0.4, 0.5, c + "/g", seg=8) for x, z, c in ((2.2, -0.6, RED), (3.2, 0.2, YEL), (2.2, 1.0, GRN), (1.3, 0.2, BLUE))], *[cyl(x, 2.4, 1.2, 0.7, 1.0, INK, 0.85, 10) for x in (-1.4,)], box(-3, 2.5, -0.2, 1.6, 0.35, 0.55, INK, 0.05), box(-3, 2.5, -0.2, 0.55, 0.35, 1.6, INK, 0.05))
    put("clock", box(0, 0, 0, 14, 1.4, 6, DARK + "/g", 0.4), mv(lathe([(0, 0), (6.6, 0), (7, 0.6), (7, 4), (6.4, 4.6), (6.0, 4.2, "fbf6e6"), (0, 4.2)], DARK + "/g", 24), 0, 8.4, 2.4, ax=-np.pi / 2), *[box(np.sin(a) * 5.0, 8.2 + np.cos(a) * 5.0, -1.95, 0.5, 0.5, 0.2, INK, 0) for a in np.linspace(0, 5.76, 12)], mv(box(0, 0, 0, 0.45, 4.2, 0.2, INK, 0), 0, 8.4, -2.05, az=-0.9), mv(box(0, 0, 0, 0.55, 3.0, 0.2, RED, 0), 0, 8.4, -2.1, az=0.7))
    # the attic
    TR, BR = "7a4a2a", "d0a040/m"
    put("trunk", box(0, 0, 0, 40, 17, 23, TR + "/s", 0.6), mv(slab([(np.cos(a) * 11.6, np.sin(a) * 7) for a in np.linspace(0, np.pi, 11)], 40, "6a3e22/s"), 20, 17.4, 0, ay=np.pi / 2, ax=-np.pi / 2), *[box(x, 0, 0, 2.4, 17.4, 23.6, "4a2a16", 0.2) for x in (-13, 13)], *[box(x, 0, z, 3, 3, 3, BR, 0.4) for x in (-19, 19) for z in (-10.6, 10.6)], box(0, 13, -11.9, 4.4, 5.4, 1, BR, 0.3))
    CA, TA = "c89a62", "e6d2a2"
    put("carton", box(0, 0, 0, 24, 18, 20, CA, 0.15), box(0, 0.02, 0, 3, 18.1, 20.2, TA + "/s", 0.02), *[mv(box(0, 0, 0, 24, 0.3, 9.6, "b88a52", 0), 0, 18, s * 10 + s * 4.6, ax=s * 0.25) for s in (-1, 1)], *[mv(box(0, 0, 0, 0.25, 3.4, 0.4, "6a4a2a", 0), 6 + x, 4 + y, -10.1, az=a) for x, y, a in ((0, 0, 0), (-0.7, 2.2, -0.7), (0.7, 2.2, 0.7), (3, 0, 0), (2.3, 2.2, -0.7), (3.7, 2.2, 0.7))])
    put("cartons", box(0, 0, 0, 24, 18, 20, CA, 0.15), box(0, 0.02, 0, 3, 18.1, 20.2, TA + "/s", 0.02), mv(join(box(0, 0, 0, 18, 14, 16, "d2a670", 0.15), box(0, 0.02, 0, 2.6, 14.1, 16.2, TA + "/s", 0.02)), 1.5, 18.1, 0.5, ay=0.35), mv(box(0, 0, 0, 12, 9, 11, "bb8c55", 0.15), -0.5, 32.2, 0, ay=-0.3))
    put("birdcage", cyl(0, 0, 0, 8, 1.4, BR, seg=20), *[tube([(np.cos(a) * 7.4, 1.2, np.sin(a) * 7.4), (np.cos(a) * 7.4, 15, np.sin(a) * 7.4), (np.cos(a) * 5, 20, np.sin(a) * 5), (0, 22.4, 0)], 0.2, BR, 4, caps=False) for a in np.linspace(0, 2 * np.pi, 13)[:-1]], ring(0, 9, 0, 7.4, 0.24, BR, 20, 4), ring(0, 24, 0, 1.5, 0.3, BR, 12, 5, np.pi / 2))
    put("candle", lathe([(0, 0), (3.4, 0), (3.6, 0.5), (1.2, 1.4), (0.7, 3), (1.5, 6), (0.7, 7.6), (1.9, 8.4), (1.9, 9), (0, 9)], BR, 16), cyl(0, 9, 0, 1.1, 9, "f7efd8/s", seg=10), mv(lathe([(0, 0), (0.55, 0.7), (0.4, 1.5), (0, 2.8)], "ffc23a/e", 8), 0, 18.2, 0))
    put("globe", lathe([(0, 0), (4, 0), (4.2, 0.6), (1, 1.6), (0.7, 4.4), (0, 4.4)], DARK + "/g", 16), ball(0, 11, 0, 6.2, "3a8fd0/g", 20), *[mv(ball(0, 0, 0, 1.0, c, 9, 0.16), np.sin(p) * np.cos(a) * 6.1, 11 + np.cos(p) * 6.1, np.sin(p) * np.sin(a) * 6.1, az=-p, ay=-a, k=1.0) for p, a, c in ((1.1, 0, "5fae4a"), (1.5, 0.9, "d8b45a"), (1.9, 2.4, "5fae4a"), (1.2, 3.4, "5fae4a"), (0.7, 5, "f4f4f4"), (1.7, 4.6, "d8b45a"))], mv(tube([(np.cos(a) * 7.2, np.sin(a) * 7.2, 0) for a in np.linspace(-1.75, 1.75, 11)], 0.4, BR, 6), 0, 11, 0, az=0.35))
    put("gramophone", box(0, 0, 0, 13, 6, 13, "7a4524/g", 0.6), cyl(0, 6, 0, 5.4, 0.7, INK + "/g", seg=22), cyl(0, 6.7, 0, 1.6, 0.1, RED, seg=14, bev=0), mv(lathe([(0.8, 0), (0.9, 5), (1.8, 9), (4.4, 12.4), (8.4, 14), (8.0, 14.2), (4.0, 12.7), (1.4, 9), (0.6, 5)], "e0a93a/m", 18), 4.4, 9, 4.4, az=-0.35, ax=-0.95), tube([(4.4, 6, 4.4), (4.4, 9.4, 4.4)], 0.9, BR, 8))
    put("frame", mv(join(box(0, 0, 0, 24, 30, 1.0, "d0a040/s", 0.5), box(0, 2.4, -0.4, 19.4, 25, 0.8, "8fb6c8", 0), box(0, 2.4, -0.5, 19.4, 9, 0.8, "5f8a4a", 0), mv(ball(0, 0, 0, 3, "ffe08a", 12), 4.5, 21, -0.1, k=1), mv(slab([(-7, 0), (7, 0), (1, 9)], 0.2, "7a8f9f"), -2, 11.4, -0.75, ax=-np.pi / 2)), 0, 0, 0, ax=0.2))
    put("hatbox", cyl(0, 0, 0, 9, 9, "e88aa8", seg=24, bev=0.2), cyl(0, 8.4, 0, 9.4, 2.4, "f6f0e4", seg=24, bev=0.3), box(0, 10.8, 0, 19, 0.2, 1.6, "c8506a", 0), box(0, 10.8, 0, 1.6, 0.2, 19, "c8506a", 0), *[mv(ring(0, 0, 0, 1.8, 0.45, "c8506a", 12, 5), x, 12, 0, ax=np.pi / 2, az=0) for x in (-1.9, 1.9)])
    put("oldchair", *[leg_(x, z, 20) for x in (-8, 8) for z in (-8, 8)], box(0, 20, 0, 19, 1.6, 19, "8a5a34", 0.4), *[tube([(x, 20, 8.4), (x * 0.94, 42, 10)], 0.8, "8a5a34", 7) for x in (-8, -4, 0, 4, 8)], box(0, 41, 10, 18, 3, 1.2, "8a5a34", 0.5))
    put("guitar", mv(join(slab([(np.cos(a) * (7.6 - 1.7 * np.sin(a) + 0.9 * np.cos(2 * a)), np.sin(a) * 9.8) for a in np.linspace(0, 2 * np.pi, 29)[:-1]], 3.4, "c87a34/g"), cyl(0, 3.42, 1.4, 2.5, 0.1, INK, seg=16, bev=0), box(0, 3.4, 20, 2.0, 0.9, 27, DARK + "/s", 0.2), box(0, 3.3, 35.4, 3.0, 0.9, 5, INK, 0.3), box(0, 3.4, -4.4, 5, 0.7, 1.2, DARK, 0.2), *[box(x, 4.3, 14, 0.09, 0.09, 38, "e8e8e8/m", 0) for x in (-0.6, -0.2, 0.2, 0.6)]), 0, 9.8, 0, ax=-1.32))
    web = "e8ecf0"
    ms = []
    for i in range(7):
        a = i * np.pi / 12
        ms.append(tube([(0, 0, 0), (np.cos(a) * 30, -np.sin(a) * 30, 0)], 0.09, web, 3, caps=False))
        if i < 6:
            b = (i + 1) * np.pi / 12
            for r in (5, 9, 13, 17, 21, 25):
                m = (a + b) / 2
                ms.append(tube([(np.cos(a) * r, -np.sin(a) * r, 0), (np.cos(m) * r * 0.93, -np.sin(m) * r * 0.93, 0), (np.cos(b) * r, -np.sin(b) * r, 0)], 0.06, web, 3, caps=False))
    put("web", *ms)


def leg_(x, z, h, c="8a5a34"):
    return lathe([(0, 0), (0.8, 0), (1.0, 0.5), (1.2, h)], c, 8, x, z)


# ---------- the playroom ----------
def play():
    cols = [RED, BLUE, YEL, GRN, PUR, ORG]
    # wooden blocks with a simple picture on every side
    for i, (n, c, d) in enumerate((("a", RED, "star"), ("b", BLUE, "dot"), ("c", GRN, "bars"), ("d", ORG, "ring"))):
        face = {"star": lambda: [mv(slab([(np.sin(k * np.pi / 5) * (2.3 if k % 2 == 0 else 1.0), np.cos(k * np.pi / 5) * (2.3 if k % 2 == 0 else 1.0)) for k in range(10)], 0.15, c), 0, 0, 0)],
                "dot": lambda: [cyl(0, 0, 0, 2.0, 0.15, c, seg=18, bev=0.01)], "bars": lambda: [box(x, 0, 0, 0.9, 0.15, 4, c, 0) for x in (-1.5, 0, 1.5)], "ring": lambda: [ring(0, 0, 0, 1.7, 0.4, c, 18, 5)]}[d]
        s = [box(0, 0, 0, 7, 7, 7, "e6c088", 0.35), box(0, 0.5, 0, 6.2, 6.0, 7.12, "f5dcae", 0), box(0, 0.5, 0, 7.12, 6.0, 6.2, "f5dcae", 0)]
        f = join(face())
        s += [mv(f, 0, 3.5, 3.5, ax=np.pi / 2), mv(f, 0, 3.5, -3.5, ax=-np.pi / 2), mv(f, 3.5, 3.5, 0, az=-np.pi / 2), mv(f, -3.5, 3.5, 0, az=np.pi / 2), mv(f, 0, 6.98, 0)]
        put("block_" + n, *s)
    put("tower", *[mv(join(box(0, 0, 0, 6.4, 3.2, 6.4, c + "/g", 0.1), *[cyl(x, 3.15, z, 1.0, 0.7, c + "/g", seg=12, bev=0.1) for x in (-1.6, 1.6) for z in (-1.6, 1.6)]), 0.0, i * 3.2, 0) for i, c in enumerate([RED, YEL, BLUE, GRN, RED, ORG, BLUE, YEL])])
    put("archway", *[box(x, 0, 0, 5, 14, 6, c + "/s", 0.4) for x, c in ((-12, BLUE), (12, BLUE))], box(0, 14, 0, 30, 5, 6, YEL + "/s", 0.4), mv(slab([(-8, 0), (8, 0), (0, 8)], 6, RED + "/s"), 0, 19, 3, ax=-np.pi / 2))
    put("rings", cyl(0, 0, 0, 5.4, 1.2, WOOD, seg=20), *[ring(0, 2.6 + i * 2.5, 0, 3.7 - i * 0.45, 1.35 - i * 0.05, c + "/g", 20, 9) for i, c in enumerate(cols[:5])], ball(0, 15.6, 0, 1.5, RED + "/g", 12))
    put("drum", lathe([(0, 0), (6.4, 0), (6.6, 0.4), (6.6, 1.2, "e0372c/s"), (6.2, 1.3), (6.2, 7.6, YEL + "/g"), (6.6, 7.7), (6.6, 8.9), (6.2, 9.1, "f6eeda"), (0, 9.1)], YEL + "/g", 24), *[tube([(np.cos(a) * 6.35, 1.2, np.sin(a) * 6.35), (np.cos(a + 0.26) * 6.35, 7.7, np.sin(a + 0.26) * 6.35)], 0.14, WHITE, 4, caps=False) for a in np.linspace(0, 2 * np.pi, 13)[:-1]], *[mv(join(tube([(0, 0, -5), (0, 0, 5)], 0.35, PALE, 7), ball(0, 0, -5.4, 0.8, PALE, 9)), x, 9.6, 0.5, ay=a) for x, a in ((-1.4, 0.3), (1.6, -0.4))])
    bars = [box(-10 + i * 2.9, 2.2, 0, 2.4, 0.6, 14 - i * 0.9, c + "/g", 0.15) for i, c in enumerate([RED, ORG, YEL, GRN, TEAL, BLUE, PUR, PNK])]
    put("xylophone", *[mv(box(0, 0, 0, 25, 1.6, 1.8, WOOD, 0.3), 0, 0.5, s * 4.2, ay=-s * 0.12) for s in (-1, 1)], *bars)
    put("rocket", lathe([(0, 3), (2.4, 3), (3.4, 6), (3.8, 11), (3.4, 17), (2.4, 21, RED + "/g"), (1.2, 24), (0, 25.6)], "f4f4f0/g", 20), *[mv(slab([(0, 0), (5.6, -4.6), (5.6, 0), (2.4, 6.4), (0, 7)], 0.8, RED + "/g"), 0, 4.8, 0, ax=-np.pi / 2, ay=a) for a in (0, 2.09, 4.19)], *[mv(join(cyl(0, 0, 0, 1.6, 0.5, YEL + "/g", seg=16), cyl(0, 0.4, 0, 1.15, 0.3, "6ac8f0/g", seg=16)), 0, y, -3.45, ax=-np.pi / 2) for y in (10, 15)], cyl(0, 1.2, 0, 1.8, 2, INK, seg=14))
    RB = "8fb8c8/m"
    put("robot", box(0, 7, 0, 9, 9, 6, RB, 0.6), box(0, 17, 0, 7, 5.6, 5.4, RB, 0.6), cyl(0, 15.9, 0, 1.4, 1.4, INK, seg=10), *[box(x, 0, -0.6, 3, 1.8, 5, RED + "/g", 0.4) for x in (-2.4, 2.4)], *[cyl(x, 1.6, 0, 1.1, 5.6, "6a8a98/m", seg=10) for x in (-2.4, 2.4)], *[mv(cyl(0, 0, 0, 1.0, 0.5, "ffe066/e", seg=12), x, 20.4, -2.6, ax=-np.pi / 2) for x in (-1.7, 1.7)], box(0, 18.2, -2.75, 3.6, 0.7, 0.2, INK, 0), *[tube([(s * 4.6, 14, 0), (s * 6.4, 11.6, -0.5), (s * 6.2, 8.6, -2.6)], 0.8, "6a8a98/m", 8) for s in (-1, 1)], *[mv(ring(0, 0, 0, 1.0, 0.45, RED + "/g", 10, 6), s * 6.2, 7.6, -3.2, ax=0.6) for s in (-1, 1)], tube([(0, 22.4, 0), (0, 25, 0)], 0.2, INK, 5), ball(0, 25.6, 0, 0.7, RED + "/e", 9), box(0, 10, -3.05, 5, 3.4, 0.2, "f0e6cc", 0), *[cyl_z(x, 11.7, -3.15, 0.55, c) for x, c in ((-1.5, RED), (0, YEL), (1.5, GRN))])
    TR = [("engine", RED)]
    wheel = lambda x, z, r, c: mv(cyl(0, -0.35, 0, r, 0.7, c, seg=14), x, r, z, az=np.pi / 2)
    put("train_engine", box(0, 1.4, 0, 3.6, 1.0, 6.2, INK, 0.2), mv(cyl(0, 0, 0, 1.55, 4.0, "2f8a4a/g", seg=16), 0, 3.8, 0.8, ax=-np.pi / 2), box(0, 2.3, 1.7, 3.5, 4.0, 2.4, RED + "/g", 0.2), box(0, 6.2, 1.8, 4.0, 0.5, 3.2, YEL + "/g", 0.2), cyl(0, 5.0, -2.1, 0.5, 1.8, INK, 0.8, 12), cyl(0, 5.0, -0.4, 0.7, 0.9, "e8b93a/m", 0.4, 12), mv(cyl(0, 0, 0, 0.55, 0.4, "ffe9a0/e", seg=10), 0, 4.2, -3.2, ax=-np.pi / 2), *[wheel(x, z, 1.0, RED + "/g") for x in (-1.9, 1.9) for z in (-2.0, 0.2, 2.2)], mv(slab([(-1.8, 0), (1.8, 0), (0, 1.8)], 1.1, YEL + "/g"), 0, 0.6, -3.0, ay=np.pi))
    for n, c, ld in (("a", BLUE, YEL), ("b", YEL, GRN)):
        put("train_wagon_" + n, box(0, 1.4, 0, 3.4, 0.7, 5.4, INK, 0.2), box(0, 2.1, 0, 3.6, 2.0, 5.2, c + "/g", 0.2), *[ball(x, 4.3, z, 0.95, d + "/g", 9) for x, z, d in ((-0.8, -1.5, RED), (0.8, -0.8, ld), (-0.7, 0.5, WHITE), (0.7, 1.3, PNK), (-0.3, 1.8, ld))], *[wheel(x, z, 0.85, c + "/g") for x in (-1.8, 1.8) for z in (-1.6, 1.6)])
    put("dollhouse", box(0, 0, 4, 34, 30, 14, "f6b8cc/s", 0.3), box(0, 0, -3.4, 34, 0.8, 1.6, "e88aa8/s", 0.1), mv(slab([(-20, 0), (20, 0), (0, 15)], 18, "8a5fc8/s"), 0, 30, 12, ax=-np.pi / 2), *[join(box(x, y, -3.2, 6, 7, 0.5, WHITE + "/s", 0.2), box(x, y + 0.7, -3.35, 4.6, 5.6, 0.5, "8fd6f0/g", 0), box(x, y + 0.7, -3.5, 0.5, 5.6, 0.4, WHITE + "/s", 0), box(x, y + 3.2, -3.5, 4.6, 0.5, 0.4, WHITE + "/s", 0)) for x, y in ((-11, 18), (0, 18), (11, 18), (-11, 6), (11, 6))], box(0, 0, -3.2, 6.4, 12, 0.6, "d0486a/s", 0.3), ball(1.9, 6, -3.8, 0.5, "e8c35a/m", 8), cyl(10, 35, 6, 1.8, 9, "f6b8cc/s", seg=4))
    put("ballbig", ball(0, 5.2, 0, 5.2, RED + "/g", 22), ring(0, 5.2, 0, 5.0, 0.62, YEL + "/g", 26, 8), ring(0, 5.2, 0, 5.0, 0.62, WHITE + "/g", 26, 8, np.pi / 2))
    put("football", ball(0, 5.2, 0, 5.2, WHITE + "/s", 22), *[mv(cyl(0, 0, 0, 1.75, 0.16, INK, 1.7, 5, 0.03), *(v(np.sin(p) * np.cos(a), np.cos(p), np.sin(p) * np.sin(a)) * 5.08 + v(0, 5.2, 0)), az=-p, ay=-a) for p, a in [(0, 0)] + [(1.107, k * 1.2566) for k in range(5)] + [(2.034, k * 1.2566 + 0.628) for k in range(5)]])
    put("top", lathe([(0, 0), (0.3, 0.5), (3.6, 4.2), (4.2, 5.4), (3.6, 6.4, YEL + "/g"), (1.0, 7.6), (0.5, 8.2, WOOD), (0.45, 11), (0.8, 11.4), (0, 11.9)], BLUE + "/g", 20))
    put("jackbox", box(0, 0, 0, 8, 8, 8, PUR + "/s", 0.3), *[box(0, 1.6, s * 4.0, 4.6, 4.6, 0.3, YEL + "/s", 0.1) for s in (-1, 1)], mv(box(0, 0, 0, 8.4, 0.7, 8.4, RED + "/s", 0.2), 0, 8, 6.4, ax=-1.2), tube([(np.cos(a * 1.0) * 1.7, 8 + a * 0.33, np.sin(a * 1.0) * 1.7) for a in np.linspace(0, 19, 38)], 0.32, STEEL + "/m", 5), ball(0, 16.6, 0, 2.5, "f2c49a", 14), mv(lathe([(2.4, 0), (1.4, 3), (0, 5.6)], TEAL + "/s", 12), 0, 17.6, 0), ball(0, 23.4, 0, 0.8, YEL, 8), ball(0, 16.5, -2.5, 0.55, RED + "/g", 8), *[ball(x, 17.3, -2.15, 0.36, INK, 7) for x in (-0.85, 0.85)])
    B = "f1efe8/s"
    put("bed", box(0, 13, 0, 100, 5, 170, "c98a4e/s", 0.5), *[box(x, 0, z, 6, 14, 6, "c98a4e/s", 0.5) for x in (-46, 46) for z in (-81, 81)])
    put("toychest", box(0, 0, 0, 38, 18, 22, "3a9ad8/s", 0.6), box(0, 0, 0, 38.4, 3, 22.4, WHITE + "/s", 0.3), mv(box(0, 0, 0, 39, 1.6, 23, "e85a4a/s", 0.5), 0, 18, 11, ax=-0.0), *[ball(x, 20, z, r, c + "/g", 10) for x, z, r, c in ((-10, -2, 4, RED), (0, 1, 3.4, YEL), (9, -3, 4.2, GRN))], *[cyl_z(x, 10, -11.2, 2.4, c) for x, c in ((-11, YEL), (0, WHITE), (11, YEL))])
    put("bunny_dust", *[mv(ball(0, 0, 0, r, c, 9, 0.8), x, y, z) for x, y, z, r, c in ((0, 1.3, 0, 1.7, "8f8a90"), (1.3, 1.0, 0.5, 1.2, "a09aa2"), (-1.2, 0.9, 0.6, 1.3, "9a949c"), (0.3, 2.2, -0.4, 1.1, "aca6ae"), (0.2, 0.8, 1.3, 1.0, "8f8a90"))])


def cyl_z(x, y, z, r, c):
    return mv(cyl(0, 0, 0, r, 0.3, c, seg=16, bev=0.02), x, y, z, ax=-np.pi / 2)


# ---------- the bathroom ----------
def bath():
    P = "f4f7f9/g"
    tubp = [(rr(84, 40, 17, 6), 27.0), (rr(78, 34, 14.5, 6), 27.0), (rr(72, 29, 12, 6), 9.0)]
    def wall(a, b, ya, yb, c, inv=False):
        s, V, N, T = ink(c), [], [], []
        n = len(a)
        for i in range(n):
            j = (i + 1) % n
            q = [v(a[i][0], ya, a[i][1]), v(a[j][0], ya, a[j][1]), v(b[j][0], yb, b[j][1]), v(b[i][0], yb, b[i][1])]
            m = np.cross(q[2] - q[0], q[1] - q[0])
            m = m / max(np.linalg.norm(m), 1e-9)
            k = len(V)
            V += q
            N += [m] * 4
            T += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
        return np.array(V), np.array(N), np.full(len(V), s), np.array(T)
    put("bathtub", wall(rr(66, 26, 10, 6), rr(84, 40, 17, 6), 4, 27, P), wall(rr(84, 40, 17, 6), rr(84, 40, 17, 6), 27, 28.6, P), wall(rr(84, 40, 17, 6), rr(76, 32, 14, 6), 28.6, 28.8, P), wall(rr(76, 32, 14, 6), rr(68, 26, 11, 6), 28.8, 20, "dfe9ee/g"), slab(rr(69, 27, 11, 6), 0.4, "8fdcf2/g", 0, 20.0, 0), *[mv(ball(0, 0, 0, r, "ffffff", 10), x, 21 + r * 0.4, z) for x, z, r in ((-20, 4, 4), (-14, -5, 5), (-25, -3, 3.4), (-9, 3, 3.6), (18, 5, 4.4), (24, -2, 3.8), (12, -6, 3))], *[lathe([(0, 0), (2.4, 0), (2.8, 1.4), (1.6, 3), (2.2, 6)], "e0b84a/m", 10, x, z) for x in (-27, 27) for z in (-9, 9)], tube([(38, 27, 0), (38, 38, 0), (35, 41, 0), (31, 40, 0), (30.4, 37.5, 0)], 1.1, STEEL + "/m", 9), *[join(cyl(38, 28, z, 1.0, 5, STEEL + "/m", seg=10), ring(38, 33.6, z, 1.7, 0.45, STEEL + "/m", 10, 6)) for z in (-6, 6)])
    put("toilet", lathe([(0, 0), (6, 0), (6.4, 1), (4.6, 6), (5.6, 12), (9.4, 18), (9.8, 19.4), (0, 19.4)], P, 22, 0, -3), mv(lathe([(0, 0), (10.2, 0), (10.4, 0.8), (9.8, 1.6), (0, 2)], "ffffff/g", 24), 0, 19.6, -3), box(0, 18, 11, 21, 19, 9, P, 1.4), box(0, 37, 11, 22, 1.8, 10, P, 0.7), mv(cyl(0, 0, 0, 1.0, 0.8, STEEL + "/m", seg=12), 0, 38.6, 11))
    put("basin", lathe([(0, 0), (6.4, 0), (6.8, 0.8), (4.2, 4), (3.6, 28), (5, 33), (14, 38), (15.6, 42), (15, 42.6), (13.4, 41), (6, 37), (0, 36.6)], P, 26), tube([(0, 41.4, 12), (0, 48, 12), (0, 49.6, 9), (0, 48, 6)], 1.0, STEEL + "/m", 9), *[cyl(x, 41, 12, 1.3, 3.4, STEEL + "/m", seg=10) for x in (-5, 5)])
    for n, c, cap, w in (("a", "ff7aa8", "fff6fa", 1.0), ("b", "3ac0b0", "fff2c0", 1.0), ("c", "8f6fe0", "f4f4ff", 1.0)):
        put("shampoo_" + n, mv(join(lathe([(0, 0), (2.1, 0), (2.4, 0.4), (2.5, 3, "fbfbf6/s"), (2.52, 3), (2.52, 6.4, c + "/g"), (2.5, 6.4), (2.3, 9.4), (1.2, 10.6), (1.1, 10.8, cap + "/g"), (1.4, 10.8), (1.4, 12.8), (1.1, 13.1), (0, 13.1)], c + "/g", 18), cyl_z(0, 4.7, -2.45, 1.1, c)), 0, 0, 0))
    put("pump", lathe([(0, 0), (2.4, 0), (2.7, 0.4), (2.7, 6.4), (1.2, 7.6), (1.1, 8.6, STEEL + "/m"), (0.4, 8.7), (0.4, 11), (0, 11)], "ffb84a/g", 18), box(-0.8, 10.8, 0, 3.6, 0.8, 1.2, STEEL + "/m", 0.3))
    put("soap", mv(box(0, 0, 0, 5.2, 2.0, 3.4, "8fe0c0/g", 0.85), 0, 0.9, 0), slab(rr(6.6, 4.8, 1.6), 0.8, "f4f0e8/g"), *[ball(x, y, z, r, "ffffff", 8) for x, y, z, r in ((1.8, 2.9, 0.8, 0.7), (2.6, 2.5, 0, 0.5), (1.4, 3.1, -0.3, 0.45))])
    put("brush", mv(join(slab(rr(1.1, 11, 0.5), 0.7, "ff5a7a/g", 0, 0, 2), *[box(0, 0.7, -2.6 + i * 0.62 - 0.6, 0.9, 1.2, 0.5, ("ffffff", "6ac8f0")[i % 2], 0.03) for i in range(5)]), 0, 0.05, 0))
    put("brushcup", lathe([(0, 0), (2.2, 0), (2.4, 0.3), (2.6, 6), (2.4, 6), (2.2, 1), (0, 0.8)], "7ac8e8/g", 18), *[mv(join(box(0, 0, 0, 0.9, 12, 0.5, c + "/g", 0.2), box(0, 9.4, -0.6, 0.8, 2.4, 0.9, "ffffff", 0.05)), x, 0.9, z, az=a, ay=b) for x, z, a, b, c in ((0.4, 0.3, -0.16, 0.3, RED), (-0.6, -0.3, 0.17, 2.2, YEL))])
    put("paste", mv(join(lathe([(0, 0), (0.85, 0), (0.85, 1.4, "f6f8fa/g"), (1.0, 1.5), (1.7, 2.2), (1.7, 5, RED + "/g"), (1.65, 5), (1.5, 8, "3a8fe0/g"), (1.4, 8), (1.1, 11.5), (0, 11.5)], "f6f8fa/g", 16)), 0, 1.2, -5, ax=np.pi / 2, k=1.0), box(0, 0.3, 6.6, 3.8, 0.4, 0.8, "f6f8fa/g", 0.1))
    roll = lambda y: lathe([(0.9, y), (2.9, y), (3.0, y + 0.15), (3.0, y + 4.85), (2.9, y + 5), (0.9, y + 5), (0.9, y + 0.1)], "fbfaf7", 20)
    put("roll", roll(0), lathe([(0.85, 0.1), (0.95, 0.1), (0.95, 5.05), (0.8, 5.05), (0.8, 0.1)], "b98a5a", 12), mv(box(0, 0, 0, 0.12, 0.1, 5, "fbfaf7", 0), 0, 0, 0))
    put("rolls", *[mv(roll(0), x, y, z) for x, y, z in ((-3.1, 0, 0), (3.1, 0, 0), (0, 0, 5.3), (0, 5, 1.8))])
    for n, c, s in (("a", "ff8a6a", WHITE), ("b", "5ab8d8", WHITE), ("c", "ffd05a", "e87a3a")):
        t = [(np.cos(a) * (0.5 + a * 0.115), np.sin(a) * (0.5 + a * 0.115)) for a in np.linspace(0, 18, 46)]
        put("towelroll_" + n, mv(cyl(0, 0, 0, 2.8, 14, c, seg=20, bev=0.6), 0, 2.8, -7, ax=np.pi / 2), *[mv(ring(0, 0, 0, 2.78, 0.16, s, 20, 5), 0, 2.8, z, ax=np.pi / 2) for z in (-5, -4.2, 5, 4.2)], *[mv(tube([(p[0], 0, p[1]) for p in t], 0.1, s, 4, caps=False), 0, 2.8, z, ax=np.pi / 2) for z in (-7.0, 7.0)])
    put("towels", *[box(0, i * 3.4, 0, 18 - i * 0.4, 3.3, 13 - i * 0.3, c, 1.2) for i, c in enumerate(("5ab8d8", "f6f3ea", "ff8a6a", "ffd05a", "f6f3ea"))])
    put("sponge", box(0, 0, 0, 6.4, 2.6, 4.2, "ffd23f", 0.4), box(0, 2.5, 0, 6.4, 0.9, 4.2, "3aa86a", 0.2), *[cyl(x, 3.35, z, 0.35, 0.06, "2f8a55", seg=8, bev=0) for x, z in ((-2, 1), (0.4, -1), (1.8, 0.9), (-0.8, 0.3))])
    put("comb", box(0, 0.1, 1.2, 13, 0.7, 1.3, "8a4fd0/g", 0.2), *[box(-6 + i * 0.63, 0.1, -0.6, 0.3, 0.6, 2.8, "8a4fd0/g", 0) for i in range(20)])
    put("bucket", lathe([(0, 0), (6, 0), (6.2, 0.4), (8, 14), (8.4, 14.2), (8.2, 14.8), (7.7, 14.4), (6, 1.4), (0, 1.2)], "3a8fe0/g", 22), tube([(-8, 13.6, 0), (-7.4, 18, 0), (0, 21, 0), (7.4, 18, 0), (8, 13.6, 0)], 0.3, STEEL + "/m", 6, caps=False))
    put("basket", lathe([(0, 0), (9, 0), (9.4, 0.5), (10.6, 26), (11.4, 26.4), (11.2, 28), (10, 27.4), (9.6, 22, "f4f0e4"), (0, 24)], "d8b07a", 20), *[ring(0, y, 0, 9.5 + y * 0.045, 0.5, "c49a62", 22, 5) for y in range(2, 26, 4)], *[mv(box(0, 0, 0, 9, 3, 7, c, 1.4), x, 23.5, z, ay=a, az=b) for x, z, a, b, c in ((-2, 1, 0.3, 0.2, "5ab8d8"), (3, -2, 1.2, -0.3, "e85a7a"))])
    put("scale", box(0, 0.6, 0, 20, 1.6, 20, "e8edf0/g", 0.6), box(0, 2.1, -6.6, 8, 0.2, 3.4, "2a2c34/g", 0), *[cyl(x, 0, z, 1, 0.8, INK, seg=10) for x in (-8, 8) for z in (-8, 8)])
    put("plunger", lathe([(0, 0), (4, 0), (4.4, 0.4), (4.0, 2.6), (2.2, 4.6), (1.0, 5.2), (0, 5.2)], "c8352c/s", 18), tube([(0, 5, 0), (0, 26, 0)], 0.6, PALE, 8))


# ---------- the garden ----------
def garden():
    TC = "c8683c"
    put("pot", lathe([(0, 0), (4.2, 0), (4.4, 0.4), (5.8, 8.4), (6.4, 8.5), (6.5, 10.6), (5.8, 10.7), (5.5, 9.4, "4a3222"), (0, 9.6)], TC, 20), *[mv(leaf(10, 2.4, "4aa83f/s", 0.5, "6fc05a"), 0, 9.4, 0, ax=-0.7 - 0.2 * (i % 2), ay=i * 1.05) for i in range(6)], *[join(tube([(0, 9, 0), (np.cos(i * 2.1) * 2.6, 18, np.sin(i * 2.1) * 2.6)], 0.22, "3f8a35", 5), mv(join(ball(0, 0, 0, 0.9, YEL, 8), [mv(ball(0, 0, 0, 1.1, c, 8, 0.45), np.cos(b) * 1.5, 0, np.sin(b) * 1.5) for b in np.linspace(0, 5.24, 6)]), np.cos(i * 2.1) * 2.7, 18.4, np.sin(i * 2.1) * 2.7, ax=0.5, ay=i * 1.0)) for i, c in enumerate((PNK, "ffffff", "ff7a4a"))])
    put("pots", *[mv(lathe([(0, 0), (4.2, 0), (4.4, 0.4), (5.8, 8.4), (6.4, 8.5), (6.5, 10.6), (5.8, 10.7), (5.4, 8.6), (0, 8.4)], c, 18), 0.3 * (i % 2), i * 3.0, 0) for i, c in enumerate((TC, "b85a32", "d2743f", TC))])
    put("potlying", mv(lathe([(0, 0), (4.2, 0), (4.4, 0.4), (5.8, 8.4), (6.4, 8.5), (6.5, 10.6), (5.8, 10.7), (4.2, 1.2, "7a3e22"), (0, 1.0)], TC, 20), 0, 6.1, -5, ax=np.pi / 2 - 0.12))
    put("can", lathe([(0, 0), (6.4, 0), (6.8, 0.5), (6.2, 13), (5.2, 14), (3.4, 14.2), (3.4, 13.4, "2a4a3a"), (0, 13.4)], "3f9a6a/g", 22), tube([(5.6, 3, 0), (13, 11.6, 0), (16, 15, 0)], 1.1, "3f9a6a/g", 9, 0.8), mv(cyl(0, 0, 0, 0.8, 1.8, "e8c35a/m", 2.6, 14), 15.6, 14.4, 0, az=-0.85), tube([(-4.8, 13.6, 0), (-3, 19, 0), (2.6, 19.4, 0), (4.6, 14, 0)], 0.6, "3f9a6a/g", 8, caps=False), tube([(-6, 11.4, 0), (-10.4, 10, 0), (-10.6, 5, 0), (-6.6, 3, 0)], 0.6, "3f9a6a/g", 8, caps=False))
    put("trowel", mv(join(cyl(0, 10, 0, 1.0, 7, "e0483a/s", 1.2, 12, 0.5), tube([(0, 6, 0.6), (0, 10.4, 0)], 0.45, STEEL + "/m", 7), mv(slab([(0, -9), (2.4, -6), (2.8, 2), (1.6, 3.4), (-1.6, 3.4), (-2.8, 2), (-2.4, -6)], 0.35, STEEL + "/m"), 0, 3.4, 0.4, ax=-np.pi / 2)), 0, -3.4, 0, ax=0.22))
    rng = np.random.default_rng(11)
    G1, G2 = "3f9a3a/s", "62b54a"
    def truss(y, a, n, c):
        s = [tube([(0, y, 0), (np.cos(a) * 3.6, y - 0.4, np.sin(a) * 3.6)], 0.25, "4a8a3a", 5)]
        for i in range(n):
            r = 2.0 + i * 1.9
            s.append(ball(np.cos(a) * r + (i % 2) * 0.8, y - 1.6 - (i % 2) * 1.4, np.sin(a) * r - (i % 2) * 0.8, 1.5, c[i % len(c)] + "/g", 11, 0.9))
        return s
    def tomplant(h, seed):
        q = np.random.default_rng(seed)
        ms = [tube([(0.6, 0, 0.4), (0.6, h + 5, 0.4)], 0.42, "c9a25e", 6), tube([(0, 0, 0), (0.5, h * 0.3, -0.4), (-0.3, h * 0.65, 0.5), (0.3, h, 0)], 0.6, "5a9a42", 7, 0.3)]
        for i in range(int(h / 4.2)):
            y, a = 6 + i * 4.2, i * 2.4 + q.uniform(-0.3, 0.3)
            for k in (-0.45, 0, 0.45):
                ms.append(mv(leaf(9.5 - y * 0.05, 2.0, G1 if (i + (k == 0)) % 2 else G2, 0.42, G2), 0, y, 0, ax=-0.35, ay=a + k))
        for i, y in enumerate((h * 0.3, h * 0.52, h * 0.72)):
            ms += truss(y, i * 2.2 + 0.7, 3, ("d92a1c", "e8542e", "f0a03a") if i else ("d92a1c", "c8221a"))
        return ms
    put("tomatoplant_a", *tomplant(46, 1))
    put("tomatoplant_b", *tomplant(56, 2))
    pet = [mv(leaf(8, 1.9, "ffc21f/s", 0.12, "f0a818"), 0, 0, 0, ay=i * 2 * np.pi / 16) for i in range(16)]
    head = join(lathe([(0, -0.8), (4.0, -0.4), (4.4, 0.4), (3.6, 1.3), (0, 1.7)], "6a3e1e", 18), pet)
    put("sunflower", tube([(0, 0, 0), (1, 34, 0), (0.4, 72, -1)], 1.1, "5a9a3f", 8, 0.8), mv(head, 0.3, 73, -2, ax=-1.15), *[mv(leaf(17, 6, G1, 0.35, G2), 0.6, y, 0, ax=-0.3, ay=a) for y, a in ((18, 0.4), (28, 2.6), (40, 4.6), (52, 1.4))])
    for n, c in (("a", "e8324a"), ("b", "ffb81f"), ("c", "b04fd0")):
        put("tulip_" + n, tube([(0, 0, 0), (0.4, 9, 0.2), (0, 18, 0)], 0.42, "5aa845", 6), lathe([(0, 17.6), (1.5, 18.4), (2.3, 20.4), (2.2, 22.4), (1.6, 24), (1.3, 23.6), (1.5, 21), (0, 19.6)], c + "/s", 12), *[mv(leaf(15, 1.9, G1, 0.12, G2), 0, 0.2, 0, ax=-1.15, ay=a) for a in (0.5, 2.7, 4.6)])
    def grass(n, h, s, spread):
        q = np.random.default_rng(s)
        V, N, S, T = [], [], [], []
        c = [ink(x) for x in ("4f9f3a", "6cb84a", "3f8a34")]
        for i in range(n):
            a, r = q.uniform(0, 6.28), spread * np.sqrt(q.uniform(0, 1))
            x, z, w, H = np.cos(a) * r, np.sin(a) * r, q.uniform(0.28, 0.5), h * q.uniform(0.6, 1.15)
            d, o = q.uniform(0, 6.28), q.uniform(0.1, 0.42) * H
            sx, sz = np.cos(d) * w, np.sin(d) * w
            bx, bz = -np.sin(d) * o, np.cos(d) * o
            for side in (1, -1):
                b = len(V)
                for t, k in ((0, 1.0), (0.5, 0.8), (1, 0.06)):
                    for e in (-1, 1):
                        V.append((x + sx * k * e + bx * t * t, H * t, z + sz * k * e + bz * t * t))
                        N.append((-np.sin(d) * side * 0.5, 0.85, np.cos(d) * side * 0.5))
                        S.append(c[i % 3])
                for t in ([0, 2, 3], [0, 3, 1], [2, 4, 5], [2, 5, 3]):
                    T.append([b + k for k in (t if side > 0 else t[::-1])])
        return np.array(V), np.array(N), np.array(S), np.array(T)
    put("grass_a", grass(16, 7, 1, 3.0))
    put("grass_b", grass(12, 11, 2, 2.4))
    put("clover", *[join(tube([(x, 0, z), (x + 0.3, h, z)], 0.14, "4f9a3a", 4, caps=False), [mv(leaf(1.7, 0.95, "4aa845", 0.1, "6cc05a"), x + 0.3, h, z, ay=k * 2.09 + x) for k in range(3)]) for x, z, h in ((0, 0, 3.6), (2.1, 0.8, 2.8), (-1.6, 1.4, 3.1), (0.5, -2, 2.6), (-1.9, -1.2, 3.8))])
    put("mushrooms", *[join(lathe([(0, 0), (0.75 * k, 0), (0.55 * k, 2.2 * k), (0.6 * k, 3.4 * k), (0, 3.4 * k)], "f2e6cc", 10, x, z), mv(lathe([(0, 0), (2.4 * k, 0.1 * k), (2.6 * k, 0.6 * k, c + "/s"), (1.9 * k, 1.8 * k), (0, 2.4 * k)], "e8d8b8", 16), x, 3.2 * k, z), [ball(x + np.cos(a) * 1.4 * k, 5.0 * k, z + np.sin(a) * 1.4 * k, 0.32 * k, "fff8ea", 6, 0.6) for a in (0, 2.1, 4.2)]) for x, z, k, c in ((0, 0, 1.5, "d8382c"), (4.2, 1.2, 0.95, "e0503a"), (-3.0, 2.4, 0.8, "d8382c"))])
    def stone(s, c):
        q = np.random.default_rng(s)
        m = ball(0, 0, 0, 1, c, 11, 0.7)
        V = m[0] * v(q.uniform(4, 6), q.uniform(3.6, 5), q.uniform(3.6, 5.4))
        V = V * (1 + 0.10 * np.sin(V[:, :1] * 1.3 + s) * np.cos(V[:, 2:] * 1.1))
        return V + v(0, 1.8, 0), m[1], m[2], m[3]
    put("stone_a", stone(1, "98948c"))
    put("stone_b", stone(5, "b0a694"))
    put("acorn", lathe([(0, 0), (0.7, 0.3), (1.3, 1.6), (1.35, 2.6, "7a5230"), (1.6, 2.6), (1.5, 3.4), (0.5, 4.0), (0.2, 4.6), (0, 4.6)], "c08a3c/g", 14), mv(leaf(7, 2.6, "c8762c", 0.15, "a85a22"), 1, 0.2, 0, ay=0.8), mv(leaf(6, 2.2, "d99a3a", 0.12, "b8742a"), -1, 0.2, 0.5, ay=3.4))
    put("fence", *[join(box(i * 11 - 27.5, 0, 0, 9, 78 + 0.0 * i, 2, c, 0.4), mv(slab([(-4.5, 0), (4.5, 0), (0, 6)], 2, c), i * 11 - 27.5, 78, 1, ax=-np.pi / 2)) for i, c in enumerate(("e8e2d2", "ded7c4", "ece6d8", "e2dbc9", "e8e2d2", "dcd4c0"))], *[box(0, y, 2, 66, 5, 2, "d4ccb8", 0.3) for y in (18, 56)])
    bark = lathe([(0, 0), (20, 0), (15, 5), (12.5, 16), (12, 60), (13, 120)], "7a5a3e", 14)
    V = bark[0].copy()
    a = np.arctan2(V[:, 2], V[:, 0])
    k = 1 + 0.10 * np.sin(a * 7) + 0.05 * np.sin(a * 3 + V[:, 1] * 0.08)
    V[:, 0] *= k
    V[:, 2] *= k
    put("tree", (V, bark[1], bark[2], bark[3]), *[mv(ball(0, 0, 0, 5, "5f8a4a", 10, 0.4), np.cos(q) * 15, 3, np.sin(q) * 15) for q in (0.4, 2.4, 4.4)])
    hill = lathe([(24, 0), (18, 3), (11, 8.4), (5, 12.6), (3, 13.6), (2.2, 13.2, "4a3018"), (1.4, 10), (0, 10)], "a9713c", 22)
    V = hill[0].copy()
    a = np.arctan2(V[:, 2], V[:, 0])
    k = 1 + 0.07 * np.sin(a * 5) + 0.05 * np.sin(a * 9 + 1)
    V[:, 0] *= k
    V[:, 2] *= k
    put("anthill", (V, hill[1], hill[2], hill[3]), *[ball(np.cos(q) * r, 0.5, np.sin(q) * r, 1.1, c, 7) for q, r, c in ((0.5, 23, "b9824a"), (1.9, 25, "9a6432"), (3.0, 22.6, "b9824a"), (4.4, 24.6, "9a6432"), (5.5, 23.4, "b9824a"))])
    put("hose", *[ring(0, 0.9 + i * 1.6, 0, 9 - (i % 2) * 1.2, 0.85, "3fae5a/g", 28, 7) for i in range(4)], tube([(9, 1, 0), (14, 0.9, 4), (18, 0.9, 2), (23, 0.9, 5)], 0.85, "3fae5a/g", 7), mv(cyl(0, 0, 0, 1.1, 3.4, "e8c35a/m", 0.6, 10), 23, 0.9, 5, ax=np.pi / 2, ay=1.1))
    put("strawberries", *[join(mv(lathe([(0, 0), (0.7, 0.4), (1.7, 2.2), (1.5, 3.2), (0, 3.7)], "e0263a/g", 12), x, 0, z, ax=t), mv(join([leaf(1.5, 0.5, "4aa845", 0.2) for _ in (0,)], [mv(leaf(1.5, 0.5, "4aa845", 0.2), 0, 0, 0, ay=b) for b in (1.26, 2.5, 3.8, 5.0)]), x, 3.6, z, ax=t)) for x, z, t in ((0, 0, 0.1), (3.6, 1, -0.2), (-2.6, 2.6, 0.2))], *[mv(leaf(7, 3.4, G1, 0.5, G2), 0, 0, 0, ax=-0.7, ay=b) for b in (0.8, 2.4, 3.9, 5.4)])
    put("dandelion", tube([(0, 0, 0), (0.6, 12, 0), (0, 22, 0)], 0.3, "7ab85a", 5), *[tube([(0, 22, 0), (np.sin(p) * np.cos(a) * 3.6, 22 + np.cos(p) * 3.6, np.sin(p) * np.sin(a) * 3.6)], 0.05, "e8ecec", 3, caps=False) for p in (0.3, 0.9, 1.5, 2.1) for a in np.linspace(p, p + 5.6, 8)], *[ball(np.sin(p) * np.cos(a) * 3.8, 22 + np.cos(p) * 3.8, np.sin(p) * np.sin(a) * 3.8, 0.5, "ffffff", 5) for p in (0.3, 0.9, 1.5, 2.1) for a in np.linspace(p, p + 5.6, 8)], *[mv(leaf(10, 1.6, G1, 0.2, G2), 0, 0, 0, ax=-0.2, ay=b) for b in (0.3, 1.6, 2.8, 4.1, 5.3)])
    put("crate", *[box(0, 1 + i * 4, z, 30, 3.2, 0.9, PALE, 0.15) for i in range(4) for z in (-10, 10)], *[box(x, 1 + i * 4, 0, 0.9, 3.2, 20, "d2a66c", 0.15) for i in range(4) for x in (-15, 15)], *[box(x, 0, z, 2, 17, 2, "c0925a", 0.2) for x in (-14, 14) for z in (-9, 9)], box(0, 0.6, 0, 29, 0.6, 19, "c0925a", 0), *[ball(x, 15.4, z, 3.0, c + "/g", 11, 0.9) for x, z, c in ((-10, -5, "d92a1c"), (-4, 4, "e8542e"), (2, -5, "d92a1c"), (8, 3, "d92a1c"), (-11, 5, "c8221a"), (10, -5, "e8542e"))])


# ---------- the garden's beds (2026-12-31): light shapes, planted by the hundred ----------
def plants():
    G1, G2, G3, G4 = "3f9a3a", "62b54a", "2f7a36", "8cc95a"
    up = lambda m, x, y, z, a, t: mv(m, x, y, z, ax=t, ay=a)            # a leaf from (x, y, z), turned a, raised by -t
    stem = lambda x, z, h, c="4f9a3a", r=0.16, dx=0.0, dz=0.0: tm.tube([(x, 0, z), (x + dx * 0.4, h * 0.55, z + dz * 0.4), (x + dx, h, z + dz)], r, ink(c), 3, r * 0.6)

    def scatter(q, n, R):
        return [(np.cos(i * 2.39996) * R * np.sqrt((i + 0.4) / n) + q.uniform(-0.4, 0.4), np.sin(i * 2.39996) * R * np.sqrt((i + 0.4) / n) + q.uniform(-0.4, 0.4)) for i in range(n)]

    def disc(x, y, z, r, c, k=6, tilt=(0.0, 0.0), rise=0.0, inner=None):
        """a flat flower: k petals round a middle, seen from both sides"""
        s, m = ink(c), ink(inner or c)
        V, N, S, T = [], [], [], []
        for side in (1, -1):
            b = len(V)
            V.append((0, 0.0, 0)); N.append((0, side, 0)); S.append(m)
            for i in range(k * 2):
                a = np.pi * i / k
                rr_ = r if i % 2 == 0 else r * 0.55
                V.append((np.cos(a) * rr_, rise * rr_, np.sin(a) * rr_)); N.append((np.cos(a) * 0.3, side, np.sin(a) * 0.3)); S.append(s)
            for i in range(k * 2):
                t = [b, b + 1 + i, b + 1 + (i + 1) % (k * 2)]
                T.append(t if side < 0 else t[::-1])
        return mv((np.array(V, float), np.array(N, float), np.array(S), np.array(T)), x, y, z, ax=tilt[0], az=tilt[1])

    def fern(name, fronds, L, seed):
        q = np.random.default_rng(seed)
        ms = []
        for i in range(fronds):
            a, lean, l = i * 2.39996, q.uniform(0.75, 1.15), L * q.uniform(0.8, 1.1)
            pts = [(0, np.sin(min(t * 1.9, 2.2)) * l * 0.62 * lean, t * l * 0.95) for t in np.linspace(0, 1, 6)]
            f = [tm.tube(pts, 0.17, ink(G3), 3, 0.05)]
            P = np.array(pts)
            for k in range(11):
                u = 0.12 + 0.83 * k / 10
                at = np.array([np.interp(u, np.linspace(0, 1, 6), P[:, j]) for j in range(3)])
                w = l * 0.27 * np.sin(np.pi * (0.16 + 0.80 * u)) ** 0.8
                for sx in (-1, 1):
                    f.append(mv(leaf(w, w * 0.16, G2 if (i + k) % 3 else G1, 0.10, G3, 2), *at, ay=sx * 1.25, ax=0.12))
            ms.append(mv(join(f), 0, 0, 0, ay=a))
        put(name, *ms)
    fern("fern_a", 8, 15, 1)
    fern("fern_b", 6, 9, 2)

    q = np.random.default_rng(4)
    for n, c, c2 in (("a", "4f9f58", "dfeab0"), ("b", "5d9c8a", "4a8576")):         # hosta: broad leaves with a pale rim
        ms = []
        for i in range(15):
            a, r = i * 2.39996, 0.35 + 0.05 * i
            L = 6.0 + 0.32 * i
            l = leaf(L, 2.5 + 0.05 * i, c, 0.42, c2, 4)
            if c2 == "dfeab0":
                l[2][np.arange(len(l[2])) % 3 != 1] = ink("a9cf74")
            ms.append(up(l, np.cos(a) * 0.3, 0.2 + (15 - i) * 0.28, np.sin(a) * 0.3, a, -1.15 + 0.062 * i))
        put("hosta_" + n, *ms)

    for n, c, d in (("lavender", "8a63d8", "a98af0"), ("salvia", "d8324a", "f0606a")):          # spikes
        ms = []
        for i, (x, z) in enumerate(scatter(q, 17, 2.7)):
            h = q.uniform(9.5, 13.5)
            ms.append(stem(x * 0.5, z * 0.5, h, "7fa86a", 0.13, x * 0.7, z * 0.7))
            for k in range(5):
                ms.append(mv(disc(0, 0, 0, 0.62 - 0.06 * k, c if k % 2 else d, 3, (0, 0), 0.5), x * 1.2, h - 2.4 + k * 0.62, z * 1.2, ay=k * 0.9))
        ms += [up(leaf(5.5, 0.5, "8fae7a", 0.15, None, 2), 0, 0.2, 0, a, -1.0) for a in np.linspace(0, 5.7, 9)]
        put(n, *ms)

    for n, c, mid, k, R in (("daisies", "fdfdf6", "ffc62a", 9, 1.55), ("coneflowers", "ee6fae", "b0501e", 8, 1.75), ("marigolds", "ff9a1e", "e0661a", 10, 1.25)):
        ms = []
        for i, (x, z) in enumerate(scatter(q, 9, 3.4)):
            h = q.uniform(7.0, 13.0) if n != "marigolds" else q.uniform(3.6, 6.2)
            t = (q.uniform(-0.45, 0.45), q.uniform(-0.45, 0.45))
            ms += [stem(x, z, h, "4f9a3a", 0.14), disc(x, h, z, R, c, k, t, -0.12 if n == "coneflowers" else 0.1), mv(disc(0, 0, 0, R * 0.36, mid, 4, (0, 0), 0.0), x, h + 0.16, z, ax=t[0], az=t[1]), mv(disc(0, 0, 0, R * 0.26, mid, 4, (0, 0), 0.0), x, h + 0.34, z, ax=t[0], az=t[1])]
        ms += [up(leaf(q.uniform(4, 6.5), 0.75, G1 if i % 2 else G2, 0.25, G3, 2), x * 0.6, 0.2, z * 0.6, i * 2.1, -0.75) for i, (x, z) in enumerate(scatter(q, 15, 3.6))]
        put(n, *ms)

    ms = []                                                                           # poppies
    for i, (x, z) in enumerate(scatter(q, 7, 3.0)):
        h = q.uniform(9, 15)
        ms.append(stem(x, z, h, "6aa84a", 0.13, q.uniform(-1, 1), q.uniform(-1, 1)))
        x, z = float(ms[-1][0][-1][0]), float(ms[-1][0][-1][2])
        ms += [disc(x, h, z, 2.0, "e8301f/s", 5, (0.25, 0.2), 0.55, "2a1418"), disc(x, h + 0.1, z, 1.7, "f2482e/s", 4, (0.2, 0.3), 0.75, "2a1418")]
    ms += [up(leaf(5, 0.6, "6aa84a", 0.3, G3, 2), 0, 0.2, 0, a, -0.8) for a in np.linspace(0, 5.6, 10)]
    put("poppies", *ms)

    ms = []                                                                           # foxgloves: tall, bells down the stem
    for i, (x, z) in enumerate(((0, 0), (3.2, 1.4), (-2.6, 2.2))):
        h = (25, 19, 21)[i]
        ms.append(tm.tube([(x, 0, z), (x * 1.1, h, z * 1.1)], 0.32, ink("6aa84a"), 4, 0.12))
        for k in range(13):
            a, y = k * 2.39996, h * (0.38 + 0.58 * k / 12)
            r = 0.95 - 0.045 * k
            ms.append(mv(tm.tube([(0, 0, 0), (0, -0.3, r * 1.3), (0, -1.0, r * 2.3)], r * 0.35, ink("d85ab8" if (k + i) % 3 else "f09ad8"), 5, r * 0.78), x * 1.08, y, z * 1.08, ay=a))
    ms += [up(leaf(8.5, 1.9, G1 if i % 2 else G2, 0.35, G3, 3), 0, 0.3, 0, i * 0.75, -0.7) for i in range(9)]
    put("foxglove", *ms)

    def bush(name, w, h, many, size, greens, core, blooms, seed, flat=1.0):
        """leaves standing out all round a dark heart, flowers among them"""
        g = np.random.default_rng(seed)
        ms = [mv(ball(0, 0, 0, 1.0, core, 9), 0, h * 0.50, 0)]
        ms[0] = (ms[0][0] * v(w * 0.82, 1, w * 0.82 * flat), ms[0][1], ms[0][2], ms[0][3])
        ms[0][0][:, 1] = h * 0.48 + (ms[0][0][:, 1] - h * 0.50) * h * 0.44
        for i in range(many + len(blooms)):
            y = 1 - 1.72 * (i + 0.5) / (many + len(blooms)) if i < many else g.uniform(0.0, 0.9)
            a = i * 2.39996 + g.uniform(-0.3, 0.3)
            r = np.sqrt(max(0.0, 1 - y * y))
            o = v(np.cos(a) * r * w * 0.84, h * 0.5 + y * h * 0.47, np.sin(a) * r * w * 0.84 * flat)
            if i < many:
                ms.append(mv(leaf(size * g.uniform(0.8, 1.25), size * 0.36, greens[i % len(greens)], 0.22, greens[0], 2), *o, ay=np.pi / 2 - a + g.uniform(-0.6, 0.6), ax=-0.9 * y + g.uniform(-0.5, 0.3)))
            else:
                c, R, k = blooms[i - many]
                o = o * v(1.13, 1.06, 1.13)
                if k == 0:                                                     # a hydrangea's ball of little flowers
                    ms.append(ball(*o, R * 0.86, c, 8, 0.86))
                    for j in range(16):
                        yy = 1 - 1.6 * (j + 0.5) / 16
                        b = j * 2.39996
                        rr_ = np.sqrt(max(0, 1 - yy * yy))
                        ms.append(disc(o[0] + np.cos(b) * rr_ * R, o[1] + yy * R * 0.9, o[2] + np.sin(b) * rr_ * R, R * 0.36, "ffffff" if j % 5 == 0 else c, 2, (np.sin(b) * rr_ * 1.3, -np.cos(b) * rr_ * 1.3)))
                else:                                                          # a rose: petals in rings, cupped
                    t = (np.sin(a) * r * 0.9, -np.cos(a) * r * 0.9)
                    ms += [disc(*o, R, c, k, t, 0.35), mv(disc(0, 0, 0, R * 0.72, c, k, (0, 0), 0.75), *o, ax=t[0], az=t[1], ay=0.5), mv(disc(0, 0.2, 0, R * 0.42, c, 3, (0, 0), 1.3), *o, ax=t[0], az=t[1])]
        put(name, *ms)
    bush("rosebush_a", 8.0, 17, 150, 3.0, (G3, G1, "4a8f3f"), "24552c", [("e8283e/s", 1.9, 5)] * 9, 21)
    bush("rosebush_b", 7.0, 14, 130, 2.8, (G3, G1, "4a8f3f"), "24552c", [("ffd0dc/s", 1.8, 5)] * 5 + [("fff3e4/s", 1.7, 5)] * 4, 22)
    bush("hydrangea_a", 9.0, 15, 90, 4.6, (G1, G2, "4fa548"), "2b6232", [("6f8ff0", 2.7, 0)] * 7, 23)
    bush("hydrangea_b", 8.0, 14, 80, 4.4, (G1, G2, "4fa548"), "2b6232", [("e680c4", 2.6, 0)] * 6, 24)
    bush("boxwood", 17.0, 30, 230, 4.3, ("3c7a35", "4f9440", "62a84c", G3), "2a5a2a", [], 25, 0.62)
    bush("shrub", 12.0, 21, 140, 5.2, ("5a9a3a", "7cba4c", "93cc5a"), "3a6a2c", [], 26)

    ms = []                                                                           # rhubarb: leaves like umbrellas
    for i in range(6):
        a, h, r = i * 1.047 + 0.3 * (i % 2), 15 + 5 * (i % 3), 4.5 + 2.4 * (i % 3)
        e = (np.cos(a) * r, h, np.sin(a) * r)
        ms.append(tm.tube([(np.cos(a) * 0.7, 0, np.sin(a) * 0.7), (e[0] * 0.55, h * 0.6, e[2] * 0.55), e], 0.62, ink("c8405a/s"), 5, 0.38))
        l = leaf(13.5, 6.4, G1 if i % 2 else G2, 0.30, G3, 6)
        l[0][:, 1] += 0.55 * np.sin(l[0][:, 2] * 1.6) * np.abs(l[0][:, 0]) / 5
        ms.append(mv(l, e[0] - np.cos(a) * 3.2, h - 0.6, e[2] - np.sin(a) * 3.2, ay=np.pi / 2 - a, ax=0.10))
    put("rhubarb", *ms)

    def blades(name, n, h, spread, cols, seed, plume=None):
        g = np.random.default_rng(seed)
        ms = []
        for i, (x, z) in enumerate(scatter(g, n, spread)):
            H = h * g.uniform(0.65, 1.1)
            ms.append(up(leaf(H * 1.1, 0.42 + 0.015 * h, cols[i % len(cols)], 0.16, None, 3), x, 0, z, np.arctan2(x, z) + g.uniform(-0.7, 0.7), -g.uniform(0.95, 1.35)))
            if plume and i % 4 == 0:
                ms += [stem(x, z, H * 1.15, "b8b46a", 0.12, x * 0.5, z * 0.5), mv(ball(0, 0, 0, 0.62, plume, 6, 3.6), x * 1.5, H * 1.15 + 1.4, z * 1.5)]
        put(name, *ms)
    blades("tallgrass_a", 30, 21, 3.6, ("5fa03f", "7cb850", "4a8a36"), 31, "e6d49a")
    blades("tallgrass_b", 22, 15, 3.0, ("8aa84a", "a8bc5c", "6c963c"), 32)

    ms = []                                                                           # creeping thyme: a mat of tiny leaves and flowers
    for i, (x, z) in enumerate(scatter(q, 46, 4.6)):
        h = 0.35 + 0.8 * (1 - (x * x + z * z) / 24)
        ms.append(up(leaf(1.5, 0.55, (G1, G2, G4, G3)[i % 4], 0.2, None, 2), x, max(h, 0.2), z, i * 2.4, -0.35))
        if i % 3 == 0:
            ms.append(disc(x, h + 0.65, z, 0.42, "c88af0" if i % 2 else "f4b6e6", 3))
    put("thyme", *ms)
    ms = [ball(np.cos(a) * r, 0.1, np.sin(a) * r, s, c, 8, 0.45) for a, r, s, c in ((0, 0, 2.6, "5a8f35"), (1.1, 2.4, 1.9, "6fa53f"), (2.9, 2.6, 2.1, "4f8430"), (4.6, 2.3, 1.7, "7fb14a"))]
    put("moss", *ms)

    g = np.random.default_rng(41)                                                     # ivy: one fence panel's worth, on z = 0, looking at -z
    ms = []
    for k in range(8):
        x, pts = -28 + k * 8 + g.uniform(-2, 2), []
        y = 0.0
        while y < 40 + 30 * np.sin(k * 1.7) ** 2:
            pts.append((np.clip(x, -32, 32), y, -0.4))
            x += g.uniform(-2.6, 2.6)
            y += g.uniform(4, 7)
        ms.append(tm.tube(pts, 0.28, ink("6a5236"), 3, 0.12))
        P = np.array(pts)
        for i in range(int(len(pts) * 3.6)):
            u = g.uniform(0, len(pts) - 1.01)
            a = P[int(u)] + (P[int(u) + 1] - P[int(u)]) * (u % 1)
            ms.append(mv(leaf(g.uniform(3.6, 5.6), 2.1, ("3c7f38", "4f9a44", "2f6a34", "6bb052")[i % 4], 0.12, None, 2), a[0] + g.uniform(-2.4, 2.4), a[1] + g.uniform(-1, 1), -0.7 - g.uniform(0, 0.8), ax=np.pi / 2 + g.uniform(-0.4, 0.5), az=g.uniform(-0.9, 0.9)))
    put("ivy", *ms)


GROUPS = {"small": small, "kitchen": kitchen, "living": living, "play": play, "bath": bath, "garden": garden, "plants": plants}


def read_old():
    if not OUT.exists():
        return {}
    b = OUT.read_bytes()
    n = struct.unpack("<I", b[4:8])[0]
    head = json.loads(b[8:8 + n])
    vs = 8 + n
    is_ = vs + sum(h[1] for h in head.values()) * 10
    return {k: (h, b[vs + h[0] * 10:vs + (h[0] + h[1]) * 10], b[is_ + h[2] * 4:is_ + (h[2] + h[3]) * 4]) for k, h in head.items()}


def main():
    want = sys.argv[1:] or list(GROUPS)
    old = read_old()      # (the furniture of mini_racers_props_house.py stays)
    for g in want:
        GROUPS[g]()
    for name, (V, N, S, T, pal) in PARTS.items():
        scale = float(np.abs(V).max()) / 32000.0
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        cr = np.cross(b - a, c - a)
        T = T[np.linalg.norm(cr, axis=1) > 1e-9]
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]      # Godot's front faces run clockwise
        fl = (np.cross(b - a, c - a) * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(axis=1) > 0
        T = np.where(fl[:, None], T[:, ::-1], T)
        rec = np.zeros(len(V), dtype=[("p", "<i2", 3), ("n", "i1", 3), ("s", "u1")])
        rec["p"], rec["n"], rec["s"] = np.round(V / scale), np.round(N * 127), S
        old[name] = ([0, len(V), 0, int(T.size), scale, (pal + ["ff00ffff"] * 16)[:16]], rec.tobytes(), T.astype("<u4").tobytes())
    head, vb, ib, vc, ic = {}, b"", b"", 0, 0
    for name, (h, vv, ii) in sorted(old.items()):
        head[name] = [vc, h[1], ic, h[3], h[4], h[5]]
        vb += vv
        ib += ii
        vc += h[1]
        ic += h[3]
    j = json.dumps(head).encode()
    OUT.write_bytes(b"MRCP" + struct.pack("<I", len(j)) + j + vb + ib)
    big = sorted(((h[3] // 3, n) for n, h in head.items()), reverse=True)[:14]
    print(len(head), "props", vc, "corners", ic // 3, "triangles", OUT.stat().st_size, "bytes; heaviest:", big)


if __name__ == "__main__":
    main()
