"""Last Shift 3D (id last_shift2): dresses Quaternius' Universal Base Characters (CC0) in today's clothes.

    python tools/last_shift2_people.py [person ...] [--lib D:/dev/3d] [--preview out.jpg]

Built on the tailor of Turned 3D (tools/turned2_people.py: Body, shell, throat, loft, Sheet, write_glb).
Each person becomes games/last_shift2/people/<id>.glb (skin, eyes, hair, cloth) + <id>.webp (the painted
outfit: colour, bump in alpha). Pieces somebody puts on or loses (hi-vis vest, riot gear, hats) are little
.glb files of their own on the same bones ("only"). The infected wear the same clothes: the shader
(last_shift2_mats.gd) makes them pale, torn and bloody. Units: metres, y up, facing +z, rest pose = T.
"""
import argparse
import math
import os
import sys
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import turned2_people as P
from turned2_people import (SHEET, Body, Piece, Sheet, T, blob, boots, button, cloth_surface, cuffs, hair_part, lathe_hat, loft, merge, paint_front,
                            paint_lapels, paint_pockets, pick, rgb, ribbon, shell, smoothstep, surface_at, swatch, tails, throat, torso_faces, tube, upper, write_glb)

OUT = os.path.join(P.ROOT, "games", "last_shift2", "people")
TORSO, ARM, LEG, SKIRT = (0.0, 0.0, 1.0, 0.75), (1.0, 0.0, 0.6, 0.36), (0.0, 0.75, 1.0, 0.52), (0.0, 1.28, 1.6, 0.32)
SW = {"shirt": 0, "tie": 1, "shoes": 2, "hat": 3, "band": 4, "belt": 5, "metal": 6, "badge": 7, "dark": 8, "jacket": 9, "apron": 10, "white": 11, "glove": 12, "hi": 13, "silver": 14, "red": 15}

