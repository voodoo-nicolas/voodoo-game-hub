extends SceneTree

## Crypt Crawler's 2027 look in a real window: the Landing picture, torch-lit floors, the pixel-art
## monsters and pickups, each weapon in hand (idle and firing), a quest under the map, a relic
## found, the big map and the 👑 Relics card; since the second pass of 2027-01-01 also urns, armor
## plates, materials, the offering bowl, the lost soul, a champion, the Forge's weapons, the pack
## on the view and the Forge's four pages, and how long a frame's rays take (needs a window, not --headless):
##   godot --path . --resolution 405x720 --script res://tools/shot_crypt_crawler_look.gd -- <out_dir> [classic|voodoo]
## Starts games, so the saves (user://crypt_crawler_save.json, _story.json) are backed up and put
## back. The game's CloudSave node is taken out first and no relic is written: a signed-in account
## never gets this run's sample progress.

const SAVES := ["user://crypt_crawler_save.json", "user://crypt_crawler_story.json"]
const SCENE := "res://scenes/games/crypt_crawler/crypt_crawler.tscn"

var out_dir := ""
var game: Control
var perf := false              # third argument "perf": no pictures, only how fast it runs

## Frames a second over two seconds of the game as it stands.
func _fps(what: String) -> void:
	await _wait(20)
	var t0 := Time.get_ticks_usec()
	await _wait(100)
	var ms := (Time.get_ticks_usec() - t0) / 100000.0
	print("PERF %s: %.1f ms a frame, %.0f fps" % [what, ms, 1000.0 / ms])

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://crypt_crawler_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	perf = args.size() > 2 and args[2] == "perf"
	_run(args[1] if args.size() > 1 else "classic")

func _shot(name: String) -> void:
	if perf:
		return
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

func _monster(kind: String, dist: float, side: float = 0.0, more: Dictionary = {}) -> void:
	var e = game.engine
	var d: Vector2 = e.dir()
	var p: Vector2 = e.pos + d * dist + Vector2(-d.y, d.x) * side
	var m := {"pos": p, "kind": kind, "hp": 9, "cool": 99.0, "hurt": 0.0, "bob": 0.4, "awake": true, "call": 99.0,
		"stun": 0.0, "slow": 0.0, "elite": false}
	m.merge(more, true)
	e.monsters.append(m)

func _decor(kind: String, dist: float, side: float = 0.0) -> void:
	var e = game.engine
	var d: Vector2 = e.dir()
	e.decor.append({"pos": e.pos + d * dist + Vector2(-d.y, d.x) * side, "kind": kind})

func _item(it: Dictionary, dist: float, side: float = 0.0) -> void:
	var e = game.engine
	var d: Vector2 = e.dir()
	it["pos"] = e.pos + d * dist + Vector2(-d.y, d.x) * side
	e.items.append(it)

