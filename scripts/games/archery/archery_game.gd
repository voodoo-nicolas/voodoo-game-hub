extends Control

## Archery Master: six arrows each, closest to the middle wins. Drag to aim, let go to
## fire, read the wind. Vs the computer (Easy/Normal/Hard) or two players passing the phone.
## Owner's art (2026-12-02, games/archery/): blank.jpg = the range (Landing + play),
## target.jpg = the close-up the camera zooms into on a shot, title.png = the title cut out of
## the owner's title screen. Landing = the range + title + a compact menu; Play fades the title
## out over the same picture; a shot zooms into the close-up; the end zooms back out and fades
## the title and a small result card in. Bow, arrows, flag, crosshair still drawn in code.
## (Earlier: all art drawn in code, Landing style S6 Stone Slabs.)

const ArcheryEngine = preload("res://scripts/games/archery/archery_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const HomeKit = preload("res://scripts/games/archery/home_kit.gd")
# const ArcheryMenu = preload("res://scripts/games/archery/archery_menu.gd")  # the old Landing (until 2026-12-14; file kept)
## Carousel-standard menus + the shared atmosphere (visual pass 2026-12-14).
const Carousel = preload("res://scripts/games/archery/archery_carousel.gd")
const Fx = preload("res://scripts/games/archery/archery_fx.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## The match in play (N5: leaving saves; ▶ Resume on the Landing carries on). Stays on the device.
const SAVE_PATH := "user://archery_save.json"
const FONT_PATH := "res://games/archery/menu.ttf"
const GOLD_C := Color("f2b84b")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/archery/archery_help.gd")
const TITLE_FOR_HOME := HELP.TITLE

const LEVELS := ["Easy", "Normal", "Hard"]
const P_COLORS := [Color("ff5a4e"), Color("12b8ff")]
const FLY_TIME := 0.95   # long enough for the camera to ride along with the arrow
const SHOW_TIME := 1.6
const ZOOM_MAX := 4.5    # camera push-in on the hit: deep enough for the close-up picture
## Close-up edges (2026-12-14): false = the feathered close-up everywhere (it melts into the range). The
## mirrored copies (true) showed as upside-down ghost boards above and below the target mid-zoom.
const MIRROR_COVER := false
## Owner art. Measured: target centre + outer (white) ring radius in each picture, in its pixels.
const TEX_BLANK := preload("res://games/archery/blank.jpg")
const TEX_TARGET := preload("res://games/archery/target.jpg")
const TEX_TITLE := preload("res://games/archery/title.png")
const BLANK_C := Vector2(876.8, 496.0)
const BLANK_R := 38.2
const BLANK_POLE := [Vector2(950, 425), Vector2(950, 558)]  # the flag pole beside the target (top, foot)
const BLANK_GRASS_Y := 558.0
const TARGET_C := Vector2(685.5, 332.4)
const TARGET_R := 178.5
## Per difficulty (Easy, Normal, Hard; 2 players = Normal): crosshair size (Hard = a point)
## and how hard the aim sways.
const CROSS_SIZE := [1.9, 1.0, 0.0]
const SWAY_K := [0.55, 1.0, 1.75]
const WIN_WORDS := ["YOU WIN!", "VICTORY!", "GREAT JOB!", "CONGRATS!", "GOOD JOB!"]
## Recorded sounds from the shared library: string creak, release whoosh, hit thunk, miss thud.
const SoundLib = preload("res://scripts/games/archery/sound_lib.gd")

## Owner 2026-12-05 ("do it all"): distance ends, gold streaks, Bingo, Rush with a moving bonus
## target, bows earned by play. Camera at rest: closer at short range (ZOOM_DIST per distance).
const ZOOM_DIST := {18: 1.55, 30: 1.3, 50: 1.12, 70: 1.0}
const RUSH_TIME := 60.0
const RUSH_SHOW := 0.75
## Bows (earned, never bought): sway = share of the hand shake, wind = share of the wind's push.
## need = [stat, amount] to unlock. Only the human shooter's bow; the computer always uses Oak.
const BOWS := [
	{"name": "Oak Longbow", "icon": "🏹", "sway": 1.0, "wind": 1.0, "need": ["", 0], "how": "Your first bow."},
	{"name": "Yew Recurve", "icon": "🎐", "sway": 0.75, "wind": 1.0, "need": ["Wins", 3], "how": "Win 3 matches against the computer."},
	{"name": "Hunter's Composite", "icon": "🦌", "sway": 0.9, "wind": 0.7, "need": ["Golds", 25], "how": "Hit 25 golds (9 or 10)."},
	{"name": "Champion's Bow", "icon": "👑", "sway": 0.7, "wind": 0.75, "need": ["Wins (Hard)", 1], "how": "Beat the computer on Hard."},
]
const BOW_FILE := "user://archery_bow.json"
## Painted bows (owner 2026-12-22: "the bow is kinda ugly"), made by tools/archery_bows.py: one per entry of
## BOWS, then the Skull-mode bone bow. BOW_TIPS = where the string ties on (the upper end), picture pixels.
const TEX_BOWS := [preload("res://games/archery/bows/oak.png"), preload("res://games/archery/bows/yew.png"),
	preload("res://games/archery/bows/hunter.png"), preload("res://games/archery/bows/champion.png"),
	preload("res://games/archery/bows/bone.png")]
const TEX_ARROW := preload("res://games/archery/bows/arrow.png")
const TEX_VANES := preload("res://games/archery/bows/vanes.png")
const BOW_TIPS := [Vector2(178.9, 62.1), Vector2(165.5, 62.1), Vector2(164.5, 62.1), Vector2(164.0, 62.1), Vector2(160.7, 62.1)]
const BOW_GRIP := Vector2(70, 500)
const BOW_PX := 1000.0
## Feather colours of your arrows (tier perks, owner 2026-12-23: "Arrow feather colours"): looks only. The first
## is everyone's; the others are a hub subscriber's extra. Never near the rival's blue.
const FEATHERS := [Color("ff5a4e"), Color("ffc83a"), Color("5fd36a"), Color("b06bff"), Color("ffffff")]
var feather := 0            # the one picked (kept while a subscription is off, just not worn)
var feather_col: Color = FEATHERS[0]
## The bow steps aside while the camera follows the arrow in (owner 2026-12-22): 0 = held up, 1 = off screen.
var bow_out := 1.0
var bow_view: Control
var pause_btn: Button
var shown_score := [0, 0]   # what the panel shows: the points count once the arrow has landed
var bow := 0
var game_mode := "duel"   # duel / bingo / rush (ArcheryEngine.mode)
var show_time := SHOW_TIME
var gold_t := -1.0        # gold burst clock (screen effect)

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var cpu_level: int = 1   # -1 = two players
var started := false
var result_recorded := false

# turn state: "idle" (waiting for finger), "draw", "fly", "show", "cpu", "pass", "end"
var state := "idle"
var aim := Vector2.ZERO       # target units
var hold_t := 0.0
var sway_t := 0.0
var fly_t := 0.0
var show_t := 0.0
var cpu_t := 0.0
var cpu_goal := Vector2.ZERO
var last_shot: Dictionary = {}
var prev_shot: Dictionary = {}   # the arrow before: fades out while the next one flies
var dragging := false
## Skull mode (owner 2026-12-02): night over the range, a skull target, a torch on the flag
## pole whose flame streams downwind. Loaded, never preloaded (older apps lack voodoo.gd).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var voodoo_on := false
const NIGHT := Color(0.3, 0.33, 0.58)
## Skull-mode extras (owner 2026-12-02): ravens on the board fly off when an arrow lands near,
## fog over the grass (thicker on Hard), tombstones and bones on the range, a bone bow for the
## computer, a bullseye flashes the skull's eyes red (bell), hits spit embers, a miss lets a
## will-o'-wisp loose, sudden death turns the moon to blood with lightning.
const RAVEN_HOMES := [Vector2(-0.95, -1.22), Vector2(0.15, -1.24), Vector2(1.0, -1.22)]  # target units
const TOMBS := [Vector2(700, 578), Vector2(762, 600), Vector2(1012, 592), Vector2(1082, 622), Vector2(612, 650), Vector2(1160, 668)]
const BONES := [Vector2(866, 640), Vector2(890, 722), Vector2(858, 820)]  # along the centre line (blank px)
var ravens: Array = [-1.0, -1.0, -1.0]  # per raven: -1 perched, else seconds since it took off
var wisps: Array = []                   # {p: Vector2 world, t: float}
var bull_t := -1.0
var light_t := 0.0
var title_a := 0.0     # the title over the range: fades out when play starts, back in at the end
var end_t := 0.0       # time since the match ended (title back, then the result card)
var end_word := ""
var end_card: PanelContainer
var end_score: Label

var end_dialog: Control
var pass_cover: Control
var pass_label: Label
var panel_box := StyleBoxFlat.new()
## Visual pass (2026-12-14): display font, effects clock, wood chips / confetti, screen shake.
var font_big: Font
var fx_t := 0.0
var reduced := false
var chips: Array = []      # world space: {p, v, t, c}
var confetti: Array = []   # screen space: {p, v, t, c, r}
var shake := 0.0
var flash_t := -1.0        # hit flash at the arrow (world)

func _ready() -> void:
	preload("res://scripts/games/archery/archery_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = ArcheryEngine.new()
	voodoo_on = Voodoo != null and Voodoo.is_on()
	reduced = Fx.reduced()
	font_big = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	# Glass HUD panels with a thin gold edge (was flat grey, Color(0.25, 0.27, 0.33), radius 16).
	panel_box.bg_color = Color(0.05, 0.07, 0.12, 0.72)
	panel_box.set_corner_radius_all(20)
	panel_box.set_border_width_all(2)
	panel_box.border_color = Color(GOLD_C, 0.55)
	panel_box.shadow_color = Color(0, 0, 0, 0.35)
	panel_box.shadow_size = 10
	panel_box.shadow_offset = Vector2(0, 4)
	_build_ui()
	engine.reset()
	_music()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	resized.connect(queue_redraw)

	# The bow and the aim hint, over the range and under every button.
	bow_view = Control.new()
	bow_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bow_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bow_view.draw.connect(_draw_bow)
	add_child(bow_view)
	bow_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Two bare bars, 96 px tap area (48 dp). (Was a round glass button: a box, STANDARDS §19f.)
	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.size = Vector2(96, 96)
	pause_btn.position = Vector2(16, 18)
	for st in ["normal", "hover", "pressed", "focus"]:
		pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	pause_btn.draw.connect(_draw_pause)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)

	# Result card (owner 2026-12-02): small, bottom corner, slides in; the big word is drawn
	# at the top of the screen. (Was a full-screen UI.build_dialog.)
	end_card = PanelContainer.new()
	var cb: StyleBoxFlat = panel_box.duplicate()
	cb.bg_color = Color(0.05, 0.07, 0.12, 0.85)
	cb.set_corner_radius_all(26)
	cb.set_content_margin_all(22)
	end_card.add_theme_stylebox_override("panel", cb)
	end_card.visible = false
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 10)
	end_card.add_child(ev)
	end_score = Label.new()
	end_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_score.add_theme_font_size_override("font_size", 30)
	end_score.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	end_score.add_theme_constant_override("outline_size", 6)
	ev.add_child(end_score)
	for b in [[tr("▶ Play Again"), _restart, HomeKit.GO], [tr("🏠 Home"), _go_home, HomeKit.BUTTON]]:
		var btn: Button = HomeKit.neon_button(b[0], b[2], 28, 96)
		btn.custom_minimum_size.x = 250
		if b[2] == HomeKit.BUTTON:   # §19f: only Play Again keeps a box
			HomeKit.bare_button(btn, HomeKit.BUTTON)
			btn.add_theme_color_override("font_color", Color.WHITE)
		btn.pressed.connect(b[1])
		ev.add_child(btn)
	add_child(end_card)
	end_dialog = end_card

	# Pass-and-play cover: opaque so the next player can't see the last aim.
	pass_cover = ColorRect.new()
	pass_cover.color = Color("101827")  # (was 23304a; the player's colour glows behind the name now)
	pass_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	pass_cover.draw.connect(_draw_pass_cover)
	pass_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	pass_cover.visible = false
	var pc := CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pass_cover.add_child(pc)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 24)
	pc.add_child(pv)
	pass_label = Label.new()
	pass_label.add_theme_font_size_override("font_size", 44)
	pass_label.add_theme_font_override("font", font_big)
	pass_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	pass_label.add_theme_constant_override("outline_size", 10)
	pass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pass_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pass_label.custom_minimum_size.x = 560
	pv.add_child(pass_label)
	var ready_btn: Button = HomeKit.neon_button(tr("I'm ready"), HomeKit.GO, 34, 110)
	ready_btn.custom_minimum_size.x = 360
	ready_btn.pressed.connect(_on_ready)
	pv.add_child(ready_btn)
	add_child(pass_cover)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	# "key" = what PLAY remembers and the carousel doors start (archery_carousel.gd).
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "key": ["easy", "normal", "hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "🎲 Bingo", "key": "bingo", "sub": "Fill a line on your card", "row": "cpu", "color": HomeKit.GOLD,"action": _new_game.bind(1, "bingo")})
	modes.append({"text": "⏱ Rush", "key": "rush", "sub": "60 seconds, every hit counts", "row": "cpu", "color": HomeKit.CYAN, "action": _new_game.bind(0, "rush")})
	modes.append({"text": "👥 2 Players", "key": "2p", "sub": "Pass the phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		# Owner's range picture behind a compact menu, the cut-out title as the logo.
		"art": "res://games/archery/blank.jpg",
		# Carousel standard since 2026-12-14 (archery_carousel.gd; owner: "sleek, lean, easy to understand").
		# Was the own Landing (owner 2026-12-02, reference styles/5.jpg): dusk range, gold rail, spirit arrow:
		# "landing": "archery", "landing_style": ArcheryMenu, "compact": true,
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title": " ",
		"options_title": "Archery Master",   # the name of its own section in ⚙ Options
		"logo_height": 230,
		"help": HELP,
		"info": info,
		"play_look": "target", "play_color": Color("d8432f"),  # STANDARDS §9.8a
		"accent": GOLD_C,  # (was P_COLORS[0]: the menus' gold now)
		"solo_heading": "vs Computer",
		"subtitle": "Read the wind. Hit the gold.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# (Was "Wins" / "Games won against the computer, at any level." until 2026-12-05.)
		"board": "Best score",
		"board_note": "Best Rush score: points in 60 seconds.",
		"options": _add_bow_options,
	})
	add_child(home)
	if info:
		add_child(info)
		# Our own result word: no shared one on top (GameInfo >= 0.48; a no-op before).
		info.set("show_word", false)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- flow ----------

func _new_game(level: int, p_mode: String = "duel") -> void:
	cpu_level = level
	game_mode = p_mode
	_restart()

func _restart() -> void:
	SaveUtil.delete(SAVE_PATH)
	_load_bow()
	engine.reset(0, game_mode)
	_begin_match()

## Fresh or resumed: the match's screen state from the engine's.
func _begin_match() -> void:
	show_time = RUSH_SHOW if game_mode == "rush" else SHOW_TIME
	chips.clear()
	confetti.clear()
	shake = 0.0
	flash_t = -1.0
	gold_t = -1.0
	# Play starts over the same range picture: the title fades off it (from the Landing and
	# from the end screen alike).
	title_a = 1.0 if (state == "idle" or state == "end") and not started else 0.0
	started = true
	result_recorded = false
	end_dialog.visible = false
	end_t = 0.0
	last_shot = {}
	prev_shot = {}
	shown_score = engine.score.duplicate()
	bow_out = 1.0
	pause_btn.visible = true
	_begin_turn()

# ---------- save / resume (N5: leaving play saves; 2026-12-14) ----------

## The match is kept while it can go on. The arrow in flight is not kept: its points already
## count, so a resumed match starts at the next shooter's turn.
func _save_game() -> void:
	if not started:
		return
	if engine.over or state == "end":
		SaveUtil.delete(SAVE_PATH)
		return
	SaveUtil.write(SAVE_PATH, {"level": cpu_level, "engine": engine.to_dict()})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	var e: Dictionary = d.get("engine", {})
	var md := str(e.get("mode", "duel"))
	var lv := int(d.get("level", 1))
	var nm: String = tr("Rush") if md == "rush" else (tr("Bingo") if md == "bingo" else (tr("2 Players") if lv < 0 else tr(LEVELS[clampi(lv, 0, 2)])))
	if md == "rush":
		return nm + " · " + tr("%d s left") % int(ceil(maxf(0.0, RUSH_TIME - float(e.get("rush_time", 0.0)))))
	var sh: Array = e.get("shots", [[], []])
	var who := clampi(int(e.get("turn", 0)), 0, 1)
	var per: int = ArcheryEngine.BINGO_ARROWS if md == "bingo" else ArcheryEngine.ARROWS + int(e.get("sudden_round", 0))
	return nm + " · " + tr("Arrow %d / %d") % [mini((sh[who] as Array).size() + 1, per), per] if sh.size() == 2 else nm

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d.get("engine", {})):
		_new_game(1)
		return
	cpu_level = clampi(int(d.get("level", 1)), -1, 2)
	game_mode = engine.mode
	_load_bow()
	_begin_match()

