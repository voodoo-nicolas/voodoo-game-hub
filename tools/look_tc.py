"""Runs tools/look_tc.gd (pictures of Tank Clash's valley) on a hidden desktop, without sound, on a throwaway user:// folder.
    python tools/look_tc.py <name> [styles: 0,1,2,3] [views: see tools/look_tc.gd] [--mobile | --web | --full = the full picture on a weak PC]
Pictures and one sheet go to D:/code/worktrees/_look_tc/<name>/."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_look_tc")


def sheet(out: Path, styles: list[str], views: list[str]) -> None:
    """Every picture of this run on one page, a row per mood."""
    from PIL import Image
    rows = [[out / f"s{s}_{v}.jpg" for v in views if (out / f"s{s}_{v}.jpg").exists()] for s in styles]
    rows = [[Image.open(p) for p in r] for r in rows if r]
    if not rows:
        return
    h = 450
    rows = [[im.resize((im.width * h // im.height, h)) for im in r] for r in rows]
    page = Image.new("RGB", (max(sum(im.width for im in r) for r in rows), h * len(rows)))
    for y, r in enumerate(rows):
        x = 0
        for im in r:
            page.paste(im, (x, y * h))
            x += im.width
    page.save(out / "sheet.jpg", quality=88)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    name, styles, views = args[0], args[1] if len(args) > 1 else "0,1,2,3", args[2] if len(args) > 2 else ""
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT / "appdata")
    (OUT / "appdata" / "Godot" / "app_userdata" / "Voodoo").mkdir(parents=True, exist_ok=True)
    hub.ensure_cache()
    exe = hub.godot().replace("_console.exe", ".exe")   # the console one only wraps this
    log = out / "run.log"
    log.unlink(missing_ok=True)
    if "--full" in sys.argv:
        os.environ["HUB_FULL_3D"] = "1"
    method = "mobile" if "--mobile" in sys.argv else "gl_compatibility" if "--web" in sys.argv else "forward_plus"
    cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution 1280x720 --rendering-method {method} --audio-driver Dummy '
           f'--log-file "{log}" --script res://tools/look_tc.gd -- "{out}" {styles} {views}')
    t = time.time()
    with hub.GodotLock():
        code = hub.hidden_desktop_run(cmd, "hub_look_tc", 170, inherit=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    print(f"{time.time() - t:.0f} s, " + ("TIMED OUT" if code is None else f"exit {code}"))
    sheet(out, styles.split(","), [v for v in (views or "aim,tall,mine,rival,winner,above,flash,flight,boom1,boom2,boom3").split(",") if v != "bench"])
    seen = set()
    for line in text.splitlines():
        if (line.startswith(("LOOK", "REFUSED")) or "ERROR" in line or "error" in line) and line not in seen:
            seen.add(line)
            print(" ", line[:300])


if __name__ == "__main__":
    main()
