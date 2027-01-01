extends Control

## The Campaign map: two star maps (the owner's pictures, 2026-10-07) where
## every star is a level -- tap one for its card -- with the familiar picker
## and the Cursed tab (the same levels with no familiar, starred apart).
## Built in code like the rest of the game; the game listens to play_level
## and closed.
##
## Progress lives in user://geometry_wars_campaign.json:
##   {stars: {"<id>": 0..3}, hard: {...}, best: {"<id>": score}, hbest: {...},
##    beaten: {"<id>": true} (boss levels whose boss was beaten, not just
##    outlasted), drone: "attack" or "" (none), fam: {"<kind>": {xp: points
##    earned with it, up: {"armor": 0..5, ...}}}, ship: {xp, up: {"speed": 0..5, ...}},
##    v: 2 (the 72-level campaign; files without it are moved over by _to_72)}
## (Saves from the shop days also hold "points" and "owned"; nothing reads
## them now.)
## A level opens once the one before it has a star (Ultimate: once level 30
## has one); Cursed opens a level once it's cleared in the Campaign.
## Familiars (owner, 2026-10-07): none at first; beating the first boss
## brings the Raven, and the others come with campaign stars
## (Drones.UNLOCK_STARS); each one's own xp buys its upgrades. Beating a boss
## also opens a classic mode (Levels.MODE_UNLOCK).

signal play_level(id: int, hardcore: bool, drone: String)
signal closed

var kit: Control   # the game's Landing kit: dresses this screen's Play like the Landing's

