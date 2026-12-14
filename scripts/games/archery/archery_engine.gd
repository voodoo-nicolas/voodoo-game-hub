extends RefCounted

## Pure game logic for Archery Master -- no Nodes, no UI, headless-testable.
## Target space: the board's centre is (0,0), its outer ring has radius 1.0, x right, y down.
## Ten rings of 0.1 each: 10 points in the middle, 1 on the outer edge, 0 = miss the rings.
##
## Modes (owner 2026-12-05, "do it all"):
##   "duel"  six arrows each, the line moves back each pair of ends (DIST_PLAN), most points wins.
##   "bingo" each player has a 3x3 card of the scores 2..10; a hit marks its score on your own
##           card; first full line (row, column, diagonal) wins; BINGO_ARROWS each, then most marks.
##   "rush"  one player, against the clock (the game runs the clock): every hit scores, the line
##           moves back as time runs, a small moving bonus target crosses above the board.
## Distance: the wind pushes harder the further the arrow flies (drift grows with distance).
## Gold = 9 or 10 (the two gold rings); a gold streak counts golds in a row per player.

const ARROWS := 6            # per player per duel
const RING_W := 0.1
const WIND_MAX := 5.0
const WIND_PUSH := 0.035     # target radii of sideways drift per wind unit at 30 m
const LEVEL_SIGMA := [0.42, 0.26, 0.13]   # CPU aim error (target radii): Easy, Normal, Hard
const LEVEL_WIND_READ := [0.35, 0.75, 0.97]  # how much of the wind the CPU compensates
## Distances in metres. Duel: arrow n of each player shoots from DIST_PLAN[n]; sudden death at 70.
const DISTANCES := [18, 30, 50, 70]
const DIST_PLAN := [18, 30, 30, 50, 50, 70]
const DIST_BASE := 30.0
const GOLD := 9
const BINGO_ARROWS := 15
const BINGO_LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
## Rush bonus target: above the board, sliding left-right (target units).
const BONUS_Y := -2.3
const BONUS_R := 0.42
const BONUS_PTS := 15
const BONUS_SWING := 1.7

var rng := RandomNumberGenerator.new()
var mode := "duel"
var score := [0, 0]
var shots := [[], []]        # per player: Array of {pos: Vector2, pts: int}
var turn: int = 0            # 0 or 1
var wind: float = 0.0        # signed: + pushes right
var dist: int = 30           # metres to the target for the next arrow
var wind_k := 1.0            # the shooter's bow: share of the wind's push it takes (1 = all)
var sudden: bool = false     # shoot-off after a tie
var sudden_round: int = 0
var winner: int = -1         # 0, 1, or 2 = draw, -1 = running
var over := false
var streak := [0, 0]         # golds in a row
var best_streak := [0, 0]
var cards := [[], []]        # bingo: 9 scores per player
var marks := [[], []]        # bingo: 9 bools per player
var bingo_line := []         # the winning line's cells
var rush_time := 0.0         # rush: seconds played (the game advances it)
var bonus_hits := 0

func reset(seed_value: int = 0, p_mode: String = "duel") -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	mode = p_mode
	score = [0, 0]
	shots = [[], []]
	turn = 0
	sudden = false
	sudden_round = 0
	winner = -1
	over = false
	streak = [0, 0]
	best_streak = [0, 0]
	bingo_line = []
	rush_time = 0.0
	bonus_hits = 0
	wind_k = 1.0
	cards = [_new_card(), _new_card()]
	marks = [[], []]
	for p in 2:
		for i in 9:
			marks[p].append(false)
	_set_dist()
	new_wind()

