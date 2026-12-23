extends SceneTree

## Ink Ninja as its standalone app, played from the first mission to the last in a real window:
## the free missions, the unlock card where they end, a (test) purchase, then every other
## mission and all six bosses to the ending. Pictures on the way for the store page.
##   set HUB_SOLO=ink_ninja, HUB_FAKE_BILLING=1
##   godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/shot_solo_ink_ninja.gd -- <out_dir> [diff]
## diff: 1 Normal (default), 2 Hard, 0 Easy. Prints "SOLO OK" at the end, or "SOLO FAIL: ..." lines.
## The player's own saves are copied aside first and put back at the end; nothing is sent
## to the account (stats, leaderboard and cloud save are switched off for the run).

const Solo = preload("res://scripts/common/solo.gd")
const KEEP := ["ink_ninja_save.json", "ink_ninja_reached.json", "ink_ninja_unlock.json", "ink_ninja_hearts.json",
	"ink_ninja_goals.json", "solo.json", "store.json"]
const STORE_SHOTS := {1: "run", 2: "village", 3: "lake", 6: "road", 10: "ruins", 14: "road2", 18: "night", 22: "last_road"}

var out_dir := ""
var diff := 1
var game: Control
var fails: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://solo_shots"
	diff = int(args[1]) if args.size() > 1 else 1
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _fail(text: String) -> void:
	fails.append(text)
	print("SOLO FAIL: ", text)

func _check(ok: bool, text: String) -> void:
	if not ok:
		_fail(text)

func _shot(name: String) -> void:
	await _wait(3)
	if DisplayServer.get_name() == "headless":
		return   # a headless run checks the flow only
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _backup(restore: bool) -> void:
	var dir := OS.get_user_data_dir()
	for f in KEEP:
		var live := dir.path_join(f)
		var kept := dir.path_join(f + ".solo_test_keep")
		if restore:
			if FileAccess.file_exists(live):
				DirAccess.remove_absolute(live)
			if FileAccess.file_exists(kept):
				DirAccess.rename_absolute(kept, live)
		elif FileAccess.file_exists(live) and not FileAccess.file_exists(kept):
			DirAccess.copy_absolute(live, kept)

## The game scene on screen, with everything that talks to the account switched off.
func _take_scene() -> void:
	await _wait(25)
	game = current_scene
	game.info = null
	game.cloud = null

func _overlay_buttons() -> Array:
	var out: Array = []
	for o in game.home._open_overlays():
		out.append_array(o.find_children("*", "Button", true, false))
	return out

func _dominant() -> Button:
	for b in _overlay_buttons():
		if str(b.get_meta("menu_role", "")) == "dominant":
			return b
	return null

## Waits until mission `st` is being played (cutscenes skipped, the chapter card closed).
func _until_playing(st: int) -> bool:
	for i in 1500:
		if current_scene != game:
			return false
		if game.cut_on:
			game.cutscene._end()
		elif game.started and game.engine.state == "play" and game.engine.stage == st:
			game.card_text = []
			game.set("fade", 0.0)
			return true
		await process_frame
	return false

