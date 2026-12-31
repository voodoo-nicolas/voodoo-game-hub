extends SceneTree
## Evolution pictures for a look at the creatures and the water (2026-12-29):
##   zoo_1.png, zoo_2.png ...: every species, two individuals each (no two look the same), with its name;
##   backdrop_20m.png, _95m, _230m: the far water alone (silhouettes, bubbles, deep lights);
##   play_*.png: the game at several sizes and depths (surface, 15 m, 60 m, 120 m, 240 m), with the time a frame took.
## Run it through tools/shot_evolution.py (hidden desktop, no sound, throwaway save folder):
##   python tools/shot_evolution.py <out_dir> [classic|voodoo] [script] [marlin|lionfish|crab|squid|eel]

const Data = preload("res://scripts/games/evolution/evolution_data.gd")
const Art = preload("res://scripts/games/evolution/evolution_art.gd")
const Ev = preload("res://scripts/games/evolution/evolution_engine.gd")

var g
var out := ""
var page := 0
var clock := 0.0
const COLS := 8
const ROWS := 5
const CELL := Vector2(160.0, 144.0)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 12) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _close_popups() -> void:
	g._popup_queue.clear()
	g.popup.visible = false
	paused = false

func _draw_zoo(c: Control, voodoo: bool) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.03, 0.1, 0.16))
	var font := ThemeDB.fallback_font
	var per := COLS * ROWS
	for i in per:
		var k := page * per + i
		if k >= Data.SPECIES.size():
			break
		var sp: Dictionary = Data.SPECIES[k]
		var o := Vector2(float(i % COLS), float(i / COLS)) * CELL
		var lvl: int = Ev.size_level((float(sp.mass[0]) + float(sp.mass[1])) * 0.5) if float(sp.mass[1]) > 0.0 else 1
		Art.draw_creature(c, o + Vector2(48.0, 58.0), 26.0, sp, 0.0, clock, 3.0 * 1.37, voodoo, lvl, true)
		Art.draw_creature(c, o + Vector2(116.0, 70.0), 20.0, sp, 0.35, clock + 1.0, 58.0 * 1.37, voodoo, lvl, true)
		if sp.has("adv"):
			Art.draw_creature(c, o + Vector2(116.0, 26.0), 14.0, sp, 0.0, clock, 9.0 * 1.37, voodoo, 5, true)
		c.draw_string(font, o + Vector2(6.0, 134.0), "%s (%s %d)" % [sp.name, str(sp.role).left(1), int(sp.tier)], HORIZONTAL_ALIGNMENT_LEFT, CELL.x - 8.0, 14, Color(0.85, 0.93, 1.0))

## The deep-only species, big (deep_species.png).
func _draw_deep_species(c: Control, voodoo: bool) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.02, 0.05, 0.09))
	var font := ThemeDB.fallback_font
	var list: Array = []
	for sp in Data.SPECIES:
		if sp.has("deep"):
			list.append(sp)
	for i in list.size():
		var sp: Dictionary = list[i]
		var o := Vector2((float(i % 8) + 0.5) * c.size.x / 8.0, (float(i / 8) + 0.42) * c.size.y / 3.0)
		Art.draw_creature(c, o, 34.0, sp, 0.0, clock, 3.0 * 1.37 + float(i), voodoo, maxi(int(sp.tier), 3), true)
		c.draw_string(font, o + Vector2(-85.0, 100.0), "%s %d m" % [sp.name, int(sp.deep)], HORIZONTAL_ALIGNMENT_CENTER, 170.0, 13, Color(0.85, 0.93, 1.0))

## The sea monsters, big (monsters.png): ten in two rows.
func _draw_monsters(c: Control, voodoo: bool) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.02, 0.05, 0.09))
	var font := ThemeDB.fallback_font
	var ids := ["megalodon", "kraken", "leviathan", "serpent", "wyrm", "maw", "titanturtle", "ammonite", "phantomjelly", "giantsquid"]
	for i in ids.size():
		var sp: Dictionary = Data.species_of(ids[i])
		var o := Vector2((float(i % 5) + 0.5) * c.size.x / 5.0, (float(i / 5) + 0.5) * c.size.y / 2.0 - 10.0)
		Art.draw_creature(c, o + Vector2(20.0, 0.0), 62.0, sp, 0.0, clock, 3.0 * 1.37 + float(i), voodoo, 9, true)
		c.draw_string(font, o + Vector2(-120.0, 165.0), str(sp.name), HORIZONTAL_ALIGNMENT_CENTER, 240.0, 18, Color(0.85, 0.93, 1.0))

