"""Throttle: sculpts the rider and the bikes' plastics (own work, no library models).

    python tools/throttle_models.py            -> games/throttle/models/parts.bin

Two ways to make a part, both smooth:
  solid(...)  a body given as a distance function (balls, capsules, boxes melted into each other), turned into a mesh by
              surface nets: helmet, torso, limbs, boots, gloves, seat
  plate(...)  a curved sheet given by a few rows of control points, with thickness and rounded edges: mudguards, shrouds,
              side panels, the helmet's peak
Every corner carries a SLOT number instead of a colour; throttle_bikes.gd paints the slots (outfit, bike colour).
Space as in throttle_bikes.gd: forward = -z, up = +y, metres. A limb runs along +y from its joint, its front is -z.

File: b"THRP", uint32 length of a JSON header {name: [first corner, corners, first index, indices, scale]}, then all
corners (int16 x y z, int8 nx ny nz, uint8 slot = 10 bytes each), then all indices (uint16, counted inside the part).
"""
import json
import struct
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games/throttle/models/parts.bin"

# slots (the same list as throttle_bikes.gd SLOT_*)
MAIN, SECOND, DARK, METAL, SKIN, LENS, TRIM, LEGS, BOOT, GLOVE, ARMS, SEAT, SHINE = range(13)

PARTS = {}


# ---------- distance functions (P = N x 3) ----------

def v(*a):
    return np.array(a, dtype=float)


def ball(P, c, r):
    return np.linalg.norm(P - v(*c), axis=1) - r


def egg(P, c, r):
    q = (P - v(*c)) / v(*r)
    k = np.linalg.norm(q, axis=1)
    g = np.linalg.norm(q / v(*r), axis=1)
    return k * (k - 1.0) / np.maximum(g, 1e-6)


def cap(P, a, b, ra, rb=None):
    a, b = v(*a), v(*b)
    rb = ra if rb is None else rb
    d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)


def box(P, c, half, r=0.01, rot=None):
    q = P - v(*c)
    if rot is not None:
        q = q @ rot
    q = np.abs(q) - (v(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def rx(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rz(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def carve(a, b, k=0.006):
    """a without b, the edge a little rounded"""
    return -melt(-a, b, k)


def mirror(P):
    return np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], axis=1)


def sharp(V, N, T, A, paint):
    """Cuts the triangles along the line where the paint changes, so a stripe has a clean edge. A = what `paint` looks at
    (one row per corner); every triangle ends up in one slot."""
    S = paint(A).astype(int)
    V, N, A, S = list(V), list(N), list(A), list(S)
    memo, out, done = {}, [], {}

    def edge(i, j):                      # the two corners (one per slot) at the change between i and j
        k = (min(i, j), max(i, j))
        if k not in memo:
            a, b = k
            lo, hi = 0.0, 1.0
            for _ in range(7):
                m = (lo + hi) / 2
                if paint((A[a] + (A[b] - A[a]) * m)[None])[0] == S[a]:
                    lo = m
                else:
                    hi = m
            pair = {}
            for sl in (S[a], S[b]):
                V.append(V[a] + (V[b] - V[a]) * lo)
                N.append(N[a] + (N[b] - N[a]) * lo)
                A.append(A[a] + (A[b] - A[a]) * lo)
                S.append(sl)
                pair[sl] = len(V) - 1
            memo[k] = pair
        return memo[k]

    def as_slot(i, sl):                  # corner i, but painted sl
        if S[i] == sl:
            return i
        if (i, sl) not in done:
            V.append(V[i]); N.append(N[i]); A.append(A[i]); S.append(sl)
            done[(i, sl)] = len(V) - 1
        return done[(i, sl)]
    for t in T:
        a, b, c = (int(x) for x in t)
        if S[a] == S[b] == S[c]:
            out.append((a, b, c))
            continue
        if len({S[a], S[b], S[c]}) == 3:
            out.append((a, as_slot(b, S[a]), as_slot(c, S[a])))
            continue
        while S[b] != S[c]:              # a = the odd one out
            a, b, c = b, c, a
        p, q = edge(a, b), edge(a, c)
        out.append((a, p[S[a]], q[S[a]]))
        out.append((p[S[b]], b, c))
        out.append((p[S[b]], c, q[S[b]]))
    return np.array(V), np.array(N), np.array(S), np.array(out)


# ---------- a solid to a mesh: surface nets ----------

K = 1.42                  # how coarse: every solid's own cell size times this


def solid(fn, lo, hi, cell, slot):
    cell *= K if cell > 0.0095 else 1.0
    lo, hi = v(*lo) - cell * 2, v(*hi) + cell * 2
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), axis=-1).reshape(-1, 3)
    D = fn(G).reshape(n)
    inside = D < 0
    # cells the surface passes through
    c = np.zeros(n - 1, int)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                c += inside[dx:n[0] - 1 + dx, dy:n[1] - 1 + dy, dz:n[2] - 1 + dz]
    live = (c > 0) & (c < 8)
    ids = -np.ones(n - 1, int)
    at = np.argwhere(live)
    ids[live] = np.arange(len(at))
    total = np.zeros((len(at), 3))
    count = np.zeros(len(at))
    corner = np.array([[x, y, z] for x in (0, 1) for y in (0, 1) for z in (0, 1)])
    for i in range(8):
        for j in range(i + 1, 8):
            if np.abs(corner[i] - corner[j]).sum() != 1:
                continue
            a, b = at + corner[i], at + corner[j]
            da, db = D[a[:, 0], a[:, 1], a[:, 2]], D[b[:, 0], b[:, 1], b[:, 2]]
            cut = (da < 0) != (db < 0)
            t = np.where(cut, da / np.where(cut, da - db, 1), 0)
            total += np.where(cut[:, None], a + (b - a) * t[:, None], 0)
            count += cut
    V = lo + total / count[:, None] * cell
    e = cell * 0.35

    def grad(X):
        return np.stack([fn(X + d) - fn(X - d) for d in np.eye(3) * e], axis=1) / (2 * e)

    for _ in range(3):                      # pull the corners onto the surface itself
        g = grad(V)
        V = V - g * (fn(V) / np.maximum((g * g).sum(axis=1), 0.05))[:, None] * 0.8
    g = grad(V)
    N = g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]
    quads = []
    for a in range(3):
        b, c2 = (a + 1) % 3, (a + 2) % 3
        s0 = [slice(None)] * 3
        s1 = [slice(None)] * 3
        s0[a], s1[a] = slice(0, -1), slice(1, None)
        ch = inside[tuple(s0)] != inside[tuple(s1)]
        for p in np.argwhere(ch):
            if p[b] == 0 or p[c2] == 0 or p[b] >= n[b] - 1 or p[c2] >= n[c2] - 1:
                continue
            q = []
            for ob, oc in ((0, 0), (1, 0), (1, 1), (0, 1)):
                k = p.copy()
                k[b] -= ob
                k[c2] -= oc
                q.append(ids[tuple(k)])
            if inside[tuple(p)]:
                q.reverse()
            quads.append(q)
    Q = np.array(quads)
    T = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    if np.isscalar(slot):
        return V, N, np.full(len(V), slot), T
    return sharp(V, N, T, np.concatenate([V, N], axis=1), lambda a: np.asarray(slot(a[:, :3], a[:, 3:])))


