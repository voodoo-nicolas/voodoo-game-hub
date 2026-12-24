"""IQ Test standalone app: launcher icons, the 512 store icon and the 1024x500 feature graphic, cut from the owner's
Landing picture (games/voodoo_iq/landing_bg.jpg, which is NOT changed). Run from the repo root:
    python tools/iq_icons.py
The picture is widened with its own mirrored edges so the brain sits inside Android's
adaptive-icon safe zone (the middle two thirds)."""
from pathlib import Path
from PIL import Image, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "games/voodoo_iq/landing_bg.jpg"
CX, CY = 410, 470   # the middle of the brain in the picture


def square(side: int) -> Image.Image:
    im = Image.open(SRC).convert("RGB")
    pad = side
    wide = Image.new("RGB", (im.width + 2 * pad, im.height + 2 * pad))
    wide.paste(im, (pad, pad))
    wide.paste(ImageOps.mirror(im), (pad - im.width, pad))
    wide.paste(ImageOps.mirror(im), (pad + im.width, pad))
    strip = wide.crop((0, pad, wide.width, pad + im.height))
    wide.paste(ImageOps.flip(strip), (0, pad - im.height))
    wide.paste(ImageOps.flip(strip), (0, pad + im.height))
    x, y = pad + CX - side // 2, pad + CY - side // 2
    return wide.crop((x, y, x + side, y + side))


def feature() -> Image.Image:
    """1024x500 for the store page: the owner's hub teaser picture (16:9), scaled to the width;
    a thin strip is off the top and bottom. The picture itself is not changed."""
    im = Image.open(ROOT / "media/hub/game_art/voodoo_iq/hero.webp").convert("RGB")
    im = im.resize((1024, round(im.height * 1024 / im.width)), Image.LANCZOS)
    top = (im.height - 500) // 2
    return im.crop((0, top, 1024, top + 500))


def main() -> None:
    out = ROOT / "solo/voodoo_iq/launcher"
    out.mkdir(parents=True, exist_ok=True)
    square(700).resize((192, 192), Image.LANCZOS).save(out / "main_192.png")
    square(1000).resize((432, 432), Image.LANCZOS).convert("RGBA").save(out / "adaptive_foreground_432.png")
    square(1000).resize((432, 432), Image.LANCZOS).filter(ImageFilter.GaussianBlur(18)).save(out / "adaptive_background_432.png")
    store = ROOT / "docs/standalone/voodoo_iq/store"
    store.mkdir(parents=True, exist_ok=True)
    square(700).resize((512, 512), Image.LANCZOS).convert("RGBA").save(store / "icon_512.png")
    feature().save(store / "feature_1024x500.png")
    print("icons written")


if __name__ == "__main__":
    main()
