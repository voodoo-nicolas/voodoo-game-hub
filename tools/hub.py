#!/usr/bin/env python3
"""Viral Game Hub project tool (repo voodoo-game-hub) -- one command per
chore that used to be a hand-edit across several files.

    python tools/hub.py check [ID...]         validate everything, change nothing (with ids: only those games' lines)
    python tools/hub.py boxes ID...           count the boxes on a game's screens (STANDARDS §19f) for `check`
    python tools/hub.py sync                  regenerate derived config from the sources of truth
    python tools/hub.py new-game ID --title "Title" --icon "🎲" --category "Cards"
    python tools/hub.py todo [ID...] [--item K]  what each game still lacks of the hub-wide standards
    python tools/hub.py bump-pack ID [ID...]  a game changed: publish it as a new version
    python tools/hub.py bump-app [patch|minor|major]
    python tools/hub.py test [ID...]          headless-boot the hub, account screen and games
    python tools/hub.py export [ID...|--all]  build game .pck files into builds/packs/
    python tools/hub.py apk                   build the release Android APK (signed with the private key) into builds/
    python tools/hub.py products              list the Play products of the hub (builds/play_products.csv, docs/BILLING.md)
    python tools/hub.py tiers [--apply]       free / standalone tiers in the manifest (live once pushed)
    python tools/hub.py pc                    build the Windows version (every game built in) + desktop shortcut
    python tools/hub.py pc-zip                the same, zipped into builds/ to copy to other PCs
    python tools/hub.py web [--publish]       build the browser version (iPhone / Safari) into builds/web/ [and docs/play/]
    python tools/hub.py web-fonts EMOJI.ttf SYMBOLS.ttf   cut the web build's fonts down to the characters used
    python tools/hub.py i18n                  regenerate translation files from tools/i18n/es.json; list untranslated text
    python tools/hub.py verify                check live release assets match local builds
    python tools/hub.py publish-packs ID...   upload packs to the GitHub pack release
    python tools/hub.py release               create the GitHub release for the current APK
    python tools/hub.py tidy [--apply]        clean the disk after finished work: old checkouts, published PC test builds
    python tools/hub.py music-drop [--shortcut]   open Viral Music Drop (add music to the shared library) [make its desktop shortcut]

Sources of truth (edit these by hand):
    manifest.json               the game catalog: categories, titles, icons, pack versions
    scripts/common/version.gd   VERSION + BUILD_NUMBER
    scripts/common/config.gd    repo / release / Supabase addresses
    scripts/common/brand.gd     the app's visible name (Brand.NAME)

Derived (never edit by hand -- `sync` rewrites them):
    export_presets.cfg          one "<Name>Pack" preset per game; Android version fields;
                                the app name shown by Android / Windows (from Brand.NAME)
    manifest.json "games"       entries for new ids are filled in from the categories

Godot is located via the GODOT environment variable, then the known portable
install path, then PATH.
"""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "manifest.json"
PRESETS = ROOT / "export_presets.cfg"
VERSION_GD = ROOT / "scripts/common/version.gd"
CONFIG_GD = ROOT / "scripts/common/config.gd"
BRAND_GD = ROOT / "scripts/common/brand.gd"
MEDIA = ROOT / "media"
# A game's own media (STANDARDS §10 tier 3): games/<id>/, shipped in its pack.
GAME_MEDIA = ROOT / "games"
CREDITS = MEDIA / "CREDITS.json"
# The shared music library (STANDARDS §10): written by tools/music_drop, which
# keeps each track's credit in it (the OGG files live on a GitHub release).
MUSIC_LIST = MEDIA / "music" / "music.json"
MUSIC_PACES = ("slow", "moderate", "fast")
MUSIC_STYLES = ("", "off", "calm", "lively", "techno")
MUSIC_LICENCES = ("own", "cc0", "cc-by", "cc-by-3", "royalty-free", "bought", "ai")
TEMPLATES = ROOT / "tools/templates"
PACKS_OUT = ROOT / "builds/packs"


# A virus scan or a running Godot can hold a file for a moment: every write tries again for a few seconds (2026-12-31).
_write_text_once = Path.write_text


def _write_text_patiently(self, *args, **kwargs):
    for _ in range(10):
        try:
            return _write_text_once(self, *args, **kwargs)
        except (PermissionError, OSError) as e:
            if e.errno not in (13, 22):
                raise
            time.sleep(0.5)
    return _write_text_once(self, *args, **kwargs)


Path.write_text = _write_text_patiently


@contextlib.contextmanager
def remembered_reads():
    """`check` only reads, and its lints open the same scripts again and again (54,000 opens for some 3,000 files,
    2 minutes): while this lasts, each text file is read once. Never around anything that writes."""
    global _kit_users_seen
    real, seen, _kit_users_seen = Path.read_text, {}, {}

    def read(self, *args, **kwargs):
        key = (str(self), args, tuple(sorted(kwargs.items())))
        if key not in seen:
            seen[key] = real(self, *args, **kwargs)
        return seen[key]

    Path.read_text = read
    try:
        yield
    finally:
        Path.read_text, _kit_users_seen = real, None


_kit_users_seen: dict | None = None   # home_kit_users' answers, only inside remembered_reads()

KNOWN_GODOT = Path(os.path.expandvars(
    r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
    r"\Godot_v4.7.2-stable_win64_console.exe"))
KNOWN_GH = Path(r"C:\Program Files\GitHub CLI\gh.exe")
ANDROID_PRESET = "Android"
PLAY_PRESET = "AndroidPlay"  # Google Play bundle: package com.viral.gamehub, Gradle build, .aab
APK_ARCHES = ["arm64-v8a", "armeabi-v7a", "x86_64"]
ID_RE = re.compile(r"^[a-z][a-z0-9_]*$")


class ToolError(Exception):
    pass


# ---------------------------------------------------------------- sources

def read_config() -> dict[str, str]:
    text = CONFIG_GD.read_text(encoding="utf-8")
    return dict(re.findall(r'^const (\w+) := "([^"]*)"\s*$', text, re.M))


def read_version() -> tuple[str, int]:
    text = VERSION_GD.read_text(encoding="utf-8")
    v = re.search(r'^const VERSION := "([\d.]+)"', text, re.M)
    b = re.search(r'^const BUILD_NUMBER := (\d+)', text, re.M)
    if not v or not b:
        raise ToolError(f"couldn't find VERSION / BUILD_NUMBER in {VERSION_GD}")
    return v.group(1), int(b.group(1))


def read_brand() -> str:
    """Brand.NAME -- the app's visible name (internal ids keep "voodoo")."""
    m = re.search(r'^const NAME := "([^"]+)"', BRAND_GD.read_text(encoding="utf-8"), re.M)
    if not m:
        raise ToolError(f"couldn't find NAME in {BRAND_GD}")
    return m.group(1)


def write_version(version: str, build: int) -> None:
    text = VERSION_GD.read_text(encoding="utf-8")
    text = re.sub(r'^const VERSION := "[\d.]+"', f'const VERSION := "{version}"', text, flags=re.M)
    text = re.sub(r'^const BUILD_NUMBER := \d+', f'const BUILD_NUMBER := {build}', text, flags=re.M)
    VERSION_GD.write_text(text, encoding="utf-8", newline="\n")


