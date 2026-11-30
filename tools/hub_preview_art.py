"""Hub preview art from the owner's preview pictures (2026-11-30): cover-crop to 16:9, then
media/hub/game_art/<id>/tile.webp (320x180) + hero.webp (960x540), with CREDITS entries.
    python tools/hub_preview_art.py
"""
import json
from datetime import date
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = Path("D:/Dev/Minigame Art")
ART = {
    "rectangles": "Gridmaster.jpg",
    "block_escape": "Block Escape/Preview.png",
    "arrows": "Arrows/Preview Arrows.png",
    "arrow_cube": "Arrow Cube/landing.png",
    "brick_breaker": "Brick Breaker.jpg",
    "red_mist": "Red Mist/Gemini_Generated_Image_rt9lntrt9lntrt9l.jpg",
    "hue_hunt": "Camera Hunt/CameraHuntPreview.png",
    "last_shift": "Last Shift Preview Image.jpg",
    "archery": "3/drive-download-20261130T014148Z-1-001/Archery/Archery Master.jpg",
    "sky_archers": "3/drive-download-20261130T014148Z-1-001/Archery Clash/Archery Clash preview.jpg",
    "wolf_pack": "Stonewater preview.jpg",
    "fortune_ball": "Fortune Ball.jpg",
    "ink_ninja": "ink ninja/Ink Ninja Preview Image.jpg",
}

def cover(im, w, h):
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))

credits_path = ROOT / "media/CREDITS.json"
credits = json.loads(credits_path.read_text(encoding="utf-8"))
items = credits if isinstance(credits, list) else credits["assets"]
for gid, rel in ART.items():
    src = Image.open(SRC / rel).convert("RGB")
    out = ROOT / "media/hub/game_art" / gid
    out.mkdir(parents=True, exist_ok=True)
    for name, (w, h) in {"tile.webp": (320, 180), "hero.webp": (960, 540)}.items():
        cover(src, w, h).save(out / name, quality=85)
        f = f"media/hub/game_art/{gid}/{name}"
        items[:] = [e for e in items if e.get("file") != f]
        items.append({"file": f, "what": f"Hub art for {gid} ({'tile' if name[0] == 't' else 'hero'} 16:9)",
                      "source": f"owner preview picture D:/Dev/Minigame Art/{rel}",
                      "author": "Viral (owner art, Gemini/ChatGPT)", "licence": "owner-proprietary",
                      "proof": "media/licenses/HUB_GAME_ART.md", "url": "", "date": str(date.today()),
                      "processed_by": f"cover-cropped to 16:9, {w}x{h} WebP q85 (tools/hub_preview_art.py)"})
    print(gid, src.size)
credits_path.write_text(json.dumps(credits, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
