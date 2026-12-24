extends RefCounted

## The puzzle of the day (owner 2026-12-24): the same one for everybody, made from the date, so nothing
## has to be downloaded. Today's is free; the days before it are for subscribers (the archive).
## Easy at the start of the week, Expert on Sunday.
## Own save (a daily in progress never replaces the normal puzzle) and own list of solved days.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://sudoku_daily_save.json"
const DONE_PATH := "user://sudoku_daily.json"
## Days before today in the archive: four weeks.
const ARCHIVE_DAYS := 28
## Level by weekday, Sunday first (Time's own order).
const LEVELS := ["expert", "easy", "easy", "medium", "medium", "hard", "hard"]
const DAY := 86400

## "2026-12-24", `back` days before today (the phone's own date).
static func date(back: int = 0) -> String:
	var today := Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())
	return Time.get_date_string_from_unix_time(today - back * DAY)

static func level(day: String) -> String:
	var t := Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(day))
	return LEVELS[int(t.weekday)]

## The same number on every phone for a date.
static func seed_of(day: String) -> int:
	return int(day.replace("-", "")) * 7919 + 17

static func done() -> Dictionary:
	var d = SaveUtil.read(DONE_PATH)
	return d if d is Dictionary else {}

## Seconds of the best solve of that day, or -1.
static func solved(day: String) -> int:
	return int(done().get(day, -1))

## Keeps the fastest solve. A solve with a hint counts as solved, but never beats a time.
static func mark(day: String, seconds: float, helped: bool) -> void:
	var d := done()
	var t := maxi(1, int(round(seconds)))
	if d.has(day) and (helped or int(d[day]) <= t):
		return
	d[day] = t
	SaveUtil.write(DONE_PATH, d)

## The day of the saved daily puzzle, "" when there is none.
static func saved_day() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return str(d.get("daily", "")) if d is Dictionary else ""