## hub.py contact-sheet: a Normal duel two arrows in, for the pause shot.
func review_play() -> void:
	for m in home._solo:
		if str(m.get("key", "")) == "normal":
			home.start_mode(m)
	title_a = 0.0
	for i in 400:
		if engine.shots[0].size() + engine.shots[1].size() >= 2 and state == "idle":
			break
		if state == "idle":
			_fire(Vector2(0.15, -0.1))
		_process(0.05)

## Review: a subscriber with gold feathers, two arrows into a match.
func review_feathers() -> void:
	HomeKit.access_test = 1
	_pick_feather(1)
	review_play()

func _music() -> void:
	var m = get_node_or_null("/root/Music")
	if m != null and m.has_method("play"):
		m.play("calm", self, 0, 1.5)

func _name_of(p: int) -> String:
	if cpu_level >= 0:
		return tr("YOU") if p == 0 else tr("BOT")
	return tr("P1") if p == 0 else tr("P2")

func _begin_turn() -> void:
	if voodoo_on and randf() < 0.15:
		SoundLib.play(self, "wolf/howl_short", -14.0)
	dragging = false
	hold_t = 0.0
	if cpu_level >= 0 and engine.turn == 1:
		state = "cpu"
		cpu_t = 0.0
		cpu_goal = engine.cpu_aim(cpu_level)
		aim = Vector2(engine.rng.randf_range(-0.5, 0.5), 0.9)
	elif cpu_level < 0 and (engine.shots[0].size() + engine.shots[1].size()) > 0:
		state = "pass"
		pass_label.text = tr("Pass the phone to %s") % _name_of(engine.turn)
		pass_label.add_theme_color_override("font_color", P_COLORS[engine.turn].lerp(Color.WHITE, 0.25))
		pass_cover.visible = true
		pass_cover.queue_redraw()
	else:
		_start_aiming()

func _start_aiming() -> void:
	state = "idle"
	aim = Vector2(engine.rng.randf_range(-0.35, 0.35), engine.rng.randf_range(0.35, 0.6))

func _on_ready() -> void:
	pass_cover.visible = false
	pass_label.remove_theme_color_override("font_color")
	_start_aiming()

func _fire(at: Vector2) -> void:
	prev_shot = last_shot
	# The shooter's bow eases the wind (the computer shoots plain Oak).
	engine.wind_k = 1.0 if _cpu_turn() else float(BOWS[bow]["wind"])
	var d: int = engine.dist
	last_shot = engine.shoot(at, engine.rush_time + FLY_TIME if game_mode == "rush" else -1.0)
	last_shot["aim"] = at
	last_shot["dist"] = d
	if bool(last_shot.get("gold", false)) and not _cpu_turn_of(int(last_shot["player"])):
		_count("Golds")
		if info:
			info.high("Best gold streak", int(last_shot["streak"]))
	state = "fly"
	fly_t = 0.0
	SoundLib.play(self, "sword/swing_dagger", -4.0)

func _process(delta: float) -> void:
	_fx_step(minf(delta, 0.05))
	if state == "end":
		_end_step(delta)
		return
	if not started:
		return
	delta = minf(delta, 0.05)
	title_a = maxf(0.0, title_a - delta * 1.6)
	if voodoo_on:
		_dark_step(delta)
	sway_t += delta
	if gold_t >= 0.0:
		gold_t += delta
		if gold_t > 1.4:
			gold_t = -1.0
	if game_mode == "rush" and state != "pass" and state != "cpu":
		engine.rush_tick(delta)
		if engine.rush_time >= RUSH_TIME and (state == "idle" or state == "draw"):
			engine.finish_rush()
			dragging = false
			_game_over()
			return
	match state:
		"draw":
			hold_t += delta
		"fly":
			fly_t += delta
			if fly_t >= FLY_TIME:
				state = "show"
				show_t = 0.0
				if voodoo_on:
					_on_dark_hit()
				if bool(last_shot.get("gold", false)) or bool(last_shot.get("bonus", false)):
					gold_t = 0.0
					if not voodoo_on:   # Skull mode rings its own bell on a bullseye
						SoundLib.play(self, "impact/bell_heavy", -10.0)
				if int(last_shot["pts"]) > 0:
					SoundLib.play(self, "impact/wood_medium")
				else:
					SoundLib.play(self, "impact/soft_medium")
				_hit_fx()
		"show":
			show_t += delta
			if show_t >= show_time:
				if game_mode == "rush" and engine.rush_time >= RUSH_TIME:
					engine.finish_rush()
				if engine.over:
					_game_over()
				else:
					_begin_turn()
		"cpu":
			cpu_t += delta
			# Think for a moment, then steady the crosshair onto its goal and release.
			var k := clampf((cpu_t - 0.8) / 1.0, 0.0, 1.0)
			aim = aim.lerp(cpu_goal, minf(1.0, delta * 5.0 * k))
			if cpu_t >= 2.0:
				_fire(cpu_goal)
	queue_redraw()

