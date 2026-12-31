extends Control

## City Defense RELOADED screen (owner 2026-12-03): HUD, build pads, shop
## panel and all drawing for city_defense_reloaded_engine.gd. Lives on top of
## the classic screen while a mission runs; the game wires pause / home.
## Planes, bombs and buildings are drawn with rectangles and lines (cheap);
## the skyline is one baked picture (city_defense_backdrop.gd).

const RlEngine = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const Backdrop = preload("res://scripts/games/city_defense/city_defense_backdrop.gd")
const HomeKit = preload("res://scripts/games/city_defense/home_kit.gd")
const SoundLib = preload("res://scripts/games/city_defense/sound_lib.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Result = preload("res://scripts/games/city_defense/city_defense_result.gd")
const PROGRESS_PATH := "user://city_defense_reloaded.json"

const COIN := Color("ffcf3a")
const BOSS_NAMES := {"zeppelin": "Iron Zeppelin", "fortress": "Sky Fortress", "carrier": "Gunship Carrier", "dreadnought": "Dreadnought",
	"battleship": "Sky Battleship", "mothership": "Mothership",
	"scorpion": "Desert Scorpion", "iceclad": "Iceclad", "firehawk": "Fire Hawk", "hivequeen": "Hive Queen",
	"stormcrown": "Storm Crown", "leviathan": "Leviathan"}
## The new enemies (owner 2026-12-30): name and what to do about it, shown the first time one is met.
const KIND_NAMES := {"jammer": "Jammer", "ironclad": "Ironclad", "ace": "Ace", "diver": "Diver", "hive": "Hive"}
const KIND_TIPS := {
	"jammer": "It silences automatic guns. Shoot it yourself!",
	"ironclad": "Light automatic shells bounce off its armour.",
	"ace": "It weaves: automatic guns miss it.",
	"diver": "It dives at your buildings. Stop it!",
	"hive": "It bursts into drones when it falls.",
}
## Missions under a dark sky (light bombs, searchlights) and the weather over each.
const NIGHT := [false, false, true, true, true, true, false, false, true, true, true, true]
const WEATHER := ["", "", "", "rain", "", "rain", "", "snow", "ash", "", "", "rain"]
# const BUILD_NAMES := {"cannon": "🎯 Cannon", "auto": "🤖 Auto cannon", "flak": "💥 Flak gun", "sam": "🚀 SAM launcher"}
const BUILD_NAMES := {"cannon": "🎯 Cannon", "auto": "🤖 Auto cannon", "flak": "💥 Flak gun", "sam": "🚀 SAM launcher",
	"drone": "🛸 Drone bay", "tower": "🏢 Fortified tower", "civil": "⛑ Civil Defence"}
const BUILD_HOW := {
	"cannon": "You aim it: tap the sky.",
	"auto": "Helps you: aims at the nearest plane and fires by itself.",
	"flak": "Fires by itself at anything close.",
	"sam": "Fires homing missiles at planes by itself.",
	"drone": "Sends out a drone that hunts planes and bombs until its ammo runs out, then comes back to refill.",
	"tower": "A tall block with a machine-gun nest on the roof: shreds bombs and missiles. From Lv 3 it also sends out a drone.",
	"civil": "Slowly repairs the city, but only while nothing is hitting the ground.",
}
## Music per mission: a calm, nostalgic start, louder as the war grows.
const MUSIC := [["calm", 0], ["lively", 1], ["lively", 2], ["techno", 1], ["lively", 1], ["techno", 0],
	["lively", 2], ["calm", 1], ["techno", 2], ["lively", 0], ["techno", 1], ["techno", 0]]

var engine
var info = null
var on_pause: Callable
var on_home: Callable
var on_save: Callable      # keep this mission for Resume
var on_done: Callable      # the mission ended: nothing to resume
var home = null            # the kit: the Continue help
var burst := Color(0.55, 0.95, 1.0)   # your own shells and their bursts (⚙ Options, subscribers)
var running := false
var field: Control
var coins_label: Label
var wave_label: Label
var flare_btn: Button
var flare_buy_btn: Button
var crew_btn: Button
var go_btn: Button
var panel: PanelContainer
var panel_box: VBoxContainer
var panel_rows: GridContainer   # one column on a phone, two in a wide window
var panel_scroll: ScrollContainer   # only scrolls when the rows are taller than the window (text size 1.4)
var panel_slot := -1
var panel_sig := ""
var shake_off := Vector2.ZERO
var end_dialog: Control
var backdrop: ImageTexture
var baked_for := Vector2.ZERO
var baked_mission := -1
var banner := ""
var banner_t: float = 0.0
var anim: float = 0.0
var shake: float = 0.0
var rain: Array = []
var clouds: Array = []     # Vector3(x 0-1, y 0-1, depth 0-1)
var sound_gap := {}
var result_done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	engine = RlEngine.new()
	_build_ui()
	var r := RandomNumberGenerator.new()
	for i in 70:
		rain.append(Vector2(r.randf(), r.randf()))
	for i in 7:
		clouds.append(Vector3(r.randf(), r.randf(), r.randf()))

# ---------- progress ----------

static func progress() -> Dictionary:
	var d = SaveUtil.read(PROGRESS_PATH)
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
	var best: Array = d.get("best", [])
	while best.size() < RlEngine.MISSIONS.size():
		best.append(0)
	# "stars": the hardest difficulty each mission was cleared on (0 not yet, 1 Easy, 2 Normal, 3 Hard).
	# Wins from before the difficulties (2026-12-30) were on what is now Easy.
	var stars: Array = d.get("stars", [])
	while stars.size() < RlEngine.MISSIONS.size():
		stars.append(1 if int(best[stars.size()]) > 0 else 0)
	# A cleared mission opens the next one, also when that one was added later: whoever had won the
	# last of the first four missions stayed locked out of 5 and 6 ("unlocked" was saved as 4).
	var open := clampi(int(d.get("unlocked", 1)), 1, RlEngine.MISSIONS.size())
	for i in RlEngine.MISSIONS.size():
		if int(stars[i]) > 0 or int(best[i]) > 0:
			open = maxi(open, mini(i + 2, RlEngine.MISSIONS.size()))
	return {"unlocked": open, "best": best, "stars": stars, "diff": clampi(int(d.get("diff", 1)), 0, RlEngine.DIFFICULTY.size() - 1),
		"met": d.get("met", [])}

static func set_difficulty(i: int) -> void:
	var p := progress()
	p.diff = i
	_save_progress(p)

static func _save_progress(p: Dictionary) -> void:
	SaveUtil.write(PROGRESS_PATH, p)

# ---------- UI ----------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 12)
	top.add_theme_constant_override("margin_right", 12)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause_pressed)
	Result.bare_pause(pause_btn)   # §19f: the bare bars, no frame
	bar.add_child(pause_btn)
	coins_label = Label.new()
	coins_label.add_theme_font_size_override("font_size", 34)
	coins_label.add_theme_color_override("font_color", COIN)
	coins_label.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0, 0.9))
	coins_label.add_theme_constant_override("outline_size", 8)
	coins_label.custom_minimum_size = Vector2(150, 64)
	coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(coins_label)
	wave_label = Label.new()
	wave_label.add_theme_font_size_override("font_size", 20)
	wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(wave_label)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fm.add_theme_constant_override("margin_left", 4)
	fm.add_theme_constant_override("margin_right", 4)
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(_on_field_resized)
	fm.add_child(field)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 10)
	bm.add_theme_constant_override("margin_right", 10)
	bm.add_theme_constant_override("margin_bottom", 14)
	root.add_child(bm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bm.add_child(row)
	flare_btn = _bar_button(row, _on_flare)
	flare_buy_btn = _bar_button(row, _on_flare_buy)
	crew_btn = _bar_button(row, _on_crew)
	for b in [flare_btn, flare_buy_btn, crew_btn]:
		Result.bare(b, COIN)   # §19f: bare text; Go! is the one boxed action
	go_btn = _bar_button(row, _on_go)
	HomeKit.style_button(go_btn, HomeKit.LIME)

	panel = PanelContainer.new()
	panel.visible = false
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.custom_minimum_size = Vector2(300, 0)
	add_child(panel)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 6)
	panel.add_child(panel_box)
	panel_box.minimum_size_changed.connect(func(): _place_panel.call_deferred())

	# The end card is built by _show_end() when a mission ends (was: UI.build_dialog in the middle).

func _bar_button(row: HBoxContainer, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 19)
	# b.clip_text = true   # cut "¡Ya! (30)" at text size 1.4: each button is now as wide as its text
	b.pressed.connect(action)
	row.add_child(b)
	return b

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.05, 0.12, 0.96)
	s.border_color = Color(COIN, 0.8)
	s.set_border_width_all(2)
	s.set_corner_radius_all(14)
	s.set_content_margin_all(12)
	return s

# ---------- missions ----------

## Starts mission m from its beginning, on the difficulty picked on the mission list.
func start(m: int) -> void:
	engine.difficulty = int(progress().diff)
	visible = true
	running = true
	result_done = false
	_close_end()
	panel.visible = false
	engine.reset(m, field.size if field.size.x > 0 else Vector2(704, 1000))
	if info and info.has_method("level_start"):
		info.level_start(engine.mission + 1)
	_begin()

## Back into a mission left earlier (engine.snapshot()), at the start of its build break.
func resume(d: Dictionary) -> bool:
	if not engine.restore(d, field.size if field.size.x > 0 else Vector2(704, 1000)):
		return false
	visible = true
	running = true
	result_done = false
	_close_end()
	panel.visible = false
	if info and info.has_method("level_start"):
		info.level_start(engine.mission + 1)
	_begin()
	return true

