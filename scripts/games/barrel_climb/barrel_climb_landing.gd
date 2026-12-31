extends RefCounted

## Barrel Climb's Landing: Corner Ghost (menu_styles.gd), with the owner's picture placed so that its
## painted title is always whole (owner 2026-12-30: "Fix the Landings"). An upright phone fills the screen
## with it, as before. A wide screen used to cut the painted title in half behind the written one: there
## the picture stands on the right with the whole title, King and climber, fading on its left into the
## same painting without a title (landing_bg.jpg), dimmed. The pictures themselves are never changed.

const MenuStyles = preload("res://scripts/games/barrel_climb/menu_styles.gd")

static func build(kit, home: Control) -> Control:
	var node := BarrelLanding.new(kit, "ghost")
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

static func options(kit, body: VBoxContainer) -> void:
	MenuStyles.options(kit, body)

class BarrelLanding extends MenuStyles.MenuLanding:
	const SCENE := "res://games/barrel_climb/landing_bg.jpg"
	const FADE := "shader_type canvas_item;\nvoid fragment() {\n\tCOLOR.a *= smoothstep(0.0, 0.14, UV.x);\n}\n"
	const PIC_W := 0.76          # the picture's width on a wide screen, as a share of the screen's height

	const KING_X := 0.53         # landing_bg.jpg: the King starts here (share of its width)

	var _behind: TextureRect
	var _fade: ShaderMaterial

	func _layout() -> void:
		_place_art()
		super()

	func _pic_w() -> float:
		return minf(size.y * PIC_W, size.x * 0.56)

	func _place_art() -> void:
		if art_rect == null or not is_inside_tree() or size.x < 40.0 or size.y < 40.0:
			return
		var wide := size.x > size.y * 1.1       # the same test as the rows' layout
		if _behind == null and wide and ResourceLoader.exists(SCENE):
			_behind = TextureRect.new()
			_behind.texture = load(SCENE)
			_behind.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_behind.stretch_mode = TextureRect.STRETCH_SCALE
			_behind.modulate = Color(0.42, 0.42, 0.5)
			_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_behind)
			move_child(_behind, art_rect.get_index())
			var sh := Shader.new()
			sh.code = FADE
			_fade = ShaderMaterial.new()
			_fade.shader = sh
		if _behind != null:
			_behind.visible = wide
			# from the painting's top: torches, clouds and the first barrel; its King is under the picture on the
			# right and its climber is off the bottom, so nobody shows twice
			var bs := Vector2(_behind.texture.get_size())
			_behind.position = Vector2.ZERO
			_behind.size = bs * maxf(size.y / bs.y, (size.x - _pic_w() * 0.86) / KING_X / bs.x)
		if not wide:
			art_rect.material = null
			art_rect.modulate.a = float(kit.cfg.get("landing_art_alpha", 0.45))
			art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			return
		var ts := Vector2(art_rect.texture.get_size())
		var w := _pic_w()
		art_rect.material = _fade
		art_rect.modulate.a = 1.0
		art_rect.stretch_mode = TextureRect.STRETCH_SCALE
		art_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		art_rect.position = Vector2(size.x - w, 0.0)
		art_rect.size = Vector2(w, w * ts.y / ts.x)
