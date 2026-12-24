extends RefCounted

## Ship, Captain, Crew: the shared S3 Rail List (menu_styles.gd), with one change of its own.
## In a wide window (a PC, a phone on its side) this game's ten rows ran off the bottom and Options
## and Hub were out of reach; the list then takes two columns. Everything else is the shared style.

const MenuStyles = preload("res://scripts/games/ship_captain_crew/menu_styles.gd")

static func build(kit, home: Control) -> Control:
	var node := RailLanding.new(kit, "rail")
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

static func options(kit, body: VBoxContainer) -> void:
	MenuStyles.options(kit, body)

class RailLanding extends MenuStyles.MenuLanding:
	func _init(p_kit, p_style: String) -> void:
		super(p_kit, p_style)

	func _lay_rail(W: float, H: float, wide: bool) -> void:
		super(W, H, wide)
		var pad := 22.0
		var top: float = sub_title.position.y + sub_title.get_combined_minimum_size().y + 12.0
		var room := H - top - pad
		var rows := _of(["resume", "quick", "main", "util", "hub"])
		if not wide or room >= rows.size() * 48.0:
			return
		var left := _of(["resume", "quick", "main"])
		var right := _of(["util", "hub"])
		var pitch := clampf(room / float(maxi(1, maxi(left.size(), right.size()))), 48.0, H * 0.105)
		var fs := int(clampf(pitch * 0.4, 16.0, 24.0))
		var rw := W * 0.21
		_rows(left, pad, top, rw, pitch, fs)
		_rows(right, pad + rw + 14.0, top, rw, pitch, fs)
