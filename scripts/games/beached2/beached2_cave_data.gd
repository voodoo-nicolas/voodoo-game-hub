extends RefCounted

## Beached (id beached2): the cave in the big rock, "Three Rooms" (owner 2027-01-01: "Build Three Rooms"). Places, doors,
## things, texts. No nodes: the engine, the world and the tests read it. The picture is beached2_cave.gd.
##
## Each room stands on its own, far west of the island on the same plane (island units, 60 = 1 m), so walking, camera and
## taps work as outside; going through a door puts her at the matching door of the next room (engine.cave_go).
##   "" the island  <->  "hall"  <->  "tide" (only while the tide is low)  <->  "glow"  <-> "hall" (a way back she finds)

const U := 60.0
const ROOMS := {
	"hall": {"c": Vector2(-18000, 0), "r": Vector2(7.5, 5.5), "high": 4.3, "en": "The Hall"},
	"tide": {"c": Vector2(-21000, 0), "r": Vector2(7.5, 5.5), "high": 4.0, "en": "The Tide Room"},
	"glow": {"c": Vector2(-24000, 0), "r": Vector2(6.5, 5.0), "high": 3.8, "en": "The Glow Room"},
}
const EDGE := 0.9            # how far from the wall she stays (m)
## The channel through the Tide Room: x from, x to (m from the middle), and the bridge's half width and middle (z).
const CHANNEL := Vector2(-4.5, -1.9)
const BRIDGE_Z := -0.5
const BRIDGE_W := 0.6
const CHANNEL_DEEP := 0.75
## The Tide Room is open while the tide stands below this (0 low .. 1 high): about 5 h 20 min of every 12 h 25 min.
const TIDE_OPEN := 0.4
## The quests that may have to wait for the sea: the clock races through that wait.
const TIDE_QUESTS := ["C06", "C07", "C08", "C09", "C10", "C11"]
const HATCH_H := 6.0         # hours from the fence round the nest to the hatchlings
const NEST_STICKS := 4
const QUEST_EXHIBITS := 3
## The bed of glowing moss: the best there is (energy an hour; the treehouse gives 26).
const MOSS_RATE := 30.0
const MOSS_SLEEP_H := 6.0    # the quest's own night

## Doors: room -> where it leads ("out" = the island) -> [the door, where she stands] (m from the room's middle).
const DOORS := {
	"hall": {"out": [Vector2(6.7, 0.8), Vector2(5.5, 0.8)], "tide": [Vector2(-6.6, 1.6), Vector2(-5.4, 1.5)], "glow": [Vector2(-6.1, -2.6), Vector2(-5.0, -1.9)]},
	"tide": {"hall": [Vector2(6.8, 0.5), Vector2(5.6, 0.5)], "glow": [Vector2(-6.8, -0.5), Vector2(-1.4, -0.5)]},
	"glow": {"tide": [Vector2(5.8, 0.5), Vector2(4.6, 0.5)], "hall": [Vector2(3.5, -3.9), Vector2(2.9, -2.8)]},
}

## Things to use: room, where it is, where she stands (m from the room's middle).
const THINGS := {
	"paintings": {"room": "hall", "pos": Vector2(-0.7, -4.9), "stand": Vector2(-0.7, -3.4), "en": "The paintings"},
	"shelves": {"room": "hall", "pos": Vector2(4.5, -3.5), "stand": Vector2(3.7, -2.5), "en": "The shelves"},
	"letters": {"room": "hall", "pos": Vector2(1.9, 1.9), "stand": Vector2(1.1, 1.3), "en": "The letter stone"},
	"pool_a": {"room": "tide", "pos": Vector2(0.9, -3.6), "stand": Vector2(0.9, -2.3), "en": "Tide pool"},
	"pool_b": {"room": "tide", "pos": Vector2(4.1, -2.7), "stand": Vector2(3.3, -1.7), "en": "Tide pool"},
	"pool_c": {"room": "tide", "pos": Vector2(0.3, 3.2), "stand": Vector2(0.5, 1.9), "en": "Tide pool"},
	"nest": {"room": "tide", "pos": Vector2(3.9, 2.6), "stand": Vector2(3.2, 1.6), "en": "The nest"},
	"desk": {"room": "glow", "pos": Vector2(-3.7, 1.7), "stand": Vector2(-2.8, 0.9), "en": "The desk"},
	"bath": {"room": "glow", "pos": Vector2(0.5, -2.9), "stand": Vector2(0.6, -1.3), "en": "The glowing pool"},
}
## What she walks round: thing -> radius (m).
const SOLID := {"shelves": 0.9, "letters": 0.65, "pool_a": 0.95, "pool_b": 0.95, "pool_c": 0.95, "nest": 0.95, "desk": 0.8, "bath": 1.45}
const POOLS := ["pool_a", "pool_b", "pool_c"]
## Built with 🔨 (recipes.json), drawn by beached2_cave.gd. cave_way stands outside, at the mouth.
const BUILT := ["cave_way", "cave_bridge", "moss_bed"]

