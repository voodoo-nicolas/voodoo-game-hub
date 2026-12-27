extends Node2D

## A small flock of birds on the ground outside (pigeons at dusk, crows at dawn). They peck and
## hop around inside their area and all take off together when Nash comes close (or a shot goes
## off), flying away over the roofs. Pure decoration: no collision, no story effect. last_shift2_view.gd draws them.
##
## Room data (in "props", kind "birds", solid false): {"id", "rect": Rect2i area in tiles,
##   "count": int}. The world passes `dawn` so the flock is crows instead of pigeons.

const SCARE_RANGE := 75.0
const FLY_SPEED := 190.0

var world: Node = null
var nash: Node2D = null
var area := Rect2()
var crows := false
var flying := false
var _birds: Array = []      # {p: Vector2, hop: Vector2, t: float, flip: float, peck: float, v: Vector2, h: metres up}
var _t := 0.0

func setup(data: Dictionary, world_node: Node, nash_node: Node2D, dawn: bool) -> void:
	world = world_node
	nash = nash_node
	crows = dawn
	var r: Rect2i = data.rect
	area = Rect2(Vector2(r.position * 32), Vector2(r.size * 32))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(data.id)
	for i in int(data.get("count", 5)):
		_birds.append({
			"p": area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y),
			"hop": Vector2.ZERO, "t": rng.randf() * 3.0, "flip": 1.0 if rng.randf() < 0.5 else -1.0,
			"peck": 0.0, "v": Vector2.ZERO, "h": 0.0})
	z_index = int(area.position.y + area.size.y * 0.5)

## Everyone up! (Nash too close, or a loud noise.)
func scare(from: Vector2) -> void:
	if flying:
		return
	flying = true
	z_index = 2500
	for b in _birds:
		var away: Vector2 = (b.p - from).normalized()
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		b.v = (away + Vector2(0, -0.9) + Vector2(randf_range(-0.3, 0.3), 0)).normalized() * FLY_SPEED * randf_range(0.8, 1.2)
		b.flip = signf(b.v.x) if b.v.x != 0.0 else 1.0
	if world != null and world.has_method("on_birds_scared"):
		world.on_birds_scared(self)

func _process(delta: float) -> void:
	_t += delta
	if not flying and nash != null and nash.visible:
		for b in _birds:
			if b.p.distance_to(nash.position) < SCARE_RANGE:
				scare(nash.position)
				break
	for b in _birds:
		if flying:
			b.v *= 1.0 + delta * 0.6        # speeding up as they climb
			b.p += b.v * delta
			b.h += (2.2 + b.h * 0.5) * delta
			continue
		# on the ground: peck now and then, hop to a new spot now and then
		b.t -= delta
		b.peck = maxf(0.0, b.peck - delta)
		if b.t <= 0.0:
			b.t = randf_range(0.8, 2.6)
			if randf() < 0.55:
				b.peck = 0.35
			else:
				var to: Vector2 = b.p + Vector2(randf_range(-28, 28), randf_range(-14, 14))
				to.x = clampf(to.x, area.position.x, area.end.x)
				to.y = clampf(to.y, area.position.y, area.end.y)
				b.hop = to - b.p
				b.flip = signf(b.hop.x) if absf(b.hop.x) > 1.0 else b.flip
		if b.hop.length() > 0.5:
			var step: Vector2 = b.hop.limit_length(60.0 * delta)
			b.p += step
			b.hop -= step
	if flying and _t > 0.0:
		var gone := true
		for b in _birds:
			if b.p.y > -200.0:
				gone = false
		if gone:
			queue_free()
