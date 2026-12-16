"""DEATH campaign cemetery bake: Kenney Graveyard Kit models -> aged 2D sprites in one atlas.

    python tools/death_graves_bake.py [--keep <dir>]

1. Runs tools/death_graves_bake.gd in a throwaway Godot project (a window opens briefly): each model
   repainted by an "aged" shader (weathered stone, wrought iron, dark pine, old wood; grain, rain
   streaks, lichen, moss, dirt) and photographed twice: colour and view normals.
2. Here: shrinks to 1x, finds each headstone's flat face (front-facing normals, largest patch) for the
   mission number, adds what a shader can't: cracks, chipped edges, ivy climbing the stone, grass
   round the foot; a dark outline.
3. Packs games/death/cemetery/cemetery.png + cemetery.json: per sprite its rect, foot (bottom centre
   of the opaque part), top, and for headstones the face box (all in sprite pixels).

Needs the owner's model library (D:/dev/3d, Kenney Graveyard Kit, CC0). Fixed seeds: re-running
gives the same pictures.
"""
from __future__ import annotations

import json
import math
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "death" / "cemetery"
MODELS = "D:/dev/3d/kenney/graveyard-kit/Models/GLB format"
OUTLINE = (14, 10, 18)
ATLAS_W = 2048

# headstones get a face box, cracks and (some) ivy; the rest are scenery
STONES = ["stone_round", "stone_round_b", "stone_bevel", "stone_bevel_b", "stone_roof", "stone_roof_b",
          "stone_deco", "stone_deco_b", "stone_wide", "stone_cross", "stone_cross_l", "stone_broken", "obelisk"]
CRACKED = set(STONES + ["crypt", "wall", "urn"])
IVY = {"stone_round_b": "L", "stone_bevel_b": "R", "stone_deco_b": "L", "stone_cross_l": "R",
       "stone_broken": "L", "obelisk": "R", "crypt": "L", "wall": "R", "urn": "L"}
GRASS = set(STONES + ["mound", "border", "urn", "cross_wood", "lamp", "fence", "fence_broken", "crypt",
                      "wall", "rocks", "debris", "shovel", "lantern", "pine", "pine_b"])


def godot() -> str:
    sys.path.insert(0, str(ROOT / "tools"))
    import hub  # noqa: E402
    return hub.godot()


