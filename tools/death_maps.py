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
Since 2026-12-16 it also lists "lights" ([x, y, r, kind, anchor x, anchor y]): lanterns, windows,
fires, a cauldron, a rose window. The game draws each as a glow (death_view.gd) until the ground
at its anchor is blown away.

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
        self.lights: list[list] = []          # glows [x, y, r, kind, anchor x, anchor y] (<id>.json, death_view.gd)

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

    # -- after pack v10 (2026-12-16, Heather's ideas: a cemetery, huts, all kinds of ruins) ----------
    def light(self, x, y, r, kind, ax=None, ay=None) -> None:
        """A glow the game draws: lantern, window, fire, torch, candle, cauldron, rose. It goes out once
        the ground at the anchor (a pixel of the thing that holds it) is blown away."""
        self.lights.append([int(x), int(y), int(r), kind, int(x if ax is None else ax), int(y if ay is None else ay)])

    def lantern(self, x: int, h: int = 60) -> None:
        y = self.surface_y(x) + 4
        self.rect(x - 3, y - h, x + 3, y + 2, mat=WOOD)
        self.rect(x - 9, y - h - 12, x + 9, y - h + 2, mat=STONE)
        self.light(x, y - h - 5, 46, "lantern")

    def torch(self, x: int, h: int = 54) -> None:
        y = self.surface_y(x) + 4
        self.rect(x - 3, y - h, x + 3, y + 2, mat=WOOD)
        self.poly([(x - 8, y - h - 10), (x + 8, y - h - 10), (x + 4, y - h + 2), (x - 4, y - h + 2)], mat=WOOD)
        self.light(x, y - h - 18, 52, "torch", x, y - h - 4)

    def wall(self, x0: int, x1: int, h: int, mat=STONE, step: int = 6) -> None:
        """A wall that follows the ground between x0 and x1."""
        for x in range(x0, x1, step):
            y = self.surface_y(x) + 4
            self.rect(x, y - h, x + step, y + 6, mat=mat)

    def crenels(self, x0: int, x1: int, y: int, w: int = 16, gap: int = 12, h: int = 18) -> None:
        for x in range(x0, x1 - w + 1, w + gap):
            self.rect(x, y - h, x + w, y + 2, mat=STONE)

    def pillar(self, x: int, y: int, h: int, w: int = 28, broken: float = 0.0) -> None:
        """A column standing on y (base, shaft, capital); broken > 0: a jagged top instead of the capital."""
        self.rect(x - w // 2 - 8, y - 14, x + w // 2 + 8, y + 4, mat=STONE)
        top = y - h
        self.rect(x - w // 2, top, x + w // 2, y - 12, mat=STONE)
        if broken <= 0:
            self.rect(x - w // 2 - 9, top - 14, x + w // 2 + 9, top + 2, mat=STONE)
        else:
            j = int(18 * broken)
            self.poly([(x - w // 2, top + 2), (x - w // 2, top - j), (x - w // 6, top + j // 2), (x + w // 6, top - j * 2 // 3),
                       (x + w // 2, top + j // 3), (x + w // 2, top + 2)], mat=STONE)

    def gothic(self, x0: float, x1: float, spring: float, n: int = 10) -> list[tuple[float, float]]:
        """The curve of a pointed arch from (x0, spring) up to its point and down to (x1, spring)."""
        s = x1 - x0
        pts = [(x1 + s * math.cos(math.radians(180 - 60 * i / n)), spring - s * math.sin(math.radians(180 - 60 * i / n)))
               for i in range(n + 1)]
        pts += [(x0 + s * math.cos(math.radians(60 - 60 * i / n)), spring - s * math.sin(math.radians(60 - 60 * i / n)))
                for i in range(1, n + 1)]
        return pts

    def arch(self, x0: int, x1: int, spring: int, th: int = 16) -> None:
        """A stone pointed arch between two pillars (a band, open underneath)."""
        outer = self.gothic(x0 - th, x1 + th, spring)
        inner = self.gothic(x0, x1, spring)
        self.poly(outer + inner[::-1], mat=STONE)

    def rose_window(self, cx: int, cy: int, r: int) -> None:
        self.ellipse(cx, cy, r + 10, r + 10, mat=STONE)
        self.ellipse(cx, cy, r, r, solid=False)
        img = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(img)
        for k in range(8):
            a = k * math.pi / 4
            d.line((cx, cy, cx + math.cos(a) * r, cy + math.sin(a) * r), fill=255, width=5)
        d.ellipse((cx - r * 0.55, cy - r * 0.55, cx + r * 0.55, cy + r * 0.55), outline=255, width=4)
        d.ellipse((cx - r * 0.18, cy - r * 0.18, cx + r * 0.18, cy + r * 0.18), fill=255)
        self._apply(np.array(img) > 127, True, STONE)
        self.light(cx, cy, int(r * 1.5), "rose", cx, cy)

    def obelisk(self, x: int, h: int = 80) -> None:
        y = self.surface_y(x) + 4
        self.rect(x - 15, y - 12, x + 15, y + 3, mat=STONE)
        self.poly([(x - 9, y - 12), (x - 6, y - h), (x, y - h - 12), (x + 6, y - h), (x + 9, y - 12)], mat=STONE)

    def ring_cross(self, x: int) -> None:
        y = self.surface_y(x) + 4
        self.rect(x - 4, y - 58, x + 4, y + 2, mat=STONE)
        self.rect(x - 17, y - 46, x + 17, y - 38, mat=STONE)
        img = Image.new("L", (W, H), 0)
        ImageDraw.Draw(img).ellipse((x - 12, y - 54, x + 12, y - 30), outline=255, width=4)
        self._apply(np.array(img) > 127, True, STONE)

    def angel(self, x: int) -> None:
        """A grieving stone angel on a plinth, wings half open."""
        y = self.surface_y(x) + 4
        self.rect(x - 30, y - 40, x + 30, y + 4, mat=STONE)
        self.rect(x - 36, y - 48, x + 36, y - 38, mat=STONE)
        b = y - 48
        self.poly([(x - 16, b), (x - 10, b - 70), (x + 10, b - 70), (x + 18, b)], mat=STONE)        # robe
        self.ellipse(x + 2, b - 80, 10, 11, mat=STONE)                                             # bowed head
        self.poly([(x - 8, b - 66), (x - 52, b - 110), (x - 44, b - 60), (x - 30, b - 30), (x - 10, b - 40)], mat=STONE)
        self.poly([(x + 8, b - 66), (x + 52, b - 104), (x + 42, b - 58), (x + 30, b - 32), (x + 12, b - 40)], mat=STONE)
        self.light(x - 40, y - 4, 30, "candle", x - 30, y - 20)

    def open_grave(self, x: int) -> None:
        y = self.surface_y(x)
        self.rect(x - 24, y - 2, x + 24, y + 30, solid=False)
        self.ellipse(x + 42, y + 2, 22, 12)                                                         # the dug-out earth

    def crooked_tree(self, x: int, h: int = 150, lean: float = 1.0) -> None:
        """A twisted swamp tree: a bent trunk, curling branches, roots."""
        y = self.surface_y(x) + 6
        pts = []
        for i in range(7):
            t = i / 6
            pts.append((x + lean * 30 * math.sin(t * 2.6), y - h * t))
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            w = 10 * (1 - (ay - y) / (-h * 1.3)) + 3
            self.poly([(ax - w, ay), (bx - w * 0.8, by), (bx + w * 0.8, by), (ax + w, ay)], mat=WOOD)
        for k, (bx, by) in enumerate(pts[3:]):
            side = 1 if k % 2 else -1
            ln = 46 - k * 6
            c = [(bx, by)]
            for j in range(1, 6):
                a = j / 5
                c.append((bx + side * ln * a, by - ln * 0.5 * a + 14 * a * a))
            for (ax, ay), (cx2, cy2) in zip(c, c[1:]):
                self.poly([(ax, ay - 3), (cx2, cy2 - 2), (cx2, cy2 + 2), (ax, ay + 3)], mat=WOOD)
        for side in (-1, 1):
            self.poly([(x - 6, y - 14), (x + side * 34, y + 6), (x + side * 26, y + 8), (x + 6, y - 4)], mat=WOOD)

    def cauldron(self, x: int) -> None:
        y = self.surface_y(x) + 4
        for lx in (-22, 22):
            self.rect(x + lx - 3, y - 18, x + lx + 3, y + 2, mat=STONE)
        self.ellipse(x, y - 42, 36, 28, mat=STONE)
        self.ellipse(x, y - 52, 28, 20, solid=False)
        self.rect(x - 36, y - 72, x + 36, y - 52, solid=False)
        self.rect(x - 40, y - 58, x + 40, y - 52, mat=STONE)                                       # the rim
        self.light(x, y - 62, 58, "cauldron", x, y - 30)
        self.light(x, y - 8, 30, "fire", x, y - 16)

    def skull_totem(self, x: int, n: int = 3) -> None:
        y = self.surface_y(x) + 4
        top = y - 40 - n * 30
        self.rect(x - 5, top, x + 5, y + 2, mat=WOOD)
        for k in range(n):
            cy = y - 50 - k * 30
            self.ellipse(x, cy, 13, 12, mat=BONE)
            self.rect(x - 8, cy + 8, x + 8, cy + 15, mat=BONE)                                     # jaw
            self.ellipse(x - 5, cy - 1, 3, 3, solid=False)
            self.ellipse(x + 5, cy - 1, 3, 3, solid=False)
        self.poly([(x - 18, top + 4), (x, top - 16), (x + 18, top + 4)], mat=WOOD)                # a little roof of feathers / sticks

    def bone_fence(self, x0: int, x1: int) -> None:
        for x in range(x0, x1, 18):
            y = self.surface_y(x) + 3
            self.rect(x - 3, y - 34, x + 3, y + 2, mat=BONE)
            self.ellipse(x - 3, y - 36, 4, 4, mat=BONE)
            self.ellipse(x + 3, y - 36, 4, 4, mat=BONE)

    def stairs(self, x0: int, y0: int, n: int, dx: int = 10, dy: int = 6, w: int = 1, mat=WOOD) -> None:
        """Walkable steps (rise dy <= the 6 px a skeleton steps up), going right if w > 0, left if w < 0."""
        for i in range(n):
            x = x0 + w * i * dx
            a, b = (x, x + dx) if w > 0 else (x - dx, x)
            self.rect(a, y0 - (i + 1) * dy, b, y0 - i * dy + 8, mat=mat)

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
        m.light(x, y - 65, 46, "lantern")                           # (2026-12-16: the lanterns glow)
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


# -- after pack v10 (2026-12-16): Heather's ideas, "DOOM AND GLOOM" -------------------
def _ends(m: Map, top: np.ndarray, xs: np.ndarray, k: float = 260) -> np.ndarray:
    edge = np.clip(np.minimum(xs - 120, W - 120 - xs) / 160.0, -1, 1)
    return np.where(edge < 1, top + (1 - edge) * k, top)


def cemetery() -> Map:
    """A big walled cemetery on a broad hill: rows of graves (headstones, crosses, obelisks, ring
    crosses), open graves, a stone angel, two mausoleums, a vault of coffins under the middle with
    stairs down, lanterns on the wall pillars, the caretaker's shed."""
    m = Map(9901)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 790, [(1024, 640, 130), (380, 170, 60), (1690, 190, 80)], 22)
    m.land(_ends(m, top, xs).astype(int), 0, W)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 790) & ((m.xx < 260) | (m.xx > 1790)))
    # the vault under the middle: coffins on its floor
    vy = m.surface_y(1024) + 190
    m.ellipse(1024, vy, 230, 62, solid=False)
    for x in (860, 960, 1090, 1190):
        m.rect(x - 32, vy + 36, x + 32, vy + 58, mat=WOOD)
        m.rect(x - 26, vy + 30, x + 26, vy + 38, mat=WOOD)
    m.light(1024, vy - 20, 60, "candle", 1024, vy - 64)
    # the wall round the graveyard, pillars with lanterns, a gate gap in the middle of each side
    for a, b in ((250, 610), (690, 960), (1100, 1360), (1440, 1800)):
        m.wall(a, b, 30)
    for x in (250, 610, 690, 1360, 1440, 1800):
        y = m.surface_y(x) + 4
        m.rect(x - 12, y - 58, x + 12, y + 6, mat=STONE)
        m.rect(x - 15, y - 64, x + 15, y - 56, mat=STONE)
        m.rect(x - 7, y - 78, x + 7, y - 64, mat=STONE)
        m.light(x, y - 74, 40, "lantern")
    for x in (624, 656, 1376, 1408):                                   # iron gates (wood here)
        y = m.surface_y(x) + 4
        m.rect(x - 2, y - 44, x + 2, y + 2, mat=WOOD)
    # graves
    kinds = [0, 1, 2, 3, 4]
    for i, x in enumerate((430, 500, 555, 740, 790, 840, 900, 1150, 1210, 1260, 1310, 1490, 1540, 1600)):
        k = kinds[(i * 3 + 1) % 5]
        if k == 3:
            m.obelisk(x, 70 + (i % 3) * 12)
        elif k == 4:
            m.ring_cross(x)
        else:
            m.tombstone(x, k)
    for x in (470, 1590):
        m.open_grave(x)
    m.angel(1024 - 150)
    fl = m.surface_y(1110)
    m.crypt(1110, 130, 100)                                            # the mausoleum over the vault, stairs down
    m.tunnel([(1110, fl - 20), (1080, fl + 70), (1050, vy - 30)], 22)
    m.crypt(340, 120, 90)
    # the caretaker's shed: hollow, a window, a lamp inside
    sx, sy = 1710, m.surface_y(1710) + 6
    m.rect(sx - 60, sy - 80, sx + 60, sy + 4, mat=WOOD)
    m.rect(sx - 50, sy - 70, sx + 50, sy - 2, solid=False)
    m.rect(sx - 62, sy - 48, sx - 48, sy - 2, solid=False)
    m.poly([(sx - 72, sy - 78), (sx, sy - 120), (sx + 72, sy - 78)], mat=WOOD)
    m.rect(sx + 14, sy - 60, sx + 34, sy - 44, solid=False)
    m.light(sx + 24, sy - 52, 40, "window", sx + 40, sy - 52)
    m.dead_tree(980, 150)
    m.bones(90, 600)
    return m


def witch_hut() -> Map:
    """A black bog: low tussocks a step above the water with pools of sea between them, a witch's
    hut on stilts on the one high hummock (crooked walls, a bent pointed roof, a chimney, steps up),
    a cauldron bubbling green beside it, twisted trees, swamp lanterns."""
    m = Map(9902)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 880, [(1050, 230, 190), (430, 160, 70), (1660, 200, 80), (1900, 90, 40)], 20)
    m.land(_ends(m, top, xs, 200).astype(int), 0, W)
    for cx, rx in ((250, 70), (700, 110), (820, 50), (1360, 120), (1480, 46), (1800, 60)):   # pools: the sea shows through
        m.ellipse(cx, 925, rx, 60, solid=False)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.62) & (m.yy > 860))
    # the hut on stilts
    hx = 1060
    g = m.surface_y(hx)
    fy = g - 80                                                        # floor
    for sx in (hx - 70, hx - 24, hx + 24, hx + 70):
        m.rect(sx - 5, fy, sx + 5, m.surface_y(sx) + 10, mat=WOOD)
    m.rect(hx - 90, fy, hx + 90, fy + 10, mat=WOOD)
    m.poly([(hx - 78, fy), (hx - 84, fy - 110), (hx + 70, fy - 120), (hx + 80, fy)], mat=WOOD)   # crooked walls
    m.poly([(hx - 66, fy - 2), (hx - 70, fy - 98), (hx + 58, fy - 106), (hx + 66, fy - 2)], solid=False)
    m.rect(hx + 60, fy - 54, hx + 84, fy - 2, solid=False)            # door
    m.ellipse(hx - 30, fy - 62, 14, 14, solid=False)                   # round window
    m.light(hx - 30, fy - 62, 50, "window", hx - 76, fy - 62)
    m.poly([(hx - 110, fy - 104), (hx - 20, fy - 190), (hx + 10, fy - 260), (hx + 60, fy - 296), (hx + 40, fy - 250),
            (hx + 40, fy - 190), (hx + 104, fy - 118)], mat=WOOD)       # the bent witch's-hat roof
    m.poly([(hx + 36, fy - 140), (hx + 42, fy - 200), (hx + 66, fy - 204), (hx + 62, fy - 134)], mat=STONE)   # chimney
    m.stairs(hx + 100, m.surface_y(hx + 175) + 4, 13, dx=11, dy=6, w=-1)   # steps up to the door, from the right
    m.cauldron(hx - 190)
    m.crooked_tree(560, 170, 1.0)
    m.crooked_tree(1520, 150, -1.0)
    m.crooked_tree(300, 120, -1.0)
    for x in (430, 900, 1270, 1700, 1900):
        m.lantern(x, 50)
    for x, k in ((470, 2), (1650, 0), (1740, 1)):
        m.tombstone(x, k)
    m.tunnel([(980, 760), (1100, 790), (1220, 760)], 24)              # the witch's root cellar
    m.light(1100, 780, 36, "candle", 1100, 815)
    m.bones(50, 760)
    return m


def witch_doctor() -> Map:
    """A steep hill with a plateau: the witch doctor's round hut on stilts under a tall thatched cone,
    skull totems, a bone fence, a big carved mask on a pole, fire pits and torches; a hidden shrine
    in a cave under the hill."""
    m = Map(9903)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 820, [(1150, 380, 300), (420, 150, 90), (1820, 120, 60)], 26)
    plat = np.clip((np.abs(xs - 1150) - 220) / 60.0, 0, 1)            # flatten the hilltop into a plateau
    top = np.where(np.abs(xs - 1150) < 280, np.minimum(top, 820 - 300 + 30) * (1 - plat) + top * plat, top)
    m.land(_ends(m, top, xs).astype(int), 0, W)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 800) & ((m.xx < 300) | (m.xx > 1760)))
    hx = 1180
    g = m.surface_y(hx)
    fy = g - 46
    for sx in (hx - 60, hx, hx + 60):
        m.rect(sx - 6, fy, sx + 6, g + 10, mat=WOOD)
    m.rect(hx - 80, fy, hx + 80, fy + 10, mat=WOOD)
    m.ellipse(hx, fy - 50, 76, 56, mat=WOOD)
    m.rect(hx - 76, fy - 50, hx + 76, fy + 2, mat=WOOD)
    m.ellipse(hx, fy - 46, 62, 44, solid=False)
    m.rect(hx - 62, fy - 46, hx + 62, fy - 2, solid=False)
    m.rect(hx - 80, fy - 52, hx - 58, fy - 2, solid=False)             # doorway
    m.poly([(hx - 110, fy - 70), (hx, fy - 250), (hx + 110, fy - 70)], mat=WOOD)   # tall thatched cone
    m.rect(hx - 4, fy - 290, hx + 4, fy - 240, mat=WOOD)
    m.ellipse(hx, fy - 298, 10, 9, mat=BONE)                          # a skull on the spike
    m.light(hx + 10, fy - 30, 56, "fire", hx + 10, fy + 5)
    for x in (930, 1000, 1380, 1440):
        m.skull_totem(x, 3 if x in (1000, 1380) else 2)
    m.bone_fence(860, 960)
    m.bone_fence(1460, 1540)
    # the carved mask on its pole
    mx = 1300
    y = m.surface_y(mx) + 4
    m.rect(mx - 5, y - 150, mx + 5, y + 2, mat=WOOD)
    m.ellipse(mx, y - 180, 34, 48, mat=WOOD)
    m.ellipse(mx - 13, y - 192, 7, 9, solid=False)
    m.ellipse(mx + 13, y - 192, 7, 9, solid=False)
    m.rect(mx - 16, y - 160, mx + 16, y - 150, solid=False)
    for tx in range(mx - 14, mx + 15, 7):
        m.rect(tx, y - 160, tx + 3, y - 152, mat=BONE)
    m.light(mx, y - 192, 30, "fire", mx, y - 175)
    for x in (880, 1540, 520, 1700):
        m.torch(x)
    fx, fyy = 1050, m.surface_y(1050) + 4                              # fire pit
    m.ellipse(fx, fyy + 2, 26, 10, mat=STONE)
    m.ellipse(fx, fyy - 2, 18, 6, solid=False)
    m.light(fx, fyy - 16, 64, "fire", fx, fyy + 6)
    # the shrine in a cave under the hill, a way in from the left slope
    m.tunnel([(640, m.surface_y(640) + 10), (760, 700), (920, 740), (1060, 750)], 28)
    m.ellipse(1120, 740, 90, 50, solid=False)
    m.rect(1100, 770, 1140, 790, mat=STONE)
    m.ellipse(1120, 762, 10, 9, mat=BONE)
    m.light(1120, 740, 44, "candle", 1120, 785)
    for x, k in ((300, 1), (380, 2), (1860, 0)):
        m.tombstone(x, k)
    m.dead_tree(1760, 120)
    m.bones(70, 620)
    return m


