"""Bakes the 2D chess pieces and the board's wood and marble (self-made, no outside art).

Each piece is a small 3D shape (turned profile, cut crown, carved horse) ray-marched in numpy, seen from a little
above, lit from the upper left. What is saved is LIGHT, not colour: white pictures whose alpha is one layer, which
chess_pieces.gd tints per piece set (body colour, lit colour, shine, outline, glow, shadow).

    python tools/chess_pieces_bake.py            -> games/chess/pieces.png, games/chess/grain.png
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "games" / "chess"
CELL = 256
SS = 1 if "--draft" in sys.argv else 2    # drawn at twice the size, then halved
N = CELL * SS
TILT = np.radians(17.0)     # how far the eye is above the board
NAMES = ["pawn", "knight", "bishop", "rook", "queen", "king"]
ROWS = ["base", "light", "shine", "line", "glow", "shadow"]
# Piece units: 1 = the square's side, y up from the foot of the piece.
FOOT = [(0, 0), (.30, 0), (.315, .015), (.315, .055), (.30, .075), (.285, .085), (.29, .105), (.275, .13), (.235, .155)]


def smooth(pts, k=6):
    """Catmull-Rom through the profile's free points, so turned curves have no corners."""
    p = np.array(pts, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        for t in np.linspace(0, 1, k, endpoint=False):
            a, b, c, d = q[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-1])
    return out


def ball(cy, r, a0=-80, a1=90, n=14):
    return [(r * np.cos(np.radians(a)), cy + r * np.sin(np.radians(a))) for a in np.linspace(a0, a1, n)]


def collar(y, r, h=.03):
    return [(r - .03, y - h * .6), (r, y - h * .25), (r, y + h * .25), (r - .035, y + h * .7)]


PROFILE = {
    "pawn": FOOT + smooth([(.235, .155), (.15, .22), (.105, .31), (.088, .40)]) + collar(.425, .155) + [(.075, .455)] + ball(.555, .122, -52),
    "bishop": FOOT + smooth([(.235, .155), (.15, .23), (.105, .34), (.088, .47)]) + collar(.495, .165) + collar(.535, .125, .022)
    + smooth([(.085, .555), (.128, .61), (.135, .67), (.105, .75), (.05, .815), (.028, .83)]) + ball(.855, .036, -45),
    "rook": FOOT + smooth([(.235, .155), (.185, .22), (.16, .34), (.158, .45)]) + collar(.475, .205) + [(.175, .50), (.215, .535), (.225, .56), (.225, .68), (.155, .68), (.15, .615), (0, .61)],
    "queen": FOOT + smooth([(.235, .155), (.155, .24), (.108, .37), (.092, .53)]) + collar(.555, .178) + collar(.598, .135, .024)
    + smooth([(.095, .62), (.115, .70), (.165, .79), (.205, .835)]) + [(.185, .835), (.13, .79), (.10, .80), (.05, .84)] + ball(.875, .045, -45),
    "king": FOOT + smooth([(.235, .155), (.155, .24), (.112, .38), (.098, .55)]) + collar(.575, .182) + collar(.618, .14, .024)
    + smooth([(.10, .64), (.125, .72), (.165, .815)]) + smooth([(.165, .815), (.13, .85), (.06, .87), (.035, .875)]) + [(.0, .88)],
    "knight": FOOT + [(.235, .155), (.215, .175), (0, .18)],
}
HORSE = smooth([(-.175, .15), (-.15, .23), (-.095, .33), (-.05, .415), (-.085, .435), (-.15, .405), (-.205, .385), (-.255, .395),
                (-.285, .44), (-.27, .50), (-.215, .575), (-.17, .655), (-.125, .715), (-.085, .745), (-.075, .82), (-.035, .775),
                (.03, .755), (.11, .70), (.175, .60), (.205, .47), (.205, .32), (.195, .15)], 5)
GRID = 420
LO, SPAN = np.array([-.45, -.1]), 1.15


