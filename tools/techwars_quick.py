"""TechWars: runs parts of a logic test at the same time, in a tiny throwaway project (only this game's scripts and
save_util.gd), so it never waits for the shared import cache and never touches the owner's saves.
    python tools/techwars_quick.py map parts save money bot:0:4 bot:5:9 ...      (2 at a time: the owner's PC has 2 cores)
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

root = Path(tempfile.mkdtemp(prefix="tw_quick_"))
for f in ["scripts/common/save_util.gd", "tools/test_techwars.gd"] + [f"scripts/games/techwars/techwars_{n}.gd" for n in ("data", "map", "engine", "progress", "battle")]:
    (root / f).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(hub.ROOT / f, root / f)
(root / "project.godot").write_text('config_version=5\n[application]\nconfig/name="tw_quick"\n', encoding="utf-8")
env = dict(os.environ, APPDATA=str(root / "appdata"))
(root / "appdata").mkdir()


def one(part: str) -> tuple[int, str]:
    try:
        r = subprocess.run([hub.godot(), "--headless", "--path", str(root), "--script", "res://tools/test_techwars.gd", "--", part],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=110, env=env)
        return r.returncode, "\n".join(l for l in (r.stdout + r.stderr).splitlines() if l.strip() and not l.startswith("Godot Engine"))
    except subprocess.TimeoutExpired as e:
        return 1, f"TIMEOUT {part}\n" + str((e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else e.stdout or "")[-1500:]


with ThreadPoolExecutor(2) as pool:
    res = list(pool.map(one, sys.argv[1:]))
for part, (code, text) in zip(sys.argv[1:], res):
    print(f"== {part}: {'ok' if code == 0 else 'WRONG'}")
    print("\n".join(text.splitlines()[:40]))
sys.exit(max(c for c, _ in res))
