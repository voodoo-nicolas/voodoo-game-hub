"""DEATH map maker: designs the pre-made maps as small mask pictures.

    python tools/death_maps.py            # writes games/death/maps/<id>.png
    python tools/death_maps.py --preview  # also writes a coloured preview per map
                                          # into the scratch folder given by --out

A map is a W x H RGBA PNG: alpha 255 = solid ground, 0 = air.
Red channel = material (see MAT): the game's terrain shader paints each
material its own way (earth, stone, wood, bone), so the PNG stays tiny
(a few dozen KB) and a phone never has to generate anything.

Next to each map, <id>.json lists its two fossil skulls ({"skulls": [[x, y, r], ...]}):
the game gives a power-up to the crew that breaks one (death_engine.gd "relics").

Every map is drawn from code here (shapes + seeded noise), so it is
repeatable: change a recipe, run again, the same map comes out.
"""
from __future__ import annotations

import argparse
import json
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
        self.skulls: list[list[float]] = []   # fossil skulls [x, y, r]: breaking one gives a power-up (<id>.json)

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
        """Old bones buried in the earth: just colour, the ground stays earth-solid.
        Owner 2026-12-14: "complete or half complete fossils ... not just loose bones": mostly whole
        or broken skeletons (fossil()), a few stray bones between them.
        Owner 2026-12-15: "limit the underground fossils to 2 per map" + "destroying the skull to the fossil
        can give a power up": exactly two, one in each half of the map, each with its skull in reach
        (above the sea, at most ~260 px under the ground); the skulls go to self.skulls."""
        # (before 2026-12-15: max(4, count // 9) fossils anywhere, ammonites too, some under the sea)
        for half in (0, 1):
            for _ in range(300):
                x = int(self.rng.integers(140 + half * W // 2, W // 2 - 140 + half * W // 2))
                top = self.surface_y(x)
                lo, hi = top + 60, min(top + 260, WATER_Y - 50)
                if hi <= lo:
                    continue
                y = int(self.rng.integers(lo, hi))
                bone_m, skull_m = self.fossil(x, y)
                earth = self.solid & (self.mat == EARTH)
                sk = skull_m & earth
                if skull_m.sum() == 0 or sk.sum() < 0.7 * skull_m.sum():
                    continue                  # the skull would sit in a cave or off the ground
                ys, xs = np.nonzero(sk)
                cy, cx = float(ys.mean()), float(xs.mean())
                if cy > WATER_Y - 30:
                    continue
                self.mat[bone_m & earth] = BONE
                self.skulls.append([round(cx, 1), round(cy, 1), round(math.sqrt(sk.sum() / math.pi) + 2.0, 1)])
                break
        self.loose_bones(count // 6, y_min)

    def fossil(self, x: int, y: int) -> tuple[np.ndarray, np.ndarray]:
        """One buried skeleton, drawn on a small canvas, turned, then placed at (x, y): a person,
        a big beast with a tail or a fish; whole, or broken off (a cut across it, never through the
        skull) with parts missing. Returns the full-map masks of its bones and of its skull."""
        kind = str(self.rng.choice(["person", "person", "person", "beast", "beast", "fish", "fish"]))   # (no "shell": an ammonite has no skull)
        whole = self.rng.random() < 0.45
        keep = 1.0 if whole else 0.7
        S = 280
        img = Image.new("L", (S, S), 0)
        d = ImageDraw.Draw(img)
        simg = Image.new("L", (S, S), 0)          # the skull alone
        sd = ImageDraw.Draw(simg)
        c = S / 2
        rnd = self.rng.random

        def bone(x0, y0, x1, y1, w=5):
            if rnd() > keep:
                return
            d.line((x0, y0, x1, y1), fill=255, width=w)
            r = w * 0.8
            for (px, py) in ((x0, y0), (x1, y1)):
                d.ellipse((px - r, py - r, px + r, py + r), fill=255)

        def skull(cx, cy, r, snout=0.0):
            d.ellipse((cx - r, cy - r * 0.85, cx + r, cy + r * 0.85), fill=255)
            sd.ellipse((cx - r, cy - r * 0.85, cx + r, cy + r * 0.85), fill=255)
            if snout:
                d.polygon([(cx + r * 0.5, cy - r * 0.5), (cx + r + snout, cy - r * 0.1), (cx + r + snout, cy + r * 0.25),
                           (cx + r * 0.5, cy + r * 0.6)], fill=255)
            d.ellipse((cx - r * 0.1, cy - r * 0.35, cx + r * 0.35, cy + r * 0.05), fill=0)   # eye hole

        def spine(pts, w=5, step=9):
            for (ax, ay), (bx, by) in zip(pts, pts[1:]):
                n = max(1, int(math.hypot(bx - ax, by - ay) / step))
                for i in range(n):
                    if rnd() > keep + 0.15:
                        continue
                    t = i / n
                    px, py = ax + (bx - ax) * t, ay + (by - ay) * t
                    d.ellipse((px - w * 0.7, py - w * 0.7, px + w * 0.7, py + w * 0.7), fill=255)

        if kind == "person":          # lying on its back: skull, spine, ribs, pelvis, arms, legs
            sc = 0.8 + rnd() * 0.5
            def P(px, py):
                return c + px * sc, c + py * sc
            skull(*P(-70, 0), 13 * sc)
            spine([P(-55, 0), P(10, 2)], 5)
            for i in range(5):
                rx = -45 + i * 10
                for sgn in (-1, 1):
                    if rnd() < keep + 0.1:
                        d.arc((*P(rx - 8, -16 if sgn < 0 else 0), *P(rx + 8, 0 if sgn < 0 else 16)),
                              180 if sgn < 0 else 0, 360 if sgn < 0 else 180, fill=255, width=3)
            if rnd() < keep + 0.2:
                d.ellipse((*P(10, -12), *P(28, 12)), fill=255)
                d.ellipse((*P(15, -5), *P(23, 5)), fill=0)
            for sgn in (-1, 1):
                bone(*P(-45, sgn * 12), *P(-15, sgn * 26))
                bone(*P(-15, sgn * 26), *P(12, sgn * 30), 4)
                bone(*P(26, sgn * 8), *P(62, sgn * 12), 6)
                bone(*P(62, sgn * 12), *P(96, sgn * 14), 5)
        elif kind == "beast":         # a big four-legged thing: long skull, neck, back, tail, ribs, legs
            sc = 1.0 + rnd() * 0.5
            def P(px, py):
                return c + px * sc, c + py * sc
            skull(*P(-92, -22), 12 * sc, snout=16 * sc)
            d.line((*P(-88, -12), *P(-66, -8)), fill=255, width=3)   # jaw
            spine([P(-78, -14), P(-50, 0), P(0, -4), P(40, 2), P(80, 14), P(110, 30)], 6, 8)
            for i in range(6):
                rx = -40 + i * 11
                if rnd() < keep + 0.1:
                    d.arc((*P(rx - 9, -4), *P(rx + 9, 34)), 0, 180, fill=255, width=3)
            for lx in (-36, -24, 22, 34):
                bone(*P(lx, 2), *P(lx - 6, 32), 6)
                bone(*P(lx - 6, 32), *P(lx + 2, 58), 5)
        elif kind == "fish":          # head, a spine of little bones, ribs fanned both ways, a forked tail
            sc = 0.7 + rnd() * 0.5
            def P(px, py):
                return c + px * sc, c + py * sc
            skull(*P(-60, 0), 15 * sc, snout=8 * sc)
            spine([P(-44, 0), P(60, 0)], 4, 7)
            for i in range(9):
                rx = -36 + i * 11
                h = 26 - abs(i - 3) * 3
                for sgn in (-1, 1):
                    if rnd() < keep + 0.1:
                        d.line((*P(rx, 0), *P(rx + 6, sgn * h)), fill=255, width=2)
            d.polygon([P(58, 0), P(82, -20), P(74, 0), P(82, 20)], fill=255)
        else:                         # an ammonite: a spiral shell with ridges (no longer picked: no skull)
            sc = 0.4 + rnd() * 0.35
            pts = []
            for i in range(140):
                a = i * 0.11
                r = 4 + a * 5.2
                pts.append((c + math.cos(a) * r * sc, c + math.sin(a) * r * sc))
            d.line(pts, fill=255, width=max(3, int(5 * sc)), joint="curve")
            for i in range(10, 140, 9):
                a = i * 0.11
                r = 4 + a * 5.2
                d.line((c + math.cos(a) * (r - 5) * sc, c + math.sin(a) * (r - 5) * sc,
                        c + math.cos(a) * (r + 5) * sc, c + math.sin(a) * (r + 5) * sc), fill=255, width=2)
        if not whole:                 # broken off: everything past a random cut is gone
            ang = rnd() * math.pi * 2
            nx, ny = math.cos(ang), math.sin(ang)
            off = (rnd() - 0.1) * 40
            arr = np.array(img)
            yy, xx = np.mgrid[0:S, 0:S]
            sarr = np.array(simg)
            sy, sx = np.nonzero(sarr)
            if len(sx) and ((sx.mean() - c) * nx + (sy.mean() - c) * ny) > off - 20:
                nx, ny = -nx, -ny             # the cut takes the other end: the skull stays
            arr[((xx - c) * nx + (yy - c) * ny) > off] = 0
            arr[sarr > 127] = 255
            img = Image.fromarray(arr)
        rot = float(rnd() * 50 - 25 + (180 if rnd() < 0.5 else 0))
        img = img.rotate(rot, resample=Image.NEAREST)
        simg = simg.rotate(rot, resample=Image.NEAREST)
        full = Image.new("L", (W, H), 0)
        full.paste(img, (int(x - c), int(y - c)))
        sfull = Image.new("L", (W, H), 0)
        sfull.paste(simg, (int(x - c), int(y - c)))
        return np.array(full) > 127, np.array(sfull) > 127

    def loose_bones(self, count: int, y_min: int) -> None:
        """A few stray bones between the fossils."""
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


# -- M2 campaign maps ------------------------------------------------------
def lantern_cliffs() -> Map:
    """A tall stone-faced cliff on the left with caves and ledges cut into it,
    a low beach on the right with a wrecked boat, lantern posts on the path."""
    m = Map(3303)
    xs = np.arange(W, dtype=float)
    cliff = 340 + 30 * np.sin(xs / 90.0)
    beach = ridge_line(xs, m.rng, 830, [(1500, 260, 90), (1830, 120, 60)], 34)
    ramp = np.clip((xs - 760) / 380.0, 0, 1)
    ramp = ramp * ramp * (3 - 2 * ramp)
    top = cliff * (1 - ramp) + beach * ramp
    edge = np.clip((W - 110 - xs) / 140.0, -1, 1)
    top = np.where(edge < 1, top + (1 - edge) * 240, top)
    m.land(top.astype(int), 70, W)
    m.ellipse(70, 700, 90, 420, solid=False)                     # the cliff's foot drops into the sea
    # stone face on the cliff's steep side
    noise = fbm(W, H, m.rng)
    for x in range(560, 1000):                                   # a rocky skin 30-70 px deep
        y0 = m.surface_y(x)
        depth = 30 + int(40 * noise[min(H - 1, y0), x])
        col = slice(y0, min(H, y0 + depth))
        m.mat[col, x][m.solid[col, x]] = STONE
    m.tunnel([(250, 520), (380, 560), (520, 540), (640, 600), (760, 590), (860, 560), (980, 600)], 30)   # caves, one open to the slope
    m.tunnel([(300, 700), (450, 740), (600, 720)], 26)
    m.rect(410, 600, 560, 612, mat=WOOD)                          # a ledge inside the lower cave
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.64) & (m.yy > 800) & (m.xx > 900))
    # wrecked boat on the beach: a wooden hull with a broken mast
    bx, by = 1640, m.surface_y(1640) + 8
    m.poly([(bx - 110, by - 50), (bx + 110, by - 56), (bx + 80, by), (bx - 80, by + 4)], mat=WOOD)
    m.poly([(bx - 96, by - 50), (bx + 96, by - 55), (bx + 70, by - 18), (bx - 70, by - 14)], solid=False)
    m.rect(bx - 6, by - 150, bx + 4, by - 50, mat=WOOD)
    for x in (180, 330, 480, 1080, 1250):                          # lantern posts
        y = m.surface_y(x) + 4
        m.rect(x - 3, y - 60, x + 3, y + 2, mat=WOOD)
        m.rect(x - 9, y - 72, x + 9, y - 58, mat=STONE)
    for x, k in ((560, 0), (1180, 2), (1380, 1), (1760, 0)):
        m.tombstone(x, k)
    m.dead_tree(250, 130)
    m.bones(60, 420)
    return m


def ossuary_steps() -> Map:
    """Stone terraces climbing to an ossuary on top, then a long slide down to
    the sea; the earth is packed with old bones."""
    m = Map(4404)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 840, [(1150, 520, 420)], 20)
    m.land(top.astype(int), 0, W)
    # carve the left slope into steps, each faced with stone
    for i, x0 in enumerate(range(260, 1000, 120)):
        y = int(m.surface_y(x0 + 60))
        m.rect(x0, y - 400, x0 + 120, y, solid=False)
        m.rect(x0, y - 4, x0 + 120, y + 14, mat=STONE)
        m.rect(x0 + 110, y - 60, x0 + 124, y + 14, mat=STONE)
    edge = np.clip(np.minimum(xs - 100, W - 100 - xs) / 150.0, -1, 1)
    sink = ((1 - edge) * 260).astype(int)
    for x in range(W):
        if sink[x] > 0:
            m.solid[: min(H, m.surface_y(x) + sink[x]), x] = False
    m.crypt(1180, 200, 130)                                      # the ossuary
    m.tunnel([(1320, 640), (1460, 700), (1620, 760)], 30)        # a passage out of the hill
    m.tunnel([(700, 800), (850, 820), (980, 790)], 24)
    m.fence(1500, 1700)
    for x, k in ((300, 1), (420, 0), (1450, 2), (1780, 0), (1840, 1)):
        m.tombstone(x, k)
    m.dead_tree(1920, 120)
    m.bones(160, 520)
    return m


