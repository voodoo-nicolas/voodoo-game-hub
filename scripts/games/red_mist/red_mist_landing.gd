extends RefCounted

## Red Mist's Landing: Brass Plaque (menu_styles.gd), kept off the title painted in the owner's picture
## (owner 2026-12-30: "Fix the Landings"). Wide: the menu stands in the dark part left of the bullet (it used to
## sit in the middle of the screen, its tagline over the painted letters). Upright (a narrow PC window; phones
## are locked sideways): the picture shows its whole title at the top and the menu starts under the bullet.

const MenuStyles = preload("res://scripts/games/red_mist/menu_styles.gd")

## Where things sit in the picture (landing.jpg, square), as fractions of its side.
const BULLET_LEFT := 0.16
const BULLET_BOTTOM := 0.69

static func build(kit, home: Control) -> Control:
	var node := RedMistLanding.new(kit, "brass")
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

static func options(kit, body: VBoxContainer) -> void:
	MenuStyles.options(kit, body)

## The picture's place on a screen of this size (red_mist_game.gd draws it there).
static func pic(s: Vector2) -> Rect2:
	return RedMistLanding.pic(s)

class RedMistLanding extends MenuStyles.MenuLanding:
	static func pic(s: Vector2) -> Rect2:
		if s.x > s.y:
			var side := minf(s.y * 1.05, s.x * 0.7)       # squarish screens: smaller, so the menu keeps its room
			return Rect2(s.x - side, (s.y - side) * 0.5, side, side)
		var w := minf(s.x * 1.4, s.y * 0.8)               # title and bullet whole, the dark sides cut
		return Rect2((s.x - w) * 0.5, 0.0, w, w)

	func _lay_brass(W: float, H: float, _wide: bool) -> void:
		var p: Rect2 = pic(Vector2(W, H))
		var up := W <= H
		var d := 0.0
		if up:   # upright: the same column in the room under the bullet
			d = clampf((p.size.y * BULLET_BOTTOM - 72.0 - H * 0.13) / 0.87, 0.0, H * 0.5)
		super(W if up else maxf(p.position.x + p.size.x * BULLET_LEFT, 400.0), H - d, false)   # false: rows as wide as the column allows
		if up:   # ← Hub stays in its corner
			for e in _of(["util"]):
				(e.btn as Button).position.y += d
			caption.position.y += d
		# the tagline and the rows as one block: a little lower on a wide screen, never on the icons (large text)
		var rows := _of(["resume", "quick", "main"])
		if not rows.is_empty() and not _of(["util"]).is_empty():
			var last: Button = rows[-1].btn
			var icons: Button = _of(["util"])[0].btn
			var lowest: float = icons.position.y - 6.0 - last.position.y - last.size.y
			var move: float = maxf(minf(d if up else H * 0.07, lowest), 60.0 - tagline.position.y)
			for e in rows:
				(e.btn as Button).position.y += move
			for c in [tagline, title]:
				(c as Control).position.y += move
			back.deco_rect.position.y += move
			back.deco_rect2.position.y += move
		_whole_logo(W, H)

	## The kit hides the drawing when its slot is small; this one is the whole background.
	func _whole_logo(W: float, H: float) -> void:
		if logo != null:
			_put_logo(Rect2(0, 0, W, H))
