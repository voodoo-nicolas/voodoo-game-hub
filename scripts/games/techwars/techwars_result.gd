extends Control

## TechWars: the end of a fight. Three stars and what each was for, the points, the XP, a feat that is done; one green button.
## Online: the order of the pilots; only the host has the green button.

const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Carousel = preload("res://scripts/games/techwars/techwars_carousel.gd")
const AMBER := Color("ffb347")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const GO := Color("2bd46a")
const INK := Color("07090c")

var game
var head := ""
var head_col := AMBER
var stars: Array = []            # [won, word] three times, or empty
var lines: Array = []            # [left, right]
var total := 0
var note := ""
var shown := 0.0
var again: Button
var shop: Button
var home_btn: Button

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	again = Button.new()
	again.name = "Next"
	again.focus_mode = Control.FOCUS_NONE
	again.add_theme_font_size_override("font_size", 38)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
		sb.set_corner_radius_all(52)
		again.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		again.add_theme_color_override(k, INK)
	again.pressed.connect(game.on_next)
	add_child(again)
	shop = _word(game.on_shop)
	home_btn = _word(game.on_home)
	resized.connect(_place)

func _word(cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_hover_color", AMBER)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	b.add_theme_constant_override("outline_size", 8)
	b.pressed.connect(cb)
	add_child(b)
	return b

## What the new feats have brought, or "".
func _brought(feats: Array) -> String:
	var got := []
	for id in feats:
		var g: PackedStringArray = str(Data.feat(id).gives).split(":")
		for l in [Data.WEAPONS, Data.UPGRADES, Data.MODULES, Data.PAINTS]:
			for x in l:
				if x.id == g[1]:
					got.append(tr(x.name))
	return tr("Feat done! New in the Hangar: %s") % ", ".join(PackedStringArray(got)) if not got.is_empty() else ""

## A guest before the host has begun.
func wait_for_host(why: String = "") -> void:
	_battle_card(tr("Online battle").to_upper(), AMBER, why if why != "" else tr("Waiting for the host…"), false)

func _battle_card(p_head: String, col: Color, p_note: String, host: bool) -> void:
	lines.clear()
	stars.clear()
	head = p_head
	head_col = col
	note = p_note
	total = -1
	again.visible = host
	again.text = tr("NEXT BATTLE")
	shop.text = tr("Upgrades" if game.progress.can_step() else "Hangar").to_upper()
	shop.set_meta("dot", game.progress.can_afford_any())
	home_btn.text = "🏠 " + tr("Home")
	shown = 0.0
	visible = true
	_place()

func open_battle(e, name_of: Callable, me: int, pay: int, feats: Array, host: bool) -> void:
	var place: int = e.ranking().find(me) + 1
	var said := _brought(feats)
	_battle_card(tr("VICTORY") if e.won else tr("PLACE %d") % place, Color("55f09a") if e.won else AMBER, said if said != "" else ("" if host else tr("Waiting for the host…")), host)
	for s in e.ranking():
		lines.append([name_of.call(s), "%d / %d" % [e.kills_of(s), e.downs_of(s)]])
	lines.append([tr("XP"), "+%d" % pay])

func open(e, mission: int, got: Array, was: int, pay: int, best: bool, feats: Array = []) -> void:
	lines.clear()
	stars.clear()
	again.visible = true
	if mission >= 0:
		var third := tr("In %s") % ("%d:%02d" % [e.par / 60, e.par % 60]) if e.par > 0 else (tr("Hauler over half") if e.goals.any(func(q): return q.type == "escort") and not e.goals.any(func(q): return q.type == "hold") else tr("Beacon over half"))
		stars = [[got[0], tr("Mission won")], [got[1], tr("Armor over half") if e.falls == 0 else tr("Without going down")], [got[2], third]]
		head = tr("MISSION WON") if e.won else (tr("BEACON LOST") if e.why == "beacon" else tr("HAULER LOST") if e.why == "hauler" else tr("TOO LATE") if e.why == "late" else tr("SUIT DOWN"))
	else:
		head = tr("WAVE %d") % maxi(1, e.wave + 1)
		lines.append([tr("Best wave"), str(int(game.progress.data.wave))])
	head_col = Color("55f09a") if e.won else (AMBER if mission < 0 else RED)
	if mission >= 0:
		lines.append([tr("Objectives"), "%d / %d" % [e.goals.size() if e.won else e.stage, e.goals.size()]])
	lines.append([tr("Distance on foot"), tr("%d m") % int(e.walked)])
	if e.blooms > 0:
		lines.append([tr("Rustblooms saved"), str(e.blooms)])
	if e.felled > 0:
		lines.append([tr("Buildings brought down"), str(e.felled)])
	if e.squashed > 0:
		lines.append([tr("Robots squashed"), str(e.squashed)])
	lines.append([tr("Robots destroyed"), str(e.kills)])
	lines.append([tr("Parts shot off"), str(e.parts_off)])
	if e.fired > 0:
		lines.append([tr("Hits"), "%d%%" % int(round(100.0 * mini(e.hits, e.fired) / e.fired))])
	lines.append([tr("XP"), "+%d" % pay])
	total = e.score
	note = tr("New best!") if best else ""
	if note == "" and not e.won and mission >= 0 and e.stage > 0:
		note = tr("You go on from objective %d, with whole armor.") % (e.stage + 1)
	if note == "" and not e.won and mission >= 0:
		note = tr("Hold the ground near the Beacon.") if e.why == "beacon" else tr("Walk beside the Hauler: it stops for nobody but you.") if e.why == "hauler" else tr("Run past them: only the lights count.") if e.why == "late" else tr("XP buys armor in the Hangar.")
	if note == "" and mission >= 0 and e.won and was == 0 and mission + 1 < Data.MISSIONS.size() and int(Data.MISSIONS[mission + 1].z) != int(e.zone):
		note = tr("New place open: %s") % tr(Data.ZONES[int(Data.MISSIONS[mission + 1].z)].name)
	if mission == Data.MISSIONS.size() - 1 and e.won:
		note = tr("The Foundry is silent. The garden is open.")
	if str(game.crate_chip) != "":
		note = tr("Found: %s. Fit it in the Hangar.") % tr(Data.chip(game.crate_chip).name)
	elif mission >= 0 and e.won and not game.progress.has_crate(mission) and note == "":
		note = tr("A yellow crate is still hidden here.")
	if not feats.is_empty():
		note = _brought(feats)
	again.text = tr("NEXT MISSION") if e.won and mission + 1 < Data.MISSIONS.size() and mission >= 0 else (tr("GO ON") if e.stage > 0 else tr("TRY AGAIN")) if not e.won and mission >= 0 else tr("PLAY AGAIN")
	shop.text = tr("Upgrades" if game.progress.can_step() else "Hangar").to_upper()
	shop.set_meta("dot", game.progress.can_afford_any())
	home_btn.text = "🏠 " + tr("Home")
	shown = 0.0
	visible = true
	_place()

func _process(dt: float) -> void:
	if visible:
		shown += dt
		if shown < 3.0:
			queue_redraw()

func _col() -> Rect2:
	if size.x > size.y * 1.1:
		var w := minf(size.x * 0.46, 620.0)
		return Rect2(size.x * 0.955 - w, size.y * 0.055, w, size.y * 0.895)
	var w2 := minf(size.x - 60.0, 640.0)
	return Rect2((size.x - w2) / 2.0, size.y * 0.26, w2, size.y * 0.70)

func _place() -> void:
	if again == null:
		return
	var c := _col()
	again.size = Vector2(c.size.x, 92)
	again.position = Vector2(c.position.x, c.end.y - 92 - 66)
	again.set_meta("go", true)
	again.custom_minimum_size = again.size
	if game.home != null:
		game.home.dress_play(again)                              # the same look as PLAY, START and RESUME
	shop.size = Vector2(c.size.x * 0.5, 66)
	shop.position = Vector2(c.position.x, c.end.y - 62)
	home_btn.size = Vector2(c.size.x * 0.5, 66)
	home_btn.position = Vector2(c.position.x + c.size.x * 0.5, c.end.y - 62)
	queue_redraw()

func _fit(f: Font, s: String, fs: int, w: float) -> int:
	while fs > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

func _draw() -> void:
	var c := _col()
	var f := get_theme_default_font()
	var wide := size.x > size.y * 1.1
	var ink := Color(0.025, 0.03, 0.035)
	var c0 := Color(ink, 0.0)
	var c1 := Color(ink, 0.86)
	var a := Rect2(c.position.x - size.x * 0.22, 0, size.x * 0.20, size.y) if wide else Rect2(0, size.y * 0.12, size.x, size.y * 0.14)
	draw_polygon(PackedVector2Array([a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]), PackedColorArray([c0, c1, c1, c0] if wide else [c0, c0, c1, c1]))
	draw_rect(Rect2(a.end.x, 0, size.x, size.y) if wide else Rect2(0, a.end.y, size.x, size.y), c1)
	var y := c.position.y + 48.0
	var fs := _fit(f, head, 68, c.size.x)
	draw_string(f, Vector2(c.position.x, y), head, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, head_col)
	y += 16.0
	if not stars.is_empty():
		var r := minf(44.0, size.y * 0.055)
		for i in 3:
			var o := Vector2(c.position.x + c.size.x * (i + 0.5) / 3.0, y + r + 6.0)
			var k := smoothstep(0.3 + i * 0.35, 0.65 + i * 0.35, shown)
			Carousel.Art.star(self, o, r, Color(BONE, 0.18))
			if stars[i][0]:
				Carousel.Art.star(self, o, r * (k + 0.35 * sin(k * PI)), AMBER)
			draw_string(f, Vector2(c.position.x + c.size.x * i / 3.0 + 4.0, y + r * 2.0 + 32.0), stars[i][1], HORIZONTAL_ALIGNMENT_CENTER, c.size.x / 3.0 - 8.0, _fit(f, stars[i][1], 19, c.size.x / 3.0 - 10.0), Color(BONE, 0.9 if stars[i][0] else 0.5))
		y += r * 2.0 + 40.0
	y += 52.0
	if total < 0:                                      # online: what the two numbers of a pilot are
		draw_string(f, Vector2(c.position.x, y), tr("Take-downs / times down") if lines.size() > 1 else "", HORIZONTAL_ALIGNMENT_CENTER, c.size.x, _fit(f, tr("Take-downs / times down"), 24, c.size.x), Color(BONE, 0.7))
	else:
		draw_string(f, Vector2(c.position.x, y), "%d" % int(total * smoothstep(0.2, 1.4, shown)), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 54, BONE)
	if note != "":
		y += 28.0
		draw_string(f, Vector2(c.position.x, y), note, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, _fit(f, note, 22, c.size.x), AMBER)
	var room := again.position.y - y - 18.0
	var tells := lines.duplicate()                # a low screen (large text) tells less, but readable
	while tells.size() > 1 and room / tells.size() < 27.0:
		tells.remove_at(maxi(0, tells.size() - 2))
	var row := clampf(room / maxf(1.0, tells.size()), 24.0, 40.0)
	y += row + 2.0
	var ls := int(row * 0.66)
	for i in tells.size():
		var on := clampf(shown * 4.0 - i * 0.6, 0.0, 1.0)
		var last := i == tells.size() - 1
		draw_string(f, Vector2(c.position.x + 20, y), tells[i][0], HORIZONTAL_ALIGNMENT_LEFT, c.size.x * 0.7, _fit(f, tells[i][0], ls, c.size.x * 0.68), Color(BONE, on * 0.85))
		draw_string(f, Vector2(c.position.x + c.size.x * 0.6 - 20, y), tells[i][1], HORIZONTAL_ALIGNMENT_RIGHT, c.size.x * 0.4, ls, Color(AMBER if last else BONE, on))
		y += row
	if shop.get_meta("dot", false):
		var w := f.get_string_size(shop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_circle(shop.position + Vector2(shop.size.x * 0.5 + w * 0.5 + 12.0, 20.0), 6.5, AMBER)
