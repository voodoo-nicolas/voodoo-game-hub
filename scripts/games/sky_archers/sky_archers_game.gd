extends Control

## Archery Clash 2D (id sky_archers): real-time stickman archery on floating islands (not turn based). Drag back
## like a slingshot, let go to fire; archers on the other islands reload and shoot at you
## meanwhile. Headshots, coins, unlockable arrows (fire / ice / blast), shield, triple, helmet.
## All art is drawn in code. Landing menu style: S7 Cinema (docs/MENU_STYLES.md), chosen
## because the last Arcade game used S6 and the dark-blue night look suits it.
## Menus since 2026-12-13: the carousel standard (sky_archers_carousel.gd, menu-redesign skill, STOCK tier).
## Look pass 2026-12-13 (owner: "visual quality overhaul"): sky shader (gradient, drifting clouds, stars,
## moon in Skull mode), far islands in two parallax layers, floating islands as their own cached nodes
## behind the play layer, neon archers with halos, breathing / recoil / tip-over death, arrow trails and
## embers, impact sparks, coins flying to the counter, screen shake, a framed HUD with a lagging health
## bar, styled arrow / shop buttons with press feedback, animated wave banner. Gameplay untouched.
## Owner round 2026-12-22 (Dec-2026 audit + his list: armour, levels, lasting gear, spacing, pace, islands):
## campaign with a level map and stars + Survival, Armory (sky_archers_progress.gd), armour that cracks and
## falls off, painted islands per region (tools/sky_archers_art.py), a stop between waves to read and buy,
## box-free HUD (sky_archers_pic.gd). Archer drawing moved to sky_archers_figure.gd.
## Save / resume 2026-12-13: the run's numbers survive leaving (engine.to_dict); see _save_game.

