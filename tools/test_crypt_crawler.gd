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
	# (until the second pass of 2027-01-01 the five events below were looked for here; with urns in
	#  the way the wandering alone no longer wakes a gargoyle every time, so they are looked for at
	#  the end, after the story and quest runs. The gargoyle's waking is checked on its own below.)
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
	_quests(events)
	_gear(events)
	for x in ["fire", "kill", "hurt", "summon", "wake"]:
		ok(int(events.get(x, 0)) > 0, "event never happened: " + x)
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
			if sf.has("boss"):
				# 2027-01-01: the boss hall never reaches the start (it once could, see new_level).
				ok(maxi(absi(e.exit_cell.x - 1), absi(e.exit_cell.y - 1)) >= e.size / 2, "floor %d: the boss hall is away from the start" % (i + 1))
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
				ok(m.kind == str(sf.get("boss", "")) or sf.kinds.has(m.kind) or m.kind == "rat" or m.kind == "urn", "floor %d: unexpected %s" % [i + 1, m.kind])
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
	t.quest = {}   # no side quest here: one finished in this step would heal the trap's hit
	t.traps = [{"cell": Vector2i(int(t.pos.x), int(t.pos.y)), "phase": 0.0, "hit": -9.0}]
	t.clock = 0.0
	var tev: Array = t.step(0.01, 0, 0, 0, false)
	ok("trap" in tev and t.hp < CcEngine.MAX_HP, "trap hurts while up")
	var hp_after: int = t.hp
	t.step(0.1, 0, 0, 0, false)
	ok(t.hp == hp_after, "trap hurts once per rise")
	ok(int(events.get("boss_down", 0)) >= 4, "boss_down events")