PEOPLE = {
    # the player: charcoal coveralls, black tee, rolled sleeves with reflective bands, gloves, tool belt, brown boots
    "nash": {"sex": "Male", "px": 2048, "top": "coverall", "shirt": "#3b3f47", "tee": "#141518", "trousers": "#3b3f47", "sleeve": "rolled", "shoes": "#4b3322", "belt": "#5a4028", "tools": True,
             "gloves": "#2f3238", "bands": True, "badge": True, "hair": ["Hair_SimpleParted"], "knees": True},
    "dwayne": {"sex": "Male", "top": "shirt", "shirt": "#2f3f6a", "trousers": "#1d2029", "sleeve": "short", "tie": "#14161c", "belt": "#141416", "duty": True, "badge": True, "patch": "#c9a24a", "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "guard": {"sex": "Male", "top": "shirt", "shirt": "#3a4a5e", "trousers": "#20242c", "sleeve": "long", "belt": "#141416", "duty": True, "badge": True, "patch": "#c9ccd3", "armor": "#1b1e25", "hat": "cap",
              "hat_col": "#1d222b", "hair": ["Hair_Buzzed"]},
    "shooter": {"sex": "Male", "top": "shirt", "shirt": "#6e2f2a", "pat": "check", "shirt2": "#2a2322", "jacket": "#7a5a3a", "jacket_pat": "tweed", "trousers": "#36435a", "sleeve": "long", "belt": "#2a1c14", "shoes": "#3a2818", "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "coworker": {"sex": "Male", "top": "polo", "shirt": "#4f8f5a", "trousers": "#2a2a32", "sleeve": "short", "belt": "#141416", "badge": True, "shoes": "#2a2622"},
    "tech": {"sex": "Male", "top": "coverall", "shirt": "#4a6486", "tee": "#c9ccd0", "trousers": "#4a6486", "sleeve": "long", "belt": "#3a2a1c", "tools": True, "bands": True, "badge": True, "knees": True, "hair": ["Hair_Buzzed"]},
    "cleaner": {"sex": "Female", "top": "tunic", "shirt": "#5a86b0", "trousers": "#2f4560", "sleeve": "short", "shoes": "#dcdcdc", "gloves": "#d8b52a", "hair": ["Hair_Buns"], "badge": True},
    "office": {"sex": "Male", "top": "shirt", "shirt": "#d5d9df", "trousers": "#30343d", "sleeve": "long", "tie": "#7a2230", "belt": "#1a1614", "badge": True, "shoes": "#1b1614"},
    "office2": {"sex": "Female", "top": "blouse", "shirt": "#b9505f", "trousers": "#2b2d36", "sleeve": "long", "belt": "#1a1614", "badge": True, "shoes": "#1b1614", "hair": ["Hair_Long"]},
    "office3": {"sex": "Female", "top": "blouse", "shirt": "#e4e2da", "jacket": "#4a3f63", "trousers": "#3c3a42", "sleeve": "long", "badge": True, "shoes": "#1b1614", "hair": ["Hair_Buns"]},
    "worker": {"sex": "Male", "top": "tee", "shirt": "#6b5a4a", "trousers": "#4a4a3c", "sleeve": "short", "belt": "#3a2a1c", "shoes": "#5a4028", "hair": ["Hair_Beard", "Hair_Buzzed"], "knees": True},
    "visitor": {"sex": "Male", "top": "tee", "shirt": "#c9c4b6", "jacket": "#8a4a2a", "trousers": "#31405a", "sleeve": "long", "shoes": "#d9d9d9"},
    "cook": {"sex": "Male", "top": "shirt", "shirt": "#e6e4dc", "trousers": "#3a3d45", "trouser_pat": "check", "trouser2": "#7a7d85", "sleeve": "rolled", "apron": "#d9d5c8", "shoes": "#1b1b1d", "hair": ["Hair_Buzzed", "Hair_Beard"]},
    "gary": {"sex": "Male", "top": "shirt", "shirt": "#dfe3ea", "vest": "#5b3aa8", "trousers": "#2b2d38", "sleeve": "long", "tie": "#c2202c", "belt": "#1a1614", "badge": True, "shoes": "#1b1614"},
    # pieces
    "hivis": {"sex": "Male", "only": "hivis"},
    "riot": {"sex": "Male", "only": "riot"},
    "hat_party": {"sex": "Male", "only": "party"},
    "hat_chef": {"sex": "Male", "only": "chef"},
}


def ring(b, cl, y0, y1, off, sw, rough=0.5, n=72, metal=0.0):
    """A belt or a band round the hips."""
    band = Piece()
    tails(b, band, y0, y1, 0.0, off, m=3, hold=1.0)
    cl.add(np.concatenate(band.p), swatch(sw, band.n), np.concatenate(band.uv2), [0, metal, rough, 1], np.concatenate(band.w), np.concatenate(band.f))


def box(b, cl, c, size, sw, bone, rough=0.6, metal=0.0, yaw=0.0):
    """A little box fixed to one bone (badge, pouch, radio)."""
    h = np.array(size) / 2
    q = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], "f8") * h
    R = np.array([[math.cos(yaw), 0, math.sin(yaw)], [0, 1, 0], [-math.sin(yaw), 0, math.cos(yaw)]])
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    p, f = [], []
    for k, fc in enumerate(faces):
        p += [q[i] for i in fc]
        f += [[k * 4, k * 4 + 1, k * 4 + 2], [k * 4, k * 4 + 2, k * 4 + 3]]
    p = np.array(p) @ R.T + np.array(c)
    w = np.zeros((24, b.nb))
    w[:, b.bi[bone]] = 1
    cl.add(p, swatch(sw, 24), p[:, :2], [0, metal, rough, 1], w, f)


def at_hip(b, ang, y, off):
    """A point on the belt line at an angle (0 = front)."""
    r, c = b.hull(y, b.arm < 0.3)
    t = np.linspace(0, 2 * math.pi, 73)
    rr = np.interp(ang % (2 * math.pi), t, np.append(r, r[0])) + off
    return [math.sin(ang) * rr, y, c[1] + math.cos(ang) * rr]


def gloves(b, cl, sw):
    c = b.p[b.f].mean(1)
    f = np.abs(c[:, 0]) > b.rest["hand_l"][0] - 0.035
    shell(b, cl, f, lambda p: 0.0035 + 0.004 * smoothstep(b.rest["hand_l"][0] + 0.01, b.rest["hand_l"][0] - 0.035, np.abs(p[:, 0])), rough=0.8, sw=sw, src=b.p)


