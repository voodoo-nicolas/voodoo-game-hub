"""Pictures + check of the Landing kit's card titles (Options, How to Play, Leaderboard): no word broken.

    python tools/card_titles.py <out_dir> <WxH> <game id>...

Runs tools/shot_card_titles.gd at one window size on a throwaway user:// folder; exit 1 when a word breaks.
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hub  # noqa: E402


def main() -> int:
    out, size, ids = Path(sys.argv[1]).resolve() / sys.argv[2], sys.argv[2], sys.argv[3:]
    games = hub.load_manifest()["games"]
    hub.ensure_cache()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        ud = Path(tmp) / "Godot" / "app_userdata" / "Voodoo"
        ud.mkdir(parents=True)
        (ud / "settings.json").write_text(json.dumps({"text_size": 0}), encoding="utf-8")
        with hub.GodotLock():
            proc = subprocess.run([hub.godot(), "--path", str(hub.ROOT), "--audio-driver", "Dummy", "--resolution", size,
                                   "--position", "0,30", "--script", "res://tools/shot_card_titles.gd", "--", str(out),
                                   *[games[g]["scene"] for g in ids]],
                                  capture_output=True, text=True, encoding="utf-8", errors="replace",
                                  timeout=600, env={**os.environ, "APPDATA": tmp})
    for line in (proc.stdout + proc.stderr).splitlines():
        if line.startswith(("TITLE", "CARD")) or hub.ERROR_RE.search(line):
            print(line)
    return proc.returncode


if __name__ == "__main__":
    sys.exit(main())
