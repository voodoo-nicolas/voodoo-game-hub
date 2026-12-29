extends SceneTree

## Stonewater scene smoke test: builds the Landing, the Campaign / briefing / Quick Mission
## cards, starts campaign and quick missions, runs frames, finishes missions, checks the
## result dialog, rank promotion, save and resume.
## godot --headless --path . --script res://tools/test_wolf_pack_game.gd
## It writes the game's own user:// saves, so it backs them up first and puts them back.

const SCENE := "res://scenes/games/wolf_pack/wolf_pack.tscn"
# const FILES := ["user://wolf_pack_save.json", "user://wolf_pack_campaign.json"]
# 2026-12-28: the open world is started below, so its save and the game's stats are kept safe too.
const FILES := ["user://wolf_pack_save.json", "user://wolf_pack_campaign.json", "user://wolf_pack_world.json", "user://stats_wolf_pack.json"]

var fails := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FAIL ", msg)
		fails += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var backup := {}
	for f in FILES:
		if FileAccess.file_exists(f):
			backup[f] = FileAccess.get_file_as_bytes(f)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var g = load(SCENE).instantiate()
	root.add_child(g)
	for _i in 5:
		await process_frame
	check(g.engine != null and g.home != null, "scene built")
	# Cards build without errors.
	g._open_campaign()
	g._open_briefing(0)
	g._open_quick()
	g._q_pick_type_b(3)
	g._q_pick_role(3)
	check(g.q_type == g.Data.TYPE_ORDER.size() and g.q_role == 3, "quick picks (Random type, scout)")
	await process_frame
	# A campaign mission as the alpha (c12: bring down two animals).
	g.home.hide_home()
	g.get_tree().paused = false
	g._start_setup({"kind": "campaign", "mission": "c12", "rank": 4})
	check(g.started and g.engine.mission.id == "c12", "campaign mission started")
	for _i in 90:
		await process_frame
	check(g.engine.time > 0.5, "time advances (%.2f)" % g.engine.time)
	# The calm screen: the emblem's state follows the engine, the goal line holds the open goal.
	check(g._goal_lines.size() == 1 and g.goal_t > 0.0, "goal line up at the start")
	check(g.world != null and g.world.air != null and g.world.look.has("mist"), "the air is built")
	g._save_game()
	check(FileAccess.file_exists("user://wolf_pack_save.json"), "saved")
	check(g._resume_text().begins_with(g.tr("Campaign")), "resume text: " + g._resume_text())
	g.engine.time = 0.0
	g._load_saved_game()
	check(g.started and absf(g.engine.time - 0.0) < 100.0, "resume ok")
	# Win it: c12 is a chain of stages now (2026-12-13); jump to the last one, Howl Point, and howl there.
	g.engine.order_i = g.engine.orders.size() - 1
	g.engine.order_count = g.engine.orders.size() - 1
	g.engine.hero.p = g.engine.landmark + Vector2(150, 0)
	g.engine.howl_tap()
	for _i in 3:
		await process_frame
	check(g.engine.is_over() and g.engine.outcome == "win", "mission won at Howl Point")
	g.over_t = 5.0
	await process_frame
	await process_frame
	check(g.result_recorded, "result shown")
	check(int(g.camp.renown) >= 100, "renown paid: %d" % int(g.camp.renown))
	check(g.camp.done.has("c12"), "c12 stored")
	check(is_instance_valid(g.end_dialog) and g.end_dialog.visible, "result dialog visible")
	print("message: ", str(g.end_dialog.get_meta("text")).replace("\n", " | "))
	# Rank is the story: the last pup mission (c17) done = promoted to Scout. A mission added to an
	# earlier act later must not take a rank away (c12 above is already won: the rank stays Alpha).
	check(g._rank() == 4, "rank never falls below a mission already won (%d)" % g._rank())
	g.camp.done = {"c01": {"stars": 1, "best": 10.0}, "c02": {"stars": 1, "best": 10.0}, "c03": {"stars": 1, "best": 10.0}}
	check(g._rank() == 0, "a pup until act I is done")
	g._start_setup({"kind": "campaign", "mission": "c17", "rank": 0})
	for _i in 30:
		await process_frame
	check(g.engine.scent.pts.size() == 0 and g.engine.scent_lit() <= 0.0, "no trail before a Sense")
	g.engine.sense()
	for _i in 40:
		await process_frame
	check(g.engine.scent.pts.size() >= 2 and g.engine.scent.kind == "goal" and g.engine.scent_lit() >= 1.0, "a Sense shows the alpha's tracks")
	g.engine._finish("win", "", [])
	g.over_t = 5.0
	await process_frame
	await process_frame
	check(g._rank() == 1, "promoted to Scout")
	check("Promoted" in str(g.end_dialog.get_meta("text")), "promotion text")
	# Quick missions: every role on every type runs frames without errors.
	var n := 0
	for ty in range(5):
		for ro in range(4):
			g._start_quick(ty, ro)
			for _i in 6:
				await process_frame
			check(g.started and g.engine.mission.id == "quick", "quick %d/%d started" % [ty, ro])
			g.engine.sense()
			g.engine.set_command("guard")
			g.wheel_open = (n % 2 == 0)
			n += 1
			await process_frame
			g.wheel_open = false
	# Every new mission (2026-12-13) starts and runs under its own sky.
	for id in ["c18", "c19", "c20", "c21", "c22", "c23", "c24", "c25"]:
		g._start_setup({"kind": "campaign", "mission": id, "rank": int(g.Data.mission(id).rank)})
		for _i in 8:
			await process_frame
		check(g.started and g.engine.mission.id == id and not g.engine.over, "%s runs" % id)
	# Quick missions can be failed and retried.
	g._start_quick(0, 0)
	g.engine._finish("fail", "den", [])
	g.over_t = 5.0
	await process_frame
	await process_frame
	check("failed" in str(g.end_dialog.get_meta("text")), "fail text")
	g._restart()
	await process_frame
	check(g.started and not g.engine.over, "retry restarts")
	# A full minute of simulated play, with Strike and Sprint input, on the biggest map.
	g._start_setup({"kind": "campaign", "mission": "c16", "rank": 4})
	for _i in 120:
		await process_frame
	check(g.engine.time > 0.5 and not g.engine.over, "finale map runs")
	# The Saltwind Shore in the open world (2026-12-28): its sounds and what its badges count.
	g._new_world()
	for _i in 30:
		await process_frame
	var t = g.engine.terrain
	check(g.started and g.engine.free and int(t.shore_rows) > 0, "the open world runs, with its shore")
	for sname in ["surf", "marsh", "gull_1", "gull_2", "gull_3", "seal_bark"]:
		check(g._sea_stream(sname, sname in ["surf", "marsh"]) != null, "sea sound %s loads" % sname)
	var beach := Vector2.ZERO
	for yy in range(int(t.shore_y0), int(t.gh)):
		for xx in range(0, int(t.gw), 3):
			var bp: Vector2 = Vector2(xx, yy) * float(t.CELL)
			var bc: float = t.coast_at(bp)
			if beach == Vector2.ZERO and bc > -0.05 and bc < -0.02 and not t.is_sea(bp):
				beach = bp
	check(beach != Vector2.ZERO, "a spot on the beach")
	check(g.sea_near(beach) > 0.9 and g.sea_near(g.engine.den) == 0.0, "the surf is loud on the beach (%.2f) and silent at the den (%.2f)" % [g.sea_near(beach), g.sea_near(g.engine.den)])
	g.engine.hero.p = beach
	for _i in 30:
		await process_frame
	check(g._sea_snd != null and g._sea_snd.playing and g._sea_snd.volume_db > -59.0, "the surf plays on the beach")
	g.engine.hero.p = g.engine.den
	var gone := false
	for _i in 900:
		await process_frame
		if g._sea_snd == null:
			gone = true
			break
	check(gone, "the surf fades out and stops back at the den")
	var rg: Dictionary = g.engine.region("shore")
	var took := 0
	for fd in g.engine.finds:
		if took < 12 and (rg.rect as Rect2).has_point(fd.p):
			fd.got = true
			took += 1
	g.engine.kills_by["moose"] = 1
	for pl in g.engine.places:
		if str(pl.kind) == "lighthouse":
			pl.found = true
	g._shore_stats()
	var st: Dictionary = g.info.stats
	check(int(st.get("Shore things found", 0)) == 12 and int(st.get("Moose caught", 0)) == 1 and int(st.get("Lighthouse reached", 0)) == 1,
		"shore stats counted (%s / %s / %s)" % [str(st.get("Shore things found")), str(st.get("Moose caught")), str(st.get("Lighthouse reached"))])
	var help = load("res://scripts/games/wolf_pack/wolf_pack_help.gd")
	var ids: Array = []
	for a in help.ACHIEVEMENTS:
		ids.append(str(a.id))
		if str(a.id) in ["salt_wind", "lighthouse", "beachcomber", "marsh_king"]:
			check(str(a.key) in help.STATS and str(a.key) in help.NO_TIER_BADGES, "badge %s counts a listed stat with no tier badges of its own" % str(a.id))
	check("salt_wind" in ids and "lighthouse" in ids and "beachcomber" in ids and "marsh_king" in ids, "the four shore badges are listed")
	# check(g.engine.regions.size() == 5, "five lands to open (Salt on the Wind asks for all five): %d" % g.engine.regions.size())
	# 2026-12-29: the Far Isles are a sixth. Their Sea Mark stands on the shore, so the fifth land a wolf opens is
	# the shore or the isles: the badge still means "it has reached the sea".
	check(g.engine.regions.size() == 6 and str(g.engine.regions[5].id) == "isles" and str(g.engine.region_at(g.engine.regions[5].pass)) == "shore", "six lands to open; the isles' mark stands on the shore (Salt on the Wind asks for five): %d" % g.engine.regions.size())
	# The rising-tide warning out on the Drowned Road: said once when the water turns under a wolf on a sand bar,
	# not on the beach, not while the tide falls.
	var tt = g.engine.terrain
	var road := Vector2.ZERO
	for s in 41:
		var q: Vector2 = (Vector2(4900, 14900).lerp(Vector2(4500, 15380), s / 40.0)) * float(g.engine.map_k)
		if road == Vector2.ZERO and float(tt.water0_at(q)) > 0.08 and float(tt.water0_at(q)) <= 0.22:
			road = q
	check(road != Vector2.ZERO, "tide warning: a spot on the Drowned Road to stand on")
	tt.tide_on = true
	tt.tide = -0.9
	g._tide_was = -0.9
	g._tide_warned = false
	g.banner = ""
	g._tide_watch_t = 0.0
	g._tide_watch(0.1, {"p": road})
	check(g.banner == "", "tide warning: nothing while the water stands")
	tt.tide = -0.6
	g._tide_watch_t = 0.0
	g._tide_watch(0.1, {"p": g.engine.den})
	check(g.banner == "", "tide warning: nothing for a wolf at home")
	tt.tide = -0.5
	g._tide_watch_t = 0.0
	g._tide_watch(0.1, {"p": road})
	check(g.banner.begins_with("The tide has turned") or g.banner.begins_with("La marea"), "tide warning: said to a wolf on the sand bar when the tide comes in (%s)" % g.banner)
	g.banner = ""
	tt.tide = -0.4
	g._tide_watch_t = 0.0
	g._tide_watch(0.1, {"p": road})
	check(g.banner == "", "tide warning: said once a tide")
	tt.tide = 0.0
	# The tide and the swimming in the picture (2026-12-29): the sea's sheet is told the level, the sea's height is
	# the tide's, a wolf in deep water rides low in it and stands on the ground again when it is out.
	var wd = g.world
	check(wd != null and wd.has_method("sea_y"), "the 3D world is there, with a sea level")
	if wd != null and wd.has_method("sea_y"):
		var E2 = g.E
		g.engine.clock = E2.TIDE_LOW_AT
		for _i in 6:
			await process_frame
		var y_low: float = wd.sea_y()
		check(float(g.engine.tide) < -0.99 and absf(y_low - (float(t.sea0) - float(t.TIDE_H)) * wd.HS) < 0.002, "low water: the sea stands %.2f m under its mean level" % (wd.sea0_y() - y_low))
		check(wd._water_mat != null and absf(float(wd._water_mat.get_shader_parameter("sea_y")) - y_low) < 0.005, "the water's material is told the sea's level")
		var deep := Vector2(float(t.world.x) * 0.5, float(t.world.y) - 600.0)
		var flat := Vector2.ZERO
		for yy in range(int(t.shore_y0), int(t.gh)):
			var fp: Vector2 = Vector2(float(t.gw / 2), float(yy)) * float(t.CELL)
			if flat == Vector2.ZERO and float(t.coast_at(fp)) > 0.008 and float(t.coast_at(fp)) < 0.02:
				flat = fp
		check(flat != Vector2.ZERO and wd.water_y(flat) == -INF and absf(float(wd.water_y(deep)) - y_low) < 0.0001, "low water: no sea over the flat, the deep sea at the tide's level")
		g.engine.clock = E2.TIDE_LOW_AT + 0.25
		for _i in 6:
			await process_frame
		var y_high: float = wd.sea_y()
		check(absf((y_high - y_low) - 2.0 * float(t.TIDE_H) * wd.HS) < 0.01, "high water is %.2f m above low water" % (y_high - y_low))
		check(flat != Vector2.ZERO and absf(float(wd.water_y(flat)) - y_high) < 0.0001, "high water: the sea is over the flat")
		var hn: Node3D = wd.wolves[g.engine.pack.size()]
		g.engine.hero.p = deep
		g.engine.hero.v = Vector2.ZERO
		for _i in 60:
			g.engine.hero.p = deep
			await process_frame
		check(float(hn.get_meta("swim", 0.0)) > 0.9 and hn.position.y < wd.sea_y() - 0.2 and hn.position.y > wd.sea_y() - 1.3, "the wolf swims in the deep sea: its feet %.2f m under the surface" % (wd.sea_y() - hn.position.y))
		g.engine.hero.p = g.engine.den
		for _i in 60:
			g.engine.hero.p = g.engine.den
			await process_frame
		check(float(hn.get_meta("swim", 0.0)) < 0.05 and absf(hn.position.y - float(wd.ground_y(g.engine.den))) < 0.08, "and stands on the ground again at the den")
	# Put the user's own saves back.
	for f in FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		if backup.has(f):
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_buffer(backup[f])
			fa.close()
	print("wolf_pack game test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