def cap(b, cl, sw):
    """A baseball cap with its peak."""
    lathe_hat(b, cl, [(0.0, 0.030), (0.045, 0.028), (0.082, 0.010), (0.101, -0.022), (0.106, -0.060), (0.105, -0.075), (0.100, -0.075)], sw, tilt=-0.10, z=-0.004, rough=0.95)
    top = b.p[b.head > 0.9][:, 1].max()
    hz = b.rest["Head"][2] + 0.012
    t = np.linspace(-1.0, 1.0, 17)
    rows = []
    for r, h in ((0.098, -0.055), (0.135, -0.056), (0.172, -0.070), (0.174, -0.074), (0.135, -0.061), (0.098, -0.060)):
        rows.append(np.stack([np.sin(t) * r * 0.86, np.full_like(t, top + h) - 0.018 * t * t, hz + 0.010 + np.cos(t) * r * 1.10], 1))
    w = np.zeros((6, 17, b.nb))
    w[..., b.bi["Head"]] = 1
    loft(cl, np.array(rows), w, np.broadcast_to(swatch(sw, 1), (6, 17, 2)), np.zeros((6, 17, 2)), np.broadcast_to(np.array([0, 0, 0.9, 1.0]), (6, 17, 4)), closed=False)


def plate(b, cl, y0, y1, half, th, sw, rough=0.8, open_v=None):
    """A stiff vest over the chest and back (hi-vis, body armour)."""
    c = b.p[b.f].mean(1)
    fem = b.sex == "Female"
    low = 1.44 if fem else 1.485
    cut = throat(b, 0.110, low, open_v, half)
    f = upper(b, y0, half + 0.075)
    top = shell(b, cl, f, lambda p: th + 0.004 * smoothstep(y0 + 0.06, y0, p[:, 1]), rough=rough, cut=cut, sw=sw,
                band={"profile": [(0, 0), (0.004, 0.002), (0.0, -0.010)], "sw": sw, "rough": rough})
    return top


def hoop(b, cl, y, h, off, sw, rough=0.25, metal=0.0):
    """A reflective stripe round the chest."""
    n = 72
    t = np.linspace(0, 2 * math.pi, n + 1)
    rows, ws = [], []
    for k, yy in enumerate((y - h / 2, y + h / 2)):
        r, c = b.hull(yy, (b.arm < 0.35) & (np.abs(b.p[:, 0]) < 0.20))
        rr = np.append(r, r[0]) + off
        rows.append(np.stack([np.sin(t) * rr, np.full_like(t, yy), c[1] + np.cos(t) * rr], 1))
        w = np.zeros((n + 1, b.nb))
        a = float(smoothstep(1.10, 1.30, yy))
        w[:, b.bi["spine_01"]], w[:, b.bi["spine_02"]], w[:, b.bi["spine_03"]] = (1 - a) * 0.5, 0.5, a * 0.5
        ws.append(w)
    loft(cl, np.array(rows), np.array(ws), np.broadcast_to(swatch(sw, 1), (2, n + 1, 2)), np.zeros((2, n + 1, 2)), np.broadcast_to(np.array([0, metal, rough, 1.0]), (2, n + 1, 4)), closed=False, flip=True)


