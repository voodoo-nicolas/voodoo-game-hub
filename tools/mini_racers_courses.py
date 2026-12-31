"""Mini Racers: draws the 18 round courses and the one-way ones and writes scripts/games/mini_racers/mini_racers_courses.gd.

A course is a loop traced round a random tree on a coarse grid (so it winds through the whole room and never meets
itself), shaken and smoothed; "cross" courses are figures of eight with a bridge. Everything is checked: bend radius,
room between two stretches, straights for the start, the jumps and the pads. 1 unit = 2 cm of house.
A one-way course (Cat Chase: "way" = how many grid cells long) runs from one side of its room to the other: LEAD samples of
road behind the start line for the grid and the cat, RUN samples behind the finish to roll out on.

  python tools/mini_racers_courses.py [--only=id,id] [sheet.png]        (--only: the others stay as they are in the file)
"""
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "scripts/games/mini_racers/mini_racers_courses.gd"
STEP = 2.0
MIN_R, ROOM = 17.0, 31.0

# id: seed, coarse grid, nodes of the tree, lap length wanted; lifts [height, share of the lap], leap = a lift that ends in a
# cliff, jumps = ramps on the flat, gap = a jump with a hole behind it
SPECS = {
    "crumbs":   dict(seed=1, grid=(4, 3), nodes=5, lap=(820, 960), lifts=[], jumps=1),
    "table":    dict(seed=2, grid=(4, 2), nodes=5, lap=(800, 960), lifts=[[5, 0.26]], jumps=1),
    "midnight": dict(seed=3, grid=(4, 3), nodes=6, lap=(980, 1160), lifts=[[9, 0.28]], jumps=2),
    "rug":      dict(seed=4, grid=(4, 3), nodes=5, lap=(860, 1000), lifts=[], jumps=2),
    "sofa":     dict(seed=5, grid=(4, 3), nodes=6, lap=(1000, 1180), lifts=[[20, 0.46]], jumps=1),
    "movie":    dict(seed=6, grid=(4, 3), nodes=7, lap=(1100, 1300), lifts=[[10, 0.26]], jumps=2, leap=True),
    "toybox":   dict(seed=7, grid=(4, 3), nodes=5, lap=(880, 1020), lifts=[[7, 0.24]], jumps=2),
    "blocks":   dict(seed=8, cross=True, size=(190, 118), lap=(980, 1240), jumps=1, high=13),
    "underbed": dict(seed=9, grid=(4, 3), nodes=6, lap=(1000, 1180), lifts=[], jumps=2),
    "bubbles":  dict(seed=10, grid=(4, 3), nodes=5, lap=(880, 1020), lifts=[[6, 0.22]], jumps=1),
    "tub":      dict(seed=11, grid=(5, 2), nodes=6, lap=(960, 1150), lifts=[[14, 0.40]], jumps=1),
    "towels":   dict(seed=12, cross=True, size=(196, 112), lap=(980, 1260), jumps=1, high=12),
    "cobweb":   dict(seed=13, grid=(4, 3), nodes=6, lap=(980, 1160), lifts=[[8, 0.24]], jumps=1),
    "trunks":   dict(seed=14, grid=(4, 3), nodes=6, lap=(1000, 1180), lifts=[[11, 0.24], [7, 0.20]], jumps=1),
    "rafters":  dict(seed=15, grid=(5, 3), nodes=7, lap=(1120, 1320), lifts=[[16, 0.5]], jumps=1, gap=True),
    "greenhouse": dict(seed=16, grid=(4, 3), nodes=6, lap=(980, 1160), lifts=[[6, 0.30]], jumps=1),
    "backyard": dict(seed=17, grid=(5, 3), nodes=7, lap=(1160, 1360), lifts=[[9, 0.22]], jumps=2, leap=True),
    "anthill":  dict(seed=18, grid=(5, 3), nodes=7, lap=(1140, 1360), lifts=[[10, 0.24]], jumps=2, gap=True),
    "getaway":  dict(seed=21, grid=(8, 5), way=31, lap=(1700, 2200), lifts=[[8, 0.11]], jumps=3),
    "backdoor": dict(seed=22, grid=(8, 5), way=30, lap=(1650, 2150), lifts=[[7, 0.10]], jumps=3),
    "hallway":  dict(seed=23, grid=(8, 5), way=31, lap=(1700, 2200), lifts=[[11, 0.13]], jumps=3),
}
WIDE = 62                 # a one-way course has more corners: a wider grid, rounder bends
LEAD, RUN = 42, 32        # mini_racers_tracks.gd has the same two
PITCH = 49.0
KNOT = 14.0