const SkyEngine = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const HomeKit = preload("res://scripts/games/sky_archers/home_kit.gd")
const MenuStyles = preload("res://scripts/games/sky_archers/menu_styles.gd")
const Carousel = preload("res://scripts/games/sky_archers/sky_archers_carousel.gd")
const Fx = preload("res://scripts/games/sky_archers/fx_lib.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/sky_archers/sky_archers_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://sky_archers_run.json"

const LEVELS := ["Easy", "Normal", "Hard"]
const Figure = preload("res://scripts/games/sky_archers/sky_archers_figure.gd")
const Pic = preload("res://scripts/games/sky_archers/sky_archers_pic.gd")
const Progress = preload("res://scripts/games/sky_archers/sky_archers_progress.gd")
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
const PREFS_PATH := "user://sky_archers_prefs.json"   # button opacity (this device only)
const ITEMS := ["shield", "triple", "repair"]
const ITEM_NAME := {"shield": "Shield", "triple": "Triple", "repair": "Repair"}
const REGIONS := ["meadow", "sunset", "frost", "ember"]
const REGION_NAME := ["Meadow Isles", "Sunset Cliffs", "Frost Peaks", "Ember Keep"]
## sky per region: top, bottom, glow, clouds (Classic look; Skull mode keeps its own night)
const SKIES := [
	[Color("071233"), Color("1a4a96"), Color(1.0, 0.55, 0.25, 0.22), Color(0.45, 0.6, 0.9)],
	[Color("1c1244"), Color("b8505a"), Color(1.0, 0.65, 0.3, 0.55), Color(1.0, 0.62, 0.5)],
	[Color("08203c"), Color("3f86ae"), Color(0.6, 0.95, 1.0, 0.3), Color(0.8, 0.95, 1.0)],
	[Color("100610"), Color("5c1a18"), Color(1.0, 0.35, 0.1, 0.5), Color(0.5, 0.25, 0.25)]]
## enemy archers: colour, armour looks (Skull mode: bone with the same armour)
const FOES := {
	"s": {"col": Color("22ee77"), "tiers": {}},
	"g": {"col": Color("ff4438"), "tiers": {"helmet": 2}},
	"h": {"col": Color("b070ff"), "tiers": {"helmet": 3, "chest": 2}},
	"c": {"col": Color("ff4438"), "tiers": {"helmet": 5, "chest": 5}}}
const KIND_PIC := ["arrow", "fire", "ice", "blast"]
const KIND_NAME := ["Arrow", "Fire", "Ice", "Blast"]
const KIND_COL := [Color("f2d08a"), Color("ff7a2a"), Color("9fe8ff"), Color("ff4a6a")]
const ORANGE := Color("ff8a1e")
const GREEN := Color("22ee77")
const GOLD := Color("ffd23a")
## Recorded sounds from the shared library (shots, hits, blasts, shield); UI taps stay synth.
const SoundLib = preload("res://scripts/games/sky_archers/sound_lib.gd")
## Skull mode (2026-12-02): skeleton archers with skull heads on gravestone islands, a blood-purple
## night with a moon and bats. Loaded, never preloaded (older apps lack voodoo.gd).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on := false
const BONE := Color(0.9, 0.87, 0.76)
const BAR_H := 96.0   # bottom arrow bar height, screen px
const TOP_H := 96.0   # HUD height, screen px
const MAX_PARTS := 220

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var level := 1            # difficulty: 0 Easy, 1 Normal, 2 Hard
var stage := 0            # campaign level being played, 0 = Survival
var progress = Progress.new()
var cloud: Node = null
var run_open := false     # this run's coins are not in the purse yet
var debris: Array = []    # armour that came off: {piece, tier, p, v, a, va, t} (world units)
var item_buttons := {}    # the same three supplies, big, in the stop between waves
var next_btn: Button
var toast_text := ""
var toast_t := 0.0
var btn_opacity := 100    # STANDARDS §19a.4
var result_card: ColorRect
var region_now := -1
var isl_big: Texture2D
var isl_small: Texture2D
var kind := 0
var dragging := false
var drag_from := Vector2.ZERO   # screen
var drag_to := Vector2.ZERO
var result_sent := false  # the run's win/loss went to GameInfo (a won run that goes on is not also a loss)
## Continue (the kit's help): once a run. A helped Survival run keeps the record it had before the Continue
## (no help may raise a ranked score: free players and subscribers alike), and its kills are counted once.
var helped := false
var counted_kills := 0
var counted_heads := 0
var wave_banner_t := 0.0  # "WAVE n CLEARED" banner
var kind_buttons: Array = []
var shop_buttons := {}
var shop_box: VBoxContainer
var bar_box: HBoxContainer
var pause_btn: Button
var anim_t := 0.0
var hint_t := 0.0
var shown_hit := 0.0   # red flash when hurt
# ---- look (visual only) ----
var sky: ColorRect
var sky_mat: ShaderMaterial
var far_layers: Array = []     # [Control far, Control mid]
var island_nodes: Array = []   # [player, slot 0..4]
var island_alpha: Array = []
var parts: Array = []          # {p, v, life, max, col, sz, g}: sparks / embers / chips (screen px)
var coin_fly: Array = []       # {p, t, from}: coins flying to the counter
var shake := 0.0
var shown_hp := SkyEngine.MAX_HP   # lags behind engine.hp (the white "damage" part of the bar)
var coin_bump := 0.0
var last_coins := 0
var unlocked_seen := 1
var unlock_t := 0.0
var unlock_kind := 0
var reduced := false
var _save_t := 0.0
var intro_wave := 0       # the wave whose "WAVE n / 10" banner was shown
var wave_intro_t := 0.0   # that banner's time left
var pip_bump := 0.0       # the objective pip that just filled pops
var _hud_sb: StyleBoxFlat
var _bar_sb: StyleBoxFlat

func _ready() -> void:
	preload("res://scripts/games/sky_archers/sky_archers_i18n.gd").install(self)
	Orientation.lock_landscape()
	engine = SkyEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	engine.rng.randomize()
	reduced = Fx.reduced()
	var pf = SaveUtil.read(PREFS_PATH)
	if pf is Dictionary:
		btn_opacity = clampi(int(pf.get("opacity", 100)), 0, 100)
	progress.sub_check = HomeKit.full_access   # subscribers pay 25% less for gear, in coins
	level = int(progress.data.diff)
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("sky_archers", Progress.PATH, Progress.score, _on_cloud_progress, Progress.merge)
		add_child(cloud)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	resized.connect(_layout)
	_build_backdrop()

	pause_btn = Button.new()
	pause_btn.name = "Pause"
	pause_btn.custom_minimum_size = Vector2(76, 76)
	pause_btn.position = Vector2(12, 14)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.pressed.connect(_on_pause)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:   # no box (§19f); the two bars are drawn (§20.14)
		pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	pause_btn.draw.connect(_draw_pause_icon)
	add_child(pause_btn)

	# Arrow row along the bottom, supplies down the left side: pictures with a name, no boxes (§19f).
	bar_box = HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 22)
	bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_box)
	for i in SkyEngine.KINDS.size():
		var b := Pic.new(KIND_PIC[i], tr(KIND_NAME[i]), KIND_COL[i])
		b.custom_minimum_size = Vector2(120, 88)
		b.pressed.connect(_pick_kind.bind(i))
		bar_box.add_child(b)
		kind_buttons.append(b)
	shop_box = VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 0)
	shop_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shop_box)
	for item in ITEMS:
		var b := Pic.new(item, tr(ITEM_NAME[item]), GOLD)
		b.custom_minimum_size = Vector2(104, 88)
		b.pressed.connect(_buy.bind(item, b))
		shop_box.add_child(b)
		shop_buttons[item] = b
		var big := Pic.new(item, tr(ITEM_NAME[item]), GOLD)
		big.name = "Big" + item.capitalize()
		big.pressed.connect(_buy.bind(item, big))
		add_child(big)
		item_buttons[item] = big
	next_btn = Button.new()
	next_btn.name = "NextWave"
	next_btn.text = tr("NEXT WAVE")
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.add_theme_font_size_override("font_size", 34)
	next_btn.pressed.connect(_next_wave)
	_style_go(next_btn)
	add_child(next_btn)
	_show_supply(false)
	_music()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	# Until 2026-12-22 the modes were Easy / Normal / Hard (Survival only); the difficulty now sits on the level map.
	var modes: Array = [
		{"text": "🗺 Levels", "row": "cpu", "key": "levels", "color": HomeKit.LIME, "action": _start_stage},
		{"text": "♾ Survival", "row": "cpu", "key": "survival", "color": HomeKit.CYAN, "action": _start_survival}]
	home = HomeKit.new({
		# Carousel standard since 2026-12-13 (sky_archers_carousel.gd; owner: "sleek, lean, easy to understand").
		# Was the owner's key art with a compact kit menu beside it (2026-12-02):
		# "art": "res://games/sky_archers/landing_bg.jpg", "art_title": [0.1, 0.23], "compact": true, "title": " ",
		# (Before that: "landing": "cinema", "landing_style": MenuStyles -- S7 Cinema.)
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"menu_color": ORANGE,
		"help": HELP,
		"info": info,
		"accent": ORANGE,
		"solo_heading": "Levels",
		"subtitle": "Shoot the enemy archers off their islands. They shoot back in real time.",
		"options": _add_controls_options,
		# "logo": _draw_home_logo,  (off: the art carries the title)
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# (was, until 2026-12-23: "helps": [{"text": "❤ Heal", "how": "Restores half of your health.", "action": _help_heal}])
		# The one help is a Continue after a defeat (money model, owner 2026-12-23): on the defeat card, not in the pause menu.
		"helps": [{"text": "❤ Continue", "how": "When you fall, get back up with half your health and go on. Once a run. A level won this way gives one star, and a Survival record keeps the kills from before the Continue.", "action": _help_continue, "pause": false}],
		"daily_helps": true,
		"board": "Best kills",
		"board_note": "Most archers defeated in one Survival run, at any difficulty.",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)
	_set_region(0)
	_apply_opacity()
	_layout()
	_refresh_buttons()

## Behind the play layer (show_behind_parent): the sky shader, two far layers, the islands.
func _build_backdrop() -> void:
	sky = ColorRect.new()
	sky.show_behind_parent = true
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	sky.material = sky_mat
	add_child(sky)
	for i in 2:
		var l := FarLayer.new(self, i)
		l.show_behind_parent = true
		add_child(l)
		far_layers.append(l)
	for i in SkyEngine.SLOTS.size() + 1:
		var n := IslandNode.new(self, 140.0 if i == 0 else 110.0, i * 7 + 3)
		n.show_behind_parent = true
		add_child(n)
		island_nodes.append(n)
		island_alpha.append(1.0 if i == 0 else 0.0)
	_apply_sky()

func _apply_sky() -> void:
	if sky_mat == null:
		return
	if voodoo_on:
		sky_mat.set_shader_parameter("top_col", Color("12051a"))
		sky_mat.set_shader_parameter("bot_col", Color("4a0e26"))
		sky_mat.set_shader_parameter("glow_col", Color(0.9, 0.2, 0.35, 0.35))
		sky_mat.set_shader_parameter("cloud_col", Color(0.35, 0.12, 0.3, 1.0))
		sky_mat.set_shader_parameter("moon", 1.0)
	else:
		var c: Array = SKIES[maxi(0, region_now)]
		sky_mat.set_shader_parameter("top_col", c[0])
		sky_mat.set_shader_parameter("bot_col", c[1])
		sky_mat.set_shader_parameter("glow_col", c[2])
		sky_mat.set_shader_parameter("cloud_col", c[3])
		sky_mat.set_shader_parameter("moon", 0.0)
	sky_mat.set_shader_parameter("motion", 0.0 if reduced else 1.0)
	var nm: String = "skull" if voodoo_on else REGIONS[maxi(0, region_now)]
	isl_big = Figure.isle(nm, true)
	isl_small = Figure.isle(nm, false)
	for l in far_layers:
		l.queue_redraw()
	for n in island_nodes:
		n.queue_redraw()

## The look of the place: one region per five levels (Survival travels through them).
func _set_region(i: int) -> void:
	i = clampi(i, 0, REGIONS.size() - 1)
	if i != region_now:
		region_now = i
		_apply_sky()

func _layout() -> void:
	if bar_box == null:
		return
	bar_box.position = Vector2(0, size.y - BAR_H)
	bar_box.size = Vector2(size.x, 88)
	shop_box.position = Vector2(8, TOP_H + 4)
	sky.position = Vector2.ZERO
	sky.size = size
	sky_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	for l in far_layers:
		l.size = size + Vector2(120, 0)
		l.queue_redraw()
	_place_islands()
	# the stop between waves: three big supplies in a row, NEXT WAVE under them
	var u := clampf(minf(size.y / 720.0, size.x / 900.0), 0.55, 1.2)
	var iw := 170.0 * u
	var ih := 178.0 * u
	var y := size.y * 0.5 - ih * 0.45
	for i in ITEMS.size():
		var b: Control = item_buttons[ITEMS[i]]
		b.size = Vector2(iw, ih)
		b.position = Vector2(size.x * 0.5 + (i - 1) * (iw + 26.0 * u) - iw * 0.5, y)
	next_btn.add_theme_font_size_override("font_size", int(34 * u))
	next_btn.size = Vector2(340, 84) * u
	next_btn.position = Vector2((size.x - next_btn.size.x) * 0.5, y + ih + 22.0 * u)

func _place_islands() -> void:
	var s := _s()
	for i in island_nodes.size():
		var n: Control = island_nodes[i]
		var p: Vector2 = SkyEngine.PLAYER_FEET if i == 0 else engine.slot_pos(i - 1)
		n.position = _w2s(p) + _shake_off()
		n.scale = Vector2(s, s)

# ---------- flow ----------

## Kit modes: "levels" plays `stage` (the map sets it; PLAY = the furthest open level), "survival" the waves.
func _start_stage() -> void:
	_cash_in()
	if stage < 1:
		stage = progress.furthest()
	_restart()

func _start_survival() -> void:
	_cash_in()
	stage = 0
	_restart()

func play_stage(n: int) -> void:
	stage = clampi(n, 1, SkyEngine.LEVELS.size())
	_start_mode("levels")

func _start_mode(key: String) -> void:
	for m in home._solo:
		if str(m.get("key", "")) == key:
			home.start_mode(m)
			return

func _restart() -> void:
	_cash_in()
	_fresh_run()
	level = int(progress.data.diff)
	progress.equip(engine)
	if stage > 0:
		engine.reset_level(stage, level)
		if info and info.has_method("level_start"):
			info.level_start(stage)
	else:
		engine.reset(level)
		if info and info.has_method("level_start"):
			info.level_start("survival")
	engine.break_t = 2.6   # time to read the wave card before the first archer comes
	_begin()

## A run's leftover coins go into the purse, once: at the end of the run, or when another one starts.
## Returns how many.
func _cash_in() -> int:
	var n := 0
	if run_open:
		n = engine.coins
		engine.coins = 0
	else:
		var d = SaveUtil.read(SAVE_PATH)
		if d is Dictionary and d.get("engine") is Dictionary:
			n = maxi(0, int(d.engine.get("coins", 0)))
	run_open = false
	SaveUtil.delete(SAVE_PATH)
	if n > 0:
		progress.earn(n)
		_save_progress()
	return n

func _save_progress() -> void:
	progress.save()
	if cloud:
		cloud.saved()

func _on_cloud_progress() -> void:
	progress.reload()
	if not started:
		level = int(progress.data.diff)
	if home and home.visible and home.get("_style") != null:
		home._style.on_screen(str(home.current_screen()))

func set_difficulty(i: int) -> void:
	level = clampi(i, 0, 2)
	progress.data.diff = level
	_save_progress()

func buy_gear(id: String) -> bool:
	if not progress.buy(id):
		return false
	_save_progress()
	SoundLib.play(self, "rpg/metal_latch")
	SoundLib.play(self, "reward/coin_short", -4.0)
	return true

## A new run (not a resumed one): no Continue used yet, nothing counted.
func _fresh_run() -> void:
	helped = false
	counted_kills = 0
	counted_heads = 0

func _begin() -> void:
	started = true
	run_open = true
	kind = 0
	dragging = false
	hint_t = 0.0
	wave_banner_t = 0.0
	result_sent = false
	_close_result()
	parts.clear()
	coin_fly.clear()
	debris.clear()
	toast_t = 0.0
	shown_hp = engine.hp
	last_coins = engine.coins
	unlocked_seen = _unlocked_count()
	unlock_t = 0.0
	intro_wave = 0
	wave_intro_t = 0.0
	_set_region(engine.region())
	_place_islands()
	_show_supply(engine.supply)
	_refresh_buttons()

func _unlocked_count() -> int:
	var n := 0
	for i in SkyEngine.KINDS.size():
		if engine.is_unlocked(i):
			n = i + 1
	return n

## tools/contact_sheet.gd: a Normal run a few seconds in (archers up, arrows flying) for the pause shot.
func review_play() -> void:
	play_stage(3)
	engine.kills = 6
	engine.coins = 420
	engine.shield = 2
	for i in 150:
		if i % 25 == 0:
			engine.fire_player(Vector2(-120, 60 + i * 0.2), 0)
		engine.step(1.0 / 30.0)
		engine.events.clear()
	hint_t = 40.0
	wave_intro_t = 0.0
	intro_wave = engine.wave()

## tools/box_steps.json: the stop between waves, then a lost and a won level.
func review_supply() -> void:
	engine.enemies.clear()
	engine.arrows.clear()
	engine.queue.clear()
	engine.wave_kills = engine.wave_total
	engine.break_t = 0.01

## `hub.py boxes sky_archers` opens each screen through these.
func review_map() -> void:
	home.go_screen("map")

func review_armory() -> void:
	home.go_screen("armory")

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_fight() -> void:
	play_stage(7)

func review_win() -> void:
	engine.won = true
	_won()

func review_lose() -> void:
	play_stage(2)
	engine.hp = 0.0
	engine.over = true
	_game_over()

## Review: the defeat card with no help left (the wait and the subscriber line).
func review_lose_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_show_result(tr("You fell at level %d") % stage, engine.kills, 0, 0, -1)
	await get_tree().create_timer(0.9).timeout
	_on_continue()

func _help_heal() -> bool:
	return started and engine.heal(0.5)

## The kit's help: stand up from a defeat and carry on, once a run. The defeat was already counted (result,
## record, coins): from here the run adds only what comes after it, and never to the Survival record.
func _help_continue() -> bool:
	if started or helped or not engine.revive(0.5):
		return false
	helped = true
	started = true
	run_open = true
	dragging = false
	_close_result()
	shown_hp = engine.hp
	last_coins = engine.coins
	_show_supply(engine.supply)
	_refresh_buttons()
	_say(tr("Back on your feet!"), 2.5)
	_save_game()
	return true

func _on_continue() -> void:
	if HomeKit.helps_left(home._game_id()) > 0:
		home.try_help(_help_continue)
		return
	# None left: the wait, and for a free player the subscriber line (a tap opens the hub offer), as plain
	# text inside the card. The kit's toast would lie over PLAY AGAIN.
	if result_card == null or not is_instance_valid(result_card) or result_card.find_child("HelpOut", true, false) != null:
		return
	var main: Button = result_card.find_child("Main", true, false)
	var box: VBoxContainer = main.get_parent()
	_res_label(box, HomeKit.help_out_text(home._game_id()), 20, Color("ffd9a0"))
	var l: Label = box.get_child(box.get_child_count() - 1)
	l.name = "HelpOut"
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.gui_input.connect(home._help_offer_input)
	box.move_child(l, main.get_index())
	_fit_result.call_deferred(box.get_parent())

## The card grew: keep its bottom right corner on screen.
func _fit_result(panel: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.size = panel.get_combined_minimum_size()
	var to := size - panel.size - Vector2(18, 14)
	to.y = maxf(8.0, to.y)
	var tw := panel.create_tween()
	tw.tween_property(panel, "position", to, 0.2)

func _count_run() -> void:
	if info:
		if stage == 0 and not helped:
			info.high("Best kills", engine.kills)
		info.add("Archers defeated", engine.kills - counted_kills)
		info.add("Headshots", engine.headshots - counted_heads)
	counted_kills = engine.kills
	counted_heads = engine.headshots

func _game_over() -> void:
	started = false
	dragging = false
	_show_supply(false)
	var kills: int = engine.kills
	if info:
		if not result_sent:
			info.result("loss")
		_count_run()
	result_sent = true   # a run that goes on after a Continue is not counted a second time
	var pay := _cash_in()
	var head := tr("You fell at level %d") % stage if stage > 0 else tr("You fell on wave %d") % engine.wave()
	_show_result(head, kills, pay, 0, -1)
	if info == null:
		_sfx("lose")

## The level, or Survival's last wave, is won.
func _won() -> void:
	dragging = false
	_show_supply(false)
	var first := not (helped and result_sent)   # after a Continue the run was already counted (as the defeat)
	result_sent = true
	if info and first:
		info.result("win")
	else:
		_sfx("win")
	if stage > 0:
		started = false
		var st: int = mini(engine.stars(), 1) if helped else engine.stars()   # a Continue never earns the harder stars
		var arrows_before: Array = progress.owned_arrows()
		_count_run()
		var pay := _cash_in() + int(progress.win_level(stage, st))
		_save_progress()
		if info:
			info.high("Levels cleared", progress.cleared())
			info.high("Stars", progress.total_stars())
		if cloud and cloud.has_method("report_completion"):
			cloud.report_completion(progress.cleared(), SkyEngine.LEVELS.size())
		var fresh := -1
		var now: Array = progress.owned_arrows()
		for i in now.size():
			if now[i] and not arrows_before[i]:
				fresh = i
		_show_result(tr("Level %d cleared") % stage, engine.kills, pay, st, fresh)
		return
	if info and not helped:
		info.high("Best kills", engine.kills)
	# Survival won. Kept as a save at the stop before the next wave, so leaving here loses nothing.
	var d: Dictionary = engine.to_dict()
	d.endless = true
	d.supply = true
	d.wave_n = SkyEngine.WIN_WAVE + 1
	d.left = ""
	SaveUtil.write(SAVE_PATH, {"level": level, "stage": 0, "engine": d})
	_show_result(tr("You held the sky"), engine.kills, -1, 0, -1)

func _keep_going() -> void:
	_close_result()
	engine.continue_endless()

## The result (STANDARDS §6b): a card in the corner, no dim, so the battlefield stays in view. It says what the
## run paid and what that buys (owner 2026-12-22: "i can do great, or do badly, and when i die, its the same").
## pay < 0: the run can go on, its coins stay in it.
func _show_result(head: String, kills: int, pay: int, st: int, fresh_arrow: int) -> void:
	_close_result()
	result_card = ColorRect.new()
	result_card.name = "Result"
	result_card.color = Color(0, 0, 0, 0)
	result_card.set_meta("_tamed", true)   # already docked and see-through: GameInfo's safety net leaves it alone
	result_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result_card)
	move_child(result_card, home.get_index())   # under the kit's screens
	result_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var u := clampf(minf(size.y / 720.0, size.x / 720.0), 0.6, 1.1)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.16, 0.93)
	sb.border_color = Color(GOLD if st > 0 or pay < 0 else ORANGE, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(20 * u)
	panel.add_theme_stylebox_override("panel", sb)
	result_card.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(8 * u))
	panel.add_child(box)
	var w := 430.0 * u
	box.custom_minimum_size.x = w
	_res_label(box, head, int(34 * u), GOLD if st > 0 or pay < 0 else Color("ffb27a"))
	if st > 0:
		var row := StarRow.new(st, not helped and engine.hp >= engine.max_hp() * 0.5, not helped and engine.headshots >= engine.star_heads(), heads_text(engine.star_heads()))
		row.custom_minimum_size = Vector2(w, 92 * u)
		box.add_child(row)
	_res_label(box, tr("Archers defeated: %d") % kills + "   " + tr("Headshots: %d") % engine.headshots, int(20 * u), Color(1, 1, 1, 0.9))
	if stage == 0 and info:
		_res_label(box, info.summary(["Best kills"]), int(20 * u), Color(1, 1, 1, 0.75))
	if stage == 0 and helped:
		_res_label(box, tr("Record counted before the Continue."), int(18 * u), Color(1, 1, 1, 0.7))
	if pay >= 0:
		_res_label(box, tr("+%d coins for the Armory") % pay, int(24 * u), GOLD)
	else:
		_res_label(box, tr("Keep going for a bigger record, or start again."), int(20 * u), Color(1, 1, 1, 0.9))
	if fresh_arrow > 0:
		_res_label(box, tr("New arrow: %s") % tr(KIND_NAME[fresh_arrow]), int(24 * u), KIND_COL[fresh_arrow].lightened(0.3))
	var afford: bool = pay >= 0 and progress.any_affordable()
	if afford:
		_res_label(box, tr("You can buy an upgrade!"), int(22 * u), Color("8dff9a"))
	var main := Button.new()
	main.name = "Main"
	main.focus_mode = Control.FOCUS_NONE
	main.custom_minimum_size = Vector2(w, 74 * u)
	main.add_theme_font_size_override("font_size", int(30 * u))
	_style_go(main)
	box.add_child(main)
	# A defeat can be continued once a run (the kit's help). With a help in hand it is the card's main
	# action; with none, a quiet line under the buttons shows the wait (a tap says more).
	var lost: bool = pay >= 0 and st == 0 and engine.over and not helped
	var helps_n: int = HomeKit.helps_left(home._game_id()) if lost else 0
	if pay < 0:
		main.text = tr("KEEP GOING")
		main.pressed.connect(_keep_going)
	elif lost and helps_n > 0:
		main.text = tr("CONTINUE") + "  ❤ %d" % helps_n
		main.pressed.connect(_on_continue)
	elif st > 0 and stage < SkyEngine.LEVELS.size():
		main.text = tr("NEXT LEVEL")
		main.pressed.connect(play_stage.bind(stage + 1))
	else:
		main.text = tr("PLAY AGAIN")
		main.pressed.connect(_restart)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(6 * u))
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(foot)
	var items := [["armory", tr("Armory"), _to_screen.bind("armory")], ["levels", tr("Levels"), _to_screen.bind("map")]]
	if main.text != tr("PLAY AGAIN"):
		items.append(["again", tr("Again"), _restart])
	if lost and helps_n <= 0:
		items.insert(0, ["heart", tr("Continue"), _on_continue])
	for it in items:
		var b := Pic.new(it[0], it[1], GOLD)
		b.custom_minimum_size = Vector2(96, 92) * u
		b.pulse = it[0] == "armory" and afford
		if it[0] == "heart":   # no help left: dimmed, the tap shows the wait (and the subscriber line)
			b.modulate.a = 0.6
		b.pressed.connect(it[2])
		foot.add_child(b)
	var hm := Button.new()
	hm.name = "HomeText"
	hm.text = tr("🏠 Home")
	hm.focus_mode = Control.FOCUS_NONE
	hm.custom_minimum_size = Vector2(96, 92) * u
	hm.add_theme_font_size_override("font_size", int(22 * u))
	for sn in ["normal", "hover", "pressed", "focus"]:
		hm.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
	hm.add_theme_color_override("font_hover_color", GOLD)
	hm.pressed.connect(_go_home)
	foot.add_child(hm)
	_slide_result.call_deferred(panel)

