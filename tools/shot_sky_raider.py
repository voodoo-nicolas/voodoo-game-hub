"""Sky Strike pictures of play: python tools/shot_sky_raider.py <out_dir> [classic] [skull] [reloaded]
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
hub.ensure_cache()
for mode in sys.argv[2:] or ["classic", "skull", "reloaded"]:
    with tempfile.TemporaryDirectory() as tmp, hub.GodotLock():
        (Path(tmp) / "Godot/app_userdata/Voodoo").mkdir(parents=True)
        p = subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--rendering-method", "forward_plus",
                            "--resolution", "540x1170", "--position", "40,40", "--script", "res://tools/shot_sky_raider.gd",
                            "--", str(out), mode], capture_output=True, text=True, encoding="utf-8", errors="replace",
                           timeout=200, env={**os.environ, "APPDATA": tmp})
        print("\n".join(l for l in (p.stdout + p.stderr).splitlines() if "ms/frame" in l or "ERROR" in l or "rror:" in l or " at:" in l))
