"""Runs a Godot script as a STANDALONE app flavor (HUB_SOLO=<id>, test billing) in a window on a
hidden Windows desktop, silent, with a throwaway APPDATA: a brand-new player, and the owner's
saves and account are never touched. Under hub.py's lock.
    python tools/solo_run.py ink_ninja res://tools/shot_solo_ink_ninja.gd <out_dir> [args...] [--size 1920x1080] [--timeout 900]
    --renderer forward_plus for Beached (id beached2): the mobile renderer freezes it on the owner's Intel UHD 600.
"""
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub
import perf_game_open as P

argv = sys.argv[1:]
size, timeout, renderer = "1920x1080", 900, ""
for flag in ("--size", "--timeout", "--renderer"):
    if flag in argv:
        i = argv.index(flag)
        val = argv[i + 1]
        del argv[i:i + 2]
        if flag == "--size":
            size = val
        elif flag == "--renderer":
            renderer = f"--rendering-method {val} "
        else:
            timeout = int(val)
gid, script, out, extra = argv[0], argv[1], Path(argv[2]).resolve(), argv[3:]
out.mkdir(parents=True, exist_ok=True)
os.environ["APPDATA"] = tempfile.mkdtemp(prefix="solo_appdata_")
os.environ["HUB_SOLO"] = gid
os.environ["HUB_FAKE_BILLING"] = "1"
log = out / "godot.log"
log.unlink(missing_ok=True)
hub.ensure_cache()
exe = hub.godot().replace("_console.exe", ".exe")
cmd = (f'"{exe}" --path "{hub.ROOT}" --audio-driver Dummy --resolution {size} --position 0,0 {renderer}'
       f'--log-file "{log}" --script {script} -- "{out.as_posix()}" {" ".join(extra)}')
with hub.GodotLock():
    code = P.run_hidden(cmd, timeout)
print("exit", code)
text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
for line in text.splitlines():
    if line.startswith(("SHOT", "SOLO", "VIEW", "ERROR", "SCRIPT ERROR")) or "Parse Error" in line or "   at: " in line:
        print(line)
sys.exit(0 if code == 0 else 1)
