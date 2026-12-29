"""Red Mist (id red_mist): dresses Quaternius' Universal Base Characters (CC0) as guards, officers and workers.

    python tools/red_mist_people.py [person ...] [--lib D:/dev/3d] [--preview out.jpg]

Built on the tailors of Turned 3D and Last Shift 3D (tools/turned2_people.py, tools/last_shift2_people.py).
Each person becomes games/red_mist/people/<id>.glb (skin, eyes, hair, cloth) + <id>.webp (the painted outfit:
colour, bump in alpha). The guards' camouflage is painted in greys: the game dyes it for each place (snow, sand,
forest, night). Head gear is a little .glb of its own on the same bones. Units: metres, y up, facing +z, rest pose = T.
"""
import argparse
import os
import sys
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import last_shift2_people as L
import turned2_people as P
from last_shift2_people import SW, box, hoop, plate
from turned2_people import Piece, Sheet, blob, fbm, lathe_hat, surface_at, tube

OUT = os.path.join(P.ROOT, "games", "red_mist", "people")
L.OUT = OUT

L.PEOPLE.clear()
L.PEOPLE.update({
    "guard": {"sex": "Male", "top": "shirt", "shirt": "#8c8c88", "trousers": "#86867f", "sleeve": "long", "belt": "#4a4a46", "duty": True, "shoes": "#3a3836", "gloves": "#3c3c3a",
              "armor": "#6a6a64", "camo": True, "knees": True, "hat": "press", "hair": ["Hair_Buzzed"], "tall_pack": True},
    "scout": {"sex": "Male", "top": "shirt", "shirt": "#8c8c88", "trousers": "#7a7a74", "sleeve": "rolled", "belt": "#4a4a46", "duty": True, "shoes": "#3a3836",
              "camo": True, "knees": True, "hat": "press", "hair": ["Hair_Buzzed", "Hair_Beard"], "rig": True},
    "officer": {"sex": "Male", "top": "shirt", "shirt": "#d8d4c4", "jacket": "#2c2f36", "trousers": "#24262b", "sleeve": "long", "tie": "#1b1c1f", "belt": "#1a1614", "shoes": "#15130f", "gloves": "#1c1a18",
                "hat": "press", "hair": ["Hair_Buzzed"], "band_red": True},
    "worker": {"sex": "Male", "top": "shirt", "shirt": "#53677f", "trousers": "#3a4152", "sleeve": "rolled", "belt": "#3a2a1c", "shoes": "#5a4028", "tools": True, "knees": True, "bands": True,
               "hivis": True, "hat": "press", "hair": ["Hair_Buzzed"]},
    "helmet": {"sex": "Male", "only": "helmet"},
    "beanie": {"sex": "Male", "only": "beanie"},
    "boonie": {"sex": "Male", "only": "boonie"},
    "beret": {"sex": "Male", "only": "beret"},
    "hardhat": {"sex": "Male", "only": "hardhat"},
    "scarf": {"sex": "Male", "only": "scarf"},
})

_dress = L.dress


def camo(s):
    """Blotches in four greys over everything woven (the trousers, the shirt, the sleeves)."""
    px = s.px
    a, b, c = fbm((px, px), 41, 4, 9, (1.0, 1.5)), fbm((px, px), 42, 4, 12, (1.0, 1.4)), fbm((px, px), 43, 4, 15)
    k = np.ones((px, px))
    k = np.where(a > 0.56, 0.62, k)
    k = np.where(b > 0.60, 0.36, k)
    k = np.where(c > 0.64, 1.28, k)
    m = np.zeros((px, px))
    for area in (L.TORSO, L.ARM, L.LEG):
        m[s.rect(*area)] = 1.0
    s.col *= (1 + (k - 1) * m)[..., None]


