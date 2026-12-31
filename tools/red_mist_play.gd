extends SceneTree
## Plays the real Red Mist scene and takes pictures of it (the game itself, HUD and all; red_mist_shots.gd = the world alone).
##   python tools/solo_run.py "" res://tools/red_mist_play.gd <folder> <contract> <steps> [skin] [gfx 0..3] --size 1280x720 --timeout 60 --renderer forward_plus
## steps, commas between: landing, brief, cN (contract N, 0-based), eye, scope (on the nearest guard), scopeN (zoom N), officer, fire, waitN (seconds), cam (a bullet-cam
## shot on the officer, pictures on the way), fight, marksman, boom, lamp / lampeye (the searchlight on the hide), bolt (lightning), miss (a round falls short), bench (times 40 frames), shade (saves the shadow picture), pause, survival. Every line it prints begins with SHOT.
const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
var g
var out := ""
var steps: PackedStringArray
var i := 0
var wait := 6
var n := 0
var cams := 0
var shot := 0
var bench := 0
var ts: Array[float] = []
var last := 0
func _initialize() -> void:
	print("STARTED at %d ms" % Time.get_ticks_msec())
	var a := OS.get_cmdline_user_args()
	out = a[0]
	steps = a[2].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	g = load("res://scenes/games/red_mist/red_mist.tscn").instantiate()
	root.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.prefs["gfx"] = int(a[4]) if a.size() > 4 else 0
	g.progress["reached"] = 29
	if a.size() > 3 and a[3] == "voodoo":
		g._set_skin("voodoo")
	set_meta("c", int(a[1]))
	print("SCENE at %d ms" % Time.get_ticks_msec())
func _pic(what: String) -> void:
	var im := root.get_texture().get_image()
	im.save_jpg("%s/%02d_%s.jpg" % [out, shot, what], 0.9)
	print("SHOT %02d %s %s at %d ms, %d fps, 3D x%.2f" % [shot, what, im.get_size(), Time.get_ticks_msec(), Engine.get_frames_per_second(), g.vp.scaling_3d_scale])
	shot += 1
func _at(tg: Dictionary, z: float) -> void:
	var u := E.upm(float(tg.d))
	g.zoom_target = z; g.zoom = z
	g.cam = g.engine.target_pos(tg) - Vector2(0, 1.2 * u)
func _pick(officer: bool) -> Dictionary:
	var best := {}
	for tg in g.engine.targets:
		if g.engine._live(tg) and not tg.civ and (not officer or tg.primary) and (best.is_empty() or float(tg.d) < float(best.d)):
			best = tg
	return best
