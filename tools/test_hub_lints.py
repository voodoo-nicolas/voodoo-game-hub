#!/usr/bin/env python3
"""Tests for tools/hub_lints.py (the rule lints of `hub.py check`). No Godot needed:

    python tools/test_hub_lints.py

Each lint gets a case that must hit and a case that must stay quiet, and every
message is checked for a STANDARDS section and a way to fix it.
"""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hub_lints as L  # noqa: E402


def make_repo(files: dict[str, str]) -> Path:
    """A throwaway repo folder holding `files` (path -> text)."""
    root = Path(tempfile.mkdtemp(prefix="hub_lints_"))
    for rel, text in files.items():
        f = root / rel
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_bytes(text.encode("utf-8"))
    return root


class StringLineBreaks(unittest.TestCase):
    def test_break_inside_string_is_found(self):
        self.assertEqual(L.string_line_breaks('var a := 1\nvar t := tr("GUESS THE\nPERSON")\n'), [2])

    def test_crlf_break_is_found(self):
        self.assertEqual(L.string_line_breaks('x = "Time\'s up!" + "\r\n" + y\r\n'), [1])

    def test_escaped_newline_is_fine(self):
        self.assertEqual(L.string_line_breaks('var t := "GUESS THE\\nPERSON"\nvar u := \'it"s\'\n'), [])

    def test_triple_quotes_comments_and_continuation_are_fine(self):
        src = 'var a := """one\ntwo"""\n# it\'s "odd\nvar b := "x \\\n y"\n'
        self.assertEqual(L.string_line_breaks(src), [])

    def test_shader_source_is_fine(self):
        self.assertEqual(L.string_line_breaks('const S := "shader_type spatial;\nvoid fragment() {}\n"\n'), [])

    def test_repo_walk_skips_kit_copies_and_names_the_rule(self):
        bad = 'var t := "a\nb"\n'
        root = make_repo({"scripts/games/foo/foo_game.gd": bad, "scripts/games/foo/home_kit.gd": bad,
                          "scripts/games/foo/foo_i18n.gd": bad})
        out = L.lint_string_line_breaks(root)
        self.assertEqual(len(out), 1)
        self.assertIn("scripts/games/foo/foo_game.gd:1", out[0])
        self.assertIn("§12", out[0])
        self.assertIn("\\n", out[0])


class PortraitWide(unittest.TestCase):
    LOCK = "func _ready():\n\tOrientation.lock_portrait()\n"

    def test_portrait_lock_without_wide_branch(self):
        self.assertTrue(L.needs_wide_layout([self.LOCK + "\tvar w := get_viewport_rect().size.x\n"]))

    def test_wide_branch_in_any_script_passes(self):
        self.assertFalse(L.needs_wide_layout([self.LOCK, "func lay():\n\tbox.vertical = size.x <= size.y * 1.15\n"]))
        self.assertFalse(L.needs_wide_layout([self.LOCK + "\tvar wide := s.x > s.y\n"]))

    def test_opt_out_comment(self):
        self.assertFalse(L.needs_wide_layout([self.LOCK + "# portrait-only ok: owner said phone only\n"]))

    def test_no_portrait_lock_no_hit(self):
        self.assertFalse(L.needs_wide_layout(["func _ready():\n\tOrientation.lock_landscape()\n"]))
        self.assertFalse(L.needs_wide_layout(["func _ready():\n\t# Orientation.lock_portrait()\n\tpass\n"]))

    def test_a_comment_that_says_wide_does_not_pass(self):
        self.assertTrue(L.needs_wide_layout([self.LOCK + "\t# todo: wide window\n"]))

    def test_message(self):
        root = make_repo({"scripts/games/foo/foo_game.gd": self.LOCK})
        out = L.lint_portrait_wide(["foo"], root)
        self.assertEqual(len(out), 1)
        self.assertTrue(out[0].startswith("foo:"))
        self.assertIn("§8", out[0])
        self.assertIn("portrait-only ok:", out[0])


