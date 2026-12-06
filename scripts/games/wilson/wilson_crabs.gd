extends Node2D

## Beached: crabs scuttling on the sand by day (owner, 2026-12-02: "crabs ... for food!"). Plate pixels,
## inside the world's y-sorted node. Tap one: the castaway runs over and grabs it (pastime `grab_crab`,
## loot = a raw crab). Pure decoration for the engine: nothing here is saved; at night they sleep (none).
## Art: the owner's Hesperia rock crab (games/wilson/art/crab_0..6.png).

const D = preload("res://scripts/games/wilson/wilson_data.gd")
const MAX_DAY := 2
const SCALE := 0.24

var engine
var _frames: Array = []
var _crabs: Array = []     # {"s": Sprite2D, "vx": float, "wait": float, "x0", "x1", "t": float, "held": bool}
var _respawn := 4.0
var _done_before := 0   # engine.stats "pastime:grab_crab" when the castaway set off

func _ready() -> void:
	for i in 7:
		var p := "res://games/wilson/art/crab_%d.png" % i
		if ResourceLoader.exists(p):
			_frames.append(load(p))

func _process(dt: float) -> void:
	if _frames.is_empty() or engine == null:
		return
	var day: bool = engine.is_day()
	if not day:
		for c in _crabs:
			c.s.queue_free()
		_crabs.clear()
		return
	if held() and engine.queue.filter(func(q): return q.kind == "pastime" and q.target == "grab_crab").is_empty():
		release(int(engine.stats.get("pastime:grab_crab", 0)) > _done_before)
	_respawn -= dt
	if _respawn <= 0.0 and _crabs.size() < MAX_DAY:
		_spawn()
		_respawn = randf_range(25.0, 60.0)
	for c in _crabs:
		var s: Sprite2D = c.s
		if c.held:
			continue
		c.wait -= dt
		if c.wait > 0.0:
			s.texture = _frames[0]
			continue
		s.position.x += c.vx * dt
		c.t += dt
		s.texture = _frames[1 + int(c.t * 12.0) % (_frames.size() - 1)]
		if s.position.x < c.x0 or s.position.x > c.x1:
			s.position.x = clampf(s.position.x, c.x0, c.x1)
			c.vx = -c.vx
		if randf() < dt * 0.4:
			c.wait = randf_range(0.6, 2.5)
			if randf() < 0.5:
				c.vx = -c.vx

func _spawn() -> void:
	var lane: Dictionary = D.LANES[1 + randi() % 2]
	var y := float(lane.y) + randf_range(-6.0, 26.0)
	var s := Sprite2D.new()
	s.texture = _frames[0]
	s.scale = Vector2.ONE * SCALE
	s.offset = Vector2(0, -_frames[0].get_height() * 0.42)
	s.position = Vector2(randf_range(float(lane.x0) + 60.0, float(lane.x1) - 60.0), y)
	get_parent().add_child(s)   # the world's y-sorted node: crabs pass behind / in front of things
	_crabs.append({"s": s, "vx": randf_range(45.0, 80.0) * (1.0 if randf() < 0.5 else -1.0), "wait": 0.0,
		"x0": float(lane.x0), "x1": float(lane.x1), "t": 0.0, "held": false})

## The crab under a tap (plate pixels), or -1.
func hit(p: Vector2) -> int:
	for i in _crabs.size():
		var s: Sprite2D = _crabs[i].s
		if p.distance_to(s.position + Vector2(0, -16)) < 34.0:
			return i
	return -1

## Freezes the crab the castaway is going for; returns where to stand.
func hold(i: int) -> Vector2:
	_crabs[i].held = true
	_done_before = int(engine.stats.get("pastime:grab_crab", 0))
	return _crabs[i].s.position + Vector2(-34.0, 0)

## The grab finished (or was cancelled): the held crab is gone (caught) or runs again.
func release(caught: bool) -> void:
	for c in _crabs.duplicate():
		if c.held:
			if caught:
				c.s.queue_free()
				_crabs.erase(c)
			else:
				c.held = false

func held() -> bool:
	for c in _crabs:
		if c.held:
			return true
	return false