def cathedral_ruins() -> Map:
    """The ruins of a great church: the west front still standing with its rose window and a pointed
    door, a nave of broken columns, two arches still up, a fallen column on the floor, the stump of
    the tower and its rubble, a crypt under the floor."""
    m = Map(9904)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 760, [(300, 170, 60), (1800, 160, 90)], 24)
    m.land(_ends(m, top, xs).astype(int), 0, W)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 800) & ((m.xx < 300) | (m.xx > 1760)))
    fl = int(min(m.surface_y(x) for x in range(480, 1600, 8))) + 2   # the floor: one level, earth filled up under it
    for x in range(470, 1610):
        m.solid[fl:m.surface_y(x) + 1, x] = True
        m.solid[:fl, x] = False
    m.rect(470, fl, 1610, fl + 14, mat=STONE)
    # the west front
    m.rect(470, fl - 420, 560, fl + 2, mat=STONE)
    m.poly([(470, fl - 420), (490, fl - 450), (515, fl - 432), (540, fl - 470), (560, fl - 440), (560, fl - 420)], mat=STONE)
    m.poly(m.gothic(486, 544, fl - 70), solid=False)                   # pointed door through it
    m.rect(486, fl - 70, 544, fl - 1, solid=False)
    m.rose_window(515, fl - 300, 40)
    m.rect(440, fl - 140, 470, fl + 2, mat=STONE)                     # buttress
    m.poly([(440, fl - 140), (470, fl - 200), (470, fl - 140)], mat=STONE)
    # the nave
    cols = [(640, 330, 0.0), (780, 330, 0.0), (920, 190, 1.0), (1060, 330, 0.0), (1200, 330, 0.0), (1340, 120, 1.2), (1480, 240, 0.8)]
    for x, h, br in cols:
        m.pillar(x, fl, h, 30, br)
    m.arch(640, 780, fl - 330 - 14, 18)
    m.arch(1060, 1200, fl - 330 - 14, 18)
    m.poly([(940, fl - 2), (948, fl - 30), (1150, fl - 46), (1150, fl - 18)], mat=STONE)   # a fallen column
    # the tower stump and its rubble
    m.rect(1560, fl - 260, 1680, fl + 2, mat=STONE)
    m.rect(1578, fl - 242, 1662, fl - 2, solid=False)
    m.poly([(1560, fl - 260), (1580, fl - 300), (1610, fl - 270), (1640, fl - 320), (1680, fl - 280), (1680, fl - 260)], mat=STONE)
    m.rect(1660, fl - 70, 1682, fl - 2, solid=False)
    m.rect(1578, fl - 130, 1630, fl - 120, mat=WOOD)
    for cx, cy, rx, ry in ((1730, fl + 10, 70, 34), (1790, fl + 24, 50, 30), (1700, fl - 10, 30, 22)):
        m.ellipse(cx, cy, rx, ry, mat=STONE)
    # the crypt under the floor: steps down by the door, a gallery, candles
    m.tunnel([(600, fl + 10), (640, fl + 70), (760, fl + 110)], 22)
    m.tunnel([(760, fl + 110), (1000, fl + 120), (1250, fl + 110), (1400, fl + 90)], 26)
    for x in (880, 1120):
        m.rect(x - 34, fl + 132, x + 34, fl + 148, mat=STONE)
        m.light(x, fl + 112, 36, "candle", x, fl + 140)
    for x, k in ((200, 0), (260, 1), (330, 2), (1850, 1), (1920, 0)):
        m.tombstone(x, k)
    m.dead_tree(380, 130)
    m.lantern(1530, 56)
    m.bones(70, fl + 160)
    return m