const HomeKit = preload("res://scripts/games/geometry_wars/home_kit.gd")
const Levels = preload("res://scripts/games/geometry_wars/geometry_wars_levels.gd")
const Drones = preload("res://scripts/games/geometry_wars/geometry_wars_drones.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const FamiliarIcon = preload("res://scripts/games/geometry_wars/familiar_icon.gd")
const ShipUp = preload("res://scripts/games/geometry_wars/geometry_wars_ship_up.gd")

## The map picture fades into the black sky at its edges (owner 2026-12-18:
## "black background, extend the stars and nebulas"; was the same picture
## blown up and dimmed behind it, two sets of orbits on screen).
const FADE_SHADER := """shader_type canvas_item;
uniform float edge = 0.1;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float fx = smoothstep(0.0, edge, UV.x) * smoothstep(1.0, 1.0 - edge, UV.x);
	float fy = smoothstep(0.0, edge * 1.4, UV.y) * smoothstep(1.0, 1.0 - edge * 1.4, UV.y);
	COLOR = vec4(c.rgb, c.a * fx * fy);
}"""
## Ring round every star on the map (owner 2026-12-18: grey, not green / blue / red).
const RING := Color(0.72, 0.74, 0.8)

const PATH := "user://geometry_wars_campaign.json"

## The star maps. "nodes" are the levels in order, from "first": [x, y, r] in
## the picture's pixels, r = the star's radius there. Positions were measured
## from the pictures (bright-spot detection), not guessed.
## Order (owner 2026-12-14: "make your way around each orbital ring, along its curve"): the outer
## ring first, clockwise, then each ring further in, ending at the centre: the sun is level 24
## (Titan), the black hole level 40 (Twin Terror). Bosses 6, 30 and 33 sit on big flaring stars;
## 12, 18 and 35 fall on ordinary ones (no ring-by-ring order keeps every boss on a big star).
## Before: bosses all on big stars, the path hopping between rings. The old nodes, kept:
##   sun:  [294, 757, 22], [35, 478, 16], [831, 111, 22], [1121, 145, 30], [1340, 252, 30], [1444, 406, 38],
##         [638, 860, 28], [954, 708, 28], [517, 709, 26], [332, 640, 26], [278, 383, 26], [312, 213, 62],
##         [632, 221, 26], [871, 263, 30], [1303, 370, 22], [1230, 598, 30], [1083, 503, 22], [1204, 801, 66],
##         [1145, 382, 24], [579, 310, 26], [349, 489, 34], [486, 575, 16], [571, 417, 26], [770, 470, 125]
##   hole: [67, 263, 28], [496, 55, 18], [792, 104, 20], [1202, 215, 26], [1491, 351, 18], [1598, 558, 56],
##         [1194, 790, 30], [798, 811, 30], [371, 686, 42], [401, 407, 18], [172, 363, 56], [439, 239, 14],
##         [734, 252, 14], [1134, 356, 14], [1025, 618, 18], [885, 447, 100]
## 2026-12-19 (72 levels): "track" is the old 40-level path's stars (ids track_first..); the path
## runs along the orbits through them (ORBITS uses those old ids). "nodes" are the levels now:
## [x, y, r, drawn, along] -- the bosses keep their big stars, the rest spread evenly along the
## track between them (along = share of the track's length), each moved onto the brightest star
## within ~20 px when the picture has one there (drawn 0), else a small star drawn on the map
## (drawn 1). Computed offline from the pictures, not guessed: spread evenly first, then each
## slid along its stretch of track to where it is farthest from every other star (the rings run
## close together in places), then onto a real star within 14 px if that keeps it clear.
## The Gravity Lord (63) left its old star (track 35), which sat right after the Titan's with no
## room for the eight levels between them: it is on the brightest star halfway from the Titan to
## the black hole, along the track.
const MAPS := [
	{"name": "☀ Solar Path", "image": "res://games/geometry_wars/map_sun.jpg", "size": Vector2(1547, 1017), "first": 1, "track_first": 1,
		"nodes": [[35, 478, 16, 0, 0.0], [125, 328, 10, 1, 0.02203], [276, 223, 13, 0, 0.0442], [483, 150, 10, 1, 0.07211], [758, 111, 10, 1, 0.10661], [1040, 129, 10, 1, 0.14165],
			[1237, 191, 10, 1, 0.16727], [1340, 251, 13, 0, 0.18455], [1444, 406, 38, 0, 0.20561], [1417, 620, 13, 0, 0.23565], [1240, 784, 10, 1, 0.26563], [1001, 861, 13, 0, 0.29609],
			[752, 868, 10, 1, 0.32747], [508, 837, 10, 1, 0.3581], [299, 709, 10, 1, 0.39245], [231, 477, 10, 1, 0.42702], [406, 291, 10, 1, 0.45994], [632, 221, 26, 0, 0.48936],
			[942, 210, 10, 1, 0.52799], [1126, 250, 10, 1, 0.55122], [1299, 529, 10, 1, 0.59934], [1124, 656, 10, 1, 0.62643], [924, 713, 13, 0, 0.65394], [687, 730, 10, 1, 0.68175],
			[473, 688, 10, 1, 0.70899], [376, 443, 10, 1, 0.74713], [579, 310, 26, 0, 0.77746], [856, 263, 13, 0, 0.8107], [1018, 301, 10, 1, 0.83326], [1144, 381, 13, 0, 0.85009],
			[1088, 502, 13, 0, 0.86759], [1001, 547, 10, 1, 0.88214], [574, 608, 10, 1, 0.93608], [467, 551, 10, 1, 0.95182], [528, 443, 10, 1, 0.96826], [770, 470, 125, 0, 1.0]],
		"track": [[35, 478, 16], [312, 213, 62], [831, 111, 22], [1121, 145, 30], [1340, 252, 30], [1444, 406, 38],
			[1204, 801, 66], [638, 860, 28], [294, 757, 22],
			[332, 640, 26], [278, 383, 26], [632, 221, 26], [1303, 370, 22], [1230, 598, 30], [954, 708, 28], [517, 709, 26],
			[349, 489, 34], [579, 310, 26], [871, 263, 30],
			[1145, 382, 24], [1083, 503, 22], [486, 575, 16], [571, 417, 26],
			[770, 470, 125]]},
	{"name": "🕳 Black Hole", "image": "res://games/geometry_wars/map_blackhole.jpg", "size": Vector2(1672, 941), "first": 37, "track_first": 25,
		"nodes": [[175, 95, 40, 0, 0.0], [358, 62, 10, 1, 0.03333], [496, 55, 13, 0, 0.06061], [662, 75, 10, 1, 0.08797], [924, 125, 10, 1, 0.1356], [1129, 184, 10, 1, 0.17374],
			[1327, 261, 10, 1, 0.21191], [1496, 355, 13, 0, 0.2501], [1598, 558, 56, 0, 0.28828], [1480, 701, 10, 1, 0.32214], [1352, 757, 10, 1, 0.3472], [1200, 789, 13, 0, 0.37229],
			[1077, 810, 10, 1, 0.39737], [938, 818, 10, 1, 0.42238], [798, 811, 13, 0, 0.44731], [661, 786, 10, 1, 0.47217], [528, 749, 10, 1, 0.497], [371, 686, 42, 0, 0.52725],
			[247, 592, 10, 1, 0.55516], [173, 482, 10, 1, 0.57906], [163, 357, 10, 1, 0.60275], [66, 262, 13, 0, 0.62748], [239, 235, 10, 1, 0.65792], [366, 233, 10, 1, 0.68072],
			[493, 236, 10, 1, 0.70355], [621, 240, 10, 1, 0.72639], [767, 211, 24, 1, 0.75149], [855, 274, 10, 1, 0.76882], [1074, 334, 10, 1, 0.80945], [1200, 380, 10, 1, 0.83334],
			[1317, 437, 13, 0, 0.85721], [1421, 521, 10, 1, 0.88102], [1322, 621, 13, 0, 0.90991], [1224, 540, 10, 1, 0.93602], [1092, 493, 13, 0, 0.95973], [885, 447, 100, 0, 1.0]],
		"track": [[175, 95, 40], [496, 55, 18], [792, 104, 20], [1202, 215, 26], [1491, 351, 18], [1598, 558, 56],
			[1194, 790, 30], [798, 811, 30], [371, 686, 42], [172, 363, 56], [67, 263, 28],
			[439, 239, 14], [734, 252, 14], [1134, 356, 14], [1305, 628, 20],
			[885, 447, 100]]},
]
## The rings the path follows (ids: the old 40-level ones, i.e. "track" stars): [levels on it, its ellipse [cx, cy, a, b, tilt] in picture pixels]
## (least-squares fits to the stars and points along the drawn ring). A step between two levels on
## one ring runs along it; a step to the next ring curves round the centre in "frame" (the outer
## ring), blending the two stars' distances. Every step starts and ends exactly on its stars.
const ORBITS := [
	{"frame": [773.8, 488.8, 713.0, 379.2, -0.005], "rings": [
		[[1, 2, 3, 4, 5, 6, 7, 8, 9], [773.8, 488.8, 713.0, 379.2, -0.005]],
		[[10, 11, 12, 13, 14, 15, 16], [778.4, 467.7, 549.0, 261.8, -0.056]],
		[[17, 18, 19], [756.1, 469.6, 419.6, 198.8, -0.2]],
		[[20, 21, 22, 23], [804.9, 466.9, 349.7, 131.3, -0.2]]]},
	{"frame": [835.8, 453.5, 743.2, 353.6, 0.147], "rings": [
		[[25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35], [835.8, 453.5, 743.2, 353.6, 0.147]],
		[[36, 37, 38, 39], [858.8, 432.8, 567.3, 154.6, 0.2]]]},
]
## Smallest tap target around a star, in screen units.
const TAP_MIN := 30.0

var data: Dictionary = {}
var hardcore := false
var _drones_row: HBoxContainer
var _stars_label: Label
var _title: Label
var _map: Control
var _map_i := 0
var _map_name: Label
var _map_tex: Array = []
var _prev_btn: Button
var _next_btn: Button
var _pulse := 0.0
var _card: Control
var _card_box: VBoxContainer
var _card_scroll: ScrollContainer
var _card_foot: VBoxContainer
var _tabs: Array = []
var _mode_btn: Button
var _pic: TextureRect
var _sky: Control
var _sky_stars: Array = []   # [pos 0..1, size, phase, colour]
var _sky_clouds: Array = []  # [pos 0..1, radius share, colour]
var _cloud_tex: GradientTexture2D
var _t := 0.0

# ---------- progress ----------

static func load_progress() -> Dictionary:
	var d = SaveUtil.read(PATH)
	if not (d is Dictionary):
		d = {"v": 2}
	for k in ["stars", "hard", "best", "hbest"]:
		if not (d.get(k) is Dictionary):
			d[k] = {}
	if not (d.get("beaten") is Dictionary):
		# Before 2026-10-07 a boss level was only cleared by beating its boss.
		var beaten := {}
		for id in range(1, Levels.count() + 1):
			if Levels.is_boss(id) and (stars_of(d, id, false) > 0 or stars_of(d, id, true) > 0):
				beaten[str(id)] = true
		d["beaten"] = beaten
	if not d.has("drone"):
		d["drone"] = ""
	if not (d.get("fam") is Dictionary):
		d["fam"] = {}
	if not (d.get("ship") is Dictionary):
		d["ship"] = {"xp": 0, "up": {}}
	if int(d.get("v", 1)) < 2:
		_to_72(d)
	return d

## 2026-12-19: the campaign went from 40 levels to 72; old level ids move to their new ones
## (Levels.OLD_TO_NEW), so every star, best score and beaten boss stays.
static func _to_72(d: Dictionary) -> void:
	for k in ["stars", "hard", "best", "hbest", "beaten"]:
		var moved := {}
		var src: Dictionary = d[k]
		for key in src:
			var oid := int(key)
			if Levels.OLD_TO_NEW.has(oid):
				moved[str(Levels.OLD_TO_NEW[oid])] = src[key]
		d[k] = moved
	d["v"] = 2

static func save_progress(d: Dictionary) -> void:
	SaveUtil.write(PATH, d)
	# [NEW 2026-11-24] STANDARDS §18: tell the game's cloud-save node (cloud_save.gd joins "cloud_save").
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		for n in tree.get_nodes_in_group("cloud_save"):
			if str(n.get("game")) == "geometry_wars":
				n.saved()
				n.report_completion(total_stars(d, false), Levels.count() * 3)

static func stars_of(d: Dictionary, id: int, hard: bool) -> int:
	return int((d["hard" if hard else "stars"] as Dictionary).get(str(id), 0))

static func total_stars(d: Dictionary, hard: bool) -> int:
	var n := 0
	for k in (d["hard" if hard else "stars"] as Dictionary):
		n += int(d["hard" if hard else "stars"][k])
	return n

static func is_open(d: Dictionary, id: int, hard: bool) -> bool:
	if hard:
		return stars_of(d, id, false) > 0
	if id == 1:
		return true
	# A level once starred stays open (old saves: the new levels in front of it may not be).
	# Was also: the Underworld's first level opened by the level before it (same rule).
	return stars_of(d, id - 1, false) > 0 or stars_of(d, id, false) > 0

static func boss_beaten(d: Dictionary, id: int) -> bool:
	return bool((d.beaten as Dictionary).get(str(id), false))

## Earned: the first boss beaten, and enough campaign stars.
static func drone_open(d: Dictionary, kind: String) -> bool:
	return boss_beaten(d, Levels.first_boss()) and total_stars(d, false) >= int(Drones.UNLOCK_STARS[kind])

static func open_familiars(d: Dictionary) -> Array:
	return Drones.KINDS.filter(func(k): return drone_open(d, k))

## The next familiar still to come, or "".
static func next_familiar(d: Dictionary) -> String:
	for k in Drones.KINDS:
		if not drone_open(d, k):
			return k
	return ""

## The familiar that flies with you ("" = none yet).
static func chosen_drone(d: Dictionary) -> String:
	var k := str(d.get("drone", ""))
	if k != "" and drone_open(d, k):
		return k
	var open := open_familiars(d)
	return str(open[0]) if not open.is_empty() else ""

static func mode_open(d: Dictionary, mode: String) -> bool:
	if not Levels.MODE_UNLOCK.has(mode):
		return true
	return boss_beaten(d, int(Levels.MODE_UNLOCK[mode]))

## A familiar's own record: {xp, up}.
static func fam_of(d: Dictionary, kind: String) -> Dictionary:
	var fam: Dictionary = d.fam
	if not (fam.get(kind) is Dictionary):
		fam[kind] = {"xp": 0, "up": {}}
	var f: Dictionary = fam[kind]
	if not (f.get("up") is Dictionary):
		f["up"] = {}
	return f

## Points for the next level of a stat, or -1 when it is maxed.
static func upgrade_cost(d: Dictionary, kind: String, stat: String) -> int:
	var lv := int(fam_of(d, kind).up.get(stat, 0))
	return -1 if lv >= Drones.MAX_LEVEL else int(Drones.UPGRADE_COST[lv])

static func upgrade(d: Dictionary, kind: String, stat: String) -> bool:
	var cost := upgrade_cost(d, kind, stat)
	var f := fam_of(d, kind)
	if cost < 0 or int(f.xp) < cost:
		return false
	f.xp = int(f.xp) - cost
	f.up[stat] = int(f.up.get(stat, 0)) + 1
	save_progress(d)
	return true

## A campaign level's score, won or lost, goes to the familiar that flew it, and to the
## ship once its upgrades are open.
static func add_points(d: Dictionary, score: int, drone: String) -> void:
	if drone == "" and not ship_open(d):
		return
	if drone != "":
		var f := fam_of(d, drone)
		f.xp = int(f.xp) + maxi(score, 0)
	if ship_open(d):
		ship_of(d).xp = int(ship_of(d).xp) + maxi(score, 0)
	save_progress(d)

## Ship upgrades open once every familiar has come (owner 2026-12-19).
static func ship_open(d: Dictionary) -> bool:
	return next_familiar(d) == ""

static func ship_of(d: Dictionary) -> Dictionary:
	if not (d.get("ship") is Dictionary):
		d["ship"] = {"xp": 0, "up": {}}
	var sh: Dictionary = d.ship
	if not (sh.get("up") is Dictionary):
		sh["up"] = {}
	return sh

## The upgrades a run uses: none until they open.
static func ship_up(d: Dictionary) -> Dictionary:
	return (ship_of(d).up as Dictionary).duplicate() if ship_open(d) else {}

static func ship_cost(d: Dictionary, stat: String) -> int:
	var lv := int(ship_of(d).up.get(stat, 0))
	return -1 if lv >= ShipUp.MAX_LEVEL else int(ShipUp.COST[lv])

static func ship_upgrade(d: Dictionary, stat: String) -> bool:
	var cost := ship_cost(d, stat)
	var sh := ship_of(d)
	if cost < 0 or int(sh.xp) < cost:
		return false
	sh.xp = int(sh.xp) - cost
	sh.up[stat] = int(sh.up.get(stat, 0)) + 1
	save_progress(d)
	return true

static func drones_open(d: Dictionary) -> int:
	return open_familiars(d).size()

## Picks the first familiar for you when one arrives and none was chosen.
static func _settle_drone(d: Dictionary) -> void:
	if str(d.get("drone", "")) == "" or not drone_open(d, str(d.drone)):
		d.drone = chosen_drone(d)

## Records a cleared level; returns the familiars its stars brought.
static func record(d: Dictionary, id: int, hard: bool, stars: int, score: int) -> Array:
	var before := open_familiars(d)
	var key := str(id)
	var sk := "hard" if hard else "stars"
	var bk := "hbest" if hard else "best"
	d[sk][key] = maxi(int(d[sk].get(key, 0)), stars)
	d[bk][key] = maxi(int(d[bk].get(key, 0)), score)
	_settle_drone(d)
	save_progress(d)
	return open_familiars(d).filter(func(k): return not k in before)

## A boss level's bosses are all beaten: returns what that opened,
## {modes: [...], familiars: [...]} (empty lists if it was beaten before).
static func beat_boss_level(d: Dictionary, id: int) -> Dictionary:
	var out := {"modes": [], "familiars": []}
	if boss_beaten(d, id):
		return out
	var before := open_familiars(d)
	d.beaten[str(id)] = true
	out.modes = Levels.modes_opened_by(id)
	out.familiars = open_familiars(d).filter(func(k): return not k in before)
	_settle_drone(d)
	save_progress(d)
	return out

# ---------- screen ----------

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Black sky with stars and soft nebulas, the map picture fading into it
	# (was HomeKit.BG + the neon grid; the grid lines fought the picture).
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_sky()
	_sky = Control.new()
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)
	# STANDARDS N2: every screen but the Landing has Home (was "◀ Home"; 2026-12-14;
	# the 🏠 dropped here, owner 2026-12-18).
	var back := _arrow_button(tr("Home"))  # bare text, no box (owner 2026-12-18)
	back.add_theme_font_size_override("font_size", 26)
	back.custom_minimum_size = Vector2(110, 52)
	back.pressed.connect(_on_back)
	top.add_child(back)
	_title = HomeKit.label("", 32, HomeKit.GOLD)
	_title.add_theme_color_override("font_outline_color", Color(HomeKit.GOLD, 0.45))
	_title.add_theme_constant_override("outline_size", 8)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_stars_label = HomeKit.label("", 26, HomeKit.GOLD)
	top.add_child(_stars_label)
	# One Normal / 💀 Cursed switch (owner 2026-12-18; was two tabs "🗺 Campaign" "💀 Cursed").
	_mode_btn = Button.new()
	_mode_btn.flat = true
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		_mode_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_mode_btn.custom_minimum_size = Vector2(300, 52)
	_mode_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mode_btn.draw.connect(_draw_mode_switch)
	_mode_btn.pressed.connect(func(): _set_hardcore(not hardcore))
	top.add_child(_mode_btn)

	_drones_row = HBoxContainer.new()
	_drones_row.add_theme_constant_override("separation", 18)
	_drones_row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_drones_row)

	for m in MAPS:
		_map_tex.append(load(m.image) if ResourceLoader.exists(m.image) else null)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(holder)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FADE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_pic.material = mat
	holder.add_child(_pic)
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map = Control.new()
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	holder.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_name = HomeKit.label("", 24, HomeKit.WHITE, false, true)
	_map_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_map_name.add_theme_constant_override("outline_size", 8)
	_map_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(_map_name)
	# bottom-left corner, clear of the stars and the ◀ arrow (2026-12-19: centred on top it
	# covered a level's number; was PRESET_CENTER_TOP, growing both ways, y 6)
	_map_name.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_map_name.offset_left = 16
	_map_name.offset_top = -44
	_map_name.offset_bottom = -10
	# Bare arrows that drift sideways (owner 2026-12-18: no blue box, animate the arrow).
	_prev_btn = _arrow_button("◀")
	_next_btn = _arrow_button("▶")
	for b in [_prev_btn, _next_btn]:
		_map.add_child(b)
	_prev_btn.pressed.connect(_switch_map.bind(-1))
	_next_btn.pressed.connect(_switch_map.bind(1))

	_build_card()
	refresh()

