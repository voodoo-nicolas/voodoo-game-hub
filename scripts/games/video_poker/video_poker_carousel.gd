extends RefCounted

## Poker menus, carousel standard (.claude/skills/menu-redesign/SKILL.md §10; map + plan in
## games/video_poker/MENU_MAP.md). Landing layout: MENU_STYLES S7 Diegetic Cinema (the room is
## the stage, one game at a time on it). The kit calls build(kit, home) (cfg "landing" +
## "landing_style"); this registers landing / variant / tables / stakes / format / friends /
## players with the kit's router; Records, Options, Pause and How to Play are the kit's own.
## Thread: the fanned hand (video_poker_menu.gd HandArt). It is the slide on the Landing, it
## flies up on the variant screen and stays at the top of every slide after it.
## Nothing here plays poker: every action calls the game's existing functions (_quick_game,
## _sit_cash, _start_tourney, _start_local, _ask_friends, _open_career...), so the table,
## rules, saves and online code are untouched.

const OldMenu = preload("res://scripts/games/video_poker/video_poker_menu.gd")
const Table = preload("res://scripts/games/video_poker/video_poker_table.gd")
const Look = preload("res://scripts/games/video_poker/video_poker_look.gd")
const Career = preload("res://scripts/games/video_poker/video_poker_career.gd")
const PokerFx = preload("res://scripts/games/video_poker/video_poker_fx.gd")

const INK := Color("07090c")
const FELT := Color("0f5a3a")
## The two slides after the eight games: their own hands.
const EXTRA := {"vp": [9, 10, 11, 12, 0], "training": [12, 38]}
const EXTRA_WORD := {"vp": "VIDEO POKER", "training": "TRAINING"}

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func gold() -> Color:
	return Look.c("gold")

## Kit cards (Records / Options / How to Play) in the room: the table art behind, gold caps.
static func card_look(overlay: Control, title: Label, nav: Button) -> void:
	overlay.color = INK
	var room := PokerFx.room(0.75)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(room)
	overlay.move_child(room, 0)
	var words := title.text.split(" ", false)
	if words.size() > 1 and words[0].length() <= 2:
		words.remove_at(0)
	title.text = " ".join(words).to_upper()
	# the title gets its own full-width row under ← (big enough to read: >= 8% of the height)
	var bar := title.get_parent()
	if bar is HBoxContainer and bar.get_parent() is VBoxContainer:
		var col: Node = bar.get_parent()
		bar.remove_child(title)
		col.add_child(title)
		col.move_child(title, bar.get_index() + 1)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", gold().lerp(Color.WHITE, 0.5))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 14)
	title.resized.connect(_fit_title.bind(title))
	var fan = OldMenu.HandArt.new()
	fan.cards = [0, 25]
	fan.small = true
	fan.name = "Thread"
	overlay.add_child(fan)
	fan.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fan.offset_left = -130
	fan.offset_right = -14
	fan.offset_top = 24
	fan.offset_bottom = 110
	nav.text = "←"
	nav.set_meta("glyph", true)
	nav.custom_minimum_size = Vector2(96, 96)
	nav.add_theme_font_size_override("font_size", 38)

static func _fit_title(title: Label) -> void:
	var font := title.get_theme_font("font")
	var fs := 64
	while fs > 28 and font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > title.size.x:
		fs -= 4
	if title.get_theme_font_size("font_size") != fs:
		title.add_theme_font_size_override("font_size", fs)

static func howto_steps(body: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var steps := [[[0, 12, 11], "BEST HAND", "Best five cards wins the chips."],
		[[0, 13], "YOUR TURN", "Fold, Call or Raise."], [[38, 25], "BLUFF", "Or make them all fold."]]
	for st in steps:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.custom_minimum_size.x = 1  # equal thirds, whatever the text says
		var pic = OldMenu.HandArt.new()
		pic.cards = st[0]
		pic.small = true
		pic.custom_minimum_size = Vector2(0, 120)  # small enough that a fan fits its column
		pic.clip_contents = true  # each fan stays in its own column
		box.add_child(pic)
		var l := Label.new()
		l.text = TranslationServer.translate(st[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 26)
		l.add_theme_color_override("font_color", gold().lerp(Color.WHITE, 0.5))
		l.clip_text = true
		l.resized.connect(func():  # one line inside its column
			var fs := 26
			while fs > 12 and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x - 8.0:
				fs -= 1
			l.add_theme_font_size_override("font_size", fs))
		box.add_child(l)
		var line := Label.new()
		line.text = TranslationServer.translate(st[2])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 22)
		box.add_child(line)
		row.add_child(box)

static func pause_look(title: Label) -> void:
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", gold().lerp(Color.WHITE, 0.5))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 16)


## A door / choice drawn as chips on felt: `n` stacks, taller each.
class ChipArt extends Control:
	var stacks := 1
	var tall := 4
	var trophy := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var cols := [Color("e8e4d8"), Color("c8323c"), Color("2f6fd0"), Color("2a9a54"), Color("222222"), Color("d8a92a")]
		var r := minf(size.x / (stacks * 2.6 + 0.4), size.y * 0.22)
		var h := r * 0.34
		var base := Vector2(size.x / 2.0 - (stacks - 1) * r * 1.3, size.y * 0.82)
		for s in stacks:
			var c: Color = cols[(s * 2 + 1) % cols.size()]
			var x := base.x + s * r * 2.6
			for k in tall + s * 3:
				var y := base.y - k * h
				var rect := Rect2(x - r, y - h, r * 2.0, h * 1.6)
				var sb := StyleBoxFlat.new()
				sb.bg_color = c.darkened(0.15 if k % 2 == 0 else 0.0)
				sb.border_color = Color(1, 1, 1, 0.55)
				sb.set_border_width_all(1)
				sb.set_corner_radius_all(int(h))
				draw_style_box(sb, rect)
		if trophy:
			var c := Vector2(size.x / 2.0, size.y * 0.3)
			var g := Look.c("gold")
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.6), c + Vector2(r, -r * 0.6), c + Vector2(r * 0.5, r * 0.5), c + Vector2(-r * 0.5, r * 0.5)]), g)
			draw_rect(Rect2(c + Vector2(-r * 0.12, r * 0.5), Vector2(r * 0.24, r * 0.6)), g)
			draw_rect(Rect2(c + Vector2(-r * 0.6, r * 1.1), Vector2(r * 1.2, r * 0.25)), g)