class VirtualKeyboard(unittest.TestCase):
    def test_unguarded_call(self):
        src = "func _ask():\n\tedit.clear()\n\tDisplayServer.virtual_keyboard_hide()\n"
        self.assertEqual(L.unguarded_virtual_keyboard(src), [3])

    def test_guarded_call(self):
        src = ("func _ask():\n\tif DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):\n"
               "\t\tDisplayServer.virtual_keyboard_hide()\n")
        self.assertEqual(L.unguarded_virtual_keyboard(src), [])

    def test_commented_call_and_other_function(self):
        src = ("func a():\n\t#DisplayServer.virtual_keyboard_hide()\n\tpass\n\n"
               "func b():\n\tif DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):\n\t\tpass\n\n"
               "func c():\n\tDisplayServer.virtual_keyboard_show(\"\")\n")
        self.assertEqual(L.unguarded_virtual_keyboard(src), [10])

    def test_message(self):
        root = make_repo({"scripts/games/foo/foo_game.gd": "func a():\n\tDisplayServer.virtual_keyboard_show(\"\")\n"})
        out = L.lint_virtual_keyboard(root)
        self.assertEqual(len(out), 1)
        self.assertIn("foo_game.gd:2", out[0])
        self.assertIn("FEATURE_VIRTUAL_KEYBOARD", out[0])
        self.assertIn("§12", out[0])


class CameraFit(unittest.TestCase):
    def test_height_only_fit(self):
        src = "func show_level():\n\tbase_dist = radius / tan(deg_to_rad(cam.fov * 0.5)) * 1.42\n"
        self.assertEqual(L.camera_height_only(src), [2])

    def test_width_fitted_too(self):
        src = ("func show_level():\n\tbase_dist = radius / tan(deg_to_rad(cam.fov * 0.5))\n"
               "\tvar vs := get_viewport().get_visible_rect().size\n\tif vs.x < vs.y:\n\t\tpass\n")
        self.assertEqual(L.camera_height_only(src), [])

    def test_opt_out_and_other_tan(self):
        src = ("func a():\n\td = r / tan(deg_to_rad(cam.fov * 0.5))  # height-fit ok: square view\n\n"
               "func b():\n\tvar slope := rise / tan(angle)\n")
        self.assertEqual(L.camera_height_only(src), [])

    def test_message(self):
        root = make_repo({"scripts/games/foo/foo_world.gd": "func a():\n\td = r / tan(deg_to_rad(cam.fov / 2.0))\n"})
        out = L.lint_camera_fit(root)
        self.assertEqual(len(out), 1)
        self.assertIn("foo_world.gd:2", out[0])
        self.assertIn("§8", out[0])
        self.assertIn("height-fit ok:", out[0])