## Side quests, the chest and the torchlight (2027-01-01): every floor has one chest, one quest of a
## known kind and torches that light their own cell; each kind of quest can be done (and pays once),
## the sand-glass can be lost, a lit candle adds light, and every story floor gets the quest its
## table names.
func _quests(events: Dictionary) -> void:
	var drawn := {}
	for seed_ in 14:
		var e = CcEngine.new()
		e.reset(seed_ % 3, 300 + seed_)
		for lvl in range(1, 11):
			e.level = lvl
			e.hp = CcEngine.MAX_HP
			e.new_level()
			var chest = null
			var chests := 0
			for it in e.items:
				if it.kind in ["chest", "candle", "cage"]:
					ok(not e.is_wall(int(it.pos.x), int(it.pos.y)), "%s in a wall" % it.kind)
					ok(Vector2i(int(it.pos.x), int(it.pos.y)) != e.exit_cell, "%s on the exit" % it.kind)
				if it.kind == "chest":
					chests += 1
					chest = it
			ok(chests == 1, "floor %d has one chest (seed %d): %d" % [lvl, seed_, chests])
			ok(not e.quest.is_empty() and CcEngine.QUESTS.has(e.quest.get("kind", "")), "floor %d has a quest" % lvl)
			if e.quest.is_empty():
				continue
			drawn[e.quest.kind] = true
			ok(int(e.quest.need) > 0 and int(e.quest.have) == 0 and not e.quest.done, "quest starts open")
			# Torches stand in open cells against a wall and light where they are; walls stay dark.
			ok(e.torches.size() >= 4, "floor %d has torches: %d" % [lvl, e.torches.size()])
			for tc in e.torches:
				ok(not e.is_wall(int(tc.pos.x), int(tc.pos.y)), "torch in a wall")
				ok(e.light_at(Vector2(tc.cell) + Vector2(0.5, 0.5)) > 0.5, "a torch lights its own cell")
			ok(e.light.size() == e.size * e.size, "light covers the floor")
			var lmax := 0.0
			for i in e.light.size():
				lmax = maxf(lmax, e.light[i])
				if e.grid[i] == 1:
					ok(e.light[i] == 0.0, "a wall cell is lit")
			ok(lmax > 0.5 and lmax <= 1.0, "light between 0 and 1: %f" % lmax)
			# The chest: opened once, worth CHEST_SCORE, and it stays.
			var before: int = e.score
			e.gear = {}   # room in the pouch: an item that does not fit turns into points
			e.pos = chest.pos
			var ev: Array = e.step(0.001, 0, 0, 0, false)
			ok("chest" in ev and chest.open and e.score == before + CcEngine.CHEST_SCORE, "chest opened for %d" % CcEngine.CHEST_SCORE)
			for x in ev:
				events[x] = int(events.get(x, 0)) + 1
			ev = e.step(0.001, 0, 0, 0, false)
			ok(not ("chest" in ev) and e.score == before + CcEngine.CHEST_SCORE and e.items.has(chest), "an open chest gives nothing more")
			_do_quest(e, events)
	for k in CcEngine.QUESTS:
		ok(drawn.has(k), "quest never drawn in endless: " + str(k))
	# Purge: the last monster to fall finishes it.
	var pg = CcEngine.new()
	pg.reset(1, 2)
	pg.monsters = []
	pg._add_monster("skull", pg.pos + Vector2(3.0, 0.0))
	pg._add_monster("skull", pg.pos + Vector2(0.0, 3.0))
	pg.quest = {"kind": "purge", "need": 2, "have": 0, "done": false, "failed": false}
	var pev: Array = []
	pg._hit(pg.monsters[0], 99, pev)
	pev = pg.step(0.001, 0, 0, 0, false)
	ok(int(pg.quest.have) == 1 and not pg.quest.done and "quest_step" in pev, "purge counts the fallen")
	pg._hit(pg.monsters[0], 99, pev)
	pev = pg.step(0.001, 0, 0, 0, false)
	ok(pg.quest.done and "quest_done" in pev, "purge done when none is left")
	# The sand-glass: out in time = done; too late = lost, and the exit still lets you through.
	for late in [false, true]:
		var sw = CcEngine.new()
		sw.reset(1, 11)
		sw.monsters = []
		sw.quest = {"kind": "swift", "need": 1, "have": 0, "done": false, "failed": false, "time": 30.0}
		ok(sw.quest_time_left() == 30.0, "sand-glass starts full")
		var sev: Array = []
		if late:
			sw.clock = 31.0
			sev = sw.step(0.001, 0, 0, 0, false)
			ok(sw.quest.failed and "quest_fail" in sev and sw.quest_time_left() == 0.0, "the sand ran out")
		var sc: int = sw.score
		sw.pos = Vector2(sw.exit_cell) + Vector2(0.5, 0.5)
		sev = sw.step(0.001, 0, 0, 0, false)
		ok(sw.state == "won", "the exit lets you through (late: %s)" % late)
		ok(sw.quest.done == (not late) and ("quest_done" in sev) == (not late), "swift done only in time (late: %s)" % late)
		var pay: int = 500 + sw.level * 100 + (0 if late else CcEngine.QUEST_SCORE + sw.level * CcEngine.QUEST_SCORE_FLOOR)
		ok(sw.score == sc + pay, "swift pays %d, got %d" % [pay, sw.score - sc])
	# Story: every floor gets the quest its table names.
	var st = CcEngine.new()
	st.reset(1, 21, "story", 0)
	for i in CcEngine.STORY.size():
		st.level = i + 1
		st.new_level()
		ok(st.quest.get("kind", "") == str(CcEngine.STORY[i].quest), "story floor %d quest %s, got %s" % [i + 1, CcEngine.STORY[i].quest, st.quest.get("kind", "")])
		_do_quest(st, events)
	for x in ["chest", "candle", "freed", "quest_step", "quest_done", "smash", "offering", "bowl_wants"]:
		ok(int(events.get(x, 0)) > 0, "event never happened: " + x)
	# Second pass. The lost soul: found, it follows; the exit finishes the quest only with it.
	for with_soul in [false, true]:
		var gd = CcEngine.new()
		gd.reset(1, 12)
		gd.monsters = []
		gd.quest = {"kind": "guide", "need": 2, "with": false, "have": 0, "done": false, "failed": false}
		var gev: Array = []
		if with_soul:
			gd.items.append({"pos": gd.pos, "kind": "lost"})
			gev = gd.step(0.001, 0, 0, 0, false)
			ok("lost_found" in gev and "quest_step" in gev and gd.quest["with"] and int(gd.quest.have) == 1, "the lost soul follows")
		gd.pos = Vector2(gd.exit_cell) + Vector2(0.5, 0.5)
		gev = gd.step(0.001, 0, 0, 0, false)
		ok(gd.state == "won" and gd.quest.done == with_soul and ("quest_done" in gev) == with_soul, "guide done only with the soul (%s)" % with_soul)
	# Careful: so many blows are forgiven, one more loses it; the exit pays only if it held.
	for blows in [2, 3]:
		var cf = CcEngine.new()
		cf.reset(1, 13)
		cf.monsters = []
		cf.quest = {"kind": "careful", "need": 1, "hits": 0, "max": 2, "have": 0, "done": false, "failed": false}
		var cev: Array = []
		for k in blows:
			cf._hurt(1, cev)
		ok(cf.quest.failed == (blows > 2) and ("quest_fail" in cev) == (blows > 2), "careful after %d blows" % blows)
		cf.pos = Vector2(cf.exit_cell) + Vector2(0.5, 0.5)
		cev = cf.step(0.001, 0, 0, 0, false)
		ok(cf.state == "won" and cf.quest.done == (blows <= 2), "careful paid only when it held (%d blows)" % blows)
	# A careful quest forgives more on Easy than on Hard.
	for df in 3:
		var cd = CcEngine.new()
		cd.reset(df, 14)
		cd._make_quest({"quest": "careful", "ch": 0}, [], [], "")
		ok(cd.quest.kind == "careful" and int(cd.quest.max) == 5 - df, "careful forgives %d on difficulty %d" % [5 - df, df])

