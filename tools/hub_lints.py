#!/usr/bin/env python3
"""Rule lints for `python tools/hub.py check` (added in the Dec-2026 rules audit).

Each lint has a pure core that takes text (tested in tools/test_hub_lints.py) and a
wrapper that walks the repo. Every message names the file, says how to fix it and
gives the STANDARDS section. `hub.py` `validate()` decides error or warning.

    python tools/test_hub_lints.py      run the tests (no Godot needed)
"""
from __future__ import annotations

import fnmatch
import functools
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAMES = ROOT / "scripts" / "games"
# Shared templates copied into every game by `hub.py sync`: linted once, in tools/templates/.
KIT_COPIES = {"home_kit.gd", "menu_styles.gd", "landing_styles.gd", "sound_lib.gd", "sprite_lib.gd",
              "fx_lib.gd", "menu_carousel.gd", "terrain_gen.gd", "dice_kit.gd"}
BOX_MAX = 3   # STANDARDS §19f


def _own_scripts(game_dir: Path) -> list[Path]:
    """A game's own scripts: no kit copies, no generated translation table."""
    return sorted(f for f in _scripts(game_dir)
                  if f.name not in KIT_COPIES and not f.name.endswith("_i18n.gd"))


@functools.lru_cache(maxsize=None)
def _read(f: Path) -> str:
    """A script's text with the line ends as they are on disk (CR+LF kept: L1 needs them)."""
    return f.read_bytes().decode("utf-8", errors="replace")


@functools.lru_cache(maxsize=None)
def _scripts(folder: Path) -> tuple:
    return tuple(sorted(folder.rglob("*.gd")))


def _code_lines(text: str) -> list[tuple[int, str]]:
    """(line number, line) for every line that is not a whole-line comment."""
    return [(i, ln) for i, ln in enumerate(text.splitlines(), 1) if not ln.lstrip().startswith("#")]


def _functions(text: str) -> list[tuple[int, str]]:
    """(first line number, source) of every function, body included."""
    out, start, buf = [], 0, []
    for i, ln in enumerate(text.splitlines(), 1):
        if re.match(r"(?:static\s+)?func\s", ln):
            if buf:
                out.append((start, "\n".join(buf)))
            start, buf = i, [ln]
        elif buf:
            if ln and not ln[0].isspace() and not ln.startswith("#"):
                out.append((start, "\n".join(buf)))
                buf = []
            else:
                buf.append(ln)
    if buf:
        out.append((start, "\n".join(buf)))
    return out


# ------------------------------------------------------------------ L1 line break in a string
# STANDARDS §12.5 (owner OK 2026-12-19). Guess the Person: a real line break inside tr("...") on a
# CR+LF checkout held "\r\n", so the key no longer matched es.json and the title stayed English.

@functools.lru_cache(maxsize=None)   # the same kit copy sits in every game
def string_line_breaks(text: str) -> list[int]:
    """Line numbers where a "..." or '...' string literal starts and then runs over the line end.
    Triple-quoted strings, a backslash at the line end (continuation) and shader source
    (a string that starts with `shader_type`) are allowed."""
    hits, i, n, line = [], 0, len(text), 1
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
            i += 1
        elif c == "#":
            while i < n and text[i] != "\n":
                i += 1
        elif c in "\"'":
            if text.startswith(c * 3, i):
                end = text.find(c * 3, i + 3)
                end = n if end < 0 else end + 3
                line += text.count("\n", i, end)
                i = end
                continue
            start, broke, first = line, False, i + 1
            i += 1
            while i < n and text[i] != c:
                if text[i] == "\\":
                    if text.startswith("\r\n", i + 1):
                        i += 1
                    if i + 1 < n and text[i + 1] == "\n":
                        line += 1
                    i += 2
                    continue
                if text[i] == "\n":
                    line += 1
                    broke = True
                i += 1
            i += 1
            # Shader source kept in a plain string is code, not text a player reads: left alone.
            if broke and not text.startswith("shader_type", first):
                hits.append(start)
        else:
            i += 1
    return hits


