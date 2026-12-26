extends RefCounted

## The player's own choices (⚙ Options), apart from the story save: picture quality, how the view turns, whose
## eyes. {"quality": -1 auto | 0..3, "look": 0..2, "invert": bool, "eyes": bool, "pad": bool}

const PATH := "user://turned2_prefs.json"
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Look = preload("res://scripts/games/turned2/turned2_look.gd")
const SPEEDS := [0.6, 1.0, 1.6]

static var test_level := -1          # a test sets this: no file, no guessing

static func all() -> Dictionary:
	var d = SaveUtil.read(PATH)
	return d if d is Dictionary else {}

static func put(key: String, v: Variant) -> void:
	var d := all()
	d[key] = v
	SaveUtil.write(PATH, d)

static func quality() -> int:
	return clampi(int(all().get("quality", -1)), -1, 3)

## The level the world is built with.
static func level() -> int:
	if test_level >= 0:
		return test_level
	var q := quality()
	return Look.auto_level() if q < 0 else q

static func look_step() -> int:
	return clampi(int(all().get("look", 1)), 0, 2)

static func flag(key: String) -> bool:
	return bool(all().get(key, false))
