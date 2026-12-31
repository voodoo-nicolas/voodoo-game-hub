extends SceneTree

## Moon Lander's menu pictures, made with the game itself (self-made, no outside art): one per world, per race track and per mode,
## square webp into <out_dir> (games/moon_lander/art/). Run again after a world changed its look:
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --script res://tools/bake_moon_lander.gd -- <out_dir> [name ...]
## (hidden desktop, APPDATA on an empty folder, as for shot_moon_lander.gd)

const E := preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const View := preload("res://scripts/games/moon_lander/moon_lander_world.gd")
const Land := preload("res://scripts/games/moon_lander/moon_lander_land.gd")
const N := 1024

## name: [mode, level, lander, where it flies from the goal (engine units), velocity, tilt, thrust, zoom]
const PICS := {
	"world_0": ["campaign", 2, "pioneer", Vector2(-90, -150), Vector2(16, 10), 0.12, true, 0.72],
	"world_1": ["campaign", 11, "ox", Vector2(-80, -160), Vector2(14, 10), -0.1, true, 0.72],
	"world_2": ["campaign", 20, "wasp", Vector2(80, -170), Vector2(-16, 10), -0.14, true, 0.72],
	"world_3": ["campaign", 25, "comet", Vector2(-90, -170), Vector2(16, 6), 0.14, true, 0.72],
	"world_4": ["campaign", 38, "ox", Vector2(-60, -170), Vector2(14, 12), 0.1, true, 0.72],
	"world_5": ["campaign", 41, "wasp", Vector2(70, -150), Vector2(-14, 10), -0.12, true, 0.72],
	"world_6": ["campaign", 52, "pioneer", Vector2(-80, -160), Vector2(14, 10), 0.1, true, 0.72],
	"world_7": ["campaign", 58, "comet", Vector2(-80, -170), Vector2(18, 8), 0.16, true, 0.72],
	"mode_campaign": ["campaign", 4, "pioneer", Vector2(-70, -130), Vector2(12, 12), 0.1, true, 0.8],
	"mode_expedition": ["campaign", 41, "comet", Vector2(-160, -330), Vector2(50, 0), 0.5, true, 0.85],
	"mode_rescue": ["rescue", 20, "ox", Vector2(-42, -70), Vector2(8, 10), 0.06, true, 0.7],
	"mode_race": ["race", 11, "wasp", Vector2(-120, 20), Vector2(60, -6), 0.55, true, 0.6],
	"race_0": ["race", 3, "wasp", Vector2(-130, 10), Vector2(60, -6), 0.5, true, 0.85],
	"race_1": ["race", 11, "comet", Vector2(-130, 30), Vector2(60, -6), 0.5, true, 0.85],
	"race_2": ["race", 19, "pioneer", Vector2(-130, 0), Vector2(60, -6), 0.5, true, 0.85],
	"race_3": ["race", 27, "wasp", Vector2(-130, -90), Vector2(60, -6), 0.5, true, 0.85],
	"race_4": ["race", 35, "comet", Vector2(-130, 20), Vector2(60, -6), 0.5, true, 0.85],
	"race_5": ["race", 43, "pioneer", Vector2(-130, 0), Vector2(60, -6), 0.5, true, 0.85],
	"race_6": ["race", 51, "wasp", Vector2(-130, 10), Vector2(60, -6), 0.5, true, 0.85],
	"race_7": ["race", 59, "ox", Vector2(-130, 20), Vector2(60, -6), 0.5, true, 0.85],
	"mode_daily": ["campaign", 35, "comet", Vector2(80, -200), Vector2(-24, 8), -0.2, true, 0.85],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var port := SubViewport.new()
	port.size = Vector2i(N, N)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.size = Vector2i(200, 200)
	root.add_child(port)
	var v = View.new()
	v.quality = 2
	port.add_child(v)
	View.set_port(port, 2)
	port.msaa_3d = Viewport.MSAA_4X
	v.picture = Vector2(N, N)
	await process_frame
	for k in PICS:
		if a.size() > 1 and not a.has(k):
			continue
		var p: Array = PICS[k]
		var e = E.new()
		e.prepare(p[0], p[1], p[2])
		v.setup(e, Color("d9a441"), Color("d7dbe4"))
		var g: Dictionary = e.goal()
		var at: Vector2 = g.pos + p[3]
		if p[0] != "race":
			at.y = minf(at.y, e.ground_at(at.x) - 60.0)
		e.pos = at
		e.vel = p[4]
		e.angle = p[5]
		e.clock = 4.4
		port.size = Vector2i(200, 200)      # the smoke and the flame warm up small and fast
		for i in 26:
			e.pos = at
			v.tick(0.04, p[6])
			v._wide *= p[7] if i == 25 else 1.0
			if i < 24:
				await process_frame
		if p[7] != 1.0:
			_zoom(v, p[7])
		port.size = Vector2i(N, N)
		await process_frame
		await process_frame
		_save(port, out, k)
	port.size = Vector2i(N, N)
	if a.size() <= 1 or a.has("mode_classic"):
		v.queue_free()
		var game = load("res://scenes/games/moon_lander/moon_lander.tscn").instantiate()
		port.add_child(game)
		await process_frame
		game.home.visible = false
		game.info = null
		paused = false
		seed(4)
		game._start()
		game.touch_pad.queue_free()
		game.touch_pad = null
		for c in game.classic.get_children():
			c.visible = c == game.field_margin
		for i in 4:
			await process_frame
		game.engine.reset(game.field.size, 7)
		game.set_process(false)
		game.thrust = true
		game.engine.pos = Vector2(N * 0.46, N * 0.36)
		game.engine.angle = 0.18
		game.engine.vel = Vector2(12, 20)
		game.field.draw.disconnect(game._draw_field)
		game.field.draw.connect(_classic.bind(game))
		game.field.queue_redraw()
		await process_frame
		await process_frame
		_save(port, out, "mode_classic")
	quit()

## Classic's own drawing without its numbers, the lander bigger.
func _classic(game) -> void:
	var fuel: float = game.engine.fuel
	game.engine.state = "crashed"        # leaves the small lander out
	game._draw_field()
	game.engine.state = "flying"
	game.engine.fuel = fuel
	game.field.draw_rect(Rect2(0, 0, 330, 150), Color(0.01, 0.012, 0.04))
	game._draw_lander(game.field, Vector2(N * 0.46, N * 0.40), 0.18, 3.4, true)

func _zoom(v, k: float) -> void:
	var c: Vector3 = v.lander.position
	v.cam.position = c + (v.cam.position - c) * k

func _save(port: SubViewport, out: String, k: String) -> void:
	port.get_texture().get_image().save_webp(out.path_join(k + ".webp"), true, 0.82)
	print("level picture ", k)
