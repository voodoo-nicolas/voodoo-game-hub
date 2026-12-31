"""Ball Run: the scenery of the places outside the city (beach, snow, jungle, canyon, reef, volcano, space).

    python tools/ball_run_places.py            -> games/ball_run/models/parts.bin

Most shapes are made here (own work); a few plants, rocks and statues come from Kenney's Nature Kit (CC0, owner's copy in
D:/dev/3d), recoloured. Every shape is one triangle list with a colour per corner. Colour alpha = the material the LAND
shader draws (ball_run_places.gd): 0 plain, 0.2 leaves (sway), 0.4 rock (grain), 0.6 falling water / lava, 0.8 underwater
(sways a lot), 1.0 shines by itself.

File: b"BRPL", uint32 length of a JSON header, the header {"raw": bytes unpacked, "m": {name: [first corner, corners]}},
then gzip of: all corners (3 x float32), all normals (3 x float32), all colours (4 x uint8).
"""
import gzip
import json
import math
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games/ball_run/models/parts.bin"
KIT = Path("D:/dev/3d/kenney/nature-kit/Models/GLTF format")

PLAIN, LEAF, ROCK, FLOW, SWIM, LIT = 0.0, 0.2, 0.4, 0.6, 0.8, 1.0


def lin(h, a=0.0):
    """'rrggbb' as it looks -> linear light"""
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.append(np.where(c < 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4), a)


def rot(ax, ay, az):
    cx, sx, cy, sy, cz, sz = math.cos(ax), math.sin(ax), math.cos(ay), math.sin(ay), math.cos(az), math.sin(az)
    x = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return y @ x @ z


class Mesh:
    """Triangles: P (n, 3, 3) corners seen counter-clockwise from outside, C (n, 3, 4) colours, S smooth groups."""

    def __init__(self):
        self.p, self.c, self.s = [], [], []

    def tris(self, p, col, smooth=0):
        p = np.asarray(p, float).reshape(-1, 3, 3)
        col = np.asarray(col, float)
        c = np.broadcast_to(col, (len(p), 3, 4)) if col.ndim == 1 else col.reshape(len(p), 3, 4)
        self.p.append(p)
        self.c.append(np.array(c))
        self.s.append(np.full(len(p), smooth))
        return self

    def put(self, other, pos=(0, 0, 0), scale=1.0, r=(0, 0, 0)):
        m = rot(*r) * np.asarray(scale if np.ndim(scale) else [scale] * 3)
        for p, c, s in zip(other.p, other.c, other.s):
            self.p.append(p @ m.T + np.asarray(pos, float))
            self.c.append(c.copy())
            self.s.append(s + (1000 * len(self.p) if s.max() else 0) * (s > 0))
        return self

    def grid(self, V, col, smooth=0, closed=True):
        """V (rows, columns, 3): a skin over the points; rows go up, columns run counter-clockwise from above."""
        V = np.asarray(V, float)
        n = V.shape[1]
        cols = np.asarray(col, float)
        if cols.ndim == 1:
            cols = np.broadcast_to(cols, V.shape[:2] + (4,))
        T, C = [], []
        for i in range(V.shape[0] - 1):
            for j in range(n if closed else n - 1):
                k = (j + 1) % n
                q = [(i, j), (i, k), (i + 1, k), (i + 1, j)]
                for t in ((0, 1, 2), (0, 2, 3)):
                    a = np.array([V[q[x]] for x in t])
                    if np.linalg.norm(np.cross(a[1] - a[0], a[2] - a[0])) > 1e-9:
                        T.append(a)
                        C.append([cols[q[x]] for x in t])
        return self.tris(T, np.array(C), smooth)

    def tube(self, pts, radii, col, sides=6, smooth=1, cap=True):
        """A bent tube through the points."""
        pts = np.asarray(pts, float)
        rows = []
        ref = np.array([0.3, 0.1, 0.95])
        for i, p in enumerate(pts):
            d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            d /= np.linalg.norm(d)
            u = np.cross(ref, d)
            u /= np.linalg.norm(u)
            w = np.cross(d, u)
            a = np.arange(sides) * 2 * np.pi / sides
            rows.append(p + radii[i] * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w))
        if cap:
            rows.append(np.repeat(pts[-1:], sides, 0))
        return self.grid(np.array(rows), col, smooth)

    def box(self, size, pos, col, r=(0, 0, 0)):
        x, y, z = np.asarray(size) / 2.0
        v = np.array([[-x, -y, -z], [x, -y, -z], [x, -y, z], [-x, -y, z], [-x, y, -z], [x, y, -z], [x, y, z], [-x, y, z]])
        v = v @ rot(*r).T + np.asarray(pos, float)
        f = [(0, 1, 2, 3), (7, 6, 5, 4), (3, 2, 6, 7), (1, 0, 4, 5), (2, 1, 5, 6), (0, 3, 7, 4)]
        return self.tris([v[[q[a] for a in t]] for q in f for t in ((0, 1, 2), (0, 2, 3))], col)

    def blob(self, r, pos, col, seed=0, rough=0.18, sub=2, smooth=0, squash=(1, 1, 1), flat_foot=False):
        """A lumpy ball."""
        v, f = ico(sub)
        n = fuzz(v * 1.3 + seed * 7.1, seed)
        w = v * (1 + rough * n[:, None])
        if flat_foot:
            w[:, 1] = np.maximum(w[:, 1], -0.35)
        return self.tris((w * np.asarray(squash) * r + np.asarray(pos, float))[f], col, smooth)

    def paint(self, fn):
        """fn(centre (n,3), normal (n,3), colour (n,3,4)) -> colour"""
        for i in range(len(self.p)):
            p = self.p[i]
            n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
            self.c[i] = fn(p.mean(1), n, self.c[i])
        return self

    def done(self):
        P, C, S = np.concatenate(self.p), np.concatenate(self.c), np.concatenate(self.s)
        n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        size = np.linalg.norm(n, axis=1)
        keep = size > 1e-9
        P, C, S, n = P[keep], C[keep], S[keep], n[keep]
        N = np.repeat((n / np.linalg.norm(n, axis=1)[:, None])[:, None], 3, 1)
        for g in np.unique(S[S > 0]):
            at = np.where(S == g)[0]
            key = np.round(P[at].reshape(-1, 3), 4)
            _, inv = np.unique(key, axis=0, return_inverse=True)
            inv = inv.ravel()
            acc = np.zeros((inv.max() + 1, 3))
            np.add.at(acc, inv, np.repeat(n[at], 3, 0))
            acc /= np.maximum(np.linalg.norm(acc, axis=1), 1e-9)[:, None]
            N[at] = acc[inv].reshape(-1, 3, 3)
        # Godot's front faces run clockwise
        return P[:, ::-1].reshape(-1, 3), N[:, ::-1].reshape(-1, 3), C[:, ::-1].reshape(-1, 4)


_ico = {}