def trace(rng, cols, rows, nodes):
    """the loop round a random tree of `nodes` cells: fine grid points in order"""
    cell = (rng.integers(cols), rng.integers(rows))
    inside, links = {cell}, set()
    while len(inside) < nodes:
        a = list(inside)[rng.integers(len(inside))]
        dx, dy = [(1, 0), (-1, 0), (0, 1), (0, -1)][rng.integers(4)]
        b = (a[0] + dx, a[1] + dy)
        if 0 <= b[0] < cols and 0 <= b[1] < rows and b not in inside:
            inside.add(b)
            links |= {(a, b), (b, a)}
    edges = {}

    def link(p, q):
        edges.setdefault(p, []).append(q)
        edges.setdefault(q, []).append(p)
    for (x, y) in inside:
        a, b, c, d = (2 * x, 2 * y), (2 * x + 1, 2 * y), (2 * x + 1, 2 * y + 1), (2 * x, 2 * y + 1)
        if ((x, y), (x, y - 1)) not in links:
            link(a, b)
        if ((x, y), (x + 1, y)) in links:
            link(b, (2 * x + 2, 2 * y))
            link(c, (2 * x + 2, 2 * y + 1))
        else:
            link(b, c)
        if ((x, y), (x, y + 1)) in links:
            link(c, (2 * x + 1, 2 * y + 2))
            link(d, (2 * x, 2 * y + 2))
        else:
            link(c, d)
        if ((x, y), (x - 1, y)) not in links:
            link(d, a)
    start = next(iter(edges))
    path, prev = [start], None
    while True:
        a, b = edges[path[-1]]
        nxt = b if a == prev else a
        if prev is None:
            nxt = a
        prev = path[-1]
        if nxt == start:
            return np.array(path, float)
        path.append(nxt)


def arcs(G):
    """quarter circles in the corner cells, straight lines through the others"""
    n, out = len(G), []
    for i in range(n):
        a, c, b = (G[i - 1] + G[i]) / 2, G[i], (G[i] + G[(i + 1) % n]) / 2
        if abs((c - a)[0] * (b - c)[1] - (c - a)[1] * (b - c)[0]) < 1e-6:
            out += [a + (b - a) * t for t in np.arange(8) / 8]
        else:
            o = a + b - c
            out += [o + (a - o) * np.cos(t) + (b - o) * np.sin(t) for t in np.arange(8) * np.pi / 16]
    return np.array(out)


def meander(rng, cols, rows, cells):
    """one way through the room: a straight walk from the left edge to the right one, pushed out sideways bump by bump"""
    y = int(rng.integers(rows))
    path = [(x, y) for x in range(cols)]
    for _ in range(4000):
        if len(path) >= cells:
            break
        used = set(path)
        i = int(rng.integers(len(path) - 1))
        long = int(rng.integers(1, 4))                  # a whole stretch is pushed at once: fewer little wiggles
        j = min(i + long, len(path) - 1)
        a = path[i:j + 1]
        d = (a[1][0] - a[0][0], a[1][1] - a[0][1])
        if any((q[0] - p[0], q[1] - p[1]) != d for p, q in zip(a, a[1:])):
            continue
        s = 1 if rng.random() < 0.5 else -1
        n = (-d[1] * s, d[0] * s)
        up = [(p[0] + n[0], p[1] + n[1]) for p in a]
        if any(p in used or not (0 <= p[0] < cols and 0 <= p[1] < rows) for p in up):
            continue
        path = path[:i + 1] + up + path[j:]
    if len(path) < cells:
        return None
    return np.array([(-3, path[0][1]), (-2, path[0][1]), (-1, path[0][1])] + path + [(cols + k, path[-1][1]) for k in range(3)], float)


def arcs_open(G):
    out = [G[0] + (G[1] - G[0]) * t for t in np.arange(4) / 8]
    for i in range(1, len(G) - 1):
        a, c, b = (G[i - 1] + G[i]) / 2, G[i], (G[i] + G[i + 1]) / 2
        if abs((c - a)[0] * (b - c)[1] - (c - a)[1] * (b - c)[0]) < 1e-6:
            out += [a + (b - a) * t for t in np.arange(8) / 8]
        else:
            o = a + b - c
            out += [o + (a - o) * np.cos(t) + (b - o) * np.sin(t) for t in np.arange(8) * np.pi / 16]
    out += [(G[-2] + G[-1]) / 2 + (G[-1] - G[-2]) / 2 * t for t in np.arange(5) / 4]
    return np.array(out)


