extends Control

## Cannon Duel: turn-based artillery on hilly ground that blows apart.
## Aim by dragging on the field (or the angle / power buttons), mind the
## wind, fire. Vs the computer (3 levels) or two players on one phone.
##
## Look pass 2026-12-14 (owner: "sleek, lean, easy to understand" + visual overhaul): two looks the
## Skull Mode badge flips between -- Classic (a dusk battlefield: painted sky, hazy hills, grass and
## earth, iron cannons) and Skull (the neon night the game always had). Painted sky shader, parallax
## hills, gradient ground in one triangle array, smoke / flash / debris / shockwave effects, wind you
## can see, armour plates and a wind gauge in the top bar, an end card. Rules, scoring, CPU and
## controls are unchanged. Menus: cannon_duel_carousel.gd (carousel standard, games/cannon_duel/MENU_MAP.md).
## Draw cost (CLAUDE.md gotchas): circles are textures (draw_texture_rect), the ground is one
## triangle array, sparks / wind are one multiline each; the hills redraw only on resize / skin.

const CdEngine = preload("res://scripts/games/cannon_duel/cannon_duel_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md) until 2026-12-14; now the carousel.
const MenuStyles = preload("res://scripts/games/cannon_duel/menu_styles.gd")
const Carousel = preload("res://scripts/games/cannon_duel/cannon_duel_carousel.gd")
const HomeKit = preload("res://scripts/games/cannon_duel/home_kit.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/cannon_duel/cannon_duel_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://cannon_duel_save.json"
const SoundLib = preload("res://scripts/games/cannon_duel/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md); others fall back to Sfx.
const LIB_SOUNDS := {"shoot": "scifi/low_frequency_explosion", "explode": "scifi/explosion_crunch"}
const TITLE_FONT := "res://games/cannon_duel/title.ttf"

const LEVELS := ["Easy", "Normal", "Hard"]
const LEVEL_KEYS := ["easy", "normal", "hard"]
## Skull look's player colours (the neon look the game shipped with); Classic has its own (SKINS).
const P_COLORS := [Color("29e6ff"), Color("ff2bd6")]
const GROUND := Color("9b4dff")
const SHELL := Color("ffae2b")
const ANGLE_RATE := 45.0
const POWER_RATE := 32.0

## The two looks. Classic = dusk battlefield, voodoo = Skull Mode's neon night.
const SKINS := {
	"classic": {
		"sky": [Color("1c3766"), Color("5e7fb5"), Color("f0a868")], "sun": Color("ffd08a"), "sun_pos": Vector2(0.76, 0.5),
		"stars": 0.0, "cloud": Color(1.0, 0.86, 0.78, 0.55),
		"hills": [Color("7a8db8"), Color("51668f")], "rim": Color(0, 0, 0, 0), "haze": Color(0.98, 0.78, 0.6, 0.22),
		"grass": Color("8cc63f"), "edge": Color("b5e061"), "dirt": Color("6e4c2f"), "deep": Color("24170f"),
		"strata": Color(0, 0, 0, 0.13), "pebble": Color("8a6a4a"),
		"players": [Color("2f7de1"), Color("e5483b")], "iron": Color("2c3138"),
		"shell": Color("1f2226"), "trail": Color(1.0, 0.82, 0.55, 0.55), "flash": Color("ffd27a"), "fire": Color("ff7a2a"),
		"smoke": Color(0.42, 0.4, 0.38), "mote": Color(1, 1, 1, 0.45), "ink": Color("1a1206"),
		"panel": Color(0.06, 0.05, 0.05, 0.82), "panel_edge": Color("f0a868"),
	},
	"voodoo": {
		"sky": [Color("03020a"), Color("150a30"), Color("47114f")], "sun": Color("ff2bd6"), "sun_pos": Vector2(0.24, 0.46),
		"stars": 1.0, "cloud": Color(0.55, 0.2, 0.75, 0.35),
		"hills": [Color("261147"), Color("170a31")], "rim": Color("9b4dff"), "haze": Color(0.7, 0.2, 0.9, 0.16),
		"grass": Color("5a2a9e"), "edge": Color("c77dff"), "dirt": Color("1f0d3d"), "deep": Color("05020c"),
		"strata": Color(0.61, 0.3, 1.0, 0.14), "pebble": Color("3a1d6b"),
		"players": P_COLORS, "iron": Color("0c0a18"),
		"shell": Color("fff6e0"), "trail": Color(1.0, 0.68, 0.17, 0.6), "flash": Color("ffae2b"), "fire": Color("ff2bd6"),
		"smoke": Color(0.32, 0.18, 0.45), "mote": Color(0.6, 1.0, 0.3, 0.4), "ink": Color("05020c"),
		"panel": Color(0.03, 0.02, 0.07, 0.86), "panel_edge": Color("9b4dff"),
	},
}

const SKY_SHADER := """
shader_type canvas_item;
uniform vec4 top_col : source_color;
uniform vec4 mid_col : source_color;
uniform vec4 low_col : source_color;
uniform vec4 sun_col : source_color;
uniform vec4 cloud_col : source_color;
uniform vec2 sun_pos = vec2(0.76, 0.5);
uniform float stars = 0.0;
uniform float aspect = 1.8;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float y = UV.y;
	vec3 c = mix(top_col.rgb, mid_col.rgb, smoothstep(0.0, 0.5, y));
	c = mix(c, low_col.rgb, smoothstep(0.42, 0.78, y));
	vec2 p = vec2(UV.x, y * aspect);
	vec2 sp = vec2(sun_pos.x, sun_pos.y * aspect);
	float d = distance(p, sp);
	c += sun_col.rgb * (0.5 * exp(-d * d * 30.0) + 0.18 * exp(-d * 4.0));
	c = mix(c, mix(sun_col.rgb, vec3(1.0), 0.55), smoothstep(0.052, 0.046, d));
	if (stars > 0.0) {
		vec2 g = UV * vec2(70.0, 70.0 * aspect);
		float h = hash(floor(g));
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 40.0);
		float s = step(0.986, h) * smoothstep(0.5, 0.1, length(fract(g) - 0.5)) * tw;
		c += vec3(s) * stars * (1.0 - smoothstep(0.2, 0.7, y));
	}
	vec2 q = vec2(UV.x * 2.6 + TIME * 0.006, y * 7.0);
	float n = noise(q) * 0.55 + noise(q * 2.1 + 3.7) * 0.3 + noise(q * 4.3 + 9.1) * 0.15;
	float band = smoothstep(0.08, 0.26, y) * (1.0 - smoothstep(0.34, 0.56, y));
	c = mix(c, cloud_col.rgb, smoothstep(0.52, 0.8, n) * band * cloud_col.a);
	COLOR = vec4(c, 1.0);
}
"""

const LOOK_PATH := "user://cannon_duel_look.json"
## Colours for your own cannon (subscribers, looks only, against the computer).
const PAINTS := [["Classic", null], ["Gold", Color("ffc83c")], ["Violet", Color("b06aff")]]
var paint := 0             # ⚙ Options

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var cpu_level: int = 1      # -1 = two players
var started := false
var demo := false           # the Landing's attract battle (no stats, no save, no sound)
var result_recorded := false
var phase := "aim"          # aim, fly, settle, cpu, over
var phase_t: float = 0.0
var cpu_plan: Dictionary = {}
var held: Dictionary = {}   # "a-", "a+", "p-", "p+", "l", "r" -> true
var booms: Array = []       # [pos, radius, age]
var sparks: Array = []      # [pos, vel, life, color]
var puffs: Array = []       # smoke: [pos, vel, age, life, r0, r1, color]
var debris: Array = []      # earth chunks: [pos, vel, life, size]
var floaters: Array = []    # damage numbers: [pos, text, age, color]
var motes: Array = []       # wind dust: [pos, speed]
var pebbles: Array = []     # stones in the earth: [world pos, size]
var shake: float = 0.0
var banner := ""
var banner_t: float = 0.0
var dragging := false
var skin := "classic"
var pal: Dictionary = SKINS["classic"]
var clock := 0.0
## Camera lift: 1 on the Landing (the battle sits above the menu buttons), glides to 0 when play starts.
var lift := 0.0
var drawn_lift := -1.0
var recoil := [0.0, 0.0]
var flash := [0.0, 0.0]
var disp_y := [0.0, 0.0]    # where each cannon is drawn (falls smoothly onto new ground)
var disc_soft: Texture2D
var disc_hard: Texture2D
var ring_tex: Texture2D
var title_font: Font

var sky: ColorRect
var sky_mat: ShaderMaterial
var hills: Control
var field: Control
var plates: Array = []
var wind_gauge: Control
var readout: Control
var top_bar: Control
var console: Control
var weapon_btn: Button
var fire_btn: Button
var panel: Control
var rows: BoxContainer
var end_card: Control
var end_title: Label
var end_info: Label

func _ready() -> void:
	preload("res://scripts/games/cannon_duel/cannon_duel_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CdEngine.new()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		paint = clampi(int(look.get("paint", 0)), 0, PAINTS.size() - 1)
	engine.reset()
	disc_soft = _disc(64, 0)
	disc_hard = _disc(64, 1)
	ring_tex = _disc(128, 2)
	if ResourceLoader.exists(TITLE_FONT):
		title_font = load(TITLE_FONT)
	else:
		title_font = ThemeDB.fallback_font
	_after_reset()
	_build_ui()
	_music("prepare", "lively", 1)
	_start_demo()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			home.pause()

## A white disc texture: 0 = soft glow, 1 = solid (antialiased edge), 2 = ring.
static func _disc(sz: int, kind: int) -> Texture2D:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := (sz - 1) / 2.0
	for y in sz:
		for x in sz:
			var d := Vector2(x - c, y - c).length() / (sz / 2.0)
			var a := 0.0
			match kind:
				0:
					a = pow(clampf(1.0 - d, 0.0, 1.0), 1.7)
				1:
					a = clampf((1.0 - d) * sz * 0.5, 0.0, 1.0)
				_:
					a = exp(-pow((d - 0.84) / 0.09, 2.0))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	# add_child(HomeKit.backdrop())  (2026-12-14: the painted sky below replaces the kit backdrop)
	sky = ColorRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	sky.material = sky_mat
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.resized.connect(_sky_aspect)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 12)
	top.add_theme_constant_override("margin_right", 12)
	root.add_child(top)
	top_bar = top
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	top.add_child(bar)
	var pause_btn := _console_button("⏸", Color("8fa6d8"), 30)
	pause_btn.custom_minimum_size = Vector2(76, 76)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: only Fire keeps a box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	for i in 2:
		var pl := Plate.new(self, i)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.custom_minimum_size = Vector2(0, 76)
		plates.append(pl)
		if i == 1:
			wind_gauge = WindGauge.new(self)
			wind_gauge.custom_minimum_size = Vector2(150, 76)
			bar.add_child(wind_gauge)
		bar.add_child(pl)

	var fm := MarginContainer.new()
	fm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(fm)
	field = Control.new()
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(_on_field_resized)
	fm.add_child(field)
	hills = Hills.new(self)
	hills.show_behind_parent = true
	field.add_child(hills)
	hills.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The console: a glass panel along the bottom with the readout and the controls (unchanged).
	var con := PanelContainer.new()
	con.name = "Console"
	root.add_child(con)
	console = con
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 26)
	cm.add_theme_constant_override("margin_top", 10)
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_right", 12)
	con.add_child(cm)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 10)
	cm.add_child(panel)
	readout = Readout.new(self)
	readout.custom_minimum_size = Vector2(0, 46)
	panel.add_child(readout)
	rows = BoxContainer.new()   # tall: two rows; wide: one, so the battlefield keeps its height (_layout)
	rows.vertical = true
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var row1 := HBoxContainer.new()
	row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_theme_constant_override("separation", 10)
	rows.add_child(row1)
	row1.add_child(_hold_button("◀ ⛽", "l", 130, HomeKit.BLUE))
	weapon_btn = _console_button("", Color("b07dff"), 26)
	weapon_btn.custom_minimum_size.y = 76
	weapon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bare(weapon_btn, Color("d0b0ff"), 30)
	weapon_btn.pressed.connect(_on_weapon)
	row1.add_child(weapon_btn)
	row1.add_child(_hold_button("⛽ ▶", "r", 130, HomeKit.BLUE))
	var row2 := HBoxContainer.new()
	row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_theme_constant_override("separation", 10)
	rows.add_child(row2)
	row2.add_child(_hold_button("∠−", "a-", 96, HomeKit.CYAN))
	row2.add_child(_hold_button("∠+", "a+", 96, HomeKit.CYAN))
	row2.add_child(_hold_button("⚡−", "p-", 96, HomeKit.LIME))
	row2.add_child(_hold_button("⚡+", "p+", 96, HomeKit.LIME))
	fire_btn = _console_button("🔥 " + tr("Fire"), Color("ff8a2a"), 30, true)
	fire_btn.custom_minimum_size.y = 84
	fire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fire_btn.set_meta("sfx", "")
	fire_btn.pressed.connect(_on_fire)
	row2.add_child(fire_btn)

	# end_dialog = UI.build_dialog("", [  (2026-12-14: replaced by the end card)
	# 	{"text": tr("Play Again"), "action": _restart},
	# 	{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	# ], true)
	_build_end_card()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": LEVELS[i], "key": LEVEL_KEYS[i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	modes.append({"text": "2 Players", "key": "2p", "sub": "Take turns on one phone", "multi": true, "action": _new_game.bind(-1)})
	home = HomeKit.new({
		# Carousel standard since 2026-12-14 (cannon_duel_carousel.gd; owner: "sleek, lean, easy to understand").
		# Was: "landing": "slabs", "landing_style": MenuStyles -- S6 Stone Slabs, complementary red/teal --
		# and "retro": true (Classic = the kit's colour-snapping filter). The game draws its own Classic
		# look now (_set_skin), so the Skull Mode badge flips a real look.
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_paint_options,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"title_font": TITLE_FONT,
		"title_colors": [Color("ff4a3a"), Color("3ad4c8")],
		"landing_colors": [Color("120c08"), Color("2a1c14")],
		"menu_color": Color("ff8a2a"),
		"help": HELP,
		"info": info,
		"play_look": "bolt", "play_color": Color("ff9a2a"),  # STANDARDS §9.8a
		"accent": Color("ff8a2a"),
		"solo_heading": "vs Computer",
		"subtitle": "Angle, power, wind. Blow the hill apart and the other cannon with it.",
		# "logo": _draw_home_logo,  (off: the carousel Landing shows the live battlefield)
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		# No help: a match against an opponent (money model, owner 2026-12-23). Until 2026-12-24:
		# "helps": [{"text": "🔧 Repair", "how": "Repairs your cannon to full health (against the computer).", "action": _help_repair}],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
	})
	add_child(home)
	if info:
		add_child(info)
	# Floating SettingsDrawer retired (STANDARDS: stub for old packs; Options live on the Landing and in Pause):
	# var drawer := SettingsDrawer.new()
	# drawer.set("default_frac", 0.05)  # right of the title, above the sky
	# add_child(drawer)
	_apply_skin()
	_show_hud(false)
	resized.connect(_layout)
	_layout()
	var ticker := DemoTicker.new(self)
	ticker.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ticker)