func _game_over() -> void:
	SaveUtil.delete(SAVE_PATH)
	result_recorded = true
	started = false
	pause_btn.visible = false   # the result card has the ways on
	state = "end"
	end_t = 0.0
	dragging = false
	var w: int = engine.winner
	var msg: String
	if game_mode == "rush":
		_rush_over()
		return
	if game_mode == "bingo" and w >= 0 and w < 2 and not engine.bingo_line.is_empty():
		end_word = tr("BINGO!") if w == 0 else tr("BOT BINGO!")
		if info:
			info.result("win" if w == 0 else "loss")
			_drop_party()
			if w == 0:
				info.add("Bingo wins")
		end_score.text = tr("Marks %d : %d") % [engine.score[0], engine.score[1]]
		end_card.visible = false
		_end_fx(w == 0)
		return
	if w == 2:
		end_word = tr("DRAW!")
	elif cpu_level >= 0 and w == 1:
		end_word = tr("BOT WINS")
	elif cpu_level >= 0:
		end_word = tr(WIN_WORDS[randi() % WIN_WORDS.size()])
	else:
		end_word = tr("%s WINS!") % _name_of(w)
	var total: int = engine.score[0]
	if cpu_level >= 0:
		if w == 0:
			msg = tr("You win!")
		elif w == 1:
			msg = tr("The computer wins!")
		else:
			msg = tr("It's a draw!")
		if info:
			info.result("win" if w == 0 else ("loss" if w == 1 else "draw"))
			# The shared victory show (banner, rays, confetti) would stack on our result word and
			# card (owner 2026-12-02): take it straight back off. Guarded: older GameInfo copies.
			var party = info.get("_party")
			if party is Node:
				party.queue_free()
				info.set("_party", null)
			info.high("Best match score", total)
			if w == 0:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			msg += "\n" + info.summary(["Wins", "Losses", "Draws"])
	else:
		if w == 2:
			msg = tr("It's a draw!")
		else:
			msg = tr("%s wins!") % _name_of(w)
		if info:
			info.add("2-player games")
			# No info.celebrate() here: the result word + card are enough (owner 2026-12-02).
	# The card shows the score and the tally; the result itself is the big word at the top.
	var tally: String = msg.get_slice("\n", 1) if "\n" in msg else ""
	var lead := tr("Marks %d : %d") % [engine.score[0], engine.score[1]] if game_mode == "bingo" else "%d : %d" % [engine.score[0], engine.score[1]]
	end_score.text = lead + ("\n" + tally if tally != "" else "")
	end_card.visible = false  # _end_step slides it in once the title is back
	_end_fx(w == 0 or (cpu_level < 0 and w == 1))

## Rush over: the score is the result; it goes on the 🏆 board as "Best score".
func _rush_over() -> void:
	var total: int = engine.score[0]
	var best := false
	if info:
		best = info.high("Best score", total)
		info.add("Rush runs")
	end_word = tr("NEW BEST!") if best else tr("TIME!")
	end_score.text = tr("%d points") % total + "\n" + tr("Arrows %d · Bonus hits %d") % [engine.shots[0].size(), engine.bonus_hits]
	end_card.visible = false
	_end_fx(best or total > 0)

## The result's sound, and confetti from the top on a win (screen space; none with Reduce effects).
func _end_fx(won: bool) -> void:
	SoundLib.play(self, "jingles/win_victory" if won else "jingles/lose_failed", -6.0, "results")
	if not won or reduced:
		return
	var cols := [GOLD_C, P_COLORS[0], P_COLORS[1], Color("7ee06a"), Color.WHITE]
	for i in 70:
		confetti.append({"p": Vector2(randf() * size.x, -randf() * size.y * 0.4), "v": Vector2(randf_range(-60, 60), randf_range(160, 320)),
			"t": randf() * TAU, "c": cols[i % cols.size()], "r": randf_range(6.0, 11.0)})

# ---------- effects (visual pass 2026-12-14; looks only, never the scoring) ----------

## Wood chips (or a puff of grass on a miss), a short shake and a flash where the arrow lands.
func _hit_fx() -> void:
	var r := _target_r()
	var at: Vector2 = _tc() + (last_shot["pos"] as Vector2) * r
	var pts := int(last_shot["pts"])
	flash_t = 0.0
	if reduced:
		return
	shake = 9.0 if pts >= ArcheryEngine.GOLD else (5.0 if pts > 0 else 2.5)
	var cols: Array = [Color("e8d2a6"), Color("a8693f"), Color("6b3a20")] if pts > 0 else [Color("8fcf5a"), Color("5c9a3a"), Color("c8e6a0")]
	if voodoo_on and pts > 0:
		cols = [Color(1.0, 0.6, 0.2), Color(0.85, 0.78, 0.66), Color(0.5, 0.1, 0.1)]
	for i in 14:
		var a := randf() * TAU
		chips.append({"p": at, "v": Vector2(cos(a), sin(a) - 0.6) * r * randf_range(0.6, 1.8), "t": 0.0, "c": cols[i % cols.size()], "s": r * randf_range(0.025, 0.05)})

func _fx_step(delta: float) -> void:
	fx_t += delta
	# Loosed: the string snaps, then the bow drops away; back up once the camera is home again.
	var away := state == "show" or state == "pass" or state == "end" or (state == "fly" and fly_t > 0.07)
	bow_out = move_toward(bow_out, 1.0 if away else 0.0, delta / (0.3 if away else 0.35))
	if bow_view:
		bow_view.queue_redraw()
	if state != "fly":
		shown_score = engine.score.duplicate()
	shake = maxf(0.0, shake - delta * 40.0)
	if flash_t >= 0.0:
		flash_t += delta
		if flash_t > 0.5:
			flash_t = -1.0
	if not chips.is_empty():
		var g := _target_r() * 3.5
		for c in chips:
			c["t"] = float(c["t"]) + delta
			c["v"] = (c["v"] as Vector2) + Vector2(0, g * delta)
			c["p"] = (c["p"] as Vector2) + (c["v"] as Vector2) * delta
		chips = chips.filter(func(c): return float(c["t"]) < 0.8)
	if not confetti.is_empty():
		for c in confetti:
			c["t"] = float(c["t"]) + delta * 6.0
			c["p"] = (c["p"] as Vector2) + ((c["v"] as Vector2) + Vector2(sin(float(c["t"])) * 50.0, 0)) * delta
		confetti = confetti.filter(func(c): return (c["p"] as Vector2).y < size.y + 20.0)
		if state == "end":
			queue_redraw()

func _draw_chips() -> void:
	for c in chips:
		var a := 1.0 - float(c["t"]) / 0.8
		var sz: float = c["s"]
		draw_rect(Rect2((c["p"] as Vector2) - Vector2(sz, sz) * 0.5, Vector2(sz, sz * 0.6)), Color(c["c"], a))
	if flash_t >= 0.0 and not last_shot.is_empty():
		var r := _target_r()
		var at: Vector2 = _tc() + (last_shot["pos"] as Vector2) * r
		var fr := r * (0.15 + flash_t * 0.9)
		var gold := int(last_shot["pts"]) >= ArcheryEngine.GOLD
		draw_texture_rect(Fx.glow(), Rect2(at - Vector2(fr, fr), Vector2(fr, fr) * 2.0), false,
			Color(1.0, 0.85, 0.4, (0.9 if gold else 0.55) * (1.0 - flash_t / 0.5)))

func _draw_confetti() -> void:
	for c in confetti:
		var t := float(c["t"])
		var r: float = c["r"]
		var w := absf(cos(t)) * r
		draw_rect(Rect2((c["p"] as Vector2) - Vector2(w * 0.5, r * 0.3), Vector2(maxf(w, 1.5), r * 0.6)), c["c"])

## Clouds and birds over the range picture (world space: the camera pushes past them on a shot).
func _draw_sky_life() -> void:
	var k := _art_k()
	var band := Rect2(_art_o(), Vector2(TEX_BLANK.get_size().x * k, BLANK_GRASS_Y * 0.72 * k))
	var t := 0.0 if reduced else fx_t
	Fx.clouds(self, band, t, engine.wind * 6.0, voodoo_on)
	if not reduced:
		Fx.birds(self, band, t, voodoo_on)

## The player's colour glowing behind "Pass the phone to P2".
func _draw_pass_cover() -> void:
	var s := pass_cover.size
	var col: Color = P_COLORS[engine.turn]
	var r := minf(s.x, s.y) * 0.7
	pass_cover.draw_texture_rect(Fx.glow(), Rect2(s * 0.5 - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, 0.35))
	Fx.vignette_over(pass_cover, s, 0.8)

func _drop_party() -> void:
	# The shared victory show would stack on our result word and card (owner 2026-12-02).
	var party = info.get("_party")
	if party is Node:
		party.queue_free()
		info.set("_party", null)

func _cpu_turn() -> bool:
	return _cpu_turn_of(engine.turn)

func _cpu_turn_of(p: int) -> bool:
	return cpu_level >= 0 and game_mode != "rush" and p == 1

func _count(key: String) -> void:
	if info:
		info.add(key)

# ---------- bows ----------

func _bow_unlocked(i: int) -> bool:
	var need: Array = BOWS[i]["need"]
	if str(need[0]) == "":
		return true
	if info == null or not info.has_method("get_stat"):
		return false
	return int(info.get_stat(str(need[0]), 0)) >= int(need[1])

func _load_bow() -> void:
	bow = 0
	feather = 0
	var f := FileAccess.open(BOW_FILE, FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			bow = clampi(int(d.get("bow", 0)), 0, BOWS.size() - 1)
			feather = clampi(int(d.get("feather", 0)), 0, FEATHERS.size() - 1)
	if not _bow_unlocked(bow):
		bow = 0
	_wear_feather()

func _wear_feather() -> void:
	feather_col = FEATHERS[feather] if HomeKit.full_access() else FEATHERS[0]

## The colour of player p's arrows. Passing the phone, both keep the colours of the score bar.
func _arrow_col(p: int) -> Color:
	return feather_col if p == 0 and cpu_level >= 0 or p == 0 and game_mode == "rush" else P_COLORS[p]

func _pick_feather(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer()
		return
	feather = i
	_wear_feather()
	_save_bow()
	queue_redraw()

func _save_bow() -> void:
	var f := FileAccess.open(BOW_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"bow": bow, "feather": feather}))

## ⚙ Options: the bow picker. Locked bows say how to earn them.
func _add_bow_options(body: VBoxContainer) -> void:
	_load_bow()
	_bow_btns.clear()
	body.add_child(home._section(tr("🏹 Bow")))
	for i in BOWS.size():
		var b: Dictionary = BOWS[i]
		var open := _bow_unlocked(i)
		var txt := "%s %s" % [b["icon"], tr(str(b["name"]))]
		if i == bow:
			txt = "✔ " + txt
		var btn: Button = HomeKit.neon_button(txt, HomeKit.GO if i == bow else HomeKit.BUTTON, 24, 60)
		HomeKit.bare_button(btn, HomeKit.GO if i == bow else HomeKit.BUTTON, i == bow)   # §19f
		btn.disabled = not open
		btn.pressed.connect(_pick_bow.bind(i))
		btn.set_meta("bow", i)
		_bow_btns.append(btn)
		body.add_child(btn)
		var perks: Array = []
		if float(b["sway"]) < 1.0:
			perks.append(tr("steadier aim (%d%% less shake)") % int(round((1.0 - float(b["sway"])) * 100.0)))
		if float(b["wind"]) < 1.0:
			perks.append(tr("cuts the wind (%d%% less drift)") % int(round((1.0 - float(b["wind"])) * 100.0)))
		var line := ", ".join(perks) if not perks.is_empty() else tr("No bonus: pure skill.")
		if not open:
			line = "🔒 " + tr(str(b["how"])) + " " + line
		body.add_child(HomeKit.label(line, 21, Color(0.75, 0.8, 0.9), true))
	_add_feather_options(body)

## Five feathers to tap, no frames (§19f). On an app with no subscription to offer, only subscribers see them.
func _add_feather_options(body: VBoxContainer) -> void:
	if not HomeKit.full_access() and not HomeKit.can_offer():
		return
	body.add_child(home._section(tr("Arrow feathers")))
	var row := HBoxContainer.new()
	row.name = "Feathers"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	body.add_child(row)
	for i in FEATHERS.size():
		var b := Feather.new(self, i)
		b.name = "Feather%d" % i
		b.pressed.connect(_pick_feather.bind(i))
		row.add_child(b)
	if not HomeKit.full_access():
		body.add_child(HomeKit.label(tr("★ Subscribers choose the colour."), 21, Color(0.75, 0.8, 0.9), true))