def even_open(P, step):
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))])
    n = max(8, int(round(s[-1] / step)))
    u = np.arange(n) * s[-1] / n
    return np.stack([np.interp(u, s, P[:, k]) for k in range(P.shape[1])], 1), s[-1]


def spline_open(C):
    """as mini_racers_tracks.gd runs it: the ends carried on straight"""
    Q = np.vstack([2 * C[:1] - C[1:2], C, 2 * C[-1:] - C[-2:-1]])
    t = (np.arange(24) / 24.0)[None, :, None]
    p0, p1, p2, p3 = (Q[k:len(Q) - 3 + k][:, None, :] for k in range(4))
    D = 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
    return even_open(np.vstack([D.reshape(-1, 2), C[-1:]]), STEP)


def warp(P, rng, amp):
    """bends the whole map gently, so that no course shows its grid"""
    Q = P.copy()
    for k in range(3):
        w = rng.uniform(-1, 1, 2)
        w *= rng.uniform(0.012, 0.024) / np.hypot(*w)
        d = rng.uniform(-1, 1, 2)
        Q += np.outer(np.sin(P @ w + rng.uniform(0, 6)), d / np.hypot(*d)) * amp / (1 + 0.4 * k)
    return Q


def even(P, step):
    Q = np.vstack([P, P[:1]])
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(Q[:, :2], axis=0).T))])
    n = max(8, int(round(s[-1] / step)))
    u = np.arange(n) * s[-1] / n
    return np.stack([np.interp(u, s, Q[:, k]) for k in range(Q.shape[1])], 1), s[-1]


def smooth(P, sigma):
    n = len(P)
    f = np.fft.fftfreq(n)
    g = np.exp(-2 * (np.pi * f * sigma) ** 2)
    return np.stack([np.fft.ifft(np.fft.fft(P[:, k]) * g).real for k in range(P.shape[1])], 1)


def spline(C):
    """the same Catmull-Rom the game runs through the points"""
    p0, p1, p2, p3 = np.roll(C, 1, 0), C, np.roll(C, -1, 0), np.roll(C, -2, 0)
    t = (np.arange(24) / 24.0)[None, :, None]
    a = lambda p: p[:, None, :]
    D = 0.5 * (2 * a(p1) + (a(p2) - a(p0)) * t + (2 * a(p0) - 5 * a(p1) + 4 * a(p2) - a(p3)) * t ** 2 + (3 * a(p1) - a(p0) - 3 * a(p2) + a(p3)) * t ** 3)
    return even(D.reshape(-1, C.shape[1]), STEP)


def bends(P):
    d = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    a = np.arctan2(d[:, 1], d[:, 0])
    return np.angle(np.exp(1j * (np.roll(a, -1) - np.roll(a, 1)))) / (2 * STEP)


def spacing(P, H, way=False):
    n = len(P)
    D = np.hypot(P[:, None, 0] - P[None, :, 0], P[:, None, 1] - P[None, :, 1])
    i = np.arange(n)
    if way:
        i = (i + LEAD) % n        # in the order you drive it
    gap = np.abs(i[:, None] - i[None, :])
    if not way:
        gap = np.minimum(gap, n - gap)
    D[(gap < 26) | (np.abs(H[:, None] - H[None, :]) > 8.5)] = 1e9
    return D.min()


def ss(a, b, x):
    t = np.clip((x - a) / max(b - a, 1e-6), 0, 1)
    return t * t * (3 - 2 * t)


def heights(n, lifts):
    H = np.zeros(n)
    s = np.arange(n) * STEP
    L = n * STEP
    for a, b, h, up, down in lifts:
        into, left = s - a * L, b * L - s
        H += np.where((into > 0) & (left > 0), h * ss(0, up, into) * (ss(0, down, left) if down > 0 else 1.0), 0)
    return H


def straight_run(K, i, back, ahead):
    """how bent the road is from i - back to i + ahead (samples)"""
    n = len(K)
    return np.abs(K[np.arange(i - back, i + ahead) % n]).max()


WHY = {}


def no(k):
    WHY[k] = WHY.get(k, 0) + 1
    return None