func _process(delta: float) -> void:
	if visible and _map:
		_pulse = fmod(_pulse + delta, 1.2)
		_t += delta
		_map.queue_redraw()
		_sky.queue_redraw()
		# The arrows drift outward and back, nudging you to the other map.
		var nudge := (0.5 + 0.5 * sin(_t * 3.2)) * 10.0
		var h := _prev_btn.size.y
		_prev_btn.position = Vector2(4.0 - nudge, (_map.size.y - h) / 2.0)
		_next_btn.position = Vector2(_map.size.x - _next_btn.size.x - 4.0 + nudge, (_map.size.y - h) / 2.0)

## A tappable word with no box: coloured, glowing, dim when it can't be used (STANDARDS §19f).
func _bare_button(text: String, col: Color, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", fs)
	for c in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, col)
	b.add_theme_color_override("font_hover_color", col.lightened(0.4))
	b.add_theme_color_override("font_hover_pressed_color", col.lightened(0.4))
	b.add_theme_color_override("font_disabled_color", Color(col, 0.35))
	b.add_theme_color_override("font_outline_color", Color(col, 0.4))
	b.add_theme_constant_override("outline_size", 8)
	b.custom_minimum_size = Vector2(0, 60)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

func _arrow_button(glyph: String) -> Button:
	var b := Button.new()
	b.text = glyph
	b.flat = true
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 56)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_outline_color", Color(1.0, 0.75, 0.35, 0.55))
	b.add_theme_constant_override("outline_size", 10)
	b.custom_minimum_size = Vector2(72, 96)
	b.size = b.custom_minimum_size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

