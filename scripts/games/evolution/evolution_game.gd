extends Control

const IntroFilm = preload("res://scripts/games/evolution/intro_film.gd")

## Evolution: start as a blind one-cell blob in an endless dark pond. Missions give you a
## tail, an eye, size and DNA; spend DNA on the evolution tree. Landscape, with Last Shift's
## button layout. All rules live in the engine; this file is the screen.

const EvEngine = preload("res://scripts/games/evolution/evolution_engine.gd")
const Data = preload("res://scripts/games/evolution/evolution_data.gd")
const Art = preload("res://scripts/games/evolution/evolution_art.gd")
const Controls = preload("res://scripts/games/evolution/evolution_controls.gd")
const Screens = preload("res://scripts/games/evolution/evolution_screens.gd")
const Sound = preload("res://scripts/games/evolution/evolution_sound.gd")
const BossArt = preload("res://scripts/games/evolution/evolution_boss_art.gd")
const Icons = preload("res://scripts/games/evolution/evolution_icons.gd")
const Backdrop = preload("res://scripts/games/evolution/evolution_backdrop.gd")     # far silhouettes, bubbles, deep lights (2026-12-29)
const EAT_SOUNDS := ["chomp", "slurp", "munch"]
var _eat_snd := 0
const Orientation = preload("res://scripts/common/orientation.gd")
const UI = preload("res://scripts/common/ui.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/evolution/home_kit.gd")
const SoundLib = preload("res://scripts/games/evolution/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"powerup": "reward/powerup", "tap": "ui/click", "explode": "impact/soft_heavy"}
const Carousel = preload("res://scripts/games/evolution/evolution_carousel.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://evolution_run.json"     # the run in progress (2026-12-13): written on pause / leaving / every 20 s
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/evolution/evolution_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const PREFS_PATH := "user://evolution_prefs.json"
const TANK_PATH := "user://evolution_tank.json"   # The Tank (owner 2026-12-19): how each creature that reached size 10 looked
const TANK_MAX := 30                               # the newest 30 stay (each is a whole creature drawn every frame)
## The Landing picture (kit: used when the file exists, else the plain Landing).
const LANDING_ART := "res://games/evolution/landing_bg.jpg"

const BG := Color(0.012, 0.016, 0.03)
const MINE := Color("29e6ff")     # accent of the menus; the cell uses the colour the player picked
const FOOD := [Color("ffd23f"), Color("ff9f43"), Color("c77dff")]
const ZOOM_SMOOTH := 3.0
const VISION_SMOOTH := 2.2
const OVERLAY_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 center = vec2(0.0);
uniform vec2 rect_size = vec2(1.0);
uniform float radius = 200.0;
uniform float soft = 0.4;
uniform float darkness = 0.97;
uniform float blur = 2.0;
uniform float radial = 0.0;   // radial (zoom) blur: streaks burst out from the centre, stronger toward the edge of sight
uniform float lod_ok = 1.0;   // 0 on the web build: read only the full-size screen there
uniform vec4 gloom : source_color = vec4(0.0, 0.0, 0.0, 1.0);   // 2026-11-25: the dark past your sight is deep water, not pure black
// 2026-10-29 (slow on phones): 15 reads per pixel instead of 35, from the screen's pre-blurred smaller copies
// (mip levels) so fewer reads still look smooth, and a single read outside your sight, which is dark anyway.
void fragment() {
	vec2 p = UV * rect_size;
	float d = length(p - center);
	float edge = smoothstep(radius * (1.0 - soft), radius, d);
	if (edge >= 1.0) {
		COLOR = vec4(mix(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, gloom.rgb, darkness), 1.0);
	} else {
		float far = smoothstep(radius * 0.15, radius, d);
		float r = blur * far;
		vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
		if (radial > 0.001 && far > 0.0) {
			vec2 to_c = (center - p) / rect_size;
			float gap = length(to_c * rect_size) * radial * far / 5.0;
			float lod_r = clamp(log2(max(gap, 1.0)), 0.0, 3.0) * lod_ok;
			vec3 acc_r = col;
			for (int i = 1; i <= 5; i++) {
				acc_r += textureLod(screen_tex, SCREEN_UV + to_c * (float(i) / 5.0 * radial * far), lod_r).rgb;
			}
			col = acc_r / 6.0;
		}
		if (r > 0.5) {
			vec2 px = SCREEN_PIXEL_SIZE * r;
			float lod_d = clamp(log2(max(r * 0.6, 1.0)), 0.0, 3.0) * lod_ok;
			vec3 acc = col;
			for (int i = 0; i < 8; i++) {
				float a = 6.2831853 * float(i) / 8.0 + 0.2;
				acc += textureLod(screen_tex, SCREEN_UV + vec2(cos(a), sin(a)) * px * 0.75, lod_d).rgb;
			}
			col = acc / 9.0;
		}
		COLOR = vec4(mix(col, gloom.rgb, darkness * edge), 1.0);
	}
}
"""
## Once your eyes are perfectly sharp there is nothing to blur: only the dark edge of your sight, drawn on top
## without reading the screen back (no screen copy at all).
const DARK_SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(0.0);
uniform vec2 rect_size = vec2(1.0);
uniform float radius = 200.0;
uniform float soft = 0.4;
uniform float darkness = 0.97;
uniform vec4 gloom : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	float d = length(UV * rect_size - center);
	COLOR = vec4(gloom.rgb, darkness * smoothstep(radius * (1.0 - soft), radius, d));
}
"""
## The water behind everything: big faint light blobs and three parallax layers of drifting plankton, all in ONE
## draw call: a MultiMesh of small quads that this shader places on the grid cells you can see (2026-10-29: it was
## ~1,500 circles a frame from GDScript, 28-117 ms on a PC; a full-screen shader still cost the GPU 25-35 ms).
## Layer 0 = blobs (cell 900, parallax 0.25, 6 soft rings each), layers 1-3 = plankton specks.
const WATER_SHADER := """
shader_type canvas_item;
uniform vec2 cam = vec2(0.0);       // the player's world position
uniform float zoom = 1.0;
uniform vec2 rect_size = vec2(1.0);
uniform float clock = 0.0;          // the game's pulse
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform ivec4 lay_start = ivec4(0); // first instance of each layer
uniform ivec4 lay_cols = ivec4(1);  // grid columns of each layer
const float PAR[4] = float[4](0.25, 0.45, 0.75, 1.0);
const float CS[4] = float[4](900.0, 240.0, 190.0, 160.0);
const float SZ[4] = float[4](0.0, 1.6, 2.2, 2.6);
const float ALPHA[4] = float[4](0.0, 0.16, 0.22, 0.30);
const float KEY[4] = float[4](0.0, 17.0, 34.0, 51.0);
varying float v_r;      // radius in pixels
varying float v_a;
varying float v_blob;

// Four 0..1 values, fixed per grid cell
vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

void vertex() {
	int id = INSTANCE_ID;
	int L = 0;
	if (id >= lay_start.w) {
		L = 3;
	} else if (id >= lay_start.z) {
		L = 2;
	} else if (id >= lay_start.y) {
		L = 1;
	}
	int local = id - lay_start[L];
	int cols = max(lay_cols[L], 1);
	float cs = CS[L];
	float par = PAR[L];
	vec2 c = floor((cam * par - rect_size * 0.5 / zoom) / cs) - 1.0 + vec2(float(local % cols), float(local / cols));
	vec2 ctr;
	float r;
	if (L == 0) {
		vec4 h = hash42(c);
		ctr = (c + 0.3 + 0.4 * h.xy) * cs;
		r = (260.0 + 240.0 * h.z) * zoom;
		v_a = 1.0;
		v_blob = 1.0;
	} else {
		vec4 a = hash42(c + KEY[L]);
		vec4 b = hash42(c + KEY[L] + 91.7);
		ctr = (c + 0.2 + 0.6 * a.xy) * cs + vec2(sin(clock * 0.4 + a.z * 6.0), cos(clock * 0.35 + a.w * 6.0)) * 14.0;
		r = SZ[L] * (0.6 + b.y) * max(zoom, 0.5);
		v_a = ALPHA[L] * (0.6 + 0.4 * sin(clock * 1.5 + b.x * 9.0));
		v_blob = 0.0;
	}
	v_r = r;
	VERTEX = (ctr - cam * par) * zoom + rect_size * 0.5 + VERTEX * 2.0 * (r + 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0 * (v_r + 1.0);
	if (v_blob > 0.5) {
		// 2026-11-25 look pass: one smooth falloff (it was 6 stepped rings, which showed as bands)
		float f = clamp(1.0 - d / v_r, 0.0, 1.0);
		COLOR = vec4(tint.rgb, 0.42 * f * f);
	} else {
		COLOR = vec4(0.55, 0.9, 1.0, v_a * clamp(v_r - d + 0.5, 0.0, 1.0));
	}
}
"""
## 2026-11-25 look pass: the water itself (it was one flat colour). Each screen row gets the colour of ITS depth
## (lighter toward the surface, darker below, the same curve as `_water_col`), slanted light shafts that fade out
## by ~140 m, a slow caustic shimmer in the top 40 m and faint drifting murk. A few sines per pixel, no texture
## reads: the ColorRect already covered the screen, so this adds only arithmetic.
const SEA_SHADER := """
shader_type canvas_item;
uniform vec2 rect_size = vec2(1.0);
uniform vec2 cam = vec2(0.0);        // the player's world position (y = 0 is the surface)
uniform float zoom = 1.0;
uniform float upm = 50.0;            // world units per metre
uniform float clock = 0.0;
uniform vec4 shallow : source_color = vec4(0.03, 0.12, 0.19, 1.0);
uniform vec4 deep : source_color = vec4(0.012, 0.016, 0.03, 1.0);
uniform vec4 light : source_color = vec4(0.37, 0.7, 0.85, 1.0);
uniform vec4 sunlit : source_color = vec4(0.03, 0.12, 0.19, 1.0);   // 2026-12-29: the bright water of the top ~25 m

void fragment() {
	vec2 p = UV * rect_size;
	vec2 w = cam + (p - rect_size * 0.5) / zoom;          // world position of this pixel
	float dm = max(w.y, 0.0) / upm;
	float f = clamp(dm / 150.0, 0.0, 1.0);
	vec3 col = mix(shallow.rgb, deep.rgb, 1.0 - (1.0 - f) * (1.0 - f));
	col = mix(col, sunlit.rgb, exp(-dm / 22.0) * 0.85);   // (the same curve as _water_col)
	// light shafts: slanted, slowly swaying, parallax a little slower than the world
	float sx = (w.x * 0.6 + w.y * 0.35) * 0.0045;
	float shaft = pow(max(sin(sx + sin(clock * 0.21) * 0.6), 0.0), 6.0) * 0.6
		+ pow(max(sin(sx * 2.3 + 1.7 + sin(clock * 0.17 + 1.0) * 0.8), 0.0), 10.0) * 0.4;
	float sun = exp(-dm / 55.0);
	col += light.rgb * shaft * 0.15 * sun;      // (0.10 before 2026-12-29)
	// caustics near the surface
	vec2 q = w * 0.012;
	float c = sin(q.x + clock * 0.7 + sin(q.y * 1.3 + clock * 0.5)) * sin(q.y * 1.1 - clock * 0.6 + sin(q.x * 0.9));
	col += light.rgb * smoothstep(0.55, 1.0, c) * 0.05 * exp(-dm / 18.0);
	// murk: big slow clouds of darker water so the deep never looks flat
	vec2 m = w * 0.0011;
	float murk = sin(m.x + clock * 0.03) * sin(m.y * 1.4 - clock * 0.025) + 0.5 * sin(m.x * 2.1 - m.y * 1.7);
	col *= 0.9 + 0.1 * murk;
	COLOR = vec4(col, 1.0);
}
"""

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit
var engine
var started := false
var result_sent := false
var _flushed := {"cells": 0, "food": 0, "dist": 0.0}
var _flush_t := 0.0
var zoom: float = 1.0
var vis_r: float = 160.0            # screen pixels the cell can see
var keys := Vector2.ZERO
var voodoo := false
var pulse: float = 0.0
var particles: Array = []
var bump: float = 0.0               # body pop after eating
var hurt: float = 0.0               # red screen-edge warning
var lurch: float = 0.0              # body stretch after a jolt
var heading: float = 0.0
var eye_open: float = 1.0
var tail_grow: float = 1.0
var banners: Array = []             # [{"text","t"}], shown one after another
## color = primary; color2 / color3 = the two secondary colours (indexes into Data.COLORS).
var prefs := {"color": 0, "color2": 3, "color3": 2, "diff": "normal", "endless": false, "hardcore": false, "picked": false,
	"finish": "", "finishes": [],      # rare looks (Data.FINISHES): the one you wear ("" = none) and the ones you unlocked
	"zoom": 1.0}                       # the player's own camera zoom, from the 🔍 slider (owner 2026-12-19)
const ZOOM_MIN := 0.6                  # 🔍 slider: zoomed out ...
const ZOOM_MAX := 1.5                  # ... and in
var zoom_slider: HSlider
var zoom_box: HBoxContainer
var look_stamp := 0                    # +1 on every run save: the menus' creature picture reloads (evolution_carousel.gd)
const FINISH_FROM := 5              # rare looks turn up from this size
const FINISH_CHANCE := 0.2          # ... on one rare creature in five (rare creatures are already few)
var finish_dialog: Control
var _new_finish := ""
var _finish_row: HFlowContainer      # CREATURE slide: None + the looks you unlocked
var diff := "normal"
var endless := false                    # dying sends you back to the start of your size instead of ending the run
## Owner 2026-10-31: "When you die" is Normal (left: endless, the default) or Hardcore (right: one life, its own
## difficulty harder than Hard, its own size badges). Pref `hardcore`; the old `endless` pref is read but unused
## (its default, false = Game over, would have put every old player into Hardcore).
func _run_diff() -> String:
	return "hardcore" if bool(prefs.hardcore) else diff
var color: Color = MINE
var color2: Color = Data.COLORS[3][1]   # tail, fins, spikes, tentacles, hairs
var color3: Color = Data.COLORS[2][1]   # spots, stripes, small details
var _mission_sig := ""
var _swatches := {}                     # pref key -> its row of swatch buttons
var _preview: Control
var restart_dialog: Control             # "Start a new run?" (pause > Restart would throw hours away)
var tank_dialog: Control                # "The Tank": at size 10, keep this creature's look in your fishtank?
var _tank: Array = []                   # the creatures in the tank, oldest first (TANK_PATH)
var _save_t := 0.0
var shake := 0.0                        # screen shake, 0..1 (off with Options > Reduce motion)
var streak_pop := 0.0                   # the streak counter jumps when it goes up
var _streak_n := 0                      # the streak on screen (it lingers a moment after the streak ends)
var _streak_fade := 0.0
var _hunt_left := -1.0                  # the running hunt's clock, 0..1 (-1 = no hunt)

var field: Control
var overlay: ColorRect
var water: ColorRect
var _wake_t := 0.0                       # next wake bubble
var _water_mm: MultiMesh                # the blobs and plankton specks (one quad each)
var _water_specks: MultiMeshInstance2D
var _sea_mat: ShaderMaterial     # SEA_SHADER: depth gradient, light shafts, caustics
var _blur_mat: ShaderMaterial    # the overlay while your sight is blurry (reads the screen back)
var _dark_mat: ShaderMaterial    # ... once it is sharp: only the dark edge, much cheaper
var controls: Controls
var fx: Control
var screens: Screens
var popup: Control
var popup_title: Label
var popup_text: Label
var _popup_queue: Array = []
var _popup_panel: PanelContainer
var end_dialog: Control
var hp_bar: ProgressBar
var sp_bar: ProgressBar
var xp_bar: ProgressBar
var hp_row: Control
var sp_row: Control
var xp_row: Control
var dna_bar: ProgressBar    # the 🧬 bar: what you eat fills it, a full bar = +1 DNA (owner 2026-10-29)
var dna_row: Control
var stage_label: Label
var env_label: Label
var ail_box: VBoxContainer
var _ail_sig := ""
var info_btn: Button
var mission_box: VBoxContainer
var mission_panel: Control
var bars_panel: Control
var boss_box: VBoxContainer       # top middle: the boss's name and health bar
var boss_name: Label
var boss_bar: ProgressBar
var dev_panel: Control            # the hidden testing panel (F9, or tap the size line 5 times)
var _dev_taps: Array = []
var _god_btn: Button
var _speed_btn: Button

func _ready() -> void:
	IntroFilm.maybe_play(self, "evolution", "res://games/evolution/intro.ogv")   # owner 2026-12-10: opened from the hub only
	preload("res://scripts/games/evolution/evolution_i18n.gd").install(self)
	Orientation.lock_landscape()
	_load_prefs()
	engine = EvEngine.new()
	_build_ui()
	engine.reset(-1, diff)
	_apply_view(1.0, true)
	_music_node_call("prepare", "calm", 0)

# ---------- preferences ----------

func _load_prefs() -> void:
	if FileAccess.file_exists(PREFS_PATH):
		var f := FileAccess.open(PREFS_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				for key in ["color", "color2", "color3"]:
					prefs[key] = clampi(int(parsed.get(key, prefs[key])), 0, Data.COLORS.size() - 1)
				var d := str(parsed.get("diff", "normal"))
				prefs["diff"] = d if Data.DIFFICULTY.has(d) else "normal"
				prefs["endless"] = bool(parsed.get("endless", false))
				prefs["hardcore"] = bool(parsed.get("hardcore", false))
				prefs["picked"] = bool(parsed.get("picked", false))
				var got: Array = []
				if typeof(parsed.get("finishes")) == TYPE_ARRAY:
					for fin in Data.FINISHES:
						if parsed.finishes.has(fin.id):
							got.append(fin.id)
				prefs["finishes"] = got
				var worn := str(parsed.get("finish", ""))
				prefs["finish"] = worn if got.has(worn) else ""
				prefs["zoom"] = clampf(float(parsed.get("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)
	diff = prefs.diff
	_apply_colors()
	_load_tank()

# ---------- The Tank (owner 2026-12-19) ----------
# Reaching size 10 pauses the pond and offers to keep the creature's LOOK (colours, tail, eyes, traits, body plan) in
# a fishtank. One entry per creature that got there; MY FISHTANK on the Landing (evolution_carousel.gd, Tank) shows
# them all swimming. Kept on this device (TANK_PATH), not in the run save: a new run or a death never empties it.

func _load_tank() -> void:
	_tank = []
	if not FileAccess.file_exists(TANK_PATH):
		return
	var f := FileAccess.open(TANK_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY and typeof(parsed.get("fish")) == TYPE_ARRAY:
		for d in parsed.fish:
			if typeof(d) == TYPE_DICTIONARY:
				_tank.append(d)

func _save_tank() -> void:
	var f := FileAccess.open(TANK_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "fish": _tank}))
		f.close()

## The creatures in the tank, oldest first (each: what tank_look / tank_color read).
func tank_fish() -> Array:
	return _tank

func _tank_col(d: Dictionary, key: String, fallback: int) -> Color:
	return Data.COLORS[clampi(int(d.get(key, fallback)), 0, Data.COLORS.size() - 1)][1]

func tank_color(d: Dictionary) -> Color:
	return _tank_col(d, "c", 0)

## What Art.draw_player needs to draw a tank creature as it was at size 10.
func tank_look(d: Dictionary) -> Dictionary:
	return {"move_rank": int(d.get("move_rank", 0)), "sight_rank": maxi(int(d.get("sight_rank", 1)), 1),
		"owned": EvEngine._ints(d.get("owned", {})), "specials": EvEngine._ints(d.get("specials", {})),
		"plan": str(d.get("plan", "")), "lvl": Data.LEVELS.size(), "cell": 0.0, "eye_open": 1.0, "speed": 0.3,
		"voodoo": voodoo, "col2": _tank_col(d, "c2", 3), "col3": _tank_col(d, "c3", 2), "finish": str(d.get("fin", ""))}

## A name typed in the tank (at most 16 letters).
func tank_rename(i: int, name_: String) -> void:
	if i < 0 or i >= _tank.size():
		return
	var n := name_.strip_edges().left(16)
	if str(_tank[i].get("name", "")) != n:
		_tank[i]["name"] = n
		_save_tank()

## A throwaway engine holding only what a tank creature evolved, so the tree screen can show its DNA tree.
func tank_engine(d: Dictionary):
	var e = EvEngine.new()
	e.reset(1, "normal")
	e.owned = EvEngine._ints(d.get("owned", {}))
	e.specials = EvEngine._ints(d.get("specials", {}))
	e.move_rank = int(d.get("move_rank", 0))
	e.sight_rank = maxi(int(d.get("sight_rank", 1)), 1)
	e.tree_unlocked = true
	e.dna = 0
	e.player.mass = float(Data.LEVELS[Data.LEVELS.size() - 1]) + 1.0
	return e

func _offer_tank() -> void:
	controls.release()
	get_tree().paused = true
	tank_dialog.visible = true

func _tank_yes() -> void:
	get_tree().paused = false
	_tank.append({"c": int(prefs.color), "c2": int(prefs.color2), "c3": int(prefs.color3),
		"move_rank": int(engine.move_rank), "sight_rank": int(engine.sight_rank), "owned": engine.owned.duplicate(),
		"specials": engine.specials.duplicate(), "plan": str(engine.plan()), "day": Time.get_date_string_from_system(),
		# its name (given in the tank) and the story of its run, for the tank's stats card
		"fin": str(prefs.finish), "name": "", "stats": {"dist": int(engine.distance / 10.0), "eaten": int(engine.eaten_cells),
			"food": int(engine.eaten_food), "missions": int(engine.missions_done), "bosses": engine.bosses_beaten.size(),
			"deaths": int(engine.deaths), "time": int(engine.time), "streak": int(engine.best_streak),
			"score": int(engine.score()), "diff": _run_diff()}})
	while _tank.size() > TANK_MAX:
		_tank.pop_front()
	_save_tank()
	_sfx("powerup")
	_banner(tr("Added to your fishtank!"))

func _tank_no() -> void:
	get_tree().paused = false

func _apply_colors() -> void:
	color = Data.COLORS[prefs.color][1]
	color2 = Data.COLORS[prefs.color2][1]
	color3 = Data.COLORS[prefs.color3][1]

func _on_zoom(v: float) -> void:
	prefs["zoom"] = clampf(v, ZOOM_MIN, ZOOM_MAX)

func _on_zoom_done(_changed: bool) -> void:
	_save_prefs()

## The mouse wheel turns the 🔍 slider.
func _wheel_zoom(up: bool) -> void:
	if zoom_slider == null:
		return
	zoom_slider.value = clampf(zoom_slider.value * (1.08 if up else 1.0 / 1.08), ZOOM_MIN, ZOOM_MAX)
	_save_prefs()

func _save_prefs() -> void:
	var f := FileAccess.open(PREFS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(prefs))
		f.close()

# ---------- UI ----------

func _bar(fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(230, 20)
	b.show_percentage = false
	b.min_value = 0.0
	b.max_value = 1.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 2026-11-25 look pass: a glossy pill (a lighter top edge blending into the colour) in a recessed dark track
	# tinted by the bar's colour. No style shadows: on a ProgressBar they smeared into tall boxes.
	var f := StyleBoxFlat.new()
	f.bg_color = fill
	f.set_corner_radius_all(6)
	f.border_width_top = 1
	f.border_color = fill.lightened(0.55)
	f.border_blend = true
	f.anti_aliasing = true
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(fill.darkened(0.82), 0.7)
	bgs.border_color = Color(fill.lightened(0.3), 0.4)
	bgs.set_border_width_all(1)
	bgs.set_corner_radius_all(6)
	bgs.anti_aliasing = true
	b.add_theme_stylebox_override("fill", f)
	b.add_theme_stylebox_override("background", bgs)
	return b

func _bar_row(tag: String, bar: ProgressBar) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = tag
	l.custom_minimum_size = Vector2(46, 0)
	l.add_theme_font_size_override("font_size", 22)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the tag takes a light tint of its bar's colour, with an outline so it reads over bright water
	var fill_sb = bar.get_theme_stylebox("fill")
	if fill_sb is StyleBoxFlat:
		l.add_theme_color_override("font_color", (fill_sb as StyleBoxFlat).bg_color.lerp(Color.WHITE, 0.55))
	l.add_theme_color_override("font_outline_color", Color(0, 0.02, 0.06, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	row.add_child(bar)
	return row

## A full-rect margin box that keeps its one child in a corner / edge of the safe area.
func _corner(child: Control, h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 18)
	child.size_flags_horizontal = h
	child.size_flags_vertical = v
	m.add_child(child)
	return m

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	# The water: a plain colour, with the blobs and plankton on top as one MultiMesh (WATER_SHADER places them).
	water = ColorRect.new()
	water.set_anchors_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water.color = BG
	var ssh := Shader.new()
	ssh.code = SEA_SHADER
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = ssh
	water.material = _sea_mat
	add_child(water)
	_water_mm = MultiMesh.new()
	_water_mm.transform_format = MultiMesh.TRANSFORM_2D
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_water_mm.mesh = quad
	_water_mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1.0), Vector3(2e5, 2e5, 2.0))   # never culled
	_grow_water(3000)
	var wsh := Shader.new()
	wsh.code = WATER_SHADER
	var wmat := ShaderMaterial.new()
	wmat.shader = wsh
	_water_specks = MultiMeshInstance2D.new()
	_water_specks.multimesh = _water_mm
	_water_specks.material = wmat
	water.add_child(_water_specks)

	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.draw.connect(_draw_field)
	add_child(field)

	# What the cell can see: darkness outside the vision ring, blur growing toward its edge.
	overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = OVERLAY_SHADER
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = sh
	_blur_mat.set_shader_parameter("lod_ok", 0.0 if OS.has_feature("web") else 1.0)
	var dsh := Shader.new()
	dsh.code = DARK_SHADER
	_dark_mat = ShaderMaterial.new()
	_dark_mat.shader = dsh
	overlay.material = _blur_mat
	add_child(overlay)

	fx = Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_fx)
	add_child(fx)

	controls = Controls.new()
	controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	controls.accent = MINE
	controls.ability_pressed.connect(_on_ability)
	add_child(controls)

	# top left: HP / special / XP bars (they appear with the first eye)
	bars_panel = VBoxContainer.new()
	bars_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_panel.add_theme_constant_override("separation", 6)
	hp_bar = _bar(Color("e63946"))
	sp_bar = _bar(Color("3ac7ff"))
	xp_bar = _bar(Color("ffc233"))
	hp_row = _bar_row("HP", hp_bar)
	sp_row = _bar_row("⚡", sp_bar)
	xp_row = _bar_row("XP", xp_bar)
	dna_bar = _bar(Color("7dff3a"))
	dna_row = _bar_row("🧬", dna_bar)
	bars_panel.add_child(hp_row)
	bars_panel.add_child(sp_row)
	bars_panel.add_child(xp_row)
	bars_panel.add_child(dna_row)
	stage_label = Label.new()
	stage_label.add_theme_font_size_override("font_size", 20)
	stage_label.mouse_filter = Control.MOUSE_FILTER_STOP     # 5 quick taps open the testing panel
	stage_label.gui_input.connect(_on_stage_tap)
	_outline(stage_label)
	bars_panel.add_child(stage_label)
	# depth and water temperature, with the limits your body can take
	env_label = Label.new()
	env_label.add_theme_font_size_override("font_size", 18)
	env_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline(env_label)
	bars_panel.add_child(env_label)
	# ailments, each with a timer bar running down
	ail_box = VBoxContainer.new()
	ail_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ail_box.add_theme_constant_override("separation", 2)
	bars_panel.add_child(ail_box)
	add_child(_corner(bars_panel, Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN))

	# right side: the mission list
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(290, 0)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.02, 0.06, 0.11, 0.74)
	ps.border_color = Color(0.55, 0.85, 1.0, 0.22)
	ps.set_border_width_all(1)
	ps.border_width_top = 3                     # 2026-11-25 look pass: a lit top edge and a soft drop shadow
	ps.set_corner_radius_all(12)
	ps.set_content_margin_all(12)
	ps.shadow_color = Color(0, 0, 0, 0.4)
	ps.shadow_size = 8
	ps.shadow_offset = Vector2(0, 3)
	ps.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", ps)
	mission_box = VBoxContainer.new()
	mission_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_box.add_theme_constant_override("separation", 6)
	panel.add_child(mission_box)
	mission_panel = panel
	add_child(_corner(panel, Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN))

	# top middle: a boss's name and health bar while you fight it
	boss_box = VBoxContainer.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.visible = false
	boss_name = Label.new()
	boss_name.add_theme_font_size_override("font_size", 22)
	boss_name.add_theme_color_override("font_color", Color("ff9a8a"))
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline(boss_name)
	boss_box.add_child(boss_name)
	boss_bar = _bar(Color("ff3b30"))
	boss_bar.custom_minimum_size = Vector2(360, 18)
	boss_box.add_child(boss_bar)
	add_child(_corner(boss_box, Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_BEGIN))
	_build_dev_panel()

	# bottom middle: pause and the creature screen
	var mid := HBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", 18)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(96, 56)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.pressed.connect(_on_pause)
	mid.add_child(pause_btn)
	info_btn = Button.new()
	info_btn.text = "🧬"
	info_btn.custom_minimum_size = Vector2(96, 56)
	info_btn.focus_mode = Control.FOCUS_NONE
	info_btn.pressed.connect(_open_info)
	mid.add_child(info_btn)
	# 🔍 zoom slider (owner 2026-12-19: "I kinda wish we had a zoom in/out slider during the game"); mouse wheel on a PC
	var zl := Label.new()
	zl.text = "🔍"
	zl.add_theme_font_size_override("font_size", 24)
	zl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_outline(zl)
	zoom_box = HBoxContainer.new()
	zoom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom_box.add_theme_constant_override("separation", 6)
	zoom_box.add_child(zl)
	mid.add_child(zoom_box)
	zoom_slider = HSlider.new()
	zoom_slider.min_value = ZOOM_MIN
	zoom_slider.max_value = ZOOM_MAX
	zoom_slider.step = 0.01
	zoom_slider.value = float(prefs.get("zoom", 1.0))
	zoom_slider.custom_minimum_size = Vector2(200, 56)
	zoom_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zoom_slider.focus_mode = Control.FOCUS_NONE
	zoom_slider.value_changed.connect(_on_zoom)
	zoom_slider.drag_ended.connect(_on_zoom_done)
	zoom_box.add_child(zoom_slider)
	add_child(_corner(mid, Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_END))

	screens = Screens.new()
	screens.closed.connect(_on_screens_closed)
	screens.home_pressed.connect(_go_home)
	screens.sfx.connect(_sfx)
	screens.finish_picked.connect(_pick_finish)
	add_child(screens)
	_build_popup()

	end_dialog = UI.build_dialog("", [
		{"text": tr("❤ Extra life"), "action": _on_extra_life},
		{"text": tr("Play Again"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	restart_dialog = UI.build_dialog("", [
		{"text": tr("Keep playing"), "action": _restart_no},
		{"text": tr("New run"), "action": _restart_yes},
	], true)
	restart_dialog.process_mode = Node.PROCESS_MODE_ALWAYS      # it pauses the pond while it asks
	add_child(restart_dialog)
	tank_dialog = UI.build_dialog(tr("The Tank"), [
		{"text": tr("Add to the tank"), "action": _tank_yes},
		{"text": tr("Not now"), "action": _tank_no},
	], true)
	tank_dialog.process_mode = Node.PROCESS_MODE_ALWAYS         # it pauses the pond while it asks
	tank_dialog.get_meta("message_label").text = tr("Size 10! Save how your creature looks and put it in your fishtank?")
	tank_dialog.get_meta("message_label").custom_minimum_size.x = 460
	add_child(tank_dialog)
	_bare_dialog(tank_dialog, tr("Add to the tank"))
	finish_dialog = UI.build_dialog(tr("Rare look"), [
		{"text": tr("Wear it"), "action": _finish_yes},
		{"text": tr("Not now"), "action": _finish_no},
	], true)
	finish_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	finish_dialog.get_meta("message_label").custom_minimum_size.x = 460
	add_child(finish_dialog)
	_bare_dialog(finish_dialog, tr("Wear it"))
	_bare_dialog(end_dialog, tr("Play Again"))
	_bare_dialog(restart_dialog, tr("Keep playing"))

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	# Menus: the carousel standard (evolution_carousel.gd, games/evolution/MENU_MAP.md) since 2026-12-13. Before:
	# the kit's stack Landing over landing_bg.jpg ("art": LANDING_ART, "art_title": [0.22, 0.36]) with Easy /
	# Normal / Hard as Quick Play buttons, a scrolling setup page ("extra") and "🎨 Your creature" under More.
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,      # STANDARDS §19f: only RESUME keeps a box
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": _thread_art,
		"retro": true,
		"help": HELP,
		"info": info,
		"play_look": "cell", "play_color": Color("3cc8ff"),  # STANDARDS §9.8a
		"accent": MINE,
		"menu_color": MINE,
		"subtitle": "Eat to grow. Evolve. Don't get eaten.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "Easy", "key": "easy", "action": _start_run.bind("easy")},
			{"text": "Normal", "key": "normal", "action": _start_run.bind("normal")},
			{"text": "Hard", "key": "hard", "action": _start_run.bind("hard")},
			{"text": "Hardcore", "key": "hardcore", "action": _start_run.bind("hardcore")},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"quick_with_save": false,
		"restart": _ask_restart,
		"helps": [{"text": "❤ Extra life", "how": "After you die, brings you back at the start of your size, with everything you evolved.", "action": _help_life}],
		"board": "Best score",
	})
	add_child(home)
	if info:
		add_child(info)
		get_tree().process_frame.connect(_drop_info_tab, CONNECT_ONE_SHOT)
	_update_hud()

# The "When you die" row (Normal / Hardcore) of the old setup page is the fourth door of the DIFFICULTY slide now.
# was ["Game over", "Endless"], Game over on the left (owner 2026-10-31: Normal left, Hardcore right)

## GameInfo's floating "?" tab (it builds one, deferred, when it finds no ⚙ drawer) sat on the right edge over the
## menus, the pond and the tree; the kit's own check runs before the tab exists. How to Play is in Records and the
## pause menu.
## STANDARDS §19f (box budget): in a dialog only the main answer `keep` stays a button; the others are bare words.
func _bare_dialog(dialog: Node, keep: String) -> void:
	for b in dialog.find_children("*", "Button", true, false):
		if (b as Button).text == keep:
			continue
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for k in ["font_color", "font_focus_color"]:
			b.add_theme_color_override(k, MINE.lerp(Color.WHITE, 0.6))
		for k in ["font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))

func _drop_info_tab() -> void:
	if info and "tab_button" in info and info.tab_button != null and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()

## The CREATURE slide's parts (evolution_carousel.gd places them): your creature drawn live with a tail, fins and
## spikes so the secondary colours show, and the three rows of colour swatches.
func make_preview() -> Control:
	_preview = Control.new()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.draw.connect(_draw_preview)
	return _preview

func make_swatches() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	_swatches.clear()
	_swatch_row(body, "color", "Main colour")
	_swatch_row(body, "color2", "Secondary colour 1: tail, fins, spikes")
	_swatch_row(body, "color3", "Secondary colour 2: spots, stripes, details")
	# rare looks: a row of words under the colours, there once you have unlocked one
	_finish_row = HFlowContainer.new()      # it wraps: seven words do not fit one line on a phone
	_finish_row.name = "Finishes"
	_finish_row.add_theme_constant_override("h_separation", 2)
	_finish_row.add_theme_constant_override("v_separation", 0)
	body.add_child(_finish_row)
	_fill_finishes()
	_style_swatches()
	return body

## The CREATURE slide's rare looks: "Rare looks:", None, then each look you unlocked; the one you wear is underlined.
func _fill_finishes() -> void:
	if _finish_row == null or not is_instance_valid(_finish_row):
		return
	for ch in _finish_row.get_children():
		_finish_row.remove_child(ch)
		ch.queue_free()
	var got: Array = prefs.finishes
	_finish_row.visible = not got.is_empty()
	if got.is_empty():
		return
	var l := Label.new()
	l.text = tr("Rare looks") + ":"
	l.add_theme_font_size_override("font_size", 20)
	_finish_row.add_child(l)
	var items: Array = [["", "None"]]
	for f in Data.FINISHES:
		if got.has(f.id):
			items.append([f.id, f.name])
	for it in items:
		var b := Button.new()
		b.text = tr(it[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 52)
		b.add_theme_font_size_override("font_size", 21)
		HomeKit.role(b, "choice")
		HomeKit.bare_button(b, Color("ffd479"), str(prefs.finish) == it[0])
		b.pressed.connect(_pick_finish.bind(it[0]))
		_finish_row.add_child(b)

func _pick_finish(id: String) -> void:
	prefs["finish"] = id
	_save_prefs()
	_fill_finishes()
	if _preview:
		_preview.queue_redraw()

## A rare creature was eaten: from size 5, now and then it carries a look you do not have yet. `force`: the testing panel.
func _maybe_finish(force: bool = false) -> void:
	if not force and (engine.level() < FINISH_FROM or randf() >= FINISH_CHANCE):
		return
	var locked: Array = []
	for f in Data.FINISHES:
		if not prefs.finishes.has(f.id):
			locked.append(f)
	if locked.is_empty():
		return
	var pick: Dictionary = locked[randi() % locked.size()]
	prefs.finishes.append(pick.id)
	_save_prefs()
	_fill_finishes()
	_new_finish = pick.id
	#finish_dialog.get_meta("message_label").text = tr("That creature carried a rare look: %s.") % tr(pick.name) + "\n" + tr("It is yours to keep: wear it or not under CREATURE.")
	finish_dialog.get_meta("message_label").text = tr("That creature carried a rare look: %s.") % tr(pick.name) + "\n" + tr("It is yours to keep: switch it on or off any time with 🧬 > Your creature > Rare looks.")
	controls.release()
	get_tree().paused = true
	finish_dialog.visible = true

func _finish_yes() -> void:
	get_tree().paused = false
	_pick_finish(_new_finish)
	_sfx("powerup")

func _finish_no() -> void:
	get_tree().paused = false

func _swatch_row(body: VBoxContainer, key: String, title: String) -> void:
	if title != "":
		var l := Label.new()
		l.text = tr(title)
		l.add_theme_font_size_override("font_size", 20)
		body.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	var btns: Array = []
	for i in Data.COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(56, 96)      # 48 dp tall
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		HomeKit.role(b, "choice")
		b.tooltip_text = tr(Data.COLORS[i][0])
		b.pressed.connect(_pick_color.bind(key, i))
		b.draw.connect(_draw_swatch.bind(b, i))
		row.add_child(b)
		btns.append(b)
	_swatches[key] = btns

func _style_swatches() -> void:
	for key in _swatches:
		var btns: Array = _swatches[key]
		for i in btns.size():
			var sel: bool = i == int(prefs[key])
			# was: a filled rounded box per colour with a white frame (24 boxes; STANDARDS §19f). Now the button is
			# bare and draws its colour as a dot; the picked one is bigger with a line under it.
			for st in ["normal", "hover", "pressed", "focus"]:
				btns[i].add_theme_stylebox_override(st, StyleBoxEmpty.new())
			btns[i].set_meta("sel", sel)
			btns[i].queue_redraw()
	if _preview:
		_preview.queue_redraw()

## One colour of the CREATURE slide: a soft dot of the colour itself (no frame); picked = bigger, with a line under it.
func _draw_swatch(b: Button, i: int) -> void:
	var s := b.size
	var sel: bool = bool(b.get_meta("sel", false))
	var col: Color = Data.COLORS[i][1]
	var r: float = minf(s.x, s.y - 14.0) * (0.42 if sel else 0.3)
	var c := Vector2(s.x / 2.0, (s.y - 14.0) / 2.0)
	if sel:
		Art.disc(b, c, r * 1.35, Color(col, 0.22))
		b.draw_rect(Rect2(c.x - r, s.y - 8.0, r * 2.0, 4.0), Color.WHITE)
	Art.disc(b, c, r, col)

func _pick_color(key: String, i: int) -> void:
	prefs[key] = i
	_apply_colors()
	_save_prefs()
	_style_swatches()

func _draw_preview() -> void:
	if _preview == null:
		return
	var s := _preview.size
	var r := minf(s.y * 0.2, s.x * 0.16)
	Art.draw_player(_preview, s / 2.0 + Vector2(r * 0.7, 0), r, color, 0.0, pulse, {"finish": str(prefs.finish), "move_rank": 2, "sight_rank": 3, "owned": {"fins": 1, "spikes": 1}, "speed": 0.2, "voodoo": voodoo, "col2": color2, "col3": color3})

# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and started and not screens.visible and not get_tree().paused \
			and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_wheel_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		return
	if event is InputEventKey and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				keys.x = -1.0 if event.pressed else (0.0 if keys.x < 0.0 else keys.x)
			KEY_RIGHT, KEY_D:
				keys.x = 1.0 if event.pressed else (0.0 if keys.x > 0.0 else keys.x)
			KEY_UP, KEY_W:
				keys.y = -1.0 if event.pressed else (0.0 if keys.y < 0.0 else keys.y)
			KEY_DOWN, KEY_S:
				keys.y = 1.0 if event.pressed else (0.0 if keys.y > 0.0 else keys.y)
			KEY_SPACE, KEY_1:
				if event.pressed:
					_on_ability(0)
			KEY_2, KEY_3, KEY_4:
				if event.pressed:
					_on_ability(int(event.keycode) - KEY_1)
			KEY_TAB, KEY_I:
				if event.pressed and started:
					_open_info()
			KEY_F9:
				if event.pressed and started:
					_toggle_dev()
			KEY_ESCAPE:
				if screens.visible:
					screens.close()
					_on_screens_closed()

func _direction() -> Vector2:
	if controls.dir.length() > 0.0:
		return controls.dir
	return keys.limit_length(1.0)

func _on_ability(i: int) -> void:
	if not started or screens.visible:
		return
	if engine.use_slot(i):
		pass            # the ability's own event plays its sound
	elif engine.slot_visible(i):
		_sfx("tick")

# ---------- game flow ----------

## A DIFFICULTY door: Easy / Normal / Hard come back at the start of their size when they die; Hardcore is one
## life with its own difficulty (harder than Hard) and its own badges.
func _start_run(d: String) -> void:
	prefs["hardcore"] = d == "hardcore"
	if d != "hardcore":
		diff = d
		prefs["diff"] = d
	prefs["picked"] = true
	_save_prefs()
	_new_game()

# ---------- saving the run (2026-12-13) ----------
# A run takes hours, so it is kept: on pause, on leaving (the kit calls _save_game), when the app goes to the
# background, and every 20 s while you play. The Landing's PLAY becomes RESUME while the file exists. Dying in
# Hardcore or starting a new run deletes it. What is and is not kept: evolution_engine.gd `to_save`.

func _save_game() -> void:
	if engine == null or not started or not engine.alive:
		return
	SaveUtil.write(SAVE_PATH, {"run": engine.to_save(), "at": int(Time.get_unix_time_from_system())})
	look_stamp += 1        # the Landing's creature redraws from the new save

func _saved_run() -> Dictionary:
	var d = SaveUtil.read(SAVE_PATH)
	if typeof(d) == TYPE_DICTIONARY and typeof(d.get("run")) == TYPE_DICTIONARY:
		return d.run
	return {}

## The hub demo (owner 2026-12-24): Spore and Microbe; growing into an Amoeba is the full game.
const DEMO_STAGE := 2

func _demo_over(st: int) -> bool:
	return st >= DEMO_STAGE and HomeKit.demo("evolution")

## "Size 6 · Predator" under RESUME.
func _resume_text() -> String:
	var d := _saved_run()
	if d.is_empty():
		return ""
	var st := clampi(int(d.get("stage", 0)), 0, EvEngine.STAGES.size() - 1)
	return tr("Size %d") % int(d.get("level", 1)) + "  ·  " + tr(EvEngine.STAGES[st][1])

func _load_saved_game() -> void:
	var d := _saved_run()
	if not d.is_empty() and _demo_over(int(d.get("stage", 0))):
		home.show_home()
		home.open_full("evolution", home._demo_opened)
		return
	if d.is_empty() or not engine.from_save(d):
		SaveUtil.delete(SAVE_PATH)
		look_stamp += 1
		_new_game()
		return
	endless = engine.difficulty != "hardcore"
	_enter_run()
	eye_open = 1.0
	tail_grow = 1.0
	_apply_view(1.0, true)
	_banner(tr("Welcome back!"))

## Pause > Restart: a run is hours of evolving, so it asks first (not while you are still a blob).
func _ask_restart() -> void:
	if engine.level() < 2 and not engine.tree_unlocked:
		_new_game()
		return
	get_tree().paused = true
	restart_dialog.get_meta("message_label").text = tr("Start a new run?") + "\n" + tr("Your creature (size %d) will be gone.") % engine.level()
	restart_dialog.visible = true

func _restart_yes() -> void:
	restart_dialog.visible = false
	get_tree().paused = false
	_new_game()

func _restart_no() -> void:
	restart_dialog.visible = false
	get_tree().paused = false

## Sends this run's progress to the stats (lifetime totals behind the badges).
func _flush_stats() -> void:
	if info == null or engine == null or engine.cheated:
		return
	var dc: int = engine.eaten_cells - int(_flushed.cells)
	if dc > 0:
		info.add("Cells eaten", dc)
		_flushed.cells = engine.eaten_cells
	var df: int = engine.eaten_food - int(_flushed.food)
	if df > 0:
		info.add("Food eaten", df)
		_flushed.food = engine.eaten_food
	var meters := int((engine.distance - float(_flushed.dist)) / 10.0)
	if meters > 0:
		info.add("Distance swum (m)", meters)
		_flushed.dist = float(_flushed.dist) + float(meters) * 10.0
	info.high("Biggest size", engine.level())
	info.high("Top speed", engine.speed_pct())
	info.high("Best streak", engine.best_streak)
	if engine.difficulty == "hardcore":
		info.high("Best Hardcore size", engine.level())     # Best ...: a record, so no generic count badges

func _new_game() -> void:
	_flush_stats()
	_flushed = {"cells": 0, "food": 0, "dist": 0.0}
	_flush_t = 0.0
	vis_r = field.size.y * Data.SIGHT_FRAC[0]
	zoom = 1.0
	_apply_view(1.0, true)
	endless = not bool(prefs.hardcore)
	SaveUtil.delete(SAVE_PATH)
	look_stamp += 1
	engine.reset(-1, _run_diff())
	_enter_run()
	_show_popup(tr("Survive"), tr("You must eat.\nYou must not be eaten.\nSome food will speed up your evolution greatly. Some may slow it down."))

## Clears the screen state for a run that starts or resumes now.
func _enter_run() -> void:
	started = true
	result_sent = false
	_flushed = {"cells": engine.eaten_cells, "food": engine.eaten_food, "dist": engine.distance}
	_save_t = 0.0
	shake = 0.0
	_streak_n = 0
	_streak_fade = 0.0
	_hunt_left = -1.0
	_play_music()
	particles.clear()
	banners.clear()
	bump = 0.0
	hurt = 0.0
	lurch = 0.0
	heading = 0.0
	eye_open = 1.0
	tail_grow = 1.0
	_mission_sig = ""
	controls.release()
	screens.close()
	end_dialog.visible = false
	dev_panel.visible = false
	restart_dialog.visible = false
	_update_hud()

func _process(delta: float) -> void:
	pulse += delta
	if not started or screens.visible:
		return
	# A slow frame runs up to 3 engine steps of at most 0.05 s, so the game keeps real time down to ~7 fps
	# (2026-10-29: delta used to be capped at 0.05, so under 20 fps the whole game ran in slow motion).
	delta = minf(delta, 0.15)
	_apply_view(delta)
	var steps := int(ceilf(delta / 0.05))
	if steps <= 1:
		engine.step(delta, _direction())
	else:
		var evs: Array = []
		for i in steps:
			engine.step(delta / float(steps), _direction())
			evs.append_array(engine.events)
		engine.events = evs
	_flush_t += delta
	if _flush_t >= 20.0:
		_flush_t = 0.0
		_flush_stats()
	_save_t += delta
	if _save_t >= 20.0:
		_save_t = 0.0
		_save_game()
	_handle_events()
	_update_particles(delta)
	_check_danger()
	_animate(delta)
	_update_hud()
	if not engine.alive:
		if endless:
			_revive()
		else:
			_game_over()
	field.queue_redraw()
	fx.queue_redraw()

## Vision radius (the rings of the target picture), camera zoom, and what the engine may spawn near.
func _apply_view(delta: float, snap: bool = false) -> void:
	var s := field.size
	if s.x < 10.0:
		s = size
	var target: float = s.y * Data.SIGHT_FRAC[clampi(engine.sight_rank - 1, 0, Data.SIGHT_FRAC.size() - 1)]
	if engine.has("night_vision"):
		target *= 1.2
	target *= _boss_dark()
	var uz := clampf(float(prefs.get("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)
	target *= uz            # the 🔍 slider moves the camera, not your eyes: you see as far into the water as before
	var k := 1.0 if snap else clampf(VISION_SMOOTH * delta, 0.0, 1.0)
	vis_r = lerpf(vis_r, target, k)
	var tz := EvEngine.zoom_for(engine.player.mass)
	if not engine.boss.is_empty():
		# A boss fight: the camera pulls back until the whole boss (and the reach of its attacks) fits in your sight.
		tz = minf(tz, s.y * 0.42 / maxf(engine.boss.r * 2.4, 1.0))
	tz *= uz
	zoom = tz if snap else lerpf(zoom, tz, clampf(ZOOM_SMOOTH * delta, 0.0, 1.0))
	var half_diag := s.length() * 0.5
	engine.vision_r = vis_r / maxf(zoom, 0.05)
	engine.view_r = minf(vis_r, half_diag) / maxf(zoom, 0.05)
	engine.half_screen = s.y * 0.5 / maxf(zoom, 0.05)

## Bosses that darken the water: your sight shrinks near Lantern Mother, and inside the Grey Kraken's ink.
func _boss_dark() -> float:
	var b: Dictionary = engine.boss
	if b.is_empty():
		return 1.0
	if b.id == "lantern":
		return 0.62
	if b.id == "kraken" and b.ink_t > 0.0 and engine.player.pos.distance_to(b.ink_pos) < b.r * 2.4:
		return 0.5
	return 1.0

func _animate(delta: float) -> void:
	lurch = maxf(lurch - delta * 3.0, 0.0)
	shake = maxf(shake - delta * 2.8, 0.0)
	streak_pop = maxf(streak_pop - delta * 3.5, 0.0)
	if engine.streak >= 2:
		_streak_n = engine.streak
		_streak_fade = 1.0
	else:
		_streak_fade = maxf(_streak_fade - delta * 1.6, 0.0)
	eye_open = minf(eye_open + delta * 0.6, 1.0)
	tail_grow = minf(tail_grow + delta * 0.9, 1.0)
	if engine.player.vel.length() > 8.0:
		heading = lerp_angle(heading, engine.player.vel.angle(), clampf(16.0 * delta, 0.0, 1.0))
	_wake(delta)
	if banners.size() > 0:
		banners[0].t -= delta
		if banners[0].t <= 0.0:
			banners.pop_front()

## A trail of tiny bubbles behind you while you swim fast (owner 2026-10-29: the swimming should feel fast).
func _wake(delta: float) -> void:
	var v: Vector2 = engine.player.vel
	var top: float = engine.top_speed()
	if engine.move_rank <= 0 or top <= 0.0 or v.length() < top * 0.45:
		return
	_wake_t -= delta
	if _wake_t > 0.0:
		return
	_wake_t = 0.06
	var pr := EvEngine.radius_of(engine.player.mass)
	var back := -v.normalized()
	particles.append({"pos": engine.player.pos + back * pr * 1.1 + back.orthogonal() * randf_range(-0.4, 0.4) * pr,
		"vel": back * v.length() * 0.12 + Vector2(0.0, -20.0).rotated(randf_range(-0.5, 0.5)),
		"life": 0.45, "max": 0.9, "col": Color(0.75, 0.95, 1.0), "size": pr * randf_range(0.06, 0.12), "ring": 0.0})

func _banner(text: String) -> void:
	banners.append({"text": text, "t": 2.6})

## Raises the red edge warning while a hunter is close.
func _check_danger() -> void:
	if not engine.has_bars():
		return
	for n in engine.npcs:
		if n.role == "hunter" and EvEngine.can_eat(n.mass, engine.player.mass) and n.pos.distance_to(engine.player.pos) < 420.0 + EvEngine.radius_of(n.mass) * 2.0:
			hurt = maxf(hurt, 0.6)
			return

## Why you died, with the numbers (the depth and the water temperature are what killed you, not only "cold").
func _death_text() -> String:
	var how := tr("You were eaten!")
	if engine.death_cause == "boss":
		how = tr("%s got you!") % tr(str(Data.boss_of(engine.killer).get("name", "")))
	elif engine.death_cause == "cold":
		how = tr("You froze in the cold water!") + "\n" + tr("%d m deep, water at %d °C (your limit: %d °C)") % [int(engine.depth_m()), int(round(engine.temp())), int(ceil(engine.min_temp()))]
	elif engine.death_cause == "deep":
		how = tr("The pressure crushed you!") + "\n" + tr("%d m deep (your limit: %d m)") % [int(engine.depth_m()), int(engine.max_depth_m())]
	return how

## Endless mode: you died, you come back at the start of your size with everything you evolved.
func _revive() -> void:
	controls.release()
	_sfx("explode")
	var how := _death_text()
	engine.revive()
	_play_music()
	hurt = 0.0
	_flush_stats()
	_show_popup(tr("You died"), how + "\n" + tr("Back to size %d. Everything you evolved is still yours.") % engine.level())

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	look_stamp += 1
	controls.release()
	_sfx("explode")
	var how := _death_text()
	var msg := how + "\n" + tr("Score: %d") % engine.score() + "   ·   " + tr("Size %d") % EvEngine.size_level(engine.peak_mass)
	if info and not result_sent and not engine.cheated:
		result_sent = true
		_flush_stats()
		info.add("Games played")
		info.add("Missions done", engine.missions_done)
		info.high("Biggest size", EvEngine.size_level(engine.peak_mass))
		info.high("Close call", int(minf(engine.escape_time, 8.0)))
		info.high("Best streak", engine.best_streak)
		if info.high("Best score", engine.score()):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- HUD ----------

func _update_hud() -> void:
	if engine == null:
		return
	var e = engine
	bars_panel.visible = e.has_bars()
	if e.has_bars():
		_ease_bar(hp_bar, e.player.hp / e.max_hp())
		_ease_bar(xp_bar, e.xp_frac())
		xp_row.visible = e.level() < Data.LEVELS.size()      # owner 2026-12-19: no XP bar once you are the biggest size
		dna_row.visible = e.tree_unlocked
		_ease_bar(dna_bar, e.dna_frac())
		sp_row.visible = e.has_actives()
		_ease_bar(sp_bar, e.power_frac())
		stage_label.text = tr(EvEngine.STAGES[e.stage()][1]) + "  ·  " + tr("Size %d") % e.level()
		_update_env()
		_update_ailments()
	var ids: Array = []
	var fills: Array = []
	for i in 4:
		var id: String = e.slot_ids[i] if e.slot_visible(i) else ""
		ids.append(id)
		fills.append(clampf(e.power / e.ability_cost(id), 0.0, 1.0) if id != "" else 0.0)
	controls.set_slots(ids, fills)
	info_btn.visible = e.has_bars()
	zoom_box.visible = e.has_bars()
	info_btn.text = "🧬 %d" % e.dna if e.dna > 0 else "🧬"
	# green and breathing while there is something you can afford (the tree used to be easy to forget)
	var can_evolve: bool = e.tree_unlocked and e.buyable_count() > 0
	if can_evolve != bool(info_btn.get_meta("go", false)):
		info_btn.set_meta("go", can_evolve)
		_style_info_btn(can_evolve)
	info_btn.scale = Vector2.ONE * (1.0 + 0.05 * sin(pulse * 5.0)) if can_evolve else Vector2.ONE
	boss_box.visible = not e.boss.is_empty()
	if boss_box.visible:
		var bd: Dictionary = Data.boss_of(e.boss.id)
		var st := ""
		if e.boss.stun > 0.0 or e.boss.state == "tired":
			st = "   " + tr("Dizzy: bite now!")
		boss_name.text = tr(str(bd.name)) + st
		_ease_bar(boss_bar, clampf(e.boss.hp / e.boss.hp_max, 0.0, 1.0))
	if e.cheated:
		stage_label.text += "   DEV"
	_update_missions()

func _style_info_btn(go: bool) -> void:
	info_btn.pivot_offset = info_btn.size / 2.0
	for st in ["normal", "hover", "pressed", "focus"]:
		if not go:
			info_btn.remove_theme_stylebox_override(st)
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("1f9d4f") if st != "pressed" else Color("167a3c")
		sb.border_color = Color("b8ffd4")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0.24, 1.0, 0.54, 0.45)
		sb.shadow_size = 10
		info_btn.add_theme_stylebox_override(st, sb)

## 2026-11-25 look pass: bars glide to their new value (a bar that wraps round, e.g. the 🧬 bar after a full
## bar, jumps straight back down).
func _ease_bar(b: ProgressBar, v: float) -> void:
	if v < b.value - 0.5 or absf(v - b.value) < 0.002:
		b.value = v
	else:
		b.value = lerpf(b.value, v, clampf(get_process_delta_time() * 10.0, 0.0, 1.0))

## Outline so HUD text reads over the bright shallow water and light shafts.
func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0.02, 0.06, 0.85))
	l.add_theme_constant_override("outline_size", 6)

func _update_env() -> void:
	var e = engine
	var depth_txt: String = tr("Depth: %d m (limit %d m)") % [int(e.depth_m()), int(e.max_depth_m())]
	var temp_txt: String = tr("Water: %d °C (limit %d °C)") % [int(round(e.temp())), int(ceil(e.min_temp()))]
	if e.too_deep > 0.0:
		depth_txt = "⚠ " + depth_txt
	if e.too_cold > 0.0:
		temp_txt = "⚠ " + temp_txt
	env_label.text = depth_txt + "\n" + temp_txt
	var warn: bool = e.too_deep > 0.0 or e.too_cold > 0.0
	# Amber while you are close to a limit: the cold comes from depth AND from cold currents sideways.
	var near: bool = e.temp() < e.min_temp() + 2.5 or e.depth_m() > e.max_depth_m() - 25.0
	env_label.add_theme_color_override("font_color", Color("ff8a8a") if warn else (Color("ffd479") if near else Color(0.8, 0.92, 1.0, 0.9)))

## One row per ailment: its name, the seconds left and a bar that empties as it wears off.
func _update_ailments() -> void:
	var e = engine
	var ids: Array = e.ailments.keys()
	ids.sort()
	var sig := ",".join(ids)
	if sig != _ail_sig:
		_ail_sig = sig
		for ch in ail_box.get_children():
			ail_box.remove_child(ch)
			ch.queue_free()
		for id in ids:
			var l := Label.new()
			l.add_theme_font_size_override("font_size", 18)
			l.add_theme_color_override("font_color", Color("d7ff2a"))
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ail_box.add_child(l)
			var bar := _bar(Color("b8e02a"))
			bar.custom_minimum_size = Vector2(230, 8)
			ail_box.add_child(bar)
	for i in ids.size():
		var id: String = ids[i]
		var left: float = e.ailments[id]
		var full: float = maxf(float(e.ail_full.get(id, left)), 0.01)
		(ail_box.get_child(i * 2) as Label).text = "☠ " + tr(Data.AILMENTS[id].name) + "  " + tr("%ds") % int(ceil(left))
		(ail_box.get_child(i * 2 + 1) as ProgressBar).value = clampf(left / full, 0.0, 1.0)

func _update_missions() -> void:
	if not is_inside_tree():
		return
	get_tree().call_group("ev_mission_pic", "queue_redraw")      # the mission pictures swim in place
	var rows: Array = engine.mission_rows()
	var sig := ""
	_hunt_left = -1.0
	for r in rows:
		sig += "%s|%d|%s|%d;" % [r.text, int(r.frac * 20.0), str(r.done), int(float(r.get("left", 0.0)) * 30.0)]
		if r.has("left"):
			_hunt_left = float(r.left)
	if sig == _mission_sig:
		return
	_mission_sig = sig
	for ch in mission_box.get_children():
		mission_box.remove_child(ch)
		ch.queue_free()
	mission_panel.visible = not rows.is_empty()
	var head := Label.new()
	head.text = tr("Missions")
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", Color("ffd479"))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_box.add_child(head)
	for r in rows:
		var l := Label.new()
		var text: String = tr(r.text)
		if r.args.size() > 0:
			var args: Array = []
			for a in r.args:
				args.append(tr(a) if typeof(a) == TYPE_STRING else a)
			text = text % args
		l.text = ("✔ " if r.done else ("⏱ " if r.has("left") else "▸ ")) + text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(260, 0)
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.5) if r.done else Color.WHITE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		#if r.has("species") and str(r.species) != "":
		# owner 2026-12-19 ("eat a euglena... we have no idea what they are"): a small picture of the creature.
		# owner 2026-12-29: every mission has a picture now (an animal, a boss, or a sign), and a mission for an
		# animal that lives only deep down (or only near the surface) says so under its line.
		if true:
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_constant_override("separation", 6)
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(MISSION_PIC, MISSION_PIC)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			#pic.draw.connect(_draw_mission_pic.bind(pic, str(r.species), bool(r.done)))
			pic.draw.connect(_draw_mission_pic.bind(pic, r.duplicate()))
			pic.modulate.a = 0.5 if r.done else 1.0
			pic.add_to_group("ev_mission_pic")
			l.custom_minimum_size = Vector2(260 - MISSION_PIC - 6, 0)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(pic)
			if r.has("deep") or r.has("shallow"):
				var col2 := VBoxContainer.new()
				col2.mouse_filter = Control.MOUSE_FILTER_IGNORE
				col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				col2.add_theme_constant_override("separation", 0)
				col2.add_child(l)
				var where := Label.new()
				where.text = (tr("Deep water: below %d m") % int(r.deep)) if r.has("deep") else (tr("Shallow water: above %d m") % int(r.shallow))
				where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				where.custom_minimum_size = Vector2(260 - MISSION_PIC - 6, 0)
				where.add_theme_font_size_override("font_size", 15)
				where.add_theme_color_override("font_color", Color("7ec8ff") if r.has("deep") else Color("ffe08a"))
				where.modulate.a = 0.5 if r.done else 1.0
				where.mouse_filter = Control.MOUSE_FILTER_IGNORE
				col2.add_child(where)
				line.add_child(col2)
			else:
				line.add_child(l)
			mission_box.add_child(line)
		#else:
		#	mission_box.add_child(l)
		var bar := _bar(Color("ffc233") if not r.done else Color("6fbf5a"))
		bar.custom_minimum_size = Vector2(0, 8)
		bar.value = r.frac
		mission_box.add_child(bar)
		if r.has("left"):                 # a hunt: its clock runs down under the progress bar
			l.add_theme_color_override("font_color", Color("ffb37a"))
			var clock := _bar(Color("ff7a3a"))
			clock.custom_minimum_size = Vector2(0, 5)
			clock.value = float(r.left)
			mission_box.add_child(clock)

const MISSION_PIC := 40.0

## The creature a mission asks for, drawn small beside it the way it looks in the water right now
## (a toxic or rare one has its animal form once you are size 3+).
#func _draw_mission_pic(c: Control, id: String, done: bool) -> void:
func _draw_mission_pic(c: Control, row: Dictionary) -> void:
	var done: bool = row.done
	var o := c.size / 2.0
	var kind: String = str(row.get("pic", "species"))
	if kind == "boss":            # the boss itself, at rest
		Art.disc(c, o, c.size.x * 0.5, Color(0.12, 0.0, 0.02, 0.3 if done else 0.6))
		var still := {"id": str(row.get("boss", "")), "state": "idle", "t": 0.0, "dur": 1.0, "face": 0.0, "hit": 0.0, "stun": 0.0,
			"aim": 0.0, "grab": 0.0, "minions": [], "r": c.size.x * 0.2}
		BossArt.draw(c, o, c.size.x * 0.2, still, pulse, voodoo)
		return
	if kind != "species" or str(row.get("species", "")) == "":
		Art.disc(c, o, c.size.x * 0.5, Color(0.0, 0.03, 0.08, 0.3 if done else 0.6))
		c.draw_set_transform(o, 0.0, Vector2.ONE * c.size.x / 40.0)
		Icons.mission(c, kind, pulse)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var id: String = str(row.species)
	var sp := Data.species_of(id)
	var lvl: int = engine.level()
	if sp.role != "toxic" and sp.role != "rare" and typeof(sp.get("mass")) == TYPE_ARRAY:
		lvl = EvEngine.size_level((float(sp.mass[0]) + float(sp.mass[1])) * 0.5)
	Art.disc(c, o, c.size.x * 0.5, Color(0.0, 0.03, 0.08, 0.3 if done else 0.6))
	if not done:
		Art.draw_halo(c, o, c.size.x * 0.2, str(sp.role), pulse)
	Art.draw_creature(c, o, c.size.x * 0.3, sp, 0.0, pulse, 3.0, voodoo, lvl, false)
	# lives only deep down: a blue arrow down in the corner (only near the surface: a yellow one up)
	if row.has("deep") or row.has("shallow"):
		var down: float = 1.0 if row.has("deep") else -1.0
		var ac := Color("7ec8ff") if row.has("deep") else Color("ffe08a")
		var tip := Vector2(c.size.x - 6.0, c.size.y * 0.5 + down * (c.size.y * 0.5 - 4.0))
		c.draw_line(tip - Vector2(0.0, down * 11.0), tip, ac, 2.5, true)
		c.draw_line(tip, tip + Vector2(-4.5, -down * 5.0), ac, 2.5, true)
		c.draw_line(tip, tip + Vector2(4.5, -down * 5.0), ac, 2.5, true)

func _open_info() -> void:
	if screens.visible or not started or not engine.has_bars():
		return
	controls.release()
	get_tree().paused = true                  # the world stands still while you look at your creature
	screens.col2 = color2
	screens.col3 = color3
	screens.finish = str(prefs.finish)
	screens.finishes = prefs.finishes.duplicate()
	screens.open_info(engine, color, voodoo)

func _on_screens_closed() -> void:
	controls.release()
	get_tree().paused = false

# ---------- "you unlocked ..." pop-ups: the game stops and tells you what happened ----------

func _build_popup() -> void:
	popup = Control.new()
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.process_mode = Node.PROCESS_MODE_ALWAYS
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.07, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(dim)
	var box := CenterContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(box)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.04, 0.08, 0.15, 0.97)
	ps.border_color = Color("29e6ff")
	ps.set_border_width_all(3)
	ps.set_corner_radius_all(18)
	ps.set_content_margin_all(26)
	ps.shadow_color = Color(0.16, 0.9, 1.0, 0.28)   # 2026-11-25 look pass: a cyan glow round the card
	ps.shadow_size = 22
	ps.anti_aliasing = true
	_popup_panel = panel
	panel.resized.connect(_center_popup_pivot)
	panel.add_theme_stylebox_override("panel", ps)
	box.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	popup_title = Label.new()
	popup_title.add_theme_font_size_override("font_size", 34)
	popup_title.add_theme_color_override("font_color", Color("ffd479"))
	popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(popup_title)
	popup_text = Label.new()
	popup_text.add_theme_font_size_override("font_size", 24)
	popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_text.custom_minimum_size = Vector2(560, 0)
	popup_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(popup_text)
	var ok := Button.new()
	ok.text = tr("Continue")
	ok.custom_minimum_size = Vector2(0, 64)
	ok.focus_mode = Control.FOCUS_NONE
	ok.pressed.connect(_close_popup)
	v.add_child(ok)
	add_child(popup)

func _show_popup(title: String, text: String) -> void:
	_popup_queue.append([title, text])
	if not popup.visible:
		_next_popup()

func _next_popup() -> void:
	if _popup_queue.is_empty():
		popup.visible = false
		get_tree().paused = false
		return
	var item: Array = _popup_queue.pop_front()
	popup_title.text = item[0]
	popup_text.text = item[1]
	popup.visible = true
	_pop_in()
	controls.release()
	get_tree().paused = true

## The card springs in (scale + fade) and the dim fades up. The popup runs while paused, so its tween does too.
func _center_popup_pivot() -> void:
	_popup_panel.pivot_offset = _popup_panel.size / 2.0

func _pop_in() -> void:
	if _popup_panel == null:
		return
	_popup_panel.pivot_offset = _popup_panel.size / 2.0
	_popup_panel.scale = Vector2(0.82, 0.82)
	popup.modulate.a = 0.0
	var tw := popup.create_tween().set_parallel(true)
	tw.tween_property(popup, "modulate:a", 1.0, 0.18)
	tw.tween_property(_popup_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _close_popup() -> void:
	_sfx("tap")
	_next_popup()

# ---------- effects ----------

func _spawn_burst(p: Vector2, col: Color, n: int, speed: float, size_: float, ring_r: float) -> void:
	for i in n:
		var a := randf() * TAU
		particles.append({"pos": p, "vel": Vector2.RIGHT.rotated(a) * randf_range(0.3, 1.0) * speed,
			"life": randf_range(0.4, 0.9), "max": 0.9, "col": col, "size": size_ * randf_range(0.6, 1.2), "ring": 0.0})
	if ring_r > 0.0:
		particles.append({"pos": p, "vel": Vector2.ZERO, "life": 0.5, "max": 0.5, "col": col, "size": 0.0, "ring": ring_r})

func _handle_events() -> void:
	var inf = info if not engine.cheated else null      # a run that used the testing panel records nothing
	for ev in engine.events:
		match ev.type:
			"boss_warn":
				_banner(tr("Something huge is stirring…"))
				_snd("roar", 0.7, -4.0)
				hurt = maxf(hurt, 0.4)
			"boss":
				var bd: Dictionary = Data.boss_of(ev.id)
				_play_music()
				_snd("roar")
				_show_popup(tr(str(bd.name)), tr(str(bd.real)) + "\n\n" + tr("How to fight it: swim into it to bite it. Each bite pushes you back off it.") + "\n" + tr(str(bd.how)))
			"boss_tell":
				_snd("roar", 1.4 if ev.id == "snapjaw" else 0.9, -8.0)
			"boss_attack":
				_snd("whoosh", 0.6)
			"boss_snap", "boss_grab":
				_snd("snap")
			"boss_tired":
				pass
			"boss_bitten":
				_spawn_burst(ev.pos, Color("ffd479") if ev.dizzy else Color.WHITE, 10 if ev.dizzy else 6, 200.0, 4.0, 0.0)
				bump = maxf(bump, 0.08)
				_shake(0.6 if ev.dizzy else 0.35)
				_snd("chomp", 0.8 if ev.dizzy else 1.0)
			"boss_block":
				_spawn_burst(ev.pos, Color(0.85, 0.9, 1.0), 6, 160.0, 3.0, 0.0)
				_snd("clang")
			"boss_stun":
				_banner(tr("Stunned! Bite now!"))
				_snd("zap")
			"boss_ink":
				_snd("whoosh", 0.5)
			"boss_young":
				_spawn_burst(ev.pos, Color(0.5, 1.0, 1.0), 6, 120.0, 3.0, 0.0)
			"boss_young_hit":
				_spawn_burst(ev.pos, Color(0.5, 1.0, 1.0), 8, 160.0, 3.0, 0.0)
			"boss_left":
				_banner(tr("%s swam away. It will be back.") % tr(str(Data.boss_of(ev.id).name)))
				_play_music()
			"boss_beaten":
				var bd2: Dictionary = Data.boss_of(ev.id)
				_spawn_burst(ev.pos, Color("ffd23f"), 60, 520.0, 7.0, float(ev.r) * 1.5)
				_spawn_burst(ev.pos, Color(bd2.col), 40, 380.0, 6.0, float(ev.r))
				bump = 0.4
				_shake(1.0)
				_snd("roar", 0.5)
				_snd("evolve")
				_banner(tr("%s defeated! +%d DNA") % [tr(str(bd2.name)), int(ev.dna)])
				_play_music()
				if inf:
					inf.high("Best bosses in a run", int(ev.n))
					if engine.difficulty == "hardcore":
						inf.high("Best Hardcore bosses", int(ev.n))
			"streak":
				# each meal in a row sounds a note higher, and the counter jumps
				streak_pop = 1.0
				_snd("chime", minf(1.0 + 0.09 * float(int(ev.n) - 1), 2.4), -9.0)
				if inf:
					inf.high("Best streak", int(ev.n))
			"frenzy":
				_banner(tr("Feeding frenzy!"))
				_snd("evolve", 1.3, -3.0)
				_shake(0.5)
				bump = maxf(bump, 0.3)
				var fr0: float = EvEngine.radius_of(engine.player.mass)
				_spawn_burst(engine.player.pos, Color("ffb13a"), 26, 380.0, 5.0, fr0 * 3.0)
			"streak_end":
				pass
			"bloom":
				_banner(tr("A plankton bloom is drifting by"))
				_snd("chime", 0.7, -8.0)
			"hunt":
				_banner(tr("Hunt: %s ×%d") % [tr(str(Data.species_of(ev.species).name)), int(ev.n)])
				_snd("roar", 1.6, -10.0)
			"hunt_over":
				_banner(tr("The hunt got away."))
			# The deep (docs/claude/evolution.md "The deep")
			"deep_find":
				match str(ev.kind):
					"pearl":
						_banner(tr("Something glows in the dark water"))
					"plume":
						_banner(tr("A warm plume: warm water and food"))
					"fall":
						_banner(tr("A whale fall! A feast in the deep"))
				_snd("chime", 0.6, -8.0)
			"pearl":
				_banner(tr("Golden pearl! +1 DNA") if ev.gold else tr("Deep pearl!"))
				_snd("evolve" if ev.gold else "chime", 1.3)
				_spawn_burst(ev.pos, Color("ffd76a") if ev.gold else Color("bff4ff"), 22, 260.0, 4.0, EvEngine.radius_of(engine.player.mass) * 1.8)
				bump = maxf(bump, 0.2)
				if inf:
					inf.add("Pearls found")
			"whale_fall":
				_banner(tr("You fed on the whale fall."))
				_snd("evolve")
			"ambush":
				_banner(tr("It was a lure!"))
				_snd("roar", 1.2, -6.0)
				_shake(0.7)
			"hunt_done":
				_banner(tr("Hunt complete! Healed and charged."))
				_snd("evolve")
				_spawn_burst(engine.player.pos, Color("ff9a3a"), 30, 320.0, 5.0, EvEngine.radius_of(engine.player.mass) * 2.6)
			"food":
				_spawn_burst(ev.pos, FOOD[int(ev.pos.x) % FOOD.size()], 3, 70.0, 3.0, 0.0)
				bump = maxf(bump, 0.03)
				_snd("speck", randf_range(0.9, 1.25), -6.0)
			"cell":
				if ev.role == "rare" and inf:
					inf.add("Rare eaten")
				var sp := Data.species_of(ev.species)
				_spawn_burst(ev.pos, sp.col, 14, 220.0, 5.0, EvEngine.radius_of(ev.mass) * 1.6)
				bump = 0.1
				var vl := EvEngine.size_level(ev.mass)
				# one of three meal sounds, never the same twice running (owner 2026-10-30; it was always "eat", "gulp" from size 3)
				_eat_snd = (_eat_snd + 1 + randi() % (EAT_SOUNDS.size() - 1)) % EAT_SOUNDS.size()
				_snd(EAT_SOUNDS[_eat_snd], 1.25 / (1.0 + 0.12 * float(vl - 1)) * randf_range(0.93, 1.07))
			"jolt":
				lurch = 1.0
				_spawn_burst(engine.player.pos - ev.dir * EvEngine.radius_of(engine.player.mass), color, 4, 90.0, 3.0, 0.0)
			"tail":
				tail_grow = 0.0
				_snd("evolve")
				_show_popup(tr("You unlocked a tail!"), tr("A small tail grows out of your body. You swim much faster."))
			"eye":
				eye_open = 0.0
				_snd("evolve")
				_show_popup(tr("You unlocked an eye!"), tr("A slit opens in a lump on your body: an eye! You see farther, and your health and growth bars appear."))
			"tree":
				_snd("evolve")
				_show_popup(tr("The evolution tree is open!"), tr("Spend your DNA on the 🧬 screen, next to pause.") + "\n" + tr("Eating fills the green 🧬 bar: each time it is full you get 1 DNA."))
				_banner(tr("+%d DNA") % int(ev.get("dna", 0)))
			"ailment_end":
				if inf:
					inf.add("Recoveries")             # got sick and lived until it wore off
			"evaded":
				if inf:
					inf.add("Creatures evaded")
			"comeback":
				if inf:
					inf.add("Comebacks")
			"revenge":
				if inf:
					inf.add("Revenge")
			"stun_count":
				if inf:
					inf.high("Most stunned", ev.count)
			"close_call":
				_banner(tr("Close call! You stayed alive near a hunter."))
				if inf:
					inf.high("Close call", 8)
			"place":
				_banner(tr("You can see the surface!") if ev.what == "surface" else tr("You are entering deeper waters."))
			"mission":
				_banner(tr("Mission complete!"))
				_snd("chime")
			"grow":
				_banner(tr("You grew!"))
				bump = 0.25
			"level":
				_banner(tr("Size %d!") % int(ev.level))     # DNA comes one point at a time from the 🧬 bar
				var lr: float = EvEngine.radius_of(engine.player.mass)
				_spawn_burst(engine.player.pos, color.lerp(Color.WHITE, 0.3), 30, 360.0, 5.0, lr * 3.0)   # 2026-11-25 look pass
				_spawn_burst(engine.player.pos, Color("ffd23f"), 16, 240.0, 4.0, lr * 2.0)
				_play_music()
				_snd("evolve")
				bump = 0.3
				if _demo_over(engine.stage()):
					home.demo_home("evolution")
					return
				if int(ev.level) == Data.LEVELS.size():      # size 10: The Tank (once per creature: the size event comes once a run)
					_offer_tank()
			"growth_cap":
				_banner(tr("Full! Buy Growth in the 🧬 tree to grow"))
			"dna":
				_banner(tr("+1 DNA"))
			"dna_tick":
				# A full 🧬 bar: a green sparkle on you and a soft chime, no banner (it comes every few meals).
				_spawn_burst(engine.player.pos, Color("7dff3a"), 8, 140.0, 3.0, EvEngine.radius_of(engine.player.mass) * 1.6)
				_snd("chime", 1.5, -10.0)
			"seen":
				pass                # no labels: you find out what things are by meeting them
			"ailment":
				_banner(tr("Poisoned: %s") % tr(Data.AILMENTS[ev.id].name))
				_snd("poison")
			"resist":
				var rs: Dictionary = Data.RESISTS[ev.id]
				var rank_txt := "%d/%d" % [int(ev.rank), Data.RESIST_AT.size()]
				_snd("evolve")
				if int(ev.rank) == 1:
					_show_popup(tr("Your body adapted!"), tr("You got %s so often that you resist it now: %s %s, free.") % [tr(Data.AILMENTS[ev.id].name), tr(rs.name), rank_txt] + "\n" + tr(rs.desc))
				else:
					_banner(tr(rs.name) + " " + rank_txt)
			"immune":
				_banner(tr("Immune to %s") % tr(Data.AILMENTS[ev.id].name))
			"env":
				_banner(tr("Too cold! Swim toward warmer water, or evolve Antifreeze.") if ev.what == "cold" else tr("Too deep! The pressure hurts: swim up, or evolve Pressure cells."))
				hurt = 1.0
				_snd("bite", 0.6)
			"env_warn":
				_banner(tr("The water is getting colder. Turn back soon!") if ev.what == "cold" else tr("The water is getting deeper. Turn back soon!"))
			"rare_dna":
				_banner(tr("%s: +%d DNA") % [tr(str(Data.species_of(ev.species).name)), int(ev.dna)])
			"rare":
				if int(ev.get("rank", 0)) > 1:
					_banner(tr("Rare trait: %s") % (tr(str(ev.name)) + " %d/3" % int(ev.rank)))
				else:
					_banner(tr("Rare trait: %s") % tr(str(ev.name)))
				_spawn_burst(engine.player.pos, Color("ffd23f"), 24, 260.0, 5.0, EvEngine.radius_of(engine.player.mass) * 2.0)
				_snd("evolve")
				_maybe_finish()
			"hurt":
				hurt = 1.0
				_shake(0.7)
				_snd("bite")
			"dash":
				_spawn_burst(ev.pos, color, 10, 300.0, 4.0, 0.0)
				_snd("whoosh")
			"spit":
				_snd("spit")
			"ink", "lure", "camo", "decoy", "suction", "grab", "sonar":
				_snd("whoosh", 0.8)
			"spit_hit":
				_spawn_burst(ev.pos, Color("9bff5a"), 8, 140.0, 4.0, 0.0)
			"shock":
				var shock_col := Color("7be0ff") if ev.id == "shock" else Color("ffffff")
				_spawn_burst(ev.pos, shock_col, 24, 420.0, 4.0, ev.radius)
				_snd("zap")
			"death":
				_shake(1.0)
				_spawn_burst(ev.pos, color, 46, 420.0, 7.0, EvEngine.radius_of(engine.player.mass) * 2.2)

## Screen shake (a hit, a boss bite, a frenzy). Never under Options > Reduce motion.
func _shake(k: float) -> void:
	var st = get_node_or_null("/root/Settings")
	if st != null and bool(st.get("reduce_motion")):
		return
	shake = maxf(shake, k)

## A soft round glow (white centre fading to nothing), made once; tinted per draw.
static var _glow: Texture2D
static func _glow_tex() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.35))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow

func _update_particles(delta: float) -> void:
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= maxf(0.0, 1.0 - 2.2 * delta)
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0.0)
	bump = maxf(0.0, bump - delta * 0.5)
	hurt = maxf(0.0, hurt - delta * 1.5)

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	return (p - engine.player.pos) * zoom + field.size / 2.0 + _shake_off

var _shake_off := Vector2.ZERO

## The cell parts on your body (nucleus, vacuoles ...) fade out between size 2 and size 3.
func _cell_fade() -> float:
	var pm: float = engine.player.mass
	return clampf((Data.LEVELS[2] - pm) / (Data.LEVELS[2] - Data.LEVELS[1]), 0.0, 1.0)

func _player_state() -> Dictionary:
	return {
		"cell": _cell_fade(), "plan": engine.plan(), "lvl": engine.level(),
		"move_rank": engine.move_rank, "sight_rank": engine.sight_rank, "eye_open": eye_open, "tail_grow": tail_grow,
		"owned": engine.owned, "specials": engine.specials, "ailments": engine.ailments,
		"speed": clampf(engine.player.vel.length() / 300.0, 0.0, 1.0), "voodoo": voodoo,
		"dash": engine.dash_t > 0.0, "lurch": lurch, "col2": color2, "col3": color3, "finish": str(prefs.finish),
	}

func _draw_field() -> void:
	var s := field.size
	_update_water(s)
	if engine == null:
		return
	_update_overlay(s)
	_shake_off = Vector2(sin(pulse * 71.0), cos(pulse * 57.0)) * shake * shake * 9.0 if shake > 0.0 else Vector2.ZERO
	# 2026-12-29 graphics pass: far silhouettes, bubbles and deep-water lights behind everything (once you can see),
	# and creatures give off a little light of their own in the dark below ~60 m (Art.deep)
	if engine.has_bars():
		Backdrop.draw(field, s, engine.player.pos, zoom, pulse, float(EvEngine.TUNING.units_per_m), _water_col(), voodoo)
		Art.deep = clampf((engine.depth_m() - 60.0) / 140.0, 0.0, 1.0)
	_draw_surface(s)
	var c := s / 2.0
	var lim := vis_r * 1.3
	var margin := 40.0
	# Plankton blooms: a soft green-gold glow around the cloud of specks (seen from far, so you swim to it).
	for b in engine.blooms:
		var bp := _w2s(b.pos)
		var br0: float = float(b.r) * zoom
		if bp.x < -br0 * 2.0 or bp.y < -br0 * 2.0 or bp.x > s.x + br0 * 2.0 or bp.y > s.y + br0 * 2.0:
			continue
		var ba: float = clampf(float(b.t) / 6.0, 0.0, 1.0) * (0.75 + 0.25 * sin(pulse * 1.7))
		var gt := _glow_tex()
		field.draw_texture_rect(gt, Rect2(bp - Vector2.ONE * br0 * 1.9, Vector2.ONE * br0 * 3.8), false, Color(0.75, 1.0, 0.45, 0.2 * ba))
		field.draw_texture_rect(gt, Rect2(bp - Vector2.ONE * br0 * 1.1, Vector2.ONE * br0 * 2.2), false, Color(1.0, 0.92, 0.5, 0.16 * ba))
	_draw_deep(s)
	# Food: glowing spores that breathe.
	var fr: float = maxf(EvEngine.radius_of(EvEngine.TUNING.food_mass) * zoom, 3.0)
	# Food specks are always there, at every size (owner 2026-10-24: they used to vanish at size 4); once they are
	# far smaller than you they are drawn a little fainter, as specks in the water.
	var food_a: float = 1.0 if engine.visibility_of(EvEngine.TUNING.food_mass) >= 1.0 else 0.7
	for i in engine.food.size():
		var sp := _w2s(engine.food[i])
		if sp.x < -margin or sp.y < -margin or sp.x > s.x + margin or sp.y > s.y + margin or sp.distance_to(c) > lim:
			continue
		var col: Color = FOOD[i % FOOD.size()]
		var br := 1.0 + 0.18 * sin(pulse * 3.0 + float(i) * 1.7)
		Art.disc(field, sp, fr * 3.4 * br, Color(col, 0.07 * food_a))
		Art.disc(field, sp, fr * 2.0 * br, Color(col, 0.16 * food_a))
		Art.disc(field, sp, fr * br, Color(col, food_a))
		Art.disc(field, sp - Vector2(fr, fr) * 0.25, fr * 0.35, Color(1, 1, 1, 0.8 * food_a))
	# Other creatures, small first so big ones cover them.
	var pm: float = engine.player.mass
	var ratio: float = engine.eat_ratio()
	var list: Array = engine.npcs.duplicate()
	list.sort_custom(_by_mass)
	for n in list:
		var sp2 := _w2s(n.pos)
		var r: float = EvEngine.radius_of(n.mass) * zoom
		if sp2.x < -r * 2.0 - margin or sp2.y < -r * 2.0 - margin or sp2.x > s.x + r * 2.0 + margin or sp2.y > s.y + r * 2.0 + margin or sp2.distance_to(c) > lim + r:
			continue
		var vis: float = engine.visibility_of(n.mass)
		if n.role == "rare" or n.role == "toxic":
			vis = 1.0             # special creatures are always shown
		if vis <= 0.0:
			continue
		if vis < 1.0:
			Art.disc(field, sp2, maxf(r * 0.6, 2.0), Color(1, 1, 1, 0.28))   # worth nothing to you: a drifting particle
			continue
		var kind := "none"
		if n.role == "toxic" or n.role == "rare":
			kind = n.role
		elif n.role == "hunter" and EvEngine.can_eat(n.mass, pm):
			kind = "hunter"           # just a red glow, no label
		var hd: float = n.vel.angle() if n.vel.length() > 4.0 else n.wander.angle()
		Art.draw_halo(field, sp2, r, kind, pulse)
		Art.draw_creature(field, sp2, r, Data.species_of(n.species), hd, pulse, float(int(n.id) % 97) * 1.37, voodoo, EvEngine.size_level(n.mass), engine.level() <= 2)
	# The boss, over every other creature (it is far bigger than all of them), and the Grey Kraken's ink.
	if not engine.boss.is_empty():
		var b: Dictionary = engine.boss
		if b.ink_t > 0.0:
			var ic2 := _w2s(b.ink_pos)
			var ir2: float = b.r * 2.4 * zoom
			for q in 9:
				var off := Vector2.RIGHT.rotated(float(q) * 0.7 + pulse * 0.15) * ir2 * 0.5
				Art.disc(field, ic2 + off, ir2 * (0.6 + 0.05 * sin(pulse + float(q))), Color(0.05, 0.03, 0.08, 0.45 * minf(b.ink_t, 1.0)))
		BossArt.draw(field, _w2s(b.pos), b.r * zoom, b, pulse, voodoo)
	# Effects under the player's own cell
	for p in particles:
		var a2: float = clampf(p.life / p.max, 0.0, 1.0)
		var pp: Vector2 = _w2s(p.pos)
		if p.ring > 0.0:
			var rr: float = p.ring * zoom * (1.2 - a2 * 0.6)
			Art.arc(field, pp, rr, 0.0, TAU, 40, Color(p.col, a2 * 0.7), 3.0, true)
			Art.arc(field, pp, rr * 0.82, 0.0, TAU, 32, Color(p.col, a2 * 0.25), 6.0, false)   # a fainter inner echo (2026-11-25)
		else:
			# 2026-11-25 look pass: a soft glow round each spark, and a white-hot core while it is fresh
			var pr2: float = p.size * zoom + 1.0
			field.draw_texture_rect(_glow_tex(), Rect2(pp - Vector2(pr2, pr2) * 3.0, Vector2(pr2, pr2) * 6.0), false, Color(p.col, a2 * 0.45))
			Art.disc(field, pp, pr2, Color(p.col, a2))
			if a2 > 0.6:
				Art.disc(field, pp, pr2 * 0.5, Color(1, 1, 1, (a2 - 0.6) * 2.0))
	# Ability effects: the ink cloud, acid shots, the lure's glow.
	if engine.ink_t > 0.0:
		var ir: float = engine.ability_radius("ink") * zoom
		var ic := _w2s(engine.ink_pos)
		for q in 7:
			var off := Vector2.RIGHT.rotated(float(q) * 0.9 + pulse * 0.2) * ir * 0.45
			Art.disc(field, ic + off, ir * (0.55 + 0.05 * sin(pulse + float(q))), Color(0.25, 0.15, 0.4, 0.28 * minf(engine.ink_t, 1.0)))
	#for sh in engine.shots:
	#	var sp3 := _w2s(sh.pos)
	#	if sh.get("kind", "spit") == "harpoon":
	#		var back: Vector2 = sh.vel.normalized() * 44.0 * zoom
	#		field.draw_line(sp3 - back, sp3, Color("d58bff"), 4.0, true)
	#		Art.disc(field, sp3, 6.0 * zoom + 2.0, Color("f0c8ff"))
	#	else:
	#		Art.disc(field, sp3, 10.0 * zoom + 3.0, Color("9bff5a", 0.25))
	#		Art.disc(field, sp3, 5.0 * zoom + 2.0, Color("c8ff8a"))
	# 2026-12-19: a spit / harpoon is a spreading wave: a cloud of acid (green) or venom (violet) with a bright front
	for sh in engine.shots:
		var sp3 := _w2s(sh.pos)
		var wr: float = float(sh.get("r", 14.0)) * zoom
		var fade: float = clampf(float(sh.life) / maxf(float(sh.get("life0", 1.0)), 0.001) * 1.6, 0.0, 1.0)
		var harp: bool = sh.get("kind", "spit") == "harpoon"
		var wc := Color("c77dff") if harp else Color("9bff5a")
		var gt := _glow_tex()
		field.draw_texture_rect(gt, Rect2(sp3 - Vector2.ONE * wr * 1.3, Vector2.ONE * wr * 2.6), false, Color(wc, 0.55 * fade))
		var fwd: Vector2 = sh.vel.normalized() if sh.vel.length() > 1.0 else Vector2.RIGHT
		for q in 5:
			var off := fwd.rotated(float(q - 2) * 0.55) * wr * 0.55 + Vector2(sin(pulse * 3.0 + q), cos(pulse * 2.3 + q)) * wr * 0.08
			Art.disc(field, sp3 + off, wr * 0.38, Color(wc.lerp(Color.WHITE, 0.2), 0.22 * fade))
		Art.arc(field, sp3, wr, fwd.angle() - 1.1, fwd.angle() + 1.1, 18, Color(wc.lerp(Color.WHITE, 0.5), 0.8 * fade), maxf(3.0, wr * 0.07), true)
	# Grab tentacles: two long arms lash out and pull back (owner 2026-12-19)
	if not engine.tentacle.is_empty():
		_draw_tentacles(field, c)
	# The decoy: a pale copy of you.
	if engine.decoy.t > 0.0:
		var dc := _w2s(engine.decoy.pos)
		var dr: float = EvEngine.radius_of(pm) * zoom
		Art.draw_player(field, dc, dr, color, engine.decoy.vel.angle() if engine.decoy.vel.length() > 5.0 else heading, pulse, _player_state())
		Art.disc(field, dc, dr * 1.2, Color(BG, 0.4))
		Art.arc(field, dc, dr * 1.3, 0.0, TAU, 24, Color(color, 0.5), 2.0, true)
	# Tentacles holding a creature; suction pulling prey in.
	for n in engine.npcs:
		if n.get("held", 0.0) > 0.0:
			var hp3 := _w2s(n.pos)
			field.draw_line(c, hp3, Color(color, 0.8), maxf(EvEngine.radius_of(pm) * zoom * 0.12, 3.0), true)
	if engine.suction_t > 0.0:
		var sr: float = engine.ability_radius("suction") * zoom
		for q in 10:
			var f := fposmod(pulse * 1.3 + float(q) * 0.1, 1.0)
			var dir := Vector2.RIGHT.rotated(TAU * float(q) / 10.0)
			field.draw_line(c + dir * sr * (1.0 - f), c + dir * sr * (1.0 - f - 0.1), Color(color, 0.5 * f), 3.0, true)
	if engine.alive:
		var pr: float = EvEngine.radius_of(pm) * zoom * (1.0 + bump)
		if engine.lure_t > 0.0:
			var tip := c + Vector2.RIGHT.rotated(heading) * pr * 2.1
			field.draw_line(c + Vector2.RIGHT.rotated(heading) * pr * 0.8, tip, Color(color, 0.8), maxf(pr * 0.08, 2.0), true)
			var lg := 1.0 + 0.2 * sin(pulse * 6.0)
			Art.disc(field, tip, pr * 0.5 * lg, Color(1, 0.95, 0.5, 0.9))
			Art.disc(field, tip, pr * 1.2 * lg, Color(1, 0.95, 0.5, 0.18))
			Art.arc(field, c, engine.ability_radius("lure") * zoom, 0.0, TAU, 64, Color(1, 0.95, 0.5, 0.12), 2.0, true)
		# 2026-11-25 look pass: your own soft light in the water (breathes; brighter for a moment after a meal)
		var gl := pr * (3.2 + 0.15 * sin(pulse * 2.2))
		field.draw_texture_rect(_glow_tex(), Rect2(c - Vector2(gl, gl), Vector2(gl, gl) * 2.0), false, Color(color, 0.13 + bump * 0.6))
		Art.draw_player(field, c, pr, color, heading, pulse, _player_state())
		if engine.camo_t > 0.0:
			Art.disc(field, c, pr * 1.15, Color(BG, 0.55))
			Art.arc(field, c, pr * 1.3, 0.0, TAU, 24, Color(1, 1, 1, 0.3), 2.0, true)
	Art.deep = 0.0         # (the menus draw creatures too: they are never in the deep)
	# round 3 (2026-12-29): big soft bubbles and sun specks pass in front of everything, faintly
	if engine.has_bars():
		Backdrop.draw_front(field, s, engine.player.pos, zoom, pulse, float(EvEngine.TUNING.units_per_m), voodoo)

func _update_overlay(s: Vector2) -> void:
	var blur: float = Data.BLUR[engine.clarity()]
	if engine.sight_rank <= 1:
		blur += 0.9
	var mat: ShaderMaterial = _blur_mat if blur > 0.01 else _dark_mat
	if mat == null:
		return
	if overlay.material != mat:
		overlay.material = mat
	mat.set_shader_parameter("center", s / 2.0)
	mat.set_shader_parameter("rect_size", s)
	mat.set_shader_parameter("radius", vis_r)
	# a very dark version of the water you are in (so the edge of sight reads as murk, not a black hole)
	mat.set_shader_parameter("gloom", _water_col().darkened(0.72) if engine.has_bars() else Color.BLACK)
	if mat == _blur_mat:
		mat.set_shader_parameter("blur", blur * 2.5)      # a circle of this many pixels, wider toward the edge of your sight
		mat.set_shader_parameter("radial", blur * 0.035)  # ... and streaks bursting out from you (radial blur)

## The water darkens with depth: a pale blue near the surface, almost black below about 150 m. It is the
## cue that tells you how far down you are (a number alone did not: owner 2026-10-23).
func _water_col() -> Color:
	var shallow := Color(0.03, 0.12, 0.19) if not voodoo else Color(0.12, 0.04, 0.2)
	var f := clampf(engine.depth_m() / 150.0, 0.0, 1.0)
	#return shallow.lerp(BG, 1.0 - pow(1.0 - f, 2.0))
	# 2026-12-29 graphics pass: the top ~25 m are bright, sunlit water (the sea shader draws the same curve)
	var col := shallow.lerp(BG, 1.0 - pow(1.0 - f, 2.0))
	if not engine.has_bars():
		return col
	return col.lerp(_sunlit(), exp(-engine.depth_m() / 22.0) * 0.85)

## The colour of the water right under the surface.
func _sunlit() -> Color:
	return Color(0.05, 0.27, 0.37) if not voodoo else Color(0.2, 0.08, 0.36)

static func _by_mass(x, y) -> bool:
	return x.mass < y.mass

## Grid cell size and parallax of the water's layers (the same numbers as CS / PAR in WATER_SHADER).
const WATER_LAYERS := [[900.0, 0.25], [240.0, 0.45], [190.0, 0.75], [160.0, 1.0]]

## The water behind the field: its colour, and how many blobs / specks each layer needs to fill the screen.
func _update_water(s: Vector2) -> void:
	water.color = BG if engine == null else _water_col()
	if _sea_mat:
		var lit_deep: bool = engine != null and engine.has_bars()     # before the eye the blob lives in the dark
		_sea_mat.set_shader_parameter("rect_size", s)
		_sea_mat.set_shader_parameter("cam", engine.player.pos if engine != null else Vector2(0, 1e6))
		_sea_mat.set_shader_parameter("zoom", maxf(zoom, 0.05))
		_sea_mat.set_shader_parameter("upm", float(EvEngine.TUNING.units_per_m))
		_sea_mat.set_shader_parameter("clock", pulse)
		_sea_mat.set_shader_parameter("shallow", (Color(0.03, 0.12, 0.19) if not voodoo else Color(0.12, 0.04, 0.2)) if lit_deep else Color(0.02, 0.05, 0.08))
		_sea_mat.set_shader_parameter("deep", BG)
		_sea_mat.set_shader_parameter("sunlit", _sunlit() if lit_deep else Color(0.02, 0.05, 0.08))
		_sea_mat.set_shader_parameter("light", Color("5fb4d8") if not voodoo else Color("b57dff"))
	var mat := _water_specks.material as ShaderMaterial
	if engine == null or mat == null:
		_water_mm.visible_instance_count = 0
		return
	var z := maxf(zoom, 0.05)
	var starts := [0, 0, 0, 0]
	var cols := [1, 1, 1, 1]
	var total := 0
	for i in WATER_LAYERS.size():
		var cs: float = WATER_LAYERS[i][0]
		starts[i] = total
		cols[i] = int(ceilf(s.x / (cs * z))) + 3
		total += cols[i] * (int(ceilf(s.y / (cs * z))) + 3)
	if total > _water_mm.instance_count:
		_grow_water(total + 500)
	_water_mm.visible_instance_count = total
	mat.set_shader_parameter("cam", engine.player.pos)
	mat.set_shader_parameter("zoom", z)
	mat.set_shader_parameter("rect_size", s)
	mat.set_shader_parameter("clock", pulse)
	mat.set_shader_parameter("tint", Color("0b2f4a") if not voodoo else Color("2a0b46"))
	mat.set_shader_parameter("lay_start", Vector4i(starts[0], starts[1], starts[2], starts[3]))
	mat.set_shader_parameter("lay_cols", Vector4i(cols[0], cols[1], cols[2], cols[3]))

## Room for n quads (the shader moves them; each only needs an identity transform).
func _grow_water(n: int) -> void:
	_water_mm.instance_count = n
	for i in n:
		_water_mm.set_instance_transform_2d(i, Transform2D.IDENTITY)

## The surface of the water: the only edge of the pond (sides and depth never end).
func _draw_surface(s: Vector2) -> void:
	var sy := _w2s(Vector2.ZERO).y
	if sy < -30.0:
		return
	var lit := Color("5fb4d8") if not voodoo else Color("b57dff")
	var dark := Color("0b1522") if not voodoo else Color("14081f")
	# the air above
	field.draw_polygon(PackedVector2Array([Vector2(0, -10), Vector2(s.x, -10), Vector2(s.x, sy), Vector2(0, sy)]), PackedColorArray([dark, dark, lit, lit]))
	# light rays under the surface
	for i in 9:
		var x := fposmod(float(i) * s.x / 8.0 + engine.player.pos.x * 0.05 * zoom + sin(pulse * 0.3 + float(i)) * 30.0, s.x + 200.0) - 100.0
		var wdt := (50.0 + 30.0 * float(i % 3)) * zoom
		field.draw_polygon(PackedVector2Array([Vector2(x - wdt * 0.2, sy), Vector2(x + wdt * 0.2, sy), Vector2(x + wdt * 1.6, sy + 520.0 * zoom), Vector2(x - wdt * 1.2, sy + 520.0 * zoom)]),
			PackedColorArray([Color(lit, 0.10), Color(lit, 0.10), Color(lit, 0.0), Color(lit, 0.0)]))
	# the wavy line
	var pts := PackedVector2Array()
	var step := 20.0
	var xs := -step
	while xs <= s.x + step:
		pts.append(Vector2(xs, sy + sin(xs * 0.03 + pulse * 1.6 + engine.player.pos.x * 0.02 * zoom) * 3.5 * zoom + sin(xs * 0.011 - pulse * 0.9) * 2.0))
		xs += step
	# 2026-12-29 graphics pass: the sun through the surface (a wide soft glow with a bright heart) ...
	var sun := Vector2(s.x * 0.62 - fposmod(engine.player.pos.x * 0.01 * zoom, s.x * 0.2), sy)
	var warm := Color(1.0, 0.96, 0.8) if not voodoo else Color(0.95, 0.8, 1.0)
	Art.soft(field, sun, Vector2(s.x * 0.5, 300.0 * maxf(zoom, 0.4)), Color(lit.lightened(0.35), 0.26))
	Art.soft(field, sun, Vector2(s.x * 0.16, 90.0 * maxf(zoom, 0.4)), Color(warm, 0.4))
	Art.strip(field, pts, Color(lit, 0.25), 12.0, true)
	Art.strip(field, pts, Color(0.85, 0.97, 1.0, 0.95), 3.0, true)
	# ... and glints running along the waves
	for i in pts.size():
		var tw := sin(pulse * 2.3 + float(i) * 1.9 + engine.player.pos.x * 0.004)
		if tw > 0.55:
			Art.soft(field, pts[i], Vector2(14.0, 5.0) * (0.6 + tw), Color(1, 1, 1, (tw - 0.55) * 1.8))

## The deep's finds (engine.deep_sites): pearls, an anglerfish's lure (a pearl with a rod going down into the
## dark, and a red wink now and then: the tell), warm plumes and whale falls.
func _draw_deep(s: Vector2) -> void:
	for st in engine.deep_sites:
		var p := _w2s(st.pos)
		var r: float = maxf(float(st.r) * zoom, 6.0)
		var far: float = r * 60.0
		if p.x < -far or p.y < -far or p.x > s.x + far or p.y > s.y + far:
			continue
		match str(st.kind):
			"pearl", "lure":
				if st.used:
					continue
				var lure: bool = st.kind == "lure"
				var gcol := Color(1.0, 0.85, 0.4) if st.gold else Color(0.6, 0.95, 1.0)
				if lure and fposmod(pulse + st.pos.x * 0.01, 4.0) < 0.22:
					gcol = Color(1.0, 0.35, 0.3)
				var br := 0.8 + 0.2 * sin(pulse * 2.3 + st.pos.x)
				if lure:
					var rod := PackedVector2Array()
					for i in 9:
						var f := float(i) / 8.0
						rod.append(p + Vector2(sin(f * 2.4 + pulse * 0.6) * r * 0.9 * f, r * 0.8 + f * r * 7.0))
					Art.strip(field, rod, Color(0.35, 0.3, 0.45, 0.4), maxf(r * 0.16, 1.5))
				Art.soft(field, p, Vector2.ONE * r * 14.0, Color(gcol, 0.28 * br))
				Art.soft(field, p, Vector2.ONE * r * 5.0, Color(gcol, 0.45 * br))
				Art.disc(field, p, r, Color(1.0, 0.9, 0.62) if st.gold else Color(0.9, 0.97, 1.0))
				Art.disc(field, p + Vector2(0.18, 0.2) * r, r * 0.72, Color(gcol.darkened(0.25), 0.35))
				Art.disc(field, p - Vector2(0.32, 0.34) * r, r * 0.3, Color(1, 1, 1, 0.95))
			"plume":
				var reach: float = float(st.r) * 24.0 * zoom
				var warm := Color(0.75, 0.4, 1.0) if voodoo else Color(1.0, 0.55, 0.25)
				Art.soft(field, p, Vector2(reach * 2.2, reach * 3.4), Color(warm, 0.13))
				Art.soft(field, p, Vector2(reach * 1.0, reach * 2.6), Color(warm.lightened(0.35), 0.1))
				for i in 16:
					var ph := fposmod(pulse * 0.11 + float(i) * 0.37, 1.0)
					var bp := p + Vector2(sin(float(i) * 12.9) * reach * 0.5 + sin(pulse * 1.3 + float(i)) * reach * 0.05, reach * 1.5 - ph * reach * 3.0)
					Art.disc(field, bp, maxf(reach * (0.012 + 0.01 * fposmod(float(i) * 0.61, 1.0)), 1.5), Color(1.0, 0.9, 0.75, 0.65 * sin(ph * PI)))
			"fall":
				var u := r * 2.6
				var ang := sin(st.pos.x * 0.37) * 0.35
				var bone := Color(0.86, 0.87, 0.78, 0.85)
				Art.soft(field, p, Vector2(u * 16.0, u * 9.0), Color(0.6, 0.85, 0.75, 0.1))
				var segs := PackedVector2Array()
				var prev := Vector2.ZERO
				for i in 13:
					var f := float(i) / 12.0
					var q := p + Vector2(lerpf(-6.0, 5.0, f) * u, sin(f * PI) * -0.5 * u).rotated(ang)
					if i > 0:
						segs.append(prev)
						segs.append(q)
					prev = q
					if i >= 3 and i <= 10:      # ribs: longest in the middle of the chest
						var rl := u * (1.1 + 1.6 * sin(float(i - 3) / 7.0 * PI))
						for side: float in [-1.0, 1.0]:
							var a := q
							for k in 3:
								var b := a + Vector2(-0.12 * float(k) * u, side * rl / 3.0 * (1.0 - 0.15 * float(k))).rotated(ang)
								segs.append(a)
								segs.append(b)
								a = b
				field.draw_multiline(segs, bone, maxf(u * 0.16, 1.5))
				var skull := PackedVector2Array()
				for v: Vector2 in [Vector2(4.6, -0.7), Vector2(6.4, -1.0), Vector2(9.2, -0.25), Vector2(9.2, 0.2), Vector2(6.2, 0.75), Vector2(4.6, 0.45)]:
					skull.append(p + (v * u).rotated(ang))
				field.draw_colored_polygon(skull, bone)
				Art.disc(field, p + (Vector2(5.6, -0.25) * u).rotated(ang), u * 0.28, Color(0.05, 0.08, 0.1, 0.8))

## Above the vision overlay: what the other senses pick up, the red damage edge and the banners.
func _draw_senses() -> void:
	var s := fx.size
	var c := s / 2.0
	var pm: float = engine.player.mass
	# Rare creatures send ripples through the water: faint rings show a little past the edge of your sight.
	for n in engine.npcs:
		if n.role != "rare":
			continue
		var spr: Vector2 = _w2s(n.pos)
		var dr := spr.distance_to(c)
		if dr > vis_r * 0.9 and dr < vis_r * 1.8:
			Art.draw_ripples(fx, spr, maxf(EvEngine.radius_of(n.mass) * zoom, 8.0), pulse, 0.5)
	# So do the deep's finds: something to swim to in the dark.
	for st in engine.deep_sites:
		if st.used and st.kind != "plume":
			continue
		var spd: Vector2 = _w2s(st.pos)
		var drd := spd.distance_to(c)
		if drd > vis_r * 0.9 and drd < vis_r * 2.2:
			Art.draw_ripples(fx, spd, maxf(float(st.r) * zoom * 2.5, 9.0), pulse, 0.45)
	if engine.has("chemical"):
		var lim := vis_r * 1.9
		for f in engine.food:
			var sp: Vector2 = _w2s(f)
			var dd := sp.distance_to(c)
			if dd > vis_r and dd < lim and sp.x > 0.0 and sp.y > 0.0 and sp.x < s.x and sp.y < s.y:
				Art.disc(fx, sp, 3.0, Color("ffd23f", 0.55))
		for n in engine.npcs:
			if n.role == "hunter":
				continue
			var sp2: Vector2 = _w2s(n.pos)
			var d2 := sp2.distance_to(c)
			if d2 > vis_r and d2 < lim and sp2.x > 0.0 and sp2.y > 0.0 and sp2.x < s.x and sp2.y < s.y:
				Art.disc(fx, sp2, 6.0, Color("7dff3a", 0.6) if EvEngine.can_eat(pm, n.mass, engine.eat_ratio()) else Color(1, 1, 1, 0.4))
	if engine.sonar_t > 0.0:
		var rad: float = engine.ability_radius("sonar") * zoom
		var wave := fposmod(pulse * 0.8, 1.0)
		Art.arc(fx, c, rad * wave, 0.0, TAU, 64, Color("7be0ff", 0.5 * (1.0 - wave)), 4.0, true)
		for n in engine.npcs:
			var sp4: Vector2 = _w2s(n.pos)
			if sp4.distance_to(c) > rad or sp4.x < 0.0 or sp4.y < 0.0 or sp4.x > s.x or sp4.y > s.y:
				continue
			var rr: float = maxf(EvEngine.radius_of(n.mass) * zoom, 6.0)
			var col4 := Color("ff4f9a") if n.role == "hunter" and EvEngine.can_eat(n.mass, pm) else (Color("7dff3a") if EvEngine.can_eat(pm, n.mass, engine.eat_ratio()) else Color(1, 1, 1, 0.8))
			Art.arc(fx, sp4, rr * 1.2, 0.0, TAU, 20, Color(col4, 0.9), 2.5, true)
	if engine.has("listening"):
		var reach := vis_r * (3.5 if engine.has("radar") else 1.8)
		for n in engine.npcs:
			if n.role != "hunter" or not EvEngine.can_eat(n.mass, pm):
				continue
			var d: Vector2 = (n.pos - engine.player.pos) * zoom
			var dist := d.length()
			if dist < vis_r * 0.95 or dist > reach:
				continue
			var dir := d / dist
			var at := c + dir * minf(minf(s.x, s.y) * 0.44, vis_r * 0.92)
			var k := 1.0
			if engine.has("radar"):
				k = clampf(n.mass / maxf(pm, 1.0) / 1.5, 0.8, 2.4)
			var al := clampf(1.3 - dist / reach, 0.35, 1.0)
			var perp := dir.orthogonal()
			var tri := PackedVector2Array([at + dir * 18.0 * k, at - dir * 10.0 * k + perp * 12.0 * k, at - dir * 10.0 * k - perp * 12.0 * k])
			fx.draw_colored_polygon(tri, Color("ff4f9a", 0.4 * al))
			tri.append(tri[0])
			Art.strip(fx, tri, Color("ff4f9a", al), 2.5, true)

## Above the vision overlay: the red damage edge and the banners.
func _draw_fx() -> void:
	var s := fx.size
	if engine != null and started:
		_draw_senses()
		if not engine.boss.is_empty():
			BossArt.draw_over(fx, _w2s(engine.boss.pos), engine.boss.r * zoom, engine.boss, pulse, _w2s, zoom, s / 2.0)
	if engine != null and started and engine.has_bars():
		var chill := clampf((engine.min_temp() + 3.0 - engine.temp()) / 6.0, 0.0, 1.0)   # icy tint as the water nears your cold limit
		if chill > 0.0:
			fx.draw_rect(Rect2(Vector2.ZERO, s), Color(0.55, 0.85, 1.0, 0.16 * chill))
	if engine != null and started and engine.frenzy_t > 0.0:
		# feeding frenzy: warm light at the top and bottom edges while it lasts
		var fa: float = 0.2 * clampf(engine.frenzy_t, 0.0, 1.0) * (0.8 + 0.2 * sin(pulse * 9.0))
		var fc := Color(1.0, 0.62, 0.15, fa)
		var fz := Color(fc, 0.0)
		var fh := s.y * 0.2
		fx.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, fh), Vector2(0, fh)]), PackedColorArray([fc, fc, fz, fz]))
		fx.draw_polygon(PackedVector2Array([Vector2(0, s.y), Vector2(s.x, s.y), Vector2(s.x, s.y - fh), Vector2(0, s.y - fh)]), PackedColorArray([fc, fc, fz, fz]))
	if engine != null and started and _streak_fade > 0.0 and _streak_n >= 2:
		# the streak: "×4" over your creature, bigger and warmer as it climbs; a thin ring shows the time left
		var pr: float = EvEngine.radius_of(engine.player.mass) * zoom
		var at := s / 2.0 + Vector2(0.0, -pr - 46.0)
		var heat := clampf(float(_streak_n - 2) / 8.0, 0.0, 1.0)
		var sc := Color("fff2b0").lerp(Color("ff7a2a"), heat)
		sc.a = _streak_fade
		var fsz := int((30.0 + 14.0 * heat) * (1.0 + 0.35 * streak_pop))
		HomeKit.glow_text(fx, at, "×%d" % _streak_n, fsz, sc)
		if engine.streak >= 2:
			var left := clampf(engine.streak_t / float(EvEngine.TUNING.streak_window), 0.0, 1.0)
			fx.draw_rect(Rect2(at.x - 26.0, at.y + float(fsz) * 0.62, 52.0 * left, 4.0), Color(sc, 0.85))
	if hurt > 0.0:
		var h := Color("ff4f9a")
		h.a = 0.28 * minf(hurt, 1.0)
		var z := Color(h, 0.0)
		var w := minf(s.x, s.y) * 0.28
		fx.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, s.y), Vector2(0, s.y)]), PackedColorArray([h, z, z, h]))
		fx.draw_polygon(PackedVector2Array([Vector2(s.x, 0), Vector2(s.x - w, 0), Vector2(s.x - w, s.y), Vector2(s.x, s.y)]), PackedColorArray([h, z, z, h]))
	if banners.size() > 0:
		var b: Dictionary = banners[0]
		var al := clampf(b.t, 0.0, 1.0)
		# Between the left HUD and the mission list when there is room (landscape), else under the HUD;
		# long banners shrink to fit.
		var side: float = (bars_panel.size.x + 40.0) if bars_panel.visible else 0.0
		var avail := s.x - 2.0 * side
		var by := s.y * 0.2
		if avail < 360.0:
			avail = s.x * 0.92
			by = maxf(by, bars_panel.get_global_rect().end.y - fx.get_global_rect().position.y + 30.0) if bars_panel.visible else by
		var bw := ThemeDB.fallback_font.get_string_size(str(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var fs := clampi(int(34.0 * minf(1.0, avail / maxf(bw, 1.0))), 16, 34)
		# 2026-11-25 look pass: the banner pops in (a quick overshoot) over a soft dark band that fades at its ends
		var age: float = 2.6 - float(b.t)
		var pop := 1.0 + 0.22 * exp(-age * 9.0) * cos(age * 14.0)
		var fs2 := clampi(int(float(fs) * pop), 12, 44)
		var tw := minf(bw * float(fs2) / 34.0 + 140.0, s.x)
		var bh := float(fs2) * 1.7
		var dk := Color(0.0, 0.03, 0.07, 0.5 * al * minf(age * 6.0, 1.0))
		var cl := Color(dk, 0.0)
		var x0 := s.x / 2.0 - tw / 2.0
		var x1 := s.x / 2.0 + tw / 2.0
		var y0 := by - bh / 2.0
		var y1 := by + bh / 2.0
		fx.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(s.x / 2.0, y0), Vector2(s.x / 2.0, y1), Vector2(x0, y1)]), PackedColorArray([cl, dk, dk, cl]))
		fx.draw_polygon(PackedVector2Array([Vector2(s.x / 2.0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(s.x / 2.0, y1)]), PackedColorArray([dk, cl, cl, dk]))
		var ac := Color(color.lerp(Color.WHITE, 0.3), 0.55 * al)
		fx.draw_line(Vector2(s.x / 2.0 - tw * 0.3, y1), Vector2(s.x / 2.0 + tw * 0.3, y1), ac, 2.0, true)
		HomeKit.glow_text(fx, Vector2(s.x / 2.0, by), str(b.text), fs2, Color(color.lerp(Color.WHITE, 0.4), al))

## Two long tentacles from your body: out to what they grabbed or slapped (or straight ahead), then back in.
func _draw_tentacles(ci: CanvasItem, c: Vector2) -> void:
	var tt: Dictionary = engine.tentacle
	var k: float = float(tt.t) / 0.7
	var out := sin(clampf(k, 0.0, 1.0) * PI)                 # 0 -> 1 -> 0: lash out, pull back
	var dir: Vector2 = tt.dir
	var pr: float = EvEngine.radius_of(engine.player.mass) * zoom
	var tips: Array = []
	for p in tt.tips:
		tips.append(_w2s(p))
	if tips.is_empty():
		tips = [c + dir.rotated(0.25) * float(tt.len) * zoom, c + dir.rotated(-0.25) * float(tt.len) * zoom]
	elif tips.size() == 1:
		tips.append(c + dir.rotated(-0.3) * float(tt.len) * zoom * 0.9)
	var col2_ := color2.lerp(color, 0.3)
	for i in mini(tips.size(), 4):
		var base := c + dir.rotated(0.5 if i % 2 == 0 else -0.5) * pr * 0.7
		var tip: Vector2 = base.lerp(tips[i], out)
		var line := PackedVector2Array()
		var side := 1.0 if i % 2 == 0 else -1.0
		for j in 14:
			var f := float(j) / 13.0
			var p := base.lerp(tip, f)
			var nrm := (tip - base).orthogonal().normalized()
			line.append(p + nrm * sin(f * PI) * side * pr * 0.5 * (1.0 - out * 0.6) + nrm * sin(f * 9.0 - pulse * 12.0) * pr * 0.06)
		Art.strip(ci, line, col2_, maxf(pr * 0.16, 3.0), true)
		Art.strip(ci, line, col2_.lerp(Color.WHITE, 0.35), maxf(pr * 0.06, 1.5), true)
		Art.disc(ci, tip, maxf(pr * 0.14, 3.0), col2_.lerp(Color.WHITE, 0.2))     # the club at the end

func _draw_home_logo(c: Control) -> void:
	var o := c.size / 2.0
	var k := minf(c.size.y / 3.0, 44.0)
	Art.draw_halo(c, o + Vector2(-2.7, 0.5) * k, 0.6 * k, "prey", pulse)
	Art.draw_creature(c, o + Vector2(-2.7, 0.5) * k, 0.6 * k, Data.species_of("bacillus"), 0.4, pulse, 3.0, false)
	Art.draw_halo(c, o + Vector2(2.5, -0.3) * k, 1.35 * k, "hunter", pulse)
	Art.draw_creature(c, o + Vector2(2.5, -0.3) * k, 1.35 * k, Data.species_of("corona"), PI, pulse, 5.0, false)
	Art.draw_player(c, o + Vector2(-0.3, 0.0) * k, 1.05 * k, color, 0.0, pulse, {"finish": str(prefs.finish), "move_rank": 2, "sight_rank": 3, "owned": {}, "speed": 0.3, "voodoo": false, "col2": color2, "col3": color3})

# ---------- testing panel (owner 2026-11-01) ----------
# Hidden: F9 on a PC, or 5 quick taps on the size line under the bars. Anything used here marks the run (DEV next to
# the size): it records no stats, badges or scores.

func _build_dev_panel() -> void:
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.02, 0.05, 0.92)
	ps.border_color = Color("ff4f9a")
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(8)
	ps.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", ps)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	var items := [
		["+25% XP", func(): engine.dev_xp(0.25)],
		["Size +1", func(): engine.dev_xp(1.0)],
		["+10 DNA", func(): engine.dev_dna(10)],
		["+100 DNA", func(): engine.dev_dna(100)],
		["Heal", func(): engine.dev_heal()],
		["God: off", _dev_god],
		["Boss now", func(): engine.dev_boss()],
		["Boss -25%", func(): engine.dev_hurt_boss()],
		# owner 2026-12-19: "speed thru the game and test it all"
		["To size 10", _dev_size_10],
		["Speed x1", _dev_speed],
		["Tank: add me", _dev_tank],
		["Rare look", _maybe_finish.bind(true)],
		["Close", _toggle_dev],
	]
	for it in items:
		var btn := Button.new()
		btn.text = it[0]
		btn.custom_minimum_size = Vector2(130, 48)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 18)
		btn.flat = true      # STANDARDS §19f: words in one panel, not nine boxes
		btn.pressed.connect(_dev_do.bind(it[1]))
		grid.add_child(btn)
		if it[0] == "God: off":
			_god_btn = btn
		if it[0] == "Speed x1":
			_speed_btn = btn
	dev_panel = _corner(panel, Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_CENTER)
	dev_panel.visible = false
	add_child(dev_panel)

