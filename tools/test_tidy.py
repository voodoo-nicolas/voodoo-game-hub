#!/usr/bin/env python3
"""Tests for tools/tidy.py (`hub.py tidy`) on throwaway repos. No Godot, no real checkout touched:

    python tools/test_tidy.py
"""
from __future__ import annotations

import contextlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tidy  # noqa: E402

OLD = time.time() - 9 * 86400
PRIVATE = {"games/b/mix.res": True}


def sh(cwd: Path, *args: str) -> str:
    return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", *args], cwd=cwd, check=True,
                          capture_output=True, text=True).stdout


def write(p: Path, text: str = "x\n") -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_bytes(text.encode())


def link(at: Path, to: Path) -> None:
    at.parent.mkdir(parents=True, exist_ok=True)
    if os.name == "nt":
        subprocess.run(["cmd", "/c", "mklink", "/J", str(at), str(to)], check=True, capture_output=True)
    else:
        at.symlink_to(to, target_is_directory=True)


_template: tempfile.TemporaryDirectory | None = None


def template() -> Path:
    """A main checkout with its GitHub stand-in, made once per process: git is slow to start on Windows."""
    global _template
    if _template is None:
        _template = tempfile.TemporaryDirectory(prefix="tidy_base_")
        base = Path(_template.name)
        for d in ("main", "work", "records"):
            (base / d).mkdir()
        main = base / "main"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "master", str(base / "origin")], check=True)
        sh(main, "init", "-q", "-b", "master")
        sh(main, "config", "core.autocrlf", "true")
        write(main / ".gitignore", "builds/\n.godot/\nsecret.txt\ngames/b/mix.res\n")
        write(main / "code.gd", "a\nb\n")
        write(main / "manifest.json", json.dumps({
            "categories": [{"games": [{"id": "ball_run", "title": "Ball Run"}, {"id": "techwars", "title": "Rust Pilot"},
                                      {"id": "sniper_hold", "title": "The Hunt"}]}],
            "games": {"ball_run": {"version": 17}, "techwars": {"version": 2}, "sniper_hold": {"version": 7}}}))
        sh(main, "add", ".")
        sh(main, "commit", "-qm", "one")
        sh(main, "remote", "add", "origin", "../origin")
        sh(main, "push", "-q", "origin", "master")
    return Path(_template.name)


