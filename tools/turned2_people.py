"""Turned (3D, id turned2): dresses Quaternius' Universal Base Characters (CC0) in clothes of 1900.

    python tools/turned2_people.py [person ...] [--lib D:/dev/3d] [--preview out.jpg]

Clothes are cut from the body mesh itself (chosen faces, smoothed, pushed outwards), so they bend with the
body; skirts, coat tails, aprons, collars, hats and the heroine's long hair are lofted in code and skinned
to the same 65 bones. Each person becomes games/turned2/people/<id>.glb (geometry only, four surfaces:
skin, eyes, hair, cloth) and <id>.webp (the painted outfit: colour, bump in alpha). Materials are made by
turned2_person.gd. Units: metres, y up, the person faces +z, rest pose = T.

Vertex data of the cloth: UV = the painted sheet, UV2 = metres (for the fabric's own weave),
COLOR = r sway (0 held .. 1 the loose hem), g metal, b roughness, a = unused (1).
"""
import argparse
import json
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "games", "turned2", "people")
CT = {5120: "i1", 5121: "u1", 5122: "i2", 5123: "u2", 5125: "u4", 5126: "f4"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
SHEET = 1.6            # metres across the painted sheet
R_TORSO, R_ARM, R_LEG = 0.148, 0.056, 0.08
SWATCHES = 24


# ------------------------------------------------------------------ reading

class Gltf:
    def __init__(self, path):
        self.j = json.load(open(path))
        self.b = [open(os.path.join(os.path.dirname(path), x["uri"]), "rb").read() for x in self.j["buffers"]]

    def acc(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        n = NC[a["type"]]
        d = np.frombuffer(self.b[v["buffer"]], CT[a["componentType"]], a["count"] * n,
                          v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return d.reshape(-1, n) if n > 1 else d

    def parts(self):
        out = []
        for m in self.j["meshes"]:
            for p in m["primitives"]:
                at = p["attributes"]
                w = self.acc(at["WEIGHTS_0"]).astype("f8")
                if w.max() > 1.5:
                    w = w / (255.0 if w.max() < 300 else 65535.0)
                out.append({"name": m["name"], "mat": self.j["materials"][p["material"]]["name"],
                            "p": self.acc(at["POSITION"]).astype("f8"), "n": self.acc(at["NORMAL"]).astype("f8"),
                            "uv": self.acc(at["TEXCOORD_0"]).astype("f8"), "j": self.acc(at["JOINTS_0"]).astype("i4"),
                            "w": w, "f": self.acc(p["indices"]).astype("i4").reshape(-1, 3)})
        return out


def dense(j, w, nb):
    d = np.zeros((len(j), nb))
    for k in range(4):
        np.add.at(d, (np.arange(len(j)), j[:, k]), w[:, k])
    return d / np.maximum(d.sum(1, keepdims=True), 1e-9)


def sparse(d):
    j = np.argsort(-d, axis=1)[:, :4]
    w = np.take_along_axis(d, j, 1)
    w = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
    return j, w


def normals(p, f):
    n = np.zeros_like(p)
    a = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], a)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, "f8") - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ the body

class Body:
    """The welded base body: positions, faces, dense weights, and a smoothed copy without muscles."""

    def __init__(self, lib, sex, child=False):
        self.child = child
        d = lib + "/quaternius/universalbasecharacters/Base Characters/Godot - UE/"
        self.sex = sex
        self.g = Gltf(d + "Superhero_%s_FullBody.gltf" % sex)
        sk = self.g.j["skins"][0]
        self.bones = [self.g.j["nodes"][i]["name"] for i in sk["joints"]]
        self.bi = {n: i for i, n in enumerate(self.bones)}
        self.nb = len(self.bones)
        ib = self.g.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4)
        self.rest = {n: np.linalg.inv(ib[i].T)[:3, 3] for i, n in enumerate(self.bones)}
        self.parts = self.g.parts()
        self.turn = {n: np.linalg.inv(ib[i].T)[:3, :3] for i, n in enumerate(self.bones)}
        if sex == "Male":
            if child:
                self.IN = 0.052
            self.slim()
        if child:
            for part in self.parts:
                part["p"] = self.big_head(part["p"], dense(part["j"], part["w"], self.nb)[:, self.bi["Head"]])
        self.skin = max(self.parts, key=lambda x: len(x["p"]))
        s = self.skin
        key = np.round(s["p"], 4)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        inv = inv.reshape(-1)
        self.p = s["p"][first]
        self.w = dense(s["j"], s["w"], self.nb)[first]
        f = inv[s["f"]]
        self.f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
        self.weld = inv
        self.n = normals(self.p, self.f)
        e = np.concatenate([self.f[:, [0, 1]], self.f[:, [1, 2]], self.f[:, [2, 0]]])
        self.e = np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)
        g = lambda *names: self.w[:, [self.bi[n] for n in self.bones if any(n.startswith(x) for x in names)]].sum(1)
        self.arm = g("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")
        self.head = g("Head")
        self.neck = g("neck")
        self.leg = g("thigh", "calf", "foot", "ball")
        self.sm = self.smooth(14)

    # The library's man is a superhero: shoulders 42 cm apart, arms as thick as a leg. Vellmoor is full of clerks and
    # carters, so he is brought down to a man's measures: the shoulder joints 3.4 cm further in, arms, chest, neck and
    # thighs thinner. Skeleton and skin move together, so every clip still fits.
    IN = 0.034
    MAN = [(0.93, 1.0, 1.0), (1.05, 1.0, 0.97), (1.15, 0.97, 0.97), (1.25, 0.92, 0.94), (1.35, 0.86, 0.90), (1.43, 0.83, 0.88), (1.50, 0.84, 0.88), (1.56, 0.88, 0.90), (1.62, 1.0, 1.0)]

    def slim(self):
        ys, kx, kz = (np.array([m[i] for m in self.MAN]) for i in range(3))
        up, lo, ha = (self.rest[n + "_l"] for n in ("upperarm", "lowerarm", "hand"))
        th, ca, fo = (self.rest[n + "_l"] for n in ("thigh", "calf", "foot"))

        def shape(p, w):
            is_arm = w[:, [i for i, n in enumerate(self.bones) if n.startswith(("upperarm", "lowerarm"))]].sum(1)
            is_hand = w[:, [i for i, n in enumerate(self.bones) if n.startswith(("hand", "index", "middle", "ring", "pinky", "thumb"))]].sum(1)
            is_leg = w[:, [i for i, n in enumerate(self.bones) if n.startswith(("thigh", "calf"))]].sum(1)
            is_head = w[:, self.bi["Head"]]
            q, x = p.copy(), np.abs(p[:, 0])
            # the trunk: narrower and flatter about its own middle
            mid = -0.018
            tx = p.copy()
            tx[:, 0] *= np.interp(p[:, 1], ys, kx)
            tx[:, 2] = mid + (p[:, 2] - mid) * np.interp(p[:, 1], ys, kz)
            tx[:, 1] -= 0.014 * smoothstep(0.05, 0.10, x) * smoothstep(1.44, 1.52, p[:, 1])       # the bull neck
            tx = p + (tx - p) * (1 - is_head)[:, None]
            # the arms: thinner about the bone, and nearer
            ay = np.interp(x, [up[0], lo[0], ha[0]], [up[1], lo[1], ha[1]])
            az = np.interp(x, [up[0], lo[0], ha[0]], [up[2], lo[2], ha[2]])
            r = np.interp(x, [up[0] - 0.03, up[0] + 0.06, lo[0], lo[0] + 0.07, ha[0] - 0.03, ha[0] + 0.02], [0.82, 0.76, 0.78, 0.76, 0.86, 0.93])
            ar = np.stack([p[:, 0] - np.sign(p[:, 0]) * self.IN, ay + (p[:, 1] - ay) * r, az + (p[:, 2] - az) * r], 1)
            k = np.clip(is_arm + is_hand, 0, 1)[:, None]
            q = tx * (1 - k) + ar * k
            # the thighs
            lx = np.sign(p[:, 0]) * th[0]
            lz = np.interp(p[:, 1], [fo[1], ca[1], th[1]], [fo[2], ca[2], th[2]])
            t = np.interp(p[:, 1], [0.12, 0.35, 0.55, 0.75, 0.90, 0.97], [1.0, 0.92, 0.92, 0.90, 0.95, 1.0])[:, None]
            leg = np.stack([lx + (q[:, 0] - lx) * t[:, 0], q[:, 1], lz + (q[:, 2] - lz) * t[:, 0]], 1)
            return q + (leg - q) * np.clip(is_leg, 0, 1)[:, None]

        for part in self.parts:
            part["p"] = shape(part["p"], dense(part["j"], part["w"], self.nb))
            if len(part["p"]) > 3000:
                part["n"] = part["n"] / np.maximum(np.linalg.norm(part["n"], axis=1, keepdims=True), 1e-9)
        for n in self.bones:
            if n.endswith(("_l", "_r")) and n.split("_")[0] in ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"):
                self.rest[n] = self.rest[n] - np.array([self.IN if n.endswith("_l") else -self.IN, 0, 0])

    def big_head(self, p, w):
        """A child's head is large for its body (the whole figure is made smaller in turned2_person.gd TALL)."""
        h = self.rest["Head"]
        k = np.asarray(w)[:, None]
        thin = p * np.array([0.93, 1.0, 0.93])                    # ... and the body under it slight
        return thin * (1 - k) + (h + (p - h) * 1.20) * k

    def skeleton(self):
        """The bones' own offsets and the skin's matrices as they are now (slim() moves joints): name -> translation, (n, 16)."""
        src = self.g.j
        joints = src["skins"][0]["joints"]
        up = {}
        for n in joints:
            for c in src["nodes"][n].get("children", []):
                up[c] = n
        at, ibm = {}, []
        for i, n in enumerate(joints):
            name = src["nodes"][n]["name"]
            if n in up and up[n] in joints:
                pn = src["nodes"][up[n]]["name"]
                at[name] = (np.linalg.inv(self.turn[pn]) @ (self.rest[name] - self.rest[pn])).tolist()
            else:
                at[name] = src["nodes"][n].get("translation", [0, 0, 0])
            m = np.eye(4)
            m[:3, :3], m[:3, 3] = self.turn[name], self.rest[name]
            ibm.append(np.linalg.inv(m).T.reshape(16))
        return at, np.array(ibm)

    def smooth(self, it):
        p = self.p.copy()
        cnt = np.bincount(self.e[:, 0], minlength=len(p))[:, None]
        for k in range(it):
            for lam in (0.55, -0.40):          # Taubin: takes the muscles off without shrinking her
                s = np.zeros_like(p)
                np.add.at(s, self.e[:, 0], p[self.e[:, 1]])
                p = p + lam * (s / np.maximum(cnt, 1) - p)
        return p

    def hull(self, y, sel, axis=1, n=72, band=0.018, centre=None):
        """Radius of the convex hull of the body's slice at height y, per angle (0 = front, +x = +90)."""
        q = self.sm[sel & (np.abs(self.sm[:, axis] - y) < band)]
        if len(q) < 4:
            return None, None
        a, b = (0, 2) if axis == 1 else (1, 2)
        c = np.array([0.0, (q[:, b].max() + q[:, b].min()) / 2]) if centre is None else np.asarray(centre)
        v = np.stack([q[:, a] - c[0], q[:, b] - c[1]], 1)
        t = np.linspace(0, 2 * math.pi, n, endpoint=False)
        d = np.stack([np.sin(t), np.cos(t)], 1)
        h = (v @ d.T).max(0)
        cs = np.cos(t[:, None] - t[None, :])
        r = np.where(cs > 0.05, h[None, :] / np.maximum(cs, 0.05), 9.0).min(1)
        return r, c


# ------------------------------------------------------------------ pieces of cloth

class Piece:
    def __init__(self):
        self.p, self.uv, self.uv2, self.c, self.w, self.f = [], [], [], [], [], []
        self.n = 0

    def add(self, p, uv, uv2, c, w, f):
        self.p.append(np.asarray(p, "f8"))
        self.uv.append(np.asarray(uv, "f8"))
        self.uv2.append(np.asarray(uv2, "f8"))
        c = np.asarray(c, "f8")
        self.c.append(np.broadcast_to(c, (len(p), 4)).copy())
        self.w.append(np.asarray(w, "f8"))
        self.f.append(np.asarray(f, "i4") + self.n)
        self.n += len(p)


def chart(kind, u, v):
    """Sheet place (0..1) of a point: u, v in metres inside the chart."""
    ox, oy = {"torso": (0.5, 0.0), "arm": (1.02, 0.175), "leg": (0.0, 1.01), "chest": (1.17, 0.37)}[kind]
    if kind == "torso":        # u from the front centre, v down from y 1.56
        return np.stack([(ox + u) / SHEET, (oy + v) / SHEET], 1)
    if kind == "chest":
        return np.stack([(ox + np.clip(u, -0.145, 0.145)) / SHEET, (oy + np.clip(v, 0.005, 0.365)) / SHEET], 1)
    return np.stack([(ox + v) / SHEET, (oy + u) / SHEET], 1)     # sleeves and legs lie on their side


