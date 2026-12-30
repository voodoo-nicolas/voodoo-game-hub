extends SceneTree
## Ball Drop Reloaded rules, no window: every level can be cleared by a simple player, crystals can all be reached,
## and The Abyss goes on. Prints "RULES OK".
##   godot --headless --path . --script res://tools/test_tower_drop_rules.gd -- [first] [last]

const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
var fails := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("RULES FAIL: ", what)

## The turn that puts slab k of ring i in front, the short way round.
func _to(h, i: int, k: int) -> float:
	var want: float = -(float(k) + 0.5) * Helix.SEG_W - float(h.rings[i].twist) - float(h.rings[i].rot)
	return wrapf(want - h.angle, -PI, PI)

## A careful player: first the crystal of this ring, then a gap. Aims at the best slab it can still reach before the
## ball lands (else at one that is safe to stand on). Returns how far to turn now, at most speed * dt.
func steer(h, speed: float, dt: float, gems := true) -> float:
	var i: int = mini(h.next_ring, h.rings.size() - 1)
	var r: Dictionary = h.rings[i]
	var gem: bool = gems and int(r.item) == Helix.GEM
	var drop: float = maxf(0.0, h.y - Helix.BALL_R - h.ring_top(i))
	var land: float = (h.vy + sqrt(maxf(0.0, h.vy * h.vy + 2.0 * h.gravity * drop))) / h.gravity
	var best := 0.0
	var cost := 999.0
	for k in Helix.SEGS:
		var kind: int = r.segs[k]
		var away := absf(_to(h, i, k))
		var c := away
		if gem and k == int(r.seg):
			c -= 50.0
		elif kind in [Helix.GAP, Helix.WARP, Helix.DOOR]:
			c += 60.0 if gem else (1.0 if kind == Helix.DOOR else 0.0)
		elif kind in [Helix.SOLID, Helix.GOAL, Helix.CRACK, Helix.BOOST]:
			c += 20.0
		else:
			c += 70.0
		if away - Helix.SEG_W * 0.4 > land * speed:   # not in time for this landing
			c += 100.0
		if c < cost:
			cost = c
			best = _to(h, i, k)
	return clampf(best, -speed * dt, speed * dt)

func play(h, secs: float, speed: float, gems := true) -> float:
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < secs and not h.over:
		h.turn(steer(h, speed, dt, gems))
		h.step(dt)
		h.events.clear()
		t += dt
	return t

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 0 else 1
	var last := int(a[1]) if a.size() > 1 else 90
	var starred := 0
	var longest := 0.0
	for lv in range(first, last + 1):
		var h = Helix.new()
		h.reset(lv)
		ok(h.rings.size() == Helix.ring_count(lv), "rings %d" % lv)
		var gems := 0
		for r in h.rings:
			gems += 1 if int(r.item) == Helix.GEM else 0
			var plain := 0
			var way := 0
			for k in r.segs:
				plain += 1 if k in [Helix.SOLID, Helix.GOAL] else 0
				way += 1 if k in [Helix.GAP, Helix.GOAL] else 0
			ok(plain >= 3 and way >= 1, "level %d: a ring without footing or way down" % lv)
		ok(gems == Helix.GEMS, "level %d has %d crystals" % [lv, gems])
		h.hearts = 99
		var t := play(h, 240.0, 5.0)
		ok(h.won, "level %d not cleared (ring %d of %d)" % [lv, h.next_ring, h.rings.size()])
		longest = maxf(longest, t)
		starred += 1 if h.gems == Helix.GEMS else 0
		if lv % 10 == 1:
			print("RULES level %d world %d: %.0f s, %d rings, %d hearts lost, %d of 5 crystals" % [lv, h.world, t, h.rings.size(), h.traps_hit, h.gems])
	ok(starred >= (last - first + 1) * 0.6, "all crystals in only %d levels" % starred)
	print("RULES all crystals in %d of %d levels, longest %.0f s" % [starred, last - first + 1, longest])
	var deep: Array = []
	for s in 6:
		var h = Helix.new()
		h.reset_endless(100 + s)
		h.hearts = 3
		play(h, 600.0, 5.0, false)
		deep.append(h.passed)
	print("RULES Abyss depths ", deep)
	ok(deep.min() > 10, "Abyss ends too soon")
	print("RULES OK" if fails == 0 else "RULES %d FAILED" % fails)
	quit(1 if fails else 0)
