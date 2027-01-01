extends RefCounted

## Crypt Crawler: a first-person crawl through a maze of crypts. Find the
## glowing exit on each floor while skulls and wraiths hunt you; your wand
## blasts whatever is in front of you. Pure logic in grid units (one cell =
## 1.0): the map, movement with wall sliding, the monsters, and the DDA ray
## caster the game draws its 3D view with.
##
## Two ways down (2026-12-12): "story" = the Warden's campaign, 4 chapters of 3 floors
## (STORY: hand-set size, monsters, keys, a shrine checkpoint per floor, a boss at the end
## of each chapter, 3 lives per chapter); "endless" = the old descent (one life), now also
## with weapons, traps and a boss every BOSS_EVERY floors.

const FOV_PLANE := 0.66       # camera plane length: ~66° field of view
const RADIUS := 0.22          # player / monster size against walls
const MOVE := 2.6             # cells per second
const TURN := 2.6             # radians per second
const FIRE_COOLDOWN := 0.32
const MAX_HP := 100
const SEE := 11.0             # how far monsters notice you
## Easy / Normal / Hard: monster damage and numbers.
const DIFFS := [
	{"dmg": 0.6, "count": 0.7, "speed": 0.8},
	{"dmg": 1.0, "count": 1.0, "speed": 1.0},
	{"dmg": 1.4, "count": 1.3, "speed": 1.15},
]
## kind -> hp, speed (cells/s), score, dmg (a bite / blow; 0 = shoots instead)
const MONSTERS := {
	"skull": {"hp": 2, "speed": 1.9, "score": 100, "dmg": 9},
	"wraith": {"hp": 3, "speed": 1.3, "score": 200, "dmg": 0},
	"brute": {"hp": 6, "speed": 1.1, "score": 400, "dmg": 18},
	"rat": {"hp": 1, "speed": 2.3, "score": 50, "dmg": 4},        # comes in packs of three
	"bat": {"hp": 1, "speed": 2.9, "score": 75, "dmg": 5},        # zigzags, hard to line up
	"skeleton": {"hp": 4, "speed": 1.45, "score": 250, "dmg": 14},
	"specter": {"hp": 3, "speed": 0.9, "score": 300, "dmg": 12},  # drifts through walls
	"gargoyle": {"hp": 8, "speed": 1.7, "score": 500, "dmg": 22}, # a statue until you get close
	"monk": {"hp": 5, "speed": 1.0, "score": 450, "dmg": 0},      # keeps away, calls up bats
	"knight": {"hp": 7, "speed": 1.25, "score": 600, "dmg": 16},  # its shield stops half the light hits
	"spore": {"hp": 2, "speed": 0.0, "score": 60, "dmg": 18},     # a glowing cap: bursts when you get close
	# Bosses: one at the end of each story chapter (and every BOSS_EVERY floors in endless).
	"warden": {"hp": 30, "speed": 1.5, "score": 2000, "dmg": 20, "boss": true},
	"queen": {"hp": 40, "speed": 1.0, "score": 3000, "dmg": 15, "boss": true},
	"colossus": {"hp": 60, "speed": 1.2, "score": 4000, "dmg": 28, "boss": true},
	"abbot": {"hp": 90, "speed": 1.1, "score": 6000, "dmg": 20, "boss": true},
}
## How each kind fights (anything not listed walks up and bites):
## keep / back = the distance it keeps / backs off inside; shoot = seconds between fireballs,
## fan = fireballs per volley; summon = [kind, how many, seconds]; ghost = through walls;
## stone = asleep until you are this close (or shoot it); shield = chance a light hit glances off;
## burst = goes off when you are this close.
const AI := {
	"wraith": {"keep": 3.5, "back": 2.5, "shoot": 2.2, "fan": 1},
	"monk": {"keep": 4.5, "back": 3.0, "summon": ["bat", 2, 6.0]},
	"specter": {"ghost": true},
	"gargoyle": {"stone": 2.4},
	"knight": {"shield": 0.5},
	"spore": {"burst": 1.3},
	"warden": {"summon": ["skull", 2, 7.0]},
	"queen": {"ghost": true, "keep": 3.0, "back": 2.0, "shoot": 2.4, "fan": 3},
	"colossus": {"stone": 4.0, "shoot": 3.2, "fan": 5},
	"abbot": {"keep": 4.0, "back": 2.5, "shoot": 2.2, "fan": 3, "summon": ["bat", 2, 8.0]},
}
const BOSSES := ["warden", "queen", "colossus", "abbot"]
const BOSS_EVERY := 5         # endless: floors 5, 10, 15... end with a boss
## Weapons: dmg per hit, cool = seconds between shots, ammo = charges a pickup gives (-1 = never
## runs out), cone = how far off the crosshair it still hits, hits = monsters one shot can hit
## (the staff spreads, the crossbow goes through), reach = cells.
const WEAPONS := {
	"wand": {"dmg": 1, "cool": 0.32, "ammo": -1, "cone": 0.35, "hits": 1, "reach": 64.0},
	"staff": {"dmg": 2, "cool": 0.6, "ammo": 24, "cone": 1.1, "hits": 3, "reach": 7.0},
	"crossbow": {"dmg": 5, "cool": 0.9, "ammo": 12, "cone": 0.28, "hits": 3, "reach": 64.0},
	"tome": {"dmg": 1, "cool": 0.11, "ammo": 80, "cone": 0.4, "hits": 1, "reach": 64.0},
}
const WEAPON_ORDER := ["wand", "staff", "crossbow", "tome"]
const WEAPON_NAMES := {"wand": "Wand", "staff": "Ember Staff", "crossbow": "Bone Crossbow", "tome": "Storm Tome"}
const STORY_LIVES := 3
const TRAP_CYCLE := 2.4       # spike traps: up for TRAP_UP of every cycle
const TRAP_UP := 0.9
const TRAP_DMG := 10
## The Warden's story: 12 floors, 3 per chapter. kinds = the monsters this floor can have
## (weighted as in SPAWN), mons = how many, weapon = one to find here, key = the exit is sealed
## until you find the silver key, boss = the exit is sealed until it falls, traps = spike traps.
## quest (2027-01-01) = the floor's side quest, one of QUESTS.
const STORY := [
	{"ch": 0, "size": 13, "mons": 5, "kinds": ["skull", "rat"], "quest": "candles"},
	{"ch": 0, "size": 15, "mons": 7, "kinds": ["skull", "rat", "bat"], "weapon": "staff", "key": true, "quest": "gems"},
	{"ch": 0, "size": 15, "mons": 6, "kinds": ["skull", "rat", "skeleton"], "boss": "warden", "quest": "hunt"},
	{"ch": 1, "size": 17, "mons": 9, "kinds": ["skull", "bat", "wraith", "skeleton"], "traps": 2, "quest": "rescue"},
	{"ch": 1, "size": 19, "mons": 10, "kinds": ["wraith", "skeleton", "specter", "bat"], "weapon": "crossbow", "key": true, "traps": 2, "quest": "hunt"},
	{"ch": 1, "size": 19, "mons": 9, "kinds": ["specter", "monk", "wraith", "skeleton"], "boss": "queen", "traps": 2, "quest": "candles"},
	{"ch": 2, "size": 21, "mons": 12, "kinds": ["brute", "skeleton", "spore", "gargoyle"], "traps": 4, "quest": "gems"},
	{"ch": 2, "size": 21, "mons": 13, "kinds": ["knight", "spore", "brute", "bat"], "weapon": "tome", "key": true, "traps": 5, "quest": "rescue"},
	{"ch": 2, "size": 21, "mons": 12, "kinds": ["knight", "gargoyle", "spore", "wraith"], "boss": "colossus", "traps": 4, "quest": "hunt"},
	{"ch": 3, "size": 23, "mons": 15, "kinds": ["knight", "monk", "specter", "brute", "wraith"], "traps": 6, "quest": "swift"},
	{"ch": 3, "size": 25, "mons": 17, "kinds": ["knight", "monk", "specter", "brute", "gargoyle", "spore", "skeleton"], "key": true, "traps": 7, "quest": "candles"},
	{"ch": 3, "size": 23, "mons": 14, "kinds": ["knight", "monk", "specter", "gargoyle"], "boss": "abbot", "traps": 5, "quest": "rescue"},
]
## Side quests (owner 2027-01-01: "make quests, collectables, everything"): every floor has one, never
## needed to go down. candles = light every votive candle; rescue = find the caged soul and let it
## out; hunt = destroy so many of one kind of monster; gems = gather every soul gem; swift = reach
## the exit before the sand runs out; purge = leave no monster standing (small floors only).
## Done: QUEST_SCORE + QUEST_SCORE_FLOOR per floor, and QUEST_HEAL health back.
const QUESTS := ["candles", "rescue", "hunt", "gems", "swift", "purge"]
const QUEST_SCORE := 300
const QUEST_SCORE_FLOOR := 50
const QUEST_HEAL := 20
const CHEST_SCORE := 150      # the floor's treasure chest (the game adds a relic when it holds one)
const TORCH_REACH := 3.6      # how far a wall torch lights the floor, in cells
const CHAPTERS := 4
## Which monsters a floor can have: [kind, first floor, weight].
const SPAWN := [
	["skull", 1, 10], ["rat", 1, 5], ["bat", 2, 6], ["wraith", 2, 6], ["skeleton", 3, 7],
	["brute", 3, 3], ["specter", 4, 4], ["gargoyle", 5, 3], ["spore", 5, 3], ["monk", 6, 2],
	["knight", 7, 3],
]
const MAX_MONSTERS := 48      # summoned bats stop at this
const GARGOYLE_WAKE := 2.4    # a gargoyle stays stone until you are this close (or shoot it)
const DECOR := ["skull_pile", "candelabra", "tomb", "web", "chains"]

