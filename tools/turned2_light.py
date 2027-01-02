"""Turned (3D, id turned2): works out the light of every place in advance (games/turned2/light/<place>.bin).

    python tools/turned2_light.py [place ...] [--quick] [--threads 2] [--sheet out.jpg]

Run it again whenever walls, lamps or furniture of a place change (turned2_town.gd, turned2_rooms.gd, turned2_act2_rooms.gd,
turned2_kit.gd) or a surface gets another colour; tools/test_turned2.gd says when a place has moved on (it keeps a fingerprint).
1. tools/turned2_light_dump.gd (headless Godot) writes the triangles and the lamps, 2. tools/turned2_light.cs traces them (compiled
with the C# compiler that comes with Windows, so nothing has to be installed), 3. this packs the result.

A file: "T2L1", u16 nx ny nz, u16 hx hy hz (the half grid), f32 lo x y z, f32 cell, f32 brightest L, S, B, u32 fingerprint, then five times
u32 length + a lossless webp picture, slices along y stacked from top to bottom:
  1 L colour, L x | 2 S colour, L y | 3 S xyz, L z   on the full grid      4 B colour, B x | 5 B y, B z   on the half grid
Colours are square roots of value / brightest; x y z are (r1 / brightness of r0) / 2 + 0.5. How the shader reads it: turned2_mats.gd VOLUME.
"""
import argparse
import io
import json
import os
import struct
import subprocess
import sys
import tempfile
import time

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
OUT = os.path.join(ROOT, "games", "turned2", "light")
TMP = os.path.join(tempfile.gettempdir(), "turned2_light")
CSC = r"C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
PLACES = ["street", "works", "house", "bar", "cigar_shop", "bakery", "harbor", "night_road", "priest_house", "greenhouse", "apothecary", "church",
          "library", "institute", "sanatorium", "mill", "hunter_home", "vampires", "research", "devotees", "home_a", "home_b", "home_c",
          "hill", "rail", "sewer", "crypt", "shut_house", "sleeper", "loft"]
CELL = {"street": 0.6, "works": 0.6, "hill": 0.6, "rail": 0.6, "sewer": 0.6, "harbor": 0.5, "night_road": 0.6, "greenhouse": 0.25, "priest_house": 0.16, "apothecary": 0.16, "church": 0.30, "library": 0.25, "mill": 0.28, "sanatorium": 0.24}      # metres between two points; rooms 0.2
BOX = {"street": [(-55, -0.9, -23), (138, 13, 71)], "works": [(2, -0.9, 27), (118, 13, 96)], "hill": [(-96, -0.9, -99), (102, 13, -13)],
       "rail": [(-122, -0.9, 17), (-2, 13, 151)], "sewer": [(-94.5, -0.9, -92), (152, 5, 148.5)], "harbor": [(-17, -1.6, -17), (117, 9, 12)], "night_road": [(-18, -2.4, -15), (None, 10, 16)]}
REACH = 1.30          # a lamp's light is followed this much further than the real lamp reaches: it ends softly


def albedo():
    """The mean colour of every surface layer, linear."""
    f = open(os.path.join(ROOT, "games", "turned2", "tex", "surfaces.pak"), "rb")
    n = struct.unpack("<I", f.read(4))[0]
    ln = struct.unpack("<%dI" % n, f.read(4 * n))
    out = []
    for i, k in enumerate(ln):
        d = f.read(k)
        if i % 2 == 0:
            a = np.asarray(Image.open(io.BytesIO(d)).convert("RGB").reduce(8), dtype="f4") / 255
            out.append(np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).mean((0, 1)))
    return out


def webp(a):
    f = io.BytesIO()
    a = np.ascontiguousarray(a)
    if a.shape[2] == 2:
        a = np.dstack([a, np.zeros_like(a[..., :1])])
    Image.fromarray(a).save(f, "webp", lossless=True, quality=60, method=4, exact=True)
    return f.getvalue()