## Real play for a while (perf run): every floor kind, walking and firing with each weapon, using
## every item, forging everything. Any script error shows in the output.
func _play() -> void:
	var e = game.engine
	for lvl in [2, 4, 5, 9]:
		e.level = lvl
		e.new_level()
		e.hp = 100
		game.review_forge()
		e.mats = {"bone": 60, "iron": 60, "essence": 60, "gem": 60}   # after it: the review pack is a small one
		await _wait(3)
		for r in e.RECIPES:
			game._forge_make(str(r.id))
		for pg in 4:
			game._forge_page(pg)
			await _wait(2)
		game.review_forge_close()
		e.gear = {"elixir": 3, "bomb": 3, "eye": 3, "bell": 3}
		var owned: Array = e.owned.keys()
		for i in 420:
			e.hp = maxi(e.hp, 40)
			game.held = {"fire": true, "fw": true}
			if i % 90 < 30:
				game.held["tr"] = true
			if i % 60 == 0:
				e.weapon = owned[(i / 60) % owned.size()]
				game._update_hud()
			if i % 100 == 50:
				game._use_gear(e.GEAR[(i / 100) % 4])
			await process_frame
			if e.state != "play":
				break
		game.held = {}
		print("PLAY floor %d: state %s, kills %d, armor %s %d, charms %s, quest %s" % [lvl, e.state, e.kills, e.armor_kind, e.armor, str(e.charms), str(e.quest.get("kind", ""))])
		e.state = "play"
		game.after = 0.0
		game.banner = ""
		if game.end_dialog.visible:
			game.end_dialog.visible = false
	await _fps("real play on floor 9")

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
	# Second pass: urns, an armor plate, what the dead leave, the offering bowl, the lost soul.
	_clear()
	_monster("urn", 1.7, -0.3, {"awake": false})
	_monster("urn", 2.3, 0.32, {"awake": false})
	_decor("urn_broken", 1.5, 0.3)
	_item({"kind": "shard"}, 1.4, 0.0)
	_item({"kind": "mat", "m": "bone"}, 1.9, -0.1)
	_item({"kind": "mat", "m": "iron"}, 1.9, 0.12)
	_item({"kind": "mat", "m": "essence"}, 2.4, 0.0)
	_item({"kind": "bowl", "done": false}, 3.0, -0.1)
	e.quest = {"kind": "offering", "mat": "bone", "need": 3, "done": false, "failed": false}
	e.mats = {"bone": 2, "iron": 1, "essence": 0, "gem": 4}
	await _wait(2)
	await _shot("35_gear_things")
	_clear()
	_decor("pillar", 2.2, -0.32)
	_decor("barrel", 1.7, 0.3)
	_decor("rack", 2.8, 0.1)
	_decor("vine", 1.6, -0.1)
	_item({"kind": "lost"}, 2.0, 0.0)
	e.quest = {"kind": "guide", "need": 2, "with": false, "done": false, "failed": false}
	await _wait(2)
	await _shot("36_props_lost_soul")
	# A champion, a chilled skull, a skeleton held by the bell, one falling apart, a blow's number.
	_clear()
	_monster("brute", minf(2.4, room - 0.5), 0.0, {"elite": true})
	_monster("skull", 1.8, -0.32, {"slow": 3.0})
	_monster("skeleton", 1.9, 0.34, {"stun": 3.0})
	e.quest = {"kind": "bounty", "need": 1, "have": 0, "done": false, "failed": false}
	e.armor_kind = "plate"
	e.armor = 70
	e.gear = {"elixir": 2, "bomb": 1, "bell": 1}
	game._update_hud()
	game._note_gain("bone", 2)
	game._note_gain("gear:bomb", 1)
	game.ghosts.append({"pos": e.pos + e.dir() * 1.5 + Vector2(-e.dir().y, e.dir().x) * 0.05, "kind": "rat", "t": 0.1})
	game._float(e.pos + e.dir() * 2.3, 0.95, "6", Color("ffe9a0"))
	await _shot("37_champion_pack")
	e.quest = {"kind": "careful", "hits": 2, "max": 4, "done": false, "failed": false}
	e.hp = 24
	game._update_hud()
	await _wait(2)
	await _shot("38_low_health")
	e.hp = 100
	_clear()
	_item({"kind": "weapon", "w": "maul"}, 1.6, -0.28)
	_item({"kind": "weapon", "w": "scepter"}, 2.1, 0.0)
	_item({"kind": "weapon", "w": "cannon"}, 1.6, 0.28)
	await _wait(2)
	await _shot("39_forge_weapons_lying")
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
	for w in ["wand", "staff", "crossbow", "tome", "maul", "scepter", "cannon"]:
		e.owned[w] = 40 if w != "wand" else -1
		e.weapon = w
		game._update_hud()
		game.flash_t = 0.0
		await _wait(2)
		await _shot("40_hand_" + w)
		game.flash_t = 0.16
		await _shot("41_fire_" + w)
	e.weapon = "wand"
	# How long the rays of a frame take (the shader does the rest on the graphics card).
	var dir0: Vector2 = e.dir()
	var pl0: Vector2 = e.plane() * game.plane_k
	var t0 := Time.get_ticks_usec()
	for i in 200:
		game._cast_columns(dir0, pl0)
	print("rays: %d columns, %.2f ms a frame" % [game.cols, (Time.get_ticks_usec() - t0) / 200000.0])
	if perf:
		await _fps("corridor")
		for k in ["skeleton", "skull", "brute", "bat", "rat", "monk"]:
			_monster(k, randf_range(1.5, 4.0), randf_range(-0.4, 0.4))
		await _fps("corridor + 7 monsters")
		game.floor_rect.visible = false
		await _fps("the same without the stone shader")
		game.floor_rect.visible = true
		game.view.visible = false
		await _fps("the same without the drawn view")
		game.view.visible = true
		await _play()
	# The Forge, page by page.
	game.review_forge()
	await _wait(6)
	await _shot("45_forge_armor")
	for pg in [1, 2, 3]:
		game._forge_page(pg)
		await _wait(6)
		await _shot("46_forge_page_%d" % pg)
	# The same at text size 1.4 (everything a factor larger): the way back must still be on the screen.
	# (Settings is asked to lay the screen out at its largest size; nothing is saved.)
	var st = root.get_node_or_null("Settings")
	var was: int = st.text_size if st else 0
	if st:
		st.text_size = 2
		st._fit_scene()
	game._forge_page(0)
	await _wait(12)
	await _shot("47_forge_text_1_4")
	var go: Control = game.forge_go
	print("forge at text 1.4: way back ", "on screen" if go.get_global_rect().end.y <= game.size.y + 1.0 and go.get_global_rect().position.y >= 0.0 else "OFF SCREEN", "  ", go.get_global_rect(), " in ", game.size)
	print("scale ", root.content_scale_factor)
	if st:
		st.text_size = was
		st._fit_scene()
	await _wait(6)
	game.review_forge_close()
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
