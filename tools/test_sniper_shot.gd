extends SceneTree
## Sniper Shot rules, headless:  godot --headless --path . --script res://tools/test_sniper_shot.gd
const E = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")
const D = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("  FAIL ", what)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# one of each thing
	var g := E.new()
	g.setup(0)
	g.body[1] = {"x": 0.95 + 0.9, "stance": E.STAND, "dir": 1}
	ok(E.behind(E.in_front(Vector2(1.3, 0.7))).is_equal_approx(Vector2(1.3, 0.7)), "plane maths there and back")
	var w: Dictionary = g.cover[1].walls[0]
	var aim := Vector2(w.x, 1.1)
	g.body[1].x = 6.5
	var r := g.fire(0, aim)
	ok(r.kind == "wall" and r.bricks.size() >= 3 and r.dmg == 0.0, "a wall shot breaks bricks: %s" % [r.bricks.size()])
	g.body[1] = {"x": E.behind(aim).x, "stance": E.STAND, "dir": 1}
	r = g.fire(0, aim)
	ok(r.kind == "hit" and r.part == "body" and r.dmg == 25.0, "through the hole: %s %s %s" % [r.kind, r.part, r.dmg])
	r = g.fire(0, E.in_front(Vector2(g.body[1].x, 1.66)))
	ok(r.through == (r.kind == "wall"), "head behind bricks is a through hit")
	g.body[1].x = 0.95 + 0.7
	r = g.fire(0, Vector2(0.95, 0.4))
	ok(r.kind == "barrel" and r.blast_dmg > 5.0, "barrel hurts: %s" % r.blast_dmg)
	g.body[1] = {"x": -1.2, "stance": E.STAND, "dir": 1}
	g.hp[1] = 100.0
	r = g.fire(0, E.in_front(Vector2(-1.2, 1.66)))
	ok(r.part == "head" and r.dmg == 50.0, "headshot %s %s" % [r.part, r.dmg])
	var h := E.new()
	h.setup(0)
	ok(h.restore(JSON.parse_string(JSON.stringify(g.state()))), "restore")
	ok(JSON.stringify(h.state()) == JSON.stringify(g.state()), "saved and loaded is the same")
	# everything must be hideable at the start
	for a in D.ARENAS.size():
		g = E.new()
		g.setup(a)
		var least := 1.0
		for i in 66:
			for st in 3:
				least = minf(least, g.seen(1, {"x": -6.5 + i * 0.2, "stance": st, "dir": 1}))
		ok(least == 0.0, "arena %d has full cover at the start: %f" % [a, least])
		ok(g.money_spots(0, rng).size() == 3, "money in arena %d" % a)
	# the quick picture of the cover agrees with the real one, and a search is quick
	g = E.new()
	g.setup(1)
	for i in 6:
		g.fire(0, Vector2(rng.randf_range(-5, 5), rng.randf_range(0.2, 2.0)))
	var off := 0.0
	var mask: PackedByteArray = g._mask(1)
	for i in 100:
		var b := {"x": rng.randf_range(-6, 6), "stance": i % 3, "dir": 1}
		off += absf(E._seen_on(mask, b) - g.seen(1, b))
	ok(off / 100.0 < 0.06, "cover picture is off by %.3f" % (off / 100.0))
	var t0 := Time.get_ticks_usec()
	for i in 10:
		g.best_hide(1, 0.5, rng)
	print("  best_hide: %.1f ms" % ((Time.get_ticks_usec() - t0) / 10000.0))
	# computer against computer, every arena and skill
	for pair in [[0.15, 0.15], [0.45, 0.45], [0.85, 0.85], [0.85, 0.15], [0.45, 0.15], [1.0, 0.66]]:
		var wins := [0, 0, 0]
		var rounds := 0
		var n := 16
		var dealt := 0.0
		var bricks := 0
		for m in n:
			g = E.new()
			g.setup(m % 4, m % 2)
			while g.winner() == -1:
				var s: int = g.turn
				var t := 1 - s
				var known := Vector2(0, 0.9)
				g.body[t].x = rng.randf_range(-3, 3)
				while not g.turn_over():
					var hide := g.best_hide(t, pair[t], rng)
					var from: float = g.body[t].x
					g.body[t] = {"x": lerpf(from, hide.x, rng.randf_range(0.6, 1.0)), "stance": hide.stance, "dir": 1 if hide.x > from else -1}
					if rng.randf() < 0.55:
						known = Vector2(g.body[t].x, 0.8)
					var p := g.best_aim(t, known, pair[s], rng)
					var sp := E.cpu_spread(pair[s])
					var res := g.fire(s, p + Vector2(rng.randfn(0, sp), rng.randfn(0, sp)))
					ok(g.hp[t] >= 0.0, "hp under zero")
					dealt += res.dmg + res.blast_dmg
				if g.winner() == -1:
					g.next_turn()
			wins[g.winner()] += 1
			rounds += mini(g.round_no, E.MAX_ROUNDS)
			bricks += g.tally[0].bricks + g.tally[1].bricks
		print("  skill %.2f v %.2f: wins %s, %.1f rounds, %.0f bricks a duel" % [pair[0], pair[1], wins, rounds / float(n), bricks / float(n)])
	_shop()
	print("Sniper Shot rules: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

## The shop's rules: the crate's chances, outfits, the new gear (nothing here touches the save file).
func _shop() -> void:
	var P = load("res://scripts/games/sniper_shot/sniper_shot_progress.gd")
	var total := 0
	for c in D.CRATE:
		total += int(c.w)
	ok(total == 100, "crate chances add up to 100: %d" % total)
	var p = P.new()
	p.mem_only = true
	p.data = P.clean({})
	var seen := {}
	for i in 1000:                  # every 0.1% of the roll, a new day each time
		var got: Dictionary = p.open_crate("2026-01-%04d" % i, (i + 0.5) / 1000.0, 0.0)
		var k := "outfit" if got.has("outfit") else str(got.get("coins", "?"))
		seen[k] = int(seen.get(k, 0)) + 1
	# six outfits to win, then the outfit slot pays CRATE_SPARE coins
	ok(int(seen.get("75", 0)) == 500 and int(seen.get("200", 0)) == 300 and int(seen.get("500", 0)) == 50 + 134 and int(seen.get("1000", 0)) == 10 and int(seen.get("outfit", 0)) == 6,
		"crate odds over 1000 rolls: %s" % [seen])
	ok(p.data.won.size() == D.OUTFITS.size(), "all outfits won once, none twice")
	ok(p.open_crate("2026-01-0999", 0.1).is_empty(), "one crate a day")
	p.data = P.clean({"earned": 5000})
	ok(not p.has_outfit("devil") and p.has_outfit(""), "outfits start locked, her own clothes are hers")
	ok(p.buy("o", "devil") and p.outfit() == "devil" and p.coins() == 5000 - 1800 and p.cost("o", "devil") == 0, "buying an outfit puts it on")
	p.choose("o", "")
	ok(p.outfit() == "" and p.look().outfit == "", "back to her own clothes")
	p.choose("o", "angel")
	ok(p.outfit() == "", "cannot wear what is not hers")
	ok(p.buy("g", "scope") and p.buy("g", "grips") and p.gear("scope") == 1 and is_equal_approx(p.gear_bonus("grips"), 0.12), "scope and grips are gear")
	var q = P.new()
	q.mem_only = true
	q.data = P.clean({"outfit": "nurse", "won": ["nurse", "nurse", "nope"], "paid": {"o:maid": 1500, "g:scope:1": 150}})
	ok(q.data.won == ["nurse"] and q.outfit() == "nurse" and q.owns_outfit("maid") and q.gear("scope") == 1, "a save with outfits reads back clean")
	var m: Dictionary = P.merge(p.data, q.data)
	ok(m.won.has("nurse") and m.paid.has("o:devil") and m.paid.has("o:maid"), "two devices' outfits join")
