"""Runs a Godot script of The Hunt with no window, on an empty user folder (the owner's saves and account are never touched).
    python tools/hunt_run.py <res://tools/x.gd> [--timeout 300] [args...]
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

a = sys.argv[1:]
t = 300
if "--timeout" in a:
    i = a.index("--timeout")
    t = int(a[i + 1])
    del a[i:i + 2]
os.environ["APPDATA"] = tempfile.mkdtemp(prefix="hunt_appdata_")
hub.ensure_cache()
with hub.GodotLock():
    try:
        r = subprocess.run([hub.godot(), "--headless", "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--script", a[0], "--"] + a[1:],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=t)
        out, code = r.stdout + r.stderr, r.returncode
    except subprocess.TimeoutExpired as e:
        out, code = str(e.stdout or "")[-4000:] + "\nTIMEOUT", 1
skip = ("Godot Engine", "OpenGL", "Vulkan")
print("\n".join(l for l in out.splitlines() if l.strip() and not l.startswith(skip)))
sys.exit(code)
