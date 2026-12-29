"""Sniper Shot: paints the women's outfits and copies the few CC0 models the game uses.

The body is Quaternius' Universal Base Character (female, CC0). Its texture has one place for every bit
of skin, so clothes are painted from the REST POSE: every texel knows where on the body it sits (metres,
T-pose, +z = front) and which bone moves it, and each outfit is a list of rules on that. Hems are sharp
and never depend on the mesh. Next to each colour picture goes a small thickness picture: the game's
shader pushes the clothed skin outwards by it, so boots, gloves, jackets and belts have real volume.
All of them are grown women, fully dressed.

Vanity outfits (owner 2026-12-25: nurse, secretary, angel, devil...) go on ANY woman: for each woman a
picture of her bare skin (<id>_skin.webp, the model's own underwear painted over as skin: an outfit always
covers it), and for each outfit a see-through picture of only its clothes (o_<id>.webp + o_<id>_t.png) that
the game's shader lays over that skin. Costumes, never less than a short dress covers.

    python tools/sniper_shot_art.py [D:/dev/3d]             -> games/sniper_shot/models/
    python tools/sniper_shot_art.py [D:/dev/3d] --vanity    only the skins and the vanity outfits
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
LIB = Path(ARGS[0] if ARGS else "D:/dev/3d")
OUT = ROOT / "games/sniper_shot/models"
BASE = LIB / "quaternius/universalbasecharacters/Base Characters"
HAIR = LIB / "quaternius/universalbasecharacters/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)"
SS = 2             # painted at double size and shrunk, so hems and stripes have smooth edges (2026-12-29)
N = 1024 * SS

def accessor(j, blob, i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    t = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]]
    off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    st = v.get("byteStride", 0)
    w = np.dtype(t).itemsize * n
    if st and st != w:
        raw = np.frombuffer(blob, "u1", count=st * (a["count"] - 1) + w, offset=off)
        idx = np.arange(a["count"])[:, None] * st + np.arange(w)[None]
        return np.frombuffer(raw[idx].tobytes(), t).reshape(-1, n)
    return np.frombuffer(blob, t, count=a["count"] * n, offset=off).reshape(-1, n)

def shod(p, n):
    """The library's woman is barefoot: her toes become the rounded toe of a shoe with a flat sole (rest pose, metres)."""
    p, n = p.copy(), n.copy()
    k = np.nonzero((p[:, 1] < .08) & (p[:, 2] > 0) & (np.abs(p[:, 0]) < .25))[0]
    side = np.sign(p[k, 0]); x, y, z = np.abs(p[k, 0]), p[k, 1], p[k, 2]
    mid = lambda z: .1245 - .022 * np.clip((z - .05) / .09, 0, 1)      # a foot bends inwards towards the big toe
    half, high, long, e = .058, .036, .094, 2.4
    d = np.stack([(x - mid(z)) / half, (y - .012) / high, np.maximum(z - .05, 0) / long], 1)
    r = np.maximum((np.abs(d) ** e).sum(1) ** (1 / e), .05)
    z2 = np.where(z > .05, .05 + (z - .05) / r, z)
    q = np.stack([mid(z2) + (x - mid(z)) / r, .012 + (y - .012) / r, z2], 1)
    g = np.sign(d) * np.abs(d) ** (e - 1) / np.array([half, high, long])
    flat = q[:, 1] < -.006
    q[flat, 1] = -.006; g[flat] = (0, -1, 0)
    g /= np.maximum(np.linalg.norm(g, axis=1), 1e-6)[:, None]
    t = np.clip((z - .005) / .05, 0, 1); t = (t * t * (3 - 2 * t))[:, None]
    q[:, 0] *= side; g[:, 0] *= side
    p[k] += (q - p[k]) * t
    m = n[k] * (1 - t) + g * t
    n[k] = m / np.maximum(np.linalg.norm(m, axis=1), 1e-6)[:, None]
    return p, n