var diff: int = 1
var level: int = 1
var score: int = 0
var kills: int = 0
var hp: int = MAX_HP
var state := "play"           # play, dead, won, over, victory (story finished)
var mode := "endless"         # endless | story
var lives: int = 1            # story: lives left in this chapter (counting the one in play)
var owned: Dictionary = {"wand": -1}   # weapon -> charges left (-1 = endless)
var weapon := "wand"
var sealed := ""              # "" = the exit is open; "key" / "boss" = why not
var boss = null               # this floor's boss monster (null when none / defeated)
var boss_max: int = 1
var check_pos := Vector2(1.5, 1.5)    # where you come back after a story death
var check_angle: float = 0.0
var traps: Array = []         # spike traps: {"cell": Vector2i, "phase", "hit"}
var clock: float = 0.0
var _on_exit := false         # standing on a sealed exit (the "sealed" event fires once)

var size: int = 15
var grid: PackedByteArray = PackedByteArray()   # 1 = wall
var seen: PackedByteArray = PackedByteArray()   # for the map
var pos := Vector2(1.5, 1.5)
var angle: float = 0.0
var exit_cell := Vector2i(1, 1)
var monsters: Array = []      # {"pos", "kind", "hp", "cool", "hurt", "bob"}
var items: Array = []         # {"pos", "kind": "health" | "gem" | "weapon" | "charge" | "key" | "shrine" | "chest" | "candle" | "cage"}
var bolts: Array = []         # monster fireballs: {"pos", "vel"}
var decor: Array = []         # props, only drawn: {"pos", "kind"}
## The floor's side quest: {"kind", "need", "have", "done", "failed"} plus "target" (hunt: the
## monster kind) or "time" (swift: seconds on the floor's clock). Empty = none.
var quest: Dictionary = {}
var torches: Array = []       # wall torches, only light and looks: {"cell": Vector2i, "pos": Vector2}
## Torchlight reaching each cell, 0..1 (walls 0): wall torches, lit shrines and lit candles, stopped
## by walls. The game lights the floor, walls and sprites with it; light_rev counts its rebuilds.
var light: PackedFloat32Array = PackedFloat32Array()
var light_rev: int = 0
## Where something just happened, for the game's sparks: {"pos", "kind", "what": "hit" | "kill" |
## "burst"}. The game empties it every frame; it never grows past 32.
var spots: Array = []
var fire_cool: float = 0.0
var hurt_t: float = 0.0       # red flash when hit
var level_kills: int = 0
var rng := RandomNumberGenerator.new()