## Stars and nebulas for the sky, fixed for the screen's life (no jumping about).
func _make_sky() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	for i in 260:
		var tint: Color = [Color(1, 1, 1), Color(0.75, 0.85, 1.0), Color(1.0, 0.85, 0.7)][rng.randi() % 3]
		_sky_stars.append([Vector2(rng.randf(), rng.randf()), rng.randf_range(0.8, 2.4) if rng.randf() < 0.85 else rng.randf_range(2.6, 3.6),
			rng.randf() * TAU, tint])
	# Nebulas in the picture's colours, mostly near the screen's edges where the picture fades.
	var tints := [Color(0.15, 0.55, 0.85), Color(0.5, 0.2, 0.75), Color(0.85, 0.4, 0.15), Color(0.1, 0.45, 0.6), Color(0.6, 0.25, 0.45)]
	for i in 14:
		var p := Vector2(rng.randf(), rng.randf())
		if i % 2 == 0:
			p.x = rng.randf_range(0.0, 0.14) if rng.randf() < 0.5 else rng.randf_range(0.86, 1.0)
		_sky_clouds.append([p, rng.randf_range(0.12, 0.28), Color(tints[i % tints.size()], rng.randf_range(0.22, 0.4))])
	_cloud_tex = GradientTexture2D.new()
	_cloud_tex.fill = GradientTexture2D.FILL_RADIAL
	_cloud_tex.fill_from = Vector2(0.5, 0.5)
	_cloud_tex.fill_to = Vector2(1.0, 0.5)
	_cloud_tex.width = 128
	_cloud_tex.height = 128
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.45))
	_cloud_tex.gradient = g