def load_manifest() -> dict:
    try:
        return json.loads(MANIFEST.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        raise ToolError(f"manifest.json is not valid JSON: {e}") from e


def save_manifest(m: dict) -> None:
    """Hand-editable layout: one line per game, so diffs stay one line too."""
    dumps = lambda v: json.dumps(v, ensure_ascii=False)
    out = ["{"]
    for key in m:
        if key in ("categories", "games"):
            continue
        out.append(f"  {dumps(key)}: {dumps(m[key])},")
    out.append('  "categories": [')
    cats = m["categories"]
    for ci, cat in enumerate(cats):
        head = {k: v for k, v in cat.items() if k != "games"}
        out.append("    {" + ", ".join(f"{dumps(k)}: {dumps(v)}" for k, v in head.items()) + ', "games": [')
        games = cat["games"]
        for gi, g in enumerate(games):
            out.append("      " + dumps(g) + ("," if gi < len(games) - 1 else ""))
        out.append("    ]}" + ("," if ci < len(cats) - 1 else ""))
    out.append("  ],")
    out.append('  "games": {')
    items = list(m["games"].items())
    for i, (gid, entry) in enumerate(items):
        out.append(f"    {dumps(gid)}: {dumps(entry)}" + ("," if i < len(items) - 1 else ""))
    out.append("  }")
    out.append("}")
    MANIFEST.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")


def catalog_ids(m: dict) -> list[str]:
    return [g["id"] for c in m.get("categories", []) for g in c.get("games", []) if g.get("id")]


def archived_ids(m: dict) -> set[str]:
    """Games hidden from the hub (HUB_V2_PLAN §6): "archived": true on the
    game or its category. They keep their presets, packs and saves."""
    return {g["id"] for c in m.get("categories", []) for g in c.get("games", [])
            if g.get("id") and (c.get("archived") is True or g.get("archived") is True)}


def live_ids(m: dict) -> list[str]:
    """Games the hub shows: the ones `export --all`, `test`, `i18n` and `verify` cover."""
    hidden = archived_ids(m)
    return [gid for gid in catalog_ids(m) if gid not in hidden]


def scene_path(gid: str) -> str:
    return f"res://scenes/games/{gid}/{gid}.tscn"


def res_to_disk(res: str) -> Path:
    return ROOT / res.removeprefix("res://")


def camel(gid: str) -> str:
    return "".join(p.capitalize() for p in gid.split("_"))


# ---------------------------------------------------------------- export_presets.cfg

def split_presets(text: str) -> list[dict]:
    """Returns [{index, name, export_path, body}] where body is the full text of
    [preset.N] + [preset.N.options] exactly as written."""
    parts = re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", text)
    presets = []
    for part in parts:
        m = re.match(r"\[preset\.(\d+)\]", part)
        if not m:
            if part.strip():
                raise ToolError("unexpected text before the first [preset.N] in export_presets.cfg")
            continue
        name = re.search(r'(?m)^name="([^"]*)"', part)
        path = re.search(r'(?m)^export_path="([^"]*)"', part)
        presets.append({
            "index": int(m.group(1)),
            "name": name.group(1) if name else "",
            "export_path": path.group(1) if path else "",
            "body": part.rstrip("\n") + "\n",
        })
    return presets


def is_pack_preset(p: dict) -> bool:
    return p["export_path"].startswith("builds/packs/")


# Godot drags the project icon and autoload scripts into every pack. The icon
# alone was ~1.1 MB of each ~1.1 MB pack; the scripts already ship in the APK.
# media/ is the hub's own art (and later the shared media packs), except the
# shared sound library: a pack takes the library files its game names
# (game_sounds), so media/common/sfx/ stays out of this list -- an exclude
# would win over the include.
PACK_EXCLUDE = ("assets/*, media/hub/*, media/music/*, media/licenses/*, media/CREDITS.json, "
                "scripts/common/*, scripts/hub/*, scripts/account/*")


def pack_preset_text(index: int, name: str, gid: str) -> str:
    sounds = "".join(f", {f}" for f in game_sounds(gid)[0] + game_sprites(gid)[0])
    return f'''[preset.{index}]

name="{name}"
platform="Windows Desktop"
runnable=false
advanced_options=false
dedicated_server=false
custom_features="game_pack"
export_filter="resources"
export_files=PackedStringArray()
include_filter="scenes/games/{gid}/*, scripts/games/{gid}/*, games/{gid}/*{sounds}"
exclude_filter="{PACK_EXCLUDE}"
export_path="builds/packs/{gid}.pck"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.{index}.options]

custom_template/debug=""
custom_template/release=""
binary_format/architecture="x86_64"
'''


def pack_preset_names() -> dict[str, str]:
    """pack id -> preset name, from the current export_presets.cfg."""
    names = {}
    for p in split_presets(PRESETS.read_text(encoding="utf-8")):
        if is_pack_preset(p):
            names[Path(p["export_path"]).stem] = p["name"]
    return names


## The PC icon (owner 2026-11-20: "add the icon to the PC version"): made from
## assets/pc_icon.png (the owner's skull-V) with 16-256 px sizes. Stamped into the .exe
## by Godot's own resource editor (modify_resources; no rcedit), and the window /
## taskbar icon at run time (project.godot config/windows_native_icon).
PC_ICON = "res://assets/icon.ico"


def windows_app_fields(body: str, version: str, build: int, brand: str) -> str:
    """A Windows app preset (PC build, HubOnly): our icon and version info in the .exe."""
    win_version = f"{version}.{build}"   # Windows wants a.b.c.d
    sets = {"application/modify_resources": "true", "application/icon": f'"{PC_ICON}"',
            "application/file_version": f'"{win_version}"', "application/product_version": f'"{win_version}"',
            "application/company_name": '"Viral"', "application/file_description": f'"{brand}"'}
    for key, val in sets.items():
        body = re.sub(rf"(?m)^{re.escape(key)}=.*$", f"{key}={val}", body)
    # The .ico is not a Godot resource: the window icon needs it inside the .pck.
    def add_ico(m: re.Match) -> str:
        cur = m.group(1)
        if "assets/icon.ico" in cur:
            return m.group(0)
        return 'include_filter="%s"' % (cur + ", assets/icon.ico" if cur else "assets/icon.ico")
    return re.sub(r'(?m)^include_filter="(.*)"$', add_ico, body, count=1)


# ---------------------------------------------------------------- standalone apps
# Games that ALSO ship as their own Google Play app (docs/STANDALONE_PLAN.md). The app
# reads the same facts from scripts/common/config.gd SOLO (lint_solo keeps the two in
# step); `sync` writes one Android preset per entry and `hub.py solo <id>` builds its
# signed .aab. version_code must rise with every upload to Play; package is permanent.
STANDALONE = {
    "ink_ninja": {
        "preset": "SoloInkNinja", "package": "com.viral.inkninja", "title": "Ink Ninja",
        "product": "inkninja_unlock", "free_levels": 4,
        "version_code": 3, "version_name": "1.1.0",
        "permissions": ["internet", "vibrate"],
        "aab": "inkninja",
    },
    # free_levels 1 = ONE free scored test (the game counts it itself: voodoo_iq_tier.gd)
    "voodoo_iq": {
        "preset": "SoloIqTest", "package": "com.viral.iqtest", "title": "IQ Test",
        "product": "iqtest_unlock", "free_levels": 1,
        "version_code": 2, "version_name": "1.0.0",
        "permissions": ["internet", "vibrate"],
        "aab": "iqtest",
    },
}
SOLO_DIR = "solo"   # solo/<id>/launcher/*.png: launcher icons (read at export, never packed)
# What every standalone app carries besides its game: the shared app code and its art.
# A whitelist (export_filter "resources"): no other game's code or assets can slip in.
SOLO_SHARED = ("manifest.json, hub_layout.json, scripts/common/*, scripts/account/*, scripts/hub/*, scenes/account/*, scenes/hub/*, "
               "assets/*, addons/*, media/hub/brand/*, media/hub/backgrounds/*, media/hub/icons/*, media/hub/music/*, "
               "media/music/*, media/CREDITS.json")
# The hub's launcher scene stays out: a standalone app has no hub to show.
SOLO_EXCLUDE = "scenes/hub/hub.tscn, assets/web_fonts/*, games/*/review/*"


def solo_preset_names() -> set[str]:
    return {v["preset"] for v in STANDALONE.values()}


def solo_preset_body(body: str, gid: str) -> str:
    """One standalone app's preset, made from the Play preset's text (same Gradle build,
    architectures and screen settings) with its own identity, files and permissions."""
    v = STANDALONE[gid]
    extra = "".join(f", {f}" for f in game_sounds(gid)[0] + game_sprites(gid)[0])
    include = (f"scenes/games/{gid}/*, scripts/games/{gid}/*, games/{gid}/*, "
               f"media/hub/game_art/{gid}/*, {SOLO_DIR}/{gid}/play_games.json{extra}, {SOLO_SHARED}")
    icons = f"res://{SOLO_DIR}/{gid}/launcher"
    sets = {
        "name": f'"{v["preset"]}"',
        "custom_features": f'"play,solo,solo_{gid}"',
        "export_filter": '"resources"',
        "include_filter": f'"{include}"',
        "exclude_filter": f'"{SOLO_EXCLUDE}"',
        "export_path": f'"builds/solo/{gid}/{v["aab"]}.aab"',
        "version/code": str(v["version_code"]),
        "version/name": f'"{v["version_name"]}"',
        "package/unique_name": f'"{v["package"]}"',
        "package/name": f'"{v["title"]}"',
        "launcher_icons/main_192x192": f'"{icons}/main_192.png"',
        "launcher_icons/adaptive_foreground_432x432": f'"{icons}/adaptive_foreground_432.png"',
        "launcher_icons/adaptive_background_432x432": f'"{icons}/adaptive_background_432.png"',
        "launcher_icons/adaptive_monochrome_432x432": '""',
    }
    for key, val in sets.items():
        body, n = re.subn(rf"(?m)^{re.escape(key)}=.*$", lambda _m: f"{key}={val}", body, count=1)
        if n != 1:
            raise ToolError(f"standalone preset: no {key} line in the Play preset")
    if not re.search(r"(?m)^export_files=", body):
        body = re.sub(r'(?m)^(export_filter="resources")$', r"\1\nexport_files=PackedStringArray()", body, count=1)
    # Only the permissions this app uses (Play: no unused permissions).
    body = re.sub(r"(?m)^(permissions/[a-z_0-9]+)=true$", r"\1=false", body)
    for perm in v["permissions"]:
        body, n = re.subn(rf"(?m)^permissions/{perm}=false$", f"permissions/{perm}=true", body)
        if n != 1:
            raise ToolError(f"standalone preset: unknown permission {perm}")
    return body


def lint_solo() -> list[str]:
    """config.gd SOLO (what the app reads) and STANDALONE (what the build uses) must agree,
    and the app must have its launcher icons and its main-scene line."""
    errors = []
    sdk = {re.search(r"play-services-games-v2:([0-9.]+)", (ROOT / f).read_text(encoding="utf-8")).group(1)
           for f in ("addons/viral_play_games/export_plugin.gd", "tools/play_games_plugin/build.gradle")}
    if len(sdk) != 1:
        errors.append(f"Play Games SDK version differs between the plugin and its export script: {sorted(sdk)}")
    cfg = (ROOT / "scripts/common/config.gd").read_text(encoding="utf-8")
    proj = (ROOT / "project.godot").read_text(encoding="utf-8")
    for gid, v in STANDALONE.items():
        m = re.search(rf'(?m)^\t"{gid}": \{{(.*)\}},$', cfg)
        if not m:
            errors.append(f"standalone {gid}: no entry in config.gd SOLO")
            continue
        for key in ("package", "title", "product"):
            if f'"{key}": "{v[key]}"' not in m.group(1):
                errors.append(f"standalone {gid}: config.gd SOLO {key} differs from hub.py STANDALONE ({v[key]})")
        if f'"free_levels": {v["free_levels"]}' not in m.group(1):
            errors.append(f"standalone {gid}: config.gd SOLO free_levels differs from hub.py STANDALONE")
        if f'"version": "{v["version_name"]}", "build": {v["version_code"]},' not in m.group(1):
            errors.append(f"standalone {gid}: config.gd SOLO version / build differ from hub.py STANDALONE ({v['version_name']} / {v['version_code']})")
        if not re.search(r'"review": "[0-9a-f]{64}"', m.group(1)):
            errors.append(f"standalone {gid}: config.gd SOLO needs \"review\" (the reviewer code's SHA-256; python tools/solo_review.py {gid})")
        if f"run/main_scene.solo_{gid}=" not in proj:
            errors.append(f"standalone {gid}: project.godot needs run/main_scene.solo_{gid}")
        for icon in ("main_192.png", "adaptive_foreground_432.png", "adaptive_background_432.png"):
            if not (ROOT / SOLO_DIR / gid / "launcher" / icon).is_file():
                errors.append(f"standalone {gid}: {SOLO_DIR}/{gid}/launcher/{icon} missing")
        # Google Play Games (owner 2026-12-25): the file is there, and an id means every achievement has one.
        pg_file = ROOT / SOLO_DIR / gid / "play_games.json"
        if pg_file.is_file():
            pg = json.loads(pg_file.read_text(encoding="utf-8"))
            listed = ROOT / "docs/standalone" / gid / "play_games/achievements.json"
            badges = {r["badge"] for r in json.loads(listed.read_text(encoding="utf-8"))} if listed.is_file() else set()
            if pg.get("project_id") and (not badges or set(pg.get("achievements", {})) != badges):
                errors.append(f"standalone {gid}: play_games.json has a project id but not every achievement's id (python tools/play_achievements.py ids {gid} <xml>)")
        if len(v["product"]) > 40 or not re.match(r"^[a-z][a-z0-9_.]*$", v["product"]):
            errors.append(f"standalone {gid}: product id {v['product']!r} is not a valid Play product id")
    return errors


def render_presets(ids: list[str]) -> str:
    """export_presets.cfg with every pack preset regenerated from `ids`, the
    Android preset's version fields synced to version.gd, and the app name
    every platform shows synced to Brand.NAME (package ids never change)."""
    version, build = read_version()
    brand = read_brand()
    presets = split_presets(PRESETS.read_text(encoding="utf-8"))
    base = [p for p in presets if not is_pack_preset(p) and p["name"] not in solo_preset_names()]
    old_names = {Path(p["export_path"]).stem: p["name"] for p in presets if is_pack_preset(p)}
    # Standalone apps: rewritten from the Play preset on every sync, after the hand-made presets.
    play = next((p for p in base if p["name"] == PLAY_PRESET), None)
    if play is None:
        raise ToolError(f"export_presets.cfg has no {PLAY_PRESET} preset")
    for gid in STANDALONE:
        base.append({"name": STANDALONE[gid]["preset"], "body": play["body"], "solo": gid})

    chunks = []
    # for i, p in enumerate(base):
    # 2026-12-23: numbered by what is written (the core preset is skipped here and
    # rewritten below, so a preset after it must not take its number).
    for p in base:
        i = len(chunks)
        body = re.sub(r"(?m)^\[preset\.\d+\]", f"[preset.{i}]", p["body"])
        body = re.sub(r"(?m)^\[preset\.\d+\.options\]", f"[preset.{i}.options]", body)
        if p.get("solo"):
            chunks.append(solo_preset_body(body, p["solo"]))
            continue
        if p["name"] in (ANDROID_PRESET, PLAY_PRESET):
            body = re.sub(r"(?m)^version/code=.*$", f"version/code={build}", body)
            body = re.sub(r'(?m)^version/name=.*$', f'version/name="{version}"', body)
            # The bundled manifest.json is the offline fallback catalog.
            # body = re.sub(r'(?m)^include_filter=.*$', 'include_filter="manifest.json"', body)
            # 2026-12-23: plus the layout file (banner, Home rows, categories), same fallback role.
            body = re.sub(r'(?m)^include_filter=.*$', 'include_filter="manifest.json, hub_layout.json"', body)
        # The name players see: Android's app label, Windows' product name.
        suffix = {"PadLabDev": " Pad Lab", "TurnedDev": " Turned Dev", "PadGamesDev": " Pad Games"}.get(p["name"], " Dev" if p["name"].endswith("Dev") else "")
        body = re.sub(r'(?m)^package/name=.*$', f'package/name="{brand}{suffix}"', body)
        body = re.sub(r'(?m)^application/product_name=.*$', f'application/product_name="{brand}"', body)
        if 'platform="Windows Desktop"' in body:
            body = windows_app_fields(body, version, build, brand)
        if 'export_filter="exclude_selected_resources"' in body or 'export_filter="all_resources"' in body:
            # Standalone apps' launcher icons are read at export time; no app packs them.
            body = re.sub(r'(?m)^exclude_filter="(.*)"$',
                          lambda m: m.group(0) if f"{SOLO_DIR}/*" in m.group(1)
                          else f'exclude_filter="{m.group(1) + ", " if m.group(1) else ""}{SOLO_DIR}/*"', body, count=1)
        body = re.sub(r'(?m)^exclude_filter="(.*)"$', lambda m: sprite_exclude(m.group(1), body, ids), body, count=1)
        if p["name"] == CORE_PRESET:
            continue   # regenerated below, with today's file list
        chunks.append(body)
    chunks.append(core_preset_text(len(chunks)))
    # Existing presets keep their order (stable diffs); new games go last.
    ordered = [gid for gid in old_names if gid in ids] + [gid for gid in ids if gid not in old_names]
    first_pack = len(chunks)
    for j, gid in enumerate(ordered):
        # chunks.append(pack_preset_text(len(base) + j, old_names.get(gid, camel(gid) + "Pack"), gid))
        chunks.append(pack_preset_text(first_pack + j, old_names.get(gid, camel(gid) + "Pack"), gid))
    return "\n".join(chunks)


# ---------------------------------------------------------------- core pack

# The hub's shared code as a downloadable pack (owner 2026-12-23, docs/claude/core-pack.md):
# scripts/common/boot.gd mounts it over the app's own copy at start, so a hub or shared-system
# change no longer needs a new APK. `export-core` builds it and writes the manifest entry,
# `publish-core` uploads it. A core pack can't change what only an APK carries, so it is tied
# to the app build it was made for (tools/core_base.json, written by bump-app).
CORE_PRESET = "CorePack"
CORE_OUT = ROOT / "builds/core"
CORE_BASE = ROOT / "tools/core_base.json"
CORE_DIRS = ("scripts/common", "scripts/hub", "scripts/account")
CORE_SCENES = "scenes/hub"
CORE_NEVER = ("scripts/common/boot.gd", "scripts/common/version.gd")   # the app's own, always
# Same rule as scripts/common/core_update.gd (KEEP_DIRS / NEVER), which strips the rest on the phone.
CORE_KEEP = ("scripts/common/", "scripts/hub/", "scripts/account/", "scenes/hub/", ".godot/exported/")
CORE_NEVER_PACKED = ("scripts/common/boot.", "scripts/common/version.")
CORE_EXCLUDE = ("assets/*, media/*, games/*, scenes/games/*, scripts/games/*, addons/*, tools/*, docs/*, "
                "reference/*, builds/*")


def core_files() -> list[str]:
    files = []
    for d in CORE_DIRS:
        files += sorted(str(f.relative_to(ROOT)).replace("\\", "/") for f in (ROOT / d).rglob("*.gd"))
    files += sorted(str(f.relative_to(ROOT)).replace("\\", "/") for f in (ROOT / CORE_SCENES).glob("*.tscn"))
    return [f for f in files if f not in CORE_NEVER]


def core_preset_text(index: int) -> str:
    listed = ", ".join(f'"res://{f}"' for f in core_files())
    return f'''[preset.{index}]

name="{CORE_PRESET}"
platform="Windows Desktop"
runnable=false
advanced_options=false
dedicated_server=false
custom_features="game_pack"
export_filter="resources"
export_files=PackedStringArray({listed})
include_filter=""
exclude_filter="{CORE_EXCLUDE}"
export_path="builds/core/core.pck"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.{index}.options]

custom_template/debug=""
custom_template/release=""
binary_format/architecture="x86_64"
'''


def read_core() -> int:
    m = re.search(r"^const CORE := (\d+)", VERSION_GD.read_text(encoding="utf-8"), re.M)
    if not m:
        raise ToolError(f"couldn't find CORE in {VERSION_GD}")
    return int(m.group(1))


def core_entries(m: dict) -> list[dict]:
    raw = m.get("core")
    if isinstance(raw, dict):
        return [raw]
    return [e for e in raw if isinstance(e, dict)] if isinstance(raw, list) else []


def core_fingerprint() -> dict:
    """What a core pack can't change: project.godot (minus the version line) and the named
    classes of the shared code (Godot reads both once, from the APK)."""
    import hashlib
    project = re.sub(r"(?m)^config/version=.*\n", "", (ROOT / "project.godot").read_text(encoding="utf-8"))
    classes = {}
    for f in core_files() + list(CORE_NEVER):
        cm = re.search(r"(?m)^class_name\s+(\w+)", (ROOT / f).read_text(encoding="utf-8"))
        if cm:
            classes[cm.group(1)] = f
    return {"project": hashlib.sha256(project.encode("utf-8")).hexdigest(), "classes": classes}


def write_core_base() -> None:
    _, build = read_version()
    data = {"_readme": "The app build core packs are made for (hub.py bump-app writes this; export-core compares).",
            "build": build, **core_fingerprint()}
    CORE_BASE.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


def core_base_problems() -> list[str]:
    """Why the working tree can't ship as a core pack for the last app build ([] = it can)."""
    if not CORE_BASE.is_file():
        return [f"{CORE_BASE.relative_to(ROOT)} missing -- it is written by bump-app"]
    base = json.loads(CORE_BASE.read_text(encoding="utf-8"))
    now = core_fingerprint()
    out = []
    if base.get("project") != now["project"]:
        out.append("project.godot changed since the last app build (autoloads, input map, settings): that needs an app release")
    for name, path in now["classes"].items():
        if base.get("classes", {}).get(name) != path:
            out.append(f"class_name {name} ({path}) is new or moved since the last app build: "
                       "the app's class list can't change in a pack -- load it by path (preload) instead")
    return out


def pck_entries(path: Path) -> list[tuple[str, int]]:
    """[(path, size)] of a Godot 4.4+ pack (format 3/4, directory at the end)."""
    import struct
    with open(path, "rb") as f:
        if f.read(4) != b"GDPC":
            raise ToolError(f"{path.name} is not a pack")
        fmt = struct.unpack("<I", f.read(4))[0]
        f.read(12)
        flags = struct.unpack("<I", f.read(4))[0]
        f.read(8)
        dir_offset = struct.unpack("<Q", f.read(8))[0]
        if fmt < 3 or fmt > 4 or flags & 1:
            raise ToolError(f"{path.name}: unsupported pack (format {fmt}, flags {flags})")
        f.seek(dir_offset)
        out = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = struct.unpack("<I", f.read(4))[0]
            name = f.read(n).split(b"\0")[0].decode("utf-8")
            f.read(8)
            size = struct.unpack("<Q", f.read(8))[0]
            f.read(20)
            out.append((name, size))
        return out


def core_keeps(path: str) -> bool:
    return not path.startswith(CORE_NEVER_PACKED) and path.startswith(CORE_KEEP)


def lint_core(m: dict) -> list[str]:
    """Boot is the first autoload; manifest "core" entries are well formed and never go back."""
    errors = []
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    auto = re.search(r"(?ms)^\[autoload\]\s*\n(.*?)(?=^\[)", project)
    first = re.search(r"(?m)^(\w+)=", auto.group(1)) if auto else None
    if not first or first.group(1) != "Boot":
        errors.append("project.godot: Boot must be the FIRST autoload (it mounts the core pack before the others load)")
    for name, path in (("KEEP_DIRS", CORE_KEEP), ("NEVER", CORE_NEVER_PACKED)):
        gd = re.search(rf"(?m)^const {name} := \[(.*)\]", (ROOT / "scripts/common/core_update.gd").read_text(encoding="utf-8"))
        if not gd or tuple(re.findall(r'"([^"]+)"', gd.group(1))) != path:
            errors.append(f"scripts/common/core_update.gd {name} and hub.py's core rule differ")
    seen = set()
    for e in core_entries(m):
        v = e.get("version")
        if not isinstance(v, int) or v < 2 or v in seen:
            errors.append(f"manifest core: \"version\" must be a whole number above 1, each once ({v!r})")
        seen.add(v)
        if not str(e.get("url", "")).startswith("https://") or not re.fullmatch(r"[0-9a-f]{64}", str(e.get("sha256", ""))) \
                or not isinstance(e.get("size"), int) or e["size"] <= 0:
            errors.append(f"manifest core {v}: needs an https \"url\", a 64-character \"sha256\" and a \"size\"")
        if not isinstance(e.get("min_build"), int) or e["min_build"] < 77:
            errors.append(f"manifest core {v}: \"min_build\" must name the app build it was made for (77 or later)")
    if "core" in m and not isinstance(m["core"], (dict, list)):
        errors.append('manifest "core" must be an entry or a list of entries')
    return errors


def cmd_export_core(args) -> None:
    """Builds builds/core/core-v<N>.pck from the working tree and writes its manifest entry
    (testers only unless --everyone). Upload with publish-core, then commit + push manifest.json."""
    problems = core_base_problems()
    if problems:
        for line in problems:
            print(f"  {line}")
        raise ToolError("this code can't ship as a core pack: it needs an app release")
    cmd_sync()
    m = load_manifest()
    base = json.loads(CORE_BASE.read_text(encoding="utf-8"))
    version = max([read_core()] + [int(e.get("version", 0)) for e in core_entries(m)]) + 1
    CORE_OUT.mkdir(parents=True, exist_ok=True)
    raw = CORE_OUT / "core.pck"
    code, log = run_godot("--export-pack", CORE_PRESET, str(raw), timeout=900)
    if code != 0 or not raw.is_file():
        print(log)
        raise ToolError("core pack export failed")
    entries = pck_entries(raw)
    kept = [(p, s) for p, s in entries if core_keeps(p)]
    stray = [(p, s) for p, s in entries if not core_keeps(p)]
    missing = [f for f in core_files() if f.endswith(".gd") and not any(p in (f + "c", f) for p, _ in kept)]
    if missing:
        raise ToolError(f"core pack lacks {len(missing)} script(s), e.g. {missing[0]}")
    big = [p for p, s in stray if s > 200_000]
    if big:
        raise ToolError(f"core pack drags in large files it will not use, e.g. {big[0]} -- add them to CORE_EXCLUDE")
    import hashlib
    out = CORE_OUT / f"core-v{version}.pck"
    shutil.copyfile(raw, out)
    cfg = read_config()
    entry = {"version": version,
             "url": f"https://github.com/{cfg['GITHUB_OWNER']}/{cfg['GITHUB_REPO']}/releases/download/{cfg['PACK_RELEASE_TAG']}/{out.name}",
             "sha256": hashlib.sha256(out.read_bytes()).hexdigest(), "size": out.stat().st_size,
             "min_build": int(base["build"]), "max_build": int(base["build"]) if args.only_this_build else 0,
             "testers": not args.everyone}
    # One entry per app build: a new pack for the same build replaces the older one.
    others = [e for e in core_entries(m) if int(e.get("min_build", 0)) != entry["min_build"]]
    m["core"] = others + [entry]
    save_manifest(m)
    print(f"  {out.relative_to(ROOT)}: core {version} for app build {entry['min_build']}+, {entry['size']:,} bytes, "
          f"{len(kept)} files kept, {len(stray)} stripped on the phone ({'testers only' if entry['testers'] else 'EVERYONE'})")
    print("  next: publish-core, then commit + push manifest.json (committed last)")


def cmd_publish_core(args) -> None:
    m = load_manifest()
    tag = read_config()["PACK_RELEASE_TAG"]
    files = []
    for e in core_entries(m):
        f = CORE_OUT / str(e.get("url", "")).rsplit("/", 1)[-1]
        if f.is_file():
            import hashlib
            if hashlib.sha256(f.read_bytes()).hexdigest() != e.get("sha256"):
                raise ToolError(f"{f.name} is not the file the manifest names (sha256 differs) -- run export-core again")
            files.append(str(f))
    if not files:
        raise ToolError("no built core pack matches the manifest -- run export-core first")
    # Never --clobber: a core file's name carries its version, and a phone may be reading it.
    subprocess.run([gh(), "release", "upload", tag, *files], cwd=ROOT, check=True)
    print("  uploaded. Remember: commit + push manifest.json so apps see it.")


def cmd_core_release(args) -> None:
    """Opens the newest core pack to everyone (it was testers only): edits the manifest entry."""
    m = load_manifest()
    entries = core_entries(m)
    if not entries:
        raise ToolError("the manifest has no core pack")
    newest = max(entries, key=lambda e: int(e.get("version", 0)))
    newest["testers"] = False
    m["core"] = entries
    save_manifest(m)
    print(f"  core {newest['version']} is for everyone once manifest.json is pushed")


# ---------------------------------------------------------------- layout file

HUB_LAYOUT = ROOT / "hub_layout.json"
LAYOUT_ROWS = ("new", "updated", "favorites", "categories")


def load_layout() -> dict | None:
    if not HUB_LAYOUT.is_file():
        return None
    try:
        data = json.loads(HUB_LAYOUT.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        raise ToolError(f"hub_layout.json is not valid JSON: {e}") from e
    return data if isinstance(data, dict) else {}


def layout_category_ids() -> list[str]:
    """Categories the layout file adds to scripts/hub/categories.gd's list."""
    lay = load_layout() or {}
    cats = lay.get("categories") if isinstance(lay.get("categories"), list) else []
    return [c["id"] for c in cats if isinstance(c, dict) and isinstance(c.get("id"), str)]


def lint_hub_layout(m: dict) -> tuple[list[str], list[str]]:
    """hub_layout.json (scripts/common/hub_layout.gd, STANDARDS §2): real live games, EN + ES
    titles, real dates, no game in development outside In development."""
    errors, warnings = [], []
    lay = load_layout()
    if lay is None:
        return ["hub_layout.json is missing (the app bundles it as its fallback)"], []
    if lay.get("format") != 1:
        return ['hub_layout.json: "format" must be 1'], []
    live, dev = set(), set()
    for cat in m.get("categories", []):
        for g in cat.get("games", []):
            if g.get("id") and not cat.get("archived") and not g.get("archived"):
                live.add(g["id"])
                if g.get("category") == "dev":
                    dev.add(g["id"])
    app_ids = re.findall(r'\{"id": "([a-z_]+)"', CATEGORIES_GD.read_text(encoding="utf-8"))
    icons = {f.stem for f in (MEDIA / "hub" / "icons").glob("*.svg")}

    def game_ok(gid, where: str) -> None:
        if gid not in live:
            errors.append(f"hub_layout.json {where}: {gid!r} isn't a live game")
        elif gid in dev:
            errors.append(f"hub_layout.json {where}: {gid!r} is in development -- it shows only under In development (STANDARDS §2)")

    def dates_ok(e: dict, where: str) -> None:
        for k in ("from", "until"):
            if k in e and not _valid_date(e[k]):
                errors.append(f"hub_layout.json {where}: \"{k}\" must be a date YYYY-MM-DD, not {e[k]!r}")
        if _valid_date(e.get("from")) and _valid_date(e.get("until")) and e["from"] > e["until"]:
            errors.append(f"hub_layout.json {where}: \"from\" is after \"until\"")

    for i, e in enumerate(lay.get("banner", []) if isinstance(lay.get("banner", []), list) else [None]):
        if isinstance(e, str):
            game_ok(e, "banner")
        elif isinstance(e, dict) and isinstance(e.get("id"), str):
            game_ok(e["id"], "banner")
            dates_ok(e, f"banner {e['id']}")
            if bool(e.get("tag")) != bool(e.get("tag_es")):
                errors.append(f"hub_layout.json banner {e['id']}: \"tag\" needs \"tag_es\" too (EN + ES)")
        else:
            errors.append(f"hub_layout.json banner entry {i + 1}: a game id, or {{\"id\": ...}}")
    for gid in lay.get("starter", []):
        game_ok(gid, "starter")
    cat_ids = app_ids + [c for c in layout_category_ids() if c not in app_ids]
    seen_rows = set()
    for i, row in enumerate(lay.get("home", [])):
        if isinstance(row, str):
            if row not in LAYOUT_ROWS and not (row.startswith("category:") and row[9:] in cat_ids):
                errors.append(f"hub_layout.json home: {row!r} isn't a row ({', '.join(LAYOUT_ROWS)}, category:<id>, or a row object)")
            continue
        if not isinstance(row, dict) or not ID_RE.match(str(row.get("id", ""))):
            errors.append(f"hub_layout.json home entry {i + 1}: a row needs an \"id\" (lowercase)")
            continue
        where = f"home row {row['id']}"
        if row["id"] in seen_rows:
            errors.append(f"hub_layout.json {where}: listed twice")
        seen_rows.add(row["id"])
        if not row.get("title") or not row.get("title_es"):
            errors.append(f"hub_layout.json {where}: needs \"title\" and \"title_es\" (EN + ES)")
        games = row.get("games", [])
        if not games and not row.get("tag"):
            errors.append(f"hub_layout.json {where}: needs \"games\" or a \"tag\"")
        for gid in games:
            game_ok(gid, where)
        if row.get("tag") and not TAG_RE.match(str(row["tag"])):
            errors.append(f"hub_layout.json {where}: \"tag\" must be one lowercase tag")
        dates_ok(row, where)
    if lay.get("category_order", "alpha") not in ("alpha", "listed"):
        errors.append('hub_layout.json: "category_order" is "alpha" or "listed"')
    for c in lay.get("categories", []):
        cid = c.get("id") if isinstance(c, dict) else None
        if not isinstance(cid, str) or not ID_RE.match(cid):
            errors.append("hub_layout.json categories: each needs an \"id\" (lowercase)")
            continue
        if cid not in app_ids and not (c.get("en") and c.get("es")):
            errors.append(f"hub_layout.json category {cid}: a new category needs \"en\" and \"es\" labels")
        if bool(c.get("en")) != bool(c.get("es")) and cid in app_ids:
            errors.append(f"hub_layout.json category {cid}: change \"en\" and \"es\" together")
        if "icon" in c and c["icon"] not in icons:
            errors.append(f"hub_layout.json category {cid}: icon {c['icon']!r} isn't in media/hub/icons (a new icon needs an app release or a core pack)")
        if "art" in c and c["art"] not in app_ids:
            errors.append(f"hub_layout.json category {cid}: \"art\" names the built-in category whose pictures it borrows")
        if cid == "dev" and c.get("hidden"):
            errors.append("hub_layout.json: In development can't be hidden")
        for gid in c.get("first", []):
            if gid not in live:
                errors.append(f"hub_layout.json category {cid} first: {gid!r} isn't a live game")
    for gid, cats in (lay.get("also_in") or {}).items():
        game_ok(gid, "also_in")
        for cid in cats if isinstance(cats, list) else [None]:
            if cid not in cat_ids or cid == "dev":
                errors.append(f"hub_layout.json also_in {gid}: {cid!r} isn't a category a game can be added to")
    # Apps from before the layout file read the manifest's own lists: keep them the same.
    today = date.today().isoformat()
    def on_today(e) -> bool:
        return isinstance(e, str) or ((not e.get("from") or e["from"] <= today) and (not e.get("until") or today <= e["until"]))
    banner = [e if isinstance(e, str) else e.get("id") for e in lay.get("banner", []) if isinstance(e, (str, dict)) and on_today(e)]
    if "banner" in lay and m.get("featured") != banner:
        warnings.append("manifest \"featured\" differs from hub_layout.json's banner (older apps read the manifest) -- run sync")
    if "starter" in lay and m.get("starter") != lay["starter"]:
        warnings.append("manifest \"starter\" differs from hub_layout.json's (older apps read the manifest) -- run sync")
    return errors, warnings


def sync_layout_into_manifest(m: dict) -> None:
    """Older apps read "featured" / "starter" from the manifest: copy today's from the layout file."""
    lay = load_layout()
    if not lay:
        return
    today = date.today().isoformat()
    if isinstance(lay.get("banner"), list):
        ids = []
        for e in lay["banner"]:
            if isinstance(e, str):
                ids.append(e)
            elif isinstance(e, dict) and (not e.get("from") or e["from"] <= today) and (not e.get("until") or today <= e["until"]):
                ids.append(e.get("id"))
        if m.get("featured") != ids:
            m["featured"] = ids
            print("  manifest featured <- hub_layout.json banner")
    if isinstance(lay.get("starter"), list) and m.get("starter") != lay["starter"]:
        m["starter"] = lay["starter"]
        print("  manifest starter <- hub_layout.json")


# ---------------------------------------------------------------- home kit

# Every game that uses the Home screen kit carries its own copy of it
# (scripts/games/<id>/home_kit.gd), so its pack runs on any app version.
# The template is the only one ever edited; `sync` copies it out.
HOME_KIT = TEMPLATES / "home_kit.gd"
# The shared sound library's player works the same way (sound_lib.gd), and so
# does the shared sprite library's loader (sprite_lib.gd).
SOUND_LIB = TEMPLATES / "sound_lib.gd"
SPRITE_LIB = TEMPLATES / "sprite_lib.gd"
# Landing styles (round floating buttons...) and the effects they use: copied only to the games
# that name them (docs/claude/landing-styles.md). Order matters: fx_lib is found through
# landing_styles.gd, which sync writes first.
LANDING_STYLES = TEMPLATES / "landing_styles.gd"
FX_LIB = TEMPLATES / "fx_lib.gd"
# The six MENU_STYLES.md layouts (docs/MENU_STYLES.md): self-contained, copied the same way.
MENU_STYLES = TEMPLATES / "menu_styles.gd"
# The shared terrain generator (rolling height fields: Thrust, Wolf Pack): copied the same way.
TERRAIN_GEN = TEMPLATES / "terrain_gen.gd"
# The carousel-standard menu base (docs/claude/menu-carousel.md): copied the same way.
MENU_CAROUSEL = TEMPLATES / "menu_carousel.gd"
# The dice kit (Dec-2026 audit): one shaded, tumbling die for every dice game; copied the same way.
DICE_KIT = TEMPLATES / "dice_kit.gd"
# Card backs (tier perks 2026-12-24): the subscriber looks of every card game; copied the same way.
CARD_BACKS = TEMPLATES / "card_backs.gd"
# Daily chips (owner 2026-12-24): the one-a-day stack of Blackjack and Poker; copied the same way.
DAILY_CHIPS = TEMPLATES / "daily_chips.gd"
#KITS = (HOME_KIT, SOUND_LIB, SPRITE_LIB, LANDING_STYLES, FX_LIB, MENU_STYLES, TERRAIN_GEN, MENU_CAROUSEL)
# Subscriber backgrounds, focus pause, wide layout for puzzle / board / word games (tier perks, 2026-12-25).
GAME_EXTRAS = TEMPLATES / "game_extras.gd"
# A 3D world on the screen without a freeze on a first start (2026-12-31): copied the same way.
WARM_START = TEMPLATES / "warm_start.gd"
KITS = (HOME_KIT, SOUND_LIB, SPRITE_LIB, LANDING_STYLES, FX_LIB, MENU_STYLES, TERRAIN_GEN, MENU_CAROUSEL, DICE_KIT, CARD_BACKS, DAILY_CHIPS, GAME_EXTRAS, WARM_START)


def home_kit_users(ids: list[str], kit_file: Path = HOME_KIT) -> list[str]:
    users = []
    for gid in ids:
        if _kit_users_seen is not None and (gid, kit_file) in _kit_users_seen:
            users += [gid] if _kit_users_seen[gid, kit_file] else []
            continue
        game_dir = ROOT / "scripts/games" / gid
        # home_kit.gd and fx_lib.gd name landing_styles.gd in their headers: that is not a game using it.
        skip = {kit_file.name} | ({HOME_KIT.name, "fx_lib.gd"} if kit_file == LANDING_STYLES else set())
        uses = any(kit_file.name in f.read_text(encoding="utf-8")
                   for f in game_dir.glob("*.gd") if f.name not in skip)
        if _kit_users_seen is not None:
            _kit_users_seen[gid, kit_file] = uses
        if uses:
            users.append(gid)
    return users


def stale_home_kits(ids: list[str], kit_file: Path = HOME_KIT) -> list[Path]:
    want = kit_file.read_text(encoding="utf-8")
    stale = []
    for gid in home_kit_users(ids, kit_file):
        kit = ROOT / "scripts/games" / gid / kit_file.name
        if not kit.is_file() or kit.read_text(encoding="utf-8") != want:
            stale.append(kit)
    return stale


def sync_home_kits(ids: list[str]) -> None:
    for kit_file in KITS:
        text = kit_file.read_text(encoding="utf-8")
        for kit in stale_home_kits(ids, kit_file):
            kit.write_text(text, encoding="utf-8", newline="\n")
            print(f"  {kit.relative_to(ROOT)} updated from the template")


# ---------------------------------------------------------------- sound library

# The shared sound library (STANDARDS §10): media/common/sfx/<set>/<name>.ogg,
# filled by tools/sfx_import.py. Not in the APK: each game's pack carries the
# files of the sound ids its scripts name, so they play on every app version.
SFX_LIB = MEDIA / "common" / "sfx"
SOUND_ID_RE = re.compile(r'"([a-z0-9_]+)/([a-z0-9_]+)"')


def sound_takes(sound_id: str) -> list[str]:
    """The library files of one sound id, as repo-relative paths ([] = unknown)."""
    set_name, name = sound_id.split("/")
    folder = SFX_LIB / set_name
    if (folder / f"{name}.ogg").is_file():
        return [f"media/common/sfx/{set_name}/{name}.ogg"]
    takes, n = [], 1
    while (folder / f"{name}_{n}.ogg").is_file():
        takes.append(f"media/common/sfx/{set_name}/{name}_{n}.ogg")
        n += 1
    return takes


def game_sounds(gid: str) -> tuple[list[str], list[str]]:
    """(library files a game's pack carries, ids it names that the library lacks).
    Only games that use sound_lib.gd; ids are "<set>/<name>" string literals
    whose <set> is a library folder. A game's data-only sets
    (games/<id>/sets/*/set.json, Chess 3D) name sounds the same way."""
    if not SFX_LIB.is_dir() or gid not in home_kit_users([gid], SOUND_LIB):
        return [], []
    sets = {p.name for p in SFX_LIB.iterdir() if p.is_dir()}
    files: list[str] = []
    missing: list[str] = []
    for f in sorted((ROOT / "scripts/games" / gid).glob("*.gd")) + sorted((ROOT / "games" / gid).glob("sets/*/set.json")):
        if f.name == SOUND_LIB.name:
            continue
        for set_name, name in SOUND_ID_RE.findall(f.read_text(encoding="utf-8")):
            if set_name not in sets:
                continue
            takes = sound_takes(f"{set_name}/{name}")
            if not takes and f"{set_name}/{name}" not in missing:
                missing.append(f"{set_name}/{name}")
            files += [t for t in takes if t not in files]
    return files, missing


# ---------------------------------------------------------------- sprite library

# The shared sprite library (STANDARDS §10): media/common/sprites/<set>/<name>.png
# or a numbered series <name>_0.png / _1.png..., filled by tools/sprite_import.py
# (catalog docs/claude/sprite-library.md). Same deal as the sound library: not
# in the APK; each game's pack carries the files of the sprite ids its scripts
# name. The all-games builds (Web, WindowsTest) leave out the sets no game uses.
SPRITE_DIR = MEDIA / "common" / "sprites"


def sprite_files(sprite_id: str) -> list[str]:
    """The library files of one sprite id, as repo-relative paths ([] = unknown)."""
    set_name, name = sprite_id.split("/")
    folder = SPRITE_DIR / set_name
    if (folder / f"{name}.png").is_file():
        return [f"media/common/sprites/{set_name}/{name}.png"]
    for start in (0, 1):
        files, n = [], start
        while (folder / f"{name}_{n}.png").is_file():
            files.append(f"media/common/sprites/{set_name}/{name}_{n}.png")
            n += 1
        if files:
            return files
    return []


def game_sprites(gid: str) -> tuple[list[str], list[str]]:
    """(library files a game's pack carries, ids it names that the library lacks).
    Only games that use sprite_lib.gd; ids are "<set>/<name>" string literals
    whose <set> is a library folder."""
    if not SPRITE_DIR.is_dir() or gid not in home_kit_users([gid], SPRITE_LIB):
        return [], []
    sets = {p.name for p in SPRITE_DIR.iterdir() if p.is_dir()}
    files: list[str] = []
    missing: list[str] = []
    for f in sorted((ROOT / "scripts/games" / gid).glob("*.gd")):
        if f.name in (SPRITE_LIB.name, SOUND_LIB.name):
            continue
        for set_name, name in SOUND_ID_RE.findall(f.read_text(encoding="utf-8")):
            if set_name not in sets:
                continue
            found = sprite_files(f"{set_name}/{name}")
            if not found and f"{set_name}/{name}" not in missing:
                missing.append(f"{set_name}/{name}")
            files += [t for t in found if t not in files]
    return files, missing


def sprite_exclude(current: str, body: str, ids: list[str]) -> str:
    """A non-pack preset's exclude_filter with its sprite-library part redone:
    APK-style presets (exclude_selected_resources) leave the whole library out;
    all-games presets (all_resources) leave out every set no game uses."""
    parts = [p.strip() for p in current.split(",") if p.strip() and not p.strip().startswith("media/common/sprites/")]
    if SPRITE_DIR.is_dir():
        if 'export_filter="all_resources"' in body:
            used = {f.split("/")[3] for gid in ids for f in game_sprites(gid)[0]}
            parts += [f"media/common/sprites/{p.name}/*" for p in sorted(SPRITE_DIR.iterdir())
                      if p.is_dir() and p.name not in used]
        else:
            parts.append("media/common/sprites/*")
    return f'exclude_filter="{", ".join(parts)}"'


# ---------------------------------------------------------------- validation

def validate() -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    m = load_manifest()
    cats = m.get("categories")
    games = m.get("games")
    if not isinstance(cats, list) or not cats:
        errors.append('manifest.json: "categories" must be a non-empty list')
        cats = []
    if not isinstance(games, dict):
        errors.append('manifest.json: "games" must be an object')
        games = {}

    seen: set[str] = set()
    for cat in cats:
        cname = cat.get("name", "?")
        if not cat.get("name") or not cat.get("icon"):
            errors.append(f'category {cname!r}: needs "name" and "icon"')
        for g in cat.get("games", []):
            label = g.get("title", "?")
            if not g.get("title") or not g.get("icon"):
                errors.append(f'{cname} / {label}: needs "title" and "icon"')
            gid = g.get("id")
            if not gid:
                continue
            if not ID_RE.match(gid):
                errors.append(f"{label}: id {gid!r} must be lowercase letters, digits, underscores")
            if gid in seen:
                errors.append(f"{gid}: listed in more than one place")
            seen.add(gid)
            entry = games.get(gid)
            if entry is None:
                errors.append(f'{gid}: in categories but missing from "games" (run sync)')
                continue
            if not isinstance(entry.get("version"), int) or entry["version"] < 1:
                errors.append(f"{gid}: version must be an integer >= 1")
            scene = entry.get("scene", "")
            if not res_to_disk(scene).is_file():
                errors.append(f"{gid}: scene {scene} does not exist")
            if not (ROOT / "scripts/games" / gid).is_dir():
                errors.append(f"{gid}: scripts/games/{gid}/ does not exist")
            if not str(entry.get("url", "")).endswith(f"/{gid}.pck"):
                errors.append(f"{gid}: url should end in /{gid}.pck")
            # Store (ported from branch `store`, 2026-11-19).
            if "free" in g and not isinstance(g["free"], bool):
                errors.append(f'{gid}: "free" must be true or false')
            if g.get("tier", "standalone") != "standalone":
                errors.append(f'{gid}: "tier" can only be "standalone" (a free game has none)')
            if g.get("free") and g.get("tier"):
                errors.append(f'{gid}: "free" and "tier" together -- a standalone-tier game is not free')
            if len(gid) > 40:
                errors.append(f"{gid}: ids longer than 40 letters can't be store products")
    for gid in games:
        if gid not in seen:
            warnings.append(f'{gid}: in "games" but not in any category, so the hub never shows it')

    for kit_file in KITS:
        for kit in stale_home_kits(catalog_ids(m), kit_file):
            errors.append(f"{kit.relative_to(ROOT)} differs from tools/templates/{kit_file.name} -- run sync")
    for gid in catalog_ids(m):
        for sound_id in game_sounds(gid)[1]:
            errors.append(f'{gid}: sound "{sound_id}" is not in the library (docs/claude/sfx-library.md)')
        for sprite_id in game_sprites(gid)[1]:
            errors.append(f'{gid}: sprite "{sprite_id}" is not in the library (docs/claude/sprite-library.md)')
    if SFX_LIB.is_dir() and SPRITE_DIR.is_dir():
        both = {p.name for p in SFX_LIB.iterdir() if p.is_dir()} & {p.name for p in SPRITE_DIR.iterdir() if p.is_dir()}
        for name in sorted(both):
            errors.append(f'"{name}" is both a sound set and a sprite set: ids "{name}/..." would be ambiguous -- rename one')

    current = PRESETS.read_text(encoding="utf-8")
    if render_presets(catalog_ids(m)) != current:
        errors.append("export_presets.cfg is out of date (pack presets, Android version or app name) -- run sync")
    errors += lint_store(m)
    errors += lint_store_items()
    errors += lint_solo()
    errors += lint_credits()
    errors += lint_music(m)
    errors += lint_game_music(m)
    e_ld, w_ld = lint_layout_d(m)
    errors += e_ld
    warnings += w_ld
    e_hl, w_hl = lint_hub_layout(m)
    errors += e_hl
    warnings += w_hl
    errors += lint_core(m)
    errors += lint_hub_name()
    errors += lint_web_threads()
    errors += lint_own_backgrounds(m)
    errors += lint_helps(m)
    errors += lint_landing_names()  # an unknown cfg "landing" must fail, not fall back to the stack
    errors += lint_play_button(catalog_ids(m))  # §9.8a: the Landing PLAY is never a hand-made green pill
    errors += lint_menus(m)
    warnings += lint_menu_layout(m)  # MENU007-010, measured by contact-sheet
    warnings += lint_legal()
    warnings += lint_game_xp(m)  # older games over the cap get trimmed as each is touched
    warnings += lint_level_counts(m)  # STANDARDS §18: fixed as each game is touched
    errors += lint_description_counts(m)  # STANDARDS §18: hub descriptions never state counts
    warnings += lint_board_width()  # STANDARDS §8: fixed as each game is audited
    # Dec-2026 rules audit (tools/hub_lints.py; tests: python tools/test_hub_lints.py).
    sys.path.insert(0, str(ROOT / "tools"))
    import hub_lints
    live = live_ids(m)
    legacy = hub_lints.load_legacy()   # games that broke a rule before its lint existed: warnings until audited

    def old_hits(name: str, found: list[str]) -> list[str]:
        keep, warn, unused = hub_lints.split_legacy(found, legacy.get(name, []), about_game)
        warnings.extend(warn)
        warnings.extend(f"tools/lint_legacy.json \"{name}\": {g} has no hit left -- take it off the list"
                        for g in unused)
        return keep
    errors += old_hits("string_line_breaks", hub_lints.lint_string_line_breaks())   # §12.5 (owner OK 2026-12-19)
    warnings += hub_lints.lint_portrait_wide(live)       # §8.6 (owner OK 2026-12-19): needs a look
    errors += hub_lints.lint_virtual_keyboard()          # §12.6 (owner OK 2026-12-19)
    warnings += hub_lints.lint_camera_fit()              # §8.7 (owner OK 2026-12-19): needs a look
    e_pt, w_pt = hub_lints.lint_painted_titles(live)     # §3.9-§3.10
    errors += old_hits("blank_title", e_pt)
    warnings += w_pt
    errors += hub_lints.lint_owner_art()                 # §9.1 (owner hard rule 2026-12-21)
    errors += old_hits("description_word_counts", hub_lints.lint_description_word_counts(m))  # §18.4: "nine holes"
    e_dl, w_dl = hub_lints.lint_desc_languages(m)        # §11.1
    errors += e_dl
    warnings += w_dl
    master = json.loads(I18N_MASTER.read_text(encoding="utf-8")) if I18N_MASTER.is_file() else {}
    warnings += hub_lints.lint_untranslated(live, _display_literals, master)   # §11.2: the reader guesses, so a look
    errors += hub_lints.lint_raw_files(live, (ROOT / "export_presets.cfg").read_text(encoding="utf-8"))   # a raw data file the PC build would leave out
    e_bx, w_bx = hub_lints.lint_box_reports(live, box_hash)   # §19f, counted by `hub.py boxes <id>`
    errors += e_bx
    warnings += w_bx
    sys.path.insert(0, str(ROOT / "tools"))
    import rating_report
    rating_errors, _flags = rating_report.problems(m)
    errors += ["ratings: " + e for e in rating_errors]
    print(f"  hub rating {rating_report.hub_rating(m)}+ (max age of any game; the Play content-rating answers must match: python tools/rating_report.py)")
    # Play pre-review (build 56): a fixed orientation makes Android imply a REQUIRED
    # android.hardware.screen.<landscape|portrait> feature, restricting installs. Godot 4
    # wants an int here; a string like "portrait" silently parses as 0 = landscape.
    # 6 = sensor; the Orientation autoload locks each screen at runtime.
    pg = (ROOT / "project.godot").read_text(encoding="utf-8")
    om = re.search(r"^window/handheld/orientation=(.*)$", pg, re.M)
    if not om or om.group(1).strip() != "6":
        errors.append("project.godot: window/handheld/orientation must be 6 (sensor) -- "
                      "anything else makes Play require a screen.* feature")
    # The PC build draws with Forward+ (docs/claude/build-ship.md "PC renderer"): Godot 4.7's mobile
    # renderer froze Beached 2 for good on the owner's Intel UHD 600 PC while building shaders.
    if 'renderer/rendering_method.pc_build="forward_plus"' not in pg:
        errors.append('project.godot: renderer/rendering_method.pc_build="forward_plus" is missing (PC build renderer)')
    pm = re.search(r'name="%s"\n(?:.*\n)*?custom_features="([^"]*)"' % PC_PRESET,
                   PRESETS.read_text(encoding="utf-8")) if PRESETS.is_file() else None
    if not pm or "pc_build" not in pm.group(1).split(","):
        errors.append(f'export_presets.cfg: preset {PC_PRESET} needs custom_features "pc_build" (PC build renderer)')
    return errors, warnings


# The store's Play product ids (docs/BILLING.md). Config.gd is the source; this
# copy and supabase/functions/_shared/store.ts must say the same (lint_store).
HUB_PRODUCT = "hub_monthly"
GAME_PRODUCT = "game_%s_monthly"
HUB_PRICE_USD = "4.99"
GAME_PRICE_USD = "1.00"
# One-time items (owner 2026-12-31): bought once, kept, not part of the subscription. A chess set for
# Chess 3D is `chess_set_<set id>`; the set's folder under games/chess_3d/sets/ names the id.
ITEM_PREFIXES = ["chess_set_"]


def lint_store_items() -> list[str]:
    """One-time items agree everywhere: config.gd, the server's copy, and every set that is for sale has
    an id that makes a valid Play product id. The standalone apps' products are known to the server."""
    errors = []
    cfg = CONFIG_GD.read_text(encoding="utf-8")
    want = "const STORE_ITEM_PREFIXES := [%s]" % ", ".join(f'"{p}"' for p in ITEM_PREFIXES)
    if want not in cfg:
        errors.append(f"config.gd STORE_ITEM_PREFIXES differs from tools/hub.py ITEM_PREFIXES ({ITEM_PREFIXES})")
    ts = ROOT / "supabase/functions/_shared/store.ts"
    t = ts.read_text(encoding="utf-8") if ts.is_file() else ""
    if t:
        for p in ITEM_PREFIXES:
            if f"/^{p}[a-z0-9_]{{1,40}}$/" not in t:
                errors.append(f"supabase/functions/_shared/store.ts does not know the one-time items '{p}<id>'")
        for gid, info in STANDALONE.items():
            prod, pkg = str(info.get("product", "")), str(info.get("package", ""))
            if prod and f'{prod}: {{ game: "{gid}", pkg: "{pkg}" }}' not in t:
                errors.append(f"supabase/functions/_shared/store.ts SOLO_PRODUCTS lacks {prod} ({gid}, {pkg}): owning that game would not reach the hub account")
    sets = ROOT / "games/chess_3d/sets"
    if sets.is_dir():
        for f in sorted(sets.glob("*/set.json")):
            try:
                m = json.loads(f.read_text(encoding="utf-8"))
            except ValueError:
                errors.append(f"{f.relative_to(ROOT).as_posix()}: not valid JSON")
                continue
            sid = str(m.get("id", ""))
            unlock = m.get("unlock") if isinstance(m.get("unlock"), list) else []
            for e in unlock:
                if not isinstance(e, dict):
                    continue
                if e.get("type") == "subscriber":
                    errors.append(f"chess set {sid}: the hub subscription opens no set (owner 2026-12-31): remove the 'subscriber' unlock")
                if e.get("type") == "purchase":
                    sku = str(e.get("sku", ITEM_PREFIXES[0] + sid))
                    if not re.fullmatch(r"chess_set_[a-z0-9_]{1,40}", sku):
                        errors.append(f"chess set {sid}: '{sku}' is not a valid product id (chess_set_ + lower-case letters, digits, _)")
    return errors


def lint_store(m: dict) -> list[str]:
    """The manifest's "store" block, and the product ids agreeing everywhere."""
    errors = []
    store = m.get("store", {})
    if not isinstance(store, dict):
        return ['manifest.json: "store" must be an object']
    if store:
        if not isinstance(store.get("enabled", False), bool) or not isinstance(store.get("promos", True), bool):
            errors.append('manifest.json: store "enabled" / "promos" must be true or false')
        if not isinstance(store.get("trial_days", 3), int) or store.get("trial_days", 3) < 1:
            errors.append('manifest.json: store "trial_days" must be a whole number of days')
    cfg = CONFIG_GD.read_text(encoding="utf-8")
    for const, want in [("STORE_HUB_PRODUCT", HUB_PRODUCT), ("STORE_GAME_PRODUCT", GAME_PRODUCT)]:
        if f'const {const} := "{want}"' not in cfg:
            errors.append(f'config.gd {const} differs from tools/hub.py ("{want}") -- keep docs/BILLING.md in step')
    ts = (ROOT / "supabase/functions/_shared/store.ts")
    if ts.is_file():
        t = ts.read_text(encoding="utf-8")
        if f'HUB_PRODUCT = "{HUB_PRODUCT}"' not in t or "_monthly$/" not in t:
            errors.append("supabase/functions/_shared/store.ts product ids differ from config.gd")
    return errors


def lint_legal() -> list[str]:
    """legal/*.md must have every {{PLACEHOLDER}} filled and no [[VERIFICAR/DECIDIR]]
    marker left. Only a warning while drafting; `apk` and `release` refuse to build
    with any (require_legal_clean)."""
    sys.path.insert(0, str(ROOT / "tools"))
    import legal_build
    problems = legal_build.build(write=False)
    for stem in legal_build.DOCS.values():
        for lang in legal_build.LANGS:
            out = legal_build.OUT_MD / f"{stem}.{lang}.md"
            if not out.is_file():
                problems.append(f"{out.relative_to(ROOT)} missing -- run python tools/legal_build.py")
    if not legal_build.OUT_GD.is_file():
        problems.append("scripts/common/legal_text.gd missing -- run python tools/legal_build.py")
    return ["legal: " + p for p in problems]


def require_legal_clean() -> None:
    """Publish builds only: Terms/Privacy must be complete (owner's compliance brief)."""
    problems = lint_legal()
    if problems:
        raise ToolError("legal text is not publishable:\n  " + "\n  ".join(problems))


def shrunk_pictures() -> list[str]:
    """Texture .import files changed for the web build (tools/web_shrink.py: lossy,
    longest side capped). Never in the APK, PC or game packs: 0.43.1-0.43.3 were
    built in the web worktree, so PC Beached drew its 1024 px plate at 2087 px
    coordinates (owner, 2026-11-24)."""
    bad = []
    for imp in ROOT.rglob("*.import"):
        if ".godot" in imp.parts or "docs" in imp.relative_to(ROOT).parts[:1]:
            continue
        text = imp.read_text(encoding="utf-8", errors="replace")
        if 'importer="texture"' in text and re.search(r"^process/size_limit=[1-9]", text, re.M):
            bad.append(str(imp.relative_to(ROOT)))
    changed = subprocess.run(["git", "diff", "--name-only", "HEAD", "--", "*.import"], cwd=ROOT,
                             capture_output=True, text=True).stdout.split()
    return sorted(set(bad) | {c for c in changed if not c.startswith("docs/")})


def require_full_pictures() -> None:
    """APK, AAB, PC and pack builds: refuse a tree that web_shrink.py touched."""
    bad = shrunk_pictures()
    if bad:
        raise ToolError(f"{len(bad)} picture imports are changed or size-capped (web_shrink.py?) -- "
                        "build from a clean checkout. First: " + ", ".join(bad[:5]))


def lint_own_backgrounds(m: dict) -> list[str]:
    """STANDARDS §9 (owner, 2026-10-07): arcade games keep their own
    backgrounds, never the shared felt / leather -- the kit's OWN_BG_GAMES
    must list exactly the manifest's Arcade + Adventure categories."""
    found = re.search(r"const OWN_BG_GAMES := \[(.*?)\]", HOME_KIT.read_text(encoding="utf-8"), re.S)
    if not found:
        return ["tools/templates/home_kit.gd: OWN_BG_GAMES is missing"]
    listed = set(re.findall(r'"([a-z0-9_]+)"', found.group(1)))
    arcade = set()
    for c in m.get("categories", []):
        if c.get("name") in ("Arcade", "Adventure"):
            arcade |= {g["id"] for g in c.get("games", []) if "id" in g}
    errors = []
    for gid in sorted(arcade - listed):
        errors.append(f"{gid}: an Arcade game missing from OWN_BG_GAMES in tools/templates/home_kit.gd "
                      "(arcade games keep their own backgrounds) -- add it, then sync")
    for gid in sorted(listed - arcade):
        errors.append(f"{gid}: in OWN_BG_GAMES (tools/templates/home_kit.gd) but not in the Arcade category")
    return errors


# STANDARDS §17 (owner, 2026-11-08): every catalog game offers helps (3 per game,
# one back 24 h after the last used) through the Landing kit's pool -- except these.
# Games with no progress to keep beyond kit stats (those already sync): exempt from the
# cloud_save todo item, each with its reason (STANDARDS §18).
NO_CLOUD_SAVE = {
    "voodoo_iq": "every test, score and medal already lives on the server under the player's account; tests taken are synced stats",
    "quick_math": "one 60-second round, nothing to keep; best score and streak are synced stats",
    "guess_person": "one short game that resumes on the device; wins are synced stats",
    "who_am_i": "short rounds with no resume; best score is a synced stat",
    "emoji_guess": "one 8-puzzle round that resumes on the device; best score is a synced stat",
    "fastest_finger": "short matches on one phone, no resume and nothing lasting to keep; results are synced stats",
    "spirit_board": "nothing to save: every question is fresh; questions asked is a synced stat",
    "fortune_ball": "nothing to save: every question is fresh; questions asked is a synced stat",
    "truth_or_dare": "a party round with a local resume save; nothing lasting to keep, cards played is a synced stat",
    "party_spinner": "a spinner tool: nothing to save but the spin count, a synced stat",
    "ship_captain_crew": "one short game (5 rounds) with a local resume save; nothing lasting to keep, results are synced stats",
    "pig": "only a mid-game resume save; results are GameInfo stats (synced)",
    "dominoes": "only a mid-game resume save; results are GameInfo stats (synced)",
    "shut_the_box": "no progress to keep: one short round per game; results and the lowest score are GameInfo stats (synced)",
    "liars_dice": "only a mid-game resume save; results are GameInfo stats (synced)",
    "farkle": "only a mid-game resume save; results are GameInfo stats (synced)",
    "yacht": "only a mid-game resume save; the best score is a GameInfo stat (synced)",
    "creation": "syncs its own save to the account (game_progress table, _push_cloud / _pull_cloud) since before CloudSave",
    "evolution": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "hidato": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "sketch_it": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "trivia_battle": "no saved progress: results and bests are GameInfo stats (synced)",
    "digit_recall": "no saved progress: results and bests are GameInfo stats (synced)",
    "number_series": "no saved progress: results and bests are GameInfo stats (synced)",
    "color_clash": "no saved progress: results and bests are GameInfo stats (synced)",
    "memory_grid": "no saved progress: results and bests are GameInfo stats (synced)",
    "trivia": "no saved progress: results and bests are GameInfo stats (synced)",
    "chinchon": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "el_9": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "truco": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "rummy": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "sevens": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "hearts": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "tri_peaks": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "memory": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "speed": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "pyramid": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "freecell": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "spider": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "gin_rummy": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "go_fish": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "crazy_eights": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "war": "only a mid-game resume save; results and bests are GameInfo stats (synced)",
    "solitaire": "only a mid-game resume save; results and bests are GameInfo stats (synced); the game history list is local",
    "mini_golf_3d": "only a mid-round resume save; best round and holes in one are GameInfo stats",
    "pool": "only a mid-match resume save (no progress to keep); results are GameInfo stats",
    "stack_tower": "no progress to keep: one tower per game; the best score and best streak are GameInfo stats the app already syncs; the saved tower is a quick resume",
    "maze_muncher": "no progress to keep: endless levels; the best score is a GameInfo stat the app already syncs; the saved run is a quick resume",
    "rock_blaster": "no progress to keep: endless waves; the best score is a GameInfo stat the app already syncs; the saved run is a quick resume",
    "reaction_test": "no progress of its own: the fastest time lives in GameInfo stats, which the app already syncs",
    "simon": "best level already follows the account (Auth.reconcile_stat simon_best_level)",
    "paddle_ball": "one short match to 7 points that resumes on the device; wins are synced stats",
    "snake": "best solo score already follows the account (Auth.reconcile_stat snake_best); the saved round is a quick resume",
    "turned": "OWNER TO DECIDE: one story save that 'New' deletes; the cloud keeps the copy with more progress, so it would bring back a story the player chose to restart. Kept on the device until a cloud rule for story saves exists",
    "turned2": "OWNER TO DECIDE, same as turned: one story save that 'New story' deletes; kept on the device until a cloud rule for story saves exists",
    "sky_raider": "arcade runs in two looks (Reloaded, Classic), no levels or unlocks; only the run in progress is saved (Resume); best scores are kit stats (synced)",
    "star_runner": "endless arcade runs over five worlds, no levels or unlocks; only the run in progress is saved (Resume) and the look pick stays on the device; best score is a kit stat (synced)",
    "word_chain": "single games vs the computer or a friend, three open levels, no unlocks; only the game in progress is saved (Resume); wins and longest chain are kit stats (synced)",
    "air_hockey": "single matches to 7, no levels or unlocks; only stats (synced by the kit)",
    "alien_attack": "endless waves, no levels or unlocks; best score is a kit stat (synced)",
    "anagrams": "10-word rounds, no levels or unlocks; best score is a kit stat (synced)",
    "archery": "single matches and 60-second Rush runs; bows unlock from kit stats (synced), the chosen bow stays on the device",
    # (2026-12-22: levels, stars and Armory upgrades are kept: now cloud-saved) "sky_archers": "coins and arrow unlocks last one run only; best run is a kit stat (synced)",
    "backgammon": "single matches; only the game in play is saved (resume stays on the device) and stats sync",
    # (2026-12-02: Reloaded saves coins, upgrades and level: now cloud-saved) "bouncy_ball": "endless climbs, nothing kept between runs; best height is a kit stat (synced)",
    "ball_run": "endless runs, nothing kept between runs; best distance is a kit stat (synced)",
    "barrel_climb": "arcade runs; only the run in progress is saved (Resume); best score is a kit stat (synced)",
    "binary_grid": "random puzzles at three sizes; only the puzzle in progress is saved (Resume); best times are kit stats (synced)",
    "whack_a_mole": "30-second rounds, no levels or unlocks; best score already syncs through Auth stats",
    "bubble_pop": "random boards at three levels; only the board in progress is saved (Resume); best score is a kit stat (synced)",
    "bunco": "single games of six rounds, no levels or unlocks; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "calcudoku": "random puzzles at several sizes; only the puzzle in progress is saved (Resume); solved count and best times are kit stats (synced)",
    "cannon_duel": "single battles, no levels or unlocks; only the battle in progress is saved (Resume); wins are kit stats (synced)",
    "charades": "60-second party rounds, nothing saved between rounds; scores are kit stats (synced)",
    "checkers": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "connect4": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "minesweeper": "random boards at three sizes; only the board in progress is saved (Resume); best times are kit stats (synced)",
    "sudoku": "random puzzles at four difficulties; only the puzzle in progress is saved (Resume); best times and scores are kit stats (synced)",
    "tictactoe": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "reversi": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "mancala": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "morris": "single games vs the computer or a friend; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "peg_solitaire": "one board, no levels or unlocks; only the board in progress is saved (Resume); solves are kit stats (synced)",
    "lights_out": "random puzzles, no levels or unlocks; only the puzzle in progress is saved (Resume); solves and fewest moves are kit stats (synced)",
    "fifteen_puzzle": "random shuffles, no levels or unlocks; only the puzzle in progress is saved (Resume); solves, fewest moves and best time are kit stats (synced)",
    "g2048": "single endless games, no levels or unlocks; only the game in progress is saved (Resume); best score and best tile are kit stats (synced)",
    "kakuro": "random puzzles in two sizes, no levels or unlocks; only the puzzle in progress is saved (Resume); solves and best times are kit stats (synced)",
    "nonogram": "random pictures in three sizes, no levels or unlocks; only the puzzle in progress is saved (Resume); solves and best times are kit stats (synced)",
    "code_breaker": "random codes, no levels or unlocks; only the game in progress is saved (Resume); wins and fewest tries are kit stats (synced)",
    "hanoi": "3-8 discs, all open, no unlocks; only the puzzle in progress is saved (Resume); solves, perfect solves and most discs are kit stats (synced); the local fewest-moves file only colours the HUD",
    "five_in_row": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "mahjong": "three layouts, all open, no unlocks; only the game in progress is saved (Resume); solves and best times are kit stats (synced)",
    "flood_it": "random boards in three sizes, all open, no unlocks; only the board in progress is saved (Resume); solves and fewest moves are kit stats (synced)",
    "hex": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "hangman": "single words, no levels or unlocks; only the word in progress is saved (Resume); wins are kit stats (synced)",
    "word_search": "random puzzles in three sizes, all open, no unlocks; only the puzzle in progress is saved (Resume); solves and best times are kit stats (synced)",
    "crossword": "a new random crossword each time, no levels or unlocks; only the puzzle in progress is saved (Resume); solves and best time are kit stats (synced)",
    "word_hunt": "3-minute rounds, no levels or unlocks; best score is a kit stat (synced)",
    "word_ladder": "rounds of five ladders at three open levels, no unlocks; only the round in progress is saved (Resume); ladders solved are kit stats (synced)",
    "cryptogram": "random quotes at three open levels, no unlocks; only the puzzle in progress is saved (Resume); solves are kit stats (synced)",
    "dots_boxes": "single games vs the computer, a friend or online; only the game in progress is saved (Resume); wins are kit stats (synced)",
    "sea_battle": "single battles vs the computer or a friend; only the battle in progress is saved (Resume); wins are kit stats (synced)",
    "same_game": "random boards at three sizes; only the board in progress is saved (Resume); best score is a kit stat (synced)",
    "mini_golf": "single rounds, no levels or unlocks; only the round in progress is saved (Resume); best rounds and birdies are kit stats (synced)",
}

# Games that ship no Skull mode, with the owner's reason (STANDARDS §9): `todo` stops asking for one.
NO_SKULL_MODE = {
    "death": "owner 2026-12-15: \"skull mode is not necessary. its all skull mode!\" (skeleton crews, skulls everywhere)",
    "wolf_pack": "owner 2026-12-15: \"NO SKULL MODE FOR THIS GAME\" (Stonewater: a natural 3D wolf world)",
    "trace_it": "owner 2026-12-18: \"Exempt it\" (a learn-to-draw camera tool with one neon look)",
    "voodoo_iq": "owner 2026-12-22: \"Exempt it\" (a test with one look of its own)",
    "last_shift": "owner 2026-12-23: \"Exempt it\" (a 16+ horror story game with one fire-lit look of its own)",
    "last_shift2": "the same game as last_shift (owner 2026-12-23: \"Exempt it\"), in 3D",
}

NO_HELPS = {
    "tank_clash": "a duel against an opponent: a repair would win it for one side (money model, 2026-12-25)",
    "air_hockey": "a match against an opponent: a help would take a goal off them (money model, 2026-12-24)",
    "cannon_duel": "a duel against an opponent: a repair would win it for one side (money model, 2026-12-24)",
    "ancient_assassins": "a duel against an opponent: seeing the whole throw would win it for one side (money model, 2026-12-24)",
    "hover_duel": "a duel against an opponent: a repair would win it for one side (money model, 2026-12-24)",
    "pool": "a match against an opponent: ball in hand would win frames for one side (money model, 2026-12-24)",
    "archery": "head-to-head duel: a help would favour one shooter",
    "sniper_shot": "head-to-head duel, turn about: a help would favour one side",
    "paddle_ball": "a match against an opponent: a help would take a point off them (owner's plan, 2026-12-24)",
    "voodoo_iq": "a scored test: a help would change what the score means",
    "trace_it": "a tracing tool with no score or fail state",
    "trivia_battle": "head to head on one phone: a help favours one player",
    "sketch_it": "teams against each other on one phone: more time would favour one team (money model, 2026-12-25)",
    "war": "pure luck, no choices to help with",
    "bunco": "pure luck, no choices to help with",
    "video_poker": "the free Coach (Options) already advises every decision",
    "reaction_test": "measures your reaction time: a help would fake it",
    "creation": "keeps its own 3 / 24 h pool (synced to the cloud, unlimited when bought), same rule",
    "turned": "story game: hints need story-aware writing (owner to decide)",
    "turned2": "story game, same story as turned: golden markers already show the way; hints need story-aware writing (owner to decide)",
    "last_shift": "story game: hints need story-aware writing (owner to decide)",
    "last_shift2": "story game, same story as last_shift: hints need story-aware writing (owner to decide)",
    "party_spinner": "party game: nothing to help with",
    "truth_or_dare": "party game: nothing to help with",
    "fortune_ball": "party game: nothing to help with",
    "spirit_board": "party game: nothing to help with",
    "tarot": "a reading, not a puzzle: nothing to help with",
    "fastest_finger": "head to head on one phone: a help favours one player",
    "who_am_i": "head to head on one phone: a help favours one player",
    "charades": "party game: passing a word is already free",
    "hesperia": "story adventure: hints need story-aware writing (owner to decide)",
}


LANDING_NAMES_ORBS = ("orbs", "list")   # landing_styles.gd build()


def lint_landing_names() -> list[str]:
    """Owner 2026-12-18: a cfg "landing" the style file doesn't build used to fall back silently to the
    stacked buttons (S5 "scroll" was named in docs but never built). Every game script that hands the kit
    MenuStyles or LandingStyles must name a layout that file builds."""
    tmpl = (TEMPLATES / "menu_styles.gd").read_text(encoding="utf-8")
    mm = re.search(r"const STYLES := \[(.*?)\]", tmpl, re.S)
    menu_names = set(re.findall(r'"([a-z_0-9]+)"', mm.group(1))) if mm else set()
    errors = []
    for d in sorted((ROOT / "scripts/games").iterdir()):
        if not d.is_dir():
            continue
        for f in d.glob("*.gd"):
            if f.name in MENU_KIT_COPIES:
                continue
            text = f.read_text(encoding="utf-8", errors="replace")
            if '"landing_style"' not in text:
                continue
            for mt in re.finditer(r'^[^#\n]*"landing":\s*"([a-z_0-9]+)"', text, re.M):
                name = mt.group(1)
                # the cfg's own "landing_style" (the nearest after it; a file may build two cfgs)
                ls = re.search(r'"landing_style":\s*([A-Za-z_]+)', text[mt.end():mt.end() + 2500])
                style_file = ls.group(1) if ls else ""
                if style_file == "MenuStyles" and name not in menu_names:
                    errors.append(f"{d.name}: cfg \"landing\": \"{name}\" is not a built menu style "
                                  f"(MenuStyles.STYLES: {', '.join(sorted(menu_names))}) -- the kit would fall back to the stack")
                elif style_file == "LandingStyles" and name not in LANDING_NAMES_ORBS:
                    errors.append(f"{d.name}: cfg \"landing\": \"{name}\" is not built in landing_styles.gd "
                                  f"({', '.join(LANDING_NAMES_ORBS)}) -- the kit would fall back to the stack")
    return errors


def lint_helps(m: dict) -> list[str]:
    """STANDARDS §17: each catalog game uses the kit's helps pool, or is in NO_HELPS."""
    errors = []
    for gid in catalog_ids(m):
        if gid in NO_HELPS:
            continue
        text = "".join(f.read_text(encoding="utf-8") for f in (ROOT / "scripts/games" / gid).glob("*.gd")
                       if f.name not in ("home_kit.gd", "sound_lib.gd", "sprite_lib.gd", "landing_styles.gd", "fx_lib.gd", "menu_styles.gd", "menu_carousel.gd", "game_extras.gd", "warm_start.gd"))
        if '"helps":' not in text and "helps_left(" not in text:
            errors.append(f"{gid}: no helps (STANDARDS §17) -- add cfg \"helps\" or list it in NO_HELPS with the reason")
    return errors


# §9.8a (owner 2026-12-29): no more hand-made green PLAY on a Landing. Old ones leave this set when edited.
PLAY_GREEN_OLD = {"video_poker"}


def lint_play_button(ids: list[str]) -> list[str]:
    errors = []
    kit = (TEMPLATES / "home_kit.gd").read_text(encoding="utf-8")
    listed = re.search(r"const PLAY_LOOKS := \[(.*?)\]", kit, re.S)
    looks = set(re.findall(r'"(\w+)"', listed.group(1) if listed else "")) | {"own"}
    for gid in ids:
        text = "\n".join(f.read_text(encoding="utf-8") for f in (ROOT / "scripts/games" / gid).glob("*.gd")
                         if f.name not in MENU_KIT_COPIES)
        for look in re.findall(r'"play_look"\s*:\s*"(\w*)"', text):
            if look not in looks:
                errors.append(f'{gid}: unknown "play_look" "{look}" (STANDARDS §9.8a)')
        if gid not in PLAY_GREEN_OLD and re.search(r'pill\([^\n]*"(?:PLAY|Play|Resume)"[^\n]*(?:2bd46a|2bff88|\bGO\b)', text):
            errors.append(f"{gid}: a hand-made green PLAY on the Landing (STANDARDS §9.8a): use go_button() or kit.dress_play()")
    return errors


# ---------------------------------------------------------------- menu redesign

# .claude/skills/menu-redesign/SKILL.md (owner, 2026-12-07). A game whose scripts call
# register_screen() has a redesigned menu: `hub.py contact-sheet <id>` renders every
# screen and writes games/<id>/review/menu_report.json (what each screen shows); the
# lints below read that report, so `check` stays read-only and needs no Godot.
MENU_KIT_COPIES = ("home_kit.gd", "sound_lib.gd", "sprite_lib.gd", "landing_styles.gd", "fx_lib.gd", "menu_styles.gd", "menu_carousel.gd", "game_extras.gd", "warm_start.gd")
NAV_TYPES = ("landing", "modes", "setup", "records", "pause")


def menu_scripts(gid: str) -> list[Path]:
    """The game's own scripts that build its menu screens (they call register_screen)."""
    d = ROOT / "scripts/games" / gid
    return sorted(f for f in d.glob("*.gd") if f.name not in MENU_KIT_COPIES
                  and ("register_screen(" in f.read_text(encoding="utf-8") or f.stem.endswith("_menu")))


def menu_hash(gid: str) -> str:
    import hashlib
    h = hashlib.sha256()
    for f in menu_scripts(gid):
        h.update(f.name.encode())
        h.update(f.read_bytes().replace(b"\r\n", b"\n"))
    return h.hexdigest()[:16]


def menu_map_rows(path: Path) -> list[list[str]]:
    """Rows of the action-map table in MENU_MAP.md: old location | action | new location."""
    rows, in_map = [], False
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            in_map = "action map" in line.lower()
            continue
        if in_map and line.strip().startswith("|"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) < 3 or set("".join(cells)) <= set("-: ") or cells[0].lower().startswith("old"):
                continue
            rows.append(cells)
    return rows


def menu_metric_errors(gid: str, sm: dict) -> list[str]:
    errors, where = [], f'{gid}: screen "{sm.get("id")}" ({sm.get("run", "")})'
    t = sm.get("type", "")
    prim = sm.get("dominant", 0) + sm.get("primary", 0) + sm.get("other", 0)
    if t == "landing" and (sm.get("dominant", 0) > 1 or prim > 3 or sm.get("icon", 0) > 2):
        errors.append(f"{where}: MENU001 Landing has {sm.get('dominant', 0)} dominant / {prim} primary / "
                      f"{sm.get('icon', 0)} icon buttons (max 1 / 3 / 2)")
    if t in NAV_TYPES and sm.get("vscroll"):
        errors.append(f"{where}: MENU002 a navigation screen scrolls vertically")
    if t in ("setup", "modes") and sm.get("choice", 0) + sm.get("other", 0) > 4:
        errors.append(f"{where}: MENU003 {sm.get('choice', 0) + sm.get('other', 0)} choices (max 4)")
    if t not in ("options",) and not sm.get("hero"):
        errors.append(f"{where}: MENU004 registered without a hero/canvas node")
    return errors


# Layout measured by tools/contact_sheet.gd (menu-redesign skill §7): these are the blockers a
# reviewer used to find by eye. Warnings in `check` (pilots predate them); contact-sheet prints
# them as BLOCKER lines and the skill's reviewer round only starts when there are none.
TITLE_MIN_FRAC = 0.045   # title text >= 4.5% of the screen height (its row is then ~8%)


def menu_layout_errors(gid: str, sm: dict) -> list[str]:
    out, where = [], f'{gid}: screen "{sm.get("id")}" ({sm.get("run", "")})'
    if sm.get("overflow"):
        out.append(f"{where}: MENU007 text does not fit: " + "; ".join(sm["overflow"][:4]))
    if sm.get("small"):
        out.append(f"{where}: MENU008 tap targets under 48 dp: " + "; ".join(sm["small"][:4]))
    if sm.get("overlap"):
        out.append(f"{where}: MENU009 buttons overlap: " + "; ".join(sm["overlap"][:4]))
    if "title_frac" in sm and sm.get("type") != "pause" and sm["title_frac"] < TITLE_MIN_FRAC:
        out.append(f"{where}: MENU010 title text is {sm['title_frac'] * 100:.1f}% of the height (min {TITLE_MIN_FRAC * 100:.1f}%)")
    return out


def lint_menu_layout(m: dict) -> list[str]:
    out = []
    for gid in catalog_ids(m):
        report = GAME_MEDIA / gid / "review" / "menu_report.json"
        if report.is_file():
            for sm in json.loads(report.read_text(encoding="utf-8")).get("screens", []):
                out += menu_layout_errors(gid, sm)
    return out


def lint_menus(m: dict) -> list[str]:
    errors = []
    for gid in catalog_ids(m):
        if not menu_scripts(gid) or not any("register_screen(" in f.read_text(encoding="utf-8") for f in menu_scripts(gid)):
            continue
        review = GAME_MEDIA / gid / "review"
        sheet, report = review / "contact_sheet.png", review / "menu_report.json"
        if not sheet.is_file() or not report.is_file():
            errors.append(f"{gid}: MENU005 redesigned menu but no games/{gid}/review/contact_sheet.png -- run hub.py contact-sheet {gid}")
        else:
            rep = json.loads(report.read_text(encoding="utf-8"))
            if rep.get("hash") != menu_hash(gid):
                errors.append(f"{gid}: MENU005 contact sheet is older than the menu scripts -- run hub.py contact-sheet {gid}")
            for sm in rep.get("screens", []):
                errors += menu_metric_errors(gid, sm)
        mm = GAME_MEDIA / gid / "MENU_MAP.md"
        if not mm.is_file():
            errors.append(f"{gid}: MENU006 no games/{gid}/MENU_MAP.md (action map)")
            continue
        rows = menu_map_rows(mm)
        if not rows:
            errors.append(f"{gid}: MENU006 MENU_MAP.md has no '## Action map' table")
        for r in rows:
            if r[2] in ("", "-", "—", "?", "TODO") or r[2].upper().startswith("TODO"):
                errors.append(f"{gid}: MENU006 MENU_MAP row \"{r[1]}\" has no new location")
    return errors


def hidden_desktop_run(cmd: str | None = None, desktop: str = "hub_review", timeout: int | None = None,
                       inherit: bool = True) -> int | None:
    """Windows: runs `cmd` on a separate desktop, so no window it (or a Godot it starts) opens can show
    on the owner's screen (owner 2026-12-21: test windows on a hidden desktop). Returns its exit code;
    None when we ended it (its own process only) after `timeout` seconds. `inherit` passes on this
    process's stdin / stdout / stderr. Without `cmd`: re-runs this very command line with HUB_HIDDEN=1
    (the start of `boxes` and `contact-sheet`). tools/perf_game_open.py uses it too."""
    import ctypes
    import ctypes.wintypes as w

    class STARTUPINFO(ctypes.Structure):
        _fields_ = [("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
                    ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
                    ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD),
                    ("dwFlags", w.DWORD), ("wShowWindow", w.WORD), ("cbReserved2", w.WORD),
                    ("lpReserved2", ctypes.c_void_p), ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE),
                    ("hStdError", w.HANDLE)]

    class PROCESS_INFORMATION(ctypes.Structure):
        _fields_ = [("hProcess", w.HANDLE), ("hThread", w.HANDLE), ("dwProcessId", w.DWORD), ("dwThreadId", w.DWORD)]

    if cmd is None:
        os.environ["HUB_HIDDEN"] = "1"
        cmd = subprocess.list2cmdline([sys.executable, os.path.abspath(sys.argv[0]), *sys.argv[1:]])
    sys.stdout.flush()
    sys.stderr.flush()
    u, k = ctypes.WinDLL("user32", use_last_error=True), ctypes.WinDLL("kernel32", use_last_error=True)
    u.CreateDesktopW.restype = w.HANDLE
    u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
    u.CloseDesktop.argtypes = [w.HANDLE]
    k.GetStdHandle.restype = w.HANDLE
    k.GetStdHandle.argtypes = [w.DWORD]
    k.SetHandleInformation.argtypes = [w.HANDLE, w.DWORD, w.DWORD]
    k.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL, w.DWORD,
                                 ctypes.c_void_p, w.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p]
    k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    k.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    k.CloseHandle.argtypes = [w.HANDLE]
    desk = u.CreateDesktopW(desktop, None, None, 0, 0x10000000, None)   # GENERIC_ALL
    if not desk:
        raise ToolError(f"could not make the hidden desktop: {ctypes.WinError(ctypes.get_last_error())}")
    si, pi = STARTUPINFO(), PROCESS_INFORMATION()
    si.cb, si.lpDesktop = ctypes.sizeof(si), desktop
    if inherit:
        std = [k.GetStdHandle(n & 0xFFFFFFFF) for n in (-10, -11, -12)]
        for h in std:
            if h and h != w.HANDLE(-1).value:
                k.SetHandleInformation(h, 1, 1)   # HANDLE_FLAG_INHERIT
        si.dwFlags = 0x100                        # STARTF_USESTDHANDLES
        si.hStdInput, si.hStdOutput, si.hStdError = std
    try:
        if not k.CreateProcessW(None, ctypes.create_unicode_buffer(cmd), None, None, bool(inherit), 0x08000000,   # CREATE_NO_WINDOW
                                None, str(ROOT), ctypes.byref(si), ctypes.byref(pi)):
            raise ctypes.WinError(ctypes.get_last_error())
        try:
            ended = k.WaitForSingleObject(pi.hProcess, 0xFFFFFFFF if timeout is None else timeout * 1000) == 0
        except KeyboardInterrupt:
            ended = False
        code = w.DWORD()
        if ended:
            k.GetExitCodeProcess(pi.hProcess, ctypes.byref(code))
        else:
            k.TerminateProcess(pi.hProcess, 1)
        k.CloseHandle(pi.hThread)
        k.CloseHandle(pi.hProcess)
    finally:
        u.CloseDesktop(desk)
    return code.value if ended else None