func _begin() -> void:
	_bake()
	var md: Dictionary = RlEngine.MISSIONS[engine.mission]
	_show_banner(tr("Mission %d") % (engine.mission + 1) + "\n" + tr(md.name), 3.0)
	var mu: Array = MUSIC[engine.mission]
	_music(mu[0], mu[1])
	_update_hud()

func stop() -> void:
	running = false
	visible = false

func _on_field_resized() -> void:
	if field.size.x <= 0.0:
		return
	engine.resize(field.size)
	if running and (absf(field.size.x - baked_for.x) > 4.0 or absf(field.size.y - baked_for.y) > 4.0):
		_bake()
	field.queue_redraw()

func _bake() -> void:
	if field.size.x <= 0.0:
		return
	baked_for = field.size
	baked_mission = engine.mission
	backdrop = Backdrop.bake(engine.mission, field.size, engine.ground)
	engine.place_roofs(Backdrop.roofs)

func _show_banner(t: String, secs: float = 2.2) -> void:
	banner = t
	banner_t = secs

func _update_hud() -> void:
	coins_label.text = "🪙 %d" % engine.coins
	var t: String
	match engine.state:
		"boss":
			t = tr("BOSS")
		"prep":
			t = tr("Build!") + "  " + tr("Wave %d / %d") % [mini(engine.wave + 1, engine.waves()), engine.waves()] if engine.wave < engine.waves() else tr("Build!") + "  " + tr("Boss next")
		_:
			t = tr("Wave %d / %d") % [engine.wave, engine.waves()]
	wave_label.text = tr("Mission %d") % (engine.mission + 1) + "  ·  " + tr(engine.diff().name) + "\n" + t
	var b: Array = engine.builds()
	flare_btn.visible = "flares" in b
	flare_buy_btn.visible = "flares" in b
	crew_btn.visible = "crew" in b
	flare_btn.text = "🎆 ×%d" % engine.flares
	flare_btn.disabled = engine.flares <= 0
	flare_buy_btn.text = "+🎆 %d" % RlEngine.FLARE_COST
	flare_buy_btn.disabled = engine.coins < RlEngine.FLARE_COST or engine.flares >= RlEngine.FLARE_MAX
	var cc: int = engine.crew_cost()
	crew_btn.text = ("🚒 " + tr("Lv %d") % engine.crew) + ("  ⬆%d" % cc if cc > 0 else "")
	crew_btn.disabled = cc <= 0 or engine.coins < cc
	go_btn.visible = engine.state == "prep"
	go_btn.text = "⚔ " + tr("Go! (%d)") % ceili(engine.prep_t)

# ---------- input ----------

func _on_field_input(event: InputEvent) -> void:
	if not running or result_done or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos: Vector2 = event.position
	var pad: int = engine.slot_at(pos)
	if pad >= 0:
		_open_panel(pad)
		return
	if panel.visible:
		panel.visible = false
		return
	if engine.fire(pos):
		_snd("impact/metal_heavy", -8.0, 0.05, randf_range(0.8, 1.0))
	else:
		_sfx("invalid")

func _on_pause_pressed() -> void:
	panel.visible = false
	if on_pause.is_valid():
		on_pause.call()

func _on_flare() -> void:
	if engine.use_flare():
		_snd("scifi/force_field", -6.0)
		_show_banner(tr("Flares!"), 1.0)
	else:
		_sfx("invalid")
	_update_hud()

func _on_flare_buy() -> void:
	if engine.buy_flare():
		_snd("rpg/handle_coins", -6.0)
	_update_hud()

func _on_crew() -> void:
	if engine.buy_crew():
		_snd("rpg/handle_coins", -6.0)
		_show_banner(tr("Fire crew Lv %d: fires go out faster") % engine.crew, 1.8)
	_update_hud()

func _on_go() -> void:
	engine.go()

# ---------- build panel ----------

func _open_panel(i: int) -> void:
	panel_slot = i
	_fill_panel()
	panel.visible = true
	_place_panel()

## Beside its pad, as tall as its rows and never past the bottom of the window.
func _place_panel() -> void:
	if not panel.visible or panel_slot < 0 or panel_rows == null:
		return
	var i := panel_slot
	var need: float = panel_rows.get_combined_minimum_size().y
	var used := 80.0 + 8.0 + 24.0   # above the panel, below it, its own margins
	for c in panel_box.get_children():
		if c != panel_scroll and not c.is_queued_for_deletion():
			used += c.get_combined_minimum_size().y + 6.0
	panel_scroll.custom_minimum_size.y = minf(need, maxf(120.0, size.y - used))
	panel.reset_size()
	var x: float = field.global_position.x - global_position.x + float(engine.slots[i].x) - panel.size.x / 2.0
	x = clampf(x, 8.0, size.x - panel.size.x - 8.0)
	var y: float = field.global_position.y - global_position.y + engine.base_y(engine.slots[i]) - 90.0 - panel.size.y
	panel.position = Vector2(x, clampf(y, 80.0, maxf(80.0, size.y - panel.size.y - 8.0)))

func _fill_panel() -> void:
	for c in panel_box.get_children():
		c.queue_free()
	var i := panel_slot
	var s: Dictionary = engine.slots[i]
	var head := Label.new()
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", COIN)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()   # the title and ✕, always in view
	top.add_child(head)
	var shut := Button.new()
	shut.text = "✕"
	shut.custom_minimum_size = Vector2(64, 60)
	shut.add_theme_font_size_override("font_size", 26)
	shut.pressed.connect(_close_panel)
	Result.bare(shut, COIN)
	top.add_child(shut)
	panel_box.add_child(top)
	panel_scroll = ScrollContainer.new()
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_rows = GridContainer.new()
	panel_rows.columns = 2 if s.kind == "" and size.x > size.y else 1
	panel_rows.add_theme_constant_override("h_separation", 16)
	panel_rows.add_theme_constant_override("v_separation", 6)
	panel_scroll.add_child(panel_rows)
	if s.kind == "":
		head.text = tr("Build pad %d") % (i + 1)
		if s.get("fort", false):
			head.text = "🏰 " + tr("Fortified rooftop")
			var fl := HomeKit.label(tr("Up on a roof: holds a fortified tower, and anything built here is armoured (+2 HP)."), 15, Color(1, 1, 1, 0.65), true)
			fl.custom_minimum_size = Vector2(270, 0)
			panel_box.add_child(fl)
	panel_box.add_child(panel_scroll)
	if s.kind == "":
		for k in RlEngine.KINDS:
			if engine.allowed(i, k):
				var c: int = engine.build_cost(k)
				_panel_button(tr(BUILD_NAMES[k]) + "  ·  %d 🪙" % c, tr(BUILD_HOW[k]), engine.coins >= c and engine.can_play(), _on_build.bind(k))
	else:
		head.text = tr(BUILD_NAMES[s.kind]) + "  " + tr("Lv %d") % int(s.lvl) + " / %d" % engine.max_level(s.kind)
		var u: int = engine.upgrade_cost(i)
		if u > 0:
			_panel_button("⬆ " + tr("Upgrade to Lv %d") % (int(s.lvl) + 1) + "  ·  %d 🪙" % u, _upgrade_how(s.kind), engine.coins >= u and engine.can_play(), _on_upgrade)
		else:
			var l := Label.new()
			l.text = tr("Fully upgraded")
			l.add_theme_font_size_override("font_size", 18)
			panel_rows.add_child(l)
		_panel_button("♻ " + tr("Sell") + "  ·  +%d 🪙" % engine.sell_value(i), tr("Frees the pad for something else."), engine.can_play(), _on_sell)
	# _panel_button("✕ " + tr("Close"), "", true, _close_panel)   # now the ✕ next to the title

func _upgrade_how(kind: String) -> String:
	match kind:
		# "cannon": return tr("Reloads faster, bigger blast, faster shells, more damage.")
		"cannon":
			var lv: int = engine.slots[panel_slot].lvl
			return tr("Reload %.1f s → %.1f s, bigger blast, more damage.") % [engine.cannon_reload(lv), engine.cannon_reload(lv + 1)]
		"auto":
			var la: int = engine.slots[panel_slot].lvl
			return tr("Reload %.1f s → %.1f s, bigger blast.") % [engine.auto_reload(la), engine.auto_reload(la + 1)]
		"flak": return tr("Fires faster and reaches further.")
		"sam": return tr("Reloads faster and hits harder.")
		"drone":
			match int(engine.slots[panel_slot].lvl):
				1: return tr("More ammo: %d → %d shots.") % [engine.drone_ammo(1), engine.drone_ammo(2)]
				2: return tr("Faster refill: %.1f s → %.1f s.") % [engine.drone_refill(2), engine.drone_refill(3)]
				_: return tr("Double damage.")
		"tower":
			var lt: int = engine.slots[panel_slot].lvl
			return tr("Fires faster and reaches further.") + ("  " + tr("Lv 3: adds a drone.") if lt == 2 else "")
		"civil":
			var lc: int = engine.slots[panel_slot].lvl
			return tr("Repairs faster: +1%% every %.1f s → %.1f s.") % [engine.civil_every(lc), engine.civil_every(lc + 1)]
	return ""