func _new_card() -> Array:
	var c := [2, 3, 4, 5, 6, 7, 8, 9, 10]
	for i in range(c.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = c[i]
		c[i] = c[j]
		c[j] = t
	return c

func new_wind() -> void:
	wind = snappedf(rng.randf_range(-WIND_MAX, WIND_MAX), 0.1)

func _set_dist() -> void:
	match mode:
		"duel":
			var n: int = shots[turn].size()
			dist = 70 if sudden else int(DIST_PLAN[mini(n, DIST_PLAN.size() - 1)])
		"bingo":
			dist = 30
		"rush":
			dist = rush_dist(rush_time)

## Rush: the line moves back every 15 seconds.
static func rush_dist(t: float) -> int:
	return int(DISTANCES[clampi(int(t / 15.0), 0, DISTANCES.size() - 1)])

static func points_at(p: Vector2) -> int:
	var d := p.length()
	if d >= 1.0:
		return 0
	return 10 - int(d / RING_W)

## The drift for this arrow: grows with distance, eased by the shooter's bow.
func drift() -> Vector2:
	return Vector2(wind * WIND_PUSH * (dist / DIST_BASE) * wind_k, 0.0)

## Where the arrow lands for a given aim point (wind blows it sideways).
func landing(aim: Vector2) -> Vector2:
	return aim + drift()

## Rush bonus target's centre at time t (seconds into the rush); none before 10 s.
static func bonus_at(t: float) -> Vector2:
	var sp := 0.9 + 0.5 * clampf((t - 10.0) / 50.0, 0.0, 1.0)
	return Vector2(sin((t - 10.0) * sp) * BONUS_SWING, BONUS_Y)

static func bonus_live(t: float) -> bool:
	return t >= 10.0

## Fire the current player's arrow. `land_t` (rush) = the rush clock when the arrow lands.
## Returns {pos, pts, player, gold, streak, bonus, mark (bingo cell or -1)}.
func shoot(aim: Vector2, land_t: float = -1.0) -> Dictionary:
	var pos := landing(aim)
	var pts := points_at(pos)
	var bonus := false
	if mode == "rush" and land_t >= 0.0 and bonus_live(land_t) and pos.distance_to(bonus_at(land_t)) < BONUS_R:
		pts = BONUS_PTS
		bonus = true
		bonus_hits += 1
	var who := turn
	shots[who].append({"pos": pos, "pts": pts})
	var gold := pts >= GOLD
	if gold:
		streak[who] += 1
		best_streak[who] = maxi(best_streak[who], streak[who])
	else:
		streak[who] = 0
	var mark := -1
	if mode == "bingo":
		var cell: int = cards[who].find(pts)
		if cell >= 0 and not marks[who][cell]:
			marks[who][cell] = true
			mark = cell
			score[who] += 1
	else:
		score[who] += pts
	var res := {"pos": pos, "pts": pts, "player": who, "gold": gold, "streak": streak[who], "bonus": bonus, "mark": mark}
	_advance()
	return res

func arrows_left(p: int) -> int:
	match mode:
		"bingo":
			return BINGO_ARROWS - shots[p].size()
		"rush":
			return -1
	return ARROWS + sudden_round - shots[p].size()

func _advance() -> void:
	match mode:
		"rush":
			_set_dist()
			new_wind()
			return
		"bingo":
			var line := bingo_line_of(turn)
			if not line.is_empty():
				bingo_line = line
				winner = turn
				over = true
				return
			turn = 1 - turn
			if shots[0].size() >= BINGO_ARROWS and shots[1].size() >= BINGO_ARROWS:
				winner = 2 if score[0] == score[1] else (0 if score[0] > score[1] else 1)
				over = true
			else:
				new_wind()
			return
	# Duel: players alternate 0,1,0,1... Regulation ends when both fired ARROWS.
	var a: int = shots[0].size()
	var b: int = shots[1].size()
	var per: int = ARROWS + sudden_round
	turn = 1 - turn
	if a >= per and b >= per:
		_finish_round()
	else:
		new_wind()
	_set_dist()

func _finish_round() -> void:
	if score[0] != score[1]:
		winner = 0 if score[0] > score[1] else 1
		over = true
	elif sudden_round >= 3:
		winner = 2
		over = true
	else:
		sudden = true
		sudden_round += 1
		turn = 0
		new_wind()

## Rush: the clock ran out.
func finish_rush() -> void:
	over = true
	winner = 0

## Rush: advance the clock (the line moves back as it runs).
func rush_tick(dt: float) -> void:
	rush_time += dt
	_set_dist()

func bingo_line_of(p: int) -> Array:
	for line in BINGO_LINES:
		if marks[p][line[0]] and marks[p][line[1]] and marks[p][line[2]]:
			return line
	return []

## Bingo: the score a player most wants next (the unmarked cell on their fullest open line).
func bingo_want(p: int) -> int:
	var best := -1
	var best_n := -1
	for line in BINGO_LINES:
		var n := 0
		var open := -1
		for c in line:
			if marks[p][c]:
				n += 1
			elif open < 0 or abs(int(cards[p][c]) - 8) < abs(int(cards[p][open]) - 8):
				open = c   # an easier score (near 8) first
		if open >= 0 and n > best_n:
			best_n = n
			best = open
	return int(cards[p][best]) if best >= 0 else 10

## The aim point that lands in the middle of ring `pts` (10 = centre) on a random side.
func ring_point(pts: int) -> Vector2:
	if pts >= 10:
		return Vector2.ZERO
	var d := (10 - pts + 0.5) * RING_W
	var a := rng.randf_range(-PI, PI)
	return Vector2(cos(a), sin(a)) * d

## Save / resume (2026-12-14): the whole match as plain JSON values (Vector2 -> [x, y]).
func to_dict() -> Dictionary:
	var sh := [[], []]
	for p in 2:
		for s in shots[p]:
			sh[p].append({"x": (s["pos"] as Vector2).x, "y": (s["pos"] as Vector2).y, "pts": int(s["pts"])})
	return {"mode": mode, "score": score.duplicate(), "shots": sh, "turn": turn, "wind": wind, "dist": dist,
		"sudden": sudden, "sudden_round": sudden_round, "streak": streak.duplicate(), "best_streak": best_streak.duplicate(),
		"cards": cards.duplicate(true), "marks": marks.duplicate(true), "rush_time": rush_time, "bonus_hits": bonus_hits}

## Restores a match saved by to_dict(); false (nothing changed) if the data is unusable or the match was over.
func from_dict(d: Dictionary) -> bool:
	if not d.has("shots") or not d.has("score") or str(d.get("mode", "")) not in ["duel", "bingo", "rush"]:
		return false
	var sh: Array = d["shots"]
	if sh.size() != 2:
		return false
	reset(0, str(d["mode"]))
	for p in 2:
		for s in sh[p]:
			shots[p].append({"pos": Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))), "pts": int(s.get("pts", 0))})
		score[p] = int(d["score"][p])
		streak[p] = int(d.get("streak", [0, 0])[p])
		best_streak[p] = int(d.get("best_streak", [0, 0])[p])
	turn = clampi(int(d.get("turn", 0)), 0, 1)
	wind = float(d.get("wind", 0.0))
	sudden = bool(d.get("sudden", false))
	sudden_round = int(d.get("sudden_round", 0))
	rush_time = float(d.get("rush_time", 0.0))
	bonus_hits = int(d.get("bonus_hits", 0))
	var c: Array = d.get("cards", [])
	var m: Array = d.get("marks", [])
	if c.size() == 2 and m.size() == 2 and (c[0] as Array).size() == 9 and (m[0] as Array).size() == 9:
		for p in 2:
			cards[p] = []
			marks[p] = []
			for i in 9:
				cards[p].append(int(c[p][i]))
				marks[p].append(bool(m[p][i]))
	_set_dist()
	return true

## CPU aim for this turn (it knows the wind, reads it imperfectly, and shakes by level).
## Bingo: it aims for the ring it needs, with a little less shake (a ring is a bigger target).
func cpu_aim(level: int) -> Vector2:
	level = clampi(level, 0, 2)
	var sigma: float = LEVEL_SIGMA[level]
	var read: float = LEVEL_WIND_READ[level] + rng.randf_range(-0.05, 0.05)
	var goal := Vector2.ZERO
	if mode == "bingo":
		goal = ring_point(bingo_want(turn))
		sigma *= 0.6
	var aim := goal - drift() * read
	aim += Vector2(rng.randfn(0.0, sigma), rng.randfn(0.0, sigma))
	return aim