def cmd_contact_sheet(args) -> None:
    """Renders every registered menu screen (and pause over live play) per orientation the
    game supports, at text scale 1.0 and 1.4, into games/<id>/review/contact_sheet.png.
    Runs Godot with a window (headless can't render), on a throwaway user:// folder,
    so the player's real saves are never touched (only this game's progress is copied in)."""
    if os.name == "nt" and not getattr(args, "show", False) and os.environ.get("HUB_HIDDEN") != "1":
        # 2026-12-23: the windows open on a separate desktop, never on the owner's screen (--show to watch)
        code = hidden_desktop_run()
        sys.exit(1 if code is None else code)
    from PIL import Image, ImageDraw, ImageFont
    import tempfile
    gid = args.id
    m = load_manifest()
    if gid not in m["games"]:
        raise ToolError(f"unknown game {gid}")
    scene = m["games"][gid]["scene"]
    review = GAME_MEDIA / gid / "review"
    shots_dir = review / "shots"
    only = [s.strip() for s in (args.screens or "").split(",") if s.strip()]
    if not only:
        shutil.rmtree(shots_dir, ignore_errors=True)   # --screens keeps the other shots
    shots_dir.mkdir(parents=True, exist_ok=True)
    (review / ".gdignore").write_text("", encoding="utf-8")  # never imported, never in the pack
    game_text = "".join(f.read_text(encoding="utf-8") for f in (ROOT / "scripts/games" / gid).glob(f"{gid}_*.gd"))
    orients = (["portrait"] if "lock_portrait" in game_text else []) + (["landscape"] if "lock_landscape" in game_text else [])
    orients = orients or ["portrait", "landscape"]
    real_user = Path(os.path.expandvars(r"%APPDATA%\Godot\app_userdata\Voodoo"))
    metrics: list[dict] = []
    run_godot("--import", timeout=600)
    for orient in orients:
        # one Godot start per orientation: contact_sheet.gd shoots text size 1.0, switches to 1.4, shoots again
        with tempfile.TemporaryDirectory() as tmp:
            ud = Path(tmp) / "Godot" / "app_userdata" / "Voodoo"
            ud.mkdir(parents=True)
            for f in real_user.glob(f"*{gid}*.json") if real_user.is_dir() else []:
                shutil.copy(f, ud / f.name)
            (ud / "settings.json").write_text(json.dumps({"text_size": 0}), encoding="utf-8")
            # 9:16 at 0.75x: a 1280-tall window gets clamped to the monitor (2026-12-07: shots came out
            # 720x749, the wrong shape; this monitor gives ~749 px). 1 design unit = 0.5625 px in the shots.
            size = "405x720" if orient == "portrait" else "720x405"
            ensure_cache()
            with GodotLock():
                # forward_plus as in `boxes`: the mobile renderer freezes 3D games on this PC's Intel chip (2026-12-25:
                # Deadly Divas' sheet never drew a frame)
                proc = subprocess.run([godot(), "--path", str(ROOT), "--audio-driver", "Dummy", "--resolution", size, "--position", "40,40",
                                       "--rendering-method", "forward_plus",
                                       "--script", "res://tools/contact_sheet.gd", "--", scene, str(shots_dir), orient,
                                       ",".join(only)],
                                      capture_output=True, text=True, encoding="utf-8", errors="replace",
                                      timeout=600, env={**os.environ, "APPDATA": tmp})
            for scale in ("1.0", "1.4"):
                rj = shots_dir / f"{orient}_{scale}" / "metrics.json"
                if not rj.is_file():
                    print(proc.stdout[-3000:] + proc.stderr[-3000:])
                    raise ToolError(f"contact sheet run {orient} {scale} produced nothing")
                for sm in json.loads(rj.read_text(encoding="utf-8")):
                    sm["run"] = f"{orient} {scale}"
                    metrics.append(sm)
            bad = [l for l in (proc.stdout + proc.stderr).splitlines() if ERROR_RE.search(l)]
            for l in bad[:6]:
                print("    " + l)
    # tile: one row per run, one column per screen
    runs = sorted(p for p in shots_dir.iterdir() if p.is_dir())
    cols = max(len(list(r.glob("*.png"))) for r in runs)
    cell_w = 300
    rows_img = []
    font = ImageFont.load_default(size=18) if hasattr(ImageFont, "load_default") else None
    for r in runs:
        order = json.loads((r / "metrics.json").read_text(encoding="utf-8"))
        imgs = []
        for sm in order:
            pth = r / f"{sm['shot']}.png"
            if pth.is_file():
                im = Image.open(pth).convert("RGB")
                im = im.resize((cell_w, int(im.height * cell_w / im.width)))
                imgs.append((sm, im))
        h = max(im.height for _, im in imgs) + 34
        row = Image.new("RGB", (cell_w * cols + 10 * cols, h), (24, 24, 30))
        d = ImageDraw.Draw(row)
        for i, (sm, im) in enumerate(imgs):
            x = i * (cell_w + 10)
            row.paste(im, (x, 34))
            d.text((x + 4, 6), f"{sm['shot']}  [{r.name}]", fill=(255, 230, 120), font=font)
        rows_img.append(row)
    W = max(r.width for r in rows_img)
    sheet = Image.new("RGB", (W, sum(r.height + 12 for r in rows_img)), (12, 12, 16))
    y = 0
    for r in rows_img:
        sheet.paste(r, (0, y))
        y += r.height + 12
    sheet.save(review / "contact_sheet.png")
    (review / "menu_report.json").write_text(json.dumps({"hash": menu_hash(gid), "screens": metrics}, indent=1),
                                             encoding="utf-8", newline="\n")
    problems = [e for sm in metrics for e in menu_metric_errors(gid, sm)]
    for e in problems:
        print("  " + e)
    blockers = [e for sm in metrics for e in menu_layout_errors(gid, sm)]
    for e in blockers:
        print("  BLOCKER " + e)
    if blockers:
        print(f"  {len(blockers)} layout blocker(s): fix them before the reviewer round (skill §7)")
    print(f"  {len(metrics)} screen shots -> {(review / 'contact_sheet.png').relative_to(ROOT)}")