# ---------- a curved plate ----------

def _spline(p, u):
    """uniform Catmull-Rom through the points p (n x ...), at u in 0..1"""
    p = np.asarray(p, float)
    n = len(p)
    if n == 2:
        return p[0] + (p[1] - p[0]) * u
    x = u * (n - 1)
    i = min(int(x), n - 2)
    t = x - i
    g = lambda k: p[k] if 0 <= k < n else (2 * p[0] - p[1] if k < 0 else 2 * p[-1] - p[-2])
    a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)


def plate(rows, thick, slot, nu=10, nv=10):
    """rows: list of rows of points; the sheet runs through them all. `slot`: a number or f(u, v) (u along a row)."""
    rows = np.array(rows, float)
    U, W = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)
    P = np.array([[_spline([_spline(r, u) for r in rows], w) for u in U] for w in W])
    du = np.gradient(P, axis=1)
    dv = np.gradient(P, axis=0)
    N = np.cross(du, dv)
    N /= np.maximum(np.linalg.norm(N, axis=2), 1e-9)[..., None]
    sl = np.array([[slot if np.isscalar(slot) else slot(u, w) for u in U] for w in W])
    V, NN, S, T, A = [], [], [], [], []
    m = nu + 1
    for side in (1, -1):
        base = len(V)
        for j in range(nv + 1):
            for i in range(m):
                V.append(P[j, i] + N[j, i] * thick * 0.5 * side)
                NN.append(N[j, i] * side)
                S.append(sl[j, i])
                A.append((U[i], W[j]))
        for j in range(nv):
            for i in range(nu):
                a = base + j * m + i
                q = [a, a + 1, a + m + 1, a + m]
                if side < 0:
                    q.reverse()
                T += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    # the rim, rounded: three rows, the middle one pushed out
    ring = [(0, i) for i in range(m)] + [(j, nu) for j in range(1, nv + 1)] + [(nv, i) for i in range(nu - 1, -1, -1)] + [(j, 0) for j in range(nv - 1, 0, -1)]
    mid = P.reshape(-1, 3).mean(axis=0)
    base = len(V)
    k = len(ring)
    for r, (j, i) in enumerate(ring):
        a, b = ring[r - 1], ring[(r + 1) % k]
        o = np.cross(P[b] - P[a], N[j, i])
        o /= max(np.linalg.norm(o), 1e-9)
        if o @ (P[j, i] - mid) < 0:
            o = -o
        for h, nr in ((0.5, N[j, i] * 0.7 + o * 0.7), (0, o), (-0.5, -N[j, i] * 0.7 + o * 0.7)):
            V.append(P[j, i] + N[j, i] * thick * h + o * (thick * 0.45 if h == 0 else 0))
            NN.append(nr)
            S.append(sl[j, i])
            A.append((U[i], W[j]))
    for r in range(k):
        a, b = base + r * 3, base + ((r + 1) % k) * 3
        for h in range(2):
            T += [[a + h, b + h, b + h + 1], [a + h, b + h + 1, a + h + 1]]
    if not np.isscalar(slot):
        return sharp(np.array(V), np.array(NN), np.array(T), np.array(A), lambda a: np.array([slot(x[0], x[1]) for x in a]))
    return np.array(V), np.array(NN), np.array(S), np.array(T)


