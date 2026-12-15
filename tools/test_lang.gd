extends SceneTree
## Lang autoload (shared systems audit 17, 2026-12-15): the choice saves safely and reloads,
## Spanish strings resolve, manifest fields pick the right language.
##   godot --headless --path . --script res://tools/test_lang.gd
## Puts the player's real user://language.json back afterwards.

const SaveUtil = preload("res://scripts/common/save_util.gd")
var fails := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	await process_frame
	var lang = root.get_node("Lang")
	var path: String = lang.SETTINGS_PATH
	var had := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_bytes(path) if had else PackedByteArray()
	var cur: String = lang.current

	lang.set_language("es" if cur == "en" else "en")
	lang.set_language("es")
	ok(lang.current == "es" and TranslationServer.get_locale() == "es", "switch to Spanish")
	ok(TranslationServer.translate("Options") != "Options", "a hub string has Spanish")
	ok(str(SaveUtil.read(path).get("language", "")) == "es", "choice saved")
	ok(not FileAccess.file_exists(path + ".tmp"), "no temp file left")
	ok(lang.pick({"title": "Chess", "title_es": "Ajedrez"}, "title") == "Ajedrez", "manifest field in Spanish")
	ok(lang.pick({"title": "Chess"}, "title") == "Chess", "falls back to English")
	lang.set_language("en")
	ok(lang.pick({"title": "Chess", "title_es": "Ajedrez"}, "title") == "Chess", "manifest field in English")

	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(before)
		f.close()
	else:
		DirAccess.remove_absolute(path)
	lang._apply(cur)
	print("lang: %d failure(s)" % fails)
	quit(1 if fails else 0)