# STANDARDS §18 (owner 2026-11-24): never advertise how many levels a game has
# ("300 levels of fun!"). Player-facing strings only: quoted text in game scripts.
LEVEL_COUNT_RE = re.compile(r'"[^"\n]*\b\d{2,5}\+?\s*(?:levels|niveles|stages|mazes|laberintos|niveaux)\b[^"\n]*"', re.I)

## A count of a game's content in a description: "72-level", "300 niveles", "18 holes", "24 stages".
## Not questions / rounds: "10 questions a round" says how a round plays, not how much there is.
DESC_COUNT_RE = re.compile(
    r"\b\d[\d,.]*\+?\s*-?\s*(?:levels?|niveles?|stages?|etapas?|fases?|mazes?|laberintos?|puzzles?|puzles?|"
    r"rompecabezas|missions?|misiones|worlds?|mundos|boards?|tableros|courses?|recorridos?|holes?|hoyos|"
    r"chapters?|cap[ií]tulos?|tracks?|pistas?|acts?|actos?|tiers?)\b"
    r"|\b(?:levels?|niveles?)\s+\d", re.I)
## Fields of a manifest game entry that players read (title is a name: "15-Puzzle" is fine).
DESC_FIELDS = ("desc", "desc_es", "tagline", "tagline_es", "subtitle", "subtitle_es", "blurb", "blurb_es",
               "about", "about_es", "learn", "learn_es")


def lint_description_counts(m: dict) -> list[str]:
    """STANDARDS §18 + "Game descriptions" (owner 2026-12-18, after Neon Blast's said "72 levels"):
    a game's hub description never states how many levels / stages / mazes / holes... it has.
    An error, not a warning: every description was cleaned when this lint came in."""
    out = []
    for c in m.get("categories", []):
        for g in c.get("games", []):
            for k in DESC_FIELDS:
                v = g.get(k)
                if isinstance(v, str):
                    hit = DESC_COUNT_RE.search(v)
                    if hit:
                        out.append(f'{g.get("id")}: manifest "{k}" states a count ("{hit.group(0)}"), STANDARDS §18 -- drop it')
    # In-game text (GameInfo "about" / How to Play, menus) is lint_level_counts' job (the .gd sources);
    # tools/i18n/es.json only holds the Spanish of those same strings.
    return out


def lint_level_counts(m: dict) -> list[str]:
    """STANDARDS §18: no "N levels" in player-facing text. Warning until each game is touched."""
    out = []
    for gid in catalog_ids(m):
        hits = 0
        for f in (ROOT / "scripts/games" / gid).glob("*.gd"):
            if f.name.endswith("_i18n.gd"):
                continue   # generated copies of the strings counted in the source
            for line in f.read_text(encoding="utf-8").splitlines():
                if line.lstrip().startswith("#") or '"desc":' in line:
                    continue   # comments; achievement milestones ("Clear 50 levels") are fine
                hits += len(LEVEL_COUNT_RE.findall(line))
        if hits:
            out.append(f"{gid}: {hits} string(s) state a level count (STANDARDS §18) -- drop the number")
    return out


def lint_credits() -> list[str]:
    """STANDARDS §10: every file under media/ and games/ (a game's own media)
    has a media/CREDITS.json entry. An entry whose "file" ends in "/" covers
    every file in that folder (one licence for a whole sound set)."""
    if not MEDIA.is_dir():
        return []
    try:
        credits = json.loads(CREDITS.read_text(encoding="utf-8")) if CREDITS.is_file() else {}
    except json.JSONDecodeError as e:
        return [f"media/CREDITS.json is not valid JSON: {e}"]
    listed = {str(e.get("file", "")) for e in credits.get("assets", [])}
    folders = tuple(f for f in listed if f.endswith("/"))
    errors = []
    files = sorted(MEDIA.rglob("*")) + (sorted(GAME_MEDIA.rglob("*")) if GAME_MEDIA.is_dir() else [])
    for f in files:
        rel = f.relative_to(ROOT).as_posix()
        if (f.is_dir() or f.suffix in (".import", ".uid") or f.name in (".gdignore", "CREDITS.json")
                or rel.startswith("media/licenses/") or f == MUSIC_LIST
                or f.name in ("MENU_MAP.md", "ART_REQUESTS.md") or "/review/" in rel):  # menu-redesign docs, not media
            continue
        if rel not in listed and not any(rel.startswith(d) for d in folders):
            errors.append(f"{rel}: no entry in media/CREDITS.json (STANDARDS §10)")
    for rel in sorted(listed - {""}):
        if not ((ROOT / rel).is_dir() if rel.endswith("/") else (ROOT / rel).is_file()):
            errors.append(f"media/CREDITS.json lists {rel}, which doesn't exist")
    return errors