def dress(b, o, s):
    """Today's clothes: a top (tee, polo, shirt, blouse, tunic, coverall), trousers, shoes, and what goes over them."""
    cl = Piece()
    fem = b.sex == "Female"
    wrist, neck_y = b.rest["hand_l"][0], b.rest["neck_01"][1]
    cols = {"shirt": o["shirt"], "tie": o.get("tie", "#222222"), "shoes": o.get("shoes", "#1d1d20"), "hat": o.get("hat_col", "#222222"), "band": "#111111", "belt": o.get("belt", "#1a1614"), "metal": "#b9bdc4",
            "badge": "#f2f2ee", "dark": "#15161a", "jacket": o.get("jacket", o.get("vest", "#333333")), "apron": o.get("apron", "#dddddd"), "white": "#ececec", "glove": o.get("gloves", "#333333"), "hi": "#e2e23a", "silver": "#cfd6dc", "red": "#b3202a"}
    for k, i in SW.items():
        s.swatch(i, cols[k])
    kind = o["top"]
    tee = kind in ("tee",)
    # ---- the top
    s.fabric(TORSO, o["shirt"], o.get("pat", "plain"), o.get("shirt2"), folds=0.24)
    s.fabric(ARM, o["shirt"], o.get("pat", "plain"), o.get("shirt2"), folds=0.30, vert=False)
    sleeve = {"short": 0.335 if fem else 0.36, "rolled": 0.46, "long": wrist - 0.012}[o["sleeve"]]
    r0, low = (0.066, 1.462) if fem else (0.086, 1.500)
    if tee:
        cut, band = throat(b, r0 + 0.010, low - 0.012), {"profile": [(0, 0), (0.003, 0.004), (0.001, 0.010), (-0.004, 0.008)], "sw": SW["shirt"]}
    elif kind == "coverall":
        cut, band = throat(b, r0 + 0.008, low - 0.006, (1.36, 0.042)), {"profile": [(0, 0), (0.002, 0.020), (0.014, 0.026), (0.030, 0.006)], "sw": SW["shirt"], "y_min": 1.44}
    elif kind == "tunic":
        cut, band = throat(b, r0 + 0.006, low - 0.012, (1.375, 0.030)), {"profile": [(0, 0), (0.003, 0.003), (0.001, 0.008)], "sw": SW["white"]}
    elif fem:
        cut, band = throat(b, r0 + 0.002, low - 0.008, (1.36, 0.036)), {"profile": [(0, 0), (-0.002, 0.020), (0.010, 0.026), (0.028, 0.004)], "sw": SW["shirt"], "y_min": 1.42}
    else:
        op = None if o.get("tie") else (1.42, 0.026)
        cut, band = throat(b, r0, low, op), {"profile": [(0, 0), (-0.005, 0.018), (-0.006, 0.034), (0.003, 0.035), (0.016, 0.008)], "sw": SW["shirt"], "gap": 0.006, "y_min": 1.44}
    loose = 0.009 if tee else 0.012
    puff = lambda p: loose + 0.006 * smoothstep(0.22, 0.30, np.abs(p[:, 0])) * (1 - smoothstep(sleeve - 0.06, sleeve, np.abs(p[:, 0]))) + 0.008 * smoothstep(1.10, 0.96, p[:, 1]) * (np.abs(p[:, 0]) < 0.25)
    if kind == "coverall":           # the black tee in the opening
        shell(b, cl, upper(b, 1.24, 0.12), lambda p: 0.004 + 0 * p[:, 0], rough=0.9, sw=SW["dark"], cut=throat(b, r0 + 0.004, low - 0.010))
        s.swatch(SW["dark"], o.get("tee", "#15161a"))
    top = shell(b, cl, upper(b, 0.93, sleeve), puff, rough=0.90, cut=cut, band=band)
    cuffs(b, cl, sleeve - (0.045 if o["sleeve"] == "rolled" else 0.022), sleeve + 0.004, 0.016 if o["sleeve"] == "rolled" else 0.012, SW["shirt"], 0.9)
    if kind in ("shirt", "blouse", "coverall"):
        paint_front(s, 0.86, 1.46)
    if kind == "polo":
        paint_front(s, 1.34, 1.46)
    if kind in ("shirt", "coverall", "polo") and not fem:
        for m in ((1, -1) if kind != "polo" else (1,)):
            s.poly([T(m * 0.050, 1.345), T(m * 0.120, 1.345), T(m * 0.120, 1.260), T(m * 0.085, 1.248), T(m * 0.050, 1.260)], None, 1.03, 0.06, edge=0.004)
            s.line([T(m * 0.050, 1.325), T(m * 0.120, 1.325)], 0.002, 0.4, 0.06)
    for m in (1, -1):
        s.line([T(m * 0.25, 0.84), T(m * 0.25, 1.36)], 0.002, 0.35, 0.05)
    if o.get("patch"):               # a shoulder patch
        s.poly([(1.10, 0.150), (1.16, 0.150), (1.16, 0.205), (1.10, 0.205)], o["patch"], 1.0, 0.05, edge=0.004)
    if o.get("bands"):               # reflective tape on the sleeves
        for x in (1.02 + 0.40 - 0.14 - 0.02,):
            s.poly([(x, 0.0), (x + 0.030, 0.0), (x + 0.030, 0.36), (x, 0.36)], "#d9dfe4", 1.0, 0.04, edge=0.002)
    # ---- trousers and shoes
    s.fabric(LEG, o["trousers"], o.get("trouser_pat", "wool"), o.get("trouser2"), folds=0.40, vert=False)
    split = 1.000 if "belt" in o else 0.936          # the hips lie on the torso's chart: below the belt it is painted as trousers
    s.fabric((0.0, 1.56 - split, 1.0, 0.75 - (1.56 - split) - 0.002), o["trousers"], o.get("trouser_pat", "wool"), o.get("trouser2"), folds=0.20)
    c = b.p[b.f].mean(1)
    tf = (c[:, 1] < 1.02) & (c[:, 1] > 0.075) & (np.abs(c[:, 0]) < 0.35)
    shell(b, cl, tf, lambda p: 0.010 + 0.013 * smoothstep(0.95, 0.35, p[:, 1]) + 0.018 * smoothstep(0.25, 0.09, p[:, 1]), rough=0.92)
    # legs' chart: along x = 0.92 - y; the two legs share it. Bands and knee patches.
    if o.get("bands"):
        x = 0.92 - 0.36
        s.poly([(x, 0.76), (x + 0.040, 0.76), (x + 0.040, 1.26), (x, 1.26)], "#d9dfe4", 1.0, 0.04, edge=0.002)
    if o.get("knees"):
        x = 0.92 - 0.60
        s.poly([(x, 0.94), (x + 0.17, 0.94), (x + 0.17, 1.08), (x, 1.08)], None, 0.80, 0.08, edge=0.005)
    boots(b, cl, 0.17 if o["shoes"] != "#d9d9d9" and "shoes" in o and not fem else 0.12, SW["shoes"]) if "shoes" in o else boots(b, cl, 0.17, SW["shoes"])
    # ---- belt, tools, badge
    over = "jacket" in o
    if "belt" in o:
        ring(b, cl, 1.030, 0.985, 0.022, SW["belt"], 0.55)
        z = at_hip(b, 0.0, 1.007, 0.024)
        box(b, cl, z, (0.045, 0.036, 0.008), SW["metal"], "pelvis", 0.3, 1.0)
    if o.get("tools"):
        for a, sz, y in ((1.35, (0.040, 0.13, 0.085), 0.955), (-1.45, (0.045, 0.15, 0.10), 0.945), (2.35, (0.05, 0.10, 0.07), 0.96), (-2.4, (0.04, 0.09, 0.07), 0.965)):
            p = at_hip(b, a, y, 0.045)
            box(b, cl, p, sz, SW["belt"], "pelvis", 0.7, 0.0, a - math.pi / 2)
        p = at_hip(b, 1.35, 1.03, 0.045)
        for k, (dx, sw) in enumerate(((0.0, SW["red"]), (0.022, SW["metal"]), (-0.022, SW["hi"]))):
            tube(b, cl, [[p[0], p[1] - 0.06, p[2] + dx], [p[0], p[1] + 0.035, p[2] + dx]], 0.008, sw, "pelvis", w=np.tile(np.eye(b.nb)[b.bi["pelvis"]], (2, 1)), seg=6, rough=0.4)
    if o.get("duty"):
        for a, sz, y in ((1.5, (0.030, 0.12, 0.05), 0.965), (-1.5, (0.040, 0.16, 0.06), 0.945), (0.75, (0.045, 0.06, 0.03), 1.0), (-0.75, (0.045, 0.06, 0.03), 1.0)):
            box(b, cl, at_hip(b, a, y, 0.040), sz, SW["dark"], "pelvis", 0.55, 0.0, a - (math.pi / 2 if abs(a) > 1 else 0))
    if o.get("gloves"):
        gloves(b, cl, SW["glove"])
    # ---- over it
    if o.get("vest"):                # a knitted sleeveless pullover
        s.fabric((1.02, 0.37, 0.30, 0.37), o["vest"], "plain", folds=0.05)
        half, v = 0.186, 1.33
        f = upper(b, 0.95, half + 0.075)
        top = shell(b, cl, f, lambda p: 0.019 + 0.005 * smoothstep(1.02, 0.95, p[:, 1]), rough=0.95, sw=SW["jacket"], cut=throat(b, 0.104, 1.49, (v, 0.012 + (1.49 - v) * 0.36), half),
                    band={"profile": [(0, 0), (0.003, 0.004), (0.0, -0.008)], "sw": SW["jacket"], "rough": 0.95})
    if over:
        c1 = o["jacket"]
        y_open = 1.12
        # the jacket's own cloth: the torso and arm charts belong to it (the shirt keeps only its front, which is one swatch)
        s.fabric(TORSO, c1, o.get("jacket_pat", "wool"), None, folds=0.18)
        s.fabric(ARM, c1, o.get("jacket_pat", "wool"), None, folds=0.30, vert=False)
        paint_pockets(s, 1.06, 0.115, 0.09)
        for m in (1, -1):
            s.line([T(m * 0.030, 0.84), T(m * 0.050, 1.45)], 0.004, 0.5, 0.12)
        cl.p, cl.uv, cl.uv2, cl.c, cl.w, cl.f, cl.n = [], [], [], [], [], [], 0
        shell(b, cl, upper(b, 1.02, 0.17), lambda p: 0.008 + 0 * p[:, 0], rough=0.9, sw=SW["shirt"], cut=cut, band=band)
        shell(b, cl, tf, lambda p: 0.010 + 0.013 * smoothstep(0.95, 0.35, p[:, 1]) + 0.018 * smoothstep(0.25, 0.09, p[:, 1]), rough=0.92)
        shell(b, cl, (c[:, 1] > 0.93) & (c[:, 1] < 1.10) & (np.abs(c[:, 0]) < 0.25), lambda p: 0.013 + 0 * p[:, 0], rough=0.9, sw=SW["shirt"])
        boots(b, cl, 0.12, SW["shoes"])
        top = shell(b, cl, upper(b, 0.99, wrist - 0.018), lambda p: 0.024 + 0.004 * smoothstep(0.50, 0.60, np.abs(p[:, 0])), rough=0.93,
                    cut=throat(b, r0 + 0.014, low - 0.006, (1.02, 0.055 + 0.02)), band={"y_min": 1.40, "profile": [(0, -0.004), (-0.002, 0.020), (0.008, 0.030), (0.026, 0.024), (0.040, -0.004)], "sw": SW["jacket"], "rough": 0.93})
        tl = Piece()
        tails(b, tl, 1.055, 0.90, 0.012, 0.030, gap=0.42, m=6)
        cl.add(np.concatenate(tl.p), swatch(SW["jacket"], tl.n), np.concatenate(tl.uv2), np.concatenate(tl.c) * [0.3, 1, 1, 1], np.concatenate(tl.w), np.concatenate(tl.f))
        cuffs(b, cl, wrist - 0.045, wrist - 0.010, 0.026, SW["jacket"], 0.93)
    if o.get("armor"):
        s.swatch(SW["jacket"], o["armor"])
        top = plate(b, cl, 1.03, 1.5, 0.165, 0.030, SW["jacket"], 0.85)
        for y in (1.10, 1.17):
            for x in (-0.075, 0.0, 0.075):
                box(b, cl, [x, y, surface_at(top, b, x, y) + 0.012], (0.062, 0.058, 0.026), SW["dark"], "spine_01" if y < 1.15 else "spine_02", 0.8)
        z = surface_at(top, b, 0.0, 1.32)
        box(b, cl, [0.0, 1.325, z + 0.010], (0.11, 0.040, 0.012), SW["silver"], "spine_03", 0.35)
    if o.get("tie"):
        k = np.linspace(0, 1, 10)
        w = np.zeros((10, b.nb))
        a = smoothstep(1.30, 1.15, neck_y - 0.33 * k)
        w[:, b.bi["spine_03"]], w[:, b.bi["spine_02"]] = 1 - a, a
        y = neck_y - 0.014 - (0.20 if o.get("vest") else 0.36) * k
        zz = np.array([surface_at(b.sm + b.n * 0.013, b, 0.0, yy) for yy in y]) + 0.004
        zz[0] = max(zz[0], b.rest["neck_01"][2] + 0.074)
        path = np.stack([0 * k, y, zz], 1)
        t = np.array([0.014, 0.017, 0.019, 0.022, 0.025, 0.028, 0.030, 0.032, 0.030, 0.004])
        rows = np.stack([path + np.array([m, 0, 0])[None] * t[:, None] + np.array([0, 0, dz]) for m, dz in ((-1, 0), (0, 0.006), (1, 0))], 1)
        loft(cl, rows, np.repeat(w[:, None], 3, 1), np.broadcast_to(swatch(SW["tie"], 1), (10, 3, 2)), np.zeros((10, 3, 2)), np.broadcast_to(np.array([0.1, 0, 0.55, 1.0]), (10, 3, 4)), closed=False)
        blob(b, cl, np.array([0.0, neck_y - 0.008, zz[0] + 0.004]), 0.016, SW["tie"], "spine_03")
    if o.get("badge") and not o.get("armor"):
        x, y = (0.085, 1.285) if not over else (0.105, 1.22)
        z = surface_at(top, b, x, y)
        box(b, cl, [x, y, z + 0.004], (0.052, 0.074, 0.004), SW["badge"], "spine_03", 0.3, 0.0, 0.18)
        box(b, cl, [x, y + 0.010, z + 0.0068], (0.030, 0.034, 0.001), SW["dark"], "spine_03", 0.4, 0.0, 0.18)
    if o.get("apron"):
        tl = Piece()
        tails(b, tl, 1.02, 0.50, 0.03, 0.030, front_only=True, m=11, n=32)
        cl.add(np.concatenate(tl.p), swatch(SW["apron"], tl.n), np.concatenate(tl.uv2), np.concatenate(tl.c), np.concatenate(tl.w), np.concatenate(tl.f))
        shell(b, cl, torso_faces(b, 0.99, 0.125, 1.38) & (c[:, 2] > 0.02), lambda p: 0.025 + 0 * p[:, 0], rough=0.9, sw=SW["apron"], snap=P.vee(9.0, 0, 0, 1.372, None, 0.118))
    if o.get("hat") == "cap":
        cap(b, cl, SW["hat"])
    return cl, cut


