extends Control

## Tank Clash (rebuilt in 3D 2026-11-30, owner: "a LOT like Amazonia, but tanks,
## and aiming to the sides allowed"): turn-based tank duel across a valley.
## Hold and drag anywhere: left / right turns the turret, up / down raises the
## barrel; ◀ ▲ ▼ ▶ fine-tune, 🔥 FIRE fires (2026-12-09; letting go used to fire). Wind blows any way (arrow at the top). Contracts,
## vs CPU (Easy..Expert) and 2 players passing one phone.
## Files: tank_clash_engine.gd (simulation, CPU), tank_clash_world.gd (3D).
## Landing menu style: S1 Corner Ghost ("ghost", docs/MENU_STYLES.md), kept from v2.
## Online + Shop (owner 2026-11-30): 🌐 Online over OnlineMatch (wired like Amazonia: the host
## is tank 0 and the authority, each shot is a move {y, p, w, f}); 🛒 Shop: wins pay 🪙 coins
## for tank paints, armour plating, gun power, a stronger hull, extra heavy shells / darts
## and flares (decoy the enemy's next direct hit). Upgrades count vs CPU and online, not on
## 1 phone with 2 players; your paint shows everywhere (online too).
## Shop round 2 (owner 2026-12-01): finer ranks (armour 1% x30, gun 1% x40, hull +1 x40),
## expensive shell racks and flares, a Cluster Bomb (more bomblets per rank), a UAV drone
## (sent with your shot, strikes after it lands, +1 damage per rank), graffiti and flags.

