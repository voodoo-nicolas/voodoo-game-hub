extends SceneTree

## Helps counter (STANDARDS §17, Landing kit; money model 2026-12-23): a free
## player holds 1, back 12 h after it was used; a subscriber gets 5 a day, new
## at local midnight. Restores the player's real user://helps.json afterwards.
##   godot --headless --path . --script res://tools/test_helps.gd

const Kit = preload("res://tools/templates/home_kit.gd")
const HALF := 43200
const ID := "test_helps_game"

var fails := 0

func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func put(rec: Dictionary) -> void:
	var all: Dictionary = Kit._helps_all()
	all[ID] = rec
	var f := FileAccess.open(Kit.HELPS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f = null

func ago(secs: int) -> int:
	return int(Time.get_unix_time_from_system()) - secs

func _init() -> void:
	var backup := ""
	if FileAccess.file_exists(Kit.HELPS_PATH):
		backup = FileAccess.get_file_as_string(Kit.HELPS_PATH)
	var all: Dictionary = Kit._helps_all()
	all.erase(ID)
	var f := FileAccess.open(Kit.HELPS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f = null

	# ---- a game not moved to the money model yet: the old pool, 3 max, one back every 24 h
	Kit.daily_helps = false
	Kit.access_test = 1   # a subscriber changes nothing there
	check(Kit.helps_left(ID) == 3, "old pool: a new game has 3")
	check(Kit.use_help(ID) and Kit.use_help(ID) and Kit.use_help(ID) and not Kit.use_help(ID), "old pool: 3, no 4th")
	check(abs(Kit.help_wait(ID) - 86400) <= 2, "old pool: 24 h after the last use")
	put({"left": 0, "stamp": ago(2 * 86400 + 5)})
	check(Kit.helps_left(ID) == 2, "old pool: 48 h, two back")
	put({"left": 0, "stamp": ago(10 * 86400)})
	check(Kit.helps_left(ID) == 3 and Kit.help_wait(ID) == 0, "old pool: capped at 3")
	check(Kit.help_offer_text() == "", "old pool: no offer line")
	all = Kit._helps_all()
	all.erase(ID)
	f = FileAccess.open(Kit.HELPS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f = null
	Kit.daily_helps = true
	# ---- free player
	Kit.access_test = 0
	check(Kit.help_max() == 1 and Kit.helps_left(ID) == 1, "free: a new game has 1")
	check(Kit.help_wait(ID) == 0, "free: no wait when it is there")
	check(Kit.use_help(ID), "free: spend it")
	check(Kit.helps_left(ID) == 0 and not Kit.use_help(ID), "free: then 0, no second one")
	check(abs(Kit.help_wait(ID) - HALF) <= 2, "free: the wait is 12 h after the use")
	put({"stamp": ago(HALF - 3600), "day": Kit._today(), "used": 1})
	check(Kit.helps_left(ID) == 0 and abs(Kit.help_wait(ID) - 3600) <= 2, "free: 11 h later still 0, 1 h to go")
	put({"stamp": ago(HALF + 5), "day": Kit._today(), "used": 1})
	check(Kit.helps_left(ID) == 1, "free: 12 h later it is back")
	put({"stamp": ago(30 * 86400), "day": "2000-01-01", "used": 9})
	check(Kit.helps_left(ID) == 1, "free: never more than 1")
	# a record from before 2026-12-23 ({left, stamp}): only the stamp counts
	put({"left": 2, "stamp": ago(3600)})
	check(Kit.helps_left(ID) == 0, "old record, used 1 h ago: 0")
	put({"left": 0, "stamp": ago(HALF + 5)})
	check(Kit.helps_left(ID) == 1, "old record, used 12 h ago: 1")
	# a clock set back (stamp in the future) counts from now, never negative
	put({"stamp": ago(-5 * 86400), "day": Kit._today(), "used": 1})
	check(Kit.helps_left(ID) == 0 and Kit.help_wait(ID) <= HALF, "future stamp: 12 h at most")
	check(Kit.help_wait_text(ID) != "", "wait text")
	# ---- subscriber (or comp account): 5 a day
	Kit.access_test = 1
	put({"stamp": ago(60), "day": Kit._today(), "used": 1})
	check(Kit.help_max() == 5 and Kit.helps_left(ID) == 4, "subscriber: the one used today counts, 4 left")
	for i in 4:
		check(Kit.use_help(ID), "subscriber: spend %d" % (i + 2))
	check(Kit.helps_left(ID) == 0 and not Kit.use_help(ID), "subscriber: 5 a day, no 6th")
	check(Kit.help_wait(ID) > 0 and Kit.help_wait(ID) <= 86400, "subscriber: the wait runs to midnight")
	put({"stamp": ago(60), "day": "2000-01-01", "used": 5})
	check(Kit.helps_left(ID) == 5, "subscriber: a new day has 5")
	check(Kit.help_offer_text() == "", "subscriber: no offer line")
	# ---- the subscription ends: back to the free rule, play never blocked
	Kit.access_test = 0
	put({"stamp": ago(60), "day": Kit._today(), "used": 3})
	check(Kit.helps_left(ID) == 0, "lapsed: used a minute ago -> 0")
	Kit.access_test = -1

	if backup != "":
		f = FileAccess.open(Kit.HELPS_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f = null
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Kit.HELPS_PATH))
	print("helps: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