def lint_music(m: dict) -> list[str]:
    """STANDARDS §10: every track in media/music/music.json has its credit and
    licence proof (never NC / ND), and "play" names real games / categories.
    Run after `git pull`: Music Drop commits straight to GitHub."""
    if not MUSIC_LIST.is_file():
        return []
    where = "media/music/music.json"
    try:
        data = json.loads(MUSIC_LIST.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        return [f"{where} is not valid JSON: {e}"]
    errors = []
    genres = {g.get("id") for g in data.get("genres", []) if isinstance(g, dict)}
    seen: set[str] = set()
    for t in data.get("tracks", []):
        tid = str(t.get("id", "?"))
        at = f"{where}: track {tid}"
        if tid in seen:
            errors.append(f"{at}: id used twice")
        seen.add(tid)
        if t.get("pace") not in MUSIC_PACES:
            errors.append(f"{at}: pace must be one of {', '.join(MUSIC_PACES)}")
        if t.get("genre") not in genres:
            errors.append(f"{at}: genre {t.get('genre')!r} isn't in the list's genres")
        if not re.match(r"^[a-z0-9][a-z0-9-]*\.ogg$", str(t.get("file", ""))):
            errors.append(f"{at}: file must be a plain lowercase .ogg name")
        if not re.match(r"^[0-9a-f]{64}$", str(t.get("sha256", ""))) or int(t.get("size", 0)) <= 0:
            errors.append(f"{at}: needs its sha256 and size (phones check downloads with them)")
        c = t.get("credit") if isinstance(t.get("credit"), dict) else {}
        lic = c.get("licence")
        if lic not in MUSIC_LICENCES:
            errors.append(f"{at}: licence {lic!r} not allowed (own work, CC0, CC BY, royalty-free or bought "
                          "with a written licence, AI on a commercial plan; never NC / ND)")
        if not str(c.get("author", "")).strip():
            errors.append(f"{at}: no author")
        if not c.get("commercial_ok"):
            errors.append(f"{at}: commercial use not confirmed")
        if lic == "ai" and not (str(c.get("ai_tool", "")).strip() and str(c.get("ai_plan", "")).strip()):
            errors.append(f"{at}: AI track without its tool and plan (HUB_V2_PLAN §5.6)")
        if lic in ("cc-by", "cc-by-3") and not str(c.get("url", "")).strip():
            errors.append(f"{at}: CC BY needs the link to the original")
        proof = str(c.get("proof", ""))
        if not proof.startswith("media/licenses/") or not (ROOT / proof).is_file():
            errors.append(f"{at}: licence proof {proof or '(none)'} missing -- git pull, or attach it in Music Drop")
    ids = set(m.get("games", {}))
    cats = {str(c.get("name", "")) for c in m.get("categories", [])}
    for key, v in (data.get("play") or {}).items():
        if not isinstance(v, dict) or v.get("style", "") not in MUSIC_STYLES:
            errors.append(f"{where}: play {key!r}: style must be one of {', '.join(repr(s) for s in MUSIC_STYLES)}")
        elif key.startswith("game:") and key[5:] not in ids:
            errors.append(f"{where}: play {key!r}: no game with that id in manifest.json")
        elif key.startswith("category:") and key[9:] not in cats:
            errors.append(f"{where}: play {key!r}: no category with that name in manifest.json")
        elif not (key == "hub" or key.startswith(("game:", "category:"))):
            errors.append(f"{where}: play {key!r}: keys are hub, category:<name> or game:<id>")
    return errors


# ---- Layout D (owner 2026-11-20): categories, tags, Home fields

CATEGORIES_GD = ROOT / "scripts" / "hub" / "categories.gd"
CATEGORY_FALLBACK = "arcade"
OLD_GROUP_TO_CATEGORY = {"Puzzle & Board": "board", "Intelligence": "brain", "Cards": "cards", "Word": "word",
                         "Arcade": "arcade", "Adventure": "adventure", "Dice": "dice", "Party": "party"}
TAG_RE = re.compile(r"^[a-z0-9][a-z0-9-]*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def category_ids() -> list[str]:
    """The category ids, read from scripts/hub/categories.gd (the one list)."""
    text = CATEGORIES_GD.read_text(encoding="utf-8") if CATEGORIES_GD.is_file() else ""
    # return re.findall(r'\{"id": "([a-z_]+)"', text)
    # 2026-12-23: plus the categories hub_layout.json adds (no app update needed for those).
    ids = re.findall(r'\{"id": "([a-z_]+)"', text)
    return ids + [c for c in layout_category_ids() if c not in ids]


def _valid_date(s) -> bool:
    if not isinstance(s, str) or not DATE_RE.match(s):
        return False
    try:
        date.fromisoformat(s)
        return True
    except ValueError:
        return False


def lint_layout_d(m: dict) -> tuple[list[str], list[str]]:
    """Every live game has a valid "category" (missing = Arcade + a warning), lowercase
    "tags", a real "added" date; "featured" / "starter" name live games; pack "updated"
    dates are real dates. STANDARDS §2 (Layout D). Missing "added" / content "min_age" also
    leave a part out of the Landing footer (STANDARDS §19b): warnings."""
    errors, warnings = [], []
    ids = category_ids()
    if not ids:
        return [f"{CATEGORIES_GD.relative_to(ROOT)}: no categories found"], []
    live = set()
    for cat in m.get("categories", []):
        for g in cat.get("games", []):
            gid = g.get("id")
            if not gid or cat.get("archived") or g.get("archived"):
                continue
            live.add(gid)
            c = g.get("category")
            if c is None:
                warnings.append(f"{gid}: no \"category\" -- shown under {CATEGORY_FALLBACK} (pick one of {', '.join(ids)})")
            elif c not in ids:
                errors.append(f"{gid}: category {c!r} isn't one of {', '.join(ids)} (scripts/hub/categories.gd)")
            tags = g.get("tags", [])
            if not isinstance(tags, list) or any(not isinstance(x, str) or not TAG_RE.match(x) for x in tags):
                errors.append(f"{gid}: \"tags\" must be a list of lowercase words (a-z, 0-9, -): {tags!r}")
            if "added" not in g:
                warnings.append(f"{gid}: no \"added\" date (Home 'New' row; Landing footer month, STANDARDS §19b)")
            elif not _valid_date(g["added"]):
                errors.append(f"{gid}: \"added\" must be a date YYYY-MM-DD, not {g['added']!r}")
            content = g.get("content")
            if not isinstance(content, dict) or not isinstance(content.get("min_age"), int):
                warnings.append(f"{gid}: no \"content\".\"min_age\" -- the Landing footer shows no age rating (STANDARDS §19b)")
    for key in ("featured", "starter"):
        lst = m.get(key, [])
        if not isinstance(lst, list):
            errors.append(f"manifest {key!r} must be a list of game ids")
            continue
        for gid in lst:
            if gid not in live:
                errors.append(f"manifest {key!r}: {gid!r} isn't a live game (missing or archived)")
    for gid, entry in m.get("games", {}).items():
        if "updated" in entry and not _valid_date(entry["updated"]):
            errors.append(f"games.{gid}.updated must be a date YYYY-MM-DD, not {entry['updated']!r}")
    return errors, warnings


def lint_game_music(m: dict) -> list[str]:
    """STANDARDS §10 (owner 2026-11-20): hub music and game music never mix.
    Hub tracks (media/hub/music/hub/) loop and are the hub's alone; a game's own
    tracks are .ogg in games/<id>/music/ for a real game id; no game script names
    the hub's music or another game's; every play_stream( call is guarded
    (packs run on apps without it)."""
    errors = []
    ids = set(m.get("games", {}))
    hub_dir = MEDIA / "hub" / "music" / "hub"
    if hub_dir.is_dir():
        for f in sorted(hub_dir.glob("*.import")):
            if not re.search(r"^loop=true$", f.read_text(encoding="utf-8"), re.M):
                errors.append(f"{f.relative_to(ROOT).as_posix()}: hub music must loop (loop=true in the import)")
    for d in sorted(GAME_MEDIA.glob("*/music")) if GAME_MEDIA.is_dir() else []:
        gid = d.parent.name
        if gid not in ids:
            errors.append(f"games/{gid}/music/: no game with id {gid!r} in manifest.json")
        for f in sorted(d.rglob("*")):
            if f.is_dir() or f.suffix in (".import", ".uid"):
                continue
            if f.suffix.lower() != ".ogg":
                errors.append(f"{f.relative_to(ROOT).as_posix()}: game music must be OGG Vorbis (.ogg)")
    games_code = ROOT / "scripts" / "games"
    for f in sorted(games_code.rglob("*.gd")) if games_code.is_dir() else []:
        gid = f.relative_to(games_code).parts[0]
        rel = f.relative_to(ROOT).as_posix()
        code = "\n".join(l for l in f.read_text(encoding="utf-8").splitlines() if not l.lstrip().startswith("#"))
        if "res://media/hub/music" in code:
            errors.append(f"{rel}: games never play the hub's music (res://media/hub/music/)")
        for other in set(re.findall(r"res://games/([a-z0-9_]+)/music/", code)) - {gid}:
            errors.append(f"{rel}: uses games/{other}/music/ -- a game plays only its own tracks")
        # Only Music's play_stream (sound_lib.gd and Sfx have their own of that name).
        if '"/root/Music"' in code and re.search(r"\b(m|music|Music)\.play_stream\(", code) \
                and 'has_method("play_stream")' not in code:
            errors.append(f'{rel}: play_stream( needs a has_method("play_stream") guard (older apps lack it)')
    return errors


# Text the APK shows that may say "Voodoo": the skin's own labels. Anything
# else naming the app must use Brand.NAME (CLAUDE.md "Rename safety" -- ids
# and paths keep "voodoo"; only visible text changed).
VOODOO_TEXT_OK = {
    "💀 Voodoo: On", "💀 Voodoo: Off",
    "Skulls, crossbones and voodoo dolls in Tic-Tac-Toe, Connect Four and Reversi.",
}


def lint_hub_name() -> list[str]:
    # es.json already sorts literals into UI text and not-UI text (null), so
    # internal strings like the User-Agent are skipped.
    master = json.loads(I18N_MASTER.read_text(encoding="utf-8")) if I18N_MASTER.is_file() else {}
    brand_src = (ROOT / "scripts/common/brand.gd").read_text(encoding="utf-8")
    words = re.findall(r'^const (?:NAME|DEVELOPER) := "([^"]+)"', brand_src, re.M)
    brand_re = re.compile(r"\b(" + "|".join(re.escape(w) for w in sorted(words, key=len, reverse=True)) + r")\b") if words else None
    errors = []
    for d in ("scripts/common", "scripts/common/pad", "scripts/hub", "scripts/account"):
        for f in sorted((ROOT / d).glob("*.gd")):
            if f.name in ("strings_es.gd", "legal_text.gd"):  # legal_text: generated; holds the Pages URL (repo name)
                continue
            for text in _display_literals(f):
                if (re.search(r"voodoo", text, re.I) and text not in VOODOO_TEXT_OK
                        and not (text in master and master[text] is None)):
                    errors.append(f"{f.relative_to(ROOT).as_posix()}: {text!r} names Voodoo -- use "
                                  "Brand.NAME (Voodoo is only the skin's name)")
                # CLAUDE.md: the brand is read from brand.gd, never typed (the name awaits its
                # trademark check, so a rename must stay a one-line change). Audit 2026-12-14.
                elif (brand_re and brand_re.search(text) and f.name != "brand.gd"
                        and not (text in master and master[text] is None)):
                    errors.append(f"{f.relative_to(ROOT).as_posix()}: {text!r} types the brand -- use "
                                  "\"%s\" % Brand.DEVELOPER / Brand.NAME")
    return errors


# Achievement points (Viral XP) a game can pay out in all (owner, 2026-10-28;
# STANDARDS §3b). The server's own cap stays 1500 as a safety net.
GAME_XP_MAX = 1000
# Mirrors of scripts/common/achievements.gd: generic tiers per stat and XP per tier.
XP_BY_AT = {1: 10, 3: 15, 5: 20, 10: 30, 50: 60, 100: 120, 150: 150}
XP_GAME_OWN = 30
XP_REPEAT_MAX = 10
_TIERS = {"win": [1, 10, 50, 100], "play": [1, 10, 50, 100], "count": [1, 10, 50, 100],
          "streak": [3, 5, 10], "online": [1, 10], "loss": [10]}
_PLAY_KEYS = {"Games played", "Rounds played", "Bus rides", "Tests taken", "Blitz runs", "2-player games",
              "Spins", "Rolls", "Cards played"}
_SKIP_KEYS = {"Best streak", "Losses", "Draws", "Hands lost", "Wrong guesses", "Pushes", "2-player ties",
              "Online losses", "Online draws"}
_RECORD_WORDS = ("best", "fewest", "most", "lowest", "fastest", "highest", "longest", "biggest")


def _stat_tiers(key: str) -> list[int]:
    """achievements.gd _tiers_for: which thresholds a stat's generic badges use."""
    if key == "Best streak":
        return _TIERS["streak"]
    if key == "Online wins":
        return _TIERS["online"]
    if key == "Losses":
        return _TIERS["loss"]
    k = key.lower()
    if (key in _SKIP_KEYS or (key.endswith(" wins") and not key.startswith("Online"))
            or k.startswith(_RECORD_WORDS) or "time" in k):
        return []
    return _TIERS["count"]  # win / play / count tiers share thresholds, so the XP is the same


def _gd_const_block(text: str, name: str) -> str | None:
    """The `[...]` of `const NAME := [...]`, brackets inside strings ignored."""
    m = re.search(rf"^const {name}\s*:?=\s*\[", text, re.M)
    if not m:
        return None
    depth, i, in_str = 0, m.end() - 1, ""
    while i < len(text):
        c = text[i]
        if in_str:
            if c == "\\":
                i += 1
            elif c == in_str:
                in_str = ""
        elif c in "\"'":
            in_str = c
        elif c == "#":
            i = text.find("\n", i)
            if i < 0:
                return None
            continue
        elif c in "[{":
            depth += 1
        elif c in "]}":
            depth -= 1
            if depth == 0:
                return text[m.end() - 1:i + 1]
        i += 1
    return None


def game_xp(gid: str) -> int:
    """Most Viral XP a game's badges can pay: generic ones from STATS (+ the two
    record badges), its own ACHIEVEMENTS and CHALLENGES (repeatable x 10)."""
    help_file = ROOT / "scripts/games" / gid / f"{gid}_help.gd"
    if not help_file.is_file():
        return 0
    text = help_file.read_text(encoding="utf-8")
    total = XP_BY_AT[1] + XP_BY_AT[10]  # "Record Breaker" + "Always Improving"
    stats = _gd_const_block(text, "STATS")
    skip = _gd_const_block(text, "NO_TIER_BADGES")  # stats with no tier badges (app v0.40+)
    skipped = set(re.findall(r'"((?:[^"\\]|\\.)*)"', skip)) if skip else set()
    for key in (re.findall(r'"((?:[^"\\]|\\.)*)"', stats) if stats else []):
        if key not in skipped:
            total += sum(XP_BY_AT.get(at, 25) for at in _stat_tiers(key))
    for name in ("ACHIEVEMENTS", "CHALLENGES"):
        block = _gd_const_block(text, name)
        for entry in (re.findall(r"\{[^{}]*\}", block[1:-1]) if block else []):
            xp = re.search(r'"xp"\s*:\s*(\d+)', entry)
            pay = min(int(xp.group(1)), 200) if xp else XP_GAME_OWN
            total += pay * (XP_REPEAT_MAX if re.search(r'"repeatable"\s*:\s*true', entry) else 1)
    return total


def lint_game_xp(m: dict) -> list[str]:
    return [f"{gid}: its achievements pay {xp} points in all; the most a game may offer is {GAME_XP_MAX}"
            f" (STANDARDS §3b)" for gid in catalog_ids(m) if (xp := game_xp(gid)) > GAME_XP_MAX]


# STANDARDS §8 (2026-12-15, docs/audit/LESSONS.md): Sudoku, Dots and Boxes and Light Flip sized
# their board from the window WIDTH only, so on a PC window (~1540 x 720) it ran off the bottom.
_VIEWPORT = r"(?:get_viewport_rect\(\)|get_visible_rect\(\)|get_viewport\(\)\.size)"
_WIDTH_VAR = re.compile(r"var\s+(\w+)[^\n=]*=[^\n]*" + _VIEWPORT + r"[^\n]*\.x\b")
_WIDTH_DIRECT = re.compile(_VIEWPORT + r"(?:\.size)?\.x\b")
_BOARD_SIZE = re.compile(r"(?:var\s+)?(\w*(?:cell|tile|board|grid|square)\w*(?:size|side|px|_w))\b[^\n=]*=([^\n]*)", re.I)
_FUNC = re.compile(r"^(?:static )?func [^\n]*\n((?:[ \t][^\n]*\n|[ \t]*\n)*)", re.M)


def lint_board_width() -> list[str]:
    """A cell/tile/board size computed from the viewport width, in a function that never looks
    at the height. Cap it by the height left after the HUD. A size that is really meant to follow
    the width only (a single row) carries the comment `# width-only ok: <reason>` on its line."""
    warnings = []
    kit_names = {k.name for k in KITS}
    for f in sorted((ROOT / "scripts/games").rglob("*.gd")):
        if f.name in kit_names:
            continue
        text = f.read_text(encoding="utf-8")
        for fm in _FUNC.finditer(text):
            body = fm.group(1)
            if not re.search(_VIEWPORT, body) or re.search(r"\.y\b|height", body, re.I):
                continue
            width_vars = {m.group(1) for m in _WIDTH_VAR.finditer(body)}
            for bm in _BOARD_SIZE.finditer(body):
                rhs = bm.group(2)
                if "width-only ok" in rhs:
                    continue
                if _WIDTH_DIRECT.search(rhs) or any(re.search(r"\b%s\b" % v, rhs) for v in width_vars):
                    line = text.count("\n", 0, fm.start(1)) + body.count("\n", 0, bm.start()) + 1
                    warnings.append(f"{f.relative_to(ROOT).as_posix()}:{line}: {bm.group(1)} comes from the "
                                    "window width only -- cap it by the height too (STANDARDS §8; a PC window is ~1540 x 720)")
    return warnings


def lint_web_threads() -> list[str]:
    """CLAUDE.md "Web version": the browser build has no threads (Thread.start()
    never runs its function there), so a script that starts one needs a web branch."""
    errors = []
    for f in sorted((ROOT / "scripts").rglob("*.gd")):
        text = f.read_text(encoding="utf-8")
        if "Thread.new()" in text and 'OS.has_feature("web")' not in text:
            errors.append(f"{f.relative_to(ROOT).as_posix()}: starts a Thread with no "
                          'OS.has_feature("web") branch -- it would hang in the web build')
    return errors


# ---------------------------------------------------------------- commands

def cmd_sync(_args=None) -> None:
    m = load_manifest()
    cfg = read_config()
    base_url = (f"https://github.com/{cfg['GITHUB_OWNER']}/{cfg['GITHUB_REPO']}"
                f"/releases/download/{cfg['PACK_RELEASE_TAG']}/")
    ids = catalog_ids(m)
    for gid in ids:
        if gid not in m["games"]:
            m["games"][gid] = {"version": 1, "url": f"{base_url}{gid}.pck", "scene": scene_path(gid)}
            print(f"  added manifest entry for {gid}")
        else:
            entry = m["games"][gid]
            entry.setdefault("scene", scene_path(gid))
            wanted = f"{base_url}{gid}.pck"
            if entry.get("url") != wanted:
                entry["url"] = wanted
                print(f"  {gid}: url -> {wanted}")
    sync_layout_into_manifest(m)
    save_manifest(m)
    sync_home_kits(ids)
    new = render_presets(ids)
    if new != PRESETS.read_text(encoding="utf-8"):
        PRESETS.write_text(new, encoding="utf-8", newline="\n")
        print("  export_presets.cfg regenerated")
    cmd_check()


def about_game(line: str, gid: str) -> bool:
    """True when a check message is about this game (its id, its scripts, its media)."""
    return bool(re.search(r"(?:^|[\s\"'/(])%s(?:[:\s.\"'/)]|$)" % re.escape(gid), line))


def cmd_check(args=None) -> None:
    """`check` = everything. `check ID...` = only the lines about those games (the audit's
    "is this game clean?"); it fails only on their errors."""
    with remembered_reads():
        errors, warnings = validate()
    only = list(getattr(args, "ids", None) or [])
    if only:
        errors = [e for e in errors if any(about_game(e, g) for g in only)]
        warnings = [w for w in warnings if any(about_game(w, g) for g in only)]
    for w in warnings:
        print(f"  warning: {w}")
    for e in errors:
        print(f"  ERROR: {e}")
    if errors:
        raise ToolError(f"{len(errors)} problem(s) found")
    if only:
        print(f"OK -- {' '.join(only)}: no errors, {len(warnings)} warning(s)")
        return
    version, build = read_version()
    m = load_manifest()
    print(f"OK -- v{version} (build {build}), {len(live_ids(m))} games live"
          f" (+{len(archived_ids(m))} archived)")


# STANDARDS §19f: box counts per screen, taken with tools/shot.gd on a throwaway user:// folder.
BOX_STEPS = ROOT / "tools" / "box_steps.json"
BOX_SHAPES = (("phone 405x720", "405x720"), ("landscape 1280x720", "1280x720"), ("PC 1540x720", "1540x720"))


def box_hash(gid: str) -> str:
    """Changes when any of the game's own scripts changes (kit copies and translations left out)."""
    import hashlib
    h = hashlib.sha256()
    d = ROOT / "scripts/games" / gid
    for f in sorted(d.rglob("*.gd")) if d.is_dir() else []:
        if f.name in MENU_KIT_COPIES or f.name.endswith("_i18n.gd"):
            continue
        h.update(f.name.encode())
        h.update(f.read_bytes().replace(b"\r\n", b"\n"))
    return h.hexdigest()[:16]


def cmd_options_scan(args) -> None:
    sys.path.insert(0, str(ROOT / "tools"))
    import options_scan
    options_scan.main(set(args.ids))


def cmd_boxes(args) -> None:
    """Counts the boxes (STANDARDS §19f, max 3) on a game's screens at a phone, a sideways phone and
    a PC window, and saves games/<id>/review/box_report.json for `check`. The Landing is always
    counted; the steps that open the other screens (play, pause, pop-ups) are listed per game in
    tools/box_steps.json as tools/shot.gd steps, with `boxes:<screen>` where a count is taken.
    Runs Godot with a window on a throwaway user:// folder: the player's saves are never touched."""
    if os.name == "nt" and not getattr(args, "show", False) and os.environ.get("HUB_HIDDEN") != "1":
        # 2026-12-23: the windows open on a separate desktop, never on the owner's screen (--show to watch)
        code = hidden_desktop_run()
        sys.exit(1 if code is None else code)
    import hub_lints
    import tempfile
    m = load_manifest()
    steps_by_game = json.loads(BOX_STEPS.read_text(encoding="utf-8")) if BOX_STEPS.is_file() else {}
    failed = 0
    for gid in args.ids:
        if gid not in m["games"]:
            raise ToolError(f"unknown game {gid}")
        scene = m["games"][gid]["scene"]
        review = GAME_MEDIA / gid / "review"
        (review / "boxes").mkdir(parents=True, exist_ok=True)
        (review / ".gdignore").write_text("", encoding="utf-8")  # never imported, never in the pack
        # steps = ["close_info", "wait:40", "boxes:landing", "shot:landing"] + list(steps_by_game.get(gid, []))
        # 2026-12-23: a game with no steps of its own still gets the kit's "Choose how to play" screens
        # counted (shot.gd skips the ones it does not have). End dialogs stay per game.
        kit_setup = ["kit:setup_solo", "wait:20", "boxes:setup_solo", "shot:setup_solo", "back",
                     "kit:setup_multi", "wait:20", "boxes:setup_multi", "shot:setup_multi", "back"]
        # 2027-01-01: "until:" steps at the head of a game's list come before the Landing is shot (Chess 3D: the
        # Landing shows the 3D board, which a first start has to prepare).
        own = list(steps_by_game.get(gid, kit_setup))
        first = []
        while own and own[0].startswith("until:"):
            first.append(own.pop(0))
        steps = ["close_info"] + first + ["wait:40", "boxes:landing", "shot:landing"] + own
        screens: list[dict] = []
        for run, size in BOX_SHAPES:
            with tempfile.TemporaryDirectory() as tmp:
                (Path(tmp) / "Godot" / "app_userdata" / "Voodoo").mkdir(parents=True)
                out_dir = review / "boxes" / size
                ensure_cache()
                with GodotLock():
                    proc = subprocess.run([godot(), "--path", str(ROOT), "--audio-driver", "Dummy", "--resolution", size, "--position", "40,40",
                                           "--rendering-method", "forward_plus",
                                           "--script", "res://tools/shot.gd", "--", scene, str(out_dir), *steps],
                                          capture_output=True, text=True, encoding="utf-8", errors="replace",
                                          timeout=600, env={**os.environ, "APPDATA": tmp})
            out = proc.stdout + proc.stderr
            if "STEP FAILED" in out or "DONE" not in out:
                bad = [ln.strip() for ln in out.splitlines() if "STEP FAILED" in ln]
                if bad:
                    raise ToolError(f"{gid} ({run}): " + "; ".join(bad[:3]) + " -- fix the steps in tools/box_steps.json")
                raise ToolError(f"{gid} ({run}): Godot did not finish the run. Its last lines:\n  "
                                + "\n  ".join(out.strip().splitlines()[-6:]))
            for s in hub_lints.parse_box_output(out):
                screens.append({**s, "run": run})
        report = {"hash": box_hash(gid), "date": date.today().isoformat(), "screens": screens}
        (review / "box_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1) + "\n",
                                                encoding="utf-8", newline="\n")
        for s in screens:
            over = s["boxes"] > hub_lints.BOX_MAX
            failed += over
            print(f"  {'OVER' if over else 'ok  '} {gid} {s['id']} ({s['run']}): {s['boxes']} boxes"
                  + (": " + ", ".join(s["names"][:8]) if over else ""))
        print(f"  {gid}: report -> {(review / 'box_report.json').relative_to(ROOT)}; pictures in review/boxes/. "
              "Things a game draws itself are not counted: look at the pictures too.")
    if failed:
        raise ToolError(f"{failed} screen(s) over the 3-box budget (STANDARDS §19f)")


def cmd_products(_args) -> None:
    """Every Play product of the hub app (docs/BILLING.md): the hub subscription, nothing else
    since the two tiers (owner 2026-12-23; the $1/month game subscriptions are retired)."""
    rows = [("product_id", "type", "base_plan", "title", "price_usd", "offers"),
            (HUB_PRODUCT, "subscription", "monthly", "Viral Gaming Hub", HUB_PRICE_USD,
             "ONE offer: 15-day free trial, then $2.99/month for 3 billing periods (new subscribers)")]
    # One-time items (owner 2026-12-31): one product per chess set that can be bought. Price: the owner's, in Play Console.
    items = 0
    for f in sorted((ROOT / "games/chess_3d/sets").glob("*/set.json")):
        m = json.loads(f.read_text(encoding="utf-8"))
        if m.get("earnOnly"):
            continue
        for e in m.get("unlock", []):
            if isinstance(e, dict) and e.get("type") == "purchase":
                rows.append((str(e.get("sku", ITEM_PREFIXES[0] + str(m.get("id", "")))), "in-app product (one-time, non-consumable)", "",
                             "Chess 3D set: " + str(m.get("name", m.get("id", ""))), "", "not part of the subscription"))
                items += 1
    out = ROOT / "builds/play_products.csv"
    out.parent.mkdir(exist_ok=True)
    import csv
    with out.open("w", encoding="utf-8", newline="") as f:
        csv.writer(f).writerows(rows)
    print(f"  1 hub subscription, {items} one-time item(s) -> {out.relative_to(ROOT)}")


# The two tiers (owner 2026-12-23; the tracker's "Tier" column is the source): these 12 are a demo
# for everyone and full with the hub subscription. Every other public game is free.
STANDALONE_TIER = ("geometry_wars", "wolf_pack", "beached2", "death", "ink_ninja", "runner2",
                   "creation", "evolution", "voodoo_iq", "trace_it", "hue_hunt", "road_rage")


def cmd_tiers(args) -> None:
    """Shows what the manifest says about tiers; --apply writes the two tiers into it.
    LIVE THE MOMENT IT IS PUSHED TO MASTER: only after the 12 demo packs are published."""
    m = load_manifest()
    gone = set(archived_ids(m))
    counts = {"free": 0, "standalone": 0, "dev": 0, "to change": 0}
    seen = set()
    for cat in m.get("categories", []):
        for g in cat.get("games", []):
            gid = g.get("id")
            if not gid or gid in gone or gid in seen:
                continue
            seen.add(gid)
            want = {"tier": "standalone"} if gid in STANDALONE_TIER else {} if g.get("category") == "dev" else {"free": True}
            now = {k: g[k] for k in ("tier", "free") if g.get(k)}
            counts["standalone" if "tier" in want else "free" if want else "dev"] += 1
            if now != want:
                counts["to change"] += 1
                if args.apply:
                    g.pop("tier", None)
                    g.pop("free", None)
                    g.update(want)
    missing = [i for i in STANDALONE_TIER if i not in seen]
    if missing:
        raise ToolError("not in the catalog: " + ", ".join(missing))
    print("  " + ", ".join(f"{k}: {v}" for k, v in counts.items()))
    if args.apply:
        save_manifest(m)
        print("  manifest.json written (NOT pushed). Publish the demo packs first.")


def cmd_new_game(args) -> None:
    gid = args.id
    if not ID_RE.match(gid):
        raise ToolError("id must be lowercase letters, digits and underscores, starting with a letter")
    m = load_manifest()
    if gid in catalog_ids(m) or gid in m["games"]:
        raise ToolError(f"{gid} already exists")
    cats = {c["name"].lower(): c for c in m["categories"]}
    cat = cats.get(args.category.lower())
    if cat is None:
        raise ToolError(f"no category {args.category!r}; pick one of: " + ", ".join(c["name"] for c in m["categories"]))

    subs = {"{{ID}}": gid, "{{CLASS}}": camel(gid), "{{TITLE}}": args.title, "{{ICON}}": args.icon}
    targets = {
        "engine.gd.tmpl": ROOT / f"scripts/games/{gid}/{gid}_engine.gd",
        "game.gd.tmpl": ROOT / f"scripts/games/{gid}/{gid}_game.gd",
        "help.gd.tmpl": ROOT / f"scripts/games/{gid}/{gid}_help.gd",
        "scene.tscn.tmpl": ROOT / f"scenes/games/{gid}/{gid}.tscn",
    }
    for dest in targets.values():
        if dest.exists():
            raise ToolError(f"{dest.relative_to(ROOT)} already exists")
    for tmpl, dest in targets.items():
        text = (TEMPLATES / tmpl).read_text(encoding="utf-8")
        for k, v in subs.items():
            text = text.replace(k, v)
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(text, encoding="utf-8", newline="\n")
        print(f"  created {dest.relative_to(ROOT)}")

    # Layout D fields: the new category id (from the old group), tags, the date it was added.
    fresh = {"id": gid, "title": args.title, "icon": args.icon,
             "category": OLD_GROUP_TO_CATEGORY.get(cat.get("name", ""), CATEGORY_FALLBACK),
             "tags": [], "added": date.today().isoformat()}
    # Replace a "coming soon" placeholder of the same title if there is one.
    for g in cat["games"]:
        if not g.get("id") and g.get("title", "").lower() == args.title.lower():
            g.clear()
            # g.update({"id": gid, "title": args.title, "icon": args.icon})
            g.update(fresh)
            break
    else:
        # cat["games"].append({"id": gid, "title": args.title, "icon": args.icon})
        cat["games"].append(fresh)
    save_manifest(m)
    cmd_sync()
    print(f"\nNext: build the game in scripts/games/{gid}/, then `python tools/hub.py test {gid}`.")


def cmd_bump_pack(args) -> None:
    m = load_manifest()
    for gid in args.ids:
        if gid not in m["games"]:
            raise ToolError(f"unknown game {gid}")
        m["games"][gid]["version"] += 1
        m["games"][gid]["updated"] = date.today().isoformat()   # Home "Recently updated" (Layout D)
        print(f"  {gid}: version {m['games'][gid]['version']}")
    save_manifest(m)


def cmd_bump_app(args) -> None:
    version, build = read_version()
    major, minor, patch = (int(x) for x in version.split("."))
    if args.part == "major":
        major, minor, patch = major + 1, 0, 0
    elif args.part == "minor":
        minor, patch = minor + 1, 0
    else:
        patch += 1
    new_version = f"{major}.{minor}.{patch}"
    write_version(new_version, build + 1)
    print(f"  v{version} (build {build}) -> v{new_version} (build {build + 1})")
    # The new app carries newer shared code than any core pack so far: its core number goes
    # above them all, and it becomes the build the next core packs are made for.
    core = max([read_core()] + [int(e.get("version", 0)) for e in core_entries(load_manifest())]) + 1
    text = VERSION_GD.read_text(encoding="utf-8")
    VERSION_GD.write_text(re.sub(r"(?m)^const CORE := \d+", f"const CORE := {core}", text), encoding="utf-8", newline="\n")
    print(f"  core -> {core}")
    write_core_base()
    cmd_sync()


# ---- shared import cache (owner 2026-12-01)
## Every checkout (the main one and each worktree) points its .godot/imported at ONE
## folder beside the checkouts (<code>/.godot-shared/imported) through a directory
## junction, so a new worktree needs no hour-long re-import. Godot runs one at a time
## (a lock file in the shared folder; the OS frees it if the process dies).
## --fresh (or HUB_FRESH_CACHE=1) keeps this checkout's own private cache, for a branch
## whose import settings differ. Never delete .godot-shared.

FRESH_CACHE = os.environ.get("HUB_FRESH_CACHE") == "1"


def main_checkout() -> Path:
    try:
        common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT,
                                capture_output=True, text=True, check=True).stdout.strip()
        return Path(common).resolve().parent
    except (OSError, subprocess.CalledProcessError):
        return ROOT


def shared_cache_dir() -> Path:
    return main_checkout().parent / ".godot-shared" / "imported"


def _is_link(p: Path) -> bool:
    return p.is_symlink() or (hasattr(p, "is_junction") and p.is_junction())


def _make_link(link: Path, target: Path) -> None:
    link.parent.mkdir(parents=True, exist_ok=True)
    if os.name == "nt":
        r = subprocess.run(["cmd", "/c", "mklink", "/J", str(link), str(target)], capture_output=True, text=True)
        if r.returncode != 0:
            raise ToolError(f"could not link {link} -> {target}: {r.stdout}{r.stderr}")
    else:
        link.symlink_to(target, target_is_directory=True)


def link_shared_cache(checkout: Path = ROOT, adopt: bool = False, quiet: bool = False) -> str:
    """Points checkout/.godot/imported at the shared cache. A missing folder is linked
    straight away; a real folder only with adopt=True: it seeds the shared cache when
    that does not exist yet (a rename, instant), otherwise it is kept as imported.old
    (never deleted). Returns "linked" or "own"."""
    shared = shared_cache_dir()
    mine = checkout / ".godot" / "imported"
    if _is_link(mine):
        if mine.exists():
            return "linked"
        if mine.is_symlink():
            mine.unlink()
        else:
            os.rmdir(mine)   # a dangling junction: relink below
    if mine.exists():
        if not adopt:
            return "own"
        if not shared.exists():
            shared.parent.mkdir(parents=True, exist_ok=True)
            mine.rename(shared)
            if not quiet:
                print(f"  shared cache seeded from {mine}")
        else:
            old = mine.with_name("imported.old")
            if old.exists():
                raise ToolError(f"{old} is in the way: remove it by hand first")
            mine.rename(old)
            if not quiet:
                print(f"  kept the old cache as {old} (delete it by hand when you like)")
    elif not shared.exists():
        seed = main_checkout() / ".godot" / "imported"
        if seed.is_dir() and not _is_link(seed) and seed != mine:
            print(f"  seeding the shared cache from {seed} (a copy, once)...", flush=True)
            shutil.copytree(seed, shared)
        else:
            shared.mkdir(parents=True, exist_ok=True)
    _make_link(mine, shared)
    if not quiet:
        print(f"  {mine} -> {shared}")
    return "linked"


def _lock_file(fh, take: bool) -> None:
    if os.name == "nt":
        import msvcrt
        fh.seek(0)
        msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK if take else msvcrt.LK_UNLCK, 1)
    else:
        import fcntl
        fcntl.flock(fh, (fcntl.LOCK_EX | fcntl.LOCK_NB) if take else fcntl.LOCK_UN)