## A console button: rounded glass, coloured rim, darker when pressed; `hot` fills it (Fire).
func _console_button(text: String, col: Color, fs: int, hot: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		var base := col.darkened(0.15) if hot else Color(col.darkened(0.78), 0.92)
		sb.bg_color = base.darkened(0.3) if st == "pressed" else (base.lightened(0.08) if st == "hover" else base)
		if st == "disabled":
			sb.bg_color = Color(base, 0.5)
		sb.border_color = Color(col, 0.35 if st == "disabled" else 0.95)
		sb.set_border_width_all(2)
		sb.border_width_bottom = 2 if st == "pressed" else 5
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(col, 0.0 if st == "disabled" else (0.45 if hot else 0.22))
		sb.shadow_size = 10 if hot else 6
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		b.add_theme_stylebox_override(st, sb)
	var ink := Color("1a0c02") if hot else Color(1, 1, 1, 0.95)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.45))
	b.button_down.connect(_press_anim.bind(b, true))
	b.button_up.connect(_press_anim.bind(b, false))
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	return b

## No box (§19f), but bright and big: these are the controls.
func _bare(b: Button, col: Color, fs: int) -> void:
	HomeKit.bare_button(b, col)
	b.add_theme_font_size_override("font_size", fs)
	for key in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(key, col)