def dress(b, o, s):
    cl, cut = _dress(b, o, s)
    if o.get("camo"):
        camo(s)
    top = b.sm + b.n * (0.046 if o.get("armor") else (0.030 if o.get("jacket") else 0.018))
    if o.get("tall_pack"):           # a pack on the back, a radio, shoulder pads
        for y, h, d in ((1.30, 0.26, 0.12), (1.10, 0.14, 0.10)):
            z = surface_at(top, b, 0.0, y, False)
            box(b, cl, [0.0, y, z - d * 0.45], (0.27, h, d), SW["jacket"], "spine_02", 0.95)
        for x in (-0.075, 0.075):
            z = surface_at(top, b, x, 1.20, False)
            box(b, cl, [x, 1.225, z - 0.125], (0.07, 0.10, 0.04), SW["dark"], "spine_02", 0.95)
        tube(b, cl, [[0.10, 1.42, -0.17], [0.11, 1.62, -0.19], [0.12, 1.86, -0.20]], 0.004, SW["dark"], "spine_03", w=np.tile(np.eye(b.nb)[b.bi["spine_03"]], (3, 1)), seg=5, rough=0.5)
        for sx in (1, -1):
            blob(b, cl, np.array([sx * 0.205, b.rest["upperarm_l"][1] + 0.030, b.rest["upperarm_l"][2]]), 0.068, SW["jacket"], "upperarm_l" if sx > 0 else "upperarm_r", 10)
    if o.get("rig"):                 # a chest rig over the shirt
        s.swatch(SW["jacket"], "#5a5a52")
        for x in (-0.105, -0.035, 0.035, 0.105):
            z = surface_at(top, b, x, 1.17)
            box(b, cl, [x, 1.17, z + 0.016], (0.062, 0.13, 0.034), SW["jacket"], "spine_02", 0.95)
            box(b, cl, [x, 1.225, z + 0.034], (0.056, 0.036, 0.008), SW["dark"], "spine_02", 0.95)
        hoop(b, cl, 1.17, 0.05, 0.016, SW["jacket"], 0.95)
        for sx in (1, -1):
            pts = [[sx * 0.09, y, surface_at(top, b, sx * 0.09, y) + 0.008] for y in (1.22, 1.32, 1.42)]
            tube(b, cl, pts, 0.017, SW["jacket"], "spine_03", w=np.tile(np.eye(b.nb)[b.bi["spine_03"]], (3, 1)), squash=0.35, seg=6)
    if o.get("hivis"):
        s.swatch(SW["hi"], "#e8a21c")
        plate(b, cl, 0.97, 1.5, 0.186, 0.026, SW["hi"], 0.8, (1.10, 0.10))
        for y in (1.06, 1.20):
            hoop(b, cl, y, 0.045, 0.030, SW["silver"], 0.2)
    if o.get("band_red"):            # the officer: red shoulder boards (with the red beret: seen from far off). No armband: it looked like a real old uniform.
        s.swatch(SW["red"], "#c4161c")
        for sx in (1, -1):
            box(b, cl, [sx * 0.150, 1.485, -0.005], (0.11, 0.014, 0.05), SW["red"], "clavicle_l" if sx > 0 else "clavicle_r", 0.6)
        for x, y in ((0.085, 1.27), (0.085, 1.245), (0.115, 1.27)):
            z = surface_at(top, b, x, y)
            box(b, cl, [x, y, z + 0.004], (0.026, 0.012, 0.005), SW["metal"], "spine_03", 0.3, 0.9)
    return cl, cut