func _draw_sky() -> void:
	var sz := _sky.size
	var side := maxf(sz.x, sz.y)
	for c in _sky_clouds:
		var r: float = float(c[1]) * side
		var p: Vector2 = (c[0] as Vector2) * sz
		_sky.draw_texture_rect(_cloud_tex, Rect2(p - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), false, c[2])
	for st in _sky_stars:
		var a := 0.55 + 0.45 * sin(_t * 1.6 + float(st[2]))
		var p: Vector2 = (st[0] as Vector2) * sz
		var d: float = st[1]
		_sky.draw_rect(Rect2(p - Vector2(d, d) / 2.0, Vector2(d, d)), Color(st[3], a))
		if d > 2.5:
			_sky.draw_rect(Rect2(p - Vector2(d * 2.0, 0.5), Vector2(d * 4.0, 1.0)), Color(st[3], a * 0.4))
			_sky.draw_rect(Rect2(p - Vector2(0.5, d * 2.0), Vector2(1.0, d * 4.0)), Color(st[3], a * 0.4))

## The Normal / 💀 Cursed switch: a pill, the picked half lit.
func _draw_mode_switch() -> void:
	var b := _mode_btn
	var r := Rect2(Vector2(2, 2), b.size - Vector2(4, 4))
	var half := r.size.x / 2.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.1, 0.85)
	box.border_color = Color(0.5, 0.52, 0.6)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(r.size.y / 2.0))
	b.draw_style_box(box, r)
	var lit := StyleBoxFlat.new()
	lit.bg_color = HomeKit.PINK if hardcore else HomeKit.GOLD
	lit.set_corner_radius_all(int(r.size.y / 2.0) - 4)
	b.draw_style_box(lit, Rect2(r.position + Vector2(4 + (half if hardcore else 0.0), 4), Vector2(half - 8, r.size.y - 8)))
	var font := b.get_theme_default_font()
	var fs := 20
	var words := [tr("Normal"), "💀 " + tr("Cursed")]
	for i in 2:
		var w := font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(r.position.x + half * i + (half - w) / 2.0, r.position.y + r.size.y / 2.0 + fs * 0.36)
		var on := (i == 1) == hardcore
		b.draw_string(font, at, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.05, 0.08) if on else Color(0.8, 0.82, 0.88))

func open(hard: bool = false) -> void:
	data = load_progress()
	hardcore = hard
	visible = true
	_map_i = _map_of(_next_level())
	refresh()

func refresh() -> void:
	if _map == null:
		return
	data = load_progress() if data.is_empty() else data
	_title.text = tr("Cursed") if hardcore else tr("Campaign")
	_title.add_theme_color_override("font_color", HomeKit.PINK if hardcore else HomeKit.GOLD)
	var max_stars := Levels.count() * 3
	_stars_label.text = "★ %d / %d" % [total_stars(data, hardcore), max_stars]
	_mode_btn.queue_redraw()
	_build_drones()
	_map_name.text = tr(str(MAPS[_map_i].name))
	_pic.texture = _map_tex[_map_i]
	_prev_btn.visible = _map_i > 0
	_next_btn.visible = _map_i < MAPS.size() - 1
	_map.queue_redraw()

func _build_drones() -> void:
	for c in _drones_row.get_children():
		c.queue_free()
	# Cursed flies with your familiar too since 2026-12-19 (owner: "the same as campaign but
	# harder"). Was: a note "💀 Cursed: no familiar, stars counted apart." and no familiars.
	# Each familiar as a picture with its name underneath; tap one to pick it and
	# see what it does, its points and upgrades (owner 2026-12-18: no blue boxes,
	# no ⬆ Upgrade button, no emoji).
	var open := open_familiars(data)
	var chosen := chosen_drone(data)
	for k in open:
		var ic := FamiliarIcon.new()
		ic.kind = k
		ic.title = _fam_name(k)
		ic.picked = chosen == k
		ic.tooltip_text = tr(str(Drones.DESCS[k]))
		ic.pressed.connect(_on_familiar.bind(k))
		_drones_row.add_child(ic)
	# What brings the next one: the first boss, then stars.
	var nxt := next_familiar(data)
	if nxt != "":
		var text := ""
		if not boss_beaten(data, Levels.first_boss()):
			text = tr("🔒 Beat the %s (level %d) for your first familiar") % [tr(Levels.boss_name(Levels.bosses_of(Levels.first_boss())[0][0])), Levels.first_boss()]
		else:
			text = "🔒 %s  ★ %d / %d" % [_fam_name(nxt), total_stars(data, false), int(Drones.UNLOCK_STARS[nxt])]
		var hint := HomeKit.label(text, 20, HomeKit.DIM)
		_drones_row.add_child(hint)
	elif ship_open(data):
		# Every familiar is here: your own ship can be upgraded now.
		var sh := FamiliarIcon.new()
		sh.kind = "ship"
		sh.title = tr("Ship")
		sh.tooltip_text = tr("Upgrade your ship")
		sh.pressed.connect(_show_ship)
		_drones_row.add_child(sh)

## A familiar's name, translated, without the emoji its label starts with.
func _fam_name(k: String) -> String:
	var l := tr(str(Drones.LABELS[k]))
	var sp := l.find(" ")
	return l.substr(sp + 1) if sp >= 0 else l

func _on_familiar(kind: String) -> void:
	_pick_drone(kind)
	_show_upgrades()

func _pick_drone(kind: String) -> void:
	data.drone = kind
	save_progress(data)
	_build_drones()