def drowned_chapel() -> Map:
    """A low archipelago: a chapel on the middle island, small islands round
    it joined by rotten bridges. Little high ground: the sea is close."""
    m = Map(5505)
    xs = np.arange(W, dtype=float)
    isl = [(250, 170, 830), (690, 160, 860), (1060, 230, 800), (1440, 150, 850), (1830, 190, 820)]
    for cx, half, base in isl:
        top = ridge_line(xs, m.rng, base, [(cx, half * 0.6, 50)], 26)
        m.land(top.astype(int), cx - half, cx + half)
        m.ellipse(cx - half, 920, 60, 120, solid=False)
        m.ellipse(cx + half, 920, 60, 120, solid=False)
    m.crypt(1060, 190, 140)                                     # the chapel
    for (a, _, _), (b, _, _) in zip(isl, isl[1:]):
        x0, x1 = a + 120, b - 110
        y = min(m.surface_y(x0), m.surface_y(x1)) - 2
        m.bridge(x0, x1, y)
        m.rect((x0 + x1) // 2 - 18, y, (x0 + x1) // 2 + 18, y + 12, solid=False)   # rotted through
    for x, k in ((200, 0), (300, 2), (650, 1), (1420, 0), (1780, 2), (1880, 1)):
        m.tombstone(x, k)
    m.dead_tree(740, 110)
    m.bones(40, 760)
    return m


def bell_tower() -> Map:
    """A tall hollow bell tower in the middle (floors inside, a bell at the
    top), graveyards either side, tunnels under the tower."""
    m = Map(6606)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 800, [(420, 260, 150), (1640, 260, 170), (1024, 200, 60)], 36)
    edge = np.clip(np.minimum(xs - 120, W - 120 - xs) / 160.0, -1, 1)
    top = np.where(edge < 1, top + (1 - edge) * 260, top)
    m.land(top.astype(int), 0, W)
    tx, ty = 1024, m.surface_y(1024) + 6
    m.rect(tx - 120, ty - 10, tx + 120, ty + 60)                 # footing
    m.rect(tx - 80, ty - 470, tx + 80, ty + 4, mat=STONE)          # the tower
    m.rect(tx - 62, ty - 452, tx + 62, ty - 4, solid=False)         # hollow
    for fy in (ty - 130, ty - 260, ty - 380):                     # wooden floors with a gap to climb
        m.rect(tx - 62, fy, tx + 20, fy + 10, mat=WOOD)
    m.rect(tx - 82, ty - 60, tx - 62, ty - 4, solid=False)          # doors
    m.rect(tx + 62, ty - 60, tx + 82, ty - 4, solid=False)
    m.rect(tx - 82, ty - 340, tx - 62, ty - 290, solid=False)       # windows
    m.rect(tx + 62, ty - 220, tx + 82, ty - 170, solid=False)
    m.poly([(tx - 100, ty - 468), (tx, ty - 600), (tx + 100, ty - 468)], mat=STONE)   # spire
    m.ellipse(tx, ty - 420, 26, 22, mat=STONE)                      # the bell
    m.ellipse(tx, ty - 410, 18, 16, solid=False)
    m.tunnel([(760, 760), (900, 820), (1150, 830), (1290, 770)], 30)
    for x, k in ((260, 0), (330, 1), (400, 2), (560, 0), (1500, 1), (1580, 0), (1720, 2), (1800, 1)):
        m.tombstone(x, k)
    m.fence(620, 780)
    m.dead_tree(1880, 140)
    m.dead_tree(170, 110)
    m.bones(70, 600)
    return m


