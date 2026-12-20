extends Control

## Evolution's in-game screen, opened from the 🧬 button in the middle of the HUD. Two tabs:
##   evolution tree  : the map of traits (evolution_tree_view.gd) with a panel beside it: the trait you tapped
##                     (picture, what it does, what it needs, the Evolve button), "Grow to size N" (the Growth
##                     traits as one button), and with nothing tapped the traits you can afford right now
##   your creature   : your creature drawn big, with size / speed / strength / health, ailments, resistances
##                     and the ability buttons' loadout
## 2026-12-13 rework (docs/claude/evolution.md "Tree screen"): it opens on the tree (that is why you came),
## the background is solid (the HUD used to show through), and a body plan asks twice (it is final).
## The game keeps running state untouched underneath (it just stops stepping while this is up).

const Art = preload("res://scripts/games/evolution/evolution_art.gd")
const EvEngine = preload("res://scripts/games/evolution/evolution_engine.gd")
const Data = preload("res://scripts/games/evolution/evolution_data.gd")
const TreeView = preload("res://scripts/games/evolution/evolution_tree_view.gd")
const Icons = preload("res://scripts/games/evolution/evolution_icons.gd")

signal closed
signal home_pressed
signal sfx(sound: String)
signal finish_picked(id: String)     # a rare look picked on the creature tab

const GOLD := Color("ffd479")
const GO := Color("2bd46a")
const DIM := Color(0.72, 0.8, 0.9)
const GROWTH_IDS := ["growth", "growth_4", "growth_5", "growth_6", "growth_7", "growth_8", "growth_9", "growth_10"]

var engine
var _sel_slot := 0         # the ability button being filled on the creature tab
var color := Color("29e6ff")
var col2 := Color("ffd23f")     # the player's secondary colours (set by the game)
var col3 := Color("ff4f9a")
var voodoo := false
var finish := ""                # the rare look you wear (set by the game)
var finishes: Array = []        # the rare looks you unlocked (set by the game)
var _t := 0.0
var _portrait: Control
var _page: VBoxContainer
var _tree_view := true     # the tab: the tree (true) or your creature
var _view: Control
var _sel := ""
var _panel: VBoxContainer
var _actions: VBoxContainer   # under the panel, never scrolled away: the Evolve button and why it is off
var _dna_label: Label
var _dna_bar: ProgressBar
var _trait_icon: Control
var _confirm := ""         # the body plan whose Evolve button was tapped once ("tap again")
var _chips := {}           # branch id -> its chip button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	# solid deep-water backdrop: lighter at the top, like the pond
	var grad := Gradient.new()
	grad.set_color(0, Color("0b2238"))
	grad.set_color(1, Color("03070f"))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 64
	var bg := TextureRect.new()
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.add_theme_constant_override("margin_top", 24)
	add_child(margin)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	margin.add_child(_page)

func open_info(eng, col: Color, vood: bool) -> void:
	engine = eng
	color = col
	voodoo = vood
	_tree_view = engine.tree_unlocked
	_confirm = ""
	if _sel != "" and (Data.node_of(_sel).is_empty() or engine.node_hidden(_sel)):
		_sel = ""
	visible = true
	_build()

func close() -> void:
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		closed.emit()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if visible:
		_t += delta
		if _portrait:
			_portrait.queue_redraw()
		if _trait_icon:
			_trait_icon.queue_redraw()

func _clear() -> void:
	for ch in _page.get_children():
		_page.remove_child(ch)
		ch.queue_free()
	_portrait = null
	_view = null
	_panel = null
	_actions = null
	_trait_icon = null
	_dna_label = null
	_dna_bar = null
	_chips = {}

func _build() -> void:
	_clear()
	_build_header()
	if _tree_view and engine.tree_unlocked:
		_build_tree()
	else:
		_build_info()

