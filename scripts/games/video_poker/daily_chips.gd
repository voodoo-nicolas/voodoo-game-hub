extends RefCounted

## Daily chips for the chip games, Blackjack and Poker (owner 2026-12-24: 1,000 chips a day free, 3,000 for
## subscribers, lost = done until tomorrow). Play chips only, never sold.
##
## GENERATED: `python tools/hub.py sync` copies tools/templates/daily_chips.gd to every game that names it.
##
## The game keeps a `purse` Dictionary in its chips file: day (local day number), given (chips allowed today),
## share. Once a day a stack below the day's amount is filled up to it; a bigger stack stays as it is.
##
## share = how much of the stack counts for the "Most chips" board (1 = all of it). A subscriber's 3,000
## counts as the free 1,000, and so does every chip won with it, in proportion: bigger bets from a bigger
## stack are no edge on the board. A win made with a help adds nothing to it either (helped()).

const FREE := 1000
const SUB := 3000

static func allowance(full: bool) -> int:
	return SUB if full else FREE

static func today() -> int:
	return int(Time.get_unix_time_from_datetime_dict(Time.get_date_dict_from_system()) / 86400)

## Chips to add to the stack now (0 = none). total = all the player's chips, also those on a table.
static func top_up(purse: Dictionary, total: int, full: bool, day: int = today()) -> int:
	var fresh := int(purse.get("day", -1)) != day
	var given: int = 0 if fresh else int(purse.get("given", 0))
	var allow := allowance(full)
	purse.day = day
	if allow <= given:
		return 0
	purse.given = allow
	var counts := fair(purse, total)
	var add := maxi(0, allow - total) if fresh else allow - given   # subscribed today: the rest of the day's chips
	if fresh:
		counts = maxi(counts, FREE)
	_count(purse, counts, total + add)
	return add

## What the stack is worth on the "Most chips" board.
static func fair(purse: Dictionary, total: int) -> int:
	return int(round(total * clampf(float(purse.get("share", 1.0)), 0.0, 1.0)))

## After a hand won with a help: the board still counts what the stack was worth before it.
static func helped(purse: Dictionary, fair_before: int, total: int) -> void:
	if fair(purse, total) > fair_before:
		_count(purse, fair_before, total)

static func _count(purse: Dictionary, counts: int, total: int) -> void:
	purse.share = clampf(float(counts) / total, 0.0, 1.0) if total > 0 else 1.0

## "New chips in 5 h 12 min." (translated): at local midnight.
static func wait_text() -> String:
	var t := Time.get_time_dict_from_system()
	var left := 1440 - int(t.hour) * 60 - int(t.minute)
	return str(TranslationServer.translate("New chips in %d h %d min.")) % [left / 60, left % 60]

static func num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out