def castle_ruins() -> Map:
    """A ruined castle on a hill: the keep on top (hollow, wooden floors, its corner blown away),
    a curtain wall down the slope to a gate tower, a ditch of stakes with a broken drawbridge, a
    dungeon of cells under the keep, a fallen tower on the far side."""
    m = Map(9905)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 830, [(1120, 330, 360), (300, 140, 60)], 24)
    m.land(_ends(m, top, xs).astype(int), 0, W)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 820) & ((m.xx < 300) | (m.xx > 1780)))
    # the keep
    kx = 1120
    ky = int(max(m.surface_y(x) for x in range(kx - 140, kx + 140, 6))) + 6
    m.rect(kx - 160, ky - 10, kx + 160, ky + 60)
    m.rect(kx - 130, ky - 330, kx + 130, ky + 4, mat=STONE)
    m.rect(kx - 112, ky - 312, kx + 112, ky - 4, solid=False)
    for fy in (ky - 110, ky - 220):
        m.rect(kx - 112, fy, kx + 50, fy + 10, mat=WOOD)
    m.crenels(kx - 130, kx + 40, ky - 330)
    m.poly([(kx + 40, ky - 350), (kx + 135, ky - 350), (kx + 135, ky - 150), (kx + 90, ky - 200), (kx + 60, ky - 280)], solid=False)  # the blown corner
    m.rect(kx - 132, ky - 70, kx - 110, ky - 4, solid=False)
    m.rect(kx + 110, ky - 70, kx + 132, ky - 4, solid=False)
    for wy in (ky - 170, ky - 270):
        m.rect(kx - 132, wy, kx - 110, wy + 34, solid=False)
    m.light(kx - 60, ky - 150, 40, "torch", kx - 112, ky - 150)
    # the curtain wall down the left slope and the gate tower
    m.wall(640, kx - 160, 60)
    for x in range(640, kx - 170, 46):
        m.rect(x, m.surface_y(x + 6) - 14, x + 18, m.surface_y(x + 6) + 2, mat=STONE)
    tx = 600
    g = m.surface_y(tx) + 6
    m.rect(tx - 50, g - 230, tx + 50, g + 4, mat=STONE)
    m.rect(tx - 34, g - 214, tx + 34, g - 4, solid=False)
    m.rect(tx - 34, g - 120, tx + 34, g - 110, mat=WOOD)
    m.crenels(tx - 50, tx + 50, g - 230)
    m.poly(m.gothic(tx - 52, tx - 30, g - 50), solid=False)
    m.rect(tx - 52, g - 50, tx - 30, g - 2, solid=False)
    m.light(tx + 70, g - 120, 40, "torch", tx + 50, g - 120)
    # the ditch with stakes, the broken drawbridge
    dx0, dx1 = 400, 520
    for x in range(dx0, dx1):
        m.solid[: m.surface_y(x) + 70, x] = False
    for x in range(dx0 + 10, dx1 - 5, 22):
        y = m.surface_y(x) + 4
        m.poly([(x - 5, y), (x, y - 26), (x + 5, y)], mat=WOOD)
    by = m.surface_y(dx1 + 6) - 4
    m.poly([(dx1 + 4, by), (dx1 - 60, by + 26), (dx1 - 60, by + 36), (dx1 + 4, by + 10)], mat=WOOD)
    m.torch(360)
    # the dungeon under the keep: a corridor of cells with bars
    m.tunnel([(kx - 130, ky - 30), (kx - 120, ky + 60), (kx - 60, ky + 130)], 22)
    m.tunnel([(kx - 60, ky + 130), (kx + 160, ky + 140)], 26)
    for cx in (kx - 10, kx + 80):
        m.rect(cx - 26, ky + 160, cx + 26, ky + 210, solid=False)
        for bx in range(cx - 22, cx + 23, 11):
            m.rect(bx, ky + 156, bx + 3, ky + 200, mat=WOOD)
    m.light(kx + 140, ky + 130, 36, "torch", kx + 140, ky + 170)
    # the fallen tower on the right
    m.poly([(1440, m.surface_y(1440) + 4), (1460, m.surface_y(1460) - 150), (1530, m.surface_y(1530) - 120),
            (1540, m.surface_y(1540) + 4)], mat=STONE)
    m.poly([(1560, m.surface_y(1560) + 2), (1720, m.surface_y(1720) - 40), (1730, m.surface_y(1730) - 6),
            (1570, m.surface_y(1570) + 26)], mat=STONE)
    m.wall(1300, 1430, 40)
    for x, k in ((220, 0), (280, 2), (1800, 1), (1870, 0)):
        m.tombstone(x, k)
    m.dead_tree(1660, 120)
    m.bones(70, 620)
    return m


