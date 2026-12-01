extends Control

## Tank Clash (rebuilt in 3D 2026-11-30, owner: "a LOT like Amazonia, but tanks,
## and aiming to the sides allowed"): turn-based tank duel across a valley.
## Hold and drag anywhere: left / right turns the turret, up / down raises the
## barrel; let go to fire. Wind blows any way (arrow at the top). Contracts,
## vs CPU (Easy..Expert) and 2 players passing one phone.
## Files: tank_clash_engine.gd (simulation, CPU), tank_clash_world.gd (3D).
## Landing menu style: S1 Corner Ghost ("ghost", docs/MENU_STYLES.md), kept from v2.

const TcEngine = preload("res://scripts/games/tank_clash/tank_clash_engine.gd")
const TcWorld = preload("res://scripts/games/tank_clash/tank_clash_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/tank_clash/menu_styles.gd")
const HomeKit = preload("res://scripts/games/tank_clash/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/tank_clash/tank_clash_help.gd")
const SAVE_PATH := "user://tank_clash_save.json"
const PROGRESS_PATH := "user://tank_clash_progress.json"
const LEVEL_NAMES := ["Easy", "Normal", "Hard", "Expert"]
const YAW_PER_PX := 0.06
const PITCH_PER_PX := 0.08
const HOLD_MIN := 0.12
const GOLD := Color("ffc24a")
const CONTRACTS := [
	{"place": "Green Valley", "level": 0, "dist": 32.0, "wind": 0.8, "style": 0, "hp": 90},
	{"place": "Boulder Field", "level": 1, "dist": 34.0, "wind": 1.2, "style": 1, "hp": 100},
	{"place": "The Ridge", "level": 1, "dist": 35.0, "wind": 1.4, "style": 2, "hp": 110},
	{"place": "Dusty Crossing", "level": 2, "dist": 36.0, "wind": 1.6, "style": 1, "hp": 120},
	{"place": "Old Wall", "level": 2, "dist": 38.0, "wind": 1.8, "style": 0, "hp": 120},
	{"place": "High Pass", "level": 2, "dist": 40.0, "wind": 2.0, "style": 2, "hp": 120},
	{"place": "Stone Maze", "level": 3, "dist": 41.0, "wind": 2.2, "style": 1, "hp": 120},
	{"place": "The Last Ridge", "level": 3, "dist": 44.0, "wind": 2.4, "style": 2, "hp": 120},
]

var info = null
var home
var engine
var world
var view3d: SubViewport
var hud: Control
var weapon_row: HBoxContainer
var end_dialog: Control
var cover: ColorRect
var started := false
var mode := "cpu"            # cpu / contract / 2p
var cpu_level := 1
var contract := 0
var progress := {"contract": 0, "stars": {}}
var phase := "aim"           # aim / cpu / fly / done
var holding := false
var hold_t := 0.0
var drag_from := Vector2.ZERO
var aim_from := Vector2.ZERO
var cpu_plan: Dictionary = {}
var cpu_wait := 0.0
var result_t := 0.0
var floats: Array = []       # [text, world pos, age, colour]
var banner := ""
var banner_t := 0.0
var skin := "classic"