def lint_string_line_breaks(root: Path = ROOT) -> list[str]:
    out = []
    files = list(_scripts(root / "scripts")) + sorted((root / "tools" / "templates").glob("*.gd"))
    for f in files:
        if "scripts/games" in f.as_posix() and (f.name in KIT_COPIES or f.name.endswith("_i18n.gd")):
            continue
        text = _read(f)
        # Quick pass: only a line with an odd number of quotes can open a string that runs on.
        if not any(ln.count('"') % 2 or ln.count("'") % 2 for ln in text.split("\n")):
            continue
        for ln in string_line_breaks(text):
            out.append(f"{f.relative_to(root).as_posix()}:{ln}: a string literal has a real line break in it -- "
                       'write "\\n" inside the quotes instead (a Windows checkout turns the break into \\r\\n and '
                       "the text no longer matches es.json; STANDARDS §12.5)")
    return out


# ------------------------------------------------------------------ L2 portrait lock needs a wide layout
# STANDARDS §8.6 (owner OK 2026-12-19). Party Spinner, Fortune Ball, Yacht, Emoji Guess...: a phone
# stack stretched over a PC window (~1540 x 720).

_WIDE_MARK = re.compile(
    r"\bwide\b|_wide\b|\bwide_|is_wide|landscape|aspect|pc_build|lock_sensor"
    r"|\.x\s*[<>]=?\s*[\w.()]*\.y\b|\.y\s*[<>]=?\s*[\w.()]*\.x\b", re.I)
PORTRAIT_OK = "portrait-only ok:"


def needs_wide_layout(sources: list[str]) -> bool:
    """True when a game locks portrait and none of its own scripts has a branch for a wide window
    (or the opt-out comment `# portrait-only ok: <reason>`)."""
    code = "\n".join(ln for s in sources for _, ln in _code_lines(s))
    if "lock_portrait(" not in code:
        return False
    if any(PORTRAIT_OK in s for s in sources):
        return False
    return not _WIDE_MARK.search(code)


def lint_portrait_wide(ids: list[str], root: Path = ROOT) -> list[str]:
    out = []
    for gid in ids:
        d = root / "scripts" / "games" / gid
        if d.is_dir() and needs_wide_layout([_read(f) for f in _own_scripts(d)]):
            out.append(f"{gid}: locks portrait but has no layout for a wide window -- on the PC build (~1540 x 720) "
                       "a phone stack is stretched or cut off. Add a wide branch (board left, controls right) and "
                       f"shoot it at 1540x720, or put `# {PORTRAIT_OK} <reason>` in the game script (STANDARDS §8.6)")
    return out


# ------------------------------------------------------------------ L3 virtual keyboard guard
# STANDARDS §12.6 (owner OK 2026-12-19). Spirit Board logged "Virtual keyboard not supported" per question on PC.

_VK_CALL = re.compile(r"\bvirtual_keyboard_(?:show|hide)\s*\(")
VK_GUARD = "FEATURE_VIRTUAL_KEYBOARD"


def unguarded_virtual_keyboard(text: str) -> list[int]:
    """Line numbers of virtual_keyboard_show/hide calls in a function that never checks
    DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)."""
    hits = []
    for start, body in _functions(text):
        if VK_GUARD in body:
            continue
        for off, ln in enumerate(body.splitlines()):
            if not ln.lstrip().startswith("#") and _VK_CALL.search(ln.split("#")[0]):
                hits.append(start + off)
    return hits


def lint_virtual_keyboard(root: Path = ROOT) -> list[str]:
    out = []
    for f in _scripts(root / "scripts"):
        if "virtual_keyboard_" not in _read(f):
            continue
        for ln in unguarded_virtual_keyboard(_read(f)):
            out.append(f"{f.relative_to(root).as_posix()}:{ln}: virtual keyboard call with no guard -- wrap it in "
                       "`if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):` "
                       "(a PC logs an error on every call; STANDARDS §12.6)")
    return out


# ------------------------------------------------------------------ L4 3D camera fitted to height only
# STANDARDS §8.7 (owner OK 2026-12-19). Arrow Cube: distance = radius / tan(fov / 2) fits the view's
# HEIGHT; on an upright phone the view is narrower than tall and the cube ran off both sides.

_CAM_FIT = re.compile(r"/\s*tan\s*\([^\n]*(?:fov|half_v)", re.I)
_CAM_WIDTH = re.compile(r"\.x\b|aspect|width|half_w|hfov|keep_width", re.I)
CAM_OK = "height-fit ok:"


