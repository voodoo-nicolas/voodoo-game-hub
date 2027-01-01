"""Turned (3D, id turned2): the map in her notebook, drawn from the real city (games/turned2/tex/map.webp).

    python tools/turned2_map.py [--keep] [--sheet out.jpg]

Run it again whenever houses or streets of the street / the market, the new quarter or the harbour change. 1. tools/turned2_light_dump.gd (headless
Godot) writes the triangles, 2. every triangle is drawn from above, the high ones over the low ones, 3. the heights and surfaces are
turned into an engraving: ink lines, hatched roofs, water lines along the quays, a thin wash of colour. The page of the notebook is
multiplied with it (white = nothing). There are no words in it: turned2_map.gd writes them over it, in the player's language.
FRAMES says which piece of which place lies where on the sheet; turned2_map.gd has the same numbers (tools/test_turned2_city.gd compares).
"""
import argparse
import os
import struct
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
TMP = os.path.join(tempfile.gettempdir(), "turned2_map")
OUT = os.path.join(ROOT, "games", "turned2", "tex", "map.webp")
SIZE = (2816, 2030)
# place: metres x0, z0, x1, z1 -> pixels x, y of the corner, pixels to the metre. "street" holds all four quarters (CITY), which have
# the same metres; the harbour and the sewer (drawn as a plan: plan()) are insets beside them, the sewer with the metres of the city
FRAMES = {"street": ((-122.0, -102.0, 128.0, 154.0), (10, 12), 7.8), "harbor": ((-8.0, -13.5, 108.0, 20.5), (1974, 1700), 7.1), "sewer": ((-95.0, -93.0, 153.0, 149.0), (1974, 12), 3.3)}
CITY = ("street", "works", "hill", "rail")
MIDDLE_EAST = 112.95                         # turned2_tunnels.gd middle(EAST).x
COBBLE, FLAG, DIRT, GRASS, GRAVEL = 0, 1, 16, 17, 27
rng = np.random.default_rng(1888)


def grow(a, r):
    """A mask, r pixels wider (a square brush: quick also for wide ones)."""
    r = max(1, int(r))
    for ax in (0, 1):
        a = np.pad(a, [(r, r) if i == ax else (0, 0) for i in (0, 1)], mode="edge")
        n = 1
        while n < 2 * r + 1:                                 # the window doubles with every step
            k = min(n, 2 * r + 1 - n)
            a = a[k:] | a[:-k] if ax == 0 else a[:, k:] | a[:, :-k]
            n += k
    return a


def thin(a, r):
    return ~grow(~a, r)


def opened(a, r):
    return grow(thin(a, r), r)


def closed(a, r):
    return thin(grow(a, r), r)


def read(place):
    d = open(os.path.join(TMP, place + ".geo"), "rb").read()
    nv, nt = struct.unpack_from("<II", d)
    v = np.frombuffer(d, "<f4", nv * 3, 8).reshape(-1, 3)
    i = np.frombuffer(d, "<u4", nt * 3, 8 + nv * 12).reshape(-1, 3)
    f = np.frombuffer(d, "u1", nt * 6, 8 + nv * 12 + nt * 12).reshape(-1, 6)
    return v[i], f


def above(place, box, s):
    """From above, s pixels to the metre: height, surface layer, kind."""
    t, f = read(place)
    x0, z0, x1, z1 = box
    w, h = round((x1 - x0) * s), round((z1 - z0) * s)
    p = np.dstack([(t[..., 0] - x0) * s, (t[..., 2] - z0) * s])
    lo, hi = p.min(1), p.max(1)
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    seen = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) > 0.12          # not edge-on, not a crumb
    seen &= (hi > 0).all(1) & (lo < (w, h)).all(1)
    my = t[..., 1].mean(1)
    seen &= ~((f[:, 3] == DIRT) & (np.abs(my + 0.10) < 0.02) & ((hi - lo).max(1) > 20 * s))     # the plain under the houses: nothing is there
    idx = np.nonzero(seen)[0]
    idx = idx[np.argsort(t[idx][:, :, 1].mean(1), kind="stable")]
    im = Image.new("I", (w, h), 0)
    dr = ImageDraw.Draw(im)
    q = p[idx].reshape(-1, 6).tolist()
    for k, pts in enumerate(q):
        dr.polygon(pts, fill=k + 1)
    ids = np.asarray(im)
    y = np.concatenate([[-9.0], t[idx][:, :, 1].mean(1)])[ids]
    # a big sloping triangle: the height in the pixel itself
    a, b, c = t[idx][:, 0], t[idx][:, 1], t[idx][:, 2]
    n = np.cross(b - a, c - a)
    n = np.concatenate([[[0, 1.0, 0]], n])
    a = np.concatenate([[[0, -9.0, 0]], a])
    gx, gz = np.meshgrid(np.arange(w) / s + x0, np.arange(h) / s + z0)
    ny = np.where(np.abs(n[:, 1]) < 1e-9, 1.0, n[:, 1])
    yy = a[ids, 1] - ((gx - a[ids, 0]) * n[ids, 0] + (gz - a[ids, 2]) * n[ids, 2]) / ny[ids]
    y = np.where(np.abs(yy - y) < 4.0, yy, y)
    lay = np.concatenate([[255], f[idx, 3]])[ids]
    kind = np.concatenate([[9], f[idx, 4]])[ids]
    return y.astype("f4"), lay, kind


