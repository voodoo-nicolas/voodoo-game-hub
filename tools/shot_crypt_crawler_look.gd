extends SceneTree

## Crypt Crawler's 2027 look in a real window: the Landing picture, torch-lit floors, the pixel-art
## monsters and pickups, each weapon in hand (idle and firing), a quest under the map, a relic
## found, the big map and the 👑 Relics card (needs a window, not --headless):
##   godot --path . --resolution 405x720 --script res://tools/shot_crypt_crawler_look.gd -- <out_dir> [classic|voodoo]
## Starts games, so the saves (user://crypt_crawler_save.json, _story.json) are backed up and put
## back. The game's CloudSave node is taken out first and no relic is written: a signed-in account
## never gets this run's sample progress.

const SAVES := ["user://crypt_crawler_save.json", "user://crypt_crawler_story.json"]
const SCENE := "res://scenes/games/crypt_crawler/crypt_crawler.tscn"

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://crypt_crawler_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run(args[1] if args.size() > 1 else "classic")

func _shot(name: String) -> void:
	await _wait(3)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

## Turns the player down the longest clear line from where they stand; returns how long it is.
func _face_open() -> float:
	var e = game.engine
	var best := 0.0
	for a in 32:
		var ang := a * TAU / 32.0
		var d: float = e.cast(e.pos, Vector2(cos(ang), sin(ang)), 20.0).dist
		if d > best:
			best = d
			e.angle = ang
	return best

## Clears the floor of everything that moves or lies about, keeping walls, torches and light.
func _clear() -> void:
	var e = game.engine
	e.monsters = []
	e.bolts = []
	e.items = []
	e.decor = []
	e.traps = []

func _monster(kind: String, dist: float, side: float = 0.0) -> void:
	var e = game.engine
	var d: Vector2 = e.dir()
	var p: Vector2 = e.pos + d * dist + Vector2(-d.y, d.x) * side
	e.monsters.append({"pos": p, "kind": kind, "hp": 9, "cool": 99.0, "hurt": 0.0, "bob": 0.4, "awake": true, "call": 99.0})

func _item(it: Dictionary, dist: float, side: float = 0.0) -> void:
	var e = game.engine
	var d: Vector2 = e.dir()
	it["pos"] = e.pos + d * dist + Vector2(-d.y, d.x) * side
	e.items.append(it)

func _no_cloud() -> void:
	if game.cloud != null:
		game.cloud.queue_free()
		game.cloud = null

func _run(skin: String) -> void:
	var backup := {}
	for path in SAVES:
		if FileAccess.file_exists(path):
			backup[path] = FileAccess.get_file_as_string(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await _wait(3)
	change_scene_to_file(SCENE)
	await _wait(30)
	game = current_scene
	_no_cloud()
	game._set_skin(skin)
	await _wait(20)
	await _shot("00_landing")
	game.home.start_mode(game.home.cfg["modes"][1])
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	game._set_skin(skin)
	var e = game.engine
	# Floors as they come, each stone.
	for lvl in [1, 3, 5, 7]:
		e.level = lvl
		e.new_level()
		e.hp = 100
		_face_open()
		game.toast_t = 0.0
		await _wait(4)
		await _shot("10_floor_%d" % lvl)
	# A floor with room to look at things: monsters, three at a time.
	e.level = 2
	e.new_level()
	var room := _face_open()
	print("clear line: ", room)
	var groups := [["skull", "wraith", "brute"], ["rat", "bat", "skeleton"], ["specter", "gargoyle", "monk"], ["knight", "spore", "warden"]]
	for gi in groups.size():
		_clear()
		var g: Array = groups[gi]
		_monster(g[0], minf(2.2, room - 0.6), -0.28)
		_monster(g[1], minf(2.8, room - 0.5), 0.0)
		_monster(g[2], minf(2.2, room - 0.6), 0.28)
		await _wait(2)
		await _shot("20_monsters_%d" % gi)
	# Pickups and quest things.
	_clear()
	_item({"kind": "health"}, 1.5, -0.25)
	_item({"kind": "gem"}, 1.5, 0.25)
	_item({"kind": "chest", "open": false}, 2.3, 0.0)
	_item({"kind": "charge"}, 3.0, -0.25)
	_item({"kind": "key"}, 3.0, 0.25)
	await _wait(2)
	await _shot("30_pickups")
	_clear()
	_item({"kind": "candle", "lit": false}, 1.5, -0.25)
	_item({"kind": "candle", "lit": true}, 1.5, 0.25)
	_item({"kind": "cage", "open": false}, 2.4, 0.0)
	e.build_light()
	e.quest = {"kind": "candles", "need": 3, "have": 1, "done": false, "failed": false}
	await _wait(2)
	await _shot("31_quest_things")
	_clear()
	_item({"kind": "weapon", "w": "staff"}, 1.6, -0.28)
	_item({"kind": "weapon", "w": "crossbow"}, 2.1, 0.0)
	_item({"kind": "weapon", "w": "tome"}, 1.6, 0.28)
	_item({"kind": "chest", "open": true}, 3.0, 0.0)
	e.quest = {"kind": "swift", "need": 1, "have": 0, "done": false, "failed": false, "time": e.clock + 47.0}
	await _wait(2)
	await _shot("32_weapons_lying")
	# The way out, open and sealed.
	_clear()
	var d0: Vector2 = e.dir()
	e.exit_cell = Vector2i(int(e.pos.x + d0.x * minf(2.5, room - 0.5)), int(e.pos.y + d0.y * minf(2.5, room - 0.5)))
	e.sealed = ""
	e.quest = {"kind": "hunt", "target": "skeleton", "need": 4, "have": 4, "done": true, "failed": false}
	await _wait(2)
	await _shot("33_exit_open")
	e.sealed = "key"
	await _wait(2)
	await _shot("34_exit_sealed")
	e.sealed = ""
	# Each weapon in hand, idle and as it fires.
	_clear()
	_monster("skeleton", minf(2.6, room - 0.5))
	for w in ["wand", "staff", "crossbow", "tome"]:
		e.owned[w] = 40 if w != "wand" else -1
		e.weapon = w
		game._update_hud()
		game.flash_t = 0.0
		await _wait(2)
		await _shot("40_hand_" + w)
		game.flash_t = 0.16
		await _shot("41_fire_" + w)
	e.weapon = "wand"
	# Sparks, a relic held up, the big map.
	game._burst(e.pos + e.dir() * 1.4, 0.5, 40, Color("e8e0cc"), 1.0, 1.4, 0.05)
	await _shot("50_sparks")
	_clear()
	game.relic_show = "chalice"
	game.relic_t = game.RELIC_SHOW
	await _wait(40)
	await _shot("51_relic_found")
	await _wait(200)
	game.big_map = true
	await _shot("52_big_map")
	game.big_map = false
	game.started = false
	# The 👑 Relics card with some found, a found one and a missing one tapped.
	if FileAccess.file_exists("user://crypt_crawler_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://crypt_crawler_save.json"))
	change_scene_to_file(SCENE)
	await _wait(30)
	game = current_scene
	_no_cloud()
	game._set_skin(skin)
	game.review_relics()
	await _wait(12)
	await _shot("60_relics")
	game._on_relic("chalice", true)
	await _wait(4)
	await _shot("61_relic_read")
	game._on_relic("eye", false)
	await _wait(4)
	await _shot("62_relic_missing")
	for path in SAVES:
		if backup.has(path):
			var bf := FileAccess.open(path, FileAccess.WRITE)
			bf.store_string(backup[path])
			bf.close()
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
