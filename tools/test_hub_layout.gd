extends SceneTree

## Headless test of the layout file and the core pack's rules (owner 2026-12-23):
##   godot --headless --path . --script res://tools/test_hub_layout.gd
## hub_layout.gd parsing, Catalog's use of it (banner, Home rows, categories, also_in, dev
## games never leaking), core_update.gd's choice of pack and file rule, boot.gd's state rules,
## and the directory rewrite that strips a core pack. Writes only under user://core_test.
## The start-up half (boot.gd mounting a pack before the other autoloads) needs a built app:
## docs/claude/core-pack.md "Testing".

const HubLayout = preload("res://scripts/common/hub_layout.gd")
const CoreUpdate = preload("res://scripts/common/core_update.gd")
const Boot = preload("res://scripts/common/boot.gd")
const Categories = preload("res://scripts/hub/categories.gd")
const Version = preload("res://scripts/common/version.gd")

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _initialize() -> void:
	var catalog = root.get_node("Catalog")
	await process_frame
	var boot = root.get_node_or_null("Boot")
	ok(boot != null and root.get_child(0) == boot, "Boot is the first autoload")
	ok(boot != null and int(boot.mounted) == 0 and int(boot.core) == Version.CORE, "headless: no core pack mounted, core = Version.CORE")

	# ---- 1. the file as shipped
	ok(not catalog.layout.is_empty(), "the bundled hub_layout.json parses")
	ok(not catalog.featured.is_empty() and not catalog.starter.is_empty(), "banner and Start here have games")
	ok(Categories.ids().size() == Categories.LIST.size(), "shipped file: the app's own categories")
	var plain: Array = catalog.home_rows(["board", "puzzle"])
	ok(plain == ["new", "updated", "favs", "cat:board", "cat:puzzle"], "shipped file: Home rows as before (%s)" % str(plain))

	# ---- 2. parsing
	ok(HubLayout.parse(null).is_empty() and HubLayout.parse({"format": 99}).is_empty(), "not a layout / a newer format: rejected")
	var all: Array = catalog.all_games().filter(func(g): return not catalog.is_dev(g))
	var a := str(all[0].id)
	var b := str(all[1].id)
	var c := str(all[2].id)
	var dev_games: Array = []
	for cat in catalog._all_categories:
		for g in cat.games:
			if str(g.get("category", "")) == "dev" and g.has("id"):
				dev_games.append(str(g.id))
	var a_cat := str(catalog.get_game(a).category)
	var other_cat := "sports" if a_cat != "sports" else "dice"
	var raw := {"format": 1,
		"banner": [a, {"id": b, "tag": "New", "tag_es": "Nuevo"}, {"id": c, "until": "2000-01-01"}, "no_such_game", 7],
		"starter": [b, a],
		"home": ["favorites", {"id": "picks", "title": "Our picks", "title_es": "Nuestra selección", "games": [b, a] + dev_games.slice(0, 1)},
			{"id": "old", "title": "Old", "title_es": "Viejo", "games": [a], "until": "2000-01-01"},
			{"id": "bad"}, "category:puzzle", "nonsense", "categories", "new"],
		"category_order": "listed",
		"categories": [{"id": "racing", "en": "Racing", "es": "Carreras", "icon": "no-such-icon", "art": "arcade", "min_games": 1},
			{"id": "dice", "hidden": true}, {"id": a_cat, "first": [a]}, {"id": "dev", "hidden": true}, {"id": "nolabel"}],
		"also_in": {b: ["racing"], "no_such_game": ["racing"]}}
	if not dev_games.is_empty():
		raw.also_in[dev_games[0]] = ["racing"]
	var parsed := HubLayout.parse(raw)
	ok(parsed.banner.size() == 4 and parsed.home.size() == 6, "parse: bad entries dropped (banner %d, home %d)" % [parsed.banner.size(), parsed.home.size()])
	ok(HubLayout.active({"from": "2026-01-01", "until": "2026-01-31"}, "2026-01-31") and not HubLayout.active({"until": "2026-01-31"}, "2026-02-01")
		and not HubLayout.active({"from": "2026-03-01"}, "2026-02-01"), "dates: from / until are inclusive")

	# ---- 3. Catalog with that file
	ok(catalog._apply_layout(raw), "Catalog adopts the test layout")
	ok(catalog.featured == [a, b], "banner: dated-out and unknown games skipped (%s)" % str(catalog.featured))
	ok(catalog.starter == [b, a], "Start here from the file")
	ok(catalog.banner_tag(b) == "New" and catalog.banner_tag(a) == "", "banner tag: the file's own, else none")
	ok(Categories.is_valid("racing") and Categories.label("racing") == "Racing" and str(Categories.info("racing").icon) == Categories.NEW_ICON,
		"new category: label, and the stand-in icon for an unknown one")
	ok(not Categories.is_valid("nolabel"), "a new category without a label is ignored")
	ok(not Categories.ids().has("dice") and Categories.is_valid("dice"), "hidden category: off the rail, still valid for its games")
	ok(Categories.ids().has("dev") and Categories.ids()[-1] == "dev", "In development can't be hidden and stays last")
	ok(Categories.ids()[0] == "racing", "listed order: the file's categories first")
	ok(Categories.min_games("racing") == 1 and Categories.min_games("puzzle") == Categories.MIN_GAMES_TO_SHOW, "min_games per category")
	var racing: Array = catalog.games_in("racing").map(func(g): return str(g.id))
	ok(racing == [b], "also_in adds a game to a category, never a game in development (%s)" % str(racing))
	ok(str(catalog.games_in(a_cat)[0].id) == a, "first: the named game leads its category")
	ok(catalog.games_in("dev").all(func(g): return str(g.category) == "dev"), "nothing is added to In development")
	var rows: Array = catalog.home_rows(["racing", "puzzle", other_cat])
	ok(rows == ["favs", "row:picks", "cat:puzzle", "cat:racing", "cat:" + other_cat, "new"], "Home rows in the file's order (%s)" % str(rows))
	var picks: Dictionary = catalog.layout_row("row:picks")
	ok(str(picks.title) == "Our picks" and picks.games.size() >= 2 and str(picks.games[0].id) == b, "a hand-picked row: title and games in order")
	ok(catalog.layout_row("row:nope").is_empty(), "an unknown row is empty")

	# a category that only the layout file defines, named by a game
	var g0: Dictionary = catalog.get_game(c)
	var keep_raw := str(g0.get("category_raw", ""))
	g0["category_raw"] = "racing"
	catalog._resolve_categories()
	ok(str(g0.category) == "racing", "a game may name a category the file adds")
	g0["category_raw"] = keep_raw

	# back to the shipped file
	ok(catalog._apply_layout(catalog._read_json_file(catalog.BUNDLED_LAYOUT)), "shipped layout restored")
	ok(not Categories.is_valid("racing") and Categories.ids().has("dice"), "restoring drops the test categories")

	# ---- 4. core pack: which one, which files
	var sha := "a".repeat(64)
	var e2 := {"version": 2, "url": "https://x/core-v2.pck", "sha256": sha, "size": 10, "min_build": 1}
	var e3 := {"version": 3, "url": "https://x/core-v3.pck", "sha256": sha, "size": 10, "min_build": 1, "testers": true}
	var e9 := {"version": 9, "url": "https://x/core-v9.pck", "sha256": sha, "size": 10, "min_build": 100000}
	ok(int(CoreUpdate.pick([e2, e3, e9], 1, 77, false).get("version", 0)) == 2, "pick: a player gets the newest public pack that fits the build")
	ok(int(CoreUpdate.pick([e2, e3, e9], 1, 77, true).get("version", 0)) == 3, "pick: a tester gets the testers' pack")
	ok(CoreUpdate.pick([e2, e3], 3, 77, true).is_empty(), "pick: nothing newer than what runs")
	ok(int(CoreUpdate.pick([e2, e3], 1, 77, true, [3.0]).get("version", 0)) == 2, "pick: a version marked bad on this device is skipped")
	ok(CoreUpdate.pick(e2, 1, 77, false) == e2, "pick: a single entry works too")
	ok(CoreUpdate.pick({"version": 5, "url": "http://x", "sha256": sha, "size": 10}, 1, 77, false).is_empty()
		and CoreUpdate.pick({"version": 5, "url": "https://x", "sha256": "short", "size": 10}, 1, 77, false).is_empty(), "pick: needs https and a full sha256")
	ok(CoreUpdate.pick({"version": 5, "url": "https://x", "sha256": sha, "size": 10, "max_build": 50}, 1, 77, false).is_empty(), "pick: max_build is respected")
	ok(CoreUpdate.keeps("scripts/hub/hub.gdc") and CoreUpdate.keeps("scripts/common/catalog.gd.remap") and CoreUpdate.keeps("scenes/hub/hub.tscn.remap"), "keeps: shared code")
	ok(not CoreUpdate.keeps("scripts/common/boot.gdc") and not CoreUpdate.keeps("scripts/common/version.gd.remap")
		and not CoreUpdate.keeps("project.binary") and not CoreUpdate.keeps(".godot/global_script_class_cache.cfg")
		and not CoreUpdate.keeps("scripts/games/chess/chess_game.gdc") and not CoreUpdate.keeps("media/hub/x.png"),
		"keeps: never the loader, the version, project settings, a game or media")
	ok(Boot.fits_build({"min_build": Version.BUILD_NUMBER, "max_build": 0}) and not Boot.fits_build({"min_build": Version.BUILD_NUMBER + 1})
		and not Boot.fits_build({"min_build": 1, "max_build": Version.BUILD_NUMBER - 1}), "Boot.fits_build")
	ok(Boot.is_bad({"bad": [4.0, 6]}, 6) and not Boot.is_bad({"bad": [4.0]}, 5) and not Boot.is_bad({}, 5), "Boot.is_bad reads numbers as JSON gives them")

	# ---- 5. stripping a pack to what a core pack may carry
	var dir := "user://core_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var src := dir + "/in.pck"
	var dst := dir + "/out.pck"
	var tmp := dir + "/f.txt"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("extends RefCounted\nconst MARK := 41\n")
	f.close()
	var packer := PCKPacker.new()
	ok(packer.pck_start(src) == OK, "test pack started")
	for path in ["res://scripts/common/zz_core_test.gd", "res://scripts/common/boot.gd", "res://scripts/common/version.gd",
			"res://project.binary", "res://scripts/games/chess/zz_core_test.gd"]:
		packer.add_file(path, tmp)
	packer.flush()
	ok(catalog.write_overlay(src, dst, CoreUpdate.keeps) == "", "the pack's directory is rewritten")
	var boot_before := FileAccess.get_file_as_string("res://scripts/common/boot.gd")
	ok(ProjectSettings.load_resource_pack(dst, true), "the stripped pack mounts")
	ok(FileAccess.file_exists("res://scripts/common/zz_core_test.gd"), "its shared file is there")
	ok(not FileAccess.file_exists("res://scripts/games/chess/zz_core_test.gd"), "a game file in it was stripped")
	ok(FileAccess.get_file_as_string("res://scripts/common/boot.gd") == boot_before, "boot.gd in it was stripped: the app's own stays")
	for p in [src, dst, tmp]:
		DirAccess.remove_absolute(p)   # a mounted pack may stay locked on Windows: harmless leftovers
	DirAccess.remove_absolute(dir)

	print("hub layout + core pack: %s" % ("ALL OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
