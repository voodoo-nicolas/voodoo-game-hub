extends Control

## Block Escape -- slide coloured blocks out of the board through the gate of their
## own colour before the clock runs out. Chained blocks wait for N others to leave;
## arrowed blocks only slide one way. 300 Levels (guaranteed solvable, see
## block_escape_gen.gd), a Daily board, and Zen (no clock).
## Helps (shared pool, STANDARDS §17): ⏳ +30 s, 🔨 Hammer (smash one block), 💡 Hint.

## Landing menu style: S10 Bento Grid (docs/MENU_STYLES.md); last two games: S11 Sticker Board
## (arrows), S3 Rail List (hesperia).
const MenuStyles = preload("res://scripts/games/block_escape/menu_styles.gd")
const Engine_ = preload("res://scripts/games/block_escape/block_escape_engine.gd")
const Gen = preload("res://scripts/games/block_escape/block_escape_gen.gd")
const HELP = preload("res://scripts/games/block_escape/block_escape_help.gd")
const HomeKit = preload("res://scripts/games/block_escape/home_kit.gd")
const Extras = preload("res://scripts/games/block_escape/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const Fx = preload("res://scripts/games/block_escape/block_escape_fx.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const I18N_PATH := "res://scripts/games/block_escape/block_escape_i18n.gd"
## Written by tools/block_escape_gen.gd; a level missing here is generated from the same seed.
const LEVELS_PATH := "res://games/block_escape/levels.json"

const BG_TEX := "res://games/block_escape/bg_light.jpg"
const SAVE_PATH := "user://block_escape_save.json"
const SoundLib = preload("res://scripts/games/block_escape/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md); others fall back to Sfx.
const LIB_SOUNDS := {"invalid": "ui/wrong", "tick": "ui/click", "whoosh": "impact/wood_light",
	"explode": "impact/wood_heavy", "powerup": "reward/powerup", "notify": "ui/select", "win": "reward/accomplished"}
const PROGRESS_PATH := "user://block_escape_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [NEW 2026-11-24] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null
const EXTRA_TIME := 30
# const ZEN := [["🙂 Easy", 40], ["😐 Normal", 110], ["😈 Hard", 200], ["🤯 Expert", 300]]
## Levels-mode numbers; the generator ramps from level 4 (Gen.effective), so these sit lower.
const ZEN := [["🙂 Easy", 18], ["😐 Normal", 80], ["😈 Hard", 180], ["🤯 Expert", 285]]

## Classic look: bright toy colours on a sky backdrop (original palette).
const SKY := Color("cfe3f7")
const FRAME := Color("4a4f5c")
const FLOOR := Color("9aa3b1")
const INK := Color("1f2a3a")
const TOY := [Color("e8382f"), Color("2f8fe8"), Color("f5b81c"), Color("38b54a"), Color("a64fd8"),
	Color("f07a1a"), Color("f06aa8"), Color("16b5a8")]
const NEON := [Color("ff4f4f"), Color("38b6ff"), Color("ffd23f"), Color("8cff5a"), Color("b36bff"),
	Color("ff8a3d"), Color("ff5fa2"), Color("27e0d0")]
## Colour is never the only cue (STANDARDS §9): each colour also has a mark, on blocks and gates.
## [CHANGED 2026-11-20] Marks are drawn shapes now (_draw_mark): these glyphs showed as odd symbols.
const MARKS := ["●", "■", "▲", "◆", "★", "✚", "♥", "⬢"]

var info = null
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: Engine_
var bg: ColorRect
var tex_bg: TextureRect
var skin: String = "classic"
var title_label: Label
var time_label: Label
var left_label: Label
var feedback_label: Label
var board: Control
var end_dialog: ColorRect
var lose_dialog: ColorRect
var feedback_timer: Timer
var my_buttons: Array = []
var bar_pause: Button
var help_btns: Array = []

var mode: String = "levels"  # levels | daily | zen
var level: int = 1
var zen_tier: int = 0
var day: int = 0
var time_left: float = 0.0
var elapsed: float = 0.0
var helps_used: int = 0
var playing: bool = false
var hammer_armed: bool = false
var progress: Dictionary = {}
var levels_cache: Array = []
var puzzle_start: Dictionary = {}

var drag_block: int = -1
var drag_from_px := Vector2.ZERO
var drag_from_pos := Vector2i.ZERO
var vis: Dictionary = {}      # block index -> Vector2 (drawn position, in cells)
var leaving: Array = []       # {cells, color, from: Vector2, dir: Vector2, t}
var hint_block: int = -1
var hint_t: float = 0.0
var smash_t: float = 0.0
var smash_at := Vector2.ZERO
var shake_t: float = 0.0
var warned: bool = false
var started: bool = false   # the clock waits for the first move
var show_marks: bool = false   # colour-blind shapes (⚙ Options), off by default
var tip_dialog: ColorRect
var how_btn: Button
# [NEW 2026-11-25] look pass: animated backdrop, HUD panel, particles, intro / lift / win animations.
var fx_bg: ColorRect
var hud_panel: PanelContainer
var time_chip: PanelContainer
var prog_bar: Control
var prog_shown: float = 0.0
var total_blocks: int = 1
var particles: Array = []
var gate_flash: Dictionary = {}   # gate index -> seconds left
var lift: Dictionary = {}         # block index -> 0..1 (picked-up)
var intro_t: float = 9.0
var flash_t: float = 0.0
var anim_t: float = 0.0
var danger: float = 0.0

func _ready() -> void:
	if ResourceLoader.exists(I18N_PATH):
		load(I18N_PATH).install(self)
	Orientation.lock_portrait()
	engine = Engine_.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("block_escape", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	_build_ui()
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 1, 2.0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	# [NEW 2026-11-20] Textured Classic backdrop (tools/art/puzzle_backdrops.py), over the flat colour.
	tex_bg = TextureRect.new()
	if ResourceLoader.exists(BG_TEX):
		tex_bg.texture = load(BG_TEX)
	tex_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tex_bg)
	fx_bg = Fx.backdrop()
	add_child(fx_bg)
	extras = Extras.new(HomeKit)
	add_child(extras)
	fx_bg.resized.connect(_on_fx_resized)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	hud_panel = PanelContainer.new()
	top.add_child(hud_panel)
	var hud_box := VBoxContainer.new()
	hud_box.add_theme_constant_override("separation", 6)
	hud_panel.add_child(hud_box)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	hud_box.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	bar_pause = pause_btn
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 32)
	if ResourceLoader.exists("res://games/block_escape/title.ttf"):
		title_label.add_theme_font_override("font", load("res://games/block_escape/title.ttf"))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	bar.add_child(title_label)
	time_chip = PanelContainer.new()
	time_chip.custom_minimum_size = Vector2(118, 0)
	time_chip.resized.connect(_center_pivot.bind(time_chip))
	bar.add_child(time_chip)
	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 34)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time_chip.add_child(time_label)

	# Blocks left: a label over a fill bar of blocks already out.
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	hud_box.add_child(prow)
	prog_bar = Control.new()
	prog_bar.custom_minimum_size = Vector2(0, 14)
	prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog_bar.draw.connect(_draw_progress)
	prow.add_child(prog_bar)
	left_label = Label.new()
	left_label.add_theme_font_size_override("font_size", 22)
	left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prow.add_child(left_label)

	var bm := MarginContainer.new()
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bm.add_theme_constant_override("margin_left", 8)
	bm.add_theme_constant_override("margin_right", 8)
	root.add_child(bm)
	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	bm.add_child(board)

	feedback_label = Label.new()
	feedback_label.add_theme_font_size_override("font_size", 24)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.custom_minimum_size = Vector2(0, 64)
	feedback_label.resized.connect(_center_pivot.bind(feedback_label))
	root.add_child(feedback_label)

	var row_margin := MarginContainer.new()
	row_margin.add_theme_constant_override("margin_bottom", 30)
	row_margin.add_theme_constant_override("margin_left", 12)
	row_margin.add_theme_constant_override("margin_right", 12)
	root.add_child(row_margin)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	row_margin.add_child(actions)
	# One help per game (money model, 2026-12-25): the 💡 stays, ⏳ and 🔨 went.
	# var time_btn := _button("⏳", _on_help.bind(_help_time))
	# var hammer_btn := _button("🔨", _on_help.bind(_help_hammer))
	var hint_btn := _button("💡", _on_help.bind(_help_hint))
	actions.add_child(hint_btn)
	for b in [hint_btn]:
		b.add_theme_font_size_override("font_size", 56)
		b.custom_minimum_size = Vector2(0, 92)
	help_btns = [[hint_btn, "💡"]]
	actions.add_child(_button(tr("⟲ Retry"), _restart))

	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.timeout.connect(_clear_feedback)
	add_child(feedback_timer)

	end_dialog = UI.build_dialog(tr("All out!"), [
		{"text": tr("Next level"), "action": _next_puzzle},
		{"text": tr("⟲ Play again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	how_btn = Button.new()
	how_btn.text = tr("💡 How to improve")
	how_btn.custom_minimum_size = Vector2(320, 64)
	how_btn.add_theme_font_size_override("font_size", 26)
	how_btn.pressed.connect(_show_tip)
	var end_box: VBoxContainer = end_dialog.get_child(0).get_child(0).get_child(0)
	end_box.add_child(how_btn)
	end_box.move_child(how_btn, 2)
	tip_dialog = UI.build_dialog(tr("How to improve"), [{"text": tr("OK"), "action": Callable()}], true)
	add_child(tip_dialog)
	lose_dialog = UI.build_dialog(tr("Time's up!"), [
		# {"text": tr("⏳ +%d seconds (help)") % EXTRA_TIME, "action": _lose_more_time},
		{"text": tr("⟲ Try again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(lose_dialog)
	for d in [end_dialog, lose_dialog, tip_dialog]:   # §19f: the top bar and its clock rest under a result; unseen, so nothing jumps
		d.visibility_changed.connect(_rest_top_bar)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = [
		# {"text": "🧱 Levels", "sub": "300 levels against the clock · collect stars", "action": _start_levels},
		# [CHANGED 2026-11-24, owner] never state the level count (STANDARDS §18)
		{"text": "🧱 Levels", "sub": "Against the clock · collect stars", "action": _start_levels},
		{"text": "📋 Level Select", "sub": "Replay any level you have reached", "action": _open_level_select, "card": true},
		{"text": "📅 Daily Challenge", "sub": "One board a day, the same for everyone", "action": _start_daily},
	]
	for i in ZEN.size():
		modes.append({"text": ZEN[i][0], "sub": "Zen · no clock", "row": "zen", "key": "zen" + str(i),
			"action": _start_zen.bind(i)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S10 Bento Grid; toy-brick colours.
		"landing": "bento",
		"landing_style": MenuStyles,
		"title_colors": [TOY[1]],
		"title_font": "res://games/block_escape/title.ttf",  # [2026-11-23] one colour, own font
		"landing_colors": [Color("0a1430"), Color("1b2d5c")],
		# [2026-11-20] Landing art: games/block_escape/landing.jpg (tools/art/puzzle_landing_art.py).
		"art": "res://games/block_escape/landing.jpg",
		"landing_art": true,
		"landing_art_alpha": 0.85,
		"menu_color": TOY[1],
		"help": HELP,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"info": info,
		"play_look": "arrow", "play_color": Color("ef4a3c"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Slide every block out through the gate of its colour. Beat the clock.",
		# "logo": _draw_home_logo,  # [2026-11-20] off: the landing art (landing.jpg) is the hero picture now
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [
			# {"text": "⏳ More time", "how": "Adds 30 seconds to the clock.", "action": _help_time},
			# {"text": "🔨 Hammer", "how": "Tap a block to smash it. It counts as out, so chains count down too.", "action": _help_hammer},
			{"text": "💡 Hint", "how": "Shows a block that can get out right now. That board then wins no stars and sets no records.", "action": _help_hint},
		],
		"options": _add_game_options,
		"board": "Levels cleared",
		"board_note": "Levels cleared without a hint.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "block_escape", "in_run": func(): return playing, "hide": [board], "on_look": _apply_look})
	extras.bare(end_dialog.find_children("*", "Button", true, false).slice(2))   # the first is the bare "How to improve"
	extras.tidy(lose_dialog)
	extras.split(bm, [feedback_label, row_margin], 0.42)
	extras.fitted.connect(func(_w, low): row_margin.add_theme_constant_override("margin_bottom", 8 if low else 30))
	for hb in help_btns:
		home.track_help_button(hb[0], hb[1])
	if info:
		add_child(info)
	if skin == "classic":
		_set_skin("classic")

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	b.button_down.connect(_press_anim.bind(b, 0.93))
	b.button_up.connect(_press_anim.bind(b, 1.0))
	b.resized.connect(_center_pivot.bind(b))
	my_buttons.append(b)
	return b

func _center_pivot(c: Control) -> void:
	c.pivot_offset = c.size / 2.0

## Squash on press, springy release.
func _press_anim(b: Control, to: float) -> void:
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(to, to), 0.07 if to < 1.0 else 0.25) 		.set_trans(Tween.TRANS_QUAD if to < 1.0 else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_fx_resized() -> void:
	(fx_bg.material as ShaderMaterial).set_shader_parameter("aspect", fx_bg.size.x / maxf(1.0, fx_bg.size.y))

func _panel_box(fill: Color, border: Color, radius: int, shadow: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = int(shadow)
	sb.shadow_offset = Vector2(0, shadow * 0.4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _draw_progress() -> void:
	var r := Rect2(Vector2.ZERO, prog_bar.size)
	var classic := _classic()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(r.size.y / 2.0))
	sb.bg_color = Color(0.1, 0.2, 0.4, 0.18) if classic else Color(1, 1, 1, 0.08)
	prog_bar.draw_style_box(sb, r)
	if prog_shown > 0.001:
		var fr := Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * prog_shown), r.size.y))
		sb.bg_color = Color("38b54a") if classic else HomeKit.LIME
		prog_bar.draw_style_box(sb, fr)
		sb.bg_color = Color(1, 1, 1, 0.35)
		prog_bar.draw_style_box(sb, Rect2(fr.position + Vector2(3, 2), Vector2(fr.size.x - 6, r.size.y * 0.35)))

func _style_buttons() -> void:
	extras.bare(my_buttons, _ink())   # §19f: bare signs and words, no boxes
	extras.bare([bar_pause], INK if _classic() else Color.WHITE)
	extras.bare([how_btn])

## Dark words on the bright picture, light ones on Skull mode and the subscribers' backgrounds.
func _ink() -> Color:
	return INK if _classic() and extras.shown() == 0 else Color.WHITE

func _apply_look() -> void:
	_set_skin(skin)

# ---------- looks ----------

func _set_skin(name: String) -> void:
	extras.set_dark(name == "voodoo")
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = SKY if skin == "classic" else HomeKit.BG
		for ch in bg.get_children():
			ch.visible = skin != "classic"
	if tex_bg:
		tex_bg.visible = skin == "classic"
	if fx_bg:
		Fx.skin_backdrop(fx_bg, skin == "classic")
	if hud_panel:
		if skin == "classic":
			hud_panel.add_theme_stylebox_override("panel", _panel_box(Color(1, 1, 1, 0.82), Color(1, 1, 1, 0.95), 26, 10))
			time_chip.add_theme_stylebox_override("panel", _panel_box(Color("1f2a3a"), Color("0f1722"), 18, 0))
		else:
			hud_panel.add_theme_stylebox_override("panel", _panel_box(Color(0.04, 0.05, 0.12, 0.78), Color(HomeKit.CYAN, 0.55), 26, 14))
			time_chip.add_theme_stylebox_override("panel", _panel_box(Color(0, 0, 0, 0.55), Color(HomeKit.CYAN, 0.35), 18, 0))
	for l in [title_label, left_label]:
		if l:
			l.add_theme_color_override("font_color", INK if skin == "classic" else Color.WHITE)
	_style_buttons()
	_update_hud()
	if board:
		board.queue_redraw()

func _classic() -> bool:
	return skin == "classic"

func _col(k: int) -> Color:
	return (TOY if _classic() else NEON)[k % TOY.size()]

func _update_hud() -> void:
	if title_label == null:
		return
	match mode:
		"levels":
			title_label.text = tr("Level %d") % level
		"daily":
			title_label.text = tr("📅 Daily Challenge")
		_:
			title_label.text = tr(ZEN[zen_tier][0])
	if mode == "zen":
		time_label.text = "∞"
	else:
		var t := int(ceil(maxf(time_left, 0.0)))
		time_label.text = "%d:%02d" % [t / 60, t % 60]
	var low := mode != "zen" and time_left <= 10.0 and playing
	var tc := Color.WHITE
	if low:
		tc = Color("ff5a5a")
	time_label.add_theme_color_override("font_color", tc)
	left_label.text = (tr("Blocks left: %d") % engine.left()) if engine.rows > 0 else ""
	if engine.rows > 0 and prog_bar:
		prog_bar.queue_redraw()

# ---------- geometry ----------

func _cell() -> float:
	if engine.cols == 0:
		return 1.0
	return minf(board.size.x / (engine.cols + 1.3), board.size.y / (engine.rows + 1.3))

func _origin() -> Vector2:
	var s := _cell()
	var o := Vector2((board.size.x - s * engine.cols) / 2.0, (board.size.y - s * engine.rows) / 2.0)
	if shake_t > 0.0:
		o.x += sin(shake_t * 60.0) * 6.0 * shake_t / 0.25
	return o

func _cell_at(p: Vector2) -> Vector2i:
	var q := (p - _origin()) / _cell()
	return Vector2i(int(floor(q.x)), int(floor(q.y)))

# ---------- drawing ----------

func _draw_board() -> void:
	if engine == null or engine.rows == 0:
		return
	var s := _cell()
	var o := _origin()
	var classic := _classic()
	var fw := s * 0.5  # frame width
	var area := Rect2(o, Vector2(engine.cols * s, engine.rows * s))
	var frame_col := FRAME if classic else Color("12162a")
	# [2026-11-23] backdrop detail: a faint blueprint grid and soft corner glow behind the tray.
	var bsz := board.size
	var gstep := s * 1.0
	var gcol := Color(1, 1, 1, 0.10) if classic else Color(HomeKit.CYAN, 0.07)
	var gx0 := fposmod(o.x, gstep)
	var gy0 := fposmod(o.y, gstep)
	for i in int(bsz.x / gstep) + 1:
		board.draw_line(Vector2(gx0 + i * gstep, 0), Vector2(gx0 + i * gstep, bsz.y), gcol, 1.0)
	for i in int(bsz.y / gstep) + 1:
		board.draw_line(Vector2(0, gy0 + i * gstep), Vector2(bsz.x, gy0 + i * gstep), gcol, 1.0)
	# [2026-11-25] a soft pool of light behind the tray and a wide contact shadow lift it off the backdrop.
	var pool := StyleBoxFlat.new()
	pool.bg_color = Color(0, 0, 0, 0)
	pool.set_corner_radius_all(int(s * 0.6))
	pool.shadow_color = Color(1, 1, 1, 0.35) if classic else Color(HomeKit.CYAN, 0.18)
	pool.shadow_size = int(s * 1.2)
	board.draw_style_box(pool, area.grow(fw))
	pool.shadow_color = Color(0.02, 0.05, 0.15, 0.45)
	pool.shadow_size = int(s * 0.45)
	pool.shadow_offset = Vector2(0, s * 0.3)
	board.draw_style_box(pool, area.grow(fw))
	# _round_rect(area.grow(fw), frame_col, s * 0.35)
	# Frame with depth: drop shadow, outer rim, face, recessed inner lip.
	_round_rect(Rect2(area.grow(fw).position + Vector2(0, s * 0.12), area.grow(fw).size), Color(0, 0, 0, 0.25), s * 0.35)
	_round_rect(area.grow(fw), frame_col.darkened(0.25), s * 0.35)
	_round_rect(area.grow(fw * 0.9), frame_col, s * 0.32)
	_round_rect(area.grow(fw * 0.45), frame_col.darkened(0.35), s * 0.2)
	if not classic:
		HomeKit.glow_rect(board, area.grow(fw), HomeKit.CYAN, 2.0, 0.0)
	# Rivets along the frame + corner bolts, so the board reads as a machined tray.
	var rv := area.grow(fw * 0.72)
	for i in range(1, engine.cols * 2):
		var rx := rv.position.x + rv.size.x * float(i) / float(engine.cols * 2)
		for ry in [rv.position.y, rv.end.y]:
			_dot(board, Vector2(rx, ry), s * 0.045, frame_col.lightened(0.28))
	for i in range(1, engine.rows * 2):
		var ry2 := rv.position.y + rv.size.y * float(i) / float(engine.rows * 2)
		for rx2 in [rv.position.x, rv.end.x]:
			_dot(board, Vector2(rx2, ry2), s * 0.045, frame_col.lightened(0.28))
	# gates on the frame: colour + the colour's mark + an arrow out
	var font: Font = ThemeDB.fallback_font
	for g in engine.gates:
		var gr := _gate_rect(g, s, o, fw)
		var gc := _col(int(g.color))
		var gi_ := engine.gates.find(g)
		var glow := float(gate_flash.get(gi_, 0.0)) / 0.5
		if drag_block >= 0 and drag_block < engine.blocks.size() and int(engine.blocks[drag_block].color) == int(g.color):
			glow = maxf(glow, 0.45 + 0.35 * sin(anim_t * 7.0))
		if glow > 0.0:
			_glow(gr, gc.lightened(0.3), glow, s * 0.5)
		_round_rect(gr, gc.darkened(0.3), s * 0.12)
		_round_rect(gr.grow(-2.0), gc.lightened(0.45 * minf(1.0, glow)), s * 0.12)
		var side := int(g.side)
		var d := Vector2(Engine_.DIRS[side])
		var along := Vector2(absf(d.y), absf(d.x))  # direction along the frame
		var span := gr.size.x if side % 2 == 0 else gr.size.y
		_arrow(gr.get_center() + along * span * 0.25, side, s * 0.13, Color(1, 1, 1, 0.9))
		if glow > 0.0:
			# open gate: bright rim + an arrow that keeps sliding outward
			var rim := StyleBoxFlat.new()
			rim.draw_center = false
			rim.border_color = Color(1, 1, 1, 0.9 * minf(1.0, glow))
			rim.set_border_width_all(3)
			rim.set_corner_radius_all(int(s * 0.12))
			board.draw_style_box(rim, gr.grow(1.0))
			var sl := fposmod(anim_t * 1.6, 1.0)
			_arrow(gr.get_center() - along * span * 0.25 + d * s * 0.5 * sl, side, s * 0.12, Color(1, 1, 1, (1.0 - sl) * minf(1.0, glow)))
		# var mark: String = MARKS[int(g.color) % MARKS.size()]
		# var fs := int(s * 0.28)
		# var mw: float = font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# var mc := gr.get_center() - along * span * 0.25
		# board.draw_string(font, mc + Vector2(-mw / 2.0, fs * 0.36), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
		# Drawn mark, not a font glyph (the phone font showed the glyphs as odd symbols).
		if show_marks:
			_draw_mark(gr.get_center() - along * span * 0.25, s * 0.11, int(g.color), Color(1, 1, 1, 0.95))
	# floor + holes
	for y in engine.rows:
		for x in engine.cols:
			var r := Rect2(o + Vector2(x * s, y * s), Vector2(s, s))
			if engine.holes[y * engine.cols + x] == 1:
				_round_rect(r.grow(fw * 0.15), frame_col, s * 0.2)
			else:
				# board.draw_rect(r.grow(-1.0), FLOOR if classic else Color(0.1, 0.12, 0.2))
				# board.draw_rect(r.grow(-s * 0.08), FLOOR.lightened(0.08) if classic else Color(0.13, 0.15, 0.26))
				# Bevelled floor tile: dark seam, lit top-left edge, shaded bottom-right, light checker.
				var base := FLOOR if classic else Color(0.1, 0.12, 0.2)
				if (x + y) % 2 == 1:
					base = base.darkened(0.06)
				board.draw_rect(r, base.darkened(0.3))
				var inner := r.grow(-s * 0.035)
				board.draw_rect(inner, base.lightened(0.1))
				board.draw_rect(Rect2(inner.position + Vector2(s * 0.05, s * 0.05), inner.size - Vector2(s * 0.05, s * 0.05)), base.darkened(0.08))
				board.draw_rect(Rect2(inner.position + Vector2(s * 0.05, s * 0.05), inner.size - Vector2(s * 0.1, s * 0.1)), base)
	for lv in leaving:
		var e: float = clampf(lv.t / LEAVE_T, 0.0, 1.0)
		var a := 1.0 - smoothstep(0.45, 1.0, e)
		var pos: Vector2 = lv.from + lv.dir * (e * e * 3.2)
		var ad := Vector2(absf(lv.dir.x), absf(lv.dir.y))
		var st := Vector2.ONE + ad * e * 0.35 - Vector2(ad.y, ad.x) * e * 0.18
		var tb := _block_box(lv.cells, pos, s, o)
		for k in 3:  # speed trail behind the block
			var tr_ := Rect2(tb.position - lv.dir * s * 0.45 * (k + 1) * e, tb.size).grow(-s * 0.08 * (k + 1))
			board.draw_rect(tr_, Color(_col(int(lv.color)), 0.16 * a / (k + 1)))
		_draw_block(lv.cells, pos, int(lv.color), s, o, a, 0, 0, st)
	for bi in engine.blocks.size():
		var b: Dictionary = engine.blocks[bi]
		if b.gone:
			continue
		var p: Vector2 = vis.get(bi, Vector2(b.pos))
		# intro: each block pops in a beat after the one before
		var ik := clampf((intro_t - 0.12 - bi * 0.03) / 0.35, 0.0, 1.0)
		if ik <= 0.0:
			continue
		var sc := Fx.ease_out_back(ik)
		var lf := float(lift.get(bi, 0.0))
		sc *= 1.0 + 0.08 * lf
		if bi == hint_block and hint_t > 0.0:
			var bb := _block_box(b.cells, p, s, o)
			var hcol := Color.WHITE if classic else HomeKit.GOLD
			_glow(bb, hcol, 0.55 + 0.45 * sin(hint_t * 10.0), s * 0.45)
			sc *= 1.0 + 0.03 * sin(hint_t * 10.0)
		_draw_block(b.cells, p, int(b.color), s, o, 1.0, int(b.axis), int(b.lock), Vector2(sc, sc), lf * s * 0.1)
	if smash_t > 0.0:
		var k := smash_t / 0.4
		board.draw_arc(smash_at, s * (1.6 - 1.2 * k), 0, TAU, 32, Color(1, 0.85, 0.5, k), s * 0.12 * k)
	Fx.draw(board, particles)
	if flash_t > 0.0:
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color(1, 1, 1, 0.45 * flash_t / 0.6)
		fs.set_corner_radius_all(int(s * 0.35))
		board.draw_style_box(fs, area.grow(fw))
	if hammer_armed and playing:
		board.draw_rect(area, Color(1, 0.6, 0.1, 0.12))
		board.draw_rect(area, Color("ff9f1c"), false, 4.0)

## Soft coloured halo (StyleBox shadow: one draw call).
func _glow(r: Rect2, col: Color, k: float, size: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(col, clampf(k, 0.0, 1.0))
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(size * 0.4))
	sb.shadow_color = Color(col, 0.7 * clampf(k, 0.0, 1.0))
	sb.shadow_size = int(size)
	board.draw_style_box(sb, r.grow(3.0))

func _gate_rect(g: Dictionary, s: float, o: Vector2, fw: float) -> Rect2:
	var a := float(g.start) * s + s * 0.06
	var l := float(g.len) * s - s * 0.12
	match int(g.side):
		0: return Rect2(o + Vector2(a, -fw * 0.92), Vector2(l, fw * 0.84))
		1: return Rect2(o + Vector2(engine.cols * s + fw * 0.08, a), Vector2(fw * 0.84, l))
		2: return Rect2(o + Vector2(a, engine.rows * s + fw * 0.08), Vector2(l, fw * 0.84))
	return Rect2(o + Vector2(-fw * 0.92, a), Vector2(fw * 0.84, l))

func _arrow(c: Vector2, side: int, r: float, col: Color) -> void:
	var d := Vector2(Engine_.DIRS[side])
	var n := Vector2(-d.y, d.x)
	board.draw_colored_polygon(PackedVector2Array([c + d * r, c - d * r * 0.6 + n * r, c - d * r * 0.6 - n * r]), col)

func _block_box(cells: Array, p: Vector2, s: float, o: Vector2) -> Rect2:
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for cc in cells:
		mn = mn.min(Vector2(cc))
		mx = mx.max(Vector2(cc) + Vector2.ONE)
	return Rect2(o + (p + mn) * s, (mx - mn) * s)

## One toy brick: shadow, body (cells joined), a round stud per cell, the colour's
## mark, arrows for one-way blocks, chains + count for locked ones. Original drawing.
func _draw_block(cells: Array, p: Vector2, colour: int, s: float, o: Vector2, alpha: float, axis: int, lock: int, sc: Vector2 = Vector2.ONE, lift_px: float = 0.0) -> void:
	var xf := sc != Vector2.ONE or lift_px != 0.0
	if xf:
		var bc := _block_box(cells, p, s, o).get_center()
		board.draw_set_transform(bc - bc * sc + Vector2(0, -lift_px), 0.0, sc)
	_draw_block_body(cells, p, colour, s, o, alpha, axis, lock, lift_px)
	if xf:
		board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_block_body(cells: Array, p: Vector2, colour: int, s: float, o: Vector2, alpha: float, axis: int, lock: int, lift_px: float) -> void:
	var classic := _classic()
	var col := _col(colour)
	var m := s * 0.05
	var rad := s * 0.2
	var ow := maxf(2.0, s * 0.05)  # dark outline width
	for pass_i in 3:  # 0 shadow, 1 dark outline, 2 body
		for cc in cells:
			var r := Rect2(o + (p + Vector2(cc)) * s, Vector2(s, s)).grow(-m)
			if cells.has(cc + Vector2i(1, 0)):
				r.size.x += m * 2.0
			if cells.has(cc + Vector2i(0, 1)):
				r.size.y += m * 2.0
			if pass_i == 0:
				_round_rect(Rect2(r.position + Vector2(0, s * 0.07 + lift_px * 2.2), r.size).grow(s * 0.035 + lift_px * 0.4), Color(col.darkened(0.7), alpha * (1.0 - minf(0.5, lift_px / s * 3.0))), rad)
			elif pass_i == 1:
				if classic:
					_round_rect(r.grow(ow), Color(col.darkened(0.7), alpha), rad + ow)
				else:  # translucent skin: ring only, so the body isn't tinted
					var ob := StyleBoxFlat.new()
					ob.bg_color = Color(0, 0, 0, 0)
					ob.border_color = Color(col.darkened(0.7), alpha)
					ob.set_border_width_all(int(ceil(ow)))
					ob.set_corner_radius_all(int(rad + ow))
					ob.anti_aliasing = true
					board.draw_style_box(ob, r.grow(ow))
			else:
				# dark outer edge so each block's size and shape reads at a glance
				_round_rect(r.grow(s * 0.03), Color(col.darkened(0.6), alpha), rad)
				_round_rect(r, Color(col, alpha) if classic else Color(col, 0.22 * alpha), rad)
				if classic:
					# glossy upper half + darker lower lip: reads as a moulded plastic brick
					_round_rect(Rect2(r.position + Vector2(s * 0.06, s * 0.05), Vector2(r.size.x - s * 0.12, r.size.y * 0.42)), Color(col.lightened(0.22), alpha), rad * 0.8)
					_round_rect(Rect2(r.position + Vector2(0, r.size.y - s * 0.12), Vector2(r.size.x, s * 0.12)), Color(col.darkened(0.18), alpha), rad * 0.5)
				else:
					board.draw_rect(r, Color(col, alpha), false, 2.0)
	for cc in cells:
		var c := o + (p + Vector2(cc) + Vector2(0.5, 0.5)) * s
		if classic:
			_dot(board, c + Vector2(0, s * 0.03), s * 0.24, Color(col.darkened(0.25), alpha))
			_dot(board, c, s * 0.22, Color(col.lightened(0.12), alpha))
			_dot(board, c - Vector2(s * 0.06, s * 0.07), s * 0.07, Color(1, 1, 1, 0.35 * alpha))
		else:
			board.draw_arc(c, s * 0.2, 0, TAU, 20, Color(col, 0.7 * alpha), 2.0)
	var box := _block_box(cells, p, s, o)
	var font: Font = ThemeDB.fallback_font
	# var fs := int(s * 0.34)
	var c0 := o + (p + Vector2(cells[0]) + Vector2(0.5, 0.5)) * s
	# var mark: String = MARKS[colour % MARKS.size()]
	# var mw: float = font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# board.draw_string(font, c0 + Vector2(-mw / 2.0, fs * 0.36), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85 * alpha))
	# Colour-blind cue (STANDARDS §9): a small embossed shape on one stud instead of a font glyph.
	if show_marks and axis == 0 and lock == 0:
		_draw_mark(c0, s * 0.09, colour, Color(col.darkened(0.35), 0.8 * alpha) if classic else Color(col.lightened(0.4), alpha))
	if axis != 0:
		var cen := box.get_center()
		var dirs := [1, 3] if axis == Engine_.AXIS_H else [0, 2]
		var dv := Vector2(Engine_.DIRS[dirs[0]])
		board.draw_line(cen - dv * s * 0.25, cen + dv * s * 0.25, Color(1, 1, 1, 0.95 * alpha), 5.0)
		for d in dirs:
			_arrow(cen + Vector2(Engine_.DIRS[d]) * s * 0.3, d, s * 0.14, Color(1, 1, 1, 0.95 * alpha))
	if lock > 0:
		var chain := Color("cfd3da") if classic else Color("e0e0ff")
		var ins := box.grow(-s * 0.12)
		for seg in [[ins.position, ins.end], [Vector2(ins.end.x, ins.position.y), Vector2(ins.position.x, ins.end.y)]]:
			var a: Vector2 = seg[0]
			var b2: Vector2 = seg[1]
			var n := int(a.distance_to(b2) / (s * 0.16))
			for i in n + 1:
				board.draw_arc(a.lerp(b2, float(i) / maxf(1.0, n)), s * 0.06, 0, TAU, 10, Color(chain.darkened(0.3), alpha), 3.0)
		var cen := box.get_center()
		_dot(board, cen, s * 0.26, Color("f5c518"))
		board.draw_arc(cen, s * 0.26, 0, TAU, 24, Color("8a6d00"), 3.0)
		var t := str(lock)
		var tf := int(s * 0.36)
		var tw: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x
		board.draw_string(font, cen + Vector2(-tw / 2.0, s * 0.13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tf, INK)

## Colour-blind marks, one per colour: dot, square, triangle, diamond, plus, ring, bar, cross.
func _draw_mark(c: Vector2, m: float, k: int, col: Color) -> void:
	match k % 8:
		0:
			_dot(board, c, m, col)
		1:
			board.draw_rect(Rect2(c - Vector2(m, m) * 0.85, Vector2(m, m) * 1.7), col)
		2:
			board.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -m * 1.1), c + Vector2(m, m * 0.8), c + Vector2(-m, m * 0.8)]), col)
		3:
			board.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -m * 1.2), c + Vector2(m, 0), c + Vector2(0, m * 1.2), c + Vector2(-m, 0)]), col)
		4:
			board.draw_rect(Rect2(c - Vector2(m, m * 0.32), Vector2(m * 2, m * 0.64)), col)
			board.draw_rect(Rect2(c - Vector2(m * 0.32, m), Vector2(m * 0.64, m * 2)), col)
		5:
			board.draw_arc(c, m * 0.8, 0, TAU, 20, col, maxf(1.5, m * 0.4))
		6:
			board.draw_rect(Rect2(c - Vector2(m * 1.1, m * 0.4), Vector2(m * 2.2, m * 0.8)), col)
		_:
			board.draw_line(c - Vector2(m, m), c + Vector2(m, m), col, maxf(2.0, m * 0.55))
			board.draw_line(c + Vector2(-m, m), c + Vector2(m, -m), col, maxf(2.0, m * 0.55))

func _round_rect(r: Rect2, col: Color, radius: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	board.draw_style_box(sb, r)

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y * 0.2, 34.0)
	var o := c.size / 2.0 - Vector2(2.5 * k, 2.0 * k)
	var parts := [[0, 0, 2, 2], [2, 0, 2, 1], [0, 2, 1, 2], [3, 1, 1, 3], [1, 2, 2, 1]]
	var cols := [HomeKit.PINK, HomeKit.GOLD, HomeKit.CYAN, HomeKit.LIME, HomeKit.PURPLE]
	HomeKit.glow_rect(c, Rect2(o - Vector2(k, k) * 0.4, Vector2(4.8 * k, 4.8 * k)), Color("9aa3b1"), 2.0, 0.0)
	for i in parts.size():
		var p: Array = parts[i]
		var rect := Rect2(o + Vector2(p[1] * k, p[0] * k), Vector2(p[3] * k, p[2] * k)).grow(-3.0)
		HomeKit.glow_rect(c, rect, cols[i], 2.0, 0.25)
	# a pink gate on the right frame and a pink block sliding out of it
	HomeKit.glow_rect(c, Rect2(o + Vector2(4.4 * k, 0.1 * k), Vector2(0.25 * k, 1.8 * k)), HomeKit.PINK, 3.0, 0.8)
	HomeKit.glow_rect(c, Rect2(o + Vector2(5.0 * k, 0.15 * k), Vector2(1.0 * k, 1.7 * k)), HomeKit.PINK, 2.0, 0.15)

# ---------- input ----------

func _on_board_input(event: InputEvent) -> void:
	if not playing:
		return
	# Mouse events only: phones send touches as emulated mouse too (CLAUDE.md gotcha).
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var bi := engine.block_at(_cell_at(event.position))
			if hammer_armed:
				if bi >= 0:
					started = true
					_smash(bi)
				return
			if bi < 0:
				return
			if not engine.can_move(bi):
				shake_t = 0.25
				_sfx("invalid")
				_feedback(tr("Chained: %d more blocks must get out first.") % int(engine.blocks[bi].lock), _soft())
				board.queue_redraw()
				return
			started = true
			drag_block = bi
			drag_from_px = event.position
			drag_from_pos = engine.blocks[bi].pos
		else:
			drag_block = -1
	elif event is InputEventMouseMotion and drag_block >= 0:
		_drag_to(event.position)

## Moves the dragged block toward the finger one cell at a time; it stops at the
## first block or wall in the way (trying the other axis first).
func _drag_to(px: Vector2) -> void:
	var bi := drag_block
	var s := _cell()
	var want: Vector2i = drag_from_pos + Vector2i(roundi((px.x - drag_from_px.x) / s), roundi((px.y - drag_from_px.y) / s))
	var guard := 0
	while engine.can_move(bi) and engine.blocks[bi].pos != want and guard < 24:
		guard += 1
		var d: Vector2i = want - engine.blocks[bi].pos
		var order: Array = []
		if absi(d.x) >= absi(d.y):
			order = [1 if d.x > 0 else 3]
			if d.y != 0:
				order.append(2 if d.y > 0 else 0)
		else:
			order = [2 if d.y > 0 else 0]
			if d.x != 0:
				order.append(1 if d.x > 0 else 3)
		var moved := false
		for dir in order:
			if engine.step(bi, dir):
				moved = true
				_sfx("tick")
				break
		if not moved:
			break
		var gi := engine.exit_now(bi)
		if gi >= 0:
			_escape(bi, gi)
			return
	board.queue_redraw()

func _escape(bi: int, gi: int) -> void:
	var b: Dictionary = engine.blocks[bi]
	var dir := Vector2(Engine_.DIRS[int(engine.gates[gi].side)])
	leaving.append({"cells": b.cells.duplicate(), "color": b.color, "from": vis.get(bi, Vector2(b.pos)),
		"dir": dir, "t": 0.0})
	var s := _cell()
	var gr := _gate_rect(engine.gates[gi], s, _origin(), s * 0.5)
	gate_flash[gi] = 0.5
	Fx.burst(particles, gr.get_center(), dir, _col(int(b.color)), 18, s * 6.0, s * 0.2, 1.0)
	Fx.burst(particles, gr.get_center(), dir, Color.WHITE, 6, s * 4.0, s * 0.12, 0.6)
	lift.erase(bi)
	engine.remove(bi)
	drag_block = -1
	vis.erase(bi)
	if hint_block == bi:
		hint_t = 0.0
	_sfx("whoosh")
	_buzz(20)
	if info:
		info.add("Blocks escaped")
	_after_change()

func _smash(bi: int) -> void:
	hammer_armed = false
	var b: Dictionary = engine.blocks[bi]
	smash_at = _block_box(b.cells, Vector2(b.pos), _cell(), _origin()).get_center()
	smash_t = 0.4
	shake_t = 0.25
	var s := _cell()
	for cc in b.cells:
		Fx.burst(particles, _origin() + (Vector2(b.pos) + Vector2(cc) + Vector2(0.5, 0.5)) * s, Vector2.ZERO, _col(int(b.color)), 7, s * 5.0, s * 0.26, PI, s * 14.0)
	Fx.burst(particles, smash_at, Vector2.ZERO, Color(1, 0.9, 0.6), 10, s * 7.0, s * 0.1, PI)
	engine.remove(bi)
	vis.erase(bi)
	_sfx("explode")
	_buzz(40)
	_clear_feedback()
	_after_change()

func _after_change() -> void:
	_update_hud()
	board.queue_redraw()
	if engine.solved():
		_on_solved()
	else:
		_save_game()

# ---------- helps (STANDARDS §17) ----------

func _on_help(action: Callable) -> void:
	if playing:
		home.try_help(action)

func _help_time() -> bool:
	if not playing or mode == "zen":
		return false
	time_left += EXTRA_TIME
	helps_used += 1
	warned = false
	_feedback(tr("+%d seconds!") % EXTRA_TIME, _soft())
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

func _help_hammer() -> bool:
	if not playing or hammer_armed or engine.solved():
		return false
	hammer_armed = true
	helps_used += 1
	_feedback(tr("🔨 Tap a block to smash it."), _soft(), 0.0)
	_sfx("powerup")
	_save_progress()
	board.queue_redraw()
	return true

func _help_hint() -> bool:
	if not playing or engine.solved():
		return false
	var h := engine.hint()
	if h.is_empty():
		return false
	hint_block = int(h[0])
	hint_t = 3.0
	helps_used += 1
	_sfx("powerup")
	return true

## "Time's up" → ⏳: back into the same board with 30 more seconds.
func _lose_more_time() -> void:
	lose_dialog.visible = false
	playing = true
	if not home.try_help(_help_time):
		playing = false
		lose_dialog.visible = true

# ---------- clock + animation ----------

func _process(delta: float) -> void:
	var redraw := false
	if playing and engine.rows > 0 and not engine.solved():
		if started:
			elapsed += delta
		if mode != "zen" and started:
			time_left -= delta
			if time_left <= 10.0 and not warned:
				warned = true
				_sfx("notify")
			if time_left <= 0.0:
				_time_up()
		_update_hud()
	for bi in engine.blocks.size():
		var b: Dictionary = engine.blocks[bi]
		if b.gone:
			continue
		var target := Vector2(b.pos)
		var cur: Vector2 = vis.get(bi, target)
		if cur != target:
			cur = cur.lerp(target, minf(1.0, delta * 22.0))
			if cur.distance_to(target) < 0.01:
				cur = target
			vis[bi] = cur
			redraw = true
	anim_t += delta
	if intro_t < 3.0:
		intro_t += delta
		redraw = true
	for bi in engine.blocks.size():
		var want := 1.0 if bi == drag_block else 0.0
		var lf := float(lift.get(bi, 0.0))
		if lf != want:
			lf = move_toward(lf, want, delta * 8.0)
			lift[bi] = lf
			redraw = true
	if drag_block >= 0:
		redraw = true  # gate pulse
	if not particles.is_empty():
		particles = Fx.step(particles, delta)
		redraw = true
	for gk in gate_flash.keys():
		gate_flash[gk] = float(gate_flash[gk]) - delta
		if gate_flash[gk] <= 0.0:
			gate_flash.erase(gk)
		redraw = true
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - delta)
		redraw = true
	var tot := maxf(1.0, float(total_blocks))
	var want_p := 1.0 - float(engine.left()) / tot if engine.rows > 0 else 0.0
	if absf(prog_shown - want_p) > 0.001:
		prog_shown = lerpf(prog_shown, want_p, minf(1.0, delta * 8.0))
		prog_bar.queue_redraw()
	var low := playing and mode != "zen" and started and time_left <= 10.0
	danger = move_toward(danger, 1.0 if low else 0.0, delta * 2.0)
	(fx_bg.material as ShaderMaterial).set_shader_parameter("danger", danger)
	if low and time_chip:
		var pk := 1.0 + 0.08 * maxf(0.0, sin(anim_t * TAU))
		time_chip.scale = Vector2(pk, pk)
	elif time_chip and time_chip.scale != Vector2.ONE:
		time_chip.scale = Vector2.ONE
	for lv in leaving:
		lv.t += delta
	if not leaving.is_empty():
		leaving = leaving.filter(_still_leaving)
		redraw = true
	for v in ["hint_t", "shake_t", "smash_t"]:
		if get(v) > 0.0:
			set(v, maxf(0.0, get(v) - delta))
			redraw = true
	if redraw:
		board.queue_redraw()

const LEAVE_T := 0.42

func _still_leaving(l: Dictionary) -> bool:
	return l.t < LEAVE_T

func _time_up() -> void:
	time_left = 0.0
	playing = false
	drag_block = -1
	_sfx("lose")
	SaveUtil.delete(SAVE_PATH)  # no Resume into a board with no time left
	_save_progress()
	if info and info.has_method("fail"):
		info.fail()  # [NEW 2026-12-02] a failed try of this level (STANDARDS §6b)
	lose_dialog.get_meta("message_label").text = tr("Blocks left: %d") % engine.left()
	lose_dialog.visible = true
	_update_hud()

# ---------- win ----------

## 3 ★ = half the clock left and no help; 2 ★ = a quarter left; 1 ★ = out in time.
func _stars() -> int:
	if mode == "zen":
		return 0
	var frac := time_left / maxf(1.0, float(engine.time_limit))
	if frac >= 0.5 and helps_used == 0:
		return 3
	if frac >= 0.25:
		return 2
	return 1

func _on_solved() -> void:
	playing = false
	drag_block = -1
	hammer_armed = false
	_sfx("win")
	SaveUtil.delete(SAVE_PATH)
	if helps_used > 0:   # one rule for everybody: it opens the next level, no stars and no records
		if mode == "levels":
			progress.next = maxi(int(progress.next), mini(level + 1, Gen.LEVELS))
			_save_progress()
		var ht := int(elapsed)
		end_dialog.get_meta("message_label").text = tr("Time %d:%02d") % [ht / 60, ht % 60] + "\n" + tr("Solved with a hint: no records.")
		how_btn.visible = false
		var htw := create_tween()
		htw.tween_interval(1.1)
		htw.tween_callback(_show_end)
		_update_hud()
		board.queue_redraw()
		return
	var stars := _stars()
	var note := ""
	match mode:
		"levels":
			var key := str(level)
			progress.stars[key] = maxi(int(progress.stars.get(key, 0)), stars)
			progress.next = maxi(int(progress.next), mini(level + 1, Gen.LEVELS))
			note = "★".repeat(stars) + "☆".repeat(3 - stars)
		"daily":
			if int(progress.get("daily_day", -1)) != day:
				progress.daily_streak = int(progress.get("daily_streak", 0)) + 1 if int(progress.get("daily_day", -1)) == day - 1 else 1
				progress.daily_day = day
			note = tr("Daily streak: %d") % int(progress.daily_streak)
	_save_progress()
	if info:
		info.add("Boards cleared")
		if mode == "levels":
			info.high("Levels cleared", _levels_done())
			info.high("Stars", _total_stars())
		if mode == "daily":
			info.high("Daily streak", int(progress.daily_streak))
		if stars == 3:
			info.add("3-star clears")
		info.celebrate(tr("All out!"))
	var t := int(elapsed)
	var msg := tr("Time %d:%02d") % [t / 60, t % 60]
	if note != "":
		msg += "\n" + note
	end_dialog.get_meta("message_label").text = msg
	how_btn.visible = mode == "levels" and stars < 3
	if how_btn.visible:
		tip_dialog.get_meta("message_label").text = _improve_text(stars)
	# [NEW 2026-12-02] STANDARDS §6b: own confetti only with the earned show
	# (after > 5 fails); older APKs (no big_win) keep it.
	if info == null or info.get("big_win") != false:
		_celebrate()
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_callback(_show_end)
	_update_hud()
	board.queue_redraw()

func _celebrate() -> void:
	flash_t = 0.6
	var s := _cell()
	var top := Vector2(board.size.x / 2.0, _origin().y)
	for i in 70:
		var c := _col(randi() % TOY.size())
		Fx.burst(particles, top + Vector2(randf_range(-2.0, 2.0) * s, 0), Vector2.UP, c, 1, s * 14.0, s * 0.22, 1.1, s * 22.0)
	for q in particles:
		q.life *= 2.2
		q.max *= 2.2

func _show_end() -> void:
	if engine.solved() and not playing:
		end_dialog.visible = true

## Why the missing stars were missed, and what to do differently.
func _improve_text(stars: int) -> String:
	var frac := time_left / maxf(1.0, float(engine.time_limit))
	var lines: Array = []
	if stars < 3:
		if helps_used > 0:
			lines.append(tr("3 ★ needs a clear with no help: you used ⏳ / 🔨 / 💡 %d time(s).") % helps_used)
		if frac < 0.5:
			lines.append(tr("3 ★ also needs half the clock left: you finished with %d%%.") % int(frac * 100.0))
	if stars < 2:
		lines.append(tr("2 ★ needs a quarter of the clock left. Move first the blocks that nothing blocks, and plan the order before you drag."))
	return "\n".join(lines)

func _show_tip() -> void:
	tip_dialog.visible = true

func _add_game_options(body: Control) -> void:
	extras.options(body)
	body.add_child(home.section("Colour-blind shapes"))
	body.add_child(home.choice_row(["Off", "On"], 1 if show_marks else 0, _on_marks_pick))
	body.add_child(HomeKit.label(tr("Draws a small shape (dot, square, triangle…) on each block and gate of the same colour."), 21, HomeKit.DIM, true))

func _on_marks_pick(i: int) -> void:
	show_marks = i == 1
	progress.marks = show_marks
	_save_progress()
	if board:
		board.queue_redraw()

## Levels cleared (the leaderboard number). It counted a run from level 1 before 2026-12-25: one level
## passed with a hint would have stopped it for good.
func _levels_done() -> int:
	return _stars_cleared()

func _total_stars() -> int:
	var t := 0
	for k in progress.stars:
		t += int(progress.stars[k])
	return t

# ---------- puzzles ----------

static func _today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)