func _slide_result(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	var sz := panel.get_combined_minimum_size()
	panel.size = sz
	var to := size - sz - Vector2(18, 14)
	to.y = maxf(8.0, to.y)
	panel.position = Vector2(size.x + 10.0, to.y)
	var tw := panel.create_tween()
	tw.tween_property(panel, "position", to, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.35)

func _res_label(box: Control, txt: String, fs: int, c: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	box.add_child(l)

func _close_result() -> void:
	if result_card != null and is_instance_valid(result_card):
		result_card.queue_free()
	result_card = null

## From the result card to one of the menu's screens (the map, the Armory).
func _to_screen(id: String) -> void:
	_close_result()
	home.show_home()
	home.go_screen(id)

# ---------- the stop between waves ----------

## Time stands still here until NEXT WAVE (owner 2026-12-22: "so fast paced that you dont even really have time
## to read whats on the screen, to notice kills get you coins, and to use those on the left").
func _show_supply(on: bool) -> void:
	for item in item_buttons:
		(item_buttons[item] as Control).visible = on
	next_btn.visible = on
	shop_box.visible = not on

func _next_wave() -> void:
	engine.next_wave()
	_show_supply(false)

func _pick_kind(i: int) -> void:
	if not started:
		return
	if engine.is_unlocked(i):
		kind = i
	elif stage > 0:
		_say(tr("%s opens when you clear level %d") % [tr(KIND_NAME[i]), SkyEngine.UNLOCK_LEVEL[i]])
	else:
		_say(tr("%s opens at %d archers in this run") % [tr(KIND_NAME[i]), SkyEngine.UNLOCK_KILLS[i]])
	_refresh_buttons()

func _say(txt: String, secs: float = 2.6) -> void:
	toast_text = txt
	toast_t = secs

func _buy(item: String, b: Button) -> void:
	if not started:
		return
	if engine.buy(item):
		SoundLib.play(self, "rpg/handle_coins")
		_burst(b.global_position - global_position + b.size * 0.5, GOLD, 14, 260.0)
		last_coins = engine.coins
		_refresh_buttons()
	elif engine.coins < int(SkyEngine.PRICES[item]):
		_say(tr("Defeat archers to earn coins"))
	elif item == "repair":
		_say(tr("Your armor is whole"))
	elif item == "shield":
		_say(tr("Your shield is full"))

# ---------- save / resume ----------

## The run is kept while it can go on (not over, not on the win screen). Arrows in flight and the
## archers on the islands are not kept (engine.from_dict starts a short calm instead).
func _save_game() -> void:
	if not started or engine.over or engine.won:
		return
	SaveUtil.write(SAVE_PATH, {"level": level, "stage": stage, "engine": engine.to_dict(),
			"helped": helped, "counted_kills": counted_kills, "counted_heads": counted_heads})

func _saved_wave() -> int:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not d.get("engine") is Dictionary:
		return 0
	return maxi(1, int(d.engine.get("wave_n", 1 + int(d.engine.get("kills", 0)) / SkyEngine.WAVE_SIZE)))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	var n := int(d.get("stage", 0))
	return tr("Level %d") % n if n > 0 else tr("Survival") + " · " + tr("Wave %d") % _saved_wave()

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	progress.equip(engine)
	if not d is Dictionary or not engine.from_dict(d.get("engine", {})):
		stage = 0
		_start_stage()
		return
	level = clampi(int(d.get("level", 1)), 0, 2)
	stage = clampi(int(d.get("stage", 0)), 0, SkyEngine.LEVELS.size())
	helped = bool(d.get("helped", false))
	counted_kills = clampi(int(d.get("counted_kills", 0)), 0, int(engine.kills))
	counted_heads = clampi(int(d.get("counted_heads", 0)), 0, int(engine.headshots))
	if stage > 0 and info and info.has_method("level_start"):
		info.level_start(stage)
	_begin()

# ---------- buttons ----------

func _refresh_buttons() -> void:
	for i in kind_buttons.size():
		var b: Pic = kind_buttons[i]
		var open: bool = engine.is_unlocked(i)
		b.icon_name = KIND_PIC[i] if open else "lock"
		b.show_state(tr(KIND_NAME[i]), "", -1, not open, i == kind and open, false)
	for item in ITEMS:
		var have := ""
		if item == "shield" and engine.shield > 0:
			have = "x%d" % engine.shield
		elif item == "triple" and engine.triple > 0:
			have = "x%d" % engine.triple
		var full: bool = (item == "repair" and engine.armor_whole()) or (item == "shield" and engine.shield >= 3)
		var can: bool = engine.coins >= int(SkyEngine.PRICES[item]) and not full
		for b in [shop_buttons[item], item_buttons[item]]:
			(b as Pic).show_state(tr(ITEM_NAME[item]), have, int(SkyEngine.PRICES[item]), not can, false, can and b == item_buttons[item])

## The one green button of a screen (NEXT WAVE, NEXT LEVEL).
func _style_go(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(40)
		sb.bg_color = Color("35d06a")
		if st == "hover":
			sb.bg_color = Color("55e688")
		elif st == "pressed":
			sb.bg_color = Color("22a552")
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color("06210f"))

func _draw_pause_icon() -> void:
	var c := pause_btn.size * 0.5
	var col := ORANGE if pause_btn.is_hovered() else Color.WHITE
	for x in [-13.0, 5.0]:
		pause_btn.draw_rect(Rect2(c.x + x - 2, c.y - 20, 12, 40), Color(0, 0, 0, 0.6))
		pause_btn.draw_rect(Rect2(c.x + x, c.y - 18, 8, 36), col)

## ⚙ Options (STANDARDS §19a.4): this game's own on-screen buttons fade 0-100 %; faded ones still work, ⏸ stays.
func _add_controls_options(body: VBoxContainer) -> void:
	body.add_child(home.section(tr("Controls")))
	var lbl := Label.new()
	lbl.text = tr("Button opacity: %d%%") % btn_opacity
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 5
	sl.value = btn_opacity
	sl.custom_minimum_size = Vector2(320, 48)
	sl.value_changed.connect(_on_opacity.bind(lbl))
	body.add_child(sl)

func _on_opacity(v: float, lbl: Label) -> void:
	btn_opacity = int(v)
	lbl.text = tr("Button opacity: %d%%") % btn_opacity
	_apply_opacity()
	SaveUtil.write(PREFS_PATH, {"opacity": btn_opacity})

func _apply_opacity() -> void:
	bar_box.modulate.a = btn_opacity / 100.0
	shop_box.modulate.a = btn_opacity / 100.0
	pause_btn.modulate.a = maxf(btn_opacity / 100.0, 0.4)

# ---------- loop ----------

var _btn_t := 0.0

func _process(delta: float) -> void:
	anim_t += delta
	_step_fx(minf(delta, 0.05))
	if not started or engine.won or engine.supply:
		engine.settle(minf(delta, 0.05))   # the last archer still falls, numbers still fade
	if not started:
		queue_redraw()
		return
	delta = minf(delta, 0.05)
	hint_t += delta
	wave_banner_t = maxf(0.0, wave_banner_t - delta)
	shown_hit = maxf(0.0, shown_hit - delta)
	engine.step(delta)
	for e in engine.enemies:
		# reload jumped back up = it just fired: recoil (visual keys, the engine ignores them)
		if e.has("rl") and e.reload > float(e.rl) + 0.5:
			e["kick"] = 0.25
		e["rl"] = e.reload
		if e.has("kick"):
			e.kick = maxf(0.0, float(e.kick) - delta)
	for ev0 in engine.events.duplicate():
		var ev := str(ev0)
		if ":" in ev:
			_armor_event(ev.split(":"))
			continue
		match ev:
			"shoot":
				SoundLib.play(self, "sword/swing_dagger", -8.0)
			"hit", "head":
				SoundLib.play(self, "impact/soft_heavy", -2.0)
			"kill":
				SoundLib.play(self, "impact/punch_heavy")
				pip_bump = 0.4
			"blast":
				SoundLib.play(self, "scifi/explosion_crunch", -4.0)
				shake = maxf(shake, 0.3)
			"clang":
				SoundLib.play(self, "impact/metal_light", -2.0)
			"hurt":
				shown_hit = 0.35
				shake = maxf(shake, 0.25)
				SoundLib.play(self, "impact/punch_medium")
				if Settings_vibrate():
					Input.vibrate_handheld(40)
			"shield":
				SoundLib.play(self, "scifi/force_field", -6.0)
				_burst(_w2s(SkyEngine.PLAYER_FEET + Vector2(0, -56)), Color(0.4, 1, 0.7), 16, 320.0)
			"wave_clear":
				wave_banner_t = SkyEngine.WAVE_BREAK
				_sfx("win")
			"won":
				_won()
	engine.events.clear()
	# A new wave starts (also the first): say which one and what it takes (owner 2026-12-13: "its unclear
	# what you have to do... just kill them nonstop til u die?").
	if engine.supply != next_btn.visible and not engine.won and not engine.over:
		_show_supply(engine.supply)
		_set_region(engine.region())
		_refresh_buttons()
	if wave_banner_t <= 0.0 and not engine.supply and engine.wave() != intro_wave and not engine.won:
		intro_wave = engine.wave()
		wave_intro_t = INTRO_T
	wave_intro_t = maxf(0.0, wave_intro_t - delta)
	pip_bump = maxf(0.0, pip_bump - delta)
	toast_t = maxf(0.0, toast_t - delta)
	_watch_world(delta)
	_btn_t += delta
	if _btn_t > 0.25:
		_btn_t = 0.0
		_refresh_buttons()
	_save_t += delta
	if _save_t > 15.0:
		_save_t = 0.0
		_save_game()
	if engine.over:
		_game_over()
	queue_redraw()

const INTRO_T := 3.0

## "crack:chest", "break:helmet" (yours), "drop:helmet:<slot>" (theirs).
func _armor_event(e: PackedStringArray) -> void:
	var heavy := e[0] == "break"
	if e[0] == "drop":
		for en in engine.enemies:
			if int(en.slot) == int(e[2]):
				_drop_piece(e[1], int(FOES[en.type].tiers.get(e[1], 2)), en.pos, 1.0)
		return
	SoundLib.play(self, "impact/metal_heavy" if heavy else "impact/metal_medium", 0.0 if heavy else -3.0)
	shake = maxf(shake, 0.18 if heavy else 0.08)
	_burst(_w2s(SkyEngine.PLAYER_FEET + PIECE_AT[e[1]]), Color("ffe9a8"), 20 if heavy else 9, 380.0)
	if heavy:
		_drop_piece(e[1], int(engine.gear.armor), SkyEngine.PLAYER_FEET, -1.0)
		_say(tr({"helmet": "Your helmet is gone!", "chest": "Your chest plate is gone!", "greaves": "Your greaves are gone!"}[e[1]]), 1.8)

const PIECE_AT := {"helmet": Vector2(0, -106), "chest": Vector2(0, -66), "greaves": Vector2(0, -16)}

func _drop_piece(piece: String, tier: int, feet: Vector2, side: float) -> void:
	debris.append({"piece": piece, "tier": tier, "p": feet + PIECE_AT[piece], "floor": feet.y - 10.0, "x0": feet.x, "side": side,
		"v": Vector2(side * randf_range(70, 150), randf_range(-420, -300)), "a": 0.0, "va": side * randf_range(5, 9), "t": 0.0})

## Pieces that came off tumble, bounce once or twice on the turf, then roll off or fade.
func _step_debris(dt: float) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		d.t += dt
		if d.t > 3.2:
			debris.remove_at(i)
			continue
		d.v.y += 1100.0 * dt
		d.p += d.v * dt
		d.a += d.va * dt
		if d.p.y > d.floor and d.v.y > 0.0 and absf(d.p.x - d.x0) < 112.0:
			d.p.y = d.floor
			d.v = Vector2(d.v.x * 0.6, -d.v.y * 0.38)
			d.va *= 0.5
			if absf(d.v.y) > 60.0:
				SoundLib.play(self, "impact/tin_medium", -10.0)

func Settings_vibrate() -> bool:
	var s = get_node_or_null("/root/Settings")
	return s != null and s.get("vibration") == true

## Effects that read the engine's state after a step: impacts, popups, coins, unlocks, island fades.
func _watch_world(delta: float) -> void:
	for a in engine.arrows:
		if not a.has("trail"):
			a["trail"] = PackedVector2Array()
		var tr_pts: PackedVector2Array = a.trail
		if a.stuck < 0.0:
			tr_pts.append(a.pos)
			if tr_pts.size() > 7:
				tr_pts.remove_at(0)
			a.trail = tr_pts
			if a.kind == "fire" and not reduced and randf() < 0.6:
				_spark(_w2s(a.pos), Color(1.0, randf_range(0.4, 0.75), 0.15), Vector2(randf_range(-40, 40), randf_range(-80, -10)), 0.45, 4.0, -200.0)
			elif a.kind == "ice" and not reduced and randf() < 0.35:
				_spark(_w2s(a.pos), Color(0.7, 0.95, 1.0), Vector2(randf_range(-30, 30), randf_range(-30, 30)), 0.5, 3.0, 0.0)
		elif not a.has("fx"):
			a["fx"] = true
			a.trail = PackedVector2Array()
			var col: Color = Color("9cffb0") if a.owner == 1 else KIND_COL[maxi(0, SkyEngine.KINDS.find(a.kind))]
			_burst(_w2s(a.pos), col, 8, 220.0)
	for p in engine.popups:
		if p.has("seen"):
			continue
		p["seen"] = true
		var at: Vector2 = _w2s(p.pos + Vector2(0, 40))
		if p.head:
			_burst(at, GOLD, 22, 420.0)
			_ring(at, GOLD)
		elif p.text == "BLOCK" or p.text == "ARMOR":
			pass
		elif p.pos.x > SkyEngine.PLAYER_FEET.x + 100.0:
			_burst(at, Color.WHITE, 10, 260.0)
	for e in engine.enemies:
		if e.hp <= 0 and not e.has("fx_dead"):
			e["fx_dead"] = true
			var c: Vector2 = _w2s(e.pos + Vector2(0, -60))
			_burst(c, BONE if voodoo_on else GREEN, 26, 380.0)
			_ring(c, BONE if voodoo_on else GREEN)
			if not reduced:
				if engine.kills == 1 and progress.coins() == 0:
					_say(tr("Defeated archers pay coins. Spend them when the wave is over."), 4.5)
				for k in 3:
					coin_fly.append({"p": c + Vector2(randf_range(-20, 20), randf_range(-20, 20)), "t": -0.08 * k, "from": c})
	if engine.coins > last_coins:
		coin_bump = 0.35
	last_coins = engine.coins
	var un := _unlocked_count()
	if un > unlocked_seen:
		unlock_kind = un - 1
		unlock_t = 2.4
		SoundLib.play(self, "reward/coin_plingy")
		var b: Button = kind_buttons[unlock_kind]
		_burst(b.global_position - global_position + b.size * 0.5, KIND_COL[unlock_kind], 24, 360.0)
	unlocked_seen = un
	unlock_t = maxf(0.0, unlock_t - delta)
	# islands fade in with their archer, out after it leaves (hitboxes never move)
	var used := {}
	for e in engine.enemies:
		used[int(e.slot)] = true
	for i in range(1, island_nodes.size()):
		var want := 1.0 if used.has(i - 1) else 0.0
		island_alpha[i] = move_toward(island_alpha[i], want, delta * (5.0 if want > 0.5 else 2.0))
		var n: Control = island_nodes[i]
		n.modulate.a = island_alpha[i]
		n.visible = island_alpha[i] > 0.01

## Particles, coins, shake, the lagging health bar. Runs every frame (also on the Landing).
func _step_fx(dt: float) -> void:
	shake = maxf(0.0, shake - dt)
	coin_bump = maxf(0.0, coin_bump - dt)
	if engine != null:
		shown_hp = move_toward(shown_hp, engine.hp, dt * (60.0 if shown_hp > engine.hp else 400.0))
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p.life -= dt
		if p.life <= 0.0:
			parts.remove_at(i)
			continue
		p.v.y += float(p.g) * dt
		p.v *= 1.0 - 1.8 * dt
		p.p += p.v * dt
	_step_debris(dt)
	var target := Vector2(size.x - 120.0, 54.0)
	for i in range(coin_fly.size() - 1, -1, -1):
		var c: Dictionary = coin_fly[i]
		c.t += dt * 1.6
		if c.t >= 1.0:
			coin_fly.remove_at(i)
			coin_bump = 0.35
			continue
		var k := clampf(c.t, 0.0, 1.0)
		var mid: Vector2 = c.from.lerp(target, 0.5) + Vector2(0, -160)
		var q1: Vector2 = c.from.lerp(mid, k)
		var q2 := mid.lerp(target, k)
		c.p = q1.lerp(q2, k * k)
	if started or not parts.is_empty():
		_place_islands()

func _shake_off() -> Vector2:
	if shake <= 0.0 or reduced:
		return Vector2.ZERO
	var a := shake * 26.0
	return Vector2(sin(anim_t * 71.0) * a, cos(anim_t * 53.0) * a * 0.7)

# ---------- particles (all drawn as cheap rects) ----------

func _spark(p: Vector2, col: Color, v: Vector2, life: float, sz: float, g: float) -> void:
	if parts.size() >= (60 if reduced else MAX_PARTS):
		return
	parts.append({"p": p, "v": v, "life": life, "max": life, "col": col, "sz": sz, "g": g})

func _burst(at: Vector2, col: Color, n: int, speed: float) -> void:
	if reduced:
		n = maxi(3, n / 3)
	for i in n:
		var a := randf() * TAU
		var sp := speed * randf_range(0.35, 1.0)
		_spark(at, col.lerp(Color.WHITE, randf() * 0.4), Vector2(cos(a), sin(a)) * sp, randf_range(0.3, 0.7), randf_range(3.0, 6.0), 520.0)

func _confetti(at: Vector2, n: int) -> void:
	if reduced:
		return
	var cols := [GOLD, ORANGE, GREEN, Color("3d8bff"), Color("ff4a6a")]
	for i in n:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_spark(at + Vector2(randf_range(-160, 160), 0), cols[i % cols.size()], Vector2(cos(a), sin(a)) * randf_range(200, 520), randf_range(0.9, 1.6), randf_range(5.0, 8.0), 600.0)

## A thin expanding ring: eight short dashes fanning out (no arc draw).
func _ring(at: Vector2, col: Color) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		_spark(at, col, Vector2(cos(a), sin(a)) * 420.0, 0.28, 5.0, 0.0)

# ---------- input (mouse only: phones also send emulated mouse for touches) ----------

func _s() -> float:
	return minf(size.x / SkyEngine.W, (size.y - TOP_H - BAR_H) / SkyEngine.H)

func _origin() -> Vector2:
	return Vector2((size.x - SkyEngine.W * _s()) * 0.5, TOP_H + (size.y - TOP_H - BAR_H - SkyEngine.H * _s()) * 0.5)

func _pull() -> Vector2:
	return (drag_from - drag_to) / _s()

func _on_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if engine.can_draw():
				dragging = true
				drag_from = event.position
				drag_to = event.position
		elif dragging:
			dragging = false
			if engine.fire_player(_pull(), kind):
				_release_fx()
	elif event is InputEventMouseMotion and dragging:
		drag_to = event.position

## The bow lets go: a puff along the shot and a tiny kick of the screen.
func _release_fx() -> void:
	var m: Vector2 = _w2s(engine.muzzle())
	var d := _pull().normalized()
	for i in 8:
		_spark(m, Color(1, 0.95, 0.8), (d.rotated(randf_range(-0.5, 0.5))) * randf_range(120, 300), 0.25, 3.0, 0.0)
	shake = maxf(shake, 0.06)

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	return _origin() + p * _s()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if voodoo_on:
		_draw_bats(w, h)
	draw_set_transform(_origin() + _shake_off(), 0.0, Vector2(_s(), _s()))
	_draw_world()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_parts()
	if shown_hit > 0.0:
		_draw_hurt_frame(w, h, shown_hit / 0.35)
	_draw_hud(w)
	if not started:
		return
	var f := ThemeDB.fallback_font
	if engine.supply:
		_draw_supply(w, h)
		return
	if engine.shots == 0 and hint_t > 2.0 and hint_t < 12.0 and not dragging:
		_draw_hint_finger()
		_text(f, Vector2(0, h - BAR_H - 18), tr("Drag back to aim, let go to fire"), w, 28, Color(1, 1, 1, 0.9))
	# What am I doing? (owner 2026-12-09, 12-11, 12-13: the objective was unclear.) The wave card at the start of
	# every wave says it, and the pips in the HUD keep it in view. (Until 2026-12-22 a second goal card
	# stayed over the first fight for 27 seconds; the owner now had no time to read what was on the screen.)
	if wave_banner_t > 0.0:
		_draw_wave_banner(w, h, f)
	elif wave_intro_t > 0.0:
		_draw_wave_intro(w, h, f)
	if toast_t > 0.0 and unlock_t <= 0.0:
		var ta := clampf(toast_t / 0.4, 0.0, 1.0)
		_text(f, Vector2(0, h - BAR_H - 26.0), toast_text, w, 26, Color(1.0, 0.93, 0.6, ta))
	if unlock_t > 0.0:
		var ua := clampf(minf(unlock_t / 0.4, (2.4 - unlock_t) / 0.2), 0.0, 1.0)
		var uy := h - BAR_H - 22.0 + (1.0 - ua) * 20.0   # just above the arrow bar, where the new arrow is
		_panel(Rect2(w * 0.5 - minf(w * 0.4, 440.0) * 0.5, uy - 34, minf(w * 0.4, 440.0), 48), Color(0.02, 0.05, 0.14, 0.8 * ua), Color(KIND_COL[unlock_kind], ua))
		_text(f, Vector2(0, uy), tr("New arrow: %s") % tr(KIND_NAME[unlock_kind]), w, 26, Color(KIND_COL[unlock_kind].lightened(0.3), ua))

func _draw_wave_banner(w: float, h: float, f: Font) -> void:
	var life := SkyEngine.WAVE_BREAK - wave_banner_t
	var a := clampf(wave_banner_t / 0.4, 0.0, 1.0)
	var by := h * 0.36
	var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - life / 0.25)
	_text(f, Vector2(0, by), tr("WAVE %d CLEARED!") % engine.wave(), w, int(52 * pop), Color(1.0, 0.85, 0.3, a))
	_text(f, Vector2(0, by + 40.0), tr("+%d coins  ·  +%d health") % [engine.wave_bonus(), int(SkyEngine.WAVE_HEAL)], w, 24, Color(1, 1, 1, 0.9 * a))

## The stop between waves: the battlefield dims, time stands still.
func _draw_supply(w: float, h: float) -> void:
	var f := ThemeDB.fallback_font
	draw_rect(Rect2(0, TOP_H + 6.0, w, h - TOP_H - 6.0), Color(0.01, 0.02, 0.08, 0.55))
	var u := clampf(minf(h / 720.0, w / 900.0), 0.55, 1.2)
	var top: float = (item_buttons["shield"] as Control).position.y
	_text(f, Vector2(0, top - 56.0 * u), tr("Next: wave %d") % engine.wave(), w, int(42 * u), Color(1.0, 0.85, 0.3))
	_text(f, Vector2(0, top - 20.0 * u), tr("Take your time. Coins you keep go to the Armory."), w, int(22 * u), Color(1, 1, 1, 0.9))

## "WAVE 4 / 10 · Defeat 5 archers" as each wave starts; "FINAL WAVE!" for the last one.
func _draw_wave_intro(w: float, h: float, f: Font) -> void:
	var life := INTRO_T - wave_intro_t
	var a := clampf(minf(life / 0.25, wave_intro_t / 0.5), 0.0, 1.0)
	var by := h * 0.36
	var head := tr("Wave %d") % engine.wave() if engine.endless else tr("Wave %d / %d") % [engine.wave(), engine.waves_total()]
	if stage > 0:
		head = tr("Level %d") % stage + ("  ·  " + head if engine.waves_total() > 1 else "")
	elif not engine.endless and engine.wave() == SkyEngine.WIN_WAVE:
		head = tr("FINAL WAVE!")
	var pop := 1.0 + 0.2 * maxf(0.0, 1.0 - life / 0.2)
	_text(f, Vector2(0, by), head.to_upper(), w, int(46 * pop), Color(1.0, 0.75, 0.35, a))
	var sub := tr("Defeat %d archers") % engine.wave_left()
	if "c" in engine.queue:
		sub = tr("A captain is coming!")
	elif engine.wave() == 1 and stage == 0 and not engine.endless:
		sub += "  ·  " + tr("clear %d waves to win") % SkyEngine.WIN_WAVE
	_text(f, Vector2(0, by + 36.0), sub, w, 25, Color(1, 1, 1, 0.95 * a))
	if stage > 0 and engine.wave() == 1:
		_text(f, Vector2(0, by + 70.0), tr("Stars: win · keep half your health · %s") % heads_text(engine.star_heads()), w, 21, Color(1.0, 0.9, 0.55, 0.95 * a))

## Centred outlined text across width w.
func _text(f: Font, at: Vector2, s: String, w: float, fs: int, col: Color) -> void:
	Pic.write(self, at + Vector2(12, 0), s, w - 24.0, fs, col)   # shrinks to fit

func _panel(r: Rect2, bg: Color, rim: Color, radius: int = 16) -> void:
	if _hud_sb == null:
		_hud_sb = StyleBoxFlat.new()
		_hud_sb.set_border_width_all(2)
	_hud_sb.bg_color = bg
	_hud_sb.border_color = rim
	_hud_sb.set_corner_radius_all(radius)
	draw_style_box(_hud_sb, r)

## A finger showing the drag: from the archer, back and down, then the shot (first seconds only).
func _draw_hint_finger() -> void:
	var k := fmod(hint_t, 2.2) / 1.6
	if k > 1.0:
		return
	var start := _w2s(SkyEngine.PLAYER_FEET + Vector2(60, -90))
	var e := 1.0 - pow(1.0 - k, 2.0)
	var p := start + Vector2(-110, 70) * e
	draw_dashed_line(start, p, Color(1, 1, 1, 0.5), 3.0, 10.0)
	draw_texture_rect(_disc_tex(), Rect2(p - Vector2(18, 18), Vector2(36, 36)), false, Color(1, 1, 1, 0.75))
	draw_texture_rect(_disc_tex(), Rect2(p - Vector2(10, 10), Vector2(20, 20)), false, Color(ORANGE, 0.9))

func _draw_hurt_frame(w: float, h: float, k: float) -> void:
	var n := 6
	var band := minf(w, h) * 0.12
	for i in n:
		var a := Color(1, 0.08, 0.08, 0.32 * k * (1.0 - float(i) / n))
		var d := band * i / n
		var t := band / n + 1.0
		draw_rect(Rect2(0, d, w, t), a)
		draw_rect(Rect2(0, h - d - t, w, t), a)
		draw_rect(Rect2(d, 0, t, h), a)
		draw_rect(Rect2(w - d - t, 0, t, h), a)

func _draw_bats(w: float, h: float) -> void:
	# A few bats flapping across (one batched multiline); the moon is in the sky shader.
	var bats := PackedVector2Array()
	for i in 6:
		var bx := fposmod(anim_t * (60.0 + i * 17.0) + i * 233.0, w + 200.0) - 100.0
		var by := h * (0.12 + 0.07 * i) + sin(anim_t * 2.0 + i) * 20.0
		var fl := sin(anim_t * 14.0 + i) * 10.0
		for sd in [-1.0, 1.0]:
			bats.append(Vector2(bx, by))
			bats.append(Vector2(bx + sd * 12.0, by - 4.0 + fl))
			bats.append(Vector2(bx + sd * 12.0, by - 4.0 + fl))
			bats.append(Vector2(bx + sd * 22.0, by + fl * 0.5))
	draw_multiline(bats, Color(0.05, 0.0, 0.05), 3.0)

func _draw_parts() -> void:
	for p in parts:
		var k: float = p.life / p.max
		var c: Color = p.col
		c.a = k
		var sz: float = p.sz * (0.5 + 0.5 * k)
		draw_rect(Rect2(p.p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
	for c in coin_fly:
		if c.t < 0.0:
			continue
		var cp: Vector2 = c.p
		draw_texture_rect(_disc_tex(), Rect2(cp - Vector2(11, 11), Vector2(22, 22)), false, Color("b8860b"))
		draw_texture_rect(_disc_tex(), Rect2(cp - Vector2(8, 8), Vector2(16, 16)), false, GOLD)

func _draw_world() -> void:
	# enemies
	var base := Transform2D(0.0, Vector2(_s(), _s()), 0.0, _origin() + _shake_off())
	for e in engine.enemies:
		var dying: bool = e.hp <= 0
		var foe: Dictionary = FOES[e.type]
		var col: Color = BONE if voodoo_on else foe.col
		if e.frozen > 0.0:
			col = Color("9fe8ff")
		if e.flash > 0.0:
			col = Color("ffffff")
		var fade := 1.0
		var tip := 0.0
		if dying:
			var k := clampf(e.dying / 0.6, 0.0, 1.0)
			fade = k
			tip = (1.0 - k) * 1.35   # topples backwards
		var slot: int = int(e.slot) + 1
		if slot < island_alpha.size():
			fade *= island_alpha[slot]
		Figure.draw(self, base, e.pos, {"col": col, "dir": Vector2(-1.0, -0.25).normalized(), "pull": 0.0 if dying else e.windup,
			"kick": float(e.get("kick", 0.0)) / 0.25, "t": anim_t, "phase": float(e.slot), "k": float(e.scale), "tip": tip, "alpha": fade,
			"skull": voodoo_on, "bow": 5 if e.type == "c" else (2 if e.type == "h" else 0), "scarf": 4 if e.type == "c" else -1,
			"armor": {"helmet": e.helmet, "chest": e.plate}, "armor_max": 2 if e.type != "g" else 1, "tiers": foe.tiers})
		if e.frozen > 0.0:
			_ice_bits(e.pos)
		if not dying:
			var bw := 70.0 * float(e.scale)
			var fr := float(e.hp) / float(e.maxhp)
			var hb := Rect2(e.pos.x - bw * 0.5, e.pos.y + 20, bw, 9)
			draw_rect(hb.grow(2), Color(0, 0, 0, 0.6 * fade))
			draw_rect(Rect2(hb.position, Vector2(bw * fr, 9)), Color("77ff66", fade) if fr > 0.5 else Color("ffcc33", fade) if fr > 0.25 else Color("ff4a4a", fade))
			draw_rect(Rect2(hb.position, Vector2(bw * fr, 3)), Color(1, 1, 1, 0.35 * fade))
	# player
	var pdir := Vector2(1.0, -0.35).normalized()
	var wind := 0.0
	if dragging:
		pdir = _pull().normalized()
		wind = clampf(_pull().length() / SkyEngine.PULL_MAX, 0.0, 1.0)
	var tier: int = engine.gear.armor
	if not engine.over:
		Figure.draw(self, base, SkyEngine.PLAYER_FEET, {"col": Color.WHITE if shown_hit > 0.2 else ORANGE, "dir": pdir, "pull": wind, "t": anim_t,
			"bow": int(engine.gear.bow), "scarf": tier, "armor": engine.armor, "armor_max": engine.armor_max(),
			"tiers": {"helmet": tier, "chest": tier, "greaves": tier}})
	else:
		Figure.draw(self, base, SkyEngine.PLAYER_FEET + Vector2(0, -6), {"col": ORANGE, "dir": pdir, "t": 0.0, "tip": -1.45, "bow": int(engine.gear.bow), "scarf": tier})
	if engine.shield > 0:
		var c := SkyEngine.PLAYER_FEET + Vector2(0, -56)
		var r := 72.0 + sin(anim_t * 4.0) * 3.0
		draw_texture_rect(_glow_tex(), Rect2(c - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), false, Color(0.3, 1, 0.6, 0.18))
		draw_arc(c, r, 0.0, TAU, 40, Color(0.4, 1, 0.7, 0.75), 4.0)
	for d in debris:
		var da := clampf((3.2 - d.t) / 0.6, 0.0, 1.0)
		draw_set_transform_matrix(base * Transform2D(d.a, Vector2(-d.side, 1.0), 0.0, d.p))
		Figure.draw_piece(self, d.piece, d.tier, 54.0 if d.piece != "greaves" else 36.0, da, 3)
	draw_set_transform_matrix(base)
	# aim guide: shrinking dots in the arrow's colour; power ring by the archer
	if dragging and _pull().length() >= SkyEngine.PULL_MIN:
		var pts: PackedVector2Array = engine.preview(_pull())
		var kc: Color = KIND_COL[kind]
		for i in pts.size():
			var a := 1.0 - float(i) / pts.size()
			var sz := 9.0 * (0.45 + 0.55 * a)
			draw_rect(Rect2(pts[i] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(kc.lerp(Color.WHITE, 0.5), 0.85 * a))
		var pw := clampf(_pull().length() / SkyEngine.PULL_MAX, 0.0, 1.0)
		var m: Vector2 = engine.muzzle()
		draw_arc(m, 64.0, -PI * 0.5, -PI * 0.5 + TAU * pw, 32, Color(kc, 0.85), 5.0)
	# arrows: neon trail, shaft, head, fletching
	for a in engine.arrows:
		var d: Vector2 = a.vel.normalized()
		var col2 := Color("f2d08a") if a.owner == 0 else (Color("c070ff") if voodoo_on else Color("9cffb0"))
		match a.kind:
			"fire":
				col2 = Color("ff7a2a")
			"ice":
				col2 = Color("9fe8ff")
			"blast":
				col2 = Color("ff4a6a")
		var alpha := 1.0 if a.stuck < 0.0 else clampf(1.0 - a.stuck / 1.4, 0.0, 1.0)
		col2.a = alpha
		var trail: PackedVector2Array = a.get("trail", PackedVector2Array())
		for i in range(1, trail.size()):
			var k := float(i) / trail.size()
			draw_line(trail[i - 1], trail[i], Color(col2, 0.45 * k * alpha), 2.0 + 6.0 * k)
		if a.kind != "normal" and a.stuck < 0.0:
			draw_texture_rect(_glow_tex(), Rect2(a.pos - Vector2(26, 26), Vector2(52, 52)), false, Color(col2, 0.55))
		var shaft := Color("8a6a3a", alpha) if a.kind == "normal" else col2
		draw_line(a.pos - d * 34.0, a.pos, shaft, 4.0)
		draw_line(a.pos, a.pos - d * 11.0 + d.orthogonal() * 6.0, col2, 3.5)
		draw_line(a.pos, a.pos - d * 11.0 - d.orthogonal() * 6.0, col2, 3.5)
		var tail: Vector2 = a.pos - d * 34.0
		draw_line(tail, tail - d * 8.0 + d.orthogonal() * 5.0, Color(1, 1, 1, 0.7 * alpha), 2.0)
		draw_line(tail, tail - d * 8.0 - d.orthogonal() * 5.0, Color(1, 1, 1, 0.7 * alpha), 2.0)
	for b in engine.bursts:
		var k: float = b.t / 0.4
		var r: float = b.r * (0.4 + 0.6 * k)
		draw_texture_rect(_glow_tex(), Rect2(b.pos - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), false, Color(1, 0.55, 0.25, 0.7 * (1.0 - k)))
		draw_arc(b.pos, r, 0.0, TAU, 28, Color(1, 0.6, 0.3, 1.0 - k), 8.0 * (1.0 - k) + 2.0)
		if not b.has("fx"):
			b["fx"] = true
			_burst(_w2s(b.pos), Color(1, 0.55, 0.2), 30, 520.0)
	var f := ThemeDB.fallback_font
	for p in engine.popups:
		var a2: float = 1.0 - p.t / 0.9
		var txt: String = tr(p.text) if p.text in ["HEADSHOT", "BLOCK", "ARMOR"] else p.text
		var c := GOLD if p.head else Color(1, 1, 1)
		c.a = a2
		var fs := 30
		if p.head:
			fs = int(30 + 14 * maxf(0.0, 1.0 - p.t / 0.15))
		var at: Vector2 = p.pos + Vector2(-90, -p.t * 50.0)
		draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 180, fs, 6, Color(0, 0, 0, 0.7 * a2))
		draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 180, fs, c)
		if p.has("coins"):   # what the archer paid, big enough to notice
			Pic.price_text(self, p.pos.x, at.y + 34.0, int(p.coins), 30, GOLD, a2)

func _ice_bits(feet: Vector2) -> void:
	var lines := PackedVector2Array()
	for i in 5:
		var p := feet + Vector2(-18 + i * 9, -20 - (i % 3) * 30)
		lines.append(p + Vector2(-5, 0))
		lines.append(p + Vector2(5, 0))
		lines.append(p + Vector2(0, -5))
		lines.append(p + Vector2(0, 5))
	draw_multiline(lines, Color(0.85, 0.97, 1.0, 0.85), 2.0)

func _draw_hud(w: float) -> void:
	var f := ThemeDB.fallback_font
	if result_card == null:
		_panel(Rect2(100, 10, w - 116, 92), Color(0.02, 0.05, 0.14, 0.62), Color(1, 1, 1, 0.12), 20)
	var x := 124.0
	var bw := minf(w * 0.2, 320.0)
	# health: frame, the lagging white part, the fill (green -> amber -> red; pulses when low)
	var hf: float = engine.hp / engine.max_hp()
	var hcol := Color("77d83a") if hf > 0.5 else (Color("ffc23a") if hf > 0.25 else Color("ff4040"))
	if hf <= 0.25 and started:
		hcol = hcol.lerp(Color.WHITE, 0.3 * (0.5 + 0.5 * sin(anim_t * 10.0)))
	_label(f, Vector2(x, 34), "❤ " + tr("HEALTH"), 20)
	# worn armour: each piece with the hits it still takes; a lost piece is a dark outline
	for i in SkyEngine.PIECES.size():
		var pc: String = SkyEngine.PIECES[i]
		var left: int = engine.armor[pc]
		var ax := x + i * minf(74.0, bw / 3.0)
		draw_texture_rect_region(Figure.ARMOR_TEX, Rect2(ax, 70, 28, 28), Figure.region(pc, engine.gear.armor), Color.WHITE if left > 0 else Color(0, 0, 0, 0.55))
		if left > 0:
			_label(f, Vector2(ax + 31, 91), str(left), 18)
	_bar(Rect2(x, 44, bw, 18), shown_hp / engine.max_hp(), hf, hcol)
	var x2 := x + bw + 34.0
	_label(f, Vector2(x2, 34), "⚡ " + tr("ARM POWER"), 20)
	var ready: bool = engine.arm >= SkyEngine.SHOT_COST
	var af: float = engine.arm / 100.0
	_bar(Rect2(x2, 44, bw, 18), af, af, Color("d933b8") if ready else Color("7a4a7a"))
	var notch: float = SkyEngine.SHOT_COST / 100.0
	var k := notch
	while k < 1.0:
		draw_rect(Rect2(x2 + bw * k - 1, 42, 3, 22), Color(1, 1, 1, 0.75))
		k += notch
	# (was: 💀 kills and 🎯 headshots, big, here; now small under the coins: the wave objective leads)
	var cs := int(32 + 10 * coin_bump / 0.35)
	var cw := f.get_string_size(str(engine.coins), HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
	Pic.price_text(self, w - 34.0 - (cw + cs * 1.05 + 5.0) * 0.5, 58.0, engine.coins, cs, GOLD)
	draw_string(f, Vector2(0, 88), tr("Defeated %d") % engine.kills, HORIZONTAL_ALIGNMENT_RIGHT, w - 30.0, 20, Color(1, 1, 1, 0.85))
	if result_card != null:   # the level is over: VICTORY! stands here now
		return
	var mid_l := x2 + bw + 24.0
	var mid_r := w - 180.0
	if mid_r - mid_l >= _objective_width(f) + 16.0:
		_draw_objective(f, (mid_l + mid_r) * 0.5, 57.0)
	else:  # narrow (or big text): its own line under the HUD, no box (§19f); away while a title card says the same
		if engine.supply or wave_intro_t > 0.0:
			return
		_draw_objective(f, w * 0.5, 129.0)

static func heads_text(n: int) -> String:
	return str(TranslationServer.translate("1 headshot")) if n == 1 else str(TranslationServer.translate("%d headshots")) % n

func _objective_head() -> String:
	if stage > 0:
		return (tr("Level %d") % stage).to_upper()
	var head := tr("Wave %d") % engine.wave() if engine.endless else tr("Wave %d / %d") % [engine.wave(), SkyEngine.WIN_WAVE]
	return head.to_upper()

const OBJ_FS := 26
const PIP_R := 12.0
const STEP_W := 10.0

func _objective_width(f: Font) -> float:
	var tw := f.get_string_size(_objective_head(), HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS).x + 16.0
	tw += engine.wave_total * PIP_R * 2.5
	if not engine.endless:
		tw += 18.0 + engine.waves_total() * (STEP_W + 3.0) + 30.0
	return tw

## The objective, always in view (owner 2026-12-13: "its unclear what you have to do... just kill them
## nonstop til u die?"): one row centred on (cx, yc): WAVE 3 / 10 · five archer heads that turn gold
## with a tick as you defeat them · a ten-step track to the 🏆 (hidden when endless).
## Was (2026-12-11): small "Wave 3 / 10 · 2 left" text and pips in the HUD's right corner.
func _draw_objective(f: Font, cx: float, yc: float) -> void:
	var x := cx - _objective_width(f) * 0.5
	var head := _objective_head()
	var base := yc + OBJ_FS * 0.36
	draw_string_outline(f, Vector2(x, base), head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS, 6, Color(0, 0, 0, 0.75))
	draw_string(f, Vector2(x, base), head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS, Color(1.0, 0.75, 0.35))
	x += f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, OBJ_FS).x + 16.0
	var done: int = engine.wave_kills
	var ink := Color(0.1, 0.06, 0.0)
	for i in engine.wave_total:
		var c := Vector2(x + PIP_R * 1.25 + i * PIP_R * 2.5, yc)
		var r := PIP_R
		if i == done - 1 and pip_bump > 0.0:
			r *= 1.0 + 0.5 * pip_bump / 0.4
		var col := GOLD if i < done else Color(BONE if voodoo_on else GREEN, 0.35)
		draw_texture_rect(_disc_tex(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
		if i < done:
			draw_line(c + Vector2(-r * 0.45, 0), c + Vector2(-r * 0.1, r * 0.4), ink, 3.0)
			draw_line(c + Vector2(-r * 0.1, r * 0.4), c + Vector2(r * 0.5, -r * 0.4), ink, 3.0)
	x += engine.wave_total * PIP_R * 2.5 + 18.0
	if engine.endless:
		return
	for i in int(engine.waves_total()):
		var col2 := GOLD if i < engine.cleared() else (Color(1, 0.75, 0.35, 0.5 + 0.5 * sin(anim_t * 6.0)) if i == engine.cleared() else Color(1, 1, 1, 0.2))
		draw_rect(Rect2(x + i * (STEP_W + 3.0), yc - 8.0, STEP_W, 16), col2)
	draw_string(f, Vector2(x + engine.waves_total() * (STEP_W + 3.0) + 4.0, yc + 9.0), "🏆", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

func _label(f: Font, at: Vector2, s: String, fs: int) -> void:
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.7))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

## A rounded bar: dark frame, `lag` part in white (damage just taken), `fill` in col, a shine on top.
func _bar(r: Rect2, lag: float, fill: float, col: Color) -> void:
	if _bar_sb == null:
		_bar_sb = StyleBoxFlat.new()
		_bar_sb.set_corner_radius_all(9)
	_bar_sb.bg_color = Color(0, 0, 0, 0.55)
	draw_style_box(_bar_sb, r.grow(2))
	if lag > fill:
		draw_rect(Rect2(r.position + Vector2(r.size.x * fill, 0), Vector2(r.size.x * (lag - fill), r.size.y)), Color(1, 1, 1, 0.7))
	if fill > 0.0:
		_bar_sb.bg_color = col
		draw_style_box(_bar_sb, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * fill), r.size.y)))
		draw_rect(Rect2(r.position + Vector2(6, 3), Vector2(maxf(0.0, r.size.x * fill - 12.0), 4)), Color(1, 1, 1, 0.3))

