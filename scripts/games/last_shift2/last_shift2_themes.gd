extends RefCounted

## Last Shift 3D: what the six kinds of place are made of and how they are lit (colours from the 2D game's
## last_shift_tiles.gd themes). high = metres to the ceiling; foot = the band along the bottom of the walls.

const THEMES := {
	"plant": {"floor": "concrete", "floor_c": Color("b9bcc2"), "wall": "blockwall", "wall_c": Color("a9b3bd"), "foot_c": Color("5c6670"), "trim": Color("e09a1a"), "ceil": "corrugated", "ceil_c": Color("6b727b"),
		"high": 4.6, "ambient": Color(0.44, 0.46, 0.52), "light": Color(0.95, 0.96, 1.0)},
	"locker": {"floor": "ceramic", "floor_c": Color("a8b3a4"), "wall": "walltile", "wall_c": Color("c2cec0"), "foot_c": Color("6f7d70"), "trim": Color("4f6b57"), "ceil": "ceiling", "ceil_c": Color("c9c9c2"),
		"high": 3.0, "ambient": Color(0.52, 0.55, 0.53), "light": Color(1.0, 0.97, 0.88)},
	"security": {"floor": "vinyl", "floor_c": Color("8f949e"), "wall": "drywall", "wall_c": Color("9aa5b6"), "foot_c": Color("4c5668"), "trim": Color("e09a1a"), "ceil": "ceiling", "ceil_c": Color("b4b8c0"),
		"high": 3.0, "ambient": Color(0.46, 0.5, 0.58), "light": Color(0.92, 0.95, 1.0)},
	"office": {"floor": "carpet", "floor_c": Color("8d86a6"), "wall": "drywall", "wall_c": Color("d6d3e0"), "foot_c": Color("8a8798"), "trim": Color("6a3fd6"), "ceil": "ceiling", "ceil_c": Color("d6d4d0"),
		"high": 3.0, "ambient": Color(0.55, 0.53, 0.6), "light": Color(1.0, 0.98, 0.92)},
	"lobby": {"floor": "stone", "floor_c": Color("c9c6d4"), "wall": "panels", "wall_c": Color("c4c0d4"), "foot_c": Color("6e6a80"), "trim": Color("6a3fd6"), "ceil": "ceiling", "ceil_c": Color("dcdad6"),
		"high": 4.2, "ambient": Color(0.56, 0.55, 0.62), "light": Color(1.0, 0.96, 0.88)},
	"lot": {"floor": "asphalt", "floor_c": Color("a7a9b0"), "wall": "facade", "wall_c": Color("c9c2b8"), "foot_c": Color("8a857d"), "trim": Color("6a3fd6"), "ceil": "", "ceil_c": Color.WHITE,
		"high": 8.0, "ambient": Color.WHITE, "light": Color.WHITE},
}

static func theme_of(theme: String) -> Dictionary:
	return THEMES.get(theme, THEMES.plant)
