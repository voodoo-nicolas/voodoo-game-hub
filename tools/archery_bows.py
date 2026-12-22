"""Paints Archery Master's bows and arrow (games/archery/bows/*.png), one look per bow you can earn plus the
Skull-mode bone bow. Self-made art, no source pictures. Run: python tools/archery_bows.py [preview.png]
A bow stands upright, belly to the right (the string side); archery_game.gd draws the string and the arrow.
Every bow: 280 x 1000 px, grip centre at GRIP, tips (string ends) printed as BOW_TIPS for the game."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "games/archery/bows"
W, H, S = 280, 1000, 2            # size, supersampling
GRIP = (70.0, 500.0)
rng = np.random.default_rng(7)

def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# wood (dark, mid, light), grip leather, metal band, how far the limbs bend, tip flick, limb width
BOWS = {
    "oak":      dict(wood=("5a2f16", "a8642f", "e0a35c"), grip="5b2a1c", band="c9a25a", bend=118, flick=0,  wide=15, tip="efe0bd"),
    "yew":      dict(wood=("6e2f12", "cf7a31", "ffd08a"), grip="27483a", band="d8dfe6", bend=150, flick=58, wide=15, tip="2b2b30"),
    "hunter":   dict(wood=("26331f", "55703a", "a4bd6c"), grip="3a2a1e", band="8e9aa4", bend=165, flick=78, wide=18, tip="d9c6a0"),
    "champion": dict(wood=("5c0f1c", "b3212f", "ff7a63"), grip="1f2747", band="ffd257", bend=158, flick=70, wide=17, tip="ffd257"),
    "bone":     dict(wood=("6f6554", "cdc2a6", "fffbe8"), grip="3a1c4a", band="8b7f68", bend=140, flick=52, wide=16, tip="fff6da"),
}

def paint(name, b):
    n = 321
    t = np.linspace(-1, 1, n); a = np.abs(t)
    x = GRIP[0] + b["bend"] * np.clip((a - .16) / .84, 0, 1) ** 1.75 - b["flick"] * np.clip((a - .78) / .22, 0, 1) ** 1.6
    x += -9 * np.exp(-(t / .11) ** 2)             # the riser leans to the target side
    y = GRIP[1] + t * 455
    hw = b["wide"] * (1 - .62 * smooth(.2, 1, a)) + 5 * np.exp(-((a - .2) / .07) ** 2) + 5 * np.exp(-(t / .16) ** 4)
    if name == "bone":                            # knuckles
        hw += 5 * sum(np.exp(-((a - k) / .018) ** 2) for k in (.3, .52, .74, .97))
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32); xx = (xx + .5) / S; yy = (yy + .5) / S
    best = np.full(xx.shape, 1e9, np.float32); idx = np.zeros(xx.shape, np.int16)
    for i in range(n):                             # nearest point of the spine, rows near it only
        r0, r1 = max(0, int((y[i] - 45) * S)), min(H * S, int((y[i] + 45) * S))
        d = (xx[r0:r1] - x[i]) ** 2 + (yy[r0:r1] - y[i]) ** 2
        m = d < best[r0:r1]; best[r0:r1][m] = d[m]; idx[r0:r1][m] = i
    dist = np.sqrt(best)
    dx, dy = np.gradient(x), np.gradient(y); ln = np.hypot(dx, dy)
    along = ((xx - x[idx]) * dx[idx] + (yy - y[idx]) * dy[idx]) / ln[idx] ** 2   # between two spine points
    T = np.clip(t[idx] + along * (2 / (n - 1)), -1, 1); A = np.abs(T); w = np.interp(T, t, hw)
    side = ((xx - x[idx]) * (dy / ln)[idx] - (yy - y[idx]) * (dx / ln)[idx]) / w      # -1 target side .. 1 string side
    dark, mid, light = map(rgb, b["wood"])
    grain = np.interp(T * 60 + side * 1.5, np.linspace(-65, 65, 260), rng.random(260))
    fine = np.interp(side * 7 + np.sin(T * 9) * .8, np.linspace(-9, 9, 40), rng.random(40))
    lit = np.clip(.62 - side * .62 + (grain - .5) * .12 + (fine - .5) * .3, 0, 1)[..., None]
    col = np.where(lit < .5, dark + (mid - dark) * lit * 2, mid + (light - mid) * (lit - .5) * 2)
    # a pale laminate stripe down each limb
    lam = np.exp(-((side - .3) / .13) ** 2) * smooth(.2, .27, A) * (1 - smooth(.86, .93, A)) * .65
    if name != "bone": col = col + (light - col) * lam[..., None]
    shade = np.clip(1.08 - (side + .25) ** 2 * .55, .45, 1.1)[..., None]
    # leather wrap on the grip, turn by turn
    g = A < .098
    turn = (T * 80 + side * .55) % 1
    leather = rgb(b["grip"]) * (.65 + .75 * np.sin(np.pi * turn) ** .7)[..., None] * (1.15 * shade)
    col = np.where(g[..., None], leather, col * np.where(A[..., None] > .1, 1, shade))
    # metal rings: round the grip, and where the limbs meet the riser
    metal = rgb(b["band"])
    for c, k in ((.106, .012), (.235, .011), (.262, .006)):
        r = np.abs(A - c) < k
        shine = (.55 + .75 * np.exp(-((side + .35) / .3) ** 2))[..., None]
        col = np.where(r[..., None], metal * shine, col)
    tip = A > .952
    col = np.where(tip[..., None], rgb(b["tip"]) * shade, col)
    if name == "champion":                         # gold inlay: small diamonds down the limbs
        for c in (.36, .46, .56, .66, .76):
            m = np.abs(A - c) * 38 + np.abs(side) * .8 < .62
            col = np.where(m[..., None], metal * (1.1 - .3 * side[..., None]), col)
    if name == "hunter":                           # sinew bindings
        for c in (.42, .62, .8):
            m = np.abs(A - c) < .013
            col = np.where(m[..., None], rgb("e6d3a8") * (.7 + .35 * np.sin(T * 1500))[..., None] * shade, col)
    # ink outline like the painted range, a soft rim of light on the target side
    rim = (np.exp(-((side + .72) / .12) ** 2) * .4)[..., None]
    col = np.clip(col + (1 - col) * rim, 0, 1)
    ink = rgb("241009") if name != "bone" else rgb("1b1420")
    edge = np.clip((dist - w) * 1.4 + .5, 0, 1)[..., None]
    col = col * (1 - edge) + ink * edge
    alpha = np.clip((w + 3.6 - dist) * 1.2 + .5, 0, 1)
    im = (np.dstack([np.clip(col, 0, 1), alpha]) * 255).astype(np.uint8)
    save(im, name)
    return [float(x[6]), float(y[6])]

def save(im, name):
    im = im.astype(float); al = im[..., 3:] / 255
    pre = np.dstack([im[..., :3] * al, al * 255])   # premultiplied while shrinking: no dark fringe
    h, w = im.shape[0] // S, im.shape[1] // S
    pre = pre.reshape(h, S, w, S, 4).mean((1, 3)); a = pre[..., 3:] / 255
    out = np.dstack([pre[..., :3] / np.maximum(a, 1e-4), pre[..., 3]]).clip(0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(OUT / f"{name}.png", optimize=True)

def arrow():
    """Points left. arrow.png = shaft + steel head; vanes.png = the feathers alone, white (the game tints them)."""
    w, h = 420, 56
    yy, xx = np.mgrid[0:h * S, 0:w * S]; xx = (xx + .5) / S; yy = (yy + .5) / S - h / 2
    ink = rgb("241009")
    def layer(sd, col):                            # sd < 0 inside
        e = np.clip(sd * 1.4 + 1.6, 0, 1)[..., None]
        return np.dstack([np.clip(col * (1 - e) + ink * e, 0, 1), np.clip(1.2 - sd * 1.2, 0, 1)])
    def over(a, b):
        k = b[..., 3:]; al = k + a[..., 3:] * (1 - k)
        return np.dstack([(b[..., :3] * k + a[..., :3] * a[..., 3:] * (1 - k)) / np.maximum(al, 1e-4), al])
    v = np.clip(.75 - yy / 9, 0, 1)[..., None]
    shaft = layer(np.maximum(np.abs(yy) - 4.6, np.maximum(30 - xx, xx - 408)), rgb("7a4522") + (rgb("f0c07c") - rgb("7a4522")) * v)
    nock = layer(np.maximum(np.abs(yy) - 6, np.maximum(400 - xx, xx - 414)), np.ones(3) * rgb("f3ead2") * (.7 + .3 * v))
    hd = np.maximum(np.abs(yy) - (xx - 4) * .34, xx - 44)
    head = layer(hd, rgb("dfe8ef") * np.where(yy < 0, 1.0, .62)[..., None])
    band = layer(np.maximum(np.abs(yy) - 6.5, np.abs(xx - 47) - 4), rgb("c9a25a") * (.6 + .5 * v))
    save((over(over(over(shaft, nock), head), band) * 255).astype(np.uint8), "arrow")
    u = np.clip((xx - 300) / 92, 0, 1); top = 24 * np.clip(u * 3.2, 0, 1) ** .6
    f = np.maximum(np.abs(yy) - top, np.maximum(300 + np.abs(yy) * .9 - xx, xx - 392 - np.abs(yy) * .35))
    barb = .86 + .14 * np.sin((xx + np.abs(yy) * .9) * .9)
    col = np.ones(3) * (barb * np.where(yy < 0, 1, .74))[..., None]
    fl = layer(f, col); fl[..., 3] *= np.clip(np.abs(yy) - 3.6, 0, 1)
    save((fl * 255).astype(np.uint8), "vanes")

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    print("GRIP", GRIP)
    for k, b in BOWS.items(): print(k, "tip", [round(v, 1) for v in paint(k, b)])
    arrow()
    if len(sys.argv) > 1:
        s = Image.new("RGB", (W * 5 + 40, H + 70), (120, 190, 90))
        for i, k in enumerate(BOWS):
            p = Image.open(OUT / f"{k}.png"); s.paste(p, (i * W + 20, 0), p)
        for f in ("vanes", "arrow"):
            p = Image.open(OUT / f"{f}.png"); s.paste(p, (40, H + 5), p)
        s.save(sys.argv[1])