def flip(m):
    V, N, S, T = m
    return V * v(-1, 1, 1), N * v(-1, 1, 1), S, T[:, ::-1]


def both(m):
    return join(m, flip(m))


def join(*ms):
    V, N, S, T, at = [], [], [], [], 0
    for a in ms:
        V.append(a[0]); N.append(a[1]); S.append(a[2]); T.append(a[3] + at)
        at += len(a[0])
    return np.concatenate(V), np.concatenate(N), np.concatenate(S), np.concatenate(T)


def tube(pts, r, slot, seg=8, r2=None):
    """a round bar along points"""
    pts = [v(*p) for p in pts]
    V, N, S, T = [], [], [], []
    side = None
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        if side is None:
            side = np.cross(d, v(1, 0, 0) if abs(d[0]) < 0.9 else v(0, 1, 0))
        side = side - d * (side @ d)
        side /= np.linalg.norm(side)
        up = np.cross(d, side)
        rr = r if r2 is None else r + (r2 - r) * i / (len(pts) - 1)
        for k in range(seg):
            a = 2 * np.pi * k / seg
            o = side * np.cos(a) + up * np.sin(a)
            V.append(p + o * rr); N.append(o); S.append(slot)
    for i in range(len(pts) - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            T += [[a, b, b + seg], [a, b + seg, a + seg]]
    return np.array(V), np.array(N), np.array(S), np.array(T)


def thin(m, cell):
    """the same part with fewer triangles: corners in one small cell (and facing alike, in one slot) become one"""
    V, N, S, T = m
    key = np.concatenate([np.floor(V / cell).astype(int), np.round(N * 0.62).astype(int), S[:, None].astype(int)], axis=1)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    n = inv.max() + 1
    c = np.bincount(inv, minlength=n)[:, None]
    P = np.stack([np.bincount(inv, V[:, i], n) for i in range(3)], axis=1) / c
    Q = np.stack([np.bincount(inv, N[:, i], n) for i in range(3)], axis=1)
    Q /= np.maximum(np.linalg.norm(Q, axis=1), 1e-9)[:, None]
    s = np.zeros(n, int)
    s[inv] = S
    t = inv[T]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    t = t[np.unique(np.sort(t, axis=1), axis=0, return_index=True)[1]]
    return P, Q, s, t


def put(name, *ms, rough=0.044):
    m = join(*ms)
    assert len(m[0]) < 65536, name
    PARTS[name] = m
    PARTS[name + "~"] = thin(m, rough)           # "~" = the light version
    print("%-14s %5d triangles, light %5d" % (name, len(m[3]), len(PARTS[name + "~"][3])), flush=True)


# ---------- the rider ----------

def helmet():
    """An off-road helmet: a round shell, a short chin guard swept round the jaw, goggles that fill the opening, one broad
    curved peak. (No long chin, no dark tip or mouth on it, no striped or strongly arched peak: with those it looked like a
    dog's head, from below above all. Look at it from there too.)"""
    def shell(P):
        M = mirror(P)
        d = egg(P, (0, 0.045, 0.018), (0.134, 0.150, 0.162))
        d = melt(d, egg(P, (0, -0.02, 0.05), (0.122, 0.105, 0.125)), 0.04)              # down over the ears
        # the jaw: from below the ears round to the chin, low and short
        g = np.minimum(cap(M, (0.108, -0.052, -0.01), (0.083, -0.076, -0.098), 0.036, 0.034), cap(M, (0.083, -0.076, -0.098), (0.0, -0.078, -0.136), 0.034, 0.038))
        d = melt(d, g, 0.035)
        # the opening for the face, and the neck
        d = carve(d, box(P, (0, 0.021, -0.15), (0.100, 0.049, 0.10), 0.035), 0.012)
        d = carve(d, egg(P, (0, -0.145, 0.0), (0.088, 0.10, 0.10)), 0.012)
        return d

    def paint(V, N):
        s = np.full(len(V), MAIN)
        x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]
        # a broad flash that runs back from the temple, a stripe over the crown
        s[(y > 0.0 + (z + 0.02) * 0.45) & (y < 0.055 + (z + 0.02) * 0.25) & (z > -0.02)] = SECOND
        s[(x < 0.026) & (y > 0.06)] = SECOND
        return s

    top = solid(shell, (-0.15, -0.14, -0.19), (0.15, 0.2, 0.19), 0.0105, paint)

    def face(P):       # what shows of the head inside
        return egg(P, (0, 0.0, 0.0), (0.098, 0.12, 0.118))
    inner = solid(face, (-0.1, -0.12, -0.13), (0.1, 0.12, 0.12), 0.022, DARK)

    def frame(P):
        d = np.abs(egg(P, (0, 0.018, 0.0), (0.114, 0.13, 0.146))) - 0.011
        m = box(P, (0, 0.021, -0.13), (0.098, 0.049, 0.08), 0.03)
        return np.maximum(d, m)
    rim = solid(frame, (-0.11, -0.04, -0.17), (0.11, 0.08, -0.03), 0.0105, DARK)

    def lens(P):
        d = np.abs(egg(P, (0, 0.020, 0.0), (0.121, 0.13, 0.153))) - 0.008
        m = box(P, (0, 0.022, -0.13), (0.087, 0.038, 0.08), 0.026)
        return np.maximum(d, m)
    glass = solid(lens, (-0.1, -0.03, -0.17), (0.1, 0.07, -0.05), 0.0095, LENS)
    # the strap round the back
    band = []
    for s in (-1, 1):
        rows = []
        for h in (-0.016, 0.016):
            rows.append([(s * 0.108, 0.018 + h, -0.075), (s * 0.139, 0.022 + h, -0.015), (s * 0.135, 0.028 + h, 0.06), (s * 0.095, 0.034 + h, 0.138), (0, 0.038 + h, 0.183)])
        band.append(plate(rows, 0.007, TRIM, 14, 2))
    # the peak: a short, broad, nearly flat brim of one colour that points forward, not up
    rows = [[(-0.106, 0.104, -0.078), (-0.066, 0.148, -0.082), (0, 0.163, -0.080), (0.066, 0.148, -0.082), (0.106, 0.104, -0.078)],
            [(-0.110, 0.112, -0.135), (-0.064, 0.146, -0.150), (0, 0.157, -0.152), (0.064, 0.146, -0.150), (0.110, 0.112, -0.135)],
            [(-0.088, 0.120, -0.180), (-0.050, 0.142, -0.202), (0, 0.149, -0.208), (0.050, 0.142, -0.202), (0.088, 0.120, -0.180)]]
    peak = plate(rows, 0.010, MAIN, 20, 8)
    # slits in the jaw
    vents = [tube([(s * 0.062, -0.078 + k * 0.016, -0.131 + k * 0.001), (s * 0.090, -0.070 + k * 0.016, -0.092)], 0.0045, DARK, 5) for s in (-1, 1) for k in range(2)]
    put("helmet", top, inner, rim, glass, *band, peak, *vents)