# ---------- the star map ----------

## The next level to play: the first open one without a star (else the last).
func _next_level() -> int:
	for id in range(1, Levels.count() + 1):
		if is_open(data, id, hardcore) and stars_of(data, id, hardcore) == 0:
			return id
	return Levels.count()

func _map_of(id: int) -> int:
	var i := 0
	for m in MAPS.size():
		if id >= int(MAPS[m].first):
			i = m
	return i

func _switch_map(step: int) -> void:
	_map_i = clampi(_map_i + step, 0, MAPS.size() - 1)
	refresh()

## Where the picture sits (all of it shows) and its scale.
func _fit() -> Array:
	var ms: Vector2 = MAPS[_map_i].size
	var k := minf(_map.size.x / ms.x, _map.size.y / ms.y)
	var sz := ms * k
	return [Rect2((_map.size - sz) / 2.0, sz), k]

func _draw_map() -> void:
	var fit := _fit()
	var r: Rect2 = fit[0]
	var k: float = fit[1]
	# The picture itself is _pic (fading into the sky). Was: drawn here, plus the same
	# picture cropped to fill and dimmed behind it (removed 2026-12-18, owner: "a mess").
	var nodes: Array = MAPS[_map_i].nodes
	var first: int = MAPS[_map_i].first
	var font := get_theme_default_font()
	var nxt := _next_level()
	# The path so far: a faint line through the levels already open, along the orbits.
	# (Was a straight line from star to star, cutting across the rings.)
	for i in range(1, nodes.size()):
		if is_open(data, first + i, hardcore):
			var pts := _track_path(_map_i, nodes[i - 1], nodes[i])
			for j in pts.size():
				pts[j] = r.position + pts[j] * k
			_map.draw_polyline(pts, Color(1, 0.95, 0.8, 0.45), 2.5, true)
	for i in nodes.size():
		var id := first + i
		var p := _node_pos(nodes[i], r, k)
		var rr := maxf(float(nodes[i][2]) * k, 10.0)
		var open := is_open(data, id, hardcore)
		var stars := stars_of(data, id, hardcore)
		var boss := Levels.is_boss(id)
		if nodes[i].size() > 3 and int(nodes[i][3]) == 1:
			# no star in the picture here: a small one drawn (a glow and a bright core)
			var tw := 0.75 + 0.25 * sin(_t * 2.0 + i)
			_map.draw_circle(p, rr * 0.9, Color(1.0, 0.85, 0.6, 0.18 * tw))
			_map.draw_circle(p, rr * 0.45, Color(1.0, 0.95, 0.85, 0.9 * tw))
		if not open:
			_map.draw_circle(p, rr * 1.05, Color(0, 0, 0, 0.6))
			_map.draw_arc(p, rr + 3.0, 0, TAU, 32, Color(0.6, 0.62, 0.7, 0.5), 1.5, true)
		else:
			# Grey rings (owner 2026-12-18). Was: blue open, red boss, green starred, pink Cursed.
			var col := RING
			_map.draw_arc(p, rr + 4.0, 0, TAU, 40, Color(col, 0.85), 2.5, true)
			if id == nxt:
				var t := _pulse / 1.2
				_map.draw_arc(p, rr + 6.0 + t * 18.0, 0, TAU, 40, Color(1, 1, 1, 0.8 * (1.0 - t)), 2.5, true)
		var tag := ("☠ %d" if boss else "%d") % id
		var fs := 22 if boss else 20
		var at := p + Vector2(rr * 0.75 + 4.0, -rr * 0.75 - 2.0)
		if rr > 60.0:
			at = p + Vector2(-font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0, -rr - 8.0)
		var tcol := HomeKit.WHITE if open else Color(0.7, 0.72, 0.8, 0.8)
		_map.draw_string_outline(font, at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.9))
		_map.draw_string(font, at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)
		if open:
			var st := "★".repeat(stars) + "☆".repeat(3 - stars)
			var sw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var sp := p + Vector2(-sw / 2.0, rr + 20.0)
			_map.draw_string_outline(font, sp, st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.9))
			_map.draw_string(font, sp, st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HomeKit.GOLD)

## The old path through every "track" star, along the orbits: [points, length at each point].
static var _tracks := {}
static func _track(map_i: int) -> Array:
	if _tracks.has(map_i):
		return _tracks[map_i]
	var tr_nodes: Array = MAPS[map_i].track
	var tf: int = MAPS[map_i].track_first
	var pts := PackedVector2Array([Vector2(float(tr_nodes[0][0]), float(tr_nodes[0][1]))])
	for i in range(1, tr_nodes.size()):
		var step := _orbit_path(map_i, tf + i - 1, tr_nodes[i - 1], tr_nodes[i])
		for j in range(1, step.size()):
			pts.append(step[j])
	var lens := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		lens.append(lens[i - 1] + pts[i].distance_to(pts[i - 1]))
	_tracks[map_i] = [pts, lens]
	return _tracks[map_i]

## The step from star n0 to n1 (nodes), along the track between their "along" shares, bent to
## start and end exactly on the two stars.
static func _track_path(map_i: int, n0: Array, n1: Array) -> PackedVector2Array:
	var t := _track(map_i)
	var pts: PackedVector2Array = t[0]
	var lens: PackedFloat32Array = t[1]
	var total := lens[lens.size() - 1]
	var s0 := float(n0[4]) * total
	var s1 := float(n1[4]) * total
	var out := PackedVector2Array()
	for i in pts.size():
		if lens[i] > s0 and lens[i] < s1:
			out.append(pts[i])
	var p0 := Vector2(float(n0[0]), float(n0[1]))
	var p1 := Vector2(float(n1[0]), float(n1[1]))
	out.insert(0, p0)
	out.append(p1)
	if out.size() > 2:
		# pull the inner points by the stars' offsets from the track (they may sit a little off it)
		var a := pts[clampi(lens.bsearch(s0), 0, pts.size() - 1)]
		var b := pts[clampi(lens.bsearch(s1), 0, pts.size() - 1)]
		var o0 := p0 - a
		var o1 := p1 - b
		for i in range(1, out.size() - 1):
			out[i] += o0.lerp(o1, float(i) / (out.size() - 1))
	return out

