"""Sheet of PLAY looks, hidden and silent: python tools/shot_play_looks.py out.png fan:3a8cff heart:ff3b6b ... (8 at most)"""
import os, subprocess, sys, tempfile
import hub
if os.name == "nt" and os.environ.get("HUB_HIDDEN") != "1":
    hub.hidden_desktop_run()
else:
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        p = subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--resolution", "1000x%d" % (16 + 132 * (len(sys.argv) - 2)),
                            "--rendering-method", "forward_plus", "--script", "res://tools/shot_play_looks.gd", "--", os.path.abspath(sys.argv[1]), *sys.argv[2:]],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=100, env={**os.environ, "APPDATA": tmp})
        print("\n".join(l for l in (p.stdout + p.stderr).splitlines() if "ERROR" in l or "at:" in l)[:1500])
