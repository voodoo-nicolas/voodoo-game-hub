"""Mini Racers: the hub's cover and tile (media/hub/game_art/mini_racers/hero.webp, tile.webp): a frame of the game's own
3D with the title over it. Take the frame first, windowed on a hidden desktop:
    tools/mini_racers_shots.gd -- --out=DIR --tracks=3 --beasts --back=-20 --front=4.2,0.8,-1.5,2.8 --size=1920x1080
    python tools/mini_racers_cover.py DIR/03_rug_cat2.jpg
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "media/hub/game_art/mini_racers"
INK, GOLD, SHINE = (30, 34, 62, 255), (255, 200, 40, 255), (255, 232, 120, 255)

im = ImageEnhance.Color(Image.open(sys.argv[1]).convert("RGB")).enhance(1.12)
lay = Image.new("RGBA", im.size, (0, 0, 0, 0))
dr = ImageDraw.Draw(lay)
for txt, cx, cy, n in [("MINI", 1385, 150, 200), ("RACERS", 1385, 335, 224)]:
    f = ImageFont.truetype(str(ROOT / "games/mini_racers/fonts/title.ttf"), n)
    for dy in (16, 0):
        dr.text((cx, cy + dy), txt, font=f, anchor="mm", fill=INK, stroke_width=24, stroke_fill=INK)
    dr.text((cx, cy), txt, font=f, anchor="mm", fill=GOLD)
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).text((cx, cy), txt, font=f, anchor="mm", fill=255)
    top = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(top).rectangle((0, 0, im.width, cy - 6), fill=SHINE)
    top.putalpha(ImageChops.multiply(top.getchannel("A"), m))
    lay.alpha_composite(top)
lay = lay.rotate(3, center=(1385, 250), resample=Image.BICUBIC)
im.paste(lay, (0, 0), lay)
OUT.mkdir(parents=True, exist_ok=True)
for name, size in [("hero", (960, 540)), ("tile", (320, 180))]:
    im.resize(size, Image.LANCZOS).save(OUT / f"{name}.webp", quality=90, method=6)
    print(name, size)