func _dev_do(what: Callable) -> void:
	if not started:
		return
	what.call()
	_sfx("tap")
	_update_hud()

## Straight to size 10 (each size on the way still fires, so the last one offers The Tank).
func _dev_size_10() -> void:
	for i in Data.LEVELS.size():
		if engine.level() >= Data.LEVELS.size():
			break
		engine.dev_xp(1.0)

## The whole pond at x1 / x3 / x6 (back to x1 when you leave the game).
func _dev_speed() -> void:
	engine.cheated = true
	Engine.time_scale = 3.0 if Engine.time_scale < 2.0 else (6.0 if Engine.time_scale < 5.0 else 1.0)
	_speed_btn.text = "Speed x%d" % int(Engine.time_scale)

## Puts the creature as it is now in the tank, whatever its size (to look at the tank without playing to size 10).
func _dev_tank() -> void:
	engine.cheated = true
	_tank_yes()

func _dev_god() -> void:
	engine.cheated = true
	engine.god = not engine.god
	_god_btn.text = "God: on" if engine.god else "God: off"

func _toggle_dev() -> void:
	dev_panel.visible = not dev_panel.visible
	if _god_btn:
		_god_btn.text = "God: on" if engine.god else "God: off"

func _on_stage_tap(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var now := Time.get_ticks_msec()
	_dev_taps.append(now)
	while _dev_taps.size() > 0 and now - int(_dev_taps[0]) > 2500:
		_dev_taps.pop_front()
	if _dev_taps.size() >= 5:
		_dev_taps.clear()
		_toggle_dev()

# ---------- pause / skin ----------

func _on_pause() -> void:
	_flush_stats()
	controls.release()
	home.pause()

func _go_home() -> void:
	_flush_stats()
	home.go_home()

## Called by the Landing kit's skin switch: re-skin in place.
func _set_skin(skin: String) -> void:
	voodoo = skin == "voodoo"
	if field:
		field.queue_redraw()
	if _preview:
		_preview.queue_redraw()

func _current_skin() -> String:
	return "voodoo" if voodoo else "classic"

## Evolution's own synthesized sounds, through the app's Sfx (older apps without it stay silent).
var _snd_ms := {}
func _snd(sound: String, pitch: float = 1.0, db: float = 0.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_snd_ms.get(sound, -1000)) < 40:
		return
	_snd_ms[sound] = now
	var sfx = get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("play_stream"):
		sfx.play_stream(Sound.stream(sound), db, pitch, "game")

## Music from the shared Music autoload (owner rule: every game; older apps without it stay silent).
## Calm while you are small, lively from size 6 (Predator) on. Asking for what already plays does nothing.
const MUSIC_LIVELY_AT := 6
func _play_music() -> void:
	if not engine.boss.is_empty():
		_music_node_call("play", "techno", 2)       # a boss fight: the hardest beat in the library
	elif engine.level() >= MUSIC_LIVELY_AT:
		_music_node_call("play", "lively", 1)
	else:
		_music_node_call("play", "calm", 0)

func _music_node_call(what: String, style: String, index: int) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "prepare":
		m.prepare(style, index)
	else:
		m.play(style, self, index)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

func _on_extra_life() -> void:
	home.try_help(_help_life)

## ❤ help: from the game-over card, back to life (as endless mode revives).
func _help_life() -> bool:
	if started or engine == null or engine.alive or not end_dialog.visible:
		return false
	end_dialog.visible = false
	engine.revive()
	started = true
	hurt = 0.0
	_play_music()
	_sfx("powerup")
	_save_game()
	return true

func _exit_tree() -> void:
	Engine.time_scale = 1.0      # the testing panel's Speed
	IntroFilm.note_exit(get_tree(), "evolution")

# ---------- menus (evolution_carousel.gd) ----------

## The thread motif on the kit's cards (Records, Options, How to Play): your creature, in your colours.
func _thread_art() -> Control:
	return Carousel.Creature.new(self)

## tools/contact_sheet.gd: a typical run for the pause shot (a size-6 creature with a few traits).
func review_play() -> void:
	_start_run("normal")
	home.hide_home()
	_popup_queue.clear()
	popup.visible = false
	engine.dev_skip_tutorial()
	for i in 5:
		engine.dev_xp(1.0)
	engine.dev_dna(40)
	for id in ["burst", "tail", "second_eye", "fins", "jaws", "growth", "growth_4", "growth_5"]:
		engine.buy(id)
	_update_hud()

## For the screen pictures (tools/box_steps.json): Easy, which the hub demo allows, and the end card.
func review_easy() -> void:
	_start_run("easy")
	home.hide_home()

func review_end() -> void:
	end_dialog.get_meta("message_label").text = tr("Game over")
	end_dialog.visible = true

## How your creature looks on the menus: as it is in your saved run, or (no run) a young one with a tail and an eye.
func menu_look() -> Dictionary:
	var look := {"finish": str(prefs.finish), "move_rank": 2, "sight_rank": 3, "owned": {"fins": 1, "spikes": 1}, "speed": 0.25, "voodoo": voodoo, "col2": color2, "col3": color3}
	var d := _saved_run()
	if d.is_empty():
		return look
	var lv := int(d.get("level", 1))
	look["move_rank"] = int(d.get("move_rank", 0))
	look["sight_rank"] = maxi(int(d.get("sight_rank", 1)), 1)
	look["owned"] = EvEngine._ints(d.get("owned", {}))
	look["specials"] = EvEngine._ints(d.get("specials", {}))
	look["plan"] = str(d.get("plan", ""))
	look["lvl"] = lv
	look["cell"] = clampf(3.0 - float(lv), 0.0, 1.0)
	return look