class GodotLock:
    """One Godot at a time on the shared cache; waits (and says so) while another runs.
    The OS drops the lock when its process ends, so a crash never leaves it stuck."""
    def __init__(self) -> None:
        self.fh = None

    def __enter__(self):
        if FRESH_CACHE:
            return self
        path = shared_cache_dir().parent / "godot.lock"
        path.parent.mkdir(parents=True, exist_ok=True)
        self.fh = open(path, "a+")
        said = False
        while True:
            try:
                _lock_file(self.fh, True)
                return self
            except OSError:
                if not said:
                    print("  another Godot run is using the shared cache: waiting...", flush=True)
                    said = True
                time.sleep(2)

    def __exit__(self, *exc):
        if self.fh:
            try:
                _lock_file(self.fh, False)
            except OSError:
                pass
            self.fh.close()
        return False


def lock_is_free() -> bool:
    path = shared_cache_dir().parent / "godot.lock"
    if not path.exists():
        return True
    with open(path, "a+") as fh:
        try:
            _lock_file(fh, True)
            _lock_file(fh, False)
            return True
        except OSError:
            return False


_cache_ready = False


# ---- files a game needs that are kept out of git (owner 2026-12-22: "the 3d model i supplied sometimes
# doesnt appear, and i get a cartoonish, big headed model")
## Beached 2's castaway plays Mixamo clips that Adobe lets a game ship but not publish as files, so
## games/beached2/models/mix/mixamo.res is in .gitignore. A checkout without it built a PC app or a pack with
## the cartoon stand-in. One copy now lives beside the shared import cache (<code>/.godot-shared/private/...);
## every Godot run brings it into the checkout (the newer file wins, so a rebake reaches the store), and a
## build that would ship the game without it stops.
PRIVATE_FILES = {"beached2": ["games/beached2/models/mix/mixamo.res"],
    "last_shift2": ["games/last_shift2/people/" + f for f in ("mixamo.res", "z_yaku.scn", "z_girl.scn", "z_cop.scn", "z_romero.scn", "z_parasite.scn")]}


def private_store() -> Path:
    return shared_cache_dir().parent / "private"


def sync_private() -> list[str]:
    """Copies each private file between this checkout and the store (newer wins). Returns the game ids
    that still lack a file."""
    lacking = []
    for gid, rels in PRIVATE_FILES.items():
        for rel in rels:
            here, kept = ROOT / rel, private_store() / rel
            try:
                if here.is_file() and (not kept.is_file() or here.stat().st_mtime > kept.stat().st_mtime + 1):
                    kept.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(here, kept)
                elif kept.is_file() and here.parent.is_dir() and (not here.is_file() or kept.stat().st_mtime > here.stat().st_mtime + 1):
                    shutil.copy2(kept, here)
            except OSError as e:
                print(f"  warning: could not copy {rel}: {e}")
            if not here.is_file() and gid not in lacking:
                lacking.append(gid)
    return lacking


def require_private(ids=None) -> None:
    """Pack, PC and web builds: stop when a game they carry lacks its private file."""
    lacking = [g for g in sync_private() if ids is None or g in ids]
    if lacking:
        files = ", ".join(r for g in lacking for r in PRIVATE_FILES[g])
        raise ToolError(f"{', '.join(lacking)}: missing {files} (kept out of git) and no copy in {private_store()} -- "
                        "copy it from a checkout that has it, or rebuild it (docs/claude/beached2.md); "
                        "without it the game ships its stand-in model")


def ensure_cache() -> None:
    global _cache_ready
    if _cache_ready or FRESH_CACHE:
        return
    _cache_ready = True
    link_shared_cache()
    sync_private()


def cmd_cache(args) -> None:
    if args.action == "link":
        for c in ([Path(x).resolve() for x in args.paths] or [ROOT]):
            print(f"{c}: {link_shared_cache(c, adopt=True)}")
        return
    shared = shared_cache_dir()
    mine = ROOT / ".godot" / "imported"
    print(f"shared cache: {shared} ({'exists' if shared.exists() else 'MISSING'})")
    if shared.exists():
        print(f"  files: {sum(1 for _ in shared.iterdir())}")
    if _is_link(mine):
        state = "linked to the shared cache" if mine.exists() else "BROKEN link (next Godot run relinks it)"
    else:
        state = "own private folder (hub.py cache link to share it)" if mine.exists() else "missing (next Godot run links it)"
    print(f"this checkout: {state}")
    print(f"lock: {'free' if lock_is_free() else 'HELD by a running Godot'}")


def cmd_tidy(args) -> None:
    """Old checkouts, published PC test builds and this checkout's leftovers (tools/tidy.py has the rules)."""
    import tidy
    private = {rel: (private_store() / rel).is_file() for rels in PRIVATE_FILES.values() for rel in rels}
    if tidy.run(ROOT, private, apply=args.apply, days=args.days):
        raise ToolError("some folders could not be removed (listed above)")


# ---- godot-driven commands

def godot() -> str:
    for candidate in (os.environ.get("GODOT"), str(KNOWN_GODOT), shutil.which("godot")):
        if candidate and Path(candidate).is_file():
            return candidate
    raise ToolError("Godot not found -- set the GODOT environment variable to the console .exe")


IMPORTED_AS = re.compile(r"\.godot/imported/([^\"]+-[0-9a-f]{32})\.")


def stale_imports() -> list[Path]:
    """Source files of this checkout whose copy in the shared import cache was made from another version:
    all checkouts write to the same file names, so another branch's --import replaces a changed picture by
    its own, and Godot does not notice (2026-12-27: a Throttle build with the old pictures in it)."""
    memo_path = ROOT / ".godot" / "source_md5.json"      # hashes by size and time, so only changed files are read again
    try:
        memo = json.loads(memo_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        memo = {}
    fresh, bad, ignored = {}, [], {}

    def is_ignored(folder: Path) -> bool:                 # a .gdignore here or above: Godot never imports it
        if folder == ROOT:
            return False
        if folder not in ignored:
            ignored[folder] = (folder / ".gdignore").is_file() or is_ignored(folder.parent)
        return ignored[folder]

    for top in ("assets", "games", "media", "scenes", "scripts"):
        for note in (ROOT / top).rglob("*.import"):
            src = note.with_suffix("")
            if is_ignored(note.parent):
                continue
            m = IMPORTED_AS.search(note.read_text(encoding="utf-8", errors="replace"))
            if not m or not src.is_file():
                continue
            st, key = src.stat(), src.relative_to(ROOT).as_posix()
            known = memo.get(key)
            if not known or known[:2] != [st.st_size, st.st_mtime_ns]:
                known = [st.st_size, st.st_mtime_ns, hashlib.md5(src.read_bytes()).hexdigest()]
            fresh[key] = known
            made_from = ROOT / ".godot" / "imported" / (m[1] + ".md5")
            try:
                if known[2] not in made_from.read_text(encoding="utf-8", errors="replace"):
                    bad.append(src)
            except OSError:
                bad.append(src)
    memo_path.write_text(json.dumps(fresh), encoding="utf-8")
    return bad


def freshen_imports(env: dict | None = None) -> None:
    """Before an export, with the lock held: imports again what another checkout replaced."""
    bad = stale_imports()
    if not bad:
        return
    print(f"  {len(bad)} imported files came from another checkout: importing them again")
    for src in bad:
        os.utime(src)            # a new time makes Godot compare the file itself
    subprocess.run([godot(), "--headless", "--path", str(ROOT), "--import"], capture_output=True,
                   env={**os.environ, **(env or {})})
    bad = stale_imports()
    if bad:
        raise ToolError(f"{len(bad)} files would go into the build in another checkout's version, first: "
                        + ", ".join(b.relative_to(ROOT).as_posix() for b in bad[:5]))


def run_godot(*args: str, timeout: int | None = 300, env: dict | None = None) -> tuple[int, str]:
    """Runs Godot headless on this checkout, on the shared import cache, one run at a time.
    An --import gets no time limit: cut short, its work would be lost (2026-12-01)."""
    ensure_cache()
    if "--import" in args:
        timeout = None
    with GodotLock():
        if any(a.startswith("--export") for a in args):
            freshen_imports(env)
        proc = subprocess.run([godot(), "--headless", "--path", str(ROOT), *args],
                              capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout,
                              env={**os.environ, **(env or {})})
    return proc.returncode, proc.stdout + proc.stderr


def run_android_export(kind: str, preset: str, out: Path, env: dict | None = None) -> tuple[int, str]:
    """A Gradle export of a standalone app. Godot can stay open after the file is written (2026-12-25: 32 minutes,
    holding the shared lock for every other session until the time limit), so this ends it once the file is new,
    has not changed for 60 seconds and opens as a zip. Only the Godot started here is ended."""
    ensure_cache()
    log_path = out.with_suffix(".log")
    with GodotLock():
        freshen_imports(env)
        started = time.time()
        with open(log_path, "wb") as fh:   # a file, not a pipe: a Gradle daemon keeps a pipe open
            proc = subprocess.Popen([godot(), "--headless", "--path", str(ROOT), kind, preset, str(out)],
                                    stdout=fh, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                                    env={**os.environ, **(env or {})})
            code, last, since = None, None, started
            while code is None:
                time.sleep(2)
                code = proc.poll()
                now = time.time()
                if out.is_file() and out.stat().st_mtime >= started:
                    state = (out.stat().st_size, out.stat().st_mtime)
                    if state != last:
                        last, since = state, now
                    elif code is None and now - since > 60 and zipfile.is_zipfile(out):
                        subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], capture_output=True)
                        proc.wait(30)
                        print("  Godot stayed open after writing the file: ended it")
                        code = 0
                if code is None and now - started > 3600:
                    subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], capture_output=True)
                    code = 1
    if code == 0 and last is None:
        code = 1   # nothing new was written: never pass off an older file
    return code, log_path.read_text(encoding="utf-8", errors="replace")


ERROR_RE = re.compile(r"SCRIPT ERROR|Parse Error|^ERROR:|Failed to load", re.M)
## Headless boots stop the engine while a music file still plays; the dummy audio
## driver never mixes again, so Godot reports that track as "still in use at exit".
## Harmless (a phone's OS just ends the process), and only accepted when a verbose
## re-run shows every leftover resource is a music file (STANDARDS §10, 2026-11-20).
STILL_IN_USE_RE = re.compile(r"^ERROR: \d+ resources? still in use at exit", re.M)
## Dec-2026 audit: the same holds for a recorded sound from the shared sound library
## (media/common/sfx/) that a game plays as it opens (a card game shuffles behind its Landing).
#MUSIC_RES_RE = re.compile(r"^Resource still in use: res://(media/hub/music/|media/common/music/|games/[a-z0-9_]+/music/)", re.M)
MUSIC_RES_RE = re.compile(r"^Resource still in use: res://(media/hub/music/|media/common/music/|games/[a-z0-9_]+/music/|media/common/sfx/)", re.M)


AUDIO_LEAK_CLASSES = {"AudioStreamOggVorbis", "AudioStreamPlaybackOggVorbis", "OggPacketSequence", "OggPacketSequencePlayback"}


def music_only_leak(scene: str) -> bool:
    """True when the only leftovers at exit are music files that were playing.
    Timing decides whether a track is playing at frame 60 and whether Godot's
    exit lines get printed, so up to 5 verbose re-runs look for the evidence:
    every "Resource still in use" line is a music file and every leaked
    instance is an Ogg audio stream / playback."""
    for _ in range(5):
        _, out = run_godot("--verbose", scene, "--quit-after", "60")
        lines = out.splitlines()
        left = [l for l in lines if l.startswith("Resource still in use:")]
        leaked = [m.group(1) for l in lines if (m := re.match(r"^Leaked instance: (\w+):", l))]
        if not left and not leaked:
            continue  # nothing printed this time: try again
        return all(MUSIC_RES_RE.match(l) for l in left) and all(c in AUDIO_LEAK_CLASSES for c in leaked)
    return False


def cmd_test(args) -> None:
    m = load_manifest()
    ids = args.ids or live_ids(m)
    scenes = [] if args.ids else ["res://scenes/hub/hub.tscn", "res://scenes/hub/options.tscn", "res://scenes/account/account.tscn",
              "res://scenes/hub/leaderboards.tscn", "res://scenes/hub/achievements.tscn",
              "res://scenes/hub/friends.tscn", "res://scenes/hub/multiplayer.tscn", "res://scenes/hub/profile.tscn"]
    scenes += [m["games"][gid]["scene"] for gid in ids]
    # First run imports any new files so the boots below see them.
    if not os.environ.get("HUB_IMPORTED"):   # set by a script whose step before this one just imported
        run_godot("--import", timeout=600)
    failed = 0
    for scene in scenes:
        _, out = run_godot(scene, "--quit-after", "60")
        problems = [line for line in out.splitlines() if ERROR_RE.search(line)]
        if problems and all(STILL_IN_USE_RE.match(p) for p in problems) and music_only_leak(scene):
            problems = []  # only a music track still playing at engine exit (see STILL_IN_USE_RE)
        print(("  FAIL " if problems else "  ok   ") + scene)
        for line in problems[:8]:
            print("         " + line)
        failed += bool(problems)
    if "voodoo_iq" in ids:
        failed += not iq_questions_ok()
    if failed:
        raise ToolError(f"{failed} scene(s) or check(s) failed")


def iq_questions_ok() -> bool:
    """IQ Test: a quick run of the question validator (every type, both languages: exactly one right answer).
    The full run is `node tools/iq_validate.mjs` (10,000 per type, a few minutes)."""
    node = shutil.which("node")
    if not node:
        print("  skipped: IQ question validator (Node isn't installed)")
        return True
    r = subprocess.run([node, str(ROOT / "tools" / "iq_validate.mjs"), "--n", "400"], capture_output=True, text=True, encoding="utf-8", cwd=ROOT)
    print(("  ok   " if r.returncode == 0 else "  FAIL ") + "IQ question validator")
    if r.returncode:
        print("\n".join("         " + x for x in r.stdout.splitlines() if not x.startswith(("ℹ", "✔")))[-3000:])
    return r.returncode == 0


def cmd_export(args) -> None:
    require_full_pictures()
    m = load_manifest()
    ids = live_ids(m) if args.all else args.ids
    if not ids:
        raise ToolError("name the games to export, or pass --all")
    names = pack_preset_names()
    require_private(ids)
    PACKS_OUT.mkdir(parents=True, exist_ok=True)
    for gid in ids:
        if gid not in names:
            raise ToolError(f"no export preset for {gid} -- run sync")
        out_path = PACKS_OUT / f"{gid}.pck"
        # The CLI path always wins over the preset's export_path; pass it explicitly.
        code, log = run_godot("--export-pack", names[gid], str(out_path))
        if code != 0 or not out_path.is_file():
            print(log)
            raise ToolError(f"export of {gid} failed")
        print(f"  {gid}: {out_path.relative_to(ROOT)} ({out_path.stat().st_size:,} bytes)")


# The release signing key lives OUTSIDE the repo, with its password in a
# small JSON file next to it. Losing it means installed apps can never be
# updated again (Android only accepts updates signed by the same key), so
# the user keeps a backup copy. Never commit either file.
RELEASE_KEY_INFO = Path(os.environ.get(
    "VOODOO_RELEASE_KEY", str(Path.home() / "Android" / "keystore" / "voodoo-release.json")))
BUILD_TOOLS = Path.home() / "Android" / "sdk" / "build-tools" / "34.0.0"


def release_signing_env() -> dict:
    if not RELEASE_KEY_INFO.is_file():
        raise ToolError(f"release key info not found at {RELEASE_KEY_INFO} -- see CLAUDE.md 'App signing'")
    info = json.loads(RELEASE_KEY_INFO.read_text(encoding="utf-8"))
    # Godot reads these instead of the (committed) export_presets.cfg, so the
    # password never lands in the repo.
    return {
        "GODOT_ANDROID_KEYSTORE_RELEASE_PATH": info["keystore"],
        "GODOT_ANDROID_KEYSTORE_RELEASE_USER": info["alias"],
        "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": info["password"],
    }


def cmd_apk(args) -> None:
    cmd_check()
    require_full_pictures()
    if not args.debug and not args.draft_legal:
        require_legal_clean()
    version, _ = read_version()
    apk = ROOT / "builds/game-hub.apk"
    apk.parent.mkdir(parents=True, exist_ok=True)   # a fresh worktree has no builds/ (2026-12-23)
    if args.debug:
        code, log = run_godot("--export-debug", ANDROID_PRESET, str(apk), timeout=900)
    else:
        code, log = run_godot("--export-release", ANDROID_PRESET, str(apk), timeout=900, env=release_signing_env())
    if code != 0 or not apk.is_file():
        print(log)
        raise ToolError("APK export failed")
    aapt = BUILD_TOOLS / "aapt.exe"
    if not args.debug and aapt.is_file():
        badging = subprocess.run([str(aapt), "dump", "badging", str(apk)], capture_output=True, text=True).stdout
        if "application-debuggable" in badging:
            raise ToolError("release APK is still marked debuggable")
    with zipfile.ZipFile(apk) as z:
        names = z.namelist()
    missing = [a for a in APK_ARCHES if not any(n.startswith(f"lib/{a}/") for n in names)]
    if missing:
        raise ToolError(f"APK is missing native libs for: {', '.join(missing)}")
    if not any(n.endswith("manifest.json") for n in names) and "assets/manifest.json" not in names:
        print("  warning: couldn't spot manifest.json inside the APK (it may be inside the .pck)")
    versioned = ROOT / f"builds/voodoo-v{version}.apk"
    shutil.copyfile(apk, versioned)
    print(f"  built {versioned.relative_to(ROOT)} ({versioned.stat().st_size:,} bytes), arches OK")


PLAY_KEY_INFO = Path(os.environ.get(
    "VIRAL_PLAY_KEY", str(Path.home() / "Android" / "keystore" / "viral-play-upload.json")))


# ---- native debug symbols in the Play bundle (2026-12-23, docs/claude/build-ship.md) ----
# Godot's template ships the engine library already stripped, so Gradle has nothing to extract and
# Play Console warns "native code without debug symbols". Godot publishes the unstripped libraries
# apart (Godot_native_debug_symbols.<ver>.template_release.android.zip). Their symbol tables, cut out
# once with the NDK (llvm-objcopy --only-keep-debug --strip-debug -> <abi>/<lib>.so.sym), live outside
# the repo; `aab` adds them to the finished bundle where Play reads them and signs the bundle again.
GODOT_SYMBOLS = Path(os.environ.get("HUB_GODOT_SYMBOLS", r"D:\code\worktrees\_godot_symbols\4.7.2.stable\sym"))
SYMBOLS_IN_BUNDLE = "BUNDLE-METADATA/com.android.tools.build.debugsymbols/"