# -- after pack v4 ------------------------------------------------------------
def ghost_ship() -> Map:
    """A wrecked ship lying in the bay between two small shores: a wooden hull
    with an upper deck, a lower deck, hatches to drop through, a stern castle,
    two masts with lookouts, holes to the sea; stepping rocks in the water."""
    m = Map(7707)
    xs = np.arange(W, dtype=float)
    left = ridge_line(xs, m.rng, 780, [(200, 150, 130)], 30)
    right = ridge_line(xs, m.rng, 770, [(1860, 160, 150)], 30)
    m.land(left.astype(int), 0, 470)
    m.land(right.astype(int), 1600, W)
    m.ellipse(470, 900, 70, 170, solid=False)
    m.ellipse(1600, 900, 70, 170, solid=False)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.62) & (m.yy > 800) & ((m.xx < 480) | (m.xx > 1590)))
    m.ellipse(545, 925, 42, 52, mat=STONE)                       # stepping rocks
    m.ellipse(1535, 920, 46, 58, mat=STONE)
    # the hull: raised bow on the left, deck at 650, stern castle on the right
    m.poly([(540, 575), (625, 650), (1420, 650), (1500, 560), (1525, 560), (1470, 800), (1300, 965),
            (760, 965), (600, 800)], mat=WOOD)
    m.poly([(650, 672), (1400, 672), (1430, 700), (1285, 940), (775, 940), (640, 770)], solid=False)
    m.rect(1300, 560, 1470, 652, mat=WOOD)                       # stern castle, hollow, a door each side
    m.rect(1318, 578, 1452, 650, solid=False)
    m.rect(1296, 600, 1320, 648, solid=False)
    m.rect(1450, 600, 1474, 648, solid=False)
    m.rect(1290, 548, 1480, 560, mat=WOOD)                        # its roof
    m.rect(690, 800, 1370, 812, mat=WOOD)                         # lower deck
    m.rect(1000, 800, 1050, 812, solid=False)                     # a gap in it
    m.rect(880, 648, 935, 674, solid=False)                       # hatches in the upper deck
    m.rect(1160, 648, 1215, 674, solid=False)
    m.ellipse(700, 870, 34, 26, solid=False)                      # holes in the hull to the sea
    m.ellipse(1340, 880, 30, 24, solid=False)
    for mx, top, nest in ((780, 330, 70), (1060, 280, 80)):      # masts with a lookout and a yard
        m.rect(mx - 6, top, mx + 6, 652, mat=WOOD)
        m.rect(mx - nest // 2, top + 40, mx + nest // 2, top + 52, mat=WOOD)
        m.rect(mx - nest // 2, top + 22, mx - nest // 2 + 6, top + 40, mat=WOOD)
        m.rect(mx + nest // 2 - 6, top + 22, mx + nest // 2, top + 40, mat=WOOD)
        m.rect(mx - 70, top + 130, mx + 70, top + 138, mat=WOOD)
    m.poly([(540, 575), (440, 520), (446, 512), (552, 566)], mat=WOOD)   # bowsprit
    for x, k in ((120, 0), (190, 1), (330, 2), (1700, 1), (1780, 0), (1950, 2)):
        m.tombstone(x, k)
    m.dead_tree(410, 100)
    m.fence(1650, 1760)
    m.bones(40, 700)
    return m


def catacombs() -> Map:
    """A broad hill hollowed out underneath: three bone-walled galleries joined by
    shafts, chambers along them, two mausoleums on top with stairs down, and a
    caved-in pit in the middle where the galleries open to the sky."""
    m = Map(8808)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 560, [(420, 220, 90), (1620, 240, 110), (1024, 300, -40)], 30)
    edge = np.clip(np.minimum(xs - 110, W - 110 - xs) / 170.0, -1, 1)
    top = np.where(edge < 1, top + (1 - edge) * 380, top)
    m.land(top.astype(int), 0, W)
    before = m.solid.copy()
    m.tunnel([(260, 650), (520, 640), (800, 660), (1050, 650), (1300, 640), (1560, 655), (1800, 650)], 24)
    m.tunnel([(330, 770), (600, 780), (900, 770), (1200, 785), (1500, 770), (1720, 780)], 24)
    m.tunnel([(450, 880), (750, 890), (1050, 880), (1350, 890), (1600, 880)], 23)
    for x, y0, y1 in ((330, 650, 770), (700, 650, 780), (1000, 770, 880), (1400, 650, 770),
                      (1700, 650, 780), (480, 770, 880), (1580, 770, 880)):
        m.tunnel([(x, y0), (x + 10, y1)], 22)                     # shafts between galleries
    for cx, cy in ((560, 640), (1180, 650), (840, 780), (1460, 775), (1050, 880)):
        m.ellipse(cx, cy - 8, 70, 40, solid=False)                # burial chambers
    m.ellipse(1024, 560, 120, 90, solid=False)                    # the caved-in pit
    m.tunnel([(1024, 560), (1030, 650)], 40)
    # bone walls: earth within 14 px of anything carved underground turns to bone
    carved = before & ~m.solid & (m.yy > 600)
    near = carved.copy()
    for dx, dy in ((14, 0), (-14, 0), (0, 14), (0, -14), (10, 10), (-10, 10), (10, -10), (-10, -10), (7, 0),
                   (-7, 0), (0, 7), (0, -7)):
        near |= np.roll(np.roll(carved, dy, axis=0), dx, axis=1)
    m.mat[near & m.solid & (m.mat == EARTH)] = BONE
    fl = [m.surface_y(420), m.surface_y(1640)]                    # crypt floors (crypt() sits on these)
    m.crypt(420, 150, 105)                                        # two mausoleums with stairs down
    m.crypt(1640, 160, 110)
    m.tunnel([(420, fl[0] - 20), (400, fl[0] + 80), (330, 650)], 22)
    m.tunnel([(1640, fl[1] - 20), (1665, fl[1] + 80), (1720, 650)], 22)
    for x, k in ((230, 1), (600, 0), (680, 2), (1320, 0), (1400, 1), (1840, 2)):
        m.tombstone(x, k)
    m.fence(760, 880)
    m.dead_tree(1200, 120)
    m.dead_tree(1900, 100)
    m.bones(120, 600)                                              # two fossils + 20 stray bones
    return m


MAPS = {"bone_hill": bone_hill, "twin_crypts": twin_crypts, "lantern_cliffs": lantern_cliffs,
        "ossuary_steps": ossuary_steps, "drowned_chapel": drowned_chapel, "bell_tower": bell_tower,
        "ghost_ship": ghost_ship, "catacombs": catacombs}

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
        (OUT / f"{mid}.json").write_text(json.dumps({"skulls": m.skulls}) + "\n", encoding="utf-8")
        print(f"{mid}: {(OUT / f'{mid}.png').stat().st_size // 1024} KB, skulls {m.skulls}")
        if a.preview and a.out:
            prev = np.zeros((H, W, 3), dtype=np.uint8)
            prev[:] = (40, 36, 60)
            prev[m.yy > WATER_Y] = (30, 60, 90)
            for k, c in PREVIEW.items():
                prev[m.solid & (m.mat == k)] = c
            Image.fromarray(prev).resize((W // 2, H // 2)).save(Path(a.out) / f"{mid}_preview.png")


if __name__ == "__main__":
    main()