## One feather colour in Options: an arrow's tail, underlined when worn, with a small lock when it isn't yours.
class Feather extends Button:
	var g
	var i := 0

	func _init(p_g, p_i: int) -> void:
		g = p_g
		i = p_i
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(96, 104)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	var _t := 0.0
	func _process(delta: float) -> void:   # a purchase or a pick elsewhere shows within a blink
		_t += delta
		if _t > 0.25 and is_visible_in_tree():
			_t = 0.0
			queue_redraw()

	func _draw() -> void:
		var full: bool = g.HomeKit.full_access()
		var open := i == 0 or full
		var worn: bool = i == (g.feather if full else 0)
		var col: Color = g.FEATHERS[i]
		if not open and not is_hovered():
			col = Color(col, 0.6)
		var c := size * 0.5 + Vector2(0, -6)
		draw_line(c + Vector2(-26, 26), c + Vector2(20, -20), Color("8a5236"), 6.0)
		for k in 3:
			var at := c + Vector2(20, -20) - Vector2(13, -13) * k
			draw_line(at, at + Vector2(0, -20), col, 8.0)
			draw_line(at, at + Vector2(20, 0), col, 8.0)
		if worn:
			draw_rect(Rect2(size.x * 0.5 - 28, size.y - 12, 56, 6), g.HomeKit.GO)
		elif not open:
			var l := Vector2(size.x * 0.5 - 24, size.y - 26)
			draw_arc(l + Vector2(0, -2), 6.0, PI, TAU, 10, Color(1, 1, 1, 0.9), 3.0)
			draw_rect(Rect2(l + Vector2(-9, -2), Vector2(18, 14)), Color(1, 1, 1, 0.9))

var _bow_btns: Array = []

func _pick_bow(i: int) -> void:
	if not _bow_unlocked(i):
		return
	bow = i
	_save_bow()
	for btn in _bow_btns:
		if is_instance_valid(btn):
			var j: int = btn.get_meta("bow")
			var b: Dictionary = BOWS[j]
			HomeKit.bare_button(btn, HomeKit.GO if j == bow else HomeKit.BUTTON, j == bow)
			btn.text = ("✔ " if j == bow else "") + "%s %s" % [b["icon"], tr(str(b["name"]))]

## After the match: the camera is already back out on the range; the title fades in, then the
## result card slides in from the right edge.
func _end_step(delta: float) -> void:
	end_t += delta
	title_a = minf(1.0, title_a + delta * 1.4)
	if end_t > 0.7:
		if not end_card.visible:
			end_card.visible = true
			end_card.reset_size()
		var k := clampf((end_t - 0.7) / 0.35, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		var cs := end_card.get_combined_minimum_size()
		var to := Vector2(size.x - cs.x - 28, size.y - cs.y - 60)
		end_card.position = Vector2(lerpf(size.x + 10, to.x, k), to.y)
	queue_redraw()

# ---------- input (mouse only: phones also send emulated mouse for touches) ----------

## Target radius in world units: small and far away, like standing at the shooting line.
func _target_r() -> float:
	return BLANK_R * _art_k()

## The range picture covers the screen (cropped, centred): its scale and top-left corner.
func _art_k() -> float:
	var ts := TEX_BLANK.get_size()
	return maxf(size.x / ts.x, size.y / ts.y)

func _art_o() -> Vector2:
	return (size - TEX_BLANK.get_size() * _art_k()) / 2.0

func _art_pt(p: Vector2) -> Vector2:
	return _art_o() + p * _art_k()

## Aim sensitivity: a drag of this many pixels moves the aim one target radius.
func _aim_r() -> float:
	return minf(size.x * 0.40, size.y * 0.27)

func _on_input(event: InputEvent) -> void:
	if not started:
		return
	var human: bool = state == "idle" or state == "draw"
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and human:
			dragging = true
			state = "draw"
			hold_t = 0.0
			SoundLib.play(self, "rpg/creak", -10.0)
		elif not event.pressed and dragging and state == "draw":
			dragging = false
			_fire(_shown_aim())
	elif event is InputEventMouseMotion and dragging and state == "draw":
		aim += event.relative / _aim_r()
		aim = aim.limit_length(1.6)

func _sway() -> Vector2:
	var lv := _lv()
	var amp := minf(0.04 + 0.025 * hold_t, 0.22) * float(SWAY_K[lv]) * float(BOWS[bow]["sway"])
	var sp := 0.8 + 0.25 * lv  # harder = quicker shake too
	return Vector2(sin(sway_t * 1.9 * sp), cos(sway_t * 2.6 * sp + 1.0)) * amp

## Difficulty index for the aim look: Easy 0, Normal 1, Hard 2; two players play Normal.
func _lv() -> int:
	return cpu_level if cpu_level >= 0 else 1

func _shown_aim() -> Vector2:
	if state == "cpu":
		return aim + Vector2(sin(sway_t * 1.9), cos(sway_t * 2.6)) * 0.03
	return aim + _sway()

# ---------- drawing ----------

func _horizon() -> float:
	return _art_pt(Vector2(0, BLANK_GRASS_Y)).y

func _tc() -> Vector2:
	return _art_pt(BLANK_C)

## The bow (screen space) is held low on the right, clear of the target, and points at the crosshair.
func _bow_w() -> float:   # a portrait-like slice on wide screens
	return minf(size.x, size.y * 0.75)

func _bow_h() -> float:
	return minf(size.y * 0.56, _bow_w() * 1.02)

func _bow_grip() -> Vector2:
	return Vector2(size.x * 0.5 + _bow_w() * 0.31, size.y * 0.735)

## Turn of the bow: 0 = the arrow points straight left.
func _bow_turn() -> float:
	var to := _to_screen(_tc() + aim * _target_r()) - _bow_grip()
	return clampf(Vector2(-to.x, -to.y).angle(), 0.35, 1.1)

func _bow_pull() -> float:   # design pixels of the bow picture
	return 120.0 * smoothstep(0.0, 0.7, hold_t) if state == "draw" else (120.0 * smoothstep(0.9, 1.7, cpu_t) if state == "cpu" else 0.0)

## Where a released arrow starts: the tip of the nocked arrow.
func _nock_tip() -> Vector2:
	return _bow_grip() - Vector2(130, 0).rotated(0.75) * (_bow_h() / BOW_PX)

func _fly_k() -> float:
	return clampf(fly_t / FLY_TIME, 0.0, 1.0)

## Arrow position along its flight (world space). Heads for the aim point; the wind bends it
## sideways more and more the further it flies (ends exactly on the scored hit), with a small lob.
func _fly_pos(t: float) -> Vector2:
	var c := _tc()
	var r := _target_r()
	var aim_pt: Vector2 = c + (last_shot["aim"] as Vector2) * r
	var hit: Vector2 = c + (last_shot["pos"] as Vector2) * r
	var e := 1.0 - (1.0 - t) * (1.0 - t)
	return _nock_tip().lerp(aim_pt, e) + (hit - aim_pt) * t * t - Vector2(0, sin(t * PI) * size.y * 0.015)  # flat flight (owner 2026-12-02; was 0.06)

## Camera: [zoom, focus (world), anchor (screen)]: world point `focus` is drawn at `anchor`.
## Aiming = whole range from the shooting line. Flight = rides along with the arrow and pushes
## in; "show" holds on the hit, then eases back out.
## At rest the camera sits closer at short range (ZOOM_DIST, about the target): the shot's
## zoom blends in from there and eases back out to the next arrow's distance. As [zoom,
## focus, anchor] with focus = 0, anchor = the offset (screen = offset + world * zoom).
func _cam() -> Array:
	var c := _tc()
	var z0: float = ZOOM_DIST.get(engine.dist, 1.0) if started or state == "end" else 1.0
	if state == "end":
		z0 = 1.0
	var rest := [z0, Vector2.ZERO, c - c * z0]
	if last_shot.is_empty() or (state != "fly" and state != "show"):
		return rest
	var hit: Vector2 = c + (last_shot["pos"] as Vector2) * _target_r()
	var mid := Vector2(size.x * 0.5, size.y * 0.5)
	var shot_cam: Array
	var e: float
	if state == "fly":
		var t := _fly_k()
		e = t * t * (3.0 - 2.0 * t)
		shot_cam = [lerpf(1.0, ZOOM_MAX, e), _fly_pos(t), _nock_tip().lerp(mid, e)]
		var zs: float = ZOOM_DIST.get(int(last_shot.get("dist", 30)), 1.0)
		rest = [zs, Vector2.ZERO, c - c * zs]
	else:
		e = clampf((show_time - show_t) / minf(0.45, show_time * 0.6), 0.0, 1.0)
		e = e * e * (3.0 - 2.0 * e)
		shot_cam = [lerpf(1.0, ZOOM_MAX, e), hit, hit.lerp(mid, e)]
	# Blend rest -> shot by e (both as offset + zoom).
	var zs2: float = shot_cam[0]
	var os2: Vector2 = (shot_cam[2] as Vector2) - (shot_cam[1] as Vector2) * zs2
	var z := lerpf(float(rest[0]), zs2, e)
	return [z, Vector2.ZERO, (rest[2] as Vector2).lerp(os2, e)]

func _to_screen(p: Vector2) -> Vector2:
	var cam := _cam()
	return (cam[2] as Vector2) + (p - (cam[1] as Vector2)) * float(cam[0])

func _draw() -> void:
	var w := size.x
	var h := size.y
	var horizon := _horizon()
	# Sky (screen space).
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("19c5f5"), Color("19c5f5"), Color("d6fbff"), Color("d6fbff")]))
	# Everything else lives in the world and follows the camera.
	var cam := _cam()
	var z: float = cam[0]
	var sh := Vector2(sin(fx_t * 61.0), cos(fx_t * 47.0)) * shake
	draw_set_transform((cam[2] as Vector2) - (cam[1] as Vector2) * z + sh, 0.0, Vector2(z, z))
	# The owner's range, then the close-up target fading in as the camera pushes in (lined up
	# so its rings sit exactly on the range's target). The code-drawn mountains, trees, grass
	# and lines this replaced: _tree() and _draw_target(), kept below.
	var tint := NIGHT if voodoo_on else Color.WHITE
	draw_texture_rect(TEX_BLANK, Rect2(_art_o(), TEX_BLANK.get_size() * _art_k()), false, tint)
	if voodoo_on:
		_draw_night_sky()
	_draw_sky_life()
	var ca := clampf((z - 1.6) / 1.2, 0.0, 1.0)
	if ca > 0.0:
		# (Owner 2026-12-02: a blue box showed round the close-up when zoomed in: the picture is
		# smaller than the zoomed screen, so the range's flat sky showed past it.) A copy of the
		# close-up that covers the whole screen goes under it first.
		# Same target point on screen, scaled up only as far as needed to cover it.
		var tk := _target_r() / TARGET_R
		var cts := TEX_TARGET.get_size()
		var at := _to_screen(_tc())
		var sk := tk * z
		var need := maxf(maxf(at.x / TARGET_C.x, (w - at.x) / (cts.x - TARGET_C.x)),
			maxf(at.y / TARGET_C.y, (h - at.y) / (cts.y - TARGET_C.y)))
		# (Owner 2026-12-06: the box still showed. A negative-size draw_texture_rect isn't a mirror
		# in Godot, so the copies never appeared. Now drawn always, flipped through UVs.)
		if MIRROR_COVER and (need > sk or true) and w <= h:  # wide screens: feathered close-up below, no mirrored copies (owner 2026-12-08: a matrix of targets)
			# (Owner 2026-12-05: this scaled-up cover showed a hard border round the close-up, since
			# its scenery didn't line up with the picture on top.) Now mirrored copies all round the
			# close-up at the same scale: pixels match across every edge, so there is no seam.
			# Old cover, kept:
			# draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# draw_texture_rect(TEX_TARGET, Rect2(at - TARGET_C * need, cts * need), false, tint * Color(1, 1, 1, ca))
			# draw_set_transform((cam[2] as Vector2) - (cam[1] as Vector2) * z, 0.0, Vector2(z, z))
			var o := _tc() - TARGET_C * tk
			var s := cts * tk
			var ma := ca * ca * (3.0 - 2.0 * ca)
			for iy in range(-1, 2):
				for ix in range(-1, 2):
					if ix == 0 and iy == 0:
						continue
					# Old (negative size, drew nothing), kept:
					# var p := o + Vector2(s.x * (ix + absi(ix)), s.y * (iy + absi(iy)))
					# var sz := Vector2(-s.x if ix != 0 else s.x, -s.y if iy != 0 else s.y)
					# draw_texture_rect(TEX_TARGET, Rect2(p, sz), false, tint * Color(1, 1, 1, ma))
					var p := o + Vector2(s.x * ix, s.y * iy)
					var u0 := 1.0 if ix != 0 else 0.0
					var v0 := 1.0 if iy != 0 else 0.0
					var col := tint * Color(1, 1, 1, ma)
					draw_primitive(PackedVector2Array([p, p + Vector2(s.x, 0), p + s, p + Vector2(0, s.y)]),
						PackedColorArray([col, col, col, col]),
						PackedVector2Array([Vector2(u0, v0), Vector2(1.0 - u0, v0), Vector2(1.0 - u0, 1.0 - v0), Vector2(u0, 1.0 - v0)]),
						TEX_TARGET)
		if MIRROR_COVER and w <= h:
			draw_texture_rect(TEX_TARGET, Rect2(_tc() - TARGET_C * tk, TEX_TARGET.get_size() * tk), false, tint * Color(1, 1, 1, ca * ca * (3.0 - 2.0 * ca)))
		else:
			_draw_feathered(TEX_TARGET, Rect2(_tc() - TARGET_C * tk, TEX_TARGET.get_size() * tk), tint * Color(1, 1, 1, ca * ca * (3.0 - 2.0 * ca)))
	if voodoo_on:
		_draw_skull_target()
	if voodoo_on:
		_draw_graveyard()
		_draw_ravens()
	_draw_wind_streaks()
	if voodoo_on:
		_draw_torch()
	elif ca < 0.5:   # the range's flag doesn't belong in the close-up
		_draw_flag()
	if game_mode == "rush" and started:
		_draw_bonus_target()
	_draw_arrows()
	_draw_chips()
	if voodoo_on:
		_draw_dark_fx()
	_draw_crosshair()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Light and air over everything: the sun (Skull: a cold haze), pollen / fireflies, dark corners
	# that close in a little while you hold the bow drawn.
	Fx.sun(self, size, fx_t, voodoo_on)
	if not reduced:
		Fx.motes(self, size, fx_t, engine.wind * 6.0, voodoo_on)
	Fx.vignette_over(self, size, 0.45 + (0.3 * minf(hold_t, 1.0) if state == "draw" else 0.0))
	if voodoo_on and light_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.85, 1.0, light_t * 1.6))
	_draw_gold_burst()
	_draw_score_pop()
	if state != "end" and title_a < 0.35:
		_draw_hud()  # waits for the title to fade off first
	_draw_title()
	_draw_confetti()

