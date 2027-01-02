"""Mini Racers: lays the toy track through the rooms of the house -> games/mini_racers/house.bin

    python tools/mini_racers_house.py [--only=id,id] [--plans=DIR]      (--only: checks just those; the file always holds all)

The rooms and the courses are drawn BY HAND in tools/mini_racers_zones.py: real furniture at true size, and a track that
goes over, under and round it. This tool rounds the corners, puts in jumps and loops, finds out what each stand of the
track rests on, and CHECKS every course against the furniture's own shapes: nothing may reach into the road, two
stretches keep their distance, no bend is too tight and no climb too steep. 1 unit = 2 cm, up = +y, x to the right, z down.

A course: "way" = corners [x, z, y(, radius)]. Places on it are written as a number: 3.5 = half way from corner 3 to 4.
  jumps [at, height, ramp length, hole length] · loops [at, radius, side it moves to] · pads [at, side -1..1]
  bare [from, to] = no side walls, you can fall off · ground [from, to, kind] = off the plastic: dirt, rock, table, tiles ...
  waves [from, to, height, length] = ups and downs · a stretch of ground "dirt", "rock", "stone" or "grass" follows the floor by itself
  spots [at, side, radius, kind] = spills, mud, puddles · beasts [kind, at, options] (mini_racers_beasts.gd)
"""
import json
import struct
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
OUT = ROOT / "games/mini_racers/house.bin"
STEP = 2.0
LEAD, RUN = 42, 32          # samples behind the start line / behind the finish (mini_racers_tracks.gd reads them from the file)
HALF = 7.0                  # half a road; WALL = where its side wall ends
WALL = 8.2
TABLE = 37.2               # how high the dining table is
GROUND_SIDE = 5.0           # the slow strip beside the road where it runs on the ground
SHIFT = 16.8                # how far a loop moves the road sideways
SURF = ["track", "table", "wood", "tiles", "dirt", "rock", "stone", "grass", "cloth"]


# ---------- shapes ----------

def read_lib():
    lib = {}
    for f in ("games/mini_racers/models/parts.bin", "games/mini_racers/props.bin"):
        b = (ROOT / f).read_bytes()
        n = struct.unpack("<I", b[4:8])[0]
        head = json.loads(b[8:8 + n])
        at, tot = 8 + n, sum(h[1] for h in head.values())
        for k, h in head.items():
            v = np.frombuffer(b, dtype=np.dtype([("p", "<i2", 3), ("n", "i1", 3), ("s", "u1")]), count=h[1], offset=at + h[0] * 10)["p"] * h[4]
            t = np.frombuffer(b, dtype="<u4", count=h[3], offset=at + tot * 10 + h[2] * 4).reshape(-1, 3)
            lib[k] = (v, t)
    return lib


def cloud(v, t, gap=1.8):
    """points all over a shape's skin, no farther apart than `gap`"""
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    side = np.maximum(np.linalg.norm(b - a, axis=1), np.maximum(np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1)))
    m = np.clip(np.ceil(side / gap).astype(int), 1, 80)
    out = [v]
    for k in np.unique(m):
        sel = m == k
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1))
        i, j = i[i + j <= k][None, :, None] / k, j[i + j <= k][None, :, None] / k
        out.append((a[sel][:, None] + (b[sel] - a[sel])[:, None] * i + (c[sel] - a[sel])[:, None] * j).reshape(-1, 3))
    p = np.concatenate(out)
    q = np.round(p / (gap * 0.7)).astype(np.int64) + 4000
    return p[np.unique((q[:, 0] * 8000 + q[:, 1]) * 8000 + q[:, 2], return_index=True)[1]]


def box_cloud(x, y, z, w, h, d, yaw=0.0, gap=2.0):
    """a block: x, z = its middle, y = its foot"""
    g = [np.linspace(-s / 2, s / 2, max(2, int(np.ceil(s / gap)) + 1)) for s in (w, h, d)]
    out = []
    for ax in range(3):
        u, v2 = [k for k in range(3) if k != ax]
        for e in (0, -1):
            m = np.zeros((len(g[u]) * len(g[v2]), 3))
            m[:, ax] = g[ax][e]
            q = np.stack(np.meshgrid(g[u], g[v2]), -1).reshape(-1, 2)
            m[:, u], m[:, v2] = q[:, 0], q[:, 1]
            out.append(m)
    p = np.concatenate(out)
    return spin(p, yaw) + np.array([x, y + h / 2, z])


def spin(p, yaw):
    a = np.radians(yaw)
    c, s = np.cos(a), np.sin(a)
    return np.stack([p[:, 0] * c + p[:, 2] * s, p[:, 1], -p[:, 0] * s + p[:, 2] * c], 1)


_clouds = {}


