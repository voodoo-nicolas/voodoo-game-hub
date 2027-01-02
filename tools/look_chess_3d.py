"""Pictures of Chess 3D's board and fights on a hidden desktop, silent, throwaway saves.
    python tools/look_chess_3d.py <name> <shots> [--size 540x960] [--mobile | --web] [--project <folder>]
    python tools/look_chess_3d.py <set id> --preview [--project <folder>]
Shots: see tools/look_chess_3d.gd. --project: a small copy of the game's files that needs no import and no lock.
--preview: makes the set's picture for the SETS card, games/chess_3d/sets/<id>/preview.webp (its light army over its dark
army, each seen from the front); Godot imports it on its next run in the checkout."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_chess3d/look")
ROWS = "row:k7/8/8/8/1PNBRQK1/8/8/8_w_-_-_0_1@3.1416@0.2@2.55,row:8/8/8/1pnbrqk1/8/8/8/K7_w_-_-_0_1@0@0.2@2.55"
CROPS = [(0.238, 0.055, 0.738, 0.58), (0.272, 0.055, 0.772, 0.58)]        # where each row of six stands (left, top, right, bottom)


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
    set_id = take("--set", "")
    method = "mobile" if "--mobile" in argv else "gl_compatibility" if "--web" in argv else "forward_plus"
    preview = "--preview" in argv
    if preview:
        set_id = [a for a in argv if not a.startswith("--")][0]
        name, shots, size = "preview_" + set_id, ROWS, "1600x800"
    else:
        name, shots = [a for a in argv if not a.startswith("--")][:2]
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("*.jpg"):
        f.unlink()
    (OUT.parent / "appdata").mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT.parent / "appdata")
    log = out / "run.log"
    log.unlink(missing_ok=True)
    exe = hub.godot().replace("_console.exe", ".exe")
    cmd = (f'"{exe}" --path "{project}" --resolution {size} --rendering-method {method} --audio-driver Dummy '
           f'--log-file "{log}" --script res://tools/look_chess_3d.gd -- "{out.as_posix()}" "{shots}"' + (f' {set_id}' if set_id else ''))
    t = time.time()
    code = hub.hidden_desktop_run(cmd, "hub_look_c3", 100, inherit=False)
    print(f"{time.time() - t:.0f} s, exit {code}")
    from PIL import Image
    pics = [Image.open(p) for p in sorted(out.glob("*.jpg"), key=lambda p: p.stat().st_mtime)]
    if preview and len(pics) == 2:
        strips = [im.crop((int(im.width * c[0]), int(im.height * c[1]), int(im.width * c[2]), int(im.height * c[3]))) for im, c in zip(pics, CROPS)]
        both = Image.new("RGB", (strips[0].width, strips[0].height * 2))
        both.paste(strips[0], (0, 0))
        both.paste(strips[1], (0, strips[0].height))
        both = both.resize((720, 720 * both.height // both.width), Image.LANCZOS)
        for root in {str(hub.ROOT), project}:
            folder = Path(root) / "games" / "chess_3d" / "sets" / set_id
            if folder.is_dir():
                both.save(folder / "preview.webp", quality=82, method=6)
                print(f"  {folder / 'preview.webp'}: {both.width}x{both.height}, {(folder / 'preview.webp').stat().st_size // 1024} KB")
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