def camera_height_only(text: str) -> list[int]:
    """Line numbers of a camera distance worked out from the vertical field of view in a function
    that never looks at the view's width (opt-out: `# height-fit ok: <reason>` on the line)."""
    hits = []
    for start, body in _functions(text):
        code = "\n".join(ln.split("#")[0] for ln in body.splitlines())
        if _CAM_WIDTH.search(code):
            continue
        for off, ln in enumerate(body.splitlines()):
            if ln.lstrip().startswith("#") or CAM_OK in ln:
                continue
            if _CAM_FIT.search(ln.split("#")[0]):
                hits.append(start + off)
    return hits


def lint_camera_fit(root: Path = ROOT) -> list[str]:
    out = []
    for f in _scripts(root / "scripts" / "games"):
        if f.name in KIT_COPIES or "tan(" not in _read(f):
            continue
        for ln in camera_height_only(_read(f)):
            out.append(f"{f.relative_to(root).as_posix()}:{ln}: the 3D camera distance is fitted to the view's height "
                       "only -- fit the narrower side too (on an upright phone the scene runs off both sides), or add "
                       f"`# {CAM_OK} <reason>` on the line (STANDARDS §8.7)")
    return out


# ------------------------------------------------------------------ painted titles (art_title)
# STANDARDS §3.9-§3.10 (board 2026-12-21: "titles painted in the art must stay fully visible").
# Barrel Climb, Arrows, Bunco: a blank kit title + a painted title the PC window crops = no title at all.

_ART_TITLE = re.compile(r'"art_title"\s*:\s*\[\s*([\d.]+)\s*,\s*([\d.]+)\s*\]')
_BLANK_TITLE = re.compile(r'"title"\s*:\s*"\s*"')
_ART_VALUE = re.compile(r'"art"\s*:\s*("res://[^"]+"|[A-Z_][A-Z0-9_]*)')
# Windows every Landing is looked at in (STANDARDS §8.3): phone, phone sideways, PC.
SHAPES = (("phone 405x720", 405, 720), ("landscape 1280x720", 1280, 720), ("PC 1540x720", 1540, 720))


def blank_title_with_art_title(text: str) -> list[int]:
    """Line numbers of `"title": " "` in a script whose Landing also sets "art_title"."""
    code = _code_lines(text)
    if not any(_ART_TITLE.search(ln.split("#")[0]) for _, ln in code):
        return []
    return [i for i, ln in code if _BLANK_TITLE.search(ln.split("#")[0])]


def title_band_crop(art_w: int, art_h: int, band: tuple[float, float], win_w: int, win_h: int) -> str:
    """How a picture drawn to cover the window (centred) crops the painted title's band.
    "" = the band and the picture's full width show."""
    scale = max(win_w / art_w, win_h / art_h)
    vis_w = win_w / (art_w * scale)          # share of the picture's width on screen
    vis_h = win_h / (art_h * scale)
    top, bottom = 0.5 - vis_h / 2, 0.5 + vis_h / 2
    if band[0] < top - 0.005 or band[1] > bottom + 0.005:
        return f"the title band {band[0]:.2f}-{band[1]:.2f} is cut (the picture shows {top:.2f}-{bottom:.2f} of its height)"
    if vis_w < 0.9:
        return f"only the middle {vis_w * 100:.0f}% of the picture's width shows (long painted titles lose their ends)"
    return ""


def art_title_setup(text: str) -> tuple[str, tuple[float, float]] | None:
    """(res:// path of the Landing art, title band) from a game script, or None."""
    code = "\n".join(ln.split("#")[0] for _, ln in _code_lines(text))
    band = _ART_TITLE.search(code)
    art = _ART_VALUE.search(code)
    if not band or not art:
        return None
    value = art.group(1)
    if not value.startswith('"'):
        const = re.search(r"const\s+%s\b[^=\n]*=\s*\"(res://[^\"]+)\"" % re.escape(value), code)
        if not const:
            return None
        value = '"%s"' % const.group(1)
    return value.strip('"'), (float(band.group(1)), float(band.group(2)))