def torso():
    """Hips at the origin, shoulders at y = 0.455. Jersey, trousers' top, a body armour with a high collar."""
    def body(P):
        M = mirror(P)
        d = egg(P, (0, 0.04, 0.005), (0.158, 0.115, 0.122))
        d = melt(d, egg(P, (0, 0.17, 0.0), (0.140, 0.15, 0.108)), 0.05)
        d = melt(d, egg(P, (0, 0.33, 0.005), (0.176, 0.165, 0.122)), 0.05)
        d = melt(d, cap(M, (0.0, 0.445, 0.012), (0.185, 0.448, 0.008), 0.082, 0.072), 0.05)
        d = melt(d, cap(P, (0, 0.48, 0.0), (0, 0.60, -0.02), 0.062, 0.055), 0.03)
        # the back, where the shoulder blades are, and folds at the waist
        d = melt(d, egg(M, (0.075, 0.38, 0.075), (0.07, 0.09, 0.05)), 0.04)
        d = d + 0.0035 * np.sin(P[:, 1] * 95 + 6 * P[:, 0] + 9 * P[:, 2]) * np.exp(-((P[:, 1] - 0.15) / 0.06) ** 2)
        return d

    def paint(V, N):
        s = np.full(len(V), MAIN)
        s[V[:, 1] < 0.088] = LEGS
        s[(V[:, 1] >= 0.088) & (V[:, 1] < 0.115)] = TRIM
        x = np.abs(V[:, 0])
        s[(x > 0.105 + (V[:, 1] - 0.12) * 0.13) & (V[:, 1] > 0.115) & (V[:, 1] < 0.40)] = ARMS
        s[V[:, 1] > 0.535] = DARK
        return s
    trunk = solid(body, (-0.27, -0.09, -0.15), (0.27, 0.64, 0.16), 0.016, paint)

    def armour(P):
        """a shell over chest and back, open at the sides, with shoulder cups"""
        M = mirror(P)
        d = np.maximum(body(P) - 0.016, 0.06 - np.abs(P[:, 2]) - 0.45 * np.clip(P[:, 1] - 0.36, 0, 0.2))
        keep = np.minimum(box(P, (0, 0.375, -0.12), (0.125, 0.125, 0.12), 0.05), box(P, (0, 0.375, 0.13), (0.135, 0.150, 0.13), 0.05))
        keep = melt(keep, cap(M, (0.10, 0.50, 0.0), (0.15, 0.50, 0.0), 0.062), 0.03)
        return np.maximum(d, keep)

    def ap(V, N):
        s = np.full(len(V), SECOND)
        x = np.abs(V[:, 0])
        s[(V[:, 2] < 0) & (V[:, 1] > 0.33) & (V[:, 1] < 0.352)] = DARK
        s[(V[:, 2] < 0) & (x < 0.03) & (V[:, 1] < 0.33)] = TRIM
        return s
    guard = solid(armour, (-0.24, 0.2, -0.2), (0.24, 0.6, 0.2), 0.0125, ap)

    def collar(P):
        q = P - v(0, 0.535, -0.004)
        q = q @ rx(0.18)
        r = np.sqrt((q[:, 0] / 1.12) ** 2 + q[:, 2] ** 2)
        return np.sqrt((r - 0.092) ** 2 + (q[:, 1] * 0.75) ** 2) - 0.021
    ring = solid(collar, (-0.15, 0.48, -0.14), (0.15, 0.6, 0.14), 0.013, DARK)
    put("torso", trunk, guard, ring)