class Tidy(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory(prefix="tidy_")
        base = Path(os.path.realpath(self.tmp.name)) / "t"
        shutil.copytree(template(), base)
        self.main, self.work, self.records = base / "main", base / "work", base / "records"
        config = self.main / ".git" / "config"
        config.write_text(config.read_text().replace("../origin", (base / "origin").as_posix()))
        self.session("other", base / "elsewhere", False)
        tidy.WORK = self.work
        os.environ["HUB_SESSION_RECORDS"] = str(self.records)
        self.shortcuts, tidy.drop_shortcuts = tidy.drop_shortcuts, lambda folder: None

    def tearDown(self) -> None:
        tidy.drop_shortcuts = self.shortcuts
        del os.environ["HUB_SESSION_RECORDS"]
        self.tmp.cleanup()

    def session(self, name: str, cwd: Path, archived: bool) -> None:
        write(self.records / f"local_{name}.json", json.dumps({"cwd": str(cwd), "title": name, "isArchived": archived}))

    def tree(self, name: str) -> Path:
        p = self.work / name
        sh(self.main, "worktree", "add", "-q", "-b", name, str(p), "master")
        return p

    def age(self, p: Path) -> None:
        admin = Path((p / ".git").read_text().strip().partition("gitdir: ")[2])
        for x in [admin / "HEAD", admin / "logs" / "HEAD", *p.rglob("*"), p]:
            if x.exists() and not tidy.is_link(x):
                os.utime(x, (OLD, OLD))

    def run_tidy(self, apply: bool = True, root: Path | None = None, days: float = 2) -> str:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.failed = tidy.run(root or self.main, PRIVATE, apply=apply, days=days)
        return out.getvalue()

    def stays(self, p: Path, why: str) -> None:
        self.age(p)
        text = self.run_tidy()
        self.assertTrue((p / "code.gd").exists(), text)
        self.assertIn(why, text)

    def test_finished_checkout_goes_and_its_branch_stays(self):
        p = self.tree("done")
        self.age(p)
        self.assertIn("can go  done", self.run_tidy(apply=False))
        self.assertTrue(p.exists(), "a dry run removes nothing")
        self.run_tidy()
        self.assertFalse(p.exists())
        self.assertNotIn("done", sh(self.main, "worktree", "list"))
        self.assertIn("done", sh(self.main, "branch"))

    def test_links_are_removed_but_not_what_they_point_at(self):
        p, shared = self.tree("linked"), self.work.parent / "shared"
        write(shared / "picture.ctex")
        write(self.work / "other_builds" / "a.pck")
        link(p / ".godot" / "imported", shared)
        link(p / "builds", self.work / "other_builds")
        text = self.run_tidy(days=-1)      # a link's own date cannot be set back
        self.assertFalse(p.exists(), text)
        self.assertTrue((shared / "picture.ctex").exists())
        self.assertTrue((self.work / "other_builds" / "a.pck").exists())

    def test_paths_past_260_characters(self):
        p, shared = self.work / "deep", self.work.parent / "shared2"
        write(shared / "keep.txt")
        deep = p / ("a" * 120) / ("b" * 120)
        os.makedirs(tidy.long(deep))
        with open(tidy.long(deep / ("c" * 60 + ".jpg")), "w") as f:
            f.write("12345")
        link(p / "link", shared)
        self.assertEqual(tidy.size_of(p), 5)
        tidy.remove_tree(p)
        self.assertFalse(p.exists())
        self.assertTrue((shared / "keep.txt").exists())

    def test_line_endings_and_test_pictures_do_not_hold_it(self):
        p = self.tree("endings")
        write(p / "code.gd", "a\r\nb\n")
        write(p / "games" / "a" / "review" / "boxes" / "x.png")
        write(p / "games" / "b" / "mix.res")
        self.age(p)
        self.run_tidy()
        self.assertFalse(p.exists())

    def test_real_change_stays(self):
        p = self.tree("changed")
        write(p / "code.gd", "a\nc\n")
        self.stays(p, "1 changed file(s): code.gd")

    def test_staged_change_stays(self):
        p = self.tree("staged")
        write(p / "code.gd", "a\nc\n")
        sh(p, "add", "code.gd")
        self.stays(p, "1 changed file(s): code.gd")

    def test_new_file_stays(self):
        p = self.tree("new")
        write(p / "idea.gd")
        self.stays(p, "1 new file(s): idea.gd")

    def test_commit_not_on_github_stays(self):
        p = self.tree("ahead")
        write(p / "code.gd", "a\nc\n")
        sh(p, "commit", "-qam", "two")
        self.stays(p, "1 commit(s) not on GitHub")

    def test_unknown_ignored_file_stays(self):
        p = self.tree("ignored")
        write(p / "secret.txt")
        self.stays(p, "ignored file(s) without a copy: secret.txt")

    def test_store_bundle_stays(self):
        p = self.tree("bundle")
        write(p / "builds" / "solo" / "game-v1.0.0-b3.aab")
        self.stays(p, "store bundle")

    def test_open_session_stays_and_archived_goes(self):
        p, q = self.tree("open"), self.tree("closed")
        self.session("Mine", p / "games", False)
        self.session("Done", q, True)
        self.age(q)
        self.stays(p, "open session: Mine")
        self.assertFalse(q.exists())

    def test_no_session_records_removes_no_checkout(self):
        p = self.tree("unsure")
        (self.records / "local_other.json").unlink()
        self.stays(p, "cannot tell which sessions are open")

    def test_unreadable_session_record_removes_no_checkout(self):
        p = self.tree("broken")
        write(self.records / "local_bad.json", "{")
        self.stays(p, "cannot tell which sessions are open")

    def test_recently_used_stays(self):
        p = self.tree("fresh")
        self.assertIn("used 0.0 days ago", self.run_tidy())
        self.assertTrue(p.exists())

    def test_old_pack_backup_is_moved_out(self):
        p = self.tree("backup")
        write(p / "builds" / "iq_v23_backup.pck")
        self.age(p)
        self.run_tidy()
        self.assertFalse(p.exists())
        self.assertTrue((self.work / "_rollback" / "backup" / "iq_v23_backup.pck").exists())

    @unittest.skipUnless(os.name == "nt", "Windows locks folders in use")
    def test_folder_in_use_is_left_whole(self):
        p = self.tree("busy")
        self.age(p)
        with open(p / "code.gd"):
            text = self.run_tidy()
        self.assertEqual(self.failed, 1, text)
        self.assertTrue((p / "code.gd").exists() and (p / "manifest.json").exists())

    def test_builds_go_once_their_pack_is_live(self):
        for n in ("ball-run-v16-test2", "ball-run-v17-test1", "ball-run-v18-test1", "rust-pilot-v2-test2",
                  "techwars-v2-test1", "hunt-v7-test1", "mystery-v1-test1", "pictures"):
            write(self.work / "pc-test" / n / "Voodoo.pck")
        text = self.run_tidy()
        self.assertEqual(sorted(x.name for x in (self.work / "pc-test").iterdir()),
                         ["ball-run-v18-test1", "mystery-v1-test1", "pictures"])
        self.assertIn("pack 18 is not live yet (live: 17)", text)

    def test_own_checkout_is_made_clean_but_never_removed(self):
        p = self.tree("mine")
        write(p / "code.gd", "a\r\nb\n")
        write(p / "games" / "a" / "review" / "x.png")
        self.age(p)
        self.run_tidy(root=p)
        self.assertTrue((p / "code.gd").exists())
        self.assertEqual(sh(p, "status", "--porcelain").strip(), "")

    def test_own_unfinished_checkout_is_left_alone(self):
        p = self.tree("mine2")
        write(p / "code.gd", "a\nc\n")
        write(p / "games" / "a" / "review" / "x.png")
        self.assertIn("not finished yet", self.run_tidy(root=p))
        self.assertTrue((p / "games" / "a" / "review" / "x.png").exists())
        self.assertEqual((p / "code.gd").read_bytes(), b"a\nc\n")


def run_some(names: list[str]) -> tuple[int, bool, str]:
    out = io.StringIO()
    r = unittest.TextTestRunner(stream=out).run(unittest.TestSuite(Tidy(n) for n in names))
    return r.testsRun, r.wasSuccessful(), out.getvalue()


if __name__ == "__main__":     # two processes (the PC has two cores): each test has its own folders
    every = unittest.TestLoader().getTestCaseNames(Tidy)
    with ProcessPoolExecutor(2) as pool:
        done = list(pool.map(run_some, [every[i::2] for i in range(2)]))
    for _n, fine, text in done:
        if not fine:
            print(text)
    print(f"{sum(n for n, _f, _t in done)} of {len(every)} tests run, {'all fine' if all(f for _n, f, _t in done) else 'FAILED'}")
    sys.exit(not all(f for _n, f, _t in done))