## Rush: the small bonus target swinging on a rope above the board (worth BONUS_PTS). It is
## where it is now; an arrow takes about a second to get there, so lead it.
func _draw_bonus_target() -> void:
	var t: float = engine.rush_time
	if not ArcheryEngine.bonus_live(t):
		return
	var c := _tc()
	var r := _target_r()
	var b: Vector2 = c + ArcheryEngine.bonus_at(t) * r
	var br := ArcheryEngine.BONUS_R * r
	var appear := clampf((t - 10.0) / 0.6, 0.0, 1.0)
	var top := Vector2(c.x, c.y + (ArcheryEngine.BONUS_Y - ArcheryEngine.BONUS_SWING * 1.4) * r)
	draw_line(top, b, Color(0.25, 0.18, 0.1, 0.8 * appear), maxf(1.5, r * 0.03))
	var cols := [Color("f4efe4"), Color("2c3550"), Color("1fb6ea"), Color("ee5545"), Color("fdc650")]
	for i in 5:
		draw_circle(b, br * (1.0 - i * 0.2), Color(cols[i], appear))
	draw_arc(b, br, 0.0, TAU, 32, Color(0.1, 0.08, 0.06, appear), maxf(1.5, r * 0.025))
	var f := ThemeDB.fallback_font
	draw_string(f, b + Vector2(-br, -br - 6.0), "+%d" % ArcheryEngine.BONUS_PTS, HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, int(maxf(12.0, br * 0.55)), Color(1, 0.9, 0.4, appear))

## A gold (9-10) or a bonus hit: rays and a glow burst out from the hit (screen space).
func _draw_gold_burst() -> void:
	if gold_t < 0.0 or last_shot.is_empty():
		return
	var at := _to_screen(_tc() + (last_shot["pos"] as Vector2) * _target_r())
	var k := gold_t / 1.4
	var a := 1.0 - k
	var lines := PackedVector2Array()
	var n := 14
	for i in n:
		var ang := i * TAU / n + gold_t * 0.8
		var d := Vector2(cos(ang), sin(ang))
		lines.append(at + d * (40.0 + k * 220.0))
		lines.append(at + d * (90.0 + k * 330.0))
	draw_multiline(lines, Color(1.0, 0.85, 0.3, a), 6.0)

## Blocky flat tree: trunk with a branch, two-tone canopy blocks.
func _tree(foot: Vector2, s: float) -> void:
	var u := size.x * 0.12 * s
	var trunk := Color("9c5538")
	draw_rect(Rect2(foot.x - u * 0.12, foot.y - u * 1.0, u * 0.24, u * 1.0), trunk)
	draw_rect(Rect2(foot.x + u * 0.1, foot.y - u * 0.7, u * 0.3, u * 0.1), trunk)
	draw_rect(Rect2(foot.x + u * 0.3, foot.y - u * 0.95, u * 0.1, u * 0.3), trunk)
	draw_rect(Rect2(foot.x - u * 0.6, foot.y - u * 1.75, u * 1.2, u * 0.85), Color("2fb54a"))
	draw_rect(Rect2(foot.x - u * 0.75, foot.y - u * 1.35, u * 0.45, u * 0.4), Color("2fb54a"))
	draw_rect(Rect2(foot.x - u * 0.45, foot.y - u * 1.62, u * 0.3, u * 0.14), Color("6fcf4a"))
	draw_rect(Rect2(foot.x + u * 0.05, foot.y - u * 1.65, u * 0.38, u * 0.2), Color("6fcf4a"))

## Light streaks drifting across the sky at the wind's speed and direction (one batched call).
func _draw_wind_streaks() -> void:
	var w := size.x
	var strong := absf(engine.wind) / ArcheryEngine.WIND_MAX
	var spd: float = engine.wind * 70.0
	var dir := 1.0 if engine.wind >= 0.0 else -1.0
	var ln := 30.0 + 60.0 * strong
	var lines := PackedVector2Array()
	for i in 9:
		var y := _horizon() - size.y * (0.04 + 0.045 * i)
		var x := fposmod(i * 197.0 + sway_t * spd * (1.0 + 0.15 * (i % 3)), w * 1.6) - w * 0.3
		lines.append(Vector2(x, y))
		lines.append(Vector2(x - ln * dir, y))
	draw_multiline(lines, Color(1, 1, 1, 0.15 + 0.5 * strong), 3.0)

## Flag on a pole beside the target: points downwind, longer and wavier in a strong wind.
func _draw_flag() -> void:
	var r := _target_r()
	var top := _art_pt(BLANK_POLE[0])  # the picture's own pole (no pole drawn)
	var strong := absf(engine.wind) / ArcheryEngine.WIND_MAX
	var dir := 1.0 if engine.wind >= 0.0 else -1.0
	var ln := r * (0.4 + 1.1 * strong)
	var droop := r * 0.5 * (1.0 - strong)
	var pts := PackedVector2Array([top])
	var lower := PackedVector2Array()
	for i in range(1, 5):
		var t := i / 4.0
		var wave := sin(sway_t * (4.0 + 6.0 * strong) - t * 4.0) * r * 0.08 * t
		var x := top.x + dir * ln * t
		pts.append(Vector2(x, top.y + droop * t + wave))
		lower.append(Vector2(x, top.y + r * 0.55 * (1.0 - t * 0.85) + droop * t + wave))
	lower.reverse()
	pts.append_array(lower)
	pts.append(top + Vector2(0, r * 0.55))
	draw_colored_polygon(pts, Color("ff5a4e"))

# ---------- Skull mode ----------

## Stars (fixed, twinkling) and a pale moon over the darkened picture's sky.
func _draw_night_sky() -> void:
	var o := _art_o()
	var k := _art_k()
	var sky_h := BLANK_GRASS_Y * 0.62 * k
	var w := TEX_BLANK.get_size().x * k
	for i in 70:
		var x := o.x + fposmod(i * 263.7, 1.0 * w)
		var y := o.y + fposmod(i * 131.3, sky_h)
		var tw := 0.45 + 0.55 * absf(sin(sway_t * (0.6 + (i % 5) * 0.3) + i))
		var sz := 1.5 + (i % 3)
		draw_rect(Rect2(x, y, sz, sz), Color(1, 1, 0.9, tw))
	var moon := Vector2(size.x * 0.8, size.y * 0.24)  # on screen whatever the crop
	draw_circle(moon, 46.0 * k / 2.0, Color(0.95, 0.93, 0.8, 0.18))
	if engine.sudden:
		# Sudden death: a full blood moon.
		draw_circle(moon, 50.0 * k / 2.0, Color(0.8, 0.1, 0.08, 0.25))
		draw_circle(moon, 30.0 * k / 2.0, Color(0.75, 0.12, 0.1))
	else:
		draw_circle(moon, 30.0 * k / 2.0, Color(0.96, 0.94, 0.84))
		draw_circle(moon + Vector2(8, -5) * k / 2.0, 26.0 * k / 2.0, Color(0.3, 0.33, 0.58))  # crescent bite

## The target as a skull: the scoring rings in bone, charcoal, purple, blood and ember (same
## radii as the scoring), a skull face washed over them, the centre glowing like a coal.
func _draw_skull_target() -> void:
	var c := _tc()
	var r := _target_r()
	var cols := [Color(0.82, 0.78, 0.68), Color(0.12, 0.1, 0.14), Color(0.36, 0.12, 0.46), Color(0.62, 0.05, 0.08), Color(1.0, 0.5, 0.12)]
	for i in 5:
		draw_circle(c, r * (1.0 - i * 0.2), cols[i])
	var pulse := 0.5 + 0.5 * sin(sway_t * 3.0)
	draw_circle(c, r * 0.12, Color(1.0, 0.85, 0.4, 0.5 + 0.4 * pulse))
	draw_arc(c, r, 0.0, TAU, 64, Color(0.05, 0.02, 0.05), maxf(1.5, r * 0.04))
	if Voodoo:
		Voodoo.draw_skull(self, c + Vector2(0, r * 0.06), r * 1.75, Color(0.95, 0.92, 0.82, 0.3), Color(0.02, 0.0, 0.03, 0.5), Color(0, 0, 0, 0.0))

