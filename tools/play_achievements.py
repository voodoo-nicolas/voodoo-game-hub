"""Google Play Games achievements of a standalone app (owner 2026-12-25).
    python tools/play_achievements.py plugin                 compile the Android plugin (addons/viral_play_games/bin)
    python tools/play_achievements.py zip ink_ninja          the ZIP for Play Console's "Import achievements"
    python tools/play_achievements.py ids ink_ninja <file>   Play Console's "Get resources" XML -> solo/<id>/play_games.json
The list (names, texts, points, icon art) is docs/standalone/<id>/play_games/achievements.json: one entry per badge
the game really has (tools/test_play_games.gd compares them). Import format:
developer.android.com/games/pgs/integrate-achievements (no header rows, no commas in names or texts).
"""
import csv
import io
import json
import math
import os
import random
import re
import subprocess
import sys
import zipfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parent.parent
RING = {"plain": (30, 28, 26), "bronze": (150, 92, 48), "silver": (128, 132, 138), "gold": (196, 148, 40), "red": (178, 30, 28)}


def folder(gid: str) -> Path:
    return ROOT / "docs" / "standalone" / gid / "play_games"


def load(gid: str) -> list[dict]:
    rows = json.loads((folder(gid) / "achievements.json").read_text(encoding="utf-8"))
    names, total = set(), 0
    for r in rows:
        for key in ("name", "desc", "name_es", "desc_es"):
            if "," in r[key] or not r[key] or len(r[key]) > (100 if key.startswith("name") else 500):
                raise SystemExit(f"{r['badge']}: {key} is empty, too long or has a comma")
        if r["points"] % 5 or not 5 <= r["points"] <= 200:
            raise SystemExit(f"{r['badge']}: points {r['points']}")
        names.add(r["name"])
        total += r["points"]
    if len(names) != len(rows) or len({r["name_es"] for r in rows}) != len(rows):
        raise SystemExit("two achievements have the same name")
    if total > 2000:
        raise SystemExit(f"{total} points (Google's most is 2000)")
    return rows