def code(r0, r1, top):
    lum = r0 @ np.array([0.3, 0.55, 0.15], "f4")
    k = r1 / np.maximum(lum, 1e-7)[..., None]
    k /= np.maximum(1.0, np.linalg.norm(k, axis=-1, keepdims=True))
    k *= np.minimum(1.0, lum / 2e-4)[..., None]
    c = np.sqrt(np.clip(r0 / top, 0, 1))
    u = lambda v: (np.clip(v, 0, 1) * 255 + 0.5).astype("u1")
    return u(c), u(k * 0.5 + 0.5)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("places", nargs="*")
    ap.add_argument("--quick", action="store_true", help="fewer rays, for a first look")
    ap.add_argument("--threads", type=int, default=2)
    ap.add_argument("--keep", action="store_true", help="use the shapes of the last run")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    ids = a.places or PLACES
    os.makedirs(TMP, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    exe = os.path.join(TMP, "turned2_light.exe")
    src = os.path.join(ROOT, "tools", "turned2_light.cs")
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        r = subprocess.run([CSC, "/nologo", "/optimize+", "/unsafe", "/platform:x64", "/out:" + exe, src], capture_output=True, text=True)
        if r.returncode:
            sys.exit(r.stdout + r.stderr)
    if not a.keep:
        import hub
        c, o = hub.run_godot("--script", "res://tools/turned2_light_dump.gd", "--", TMP, *ids, timeout=300)
        print("\n".join(l for l in o.splitlines() if l.startswith("DUMP") or "ERROR" in l))
    with open(os.path.join(TMP, "albedo.txt"), "w") as f:
        f.write(" ".join("%.5f" % v for c in albedo() for v in c))
    for i in ids:
        t = time.time()
        m = json.load(open(os.path.join(TMP, i + ".json")))
        cell = CELL.get(i, 0.2)
        lo, hi = [list(q) for q in BOX.get(i, [None, None])] if i in BOX else ([v - 0.3 for v in m["lo"]], [v + 0.3 for v in m["hi"]])
        if i not in BOX:
            lo[1] = m["lo"][1] + 0.65                                # (the lowest floor is 1 m over the bottom of the box)
        hi = [v if v is not None else w + 1 for v, w in zip(hi, m["hi"])]
        n = [int(np.ceil((h - l) / cell / 2)) * 2 for l, h in zip(lo, hi)]
        with open(os.path.join(TMP, i + ".lamps"), "w") as f:
            for l in m["lamps"]:
                f.write(" ".join("%.5f" % v for v in l["pos"] + [q * l["energy"] for q in l["color"]] + [l["range"] * REACH, 1.0 if l["kind"] == "day" else 0.0]) + "\n")
        raw = os.path.join(TMP, i + ".raw")
        p = subprocess.run([exe, os.path.join(TMP, i + ".geo"), raw] + [str(v) for v in n] + ["%.4f" % v for v in lo] + [str(cell), "32" if a.quick else "72", "1" if a.quick else "2",
                            str(a.threads), "1" if m["indoor"] else "0", os.path.join(TMP, "albedo.txt"), os.path.join(TMP, i + ".lamps")], capture_output=True, text=True)
        print(i, n, "cell", cell)
        print(p.stdout.rstrip(), p.stderr.rstrip())
        if p.returncode:
            sys.exit(1)
        v = np.fromfile(raw, "f4").reshape(n[1], n[2], n[0], 18)
        top = [max(0.02, float(np.percentile(v[..., k:k + 3].max(-1), 99.9))) for k in (0, 6, 12)]
        lc, ld = code(v[..., 0:3], v[..., 3:6], top[0])
        sc, sd = code(v[..., 6:9], v[..., 9:12], top[1])
        half = v[..., 12:18].reshape(n[1] // 2, 2, n[2] // 2, 2, n[0] // 2, 2, 6).mean((1, 3, 5))
        bc, bd = code(half[..., 0:3], half[..., 3:6], top[2])
        flat = lambda q: q.reshape(-1, q.shape[2], q.shape[3])
        pics = [flat(np.concatenate(q, -1)) for q in ((lc, ld[..., :1]), (sc, ld[..., 1:2]), (sd, ld[..., 2:3]), (bc, bd[..., :1]), (bd[..., 1:3],))]
        parts = [webp(q) for q in pics]
        # what the places looked like when this was traced: triangles and lamps
        mark = (struct.unpack("<II", open(os.path.join(TMP, i + ".geo"), "rb").read(8))[1] * 31 + len(m["lamps"])) & 0xffffffff
        with open(os.path.join(OUT, i + ".bin"), "wb") as f:
            f.write(b"T2L1" + struct.pack("<6H", *n, *[q // 2 for q in n]) + struct.pack("<7f", *lo, cell, *top) + struct.pack("<I", mark))
            for q in parts:
                f.write(struct.pack("<I", len(q)) + q)
        print("  brightest %.2f %.2f %.2f, %d KB, %.0f s" % (*top, os.path.getsize(os.path.join(OUT, i + ".bin")) // 1024, time.time() - t), flush=True)
        if a.sheet:                                                  # a slice at the height of a head: lamps, sky, bounce
            y = int((1.5 - lo[1]) / cell)
            Image.fromarray(np.concatenate([lc[y], sc[y], np.repeat(np.repeat(bc[y // 2], 2, 0), 2, 1)], 0)).resize((n[0] * 4, n[2] * 12), 0).save(a.sheet.replace(".", "_%s." % i))
        os.remove(raw)


main()
