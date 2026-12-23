"""Runs tools/perf_game_open.gd for each game on a hidden Windows desktop: nothing appears on the
owner's screen, and an own APPDATA folder keeps his saves untouched.
    python tools/perf_game_open.py air_hockey tictactoe [--runs 3] [--size 405x720] [-- tap_skip]
"""
import argparse
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_perf_game_open")


def run_hidden(cmd: str, timeout: int = 60) -> int | None:
    """Its exit code; None when we ended it (its own process only) after `timeout` seconds.
    2026-12-23: the Windows code lives in hub.py (hidden_desktop_run), shared with `boxes` and `contact-sheet`."""
    return hub.hidden_desktop_run(cmd, "hub_perf", timeout, inherit=False)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("ids", nargs="+")
    p.add_argument("--runs", type=int, default=3)
    p.add_argument("--size", default="405x720")
    p.add_argument("--script", default="res://tools/perf_game_open.gd")
    argv = sys.argv[1:]
    extra = argv[argv.index("--") + 1:] if "--" in argv else []
    a = p.parse_args(argv[:argv.index("--")] if "--" in argv else argv)
    OUT.mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT / "appdata")
    (OUT / "appdata").mkdir(exist_ok=True)
    hub.ensure_cache()
    exe = hub.godot().replace("_console.exe", ".exe")   # the console one only wraps this: ending it would leave the game running
    for n in range(a.runs):
        for gid in a.ids:
            log = OUT / f"{gid}.log"
            log.unlink(missing_ok=True)
            cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution {a.size} --rendering-method forward_plus '
                   f'--log-file "{log}" --script {a.script} -- {gid} {" ".join(extra)}')
            t = time.time()
            with hub.GodotLock():
                code = run_hidden(cmd, 100)
            text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
            lines = [l for l in text.splitlines() if l.startswith(("PERF", "TEST")) or "SCRIPT ERROR" in l or l.startswith("ERROR")]
            if not lines:
                (OUT / f"{gid}.{int(t)}.bad.log").write_text(text, encoding="utf-8")   # kept: died or hung
            print(f"run {n + 1} ({time.time() - t:.0f} s{', TIMED OUT' if code is None else f', exit {code:#x}' if code else ''}):", *(lines[:20] or ["no output"]), sep="\n  ", flush=True)


if __name__ == "__main__":
    main()