## The step from level `id` (star n0) to the next (n1), in picture pixels, along the orbits (ORBITS).
static func _orbit_path(map_i: int, id: int, n0: Array, n1: Array) -> PackedVector2Array:
	var orb: Dictionary = ORBITS[map_i]
	var f: Array = orb.frame
	for ring in orb.rings:
		if (ring[0] as Array).has(id) and (ring[0] as Array).has(id + 1):
			f = ring[1]
	var c := Vector2(float(f[0]), float(f[1]))
	var a := float(f[2])
	var b := float(f[3])
	var th := float(f[4])
	var p0 := Vector2(float(n0[0]), float(n0[1]))
	var p1 := Vector2(float(n1[0]), float(n1[1]))
	var q0 := (p0 - c).rotated(-th) / Vector2(a, b)
	var q1 := (p1 - c).rotated(-th) / Vector2(a, b)
	var r0 := q0.length()
	var r1 := q1.length()
	var f0 := q0.angle() if r0 > 0.05 else q1.angle()
	var f1 := q1.angle() if r1 > 0.05 else f0
	var df := wrapf(f1 - f0, -PI, PI)
	var n := maxi(2, int(absf(df) / 0.06) + 1)
	var pts := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / n
		var q := Vector2(cos(f0 + df * u), sin(f0 + df * u)) * lerpf(r0, r1, u)
		pts.append(c + (q * Vector2(a, b)).rotated(th))
	# land exactly on both stars (the ring fit is a few pixels off some of them)
	var off0 := p0 - pts[0]
	var off1 := p1 - pts[n]
	for i in n + 1:
		pts[i] += off0.lerp(off1, float(i) / n)
	return pts

func _node_pos(n: Array, r: Rect2, k: float) -> Vector2:
	return r.position + Vector2(float(n[0]), float(n[1])) * k

## A tap on a star opens its card (mouse only: a phone's tap also arrives as a
## mouse click, so taking touches too would open it twice).
func _on_map_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		return
	var fit := _fit()
	var nodes: Array = MAPS[_map_i].nodes
	var best := -1
	var best_d := INF
	for i in nodes.size():
		var p := _node_pos(nodes[i], fit[0], fit[1])
		var reach := maxf(float(nodes[i][2]) * float(fit[1]) + 6.0, TAP_MIN)
		var d: float = p.distance_to(event.position)
		if d <= reach and d < best_d:
			best = i
			best_d = d
	if best < 0:
		return
	var id: int = int(MAPS[_map_i].first) + best
	if is_open(data, id, hardcore):
		_show_card(id)

func _set_hardcore(on: bool) -> void:
	hardcore = on
	_map_i = _map_of(_next_level())
	refresh()

func _on_back() -> void:
	visible = false
	closed.emit()

# ---------- a level's card ----------

func _build_card() -> void:
	_card = ColorRect.new()
	(_card as ColorRect).color = Color(0, 0, 0, 0.7)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.visible = false
	add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_card.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 10)
	#panel.add_child(_card_box)
	# [§19f re-audit 2026-12-19] at text size 1.4 the familiar and ship pop-ups ran off a landscape
	# screen and Close was cut off: the card's body scrolls when it is taller than the screen and the
	# Close / Play row stays pinned under it (_finish_card()).
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_card_scroll = ScrollContainer.new()
	_card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_card_scroll)
	_card_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_scroll.add_child(_card_box)
	_card_foot = VBoxContainer.new()
	outer.add_child(_card_foot)

## Moves the card's last row (Close / Play) under the scrolling body and caps the body at the screen.
func _finish_card() -> void:
	for c in _card_foot.get_children():
		c.queue_free()
	var n := _card_box.get_child_count()
	if n > 0:
		var last := _card_box.get_child(n - 1)
		if last is HBoxContainer:
			_card_box.remove_child(last)
			_card_foot.add_child(last)
	_card.visible = true
	_card_scroll.custom_minimum_size.y = 0.0
	_fit_card.call_deferred()

func _fit_card() -> void:
	var room := get_viewport_rect().size.y - _card_foot.get_combined_minimum_size().y - 64.0   # 64: the panel frame + a little air
	_card_scroll.custom_minimum_size.y = clampf(_card_box.get_combined_minimum_size().y, 60.0, maxf(60.0, room))
	_card_scroll.scroll_vertical = 0

