extends SceneTree
## Ball Climb rules test, no pictures: every wall line closes and bends right, then a bot climbs levels.
##   python tools/hub.py lock-run ... or: godot --headless --path . --script res://tools/test_ball_climb.gd -- <from> <to> [step]
## Prints one line a level that fails and "CLIMB OK" / "CLIMB FAIL n".
const Climb = preload("res://scripts/games/bouncy_ball/bouncy_ball_climb.gd")
const Path = preload("res://scripts/games/bouncy_ball/bouncy_ball_path.gd")
const Places = preload("res://scripts/games/bouncy_ball/bouncy_ball_places.gd")
var a_trace := 0
const DT := 1.0 / 60.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var fails := 0
	if a.size() > 3:
		a_trace = int(a[3])
	for k in Path.SHAPES:
		var p = Path.make(k)
		if p.closed:
			var gap: float = p._p[0].distance_to(p._p[p._p.size() - 1])
			if gap > 0.05:
				fails += 1
				print("path ", k, " does not close: ", gap)
		var step: float = p.pos(1.0).distance_to(p.pos(1.5))
		if absf(step - 0.5) > 0.03:
			fails += 1
			print("path ", k, " step ", step)
		print("path ", k, " length ", snappedf(p.length, 0.01))
	var t0 := Time.get_ticks_msec()
	var worst := 0
	for lv in range(int(a[0]), int(a[1]) + 1, int(a[2]) if a.size() > 2 else 1):
		var r := climb_level(lv)
		if not r.won:
			fails += 1
			print("LEVEL ", lv, " ", Places.of(lv).name, " stuck at step ", r.at, " of ", r.of, " kind ", r.kind, " hurts ", r.hurts)
		else:
			worst = maxi(worst, r.hurts)
			print("level %d %s: %.0f s, %d hurts, %d m, %d drops, %d saws, v %.1f" % [lv, Places.of(lv).name, r.time, r.hurts, r.height, r.drops, r.saws, r.v])
	print("ms ", Time.get_ticks_msec() - t0)
	print("CLIMB OK" if fails == 0 else "CLIMB FAIL %d" % fails)
	quit(1 if fails else 0)

func _on_spikes(c) -> bool:
	for l in c.ledges:
		if l.kind == Climb.SPIKE and absf(l.y + Climb.BALL_R - c.y) < 0.6 and absf(c.wrap_d(c.s, l.s)) < l.w:
			return true
	return false

## A careful player with the upgrades the level asks for.
func climb_level(lv: int) -> Dictionary:
	var c = Climb.new()
	for r in 6:
		c.jump_rank = r
		if c.reach() >= Climb.need(lv):
			break
	if c.reach() < Climb.need(lv):
		c.double_jump = true
	c.speed_rank = 2
	c.reset(lv, 2)
	c.hearts = 999
	var way: Array = []
	for i in c.ledges.size():
		if c.ledges[i].path:
			way.append(i)
	var time := 0.0
	var hurts := 0
	var best := 0
	var since := 0.0
	var used_double := false
	var last := 0
	var top_v := 0.0
	var dodge := 0.0   # thrown up by spikes: off to the side, not straight back down on them
	while not c.won and time < 900.0 and since < 60.0:
		# next ledge = the lowest path ledge above the one we stand on (or last stood on)
		if c.ground >= 0:
			last = c.ground
		var from: int = last
		var next := -1
		for w in way:
			if w > from and w != from:
				next = w
				break
		if next < 0:
			break
		var n: Dictionary = c.ledges[next]
		var d: float = c.wrap_d(n.s, c.s)
		if n.w >= c.path.length:
			d = 0.0
		var blade: Dictionary = {}
		for sw in c.saws:
			if int(sw.li) == next:
				blade = sw
		if not blade.is_empty() and absf(d) > 0.9:   # land on the near half
			d -= signf(d) * (n.w * 0.5 - 0.35)
		var want := clampf(d * 3.0 / c.speed(), -1.0, 1.0)
		if c.ground >= 0:
			used_double = false
			var g: Dictionary = c.ledges[c.ground]
			var here: float = c.wrap_d(c.s, g.s)
			var edge: float = g.w * 0.5 - 0.15
			if g.w < c.path.length and absf(here + want * 0.4) > edge and signf(here) == signf(want):
				want = 0.0
			var rise: float = n.y - g.y
			if n.kind == Climb.LIFT:   # where it will be when we get there
				for later in [0.45, 0.7]:
					rise = maxf(rise, n.base_y + sin((c.clock + later) * n.spd + n.ph) * n.amp - g.y)
			var t_up: float = (c.jump_v() + sqrt(maxf(0.0, pow(c.jump_v(), 2.0) - 2.0 * Climb.GRAV * maxf(0.0, rise)))) / Climb.GRAV
			var ok: bool = c.reach() > rise + 0.05 and absf(d) - n.w * 0.45 < c.speed() * t_up * 0.75
			if n.kind == Climb.CLOUD:
				ok = ok and fposmod(c.clock + n.ph + 1.05, Climb.CLOUD_CYCLE) < 1.6   # solid when we get there
			if n.gone:
				ok = false
			if not blade.is_empty():   # where will the blade be when we land? It has to be on the far half
				for later in [0.55, 0.8, 1.05, 1.25]:
					if sin((c.clock + later) * blade.spd + blade.ph) * blade.amp * signf(d) < 0.05:
						ok = false
			for dr in c.drops:
				if int(dr.li) == next and dr.on and dr.y < dr.y0 - 0.1:
					ok = false
			if (absf(c.gust) > 0.6 or c.gust_warn != 0.0) and not g.kind in [Climb.CRUMBLE, Climb.CLOUD]:
				ok = ok and since > 8.0
			if ok or g.kind == Climb.CRUMBLE and g.t > 0.4:
				c.jump()
		elif c.vy < 0.3 and c.double_jump and not used_double and c.y - Climb.BALL_R < n.y + 0.35:
			c.jump()
			used_double = true
		if c.ground >= 0:
			dodge = 0.0
		c.input = dodge if dodge != 0.0 else want
		for e in c.step(DT):
			if e == "spike" and dodge == 0.0 and _on_spikes(c):
				var back: float = c.wrap_d(c.ledges[c.safe].s, c.s)
				dodge = signf(back) if absf(back) > 0.3 else 1.0
			if e == "hurt":
				hurts += 1
				c.hearts = 999
				last = c.ground if c.ground >= 0 else c.safe
			elif e == "bounce":
				last = c.safe
		if a_trace and best >= a_trace and int(time * 60) % 6 == 0:
			print("t %.1f s %.2f y %.2f g %d next %d d %.2f want %.1f gt %.2f" % [time, c.s, c.y, c.ground, next, d, want, c.ledges[maxi(c.ground, 0)].t])
		time += DT
		top_v = maxf(top_v, c.vy)
		since += DT
		if from > best:
			best = from
			since = 0.0
	if not c.won:
		for i in range(best, mini(best + 4, c.ledges.size())):
			var l: Dictionary = c.ledges[i]
			print("   ", i, " kind ", l.kind, " s ", snappedf(l.s, 0.01), " y ", snappedf(l.y, 0.01), " w ", snappedf(l.w, 0.01), " amp ", snappedf(l.amp, 0.01), " path ", l.path)
	return {"won": c.won, "at": best, "of": c.ledges.size(), "kind": c.ledges[best].kind, "hurts": hurts, "time": time, "height": c.goal_y, "drops": c.drops.size(), "saws": c.saws.size(), "v": top_v}
