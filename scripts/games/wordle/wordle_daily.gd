extends RefCounted

## The word of the day (owner 2026-12-24): the same one for everybody, made from the date, so nothing has
## to be downloaded. Today's is free; the four weeks before it are for subscribers (the archive).
## English and Spanish have their own word and their own results. No word comes twice until all have been used.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://wordle_daily_save.json"
const DONE_PATH := "user://wordle_daily.json"
const ARCHIVE_DAYS := 28
const DAY := 86400
const LOST := 0   # in the list of results: played and not found

## "2026-12-24", `back` days before today (the phone's own date).
static func date(back: int = 0) -> String:
	var today := Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())
	return Time.get_date_string_from_unix_time(today - back * DAY)

## The word of `day` from `list`: a fixed shuffle of the whole list, walked one word a day.
static func word(day: String, list: Array) -> String:
	var n := int(Time.get_unix_time_from_datetime_string(day)) / DAY
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224 + n / list.size()
	var order := range(list.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	return str(list[order[n % list.size()]])

static func _key(day: String, spanish: bool) -> String:
	return ("es:" if spanish else "en:") + day

static func done() -> Dictionary:
	var d = SaveUtil.read(DONE_PATH)
	return d if d is Dictionary else {}

## Guesses it took that day, LOST, or -1 = not played yet.
static func result(day: String, spanish: bool) -> int:
	return int(done().get(_key(day, spanish), -1))

## The first result of a day stays.
static func mark(day: String, spanish: bool, guesses: int) -> void:
	var d := done()
	if d.has(_key(day, spanish)):
		return
	d[_key(day, spanish)] = guesses
	SaveUtil.write(DONE_PATH, d)