func _label(text: String, size: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## A label that wraps inside a column (needs a width, or it wraps per letter).
func _wrapped(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(80, 0)       # small: it takes the column's width, so a narrow window never cuts it off
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _button(text: String, action: Callable, min_w: float = 190.0, h: float = 64.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b

func _box(bg: Color, border: Color, radius: int = 14, margin: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb

## One look for a button in all its states (the Evolve button, the chips).
func _paint(b: Button, bg: Color, border: Color, font: Color, radius: int = 14) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := _box(bg, border, radius, 8)
		if st == "pressed":
			sb.bg_color = bg.darkened(0.25)
		if st == "disabled":
			sb.bg_color = Color(0.1, 0.13, 0.19, 0.9)
			sb.border_color = Color(1, 1, 1, 0.18)
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, font)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))

## STANDARDS §19f (box budget: at most 3 boxes a screen): a button as bare text, no frame in any state.
## `picked` = the current one of a set: its colour and a line under it.
func _bare(b: Button, col: Color, picked: bool = false, left: float = 12.0) -> void:
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = col
		sb.border_width_bottom = 3 if picked else 0
		sb.content_margin_left = left
		sb.content_margin_right = minf(left, 12.0)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, sb)
	var lit := col.lerp(Color.WHITE, 0.45)
	for k in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(k, lit if picked else col.lerp(Color.WHITE, 0.72))
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	b.add_theme_constant_override("outline_size", 5)

# ---------- the top bar: back to the pond, the two tabs, your DNA, Home ----------

func _build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_page.add_child(head)
	var back := _button("‹  " + tr("Back"), _close_pressed, 150.0, 68.0)
	_bare(back, color)
	head.add_child(back)
	var on_tree: bool = _tree_view and engine.tree_unlocked
	var tab_tree := _button("🧬  " + tr("Evolution tree") if engine.tree_unlocked else "🧬 ?", _show_tab.bind(true), 250.0, 68.0)
	tab_tree.disabled = not engine.tree_unlocked
	var tab_me := _button(tr("Your creature"), _show_tab.bind(false), 230.0, 68.0)
	for pair in [[tab_tree, on_tree], [tab_me, not on_tree]]:
		var b: Button = pair[0]
		# if pair[1]: _paint(b, Color(GOLD, 0.2), GOLD, Color.WHITE)      # was: boxed tabs, the open one gold
		_bare(b, GOLD if pair[1] else color, pair[1])      # the open tab: gold, underlined
		head.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(gap)
	# your DNA, with the 🧬 bar under it (how close the next point is)
	var purse := VBoxContainer.new()
	purse.add_theme_constant_override("separation", 2)
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	_dna_label = _label("", 34, GOLD)
	_dna_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	purse.add_child(_dna_label)
	_dna_bar = ProgressBar.new()
	_dna_bar.custom_minimum_size = Vector2(150, 8)
	_dna_bar.show_percentage = false
	_dna_bar.min_value = 0.0
	_dna_bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("7dff3a")
	fill.set_corner_radius_all(4)
	_dna_bar.add_theme_stylebox_override("fill", fill)
	purse.add_child(_dna_bar)
	head.add_child(purse)
	var home_b := _button("🏠", _home_pressed, 96.0, 68.0)
	_bare(home_b, color)
	head.add_child(home_b)
	_refresh_purse()

func _refresh_purse() -> void:
	if _dna_label:
		_dna_label.text = "🧬 %d" % engine.dna if engine.tree_unlocked else ""
		_dna_bar.visible = engine.tree_unlocked
		_dna_bar.value = engine.dna_frac()

func _show_tab(tree: bool) -> void:
	if tree == _tree_view:
		return
	sfx.emit("tap")
	_tree_view = tree
	_confirm = ""
	_build()

# ---------- creature tab ----------

