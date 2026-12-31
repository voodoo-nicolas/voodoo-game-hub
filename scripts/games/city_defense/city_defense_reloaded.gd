extends Control

## City Defense RELOADED screen (owner 2026-12-03): HUD, build pads, shop
## panel for city_defense_reloaded_engine.gd. Lives on top of
## the classic screen while a mission runs; the game wires pause / home.
## All drawing is in city_defense_view.gd (was: rectangles and lines here, a skyline painted in
## city_defense_backdrop.gd, now in archive/city_defense; both in git before 2026-12-30).

const RlEngine = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const View = preload("res://scripts/games/city_defense/city_defense_view.gd")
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
var end_dialog: Control
var view: View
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
	view = View.new(self)   # under the bars and as large as the screen; its zero point is the battlefield's
	add_child(view)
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
	field.mouse_filter = Control.MOUSE_FILTER_STOP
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
	view.clear()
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
	view.redraw()

func _bake() -> void:
	if field.size.x <= 0.0:
		return
	baked_for = field.size
	baked_mission = engine.mission
	_fit_view()
	view.set_town(engine.mission, field.size, engine.ground)
	engine.place_roofs(view.roofs)

## The view lies exactly on the battlefield, and knows how much screen there is around it.
func _fit_view() -> Rect2:
	var at := field.global_position - global_position
	var room := Rect2(-at, size)
	view.position = at
	view.size = field.size
	view.bleed = room
	return room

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
			t = tr("Wave %d / %d") % [mini(engine.wave, engine.waves()), engine.waves()]   # the last wave stays on show once the boss is down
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
	var before: Array = engine.planes.duplicate()
	var ev: Array = engine.step(delta)
	for e in ev:
		view.event(e, before)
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
	if view.position != field.global_position - global_position or view.bleed.size != size:
		_bake()   # the bars found their place after the town was laid out
	view.shake = Vector2.ZERO if view.calm else Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0
	view.step(delta)
	view.redraw()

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