def limbs():
    # ---- the upper arm (0.31): a loose sleeve, a cup over the shoulder
    def arm0(P):
        d = cap(P, (0, 0.0, 0), (0, 0.31, 0), 0.070, 0.050)
        d = melt(d, egg(P, (0, 0.05, 0.0), (0.080, 0.095, 0.080)), 0.03)
        return d + 0.0028 * np.sin(P[:, 1] * 80 + 14 * P[:, 0] + 8 * P[:, 2]) * np.clip((P[:, 1] - 0.10) / 0.1, 0, 1)

    def p0(V, N):
        s = np.full(len(V), ARMS)
        s[(V[:, 1] > 0.155) & (V[:, 1] < 0.195)] = TRIM
        return s
    put("arm0", solid(arm0, (-0.09, -0.08, -0.09), (0.09, 0.37, 0.09), 0.0145, p0))

    # ---- forearm (0.30), elbow guard, cuff and a fist round the grip (the grip runs along x)
    def arm1(P):
        d = cap(P, (0, 0, 0), (0, 0.26, 0), 0.053, 0.035)
        d = melt(d, egg(P, (0, 0.07, 0.004), (0.052, 0.09, 0.055)), 0.03)
        return d + 0.002 * np.sin(P[:, 1] * 90 + 12 * P[:, 0])
    sleeve = solid(arm1, (-0.06, -0.06, -0.06), (0.06, 0.27, 0.07), 0.0135, lambda V, N: np.where(V[:, 1] > 0.225, GLOVE, ARMS))

    def elbow(P):
        return np.maximum(arm1(P) - 0.013, egg(P, (0, 0.015, 0.05), (0.052, 0.085, 0.05)))
    pad = solid(elbow, (-0.07, -0.08, 0.0), (0.07, 0.12, 0.09), 0.012, SECOND)

    def fist(P):
        d = box(P, (0, 0.295, 0.004), (0.043, 0.030, 0.036), 0.02)
        for k in range(4):                 # four fingers bent over the grip
            x = -0.033 + k * 0.022
            d = melt(d, cap(P, (x, 0.300, -0.026), (x, 0.328, -0.012), 0.0118), 0.006)
            d = melt(d, cap(P, (x, 0.328, -0.012), (x, 0.322, 0.020), 0.0112), 0.006)
        d = melt(d, cap(P, (0.0, 0.245, 0.0), (0, 0.285, 0.0), 0.034, 0.033), 0.012)
        return d

    def pf(V, N):
        s = np.full(len(V), GLOVE)
        s[(V[:, 1] < 0.262) & (V[:, 1] > 0.245)] = DARK
        s[(V[:, 1] > 0.29) & (V[:, 2] < -0.028)] = SECOND
        return s
    put("arm1", sleeve, pad, solid(fist, (-0.05, 0.2, -0.05), (0.05, 0.35, 0.05), 0.0088, pf))

    # ---- thigh (0.44)
    def leg0(P):
        d = cap(P, (0, 0, 0), (0, 0.44, 0), 0.098, 0.066)
        d = melt(d, egg(P, (0, 0.13, -0.012), (0.096, 0.17, 0.098)), 0.04)
        return d + 0.0035 * np.sin(P[:, 1] * 60 + 10 * P[:, 0] + 7 * P[:, 2]) * np.clip((P[:, 1] - 0.2) / 0.1, 0, 1)

    def pl(V, N):
        s = np.full(len(V), LEGS)
        a = np.arctan2(V[:, 0], -V[:, 2])
        s[(np.abs(a) < 0.62 - V[:, 1] * 0.8) & (V[:, 1] > 0.06) & (V[:, 1] < 0.36)] = TRIM
        return s
    put("leg0", solid(leg0, (-0.12, -0.11, -0.12), (0.12, 0.51, 0.11), 0.019, pl))

    # ---- the shin (0.45): knee cup, tall boot with buckles, a square toe, a thick sole
    def leg1(P):
        return cap(P, (0, 0, 0), (0, 0.24, 0), 0.068, 0.056)
    shin = solid(leg1, (-0.08, -0.08, -0.08), (0.08, 0.3, 0.08), 0.017, LEGS)

    def knee(P):
        d = leg1(P) - 0.020
        return np.maximum(d, box(P, (0, 0.03, -0.08), (0.056, 0.095, 0.062), 0.03))
    cup = solid(knee, (-0.09, -0.09, -0.11), (0.09, 0.14, 0.0), 0.0135, SECOND)

    # the boot is two pieces: the shaft stays on the shin, the foot turns at the ankle (ANKLE in throttle_bikes.gd), so the
    # toes can point where the pose needs them (owner 2026-12-27: "his feet are backwards")
    AY = 0.40

    def boot(P):
        d = cap(P, (0, 0.155, 0.008), (0, 0.40, 0.012), 0.072, 0.054)
        d = melt(d, box(P, (0, 0.27, -0.028), (0.044, 0.115, 0.040), 0.02), 0.02)                    # shin plate
        return np.maximum(d, P[:, 1] - 0.456)

    def pb(V, N):
        s = np.full(len(V), BOOT)
        s[(V[:, 1] > 0.17) & (V[:, 1] < 0.385) & (V[:, 2] < -0.045)] = TRIM
        s[V[:, 1] < 0.108] = DARK
        return s
    shoe = solid(boot, (-0.09, 0.07, -0.09), (0.09, 0.46, 0.1), 0.0125, pb)
    buckles = []
    for k in range(3):
        y = 0.19 + k * 0.068
        for s in (-1, 1):
            buckles.append(solid(lambda P, y=y, s=s: box(P, (s * 0.064, y, -0.012), (0.010, 0.012, 0.036), 0.005), (s * 0.064 - 0.012, y - 0.014, -0.05), (s * 0.064 + 0.012, y + 0.014, 0.03), 0.0095, METAL))
    put("leg1", shin, cup, shoe, *buckles)

    # ---- the foot, from the ankle (origin): heel, a long square toe with a dark cap, a thick sole with a heel block
    def foot(P):
        d = egg(P, (0, 0.012, 0.012), (0.058, 0.050, 0.060))                                         # ankle and heel
        d = melt(d, box(P, (0, 0.425 - AY, -0.085), (0.050, 0.040, 0.145), 0.03), 0.035)
        d = melt(d, egg(P, (0, 0.415 - AY, -0.20), (0.050, 0.040, 0.056)), 0.012)
        return np.maximum(d, P[:, 1] - (0.456 - AY))

    def pf2(V, N):
        s = np.full(len(V), BOOT)
        s[(V[:, 2] < -0.19) & (V[:, 1] > 0.0)] = DARK
        return s
    toe = solid(foot, (-0.08, -0.06, -0.27), (0.08, 0.06, 0.09), 0.0125, pf2)
    sole = solid(lambda P: box(P, (0, 0.462 - AY, -0.09), (0.053, 0.014, 0.165), 0.008), (-0.06, 0.04, -0.27), (0.06, 0.08, 0.09), 0.0135, DARK)
    heel = solid(lambda P: box(P, (0, 0.480 - AY, 0.035), (0.050, 0.014, 0.040), 0.006), (-0.06, 0.06, -0.01), (0.06, 0.10, 0.08), 0.0135, DARK)
    put("foot", toe, sole, heel)


