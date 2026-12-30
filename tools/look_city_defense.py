"""Pictures and speed of City Defense RELOADED (tools/look_city_defense.gd) on a hidden desktop, without sound,
on a throwaway user:// folder. It runs in a small project of its own (the game's scripts and pictures only), so it
never waits for the shared import cache. Not for release checks: those run in the real project (tools/shot_city_defense.gd).
    python tools/look_city_defense.py <name> [missions 0,1,..5] [sizes phone,side,pc,low] [what prep,wave,boss,hurt,bench]
        [--mobile | --web] [--old=<folder in this checkout with an older city_defense_reloaded.gd and backdrop>]
Pictures and one sheet per size go to D:/code/worktrees/_look_cd/<name>/."""
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_look_cd")
MINI = OUT / "project"


def project(old: str) -> None:
    """The small project: the real settings without autoloads, the game's scripts, its pictures."""
    text = (hub.ROOT / "project.godot").read_text(encoding="utf-8")
    parts = re.split(r"(?m)^(?=\[)", text)
    keep = [p for p in parts if p.startswith(("[display]", "[rendering]", "[gui]", "[internationalization]"))]
    MINI.mkdir(parents=True, exist_ok=True)
    (MINI / "project.godot").write_text('config_version=5\n\n[application]\nconfig/name="Voodoo"\n'
        'config/features=PackedStringArray("4.7", "Mobile")\n\n' + "".join(keep), encoding="utf-8")
    for d in ["scripts/common", "scripts/games/city_defense", "games/city_defense/art"]:
        (MINI / d).mkdir(parents=True, exist_ok=True)
        for f in (hub.ROOT / d).rglob("*"):      # only what changed: an import note copied again = imported again
            to = MINI / f.relative_to(hub.ROOT)
            if f.is_dir() or f.suffix == ".uid" or (to.exists() and (f.suffix == ".import" or f.read_bytes() == to.read_bytes())):
                continue
            to.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(f, to)
    shutil.copy2(hub.ROOT / "tools/look_city_defense.gd", MINI / "look.gd")
    if old:
        shutil.copytree(hub.ROOT / old, MINI / old, dirs_exist_ok=True)


def sheet(out: Path, size: str, whats: list[str]) -> None:
    """Every picture of this size on one page, a row per moment."""
    from PIL import Image
    rows = [sorted(out.glob(f"{size}_m*_{'down' if w == 'hurt' else w}.jpg")) for w in whats if w != "bench"]
    rows = [[Image.open(p) for p in r] for r in rows if r]
    if not rows:
        return
    cols = 6 if size == "phone" else 2
    cells = [im for r in rows for im in r]
    w, h = cells[0].size
    k = 1800 / (cols * w)
    w, h = int(w * k), int(h * k)
    page = Image.new("RGB", (w * cols, h * -(-len(cells) // cols)))
    for i, im in enumerate(cells):
        page.paste(im.resize((w, h)), (i % cols * w, i // cols * h))
    page.save(out / f"sheet_{size}.jpg", quality=88)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    name = args[0]
    missions = args[1] if len(args) > 1 else "0,1,2,3,4,5"
    sizes = args[2] if len(args) > 2 else "phone"
    what = args[3] if len(args) > 3 else "wave,boss"
    old = next((a[6:] for a in sys.argv if a.startswith("--old=")), "")
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT / "appdata")
    (OUT / "appdata" / "Godot" / "app_userdata" / "Voodoo").mkdir(parents=True, exist_ok=True)
    project(old)
    exe = hub.godot().replace("_console.exe", ".exe")   # the console one only wraps this
    if not (MINI / ".godot/imported").exists() or "--import" in sys.argv:
        r = subprocess.run([exe, "--headless", "--path", str(MINI), "--import"], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=900)
        print("import", r.returncode, *[x[:200] for x in (r.stdout + r.stderr).splitlines() if "ERROR" in x][:12], sep="\n  ")
    log = out / "run.log"
    log.unlink(missing_ok=True)
    method = "mobile" if "--mobile" in sys.argv else "gl_compatibility" if "--web" in sys.argv else "forward_plus"
    cmd = (f'"{exe}" --path "{MINI}" --resolution 405x720 --rendering-method {method} --audio-driver Dummy '
           f'--log-file "{log}" --script res://look.gd -- "{out}" {missions} {sizes} {what} {old}')
    t = time.time()
    code = hub.hidden_desktop_run(cmd, "hub_look_cd", 110, inherit=False)
    text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
    print(f"{time.time() - t:.0f} s, " + ("TIMED OUT" if code is None else f"exit {code}"))
    for s in sizes.split(","):
        sheet(out, s, what.split(","))
    seen = set()
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if (line.startswith("LOOK") or "ERROR" in line or "error" in line) and line not in seen:
            seen.add(line)
            print(" ", line[:300] + ("  | " + lines[i + 1].strip()[:160] if "ERROR" in line and i + 1 < len(lines) else ""))


if __name__ == "__main__":
    main()
