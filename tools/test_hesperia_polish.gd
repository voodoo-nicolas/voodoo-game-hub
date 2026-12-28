extends SceneTree
## Hesperia, the Dec-2026 polish pass, played by the real game nodes: the quest arrow, the spinning strike,
## cold braziers and their secret chests, the Trial of Tides. Never writes the save file (review mode).
## Run it with a throwaway APPDATA (the real folder is signed in):
##   godot --path . --script res://tools/test_hesperia_polish.gd
const WS = preload("res://scripts/games/hesperia/world_state.gd")
const Guide = preload("res://scripts/games/hesperia/game/guide.gd")
const ENEMY = preload("res://scripts/games/hesperia/game/enemy.gd")

var fails: Array = []

func check(c: bool, msg: String) -> void:
	if not c:
		fails.append(msg)
		print("FAIL: ", msg)

func _init() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func foes(area) -> Array:
	return area.get_children().filter(func(n): return n.is_in_group("hittable") and not n.is_queued_for_deletion())

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("ERROR: signed-in user folder; run with a throwaway APPDATA")
		quit(1)
		return
	var g = load("res://scenes/games/hesperia/hesperia.tscn").instantiate()
	root.add_child(g)
	await frames(20)
	g.review_play()
	await frames(30)
	var game = g.game
	# --- the guide: an open quest has a place to go, and the HUD arrow is up
	var tgt: Dictionary = Guide.quest_target("s02", WS, "b7")
	check(not tgt.is_empty() and String(tgt.get("map", "")) == "b6", "s02 should point to the cliffs, got %s" % str(tgt))
	check(game.hud.arrow_on, "the quest arrow should show in the Cove")
	check(Guide.distance("b7", "t0") > 0, "the Trial of Tides must be reachable from the Cove")
	# --- spinning strike: a crab's shell stops a blow from the front, the spin goes through
	var area = game.area
	var crab := Node2D.new()
	crab.set_script(ENEMY)
	area.add_child(crab)
	crab.position = game.player.position + Vector2(14, 0)
	crab.setup("e02", area, game.player)
	crab.facing = Vector2i(-1, 0)
	crab.set_process(false)
	var hp0: int = crab.hp
	game.player.facing = Vector2i(1, 0)
	area.attack(game.player.sword_rect(), game.player.facing, WS.sword_damage(), "sword")
	check(crab.hp == hp0, "a blow on the shell should do nothing")
	game.player._spin()
	check(not is_instance_valid(crab) or crab.is_queued_for_deletion() or crab.hp < hp0, "the spinning strike should hurt a shelled crab")
	check(game.player.spin_t > 0.0, "spin_t should run during the spin")
	await frames(40)
	# --- a cold brazier: fire lights it, its chest appears, opening it counts as a secret
	var chest: Dictionary = {}
	for c in area.def["chests"]:
		if c.get("flag", "") == "secret_b7":
			chest = c
	check(not chest.is_empty(), "the Cove should hold a secret chest")
	check(not area._chest_visible(chest), "the secret chest hides until the brazier burns")
	var br: Dictionary = {}
	for p in area.def["props"]:
		if p["k"] == "cold_brazier":
			br = p
	area.attack(Rect2(Vector2(br["x"], br["y"]) * 16.0, Vector2(16, 16)), Vector2i(0, -1), 1, "fire")
	check(WS.has_flag("lit_b7"), "fire should light the cold brazier")
	check(area._chest_visible(chest), "the chest shows once the brazier burns")
	var ob0: int = WS.item_count("obol")
	area._open_chest(chest)
	check(WS.item_count("obol") == ob0 + 20, "the secret chest pays 20 obols")
	check(int(WS.secrets()[0]) == 1 and int(WS.secrets()[1]) == 4, "secrets should read 1 / 4, got %s" % str(WS.secrets()))
	await frames(20)
	game.ui.close()
	# --- every map still loads in 3D with the new props
	for mid in ["b6", "c7", "d0_r1", "d0_r2", "d1_r1", "d1_r2"]:
		game._load_area(mid, Vector2(200, 180))
		await frames(6)
	# --- Trial of Tides: waves rise, pay, and the fifth earns the blade
	game._load_area("t0", Vector2(200, 150))
	area = game.area
	check(area.trial, "t0 is the trial room")
	var guard := 0
	while area.wave < 1 and guard < 400:
		guard += 1
		await process_frame
	check(area.wave == 1 and foes(area).size() == 3, "wave 1 should bring 3 foes, got %d" % foes(area).size())
	for f in foes(area):
		check(not area.blocked(Rect2(f.position - Vector2(4, 4), Vector2(8, 8)), null), "a foe rose inside a wall at %s" % str(f.position))
		area.enemy_died(f)
	ob0 = WS.item_count("obol")
	guard = 0
	while area.wave < 2 and guard < 400:
		guard += 1
		await process_frame
	check(area.wave == 2 and foes(area).size() == 4, "wave 2 should bring 4 foes")
	check(WS.item_count("obol") >= ob0 + 6, "a cleared wave pays obols")
	check(int(WS.records.get("trial", 0)) == 1, "best wave should be 1, got %s" % str(WS.records))
	check(game.hud.wave_text != "", "the wave label should show")
	for f in foes(area):
		area.enemy_died(f)
	area.wave = 5
	area.wave_paid = false
	await frames(10)
	check(WS.item_count("xiphos") == 1 and WS.sword_damage() == 2, "five waves earn the Bronze Xiphos (2 damage)")
	check(not FileAccess.file_exists("user://hesperia_save.json"), "a review run must not write the save")
	print("test_hesperia_polish: ", "ALL PASS" if fails.is_empty() else "%d FAILED" % fails.size())
	quit(0 if fails.is_empty() else 1)
