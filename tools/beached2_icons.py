"""Beached 2: item icons made from pieces of the owner's own icon art (2026-12-16).

The owner's icons are painted; for items that never had one (owner 2026-12-16: "make sure she can make
baskets/chests that have a sprite") this cuts textures out of existing art and shapes them:
  palm_basket  <- the straw weave of art/icons/frond_hat.webp
  wood_chest   <- planks in the wood colour of art/debris_crate.webp
  birdcage     <- drawn: bamboo bars round the red parrot
Run:  python tools/beached2_icons.py
"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import os

ART = os.path.join(os.path.dirname(__file__), "..", "games", "beached2", "art")
OUT = os.path.join(ART, "icons")
W, H = 136, 136
LINE = (74, 48, 24, 255)


def tile(src, box, size):
    """Repeat the crop `box` of `src` over `size`."""
    piece = src.crop(box)
    out = Image.new("RGBA", size)
    for y in range(0, size[1], piece.height):
        for x in range(0, size[0], piece.width):
            out.paste(piece, (x, y))
    return out


def shade(img, mask, top=1.08, bottom=0.7):
    """Light from above: brighter top, darker bottom, inside `mask`."""
    grad = Image.linear_gradient("L").resize(img.size)
    out = img.copy()
    px = out.load()
    g = grad.load()
    m = mask.load()
    for y in range(img.height):
        for x in range(img.width):
            if m[x, y] == 0:
                continue
            k = top + (bottom - top) * g[x, y] / 255.0
            r, gg, b, a = px[x, y]
            px[x, y] = (min(255, int(r * k)), min(255, int(gg * k)), min(255, int(b * k)), a)
    return out


def outline(mask, width=3):
    grown = mask.filter(ImageFilter.MaxFilter(width * 2 + 1))
    return ImageChops.subtract(grown, mask)


def compose(layers):
    """layers: list of (rgba image, mask). Later ones on top; each gets a dark outline."""
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for layer in layers:
        img, mask = layer[0], layer[1]
        ol = outline(mask, layer[2] if len(layer) > 2 else 3)
        canvas.paste(Image.new("RGBA", (W, H), LINE), (0, 0), ol)
        canvas.paste(img, (0, 0), mask)
    return canvas


def basket():
    hat = Image.open(os.path.join(OUT, "frond_hat.webp")).convert("RGBA")
    weave = tile(hat, (48, 14, 88, 40), (W, H))
    # body: a rounded tub, wider at the top
    body = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(body)
    d.polygon([(22, 58), (114, 58), (104, 118), (32, 118)], fill=255)
    d.ellipse((32, 108, 104, 126), fill=255)
    body_img = shade(weave, body)
    # rim: a rope-coloured band
    rim = Image.new("L", (W, H), 0)
    ImageDraw.Draw(rim).ellipse((16, 48, 120, 70), fill=255)
    inner = Image.new("L", (W, H), 0)
    ImageDraw.Draw(inner).ellipse((26, 52, 110, 66), fill=255)
    rim_ring = ImageChops.subtract(rim, inner)
    rim_img = Image.new("RGBA", (W, H), (176, 136, 82, 255))
    inside = Image.new("RGBA", (W, H), (92, 64, 32, 255))
    # handle: an arc of the weave
    handle = Image.new("L", (W, H), 0)
    ImageDraw.Draw(handle).arc((30, 6, 106, 100), 200, 340, fill=255, width=9)
    handle_img = shade(tile(hat, (48, 14, 88, 40), (W, H)), handle, 1.1, 0.9)
    return compose([(handle_img, handle), (inside, inner), (body_img, body), (rim_img, rim_ring)])


def planks_tex(crate):
    """Horizontal planks in the crate's own wood colour, with seams and a little grain."""
    import random
    rnd = random.Random(7)
    base = crate.crop((10, 60, 40, 140)).convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
    out = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(out)
    y = 0
    while y < H:
        k = rnd.uniform(0.9, 1.12)
        col = tuple(min(255, int(c * k * 1.15)) for c in base) + (255,)
        d.rectangle((0, y, W, y + 12), fill=col)
        for i in range(5):
            gx = rnd.randint(0, W)
            gl = rnd.randint(12, 40)
            gy = y + rnd.randint(3, 9)
            d.line((gx, gy, gx + gl, gy), fill=tuple(int(c * 0.8) for c in col[:3]) + (255,), width=1)
        d.line((0, y + 12, W, y + 12), fill=(70, 46, 24, 255), width=2)
        y += 14
    return out


