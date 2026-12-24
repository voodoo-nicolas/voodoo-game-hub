#!/usr/bin/env python3
"""Digit Danger levels: makes a pool of grids, rates each one, writes the ramp into
scripts/games/digit_danger/digit_danger_levels.gd.

  python tools/gen_digit_danger_levels.py [--seconds 50] [--jobs 4]

A grid: digits 1-9, a keep/erase answer, and N connected colour areas. Every row, column and area
shows the sum of its kept digits. A grid is accepted only when it can be solved one line at a time
with no guess (solve() below); that also proves it has exactly one answer. `hardness` adds up how
many open cells and how many possible combinations the EASIEST next deduction has, step by step.
Level text: "<size>;<digits>;<answer 0/1>;<area letters>", row by row.
"""
import argparse, math, multiprocessing as mp, random, sys, time
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "scripts/games/digit_danger/digit_danger_levels.gd"
# level number up to and including -> board sizes used there
BANDS = [(4, [5]), (9, [6]), (20, [7]), (45, [7, 8]), (120, [8, 8, 9]), (500, [8, 9, 9])]
COUNT = 500
DANGER_EVERY = 10      # every 10th level is taken from further up the ramp


def areas(n, rnd):
    """n connected areas; each takes a turn growing, so sizes stay near n."""
    cells = list(range(n * n))
    own = [-1] * (n * n)
    for a, c in enumerate(rnd.sample(cells, n)):
        own[c] = a
    size = [1] * n
    left = n * n - n
    while left:
        opts = {}
        for c in cells:
            if own[c] < 0:
                continue
            x, y = c % n, c // n
            for d, ok in ((c - 1, x > 0), (c + 1, x < n - 1), (c - n, y > 0), (c + n, y < n - 1)):
                if ok and own[d] < 0:
                    opts.setdefault(own[c], []).append(d)
        a = min(opts, key=lambda k: size[k] + rnd.random() * 3)
        own[rnd.choice(opts[a])] = a
        size[a] += 1
        left -= 1
    if min(size) < 3 or max(size) > n + 2:
        return None
    return own


def groups_of(n, own):
    g = [[r * n + c for c in range(n)] for r in range(n)] + [[r * n + c for r in range(n)] for c in range(n)]
    ar = [[] for _ in range(n)]
    for c, a in enumerate(own):
        ar[a].append(c)
    return g + ar


def solve(dig, target, groups, member):
    """Returns (open cells left, hardness, steps). Always takes the easiest line that settles something."""
    state = [-1] * len(dig)
    need = list(target)
    open_ = [list(g) for g in groups]
    found = {}                 # group -> (cost, [(cell, value)...]) or None; dropped when the group changes
    hard = 0.0
    steps = 0
    left = len(dig)
    while left:
        best = None
        for i, cells in enumerate(open_):
            if not cells:
                continue
            if i not in found:
                found[i] = deduce([dig[c] for c in cells], need[i], cells)
            f = found[i]
            if f and (best is None or f[0] < best[0]):
                best = f
        if best is None:
            return left, hard, steps
        hard += best[0]
        steps += 1
        for c, v in best[1]:
            state[c] = v
            left -= 1
            for i in member[c]:
                open_[i].remove(c)
                need[i] -= dig[c] * v
                found.pop(i, None)
    return 0, hard, steps


SUBSETS = [np.array([[m >> i & 1 for i in range(k)] for m in range(1 << k)], np.int16).reshape(1 << k, k) for k in range(12)]


def deduce(ds, need, cells):
    k = len(ds)
    fit = SUBSETS[k][SUBSETS[k] @ np.array(ds, np.int16) == need]   # every subset with the right sum
    total = len(fit)
    al, an = fit.all(axis=0), fit.any(axis=0)
    out = [(cells[i], 1) for i in range(k) if al[i]] + [(cells[i], 0) for i in range(k) if not an[i]]
    if not out:
        return None
    return (k * math.log2(1 + total) if total > 1 else k * 0.5, out)