## Does the floor's quest the short way (walks the engine onto each thing, or strikes the monsters
## down) and checks it is done and paid exactly once.
func _do_quest(e, events: Dictionary) -> void:
	var q: Dictionary = e.quest
	if q.is_empty() or q.kind in ["swift", "purge", "guide", "careful"]:
		return   # checked on their own above
	e.gear = {}   # room in the pouch, as above
	var mats_before := 0
	for k in e.mats:
		mats_before += int(e.mats[k])
	var steps: int = int(q.need) - 1
	var kind: String = q.kind
	e.hp = 50
	var before: int = e.score
	var rev: int = e.light_rev
	var got: Array = []
	var gained := 0   # points the steps bring besides the quest (gems, kills)
	match kind:
		"candles", "rescue", "gems":
			e.monsters = [] if e.boss == null else [e.boss]
			var want: String = {"candles": "candle", "rescue": "cage", "gems": "gem"}[kind]
			var spots: Array = []
			for it in e.items:
				if it.kind == want:
					spots.append(it.pos)
			ok(spots.size() == int(q.need), "%s: %d to find, %d there" % [kind, q.need, spots.size()])
			for p in spots:
				e.pos = p
				got.append_array(e.step(0.001, 0, 0, 0, false))
			if kind == "gems":
				gained = 50 * spots.size()
			if kind == "candles":
				ok(e.light_rev > rev and e.light_at(spots[0]) > 0.5, "a lit candle gives light")
		"hunt":
			ok(CcEngine.MONSTERS.has(q.target) and not CcEngine.MONSTERS[q.target].get("boss", false) and q.target != "spore", "hunt target %s" % q.target)
			e.weapon = "crossbow"   # a knight's shield never stops it
			for n in int(q.need):
				for m in e.monsters:
					if m.kind == q.target:
						gained += int(CcEngine.MONSTERS[m.kind].score)
						e._hit(m, 999, got)
						break
			e.weapon = "wand"
		"urns":
			var urns: Array = []
			for m in e.monsters:
				if m.kind == "urn":
					urns.append(m)
			ok(urns.size() == int(q.need), "urns: %d to smash, %d there" % [q.need, urns.size()])
			var k0: int = e.kills
			for m in urns:
				gained += int(CcEngine.MONSTERS.urn.score)
				e._hit(m, 1, got)
			ok(e.kills == k0 and got.count("smash") == urns.size(), "a smashed urn is no kill")
		"bounty":
			var champs: Array = []
			for m in e.monsters:
				if m.get("elite", false):
					champs.append(m)
			ok(champs.size() == 1 and champs[0].kind == q.target, "one champion on a bounty floor: %d" % champs.size())
			if champs.size() == 1:
				var cm: Dictionary = champs[0]
				ok(cm.hp == int(ceilf(CcEngine.MONSTERS[cm.kind].hp * CcEngine.ELITE_HP)) and not e.is_boss(cm) and not e.is_prop(cm), "the champion is %s times as tough" % CcEngine.ELITE_HP)
				gained += int(CcEngine.MONSTERS[cm.kind].score) * CcEngine.ELITE_SCORE
				var pouch := 0
				for g in e.gear:
					pouch += int(e.gear[g])
				e.weapon = "crossbow"
				e._hit(cm, 999, got)
				e.weapon = "wand"
				var pouch2 := 0
				for g in e.gear:
					pouch2 += int(e.gear[g])
				ok(pouch2 == pouch + 1, "the champion leaves an item")
		"offering":
			steps = 0
			e.monsters = [] if e.boss == null else [e.boss]
			var bowl = null
			for it in e.items:
				if it.kind == "bowl":
					bowl = it
			ok(bowl != null and CcEngine.MATS.has(q.mat), "an offering floor has its bowl")
			if bowl != null:
				e.mats[q.mat] = int(q.need) - 1
				e.pos = bowl.pos
				var bev: Array = e.step(0.001, 0, 0, 0, false)
				ok("bowl_wants" in bev and not q.done, "the bowl says what it wants")
				got.append_array(bev)
				bev = e.step(0.001, 0, 0, 0, false)
				ok(not ("bowl_wants" in bev), "the bowl says it once a visit")
				e.pos = Vector2(1.5, 1.5)
				e.step(0.001, 0, 0, 0, false)
				e.mats[q.mat] = int(q.need)
				mats_before = -int(q.need)
				for k in e.mats:
					mats_before += int(e.mats[k])
				e.pos = bowl.pos
				got.append_array(e.step(0.001, 0, 0, 0, false))
				ok(bowl.done, "the bowl took the offering")
	for x in got:
		events[x] = int(events.get(x, 0)) + 1
	ok(q.done and int(q.have) == int(q.need) and got.count("quest_done") == 1, "%s quest done once (have %d of %d)" % [kind, q.have, q.need])
	ok(got.count("quest_step") == steps, "%s: a step for each but the last" % kind)
	var mats_after := 0
	for k in e.mats:
		mats_after += int(e.mats[k])
	if kind != "gems":   # every gem is a material too
		ok(mats_after == mats_before + CcEngine.QUEST_MATS, "%s pays %d materials (%d)" % [kind, CcEngine.QUEST_MATS, mats_after - mats_before])
	var pay: int = CcEngine.QUEST_SCORE + e.level * CcEngine.QUEST_SCORE_FLOOR
	ok(e.score == before + gained + pay, "%s pays %d, got %d" % [kind, pay, e.score - before - gained])
	ok(e.hp == 50 + CcEngine.QUEST_HEAL, "%s gives %d health back (hp %d)" % [kind, CcEngine.QUEST_HEAL, e.hp])

