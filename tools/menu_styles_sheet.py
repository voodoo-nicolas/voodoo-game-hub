"""Contact sheet of every MenuStyles Landing layout (tools/templates/menu_styles.gd).

    python tools/menu_styles_sheet.py [--styles holo,tavern] [--game reversi]

Runs tools/shot_menu_styles.gd in portrait (405x720) and landscape (720x405), on a throwaway
user:// folder, then tiles docs/claude/menu-styles-sheets/<orient>_<scale>.png: one row per style,
three columns (full list / two rows / one row), each cell captioned with the box count
(STANDARDS §19f: 3 or fewer). Prints every shot over 3 boxes as BOXES lines and exits 1 if any.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hub  # noqa: E402

OUT = hub.ROOT / "docs" / "claude" / "menu-styles-sheets"


def main() -> int:
    from PIL import Image, ImageDraw, ImageFont
    ap = argparse.ArgumentParser()
    ap.add_argument("--styles", default="")
    ap.add_argument("--game", default="reversi")
    a = ap.parse_args()
    scene = hub.load_manifest()["games"][a.game]["scene"]
    shots = Path(tempfile.mkdtemp(prefix="menu_styles_"))
    OUT.mkdir(parents=True, exist_ok=True)
    over = []
    hub.ensure_cache()
    for orient, size in (("portrait", "405x720"), ("landscape", "720x405")):
        odir = shots / orient
        with tempfile.TemporaryDirectory() as tmp:
            ud = Path(tmp) / "Godot" / "app_userdata" / "Voodoo"
            ud.mkdir(parents=True)
            (ud / "settings.json").write_text(json.dumps({"text_size": 0}), encoding="utf-8")
            with hub.GodotLock():
                proc = subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--resolution", size, "--position", "40,40",
                                       "--script", "res://tools/shot_menu_styles.gd", "--", scene, str(odir), a.styles],
                                      capture_output=True, text=True, encoding="utf-8", errors="replace",
                                      timeout=900, env={**os.environ, "APPDATA": tmp})
        for l in (proc.stdout + proc.stderr).splitlines():
            if hub.ERROR_RE.search(l):
                print("   ", l)
        bj = odir / "boxes.json"
        if not bj.is_file():
            print(proc.stdout[-2000:] + proc.stderr[-2000:])
            return 2
        boxes = json.loads(bj.read_text(encoding="utf-8"))
        font = ImageFont.load_default(size=16)
        for scale in ("1.0", "1.4"):
            d = odir / scale
            styles = sorted({p.stem.rsplit("_", 1)[0] for p in d.glob("*.png")},
                            key=lambda s: list(dict.fromkeys(k.split()[1] for k in boxes)).index(s))
            cell_w = 240 if orient == "portrait" else 360
            rows_img = []
            for st in styles:
                cells = []
                for rows in ("full", "two", "one"):
                    im = Image.open(d / f"{st}_{rows}.png").convert("RGB")
                    im = im.resize((cell_w, int(im.height * cell_w / im.width)))
                    n = boxes.get(f"{scale} {st} {rows}", -1)
                    if n > 3:
                        over.append(f"BOXES {orient} {scale} {st} {rows}: {n}")
                    cap = Image.new("RGB", (cell_w, 24), (20, 20, 24) if n <= 3 else (150, 20, 20))
                    ImageDraw.Draw(cap).text((6, 3), f"{st} / {rows} / boxes {n}", fill=(255, 255, 255), font=font)
                    c = Image.new("RGB", (cell_w, im.height + 24))
                    c.paste(cap, (0, 0))
                    c.paste(im, (0, 24))
                    cells.append(c)
                row = Image.new("RGB", (cell_w * 3 + 16, cells[0].height + 8), (40, 40, 48))
                for i, c in enumerate(cells):
                    row.paste(c, (i * (cell_w + 8), 4))
                rows_img.append(row)
            # two style rows side by side keeps the sheet readable
            half = (len(rows_img) + 1) // 2
            colw = rows_img[0].width
            sheet = Image.new("RGB", (colw * 2 + 8, sum(r.height for r in rows_img[:half])), (40, 40, 48))
            y = [0, 0]
            for i, r in enumerate(rows_img):
                k = 0 if i < half else 1
                sheet.paste(r, (k * (colw + 8), y[k]))
                y[k] += r.height
            name = f"{orient}_{scale}.png" if not a.styles else f"{orient}_{scale}_{a.styles.replace(',', '-')}.png"
            sheet.save(OUT / name)
            print("wrote", OUT / name)
    shutil.rmtree(shots, ignore_errors=True)
    for l in over:
        print(l)
    return 1 if over else 0


if __name__ == "__main__":
    sys.exit(main())
