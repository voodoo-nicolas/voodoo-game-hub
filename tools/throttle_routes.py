"""Throttle: drafts the one-way courses (point to point, tight trails) and writes them into throttle_tracks.gd.

    python tools/throttle_routes.py [--write] [picture.png]

A course is a list of SET PIECES in the order they are ridden: a climb, a long run down, a jump line, a river, a boulder
field, hairpins... Each piece gives its stretch of trail as [metres, degrees it bends (+ = right), metres it climbs], the
features that stand on it and what the ground is made of. Only how much the bends turn comes from the seed; a draft that
comes too close to itself (further away where one stretch lies much higher than the other) is thrown away.
throttle_tracks.gd does not need this tool: the printed data may be edited by hand.
"""
import math
import random
import re
import sys

DATA = "scripts/games/throttle/throttle_tracks.gd"
SEP = 27.0
HOLD = 125.0            # it never turns further than this from its general direction, except in a hairpin

COURSES = {
    # id: (seed, height of the lowest point, pieces)
    "timberline": (4, 8, "esses climb kicker stream:1.1 hairpins garden climb mega run river bends cliff:6 climb table logs run gorge esses whoops mega"),
    "redrock": (11, 6, "mega run garden bends gorge climb drop esses sand whoops cliff:7 climb kicker run table hairpins gorge climb run mega"),
    "riverrun": (3, 5, "river bends kicker run stream:1.2 logs climb gorge esses river mud table run hairpins stream:1.1 climb cliff:5 river whoops mega"),
    "frostpeak": (8, 10, "kicker run hairpins cliff:7 bends ice run climb mega esses garden run stream:1 ledge climb cliff:8 run ice mega"),
    "emberline": (6, 8, "bends lava climb garden kicker run lava hairpins cliff:6 whoops climb gorge run table esses lava climb run mega"),
    "elkpass": (21, 10, "stream:1 climb logs bends climb garden kicker hairpins climb table cliff:6 run esses river run ledge mud gorge run mega"),
    "wolfcreek": (15, 6, "stream:1.2 bends river logs run garden kicker stream:1.1 mud climb gorge esses river hairpins climb cliff:5 run whoops river table"),
    "brokenridge": (33, 9, "garden climb kicker bends cliff:7 garden climb gorge hairpins ledge run mega climb cliff:8 esses garden run stream:1 climb run mega"),
    "sidewinder": (42, 6, "esses sand kicker run hairpins garden climb table bends whoops cliff:6 run drop sand climb gorge esses run mega"),
    "vinedrop": (27, 5, "stream:1.1 esses mud climb kicker run river logs bends gorge climb table hairpins mud cliff:6 run stream:1.2 whoops mega"),
    "icefall": (19, 10, "bends ice kicker run garden climb cliff:8 hairpins ice run stream:1 ledge esses climb table run ice mega"),
    "ashfall": (52, 8, "lava esses climb kicker garden run lava bends hairpins gorge climb table cliff:7 run whoops lava climb run mega"),
}


def link(r, head, aim):
    """a bend between two set pieces, towards where the course is going now"""
    t = max(-88, min(88, aim - head + r.randint(-12, 12)))
    if abs(t) < 24:
        return []
    return [[max(20, int(abs(t) * r.uniform(0.40, 0.56))), t, -0.01]]


