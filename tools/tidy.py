#!/usr/bin/env python3
"""Cleans up what finished sessions leave on the disk (`hub.py tidy`, owner 2026-12-30: D: had filled up
with 88 checkouts and 21 PC test builds nobody removed).

    python tools/hub.py tidy            show what would go and why the rest stays; changes nothing
    python tools/hub.py tidy --apply    do it (every session runs this when its work is finished)

What goes, only when every rule holds:
  - old checkouts in the work folder: no open session, unused for IDLE_DAYS, every commit on GitHub, no real change
  - PC test builds (pc-test/<game>-v<N>-test<M>) once pack N of that game is live, with their desktop shortcut
  - this checkout's own test leftovers, so the app can remove it when the session is archived

What never goes: a changed or new file, a commit that is not on GitHub, a store bundle (.aab), a file git ignores
that is not a known build output, anything an open session uses. When in doubt it stays and the reason is printed.
Backups of older packs in builds/ are moved to _rollback. A link is removed as a link, never what it points at
(.godot/imported points at the cache all checkouts share).
"""
from __future__ import annotations

import fnmatch
import json
import os
import re
import shutil
import stat
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

WORK = Path(os.environ.get("HUB_WORKTREES", r"D:\code\worktrees"))
IDLE_DAYS = 2
# New files the tools make again: they do not count as work.
LEFTOVERS = ("games/*/review/*", "*__pycache__/*", "*.uid", "*.import")
# Folders git ignores that only hold build output.
OUTPUTS = (".godot/", "android/", "builds/", "tools/play_games_plugin/.gradle/", "tools/play_games_plugin/build/")
BACKUP = re.compile(r"backup|before|rollback", re.I)
TEST_BUILD = re.compile(r"^(?P<game>.+)-v(?P<v>\d+)-test\d+$")