func _draw_home_logo(c: Control) -> void:
	HomeKit.glow_text(c, c.size / 2.0, "🏹", int(c.size.y * 0.6), ORANGE)

static func _disc_tex() -> Texture2D:
	return Figure.disc_tex()

static func _glow_tex() -> Texture2D:
	return Figure.glow_tex()

# ---------- pause ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

func _go_home() -> void:
	home.go_home()

## The kit's skin picker (Classic / Skull) and the Landing's Skull badge: redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	_apply_sky()
	queue_redraw()

## Music from the shared library (STANDARDS §10); older apps without it stay silent.
func _music() -> void:
	var m = get_node_or_null("/root/Music")
	if m != null and m.has_method("play"):
		m.play("lively", self, 3, 1.5)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- backdrop ----------

## The sky: night gradient, a warm glow low down, twinkling stars, two layers of slow clouds,
## a moon in Skull mode, a soft vignette. 3-octave value noise: cheap enough for phones.
const SKY_SHADER := """shader_type canvas_item;
uniform vec4 top_col : source_color = vec4(0.03, 0.07, 0.2, 1.0);
uniform vec4 bot_col : source_color = vec4(0.1, 0.29, 0.59, 1.0);
uniform vec4 glow_col : source_color = vec4(1.0, 0.55, 0.25, 0.22);
uniform vec4 cloud_col : source_color = vec4(0.45, 0.6, 0.9, 1.0);
uniform float moon = 0.0;
uniform float aspect = 1.8;
uniform float motion = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 3; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
void fragment() {
	vec2 uv = UV;
	float tm = TIME * motion;
	vec3 col = mix(top_col.rgb, bot_col.rgb, smoothstep(0.0, 1.0, uv.y));
	col += glow_col.rgb * glow_col.a * exp(-pow((uv.y - 0.82) * 4.0, 2.0));
	vec2 q = vec2(uv.x * aspect, uv.y);
	vec2 sp = q * 70.0;
	float h = hash(floor(sp));
	float star = step(0.986, h) * smoothstep(0.3, 0.0, length(fract(sp) - 0.5));
	col += vec3(star * (0.5 + 0.5 * sin(tm * 2.0 + h * 60.0)) * (1.0 - smoothstep(0.2, 0.65, uv.y)) * 0.8);
	vec2 mp = vec2(0.78 * aspect, 0.2);
	float md = length(q - mp);
	float disc = smoothstep(0.085, 0.08, md) * (1.0 - smoothstep(0.077, 0.072, length(q - mp - vec2(0.03, -0.018))));
	col += vec3(0.95, 0.85, 0.8) * moon * (exp(-md * 9.0) * 0.18);
	col = mix(col, vec3(0.96, 0.9, 0.82), disc * moon);
	float c1 = fbm(vec2(q.x * 2.2 + tm * 0.012, uv.y * 6.0));
	float c2 = fbm(vec2(q.x * 3.4 - tm * 0.02 + 7.0, uv.y * 8.0 + 3.0));
	float band = smoothstep(0.35, 0.6, uv.y) * (1.0 - smoothstep(0.85, 1.0, uv.y));
	col = mix(col, cloud_col.rgb, smoothstep(0.52, 0.78, c1) * band * 0.22);
	col = mix(col, cloud_col.rgb * 1.1, smoothstep(0.55, 0.8, c2) * smoothstep(0.55, 0.9, uv.y) * 0.18);
	vec2 v = uv - 0.5;
	col *= 1.0 - 0.45 * dot(v, v) * 1.6;
	COLOR = vec4(col, 1.0);
}
"""