def plan(sp, P, rng):
    """start line, lifts, jumps, pads, boxes; None when the shape has no room for them"""
    n = len(P)
    K = bends(P)
    way = "way" in sp
    if way:
        K[:2] = K[-2:] = 0
    if 1 / max(np.abs(K).max(), 1e-6) < MIN_R:
        return no(1)
    if way:
        i0, end = LEAD, n - LEAD - RUN - 16
        if straight_run(K, i0, 30, 14) > 0.012 or straight_run(K, n - RUN, 12, 20) > 0.012:
            return no(2)
    else:
        end = n - 28
        calm = np.array([straight_run(K, i, 24, 14) for i in range(n)])
        i0 = int(calm.argmin())
        if calm[i0] > 0.010:
            return no(2)
    P, K = np.roll(P, -i0, 0), np.roll(K, -i0)
    L = n * STEP
    taken = [(-26, 20)]                                   # samples: the grid and the first metres

    def free(a, b):
        return all(b < x or a > y for x, y in taken) and a > 0 and b < end
    lifts, cross = [], None
    if sp.get("cross"):
        D = np.hypot(P[:, None, 0] - P[None, :, 0], P[:, None, 1] - P[None, :, 1])
        i = np.arange(n)
        g = np.abs(i[:, None] - i[None, :])
        D[np.minimum(g, n - g) < 60] = 1e9
        a, b = np.unravel_index(D.argmin(), D.shape)
        if D[a, b] > 3:
            return no(3)
        h = sp["high"]
        ramp = 7.5 * h
        for m in (max(a, b), min(a, b)):
            half = int((ramp + 26) / STEP)
            if free(m - half, m + half):
                lifts.append([(m - half) / n, (m + half) / n, h, ramp, ramp])
                taken.append((m - half, m + half))
                cross = m
                break
        if cross is None:
            return no(4)
    for q, (h, share) in enumerate(sp.get("lifts", [])):
        ramp = max(56.0, 6.6 * h)
        leap = sp.get("leap") and q == 0
        span = max(int(share * n), int((ramp * (1.2 if leap else 2.15)) / STEP))
        best = None
        for a in range(22, end - 2 - span, 3):
            b = a + span
            if not free(a, b + (30 if leap else 0)):
                continue
            bad = straight_run(K, a, 0, 12) + straight_run(K, b, 14, 26 if leap else 4) * (4 if leap else 1)
            if leap and straight_run(K, b, 14, 26) > 0.012:
                continue
            if best is None or bad < best[0]:
                best = (bad, a, b)
        if best is None:
            return no(5)
        _, a, b = best
        lifts.append([a / n, b / n, h, ramp, 0.0 if leap else ramp])
        taken.append((a, b + (30 if leap else 0)))
    H = heights(n, lifts)
    if spacing(P, H, way) < ROOM:
        return no(6)
    flat = [t for t in taken]
    jumps = []
    for q in range(sp.get("jumps", 0)):
        gap = sp.get("gap") and q == 0
        best = None
        for i in range(24, end - 12):
            on_flat = all(i + 26 < x or i - 14 > y for x, y in taken)
            up = H[i] > 0 and np.ptp(H[np.arange(i - 12, i + 24) % n]) < 0.02
            if gap and not up or not gap and not on_flat:
                continue
            if any(abs(i - j[0]) < 0.16 * n for j in jumps):
                continue
            c = straight_run(K, i, 12, 24)
            if best is None or c < best[0]:
                best = (c, i)
        if best is None or best[0] > 0.013:
            return no(7)
        jumps.append([best[1], 9 if gap else 0])
    marks = [j[0] for j in jumps]
    # rows of presents until 2026-12-31; since there is nothing to pick up any more, a boost pad each (main()): four evenly
    # round the lap, off the jumps
    boxes = []
    rows = 4 if not way else 6
    for k in range(rows):
        want = int((0.10 + k * (0.245 if not way else 0.155)) * (n if not way else end))
        ok = [i for i in range(want - 24, want + 25) if all(i < m - 9 or i > m + 26 for m in marks) and 12 < i < end + 4
              and all(not (abs(i - b * n) < 14) for b in [x for l in lifts if l[4] == 0 for x in [l[1]]])]
        if not ok:
            return no(8)
        ok.sort(key=lambda i: abs(K[i]) * 400 + abs(i - want) * 0.05)
        boxes.append(ok[0])
    pads = []
    for k in range(3 if not way else 4):
        want = int((0.20 + k * (0.29 if not way else 0.22)) * (n if not way else end))
        ok = [i for i in range(want - 40, want + 41) if all(i < m - 30 or i > m + 24 for m in marks) and all(abs(i - b) > 9 for b in boxes) and 14 < i < end + 14 - 14 * way
              and all(not (abs(i - l[1] * n) < 16) for l in lifts if l[4] == 0)]
        if not ok:
            return no(9)
        ok.sort(key=lambda i: straight_run(K, i, 2, 16) * 400 + abs(i - want) * 0.02)
        pads.append([ok[0], float(rng.choice([-0.24, 0.0, 0.24]))])
    # one more pad right before every jump with a hole
    for j in jumps:
        if j[1]:
            pads.append([j[0] - 26, 0.0])
    return dict(P=P, K=K, H=H, lifts=lifts, jumps=jumps, boxes=boxes, pads=pads, n=n, L=L)