func _process(_d: float) -> bool:
	n += 1
	if bench > 0:
		var now := Time.get_ticks_usec()
		if bench <= 40: ts.append((now - last) / 1000.0)
		last = now
		bench -= 1
		if bench == 0:
			ts.sort()
			print("BENCH after %s: %s %.1f ms a frame (worst %.1f)" % [steps[i - 2], g.engine.loc, ts[ts.size() / 2], ts[-1]])
			ts.clear()
		return false
	if cams > 0:
		if n % 5 == 0:
			_pic("cam%d" % n)
			cams -= 1
			if g.bcam.is_empty(): cams = 0
		return false
	if n < wait or g._load_step > 0:
		return false
	if OS.get_cmdline_user_args().size() > 3 and OS.get_cmdline_user_args()[3] == "voodoo" and g.skin != "voodoo":
		g._set_skin("voodoo")             # the kit sets the saved skin when the scene is ready: after that
		n = 0
		return false
	if i > 0:
		_pic(steps[i - 1])
	if i >= steps.size():
		return true
	var s := steps[i]
	i += 1
	n = 0
	wait = 8
	if s == "landing": pass
	elif s == "brief": g.home.play_now(g._start_contract.bind(get_meta("c"))); wait = 14
	elif s.begins_with("c") and s.substr(1).is_valid_int(): g.home.play_now(g._start_contract.bind(int(s.substr(1)))); wait = 14
	elif s == "survival": g.home.play_now(g._start_survival); wait = 14
	elif s == "eye":
		if g.briefing: g._on_begin()
		g.zoom_target = 1.0; wait = 16
	elif s.begins_with("scope"): _at(_pick(false), float(s.substr(5)) if s.length() > 5 else 8.0); wait = 12
	elif s == "officer": _at(_pick(true), 14.0); wait = 12
	elif s == "fire": g._fire(); wait = 2
	elif s.begins_with("wait"): wait = int(float(s.substr(4)) * maxf(Engine.get_frames_per_second(), 5.0))
	elif s == "fight":                         # shots into the ground start it; the marksman's aim is far on
		g.engine._start_combat()
		for tg in g.engine.targets:
			if tg.get("marksman", false): tg.aim_t = E.SNIPE_S[g.level] - E.GLINT_S - 1.0
		g.zoom_target = 1.0; wait = int(2.5 * maxf(Engine.get_frames_per_second(), 8.0))
	elif s.begins_with("look"):                # lookX_Y: the middle of the view (picture units), at the naked eye
		g.zoom_target = 1.0; g.zoom = 1.0; g.cam = Vector2(float(s.substr(4).get_slice("_", 0)), float(s.substr(4).get_slice("_", 1))); wait = 8
	elif s.begins_with("noise"):               # noiseplane, noisetrain...: its start is now
		var k := s.substr(5)
		var at: float = g.engine.noise_state(k)[1]
		g.engine.t += at + float(E.NOISE[k].lasts) * 0.5; wait = 10
	elif s.begins_with("thing"):               # thingcar, thingsiren: through the scope on one
		var kind := s.substr(5)
		for pr in g.engine.props:
			if pr.kind == kind:
				_at(pr, 7.0); g.cam = g._tag_world(pr, false); break
		wait = 12
	elif s == "tagcar":                        # through the scope on a parked vehicle or the siren, and tag it
		for pr in g.engine.props:
			if pr.kind in ["car", "siren"]:
				_at(pr, 6.0); g.cam = g._tag_world(pr, false); g._tag(); break
		wait = 10
	elif s == "tagsite":
		for pr in g.engine.props:
			if pr.kind == "site" and str(pr.t) in ["cabin", "hut", "tower", "tank", "block"]:
				g.zoom_target = 6.0; g.zoom = 6.0; g.cam = g._tag_world(pr, false); g.engine.breath_t = E.BREATH * 0.9; g._tag(); break
		wait = 10
	elif s == "kill":                          # tagged, then taken with a head shot: what the side card says
		var tg := _pick(false)
		g.tagged[int(tg.id)] = true
		g.engine._down(tg, true, 232, float(tg.d))
		wait = 6
	elif s == "options": g._on_pause(); g.home._show_options(); wait = 14
	elif s == "marksman":
		for tg in g.engine.targets:
			if tg.get("marksman", false): _at(tg, 14.0)
	elif s in ["lamp", "lampeye"]:             # the searchlight turned on to the hide: through the scope, or not
		for pr in g.engine.props:
			if pr.kind == "search":
				pr.phase = 12.6 - g.engine.t
				if s == "lamp": _at(pr, 5.0)
				else: g.zoom_target = 1.0
		wait = 5
	elif s == "bolt": g.flash_t = 0.01; wait = 1
	elif s == "miss": g._kick_up(500.0, 1.0); g.view.fx.incoming(g.view.people[int(_pick(false).id)].muzzle(), false); wait = 1
	elif s in ["boom", "boomt"]:
		for pr in g.engine.props:
			if pr.kind == "drum" and pr.alive:
				pr.alive = false; g.engine._blast(pr); _at(pr, 5.0); break
		wait = 1 if s == "boomt" else 6
		if s == "boomt": bench = 41          # timed from the first frame of it
	elif s.begins_with("off_") or s.begins_with("on_"):      # what does a part cost? off_x,bench,on_x,bench
		var on := s.begins_with("on_")
		match s.get_slice("_", 1):
			"fx": g.view.fx.visible = on
			"air": g.precip_layer.visible = on
			"gun": g.rifle_layer.visible = on; g.lip_layer.visible = on
			"grade": g.grade_rect.visible = on
			"people":
				for id in g.view.people: g.view.people[id].visible = on
			"land":
				for c in g.view.stage.get_children():
					if c is MeshInstance3D and c.material_override == g.view.land_mat: c.visible = on
			"shades":
				for mi in g.view.find_children("*", "GeometryInstance3D", true, false):
					if not on and mi.material_overlay != null: mi.set_meta("ov", mi.material_overlay); mi.material_overlay = null
					elif on and mi.has_meta("ov"): mi.material_overlay = mi.get_meta("ov")
		wait = 3
	elif s == "bench": bench = 46          # the true cost of a frame: the middle of 40 of them
	elif s == "shade":                         # the baked shadows (red_mist_shade.gd)
		if g.view.shade_vp.img != null: g.view.shade_vp.img.save_png(out + "/shade%d.png" % shot)
	elif s == "pause": g._on_pause(); wait = 12
	elif s == "cam":
		var tg := _pick(true)
		if tg.is_empty(): tg = _pick(false)
		g.engine.wind_base = 0.0; g.engine.wind = 0.0
		tg.state = "idle"; tg.st = 9.0; tg.speed = 0.0
		g.engine.breath_t = E.BREATH * 0.9; g.engine.heart = 68.0
		_at(tg, 14.0)
		var hold: Vector2 = g._hold_point(tg)
		g.cam = hold - g.engine.sway_mils() * E.MIL
		g._fire()
		print("SHOT fired at %d m: bullet cam %s" % [int(tg.d), not g.bcam.is_empty()])
		cams = 14; n = 0; wait = 5
	return false