def elf_build_id(data: bytes) -> str:
    """The GNU build id of a native library ('' when it has none): how Play pairs symbols with code."""
    at = data.find(b"\x04\x00\x00\x00\x14\x00\x00\x00\x03\x00\x00\x00GNU\x00")
    return data[at + 16:at + 36].hex() if at >= 0 else ""


def jarsigner() -> str:
    found = shutil.which("jarsigner")
    for base in (os.environ.get("JAVA_HOME", ""), r"C:\Program Files\Android\Android Studio\jbr"):
        exe = Path(base) / "bin" / "jarsigner.exe" if base else None
        if not found and exe and exe.is_file():
            found = str(exe)
    if not found:
        raise ToolError("jarsigner not found (set JAVA_HOME)")
    return found


def add_native_symbols(aab: Path, key: dict) -> str:
    """Adds the symbol table of every native library in the bundle (matched by build id) and signs
    the bundle again with the same Play upload key. Returns a line for the build log. Leaves the
    bundle alone, with the reason, when the symbols are missing or belong to another engine build."""
    import zipfile
    if not GODOT_SYMBOLS.is_dir():
        return f"no native debug symbols added: {GODOT_SYMBOLS} not found (docs/claude/build-ship.md)"
    with zipfile.ZipFile(aab) as z:
        libs = [n for n in z.namelist() if n.startswith("base/lib/") and n.endswith(".so")]
        add: list[tuple[str, Path]] = []
        for name in libs:
            abi, lib = name.split("/")[2], name.split("/")[-1]
            sym = GODOT_SYMBOLS / abi / (lib + ".sym")
            if not sym.is_file():
                return f"no native debug symbols added: {sym} missing"
            want = elf_build_id(z.read(name))
            if not want or elf_build_id(sym.read_bytes()) != want:
                return f"no native debug symbols added: {sym.name} ({abi}) is from another engine build than the bundle's {lib}"
            add.append((f"{SYMBOLS_IN_BUNDLE}{abi}/{lib}.sym", sym))
        if not add:
            return "no native debug symbols added: the bundle has no native libraries"
        tmp = aab.with_suffix(".symbols.tmp")
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as out:
            for item in z.infolist():
                n = item.filename
                if n.startswith(SYMBOLS_IN_BUNDLE) or (n.startswith("META-INF/") and n.rsplit(".", 1)[-1] in ("SF", "RSA", "DSA", "EC", "MF")):
                    continue   # the old signature no longer fits; old symbols are replaced
                out.writestr(item, z.read(n))
            for arc, sym in add:
                out.write(sym, arc)
    env = {**os.environ, "HUB_AAB_STOREPASS": key["password"]}
    done = subprocess.run([jarsigner(), "-keystore", key["keystore"], "-storepass:env", "HUB_AAB_STOREPASS",
                           "-sigalg", "SHA256withRSA", "-digestalg", "SHA-256", str(tmp), key["alias"]],
                          capture_output=True, text=True, env=env)
    check = subprocess.run([jarsigner(), "-verify", str(tmp)], capture_output=True, text=True)
    if done.returncode != 0 or "jar verified" not in check.stdout:
        tmp.unlink(missing_ok=True)
        raise ToolError("signing the bundle again after adding the symbols failed: " + (done.stdout + done.stderr).strip()[-400:])
    tmp.replace(aab)
    return f"native debug symbols added for {len(add)} libraries ({', '.join(sorted({a.split('/')[2] for a, _ in add}))}), bundle signed again"


def cmd_aab(args) -> None:
    """Android App Bundle for Google Play (package com.viral.gamehub), signed with the
    Play *upload* key (viral-play-upload.*, outside the repo; back it up). Needs the
    Gradle build template in android/build (gitignored; Project > Install Android Build Template)."""
    cmd_check()
    require_full_pictures()
    if not args.draft_legal:
        require_legal_clean()
    if not PLAY_KEY_INFO.is_file():
        raise ToolError(f"Play upload key info not found at {PLAY_KEY_INFO}")
    if not (ROOT / "android" / "build" / "build.gradle").is_file():
        raise ToolError("Android build template missing: extract export_templates/<ver>/android_source.zip into android/build")
    info = json.loads(PLAY_KEY_INFO.read_text(encoding="utf-8"))
    env = {
        "GODOT_ANDROID_KEYSTORE_RELEASE_PATH": info["keystore"],
        "GODOT_ANDROID_KEYSTORE_RELEASE_USER": info["alias"],
        "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": info["password"],
    }
    version, build = read_version()
    aab = ROOT / "builds/viral-gamehub.aab"
    aab.parent.mkdir(parents=True, exist_ok=True)   # a fresh worktree has no builds/ (2026-12-23)
    code, log = run_godot("--export-release", PLAY_PRESET, str(aab), timeout=1800, env=env)
    if code != 0 or not aab.is_file():
        print(log)
        raise ToolError("AAB export failed")
    print("  " + add_native_symbols(aab, info))
    versioned = ROOT / f"builds/viral-gamehub-v{version}-b{build}.aab"
    shutil.copyfile(aab, versioned)
    print(f"  built {versioned.relative_to(ROOT)} ({versioned.stat().st_size:,} bytes), version code {build}")


def cmd_solo(args) -> None:
    """A standalone app's Android App Bundle for Google Play (STANDALONE: its own package,
    version code and files), signed with the Play *upload* key like the hub's bundle.
    Play App Signing re-signs it; one upload key serves every app of the account."""
    gid = args.id
    if gid not in STANDALONE:
        raise ToolError(f"{gid} is not a standalone app (STANDALONE in tools/hub.py): {', '.join(STANDALONE)}")
    v = STANDALONE[gid]
    cmd_check()
    require_full_pictures()
    if not args.draft_legal:
        require_legal_clean()
    if not (ROOT / "android" / "build" / "build.gradle").is_file():
        raise ToolError("Android build template missing: extract export_templates/<ver>/android_source.zip into android/build")
    out_dir = ROOT / "builds" / "solo" / gid
    out_dir.mkdir(parents=True, exist_ok=True)
    if args.debug:
        out = out_dir / f"{v['aab']}-debug.apk"
        # A debug APK of the same preset, for a phone test before the bundle goes to Play.
        # The preset asks for a bundle (export_format=1) and Godot then refuses an .apk name: this run only
        # gets the APK format (2026-12-25; --debug had never worked before).
        before = PRESETS.read_bytes()
        text = before.decode("utf-8")
        at = text.index(f'name="{v["preset"]}"')
        key = "gradle_build/export_format=1"
        if key not in text[at:]:
            raise ToolError(f"{v['preset']}: no {key} line")
        try:
            PRESETS.write_bytes((text[:at] + text[at:].replace(key, "gradle_build/export_format=0", 1)).encode("utf-8"))
            code, log = run_android_export("--export-debug", v["preset"], out)
        finally:
            PRESETS.write_bytes(before)
    else:
        if not PLAY_KEY_INFO.is_file():
            raise ToolError(f"Play upload key info not found at {PLAY_KEY_INFO}")
        info = json.loads(PLAY_KEY_INFO.read_text(encoding="utf-8"))
        env = {
            "GODOT_ANDROID_KEYSTORE_RELEASE_PATH": info["keystore"],
            "GODOT_ANDROID_KEYSTORE_RELEASE_USER": info["alias"],
            "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": info["password"],
        }
        out = out_dir / f"{v['aab']}.aab"
        # code, log = run_godot("--export-release", v["preset"], str(out), timeout=1800, env=env)
        # 2026-12-23: 30 minutes ran out while another checkout was using Godot too.
        code, log = run_android_export("--export-release", v["preset"], out, env=env)
    if code != 0 or not out.is_file():
        print(log)
        raise ToolError("standalone export failed")
    if args.debug:
        print(f"  built {out.relative_to(ROOT)} ({out.stat().st_size:,} bytes), debug test build")
        return
    print("  " + add_native_symbols(out, info))   # as the hub's bundle: Play's "no debug symbols" warning
    versioned = out_dir / f"{v['aab']}-v{v['version_name']}-b{v['version_code']}.aab"
    shutil.copyfile(out, versioned)
    with zipfile.ZipFile(versioned) as z:
        names = z.namelist()
    # strays = sorted({n.split("/")[4] for n in names
    #                  if re.match(r"base/assets/(scripts|scenes)/games/[^/]+/", n) and n.split("/")[4] != gid})
    # 2026-12-23: the files sit in the install-time asset pack, not in base/.
    found = [re.match(r"(?:base|assetPackInstallTime)/assets/(?:scripts/games|scenes/games|games)/([^/]+)/", n) for n in names]
    strays = sorted({m.group(1) for m in found if m and m.group(1) != gid})
    if strays:
        raise ToolError(f"other games' files are inside the bundle: {', '.join(strays)}")
    print(f"  built {versioned.relative_to(ROOT)} ({versioned.stat().st_size:,} bytes), "
          f"package {v['package']}, version code {v['version_code']}")


PC_DIR = Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "VoodooGameHub"
PC_PRESET = "WindowsTest"  # all_resources: every game bundled, no downloads
# 2027-01-01: the whole hub is a 680 MB file now and the export took 1156 s on the owner's PC; at 900 s the tool gave up
# and left a half-written Voodoo.pck*.tmp behind (2026-12-29 and 2027-01-01).
PC_EXPORT_TIMEOUT = 2400


def cmd_pc(_args) -> None:
    """Windows build for playtesting on this PC. Games are bundled, so it
    runs the current source -- including changes not yet published -- and
    downloads a game's pack once a newer one is published (Catalog._pc_overlay)."""
    require_full_pictures()
    require_private()
    PC_DIR.mkdir(parents=True, exist_ok=True)
    exe = PC_DIR / "Voodoo.exe"
    code, log = run_godot("--export-debug", PC_PRESET, str(exe), timeout=PC_EXPORT_TIMEOUT)
    if code != 0 or not exe.is_file():
        print(log)
        raise ToolError("Windows export failed")
    # Ask Windows: the Desktop is often redirected (e.g. into OneDrive)
    desktop = subprocess.run(
        ["powershell", "-NoProfile", "-Command", "[Environment]::GetFolderPath('Desktop')"],
        capture_output=True, text=True).stdout.strip()
    brand = read_brand()
    shortcut = Path(desktop or Path.home() / "Desktop") / f"{brand}.lnk"
    icon = PC_DIR / "icon.ico"
    try:  # the exported .exe carries Godot's icon; give the shortcut ours (the owner's skull-V, assets/pc_icon.png)
        from PIL import Image
        pc_png = ROOT / "assets" / "pc_icon.png"
        Image.open(pc_png if pc_png.is_file() else ROOT / "assets" / "icon.png").save(icon, sizes=[(256, 256), (64, 64), (32, 32), (16, 16)])
    except Exception:  # noqa: BLE001 -- Pillow missing: fall back to the exe icon
        pass
    ps = (
        "$s = (New-Object -ComObject WScript.Shell).CreateShortcut('{lnk}');"
        "$s.TargetPath = '{exe}'; $s.WorkingDirectory = '{dir}';"
        "$s.Description = '{brand} (PC test build)';"
        "{icon_line}$s.Save()"
    ).format(lnk=shortcut, exe=exe, dir=PC_DIR, brand=brand,
             icon_line=f"$s.IconLocation = '{icon}';" if icon.is_file() else f"$s.IconLocation = '{exe},0';")
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
    print(f"  built {exe}")
    print(f"  shortcut: {shortcut}")


PC_README = """{title} - PC test build v{version}
=========================================

1. Unzip this whole folder anywhere (Desktop, USB stick...). Keep
   Voodoo.exe and Voodoo.pck together.
2. Double-click Voodoo.exe.
   Windows may say "Windows protected your PC" (the file isn't signed):
   click "More info" -> "Run anyway".

Every game is built in, so it plays offline. When a newer version of a
game comes out, it downloads the next time you open that game (or from
Options > Game updates). Sign-in, leaderboards, friends and online play
need an internet connection.

Saves and settings live on each PC in
   %APPDATA%\\Godot\\app_userdata\\Voodoo
Delete that folder to start fresh.

"Voodoo.exe needs SSE4.2" or a CPU error? That PC is older: run
Voodoo-older-PCs.exe instead (the same game, 32-bit, works on any PC).

Voodoo.console.exe is the same game with a log window, for reporting
problems. The window is phone-shaped; drag its edges to resize, or use
the in-game settings tab to rotate.
"""


def _template_dir() -> Path:
    """Godot's export templates for the engine version hub.py runs."""
    base = Path(os.environ.get("APPDATA", "")) / "Godot" / "export_templates"
    out = subprocess.run([godot(), "--version"], capture_output=True, text=True).stdout.strip()
    m = re.match(r"(\d+\.\d+(?:\.\d+)?)\.(\w+)", out)
    d = base / f"{m.group(1)}.{m.group(2)}" if m else None
    if d is None or not d.is_dir():
        raise ToolError(f"export templates not found for Godot '{out}' in {base}")
    return d


def cmd_pc_zip(_args) -> None:
    """The PC build as a zip to copy to other Windows PCs for testing.

    Godot 4.5+ 64-bit builds refuse CPUs without SSE4.2 (roughly pre-2011);
    its 32-bit build only needs SSE2. The .pck holds no CPU code, so the zip
    also carries the 32-bit engine as Voodoo-older-PCs.exe beside a copy of
    the same .pck (an exe loads the .pck with its own name)."""
    cmd_pc(_args)
    shutil.copyfile(_template_dir() / "windows_debug_x86_32.exe", PC_DIR / "Voodoo-older-PCs.exe")
    shutil.copyfile(PC_DIR / "Voodoo.pck", PC_DIR / "Voodoo-older-PCs.pck")
    version, _ = read_version()
    out_dir = ROOT / "builds"
    out_dir.mkdir(exist_ok=True)
    folder = read_brand().replace(" ", "")
    zip_path = out_dir / f"{folder}-PC-v{version}.zip"
    import zipfile
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for name in ["Voodoo.exe", "Voodoo.pck", "Voodoo.console.exe", "Voodoo-older-PCs.exe",
                     "Voodoo-older-PCs.pck", "icon.ico"]:
            f = PC_DIR / name
            if f.is_file():
                z.write(f, f"{folder}/{name}")
        z.writestr(f"{folder}/README.txt", PC_README.format(title=read_brand().upper(), version=version))
    print(f"  zip: {zip_path} ({zip_path.stat().st_size // (1024 * 1024)} MB)")


# ---- web build (Safari on iPhone, any browser)

WEB_PRESET = "Web"  # all_resources: every game bundled, like the PC build
# 2026-12-15: one file grew to 186 MB and GitHub refuses files over 100 MB. `web` now
# exports the Web preset as the hub alone (index.pck) and the games as extra files
# games-1.pck, games-2.pck... of about WEB_CHUNK_MB each (as many as needed), through
# presets it writes for the export only. The page downloads them all before the
# engine starts; Catalog mounts them (web.gd mount_game_packs).
WEB_CHUNK_MB = 80
WEB_FILE_LIMIT = 100 * 1024 * 1024  # GitHub refuses bigger files
WEB_GAME_DIRS = ("games", "scenes/games", "scripts/games")
WEB_OUT = ROOT / "builds/web"
WEB_SITE = ROOT / "docs/play"  # GitHub Pages serves docs/ from master
WEB_URL = "https://voodoo-nicolas.github.io/voodoo-game-hub/play/"
WEB_FONTS = ROOT / "assets/web_fonts"
# The BMP characters whose default look is emoji (Unicode's
# Emoji_Presentation=Yes); every other BMP symbol (▶ ♠ ★ ←) is plain text.
# Nearly everything from U+1F000 up is emoji.
_EMOJI_BMP = [(0x231A, 0x231B), (0x23E9, 0x23EC), (0x23F0, 0x23F0), (0x23F3, 0x23F3), (0x25FD, 0x25FE),
              (0x2614, 0x2615), (0x2648, 0x2653), (0x267F, 0x267F), (0x2693, 0x2693), (0x26A1, 0x26A1),
              (0x26AA, 0x26AB), (0x26BD, 0x26BE), (0x26C4, 0x26C5), (0x26CE, 0x26CE), (0x26D4, 0x26D4),
              (0x26EA, 0x26EA), (0x26F2, 0x26F3), (0x26F5, 0x26F5), (0x26FA, 0x26FA), (0x26FD, 0x26FD),
              (0x2705, 0x2705), (0x270A, 0x270B), (0x2728, 0x2728), (0x274C, 0x274C), (0x274E, 0x274E),
              (0x2753, 0x2755), (0x2757, 0x2757), (0x2795, 0x2797), (0x27B0, 0x27B0), (0x27BF, 0x27BF),
              (0x2B1B, 0x2B1C), (0x2B50, 0x2B50), (0x2B55, 0x2B55)]
_EMOJI_JOINERS = [0x200D, 0xFE0F, 0x20E3]  # zero-width joiner, emoji variation selector, keycap
# Characters neither font has, drawn with a look-alike from the symbols font
# (Android finds them in the phone's own fonts): ⤒ -> ⬆, fullwidth ＋ － -> + −.
_WEB_ALIASES = {0x2912: 0x2B06, 0xFF0B: 0x2B, 0xFF0D: 0x2212}


def _web_used_chars() -> tuple[set[int], set[int]]:
    """Every character past Latin Extended-B in the app's code, scenes and
    data, plus the ones written with U+FE0F (emoji look) after them."""
    used: set[int] = set()
    as_emoji: set[int] = set()
    files = [MANIFEST, *ROOT.glob("scenes/**/*.tscn")]
    files += [p for p in ROOT.glob("scripts/**/*") if p.suffix in (".gd", ".json")]
    for f in files:
        text = f.read_text(encoding="utf-8", errors="ignore")
        for i, ch in enumerate(text):
            if ord(ch) >= 0x250:
                used.add(ord(ch))
                if ch == "\ufe0f" and i > 0:
                    as_emoji.add(ord(text[i - 1]))
    return used, as_emoji


def _font_tools():
    try:
        from fontTools import subset
        from fontTools.ttLib import TTFont
    except ImportError:
        raise ToolError("needs fontTools: python -m pip install --user fonttools") from None
    return subset, TTFont


def cmd_web_fonts(args) -> None:
    """A browser page can't use the phone's fonts, so the web build carries
    its own emoji and symbol fonts (scripts/common/web.gd), cut down to the
    characters the app uses. Rerun when `web` reports new ones."""
    subset, TTFont = _font_tools()
    emoji_src, symbols_src = Path(args.emoji), Path(args.symbols)
    emoji_has = set(TTFont(emoji_src).getBestCmap())
    symbols_has = set(TTFont(symbols_src).getBestCmap())
    used, as_emoji = _web_used_chars()
    emoji, symbols, neither = set(_EMOJI_JOINERS), set(), []
    aliases: dict[int, int] = {}
    for cp in sorted(used | as_emoji):
        if cp in _EMOJI_JOINERS:
            continue
        # Each character goes in one font only, so which font draws it never
        # depends on the order Godot tries them in.
        emoji_look = cp >= 0x1F000 or cp in as_emoji or any(a <= cp <= b for a, b in _EMOJI_BMP)
        if cp in emoji_has and (emoji_look or cp not in symbols_has):
            emoji.add(cp)
        elif cp in symbols_has:
            symbols.add(cp)
        elif cp in _WEB_ALIASES and _WEB_ALIASES[cp] in symbols_has:
            aliases[cp] = _WEB_ALIASES[cp]
        elif cp >= 0x2000:
            neither.append(cp)
    WEB_FONTS.mkdir(parents=True, exist_ok=True)
    for src, chars, out in ((emoji_src, emoji, "emoji.ttf"), (symbols_src, symbols, "symbols.ttf")):
        font_aliases = aliases if out == "symbols.ttf" else {}
        opts = subset.Options()
        opts.layout_features = ["*"]  # keeps ZWJ sequences and keycaps
        opts.name_IDs = ["*"]  # keeps the copyright and license entries
        opts.name_languages = ["*"]
        opts.notdef_outline = True
        font = TTFont(src)
        src_cmap = font.getBestCmap()
        alias_glyphs = {cp: src_cmap[target] for cp, target in font_aliases.items()}
        sub = subset.Subsetter(opts)
        sub.populate(unicodes=chars, glyphs=list(alias_glyphs.values()))
        sub.subset(font)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap.update(alias_glyphs)
        font.save(WEB_FONTS / out)
        print(f"  {out}: {len(chars) + len(alias_glyphs)} characters, {(WEB_FONTS / out).stat().st_size:,} bytes")
    if neither:
        print("  in neither font (fine if Godot's default font has them): "
              + " ".join(f"{chr(cp)} U+{cp:04X}" for cp in neither))


def _web_missing_chars() -> list[int]:
    """Characters the app uses that neither bundled web font has (Godot's
    default font covers Latin, Greek, Cyrillic and common punctuation)."""
    try:
        _, TTFont = _font_tools()
    except ToolError as e:
        print(f"  (skipping the font check: {e})")
        return []
    have: set[int] = set(_EMOJI_JOINERS)
    for name in ("emoji.ttf", "symbols.ttf"):
        if (WEB_FONTS / name).is_file():
            have |= set(TTFont(WEB_FONTS / name).getBestCmap())
    used, _ = _web_used_chars()
    return sorted(cp for cp in used if cp >= 0x2000 and cp not in have)


def _web_exported_size(path: Path) -> int:
    """Roughly what one file adds to a pack: its imported copy when Godot imports
    it (the biggest one in this checkout's cache: a pack takes one per platform),
    else the file itself."""
    imp = path.with_name(path.name + ".import")
    if imp.is_file():
        text = imp.read_text(encoding="utf-8", errors="replace")
        if re.search(r'(?m)^importer="skip"', text):
            return 0
        dests = re.findall(r'"res://(\.godot/imported/[^"]+)"', text)
        return max([(ROOT / d).stat().st_size for d in set(dests) if (ROOT / d).is_file()], default=0)
    return path.stat().st_size


def _web_tree_size(folder: Path) -> int:
    """A folder's share of a pack; folders with a .gdignore (review shots) never ship."""
    if (folder / ".gdignore").exists():
        return 0
    return sum(_web_tree_size(f) if f.is_dir() else _web_exported_size(f)
               for f in folder.iterdir() if f.is_dir() or f.suffix not in (".import", ".uid"))


def web_chunks() -> list[list[str]]:
    """The game files of the web build: game folders (and, in the first, the shared
    sound and sprite libraries as "*") packed biggest-first into files of about
    WEB_CHUNK_MB each."""
    sizes: dict[str, int] = {}
    for top in WEB_GAME_DIRS:
        for d in (ROOT / top).iterdir() if (ROOT / top).is_dir() else []:
            if d.is_dir():
                sizes[d.name] = sizes.get(d.name, 0) + _web_tree_size(d)
    used = {f.split("/")[3] for gid in sizes for f in game_sprites(gid)[0]}
    shared = _web_tree_size(SFX_LIB) + sum(_web_tree_size(d) for d in SPRITE_DIR.iterdir()
                                           if d.is_dir() and d.name in used) if SPRITE_DIR.is_dir() else 0
    cap = WEB_CHUNK_MB * 1_000_000
    chunks: list[list[str]] = [["*"]]
    room = [cap - shared]
    for gid in sorted(sizes, key=lambda g: (-sizes[g], g)):
        i = next((i for i, r in enumerate(room) if r >= sizes[gid]), None)
        if i is None:
            chunks.append([])
            room.append(cap)
            i = len(chunks) - 1
        chunks[i].append(gid)
        room[i] -= sizes[gid]
    return chunks


def web_presets(chunks: list[list[str]]) -> str:
    """export_presets.cfg for the web export only: the Web preset as the hub alone
    (like the APK) and one WebGames<n> preset per game file (like a game pack)."""
    presets = split_presets(PRESETS.read_text(encoding="utf-8"))
    web = next((p for p in presets if p["name"] == WEB_PRESET), None)
    if web is None:
        raise ToolError(f"no {WEB_PRESET} preset in export_presets.cfg")
    body = web["body"]
    m = re.search(r'(?m)^exclude_filter="(.*)"$', body)
    unused_sprites = [p.strip() for p in (m.group(1) if m else "").split(",")
                      if p.strip().startswith("media/common/sprites/")]
    hub_only = 'exclude_selected_resources'
    body = re.sub(r'(?m)^export_filter=.*$', f'export_filter="{hub_only}"', body, count=1)
    body = re.sub(r'(?m)^include_filter=.*$', 'include_filter=""', body, count=1)
    body = re.sub(r'(?m)^exclude_filter=.*$', 'exclude_filter="' + ", ".join(
        f"{top}/*" for top in WEB_GAME_DIRS) + ', media/common/sfx/*, media/common/sprites/*"', body, count=1)
    split = re.split(r"(?m)^\[preset\.\d+\.options\][ \t]*$", body, maxsplit=1)
    options = split[1] if len(split) > 1 else "\n"
    out =[p["body"] if p is not web else body for p in presets]
    n = len(presets)
    for k, chunk in enumerate(chunks, 1):
        inc = [f"{top}/{gid}/*" for gid in chunk if gid != "*" for top in WEB_GAME_DIRS]
        if "*" in chunk:
            inc += ["media/common/sfx/*", "media/common/sprites/*"]
        out.append(f'''[preset.{n}]

name="WebGames{k}"
platform="Web"
runnable=false
advanced_options=false
dedicated_server=false
custom_features="game_pack"
export_filter="resources"
export_files=PackedStringArray()
include_filter="{", ".join(inc)}"
exclude_filter="{", ".join([PACK_EXCLUDE] + unused_sprites)}"
export_path="builds/web/games-{k}.pck"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.{n}.options]
{options}''')
        n += 1
    return "\n".join(b.rstrip("\n") + "\n" for b in out)


## Loads the game files beside the main one: the engine starts only once all are in
## (Godot's own startGame waits for index.pck alone). They land at /games-<n>.pck.
WEB_PAGE_PATCH = """\t\tconst GAME_PACKS = %s;  // hub.py web: the games, in files under GitHub's 100 MB limit
\t\tconst gamePacks = GAME_PACKS.map((f) => engine.preloadFile(f, '/' + f));
\t\tconst startEngine = engine.start.bind(engine);
\t\tengine.start = (override) => Promise.all(gamePacks).then(() => startEngine(override));
"""