const TcEngine = preload("res://scripts/games/tank_clash/tank_clash_engine.gd")
const TcWorld = preload("res://scripts/games/tank_clash/tank_clash_world.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/tank_clash/menu_styles.gd")
const HomeKit = preload("res://scripts/games/tank_clash/home_kit.gd")
const SoundLib = preload("res://scripts/games/tank_clash/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"shoot": "scifi/low_frequency_explosion", "hit": "impact/metal_heavy", "explode": "scifi/explosion_crunch"}
const Carousel = preload("res://scripts/games/tank_clash/tank_clash_carousel.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const ONLINE_MATCH_PATH := "res://scripts/common/online_match.gd"
const HELP := preload("res://scripts/games/tank_clash/tank_clash_help.gd")
const SAVE_PATH := "user://tank_clash_save.json"
const PROGRESS_PATH := "user://tank_clash_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded
const LEVEL_NAMES := ["Easy", "Normal", "Hard", "Expert"]
## Careful aiming (owner 2026-12-09): a slower drag, ◀ ▲ ▼ ▶ nudge buttons of NUDGE
## degrees, and a separate 🔥 FIRE button (letting go no longer fires). Was 0.06 / 0.08.
const YAW_PER_PX := 0.025
const PITCH_PER_PX := 0.035
const NUDGE := 0.2
const HOLD_MIN := 0.12
const GOLD := Color("ffc24a")
const CONTRACTS := [
	{"place": "Green Valley", "level": 0, "dist": 90.0, "wind": 0.8, "style": 0, "hp": 90},
	{"place": "Boulder Field", "level": 1, "dist": 94.0, "wind": 1.2, "style": 1, "hp": 100},
	{"place": "The Ridge", "level": 1, "dist": 98.0, "wind": 1.4, "style": 2, "hp": 110},
	{"place": "Dusty Crossing", "level": 2, "dist": 102.0, "wind": 1.6, "style": 1, "hp": 120},
	{"place": "Old Wall", "level": 2, "dist": 106.0, "wind": 1.8, "style": 0, "hp": 120},
	{"place": "High Pass", "level": 2, "dist": 110.0, "wind": 2.0, "style": 2, "hp": 120},
	{"place": "Stone Maze", "level": 3, "dist": 114.0, "wind": 2.2, "style": 1, "hp": 120},
	{"place": "The Last Ridge", "level": 3, "dist": 118.0, "wind": 2.4, "style": 2, "hp": 120},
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
var cloud: Node = null  # CloudSave: contracts, stars and Shop items follow the account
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
var mark_at := Vector2.ZERO     # where the enemy marker was drawn this frame
var skin := "classic"
var online = null            # OnlineMatch; null on apps without it
var my_seat := 0             # online: 0 = host, 1 = guest
var turn_snap: Dictionary = {}
var pending_state = null
var pending_move = null      # online: the other phone fired before our copy of the last shot landed
var guest_stats: Dictionary = {}
var weapon_btns: Array = []
var flare_btn: Button
var drone_btn: Button
var extras_row: HBoxContainer
var aim_row: HBoxContainer
var fire_btn: Button
var drone_wait := 0.0
var result_recorded := false

func _ready() -> void:
	preload("res://scripts/games/tank_clash/tank_clash_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = TcEngine.new()
	engine.reset(5)
	_load_progress()
	_build_ui()
	_music("action")
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("tank_clash", PROGRESS_PATH, _cloud_score, _load_progress)
		add_child(cloud)

## [Dec-2026 audit] progress read moved here from _ready so a pulled cloud copy can be re-read.
func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.contract = int(d.get("contract", 0))
		if d.get("stars") is Dictionary:
			progress.stars = d.stars
		progress["wallet"] = maxi(0, int(d.get("wallet", 0)))
		progress["earned"] = maxi(0, int(d.get("earned", 0)))
		progress["paint"] = clampi(int(d.get("paint", 0)), 0, TcWorld.PAINTS.size() - 1)
		progress["graffiti"] = clampi(int(d.get("graffiti", 0)), 0, TcWorld.GRAFFITI.size() - 1)
		progress["flag"] = clampi(int(d.get("flag", 0)), 0, TcWorld.FLAGS.size() - 1)
		var owned: Array = []
		for o in d.get("owned", []):
			owned.append(str(o))
		progress["owned"] = owned
		var up := {}
		var du = d.get("up", {})
		if du is Dictionary:
			for u in UPGRADES:
				up[u.id] = clampi(int(du.get(u.id, 0)), 0, int(u.max))
		progress["up"] = up

func _write_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()

## CloudSave: more contracts won, then more stars, then more coins ever earned (Shop progress).
func _cloud_score(d: Dictionary) -> int:
	var stars := 0
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			stars += int(st[k])
	return int(d.get("contract", 0)) * 1000000 + stars * 10000 + mini(int(d.get("earned", 0)), 9999)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home and not _is_online():
			_on_pause()

## 3D dots to suit the chip and the window (TcWorld.fine).
func _fit_3d() -> void:
	view3d.scaling_3d_scale = TcWorld.fine(Vector2(view3d.size))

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
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
	view3d.msaa_3d = Viewport.MSAA_DISABLED if TcWorld.old_adreno() or TcWorld.is_weak() else Viewport.MSAA_2X
	if TcWorld.is_weak():
		view3d.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vc.add_child(view3d)
	vc.resized.connect(_fit_3d)
	world = TcWorld.new()
	view3d.add_child(world)
	world.setup(engine, false)
	world.snap_camera(0)
	world.prewarm_fx()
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
	_bare(pause_btn, Color.WHITE)
	add_child(pause_btn)
	var wm := MarginContainer.new()
	wm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	wm.add_theme_constant_override("margin_bottom", 28)
	wm.add_theme_constant_override("margin_left", 16)
	wm.add_theme_constant_override("margin_right", 16)
	wm.offset_top = -290
	add_child(wm)
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_END
	wv.add_theme_constant_override("separation", 10)
	wm.add_child(wv)
	extras_row = HBoxContainer.new()
	extras_row.add_theme_constant_override("separation", 10)
	extras_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_child(extras_row)
	weapon_row = HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 10)
	weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_child(weapon_row)
	aim_row = HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 8)
	for nd in [["◀", -1, 0], ["▼", 0, -1], ["▲", 0, 1], ["▶", 1, 0]]:
		var nb := Button.new()
		nb.text = nd[0]
		nb.custom_minimum_size = Vector2(64, 76)
		nb.add_theme_font_size_override("font_size", 26)
		_bare(nb, Color.WHITE)   # §19f: only FIRE keeps a box
		nb.pressed.connect(_nudge.bind(int(nd[1]), int(nd[2])))
		aim_row.add_child(nb)
	fire_btn = Button.new()
	fire_btn.text = "🔥 " + tr("Fire").to_upper()
	fire_btn.custom_minimum_size = Vector2(150, 76)   # smaller (owner 2026-12-10)
	fire_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fire_btn.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("d8402a") if st != "pressed" else Color("a02a1a")
		sb.set_corner_radius_all(18)
		sb.border_color = Color("ffc24a")
		sb.set_border_width_all(3)
		fire_btn.add_theme_stylebox_override(st, sb)
	fire_btn.add_theme_color_override("font_color", Color.WHITE)
	fire_btn.pressed.connect(_on_fire_btn)
	aim_row.add_child(fire_btn)
	for w in TcEngine.WEAPONS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 20)
		_bare(b, Color.WHITE)
		b.pressed.connect(_on_weapon.bind(w))
		weapon_row.add_child(b)
		weapon_btns.append(b)
	wv.add_child(aim_row)
	flare_btn = Button.new()
	flare_btn.custom_minimum_size = Vector2(0, 72)
	flare_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flare_btn.toggle_mode = true
	flare_btn.add_theme_font_size_override("font_size", 20)
	_bare(flare_btn, Color.WHITE)
	flare_btn.toggled.connect(_on_flare_toggled)
	extras_row.add_child(flare_btn)
	drone_btn = Button.new()
	drone_btn.custom_minimum_size = Vector2(0, 72)
	drone_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drone_btn.toggle_mode = true
	drone_btn.add_theme_font_size_override("font_size", 20)
	_bare(drone_btn, Color.WHITE)
	drone_btn.toggled.connect(_on_flare_toggled)
	extras_row.add_child(drone_btn)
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
		{"text": tr("🛒 Shop"), "action": _open_shop},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	end_dialog.visibility_changed.connect(func(): wm.visible = not end_dialog.visible)   # §19f: no FIRE button behind the result
	var ends: Array = (end_dialog.get_meta("message_label") as Control).get_parent().get_children().filter(func(n): return n is Button)
	for k in range(1, ends.size()):   # §19f: one box, the main step
		_bare(ends[k], Color.WHITE)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(ONLINE_MATCH_PATH):
		online = load(ONLINE_MATCH_PATH).new("tank_clash", tr("Tank Clash"), _online_state)
		online.started.connect(_on_online_started)
		online.remote_move.connect(_on_remote_move)
		online.remote_state.connect(_on_remote_state)
		online.remote_new_game.connect(_on_remote_new_game)
		add_child(online)
	var modes: Array = [
		{"text": "📜  " + tr("Contracts"), "sub": "8 rivals in a row", "key": "contracts", "action": _start_newest},
		{"text": "▶  " + tr("Easy"), "sub": "Vs CPU", "key": "easy", "action": _start_cpu.bind(0)},
		{"text": "▶  " + tr("Normal"), "sub": "Vs CPU", "key": "normal", "action": _start_cpu.bind(1)},
		{"text": "▶  " + tr("Hard"), "sub": "Vs CPU", "key": "hard", "action": _start_cpu.bind(2)},
		{"text": "▶  " + tr("Expert"), "sub": "Vs CPU", "key": "expert", "action": _start_cpu.bind(3)},
		{"text": "2 Players", "row": "multi", "multi": true, "key": "2p", "action": _start_two},
	]
	if online:
		modes.append({"text": "🌐 Online", "sub": "Fight a friend on another phone", "multi": true, "key": "online", "action": online.open_lobby})
	var cfg := {
		# Landing was S1 Corner Ghost ("landing": "ghost", "landing_style": MenuStyles) until 2026-12-09;
		# now the carousel standard (tank_clash_carousel.gd, menu-redesign skill).
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_colors": [Color("e8333f"), Color("ffb43c"), Color("3d8bff")],
		"landing_colors": [Color("10140c"), Color("2b3a22")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
		"play_look": "tank", "play_color": Color("c9954a"),  # STANDARDS §9.8a
		"accent": Color("ffb43c"),
		"subtitle": "Turn the turret, raise the barrel, read the wind. Fire!",
		"logo": _draw_home_logo,
		"modes": modes,
		"more": [["🛒 Shop", GOLD, _open_shop]],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _again,
		# No help: a duel against an opponent (money model, owner 2026-12-23). Until 2026-12-24:
		# "helps": [{"text": "🎯 Spotter", "how": "Shows the whole path of your next shot, wind included.", "action": _help_spotter},
		# {"text": "🔧 Repair", "how": "Gives your tank back 40 armour.", "action": _help_repair}],
		"board": "Wins",
	}
	if online:
		cfg["online"] = online
	home = HomeKit.new(cfg)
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
	_new_fight(_vs_cpu_opts({}, lv))

## Your Shop upgrades on tank 0; the computer gets a flare from Hard up.
func _vs_cpu_opts(opts: Dictionary, lv: int) -> Dictionary:
	var me := _my_stats()
	var hp: Array = opts.get("hp", [TcEngine.MAX_HP, TcEngine.MAX_HP])
	opts["hp"] = [int(me.hp), int(hp[1])]
	opts["pow"] = [int(me.pow), 100]
	opts["armor"] = [int(me.armor), 0]
	opts["extra"] = [me.extra, [0, 0]]
	opts["flares"] = [int(me.flares), 1 if lv >= 2 else 0]
	opts["paint"] = [int(me.paint), 1 if int(me.paint) != 1 else 0]
	opts["cluster"] = [int(me.cluster), 0]
	opts["uav"] = [int(me.uav), 0]
	opts["graffiti"] = [int(me.graffiti), 0]
	opts["flag"] = [int(me.flag), 0]
	return opts

func _start_two() -> void:
	mode = "2p"
	_new_fight({})

var pick := -1   # the contract chosen from the list; -1 = the newest

## The list of contracts reached, with their stars: earlier ones can be fought again (until
## 2026-12-25 only the newest could, so missing stars could never be earned).
func _open_contracts() -> void:
	var parts: Array = home.card(tr("Contracts"))
	for i in clampi(int(progress.contract), 0, CONTRACTS.size() - 1) + 1:
		var st := int(progress.stars.get(str(i), 0))
		var b := Button.new()
		b.text = "%d · %s   %s" % [i + 1, tr(CONTRACTS[i].place), "★".repeat(st) + "☆".repeat(3 - st)]
		b.custom_minimum_size = Vector2(0, 64)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 24)
		_bare(b, GOLD if i == int(progress.contract) else Color.WHITE)
		b.pressed.connect(_pick_contract.bind(i, parts[0]))
		(parts[1] as Control).add_child(b)
	home.show_card(parts[0])

func _pick_contract(i: int, c: Control) -> void:
	home.close_card(c)
	pick = i
	home.play_now(_start_contract)

func _start_newest() -> void:
	pick = -1
	_start_contract()

func _start_contract() -> void:
	mode = "contract"
	contract = clampi(int(progress.contract) if pick < 0 else mini(pick, int(progress.contract)), 0, CONTRACTS.size() - 1)
	pick = contract   # Play again: the same one (a win moves on to the next)
	var c: Dictionary = CONTRACTS[contract]
	cpu_level = int(c.level)
	_new_fight(_vs_cpu_opts({"dist": c.dist, "wind_max": c.wind, "style": c.style, "hp": [TcEngine.MAX_HP, int(c.hp)]}, cpu_level))

func _again() -> void:
	if _is_online():
		end_dialog.visible = false
		online.new_game()
		if online.is_host():
			_online_reset()
		else:
			_wait_for_host()
		return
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
	result_recorded = false
	end_dialog.visible = false
	_begin_turn()
	if mode == "contract":
		_banner(tr("Contract %d of 8") % (contract + 1) + "\n" + tr(CONTRACTS[contract].place))

## A button as bare text (§19f).
func _bare(b: Button, col: Color, line := false) -> void:
	HomeKit.bare_button(b, col, line)
	for key in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(key, col)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.8, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 7)