def sdf2d(poly):
    """Signed distance to a closed 2D outline, on a grid (looked up later: fast)."""
    p = np.array(poly, float)
    g = np.linspace(0, SPAN, GRID)
    X, Y = np.meshgrid(LO[0] + g, LO[1] + g)
    d = np.full(X.shape, 9.0)
    inside = np.zeros(X.shape, bool)
    for a, b in zip(p, np.roll(p, -1, axis=0)):
        e = b - a
        L = e @ e
        if L < 1e-12:
            continue
        t = np.clip(((X - a[0]) * e[0] + (Y - a[1]) * e[1]) / L, 0, 1)
        d = np.minimum(d, np.hypot(X - a[0] - t * e[0], Y - a[1] - t * e[1]))
        if a[1] != b[1]:
            hit = (Y >= min(a[1], b[1])) & (Y < max(a[1], b[1]))
            inside ^= hit & (X < a[0] + (Y - a[1]) * e[0] / e[1])
    return np.where(inside, -d, d)


def look(grid, x, y):
    fx = np.clip((x - LO[0]) / SPAN * (GRID - 1), 0, GRID - 1.001)
    fy = np.clip((y - LO[1]) / SPAN * (GRID - 1), 0, GRID - 1.001)
    i, j = fx.astype(int), fy.astype(int)
    u, v = fx - i, fy - j
    return (grid[j, i] * (1 - u) + grid[j, i + 1] * u) * (1 - v) + (grid[j + 1, i] * (1 - u) + grid[j + 1, i + 1] * u) * v


def box(x, y, z, cx, cy, cz, hx, hy, hz, r=.01):
    qx, qy, qz = abs(x - cx) - hx + r, abs(y - cy) - hy + r, abs(z - cz) - hz + r
    return np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2) + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - r