def piece(b, what):
    """Something worn over the clothes: -> Piece, Sheet."""
    cl, s = Piece(), Sheet(256, 3)
    for k, c in (("hi", "#d8e02c"), ("silver", "#d5dce2"), ("dark", "#1c2430"), ("band", "#2a3448"), ("white", "#eeece6"), ("jacket", "#6a3fd6"), ("red", "#e8b52a"), ("tie", "#e2482c"), ("metal", "#3b4660")):
        s.swatch(SW[k], c)
    if what == "hivis":
        plate(b, cl, 0.97, 1.5, 0.186, 0.030, SW["hi"], 0.8, (1.10, 0.10))
        for y in (1.06, 1.20):
            hoop(b, cl, y, 0.045, 0.033, SW["silver"], 0.2)
    elif what == "riot":
        plate(b, cl, 0.97, 1.5, 0.190, 0.042, SW["dark"], 0.55)
        for y in (1.05, 1.13, 1.21):
            hoop(b, cl, y, 0.055, 0.046, SW["band"], 0.45)
        for sx in (1, -1):           # shoulder and forearm guards
            blob(b, cl, np.array([sx * 0.215, b.rest["upperarm_l"][1] + 0.035, b.rest["upperarm_l"][2]]), 0.075, SW["metal"], "upperarm_l" if sx > 0 else "upperarm_r", 12)
        cuffs(b, cl, 0.47, 0.66, 0.026, SW["metal"], 0.5)
        lathe_hat(b, cl, [(0.0, 0.040), (0.060, 0.036), (0.105, 0.010), (0.124, -0.035), (0.128, -0.085), (0.124, -0.125), (0.112, -0.128)], SW["band"], tilt=-0.08, z=-0.006, rough=0.35, oval=1.14)
    elif what == "party":
        lathe_hat(b, cl, [(0.0, 0.215), (0.004, 0.213), (0.022, 0.150), (0.0235, 0.149), (0.044, 0.085), (0.0455, 0.084), (0.074, 0.000), (0.076, -0.006), (0.070, -0.004)], SW["jacket"], tilt=-0.12, oval=1.0, rough=0.4, n=24,
                  band=(0.084, 0.1495, SW["red"], 0.0, 0.0456))
        top = b.p[b.head > 0.9][:, 1].max()
        blob(b, cl, np.array([0.0, top + 0.215, b.rest["Head"][2] - 0.012]), 0.020, SW["tie"], "Head")
    elif what == "chef":
        lathe_hat(b, cl, [(0.0, 0.150), (0.060, 0.155), (0.110, 0.140), (0.135, 0.105), (0.128, 0.065), (0.105, 0.040), (0.103, 0.036), (0.104, -0.045), (0.100, -0.045)], SW["white"], tilt=-0.12, oval=1.12, uneven=0.07, rough=0.95, n=40)
    return cl, s