def bake(raw: Path) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        proj = Path(tmp) / "proj"
        proj.mkdir()
        (proj / "project.godot").write_text('config_version=5\n[application]\nconfig/name="graves_bake"\n', encoding="utf-8")
        shutil.copy(ROOT / "tools" / "death_graves_bake.gd", proj / "death_graves_bake.gd")
        proc = subprocess.run([godot(), "--path", str(proj), "-s", "death_graves_bake.gd", "--", str(raw), MODELS],
                              capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
        if "baked" not in proc.stdout + proc.stderr:
            sys.exit("bake failed:\n" + (proc.stdout + proc.stderr)[-3000:])


def face_box(alpha: Image.Image, nrm: Image.Image) -> list[int] | None:
    """The stone's flat front: the patch of pixels whose normal matches the one at the stone's middle
    (the normals picture is gamma-encoded, so compare colours, not angles)."""
    w, h = alpha.size
    a = alpha.load()
    n = nrm.load()
    bb = alpha.getbbox()
    if not bb:
        return None
    cx, cy = (bb[0] + bb[2]) // 2, bb[1] + (bb[3] - bb[1]) * 45 // 100
    seed = None
    for r in range(0, 20):
        for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)):
            if a[cx + dx, cy + dy] > 200:
                seed = (cx + dx, cy + dy)
                break
        if seed:
            break
    if not seed:
        return None
    ref = n[seed][:3]

    def same(x, y):
        if a[x, y] <= 200:
            return False
        c = n[x, y][:3]
        return abs(c[0] - ref[0]) < 14 and abs(c[1] - ref[1]) < 14 and abs(c[2] - ref[2]) < 14

    seen = {seed}
    stack = [seed]
    while stack:
        x, y = stack.pop()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if 0 <= q[0] < w and 0 <= q[1] < h and q not in seen and same(*q):
                seen.add(q)
                stack.append(q)
    if len(seen) < 60:
        return None
    xs = sorted(p[0] for p in seen)
    ys = sorted(p[1] for p in seen)
    k = max(1, len(xs) // 25)
    x0, x1 = xs[k], xs[-k - 1]
    y0, y1 = ys[k], ys[-k - 1]
    return [x0, y0, x1 - x0 + 1, y1 - y0 + 1]


def inside(alpha, x, y, lim=200) -> bool:
    w, h = alpha.size
    return 0 <= x < w and 0 <= y < h and alpha.getpixel((int(x), int(y))) > lim


def cracks(img: Image.Image, rng: random.Random, n: int) -> None:
    alpha = img.getchannel("A")
    bb = alpha.getbbox()
    if not bb:
        return
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    for _ in range(n):
        # start on the silhouette's upper half, walk inward and down
        for _try in range(40):
            x = rng.uniform(bb[0], bb[2])
            y = rng.uniform(bb[1], bb[1] + (bb[3] - bb[1]) * 0.55)
            if inside(alpha, x, y) and not inside(alpha, x + rng.choice([-5, 5]), y - 5):
                break
        else:
            continue
        ang = math.radians(rng.uniform(60, 120))
        pts = [(x, y)]
        length = rng.uniform(14, 40)
        step = 2.5
        while length > 0:
            ang += rng.uniform(-0.6, 0.6)
            x += math.cos(ang) * step
            y += math.sin(ang) * step
            if not inside(alpha, x, y):
                break
            pts.append((x, y))
            length -= step
            if rng.random() < 0.12 and len(pts) > 3:   # a short branch
                bx, by, ba = x, y, ang + rng.choice([-1, 1]) * rng.uniform(0.6, 1.1)
                bp = [(bx, by)]
                for _k in range(rng.randint(2, 5)):
                    bx += math.cos(ba) * step
                    by += math.sin(ba) * step
                    if not inside(alpha, bx, by):
                        break
                    bp.append((bx, by))
                if len(bp) > 1:
                    d.line([(p[0] + 1, p[1] + 1) for p in bp], fill=(170, 165, 160, 70), width=1)
                    d.line(bp, fill=(16, 13, 16, 210), width=1)
        if len(pts) > 2:
            d.line([(p[0] + 1, p[1] + 1) for p in pts], fill=(175, 170, 165, 80), width=1)   # lit lip
            d.line(pts, fill=(14, 11, 14, 230), width=2 if rng.random() < 0.5 else 1)
    img.alpha_composite(over)
    # keep cracks inside the stone
    img.putalpha(alpha)


def chips(img: Image.Image, rng: random.Random, n: int) -> None:
    """Bites out of the silhouette's top edge."""
    alpha = img.getchannel("A")
    bb = alpha.getbbox()
    if not bb:
        return
    d = ImageDraw.Draw(alpha)
    for _ in range(n):
        x = rng.uniform(bb[0] + 4, bb[2] - 4)
        y = bb[1]
        while y < bb[3] and not inside(alpha, x, y, 128):
            y += 1
        r = rng.uniform(1.5, 3.5)
        d.ellipse([x - r, y - r, x + r, y + r], fill=0)
    img.putalpha(alpha)


def leaf(d: ImageDraw.ImageDraw, x: float, y: float, ang: float, size: float, col) -> None:
    pts = []
    for k in range(8):
        t = k / 8 * math.tau
        px = math.cos(t) * size
        py = math.sin(t) * size * 0.55
        pts.append((x + px * math.cos(ang) - py * math.sin(ang), y + px * math.sin(ang) + py * math.cos(ang)))
    d.polygon(pts, fill=col)


def ivy(img: Image.Image, rng: random.Random, side: str) -> None:
    alpha = img.getchannel("A")
    bb = alpha.getbbox()
    if not bb:
        return
    d = ImageDraw.Draw(img)
    greens = [(34, 52, 28, 255), (46, 66, 32, 255), (28, 42, 30, 255), (58, 74, 38, 255)]
    x = bb[0] + (bb[2] - bb[0]) * (0.18 if side == "L" else 0.82)
    y = bb[3] - 4
    top = bb[1] + (bb[3] - bb[1]) * rng.uniform(0.15, 0.45)
    pts = [(x, y)]
    while y > top:
        y -= 3
        x += rng.uniform(-1.6, 1.6) + (0.5 if side == "L" else -0.5) * rng.random()
        pts.append((x, y))
    d.line(pts, fill=(40, 34, 24, 255), width=2)
    for i, (px, py) in enumerate(pts):
        if i % 2 == 0:
            for _k in range(rng.randint(1, 2)):
                ang = rng.uniform(0, math.tau)
                leaf(d, px + math.cos(ang) * rng.uniform(2, 6), py + math.sin(ang) * rng.uniform(1, 4),
                     ang, rng.uniform(2.6, 4.2), rng.choice(greens))


def grass(img: Image.Image, rng: random.Random, foot_y: int) -> None:
    alpha = img.getchannel("A")
    bb = alpha.getbbox()
    if not bb:
        return
    d = ImageDraw.Draw(img)
    w = bb[2] - bb[0]
    cols = [(30, 44, 24, 255), (42, 56, 28, 255), (52, 60, 30, 255), (60, 54, 34, 255), (24, 34, 22, 255)]
    for _ in range(int(w * 0.9)):
        x = rng.uniform(bb[0] - 6, bb[2] + 6)
        y = foot_y + rng.uniform(-3, 2)
        hgt = rng.uniform(5, 15)
        lean = rng.uniform(-4, 4)
        d.line([(x, y), (x + lean * 0.5, y - hgt * 0.6), (x + lean, y - hgt)], fill=rng.choice(cols), width=1)
    for _ in range(rng.randint(0, 3)):   # a few pale flowers
        x = rng.uniform(bb[0], bb[2])
        y = foot_y - rng.uniform(4, 12)
        d.ellipse([x - 1.5, y - 1.5, x + 1.5, y + 1.5], fill=rng.choice([(170, 160, 190, 255), (200, 196, 180, 255)]))


def outline(img: Image.Image) -> Image.Image:
    a = img.getchannel("A")
    grown = a.point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(0.6))
    back = Image.new("RGBA", img.size, OUTLINE + (0,))
    back.putalpha(grown)
    back.alpha_composite(img)
    return back


