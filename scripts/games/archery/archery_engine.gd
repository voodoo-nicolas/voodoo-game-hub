extends RefCounted

## Pure game logic for Archery Master -- no Nodes, no UI, headless-testable.
## Target space: the board's centre is (0,0), its outer ring has radius 1.0, x right, y down.
## Ten rings of 0.1 each: 10 points in the middle, 1 on the outer edge, 0 = miss the rings.

const ARROWS := 6            # per player per match
const RING_W := 0.1
const WIND_MAX := 5.0
const WIND_PUSH := 0.035     # target radii of sideways drift per wind unit
const LEVEL_SIGMA := [0.42, 0.26, 0.13]   # CPU aim error (target radii): Easy, Normal, Hard
const LEVEL_WIND_READ := [0.35, 0.75, 0.97]  # how much of the wind the CPU compensates

var rng := RandomNumberGenerator.new()
var score := [0, 0]
var shots := [[], []]        # per player: Array of {pos: Vector2, pts: int}
var turn: int = 0            # 0 or 1
var wind: float = 0.0        # signed: + pushes right
var sudden: bool = false     # shoot-off after a tie
var sudden_round: int = 0
var winner: int = -1         # 0, 1, or 2 = draw, -1 = running
var over := false

func reset(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	score = [0, 0]
	shots = [[], []]
	turn = 0
	sudden = false
	sudden_round = 0
	winner = -1
	over = false
	new_wind()

func new_wind() -> void:
	wind = snappedf(rng.randf_range(-WIND_MAX, WIND_MAX), 0.1)

static func points_at(p: Vector2) -> int:
	var d := p.length()
	if d >= 1.0:
		return 0
	return 10 - int(d / RING_W)

func drift() -> Vector2:
	return Vector2(wind * WIND_PUSH, 0.0)

## Where the arrow lands for a given aim point (wind blows it sideways).
func landing(aim: Vector2) -> Vector2:
	return aim + drift()

## Fire the current player's arrow. Returns {pos, pts, player}.
func shoot(aim: Vector2) -> Dictionary:
	var pos := landing(aim)
	var pts := points_at(pos)
	var who := turn
	shots[who].append({"pos": pos, "pts": pts})
	score[who] += pts
	var res := {"pos": pos, "pts": pts, "player": who}
	_advance()
	return res

func arrows_left(p: int) -> int:
	return ARROWS + sudden_round - shots[p].size()

func _advance() -> void:
	# Players alternate: 0,1,0,1... Regulation ends when both fired ARROWS.
	var a: int = shots[0].size()
	var b: int = shots[1].size()
	var per: int = ARROWS + sudden_round
	if turn == 0:
		turn = 1
	else:
		turn = 0
	if a >= per and b >= per:
		_finish_round()
	else:
		new_wind()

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

## CPU aim for this turn (it knows the wind, reads it imperfectly, and shakes by level).
func cpu_aim(level: int) -> Vector2:
	level = clampi(level, 0, 2)
	var sigma: float = LEVEL_SIGMA[level]
	var read: float = LEVEL_WIND_READ[level] + rng.randf_range(-0.05, 0.05)
	var aim := -drift() * read
	aim += Vector2(rng.randfn(0.0, sigma), rng.randfn(0.0, sigma))
	return aim
