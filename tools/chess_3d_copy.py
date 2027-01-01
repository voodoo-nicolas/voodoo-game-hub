"""A small copy of Chess 3D that Godot runs at once: no import, no shared lock (the figures are baked scenes).
    python tools/chess_3d_copy.py [<folder>]        default D:/code/worktrees/_chess3d/proj
Then, for the tests that need no hub around them (rules, match, world):
    godot --headless --audio-driver Dummy --path <folder> --script res://tools/test_chess_3d.gd -- rules
Sounds, pictures that need importing and the hub's autoloads are not in the copy: the `game` test runs in the real project."""
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PARTS = ["scripts/games/chess_3d", "scripts/common", "games/chess_3d", "scenes/games/chess_3d"]
TOOLS = ["test_chess_3d.gd", "look_chess_3d.gd"]
SKIP = shutil.ignore_patterns("review", "*.import", "*.uid", "*.png", "*.jpg", "*.webp", "*.ogg", "*.md")


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/code/worktrees/_chess3d/proj")
    for part in PARTS:
        dst = out / part
        if dst.exists():
            shutil.rmtree(dst)
        shutil.copytree(ROOT / part, dst, ignore=SKIP)
    (out / "tools").mkdir(parents=True, exist_ok=True)
    for t in TOOLS:
        shutil.copy2(ROOT / "tools" / t, out / "tools" / t)
    (out / "project.godot").write_text('config_version=5\n\n[application]\nconfig/name="chess-3d-copy"\n', encoding="utf-8")
    print(f"copied to {out}")


if __name__ == "__main__":
    main()