def chest():
    crate = Image.open(os.path.join(ART, "debris_crate.webp")).convert("RGBA")
    planks = planks_tex(crate)
    box = Image.new("L", (W, H), 0)
    ImageDraw.Draw(box).rectangle((14, 64, 122, 122), fill=255)
    box_img = shade(planks, box, 1.0, 0.72)
    lid = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(lid)
    d.rectangle((12, 46, 124, 66), fill=255)
    d.pieslice((12, 22, 124, 70), 180, 360, fill=255)
    lid_img = shade(planks, lid, 1.15, 0.9)
    bands = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(bands)
    for x in (26, 102):
        d.rectangle((x, 30, x + 9, 122), fill=255)
    d.rectangle((14, 62, 122, 68), fill=255)
    band_img = Image.new("RGBA", (W, H), (96, 92, 88, 255))
    lock = Image.new("L", (W, H), 0)
    ImageDraw.Draw(lock).rounded_rectangle((60, 58, 76, 80), 3, fill=255)
    lock_img = Image.new("RGBA", (W, H), (214, 172, 64, 255))
    return compose([(box_img, box), (lid_img, lid), (band_img, ImageChops.multiply(bands, ImageChops.add(box, lid))), (lock_img, lock)])


def birdcage():
    """A bamboo dome cage with the red parrot inside."""
    hat = Image.open(os.path.join(OUT, "frond_hat.webp")).convert("RGBA")
    bam = (196, 164, 98, 255)
    bars = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(bars)
    d.arc((22, 8, 114, 100), 180, 360, fill=255, width=6)
    for x in (26, 44, 62, 80, 98, 110):
        d.line((x, 52 if x in (26, 110) else 18 + abs(x - 68) // 3, x, 120), fill=255, width=3)
    d.rectangle((18, 116, 118, 128), fill=255)
    d.rectangle((22, 52, 114, 57), fill=255)
    d.ellipse((60, 0, 76, 14), fill=255)
    bar_img = shade(Image.new("RGBA", (W, H), bam), bars, 1.12, 0.82)
    bird = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(bird)
    d.ellipse((48, 64, 84, 108), fill=255)
    d.ellipse((54, 44, 82, 72), fill=255)
    bird_img = Image.new("RGBA", (W, H), (214, 40, 32, 255))
    wing = Image.new("L", (W, H), 0)
    ImageDraw.Draw(wing).ellipse((50, 74, 70, 104), fill=255)
    wing_img = Image.new("RGBA", (W, H), (240, 196, 40, 255))
    tail = Image.new("L", (W, H), 0)
    ImageDraw.Draw(tail).polygon([(60, 104), (74, 104), (70, 122), (62, 122)], fill=255)
    tail_img = Image.new("RGBA", (W, H), (40, 90, 220, 255))
    beak = Image.new("L", (W, H), 0)
    ImageDraw.Draw(beak).polygon([(80, 54), (92, 60), (80, 66)], fill=255)
    beak_img = Image.new("RGBA", (W, H), (240, 230, 200, 255))
    eye = Image.new("L", (W, H), 0)
    ImageDraw.Draw(eye).ellipse((70, 52, 76, 58), fill=255)
    out = compose([(tail_img, tail), (bird_img, bird), (wing_img, wing), (beak_img, beak), (bar_img, bars, 1)])
    out.paste(Image.new("RGBA", (W, H), (20, 16, 12, 255)), (0, 0), eye)
    return out


if __name__ == "__main__":
    for name, fn in (("palm_basket", basket), ("wood_chest", chest), ("birdcage", birdcage)):
        img = fn()
        img = img.crop(img.getbbox())
        img.save(os.path.join(OUT, name + ".webp"), "WEBP", quality=90)
        print("wrote", name, img.size)
