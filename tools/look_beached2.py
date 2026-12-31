"""Runs tools/look_beached2.gd (pictures of Beached's island, id beached2) on a hidden desktop, without sound, on a
throwaway user:// folder.
    python tools/look_beached2.py <name> [views: camp,back,west,east,jungle,shore,sea,top,built,dusk,night,storm,her,island,bench]
    [--q2 = the lightest picture] [--mobile | --web] [--cold = empty shader cache first] [--d3d = Direct3D 12 in place of Vulkan] [--limit=70 = stop a frozen run after so many seconds] [--build = how long the scenery takes to make]
Pictures and one sheet go to D:/code/worktrees/_look_beached2/<name>/."""
import os
import shutil
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_look_beached2")


def sheet(out: Path, views: list[str]) -> None:
    from PIL import Image
    ims = [Image.open(out / f"{v}.jpg").resize((960, 540)) for v in views if (out / f"{v}.jpg").exists()]
    if not ims:
        return
    rows = (len(ims) + 1) // 2
    page = Image.new("RGB", (1920 if len(ims) > 1 else 960, 540 * rows))
    for i, im in enumerate(ims):
        page.paste(im, (960 * (i % 2), 540 * (i // 2)))
    page.save(out / "sheet.jpg", quality=88)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    name, views = args[0], args[1] if len(args) > 1 else "camp,west,shore,jungle"
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    app = OUT / "appdata"
    user = app / "Godot" / "app_userdata" / "Voodoo"
    user.mkdir(parents=True, exist_ok=True)
    if "--cold" in sys.argv:
        for d in ("shader_cache", "vulkan"):
            shutil.rmtree(user / d, ignore_errors=True)
    os.environ["APPDATA"] = str(app)
    hub.ensure_cache()
    exe = hub.godot().replace("_console.exe", ".exe")
    log = out / "run.log"
    log.unlink(missing_ok=True)
    method = "mobile" if "--mobile" in sys.argv else "gl_compatibility" if "--web" in sys.argv else "forward_plus"
    q = 2 if "--q2" in sys.argv else 0
    limit = next((int(a[8:]) for a in sys.argv if a.startswith("--limit=")), 200)      # seconds before a frozen run is stopped
    cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution 1280x720 --rendering-method {method} --audio-driver Dummy {"--rendering-driver d3d12 " if "--d3d" in sys.argv else ""}'
           f'--log-file "{log}" --script res://tools/look_beached2.gd -- "{out}" {views} {q}')
    if "--build" in sys.argv:      # how long the scenery takes to make, part by part (no window)
        cmd = f'"{exe}" --headless --path "{hub.ROOT}" --log-file "{log}" --script res://tools/bench_beached2_build.gd'
    t = time.time()
    with hub.GodotLock():
        waited = time.time() - t
        code = hub.hidden_desktop_run(cmd, "hub_look_beached2", limit, inherit=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    print(f"{time.time() - t - waited:.0f} s (waited {waited:.0f} s), " + ("TIMED OUT" if code is None else f"exit {code}"))
    sheet(out, [v for v in views.split(",") if not v.startswith("bench")])
    seen = set()
    for line in text.splitlines():
        if (line.startswith(("LOOK", "REFUSED")) or "ERROR" in line or "error" in line) and line not in seen:
            seen.add(line)
            print(" ", line[:300])


if __name__ == "__main__":
    main()