def room_cloud(room, lib, mirror=False):
    """everything solid in a room as points, and for each the name of what it belongs to"""
    pts, who = [], []
    flip = -1.0 if mirror else 1.0
    for q in room["things"]:
        name, x, z, yaw = q[0], q[1], q[2], q[3]
        y, k = (q[4] if len(q) > 4 else 0.0), (q[5] if len(q) > 5 else 1.0)
        if name.startswith("@"):
            p = box_cloud(0, 0, 0, 1.5, 1.2, 3.0) * k
        else:
            if name not in _clouds:
                _clouds[name] = cloud(*lib[name])
            p = _clouds[name] * k
        p = spin(p, yaw if not mirror else 180 - yaw) + np.array([x, y, z * flip])
        pts.append(p)
        who += [name] * len(p)
    for b in room.get("blocks", []):
        p = box_cloud(b[0], b[1], b[2] * flip, b[3], b[4], b[5], (b[6] if not mirror else -b[6]))
        pts.append(p)
        who += ["block " + str(b[7])] * len(p)
    if "hatch" in room:             # (the course that goes down it does so behind its finish)
        h = room["hatch"]
        p = box_cloud(h[0], 0, h[1] * flip, h[2] + 6, 16, h[3] + 6)
        pts.append(p)
        who += ["the hatch"] * len(p)
    for w in room.get("walls", []):
        for p in wall_cloud(w):
            p = p * np.array([1, 1, flip])
            pts.append(p)
            who += ["wall"] * len(p)
    return np.concatenate(pts), np.array(who)


def wall_cloud(w):
    """[x0, z0, x1, z1, foot, height, openings [[units along, half width, sill, top, kind]]]"""
    a, b = np.array(w[:2], float), np.array(w[2:4], float)
    long = np.linalg.norm(b - a)
    u, y = np.meshgrid(np.arange(0, long + 2, 2.0), np.arange(w[4], w[4] + w[5], 2.0))
    u, y = u.ravel(), y.ravel()
    keep = np.ones(len(u), bool)
    for o in w[6]:
        keep &= ~((np.abs(u - o[0]) < o[1]) & (y > w[4] + o[2]) & (y < w[4] + o[3]))
    q = a + (b - a) * (u[keep] / long)[:, None]
    return [np.stack([q[:, 0], y[keep], q[:, 1]], 1)]


# ---------- the way ----------

def rounded(way, lap):
    """corner points -> a line of points 0.25 apart, where each corner lies on it (units), corners that were too tight"""
    P = np.array([q[:2] for q in way], float)
    R = [q[3] if len(q) > 3 else 28.0 for q in way]
    n, out, at, bad = len(P), [], {}, []
    idx = range(n) if lap else range(1, n - 1)
    cut, arc = {}, {}
    for i in idx:
        a, b, c = P[i - 1], P[i], P[(i + 1) % n]
        u, v = (a - b) / np.linalg.norm(a - b), (c - b) / np.linalg.norm(c - b)
        ang = np.arccos(np.clip(u @ v, -1, 1))
        turn = np.pi - ang
        cut[i] = R[i] * np.tan(turn / 2)
        arc[i] = (u, v, turn)
    for i in idx:                                   # two corners share a side: both give way
        for j, k in ((i - 1, i), (i, i + 1)):
            a, b = j % n, k % n
            if a in cut and b in cut:
                L = np.linalg.norm(P[a] - P[b])
                s = cut[a] + cut[b]
                if s > L:
                    cut[a] *= L / s * 0.999
                    cut[b] *= L / s * 0.999
    pts = []
    for i in (range(n) if lap else range(n)):
        if i not in cut:
            pts.append(("p", i, P[i]))
            continue
        u, v, turn = arc[i]
        if turn < 1e-3:
            pts.append(("p", i, P[i]))
            continue
        r = cut[i] / np.tan(turn / 2)
        if r < 17.5:
            bad.append((i, round(float(r), 1)))
        mid = P[i] + (u + v) / np.linalg.norm(u + v) * (r / np.cos(turn / 2))
        pts.append(("a", i, P[i] + u * cut[i], P[i] + v * cut[i], mid, r, turn))
    line, marks = [], {}
    last = None

    def go(q):
        nonlocal last
        if last is not None:
            L = np.linalg.norm(q - last)
            for s in np.arange(0, L, 0.25):
                line.append(last + (q - last) * s / L)
        last = q
    for e in pts + ([pts[0]] if lap else []):
        if e[0] == "p":
            go(e[2])
            marks.setdefault(e[1], len(line))
        else:
            _, i, a, b, mid, r, turn = e
            go(a)
            if i in marks:
                break
            a0 = np.arctan2(*(a - mid)[::-1])
            sgn = np.sign((a - mid)[0] * (b - mid)[1] - (a - mid)[1] * (b - mid)[0])
            m = max(2, int(r * turn / 0.25))
            marks[i] = len(line) + m // 2
            for s in range(m):
                w = a0 + sgn * turn * s / m
                line.append(mid + r * np.array([np.cos(w), np.sin(w)]))
            last = b
    if not lap:
        line.append(last)
    L = np.array(line)
    if lap:
        k = marks[0]
        L = np.roll(L, -k, axis=0)
        marks = {i: (m - k) % len(L) for i, m in marks.items()}
    return L, marks, bad