def ico(sub):
    if sub not in _ico:
        t = (1 + 5 ** 0.5) / 2
        v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
        f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
             (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        v = [np.array(x) / np.linalg.norm(x) for x in v]
        for _ in range(sub):
            mid, g = {}, []

            def half(a, b):
                k = (min(a, b), max(a, b))
                if k not in mid:
                    m = v[a] + v[b]
                    v.append(m / np.linalg.norm(m))
                    mid[k] = len(v) - 1
                return mid[k]
            for a, b, c in f:
                x, y, z = half(a, b), half(b, c), half(c, a)
                g += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
            f = g
        _ico[sub] = np.array(v), np.array(f)
    return _ico[sub]


def fuzz(p, seed=0):
    """Smooth noise about -1..1 at points (n, d): a few slanted waves."""
    p = np.asarray(p, float)
    rng = np.random.default_rng(1000 + seed)
    out = np.zeros(len(p))
    for k, amp in ((1.0, 0.55), (2.1, 0.3), (4.3, 0.15)):
        for _ in range(3):
            d = rng.normal(size=p.shape[1])
            out += amp * 0.6 * np.sin(p @ (d / np.linalg.norm(d)) * k * 2.2 + rng.random() * 6.28)
    return out


def kit(name, colours, size=1.0):
    """A Kenney model, standing on y = 0, `size` metres tall; colours by the names of its materials."""
    b = (KIT / f"{name}.glb").read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    data = b[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
        w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(data, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    m = Mesh()

    def walk(i, M):
        node = j["nodes"][i]
        x, y, z, w = node.get("rotation", [0, 0, 0, 1])
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        L = np.eye(4)
        L[:3, :3] = R * np.array(node.get("scale", [1, 1, 1]))
        L[:3, 3] = node.get("translation", [0, 0, 0])
        M = M @ L
        if "mesh" in node:
            for q in j["meshes"][node["mesh"]]["primitives"]:
                v = acc(q["attributes"]["POSITION"]) @ M[:3, :3].T + M[:3, 3]
                mat = j["materials"][q["material"]]["name"] if "material" in q else "_defaultMat"
                m.tris(v[acc(q["indices"]).ravel().astype(int)], colours.get(mat, colours["*"]))
        for c in node.get("children", []):
            walk(c, M)
    for r in j["scenes"][j.get("scene", 0)]["nodes"]:
        walk(r, np.eye(4))
    P = np.concatenate(m.p)
    lo, k = P[..., 1].min(), size / (P[..., 1].max() - P[..., 1].min())
    m.p = [(p - np.array([0, lo, 0])) * k for p in m.p]
    return m


def shade(m, top, bottom, h=None):
    """Darker near the foot, lighter at the top (light that never reaches down there)."""
    P = np.concatenate(m.p)
    lo, hi = P[..., 1].min(), h or P[..., 1].max()
    for i in range(len(m.p)):
        t = np.clip((m.p[i][..., 1] - lo) / (hi - lo), 0, 1)[..., None]
        lit = (m.c[i][..., 3:] < 0.9)
        m.c[i][..., :3] = np.where(lit, m.c[i][..., :3] * (bottom + (top - bottom) * t), m.c[i][..., :3])
    return m


# ---------- land forms ----------

def mountain(seed, rock, snow=None, rings=11, sides=26, ridge=0.42, power=1.35, snow_from=0.42):
    """1 m tall, about 1 m foot radius; steep flanks with ridges running down."""
    rng = np.random.default_rng(seed)
    a = np.arange(sides) * 2 * np.pi / sides
    rows = []
    ph = rng.random(4) * 6.28
    off = rng.normal(size=2) * 0.10
    for i in range(rings + 1):
        t = i / rings                      # 0 foot .. 1 top
        r = (1 - t) ** (1 / power)
        rib = np.sin(a * 5 + ph[0] + t * 2.2) * 0.5 + np.sin(a * 9 + ph[1] - t * 3) * 0.3 + np.sin(a * 3 + ph[2]) * 0.4
        r = r * (1 + ridge * 0.5 * rib * (1 - t) ** 0.5) + 0.004
        y = t + 0.05 * np.sin(a * 7 + ph[3] + i) * (1 - t) * (i > 0) + rng.normal(size=sides) * 0.018 * (i > 0)
        rows.append(np.stack([np.cos(-a) * r + off[0] * t, y * (1 if i else 0) - (0.02 if i == 0 else 0), np.sin(-a) * r + off[1] * t], 1))
    m = Mesh().grid(np.array(rows), rock)

    def col(c, n, old):
        g = fuzz(c * 9, seed)
        base = old[:, 0, :3] * (0.82 + 0.22 * g)[:, None]
        if snow is not None:
            want = snow_from + 0.10 * g
            s = np.clip((c[:, 1] - want) * 9, 0, 1) * np.clip((n[:, 1] - 0.18) * 6, 0, 1)
            s = np.maximum(s, np.clip((n[:, 1] - 0.62) * 8, 0, 1) * np.clip((c[:, 1] - 0.08) * 12, 0, 1))
            base = base * (1 - s[:, None]) + snow[:3] * s[:, None]
        out = np.concatenate([base, old[:, 0, 3:]], 1)
        return np.repeat(out[:, None], 3, 1)
    return m.paint(col)


def mesa(seed, bands, profile, sides=22, rough=0.16):
    """A table mountain: cliffs in coloured layers, a skirt of rubble. 1 m tall, foot radius about 1."""
    rng = np.random.default_rng(seed)
    a = np.arange(sides) * 2 * np.pi / sides
    out = 1 + rough * (np.sin(a * 2 + rng.random() * 6) + 0.6 * np.sin(a * 5 + rng.random() * 6)) + rng.normal(size=sides) * 0.05
    rows, cols = [], []
    for r, y in profile:
        jag = 1 + rng.normal(size=sides) * 0.03
        rows.append(np.stack([np.cos(-a) * r * out * jag, np.full(sides, y) + rng.normal(size=sides) * 0.008 * (0 < y < 1), np.sin(-a) * r * out * jag], 1))
        cols.append([bands[int(y * 11 + 0.5) % len(bands)]] * sides)
    return Mesh().grid(np.array(rows), np.array(cols))


def rock(seed, col, squash=(1, 0.8, 1), rough=0.32, sub=2):
    m = Mesh().blob(1.0, (0, 0.25, 0), col, seed, rough, sub, squash=squash)
    return m.paint(lambda c, n, old: old * np.concatenate([np.repeat((0.72 + 0.35 * np.clip(n[:, 1], 0, 1) + 0.10 * fuzz(c * 5, seed))[:, None], 3, 1), np.ones((len(c), 1))], 1)[:, None])


def arch(seed, col, inner=9.5, thick=3.2, leg=34.0, depth=4.5, rows=17, sides=9, top=None):
    """A gate of rock over the road: the road runs through its middle at y = 0, the legs go down `leg` metres."""
    rng = np.random.default_rng(seed)
    pts = [(-inner - thick * 0.9, -leg), (-inner - thick * 0.6, -leg * 0.5), (-inner - thick * 0.4, -3.0)]
    for i in range(rows):
        a = math.pi - math.pi * i / (rows - 1)
        pts.append((math.cos(a) * (inner + thick * 0.4), math.sin(a) * (inner * 0.92 + thick * 0.4) + 0.5))
    pts += [(-x, y) for x, y in pts[:3][::-1]]
    R = []
    for i, (x, y) in enumerate(pts):
        down = max(0.0, -y) / leg
        R.append(thick * (0.62 + 0.75 * down) * (1 + 0.14 * math.sin(i * 1.9 + seed)))
    m = Mesh()
    P = np.array([(x, y, 0.0) for x, y in pts])
    ring = []
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        u = np.cross([0, 0, 1.0], d)
        a = np.arange(sides) * 2 * np.pi / sides
        k = 1 + rng.normal(size=sides) * 0.13
        # nothing may lean into the road's opening
        inw = np.clip(np.cos(a) * np.sign(np.dot(u, -(p - np.array([0, 0.5, 0])))), 0, 1)
        k = np.where(inw > 0.3, np.minimum(k, 1.0), k)
        ring.append(p + R[i] * k[:, None] * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * np.array([0, 0, depth / thick * 0.62])))
    m.grid(np.array(ring), col)

    def paint(c, n, old):
        g = 0.80 + 0.20 * fuzz(c * 0.5, seed) + 0.16 * np.sin(c[:, 1] * 1.3 + fuzz(c * 0.2, seed) * 1.5)
        base = old[:, 0, :3] * g[:, None]
        a_ = old[:, 0, 3:]
        if top is not None:
            s = np.clip((n[:, 1] - 0.35) * 5, 0, 1)[:, None]
            base = base * (1 - s) + top[:3] * s
        return np.repeat(np.concatenate([base, a_], 1)[:, None], 3, 1)
    return m.paint(paint)


# ---------- plants, things ----------

def palm(seed, lean, bark, leaf, height=7.5, fronds=9):
    rng = np.random.default_rng(seed)
    m = Mesh()
    pts = [(lean * height * (t ** 1.7), height * t, 0) for t in np.linspace(0, 1, 7)]
    m.tube(pts, [0.30, 0.24, 0.20, 0.18, 0.16, 0.15, 0.17], bark, 6)
    top = np.array(pts[-1])
    for i in range(fronds):
        a = 2 * np.pi * i / fronds + rng.random() * 0.4
        up = 0.75 - 0.5 * (i % 3) / 2 + rng.random() * 0.2
        L = 3.1 + rng.random() * 0.8
        out = np.array([math.cos(a), 0, math.sin(a)])
        side = np.array([-math.sin(a), 0, math.cos(a)])
        rows = []
        for t in np.linspace(0, 1, 6):
            c = top + out * L * t * (1 - 0.12 * t) + np.array([0, 1, 0]) * (up * L * t * 0.75 - L * 0.95 * t * t)
            w = 0.62 * math.sin(math.pi * min(1.0, 0.12 + t * 0.88)) + 0.03
            drop = np.array([0, 0.45 * w, 0])
            rows.append([c - side * w - drop, c, c + side * w - drop])
        rows = np.array(rows)
        for k in range(5):
            shade_ = 0.70 + 0.30 * (k / 4)
            for q in ((0, 1), (1, 2)):
                f = leaf * np.array([shade_ * (1.0 if q[0] else 0.82)] * 3 + [1])
                A, B, C, D = rows[k][q[0]], rows[k][q[1]], rows[k + 1][q[1]], rows[k + 1][q[0]]
                m.tris([A, B, C, A, C, D], f)
                m.tris([A, C, B, A, D, C], f * np.array([0.55, 0.6, 0.55, 1]))
    for i in range(3):
        m.blob(0.17, top + np.array([math.cos(i * 2.1) * 0.25, -0.22, math.sin(i * 2.1) * 0.25]), lin("5a3a20"), i, 0.05, 0)
    return m


def giant_tree(seed, bark, leaf, height=46.0):
    """A rainforest giant: buttress roots, a bare trunk, layers of crown, hanging vines."""
    rng = np.random.default_rng(seed)
    m = Mesh()
    H = np.linspace(0, 1, 7)
    wob = np.cumsum(rng.normal(size=(7, 2)) * 0.5, 0)
    pts = [(wob[i][0], h * height * 0.80, wob[i][1]) for i, h in enumerate(H)]
    m.tube(pts, [2.3, 1.5, 1.25, 1.1, 1.0, 0.9, 0.7], bark, 9)
    for i in range(6):
        a = i * 1.047 + rng.random() * 0.3
        d = np.array([math.cos(a), 0, math.sin(a)])
        s = np.array([-d[2], 0, d[0]]) * 0.28
        foot, up = d * 5.2 - np.array([0, 0.5, 0]), np.array([0, 8.0, 0]) + d * 1.0
        base = d * 1.0 - np.array([0, 0.5, 0])
        for sg in (1, -1):
            t = [base + s * sg, foot, up + s * sg]
            m.tris(t if sg > 0 else t[::-1], bark * np.array([0.8, 0.8, 0.8, 1]))
    for i in range(9):
        a = i * 2.4
        lay = i % 3
        r = [7.5, 6.0, 5.0][lay] * (0.85 + rng.random() * 0.4)
        out = [7.0, 5.0, 1.5][lay]
        y = height * [0.70, 0.82, 0.94][lay] + rng.random() * 2.5
        p = np.array([math.cos(a) * out + wob[-1][0], y, math.sin(a) * out + wob[-1][1]])
        blob = Mesh().blob(r, p, leaf, seed * 10 + i, 0.30, 1, squash=(1, 0.46, 1))
        blob.paint(lambda c, n, old, y=y: old * np.concatenate([np.repeat((0.50 + 0.42 * np.clip(n[:, 1], -0.3, 1) + 0.16 * fuzz(c * 0.5, 3))[:, None], 3, 1), np.ones((len(c), 1))], 1)[:, None])
        m.put(blob)
        if i < 6:
            m.tube([(p[0] * 0.95, y, p[2] * 0.95), (p[0] * 1.02, y - 7, p[2] * 1.02), (p[0], y - 9 - rng.random() * 9, p[2])], [0.10, 0.09, 0.06], lin("2e5a1c", LEAF), 3)
    return m


def fern(leaf, n=8, L=1.7):
    m = Mesh()
    for i in range(n):
        a = 2 * np.pi * i / n + (i % 2) * 0.2
        out, side = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        rows = [[out * L * t + np.array([0, 1.25 * L * t * (1 - 0.72 * t), 0]) + side * w * 0.30 for w in (-math.sin(math.pi * (0.1 + 0.9 * t)), math.sin(math.pi * (0.1 + 0.9 * t)))] for t in np.linspace(0, 1, 5)]
        for k in range(4):
            A, B, C, D = rows[k][0], rows[k][1], rows[k + 1][1], rows[k + 1][0]
            f = leaf * np.array([0.6 + 0.12 * k] * 3 + [1])
            m.tris([A, C, B, A, D, C], f)
            m.tris([A, B, C, A, C, D], f * np.array([0.6, 0.6, 0.6, 1]))
    return m


def umbrella(c1, c2):
    m = Mesh()
    m.tube([(0, 0, 0), (0, 2.5, 0)], [0.05, 0.05], lin("e8e4da"), 5)
    n = 10
    for i in range(n):
        a, b = 2 * np.pi * i / n, 2 * np.pi * (i + 1) / n
        A = np.array([math.cos(a) * 1.75, 2.0, math.sin(a) * 1.75])
        B = np.array([math.cos(b) * 1.75, 2.0, math.sin(b) * 1.75])
        T = np.array([0, 2.75, 0])
        c = c1 if i % 2 else c2
        m.tris([A, T, B], c)
        m.tris([A, B, T], c * np.array([0.5, 0.5, 0.5, 1]))
        d = np.array([0, -0.22, 0])
        m.tris([A, B, B + d, A, B + d, A + d], c * np.array([0.85, 0.85, 0.85, 1]))
        m.tris([A, B + d, B, A, A + d, B + d], c * np.array([0.5, 0.5, 0.5, 1]))
    # a towel and a cushion beside it
    m.box((0.95, 0.05, 1.9), (1.3, 0.05, 0.3), c1, (0, 0.3, 0))
    m.box((0.6, 0.14, 0.35), (1.05, 0.12, -0.45), c2, (0, 0.3, 0))
    return m


def sailboat(sail, sail2, hull):
    m = Mesh()
    z = np.linspace(-3.4, 3.0, 8)
    w = [0.05, 0.7, 1.05, 1.2, 1.2, 1.12, 1.0, 0.9]
    rows = []
    for x_, y in ((0.35, -0.5), (0.85, 0.1), (1.0, 0.75)):
        rows.append([(k * x_, y + 0.35 * (1 - i / 7) ** 2, z[i]) for i, k in enumerate(w)] + [(-k * x_, y + 0.35 * (1 - i / 7) ** 2, z[i]) for i, k in reversed(list(enumerate(w)))])
    m.grid(np.array(rows), hull)
    m.grid(np.array([rows[-1], [(x * 0.1, y - 0.12, zz) for x, y, zz in rows[-1]]]), lin("9a6a3c"))
    m.box((0.9, 0.5, 1.4), (0, 0.95, 1.0), lin("f2efe6"))
    m.tube([(0, 0.6, -0.4), (0, 8.6, -0.4)], [0.07, 0.05], lin("d8d2c4"), 5)
    m.tube([(0, 1.5, -0.4), (0, 1.5, 2.9)], [0.05, 0.05], lin("d8d2c4"), 4)
    for c, tri in ((sail, [(0.0, 8.3, -0.3), (0, 1.65, -0.3), (0, 1.65, 2.8)]), (sail2, [(0, 7.4, -0.55), (0, 1.3, -3.2), (0, 1.5, -0.6)])):
        a, b, d = [np.array(q, float) for q in tri]
        mid = (a + b + d) / 3 + np.array([0.55, 0, 0])
        for p, q in ((a, b), (b, d), (d, a)):
            m.tris([p, q, mid], c)
            m.tris([p, mid, q], c * np.array([0.85, 0.85, 0.88, 1]))
    return m


def hut(wall, roof):
    """A stilt house over the water with a lamp in the window."""
    m = Mesh()
    for x in (-2.2, 2.2):
        for z in (-1.8, 1.8):
            m.tube([(x, -3.5, z), (x, 1.0, z)], [0.14, 0.14], lin("5c4028"), 5)
    m.box((5.6, 0.22, 4.8), (0, 1.0, 0), lin("8a6238"))
    m.box((4.0, 2.2, 3.2), (0, 2.2, 0), wall)
    m.box((0.9, 0.9, 0.06), (0.9, 2.4, 1.63), lin("ffc870", LIT))
    m.box((0.9, 0.9, 0.06), (0.9, 2.4, -1.63), lin("ffc870", LIT))
    m.box((0.8, 1.6, 0.06), (-0.8, 1.95, 1.63), lin("4a3018"))
    a, b = np.array([[-2.9, 3.1, -2.6], [2.9, 3.1, -2.6], [2.9, 3.1, 2.6], [-2.9, 3.1, 2.6]]), np.array([[-0.8, 5.3, 0], [0.8, 5.3, 0]])
    for t in ([a[3], a[2], b[1], a[3], b[1], b[0]], [a[1], a[0], b[0], a[1], b[0], b[1]], [a[2], a[1], b[1]], [a[0], a[3], b[0]]):
        m.tris(t, roof)
    m.tris([a[0], a[1], a[2], a[0], a[2], a[3]], roof * np.array([0.4, 0.4, 0.4, 1]))
    return m


def lighthouse():
    m = Mesh()
    r = [2.4, 2.2, 2.05, 1.9, 1.78, 1.66, 1.55, 1.45]
    for i in range(7):
        m.tube([(0, i * 2.4, 0), (0, i * 2.4 + 2.4, 0)], [r[i], r[i + 1]], lin("d8301e") if i % 2 else lin("f4f1ea"), 14, 1, False)
    m.tube([(0, 16.8, 0), (0, 17.1, 0)], [2.1, 2.1], lin("30343c"), 14, 0)
    m.tube([(0, 17.1, 0), (0, 19.0, 0)], [1.05, 1.05], lin("fff0b0", LIT), 10, 0, False)
    m.tube([(0, 19.0, 0), (0, 20.4, 0)], [1.5, 0.1], lin("d8301e"), 12, 0)
    m.put(rock(3, lin("8a8478", ROCK)), (0, -1.2, 0), (6.5, 3.0, 6.0))
    return m


def snowy(m, amount=0.25, snow="eef4ff"):
    s = lin(snow)
    return m.paint(lambda c, n, old: np.where((n[:, 1] > amount)[:, None, None], np.concatenate([np.broadcast_to(s[:3], old[..., :3].shape), old[..., 3:]], 2), old))


def pine(seed, leaf, bark, tiers=4, sides=8, height=9.0):
    rng = np.random.default_rng(seed)
    m = Mesh().tube([(0, 0, 0), (0, height * 0.35, 0)], [0.26, 0.2], bark, 5)
    for i in range(tiers):
        t = i / tiers
        y0, y1 = height * (0.16 + 0.62 * t), height * (0.16 + 0.62 * t + 0.36 * (1 - 0.35 * t))
        r = height * 0.26 * (1 - 0.72 * t)
        a = np.arange(sides) * 2 * np.pi / sides + rng.random() * 3
        k = 1 + 0.16 * np.where(np.arange(sides) % 2, 1, -1)
        rim = np.stack([np.cos(-a) * r * k, y0 - 0.25 * (k - 1) * 4 + rng.normal(size=sides) * 0.08, np.sin(-a) * r * k], 1)
        top = np.array([[0, min(y1, height), 0]] * sides)
        m.grid(np.array([rim, top]), leaf * np.array([0.75 + 0.25 * t] * 3 + [1]))
        m.grid(np.array([np.array([[0, y0 + 0.5, 0]] * sides), rim]), leaf * np.array([0.35, 0.35, 0.4, 1]))
    return m


def chalet():
    m = Mesh()
    m.box((6, 2.6, 5), (0, 1.3, 0), lin("6e4526"))
    m.box((6.1, 1.0, 5.1), (0, 0.3, 0), lin("77787e", ROCK))
    for x in (-1.6, 1.6):
        for z in (2.53, -2.53):
            m.box((1.1, 1.0, 0.08), (x, 1.7, z), lin("ffc060", LIT))
    a = np.array([[-3.8, 2.4, -3.3], [3.8, 2.4, -3.3], [3.8, 2.4, 3.3], [-3.8, 2.4, 3.3]])
    b = np.array([[0, 5.4, -3.3], [0, 5.4, 3.3]])
    s = lin("f0f5ff")
    m.tris([a[0], a[3], b[1], a[0], b[1], b[0], a[2], a[1], b[0], a[2], b[0], b[1]], s)
    m.tris([a[3], a[2], b[1], a[1], a[0], b[0]], lin("7c5230"))
    m.tris([a[0], a[1], a[2], a[0], a[2], a[3]], lin("302018"))
    m.box((0.8, 1.8, 0.8), (1.6, 4.8, -1.0), lin("6a6a70", ROCK))
    return m


def temple(stone, moss, steps=6):
    """A stepped pyramid with a stair, a shrine on top and fire in its door."""
    m = Mesh()
    for i in range(steps):
        w = 22 - i * 3.0
        m.box((w, 2.6, w), (0, 1.3 + i * 2.6, 0), stone)
        m.box((w + 0.4, 0.4, w + 0.4), (0, 2.5 + i * 2.6, 0), stone * np.array([1.2, 1.2, 1.2, 1]))
    h = steps * 2.6
    for s in range(26):
        t = s / 26
        m.box((4.2, h / 26 + 0.02, 1.2), (0, h * (t + 0.5 / 26), 12.0 - 8.6 * t), stone * np.array([1.3, 1.3, 1.3, 1]))
        m.box((4.2, h / 26 + 0.02, 1.2), (0, h * (t + 0.5 / 26), -12.0 + 8.6 * t), stone * np.array([1.3, 1.3, 1.3, 1]))
    m.box((5.4, 3.6, 5.4), (0, h + 1.8, 0), stone)
    m.box((6.2, 0.7, 6.2), (0, h + 3.8, 0), stone * np.array([1.25, 1.25, 1.25, 1]))
    m.box((2.2, 1.6, 2.2), (0, h + 4.8, 0), stone)
    for z in (2.72, -2.72):
        m.box((1.5, 2.3, 0.05), (0, h + 1.15, z), lin("ffa030", LIT))

    def mossy(c, n, old):
        s = np.clip((n[:, 1] - 0.5) * 3, 0, 1) * np.clip(0.55 + 0.9 * fuzz(c * 0.35, 5), 0, 1) * (old[:, 0, 3] < 0.9)
        out = old.copy()
        out[..., :3] = old[..., :3] * (1 - s[:, None, None]) + moss[:3] * s[:, None, None]
        return out
    return m.paint(mossy)


def waterfall(stone, water, w=13.0, h=44.0):
    """A cliff with a fall down its face (the side that looks along +z)."""
    m = Mesh()
    rng = np.random.default_rng(8)
    X = np.linspace(-w, w, 9)
    rows = []
    for y in np.linspace(0, 1, 7):
        rows.append([(x, y * h + rng.normal() * 0.8, -2.0 - 5.0 * y + rng.normal() * 1.1 - 6 * (abs(x) / w) ** 3) for x in X])
    m.grid(np.array(rows), stone, 0, False)
    m.grid(np.array([rows[-1], [(x * 0.95, h - 2, -30) for x in X]]), lin("2f5a1e", LEAF), 0, False)
    fall = []
    for y in np.linspace(0, 1, 7):
        fall.append([(x, y * h + 0.6, 0.6 - 4.6 * y + 0.6 * math.cos(x * 1.3)) for x in np.linspace(-3.4, 3.4, 5)])
    m.grid(np.array(fall), water, 1, False)
    for i in range(7):
        m.put(rock(20 + i, stone), (rng.uniform(-w, w), 0.0, rng.uniform(1, 5)), rng.uniform(1.4, 3.0))
    return m


def branch_coral(seed, col, depth=3):
    rng = np.random.default_rng(seed)
    m = Mesh()

    def grow(p, d, L, r, k):
        q = p + d * L
        mid = (p + q) / 2 + rng.normal(size=3) * L * 0.08
        tint = col * np.array([1.0 + 0.16 * (depth - k)] * 3 + [1])
        m.tube([p, mid, q], [r, r * 0.85, r * 0.7], tint, 5, 1, k == 0)
        if k:
            for _ in range(3 if k > 2 else 2):
                e = d + rng.normal(size=3) * 0.62 + np.array([0, 0.35, 0])
                grow(q, e / np.linalg.norm(e), L * 0.78, r * 0.68, k - 1)
    grow(np.zeros(3), np.array([0, 1.0, 0]), 0.9, 0.26, depth)
    return m


def tube_coral(seed, col, n=9):
    rng = np.random.default_rng(seed)
    m = Mesh()
    for i in range(n):
        a, d = i * 2.4, 0.16 * math.sqrt(i) * 1.6
        h = 2.6 - 0.5 * d * 2 + rng.random() * 1.1
        base = np.array([math.cos(a) * d, 0, math.sin(a) * d])
        out = base * 0.7
        r = 0.26 + rng.random() * 0.1
        m.tube([base, base + out * 0.4 + [0, h * 0.5, 0], base + out + [0, h, 0]], [r * 0.7, r * 0.85, r * 1.1], col * np.array([0.7 + 0.5 * rng.random()] * 3 + [1]), 8, 1, False)
        top = base + out + [0, h, 0]
        m.tube([top, top - np.array([0, 0.5, 0])], [r * 1.1, r * 0.5], col * np.array([0.18, 0.18, 0.22, 1]), 8, 1, True)
    return m


def fan_coral(col):
    m = Mesh()
    a = np.linspace(0.12, np.pi - 0.12, 13)
    rows = [np.zeros((13, 3))]
    for r in (0.5, 1.2, 2.0, 2.6):
        k = r * (1 + 0.10 * np.sin(a * 11))
        rows.append(np.stack([np.cos(a) * k, np.sin(a) * k * 1.05, 0.22 * np.sin(a * 5 + r)], 1))
    c = np.array([[col * np.array([(0.55 + 0.17 * i) * (1.0 if j % 2 else 0.6)] * 3 + [1]) for j in range(13)] for i in range(5)])
    m.grid(np.array(rows), c, 0, False)
    m.grid(np.array([r[::-1] for r in rows]), c[:, ::-1] * np.array([0.7, 0.7, 0.7, 1]), 0, False)
    return m


def kelp(seed, col, h=13.0):
    rng = np.random.default_rng(seed)
    m = Mesh()
    for s in range(4):
        x, z, L = rng.normal() * 0.8, rng.normal() * 0.8, h * (0.6 + 0.4 * rng.random())
        a = rng.random() * 3.1
        side = np.array([math.cos(a), 0, math.sin(a)])
        rows = []
        for t in np.linspace(0, 1, 9):
            c = np.array([x + 0.5 * math.sin(t * 5 + s), t * L, z + 0.5 * math.cos(t * 4 + s)])
            w = 0.34 * math.sin(math.pi * (0.10 + 0.88 * t))
            rows.append([c - side * w, c + side * w])
        c = np.array([[col * np.array([0.45 + 0.75 * i / 8] * 3 + [1])] * 2 for i in range(9)])
        m.grid(np.array(rows), c, 0, False)
        m.grid(np.array([r[::-1] for r in rows]), c * np.array([0.8, 0.8, 0.8, 1]), 0, False)
    return m


def school(seed, body, fin, n=13, size=1.0):
    """Fish swimming together towards -z."""
    rng = np.random.default_rng(seed)
    f = Mesh()
    z = np.array([-0.62, -0.42, -0.1, 0.25, 0.5])
    w, h = [0.01, 0.10, 0.15, 0.09, 0.03], [0.01, 0.20, 0.30, 0.17, 0.06]
    rows = [[(math.cos(-a) * w[i], math.sin(-a) * h[i], z[i]) for a in np.arange(6) * np.pi / 3] for i in range(5)]
    f.grid(np.array(rows)[:, ::-1], body, 1)
    for t in ([(0, 0, 0.45), (0, 0.32, 0.85), (0, 0, 0.70)], [(0, 0, 0.45), (0, 0, 0.70), (0, -0.32, 0.85)], [(0, 0.24, -0.2), (0, 0.48, 0.15), (0, 0.16, 0.25)]):
        f.tris([t], fin)
        f.tris([t[::-1]], fin)
    m = Mesh()
    for i in range(n):
        m.put(f, (rng.normal() * 2.2, rng.normal() * 1.1, rng.normal() * 2.6), size * rng.uniform(0.75, 1.2), (0, rng.normal() * 0.12, 0))
    return m


def jelly(col):
    m = Mesh()
    a = np.arange(12) * 2 * np.pi / 12
    rows = [np.stack([np.cos(-a) * r, np.full(12, y), np.sin(-a) * r], 1) for r, y in ((0.95, 0.0), (1.05, 0.25), (0.85, 0.7), (0.45, 0.98), (0.001, 1.06))]
    m.grid(np.array(rows), col, 1)
    for i in range(8):
        b = i * 0.785
        p = np.array([math.cos(b) * 0.7, 0.05, math.sin(b) * 0.7])
        s = np.array([-math.sin(b), 0, math.cos(b)]) * 0.05
        q, e = p * [0.9, 1, 0.9] - [0, 1.5, 0], p * [0.6, 1, 0.6] - [0, 3.0, 0]
        for A, B in ((p, q), (q, e)):
            m.tris([A - s, B - s, B + s, A - s, B + s, A + s], col * np.array([0.6, 0.6, 0.6, 1]))
            m.tris([A - s, B + s, B - s, A - s, A + s, B + s], col * np.array([0.6, 0.6, 0.6, 1]))
    return m


def wreck():
    """An old wooden ship lying on the sand, ribs showing."""
    m = Mesh()
    wood, dark = lin("4c3d2c", ROCK), lin("2c251c", ROCK)
    z = np.linspace(-13, 12, 11)
    w = np.array([0.2, 2.0, 3.2, 4.0, 4.3, 4.4, 4.3, 4.1, 3.8, 3.4, 3.0])
    prof = [(0.05, -3.4), (0.55, -2.6), (0.88, -1.0), (1.0, 0.8), (0.96, 2.4)]
    for sg in (1, -1):
        for i in range(10):
            for k in range(4):
                if (i * 7 + k * 3 + (sg > 0) * 4) % 9 in (0, 5) and k > 0:
                    continue
                g = lambda ii, kk: np.array([sg * w[ii] * prof[kk][0], prof[kk][1] + 2.2 * (abs(z[ii]) / 13) ** 3, z[ii]])
                q = [g(i, k), g(i + 1, k), g(i + 1, k + 1), g(i, k + 1)]
                t = [q[0], q[1], q[2], q[0], q[2], q[3]]
                m.tris(t, wood if sg < 0 else wood)
                m.tris(t[::-1], dark)
        for i in range(1, 11):
            m.tube([(sg * w[i] * a * 0.97, b + 2.2 * (abs(z[i]) / 13) ** 3 + (0.9 if j == 4 else 0), z[i]) for j, (a, b) in enumerate(prof)], [0.20] * 5, wood, 4, 0)
    m.tube([(0, -3, 1), (1.5, 11, 1.8)], [0.42, 0.22], wood, 6)
    m.tube([(-3.6, 7.4, 1.4), (5.2, 8.6, 1.8)], [0.16, 0.12], wood, 5)
    out = Mesh()
    return out.put(m, (0, 2.2, 0), 1.0, (0.10, 0, 0.32))


def basalt(seed, col, n=16):
    """Six-sided columns, tall in the middle."""
    m = Mesh()
    rng = np.random.default_rng(seed)
    for i in range(n):
        a, d = i * 2.4, 0.92 * math.sqrt(i)
        x, z = math.cos(a) * d, math.sin(a) * d
        h = max(0.6, 9.0 - d * 1.9 + rng.normal() * 1.3)
        s = 0.62 + 0.4 * rng.random()
        m.tube([(x, -1, z), (x, h, z)], [0.92, 0.90], col * np.array([s, s, s, 1]), 6, 0)
    return m


def spire(seed, col):
    """A crooked black rock (the LAND shader draws the glowing cracks)."""
    return mountain(seed, col, None, 9, 14, 0.5, 0.8)


def volcano(rockc, lava):
    """1 m tall, the crater open and full of fire, three streams running down."""
    sides, rings = 40, 14
    a = np.arange(sides) * 2 * np.pi / sides
    rng = np.random.default_rng(4)
    rows, cols = [], []
    for i in range(rings + 1):
        t = i / rings
        r = 0.16 + 1.15 * (1 - t) ** 1.7
        rib = 0.06 * np.sin(a * 9 + t * 2) + 0.05 * np.sin(a * 5 + 1.0)
        rr = r * (1 + rib * (1 - t))
        y = t * (1 + (0.05 * np.sin(a * 3 + 2) if i == rings else 0))
        rows.append(np.stack([np.cos(-a) * rr, np.zeros(sides) + y + rng.normal(size=sides) * 0.008 * (i > 0), np.sin(-a) * rr], 1))
        c = []
        for j in range(sides):
            g = 0.75 + 0.35 * rng.random()
            stream = min(abs(((a[j] - s - 0.12 * math.sin(t * 7 + s)) + np.pi) % (2 * np.pi) - np.pi) for s in (0.6, 2.7, 4.6))
            c.append(lava if stream < 0.15 and t > 0.12 else rockc * np.array([g, g, g, 1]))
        cols.append(c)
    m = Mesh().grid(np.array(rows), np.array(cols))
    lake = np.stack([np.cos(-a) * 0.02, np.full(sides, 0.93), np.sin(-a) * 0.02], 1)
    m.grid(np.array([rows[-1], np.stack([np.cos(-a) * 0.13, np.full(sides, 0.93), np.sin(-a) * 0.13], 1)]), rockc * np.array([2.2, 1.2, 1.0, 1]))
    m.grid(np.array([np.stack([np.cos(-a) * 0.13, np.full(sides, 0.93), np.sin(-a) * 0.13], 1), lake]), lava)
    return m


def dead_tree(seed, col):
    rng = np.random.default_rng(seed)
    m = Mesh()

    def grow(p, d, L, r, k):
        q = p + d * L
        m.tube([p, q], [r, r * 0.62], col, 5, 1, k == 0)
        if k:
            for _ in range(2 + (k > 2)):
                e = d + rng.normal(size=3) * 0.55 + [0, 0.1, 0]
                grow(q, e / np.linalg.norm(e), L * 0.68, r * 0.6, k - 1)
    grow(np.zeros(3), np.array([0.05, 1.0, 0]), 2.4, 0.32, 3)
    return m


def asteroid(seed, col):
    m = Mesh().blob(1.0, (0, 0, 0), col, seed, 0.30, 2, squash=(1.15, 0.85, 1.0))

    def pits(c, n, old):
        g = 0.72 + 0.30 * fuzz(c * 3.2, seed) + 0.12 * fuzz(c * 9, seed + 1)
        out = old.copy()
        out[..., :3] *= np.clip(g, 0.3, 1.3)[:, None, None]
        return out
    return m.paint(pits)


def crystal(col, seed=1):
    m = Mesh()
    rng = np.random.default_rng(seed)
    for i in range(7):
        d = rng.normal(size=3) * 0.5 + [0, 1.0, 0]
        d /= np.linalg.norm(d)
        L, r = 1.4 + 2.4 * rng.random() * (1 if i else 1.4), 0.22 + 0.16 * rng.random()
        b = np.array([rng.normal() * 0.45, -0.3, rng.normal() * 0.45])
        s = 0.55 + 0.5 * rng.random()
        m.tube([b, b + d * L * 0.8, b + d * L], [r * 0.8, r, 0.01], col * np.array([s, s, s, 1]), 6, 0)
    return m


def station():
    """A space station: a wheel with spokes, lit windows, two solar wings."""
    m = Mesh()
    hull, dark = lin("aab2c4"), lin("3a4254")
    n = 24
    a = np.arange(n + 1) * 2 * np.pi / n
    m.tube(np.stack([np.cos(a) * 9, np.zeros(n + 1), np.sin(a) * 9], 1), [1.15] * (n + 1), hull, 8, 0, False)
    for i in range(0, n, 1):
        p = np.array([math.cos(a[i]) * 10.13, 0, math.sin(a[i]) * 10.13])
        m.box((0.10, 0.45, 1.2), p, lin("ffd890" if i % 5 else "60d8ff", LIT), (0, -a[i], 0))
    for i in range(4):
        b = i * np.pi / 2
        m.tube([(0, 0, 0), (math.cos(b) * 8.2, 0, math.sin(b) * 8.2)], [0.45, 0.45], hull, 6, 0)
    m.tube([(0, -4.5, 0), (0, 5.5, 0)], [1.5, 1.5], hull, 12, 1)
    m.tube([(0, 5.5, 0), (0, 7.2, 0)], [1.5, 0.3], dark, 12, 1)
    m.tube([(0, 7.2, 0), (0, 10.5, 0)], [0.08, 0.05], hull, 4)
    m.blob(0.3, (0, 10.6, 0), lin("ff4030", LIT), 0, 0, 1)
    for sg in (1, -1):
        m.box((14, 0.12, 4.4), (sg * 9.5, -4.2, 0), lin("16305e"))
        for k in range(6):
            m.box((0.12, 0.16, 4.5), (sg * (3.6 + k * 2.4), -4.2, 0), hull)
    return m


def satellite():
    m = Mesh().box((1.6, 1.6, 2.4), (0, 0, 0), lin("d8a840"))
    for sg in (1, -1):
        m.box((5.0, 0.08, 1.9), (sg * 3.7, 0, 0), lin("1c3a70"))
        m.box((0.10, 0.12, 2.0), (sg * 3.7, 0, 0), lin("aab2c4"))
    m.tube([(0, 0.8, 0), (0, 1.7, 0), (0, 2.1, 0)], [0.08, 0.10, 1.1], lin("e6eaf2"), 10, 0, False)
    return m.box((0.2, 0.2, 0.2), (0, -0.95, 1.0), lin("ff4030", LIT))


def balloon(c1, c2):
    """A hot-air balloon."""
    m = Mesh()
    n = 16
    a = np.arange(n) * 2 * np.pi / n
    prof = [(0.7, 0.0), (1.9, 1.6), (3.2, 3.6), (3.75, 5.6), (3.3, 7.6), (2.0, 9.0), (0.01, 9.6)]
    rows = np.array([np.stack([np.cos(-a) * r, np.full(n, y), np.sin(-a) * r], 1) for r, y in prof])
    for j in range(n):
        m.grid(rows[:, [j, (j + 1) % n]], c1 if (j // 2) % 2 else c2, 0, False)
    m.tube([(0, 0.02, 0), (0, 0.6, 0)], [0.5, 0.3], lin("ffb040", LIT), 8, 0)
    m.box((1.1, 0.9, 1.1), (0, -1.9, 0), lin("7a5028"))
    for x in (-0.5, 0.5):
        for z in (-0.5, 0.5):
            m.tube([(x, -1.5, z), (x * 1.2, 0.05, z * 1.2)], [0.03, 0.03], lin("40302a"), 3)
    return m


def gulls():
    m = Mesh()
    rng = np.random.default_rng(2)
    for i in range(5):
        p = np.array([rng.normal() * 3, rng.normal() * 1.2, rng.normal() * 3])
        for sg in (1, -1):
            A, B, C, D = p, p + [sg * 0.55, 0.30, -0.05], p + [sg * 1.25, 0.12, 0.15], p + [0, 0, 0.28]
            for t in ([A, B, D], [B, C, D]):
                m.tris([t], lin("f4f6fa"))
                m.tris([t[::-1]], lin("c4ccd8"))
    return m


def build():
    M = {}
    bark, leaf = lin("8a6a48"), lin("4c9a3a", LEAF)
    # --- beach ---
    M["palm_a"] = palm(1, 0.22, bark, lin("3f9a34", LEAF))
    M["palm_b"] = palm(2, -0.10, bark, lin("56a838", LEAF), 9.0, 10)
    M["umbrella_a"] = umbrella(lin("ff5a3c"), lin("fff6e6"))
    M["umbrella_b"] = umbrella(lin("1fa8d8"), lin("ffe070"))
    M["sailboat"] = sailboat(lin("fffaf0"), lin("ff7a3a"), lin("f4f2ee"))
    M["hut"] = hut(lin("b8895a"), lin("c49a4c"))
    M["lighthouse"] = lighthouse()
    M["shore_rock"] = rock(5, lin("9c9080", ROCK), (1.2, 0.75, 1.0))
    M["islet"] = mountain(31, lin("7a8a5a", ROCK), None, 7, 16, 0.4, 0.75).paint(
        lambda c, n, old: np.where((n[:, 1] > 0.45)[:, None, None] & (c[:, 1] > 0.12)[:, None, None], np.broadcast_to(lin("4f8f3c", ROCK), old.shape), old * np.array([1.35, 1.2, 1.1, 1])))
    M["gulls"] = gulls()
    # --- snow ---
    stone, snow = lin("4c5868", ROCK), lin("f0f5ff")
    M["peak_a"] = mountain(11, stone, snow)
    M["peak_b"] = mountain(12, lin("434d5e", ROCK), snow, 12, 28, 0.55, 1.1, 0.36)
    M["peak_c"] = mountain(13, lin("555c6c", ROCK), snow, 10, 24, 0.35, 1.7, 0.46)
    M["pine_snow_a"] = snowy(pine(1, lin("2c5c48", LEAF), lin("4c3626")), 0.55)
    M["pine_snow_b"] = snowy(pine(2, lin("346650", LEAF), lin("4c3626"), 5, 9, 12.0), 0.50)
    M["snow_rock"] = snowy(rock(7, lin("747c8a", ROCK), (1.2, 0.9, 1.0)), 0.45)
    M["chalet"] = chalet()
    M["ice"] = crystal(lin("9fd8ff", ROCK), 3)
    M["arch_ice"] = arch(4, lin("7fb4dc", ROCK), top=lin("f4f9ff"))
    # --- jungle ---
    M["giant_a"] = giant_tree(1, lin("5a4630", ROCK), lin("2f7a2a", LEAF))
    M["giant_b"] = giant_tree(2, lin("64503a", ROCK), lin("478c2c", LEAF), 38.0)
    M["jungle_palm"] = palm(5, 0.14, lin("6a5438"), lin("3a8a2c", LEAF), 11.0, 11)
    M["fern"] = fern(lin("4aa036", LEAF))
    M["temple"] = temple(lin("7e7a68", ROCK), lin("4d7a30"))
    M["waterfall"] = waterfall(lin("5c6052", ROCK), lin("bfe4ee", FLOW))
    grey = {"stone": lin("8a8c7c", ROCK), "stoneDark": lin("5e6456", ROCK), "*": lin("50762f", LEAF)}
    M["statue"] = kit("statue_head", grey, 9.0)
    M["column"] = kit("statue_columnDamaged", grey, 8.0)
    M["arch_root"] = arch(9, lin("6e6c5a", ROCK), top=lin("4c8a30"))
    # --- canyon ---
    red = [lin(h, ROCK) for h in ("b4532e", "c8683a", "9c4028", "d98a54", "b85c34")]
    M["mesa_a"] = mesa(1, red, [(1.0, 0), (0.86, 0.12), (0.74, 0.28), (0.70, 0.30), (0.67, 0.55), (0.60, 0.57), (0.57, 0.80), (0.54, 0.98), (0.50, 1.0), (0.01, 1.0)])
    M["mesa_b"] = mesa(2, red, [(1.0, 0), (0.62, 0.20), (0.46, 0.34), (0.44, 0.60), (0.34, 0.64), (0.33, 0.96), (0.28, 1.0), (0.01, 1.0)], 18, 0.22)
    M["butte"] = mesa(5, red, [(1.0, 0), (0.60, 0.10), (0.40, 0.22), (0.34, 0.40), (0.36, 0.60), (0.30, 0.80), (0.34, 0.92), (0.24, 1.0), (0.01, 1.0)], 14, 0.12)
    green = {"*": lin("4f8248")}
    M["cactus_a"] = kit("cactus_tall", green, 5.5)
    M["cactus_b"] = kit("cactus_short", green, 3.0)
    M["desert_rock"] = rock(9, lin("b86a40", ROCK), (1.3, 0.8, 1.0))
    M["arch_red"] = arch(5, lin("bc6038", ROCK), thick=3.8)
    M["balloon_a"] = balloon(lin("e8402c"), lin("ffd34a"))
    M["balloon_b"] = balloon(lin("2a7fc8"), lin("f6f2e6"))
    M["scrub"] = kit("plant_bushDetailed", {"*": lin("8a8a48", LEAF)}, 1.2)
    # --- reef ---
    M["coral_a"] = branch_coral(1, lin("ff5a4a", ROCK))
    M["coral_b"] = branch_coral(2, lin("ff9a3c", ROCK))
    M["coral_c"] = tube_coral(3, lin("b45ae0", ROCK))
    M["coral_d"] = fan_coral(lin("ff4a9a", ROCK))
    M["coral_e"] = rock(14, lin("e8b04a", ROCK), (1.1, 0.75, 1.0), 0.12, 2)
    M["kelp"] = kelp(1, lin("5a8a2c", SWIM))
    M["kelp_b"] = kelp(2, lin("2c8a5a", SWIM), 19.0)
    M["fish_a"] = school(1, lin("ffa020"), lin("fff0d0"))
    M["fish_b"] = school(2, lin("30b8ff"), lin("ffe040"), 17, 0.8)
    M["jelly"] = jelly(lin("ff9ae8", LIT) * np.array([0.8, 0.8, 0.8, 1]))
    M["wreck"] = wreck()
    M["sea_rock"] = rock(16, lin("4a6a70", ROCK), (1.0, 1.35, 0.9), 0.4)
    M["arch_coral"] = arch(7, lin("5a7c80", ROCK), top=lin("e8688a"))
    # --- volcano ---
    black, lava = lin("3a3034", ROCK), lin("ff5a10", LIT)
    M["volcano"] = volcano(lin("453a3c", ROCK), lava)
    M["spire_a"] = spire(21, black)
    M["spire_b"] = spire(23, lin("322a30", ROCK))
    M["basalt"] = basalt(1, lin("4a4248", ROCK))
    M["lava_rock"] = rock(17, black, (1.2, 0.8, 1.0))
    M["dead_tree"] = dead_tree(2, lin("241c1a"))
    M["lava_fall"] = waterfall(lin("3a3034", ROCK), lin("ff6a14", LIT), 11.0, 36.0).paint(
        lambda c, n, old: np.where((np.abs(old[..., 3:] - LEAF) < 0.01), np.broadcast_to(lin("2c2428", ROCK), old.shape), old))
    M["arch_lava"] = arch(3, lin("3c3236", ROCK))
    # --- space ---
    M["asteroid_a"] = asteroid(1, lin("8a7c74", ROCK))
    M["asteroid_b"] = asteroid(2, lin("70707e", ROCK))
    M["asteroid_c"] = asteroid(5, lin("94806a", ROCK))
    M["star_crystal"] = crystal(lin("b070ff", LIT), 5)
    M["star_crystal_b"] = crystal(lin("40d8ff", LIT), 6)
    M["station"] = station()
    M["satellite"] = satellite()
    for n in ("palm_a", "palm_b", "jungle_palm", "pine_snow_a", "pine_snow_b"):
        shade(M[n], 1.12, 0.62)
    for n in ("giant_a", "giant_b"):
        shade(M[n], 1.15, 0.45)
    for n in ("coral_a", "coral_b", "coral_c", "coral_d", "coral_e", "kelp", "kelp_b"):
        shade(M[n], 1.1, 0.5)
    return M


def main():
    M = build()
    at, head, P, N, C = 0, {}, [], [], []
    for name, m in M.items():
        p, n, c = m.done()
        head[name] = [at, len(p)]
        at += len(p)
        P.append(p)
        N.append(n)
        C.append(np.clip(c, 0, 1))
        lo, hi = p.min(0), p.max(0)
        print(f"  {name:15s} {len(p) // 3:5d} triangles   {hi[0] - lo[0]:6.1f} x {hi[1] - lo[1]:6.1f} x {hi[2] - lo[2]:6.1f}   from y {lo[1]:.1f}")
    C = np.concatenate(C)
    C[:, :3] = np.sqrt(C[:, :3])      # 8 bits go further that way; the game squares them back in its shader
    raw = np.concatenate(P).astype("<f4").tobytes() + np.concatenate(N).astype("<f4").tobytes() + (C * 255 + 0.5).astype("u1").tobytes()
    js = json.dumps({"raw": len(raw), "n": at, "m": head}).encode()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(b"BRPL" + struct.pack("<I", len(js)) + js + gzip.compress(raw, 9, mtime=0))
    print(f"{len(M)} shapes, {at // 3} triangles, {OUT.stat().st_size / 1024:.0f} KB -> {OUT}")


if __name__ == "__main__":
    main()
