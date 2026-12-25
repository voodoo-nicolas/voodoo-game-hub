"""Deadly Divas (id sniper_shot): the title lettering, and the owner's picture with the title set in the scope's
ring for the hub tile and preview (owner, 2026-12-24: "you add the title in", "use that for the landing screen,
thumbnail, everything"). The picture itself is only scaled whole, never cropped or repainted.
    python tools/sniper_shot_title.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont
ROOT = Path(__file__).resolve().parent.parent
SRC = Image.open(ROOT / "reference/art/games/sniper_shot_landing_src.webp").convert("RGB")
FONT = str(ROOT / "games/sniper_shot/title.ttf")
RING = (1168, 398)          # middle of the painted ring, in the picture

def logo(lines, width):
    """The lettering on nothing: cream to gold, a dark edge and a soft shadow. Every line fills the width."""
    rows, y = [], 0
    for t in lines:
        fs = 40
        while ImageFont.truetype(FONT, fs + 1).getlength(t) <= width: fs += 1
        f = ImageFont.truetype(FONT, fs); b = f.getbbox(t); rows.append((t, f, y - b[1], b)); y += b[3] - b[1] + int(width * .035)
    pad = int(width * .05); size = (width + pad * 2, y + pad * 2)
    m = Image.new("L", size); e = Image.new("L", size); dm, de = ImageDraw.Draw(m), ImageDraw.Draw(e)
    g = Image.new("RGB", size); px = ImageDraw.Draw(g)
    for t, f, yy, b in rows:
        at = (pad + (width - f.getlength(t)) / 2, pad + yy)
        dm.text(at, t, font=f, fill=255); de.text(at, t, font=f, fill=255, stroke_width=max(4, width // 70))
        top, h = pad + yy + b[1], b[3] - b[1]
        for i in range(h + 1):
            u = i / h; a, z = ((255, 246, 214), (255, 205, 92)) if u < .5 else ((255, 190, 62), (214, 92, 24)); k = (u % .5) * 2 if u < 1 else 1
            px.line([(0, top + i), (size[0], top + i)], fill=tuple(int(a[j] + (z[j] - a[j]) * k) for j in range(3)))
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    sh = Image.new("RGBA", size, (30, 12, 2, 255)); sh.putalpha(e.filter(ImageFilter.GaussianBlur(width / 60)).point(lambda v: int(v * .8)))
    ed = Image.new("RGBA", size, (38, 16, 6, 255)); ed.putalpha(e)
    g = g.convert("RGBA"); g.putalpha(m)
    for l in (sh, ed, g): out = Image.alpha_composite(out, l)
    return out

def main():
    G = ROOT / "games/sniper_shot"; H = ROOT / "media/hub/game_art/sniper_shot"; H.mkdir(parents=True, exist_ok=True)
    SRC.save(G / "landing_bg.jpg", quality=88, optimize=True)
    two = logo(["DEADLY", "DIVAS"], 620)
    two.save(G / "title_two.webp", quality=92); logo(["DEADLY DIVAS"], 960).save(G / "title_one.webp", quality=92)
    full = SRC.convert("RGBA"); full.alpha_composite(two, (RING[0] - two.width // 2, RING[1] - two.height // 2)); full = full.convert("RGB")
    full.resize((960, 540), Image.LANCZOS).save(H / "hero.webp", quality=85, method=6)
    full.resize((320, 180), Image.LANCZOS).save(H / "tile.webp", quality=88, method=6)
    print("ok", two.size)

if __name__ == "__main__":
    main()
