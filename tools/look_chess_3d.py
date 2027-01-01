"""Pictures of Chess 3D's board and fights on a hidden desktop, silent, throwaway saves.
    python tools/look_chess_3d.py <name> <shots> [--size 540x960] [--mobile | --web] [--project <folder>]
Shots: see tools/look_chess_3d.gd. --project: a small copy of the game's files that needs no import and no lock."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_chess3d/look")


def main() -> None:
    argv = sys.argv[1:]

    def take(flag: str, default: str) -> str:
        if flag not in argv:
            return default
        i = argv.index(flag)
        val = argv[i + 1]
        del argv[i:i + 2]
        return val

    size, project = take("--size", "540x960"), take("--project", str(hub.ROOT))
    method = "mobile" if "--mobile" in argv else "gl_compatibility" if "--web" in argv else "forward_plus"
    name, shots = [a for a in argv if not a.startswith("--")][:2]
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("*.jpg"):
        f.unlink()
    os.environ["APPDATA"] = str(OUT.parent / "appdata")
    log = out / "run.log"
    log.unlink(missing_ok=True)
    exe = hub.godot().replace("_console.exe", ".exe")
    cmd = (f'"{exe}" --path "{project}" --resolution {size} --rendering-method {method} --audio-driver Dummy '
           f'--log-file "{log}" --script res://tools/look_chess_3d.gd -- "{out.as_posix()}" "{shots}"')
    t = time.time()
    code = hub.hidden_desktop_run(cmd, "hub_look_c3", 100, inherit=False)
    print(f"{time.time() - t:.0f} s, exit {code}")
    from PIL import Image
    pics = [Image.open(p) for p in sorted(out.glob("*.jpg"), key=lambda p: p.stat().st_mtime)]
    if pics:
        h = 620
        pics = [im.resize((im.width * h // im.height, h)) for im in pics]
        per = 4 if pics[0].width < h else 2
        rows = [pics[i:i + per] for i in range(0, len(pics), per)]
        page = Image.new("RGB", (max(sum(im.width for im in r) for r in rows), h * len(rows)))
        for y, r in enumerate(rows):
            x = 0
            for im in r:
                page.paste(im, (x, y * h))
                x += im.width
        page.save(out / "sheet.png")
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    seen = set()
    for line in text.splitlines():
        if (line.startswith(("LOOK", "REFUSED")) or "error" in line.lower() or line.strip().startswith("at:")) and line not in seen:
            seen.add(line)
            print(" ", line[:260])


if __name__ == "__main__":
    main()
