extends SceneTree

## Mini Golf 3D putt simulator (headless; no window, no saves touched):
##   godot --headless --fixed-fps 10 --path . --script res://tools/sim_mini_golf_3d.gd -- [c2] [hole ...] [trace]
## (c2 = course 2; a new course must pass it too)
## (--fixed-fps 10: 24 physics ticks a frame, so it runs many times faster than the clock.)
## For each hole (1-based; none = all) it putts straight from the tee at a spread of powers and
## small aim errors and prints where the ball ends up: holed, back at the tee (fell off / pond),
## or at rest. `trace` also prints the ball every 0.1 s (to see what a loop does to it); `bot` skips
## the tee putts and prints each putt of the test player.
## Then a greedy player (aim at the cup, or along the hole's waypoints) plays every hole: a hole
## it cannot finish in MAX strokes is printed as FAIL (a hole nobody can finish must not ship).

const World = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_world.gd")
const Engine3 = preload("res://scripts/games/mini_golf_3d/mini_golf_3d_engine.gd")

var world
var trace := false
var msgs: Array = []
var sunk_with := -1
var course := 0   # `c2` on the command line = course 2

func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	# `old` = the world script as it was before a change, saved by hand as tools/_old_mg3d_world.gd (to compare)
	world = load("res://tools/_old_mg3d_world.gd").new() if "old" in OS.get_cmdline_user_args() else World.new()
	world.set("bare", true)
	world.sunk = true   # until the first hole loads: with no hole the ball sits "in the cup" at the origin
	root.add_child(world)
	world.message.connect(func(t): msgs.append(t))
	world.holed.connect(func(s): sunk_with = s)
	_run.call_deferred()

func _settle(max_s: float) -> float:
	var t := 0.0
	var last_print := -1.0
	while t < max_s:
		await physics_frame
		t += 1.0 / 240.0
		if trace and t - last_print >= 0.1:
			last_print = t
			var p: Vector3 = world.ball.global_position
			var v: Vector3 = world.ball.linear_velocity
			print("      t=%.1f pos=(%.2f, %.2f, %.2f) v=(%.1f, %.1f, %.1f)" % [t, p.x, p.y, p.z, v.x, v.y, v.z])
		if world.sunk or (t > 0.4 and world.at_rest()) or not msgs.is_empty():
			break
	return t

func _putt(yaw: float, power: float) -> String:
	msgs.clear()
	sunk_with = -1
	world.putt(yaw, power)
	var t: float = await _settle(18.0)
	var p: Vector3 = world.ball.global_position
	var what := "rest"
	if world.sunk:
		what = "HOLED"
	elif not msgs.is_empty():
		what = "lost (%s)" % msgs[0]
	elif t >= 18.0:
		what = "still moving"
	return "%s at (%.2f, %.2f, %.2f) after %.1f s, %.2f m from the cup" % [what, p.x, p.y, p.z, t, Vector2(p.x - world.cup.x, p.z - world.cup.z).length()]

## The next point to aim at: the stop after the one the ball is nearest to (tee, the hole's
## waypoints, cup).
func _next_target(bp: Vector3) -> Vector3:
	var pts: Array = [world.tee]
	if world.get("way_pts") != null:
		pts.append_array(world.way_pts)
	pts.append(world.cup)
	var best := 0
	for k in pts.size():
		if Vector2(bp.x - pts[k].x, bp.z - pts[k].z).length() < Vector2(bp.x - pts[best].x, bp.z - pts[best].z).length():
			best = k
	# a tunnel's mouth is a stop the ball has to drop into: keep aiming at it until it has
	if world.get("spots") != null:
		for sp in world.spots:
			if sp.kind == "tunnel" and Vector2(pts[best].x - sp.a.x, pts[best].z - sp.a.z).length() < 0.3 and Vector2(bp.x - sp.a.x, bp.z - sp.a.z).length() > 0.2:
				return pts[best]
	return pts[mini(best + 1, pts.size() - 1)]