func _panel_button(text: String, sub: String, enabled: bool, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(0, 54)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(action)
	Result.bare(b, COIN, HORIZONTAL_ALIGNMENT_LEFT)   # §19f: the panel is the one box, its rows are text
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	panel_rows.add_child(cell)
	cell.add_child(b)
	if sub != "":
		var l := Label.new()
		l.text = sub
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(270, 0)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
		cell.add_child(l)

func _on_build(kind: String) -> void:
	if engine.build(panel_slot, kind):
		_snd("rpg/handle_coins", -4.0)
		panel.visible = false
	_update_hud()

func _on_upgrade() -> void:
	if engine.upgrade(panel_slot):
		_snd("rpg/handle_coins", -4.0)
		_fill_panel()
	_update_hud()

func _on_sell() -> void:
	if engine.sell(panel_slot):
		_snd("rpg/handle_coins", -6.0)
		panel.visible = false
	_update_hud()

func _close_panel() -> void:
	panel.visible = false

# ---------- frame ----------

func _process(delta: float) -> void:
	if not running:
		return
	delta = minf(delta, 0.05)
	engine.hold = panel.visible
	anim += delta
	shake = maxf(0.0, shake - delta * 2.5)
	if banner_t > 0.0:
		banner_t -= delta
		if banner_t <= 0.0:
			banner = ""
	for k in sound_gap.keys():
		sound_gap[k] -= delta
	var ev: Array = engine.step(delta)
	for e in ev:
		match e[0]:
			"boom":
				if e[2]:
					_snd("scifi/low_frequency_explosion", -4.0, 0.15)
					shake = maxf(shake, 0.5)
				else:
					_snd("scifi/explosion_crunch", -12.0, 0.09, randf_range(0.9, 1.2))
			"plane_down":
				_snd("reward/coin_short", -8.0, 0.1)
			"proj_down":
				_snd("reward/coin_short", -14.0, 0.12, 1.3)
			"hit":
				_snd("impact/punch_heavy", -2.0, 0.08)
				shake = maxf(shake, 0.35)
			"flak":
				_snd("impact/tin_medium", -12.0, 0.08)
			"auto":
				_snd("impact/punch_heavy", -14.0, 0.1, 1.4)
			"sam":
				_snd("scifi/laser_large", -10.0, 0.2)
			"clink":
				_snd("impact/tin_medium", -14.0, 0.12, 1.9)
			"rage":
				_sfx("notify")
				shake = maxf(shake, 0.5)
				_show_banner(tr("The boss is furious!"), 1.6)
			"new_kind":
				_meet(e[1])
			"mg":
				_snd("impact/tin_medium", -18.0, 0.07, 1.6)
			"drone_out":
				_snd("scifi/laser_small", -14.0, 0.2, 0.7)
			"repair":
				_snd("reward/coin_short", -18.0, 0.3, 0.8)
			"lost_building":
				_sfx("lose")
				_show_banner(tr("A defence was destroyed!"), 1.6)
			"wave":
				_show_banner(tr("Wave %d") % e[1], 1.8)
				if on_save.is_valid():
					on_save.call()
			"wave_clear":
				_sfx("powerup")
				var nxt := tr("Boss next") if e[1] >= engine.waves() else tr("Build!")
				_show_banner(tr("Wave %d cleared!") % e[1] + "\n" + tr("Bonus +%d") % e[2] + "\n" + nxt, 4.5)
			"boss":
				_sfx("notify")
				_show_banner("⚠ " + tr(BOSS_NAMES[RlEngine.MISSIONS[engine.mission].boss]) + " ⚠", 3.0)
				_music("techno", engine.mission)
			"won":
				_mission_won(e[1])
			"lost":
				_mission_lost()
	if panel.visible:
		# Rebuild the panel only when its prices or the pad changed (never mid-tap).
		var sig := "%d|%s|%d|%s" % [engine.coins, engine.slots[panel_slot].kind, int(engine.slots[panel_slot].lvl), engine.state]
		if sig != panel_sig:
			panel_sig = sig
			_fill_panel()
	_update_hud()
	field.queue_redraw()

## The first time a new enemy flies in, its name and what to do about it.
func _meet(kind: String) -> void:
	var p := progress()
	if kind in p.met:
		return
	p.met.append(kind)
	_save_progress(p)
	_sfx("notify")
	_show_banner("⚠ " + tr(KIND_NAMES[kind]) + "\n" + tr(KIND_TIPS[kind]), 3.6)

func _mission_won(bonus: int) -> void:
	if result_done:
		return
	result_done = true
	if on_done.is_valid():
		on_done.call()
	if info and info.has_method("celebrate"):
		info.celebrate("You win!")   # its own sound; the big show only after many failed tries (§6b.4)
	else:
		_sfx("record")
	var m: int = engine.mission
	var p := progress()
	var best_new := false
	if engine.earned > int(p.best[m]) and not engine.helped:   # a Continue never raises a record
		p.best[m] = engine.earned
		best_new = true
	p.unlocked = maxi(int(p.unlocked), mini(m + 2, RlEngine.MISSIONS.size()))
	p.stars[m] = maxi(int(p.stars[m]), engine.difficulty + 1)
	_save_progress(p)
	var cs := get_tree().get_first_node_in_group("cloud_save")  # [Dec-2026 audit] push the new progress
	if cs != null and cs.has_method("saved"):
		cs.saved()
	if info:
		info.add("Missions cleared (Reloaded)")
		info.high("Best mission (Reloaded)", m + 1)
		if not engine.helped:
			info.high("Best Reloaded score", engine.earned)
	_win_card(m, bonus, best_new)

func _win_card(m: int, bonus: int, best_new: bool) -> void:
	var msg := tr("Cleared on %s") % tr(engine.diff().name) + " " + "★".repeat(engine.difficulty + 1)
	msg += "\n" + tr("City bonus +%d") % bonus + "\n" + tr("Coins won: %d") % engine.earned
	if best_new:
		msg += "\n" + tr("New best!")
	elif engine.helped:
		msg += "\n" + tr("With a Continue: no new record.")
	var title := tr("Mission complete!")
	var buttons: Array = []
	if m + 1 < RlEngine.MISSIONS.size():
		buttons.append({"text": "▶ " + tr("Next mission"), "action": start.bind(m + 1)})
	else:
		title = tr("The war is won!")
		# msg = tr("You held the line from the farms to the neon city.") + "\n" + msg
		msg = tr("You held the line from the farms to the last city.") + "\n" + msg
	buttons.append({"text": "↻ " + tr("Replay mission"), "action": start.bind(m)})
	buttons.append({"text": "🏠 " + tr("Home"), "action": _go_home})
	_show_end(title, msg, buttons)

func _mission_lost() -> void:
	if result_done:
		return
	result_done = true
	if on_done.is_valid():
		on_done.call()
	_sfx("lose")
	if info and info.has_method("fail") and not engine.helped:   # counted at the first fall
		info.fail()
	if info and not engine.helped:
		info.add("Missions lost (Reloaded)")
	_lose_card()

func _lose_card() -> void:
	var msg := tr("The city has fallen.") + "\n" + tr("Coins won: %d") % engine.earned
	_show_end(tr("Mission failed"), msg, [
		{"text": "↻ " + tr("Retry mission"), "action": start.bind(engine.mission)},
		{"text": "🏠 " + tr("Home"), "action": _go_home},
	], not engine.helped)

## `can_help`: the ❤ Continue is offered (or how long until the next one).
func _show_end(title: String, msg: String, buttons: Array, can_help: bool = false) -> void:
	_close_end()
	panel.visible = false
	var note := ""
	if can_help and home:
		var left: int = HomeKit.helps_left(home._game_id())
		if left > 0:
			buttons.push_front({"text": tr("❤ Continue") + "  %d" % left, "action": home.try_help.bind(help_continue)})
		else:
			note = HomeKit.help_out_text(home._game_id())
	end_dialog = Result.new(title, msg, buttons, note, _on_note)   # docked bottom-right, one boxed action (§6b.6, §19f)
	add_child(end_dialog)

func _close_end() -> void:
	if end_dialog != null and is_instance_valid(end_dialog):
		end_dialog.queue_free()
	end_dialog = null

func _go_home() -> void:
	if on_home.is_valid():
		on_home.call()

func _on_note() -> void:
	if home and home.can_offer() and not HomeKit.full_access():
		home.open_offer({}, _noop)

func _noop() -> void:
	pass

## ❤ Continue: the city stands at half strength and the attack goes on. Once a mission.
func help_continue() -> bool:
	if not running or not result_done or engine.state != "lost" or engine.helped:
		return false
	engine.revive()
	result_done = false
	_close_end()
	if on_save.is_valid():
		on_save.call()
	_sfx("powerup")
	_show_banner(tr("City repaired, fires out!"), 1.6)
	return true

## The 🏙 help in RELOADED. (Not used since 2026-12-24: the one help is ❤ Continue.)
func help_repair() -> bool:
	if not running or not engine.can_play():
		return false
	engine.emergency_repair()
	_show_banner(tr("City repaired, fires out!"), 1.6)
	return true

# ---------- drawing ----------

func _draw_field() -> void:
	var s := field.size
	shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0
	field.draw_set_transform(shake_off)
	if backdrop and baked_mission == engine.mission:
		field.draw_texture_rect(backdrop, Rect2(Vector2.ZERO, baked_for), false)
	else:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.02, 0.06))
	var night: bool = NIGHT[engine.mission]
	_draw_sky_fx(s, night)
	match WEATHER[engine.mission]:
		"rain": _draw_rain(s)
		"snow": _draw_flakes(s, Color(1, 1, 1, 0.6), 70.0)
		"ash": _draw_flakes(s, Color(1.0, 0.55, 0.25, 0.55), 38.0)
	var g: float = engine.ground
	_draw_jams(g)
	_draw_fires(g)
	_draw_slots(g)
	for p in engine.planes:
		_draw_plane(p, night)
	_draw_projs(night)
	for sh in engine.shells:
		var tail: Vector2 = sh.p - sh.v.normalized() * 30.0
		field.draw_line(tail, sh.p, Color(burst, 0.6), 3.0)
		field.draw_rect(Rect2(sh.p - Vector2(3, 3), Vector2(6, 6)), Color.WHITE)
	for m in engine.sams:
		field.draw_line(m.p - m.v.normalized() * 34.0, m.p, Color(1, 1, 1, 0.35), 3.0)
		field.draw_rect(Rect2(m.p - Vector2(3, 3), Vector2(6, 6)), HomeKit.LIME)
	for d in engine.drones:
		_draw_drone(d)
	for t in engine.tracers:
		field.draw_line(t.a, t.b, Color(1, 0.9, 0.5, 0.7), 2.0)
	for f in engine.flare_fx:
		var a: float = clampf(f.t, 0.0, 1.0)
		field.draw_rect(Rect2(f.p - Vector2(4, 4), Vector2(8, 8)), Color(1, 0.95, 0.7, a))
		field.draw_rect(Rect2(f.p - Vector2(10, 10), Vector2(20, 20)), Color(1, 0.5, 0.2, a * 0.3))
	for b in engine.blasts:
		_draw_blast(b)
	var font := ThemeDB.fallback_font
	for f in engine.floats:
		var col: Color = COIN if f.good else Color("ff5a4a")
		var a2: float = clampf(f.t, 0.0, 1.0)
		field.draw_string_outline(font, f.p - Vector2(14, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.7 * a2))
		field.draw_string(font, f.p - Vector2(14, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(col, a2))
	field.draw_set_transform(Vector2.ZERO)
	_draw_bars(s, font)
	if banner != "":
		var lines := banner.split("\n")
		for i in lines.size():
			HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.3 + i * 46), lines[i], 38 if i == 0 else 26, HomeKit.GOLD)

