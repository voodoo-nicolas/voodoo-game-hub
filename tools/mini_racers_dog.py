"""Mini Racers: the dog, rounded off. Takes Quaternius' Shiba Inu (CC0, flat facets) as it came and writes
games/mini_racers/models/dog.glb: every facet of its coat becomes a curved patch (PN triangles over normals smoothed
across the whole body), on the same skeleton. Only the three animations the game plays stay in.

    python tools/mini_racers_dog.py SOURCE.glb        (the source: D:/dev/3d, or the first dog.glb in this repo's history:
                                                       git show 79ec00f1:games/mini_racers/models/dog.glb > SOURCE.glb)
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "games/mini_racers/models/dog.glb"
KEEP = ["Walk", "Idle_2_HeadLow", "Idle"]
ROUND = {"Main": 3, "Main_Light": 3, "Black": 2}       # material -> into how many pieces each edge is cut
TYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def main(src):
    raw = Path(src).read_bytes()
    n = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + n])
    blob = raw[28 + n:]

    def read(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        w = WIDE[a["type"]]
        return np.frombuffer(blob, TYPES[a["componentType"]], a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)

    prims = [p for m in j["meshes"] for p in m["primitives"]]
    parts = []
    for p in prims:
        a = p["attributes"]
        parts.append([read(a["POSITION"]).astype(float), read(a["NORMAL"]).astype(float), read(a["JOINTS_0"]).astype(int), read(a["WEIGHTS_0"]).astype(float), read(p["indices"]).reshape(-1, 3).astype(int), j["materials"][p["material"]]["name"]])
    # one normal for every spot of the body, whatever the colour: each facet counts by its angle there
    everything = np.concatenate([q[0] for q in parts if q[5] in ROUND])
    size = np.ptp(everything, 0).max()
    key = lambda v: [tuple(k) for k in np.round(v / size * 2e4).astype(int)]
    total = {}
    for v, _, _, _, t, name in parts:
        if name not in ROUND:
            continue
        ks = key(v)
        for f in t:
            e = v[f]
            fn = np.cross(e[1] - e[0], e[2] - e[0])
            if np.linalg.norm(fn) < 1e-14:
                continue
            fn /= np.linalg.norm(fn)
            for c in range(3):
                x, y = e[(c + 1) % 3] - e[c], e[(c + 2) % 3] - e[c]
                ang = np.arccos(np.clip(x @ y / max(np.linalg.norm(x) * np.linalg.norm(y), 1e-14), -1, 1))
                total[ks[f[c]]] = total.get(ks[f[c]], 0) + fn * ang
    out, chunks, views, accs = [], [], [], []

    def put(a, kind, target=None, limits=False):
        b = a.tobytes()
        views.append({"buffer": 0, "byteOffset": sum(map(len, chunks)), "byteLength": len(b), **({"target": target} if target else {})})
        chunks.append(b + b"\0" * (-len(b) % 4))
        acc = {"bufferView": len(views) - 1, "componentType": {"<u2": 5123, "<u4": 5125, "<f4": 5126, "|u1": 5121}[a.dtype.str], "count": len(a), "type": kind}
        if limits:
            acc |= {"min": a.reshape(len(a), -1).min(0).tolist(), "max": a.reshape(len(a), -1).max(0).tolist()}
        accs.append(acc)
        return len(accs) - 1

    tris = 0
    for p, (v, nr, jo, we, t, name) in zip(prims, parts):
        if name in ROUND:
            cut = ROUND[name]
            ks = key(v)
            sm = np.array([total.get(k, nr[i]) for i, k in enumerate(ks)])
            sm /= np.maximum(np.linalg.norm(sm, axis=1), 1e-12)[:, None]
            V, N, J, W, T, seen = [], [], [], [], [], {}
            for f in t:
                P, Q = v[f], sm[f]
                edge = lambda a, b: (2 * P[a] + P[b] - ((P[b] - P[a]) @ Q[a]) * Q[a]) / 3
                b210, b120, b021, b012, b102, b201 = edge(0, 1), edge(1, 0), edge(1, 2), edge(2, 1), edge(2, 0), edge(0, 2)
                mid = (b210 + b120 + b021 + b012 + b102 + b201) / 6
                b111 = mid + (mid - P.mean(0)) / 2
                ids = {}
                for a in range(cut + 1):
                    for b in range(cut + 1 - a):
                        u, x, y = (cut - a - b) / cut, a / cut, b / cut
                        pos = P[0] * u**3 + P[1] * x**3 + P[2] * y**3 + 3 * (b210 * u * u * x + b120 * u * x * x + b021 * x * x * y + b012 * x * y * y + b102 * u * y * y + b201 * u * u * y) + 6 * b111 * u * x * y
                        nn = Q[0] * u + Q[1] * x + Q[2] * y
                        nn /= max(np.linalg.norm(nn), 1e-12)
                        k = (key(pos[None])[0], tuple(np.round(nn, 2)))
                        if k not in seen:
                            seen[k] = len(V)
                            mix = {}
                            for c, s in ((0, u), (1, x), (2, y)):
                                for q in range(4):
                                    if we[f[c]][q] * s > 0:
                                        mix[int(jo[f[c]][q])] = mix.get(int(jo[f[c]][q]), 0) + we[f[c]][q] * s
                            top = sorted(mix.items(), key=lambda q: -q[1])[:4] + [(0, 0.0)] * 4
                            V.append(pos), N.append(nn), J.append([q[0] for q in top[:4]])
                            ws = np.array([q[1] for q in top[:4]])
                            W.append(ws / ws.sum())
                        ids[a, b] = seen[k]
                for a in range(cut):
                    for b in range(cut - a):
                        T.append([ids[a, b], ids[a + 1, b], ids[a, b + 1]])
                        if a + b < cut - 1:
                            T.append([ids[a + 1, b], ids[a + 1, b + 1], ids[a, b + 1]])
            v, nr, jo, we, t = np.array(V), np.array(N), np.array(J), np.array(W), np.array(T)
        tris += len(t)
        out.append({"material": p["material"], "mode": 4, "attributes": {"POSITION": put(v.astype("<f4"), "VEC3", 34962, True), "NORMAL": put(nr.astype("<f4"), "VEC3", 34962), "JOINTS_0": put(jo.astype("<u2"), "VEC4", 34962), "WEIGHTS_0": put(we.astype("<f4"), "VEC4", 34962)}, "indices": put(t.reshape(-1).astype("<u2"), "SCALAR", 34963)})
    again = lambda i, lim=False: put(read(i).copy(), j["accessors"][i]["type"], None, lim)
    j["meshes"][0]["primitives"] = out
    for s in j["skins"]:
        s["inverseBindMatrices"] = again(s["inverseBindMatrices"])
    j["animations"] = [a for a in j["animations"] if a["name"] in KEEP]
    for a in j["animations"]:
        for s in a["samplers"]:
            s["input"], s["output"] = again(s["input"], True), again(s["output"])
    data = b"".join(chunks)
    j["accessors"], j["bufferViews"], j["buffers"] = accs, views, [{"byteLength": len(data)}]
    head = json.dumps(j, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    OUT.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(data)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print("dog:", tris, "triangles,", OUT.stat().st_size // 1024, "KB,", [a["name"] for a in j["animations"]])


if __name__ == "__main__":
    main(sys.argv[1])
