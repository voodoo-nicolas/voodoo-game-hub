extends RefCounted

## The Runner 2's two shop screens (owner 2026-12-14: "I want the shopping screens fixed": sleek, lean,
## easy to understand). They replace the dock's old Market grid and Shipyard list; the rules are the
## same engine calls (runner2_dock.gd keeps _buy / _sell / _tip / _buy_module / _refit / _repair).
##
## MARKET: one row of facts on top (credits, both holds as bars), then goods as CARDS, two columns:
## a drawn crate in the good's colour, its name, one big price, a LOW / HIGH tag that says whether this
## port is a place to buy or to sell it, how many are aboard, and two big buttons. ×1 / ×5 / Max and the
## Fixer's tip sit in the header. No paragraphs: the two rules of trade are one line at the bottom.
##
## SHIPYARD: the ship turns in 3D on the left with her hull, hold and guns as bars; on the right one
## kind of part at a time (tabs), each part a card with what it does and one button (price / Fit /
## Fitted). The Hull tab has the refit and the repair.

const D = preload("res://scripts/games/runner2/runner2_data.gd")
const UI = preload("res://scripts/games/runner2/runner2_ui.gd")
const Space = preload("res://scripts/games/runner2/runner2_space.gd")

const GOOD_COLORS := {"water": Color("5cc8ff"), "food": Color("7ddc5a"), "ore": Color("b08a6a"), "alloys": Color("c9d3e0"),
	"medicine": Color("ff7a8a"), "electronics": Color("5af0d0"), "forged_ids": Color("ffcf5a"), "bootleg_data": Color("c58bff"),
	"weapons": Color("ff5a5a"), "stolen_tech": Color("ff9a3a"), "relics": Color("f0e0a0")}
const SLOT_ICONS := {"hull": "🛡", "engine": "🔥", "cargo": "📦", "hidden": "◆", "shields": "🔵", "weapons": "🎯", "scanner": "📡", "special": "✨"}

# ================================================================ shared pieces