def swatch(i, n):
    x = 1.34 + (i % 4) * 0.06 + 0.03
    y = 0.37 + (i // 4) * 0.06 + 0.03
    return np.tile(np.array([x / SHEET, y / SHEET]), (n, 1))


def inner(b, faces):
    """The faces of a piece that lie wholly under it (their neighbours belong to it too)."""
    out = np.zeros(len(b.p), bool)
    out[np.unique(b.f[~faces])] = True
    return faces & ~out[b.f].any(1)


def vee(y_open, half, slope, y_top=9.0, y_low=None, x_arm=None):
    """The neckline as a clean V: loose corners of the cut are drawn onto the line."""
    def snap(p):
        lim = half + np.clip(p[:, 1] - y_open, 0, None) * slope
        ax = np.abs(p[:, 0])
        near = (p[:, 2] > -0.03) & (p[:, 1] > y_open - 0.012) & (ax < lim + 0.007)
        q = p.copy()
        q[near, 0] = np.where(p[near, 0] >= 0, 1, -1) * lim[near]
        q[:, 1] = np.minimum(q[:, 1], y_top + 0.03 * np.clip(-p[:, 2] * 8, 0, 1))
        if y_low is not None:          # an even hem, with two points in front
            low = p[:, 1] < y_low + 0.014
            q[low, 1] = y_low - np.where(p[low, 2] > 0, 0.03 * np.clip(1 - np.abs(np.abs(p[low, 0]) - 0.035) / 0.045, 0, 1), 0)
        if x_arm is not None:          # an even armhole
            far = (ax > x_arm - 0.009) & (p[:, 1] > (1.22 if x_arm > 0.12 else 0.0))
            q[far, 0] = np.sign(p[far, 0]) * x_arm
        return q
    return snap


def throat(b, r0, y_low, v=None, arm=None):
    """Where cloth ends at the neck: > 0 = cloth. Outside a tube of r0 round the neck, or below y_low; v = (y, half width at y_low) opens a V in front; arm = half width where a waistcoat ends."""
    top = 1.530 if b.sex == "Female" else 1.560
    n, h = b.rest["neck_01"], b.rest["Head"]

    def s(p):
        z = np.interp(p[:, 1], [n[1], h[1]], [n[2], h[2]])
        d = np.hypot(p[:, 0], p[:, 2] - z)
        r = np.maximum(d - r0, y_low - p[:, 1])
        r = np.minimum(r, top + 3.0 * np.clip(d - 0.105, 0, None) - p[:, 1])
        if v is not None:
            k = np.clip((p[:, 1] - v[0]) / (y_low - v[0]), 0, 1.3) * smoothstep(-0.070, 0.005, p[:, 2])
            r = np.where((p[:, 2] > -0.070) & (p[:, 1] > v[0]), np.minimum(r, np.maximum(np.abs(p[:, 0]) - v[1] * k, v[0] - p[:, 1])), r)
        if arm is not None:
            r = np.where(p[:, 1] > 1.20, np.minimum(r, arm + 0.35 * np.clip(1.40 - p[:, 1], 0, None) - np.abs(p[:, 0])), r)
        return r
    return s


def upper(b, y0, arm_x):
    """All the body's faces from y0 up to the jaw, out to arm_x: the cut does the rest."""
    c = b.p[b.f].mean(1)
    return (c[:, 1] > y0) & (np.abs(c[:, 0]) < arm_x) & (c[:, 1] < 1.64) & (b.head[b.f].max(1) < 0.6)


def clip(s, f, *arrays):
    """Cuts the triangles f along s = 0 and keeps the side s > 0. Returns faces, the arrays with the new corners, and the edge (pairs of corners)."""
    s = np.where(np.abs(s) < 1e-5, 1e-5, s)
    pos = s[f] > 0
    keep = [f[pos.all(1)]]
    new, made, rim, n = {}, [], [], len(s)

    def mid(a, c):
        k = (min(a, c), max(a, c))
        if k not in new:
            new[k] = n + len(made)
            made.append((a, c, s[a] / (s[a] - s[c])))
        return new[k]
    tri = []
    for q, t in zip(pos[pos.any(1) & ~pos.all(1)], f[pos.any(1) & ~pos.all(1)]):
        if q.sum() == 1:
            i = int(np.argmax(q))
            a, c, d = (int(t[(i + k) % 3]) for k in range(3))
            u, w = mid(a, c), mid(a, d)
            tri.append([a, u, w])
            rim.append((u, w))
        else:
            i = int(np.argmin(q))
            a, c, d = (int(t[(i + k) % 3]) for k in range(3))
            u, w = mid(a, c), mid(a, d)
            tri += [[u, c, d], [u, d, w]]
            rim.append((w, u))
    out = []
    for x in arrays:
        if made:
            ia, ic, k = np.array([m[0] for m in made]), np.array([m[1] for m in made]), np.array([m[2] for m in made])[:, None]
            x = np.concatenate([x, x[ia] * (1 - k) + x[ic] * k])
        out.append(x)
    return np.concatenate(keep + ([np.array(tri, "i4")] if tri else [])).astype("i4"), out, rim


def ribbon(b, out, p, w, rim, profile, sw, rough=0.85, frill=0.0, gap=0.0, y_min=0.0):
    """A band sewn to a cut edge: profile = [(out, up), ...] in metres from the edge. gap = left open in front (half width)."""
    ids = np.unique(np.array(rim))
    at = {int(v): i for i, v in enumerate(ids)}
    q, ww = p[ids], w[ids]
    n, h = b.rest["neck_01"], b.rest["Head"]
    z = np.interp(q[:, 1], [n[1], h[1]], [n[2], h[2]])
    d = np.stack([q[:, 0], np.zeros(len(q)), q[:, 2] - z], 1)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
    ang = np.arctan2(d[:, 0], d[:, 2])
    m, rows = len(ids), []
    for i, (o, u) in enumerate(profile):
        o = o + frill * (i / max(1, len(profile) - 1)) * np.cos(ang * 22)
        rows.append(q + d * np.broadcast_to(o, m)[:, None] + np.array([0, u, 0]))
    f = []
    for a, c in rim:
        a, c = at[a], at[c]
        if gap and max(abs(q[a, 0]), abs(q[c, 0])) < gap and q[a, 2] > 0 or min(q[a, 1], q[c, 1]) < y_min:
            continue
        for i in range(len(profile) - 1):
            f += [[i * m + a, i * m + c, (i + 1) * m + a], [i * m + c, (i + 1) * m + c, (i + 1) * m + a]]
    if f:
        k = len(profile)
        out.add(np.concatenate(rows), np.tile(swatch(sw, 1), (m * k, 1)), np.stack([np.tile(ang * 0.07, k), np.repeat(np.arange(k) * 0.012, m)], 1), [0, 0, rough, 1], np.tile(ww, (k, 1)), f)


def shell(b, out, faces, thick, kind="cloth", rough=0.85, chest=False, sw=None, src=None, snap=None, cut=None, band=None):
    """Cloth cut from the body: `faces` (mask), pushed out by thick(p) metres. cut = a throat(); band = ribbon()'s arguments for its edge."""
    base = b.sm if src is None else src
    n = normals(base, b.f)
    used = np.unique(b.f[faces])
    th = np.zeros(len(b.p))
    th[used] = thick(b.p[used])
    p = base + n * th[:, None]
    if snap is not None:
        p = snap(p)
    f = b.f[faces]
    cen = b.p[f].mean(1)
    arm = (np.abs(cen[:, 0]) > (0.165 if b.sex == "Female" else 0.215)) & (cen[:, 1] > 1.2)
    leg = (cen[:, 1] < 0.84) & ~arm
    for part, m in (("torso", ~arm & ~leg), ("armL", arm & (cen[:, 0] > 0)), ("armR", arm & (cen[:, 0] < 0)),
                    ("legL", leg & (cen[:, 0] > 0)), ("legR", leg & (cen[:, 0] < 0))):
        if not m.any():
            continue
        ff = f[m]
        vs, inv = np.unique(ff, return_inverse=True)
        ff = inv.reshape(-1, 3)
        q = b.p[vs]
        if part == "torso":
            zc = -0.03
            t = np.arctan2(q[:, 0], q[:, 2] - zc)
            r, v, k = R_TORSO, 1.56 - q[:, 1], "torso"
        elif part.startswith("arm"):
            yc, zc = b.rest["lowerarm_l"][1], b.rest["lowerarm_l"][2]
            t = np.arctan2(q[:, 2] - zc, q[:, 1] - yc)        # 0 = the top of the arm, the seam underneath
            r, v, k = R_ARM, np.abs(q[:, 0]) - 0.14, "arm"
        else:
            sx = b.rest["calf_l"][0] * (1 if part == "legL" else -1)
            t = np.arctan2((q[:, 0] - sx) * (1 if part == "legL" else -1), q[:, 2] - b.rest["calf_l"][2])
            r, v, k = R_LEG, 0.92 - q[:, 1], "leg"
        tf = t[ff]
        # faces over the seam get their own copies of the vertices on the far side
        wrap = (tf.max(1) - tf.min(1)) > math.pi
        # (the way round that reaches less far past the seam: the chart's margin is narrow, and the blouse lies beside it)
        over = np.where(tf < 0, tf + math.pi, 0).max(1)
        under = np.where(tf > 0, math.pi - tf, 0).max(1)
        up = over <= under
        lift = (wrap & up)[:, None] & (tf < 0)
        drop = (wrap & ~up)[:, None] & (tf > 0)
        nv = len(vs)
        extra, extra2 = np.unique(ff[lift]), np.unique(ff[drop])
        remap = np.arange(nv)
        ff2 = ff.copy()
        for mask, ids, start in ((lift, extra, nv), (drop, extra2, nv + len(extra))):
            at = {int(e): start + i for i, e in enumerate(ids)}
            for a, c in zip(*np.nonzero(mask)):
                ff2[a, c] = at[int(ff[a, c])]
        idx = np.concatenate([remap, extra, extra2]).astype("i4")
        tt = np.concatenate([t, t[extra] + 2 * math.pi, t[extra2] - 2 * math.pi])
        u = tt * r
        vv = v[idx]
        if sw is not None:
            uv = swatch(sw, len(idx))
        elif chest and k == "torso":
            uv = chart("chest", q[idx, 0], vv)
        else:
            uv = chart(k, u, vv)
        P, uv2, w = p[vs][idx], np.stack([u, vv], 1), b.w[vs][idx]
        if cut is not None and part == "torso":
            ff2, (P, uv, uv2, w), rim = clip(cut(b.p[vs][idx]), ff2, P, uv, uv2, w)
            if band is not None and rim:
                ribbon(b, out, P, w, rim, **band)
        out.add(P, uv, uv2, [0, 0, rough, 1], w, ff2)
    return p


def loft(out, rings, w, uv, uv2, col, closed=True, flip=False):
    """rings: (m, n, 3) points; joins ring i to i + 1."""
    m, n = rings.shape[:2]
    f = []
    last = n if closed else n - 1
    for i in range(m - 1):
        for k in range(last):
            a, b_, c, d = i * n + k, i * n + (k + 1) % n, (i + 1) * n + k, (i + 1) * n + (k + 1) % n
            f += [[a, c, b_], [b_, c, d]] if not flip else [[a, b_, c], [b_, d, c]]
    out.add(rings.reshape(-1, 3), uv.reshape(-1, 2), uv2.reshape(-1, 2), col.reshape(-1, 4), w.reshape(m * n, -1), f)


def tails(b, out, y0, y1, flare, off, gap=0.0, pleats=0, pleat_a=0.0, rough=0.88, m=15, n=72, sel=None,
          front_only=False, hold=0.0, start=None):
    """A skirt, coat tails or apron: from y0 down to y1. gap = opening at the front (radians, half)."""
    legs = (b.arm < 0.3) if sel is None else sel
    if front_only:
        t = np.linspace(-1.15, 1.15, n)
    elif gap > 0:
        t = np.linspace(gap, 2 * math.pi - gap, n)
    else:
        t = np.linspace(0, 2 * math.pi, n + 1)       # doubled seam at the back for a clean chart
        t = t + math.pi
    tt = np.linspace(0, 2 * math.pi, 72, endpoint=False)
    rows, uvs, uv2, cols, ws = [], [], [], [], []
    hull0 = None
    lens = 0.0
    prev = None
    for i in range(m):
        k = i / (m - 1)
        y = y0 + (y1 - y0) * k
        r, c = b.hull(max(y, 0.62), legs)
        if hull0 is None:
            hull0 = r.copy()
        rr = np.maximum(r, hull0 * 0.98) if hull0 is not None else r
        hull0 = rr
        rad = np.interp((t % (2 * math.pi)), np.append(tt, 2 * math.pi), np.append(rr, rr[0]))
        ph = np.sin(t * 3 + 0.7) * 0.6 + np.sin(t * 5 + 2.1) * 0.4
        s = smoothstep(0.0, 1.0, k)
        rad = rad + off + flare * (k ** 1.25) * (1 + 0.10 * ph)
        if pleats:
            rad = rad + pleat_a * (0.15 + 0.85 * k) * (np.cos(t * pleats + 0.6 * ph) * (0.75 + 0.25 * np.cos(t * 7)))
        x = np.sin(t) * rad
        z = c[1] + np.cos(t) * rad * (1.0 + 0.05 * k)
        pt = np.stack([x, np.full_like(x, y), z], 1)
        if start is not None and i == 0:
            pt = pt * 1.0
        if prev is not None:
            lens += float(np.linalg.norm(pt - prev, axis=1).mean())
        prev = pt
        rows.append(pt)
        ang = np.unwrap(t) - t[0]
        uvs.append(np.stack([(ang / (2 * math.pi) if not front_only else ang / 2.3) * 0.98 + 0.01,
                             np.full_like(x, (1.29 + 0.30 * k) / SHEET)], 1))
        uv2.append(np.stack([ang * (0.16 + 0.12 * k), np.full_like(x, lens)], 1))
        cols.append(np.stack([np.full_like(x, s * (1 - hold)), np.zeros_like(x), np.full_like(x, rough), np.ones_like(x)], 1))
        # the cloth hangs from the hips and is pushed by the thigh on its own side
        w = np.zeros((len(x), b.nb))
        side = smoothstep(-0.12, 0.12, x)
        push = 0.86 * smoothstep(0.0, 0.42, k) * (1 - hold)
        low = 0.22 * smoothstep(0.55, 1.0, k) * (1 - hold)
        w[:, b.bi["spine_01"]] = 0.55 * (1 - smoothstep(0.0, 0.12, k))
        w[:, b.bi["pelvis"]] = 1 - push - w[:, b.bi["spine_01"]]
        w[:, b.bi["thigh_l"]] = (push - low) * side
        w[:, b.bi["thigh_r"]] = (push - low) * (1 - side)
        w[:, b.bi["calf_l"]] = low * side
        w[:, b.bi["calf_r"]] = low * (1 - side)
        ws.append(np.maximum(w, 0))
    loft(out, np.array(rows), np.array(ws), np.array(uvs), np.array(uv2), np.array(cols), closed=False, flip=True)
    return rows


def ring_weights(b, y, n, kind):
    w = np.zeros((n, b.nb))
    if kind == "neck":
        k = smoothstep(b.rest["neck_01"][1] - 0.02, b.rest["Head"][1], y)
        w[:, b.bi["spine_03"]] = (1 - k) * 0.6
        w[:, b.bi["neck_01"]] = 0.4 + 0.6 * k
    else:
        w[:, b.bi[kind]] = 1
    return w


def neck_radius(b, y, n):
    sel = (b.neck + b.head + b.w[:, b.bi["spine_03"]] > 0.8) & (np.abs(b.p[:, 0]) < 0.075)
    r, c = b.hull(y, sel, band=0.014)
    tt = np.linspace(0, 2 * math.pi, 73)
    t = np.linspace(0, 2 * math.pi, n + 1)
    return np.interp(t, tt, np.append(r, r[0])), c, t


def collar(b, out, y0, y1, off, sw, open_=0.0, lean=0.0, n=40, rough=0.8, frill=0.0):
    rows, ws = [], []
    for y in np.linspace(y0, y1, 5):
        r, c, t = neck_radius(b, y, n)
        k = (y - y0) / (y1 - y0)
        r = np.minimum(r, 0.075) + off + lean * k + (frill * k * np.cos(t * 16) if frill else 0)
        a = t * (1 - open_ / math.pi) + open_
        rows.append(np.stack([np.sin(a) * r, np.full_like(r, y) - 0.012 * np.cos(a) * (1 - k * 0.3), c[1] + np.cos(a) * r], 1))
        ws.append(ring_weights(b, y, n + 1, "neck"))
    m = len(rows)
    uv = np.broadcast_to(swatch(sw, 1), (m, n + 1, 2))
    a = np.linspace(0, 0.36, n + 1)
    uv2 = np.stack([np.broadcast_to(a, (m, n + 1)), np.broadcast_to(np.linspace(0, 0.05, m)[:, None], (m, n + 1))], 2)
    col = np.broadcast_to(np.array([0, 0, rough, 1.0]), (m, n + 1, 4))
    loft(out, np.array(rows), np.array(ws), uv, uv2, col, closed=False)


def scarf(b, out, sw, n=48):
    """Two loose turns of wool round the neck and one end down the chest."""
    path = []
    for i in range(n * 2 + 1):
        a = 0.35 + i / n * 2 * math.pi
        k = i / (n * 2)
        r, c, _ = neck_radius(b, 1.505, 8)
        rr = 0.083 + 0.012 * k + 0.006 * math.sin(a * 3)
        path.append([math.sin(a) * rr * 1.08, b.rest["neck_01"][1] + 0.008 + 0.026 * math.cos(math.pi * (k * 2 - 0.5)) + 0.010 * math.sin(a * 2),
                     c[1] + 0.006 + math.cos(a) * rr])
    path = np.array(path)
    tube(b, out, path, 0.027, sw, "neck", squash=1.35)
    y = np.linspace(1.50, 1.08, 14)
    end = np.stack([0.045 + 0.012 * np.sin(y * 14), y, 0.0 * y + 0.135 - 0.10 * smoothstep(1.40, 1.52, y)], 1)
    tube(b, out, end, 0.034, sw, "spine_03", squash=0.35, taper=0.0)


def tube(b, out, path, r, sw, bone, squash=1.0, seg=9, taper=0.0, w=None, rough=0.9, col=None):
    path = np.asarray(path, "f8")
    d = np.gradient(path, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    ref = np.array([0.0, 0.0, 1.0]) if abs(d[len(d) // 2][2]) < 0.8 else np.array([0.0, 1.0, 0.0])
    a = np.cross(d, ref)
    a /= np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
    c = np.cross(d, a)
    t = np.linspace(0, 2 * math.pi, seg + 1)
    k = np.linspace(0, 1, len(path))[:, None]
    rr = r * (1 - taper * k)
    rows = path[:, None, :] + a[:, None, :] * (np.cos(t)[None, :, None] * rr[..., None]) + c[:, None, :] * (np.sin(t)[None, :, None] * rr[..., None] * squash)
    if w is None:
        w = np.stack([ring_weights(b, p[1], 1, bone)[0] for p in path])
    ws = np.repeat(w[:, None, :], seg + 1, 1)
    uv = np.broadcast_to(swatch(sw, 1), (len(path), seg + 1, 2))
    ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    uv2 = np.stack([np.broadcast_to(t * r, (len(path), seg + 1)), np.broadcast_to(ln[:, None], (len(path), seg + 1))], 2)
    cc = np.broadcast_to(np.array(col if col is not None else [0, 0, rough, 1.0]), (len(path), seg + 1, 4))
    loft(out, rows, ws, uv, uv2, cc, closed=False)


def surface_at(p_all, b, x, y, front=True):
    """The outermost cloth point near (x, y) on the front."""
    q = p_all[(b.arm < 0.3)]
    d = np.hypot(q[:, 0] - x, q[:, 1] - y)
    m = (d < 0.03) & ((q[:, 2] > -0.02) if front else (q[:, 2] < 0.02))
    if not m.any():
        return 0.12 if front else -0.16
    return q[m][:, 2].max() if front else q[m][:, 2].min()


def button(b, out, surf, x, y, sw, r=0.0085, metal=1.0, bone="spine_02"):
    z = surface_at(surf, b, x, y)
    t = np.linspace(0, 2 * math.pi, 11)
    rows = []
    for rr, h in ((1.0, 0.0), (0.95, 0.35), (0.6, 0.6), (0.0, 0.7)):
        rows.append(np.stack([x + np.cos(t) * r * rr, y + np.sin(t) * r * rr, np.full_like(t, z + h * r)], 1))
    w = np.zeros((4, 11, b.nb))
    bone = "spine_03" if y > 1.29 else ("spine_02" if y > 1.17 else ("spine_01" if y > 1.05 else "pelvis"))
    w[..., b.bi[bone]] = 1
    uv = np.broadcast_to(swatch(sw, 1), (4, 11, 2))
    col = np.broadcast_to(np.array([0, metal, 0.35, 1.0]), (4, 11, 4))
    loft(out, np.array(rows), w, uv, uv * 0.2, col, closed=False, flip=True)


def lathe_hat(b, out, prof, sw, oval=1.16, tilt=-0.10, y=0.0, z=0.0, n=40, band=None, rough=0.8, uneven=0.0, spread_front=0.0):
    """A hat: prof = [(radius, height)], on the Head bone; oval = longer front to back."""
    t = np.linspace(0, 2 * math.pi, n + 1)
    top = b.p[b.head > 0.9][:, 1].max()
    hz = b.rest["Head"][2] + 0.012
    rows, cols, uvs = [], [], []
    for r, h in prof:
        rad = r * (1 + uneven * np.sin(t * 3 + h * 30) * 0.5) + spread_front * np.maximum(np.cos(t), 0) ** 2 * (r > 0.105)
        px, pz, py = np.sin(t) * rad, np.cos(t) * rad * oval, np.full_like(t, h)
        cy, sy = math.cos(tilt), math.sin(tilt)
        rows.append(np.stack([px, top + y + py * cy - pz * sy, hz + z + py * sy + pz * cy], 1))
        s = sw if band is None or not (band[0] <= h <= band[1] and band[3] <= r <= band[4]) else band[2]
        uvs.append(np.broadcast_to(swatch(s, 1), (n + 1, 2)))
    m = len(rows)
    w = np.zeros((m, n + 1, b.nb))
    w[..., b.bi["Head"]] = 1
    pr = np.array(prof)
    ln = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pr, axis=0).T))])
    uv2 = np.stack([np.broadcast_to(t * 0.1, (m, n + 1)), np.broadcast_to(ln[:, None], (m, n + 1))], 2)
    col = np.broadcast_to(np.array([0, 0, rough, 1.0]), (m, n + 1, 4))
    loft(out, np.array(rows), w, np.array(uvs), uv2, col, closed=False)