func _draw_rain(s: Vector2) -> void:
	if s.x <= 0.0 or s.y <= 0.0:
		return   # first frame, before the layout
	var pts := PackedVector2Array()
	for d in rain:
		var y := fmod(d.y * s.y + anim * 520.0, s.y)
		var x := fmod(d.x * s.x - anim * 90.0 + s.x * 4.0, s.x)
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - 4, y + 16))
	field.draw_multiline(pts, Color(0.6, 0.8, 1.0, 0.25), 1.0)

## Snow, or glowing ash: the rain's drops, slow and square.
func _draw_flakes(s: Vector2, col: Color, fall: float) -> void:
	if s.x <= 0.0 or s.y <= 0.0:
		return
	for i in rain.size():
		var d: Vector2 = rain[i]
		var k := 0.6 + 0.4 * float(i % 5) / 4.0
		var y := fmod(d.y * s.y + anim * fall * k, s.y)
		var x := fmod(d.x * s.x + sin(anim * 0.8 + i) * 14.0 + anim * 12.0, s.x)
		field.draw_rect(Rect2(x, y, 2.0 + 2.0 * k, 2.0 + 2.0 * k), col)

## The silent strip under a jammer: automatic guns inside it don't fire.
func _draw_jams(g: float) -> void:
	for j in engine.jams:
		var x0: float = maxf(0.0, j.x - j.y)
		var x1: float = minf(field.size.x, j.x + j.y)
		field.draw_rect(Rect2(x0, 0, x1 - x0, g), Color(0.72, 0.4, 1.0, 0.10 + 0.03 * sin(anim * 9.0)))
		for k in 5:   # scan lines running down
			var y := fmod(anim * 150.0 + k * g / 5.0, g)
			field.draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.82, 0.6, 1.0, 0.28), 1.5)
		field.draw_line(Vector2(x0, 0), Vector2(x0, g), Color(0.82, 0.6, 1.0, 0.45), 1.5)
		field.draw_line(Vector2(x1, 0), Vector2(x1, g), Color(0.82, 0.6, 1.0, 0.45), 1.5)

