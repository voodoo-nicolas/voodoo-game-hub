"""Runs tools/shot_beached2_quests.gd (a player who only follows the glow; the animals; the easter eggs of Beached, id
beached2) on a hidden desktop, without sound, on a throwaway user:// folder.
    python tools/shot_beached2_quests.py [story|cave|live|live2|phone|rooms|edges|zoo|odd|jobs|lapse] [look]
Pictures and sheet.jpg go to D:/code/worktrees/_look_beached2/<what>/."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

what = sys.argv[1] if len(sys.argv) > 1 else "story"
out = Path("D:/code/worktrees/_look_beached2") / what
out.mkdir(parents=True, exist_ok=True)
for old in out.glob("*.jpg"):
    old.unlink()
app = Path("D:/code/worktrees/_look_beached2/appdata_" + what)
(app / "Godot" / "app_userdata" / "Voodoo").mkdir(parents=True, exist_ok=True)
os.environ["APPDATA"] = str(app)
os.environ["HUB_DEMO"] = "0"      # the whole game, as a subscriber has it (the demo ends with the opening)
hub.ensure_cache()
exe = hub.godot().replace("_console.exe", ".exe")
log = out / "run.log"
log.unlink(missing_ok=True)
with hub.GodotLock():
    t = time.time()
    code = hub.hidden_desktop_run(
        f'"{exe}" --path "{hub.ROOT}" --resolution {os.environ.get("LOOK_RES", "1280x720")} --rendering-method {os.environ.get("LOOK_RENDER", "forward_plus")} --audio-driver Dummy --log-file "{log}" '
        f'--script res://tools/shot_beached2_quests.gd -- "{out}" {what}', "hub_look_beached2", int(os.environ.get("LOOK_TIME", "170")), inherit=False)
print(f"{time.time() - t:.0f} s,", "TIMED OUT" if code is None else f"exit {code}")
seen = set()
for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
    if (line.startswith(("LOOK", "REFUSED")) or "ERROR" in line or "rror:" in line or "res://" in line) and line not in seen:
        seen.add(line)
        print(" ", line[:300])
from PIL import Image
ims = [Image.open(p).resize((640, 360)) for p in sorted(out.glob("*.jpg")) if p.stem != "sheet"]
if ims:
    page = Image.new("RGB", (1920, 360 * ((len(ims) + 2) // 3)))
    for i, im in enumerate(ims):
        page.paste(im, (640 * (i % 3), 360 * (i // 3)))
    page.save(out / "sheet.jpg", quality=86)
    print("sheet:", ", ".join(p.stem for p in sorted(out.glob("*.jpg")) if p.stem != "sheet"))