func _build_info() -> void:
	# Sideways: the creature beside its stats. A narrow window (portrait PC window, small phone): stacked.
	var view := get_viewport_rect().size
	var stacked: bool = view.x < view.y * 1.15
	var row: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12 if stacked else 20)
	_page.add_child(row)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(120, 170 if stacked else 260)
	_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.size_flags_stretch_ratio = 1.0
	_portrait.draw.connect(_draw_portrait)
	row.add_child(_portrait)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.1
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)
	var e = engine
	col.add_child(_wrapped(tr(EvEngine.STAGES[e.stage()][1]) + "  ·  " + tr("Size %d") % e.level(), 28, GOLD))
	_stat(col, tr("Size"), str(e.level()), float(e.level()) / float(Data.LEVELS.size()))
	_stat(col, tr("Swim speed"), str(int(e.top_speed() / 10.0)), clampf(e.top_speed() / (EvEngine.TUNING.player_speed * 1.15), 0.0, 1.0))
	_stat(col, tr("Strength"), str(e.strength()), float(e.strength()) / 3.0)
	_stat(col, tr("Health"), "%d / %d" % [int(ceil(e.player.hp)), int(e.max_hp())], e.player.hp / e.max_hp())
	for id in e.ailments.keys():
		var a: Dictionary = Data.AILMENTS[id]
		col.add_child(_wrapped("☠ " + tr(a.name) + " (%ds): " % int(ceil(e.ailments[id])) + tr(a.desc), 20, Color("d7ff2a")))
	for s in Data.SPECIALS:
		if e.specials.has(s.id):
			if s.has("ranks"):      # Food magnet: 3 ranks (owner 2026-10-31)
				var mr: int = e.magnet_rank()
				col.add_child(_wrapped("★ " + tr(s.name) + " %d/%d: " % [mr, s.ranks.size()] + tr(s.ranks[mr - 1]), 20, Color("ffd23f")))
			else:
				col.add_child(_wrapped("★ " + tr(s.name) + ": " + tr(s.desc), 20, Color("ffd23f")))
	# Resistances grow from getting the same ailment again and again.
	for id in Data.AILMENT_ORDER:
		if int(e.ail_count.get(id, 0)) <= 0:
			continue
		var rs: Dictionary = Data.RESISTS[id]
		var line := "🛡 " + tr(rs.name) + " %d/%d" % [e.resist_rank(id), Data.RESIST_AT.size()]
		if e.resist_rank(id) > 0:
			line += ": " + tr(rs.desc)
		if e.resist_left(id) > 0:
			line += "  (" + tr("next rank after %d more") % e.resist_left(id) + ")"
		col.add_child(_wrapped(line, 20, Color("9fe8c0")))
	col.add_child(_wrapped(tr("Habitat: down to %d m, water as cold as %d °C") % [int(e.max_depth_m()), int(ceil(e.min_temp()))], 20, Color(0.8, 0.92, 1.0)))
	_finish_row(col)
	_abilities(col)

