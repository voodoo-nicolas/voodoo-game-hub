"""Beached 2: makes the blonde castaway from the owner's "woman Model" (JonatanSantana, CC-BY 4.0,
D:/Dev/3d/woman_model.glb) with RIPPED clothes (owner, 2026-12-14).

    python tools/beached2_woman.py [--src D:/Dev/3d/woman_model.glb]

Writes games/beached2/models/mix/woman.glb:
  * the top loses its sleeves and its lower half, the trousers end in ragged shorts, both get holes, frayed
    dark edges and dirt. The model has NO body under its clothes, so torn-away cloth is repainted as skin
    rather than cut out; where to paint is found by drawing each clothes triangle into the picture with
    its place on the body (no Blender needed);
  * no shoes; the picture halved to 1024 px; the shine picture and the built-in walk clip dropped.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "beached2" / "models" / "mix" / "woman.glb"
CT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    data = Path(path).read_bytes()
    jl = struct.unpack_from("<I", data, 12)[0]
    j = json.loads(data[20:20 + jl])
    bl = struct.unpack_from("<I", data, 20 + jl)[0]
    return j, bytearray(data[28 + jl:28 + jl + bl])


def accessor(j, b, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    n = NC[a["type"]]
    dt = np.dtype("<" + CT[a["componentType"]])
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    if stride and stride != dt.itemsize * n:
        raw = np.frombuffer(b, dtype=np.uint8, count=stride * a["count"], offset=off).reshape(a["count"], stride)
        return raw[:, :dt.itemsize * n].copy().view(dt).reshape(a["count"], n)
    return np.frombuffer(b, dtype=dt, count=a["count"] * n, offset=off).reshape(a["count"], n)


def noise(p, seed):
    """Smooth wobble in -1..1 from a position (centimetres)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    s = seed * 1.7
    return (np.sin(x * 0.31 + s) * np.cos(z * 0.37 - s * 0.6) + np.sin(y * 0.23 + x * 0.11 + s * 2.1) * 0.7
            + np.sin((x + z) * 0.71 + s * 3.3) * 0.45 + np.sin(z * 0.93 - y * 0.41 + s) * 0.3) / 2.45


def cut_top(p):
    """How far inside the kept cloth a spot of the top is (cm; below 0 = torn away)."""
    x, y = p[..., 0], p[..., 1]
    ax = np.abs(x)
    sleeve = np.where(x > 0, 24.0, 19.5) + noise(p, 1) * 3.5 - ax          # sleeves torn off, unevenly
    # the hem is only nibbled: there is no body under the shirt, so a bare midriff would be a painted skirt
    hem = y - (77.0 + noise(p, 2) * 3.5 + np.maximum(0.0, x) * 0.25)
    hole = np.minimum.reduce([np.hypot(x - 10.5, y - 103.0) - 2.2 - noise(p, 3) * 1.1,
                              np.hypot(x + 11.0, y - 112.0) - 1.6 - noise(p, 4) * 0.8])
    return np.minimum.reduce([sleeve, hem, hole])


def cut_bottoms(p):
    x, y = p[..., 0], p[..., 1]
    leg = y - (np.where(x > 0, 56.0, 49.0) + noise(p, 5) * 4.5)            # ragged shorts, one leg longer
    hole = np.minimum.reduce([np.hypot(x - 9.0, y - 68.0) - 2.8 - noise(p, 6) * 1.4,
                              np.hypot(x + 10.0, y - 79.0) - 2.0 - noise(p, 7) * 1.0])
    return np.minimum(leg, hole)