def temple_ruins() -> Map:
    """An old temple half sunk into the sea: three steps up to a platform of columns (some broken,
    one fallen), a piece of the roof still resting on three of them, an altar with a skull, fire
    bowls; on the right the platform slides into the water, column tops sticking out of the waves."""
    m = Map(9906)
    xs = np.arange(W, dtype=float)
    top = ridge_line(xs, m.rng, 800, [(820, 520, 140), (240, 140, 50)], 22)
    sink = np.clip((xs - 1360) / 300.0, 0, 1)
    top = top + sink * 260
    edge = np.clip((xs - 120) / 160.0, -1, 1)
    top = np.where(edge < 1, top + (1 - edge) * 260, top)
    m.land(top.astype(int), 0, 1900)
    n = fbm(W, H, m.rng)
    m.solid &= ~((n > 0.63) & (m.yy > 800) & (m.xx < 280))
    # the platform: three stone steps up, one level
    px0, px1 = 420, 1360
    py = int(min(m.surface_y(x) for x in range(px0, px1, 8))) - 6
    for x in range(px0 - 60, px1 + 60):
        m.solid[:py, x] = False if px0 <= x < px1 else m.solid[:py, x]
    for i, inset in enumerate((0, 22, 44)):
        y = py + 28 - i * 14
        m.rect(px0 - 60 + inset, y, px1 + 60 - inset, y + 16 + i * 14, mat=STONE)
    for x in range(px0 - 60, px1 + 60):
        top_here = m.surface_y(x)
        if top_here < H:
            m.solid[top_here:min(H, py + 120), x] = True
    py = m.surface_y((px0 + px1) // 2)
    cols = [(470, 250, 0.0), (580, 250, 0.0), (690, 250, 0.0), (800, 160, 1.0), (910, 250, 0.0), (1020, 90, 1.2),
            (1130, 210, 0.7), (1240, 250, 0.0)]
    for x, h, br in cols:
        m.pillar(x, py, h, 34, br)
    ey = py - 250 - 14
    m.rect(452, ey - 24, 708, ey, mat=STONE)                          # the roof beam on the three left columns
    m.poly([(446, ey - 24), (580, ey - 96), (714, ey - 24)], mat=STONE)
    m.poly([(468, ey - 30), (580, ey - 82), (692, ey - 30)], solid=False)
    m.rect(1222, ey - 24, 1290, ey, mat=STONE)                        # a scrap of beam on the last
    m.poly([(840, py - 2), (850, py - 34), (1000, py - 44), (1004, py - 12)], mat=STONE)   # a fallen column
    ax = 960                                                           # the altar and its skull
    m.rect(ax - 40, py - 40, ax + 40, py + 2, mat=STONE)
    m.rect(ax - 48, py - 48, ax + 48, py - 38, mat=STONE)
    m.ellipse(ax, py - 60, 12, 11, mat=BONE)
    m.light(ax, py - 70, 40, "candle", ax, py - 44)
    for x in (520, 1180):                                               # fire bowls
        m.rect(x - 4, py - 60, x + 4, py + 2, mat=STONE)
        m.ellipse(x, py - 66, 20, 10, mat=STONE)
        m.ellipse(x, py - 72, 14, 6, solid=False)
        m.light(x, py - 84, 56, "fire", x, py - 62)
    # in the sea on the right: column tops out of the water, a block to stand on
    for x, h in ((1560, 120), (1680, 80), (1800, 150)):
        m.pillar(x, WATER_Y + 60, h + 60, 30, 0.6 if h < 120 else 0.0)
    m.rect(1880, WATER_Y - 40, 2000, WATER_Y + 60, mat=STONE)
    # a sunken passage under the platform, a way in from the left
    m.tunnel([(330, m.surface_y(330) + 8), (440, py + 120), (700, py + 150), (980, py + 140), (1200, py + 170)], 26)
    m.light(700, py + 140, 36, "candle", 700, py + 178)
    for x, k in ((200, 1), (260, 0)):
        m.tombstone(x, k)
    m.dead_tree(320, 110)
    m.bones(60, py + 200)
    return m


MAPS = {"bone_hill": bone_hill, "twin_crypts": twin_crypts, "lantern_cliffs": lantern_cliffs,
        "ossuary_steps": ossuary_steps, "drowned_chapel": drowned_chapel, "bell_tower": bell_tower,
        "ghost_ship": ghost_ship, "catacombs": catacombs,
        # after pack v10 (2026-12-16)
        "cemetery": cemetery, "witch_hut": witch_hut, "witch_doctor": witch_doctor,
        "cathedral_ruins": cathedral_ruins, "castle_ruins": castle_ruins, "temple_ruins": temple_ruins}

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
        for lt in m.lights:                    # an anchor must sit on solid ground: move it to the nearest
            if not m.solid[min(H - 1, lt[5]), min(W - 1, lt[4])]:   # solid pixel within 16 px (else the glow is dropped)
                ys, xs2 = np.nonzero(m.solid[max(0, lt[5] - 16):lt[5] + 17, max(0, lt[4] - 16):lt[4] + 17])
                if len(xs2):
                    k = int(np.argmin((ys - 16) ** 2 + (xs2 - 16) ** 2))
                    lt[4], lt[5] = int(max(0, lt[4] - 16) + xs2[k]), int(max(0, lt[5] - 16) + ys[k])
                else:
                    print(f"  {mid}: light at {lt[:2]} has no ground near its anchor: dropped")
                    lt[3] = ""
        lights = [lt for lt in m.lights if lt[3]]
        data = {"skulls": m.skulls}
        if lights:
            data["lights"] = lights
        (OUT / f"{mid}.json").write_text(json.dumps(data) + "\n", encoding="utf-8")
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