func _ready() -> void:
	preload("res://scripts/games/tank_clash/tank_clash_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = TcEngine.new()
	engine.reset(5)
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.contract = int(d.get("contract", 0))
		if d.get("stars") is Dictionary:
			progress.stars = d.stars
	_build_ui()
	_music("action")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view3d = SubViewport.new()
	view3d.own_world_3d = true
	view3d.msaa_3d = Viewport.MSAA_2X
	vc.add_child(view3d)
	world = TcWorld.new()
	view3d.add_child(world)
	world.setup(engine, false)
	world.snap_camera(0)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.draw.connect(_draw_hud)
	hud.gui_input.connect(_on_hud_input)
	add_child(hud)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.position = Vector2(16, 24)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	var wm := MarginContainer.new()
	wm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	wm.add_theme_constant_override("margin_bottom", 28)
	wm.add_theme_constant_override("margin_left", 16)
	wm.add_theme_constant_override("margin_right", 16)
	wm.offset_top = -110
	add_child(wm)
	weapon_row = HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 10)
	weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wm.add_child(weapon_row)
	for w in TcEngine.WEAPONS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_on_weapon.bind(w))
		weapon_row.add_child(b)
	cover = ColorRect.new()
	cover.color = Color(0.03, 0.04, 0.05, 1.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.visible = false
	add_child(cover)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(cc)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 24)
	cc.add_child(cv)
	var cl := Label.new()
	cl.add_theme_font_size_override("font_size", 34)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover.set_meta("label", cl)
	cv.add_child(cl)
	var ready_btn := Button.new()
	ready_btn.text = tr("I'm ready")
	ready_btn.custom_minimum_size = Vector2(260, 84)
	ready_btn.pressed.connect(func(): cover.visible = false)
	cv.add_child(ready_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play again"), "action": _again},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_colors": [Color("e8333f"), Color("ffb43c"), Color("3d8bff")],
		"landing_colors": [Color("10140c"), Color("2b3a22")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
		"accent": Color("ffb43c"),
		"subtitle": "Turn the turret, raise the barrel, read the wind. Fire!",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "📜  " + tr("Contracts"), "sub": "8 rivals in a row", "action": _start_contract},
			{"text": "▶  " + tr("Easy"), "sub": "Vs CPU", "action": _start_cpu.bind(0)},
			{"text": "▶  " + tr("Normal"), "sub": "Vs CPU", "action": _start_cpu.bind(1)},
			{"text": "▶  " + tr("Hard"), "sub": "Vs CPU", "action": _start_cpu.bind(2)},
			{"text": "▶  " + tr("Expert"), "sub": "Vs CPU", "action": _start_cpu.bind(3)},
			{"text": "2 Players", "row": "multi", "multi": true, "action": _start_two},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _again,
		"helps": [{"text": "🎯 Spotter", "how": "Shows the whole path of your next shot, wind included.", "action": _help_spotter},
			{"text": "🔧 Repair", "how": "Gives your tank back 40 armour.", "action": _help_repair}],
		"board": "Wins",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- starting ----------

var spotter := false

func _start_cpu(lv: int) -> void:
	mode = "cpu"
	cpu_level = lv
	_new_fight({})

func _start_two() -> void:
	mode = "2p"
	_new_fight({})

func _start_contract() -> void:
	mode = "contract"
	contract = clampi(int(progress.contract), 0, CONTRACTS.size() - 1)
	var c: Dictionary = CONTRACTS[contract]
	cpu_level = int(c.level)
	_new_fight({"dist": c.dist, "wind_max": c.wind, "style": c.style, "hp": [TcEngine.MAX_HP, int(c.hp)]})

func _again() -> void:
	match mode:
		"contract":
			_start_contract()
		"2p":
			_start_two()
		_:
			_start_cpu(cpu_level)

func _new_fight(opts: Dictionary) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset(-1, opts)
	world.rebuild()
	world.snap_camera(0)
	started = true
	spotter = false
	end_dialog.visible = false
	_begin_turn()
	if mode == "contract":
		_banner(tr("Contract %d of 8") % (contract + 1) + "\n" + tr(CONTRACTS[contract].place))

func _help_spotter() -> void:
	spotter = true

func _help_repair() -> void:
	if started:
		var me := 0 if mode != "2p" else int(engine.turn)
		engine.tanks[me].hp = mini(TcEngine.MAX_HP, int(engine.tanks[me].hp) + 40)

func _my_turn() -> bool:
	return mode == "2p" or engine.turn == 0

func _view() -> int:
	return int(engine.turn) if mode == "2p" else 0

func _begin_turn() -> void:
	phase = "aim" if _my_turn() else "cpu"
	cpu_plan = {}
	cpu_wait = 0.6
	if mode == "2p" and engine.shots > 0:
		(cover.get_meta("label") as Label).text = tr("Pass the phone to Player %d") % (engine.turn + 1)
		cover.visible = true
	if mode == "2p":
		world.snap_camera(_view())
	_refresh_weapons()
	if phase == "aim":
		_banner(tr("Your turn") if mode != "2p" else tr("Player %d") % (engine.turn + 1))

func _refresh_weapons() -> void:
	var i: int = engine.turn
	for w in weapon_row.get_child_count():
		var b: Button = weapon_row.get_child(w)
		var wpn: Dictionary = TcEngine.WEAPONS[w]
		var ammo: int = engine.tanks[i].ammo[w]
		b.text = ["💣 ", "🧨 ", "➹ "][w] + tr(str(wpn.name)) + ("" if ammo < 0 else " ×%d" % ammo)
		b.disabled = ammo == 0 or phase != "aim"
		b.button_pressed = int(engine.tanks[i].weapon) == w
	weapon_row.visible = phase == "aim"

func _on_weapon(w: int) -> void:
	if phase == "aim" and engine.pick_weapon(engine.turn, w):
		_sfx("tap")
	_refresh_weapons()

# ---------- input ----------

func _on_hud_input(event: InputEvent) -> void:
	if not started or phase != "aim" or cover.visible:
		return
	var i: int = engine.turn
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			holding = true
			hold_t = 0.0
			drag_from = event.position
			aim_from = Vector2(engine.yaw_of(i), engine.angle_of(i))
		elif holding:
			holding = false
			if hold_t >= HOLD_MIN:
				_fire()
	elif event is InputEventMouseMotion and holding:
		var d: Vector2 = event.position - drag_from
		var k := 720.0 / maxf(size.x, 1.0)
		engine.set_aim(i, aim_from.x + d.x * k * YAW_PER_PX, aim_from.y - d.y * k * PITCH_PER_PX)

func _unhandled_input(event: InputEvent) -> void:
	if not started or phase != "aim" or not (event is InputEventKey) or not event.pressed:
		return
	var i: int = engine.turn
	match event.keycode:
		KEY_LEFT, KEY_A:
			engine.set_aim(i, engine.yaw_of(i) - 0.5, engine.angle_of(i))
		KEY_RIGHT, KEY_D:
			engine.set_aim(i, engine.yaw_of(i) + 0.5, engine.angle_of(i))
		KEY_UP, KEY_W:
			engine.set_aim(i, engine.yaw_of(i), engine.angle_of(i) + 0.5)
		KEY_DOWN, KEY_S:
			engine.set_aim(i, engine.yaw_of(i), engine.angle_of(i) - 0.5)
		KEY_SPACE, KEY_ENTER:
			if not event.echo:
				_fire()
		KEY_1, KEY_2, KEY_3:
			_on_weapon(event.keycode - KEY_1)

func _fire() -> void:
	engine.fire()
	phase = "fly"
	spotter = false
	_sfx("shoot")
	world.shake = 0.3
	_refresh_weapons()

# ---------- per frame ----------

func _process(delta: float) -> void:
	if holding:
		hold_t += delta
	banner_t = maxf(0.0, banner_t - delta)
	for f in floats:
		f[2] += delta
	floats = floats.filter(func(f): return f[2] < 1.6)
	if started:
		match phase:
			"cpu":
				cpu_wait -= delta
				if cpu_wait <= 0.0:
					if cpu_plan.is_empty():
						cpu_plan = engine.cpu_plan(1, cpu_level)
					elif engine.cpu_think(cpu_plan):
						engine.pick_weapon(1, int(cpu_plan.weapon))
						engine.set_aim(1, cpu_plan.yaw, cpu_plan.pitch)
						_fire()
			"fly":
				for r in engine.step(delta):
					_landed(r)
			"done":
				result_t -= delta
				if result_t <= 0.0:
					engine.settle()
					if engine.is_over():
						_fight_over()
					else:
						_begin_turn()
	world.tick(delta, {"view": _view(), "aiming": engine.turn if phase == "aim" else -1, "chase": phase == "fly" or phase == "done",
		"winner": engine.winner, "guide": true})
	hud.queue_redraw()

func _landed(r: Dictionary) -> void:
	phase = "done"
	result_t = 1.4
	match str(r.kind):
		"hit":
			world.burst(r.p, true)
			_sfx("explode")
			var zone := str(r.zone)
			floats.append(["-%d" % int(r.dmg) + ("  " + tr("TURRET!") if zone == "turret" else ""), r.p + Vector3(0, 1.5, 0), 0.0, Color("ff5a4a") if zone == "turret" else GOLD])
			if info and zone == "turret" and (mode == "2p" or engine.turn == 0):
				info.add("Turret hits")
		"burst":
			world.burst(r.p, false)
			_sfx("hit")
			for sp in r.splash:
				floats.append(["-%d" % int(sp[1]), engine.base(int(sp[0])) + Vector3(0, 2.5, 0), 0.0, Color("ffb070")])
			if (r.splash as Array).is_empty():
				floats.append([tr("Miss"), r.p + Vector3(0, 1.0, 0), 0.0, Color(1, 1, 1, 0.8)])
		_:
			floats.append([tr("Out of range"), engine.base(1 - int(engine.turn)) + Vector3(0, 4, 0), 0.0, Color(1, 1, 1, 0.8)])

func _fight_over() -> void:
	started = false
	phase = "over"
	SaveUtil.delete(SAVE_PATH)
	var w: int = engine.winner
	var msg: String
	if mode == "2p":
		msg = tr("Player %d wins!") % (w + 1)
		if info:
			info.add("Games played")
			info.add("2-player games")
	else:
		var won := w == 0
		msg = tr("Victory!") if won else tr("Your tank is destroyed.")
		if info:
			info.add("Games played")
			info.result("win" if won else "loss")
			if won:
				info.add("Wins")
				info.add("Wins (%s)" % LEVEL_NAMES[cpu_level])
				if int(engine.tanks[0].hp) >= TcEngine.MAX_HP:
					info.add("Flawless wins")
			else:
				info.add("Losses")
		if mode == "contract" and won:
			var hp_k: float = float(engine.tanks[0].hp) / TcEngine.MAX_HP
			var st := 3 if hp_k >= 0.9 else (2 if hp_k >= 0.5 else 1)
			progress.stars[str(contract)] = maxi(st, int(progress.stars.get(str(contract), 0)))
			progress.contract = mini(contract + 1, CONTRACTS.size() - 1)
			SaveUtil.write(PROGRESS_PATH, progress)
			msg += "\n" + tr("Contract %d of 8") % (contract + 1) + "  " + "★".repeat(st) + "☆".repeat(3 - st)
			if info:
				info.high("Contracts completed", contract + 1)
				var total := 0
				for k in progress.stars:
					total += int(progress.stars[k])
				info.high("Contract stars", total)
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

func _banner(t: String) -> void:
	banner = t
	banner_t = 1.6

# ---------- HUD ----------

func _draw_hud() -> void:
	var sz := hud.size
	var font := ThemeDB.fallback_font
	# Armour bars.
	for i in 2:
		var hp: float = clampf(float(engine.tanks[i].hp) / TcEngine.MAX_HP, 0.0, 1.0)
		var w := sz.x * 0.34
		var x := 100.0 if i == 0 else sz.x - 16.0 - w
		var r := Rect2(x, 30, w, 18)
		hud.draw_rect(r.grow(3), Color(0, 0, 0, 0.5))
		hud.draw_rect(Rect2(r.position, Vector2(r.size.x * hp, r.size.y)), TcWorld.TANK_TRIM[i])
		var name_ := (tr("You") if i == 0 else (tr("CPU") if mode != "2p" else tr("Player %d") % 2)) if mode != "2p" else tr("Player %d") % (i + 1)
		hud.draw_string(font, Vector2(x, 72), name_ + "  %d" % int(engine.tanks[i].hp), HORIZONTAL_ALIGNMENT_LEFT, w, 18, Color.WHITE)
	_draw_wind(Vector2(sz.x / 2.0, 120), font)
	if phase == "aim" and not cover.visible:
		_draw_pitch_ruler(sz, font)
		_draw_yaw_ruler(sz, font)
		if spotter:
			var pts: PackedVector3Array = engine.path(engine.turn, int(engine.tanks[engine.turn].weapon))
			for k in range(0, pts.size(), 2):
				var sp = world.screen_of(pts[k])
				if sp != null:
					hud.draw_rect(Rect2((sp as Vector2) - Vector2(3, 3), Vector2(6, 6)), GOLD)
	elif phase == "cpu":
		hud.draw_string(font, Vector2(0, sz.y * 0.82), tr("The enemy is aiming…"), HORIZONTAL_ALIGNMENT_CENTER, sz.x, 24, Color(1, 1, 1, 0.8))
	for f in floats:
		var sp2 = world.screen_of(f[1])
		if sp2 == null:
			continue
		var t: float = f[2] / 1.6
		var col: Color = f[3]
		col.a = 1.0 - clampf((t - 0.6) / 0.4, 0.0, 1.0)
		hud.draw_string(font, (sp2 as Vector2) + Vector2(-200, -60.0 * t), str(f[0]), HORIZONTAL_ALIGNMENT_CENTER, 400, 34, col)
	if banner_t > 0.0:
		var lines := banner.split("\n")
		for j in lines.size():
			HomeKit.glow_text(hud, Vector2(sz.x / 2.0, sz.y * 0.32 + j * 46), lines[j], 40 if j == 0 else 24, Color(GOLD, clampf(banner_t * 2.0, 0.0, 1.0)))

## Wind: an arrow turned the way it blows as seen from behind your tank, and its strength.
func _draw_wind(c: Vector2, font: Font) -> void:
	var view := _view()
	var wv: Vector3 = engine.wind_vec()
	var fw: Vector3 = engine.forward(view)
	var right := fw.cross(Vector3.UP).normalized()
	var across: float = wv.dot(right)
	var along: float = wv.dot(fw)
	var strength: float = wv.length()
	var r := Rect2(c - Vector2(70, 34), Vector2(140, 76))
	hud.draw_rect(r, Color(0, 0, 0, 0.45))
	hud.draw_string(font, c + Vector2(-70, -14), tr("WIND"), HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color(1, 1, 1, 0.7))
	if strength < 0.05:
		hud.draw_string(font, c + Vector2(-70, 16), tr("calm"), HORIZONTAL_ALIGNMENT_CENTER, 140, 20, Color.WHITE)
		return
	# Screen: right = across +, up = along + (away from you).
	var d := Vector2(across, -along).normalized()
	var len := 12.0 + 22.0 * strength / TcEngine.WIND_MAX
	var a := c + Vector2(0, 10) - d * len
	var b := c + Vector2(0, 10) + d * len
	hud.draw_line(a, b, GOLD, 4.0)
	hud.draw_line(b, b - d.rotated(0.5) * 12.0, GOLD, 4.0)
	hud.draw_line(b, b - d.rotated(-0.5) * 12.0, GOLD, 4.0)
	hud.draw_string(font, c + Vector2(26, 26), "%.1f" % strength, HORIZONTAL_ALIGNMENT_LEFT, 60, 16, Color.WHITE)

func _draw_pitch_ruler(sz: Vector2, font: Font) -> void:
	var y0 := sz.y * 0.28
	var y1 := sz.y * 0.68
	var x := 14.0
	hud.draw_rect(Rect2(x, y0 - 10, 40, y1 - y0 + 20), Color(0, 0, 0, 0.35))
	var lo := -8.0
	var hi := 75.0
	var deg := -5.0
	while deg <= hi:
		var y := lerpf(y1, y0, (deg - lo) / (hi - lo))
		var big := int(deg) % 10 == 0
		hud.draw_line(Vector2(x + 4, y), Vector2(x + (24 if big else 13), y), Color(1, 1, 1, 0.8 if big else 0.4), 2.0 if big else 1.0)
		deg += 5.0
	_ruler_tag(Vector2(x + 30, lerpf(y1, y0, (engine.angle_of(engine.turn) - lo) / (hi - lo))), "%d°" % int(roundf(engine.angle_of(engine.turn))), font, false)
	var lt: Dictionary = engine.last[engine.turn]
	if not lt.is_empty():
		var la: float = float(lt.pitch) / 10.0
		hud.draw_line(Vector2(x + 4, lerpf(y1, y0, (la - lo) / (hi - lo))), Vector2(x + 34, lerpf(y1, y0, (la - lo) / (hi - lo))), Color(1, 1, 1, 0.5), 2.0)

func _draw_yaw_ruler(sz: Vector2, font: Font) -> void:
	var x0 := sz.x * 0.22
	var x1 := sz.x * 0.78
	var y := 176.0
	hud.draw_rect(Rect2(x0 - 10, y - 4, x1 - x0 + 20, 30), Color(0, 0, 0, 0.35))
	var lo: float = TcEngine.YAW_RANGE[0]
	var hi: float = TcEngine.YAW_RANGE[1]
	var deg := lo
	while deg <= hi:
		var x := lerpf(x0, x1, (deg - lo) / (hi - lo))
		var big := int(deg) % 10 == 0
		hud.draw_line(Vector2(x, y), Vector2(x, y + (20 if big else 10)), Color(1, 1, 1, 0.8 if big else 0.4), 2.0 if deg == 0.0 else 1.0)
		deg += 2.0
	var lt: Dictionary = engine.last[engine.turn]
	if not lt.is_empty():
		var lx := lerpf(x0, x1, (float(lt.yaw) / 10.0 - lo) / (hi - lo))
		hud.draw_line(Vector2(lx, y - 2), Vector2(lx, y + 26), Color(1, 1, 1, 0.5), 2.0)
	var yaw: float = engine.yaw_of(engine.turn)
	_ruler_tag(Vector2(lerpf(x0, x1, (yaw - lo) / (hi - lo)), y + 44), ("%+d°" % int(roundf(yaw))) if absf(yaw) >= 0.5 else "0°", font, true)

func _ruler_tag(p: Vector2, txt: String, font: Font, centred: bool) -> void:
	var r := Rect2(p - Vector2(31 if centred else 0, 15), Vector2(62, 30))
	hud.draw_rect(r, GOLD if skin != "voodoo" else HomeKit.CYAN)
	hud.draw_string(font, r.position + Vector2(0, 22), txt, HORIZONTAL_ALIGNMENT_CENTER, 62, 19, Color(0.12, 0.07, 0.02))

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := s / 2.0
	var k := minf(s.x, s.y) / 160.0
	c.draw_set_transform(o, -0.25, Vector2(k, k))
	c.draw_rect(Rect2(-44, 10, 88, 20), Color(0.15, 0.15, 0.15))
	c.draw_rect(Rect2(-38, -12, 76, 26), Color("4a6a3a"))
	c.draw_rect(Rect2(-18, -30, 36, 22), Color("5a7a4a"))
	c.draw_rect(Rect2(14, -24, 52, 8), Color("2a3a20"))
	c.draw_set_transform(Vector2.ZERO)

# ---------- pause / save / skins ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Saved between turns (a shot in flight is replayed as not fired).
func _save_game() -> void:
	if not started or engine.is_over() or phase == "fly":
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "level": cpu_level, "contract": contract, "engine": engine.to_dict()})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	match str(d.get("mode", "")):
		"2p":
			return tr("2 Players")
		"contract":
			return tr("Contract %d of 8") % (int(d.get("contract", 0)) + 1)
	return tr(LEVEL_NAMES[clampi(int(d.get("level", 1)), 0, 3)])

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d.get("engine", {})):
		_start_cpu(1)
		return
	mode = str(d.get("mode", "cpu"))
	cpu_level = int(d.get("level", 1))
	contract = int(d.get("contract", 0))
	world.rebuild()
	world.snap_camera(_view())
	started = true
	end_dialog.visible = false
	_begin_turn()

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_voodoo(name_ == "voodoo")

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