## p_mode "story" starts at the first floor of `chapter` (0-3) with the weapons found before it.
func reset(p_diff: int = 1, seed_: int = -1, p_mode: String = "endless", chapter: int = 0) -> void:
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	diff = clampi(p_diff, 0, DIFFS.size() - 1)
	mode = "story" if p_mode == "story" else "endless"
	level = 1
	if mode == "story":
		level = chapter_first(clampi(chapter, 0, CHAPTERS - 1)) + 1
	score = 0
	kills = 0
	hp = MAX_HP
	lives = STORY_LIVES if mode == "story" else 1
	owned = {"wand": -1}
	weapon = "wand"
	if mode == "story":
		for i in level - 1:
			var w: String = STORY[i].get("weapon", "")
			if w != "":
				owned[w] = int(WEAPONS[w].ammo)
	new_level()

# ---------- story ----------

## The story floor being played (empty in endless).
func story_floor() -> Dictionary:
	if mode != "story":
		return {}
	return STORY[clampi(level - 1, 0, STORY.size() - 1)]

## Story chapter 0-3 (endless: -1).
func chapter() -> int:
	return int(story_floor().get("ch", -1))

## Index into STORY of a chapter's first floor.
static func chapter_first(ch: int) -> int:
	for i in STORY.size():
		if int(STORY[i].ch) == ch:
			return i
	return 0

## True on the first floor of a story chapter (the game tells that part of the story there).
func chapter_start() -> bool:
	return mode == "story" and level - 1 == chapter_first(chapter())

## Which stone the floor is built of (the game's THEMES): a story chapter keeps one,
## endless changes every two floors.
func theme_index(n_themes: int = 4) -> int:
	if mode == "story":
		return chapter() % n_themes
	return ((level - 1) / 2) % n_themes

## Endless floors that end with a boss: the four take turns.
func endless_boss() -> String:
	if mode != "endless" or level % BOSS_EVERY != 0:
		return ""
	return BOSSES[(level / BOSS_EVERY - 1) % BOSSES.size()]

# ---------- weapons ----------

## Next weapon you hold (the wand never runs out). Returns the new one.
func switch_weapon() -> String:
	var i := WEAPON_ORDER.find(weapon)
	for k in range(1, WEAPON_ORDER.size() + 1):
		var w: String = WEAPON_ORDER[(i + k) % WEAPON_ORDER.size()]
		if owned.has(w) and int(owned[w]) != 0:
			weapon = w
			return w
	return weapon

func ammo() -> int:
	return int(owned.get(weapon, 0))

## Picks up a weapon: new ones come in hand, known ones just get charges.
func _give_weapon(w: String, ev: Array) -> void:
	var had: bool = owned.has(w) and int(owned[w]) != 0
	owned[w] = maxi(int(owned.get(w, 0)), 0) + int(WEAPONS[w].ammo)
	if not had:
		weapon = w
		ev.append("weapon")
	else:
		ev.append("charge")

func dir() -> Vector2:
	return Vector2(cos(angle), sin(angle))

func plane() -> Vector2:
	return Vector2(-sin(angle), cos(angle)) * FOV_PLANE

