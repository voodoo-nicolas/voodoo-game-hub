"""Throttle: drafts the one-way courses (point to point, tight trails) and prints them for throttle_tracks.gd.

    python tools/throttle_routes.py [picture.png]

A course is a "path": [metres, degrees it bends (+ = right), metres it climbs] pieces, ridden one after the other. The bends
come from a small set of figures (straight, sweep, esses, hairpin pair, kink) put together at random from a seed; a draft
that comes too close to itself is thrown away. Heights follow the profile written per course. Edit the printed data freely:
throttle_tracks.gd does not need this tool.
"""
import math
import random
import sys

COURSES = {
    # id: seed, metres, how tight 0..1, profile [(share of the course, height)]
    "timberline": (4, 2000, 0.55, [(0, 6), (0.12, 8), (0.45, 62), (0.6, 78), (0.72, 74), (1, 96)]),
    "redrock": (11, 2200, 0.45, [(0, 60), (0.2, 52), (0.35, 58), (0.6, 22), (0.75, 12), (1, 6)]),
    "riverrun": (3, 2050, 0.45, [(0, 44), (0.25, 34), (0.4, 36), (0.7, 14), (1, 5)]),
    "frostpeak": (8, 2300, 0.6, [(0, 128), (0.2, 108), (0.3, 110), (0.6, 60), (0.7, 58), (1, 12)]),
    "emberline": (6, 2050, 0.5, [(0, 74), (0.3, 48), (0.45, 54), (0.7, 26), (1, 9)]),
    "elkpass": (21, 2200, 0.6, [(0, 12), (0.15, 18), (0.5, 88), (0.58, 92), (0.8, 52), (1, 34)]),
    "wolfcreek": (15, 2000, 0.7, [(0, 30), (0.2, 22), (0.4, 24), (0.6, 12), (0.8, 16), (1, 8)]),
    "brokenridge": (33, 2450, 0.65, [(0, 64), (0.25, 104), (0.4, 98), (0.55, 112), (0.8, 58), (1, 26)]),
}
SEP = 25.0
HOLD = 95.0            # it never turns further than this from its general direction, except in a hairpin


def figure(r, tight, head):
    """a few pieces [metres, degrees]"""
    s = -1 if head > 25 else (1 if head < -25 else r.choice((-1, 1)))
    k = r.random()
    if k < 0.20:
        return [[r.randint(30, 62), r.randint(-9, 9)]]
    if k < 0.36:
        return [[r.randint(36, 58), s * r.randint(42, 78)]]
    if k < 0.36 + 0.34 * tight:                                    # a hairpin pair: out and back
        a, b = r.randint(148, 172), r.randint(140, 165)
        gap = r.randint(34, 58)
        return [[r.randint(14, 24), 0], [r.randint(29, 34), s * a], [gap, r.randint(-6, 6)], [r.randint(29, 34), -s * b], [r.randint(12, 22), 0]]
    if k < 0.80:                                                   # esses
        t = r.randint(38, 62)
        return [[r.randint(18, 24), s * t], [r.randint(24, 32), -s * int(t * 1.75)], [r.randint(22, 30), s * int(t * 1.5)], [r.randint(16, 22), -s * int(t * 0.7)]]
    return [[r.randint(11, 15), s * r.randint(28, 46)], [r.randint(16, 30), 0]]


def walk(path):
    x = z = 0.0
    a = 0.0
    pts = []
    for m, t in path:
        n = max(int(m), 1)
        for _ in range(n):
            a += math.radians(t) / n
            x += math.cos(a) * m / n
            z += math.sin(a) * m / n
            pts.append((x, z))
    return pts


def clear(pts, sep):
    q = pts[::3]
    for i in range(len(q)):
        for j in range(i + 20, len(q)):
            if abs(q[i][0] - q[j][0]) < sep and abs(q[i][1] - q[j][1]) < sep and math.dist(q[i], q[j]) < sep:
                return False
    return True


def draft(seed, metres, tight):
    r = random.Random(seed)
    for _ in range(4000):
        path = [[62, 0]]
        got, head, fails = 62, 0.0, 0
        while got < metres and fails < 60:
            fig = figure(r, tight, head)
            turn = sum(p[1] for p in fig)
            if abs(head + turn) > HOLD:
                fails += 1
                continue
            new = path + fig
            if not clear([(-64 + i, 0) for i in range(64)] + walk(new + [[70, 0]]), SEP):
                fails += 1
                continue
            path, head, got = new, head + turn, got + sum(p[0] for p in fig)
        if got >= metres:
            return path + [[34, 0]]
    raise SystemExit("no draft for seed %d" % seed)


def height(prof, u):
    for (a, ha), (b, hb) in zip(prof, prof[1:]):
        if u <= b:
            t = (u - a) / (b - a)
            t = t * t * (3 - 2 * t) * 0.5 + t * 0.5
            return ha + (hb - ha) * t
    return prof[-1][1]


def main():
    done = {}
    for name, (seed, metres, tight, prof) in COURSES.items():
        path = draft(seed, metres, tight)
        total = sum(p[0] for p in path)
        s, out, h = 0.0, [], prof[0][1]
        for m, t in path:
            s += m
            g = round(height(prof, s / total), 1)
            out.append([m, t, round(g - h, 1)])
            h = g
        done[name] = (out, prof)
        steep = max(abs(p[2]) / p[0] for p in out)
        print('%s: %d m, steepest %.2f, hairpins %d\n\t\t"high": %s, "path": %s,' % (name, total, steep, sum(abs(p[1]) > 130 for p in out), prof[0][1], str(out).replace(" ", "")))
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        im = Image.new("RGB", (1600, 800), (30, 40, 30))
        d = ImageDraw.Draw(im)
        for i, (name, (out, prof)) in enumerate(done.items()):
            pts = walk([p[:2] for p in out])
            lx, lz = min(p[0] for p in pts), min(p[1] for p in pts)
            k = 370 / max(max(p[0] for p in pts) - lx, max(p[1] for p in pts) - lz)
            ox, oy = (i % 4) * 400 + 15, (i // 4) * 400 + 20
            d.line([(ox + (p[0] - lx) * k, oy + (p[1] - lz) * k) for p in pts], fill=(240, 180, 90), width=max(int(8 * k), 2))
            d.text((ox, oy - 14), "%s %.0f m wide view" % (name, 370 / k), fill=(255, 255, 255))
        im.save(sys.argv[1])


if __name__ == "__main__":
    main()
