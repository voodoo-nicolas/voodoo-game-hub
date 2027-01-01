extends Control

## Knot Untie: drag rope ends to free pegs until no ropes cross. Own design (2026-11-30).
## Landing menu style: S9 Arcade Marquee ("marquee", docs/MENU_STYLES.md): bright,
## playful title for a relaxed puzzle; Maze Paint (the game before) uses the ring.

const KuEngine = preload("res://scripts/games/knot_untie/knot_untie_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/knot_untie/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-16 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"tap": "rpg/cloth", "place": "impact/wood_light", "match": "reward/coin_short", "invalid": "ui/wrong"}
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [2026-12-16 audit] STANDARDS §18; APK-side, load() guarded
const Carousel = preload("res://scripts/games/knot_untie/knot_untie_carousel.gd")
const HomeKit = preload("res://scripts/games/knot_untie/home_kit.gd")
const Extras = preload("res://scripts/games/knot_untie/game_extras.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/knot_untie/knot_untie_help.gd")
const SAVE_PATH := "user://knot_untie_save.json"
const PROGRESS_PATH := "user://knot_untie_progress.json"
const ROPE_COLORS := [Color("ff4d4d"), Color("3d8bff"), Color("ffc93d"), Color("3ddc84"), Color("b45cff"), Color("ff7ac8"),
	Color("37d4e6"), Color("ff8a2e"), Color("9be23d"), Color("6d6dff"), Color("ffffff"), Color("c88a5a"), Color("ff5c9a"), Color("5cffd6")]

var info = null
var cloud: Node = null
var helped := false   # a 💡 was used in this one: it sets no records, for anybody
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var started := false
var mode := "campaign"
var progress := {"level": 1, "stars": {}, "daily": "", "streak": 0}
var skin := "classic"
var drag_rope := -1
var drag_end := 0
var drag_pos := Vector2.ZERO
var won_t := -1.0
var clock := 0.0
var vanish := {}  # rope -> seconds since it was sucked away (drawn shrinking into one end)
var help_bar: HBoxContainer
var tool_box: MarginContainer
const SEGS := 18
var sim := {}      # rope -> {"p","q": PackedVector2Array (verlet points), "len": rest length, "ea","eb": smoothed end positions}
var pairs: Array = []  # [i, j] of live ropes that cross (cached, rebuilt on every change)
var caught := {}   # rope -> seconds left of its glow: it holds down the rope the player just tried to pull out
var hubs := {}     # rope -> [{"h": point where it is hooked around / wound with rope "o", "o", "hook": bool}]
var _tex := {}     # cached generated textures (ring ends, nails, holes)

var field: Control
var title_label: Label
var moves_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/knot_untie/knot_untie_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = KuEngine.new()
	_load_progress()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("knot_untie", PROGRESS_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	engine.load_level(int(progress.level))
	_music("calm")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	extras = Extras.new(HomeKit)
	add_child(extras)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	extras.bare([pause_btn])   # §19f: no boxes
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	moves_label = Label.new()
	moves_label.add_theme_font_size_override("font_size", 22)
	moves_label.add_theme_color_override("font_color", HomeKit.DIM)
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(moves_label)
	var bar_gap := Control.new()  # same width as ⏸ so the title stays centred
	bar_gap.custom_minimum_size = Vector2(76, 64)
	bar.add_child(bar_gap)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)
	help_bar = HBoxContainer.new()
	help_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	help_bar.add_theme_constant_override("separation", 22)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_top", 6)
	bm.add_theme_constant_override("margin_bottom", 30)
	bm.add_child(help_bar)
	root.add_child(bm)
	tool_box = bm

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("Play again"), "action": _replay},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"no_rotate": true,  # portrait-locked
		"help": HELP,
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "cord", "play_color": Color("ffc83c"),  # STANDARDS §9.8a
		"accent": Color("ffc93d"),
		"subtitle": "Move the ends. Free every rope.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Levels"), "key": "campaign", "action": _start_campaign},
			{"text": "📅  " + tr("Daily knot"), "key": "daily", "action": _start_daily},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"play_sub": _play_text,
		"restart": _replay,
		"helps": [
			{"text": "💡 Loosen a rope", "how": "Moves one end of a tangled rope to a peg where it crosses fewer ropes (not counted as a move). That board then wins no stars and sets no records.", "action": _help_loosen},
			# One help per game (money model, 2026-12-25): the 💡 stays, ✂ and 🔓 went.
			# {"text": "✂ Cut a rope", "how": "Cuts away the rope that crosses the most others.", "action": _help_cut},
			# {"text": "🔓 Pull a nail", "how": "Frees the nailed ends of one rope so they can move.", "action": _help_unnail},
		],
		"board": "Knots untied",
		"board_note": "Knots untied without a hint.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "knot_untie", "in_run": func(): return started and won_t < 0.0, "hide": [field]})
	extras.tidy(end_dialog)
	extras.split(field, [tool_box], 0.3)
	extras.fitted.connect(_on_fit)
	# Sleek bar: four round icon buttons (undo, cut, unnail, loosen), nothing else under the board.
	var undo_btn := Button.new()
	undo_btn.focus_mode = Control.FOCUS_NONE
	undo_btn.text = "↶"
	undo_btn.pressed.connect(_undo)
	help_bar.add_child(_icon_button(undo_btn))
	# help_bar.add_child(_icon_button(home.help_button("✂", _help_cut)))
	# help_bar.add_child(_icon_button(home.help_button("🔓", _help_unnail)))
	help_bar.add_child(_icon_button(home.help_button("💡", _help_loosen)))
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _icon_button(b: Button) -> Button:
	b.custom_minimum_size = Vector2(92, 92)
	b.add_theme_font_size_override("font_size", 30)
	extras.bare([b], HomeKit.GOLD if b.text != "↶" else Color.WHITE)   # §19f: bare signs, no round boxes
	return b