def named_art_missing(text: str, root: Path = ROOT) -> list[tuple[int, str]]:
    """(line number, res:// path) of every Landing cfg `"art": <picture>` whose file is not in the checkout.
    The kit and the menu styles draw nothing then, without a word (2026-12-23: Minesweeper and Snake named a
    picture that never showed, for another reason; this is the case that can still happen). A line that tests
    the file itself (`ART if ResourceLoader.exists(ART) else ""`) is the game's own choice and is left alone."""
    code = _code_lines(text)
    joined = "\n".join(ln.split("#")[0] for _, ln in code)
    out = []
    for i, ln in code:
        ln = ln.split("#")[0]
        hit = _ART_VALUE.search(ln)
        if not hit or " if " in ln or "exists(" in ln:
            continue
        value = hit.group(1)
        if not value.startswith('"'):
            const = re.search(r"const\s+%s\b[^=\n]*=\s*\"(res://[^\"]+)\"" % re.escape(value), joined)
            if not const:
                continue
            value = const.group(1)
        value = value.strip('"')
        if not (root / value.replace("res://", "")).is_file():
            out.append((i, value))
    return out


def lint_painted_titles(ids: list[str], root: Path = ROOT) -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    for gid in ids:
        d = root / "scripts" / "games" / gid
        if not d.is_dir():
            continue
        for f in _own_scripts(d):
            text = _read(f)
            rel = f.relative_to(root).as_posix()
            for ln, path in named_art_missing(text, root):
                warnings.append(f'{rel}:{ln}: the Landing names the picture {path} ("art") but the file is not there: '
                                "nothing is drawn -- add the picture or take the line out (STANDARDS §3.9)")
            for ln in blank_title_with_art_title(text):
                errors.append(f'{rel}:{ln}: blank "title" beside "art_title" -- give the real title (e.g. HELP.TITLE): '
                              "the kit hides it while the painted title shows and needs it when a PC or sideways "
                              "window crops the painting (STANDARDS §3.10)")
            setup = art_title_setup(text)
            if not setup:
                continue
            art = root / setup[0].replace("res://", "")
            if not art.is_file():
                continue
            try:
                from PIL import Image
                with Image.open(art) as im:
                    w, h = im.size
            except Exception:
                continue
            for name, ww, wh in SHAPES:
                why = title_band_crop(w, h, setup[1], ww, wh)
                if why:
                    warnings.append(f"{gid}: painted title may be cut off at {name}: {why} -- look at a screenshot at "
                                    "that size; the title must be whole, painted or as text. Never re-crop or "
                                    "replace the owner's art: anchor it or show the kit title (STANDARDS §3.9)")
    return errors, warnings


# ------------------------------------------------------------------ owner art is untouchable
# STANDARDS §9.1-§9.3 (owner hard rule 2026-12-21): never remove, replace, redraw or re-crop the
# owner's landing art, thumbnails (tile.webp) or teaser pictures (hero.webp); animate on top.

OWNER_ART_OK = ROOT / "tools" / "owner_art_ok.json"
_OWNER_ART = re.compile(
    r"^(?:games/[a-z0-9_]+/(?:art/)?landing[^/]*\.(?:jpe?g|png|webp)"
    r"|media/hub/game_art/[a-z0-9_]+/(?:tile|hero)\.(?:webp|png|jpe?g))$")
ART_KEYS = ("tile_art", "hero_art")


def is_owner_art(path: str) -> bool:
    return bool(_OWNER_ART.match(path.replace("\\", "/")))


def owner_art_changes(name_status: str, approved: set[str]) -> list[tuple[str, str]]:
    """(status, path) for owner art that `git diff --name-status` shows as modified, deleted or
    renamed. A new picture (A) is fine. Paths in `approved` (tools/owner_art_ok.json) are skipped."""
    out = []
    for row in name_status.splitlines():
        parts = row.split("\t")
        if len(parts) < 2 or parts[0][:1] not in "MDRT":
            continue
        path = parts[1]
        if is_owner_art(path) and path not in approved:
            out.append((parts[0][:1], path))
    return out


def manifest_art_changes(old: dict, new: dict, approved: set[str]) -> list[str]:
    """Games whose manifest tile_art / hero_art was removed or pointed somewhere else."""
    def arts(m: dict) -> dict:
        return {g.get("id"): {k: g.get(k) for k in ART_KEYS}
                for c in m.get("categories", []) for g in c.get("games", [])}
    before, after = arts(old), arts(new)
    out = []
    for gid, was in before.items():
        for k in ART_KEYS:
            now = after.get(gid, {}).get(k) if gid in after else was[k]
            if was[k] and now != was[k] and f"manifest:{gid}.{k}" not in approved:
                out.append(f"{gid}.{k}")
    return out