# ---------- the bike's plastics ----------

def plastics_a():
    # ---- front mudguard, origin at the front axle: a long beak, arched across, one crease along it
    def gull(z, y, w, drop):
        return [(-w, y - drop, z), (-w * 0.55, y - drop * 0.2, z), (0, y, z), (w * 0.55, y - drop * 0.2, z), (w, y - drop, z)]
    rows = [gull(0.33, 0.360, 0.062, 0.020), gull(0.16, 0.455, 0.080, 0.028), gull(-0.04, 0.492, 0.090, 0.034), gull(-0.24, 0.482, 0.080, 0.030), gull(-0.45, 0.440, 0.040, 0.012)]
    put("fender_f", plate(rows, 0.011, lambda u, w: SECOND if abs(u - 0.5) < 0.12 and w > 0.35 else MAIN, 14, 22))

    # ---- fork guards (origin at the front axle)
    g = plate([[(0.150, 0.355, 0.120), (0.158, 0.350, 0.172), (0.146, 0.335, 0.215)], [(0.146, 0.180, 0.035), (0.156, 0.175, 0.085), (0.142, 0.165, 0.128)],
               [(0.136, 0.010, -0.045), (0.146, 0.005, 0.0), (0.134, 0.0, 0.040)]], 0.009, lambda u, w: MAIN if w < 0.3 else SECOND, 6, 12)
    put("guards", both(g))

    # ---- tank and shrouds in one sweep (body space)
    def tank(P):
        d = box(P, (0, 1.015, -0.17), (0.098, 0.082, 0.215), 0.06, rx(-0.10))
        d = melt(d, egg(P, (0, 1.05, -0.24), (0.098, 0.075, 0.13)), 0.04)
        return melt(d, egg(P, (0, 0.99, 0.02), (0.080, 0.075, 0.12)), 0.04)
    body = solid(tank, (-0.13, 0.86, -0.42), (0.13, 1.16, 0.16), 0.0165, MAIN)
    wing = plate([[(0.090, 1.072, 0.055), (0.150, 1.085, -0.12), (0.186, 1.080, -0.28), (0.192, 1.050, -0.445)],
                  [(0.112, 0.985, 0.060), (0.182, 0.990, -0.12), (0.222, 0.985, -0.30), (0.224, 0.960, -0.500)],
                  [(0.122, 0.890, 0.040), (0.186, 0.885, -0.12), (0.222, 0.870, -0.28), (0.216, 0.840, -0.435)],
                  [(0.126, 0.800, 0.000), (0.170, 0.770, -0.11), (0.190, 0.735, -0.22), (0.182, 0.700, -0.320)]], 0.014,
                 lambda u, w: SECOND if (0.52 + 0.22 * u < w < 0.74 + 0.18 * u) else (TRIM if w >= 0.74 + 0.18 * u else MAIN), 18, 18)
    put("shrouds", body, both(wing))

    # ---- side panels and the tail
    side = plate([[(0.112, 1.045, 0.13), (0.128, 1.040, 0.36), (0.136, 1.055, 0.60), (0.112, 1.090, 0.84)],
                  [(0.140, 0.930, 0.15), (0.166, 0.915, 0.34), (0.168, 0.930, 0.56), (0.140, 1.000, 0.76)],
                  [(0.146, 0.780, 0.20), (0.166, 0.745, 0.33), (0.166, 0.780, 0.50), (0.146, 0.880, 0.64)]], 0.013,
                 lambda u, w: MAIN if w < 0.18 or u > 0.84 else SHINE, 16, 14)
    put("panels", both(side))
    rows = [gull(0.56, 1.075, 0.100, 0.030), gull(0.74, 1.100, 0.108, 0.034), gull(0.93, 1.140, 0.098, 0.030), gull(1.16, 1.190, 0.058, 0.014)]
    put("fender_r", plate(rows, 0.012, lambda u, w: SECOND if abs(u - 0.5) < 0.14 and w > 0.3 else MAIN, 14, 16))

    # ---- the seat: long, flat, with a grippy top
    def seat(P):
        z = P[:, 2]
        top = 1.112 + 0.028 * np.clip((z - 0.25) / 0.5, 0, 1) ** 2 + 0.030 * np.clip((0.12 - z) / 0.25, 0, 1)
        d = box(P, (0, 1.065, 0.31), (0.088, 0.062, 0.42), 0.035)
        d = np.maximum(d, P[:, 1] - top)
        return d + 0.0016 * np.sin(z * 210) * np.clip((P[:, 1] - 1.09) / 0.02, 0, 1)
    put("seat", solid(seat, (-0.1, 0.99, -0.12), (0.1, 1.17, 0.75), 0.0165, lambda V, N: np.where(np.abs(V[:, 0]) > 0.078, TRIM, SEAT)))

