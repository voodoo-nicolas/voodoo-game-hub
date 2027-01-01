extends RefCounted

## Turned (3D): which script builds which place. The game (turned2_world.gd) and the tools (reach, ways, light) all ask here.

const Town = preload("res://scripts/games/turned2/turned2_town.gd")
const Works = preload("res://scripts/games/turned2/turned2_works.gd")
const Hill = preload("res://scripts/games/turned2/turned2_hill.gd")
const Rail = preload("res://scripts/games/turned2/turned2_rail.gd")
const Rooms = preload("res://scripts/games/turned2/turned2_rooms.gd")
const Act2 = preload("res://scripts/games/turned2/turned2_act2_rooms.gd")
const Act3 = preload("res://scripts/games/turned2/turned2_act3_rooms.gd")
const Act4 = preload("res://scripts/games/turned2/turned2_act4_rooms.gd")
const Shelters = preload("res://scripts/games/turned2/turned2_shelter_rooms.gd")
const Sewer = preload("res://scripts/games/turned2/turned2_sewer.gd")

const OF := {
	"street": Town, "harbor": Town, "night_road": Town, "works": Works, "hill": Hill, "rail": Rail,
	"house": Rooms, "bar": Rooms, "cigar_shop": Rooms, "bakery": Rooms, "priest_house": Act2, "greenhouse": Act2, "apothecary": Act3, "church": Act3,
	"library": Act4, "institute": Act4, "sanatorium": Act4, "mill": Act4, "hunter_home": Act4, "vampires": Act4, "research": Act4, "devotees": Act4,
	"home_a": Act4, "home_b": Act4, "home_c": Act4,
	"sewer": Sewer, "crypt": Shelters, "shut_house": Shelters, "sleeper": Shelters, "loft": Shelters,
}
## The quarters of the city: one piece of ground, each a place of its own, joined by covered ways (turned2_tunnels.gd).
const CITY := ["street", "works", "hill", "rail"]
## Where people are to be met out of doors.
const TOWN := ["street", "works", "hill", "rail", "harbor", "sewer"]
const OUTDOOR := ["street", "works", "hill", "rail", "harbor", "night_road", "sewer"]      # as big as a quarter: one at a time, planned beside the game

static func planner(id: String) -> Object:
	return OF.get(id, Rooms).new()