## Second pass of 2027-01-01: materials, armor, the Forge, usable items, charms, the three new weapons.
func _gear(events: Dictionary) -> void:
	# An open hall to try things in: nothing in the way.
	var e = CcEngine.new()
	e.reset(1, 55)
	for y in range(1, e.size - 1):
		for x in range(1, e.size - 1):
			e._open(x, y)
	e.monsters = []
	e.items = []
	e.traps = []
	e.quest = {}
	e.pos = Vector2(3.5, 7.5)
	e.angle = 0.0
	var ev: Array = []
	# Materials: a skeleton leaves a bone most of the time, an urn always holds something, a boss leaves four.
	var left := 0
	for i in 200:
		e.items = []
		e._add_monster("skeleton", e.pos + Vector2(2.0, 0.0))
		e._hit(e.monsters[0], 99, ev)
		left += e.items.size()
	ok(left > 100 and left < 180, "skeletons leave a bone about 7 times in 10: %d of 200" % left)
	e.items = []
	var k0: int = e.kills
	e._add_monster("urn", e.pos + Vector2(2.0, 0.0))
	ok(e.is_prop(e.monsters[0]), "an urn is a prop")
	var before: Vector2 = e.monsters[0].pos
	e.step(0.5, 0, 0, 0, false)
	ok(e.monsters[0].pos == before and e.hp == CcEngine.MAX_HP, "an urn stands still and hurts nobody")
	ev = []
	e._hit(e.monsters[0], 1, ev)
	ok("smash" in ev and not ("kill" in ev) and e.kills == k0 and e.items.size() == 1 and e.items[0].kind == "mat", "a smashed urn leaves a material and is no kill")
	e.items = []
	e._add_monster("warden", e.pos + Vector2(2.0, 0.0))
	e._hit(e.monsters[0], 999, ev)
	ok(e.items.size() == 1 and int(e.items[0].n) == CcEngine.BOSS_DROP and e.items[0].m == "bone", "a guardian leaves %d of its material" % CcEngine.BOSS_DROP)
	var bone0: int = e.mats.bone
	e.pos = e.items[0].pos
	ev = e.step(0.001, 0, 0, 0, false)
	ok("mat" in ev and e.mats.bone == bone0 + CcEngine.BOSS_DROP and e.items.is_empty(), "walking over a material picks it up")
	ok(not e.gains.is_empty() and e.gains[e.gains.size() - 1][0] == "bone", "the game is told what was gained")
	e.pos = Vector2(3.5, 7.5)
	var gem0: int = e.mats.gem
	e.items = [{"pos": e.pos, "kind": "gem"}]
	e.step(0.001, 0, 0, 0, false)
	ok(e.mats.gem == gem0 + 1, "a soul gem is a material too")
	# Armor: the first plate found is a coat; it soaks up its share until it is gone.
	e.items = [{"pos": e.pos, "kind": "shard"}]
	ev = e.step(0.001, 0, 0, 0, false)
	ok("shard" in ev and e.armor_kind == "coat" and e.armor == CcEngine.SHARD_ARMOR, "a plate found makes a coat")
	e.hp = 100
	ev = []
	e._hurt(30, ev)
	ok(e.armor == 10 and e.hp == 80 and "armor_hit" in ev and not ("armor_broke" in ev), "the coat takes a third of a blow (armor %d, hp %d)" % [e.armor, e.hp])
	ev = []
	e._hurt(60, ev)
	ok(e.armor == 0 and e.hp == 30 and "armor_broke" in ev, "armor gives out (armor %d, hp %d)" % [e.armor, e.hp])
	e._hurt(10, ev)
	ok(e.hp == 20, "no armor left: the whole blow lands")
	e.hp = 100
	# The Forge: every recipe can be made with exactly its cost, and not with one less.
	for r in CcEngine.RECIPES:
		var f = CcEngine.new()
		f.reset(1, 60)
		f.hp = 50
		if r.id == "mend":
			f.armor_kind = "plate"
			f.armor = 10
		if r.id == "charges":
			f.owned["tome"] = 5
		ok(CcEngine.FORGE_TABS.has(r.tab), "recipe %s has a page" % r.id)
		for mat in r.cost:
			ok(CcEngine.MATS.has(mat) and int(r.cost[mat]) > 0, "recipe %s costs a known material" % r.id)
			f.mats[mat] = int(r.cost[mat])
		var first: String = r.cost.keys()[0]
		f.mats[first] = int(f.mats[first]) - 1
		ok(f.craft_state(r.id) == "cost" and not f.craft(r.id), "%s: one short is not enough" % r.id)
		f.mats[first] = int(f.mats[first]) + 1
		ok(f.craft_state(r.id) == "ok", "%s can be made: %s" % [r.id, f.craft_state(r.id)])
		ok(f.craft(r.id), "%s made" % r.id)
		var spent := true
		for mat in r.cost:
			if int(f.mats[mat]) != 0:
				spent = false
		ok(spent, "%s took its materials" % r.id)
		if CcEngine.ARMORS.has(r.id):
			ok(f.armor_kind == r.id and f.armor == int(CcEngine.ARMORS[r.id].max) and f.craft_state(r.id) == "have", "%s worn, whole" % r.id)
		elif r.id == "mend":
			ok(f.armor == 10 + CcEngine.MEND_ARMOR, "mended")
		elif r.id == "charges":
			ok(int(f.owned.tome) > 5, "charges made")
		elif CcEngine.WEAPONS.has(r.id):
			ok(f.owned.has(r.id) and f.weapon == r.id, "%s in hand" % r.id)
		elif CcEngine.GEAR.has(r.id):
			ok(int(f.gear[r.id]) == 1, "%s in the pouch" % r.id)
		elif CcEngine.CHARMS.has(r.id):
			ok(f.charms.has(r.id) and f.craft_state(r.id) == "have", "%s kept" % r.id)
	# Why the Forge says no.
	var n = CcEngine.new()
	n.reset(1, 61)
	for mat in CcEngine.MATS:
		n.mats[mat] = 99
	ok(n.craft_state("mend") == "none" and n.craft_state("charges") == "none", "nothing to mend or charge yet")
	n.craft("plate")
	ok(n.craft_state("bonemail") == "have" and n.craft_state("mend") == "full" and n.craft_state("shroud") == "ok", "a better armor is not swapped for a worse one")
	n.craft("maul")
	ok(n.craft_state("maul") == "have" and n.owned.maul == -1, "one maul is enough, and it never runs out")
	n.craft("scepter")
	ok(n.craft_state("scepter") == "ok" and n.craft_state("charges") == "ok", "a second scepter is more charges")
	for i in CcEngine.GEAR_MAX:
		ok(n.craft("bomb"), "grave fire %d" % (i + 1))
	ok(n.craft_state("bomb") == "full" and not n.craft("bomb"), "the pouch holds %d of a kind" % CcEngine.GEAR_MAX)
	ok(n.craft_state("nonsense") == "none" and not n.craft("nonsense"), "no such recipe")
	# Charms: more health, faster feet, a stronger wand.
	n.hp = 100
	n.craft("vial")
	ok(n.max_hp() == CcEngine.MAX_HP + CcEngine.VIAL_HP and n.hp == 125, "the heart vial gives %d more health" % CcEngine.VIAL_HP)
	var w1 = CcEngine.new()
	var w2 = CcEngine.new()
	for w in [w1, w2]:
		w.reset(1, 62)
		for y in range(1, w.size - 1):
			for x in range(1, w.size - 1):
				w._open(x, y)
		w.monsters = []
		w.items = []
		w.traps = []
		w.quest = {}
		w.pos = Vector2(3.5, 7.5)
		w.angle = 0.0
	w2.charms = ["boots", "sigil"]
	w1.step(0.5, 1.0, 0, 0, false)
	w2.step(0.5, 1.0, 0, 0, false)
	ok(absf((w2.pos.x - 3.5) / (w1.pos.x - 3.5) - CcEngine.BOOTS_SPEED) < 0.01, "the boots make you faster")
	for w in [w1, w2]:
		w.pos = Vector2(3.5, 7.5)
		w._add_monster("skull", w.pos + Vector2(2.0, 0.0))
		w.fire_cool = 0.0
		w.step(0.001, 0, 0, 0, true)
	ok(w1.monsters.size() == 1 and w1.monsters[0].hp == 1 and w2.monsters.is_empty(), "the sigil makes the wand hit for two")
	# The maul: only what stands right before you. The scepter slows. The cannon bursts.
	e.monsters = []
	e.items = []
	e.owned["maul"] = -1
	e.weapon = "maul"
	e._add_monster("brute", e.pos + Vector2(1.2, 0.0))
	e._add_monster("brute", e.pos + Vector2(3.0, 0.0))
	e.fire_cool = 0.0
	e.step(0.001, 0, 0, 0, true)
	ok(e.monsters.size() == 1 and (e.monsters[0].pos as Vector2).x > e.pos.x + 2.5 and e.monsters[0].hp == CcEngine.MONSTERS.brute.hp, "the maul fells the near brute and misses the far one")
	ok(e.owned.maul == -1 and e.weapon == "maul", "the maul never runs out")
	e.monsters = []
	e.items = []
	e.owned["scepter"] = 5
	e.weapon = "scepter"
	e._add_monster("skeleton", e.pos + Vector2(3.0, 0.0))
	e.monsters[0].awake = true
	e.fire_cool = 0.0
	e.step(0.001, 0, 0, 0, true)
	ok(e.monsters[0].hp == 2 and float(e.monsters[0].slow) > 3.0 and e.owned.scepter == 4, "the scepter hits for two and slows")
	var sa: Dictionary = e.monsters[0]
	var x0: float = (sa.pos as Vector2).x
	e.hp = 100
	e.step(0.5, 0, 0, 0, false)
	var slowed: float = x0 - (sa.pos as Vector2).x
	sa.slow = 0.0
	x0 = (sa.pos as Vector2).x
	e.step(0.5, 0, 0, 0, false)
	var usual: float = x0 - (sa.pos as Vector2).x
	ok(slowed > 0.0 and absf(slowed / usual - CcEngine.SLOW_SPEED) < 0.05, "a slowed skeleton walks at %s of its pace (%f / %f)" % [CcEngine.SLOW_SPEED, slowed, usual])
	e.monsters = []
	e.items = []
	e.owned["cannon"] = 3
	e.weapon = "cannon"
	e._add_monster("brute", e.pos + Vector2(3.0, 0.0))
	e._add_monster("brute", e.pos + Vector2(3.0, 1.2))
	e._add_monster("brute", e.pos + Vector2(7.0, 0.0))
	e.fire_cool = 0.0
	ev = e.step(0.001, 0, 0, 0, true)
	ok(e.monsters.size() == 2 and e.monsters[0].hp == CcEngine.MONSTERS.brute.hp - CcEngine.BLAST_DMG and e.monsters[1].hp == CcEngine.MONSTERS.brute.hp, "the cannon fells its target and burns the one beside it")
	# A knight's shield stops no heavy weapon.
	e.monsters = []
	e._add_monster("knight", e.pos + Vector2(1.2, 0.0))
	e.monsters[0].awake = true
	e.weapon = "maul"
	ev = []
	for k in 6:
		if e.monsters.is_empty():
			break
		e._hit(e.monsters[0], 1, ev)
	ok(not ("block" in ev), "the maul goes through a shield")
	e.weapon = "wand"
	# Usable items.
	e.monsters = []
	e.items = []
	e.gear = {"elixir": 1, "bomb": 1, "eye": 1, "bell": 1}
	e.hp = e.max_hp()
	ev = e.use_gear("elixir")
	ok("gear_no" in ev and int(e.gear.elixir) == 1, "an elixir at full health is kept")
	e.hp = 40
	ev = e.use_gear("elixir")
	ok("gear_elixir" in ev and e.hp == 40 + CcEngine.ELIXIR_HEAL and int(e.gear.elixir) == 0, "the elixir heals %d" % CcEngine.ELIXIR_HEAL)
	ok(e.use_gear("elixir").is_empty(), "none left: nothing happens")
	e._add_monster("brute", e.pos + Vector2(2.0, 0.0))
	e._add_monster("brute", e.pos + Vector2(0.0, 2.5))
	e._add_monster("brute", e.pos + Vector2(6.0, 0.0))
	e._add_monster("urn", e.pos + Vector2(1.0, 1.0))
	ev = e.use_gear("bomb")
	ok("gear_bomb" in ev and "kill" in ev and "smash" in ev and e.monsters.size() == 1 and e.monsters[0].hp == CcEngine.MONSTERS.brute.hp, "grave fire burns what is near, urns too: %d left" % e.monsters.size())
	e.seen.fill(0)
	ev = e.use_gear("eye")
	ok("gear_eye" in ev and e.seen.count(1) == e.size * e.size, "the seer's eye shows the whole floor")
	e.monsters = []
	e._add_monster("skull", e.pos + Vector2(0.6, 0.0))
	e._add_monster("warden", e.pos + Vector2(4.0, 0.0))
	for m in e.monsters:
		m.awake = true
		m.cool = 0.0
	ev = e.use_gear("bell")
	ok("gear_bell" in ev and float(e.monsters[0].stun) == CcEngine.BELL_STUN and float(e.monsters[1].stun) == CcEngine.BELL_STUN * 0.5, "the still bell holds them, a guardian half as long")
	e.monsters = [e.monsters[0]]
	e.hp = 100
	e.armor = 0
	var at: Vector2 = e.monsters[0].pos
	for k in 30:
		e.step(0.1, 0, 0, 0, false)
	ok(e.monsters[0].pos == at and e.hp == 100, "held monsters neither move nor bite (hp %d)" % e.hp)
	for k in 30:
		e.step(0.1, 0, 0, 0, false)
	ok(e.hp < 100, "and then they do again")
	for x in ev:
		events[x] = int(events.get(x, 0)) + 1
	# What you carry survives a save, and a broken save is put right.
	var c1 = CcEngine.new()
	c1.reset(1, 64)
	c1.mats = {"bone": 3, "iron": 2, "essence": 1, "gem": 9}
	c1.armor_kind = "shroud"
	c1.armor = 33
	c1.gear = {"bomb": 2, "bell": 1}
	c1.charms = ["sigil"]
	var c2 = CcEngine.new()
	c2.reset(1, 65)
	c2.set_carry(JSON.parse_string(JSON.stringify(c1.carry())))
	ok(c2.mats == c1.mats and c2.armor_kind == "shroud" and c2.armor == 33 and int(c2.gear.bomb) == 2 and int(c2.gear.bell) == 1 and c2.charms == ["sigil"], "the pack comes back from a save: %s" % [c2.carry()])
	c2.set_carry({"mats": {"bone": -4, "gold": 7}, "armor_kind": "paper", "armor": 500, "gear": {"bomb": 40, "soup": 2}, "charms": ["sigil", "luck"]})
	ok(c2.mats.bone == 0 and not c2.mats.has("gold") and c2.armor_kind == "" and c2.armor == 0 and int(c2.gear.bomb) == CcEngine.GEAR_MAX and not c2.gear.has("soup") and c2.charms == ["sigil"], "a broken save is put right: %s" % [c2.carry()])
	# The shroud mends itself.
	c1.armor = 10
	c1.monsters = []
	for k in 40:
		c1.step(0.1, 0, 0, 0, false)
	ok(c1.armor > 10 and c1.armor <= 14, "the shroud grows back a point now and then: %d" % c1.armor)
	# A later story chapter starts with materials; a new run with none.
	var ch = CcEngine.new()
	ch.reset(1, 66, "story", 2)
	ok(ch.mats.bone == 8 and ch.mats.iron == 6 and ch.mats.essence == 6 and ch.mats.gem == 10, "chapter 3 starts with materials: %s" % [ch.mats])
	ch.reset(1, 66, "story", 0)
	ok(ch.mats.bone == 0 and ch.armor_kind == "" and ch.gear.is_empty() and ch.charms.is_empty(), "a new story starts with an empty pack")
	# Floors: plates from the second floor on, urns on every floor, every weapon has a name.
	for lvl in [1, 2, 6]:
		var fl = CcEngine.new()
		fl.reset(1, 70 + lvl)
		fl.level = lvl
		fl.new_level()
		var shards := 0
		for it in fl.items:
			if it.kind == "shard":
				shards += 1
		var urns := 0
		for m in fl.monsters:
			if m.kind == "urn":
				urns += 1
		ok(shards == (lvl + 1) / 3, "floor %d has %d armor plates: %d" % [lvl, (lvl + 1) / 3, shards])
		ok(urns >= 2, "floor %d has urns: %d" % [lvl, urns])
	for w in CcEngine.WEAPON_ORDER:
		ok(CcEngine.WEAPONS.has(w) and CcEngine.WEAPON_NAMES.has(w), "weapon %s is whole" % w)
	ok(CcEngine.WEAPON_ORDER.size() == CcEngine.WEAPONS.size(), "every weapon has its place in the order")
	# The fast ray agrees with the slow one.
	var rc = CcEngine.new()
	rc.reset(1, 80)
	for a in 64:
		var ang := a * TAU / 64.0 + 0.013
		var dv := Vector2(cos(ang), sin(ang))
		var slow_hit: Dictionary = rc.cast(rc.pos, dv, 40.0)
		rc.cast_fast(rc.pos.x, rc.pos.y, dv.x, dv.y, 40.0)
		ok(absf(rc.hit_dist - float(slow_hit.dist)) < 0.0001 and rc.hit_side == int(slow_hit.side) and Vector2i(rc.hit_cx, rc.hit_cy) == slow_hit.cell, "cast_fast agrees with cast at %f" % ang)
		var hp2: Vector2 = rc.pos + dv * rc.hit_dist
		ok(absf((hp2.x if rc.hit_side == 0 else hp2.y) - rc.hit_plane) < 0.001, "the face's plane is where the ray lands")

