extends RefCounted

## The crossword of the day (owner 2026-12-24): the same one for everybody, made from the date, so nothing has
## to be downloaded. Today's is free; the four weeks before it are for subscribers (the archive).
## English and Spanish have their own puzzle and their own results.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://crossword_daily_save.json"
const DONE_PATH := "user://crossword_daily.json"
const ARCHIVE_DAYS := 28
const DAY := 86400

## "2026-12-24", `back` days before today (the phone's own date).
static func date(back: int = 0) -> String:
	var today := Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())
	return Time.get_date_string_from_unix_time(today - back * DAY)

## The seed of `day`'s puzzle.
static func seed_of(day: String) -> int:
	return 20261225 + (int(Time.get_unix_time_from_datetime_string(day)) / DAY) * 7919 % 900000000

static func _key(day: String, spanish: bool) -> String:
	return ("es:" if spanish else "en:") + day

static func done() -> Dictionary:
	var d = SaveUtil.read(DONE_PATH)
	return d if d is Dictionary else {}

## Seconds it took that day, or -1 = not played yet.
static func result(day: String, spanish: bool) -> int:
	return int(done().get(_key(day, spanish), -1))

## The first result of a day stays.
static func mark(day: String, spanish: bool, secs: int) -> void:
	var d := done()
	if d.has(_key(day, spanish)):
		return
	d[_key(day, spanish)] = secs
	SaveUtil.write(DONE_PATH, d)