def piece(r, what, head):
    """(stretch [[metres, degrees, slope]], features [(metres in, kind, size)], ground [(metres in, metres, what, from, to)])"""
    name, _, size = what.partition(":")
    size = float(size) if size else 0.0
    s = -1 if head > 20 else (1 if head < -20 else r.choice((-1, 1)))
    few = r.randint(-7, 7)
    if name == "climb":
        a, b = r.randint(38, 52), r.randint(34, 46)
        g = r.uniform(0.30, 0.36)
        return [[14, 0, 0.1], [a, s * r.randint(8, 30), g], [b, -s * r.randint(6, 26), g], [16, 0, 0.02]], [], [(20, 60, "GRAVEL", -1.0, 1.0)] if r.random() < 0.5 else []
    if name == "run":
        out, m = [[16, 0, -0.08]], 0
        for _ in range(r.randint(3, 4)):
            out.append([r.randint(46, 60), s * r.randint(34, 70), -r.uniform(0.235, 0.29)])
            s = -s
        return out + [[20, 0, -0.05]], [], []
    if name == "mega":
        return [[26, few, 0.0], [92, 0, -0.03], [16, 0, 0.0]], [(24, "mega", 3.4)], []
    if name == "table":
        return [[18, few, 0.0], [76, 0, -0.03]], [(18, "table", 2.2)], []
    if name == "kicker":
        return [[16, 0, 0.02], [26, 0, 0.0], [34, 0, -0.09]], [(18, "kicker", 1.5)], []
    if name == "drop":
        return [[14, 0, 0.0], [70, few // 2, -0.05]], [(14, "drop", 3.4)], []
    if name == "ledge":
        return [[16, 0, -0.04], [40, few, -0.06]], [(16, "ledge", 2.0)], []
    if name == "cliff":
        return [[22, 0, 0.0], [int(12 + 4.4 * size) + 22, 0, 0.0]], [(20, "cliff", size)], []
    if name == "gorge":
        return [[26, 0, 0.0], [70, 0, 0.0]], [(22, "gorge", 2.6)], []
    if name == "lava":
        return [[20, 0, 0.0], [54, 0, 0.0]], [(18, "lava", 1.7)], []
    if name == "river":
        return [[20, few, -0.03], [56, 0, 0.0], [16, few, 0.02]], [(20, "river", 1.1)], []
    if name == "stream":
        return [[18, few, -0.03], [36, 0, 0.0], [14, few, 0.02]], [(18, "stream", size)], []
    if name == "garden":
        t = r.randint(10, 24)
        return [[14, 0, 0.02], [32, s * t, 0.03], [32, -s * t, 0.03], [10, 0, 0.0]], [(15, "garden", 0.36)], [(8, 74, "ROCK", -1.0, 1.0)]
    if name == "logs":
        return [[30, s * 24, 0.02], [34, -s * 30, 0.03]], [(12, "log", 0.5), (40, "log", 0.55)], []
    if name == "whoops":
        return [[12, 0, 0.0], [44, 0, 0.0]], [(12, "whoops", 5)], []
    if name in ("sand", "mud", "ice"):
        return [[24, s * 34, 0.0], [34, -s * 50, 0.0]], [], [(8, 44, name.upper(), -1.0, 1.0)]
    if name == "bends":
        return [[r.randint(40, 56), s * r.randint(44, 74), 0.03], [r.randint(36, 50), -s * r.randint(36, 66), -0.03]], [], [(10, 44, "ROCK", -1.0, 1.0)]
    if name == "esses":
        t = r.randint(38, 56)
        return [[22, s * t, 0.04], [30, -s * int(t * 1.75), 0.04], [28, s * int(t * 1.5), 0.03], [20, -s * int(t * 0.7), 0.02]], [], []
    if name == "hairpins":
        a, b = r.randint(148, 170), r.randint(142, 165)
        return [[18, 0, 0.0], [31, s * a, -0.05], [r.randint(40, 58), few, -0.06], [31, -s * b, -0.05], [16, 0, 0.0]], [], []
    raise SystemExit("what is a " + what)


def walk(path):
    x = z = h = a = 0.0
    pts = []
    for m, t, g in path:
        for _ in range(m):
            a += math.radians(t) / m
            x += math.cos(a)
            z += math.sin(a)
            h += g
            pts.append((x, z, h))
    return pts


def clear(old, new):
    """is every new point far enough from the points long before it?"""
    whole = old + new
    for j in range(len(old) - len(old) % 3, len(whole), 3):
        x, z, h = whole[j]
        for i in range(0, j - 60, 3):
            p = whole[i]
            need = SEP + 0.8 * abs(p[2] - h)
            if abs(p[0] - x) < need and abs(p[1] - z) < need and math.hypot(p[0] - x, p[1] - z) < need:
                return False
    return True


def draft(seed, names):
    for go in range(400):
        r = random.Random(seed * 1000 + go)
        path, feats, ground, head = [[62, 0, 0.0]], [], [], 0.0
        pts = [(-64.0 + i, 0.0, 0.0) for i in range(64)] + walk(path)
        ok, aim, left = True, 0, 1
        for name in names:
            left -= 1
            if left <= 0:                                          # every other piece or so the course heads somewhere else
                aim, left = (r.randint(40, 92) if aim <= 0 else -r.randint(40, 92)), r.randint(1, 2)
            for _ in range(30):
                way = link(r, head, aim)
                bit, f, g = piece(r, name, head + sum(p[1] for p in way))
                skip = sum(p[0] for p in way)
                bit, f, g = way + bit, [(q[0] + skip,) + q[1:] for q in f], [(q[0] + skip,) + q[1:] for q in g]
                turn = sum(p[1] for p in bit)
                if abs(head + turn) > HOLD:
                    continue
                last = name == names[-1]
                all_ = [(-64.0 + i, 0.0, 0.0) for i in range(64)] + walk(path + bit + ([[34, 0, 0.0], [80, 0, 0.0]] if last else []))
                if not clear(all_[:len(pts)], all_[len(pts):]):
                    continue
                at = sum(p[0] for p in path)
                feats += [(at + q[0], q[1], q[2]) for q in f]
                ground += [(at + q[0],) + q[1:] for q in g]
                path, head, pts = path + bit, head + turn, all_
                break
            else:
                ok = False
                break
        if ok:
            return path + [[34, 0, 0.0]], feats, ground, go
    raise SystemExit("no draft for seed %d" % seed)


def main():
    src = open(DATA, encoding="utf-8").read()
    shapes = {}
    for name, (seed, low, pieces) in COURSES.items():
        path, feats, ground, go = draft(seed, pieces.split())
        pts = walk(path)
        cliffs = [(m, k, z) for m, k, z in feats if k in ("cliff", "ledge")]
        # what the cliffs take away counts for the lowest point too
        lowest = min(p[2] - sum(z * (1.2 if k == "ledge" else 1.0) for m, k, z in cliffs if m < i) for i, p in enumerate(pts))
        high = round(low - lowest)
        course = len(pts) - 1
        out = [[m, t, round(g * m, 1)] for m, t, g in path]
        line = '"high": %d, "path": %s,' % (high, str(out).replace(" ", ""))
        fl = '"feats": [%s],' % ", ".join('[%.4f, "%s", %s]' % (m / course, k, str(z).rstrip("0").rstrip(".") if isinstance(z, float) else z) for m, k, z in feats)
        pl = '"patches": [%s]},' % ", ".join("[%.4f, %d, %s, %s, %s]" % ((m / course,) + tuple(q)) for m, *q in ground)
        print("%s: %d m, starts %d m up, %d features, try %d" % (name, course, high, len(feats), go))
        shapes[name] = pts
        pat = re.compile(r'(\{"id": "%s".*\n)\t\t"high":.*\n\t\t"feats":.*\n\t\t"patches":.*\n' % name)
        assert len(pat.findall(src)) == 1, name
        src = pat.sub(lambda q: q[1] + "\t\t" + line + "\n\t\t" + fl + "\n\t\t" + pl + "\n", src)
    if "--write" in sys.argv:
        open(DATA, "w", encoding="utf-8", newline="\n").write(src)
        print("written to", DATA)
    pics = [a for a in sys.argv[1:] if a.endswith(".png")]
    if pics:
        from PIL import Image, ImageDraw
        im = Image.new("RGB", (1600, 1000), (30, 40, 30))
        d = ImageDraw.Draw(im)
        for i, (name, pts) in enumerate(shapes.items()):
            lx, lz, lh = min(p[0] for p in pts), min(p[1] for p in pts), min(p[2] for p in pts)
            k = 360 / max(max(p[0] for p in pts) - lx, max(p[1] for p in pts) - lz)
            ox, oy = (i % 4) * 400 + 15, (i // 4) * 500 + 20
            d.line([(ox + (p[0] - lx) * k, oy + (p[1] - lz) * k) for p in pts], fill=(240, 180, 90), width=max(int(7 * k), 2))
            d.line([(ox + q * 370 / len(pts), oy + 470 - (p[2] - lh) * 0.6) for q, p in enumerate(pts)], fill=(120, 200, 255), width=2)
            d.text((ox, oy - 14), "%s %.0f m wide view" % (name, 360 / k), fill=(255, 255, 255))
        im.save(pics[0])


if __name__ == "__main__":
    main()