## A torch on the picture's flag pole: the flame leans and stretches downwind (the wind gauge
## you read), flickers, throws sparks and a warm glow.
func _draw_torch() -> void:
	var r := _target_r()
	var top := _art_pt(BLANK_POLE[0])
	var strong := absf(engine.wind) / ArcheryEngine.WIND_MAX
	var dir := 1.0 if engine.wind >= 0.0 else -1.0
	draw_circle(top, r * 1.6, Color(1.0, 0.55, 0.15, 0.08))
	draw_circle(top, r * 0.8, Color(1.0, 0.6, 0.2, 0.14))
	draw_rect(Rect2(top.x - r * 0.12, top.y - r * 0.05, r * 0.24, r * 0.22), Color(0.2, 0.12, 0.08))  # cup
	var flick := sin(sway_t * 17.0) * 0.08 + sin(sway_t * 7.3) * 0.06
	for layer in 3:
		var sc := 1.0 - layer * 0.3
		var h := r * (0.9 + 0.5 * strong + flick) * sc
		var lean := dir * r * (0.15 + 1.1 * strong) * sc
		var bw := r * 0.2 * sc
		var tip := top + Vector2(lean, -h * (1.0 - 0.45 * strong))
		var mid := top.lerp(tip, 0.5) + Vector2(sin(sway_t * 11.0 + layer) * r * 0.05, 0)
		var col: Color = [Color(0.9, 0.2, 0.05, 0.9), Color(1.0, 0.55, 0.1), Color(1.0, 0.9, 0.5)][layer]
		draw_colored_polygon(PackedVector2Array([top + Vector2(-bw, 0), mid + Vector2(-bw * 0.6, 0), tip, mid + Vector2(bw * 0.6, 0), top + Vector2(bw, 0)]), col)
	# sparks drifting downwind
	for i in 5:
		var t := fposmod(sway_t * (0.7 + 0.15 * i) + i * 0.37, 1.0)
		var sp := top + Vector2(dir * r * (0.3 + 2.2 * strong) * t + sin(i * 2.1 + t * 6.0) * r * 0.1, -r * (0.6 + 1.2 * t))
		draw_rect(Rect2(sp, Vector2(3, 3)), Color(1.0, 0.7, 0.3, 1.0 - t))

## An arrow has landed (Skull mode): ravens near it fly, bullseye = red eyes + bell, a miss
## frees a wisp.
func _on_dark_hit() -> void:
	var at: Vector2 = last_shot["pos"]
	for i in RAVEN_HOMES.size():
		if float(ravens[i]) < 0.0 and (at.distance_to(RAVEN_HOMES[i]) < 1.3 or int(last_shot["pts"]) >= 9):
			ravens[i] = 0.0
	if int(last_shot["pts"]) >= 10:
		bull_t = 0.0
		SoundLib.play(self, "impact/bell_heavy", -6.0)
	elif int(last_shot["pts"]) == 0 and wisps.size() < 5:
		wisps.append({"p": _tc() + at * _target_r(), "t": 0.0})

func _dark_step(delta: float) -> void:
	for i in ravens.size():
		if float(ravens[i]) >= 0.0:
			ravens[i] = float(ravens[i]) + delta
			if float(ravens[i]) > 7.0:
				ravens[i] = -1.0  # glided back in
	for wsp in wisps:
		wsp["t"] = float(wsp["t"]) + delta
	wisps = wisps.filter(func(x): return float(x["t"]) < 9.0)
	if bull_t >= 0.0:
		bull_t += delta
		if bull_t > 1.6:
			bull_t = -1.0
	light_t = maxf(0.0, light_t - delta)
	if engine.sudden and randf() < delta * 0.2:
		light_t = 0.22

## Tombstones on the grass, bones along the centre line, fog drifting downwind (thicker on Hard).
func _draw_graveyard() -> void:
	var k := _art_k()
	for t in TOMBS:
		var f: Vector2 = _art_pt(t)
		var sc: float = (0.6 + (t.y - 560.0) / 120.0) * k * 22.0
		draw_rect(Rect2(f.x - sc * 0.5, f.y - sc * 1.1, sc, sc * 1.1), Color(0.2, 0.21, 0.28))
		draw_circle(Vector2(f.x, f.y - sc * 1.1), sc * 0.5, Color(0.2, 0.21, 0.28))
		draw_line(Vector2(f.x, f.y - sc * 1.25), Vector2(f.x, f.y - sc * 0.55), Color(0.1, 0.1, 0.14), sc * 0.08)
		draw_line(Vector2(f.x - sc * 0.22, f.y - sc * 1.0), Vector2(f.x + sc * 0.22, f.y - sc * 1.0), Color(0.1, 0.1, 0.14), sc * 0.08)
	for i in BONES.size():
		var c: Vector2 = _art_pt(BONES[i])
		var ln: float = 14.0 * k * (1.0 + i * 0.5)
		var d := Vector2(cos(0.5 + i * 1.3), sin(0.5 + i * 1.3)) * ln
		var bone := Color(0.78, 0.75, 0.66)
		draw_line(c - d, c + d, bone, ln * 0.28)
		for e in [c - d, c + d]:
			draw_circle(e + Vector2(-d.y, d.x).normalized() * ln * 0.12, ln * 0.17, bone)
			draw_circle(e - Vector2(-d.y, d.x).normalized() * ln * 0.12, ln * 0.17, bone)
	var o := _art_o()
	var w := TEX_BLANK.get_size().x * k
	var base := float(_horizon())
	var dense: float = [0.2, 0.28, 0.38][_lv()]
	for i in 4:
		var y := base + i * _target_r() * 1.6 - _target_r() * 0.8
		var hgt := _target_r() * (1.4 + i * 0.5)
		var x0 := o.x + fposmod(sway_t * engine.wind * 12.0 + i * 337.0, w * 0.5) - w * 0.25
		var a := dense * (1.0 - i * 0.15)
		var cl := Color(0.62, 0.66, 0.82, 0.0)
		var cm := Color(0.62, 0.66, 0.82, a)
		draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x0 + w * 1.5, y), Vector2(x0 + w * 1.5, y + hgt * 0.5), Vector2(x0, y + hgt * 0.5)]), PackedColorArray([cl, cl, cm, cm]))
		draw_polygon(PackedVector2Array([Vector2(x0, y + hgt * 0.5), Vector2(x0 + w * 1.5, y + hgt * 0.5), Vector2(x0 + w * 1.5, y + hgt), Vector2(x0, y + hgt)]), PackedColorArray([cm, cm, cl, cl]))

## Ravens on the top of the target board; flown ones flap up and away, then glide back later.
func _draw_ravens() -> void:
	var c := _tc()
	var r := _target_r()
	for i in RAVEN_HOMES.size():
		var home: Vector2 = c + RAVEN_HOMES[i] * r
		var t := float(ravens[i])
		var sz := r * 0.32
		if t < 0.0:
			_raven(home, sz, -1.0, 1.0 if i % 2 == 0 else -1.0)
		elif t < 3.0:
			var dir := -1.0 if i == 0 else 1.0
			var pos := home + Vector2(dir * t * r * 3.5, -t * r * 3.0 - t * t * r * 0.8)
			_raven(pos, sz * (1.0 + t * 0.15), sin(t * 26.0), dir)

func _raven(p: Vector2, s: float, flap: float, face: float) -> void:
	var ink := Color(0.03, 0.02, 0.05)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.55 * face, 0), p + Vector2(0, -s * 0.35), p + Vector2(s * 0.45 * face, -s * 0.2), p + Vector2(s * 0.3 * face, s * 0.2), p + Vector2(-s * 0.2 * face, s * 0.25)]), ink)
	var hd := p + Vector2(s * 0.45 * face, -s * 0.38)
	draw_circle(hd, s * 0.2, ink)
	draw_colored_polygon(PackedVector2Array([hd + Vector2(s * 0.12 * face, -s * 0.05), hd + Vector2(s * 0.42 * face, s * 0.04), hd + Vector2(s * 0.12 * face, s * 0.08)]), Color(0.15, 0.13, 0.12))
	draw_rect(Rect2(hd + Vector2(s * 0.06 * face - s * 0.03, -s * 0.07), Vector2(s * 0.06, s * 0.06)), Color(0.9, 0.2, 0.15))
	var lift := flap * s * 0.7 if flap > -1.0 else s * 0.1  # folded when perched
	draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.15 * face, -s * 0.15), p + Vector2(s * 0.2 * face, -s * 0.2), p + Vector2(-s * 0.7 * face, -s * 0.2 - lift)]), ink)

## Embers spat from each hit, the skull's eyes flashing red on a bullseye, loose wisps.
func _draw_dark_fx() -> void:
	var c := _tc()
	var r := _target_r()
	if state == "show" and not last_shot.is_empty() and int(last_shot["pts"]) > 0 and show_t < 0.9:
		var at: Vector2 = c + (last_shot["pos"] as Vector2) * r
		for i in 12:
			var a := i * TAU / 12.0 + 0.3
			var q := at + Vector2(cos(a), sin(a)) * r * 0.6 * show_t + Vector2(0, r * 0.5 * show_t * show_t)
			draw_rect(Rect2(q, Vector2(3, 3)), Color(1.0, 0.55 + 0.3 * (i % 2), 0.15, 1.0 - show_t / 0.9))
	if bull_t >= 0.0:
		var a2 := (1.0 - bull_t / 1.6) * (0.6 + 0.4 * sin(bull_t * 30.0))
		var s := r * 1.75
		for e in [-1.0, 1.0]:
			var eye := c + Vector2(0, r * 0.06) + Vector2(e * 0.15 * s, -0.08 * s)
			draw_circle(eye, r * 0.22, Color(1.0, 0.05, 0.05, a2 * 0.5))
			draw_circle(eye, r * 0.1, Color(1.0, 0.3, 0.2, a2))
	for wsp in wisps:
		var t := float(wsp["t"])
		var q: Vector2 = wsp["p"] + Vector2(sin(t * 0.9) * r * 2.0 + t * r * 0.4, -t * r * 0.35 + sin(t * 2.3) * r * 0.2)
		var a3 := minf(1.0, t * 2.0) * (1.0 - t / 9.0)
		draw_circle(q, r * 0.28, Color(0.5, 1.0, 0.75, 0.15 * a3))
		draw_circle(q, r * 0.1, Color(0.8, 1.0, 0.9, 0.8 * a3))

func _draw_target() -> void:
	var c := _tc()
	var r := _target_r()
	# Wooden board with legs and shadow.
	draw_rect(Rect2(c.x - r * 1.18 + 6, c.y + r * 1.45, r * 2.36, r * 0.1), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(c.x - r * 0.9, c.y + r * 1.1, r * 0.2, r * 0.42), Color("a85a42"))
	draw_rect(Rect2(c.x + r * 0.7, c.y + r * 1.1, r * 0.2, r * 0.42), Color("a85a42"))
	draw_rect(Rect2(c.x - r * 1.18, c.y - r * 1.18, r * 2.36, r * 2.36), Color("111111"))
	draw_rect(Rect2(c.x - r * 1.15, c.y - r * 1.15, r * 2.3, r * 2.3), Color("a4573d"))
	for i in 6:
		draw_rect(Rect2(c.x - r * 1.15 + i * r * 0.46, c.y - r * 1.15, r * 0.23, r * 2.3), Color(0.55, 0.26, 0.17, 0.35))
	# Rings: white, dark, light-blue, red, yellow (two 0.2 bands each).
	var cols := [Color("e9e4dc"), Color("34405c"), Color("14b8ec"), Color("ee5545"), Color("fdc650")]
	for i in 5:
		draw_circle(c, r * (1.0 - i * 0.2), cols[i])
	for i in range(1, 10):
		draw_arc(c, r * i * 0.1, 0.0, TAU, 48, Color(0, 0, 0, 0.18), maxf(0.6, r * 0.012))
	draw_arc(c, r, 0.0, TAU, 64, Color("111111"), maxf(1.5, r * 0.03))

