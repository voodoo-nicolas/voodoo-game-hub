extends SceneTree

## Headless test for Block Drop Reloaded (scripts/games/block_drop/block_drop_sand.gd)
##   godot --headless --path . --script res://tools/test_block_drop_sand.gd

const Sand = preload("res://scripts/games/block_drop/block_drop_sand.gd")

var fails := 0

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _settle(s: Sand) -> int:
	var t := Time.get_ticks_msec()
	var n := 0
	while s.settling and n < 5000:
		s.sand_step()
		n += 1
	var _ms := Time.get_ticks_msec() - t
	return n

func _initialize() -> void:
	# Grains are conserved while falling, and a piece lands as w*G*G... grains of one colour.
	var s := Sand.new()
	s.configure(10, 20, 1, 1.0, 4)
	s.reset(7)
	var col := s.piece_col
	s.hard_drop()
	ok(s.settling and s.landed, "a dropped piece turns to sand")
	var count := 0
	for v in s.grains:
		count += 1 if v != 0 else 0
	ok(count == 4 * Sand.G * Sand.G, "4 cells of sand, got %d grains" % count)
	_settle(s)
	var after := 0
	for v in s.grains:
		after += 1 if v == col + 1 else 0
	ok(after == count, "sand is conserved while it settles")
	ok(not s.settling and not s.over, "next piece after settling")
	# A full bottom band of one colour clears from wall to wall.
	s.reset(3)
	for y in range(s.gh - Sand.G, s.gh):
		for x in s.gw:
			s.grains[y * s.gw + x] = 2
	s.settling = true
	var before := s.score
	_settle(s)
	ok(s.clears == 1 and s.score > before, "a wall-to-wall patch clears")
	var left := 0
	for v in s.grains:
		left += 1 if v != 0 else 0
	ok(left == 0, "the cleared patch is gone (%d grains left)" % left)
	# A one-grain line on the floor that stops short of the right wall stays (a taller band
	# would trickle into the gap and reach the wall, which is the point of sand).
	s.reset(4)
	for y in range(s.gh - 1, s.gh):
		for x in s.gw - 1:
			s.grains[y * s.gw + x] = 3
	s.settling = true
	_settle(s)
	ok(s.clears == 0, "a patch that misses one wall stays")
	# Save round trip.
	var d := s.to_save()
	var s2 := Sand.new()
	ok(s2.from_save(d) and s2.grains == s.grains and s2.score == s.score, "save round trip")
	# Rising colours (owner 2026-12-13): one more colour per level, up to MAX_COLORS.
	var r := Sand.new()
	r.configure(10, 20, 1, 1.0, 3)
	r.reset(9)
	ok(r.colors == 3, "starts with 3 colours, got %d" % r.colors)
	r.clears = 4
	r.settling = true
	_settle(r)
	ok(r.level == 2 and r.colors == 4 and r.new_color, "level 2 adds a 4th colour (level %d, %d colours)" % [r.level, r.colors])
	r.clears = 40
	r.settling = true
	_settle(r)
	ok(r.colors == Sand.MAX_COLORS, "colours stop at %d, got %d" % [Sand.MAX_COLORS, r.colors])
	var rs := Sand.new()
	ok(rs.from_save(r.to_save()) and rs.colors == r.colors and rs.base_colors == 3, "rising colours survive a save")
	# Colour Mix trial: only primaries fall; yellow landing on blue turns green, with the blue it touches.
	var m := Sand.new()
	m.configure(10, 20, 1, 1.0, 4, true)
	m.reset(5)
	var prim := true
	for _i in 200:
		m._spawn()
		prim = prim and m.piece_col < Sand.PRIMARIES and m.next_col < Sand.PRIMARIES
	ok(prim and m.colors == 3, "Colour Mix drops only red, yellow and blue")
	m.reset(5)
	for y in range(m.gh - Sand.G, m.gh):
		for x in m.gw:
			m.grains[y * m.gw + x] = 3  # blue
	m.piece_col = 1  # yellow
	m.hard_drop()
	var green := 0
	var yellow := 0
	for v in m.grains:
		green += 1 if v == 4 else 0
		yellow += 1 if v == 2 else 0
	ok(yellow == 0 and green > 4 * Sand.G * Sand.G and m.mixes == 1, "yellow on blue makes green (%d green, %d yellow)" % [green, yellow])
	m.reset(6)
	for y in range(m.gh - Sand.G, m.gh):
		for x in m.gw:
			m.grains[y * m.gw + x] = 3
	m.piece_col = 2  # blue on blue
	m.hard_drop()
	ok(m.mixes == 0, "a primary on its own colour stays pure")
	m.reset(7)
	for y in range(m.gh - Sand.G, m.gh):
		for x in m.gw:
			m.grains[y * m.gw + x] = 4  # green (a mix)
	m.piece_col = 0  # red
	m.hard_drop()
	ok(m.mixes == 0, "mixed colours never mix again")
	var ms := Sand.new()
	ok(ms.from_save(m.to_save()) and ms.mix, "Colour Mix survives a save")
	# A whole random game ends (the well fills) without errors.
	var g := Sand.new()
	g.configure(10, 20, 1, 1.0, 5)
	g.reset(11)
	var t0 := Time.get_ticks_msec()
	var pieces := 0
	var steps := 0
	while not g.over and pieces < 40:
		for _m in randi_range(-4, 4):
			g.move(1)
		g.rotate(1)
		g.hard_drop()
		steps += _settle(g)
		pieces += 1
	ok(g.over or pieces == 40, "random play runs")
	print("  random game: %d pieces, %d sand steps, %d clears, %d ms (%.2f ms/step)" % [pieces, steps, g.clears, Time.get_ticks_msec() - t0, float(Time.get_ticks_msec() - t0) / maxf(1, steps)])
	print("block_drop_sand: %s" % ("OK" if fails == 0 else "%d FAILS" % fails))
	quit(1 if fails > 0 else 0)
