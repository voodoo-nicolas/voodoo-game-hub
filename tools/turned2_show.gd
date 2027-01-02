extends SceneTree

## Turned (3D): photographs of anything in the running game, in one start. A job file says what to do; it is a small script
## (extends RefCounted, func run(t) -> void) that calls the helpers below:
##   t.jump("garlic")  t.put(Vector3, yaw)  await t.frames(20)  await t.shot("name", from, at, fov)  await t.seen("name")  t.w = the world
##   ... --script res://tools/turned2_show.gd -- <out dir> <level 0-3> <job.gd>       Needs a window and an EMPTY user folder (APPDATA).

const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
var out := ""
var w = null
var _job = null

func _initialize() -> void:
	_run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

## From a camera of its own (the screen's words are left out).
func shot(name: String, from: Vector3, at: Vector3, fov: float = 60.0) -> void:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.03
	w.rig.get_parent().add_child(c)
	c.look_at_from_position(from, at)
	c.cull_mask = 0xFFFFF
	var was: bool = w.hud.visible
	w.hud.visible = false
	c.current = true
	if w.player.who.ghosted:
		w.player.who.ghost(false)
	await frames(9)
	await _save(name)
	w.hud.visible = was
	w.rig.cam.current = true
	c.queue_free()

## As the player sees it.
func seen(name: String) -> void:
	await frames(2)
	await _save(name)

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.92)
	print("SHOT ", name)

func jump(chapter: String) -> void:
	w.jump_to(chapter)
	await ready_in(w.CHAPTERS[chapter][0] if w.CHAPTERS.has(chapter) else "")

## Waits until she stands (or talks) in the place.
func ready_in(place: String, limit: int = 2500) -> void:
	var n := 0
	while (not w.mode in ["play", "dialogue", "closeup"] or (place != "" and w.area.id != place)) and n < limit:
		n += 1
		await process_frame
	await frames(25)

func go(place: String, at: String) -> void:
	w._go_area(place, at, true)
	await frames(5)
	await ready_in(place)

func put(p: Vector3, yaw: float) -> void:
	w.player.put(p, yaw)
	w.rig.snap(yaw)

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	Prefs.test_level = int(a[1])
	await process_frame
	var game: Control = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	await frames(10)
	game.home.play_now(game._new_game)
	while game.world == null:
		await process_frame
	w = game.world
	var s := GDScript.new()
	s.source_code = FileAccess.get_file_as_string(a[2])
	if s.reload() != OK:
		print("ERROR: the job does not compile")
		quit(3)
		return
	_job = s.new()
	await _job.run(self)
	w.discard = true
	quit()
