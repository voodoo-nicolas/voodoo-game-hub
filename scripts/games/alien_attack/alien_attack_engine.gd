extends RefCounted

## Alien Attack: a marching grid of aliens edges down the screen, dropping
## bombs. Your cannon fires automatically; slide to aim. Clear a wave to face
## a faster one. Three lives; game over if the aliens reach the bottom.
## Four shields stand between you and them; shots and bombs chip them away.
## Pure simulation in a fixed 1000×600 (landscape) field.

const FIELD := Vector2(1000, 600)
const SHIP_Y := 560.0
const SHIP_W := 60.0
const ROWS := 5
const COLS := 11
const ALIEN := Vector2(44, 30)
const GAP := Vector2(22, 14)
const FIRE_EVERY := 0.42
const SHOT_SPEED := 800.0
const BOMB_SPEED := 240.0
## Shields: SHIELDS bunkers of SHIELD_COLS x SHIELD_ROWS blocks; each block
## takes SHIELD_HP hits. The bottom middle is open, like an arch.
const SHIELDS := 4
const SHIELD_COLS := 8
const SHIELD_ROWS := 5
const SHIELD_BLOCK := Vector2(10, 9)
const SHIELD_Y := 450.0
const SHIELD_HP := 2

var ship_x: float = 300.0
var aliens: Array = []      # [{pos: Vector2, row: int, alive: bool}]
var shots: Array = []       # Vector2
var bombs: Array = []       # Vector2
var dir: float = 1.0
var march_offset := Vector2.ZERO
var fire_cool: float = 0.0
var bomb_cool: float = 1.5
var lives: int = 3
var score: int = 0
var wave: int = 1
var hit_flash: float = 0.0
var over: bool = false
## Shield blocks: [{rect: Rect2, hp: int}]; rebuilt every wave.
var shield_blocks: Array = []
var killed: Array = []      # aliens shot in the last step, for the looks: [centre, row]

func reset() -> void:
	lives = 3
	score = 0
	wave = 1
	over = false
	hit_flash = 0.0
	_new_wave()

## Continue after game over (the help): three lives, the same wave with the aliens left in it, back at the top.
## The shields stay as they are.
func revive() -> void:
	lives = 3
	over = false
	shots.clear()
	bombs.clear()
	dir = 1.0
	march_offset = Vector2(0, min(wave - 1, 4) * 12.0)
	hit_flash = 2.0

## The game as plain numbers, for Resume. An alien is saved by its place in the grid.
func to_dict() -> Dictionary:
	var alive: Array = []
	for i in aliens.size():
		if aliens[i].alive:
			alive.append(i)
	return {"x": ship_x, "lives": lives, "score": score, "wave": wave, "alive": alive, "dir": dir,
		"march": [march_offset.x, march_offset.y], "fire": fire_cool, "bomb": bomb_cool, "flash": hit_flash,
		"shots": shots.map(func(p): return [p.x, p.y]), "bombs": bombs.map(func(p): return [p.x, p.y]),
		"shields": shield_blocks.map(func(b): return [b.rect.position.x, b.rect.position.y, b.hp])}

## False (and a new game) when the save makes no sense.
func from_dict(d: Dictionary) -> bool:
	reset()
	if not (_points(d.get("shots"), 2) and _points(d.get("bombs"), 2) and _points(d.get("shields"), 3) and _points([d.get("march")], 2)) or not d.get("alive") is Array:
		return false
	var alive := {}
	for i in d.alive:
		if not (i is float or i is int) or int(i) < 0 or int(i) >= aliens.size():
			return false
		alive[int(i)] = true
	if alive.is_empty() or int(d.get("lives", 0)) < 1 or int(d.get("wave", 0)) < 1:
		return false
	lives = int(d.lives)
	wave = int(d.wave)
	score = maxi(0, int(d.get("score", 0)))
	for i in aliens.size():
		aliens[i].alive = alive.has(i)
	dir = 1.0 if float(d.get("dir", 1.0)) > 0.0 else -1.0
	march_offset = Vector2(d.march[0], d.march[1])
	set_ship(float(d.get("x", 300.0)))
	fire_cool = clampf(float(d.get("fire", 0.0)), 0.0, FIRE_EVERY)
	bomb_cool = clampf(float(d.get("bomb", 1.5)), 0.0, 3.0)
	hit_flash = clampf(float(d.get("flash", 0.0)), 0.0, 2.0)
	for p in d.shots:
		shots.append(Vector2(p[0], p[1]))
	for p in d.bombs:
		bombs.append(Vector2(p[0], p[1]))
	var hp := {}
	for b in d.shields:
		hp[Vector2i(roundi(b[0]), roundi(b[1]))] = clampi(int(b[2]), 1, SHIELD_HP)
	var kept: Array = []
	for b in shield_blocks:
		var k := Vector2i(b.rect.position.round())
		if hp.has(k):
			b.hp = hp[k]
			kept.append(b)
	shield_blocks = kept
	return true

## A list of n-number lists.
static func _points(a: Variant, n: int) -> bool:
	if not a is Array:
		return false
	for p in a:
		if not (p is Array and p.size() == n and p.all(func(v): return v is float or v is int)):
			return false
	return true