func _level_puzzle(lvl: int) -> Dictionary:
	if levels_cache.is_empty() and FileAccess.file_exists(LEVELS_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
		if data is Array:
			levels_cache = data
	if lvl - 1 < levels_cache.size() and levels_cache[lvl - 1] is Dictionary:
		return levels_cache[lvl - 1].duplicate(true)
	return Gen.generate(lvl, Gen.seed_for(lvl), true)

func _start_levels() -> void:
	_start_level(clampi(int(progress.get("next", 1)), 1, Gen.LEVELS))

func _start_level(lvl: int) -> void:
	mode = "levels"
	level = lvl
	_begin(_level_puzzle(lvl))
	# [NEW 2026-12-02] STANDARDS §6b: fails per level decide the win show.
	if info and info.has_method("level_start"):
		info.level_start(lvl)
	if lvl == 1 and not progress.stars.has("1"):
		_feedback(tr("Drag a block to the gate of its colour."), _soft(), 0.0)

func _start_daily() -> void:
	mode = "daily"
	day = _today()
	_begin(Gen.generate(150, day * 7919 + 13, true))

func _start_zen(i: int) -> void:
	mode = "zen"
	zen_tier = i
	var base: int = ZEN[i][1]
	_begin(Gen.generate(clampi(base + randi_range(-15, 15), 1, Gen.LEVELS), randi(), true))

func _begin(p: Dictionary) -> void:
	SaveUtil.delete(SAVE_PATH)
	puzzle_start = p.duplicate(true)
	engine.load_puzzle(p)
	time_left = float(engine.time_limit)
	elapsed = 0.0
	helps_used = 0
	_begin_play()

func _begin_play() -> void:
	playing = true
	started = elapsed > 0.0
	warned = false
	hint_t = 0.0
	drag_block = -1
	vis.clear()
	leaving.clear()
	particles.clear()
	gate_flash.clear()
	lift.clear()
	intro_t = 0.0
	flash_t = 0.0
	total_blocks = engine.blocks.size()
	prog_shown = 1.0 - float(engine.left()) / maxf(1.0, float(total_blocks))
	board.pivot_offset = board.size / 2.0
	board.scale = Vector2(0.94, 0.94)
	board.modulate.a = 0.0
	var tw := board.create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(board, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(board, "modulate:a", 1.0, 0.25)
	end_dialog.visible = false
	lose_dialog.visible = false
	_clear_feedback()
	if hammer_armed:
		_feedback(tr("🔨 Tap a block to smash it."), _soft(), 0.0)
	_update_hud()
	board.queue_redraw()
	_save_game()

func _next_puzzle() -> void:
	match mode:
		"levels":
			_start_level(mini(level + 1, Gen.LEVELS))
		"zen":
			_start_zen(zen_tier)
		_:
			_start_levels()

func _restart() -> void:
	if puzzle_start.is_empty():
		_start_levels()
		return
	_begin(puzzle_start.duplicate(true))

func _rest_top_bar() -> void:
	var a := 0.0 if end_dialog.visible or lose_dialog.visible or tip_dialog.visible else 1.0
	hud_panel.modulate.a = a
	time_chip.modulate.a = a

func _on_pause() -> void:
	drag_block = -1
	home.pause()

func _go_home() -> void:
	home.go_home()

# ---------- feedback ----------

func _soft() -> Color:
	return Color("1d4f96") if _classic() and extras.shown() == 0 else Color(0.95, 0.88, 0.6)

## `secs` 0 keeps the text until something replaces it.
func _feedback(text: String, col: Color, secs: float = 3.0) -> void:
	feedback_label.text = text
	feedback_label.add_theme_color_override("font_color", col)
	feedback_label.scale = Vector2(0.85, 0.85)
	feedback_label.modulate.a = 0.0
	var tw := feedback_label.create_tween().set_parallel()
	tw.tween_property(feedback_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(feedback_label, "modulate:a", 1.0, 0.15)
	feedback_timer.stop()
	if secs > 0.0:
		feedback_timer.start(secs)

func _clear_feedback() -> void:
	if hammer_armed and playing:
		return
	feedback_label.text = ""

# ---------- save / progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	progress = d if d is Dictionary else {}
	if not progress.has("stars") or not progress.stars is Dictionary:
		progress.stars = {}
	if not progress.has("next"):
		progress.next = 1
	show_marks = bool(progress.get("marks", false))
	hammer_armed = bool(progress.get("hammer", false))  # a paid-for 🔨 waits for the next board

func _save_progress() -> void:
	progress.hammer = hammer_armed
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(_stars_cleared(), Gen.LEVELS)

## Cloud vs device (STANDARDS §18): the copy with more levels cleared (then stars) wins.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	if not st is Dictionary:
		return 0
	var n := 0
	var total := 0
	for k in st:
		if int(st[k]) > 0:
			n += 1
			total += int(st[k])
	return n * 4 + total

func _stars_cleared() -> int:
	var n := 0
	for k in progress.get("stars", {}):
		if int(progress.stars[k]) > 0:
			n += 1
	return n

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if engine == null or not playing or engine.rows == 0 or engine.solved():
		return
	SaveUtil.write(SAVE_PATH, {"state": engine.to_dict(), "start": puzzle_start, "mode": mode, "level": level,
		"zen": zen_tier, "day": day, "time_left": time_left, "elapsed": elapsed, "helps": helps_used})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	if str(d.get("mode", "")) == "levels":
		return tr("Level %d") % int(d.get("level", 1))
	return ""

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not d.get("state") is Dictionary or not engine.load_puzzle(d.state):
		_start_levels()
		return
	puzzle_start = d.start if d.get("start") is Dictionary else {}
	mode = str(d.get("mode", "levels"))
	level = int(d.get("level", 1))
	zen_tier = clampi(int(d.get("zen", 0)), 0, ZEN.size() - 1)
	day = int(d.get("day", 0))
	time_left = float(d.get("time_left", engine.time_limit))
	elapsed = float(d.get("elapsed", 0.0))
	helps_used = int(d.get("helps", 0))
	_begin_play()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

# ---------- level select [NEW 2026-11-24, owner: replay without losing progress] ----------

func _open_level_select() -> void:
	var parts: Array = home.card("📋 Level Select")
	var body: VBoxContainer = parts[1]
	var grid := GridContainer.new()
	grid.columns = 10 if extras.is_wide else 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for n in range(1, _reached_level() + 1):
		var b := Button.new()
		var st := int(progress.stars.get(str(n), 0))
		b.text = str(n) if st == 0 else "%d\n%s" % [n, "★".repeat(st)]
		b.custom_minimum_size = Vector2(0, 70)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HomeKit.bare_button(b, HomeKit.BUTTON)   # §19f: bare numbers with their stars, no grid of boxes
		b.pressed.connect(_pick_level.bind(n, parts[0]))
		grid.add_child(b)
	home.show_card(parts[0])

func _pick_level(n: int, card: Control) -> void:
	home.close_card(card)
	SaveUtil.delete(SAVE_PATH)
	home.play_now(_start_level.bind(n))

func _reached_level() -> int:
	return clampi(int(progress.get("next", 1)), 1, Gen.LEVELS)

# A round dot drawn as a picture: each draw_circle is its own draw call and costs about 0.1 ms (CLAUDE.md, Gotchas).
var _dot_tex: ImageTexture

func _dot(cv: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if _dot_tex == null:
		var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				im.set_pixel(x, y, Color(1, 1, 1, clampf(31.5 - Vector2(x - 31.5, y - 31.5).length(), 0.0, 1.0)))
		im.generate_mipmaps()
		_dot_tex = ImageTexture.create_from_image(im)
	cv.draw_texture_rect(_dot_tex, Rect2(c - Vector2(r, r) * 1.03, Vector2(r, r) * 2.06), false, col)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_start_level.bind(30))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_start_level(1)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for b in engine.blocks:
		b.gone = true
	_on_solved()
