"""Pictures of Turned's places (id turned2, tools/turned2_bench.gd) on a hidden desktop, silent, on a throwaway user folder.
    python tools/look_turned2.py <name> [--level 0-3] <what> [<what> ...]      what: area:<place>[:<shot numbers, comma separated>[:day or :night]] people ...
Pictures: D:/code/worktrees/_turned2/look/<name>/, and sheet1.jpg, sheet2.jpg ... with six on each."""
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_turned2/look")


def main() -> None:
    argv = sys.argv[1:]
    level = "2"
    if "--level" in argv:
        i = argv.index("--level")
        level = argv[i + 1]
        del argv[i:i + 2]
    out = OUT / argv[0]
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("*.jpg"):
        f.unlink()
    os.environ["APPDATA"] = str(OUT.parent / "appdata")
    Path(os.environ["APPDATA"], "Godot", "app_userdata", "Voodoo").mkdir(parents=True, exist_ok=True)
    log = out / "run.log"
    log.unlink(missing_ok=True)
    exe = hub.godot().replace("_console.exe", ".exe")
    cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution 1280x720 --rendering-method forward_plus --audio-driver Dummy '
           f'--log-file "{log}" --script res://tools/turned2_bench.gd -- "{out.as_posix()}" {level} ' + " ".join(argv[1:]))
    hub.ensure_cache()
    with hub.GodotLock():
        t = time.time()
        code = hub.hidden_desktop_run(cmd, "hub_look_t2", 170, inherit=False)
    print(f"{time.time() - t:.0f} s, exit {code}")
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        if any(w in line for w in ("SCRIPT ERROR", "Parse Error", "AREA ", "draws", "textures ")) or "res://scripts" in line and "turned2" in line:
            print(line[:220])
    from PIL import Image
    pics = [Image.open(p) for p in sorted(out.glob("*.jpg"), key=lambda p: p.stat().st_mtime)]
    for n in range(0, len(pics), 6):                          # sheets of six, two in a row
        part = pics[n:n + 6]
        w, h = 800, 450
        both = Image.new("RGB", (w * 2, h * ((len(part) + 1) // 2)))
        for i, im in enumerate(part):
            both.paste(im.resize((w, h), Image.LANCZOS), (w * (i % 2), h * (i // 2)))
        both.save(out / f"sheet{n // 6 + 1}.jpg", quality=84)
    print(len(pics), "pictures in", out)


main()