def hats(b, out, kind, sw, band_sw):
    if kind == "bowler":
        lathe_hat(b, out, [(0.0, 0.052), (0.055, 0.047), (0.086, 0.025), (0.099, -0.01), (0.102, -0.045), (0.103, -0.046), (0.104, -0.068),
                           (0.106, -0.072), (0.128, -0.074), (0.142, -0.066), (0.147, -0.058), (0.144, -0.056), (0.126, -0.070), (0.100, -0.078), (0.096, -0.074)],
                  sw, band=(-0.069, -0.045, band_sw, 0.1025, 0.105), rough=0.6)
    elif kind == "top":
        lathe_hat(b, out, [(0.0, 0.135), (0.096, 0.135), (0.104, 0.130), (0.100, 0.05), (0.097, -0.02), (0.099, -0.045), (0.101, -0.046), (0.1025, -0.072),
                           (0.106, -0.076), (0.132, -0.076), (0.150, -0.062), (0.147, -0.060), (0.128, -0.073), (0.098, -0.080)],
                  sw, band=(-0.0725, -0.0455, band_sw, 0.1005, 0.103), rough=0.38)
    elif kind == "cap":
        lathe_hat(b, out, [(0.0, 0.030), (0.060, 0.028), (0.105, 0.012), (0.124, -0.012), (0.122, -0.030), (0.108, -0.044), (0.103, -0.062), (0.098, -0.066)],
                  sw, tilt=0.06, z=0.012, uneven=0.05, rough=0.95)
        # the peak
        t = np.linspace(-1.15, 1.15, 17)
        top = b.p[b.head > 0.9][:, 1].max()
        hz = b.rest["Head"][2] + 0.012
        rows = []
        for r, h in ((0.100, -0.056), (0.135, -0.066), (0.168, -0.086), (0.170, -0.090), (0.135, -0.071), (0.100, -0.061)):
            rows.append(np.stack([np.sin(t) * r * 0.98, np.full_like(t, top + h) - 0.004 * np.abs(t), hz + 0.018 + np.cos(t) * r * 1.12], 1))
        w = np.zeros((6, 17, b.nb))
        w[..., b.bi["Head"]] = 1
        loft(out, np.array(rows), w, np.broadcast_to(swatch(sw, 1), (6, 17, 2)), np.zeros((6, 17, 2)),
             np.broadcast_to(np.array([0, 0, 0.9, 1.0]), (6, 17, 4)), closed=False)
    elif kind == "helmet":        # a constable's: tall, ribbed on top, a small brim, a plate in front
        lathe_hat(b, out, [(0.0, 0.142), (0.012, 0.140), (0.016, 0.122), (0.034, 0.114), (0.070, 0.092), (0.094, 0.050), (0.103, 0.0), (0.105, -0.040), (0.1065, -0.041), (0.1075, -0.060),
                           (0.109, -0.062), (0.128, -0.080), (0.134, -0.084), (0.130, -0.086), (0.106, -0.072), (0.098, -0.076)],
                  sw, band=(-0.061, -0.0405, band_sw, 0.106, 0.108), rough=0.72, tilt=-0.05)
        top = b.p[b.head > 0.9][:, 1].max()
        hz = b.rest["Head"][2] + 0.012
        for r in (0.020, 0.013):
            blob(b, out, np.array([0.0, top + 0.008, hz + 0.119 + (0.020 - r)]), r, band_sw + 1, "Head")
    elif kind == "lady":          # a wide straw or felt hat of 1900 with a ribbon and feathers
        lathe_hat(b, out, [(0.0, 0.082), (0.060, 0.080), (0.090, 0.066), (0.098, 0.035), (0.099, 0.018), (0.1005, 0.017), (0.102, -0.012), (0.104, -0.016),
                           (0.160, -0.010), (0.215, 0.006), (0.225, 0.014), (0.222, 0.017), (0.160, -0.004), (0.095, -0.020)],
                  sw, band=(-0.013, 0.0175, band_sw, 0.1000, 0.103), rough=0.85, uneven=0.05, tilt=-0.16)
        top = b.p[b.head > 0.9][:, 1].max()
        hz = b.rest["Head"][2]
        rng = np.random.default_rng(4)
        for i in range(9):        # roses and leaves on the band
            a = 0.5 + i * 0.2
            c = np.array([math.sin(a) * 0.112, top + 0.030 + rng.uniform(-0.01, 0.012), hz + math.cos(a) * 0.125])
            blob(b, out, c, rng.uniform(0.018, 0.028), band_sw if i % 3 else band_sw + 1, "Head")
        for s in (0.0, 0.35):     # two feathers sweeping back
            k = np.linspace(0, 1, 12)
            pth = np.stack([0.10 + 0.05 * np.sin(k * 2.2 + s), top + 0.03 + 0.10 * np.sin(k * 2.0) + 0.02 * s, hz + 0.03 - 0.25 * k], 1)
            w = np.zeros((12, b.nb))
            w[:, b.bi["Head"]] = 1
            tube(b, out, pth, 0.024, band_sw + 1, "Head", squash=0.12, taper=0.75, w=w)
    elif kind == "bonnet":
        lathe_hat(b, out, [(0.0, 0.030), (0.070, 0.024), (0.106, -0.004), (0.118, -0.045), (0.112, -0.085), (0.116, -0.090), (0.128, -0.082), (0.126, -0.079), (0.106, -0.088)],
                  sw, tilt=-0.32, z=-0.014, uneven=0.12, rough=0.95)


