"""Road Rage's billboards: one picture sheet, games/road_rage/art/ads.webp (used by scripts/games/road_rage/road_rage_ads.gd).

    python tools/road_rage_ads.py

4 columns of 384 x 216. The first LOGOS cells are the hub's own logo (media/hub/brand), the rest are shrunk copies of
the hub's game pictures (media/hub/game_art/<id>/hero.webp, never changed themselves). The last 128 rows: a strip for
the low boards along the track. Only games every player can open: none that is in development (checked in manifest.json).
The number of cells is LOGOS + len(GAMES): keep road_rage_ads.gd's constants in step.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parent.parent
BRAND = ROOT / "media/hub/brand"
ART = ROOT / "media/hub/game_art"
OUT = ROOT / "games/road_rage/art/ads.webp"
W, H, COLS, STRIP = 384, 216, 4, 128
LOGOS = 6
# (Last Shift and Deadly Divas are left out: they are for older players than Road Rage)
GAMES = ["ink_ninja", "geometry_wars", "hover_duel", "ball_run", "evolution", "air_hockey", "mini_golf_3d", "tower_drop", "pipe_flow",
         "arrow_cube", "city_defense", "bubble_pop", "star_runner", "hue_hunt", "block_escape", "alien_attack", "archery", "emoji_guess"]
S = 2      # painted at twice the size


def leather(w, h):
    im = Image.open(ROOT / "media/hub/backgrounds/leather.jpg").convert("RGB").resize((w * 5 // 4, w * 5 // 4 * 2 // 3))
    im = im.crop((0, 0, w, h))
    a = np.asarray(im, float)
    y, x = np.mgrid[0:h, 0:w]
    glow = 1.75 - 0.9 * np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2)) ** 1.4 * 0.7
    return Image.fromarray(np.clip(a * glow[..., None], 0, 255).astype("uint8"))


def put(im, file, box_h, cx, cy, halo=None):
    logo = Image.open(BRAND / file).convert("RGBA")
    logo = logo.crop(logo.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
    logo = logo.resize((round(logo.width * box_h / logo.height), round(box_h)), Image.LANCZOS)
    at = (round(cx - logo.width / 2), round(cy - logo.height / 2))
    if halo:
        m = Image.new("L", im.size, 0)
        m.paste(logo.getchannel("A"), at)
        m = m.filter(ImageFilter.GaussianBlur(box_h / 9)).point(lambda v: min(255, int(v * 1.1)))
        im.paste(Image.new("RGB", im.size, halo), (0, 0), m)
    im.paste(logo, at, logo)
    return im


def stitches(im, col):
    d = ImageDraw.Draw(im)
    w, h = im.size
    m = 18
    for x in range(m, w - m, 26):
        for y in (m, h - m):
            d.line((x, y, x + 15, y), fill=col, width=4)
    for y in range(m, h - m, 26):
        for x in (m, w - m):
            d.line((x, y, x, y + 15), fill=col, width=4)
    return im


def stripes(w, h, cols, wide, lean=0.6):
    y, x = np.mgrid[0:h, 0:w]
    k = ((x + y * lean) // wide).astype(int) % len(cols)
    return Image.fromarray(np.array(cols, "uint8")[k])


def rays(w, h, a, b, n=18):
    y, x = np.mgrid[0:h, 0:w]
    t = (np.floor((np.arctan2(y - h * .5, x - w / 2) / np.pi + 1) * n) % 2)[..., None]
    f = np.clip(1.15 - np.hypot((x - w / 2) / w, (y - h / 2) / h) * 0.8, 0, 1.2)[..., None]
    return Image.fromarray(np.clip((np.array(a) * t + np.array(b) * (1 - t)) * f, 0, 255).astype("uint8"))


def logos():
    w, h = W * S, H * S
    yield put(stitches(leather(w, h), (196, 60, 255)), "logo_voodoo.png", h * .84, w / 2, h / 2, (120, 30, 200))
    wm = Image.open(BRAND / "hub_wordmark.png").convert("RGBA")
    bg = Image.new("RGB", (w, h), (10, 4, 14))
    k = w * 1.12 / wm.width
    wm = wm.resize((round(wm.width * k), round(wm.height * k)), Image.LANCZOS)
    bg.paste(wm, ((w - wm.width) // 2, (h - wm.height) // 2 + 6), wm)
    yield bg
    yield put(rays(w, h, (255, 214, 60), (255, 176, 20)), "viral_skull_gray.png", h * .92, w / 2, h / 2, (90, 40, 0))
    yield put(stitches(leather(w, h), (214, 214, 214)), "viral_skull_gray.png", h * .84, w / 2, h / 2, (150, 150, 160))
    yield put(rays(w, h, (28, 190, 240), (16, 140, 214)), "logo_voodoo.png", h * .92, w / 2, h / 2, (12, 20, 80))
    red = stripes(w, h, [(226, 44, 36), (206, 30, 28), (240, 240, 244), (24, 24, 30)], 96)
    ImageDraw.Draw(red).ellipse((w / 2 - h * .52, h / 2 - h * .52, w / 2 + h * .52, h / 2 + h * .52), fill=(18, 18, 24), outline=(255, 255, 255), width=8)
    yield put(red, "viral_skull_gray.png", h * .8, w / 2, h * .53)


def strip(w, h):
    """Skull, chevrons, skull on leather...: twelve steps, so it repeats."""
    im = leather(w, h)
    d = ImageDraw.Draw(im)
    n = 6
    for k in range(n):
        cx = w * (k + .5) / n
        put(im, "logo_voodoo.png" if k % 2 == 0 else "viral_skull_gray.png", h * .86, cx, h * .5, (110, 40, 190) if k % 2 == 0 else None)
        for q in range(3):
            x = w * (k + 1) / n - 34 + q * 30
            c = [(255, 63, 164), (180, 90, 255), (41, 217, 255)][q]
            for dx in ((0, -w) if x > w - 60 else (0,)):
                d.line((x + dx - 14, h * .24, x + dx + 12, h * .5, x + dx - 14, h * .76), fill=c, width=13, joint="curve")
    d.rectangle((0, 0, w, 8), fill=(255, 255, 255))
    d.rectangle((0, h - 9, w, h), fill=(255, 255, 255))
    return im


def main():
    live = {}
    for c in json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))["categories"]:
        for g in c["games"]:
            live[g["id"]] = g
    for g in GAMES:
        assert g in live and live[g].get("category") != "dev" and not live[g].get("hidden"), f"{g} is not public"
    n = LOGOS + len(GAMES)
    assert n % COLS == 0
    sheet = Image.new("RGB", (W * COLS, H * (n // COLS) + STRIP))
    cells = list(logos())
    assert len(cells) == LOGOS
    for g in GAMES:
        cells.append(Image.open(ART / g / "hero.webp").convert("RGB"))
    for i, c in enumerate(cells):
        sheet.paste(c.resize((W, H), Image.LANCZOS), (i % COLS * W, i // COLS * H))
    sheet.paste(strip(W * COLS, STRIP), (0, sheet.height - STRIP))
    sheet.save(OUT, quality=86, method=6)
    print(OUT.relative_to(ROOT), sheet.size, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
