"""Evolution pictures: python tools/shot_evolution.py <out_dir> [classic|voodoo] [script] [body plan]
Every species side by side (zoo_*.png) and the game at five depths (play_*.png), from tools/shot_evolution_zoo.gd
(or another res:// script given third, e.g. res://tools/shot_evolution.gd).
Hidden desktop, no sound, throwaway save folder (never the owner's signed-in one)."""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

if os.environ.get("HUB_HIDDEN") != "1" and os.name == "nt":
    code = hub.hidden_desktop_run(timeout=1500)   # long: it may wait for another session's Godot first
    sys.exit("timed out" if code is None else code)
out = Path(sys.argv[1]).resolve()
out.mkdir(parents=True, exist_ok=True)
skin = sys.argv[2] if len(sys.argv) > 2 else "classic"
script = sys.argv[3] if len(sys.argv) > 3 else "res://tools/shot_evolution_zoo.gd"
hub.ensure_cache()
log = out / "godot.log"      # kept on disk, so a run that hangs still shows how far it got
with tempfile.TemporaryDirectory() as tmp, hub.GodotLock():
    (Path(tmp) / "Godot/app_userdata/Voodoo").mkdir(parents=True)
    with open(log, "w", encoding="utf-8", errors="replace") as fh:
        try:
            subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--rendering-method", "forward_plus",
                            "--resolution", "1600x720", "--position", "40,40", "--script", script, "--", str(out), skin, *sys.argv[4:5]],
                           stdout=fh, stderr=subprocess.STDOUT, timeout=int(os.environ.get("SHOT_TIMEOUT", "400")),
                           env={**os.environ, "APPDATA": tmp})
        except subprocess.TimeoutExpired:
            print("TIMED OUT (see the end of the log below)")
lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
print("\n".join(l for l in lines if l.startswith(("SHOT", "FRAME", "STEP", "  populated")) or "ERROR" in l or "rror:" in l or " at:" in l))
print("--- last lines ---")
print("\n".join(lines[-6:]))