def smax(a, b, k):
    h = np.clip(.5 - .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h + k * h * (1 - h)


def shape(name):
    prof = PROFILE[name]
    half = [(0, prof[0][1])] + prof[1:] + [(0, prof[-1][1])]
    turned = sdf2d(half + [(-.3, prof[-1][1]), (-.3, 0)])    # past the axis, so the middle is solid
    horse = sdf2d(HORSE) if name == "knight" else None
    mane = sdf2d([(p[0] + .035, p[1] + .012) for p in HORSE]) if name == "knight" else None

    def f(x, y, z):
        rad = np.hypot(x, z)
        d = look(turned, rad, y) - .004
        ang = np.arctan2(z, x)
        if name == "rook":                                    # six gaps in the battlements
            a = np.mod(ang + np.pi / 2 + np.pi / 6, np.pi / 3) - np.pi / 6
            d = smax(d, -box(rad * np.cos(a), y, rad * np.sin(a), .19, .69, 0, .12, .055, .036), .008)
        elif name == "queen":                                 # eight scallops round the crown
            a = np.mod(ang + np.pi / 8, np.pi / 4) - np.pi / 8
            d = smax(d, -(np.sqrt((rad * np.cos(a) - .20) ** 2 + (y - .85) ** 2 + (rad * np.sin(a)) ** 2) - .052), .008)
        elif name == "king":
            d = np.minimum(d, box(x, y, z, 0, .945, 0, .026, .085, .024))
            d = np.minimum(d, box(x, y, z, 0, .955, 0, .072, .025, .024))
        elif name == "bishop":                                # the slanted cut in the mitre
            u, v = (x - .075) * .62 - (y - .735) * .78, (x - .075) * .78 + (y - .735) * .62
            d = smax(d, -np.maximum(np.maximum(abs(u) - .013, abs(v) - .085), -z - .02), .006)
        elif name == "knight":
            h = look(horse, x, y)
            thick = .075 + .045 * np.clip((.55 - y) / .4, 0, 1) - .03 * np.clip((-.12 - x) / .15, 0, 1)
            inner = np.clip(-h / .125, 0, 1)                   # rounded: thin at the outline, full inside
            body = np.maximum(h, abs(z) - thick * np.sqrt(1 - (1 - inner) ** 2) - .004) * .55
            edge = look(mane, x, y) + .062 + .006 * np.sin(y * 70)     # the mane: right of this line, combed in strands
            back = np.minimum(1.2 * x + y - .50, (x + .035) * 1.5)
            body = body + np.where((edge > 0) & (back > 0), .0045 * np.sin((y - x * .7) * 150) * np.clip(back * 12, 0, 1), 0)
            groove = np.maximum(abs(edge) - .005, -back)
            body = smax(body, -np.maximum(groove * .7, .02 - z), .008)
            body = np.maximum(body, -(np.hypot(np.hypot(x + .115, (y - .62) * 1.25), z - .075) - .022))   # eye
            body = np.maximum(body, -(np.sqrt((x + .25) ** 2 + (y - .475) ** 2 + (z - .05) ** 2) - .014))  # nostril
            body = np.maximum(body, -np.maximum(np.maximum(abs(y - .43 + (x + .25) * .12) - .006, x + .165), .015 - z))  # mouth
            d = np.minimum(d, body)
        return d
    return f


def render(name):
    f = shape(name)
    # Camera: straight on, tilted down. The picture shows 1.17 units; the foot rests at 0.93 of the square's height.
    s = 1.17
    gx = (np.arange(N) + .5) / N - .5
    X, V = np.meshgrid(gx * s, (0.885 - (np.arange(N) + .5) / N) * s)
    c, si = np.cos(TILT), np.sin(TILT)
    dirv = np.array([0, -si, -c])
    ox, oy, oz = X, V * c + 1.5 * si, -V * si + 1.5 * c
    t = np.full(X.shape, 1.02)                                # nothing is nearer than this or further than 1.95
    act = (abs(X) < .345) & (V > -.13) & (V < 1.05)
    hit = np.zeros(X.shape, bool)
    for _ in range(70):
        idx = np.nonzero(act)
        if not len(idx[0]):
            break
        d = f(ox[idx], oy[idx] + dirv[1] * t[idx], oz[idx] + dirv[2] * t[idx])
        t[idx] += d * .8
        h = d < .0009
        hit[idx[0][h], idx[1][h]] = True
        stop = h | (t[idx] > 1.95)
        act[idx[0][stop], idx[1][stop]] = False
    m = np.nonzero(hit)
    P = np.array([ox[m], oy[m] + dirv[1] * t[m], oz[m] + dirv[2] * t[m]])
    e = .0035
    n = np.array([f(P[0] + e * a, P[1] + e * b, P[2] + e * g) - f(P[0] - e * a, P[1] - e * b, P[2] - e * g)
                  for a, b, g in ((1, 0, 0), (0, 1, 0), (0, 0, 1))])
    n /= np.linalg.norm(n, axis=0) + 1e-9
    unit = lambda v: np.array(v, float) / np.linalg.norm(v)
    key, fill, eye = unit([-.62, .62, .62]), unit([.8, .25, .45]), -dirv
    dot = lambda v: np.tensordot(v, n, 1)
    ao = np.ones(P.shape[1])
    for h, w in ((.02, .9), (.05, .7), (.10, .5)):
        ao -= w * np.clip(h - f(*(P + n * h)), 0, h) / h * .55
    ao = np.clip(ao, .15, 1)
    # the piece's own shadow on itself
    sh = np.ones(P.shape[1])
    for h in np.linspace(.03, .4, 14):
        sh = np.minimum(sh, np.clip(.5 + 9 * f(*(P + n * .012 + key[:, None] * h)) / h, 0, 1))
    dif = np.clip(dot(key), 0, 1) * (.35 + .65 * sh)
    lit = np.clip((.16 + .80 * dif + .16 * np.clip(dot(fill), 0, 1)) * (.35 + .65 * ao), 0, 1)
    half1, half2 = unit(key + eye), unit(unit([.75, .5, .35]) + eye)
    rim = np.clip(1 - np.tensordot(eye, n, 1), 0, 1) ** 3
    shine = (.85 * np.clip(dot(half1), 0, 1) ** 70 * sh + .22 * np.clip(dot(half1), 0, 1) ** 12 * sh
             + .30 * np.clip(dot(half2), 0, 1) ** 40 + .30 * rim * np.clip(.4 + n[0] * .6 + n[1] * .4, 0, 1)) * ao

    def plane(v):
        a = np.zeros(X.shape)
        a[m] = v
        return a
    sil = hit.astype(float)

    def small(a):
        return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 65535 / 257).astype(np.uint8)).resize((CELL, CELL), Image.LANCZOS))

    def blur(a, r, dx=0, dy=0):
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
        if dx or dy:
            im = im.transform(im.size, Image.AFFINE, (1, 0, -dx, 0, 1, -dy))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), float) / 255
    img = Image.fromarray((sil * 255).astype(np.uint8))
    grown = np.asarray(img.filter(ImageFilter.MaxFilter(4 * SS + 1)).filter(ImageFilter.GaussianBlur(.8 * SS)), float) / 255
    # The foot's shadow on the board: a soft oval leaning away from the light, darkest where they touch.
    yy, xx = np.mgrid[0:N, 0:N] / N
    foot = (0.885 - 0.0)
    oval = np.clip(1.25 - np.hypot((xx - .545) / .37, (yy - foot + .005) / .125), 0, 1) ** 1.4 * .75
    return name, [small(sil), small(plane(lit)), small(plane(shine)), small(grown), small(np.clip(blur(grown, 6.5 * SS) * 1.5, 0, 1)), small(blur(oval, 3 * SS))]