## Owner 2026-12-19 ("when I got the crazy colour from the ultra rare spawn, I never saw where to click to turn it
## on"): the rare looks you unlocked, right here on your creature, as well as on the Landing's CREATURE slide.
func _finish_row(parent: Control) -> void:
	if finishes.is_empty():
		return
	parent.add_child(_label(tr("Rare looks"), 26, GOLD))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 2)
	parent.add_child(row)
	var items: Array = [["", "None"]]
	for f in Data.FINISHES:
		if finishes.has(f.id):
			items.append([f.id, f.name])
	for it in items:
		var b := Button.new()
		b.text = tr(it[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 52)
		b.add_theme_font_size_override("font_size", 21)
		_bare(b, GOLD, finish == it[0])
		b.pressed.connect(_on_finish.bind(it[0]))
		row.add_child(b)

func _on_finish(id: String) -> void:
	finish = id
	finish_picked.emit(id)
	sfx.emit("tick")
	_build()

## The ability loadout (owner 2026-10-29: cycling with a tap per button was uncomfortable): the four buttons in a
## row, tap one to select it, then tap an ability below to put it there. Every ability you own is listed.
func _abilities(parent: Control) -> void:
	parent.add_child(_label(tr("Abilities"), 26, GOLD))
	if _sel_slot < 0 or _sel_slot > 3 or not engine.slot_visible(_sel_slot):
		_sel_slot = 0
		for i in 4:
			if engine.slot_visible(i):
				_sel_slot = i
				break
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	for i in 4:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 18)
		if engine.slot_visible(i):
			var id: String = engine.slot_ids[i]
			b.text = "%d\n%s" % [i + 1, tr(Data.ABILITIES[id].name) if id != "" else "-"]
			b.pressed.connect(_select_slot.bind(i))
			# if i == _sel_slot: b.modulate = GOLD      # was: a gold box
			_bare(b, GOLD if i == _sel_slot else color, i == _sel_slot)
		else:
			_bare(b, color)
			b.disabled = true
			if i < 2:
				b.text = "%d\n%s" % [i + 1, tr("learn one first")]
			else:
				b.text = "%d\n%s" % [i + 1, tr("reach %s to unlock") % tr(EvEngine.STAGES[Data.SLOT_STAGE[i]][1])]
		row.add_child(b)
	var owned: Array = engine.owned_actives()
	if owned.is_empty():
		parent.add_child(_wrapped(tr("Learn an ability in the evolution tree to put it on a button."), 20, Color(0.8, 0.85, 0.9)))
		return
	parent.add_child(_wrapped(tr("Tap a button, then tap the ability to put on it:"), 20, Color(0.8, 0.85, 0.9)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	for id in owned:
		var c := Button.new()
		c.focus_mode = Control.FOCUS_NONE
		c.custom_minimum_size = Vector2(0, 64)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_theme_font_size_override("font_size", 19)
		var on: int = engine.slot_ids.find(id)
		c.text = tr(Data.ABILITIES[id].name) + (("   [%d]" % (on + 1)) if on >= 0 else "")
		var fits: bool = engine.slot_visible(_sel_slot) and (Data.SLOT_TYPE[_sel_slot] == "any" or Data.ABILITIES[id].kind == Data.SLOT_TYPE[_sel_slot])
		c.disabled = not fits
		# if on == _sel_slot: c.modulate = GOLD      # was: a gold box
		_bare(c, GOLD if on == _sel_slot else color, on == _sel_slot)
		c.pressed.connect(_assign.bind(id))
		grid.add_child(c)
	var cur: String = engine.slot_ids[_sel_slot] if engine.slot_visible(_sel_slot) else ""
	if cur != "":
		var node := Data.node_of(cur)
		parent.add_child(_wrapped(tr(Data.ABILITIES[cur].name) + ": " + tr(str(node.get("desc", ""))), 19, Color(0.85, 0.9, 0.8)))

func _select_slot(i: int) -> void:
	_sel_slot = i
	sfx.emit("tap")
	_build()

func _assign(id: String) -> void:
	engine.assign_slot(_sel_slot, id)
	sfx.emit("tap")
	_build()

func _stat(parent: Control, name: String, value: String, frac: float) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	var n := _label(name, 24)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(n)
	head.add_child(_label(value, 26, color.lerp(Color.WHITE, 0.4)))
	box.add_child(head)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(frac, 0.0, 1.0)
	box.add_child(bar)
	parent.add_child(box)

func _player_look(plan: String = "?") -> Dictionary:
	return {
		"move_rank": engine.move_rank, "sight_rank": engine.sight_rank, "eye_open": 1.0,
		"owned": engine.owned, "specials": engine.specials, "ailments": engine.ailments,
		"speed": 0.15, "voodoo": voodoo, "col2": col2, "col3": col3, "finish": finish,
		"plan": engine.plan() if plan == "?" else plan, "lvl": engine.level(),
	}

func _draw_portrait() -> void:
	if engine == null or _portrait == null:
		return
	var s := _portrait.size
	var r := minf(s.x, s.y) * 0.22
	Art.disc(_portrait, s / 2.0, r * 2.1, Color(color, 0.05))
	Art.draw_player(_portrait, s / 2.0 + Vector2(r * 0.6, 0), r, color, 0.0, _t, _player_look())

func _close_pressed() -> void:
	close()
	closed.emit()

# ---------- evolution tree ----------

func _build_tree() -> void:
	var view := get_viewport_rect().size
	var stacked: bool = view.x < view.y * 1.15
	var body: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_page.add_child(body)
	# the map, with the branch chips over its top edge and the zoom buttons in its corner
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.9
	# frame.add_theme_stylebox_override("panel", _box(Color(0.01, 0.03, 0.07, 0.55), Color(0.55, 0.85, 1.0, 0.2), 16, 0))
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())      # §19f: the map needs no frame
	body.add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	frame.add_child(stack)
	# the branch chips sit in their own row above the map (over it, they hid the top traits)
	var chip_pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		chip_pad.add_theme_constant_override("margin_" + side, 8)
	stack.add_child(chip_pad)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chip_pad.add_child(chips)
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(holder)
	_view = TreeView.new()
	_view.engine = engine
	_view.color = color
	_view.col2 = col2
	_view.col3 = col3
	_view.voodoo = voodoo
	_view.selected.connect(_on_node_selected)
	holder.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.selected_id = _sel
	for b in Data.BRANCH_ORDER:
		if b == "growth":
			continue
		var chip := _button(tr(Data.BRANCH[b].name), _on_chip.bind(b), 0.0, 52.0)
		chip.add_theme_font_size_override("font_size", 19)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.clip_text = true
		chips.add_child(chip)
		_chips[b] = chip
	var zooms := VBoxContainer.new()
	zooms.add_theme_constant_override("separation", 6)
	holder.add_child(zooms)
	zooms.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	zooms.offset_left = 8
	zooms.offset_bottom = -8
	zooms.offset_top = -8 - 64 * 3 - 12
	zooms.offset_right = 8 + 64
	for z in [["+", _view.zoom_by.bind(1.25, Vector2.INF)], ["−", _view.zoom_by.bind(0.8, Vector2.INF)], ["⤢", _view.fit]]:
		var zb := _button(z[0], z[1], 64.0, 64.0)
		zb.add_theme_font_size_override("font_size", 30)
		# _paint(zb, Color(0.03, 0.07, 0.13, 0.9), Color(0.55, 0.85, 1.0, 0.45), Color.WHITE, 32)      # was: three round boxes
		_bare(zb, color, false, 0.0)
		zooms.add_child(zb)
	# the panel beside it
	var side := PanelContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 1.0
	side.custom_minimum_size = Vector2(340, 0 if not stacked else 300)
	# side.add_theme_stylebox_override("panel", _box(Color(0.03, 0.07, 0.13, 0.92), Color(0.55, 0.85, 1.0, 0.28), 16, 14))
	var side_sb := StyleBoxFlat.new()      # §19f: no panel, a hairline between the map and the text
	side_sb.bg_color = Color(0, 0, 0, 0)
	side_sb.border_color = Color(0.55, 0.85, 1.0, 0.28)
	if stacked:
		side_sb.border_width_top = 1
	else:
		side_sb.border_width_left = 1
	side_sb.set_content_margin_all(14)
	side.add_theme_stylebox_override("panel", side_sb)
	body.add_child(side)
	var side_col := VBoxContainer.new()
	side_col.add_theme_constant_override("separation", 10)
	side.add_child(side_col)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_col.add_child(scroll)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	side_col.add_child(_actions)
	_panel = VBoxContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_theme_constant_override("separation", 10)
	scroll.add_child(_panel)
	_fill_panel()
	_view.call_deferred("reset_view", _sel)

func _on_chip(b: String) -> void:
	sfx.emit("tap")
	if _view:
		_view.focus_branch(b)

func _on_node_selected(id: String) -> void:
	_sel = id
	_confirm = ""
	sfx.emit("tap")
	_fill_panel()

## Tapping a trait in the "you can evolve" list: select it and glide the map to it.
func _pick(id: String) -> void:
	_sel = id
	_confirm = ""
	sfx.emit("tap")
	if _view:
		_view.selected_id = id
		_view.focus(id)
	_fill_panel()

func _needs_text(n: Dictionary) -> String:
	var parts: Array = []
	for r in n.req:
		if engine.node_hidden(r[0]):
			continue
		var rn: Dictionary = Data.node_of(r[0])
		parts.append(tr(rn.name) + (" ×%d" % int(r[1]) if int(r[1]) > 1 else ""))
	return ", ".join(parts)

## The next Growth trait you do not own ("" when your body has no size limit left).
func _next_growth() -> String:
	for id in GROWTH_IDS:
		if engine.rank_of(id) == 0:
			return id
	return ""

## Rebuilds the panel beside the map (after a tap or a purchase); the map keeps its place.
func _fill_panel() -> void:
	if _panel == null:
		return
	for box in [_panel, _actions]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	_trait_icon = null
	_refresh_purse()
	_refresh_chips()
	_growth_card()
	if _sel == "" or Data.node_of(_sel).is_empty():
		_overview()
	elif engine.node_state(_sel) == "locked":
		_locked_card(Data.node_of(_sel))
	else:
		_trait_card(Data.node_of(_sel))

## A green dot on the chip of every branch with a trait you can afford.
func _refresh_chips() -> void:
	for b in _chips:
		var can := false
		for n in Data.NODES:
			if n.branch == b and not engine.node_hidden(n.id) and engine.can_buy(n.id):
				can = true
				break
		var chip: Button = _chips[b]
		var bc: Color = Data.BRANCH[b].col
		# _paint(chip, Color(bc, 0.3) if can else Color(0.03, 0.07, 0.13, 0.9), Color(0.24, 1.0, 0.54) if can else Color(bc, 0.6), Color.WHITE, 26)
		# §19f: a branch is its name in its colour; a green line under it when it has a trait you can afford
		_bare(chip, Color(0.24, 1.0, 0.54) if can else bc, can, 4.0)
		for k in ["font_color", "font_focus_color"]:
			chip.add_theme_color_override(k, bc.lerp(Color.WHITE, 0.55 if can else 0.3))

## Growth: the eight "Growth size N" traits as one button (they are a straight chain, not a choice).
func _growth_card() -> void:
	var id := _next_growth()
	if id == "":
		return
	var cap: int = engine.size_cap()
	var full: bool = engine.level() >= cap and engine.xp_frac() >= 0.985      # the gold bar is stuck at the top
	var card := PanelContainer.new()
	# card.add_theme_stylebox_override("panel", _box(Color("ffd23a", 0.16 if full else 0.07), Color("ffd23a", 0.9 if full else 0.4), 12, 10))
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())      # §19f: only the button itself is a box
	_panel.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var line := tr("Your body can grow to size %d.") % cap
	if full:
		line = tr("You are full: your body cannot grow past size %d.") % cap
	if full or _sel == "":            # with a trait open, only the button: its card needs the room
		box.add_child(_wrapped(line, 19, Color("ffe9a8") if full else DIM))
	if id == Data.PLAN_GATE and engine.plan() == "":      # owner 2026-12-19: no growing past size 5 without a body plan
		box.add_child(_wrapped(tr("Choose a body plan first: your body needs a shape to grow past size 5."), 19, Color("ffb37a")))
	var cost: int = engine.cost_of(id)
	var b := _button("", _buy.bind(id), 0.0, 68.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 22)
	b.clip_text = true
	if engine.can_buy(id):
		b.text = "⬆  " + tr("Grow to size %d") % (cap + 1) + "   🧬 %d" % cost
		_paint(b, Color("ffc233"), Color("fff0b8"), Color(0.1, 0.07, 0.0))
	else:
		b.text = tr("Grow to size %d") % (cap + 1) + "   🧬 %d" % cost
		b.disabled = true
		_bare(b, Color("ffd23a"))      # not affordable yet: plain dim text, no box
	box.add_child(b)