## Distant floating rocks (two layers, drifting a little sideways): drawn once, moved, never redrawn per frame.
class FarLayer extends Control:
	var game
	var depth := 0

	func _init(g, d: int) -> void:
		game = g
		depth = d
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if game.reduced:
			position.x = -60.0
			return
		position.x = -60.0 + sin(game.anim_t * (0.05 + depth * 0.03) + depth) * (14.0 + depth * 14.0)
		position.y = sin(game.anim_t * 0.4 + depth * 2.0) * (2.0 + depth * 2.0)

	func _draw() -> void:
		# far = small and faint, mid = a little bigger; both well below the play islands. The region's own
		# painted island, tinted toward the sky (was: flat polygons, before 2026-12-22)
		var s := size
		var tex: Texture2D = game.isl_small
		if tex == null:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = 91 + depth * 17
		var n := 6 if depth == 0 else 3
		var tint := Color(0.5, 0.55, 0.75, 0.34) if depth == 0 else Color(0.55, 0.6, 0.8, 0.5)
		for i in n:
			var cx := s.x * (float(i) + rng.randf_range(0.15, 0.85)) / n
			var cy := s.y * (rng.randf_range(0.36, 0.56) if depth == 0 else rng.randf_range(0.6, 0.76))
			var w := s.y * (rng.randf_range(0.07, 0.11) if depth == 0 else rng.randf_range(0.13, 0.18))
			var flip := -1.0 if rng.randf() < 0.5 else 1.0
			draw_set_transform(Vector2(cx, cy), 0.0, Vector2(flip, 1.0))
			draw_texture_rect(tex, Rect2(-w * 0.5, 0, w, w * tex.get_height() / tex.get_width()), false, tint)
		draw_set_transform(Vector2.ZERO)

