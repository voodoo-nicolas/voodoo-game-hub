extends RefCounted

## Beached's own Landing (owner, 2026-11-20: "something sleeker; only resume, new, options and back to hub;
## the rest under options"). Plugged into the Landing kit as cfg "landing": "beached" + "landing_style": this
## script (the kit's styled-Landing hook, docs/claude/landing-styles.md). The art fills the screen; four quiet
## glass buttons sit low on the left. How to Play, 🏆, 🏅 and 📊 move into ⚙ Options (`options`), so every
## STANDARDS Landing item stays reachable, one tap deeper.

static func build(kit, home: Control) -> Control:
	if str(kit.cfg.get("landing", "")) != "beached":
		return null
	var node := BeachedLanding.new(kit)
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

## Inside ⚙ Options: the Landing's other buttons, as a short list.
static func options(kit, body: VBoxContainer) -> void:
	body.add_child(kit._section(kit.tr("More")))
	var rows: Array = [[kit.tr("❓ How to Play"), Callable(kit, "_show_overlay").bind(null, "info")]]
	# Dec-2026 audit: one 🏆 Records screen (leaderboard · achievements · stats tabs) when the kit has it
	if kit.cfg.get("records", false) and kit.has_method("show_records"):
		rows.append([kit.tr("🏆 Records"), Callable(kit, "show_records").bind(-1)])
	else:
		if kit._board_key() != "none":
			rows.append([kit.tr("🏆 Leaderboard"), Callable(kit, "_show_leaderboard")])
		if kit.info and kit.info.has_method("achievement_rows"):
			rows.append([kit.tr("🏅 Achievements"), Callable(kit, "_show_achievements")])
		rows.append([kit.tr("📊 Statistics"), Callable(kit, "_show_stats")])
	for r in rows:
		var b: Button = kit.neon_button(str(r[0]), kit.BUTTON, 26, 66)
		if kit.has_method("plain_button"):      # §19f: bare words, no box
			kit.plain_button(b, Color.WHITE)
		b.pressed.connect(r[1])
		body.add_child(b)

