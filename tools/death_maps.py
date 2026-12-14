"""DEATH map maker: designs the pre-made maps as small mask pictures.

    python tools/death_maps.py            # writes games/death/maps/<id>.png
    python tools/death_maps.py --preview  # also writes a coloured preview per map
                                          # into the scratch folder given by --out

A map is a W x H RGBA PNG: alpha 255 = solid ground, 0 = air.
Red channel = material (see MAT): the game's terrain shader paints each
material its own way (earth, stone, wood, bone), so the PNG stays tiny
(a few dozen KB) and a phone never has to generate anything.

Every map is drawn from code here (shapes + seeded noise), so it is
repeatable: change a recipe, run again, the same map comes out.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "death" / "maps"
W, H = 2048, 1024
WATER_Y = 930          # the game reads this from the map list too (death_maps.gd)

# material ids, stored in the red channel as id * 64
EARTH, STONE, WOOD, BONE = 0, 1, 2, 3


def value_noise(w: int, h: int, cell: int, rng: np.random.Generator) -> np.ndarray:
    gw, gh = w // cell + 2, h // cell + 2
    g = rng.random((gh, gw))
    ys = np.arange(h) / cell
    xs = np.arange(w) / cell
    y0 = ys.astype(int)
    x0 = xs.astype(int)
    fy = (ys - y0)[:, None]
    fx = (xs - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]
    b = g[y0][:, x0 + 1]
    c = g[y0 + 1][:, x0]
    d = g[y0 + 1][:, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(w: int, h: int, rng: np.random.Generator, cells=(160, 80, 40, 20)) -> np.ndarray:
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for c in cells:
        out += value_noise(w, h, c, rng) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def ridge_line(xs: np.ndarray, rng: np.random.Generator, base: float, hills: list[tuple[float, float, float]],
               rough: float) -> np.ndarray:
    """Surface height per column: base, plus gaussian hills (centre, width, height), plus rough noise."""
    y = np.full(xs.shape, base, dtype=float)
    for cx, wd, ht in hills:
        y -= ht * np.exp(-((xs - cx) / wd) ** 2)
    n = value_noise(len(xs), 1, 60, rng)[0] - 0.5
    n2 = value_noise(len(xs), 1, 17, rng)[0] - 0.5
    return y + n * rough + n2 * rough * 0.35


class Map:
    def __init__(self, seed: int):
        self.rng = np.random.default_rng(seed)
        self.solid = np.zeros((H, W), dtype=bool)
        self.mat = np.zeros((H, W), dtype=np.uint8)
        self.yy, self.xx = np.mgrid[0:H, 0:W]

    # -- shapes ------------------------------------------------------------
    def land(self, top: np.ndarray, x0: int, x1: int, bottom: np.ndarray | None = None) -> None:
        cols = np.zeros(W, dtype=bool)
        cols[max(0, x0):min(W, x1)] = True
        below = self.yy >= top[None, :]
        if bottom is not None:
            below &= self.yy <= bottom[None, :]
        m = below & cols[None, :]
        self.solid |= m
        self.mat[m] = EARTH

    def ellipse(self, cx, cy, rx, ry, solid=True, mat=EARTH) -> None:
        m = ((self.xx - cx) / rx) ** 2 + ((self.yy - cy) / ry) ** 2 <= 1.0
        self._apply(m, solid, mat)

    def rect(self, x0, y0, x1, y1, solid=True, mat=EARTH) -> None:
        m = (self.xx >= x0) & (self.xx < x1) & (self.yy >= y0) & (self.yy < y1)
        self._apply(m, solid, mat)

    def poly(self, pts, solid=True, mat=EARTH) -> None:
        img = Image.new("L", (W, H), 0)
        ImageDraw.Draw(img).polygon([tuple(p) for p in pts], fill=255)
        self._apply(np.array(img) > 127, solid, mat)

    def tunnel(self, pts, r) -> None:
        img = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(img)
        d.line([tuple(p) for p in pts], fill=255, width=int(r * 2), joint="curve")
        for p in pts:
            d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=255)
        self._apply(np.array(img) > 127, False, EARTH)

    def _apply(self, m, solid, mat) -> None:
        if solid:
            self.solid |= m
            self.mat[m] = mat
        else:
            self.solid &= ~m

    def surface_y(self, x: int) -> int:
        col = self.solid[:, int(x)]
        idx = np.argmax(col)
        return int(idx) if col[idx] else H

    # -- props (all destructible, drawn into the mask) ---------------------
    def tombstone(self, x: int, kind: int = 0) -> None:
        y = self.surface_y(x) + 4
        if kind == 0:     # rounded headstone
            self.rect(x - 11, y - 30, x + 11, y + 2, mat=STONE)
            self.ellipse(x, y - 30, 11, 10, mat=STONE)
        elif kind == 1:   # cross
            self.rect(x - 4, y - 44, x + 4, y + 2, mat=STONE)
            self.rect(x - 14, y - 34, x + 14, y - 26, mat=STONE)
        else:             # slab, a little crooked
            self.poly([(x - 13, y + 2), (x - 10, y - 26), (x + 12, y - 30), (x + 14, y + 2)], mat=STONE)

    def dead_tree(self, x: int, h: int = 120) -> None:
        y = self.surface_y(x) + 6
        self.poly([(x - 9, y), (x - 5, y - h), (x + 5, y - h), (x + 9, y)], mat=WOOD)
        for side, at, ln in ((-1, 0.55, 46), (1, 0.7, 40), (-1, 0.85, 28), (1, 0.4, 34)):
            by = y - h * at
            ex, ey = x + side * ln, by - ln * 0.7
            self.poly([(x, by), (x, by - 8), (ex, ey - 3), (ex, ey + 3)], mat=WOOD)

    def fence(self, x0: int, x1: int) -> None:
        for x in range(x0, x1, 22):
            y = self.surface_y(x) + 3
            self.rect(x - 3, y - 30, x + 3, y + 2, mat=WOOD)
            self.poly([(x - 3, y - 30), (x, y - 37), (x + 3, y - 30)], mat=WOOD)

    def bones(self, count: int, y_min: int) -> None:
        """Old bones buried in the earth: just colour, the ground stays earth-solid."""
        for _ in range(count):
            x = int(self.rng.integers(40, W - 40))
            top = self.surface_y(x)
            if top >= WATER_Y:
                continue
            y = int(self.rng.integers(max(top + 30, y_min), max(top + 31, WATER_Y + 60)))
            ang = self.rng.random() * math.pi
            ln = int(self.rng.integers(10, 22))
            dx, dy = math.cos(ang) * ln, math.sin(ang) * ln
            img = Image.new("L", (W, H), 0)
            d = ImageDraw.Draw(img)
            d.line((x - dx, y - dy, x + dx, y + dy), fill=255, width=5)
            for s in (-1, 1):
                d.ellipse((x + s * dx - 4, y + s * dy - 4, x + s * dx + 4, y + s * dy + 4), fill=255)
            m = (np.array(img) > 127) & self.solid & (self.mat == EARTH)
            self.mat[m] = BONE

    def crypt(self, x: int, w: int = 150, h: int = 110) -> None:
        """A hollow stone crypt with a doorway on each side and a pointed roof."""
        y = self.surface_y(x) + 6
        x0, x1 = x - w // 2, x + w // 2
        self.rect(x0 - 10, y, x1 + 10, y + 70)                       # earth under it, no gaps
        self.rect(x0, y - h, x1, y + 4, mat=STONE)
        self.rect(x0 + 12, y - h + 14, x1 - 12, y - 4, solid=False)
        self.poly([(x0 - 14, y - h + 2), (x, y - h - 56), (x1 + 14, y - h + 2)], mat=STONE)
        self.rect(x0 - 2, y - 52, x0 + 14, y - 4, solid=False)     # doors
        self.rect(x1 - 14, y - 52, x1 + 2, y - 4, solid=False)
        self.rect(x - 4, y - h - 92, x + 4, y - h - 40, mat=STONE)   # cross on the roof
        self.rect(x - 15, y - h - 80, x + 15, y - h - 72, mat=STONE)

    def bridge(self, x0: int, x1: int, y: int) -> None:
        self.rect(x0, y, x1, y + 10, mat=WOOD)
        for x in range(x0, x1, 40):
            self.rect(x, y + 10, x + 6, y + 26, mat=WOOD)

    def image(self) -> Image.Image:
        rgba = np.zeros((H, W, 4), dtype=np.uint8)
        rgba[..., 0] = self.mat * 64
        rgba[..., 3] = np.where(self.solid, 255, 0)
        rgba[self.yy >= H - 2] = 0      # nothing touches the bottom edge
        return Image.fromarray(rgba, "RGBA")


# --------------------------------------------------------------------------
def bone_hill() -> Map:
    """One big island: two hills, a valley with a cave under the left hill,
    tombstones, a fence, a dead tree and a floating ledge."""
    m = Map(1101)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 800, [(560, 230, 260), (1430, 260, 330), (1000, 120, 40), (1880, 90, 90)], 46)
    # sink both ends into the sea
    edge = np.clip(np.minimum(xs - 120, W - 120 - xs) / 160.0, -1, 1)
    top = np.where(edge < 1, top + (1 - edge) * 260, top)
    m.land(top.astype(int), 0, W)
    # rough underside noise: overhangs on the far ends
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 760) & (m.yy < WATER_Y - 20))
    m.tunnel([(330, 690), (470, 650), (620, 660), (760, 700)], 30)          # cave under the left hill
    m.tunnel([(1250, 640), (1330, 600), (1420, 590)], 26)
    for x, k in ((420, 0), (468, 1), (520, 2), (1120, 0), (1170, 1), (1690, 2), (1740, 0)):
        m.tombstone(x, k)
    m.fence(820, 960)
    m.dead_tree(1530, 140)
    # floating ledge (after the props, so none of them land on it)
    m.ellipse(1010, 420, 120, 26)
    m.ellipse(1010, 404, 90, 18, solid=False)
    m.rect(940, 394, 1080, 404)
    m.tombstone(1050, 0)
    m.bones(70, 600)
    return m


def twin_crypts() -> Map:
    """Two islands with a crypt each, a broken bridge between them and a
    rock spire in the middle of the bay."""
    m = Map(2202)
    xs = np.arange(W, dtype=float)
    left = ridge_line(xs, m.rng, 760, [(420, 200, 220), (700, 120, 60)], 40)
    right = ridge_line(xs, m.rng, 760, [(1640, 220, 260), (1330, 110, 50)], 40)
    m.land(left.astype(int), 60, 930)
    m.land(right.astype(int), 1120, 1990)
    # round the island ends into the sea
    m.ellipse(60, 900, 80, 160, solid=False)
    m.ellipse(930, 900, 70, 170, solid=False)
    m.ellipse(1120, 900, 70, 170, solid=False)
    m.ellipse(1990, 900, 90, 170, solid=False)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.62) & (m.yy > 780))
    m.poly([(990, WATER_Y + 40), (1000, 560), (1022, 520), (1046, 560), (1062, WATER_Y + 40)], mat=STONE)  # spire
    m.crypt(430, 160, 110)
    m.crypt(1650, 170, 120)
    m.bridge(820, 975, m.surface_y(830) - 2)      # broken bridge: two halves, the spire between
    m.bridge(1075, 1210, m.surface_y(1200) - 2)
    m.tunnel([(600, 720), (700, 760), (820, 770)], 28)
    m.tunnel([(1300, 760), (1420, 740), (1500, 700)], 28)
    for x, k in ((240, 1), (290, 0), (620, 2), (1450, 0), (1830, 1), (1880, 2)):
        m.tombstone(x, k)
    m.dead_tree(160, 110)
    m.dead_tree(1950, 130)
    m.bones(60, 620)
    return m


MAPS = {"bone_hill": bone_hill, "twin_crypts": twin_crypts}

PREVIEW = {EARTH: (92, 70, 64), STONE: (130, 130, 146), WOOD: (110, 74, 44), BONE: (222, 210, 180)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for mid, make in MAPS.items():
        m = make()
        img = m.image()
        img.save(OUT / f"{mid}.png", optimize=True)
        print(f"{mid}: {(OUT / f'{mid}.png').stat().st_size // 1024} KB")
        if a.preview and a.out:
            prev = np.zeros((H, W, 3), dtype=np.uint8)
            prev[:] = (40, 36, 60)
            prev[m.yy > WATER_Y] = (30, 60, 90)
            for k, c in PREVIEW.items():
                prev[m.solid & (m.mat == k)] = c
            Image.fromarray(prev).resize((W // 2, H // 2)).save(Path(a.out) / f"{mid}_preview.png")


if __name__ == "__main__":
    main()
