extends RefCounted

## Bird Hop: tap to flap, glide through the gaps between the pillars. Each
## pillar passed scores a point; touching one (or the ground) ends the run.
## Pure simulation in a fixed 600×1000 field.

const FIELD := Vector2(600, 1000)
const GROUND := 900.0
const BIRD_X := 170.0
const BIRD_R := 22.0
const GRAVITY := 2300.0
const FLAP := -720.0
const PILLAR_W := 96.0
const SPACING := 330.0

var bird_y: float = 450.0
var vel: float = 0.0
var pillars: Array = []     # [{x: float, gap_y: float, gap: float, scored: bool, n: int}]
var made: int = 0           # pillars built so far (n of the next one)
var view_w: float = 0.0     # how much of the field the window shows (the game sets it): wide windows need more pillars
var score: int = 0
var dead: bool = false
var started: bool = false
var scroll: float = 0.0

func reset() -> void:
	bird_y = 450.0
	vel = 0.0
	pillars.clear()
	score = 0
	dead = false
	started = false
	scroll = 0.0
	made = 0
	_fill()

## At least four pillars, and always one beyond the window's edge (until 2026-12-24 always four: in a PC
## window they popped up in the middle of the screen).
func _fill() -> void:
	while pillars.size() < 4 or pillars.back().x < view_w + 20.0:
		pillars.append(_new_pillar(FIELD.x + 200.0 if pillars.is_empty() else pillars.back().x + SPACING))

## The gap narrows with the pillar's number: the same gaps as before 2026-12-24, when a pillar was built as the
## one four places ahead of it left the screen (score n - 3).
func _new_pillar(x: float) -> Dictionary:
	var gap: float = max(210.0, 280.0 - maxi(0, made - 3) * 3.0)
	made += 1
	return {"x": x, "gap_y": randf_range(170.0, GROUND - 170.0), "gap": gap, "scored": false, "n": made - 1}

## Continue after a crash (the help): back in the air, the pillars ahead opened up. Same score.
func revive() -> void:
	dead = false
	started = true
	bird_y = 450.0
	vel = 0.0
	for p in pillars:
		if p.x < BIRD_X + 400.0:
			p.gap_y = 450.0
			p.gap = maxf(float(p.gap), 520.0)

## The flight as plain numbers, for Resume.
func to_dict() -> Dictionary:
	return {"y": bird_y, "vel": vel, "score": score, "scroll": scroll, "made": made,
		"pillars": pillars.map(func(p): return [p.x, p.gap_y, p.gap, int(p.scored), p.n])}

## False (and a new flight) when the save makes no sense.
func from_dict(d: Dictionary) -> bool:
	reset()
	var ps: Variant = d.get("pillars")
	if not ps is Array or ps.size() < 2:
		return false
	var last := -INF
	for p in ps:
		if not (p is Array and p.size() == 5) or float(p[0]) <= last or float(p[2]) < 200.0:
			return false
		last = float(p[0])
	pillars.clear()
	for p in ps:
		pillars.append({"x": float(p[0]), "gap_y": float(p[1]), "gap": float(p[2]), "scored": bool(p[3]), "n": int(p[4])})
	made = maxi(int(d.get("made", 0)), int(pillars.back().n) + 1)
	score = maxi(0, int(d.get("score", 0)))
	scroll = float(d.get("scroll", 0.0))
	bird_y = clampf(float(d.get("y", 450.0)), BIRD_R, GROUND - BIRD_R - 1.0)
	vel = clampf(float(d.get("vel", 0.0)), -2000.0, 4000.0)
	started = true
	_fill()
	return true

func speed() -> float:
	return min(300.0 + score * 4.0, 440.0)

func flap() -> void:
	if dead:
		return
	started = true
	vel = FLAP

func step(delta: float) -> void:
	if dead:
		return
	scroll += speed() * delta
	if not started:
		# gentle bob before the first tap
		bird_y = 450.0 + sin(scroll / 60.0) * 10.0
		return
	vel += GRAVITY * delta
	bird_y += vel * delta
	if bird_y < BIRD_R:
		bird_y = BIRD_R
		vel = 0.0
	for p in pillars:
		p.x -= speed() * delta
		if not p.scored and p.x + PILLAR_W < BIRD_X:
			p.scored = true
			score += 1
	if pillars[0].x + PILLAR_W < -10.0:
		pillars.pop_front()
	_fill()
	if bird_y + BIRD_R >= GROUND:
		bird_y = GROUND - BIRD_R
		dead = true
		return
	for p in pillars:
		if BIRD_X + BIRD_R * 0.8 > p.x and BIRD_X - BIRD_R * 0.8 < p.x + PILLAR_W:
			if bird_y - BIRD_R * 0.8 < p.gap_y - p.gap / 2.0 or bird_y + BIRD_R * 0.8 > p.gap_y + p.gap / 2.0:
				dead = true
				return
