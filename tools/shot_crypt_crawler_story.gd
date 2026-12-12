extends SceneTree

## Crypt Crawler story screenshots (2026-12-12): the 📖 Story card, a chapter card, each
## boss with its health bar, the new monsters and pickups, the weapons in hand, the ending.
##   godot --path . --resolution 720x1280 --script res://tools/shot_crypt_crawler_story.gd -- <out_dir> [skin]
## Starts games, so the saves (user://crypt_crawler_save.json, _story.json) are backed up and put back.

const SAVES := ["user://crypt_crawler_save.json", "user://crypt_crawler_story.json"]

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

## Puts `kind` (a monster, or an item when `item`) a few cells in front of the player.
func _stage(kind: String, dist: float, item: Dictionary = {}) -> void:
	var e = game.engine
	e.monsters = []
	e.bolts = []
	e.items = []
	e.decor = []
	e.traps = []
	for a in 16:
		var ang := a * TAU / 16.0
		var d := Vector2(cos(ang), sin(ang))
		if e.cast(e.pos, d, 20.0).dist > dist + 0.6:
			e.angle = ang
			if item.is_empty():
				e._add_monster(kind, e.pos + d * dist)
				e.monsters[0].awake = true
				e.monsters[0].cool = 99.0
				e.monsters[0].call = 99.0
				if e.is_boss(e.monsters[0]):
					e.boss = e.monsters[0]
					e.boss_max = e.boss.hp
					e.boss.hp = int(e.boss_max * 0.7)
			else:
				var it := item.duplicate()
				it.pos = e.pos + d * dist
				e.items.append(it)
			return

func _run(skin: String) -> void:
	var backup := {}
	for p in SAVES:
		if FileAccess.file_exists(p):
			backup[p] = FileAccess.get_file_as_string(p)
	await _wait(3)
	change_scene_to_file("res://scenes/games/crypt_crawler/crypt_crawler.tscn")
	await _wait(25)
	game = current_scene
	await _shot("00_landing")
	game._open_story()
	await _wait(6)
	await _shot("01_story_card")
	game.home.play_now(game._new_story.bind(0))
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	game._set_skin(skin)
	await _shot("02_chapter_1")
	game._close_story()
	var e = game.engine
	await _wait(4)
	await _shot("03_floor_1")
	var bosses := {"warden": 3, "queen": 6, "colossus": 9, "abbot": 12}
	for b in bosses:
		e.level = bosses[b]
		e.new_level()
		e.hp = 100
		e.pos = Vector2(e.exit_cell) + Vector2(0.5, 0.5)
		e.weapon = ["staff", "crossbow", "tome", "wand"][bosses[b] / 3 - 1]
		e.owned[e.weapon] = 20
		_stage(b, 3.2)
		game._update_hud()
		await _wait(4)
		await _shot("04_boss_" + b)
	e.level = 8
	e.new_level()
	for kind in ["knight", "spore"]:
		_stage(kind, 2.0)
		await _wait(2)
		await _shot("05_" + kind)
	for it in [{"kind": "shrine", "lit": true}, {"kind": "key"}, {"kind": "charge"}, {"kind": "weapon", "w": "crossbow"}]:
		_stage("", 1.6, it)
		await _wait(2)
		await _shot("06_item_" + str(it.get("w", it.kind)))
	_stage("", 1.6, {"kind": "health"})
	e.items = []
	e.traps = [{"cell": Vector2i(int((e.pos + e.dir() * 1.6).x), int((e.pos + e.dir() * 1.6).y)), "phase": 0.0, "hit": -9.0}]
	e.clock = 0.0
	await _wait(2)
	await _shot("06_trap")
	e.sealed = "key"
	game._flash_toast(game.tr("Sealed. Find the silver key."), 9.0)
	await _wait(2)
	await _shot("07_sealed_toast")
	game.started = true
	game._story_victory()
	await _wait(4)
	await _shot("08_ending")
	game._close_story()
	await _wait(4)
	await _wait(30)
	await _shot("09_end_dialog")
	game.end_dialog.visible = false
	await _wait(2)
	game._game_over()
	await _wait(30)
	await _shot("10_game_over")
	game.started = false
	for p in SAVES:
		if backup.has(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_string(backup[p])
			f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit()