const POOL_TABLE := [["shell", 30], ["sea_glass", 24], ["seaweed", 14], ["conch_shell", 14], ["salt", 8], ["pearl", 6], ["old_coin", 4]]

## The Tenant's notes, in the order the quests hand them out (reward "note"). The answer is in the fifth.
const NOTES := [
	"STOP KNOCKING. Some of us are trying to be alone. Signed, the Tenant.",
	"Oh good, a porch light. Now EVERYONE can find me. Wipe your feet.",
	"I see somebody put junk on my shelves. With labels. Two stars. The lighting is nice.",
	"You put a fence round the turtles. Fine. They may stay until the end of the month. What month is it?",
	"If you can read this, you found my room. Again. You always find it. You never remember. Look at the handwriting. Then look at your hand. There is ink on it.",
	"Dear me: thank you for visiting. Breakfast is coconut. It is always coconut. Love, me. P.S. You snore.",
]

## What is painted on the wall: each appears once `stat` is over 0 ("" = always; "#..." = worked out by the engine).
## `en` is what she says it shows ("%d" = the number).
const PAINTINGS := [
	{"id": "arrive", "stat": "", "en": "The day I washed up. I look taller here."},
	{"id": "fire", "stat": "ev:structure_built:campfire", "en": "Me, inventing fire. The sparks are accurate. So is the swearing."},
	{"id": "palm", "stat": "ev:tree_felled", "n": true, "en": "Me against the palms. Score so far: %d to nil."},
	{"id": "fish", "stat": "#catches", "n": true, "en": "Fish caught: %d. All of them drawn bigger than they were."},
	{"id": "sleep", "stat": "slept", "n": true, "en": "Me, asleep. %d times now. A body of work."},
	{"id": "roof", "stat": "ev:structure_built:frond_shelter", "en": "My shelter, with more right angles than it has."},
	{"id": "storm", "stat": "wx:storm", "en": "The storm. I come out of it very brave. I was under a blanket."},
	{"id": "garden", "stat": "harvests", "n": true, "en": "Harvests: %d. Somebody drew the potatoes smiling."},
	{"id": "animals", "stat": "animals_met", "n": true, "en": "Everyone I have met: %d. Nobody brought snacks."},
	{"id": "gary", "stat": "odd:gary", "en": "Gary. A perfect likeness."},
	{"id": "days", "stat": "#days", "n": true, "en": "Marks on the wall: %d. One for each day. I did not make them. Did I?"},
	{"id": "painter", "stat": "", "en": "Somebody painting a wall. On that wall, somebody is painting a wall. I need to lie down."},
]

## The shelves: what may go on the shelves, each with its label.
const EXHIBITS := [
	["shell", "Shell. Previous owner moved out. No forwarding address."],
	["coconut_shell", "Coconut. Died as it lived: falling."],
	["fish_bone", "Fish, from my minimalist period."],
	["driftwood", "Untitled (Stick). Artist: the sea."],
	["tin_can", "Ancient soup vessel. Circa last Tuesday."],
	["boot", "Left boot. The right one is on tour."],
	["bottle", "Postal service, before the cutbacks."],
	["sea_glass", "A bottle that learned to relax."],
	["conch_shell", "Hold it to your ear. It is also tired of the sea."],
	["old_coin", "Money. Worth exactly one coin here."],
	["pearl", "What an oyster does with irritation. I just complain."],
	["amber", "Tree sap, millions of years old. It also thought this was temporary."],
	["broken_compass", "Points at regret."],
	["radio_tube", "From a radio. Its last words were: bzzt."],
	["meteorite_shard", "A rock that travelled further than I ever did."],
	["golden_coconut", "Priceless. I checked. There are no shops."],
]

## What she says: first time in a room, and the odd moments.
const LINES := {
	"hall": "Hello? ...Somebody has been painting. Somebody has been painting ME.",
	"tide": "Low tide: the sea has stepped out. Let's be quick. It always comes back.",
	"glow": "Oh. Oh, WOW. It glows. Everything glows. Even I glow a bit.",
	"short": "There's a gap behind the moss. It comes out in the Hall. It was here the whole time. Naturally.",
	"flood": "The sea wants its room back. I'm in the Hall now. Damp, but dignified.",
	"nest": "Turtle eggs! Nobody steps on these. Especially not me.",
	"hatched": "They hatched! Six of them, and every one walked straight to the sea. I needed a map for that.",
	"desk": "That's... my handwriting.",
	"bath": ["Washed the salt off. I had forgotten what colour I am.", "Warm, glowing and free. Five stars. Would soak again.", "Tiny living lights in the water. I am bathing in somebody's disco."],
	"pool": ["Every tide leaves new things in here. It's like a shop, but honest.", "A shrimp cleaned my finger. It did not charge.", "Something in there winked at me."],
	"wait": "So the sea is busy. I'll just close my eyes until it leaves.",
}