func _press_anim(b: Button, down: bool) -> void:
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.94, 0.94) if down else Vector2.ONE, 0.08 if down else 0.16) \
		.set_trans(Tween.TRANS_BACK if not down else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _hold_button(text: String, key: String, w: float, col: Color) -> Button:
	var b := _console_button(text, col, 28)
	_bare(b, col.lightened(0.35), 38)
	b.custom_minimum_size = Vector2(w, 76)
	b.button_down.connect(_hold.bind(key, true))
	b.button_up.connect(_hold.bind(key, false))
	return b

func _hold(key: String, on: bool) -> void:
	if on:
		held[key] = true
		_nudge(key, 1.0)  # a tap moves one step
		if (key == "l" or key == "r") and phase == "aim" and _human_turn() and float(engine.tanks[engine.turn].fuel) > 0.0:
			SoundLib.play(self, "rpg/creak", -10.0)
	else:
		held.erase(key)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var map := {KEY_LEFT: "a+", KEY_RIGHT: "a-", KEY_UP: "p+", KEY_DOWN: "p-", KEY_A: "l", KEY_D: "r"}
		if map.has(event.keycode):
			if event.pressed:
				held[map[event.keycode]] = true
			else:
				held.erase(map[event.keycode])
		elif event.keycode == KEY_SPACE and event.pressed and not event.echo:
			_on_fire()

# ---------- skins (Classic / Skull Mode) ----------

## The kit's skin picker and the Skull Mode badge: "classic" (dusk battlefield) or "voodoo" (neon night).
func _set_skin(name_: String) -> void:
	skin = "voodoo" if name_ == "voodoo" else "classic"
	_apply_skin()

func _current_skin() -> String:
	return skin

func _apply_skin() -> void:
	pal = SKINS[skin]
	if sky_mat == null:
		return
	var s: Array = pal.sky
	sky_mat.set_shader_parameter("top_col", s[0])
	sky_mat.set_shader_parameter("mid_col", s[1])
	sky_mat.set_shader_parameter("low_col", s[2])
	sky_mat.set_shader_parameter("sun_col", pal.sun)
	sky_mat.set_shader_parameter("sun_pos", pal.sun_pos)
	sky_mat.set_shader_parameter("stars", pal.stars)
	sky_mat.set_shader_parameter("cloud_col", pal.cloud)
	_sky_aspect()
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal.panel
	sb.border_color = Color(pal.panel_edge, 0.7)
	sb.border_width_top = 3
	sb.corner_radius_top_left = 28
	sb.corner_radius_top_right = 28
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	if console:
		console.add_theme_stylebox_override("panel", sb)
	for p in plates:
		p.queue_redraw()
	if hills:
		hills.queue_redraw()
	if field:
		field.queue_redraw()
	if wind_gauge:
		wind_gauge.queue_redraw()

func _sky_aspect() -> void:
	if sky_mat and sky and sky.size.x > 0.0:
		sky_mat.set_shader_parameter("aspect", sky.size.y / sky.size.x)

func _pcol(i: int) -> Color:
	if i == 0 and paint > 0 and cpu_level >= 0 and not demo and HomeKit.full_access():
		return PAINTS[paint][1]
	return (pal.players as Array)[i]

func _on_field_resized() -> void:
	motes.clear()
	field.queue_redraw()
	hills.queue_redraw()

func _repaint() -> void:
	for c in plates + [readout, field]:
		c.queue_redraw()

func _add_paint_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Your cannon"))
	var names: Array = []
	for i in PAINTS.size():
		names.append(PAINTS[i][0] if sub or i == 0 else "★ " + tr(PAINTS[i][0]))
	body.add_child(home.choice_row(names, paint if sub else 0, _on_paint))

func _on_paint(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_paint.bind(i))
		return
	paint = i
	SaveUtil.write(LOOK_PATH, {"paint": i})
	_repaint()

## Top bar and console show only during play; the Landing shows the bare battlefield.
func _show_hud(on: bool) -> void:
	if top_bar:
		top_bar.modulate.a = 1.0 if on else 0.0
		top_bar.visible = on
	if console:
		console.visible = on

# ---------- flow ----------

func _new_game(level: int) -> void:
	cpu_level = level
	_restart()

func _restart() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.reset()
	_after_reset()
	_begin()

func _begin() -> void:
	demo = false
	started = true
	result_recorded = false
	booms.clear()
	sparks.clear()
	puffs.clear()
	debris.clear()
	floaters.clear()
	held.clear()
	end_card.visible = false
	_show_hud(true)
	_fade_in_hud()
	_music("play", "lively", 1)
	if lift > 0.0:
		create_tween().tween_property(self, "lift", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_start_turn()

func _fade_in_hud() -> void:
	top_bar.modulate.a = 0.0
	console.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(top_bar, "modulate:a", 1.0, 0.35)
	tw.tween_property(console, "modulate:a", 1.0, 0.35).set_delay(0.08)

## New ground (reset or loaded save): stones in the earth, cannons drawn where they stand.
func _after_reset() -> void:
	pebbles.clear()
	var r := RandomNumberGenerator.new()
	r.seed = int(engine.ground[0] * 13.0 + engine.ground[90] * 7.0)
	for i in 46:
		var x := r.randf() * CdEngine.W
		pebbles.append([Vector2(x, engine.ground_at(x) + r.randf_range(34.0, 330.0)), r.randf_range(3.0, 8.0)])
	for i in 2:
		disp_y[i] = float(engine.tanks[i].y)
		recoil[i] = 0.0
		flash[i] = 0.0

## The Landing's attract battle: two computer cannons trade shots behind the menu.
func _start_demo() -> void:
	demo = true
	lift = 1.0
	cpu_level = 1
	phase = "cpu"
	phase_t = -1.0
	cpu_plan = {}

func _human_turn() -> bool:
	if demo:
		return false
	return cpu_level < 0 or engine.turn == 0

func _name(i: int) -> String:
	if cpu_level >= 0:
		return tr("You") if i == 0 else tr("Computer")
	return tr("Player %d") % (i + 1)

func _start_turn() -> void:
	if _human_turn():
		phase = "aim"
		if cpu_level < 0:
			_show_banner(tr("%s's turn") % _name(engine.turn))
		if not demo:
			SoundLib.play(self, "ui/select", -12.0)
	else:
		phase = "cpu"
		phase_t = 0.0
		cpu_plan = {}
	_update_ui()

func _show_banner(text: String) -> void:
	banner = text
	banner_t = 1.6

func _update_ui() -> void:
	var t: Dictionary = engine.tanks[engine.turn]
	var w: int = t.weapon
	var ammo: int = t.ammo[w]
	weapon_btn.text = tr(CdEngine.WEAPONS[w].name) + "  " + ("∞" if ammo < 0 else "×%d" % ammo)
	var mine := phase == "aim" and _human_turn()
	for b in [weapon_btn, fire_btn]:
		b.disabled = not mine
	panel.modulate.a = 1.0 if mine else 0.5
	for p in plates:
		p.queue_redraw()
	wind_gauge.queue_redraw()
	readout.queue_redraw()
	field.queue_redraw()

func _nudge(key: String, k: float) -> void:
	if phase != "aim" or not _human_turn():
		return
	var i: int = engine.turn
	var t: Dictionary = engine.tanks[i]
	match key:
		"a-":
			engine.set_aim(i, t.angle - k, t.power)
		"a+":
			engine.set_aim(i, t.angle + k, t.power)
		"p-":
			engine.set_aim(i, t.angle, t.power - k)
		"p+":
			engine.set_aim(i, t.angle, t.power + k)
	readout.queue_redraw()
	field.queue_redraw()

func _on_weapon() -> void:
	if phase != "aim":
		return
	engine.cycle_weapon(engine.turn)
	SoundLib.play(self, "rpg/metal_latch", -6.0)
	_update_ui()

func _on_fire() -> void:
	if phase != "aim" or not _human_turn() or not started:
		return
	_fire()

func _fire() -> void:
	held.clear()
	var i: int = engine.turn
	var w: int = engine.tanks[i].weapon
	engine.fire()
	if not demo:
		SoundLib.play(self, LIB_SOUNDS["shoot"], -4.0, "game", 1.15 if w == 2 else 1.0)
	# Muzzle flash, smoke rolling out of the barrel, the barrel kicks back.
	var m: Vector2 = engine.muzzle(i)
	var a := deg_to_rad(float(engine.tanks[i].angle))
	var dir := Vector2(cos(a), -sin(a))
	recoil[i] = 1.0
	booms.append([m, 16.0, 0.35, true])
	for n in 7:
		puffs.append([m, dir.rotated(randf_range(-0.5, 0.5)) * randf_range(40, 120) + Vector2(engine.wind * 0.15, -20), 0.0,
			randf_range(0.7, 1.3), randf_range(5, 8), randf_range(16, 26), pal.smoke])
	for n in 6:
		sparks.append([m, dir.rotated(randf_range(-0.35, 0.35)) * randf_range(160, 340), randf_range(0.15, 0.3), pal.flash])
	shake = minf(1.0, shake + 0.15)
	phase = "fly"
	_update_ui()

func _process(delta: float) -> void:
	if not demo:
		_tick(delta)

## One frame of the battle. The Landing pauses the tree, so its attract battle is ticked by DemoTicker
## (always processing); real play by _process (stops with the pause menu).
func _tick(delta: float) -> void:
	if not started and not demo:
		return
	delta = minf(delta, 0.05)
	clock += delta
	banner_t = maxf(0.0, banner_t - delta)
	shake = maxf(0.0, shake - delta * 2.0)
	_step_fx(delta)
	match phase:
		"aim":
			for key in held:
				if key == "l" or key == "r":
					engine.drive(engine.turn, -1 if key == "l" else 1, delta)
					readout.queue_redraw()
				else:
					_nudge(key, (ANGLE_RATE if key.begins_with("a") else POWER_RATE) * delta)
		"cpu":
			_cpu_step(delta)
		"fly":
			for b in engine.step(delta):
				_explosion(b)
			if engine.shots.is_empty():
				phase = "settle"
				phase_t = 0.7
		"settle":
			phase_t -= delta
			if phase_t <= 0.0:
				_after_volley()
	if lift != drawn_lift:
		drawn_lift = lift
		hills.queue_redraw()
	field.queue_redraw()

## Effects: everything ages, falls, drifts. Cannons slide down onto new ground.
func _step_fx(delta: float) -> void:
	for b in booms:
		b[2] += delta
	booms = booms.filter(func(b): return b[2] < 0.7)
	for s in sparks:
		s[0] += s[1] * delta
		s[1].y += 400.0 * delta
		s[2] -= delta
	sparks = sparks.filter(func(s): return s[2] > 0.0)
	for p in puffs:
		p[0] += p[1] * delta
		p[1] *= 1.0 - 1.6 * delta
		p[1].y -= 22.0 * delta
		p[1].x += engine.wind * 0.12 * delta
		p[2] += delta
	puffs = puffs.filter(func(p): return p[2] < p[3])
	for d in debris:
		d[0] += d[1] * delta
		d[1].y += 620.0 * delta
		d[2] -= delta
	debris = debris.filter(func(d): return d[2] > 0.0 and d[0].y < engine.ground_at(clampf(d[0].x, 0.0, CdEngine.W)) + 6.0)
	for f in floaters:
		f[2] += delta
		f[0].y -= 38.0 * delta
	floaters = floaters.filter(func(f): return f[2] < 1.4)
	for i in 2:
		recoil[i] = maxf(0.0, recoil[i] - delta * 4.0)
		flash[i] = maxf(0.0, flash[i] - delta * 3.0)
		var ty := float(engine.tanks[i].y)
		disp_y[i] = move_toward(disp_y[i], ty, maxf(420.0 * delta, absf(ty - disp_y[i]) * 6.0 * delta))
		# A wrecked cannon smokes.
		if int(engine.tanks[i].hp) <= 0 and randf() < delta * 6.0:
			puffs.append([Vector2(engine.tanks[i].x + randf_range(-10, 10), disp_y[i] - 14.0), Vector2(randf_range(-8, 8), -40), 0.0,
				randf_range(1.2, 2.0), 6.0, 22.0, Color(0.12, 0.11, 0.12)])

func _explosion(b: Dictionary) -> void:
	var r: float = b.r
	booms.append([b.p, r, 0.0, false])
	shake = minf(1.0, shake + r / 80.0)
	if not demo:
		SoundLib.play(self, LIB_SOUNDS["explode"], -4.0, "game", 0.8 if r > 60.0 else 1.0)
		if not (b.get("hit", []) as Array).is_empty():
			SoundLib.play(self, "impact/metal_heavy", -2.0)
			_buzz(60 if r > 60.0 else 35)
	for n in int(r / 2.0):
		sparks.append([b.p, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60, 340), randf_range(0.3, 0.9), pal.flash if n % 2 else pal.fire])
	for n in int(r / 4.0):
		debris.append([b.p + Vector2(randf_range(-r, r) * 0.4, 0), Vector2(randf_range(-170, 170), randf_range(-420, -160)), randf_range(0.8, 1.6), randf_range(2.5, 5.5)])
	for n in int(r / 7.0) + 3:
		puffs.append([b.p + Vector2(randf_range(-r, r) * 0.3, randf_range(-r, 0) * 0.3), Vector2(randf_range(-30, 30), randf_range(-70, -20)), 0.0,
			randf_range(1.0, 1.9), r * 0.25, r * randf_range(0.55, 0.85), pal.smoke])
	for i in b.get("hit", []):
		flash[i] = 1.0

func _after_volley() -> void:
	var shooter: int = engine.turn
	var before := [float(engine.tanks[0].y), float(engine.tanks[1].y)]
	engine.settle()
	if demo:
		if engine.is_over() or engine.shots_fired >= 10:
			engine.reset()
			_after_reset()
		_start_demo()
		return
	for i in 2:
		if float(engine.tanks[i].y) - before[i] > 50.0:
			SoundLib.play(self, "impact/plate_heavy", -4.0)
		var hurt: int = engine.last_hits[i]
		if hurt > 0:
			floaters.append([Vector2(engine.tanks[i].x, float(engine.tanks[i].y) - 70.0), "−%d" % hurt, 0.0, _pcol(i)])
	var dealt: int = engine.last_hits[1 - shooter]
	# (Fixed 2026-12-14: was `_human_turn()`, read after settle() had already passed the turn, so
	# the player's direct hits were never counted.)
	if dealt >= 30 and info and shooter == 0 and cpu_level >= 0:
		info.add("Direct hits")
	if engine.is_over():
		_game_over()
		return
	_start_turn()

func _cpu_step(delta: float) -> void:
	phase_t += delta
	var i: int = engine.turn
	if cpu_plan.is_empty() and phase_t > 0.5:
		cpu_plan = engine.cpu_aim(i, cpu_level)
		engine.tanks[i].weapon = cpu_plan.weapon
		_update_ui()
	if cpu_plan.is_empty():
		return
	# Swing the barrel towards the plan, then fire.
	var t: Dictionary = engine.tanks[i]
	var da: float = cpu_plan.angle - t.angle
	var dp: float = cpu_plan.power - t.power
	var na: float = t.angle + clampf(da, -90.0 * delta, 90.0 * delta)
	var np: float = t.power + clampf(dp, -70.0 * delta, 70.0 * delta)
	engine.set_aim(i, na, np)
	readout.queue_redraw()
	if absf(da) < 0.5 and absf(dp) < 0.5 and phase_t > (2.2 if demo else 1.2):
		_fire()

func _game_over() -> void:
	phase = "over"
	started = false
	SaveUtil.delete(SAVE_PATH)
	if result_recorded:
		return
	result_recorded = true
	var w: int = engine.winner
	var msg: String
	var line := ""
	if w == 2:
		msg = tr("Both cannons destroyed — a draw!")
	elif cpu_level >= 0:
		msg = tr("You win!") if w == 0 else tr("The computer wins!")
	else:
		msg = tr("%s wins!") % _name(w)
	if info:
		if cpu_level >= 0:
			info.result("draw" if w == 2 else ("win" if w == 0 else "loss"))
			if w == 0:
				info.add("Wins (%s)" % LEVELS[cpu_level])
				info.low("Fewest shots to win", ceili(engine.shots_fired / 2.0))
			line = info.summary(["Wins", "Losses", "Best streak"])
		else:
			info.add("2-player games")
			info.celebrate(msg)
	if cpu_level >= 0 and w == 0:
		SoundLib.play(self, "jingles/win_victory", -4.0)
	elif cpu_level >= 0 and w == 1:
		SoundLib.play(self, "jingles/lose_failed", -4.0)
	else:
		SoundLib.play(self, "jingles/win_succeeded", -4.0)
	_show_end(msg, line, _pcol(w) if w < 2 else Color("ffd27a"))
	_update_ui()

# ---------- end card ----------

## Game over: who won, the stats line; PLAY AGAIN (green) or 🏠 Home.
func _build_end_card() -> void:
	end_card = Control.new()
	end_card.visible = false
	end_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(end_card)
	end_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_card.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.name = "Panel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.06, 0.94)
	sb.border_color = Color("ff8a2a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(28)
	sb.shadow_color = Color("ff8a2a", 0.3)
	sb.shadow_size = 24
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 36)
	pc.add_theme_stylebox_override("panel", sb)
	var mid := CenterContainer.new()   # keeps the card in the middle at its own height
	mid.name = "Mid"
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_card.add_child(mid)
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.add_child(pc)
	pc.custom_minimum_size = Vector2(600, 0)
	pc.resized.connect(func(): pc.pivot_offset = pc.size / 2.0)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 22)
	pc.add_child(col)
	end_title = HomeKit.label("", 64, Color.WHITE, true, true)
	end_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	end_title.add_theme_constant_override("outline_size", 14)
	if title_font:
		end_title.add_theme_font_override("font", title_font)
	col.add_child(end_title)
	end_info = HomeKit.label("", 26, Color(0.85, 0.85, 0.9), true, true)
	col.add_child(end_info)
	var again := Button.new()
	again.text = tr("PLAY AGAIN")
	again.focus_mode = Control.FOCUS_NONE
	again.custom_minimum_size = Vector2(0, 120)
	again.add_theme_font_size_override("font_size", 44)
	for st in ["normal", "hover", "pressed", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color("2bd46a") if st != "pressed" else Color("1f9e4f")
		b.set_corner_radius_all(60)
		b.shadow_color = Color("2bd46a", 0.45)
		b.shadow_size = 14
		again.add_theme_stylebox_override(st, b)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		again.add_theme_color_override(k, Color("07090c"))
	again.pressed.connect(_restart)
	col.add_child(again)
	var home_btn := HomeKit.neon_button(tr("🏠 Home"), HomeKit.BUTTON, 30, 96)
	HomeKit.bare_button(home_btn, Color.WHITE)
	home_btn.pressed.connect(_go_home)
	col.add_child(home_btn)

func _is_wide() -> bool:
	return size.x > size.y * 1.2

## A wide window: one row of controls, and a result card that fits the height.
func _layout() -> void:
	var wide := _is_wide()
	rows.vertical = not wide
	var col: VBoxContainer = end_title.get_parent()
	col.add_theme_constant_override("separation", 6 if wide else 22)
	end_title.add_theme_font_size_override("font_size", 46 if wide else 64)
	for b in col.get_children():
		if b is Button:
			b.custom_minimum_size.y = (84 if wide else 120) if b.text == tr("PLAY AGAIN") else (60 if wide else 96)
	var pc: PanelContainer = end_card.get_node("Mid/Panel")
	for side in ["left", "right", "top", "bottom"]:
		pc.get_theme_stylebox("panel").set("content_margin_" + side, 18 if wide else 36)
	pc.custom_minimum_size.x = minf(600.0, size.x - 60.0)

func _show_end(msg: String, line: String, col: Color) -> void:
	end_title.text = msg
	end_title.add_theme_color_override("font_color", col.lightened(0.3))
	end_info.text = line
	end_info.visible = line != ""
	end_card.visible = true
	console.visible = false   # nothing left to fire
	end_card.modulate.a = 0.0
	_layout.call_deferred()
	var pc: Control = end_card.get_node("Mid/Panel")
	pc.scale = Vector2(0.8, 0.8)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(end_card, "modulate:a", 1.0, 0.25).set_delay(0.7)
	tw.tween_property(pc, "scale", Vector2.ONE, 0.4).set_delay(0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- input: drag on the field to aim ----------

func _on_field_input(event: InputEvent) -> void:
	if phase != "aim" or not _human_turn() or not started:
		return
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		pos = event.position
	elif event is InputEventMouseMotion and dragging:
		pos = event.position
	elif event is InputEventScreenDrag:
		pos = event.position
		dragging = true
	else:
		return
	if not dragging and not (event is InputEventMouseButton):
		return
	var g := _geom(false)
	var w: Vector2 = (pos - g.o) / g.k
	var i: int = engine.turn
	var base := Vector2(engine.tanks[i].x, engine.tanks[i].y - 14.0)
	var d := w - base
	if d.length() < 12.0:
		return
	engine.set_aim(i, rad_to_deg(atan2(-d.y, d.x)), d.length() / 3.0)
	readout.queue_redraw()
	field.queue_redraw()

# ---------- drawing ----------

## World -> field: scale k, origin o (world bottom on the field's bottom). The shake moves only the picture.
func _geom(with_shake: bool = true) -> Dictionary:
	var k: float = minf(field.size.x / CdEngine.W, field.size.y / CdEngine.H)
	var o := Vector2((field.size.x - CdEngine.W * k) / 2.0, field.size.y - CdEngine.H * k)
	if _is_wide():   # 2026-12-24: only the slice with the hills and the cannons (y 230-850), so they are twice as big
		k = minf(field.size.x / CdEngine.W, field.size.y / 620.0)
		o = Vector2((field.size.x - CdEngine.W * k) / 2.0, -230.0 * k)
		o.x = lerpf(o.x, field.size.x * 0.28 - CdEngine.W * k / 2.0, lift)   # the Landing's buttons are on the right
	else:
		o.y -= lift * maxf(0.0, field.size.y * 0.53 - 300.0 * k)
	if with_shake and shake > 0.0:
		o += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 8.0
	return {"k": k, "o": o}

func _disc_at(c: CanvasItem, tex: Texture2D, p: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

func _draw_field() -> void:
	var g := _geom()
	var k: float = g.k
	var o: Vector2 = g.o
	var c := field
	_draw_motes(c, k)
	_draw_ground(c, o, k)
	# Smoke behind the cannons.
	for p in puffs:
		var f: float = p[2] / p[3]
		var col: Color = p[6]
		_disc_at(c, disc_soft, o + p[0] * k, lerpf(p[4], p[5], sqrt(f)) * k, Color(col, 0.55 * (1.0 - f) * minf(1.0, p[2] * 8.0)))
	for i in 2:
		var t: Dictionary = engine.tanks[i]
		_draw_cannon(c, o + Vector2(t.x, disp_y[i]) * k, k, t.angle, _pcol(i), int(t.hp) > 0, flash[i], recoil[i])
	# Whose turn: a chevron bobbing over the cannon.
	if (phase == "aim" or phase == "cpu") and not demo:
		var t: Dictionary = engine.tanks[engine.turn]
		var top := o + Vector2(t.x, disp_y[engine.turn] - 62.0 + sin(clock * 4.0) * 4.0) * k
		var col := _pcol(engine.turn).lightened(0.2)
		c.draw_colored_polygon(PackedVector2Array([top + Vector2(-11, -9) * k, top + Vector2(11, -9) * k, top + Vector2(0, 4) * k]), col)
	# Aim guide for whoever is aiming.
	if phase == "aim" or (phase == "cpu" and not demo):
		var i: int = engine.turn
		var t: Dictionary = engine.tanks[i]
		var a := deg_to_rad(t.angle)
		var dir := Vector2(cos(a), -sin(a))
		var m: Vector2 = engine.muzzle(i)
		var n := int(t.power / 8.0)
		var col := _pcol(i).lightened(0.25)
		for j in n:
			var p := o + (m + dir * (14.0 + j * 14.0)) * k
			var fade := 1.0 - float(j) / n * 0.8
			_disc_at(c, disc_soft, p, 7.0 * k, Color(col, 0.35 * fade))
			_disc_at(c, disc_hard, p, 2.8 * k, Color(col, fade))
	# Shells and their trails; one above the screen shows as a marker.
	for s in engine.shots:
		var tr_pts := PackedVector2Array()
		for p in s.trail:
			tr_pts.append(o + p * k)
		tr_pts.append(o + s.p * k)
		if tr_pts.size() > 1:
			c.draw_polyline(tr_pts, Color(pal.trail, 0.25), 7.0 * k)
			c.draw_polyline(tr_pts, pal.trail, 2.5 * k)
		var sp: Vector2 = o + s.p * k
		if sp.y < 0:
			var mk := PackedVector2Array([Vector2(sp.x - 10, 18), Vector2(sp.x, 6), Vector2(sp.x + 10, 18)])
			c.draw_colored_polygon(mk, pal.flash)
		else:
			_disc_at(c, disc_soft, sp, 18.0 * k, Color(pal.flash, 0.45))
			_disc_at(c, disc_hard, sp, 6.0 * k, pal.shell)
			_disc_at(c, disc_hard, sp + Vector2(-1.8, -1.8) * k, 2.0 * k, Color(1, 1, 1, 0.7))
	# Explosions: a bright flash, a fireball, the shockwave ring.
	for b in booms:
		var t: float = b[2] / 0.7
		var p: Vector2 = o + b[0] * k
		var r: float = b[1] * k
		if b.size() > 3 and b[3]:
			_disc_at(c, disc_soft, p, r * 2.4 * (1.0 - t * 0.5), Color(pal.flash, 0.9 * (1.0 - t * 1.4)))
			continue
		if t < 0.25:
			_disc_at(c, disc_soft, p, r * 3.2, Color(1, 0.95, 0.8, 0.55 * (1.0 - t / 0.25)))
		_disc_at(c, disc_soft, p, r * (0.8 + t * 0.9), Color(pal.fire.lerp(pal.flash, 0.5 - t * 0.5), 0.85 * (1.0 - t)))
		_disc_at(c, disc_soft, p, r * (0.45 + t * 0.4), Color(1, 0.96, 0.85, 0.9 * (1.0 - t * 1.6)))
		var rr := r * (0.5 + t * 1.3)
		c.draw_texture_rect(ring_tex, Rect2(p - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(pal.flash, 0.7 * (1.0 - t)))
	# Earth thrown up, sparks.
	for d in debris:
		var p: Vector2 = o + d[0] * k
		var sz: float = d[3] * k
		c.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(pal.dirt.lightened(0.15), clampf(d[2] * 2.0, 0.0, 1.0)))
	if not sparks.is_empty():
		var lines := PackedVector2Array()
		var cols := PackedColorArray()
		for s in sparks:
			var p: Vector2 = o + s[0] * k
			lines.append(p)
			lines.append(p - s[1] * 0.025 * k)
			var sc := Color(s[3], clampf(s[2] * 2.0, 0.0, 1.0))
			cols.append(sc)
		c.draw_multiline_colors(lines, cols, 2.0 * k)
	# Damage numbers float up from the cannon that took them.
	for f in floaters:
		var a: float = clampf(1.4 - f[2], 0.0, 1.0)
		var pop: float = 1.0 + 0.35 * maxf(0.0, 1.0 - f[2] * 5.0)
		_text(c, o + f[0] * k, f[1], int(40 * k * pop), Color(Color(f[3]).lightened(0.35), a))
	if banner_t > 0.0 and banner != "":
		var a := clampf(banner_t / 0.3, 0.0, 1.0)
		var grow := 1.0 + 0.15 * clampf((banner_t - 1.3) / 0.3, 0.0, 1.0)
		_text(c, Vector2(field.size.x / 2.0, field.size.y * 0.24), banner, int(clampf(46 * k, 30, 52) * grow), Color(1, 1, 1, a))

## Centred text with a dark outline in the game's title font.
func _text(c: CanvasItem, center: Vector2, text: String, fs: int, col: Color) -> void:
	var w := title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(center.x - w / 2.0, center.y + title_font.get_ascent(fs) / 2.0)
	c.draw_string_outline(title_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, fs / 6), Color(0, 0, 0, col.a * 0.85))
	c.draw_string(title_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## The ground: one triangle array (grass band, then earth fading to deep), the lit edge, strata, stones.
func _draw_ground(c: CanvasItem, o: Vector2, k: float) -> void:
	var tops := PackedVector2Array()
	if o.x > 0.5:
		tops.append(Vector2(0, o.y + engine.ground[0] * k))
	for i in CdEngine.COLS:
		tops.append(o + Vector2(i * CdEngine.STEP, engine.ground[i]) * k)
	if o.x + CdEngine.W * k < field.size.x - 0.5:
		tops.append(Vector2(field.size.x, o.y + engine.ground[CdEngine.COLS - 1] * k))
	var bottom := field.size.y + 4.0
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var band := 16.0 * k
	for p in tops:
		pts.append(p)
		cols.append(pal.grass)
		pts.append(p + Vector2(0, band))
		cols.append(pal.dirt)
		pts.append(Vector2(p.x, bottom))
		cols.append(pal.deep)
	for i in tops.size() - 1:
		var a := i * 3
		var b := a + 3
		for j in 2:
			idx.append_array([a + j, b + j, a + j + 1, b + j, b + j + 1, a + j + 1])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, cols)
	# Stones in the earth (only those still under the ground).
	for pb in pebbles:
		var wp: Vector2 = pb[0]
		if wp.y > engine.ground_at(wp.x) + 18.0:
			var sz: float = pb[1] * k
			c.draw_rect(Rect2(o + wp * k - Vector2(sz, sz * 0.6), Vector2(sz * 2.0, sz * 1.2)), Color(pal.pebble, 0.55))
	for layer in [60.0, 130.0]:
		var lp := PackedVector2Array()
		for p in tops:
			lp.append(p + Vector2(0, layer * k))
		c.draw_polyline(lp, pal.strata, 2.0 * k)
	if skin == "voodoo":
		c.draw_polyline(tops, Color(pal.edge, 0.22), 9.0 * k)
	c.draw_polyline(tops, pal.edge, 3.0 * k)

## Wind you can see: dust streaks drifting with the wind (one multiline).
func _draw_motes(c: CanvasItem, _k: float) -> void:
	var s := field.size
	if s.x <= 1.0:
		return
	if motes.is_empty():
		for i in 26:
			motes.append([Vector2(randf() * s.x, randf() * s.y * 0.7), randf_range(0.6, 1.4)])
	var dt := minf(get_process_delta_time(), 0.05)
	var vx: float = engine.wind * 1.1
	var lines := PackedVector2Array()
	for m in motes:
		var sp: float = m[1]
		m[0].x += (vx * sp + 6.0 * sp) * dt
		m[0].y += sin(clock * 0.8 + sp * 9.0) * 6.0 * dt
		if m[0].x > s.x + 20.0:
			m[0].x = -20.0
		elif m[0].x < -20.0:
			m[0].x = s.x + 20.0
		var ln := 3.0 + absf(vx) * 0.12 * sp
		lines.append(m[0])
		lines.append(m[0] - Vector2(signf(vx) * ln if absf(vx) > 1.0 else 2.0, 0))
	c.draw_multiline(lines, pal.mote, 2.0)

## A field cannon: shadow, wheels, carriage, barrel (kicks back on firing), team pennant.
func _draw_cannon(c: CanvasItem, p: Vector2, k: float, angle: float, col: Color, alive: bool, hit: float = 0.0, kick: float = 0.0) -> void:
	if not alive:
		col = col.darkened(0.6)
		angle = 25.0 if angle < 90.0 else 155.0
	col = col.lerp(Color.WHITE, hit * 0.8)
	var iron: Color = pal.iron if skin == "classic" else col.darkened(0.55)
	iron = iron.lerp(Color.WHITE, hit * 0.6)
	c.draw_texture_rect(disc_soft, Rect2(p + Vector2(-32, -5) * k, Vector2(64, 12) * k), false, Color(0, 0, 0, 0.4))
	var a := deg_to_rad(angle)
	var dir := Vector2(cos(a), -sin(a))
	var pivot := p + Vector2(0, -14) * k - dir * kick * 7.0 * k
	var tip := pivot + dir * 28.0 * k
	if skin == "voodoo":
		c.draw_line(pivot, tip, Color(col, 0.25), 16.0 * k)
	c.draw_line(pivot - dir * 6.0 * k, tip, iron.darkened(0.4), 11.0 * k)
	c.draw_line(pivot - dir * 6.0 * k, tip, iron.lightened(0.18), 7.0 * k)
	c.draw_line(tip - dir * 4.0 * k, tip, iron.darkened(0.2), 12.0 * k)
	# Carriage (team colour) and the dome over the pivot.
	var body := PackedVector2Array([p + Vector2(-22, -2) * k, p + Vector2(22, -2) * k, p + Vector2(15, -13) * k, p + Vector2(-15, -13) * k])
	c.draw_colored_polygon(body, col.darkened(0.25))
	c.draw_line(p + Vector2(-15, -13) * k, p + Vector2(15, -13) * k, col.lightened(0.35), 2.0 * k)
	_disc_at(c, disc_hard, p + Vector2(0, -14) * k, 9.0 * k, col)
	_disc_at(c, disc_hard, p + Vector2(-2.5, -16.5) * k, 3.0 * k, Color(1, 1, 1, 0.45))
	# Wheels with turning spokes.
	var roll := p.x / (7.0 * k)
	for wx in [-13.0, 13.0]:
		var wc := p + Vector2(wx, -2) * k
		_disc_at(c, disc_hard, wc, 7.5 * k, iron.darkened(0.3))
		_disc_at(c, disc_hard, wc, 5.5 * k, iron.lightened(0.12))
		for sp in 2:
			var sa := roll + sp * PI / 2.0
			var sv := Vector2(cos(sa), sin(sa)) * 5.0 * k
			c.draw_line(wc - sv, wc + sv, iron.darkened(0.35), 1.6 * k)
		_disc_at(c, disc_hard, wc, 1.8 * k, col.lightened(0.3))
	# Pennant on a little pole at the back of the carriage, rippling.
	var back := -1.0 if dir.x >= 0.0 else 1.0
	var pole := p + Vector2(18.0 * back, -13) * k
	var ptop := pole + Vector2(0, -24) * k
	c.draw_line(pole, ptop, iron.lightened(0.3), 1.6 * k)
	var wv := sin(clock * 5.0 + p.x) * 2.0 * k
	c.draw_colored_polygon(PackedVector2Array([ptop, ptop + Vector2(-13.0 * back, 3.0) * k + Vector2(0, wv), ptop + Vector2(0, 8) * k]), col.lightened(0.1))

## (Before 2026-12-14 the slabs Landing drew this logo; the carousel shows the live battlefield instead.)
func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 150.0, 1.5)
	var o := c.size / 2.0
	var pts := PackedVector2Array()
	for i in 41:
		var x := -160.0 + i * 8.0
		var y := 50.0 - 46.0 * exp(-pow(x / 60.0, 2.0)) + sin(i * 0.7) * 4.0
		pts.append(o + Vector2(x, y) * k)
	HomeKit.glow_polyline(c, pts, GROUND, 2.0)
	_draw_cannon(c, o + Vector2(-125, 48) * k, k, 55.0, P_COLORS[0], true)
	_draw_cannon(c, o + Vector2(125, 48) * k, k, 128.0, P_COLORS[1], true)
	var arc := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		arc.append(o + Vector2(-105 + t * 190.0, 20 - 150.0 * t + 150.0 * t * t) * k)
	for i in range(0, arc.size() - 1, 2):
		c.draw_line(arc[i], arc[i + 1], Color(SHELL, 0.7), 2.0)
	c.draw_circle(arc[arc.size() - 1], 5 * k, HomeKit.WHITE)
	HomeKit.glow_circle(c, o + Vector2(95, 28) * k, 18 * k, SHELL, 2.0, 0.2)

# ---------- pause / save ----------

func _on_pause() -> void:
	held.clear()
	home.pause()

## tools/contact_sheet.gd: a typical battle (Normal) for the pause shot.
func review_result() -> void:
	engine.winner = 0
	_game_over()

func review_play() -> void:
	home.start_mode(home.cfg.modes[1])

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or demo or engine.is_over():
		return
	SaveUtil.write(SAVE_PATH, {"engine": engine.to_dict(), "cpu": cpu_level})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var cpu := int(d.get("cpu", 1))
	return tr("2 Players") if cpu < 0 else tr("vs Computer") + " (" + tr(LEVELS[clampi(cpu, 0, 2)]) + ")"

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.has("engine"):
		_new_game(1)
		return
	cpu_level = int(d.get("cpu", 1))
	engine.from_dict(d.engine)
	_after_reset()
	_begin()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st != null and st.has_method("buzz"):
		st.buzz(ms)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	match what:
		"play":
			m.play(style, self, index, fade)
		"prepare":
			m.prepare(style, index)

# ---------- HUD pieces ----------

## Runs the Landing's attract battle while the kit keeps the tree paused behind the menu.
class DemoTicker extends Node:
	var g

	func _init(game) -> void:
		g = game

	func _process(delta: float) -> void:
		if g.demo:
			g._tick(delta)
		# The HUD shows only in play: never over the Landing (also when it is reopened mid-battle).
		var menu: bool = g.home != null and g.home.home != null and g.home.home.visible
		if g.top_bar != null and g.top_bar.visible == menu:
			g._show_hud(not menu and (g.started or g.phase == "over"))

## Far hills behind the battlefield (two hazy ranges, a haze band): drawn only on resize / skin change.
class Hills extends Control:
	var g

	func _init(game) -> void:
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		var geo: Dictionary = g._geom(false)
		var k: float = geo.k
		var o: Vector2 = geo.o
		var pal: Dictionary = g.pal
		var cols: Array = pal.hills
		for layer in 2:
			var base := 520.0 + layer * 70.0
			var pts := PackedVector2Array()
			var n := 48
			for i in n + 1:
				var x := s.x * i / n
				var u := x / maxf(1.0, s.x)
				var y := base - 60.0 * sin(u * (5.0 + layer * 2.0) + layer * 1.7) - 35.0 * sin(u * 13.0 + layer) - 18.0 * sin(u * 29.0)
				pts.append(Vector2(x, o.y + y * k))
			var line := pts.duplicate()
			pts.append(Vector2(s.x, s.y))
			pts.append(Vector2(0, s.y))
			draw_colored_polygon(pts, cols[layer])
			var rim: Color = pal.rim
			if rim.a > 0.0:
				draw_polyline(line, Color(rim, 0.55 - layer * 0.2), 2.0)
			# A haze band lifts off each range.
			var hz: Color = pal.haze
			for j in 4:
				draw_rect(Rect2(0, o.y + (base + 40.0 + j * 18.0) * k, s.x, 18.0 * k), Color(hz, hz.a * (0.25 + j * 0.2)))

## One side's armour: name, a bar that slides down when hit, the active side lit.
class Plate extends Control:
	var g
	var idx := 0
	var shown := 100.0
	var hurt_t := 0.0

	func _init(game, i: int) -> void:
		g = game
		idx = i
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree() or g.engine == null or g.engine.tanks.is_empty():
			return
		var hp := float(g.engine.tanks[idx].hp)
		if absf(shown - hp) > 0.05:
			if hp < shown - 0.5 and hurt_t <= 0.0:
				hurt_t = 0.5
			shown = move_toward(shown, hp, maxf(40.0 * delta, absf(shown - hp) * 5.0 * delta))
			queue_redraw()
		if hurt_t > 0.0:
			hurt_t = maxf(0.0, hurt_t - delta)
			queue_redraw()
		elif _active():
			queue_redraw()  # the active plate breathes

	func _active() -> bool:
		return g.started and (g.phase == "aim" or g.phase == "cpu") and int(g.engine.turn) == idx

	func _draw() -> void:
		var s := size
		var col: Color = g._pcol(idx)
		var on := _active()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.03, 0.06, 0.72)
		sb.set_corner_radius_all(18)
		sb.border_color = Color(col, 0.95 if on else 0.3)
		sb.set_border_width_all(3 if on else 2)
		if on:
			sb.shadow_color = Color(col, 0.25 + 0.15 * sin(g.clock * 4.0))
			sb.shadow_size = 10
		# draw_style_box(sb, Rect2(Vector2.ZERO, s))   # off 2026-12-24 (§19f): whose turn it is = a glowing line
		if on:
			draw_rect(Rect2(14, s.y - 6.0, s.x - 28.0, 4), Color(col, 0.75 + 0.25 * sin(g.clock * 4.0)))
		var font: Font = g.title_font
		var fs := 22
		var right := idx == 1
		var name_: String = g._name(idx)
		var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(font, Vector2(14, 30), name_, al, s.x - 28.0 - 50.0 if not right else s.x - 28.0, fs, col.lightened(0.45))
		var hp_txt := str(int(roundf(shown)))
		var hx := s.x - 14.0 - 60.0 if not right else 14.0
		draw_string(font, Vector2(hx, 30), hp_txt, HORIZONTAL_ALIGNMENT_RIGHT if not right else HORIZONTAL_ALIGNMENT_LEFT, 60, fs, Color(1, 1, 1, 0.95))
		# The bar.
		var bar := Rect2(14, s.y - 26.0, s.x - 28.0, 12)
		draw_rect(bar, Color(1, 1, 1, 0.1))
		var f := clampf(shown / 100.0, 0.0, 1.0)
		var fill := col if shown > 30.0 else Color("ff4a5a")
		var w := bar.size.x * f
		var fr := Rect2(bar.position.x + (bar.size.x - w if right else 0.0), bar.position.y, w, bar.size.y)
		draw_rect(fr, fill.lerp(Color.WHITE, hurt_t * 1.2))
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, 4)), Color(1, 1, 1, 0.3))

