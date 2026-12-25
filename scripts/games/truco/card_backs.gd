extends RefCounted

## Card backs for the card games (tier perks 2026-12-24): looks only. The first one (blue) is every
## player's; the others are worn by subscribers while subscribed. One pick for every card game on the
## device (user://card_back.json). Classic look only: Skull mode keeps its own backs.
##
## GENERATED: `python tools/hub.py sync` copies tools/templates/card_backs.gd to every game that names it.
##
##     const CardBacks = preload("res://scripts/games/<id>/card_backs.gd")
##     CardBacks.refresh(HomeKit.full_access())          # once the game is built
##     CardBacks.face() / CardBacks.line()               # the colours, wherever a classic back is drawn
##     CardBacks.add_options(home, body, _redraw)        # in cfg "options": the row of backs

const PATH := "user://card_back.json"
## [back, pattern line]
const BACKS := [
	[Color(0.1, 0.24, 0.62), Color(0.55, 0.7, 1.0, 0.55)],
	[Color(0.62, 0.09, 0.13), Color(1.0, 0.72, 0.66, 0.6)],
	[Color(0.05, 0.36, 0.24), Color(0.62, 0.95, 0.72, 0.55)],
	[Color(0.33, 0.16, 0.52), Color(0.86, 0.7, 1.0, 0.6)],
	[Color(0.09, 0.09, 0.12), Color(1.0, 0.8, 0.32, 0.75)],
]

static var worn := 0

static func picked() -> int:
	if not FileAccess.file_exists(PATH):
		return 0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return clampi(int(d.get("back", 0)), 0, BACKS.size() - 1) if d is Dictionary else 0

## A pick is kept while a subscription is off, just not worn.
static func refresh(full: bool) -> void:
	worn = picked() if full else 0

## `own`: a deck whose free back is not the blue one (the Spanish cards are red) passes its colour, so
## nobody loses the look they had.
static var free_back := [Color.TRANSPARENT, Color.TRANSPARENT]

static func face(own := Color.TRANSPARENT) -> Color:
	if own.a > 0.0:
		free_back[0] = own
	return look(worn)[0]

static func line(own := Color.TRANSPARENT) -> Color:
	if own.a > 0.0:
		free_back[1] = own
	return look(worn)[1]

static func look(i: int) -> Array:
	return free_back if i == 0 and free_back[0].a > 0.0 and free_back[1].a > 0.0 else BACKS[i]

static func pick(home, i: int, redraw: Callable) -> void:
	if i > 0 and not home.full_access():
		home.open_offer()
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"back": i}))
		f.close()
	refresh(home.full_access())
	if redraw.is_valid():
		redraw.call()

## The backs as small cards to tap, no frames (§19f). On an app with no subscription to offer, only
## subscribers see them.
static func add_options(home, body: VBoxContainer, redraw: Callable) -> void:
	if not home.full_access() and not home.can_offer():
		return
	body.add_child(home._section(home.tr("Card back")))
	var row := HBoxContainer.new()
	row.name = "CardBacks"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	body.add_child(row)
	for i in BACKS.size():
		var b := Back.new(home, i)
		b.name = "Back%d" % i
		b.look = look(i)
		b.worn_now = func() -> int: return worn   # an inner class cannot read this script's static var
		b.pressed.connect(pick.bind(home, i, redraw))
		row.add_child(b)
	if not home.full_access():
		body.add_child(home.label(home.tr("★ Subscribers choose the card back."), 21, Color(0.75, 0.8, 0.9), true))

class Back extends Button:
	var home
	var i := 0
	var look: Array
	var worn_now: Callable
	var _t := 0.0

	func _init(p_home, p_i: int) -> void:
		home = p_home
		i = p_i
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(96, 116)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _process(delta: float) -> void:   # a purchase or a pick shows within a blink
		_t += delta
		if _t > 0.25 and is_visible_in_tree():
			_t = 0.0
			queue_redraw()

	func _draw() -> void:
		var full: bool = home.full_access()
		var open := i == 0 or full
		var r := Rect2(size.x * 0.5 - 28, 6, 56, 80)
		var dim: float = 1.0 if open or is_hovered() else 0.6
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(look[0], dim)
		sb.border_color = Color(1, 1, 1, dim)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		draw_style_box(sb, r)
		draw_rect(r.grow(-8), Color(look[1], dim), false, 2.0)
		draw_line(r.position + Vector2(8, 8), r.end - Vector2(8, 8), Color(look[1], dim), 1.5)
		draw_line(Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.position.x + 8, r.end.y - 8), Color(look[1], dim), 1.5)
		if i == (int(worn_now.call()) if full else 0):
			draw_rect(Rect2(size.x * 0.5 - 28, size.y - 14, 56, 6), Color("2bff88"))
		elif not open:
			var l := Vector2(size.x * 0.5, size.y - 18)
			draw_arc(l + Vector2(0, -2), 6.0, PI, TAU, 10, Color(1, 1, 1, 0.9), 3.0)
			draw_rect(Rect2(l + Vector2(-9, -2), Vector2(18, 14)), Color(1, 1, 1, 0.9))