def _git(root: Path, *args: str) -> str | None:
    try:
        p = subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return p.stdout if p.returncode == 0 else None


def lint_owner_art(root: Path = ROOT, base_ref: str = "origin/master") -> list[str]:
    """Compares this checkout (commits + uncommitted edits) with where it left `base_ref`."""
    base = (_git(root, "merge-base", base_ref, "HEAD") or "").strip()
    if not base:
        return []   # no git or no such ref: nothing to compare with
    ok_file = root / "tools" / "owner_art_ok.json"
    approved = set(json.loads(ok_file.read_text(encoding="utf-8")).get("approved", {})) if ok_file.is_file() else set()
    how = ("put the owner's file back (`git checkout %s -- <path>`) and add the effect as an overlay on top; "
           "only if the owner asked for this change, list the path in tools/owner_art_ok.json with the owner's "
           "words and the date (STANDARDS §9.1)" % base[:8])
    words = {"M": "changed", "D": "deleted", "R": "renamed or moved", "T": "changed"}
    out = [f"{path}: owner art {words[st]} vs {base_ref} -- {how}"
           for st, path in owner_art_changes(_git(root, "diff", "--name-status", base) or "", approved)]
    old = _git(root, "show", f"{base}:manifest.json")
    if old:
        try:
            new = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
            for key in manifest_art_changes(json.loads(old), new, approved):
                out.append(f'manifest.json {key}: the game\'s picture entry was removed or changed vs {base_ref} -- '
                           f'restore it, or list "manifest:{key}" in tools/owner_art_ok.json with the owner\'s words '
                           "(STANDARDS §9.1)")
        except (ValueError, OSError):
            pass
    return out


# ------------------------------------------------------------------ description counts as words
# STANDARDS §18.4. The digit lint (hub.py DESC_COUNT_RE) missed Mini Golf 3D's "nine holes".

_NUM_WORDS = (r"two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|sixty|"
              r"seventy|eighty|ninety|hundred|hundreds|thousand|thousands|dozens?|"
              r"dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce|quince|veinte|treinta|cuarenta|cincuenta|"
              r"sesenta|setenta|ochenta|noventa|cien|cientos|mil|miles|docenas?")
_CONTENT = (r"levels?|niveles?|stages?|etapas?|fases?|mazes?|laberintos?|puzzles?|puzles?|rompecabezas|missions?|"
            r"misiones|worlds?|mundos|boards?|tableros|courses?|recorridos?|holes?|hoyos|chapters?|cap[ií]tulos?|"
            r"tracks?|pistas?|acts?|actos?|tiers?")
DESC_WORD_COUNT_RE = re.compile(r"\b(?:%s)(?:\s+(?:de|of))?[\s-]+(?:[\w-]+\s+)?(?:%s)\b" % (_NUM_WORDS, _CONTENT), re.I)
DESC_FIELDS = ("desc", "desc_es", "tagline", "tagline_es", "subtitle", "subtitle_es", "blurb", "blurb_es",
               "about", "about_es")


# Owner 2026-12-21: "difficulty counts are fine, let them pass". A count of levels / tiers is a difficulty
# count when its sentence talks about the computer player or about easy / hard.
_DIFF_NOUN = re.compile(r"(?:levels?|niveles?|tiers?)$", re.I)
_DIFF_HINT = re.compile(r"\b(?:difficult\w*|dificultad\w*|easy|hard|f[aá]cil|dif[ií]cil|computer|m[aá]quina|"
                        r"computadora|ordenador|AI|IA)\b", re.I)


def _is_difficulty(text: str, hit) -> bool:
    if not _DIFF_NOUN.search(hit.group(0)):
        return False
    start = max(text.rfind(".", 0, hit.start()), text.rfind("!", 0, hit.start()), text.rfind("?", 0, hit.start())) + 1
    ends = [i for i in (text.find(c, hit.end()) for c in ".!?") if i >= 0]
    return bool(_DIFF_HINT.search(text[start:min(ends) if ends else len(text)]))


def word_count_in(text: str) -> str:
    """The count phrase ("nine holes", "cientos de niveles") in a description, or ""."""
    for hit in DESC_WORD_COUNT_RE.finditer(text):
        if not _is_difficulty(text, hit):
            return hit.group(0)
    return ""


