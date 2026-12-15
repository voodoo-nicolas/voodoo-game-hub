"""Generates scripts/games/lot_escape/lot_escape_levels.gd: sliding-car puzzles,
each verified by BFS (a move = one car slid any distance). Deterministic.
2026-12-01: 200 levels. Random car layouts; each layout's whole position graph is searched back from the solved
positions, so the hardest start of every layout is found in one pass (up to ~30+ moves).
2026-12-12 (owner): the lot changes size (5x5 to 8x8) and shape (corners cut off), the exit can be on any side
and in any lane, and the lot has obstacles (grass medians, trash cans, cones, pillars). 240 levels; the first
ones stay the plain 6x6 lot with the exit on the right so the rules are easy to learn.

Every layout is built in a canonical orientation (exit on the right edge, in row `lane`), searched, then
turned so the exit lands on a random side (see transform()).
Run from the repo root:  python tools/gen_lot_escape_levels.py"""
import random
from collections import deque

TARGET = 240
EASY_FIRST = 12          # levels 1..12: plain 6x6 lot, exit on the right
LAYOUTS = 8000
## Obstacle types (drawn by lot_escape_game.gd): 0 grass median, 1 trash can, 2 cone, 3 pillar, 9 off the lot.
MEDIAN, BIN, CONE, PILLAR, OFF = 0, 1, 2, 3, 9
## Exit sides: 0 right, 1 left, 2 bottom, 3 top.

def cells_of(c):
    x, y, l, h = c
    return [(x + i, y) if h else (x, y + i) for i in range(l)]

def occupied(cars):
    occ = set()
    for c in cars:
        occ.update(cells_of(c))
    return occ

def component(W, H, lane, cars, walls, cap=40000):
    """All positions reachable from cars, and for each the moves to a clear lane
    (multi-source BFS back from every solved position; the graph is undirected).
    A position is a tuple of each car's offset along its lane; cells are bitmasks."""
    def bit(x, y):
        return 1 << (y * W + x)
    wall = 0
    for (x, y) in walls:
        wall |= bit(x, y)
    spec = [(l, h, y if h else x) for (x, y, l, h) in cars]
    masks = []
    for (l, h, f) in spec:
        row = []
        for p in range((W if h else H) - l + 1):
            m = 0
            for i in range(l):
                m |= bit(p + i, f) if h else bit(f, p + i)
            row.append(m)
        masks.append(row)
    right = []
    for p in range(W - 1):
        m = 0
        for x in range(p + 2, W):
            m |= bit(x, lane)
        right.append(m)
    nc = len(spec)
    def occ_of(s):
        o = wall
        for i in range(nc):
            o |= masks[i][s[i]]
        return o
    def nbrs(s):
        o = occ_of(s)
        for i in range(nc):
            mi = masks[i]; p = s[i]; w = o ^ mi[p]; top = len(mi) - 1
            q = p - 1
            while q >= 0 and not (mi[q] & w):
                yield s[:i] + (q,) + s[i + 1:]; q -= 1
            q = p + 1
            while q <= top and not (mi[q] & w):
                yield s[:i] + (q,) + s[i + 1:]; q += 1
    def won(s):
        return not (right[s[0]] & (occ_of(s) ^ masks[0][s[0]]))
    start = tuple((x if h else y) for (x, y, l, h) in cars)
    seen = {start}
    order = [start]
    head = 0
    while head < len(order):
        st = order[head]; head += 1
        for n in nbrs(st):
            if n not in seen:
                seen.add(n); order.append(n)
                if len(order) > cap: return None
    dist = {}
    q = deque()
    for st in order:
        if won(st):
            dist[st] = 0; q.append(st)
    if not q: return None
    while q:
        st = q.popleft()
        for n in nbrs(st):
            if n not in dist:
                dist[n] = dist[st] + 1; q.append(n)
    def to_cars(st):
        return tuple(((st[i], f, l, h) if h else (f, st[i], l, h)) for i, (l, h, f) in enumerate(spec))
    return {to_cars(st): d for st, d in dist.items()}