class PaintedTitles(unittest.TestCase):
    def test_blank_title_with_art_title(self):
        src = 'var cfg := {\n\t"art": "res://games/foo/landing_bg.jpg",\n\t"art_title": [0.1, 0.2],\n\t"title": " ",\n}\n'
        self.assertEqual(L.blank_title_with_art_title(src), [4])

    def test_real_title_or_no_art_title(self):
        self.assertEqual(L.blank_title_with_art_title('"art_title": [0.1, 0.2],\n"title": HELP.TITLE,\n'), [])
        self.assertEqual(L.blank_title_with_art_title('"title": " ",\n'), [])
        self.assertEqual(L.blank_title_with_art_title('# "art_title": [0.1, 0.2],\n"title": " ",\n'), [])

    def test_crop_of_a_wide_picture_on_a_phone(self):
        # The Runner: a 1408x768 painting on a 9:16 phone keeps under a third of its width ("RUNNE").
        self.assertIn("width", L.title_band_crop(1408, 768, (0.02, 0.2), 405, 720))

    def test_crop_of_a_tall_picture_on_a_pc_window(self):
        # Bunco / Barrel Climb: a tall picture on a 1540x720 window loses its top, where the title is.
        self.assertIn("title band", L.title_band_crop(720, 1280, (0.15, 0.36), 1540, 720))

    def test_picture_that_fits(self):
        self.assertEqual(L.title_band_crop(720, 1280, (0.15, 0.36), 405, 720), "")

    def test_art_from_a_const(self):
        src = 'const LANDING_ART := "res://games/foo/landing_bg.jpg"\nvar c := {"art": LANDING_ART, "art_title": [0.22, 0.36]}\n'
        self.assertEqual(L.art_title_setup(src), ("res://games/foo/landing_bg.jpg", (0.22, 0.36)))
        self.assertIsNone(L.art_title_setup('var c := {"art": "res://a.jpg"}\n'))

    def test_messages(self):
        from PIL import Image
        src = 'var cfg := {\n\t"art": "res://games/foo/landing_bg.png",\n\t"art_title": [0.1, 0.2],\n\t"title": " ",\n}\n'
        root = make_repo({"scripts/games/foo/foo_game.gd": src})
        (root / "games/foo").mkdir(parents=True)
        Image.new("RGB", (72, 128)).save(root / "games/foo/landing_bg.png")
        errors, warnings = L.lint_painted_titles(["foo"], root)
        self.assertEqual(len(errors), 1)
        self.assertIn("foo_game.gd:4", errors[0])
        self.assertIn("§3", errors[0])
        self.assertEqual(len(warnings), 2)   # sideways phone and PC cut the band; the phone does not
        self.assertTrue(all(w.startswith("foo:") and "§3" in w and "Never re-crop" in w for w in warnings))


class OwnerArt(unittest.TestCase):
    def test_which_files_are_owner_art(self):
        for p in ("games/bunco/landing_owner.jpg", "games/chess/landing_bg.webp", "games/wolf_pack/art/landing.png",
                  "media/hub/game_art/chess/tile.webp", "media/hub/game_art/chess/hero.webp"):
            self.assertTrue(L.is_owner_art(p), p)
        for p in ("games/bunco/table_felt.jpg", "games/chess/landing_bg.webp.import", "scripts/games/chess/chess_game.gd",
                  "media/hub/game_art/chess/logo.webp"):
            self.assertFalse(L.is_owner_art(p), p)

    def test_changed_deleted_renamed_are_hits_new_is_not(self):
        diff = ("M\tgames/chess/landing_bg.jpg\nD\tmedia/hub/game_art/chess/tile.webp\n"
                "R090\tmedia/hub/game_art/pool/hero.webp\tmedia/hub/game_art/pool/hero_old.webp\n"
                "A\tgames/newgame/landing_bg.jpg\nM\tscripts/games/chess/chess_game.gd\n")
        self.assertEqual(L.owner_art_changes(diff, set()),
                         [("M", "games/chess/landing_bg.jpg"), ("D", "media/hub/game_art/chess/tile.webp"),
                          ("R", "media/hub/game_art/pool/hero.webp")])

    def test_owner_approval_skips_a_path(self):
        self.assertEqual(L.owner_art_changes("M\tgames/chess/landing_bg.jpg\n", {"games/chess/landing_bg.jpg"}), [])

    def test_manifest_picture_removed_or_repointed(self):
        old = {"categories": [{"games": [{"id": "a", "tile_art": "x", "hero_art": "y"}, {"id": "b", "tile_art": "z"}]}]}
        new = {"categories": [{"games": [{"id": "a", "tile_art": "x"}, {"id": "b", "tile_art": "other"}]}]}
        self.assertEqual(L.manifest_art_changes(old, new, set()), ["a.hero_art", "b.tile_art"])
        self.assertEqual(L.manifest_art_changes(old, new, {"manifest:a.hero_art", "manifest:b.tile_art"}), [])
        self.assertEqual(L.manifest_art_changes(old, old, set()), [])

    def test_against_a_real_git_history(self):
        import subprocess
        root = make_repo({"games/foo/landing_bg.jpg": "owner picture", "games/foo/sprite.png": "x",
                          "manifest.json": json.dumps({"categories": [{"games": [{"id": "foo", "tile_art": "t"}]}]})})

        def git(*a):
            subprocess.run(["git", "-C", str(root), "-c", "user.name=t", "-c", "user.email=t@t", *a],
                           check=True, capture_output=True)
        git("init", "-q", "-b", "master")
        git("add", "-A")
        git("commit", "-q", "-m", "base")
        self.assertEqual(L.lint_owner_art(root, "master"), [])
        (root / "games/foo/landing_bg.jpg").write_text("redrawn")
        (root / "games/foo/sprite.png").write_text("y")
        out = L.lint_owner_art(root, "master")
        self.assertEqual(len(out), 1)
        self.assertIn("games/foo/landing_bg.jpg", out[0])
        self.assertIn("§9", out[0])
        self.assertIn("owner_art_ok.json", out[0])
        (root / "tools").mkdir()
        (root / "tools/owner_art_ok.json").write_text(json.dumps(
            {"approved": {"games/foo/landing_bg.jpg": {"date": "2026-12-21", "owner_said": "use the new one"}}}))
        self.assertEqual(L.lint_owner_art(root, "master"), [])
        self.assertEqual(L.lint_owner_art(root, "no-such-branch"), [])