## The players stepper picture: N chairs round a small oval table.
class SeatsArt extends Control:
	var n := 2
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		var r := clampf(minf(size.x, size.y) * 0.09, 6.0, 22.0)  # seat size follows the picture
		var rx := maxf(size.x / 2.0 - r * 2.0 - 6.0, size.x * 0.2)  # seats stay inside the door
		var ry := maxf(minf(size.y * 0.26, size.y / 2.0 - r * 2.0 - 6.0), size.y * 0.12)
		var felt := StyleBoxFlat.new()
		felt.bg_color = FELT
		felt.border_color = Color("5a3418")
		felt.set_border_width_all(10)
		felt.set_corner_radius_all(int(ry))
		draw_style_box(felt, Rect2(c - Vector2(rx, ry), Vector2(rx, ry) * 2.0))
		for i in n:
			var a := TAU * i / n + PI / 2.0
			var p := c + Vector2(cos(a) * (rx + r), sin(a) * (ry + r))
			var seat := StyleBoxFlat.new()
			seat.bg_color = Look.c("gold")
			seat.set_corner_radius_all(int(r))
			draw_style_box(seat, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))


## LOCAL: one phone passed hand to hand; ONLINE: two phones linked by a wave.
class PicArt extends Control:
	var kind := "local"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _phone(r: Rect2) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("1b1f27")
		sb.border_color = Look.c("gold")
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(int(r.size.x * 0.18))
		draw_style_box(sb, r)
		draw_rect(Rect2(r.position + r.size * Vector2(0.14, 0.12), r.size * Vector2(0.72, 0.7)), FELT)
	func _draw() -> void:
		var w := minf(size.y * 0.8 * 0.52, size.x * 0.36)  # fits the door's width, not just its height
		var h := w / 0.52
		var c := size / 2.0
		if kind == "local":
			_phone(Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)))
			var y := c.y + h * 0.55
			draw_line(Vector2(c.x - w, y), Vector2(c.x + w, y), Look.c("gold"), 4)  # ⇄ passed around
			draw_line(Vector2(c.x + w, y), Vector2(c.x + w - 10, y - 8), Look.c("gold"), 4)
			draw_line(Vector2(c.x - w, y), Vector2(c.x - w + 10, y + 8), Look.c("gold"), 4)
		else:
			var ww := minf(w * 0.7, size.x * 0.24)
			var hh := ww / 0.52
			_phone(Rect2(Vector2(c.x - ww * 1.6, c.y - hh / 2.0), Vector2(ww, hh)))
			_phone(Rect2(Vector2(c.x + ww * 0.6, c.y - hh / 2.0), Vector2(ww, hh)))
			for k in 3:
				draw_arc(c, 6.0 + k * 9.0, -0.7, 0.7, 8, Look.c("gold"), 3)
				draw_arc(c, 6.0 + k * 9.0, PI - 0.7, PI + 0.7, 8, Look.c("gold"), 3)