func _show_card(id: int) -> void:
	for c in _card_box.get_children():
		c.queue_free()
	var r := Levels.level(id)
	if hardcore:
		r = Levels.cursed(r)  # the card shows Cursed's own lives
	var wcol: Color = (r.grid as Color).lightened(0.35)
	var world_name := tr(str(Levels.WORLDS[r.world].name))
	_card_box.add_child(HomeKit.label("%s · %s" % [world_name, tr("Level %d") % id], 20, HomeKit.DIM, false, true))
	var name_l := HomeKit.label(tr(str(r.name)), 38, wcol, false, true)
	name_l.add_theme_color_override("font_outline_color", Color(wcol, 0.45))
	name_l.add_theme_constant_override("outline_size", 8)
	_card_box.add_child(name_l)
	_card_box.add_child(HomeKit.label("🎯 " + Levels.goal_text(r), 26, HomeKit.WHITE, true, true))
	var notes := Levels.rule_notes(r)
	if hardcore:
		notes = tr("💀 Cursed: faster swarms, tougher bosses, one life less") + (" · " + notes if notes != "" else "")
		# Was: tr("💀 Cursed: no familiar")
	if notes != "":
		_card_box.add_child(HomeKit.label(notes, 20, HomeKit.DIM, true, true))
	# One kind of star per level: time, points or a fast kill (Levels "rank", owner 2026-12-18).
	_card_box.add_child(HomeKit.label(Levels.stars_text(id), 22, HomeKit.GOLD, true, true))
	var how := {"time": "When the clock runs out, keep going: the longer you last, the more stars",
		"score": "No clock: the more points, the more stars",
		"boss": "The level ends when every boss is dead: the faster, the more stars"}
	_card_box.add_child(HomeKit.label(tr(str(how[Levels.rank_of(id)])), 18, HomeKit.DIM, true, true))
	# A boss: what beating it opens.
	if Levels.is_boss(id):
		var names: PackedStringArray = []
		for bk in Levels.bosses_of(id):
			names.append(tr(Levels.boss_name(str(bk[0]))))
		if boss_beaten(data, id):
			_card_box.add_child(HomeKit.label(tr("☠ %s beaten ✔") % " + ".join(names), 22, HomeKit.LIME, true, true))
		else:
			var prizes: PackedStringArray = []
			for m in Levels.modes_opened_by(id):
				prizes.append(Levels.MODE_ICONS[m] + " " + tr(str(Levels.CLASSIC[m].title)))
			if id == Levels.first_boss():
				prizes.append(tr(str(Drones.LABELS["attack"])))
			var line := tr("☠ Beat %s") % " + ".join(names)
			if not prizes.is_empty():
				line += ": " + tr("unlocks %s") % ", ".join(prizes)
			_card_box.add_child(HomeKit.label(line, 22, Color(1, 0.45, 0.5), true, true))
	var best := int((data["hbest" if hardcore else "best"] as Dictionary).get(str(id), 0))
	if best > 0:
		_card_box.add_child(HomeKit.label(tr("Best: %s") % _num(best), 22, HomeKit.LIME, false, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_card_box.add_child(row)
	# Box budget (STANDARDS §19f): card panel + PLAY + the Normal / Cursed switch = 3; Close is bare text.
	# Was: HomeKit.neon_button(tr("Close"), HomeKit.BUTTON, 24, 64)
	var close := _bare_button(tr("Close"), Color(0.75, 0.88, 1.0), 26)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_close_card)
	row.add_child(close)
	var play := HomeKit.neon_button("▶  " + tr("Play"), HomeKit.GO, 28, 64)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if kit:
		kit.dress_play(play)
	play.pressed.connect(_on_play.bind(id))
	row.add_child(play)
	_finish_card()   # was: _card.visible = true

func _clear_card() -> void:
	for c in _card_box.get_children():
		c.queue_free()

func _card_title(text: String) -> void:
	var l := HomeKit.label(text, 36, HomeKit.WHITE, false, true)
	l.add_theme_color_override("font_outline_color", Color(HomeKit.BUTTON, 0.5))
	l.add_theme_constant_override("outline_size", 8)
	_card_box.add_child(l)

func _card_buttons(main: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_card_box.add_child(row)
	var close := _bare_button(tr("Close"), Color(0.75, 0.88, 1.0), 26)  # was neon_button(..., 24, 60) (§19f)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_close_card)
	row.add_child(close)
	if main:
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(main)

func _close_card() -> void:
	_card.visible = false

## The chosen familiar's upgrades, paid from the points it earned itself.
func _show_upgrades() -> void:
	var kind := chosen_drone(data)
	if kind == "":
		return
	_clear_card()
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 130)
	pic.draw.connect(func(): FamiliarIcon.draw_icon(pic, kind, Vector2(pic.size.x / 2.0, 66), 56.0, _t))
	pic.set_process(true)
	_card_box.add_child(pic)
	_card_title(_fam_name(kind))
	_card_box.add_child(HomeKit.label(tr(str(Drones.DESCS[kind])), 22, HomeKit.WHITE, true, true))
	var f := fam_of(data, kind)
	_card_box.add_child(HomeKit.label(tr("Points earned with it: %s") % _num(int(f.xp)), 24, HomeKit.GOLD, false, true))
	for st in Drones.stats_of(kind):
		var lv := int(f.up.get(st, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_card_box.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(HomeKit.label(tr(str(Drones.STAT_LABELS[st])) + "   " + "●".repeat(lv) + "○".repeat(Drones.MAX_LEVEL - lv), 24, HomeKit.WHITE))
		col.add_child(HomeKit.label(tr(str(Drones.STAT_DESCS[st])), 18, HomeKit.DIM, true))
		var cost := upgrade_cost(data, kind, st)
		# A bare "⬆ cost" next to the stat, not a button box per stat (STANDARDS §19f).
		# Was: HomeKit.neon_button(..., HomeKit.GO, 22, 56), 170 wide.
		var b := _bare_button(("⬆ " + _num(cost)) if cost >= 0 else tr("Max"), HomeKit.GO, 26)
		b.custom_minimum_size.x = 150
		b.disabled = cost < 0 or int(f.xp) < cost
		b.pressed.connect(_on_upgrade.bind(kind, st))
		row.add_child(b)
	_card_buttons(null)
	_finish_card()   # was: _card.visible = true

## Your ship's upgrades (open once every familiar is here), paid from the points
## scored since then.
func _show_ship() -> void:
	_clear_card()
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 84)  # smaller than a familiar's: five rows must fit 720 px
	pic.draw.connect(_draw_ship_pic.bind(pic))
	_card_box.add_child(pic)
	_card_title(tr("Ship"))
	# (no intro line: five upgrade rows must fit a 720 px screen; was "Upgrades for your own
	# skull, in the Campaign and Cursed.")
	var sh := ship_of(data)
	_card_box.add_child(HomeKit.label(tr("Points to spend: %s") % _num(int(sh.xp)), 24, HomeKit.GOLD, false, true))
	for st in ShipUp.STATS:
		var lv := int(sh.up.get(st, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_card_box.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(HomeKit.label(tr(str(ShipUp.LABELS[st])) + "   " + "●".repeat(lv) + "○".repeat(ShipUp.MAX_LEVEL - lv), 24, HomeKit.WHITE))
		col.add_child(HomeKit.label(tr(str(ShipUp.DESCS[st])), 18, HomeKit.DIM, true))
		var cost := ship_cost(data, st)
		# a bare "⬆ cost" next to the stat (STANDARDS §19f box budget)
		var b := _bare_button(("⬆ " + _num(cost)) if cost >= 0 else tr("Max"), HomeKit.GO, 26)
		b.custom_minimum_size.x = 150
		b.disabled = cost < 0 or int(sh.xp) < cost
		b.pressed.connect(_on_ship_upgrade.bind(st))
		row.add_child(b)
	_card_buttons(null)
	_finish_card()   # was: _card.visible = true

func _draw_ship_pic(pic: Control) -> void:
	FamiliarIcon.draw_icon(pic, "ship", Vector2(pic.size.x / 2.0, 42), 38.0, _t)

func _on_ship_upgrade(stat: String) -> void:
	if ship_upgrade(data, stat):
		_show_ship()

func _on_upgrade(kind: String, stat: String) -> void:
	if upgrade(data, kind, stat):
		_show_upgrades()

func _on_play(id: int) -> void:
	_card.visible = false
	visible = false
	play_level.emit(id, hardcore, chosen_drone(data))  # Cursed takes your familiar too (2026-12-19)

static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