func _draw_far(c: Control, voodoo: bool, dm: float) -> void:
	var Backdrop = load("res://scripts/games/evolution/evolution_backdrop.gd")
	var upm := float(Ev.TUNING.units_per_m)
	var f := clampf(dm / 150.0, 0.0, 1.0)
	var water := Color(0.03, 0.12, 0.19).lerp(Color(0.012, 0.016, 0.03), 1.0 - pow(1.0 - f, 2.0)).lerp(Color(0.05, 0.27, 0.37), exp(-dm / 22.0) * 0.85)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), water)
	Backdrop.draw(c, c.size, Vector2(3000.0, dm * upm), 0.6, 12.0, upm, water, voodoo)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var skin: String = args[1] if args.size() > 1 else "classic"
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	# the zoo
	var zoo := Control.new()
	zoo.set_anchors_preset(Control.PRESET_FULL_RECT)
	zoo.draw.connect(_draw_zoo.bind(zoo, skin == "voodoo"))
	root.add_child(zoo)
	var pages := int(ceil(float(Data.SPECIES.size()) / float(COLS * ROWS)))
	for p in pages:
		page = p
		clock = 1.3
		zoo.queue_redraw()
		await _shot("zoo_%d" % (p + 1), 6)
	zoo.queue_free()
	var mon := Control.new()
	mon.set_anchors_preset(Control.PRESET_FULL_RECT)
	mon.draw.connect(_draw_monsters.bind(mon, skin == "voodoo"))
	root.add_child(mon)
	await _shot("monsters", 6)
	var dsp := Control.new()
	dsp.set_anchors_preset(Control.PRESET_FULL_RECT)
	dsp.draw.connect(_draw_deep_species.bind(dsp, skin == "voodoo"))
	root.add_child(dsp)
	await _shot("deep_species", 6)
	dsp.queue_free()
	if args.size() > 2 and args[2] == "monsters":
		quit()
		return
	mon.queue_free()
	# the far water alone at three depths (no creatures, no darkness over it): one picture each, because the
	# backdrop resets the canvas transform and so cannot be drawn side by side on one canvas
	for dm in [20.0, 95.0, 230.0]:
		var far := Control.new()
		far.set_anchors_preset(Control.PRESET_FULL_RECT)
		far.draw.connect(_draw_far.bind(far, skin == "voodoo", dm))
		root.add_child(far)
		await _shot("backdrop_%dm" % int(dm), 6)
		far.queue_free()
	# the game
	set_meta("intro_left_evolution", Time.get_ticks_msec())      # no intro film over the pictures
	var store := root.get_node_or_null("Store")                  # the hub demo ends at size 3: the pictures need the full game
	if store != null:
		store.set("_guest_game", "evolution")
	change_scene_to_file("res://scenes/games/evolution/evolution.tscn")
	await _wait(25)
	g = current_scene
	g._set_skin(skin)
	g.prefs["picked"] = true
	g._start_run("normal")
	g.home.visible = false
	paused = false
	await _wait(5)
	_close_popups()
	g.engine.dev_skip_tutorial()
	g.engine.god = true
	# a creature that has evolved: sharp eyes, at home in the cold and the deep (so no blur or frost hides the water)
	g.engine.sight_rank = 4
	for id in ["lens", "cold_tol", "blubber", "pressure_tol", "deep_body", "abyssal"]:
		g.engine.owned[id] = 3
	if args.size() > 2:
		g.engine.owned["plan_" + args[2]] = 1
	# the mission list with every kind of picture (third argument "missions"): missions_1.png .. missions_3.png
	if args.size() > 2 and args[2] == "missions":
		g.engine.owned.erase("plan_missions")
		var e = g.engine
		var sets := [
			[{"kind": "jolts", "target": 500000, "text": "Move around", "reward": "none"},
			{"kind": "rare", "target": 1, "text": "Investigate that strange creature", "reward": "dna"},
			{"kind": "pearls", "target": 3, "text": "Find 3 deep pearls", "reward": "dna"},
			{"kind": "surface", "target": 2, "text": "Touch the surface", "reward": "dna"},
			{"kind": "depth", "target": 9000000.0, "text": "Dive deeper", "reward": "dna"}],
			[{"kind": "value", "target": 900000, "text": "Evolve", "reward": "tail"},
			{"kind": "value", "target": 900000, "text": "Evolve further", "reward": "eye"},
			{"kind": "mass", "target": 99, "text": "Grow to size %d", "args": [9], "reward": "dna"},
			{"kind": "value", "target": 900000, "text": "Feast on creatures", "reward": "dna"},
			{"kind": "rare", "target": 1, "text": "Catch a Golden spore", "reward": "dna", "icon": "gold"}],
			[{"kind": "species", "species": "vampiresquid", "target": 1, "text": "Eat a %s", "args": ["Vampire squid"], "reward": "dna"},
			{"kind": "species", "species": "clownfish", "target": 1, "text": "Eat a %s", "args": ["Clownfish"], "reward": "dna"},
			{"kind": "species", "species": "isopod", "target": 4, "text": "Hunt: %s ×%d", "args": ["Giant isopod", 4], "reward": "hunt", "until": 99999.0, "span": 99999.0},
			{"kind": "boss", "species": "snapjaw", "target": 1, "text": "Defeat %s", "args": ["Old Snapjaw"], "reward": ""},
			{"kind": "boss", "species": "kraken", "target": 1, "text": "Defeat %s", "args": ["The Kraken"], "reward": ""},
			{"kind": "boss", "species": "leviathan", "target": 1, "text": "Defeat %s", "args": ["Leviathan"], "reward": ""}]]
		for i in sets.size():
			e.missions.clear()
			for m in sets[i]:
				e._add_mission(m)
			await _wait(4)
			_close_popups()
			await _shot("missions_%d" % (i + 1), 6)
		quit()
		return
	# [name, sizes to add, depth in metres]
	for step in [["play_1_size2_surface", 1, 4.0], ["play_2_size3_15m", 1, 15.0], ["play_3_size5_60m", 2, 60.0], ["play_4_size7_120m", 2, 120.0], ["play_5_size9_240m", 2, 240.0]]:
		for i in int(step[1]):
			g.engine.dev_xp(1.0)
		await _wait(3)
		_close_popups()
		g.engine.player.pos.y = float(step[2]) * float(Ev.TUNING.units_per_m)
		print("STEP ", step[0], " zoom ", g.zoom, " view_r ", g.engine.view_r)
		g.engine.npcs.clear()
		g.engine.food.clear()
		g.engine._populate()
		print("  populated ", g.engine.npcs.size(), " food ", g.engine.food.size())
		var t0 := Time.get_ticks_usec()
		var n := 0
		for i in 150:
			await process_frame
			if g.popup.visible:
				_close_popups()
			n += 1
		print("FRAME %s: %.1f ms/frame, %d creatures" % [step[0], float(Time.get_ticks_usec() - t0) / 1000.0 / float(n), g.engine.npcs.size()])
		# the same water again without the backdrop's layers, to see what each costs (TIME_LAYERS=1)
		if OS.get_environment("TIME_LAYERS") == "1":
			var Backdrop = load("res://scripts/games/evolution/evolution_backdrop.gd")
			for mask in [0, 1, 2, 4, 8, 16, 32, 63]:
				Backdrop.layers = mask
				await _wait(5)
				var t1 := Time.get_ticks_usec()
				await _wait(90)
				print("FRAME   layers %d: %.1f ms/frame" % [mask, float(Time.get_ticks_usec() - t1) / 1000.0 / 90.0])
		await _shot(str(step[0]), 2)
	quit()