class Way:
    """a course worked out: even samples and everything on them"""

    def __init__(self, cid, c, room):
        self.id, self.c, self.lap = cid, c, bool(c.get("lap"))
        self.msg = []
        L, marks, bad = rounded(c["way"], self.lap)
        for i, r in bad:
            self.msg.append("corner %d is only %.1f round" % (i, r))
        d = np.linalg.norm(np.diff(L, axis=0, append=L[:1] if self.lap else L[-1:]), axis=1)
        s = np.concatenate([[0], np.cumsum(d)])
        total = s[-1] if self.lap else s[-2]
        self.at_corner = [s[marks[i]] for i in range(len(c["way"]))]
        self.total = total
        # heights
        ys = [q[2] for q in c["way"]]
        cs = self.at_corner
        g = np.arange(0, total, 0.5)
        if self.lap:
            y = np.interp(g, cs + [total], ys + [ys[0]])
            y = gaussian_filter1d(y, c.get("soft", 9.0) / 0.5, mode="wrap")
        else:
            y = np.interp(g, cs, ys)
            y = gaussian_filter1d(y, c.get("soft", 9.0) / 0.5, mode="nearest")
        hx, hz = np.interp(g, s[:len(L)], L[:, 0]), np.interp(g, s[:len(L)], L[:, 1])
        fl = ground_of(room, np.stack([hx, hx, hz], 1))
        if "roof" in room:                   # along a slope the track must clear the tiles on its upper side too (not where it goes in)
            need = fl + 9.5 * room["roof"][2] * np.abs(np.gradient(hx, 0.5)) + 0.8
            for _ in range(4):
                y = y + gaussian_filter1d(maximum_filter1d(np.maximum(need - y, 0) * (g < total - 84), 41), 14, mode="nearest") * 1.02
        for q in c.get("ground", []):        # off the track: down on the ground, the floor, or the table top (kind "table")
            on = ((g >= self.units(q[0]) - 8) & (g <= self.units(q[1]) + 8)) * 1.0
            on = gaussian_filter1d(on, 12, mode="wrap" if self.lap else "nearest")
            y = y + (fl + 0.12 + (TABLE if q[2] == "table" else 0.0) - y) * np.clip(on, 0, 1)
        for q in c.get("waves", []):
            a, b = self.units(q[0]), self.units(q[1])
            k = max(1, round((b - a) / q[3]))
            y = y + np.where((g > a) & (g < b), q[2] * 0.5 * (1 - np.cos(2 * np.pi * k * (g - a) / (b - a))), 0)
        y = np.maximum(y, fl + 0.1) if not c.get("dips") else y
        # loops move the road sideways: half before, half behind
        side = np.zeros(len(g))
        loops = []
        for q in c.get("loops", []):
            at, R = self.units(q[0]), q[1]
            sd = q[2] if len(q) > 2 else 1
            reach = q[3] if len(q) > 3 else 52.0
            a = np.clip((g - at + reach) / reach, 0, 1)
            b = np.clip((at + reach - g) / reach, 0, 1)
            sm = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
            side += np.where(g < at, -sm(a), sm(b)) * SHIFT / 2 * sd
            loops.append((at, R, sd))
        # even samples
        n0 = int(round(total / STEP))
        step = total / n0
        S = np.arange(n0) * step if self.lap else np.arange(n0 + 1) * step
        ok = S[:, None] - np.array([a for a, _, _ in loops])[None, :] if loops else None
        px = np.interp(S, s[:len(L)], L[:, 0]) if not self.lap else np.interp(S, s, np.append(L[:, 0], L[0, 0]))
        pz = np.interp(S, s[:len(L)], L[:, 1]) if not self.lap else np.interp(S, s, np.append(L[:, 1], L[0, 1]))
        Y = np.interp(S, g, y)
        sid = np.interp(S, g, side)
        P2 = np.stack([px, pz], 1)
        D = self.dirs(P2)
        Rv = np.stack([-D[:, 1], D[:, 0]], 1)
        P2 = P2 + Rv * sid[:, None]
        pos = np.stack([P2[:, 0], Y, P2[:, 1]], 1)
        up = np.zeros_like(pos)
        up[:, 1] = 1
        rail = np.zeros(len(pos), np.uint8)
        where = S.copy()
        for at, R, sd in sorted(loops, reverse=True):
            i = int(round(at / step))
            p0, d0 = pos[i].copy(), D[i]
            r0 = np.array([-d0[1], d0[0]])
            # just before the loop: shifted -half; just behind: +half
            m = int(round(2 * np.pi * R / STEP))
            th = 2 * np.pi * np.arange(1, m) / m
            base = P2[i] - r0 * sid[i]
            off = (-0.5 + th / (2 * np.pi)) * SHIFT * sd
            q = np.stack([base[0] + d0[0] * R * np.sin(th) + r0[0] * off, pos[i, 1] + R * (1 - np.cos(th)), base[1] + d0[1] * R * np.sin(th) + r0[1] * off], 1)
            uu = np.stack([-d0[0] * np.sin(th), np.cos(th), -d0[1] * np.sin(th)], 1)
            # the sample at the loop itself belongs to what follows
            pre = np.array([[base[0] - r0[0] * SHIFT / 2 * sd, pos[i, 1], base[1] - r0[1] * SHIFT / 2 * sd]])
            pos[i, 0], pos[i, 2] = base + r0 * SHIFT / 2 * sd
            pos = np.concatenate([pos[:i], pre, q, pos[i:]])
            up = np.concatenate([up[:i], [[0, 1, 0]], uu, up[i:]])
            D = np.concatenate([D[:i], np.repeat(d0[None], m, 0), D[i:]])
            rail = np.concatenate([rail[:i], np.ones(m, np.uint8), rail[i:]])
            where = np.concatenate([where[:i], np.full(m, at), where[i:]])
            P2 = pos[:, [0, 2]]
            sid = np.concatenate([sid[:i], np.zeros(m), sid[i:]])
        self.step, self.pos, self.up, self.rail, self.where = step, pos, up, rail, where
        n = self.n = len(pos)
        D2 = self.dirs(pos[:, [0, 2]])
        D2[rail == 1] = D[rail == 1]
        self.dir = D2
        self.right = np.stack([-D2[:, 1], D2[:, 0]], 1)
        # which way is it: one way = LEAD samples, 0 .. finish, RUN samples
        self.first = 0 if self.lap else LEAD
        self.finish = n if self.lap else n - LEAD - RUN
        # jumps
        self.rise, self.ramp, self.hole = np.zeros(n), np.zeros(n), np.zeros(n, np.uint8)
        self.jumps = []
        for q in c.get("jumps", []):
            lip = self.sample(q[0])
            m = max(3, int(round(q[2] / STEP)))
            gap = int(round(q[3] / STEP)) if len(q) > 3 else 0
            for k in range(m + 1):
                self.rise[(lip - m + k) % n] = q[1] * (k / m) ** 1.25
                self.ramp[(lip - m + k) % n] = k / m
            for k in range(1, gap + 1):
                self.hole[(lip + k) % n] = 1
            self.jumps.append([self.local(lip), gap, q[1]])
        # surfaces and edges
        self.surf, self.edge = np.zeros(n, np.uint8), np.zeros(n, np.uint8)
        for q in c.get("ground", []):
            for i in self.span(q[0], q[1]):
                self.surf[i] = SURF.index(q[2])
        for q in c.get("bare", []):
            for i in self.span(q[0], q[1]):
                self.edge[i] = 1
        self.edge[self.hole == 1] = 1
        self.edge[self.rail == 1] = 0
        k = np.diff(np.unwrap(np.arctan2(D2[:, 1], D2[:, 0])))
        self.curv = np.append(k, 0) / step
        if self.lap:
            self.curv[-1] = self.curv[0]
        self.lims = np.where(self.surf > 0, HALF + GROUND_SIDE, WALL - 0.4)
        w = np.ones(7) / 7
        self.lims = np.convolve(np.pad(self.lims, 3, mode="wrap" if self.lap else "edge"), w, "valid")

    def dirs(self, p):
        if self.lap:
            d = np.roll(p, -1, 0) - np.roll(p, 1, 0)
        else:
            d = np.gradient(p, axis=0)
        return d / np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]

    def units(self, at):
        """3.5 -> units along the line (without loops)"""
        cs = self.at_corner + ([self.total] if self.lap else [])
        i = int(at)
        if i >= len(cs) - 1:
            return cs[-1]
        return cs[i] + (cs[i + 1] - cs[i]) * (at - i)

    def sample(self, at):
        """index in the list as it lies (one way: LEAD is the start line)"""
        return int(np.argmin(np.abs(self.where - self.units(at)) + self.rail * 1e-3))

    def local(self, i):
        """index as the game counts it: 0 = the start line"""
        return int((i - self.first) % self.n)

    def span(self, a, b):
        i, j = self.sample(a), self.sample(b)
        return [k % self.n for k in range(i, (j if j >= i else j + self.n) + 1)]


