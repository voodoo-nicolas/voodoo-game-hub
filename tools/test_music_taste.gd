extends SceneTree

## Headless test: more / less / never (STANDARDS 7.1c): the odds of music.gd's _pick_song, and that a rating is kept.
##   godot --headless --path . --script res://tools/test_music_taste.gd      (run it on a throwaway APPDATA)

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	fails += 0 if cond else 1

func _initialize() -> void:
	_run.call_deferred()

func _count(m: Node, list: Array, n: int) -> Dictionary:
	var got := {}
	for i in n:
		var t: String = list[m._pick_song(list, i)].title
		got[t] = int(got.get(t, 0)) + 1
	return got

func _run() -> void:
	var m := root.get_node("Music")
	var had := FileAccess.get_file_as_string(m.TASTE_PATH) if FileAccess.file_exists(m.TASTE_PATH) else ""
	if had != "":
		DirAccess.remove_absolute(m.TASTE_PATH)
	var list := ["A", "B", "C", "D"].map(func(t): return {"id": t.to_lower(), "title": t})
	ok(_count(m, list, 400) == {"A": 100, "B": 100, "C": 100, "D": 100}, "nothing rated: they take turns")
	m.rate_song("A", 1)
	m.rate_song("B", -1)
	m.rate_song("C", -2)
	var c := _count(m, list, 8000)   # odds 3 : 0.2 : 0 : 1
	ok(not c.has("C"), "never = never (%s)" % str(c))
	ok(absf(int(c.get("A", 0)) / 8000.0 - 3.0 / 4.2) < 0.03, "more = three times as often")
	ok(absf(int(c.get("B", 0)) / 8000.0 - 0.2 / 4.2) < 0.02, "less = a fifth")
	ok(m.song_taste() == {"A": 1.0, "B": -1.0, "C": -2.0}, "kept in the file")
	m.rate_song("A", 0)
	ok(not m.song_taste().has("A"), "normal = out of the file")
	for t in ["A", "B", "C", "D"]:
		m.rate_song(t, -2)
	var i: int = m._pick_song(list, 2)
	ok(i >= 0 and i < 4, "all of them never: still a valid pick (%d)" % i)
	DirAccess.remove_absolute(m.TASTE_PATH)
	if had != "":
		FileAccess.open(m.TASTE_PATH, FileAccess.WRITE).store_string(had)
	print("FAILED %d" % fails if fails else "all passed")
	quit(1 if fails else 0)