class DescriptionWordCounts(unittest.TestCase):
    def test_counts_spelled_as_words(self):
        self.assertEqual(L.word_count_in("Putt your way through nine holes."), "nine holes")
        self.assertEqual(L.word_count_in("Cientos de niveles te esperan."), "Cientos de niveles")
        self.assertEqual(L.word_count_in("Ocho mundos con viento."), "Ocho mundos")
        # Difficulty counts pass (owner 2026-12-21); a count of content levels in another sentence does not.
        for text in ("Play the computer at three levels, a friend on the same phone.",
                     "Juega contra la máquina en tres niveles o contra un amigo.",
                     "Three levels, from easy to hard.", "Tres niveles de dificultad."):
            self.assertEqual(L.word_count_in(text), "", text)
        self.assertEqual(L.word_count_in("Beat the computer. Fifty levels await."), "Fifty levels")
        self.assertEqual(L.word_count_in("Play the computer at three levels across eight worlds."), "eight worlds")
        self.assertEqual(L.word_count_in("Dozens of hand-made puzzles."), "Dozens of hand-made puzzles")

    def test_plain_descriptions_pass(self):
        for text in ("Fast-paced twin-stick shooter. Pilot a ship and destroy your enemies!",
                     "Two players take turns on one phone.", "Ten questions a round.", "Clear every level."):
            self.assertEqual(L.word_count_in(text), "", text)

    def test_message(self):
        m = {"categories": [{"games": [{"id": "golf", "desc": "Play nine holes.", "desc_es": "Juega y gana."}]}]}
        out = L.lint_description_word_counts(m)
        self.assertEqual(len(out), 1)
        self.assertTrue(out[0].startswith("golf:"))
        self.assertIn('"desc"', out[0])
        self.assertIn("§18", out[0])


class Languages(unittest.TestCase):
    def test_description_in_one_language_only(self):
        m = {"categories": [{"games": [{"id": "a", "title": "A", "title_es": "A", "desc": "Fun."},
                                       {"id": "b", "title": "B", "title_es": "B", "desc": "Fun.", "desc_es": "Fun."},
                                       {"id": "c", "title": "C", "title_es": "C", "desc": "Fun.", "desc_es": "Divertido."}]}]}
        errors, warnings = L.lint_desc_languages(m)
        self.assertEqual(len(errors), 1)
        self.assertTrue(errors[0].startswith("a:") and '"desc_es"' in errors[0] and "§11" in errors[0])
        self.assertEqual(len(warnings), 1)
        self.assertTrue(warnings[0].startswith("b:"))

    def test_untranslated_strings(self):
        master = {"Play": "Jugar", "node_name": None}
        self.assertEqual(L.untranslated(["Play", "node_name", "New game"], master), ["New game"])
        root = make_repo({"scripts/games/foo/foo_game.gd": "x", "scripts/games/foo/home_kit.gd": "x"})
        out = L.lint_untranslated(["foo"], lambda f: ["Play", "New game"], master, root)
        self.assertEqual(len(out), 1)
        self.assertIn("1 string(s)", out[0])
        self.assertIn("es.json", out[0])
        self.assertIn("§11", out[0])


