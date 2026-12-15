extends RefCounted
## Beached 2: what she cannot walk through (owner 2026-12-15: "the palm trees arent real obstacles. the big rock
## isnt an obstacle. i can walk right thru it"). Circles on the island plate (island units, 60 = 1 m), filled by
## the World as it places palms, trees, rocks and the cliffs of the cave rock. Tap-walking steers round them
## (`steer`), the stick slides along them (`push_out`), and a spot inside one is moved to its edge (`outside`).

const BODY := 18.0        # her own half-width (0.3 m): circles are grown by this much

static var circles: Array = []      # [Vector2 centre, float radius] (radius already includes BODY)

static func clear() -> void:
	circles.clear()

static func add(c: Vector2, r: float) -> void:
	circles.append([c, r + BODY])

## True when `p` is inside one of them.
static func blocked(p: Vector2) -> bool:
	for s in circles:
		if p.distance_to(s[0]) < float(s[1]):
			return true
	return false

## `p` moved out of every circle it is in (to the nearest edge).
static func push_out(p: Vector2) -> Vector2:
	var q := p
	for _pass in 3:      # overlapping circles: a few passes settle it
		var moved := false
		for s in circles:
			var c: Vector2 = s[0]
			var r: float = s[1]
			var d := q - c
			if d.length() < r:
				q = c + (d.normalized() if d.length() > 0.01 else Vector2(0, 1)) * (r + 0.5)
				moved = true
		if not moved:
			break
	return q

## A target inside a circle moves to the circle's edge on the side `from` comes from.
static func outside(target: Vector2, from: Vector2) -> Vector2:
	var q := target
	for s in circles:
		var c: Vector2 = s[0]
		var r: float = s[1]
		if q.distance_to(c) < r:
			var d := from - c
			q = c + (d.normalized() if d.length() > 0.01 else Vector2(0, 1)) * (r + 1.0)
	return q

## The way to head from `pos` to `target`: straight, or past the edge of the first circle in the way.
static func steer(pos: Vector2, target: Vector2) -> Vector2:
	var to := target - pos
	var dist := to.length()
	if dist < 0.01:
		return Vector2.ZERO
	var d := to / dist
	var best_along := INF
	var out := d
	for s in circles:
		var c: Vector2 = s[0]
		var r: float = s[1] + 2.0
		var to_c := c - pos
		var along := to_c.dot(d)
		if along <= 0.0 or along > dist + r or along >= best_along:
			continue
		if (to_c - d * along).length() >= r:
			continue      # the straight line passes clear
		var cd := to_c.length()
		var ang := PI / 2.0 if cd <= r else asin(clampf(r / cd, 0.0, 1.0))      # touching: walk along the edge
		var a := to_c.normalized().rotated(ang)
		var b := to_c.normalized().rotated(-ang)
		best_along = along
		out = a if a.dot(d) >= b.dot(d) else b
	return out
