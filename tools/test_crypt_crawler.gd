extends SceneTree

## Crypt Crawler engine: many seeded runs over floors 1-12 with random input, checking that
## monsters stay inside the map (and out of walls, except drifting specters), every new kind
## turns up on its floor, monks summon, gargoyles wake, and health / score stay sane.
##   godot --headless --path . --script res://tools/test_crypt_crawler.gd

const CcEngine = preload("res://scripts/games/crypt_crawler/crypt_crawler_engine.gd")

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails < 30:
			print("FAIL: ", what)

func _init() -> void:
	var seen_kind := {}
	var events := {}
	for seed_ in 10:
		var e = CcEngine.new()
		e.reset(seed_ % 3, seed_)
		for lvl in range(1, 13):
			e.level = lvl
			e.hp = CcEngine.MAX_HP
			e.new_level()
			ok(not e.is_wall(int(e.pos.x), int(e.pos.y)), "start in a wall (seed %d floor %d)" % [seed_, lvl])
			ok(not e.is_wall(e.exit_cell.x, e.exit_cell.y), "exit in a wall")
			for m in e.monsters:
				seen_kind[m.kind] = maxi(int(seen_kind.get(m.kind, 99)), 0)
				if not seen_kind.has(m.kind + "_first") or int(seen_kind[m.kind + "_first"]) > lvl:
					seen_kind[m.kind + "_first"] = lvl
				ok(CcEngine.MONSTERS.has(m.kind), "unknown kind " + m.kind)
			for row in CcEngine.SPAWN:
				for m in e.monsters:
					if m.kind == row[0]:
						ok(lvl >= int(row[1]), "%s on floor %d before its floor %d" % [m.kind, lvl, row[1]])
			for d in e.decor:
				ok(not e.is_wall(int(d.pos.x), int(d.pos.y)), "decor in a wall")
			# Play a while: wander, turn, fire; never die (to keep walking the floor).
			for f in 240:
				var ev: Array = e.step(1.0 / 30.0, sin(f * 0.05), cos(f * 0.031) * 0.5, 0.02 * sin(f * 0.013), f % 3 == 0)
				for x in ev:
					events[x] = int(events.get(x, 0)) + 1
				if e.state != "play":
					break
				e.hp = maxi(e.hp, 40)
				for m in e.monsters:
					var p: Vector2 = m.pos
					ok(p.x > 0.0 and p.y > 0.0 and p.x < e.size and p.y < e.size, "%s left the map" % m.kind)
					if not CcEngine.AI.get(m.kind, {}).get("ghost", false):
						ok(not e.is_wall(int(p.x), int(p.y)), "%s inside a wall at %s (floor %d)" % [m.kind, p, lvl])
					ok(m.hp > 0, "dead monster kept")
				ok(e.monsters.size() <= CcEngine.MAX_MONSTERS + 2 * 6, "too many monsters: %d" % e.monsters.size())
				ok(e.hp >= 0 and e.hp <= CcEngine.MAX_HP, "hp out of range")
	# Every kind shows up somewhere, and on its first floor or later.
	for row in CcEngine.SPAWN:
		ok(seen_kind.has(row[0]), "never spawned: " + str(row[0]))
	for x in ["fire", "kill", "hurt", "summon", "wake"]:
		ok(int(events.get(x, 0)) > 0, "event never happened: " + x)
	# A gargoyle sleeps until you are close, then wakes.
	var g = CcEngine.new()
	g.reset(1, 7)
	g.level = 5
	g.new_level()
	g.monsters = []
	g._add_monster("gargoyle", g.pos + Vector2(3.0, 0.0))
	g.step(0.1, 0.0, 0.0, 0.0, false)
	ok(not g.monsters[0].awake, "gargoyle woke from afar")
	g.monsters[0].pos = g.pos + Vector2(1.5, 0.0)
	if g.is_wall(int(g.monsters[0].pos.x), int(g.monsters[0].pos.y)):
		g.monsters[0].pos = g.pos + Vector2(0.0, 1.5)
	var ev2: Array = g.step(0.1, 0.0, 0.0, 0.0, false)
	ok(g.monsters[0].awake and "wake" in ev2, "gargoyle did not wake up close")
	_story(events)
	print("crypt_crawler: %d checks, %d failed; events %s" % [checks, fails, events])
	quit(1 if fails > 0 else 0)