def wob(shape, size, k):
    """Slow noise -k..k: nothing drawn by hand is quite straight."""
    a = rng.normal(size=(shape[0] // size + 3, shape[1] // size + 3))
    a = np.asarray(Image.fromarray(a.astype("f4")).resize((a.shape[1] * size, a.shape[0] * size), Image.BICUBIC))[: shape[0], : shape[1]]
    return a / max(1e-6, np.abs(a).max()) * k


def lines(shape, pitch, angle, width, bend):
    """Hatching: 1 on a line, 0 between, soft."""
    yy, xx = np.mgrid[0 : shape[0], 0 : shape[1]].astype("f4")
    u = xx * np.cos(angle) + yy * np.sin(angle) + bend
    d = np.abs((u / pitch) % 1.0 - 0.5) * pitch
    return np.clip(width - d + 0.5, 0, 1)


def both(box, m):
    """The four quarters on one sheet: every pixel from the place it belongs to (the same lines as in Tunnels.side)."""
    of = {p: above(p, box, m) for p in CITY}
    shape = of["street"][0].shape
    zz, xx = np.mgrid[0 : shape[0], 0 : shape[1]].astype("f4")
    x, z = xx / m + box[0], zz / m + box[1]
    works = np.where(x < 60.0, (z > 69.5) | (z > 57.0) & (x > 6.5), (z > 33.4) | (z > 28.5) & (x < MIDDLE_EAST))
    hill = (z < -11.0) & np.where(x < -2.5, (z < -16.4) | (x < -17.0), (z < -35.6) | (z < -22.5) & (x < 91.3))
    west = (x < -2.5) & (z > 57.0)
    rail = west & np.where(x > -30.0, (z > 68.0) | (x < -15.6), (z > 68.4) | (z > 63.6) & (x < -55.5))
    pick = np.select([hill, rail, works & ~west & (z >= -11.0)], [2, 3, 1], 0)
    return [np.choose(pick, [of[p][k] for p in CITY]) for k in range(3)]


def plan(box, m):
    """What lies under the city, as a builder would draw it: the walls in ink, the rock round them hatched, water in the middle."""
    t, f = read("sewer")
    x0, z0, x1, z1 = box
    w, h = round((x1 - x0) * m), round((z1 - z0) * m)
    sheet = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(sheet)
    p = np.dstack([(t[..., 0] - x0) * m, (t[..., 2] - z0) * m])
    low = t[..., 1].max(1) < 0.9
    for want, ink in ((low & (f[:, 4] != 4), 1), (low & (f[:, 4] == 4), 2)):
        for q in p[want].reshape(-1, 6).tolist():
            dr.polygon(q, fill=ink)
    a = np.asarray(sheet)
    room, wet = closed(a > 0, round(0.5 * m)), opened(a == 2, 1)
    bend = wob((h, w), 60, 2.0)
    near = nd.distance_transform_edt(~room) / m
    ink = lines((h, w), 0.95 * m, 0.80, 0.13 * m, bend) * np.clip(1.5 - near / 3.2, 0, 0.8) * ~room
    wall = grow(room, max(1, round(0.28 * m))) & ~room
    ink = np.maximum(ink, nd.gaussian_filter(wall.astype("f4"), 0.6) * 1.1)
    wash = np.ones((h, w, 3), "f4")
    wash[wet] *= np.array([0.60, 0.74, 0.76])
    ink = np.maximum(ink, wet * lines((h, w), 1.3 * m, np.pi / 2, 0.12 * m, bend) * 0.4)
    return np.clip(ink, 0, 1), wash


def engrave(y, lay, kind, m):
    """m = pixels to the metre. Gives ink 0..1 and a wash (rgb factors)."""
    sh = y.shape
    leaf = opened(kind == 1, 1) & (y > 1.6)
    ground = nd.uniform_filter((y < 2.0).astype("f4"), 5) > 0.5
    house = ~ground & ~leaf & (kind != 4) & (kind != 8)
    house = opened(house, round(0.35 * m))
    house = closed(house, round(0.25 * m))
    water = opened(kind == 4, 2) & ~house
    none = opened(closed(kind == 9, round(0.3 * m)), round(0.8 * m)) & ~house & ~water
    panes = opened(closed(kind == 3, round(0.7 * m)), round(0.8 * m))
    house &= ~panes
    leaf &= ~panes
    ink = np.zeros(sh, "f4")
    wash = np.ones(sh + (3,), "f4")
    bend = wob(sh, 90, 3.0) + wob(sh, 23, 1.0)
    # the roofs: the side away from the light (north-west) hatched closer
    ys = nd.gaussian_filter(np.where(house, y, 0), 0.16 * m)
    gz, gx = np.gradient(ys, 1.0 / m)
    lit = (-gx - gz) / np.sqrt(gx * gx + gz * gz + 1.0) / 1.42
    lit = np.clip(nd.zoom(nd.median_filter(lit[::3, ::3], 3), 3, order=0)[: sh[0], : sh[1]], -1, 1)
    steep = np.hypot(gx, gz)
    along = np.where(np.abs(gx) > np.abs(gz), lines(sh, 0.50 * m, 0.0 + 0.03, 0.045 * m, bend), lines(sh, 0.50 * m, np.pi / 2 + 0.03, 0.045 * m, bend))
    across = lines(sh, 0.62 * m, 0.80, 0.045 * m, bend)
    fine = lines(sh, 0.31 * m, 0.80, 0.042 * m, bend)
    tone = np.where(steep < 0.12, 0.40, np.clip(0.52 - lit * 0.75, 0.0, 1.0))
    ink = np.where(house, np.maximum(along * np.clip(tone * 1.1, 0.10, 0.75), np.maximum(across * np.clip(tone - 0.42, 0, 1) * 1.5, fine * np.clip(tone - 0.72, 0, 1) * 2.4)), ink)
    wash[house] *= np.array([0.93, 0.80, 0.70]) ** 0.55
    # ridges, chimneys, steps in the roofs
    j = nd.grey_dilation(np.where(house, y, 0), 3) - nd.grey_erosion(np.where(house, y, 0), 3)
    ink = np.maximum(ink, np.clip((j - 0.55) * 0.9, 0, 0.62) * house)
    # their shadow on the ground, to the south-east
    off = round(0.95 * m)
    sha = np.zeros(sh, bool)
    for k in range(1, off + 1, 2):
        sha[k:, k:] |= house[:-k, :-k]
    sha &= ~house
    ink = np.maximum(ink, sha * np.maximum(lines(sh, 0.27 * m, -0.80, 0.055 * m, bend) * 0.72, 0.16))
    # the outline, thicker on the shadow side
    out = grow(house, max(1, round(0.07 * m))) & ~thin(house, max(1, round(0.07 * m)))
    ink = np.maximum(ink, nd.gaussian_filter(out.astype("f4"), 0.5) * 1.05)
    edge = np.zeros(sh, bool)
    e = max(1, round(0.15 * m))
    edge[e:, e:] = house[:-e, :-e]
    ink = np.maximum(ink, (edge & ~house) * 0.95)
    # water: the shore, and lines that follow it further and further apart
    wet = closed(water, round(0.2 * m)) & ~house
    d = nd.distance_transform_edt(np.pad(wet, 1, mode="edge"))[1:-1, 1:-1] / m
    d = nd.gaussian_filter(d, 0.10 * m) + wob(sh, 60, 0.16) + wob(sh, 14, 0.05)
    lap = np.zeros(sh, "f4")
    at, gap = 0.34, 0.34
    while at < 40:
        lap = np.maximum(lap, np.clip(0.06 * m - np.abs(d - at) * m + 0.5, 0, 1) * max(0.20, 0.85 - at * 0.075))
        at += gap
        gap = min(1.9, gap * 1.17)
    broken = np.clip(wob(sh, 30, 1.0) * 2.0 + 0.95, 0.25, 1)
    ink = np.where(water, np.maximum(lap * broken, 0.03), ink)
    wash[water] *= np.array([0.72, 0.83, 0.87])
    shore = grow(water, 2) & ~thin(water, 1)
    ink = np.maximum(ink, nd.gaussian_filter(shore.astype("f4"), 0.6) * 0.95)
    # glass: the greenhouse, ribs and panes
    if panes.any():
        zz, xx = np.nonzero(panes)                             # (the whole house, also where the vines or the broken roof hide it)
        panes = np.zeros(sh, bool)
        panes[zz.min() : zz.max() + 1, xx.min() : xx.max() + 1] = True
        ink[panes] = 0
        yy, xx = np.nonzero(panes)
        rib = np.zeros(sh, "f4")
        cx = (xx.min() + xx.max()) / 2
        gx2 = np.mgrid[0 : sh[0], 0 : sh[1]].astype("f4")
        for g, p0 in ((1, cx), (0, yy.min())):
            u = np.abs((gx2[g] - p0 + 0.45 * m) % (0.9 * m) - 0.45 * m)
            rib = np.maximum(rib, np.clip(0.05 * m - u + 0.5, 0, 1) * 0.55)
        rib = np.maximum(rib, np.clip(0.11 * m - np.abs(gx2[1] - cx), 0, 1))
        rim2 = grow(panes, round(0.10 * m)) & ~thin(panes, round(0.06 * m))
        ink = np.where(panes, rib, ink)
        ink = np.maximum(ink, rim2 * 1.0)
        wash[panes] = np.array([0.80, 0.93, 0.95])
    # what nobody can walk to: roofs behind roofs, thinner ink (they are only there so that the city does not end)
    if none.sum() > 40 * m * m:
        room = thin(none, round(0.9 * m))
        far = Image.new("L", (sh[1], sh[0]), 0)
        plot = Image.new("L", (sh[1], sh[0]), 0)
        dr, dp = ImageDraw.Draw(far), ImageDraw.Draw(plot)
        zz = rng.uniform(-3, 0)
        while zz * m < sh[0]:
            deep = rng.uniform(7.0, 9.5)
            x = rng.uniform(-6, 0)
            while x * m < sh[1]:
                wide = rng.uniform(5.0, 9.0)
                if rng.random() > 0.10:
                    dz = rng.uniform(-0.5, 0.5)
                    q = [int(v * m) for v in (x, zz + dz, x + wide, zz + dz + deep)]
                    part = room[max(0, q[1]) : max(0, q[3]), max(0, q[0]) : max(0, q[2])]
                    if part.size and part.all():
                        dp.rectangle(q, fill=255)
                        w1 = max(1, round(0.07 * m))
                        if rng.random() < 0.6:                                     # the ridge runs along the street, or across
                            c = (q[1] + q[3]) // 2
                            for k in range(c, q[3], round(0.42 * m)):
                                dr.line([q[0], k, q[2], k], fill=70, width=w1)
                            dr.line([q[0], c, q[2], c], fill=150, width=w1)
                        else:
                            c = (q[0] + q[2]) // 2
                            for k in range(c, q[2], round(0.42 * m)):
                                dr.line([k, q[1], k, q[3]], fill=70, width=w1)
                            dr.line([c, q[1], c, q[3]], fill=150, width=w1)
                        dr.rectangle(q, outline=175, width=w1)
                        cx, cz = q[0] + rng.uniform(0.15, 0.85) * (q[2] - q[0]), q[1] + rng.uniform(0.3, 0.7) * (q[3] - q[1])
                        dr.rectangle([cx - 0.4 * m, cz - 0.3 * m, cx + 0.4 * m, cz + 0.3 * m], outline=150, fill=60, width=w1)
                x += wide + (rng.uniform(1.5, 4.0) if rng.random() < 0.16 else 0.0)
            zz += deep + rng.choice([2.6, 4.2, 4.2])
        ink = np.maximum(ink, np.asarray(far, "f4") / 255 * 0.72 * none)
        wash[(np.asarray(plot) > 0) & none] = np.array([0.95, 0.90, 0.83])
    # grass: a wash and little strokes; trees: a scalloped ring with its shadow side filled
    grass = opened((lay == GRASS) & ground, 3) & ~water & (y > -0.3)
    wash[grass] *= np.array([0.87, 0.92, 0.76])
    yy, xx = np.nonzero(grass)
    if len(yy):
        pick = rng.choice(len(yy), size=min(len(yy), int(len(yy) / (m * m) * 2.2)), replace=False)
        tuft = Image.new("L", (sh[1], sh[0]), 0)
        dr = ImageDraw.Draw(tuft)
        for k in pick:
            cx, cy = xx[k], yy[k]
            for a in (-0.22, 0.0, 0.22):
                dr.line([cx + a * m * 0.4, cy, cx + a * m, cy - 0.30 * m], fill=150, width=max(1, round(0.045 * m)))
        ink = np.maximum(ink, np.asarray(tuft, "f4") / 255 * ~house * ~water)
    lab, n = nd.label(opened(closed(leaf, round(0.35 * m)), round(0.45 * m)))
    tree = Image.new("L", (sh[1], sh[0]), 0)
    mask = Image.new("L", (sh[1], sh[0]), 0)
    dr, dm = ImageDraw.Draw(tree), ImageDraw.Draw(mask)
    for sl, k in zip(nd.find_objects(lab), range(1, n + 1)):
        part = lab[sl] == k
        area = part.sum() / (m * m)
        if area < 1.2:
            continue
        # a long bed of leaves is several crowns
        pts = np.argwhere(part)
        c = pts[rng.choice(len(pts), size=max(1, min(9, round(area / 14))), replace=False)] if area > 24 else [pts.mean(0)]
        for q in c:
            cy, cx = q[0] + sl[0].start, q[1] + sl[1].start
            r = min(2.3, max(0.7, (area / len(c) / np.pi) ** 0.5)) * m
            lobes = 9
            ring = [(cx + np.cos(a) * r * (0.90 + 0.14 * abs(np.sin(a * lobes / 2 + k))), cy + np.sin(a) * r * (0.90 + 0.14 * abs(np.sin(a * lobes / 2 + k)))) for a in np.linspace(0, 2 * np.pi, 60)]
            dm.polygon(ring, fill=255)
            dr.polygon(ring, fill=8)
            dr.line(ring + ring[:1], fill=235, width=max(2, round(0.10 * m)))
            for i in range(26):
                a = rng.uniform(-0.6, 2.2)
                f = rng.uniform(0.35, 0.92)
                x, z = cx + np.cos(a) * r * f, cy + np.sin(a) * r * f
                dr.arc([x - 0.17 * m, z - 0.17 * m, x + 0.17 * m, z + 0.17 * m], 20, 200, fill=205, width=max(1, round(0.05 * m)))
    mk = np.asarray(mask, "f4") / 255
    ink = ink * (1 - mk) + np.asarray(tree, "f4") / 255
    wash = np.where((mk > 0.5)[..., None], np.array([0.80, 0.88, 0.66]), wash)
    # the paving: a few stones here and there, so that a street is not empty paper; lower walls and railings as lines
    street = ground & ~grass & ~water & ~none & (mk < 0.5) & (y > -0.4) & (kind != 8)
    dots = nd.gaussian_filter((rng.random(sh) > 1 - 1.1 / (m * m)).astype("f4"), 0.075 * m)
    ink = np.maximum(ink, street * np.clip(dots / max(1e-6, dots.max()) * 1.1, 0, 0.42))
    low = np.where(ground & ~water, y, 0)
    step = nd.grey_dilation(low, 3) - nd.grey_erosion(low, 3)
    ink = np.maximum(ink, np.clip((step - 0.07) * 4.0, 0, 0.34) * street)
    kerb = grow((lay == FLAG) & ground, 2) & grow((lay == COBBLE) & ground, 2)
    ink = np.maximum(ink, kerb * street * 0.36)
    way = opened((lay == GRAVEL) | (lay == DIRT) & ground, 2) & ground
    rim = grow(way, 1) & ~way & grass
    ink = np.maximum(ink, rim * 0.6)
    return np.clip(ink, 0, 1), wash


def rose(dr, c, r):
    """A compass rose; north is up."""
    for k, (n, f) in enumerate([(4, 0.62), (4, 1.0)]):
        for i in range(n):
            a = i * np.pi / 2 + (np.pi / 4 if k == 0 else 0)
            tip = (c[0] + np.sin(a) * r * f, c[1] - np.cos(a) * r * f)
            for s in (-1, 1):
                b = a + s * np.pi / 4
                side = (c[0] + np.sin(b) * r * 0.20, c[1] - np.cos(b) * r * 0.20)
                dr.polygon([c, tip, side], fill=(58, 40, 30) if s > 0 else (244, 240, 230), outline=(58, 40, 30))
    for f, w in ((0.74, 3), (0.80, 7)):
        dr.ellipse([c[0] - r * f, c[1] - r * f, c[0] + r * f, c[1] + r * f], outline=(58, 40, 30), width=w // 2)
    for i in range(48):
        a = i * np.pi / 24
        dr.line([c[0] + np.sin(a) * r * 0.74, c[1] - np.cos(a) * r * 0.74, c[0] + np.sin(a) * r * 0.80, c[1] - np.cos(a) * r * 0.80], fill=(58, 40, 30), width=3 if i % 2 else 5)


def draw(job):
    place, box, m, keep = job
    global rng
    rng = np.random.default_rng(1888 + len(place))
    kept = os.path.join(TMP, place + ".npz")
    if place == "sewer":
        ink, wash = plan(box, m)
    elif keep and os.path.exists(kept) and list(np.load(kept)["box"]) == [*box, m]:
        q = np.load(kept)
        y, lay, kind = q["y"], q["lay"], q["kind"]
    else:
        y, lay, kind = both(box, m) if place == "street" else above(place, box, m)
        np.savez(kept, y=y, lay=lay, kind=kind, box=np.array([*box, m]))
    if place != "sewer":
        ink, wash = engrave(y, lay, kind, m)
    h, w = ink.shape
    yy, xx = np.mgrid[0:h, 0:w].astype("f4")
    # the drawing ends raggedly before the edge, like a plate that was not wiped quite clean
    d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / m + wob((h, w), 70, 1.5) + wob((h, w), 19, 0.6)
    fade = np.clip((d - 1.6) / 3.2, 0, 1) ** 0.8
    dark = np.array([0.20, 0.135, 0.095], "f4")
    out = (1 + (wash - 1) * fade[..., None]) * (1 - (ink * fade)[..., None] * (1 - dark))
    return (np.clip(out, 0, 1) * 255 + 0.5).astype("u1")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--keep", action="store_true", help="use the shapes of the last run")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    os.makedirs(TMP, exist_ok=True)
    if not a.keep:
        import hub

        code, out = hub.run_godot("--script", "res://tools/turned2_light_dump.gd", "--", TMP, *dict.fromkeys([*FRAMES, *CITY]), timeout=600)
        if code:
            sys.exit(out)
    ss = 2
    big = np.full((SIZE[1] * ss, SIZE[0] * ss, 3), 255, "u1")
    t0 = time.time()
    with ProcessPoolExecutor(2) as pool:
        done = pool.map(draw, [(p, f[0], f[2] * ss, a.keep) for p, f in FRAMES.items()])
        for (place, (box, at, _s)), q in zip(FRAMES.items(), done):
            to = big[at[1] * ss : at[1] * ss + q.shape[0], at[0] * ss : at[0] * ss + q.shape[1]]
            to[:] = np.minimum(to, q)
            print(place, q.shape[1] // ss, "x", q.shape[0] // ss, "at", at, round(time.time() - t0), "s")
    im = Image.fromarray(big)
    dr = ImageDraw.Draw(im)
    rose(dr, (2130 * ss, 1180 * ss), 150 * ss)
    im = im.resize(SIZE, Image.LANCZOS)
    im.save(OUT, "webp", quality=88, method=4)
    print(OUT, os.path.getsize(OUT) // 1024, "KB")
    if a.sheet:
        page = np.array([0xD9, 0xC9, 0xA6], "f4") / 255
        Image.fromarray((np.asarray(im, "f4") * page).astype("u1")).save(a.sheet, quality=90)


if __name__ == "__main__":
    main()