def lint_description_word_counts(m: dict) -> list[str]:
    out = []
    for c in m.get("categories", []):
        for g in c.get("games", []):
            for k in DESC_FIELDS:
                v = g.get(k)
                hit = word_count_in(v) if isinstance(v, str) else ""
                if hit:
                    out.append(f'{g.get("id")}: manifest "{k}" states a count in words ("{hit}") -- say what the game '
                               "is and what you do, with no counts (STANDARDS §18.4)")
    return out


# ------------------------------------------------------------------ EN + ES
# STANDARDS §11.1-§11.2: every player-facing string exists in English and Spanish.

def lint_desc_languages(m: dict) -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    for c in m.get("categories", []):
        for g in c.get("games", []):
            gid = g.get("id")
            for en, es in (("desc", "desc_es"), ("title", "title_es")):
                a, b = (g.get(en) or "").strip(), (g.get(es) or "").strip()
                if bool(a) != bool(b):
                    missing = es if a else en
                    errors.append(f'{gid}: manifest has "{en if a else es}" but no "{missing}" -- add it '
                                  "(every text in EN + ES, STANDARDS §11.1)")
            a, b = (g.get("desc") or "").strip(), (g.get("desc_es") or "").strip()
            if a and a == b:
                warnings.append(f'{gid}: manifest "desc_es" is the same text as "desc" -- translate it (STANDARDS §11.1)')
    return errors, warnings


def untranslated(strings: list[str], master: dict) -> list[str]:
    """Display strings the Spanish master file does not know (null in the file = "not UI text")."""
    return [s for s in strings if s not in master]


def lint_untranslated(ids: list[str], literals, master: dict, root: Path = ROOT) -> list[str]:
    """`literals(path)` = hub.py's `_display_literals` (the same reader `hub.py i18n` uses)."""
    out = []
    for gid in ids:
        d = root / "scripts" / "games" / gid
        if not d.is_dir():
            continue
        missing: list[str] = []
        for f in _own_scripts(d):
            missing += [s for s in untranslated(literals(f), master) if s not in missing]
        if missing:
            show = "; ".join(json.dumps(s[:40], ensure_ascii=False) for s in missing[:3])
            out.append(f"{gid}: {len(missing)} string(s) not in tools/i18n/es.json ({show}) -- add the Spanish "
                       "(or null when it is not text the player reads), then `python tools/hub.py i18n` "
                       "(STANDARDS §11.2)")
    return out


# ------------------------------------------------------------------ raw data files in the PC build
# Turned 3D, 2026-12-25: its two data bundles (.pak, .bin) were in the phone pack (which takes whole game folders) but not
# in the PC build, whose preset exports "all resources" plus the kinds of raw file named in include_filter: PLAY hung there.
RAW_FILE = re.compile(r'"res://(games/[^"%{}]+\.(?:pak|bin|dat|raw|csv|gz|txt|xml))"')
# Turned 3D, 2026-12-27: the light files are named from pieces (a folder + the place + ".bin"), so the rule above missed them.
RAW_FOLDER = re.compile(r'"res://(games/[^"%{}]+/)"')
RAW_ENDING = re.compile(r'"(?:%s)?\.(pak|bin|dat|raw|csv|gz|txt|xml)"')
RAW_PATTERN = re.compile(r'"res://(games/[^"{}]*%[sd][^"{}]*\.(?:pak|bin|dat|raw|csv|gz|txt|xml))"')


def _raw_files_named(code: str, root: Path) -> list[str]:
    """Every raw data file a script names: whole, as a pattern ("res://games/x/%s.bin"), or as a folder + an ending."""
    names = [n for n in RAW_FILE.findall(code) if (root / n).is_file()]
    globs = [re.sub(r"%[sd]", "*", p) for p in RAW_PATTERN.findall(code)]
    globs += [folder + "*." + end for folder in RAW_FOLDER.findall(code) for end in set(RAW_ENDING.findall(code))]
    for g in globs:
        for f in sorted(root.glob(g)):
            if f.suffix == ".bin" and any(f.parent.glob("*.gltf")):
                continue   # the data half of a glTF model: Godot imports it with the model
            names.append(f.relative_to(root).as_posix())
    return sorted(set(names))


