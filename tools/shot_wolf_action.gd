extends SceneTree

## Stonewater in action: starts a campaign mission and saves frames while the hero runs about.
##   godot --path . --resolution 1280x720 --script res://tools/shot_wolf_action.gd -- <out_dir> <mission id>[@view[@zoom[@herd|horse|water|fall|fox|scent|nose|wheel|win|lose|sneak|howl|bite|menu|options]]] ...
## Needs a window (no --headless). Removes the hunt save afterwards.

var game: Control

func _initialize() -> void:
	_run()

func _world(game, n: int) -> void:
	game.setup = {}          # an empty setup is never saved
	game.world_n = n
	game._build_world({"kind": "world"})
	if n == 0:
		game.engine.set_task(game.Data.WORLD_TASKS[0])
	game._begin()

## A fixed spot for "@look_<name>": [where the wolf stands, what it looks at] (world px).
func _look_spot(name: String) -> Array:
	var e = game.engine
	var t = e.terrain
	var k: float = e.map_k
	var at: Vector2 = e.hero.p
	var stare: Vector2 = at + Vector2(0, -1000)
	match name:
		"meadow":
			at = t.dry_spot((e.den as Vector2) + Vector2(1300, 1500))
			stare = at + Vector2(-900, -1400)
		"valley":
			at = t.dry_spot((e.landmark as Vector2) + Vector2(300, 500))
			stare = at + Vector2(2500, 1500)
		"westwood", "edge":
			# The 6000 px line running south with the most forest on it (the bench's forest spot).
			var rg: Dictionary = e.region("west")
			var r: Rect2 = rg.rect if not rg.is_empty() else Rect2(Vector2.ZERO, t.world * 0.25)
			var bs := -1.0
			at = r.get_center()
			var y := r.position.y + 1500.0
			while y < r.end.y - 7500.0:
				var x := r.position.x + 1500.0
				while x < r.end.x - 1500.0:
					var sc := 0.0
					for j in 11:
						var q := Vector2(x, y + 600.0 * float(j))
						sc += float(t.forest_at(q)) - float(t.water_at(q)) * 4.0 - float(t.slope_at(q)) * 6.0
					if sc > bs + 0.001:
						bs = sc
						at = Vector2(x, y)
					x += 600.0
				y += 600.0
			stare = at + Vector2(0, 3000)
			if name == "edge":
				# Open ground near that wood, looking back at it from ~60 m.
				var best := at
				var bd := 1e18
				for i in 400:
					var q2: Vector2 = at + Vector2.from_angle(float(i) * 2.39996) * (400.0 + float(i) * 22.0)
					if q2.x < 200.0 or q2.y < 200.0 or q2.x > t.world.x - 200.0 or q2.y > t.world.y - 200.0:
						continue
					var open := 0.0
					for o in [Vector2.ZERO, Vector2(500, 0), Vector2(-500, 0), Vector2(0, 500), Vector2(0, -500)]:
						open = maxf(open, float(t.forest_at(q2 + o)) + float(t.water_at(q2 + o)) * 3.0)
					if open < 0.08 and q2.distance_to(at) < bd:
						bd = q2.distance_to(at)
						best = q2
				stare = at
				at = best
		"farm":
			for pl in e.places:
				if str(pl.id) == "site_farm":
					stare = pl.p
					at = t.dry_spot((pl.p as Vector2) + Vector2(1300, 1700))
		"steppe":
			at = t.dry_spot(Vector2(9800, 4600) * k)
			stare = at + Vector2(2000, -1500)
		"water":
			# The lake nearest the home den, from its shore.
			var bd2 := 1e18
			for lk in t.lakes:
				var dl: float = (lk.c as Vector2).distance_to(e.den)
				if dl < bd2:
					bd2 = dl
					stare = lk.c
					at = t.dry_spot((lk.c as Vector2) + Vector2(float(lk.r.x) * 1.3, float(lk.r.y) * 0.5))
		"snow":
			at = t.dry_spot(Vector2(5900, 1500) * k)
			stare = at + Vector2(-800, -3000)
		# 2026-12-28 (the Saltwind Shore): look_beach (on the sand, along the surf), look_sea (from the beach, out to
		# sea), look_dunes (from the dunes down to the water), look_marsh (the salt marsh), look_bar (the sand bar and
		# its island), look_shorepass (the gap in the dune wall, from Millbrook's side).
		# 2026-12-29 (the tide, swimming): look_swim (the wolf out in the deep sea, looking back along the shore),
		# look_sealsea (a seal herd put out in the sea, seen from the sand). A fifth part picks the tide's hour:
		# "@look_beach@low" (0.3 of the day, as before), "@mid", "@high".
		"beach", "sea", "dunes", "marsh", "bar", "shorepass", "swim":
			if int(t.shore_rows) > 0:
				var want: float = {"beach": -0.035, "sea": -0.02, "dunes": -0.2, "marsh": -0.6, "bar": -0.03, "shorepass": -2.0, "swim": 0.045}[name]
				var x3: float = {"beach": 6300.0, "sea": 4600.0, "dunes": 6900.0, "marsh": 5200.0, "bar": 1500.0, "shorepass": 6900.0, "swim": 6300.0}[name] * k
				var y3: float = float(t.shore_y0) * t.CELL
				while y3 < t.world.y - 300.0 and float(t.coast_at(Vector2(x3, y3))) < want:
					y3 += 40.0
				at = Vector2(x3, y3)
				if name == "marsh":
					at = t.dry_spot(Vector2(x3, (float(t.shore_y0) + 0.2 * float(t.shore_rows)) * t.CELL))
				stare = at + {"beach": Vector2(3000, 260), "sea": Vector2(-600, 3000), "dunes": Vector2(900, 3000), "marsh": Vector2(-2600, 900), "bar": Vector2(0, 3000), "shorepass": Vector2(0, 3000), "swim": Vector2(2600, -1500)}[name]
				if name == "shorepass":
					at = t.dry_spot(Vector2(x3, y3 - 1500.0))
		# 2026-12-29 (the Far Isles): look_storm (Stormwatch from its north landing), look_stormtop (from the beacon's
		# knoll, east along the island), look_tarn (its pond), look_teeth (the sea stacks, from Otter Rock), look_cay
		# (Whalebone Cay), look_road (the Drowned Road from Stormwatch: use @low), look_hermit, look_gullisle,
		# look_skerry (Seal Skerry), look_seamark (the Sea Mark on the lighthouse's headland, looking out to the isles).
		# look_stacks (the sea stacks, from the water beside them), look_isleshore (Stormwatch's rocky east end).
		# look_mainland (from Stormwatch's north landing, back to the shore: the lighthouse and Skyfang on the horizon),
		# look_beaconfire (the beacon from below, found: with @night it burns).
		"storm", "stormtop", "tarn", "teeth", "cay", "road", "hermit", "gullisle", "skerry", "seamark", "stacks", "isleshore", "mainland", "beaconfire":
			if "far_rows" in t and int(t.far_rows) > 0:
				var sp2: Array = {"storm": [Vector2(6100, 13640), Vector2(5500, 14300)], "stormtop": [Vector2(5230, 14330), Vector2(6900, 14420)],
					"tarn": [Vector2(6800, 14250), Vector2(7050, 14380)], "teeth": [Vector2(7950, 13270), Vector2(9500, 13750)],
					"cay": [Vector2(4420, 15330), Vector2(3900, 15390)], "road": [Vector2(4930, 14840), Vector2(4500, 15380)],
					"hermit": [Vector2(2420, 14650), Vector2(1850, 14850)], "gullisle": [Vector2(9750, 14700), Vector2(10300, 15000)],
					"skerry": [Vector2(2700, 13480), Vector2(2700, 13760)], "seamark": [Vector2(9200, 12300), Vector2(8200, 13600)],
					"stacks": [Vector2(9020, 13560), Vector2(9500, 13800)], "isleshore": [Vector2(7780, 14150), Vector2(7000, 14400)],
					"mainland": [Vector2(6500, 13560), Vector2(7400, 11000)], "beaconfire": [Vector2(5080, 14420), Vector2(5200, 14300)]}[name]
				if name == "beaconfire":
					for pl in e.places:
						if str(pl.id) == "site_beacon":
							pl.found = true
				at = t.dry_spot((sp2[0] as Vector2) * k)
				if name == "stacks":
					at = (sp2[0] as Vector2) * k   # in the sea
				stare = (sp2[1] as Vector2) * k
		# look_light / look_hut / look_wreck: the shore's three sites, from the land side; look_seal / look_crab /
		# look_moose: the first of that kind; look_shell / look_glass / look_amber / look_crystal / look_relic /
		# look_tooth: the first thing of that kind lying about.
		# "light", "hut", "wreck":
		# 2026-12-29: + look_beacon, look_hermitage, look_whale (the Far Isles' sites), look_goat, look_walrus,
		# look_puffin, look_pearl, look_coin, look_bottle, look_bell.
		"light", "hut", "wreck", "beacon", "hermitage", "whale":
			for pl in e.places:
				if str(pl.id) == "site_" + name:
					stare = pl.p
					at = t.dry_spot((pl.p as Vector2) + (Vector2(-900, -1100) if name != "wreck" else Vector2(700, -900)))
					if name in ["beacon", "hermitage", "whale"]:
						at = t.dry_spot((pl.p as Vector2) + {"beacon": Vector2(-700, 800), "hermitage": Vector2(700, 900), "whale": Vector2(-1100, -300)}[name])
		"sealsea":
			var g_s := -1
			var n_s := 0
			var from := Vector2.ZERO
			var out := Vector2.DOWN
			for a in e.herd:
				if str(a.sp) == "seal" and a.alive and (g_s == -1 or int(a.g) == g_s):
					if g_s == -1:
						g_s = int(a.g)
						from = a.p
						out = t.seaward(from)
					a.p = from + out * (1500.0 + 90.0 * float(n_s % 3)) + out.orthogonal() * (float(n_s) - 2.0) * 150.0
					a.home = a.p
					a.flee = false
					n_s += 1
			if g_s != -1:
				stare = from + out * 1560.0
				at = from + out * 1130.0 + out.orthogonal() * 120.0
		"seal", "crab", "moose", "goat", "walrus", "puffin":
			for a in e.herd:
				if str(a.sp) == name and a.alive:
					stare = a.p
					at = t.dry_spot((a.p as Vector2) + Vector2(240, -260) * (2.0 if name == "moose" else 1.0))
					if name in ["goat", "walrus", "puffin"]:
						at = (a.p as Vector2) + Vector2(200, -230) * (1.5 if name == "walrus" else 1.0)
					break
		"shell", "glass", "amber", "crystal", "relic", "tooth", "pearl", "coin", "bottle", "bell":
			for fd in e.finds:
				if str(fd.kind) == name and not bool(fd.got):
					stare = fd.p
					at = (fd.p as Vector2) + Vector2(110, -150)
					break
		"snowline", "band":
			# Up a line north from the valley until the first snow lies; stand a little before it, looking along it.
			var x2: float = 4300.0 * k
			var y2: float = 3400.0 * k
			while y2 > 200.0 and float(t.snow_at(Vector2(x2, y2))) < 0.3:
				y2 -= 100.0
			# at = t.dry_spot(Vector2(x2, y2 + 1500.0))
			# stare = at + Vector2(-1200, -2600)
			# (that spot put the camera inside a pine) The most open ground a little south of the line; "band" = further
			# south, in the frost band.
			var back: float = 1300.0 if name == "snowline" else 3600.0
			var bo := 1e18
			at = Vector2(x2, y2 + back)
			for i in 200:
				var q3: Vector2 = Vector2(x2, y2 + back) + Vector2.from_angle(float(i) * 2.39996) * (float(i) * 18.0)
				var sc3 := absf(q3.y - (y2 + back)) * 0.0004
				for o3 in [Vector2.ZERO, Vector2(400, 0), Vector2(-400, 0), Vector2(0, 400), Vector2(0, -400), Vector2(0, 800)]:
					sc3 += float(t.forest_at(q3 + o3)) + float(t.water_at(q3 + o3)) * 3.0 + float(t.slope_at(q3 + o3)) * 6.0
				if sc3 < bo:
					bo = sc3
					at = q3
			stare = at + Vector2(-500, -2600)
	return [at, stare]

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://wolf_shots"
	var ids: Array = args.slice(1) if args.size() > 1 else ["c01", "c03"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var had_save := FileAccess.file_exists("user://wolf_pack_save.json")
	await _wait(3)
	set_meta("intro_left_wolf_pack", Time.get_ticks_msec() + 100000000)   # no intro film over the shots
	change_scene_to_file("res://scenes/games/wolf_pack/wolf_pack.tscn")
	await _wait(25)
	game = current_scene
	await _wait(20)
	game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("landing.png"))
	# Optional view levels: ids like "c01@1@3" = mission, view index, zoom index (see VIEWS / ZOOMS in the game).
	for id_arg in ids:
		# 2026-12-22 (look pass): "gfx=<quality>:<view distance>" sets the Display setting for the ids after it
		# (indexes into the world's QUALITY / VIEW_DIST; nothing is saved).
		if str(id_arg).begins_with("gfx="):
			var gq: PackedStringArray = str(id_arg).substr(4).split(":")
			game.gfx_q = int(gq[0])
			game.view_d = int(gq[1]) if gq.size() > 1 else 1
			game._apply_gfx()
			continue
		var parts: PackedStringArray = str(id_arg).split("@")
		var id: String = parts[0]
		if parts.size() > 1:
			game.view_i = int(parts[1])
			game.zoom_i = int(parts[2]) if parts.size() > 2 else 2
		var m: Dictionary = game.Data.mission(id)
		# "world" / "world2": the open world, new (the lesson running) or with two tasks done. Nothing is saved.
		if id.begins_with("world"):
			game.home.play_now(_world.bind(game, 2 if id == "world2" else 0))
		else:
			game.home.play_now(game._start_setup.bind({"kind": "campaign", "mission": id, "rank": int(m.rank)}))
		await _wait(20)
		# "c02@0@2@herd" starts beside the first herd; "@water" at the first lake; "@fall" at the first waterfall.
		var stare := Vector2.ZERO   # "@herd" / "@fox": stand still and look at it
		if parts.size() > 3:
			var at: Vector2 = game.engine.hero.p
			if parts[3] == "herd" and game.engine.herd.size() > 0:
				at = game.engine.herd[0].p + Vector2(420, 260)
			elif parts[3] == "water" and game.engine.terrain.lakes.size() > 0:
				at = game.engine.terrain.dry_spot(game.engine.terrain.lakes[0].c + Vector2(game.engine.terrain.lakes[0].r.x * 1.25, 0))
			elif parts[3] == "fall" and game.engine.terrain.falls.size() > 0:
				at = game.engine.terrain.dry_spot(game.engine.terrain.falls[0] + Vector2(500, 300))
			elif parts[3] == "fox" and game.world != null and game.world.foxes.size() > 0:
				at = game.world.foxes[0].p + Vector2(640, 300)
				stare = game.world.foxes[0].p
			if parts[3] == "herd" and game.engine.herd.size() > 0:
				stare = game.engine.herd[0].p
			if parts[3] == "rabbit":
				for hh in game.engine.herd:
					if str(hh.sp) == "rabbit":
						at = hh.p + Vector2(150, 110)
						stare = hh.p
						break
			if parts[3] == "pass" and game.engine.regions.size() > 0:
				stare = game.engine.regions[0].pass
				at = stare + Vector2(900, 200)
			if parts[3] == "fish" and game.engine.fish.size() > 0:
				stare = game.engine.fish[0].p
				at = stare + Vector2(330, 180)
			if parts[3] == "sable":
				at = game.engine.landmark + Vector2(120, 200)
				stare = game.engine.landmark + Vector2(190, 70)
			# 2026-12-16: the North and the extras. "@northpass" from the valley up at the pass; "@north" in the snow
			# looking at the peaks; "@cave"; "@hare" / "@grouse"; "@kill" an old kill; "@berry"; "@find".
			if parts[3] in ["north", "cave", "hare", "northpass"]:
				for rg in game.engine.regions:
					game.engine.open_region(rg.id)
			if parts[3] == "northpass":
				stare = game.engine.region("north").pass + Vector2(0, -1600)
				at = game.engine.terrain.dry_spot(game.engine.region("north").pass + Vector2(700, 2600))
			if parts[3] == "north":
				at = game.engine.terrain.dry_spot(Vector2(5900, 1500) * game.engine.map_k)
				stare = at + Vector2(-800, -3000)
			if parts[3] == "cave":
				for pl in game.engine.places:
					if pl.kind == "cave":
						stare = pl.p
						at = pl.p + Vector2(60, 420)
			for sp_name in ["hare", "grouse"]:
				if parts[3] == sp_name:
					for hh in game.engine.herd:
						if str(hh.sp) == sp_name:
							at = game.engine.terrain.dry_spot(hh.p + Vector2(330, 200))
							stare = hh.p
							break
			if parts[3] == "kill" and game.engine.carcasses.size() > 1:
				stare = game.engine.carcasses[1].p
				at = stare + Vector2(380, 240)
			if parts[3] == "berry" and game.engine.berries.size() > 0:
				stare = game.engine.berries[0].p
				at = stare + Vector2(360, 220)
			if parts[3] == "find" and game.engine.finds.size() > 0:
				stare = game.engine.finds[0].p
				at = stare + Vector2(300, 190)
				game.engine.sense_t = 3.0
			# 2026-12-16 (third round, the big land): "@poi_<kind>" (landmark, lookout, oldden, spring, plant, hcamp,
			# border, cave, trailhead...) looks at the first place of that kind; "@mountain" at Skyfang from its foot;
			# "@peak" from the summit, looking south over the land; "@map" / "@mapzoom" the map half walked, a mark set.
			if parts[3].begins_with("poi_"):
				for pl in game.engine.places:
					if str(pl.kind) == parts[3].substr(4):
						stare = pl.p
						at = game.engine.terrain.dry_spot(pl.p + Vector2(500, 750))
						break
			# (fourth round) "@enc<N>": encounter N's scene from close by; "@inden" / "@inold" / "@incave": inside the
			# home den's / the first old den's / the first hidden cave's hollow, looking out of its mouth.
			if parts[3].begins_with("enc") and parts[3].substr(3).is_valid_int():
				for pl in game.engine.places:
					if str(pl.kind) == "encounter" and int(pl.n) == int(parts[3].substr(3)):
						stare = pl.p
						at = game.engine.terrain.dry_spot(pl.p + Vector2(420, 620))
						break
			if parts[3] in ["inden", "inold", "incave"] and not game.engine.hollows.is_empty():
				var want_k: String = {"inden": "den", "inold": "oldden", "incave": "cave"}[parts[3]]
				for hh in game.engine.hollows:
					if str(hh.kind) == want_k:
						at = (hh.c as Vector2) + Vector2.from_angle(float(hh.mouth) + PI) * 90.0
						stare = (hh.c as Vector2) + Vector2.from_angle(float(hh.mouth)) * 900.0
						break
			if parts[3] == "mountain" and game.engine.terrain.peak.x >= 0.0:
				var tp: Vector2 = game.engine.terrain.peak
				stare = tp
				at = game.engine.terrain.dry_spot(tp + Vector2(0.55, 0.85).normalized() * game.engine.terrain.peak_r * 1.7)
			if parts[3] == "peak" and game.engine.terrain.peak.x >= 0.0:
				at = game.engine.terrain.peak + Vector2(0, 160)
				stare = at + Vector2(1500, 9000)
			# 2026-12-16 (second round): "@site_farm" / "@site_cabin" / "@site_mill" / "@site_camp" / "@site_tower" /
			# "@site_bridge" / "@site_pasture"; "@bear" (standing up); "@hunter"; "@dog"; "@steppe"; "@thing" (one lying
			# out); "@denfull" (all eight home); "@sheep" / "@cow" / "@boar" / "@muskox" / "@caribou" / "@chicken".
			# A fifth part sets the weather or the hour: "@rain", "@storm", "@fog", "@cloudy", "@night", "@dusk".
			if game.engine.wild != null:
				for rg in game.engine.regions:
					game.engine.open_region(rg.id)
				var w = game.engine.wild
				if parts[3].begins_with("site_"):
					for pl in game.engine.places:
						if str(pl.id) == parts[3]:
							stare = pl.p
							at = game.engine.terrain.dry_spot(pl.p + Vector2(900, 1400))
				if parts[3] == "bear" and w.bears.size() > 0:
					var b0: Dictionary = w.bears[1]
					b0.p = game.engine.terrain.dry_spot(b0.den + Vector2(0, 500))
					b0.mode = "warn"
					b0.t = -100.0
					stare = b0.p
					at = b0.p + Vector2(450, 380)
				if parts[3] == "hunter" and w.people.size() > 0:
					stare = w.people[0].p
					at = stare + Vector2(380, 300)
					w.people[0].aim_t = 0.5
				if parts[3] == "dog" and w.dogs.size() > 0:
					stare = w.dogs[0].p
					at = stare + Vector2(360, 260)
				if parts[3] == "steppe":
					at = game.engine.terrain.dry_spot(Vector2(9800, 4600) * game.engine.map_k)
					stare = at + Vector2(2000, -1500)
				if parts[3] == "thing" and w.things.size() > 0:
					stare = w.things[0].p
					at = stare + Vector2(300, 220)
				if parts[3] == "denfull":
					for th in w.things:
						th.state = 2
					stare = game.engine.den
					at = game.engine.den + Vector2(300, 420)
				# for sp2 in ["sheep", "cow", "boar", "muskox", "caribou", "chicken"]:
				for sp2 in ["sheep", "cow", "boar", "muskox", "caribou", "chicken", "moose", "seal", "crab"]:   # 2026-12-28: + the shore's
					if parts[3] == sp2:
						for hh in game.engine.herd:
							if str(hh.sp) == sp2:
								at = game.engine.terrain.dry_spot(hh.p + Vector2(420, 260))
								stare = hh.p
								break
				if parts.size() > 4:
					if parts[4] in ["rain", "storm", "fog", "cloudy", "clear"]:
						w.set_weather(parts[4], [])
						w.wx_k = 1.0
						w.wx_t = 9999.0
						if game.world != null:
							game.world.wild3d._wxv = {"cl": {"cloudy": 0.55, "fog": 0.5, "rain": 0.85, "storm": 1.0}.get(parts[4], 0.0), "dark": {"cloudy": 0.2, "fog": 0.25, "rain": 0.4, "storm": 0.58}.get(parts[4], 0.0), "fog": {"fog": 1.0, "rain": 0.45, "storm": 0.6, "cloudy": 0.1}.get(parts[4], 0.0)}
					if parts[4] == "night":
						game.engine.clock = 0.8
					if parts[4] == "dusk":
						game.engine.clock = 0.63
			if parts[3] == "horse":
				for hh in game.engine.herd:
					if str(hh.sp) == "horse":
						at = hh.p + Vector2(380, 240)
						stare = hh.p
						break
			# "@bugs" (2026-12-16): butterflies, bees, dragonflies (by day) or fireflies, moths ("@bugs@dusk" / "@bugs@night")
			# put down just ahead (dragonflies only stay where there is water).
			if parts[3] == "bugs":
				at = game.engine.terrain.dry_spot(game.engine.den + Vector2(1600, 900))
				stare = at + Vector2(0, -900)
			# 2026-12-22 (the season, the far trees): "@look_<spot>" = ONE picture standing still at a fixed spot, saved as
			# <out>/<spot>[_<hour or weather>].png: look_meadow (by the home den), look_westwood (dense forest), look_edge (a
			# wood seen across open ground: the near / far tree tiers), look_farm, look_steppe, look_snowline (the first snow,
			# seen from the warm side), look_snow (the Snowpeaks), look_valley (from a rise over the home valley).
			if parts[3].begins_with("look_"):
				for rg in game.engine.regions:
					game.engine.open_region(rg.id)
				var ls: Array = _look_spot(parts[3].substr(5))
				at = ls[0]
				stare = ls[1]
				var hour: float = 0.3
				if parts.size() > 4 and parts[4] == "dusk":
					hour = 0.615
				elif parts.size() > 4 and parts[4] == "night":
					hour = 0.8
				elif parts.size() > 4 and parts[4] == "dawn":
					hour = 0.03
				elif parts.size() > 4 and parts[4] == "high":
					hour = 0.55    # high water, late in the day
				elif parts.size() > 4 and parts[4] == "mid":
					hour = 0.425   # the mean tide, coming in
				elif parts.size() > 4 and parts[4] == "low":
					hour = 0.3     # low water
				for i in 70:
					game.engine.hero.p = at
					game.engine.hero.v = Vector2.ZERO
					game.engine.hero.face = (stare - at).normalized()
					game.engine.clock = hour
					if game.world != null:
						game.world.cam_yaw = atan2(game.engine.hero.face.x, game.engine.hero.face.y)
						if i < 3:
							game.world.snap()
					await process_frame
				game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s%s.png" % [parts[3].substr(5), ("_" + parts[4]) if parts.size() > 4 else ""]))
				print("SHOT ", parts[3], " pos=", at, " fps=", Engine.get_frames_per_second())
				continue
			game.engine.hero.p = at
			if parts[3] == "bugs" and game.world != null:
				var w3 = game.world.wild3d
				var fw: Vector2 = (stare - at).normalized()
				var j := 0
				for a in w3._amb:
					if str(a.kind) in ["butterfly", "firefly", "dragonfly", "bee", "moth"]:
						var bp: Vector2 = at + fw * randf_range(150.0, 600.0) + fw.orthogonal() * randf_range(-300.0, 300.0)
						a.p = game.world.to3(bp, {"butterfly": 0.2, "bee": 0.5, "moth": 1.2, "dragonfly": 1.0}.get(str(a.kind), 0.4))
						a.home = a.p
						a.to = a.p
						a.seed = float(j)
						a.state = 1 if j % 2 == 0 else 4
						a.n.visible = true
						a.n.position = a.p
						j += 1
			if stare != Vector2.ZERO and game.world != null:
				game.engine.hero.face = (stare - at).normalized()
				game.world.cam_yaw = atan2(game.engine.hero.face.x, game.engine.hero.face.y)
			if game.world != null:
				game.world.snap()
		for q in 4:
			for i in 50:
				# Run toward the current order marker (or prey), a cheap autopilot.
				var mk = game.engine.order_marker()
				var dirv := Vector2.RIGHT.rotated(q * 1.3 + game.engine.time * 0.2)
				if mk != null:
					dirv = (mk - game.engine.hero.p).normalized()
				# "@scent": run along the scent path; "@nose": the same with Sense held on.
				if parts.size() > 3 and (parts[3] == "scent" or parts[3] == "nose"):
					if parts[3] == "nose":
						game.engine.sense_t = 2.0
					game.engine.scent_t = 10.0
					var sp: PackedVector2Array = game.engine.scent.pts
					if sp.size() > 1:
						dirv = (sp[1] - game.engine.hero.p).normalized()
						game.engine.hero.face = dirv
				Input.action_release("ui_accept")
				game.engine.hero.v = dirv * 300.0 if stare == Vector2.ZERO else Vector2.ZERO
				await process_frame
			# "@bite": holding the first animal (needs the PC buttons); "@menu": the wolf icon's pop-out; "@options".
			if parts.size() > 3 and parts[3] == "bite" and game.engine.herd.size() > 0 and game.pc_keys.has("a"):
				var prey: Dictionary = game.engine.herd[0]
				game.pc_keys["a"].toggle_mode = true
				game.pc_keys["a"].button_pressed = true
				for j in 14 + q * 5:
					prey.stam = 0.0
					prey.kick_t = 2.0
					game.engine.hero.p = prey.p + Vector2(60, 30)
					game.engine.hero.v = Vector2.ZERO
					await process_frame
			if parts.size() > 3 and parts[3] == "menu":
				if not game.menu_pop.visible:
					game._toggle_menu_pop()
				await _wait(3)
			if parts.size() > 3 and parts[3] == "options" and q == 3:
				game._pop_options()
				await _wait(12)
			# "@sneak": creeping; "@howl": mid-howl.
			if parts.size() > 3 and parts[3] == "sneak":
				game.sneak_on = true
				for j in 40:
					game.engine.hero.v = game.engine.hero.face * 120.0
					await process_frame
			if parts.size() > 3 and parts[3] == "howl":
				game._howl()
				await _wait(6)
			# "@wheel": the command wheel open; "@win" / "@lose": the result card (last frame).
			if parts.size() > 3 and (parts[3] == "map" or parts[3] == "mapzoom") and q == 2 and not game.map_open:
				var k_pl := 0
				for pl in game.engine.places:   # as if half the land had been walked (2026-12-16: half found, a third more shown)
					k_pl += 1
					if not str(pl.id).begins_with("rival") and not bool(pl.get("hidden", false)):
						pl.found = k_pl % 2 == 0
						pl.seen = k_pl % 3 != 0
				game.engine.marker = game.engine.hero.p + Vector2(9000, -6000)
				game._toggle_map()
				if parts[3] == "mapzoom":
					game.map_zoom = 3.0
					game._map_dirty = true
			# "@night" / "@dusk": the open world's clock set to that hour; "@skill": the line a grown skill shows.
			if parts.size() > 3 and parts[3] == "night":
				game.engine.clock = 0.8
			if parts.size() > 3 and parts[3] == "dusk":
				game.engine.clock = 0.61
			if parts.size() > 3 and parts[3] == "skill" and q == 2:
				game.engine.skill_xp = {"agility": 130.0, "speed": 300.0, "sneak": 60.0}
				game._handle([["skill", "agility", 3]])
			if parts.size() > 3 and parts[3] == "hurt":
				game.engine.hero.hp = game.engine.hero.max_hp * 0.55
				game.engine.hunger = 30.0
				game.engine.thirst = 35.0
				game.engine.hero.stam = game.engine.hero.max_stam * 0.4
			if parts.size() > 3 and parts[3] == "wheel":
				game.wheel_open = true
				game.wheel_idle = 0.0
				await _wait(3)
			if parts.size() > 3 and (parts[3] == "win" or parts[3] == "lose") and q == 3:
				game.engine._finish(parts[3] if parts[3] == "win" else "loss", "" if parts[3] == "win" else "den", [])
				game.over_t = 5.0
				await _wait(8)
			game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s%s_v%d_%d.png" % [id, ("_" + parts[3]) if parts.size() > 3 else "", game.view_i, q]))
			print("SHOT ", id, " ", q, " pos=", game.engine.hero.p, " order=", game.engine.order_i, " fps=", Engine.get_frames_per_second())
	game.started = false
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wolf_pack_save.json"))
	quit()