def blob(b, out, c, r, sw, bone, n=8):
    t = np.linspace(0, 2 * math.pi, n + 1)
    rows = []
    for a in np.linspace(-math.pi / 2, math.pi / 2, 6):
        k = 1 + 0.18 * np.sin(t * 4 + a * 3)
        rows.append(np.stack([c[0] + np.cos(t) * math.cos(a) * r * k, c[1] + math.sin(a) * r * np.ones_like(t), c[2] + np.sin(t) * math.cos(a) * r * k], 1))
    w = np.zeros((6, n + 1, b.nb))
    w[..., b.bi[bone]] = 1
    loft(out, np.array(rows), w, np.broadcast_to(swatch(sw, 1), (6, n + 1, 2)), np.zeros((6, n + 1, 2)),
         np.broadcast_to(np.array([0, 0, 0.9, 1.0]), (6, n + 1, 4)), closed=False)


def boots(b, out, top, sw, heel=True):
    f = (b.p[b.f][:, :, 1].max(1) < top)
    def th(p):
        t = 0.008 + 0.004 * smoothstep(0.10, 0.0, p[:, 1])
        return t + 0.004 * smoothstep(top - 0.03, top, p[:, 1])
    src = b.sm.copy()
    toe = b.p[:, 1] < 0.09         # no toes: a smooth leather foot
    for _ in range(10):
        s = np.zeros_like(src)
        cnt = np.bincount(b.e[:, 0], minlength=len(src))[:, None]
        np.add.at(s, b.e[:, 0], src[b.e[:, 1]])
        src = np.where(toe[:, None], s / cnt, src)
    shell(b, out, f, th, rough=0.38, sw=sw, src=src)
    if heel:
        for s in (1, -1):
            fx, fz = b.rest["foot_l"][0] * s, b.rest["foot_l"][2]
            t = np.linspace(0, 2 * math.pi, 13)
            for y0, y1, r0, r1, zc, rz, bone in ((0.030, -0.012, 0.034, 0.028, fz - 0.018, 1.15, "foot"), (0.012, -0.010, 0.040, 0.042, fz + 0.135, 1.75, "ball")):
                rows = [np.stack([fx + np.cos(t) * r, np.full_like(t, y), zc + np.sin(t) * r * rz], 1) for y, r in ((y0, r0), (y1, r1), (y1, 0.0))]
                w = np.zeros((3, 13, b.nb))
                w[..., b.bi["%s_%s" % (bone, "l" if s > 0 else "r")]] = 1
                loft(out, np.array(rows), w, np.broadcast_to(swatch(sw, 1), (3, 13, 2)), np.zeros((3, 13, 2)),
                     np.broadcast_to(np.array([0, 0, 0.5, 1.0]), (3, 13, 4)), closed=False, flip=True)


def cuffs(b, out, x0, x1, off, sw, rough=0.8):
    y, z = b.rest["lowerarm_l"][1], b.rest["lowerarm_l"][2]
    for s in (1, -1):
        rows, ws = [], []
        t = np.linspace(0, 2 * math.pi, 25)
        for x, o in ((x0, off * 0.6), (x0 + 0.004, off), (x1, off), (x1 + 0.002, off * 0.5)):
            q = b.sm[(np.abs(np.abs(b.sm[:, 0]) - x) < 0.02) & (b.sm[:, 0] * s > 0) & (b.arm > 0.9)]
            cy, cz = (q[:, 1].max() + q[:, 1].min()) / 2, (q[:, 2].max() + q[:, 2].min()) / 2
            ry, rz = np.ptp(q[:, 1]) / 2 + o, np.ptp(q[:, 2]) / 2 + o
            rows.append(np.stack([np.full_like(t, x * s), cy + np.cos(t) * ry, cz + np.sin(t) * rz], 1))
            w = np.zeros((25, b.nb))
            w[:, b.bi["lowerarm_" + ("l" if s > 0 else "r")]] = 1
            ws.append(w)
        loft(out, np.array(rows), np.array(ws), np.broadcast_to(swatch(sw, 1), (4, 25, 2)),
             np.stack([np.broadcast_to(t * 0.05, (4, 25)), np.broadcast_to(np.arange(4)[:, None] * 0.02, (4, 25))], 2),
             np.broadcast_to(np.array([0, 0, rough, 1.0]), (4, 25, 4)), closed=False, flip=s > 0)


# ------------------------------------------------------------------ hair

def hair_part(lib, name, b):
    import glob
    fs = [f for f in glob.glob(lib + "/quaternius/universalbasecharacters/Hairstyles/**/%s.gltf" % name, recursive=True) if "Rigged" in f]
    g = Gltf(fs[0])
    names = [g.j["nodes"][i]["name"] for i in g.j["skins"][0]["joints"]]
    p = g.parts()[0]
    remap = np.array([b.bi[n] for n in names])
    p["j"] = remap[p["j"]]
    if b.child:
        p["p"] = b.big_head(p["p"], np.ones(len(p["p"])))
    return p


def long_locks(b, out_p, seed=11, count=132, length=(0.40, 0.56)):
    """Long wavy hair over the shoulders and down the back, skinned head -> neck -> chest."""
    rng = np.random.default_rng(seed)
    hy = b.rest["Head"][1]
    P, UV, W, F, n = [], [], [], [], 0
    for i in range(count):
        a = math.radians(rng.uniform(62, 298)) if i > 15 else math.radians((68 + rng.uniform(-8, 10)) * (1 if i % 2 else -1))
        front = abs(math.degrees((a + math.pi) % (2 * math.pi) - math.pi)) < 92
        ln = rng.uniform(*length) * (0.92 if front else 1.0)
        m = 16
        k = np.linspace(0, 1, m)
        r0 = 0.079 + rng.uniform(-0.004, 0.006) + (0.0 if front else 0.012 * (i % 3))
        y0 = hy + 0.115 + rng.uniform(-0.035, 0.03)
        wave = rng.uniform(0.008, 0.015) * np.sin(k * rng.uniform(8, 14) + rng.uniform(0, 6)) * smoothstep(0.12, 0.5, k)
        y = y0 - ln * k
        # it leaves the head, falls past the neck and lies on the shoulders / back
        lie = smoothstep(0.30, 0.62, k)
        rx = r0 + 0.030 * lie + (0.028 * lie if front else 0.0)
        x = math.sin(a) * rx + wave * math.cos(a)
        z0 = b.rest["Head"][2] - 0.006
        z = z0 + math.cos(a) * r0 * 1.15 + wave * math.sin(a)
        if front:
            z = z + 0.118 * smoothstep(0.34, 0.66, k) - 0.012 * k
        else:
            z = z - 0.058 * smoothstep(0.34, 0.75, k) * max(0.0, -math.cos(a)) - 0.004
            x = x * (1 + 0.20 * smoothstep(0.10, 0.45, k))
        c = np.stack([x, y, z], 1)
        wd = rng.uniform(0.008, 0.0165) * (1.0 if front else 1.45) * (0.55 + 0.45 * np.sin(np.clip(k * 1.15 + 0.12, 0, 1) * math.pi) ** 0.6) * (1 - 0.75 * smoothstep(0.72, 1.0, k))
        out = np.array([math.sin(a), 0.0, math.cos(a)])
        side = np.array([math.cos(a), 0.0, -math.sin(a)])
        seg = 6
        t = np.linspace(0, 2 * math.pi, seg + 1)
        rows = c[:, None, :] + side * (np.cos(t)[None, :, None] * wd[:, None, None]) + out * (np.sin(t)[None, :, None] * wd[:, None, None] * 0.55)
        w = np.zeros((m, b.nb))
        kh = 1 - smoothstep(hy - 0.06, hy + 0.05, y)
        kc = 1 - smoothstep(1.36, 1.47, y)
        w[:, b.bi["Head"]] = 1 - kh
        w[:, b.bi["neck_01"]] = kh * (1 - kc) * 0.8
        w[:, b.bi["spine_03"]] = kh * (kc + (1 - kc) * 0.2)
        cu = rng.integers(0, 8) / 8 + 0.0625
        u = cu + 0.05 * np.cos(t / 2 + 0.0)
        P.append(rows.reshape(-1, 3))
        UV.append(np.stack([np.broadcast_to(u, (m, seg + 1)), np.broadcast_to((k * 0.9 + 0.05)[:, None], (m, seg + 1))], 2).reshape(-1, 2))
        W.append(np.repeat(w[:, None], seg + 1, 1).reshape(-1, b.nb))
        for r in range(m - 1):
            for q in range(seg):
                A, B, C, D = n + r * (seg + 1) + q, n + r * (seg + 1) + q + 1, n + (r + 1) * (seg + 1) + q, n + (r + 1) * (seg + 1) + q + 1
                F += [[A, B, C], [B, D, C]]
        n += m * (seg + 1)
    P, UV, W, F = np.concatenate(P), np.concatenate(UV), np.concatenate(W), np.array(F)
    j, w = sparse(W)
    out_p.append({"p": P, "n": normals(P, F), "uv": UV, "j": j, "w": w, "f": F, "lock": True})


# ------------------------------------------------------------------ painting the outfit

def fbm(shape, seed, octaves=5, base=4, stretch=(1, 1)):
    rng = np.random.default_rng(seed)
    out = np.zeros(shape)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        n = base * 2 ** o
        g = rng.random((max(2, int(n * stretch[1])), max(2, int(n * stretch[0]))))
        im = Image.fromarray((g * 255).astype("u1")).resize((shape[1], shape[0]), Image.BICUBIC)
        out += amp * np.asarray(im, "f8") / 255
        tot += amp
        amp *= 0.55
    return out / tot


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