## A stuck arrow: thick shaft poking out towards the camera, fletching at the end.
## `wob`: the shaft still quivering from the impact (-1..1), the tail swinging about the tip.
func _arrow_at(p: Vector2, col: Color, a: float = 1.0, wob: float = 0.0) -> void:
	var k := _target_r() / 60.0
	var m := Color(1, 1, 1, a)
	var tail := p + (Vector2(11, 17) * k).rotated(wob * 0.22)
	draw_line(p + Vector2(2, 3) * k, tail + Vector2(5, 3) * k, Color(0, 0, 0, 0.25 * a), 5.0 * k)  # shadow on the board
	draw_line(p, tail, Color("4a2a1c") * m, 6.0 * k)
	draw_line(p, tail, Color("8a5236") * m, 3.0 * k)
	for off in [Vector2(-7, 2), Vector2(7, -2), Vector2(0, 7)]:
		draw_line(tail - Vector2(3, 5) * k, tail + off * k, col * m, 3.5 * k)
	draw_rect(Rect2(p - Vector2(2.5, 2.5) * k, Vector2(5, 5) * k), Color("333333") * m)

func _draw_arrows() -> void:
	var c := _tc()
	var r := _target_r()
	# Only the latest arrow stays on the board; the one before fades out while the next flies
	# (owner 2026-12-02: piled-up arrows hid the bullseye). The end screen shows them all again.
	if state == "end":
		for p in 2:
			for s in engine.shots[p]:
				_arrow_at(c + s["pos"] * r, _arrow_col(p))
	elif state == "fly":
		if not prev_shot.is_empty():
			_arrow_at(c + prev_shot["pos"] * r, _arrow_col(int(prev_shot["player"])), 1.0 - _fly_k())
	elif not last_shot.is_empty():
		var wob := 0.0
		if state == "show" and not reduced:
			wob = sin(show_t * 46.0) * exp(-show_t * 6.0)
		_arrow_at(c + last_shot["pos"] * r, _arrow_col(int(last_shot["player"])), 1.0, wob)
	if state == "fly" and not last_shot.is_empty():
		_draw_flying(_arrow_col(int(last_shot["player"])))
	if state == "show" and not last_shot.is_empty():
		var a := 1.0 - show_t / show_time
		var at: Vector2 = c + last_shot["pos"] * r
		draw_arc(at, r * 0.12 + show_t * r * 0.25, 0.0, TAU, 32, Color(1, 0.8, 0.3, a), r * 0.06)

## The arrow in flight, seen from behind: shrinks into the distance and spins on its axis
## (three vanes, one white, so the roll is easy to see).
func _draw_flying(col: Color) -> void:
	var t := _fly_k()
	var pos := _fly_pos(t)
	var back := _fly_pos(maxf(t - 0.06, 0.0)) - pos
	back = back.normalized() if back.length() > 0.01 else Vector2(0.5, 1).normalized()
	var r := _target_r()
	var e := 1.0 - (1.0 - t) * (1.0 - t)
	var ln := lerpf(_bow_h() * 0.4, r * 0.45, e)   # leaves as big as the arrow on the string
	var wd := lerpf(_bow_h() * 0.013, r * 0.1, e)
	var tail := pos + back * ln
	# Air trail: the path the arrow just flew, fading out behind the fletching.
	var trail := PackedVector2Array()
	for i in 6:
		trail.append(_fly_pos(maxf(t - 0.03 * i - 0.02, 0.0)) + back * ln * 0.9)
	for i in 5:
		draw_line(trail[i], trail[i + 1], Color(1, 1, 1, 0.3 * (1.0 - i / 5.0)), wd * (1.2 - i * 0.18))
	draw_line(pos, tail, Color("4a2a1c"), wd)
	draw_line(pos, tail, Color("8a5236"), wd * 0.45)
	var side := Vector2(-back.y, back.x)
	draw_colored_polygon(PackedVector2Array([pos - back * wd * 1.6, pos + side * wd * 0.9, pos - side * wd * 0.9]), Color("cfd4da"))
	var spin := fly_t * 30.0
	var fl := ln * 0.3
	for i in 3:
		var a := spin + i * TAU / 3.0
		var v := (side * cos(a) + Vector2(0, -1) * sin(a) * 0.6) * wd * 2.4
		var shade := 0.75 + 0.25 * sin(a)
		var vc: Color = (Color.WHITE if i == 0 else col) * Color(shade, shade, shade, 1.0)
		draw_colored_polygon(PackedVector2Array([tail - back * fl, tail, tail + v, tail - back * fl + v * 0.4]), vc)

## "+pts" pop in screen space so its size doesn't zoom with the camera.
func _draw_score_pop() -> void:
	if state != "show" or last_shot.is_empty():
		return
	var pts: int = last_shot["pts"]
	var a := 1.0 - show_t / show_time
	var at := _to_screen(_tc() + (last_shot["pos"] as Vector2) * _target_r())
	var f := ThemeDB.fallback_font
	var txt := "+%d" % pts if pts > 0 else tr("Miss")
	if game_mode == "bingo" and pts > 0:
		txt = tr("%d ✔") % pts if int(last_shot.get("mark", -1)) >= 0 else str(pts)
	var p := at + (Vector2(-40, -60 - show_t * 40) if size.y >= size.x else Vector2(70, 10 - show_t * 40))   # wide: beside, clear of PERFECT!
	draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 10, Color(0.1, 0.15, 0.25, a))
	draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(1, 1, 1, a))
	# Gold streak call-outs (owner 2026-12-05): PERFECT! on a 10, a growing streak count.
	var big := ""
	if bool(last_shot.get("bonus", false)):
		big = tr("BONUS!")
	elif pts >= 10:
		big = tr("PERFECT!")
	elif pts >= ArcheryEngine.GOLD:
		big = tr("GOLD!")
	var st := int(last_shot.get("streak", 0))
	if big != "" and st >= 2:
		big += "  🔥 x%d" % st
	if big != "":
		var pop := 1.0 + 0.3 * maxf(0.0, 1.0 - show_t * 5.0)
		var fs := int(60 * pop)
		var y := size.y * 0.34
		# The word in the game's display font, the streak (emoji) in the default one under it.
		var word := big.get_slice("  ", 0)
		var rest := big.substr(word.length()).strip_edges()
		var gr := size.x * 0.45
		draw_texture_rect(Fx.glow(), Rect2(Vector2(size.x * 0.5 - gr, y - fs * 0.9 - gr * 0.25), Vector2(gr * 2.0, gr * 0.5 + fs)), false, Color(1, 0.8, 0.3, 0.35 * a))
		draw_string_outline(font_big, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 12, Color(0.35, 0.15, 0.0, a))
		draw_string(font_big, Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(1.0, 0.85, 0.3, a))
		if rest != "":
			draw_string_outline(f, Vector2(0, y + 52), rest, HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, 8, Color(0.35, 0.15, 0.0, a))
			draw_string(f, Vector2(0, y + 52), rest, HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Color(1.0, 0.85, 0.3, a))