func _help_spotter() -> void:
	spotter = true

func _help_repair() -> void:
	if started:
		var me := my_seat if _is_online() else (0 if mode != "2p" else int(engine.turn))
		engine.tanks[me].hp = mini(int(engine.tanks[me].get("max", TcEngine.MAX_HP)), int(engine.tanks[me].hp) + 40)

func _is_online() -> bool:
	return online != null and online.is_online() and mode == "online"

func _my_turn() -> bool:
	if _is_online():
		return engine.turn == my_seat and online.can_act(true)
	return mode == "2p" or engine.turn == 0

func _view() -> int:
	if _is_online():
		return my_seat
	return int(engine.turn) if mode == "2p" else 0

func _begin_turn() -> void:
	turn_snap = engine.to_dict()
	if flare_btn:
		flare_btn.set_pressed_no_signal(false)
		drone_btn.set_pressed_no_signal(false)
	if _is_online():
		phase = "aim" if engine.turn == my_seat else "wait"
		_refresh_weapons()
		if phase == "aim":
			_banner(tr("Your turn"))
		return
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
	for w in weapon_btns.size():
		var b: Button = weapon_btns[w]
		var wpn: Dictionary = TcEngine.WEAPONS[w]
		var ammo: int = engine.tanks[i].ammo[w]
		b.text = ["💣 ", "🧨 ", "➹ ", "✳ "][w] + tr(str(wpn.name)) + ("" if ammo < 0 else " ×%d" % ammo)
		b.disabled = ammo == 0 or phase != "aim"
		b.visible = not wpn.get("cluster", false) or int(engine.tanks[i].get("cluster", 0)) > 0
		b.button_pressed = int(engine.tanks[i].weapon) == w
		_bare(b, GOLD if b.button_pressed else Color.WHITE, b.button_pressed)   # the chosen shell: gold with a line
	var fl: int = int(engine.tanks[i].get("flares", 0))
	var up_now: bool = int(engine.tanks[i].get("flare_up", 0)) == 1
	flare_btn.visible = fl > 0
	_bare(flare_btn, GOLD if flare_btn.button_pressed else Color.WHITE, flare_btn.button_pressed)
	_bare(drone_btn, GOLD if drone_btn.button_pressed else Color.WHITE, drone_btn.button_pressed)
	flare_btn.text = "🎆 " + tr("Flare") + " ×%d" % fl
	flare_btn.disabled = fl <= 0 or phase != "aim" or up_now
	var dr: int = int(engine.tanks[i].get("drones", 0))
	drone_btn.visible = int(engine.tanks[i].get("uav", 0)) > 0
	drone_btn.text = "🛸 " + tr("Drone") + " ×%d" % dr
	drone_btn.disabled = dr <= 0 or phase != "aim" or int(engine.tanks[i].get("uav_up", 0)) == 1
	weapon_row.visible = phase == "aim"
	aim_row.visible = phase == "aim"
	extras_row.visible = phase == "aim" and (flare_btn.visible or drone_btn.visible)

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
				_local_fire()
		KEY_1, KEY_2, KEY_3, KEY_4:
			_on_weapon(event.keycode - KEY_1)

func _nudge(dx: int, dy: int) -> void:
	if not started or phase != "aim" or cover.visible:
		return
	var i: int = engine.turn
	engine.set_aim(i, engine.yaw_of(i) + dx * NUDGE, engine.angle_of(i) + dy * NUDGE)
	_sfx("tap")

func _on_fire_btn() -> void:
	if started and phase == "aim" and not cover.visible:
		_local_fire()

func _on_flare_toggled(_on: bool) -> void:
	_sfx("tap")
	_refresh_weapons()

## This phone's player fires: the flare (if ticked) goes up with the shot; online, the shot is sent first.
func _local_fire() -> void:
	var i: int = engine.turn
	var f: bool = flare_btn.button_pressed and not flare_btn.disabled
	var u: bool = drone_btn.button_pressed and not drone_btn.disabled and drone_btn.visible
	if _is_online():
		online.send_move({"y": engine.aim[i][0], "p": engine.aim[i][1], "w": engine.tanks[i].weapon, "f": 1 if f else 0, "u": 1 if u else 0})
	if f and engine.arm_flare(i) and info:
		info.add("Flares fired")
	if u and engine.arm_uav(i) and info:
		info.add("Drone strikes")
	if info and TcEngine.WEAPONS[int(engine.tanks[i].weapon)].get("cluster", false) and int(engine.tanks[i].ammo[int(engine.tanks[i].weapon)]) > 0:
		info.add("Cluster bombs dropped")
	_fire()