# ------------------------------------------------------------------ the body as pictures
def bake():
    p = BASE / "Godot - UE/Superhero_Female_FullBody.gltf"
    j = json.loads(p.read_text(encoding="utf-8"))
    blob = (p.parent / j["buffers"][0]["uri"].replace("%20", " ")).read_bytes()
    m = next(x for x in j["meshes"] if x["name"] == "Superhero_Female")["primitives"][0]
    at = m["attributes"]
    pos, nrm, uv = (accessor(j, blob, at[k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
    jo, we = accessor(j, blob, at["JOINTS_0"]), accessor(j, blob, at["WEIGHTS_0"]).astype(float)
    if we.max() > 1.5: we /= we.max()
    names = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]
    pos, nrm = shod(pos, nrm)
    tri = accessor(j, blob, m["indices"]).reshape(-1, 3).astype(int)
    def group(*starts):
        ok = np.array([any(n.startswith(s) for s in starts) for n in names])
        return (ok[jo] * we).sum(1)
    chans = {"arm": group("upperarm", "lowerarm", "hand", "index", "middle", "pinky", "ring", "thumb"),
             "hand": group("hand", "index", "middle", "pinky", "ring", "thumb"),
             "leg": group("thigh", "calf", "foot", "ball"), "head": group("Head")}
    data = np.concatenate([pos, nrm] + [c[:, None] for c in chans.values()], 1)
    img = np.zeros((N, N, data.shape[1])); done = np.zeros((N, N), bool)
    for t in tri:
        a = uv[t] * N - 0.5; d = data[t]
        lo = np.floor(a.min(0)).astype(int) - 1; hi = np.ceil(a.max(0)).astype(int) + 1
        xs, ys = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], N - 1) + 1), np.arange(max(lo[1], 0), min(hi[1], N - 1) + 1))
        if xs.size == 0: continue
        e1, e2 = a[1] - a[0], a[2] - a[0]; den = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(den) < 1e-9: continue
        px, py = xs - a[0][0], ys - a[0][1]
        u = (px * e2[1] - py * e2[0]) / den; v = (e1[0] * py - e1[1] * px) / den
        k = (u >= -0.02) & (v >= -0.02) & (u + v <= 1.02)
        if k.any():
            img[ys[k], xs[k]] = d[0] + u[k][:, None] * (d[1] - d[0]) + v[k][:, None] * (d[2] - d[0]); done[ys[k], xs[k]] = True
    done = grow(img, done, 10 * SS)      # grow the islands so no seam shows
    f = {"x": img[..., 0], "y": img[..., 1], "z": img[..., 2], "nx": img[..., 3], "ny": img[..., 4], "nz": img[..., 5]}
    for i, k in enumerate(chans): f[k] = img[..., 6 + i]
    f["ax"] = np.abs(f["x"]); f["done"] = done
    return f

def grow(img, have, by):
    """Spreads the known texels outwards, in place: each empty one within reach takes its nearest neighbour."""
    d, (iy, ix) = nd.distance_transform_edt(~have, return_indices=True)
    k = (d > 0) & (d <= by)
    img[k] = img[iy[k], ix[k]]
    return have | k