## The page's frame: a full-screen panel under the status bar. Returns its VBox.
static func _frame(dock: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := UI.panel_box(0.97, 18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_top = dock._top()
	p.offset_left = 12
	p.offset_right = -12
	p.offset_bottom = -12
	dock.add_child(p)
	var box := UI.vbox(10)
	p.add_child(box)
	# the page slides up a little as it opens
	p.modulate.a = 0.0
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "offset_top", dock._top(), 0.22).from(dock._top() + 18.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	return box

## The header row; in an upright window it wraps (a flow) instead of running off the right edge.
static func _head(dock: Control, box: VBoxContainer, title: String) -> Container:
	var slim: bool = dock.game.narrow()
	var row: Container = UI.hbox(14)
	if slim:
		row = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 12)
		row.add_theme_constant_override("v_separation", 0)
	var back := UI.button("‹", dock.open.bind(""), UI.c("accent"), 30, 58)
	back.custom_minimum_size.x = 64
	row.add_child(back)
	var t := UI.label(title.to_upper(), 26 if slim else 34, UI.c("accent"))
	row.add_child(t)
	if not slim:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
	box.add_child(row)
	return row

## A fact or a tag in colour: bare text (§19f: it was a pill; a pill is a box).
static func _chip(text: String, col: Color, fs: int = 20) -> Control:
	var l := UI.label(text, fs, col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## "Hold  [=====    ]  12/20": a compact bar.
static func _bar(title: String, v: float, mx: float, col: Color) -> Control:
	var h := UI.hbox(8)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(UI.label(title, 18, UI.c("dim")))
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, mx)
	bar.value = clampf(v, 0.0, mx)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(90, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(7)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	h.add_child(bar)
	h.add_child(UI.label("%d/%d" % [int(v), int(mx)], 18, UI.c("text")))
	return h

## One item of a list: no frame, a hairline in the item's colour under it (brighter when `lit`).
static func _card(col: Color, lit: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(col, 0.7 if lit else 0.25)
	sb.border_width_bottom = 2 if lit else 1
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

## A card's main action: a bare word in colour, a size up (§19f: a box per row is a wall of boxes).
static func _solid(text: String, cb: Callable, col: Color, w: float = 110.0) -> Button:
	var b := UI.button(text, cb, col, 24, 52)
	b.custom_minimum_size.x = w
	return b

## A crate drawn in the good's colour (◆ on contraband).
class Crate extends Control:
	var col := Color.WHITE
	var mark := false

	func _init(c: Color, m: bool) -> void:
		col = c
		mark = m
		custom_minimum_size = Vector2(54, 54)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(5, 5), size - Vector2(10, 10))
		draw_rect(r, Color(col, 0.28))
		draw_rect(r, col, false, 3.0)
		draw_line(r.position + Vector2(0, r.size.y * 0.33), r.position + Vector2(r.size.x, r.size.y * 0.33), Color(col, 0.7), 2.0)
		draw_line(r.position + Vector2(0, r.size.y * 0.66), r.position + Vector2(r.size.x, r.size.y * 0.66), Color(col, 0.7), 2.0)
		draw_line(r.position, r.end, Color(col, 0.35), 2.0)
		if mark:
			var c := r.get_center()
			var d := r.size.x * 0.22
			draw_line(c + Vector2(0, -d), c + Vector2(d, 0), Color.WHITE, 3.0)
			draw_line(c + Vector2(d, 0), c + Vector2(0, d), Color.WHITE, 3.0)
			draw_line(c + Vector2(0, d), c + Vector2(-d, 0), Color.WHITE, 3.0)
			draw_line(c + Vector2(-d, 0), c + Vector2(0, -d), Color.WHITE, 3.0)

# ================================================================ market

static func market(dock: Control) -> void:
	var e = dock._e()
	var box := _frame(dock)
	var head := _head(dock, box, UI.tr_s("Market"))
	for q in [1, 5, 99]:
		var on: bool = dock._qty == q
		var qb := UI.tab("×%d" % q if q < 99 else UI.tr_s("Max"), dock._set_qty.bind(q), on, 22, 48)
		qb.custom_minimum_size.x = 64
		head.add_child(qb)
	var hl: int = dock.game.hints_left()
	var hint := UI.button("💡 %d" % hl, dock._tip, UI.c("warn"), 20, 52)
	hint.custom_minimum_size.x = 84
	hint.disabled = hl <= 0
	head.add_child(hint)
	head.add_child(_chip(UI.clean_txt(e.clean), UI.c("clean"), 22))
	head.add_child(_chip(UI.dirty_txt(e.dirty), UI.c("dirty"), 22))
	var facts: BoxContainer = UI.vbox(4) if dock.game.narrow() else UI.hbox(26)
	facts.add_child(_bar(UI.tr_s("Hold"), e.used(e.cargo), e.cargo_cap(), UI.c("accent")))
	facts.add_child(_bar("◆ " + UI.tr_s("Hidden hold"), e.used(e.hidden), e.hidden_cap(), UI.c("dirty")))
	box.add_child(facts)
	if dock._note != "":
		box.add_child(UI.label(dock._note, 20, UI.c("warn"), true))
	elif not e.flags.has("black_market") and e.world().get("black", false):
		box.add_child(UI.label(UI.tr_s("There's a black market here, but nobody trusts you yet. Finish the dockmaster's first run."), 17, UI.c("dim"), true))
	var grid := GridContainer.new()
	grid.columns = 1 if dock.game.narrow() else 2
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(UI.scroll(grid))
	for g in D.GOOD_ORDER:
		if e.trades(g):
			grid.add_child(_good_card(dock, e, g))
	box.add_child(UI.label(UI.tr_s("LOW = cheap here, buy. HIGH = dear here, sell. ◆ contraband trades in dirty credits and rides in the hidden hold."), 15, UI.c("dim"), true))

static func _good_card(dock: Control, e, g: String) -> Control:
	var gd: Dictionary = D.GOODS[g]
	var col: Color = GOOD_COLORS.get(g, UI.c("accent"))
	var have: int = e.qty(g)
	var res: int = e.reserved(g)
	var card := _card(col, have > 0)
	var row := UI.hbox(12)
	card.add_child(row)
	row.add_child(Crate.new(col, gd.contraband))
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var name_l := UI.label(UI.good_name(g), 21, UI.c("dirty") if gd.contraband else UI.c("text"))
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mid.add_child(name_l)
	var p: int = e.price(g)
	var line := UI.hbox(10)
	line.add_child(UI.label(UI.num(p), 28, Color.WHITE))
	if p < int(gd.base) * 0.85:
		line.add_child(_chip("▼ " + UI.tr_s("LOW"), UI.c("go"), 15))
	elif p > int(gd.base) * 1.15:
		line.add_child(_chip("▲ " + UI.tr_s("HIGH"), UI.c("warn"), 15))
	if have > 0:
		line.add_child(UI.label("×%d" % have + (" (%d)" % res if res > 0 else ""), 20, col))
	mid.add_child(line)
	# from the captain's own notes (prices seen when last docked): where it was dearest
	var top_w := ""
	var top_p := 0
	for w in e.seen_prices:
		if str(w) != str(e.loc) and e.seen_prices[w].has(g) and int(e.seen_prices[w][g]) > top_p:
			top_p = int(e.seen_prices[w][g])
			top_w = str(w)
	if top_w != "" and top_p > p:
		var note := UI.label("▲ %s · %s" % [UI.num(top_p), UI.world_name(top_w)], 15, UI.c("dim"))
		note.clip_text = true
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(note)
	var sell := UI.button("%s\n%s" % [UI.tr_s("Sell"), UI.num(e.sell_price(g))], dock._sell.bind(g), UI.c("accent"), 19, 60)
	sell.custom_minimum_size.x = 88
	sell.disabled = have - res <= 0
	row.add_child(sell)
	var buy := _solid(UI.tr_s("Buy"), dock._buy.bind(g), UI.c("go"), 88)
	buy.custom_minimum_size.y = 60
	buy.disabled = e.max_buy(g) <= 0
	if buy.disabled:
		UI.style(buy, UI.c("dim"))
	row.add_child(buy)
	return card

# ================================================================ shipyard

static func shipyard(dock: Control) -> void:
	var e = dock._e()
	var slot: String = dock.get_meta("slot", "hull")
	var box := _frame(dock)
	var head := _head(dock, box, UI.tr_s("Shipyard"))
	head.add_child(_chip(UI.clean_txt(e.clean), UI.c("clean"), 22))
	head.add_child(_chip(UI.dirty_txt(e.dirty), UI.c("dirty"), 22))
	var slim: bool = dock.game.narrow()
	var cols: BoxContainer = UI.vbox(8) if slim else UI.hbox(18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(cols)
	# ---- left: the ship, turning
	var left := UI.vbox(8)
	left.custom_minimum_size.x = 0 if slim else 380
	left.size_flags_stretch_ratio = 0.8
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var stage := Turntable.new()
	stage.engine = e
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(stage)
	var ship_name: String = UI.tr_s(D.TIERS[clampi(e.tier - 1, 0, D.TIERS.size() - 1)].name) if e.ship == "runner" else UI.tr_s("The Moth")
	left.add_child(UI.label(ship_name, 24, UI.c("accent")))
	left.add_child(_bar(UI.tr_s("Hull"), e.hull, e.max_hull(), UI.c("go") if e.hull >= e.max_hull() / 3 else UI.c("bad")))
	left.add_child(_bar(UI.tr_s("Hold"), e.used(e.cargo), e.cargo_cap(), UI.c("accent")))
	left.add_child(UI.label("🎯 %s %d   ·   %s ×%d%%" % [UI.tr_s("Guns"), e.guns(), UI.tr_s("Speed"), int(round(e.speed_mult() * 100.0))], 18, UI.c("text")))
	# ---- right: one kind of part at a time
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.4
	cols.add_child(right)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	right.add_child(tabs)
	var list: Array = e.shop_modules()
	for sname in ["hull"] + D.SLOTS + ["special"]:
		var n := 0
		for id in list:
			if D.MODULES[id].slot == sname:
				n += 1
		if sname != "hull" and n == 0:
			continue
		var on: bool = sname == slot
		var label: String = UI.tr_s("Hull") if sname == "hull" else UI.tr_s(D.SLOT_NAMES[sname])
		var tb := UI.tab("%s %s" % [SLOT_ICONS.get(sname, "•"), label], _pick_slot.bind(dock, sname), on, 19, 46)
		tabs.add_child(tb)
	if dock._note != "":
		right.add_child(UI.label(dock._note, 19, UI.c("warn"), true))
	var cards := UI.vbox(8)
	right.add_child(UI.scroll(cards))
	if slot == "hull":
		_hull_cards(dock, e, cards)
		return
	var any := false
	for id in list:
		var m: Dictionary = D.MODULES[id]
		if m.slot != slot:
			continue
		any = true
		var fitted: bool = e.modules.get(slot) == id or e.specials.has(id)
		var owned: bool = e.owned.has(id)
		var shady: bool = m.money == "dirty"
		var col: Color = UI.c("go") if fitted else (UI.c("dirty") if shady else UI.c("accent"))
		var card := _card(col, fitted)
		var row := UI.hbox(12)
		card.add_child(row)
		var mid := UI.vbox(0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		mid.add_child(UI.label(("◆ " if shady else "") + UI.tr_s(m.name), 21, UI.c("dirty") if shady else UI.c("text"), true))
		var fx: String = dock.module_effect(id)
		if fx != "":
			mid.add_child(UI.label(fx, 17, UI.c("dim"), true))
		var price: int = e.part_price(id)
		var cost: String = UI.dirty_txt(price) if shady else UI.clean_txt(price)
		var blocked: bool = (not owned and not e.can_pay(price, str(m.money))) or (slot == "special" and e.specials.size() >= e.sockets("special"))
		if fitted:
			row.add_child(_chip("✔ " + UI.tr_s("Fitted"), UI.c("go"), 18))
		else:
			var b := _solid(UI.tr_s("Fit") if owned else cost, dock._buy_module.bind(id), UI.c("go"), 150)
			b.disabled = blocked
			if blocked:
				UI.style(b, UI.c("dim"))
			row.add_child(b)
		cards.add_child(card)
	if not any:
		cards.add_child(UI.label(UI.tr_s("Nothing for sale."), 20, UI.c("dim")))

static func _pick_slot(dock: Control, slot: String) -> void:
	dock.set_meta("slot", slot)
	dock._note = ""
	dock.rebuild()

static func _hull_cards(dock: Control, e, cards: VBoxContainer) -> void:
	# repair
	var hurt: bool = e.hull < e.max_hull()
	var rc := _card(UI.c("warn") if hurt else UI.c("go"), hurt)
	var rrow := UI.hbox(12)
	rc.add_child(rrow)
	var rmid := UI.vbox(0)
	rmid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(rmid)
	rmid.add_child(UI.label("🛠 " + UI.tr_s("Repair"), 21))
	rmid.add_child(UI.label("%d / %d" % [e.hull, e.max_hull()], 17, UI.c("dim")))
	if hurt:
		var rb := _solid(UI.clean_txt(e.repair_cost()), dock._repair, UI.c("go"), 150)
		rb.disabled = e.repair_cost() > 0 and e.total_credits() < int(ceil(e.repair_unit()))
		if rb.disabled:
			UI.style(rb, UI.c("dim"))
		rrow.add_child(rb)
	else:
		rrow.add_child(_chip("✔ " + UI.tr_s("Sound"), UI.c("go"), 18))
	cards.add_child(rc)
	# refit
	var fc := _card(UI.c("accent"), true)
	var frow := UI.hbox(12)
	fc.add_child(frow)
	var fmid := UI.vbox(0)
	fmid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(fmid)
	cards.add_child(fc)
	if e.ship != "runner":
		fmid.add_child(UI.label(UI.tr_s("The Moth can't be refitted. Old Marrow's ship can."), 19, UI.c("dim"), true))
		return
	var rp: int = e.refit_price()
	if rp <= 0:
		fmid.add_child(UI.label(UI.tr_s("The Runner is a Cruiser: the biggest hull there is."), 19, UI.c("dim"), true))
		return
	var nt: Dictionary = D.TIERS[e.tier]
	fmid.add_child(UI.label("⬆ " + UI.tr_s("Refit: %s") % UI.tr_s(nt.name), 21))
	fmid.add_child(UI.label(UI.tr_s("crew %d · weapons %d · engines %d · shields %d · specials %d") % [int(nt.crew), int(nt.weapons), int(nt.engines), int(nt.shields), int(nt.special)], 17, UI.c("dim"), true))
	var fb := _solid(UI.clean_txt(rp), dock._refit, UI.c("go"), 150)
	fb.disabled = not e.can_refit()
	if fb.disabled:
		UI.style(fb, UI.c("dim"))
	frow.add_child(fb)

## The player's ship turning slowly under a key light (its own small 3D picture).
class Turntable extends Control:
	var engine = null
	var _ship: Node3D
	var _t := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(300, 200)
		clip_contents = true
		var vp := Space.viewport(self)
		vp.transparent_bg = true
		var root := Node3D.new()
		vp.add_child(root)
		var we := Space.environment(str(engine.sector) if engine != null else "cradle_reach")
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0.02, 0.04, 0.08)
		we.environment.ambient_light_energy = 0.9
		root.add_child(we)
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-40, 35, 0)
		key.light_energy = 1.5
		root.add_child(key)
		var rim := OmniLight3D.new()
		rim.position = Vector3(-4, 2, -4)
		rim.light_color = UI.c("accent")
		rim.light_energy = 3.0
		rim.omni_range = 14.0
		root.add_child(rim)
		_ship = Space.player_ship(engine) if engine != null else Space.ship("Striker", 4.0)
		root.add_child(_ship)
		var pad := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.3
		cm.bottom_radius = 2.45
		cm.height = 0.12
		pad.mesh = cm
		pad.position.y = -1.0
		pad.material_override = Space.glow_mat(Color(UI.c("accent"), 0.22), 0.5, false)
		root.add_child(pad)
		var cam := Camera3D.new()
		cam.fov = 36.0
		var far: float = 5.6 if engine == null else 4.2 + 0.9 * float(Space.PLAYER_LENGTH[Space.player_key(engine)])
		cam.position = Vector3(0, far * 0.34, far)
		root.add_child(cam)
		cam.look_at(Vector3(0, -0.15, 0))

	func _process(dt: float) -> void:
		_t += dt
		if _ship != null:
			_ship.rotation.y = _t * 0.6
			_ship.position.y = 0.12 * sin(_t * 1.3)