func _fire() -> void:
	world.fire_fx(int(engine.turn))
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
						if int(engine.tanks[1].hp) < 60:
							engine.arm_flare(1)
						engine.set_aim(1, cpu_plan.yaw, cpu_plan.pitch)
						_fire()
			"fly":
				for r in engine.step(delta):
					_landed(r)
			"done":
				result_t -= delta
				if result_t <= 0.0:
					var sh: Dictionary = engine.tanks[engine.turn]
					if int(sh.get("uav_up", 0)) == 1 and int(engine.tanks[1 - engine.turn].hp) > 0:
						phase = "drone"   # the UAV flies over first (both phones do the same)
						drone_wait = TcWorld.DRONE_TIME
						world.fly_drone(engine.turn, 1 - engine.turn)
						_sfx("tap")
					else:
						_after_shot()
			"drone":
				drone_wait -= delta
				if drone_wait <= 0.0:
					var j: int = 1 - engine.turn
					var dd: int = engine.drone_strike()
					if dd > 0:
						world.burst(engine.base(j) + Vector3(0, 1.4, 0), false)
						_sfx("hit")
						floats.append(["🛸 -%d" % dd, engine.base(j) + Vector3(0, 3.0, 0), 0.0, Color("7ad8ff")])
					result_t = 0.9
					phase = "after"
			"after":
				result_t -= delta
				if result_t <= 0.0:
					_after_shot()
	world.tick(delta, {"view": _view(), "aiming": engine.turn if phase == "aim" else -1, "chase": phase == "fly" or phase == "done",
		"winner": engine.winner, "guide": true})
	hud.queue_redraw()

## The shot (and drone) are done: next turn, or the end of the fight.
func _after_shot() -> void:
	engine.settle()
	if pending_state != null:
		var st = pending_state
		pending_state = null
		_apply_state(st)
	elif engine.is_over():
		_fight_over()
	else:
		_begin_turn()
	if _is_online() and online.is_host():
		online.push_state()   # the host's copy is the one that counts
	if pending_move != null and phase == "wait":
		var pm = pending_move
		pending_move = null
		_on_remote_move(pm)

func _landed(r: Dictionary) -> void:
	phase = "done"
	result_t = 1.4
	match str(r.kind):
		"flare":
			world.burst(r.p, false)
			_sfx("hit")
			floats.append([tr("FLARE!") + "  " + tr("Decoyed"), r.p + Vector3(0, 1.0, 0), 0.0, Color("ff7ad8")])
		"hit":
			world.burst(r.p, true)
			_sfx("explode")
			var zone := str(r.zone)
			floats.append(["-%d" % int(r.dmg) + ("  " + tr("TURRET!") if zone == "turret" else ""), r.p + Vector3(0, 1.5, 0), 0.0, Color("ff5a4a") if zone == "turret" else GOLD])
			if info and zone == "turret" and _counts_for_me(int(engine.turn)):
				info.add("Turret hits")
		"burst":
			world.burst(r.p, false)
			_sfx("hit")
			for sp in r.splash:
				floats.append(["-%d" % int(sp[1]), engine.base(int(sp[0])) + Vector3(0, 2.5, 0), 0.0, Color("ffb070")])
			if (r.splash as Array).is_empty():
				floats.append([tr("Miss"), r.p + Vector3(0, 1.0, 0), 0.0, Color(1, 1, 1, 0.8)])
		_:
			r = {}
			floats.append([tr("Out of range"), engine.base(1 - int(engine.turn)) + Vector3(0, 4, 0), 0.0, Color(1, 1, 1, 0.8)])

	var hurt := {}
	for c in r.get("cluster", []):
		hurt[int(c[0])] = int(hurt.get(int(c[0]), 0)) + int(c[1])
	for bp in r.get("bomblets", []):
		world.burst(bp, false, 0.5)
	for k in hurt:
		floats.append(["✳ -%d" % int(hurt[k]), engine.base(int(k)) + Vector3(0, 3.4, 0), 0.0, Color("ffd23a")])

func _counts_for_me(i: int) -> bool:
	if _is_online():
		return i == my_seat
	return mode == "2p" or i == 0

func _fight_over() -> void:
	started = false
	phase = "over"
	turn_snap = engine.to_dict()   # online: what a late sync sends is the finished fight
	if result_recorded:
		return
	result_recorded = true
	if not _is_online():
		SaveUtil.delete(SAVE_PATH)
	var w: int = engine.winner
	var msg: String
	if _is_online():
		var won_o: bool = w == my_seat
		msg = online.result_text(won_o)
		_pay(ONLINE_WIN_COINS if won_o else LOSS_COINS)
		if info:
			info.add("Games played")
			info.result("win" if won_o else "loss", true)
		msg += "\n" + _paid_text()
	elif mode == "2p":
		msg = tr("Player %d wins!") % (w + 1)
		if info:
			info.add("Games played")
			info.add("2-player games")
	else:
		var won := w == 0
		msg = tr("Victory!") if won else tr("Your tank is destroyed.")
		var flawless: bool = won and int(engine.tanks[0].hp) >= int(engine.tanks[0].get("max", TcEngine.MAX_HP))
		_pay((int(WIN_COINS[clampi(cpu_level, 0, 3)]) + (2 if flawless else 0)) if won else LOSS_COINS)
		if info:
			info.add("Games played")
			info.result("win" if won else "loss")
			if won:
				# (info.result already counts "Wins" and "Losses": both were counted twice until 2026-12-25)
				info.add("Wins (%s)" % LEVEL_NAMES[cpu_level])
				if flawless:
					info.add("Flawless wins")
		if mode == "contract" and won:
			var hp_k: float = float(engine.tanks[0].hp) / float(engine.tanks[0].get("max", TcEngine.MAX_HP))
			var st := 3 if hp_k >= 0.9 else (2 if hp_k >= 0.5 else 1)
			progress.stars[str(contract)] = maxi(st, int(progress.stars.get(str(contract), 0)))
			progress.contract = maxi(int(progress.contract), mini(contract + 1, CONTRACTS.size() - 1))
			pick = mini(contract + 1, CONTRACTS.size() - 1)
			_write_progress()
			msg += "\n" + tr("Contract %d of 8") % (contract + 1) + "  " + "★".repeat(st) + "☆".repeat(3 - st)
			if info:
				info.high("Contracts completed", contract + 1)
				var total := 0
				for k in progress.stars:
					total += int(progress.stars[k])
				info.high("Contract stars", total)
	if mode == "cpu" or mode == "contract":
		msg += "\n" + _paid_text()
	_card_text(end_dialog, msg)
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_callback(_show_card.bind(end_dialog))