def small(im): return im.resize((N // SS, N // SS), Image.BOX)

def col(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

def noise(seed, cell):
    r = np.random.default_rng(seed); n = N // (cell * SS) + 2
    return np.asarray(Image.fromarray((r.random((n, n)) * 255).astype("u1")).resize((N, N), Image.BICUBIC), float) / 255

class Look:
    """One outfit: skin first, then clothes from the inside out."""
    def __init__(self, f, base, tone, lips):
        self.f, s = f, f
        g = base.astype(float)
        dark = g.max(2) < 95                      # the model's own underwear: always covered below
        skin = g.copy(); med = np.median(g[f["done"] & ~dark], 0)
        skin[dark] = med
        self.c = np.clip(skin / med * col(tone), 0, 255)
        self.t = np.zeros((N, N))
        self.m = np.zeros((N, N), bool)           # every texel some cloth was painted on
        lum = g.mean(2)
        # lips and a little eye make-up (rest-pose places on the face)
        lip = (s["head"] > .5) & (s["z"] > .08) & (s["ax"] < .031) & (g[..., 0] - g[..., 1] > 78) & (s["y"] < 1.625) & (s["y"] > 1.585)
        self.c[lip] = self.c[lip] * .35 + col(lips) * .65
        self.arm, self.leg, self.hand, self.head = s["arm"] > .5, s["leg"] > .5, s["hand"] > .5, s["head"] > .5
        self.torso = ~self.arm & ~self.head & (s["y"] < 1.50)
        self.fold = noise(3, 26) * .6 + noise(4, 11) * .4
        self.light = .80 + .20 * np.clip(s["ny"] * .6 + s["nz"] * .25 + .55, 0, 1)
    def cloth(self, mask, h, thick=.006, fold=.16, edge=True, pattern=None):
        m = mask & self.f["done"]
        c = np.broadcast_to(col(h), self.c.shape).copy()
        if pattern:
            for i, hh in enumerate(pattern):
                c[(noise(20 + i, 30) * .7 + noise(40 + i, 13) * .3) > .60] = col(hh)
        sh = self.light * (1 - fold + fold * 2 * (self.fold - .25).clip(0, 1))
        self.c[m] = (c * sh[..., None]).clip(0, 255)[m]
        self.t[m] = np.maximum(self.t[m], thick)
        self.m |= m
        if edge:
            hem = m & ~nd.minimum_filter(m, 6 * SS + 1) & self.f["done"]
            # only true hems: an island's border next to empty texture is a seam, not an edge
            near_skin = nd.maximum_filter(self.f["done"] & ~m, 6 * SS + 1)
            self.c[hem & near_skin] *= .62
        return self
    def line(self, mask, h, thick=None):
        m = mask & self.f["done"]; self.c[m] = col(h)
        if thick: self.t[m] = np.maximum(self.t[m], thick)
        self.m |= m
        return self
    # ---- garments
    def pants(self, h, to=.0, thick=.007, **k):
        s = self.f
        return self.cloth(((self.leg) | (self.torso & (s["y"] < 1.05))) & (s["y"] > to) & (s["y"] < 1.05), h, thick, **k)
    def top(self, h, neck=1.42, sleeve=0., hem=1.0, strap=.035, thick=.005, **k):
        """neck: how high the front reaches; sleeve: metres from the middle of the chest (0 = none)."""
        s = self.f
        body = self.torso & (s["y"] > hem)
        front = (s["y"] < 1.50) if neck > 1.44 else s["y"] < neck + np.maximum(0, s["ax"] - .045) * .9 + np.where(s["z"] < 0, .06, 0)
        m = body & front
        if sleeve > 0: m |= (self.arm | (body & (s["ax"] > .12))) & (s["ax"] < sleeve)
        else: m &= s["ax"] < .165
        return self.cloth(m, h, thick, **k)
    def gloves(self, h, to=.60, thick=.004, **k): return self.cloth(self.arm & (self.f["ax"] > to), h, thick, fold=.1, **k)
    def fingerless(self, h, to=.60): return self.cloth(self.arm & (self.f["ax"] > to) & (self.f["ax"] < .755), h, .004, fold=.1)
    def boots(self, h, to=.36, sole="17171b", thick=.011):
        s = self.f
        self.cloth(self.leg & (s["y"] < to), h, thick, fold=.12)
        self.line(self.leg & (s["y"] < .022), sole)
        self.line(self.leg & (s["y"] > to - .030) & (s["y"] < to - .008), sole)
        for y in np.arange(.13, to - .05, .032):    # laces
            self.line(self.leg & (np.abs(s["y"] - y) < .0045) & (s["nz"] > .72), sole)
        return self
    def belt(self, h, buckle="d9c27a", y=1.03, w=.022):
        s = self.f; b = ~self.arm & (np.abs(s["y"] - y) < w)
        self.cloth(b, h, .013, fold=.05, edge=False)
        return self.line(b & (s["z"] > 0) & (s["ax"] < .026) & (np.abs(s["y"] - y) < w * .75), buckle)
    def strap(self, h, side=1):
        """The rifle sling across the chest."""
        s = self.f; d = np.abs((s["y"] - 1.27) - side * s["x"] * 1.35)
        return self.cloth(self.torso & (d < .030) & (s["y"] > 1.04), h, .010, fold=.05, edge=False)
    def pads(self, h):
        s = self.f; return self.cloth(self.leg & (np.abs(s["y"] - .50) < .062) & (s["nz"] > .05), h, .017, fold=.04)
    def pocket(self, h):
        s = self.f; return self.cloth(self.leg & (np.abs(s["y"] - .72) < .055) & (np.abs(s["nx"]) > .62) & (s["nx"] * s["x"] > 0), h, .013, fold=.05)
    def zip(self, h, lo=1.06, hi=1.44):
        s = self.f; return self.line(self.torso & (s["z"] > 0) & (s["ax"] < .0055) & (s["y"] > lo) & (s["y"] < hi), h)
    def piping(self, h):
        """Racing lines down the arms and legs, for suits."""
        s = self.f
        self.line(self.leg & (np.abs(s["z"] - np.where(s["y"] < .5, -.025, 0)) < .008) & (np.abs(s["nx"]) > .6) & (s["nx"] * s["x"] > 0) & (s["y"] > .3), h)
        return self.line(self.arm & (np.abs(s["z"] + .035) < .008) & (s["ny"] > .3) & (s["ax"] < .62), h)
    # ---- for the vanity outfits
    def neckline(self, neck):
        s = self.f
        return neck + np.maximum(0, s["ax"] - .045) * .9 + np.where(s["z"] < 0, .06, 0)
    def trim(self, h, neck, w=.011):
        """A coloured edge along a top's neckline."""
        s = self.f
        return self.line(self.torso & (s["y"] > 1.0) & (s["ax"] < .165) & (np.abs(s["y"] - self.neckline(neck) + w) < w), h, .008)
    def hem(self, h, y, w=.011):
        s = self.f
        return self.line((self.leg | self.torso) & (np.abs(s["y"] - y - w) < w), h, .008)
    def cuff(self, h, at, w=.012):
        return self.line(self.arm & (np.abs(self.f["ax"] - at + w) < w), h, .008)
    def stockings(self, h, to=.60, band=None):
        s = self.f
        self.cloth(self.leg & (s["y"] < to), h, .002, fold=.05)
        return self.line(self.leg & (s["y"] > to - .028) & (s["y"] < to), band, .004) if band else self
    def shoes(self, h, sole="17171b", to=.105):
        s = self.f
        self.cloth(self.leg & (s["y"] < to), h, .008, fold=.08)
        return self.line(self.leg & (s["y"] < .022), sole)
    def leotard(self, h, neck=1.36, thick=.006, **k):
        """High on the hips, one piece."""
        s = self.f
        up = self.torso & (s["y"] > 1.0) & (s["y"] < self.neckline(neck)) & (s["ax"] < .165)
        low = (self.leg | self.torso) & (s["y"] <= 1.0) & (s["y"] > .825 + s["ax"] * .72)
        return self.cloth(up | low, h, thick, **k)
    def front(self, lo, hi, half):
        """A patch on the front of the body between two heights."""
        s = self.f
        return self.torso & (s["nz"] > .15) & (s["z"] > 0) & (s["ax"] < half) & (s["y"] > lo) & (s["y"] < hi)
    def save_skin(self, name):
        small(Image.fromarray(self.c.clip(0, 255).astype("u1"))).save(OUT / f"tex/{name}_skin.webp", quality=84, method=6)
        print("  ", name, "skin")
    def save_over(self, name):
        """Only the clothes, see-through everywhere else."""
        m = self.m
        rgb = self.c.clip(0, 255).astype("u1").copy()
        grown = rgb.copy()
        have = grow(grown, m, 8 * SS)      # cloth colour a few texels past its edge, so no skin-coloured rim shows when it is filtered
        grown[~have] = grown[m].mean(0).astype("u1")
        a = Image.fromarray((m * 255).astype("u1")).filter(ImageFilter.GaussianBlur(.6 * SS))
        rgba = np.dstack([np.asarray(small(Image.fromarray(grown))), np.asarray(small(a))])
        Image.fromarray(rgba).save(OUT / f"tex/o_{name}.webp", quality=88, method=6, exact=True)
        t = Image.fromarray((self.t / .02 * 255).clip(0, 255).astype("u1")).filter(ImageFilter.GaussianBlur(1.2)).resize((512, 512), Image.LANCZOS)
        t.save(OUT / f"tex/o_{name}_t.png", optimize=True)
        print("  ", name, "outfit")
    def save(self, name):
        small(Image.fromarray(self.c.clip(0, 255).astype("u1"))).save(OUT / f"tex/{name}.webp", quality=88, method=6)
        t = Image.fromarray((self.t / .02 * 255).clip(0, 255).astype("u1")).filter(ImageFilter.GaussianBlur(1.2)).resize((512, 512), Image.LANCZOS)
        t.save(OUT / f"tex/{name}_t.png", optimize=True)
        print("  ", name)

def outfits(f):
    light = np.asarray(Image.open(BASE / "Textures/T_Superhero_Female_Light_BaseColor.png").convert("RGB").resize((N, N), Image.LANCZOS))
    dark = np.asarray(Image.open(BASE / "Textures/T_Superhero_Female_Dark_BaseColor.png").convert("RGB").resize((N, N), Image.LANCZOS))
    L = lambda tone, lips, b=light: Look(f, b, tone, lips)
    # Frost's quilted vest: loose and dark over the white sleeves, so that she never looks bare in blue light
    vest = (f["arm"] <= .5) & (f["head"] < .5) & (f["y"] < 1.47) & (f["y"] > 1.05) & (f["ax"] < .15)
    L("dba67c", "b8434a").pants("2b2f3a").pocket("22252e").top("1f8f8a", 1.40).belt("4a3423").strap("3a2a1d").pads("17181d").boots("3a2b22", .34).fingerless("5a4030").save("vega")
    L("efc3a0", "c4202e").pants("a5121c", fold=.10).top("a5121c", 1.45, .62, thick=.007, fold=.10).piping("f2efe8").zip("e8c15a").belt("17171b").boots("17171b", .47).gloves("17171b").save("blaze")
    L("f3d3bd", "c25a6e").pants("7f95aa").pocket("66809a").top("f2f6f9", 1.47, .64, thick=.010).cloth(vest, "34597c", .020, fold=.12).line(vest & ((f["y"] - 1.08) % .062 < .006), "24425f").zip("dfe8ef").strap("dfe8ef", -1).belt("3a5a78", "dfe8ef").boots("8fa6b8", .44, "3a4a58", .016).gloves("3a5a78").save("frost")
    L("b87d55", "9a3a3a", dark).pants("4c5a34", pattern=["2f3a22", "7a7a4c"]).pocket("3a4628").top("4c5a34", 1.46, .40, thick=.008, pattern=["2f3a22", "7a7a4c"]).strap("22251a").belt("22251a").pads("22251a").boots("2a261e", .38).gloves("22251a").save("viper")
    L("efc09a", "b3122a").pants("15151a", fold=.08).top("f4f1ea", 1.46, .0).cloth(((f["arm"] > .5) & (f["ax"] < .64)) | ((f["arm"] <= .5) & (f["head"] < .5) & (f["y"] < 1.50) & (f["y"] > 1.0) & ((f["ax"] > .035 + (1.36 - f["y"]).clip(-.1, 0) * -.5 + (f["y"] - 1.18).clip(0, 1) * .22) | (f["z"] < 0))), "15151a", .013, fold=.08).line((np.abs(f["ax"] - .612) < .009) & (f["arm"] > .5), "e0b84a").belt("e0b84a", "fff2c0", w=.012).boots("0e0e12", .30).gloves("0e0e12", .64).save("duchess")
    L("8a5636", "a8323e", dark).pants("3f6fa8", .74, thick=.010).line((f["leg"] > .5) & (np.abs(f["y"] - .752) < .008), "a9c6e4").top("f2b51d", 1.40).belt("6b3f22").strap("6b3f22").boots("8a5a30", .44).fingerless("6b3f22").save("rio")
    L("e6c2b4", "7a2a8a").pants("191426", fold=.08).top("191426", 1.49, .64, fold=.08, thick=.006).piping("b14cff").line((f["arm"] <= .5) & (f["head"] < .5) & (f["z"] > 0) & (np.abs(f["y"] - 1.36 - f["ax"] * .5) < .007) & (f["ax"] < .15), "b14cff").belt("2c2145", "b14cff").pads("2c2145").boots("0f0c18", .45).gloves("0f0c18").save("nyx")
    L("d99a70", "a03a30").pants("5c6f8e").top("8c3b22", 1.46, .46, thick=.008).cloth((f["arm"] <= .5) & (f["head"] < .5) & (f["y"] < 1.44) & (f["y"] > 1.05) & ((f["ax"] > .07) | (f["z"] < -.02)), "7a5a36", .013).belt("3a2415", "f0d27a", w=.028).boots("5a3820", .42).gloves("7a5a36", .66).save("marshal")

## tone, lips, which base picture: the same as in outfits() above
SKINS = {"vega": ("dba67c", "b8434a", 0), "blaze": ("efc3a0", "c4202e", 0), "frost": ("f3d3bd", "c25a6e", 0), "viper": ("b87d55", "9a3a3a", 1),
         "duchess": ("efc09a", "b3122a", 0), "rio": ("8a5636", "a8323e", 1), "nyx": ("e6c2b4", "7a2a8a", 0), "marshal": ("d99a70", "a03a30", 0)}

def vanity(f):
    base = [np.asarray(Image.open(BASE / f"Textures/T_Superhero_Female_{k}_BaseColor.png").convert("RGB").resize((N, N), Image.LANCZOS)) for k in ("Light", "Dark")]
    for name, (tone, lips, b) in SKINS.items():
        Look(f, base[b], tone, lips).save_skin(name)
    L = lambda: Look(f, base[0], "dba67c", "b8434a")
    s = f
    white, red, black, gold, navy = "f4f1ec", "d6202a", "17161c", "e8c45a", "1d2b4a"
    # nurse: a short white dress with red edges and a red cross, white stockings
    o = L().stockings(white, .60, red).shoes(white, red).top(white, 1.40, .30, hem=.80, thick=.006, fold=.10).trim(red, 1.40).hem(red, .80).cuff(red, .30)
    cx, cy = np.abs(s["x"] - .068), np.abs(s["y"] - 1.215)
    o.line(o.torso & (s["z"] > 0) & (((cx < .008) & (cy < .027)) | ((cx < .027) & (cy < .008))), red).save_over("nurse")
    # secretary: a white blouse, a dark pencil skirt to the knee, dark stockings
    o = L().stockings("4a3c40", .68).shoes(black).top("f6f4ef", 1.385, .62, hem=1.03, thick=.006, fold=.12)
    o.line(o.front(1.06, 1.37, .0055) & ((s["y"] * 1000 % 62) < 15), "8a8f9a")
    o.cloth((o.leg | o.torso) & (s["y"] > .66) & (s["y"] < 1.06), "2c2a33", .008, fold=.08).belt(black, gold, y=1.052, w=.012).cuff("d8d4cc", .62).save_over("secretary")
    # maid: black dress, white apron, collar, cuffs and stockings
    o = L().stockings(white, .60, black).shoes(black).top(black, 1.40, .30, hem=.80, thick=.006, fold=.08)
    o.cloth(o.front(.83, 1.02, .105) | o.front(1.02, 1.30, .075), white, .010, fold=.10).trim(white, 1.40, .016).hem(white, .80).cuff(white, .30, .016)
    o.line(~o.arm & (np.abs(s["y"] - 1.035) < .013) & (s["y"] < 1.5) & ~o.head, white, .011).save_over("maid")
    # officer: dark blue shirt and skirt, a tie, a badge, belt, boots and gloves
    o = L().top(navy, 1.445, .34, hem=.78, thick=.006, fold=.10).cuff("16213a", .34)
    o.line(o.front(1.10, 1.44, .017 ) & (s["ax"] < .006 + (1.44 - s["y"]) * .04), "0e0f14", .008)
    o.line(o.torso & (s["z"] > 0) & (np.abs(s["x"] - .072) < .017) & (np.abs(s["y"] - 1.235) < .021), gold, .009)
    o.belt("0e0f14", gold, y=1.045, w=.021).boots("0e0f14", .40).gloves("0e0f14", .62).save_over("officer")
    # angel: a short white dress edged with gold, gold sandals and armbands
    o = L().shoes("e2bd52", "fbf7ea", .06).top("fbf7ea", 1.37, .0, hem=.78, thick=.006, fold=.14).trim(gold, 1.37).hem(gold, .78).belt(gold, "fff2c0", y=1.058, w=.013)
    for y in (.085, .145, .205, .265):
        o.line(o.leg & (np.abs(s["y"] - y) < .007), gold, .004)
    o.line(o.arm & (np.abs(s["ax"] - .36) < .013), gold, .005).line(o.arm & (np.abs(s["ax"] - .64) < .011), gold, .005).save_over("angel")
    # devil: a red one-piece laced in black, long black boots and gloves
    o = L().leotard("a5121c", 1.37, fold=.10)
    o.line(o.front(1.04, 1.31, .034) & (((s["y"] * 1000 + s["ax"] * 1500) % 52 < 7) | ((s["y"] * 1000 - s["ax"] * 1500) % 52 < 7)), black, .008)
    o.cloth(o.leg & (s["y"] < .60), black, .009, fold=.10).line(o.leg & (s["y"] > .575) & (s["y"] < .60), "a5121c", .011).line(o.leg & (s["y"] < .022), "a5121c")
    o.gloves(black, .44).cuff("a5121c", .455, .012).save_over("devil")

def slimmer(j, blob):
    """The library's body is a bulky superhero. Hers is trimmer: upper arms, forearms, neck, waist, jaw, thighs and
    calves drawn in towards their own bones (rest pose, metres). Everything worn sits where it sat."""
    blob = bytearray(blob)
    names = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]
    bind = accessor(j, bytes(blob), j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
    at = {n: np.linalg.inv(bind[i])[:3, 3] for i, n in enumerate(names)}
    ease = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    for m in j["meshes"]:
        if m["name"] != "Superhero_Female": continue
        for pr in m["primitives"]:
            a = pr["attributes"]
            p = accessor(j, bytes(blob), a["POSITION"]).astype(float).copy()
            jo, we = accessor(j, bytes(blob), a["JOINTS_0"]), accessor(j, bytes(blob), a["WEIGHTS_0"]).astype(float)
            if we.max() > 1.5: we = we / we.max()
            w = lambda n: (we * (jo == names.index(n))).sum(1)
            move = np.zeros_like(p)
            for s in ("l", "r"):
                for bone, end, k in (("upperarm_", "lowerarm_", .15), ("lowerarm_", "hand_", .11), ("thigh_", "calf_", .05), ("calf_", "foot_", .06)):
                    o, d = at[bone + s], at[end + s] - at[bone + s]
                    d = d / np.linalg.norm(d)
                    axis = o + ((p - o) @ d)[:, None] * d
                    move += (axis - p) * (w(bone + s) * k)[:, None]
            shoe, nn = shod(p, accessor(j, bytes(blob), a["NORMAL"]).astype(float))
            q = shoe + move
            y = p[:, 1]
            body = 1 - np.clip(sum(w(b + s) for b in ("upperarm_", "lowerarm_", "hand_") for s in "lr"), 0, 1)
            waist = ease(y, 1.00, 1.11) * (1 - ease(y, 1.13, 1.25)) * body * (np.abs(p[:, 0]) < .22)
            q[:, 0] *= 1 - .075 * waist
            neck = ease(y, 1.45, 1.50) * (1 - ease(y, 1.54, 1.58)) * body * (np.abs(p[:, 0]) < .09)
            q[:, 0] *= 1 - .09 * neck
            head = w("Head")
            jaw = head * (1 - ease(y, 1.555, 1.635)) * ease(p[:, 2], -.03, .04)
            q[:, 0] *= 1 - .15 * jaw
            for key, rows in (("NORMAL", nn), ("POSITION", q)):
                acc = j["accessors"][a[key]]; v = j["bufferViews"][acc["bufferView"]]
                off = v.get("byteOffset", 0) + acc.get("byteOffset", 0); st = v.get("byteStride", 0) or 12
                for i, row in enumerate(rows.astype("<f4")): blob[off + i * st:off + i * st + 12] = row.tobytes()
            acc["min"], acc["max"] = q.min(0).tolist(), q.max(0).tolist()
    return bytes(blob)

def models():
    p = BASE / "Godot - UE/Superhero_Female_FullBody.gltf"
    for src, name in [(p, "body")] + [(HAIR / f"{h}.gltf", h.lower()) for h in ("Hair_Long", "Hair_SimpleParted", "Hair_BuzzedFemale")]:
        j = json.loads(src.read_text(encoding="utf-8"))
        blob = (src.parent / j["buffers"][0]["uri"].replace("%20", " ")).read_bytes()
        (OUT / f"{name}.bin").write_bytes(slimmer(j, blob) if name == "body" else blob)
        j["buffers"][0]["uri"] = f"{name}.bin"
        for m in j["meshes"]:
            for pr in m["primitives"]:
                pr["attributes"] = {k: v for k, v in pr["attributes"].items() if k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")}
        j["materials"] = [{"name": m["name"]} for m in j["materials"]]     # the game brings its own materials
        for k in ("textures", "images", "samplers"): j.pop(k, None)
        (OUT / f"{name}.gltf").write_text(json.dumps(j), encoding="utf-8", newline="\n")
    Image.open(BASE / "Textures/T_Eye_Brown.png").convert("RGB").resize((256, 256), Image.LANCZOS).save(OUT / "tex/eye.png")
    for i in (1, 2):
        g = Image.open(BASE / f"Godot - UE/T_Hair_{i}_BaseColor.png").convert("L").resize((512, 512), Image.LANCZOS)
        a = np.asarray(g, float); a = (a / np.percentile(a, 92) * 235).clip(0, 255)      # grey strands: tinted per woman
        Image.fromarray(a.astype("u1")).save(OUT / f"tex/hair{i}.png", optimize=True)

if __name__ == "__main__":
    (OUT / "tex").mkdir(parents=True, exist_ok=True)
    if "--vanity" in sys.argv:
        vanity(bake())
    else:
        models(); f = bake(); outfits(f); vanity(f)