class Sheet:
    """The painted outfit: colour and height, drawn in metres of the sheet."""

    def __init__(self, px, seed):
        self.px = px
        self.k = px / SHEET
        self.col = np.zeros((px, px, 3)) + 0.3
        self.h = np.full((px, px), 0.5)
        self.seed = seed

    def rect(self, x, y, w, h):
        k = self.k
        return slice(int(y * k), int((y + h) * k) + 1), slice(int(x * k), int((x + w) * k) + 1)

    def fabric(self, area, c, pattern="wool", c2=None, folds=0.0, vert=True):
        s = self.rect(*area)
        shape = self.h[s].shape
        base = np.ones(shape + (3,)) * rgb(c)
        yy, xx = np.mgrid[0:shape[0], 0:shape[1]] / self.k
        c2 = rgb(c2) if c2 is not None else base[0, 0] * 1.25
        if pattern == "stripe":
            m = (np.abs(((xx / 0.016) % 1) - 0.5) < 0.07)[..., None]
            base = np.where(m, c2, base)
        elif pattern == "check":
            m = 0.5 * ((xx / 0.05 % 1) < 0.12) + 0.5 * ((yy / 0.05 % 1) < 0.12)
            m2 = 0.22 * ((xx / 0.05 % 1) > 0.5) + 0.22 * ((yy / 0.05 % 1) > 0.5)
            base = base * (1 - m[..., None] * 0.6) + c2 * m[..., None] * 0.6
            base *= (1 - m2[..., None] * 0.35)
        elif pattern == "herring":
            z = np.abs(((yy / 0.014) % 2) - 1)
            m = (((xx / 0.008) + z * 1.0) % 1 < 0.45)[..., None]
            base = np.where(m, c2, base)
        elif pattern == "tweed":
            r = np.random.default_rng(self.seed).random(shape)
            base = np.where((r > 0.86)[..., None], c2, base)
            base = np.where((r < 0.10)[..., None], base * 0.6, base)
        n = fbm(shape, self.seed + 3, 5, 3)
        base = base * (0.80 + 0.40 * n[..., None])
        hh = 0.5 + (n - 0.5) * 0.12
        if folds > 0:
            st = (3.0, 0.45) if vert else (0.45, 3.0)
            w = fbm(shape, self.seed + 7, 4, 6, st)
            hh = hh + (w - 0.5) * folds
            base = base * (1 + (w[..., None] - 0.5) * folds * 0.9)
        self.col[s] = np.clip(base, 0, 1)
        self.h[s] = hh

    def _mask(self, pts, pad, draw):
        """A drawing limited to the box round pts: -> (slices, mask picture)."""
        k = self.k
        xs, ys = [x * k for x, _ in pts], [y * k for _, y in pts]
        x0, y0 = max(0, int(min(xs) - pad)), max(0, int(min(ys) - pad))
        x1, y1 = min(self.px, int(max(xs) + pad) + 2), min(self.px, int(max(ys) + pad) + 2)
        if x1 <= x0 or y1 <= y0:
            return None, None
        im = Image.new("L", (x1 - x0, y1 - y0), 0)
        draw(ImageDraw.Draw(im), [(x - x0, y - y0) for x, y in zip(xs, ys)])
        return (slice(y0, y1), slice(x0, x1)), im

    def poly(self, pts, c=None, shade=1.0, height=0.0, edge=0.0):
        """A shape in sheet metres: recolour, raise, with a drawn edge and a soft shadow round it."""
        s, im = self._mask(pts, edge * self.k * 3 + 2, lambda d, q: d.polygon(q, fill=255))
        if s is None:
            return
        m = np.asarray(im, "f8") / 255
        col, h = self.col[s], self.h[s]
        if edge > 0:
            dark = np.clip(np.asarray(im.filter(ImageFilter.GaussianBlur(edge * self.k)), "f8") / 255 - m, 0, 1)
            col = col * (1 - 0.75 * dark[..., None])
            h = h - 0.10 * dark
        if c is not None and (m > 0.5).any():
            tex = col.mean(2, keepdims=True) / max(1e-3, float(col[m > 0.5].mean()))
            col = col * (1 - m[..., None]) + np.clip(rgb(c) * tex, 0, 1) * m[..., None]
        if shade != 1.0:
            col = col * (1 + (shade - 1) * m[..., None])
        self.col[s], self.h[s] = col, h + height * m

    def line(self, pts, w=0.0025, dark=0.55, depth=0.08, dashed=False):
        k = self.k
        wd = max(1, int(w * k))

        def draw(d, q):
            if not dashed:
                return d.line(q, fill=255, width=wd, joint="curve")
            for (x0, y0), (x1, y1) in zip(q[:-1], q[1:]):
                n = max(1, int(math.hypot(x1 - x0, y1 - y0) / (0.006 * k)))
                for i in range(n):
                    a, c = i / n, (i + 0.55) / n
                    d.line([(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * c, y0 + (y1 - y0) * c)], fill=255, width=wd)
        s, im = self._mask(pts, wd + 3, draw)
        if s is None:
            return
        m = np.asarray(im.filter(ImageFilter.GaussianBlur(0.5)), "f8") / 255
        self.col[s] *= (1 - dark * m[..., None])
        self.h[s] -= depth * m

    def swatch(self, i, c, noise=0.18):
        a = (1.34 + (i % 4) * 0.06, 0.37 + (i // 4) * 0.06, 0.06, 0.06)
        s = self.rect(*a)
        self.col[s] = rgb(c)
        self.h[s] = 0.5

    def grime(self, amount, c="#2a231b"):
        """Dirt towards the hems and the creases, wear on the high spots."""
        n = fbm((self.px, self.px), self.seed + 21, 6, 5)
        self.col *= (0.88 + 0.24 * n[..., None])
        s = self.rect(0, 1.28, 1.6, 0.32)
        k = np.linspace(0, 1, self.h[s].shape[0])[:, None]
        m = np.clip(k * 1.4 - 0.75 + (n[s] - 0.5) * 1.1, 0, 1) * amount
        self.col[s] = self.col[s] * (1 - m[..., None]) + rgb(c) * m[..., None]

    def blood(self, x, y, rx, ry, seed, run=0.0):
        """A soaked patch round (x, y) in sheet metres, dark in the middle, with a ragged edge; run = how far it has run down."""
        s = self.rect(max(0.0, x - rx * 1.7), max(0.0, y - ry * 1.7), rx * 3.4, ry * 3.4 + run)
        shape = self.h[s].shape
        yy, xx = np.mgrid[0:shape[0], 0:shape[1]] / self.k
        xx, yy = xx + max(0.0, x - rx * 1.7) - x, yy + max(0.0, y - ry * 1.7) - y
        n = fbm(shape, seed, 5, 4)
        fine = fbm(shape, seed + 1, 4, 14, (3.0, 0.5))
        yy = np.where(yy > 0, yy * ry / (ry + run * np.clip(fine * 1.9 - 0.45, 0, 1)), yy)
        d = np.hypot(xx / rx, yy / ry) + (n - 0.5) * 1.1
        m = np.clip((1.0 - d) / 0.16, 0, 1)
        deep = np.clip((0.75 - d) / 0.6, 0, 1)
        c = rgb("#5c0b08") * (1 - deep[..., None]) + rgb("#1f0303") * deep[..., None]
        tex = 0.75 + 0.5 * self.col[s].mean(2, keepdims=True)
        m = m * 0.94
        self.col[s] = self.col[s] * (1 - m[..., None]) + np.clip(c * tex, 0, 1) * m[..., None]
        self.h[s] = self.h[s] * (1 - 0.35 * m) + 0.30 * m

    def save(self, path):
        a = np.clip(self.h, 0, 1)
        im = np.dstack([np.clip(self.col, 0, 1), a])
        Image.fromarray((im * 255 + 0.5).astype("u1"), "RGBA").save(path, quality=88, method=2, alpha_quality=85, exact=True)


T = lambda x, y: (0.5 + x, 1.56 - y)      # a point on the torso chart from (metres round the front, height)


def paint_lapels(s, c, y_open=1.18, w=0.075, top=1.50, notch=True):
    for m in (1, -1):
        s.poly([T(m * 0.030, top), T(m * 0.012, y_open), T(m * (w * 0.75), y_open + 0.15), T(m * w * 1.15, y_open + 0.225),
                T(m * w * (0.80 if notch else 1.0), y_open + 0.235), T(m * w * 0.98, y_open + 0.285), T(m * 0.060, top)], c, 1.08, 0.12, edge=0.006)


def paint_front(s, y0, y1, dbl=False):
    s.line([T(0.012, y1), T(0.012, y0)], 0.003, 0.6, 0.12)
    s.line([T(0.018, y1), T(0.018, y0)], 0.0015, 0.35, 0.05, dashed=True)


def paint_pockets(s, y, x=0.105, w=0.085, flap=True):
    for m in (1, -1):
        a, c = m * (x - w / 2), m * (x + w / 2)
        if flap:
            s.poly([T(a, y), T(c, y + 0.006), T(c, y - 0.034), T(a, y - 0.040)], None, 1.05, 0.08, edge=0.005)
        s.line([T(a, y), T(c, y + 0.006)], 0.002, 0.6, 0.08)


def paint_seams(s):
    for m in (1, -1):
        s.line([T(m * 0.25, 0.84), T(m * 0.25, 1.36)], 0.002, 0.4, 0.06)
        s.line([T(m * 0.43, 0.84), T(m * 0.41, 1.44)], 0.002, 0.35, 0.05)
    s.line([(0.003, 0.0), (0.003, 0.74)], 0.003, 0.4, 0.06)


# ------------------------------------------------------------------ writing the glb

def write_glb(path, b, surfaces):
    blob_, views, accs = bytearray(), [], []

    def put(arr, comp, typ, target=None, mm=False):
        while len(blob_) % 4:
            blob_.append(0)
        a = np.ascontiguousarray(arr)
        v = {"buffer": 0, "byteOffset": len(blob_), "byteLength": a.nbytes}
        if target:
            v["target"] = target
        blob_.extend(a.tobytes())
        views.append(v)
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": typ}
        if mm:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        if comp in (5121, 5123) and typ == "VEC4" and target and arr.dtype != np.uint8 and False:
            d["normalized"] = True
        accs.append(d)
        return len(accs) - 1

    src = b.g.j
    joints = src["skins"][0]["joints"]
    nodes = []
    at_, ibm = b.skeleton()
    ibm = ibm.astype("f4")
    idx = {n: i for i, n in enumerate(joints)}
    for n in joints:
        nd = src["nodes"][n]
        q = {"name": nd["name"]}
        for k in ("translation", "rotation"):
            if k in nd:
                q[k] = nd[k]
        q["translation"] = at_[nd["name"]]
        ch = [idx[c] for c in nd.get("children", []) if c in idx]
        if ch:
            q["children"] = ch
        nodes.append(q)
    prims, mats = [], []
    for s in surfaces:
        j, w = s["j"], s["w"]
        at = {"POSITION": put(s["p"].astype("f4"), 5126, "VEC3", 34962, True), "NORMAL": put(s["n"].astype("f4"), 5126, "VEC3", 34962),
              "TEXCOORD_0": put(s["uv"].astype("f4"), 5126, "VEC2", 34962)}
        if "t" in s:
            at["TANGENT"] = put(s["t"].astype("f4"), 5126, "VEC4", 34962)
        if "uv2" in s:
            at["TEXCOORD_1"] = put(s["uv2"].astype("f4"), 5126, "VEC2", 34962)
        if "c" in s:
            at["COLOR_0"] = put(s["c"].astype("f4"), 5126, "VEC4", 34962)
        at["JOINTS_0"] = put(j.astype("u2"), 5123, "VEC4", 34962)
        at["WEIGHTS_0"] = put(w.astype("f4"), 5126, "VEC4", 34962)
        prims.append({"attributes": at, "indices": put(s["f"].astype("u4").reshape(-1), 5125, "SCALAR", 34963), "material": len(mats)})
        mats.append({"name": s["name"], "doubleSided": True})
    skin_ibm = put(ibm, 5126, "MAT4")
    arm = {"name": "Armature", "children": [0, len(nodes) + 1]}
    root = len(nodes)
    nodes.append(arm)
    nodes.append({"name": "Body", "mesh": 0, "skin": 0})
    while len(blob_) % 4:
        blob_.append(0)
    j = {"asset": {"version": "2.0", "generator": "turned2_people.py"}, "scene": 0, "scenes": [{"nodes": [root]}], "nodes": nodes,
         "meshes": [{"name": "Body", "primitives": prims}], "materials": mats,
         "skins": [{"joints": list(range(len(joints))), "inverseBindMatrices": skin_ibm, "skeleton": 0}],
         "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob_)}]}
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob_)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob_), b"BIN\0") + bytes(blob_))


def tangents(p, n, uv, f):
    e1, e2 = p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]
    d1, d2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)[:, None]
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r
    bt = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r
    T_, B_ = np.zeros_like(p), np.zeros_like(p)
    for k in range(3):
        np.add.at(T_, f[:, k], t)
        np.add.at(B_, f[:, k], bt)
    T_ = T_ - n * (T_ * n).sum(1, keepdims=True)
    ln = np.linalg.norm(T_, axis=1, keepdims=True)
    T_ = np.where(ln > 1e-9, T_ / np.maximum(ln, 1e-9), np.array([1.0, 0, 0]))
    h = np.where((np.cross(n, T_) * B_).sum(1) < 0, -1.0, 1.0)
    return np.concatenate([T_, h[:, None]], 1)


# ------------------------------------------------------------------ the people

def coat_faces(b, y0, sleeve=0.63, neck=1.50):
    q = b.p[b.f]
    c = q.mean(1)
    return (c[:, 1] > y0) & (np.abs(c[:, 0]) < sleeve) & ((c[:, 1] < neck) | (np.abs(c[:, 0]) > 0.085)) & (b.head[b.f].max(1) < 0.15) & \
           ((c[:, 1] < neck + 0.0 - 0.0) | (b.neck[b.f].max(1) < 0.5))


def torso_faces(b, y0, arm_x, neck=1.49):
    c = b.p[b.f].mean(1)
    return (c[:, 1] > y0) & (np.abs(c[:, 0]) < arm_x) & (c[:, 1] < neck) & (b.head[b.f].max(1) < 0.15) & (b.neck[b.f].max(1) < 0.55)


def vest_cut(b, fem):
    """The waistcoat's faces, the height its V opens at, and its cut. A lady's ends under the skirt's band."""
    v, half = (1.24, 0.150) if fem else (1.28, 0.186)
    low = 1.452 if fem else 1.495
    return upper(b, 1.0 if fem else 0.93, half + 0.075), v, throat(b, 0.084 if fem else 0.104, low, (v, 0.012 + (low - v) * 0.34), half)


