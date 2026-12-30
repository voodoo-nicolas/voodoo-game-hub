extends SceneTree

## The Hunt: fires the play test's own shot at every animal it could pick, and says what the misses met.
## python tools/hunt_run.py res://tools/miss_sniper_hold.gd --timeout 100 <region> [first seed] [run]
## "run" = the animal is still running at 8 m/s, as after a first shot

const E = preload("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var region := int(a[0])
	var n := 0
	var by := {}
	var shown := 0
	var runs := a.size() > 2 and a[2] == "run"
	var t0 := Time.get_ticks_msec()
	var sd := int(a[1]) if a.size() > 1 else 1
	while Time.get_ticks_msec() - t0 < 30000:
		var e = E.new()
		e.begin(region, sd * 7919 % 100000, Data.RIFLES.map(func(x): return x.id), "r308", {}, {})
		sd += 1
		for i in 20:
			e.step(0.016)
		e.take_rifle("r308")
		e.scoped = true
		e.zoom = 4.0
		for b in e.animals:
			if not e.alive(b) or b.has("falls") or not Data.legal(b.id) or int(Data.animal(b.id).size) > 3:
				continue
			for d in [40.0, 24.0]:
				var got := false
				for k in 24:
					var an := k * TAU / 24.0
					e.pos = e.land.ground(b.pos.x + cos(an) * d, b.pos.z + sin(an) * d)
					if e.land.water_edge(e.pos.x, e.pos.z) < 2.0 or e.land.clear(e.eye(), e.middle(b)) < 0.99:
						continue
					got = true
					break
				if not got:
					continue
				b.state = "graze"
				b.t = 60.0
				b.sus = 0.0
				var from0: Vector3 = e.pos
				var to: Vector3 = e.middle(b) - e.eye()
				b.yaw = atan2(-to.x, -to.z) + 0.2
				var at0: Vector3 = b.pos
				e.step(0.016)
				e.kick = 0.0
				e.bolt = 0.0
				e.rounds = 9
				e.mag = 4
				e.tags = 9
				if runs:
					b.speed = 8.0
				to = e.middle(b) - e.eye()
				e.yaw = atan2(-to.x, -to.z) + e.sway().x
				e.pitch = asin(to.normalized().y) + e.hold_over(to.length()) - e.sway().y
				e.bullets.clear()
				var fired: bool = e.fire([])
				var what: String = "not fired" if not fired else str(e.bullets[-1].what)
				if fired and what in ["ground", "wood"]:
					what += " in front of it" if e.bullets[-1].d < to.length() + 0.3 else " BEHIND it"
				if fired and what == "animal" and e.bullets[-1].a != b:
					what = "another animal"
				e.bullets.clear()
				n += 1
				by[what] = by.get(what, 0) + 1
				if what != "animal" and shown < 4:
					shown += 1
					var cl: float = e.land.clear(e.eye(), e.middle(b))
					print("SHOT miss %s d %.1f %s: you moved %.2f, it moved %.2f, way clear %.3f, state %s, speed %.2f, crouch %s" % [b.id, to.length(), what, from0.distance_to(e.pos), at0.distance_to(b.pos), cl, b.state, b.rig.speed, e.crouch])
				for c in e.animals:          # the crack frightens nobody here
					if e.alive(c):
						c.sus = 0.0
	print("SHOT region %d: %d shots, %s" % [region, n, by])
	quit()
