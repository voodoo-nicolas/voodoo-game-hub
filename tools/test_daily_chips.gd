extends SceneTree
## Daily chips (Blackjack, Poker; owner 2026-12-24): the rules, without a screen.
##   <godot> --headless --path . --script res://tools/test_daily_chips.gd

var D
var bad := 0

func ok(what: String, got, want) -> void:
	if got != want:
		bad += 1
		print("  FAIL %s: got %s, want %s" % [what, got, want])

func _initialize() -> void:
	D = load("res://tools/templates/daily_chips.gd") if ResourceLoader.exists("res://tools/templates/daily_chips.gd") else load("res://daily_chips.gd")
	var p := {}
	ok("free, first day", D.top_up(p, 0, false, 10), 1000)
	ok("free, same day again", D.top_up(p, 1000, false, 10), 0)
	ok("free, all lost the same day", D.top_up(p, 0, false, 10), 0)
	ok("free, next day after losing", D.top_up(p, 0, false, 11), 1000)
	ok("free, next day with 400 left", D.top_up(p, 400, false, 12), 600)
	ok("free, a big stack stays as it is", D.top_up(p, 5000, false, 13), 0)
	ok("free, the board counts every chip", D.fair(p, 5000), 5000)
	ok("clock set back: a new day only once", D.top_up(p, 5000, false, 13), 0)
	var s := {}
	ok("subscriber, first day", D.top_up(s, 0, true, 10), 3000)
	ok("subscriber, all lost", D.top_up(s, 0, true, 10), 0)
	s = {}
	D.top_up(s, 0, true, 10)
	ok("subscriber's 3,000 counts as 1,000", D.fair(s, 3000), 1000)
	ok("subscriber doubles it: counts as 2,000", D.fair(s, 6000), 2000)
	ok("subscriber, next day with 6,000", D.top_up(s, 6000, true, 11), 0)
	ok("  still counts as 2,000", D.fair(s, 6000), 2000)
	var u := {}
	D.top_up(u, 0, false, 10)
	ok("subscribes the same day: the rest of the 3,000", D.top_up(u, 200, true, 10), 2000)
	ok("  adds nothing to the board", D.fair(u, 2200), 200)
	ok("subscription ends the same day: nothing taken, nothing given", D.top_up(u, 2200, false, 10), 0)
	var h := {}
	D.top_up(h, 0, false, 10)
	D.helped(h, 1000, 1500)
	ok("a hand won with a help adds nothing", D.fair(h, 1500), 1000)
	D.helped(h, 1000, 900)
	ok("  and a lost one is not made up", D.fair(h, 900) <= 900, true)
	ok("numbers", [D.num(0), D.num(999), D.num(1000), D.num(1234567)], ["0", "999", "1,000", "1,234,567"])
	print("daily chips: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