# ---------- checks ----------

def check(w, pts, who, room, tag=""):
    msg = list(w.msg)
    n = w.n
    y = w.pos[:, 1]
    flat = w.rail == 0
    k = np.abs(w.curv)
    k[~flat] = 0
    k[np.roll(~flat, 1) | np.roll(~flat, -1) | np.roll(~flat, 2)] = 0
    for i in np.where(k > 1 / 17.0)[0][::6]:
        msg.append("bend %.1f round at %s" % (1 / k[i], spot(w, i)))
    dy = np.diff(y)
    air = (w.hole == 1) | (np.roll(w.hole, 1) == 1) | (np.roll(w.hole, -1) == 1)
    fl = flat[1:] & flat[:-1] & ~air[1:] & ~air[:-1]
    for i in np.where((dy / w.step < -0.80) & fl)[0][::8]:
        msg.append("too steep down (%.2f) at %s" % (dy[i] / w.step, spot(w, i)))
    for i in np.where((dy / w.step > 0.5) & fl)[0][::8]:
        msg.append("too steep up (%.2f) at %s" % (dy[i] / w.step, spot(w, i)))
    a = range(0, LEAD + 12) if not w.lap else list(range(n - 24, n)) + list(range(0, 12))
    if np.abs(w.curv[list(a)]).max() > 0.02 or np.ptp(y[list(a)]) > 3.0:
        msg.append("the start is not straight and level")
    # two stretches near each other
    lim = w.lims
    pr = cKDTree(w.pos[:, [0, 2]]).query_pairs(2 * lim.max() + 2, output_type="ndarray")
    i, j = pr[:, 0], pr[:, 1]
    g = np.abs(i - j)
    g = np.minimum(g, n - g) if w.lap else g
    keep = (g >= 24) & ~(((w.rail[i] | w.rail[j]) > 0) & (g < 60))
    turns = np.cumsum(w.rail)       # (a loop lies beside its own way in and out)
    keep &= ~((g < 110) & (np.abs(turns[i] - turns[j]) > 0))
    if not w.lap:                   # (behind the finish: inside the next door)
        keep &= np.maximum(i, j) <= n - RUN
    top = y + w.rise
    keep &= (np.hypot(w.pos[i, 0] - w.pos[j, 0], w.pos[i, 2] - w.pos[j, 2]) < lim[i] + lim[j] + 1.4) & (np.abs(top[i] - top[j]) < 8.6)
    seen = set()
    for i, j in pr[keep]:
        key = (i // 20, j // 20)
        if key not in seen:
            seen.add(key)
            msg.append("two stretches meet: %s and %s, heights %.0f / %.0f" % (spot(w, i), spot(w, j), y[i], y[j]))
    # furniture in the road
    near = cKDTree(w.pos[:, [0, 2]]).query(pts[:, [0, 2]], distance_upper_bound=lim.max() + 2)[0] < 99
    pts, who = pts[near], who[near]
    tree = cKDTree(pts[:, [0, 2]])
    hits = {}
    high = 7.0
    for i in range(n):
        if w.rail[i] or not w.lap and i > n - RUN:
            continue
        near = tree.query_ball_point(w.pos[i, [0, 2]], lim[i] + 1.6)
        if not near:
            continue
        near = np.array(near)
        rel = pts[near] - w.pos[i]
        al = rel[:, 0] * w.dir[i, 0] + rel[:, 2] * w.dir[i, 1]
        d = np.abs(rel[:, 0] * w.right[i, 0] + rel[:, 2] * w.right[i, 1])
        low = -0.25 if w.surf[i] == 0 else 0.6
        bad = (np.abs(al) < 1.2) & (d < lim[i] + (0.6 if w.surf[i] == 0 else 0.0)) & (rel[:, 1] > low) & (rel[:, 1] < high + w.rise[i])
        for q in near[bad]:
            hits.setdefault(who[q], {}).setdefault(i // 12, [i, 0.0, q])
            e = hits[who[q]][i // 12]
            e[1] = max(e[1], pts[q, 1] - w.pos[i, 1])
    for name, d in hits.items():
        for i, top, q in list(d.values())[:3]:
            msg.append("%s in the road at %s, up to %.1f above it (x %.0f z %.0f y %.0f)" % (name, spot(w, i), top, *pts[q][[0, 2, 1]]))
    lo, hi = room["lo"], room["hi"]
    m = w.lims + 1
    run = np.abs(np.arange(n) - (n - RUN) / 2) < (n - RUN) / 2 - 16 if not w.lap else np.ones(n, bool)
    out = ((w.pos[:, 0] < lo[0] + m) | (w.pos[:, 0] > hi[0] - m) | (w.pos[:, 2] < lo[1] + m) | (w.pos[:, 2] > hi[1] - m)) & run
    for i in np.where(out)[0][::12]:
        msg.append("outside the room at %s" % spot(w, i))
    fl = ground_of(room, w.pos)
    for i in np.where((y < fl - 0.01) & run)[0][::12]:
        msg.append("under the floor at %s (%.1f, floor %.1f)" % (spot(w, i), y[i], fl[i]))
    for at, gap, up in w.jumps:     # the slowest car of an Easy race (about 21 units/s) must clear every gap
        if gap:
            l = (at + w.first) % n
            x = (gap + 1) * w.step
            m = (y[l] - y[(l - 3) % n]) / (3 * w.step) + up * 1.25 / 12
            need = x * (12 / max(0.01, m * x - (y[(l + gap + 1) % n] - y[l]) + up + 1.4)) ** 0.5
            if need > 20.5:
                msg.append("the gap at %s wants %.1f units/s" % (spot(w, l), need))
    if "roof" in room:              # the tiles are not cut away under the track (a lawn is): they must stay below it, edge to edge
        side = np.max([ground_of(room, w.pos + np.stack([w.right[:, 0] * d, 0 * y, w.right[:, 1] * d], 1)) for d in (-9.0, -5.0, 5.0, 9.0)], 0)
        bad = np.where(w.surf == 0, side + 0.3 > y, side - 1.6 > y) & (w.rail == 0) & (w.hole == 0) & run
        for i in np.where(bad)[0][::6]:
            msg.append("the roof comes through the track at %s (%.1f, tiles %.1f)" % (spot(w, i), y[i], side[i]))
    return [tag + m for m in msg]


def ground_of(room, p):
    """the floor's height under points: a roof [middle z, top, slope], hills [[x, z, radius, height]]
    (mini_racers_tracks.gd `floor_at` is the same sum)"""
    y = np.zeros(len(p))
    if "roof" in room:
        z, top, k = room["roof"]
        y = top - np.abs(p[:, 2] - z) * k
    for x, z, r, h in room.get("hills", []):
        u = np.clip(1 - ((p[:, 0] - x) ** 2 + (p[:, 2] - z) ** 2) / (r * r), 0, None)
        y = y + h * u * u
    return y


def spot(w, i):
    u = w.where[i]
    cs = w.at_corner + ([w.total] if w.lap else [])
    k = max(0, int(np.searchsorted(cs, u, side="right")) - 1)
    f = (u - cs[k]) / max(cs[k + 1] - cs[k], 1e-6) if k + 1 < len(cs) else 0
    return "%.2f (x %.0f z %.0f y %.0f)" % (k + f, w.pos[i, 0], w.pos[i, 2], w.pos[i, 1])


CROSS = {"dog": 9.0, "vacuum": 8.0, "train": 4.0, "beetle": 4.0, "ants": 3.0}      # what comes over the floor: half its width


def free_way(w, pts, who, room, i, wide):
    """how far the floor is free on the left and on the right of sample i (walls, furniture, other stretches)"""
    p, d, r = w.pos[i, [0, 2]], w.dir[i], w.right[i]
    fl = ground_of(room, pts)
    rel = pts[:, [0, 2]] - p
    ok = (np.abs(rel @ d) < wide) & (pts[:, 1] - fl > 1.6) & (pts[:, 1] - fl < 18)
    side = rel[ok] @ r
    q = w.pos[:, [0, 2]] - p
    g = np.abs(np.arange(w.n) - i)
    g = np.minimum(g, w.n - g) if w.lap else g
    other = (g > 12) & (np.abs(q @ d) < wide + 6) & (w.pos[:, 1] - ground_of(room, w.pos) < 19)
    side = np.concatenate([side, (q[other] @ r)])
    out = []
    for s in (-1, 1):
        far = 90.0
        for k in (0, 1):                 # the room's own walls
            if abs(r[k]) > 0.05:
                edge = (room["hi"] if r[k] * s > 0 else room["lo"])[k]
                far = min(far, (edge - p[k]) / (r[k] * s))
        m = side * s
        m = m[m > HALF]
        out.append(round(float(min(far, m.min() if len(m) else 99)), 1))
    return out


def cat_seat(w, pts, room, i):
    """the free spot beside sample i where a sitting cat (a box 24 x 27) has room: [side, units from the middle of the road]"""
    best = None
    fl = ground_of(room, pts)
    road = w.pos[:, [0, 2]]
    for off in range(26, 36, 2):
        for s in (-1, 1):
            c = w.pos[i, [0, 2]] + w.right[i] * s * off
            if (c < np.array(room["lo"]) + 13).any() or (c > np.array(room["hi"]) - 13).any():
                continue
            near = (np.hypot(*(pts[:, [0, 2]] - c).T) < 13.5) & (pts[:, 1] - fl > 1.0) & (pts[:, 1] < 30)
            if near.any() or (np.hypot(*(road - c).T) < 20)[w.pos[:, 1] < 30].any():
                continue
            return [s, off]
    return best


def beasts(w, pts, who, room, msg):
    out = []
    for q in w.c.get("beasts", []):
        kind, i, o = q[0], w.sample(q[1]), dict(q[2] if len(q) > 2 else {})
        if kind in CROSS:
            l, r = free_way(w, pts, who, room, i, CROSS[kind])
            o["l"], o["r"] = l, r
            if min(l, r) < {"dog": 30, "vacuum": 26, "train": 26, "beetle": 15, "ants": 18}[kind]:
                msg.append("no room for the %s at %s: %.0f left, %.0f right" % (kind, spot(w, i), l, r))
            if not w.surf[max(0, i - 4):i + 5].all():
                msg.append("the %s needs the road on the floor at %s" % (kind, spot(w, i)))
        if kind == "cat":
            o["seat"] = cat_seat(w, pts, room, i)
            if not o["seat"]:
                msg.append("no seat for the cat at %s" % spot(w, i))
            elif w.pos[i, 1] > 9:
                msg.append("the cat does not reach %s" % spot(w, i))
        if w.rail[max(0, i - 30):i + 30].any() or w.hole[max(0, i - 10):i + 8].any():
            msg.append("%s beside a loop or a hole at %s" % (kind, spot(w, i)))
        back, on = {"roller": (24, 8), "roach": (4, 46), "slug": (20, 40), "ladybug": (4, 12)}.get(kind, (0, 0))      # where it goes along the road
        sp = [k % w.n for k in range(i - back, i + on)]
        if w.hole[sp].any() or w.rail[sp].any():
            msg.append("the %s at %s runs into a hole or a loop" % (kind, spot(w, i)))
        out.append([kind, w.local(i), o])
    for q in w.c.get("spots", []) + w.c.get("pads", []):
        i = w.sample(q[0])
        if w.hole[max(0, i - 2):i + 3].any() or w.ramp[i:i + 3].any() or w.rail[i:i + 3].any():
            msg.append("a pad or a spill on a ramp, a hole or a loop at %s" % spot(w, i))
    for q in w.c.get("bare", []):
        sp = w.span(q[0], q[1])
        if np.abs(w.curv[sp]).max() > 1 / 30 or w.surf[sp].any() or w.rail[sp].any():
            msg.append("no walls from %s, but it bends, lies on the floor or loops" % spot(w, sp[0]))
    return out


# ---------- stands ----------

def stands(w, pts, room):
    """[x, z, foot, top, heading] where the track needs holding up, and what it rests on"""
    out = []
    near = cKDTree(w.pos[:, [0, 2]]).query(pts[:, [0, 2]], distance_upper_bound=12.0)[0] < 99
    pts = pts[near]
    solid = cKDTree(pts[:, [0, 2]])
    road = cKDTree(w.pos[:, [0, 2]])
    last = -99
    for i in range(0, w.n):
        if w.hole[i] or w.surf[i] or w.ramp[i] > 0:
            continue
        if w.rail[i] or i - last < 11:
            continue
        p = w.pos[i]
        fl = float(ground_of(room, p[None])[0])
        if p[1] - fl < 1.5:
            continue
        feet = []
        for s in (-1, 1):
            q = p[[0, 2]] + w.right[i] * s * (HALF - 1.2)
            near = solid.query_ball_point(q, 1.7)
            y0 = float(ground_of(room, np.array([[q[0], 0, q[1]]]))[0])
            if near:
                h = pts[near][:, 1]
                h = h[h < p[1] - 0.15]
                if len(h):
                    y0 = max(y0, float(h.max()))
            ok = True
            for j in road.query_ball_point(q, WALL + 3.0):
                g = abs(i - j)
                if (min(g, w.n - g) if w.lap else g) > 9 and y0 - 1 < w.pos[j, 1] < p[1] - 2:
                    ok = False
            feet.append((q, y0, ok))
        if not all(f[2] for f in feet):
            continue
        last = i
        for q, y0, _ in feet:
            if p[1] - y0 > 1.2:
                out.append([round(float(q[0]), 2), round(float(q[1]), 2), round(y0, 2), round(float(p[1]) - 0.5, 2), round(float(np.arctan2(-w.dir[i, 0], -w.dir[i, 1])), 3)])
    return out


# ---------- pictures ----------

def plan(w, room, lib, path):
    from PIL import Image, ImageDraw
    k = 2.4
    lo, hi = np.array(room["lo"]) - 70, np.array(room["hi"]) + 70
    im = Image.new("RGB", tuple(((hi - lo) * k).astype(int)), (38, 42, 50))
    d = ImageDraw.Draw(im)
    f = lambda x, z: ((x - lo[0]) * k, (z - lo[1]) * k)
    d.rectangle([*f(*room["lo"]), *f(*room["hi"])], outline=(150, 150, 160), fill=(58, 63, 74))
    for q in room["things"]:
        if q[0].startswith("@"):
            continue
        v, _ = lib[q[0]]
        s = q[5] if len(q) > 5 else 1.0
        a, b = v.min(0) * s, v.max(0) * s
        c = spin(np.array([[a[0], 0, a[2]], [b[0], 0, a[2]], [b[0], 0, b[2]], [a[0], 0, b[2]]]), q[3]) + np.array([q[1], 0, q[2]])
        d.polygon([f(x, z) for x, _, z in c], fill=(96, 86, 70), outline=(180, 160, 120))
        if max(b - a) > 14:
            d.text(f(c[:, 0].mean() - 8, c[:, 2].mean()), q[0], fill=(230, 220, 190))
    for b in room.get("blocks", []):
        c = spin(np.array([[-1, 0, -1], [1, 0, -1], [1, 0, 1], [-1, 0, 1]]) * np.array([b[3] / 2, 0, b[5] / 2]), b[6]) + np.array([b[0], 0, b[2]])
        d.polygon([f(x, z) for x, _, z in c], outline=(120, 150, 180))
    for q in room.get("walls", []):
        d.line([*f(q[0], q[1]), *f(q[2], q[3])], fill=(220, 220, 220), width=3)
    order = np.argsort(w.pos[:, 1], kind="stable")
    top = max(40.0, w.pos[:, 1].max())
    for i in order:
        if w.hole[i]:
            continue
        p, r = w.pos[i, [0, 2]], w.right[i] * w.lims[i]
        u = w.pos[i, 1] / top
        c = (int(70 + 185 * u), int(190 - 90 * u), int(240 - 190 * u)) if not w.surf[i] else (150, 105, 60)
        if w.rail[i]:
            c = (255, 80, 200)
        if w.ramp[i] > 0:
            c = (255, 230, 60)
        d.line([*f(*(p - r)), *f(*(p + r))], fill=c, width=5)
    for i, s in enumerate(w.at_corner):
        j = int(np.argmin(np.abs(w.where - s)))
        x, z = f(w.pos[j, 0], w.pos[j, 2])
        d.text((x - 6, z - 6), "%d" % i, fill=(0, 0, 0))
        d.text((x + 10, z - 6), "%.0f" % w.pos[j, 1], fill=(255, 255, 255))
    for g in (0, w.finish):
        j = (g + w.first) % w.n
        p, r = w.pos[j, [0, 2]], w.right[j] * 12
        d.line([*f(*(p - r)), *f(*(p + r))], fill=(255, 255, 255), width=6)
    im.save(path)


# ---------- the file ----------

_lib, _rooms = None, {}


def work(job):
    """one course: laid, checked, its stands found (in a process of its own)"""
    import mini_racers_zones as zones
    global _lib
    cid, look, plans = job
    c = zones.COURSES[cid]
    _lib = _lib or read_lib()
    room = dict(zones.ROOMS[c["room"]])
    room["things"] = room["things"] + c.get("extra", [])
    key = (c["room"], json.dumps(c.get("extra", [])))
    if key not in _rooms:
        _rooms.clear()
        _rooms[key] = room_cloud(room, _lib)
    pts, who = _rooms[key]
    w = Way(cid, c, room)
    msg = check(w, pts, who, room)
    w.beasts = beasts(w, pts, who, room, msg)
    msg = msg if look else None
    if look and plans:
        Path(plans).mkdir(parents=True, exist_ok=True)
        plan(w, room, _lib, Path(plans) / (cid + ".png"))
    return w, msg, stands(w, pts, room)


def main():
    import mini_racers_zones as zones
    t0 = time.time()
    only = next((a[7:].split(",") for a in sys.argv[1:] if a.startswith("--only=")), None)
    plans = next((a[8:] for a in sys.argv[1:] if a.startswith("--plans=")), None)
    head, blob, wrong = {"lead": LEAD, "run": RUN, "half": HALF, "surf": SURF, "rooms": {}, "courses": {}}, b"", 0
    for rid, r in zones.ROOMS.items():
        head["rooms"][rid] = r
    jobs = [(cid, not only or cid in only, plans) for cid in zones.COURSES]
    with Pool(4) as pool:
        done = pool.map(work, jobs, chunksize=1)
    for (cid, c), (w, msg, st) in zip(zones.COURSES.items(), done):
        if msg is not None:
            print("%-11s %5.0f units, %3d jumps, %d loops, height %.0f..%.0f%s" % (cid, w.n * STEP, len(w.jumps), len(c.get("loops", [])), w.pos[:, 1].min(), w.pos[:, 1].max(), "" if not msg else "   <-- %d" % len(msg)))
            for m in msg[:14]:
                print("     ", m)
            wrong += len(msg)
        ro = (lambda a: a) if w.lap else (lambda a: np.concatenate([a[LEAD:], a[:LEAD]]))
        n = w.n
        head["courses"][cid] = {"room": c["room"], "n": n, "at": len(blob), "lap": w.lap, "step": round(float(w.step), 5), "finish": w.finish, "jumps": w.jumps,
            "pads": [[w.local(w.sample(q[0])), q[1]] for q in c.get("pads", [])], "spots": [[w.local(w.sample(q[0])), *q[1:]] for q in c.get("spots", [])],
            "beasts": w.beasts, "stands": st, "extra": c.get("extra", [])}
        for a in (w.pos, w.up, w.rise, w.lims):
            blob += ro(a).astype("<f4").tobytes()
        for a in (w.surf, w.edge, w.hole, w.rail):
            blob += ro(a).astype("u1").tobytes()
        blob += b"\0" * (-len(blob) % 4)
    j = json.dumps(head, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    OUT.write_bytes(b"MRHS" + struct.pack("<I", len(j)) + j + blob)
    print(len(head["courses"]), "courses,", len(head["rooms"]), "rooms,", OUT.stat().st_size, "bytes,", wrong, "things to put right, %.0f s" % (time.time() - t0))
    return wrong


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
