"""TechWars: runs parts of a logic test at the same time, in a tiny throwaway project (only this game's scripts and
save_util.gd), so it never waits for the shared import cache and never touches the owner's saves.
    python tools/techwars_quick.py map parts save money bot:0:4 bot:5:9 ...      (2 at a time: the owner's PC has 2 cores)
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

root = Path(tempfile.mkdtemp(prefix="tw_quick_"))
for f in ["scripts/common/save_util.gd", "tools/test_techwars.gd"] + [f"scripts/games/techwars/techwars_{n}.gd" for n in ("data", "map", "engine", "progress", "battle", "story")]:
    (root / f).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(hub.ROOT / f, root / f)
(root / "project.godot").write_text('config_version=5\n[application]\nconfig/name="tw_quick"\n', encoding="utf-8")
env = dict(os.environ, APPDATA=str(root / "appdata"))
(root / "appdata").mkdir()


def one(part: str) -> tuple[int, str]:
    try:
        r = subprocess.run([hub.godot(), "--headless", "--path", str(root), "--script", "res://tools/test_techwars.gd", "--", part],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=400, env=env)
        bad = r.returncode or int("SCRIPT ERROR" in r.stdout + r.stderr)       # a script that does not compile tests nothing
        return bad, "\n".join(l for l in (r.stdout + r.stderr).splitlines() if l.strip() and not l.startswith("Godot Engine"))
    except subprocess.TimeoutExpired as e:
        return 1, f"TIMEOUT {part}\n" + str((e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else e.stdout or "")[-1500:]


# a script that does not compile: say so at once instead of once a part
for f in sorted((root / "scripts/games/techwars").glob("*.gd"), key=lambda q: "engine" not in q.name) + [root / "tools/test_techwars.gd"]:
    if f.name in ("techwars_engine.gd", "techwars_battle.gd", "test_techwars.gd"):       # these load all the others
        r = subprocess.run([hub.godot(), "--headless", "--path", str(root), "--check-only", "--script", f"res://{f.relative_to(root).as_posix()}"],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60, env=env)
        if "SCRIPT ERROR" in r.stdout + r.stderr:
            print("\n".join(l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l or "   at: " in l))
            sys.exit(1)

worst = 0
with ThreadPoolExecutor(2) as pool:                    # each part is told as soon as it is done
    jobs = {pool.submit(one, part): part for part in sys.argv[1:]}
    for job in as_completed(jobs):
        code, text = job.result()
        worst = max(worst, code)
        print(f"== {jobs[job]}: {'ok' if code == 0 else 'WRONG'}")
        print("\n".join(text.splitlines()[-14:]), flush=True)
sys.exit(worst)