func _card_text(dlg: Control, msg: String) -> void:
	var ml: Label = dlg.get_meta("message_label")
	ml.text = msg
	var low := size.y < 620.0   # a low window (large text): the card has to fit
	ml.add_theme_font_size_override("font_size", 17 if low else 24)
	for b in ml.get_parent().get_children():
		if b is Button:
			b.custom_minimum_size.y = 40 if low else 56
			b.add_theme_font_size_override("font_size", 18 if low else 22)

func _show_card(dlg: Control) -> void:
	if not started:
		dlg.visible = true


func _banner(t: String) -> void:
	banner = t
	banner_t = 1.6

# ---------- HUD ----------

## "Version N" of this pack (from the hub's Catalog); "" where the app has no Catalog.
func _version_text() -> String:
	var cat = get_node_or_null("/root/Catalog")
	if cat == null or not cat.has_method("version_text") or not cat.has_method("get_game"):
		return ""
	var g = cat.get_game(HELP.ID)
	return cat.version_text(g) if g is Dictionary and not g.is_empty() else ""

## A tank's colour on the bars and the marker: its trim, or its paint where the trim is too dark to see (Gold Plate).
func _tank_tone(i: int) -> Color:
	var pt := TcWorld.paint(int(engine.tanks[i].get("paint", i)))
	return pt.trim if (pt.trim as Color).get_luminance() > 0.12 else pt.body

func _draw_hud() -> void:
	mark_at = Vector2(-999, -999)
	var sz := hud.size
	var font := ThemeDB.fallback_font
	# Armour bars.
	for i in 2:
		var hp: float = clampf(float(engine.tanks[i].hp) / float(engine.tanks[i].get("max", TcEngine.MAX_HP)), 0.0, 1.0)
		var w := sz.x * 0.34
		var x := 100.0 if i == 0 else sz.x - 16.0 - w
		var r := Rect2(x, 30, w, 18)
		hud.draw_rect(r.grow(3), Color(0, 0, 0, 0.5))
		hud.draw_rect(Rect2(r.position, Vector2(r.size.x * hp, r.size.y)), _tank_tone(i))
		var fl_up := "  🎆" if int(engine.tanks[i].get("flare_up", 0)) == 1 else ""
		hud.draw_string(font, Vector2(x, 72), _who(i) + "  %d" % int(engine.tanks[i].hp) + fl_up, HORIZONTAL_ALIGNMENT_LEFT, w, 18, Color.WHITE)
	_draw_wind(Vector2(sz.x / 2.0, 120), font)
	# Pack version, bottom corner (owner 2026-12-09: "doesn't show the version number")
	var vt := _version_text()
	if vt != "":
		hud.draw_string(font, Vector2(8, sz.y - 8), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.55))
	# The enemy is far away now (95-115 m): a marker over its tank so it is easy to find.
	if phase in ["aim", "cpu", "wait"]:
		var foe: int = 1 - _view()
		var mp = world.screen_of(engine.base(foe) + Vector3(0, 4.2, 0))
		if mp != null:
			var m: Vector2 = mp
			mark_at = m
			var bob := sin(Time.get_ticks_msec() / 250.0) * 4.0
			var tc: Color = _tank_tone(foe)
			hud.draw_colored_polygon(PackedVector2Array([m + Vector2(-14, -18 + bob), m + Vector2(14, -18 + bob), m + Vector2(0, 2 + bob)]), tc)
			hud.draw_polyline(PackedVector2Array([m + Vector2(-14, -18 + bob), m + Vector2(14, -18 + bob), m + Vector2(0, 2 + bob), m + Vector2(-14, -18 + bob)]), Color(0, 0, 0, 0.8), 2.0)
			hud.draw_string(font, m + Vector2(-80, -26 + bob), "%d m" % int(roundf(engine.base(foe).distance_to(engine.base(1 - foe)))), HORIZONTAL_ALIGNMENT_CENTER, 160, 18, Color.WHITE)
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
	elif phase == "wait" and _is_online():
		var wt: String = tr("Waiting for the other player...")
		if not turn_snap.is_empty():
			wt = tr("%s is aiming…") % str(online.opponent_name()) if online.opponent_here else tr("%s disconnected — waiting...") % str(online.opponent_name())
		hud.draw_string(font, Vector2(0, sz.y * 0.82), wt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 24, Color(1, 1, 1, 0.8))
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
	# (no grey box behind the wind: owner 2026-12-10)
	#hud.draw_rect(r, Color(0, 0, 0, 0.45))
	hud.draw_string(font, c + Vector2(-70, -14), tr("WIND"), HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color(1, 1, 1, 0.9))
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
	#hud.draw_rect(Rect2(x, y0 - 10, 40, y1 - y0 + 20), Color(0, 0, 0, 0.35))   # grey box removed 2026-12-10
	var lo := -8.0
	var hi := 75.0
	var deg := -5.0
	while deg <= hi:
		var y := lerpf(y1, y0, (deg - lo) / (hi - lo))
		var big := int(deg) % 10 == 0
		hud.draw_line(Vector2(x + 4, y), Vector2(x + (24 if big else 13), y), Color(1, 1, 1, 0.95 if big else 0.6), 4.0 if big else 2.5)
		deg += 5.0
	_ruler_tag(Vector2(x + 30, lerpf(y1, y0, (engine.angle_of(engine.turn) - lo) / (hi - lo))), "%d°" % int(roundf(engine.angle_of(engine.turn))), font, false)
	var lt: Dictionary = engine.last[engine.turn]
	if not lt.is_empty():
		var la: float = float(lt.pitch) / 10.0
		hud.draw_line(Vector2(x + 4, lerpf(y1, y0, (la - lo) / (hi - lo))), Vector2(x + 34, lerpf(y1, y0, (la - lo) / (hi - lo))), Color(1, 1, 1, 0.6), 3.0)