## One floating island (world units, feet line at 0,0): painted by tools/sky_archers_art.py, one set per region +
## Skull mode (owner 2026-12-22: "the floating islands can look better"; until then drawn from polygons here).
class IslandNode extends Control:
	const FEET := 120.0   # rows above the feet line in the picture; 2 px = 1 unit
	var game
	var half := 110.0
	var sd := 1

	func _init(g, h: float, p_sd: int) -> void:
		game = g
		half = h
		sd = p_sd
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tex: Texture2D = game.isl_big if half > 120.0 else game.isl_small
		if tex == null:
			return
		var w := tex.get_width() * 0.5
		draw_texture_rect(tex, Rect2(-w * 0.5, -FEET * 0.5, w, tex.get_height() * 0.5), false)

## The three stars of a won level, each with what earned it.
class StarRow extends Control:
	var got: Array
	var names: Array
	var t := 0.0

	func _init(_n: int, half_hp: bool, heads: bool, need: String) -> void:
		got = [true, half_hp, heads]
		names = ["Level won", "Half health", need]
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if t < 2.0:
			t += delta
			queue_redraw()

	static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
		ci.draw_colored_polygon(pts, col)

	func _draw() -> void:
		var r := size.y * 0.33
		for i in 3:
			var c := Vector2(size.x * (0.2 + 0.3 * i), r + 2.0)
			star(self, c, r, Color(1, 1, 1, 0.14))
			var k := clampf((t - 0.7 - i * 0.25) / 0.25, 0.0, 1.0)
			if got[i] and k > 0.0:
				star(self, c, r * (1.6 - 0.6 * k), Color("ffd23a"))
			var txt: String = names[i] if i == 2 else tr(names[i])
			Pic.write(self, Vector2(c.x - size.x * 0.15, size.y - 4.0), txt, size.x * 0.3, int(size.y * 0.19), Color(1, 1, 1, 0.95 if got[i] else 0.55))