def icon(gid: str, r: dict, n: int) -> bytes:
    """Paper, a brushed ink ring in the tier's colour, one of the game's own pictures inside."""
    ready = folder(gid) / "icons" / f"{r['art']}_{r['ring']}.png"
    if ready.is_file():   # drawn by the game's own tool (IQ Test: tools/iq_ach_icons.gd)
        return ready.read_bytes()
    from PIL import Image, ImageDraw, ImageFilter
    rnd = random.Random(n)
    size = 1024
    im = Image.new("RGB", (size, size), (238, 229, 210))
    wash = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(wash)
    for _ in range(26):
        x, y, q = rnd.randint(0, size), rnd.randint(0, size), rnd.randint(60, 260)
        d.ellipse((x - q, y - q, x + q, y + q), fill=rnd.randint(8, 30))
    im.paste((150, 138, 118), (0, 0), wash.filter(ImageFilter.GaussianBlur(70)))
    ring = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(ring)
    start = rnd.uniform(0, 360)
    for h in range(46):   # the bristles of one brush stroke, thinner towards its end
        rad = 408 + h * 1.6 + rnd.uniform(-2, 2)
        end = 342 - abs(h - 23) * rnd.uniform(0.2, 2.2)
        for a in range(0, int(end * 2)):
            t = a / (end * 2)
            if rnd.random() < t * 0.30:
                continue
            ang = math.radians(start + a / 2)
            x, y, q = 512 + math.cos(ang) * rad, 512 + math.sin(ang) * rad, 4.6 - 2.4 * t
            d.ellipse((x - q, y - q, x + q, y + q), fill=235)
    im.paste(RING[r["ring"]], (0, 0), ring)
    art = Image.open(ROOT / "games" / gid / "art" / r["art"]).convert("RGBA")
    art = art.crop(art.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox())
    k = min(600 / art.width, 640 / art.height)
    art = art.resize((int(art.width * k), int(art.height * k)), Image.LANCZOS)
    im.paste(art, ((size - art.width) // 2, (size - art.height) // 2), art)
    out = io.BytesIO()
    im.resize((512, 512), Image.LANCZOS).save(out, "PNG", optimize=True)
    return out.getvalue()


def table(rows: list[list]) -> bytes:
    s = io.StringIO()
    csv.writer(s, lineterminator="\n").writerows(rows)
    return s.getvalue().encode("utf-8")


def cmd_zip(gid: str) -> None:
    rows = load(gid)
    out = folder(gid) / f"{gid}_achievements.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("AchievementsMetadata.csv", table([[r["name"], r["desc"], "False", "",
                   "Hidden" if r.get("hidden") else "Revealed", r["points"], i + 1] for i, r in enumerate(rows)]))
        z.writestr("AchievementsLocalizations.csv", table([[r["name"], r["name_es"], r["desc_es"], "es-419"] for r in rows]))
        z.writestr("AchievementsIconsMappings.csv", table([[r["name"], f"icon_{i + 1:02d}.png"] for i, r in enumerate(rows)]))
        with ProcessPoolExecutor(max_workers=4) as pool:   # one core each: about 2 minutes one by one
            icons = list(pool.map(icon, [gid] * len(rows), rows, range(len(rows))))
        for i, r in enumerate(rows):
            data = icons[i]
            if len(data) >= 1_000_000:
                raise SystemExit(f"icon of {r['name']}: {len(data)} bytes (under 1 MB)")
            z.writestr(f"icon_{i + 1:02d}.png", data)
    print(f"{out.relative_to(ROOT)}: {len(rows)} achievements, {sum(r['points'] for r in rows)} points, {out.stat().st_size:,} bytes")


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def cmd_ids(gid: str, xml: str) -> None:
    found = {e.get("name"): (e.text or "").strip() for e in ElementTree.parse(xml).getroot().iter("string")}
    project = found.get("app_id") or found.get("game_services_project_id") or ""
    if not project.isdigit():
        raise SystemExit("no project id (app_id) in the file")
    by_slug = {slug(k.removeprefix("achievement_")): v for k, v in found.items() if k.startswith("achievement_")}
    ids, missing = {}, []
    for r in load(gid):
        v = by_slug.get(slug(r["name"]))
        if v:
            ids[r["badge"]] = v
        else:
            missing.append(r["name"])
    if missing or len(set(ids.values())) != len(ids):
        raise SystemExit(f"not matched: {missing}; in the file: {sorted(by_slug)}")
    out = ROOT / "solo" / gid / "play_games.json"
    out.write_text(json.dumps({"project_id": project, "achievements": ids}, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{out.relative_to(ROOT)}: project {project}, {len(ids)} achievements")


def cmd_plugin() -> None:
    src = ROOT / "tools" / "play_games_plugin"
    tpl = ROOT / "android" / "build"
    env = {**os.environ}
    env.setdefault("JAVA_HOME", str(next((Path.home() / "Android").glob("jdk-17*"))))
    env.setdefault("ANDROID_HOME", str(Path.home() / "Android" / "sdk"))
    lib = (tpl / "libs" / "release" / "godot-lib.template_release.aar").as_posix()
    subprocess.run([str(tpl / "gradlew.bat"), "-p", str(src), "assembleRelease", f"-PgodotLib={lib}"], cwd=tpl, env=env, check=True)
    aar = next((src / "build" / "outputs" / "aar").glob("*-release.aar"))
    out = ROOT / "addons" / "viral_play_games" / "bin" / "viral_play_games.aar"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(aar.read_bytes())
    print(f"{out.relative_to(ROOT)}: {out.stat().st_size:,} bytes")


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["plugin"]:
        cmd_plugin()
    elif a[:1] == ["zip"] and len(a) == 2:
        cmd_zip(a[1])
    elif a[:1] == ["ids"] and len(a) == 3:
        cmd_ids(a[1], a[2])
    else:
        raise SystemExit(__doc__)