def eight(rng, a, b):
    t = np.linspace(0, 2 * np.pi, 400, endpoint=False)
    x = a * np.sin(t) * (1 + 0.10 * np.cos(2 * t + rng.uniform(0, 6)))
    y = b * np.sin(2 * t) * (1 + 0.16 * np.sin(t + rng.uniform(0, 6))) + 26 * rng.uniform(-1, 1) * np.sin(3 * t + rng.uniform(0, 6))
    k = rng.integers(3, 6)
    x = x + 13 * np.sin(k * t + rng.uniform(0, 6))
    y = y + 11 * np.sin((k + 1) * t + rng.uniform(0, 6))
    return np.stack([x, y], 1)


def course(sp):
    rng = np.random.default_rng(sp["seed"] * 7919)
    best = None
    WHY.clear()
    for tries in range(1500 if "way" not in sp else 220):      # (one-way: about one in twenty passes)
        way = "way" in sp
        if sp.get("cross"):
            P = eight(rng, *sp["size"])
        elif way:
            G = meander(rng, *sp["grid"], sp["way"])
            if G is None:
                continue
            P = arcs_open(G * WIDE)
            amp = rng.uniform(5, 12)
            Q = warp(P, rng, amp)
            u = np.arange(len(P)) * WIDE / 8       # the two ends stay straight
            k = ss(150, 260, u) * ss(120, 230, u[::-1])
            P = P + (Q - P) * k[:, None]
        else:
            G = trace(rng, sp["grid"][0], sp["grid"][1], sp["nodes"])
            P = warp(arcs(G * PITCH), rng, rng.uniform(6, 15))
        if way:
            P, L = even_open(P, STEP)
            m = len(P)                                # smoothed as part of a longer line, or the ends would curl
            R = np.vstack([P[:1] + (P[1] - P[0]) * np.arange(-60, 0)[:, None], P, P[-1:] + (P[-1] - P[-2]) * np.arange(1, 61)[:, None]])
            g = np.exp(-0.5 * (np.arange(-8, 9) / 1.6) ** 2)
            P = np.stack([np.convolve(R[:, k], g / g.sum(), "same") for k in range(2)], 1)[60:60 + m]
        else:
            P, L = even(P, STEP)
            P = smooth(P, 1.6 if not sp.get("cross") else 4.0)
        if rng.random() < 0.5:
            P = P * [1, -1]
        P = P - (P.max(0) + P.min(0)) / 2
        if rng.random() < 0.5:
            P = P[::-1]
        C, L = (even_open if way else even)(P, KNOT)
        C = np.round(C, 1)
        S, L = (spline_open if way else spline)(C)
        if not sp["lap"][0] <= L <= sp["lap"][1]:
            continue
        got = plan(sp, S, rng)
        if got is None:
            continue
        K = got["K"]
        # liked: left and right bends in balance, a few fast sweeps, not one blob
        turns = np.sum(np.abs(np.diff(np.sign(np.where(np.abs(K) < 0.006, 0, K)))) > 0)
        score = turns * 1.0 - abs(np.sum(np.sign(K) * (np.abs(K) > 0.008))) / 40 - max(0, np.abs(K).max() - 0.045) * 60
        if way:      # long straights for the cat to be seen on, bends both ways, no staircase
            score = -turns * 0.6 + np.sum(np.abs(K) < 0.006) / 40 - abs(np.sum(np.sign(K) * (np.abs(K) > 0.008))) / 40
        if best is None or score > best[0]:
            best = (score, got)
        if best is not None and tries > 250:
            break
    if best is None:
        print("no course found", sp, dict(WHY), flush=True)
        return None
    got = best[1]
    # control points from the start line on (one way: from the end behind the cat on)
    if "way" in sp:
        C, _ = even_open(np.roll(got["P"], LEAD, 0), KNOT)
    else:
        C, _ = even(got["P"], KNOT)
    got["C"] = np.round(C, 1)
    return got