func is_wall(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= size or y >= size:
		return true
	return grid[y * size + x] == 1

# ---------- the level ----------

func new_level() -> void:
	var sf := story_floor()
	size = mini(15 + (level - 1) * 2, 27)
	if not sf.is_empty():
		size = int(sf.size)
	grid = PackedByteArray()
	grid.resize(size * size)
	grid.fill(1)
	seen = PackedByteArray()
	seen.resize(size * size)
	# A maze carved on the odd cells (recursive backtracker)...
	var stack: Array = [Vector2i(1, 1)]
	_open(1, 1)
	while not stack.is_empty():
		var c: Vector2i = stack[stack.size() - 1]
		var nbrs: Array = []
		for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var n: Vector2i = c + d
			if n.x > 0 and n.y > 0 and n.x < size - 1 and n.y < size - 1 and is_wall(n.x, n.y):
				nbrs.append(n)
		if nbrs.is_empty():
			stack.pop_back()
			continue
		var n: Vector2i = nbrs[rng.randi_range(0, nbrs.size() - 1)]
		_open((c.x + n.x) / 2, (c.y + n.y) / 2)
		_open(n.x, n.y)
		stack.append(n)
	# ...with some walls knocked through for loops, and a few halls.
	for i in size * size / 12:
		var x := rng.randi_range(1, size - 2)
		var y := rng.randi_range(1, size - 2)
		if is_wall(x, y) and ((not is_wall(x - 1, y) and not is_wall(x + 1, y)) or (not is_wall(x, y - 1) and not is_wall(x, y + 1))):
			_open(x, y)
	for i in (2 + level / 2 if sf.is_empty() else 2 + int(sf.ch)):
		var cx := rng.randi_range(2, size - 4)
		var cy := rng.randi_range(2, size - 4)
		for y in range(cy, cy + 3):
			for x in range(cx, cx + 3):
				if x < size - 1 and y < size - 1:
					_open(x, y)
	# Start in a corner, the exit at the farthest reachable cell.
	pos = Vector2(1.5, 1.5)
	angle = 0.0 if not is_wall(2, 1) else PI / 2.0
	var dist := _distances(Vector2i(1, 1))
	var far := 0
	for i in dist.size():
		if dist[i] > dist[far]:
			far = i
	# (until 2027-01-01 the boss's kind was read after the exit was set, and the exit of a boss floor
	#  was the farthest cell by the walk alone. That cell can lie two steps from the start through a
	#  wall: the hall opened around it then swallowed the start, so you began beside the boss, with
	#  no shrine on the floor. A boss floor now takes the farthest cell in the far half of the map.)
	var boss_kind: String = str(sf.get("boss", "")) if not sf.is_empty() else endless_boss()
	if boss_kind != "":
		var far_b := -1
		for i in dist.size():
			if dist[i] > 0 and maxi(absi(i % size - 1), absi(i / size - 1)) >= size / 2 and (far_b < 0 or dist[i] > dist[far_b]):
				far_b = i
		if far_b >= 0:
			far = far_b
	exit_cell = Vector2i(far % size, far / size)
	if boss_kind != "":
		# The boss waits in a hall around the exit.
		for y in range(exit_cell.y - 3, exit_cell.y + 4):
			for x in range(exit_cell.x - 3, exit_cell.x + 4):
				if x > 0 and y > 0 and x < size - 1 and y < size - 1:
					_open(x, y)
		dist = _distances(Vector2i(1, 1))
	# Monsters and items on free cells away from the start.
	monsters = []
	items = []
	bolts = []
	decor = []
	traps = []
	boss = null
	sealed = ""
	_on_exit = false
	clock = 0.0
	check_pos = pos
	check_angle = angle
	var hall := func(i: int) -> bool:
		return boss_kind != "" and absi(i % size - exit_cell.x) <= 3 and absi(i / size - exit_cell.y) <= 3
	# A shrine halfway along the way to the exit: a story checkpoint.
	var path := _path_to(far, dist)
	var shrine := -1
	if mode == "story" and path.size() > 6:
		shrine = path[path.size() / 2]
		items.append({"pos": _center(shrine), "kind": "shrine", "lit": false})
	var free: Array = []
	for i in dist.size():
		if dist[i] >= 6 and i != far and i != shrine and not hall.call(i):
			free.append(i)
	_shuffle(free)
	var d: Dictionary = DIFFS[diff]
	var n_mon := int(roundf((4 + level * 2) * d.count))
	if not sf.is_empty():
		n_mon = int(roundf(float(sf.mons) * d.count))
	if boss_kind != "":
		var c := Vector2(exit_cell) + Vector2(0.5, 0.5)
		var toward := (Vector2(1.5, 1.5) - c).normalized() * 1.5
		var bp := c + toward
		if is_wall(int(bp.x), int(bp.y)):
			bp = c
		_add_monster(boss_kind, bp)
		boss = monsters[0]
		boss.hp = int(roundf(MONSTERS[boss_kind].hp * [0.75, 1.0, 1.3][diff]))
		boss_max = boss.hp
		sealed = "boss"
	for i in mini(n_mon, free.size()):
		var cell: int = free.pop_back()
		var kind := pick_kind(sf.get("kinds", []))
		if kind == "rat":
			for k in 3:
				_add_monster("rat", _center(cell) + Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25)))
		else:
			_add_monster(kind, _center(cell))
	for i in mini(2 + level / 2, free.size()):
		items.append({"pos": _center(free.pop_back()), "kind": "health"})
	for i in mini(4 + level, free.size()):
		items.append({"pos": _center(free.pop_back()), "kind": "gem"})
	# Weapons: story floors hand one out where the table says; endless drops one now and then.
	var wfind: String = str(sf.get("weapon", ""))
	if sf.is_empty() and level >= 2 and rng.randf() < 0.45:
		wfind = WEAPON_ORDER[rng.randi_range(1, WEAPON_ORDER.size() - 1)]
	if wfind != "" and not free.is_empty():
		# On the way, a third of the walk to the exit (else anywhere free).
		var wc := -1
		if path.size() > 4:
			wc = path[path.size() / 3]
		if wc < 0 or wc == shrine or wc == far:
			wc = free.pop_back()
		free.erase(wc)
		items.append({"pos": _center(wc), "kind": "weapon", "w": wfind})
	# Charges for whatever you carry, more of them deeper down.
	for i in mini(1 + level / 3, free.size()):
		items.append({"pos": _center(free.pop_back()), "kind": "charge"})
	if bool(sf.get("key", false)) and not free.is_empty():
		# The key lies in the farther half of the floor (but never on the exit).
		var best := -1
		for k in range(free.size() - 1, maxi(-1, free.size() - 8), -1):
			if best < 0 or dist[free[k]] > dist[free[best]]:
				best = k
		items.append({"pos": _center(free[best]), "kind": "key"})
		free.remove_at(best)
		if sealed == "":
			sealed = "key"
	# A treasure chest at the end of the longest side way, then the floor's side quest.
	var chest_i := _far_off_path(free, path)
	if chest_i >= 0:
		items.append({"pos": _center(free[chest_i]), "kind": "chest", "open": false})
		free.remove_at(chest_i)
	_make_quest(sf, free, path, boss_kind)
	var n_traps: int = int(sf.get("traps", 0)) if not sf.is_empty() else (0 if level < 4 else mini(level / 3, 8))
	for i in mini(n_traps, free.size()):
		var tc: int = free.pop_back()
		traps.append({"cell": Vector2i(tc % size, tc / size), "phase": rng.randf() * TRAP_CYCLE, "hit": -9.0})
	for i in mini(3 + level, free.size()):
		decor.append({"pos": _center(free.pop_back()), "kind": DECOR[rng.randi_range(0, DECOR.size() - 1)]})
	_place_torches()
	build_light()
	spots = []
	level_kills = 0
	state = "play"
	_mark_seen()

# ---------- side quests, the chest, torchlight (2027-01-01) ----------

## Index into `free` of the cell farthest from the way to the exit (-1 if `free` is empty):
## where a chest or a cage hides.
func _far_off_path(free: Array, path: Array) -> int:
	if free.is_empty():
		return -1
	var d := PackedInt32Array()
	d.resize(size * size)
	d.fill(-1)
	var q: Array = []
	for c in path:
		d[c] = 0
		q.append(c)
	if q.is_empty():
		d[size + 1] = 0
		q.append(size + 1)
	var head := 0
	while head < q.size():
		var c: int = q[head]
		head += 1
		for n in [c - 1, c + 1, c - size, c + size]:
			if n >= 0 and n < d.size() and grid[n] == 0 and d[n] < 0:
				d[n] = d[c] + 1
				q.append(n)
	var best := 0
	for i in free.size():
		if d[free[i]] > d[free[best]]:
			best = i
	return best