## A boost pad between the ball and the target: its near end (the pad does the rest), or null.
func _boost_ahead(bp: Vector3, target: Vector3):
	var pads: Array = world.boosts.duplicate()
	if world.get("loops") != null:
		for lp in world.loops:
			pads.append([lp.pad, lp.y])
	if world.get("spots") != null:
		for sp in world.spots:
			if sp.kind == "cannon":
				pads.append([sp.pad, sp.y])
	for bo in pads:
		var r: Rect2 = bo[0]
		var c := r.get_center()
		var a := Vector2(bp.x, bp.z)
		var b := Vector2(target.x, target.z)
		var u := (c - a).dot(b - a) / maxf((b - a).length_squared(), 0.001)
		if u > 0.0 and u < 1.0 and (a.lerp(b, u) - c).length() < 0.8 and absf(float(bo[1]) - (bp.y - 0.08)) < 0.3:
			return Vector3(c.x, bo[1], c.y)
	return null

func _run() -> void:
	var holes: Array = []
	for a in OS.get_cmdline_user_args():
		if a == "trace":
			trace = true
		elif a.begins_with("c") and a.substr(1).is_valid_int():
			course = int(a.substr(1)) - 1
		elif a.is_valid_int():
			holes.append(int(a) - 1)
	var total: int = Engine3.hole_count(course)
	if holes.is_empty():
		holes = range(total)
	var fails := 0
	for h in holes:
		var hd: Dictionary = Engine3.hole_at(h, course)
		print("HOLE %d %s (par %d)" % [h + 1, hd.name, hd.par])
		var bot_only := "bot" in OS.get_cmdline_user_args()   # skip the tee table, print each of the player's putts
		for power in ([] if bot_only else [0.6] if trace else [0.3, 0.5, 0.7, 0.85, 1.0]):
			for off in ([0.0, 0.03] if trace else [0.0, 0.04, -0.04]):
				world.load_hole(h, course)
				await _settle(0.5)
				var r: String = await _putt(world.tee_yaw + off, power)
				print("   tee putt power %.2f aim %+.2f: %s" % [power, off, r])
		# greedy player
		world.load_hole(h, course)
		await _settle(0.5)
		var n := 0
		seed(h * 77 + 5)
		while not world.sunk and n < 12:
			var bp: Vector3 = world.ball.global_position
			var target: Vector3 = _next_target(bp)
			var d := target - bp
			var dist := Vector2(d.x, d.z).length()
			var yaw := atan2(d.x, d.z)
			# a ball loses 0.32 m/s per metre rolled (the world's damping) and v2 = 2 g h on a climb;
			# arrive at the cup at about 1 m/s, at a waypoint nearly stopped
			var arrive := 1.0 if target == world.cup else 0.4
			var v0 := sqrt(pow(arrive + 0.32 * dist, 2.0) + 2.0 * 9.8 * maxf(0.0, d.y) * 2.3) + (0.3 if d.y > 0.1 else 0.0)   # measured: a climb costs more than the 1.4 a rolling ball's spin explains
			var power := clampf(v0 / world.MAX_POWER * randf_range(0.95, 1.05), 0.08, 1.0)
			yaw += randf_range(-0.012, 0.012)   # nobody aims perfectly
			var pad = _boost_ahead(bp, target)
			if pad != null:
				d = (pad as Vector3) - bp
				yaw = atan2(d.x, d.z)
				power = clampf((1.5 + 0.32 * Vector2(d.x, d.z).length()) / world.MAX_POWER, 0.15, 0.7)
			var r: String = await _putt(yaw, power)
			n += 1
			if trace or bot_only:
				print("   greedy %d: from (%.2f, %.2f) at (%.2f, %.2f) power %.2f -> %s" % [n, bp.x, bp.z, target.x, target.z, power, r])
		if world.sunk:
			print("   greedy player: holed in %d" % world.strokes)
		else:
			fails += 1
			print("   greedy player: FAIL, not holed in %d putts" % n)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
