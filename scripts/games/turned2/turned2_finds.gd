extends RefCounted

## Turned (3D): where the city keeps its things (docs/turned2/CITY_SCRIPT.md): the pages of "The Grey Lady", the moths, the tin
## soldiers, and the places of everybody who has an errand, so the map (turned2_map.gd) knows them from anywhere. Only numbers here;
## turned2_city.gd and turned2_errands.gd do the rest. Metres; y is the height the thing lies or stands at.

## Nine of the ten pages: [place, where, which way it lies]. (The last one is the stage manager's.)
const PAGES := {
	"stair": ["street", Vector3(-50.3, 0.01, 38.4), 1.3],
	"candle": ["street", Vector3(3.4, 0.14, 5.0), 0.5],
	"answer": ["street", Vector3(-24.4, 0.01, 22.75), -0.4],
	"household": ["street", Vector3(70.2, 0.14, 5.0), 2.9],
	"portrait": ["street", Vector3(98.9, 0.0, 13.3), 0.8],
	"steps": ["street", Vector3(105.3, 0.0, -18.1), -0.3],
	"locksmith": ["street", Vector3(-12.3, 0.01, 21.2), 1.9],
	"thirtieth": ["street", Vector3(38.7, 0.14, 13.5), 0.2],
	"door": ["harbor", Vector3(83.6, 0.0, -4.55), 2.2],
}
## The moths: [place, where she sits, which way her back looks, what she flies round (up from there)]. On a lamp post, on wood, on an apple.
const MOTHS := {
	"hawk": ["street", Vector3(107.9, 1.46, -11.9), Vector3(0.0, 0, -1.0), 1.75],
	"peppered": ["street", Vector3(43.0, 1.62, 3.75), Vector3(0, 0, -1.0), 1.60],
	"tiger": ["street", Vector3(11.0, 1.60, 3.75), Vector3(0, 0, -1.0), 1.62],
	"swallow": ["street", Vector3(49.6, 1.60, -3.75), Vector3(0, 0, 1.0), 1.62],
	"brass": ["street", Vector3(-46.0, 1.46, 15.0), Vector3(0, 0, 1.0), 1.75],
	"clothes": ["street", Vector3(-51.91, 1.40, 20.4), Vector3(1.0, 0, 0), 0.35],
	"silver_y": ["harbor", Vector3(44.0, 1.46, 3.2), Vector3(0, 0, -1.0), 1.75],
	"old_lady": ["street", Vector3(-20.95, 1.115, 17.14), Vector3(0, 1.0, 0), 0.45],
}
const POST := 0.062                    # a lamp post at that height
## The soldiers: [place, where he stands, which way he looks].
const SOLDIERS := {
	"sentry": ["street", Vector3(-6.8, 0.01, -1.62), 0.0],
	"deserter": ["street", Vector3(-6.95, 0.01, 34.10), -2.2],
	"bather": ["street", Vector3(-27.6, 1.062, 41.86), 0.2],
	"scholar": ["street", Vector3(-19.0, 0.772, 28.82), 0.1],
	"mountaineer": ["street", Vector3(-38.27, 0.545, 16.98), -1.2],
	"quartermaster": ["street", Vector3(-31.4, 0.772, 28.86), 2.9],
	"believer": ["street", Vector3(102.5, 0.152, -18.98), PI],
	"gardener": ["street", Vector3(22.0, 0.652, -4.985), 0.0],
	"sailor": ["harbor", Vector3(61.0, 0.652, 4.55), 0.3],
}
## Whoever has something for her, and what the errands lead to: [place, where].
const WHERE := {
	"grinder": ["street", Vector3(-45.1, 0, 31.0)], "flowers": ["street", Vector3(-38.05, 0, 31.25)], "tower_door": ["street", Vector3(-42.6, 0, 28.6)],
	"notice_board": ["street", Vector3(-19.0, 0, 13.5)], "mk_lamplighter": ["street", Vector3(-26.6, 0, 16.4)], "by_pump": ["street", Vector3(-36.4, 0, 17.6)],
	"grain_dealer": ["street", Vector3(-5.2, 0, 28.6)], "flour_boy": ["street", Vector3(-5.7, 0, 22.6)], "cabman": ["street", Vector3(-8.4, 0, 32.2)],
	"lamp_shops": ["street", Vector3(-28.4, 0, 15.9)], "lamp_cabs": ["street", Vector3(-7.4, 0, 34.0)], "lamp_quay": ["street", Vector3(-35.4, 0, 39.6)],
	"toymaker": ["street", Vector3(-27.6, 0, 13.15)], "photographer": ["street", Vector3(-18.8, 0, 35.4)], "manager": ["street", Vector3(-50.3, 0, 32.6)],
	"mourner": ["street", Vector3(117.6, 0, -15.0)], "watchman": ["street", Vector3(-21.9, 0, 39.3)], "stones": ["street", Vector3(116.0, 0, -17.2)],
	"crate_man": ["harbor", Vector3(9.6, 0, 0.6)],
	"plate_tower": ["street", Vector3(-27.0, 0, 35.2)], "plate_barge": ["street", Vector3(-38.4, 0, 40.9)], "plate_church": ["street", Vector3(112.0, 0, 4.0)],
}
## Which way those stand who are only there because of an errand.
const YAWS := {"toymaker": 0.0, "photographer": -PI * 0.5, "manager": PI * 0.5, "mourner": PI, "watchman": PI, "crate_man": -PI * 0.5}
## The stones with a picture instead of a name: x along the northern row of the churchyard.
const STONES := {"ship": 111.0, "anchor": 113.0, "lamb": 114.9, "column": 116.9, "hands": 120.7}
const ROW_Z := -18.3
## The crates on the quay, one of which ticks: where, how it is turned.
const CRATES := {
	"oranges": [Vector3(14.6, 0, -4.15), 0.10], "wool": [Vector3(24.6, 0, -3.95), -0.16], "pans": [Vector3(34.2, 0, 2.55), 0.22], "ticks": [Vector3(42.0, 0, -4.10), -0.08],
	"salt": [Vector3(51.8, 0, 2.60), 0.14],
}
const CRATE_LINES := {"oranges": "sQ10_6", "wool": "sQ10_7", "pans": "sQ10_8", "salt": "sQ10_9"}
## Where the camera is set up, and what has to be in the middle of the plate.
const PLATES := {
	"tower": {"at": "plate_tower", "aim": Vector3(-42.6, 8.6, 25.4), "fov": 46.0, "line": "sQ7_11"},
	"barge": {"at": "plate_barge", "aim": Vector3(-39.4, -0.35, 46.5), "fov": 40.0, "ahead": 0.68, "up": 1.66, "line": "sQ7_12"},
	"church": {"at": "plate_church", "aim": Vector3(104.6, 8.8, -20.5), "fov": 56.0, "line": "sQ7_13"},
}

static func soldier_ids() -> Array:
	return SOLDIERS.keys()