def make(n, rnd):
    own = areas(n, rnd)
    if own is None:
        return None
    groups = groups_of(n, own)
    member = [[] for _ in own]
    for i, g in enumerate(groups):
        for c in g:
            member[c].append(i)
    dens = rnd.uniform(0.42, 0.62)
    keep = [int(rnd.random() < dens) for _ in own]
    if any(sum(keep[c] for c in g) in (0, len(g)) for g in groups):
        return None
    dig = [rnd.randint(1, 9) for _ in own]
    target = [sum(dig[c] * keep[c] for c in g) for g in groups]
    left, hard, steps = solve(dig, target, groups, member)
    if left:
        return None
    text = "%d;%s;%s;%s" % (n, "".join(map(str, dig)), "".join(map(str, keep)), "".join(chr(97 + a) for a in own))
    return n, round(hard, 1), steps, text


def work(a):
    seed, n, secs = a
    rnd = random.Random(seed)
    end = time.time() + secs
    out, tried = [], 0
    while time.time() < end:
        tried += 1
        r = make(n, rnd)
        if r:
            out.append(r)
    return n, tried, out


def pick(pool):
    """Hardness never falls inside a size band; danger levels jump ahead on the same ramp."""
    out, lo = [], 1
    used = set()
    for hi, sizes in BANDS:
        want = hi - lo + 1
        cand = []
        for n in sorted(set(sizes)):
            p = sorted((r for r in pool if r[0] == n and r[3] not in used), key=lambda r: r[1])
            take = round(want * sizes.count(n) / len(sizes)) + 2
            # the band's slice of this size's ramp: early bands use the easy end, the last ones the hard end
            f0, f1 = SLICE[(hi, n)]
            p = p[int(len(p) * f0):max(int(len(p) * f1), 1)]
            if len(p) < take:
                sys.exit("pool too small: size %d has %d, band to %d wants %d; use more --seconds" % (n, len(p), hi, take))
            cand += [p[round(i * (len(p) - 1) / (take - 1))] for i in range(take)]
        cand = sorted({r[3]: r for r in cand}.values(), key=lambda r: r[1])[-want:]
        used |= {r[3] for r in cand}
        out += cand
        lo = hi + 1
    for i in range(DANGER_EVERY - 1, COUNT, DANGER_EVERY):   # swap a harder one in, from 8 places ahead
        j = min(i + 8, COUNT - 1)
        if j % DANGER_EVERY != DANGER_EVERY - 1 and out[j][0] - out[i][0] <= 1:
            out[i], out[j] = out[j], out[i]
    return out


SLICE = {(4, 5): (0.0, 0.35), (9, 6): (0.0, 0.5), (20, 7): (0.0, 0.5), (45, 7): (0.5, 0.95), (45, 8): (0.0, 0.3),
         (120, 8): (0.3, 0.75), (120, 9): (0.0, 0.3), (500, 8): (0.75, 1.0), (500, 9): (0.3, 1.0)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seconds", type=float, default=50)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--seed", type=int, default=20261224)
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    # one job slot per size, the big boards get the most time
    share = {5: 0.02, 6: 0.04, 7: 0.10, 8: 0.34, 9: 0.50}
    jobs = [(a.seed * 1000 + n * 10 + j, n, a.seconds * s) for n, s in share.items() for j in range(a.jobs)]
    with mp.Pool(a.jobs) as p:
        res = p.map(work, jobs, chunksize=1)
    pool = []
    for n in share:
        rs = [r for r in res if r[0] == n]
        got = [x for r in rs for x in r[2]]
        h = sorted(x[1] for x in got)
        q = [h[int(len(h) * f)] for f in (0, .25, .5, .75, .99)] if h else []
        print("size %d: %d tried, %d good, hardness %s" % (n, sum(r[1] for r in rs), len(got), q))
        pool += got
    if a.dry:
        return
    lv = pick(pool)
    assert len(lv) == COUNT and len({r[3] for r in lv}) == COUNT
    body = "\n".join(r[3] for r in lv)   # one block of text, so the Spanish check skips it
    OUT.write_text("extends RefCounted\n\n## GENERATED by tools/gen_digit_danger_levels.py (never edit by hand).\n"
                   "## \"<size>;<digits>;<answer: 1 = keep>;<colour area letters>\". Every level is solvable without guessing.\n"
                   'const TEXT := """' + body + '"""\n\nstatic var LEVELS := TEXT.split("\\n")\n', encoding="utf-8", newline="\n")
    for i in (1, 5, 10, 20, 40, 45, 60, 100, 120, 150, 200, 300, 400, 490, 500):
        print("level", i, "size", lv[i - 1][0], "hardness", lv[i - 1][1], "steps", lv[i - 1][2])


if __name__ == "__main__":
    main()
