"""TechWars in a small project of its own (only this game's scripts), in a silent window on a hidden desktop: pictures of
the 3D world without waiting for the hub's shared import cache.
    python tools/techwars_lab.py <out folder> <steps, comma> [--size 1280x720] [--timeout 100] [--old <commit>]
Steps: see tools/shot_techwars_world.gd.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

argv = sys.argv[1:]
old = ""                         # --old <commit>: the game as it was then, in a second project (to compare looks and speed)
if "--old" in argv:
    i = argv.index("--old")
    old = argv[i + 1]
    del argv[i:i + 2]
LAB = Path("D:/code/worktrees/techwars-lab" + ("-old" if old else ""))
size, timeout = "1280x720", 100
for flag in ("--size", "--timeout"):
    if flag in argv:
        i = argv.index(flag)
        if flag == "--size":
            size = argv[i + 1]
        else:
            timeout = int(argv[i + 1])
        del argv[i:i + 2]
out = Path(argv[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
LAB.mkdir(exist_ok=True)
for f in ["scripts/common/save_util.gd", "tools/shot_techwars_world.gd"] + [p.relative_to(hub.ROOT).as_posix() for p in (hub.ROOT / "scripts/games/techwars").glob("techwars_*.gd")]:
    (LAB / f).parent.mkdir(parents=True, exist_ok=True)
    if old and f.startswith("scripts/"):
        was = subprocess.run(["git", "show", f"{old}:{f}"], cwd=hub.ROOT, capture_output=True)
        if was.returncode == 0:
            (LAB / f).write_bytes(was.stdout)
        continue
    shutil.copy(hub.ROOT / f, LAB / f)
(LAB / "project.godot").write_text('config_version=5\n[application]\nconfig/name="tw_lab"\nboot_splash/show_image=false\n[rendering]\nrendering_device/driver.windows="d3d12"\n' if "--d3d" in argv else
                                   'config_version=5\n[application]\nconfig/name="tw_lab"\nboot_splash/show_image=false\n', encoding="utf-8")
(LAB / "appdata").mkdir(exist_ok=True)
os.environ["APPDATA"] = str(LAB / "appdata")
log = out / "godot.log"
log.unlink(missing_ok=True)
exe = hub.godot().replace("_console.exe", ".exe")
code = hub.hidden_desktop_run(f'"{exe}" --path "{LAB}" --audio-driver Dummy --resolution {size} --position 0,0 --rendering-method forward_plus '
                              f'--log-file "{log}" --script res://tools/shot_techwars_world.gd -- "{out.as_posix()}" {" ".join(argv[1:])}', "tw_lab" + ("_old" if old else ""), timeout, inherit=False)
print("exit", code)
text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else "no log"
seen = set()
for line in text.splitlines():
    if (line.startswith(("SHOT", "TIME", "ERROR", "SCRIPT ERROR", "SHADER")) or "Parse Error" in line or "   at: " in line or "error" in line.lower()) and line not in seen:
        seen.add(line)
        print(line)
sys.exit(0 if code == 0 else 1)
