"""DEATH sprite bake: 3D skeleton -> outlined 2D sprite sheet.

    python tools/death_bake.py

1. Runs tools/death_bake.gd in a throwaway Godot project (a window opens
   briefly; it does not touch this checkout's import cache or saves).
2. Adds a dark cartoon outline round every frame.
3. Packs the frames into games/death/sprites/skeleton.png and writes
   games/death/sprites/skeleton.json (cell size, feet pivot, clips, hand
   and shoulder points per frame, aim angles).

Needs the owner's model library (D:/dev/3d, Quaternius pirate kit, CC0).
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "death" / "sprites"
COLS = 16
OUTLINE = (24, 16, 30)
OUTLINE_PX = 2


def godot() -> str:
    sys.path.insert(0, str(ROOT / "tools"))
    import hub  # noqa: E402
    return hub.godot()


def outline(img: Image.Image) -> Image.Image:
    a = img.getchannel("A")
    grown = a.point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.MaxFilter(OUTLINE_PX * 2 + 1))
    grown = grown.filter(ImageFilter.GaussianBlur(0.6))
    back = Image.new("RGBA", img.size, OUTLINE + (0,))
    back.putalpha(grown)
    back.alpha_composite(img)
    return back


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        proj = Path(tmp) / "proj"
        frames = Path(tmp) / "frames"
        proj.mkdir()
        (proj / "project.godot").write_text('config_version=5\n[application]\nconfig/name="death_bake"\n', encoding="utf-8")
        script = proj / "death_bake.gd"
        shutil.copy(ROOT / "tools" / "death_bake.gd", script)
        proc = subprocess.run([godot(), "--path", str(proj), "-s", "death_bake.gd", "--", str(frames)],
                              capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600)
        log = proc.stdout + proc.stderr
        if "baked" not in log:
            print(log)
            raise SystemExit("bake failed")
        meta = json.loads((frames / "frames.json").read_text(encoding="utf-8"))
        n = len(meta["hand"])
        cw, ch = meta["cell"]
        rows = (n + COLS - 1) // COLS
        sheet = Image.new("RGBA", (cw * COLS, ch * rows), (0, 0, 0, 0))
        for i in range(n):
            f = Image.open(frames / f"f_{i:03d}.png").convert("RGBA")
            sheet.alpha_composite(outline(f), ((i % COLS) * cw, (i // COLS) * ch))
        meta["cols"] = COLS
        meta["frames"] = n
        OUT.mkdir(parents=True, exist_ok=True)
        sheet.save(OUT / "skeleton.png", optimize=True)
        (OUT / "skeleton.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
        print(f"{n} frames -> {OUT / 'skeleton.png'} ({(OUT / 'skeleton.png').stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