func _draw_yaw_ruler(sz: Vector2, font: Font) -> void:
	var x0 := sz.x * 0.22
	var x1 := sz.x * 0.78
	var y := 176.0
	#hud.draw_rect(Rect2(x0 - 10, y - 4, x1 - x0 + 20, 30), Color(0, 0, 0, 0.35))   # grey box removed 2026-12-10
	var lo: float = TcEngine.YAW_RANGE[0]
	var hi: float = TcEngine.YAW_RANGE[1]
	var deg := lo
	while deg <= hi:
		var x := lerpf(x0, x1, (deg - lo) / (hi - lo))
		var big := int(deg) % 10 == 0
		hud.draw_line(Vector2(x, y), Vector2(x, y + (20 if big else 10)), Color(1, 1, 1, 0.95 if big else 0.6), 4.0 if deg == 0.0 else (3.0 if big else 2.0))
		deg += 2.0
	var lt: Dictionary = engine.last[engine.turn]
	if not lt.is_empty():
		var lx := lerpf(x0, x1, (float(lt.yaw) / 10.0 - lo) / (hi - lo))
		hud.draw_line(Vector2(lx, y - 2), Vector2(lx, y + 26), Color(1, 1, 1, 0.6), 3.0)
	var yaw: float = engine.yaw_of(engine.turn)
	var tag := Vector2(lerpf(x0, x1, (yaw - lo) / (hi - lo)), y + 44)
	if absf(mark_at.x - tag.x) < 74.0 and mark_at.y - tag.y > -16.0 and mark_at.y - tag.y < 66.0:
		tag.x = mark_at.x + (74.0 if tag.x >= mark_at.x else -74.0)      # beside the enemy's distance, not on it
	_ruler_tag(tag, ("%+d°" % int(roundf(yaw))) if absf(yaw) >= 0.5 else "0°", font, true)

func _ruler_tag(p: Vector2, txt: String, font: Font, centred: bool) -> void:
	# plain white number, no yellow box (owner 2026-12-10); a dark outline keeps it readable on the sky
	var r := Rect2(p - Vector2(31 if centred else 0, 15), Vector2(62, 30))
	hud.draw_string_outline(font, r.position + Vector2(0, 22), txt, HORIZONTAL_ALIGNMENT_CENTER, 62, 22, 4, Color(0, 0, 0, 0.7))
	hud.draw_string(font, r.position + Vector2(0, 22), txt, HORIZONTAL_ALIGNMENT_CENTER, 62, 22, Color.WHITE)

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

## Saved at any moment: a shot in the air is flown to its end in the saved copy (until 2026-12-25
## leaving with one in the air lost the fight, and leaving just after a hit gave a second shot).
func _save_game() -> void:
	if not started or mode == "online":
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "level": cpu_level, "contract": contract, "engine": _settled_copy()})

func _settled_copy() -> Dictionary:
	if not phase in ["fly", "done", "drone", "after"]:
		return engine.to_dict()
	var c = TcEngine.new()
	c.from_dict(engine.to_dict())
	for i in 2:   # what a save leaves out while a shot is on its way
		for k in ["flare_up", "uav_up"]:
			c.tanks[i][k] = int(engine.tanks[i].get(k, 0))
	if phase == "fly" and not engine.shot.is_empty():
		c.shot = engine.shot.duplicate(true)
		for n in 4000:
			if c.shot.is_empty():
				break
			c.step(TcEngine.DT)
	if phase != "after" and int(c.tanks[c.turn].get("uav_up", 0)) == 1 and int(c.tanks[1 - c.turn].hp) > 0:
		c.drone_strike()
	c.settle()
	return c.to_dict()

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
	if mode == "online":
		mode = "cpu"
	cpu_level = int(d.get("level", 1))
	contract = int(d.get("contract", 0))
	world.rebuild()
	world.snap_camera(_view())
	started = true
	result_recorded = false
	end_dialog.visible = false
	pick = contract
	if engine.is_over():   # the shot in the air ended the fight
		_fight_over()
		return
	_begin_turn()

func _who(i: int) -> String:
	if _is_online():
		return tr("You") if i == my_seat else str(online.opponent_name())
	if mode == "2p":
		return tr("Player %d") % (i + 1)
	return tr("You") if i == 0 else tr("CPU")

# ---------- online ----------

func _online_state() -> Dictionary:
	return turn_snap

func _on_online_started(my_player: int) -> void:
	mode = "online"
	my_seat = 0 if my_player == 1 else 1
	home.hide_home()   # an online fight never touches the local save
	if online.is_host():
		_online_reset()
	else:
		_wait_for_host()
		online.send_move({"stats": _my_stats()})

## Host: a new fight with both players' Shop upgrades (the guest's arrive with its first message).
func _online_reset() -> void:
	var me := _my_stats()
	var gs: Dictionary = guest_stats if not guest_stats.is_empty() else _clamp_stats({})
	var gp: int = int(gs.paint)
	if gp == int(me.paint):
		gp = 1 if gp != 1 else 0   # two tanks the same colour can't be told apart
	engine.reset(-1, {"hp": [int(me.hp), int(gs.hp)], "pow": [int(me.pow), int(gs.pow)], "armor": [int(me.armor), int(gs.armor)],
		"extra": [me.extra, gs.extra], "flares": [int(me.flares), int(gs.flares)], "paint": [int(me.paint), gp],
		"cluster": [int(me.cluster), int(gs.cluster)], "uav": [int(me.uav), int(gs.uav)],
		"graffiti": [int(me.graffiti), int(gs.graffiti)], "flag": [int(me.flag), int(gs.flag)]})
	world.rebuild()
	world.snap_camera(my_seat)
	started = true
	spotter = false
	result_recorded = false
	pending_state = null
	pending_move = null
	end_dialog.visible = false
	_begin_turn()
	online.push_state()

func _wait_for_host() -> void:
	pending_move = null
	started = true
	phase = "wait"
	turn_snap = {}
	end_dialog.visible = false
	cover.visible = false
	_refresh_weapons()

func _on_remote_new_game() -> void:
	end_dialog.visible = false
	if online.is_host():
		_online_reset()
	else:
		_wait_for_host()

## The most a legit Shop can reach (UPGRADES), so a tampered guest can't send more.
func _clamp_stats(gs: Dictionary) -> Dictionary:
	var top := _stats_for(_max_ups())
	var ex = gs.get("extra", [0, 0])
	if not ex is Array or (ex as Array).size() != 2:
		ex = [0, 0]
	return {"hp": clampi(int(gs.get("hp", TcEngine.MAX_HP)), TcEngine.MAX_HP, int(top.hp)),
		"pow": clampi(int(gs.get("pow", 100)), 100, int(top.pow)), "armor": clampi(int(gs.get("armor", 0)), 0, int(top.armor)),
		"extra": [clampi(int(ex[0]), 0, int(top.extra[0])), clampi(int(ex[1]), 0, int(top.extra[1]))],
		"flares": clampi(int(gs.get("flares", 0)), 0, int(top.flares)), "paint": clampi(int(gs.get("paint", 1)), 0, TcWorld.PAINTS.size() - 1),
		"cluster": clampi(int(gs.get("cluster", 0)), 0, int(top.cluster)), "uav": clampi(int(gs.get("uav", 0)), 0, int(top.uav)),
		"graffiti": clampi(int(gs.get("graffiti", 0)), 0, TcWorld.GRAFFITI.size() - 1), "flag": clampi(int(gs.get("flag", 0)), 0, TcWorld.FLAGS.size() - 1)}