def lint_raw_files(ids: list[str], presets: str, root: Path = ROOT, preset: str = "WindowsTest") -> list[str]:
    """A raw data file a game's script names must match the include_filter of the PC build's preset."""
    at = presets.find(f'name="{preset}"')
    m = re.search(r'(?m)^include_filter="(.*)"', presets[at:]) if at >= 0 else None
    if m is None:
        return []
    globs = [g.strip() for g in m.group(1).split(",") if g.strip()]
    out = []
    for gid in ids:
        d = root / "scripts" / "games" / gid
        if not d.is_dir():
            continue
        for f in _own_scripts(d):
            for name in _raw_files_named(f.read_text(encoding="utf-8"), root):
                if not any(fnmatch.fnmatchcase(name, g) for g in globs):
                    out.append(f"{gid}: {name} is not in the PC build -- Godot does not export that kind of file by itself: "
                               f"add it to include_filter of the {preset} preset in export_presets.cfg (docs/claude/build-ship.md)")
    return out


# ------------------------------------------------------------------ box budget
# STANDARDS §19f (owner 2026-12-18): at most 3 boxes on any screen or pop-up. Counted by
# `python tools/hub.py boxes <id>` (tools/shot.gd `boxes:<name>` step) into games/<id>/review/box_report.json.

def parse_box_output(output: str) -> list[dict]:
    """The `BOXES <name> <n>` blocks tools/shot.gd prints, as [{"id", "boxes", "names"}]."""
    screens: list[dict] = []
    for ln in output.splitlines():
        head = re.match(r"\s*BOXES (\S+) (\d+)\s*$", ln)
        if head:
            screens.append({"id": head.group(1), "boxes": int(head.group(2)), "names": []})
            continue
        box = re.match(r"\s+BOX (\S+) \[(.*?)\] ", ln)
        if box and screens:
            screens[-1]["names"].append(f"{box.group(2)} ({box.group(1)})")
    return screens


def box_report_problems(gid: str, report: dict, current_hash: str) -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    for s in report.get("screens", []):
        if s.get("boxes", 0) > BOX_MAX:
            names = ", ".join(s.get("names", [])[:8])
            errors.append(f'{gid}: screen "{s.get("id")}" ({s.get("run", "")}) shows {s["boxes"]} boxes (max {BOX_MAX}): '
                          f"{names} -- keep a box only for the one or two main actions and make the rest bare text, "
                          f"pictures or icons, then re-run `python tools/hub.py boxes {gid}` (STANDARDS §19f)")
    if report.get("hash") != current_hash:
        warnings.append(f"{gid}: its scripts changed since the box count was taken -- re-run "
                        f"`python tools/hub.py boxes {gid}` (STANDARDS §19f)")
    return errors, warnings


def lint_box_reports(ids: list[str], hash_of, root: Path = ROOT) -> tuple[list[str], list[str]]:
    errors, warnings, none = [], [], []
    for gid in ids:
        f = root / "games" / gid / "review" / "box_report.json"
        if not f.is_file():
            none.append(gid)
            continue
        e, w = box_report_problems(gid, json.loads(f.read_text(encoding="utf-8")), hash_of(gid))
        errors += e
        warnings += w
    if none:
        warnings.append(f"{len(none)} of {len(ids)} games have no box count yet (STANDARDS §19f) -- run "
                        f"`python tools/hub.py boxes <id>` when each is audited: " + " ".join(none[:12])
                        + (" ..." if len(none) > 12 else ""))
    return errors, warnings


# Old hits (owner 2026-12-21: merge the lints now, fix games at their audit). tools/lint_legacy.json lists,
# per lint, the games that broke the rule before the lint existed: for those games the line is a warning,
# for every other game an error. The audit fixes the game and takes its id off the list.
LEGACY_NOTE = " [old hit: fix it at this game's audit, then take the id out of tools/lint_legacy.json]"


def split_legacy(errors, legacy_ids, about):
    """(errors that stay, warnings for listed games, ids on the list with no hit left)."""
    keep, warn, used = [], [], set()
    for e in errors:
        hit = [g for g in legacy_ids if about(e, g)]
        if hit:
            used.update(hit)
            warn.append(e + LEGACY_NOTE)
        else:
            keep.append(e)
    return keep, warn, [g for g in legacy_ids if g not in used]


def load_legacy(root=None):
    f = (root or ROOT) / "tools" / "lint_legacy.json"
    if not f.is_file():
        return {}
    return {k: v for k, v in json.loads(f.read_text(encoding="utf-8")).items() if isinstance(v, list)}