## Nothing tapped: what the screen is for, and the traits you can afford right now (cheapest first).
func _overview() -> void:
	var can: Array = []
	for n in Data.NODES:
		if n.branch != "growth" and not engine.node_hidden(n.id) and engine.can_buy(n.id):
			can.append(n)
	can.sort_custom(func(a, b): return int(engine.cost_of(a.id)) < int(engine.cost_of(b.id)))
	if can.is_empty():
		_panel.add_child(_wrapped(tr("Nothing to evolve yet."), 26, GOLD))
		_panel.add_child(_wrapped(tr("Eat to fill the 🧬 bar: each full bar is 1 DNA. Tap any trait to see what it does and what it costs."), 20, DIM))
		return
	_panel.add_child(_wrapped(tr("You can evolve:"), 26, GOLD))
	for i in mini(can.size(), 5):
		var n: Dictionary = can[i]
		var b := _button("", _pick.bind(n.id), 0.0, 64.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = tr(n.name) + "   🧬 %d" % engine.cost_of(n.id)
		b.add_theme_font_size_override("font_size", 21)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# _paint(b, Color(Data.BRANCH[n.branch].col, 0.18), Color(0.24, 1.0, 0.54, 0.9), Color.WHITE)      # was: a box per trait
		# §19f: the trait's own icon and its name; tapping the row opens it
		_bare(b, (Data.BRANCH[n.branch].col as Color), false, 62.0)
		b.draw.connect(_draw_row_icon.bind(b, str(n.id)))
		_panel.add_child(b)
	if can.size() > 5:
		_panel.add_child(_wrapped(tr("...and %d more on the map (green rings).") % (can.size() - 5), 18, DIM))

func _draw_row_icon(b: Button, id: String) -> void:
	var n := Data.node_of(id)
	if n.is_empty():
		return
	var c := Vector2(32.0, b.size.y / 2.0)
	var bc: Color = Data.BRANCH[n.branch].col
	Art.disc(b, c, 24.0, Color(bc, 0.22))
	b.draw_set_transform(c, 0.0, Vector2.ONE)
	Icons.draw(b, id, Color.WHITE, 1.0)
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A "?" trait: what it is stays a secret, but what opens it does not.
func _locked_card(n: Dictionary) -> void:
	_panel.add_child(_wrapped("?  " + tr("Unknown trait"), 28, GOLD))
	_panel.add_child(_wrapped(tr(Data.BRANCH[n.branch].name), 19, (Data.BRANCH[n.branch].col as Color).lerp(Color.WHITE, 0.35)))
	var parts: Array = []
	var secret := false
	for r in n.req:
		if engine.node_hidden(r[0]):
			continue
		if engine.node_state(r[0]) == "locked":
			secret = true
			continue
		if engine.rank_of(r[0]) >= int(r[1]):
			continue
		var rn: Dictionary = Data.node_of(r[0])
		parts.append(tr(rn.name) + (" ×%d" % int(r[1]) if int(r[1]) > 1 else ""))
	if not parts.is_empty():
		_panel.add_child(_wrapped(tr("Evolve first: %s") % ", ".join(parts), 21, Color.WHITE))
	if secret or parts.is_empty():
		_panel.add_child(_wrapped(tr("It needs something you have not discovered yet."), 20, DIM))

func _trait_card(n: Dictionary) -> void:
	var state: String = engine.node_state(n.id)
	var rank: int = engine.rank_of(n.id)
	var bc: Color = Data.BRANCH[n.branch].col
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_panel.add_child(top)
	_trait_icon = Control.new()
	_trait_icon.custom_minimum_size = Vector2(92, 92)
	_trait_icon.draw.connect(_draw_trait_icon)
	top.add_child(_trait_icon)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	top.add_child(names)
	names.add_child(_wrapped(tr(n.name), 28, GOLD))
	var sub := tr(Data.BRANCH[n.branch].name)
	if int(n.max) > 1:
		sub += "  ·  " + tr("Points: %d/%d") % [rank, int(n.max)]
	names.add_child(_wrapped(sub, 19, bc.lerp(Color.WHITE, 0.35)))
	_panel.add_child(_wrapped(tr(n.desc), 21, Color.WHITE))
	if n.ability:
		_panel.add_child(_wrapped("⚡ " + tr("Active ability: it uses the power bar. More points make it cheaper, longer and stronger."), 18, Color("9ad8ff")))
	if n.has("excl"):
		var plan_id := str(n.id).trim_prefix("plan_")
		var sp: float = float(Data.PLAN_SPEED.get(plan_id, 1.0))
		var hp: float = float(Data.PLAN_HP.get(plan_id, 1.0))
		_panel.add_child(_wrapped(tr("Speed %s   ·   Health %s") % [_pct(sp), _pct(hp)], 20, Color("9fe8c0")))
		if state != "maxed" and state != "closed":
			_panel.add_child(_wrapped("⚠ " + tr("You can only ever have one body plan: choosing this one closes the others for the rest of the run."), 18, Color("ffb37a")))
	if not n.req.is_empty() and rank == 0:
		var needs := _needs_text(n)
		if needs != "":
			_panel.add_child(_wrapped(tr("Needs: %s") % needs, 18, DIM))
	var cost: int = engine.cost_of(n.id)
	var b := _button("", _buy_selected, 0.0, 84.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 26)
	b.clip_text = true
	var why := ""
	match state:
		"maxed":
			b.text = "✔  " + tr("Maxed")
			b.disabled = true
		"closed":
			b.text = tr("Closed")
			b.disabled = true
			why = tr("You chose another body plan.")
		"plan":
			b.text = tr("Evolve") + "   🧬 %d" % cost
			b.disabled = true
			why = tr("Pick a body plan first (at size 5).")
		"stage":
			b.text = tr("Evolve") + "   🧬 %d" % cost
			b.disabled = true
			if engine.level() < int(n.get("size", 0)):
				why = tr("Grow to size %d to evolve it.") % int(n.size)
			else:
				why = tr("Grow to %s to evolve it.") % tr(EvEngine.STAGES[int(n.stage)][1])
		_:
			if engine.can_buy(n.id):
				if _confirm == n.id:
					b.text = tr("Tap again: it is final")
					_paint(b, Color("ff9a3a"), Color("ffe0b8"), Color(0.1, 0.05, 0.0))
				else:
					b.text = (tr("Evolve") if rank == 0 else tr("Upgrade")) + "   🧬 %d" % cost
					_paint(b, GO, Color("b8ffd4"), Color(0.02, 0.08, 0.04))
			else:
				b.text = (tr("Evolve") if rank == 0 else tr("Upgrade")) + "   🧬 %d" % cost
				b.disabled = true
				why = tr("You need %d more DNA.") % maxi(cost - int(engine.dna), 0)
	if b.disabled:
		_bare(b, GOLD)      # §19f: nothing to press, so no box: the word alone
	if why != "":
		_actions.add_child(_wrapped(why, 19, Color("ffd479")))
	_actions.add_child(b)

func _pct(k: float) -> String:
	var d := int(round((k - 1.0) * 100.0))
	return ("+%d%%" % d) if d > 0 else ("%d%%" % d if d < 0 else "=")

## The big picture on the trait card: the trait's icon, or for a body plan your creature as that animal.
func _draw_trait_icon() -> void:
	if _trait_icon == null or _sel == "":
		return
	var n := Data.node_of(_sel)
	if n.is_empty():
		return
	var s := _trait_icon.size
	var c := s / 2.0
	var bc: Color = Data.BRANCH[n.branch].col
	Art.disc(_trait_icon, c, s.x * 0.5, Color(bc, 0.16))
	Art.arc(_trait_icon, c, s.x * 0.5 - 2.0, 0.0, TAU, 40, Color(bc, 0.9), 3.0, true)
	if n.has("excl"):
		Art.draw_player(_trait_icon, c, s.x * 0.24, color, 0.0, _t, _player_look(str(n.id).trim_prefix("plan_")))
	else:
		_trait_icon.draw_set_transform(c, 0.0, Vector2(2.1, 2.1))
		Icons.draw(_trait_icon, n.id, Color.WHITE, 1.0)
		_trait_icon.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _buy_selected() -> void:
	if _sel == "":
		return
	var n := Data.node_of(_sel)
	if n.has("excl") and engine.can_buy(_sel) and _confirm != _sel:
		_confirm = _sel            # a body plan is final: ask once more
		sfx.emit("tap")
		_fill_panel()
		return
	_buy(_sel)

func _buy(id: String) -> void:
	_confirm = ""
	if engine.buy(id):
		sfx.emit("powerup")
		if _view:
			_view.note_bought(id)
	else:
		sfx.emit("tap")
	_fill_panel()

func _home_pressed() -> void:
	home_pressed.emit()