class Menu extends Control:
	var kit
	var g
	var canvas: Control = null
	var room: Control
	var slides: Array = []      # variant ids + "vp", "training"
	var cur := 0
	var hand: Control           # the carousel's HandArt
	var hand_host: Control
	var word: Label
	var dots: Control
	var play_btn: Button
	var play_sub: Label
	var chips_pill: Label
	var screens := {}
	var v_hand_host: Control
	var v_word: Label
	var v_play: Button
	var v_play_sub: Label
	var v_career_sub: Label
	var stake_pick := 0
	var stake_btns: Array = []
	var fmt_pick := 0
	var fmt_btns: Array = []
	var players := 2
	var seats_art: SeatsArt
	var players_lbl: Label
	var friend_btns := {}
	var _drag_x := -1.0

	func _init(p_kit) -> void:
		kit = p_kit
		name = "PokerCarousel"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.name = "KitButtons"
		holder.visible = false
		add_child(holder)
		kit.resume_btn = Button.new()
		kit.quick_btn = Button.new()
		holder.add_child(kit.resume_btn)
		holder.add_child(kit.quick_btn)
		kit._split_modes()
		slides = Table.VARIANTS.duplicate() + ["vp", "training"]

	func _ready() -> void:
		g = kit.get_parent()
		room = PokerFx.room(0.45)
		canvas = kit.make_canvas(self)
		if canvas != null:
			canvas.add_layer(room, 0.5)
			canvas.set_camera("landing", Vector2(0.5, 0.5), 1.0)
			canvas.set_camera("variant", Vector2(0.5, 0.62), 1.35)    # dollies onto the felt
			canvas.set_camera("tables", Vector2(0.3, 0.6), 1.5)
			canvas.set_camera("stakes", Vector2(0.22, 0.66), 1.7)
			canvas.set_camera("format", Vector2(0.78, 0.66), 1.7)
			canvas.set_camera("friends", Vector2(0.7, 0.4), 1.45)
			canvas.set_camera("players", Vector2(0.8, 0.35), 1.7)
		else:
			add_child(room)
			room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for id in ["landing", "variant", "tables", "stakes", "format", "friends", "players"]:
			var c := Control.new()
			c.name = id
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(c)
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			screens[id] = c
		_build_landing()
		_build_variant()
		_build_tables()
		_build_stakes()
		_build_format()
		_build_friends()
		_build_players()
		# the thread: the chosen game's hand stays at the top of every slide after the Landing
		for id in ["tables", "stakes", "format", "friends", "players"]:
			var t := Control.new()
			t.name = "Thread"
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screens[id].add_child(t)
		kit.register_screen("landing", "landing", screens.landing, hand_host)
		kit.register_screen("variant", "modes", screens.variant, v_hand_host)
		kit.register_screen("tables", "setup", screens.tables, room)
		kit.register_screen("stakes", "setup", screens.stakes, room)
		kit.register_screen("format", "setup", screens.format, room)
		kit.register_screen("friends", "modes", screens.friends, room)
		kit.register_screen("players", "setup", screens.players, seats_art)
		var last := slides.find(str(g.prefs.variant)) if g and "prefs" in g else 0
		cur = maxi(0, last)
		_show_slide(0)
		resized.connect(_layout)
		call_deferred("_layout")

	func set_active(_on: bool) -> void:
		pass

	func refresh() -> void:
		if g == null or not ("prefs" in g):
			return
		var can_resume: bool = FileAccess.file_exists(str(kit.cfg.get("save_path", "")))
		play_btn.text = kit.tr("RESUME") if can_resume else kit.tr("PLAY")
		if can_resume:
			play_sub.text = str(kit.cfg.resume_text.call()).split(" · ")[0] if kit.cfg.has("resume_text") else ""
		else:
			play_sub.text = _quick_context(str(g.prefs.variant))
		chips_pill.text = "🪙 " + str(g.View._chips(g.chips)) if "View" in g else "🪙 " + str(g.chips)
		if str(g.get("menu_variant")) != "":
			_fill_variant(str(g.menu_variant))

	func _quick_context(v: String) -> String:
		var st: int = g._affordable_stakes()
		var name: String = kit.tr(Table.rules_for(v).short_title())
		return name + " · " + (kit.tr(g.STAKE_NAMES[st]) if st >= 0 else kit.tr("Cash"))

	# ---------- building blocks ----------

	func _keyword(parent: Control, text: String) -> Label:
		var l: Label = kit.label(text, 72, gold().lerp(Color.WHITE, 0.5), false, true)
		l.name = "Keyword"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 16)
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	func gold() -> Color:
		return Look.c("gold")

	## The doors in one row share one label size: the biggest that fits the narrowest door.
	static func _fit_row(door: Control) -> void:
		var row := door.get_parent()
		if row == null:
			return
		var fs := 30
		var words: Array = []
		for d in row.get_children():
			var w: Label = d.get_node_or_null("Word")
			if w == null or not d.visible:
				continue
			words.append(w)
			var font := w.get_theme_font("font")
			while fs > 12 and font.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w.size.x - 48.0:
				fs -= 1
		for w in words:
			if w.get_theme_font_size("font_size") != fs:
				w.add_theme_font_size_override("font_size", fs)

	## Biggest font size up to fs whose one-line text fits width w.
	static func _fit(l: Label, fs: int, w: float) -> void:
		var font := l.get_theme_font("font")
		while fs > 12 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 2
		l.add_theme_font_size_override("font_size", fs)

	func _pill(text: String, color: Color, fs: int, h: float, filled: bool) -> Button:
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, h)
		b.add_theme_font_size_override("font_size", fs)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = color if filled else Color(0, 0, 0, 0.55)
			if st == "pressed":
				sb.bg_color = color.darkened(0.25) if filled else Color(color, 0.3)
			if st == "disabled":
				sb.bg_color = Color(0.2, 0.2, 0.2, 0.6)
			sb.border_color = color.lightened(0.2)
			sb.set_border_width_all(0 if filled else 3)
			sb.set_corner_radius_all(int(h / 2.0))
			sb.shadow_color = Color(color, 0.4 if filled else 0.0)
			sb.shadow_size = 14
			sb.content_margin_left = 24
			sb.content_margin_right = 24
			b.add_theme_stylebox_override(st, sb)
		var fc := INK if filled else Color.WHITE
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, fc)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
		PokerFx.press(b)
		return b

	func _corner(parent: Control, glyph: String, cb: Callable) -> Button:
		var b := _pill(glyph, gold(), 38, 88, false)
		b.custom_minimum_size = Vector2(96, 96)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
			sb.content_margin_left = 0
			sb.content_margin_right = 0
			b.add_theme_stylebox_override(st, sb)
		_bare(b)
		b.pressed.connect(cb)
		b.name = "Corner"
		kit.role(b, "nav")
		parent.add_child(b)
		return b

	func _icon(glyph: String, cb: Callable) -> Button:
		var b := _pill(glyph, gold(), 38, 92, false)
		b.custom_minimum_size = Vector2(96, 96)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
			sb.content_margin_left = 0
			sb.content_margin_right = 0
			b.add_theme_stylebox_override(st, sb)
		_bare(b)
		b.pressed.connect(cb)
		kit.role(b, "icon")
		return b

	## STANDARDS §19f (audit 2026-12-24): no ring or frame round the small buttons and the doors, only PLAY / START
	## keep a shape. The glyph is bigger instead; `line` = the picked door, a green underline.
	func _bare(b: Button, fs: int = 50, line: bool = false) -> void:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb: StyleBox = StyleBoxEmpty.new()
			if line:
				sb = StyleBoxFlat.new()
				sb.bg_color = Color(0, 0, 0, 0)
				sb.border_color = Color("2bd46a")
				sb.border_width_bottom = 5
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_font_size_override("font_size", fs)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		b.add_theme_constant_override("outline_size", 10)

	## A big door: its picture on top, one word under it.
	func _door(word_text: String, art: Control, cb: Callable, sub: Label = null) -> Button:
		var b := _pill("", gold(), 30, 230, false)
		_bare(b, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kit.role(b, "choice")
		b.pressed.connect(cb)
		b.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_top = 10
		art.offset_bottom = -100
		var l: Label = kit.label(word_text, 30, Color.WHITE, false, true)
		l.clip_text = true  # else the label's own width props it wider than the door and nothing shrinks
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		b.add_child(l)
		l.name = "Word"
		l.resized.connect(func(): _fit_row(b))  # one line, every door in the row the same size (ES, text 1.4)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -96 if sub == null else -86  # up off the rounded bottom, where the ring is wider
		l.offset_bottom = -34 if sub != null else -40
		if sub != null:
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(sub)
			sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			sub.offset_top = -36
			sub.offset_bottom = -8
		return b

	func _hand(cards: Array) -> Control:
		var h = OldMenu.HandArt.new()
		h.cards = cards
		return h

	# ---------- Landing: title · PLAY · the game carousel · 🏆 ⚙ · ← ----------

	func _build_landing() -> void:
		var s: Control = screens.landing
		_corner(s, "←", Callable(kit, "_on_hub_pressed"))
		chips_pill = kit.label("", 26, gold().lerp(Color.WHITE, 0.3), false, true)
		chips_pill.name = "Chips"
		chips_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		chips_pill.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		chips_pill.add_theme_constant_override("outline_size", 8)
		s.add_child(chips_pill)
		_keyword(s, "POKER")
		# the carousel: one game at a time, swipe or ‹ ›; tap the hand to open it
		hand_host = Button.new()
		hand_host.name = "Slide"
		hand_host.flat = true
		hand_host.focus_mode = Control.FOCUS_NONE
		kit.role(hand_host, "primary")
		hand_host.pressed.connect(_open_slide)
		hand_host.gui_input.connect(_on_slide_input)
		s.add_child(hand_host)
		word = kit.label("", 54, Color.WHITE, false, true)
		word.name = "Word"
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		word.add_theme_constant_override("outline_size", 12)
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(word)
		for d in [["Prev", "‹", -1], ["Next", "›", 1]]:
			var b := _corner(s, d[1], _show_slide.bind(d[2]))
			b.name = d[0]
		dots = Dots.new()
		dots.name = "Dots"
		dots.menu = self
		s.add_child(dots)
		play_btn = _pill(kit.tr("PLAY"), Color("2bd46a"), 50, 140, true)
		play_btn.name = "Play"
		play_btn.add_theme_color_override("font_color", INK)
		kit.role(play_btn, "dominant")
		play_btn.pressed.connect(_on_play)
		kit.dress_play(play_btn)   # not the green pill (§9.8a)
		for st in ["normal", "hover", "pressed", "focus"]:
			var psb: StyleBox = play_btn.get_theme_stylebox(st).duplicate()
			psb.content_margin_bottom = 34
			play_btn.add_theme_stylebox_override(st, psb)
		play_sub = kit.label("", 24, Color.WHITE, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		play_btn.resized.connect(_centre_sub.bind(play_btn, play_sub), CONNECT_DEFERRED)
		s.add_child(play_btn)
		var icons := HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 24)
		icons.add_child(_icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(_icon("⚙", kit.go_screen.bind("options")))
		s.add_child(icons)
		s.set_meta("stagger", [hand_host, word, play_btn, icons])

	## The small line sits under the button's word, clear of the chip at its left end.
	func _centre_sub(b: Button, sub: Label) -> void:
		var sb := b.get_theme_stylebox("normal")
		sub.offset_left = sb.content_margin_left
		sub.offset_right = -sb.content_margin_right

	func _show_slide(step: int) -> void:
		cur = posmod(cur + step, slides.size())
		var id: String = slides[cur]
		if hand != null:
			hand.queue_free()
		hand = _hand(EXTRA.get(id, OldMenu.HANDS.get(id, [0, 25])))
		hand_host.add_child(hand)
		hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if step != 0:
			PokerFx.pop_in(hand, 0.0)
		word.text = kit.tr(EXTRA_WORD[id]) if EXTRA_WORD.has(id) else kit.tr(Table.rules_for(id).short_title()).to_upper()
		dots.queue_redraw()
		if g and "prefs" in g and Table.VARIANTS.has(id):
			g._pick_variant(id)
			play_sub.text = _quick_context(id) if not FileAccess.file_exists(str(kit.cfg.get("save_path", ""))) else play_sub.text

	func _on_slide_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag_x = e.position.x
			elif _drag_x >= 0.0:
				var dx: float = e.position.x - _drag_x
				_drag_x = -1.0
				if absf(dx) > 60.0:
					_show_slide(-1 if dx > 0 else 1)
					hand_host.set_meta("swiped", true)

	func _open_slide() -> void:
		if hand_host.get_meta("swiped", false):
			hand_host.set_meta("swiped", false)
			return
		var id: String = slides[cur]
		match id:
			"vp":
				kit.play_now(g._start_vp)
			"training":
				kit.hide_home()
				g._open_training()
			_:
				open_variant(id)

	func _on_play() -> void:
		if FileAccess.file_exists(str(kit.cfg.get("save_path", ""))):
			kit._on_resume()
		else:
			kit.play_now(g._quick_game)

	# ---------- VARIANT: the hand flies up; PLAY + Career / Tables / Friends ----------

	func open_variant(v: String) -> void:
		g._pick_variant(v)
		g.menu_variant = v
		g.mode = ""
		_fill_variant(v)
		kit.go_screen("variant")

	func _build_variant() -> void:
		var s: Control = screens.variant
		_corner(s, "←", kit.back_screen)
		v_word = _keyword(s, "")
		v_hand_host = Control.new()
		v_hand_host.name = "Hero"
		v_hand_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(v_hand_host)
		v_play = _pill(kit.tr("PLAY"), Color("2bd46a"), 46, 130, true)
		v_play.name = "Play"
		kit.role(v_play, "dominant")
		v_play.pressed.connect(func(): kit.play_now(g._quick_game))
		kit.dress_play(v_play)   # not the green pill (§9.8a)
		for st in ["normal", "hover", "pressed", "focus"]:
			var psb: StyleBox = v_play.get_theme_stylebox(st).duplicate()
			psb.content_margin_bottom = 34
			v_play.add_theme_stylebox_override(st, psb)
		v_play_sub = kit.label("", 24, Color.WHITE, false, true)
		v_play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v_play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_play.add_child(v_play_sub)
		v_play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		v_play_sub.offset_top = -40
		v_play_sub.offset_bottom = -8
		v_play.resized.connect(_centre_sub.bind(v_play, v_play_sub), CONNECT_DEFERRED)
		s.add_child(v_play)
		var row := HBoxContainer.new()
		row.name = "Doors"
		row.add_theme_constant_override("separation", 14)
		s.add_child(row)
		var career := ChipArt.new()
		career.stacks = 1
		career.tall = 6
		career.trophy = true
		v_career_sub = kit.label("", 22, gold(), false, true)
		row.add_child(_door(kit.tr("CAREER"), career, _open_career, v_career_sub))
		var tables := ChipArt.new()
		tables.stacks = 3
		row.add_child(_door(kit.tr("TABLES"), tables, kit.go_screen.bind("tables")))
		var fr := SeatsArt.new()
		fr.n = 4
		row.add_child(_door(kit.tr("FRIENDS"), fr, kit.go_screen.bind("friends")))
		s.set_meta("stagger", [v_hand_host, v_play, row])

	func _fill_variant(v: String) -> void:
		v_word.text = kit.tr(Table.rules_for(v).short_title()).to_upper()
		if v_word.size.x > 0.0:
			_fit(v_word, int(minf(size.y * 0.085, 96.0)), v_word.size.x)
		else:
			call_deferred("_layout")
		for c in v_hand_host.get_children():
			c.queue_free()
		var h := _hand(OldMenu.HANDS.get(v, [0, 25]))
		v_hand_host.add_child(h)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v_play_sub.text = _cash_context(v)
		var stars: int = Career.ladder_stars(v, g.profile.d.career)
		v_career_sub.text = "★ %d/%d" % [stars, Career.ladder(v).size() * 3]

	func _cash_context(v: String) -> String:
		var st: int = g._affordable_stakes()
		if st < 0:
			return kit.tr("Not enough chips")
		return kit.tr("Cash · %s · %d rivals") % [kit.tr(g.STAKE_NAMES[st]), int(g.prefs.opps)]

	func _open_career() -> void:
		g._open_career()

	# ---------- TABLES: cash or tournament, then one more slide ----------

	func _build_tables() -> void:
		var s: Control = screens.tables
		_corner(s, "←", kit.back_screen)
		_keyword(s, kit.tr("TABLES"))
		var row := HBoxContainer.new()
		row.name = "Doors"
		row.add_theme_constant_override("separation", 16)
		s.add_child(row)
		var cash := ChipArt.new()
		cash.stacks = 3
		cash.tall = 5
		row.add_child(_door(kit.tr("CASH"), cash, kit.go_screen.bind("stakes")))
		var tour := ChipArt.new()
		tour.stacks = 1
		tour.tall = 3
		tour.trophy = true
		row.add_child(_door(kit.tr("TOURNAMENT"), tour, kit.go_screen.bind("format")))
		s.set_meta("stagger", [row])

	func _build_stakes() -> void:
		var s: Control = screens.stakes
		_corner(s, "←", kit.back_screen)
		_keyword(s, kit.tr("STAKES"))
		var row := HBoxContainer.new()
		row.name = "Doors"
		row.add_theme_constant_override("separation", 14)
		s.add_child(row)
		for i in 3:
			var art := ChipArt.new()
			art.stacks = i + 1
			art.tall = 2 + i * 2
			var sub: Label = kit.label("", 20, Color.WHITE, false, true)
			var b := _door(kit.tr(["LOW", "MID", "HIGH"][i]), art, _pick_stake.bind(i), sub)
			b.set_meta("sub", sub)
			row.add_child(b)
			stake_btns.append(b)
		var start := _start_button(_start_cash)
		s.add_child(start)
		s.set_meta("stagger", [row, start])

	func _start_button(cb: Callable) -> Button:
		var b := _pill(kit.tr("START"), Color("2bd46a"), 46, 120, true)
		b.name = "Start"
		kit.role(b, "dominant")
		kit.dress_play(b)   # not the green pill (§9.8a)
		b.pressed.connect(cb)
		return b

	func _pick_stake(i: int) -> void:
		stake_pick = i
		for k in stake_btns.size():
			_mark(stake_btns[k], k == i)

	func _mark(b: Button, on: bool) -> void:
		_bare(b, 30, on)

	func _start_cash() -> void:
		g.prefs.stakes = stake_pick
		g._save_chips()
		kit.play_now(g._sit_cash)

	func _build_format() -> void:
		var s: Control = screens.format
		_corner(s, "←", kit.back_screen)
		_keyword(s, kit.tr("FORMAT"))
		var row := HBoxContainer.new()
		row.name = "Doors"
		row.add_theme_constant_override("separation", 14)
		s.add_child(row)
		var words := ["CLASSIC", "SIT & GO", "HEADS-UP"]
		for i in 3:
			var art: Control
			if i == 0:
				art = ChipArt.new()  # the classic tournament: a trophy on the chips
				art.set("stacks", 1)
				art.set("tall", 5)
				art.set("trophy", true)
			else:
				art = SeatsArt.new()
				art.set("n", [4, 6, 2][i])
			var b := _door(kit.tr(words[i]), art, _pick_fmt.bind(i))
			row.add_child(b)
			fmt_btns.append(b)
		var start := _start_button(_start_tourney)
		s.add_child(start)
		s.set_meta("stagger", [row, start])

	func _pick_fmt(i: int) -> void:
		fmt_pick = i
		for k in fmt_btns.size():
			_mark(fmt_btns[k], k == i)

	func _start_tourney() -> void:
		# what _set_tfmt does, without reopening the old sheet
		g.prefs.tfmt = fmt_pick
		var f: Array = g.FORMATS[fmt_pick]
		if int(f[2]) > 0:
			g.prefs.opps = int(f[2])
		g.prefs.tstack = int(f[3])
		g.prefs.tspeed = int(f[4])
		g._save_chips()
		kit.play_now(g._start_tourney)

	# ---------- FRIENDS: same phone · friends table · online ----------

	func _build_friends() -> void:
		var s: Control = screens.friends
		_corner(s, "←", kit.back_screen)
		_keyword(s, kit.tr("FRIENDS"))
		var row := HBoxContainer.new()
		row.name = "Doors"
		row.add_theme_constant_override("separation", 14)
		s.add_child(row)
		var specs := [["local", "LOCAL", 2], ["table", "TABLE", 5], ["online", "ONLINE", 2]]
		for sp in specs:
			var art: Control
			if sp[0] == "table":
				art = SeatsArt.new()
				art.set("n", sp[2])
			else:
				art = PicArt.new()
				art.set("kind", sp[0])
			var b := _door(kit.tr(sp[1]), art, _friend.bind(sp[0]))
			row.add_child(b)
			friend_btns[sp[0]] = b
		s.set_meta("stagger", [row])

	func _friend(key: String) -> void:
		match key:
			"local":
				kit.go_screen("players")
			"table":
				if g.table_net:
					g._ask_friends()
			"online":
				if g.online:
					g.online.open_lobby()

	func _build_players() -> void:
		var s: Control = screens.players
		_corner(s, "←", kit.back_screen)
		_keyword(s, kit.tr("PLAYERS"))
		seats_art = SeatsArt.new()
		seats_art.name = "Seats"
		s.add_child(seats_art)
		var row := HBoxContainer.new()
		row.name = "Stepper"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 30)
		s.add_child(row)
		var minus := _corner(row, "−", _step_players.bind(-1))
		kit.role(minus, "choice")
		players_lbl = kit.label("2", 72, Color.WHITE, false, true)
		row.add_child(players_lbl)
		var plus := _corner(row, "+", _step_players.bind(1))
		kit.role(plus, "choice")
		var start := _start_button(_start_local)
		s.add_child(start)
		s.set_meta("stagger", [seats_art, row, start])

	func _step_players(d: int) -> void:
		players = clampi(players + d, 2, 6)
		players_lbl.text = str(players)
		seats_art.n = players
		seats_art.queue_redraw()

	func _start_local() -> void:
		g.prefs.players = players
		g._save_chips()
		kit.play_now(g._start_local)

	## Screens that show live numbers refresh when they open.
	## The kit's Skull Mode badge: on the Landing it joins the 🏆 ⚙ row (never over PLAY); hidden on the other slides.
	func _badge() -> Control:
		for c in get_parent().get_children():
			if c is Control and "top_text" in c:
				return c
		return null

	func _place_badge() -> void:
		var b := _badge()
		if b == null:
			return
		b.visible = kit.current_screen() in ["", "landing"]
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.scale = Vector2(0.6, 0.6)
		b.position = Vector2(size.x - 130.0 * 0.6 - 16.0, 28.0)  # top-right corner, opposite ← Hub

	func on_screen(id: String) -> void:
		_place_badge()
		var th: Control = screens[id].get_node_or_null("Thread") if screens.has(id) else null
		if th != null:
			for c in th.get_children():
				c.queue_free()
			var h := _hand(OldMenu.HANDS.get(str(g.prefs.variant), [0, 25]))
			th.add_child(h)
			h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		match id:
			"variant":
				if v_word.text == "":
					_fill_variant(str(g.prefs.variant))
			"stakes":
				for i in 3:
					var s: Array = g.STAKES[i]
					(stake_btns[i].get_meta("sub") as Label).text = "%s/%s" % [g.View._chips(s[0]), g.View._chips(s[1])]
					stake_btns[i].disabled = g.chips < int(s[2] * g.MIN_BUYIN)
				_pick_stake(clampi(int(g.prefs.stakes), 0, 2))
			"format":
				_pick_fmt(clampi(int(g.prefs.tfmt), 0, 2))
			"friends":
				friend_btns.table.visible = g.table_net != null
				friend_btns.online.visible = g.online != null
			"players":
				players = clampi(int(g.prefs.players), 2, 6)
				_step_players(0)

	# ---------- layout (ratios, safe area; portrait column, landscape split) ----------

	func _layout() -> void:
		var s := size
		if s.x <= 0.0:
			return
		var land := s.x > s.y
		var pad := 24.0
		var top := 40.0
		var kh := minf(s.y * 0.085, 96.0)
		for id in screens:
			var scr: Control = screens[id]
			for c in scr.get_children():
				if c.name == "Corner":
					c.position = Vector2(pad, top)
				elif c.name == "Keyword":
					c.position = Vector2(pad + 108, top - 6)
					c.size = Vector2(s.x - (pad + 108) * 2.0 + 60.0, kh * 1.3)  # the right side is free: no chip pill beside it
					_fit(c, int(kh), c.size.x)
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var L: Control = screens.landing
		chips_pill.position = Vector2((s.x - 306) / 2.0, top + kh * 1.3)  # under the title, never beside it
		chips_pill.size = Vector2(306, 50)
		var hh := s.y * (0.34 if not land else 0.5)
		hand_host.position = Vector2(s.x * 0.29, s.y * 0.15)  # clear of the ‹ › arrows
		hand_host.size = Vector2(s.x * 0.42, hh * 0.85)
		word.position = Vector2(pad, s.y * 0.15 + hh)
		word.size = Vector2(s.x - pad * 2.0, 70)
		# ‹ › sit either side of the dots, never on the fan
		for k in ["Prev", "Next"]:
			var ab: Control = L.get_node(k)
			ab.custom_minimum_size = Vector2(96, 96)  # 48 dp tap target (MENU008)
			ab.size = Vector2(96, 96)
		L.get_node("Prev").position = Vector2(maxf(pad, s.x / 2.0 - 140.0 - 96.0), s.y * 0.15 + hh + 74 + 12 - 48)
		L.get_node("Next").position = Vector2(minf(s.x - pad - 96.0, s.x / 2.0 + 140.0), s.y * 0.15 + hh + 74 + 12 - 48)
		dots.position = Vector2(0, s.y * 0.15 + hh + 74)
		dots.size = Vector2(s.x, 24)
		play_btn.size = Vector2(colw, 140)
		play_btn.position = Vector2(cx, s.y * (0.68 if not land else 0.6))
		var ic: Control = L.get_node("Icons")
		ic.size = Vector2(s.x, 92)
		ic.position = Vector2(0, play_btn.position.y + 160)
		if land:   # a sideways window: the hand on the left, the game's name, PLAY and the icons on the right
			var rx := s.x * 0.5
			var rw := minf(s.x * 0.44, 620.0)
			var wy := maxf(s.y * 0.2, top + kh * 1.3)
			hand_host.position = Vector2(s.x * 0.08, s.y * 0.3)
			hand_host.size = Vector2(s.x * 0.38, s.y * 0.6)
			chips_pill.position = Vector2(s.x * 0.27 - 153.0, wy)
			word.position = Vector2(rx, wy)
			word.size = Vector2(rw, 70)
			dots.position = Vector2(rx, wy + 78)
			dots.size = Vector2(rw, 24)
			L.get_node("Prev").position = Vector2(rx + rw / 2.0 - 236.0, wy + 42)
			L.get_node("Next").position = Vector2(rx + rw / 2.0 + 140.0, wy + 42)
			play_btn.size = Vector2(rw, 140)
			play_btn.position = Vector2(rx, wy + 134)
			ic.size = Vector2(rw, 92)
			ic.position = Vector2(rx, wy + 134 + 150)
		# variant
		v_hand_host.position = Vector2(s.x * 0.15, s.y * 0.13)
		v_hand_host.size = Vector2(s.x * 0.7, s.y * 0.26)
		if land:   # clear of the title
			v_hand_host.position.y = s.y * 0.18
			v_hand_host.size.y = s.y * 0.23
		v_play.size = Vector2(colw, 130)
		v_play.position = Vector2(cx, s.y * 0.42)
		var vd: Control = screens.variant.get_node("Doors")
		vd.size = Vector2(colw, 190)
		for b in vd.get_children():
			b.custom_minimum_size.y = 180
		vd.position = Vector2(cx, s.y * 0.42 + 160)
		for id in ["tables", "stakes", "format", "friends"]:
			var d: Control = screens[id].get_node("Doors")
			d.size = Vector2(colw, s.y * 0.3)
			d.position = Vector2(cx, s.y * 0.28)
			for b in d.get_children():
				b.custom_minimum_size.y = s.y * 0.3
			var st = screens[id].get_node_or_null("Start")
			if st:
				st.size = Vector2(colw, 120)
				st.position = Vector2(cx, maxf(s.y * 0.66, s.y * 0.92 - 120.0))  # low enough that grown doors (text 1.4) never reach it
		for id in ["tables", "stakes", "format", "friends", "players"]:
			var th: Control = screens[id].get_node("Thread")
			th.position = Vector2(s.x * 0.3, s.y * 0.12)
			th.size = Vector2(s.x * 0.4, s.y * 0.12)
			if land:   # beside the rows: under the title it covered it
				th.position = Vector2(pad, s.y * 0.3)
				th.size = Vector2(maxf(cx - pad * 2.0, 60.0), s.y * 0.3)
		seats_art.position = Vector2(cx, s.y * 0.26)
		seats_art.size = Vector2(colw, s.y * 0.22)
		var stp: Control = screens.players.get_node("Stepper")
		stp.size = Vector2(s.x, 110)
		stp.position = Vector2(0, s.y * 0.5)
		_place_badge()
		var ps: Control = screens.players.get_node("Start")
		ps.size = Vector2(colw, 120)
		ps.position = Vector2(cx, s.y * 0.68)


class Dots extends Control:
	var menu
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if menu == null:
			return
		var n: int = menu.slides.size()
		var gap := 26.0
		var x0 := size.x / 2.0 - (n - 1) * gap / 2.0
		for i in n:
			var on: bool = i == menu.cur
			draw_rect(Rect2(Vector2(x0 + i * gap - (7 if on else 4), size.y / 2.0 - (7 if on else 4)), Vector2(14 if on else 8, 14 if on else 8)),
				Look.c("gold") if on else Color(1, 1, 1, 0.4))
