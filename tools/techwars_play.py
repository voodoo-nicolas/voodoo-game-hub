"""The real TechWars scene (menus, fight, result) in a small project of its own: only this game and the shared scripts, in a
silent window on a hidden desktop with an empty player folder. No waiting for the hub's shared lock.
    python tools/techwars_play.py <out folder> step step ... [--size 1280x720] [--timeout 100] [--lab a] [--renderer mobile]
Steps: those of tools/shot.gd, plus the game's own review_... methods ("call:review_play,0" "until:review_ready").
--lab: a second folder, so that two can run side by side.
--test res://tools/x.gd: no window, that script instead (tools/test_techwars_online.gd), in the same small project.
Every script of the game is loaded once first: a slip in one of them shows after seconds, not after the time limit.
"""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

argv = sys.argv[1:]
opt = {"--size": "1280x720", "--timeout": "100", "--lab": "a", "--renderer": "forward_plus", "--test": ""}
for flag in opt:
    if flag in argv:
        i = argv.index(flag)
        opt[flag] = argv[i + 1]
        del argv[i:i + 2]
LAB = Path(f"D:/code/worktrees/techwars-play-{opt['--lab']}")
out = Path(argv[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
fresh = not (LAB / ".godot").exists()
changed = False
files = ["tools/shot.gd", "tools/test_online_table.gd", "tools/test_techwars_online.gd", "scripts/hub/categories.gd", "manifest.json", "version.json"]
for d in ("scripts/common", "scripts/games/techwars", "scenes/games/techwars", "games/techwars"):
    files += [p.relative_to(hub.ROOT).as_posix() for p in (hub.ROOT / d).rglob("*") if p.is_file() and p.suffix not in (".uid", ".import")]
for f in files:
    a, b = hub.ROOT / f, LAB / f
    if a.exists() and (not b.exists() or a.read_bytes() != b.read_bytes()):
        b.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(a, b)
        changed = changed or a.suffix not in (".gd", ".json", ".tscn")
text = (hub.ROOT / "project.godot").read_text(encoding="utf-8")
text = re.sub(r'(?m)^(run/main_scene|config/icon.*|boot_splash/image|theme/.*|locale/translations)=.*$', "", text)
text = re.sub(r'(?s)\[editor_plugins\].*?(?=\n\[)', "", text)
(LAB / "project.godot").write_text(text, encoding="utf-8")
(LAB / "appdata").mkdir(exist_ok=True)
shutil.rmtree(LAB / "appdata" / "Godot" / "app_userdata", ignore_errors=True)      # a new player each time
os.environ["APPDATA"] = str(LAB / "appdata")
exe = hub.godot().replace("_console.exe", ".exe")
log = out / f"godot_{opt['--lab']}.log"
if fresh or changed:
    code = hub.hidden_desktop_run(f'"{exe}" --headless --path "{LAB}" --log-file "{log}" --import', "tw_play_" + opt["--lab"], 110, inherit=False)
    print("import", code)
(LAB / "tools" / "parse.gd").write_text("""extends SceneTree
func _initialize() -> void:
	for f in DirAccess.get_files_at("res://scripts/games/techwars"):
		if f.ends_with(".gd") and not (load("res://scripts/games/techwars/" + f) as GDScript).can_instantiate():
			print("BAD ", f)
	quit()
""", encoding="utf-8")
r = subprocess.run([hub.godot(), "--headless", "--path", str(LAB), "--script", "res://tools/parse.gd"], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
wrong = [l for l in (r.stdout + r.stderr).splitlines() if "Parse Error" in l or "Compile Error" in l or l.startswith("BAD") or "at: GDScript::reload" in l]
if wrong:
    print("\n".join(dict.fromkeys(wrong)))
    sys.exit(1)
if opt["--test"]:
    try:
        r = subprocess.run([hub.godot(), "--headless", "--path", str(LAB), "--audio-driver", "Dummy", "--script", opt["--test"], "--"] + argv[1:], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=int(opt["--timeout"]))
        text, code = r.stdout + r.stderr, r.returncode
    except subprocess.TimeoutExpired as e:
        text, code = (e.stdout or b"").decode("utf-8", "replace") + "\nTIMEOUT", 1
    print("\n".join(l for l in dict.fromkeys(text.splitlines()) if l.strip() and "SoundLib" not in l and "nreferenced static" not in l)[-6000:])
    sys.exit(code)
log.unlink(missing_ok=True)
steps = " ".join(f'"{s}"' if '"' not in s else s.replace('"', '\\"') for s in argv[1:])
code = hub.hidden_desktop_run(f'"{exe}" --path "{LAB}" --audio-driver Dummy --resolution {opt["--size"]} --position 0,0 --rendering-method {opt["--renderer"]} '
                              f'--log-file "{log}" --script res://tools/shot.gd -- res://scenes/games/techwars/techwars.tscn "{out.as_posix()}" {steps}', "tw_play_" + opt["--lab"], int(opt["--timeout"]), inherit=False)
print("exit", code)
seen = set()
for line in (log.read_text(encoding="utf-8", errors="replace") if log.exists() else "no log").splitlines():
    if (line.startswith(("SHOT", "TIME", "ERROR", "SCRIPT ERROR", "SHADER", "STEP", "BOX", "  BOX", "PRESS", "  BUTTON", "SCALE", "DONE", "WARNING")) or "Parse Error" in line or "   at: " in line) and line not in seen:
        seen.add(line)
        print(line)
sys.exit(0 if code == 0 else 1)