def plastics_b():
    # ---- the number plate, origin at HEAD
    n = plate([[(-0.075, 0.170, -0.120), (0, 0.178, -0.150), (0.075, 0.170, -0.120)], [(-0.125, 0.080, -0.100), (0, 0.085, -0.146), (0.125, 0.080, -0.100)],
               [(-0.110, -0.060, -0.088), (0, -0.060, -0.132), (0.110, -0.060, -0.088)], [(-0.060, -0.155, -0.090), (0, -0.165, -0.118), (0.060, -0.155, -0.090)]], 0.010,
              lambda u, w: MAIN if w < 0.10 or w > 0.93 else SHINE, 12, 14)
    put("nplate", n)
    # ---- hand guards, origin at HEAD
    h = plate([[(0.235, 0.275, -0.050), (0.335, 0.290, -0.075), (0.450, 0.275, -0.010)], [(0.235, 0.215, -0.072), (0.335, 0.215, -0.100), (0.462, 0.215, -0.020)],
               [(0.250, 0.155, -0.055), (0.335, 0.145, -0.078), (0.440, 0.160, -0.010)]], 0.009, lambda u, w: SECOND if 0.36 < w < 0.64 else MAIN, 10, 8)
    put("handguards", both(h))

    # ---- the engine: cases melted together, a cylinder, covers
    def cases(P):
        d = box(P, (0, 0.50, 0.02), (0.112, 0.115, 0.185), 0.05)
        d = melt(d, cap(P, (-0.118, 0.485, 0.10), (0.118, 0.485, 0.10), 0.115), 0.02)
        d = melt(d, cap(P, (-0.128, 0.495, -0.095), (0.128, 0.495, -0.095), 0.082), 0.02)
        return melt(d, box(P, (0, 0.615, -0.06), (0.078, 0.06, 0.085), 0.02), 0.03)

    def pc(V, N):
        s = np.full(len(V), METAL)
        r = np.hypot(V[:, 1] - 0.485, V[:, 2] - 0.10)
        r2 = np.hypot(V[:, 1] - 0.495, V[:, 2] + 0.095)
        s[(np.abs(V[:, 0]) > 0.115) & (r < 0.088)] = SHINE
        s[(np.abs(V[:, 0]) > 0.125) & (r2 < 0.055)] = SHINE
        return s
    block = solid(cases, (-0.15, 0.36, -0.2), (0.15, 0.7, 0.23), 0.019, pc)
    fins = []
    for k in range(6):
        c = (0, 0.665 + k * 0.032, -0.085 - k * 0.0065)
        fins.append(solid(lambda P, c=c: box(P, c, (0.098, 0.0078, 0.108), 0.006, rx(-0.2)), (-0.1, c[1] - 0.03, c[2] - 0.11), (0.1, c[1] + 0.03, c[2] + 0.11), 0.0155, METAL))
    head = solid(lambda P: box(P, (0, 0.868, -0.128), (0.082, 0.030, 0.092), 0.018, rx(-0.2)), (-0.09, 0.81, -0.23), (0.09, 0.92, -0.03), 0.016, METAL)
    put("engine", block, *fins, head)
    # ---- the exhaust: header round the front, the can along the side
    pts = [(0.03, 0.80, -0.20), (0.07, 0.755, -0.275), (0.12, 0.665, -0.315), (0.150, 0.565, -0.300), (0.162, 0.515, -0.225), (0.166, 0.520, -0.13), (0.168, 0.575, -0.02), (0.168, 0.665, 0.10), (0.170, 0.750, 0.20), (0.172, 0.800, 0.28)]
    P = [_spline(np.array(pts), u) for u in np.linspace(0, 1, 26)]
    can = solid(lambda Q: np.maximum(cap(Q, (0.182, 0.815, 0.27), (0.190, 0.955, 0.80), 0.055), -cap(Q, (0.190, 0.957, 0.80), (0.192, 0.985, 0.90), 0.028)), (0.12, 0.74, 0.2), (0.26, 1.02, 0.87), 0.0165,
                lambda V, N: np.where((V[:, 2] > 0.76) | (V[:, 2] < 0.285), DARK, METAL))
    put("exhaust", tube(P, 0.026, SHINE, 9), can)


def _run(name):
    globals()[name]()
    return PARTS


def main():
    with ProcessPoolExecutor(3) as pool:
        for got in pool.map(_run, ["torso", "helmet", "limbs", "plastics_a", "plastics_b"]):
            PARTS.update(got)
    head, vb, ib, vc, ic = {}, b"", b"", 0, 0
    for name, (V, N, S, T) in PARTS.items():
        scale = float(np.abs(V).max()) / 32000.0
        rec = np.zeros(len(V), dtype=[("p", "<i2", 3), ("n", "i1", 3), ("s", "u1")])
        rec["p"] = np.round(V / scale)
        N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
        rec["n"] = np.round(N * 127)
        rec["s"] = S
        # Godot's front faces run clockwise
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        fl = (np.cross(b - a, c - a) * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(axis=1) > 0
        T = np.where(fl[:, None], T[:, ::-1], T)
        head[name] = [vc, len(V), ic, T.size, scale]
        vb += rec.tobytes()
        ib += T.astype("<u2").tobytes()
        vc += len(V)
        ic += T.size
    j = json.dumps(head).encode()
    OUT.write_bytes(b"THRP" + struct.pack("<I", len(j)) + j + vb + ib)
    print("total", vc, "corners", ic // 3, "triangles", OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