def raster(j, b, mesh_name, cut, size, margin, dirt):
    """Draws the mesh's triangles into picture space; returns (covered, inside-distance, dirt)."""
    mesh = next(m for m in j["meshes"] if m["name"].startswith(mesh_name))
    prim = mesh["primitives"][0]
    pos = accessor(j, b, prim["attributes"]["POSITION"]).astype(np.float64)
    uv = accessor(j, b, prim["attributes"]["TEXCOORD_0"]).astype(np.float64)
    idx = accessor(j, b, prim["indices"]).reshape(-1, 3)
    cov = np.zeros((size, size), bool)
    dist = np.full((size, size), 99.0)
    px = uv * size
    for tri in idx:
        a, bb, c = px[tri]
        x0 = max(int(np.floor(min(a[0], bb[0], c[0]))) - 2, 0)
        x1 = min(int(np.ceil(max(a[0], bb[0], c[0]))) + 2, size - 1)
        y0 = max(int(np.floor(min(a[1], bb[1], c[1]))) - 2, 0)
        y1 = min(int(np.ceil(max(a[1], bb[1], c[1]))) + 2, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        den = (bb[1] - c[1]) * (a[0] - c[0]) + (c[0] - bb[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((bb[1] - c[1]) * (gx - c[0]) + (c[0] - bb[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1.0 - w0 - w1
        e = -margin / max(abs(den) ** 0.5, 1.0)      # a little past the triangle: no seam lines
        m = (w0 >= e) & (w1 >= e) & (w2 >= e)
        if not m.any():
            continue
        p = w0[..., None] * pos[tri[0]] + w1[..., None] * pos[tri[1]] + w2[..., None] * pos[tri[2]]
        d = cut(p)
        sub_c = cov[y0:y1 + 1, x0:x1 + 1]
        sub_d = dist[y0:y1 + 1, x0:x1 + 1]
        sub_d[m] = d[m]
        sub_c |= m
        dirt_sub = dirt[y0:y1 + 1, x0:x1 + 1]
        dirt_sub[m] = (noise(p * 1.9, 9) * 0.5 + noise(p * 0.6, 11) * 0.5)[m]
    return cov, dist


def main():
    src = "D:/Dev/3d/woman_model.glb"
    if "--src" in sys.argv:
        src = sys.argv[sys.argv.index("--src") + 1]
    j, b = read_glb(src)
    img_bv = j["bufferViews"][j["images"][0]["bufferView"]]
    o = img_bv.get("byteOffset", 0)
    im = Image.open(io.BytesIO(bytes(b[o:o + img_bv["byteLength"]]))).convert("RGBA")
    size = im.size[0]
    px = np.asarray(im).astype(np.float64)
    dirt = np.zeros((size, size))
    SKIN = px[1500:1560, 300:360, :3].reshape(-1, 3).mean(axis=0)      # her own skin, from the body part of the picture
    print("skin colour", SKIN.round())
    for name, cut in (("Tops", cut_top), ("Bottoms", cut_bottoms)):
        cov, dist = raster(j, b, name, cut, size, 1.5, dirt)
        gone = cov & (dist < 0.0)
        fray = cov & (dist >= 0.0) & (dist < 1.3)              # a dark frayed band along every tear
        k = np.ones((size, size))
        k[cov] = 0.80 + 0.14 * dirt[cov]                        # washed-out, blotchy cloth
        k[fray] *= 0.66 + 0.25 * (dist[fray] / 1.3)
        stain = cov & (dirt > 0.42)
        px[..., 0][stain] *= 0.86                               # brown stains
        px[..., 1][stain] *= 0.78
        px[..., 2][stain] *= 0.62
        for ch in range(3):
            px[..., ch] *= k
        # The body under the clothes does not exist in this model (only head, hands and feet do), so a tear
        # cannot be a hole: the torn-away cloth is painted as her SKIN instead (a bare arm, a bare leg, a
        # bare midriff, skin showing through a hole), a little shaded so limbs read as round.
        shade = 0.93 + 0.07 * dirt
        for ch, v in enumerate(SKIN):
            px[..., ch][gone] = v * shade[gone]
        rim = cov & (dist < 0.0) & (dist > -1.1)              # a soft shadow where cloth meets skin
        for ch in range(3):
            px[..., ch][rim] *= 0.82
        px[..., 3][cov] = 255.0
        print(f"{name}: {int(cov.sum())} px of cloth, {int(gone.sum())} torn away ({100 * gone.sum() / max(cov.sum(), 1):.0f} %)")
    out = Image.fromarray(np.clip(px, 0, 255).astype(np.uint8), "RGBA")
    # halve it; the alpha is shrunk on its own so the tears stay crisp
    rgb = out.convert("RGB").resize((size // 2, size // 2), Image.LANCZOS)
    alpha = out.getchannel("A").resize((size // 2, size // 2), Image.BILINEAR)
    small = Image.merge("RGBA", (*rgb.split(), alpha))
    buf = io.BytesIO()
    small.save(buf, "PNG", optimize=True)
    png = buf.getvalue()

    # rebuild the file: the new picture goes at the end of the buffer; the old pictures stay as dead bytes we cut
    keep_views = set()
    for a in j["accessors"]:
        keep_views.add(a["bufferView"])
    j["animations"] = []
    used_acc = set()
    for m in j["meshes"]:
        for p in m["primitives"]:
            used_acc.update(p["attributes"].values())
            if "indices" in p:
                used_acc.add(p["indices"])
    for s in j.get("skins", []):
        if "inverseBindMatrices" in s:
            used_acc.add(s["inverseBindMatrices"])
    nb = bytearray()
    new_views = []
    view_map = {}
    for ai in sorted(used_acc):
        a = j["accessors"][ai]
        vi = a["bufferView"]
        if vi not in view_map:
            bv = dict(j["bufferViews"][vi])
            start = bv.get("byteOffset", 0)
            while len(nb) % 4:
                nb.append(0)
            bv["byteOffset"] = len(nb)
            nb += b[start:start + bv["byteLength"]]
            view_map[vi] = len(new_views)
            new_views.append(bv)
    for ai, a in enumerate(j["accessors"]):
        if ai in used_acc:
            a["bufferView"] = view_map[a["bufferView"]]
        else:
            a["bufferView"] = 0
            a["count"] = 0 if False else a["count"]
    # accessors no longer used (the walk clip's) are dropped by renumbering
    order = sorted(used_acc)
    renum = {old: new for new, old in enumerate(order)}
    j["accessors"] = [j["accessors"][i] for i in order]
    for m in j["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: renum[v] for k, v in p["attributes"].items()}
            if "indices" in p:
                p["indices"] = renum[p["indices"]]
    for s in j.get("skins", []):
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = renum[s["inverseBindMatrices"]]
    while len(nb) % 4:
        nb.append(0)
    new_views.append({"buffer": 0, "byteOffset": len(nb), "byteLength": len(png)})
    nb += png
    while len(nb) % 4:
        nb.append(0)
    j["bufferViews"] = new_views
    j["buffers"] = [{"byteLength": len(nb)}]
    j["images"] = [{"bufferView": len(new_views) - 1, "mimeType": "image/png"}]
    j["textures"] = [{"sampler": 0, "source": 0}]
    j["materials"] = [{"name": "Woman", "alphaMode": "MASK", "alphaCutoff": 0.35, "doubleSided": True,
                       "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.85}}]
    for n in j["nodes"]:      # barefoot
        if "mesh" in n and j["meshes"][n["mesh"]]["name"].startswith("Shoes"):
            del n["mesh"]
            n.pop("skin", None)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    OUT.parent.mkdir(parents=True, exist_ok=True)
    for old in OUT.parent.glob("woman_*.png*"):      # Godot's copies of the old picture: it never refreshes them
        old.unlink()
    with open(OUT, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(nb)))
        f.write(struct.pack("<I4s", len(js), b"JSON"))
        f.write(js)
        f.write(struct.pack("<I4s", len(nb), b"BIN\0"))
        f.write(nb)
    small.save(Path(sys.argv[sys.argv.index("--preview") + 1])) if "--preview" in sys.argv else None
    print(f"wrote {OUT} ({OUT.stat().st_size / 1024:.0f} KB, picture {len(png) / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