def piece(b, what):
    cl, s = Piece(), Sheet(256, 5)
    for k, c in (("jacket", "#8a8a84"), ("dark", "#33332f"), ("belt", "#565650"), ("metal", "#2a3038"), ("red", "#c4161c"), ("hi", "#f0b429"), ("white", "#e8e6e0")):
        s.swatch(SW[k], c)
    hz = b.rest["Head"][2]
    top = b.p[b.head > 0.9][:, 1].max()
    if what == "helmet":
        lathe_hat(b, cl, [(0.0, 0.036), (0.050, 0.032), (0.092, 0.012), (0.116, -0.022), (0.126, -0.066), (0.130, -0.104), (0.134, -0.112), (0.126, -0.114), (0.120, -0.090)], SW["jacket"], tilt=-0.08, z=-0.006, rough=0.9, oval=1.16)
        lathe_hat(b, cl, [(0.1285, -0.066), (0.1335, -0.070), (0.1335, -0.092), (0.1300, -0.096)], SW["dark"], tilt=-0.08, z=-0.006, rough=0.9, oval=1.16)
        for sx in (-1, 1):           # goggles pushed up on the front
            box(b, cl, [sx * 0.036, top - 0.038, hz + 0.150], (0.062, 0.042, 0.026), SW["metal"], "Head", 0.15, 0.2, sx * 0.30)
        for sx in (-1, 1):           # ear pieces and the strap
            box(b, cl, [sx * 0.098, top - 0.155, hz + 0.005], (0.030, 0.070, 0.050), SW["dark"], "Head", 0.6)
    elif what == "beanie":
        lathe_hat(b, cl, [(0.0, 0.026), (0.045, 0.022), (0.082, 0.004), (0.103, -0.030), (0.110, -0.070), (0.116, -0.072), (0.117, -0.108), (0.108, -0.110)], SW["jacket"], tilt=-0.12, z=-0.004, rough=1.0, uneven=0.04)
    elif what == "boonie":
        lathe_hat(b, cl, [(0.0, 0.034), (0.070, 0.030), (0.096, 0.016), (0.104, -0.030), (0.108, -0.066), (0.150, -0.078), (0.192, -0.098), (0.194, -0.104), (0.150, -0.086), (0.106, -0.076)], SW["jacket"], tilt=-0.06, z=-0.002, rough=1.0, uneven=0.10)
        lathe_hat(b, cl, [(0.105, -0.040), (0.110, -0.043), (0.111, -0.062), (0.107, -0.066)], SW["dark"], tilt=-0.06, z=-0.002, rough=0.9)
    elif what == "beret":
        lathe_hat(b, cl, [(0.0, 0.030), (0.080, 0.026), (0.122, 0.004), (0.130, -0.018), (0.112, -0.044), (0.104, -0.052), (0.105, -0.078), (0.100, -0.080)], SW["red"], tilt=-0.10, z=-0.006, rough=1.0, uneven=0.12)
    elif what == "hardhat":
        lathe_hat(b, cl, [(0.0, 0.050), (0.055, 0.046), (0.098, 0.022), (0.118, -0.018), (0.124, -0.050), (0.146, -0.056), (0.147, -0.062), (0.122, -0.062)], SW["hi"], tilt=-0.06, z=0.0, rough=0.3, oval=1.16)
        box(b, cl, [0.0, top + 0.040, hz + 0.0], (0.028, 0.026, 0.17), SW["hi"], "Head", 0.3)
    elif what == "scarf":            # a desert cloth round the head and neck, a face left free
        lathe_hat(b, cl, [(0.0, 0.030), (0.060, 0.026), (0.100, 0.004), (0.114, -0.040), (0.116, -0.064), (0.108, -0.068)], SW["jacket"], tilt=-0.10, z=-0.006, rough=1.0, uneven=0.10)
        P.scarf(b, cl, SW["jacket"])
    return cl, s


L.dress = dress
L.piece = piece


def pictures():
    """The base characters' own skin, eyes and hair, shrunk; and an .import file beside every picture (mip levels made,
    see-through pixels left alone: the alpha of a clothes sheet is its bump map)."""
    import last_shift2_skins as S
    from PIL import Image
    tex = os.path.join(OUT, "tex")
    os.makedirs(tex, exist_ok=True)
    for name in ("skin_m", "skin_m_n", "eye", "hair1", "hair1_n"):
        src, px, q = S.WANT[name]
        im = Image.open(S.LIB / (src + ".png")).convert("RGB")
        px = min(px, 512)
        im.resize((px, px), Image.LANCZOS).save(os.path.join(tex, name + ".webp"), quality=q, method=4)
    for d in (OUT, tex):
        for f in os.listdir(d):
            if f.endswith(".webp") and not os.path.exists(os.path.join(d, f + ".import")):
                rel = os.path.relpath(os.path.join(d, f), P.ROOT).replace(os.sep, "/")
                with open(os.path.join(d, f + ".import"), "w", encoding="utf-8", newline="\n") as o:
                    o.write(S.IMPORT.format(path=rel, q=0.88, fix="false"))


def job(a):
    lib, ids = a
    bodies, out = {}, []
    for pid in ids:
        b, surf, sh = L.build(lib, pid, bodies)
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
    ids = a.ids or list(L.PEOPLE)
    n = min(3, len(ids))
    with Pool(n) as pool:
        got = sum(pool.map(job, [(a.lib, ids[k::n]) for k in range(n)]), [])
    pictures()
    if a.preview:
        P.preview(sorted(got, key=lambda g: ids.index(g[0])), a.preview)


if __name__ == "__main__":
    sys.exit(main())