func _run() -> void:
	_backup(false)
	for f in ["ink_ninja_save.json", "ink_ninja_reached.json", "ink_ninja_unlock.json", "solo.json"]:
		var live := OS.get_user_data_dir().path_join(f)
		if FileAccess.file_exists(live):
			DirAccess.remove_absolute(live)   # a new player
	await _wait(3)
	_check(Solo.active() and Solo.game_id() == "ink_ninja", "not running as the Ink Ninja standalone (set HUB_SOLO=ink_ninja)")
	var node: Node = Solo.instance()
	_check(node != null, "no Solo node under Store")
	if node != null:
		node.owned = false
		node._token = ""
	change_scene_to_file("res://scenes/games/ink_ninja/ink_ninja.tscn")
	await _take_scene()
	print("VIEW ", root.get_visible_rect().size, " window ", root.size)
	var free: int = Solo.free_levels()
	_check(free == 4, "free missions should be 4, is %d" % free)
	_check(not Solo.locked(free), "mission %d must be free" % free)
	_check(Solo.locked(free + 1), "mission %d must be locked for a new player" % (free + 1))
	await _shot("00_landing")
	# A new story.
	game.home.play_now(game._new_game.bind(diff))
	var st := 1
	while st <= 24:
		if not await _until_playing(st):
			_fail("mission %d never started (state %s, stage %d)" % [st, str(game.engine.state), int(game.engine.stage)])
			break
		var e = game.engine
		e.god = true
		if STORE_SHOTS.has(st):
			# A stretch of real play for the store pictures: run, meet the first foes, cut.
			e.px = minf(900.0, e.arena_x * 0.2)
			e.py = e.ground_y(e.px) - 5.0
			game.key_r = true
			await _wait(100)
			game.q.slash = true
			await _wait(5)
			await _shot("store_%02d_%s" % [st, STORE_SHOTS[st]])
			game.key_r = false
		e.px = e.arena_x - 150.0
		e.py = e.ground_y(e.px) - 200.0
		e.vx = 0.0
		e.vy = 0.0
		if e.boss_stage():
			game.key_r = true
			for i in 400:
				if not e.boss.is_empty() and e.px > e.arena_x + 60.0:
					break
				await process_frame
			game.key_r = false
			_check(not e.boss.is_empty(), "mission %d: no boss in the arena" % st)
			await _wait(70)
			game.q.slash = true
			await _wait(5)
			await _shot("boss_%02d_%s" % [st, "hard" if diff == 2 else "normal"])
			if not e.boss.is_empty():
				e._hit_boss(9999.0)
				for ev in e.events:   # the blow landed outside the engine's own step: hand its events on
					game._event(ev)
		else:
			game.key_r = true
			for i in 900:
				if e.state == "won":
					break
				await process_frame
			game.key_r = false
		_check(e.state == "won", "mission %d: could not be finished (state %s)" % [st, str(e.state)])
		if st == 24:
			break
		# On to the next mission; after the last free one the Landing comes back with the unlock card.
		var old := game
		for i in 900:
			if current_scene != old or (game.started and game.engine.stage == st + 1 and not game.cut_on):
				break
			if game.cut_on:
				game.cutscene._end()
			await process_frame
		await _wait(6)   # going back to the Landing reloads the scene a frame later
		if current_scene != old:
			_check(st == free, "the game went back to the Landing after mission %d (expected after %d)" % [st, free])
			await _take_scene()
			await _wait(20)
			var main := _dominant()
			_check(main != null, "no unlock card on the Landing after the free missions")
			if main == null:
				break
			_check("1.99" in main.text, "the unlock button shows no price from the store: '%s'" % main.text)
			await _shot("10_unlock_card")
			# Resume without paying: still locked.
			_check(Solo.locked(free + 1), "mission %d opened without a purchase" % (free + 1))
			main.pressed.emit()   # buy (HUB_FAKE_BILLING: succeeds at once)
			await _wait(20)
			_check(not Solo.locked(free + 1), "the purchase did not unlock the game")
			main = _dominant()
			await _shot("11_unlocked")
			if main != null:
				main.pressed.emit()   # "Unlocked. Play on"
		elif st == free:
			_fail("mission %d started with no purchase" % (free + 1))
		st += 1
	if st == 24 and fails.is_empty():
		for i in 2400:
			if game.cut_on:
				game.cutscene._end()
			if game.end_dialog.visible:
				break
			await process_frame
		_check(game.end_dialog.visible, "no ending after the last boss")
		await _shot("90_ending")
		_check(game._hard_open() or diff == 0, "Hard did not open after the story")
	game.started = false
	_backup(true)
	print("SOLO OK" if fails.is_empty() else "SOLO FAILED (%d)" % fails.size())
	quit(0 if fails.is_empty() else 1)
