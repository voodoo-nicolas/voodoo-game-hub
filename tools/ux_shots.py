"""Pictures of a game's Landing, Options (closed and every section), Start screen and pause menu, for the UX sweep
(options-go-audit-jan-2027): python tools/ux_shots.py <id> [--shapes phone,side,pc] [--out dir] [--scale 1.4] [--steps "a;b"]
Runs on the hidden desktop, silent, on a throwaway user:// folder. Pictures go to ../../ux-shots/<id>/<shape>/ (delete the folder when done)."""
import argparse, json, os, subprocess, sys, tempfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import hub

SHAPES = {"phone": "405x720", "side": "1280x720", "pc": "1540x720"}
STEPS = ["skip_film", "close_info", "wait:60", "shot:landing", "options", "boxes:options", "shot:options",
         "options:display", "boxes:display", "shot:opt_display", "options:text", "shot:opt_text", "options:audio", "boxes:audio", "shot:opt_audio",
         "options:controls", "boxes:controls", "shot:opt_controls", "options:social", "boxes:social", "shot:opt_social",
         "options:game", "boxes:game", "shot:opt_game", "back",
         "kit:setup_solo", "shot:setup", "back", "wait:5"]

def main() -> int:
    a = argparse.ArgumentParser()
    a.add_argument("id"); a.add_argument("--shapes", default="phone"); a.add_argument("--out", default="")
    a.add_argument("--scale", type=float, default=0); a.add_argument("--steps", default=""); a.add_argument("--es", action="store_true")
    a = a.parse_args()
    if os.name == "nt" and os.environ.get("HUB_HIDDEN") != "1":
        r = hub.hidden_desktop_run()
        return 1 if r is None else r
    scene = hub.load_manifest()["games"][a.id]["scene"]
    out = Path(a.out) if a.out else hub.ROOT.parent.parent / "ux-shots" / a.id
    out.mkdir(parents=True, exist_ok=True)
    steps = a.steps.split(";") if a.steps else STEPS
    bad = 0
    hub.ensure_cache()
    for sh in a.shapes.split(","):
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
            ud = Path(tmp) / "Godot" / "app_userdata" / "Voodoo"
            ud.mkdir(parents=True)
            st = {}
            if a.scale:
                st["text_size"] = 2
            if st:
                (ud / "settings.json").write_text(json.dumps(st))
            if a.es:
                (ud / "language.json").write_text(json.dumps({"language": "es"}))
            with hub.GodotLock():
                p = subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--resolution", SHAPES[sh], "--position", "40,40",
                                    "--rendering-method", "forward_plus", "--script", "res://tools/shot.gd", "--", scene, str(out / sh), *steps],
                                   capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900, env={**os.environ, "APPDATA": tmp})
        txt = p.stdout + p.stderr
        for ln in txt.splitlines():
            if any(k in ln for k in ("STEP FAILED", "BOXES", "SKIP", "SCRIPT ERROR", "ERROR:", "  at:", "Parse", "DONE", "GDScript")):
                print(f"[{sh}] {ln.strip()[:220]}")
        bad += "DONE" not in txt or "STEP FAILED" in txt or "SCRIPT ERROR" in txt
    return bad

if __name__ == "__main__":
    sys.exit(main())