func _draw_bars(s: Vector2, font: Font) -> void:
	# City health, top left.
	var w := minf(220.0, s.x * 0.4)
	var k := float(engine.integrity) / RlEngine.CITY_MAX
	field.draw_rect(Rect2(10, 10, w, 14), Color(0, 0, 0, 0.6))
	field.draw_rect(Rect2(10, 10, w * k, 14), Color("ff4a3a").lerp(HomeKit.LIME, k))
	field.draw_string(font, Vector2(12, 42), tr("City %d%%") % engine.integrity, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85))
	if engine.burning() > 0:
		field.draw_string(font, Vector2(12, 64), "🔥 " + tr("Fires are costing you coins!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ff8a4a"))
	if engine.boss_ref != null:
		var bp: Dictionary = engine.boss_ref
		var bw := s.x * 0.6
		var bx := (s.x - bw) / 2.0
		if s.x > s.y:   # a wide window: along the top edge, the bar lay across the boss itself
			field.draw_rect(Rect2(bx, 10, bw, 12), Color(0, 0, 0, 0.6))
			field.draw_rect(Rect2(bx, 10, bw * float(bp.hp) / float(bp.max), 12), HomeKit.PINK)
			field.draw_string_outline(font, Vector2(bx + bw + 10, 22), tr(BOSS_NAMES[bp.kind]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.7))
			field.draw_string(font, Vector2(bx + bw + 10, 22), tr(BOSS_NAMES[bp.kind]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, HomeKit.PINK)
			return
		field.draw_rect(Rect2(bx, s.y * 0.06 + 40, bw, 12), Color(0, 0, 0, 0.6))
		field.draw_rect(Rect2(bx, s.y * 0.06 + 40, bw * float(bp.hp) / float(bp.max), 12), HomeKit.PINK)
		field.draw_string(font, Vector2(bx, s.y * 0.06 + 34), tr(BOSS_NAMES[bp.kind]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, HomeKit.PINK)

func _draw_blast(b: Dictionary) -> void:
	var r: float = engine.blast_radius(b)
	if r <= 0.5:
		return
	var k: float = clampf(b.t / b.dur, 0.0, 1.0)
	var col: Color
	match b.kind:
		"player": col = burst
		"flak": col = Color(1.0, 0.85, 0.45)
		"chain": col = Color(1.0, 0.75, 0.3)
		_: col = Color(1.0, 0.45, 0.15)
	field.draw_circle(b.p, r, Color(col, 0.35 * (1.0 - k)))
	field.draw_circle(b.p, r * 0.55, Color(col.lerp(Color.WHITE, 0.5), 0.6 * (1.0 - k)))

func _draw_fires(g: float) -> void:
	for f in engine.fires:
		var n := clampi(int(f.size / 2) + 1, 1, 7)
		var sz := float(f.size)
		for i in n:
			var fx: float = f.x + (i - (n - 1) / 2.0) * 7.0
			var fl := (8.0 + sz * 2.2) * (0.75 + 0.25 * sin(anim * 13.0 + i * 1.7 + f.x))
			field.draw_rect(Rect2(fx - 4, g - fl, 8, fl), Color(1.0, 0.35, 0.1, 0.85))
			field.draw_rect(Rect2(fx - 2, g - fl * 0.6, 4, fl * 0.6), Color(1.0, 0.85, 0.3, 0.95))
		# Smoke.
		for j in 3:
			var sy: float = g - 20.0 - sz * 2.5 - fmod(anim * 30.0 + j * 18.0, 60.0)
			var sa := 0.25 * (1.0 - fmod(anim * 30.0 + j * 18.0, 60.0) / 60.0)
			field.draw_rect(Rect2(f.x - 8 + sin(anim + j) * 6.0, sy, 16, 10), Color(0.2, 0.2, 0.22, sa))

func _draw_slots(g0: float) -> void:
	var font := ThemeDB.fallback_font
	var cheap: int = engine.cheapest()
	var pulse := 0.5 + 0.5 * sin(anim * 5.0)
	for i in engine.slots.size():
		var s: Dictionary = engine.slots[i]
		var x: float = s.x
		var g: float = engine.base_y(s)   # rooftop pads stand on their roof
		if s.get("fort", false):
			_draw_fort(x, g, s.kind == "")
		else:
			field.draw_rect(Rect2(x - 26, g, 52, 6), Color(0.35, 0.35, 0.4, 0.9))
		if i == panel_slot and panel.visible:
			field.draw_rect(Rect2(x - 30, g - 60, 60, 66), Color(COIN, 0.6), false, 2.0)
		match s.kind:
			"":
				var can: bool = engine.coins >= cheap and engine.can_play()
				var col := Color(COIN, 0.4 + 0.6 * pulse) if can else Color(1, 1, 1, 0.3)
				field.draw_rect(Rect2(x - 20, g - 26, 40, 26), Color(col, 0.12))
				field.draw_rect(Rect2(x - 20, g - 26, 40, 26), col, false, 2.0)
				field.draw_string(font, Vector2(x - 20, g - 6), "+", HORIZONTAL_ALIGNMENT_CENTER, 40, 26, col)
			"cannon":
				_draw_cannon(s, g)
			"auto":
				_draw_auto(s, g)
			"flak":
				_draw_flak(s, g)
			"sam":
				_draw_sam(s, g)
			"drone":
				_draw_drone_bay(s, g, i)
			"tower":
				_draw_tower(s, g)
			"civil":
				_draw_civil(s, g)
		if s.kind in RlEngine.AUTOMATIC and engine.jammed(x):
			field.draw_string(font, Vector2(x - 20, g - 44), "⚡", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(0.85, 0.65, 1.0, 0.5 + 0.5 * pulse))
		if s.kind != "":
			for k in int(s.lvl):
				field.draw_rect(Rect2(x - 20 + k * 9, g + 10, 7, 5), COIN)
			var mx: int = engine.max_hp(s)
			if int(s.hp) < mx:
				for k in mx:
					field.draw_rect(Rect2(x - 20 + k * 9, g + 18, 7, 4), HomeKit.LIME if k < int(s.hp) else Color(1, 0.3, 0.3, 0.6))
			var up: int = engine.upgrade_cost(i)
			if up > 0 and engine.coins >= up and engine.can_play():
				field.draw_string(font, Vector2(x + 14, g - 52), "⬆", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(COIN, 0.4 + 0.6 * pulse))

## Fortified rooftop (owner 2026-12-09, his screenshots circle the roofs): a
## concrete parapet with sandbags and a flag on the roof top; an empty one
## pulses a gold "+" like the ground pads.
func _draw_fort(x: float, g: float, empty: bool) -> void:
	var stone := Color("5d5a56")
	field.draw_rect(Rect2(x - 30, g - 4, 60, 6), stone)
	field.draw_rect(Rect2(x - 30, g - 4, 60, 2), stone.lightened(0.3))
	for k in 6:   # sandbags along the edge
		field.draw_rect(Rect2(x - 30 + k * 10, g - 10, 9, 6), Color("8a7a55"))
		field.draw_rect(Rect2(x - 30 + k * 10, g - 10, 9, 2), Color("a8966a"))
	field.draw_line(Vector2(x + 27, g - 10), Vector2(x + 27, g - 34), Color("2a2a2a"), 2.0)
	var wave := sin(anim * 4.0 + x) * 3.0
	field.draw_rect(Rect2(x + 28, g - 34 + wave * 0.2, 12, 8), COIN)
	if empty:
		var a := 0.35 + 0.3 * sin(anim * 3.0)
		var cheap: bool = engine.can_play() and engine.coins >= engine.build_cost("cannon")
		var col := Color(COIN, a + 0.3) if cheap else Color(1, 1, 1, 0.3)
		field.draw_rect(Rect2(x - 18, g - 36, 36, 26), Color(col, 0.12))
		field.draw_rect(Rect2(x - 18, g - 36, 36, 26), col, false, 2.0)
		field.draw_string(ThemeDB.fallback_font, Vector2(x - 18, g - 16), "🏰", HORIZONTAL_ALIGNMENT_CENTER, 36, 18, col)

## Visual pass (owner 2026-12-09, "Reloaded should look better"): drifting
## cloud banks by day, sweeping searchlights at night, a warm glow low over
## the burning city. All rects / a few polygons: cheap.
func _draw_sky_fx(s: Vector2, night: bool) -> void:
	var g: float = engine.ground
	for i in clouds.size():
		var c: Vector3 = clouds[i]
		var cx := fmod(c.x * (s.x + 300.0) + anim * (8.0 + c.z * 14.0), s.x + 300.0) - 150.0
		var cy := c.y * g * 0.45 + 30.0
		var cw := 120.0 + c.z * 140.0
		var col := Color(0.75, 0.8, 0.95, 0.06 + c.z * 0.05) if night else Color(1, 0.92, 0.85, 0.1 + c.z * 0.08)
		field.draw_rect(Rect2(cx, cy, cw, 16 + c.z * 10), col)
		field.draw_rect(Rect2(cx + cw * 0.2, cy - 10 - c.z * 6, cw * 0.55, 12 + c.z * 6), col)
	if night:
		for k in 2:
			var base := Vector2(s.x * (0.25 + 0.5 * k), g)
			var ang := -PI / 2.0 + sin(anim * (0.35 + k * 0.17) + k * 2.0) * 0.55
			var dir := Vector2.from_angle(ang)
			var side := dir.orthogonal() * 46.0
			var far := base + dir * g * 1.1
			field.draw_colored_polygon(PackedVector2Array([base + side * 0.12, base - side * 0.12, far - side, far + side]),
				Color(0.85, 0.9, 1.0, 0.06))
	var heat: float = clampf(1.0 - float(engine.integrity) / RlEngine.CITY_MAX, 0.0, 1.0) * 0.5 + float(engine.burning()) * 0.04
	if heat > 0.02:
		for y in 6:
			field.draw_rect(Rect2(0, g - 120 + y * 20, s.x, 20), Color(1.0, 0.35, 0.1, minf(0.3, heat) * (y + 1) / 18.0))

## The cannon (owner 2026-12-04: "make the cannons look better"): a sandbagged
## emplacement, a domed turret, a banded barrel that recoils, brass at higher levels.
## (Was: a grey box with a stick barrel.)
func _draw_cannon(s: Dictionary, g: float) -> void:
	var x: float = s.x
	var lvl: int = s.lvl
	var body := Color("4a5468").lerp(Color("c9a24a"), (lvl - 1) / 4.0)
	var dark := body.darkened(0.45)
	var lit := body.lightened(0.35)
	# Sandbags.
	for k in 5:
		var bx := x - 26.0 + k * 10.5
		field.draw_rect(Rect2(bx, g - 9, 10, 9), Color("8a7a55"))
		field.draw_rect(Rect2(bx, g - 9, 10, 2), Color("a8966a"))
		field.draw_rect(Rect2(bx + 9, g - 9, 1, 9), Color("5e5238"))
	# Base plate and turret ring.
	field.draw_rect(Rect2(x - 18, g - 14, 36, 5), Color("2a2e38"))
	field.draw_rect(Rect2(x - 16, g - 24, 32, 10), dark)
	field.draw_rect(Rect2(x - 14, g - 28, 28, 6), body)
	field.draw_rect(Rect2(x - 14, g - 28, 28, 2), lit)
	var a: Vector2 = s.aim
	if a.y > -0.2:
		a = Vector2(signf(a.x) if a.x != 0.0 else 0.0, -0.2).normalized()
	var root := Vector2(x, g - 26)
	var rk0: float = clampf(float(s.reload) / engine.cannon_reload(lvl), 0.0, 1.0)
	var recoil := 6.0 * maxf(0.0, rk0 - 0.75) * 4.0    # kicks back just after a shot
	var blen := 26.0 + lvl * 2.5 - recoil
	var tip := root + a * blen
	field.draw_line(root, tip, Color("15171d"), 11.0)
	field.draw_line(root, tip, body, 7.0)
	field.draw_line(root + a.orthogonal() * 2.0, tip + a.orthogonal() * 2.0, lit, 2.0)
	for k in 2:  # barrel bands
		var bp := root + a * (blen * (0.45 + 0.3 * k))
		field.draw_line(bp - a * 2.0, bp + a * 2.0, dark, 12.0)
	field.draw_line(tip - a * 3.0, tip, Color("15171d"), 13.0)   # muzzle brake
	if recoil > 2.0:
		field.draw_rect(Rect2(tip.x - 5, tip.y - 5, 10, 10), Color(1.0, 0.75, 0.3, 0.8))  # muzzle flash
	var ready: bool = float(s.reload) <= 0.0
	var rk: float = 1.0 - float(s.reload) / engine.cannon_reload(lvl)
	field.draw_rect(Rect2(x - 14, g - 31, 28 * clampf(rk, 0.0, 1.0), 3), HomeKit.LIME if ready else Color(1, 0.6, 0.2))

## Auto cannon: a squat twin-barrel turret with a sensor eye that glows when ready.
func _draw_auto(s: Dictionary, g: float) -> void:
	var x: float = s.x
	var lvl: int = s.lvl
	var body := Color("3e5a6e").lerp(Color("6fb8d8"), (lvl - 1) / 3.0)
	field.draw_rect(Rect2(x - 20, g - 10, 40, 10), Color("2a2e38"))
	field.draw_rect(Rect2(x - 13, g - 24, 26, 14), body)
	field.draw_rect(Rect2(x - 13, g - 24, 26, 2), body.lightened(0.35))
	var a: Vector2 = s.aim
	if a.y > -0.2:
		a = Vector2(0, -1)
	for k in [-3.5, 3.5]:
		var r: Vector2 = Vector2(x, g - 22) + a.orthogonal() * float(k)
		field.draw_line(r, r + a * (20.0 + lvl * 2.0), Color("15171d"), 5.0)
		field.draw_line(r, r + a * (20.0 + lvl * 2.0), body.lightened(0.2), 2.5)
	var ready: bool = float(s.reload) <= 0.0
	field.draw_rect(Rect2(x - 4, g - 19, 8, 5), HomeKit.LIME if ready else Color(1, 0.4, 0.2, 0.7))

func _draw_flak(s: Dictionary, g: float) -> void:
	var x: float = s.x
	field.draw_rect(Rect2(x - 20, g - 10, 40, 10), Color("2a2e38"))
	field.draw_rect(Rect2(x - 12, g - 22, 24, 12), Color("6a5a3a"))
	var a: Vector2 = s.aim
	if a.y > -0.2:
		a = Vector2(0, -1)
	for k in [-5.0, 5.0]:
		var root := Vector2(x + k, g - 22)
		field.draw_line(root, root + a * 22.0, Color("c9b27a"), 3.0)

func _draw_sam(s: Dictionary, g: float) -> void:
	var x: float = s.x
	field.draw_rect(Rect2(x - 22, g - 10, 44, 10), Color("2a2e38"))
	field.draw_rect(Rect2(x - 16, g - 30, 32, 20), Color("3a5a48"))
	for k in 3:
		var ready: bool = float(s.reload) <= 0.0
		field.draw_rect(Rect2(x - 13 + k * 9, g - 38, 7, 10), HomeKit.LIME if ready else Color(0.3, 0.4, 0.35))

## Drone bay: a hangar with a landing pad (owner 2026-12-05).
func _draw_drone_bay(s: Dictionary, g: float, idx: int) -> void:
	var x: float = s.x
	var lvl: int = s.lvl
	var body := Color("3c4656").lerp(Color("7aa0c8"), (lvl - 1) / 3.0)
	field.draw_rect(Rect2(x - 22, g - 18, 44, 18), body.darkened(0.3))
	field.draw_rect(Rect2(x - 22, g - 18, 44, 3), body.lightened(0.3))
	field.draw_rect(Rect2(x - 10, g - 14, 20, 14), Color("15171d"))   # hangar door
	field.draw_rect(Rect2(x - 16, g - 22, 32, 4), Color("2a2e38"))   # pad
	field.draw_rect(Rect2(x - 3, g - 22, 6, 4), Color(1, 0.85, 0.2))
	var ready: bool = float(s.reload) <= 0.0
	if not engine._has_drone(idx):
		var rk: float = 1.0 if ready else 1.0 - float(s.reload) / engine.drone_refill(lvl)
		field.draw_rect(Rect2(x - 14, g - 26, 28 * clampf(rk, 0.0, 1.0), 3), HomeKit.LIME if ready else Color(1, 0.6, 0.2))

## Fortified tower: a tall concrete block, lit windows, sandbagged roof nest.
func _draw_tower(s: Dictionary, g: float) -> void:
	var x: float = s.x
	var lvl: int = s.lvl
	if s.get("fort", false):
		_draw_roof_nest(s, g)
		return
	var wall := Color("4a4f5c").lerp(Color("6a6250"), (lvl - 1) / 3.0)
	field.draw_rect(Rect2(x - 18, g - 86, 36, 86), wall)
	field.draw_rect(Rect2(x - 18, g - 86, 4, 86), wall.lightened(0.2))
	field.draw_rect(Rect2(x + 14, g - 86, 4, 86), wall.darkened(0.3))
	for r in 6:
		for c in 3:
			var lit := ((r * 3 + c + int(anim)) % 5) != 0
			field.draw_rect(Rect2(x - 12 + c * 9, g - 78 + r * 12, 6, 7), Color(1, 0.85, 0.45, 0.85) if lit else Color(0.1, 0.12, 0.16))
	for k in 4:  # sandbags on the roof
		field.draw_rect(Rect2(x - 20 + k * 10, g - 92, 9, 6), Color("8a7a55"))
	var a: Vector2 = s.aim
	if a.y > -0.1:
		a = Vector2(0, -1)
	var root := Vector2(x, g - 92)
	field.draw_line(root, root + a * (16.0 + lvl * 2.0), Color("15171d"), 4.0)
	if float(s.get("mg", 1.0)) > engine.tower_reload(lvl) * 0.6:
		field.draw_rect(Rect2(root + a * 18.0 - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.8, 0.3, 0.9))
	if lvl >= 3:
		field.draw_rect(Rect2(x - 8, g - 98, 16, 3), Color(1, 0.85, 0.2))   # roof drone pad

## Fortified tower on a rooftop: the machine-gun nest alone, sandbagged on the roof.
func _draw_roof_nest(s: Dictionary, g: float) -> void:
	var x: float = s.x
	var lvl: int = s.lvl
	field.draw_rect(Rect2(x - 16, g - 22, 32, 12), Color("3a3f4a").lerp(Color("6a6250"), (lvl - 1) / 3.0))
	for k in 4:
		field.draw_rect(Rect2(x - 20 + k * 10, g - 28, 9, 6), Color("8a7a55"))
	var a: Vector2 = s.aim
	if a.y > -0.1:
		a = Vector2(0, -1)
	var root := Vector2(x, g - 22)
	field.draw_line(root, root + a * (16.0 + lvl * 2.0), Color("15171d"), 4.0)
	if float(s.get("mg", 1.0)) > engine.tower_reload(lvl) * 0.6:
		field.draw_rect(Rect2(root + a * 18.0 - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.8, 0.3, 0.9))
	if lvl >= 3:
		field.draw_rect(Rect2(x - 8, g - 31, 16, 3), Color(1, 0.85, 0.2))

## Civil Defence post: a white building with a red cross; it glows while repairing.
func _draw_civil(s: Dictionary, g: float) -> void:
	var x: float = s.x
	var working: bool = engine.quiet_t >= RlEngine.CIVIL_QUIET and engine.integrity < RlEngine.CITY_MAX
	field.draw_rect(Rect2(x - 20, g - 26, 40, 26), Color("d8d8d0"))
	field.draw_rect(Rect2(x - 20, g - 30, 40, 4), Color("a83a32"))
	field.draw_rect(Rect2(x - 3, g - 22, 6, 16), Color("d23a30"))
	field.draw_rect(Rect2(x - 8, g - 17, 16, 6), Color("d23a30"))
	if working:
		var pulse := 0.5 + 0.5 * sin(anim * 4.0)
		field.draw_rect(Rect2(x - 24, g - 34, 48, 34), Color(HomeKit.LIME, 0.25 * pulse), false, 2.0)

## A defence drone: a small quad with blinking light and an ammo bar.
func _draw_drone(d: Dictionary) -> void:
	var p: Vector2 = d.p
	var spin := 6.0 + 4.0 * sin(anim * 40.0)
	field.draw_line(p + Vector2(-14, -3), p + Vector2(14, -3), Color("2a2e38"), 3.0)
	for k in [-1.0, 1.0]:
		field.draw_line(p + Vector2(k * 14.0 - spin, -6), p + Vector2(k * 14.0 + spin, -6), Color(0.8, 0.9, 1.0, 0.7), 2.0)
	field.draw_rect(Rect2(p - Vector2(7, 4), Vector2(14, 8)), Color("6a8aa8"))
	field.draw_rect(Rect2(p + Vector2(-2, 3), Vector2(4, 3)), Color(1, 0.3, 0.2) if int(anim * 4.0) % 2 == 0 else Color(0.3, 0.1, 0.1))
	var lv: int = engine.slots[int(d.slot)].lvl if engine.slots[int(d.slot)].kind == "drone" else 1
	var f: float = clampf(float(d.ammo) / engine.drone_ammo(lv), 0.0, 1.0)
	field.draw_rect(Rect2(p + Vector2(-10, 9), Vector2(20 * f, 2)), COIN)

func _draw_plane(p: Dictionary, night: bool) -> void:
	var c: Vector2 = p.p
	var d := float(p.dir)
	var w: float = p.w
	var body := Color("1a1222") if not night else Color("5a6290")
	if engine.mission >= 3 and engine.mission <= 5:
		body = Color("2a2f55")
	if float(p.flash) > 0.0:
		body = Color.WHITE
	var trim := Color(0.9, 0.3, 0.3) if not night else HomeKit.PINK
	if p.boss:
		_draw_boss(p, body)
		return
	match p.kind:
		"duster":
			field.draw_rect(Rect2(c.x - w / 2, c.y - 4, w, 8), body)
			field.draw_rect(Rect2(c.x - 8, c.y - 9, 16, 3), body)       # top wing
			field.draw_rect(Rect2(c.x - 9, c.y + 4, 18, 3), body)       # bottom wing
			field.draw_rect(Rect2(c.x - d * w / 2 - 3, c.y - 12, 6, 10), body)
			var prop := 6.0 * absf(sin(anim * 40.0))
			field.draw_line(c + Vector2(d * w / 2 + 2, -prop), c + Vector2(d * w / 2 + 2, prop), Color(1, 1, 1, 0.5), 2.0)
		"fighter", "jet":
			var lw := w if p.kind == "fighter" else w * 1.1
			field.draw_rect(Rect2(c.x - lw / 2, c.y - 3, lw, 6), body)
			field.draw_line(c + Vector2(-d * 4, 0), c + Vector2(-d * 14, 10), body, 4.0)
			field.draw_line(c + Vector2(-d * 4, 0), c + Vector2(-d * 14, -8), body, 3.0)
			field.draw_rect(Rect2(c.x - d * lw / 2 - 3, c.y - 10, 5, 8), body)
			field.draw_rect(Rect2(c.x + d * lw / 2 - (4 if d > 0 else 0), c.y - 2, 4, 3), Color(0.6, 0.9, 1.0, 0.9))
			if p.kind == "jet":
				field.draw_line(c - Vector2(d * lw / 2, 0), c - Vector2(d * (lw / 2 + 16), 0), Color(1, 0.6, 0.2, 0.8), 3.0)
		"bomber":
			field.draw_rect(Rect2(c.x - w / 2, c.y - 6, w, 12), body)
			field.draw_rect(Rect2(c.x - 14, c.y - 2, 28, 4), body)
			field.draw_line(c + Vector2(-6, 0), c + Vector2(-d * 6, -16), body, 6.0)
			field.draw_line(c + Vector2(-6, 0), c + Vector2(-d * 6, 16), body, 6.0)
			field.draw_rect(Rect2(c.x - d * w / 2 - 4, c.y - 16, 8, 12), body)
			for k in [-10.0, 10.0]:
				field.draw_rect(Rect2(c.x - d * 2 - 3, c.y + k - 2, 6, 4), Color(0.2, 0.2, 0.2))
		"heli":
			field.draw_rect(Rect2(c.x - w * 0.25, c.y - 8, w * 0.5, 16), body)
			field.draw_rect(Rect2(c.x - d * w * 0.5, c.y - 4, w * 0.3, 4), body)
			field.draw_rect(Rect2(c.x - d * w * 0.5 - 2, c.y - 10, 4, 8), body)
			var rl := w * 0.55 * absf(cos(anim * 25.0))
			field.draw_line(c + Vector2(-rl, -12), c + Vector2(rl, -12), Color(0.8, 0.8, 0.9, 0.7), 2.0)
			field.draw_rect(Rect2(c.x - w * 0.25, c.y + 9, w * 0.5, 2), body)
		"stealth":
			var pts := PackedVector2Array([c + Vector2(d * w * 0.5, 0), c + Vector2(-d * w * 0.5, -6), c + Vector2(-d * w * 0.3, 0), c + Vector2(-d * w * 0.5, 6)])
			field.draw_colored_polygon(pts, Color(body, 0.75))
			field.draw_line(pts[0], pts[1], Color(HomeKit.PURPLE, 0.8), 1.5)
			field.draw_line(pts[0], pts[3], Color(HomeKit.PURPLE, 0.8), 1.5)
		"jammer":   # a fat transport with a spinning radar dish on its back
			field.draw_rect(Rect2(c.x - w / 2, c.y - 6, w, 13), body)
			field.draw_rect(Rect2(c.x - d * w / 2 - 4, c.y - 18, 9, 16), body)
			field.draw_rect(Rect2(c.x - 3, c.y - 14, 6, 8), body.lightened(0.2))
			var dish := 26.0 * absf(cos(anim * 3.0)) + 4.0
			field.draw_rect(Rect2(c.x - dish, c.y - 20, dish * 2.0, 6), Color("b06cff"))
			for k in 3:
				var rr := fmod(anim * 40.0 + k * 14.0, 42.0)
				field.draw_rect(Rect2(c.x - rr, c.y - 17 - rr * 0.35, rr * 2.0, rr * 0.7), Color(0.72, 0.45, 1.0, 0.6 * (1.0 - rr / 42.0)), false, 1.5)
		"ironclad":   # riveted steel plates, four engines
			var steel := Color("7d8794") if float(p.flash) <= 0.0 else Color.WHITE
			field.draw_rect(Rect2(c.x - w / 2, c.y - 10, w, 20), steel.darkened(0.35))
			for k in 5:
				field.draw_rect(Rect2(c.x - w / 2 + 2 + k * (w - 4) / 5.0, c.y - 8, (w - 4) / 5.0 - 2, 16), steel)
				field.draw_rect(Rect2(c.x - w / 2 + 2 + k * (w - 4) / 5.0, c.y - 8, (w - 4) / 5.0 - 2, 3), steel.lightened(0.35))
			field.draw_line(c, c + Vector2(-d * 12, -22), steel.darkened(0.2), 9.0)
			field.draw_line(c, c + Vector2(-d * 12, 22), steel.darkened(0.2), 9.0)
			field.draw_rect(Rect2(c.x - d * w / 2 - 5, c.y - 22, 10, 16), steel.darkened(0.2))
		"ace":   # a red racer with swept wings and a white trail that shows its weave
			var red := Color("ff4a4a") if float(p.flash) <= 0.0 else Color.WHITE
			var climb := cos(float(p.wob) * 4.2) * 7.0
			field.draw_line(c - Vector2(d * w * 0.5, 0), c - Vector2(d * (w * 0.5 + 34), climb * 2.4), Color(1, 1, 1, 0.35), 2.0)
			field.draw_line(c - Vector2(d * w * 0.5, climb), c + Vector2(d * w * 0.5, climb), red, 7.0)
			field.draw_line(c, c + Vector2(-d * 17, 13), red.darkened(0.25), 4.0)
			field.draw_line(c, c + Vector2(-d * 17, -13), red.darkened(0.25), 4.0)
			field.draw_rect(Rect2(c.x + d * 6 - 3, c.y - 5, 6, 3), Color(0.8, 0.95, 1.0))
		"diver":   # gull wings, a shark-yellow nose; turns over and points where it dives
			var fly := Vector2(d, 0.0)
			if p.dive != null:
				fly = ((p.dive as Vector2) - c).normalized()
				field.draw_line(c, p.dive, Color(1, 0.25, 0.2, 0.22 + 0.18 * sin(anim * 16.0)), 2.0)
			var up := fly.orthogonal()
			var skin := Color("e8a02e") if float(p.flash) <= 0.0 else Color.WHITE
			field.draw_line(c - fly * w * 0.5, c + fly * w * 0.35, body.lightened(0.15), 8.0)
			field.draw_line(c + fly * w * 0.35, c + fly * w * 0.55, skin, 6.0)
			field.draw_line(c - up * 18.0 - fly * 6.0, c + fly * 4.0, skin.darkened(0.2), 5.0)
			field.draw_line(c + up * 18.0 - fly * 6.0, c + fly * 4.0, skin.darkened(0.2), 5.0)
		"hive":   # a slow drone nest: honeycomb cells that glow
			field.draw_rect(Rect2(c.x - w / 2, c.y - 13, w, 26), body)
			field.draw_rect(Rect2(c.x - w / 2 + 8, c.y - 19, w - 16, 38), body.darkened(0.15))
			for r in 3:
				for k in 5:
					var on := (k + r + int(anim * 5.0)) % 4 == 0
					field.draw_rect(Rect2(c.x - 34 + k * 14 + (r % 2) * 5, c.y - 14 + r * 10, 9, 7), Color("ffd23a") if on else Color("9a6a1a"))
			var fl := 20.0 * absf(cos(anim * 24.0))
			for k in [-1.0, 1.0]:
				field.draw_line(c + Vector2(k * w * 0.4 - fl, -23), c + Vector2(k * w * 0.4 + fl, -23), Color(0.85, 0.85, 0.95, 0.7), 2.0)
	# Blinking nav lights.
	if fmod(anim + float(p.id) * 0.37, 1.0) < 0.5:
		field.draw_rect(Rect2(c.x - 2, c.y - 2, 4, 4), trim)

func _draw_boss(p: Dictionary, body: Color) -> void:
	var c: Vector2 = p.p
	var w: float = p.w
	var d := float(p.dir)
	match p.kind:
		"zeppelin":
			field.draw_set_transform(c + shake_off, 0.0, Vector2(1.0, 0.3))
			field.draw_circle(Vector2.ZERO, w / 2, body.lightened(0.15) if body != Color.WHITE else body)
			field.draw_set_transform(shake_off)
			field.draw_rect(Rect2(c.x - 30, c.y + w * 0.15 - 2, 60, 14), body)
			field.draw_rect(Rect2(c.x - d * w / 2 - 10, c.y - 26, 18, 52), body)
			for k in 5:
				field.draw_rect(Rect2(c.x - w * 0.35 + k * w * 0.16, c.y - 2, 10, 4), Color(1, 0.8, 0.4, 0.8))
		"fortress":
			field.draw_rect(Rect2(c.x - w / 2, c.y - 12, w, 24), body)
			field.draw_rect(Rect2(c.x - 20, c.y - 4, 40, 8), body)
			field.draw_line(c, c + Vector2(-d * 30, -50), body, 14.0)
			field.draw_line(c, c + Vector2(-d * 30, 50), body, 14.0)
			for k in 4:
				field.draw_rect(Rect2(c.x - d * 18 - 5, c.y - 40 + k * 24, 10, 8), Color(0.25, 0.25, 0.3))
			field.draw_rect(Rect2(c.x - d * w / 2 - 8, c.y - 34, 14, 26), body)
		"battleship":
			field.draw_rect(Rect2(c.x - w / 2, c.y - 14, w, 28), body)
			field.draw_rect(Rect2(c.x - w * 0.15, c.y - 34, w * 0.3, 20), body.darkened(0.2))
			field.draw_rect(Rect2(c.x - w * 0.05, c.y - 50, w * 0.1, 16), body.darkened(0.3))
			for k in 3:
				var tx := c.x - w * 0.38 + k * w * 0.38
				field.draw_rect(Rect2(tx - 12, c.y + 14, 24, 10), body.darkened(0.25))
				field.draw_line(Vector2(tx, c.y + 22), Vector2(tx + d * 10, c.y + 40), Color("15171d"), 5.0)
			for k in 10:
				field.draw_rect(Rect2(c.x - w / 2 + 12 + k * (w - 24) / 10.0, c.y - 3, 8, 5), Color(1, 0.75, 0.3, 0.85))
			field.draw_rect(Rect2(c.x - d * w / 2 - 14, c.y - 10, 14, 20), Color(1, 0.5, 0.2, 0.5 + 0.5 * sin(anim * 18.0)))
		"carrier":
			field.draw_rect(Rect2(c.x - w / 2, c.y - 16, w, 32), body)
			field.draw_rect(Rect2(c.x - w / 2 + 10, c.y - 22, w - 20, 6), body.darkened(0.3))
			for k in 4:
				var rx := c.x - w / 2 + 20 + k * (w - 40) / 3.0
				var rl := 30.0 * absf(cos(anim * 22.0 + k))
				field.draw_line(Vector2(rx - rl, c.y - 26), Vector2(rx + rl, c.y - 26), Color(0.8, 0.8, 0.9, 0.7), 2.0)
			for k in 8:
				field.draw_rect(Rect2(c.x - w / 2 + 14 + k * (w - 28) / 8.0, c.y - 4, 8, 6), Color(HomeKit.CYAN, 0.8))
		"scorpion":   # sand-brown gunship: claws in front, a jointed tail with a glowing sting
			var sand := body if body == Color.WHITE else Color("8a5a2c")
			field.draw_rect(Rect2(c.x - w * 0.32, c.y - 16, w * 0.64, 32), sand)
			field.draw_rect(Rect2(c.x - w * 0.32, c.y - 16, w * 0.64, 6), sand.lightened(0.25))
			for k in [-1.0, 1.0]:
				var elbow := c + Vector2(d * w * 0.42, k * 26.0)
				field.draw_line(c + Vector2(d * w * 0.3, k * 8.0), elbow, sand.darkened(0.2), 9.0)
				field.draw_line(elbow, elbow + Vector2(d * 26.0, -k * 12.0), sand.lightened(0.1), 8.0)
				field.draw_line(elbow, elbow + Vector2(d * 24.0, k * 6.0), sand.lightened(0.1), 6.0)
			var at := c + Vector2(-d * w * 0.32, -4)
			for k in 5:
				var nx := at + Vector2(-d * (22.0 - k * 9.0), -15.0 - sin(anim * 2.0 + k) * 2.0)
				field.draw_line(at, nx, sand.darkened(0.1 * (k % 2)), 14.0 - k * 1.6)
				at = nx
			field.draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.35, 0.15, 0.7 + 0.3 * sin(anim * 9.0)))
			for k in 5:
				field.draw_rect(Rect2(c.x - w * 0.26 + k * w * 0.11, c.y - 2, 9, 5), HomeKit.GOLD)
		"iceclad":   # a flying icebreaker: steel under slabs of ice
			var ice := body if body == Color.WHITE else Color("a9d8ee")
			field.draw_rect(Rect2(c.x - w / 2, c.y - 14, w, 34), Color("35506a") if body != Color.WHITE else body)
			for k in 8:
				var ih := 12.0 + float((k * 7) % 5) * 5.0
				field.draw_rect(Rect2(c.x - w / 2 + k * w / 8.0, c.y - 14 - ih, w / 8.0 - 3, ih + 8), ice.darkened(0.08 * (k % 3)))
				field.draw_rect(Rect2(c.x - w / 2 + k * w / 8.0, c.y - 14 - ih, w / 8.0 - 3, 3), Color.WHITE)
				field.draw_line(Vector2(c.x - w / 2 + (k + 0.4) * w / 8.0, c.y + 20), Vector2(c.x - w / 2 + (k + 0.4) * w / 8.0, c.y + 30 + (k % 3) * 6), ice, 4.0)
			field.draw_line(c + Vector2(d * w / 2, -14), c + Vector2(d * (w / 2 + 34), 18), ice, 9.0)
			field.draw_line(c + Vector2(d * w / 2, 18), c + Vector2(d * (w / 2 + 34), 18), ice.darkened(0.2), 7.0)
			for k in 6:
				field.draw_rect(Rect2(c.x - w * 0.36 + k * w * 0.13, c.y + 4, 10, 5), HomeKit.CYAN)
		"firehawk":   # a burning bird that beats its wings
			var fire := body if body == Color.WHITE else Color("ff6a1e")
			var flap := sin(anim * 5.0) * 26.0
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(d * w * 0.5, 0), c + Vector2(d * w * 0.1, -16), c + Vector2(-d * w * 0.4, -8), c + Vector2(-d * w * 0.4, 10), c + Vector2(d * w * 0.1, 16)]), fire)
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(d * w * 0.16, -8), c + Vector2(-d * w * 0.16, -8), c + Vector2(-d * w * 0.3, -44 - flap)]), fire.darkened(0.2))
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(d * w * 0.1, 8), c + Vector2(-d * w * 0.16, 8), c + Vector2(-d * w * 0.26, 34 + flap * 0.6)]), fire.darkened(0.35))
			for k in 6:
				var fl := 20.0 + 26.0 * absf(sin(anim * 11.0 + k * 1.9))
				field.draw_line(c + Vector2(-d * w * 0.38, -10 + k * 4.0), c + Vector2(-d * (w * 0.38 + fl), -14 + k * 5.5), Color(1.0, 0.8, 0.25, 0.8), 4.0)
			field.draw_rect(Rect2(c.x + d * w * 0.34 - 4, c.y - 7, 8, 5), Color.WHITE)
		"hivequeen":   # a honeycomb fortress with a crown of rotors
			field.draw_rect(Rect2(c.x - w / 2, c.y - 22, w, 44), body)
			field.draw_rect(Rect2(c.x - w * 0.34, c.y - 40, w * 0.68, 80), body.darkened(0.12))
			for r in 6:
				for k in 14:
					var on := (k * 3 + r * 5 + int(anim * 6.0)) % 7 == 0
					field.draw_rect(Rect2(c.x - w * 0.32 + k * w * 0.045 + (r % 2) * 6, c.y - 35 + r * 12, 10, 8), Color("ffe05a") if on else Color("a8701a"))
			for k in 4:
				var qx := c.x - w * 0.45 + k * w * 0.3
				var ql := 30.0 * absf(cos(anim * 22.0 + k))
				field.draw_line(Vector2(qx - ql, c.y - 46), Vector2(qx + ql, c.y - 46), Color(0.9, 0.9, 1.0, 0.7), 2.0)
			field.draw_rect(Rect2(c.x + d * w * 0.4 - 8, c.y - 8, 16, 12), HomeKit.PINK)
		"stormcrown":   # a crowned storm disc; lightning runs along it while it jams
			var hull := body if body == Color.WHITE else Color("3b3f7a")
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(-w / 2, 0), c + Vector2(-w * 0.32, -18), c + Vector2(w * 0.32, -18), c + Vector2(w / 2, 0), c + Vector2(w * 0.3, 20), c + Vector2(-w * 0.3, 20)]), hull)
			for k in 5:
				var hx := c.x + (k - 2) * w * 0.13
				var hy := 30.0 + (14.0 if k % 2 == 0 else 0.0)
				field.draw_line(Vector2(hx, c.y - 16), Vector2(hx, c.y - 16 - hy), HomeKit.GOLD, 7.0)
				field.draw_rect(Rect2(hx - 5, c.y - 22 - hy, 10, 10), Color("b06cff"))
			var jam_on := fmod(float(p.wob), 8.0) < 4.0
			for k in 7:
				field.draw_rect(Rect2(c.x - w * 0.36 + k * w * 0.115, c.y - 3, 12, 5), Color("c79bff") if jam_on else HomeKit.CYAN)
			if jam_on:
				var last := Vector2(c.x - w * 0.45, c.y + 26)
				for k in 9:
					var nx := Vector2(c.x - w * 0.45 + (k + 1) * w * 0.1, c.y + 26 + (12.0 if (k + int(anim * 14.0)) % 2 == 0 else -4.0))
					field.draw_line(last, nx, Color(0.85, 0.7, 1.0, 0.9), 2.5)
					last = nx
		"leviathan":   # the last boss: an armoured whale of a warship with rows of eyes
			var deep := body if body == Color.WHITE else Color("23424a")
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(d * w / 2, 4), c + Vector2(d * w * 0.38, -34), c + Vector2(-d * w * 0.1, -44), c + Vector2(-d * w * 0.42, -14),
				c + Vector2(-d * w * 0.42, 14), c + Vector2(0, 38), c + Vector2(d * w * 0.4, 30)]), deep)
			field.draw_colored_polygon(PackedVector2Array([c + Vector2(-d * w * 0.4, 0), c + Vector2(-d * w * 0.56, -38 + sin(anim * 3.0) * 8.0), c + Vector2(-d * w * 0.5, 0), c + Vector2(-d * w * 0.56, 34 + sin(anim * 3.0) * 8.0)]), deep.darkened(0.2))
			for k in 6:   # armour plates along the back
				var px := c.x + d * (w * 0.3 - k * w * 0.11)
				field.draw_rect(Rect2(px - 15, c.y - 40 + absf(k - 1.5) * 4.0, 30, 9), Color("6f8f96") if body != Color.WHITE else body)
			for k in 4:
				field.draw_rect(Rect2(c.x + d * (w * 0.36 - k * 20.0) - 6, c.y - 10, 12, 8), Color(1.0, 0.25, 0.2, 0.75 + 0.25 * sin(anim * 7.0 + k)))
			for k in 9:
				field.draw_rect(Rect2(c.x - w * 0.34 + k * w * 0.075, c.y + 12, 11, 4), Color("58ffd0"))
			field.draw_line(c + Vector2(d * w * 0.12, 30), c + Vector2(-d * w * 0.06, 58), deep.lightened(0.1), 12.0)
		_:
			var pts := PackedVector2Array([c + Vector2(d * w / 2, 6), c + Vector2(d * w * 0.3, -22), c + Vector2(-d * w / 2, -26),
				c + Vector2(-d * w / 2, 26), c + Vector2(d * w * 0.3, 24)])
			field.draw_colored_polygon(pts, body)
			var edge := pts.duplicate()
			edge.append(pts[0])
			field.draw_polyline(edge, HomeKit.CYAN, 2.0)
			for k in 6:
				field.draw_rect(Rect2(c.x - w * 0.35 + k * w * 0.12, c.y - 3, 14, 5), HomeKit.PINK if k % 2 == 0 else HomeKit.GOLD)
			field.draw_rect(Rect2(c.x - d * w / 2 - 12, c.y - 14, 12, 28), Color(1, 0.4, 0.9, 0.5 + 0.5 * sin(anim * 20.0)))