## The floor's side quest: the story table names it, endless draws one.
func _make_quest(sf: Dictionary, free: Array, path: Array, boss_kind: String) -> void:
	quest = {}
	var kind: String = str(sf.get("quest", ""))
	if sf.is_empty():
		var pool: Array = ["candles", "rescue", "hunt", "gems"]
		if boss_kind == "":
			pool.append("swift")
		if level <= 3:
			pool.append("purge")
		kind = pool[rng.randi_range(0, pool.size() - 1)]
	if kind == "hunt":
		# The kind there is most of (never the boss, never a spore cap: those burst by themselves).
		var count := {}
		for m in monsters:
			if not is_boss(m) and m.kind != "spore":
				count[m.kind] = int(count.get(m.kind, 0)) + 1
		var target := ""
		for row in SPAWN:
			if int(count.get(row[0], 0)) > int(count.get(target, 0)):
				target = str(row[0])
		if target == "":
			kind = "gems"
		else:
			quest = {"kind": "hunt", "target": target, "need": mini(int(count[target]), 4)}
	if kind == "rescue":
		var ci := _far_off_path(free, path)
		if ci < 0:
			kind = "gems"
		else:
			items.append({"pos": _center(free[ci]), "kind": "cage", "open": false})
			free.remove_at(ci)
			quest = {"kind": "rescue", "need": 1}
	if kind == "candles":
		var n := mini(3 if size < 21 else 4, free.size())
		for i in n:
			items.append({"pos": _center(free.pop_back()), "kind": "candle", "lit": false})
		if n > 0:
			quest = {"kind": "candles", "need": n}
	if kind == "swift":
		quest = {"kind": "swift", "need": 1, "time": roundf(path.size() * 0.9 + 25.0)}
	if kind == "purge":
		var n := 0
		for m in monsters:
			if m.kind != "spore":
				n += 1
		if n > 0:
			quest = {"kind": "purge", "need": n}
	if kind == "gems" or quest.is_empty():
		var n := 0
		for it in items:
			if it.kind == "gem":
				n += 1
		if n > 0:
			quest = {"kind": "gems", "need": n}
	if not quest.is_empty():
		quest.have = 0
		quest.done = false
		quest.failed = false

## One step of the quest done (a candle lit, a gem found...).
func _quest_add(ev: Array, n: int = 1) -> void:
	if quest.is_empty() or quest.done or quest.failed:
		return
	quest.have = mini(int(quest.need), int(quest.have) + n)
	if int(quest.have) >= int(quest.need):
		_quest_done(ev)
	else:
		ev.append("quest_step")

func _quest_done(ev: Array) -> void:
	if quest.is_empty() or quest.done or quest.failed:
		return
	quest.have = quest.need
	quest.done = true
	score += QUEST_SCORE + level * QUEST_SCORE_FLOOR
	if hp > 0:
		hp = mini(MAX_HP, hp + QUEST_HEAL)
	ev.append("quest_done")

## Seconds left on a swift quest (0 when it is another kind, done or lost).
func quest_time_left() -> float:
	if quest.get("kind", "") != "swift" or quest.done or quest.failed:
		return 0.0
	return maxf(0.0, float(quest.time) - clock)

## Quests that are not counted one step at a time: the sand-glass and the purge.
func _step_quest(ev: Array) -> void:
	if quest.is_empty() or quest.done or quest.failed:
		return
	if quest.kind == "swift" and clock > float(quest.time):
		quest.failed = true
		ev.append("quest_fail")
	elif quest.kind == "purge":
		var left := 0
		for m in monsters:
			if m.kind != "spore":
				left += 1
		var have: int = maxi(0, int(quest.need) - left)
		if left == 0:
			_quest_done(ev)
		elif have > int(quest.have):
			quest.have = have
			ev.append("quest_step")

## Torches on the walls: one by the start, the rest spread over the floor, four steps apart or more.
func _place_torches() -> void:
	torches = []
	var cells: Array = []
	for y in range(1, size - 1):
		for x in range(1, size - 1):
			if not is_wall(x, y) and not (x == 1 and y == 1):
				cells.append(Vector2i(x, y))
	_shuffle(cells)
	cells.push_front(Vector2i(1, 1))
	var want := maxi(4, size * size / 26)
	for c in cells:
		if torches.size() >= want:
			break
		var near := false
		for t in torches:
			if absi(t.cell.x - c.x) + absi(t.cell.y - c.y) < 4:
				near = true
				break
		if near:
			continue
		var walls: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if is_wall(c.x + d.x, c.y + d.y):
				walls.append(d)
		if walls.is_empty():
			continue
		var w: Vector2i = walls[rng.randi_range(0, walls.size() - 1)]
		torches.append({"cell": c, "pos": Vector2(c) + Vector2(0.5, 0.5) + Vector2(w) * 0.4})

## Works out `light`: every torch, lit shrine and lit candle lights the cells it can see.
func build_light() -> void:
	light = PackedFloat32Array()
	light.resize(size * size)
	var src: Array = []
	for t in torches:
		src.append([t.pos, 1.0])
	for it in items:
		if it.kind == "shrine" and it.lit:
			src.append([it.pos, 1.0])
		elif it.kind == "candle" and it.lit:
			src.append([it.pos, 0.85])
	for s in src:
		var p: Vector2 = s[0]
		var cx := int(p.x)
		var cy := int(p.y)
		for y in range(cy - 4, cy + 5):
			for x in range(cx - 4, cx + 5):
				if is_wall(x, y):
					continue
				var c := Vector2(x + 0.5, y + 0.5)
				var d := c.distance_to(p)
				if d >= TORCH_REACH or (d > 0.8 and not line_of_sight(p, c)):
					continue
				var k := 1.0 - d / TORCH_REACH
				light[y * size + x] = minf(1.0, light[y * size + x] + k * k * float(s[1]) * 1.15)
	light_rev += 1