def try_add(rng, W, H, lane, cars, blocked):
    occ = occupied(cars) | blocked
    for _ in range(60):
        h = rng.random() < 0.5
        l = 3 if rng.random() < 0.3 else 2
        x = rng.randint(0, W - (l if h else 1))
        y = rng.randint(0, H - (1 if h else l))
        if h and y == lane: continue
        c = (x, y, l, h)
        if set(cells_of(c)) & occ: continue
        return cars + (c,)
    return cars

def random_spec(rng, plain):
    """Lot size, exit lane, cells cut off the lot, obstacles (canonical: exit on the right of row `lane`)."""
    if plain:
        return 6, 6, 2, {}
    W = rng.choice([5, 6, 6, 7, 7, 8])
    H = rng.choice([5, 6, 6, 7, 7, 8])
    lane = rng.randint(1, H - 2)
    walls = {}
    # Shape: cut 1-2 corners (never the exit row), so the lot is an L, a T or a cross-ish shape.
    if rng.random() < 0.45 and min(W, H) >= 6:
        for corner in rng.sample([(0, 0), (1, 0), (0, 1), (1, 1)], rng.randint(1, 2)):
            cw, ch = rng.randint(1, 2), rng.randint(1, 2)
            for dx in range(cw):
                for dy in range(ch):
                    x = dx if corner[0] == 0 else W - 1 - dx
                    y = dy if corner[1] == 0 else H - 1 - dy
                    if y != lane:
                        walls[(x, y)] = OFF
    # Obstacles inside the lot (never in the exit row: the way out must be openable).
    for _ in range(rng.choice([0, 1, 2, 2, 3, 3, 4])):
        kind = rng.choice([MEDIAN, MEDIAN, BIN, CONE, PILLAR])
        x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
        if y == lane or (x, y) in walls: continue
        walls[(x, y)] = kind
        if kind == MEDIAN:  # a median is a strip of 2-3 cells
            horiz = rng.random() < 0.5
            for i in range(1, rng.randint(2, 3)):
                p = (x + i, y) if horiz else (x, y + i)
                if p[0] >= W or p[1] >= H or p[1] == lane or p in walls: break
                walls[p] = MEDIAN
    return W, H, lane, walls

def random_board(rng, W, H, lane, walls, ncars):
    blocked = set(walls)
    for x0 in (0, 1):
        if (x0, lane) not in blocked and (x0 + 1, lane) not in blocked:
            break
    cars = ((rng.randint(0, x0), lane, 2, True),)
    if set(cells_of(cars[0])) & blocked: return None
    for _ in range(ncars - 1):
        cars = try_add(rng, W, H, lane, cars, blocked)
    return cars

def transform(W, H, lane, cars, walls, side):
    """Turn a canonical level (exit on the right) so the exit is on `side`. Returns (W, H, lane, cars, walls)."""
    def hflip(W, H, cars, walls):
        return ([(W - x - (l if h else 1), y, l, h) for (x, y, l, h) in cars],
                {(W - 1 - x, y): t for (x, y), t in walls.items()})
    def transpose(W, H, cars, walls):
        return [(y, x, l, not h) for (x, y, l, h) in cars], {(y, x): t for (x, y), t in walls.items()}
    def vflip(W, H, cars, walls):
        return ([(x, H - y - (1 if h else l), l, h) for (x, y, l, h) in cars],
                {(x, H - 1 - y): t for (x, y), t in walls.items()})
    if side == 0:
        return W, H, lane, list(cars), dict(walls)
    if side == 1:
        c, w = hflip(W, H, cars, walls)
        return W, H, lane, c, w
    c, w = transpose(W, H, cars, walls)
    if side == 2:
        return H, W, lane, c, w
    c, w = vflip(H, W, c, w)
    return H, W, lane, c, w