def build(lib, pid, bodies):
    o = PEOPLE[pid]
    if o["sex"] not in bodies:
        bodies[o["sex"]] = Body(lib, o["sex"])
    b = bodies[o["sex"]]
    if "only" in o:
        cl, s = piece(b, o["only"])
        s.save(os.path.join(OUT, pid + ".webp"))
        surf = [cloth_surface(cl)]
        write_glb(os.path.join(OUT, pid + ".glb"), b, surf)
        return b, surf, s
    s = Sheet(o.get("px", 1024), sum(map(ord, pid)) % 997)
    cl, shown = dress(b, o, s)
    s.grime(0.5 if pid in ("nash", "tech", "worker", "cook") else 0.18, "#3a342c")
    s.save(os.path.join(OUT, pid + ".webp"))
    sk = b.skin
    q = sk["p"][sk["f"]].mean(1)
    lim = {"short": 0.30, "rolled": 0.41, "long": b.rest["hand_l"][0] - 0.045}[o["sleeve"]]
    far = b.rest["hand_l"][0] + 0.0 if o.get("gloves") else 9.0
    inside = shown(sk["p"])[sk["f"]].min(1) < 0.014
    keep = inside & (q[:, 1] > 1.28) & (np.abs(q[:, 0]) < 0.20) | (np.abs(q[:, 0]) > lim) & (np.abs(q[:, 0]) < far)
    under = np.clip((shown(sk["p"]) - 0.001) / 0.008, 0, 1) * (sk["p"][:, 1] > 1.28) * (np.abs(sk["p"][:, 0]) < 0.24)
    sunk = dict(sk, p=sk["p"] - sk["n"] * (under * 0.011)[:, None])
    surf, hair = [pick(sunk, keep, "skin")], []
    for p in b.parts:
        if p is sk:
            continue
        (surf if "Eyes" in p["mat"] else hair).append(pick(p, None, "eyes" if "Eyes" in p["mat"] else "hair"))
    for h in o.get("hair", ["Hair_SimpleParted"] if o["sex"] == "Male" else ["Hair_Buns"]):
        hp = hair_part(lib, h, b)
        if o.get("hat") and h != "Hair_Beard":
            top = b.p[b.head > 0.9][:, 1].max()
            hp = dict(hp, p=np.minimum(hp["p"], [9, top + 0.002, 9]))
        hair.append(pick(hp, None, "hair"))
    surf += [merge(hair, "hair"), cloth_surface(cl)]
    write_glb(os.path.join(OUT, pid + ".glb"), b, surf)
    return b, surf, s


def job(a):
    lib, ids = a
    bodies = {}
    out = []
    for pid in ids:
        b, surf, sh = build(lib, pid, bodies)
        print(pid, sum(len(s["f"]) for s in surf), "triangles", os.path.getsize(os.path.join(OUT, pid + ".glb")) // 1024, "KB", flush=True)
        out.append((pid, None, [{k: s[k] for k in ("name", "p", "uv", "f")} for s in surf], sh))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--lib", default="D:/dev/3d")
    ap.add_argument("--preview")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    ids = sorted(a.ids or list(PEOPLE), key=lambda i: PEOPLE[i]["sex"])
    n = min(3, len(ids))
    with Pool(n) as pool:
        got = sum(pool.map(job, [(a.lib, ids[k::n]) for k in range(n)]), [])
    if a.preview:
        P.preview(got, a.preview)


if __name__ == "__main__":
    sys.exit(main())