func _light_cell(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= size or y >= size:
		return 0.0
	return light[y * size + x]

## Torchlight at a point, smoothed between cell middles (as a linear texture of `light` reads).
func light_at(p: Vector2) -> float:
	if light.size() != size * size:
		return 0.0
	var fx := p.x - 0.5
	var fy := p.y - 0.5
	var x0 := int(floorf(fx))
	var y0 := int(floorf(fy))
	var tx := fx - x0
	var ty := fy - y0
	return lerpf(lerpf(_light_cell(x0, y0), _light_cell(x0 + 1, y0), tx),
		lerpf(_light_cell(x0, y0 + 1), _light_cell(x0 + 1, y0 + 1), tx), ty)

func _spot(p: Vector2, kind: String, what: String) -> void:
	spots.append({"pos": p, "kind": kind, "what": what})
	if spots.size() > 32:
		spots.pop_front()

## A monster kind for this floor, by the SPAWN weights (a story floor: only its own kinds).
func pick_kind(only: Array = []) -> String:
	var total := 0
	for row in SPAWN:
		if _allowed(row, only):
			total += int(row[2])
	if total <= 0:
		return "skull"
	var r := rng.randi_range(1, total)
	for row in SPAWN:
		if _allowed(row, only):
			r -= int(row[2])
			if r <= 0:
				return str(row[0])
	return "skull"

func _allowed(row: Array, only: Array) -> bool:
	if only.is_empty():
		return level >= int(row[1])
	return only.has(row[0])

## Cells from the start to `goal`, start first (walking the distances back).
func _path_to(goal: int, dist: PackedInt32Array) -> Array:
	var out: Array = []
	var c := goal
	if c < 0 or dist[c] < 0:
		return out
	while dist[c] > 0:
		out.push_front(c)
		var x := c % size
		var y := c / size
		for n in [c - 1, c + 1, c - size, c + size]:
			if n >= 0 and n < dist.size() and dist[n] == dist[c] - 1 and (n / size == y or n % size == x):
				c = n
				break
	out.push_front(c)
	return out

func is_boss(m) -> bool:
	return m != null and bool(MONSTERS[m.kind].get("boss", false))

func _add_monster(kind: String, p: Vector2) -> void:
	monsters.append({"pos": p, "kind": kind, "hp": MONSTERS[kind].hp, "cool": rng.randf_range(0.5, 2.0),
		"hurt": 0.0, "bob": rng.randf() * TAU, "awake": false, "call": rng.randf_range(2.0, 4.0)})

func _open(x: int, y: int) -> void:
	grid[y * size + x] = 0

func _center(cell: int) -> Vector2:
	return Vector2(cell % size + 0.5, cell / size + 0.5)

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

## Steps from a cell to every cell (-1 = walls / unreachable).
func _distances(from: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(size * size)
	dist.fill(-1)
	dist[from.y * size + from.x] = 0
	var q: Array = [from]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not is_wall(n.x, n.y) and dist[n.y * size + n.x] < 0:
				dist[n.y * size + n.x] = dist[c.y * size + c.x] + 1
				q.append(n)
	return dist

func _mark_seen() -> void:
	var cx := int(pos.x)
	var cy := int(pos.y)
	for y in range(cy - 2, cy + 3):
		for x in range(cx - 2, cx + 3):
			if x >= 0 and y >= 0 and x < size and y < size:
				seen[y * size + x] = 1

# ---------- rays ----------

## DDA ray from p along d: {"dist" (perpendicular), "side" (0 = x face,
## 1 = y face), "cell": Vector2i, "u" (0..1 along the face)}.
func cast(p: Vector2, d: Vector2, max_dist: float = 64.0) -> Dictionary:
	var mx := int(p.x)
	var my := int(p.y)
	var ddx := 1e30 if d.x == 0.0 else absf(1.0 / d.x)
	var ddy := 1e30 if d.y == 0.0 else absf(1.0 / d.y)
	var sx := 1 if d.x >= 0.0 else -1
	var sy := 1 if d.y >= 0.0 else -1
	var side_x := ((mx + 1.0 - p.x) if d.x >= 0.0 else (p.x - mx)) * ddx
	var side_y := ((my + 1.0 - p.y) if d.y >= 0.0 else (p.y - my)) * ddy
	var side := 0
	for i in 200:
		if side_x < side_y:
			side_x += ddx
			mx += sx
			side = 0
		else:
			side_y += ddy
			my += sy
			side = 1
		if is_wall(mx, my):
			break
		if minf(side_x, side_y) > max_dist:
			return {"dist": max_dist, "side": 0, "cell": Vector2i(-1, -1), "u": 0.0}
	var dist := (side_x - ddx) if side == 0 else (side_y - ddy)
	var hit := p + d * dist
	var u := hit.y - floorf(hit.y) if side == 0 else hit.x - floorf(hit.x)
	return {"dist": maxf(dist, 0.0001), "side": side, "cell": Vector2i(mx, my), "u": u}

func line_of_sight(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return true
	return cast(a, d / l, l + 1.0).dist >= l

# ---------- one frame ----------

## fwd / strafe: -1..1, turn: radians to turn this frame (already scaled),
## fire: pressed. Returns events: "fire", "kill", "hit_monster", "hurt",
## "health", "gem", "exit", "dead", "bolt", "wake", "summon", and since the story:
## "block" (a shield stopped the hit), "burst" (a spore cap went off), "weapon" (a new one
## in hand), "charge", "key", "checkpoint", "sealed" (walked onto a closed exit),
## "boss_down", "trap", "empty" (out of charges: back to the wand).
## 2027-01-01: "chest" (opened), "candle" (lit), "freed" (the cage opened), "quest_step",
## "quest_done", "quest_fail" (the sand ran out).
func step(dt: float, fwd: float, strafe: float, turn: float, fire: bool) -> Array:
	var ev: Array = []
	if state != "play":
		return ev
	clock += dt
	angle = wrapf(angle + turn, -PI, PI)
	var mv := (dir() * fwd + Vector2(-sin(angle), cos(angle)) * strafe)
	if mv.length() > 1.0:
		mv = mv.normalized()
	pos = _slide(pos, mv * MOVE * dt)
	_mark_seen()
	hurt_t = maxf(0.0, hurt_t - dt)
	fire_cool = maxf(0.0, fire_cool - dt)
	if fire and fire_cool <= 0.0:
		var w: Dictionary = WEAPONS[weapon]
		fire_cool = float(w.cool) if weapon != "wand" else FIRE_COOLDOWN
		ev.append("fire")
		_shoot(ev)
		if int(owned.get(weapon, -1)) > 0:
			owned[weapon] = int(owned[weapon]) - 1
			if int(owned[weapon]) == 0:
				weapon = "wand"
				ev.append("empty")
	for it in items.duplicate():
		if pos.distance_to(it.pos) < 0.5:
			match str(it.kind):
				"health":
					items.erase(it)
					hp = mini(MAX_HP, hp + 30)
					ev.append("health")
				"gem":
					items.erase(it)
					score += 50
					ev.append("gem")
					if quest.get("kind", "") == "gems":
						_quest_add(ev)
				"weapon":
					items.erase(it)
					_give_weapon(str(it.w), ev)
				"charge":
					items.erase(it)
					_charge(ev)
				"key":
					items.erase(it)
					if sealed == "key":
						sealed = ""
					ev.append("key")
				"shrine":
					if not it.lit:
						# The shrine stays: lit, it is where a story death brings you back.
						it.lit = true
						check_pos = it.pos
						check_angle = angle
						hp = maxi(hp, 60)
						ev.append("checkpoint")
						build_light()
				"chest":
					if not it.open:
						# The chest stays, open and empty.
						it.open = true
						score += CHEST_SCORE
						ev.append("chest")
				"candle":
					if not it.lit:
						it.lit = true
						ev.append("candle")
						build_light()
						if quest.get("kind", "") == "candles":
							_quest_add(ev)
				"cage":
					if not it.open:
						it.open = true
						ev.append("freed")
						if quest.get("kind", "") == "rescue":
							_quest_add(ev)
	_step_traps(ev)
	_step_monsters(dt, ev)
	_step_bolts(dt, ev)
	_step_quest(ev)
	var on_exit := Vector2i(int(pos.x), int(pos.y)) == exit_cell
	if hp <= 0 and state == "play":
		state = "dead"
		ev.append("dead")
	elif on_exit and sealed != "" and state == "play":
		if not _on_exit:
			ev.append("sealed")
	elif on_exit and state == "play":
		state = "won"
		score += 500 + level * 100
		ev.append("exit")
		if quest.get("kind", "") == "swift":
			_quest_done(ev)   # out before the sand ran through
	_on_exit = on_exit
	return ev

## A charge pickup: the weapon in hand (or the best one you carry) gets a third of a pickup.
func _charge(ev: Array) -> void:
	var w := weapon
	if w == "wand":
		for k in range(WEAPON_ORDER.size() - 1, 0, -1):
			if owned.has(WEAPON_ORDER[k]):
				w = WEAPON_ORDER[k]
				break
	if w == "wand":
		score += 25   # nothing to charge yet
	else:
		owned[w] = maxi(int(owned.get(w, 0)), 0) + maxi(1, int(WEAPONS[w].ammo) / 3)
	ev.append("charge")

func _step_traps(ev: Array) -> void:
	var cell := Vector2i(int(pos.x), int(pos.y))
	for t in traps:
		if t.cell == cell and trap_up(t) and clock - float(t.hit) > TRAP_CYCLE * 0.5:
			t.hit = clock
			_hurt(int(roundf(TRAP_DMG * DIFFS[diff].dmg)), ev)
			ev.append("trap")

func trap_up(t: Dictionary) -> bool:
	return fmod(clock + float(t.phase), TRAP_CYCLE) < TRAP_UP

## Move with wall sliding (each axis on its own).
func _slide(p: Vector2, d: Vector2) -> Vector2:
	var nx := p.x + d.x
	var r := RADIUS * signf(d.x) if d.x != 0.0 else 0.0
	if not is_wall(int(nx + r), int(p.y - RADIUS)) and not is_wall(int(nx + r), int(p.y + RADIUS)):
		p.x = nx
	var ny := p.y + d.y
	r = RADIUS * signf(d.y) if d.y != 0.0 else 0.0
	if not is_wall(int(p.x - RADIUS), int(ny + r)) and not is_wall(int(p.x + RADIUS), int(ny + r)):
		p.y = ny
	return p

## The wand hits the nearest monster near the middle of the view, if no
## wall is in between. Other weapons: a wider cone (staff) or more monsters per shot
## (staff, crossbow), nearest first.
func _shoot(ev: Array) -> void:
	var w: Dictionary = WEAPONS[weapon]
	var f := dir()
	var targets: Array = []
	for m in monsters:
		var to: Vector2 = m.pos - pos
		var d := to.length()
		var along := to.dot(f)
		if along <= 0.05 or d > float(w.reach):
			continue
		var off := absf(to.cross(f))
		var big := 0.35 if is_boss(m) else 0.0
		var cone: float = float(w.cone) + d * 0.04
		if weapon == "staff":
			cone = 0.3 + d * 0.45      # a fan of embers: about 25 degrees either side
		if off > cone + big:
			continue
		if line_of_sight(pos, m.pos):
			targets.append([d, m])
	if targets.is_empty():
		return
	targets.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(int(w.hits), targets.size()):
		_hit(targets[k][1], int(w.dmg), ev)

func _hit(m: Dictionary, dmg: int, ev: Array) -> void:
	var ai: Dictionary = AI.get(m.kind, {})
	if ai.has("shield") and weapon != "crossbow" and m.awake and rng.randf() < float(ai.shield):
		m.hurt = 0.1
		ev.append("block")
		return
	m.hp -= dmg
	m.hurt = 0.25
	m.awake = true
	_spot(m.pos, m.kind, "kill" if m.hp <= 0 else "hit")
	if m.hp <= 0:
		monsters.erase(m)
		score += MONSTERS[m.kind].score
		kills += 1
		level_kills += 1
		ev.append("kill")
		if quest.get("kind", "") == "hunt" and m.kind == str(quest.target):
			_quest_add(ev)
		if ai.has("burst"):
			ev.append("burst")
			if pos.distance_to(m.pos) < float(ai.burst):
				_hurt(int(roundf(float(MONSTERS[m.kind].dmg) * DIFFS[diff].dmg)), ev)
		if is_same(m, boss):
			boss = null
			if sealed == "boss":
				sealed = ""
			bolts = []
			ev.append("boss_down")
	else:
		ev.append("hit_monster")

func _step_monsters(dt: float, ev: Array) -> void:
	var d: Dictionary = DIFFS[diff]
	var callers: Array = []
	var gone: Array = []
	for m in monsters:
		var ai: Dictionary = AI.get(m.kind, {})
		m.hurt = maxf(0.0, m.hurt - dt)
		m.bob += dt * 3.0
		m.cool = maxf(0.0, m.cool - dt)
		m.call = maxf(0.0, float(m.call) - dt)
		var to: Vector2 = pos - m.pos
		var dist := maxf(to.length(), 0.001)
		var ghost: bool = ai.get("ghost", false)
		if ai.has("burst"):
			# Spore caps never move: they go off when you come close.
			if dist < float(ai.burst):
				gone.append(m)
				ev.append("burst")
				_spot(m.pos, m.kind, "burst")
				_hurt(int(roundf(float(MONSTERS[m.kind].dmg) * d.dmg)), ev)
			continue
		if not m.awake:
			if ai.has("stone"):
				if dist < float(ai.stone):
					m.awake = true
					ev.append("wake")
				continue
			if dist < SEE and (ghost or line_of_sight(m.pos, pos)):
				m.awake = true
			else:
				continue
		# Specters see (and drift) through walls.
		var sees: bool = dist < SEE * 1.5 and (ghost or line_of_sight(m.pos, pos))
		var spd: float = MONSTERS[m.kind].speed * d.speed * (1.0 + 0.04 * (level - 1))
		var enraged: bool = m.kind == "abbot" and m.hp * 2 < boss_max
		if enraged:
			spd *= 1.4
		var want: float = ai.get("keep", 0.55)
		var back: float = ai.get("back", 0.0)
		var way: Vector2 = to / dist
		if m.kind == "bat":
			way = (way + Vector2(-way.y, way.x) * sin(m.bob * 2.5) * 0.9).normalized()
		if sees and dist > want:
			if ghost:
				m.pos = (m.pos + way * spd * dt).clamp(Vector2(0.6, 0.6), Vector2(size - 0.6, size - 0.6))
			else:
				m.pos = _slide(m.pos, way * spd * dt)
		elif sees and back > 0.0 and dist < back:
			m.pos = _slide(m.pos, -way * spd * 0.6 * dt)
		# Keep monsters from stacking on one another.
		for o in monsters:
			if not is_same(o, m) and (o.pos as Vector2).distance_to(m.pos) < 0.45:
				m.pos = _slide(m.pos, ((m.pos as Vector2) - o.pos).normalized() * 0.5 * dt)
		# Summoners call on their own clock.
		if ai.has("summon") and float(m.call) <= 0.0 and sees and dist < 9.0 and monsters.size() < MAX_MONSTERS:
			m.call = float(ai.summon[2]) / d.speed
			callers.append(m)
			ev.append("summon")
		if m.cool > 0.0:
			continue
		var reach := 1.05 if is_boss(m) else 0.75
		if MONSTERS[m.kind].dmg > 0 and dist < reach:
			m.cool = 0.7 if m.kind in ["rat", "bat"] else 0.9
			_hurt(int(roundf(float(MONSTERS[m.kind].dmg) * d.dmg)), ev)
		elif ai.has("shoot") and sees and dist < 9.0:
			m.cool = float(ai.shoot) / d.speed / (1.3 if enraged else 1.0)
			var n: int = int(ai.fan) + (2 if enraged else 0)
			for k in n:
				var a := (k - (n - 1) / 2.0) * 0.22
				var v := way.rotated(a)
				bolts.append({"pos": m.pos + v * 0.3, "vel": v * 4.2})
			ev.append("bolt")
		elif m.kind == "monk":
			m.cool = 0.5   # monks only call (above); keep their clock ticking
	for m in gone:
		monsters.erase(m)
	# Summoned monsters join after the loop (not while it walks the list).
	for caller in callers:
		var sm: Array = AI[caller.kind].summon
		for k in int(sm[1]):
			var p: Vector2 = caller.pos + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
			if is_wall(int(p.x), int(p.y)):
				p = caller.pos
			if is_wall(int(p.x), int(p.y)):
				continue   # a ghost boss inside a wall calls nothing
			_add_monster(str(sm[0]), p)
			monsters[monsters.size() - 1].awake = true

func _step_bolts(dt: float, ev: Array) -> void:
	var keep: Array = []
	for b in bolts:
		b.pos += b.vel * dt
		if is_wall(int(b.pos.x), int(b.pos.y)):
			continue
		if (b.pos as Vector2).distance_to(pos) < 0.32:
			_hurt(int(roundf(12 * DIFFS[diff].dmg)), ev)
			continue
		keep.append(b)
	bolts = keep

func _hurt(n: int, ev: Array) -> void:
	hp = maxi(0, hp - n)
	hurt_t = 0.35
	ev.append("hurt")

## After the pause following a death or the exit.
## Story: a death with lives left brings you back at the last lit shrine (or the floor's
## start) with full health; the monsters around it are driven off. The last exit = victory.
func next() -> void:
	if state == "won":
		if mode == "story" and level >= STORY.size():
			state = "victory"
			return
		level += 1
		hp = mini(MAX_HP, hp + 25)
		if chapter_start():
			lives = STORY_LIVES
		new_level()
	elif state == "dead":
		if mode == "story" and lives > 1:
			lives -= 1
			respawn()
		else:
			lives = 0
			state = "over"

## The Continue help: one more life, from the floor's start or its lit altar.
func revive() -> void:
	lives = 1
	respawn()

func respawn() -> void:
	pos = check_pos
	angle = check_angle
	hp = MAX_HP
	hurt_t = 0.0
	bolts = []
	var keep: Array = []
	for m in monsters:
		if is_boss(m) or (m.pos as Vector2).distance_to(pos) > 3.0:
			keep.append(m)
	monsters = keep
	state = "play"