def dress(b, o, sheet):
    """Builds the cloth of one outfit `o` (a dict, see PEOPLE) and paints its sheet."""
    cl = Piece()
    fem = b.sex == "Female"
    wrist = b.rest["hand_l"][0]
    neck_y = b.rest["neck_01"][1]
    s = sheet
    torso, arm, leg, skirt = (0.0, 0.0, 1.0, 0.75), (1.0, 0.0, 0.6, 0.36), (0.0, 0.75, 1.0, 0.52), (0.0, 1.28, 1.6, 0.32)
    sw = {"shirt": 0, "cravat": 1, "leather": 2, "hat": 3, "band": 4, "band2": 5, "button": 6, "scarf": 7, "metal": 8, "dark": 9, "apron": 10, "lace": 11, "coat": 12}
    cols = {"shirt": o.get("shirt", "#d8cfb9"), "cravat": o.get("cravat") or "#2a1d1d", "leather": o.get("shoes", "#2a1c14"), "hat": o.get("hat_col", "#1c1a1b"),
            "band": o.get("band", "#0d0c0d"), "band2": o.get("band2", "#6d7a4a"), "button": o.get("button", "#a98a4e"), "scarf": "#7f8184", "metal": "#c0c4c8",
            "dark": "#141113", "coat": o.get("lapel", o.get("coat", o.get("jacket", "#141113"))), "apron": o.get("apron", "#cfc6b2"), "lace": "#efe7d6"}
    for k, i in sw.items():
        s.swatch(i, cols[k])
    # the shirt: always there under everything else
    chest = (1.02, 0.37, 0.30, 0.37)
    s.fabric(chest, cols["shirt"], "plain", folds=0.10)
    cx = 1.17
    s.line([(cx + 0.013, 0.37), (cx + 0.013, 0.74)], 0.0018, 0.35, 0.06)
    s.line([(cx - 0.013, 0.37), (cx - 0.013, 0.74)], 0.0018, 0.35, 0.06)
    if fem:
        for m in (0.035, 0.05, 0.065, 0.08):
            for g in (1, -1):
                s.line([(cx + g * m, 0.37), (cx + g * m, 0.66)], 0.0015, 0.22, 0.10)
    over = "coat" if "coat" in o else ("jacket" if "jacket" in o else None)
    vest = "vest" in o
    top = None
    bare_arm = o.get("rolled", False)
    puff = (lambda p: 0.055 * smoothstep(0.17, 0.22, np.abs(p[:, 0])) * (1 - smoothstep(0.26, 0.40, np.abs(p[:, 0])))
            + 0.018 * smoothstep(0.40, 0.56, np.abs(p[:, 0])) * (1 - smoothstep(0.58, 0.625, np.abs(p[:, 0])))) if fem else \
           (lambda p: 0.010 * smoothstep(0.24, 0.30, np.abs(p[:, 0])) * (1 - smoothstep(0.62, 0.70, np.abs(p[:, 0]))))
    sleeve_to = (0.44 if bare_arm else wrist - 0.012)
    # necklines: the shirt closest to the neck, the coat over it, the waistcoat furthest out
    r0, low = (0.064, 1.462) if fem else (0.084, 1.505)
    if o.get("open_neck"):                          # the blouse undone at the top: her neck, and what is on it, can be seen
        shirt_cut, shirt_band = throat(b, 0.070, 1.455, (1.375, 0.050)), {"profile": [(0, 0), (0.007, 0.010), (0.018, 0.009), (0.026, -0.006)], "sw": sw["lace"], "frill": 0.004}
    elif fem:
        shirt_cut, shirt_band = throat(b, r0, low), {"profile": [(0, 0), (-0.003, 0.018), (-0.001, 0.032), (0.004, 0.036)], "sw": sw["lace"], "frill": 0.002}
    else:
        shirt_cut, shirt_band = throat(b, r0, low), {"profile": [(0, 0), (-0.006, 0.018), (-0.008, 0.036), (0.001, 0.037), (0.008, 0.012)], "sw": sw["shirt"], "gap": 0.007}
    y_open = 1.20 if fem else 1.24
    coat_throat = throat(b, r0 + 0.010, low - 0.004, (y_open, 0.010 + (low - 0.004 - y_open) * 0.26))
    if over is None:
        f = upper(b, 1.0 if fem else 0.93, sleeve_to)
        s.fabric(arm, cols["shirt"], "plain", folds=0.30, vert=False)
        if not vest:
            s.fabric(torso, cols["shirt"], "plain", folds=0.22)
        if vest:               # nothing of the blouse is kept where the waistcoat hides it
            vf, _, vs = vest_cut(b, fem)
            f &= ~inner(b, vf & (vs(b.p)[b.f].min(1) > 0.012))
        top = shell(b, cl, f, lambda p: 0.007 + puff(p), rough=0.86, chest=vest, cut=shirt_cut, band=shirt_band)
        cuffs(b, cl, sleeve_to - (0.030 if bare_arm else 0.045), sleeve_to + 0.004, 0.012 if bare_arm else 0.009, sw["shirt"])
    else:
        top = shell(b, cl, upper(b, 1.10, 0.15), lambda p: 0.007 + 0 * p[:, 0], rough=0.86, chest=True, cut=shirt_cut, band=shirt_band)
        cuffs(b, cl, wrist - 0.030, wrist + 0.006, 0.007, sw["shirt"])
    if vest:
        vf, v_open, vest_throat = vest_cut(b, fem)
        c = b.p[b.f].mean(1)
        cut = vee(v_open, -9.0, 0.0, 9.0, None if fem else 0.94)
        if over is None:
            s.fabric(torso, o["vest"], o.get("vest_pat", "tweed"), o.get("vest2"), folds=0.10)
            paint_seams(s)
            paint_front(s, 0.85, v_open + 0.01)
            paint_pockets(s, 1.10, 0.085, 0.065, flap=False)
            for m in (1, -1):
                s.line([T(m * 0.012, v_open), T(m * (0.02 + 0.27 * 0.34), v_open + 0.27)], 0.004, 0.5, 0.10)
            vs = shell(b, cl, vf, lambda p: 0.0135 + 0.003 * smoothstep(1.0, 0.92, p[:, 1]), rough=0.9, snap=cut, cut=vest_throat)
        else:
            vs = shell(b, cl, vf & (np.abs(c[:, 0]) < 0.13) & (c[:, 2] > -0.03), lambda p: 0.0125 + 0 * p[:, 0], rough=0.9, sw=sw["dark"], snap=cut, cut=vest_throat)
        for i in range(5):
            button(b, cl, vs, 0.0, v_open - 0.030 - i * 0.056, sw["button"], 0.0065)
        top = vs
        if o.get("chain"):
            k = np.linspace(0, 1, 14)
            z = np.array([surface_at(vs, b, 0.09 * kk, 1.12 - 0.02 * math.sin(kk * math.pi)) for kk in k]) + 0.004
            w = np.zeros((14, b.nb))
            w[:, b.bi["spine_01"]] = 1
            tube(b, cl, np.stack([0.09 * k, 1.125 - 0.030 * np.sin(k * math.pi), z], 1), 0.0022, sw["button"], "spine_01", w=w, seg=5, col=[0, 1, 0.3, 1])
    # below the waist
    if fem:
        s.fabric(skirt, o["skirt"], o.get("skirt_pat", "wool"), o.get("skirt2"), folds=0.28)
        tails(b, cl, 1.035, 0.045, 0.215, 0.012, pleats=22, pleat_a=0.013)
        # the waistband
        rows = tails(b, Piece(), 1.055, 1.01, 0.0, 0.017, m=2)
        band = Piece()
        tails(b, band, 1.062, 1.008, 0.0, 0.0165, m=3, hold=1.0)
        cl.add(np.concatenate(band.p), swatch(sw["leather"], band.n), np.concatenate(band.uv2), [0, 0, 0.5, 1], np.concatenate(band.w), np.concatenate(band.f))
    else:
        s.fabric(leg, o["trousers"], o.get("trouser_pat", "wool"), o.get("trouser2"), folds=0.35, vert=False)
        c = b.p[b.f].mean(1)
        tf = (c[:, 1] < 1.02) & (c[:, 1] > 0.075) & (np.abs(c[:, 0]) < 0.35)
        shell(b, cl, tf, lambda p: 0.010 + 0.016 * smoothstep(0.95, 0.35, p[:, 1]) + 0.020 * smoothstep(0.25, 0.09, p[:, 1]), rough=0.92)
        if over is None:       # the hips take the trousers' cloth
            pass
    boots(b, cl, 0.20 if fem else 0.17, sw["leather"])
    # the outer layer
    if over:
        long_ = over == "coat"
        c1 = o[over]
        s.fabric(torso, c1, o.get("coat_pat", "wool"), o.get("coat2"), folds=0.14)
        s.fabric(arm, c1, o.get("coat_pat", "wool"), o.get("coat2"), folds=0.26, vert=False)
        paint_seams(s)
        c = b.p[b.f].mean(1)
        f = upper(b, 0.99, wrist - 0.022)
        paint_lapels(s, o.get("lapel", c1), y_open)
        paint_front(s, 0.84, y_open)
        s.line([(1.02 + wrist - 0.14 - 0.10, 0.0), (1.02 + wrist - 0.14 - 0.10, 0.36)], 0.004, 0.5, 0.12)
        th = 0.021 if not long_ else 0.026
        pf = (lambda p: puff(p) * 0.45) if fem else (lambda p: 0.0 * p[:, 0])
        top = shell(b, cl, f, lambda p: th + pf(p) + 0.004 * smoothstep(0.50, 0.60, np.abs(p[:, 0])), rough=0.92, cut=coat_throat,
                    band={"y_min": low - 0.035, "profile": [(0, -0.004), (-0.004, 0.018), (0.004, 0.030 if fem else 0.036), (0.020, 0.028), (0.034, 0.002)], "sw": sw["dark"] if o.get("velvet") else sw["coat"], "rough": 0.9})
        s.fabric(skirt, c1, o.get("coat_pat", "wool"), o.get("coat2"), folds=0.16) if not fem else None
        save = None
        if fem:                # her long coat lies over the skirt: its own strip of the sheet is the lower half of the legs' chart
            s.fabric(leg, c1, o.get("coat_pat", "wool"), o.get("coat2"), folds=0.16)
        tl = Piece()
        hem = (o.get("hem", 0.42) if long_ else 0.80)
        tails(b, tl, 1.055, hem, (0.145 if fem else 0.085) if long_ else 0.03, th + 0.006 + (0.012 if fem else 0.004), gap=0.10 if long_ else 0.07, m=13 if long_ else 7, pleats=9 if long_ else 0, pleat_a=0.006)
        uv = np.concatenate(tl.uv)
        if fem:
            uv = np.stack([uv[:, 0] * 0.62, (0.76 + (uv[:, 1] * SHEET - 1.29) / 0.30 * 0.49) / SHEET], 1)
        cl.add(np.concatenate(tl.p), uv, np.concatenate(tl.uv2), np.concatenate(tl.c), np.concatenate(tl.w), np.concatenate(tl.f))
        nb = 3 if not long_ else 4
        for i in range(nb):
            for m in ((1, -1) if o.get("double") else (0.3,)):
                button(b, cl, top, 0.045 * m, y_open - 0.025 - i * 0.070, sw["button"], 0.0095 if long_ else 0.008, metal=0.8 if o.get("double") else 0.0)
        if o.get("cape"):
            cape(b, cl, c1)
    # the neck
    if not fem and o.get("cravat") != "":
        z = surface_at(top, b, 0.0, 1.44)
        k = np.linspace(0, 1, 9)
        w = np.zeros((9, b.nb))
        w[:, b.bi["spine_03"]] = 1
        y = neck_y - 0.012 - 0.17 * k
        zz = np.array([surface_at(top if not (vest or over) else b.sm + b.n * 0.009, b, 0.0, yy) for yy in y]) + 0.006
        zz[0] = max(zz[0], b.rest["neck_01"][2] + 0.075)
        tube(b, cl, np.stack([0 * k, y, zz], 1), 0.020, sw["cravat"], "spine_03", squash=0.35, w=w, rough=0.5)
        blob(b, cl, np.array([0.0, neck_y - 0.006, zz[0] + 0.004]), 0.0155, sw["cravat"], "spine_03")
    if o.get("apron"):
        tl = Piece()
        tails(b, tl, 1.02, 0.42, 0.03, 0.026 if not fem else 0.047, front_only=True, m=11, n=32)
        cl.add(np.concatenate(tl.p), swatch(sw["apron"], tl.n), np.concatenate(tl.uv2), np.concatenate(tl.c), np.concatenate(tl.w), np.concatenate(tl.f))
        c = b.p[b.f].mean(1)
        shell(b, cl, torso_faces(b, 0.99, 0.115, 1.38) & (c[:, 2] > 0.02), lambda p: 0.021 + 0 * p[:, 0], rough=0.9, sw=sw["apron"], snap=vee(9.0, 0, 0, 1.372, None, 0.112))
    if o.get("shawl"):
        shawl(b, cl, sw["scarf"])
        s.swatch(sw["scarf"], o["shawl"])
    if "hat" in o:
        hats(b, cl, o["hat"], sw["hat"], sw["band"])
    return cl, sw, shirt_cut


def cape(b, cl, c):
    """A coachman's shoulder cape: a cone from the neck over the shoulders."""
    n = 57
    t = np.linspace(0.16, 2 * math.pi - 0.16, n)
    rows, ws, uv2 = [], [], []
    for i, (r, y, zc) in enumerate(((0.075, 1.530, -0.035), (0.125, 1.505, -0.035), (0.200, 1.455, -0.035), (0.262, 1.38, -0.035), (0.290, 1.29, -0.035), (0.300, 1.20, -0.035))):
        fold = 0.007 * i / 5 * np.cos(t * 13)
        rx, rz = r * 1.0 + fold, r * (0.72 if i > 1 else 0.9) + fold + (0.02 if i > 2 else 0)
        rows.append(np.stack([np.sin(t) * rx, np.full_like(t, y), zc + np.cos(t) * rz], 1))
        w = np.zeros((n, b.nb))
        side = np.abs(np.sin(t)) * smoothstep(0, 3, i) * 0.45
        w[:, b.bi["upperarm_l"]] = side * (np.sin(t) > 0)
        w[:, b.bi["upperarm_r"]] = side * (np.sin(t) < 0)
        w[:, b.bi["spine_03"]] = 1 - side
        ws.append(w)
        uv2.append(np.stack([t * 0.2, np.full_like(t, i * 0.06)], 1))
    m = len(rows)
    uv = np.stack([np.broadcast_to(np.linspace(0.05, 0.6, n), (m, n)), np.broadcast_to(np.linspace(0.06, 0.36, m)[:, None], (m, n))], 2)
    loft(cl, np.array(rows), np.array(ws), uv, np.array(uv2), np.broadcast_to(np.array([0.15, 0, 0.92, 1.0]), (m, n, 4)), closed=False, flip=True)