def noise(rng, n, cells_x, cells_y):
    g = rng.random((cells_y, cells_x))
    big = np.tile(g, (3, 3))
    im = Image.fromarray((big * 255).astype(np.uint8)).resize((3 * n, 3 * n), Image.BICUBIC)
    return np.asarray(im, float)[n:2 * n, n:2 * n] / 255


def grain():
    """Left half: wood (dark streaks along x). Right half: marble veins. Alpha only."""
    n = 512
    rng = np.random.default_rng(7)
    y = np.mgrid[0:n, 0:n][0] / n
    warp = noise(rng, n, 3, 5) * .10 + noise(rng, n, 5, 12) * .03
    rings = .5 + .5 * np.sin((y + warp) * np.pi * 2 * 13)
    fine = noise(rng, n, 6, 170) * .6 + noise(rng, n, 14, 256) * .4
    pores = np.clip((noise(rng, n, 26, 256) - .72) * 4, 0, 1)
    wood = np.clip(.62 * rings ** 2.2 * (.5 + noise(rng, n, 4, 9)) + .55 * (fine - .3) + .5 * pores, 0, 1)
    fbm = sum(noise(rng, n, 3 * 2 ** k, 3 * 2 ** k) / 2 ** k for k in range(5))
    fbm2 = sum(noise(rng, n, 4 * 2 ** k, 4 * 2 ** k) / 2 ** k for k in range(5))
    vein = np.clip(1 - abs(fbm - np.median(fbm)) * 16, 0, 1) ** 1.6 + .5 * np.clip(1 - abs(fbm2 - np.median(fbm2)) * 26, 0, 1)
    cloud = np.clip((fbm2 - fbm2.min()) / np.ptp(fbm2), 0, 1)
    marble = np.clip(.75 * vein + .35 * cloud, 0, 1)
    return np.hstack([wood, marble])


def white(a):
    a = np.clip(a, 0, 255).astype(np.uint8)
    return Image.merge("LA", (Image.new("L", a.shape[::-1], 255), Image.fromarray(a)))


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    with ProcessPoolExecutor(2) as ex:
        done = dict(ex.map(render, NAMES))
    sheet = np.vstack([np.hstack([done[p][r] for p in NAMES]) for r in range(len(ROWS))])
    out = Path(args[0]) if args else OUT
    white(sheet).save(out / "pieces.png", optimize=True)
    white(grain() * 255).save(out / "grain.png", optimize=True)
    # a look at it without the game
    pv = Image.new("RGB", (CELL * 6, CELL * 2))
    for j, (light, dark, sq) in enumerate([((255, 247, 230), (150, 118, 80), (181, 136, 99)), ((112, 100, 92), (16, 13, 12), (240, 217, 181))]):
        pv.paste(sq, (0, j * CELL, CELL * 6, (j + 1) * CELL))
        for row, col, k in ((5, (0, 0, 0), .8), (3, (30, 20, 12), .9), (0, dark, 1), (1, light, 1), (2, (255, 255, 255), .9)):
            a = Image.fromarray((sheet[row * CELL:(row + 1) * CELL] * k).astype(np.uint8))
            pv.paste(Image.new("RGB", a.size, col), (0, j * CELL), a)
    if args:
        pv.save(out / "preview.png")
