extends SceneTree

## Headless test of the cloud-progress merge (STANDARDS §18):
##   godot --headless --path . --script res://tools/test_cloud_save.gd
## GameInfo.merge_stats, and SaveUtil's .tmp fallback (writes and deletes user://_test_save_util.json);
## no other save data, no network.

const GameInfo = preload("res://scripts/common/game_info.gd")
var fails := 0

func _initialize() -> void:
	var local := {"Wins": 3, "Best score": 500, "Best time (Hard)": 90.0, "Fewest moves": 20, "_seen": 1, "Only here": 7}
	var cloud := {"Wins": 5, "Best score": 400, "Best time (Hard)": 70.0, "Fewest moves": 25, "Only cloud": 2}
	var m: Dictionary = GameInfo.merge_stats(local, cloud)
	ok(int(m["Wins"]) == 5, "counts keep the bigger")
	ok(int(m["Best score"]) == 500, "highs keep the bigger")
	ok(float(m["Best time (Hard)"]) == 70.0, "best time keeps the smaller")
	ok(int(m["Fewest moves"]) == 20, "fewest keeps the smaller")
	ok(int(m["Only here"]) == 7 and int(m["Only cloud"]) == 2, "keys from both sides")
	ok(int(local["Wins"]) == 3, "local not changed in place")
	ok(GameInfo.merge_stats(m, m) == m, "merging equal copies changes nothing")
	_save_util()
	print("FAILED %d" % fails if fails else "ALL OK")
	quit(1 if fails else 0)

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

## SaveUtil (audit 2026-12-14): a crash that left only the .tmp copy keeps the save; delete() clears both.
func _save_util() -> void:
	const SaveUtil = preload("res://scripts/common/save_util.gd")
	var p := "user://_test_save_util.json"
	SaveUtil.delete(p)
	ok(SaveUtil.write(p, {"a": 1}) and int(SaveUtil.read(p)["a"]) == 1, "write + read")
	DirAccess.rename_absolute(p, p + ".tmp")   # what a crash mid-rename on Windows leaves
	ok(SaveUtil.read(p) is Dictionary and int(SaveUtil.read(p)["a"]) == 1, "only the .tmp left: read falls back to it")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	ok(int(SaveUtil.read(p)["a"]) == 1, "a broken file: read falls back to the .tmp")
	ok(SaveUtil.write(p, {"a": 2}) and int(SaveUtil.read(p)["a"]) == 2, "a new write wins over an old .tmp")
	SaveUtil.delete(p)
	ok(SaveUtil.read(p) == null and not FileAccess.file_exists(p + ".tmp"), "delete clears the file and its .tmp")