def one_layout(k):
    """Worker: one random layout -> [(moves-to-clear, level)] for its hardest start and
    one about two-thirds as hard. Seeded by k, so the output is deterministic."""
    rng = random.Random(20261212 * 1000 + k)
    plain = k % 8 == 0
    W, H, lane, walls = random_spec(rng, plain)
    free = W * H - len(walls)
    ncars = max(6, min(17, int(free * rng.uniform(0.3, 0.42))))
    board = random_board(rng, W, H, lane, walls, ncars)
    if not board: return []
    dist = component(W, H, lane, board, walls, 30000)
    if not dist: return []
    far = max(dist.values())
    out = []
    for want in (far, (far * 2) // 3):
        cands = sorted(s for s, d in dist.items() if d == want and s[0][0] < 3)
        if cands:
            side = 0 if plain else (0 if rng.random() < 0.15 else rng.randint(1, 3))
            out.append((want, plain, transform(W, H, lane, rng.choice(cands), walls, side), side))
    return out

def main():
    import multiprocessing as mp
    buckets = {}
    seen = set()
    def put(d, plain, lvl, side):
        m = d + 1  # +1: the final drive out of the lot
        if m < 4: return
        W, H, lane, cars, walls = lvl
        key = (W, H, lane, side, tuple(cars), tuple(sorted(walls.items())))
        if key in seen: return  # (the 2026-12-01 set had repeats)
        seen.add(key)
        lst = buckets.setdefault((m, plain), [])
        if len(lst) < 40: lst.append((side, lvl))
    with mp.Pool() as pool:
        for k, res in enumerate(pool.imap(one_layout, range(LAYOUTS), chunksize=4)):
            for d, plain, lvl, side in res: put(d, plain, lvl, side)
            if k % 200 == 0: print(k, "buckets", len(buckets), flush=True)
    plain_pool = sorted(((m, e) for (m, p), v in buckets.items() if p for e in v), key=lambda t: t[0])
    easy = [t for t in plain_pool if t[0] <= 10]
    first = [easy[int(i * len(easy) / EASY_FIRST)] for i in range(min(EASY_FIRST, len(easy)))]
    # The rest: a difficulty ramp. Every move count gets the same share of slots (fewer where few
    # levels that hard were found), easiest first; inside one move count, exits and lot sizes alternate.
    by_m = {}
    for (m, p), v in buckets.items():
        if not p and m >= 5:
            by_m.setdefault(m, []).extend(v)
    hard = sorted(((m, e) for m in by_m if m >= 21 for e in by_m[m]), key=lambda t: t[0])[-36:]
    by_m = {m: v for m, v in by_m.items() if m < 21}
    n = TARGET - len(first) - len(hard)
    q = 1
    while sum(min(len(v), q) for v in by_m.values()) < n:
        q += 1
    picked = list(first)
    for m in sorted(by_m):
        v = sorted(by_m[m], key=lambda e: (e[0], e[1][0] * 10 + e[1][1]))
        take = min(len(v), q)
        chosen = [v[int(i * len(v) / take)] for i in range(take)]
        order = sorted(range(take), key=lambda i: (i % 4, i))  # interleave sides (v is sorted by side)
        picked += [(m, chosen[i]) for i in order]
    picked = picked[:TARGET - len(hard)] + hard  # (the hardest ones stay, as in the 2026-12-01 set)
    out = ["extends RefCounted", "",
           "## GENERATED by tools/gen_lot_escape_levels.py -- do not edit by hand.",
           "## Each level: [min_moves, width, height, exit_side, exit_lane, cars, obstacles]",
           "##   exit_side 0 right, 1 left, 2 bottom, 3 top; exit_lane = the row (sides 0/1) or column (2/3).",
           "##   cars: [[x, y, len, horizontal(1/0)], ...], car 0 is the player's car.",
           "##   obstacles: [[x, y, type], ...], type 0 grass median, 1 trash can, 2 cone, 3 pillar, 9 off the lot.",
           "## A move = slide one car any distance. min_moves is the BFS optimum, incl. the final drive out.", "",
           "const LEVELS := ["]
    for m, (side, (W, H, lane, cars, walls)) in picked:
        cs = ", ".join("[%d, %d, %d, %d]" % (x, y, l, 1 if h else 0) for (x, y, l, h) in cars)
        ws = ", ".join("[%d, %d, %d]" % (x, y, t) for (x, y), t in sorted(walls.items()))
        out.append("\t[%d, %d, %d, %d, %d, [%s], [%s]]," % (m, W, H, side, lane, cs, ws))
    out.append("]")
    open("scripts/games/lot_escape/lot_escape_levels.gd", "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
    print("levels", len(picked), "range", picked[0][0], picked[-1][0],
          "sides", {s: sum(1 for _, (sd, _l) in picked if sd == s) for s in range(4)})
if __name__ == "__main__":
    main()