## Story (2026-12-12): every floor builds, keys and bosses seal the exit, weapons turn up where
## the table says, shrines are checkpoints, lives count down, and a bot with the crossbow can
## beat each boss; the last exit is victory.
func _story(events: Dictionary) -> void:
	for seed_ in 6:
		var e = CcEngine.new()
		e.reset(seed_ % 3, 100 + seed_, "story", 0)
		ok(e.level == 1 and e.lives == CcEngine.STORY_LIVES, "story starts on floor 1 with 3 lives")
		for i in CcEngine.STORY.size():
			var sf: Dictionary = CcEngine.STORY[i]
			e.level = i + 1
			e.new_level()
			ok(e.size == int(sf.size), "story floor %d size" % (i + 1))
			ok(not e.is_wall(int(e.pos.x), int(e.pos.y)) and not e.is_wall(e.exit_cell.x, e.exit_cell.y), "story floor %d start/exit" % (i + 1))
			var kinds := {}
			for it in e.items:
				kinds[it.kind] = int(kinds.get(it.kind, 0)) + 1
				ok(not e.is_wall(int(it.pos.x), int(it.pos.y)), "item in a wall")
				ok(Vector2i(int(it.pos.x), int(it.pos.y)) != e.exit_cell, "item on the exit")
			ok(kinds.get("shrine", 0) == 1, "floor %d has one shrine" % (i + 1))
			ok(kinds.has("key") == bool(sf.get("key", false)), "floor %d key" % (i + 1))
			if sf.has("weapon"):
				var found := false
				for it in e.items:
					if it.kind == "weapon" and it.w == sf.weapon:
						found = true
				ok(found, "floor %d has its %s" % [i + 1, sf.weapon])
			if sf.has("boss"):
				ok(e.boss != null and e.boss.kind == sf.boss and e.sealed == "boss", "floor %d boss %s" % [i + 1, sf.boss])
			elif sf.get("key", false):
				ok(e.sealed == "key", "floor %d sealed by its key" % (i + 1))
			else:
				ok(e.sealed == "", "floor %d open" % (i + 1))
			for m in e.monsters:
				ok(m.kind == str(sf.get("boss", "")) or sf.kinds.has(m.kind) or m.kind == "rat", "floor %d: unexpected %s" % [i + 1, m.kind])
			ok(e.traps.size() == int(sf.get("traps", 0)), "floor %d traps" % (i + 1))
			# A sealed exit does not end the floor.
			if e.sealed != "":
				e.monsters = [] if e.boss == null else [e.boss]
				e.pos = Vector2(e.exit_cell) + Vector2(0.5, 0.5)
				var ev: Array = e.step(0.02, 0, 0, 0, false)
				ok(e.state == "play" and "sealed" in ev, "floor %d sealed exit let you through" % (i + 1))
				e.pos = e.check_pos
	# Chapter start: the weapons found before it.
	var c = CcEngine.new()
	c.reset(1, 5, "story", 2)
	ok(c.level == 7 and c.owned.has("staff") and c.owned.has("crossbow") and not c.owned.has("tome"), "chapter 3 starts on floor 7 with staff + crossbow")
	ok(c.theme_index() == 2, "chapter 3 uses the third stone")
	# Weapons: pick up, fire, charges run down, back to the wand.
	c.items = [{"pos": c.pos, "kind": "weapon", "w": "tome"}]
	var ev2: Array = c.step(0.01, 0, 0, 0, false)
	ok("weapon" in ev2 and c.weapon == "tome" and c.ammo() == 80, "tome picked up")
	c.owned.tome = 2
	c.monsters = []
	for k in 3:
		c.fire_cool = 0.0
		ev2 = c.step(0.01, 0, 0, 0, true)
	ok(c.weapon == "wand" and int(c.owned.tome) == 0, "tome ran out, wand in hand")
	ok(c.switch_weapon() != "tome", "an empty weapon is skipped")
	# The crossbow goes through a line of monsters; a knight's shield never stops it.
	c.weapon = "crossbow"
	c.owned.crossbow = 5
	var dirv: Vector2 = c.dir()
	for a in 16:
		var ang := a * TAU / 16.0
		if c.cast(c.pos, Vector2(cos(ang), sin(ang)), 20.0).dist > 3.5:
			c.angle = ang
			break
	dirv = c.dir()
	c.monsters = []
	for k in 3:
		c._add_monster("knight", c.pos + dirv * (1.0 + k))
		c.monsters[k].awake = true
	c.fire_cool = 0.0
	c.step(0.001, 0, 0, 0, true)
	var hit := 0
	for m in c.monsters:
		if m.hp < CcEngine.MONSTERS.knight.hp:
			hit += 1
	ok(hit == 3, "crossbow went through %d of 3 knights" % hit)
	# Shrine = checkpoint; death with lives left comes back there; out of lives = over.
	var s = CcEngine.new()
	s.reset(1, 9, "story", 0)
	var shrine = null
	for it in s.items:
		if it.kind == "shrine":
			shrine = it
	ok(shrine != null, "shrine on floor 1")
	if shrine:
		s.monsters = []
		s.pos = shrine.pos
		var ev3: Array = s.step(0.01, 0, 0, 0, false)
		ok("checkpoint" in ev3 and s.check_pos == shrine.pos, "shrine lit")
		s.pos = Vector2(1.5, 1.5)
		s.hp = 0
		s.step(0.01, 0, 0, 0, false)
		ok(s.state == "dead", "dead")
		s.next()
		ok(s.state == "play" and s.lives == 2 and s.pos == shrine.pos and s.hp == CcEngine.MAX_HP, "back at the shrine with 2 lives")
		s.hp = 0
		s.step(0.01, 0, 0, 0, false)
		s.next()
		s.hp = 0
		s.step(0.01, 0, 0, 0, false)
		s.next()
		ok(s.state == "over" and s.lives == 0, "three falls end the chapter")
	# Each boss can be beaten by a bot that keeps its distance and fires the crossbow, and the
	# exit opens; the abbot's floor exit ends the story.
	for bi in CcEngine.STORY.size():
		var sf: Dictionary = CcEngine.STORY[bi]
		if not sf.has("boss"):
			continue
		var b = CcEngine.new()
		b.reset(1, 40 + bi, "story", int(sf.ch))
		b.level = bi + 1
		b.new_level()
		b.monsters = [b.boss]
		b.boss.awake = true
		b.owned["crossbow"] = 999
		b.weapon = "crossbow"
		# Start in the hall, in sight of the boss, about three cells off.
		var best_d := INF
		for y in range(b.exit_cell.y - 3, b.exit_cell.y + 4):
			for x in range(b.exit_cell.x - 3, b.exit_cell.x + 4):
				var p := Vector2(x + 0.5, y + 0.5)
				if b.is_wall(x, y) or not b.line_of_sight(p, b.boss.pos):
					continue
				var dd := absf(p.distance_to(b.boss.pos) - 3.0)
				if dd < best_d:
					best_d = dd
					b.pos = p
		var won := false
		for f in 3000:
			b.hp = CcEngine.MAX_HP
			if b.boss == null:
				won = true
				break
			# Stand three cells off the boss in open space, aim at it.
			var to: Vector2 = b.boss.pos - b.pos
			b.angle = to.angle()
			var mv := 0.0
			if to.length() > 4.0:
				mv = 1.0
			elif to.length() < 2.5:
				mv = -1.0
			var ev4: Array = b.step(1.0 / 30.0, mv, 0.0, 0.0, true)
			for x in ev4:
				events[x] = int(events.get(x, 0)) + 1
			b.monsters = b.monsters.filter(func(m): return b.is_boss(m))   # summons aside
		ok(won and b.sealed == "", "boss %s beaten, exit open (hp left %s)" % [sf.boss, b.boss.hp if b.boss else 0])
		if won:
			b.pos = Vector2(b.exit_cell) + Vector2(0.5, 0.5)
			b.step(0.01, 0, 0, 0, false)
			ok(b.state == "won", "exit after %s" % sf.boss)
			b.next()
			if bi == CcEngine.STORY.size() - 1:
				ok(b.state == "victory", "last exit = victory")
			else:
				ok(b.state == "play" and b.chapter_start() and b.lives == CcEngine.STORY_LIVES, "next chapter starts with 3 lives")
	# Endless: a boss every BOSS_EVERY floors.
	var en = CcEngine.new()
	en.reset(1, 3)
	en.level = CcEngine.BOSS_EVERY
	en.new_level()
	ok(en.boss != null and en.sealed == "boss", "endless boss floor")
	# Spike traps hurt while up, once per rise.
	var t = CcEngine.new()
	t.reset(1, 4)
	t.monsters = []
	t.traps = [{"cell": Vector2i(int(t.pos.x), int(t.pos.y)), "phase": 0.0, "hit": -9.0}]
	t.clock = 0.0
	var tev: Array = t.step(0.01, 0, 0, 0, false)
	ok("trap" in tev and t.hp < CcEngine.MAX_HP, "trap hurts while up")
	var hp_after: int = t.hp
	t.step(0.1, 0, 0, 0, false)
	ok(t.hp == hp_after, "trap hurts once per rise")
	ok(int(events.get("boss_down", 0)) >= 4, "boss_down events")