class BoxBudget(unittest.TestCase):
    OUT = ("SHOT x\nBOXES landing 2\n  BOX Button [PLAY] [P: (10, 10), S: (200, 60)]\n"
           "  BOX PanelContainer [Card] [P: (0, 0), S: (9, 9)]\nBOXES pause 5\n  BOX Button [Resume] [P: (0, 0), S: (9, 9)]\nDONE\n")

    def test_parse_shot_output(self):
        s = L.parse_box_output(self.OUT)
        self.assertEqual([(x["id"], x["boxes"]) for x in s], [("landing", 2), ("pause", 5)])
        self.assertEqual(s[0]["names"], ["PLAY (Button)", "Card (PanelContainer)"])

    def test_over_budget_is_an_error_with_the_fix(self):
        report = {"hash": "h1", "screens": [{"id": "landing", "run": "phone 405x720", "boxes": 3, "names": []},
                                            {"id": "pause", "run": "phone 405x720", "boxes": 5, "names": ["Resume (Button)"]}]}
        errors, warnings = L.box_report_problems("foo", report, "h1")
        self.assertEqual(len(errors), 1)
        self.assertIn('"pause"', errors[0])
        self.assertIn("5 boxes (max 3)", errors[0])
        self.assertIn("§19f", errors[0])
        self.assertIn("hub.py boxes foo", errors[0])
        self.assertEqual(warnings, [])

    def test_stale_report_is_a_warning(self):
        errors, warnings = L.box_report_problems("foo", {"hash": "old", "screens": []}, "new")
        self.assertEqual(errors, [])
        self.assertEqual(len(warnings), 1)
        self.assertIn("hub.py boxes foo", warnings[0])

    def test_games_without_a_report_make_one_line(self):
        root = make_repo({"games/a/review/box_report.json": json.dumps({"hash": "h", "screens": []})})
        errors, warnings = L.lint_box_reports(["a", "b", "c"], lambda gid: "h", root)
        self.assertEqual(errors, [])
        self.assertEqual(len(warnings), 1)
        self.assertIn("2 of 3 games", warnings[0])