func _on_remote_move(p: Dictionary) -> void:
	if p.has("stats"):
		if online.is_host() and p.stats is Dictionary:
			guest_stats = _clamp_stats(p.stats)
			if engine.shots == 0 and not phase in ["fly", "done", "drone", "after"]:
				_online_reset()   # nobody has fired yet: start again with the guest's tank as bought
			else:
				online.push_state()
		return
	if not p.has("y") or engine.is_over():
		return
	if engine.turn == my_seat and not phase in ["fly", "done", "drone", "after"]:
		return
	if phase in ["fly", "done", "drone", "after"]:
		pending_move = p   # fired just before our copy of the last shot landed: play it next
		return
	if phase != "wait" and phase != "aim":
		return
	var i: int = engine.turn
	engine.pick_weapon(i, clampi(int(p.get("w", 0)), 0, TcEngine.WEAPONS.size() - 1))
	engine.aim[i] = [clampi(int(p.y), -300, 300), clampi(int(p.p), -80, 750)]
	if int(p.get("f", 0)) == 1:
		engine.arm_flare(i)
	if int(p.get("u", 0)) == 1:
		engine.arm_uav(i)
	_fire()

func _on_remote_state(st: Dictionary) -> void:
	if phase in ["fly", "done", "drone", "after"]:
		pending_state = st   # after this shot lands
		return
	_apply_state(st)

func _apply_state(st: Dictionary) -> void:
	var same: bool = engine.seed_ == int(st.get("seed", -1)) and engine.shots > 0
	if not engine.from_dict(st):
		return
	if not same:
		result_recorded = false
		pending_move = null
	if not same:
		world.rebuild()
		world.snap_camera(my_seat)
	if engine.is_over():
		if not result_recorded:   # a late copy of a finished fight must not hide the result
			_fight_over()
		return
	started = true
	end_dialog.visible = false
	_begin_turn()

# ---------- shop (2026-11-30) ----------

## Coins a win pays (Easy..Expert; Contracts by their level), +2 flawless; online win; any loss.
const WIN_COINS := [3, 5, 7, 9]
const ONLINE_WIN_COINS := 5
const LOSS_COINS := 1
## Upgrades: ranks 0..max; the next rank costs base + step * rank.
## Ranks and prices (owner 2026-12-01): small steps for armour / gun / hull, expensive
## shell racks and flares. Ids are saved: never rename; a lower "max" clamps old saves.
const UPGRADES := [
	{"id": "armor", "name": "Armour Plating", "how": "Every rank: 1% less damage taken.", "max": 30, "base": 10, "step": 3},
	{"id": "gun", "name": "Gun Power", "how": "Every rank: your shells do 1% more damage.", "max": 40, "base": 10, "step": 3},
	{"id": "hull", "name": "Reinforced Hull", "how": "Every rank: +1 armour at the start of a fight.", "max": 40, "base": 8, "step": 2},
	{"id": "heavy", "name": "Heavy Shell Rack", "how": "Every rank: one more Heavy Shell per fight.", "max": 3, "base": 150, "step": 100},
	{"id": "dart", "name": "Dart Rack", "how": "Every rank: one more Dart per fight.", "max": 3, "base": 150, "step": 100},
	{"id": "flare", "name": "Flares", "how": "Every rank: one flare per fight. Fire it with your shot: the enemy's next direct hit bursts on it instead (a near miss still splashes).", "max": 3, "base": 200, "step": 150},
	{"id": "cluster", "name": "Cluster Bomb", "how": "One Cluster Bomb per fight: where it lands it scatters bomblets all around. Every rank: one more bomblet (4 at rank 1).", "max": 5, "base": 120, "step": 80},
	{"id": "uav", "name": "UAV Drone", "how": "Two drones per fight. Send one with your shot: it flies over after the shot lands and strikes the enemy. Every rank: +1 damage (6 at rank 1).", "max": 20, "base": 60, "step": 15},
]

func _up(id: String) -> int:
	return int((progress.get("up", {}) as Dictionary).get(id, 0))

func _max_ups() -> Dictionary:
	var m := {}
	for u in UPGRADES:
		m[u.id] = int(u.max)
	return m

func _stats_for(up: Dictionary) -> Dictionary:
	return {"hp": TcEngine.MAX_HP + int(up.get("hull", 0)), "pow": 100 + int(up.get("gun", 0)),
		"armor": int(up.get("armor", 0)), "extra": [int(up.get("heavy", 0)), int(up.get("dart", 0))],
		"flares": int(up.get("flare", 0)), "paint": _worn("paint"),
		"cluster": int(up.get("cluster", 0)), "uav": int(up.get("uav", 0)),
		"graffiti": _worn("graffiti"), "flag": _worn("flag")}

## Paint, graffiti and flags are looks only: free for subscribers while they subscribe; upgrades
## cost them 25% less (money model, owner 2026-12-23). What was bought with coins stays.
func _has(id: String, cost: int) -> bool:
	return cost == 0 or HomeKit.full_access() or (progress.get("owned", []) as Array).has(id)

func _worn(kind: String) -> int:
	var list: Array = TcWorld.PAINTS if kind == "paint" else (TcWorld.GRAFFITI if kind == "graffiti" else TcWorld.FLAGS)
	var k := clampi(int(progress.get(kind, 0)), 0, list.size() - 1)
	return k if _has(("" if kind == "paint" else kind.left(1) + "_") + str(list[k].id), int(list[k].cost)) else 0

static func _cost(u: Dictionary, r: int) -> int:
	var n: int = int(u.base) + int(u.step) * r
	return int(round(n * 0.75)) if HomeKit.full_access() else n

func _my_stats() -> Dictionary:
	return _stats_for(progress.get("up", {}))

var _last_paid := 0

func _pay(n: int) -> void:
	_last_paid = n
	if n <= 0:
		return
	progress["wallet"] = int(progress.get("wallet", 0)) + n
	progress["earned"] = int(progress.get("earned", 0)) + n
	_write_progress()

func _paid_text() -> String:
	return tr("+%d 🪙 for the Shop (%d 🪙)") % [_last_paid, int(progress.get("wallet", 0))]

var shop_body: VBoxContainer
var shop_overlay: Control
var shop_note: Label

func _open_shop() -> void:
	var parts: Array = home._overlay(tr("🛒 Shop"), GOLD, true)
	shop_overlay = parts[0]
	shop_body = parts[1]
	(shop_overlay.get_meta("nav") as Button).text = tr("‹ Back")
	shop_overlay.z_index = 10   # over the end-of-fight dialog too
	shop_overlay.show()
	_fill_shop()