# ---------- progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		for k in progress:
			if d.has(k):
				progress[k] = d[k]

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(int(progress.level) - 1, KuEngine.MAX_LEVEL)

## Cloud vs device (STANDARDS §18): the copy further along wins, then more stars.
func _progress_score(d: Dictionary) -> int:
	var total := 0
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			total += int(st[k])
	return int(d.get("level", 1)) * 10000 + total

## The cloud copy replaced the local file: read it again.
func _on_cloud_progress() -> void:
	_load_progress()

static func _today() -> String:
	return Time.get_date_string_from_system()

# ---------- flow ----------

func _start_campaign() -> void:
	mode = "campaign"
	_start_level(int(progress.level))

func _start_daily() -> void:
	mode = "daily"
	SaveUtil.delete(SAVE_PATH)
	var day_seed := hash(_today() + "knot")
	engine.load_seed({"shape": KuEngine.SHAPES[absi(day_seed) % KuEngine.SHAPES.size()], "size": 6, "ropes": 13, "scramble": 12, "reach": 3.6, "nails": 3}, day_seed)
	_begin()

func _start_level(lv: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(lv)
	if info and info.has_method("level_start"):  # [2026-12-16 audit] STANDARDS §6b: fails per level decide the win show
		info.level_start(lv)
	_begin()

func _begin() -> void:
	started = true
	helped = false
	won_t = -1.0
	drag_rope = -1
	vanish.clear()
	caught.clear()
	sim.clear()
	end_dialog.visible = false
	_update()

func _replay() -> void:
	if mode == "daily":
		_start_daily()
	else:
		_start_level(engine.level)

func _next_level() -> void:
	mode = "campaign"
	_start_level(int(progress.level))

func _rebuild_pairs() -> void:
	pairs.clear()
	for k in engine.tw:
		var ij: PackedStringArray = k.split(",")
		pairs.append([int(ij[0]), int(ij[1])])

func _update() -> void:
	_rebuild_pairs()
	title_label.text = tr("Daily knot") if mode == "daily" else tr("Level %d") % engine.level
	moves_label.text = tr("Moves %d · Par %d") % [engine.moves, engine.par] + "   " + tr("Ropes left: %d") % engine.alive()
	field.queue_redraw()

# ---------- input ----------

func _geom() -> Dictionary:
	var s := field.size
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in engine.pegs:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var span := (hi - lo).max(Vector2.ONE)
	# room for the rings at the edge: a third of a gap beyond the outer pegs on every side
	var gap := minf((s.x - 24.0) / (span.x + 0.8), (s.y - 24.0) / (span.y + 0.8))
	gap = minf(gap, minf(s.x, s.y) / 3.0)
	var o := (s - (hi - lo) * gap) / 2.0 - lo * gap
	return {"gap": gap, "o": o}

func _peg_screen(i: int, g: Dictionary) -> Vector2:
	return g.o + engine.peg_pos(i) * g.gap

func _peg_at(p: Vector2, g: Dictionary) -> int:
	var best := -1
	var bd: float = g.gap * 0.45
	for i in engine.peg_count():
		var d := _peg_screen(i, g).distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best

func _on_field_input(event: InputEvent) -> void:
	if not started or won_t >= 0.0:
		return
	var g := _geom()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var peg := _peg_at(event.position, g)
			if peg < 0:
				return
			var r: int = engine.occupied(peg)
			if r < 0:
				return
			var e := 0 if engine.ropes[r][0] == peg else 1
			if not engine.can_move(r, e):
				_sfx("invalid")
				return
			drag_rope = r
			drag_end = e
			drag_pos = _clamp_drag(event.position, g)
			engine.hold(r, e)  # picked up: it keeps its place in the weave, no passing through
			_sfx("tap")
			field.queue_redraw()
		elif drag_rope >= 0:
			var to := _peg_at(event.position, g)
			engine.drop()
			if engine.move_end(drag_rope, drag_end, to):
				_sfx("place")
			elif to >= 0 and engine.occupied(to) < 0 and not engine.can_reach(drag_rope, drag_end, to):
				_sfx("invalid")  # too far for this rope: it snaps back
			elif to >= 0 and to != engine.ropes[drag_rope][drag_end] and engine.occupied(to) < 0 and engine.can_move(drag_rope, drag_end):
				var by: int = engine.caught_by(drag_rope, drag_end, to)
				if by >= 0:  # it lies under that rope: it can't be pulled out, it springs back
					caught[by] = 0.9
					_sfx("invalid")
			drag_rope = -1
			_after_change()
	elif event is InputEventMouseMotion and drag_rope >= 0:
		drag_pos = _clamp_drag(event.position, g)
		engine.carry((drag_pos - g.o) / g.gap)  # the weave follows the hand: over what it crosses, still under what covered it
		field.queue_redraw()

## A rope with a max length can't be stretched past it: the end stops at the limit.
func _clamp_drag(pos: Vector2, g: Dictionary) -> Vector2:
	var lim: float = engine.max_len(drag_rope) if drag_rope >= 0 else INF
	if lim == INF:
		return pos
	var other := _peg_screen(engine.ropes[drag_rope][1 - drag_end], g)
	var d := pos - other
	var maxd: float = lim * g.gap
	return other + d.normalized() * maxd if d.length() > maxd else pos

## Sucks away the ropes nothing crosses any more, then checks the win.
func _after_change() -> void:
	var freed: Array = engine.settle()
	for r in freed:
		vanish[r] = 0.0
	if not freed.is_empty():
		_sfx("match")
	_update()
	_check_win()

func _undo() -> void:
	if started and won_t < 0.0 and engine.undo():
		vanish.clear()
		_update()

func _help_cut() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := -1
	var most := 0
	for r in engine.ropes.size():
		var n: int = engine.crossings_of(r)
		if n > most:
			most = n
			best = r
	if best < 0:
		return false
	engine.cut(best)
	vanish[best] = 0.0
	_after_change()
	return true

func _help_unnail() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := -1
	var most := -1
	for r in engine.ropes.size():
		if engine.gone[r] or (engine.can_move(r, 0) and engine.can_move(r, 1)):
			continue
		var n: int = engine.crossings_of(r)
		if n > most:
			most = n
			best = r
	if best < 0:
		return false
	engine.unnail(best)
	_update()
	return true

func _help_loosen() -> bool:
	if not started or won_t >= 0.0:
		return false
	var best := []
	var best_gain := 0
	for r in engine.ropes.size():
		if not engine.is_tangled(r):
			continue
		for e in 2:
			if not engine.can_move(r, e):
				continue
			for to in engine.peg_count():
				if engine.occupied(to) >= 0 or not engine.can_reach(r, e, to):
					continue
				var gain: int = engine.gain(r, e, to)
				if gain > best_gain:
					best_gain = gain
					best = [r, e, to]
	if best.is_empty():
		return false
	helped = true
	engine.nudge(best[0], best[1], best[2])
	_after_change()
	return true

func _check_win() -> void:
	if not engine.solved() or won_t >= 0.0:
		return
	won_t = 0.0
	started = false
	SaveUtil.delete(SAVE_PATH)
	var st: int = engine.stars()
	var msg := "★".repeat(st) + "☆".repeat(3 - st) + "\n" + tr("Moves %d · Par %d") % [engine.moves, engine.par]
	if helped:   # one rule for everybody: it opens the next level, no stars and no records
		msg = tr("Moves %d · Par %d") % [engine.moves, engine.par] + "\n" + tr("Solved with a hint: no records.")
		_sfx("win")
		if mode == "campaign" and engine.level >= int(progress.level):
			progress.level = mini(engine.level + 1, KuEngine.MAX_LEVEL)
			_save_progress()
		_end_soon(msg)
		return
	if info:
		info.result("win")
		info.add("Knots untied")
		info.add("Games played")
		if engine.moves <= engine.par:
			info.add("Par or better")
	else:
		_sfx("win")
	if mode == "campaign":
		progress.stars[str(engine.level)] = maxi(int(progress.stars.get(str(engine.level), 0)), st)
		if engine.level >= int(progress.level):
			progress.level = mini(engine.level + 1, KuEngine.MAX_LEVEL)
		if info:
			info.high("Highest level", engine.level)
	else:
		var day := _today()
		if str(progress.daily) != day:
			var yday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
			progress.streak = int(progress.streak) + 1 if str(progress.daily) == yday else 1
			progress.daily = day
			if info:
				info.high("Daily streak", int(progress.streak))
		msg += "\n" + tr("Daily streak: %d") % int(progress.streak)
	_save_progress()
	_end_soon(msg)

func _end_soon(msg: String) -> void:
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

func _process(delta: float) -> void:
	clock += delta
	if started or won_t >= 0.0 or not vanish.is_empty():
		_step_ropes(minf(delta, 1.0 / 30.0))
		field.queue_redraw()
	if not vanish.is_empty():
		for r in vanish.keys():
			vanish[r] += delta
			if vanish[r] > 0.5:
				vanish.erase(r)
		field.queue_redraw()
	if not caught.is_empty():
		for r in caught.keys():
			caught[r] -= delta
			if caught[r] <= 0.0:
				caught.erase(r)
		field.queue_redraw()
	if won_t >= 0.0:
		won_t += delta
		field.queue_redraw()

# ---------- rope physics ----------
# Each rope is a chain of points pinned at both ends. It is a little longer than the
# gap between its pegs, so it hangs, sways and curls like real rope, and it is springy:
# dragging an end far stretches it, letting go snaps it back.

func _end_pos(r: int, e: int, g: Dictionary) -> Vector2:
	if r == drag_rope and e == drag_end:
		return drag_pos
	return _peg_screen(engine.ropes[r][e], g)

func _new_sim(a: Vector2, b: Vector2, rest: float) -> Dictionary:
	var p := PackedVector2Array()
	for i in SEGS:
		p.append(a.lerp(b, float(i) / (SEGS - 1)) + Vector2(0, sin(PI * i / (SEGS - 1)) * rest * 0.04))
	return {"p": p, "q": p.duplicate(), "len": rest, "ea": a, "eb": b}

func _step_ropes(dt: float) -> void:
	if engine.ropes.is_empty() or field.size.x < 10.0:
		return
	var g := _geom()
	var gap: float = g.gap
	_find_hubs(g)
	var w := clampf(gap * 0.2, 9.0, 26.0)
	for r in engine.ropes.size():
		if engine.gone[r] and not vanish.has(r):
			continue
		var pa := _peg_screen(engine.ropes[r][0], g)
		var pb := _peg_screen(engine.ropes[r][1], g)
		# Nearly taut (2026-12-13): the rules look at the straight line between the pegs, so a
		# rope that hangs in a curve shows crossings that are not there, and hides real ones.
		var rest := pa.distance_to(pb) * 0.97  # a little short: pulled straight, like a stretched rubber rope
		var lim: float = engine.max_len(r)
		if lim != INF:
			rest = minf(rest, lim * gap)  # a limited rope never hangs longer than its max
		var a := _end_pos(r, 0, g)
		var b := _end_pos(r, 1, g)
		var sm = sim.get(r)
		if sm == null:
			sm = _new_sim(a, b, rest)
			sim[r] = sm
		# Hooked around other ropes: the rope runs end -> hook -> ... -> end, pulled tight.
		var hs: Array = hubs.get(r, []) if not engine.gone[r] else []
		var pins := {}
		var hub_idx := {}
		var hp: Dictionary = sm.get("hp", {})
		var new_hp := {}
		if not hs.is_empty():
			hs = hs.duplicate()
			hs.sort_custom(func(x, y): return (x.h - a).dot(b - a) < (y.h - a).dot(b - a))
			var path := 0.0
			var cum: Array = []
			var prev := a
			for hb in hs:
				path += prev.distance_to(hb.h)
				cum.append(path)
				prev = hb.h
			path += prev.distance_to(b)
			rest = path * 0.97
			var last := 0
			for m in hs.size():
				var idx := clampi(roundi(float(cum[m]) / maxf(path, 1.0) * (SEGS - 1)), last + 1, SEGS - 2 - (hs.size() - 1 - m))
				last = idx
				var target: Vector2 = hs[m].h
				if hs[m].hook:  # reach a little past the other rope so the two loops lock into each other
					var away: Vector2 = target - (a + b) / 2.0
					if away.length() > 1.0:
						target += away.normalized() * w * 1.1
				var was: Vector2 = hp.get(hs[m].o, sm.p[idx])
				target = was.lerp(target, minf(1.0, dt * 14.0))
				new_hp[hs[m].o] = target
				pins[idx] = target
				hub_idx[hs[m].o] = idx
		sm["hp"] = new_hp
		sm["hub_idx"] = hub_idx
		sm["len"] = lerpf(sm.len, rest, minf(1.0, dt * (10.0 if not pins.is_empty() else 4.0)))
		var k := minf(1.0, dt * (45.0 if r == drag_rope else 16.0))  # an ended rope snaps into its peg
		sm["ea"] = sm.ea.lerp(a, k)
		sm["eb"] = sm.eb.lerp(b, k)
		_verlet(sm, dt, gap, r, pins)

## Where ropes that are wound more than once hold each other: a hook (two places,
## straight lines apart) pulls both ropes to one shared point; three or more is a
## crossing with turns in it.
func _find_hubs(g: Dictionary) -> void:
	hubs = {}
	for k in engine.tw:
		var n: int = engine.tw[k].t.size()
		if n < 2:
			continue
		var ij: PackedStringArray = k.split(",")
		var i := int(ij[0])
		var j := int(ij[1])
		var ends := [_end_pos(i, 0, g), _end_pos(i, 1, g), _end_pos(j, 0, g), _end_pos(j, 1, g)]
		var h = Geometry2D.segment_intersects_segment(ends[0], ends[1], ends[2], ends[3]) if n % 2 == 1 else null
		if h == null:
			h = (_slide(ends[0], ends[1], ends[2], ends[3]) + _slide(ends[2], ends[3], ends[0], ends[1])) / 2.0
		for pr in [[i, j], [j, i]]:
			if not hubs.has(pr[0]):
				hubs[pr[0]] = []
			hubs[pr[0]].append({"h": h, "o": pr[1], "hook": n % 2 == 0})

## Where a rope a-b that is hooked on rope c-d pulls tight: the point of c-d that
## makes the way a -> point -> b shortest, kept off the rings at its ends. Two hooked
## ropes pull each other, so they meet half way between each one's point.
static func _slide(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Vector2:
	var lo := 0.15
	var hi := 0.85
	for _i in 20:
		var p1 := c.lerp(d, lerpf(lo, hi, 1.0 / 3.0))
		var p2 := c.lerp(d, lerpf(lo, hi, 2.0 / 3.0))
		if a.distance_to(p1) + p1.distance_to(b) < a.distance_to(p2) + p2.distance_to(b):
			hi = lerpf(lo, hi, 2.0 / 3.0)
		else:
			lo = lerpf(lo, hi, 1.0 / 3.0)
	return c.lerp(d, (lo + hi) / 2.0)

func _verlet(sm: Dictionary, dt: float, gap: float, r: int, pins: Dictionary = {}) -> void:
	var p: PackedVector2Array = sm.p
	var q: PackedVector2Array = sm.q
	var n := p.size()
	var seg: float = sm.len / (n - 1)
	var grav := gap * 0.6
	for i in range(1, n - 1):
		var v := (p[i] - q[i]) * 0.95
		q[i] = p[i]
		var ph := r * 1.9 + i * 0.55
		var sway := Vector2(sin(clock * 1.7 + ph), cos(clock * 1.3 + ph * 1.3)) * gap * 0.25
		p[i] += v + (Vector2(0, grav) + sway) * dt * dt
	p[0] = sm.ea
	p[n - 1] = sm.eb
	for _it in 10:
		for i in n - 1:
			var d := p[i + 1] - p[i]
			var l := d.length()
			if l < 0.0001:
				continue
			var c := d * ((l - seg) / l) * 0.9  # a bit under 1: the rope stretches
			if i == 0:
				p[1] -= c
			elif i == n - 2:
				p[i] += c
			else:
				p[i] += c * 0.5
				p[i + 1] -= c * 0.5
		# Bending: a rope curves, it doesn't fold into a sharp point.
		for i in n - 2:
			var d2 := p[i + 2] - p[i]
			var l2 := d2.length()
			var minl := seg * 1.85
			if l2 < minl and l2 > 0.0001:
				var push := d2 * ((minl - l2) / l2) * 0.25
				if i > 0:
					p[i] -= push
				if i + 2 < n - 1:
					p[i + 2] += push
		p[0] = sm.ea
		p[n - 1] = sm.eb
		for idx in pins:
			p[idx] = pins[idx]
	sm["p"] = p
	sm["q"] = q

# ---------- generated pictures ----------

func _ring_tex(col: Color) -> ImageTexture:
	## A life-ring end: striped, with a hole the rope goes into.
	var key := "ring" + col.to_html()
	if _tex.has(key):
		return _tex[key]
	var n := 72
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var edge := col.darkened(0.55)
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var alpha := minf(clampf((1.0 - d) * c * 0.8, 0.0, 1.0), clampf((d - 0.34) * c * 0.8, 0.0, 1.0))
			var px := edge
			if d < 0.9 and d > 0.43:
				var sector := int((atan2(v.y, v.x) + PI) / (TAU / 8.0)) % 2
				px = col if sector == 0 else Color(0.97, 0.97, 1.0)
				if d < 0.5 or d > 0.82:
					px = px.darkened(0.12)
			img.set_pixel(x, y, Color(px, alpha))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func _nail_tex() -> ImageTexture:
	if _tex.has("nail"):
		return _tex["nail"]
	var n := 72
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var px := Color(0.12, 0.12, 0.14).lerp(Color(0.3, 0.3, 0.34), clampf(1.0 - d, 0.0, 1.0) * 0.6)
			for k in 6:
				if (v - Vector2.from_angle(TAU * k / 6.0) * c * 0.68).length() < c * 0.13:
					px = Color(0.95, 0.95, 0.95)
			img.set_pixel(x, y, Color(px, clampf((1.0 - d) * c * 0.8, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tex["nail"] = t
	return t

func _hole_tex() -> ImageTexture:
	var key := "hole" + skin
	if _tex.has(key):
		return _tex[key]
	var voodoo := skin == "voodoo"
	var n := 64
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var base := Color("2a1e38") if voodoo else Color("e3c488")
	var rim := Color("4a3a60") if voodoo else Color("f4dcaa")
	for y in n:
		for x in n:
			var v := Vector2(x - c, y - c)
			var d := v.length() / c
			var shade := clampf(0.5 - v.y / c * 0.5, 0.0, 1.0)  # darker at the top: a hollow
			var px := base.darkened(0.16 * shade)
			if d > 0.88:
				px = rim
			img.set_pixel(x, y, Color(px, clampf((1.0 - d) * c * 0.8, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

# ---------- drawing ----------

func _tex_at(t: Texture2D, p: Vector2, rad: float) -> void:
	field.draw_texture_rect(t, Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false)

func _rope_pts(r: int) -> PackedVector2Array:
	var sm = sim.get(r)
	return sm.p if sm != null else PackedVector2Array()

## The rope as a tube: soft shadow, dark edge, body, highlight.
func _draw_tube(pts: PackedVector2Array, col: Color, w: float, shadow: float, alpha := 1.0) -> void:
	if pts.size() < 2:
		return
	if shadow > 0.0:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(shadow, shadow * 1.5))
		field.draw_polyline(sh, Color(0, 0, 0, 0.2 * alpha), w)
	field.draw_polyline(pts, Color(col.darkened(0.55), alpha), w)
	field.draw_polyline(pts, Color(col, alpha), w * 0.76)
	var hl := PackedVector2Array()
	for p in pts:
		hl.append(p + Vector2(-w * 0.12, -w * 0.16))
	field.draw_polyline(hl, Color(col.lightened(0.5), alpha * 0.85), w * 0.2)

func _draw_ends(r: int, g: Dictionary, rad: float, col: Color) -> void:
	var pts := _rope_pts(r)
	for e in 2:
		var p: Vector2 = _end_pos(r, e, g)
		if pts.size() > 0:
			p = pts[0] if e == 0 else pts[pts.size() - 1]
		var lifted := r == drag_rope and e == drag_end
		if lifted:
			_tex_at(_ring_tex(Color.BLACK), p + Vector2(5, 9), rad * 1.1)  # shadow under the lifted ring
		if engine.can_move(r, e):
			_tex_at(_ring_tex(col), p, rad * (1.12 if lifted else 1.0))
		else:
			_tex_at(_nail_tex(), p, rad)

func _draw_field() -> void:
	if engine.ropes.is_empty():
		return
	var g := _geom()
	var gap: float = g.gap
	var voodoo := skin == "voodoo"
	field.draw_rect(Rect2(Vector2.ZERO, field.size), Color("140b1c") if voodoo else Color("fbe3b0"))
	# soft shadow under the leather bars: the board sits inside its frame
	var fw := field.size.x
	var clear := Color(0, 0, 0, 0)
	var shade := Color(0, 0, 0, 0.22 if not voodoo else 0.4)
	field.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(fw, 0), Vector2(fw, 16), Vector2(0, 16)]), PackedColorArray([shade, shade, clear, clear]))
	var fh := field.size.y
	field.draw_polygon(PackedVector2Array([Vector2(0, fh - 16), Vector2(fw, fh - 16), Vector2(fw, fh), Vector2(0, fh)]), PackedColorArray([clear, clear, shade, shade]))
	var peg_r := gap * 0.32
	var hole := _hole_tex()
	for i in engine.peg_count():
		_tex_at(hole, _peg_screen(i, g), peg_r)
	var w := clampf(gap * 0.2, 9.0, 26.0)
	# Ropes being sucked away: the far end runs into the near one, then it shrinks away.
	for r in vanish:
		var pts := _rope_pts(r)
		if pts.size() < 2:
			continue
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		var t: float = clampf(vanish[r] / 0.5, 0.0, 1.0)
		var shrunk := PackedVector2Array()
		for p in pts:
			shrunk.append(p.lerp(pts[0], minf(1.0, t * 1.5)))
		_draw_tube(shrunk, col, w * (1.0 - t * 0.5), 0.0, 1.0 - t)
		_tex_at(_ring_tex(col), pts[0], peg_r * (1.0 - t) * 1.0)
	# Live ropes, bottom first; the one being dragged is held on top of everything.
	var draw_order: Array = []
	for r in engine.order:
		if not engine.gone[r] and r != drag_rope:
			draw_order.append(r)
	if drag_rope >= 0 and not engine.gone[drag_rope]:
		draw_order.append(drag_rope)
	var rank := {}
	for i in draw_order.size():
		rank[draw_order[i]] = i
	for r in draw_order:
		var col: Color = ROPE_COLORS[r % ROPE_COLORS.size()]
		_draw_ends(r, g, peg_r, col)
		_draw_tube(_rope_pts(r), col, w, 6.0 if r == drag_rope else 2.0)
	# Woven look: at every place two ropes pass each other, if the rope that should
	# lie on top there was drawn first, draw its piece again over the other one.
	for k in engine.tw:
		var tops: Array = engine.tw[k].t
		var ij: PackedStringArray = k.split(",")
		var i := int(ij[0])
		var j := int(ij[1])
		if not rank.has(i) or not rank.has(j):
			continue
		var pi := _rope_pts(i)
		var pj := _rope_pts(j)
		if pi.size() < 2 or pj.size() < 2:
			continue
		var hits := _hits(i, j, pi, pj, g, tops.size())
		if hits.is_empty() and tops.size() == 1:
			_draw_ring_pass(i, j, int(tops[0]), g, w, peg_r, rank)
		for m in hits.size():
			var top: int = int(tops[mini(m, tops.size() - 1)])
			if rank[top] < rank[j if top == i else i]:
				_draw_piece(pi if top == i else pj, hits[m][0] if top == i else hits[m][1], hits[m][2], top, w)
		if tops.size() >= 3:
			_draw_turns(i, j, int(tops[0]), w)
	# The rope that holds the carried one down glows: it has to move first.
	var holders := caught.duplicate()
	if drag_rope >= 0:
		for r in engine.carried_caught():
			holders[r] = 1.0
	for r in holders:
		if rank.has(r):
			var pulse := 0.45 + 0.35 * sin(clock * 12.0)
			field.draw_polyline(_rope_pts(r), Color(1, 1, 1, pulse * minf(1.0, float(holders[r]) * 3.0)), w * 0.42)
	# Where the dragged end would land.
	if drag_rope >= 0:
		var lim: float = engine.max_len(drag_rope)
		if lim != INF:  # how far this rope reaches
			field.draw_arc(_peg_screen(engine.ropes[drag_rope][1 - drag_end], g), lim * gap, 0.0, TAU, 64, Color(1, 1, 1, 0.22), 2.0)
		var near := _peg_at(drag_pos, g)
		if near >= 0 and (engine.occupied(near) < 0 or near == engine.ropes[drag_rope][drag_end]) and engine.can_reach(drag_rope, drag_end, near):
			var free_spot: bool = near == engine.ropes[drag_rope][drag_end] or engine.carried_caught().is_empty()
			field.draw_arc(_peg_screen(near, g), peg_r * 1.12, 0.0, TAU, 28, Color(1, 1, 1, 0.8) if free_spot else Color(1.0, 0.25, 0.2, 0.9), 3.0)
	if won_t >= 0.0:
		HomeKit.glow_text(field, field.size / 2.0, tr("Untangled!"), 56, Color(HomeKit.GOLD, clampf(won_t * 2.0, 0.0, 1.0)))

## Where the drawn ropes i and j cross, in order along rope i: [segment of i, segment of j, point].
func _hits(i: int, j: int, pi: PackedVector2Array, pj: PackedVector2Array, g: Dictionary, places: int) -> Array:
	var n := pi.size()
	var a0 := 0
	var a1 := n - 1
	var b0 := 0
	var b1 := n - 1
	var hi: Dictionary = sim[i].get("hub_idx", {})
	var hj: Dictionary = sim[j].get("hub_idx", {})
	if places >= 2 and hi.has(j) and hj.has(i):  # only around the hook
		a0 = maxi(0, int(hi[j]) - 4)
		a1 = mini(n - 1, int(hi[j]) + 4)
		b0 = maxi(0, int(hj[i]) - 4)
		b1 = mini(n - 1, int(hj[i]) + 4)
	elif places == 1 and hi.is_empty() and hj.is_empty() and i != drag_rope and j != drag_rope:
		var ta := _end_pos(i, 0, g)
		var tb := _end_pos(i, 1, g)
		var la := _end_pos(j, 0, g)
		var lb := _end_pos(j, 1, g)
		var x = Geometry2D.segment_intersects_segment(ta, tb, la, lb)
		if x != null:  # straight ropes: look only near where the lines meet
			var kt := clampi(roundi(ta.distance_to(x) / maxf(ta.distance_to(tb), 1.0) * (n - 1)), 0, n - 2)
			var kl := clampi(roundi(la.distance_to(x) / maxf(la.distance_to(lb), 1.0) * (n - 1)), 0, n - 2)
			a0 = maxi(0, kt - 5)
			a1 = mini(n - 1, kt + 6)
			b0 = maxi(0, kl - 5)
			b1 = mini(n - 1, kl + 6)
	var out: Array = []
	for a in range(a0, a1):
		for b in range(b0, b1):
			var x2 = Geometry2D.segment_intersects_segment(pi[a], pi[a + 1], pj[b], pj[b + 1])
			if x2 != null:
				out.append([a, b, x2])
	return out

## Ropes that are linked because one runs over the other's ring (their lines don't
## cross): draw the one on top again there, the rope or the ring.
func _draw_ring_pass(i: int, j: int, top: int, g: Dictionary, w: float, rad: float, rank: Dictionary) -> void:
	for pr in [[i, j], [j, i]]:
		var pts := _rope_pts(pr[0])  # the rope passing by
		var ring_rope: int = pr[1]
		var ring_pts := _rope_pts(ring_rope)
		for e in 2:
			var c: Vector2 = ring_pts[0] if e == 0 else ring_pts[ring_pts.size() - 1]
			var best := -1
			var best_p := Vector2.ZERO
			var best_d := rad
			for a in pts.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(c, pts[a], pts[a + 1])
				if q.distance_to(c) < best_d:
					best_d = q.distance_to(c)
					best = a
					best_p = q
			if best < 0:
				continue
			if top == pr[0]:
				if rank[top] < rank[ring_rope]:
					_draw_piece(pts, best, best_p, top, w)
			elif rank[ring_rope] < rank[pr[0]]:
				var col: Color = ROPE_COLORS[ring_rope % ROPE_COLORS.size()]
				_tex_at(_ring_tex(col) if engine.can_move(ring_rope, e) else _nail_tex(), c, rad)
				_draw_tube(ring_pts.slice(0, 3) if e == 0 else ring_pts.slice(ring_pts.size() - 3), col, w, 0.0)

## A short piece of a rope around point x (on its segment `seg`), drawn again on top.
func _draw_piece(pts: PackedVector2Array, seg: int, x: Vector2, top: int, w: float) -> void:
	var reach := w * 1.15
	var back: Array = []
	var cur := x
	var rem := reach
	var s := seg
	while s >= 0 and rem > 0.0:
		var d := cur.distance_to(pts[s])
		if d >= rem:
			back.append(cur.move_toward(pts[s], rem))
			rem = 0.0
		else:
			back.append(pts[s])
			rem -= d
			cur = pts[s]
			s -= 1
	back.reverse()
	var piece := PackedVector2Array(back)
	piece.append(x)
	cur = x
	rem = reach
	s = seg + 1
	while s < pts.size() and rem > 0.0:
		var d2 := cur.distance_to(pts[s])
		if d2 >= rem:
			piece.append(cur.move_toward(pts[s], rem))
			rem = 0.0
		else:
			piece.append(pts[s])
			rem -= d2
			cur = pts[s]
			s += 1
	if piece.size() < 2:
		return
	var col: Color = ROPE_COLORS[top % ROPE_COLORS.size()]
	# a thicker dark edge first so the top rope clearly rides over the other
	field.draw_polyline(piece, Color(col.darkened(0.6), 0.9), w * 1.08)
	field.draw_polyline(piece, col, w * 0.76)
	var hl := PackedVector2Array()
	for p in piece:
		hl.append(p + Vector2(-w * 0.12, -w * 0.16))
	field.draw_polyline(hl, Color(col.lightened(0.5), 0.85), w * 0.2)

## Two ropes wound a full turn (or more) around each other where they cross:
## bands of the lower rope wrap the top one on both sides of the crossing.
func _draw_turns(i: int, j: int, top: int, w: float) -> void:
	var low := j if top == i else i
	var idx: int = int(sim[top].get("hub_idx", {}).get(low, -1))
	var pts := _rope_pts(top)
	if idx < 1 or idx > pts.size() - 2:
		return
	var along := (pts[idx + 1] - pts[idx - 1]).normalized()
	var across := along.orthogonal()
	var col: Color = ROPE_COLORS[low % ROPE_COLORS.size()]
	for side in [-1.0, 1.0]:
		var c: Vector2 = pts[idx] + along * side * w * 0.95
		field.draw_line(c - across * w * 0.62, c + across * w * 0.62, col.darkened(0.55), w * 0.52)
		field.draw_line(c - across * w * 0.5, c + across * w * 0.5, col, w * 0.34)

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.x, c.size.y) / 5.0
	var o := c.size / 2.0
	var pts := [[Vector2(-2, -1), Vector2(2, 1)], [Vector2(-2, 1), Vector2(2, -1)], [Vector2(-1, -1.5), Vector2(1, 1.5)]]
	for i in pts.size():
		var a: Vector2 = o + pts[i][0] * s
		var b: Vector2 = o + pts[i][1] * s
		var col: Color = ROPE_COLORS[i]
		c.draw_line(a, b, col.darkened(0.25), s * 0.3)
		c.draw_line(a, b, col, s * 0.18)
		c.draw_circle(a, s * 0.28, col)
		c.draw_circle(b, s * 0.28, col)

# ---------- pause / save / skins ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or won_t >= 0.0:
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "engine": engine.to_dict(), "helped": helped})

func _play_text() -> String:
	return tr("Level %d") % int(progress.level)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	return tr("Daily knot") if str(d.get("mode", "")) == "daily" else tr("Level %d") % int(d.get("engine", {}).get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not d.has("engine"):
		_start_campaign()
		return
	mode = str(d.get("mode", "campaign"))
	engine.from_dict(d.engine)
	_begin()
	helped = bool(d.get("helped", false))

func _set_skin(name_: String) -> void:
	extras.set_dark(name_ == "voodoo")
	skin = name_
	if field:
		field.queue_redraw()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	if LIB_SOUNDS.has(n):
		SoundLib.play(self, LIB_SOUNDS[n], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

## Sizes for this window (game_extras.gd).
func _on_fit(_wide: bool, low: bool) -> void:
	tool_box.add_theme_constant_override("margin_bottom", 6 if low else 30)
	field.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_start_level.bind(12))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_start_level(1)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for r in engine.ropes.size():
		if not engine.gone[r]:
			engine.cut(r)
	_after_change()
