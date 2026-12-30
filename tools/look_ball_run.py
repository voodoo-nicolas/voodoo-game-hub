"""Pictures and frame times of Ball Run's 3D view (tools/look_ball_run.gd) on a hidden desktop, silent,
with a throwaway user:// folder.
    python tools/look_ball_run.py <name> [spots: z0,z2,loop,saw...] [--bench] [--skull] [--glow] [--mobile | --web]
        [--size 540x960] [--world res://tools/older_copy_of_the_world.gd]
Pictures and one sheet go to D:/code/worktrees/_look_br/<name>/."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_look_br")


def main() -> None:
    argv, size = sys.argv[1:], "540x960"
    if "--size" in argv:
        i = argv.index("--size")
        size = argv[i + 1]
        del argv[i:i + 2]
    world = ""
    if "--world" in argv:
        i = argv.index("--world")
        world = " world=" + argv[i + 1]
        del argv[i:i + 2]
    args = [a for a in argv if not a.startswith("--")]
    name, spots = args[0], args[1] if len(args) > 1 else "z0"
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT / "appdata")
    (OUT / "appdata" / "Godot" / "app_userdata" / "Voodoo").mkdir(parents=True, exist_ok=True)
    hub.ensure_cache()
    exe = hub.godot().replace("_console.exe", ".exe")
    log = out / "run.log"
    log.unlink(missing_ok=True)
    method = "mobile" if "--mobile" in argv else "gl_compatibility" if "--web" in argv else "forward_plus"
    cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution {size} --rendering-method {method} --audio-driver Dummy '
           f'--log-file "{log}" --script res://tools/look_ball_run.gd -- "{out.as_posix()}" {spots} '
           + ("bench" if "--bench" in argv else "pic") + (" skull" if "--skull" in argv else "")
           + (" glow" if "--glow" in argv else "") + world)
    t = time.time()
    with hub.GodotLock():
        t = time.time()
        code = hub.hidden_desktop_run(cmd, "hub_look_br", 240, inherit=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    print(f"{time.time() - t:.0f} s, " + ("TIMED OUT" if code is None else f"exit {code}"))
    from PIL import Image
    pics = [out / f"{s}.jpg" for s in spots.split(",")]
    pics = [Image.open(p) for p in pics if p.exists() and p.stat().st_mtime > t]
    if pics:
        h = 640
        pics = [im.resize((im.width * h // im.height, h)) for im in pics]
        per = max(1, min(len(pics), 5))
        rows = [pics[i:i + per] for i in range(0, len(pics), per)]
        page = Image.new("RGB", (max(sum(im.width for im in r) for r in rows), h * len(rows)))
        for y, r in enumerate(rows):
            x = 0
            for im in r:
                page.paste(im, (x, y * h))
                x += im.width
        page.save(out / "sheet.jpg", quality=88)
    seen = set()
    for line in text.splitlines():
        if (line.startswith(("LOOK", "REFUSED")) or "error" in line.lower() or line.startswith("   at")) and line not in seen:
            seen.add(line)
            print(" ", line[:300])


if __name__ == "__main__":
    main()