func _fill_shop() -> void:
	if shop_body == null or not is_instance_valid(shop_body):
		return
	for c in shop_body.get_children():
		c.queue_free()
	var wl := HomeKit.label("%d 🪙" % int(progress.get("wallet", 0)), 34, GOLD)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(wl)
	var how := HomeKit.label(tr("Win fights to earn coins: Easy 3, Normal 5, Hard 7, Expert 9, +2 flawless; online win 5; a loss 1."), 20, Color(1, 1, 1, 0.7))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(how)
	shop_note = HomeKit.label(tr("Every paint, graffiti and flag is yours and upgrades cost 25% less while you subscribe.") if HomeKit.full_access() else "", 20, GOLD)
	shop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(shop_note)
	shop_body.add_child(HomeKit.label(tr("Paint").to_upper(), 22, Color(1, 1, 1, 0.55)))
	for k in TcWorld.PAINTS.size():
		var pt: Dictionary = TcWorld.PAINTS[k]
		var owned: bool = _has(str(pt.id), int(pt.cost))
		var wearing: bool = _worn("paint") == k
		var btxt := tr("Wearing") if wearing else (tr("Wear") if owned else "%d 🪙" % int(pt.cost))
		shop_body.add_child(_shop_row(tr(str(pt.name)), "", [pt.body, pt.trim], btxt, wearing, _buy_paint.bind(k)))
	for kind in ["graffiti", "flag"]:
		var list: Array = TcWorld.GRAFFITI if kind == "graffiti" else TcWorld.FLAGS
		shop_body.add_child(HomeKit.label(tr("Graffiti" if kind == "graffiti" else "Flag").to_upper(), 22, Color(1, 1, 1, 0.55)))
		for k in list.size():
			var it: Dictionary = list[k]
			var own: bool = _has(kind.left(1) + "_" + str(it.id), int(it.cost))
			var on: bool = _worn(kind) == k
			var bt := tr("Wearing") if on else (tr("Wear") if own else "%d 🪙" % int(it.cost))
			var sw: Array = []
			if kind == "graffiti":
				sw = [] if k == 0 else [Color(0.15, 0.15, 0.15), it.color]
			elif k > 0:
				sw = [it.cols[0], it.cols[1]]
			shop_body.add_child(_shop_row(tr(str(it.name)), "", sw, bt, on, _buy_look.bind(kind, k)))
	shop_body.add_child(HomeKit.label(tr("Upgrades").to_upper(), 22, Color(1, 1, 1, 0.55)))
	var note := HomeKit.label(tr("Upgrades count against the computer and online, not on 1 phone with 2 players."), 20, Color(1, 1, 1, 0.7))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_body.add_child(note)
	for u in UPGRADES:
		var r := _up(u.id)
		var maxed: bool = r >= int(u.max)
		var cost: int = _cost(u, r)
		shop_body.add_child(_shop_row(tr(str(u.name)) + "  %d/%d" % [r, int(u.max)], tr(str(u.how)), [], tr("MAX") if maxed else "%d 🪙" % cost, maxed, _buy_up.bind(str(u.id))))

## A row: swatch (paints), name + description, and the button. A price asks first
## ("Buy? 40 🪙"): the second tap buys.
func _shop_row(title: String, desc: String, swatch: Array, btxt: String, off: bool, action: Callable) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.0)   # §19f: no plate behind the row
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	if not swatch.is_empty():
		var sw := ColorRect.new()
		sw.color = swatch[0]
		sw.custom_minimum_size = Vector2(56, 56)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var stripe := ColorRect.new()
		stripe.color = swatch[1]
		stripe.position = Vector2(0, 22)
		stripe.size = Vector2(56, 12)
		sw.add_child(stripe)
		row.add_child(sw)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var t := HomeKit.label(title, 24, Color.WHITE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	if desc != "":
		var d := HomeKit.label(desc, 18, Color(1, 1, 1, 0.65))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(d)
	var b := Button.new()
	b.text = btxt
	b.custom_minimum_size = Vector2(150, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = off
	_bare(b, HomeKit.LIME if off else (GOLD if btxt.ends_with("🪙") else Color.WHITE), off)
	b.add_theme_color_override("font_disabled_color", HomeKit.LIME)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_on_shop_button.bind(b, btxt, action))
	row.add_child(b)
	return panel

func _on_shop_button(b: Button, btxt: String, action: Callable) -> void:
	if btxt.ends_with("🪙") and not b.has_meta("sure"):
		b.set_meta("sure", true)
		b.text = tr("Buy?") + " " + btxt
		return
	action.call()

func _spend(n: int) -> bool:
	if int(progress.get("wallet", 0)) < n:
		_fill_shop()
		if shop_note:
			shop_note.text = tr("Not enough coins yet: win a few fights.")
		return false
	progress["wallet"] = int(progress.get("wallet", 0)) - n
	return true

func _buy_paint(k: int) -> void:
	var pt: Dictionary = TcWorld.PAINTS[k]
	var owned: Array = progress.get("owned", [])
	if not _has(str(pt.id), int(pt.cost)):
		if not _spend(int(pt.cost)):
			return
		owned.append(str(pt.id))
		progress["owned"] = owned
		_sfx("win")
	progress["paint"] = k
	_write_progress()
	if started and (mode == "cpu" or mode == "contract") and engine.tanks.size() == 2:
		engine.tanks[0].paint = k
		world.rebuild()
	_fill_shop()

## Graffiti / flags: buy once (owned ids "g_<id>" / "f_<id>"), then wear for free.
func _buy_look(kind: String, k: int) -> void:
	var list: Array = TcWorld.GRAFFITI if kind == "graffiti" else TcWorld.FLAGS
	var it: Dictionary = list[k]
	var key: String = kind.left(1) + "_" + str(it.id)
	var owned: Array = progress.get("owned", [])
	if not _has(key, int(it.cost)):
		if not _spend(int(it.cost)):
			return
		owned.append(key)
		progress["owned"] = owned
		_sfx("win")
	progress[kind] = k
	_write_progress()
	if started and (mode == "cpu" or mode == "contract") and engine.tanks.size() == 2:
		engine.tanks[0][kind] = k
		world.rebuild()
	_fill_shop()

func _buy_up(id: String) -> void:
	for u in UPGRADES:
		if u.id != id:
			continue
		var r := _up(id)
		if r >= int(u.max) or not _spend(_cost(u, r)):
			return
		var up: Dictionary = progress.get("up", {})
		up[id] = r + 1
		progress["up"] = up
		_write_progress()
		_sfx("win")
	_fill_shop()

func _set_skin(name_: String) -> void:
	skin = name_
	if world:
		world.set_voodoo(name_ == "voodoo")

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

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_cpu.bind(1))

func review_result() -> void:
	started = true
	engine.winner = 0
	_fight_over()
	_show_card(end_dialog)
