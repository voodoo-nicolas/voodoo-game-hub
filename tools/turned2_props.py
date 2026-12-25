"""Turned (3D, id turned2): packs the furniture and street props into games/turned2/props.bin.

    python tools/turned2_props.py [--lib D:/dev/3d]

Source: Quaternius Fantasy Props MegaKit (CC0). Every prop becomes plain arrays that turned2_mesh.gd
appends to the town's own batches, so a room full of bottles is still one draw call. The four trim
sheets are layers of surfaces.pak (tools/turned2_textures.py).

File: uint32 size, then zlib of: uint32 header length, JSON header {name: {v, i, at, box}}, then per prop float32
position 3, normal 3, tangent 4, uv 2, layer 1, shade 1 (per vertex, one array after the other) and int32 indices.
"""
import argparse
import glob
import json
import os
import sys
import zlib

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from turned2_people import Gltf, tangents

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "games", "turned2", "props.bin")
KEEP = """Bag Barrel Barrel_Apples Barrel_Holder Bench Bed_Twin1 BookGroup_Medium_1 BookGroup_Medium_2 BookGroup_Small_1 BookGroup_Small_2 BookGroup_Small_3 Book_5
Book_Stack_1 Book_Stack_2 Bottle_1 Bucket_Metal Bucket_Wooden_1 Cabinet CandleStick CandleStick_Triple CandleStick_Stand Candle_1 Candle_2 Cauldron Chain_Coil Chair_1 Chandelier
Chest_Wood Coin_Pile Crate_Metal Crate_Wooden FarmCrate_Apple FarmCrate_Carrot FarmCrate_Empty Key_Metal Mug Nightstand_Shelf Peg_Rack Pot_1 Pot_1_Lid Potion_1 Potion_2 Potion_4
Pouch_Large Rope_1 Rope_2 Rope_3 Scroll_1 Shelf_Arch Shelf_Simple Shelf_Small_Bottles SmallBottle SmallBottles_1 Stall_Cart_Empty Stall_Empty Stool Table_Large Table_Plate Table_Spoon
Table_Knife Table_Fork Vase_2 Vase_4 Workbench Workbench_Drawers Anvil Lantern_Wall Dummy""".split()
# layer numbers as in turned2_textures.LAYERS (the trims are the last four of the first 32)
LAYER = {"Trim_Furniture": 28, "Trim_Metal": 29, "Trim_Props": 30, "Trim_Cloth": 31, "Banner": 19, "Page_Empty": 19}


def layer(mat):
    for k, v in LAYER.items():
        if k in mat:
            return v
    raise SystemExit("unknown material " + mat)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", default="D:/dev/3d")
    a = ap.parse_args()
    d = a.lib + "/quaternius/fantasypropsmegakit/Exports/glTF/"
    head, blobs, at = {}, [], 0
    for name in KEEP:
        g = Gltf(d + name + ".gltf")
        P, N, T, U, L, C, F, n = [], [], [], [], [], [], [], 0
        xf = {}
        for nd in g.j["nodes"]:
            if "mesh" in nd:
                xf[nd["mesh"]] = nd
        for mi, m in enumerate(g.j["meshes"]):
            nd = xf.get(mi, {})
            q = np.array(nd.get("rotation", [0, 0, 0, 1.0]))
            t, s = np.array(nd.get("translation", [0, 0, 0.0])), np.array(nd.get("scale", [1, 1, 1.0]))
            x, y, z, w = q
            R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            for p in m["primitives"]:
                an = p["attributes"]
                v = (g.acc(an["POSITION"]).astype("f8") * s) @ R.T + t
                nn = g.acc(an["NORMAL"]).astype("f8") @ R.T
                uv = g.acc(an["TEXCOORD_0"]).astype("f8")
                f = g.acc(p["indices"]).astype("i4").reshape(-1, 3)
                c = np.ones(len(v))
                P.append(v), N.append(nn), U.append(uv), C.append(c)
                T.append(tangents(v, nn, uv, f))
                L.append(np.full(len(v), layer(g.j["materials"][p["material"]]["name"]), "f4"))
                F.append(f + n)
                n += len(v)
        P, N, T, U, L, C, F = (np.concatenate(k) for k in (P, N, T, U, L, C, F))
        raw = b"".join(np.round(x, k).astype("<f4").tobytes() for x, k in ((P, 4), (N, 2), (T, 2), (U, 4), (L, 0), (C, 0))) + F[:, [0, 2, 1]].astype("<i4").tobytes()
        head[name] = {"v": len(P), "i": F.size, "at": at, "box": [round(float(k), 3) for k in (*P.min(0), *P.max(0))]}
        blobs.append(raw)
        at += len(raw)
    js = json.dumps(head, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    raw = np.uint32(len(js)).tobytes() + js + b"".join(blobs)
    with open(OUT, "wb") as f:
        f.write(np.uint32(len(raw)).tobytes() + zlib.compress(raw, 9))
    print(len(head), "props", sum(h["i"] // 3 for h in head.values()), "triangles", os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