def git(cwd, *args: str) -> str:
    r = subprocess.run(["git", "--no-optional-locks", *args], cwd=str(cwd), capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    if r.returncode != 0:
        raise OSError(f"git {args[0]}: {r.stderr.strip()[:200]}")
    return r.stdout


def _key(p) -> str:
    return os.path.normcase(os.path.realpath(str(p)))


# ---- deleting

def is_link(p) -> bool:
    s = os.lstat(p)
    return stat.S_ISLNK(s.st_mode) or bool(getattr(s, "st_file_attributes", 0) & 0x400)


def long(p) -> str:
    """The path in the form Windows accepts past 260 characters (owner art names in reference/ get there)."""
    p = str(p)
    return "\\\\?\\" + p if os.name == "nt" and not p.startswith("\\\\?\\") else p


def drop_link(p) -> None:
    try:
        os.rmdir(p)      # a junction or a folder link
    except OSError:
        os.unlink(p)


def remove_tree(p: Path) -> None:
    """Deletes a folder; links inside it go first, as links."""
    if is_link(p):
        raise OSError(f"{p} is a link")
    todo = [long(p)]
    while todo:
        with os.scandir(todo.pop()) as entries:
            for e in list(entries):
                if is_link(e.path):
                    drop_link(e.path)
                elif e.is_dir(follow_symlinks=False):
                    todo.append(e.path)

    def writable(fn, path, _exc) -> None:   # git's own files are read-only
        os.chmod(path, stat.S_IWRITE)
        fn(path)
    shutil.rmtree(long(p), onerror=writable)


def size_of(p: Path) -> int:
    total, todo = 0, [long(p)]
    while todo:
        try:
            with os.scandir(todo.pop()) as entries:
                for e in entries:
                    s = e.stat(follow_symlinks=False)
                    if getattr(s, "st_file_attributes", 0) & 0x400 or e.is_symlink():
                        continue
                    if e.is_dir(follow_symlinks=False):
                        todo.append(e.path)
                    else:
                        total += s.st_size
        except OSError:
            pass
    return total


# ---- what is in use

def open_folders() -> dict[str, str] | None:
    """Folder -> title of each session that is not archived, from the Claude app's own records (read only).
    None when there are none to read: then no checkout is removed."""
    base = os.environ.get("HUB_SESSION_RECORDS")
    if base:
        roots = [Path(base)]
    else:
        roots = [r for env in ("LOCALAPPDATA", "APPDATA") if os.environ.get(env)
                 for pat in ("Claude*/claude-code-sessions", "Claude*/*/claude-code-sessions")
                 for r in Path(os.environ[env]).glob(pat)] if os.name == "nt" else []
    found, read = {}, 0
    for root in roots:
        for f in root.rglob("local_*.json"):
            try:
                d = json.loads(f.read_text(encoding="utf-8"))
            except (OSError, ValueError):
                return None           # one unreadable record could be the open one
            if not isinstance(d, dict) or "isArchived" not in d:
                continue
            read += 1
            if d["isArchived"]:
                continue
            folders = [d.get("cwd"), d.get("worktreePath"), d.get("originCwd")]
            folders += [x if isinstance(x, str) else x.get("path") for x in d.get("shellFolders") or [] if isinstance(x, (str, dict))]
            for x in folders:
                if x:
                    found.setdefault(_key(x), str(d.get("title", "?")))
    return found if read else None


def _user(folder: Path, opened: dict[str, str]) -> str:
    """The open session that works in `folder` or below it."""
    k = _key(folder)
    return next((title for x, title in opened.items() if x == k or x.startswith(k + os.sep)), "")


# ---- one checkout

def _is_leftover(rel: str) -> bool:
    return any(fnmatch.fnmatch(rel, pat) for pat in LEFTOVERS)


def look(folder: Path, private: dict[str, bool]) -> dict:
    """What a checkout holds. `keep` = reasons it may not go; private = ignored file -> a copy is in the store."""
    keep: list[str] = []
    lines = [x for x in git(folder, "status", "--porcelain", "-z", "--no-renames", "--ignored=matching",
                            "--untracked-files=all").split("\0") if x]
    new = [x[3:] for x in lines if x[:2] == "??"]
    ignored = [x[3:] for x in lines if x[:2] == "!!"]
    marked = [x[3:] for x in lines if x[:2] not in ("??", "!!")]
    # "changed" with an empty diff = only the line endings differ (Windows): nothing is lost
    real = [x.split("\t")[-1] for x in git(folder, "diff", "HEAD", "--numstat", "--no-renames").splitlines() if x] if marked else []
    if real:
        keep.append(f"{len(real)} changed file(s): {', '.join(real[:3])}")
    own = [x for x in new if not _is_leftover(x)]
    if own:
        keep.append(f"{len(own)} new file(s): {', '.join(own[:3])}")
    keep += unpushed(folder)
    odd = [x for x in ignored if not (x.rstrip("/") + "/").startswith(OUTPUTS) and not _is_leftover(x) and "__pycache__/" not in x
           and x != ".claude/settings.local.json" and not private.get(x)]
    if odd:
        keep.append(f"ignored file(s) without a copy: {', '.join(odd[:3])}")
    builds = folder / "builds"
    if builds.is_dir() and not is_link(builds):
        aab = sorted(str(p.relative_to(folder)) for p in builds.rglob("*-v*.aab"))
        if aab:
            keep.append(f"store bundle: {aab[-1]}")
    return {"keep": keep, "endings": [x for x in marked if x not in set(real)] if not real else [],
            "leftovers": [x for x in new if _is_leftover(x)], "files": new + marked}


def unpushed(folder: Path) -> list[str]:
    n = int(git(folder, "rev-list", "--count", "HEAD", "--not", "--remotes").strip())
    return [f"{n} commit(s) not on GitHub"] if n else []


def idle_days(folder: Path, files: list[str] = ()) -> float:
    """Days since the last commit or branch switch here, the last build, or the last change to one of `files`."""
    note = (folder / ".git").read_text(encoding="utf-8").strip()      # "gitdir: <folder>"
    admin = Path(note.partition("gitdir: ")[2])
    if not admin.is_absolute():
        admin = folder / admin
    spots = [admin / "logs" / "HEAD", admin / "HEAD", folder, folder / "builds", folder / "builds" / "packs"]
    times = []
    for p in spots + [folder / x for x in files]:
        try:
            times.append(os.lstat(p).st_mtime)
        except OSError:
            pass
    return (time.time() - max(times)) / 86400


def checkouts(root: Path) -> list[dict]:
    out = []
    for block in git(root, "worktree", "list", "--porcelain").strip().split("\n\n"):
        rows = dict((x.split(" ", 1) + [""])[:2] for x in block.splitlines())
        p = Path(rows["worktree"])
        if p.exists():
            out.append({"path": p, "real": Path(os.path.realpath(p)), "locked": "locked" in rows})
    return out[1:]    # the first is the main checkout: never touched


def judge(c: dict, root: Path, opened: dict[str, str] | None, private: dict[str, bool], days: float) -> dict:
    """The quick questions first; the slow ones (git reading every file) only while nothing speaks against it."""
    real = c["real"]
    keep = []
    try:
        if _key(real) == _key(root):
            keep.append("this checkout")
        elif not _key(real).startswith(_key(WORK) + os.sep):
            keep.append(f"not in {WORK}")
        elif c["locked"]:
            keep.append("locked")
        elif opened is None:
            keep.append("cannot tell which sessions are open")
        elif _user(real, opened):
            keep.append(f"open session: {_user(real, opened)}")
        elif idle_days(real) < days:
            keep.append(f"used {idle_days(real):.1f} days ago")
        else:
            keep += unpushed(real)
            if not keep:
                info = look(real, private)
                keep += info["keep"]
                if not keep and idle_days(real, info["files"]) < days:
                    keep.append(f"a file changed {idle_days(real, info['files']):.1f} days ago")
    except (OSError, ValueError) as e:
        keep.append(f"could not check it: {e}")
    return {**c, "keep": keep, "size": 0 if keep else size_of(real)}


def remove_checkout(c: dict, root: Path) -> None:
    real = c["real"]
    # A folder some program still uses cannot be renamed on Windows: nothing is half deleted.
    aside = real.with_name(real.name + ".tidy")
    real.rename(aside)
    try:
        builds = aside / "builds"
        if builds.is_dir() and not is_link(builds):
            for b in [x for x in builds.iterdir() if BACKUP.search(x.name)]:
                to = WORK / "_rollback" / real.name
                to.mkdir(parents=True, exist_ok=True)
                shutil.move(str(b), str(to / b.name))
                print(f"    kept {b.name} in {to}")
        remove_tree(aside)
    finally:
        if aside.exists() and not real.exists():
            aside.rename(real)
    if os.path.lexists(c["path"]) and is_link(c["path"]):
        drop_link(c["path"])
    git(root, "worktree", "remove", str(c["path"]))    # the folder is gone: only git's note about it goes; branches stay


# ---- PC test builds

def _slug(text: str) -> str:
    """"The Hunt" and "hunt" are the same game."""
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-").removeprefix("the-")


def test_builds(manifest: dict) -> list[dict]:
    """Every pc-test/<game>-v<N>-test<M>, with `keep` when pack N is not live or the game is not recognised."""
    folder = WORK / "pc-test"
    if not folder.is_dir():
        return []
    names = {}
    for gid, g in manifest.get("games", {}).items():
        names[_slug(gid)] = gid
    for cat in manifest.get("categories", []):
        for g in cat.get("games", []):
            if isinstance(g, dict) and g.get("id"):
                names.setdefault(_slug(str(g.get("title", ""))), g["id"])
    out = []
    for p in sorted(x for x in folder.iterdir() if x.is_dir() and not is_link(x)):
        m = TEST_BUILD.match(p.name)
        if not m:
            continue
        gid = names.get(_slug(m["game"]))
        live = int(manifest["games"].get(gid, {}).get("version", 0)) if gid else 0
        keep = [] if gid and live >= int(m["v"]) else \
            [f"pack {m['v']} is not live yet (live: {live})" if gid else "game not recognised: name it by its id or title"]
        out.append({"real": p, "keep": keep, "size": size_of(p)})
    return out


def drop_shortcuts(folder: Path) -> None:
    """Desktop shortcuts whose program is in `folder`."""
    if os.name != "nt":
        return
    ps = ("$sh = New-Object -ComObject WScript.Shell; "
          "Get-ChildItem ([Environment]::GetFolderPath('Desktop')) -Filter *.lnk | "
          "ForEach-Object { $_.FullName + '|' + $sh.CreateShortcut($_.FullName).TargetPath }")
    out = subprocess.run(["powershell", "-NoProfile", "-Command", ps], capture_output=True, text=True).stdout
    for row in out.splitlines():
        link, _, target = row.partition("|")
        if target and os.path.normcase(target).startswith(os.path.normcase(str(folder)) + os.sep):
            os.unlink(link)
            print(f"    shortcut removed: {Path(link).stem}")


# ---- this checkout

def clean_here(root: Path, private: dict[str, bool], apply: bool) -> None:
    """Drops this checkout's test leftovers and settles line endings, so git calls it clean and the app can
    remove it when the session is archived. Only once the work itself is committed and pushed."""
    info = look(root, private)
    blocking = [k for k in info["keep"] if not k.startswith("store bundle")]
    if blocking:
        print("this checkout: not finished yet, left alone")
        for k in blocking:
            print(f"    {k}")
        return
    print(f"this checkout: {len(info['leftovers'])} test leftover(s), {len(info['endings'])} file(s) with other line endings only")
    if not apply:
        return
    for rel in info["leftovers"]:
        p = root / rel
        if p.is_file():
            p.unlink()
    if info["endings"]:
        # same content, so nothing gets staged: git only notes the files' new size and time
        subprocess.run(["git", "add", "--pathspec-from-file=-", "--pathspec-file-nul"], cwd=str(root), check=True,
                       input="\0".join(info["endings"]).encode("utf-8"), capture_output=True)


# ---- the command

def run(root: Path, private: dict[str, bool], apply: bool = False, days: float = IDLE_DAYS) -> int:
    """Returns the number of failures."""
    if not WORK.is_dir():
        print(f"no {WORK} on this PC: nothing to tidy")
        return 0
    gb, failed, freed = 2 ** 30, 0, 0
    git(root, "fetch", "-q", "origin", "master")
    manifest = json.loads(git(root, "show", "origin/master:manifest.json"))
    clean_here(root, private, apply)
    opened = open_folders()
    with ThreadPoolExecutor(2) as pool:     # the owner's PC has two cores, and other sessions run on it
        trees = list(pool.map(lambda c: judge(c, root, opened, private, days), checkouts(root)))
    for title, rows in (("checkouts", trees), ("PC test builds", test_builds(manifest))):
        go = [r for r in rows if not r["keep"]]
        print(f"{title}: {len(go)} can go ({sum(r['size'] for r in go) / gb:.1f} GB), {len(rows) - len(go)} stay")
        for r in rows:
            if r["keep"]:
                print(f"  stays  {r['real'].name}: {'; '.join(r['keep'])}")
        for r in go:
            print(f"  {'remove' if apply else 'can go'}  {r['real'].name} ({r['size'] / gb:.1f} GB)")
            if not apply:
                continue
            try:
                if "path" in r:
                    if look(r["real"], private)["keep"]:
                        print("    changed meanwhile: left alone")
                        continue
                    remove_checkout(r, root)
                else:
                    remove_tree(r["real"])
                    drop_shortcuts(r["real"])
                freed += r["size"]
            except OSError as e:
                failed += 1
                print(f"    could not remove it: {e}")
    use = shutil.disk_usage(WORK)
    print(f"{'freed ' + format(freed / gb, '.1f') + ' GB; ' if apply else ''}{WORK.drive or WORK} is "
          f"{100 * (use.total - use.free) / use.total:.0f}% full, {use.free / gb:.0f} GB free")
    if not apply:
        print("nothing was changed: --apply does it")
    return failed