func _draw_projs(night: bool) -> void:
	var bomb := Color("201820") if not night else Color("c8c8d8")
	for p in engine.projs:
		var c: Vector2 = p.p
		match p.kind:
			"bomb", "bomblet", "cluster":
				var sz := 1.4 if p.kind == "cluster" else (0.7 if p.kind == "bomblet" else 1.0)
				field.draw_rect(Rect2(c.x - 3 * sz, c.y - 5 * sz, 6 * sz, 10 * sz), bomb)
				field.draw_rect(Rect2(c.x - 3 * sz, c.y + 3 * sz, 6 * sz, 3 * sz), Color("ff4a3a"))
			"drone":
				var dc := Color("ff3a5a")
				field.draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), bomb, 2.0)
				field.draw_line(c + Vector2(-7, 7), c + Vector2(7, -7), bomb, 2.0)
				field.draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), dc)
			_:
				var dir: Vector2 = p.v.normalized()
				var col := Color("ff4fd8") if p.kind == "homing" else Color("ff8a3a")
				field.draw_line(c - dir * 46.0, c - dir * 12.0, Color(0.8, 0.8, 0.85, 0.25), 3.0)
				field.draw_line(c - dir * 12.0, c, bomb, 4.0)
				field.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), col)

# ---------- sound ----------

func _snd(id: String, db: float = 0.0, gap: float = 0.0, pitch: float = 1.0) -> void:
	if gap > 0.0:
		if float(sound_gap.get(id, 0.0)) > 0.0:
			return
		sound_gap[id] = gap
	SoundLib.play(self, id, db, "game", pitch)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _music(style: String, index: int) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, index, 1.5)
