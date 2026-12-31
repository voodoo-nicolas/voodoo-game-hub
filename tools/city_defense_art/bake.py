"""City Defense RELOADED's pictures: renders the 3D studio (bake.gd) on a hidden desktop, then cuts, shrinks and packs.
    python tools/city_defense_art/bake.py render <what> [px]     what: sprites, one name, city0..city5, comma list
    python tools/city_defense_art/bake.py sheet <names>          one page to look at
    python tools/city_defense_art/bake.py pack [sprites | fx | cities | city0.. | lights]   writes games/city_defense/art/*.webp + city_defense_art_data.gd
Raw renders: D:/code/worktrees/_cd_art/raw (not in the repo)."""
import json
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE.parent))
import hub  # noqa: E402

WORK = Path("D:/code/worktrees/_cd_art")
RAW = WORK / "raw"


def render(what: str, px: str = "0") -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    log = WORK / f"run_{what[:20].replace(',', '_')}.log"
    log.unlink(missing_ok=True)
    exe = hub.godot().replace("_console.exe", ".exe")
    cmd = (f'"{exe}" --path "{HERE}" --resolution 320x200 --rendering-method forward_plus --audio-driver Dummy '
           f'--log-file "{log}" --script res://bake.gd -- "{RAW.as_posix()}" {what} {px}')
    t = time.time()
    code = hub.hidden_desktop_run(cmd, "hub_cd_art", 420, inherit=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    print(f"{time.time() - t:.0f} s, " + ("TIMED OUT" if code is None else f"exit {code}"))
    seen = set()
    for line in text.splitlines():
        if ("rror" in line or "at:" in line or "ERROR" in line) and line not in seen and len(seen) < 25:
            seen.add(line)
            print(" ", line[:240])


def cut(name: str) -> Image.Image:
    """Colours + mask -> a picture with clean see-through edges (the backdrop colour is taken out of the rim)."""
    c = np.asarray(Image.open(RAW / f"{name}_c.png").convert("RGB")).astype(np.float32) / 255
    a = np.asarray(Image.open(RAW / f"{name}_m.png").convert("L")).astype(np.float32)[..., None] / 255
    back = c[0, 0] if a[0, 0, 0] < 0.01 else np.array([0.4, 0.42, 0.5])
    f = np.where(a > 0.02, (c - (1 - a) * back) / np.maximum(a, 0.02), 0)
    return Image.fromarray((np.dstack([np.clip(f, 0, 1), a[..., 0]]) * 255 + 0.5).astype(np.uint8), "RGBA")


def shrink(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Smaller, with the colours weighed by how solid each dot is."""
    a = np.asarray(im).astype(np.float32) / 255
    p = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    ch = [np.asarray(Image.fromarray(p[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]
    al = np.clip(ch[3], 0, 1)
    rgb = [np.where(al > 0.004, np.clip(ch[i] / np.maximum(al, 0.004), 0, 1), 0) for i in range(3)]
    return Image.fromarray((np.dstack([*rgb, al]) * 255 + 0.5).astype(np.uint8), "RGBA")


def sheet(names: str, h: int = 260) -> None:
    ims = []
    for n in names.split(","):
        im = cut(n)
        im = im.resize((max(1, im.width * h // im.height), h), Image.LANCZOS)
        ims.append(im)
    rows, x, y, page_w = [], 0, 0, 1800
    for im in ims:
        if x + im.width > page_w and x:
            x, y = 0, y + h + 6
        rows.append((im, x, y))
        x += im.width + 6
    page = Image.new("RGB", (page_w, y + h), (96, 116, 150))
    for im, x, y in rows:
        page.paste(im, (x, y), im)
    page.save(WORK / "sheet.jpg", quality=88)
    print(WORK / "sheet.jpg")


ART = ROOT / "games" / "city_defense" / "art"
DATA = ROOT / "scripts" / "games" / "city_defense" / "city_defense_art_data.gd"
BOSSES = ["zeppelin", "fortress", "carrier", "dreadnought", "battleship", "mothership"]
SMALL, BIG = 2.6, 2.2        # picture dots per game unit: planes and guns, boss ships
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=1
compress/high_quality=false
compress/lossy_quality=%s
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
process/premult_alpha=false
process/size_limit=0
detect_3d/compress_to=0
"""


def specs() -> dict:
    """Picture size, middle and pitch of every sprite, read out of sprites.gd."""
    import re
    out = {}
    text = (HERE / "sprites.gd").read_text(encoding="utf-8")
    for m in re.finditer(r'"(\w+)": \{"size": Vector2\(([\d.]+), ([\d.]+)\)([^}]*)\}', text):
        rest = m[4]
        mid = re.search(r'"mid": Vector2\((-?[\d.]+), (-?[\d.]+)\)', rest)
        pitch = re.search(r'"pitch": (-?[\d.]+)', rest)
        out[m[1]] = (float(m[2]), float(m[3]), (float(mid[1]), float(mid[2])) if mid else (0.0, 0.0), float(pitch[1]) if pitch else -9.0)
    return out


def trimmed(name: str, spec, px: float):
    """The sprite at px dots a unit without its empty border, and where its own zero point sits in it."""
    w, h, mid, pitch = spec
    im = shrink(cut(name), (round(w * 10 * px), round(h * 10 * px)))
    ox = im.width / 2 - mid[0] * 10 * px
    oy = im.height / 2 + mid[1] * 10 * px * np.cos(np.radians(pitch))
    box = im.getchannel("A").point(lambda v: 255 if v > 5 else 0).getbbox()
    return im.crop(box), round(ox - box[0], 1), round(oy - box[1], 1)


FLYERS = ("duster", "fighter", "bomber", "heli", "jet", "stealth", "kamikaze", "friend")
SHOTS = ("bomb", "cluster", "missile", "homing", "sam_shot")


def rimmed(name: str, im: Image.Image, ox: float, oy: float):
    """Brighter, with a fine outline so it reads at game size: pale round what flies, dark round what stands."""
    from scipy import ndimage as nd
    m = 5
    big = Image.new("RGBA", (im.width + 2 * m, im.height + 2 * m))
    big.paste(im, (m, m))
    a = np.asarray(big).astype(np.float32) / 255
    al = a[..., 3]
    air = name in FLYERS or name in BOSSES
    col, wide, power = ((0.86, 0.91, 1.0), 1.7, 0.72) if air else ((0.03, 0.04, 0.08), 2.0, 0.8)
    if name in BOSSES:
        wide, power = 1.4, 0.45
    if name in SHOTS:
        col, wide, power = (1.0, 0.86, 0.8), 1.5, 0.7
    out = np.clip(wide + 0.5 - nd.distance_transform_edt(al < 0.5), 0, 1) * power
    rgb = np.clip(a[..., :3] ** 0.84 * 1.08, 0, 1)
    al2 = al + out * (1 - al)
    mix = (rgb * al[..., None] + np.array(col) * (out * (1 - al))[..., None]) / np.maximum(al2, 1e-3)[..., None]
    return Image.fromarray((np.dstack([np.clip(mix, 0, 1), al2]) * 255 + 0.5).astype(np.uint8), "RGBA"), ox + m, oy + m


def shelves(items: list, width: int, pad: int = 8):
    """Packs (name, picture) into one sheet, tallest first."""
    items = sorted(items, key=lambda t: -t[1].height)
    x = y = pad
    row, places = 0, {}
    for name, im in items:
        if x + im.width + pad > width:
            x, y, row = pad, y + row + pad, 0
        places[name] = (x, y)
        x += im.width + pad
        row = max(row, im.height)
    page = Image.new("RGBA", (width, (y + row + pad + 3) // 4 * 4))
    for name, im in items:
        page.paste(im, places[name])
    return page, places


def bleed(im: Image.Image) -> Image.Image:
    """Colours run on under the see-through dots, so smaller copies get no dark rim."""
    from scipy import ndimage as nd
    a = np.asarray(im).copy()
    idx = nd.distance_transform_edt(a[..., 3] < 8, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][tuple(idx)]
    return Image.fromarray(a, "RGBA")


def save(im: Image.Image, name: str, q: int = 88, keep: float = 0.85) -> None:
    f = ART / f"{name}.webp"
    im.save(f, quality=q, method=6, exact=True, alpha_quality=95)
    note = f.with_suffix(".webp.import")
    if not note.exists():
        note.write_text(IMPORT % (f.relative_to(ROOT).as_posix(), keep), encoding="utf-8", newline="\n")
    print(f"  {name}.webp {im.size} {f.stat().st_size // 1024} KB")


def top_of(i: int) -> float:
    a = np.asarray(Image.open(ART / f"city{i}.webp").getchannel("A")) > 6
    b = np.asarray(Image.open(ART / f"city{i}_light.webp").convert("L")) > 8
    return round(float(max(0.0, min(np.argmax(a.any(1)) / a.shape[0], np.argmax(b.any(1)) / b.shape[0]) - 0.006)), 3)


BLOOM = [0.5, 0.6, 0.75, 1.0, 0.8, 0.5]      # how far each town's lamps shine into the air


def bloom(im: Image.Image, power: float) -> Image.Image:
    """Lamps and signs with their glow in the air around them, near and far."""
    from scipy import ndimage as nd
    a = np.asarray(im).astype(np.float32) / 255
    halo = np.zeros_like(a)
    for sig, k in ((2.5, 0.55), (9.0, 0.6), (30.0, 0.55)):
        halo += k * power * np.dstack([nd.gaussian_filter(a[..., c], sig) for c in range(3)])
    sign = np.clip(nd.gaussian_filter(a.max(2), 2.0) * 1.7, 0, 1)[..., None]     # a large sign keeps its own colours
    out = a + halo * (1 - 0.92 * sign)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")


def pack(only: str = "") -> None:
    import fx
    ART.mkdir(parents=True, exist_ok=True)
    sp, lines = specs(), []
    if only in ("", "sprites"):
        items, at = [], {}
        for n in sp:
            if n in BOSSES:
                continue
            im, ox, oy = rimmed(n, *trimmed(n, sp[n], SMALL))
            items.append((n, im))
            at[n] = (ox, oy)
        page, places = shelves(items, 1536)
        save(bleed(page), "sprites")
        size = dict(items)
        cuts = {n: [*places[n], size[n].width, size[n].height, *at[n]] for n in at}
        bosses = {}
        for n in BOSSES:
            im, ox, oy = rimmed(n, *trimmed(n, sp[n], BIG))
            save(bleed(im), "boss_" + n)
            bosses[n] = [0, 0, im.width, im.height, ox, oy]
        j = json.loads((WORK / "cuts.json").read_text()) if (WORK / "cuts.json").exists() else {}
        (WORK / "cuts.json").write_text(json.dumps({**j, "CUTS": cuts, "BOSS": bosses}))
    if only in ("", "sprites", "fx"):
        items, hv = [], fx.heavy()
        for name, ims in {"fire": hv["fire"], "boom": hv["boom"], "smoke": fx.smoke(), "flame": fx.flame()}.items():
            items += [(f"{name}{i}", im) for i, im in enumerate(ims)]
        items += list(fx.singles().items())
        page, places = shelves(items, 1024)
        save(bleed(page), "fx")
        fxc = {n: [*places[n], im.width, im.height] for n, im in items}
        page, places = shelves([(f"cloud{i}", im) for i, im in enumerate(hv["cloud"])], 1032)
        save(bleed(page), "clouds")
        clouds = {n: [*p, 500, 200] for n, p in places.items()}
        j = json.loads((WORK / "cuts.json").read_text())
        (WORK / "cuts.json").write_text(json.dumps({**j, "FX": fxc, "CLOUD": clouds}))
    if only in ("", "cities", "lights") or only[:4] == "city":
        for i in [int(only[4])] if only[4:].isdigit() else range(6):
            if only != "lights":
                save(bleed(cut(f"city{i}")), f"city{i}", 86, 0.8)
            li = Image.open(RAW / f"city{i}_l.png").convert("RGB")
            save(bloom(li.resize((li.width // 2, li.height // 2), Image.LANCZOS), BLOOM[i]), f"city{i}_light", 80, 0.75)
    j = json.loads((WORK / "cuts.json").read_text())
    lines = ["extends RefCounted", "", "## GENERATED by tools/city_defense_art/bake.py pack: do not edit.",
             "## CUTS / BOSS: [x, y, w, h, zero point x, y] in the picture; FX / CLOUD: [x, y, w, h].",
             "## SPOTS per town, in game units from the middle of the picture / above the ground line.", "",
             f"const SMALL := {SMALL}", f"const BIG := {BIG}"]
    for k in ("CUTS", "BOSS", "FX", "CLOUD"):
        lines.append(f"const {k} := {{")
        lines += [f'\t"{n}": {v},' for n, v in j[k].items()]
        lines.append("}")
    lines.append("const SPOTS := [")
    for i in range(6):
        lines.append("\t" + json.dumps(json.loads((RAW / f"city{i}.json").read_text())) + ",")
    lines.append("]")
    lines.append("## How much of each town picture is empty air at its top (0-1): not drawn.")
    lines.append(f"const TOPS := {[top_of(i) for i in range(6)]}")
    DATA.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    {"render": render, "sheet": sheet, "pack": pack}.get(sys.argv[1], lambda *a: print(__doc__))(*sys.argv[2:])