class BeachedLanding extends Control:
	const ART := "res://games/beached2/art/landing_logo.webp"
	const GLASS := Color(0.03, 0.06, 0.1, 0.62)
	const EDGE := Color(1, 1, 1, 0.16)
	const SAND := Color("ffd98a")
	const GREEN := Color("2bff88")

	var kit
	var _art: TextureRect
	var _sea: ColorRect          # under the picture when the screen is taller than the part of it that is shown
	var _seam: TextureRect       # blends the picture's lower edge into `_sea`
	const SEA := Color8(41, 115, 131)      # the picture's own bottom row
	const TITLE_W := 0.44        # the painted title spans the middle 34 % of the picture; with a margin
	var _col: VBoxContainer
	var _resume: Button

	func _init(k) -> void:
		kit = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# the kit's refresh() sets these; hidden stand-ins, as the shared menu styles do
		kit.resume_btn = _dummy()
		kit.quick_btn = _dummy()
		kit._split_modes()

	func _dummy() -> Button:
		var b := Button.new()
		b.visible = false
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		return b

	func _ready() -> void:
		clip_contents = true
		_sea = ColorRect.new()
		_sea.color = SEA
		_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sea)
		_sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art = TextureRect.new()
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# _art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		# Dec-2026 audit (§3.9, §9.1): filling the screen from the middle cut the painted "Beached" at both
		# ends on a phone and along its top on a wide PC window. The picture is now placed by `_layout`:
		# anchored to the top, never narrower than its title, the sea carried on underneath. Never cropped
		# or changed itself.
		_art.stretch_mode = TextureRect.STRETCH_SCALE
		if ResourceLoader.exists(ART):
			_art.texture = load(ART)
		add_child(_art)
		_seam = TextureRect.new()
		_seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sg := Gradient.new()
		sg.set_color(0, Color(SEA, 0.0))
		sg.set_color(1, SEA)
		var sgt := GradientTexture2D.new()
		sgt.gradient = sg
		sgt.fill_from = Vector2(0, 0)
		sgt.fill_to = Vector2(0, 1)
		_seam.texture = sgt
		_seam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_seam.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(_seam)
		# a soft dark band on the left so the buttons read over any part of the art
		var shade := TextureRect.new()
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.55))
		g.set_color(1, Color(0, 0, 0, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_to = Vector2(1, 0)
		shade.texture = gt
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(shade)
		shade.anchor_bottom = 1.0
		shade.anchor_right = 0.45
		_col = VBoxContainer.new()
		_col.add_theme_constant_override("separation", 12)
		add_child(_col)
		_resume = _button("▶  " + kit.tr("Resume"), GREEN, Callable(kit, "_on_resume"))
		var modes: Array = kit.cfg.get("modes", [])      # read from cfg: the kit sorts its _solo list after building the style
		if not modes.is_empty():
			_button("🏝  " + kit.tr("New island"), SAND, Callable(kit, "_on_mode").bind(modes[0]))
		# §19f (max 3 boxes; Resume + New island keep theirs): Options and Hub are bare words
		_bare(_button("⚙  " + kit.tr("Options"), Color.WHITE, Callable(kit, "_show_options")))
		_bare(_button("←  " + kit.tr("Hub"), Color(1, 1, 1, 0.85), Callable(kit, "_on_hub_pressed")))
		resized.connect(_layout)
		refresh()

	func _button(text: String, color: Color, action: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 28)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, color)
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = GLASS.lightened(0.12) if state in ["hover", "pressed"] else GLASS
			sb.border_color = color if state in ["hover", "pressed"] else EDGE
			sb.set_border_width_all(2)
			sb.border_width_left = 4
			sb.set_corner_radius_all(14)
			sb.content_margin_left = 22
			sb.content_margin_right = 22
			b.add_theme_stylebox_override(state, sb)
		b.custom_minimum_size = Vector2(320, 64)
		b.pressed.connect(action)
		_col.add_child(b)
		return b

	func _bare(b: Button) -> void:
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxEmpty.new()
			sb.content_margin_left = 26
			sb.content_margin_right = 22
			b.add_theme_stylebox_override(state, sb)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_hover_color", SAND)
		b.add_theme_color_override("font_pressed_color", SAND)
		b.custom_minimum_size = Vector2(320, 52)

	func _place_art() -> void:
		if _art == null or _art.texture == null:
			return
		var vs := size
		var ts: Vector2 = _art.texture.get_size()
		var k := maxf(vs.x / ts.x, vs.y / ts.y)             # fills the screen...
		k = minf(k, vs.x / (ts.x * TITLE_W))                # ...but never zoomed in past the painted title
		var ps := ts * k
		_art.position = Vector2((vs.x - ps.x) / 2.0, 0.0)   # top edge on the top edge: the title band is whole
		_art.size = ps
		var gap := vs.y - ps.y
		_seam.visible = gap > 1.0
		_seam.position = Vector2(0, ps.y - ps.y * 0.16)
		_seam.size = Vector2(vs.x, ps.y * 0.16 + 2.0)
		_sea.visible = gap > 1.0
		_sea.offset_top = maxf(ps.y, 0.0) if gap > 1.0 else 0.0

	func _layout() -> void:
		_place_art()
		var vs := size
		var w := clampf(vs.x * 0.32, 280.0, 420.0)
		_col.custom_minimum_size.x = w
		_col.reset_size()
		var h := _col.get_combined_minimum_size().y
		var safe := Vector2(36, 28)
		_col.position = Vector2(safe.x + 24.0, vs.y - h - safe.y - vs.y * 0.08)
		_col.size = Vector2(w, h)

	# ----- the kit's hooks -----

	func refresh() -> void:
		if _resume == null:
			return          # called before the node is in the tree; _ready() refreshes
		_resume.visible = kit.resume_btn.visible
		_layout()

	func set_active(_on: bool) -> void:
		pass