def shawl(b, cl, sw):
    n = 49
    t = np.linspace(0.30, 2 * math.pi - 0.30, n)
    rows, ws, uv2 = [], [], []
    for i, (r, y) in enumerate(((0.078, 1.505), (0.120, 1.485), (0.175, 1.435), (0.205, 1.36), (0.215, 1.27), (0.222, 1.18))):
        dip = 0.10 * (1 - np.cos(t)) * 0.5 * i / 5
        rows.append(np.stack([np.sin(t) * r * 1.05, y - dip + 0.006 * np.cos(t * 9), -0.03 + np.cos(t) * r * np.where(np.cos(t) > 0, 1.0, 0.82)], 1))
        w = np.zeros((n, b.nb))
        side = np.abs(np.sin(t)) * smoothstep(0, 3, i) * 0.5
        w[:, b.bi["upperarm_l"]] = side * (np.sin(t) > 0)
        w[:, b.bi["upperarm_r"]] = side * (np.sin(t) < 0)
        w[:, b.bi["spine_03"]] = 1 - side
        ws.append(w)
        uv2.append(np.stack([t * 0.2, np.full_like(t, i * 0.06)], 1))
    m = len(rows)
    loft(cl, np.array(rows), np.array(ws), np.broadcast_to(swatch(sw, 1), (m, n, 2)), np.array(uv2),
         np.broadcast_to(np.array([0.2, 0, 0.97, 1.0]), (m, n, 4)), closed=False, flip=True)


def wear_and_tear(s, o):
    """What life did to the clothes: a coat worn pale along its seams, a shirt and waistcoat soaked in blood."""
    if o.get("worn"):
        for m in (1, -1):
            s.line([T(m * 0.25, 0.84), T(m * 0.25, 1.36)], 0.007, -1.5, -0.03)
            s.line([T(m * 0.43, 0.84), T(m * 0.41, 1.44)], 0.006, -1.2, -0.03)
            s.line([T(m * 0.085, 1.33), T(m * 0.060, 1.50)], 0.006, -1.6, -0.03)
        s.line([T(0.012, 1.24), T(0.012, 0.84)], 0.006, -1.5, -0.03)
        s.line([(1.02 + 0.10, 0.175), (1.02 + 0.24, 0.175)], 0.030, -0.55, -0.02)          # the elbows
        for y in (1.578, 1.584):
            s.line([(0.0, y), (1.6, y)], 0.006, -1.4, -0.03)                               # the hem of the tails
        s.line([(1.02 + 0.545, 0.0), (1.02 + 0.545, 0.36)], 0.008, -1.4, -0.03)            # the cuffs
    if o.get("blood"):
        s.blood(*T(-0.085, 1.13), 0.135, 0.120, 5, 0.18)
        s.blood(*T(0.060, 1.30), 0.050, 0.045, 9, 0.12)
        s.blood(1.17 - 0.05, 0.37 + 0.22, 0.060, 0.070, 13, 0.08)
        s.blood(1.02 + 0.30, 0.17, 0.085, 0.10, 17)
        s.blood(1.02 + 0.09, 0.10, 0.045, 0.05, 21)
        s.blood(0.22, 0.75 + 0.12, 0.13, 0.10, 25, 0.0)
        s.blood(0.48, 0.75 + 0.36, 0.07, 0.05, 29, 0.0)
        for a in ([(-0.150, 1.185), (-0.105, 1.120), (-0.060, 1.075)], [(-0.120, 1.205), (-0.070, 1.140), (-0.020, 1.105)], [(0.030, 1.325), (0.075, 1.290)]):
            s.line([T(*q) for q in a], 0.011, 0.80, 0.22)                                  # where the cloth is torn open


