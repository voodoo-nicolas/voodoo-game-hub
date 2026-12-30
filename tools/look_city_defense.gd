extends SceneTree

## Pictures and speed of City Defense RELOADED, every mission (run by tools/look_city_defense.py).
## -- <out dir> <missions 0,1,..> <sizes phone,side,pc> <what: wave,boss,hurt,prep,bench> [folder of an older version]
## An older version = its city_defense_reloaded.gd and backdrop in a folder of this checkout, shown in place of today's.

const SIZES := {"phone": Vector2i(405, 720), "side": Vector2i(1280, 720), "pc": Vector2i(1540, 720), "low": Vector2i(1280, 720), "hd": Vector2i(810, 1440)}
const NOW := "res://scripts/games/city_defense/city_defense_reloaded.gd"
var out := ""
var rl: Control          # the RELOADED screen alone, without the game around it

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	_run(a[1].split(","), a[2].split(","), a[3].split(","), load(a[4].path_join("city_defense_reloaded.gd") if a.size() > 4 else NOW))

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(n: String) -> void:
	await _frames(3)
	root.get_texture().get_image().save_jpg(out.path_join(n + ".jpg"), 0.92)

## `sec` seconds of play by hand: a shell at a plane now and then, the city kept standing.
func _play(sec: float) -> void:
	var e = rl.engine
	for i in int(sec / 0.05):
		if i % 10 == 0 and not e.planes.is_empty() and e.shells.size() < 2:
			var p: Dictionary = e.planes[(i / 10) % e.planes.size()]
			if not p.boss or i % 30 == 0:
				e.fire(p.p + Vector2(float(p.dir) * 30.0, 0))
		e.integrity = maxi(e.integrity, 30)
		rl._process(0.05)

func _arm(e) -> void:
	e.coins = 99999
	var kinds: Array = e.builds().filter(func(k): return k in e.KINDS)
	var j := 0
	for i in e.n_ground:
		if i == e.n_ground - 1:
			break                       # one empty pad stays
		var k: String = kinds.filter(func(q): return q != "tower")[j % kinds.filter(func(q): return q != "tower").size()]
		j += 1
		e.build(i, k)
		for u in j - 1:
			e.upgrade(i)
	for i in range(e.n_ground, e.slots.size() - 1):
		e.build(i, "tower" if i % 2 == e.n_ground % 2 else "cannon")
	e.coins = 240

func _start(m: int) -> void:
	rl.start(m)
	seed(7)
	rl.engine.rng.seed = 11 + m
	_arm(rl.engine)

func _run(missions: Array, sizes: Array, what: Array, screen: Script) -> void:
	await _frames(3)
	for sz in sizes:
		root.content_scale_factor = 1.6 if sz == "low" else 1.0        # low = a sideways phone with the largest text
		DisplayServer.window_set_size(SIZES[sz])
		await _frames(6)
		rl = screen.new()
		root.add_child(rl)
		await _frames(4)
		for ms in missions:
			var m := int(ms)
			_start(m)
			await _frames(4)
			var e = rl.engine
			if "title" in what:
				await _snap("%s_m%d_title" % [sz, m])
			if "prep" in what:
				rl.banner = ""
				await _snap("%s_m%d_prep" % [sz, m])
			e.wave = 2
			e.go()
			_play(11.0)
			if "wave" in what:
				rl.banner = ""
				await _snap("%s_m%d_wave" % [sz, m])
			e.integrity = 40
			e.wave = e.waves()
			e.planes = []
			e.to_spawn = 0
			e.state = "prep"
			e.go()
			_play(9.0)
			e.integrity = 40
			_play(0.4)
			if "boss" in what:
				rl.banner = ""
				await _snap("%s_m%d_boss" % [sz, m])
			if "hurt" in what and e.boss_ref != null:
				e.boss_ref.hp = 1
				e.blasts.append({"p": e.boss_ref.p, "t": 0.0, "dur": 0.4, "r": 60.0, "dmg": 9, "hit": [], "kind": "player"})
				_play(0.8)
				await _snap("%s_m%d_down" % [sz, m])
				_play(0.9)                       # the boss comes apart; over the neon city: lightning
				if m == 3:
					rl.view.bolt.clear()
					rl.view.bolt_t = -0.01
					_play(0.1)
				await _snap("%s_m%d_apart" % [sz, m])
			elif "bench" in what:
				await _bench(sz, m)
			elif "cost" in what:                 # what each layer of the view costs: the frame without it
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				await _frames(30)
				var line := "LOOK cost %s m%d: all %.1f" % [sz, m, await _ms(1.2)]
				for c in [rl.view.sky, rl.view.cloud_layer, rl.view.back, rl.view.water, rl.view.lights, rl.view.mid, rl.view.glow, rl.view.top]:
					c.modulate.a = 0.0
					var was: bool = c.visible
					c.visible = false
					line += "  -%s %.1f" % [["sky", "clouds", "back", "water", "lights", "mid", "glow", "top"][[rl.view.sky, rl.view.cloud_layer, rl.view.back, rl.view.water, rl.view.lights, rl.view.mid, rl.view.glow, rl.view.top].find(c)], await _ms(1.0)]
					c.visible = was
					c.modulate.a = 1.0
				rl.view.visible = false
				print(line, "  no view %.1f" % await _ms(1.0))
				rl.view.visible = true
		rl.queue_free()
		print("LOOK ", sz, " done")
	print("LOOK END")
	quit()

## Milliseconds a real frame takes in the middle of the boss fight (no vsync), and its draw calls.
func _bench(sz: String, m: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var e = rl.engine
	await _frames(20)
	var t := Time.get_ticks_usec()
	var n := 0
	var own := 0.0
	while Time.get_ticks_usec() - t < 2500000:
		e.integrity = maxi(e.integrity, 40)
		if e.boss_ref != null:
			e.boss_ref.hp = maxi(e.boss_ref.hp, 20)
		await process_frame
		own += Performance.get_monitor(Performance.TIME_PROCESS)
		n += 1
	print("LOOK bench %s m%d: %.1f ms a frame (script %.1f), %d draw calls, %d objects" % [sz, m, (Time.get_ticks_usec() - t) / 1000.0 / n, own * 1000.0 / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])

func _ms(sec: float) -> float:
	await _frames(3)
	var t := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t < sec * 1000000.0:
		rl.engine.integrity = maxi(rl.engine.integrity, 40)
		if rl.engine.boss_ref != null:
			rl.engine.boss_ref.hp = maxi(rl.engine.boss_ref.hp, 20)
		await process_frame
		n += 1
	return (Time.get_ticks_usec() - t) / 1000.0 / n