## Wind: an arrow that grows with its strength, the number under it.
class WindGauge extends Control:
	var g

	func _init(game) -> void:
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.03, 0.06, 0.72)
		sb.set_corner_radius_all(18)
		sb.border_color = Color(1, 1, 1, 0.18)
		sb.set_border_width_all(2)
		# draw_style_box(sb, Rect2(Vector2.ZERO, s))   # off 2026-12-24 (§19f)
		var font: Font = g.title_font
		var wind: float = g.engine.wind
		var f := wind / CdEngine.WIND_MAX
		var col := Color("9dff5a")
		var mid := s.x / 2.0
		var y := 26.0
		if absf(f) < 0.03:
			draw_string(font, Vector2(0, y + 8), g.tr("calm"), HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, col)
		else:
			var half := 12.0 + absf(f) * (s.x * 0.5 - 26.0)
			var d := signf(f)
			var a := Vector2(mid - half * d, y)
			var b := Vector2(mid + half * d, y)
			draw_line(a, b, col, 5.0)
			draw_colored_polygon(PackedVector2Array([b + Vector2(10 * d, 0), b + Vector2(-6 * d, -10), b + Vector2(-6 * d, 10)]), col)
		draw_string(font, Vector2(0, s.y - 12.0), g.tr("Wind") + " " + str(int(absf(wind) / 10.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x, 18, Color(1, 1, 1, 0.7))

## Angle, power and fuel of whoever is playing, over the controls.
class Readout extends Control:
	var g

	func _init(game) -> void:
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		if g.engine.tanks.is_empty():
			return
		var t: Dictionary = g.engine.tanks[g.engine.turn]
		var col: Color = g._pcol(g.engine.turn).lightened(0.35)
		var font: Font = g.title_font
		var fs := 24
		var w3 := s.x / 3.0
		var y := s.y * 0.5 + 8.0
		draw_string(font, Vector2(0, y), g.tr("Angle %d°") % int(roundf(t.angle)), HORIZONTAL_ALIGNMENT_CENTER, w3, fs, col)
		# Power: number and a little bar.
		draw_string(font, Vector2(w3, y - 4), g.tr("Power %d") % int(roundf(t.power)), HORIZONTAL_ALIGNMENT_CENTER, w3, fs, col)
		var pb := Rect2(w3 + 24, s.y - 8, w3 - 48, 5)
		draw_rect(pb, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(pb.position, Vector2(pb.size.x * float(t.power) / 100.0, pb.size.y)), col)
		draw_string(font, Vector2(w3 * 2.0, y - 4), g.tr("Fuel %d") % int(t.fuel), HORIZONTAL_ALIGNMENT_CENTER, w3, fs - 2, Color(1, 1, 1, 0.7))
		var fb := Rect2(w3 * 2.0 + 24, s.y - 8, w3 - 48, 5)
		draw_rect(fb, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(fb.position, Vector2(fb.size.x * float(t.fuel) / CdEngine.MOVE_FUEL, fb.size.y)), Color("ffd23a"))