func _draw_crosshair() -> void:
	if state != "idle" and state != "draw" and state != "cpu":
		return
	var c := _tc()
	var r := _target_r()
	var p := c + _shown_aim() * r
	var col: Color = P_COLORS[engine.turn]
	var s := r / 60.0 * float(CROSS_SIZE[_lv()])
	var gr := maxf(r * 0.35, 26.0 * maxf(s, 0.5))
	draw_texture_rect(Fx.glow(), Rect2(p - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(1, 1, 1, 0.35))  # reads on any ring
	if s <= 0.0:
		# Hard: just a point.
		draw_circle(p, maxf(6.0, r * 0.08), Color(0, 0, 0, 0.55))
		draw_circle(p, maxf(4.0, r * 0.055), col)
	else:
		draw_arc(p, 11.0 * s, 0.0, TAU, 24, col, 2.5 * s)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(p + d * 6.0 * s, p + d * 20.0 * s, col, 3.0 * s)

## A picture whose outer 18% fades to clear on every side: the close-up melts into the range
## picture behind it (wide screens, where mirrored copies showed as a grid of targets).
func _draw_feathered(tex: Texture2D, r: Rect2, col: Color) -> void:
	var f := [0.0, 0.18, 0.82, 1.0]
	for iy in 3:
		for ix in 3:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			var cols := PackedColorArray()
			for c: Vector2i in [Vector2i(ix, iy), Vector2i(ix + 1, iy), Vector2i(ix + 1, iy + 1), Vector2i(ix, iy + 1)]:
				var uv := Vector2(float(f[c.x]), float(f[c.y]))
				pts.append(r.position + r.size * uv)
				uvs.append(uv)
				var edge: bool = c.x == 0 or c.x == 3 or c.y == 0 or c.y == 3
				cols.append(Color(col, 0.0) if edge else col)
			draw_primitive(pts, cols, uvs, tex)

func _draw_bow() -> void:
	if started and bow_out < 1.0:
		_draw_held_bow()
	if state == "idle":
		_draw_hint()

func _draw_held_bow() -> void:
	var i := bow if not _cpu_turn_of(_shooter()) else (4 if voodoo_on else 0)   # the skeleton archer's bone bow
	var k := _bow_h() / BOW_PX
	var o := bow_out * bow_out
	var at := _bow_grip() + Vector2(0.55, 0.8) * _bow_h() * o
	var turn := _bow_turn() + o * 0.5
	var pull := _bow_pull()
	var bend := 1.0 + pull * 0.0011   # the limbs give as the string comes back
	var tip: Vector2 = (BOW_TIPS[i] - BOW_GRIP) * Vector2(bend, 2.0 - bend)
	var rest := tip.x
	if state == "fly" and not reduced:
		rest += sin(fly_t * 80.0) * exp(-fly_t * 9.0) * 26.0   # the string snaps forward and buzzes
	var nock := Vector2(rest + pull, -8.0)
	bow_view.draw_set_transform(at, turn, Vector2(k, k))
	for half in [tip, Vector2(tip.x, -tip.y)]:
		bow_view.draw_line(half, nock, Color(0.14, 0.07, 0.03), 7.0, true)
		bow_view.draw_line(half, nock, Color("f6eed9"), 3.0, true)
	bow_view.draw_set_transform(at, turn, Vector2(k * bend, k * (2.0 - bend)))
	bow_view.draw_texture(TEX_BOWS[i], -BOW_GRIP)
	bow_view.draw_set_transform(at, turn, Vector2(k, k))
	if state == "idle" or state == "draw" or state == "cpu":
		var r := Rect2(nock - Vector2(410, 28), TEX_ARROW.get_size())   # the nock's groove sits on the string
		bow_view.draw_texture_rect(TEX_VANES, r, false, _arrow_col(engine.turn).lightened(0.1))
		bow_view.draw_texture_rect(TEX_ARROW, r, false)
	bow_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Whose bow is up: the one who just shot until the next turn begins.
func _shooter() -> int:
	return int(last_shot["player"]) if (state == "fly" or state == "show") and not last_shot.is_empty() else engine.turn

## Light text with a dark edge, breathing gently. (It was drawn inside the camera: at 18 m it was cut off.)
func _draw_hint() -> void:
	var f := ThemeDB.fallback_font
	var ha := 0.7 + 0.3 * sin(fx_t * 2.4)
	var hp := Vector2(0, size.y * 0.95)
	bow_view.draw_string_outline(f, hp, tr("Drag to aim, release to fire"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, 10, Color(0.02, 0.05, 0.03, 0.8 * ha))
	bow_view.draw_string(f, hp, tr("Drag to aim, release to fire"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color(1, 0.97, 0.88, ha))

func _draw_pause() -> void:
	var c := pause_btn.size / 2.0
	for x in [-16.0, 6.0]:
		pause_btn.draw_rect(Rect2(c + Vector2(x - 3, -23), Vector2(16, 46)), Color(0.02, 0.05, 0.1, 0.75))
		pause_btn.draw_rect(Rect2(c + Vector2(x, -20), Vector2(10, 40)), GOLD_C if pause_btn.is_hovered() else Color.WHITE)

func _draw_hud() -> void:
	var f := ThemeDB.fallback_font
	var w := size.x
	var pw := minf(w * 0.56, 520.0)
	var px := (w - pw) * 0.5
	if game_mode == "rush":
		_draw_rush_hud(f, px, pw)
		_draw_wind_pill(f, true)
		return
	draw_style_box(panel_box, Rect2(px, 24, pw, 104))
	# The shooter's half glows in their colour; a colour bar on each outer edge.
	var gl := pw * 0.5
	draw_texture_rect(Fx.glow(), Rect2(px + (0.0 if _shooter() == 0 else pw * 0.5) - gl * 0.1, 14, gl * 1.2, 124), false, Color(P_COLORS[_shooter()], 0.22))
	for side in 2:
		draw_rect(Rect2(px + (8.0 if side == 0 else pw - 13.0), 40, 5, 72), Color(P_COLORS[side], 0.9))
	var lvl: String = "Bingo" if game_mode == "bingo" else (LEVELS[cpu_level] if cpu_level >= 0 else "2P")
	draw_string(f, Vector2(px, 52), tr(lvl).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, pw, 22, Color(GOLD_C, 0.9))
	draw_string(font_big, Vector2(px, 108), "VS", HORIZONTAL_ALIGNMENT_CENTER, pw, 36, Color(1, 1, 1, 0.9))
	draw_string(f, Vector2(px + 18, 62), _name_of(0), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P_COLORS[0])
	draw_string(f, Vector2(px + 18, 112), str(shown_score[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 50, P_COLORS[0])
	draw_string(f, Vector2(px, 62), _name_of(1), HORIZONTAL_ALIGNMENT_RIGHT, pw - 18, 26, P_COLORS[1])
	draw_string(f, Vector2(px, 112), str(shown_score[1]), HORIZONTAL_ALIGNMENT_RIGHT, pw - 18, 50, P_COLORS[1])
	if game_mode == "bingo":
		_draw_bingo_cards(f)
	# While the arrow flies and lands the engine already waits for the next shooter: nothing about the
	# next turn shows until it begins (it said BOT'S TURN over your own shot).
	if state == "fly" or state == "show":
		return
	# Whose turn, bare in their colour (§19f; was a framed banner), then the arrows left and the distance.
	var turn_txt: String
	if engine.sudden and not engine.over:
		turn_txt = tr("SUDDEN DEATH")
	elif state == "cpu":
		turn_txt = tr("BOT'S TURN")
	else:
		turn_txt = tr("YOUR TURN") if _name_of(engine.turn) == tr("YOU") else tr("%s'S TURN") % _name_of(engine.turn)
	draw_string_outline(f, Vector2(px, 176), turn_txt, HORIZONTAL_ALIGNMENT_CENTER, pw, 40, 12, INK_C)
	draw_string(f, Vector2(px, 176), turn_txt, HORIZONTAL_ALIGNMENT_CENTER, pw, 40, P_COLORS[engine.turn].lightened(0.25))
	var per: int = ArcheryEngine.BINGO_ARROWS if game_mode == "bingo" else ArcheryEngine.ARROWS + engine.sudden_round
	var dist_txt := tr("%d m") % engine.dist
	if game_mode == "bingo":
		_hud_line(f, Vector2(px, 214), tr("Arrows left: %d / %d") % [engine.arrows_left(engine.turn), per] + "  ·  " + dist_txt, pw)
	else:
		# Duel: the shooter's quiver as arrow pips (spent ones dim), then the distance.
		var left: int = engine.arrows_left(engine.turn)
		var dw := f.get_string_size(dist_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var pip := 22.0
		var x0 := w * 0.5 - (per * pip + 18.0 + dw) * 0.5
		var lines := PackedVector2Array()
		var dim := PackedVector2Array()
		for i in per:
			var x := x0 + i * pip + 8.0
			var pts := PackedVector2Array([Vector2(x, 217), Vector2(x, 194), Vector2(x - 5, 202), Vector2(x, 194), Vector2(x + 5, 202), Vector2(x, 194)])
			if i >= per - left:
				lines.append_array(pts)
			else:
				dim.append_array(pts)
		if not lines.is_empty():
			draw_multiline(lines, INK_C, 8.0)
			draw_multiline(lines, P_COLORS[engine.turn].lightened(0.25), 3.5)
		if not dim.is_empty():
			draw_multiline(dim, Color(INK_C, 0.35), 4.0)
		_hud_line(f, Vector2(x0 + per * pip + 18.0, 215), dist_txt, dw + 4.0)
	_draw_wind_pill(f, false)

const INK_C := Color(0.03, 0.06, 0.12, 0.85)

## White HUD text with a dark edge: reads on the sky in both looks.
func _hud_line(f: Font, at: Vector2, txt: String, width: float) -> void:
	draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, width, 26, 9, INK_C)
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_CENTER, width, 26, Color.WHITE)

## Rush: points, the clock, the distance, the gold streak.
func _draw_rush_hud(f: Font, px: float, pw: float) -> void:
	draw_style_box(panel_box, Rect2(px, 24, pw, 104))
	var left := maxf(0.0, RUSH_TIME - engine.rush_time)
	draw_string(f, Vector2(px + 18, 56), tr("RUSH"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.82, 0.88))
	draw_string(f, Vector2(px + 18, 112), str(shown_score[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 54, P_COLORS[0])
	var tc := Color("ff6a5c") if left < 10.0 else Color.WHITE
	draw_string(f, Vector2(px, 100), str(int(ceil(left))), HORIZONTAL_ALIGNMENT_RIGHT, pw - 18, 50, tc)
	# A small stopwatch, drawn (§20.14).
	var sc := Vector2(px + pw - 118, 82)
	draw_arc(sc, 19, 0, TAU, 28, tc, 4.0, true)
	draw_line(sc, sc + Vector2(0, -12).rotated(engine.rush_time * TAU / 10.0), tc, 4.0, true)
	draw_line(sc + Vector2(-6, -27), sc + Vector2(6, -27), tc, 5.0)
	var line := tr("%d m") % engine.dist
	if int(engine.streak[0]) >= 2:
		line += "   🔥 x%d" % int(engine.streak[0])
	_hud_line(f, Vector2(px, 164), line, pw)

## Bingo: both cards, small, under the score panel (yours left, the bot's right).
func _draw_bingo_cards(f: Font) -> void:
	var cs := minf(size.x * 0.06, 46.0)
	var y0 := 260.0
	for p in 2:
		var x0 := 20.0 if p == 0 else size.x - 20.0 - cs * 3.0
		draw_string_outline(f, Vector2(x0, y0 - 6), _name_of(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, INK_C)
		draw_string(f, Vector2(x0, y0 - 6), _name_of(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, P_COLORS[p].lightened(0.25))
		for i in 9:
			var r := Rect2(x0 + (i % 3) * cs, y0 + (i / 3) * cs, cs - 3.0, cs - 3.0)
			var on: bool = engine.marks[p][i]
			var win: bool = p == engine.winner and engine.bingo_line.has(i)
			draw_rect(r, (Color(1.0, 0.8, 0.25) if win else P_COLORS[p]) if on else Color(0.12, 0.15, 0.22, 0.85))
			draw_string(f, r.position + Vector2(0, cs * 0.68), str(engine.cards[p][i]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(cs * 0.5), Color.WHITE)
	if engine.turn == 0 and (state == "idle" or state == "draw"):
		draw_string_outline(f, Vector2(20, y0 + cs * 3.0 + 30), tr("You need: %d") % engine.bingo_want(0), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 9, INK_C)
		draw_string(f, Vector2(20, y0 + cs * 3.0 + 30), tr("You need: %d") % engine.bingo_want(0), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.5))

## Wind above the board, bare (§19f; was a framed pill). Rush: below it (the bonus target swings above).
## Wide windows: left of the board, clear of the turn line.
func _draw_wind_pill(f: Font, below: bool) -> void:
	if state == "fly" or state == "show":
		return
	var w := size.x
	var z: float = _cam()[0]
	var rr := _target_r() * z
	var wc := Vector2(w * 0.5, _tc().y + rr * 1.9 + 40.0) if below else Vector2(w * 0.5, _tc().y - rr * 1.18 - 60.0)
	if not below and w > size.y:
		wc = Vector2(w * 0.5 - rr * 1.3 - 130.0, _tc().y)
	var dir := signf(engine.wind)
	var strong := absf(engine.wind) / ArcheryEngine.WIND_MAX
	for i in 3:
		var ax := wc.x - 96 + i * 22.0
		var on := strong > i * 0.33 + 0.05
		var pts := PackedVector2Array([Vector2(ax, wc.y - 14), Vector2(ax + 13, wc.y), Vector2(ax, wc.y + 14)])
		if dir < 0:
			pts = PackedVector2Array([Vector2(ax + 13, wc.y - 14), Vector2(ax, wc.y), Vector2(ax + 13, wc.y + 14)])
		draw_polyline(pts, INK_C if on else Color(INK_C, 0.35), 12.0, true)
		draw_polyline(pts, Color("ff7a5c") if on else Color(1, 1, 1, 0.45), 5.5, true)
	var txt := "%s %.1f" % [tr("Wind"), absf(engine.wind)]
	draw_string_outline(f, Vector2(wc.x - 20, wc.y + 11), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 10, INK_C)
	draw_string(f, Vector2(wc.x - 20, wc.y + 11), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)

func _draw_home_logo(c: Control) -> void:
	_draw_title_in(c, Rect2(Vector2.ZERO, c.size), 1.0)
	# (Was: HomeKit.glow_text(c, c.size / 2.0, "🏹", int(c.size.y * 0.6), HomeKit.CYAN).)

## The cut-out title, as big as fits the rect, centred.
static func _draw_title_in(ci: CanvasItem, r: Rect2, a: float) -> void:
	var ts := TEX_TITLE.get_size()
	var k := minf(r.size.x / ts.x, r.size.y / ts.y)
	ci.draw_texture_rect(TEX_TITLE, Rect2(r.position + (r.size - ts * k) / 2.0, ts * k), false, Color(1, 1, 1, a))

## The title over the range when play starts (fading out) and at the end (fading back in),
## with the result word under it.
func _draw_title() -> void:
	if title_a <= 0.0:
		return
	var top := size.y * 0.11
	# Wide windows: the result word and the title keep clear of the card on the right.
	var tw := size.x if size.y >= size.x or state != "end" else size.x - end_card.size.x - 56.0
	_draw_title_in(self, Rect2(Vector2(tw * 0.05, top), Vector2(tw * 0.9, size.y * 0.12)), title_a)
	if state == "end" and end_word != "" and end_t > 0.3:
		var f := ThemeDB.fallback_font
		var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - (end_t - 0.3) * 4.0)
		var fs := int(64 * pop)
		var y := top + size.y * 0.12 + 80
		var gr := tw * 0.5
		draw_texture_rect(Fx.glow(), Rect2(Vector2(tw * 0.5 - gr, y - fs - gr * 0.2), Vector2(gr * 2.0, fs + gr * 0.5)), false, Color(1, 0.8, 0.35, 0.3 * title_a))
		var ef: Font = font_big if font_big.get_string_size(end_word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x < tw * 0.94 else f
		draw_string_outline(ef, Vector2(0, y), end_word, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, 14, Color(0.1, 0.15, 0.3, title_a))
		draw_string(ef, Vector2(0, y), end_word, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color(1.0, 0.83, 0.35, title_a))

# ---------- pause ----------

func _on_pause() -> void:
	dragging = false
	home.pause()

## The kit's skin picker (Classic / Skull): redraws in place.
func _set_voodoo(on: bool) -> void:
	voodoo_on = on and Voodoo != null
	queue_redraw()

func _go_home() -> void:
	home.go_home()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)