def _one(kv):
    return kv[0], course(kv[1])


def main():
    from concurrent.futures import ProcessPoolExecutor
    only = [a[7:].split(",") for a in sys.argv if a.startswith("--only=")]
    sheet = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = {k: v for k, v in SPECS.items() if not only or k in only[0]}
    kept = {} if not only else json.loads(re.sub(r",(\s*})", r"\1", OUT.read_text(encoding="utf-8").split("const SHAPES := ")[1]))
    with ProcessPoolExecutor(2) as pool:
        got = dict(pool.map(_one, todo.items()))
    if None in got.values():
        raise SystemExit(1)
    lines = ["extends RefCounted", "", "## Mini Racers: the shape of every course. GENERATED by tools/mini_racers_courses.py: change the numbers there.",
             "## pts [x, z] control points from the start line on; lifts [from, to (lap fractions), height, ramp up, ramp down (0 = a cliff)];",
             "## jumps [lap fraction, hole behind it in units]; pads [lap fraction, sideways in road widths].",
             "## A one-way course (TRACKS: \"open\"): pts from the far end of the grid to the end of the run-out; the fractions count from its start line.", "", "const SHAPES := {"]
    for k in SPECS:
        if k not in got:
            lines.append('\t"%s": {' % k)
            lines += ['\t\t"%s": %s,' % (a, json.dumps(b)) for a, b in kept[k].items()]
            lines.append("\t},")
            continue
        g = got[k]
        n = g["n"]
        g["pads"] += [[b, 0.25 if (q + len(k)) % 2 else -0.25] for q, b in enumerate(g["boxes"])]
        g["pads"].sort()
        rows = {"pts": [[float(a), float(b)] for a, b in g["C"]], "lifts": [[round(v, 4) for v in l] for l in g["lifts"]],
                "jumps": [[round(j / n, 4), h] for j, h in g["jumps"]], "pads": [[round(i / n, 4), d] for i, d in g["pads"]]}
        lines.append('\t"%s": {' % k)
        for a, b in rows.items():
            lines.append('\t\t"%s": %s,' % (a, json.dumps(b)))
        lines.append("\t},")
        print("%-11s lap %5.0f  tightest %4.1f  room %4.1f  top %4.1f  %3.0f x %3.0f" % (k, g["L"], 1 / np.abs(g["K"]).max(), spacing(g["P"], g["H"], "way" in SPECS[k]), g["H"].max(), *np.ptp(g["P"], axis=0)))
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    if sheet:
        W, H = 460, 340
        im = Image.new("RGB", (W * 6, H * 4), "white")
        d = ImageDraw.Draw(im)
        for q, (k, g) in enumerate(got.items()):
            ox, oy = (q % 6) * W + W / 2, (q // 6) * H + H / 2
            P, h = g["P"] * 1.05, g["H"]
            n = g["n"]
            if "way" in SPECS[k]:
                P = g["P"] * 0.62
                P = P - (P.max(0) + P.min(0)) / 2
            for i in range(n):
                a, b = P[i], P[(i + 1) % n]
                if "way" in SPECS[k] and i == n - LEAD - 1:
                    continue
                c = int(min(255, h[i] * 14))
                d.line([ox + a[0], oy + a[1], ox + b[0], oy + b[1]], fill=(60 + c * 3 // 4, 90, 200 - c * 3 // 4), width=12)
            dot = lambda i, col, r=6: d.ellipse([ox + P[i][0] - r, oy + P[i][1] - r, ox + P[i][0] + r, oy + P[i][1] + r], fill=col)
            dot(0, "black", 8)
            dot(8, "gray", 5)
            for j, hh in g["jumps"]:
                dot(j, "red" if hh else "orange")
            for i in g["boxes"]:
                dot(i, "gold", 4)
            for i, _ in g["pads"]:
                dot(i, "lime", 4)
            d.text((ox - W / 2 + 6, oy - H / 2 + 4), "%s  %d" % (k, g["L"]), fill="black")
        im.save(sheet[0])


if __name__ == "__main__":
    main()