def cmd_web(args) -> None:
    """The browser version: every game bundled into one page, for iPhones
    (Safari) and anything else with a browser: the hub in index.pck, the games in
    games-<n>.pck beside it (web_chunks). --publish copies it into
    docs/play/, which GitHub Pages serves once the commit is pushed."""
    missing = _web_missing_chars()
    if missing:
        listed = " ".join(f"{chr(cp)} U+{cp:04X}" for cp in missing)
        # 2026-10-28: a rebuild went live with this as a warning and 157 of
        # Creation's 263 items showed as boxes on iPhones.
        if args.publish and not args.allow_missing:
            raise ToolError("not in the web fonts, would show as boxes on iPhones -- rerun web-fonts "
                            "(or --allow-missing if Godot's default font has them): " + listed)
        print("  warning: not in the web fonts, may show as boxes -- rerun web-fonts: " + listed)
    require_private()
    if WEB_OUT.exists():
        shutil.rmtree(WEB_OUT)
    WEB_OUT.mkdir(parents=True)
    (WEB_OUT / ".gdignore").touch()  # or Godot imports the exported icons into later builds
    # code, log = run_godot("--export-release", WEB_PRESET, str(WEB_OUT / "index.html"), timeout=900)
    # if code != 0 or not (WEB_OUT / "index.wasm").is_file():
    #     print(log)
    #     raise ToolError("web export failed")
    chunks = web_chunks()
    saved = PRESETS.read_text(encoding="utf-8")
    try:
        PRESETS.write_text(web_presets(chunks), encoding="utf-8", newline="\n")
        code, log = run_godot("--export-release", WEB_PRESET, str(WEB_OUT / "index.html"), timeout=900)
        if code != 0 or not (WEB_OUT / "index.wasm").is_file():
            print(log)
            raise ToolError("web export failed")
        for k in range(1, len(chunks) + 1):
            out = WEB_OUT / f"games-{k}.pck"
            code, log = run_godot("--export-pack", f"WebGames{k}", str(out), timeout=900)
            if code != 0 or not out.is_file():
                print(log)
                raise ToolError(f"web export of {out.name} failed")
    finally:
        PRESETS.write_text(saved, encoding="utf-8", newline="\n")
    packs = [f"games-{k}.pck" for k in range(1, len(chunks) + 1)]
    # Godot titles the page with config/name, which stays "Voodoo" (the PC
    # save folder): show Brand.NAME on the tab and under the Home Screen icon.
    page = WEB_OUT / "index.html"
    html = page.read_text(encoding="utf-8")
    name = read_brand()
    html, n = re.subn(r"<title>[^<]*</title>", f'<title>{name}</title>\n\t\t'
                      f'<meta name="apple-mobile-web-app-title" content="{name}">', html, count=1)
    if n != 1:
        raise ToolError("couldn't find <title> in the exported index.html")
    # The game files: their sizes for the progress bar, and loaded before the engine starts.
    m = re.search(r'"fileSizes":\{([^}]*)\}', html)
    if not m:
        raise ToolError("couldn't find fileSizes in the exported index.html")
    sizes = m.group(1) + "".join(f',"{p}":{(WEB_OUT / p).stat().st_size}' for p in packs)
    html = html[:m.start(1)] + sizes + html[m.end(1):]
    html, n = re.subn(r"(?m)^(\s*)engine\.startGame\(\{",
                      lambda s: (WEB_PAGE_PATCH % json.dumps(packs)) + s.group(0), html, count=1)
    if n != 1:
        raise ToolError("couldn't find engine.startGame in the exported index.html")
    page.write_text(html, encoding="utf-8", newline="\n")
    built = sorted(WEB_OUT.glob("index.*")) + [WEB_OUT / p for p in packs]
    for f in built:
        print(f"  {f.relative_to(ROOT)} ({f.stat().st_size:,} bytes)")
    too_big = [f.name for f in built if f.stat().st_size >= WEB_FILE_LIMIT]
    if too_big:
        raise ToolError("over GitHub's 100 MB file limit: " + ", ".join(too_big) +
                        " -- lower WEB_CHUNK_MB, or shrink more (web_shrink.py)")
    if not args.publish:
        print("  try it: python -m http.server 8060 --directory builds/web  ->  http://localhost:8060")
        return
    WEB_SITE.mkdir(parents=True, exist_ok=True)
    for old in list(WEB_SITE.glob("index.*")) + list(WEB_SITE.glob("games-*.pck")):
        old.unlink()
    for f in built:
        shutil.copyfile(f, WEB_SITE / f.name)
    for lic in WEB_FONTS.glob("*LICENSE*"):
        shutil.copyfile(lic, WEB_SITE / lic.name)
    print(f"  copied into {WEB_SITE.relative_to(ROOT)} -- commit and push, then it's live at {WEB_URL}")


# ---- translations

I18N_MASTER = ROOT / "tools/i18n/es.json"
I18N_GAMES = ROOT / "tools/i18n/es_games.json"        # {game id: {English: Spanish}}: a line whose Spanish differs in one game
COMMON_STRINGS_GD = ROOT / "scripts/common/strings_es.gd"
_LITERAL_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')
# Obviously-not-UI literals: paths, identifiers, theme keys, formats with no words.
_NOT_TEXT_RE = re.compile(r'^(res://|user://|https?://|wss://|/|[a-z_0-9./:-]+$|[A-ZÑ]{2,}$|[A-Z][a-z]+[A-Z][A-Za-z]*$|[^A-Za-z]*$)')


def _gd_unescape(lit: str) -> str:
    return lit.encode("latin-1", "backslashreplace").decode("unicode_escape") if "\\" in lit else lit


def _caps_words(master: dict) -> frozenset[str]:
    """Single all-capitals words ("PLAY", "MODES") look like code, so _NOT_TEXT_RE skips them; the ones
    es.json has Spanish for are text the player reads (2026-12-24: they stayed English in 38 games)."""
    return frozenset(k for k, v in master.items() if v and re.fullmatch(r"[A-ZÑ]{2,}", k))


def _display_literals(path: Path, caps: frozenset[str] = frozenset()) -> list[str]:
    out: list[str] = []
    source = path.read_text(encoding="utf-8")
    # A word list (Five Letters, Word Wheel: 100+ capitals words) is puzzle data, never translated;
    # a menu or game script has 21 at most.
    if caps and len(set(re.findall(r'"([A-ZÑ]{2,})"', source))) > 50:
        caps = frozenset()
    for line in source.splitlines():
        code = line.strip()
        if code.startswith("#") or code.startswith("const ") and "preload(" in code:
            continue
        for raw in _LITERAL_RE.findall(line):
            text = _gd_unescape(raw)
            if (text in caps or not _NOT_TEXT_RE.match(text)) and re.search(r"[A-Za-z]{2,}", text) and text not in out:
                out.append(text)
    return out


def _gd_string(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


def _write_strings_gd(path: Path, header: str, strings: dict[str, str], with_install: bool) -> None:
    lines = ["extends RefCounted", "", header, "",
             "const %s := {" % ("STRINGS" if with_install else "ES")]
    if with_install:
        lines.append('\t"es": {')
        indent = "\t\t"
    else:
        indent = "\t"
    for k in sorted(strings):
        lines.append(f"{indent}{_gd_string(k)}: {_gd_string(strings[k])},")
    if with_install:
        lines.append("\t},")
    lines.append("}")
    if with_install:
        lines += ["",
                  "## Adds these translations for as long as `owner` (the game scene) lives.",
                  "## Goes straight to TranslationServer rather than the Lang autoload, so it",
                  "## also works on app versions from before Lang existed.",
                  "static func install(owner: Node) -> void:",
                  "\tfor locale in STRINGS:",
                  "\t\tvar t := Translation.new()",
                  "\t\tt.locale = locale",
                  "\t\tfor key in STRINGS[locale]:",
                  "\t\t\tt.add_message(key, STRINGS[locale][key])",
                  "\t\tTranslationServer.add_translation(t)",
                  "\t\towner.tree_exiting.connect(TranslationServer.remove_translation.bind(t))"]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def cmd_i18n(_args) -> None:
    """tools/i18n/es.json maps every English UI string to Spanish (null = not
    UI text, ignore). This regenerates the per-game <id>_i18n.gd files and
    scripts/common/strings_es.gd from it, and lists any text in the code that
    the master file doesn't know yet."""
    master: dict = json.loads(I18N_MASTER.read_text(encoding="utf-8")) if I18N_MASTER.is_file() else {}
    own: dict = json.loads(I18N_GAMES.read_text(encoding="utf-8")) if I18N_GAMES.is_file() else {}
    missing: dict[str, list[str]] = {}
    caps = _caps_words(master)

    def collect(files: list[Path]) -> dict[str, str]:
        found: dict[str, str] = {}
        for f in files:
            for text in _display_literals(f, caps):
                if text not in master:
                    missing.setdefault(text, []).append(str(f.relative_to(ROOT)))
                elif master[text] is not None:
                    found[text] = master[text]
        return found

    shared_dirs = ["scripts/common", "scripts/common/pad", "scripts/hub", "scripts/account"]
    shared_files = [f for d in shared_dirs for f in sorted((ROOT / d).glob("*.gd")) if f.name != "strings_es.gd"]
    shared = collect(shared_files)
    _write_strings_gd(COMMON_STRINGS_GD,
                      "## Generated by `python tools/hub.py i18n` from tools/i18n/es.json -- edit there.\n"
                      "## Spanish for the hub and shared screens (ships in the APK; loaded by Lang).",
                      shared, with_install=False)
    games = 0
    # Only games in the catalog: a folder someone is still building (not in
    # manifest.json yet) is theirs to generate when they register the game.
    for gid in live_ids(load_manifest()):
        game_dir = ROOT / "scripts/games" / gid
        if not game_dir.is_dir():
            continue
        files = [f for f in sorted(game_dir.glob("*.gd")) if not f.name.endswith("_i18n.gd")]
        strings = collect(files)
        # Shared dialog/online text the game shows, so it's translated even on
        # older apps whose common strings predate it.
        strings.update({k: master[k] for k in COMMON_IN_GAMES if master.get(k)})
        # The same English line can need other Spanish in one game (who speaks is a woman there): es_games.json
        strings.update({k: v for k, v in own.get(gid, {}).items() if k in strings})
        _write_strings_gd(game_dir / f"{gid}_i18n.gd",
                          "## Generated by `python tools/hub.py i18n` from tools/i18n/es.json -- edit there.",
                          strings, with_install=True)
        games += 1
    print(f"  wrote strings_es.gd ({len(shared)} strings) and {games} game translation files")
    out = ROOT / "tools/i18n/untranslated.json"
    if out.exists():
        out.unlink()
    if missing:
        out.write_text(json.dumps({k: v for k, v in sorted(missing.items())}, ensure_ascii=False, indent=1),
                       encoding="utf-8", newline="\n")
        print(f"  {len(missing)} string(s) not in es.json yet -- listed in {out.relative_to(ROOT)}")


# Text from shared scripts that appears inside game screens.
COMMON_IN_GAMES = {
    "Opponent disconnected — waiting...", "Your turn (%s)", "Opponent's turn (%s)", "You win!", "You lose!",
    # difficulty names built with .capitalize() from lowercase ids
    "Easy", "Medium", "Hard", "Expert",
}


# ---- GitHub

def gh() -> str:
    for candidate in (str(KNOWN_GH), shutil.which("gh")):
        if candidate and Path(candidate).is_file():
            return candidate
    raise ToolError("GitHub CLI (gh) not found")


def cmd_publish_packs(args) -> None:
    tag = read_config()["PACK_RELEASE_TAG"]
    files = []
    for gid in args.ids:
        f = PACKS_OUT / f"{gid}.pck"
        if not f.is_file():
            raise ToolError(f"{f.relative_to(ROOT)} not built -- run export first")
        files.append(str(f))
    subprocess.run([gh(), "release", "upload", tag, *files, "--clobber"], cwd=ROOT, check=True)
    print("  uploaded. Remember: commit + push manifest.json so apps see the new versions.")


def cmd_release(args) -> None:
    require_legal_clean()
    require_full_pictures()
    version, _ = read_version()
    apk = ROOT / f"builds/voodoo-v{version}.apk"
    if not apk.is_file():
        raise ToolError(f"{apk.relative_to(ROOT)} not built -- run apk first")
    # The PC build updates itself from this file (scripts/common/pc_updater.gd):
    # the same pack `hub.py pc` makes, named voodoo-pc-v<version>.pck.
    pc_pck = ROOT / f"builds/voodoo-pc-v{version}.pck"
    code, log = run_godot("--export-pack", PC_PRESET, str(pc_pck), timeout=PC_EXPORT_TIMEOUT)
    if code != 0 or not pc_pck.is_file():
        print(log)
        raise ToolError("PC pack export failed")
    subprocess.run([gh(), "release", "create", f"v{version}", str(apk), str(pc_pck), "--title", f"v{version}",
                    "--notes", args.notes or f"{read_brand()} v{version}"], cwd=ROOT, check=True)


def cmd_music_drop(args) -> None:
    """Viral Music Drop (tools/music_drop/): add music to the shared library
    from this PC. --shortcut puts it on the Desktop, so the owner can open it
    like an app (no console window)."""
    script = ROOT / "tools/music_drop/music_drop.py"
    if not args.shortcut:
        subprocess.run([sys.executable, str(script)], cwd=ROOT, check=False)
        return
    pythonw = Path(sys.executable).with_name("pythonw.exe")
    if not pythonw.is_file():
        raise ToolError(f"{pythonw} not found")
    desktop = subprocess.run(
        ["powershell", "-NoProfile", "-Command", "[Environment]::GetFolderPath('Desktop')"],
        capture_output=True, text=True).stdout.strip()
    shortcut = Path(desktop or Path.home() / "Desktop") / "Viral Music Drop.lnk"
    # A .ico holding the launcher PNG as is (Windows reads PNG icons since Vista).
    png = (ROOT / "media/hub/brand/launcher/main_192.png").read_bytes()
    icon = Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "ViralMusicDrop" / "music_drop.ico"
    icon.parent.mkdir(parents=True, exist_ok=True)
    w, h = (int.from_bytes(png[16:20], "big"), int.from_bytes(png[20:24], "big"))
    icon.write_bytes(b"\0\0\1\0\1\0" + bytes([w % 256, h % 256, 0, 0]) + (1).to_bytes(2, "little")
                     + (32).to_bytes(2, "little") + len(png).to_bytes(4, "little") + (22).to_bytes(4, "little") + png)
    ps = (
        "$s = (New-Object -ComObject WScript.Shell).CreateShortcut('{lnk}');"
        "$s.TargetPath = '{exe}'; $s.Arguments = '\"{script}\"'; $s.WorkingDirectory = '{root}';"
        "$s.Description = 'Add music to the hub library'; $s.IconLocation = '{icon}'; $s.Save()"
    ).format(lnk=shortcut, exe=pythonw, script=script, root=ROOT, icon=icon)
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
    print(f"  shortcut: {shortcut}")


def fetch_size(url: str) -> tuple[int, int]:
    req = urllib.request.Request(url, headers={"User-Agent": "voodoo-hub-tool"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.status, len(r.read())


def cmd_verify(_args) -> None:
    cfg = read_config()
    m = load_manifest()
    bad = 0
    raw = f"https://raw.githubusercontent.com/{cfg['GITHUB_OWNER']}/{cfg['GITHUB_REPO']}/{cfg['GITHUB_BRANCH']}/manifest.json"
    try:
        req = urllib.request.Request(raw, headers={"User-Agent": "voodoo-hub-tool"})
        live = json.loads(urllib.request.urlopen(req, timeout=30).read())
        if live.get("games") != m["games"]:
            print("  WARN live manifest.json differs from local (not pushed yet? raw GitHub caches ~5 min)")
    except Exception as e:  # noqa: BLE001 -- report and carry on
        print(f"  FAIL live manifest: {e}")
        bad += 1
    for gid in live_ids(m):
        url = m["games"][gid]["url"]
        local = PACKS_OUT / f"{gid}.pck"
        try:
            status, size = fetch_size(url)
        except Exception as e:  # noqa: BLE001
            print(f"  FAIL {gid}: {e}")
            bad += 1
            continue
        note = ""
        if local.is_file() and local.stat().st_size != size:
            note = f" (local build is {local.stat().st_size:,} bytes -- not uploaded yet?)"
        print(f"  {'ok  ' if status == 200 and not note else 'WARN'} {gid}: {status}, {size:,} bytes{note}")
    if bad:
        raise ToolError(f"{bad} check(s) failed")


# ---------------------------------------------------------------- main

# ---------- todo: what each game still lacks of the hub-wide standards ----------
# Owner, 2026-12-01: "if I work on any of those games, advise me of what it's
# missing; and I can ask which games need work". Each item: (key, label, test).
# A test gets (gid, catalog entry, pack entry, the game's own script text) and
# returns True when the game is MISSING it. Add a line here for each new
# hub-wide standard; kit features published game by game go in kit_rollout.json.
KIT_ROLLOUT = ROOT / "tools" / "kit_rollout.json"
KIT_COPIES = ("home_kit.gd", "menu_styles.gd", "landing_styles.gd", "sound_lib.gd", "sprite_lib.gd", "fx_lib.gd", "menu_carousel.gd", "game_extras.gd", "warm_start.gd")


def _game_text(gid: str) -> str:
    d = ROOT / "scripts" / "games" / gid
    if not d.is_dir():
        return ""
    return "\n".join(f.read_text(encoding="utf-8", errors="replace") for f in sorted(d.glob("*.gd"))
                     if f.name not in KIT_COPIES)


def todo_items() -> list:
    roll = json.loads(KIT_ROLLOUT.read_text(encoding="utf-8")) if KIT_ROLLOUT.is_file() else {}
    items = [
        ("tile_art", "tile picture (manifest tile_art, media/hub/game_art/<id>/tile.webp)",
         lambda gid, g, pk, src: not g.get("tile_art")),
        ("hero_art", "16:9 preview picture (manifest hero_art, media/hub/game_art/<id>/hero.webp)",
         lambda gid, g, pk, src: not g.get("hero_art")),
        ("landing", "designed Landing (a menu/landing style or its own \"art\" background)",
         lambda gid, g, pk, src: not any(k in src for k in ("MenuStyles", "LandingStyles", "menu_styles.gd", "landing_styles.gd", '"art":', '"landing_style":'))),  # "landing_style": carousel games (menu_carousel.gd)
        ("skull_mode", "Classic + Skull mode skins (manifest skins)",
         lambda gid, g, pk, src: gid not in NO_SKULL_MODE and "voodoo" not in str(g.get("skins", ""))),
        ("sound_lib", "recorded sounds from the shared library (sound_lib.gd)",
         lambda gid, g, pk, src: not (ROOT / "scripts" / "games" / gid / "sound_lib.gd").is_file()),
        ("cloud_save", "cloud progress (scripts/common/cloud_save.gd, STANDARDS §18; only games with progress to keep)",
         lambda gid, g, pk, src: gid not in NO_CLOUD_SAVE and "cloud_save.gd" not in src),
        ("level_fails", "per-level fail count for the win show (info.level_start(n), STANDARDS §6b; level games only)",
         lambda gid, g, pk, src: "Next level" in src and "level_start" not in src),
        ("desc", "browser description (manifest desc + desc_es)",
         lambda gid, g, pk, src: not (g.get("desc") and g.get("desc_es"))),
    ]
    for key, feat in roll.items():
        if key.startswith("_"):
            continue
        since = feat.get("since", {})
        items.append((key, f"publish a new pack to ship: {feat.get('what', key)}",
                      lambda gid, g, pk, src, since=since: gid in since and int(pk.get("version", 0)) < int(since[gid])))
    return items


def game_todo(gid: str, m: dict | None = None) -> list[tuple[str, str]]:
    m = m or load_manifest()
    g = next((x for c in m.get("categories", []) for x in c.get("games", []) if x.get("id") == gid), None)
    if g is None:
        raise ToolError(f"unknown game id {gid}")
    pk = m["games"].get(gid, {})
    src = _game_text(gid)
    return [(k, label) for k, label, test in todo_items() if test(gid, g, pk, src)]


def cmd_todo(args) -> None:
    m = load_manifest()
    if args.ids:
        for gid in args.ids:
            miss = game_todo(gid, m)
            print(f"{gid}: " + ("nothing missing" if not miss else f"{len(miss)} missing"))
            for k, label in miss:
                print(f"  - [{k}] {label}")
        return
    ids = live_ids(m)
    by_item: dict = {}
    for gid in ids:
        for k, label in game_todo(gid, m):
            by_item.setdefault((k, label), []).append(gid)
    keys = [k for k, _, _ in todo_items()]
    if args.item:
        by_item = {kl: v for kl, v in by_item.items() if kl[0] == args.item}
    for (k, label), gids in sorted(by_item.items(), key=lambda kv: keys.index(kv[0][0])):
        print(f"[{k}] {label}: {len(gids)} of {len(ids)} live games")
        print("   " + " ".join(gids))
    if not args.item:
        counts = {}
        for gids in by_item.values():
            for gid in gids:
                counts[gid] = counts.get(gid, 0) + 1
        worst = sorted(counts.items(), key=lambda kv: -kv[1])[:15]
        print("Most missing: " + ", ".join(f"{gid} ({n})" for gid, n in worst))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--fresh", action="store_true",
                        help="Godot uses this checkout's own import cache, not the shared one")
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("check", help="validate everything; with ids, only the lines about those games")
    p.add_argument("ids", nargs="*")
    p.set_defaults(fn=cmd_check)
    p = sub.add_parser("boxes", help="count the boxes on a game's screens (STANDARDS 19f) into its review folder")
    p.add_argument("ids", nargs="+")
    p.add_argument("--show", action="store_true", help="open the windows on this desktop (default: a hidden one)")
    p.set_defaults(fn=cmd_boxes)
    p = sub.add_parser("options-scan", help="lists of every game's options, main buttons, suggestions, RELOADED (docs/audit/ux_jan2027)")
    p.add_argument("ids", nargs="*")
    p.set_defaults(fn=cmd_options_scan)
    sub.add_parser("sync").set_defaults(fn=cmd_sync)
    p = sub.add_parser("contact-sheet", help="render every menu screen of a game for review (menu-redesign skill)")
    p.add_argument("id")
    p.add_argument("--screens", help="comma list: re-shoot only these screens, keep the other shots")
    p.add_argument("--show", action="store_true", help="open the windows on this desktop (default: a hidden one)")
    p.set_defaults(fn=cmd_contact_sheet)
    p = sub.add_parser("todo")
    p.add_argument("ids", nargs="*")
    p.add_argument("--item", default="", help="only this item (tile_art, hero_art, landing, skull_badge...)")
    p.set_defaults(fn=cmd_todo)
    p = sub.add_parser("new-game")
    p.add_argument("id")
    p.add_argument("--title", required=True)
    p.add_argument("--icon", required=True)
    p.add_argument("--category", required=True)
    p.set_defaults(fn=cmd_new_game)
    p = sub.add_parser("bump-pack")
    p.add_argument("ids", nargs="+")
    p.set_defaults(fn=cmd_bump_pack)
    p = sub.add_parser("bump-app")
    p.add_argument("part", nargs="?", default="patch", choices=["patch", "minor", "major"])
    p.set_defaults(fn=cmd_bump_app)
    p = sub.add_parser("export-core", help="build the hub's shared code as a core pack + its manifest entry (testers only)")
    p.add_argument("--everyone", action="store_true", help="offer it to every player at once (default: testers first)")
    p.add_argument("--only-this-build", action="store_true", help="max_build = this app build (default: this build and later)")
    p.set_defaults(fn=cmd_export_core)
    sub.add_parser("publish-core", help="upload the built core pack (ask the owner first)").set_defaults(fn=cmd_publish_core)
    sub.add_parser("core-release", help="open the newest core pack to everyone (was testers only)").set_defaults(fn=cmd_core_release)
    p = sub.add_parser("test")
    p.add_argument("ids", nargs="*")
    p.set_defaults(fn=cmd_test)
    p = sub.add_parser("export")
    p.add_argument("ids", nargs="*")
    p.add_argument("--all", action="store_true")
    p.set_defaults(fn=cmd_export)
    p = sub.add_parser("apk")
    p.add_argument("--debug", action="store_true", help="test build signed with the shared debug key (never ship this)")
    p.add_argument("--draft-legal", action="store_true",
                   help="release-signed TEST build although the legal text still has open markers (installs over the real app; never publish it)")
    p.set_defaults(fn=cmd_apk)
    sub.add_parser("products").set_defaults(fn=cmd_products)
    p = sub.add_parser("tiers")
    p.add_argument("--apply", action="store_true", help="write the two tiers into manifest.json (live once pushed)")
    p.set_defaults(fn=cmd_tiers)
    p = sub.add_parser("aab")
    p.add_argument("--draft-legal", action="store_true", help="build although the legal text still has open markers (never upload)")
    p.set_defaults(fn=cmd_aab)
    p = sub.add_parser("solo", help="standalone app bundle (.aab) for Google Play: hub.py solo <id>")
    p.add_argument("id")
    p.add_argument("--debug", action="store_true", help="debug APK of the same preset for a phone test (never upload)")
    p.add_argument("--draft-legal", action="store_true", help="build although the legal text still has open markers (never upload)")
    p.set_defaults(fn=cmd_solo)
    sub.add_parser("verify").set_defaults(fn=cmd_verify)
    p = sub.add_parser("cache", help="shared Godot import cache: status, or link checkouts to it")
    p.add_argument("action", nargs="?", default="status", choices=["status", "link"])
    p.add_argument("paths", nargs="*", help="checkouts to link (default: this one)")
    p.set_defaults(fn=cmd_cache)
    p = sub.add_parser("tidy", help="clean the disk: old checkouts, published PC test builds (default: only show)")
    p.add_argument("--apply", action="store_true", help="remove what the list shows")
    p.add_argument("--days", type=float, default=2, help="a checkout used in the last DAYS days stays (default 2)")
    p.set_defaults(fn=cmd_tidy)
    sub.add_parser("pc").set_defaults(fn=cmd_pc)
    sub.add_parser("pc-zip").set_defaults(fn=cmd_pc_zip)
    p = sub.add_parser("web")
    p.add_argument("--publish", action="store_true", help="also copy it into docs/play/ for GitHub Pages")
    p.add_argument("--allow-missing", action="store_true", help="publish even if the web fonts lack characters the app uses")
    p.set_defaults(fn=cmd_web)
    p = sub.add_parser("web-fonts")
    p.add_argument("emoji", help="NotoColorEmoji.ttf (github.com/googlefonts/noto-emoji, 2D/fonts/)")
    p.add_argument("symbols", help="DejaVuSans.ttf (github.com/dejavu-fonts/dejavu-fonts releases)")
    p.set_defaults(fn=cmd_web_fonts)
    sub.add_parser("i18n").set_defaults(fn=cmd_i18n)
    p = sub.add_parser("publish-packs")
    p.add_argument("ids", nargs="+")
    p.set_defaults(fn=cmd_publish_packs)
    p = sub.add_parser("release")
    p.add_argument("--notes", default="")
    p.set_defaults(fn=cmd_release)
    p = sub.add_parser("music-drop")
    p.add_argument("--shortcut", action="store_true", help="make the Desktop shortcut instead of opening it")
    p.set_defaults(fn=cmd_music_drop)

    args = parser.parse_args()
    if args.fresh:
        global FRESH_CACHE
        FRESH_CACHE = True
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # emoji in titles on Windows consoles
    try:
        args.fn(args)
    except ToolError as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