class HubPy(unittest.TestCase):
    """The pieces of hub.py this audit added or leans on."""

    @classmethod
    def setUpClass(cls):
        import hub
        cls.hub = hub

    def test_check_for_one_game_keeps_only_its_lines(self):
        about = self.hub.about_game
        self.assertTrue(about("chess: 3 strings", "chess"))
        self.assertTrue(about("scripts/games/chess/chess_game.gd:12: x", "chess"))
        self.assertTrue(about('manifest.json chess.tile_art: x', "chess"))
        self.assertFalse(about("chess_puzzles: x", "chess"))
        self.assertFalse(about("scripts/games/mini_golf_3d/a.gd:1: x", "mini_golf"))

    def test_old_hits_are_warnings_only_for_listed_games(self):
        errs = ["scripts/games/chess/a.gd:3: line break", "scripts/games/pool/b.gd:9: line break"]
        keep, warn, unused = L.split_legacy(errs, ["chess", "sudoku"], self.hub.about_game)
        self.assertEqual(keep, [errs[1]])
        self.assertEqual(len(warn), 1)
        self.assertIn("lint_legacy.json", warn[0])
        self.assertEqual(unused, ["sudoku"])

    def test_achievement_cap_is_1000(self):
        # STANDARDS §3b.3: generic badges + ACHIEVEMENTS + CHALLENGES (repeatable x 10) <= 1000 points.
        self.assertEqual(self.hub.GAME_XP_MAX, 1000)
        m = self.hub.load_manifest()
        for line in self.hub.lint_game_xp(m):
            self.assertIn("§3b", line)
            self.assertIn("1000", line)

    def test_description_digit_counts(self):
        m = {"categories": [{"games": [{"id": "nb", "desc": "A 72-level shooter.", "desc_es": "10 preguntas por ronda."}]}]}
        out = self.hub.lint_description_counts(m)
        self.assertEqual(len(out), 1)
        self.assertIn('"desc"', out[0])
        self.assertIn("§18", out[0])

    def test_capitals_words_reach_the_spanish_files(self):
        caps = self.hub._caps_words({"PLAY": "JUGAR", "TABLE": "MESA", "SFX": None, "Play": "Jugar"})
        self.assertEqual(caps, {"PLAY", "TABLE"})
        words = ", ".join('"%s"' % (a + b + "X") for a in "ABCDEFGH" for b in "ABCDEFGH")
        root = make_repo({"menu.gd": 'b.text = tr("PLAY")\nbus = "SFX"\n', "words.gd": 'const W = ["TABLE", %s]\n' % words})
        self.assertEqual(self.hub._display_literals(root / "menu.gd", caps), ["PLAY"])
        self.assertEqual(self.hub._display_literals(root / "words.gd", caps), [])   # a puzzle's word list
        self.assertEqual(self.hub._display_literals(root / "menu.gd"), [])


class RawFiles(unittest.TestCase):
    PRESETS = '[preset.0]\nname="A"\ninclude_filter="games/*"\n[preset.1]\nname="WindowsTest"\ninclude_filter="{}"\n'

    def repo(self):
        return make_repo({"scripts/games/foo/foo_art.gd": 'const P := "res://games/foo/tex/all.pak"\nconst Q := "res://games/foo/gone.bin"\n',
                          "games/foo/tex/all.pak": "x"})

    def test_left_out_is_found(self):
        out = L.lint_raw_files(["foo"], self.PRESETS.format("scripts/games/*/*.json"), self.repo())
        self.assertEqual(len(out), 1)
        self.assertIn("games/foo/tex/all.pak", out[0])
        self.assertIn("include_filter", out[0])

    def test_listed_is_fine(self):
        self.assertEqual(L.lint_raw_files(["foo"], self.PRESETS.format("scripts/games/*/*.json, games/*.pak"), self.repo()), [])

    def test_names_put_together_are_found(self):
        root = make_repo({"scripts/games/foo/foo_air.gd": 'const DIR := "res://games/foo/light/"\nvar f := FileAccess.open(DIR + id + ".bin", FileAccess.READ)\n',
                          "scripts/games/foo/foo_map.gd": 'var p := "res://games/foo/maps/%s.dat" % id\nconst M := "res://games/foo/models/"\n',
                          "scripts/games/foo/foo_man.gd": 'const M := "res://games/foo/models/"\nvar e := ".bin"\n',
                          "games/foo/light/street.bin": "x", "games/foo/maps/one.dat": "x", "games/foo/maps/notes.md": "x",
                          "games/foo/models/man.gltf": "x", "games/foo/models/man.bin": "x"})
        out = L.lint_raw_files(["foo"], self.PRESETS.format("scripts/games/*/*.json"), root)
        self.assertEqual(len(out), 2, out)
        self.assertIn("games/foo/light/street.bin", out[0])
        self.assertIn("games/foo/maps/one.dat", out[1])
        self.assertEqual(L.lint_raw_files(["foo"], self.PRESETS.format("games/*/light/*.bin, games/*/maps/*"), root), [])


if __name__ == "__main__":
    unittest.main(verbosity=1)