# ================================================================ where things are

static func at(room: String, m: Vector2) -> Vector2:
	return ROOMS[room].c + m * U

## Which room an island-plane spot is in ("" = outside on the island).
static func room_of(p: Vector2) -> String:
	if p.x > -9000.0:
		return ""
	var best := "hall"
	for id in ROOMS:
		if absf(p.x - ROOMS[id].c.x) < absf(p.x - ROOMS[best].c.x):
			best = id
	return best

static func thing_pos(id: String) -> Vector2:
	return at(THINGS[id].room, THINGS[id].pos)

static func thing_stand(id: String) -> Vector2:
	return at(THINGS[id].room, THINGS[id].stand)

static func door_pos(room: String, to: String) -> Vector2:
	return at(room, DOORS[room][to][0])

static func door_stand(room: String, to: String) -> Vector2:
	if room == "tide" and to == "glow" and bridged:
		return at("tide", Vector2(-5.7, BRIDGE_Z))
	return at(room, DOORS[room][to][1])

## The door to take in `from` towards `to` ("" = the island, whose only door is the rock itself: "cave").
static func next_door(from: String, to: String, shortcut: bool) -> String:
	if from == to:
		return ""
	if from == "":
		return "cave"
	match from:
		"hall":
			if to == "":
				return "door:out"
			return "door:glow" if to == "glow" and shortcut else "door:tide"
		"tide":
			return "door:glow" if to == "glow" else "door:hall"
	return "door:tide" if to == "tide" or not shortcut else "door:hall"

## Where she stands after coming from `from` into `to`.
static func arrive(from: String, to: String, shortcut: bool) -> Vector2:
	var door := next_door(to, from, shortcut).get_slice(":", 1)
	if to == "tide" and door == "glow":      # she comes over the bridge, not through the water
		return at("tide", Vector2(-5.2, BRIDGE_Z))
	return door_stand(to, door)

# ================================================================ the ground inside (statics for World)

static var bridged := false      # the bridge stands (World.sync)

static func floor_h(p: Vector2) -> float:
	var room := room_of(p)
	var m: Vector2 = (p - ROOMS[room].c) / U
	var h := 0.05 * sin(m.x * 1.3 + 0.7) * sin(m.y * 1.1 - 0.4)
	if room == "tide":
		if bridged and absf(m.y - BRIDGE_Z) < BRIDGE_W + 0.1 and m.x > CHANNEL.x - 0.35 and m.x < CHANNEL.y + 0.35:
			return 0.17
		h -= CHANNEL_DEEP * smoothstep(CHANNEL.x - 0.3, CHANNEL.x + 0.5, m.x) * (1.0 - smoothstep(CHANNEL.y - 0.5, CHANNEL.y + 0.3, m.x))
	return h

## Where to head for on the way from `a` to `b`: across the channel she goes over the bridge, not through the water.
static func via(a: Vector2, b: Vector2) -> Vector2:
	if not bridged or room_of(a) != "tide" or room_of(b) != "tide":
		return b
	var m: Vector2 = (a - ROOMS.tide.c) / U
	var g: Vector2 = (b - ROOMS.tide.c) / U
	var sm := 1 if m.x > CHANNEL.y else (-1 if m.x < CHANNEL.x else 0)
	var sg := 1 if g.x > CHANNEL.y else (-1 if g.x < CHANNEL.x else 0)
	if sm == sg:
		return b
	var ends := {1: CHANNEL.y + 0.4, -1: CHANNEL.x - 0.4}
	var far := b if sg == 0 else at("tide", Vector2(ends[sg], BRIDGE_Z))
	if sm == 0:
		return far
	var near: float = ends[sm]
	if absf(m.y - BRIDGE_Z) < 0.25 and (m.x - near) * sm < 0.25:      # lined up with it
		return far
	return at("tide", Vector2(near, BRIDGE_Z))

static func walkable(p: Vector2) -> bool:
	var room := room_of(p)
	var m: Vector2 = (p - ROOMS[room].c) / U
	var r: Vector2 = ROOMS[room].r - Vector2(EDGE, EDGE)
	if (m / r).length() > 1.0:
		return false
	if room == "tide" and m.x < CHANNEL.y and m.x > CHANNEL.x:
		return bridged and absf(m.y - BRIDGE_Z) < BRIDGE_W
	return true

# ================================================================ texts

static func label(item: String) -> String:
	for e in EXHIBITS:
		if e[0] == item:
			return str(e[1])
	return ""