PEOPLE = {
    # the player: cream blouse open at the neck, brown waistcoat, dark skirt, long auburn hair
    "you": {"sex": "Female", "px": 2048, "open_neck": True, "shirt": "#d9cdb2", "vest": "#4a3524", "vest_pat": "herring", "vest2": "#5b4430", "skirt": "#2b2623", "skirt_pat": "wool",
            "shoes": "#241710", "button": "#8d6f3c", "hair": ["Hair_Long"], "locks": True},
    # ... and in the stranger's coat (heavy, charcoal, too good a fit)
    "you_coat": {"sex": "Female", "px": 2048, "open_neck": True, "shirt": "#d9cdb2", "vest": "#4a3524", "coat": "#23242b", "coat_pat": "tweed", "coat2": "#3b3d47", "lapel": "#17171c", "double": True,
                 "hem": 0.30, "skirt": "#2b2623", "shoes": "#241710", "button": "#7d6a45", "hair": ["Hair_Long"], "locks": True},
    # her wardrobe (owner 2027-01-02: "a variety of outfits"). "like": the same cut as that one, so only the cloth is painted anew (no model of its own).
    "you_blue": {"like": "you", "shirt": "#dfdccf", "vest": "#2f4a66", "vest_pat": "stripe", "vest2": "#3d5c7b", "skirt": "#2c4763", "skirt_pat": "stripe", "skirt2": "#3b5876", "button": "#c9ccd0", "shoes": "#1d1715"},
    "you_red": {"like": "you", "shirt": "#3a1218", "vest": "#5e1822", "vest_pat": "plain", "skirt": "#551620", "skirt_pat": "wool", "button": "#b08d45", "shoes": "#171112"},
    "you_black": {"like": "you", "shirt": "#1e1c21", "vest": "#151417", "vest_pat": "stripe", "vest2": "#232127", "skirt": "#141316", "skirt_pat": "wool", "button": "#3a383d", "shoes": "#0f0e10"},
    "you_green": {"sex": "Female", "px": 2048, "open_neck": True, "shirt": "#e2dac4", "vest": "#8a7648", "jacket": "#2f4a38", "coat_pat": "tweed", "coat2": "#3f5d48", "lapel": "#22372a", "double": True,
                  "skirt": "#2b4434", "skirt_pat": "wool", "shoes": "#241710", "button": "#b08d45", "hair": ["Hair_Long"], "locks": True},
    "you_grey": {"like": "you_green", "shirt": "#efe9da", "vest": "#6f6a72", "jacket": "#85868c", "coat_pat": "herring", "coat2": "#95969c", "lapel": "#5b5c64", "skirt": "#7c7d84", "skirt_pat": "wool", "button": "#dcd8cc", "shoes": "#2a2628"},
    "scarf": {"sex": "Female", "only": "scarf"},
    "watcher": {"sex": "Male", "coat": "#4a4d55", "coat_pat": "wool", "vest": "#2b2d33", "trousers": "#26262b", "hat": "bowler", "hat_col": "#17171a", "cravat": "#1a2230", "hem": 0.40, "velvet": True},
    "vendor": {"sex": "Male", "rolled": True, "vest": "#5d4a36", "trousers": "#3a332c", "apron": "#d8cfbb", "hat": "cap", "hat_col": "#d6cdb9", "cravat": "", "shirt": "#c9bda3", "hair": ["Hair_Beard"]},
    "newspaper": {"sex": "Male", "jacket": "#4c4a38", "coat_pat": "check", "coat2": "#6b6442", "vest": "#3a3528", "trousers": "#35322a", "hat": "cap", "hat_col": "#4c4a38", "cravat": "#5a2f22"},
    "coachman": {"sex": "Male", "coat": "#1e2836", "coat_pat": "wool", "cape": True, "double": True, "vest": "#40201c", "trousers": "#1f1d20", "hat": "top", "hat_col": "#121214", "band": "#3a2a1a",
                 "cravat": "#d9d2c0", "hem": 0.30, "button": "#b08d4a", "hair": ["Hair_Beard"]},
    "lamplighter": {"sex": "Male", "jacket": "#4a3a28", "coat_pat": "tweed", "coat2": "#5e4c36", "vest": "#2e2a24", "trousers": "#33302c", "hat": "cap", "hat_col": "#2f2b27", "cravat": "#6b2a20"},
    "tavernkeep": {"sex": "Male", "rolled": True, "vest": "#4a1f1c", "vest_pat": "stripe", "vest2": "#6c3a2e", "trousers": "#231f1f", "apron": "#b9ad95", "cravat": "", "chain": True,
                   "hair": ["Hair_SimpleParted", "Hair_Beard"], "shirt": "#cfc4ab"},
    "witness": {"sex": "Male", "jacket": "#33352f", "coat_pat": "herring", "coat2": "#44463d", "vest": "#26231f", "trousers": "#2a2826", "cravat": "#4a4f58", "hair": ["Hair_SimpleParted"]},
    "shopkeeper": {"sex": "Male", "vest": "#3d3020", "vest_pat": "check", "vest2": "#6b5430", "trousers": "#2b2724", "cravat": "#5a1f1a", "chain": True, "hair": ["Hair_Buzzed", "Hair_Beard"], "shirt": "#d9d0bb"},
    "owner": {"sex": "Male", "coat": "#463728", "coat_pat": "tweed", "coat2": "#5b4935", "vest": "#3d3020", "trousers": "#2b2724", "cravat": "#5a1f1a", "hem": 0.42, "hair": ["Hair_Buzzed", "Hair_Beard"]},
    # phase 1: the priest who was sent away (black, buttoned, long out of use) and the vampire hunter as she finds him
    "oldman": {"sex": "Male", "coat": "#1d1a1c", "coat_pat": "wool", "lapel": "#161416", "vest": "#1a181a", "trousers": "#1e1c1e", "cravat": "", "shirt": "#b9b2a2", "hem": 0.24, "worn": True,
               "button": "#2a2628", "shoes": "#1a1512", "hair": ["Hair_SimpleParted", "Hair_Beard"]},
    "hunter": {"sex": "Male", "px": 2048, "vest": "#2f2a26", "vest_pat": "tweed", "vest2": "#463c33", "trousers": "#29272a", "cravat": "", "shirt": "#cfc6b0", "blood": True, "chain": False,
               "button": "#6b5a3a", "shoes": "#1c1410", "hair": ["Hair_SimpleParted", "Hair_Beard"]},
    "patron1": {"sex": "Male", "vest": "#39414a", "vest_pat": "tweed", "trousers": "#2c2926", "hat": "cap", "hat_col": "#3b3a34", "cravat": "#6d5a34", "rolled": True, "shirt": "#a99d84"},
    "patron2": {"sex": "Male", "jacket": "#4b2b28", "coat_pat": "wool", "vest": "#2a2320", "trousers": "#28252a", "hat": "bowler", "hat_col": "#241c18", "cravat": "#26303f"},
    "gent": {"sex": "Male", "coat": "#2b2b33", "coat_pat": "herring", "coat2": "#373742", "vest": "#5a5140", "trousers": "#3b3b40", "trouser_pat": "stripe", "trouser2": "#56565c", "hat": "top",
             "hat_col": "#141416", "cravat": "#7b1f26", "hem": 0.46, "chain": True},
    "docker": {"sex": "Male", "jacket": "#26333b", "coat_pat": "wool", "vest": "#3d4a4a", "trousers": "#2b2926", "hat": "cap", "hat_col": "#1f2a30", "cravat": "", "shirt": "#8f8c7c", "hair": ["Hair_Beard"]},
    "parasol": {"sex": "Female", "jacket": "#5b2f4d", "coat_pat": "wool", "lapel": "#43203a", "vest": "#d9c9a8", "skirt": "#52293f", "skirt_pat": "stripe", "skirt2": "#633651", "hat": "lady", "hat_col": "#d8c296",
                "band": "#6d2a50", "band2": "#e8dcc8", "button": "#c9a15b", "hair": ["Hair_Buns"]},
    "maid": {"sex": "Female", "vest": "#37414a", "vest_pat": "plain", "skirt": "#3a3f45", "skirt_pat": "wool", "apron": "#d6cebb", "hat": "bonnet", "hat_col": "#d6cebb", "hair": ["Hair_Buns"], "shirt": "#8c97a0"},
    "widow": {"sex": "Female", "jacket": "#1b191d", "coat_pat": "wool", "vest": "#2a272b", "skirt": "#19171a", "skirt_pat": "wool", "shawl": "#5b5a5c", "hair": ["Hair_Buns"], "hat": "bonnet", "hat_col": "#1c1a1d", "shirt": "#6f6a66"},
    # phase 2: the apothecary, the church's clerk, the three who come to call (clothes of the 1860s, brushed too often), the night watchman and the man with the silver watch
    "healer": {"sex": "Female", "vest": "#24352f", "vest_pat": "tweed", "vest2": "#31463e", "skirt": "#3b3028", "skirt_pat": "wool", "apron": "#a99c80", "rolled": True, "shirt": "#b9ad92", "button": "#8d6f3c", "hair": ["Hair_Buns"]},
    "clerk": {"sex": "Male", "coat": "#17161a", "coat_pat": "wool", "lapel": "#121114", "vest": "#1b1a1d", "trousers": "#1c1b1e", "cravat": "#e2dccb", "shirt": "#d6cfbc", "hem": 0.50, "worn": True, "button": "#232024", "hair": ["Hair_SimpleParted"]},
    "thin": {"sex": "Male", "coat": "#2b3a34", "coat_pat": "herring", "coat2": "#34463f", "lapel": "#1d2824", "vest": "#7b6f55", "trousers": "#645b4b", "trouser_pat": "check", "trouser2": "#514937", "cravat": "#d8d0bb", "hem": 0.34, "double": True,
             "worn": True, "velvet": True, "button": "#6f6248", "hair": ["Hair_SimpleParted"]},
    "grey": {"sex": "Female", "jacket": "#63666b", "coat_pat": "wool", "lapel": "#4c4e53", "vest": "#8a8a88", "skirt": "#55585d", "skirt_pat": "stripe", "skirt2": "#616469", "shawl": "#83858a", "shirt": "#a9a69e", "button": "#9a9da2", "hair": ["Hair_Buns"]},
    "soldier": {"sex": "Male", "coat": "#5a2320", "coat_pat": "wool", "lapel": "#2a2a33", "vest": "#2a2a33", "trousers": "#2b2d36", "cravat": "#1b1b20", "hem": 0.52, "double": True, "worn": True, "velvet": True, "button": "#b99a55",
                "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "nightwatch": {"sex": "Male", "coat": "#232a35", "coat_pat": "wool", "lapel": "#1a2028", "vest": "#2f2b28", "trousers": "#24252a", "cravat": "", "shirt": "#c2b9a4", "hem": 0.40, "hat": "cap", "hat_col": "#1a1f27", "button": "#a98a4e", "hair": ["Hair_Buzzed"]},
    "silver": {"sex": "Male", "coat": "#121316", "coat_pat": "wool", "lapel": "#0d0d10", "vest": "#24262b", "trousers": "#17171a", "cravat": "#cfd2d4", "hem": 0.32, "double": True, "velvet": True, "hat": "top", "hat_col": "#0d0d0f", "band": "#3b3d42",
               "button": "#b9bdc2", "chain": True},
    # v4 test 3: the market quarter
    "boy": {"sex": "Male", "child": True, "rolled": True, "vest": "#4b3f31", "vest_pat": "tweed", "vest2": "#5b4d3b", "trousers": "#3a332b", "trouser_pat": "check", "trouser2": "#463d32", "cravat": "", "shirt": "#a89a80", "hat": "cap", "hat_col": "#44392c",
            "worn": True, "hair": ["Hair_SimpleParted"]},
    "grinder": {"sex": "Male", "jacket": "#5a2a22", "coat_pat": "wool", "lapel": "#3a1b17", "vest": "#2f4a40", "vest_pat": "stripe", "vest2": "#3d5f52", "trousers": "#2f2a26", "hat": "bowler", "hat_col": "#2a211a", "cravat": "#b9862f", "worn": True, "chain": True,
                "button": "#b08d4a", "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "flowers": {"sex": "Female", "vest": "#5a3440", "vest_pat": "tweed", "vest2": "#6b404d", "skirt": "#43503f", "skirt_pat": "stripe", "skirt2": "#4e5d49", "apron": "#cdbf9f", "shawl": "#7a3b36", "hat": "bonnet", "hat_col": "#a98a5a", "shirt": "#c9bda3", "hair": ["Hair_Buns"]},
    "baker": {"sex": "Male", "rolled": True, "vest": "#cfc6b2", "trousers": "#4a4640", "trouser_pat": "check", "trouser2": "#59544c", "apron": "#e2dac8", "hat": "cap", "hat_col": "#e6dfcf", "cravat": "", "shirt": "#ddd5c3", "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "washer": {"sex": "Female", "vest": "#3f4a55", "vest_pat": "plain", "skirt": "#5a4a3a", "skirt_pat": "wool", "apron": "#b8b09c", "rolled": True, "shawl": "#6e6a5a", "hat": "bonnet", "hat_col": "#c9c0aa", "shirt": "#9aa0a0", "hair": ["Hair_Buns"]},
    # v4 test 5: the new quarter
    "nurse": {"sex": "Female", "vest": "#8fa0ac", "vest_pat": "stripe", "vest2": "#a4b3bd", "skirt": "#7d8e9a", "skirt_pat": "stripe", "skirt2": "#8c9ca8", "apron": "#ece8dc", "hat": "bonnet", "hat_col": "#ece8dc", "shirt": "#dcd8ca", "hair": ["Hair_Buns"]},
    "doctor": {"sex": "Male", "coat": "#d5d0c0", "coat_pat": "plain", "lapel": "#c6c0ae", "vest": "#3a3a40", "trousers": "#2f2e33", "trouser_pat": "stripe", "trouser2": "#3b3a40", "cravat": "#23303c", "hem": 0.44, "chain": True, "button": "#b9b2a0", "hair": ["Hair_SimpleParted", "Hair_Beard"]},
    "chemist": {"sex": "Female", "vest": "#3b3540", "vest_pat": "tweed", "vest2": "#4a4350", "skirt": "#2c2a30", "skirt_pat": "wool", "apron": "#6b4a30", "rolled": True, "shirt": "#d2ccba", "button": "#8d6f3c", "hair": ["Hair_Buns"]},
    "librarian": {"sex": "Male", "jacket": "#4e3a2c", "coat_pat": "tweed", "coat2": "#5f4938", "lapel": "#3c2c20", "vest": "#5b6046", "vest_pat": "check", "vest2": "#6a7052", "trousers": "#38332e", "cravat": "#7a2b26", "chain": True, "worn": True, "button": "#8d6f3c", "hair": ["Hair_SimpleParted"]},
    "constable": {"sex": "Male", "coat": "#161d2c", "coat_pat": "wool", "lapel": "#121826", "vest": "#161d2c", "trousers": "#161a24", "cravat": "", "hem": 0.50, "double": True, "hat": "helmet", "hat_col": "#121826", "band": "#0c0f18", "button": "#c4c0b0", "band2": "#c9c6ba", "hair": ["Hair_Beard"]},
    "foundryman": {"sex": "Male", "rolled": True, "vest": "#3a3028", "vest_pat": "wool", "trousers": "#2a2624", "apron": "#5a3c26", "hat": "cap", "hat_col": "#2a2420", "cravat": "#8a2f22", "shirt": "#7c7466", "worn": True, "hair": ["Hair_Buzzed", "Hair_Beard"]},
}


def build(lib, pid, bodies):
    o = PEOPLE[pid]
    if "like" in o:
        o = dict(PEOPLE[o["like"]], **o)
    sex = o["sex"]
    who = (sex, bool(o.get("child")))
    if who not in bodies:
        bodies[who] = Body(lib, sex, who[1])
    b = bodies[who]
    if o.get("only") == "scarf":
        cl = Piece()
        scarf(b, cl, 0)
        write_glb(os.path.join(OUT, "scarf.glb"), b, [cloth_surface(cl)])
        return b, [cloth_surface(cl)], None
    sh = Sheet(o.get("px", 1024), abs(hash(pid)) % 1000 if False else sum(map(ord, pid)) % 997)
    cl, _, shown = dress(b, o, sh)
    sh.grime(0.55 if pid in ("vendor", "docker", "lamplighter") else 0.35)
    wear_and_tear(sh, o)
    sh.save(os.path.join(OUT, pid + ".webp"))
    # the skin that shows: head, neck, hands (and forearms when the sleeves are rolled)
    s = b.skin
    q = s["p"][s["f"]].mean(1)
    lim = 0.40 if o.get("rolled") else b.rest["hand_l"][0] - 0.045
    inside = shown(s["p"])[s["f"]].min(1) < 0.014          # what the neckline leaves bare, and a little under the edge
    keep = inside & (q[:, 1] > 1.30) & (np.abs(q[:, 0]) < 0.20) | (np.abs(q[:, 0]) > lim)
    under = np.clip((shown(s["p"]) - 0.001) / 0.008, 0, 1) * (s["p"][:, 1] > 1.30) * (np.abs(s["p"][:, 0]) < 0.24)
    sunk = dict(s, p=s["p"] - s["n"] * (under * 0.011)[:, None])          # under the cloth the skin sinks in, so it never peeps through
    surf = [pick(sunk, keep, "skin")]
    hair = []
    for p in b.parts:
        if p is s:
            continue
        if "Eyes" in p["mat"]:
            surf.append(pick(p, None, "eyes"))
        else:
            hair.append(pick(p, None, "hair"))
    for h in o.get("hair", ["Hair_SimpleParted"] if sex == "Male" else ["Hair_Buns"]):
        hp = hair_part(lib, h, b)
        if o.get("hat") in ("bowler", "top", "cap", "bonnet") and h != "Hair_Beard":     # under a hat the crown is pressed flat
            top = b.p[b.head > 0.9][:, 1].max()
            hp = dict(hp)
            pp = hp["p"].copy()
            pp[:, 1] = np.minimum(pp[:, 1], top + 0.002)
            hp["p"] = pp
        hair.append(pick(hp, None, "hair"))
    if o.get("locks"):
        lk = []
        long_locks(b, lk)
        lk[0]["uv"] = lk[0]["uv"]
        hair.append(pick(lk[0], None, "hair"))
        hair[-1]["c"][:, 0] = 1.0
    surf.append(merge(hair, "hair"))
    surf.append(cloth_surface(cl))
    if "like" not in o:
        write_glb(os.path.join(OUT, pid + ".glb"), b, surf)
    return b, surf, sh


def pick(s, keep, name):
    f = s["f"] if keep is None else s["f"][keep]
    v, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 3)
    r = {"name": name, "p": s["p"][v], "n": s["n"][v], "uv": s["uv"][v], "j": s["j"][v], "w": s["w"][v], "f": f}
    r["c"] = np.tile(np.array([0.0, 0, 0, 1]), (len(v), 1))
    r["t"] = tangents(r["p"], r["n"], r["uv"], f)
    return r


def merge(parts, name):
    n = 0
    fs = []
    for p in parts:
        fs.append(p["f"] + n)
        n += len(p["p"])
    r = {k: np.concatenate([p[k] for p in parts]) for k in ("p", "n", "uv", "j", "w", "c", "t")}
    r["f"], r["name"] = np.concatenate(fs), name
    return r


def cloth_surface(cl):
    p, f = np.concatenate(cl.p), np.concatenate(cl.f)
    # weld for the normals only, so the charts' seams do not show
    key = np.round(p, 5)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    n = np.zeros((inv.max() + 1, 3))
    a = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    for k in range(3):
        np.add.at(n, inv[f[:, k]], a)
    n = (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12))[inv]
    j, w = sparse(np.concatenate(cl.w))
    uv, uv2 = np.concatenate(cl.uv), np.concatenate(cl.uv2)
    return {"name": "cloth", "p": p, "n": n, "uv": uv, "uv2": uv2, "c": np.concatenate(cl.c), "j": j, "w": w, "f": f, "t": tangents(p, n, uv2 + uv * 1e-4, f)}


# ------------------------------------------------------------------ a quick look without Godot

def preview(jobs, path):
    W, H = 330, 560
    im = Image.new("RGB", (W * len(jobs), H * 2), (52, 56, 62))
    d = ImageDraw.Draw(im)
    for i, (pid, b, surf, sh) in enumerate(jobs):
        for row, yaw in enumerate((0.45, math.pi + 0.5)):
            tris = []
            for s in surf:
                p = s["p"]
                r = np.array([[math.cos(yaw), 0, -math.sin(yaw)], [0, 1, 0], [math.sin(yaw), 0, math.cos(yaw)]])
                q = p @ r.T
                f = s["f"]
                n = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
                back = n[:, 2] < 0
                nn = np.where(back[:, None], -n, n)
                li = 0.35 + 0.75 * np.clip(nn @ np.array([0.45, 0.6, 0.66]), 0, 1)
                if s["name"] == "cloth" and sh is not None:
                    c = s["uv"][f].mean(1)
                    px = np.clip((c * sh.px).astype(int), 0, sh.px - 1)
                    col = sh.col[px[:, 1], px[:, 0]]
                else:
                    col = np.tile({"skin": [0.85, 0.68, 0.58], "eyes": [0.95, 0.95, 0.95], "hair": [0.36, 0.17, 0.10], "cloth": [0.5, 0.5, 0.5]}[s["name"]], (len(f), 1))
                col = np.clip(col * li[:, None] * 1.25, 0, 1) ** (1 / 1.35)
                xy = np.stack([W * (i + 0.5) + q[..., 0] * 285, H * (row + 0.965) - q[..., 1] * 285], 1)
                keep = np.abs(p[f].mean(1)[:, 0]) < 0.62 + 9
                tris += [(z, xy[t].reshape(-1).tolist(), tuple((c_ * 255).astype(int))) for z, t, c_, k in zip(q[f].mean(1)[:, 2], f, col, keep) if k]
            tris.sort(key=lambda t: t[0])
            clip = (W * i, W * (i + 1))
            for _, xy, c in tris:
                if min(xy[0::2]) >= clip[0] and max(xy[0::2]) <= clip[1]:
                    d.polygon(xy, fill=c)
        d.text((W * i + 8, 8), pid, fill=(255, 255, 255))
    im.save(path, quality=88)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--lib", default="D:/dev/3d")
    ap.add_argument("--preview")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    bodies, jobs = {}, []
    for pid in a.ids or list(PEOPLE):
        b, surf, sh = build(a.lib, pid, bodies)
        print(pid, sum(len(s["f"]) for s in surf), "triangles", os.path.getsize(os.path.join(OUT, pid + (".webp" if "like" in PEOPLE[pid] else ".glb"))) // 1024, "KB")
        jobs.append((pid, b, surf, sh))
    if a.preview:
        preview(jobs, a.preview)


if __name__ == "__main__":
    sys.exit(main())
