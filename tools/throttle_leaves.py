"""Throttle: the plants' one picture (games/throttle/art/leaves.webp, 1024 x 256), four cells side by side:
a fir branch, a spray of leaves, a palm / fern frond, bark. All grey (brightness only): throttle_plants.gd gives the colour.

    python tools/throttle_leaves.py [folder of the pack]

From Quaternius "Ultimate Stylized Nature" (CC0), textures only, shrunk; never the normal maps.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/dev/3d/quaternius/ultimatestylizednature/glTF")
OUT = Path(__file__).resolve().parent.parent / "games/throttle/art/leaves.webp"
PAD = 6


def cell(name, box=None, lo=0.55):
    m = Image.open(SRC / name).convert("RGBA")
    if box:
        m = m.crop([int(v * m.size[i % 2]) for i, v in enumerate(box)])
    b = m.getchannel("A").getbbox()
    m = m.crop(b).resize((256 - PAD * 2, 256 - PAD * 2), Image.LANCZOS)
    a = np.asarray(m).astype(float) / 255
    g = a[..., :3] @ [0.35, 0.5, 0.15]
    al = a[..., 3]
    inn = g[al > 0.5]
    g = lo + (1 - lo) * np.clip((g - np.percentile(inn, 3)) / max(np.percentile(inn, 97) - np.percentile(inn, 3), 0.04), 0, 1) if inn.std() > 0.01 else np.ones_like(g)
    out = np.zeros((256, 256, 2))
    out[..., 0] = np.median(g[al > 0.5])                      # no dark seam round the leaves
    out[PAD:-PAD, PAD:-PAD, 0] = np.where(al > 0.3, g, out[0, 0, 0])
    out[PAD:-PAD, PAD:-PAD, 1] = al
    return out


def main():
    rng = np.random.default_rng(5)
    pine = cell("PineTree_Leaves.png", (0, 0, 0.74, 1))
    leaf = cell("Leaves_BW.png")
    # the leaves of the spray are plain white: give each its own brightness and a rib of light
    yy, xx = np.mgrid[0:256, 0:256]
    from scipy import ndimage
    lab, n = ndimage.label(leaf[..., 1] > 0.4)
    tone = np.concatenate([[0.8], rng.uniform(0.62, 1.0, n)])
    leaf[..., 0] = tone[lab] * (0.88 + 0.12 * np.sin((xx + yy) * 0.16))
    frond = cell("PalmTree_Leaves.png", (0, 0, 0.40, 1), 0.5)
    bark = np.asarray(Image.open(SRC / "NormalTree_Bark.jpg").convert("L").resize((256, 256), Image.LANCZOS)).astype(float)
    bark = np.stack([0.45 + 0.55 * (bark - bark.min()) / np.ptp(bark), np.ones((256, 256))], axis=-1)
    a = np.concatenate([pine, leaf, frond, bark], axis=1)
    im = np.concatenate([np.repeat(a[..., :1], 3, axis=2), a[..., 1:]], axis=2)
    Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).save(OUT, quality=88, method=6, exact=True)
    print(OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