def main() -> None:
    keep = None
    if "--keep" in sys.argv:
        keep = Path(sys.argv[sys.argv.index("--keep") + 1])
    with tempfile.TemporaryDirectory() as tmp:
        raw = keep if keep and (keep / "bake.json").exists() else Path(tmp) / "raw"
        if raw != keep:
            raw.mkdir()
            bake(raw)
        meta = json.loads((raw / "bake.json").read_text(encoding="utf-8"))
        sprites = {}
        for name in meta:
            col = Image.open(raw / f"{name}.png").convert("RGBA")
            nrm = Image.open(raw / f"{name}_n.png").convert("RGBA")
            col = col.resize((col.width // 2, col.height // 2), Image.LANCZOS)
            nrm = nrm.resize(col.size, Image.NEAREST)
            rng = random.Random(name)
            bb0 = col.getchannel("A").getbbox()
            if not bb0:
                print("empty:", name)
                continue
            foot_y = bb0[3] - 1
            face = face_box(col.getchannel("A"), nrm) if name in STONES else None
            if name in CRACKED:
                chips(col, rng, rng.randint(1, 4))
                cracks(col, rng, rng.randint(1, 3))
            if name in IVY:
                ivy(col, rng, IVY[name])
            if name in GRASS:
                grass(col, rng, foot_y)
            col = outline(col)
            bb = col.getchannel("A").getbbox()
            pad = 2
            box = (max(0, bb[0] - pad), max(0, bb[1] - pad), min(col.width, bb[2] + pad), min(col.height, bb[3] + pad))
            spr = col.crop(box)
            info = {"foot": [round((bb0[0] + bb0[2]) / 2 - box[0], 1), foot_y - box[1]],
                    "top": [0, bb0[1] - box[1]]}
            # top: the highest opaque pixel's x
            a = col.getchannel("A")
            for x in range(bb0[0], bb0[2]):
                if a.getpixel((x, bb0[1])) > 128:
                    info["top"][0] = x - box[0]
                    break
            if face:
                info["face"] = [face[0] - box[0], face[1] - box[1], face[2], face[3]]
            sprites[name] = (spr, info)
        # shelf pack, tallest first
        order = sorted(sprites, key=lambda k: -sprites[k][0].height)
        x = y = shelf = 0
        place = {}
        for k in order:
            s = sprites[k][0]
            if x + s.width > ATLAS_W:
                x = 0
                y += shelf + 2
                shelf = 0
            place[k] = (x, y)
            x += s.width + 2
            shelf = max(shelf, s.height)
        atlas = Image.new("RGBA", (ATLAS_W, y + shelf), (0, 0, 0, 0))
        out = {"source": "Kenney Graveyard Kit (CC0), baked by tools/death_graves_bake.py", "sprites": {}}
        for k in order:
            s, info = sprites[k]
            atlas.alpha_composite(s, place[k])
            out["sprites"][k] = {"rect": [place[k][0], place[k][1], s.width, s.height], **info}
        OUT.mkdir(parents=True, exist_ok=True)
        atlas.save(OUT / "cemetery.png", optimize=True)
        (OUT / "cemetery.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
        print(f"cemetery.png {atlas.size[0]}x{atlas.size[1]}, {len(order)} sprites, "
              f"{(OUT / 'cemetery.png').stat().st_size:,} bytes; faces: "
              + ", ".join(k for k in STONES if "face" in out["sprites"].get(k, {})))


if __name__ == "__main__":
    main()