func _new_wave() -> void:
	aliens.clear()
	shots.clear()
	bombs.clear()
	dir = 1.0
	march_offset = Vector2(0, min(wave - 1, 4) * 12.0)
	var width := COLS * ALIEN.x + (COLS - 1) * GAP.x
	var x0 := (FIELD.x - width) / 2.0
	for r in ROWS:
		for c in COLS:
			aliens.append({"pos": Vector2(x0 + c * (ALIEN.x + GAP.x), 50 + r * (ALIEN.y + GAP.y)), "row": r, "alive": true})
	_build_shields()

func _build_shields() -> void:
	shield_blocks.clear()
	var w := SHIELD_COLS * SHIELD_BLOCK.x
	var spacing := FIELD.x / SHIELDS
	for s in SHIELDS:
		var x0 := spacing * (s + 0.5) - w / 2.0
		for r in SHIELD_ROWS:
			for c in SHIELD_COLS:
				# rounded top corners, open arch at the bottom middle
				if r == 0 and (c == 0 or c == SHIELD_COLS - 1):
					continue
				if r >= SHIELD_ROWS - 2 and c >= 3 and c <= 4:
					continue
				shield_blocks.append({"rect": Rect2(Vector2(x0 + c * SHIELD_BLOCK.x, SHIELD_Y + r * SHIELD_BLOCK.y), SHIELD_BLOCK), "hp": SHIELD_HP})

## Damages the first shield block containing p; true if one absorbed it.
func _hit_shield(p: Vector2) -> bool:
	for i in shield_blocks.size():
		var b: Dictionary = shield_blocks[i]
		if b.rect.grow(1.5).has_point(p):
			b.hp -= 1
			if b.hp <= 0:
				shield_blocks.remove_at(i)
			return true
	return false

func alive_count() -> int:
	var n := 0
	for a in aliens:
		if a.alive:
			n += 1
	return n

func alien_rect(a: Dictionary) -> Rect2:
	return Rect2(a.pos + march_offset, ALIEN)

func set_ship(x: float) -> void:
	ship_x = clamp(x, SHIP_W / 2.0, FIELD.x - SHIP_W / 2.0)

## Gentler than before (players found it too hard): a slower start, slower
## growth per wave, and less of a rush as the grid thins out.
func march_speed() -> float:
	var left := float(alive_count()) / (ROWS * COLS)
	return (24.0 + 10.0 * wave) * (1.0 + (1.0 - left) * 1.6)

## Returns "", "hit", "wave" or "over".
func step(delta: float) -> String:
	if over:
		return ""
	var event := ""
	killed.clear()
	hit_flash = max(0.0, hit_flash - delta)
	# march sideways, drop a row at the edges
	march_offset.x += dir * march_speed() * delta
	var lo := INF
	var hi := -INF
	var bottom := 0.0
	for a in aliens:
		if a.alive:
			var r := alien_rect(a)
			lo = min(lo, r.position.x)
			hi = max(hi, r.end.x)
			bottom = max(bottom, r.end.y)
	if hi > FIELD.x - 8 and dir > 0 or lo < 8 and dir < 0:
		dir = -dir
		march_offset.y += 16.0
	if bottom >= SHIP_Y - 10:
		over = true
		return "over"
	# aliens marching through a shield wipe out what they touch
	if bottom >= SHIELD_Y:
		for a in aliens:
			if a.alive:
				var ar := alien_rect(a)
				for i in range(shield_blocks.size() - 1, -1, -1):
					if ar.intersects(shield_blocks[i].rect):
						shield_blocks.remove_at(i)
	# your cannon
	fire_cool -= delta
	if fire_cool <= 0.0:
		fire_cool = FIRE_EVERY
		shots.append(Vector2(ship_x, SHIP_Y - 20))
	for i in range(shots.size() - 1, -1, -1):
		shots[i].y -= SHOT_SPEED * delta
		# The cannon fires by itself, so its shots pass through the shields --
		# otherwise standing behind one would shoot it to pieces.
		var hit := false
		for a in aliens:
			if a.alive and alien_rect(a).grow(2).has_point(shots[i]):
				a.alive = false
				score += (ROWS - a.row) * 10
				killed.append([alien_rect(a).get_center(), a.row])
				hit = true
				break
		if hit or shots[i].y < 0:
			shots.remove_at(i)
	# alien bombs from the lowest alien in a random column
	bomb_cool -= delta
	if bomb_cool <= 0.0:
		bomb_cool = max(0.5, 1.7 - wave * 0.1) * randf_range(0.6, 1.4)
		var shooters: Array = []
		for a in aliens:
			if a.alive:
				shooters.append(a)
		if not shooters.is_empty():
			var s: Dictionary = shooters[randi() % shooters.size()]
			var r := alien_rect(s)
			bombs.append(Vector2(r.get_center().x, r.end.y))
	for i in range(bombs.size() - 1, -1, -1):
		bombs[i].y += BOMB_SPEED * (1.0 + wave * 0.04) * delta
		if _hit_shield(bombs[i]):
			bombs.remove_at(i)
			continue
		if bombs[i].y >= SHIP_Y - 14 and bombs[i].y <= SHIP_Y + 14 and abs(bombs[i].x - ship_x) < SHIP_W / 2.0 and hit_flash <= 0.0:
			bombs.remove_at(i)
			lives -= 1
			hit_flash = 1.2
			event = "hit"
			if lives <= 0:
				over = true
				return "over"
		elif bombs[i].y > FIELD.y:
			bombs.remove_at(i)
	if alive_count() == 0:
		wave += 1
		_new_wave()
		return "wave"
	return event
