extends RefCounted

## Stonewater's places (2026-12-16, third round; owner: "Undiscovered locations shouldn't be displayed as map markers.
## Discovering a location adds its marker. Some locations are revealed through exploration, quests or other
## discoveries. The player can place a custom marker. The map can contain LOTS of discovered locations." and the list:
## abandoned dens, hunting grounds, carcasses, territorial boundaries, freshwater springs, hidden caves, migration
## routes, rival packs, human hunting camps, rare plants, landmarks, secret collectibles; aim 49-60 major places,
## 100-150 minor, 40-60 animal territories / hunting grounds / fish / food spots, 100-150 collectibles, 30 special
## encounters, 30 hidden secrets).
##
## Pure data, headless-testable. `generate(terrain, map_d)` lays them out over the built land from the map's seed (the
## same land always gets the same places, so saved ids stay right), each where it belongs: flat dry ground, kinds by
## land (snow plants in the north, caribou on the steppe), spread out by best-candidate sampling. It returns the new
## places and the herds, fish, finds, old kills, berry bushes, scent posts and rivals that come with them; the engine
## adds those after the map's own (old ids keep their numbers).
##
## Tiers: "major", "minor", "ground" (territories, hunting grounds, fish and food), "find" (collectibles: the engine's
## finds, not in the place list), "encounter", "secret". `hidden`: never shown by a view (only walking there, or for a
## secret its encounter). `view`: reaching it shows every not-hidden place within that many px on the map.

const LANDMARKS := ["Broken Fang", "The Old Watcher", "Three Sisters", "Split Rock", "Moon Stone", "Raven's Perch",
	"Giant's Table", "The Grey Lady", "Thunder Rock", "Elder Pine", "Antler Arch", "Whispering Stones"]
const LOOKOUTS := ["Hawk Knoll", "Wind Ledge", "Cloud Rock", "Sun Ledge", "Owl Hill", "Far Knoll", "Lookout Rock"]
const OLD_DENS := ["Hollow Den", "Mossy Den", "Fallen Den", "Silent Den", "Root Den", "Stone Den", "Fern Den"]
const CAVES := ["Echo Cave", "Bat Cave", "Dripping Cave", "Bone Cave", "Crystal Cave"]
const RIVAL_DENS := ["Blackfur Den", "Ashclaw Den"]
const CAMPS := ["Trappers' Camp", "Burnt Camp", "Old Hunting Camp"]
const SPRINGS := ["Cold Spring", "Clear Spring", "Hidden Spring", "Mossy Spring", "Stony Spring", "Birch Spring", "Deep Spring", "Singing Spring"]
## Rare plants by land (eaten: health back; they grow again at dawn).
const PLANTS := {"valley": ["Wolfsbane", "Bloodroot", "Moonflower"], "west": ["Fire Lily", "Bloodroot", "Wolfsbane"],
	"north": ["Frostcap", "Snow Lily"], "east": ["Silverleaf", "Steppe Sage"], "south": ["Ghost Orchid", "Starmoss", "Moonflower"],
	"shore": ["Sea Holly", "Samphire", "Sea Lavender"], "isles": ["Sea Pink", "Scurvy Grass", "Roseroot"]}
const GROUND_NAMES := {"deer": "Deer Grounds", "elk": "Elk Grounds", "bison": "Bison Grounds", "horse": "Wild Horse Grounds",
	"caribou": "Caribou Grounds", "muskox": "Musk Ox Grounds", "boar": "Boar Grounds", "rabbit": "Rabbit Warren",
	"hare": "Hare Warren", "grouse": "Grouse Heath", "moose": "Moose Marsh", "seal": "Seal Beach", "crab": "Crab Flats",
	"goat": "Goat Crags", "walrus": "Walrus Rocks", "puffin": "Puffin Burrows"}   # the Far Isles, 2026-12-29
## Migration routes: [name, species, land, herd size]. A big herd lives on each.
const MIGRATIONS := [["Caribou Crossing", "caribou", "east", 6], ["Bison Trail", "bison", "east", 5], ["Elk Run", "elk", "north", 5],
	["Horse Run", "horse", "south", 4]]
## Collectibles: names per kind (the 3D model is the kind's: wolf_pack_world._find_model).
const FIND_NAMES := {"antler": ["Shed Antler", "Elk Antler", "Stag Antler", "Old Antler"],
	"skull": ["Fox Skull", "Badger Skull", "Ram Skull", "Old Skull"],
	"feather": ["Eagle Feather", "Owl Feather", "Raven Feather", "Jay Feather"],
	"bone": ["Old Bone", "Jaw Bone", "Rib Bone", "Thigh Bone"],
	# 2026-12-28 (owner: "make more collectibles"): six more kinds. Shells and sea glass lie on the shore only.
	"shell": ["Whelk Shell", "Scallop Shell", "Moon Shell", "Cockle Shell"],
	"glass": ["Green Sea Glass", "Blue Sea Glass", "White Sea Glass", "Brown Sea Glass"],
	"relic": ["Old Coin", "Brass Button", "Rusty Horseshoe", "Fish Hook", "Tin Whistle", "Glass Marble"],
	"tooth": ["Boar Tusk", "Wolf Fang", "Bear Tooth", "Elk Tooth"],
	"amber": ["Amber Drop", "Honey Amber", "Dark Amber", "Clear Amber"],
	"crystal": ["Rock Crystal", "Smoky Quartz", "Rose Quartz", "Moon Crystal"],
	# 2026-12-29 (owner: "make more items"): three more kinds, out on the Far Isles.
	"pearl": ["Sea Pearl", "Grey Pearl", "Pink Pearl", "Seed Pearl"],
	"coin": ["Silver Coin", "Copper Coin", "Old Penny", "Worn Shilling"],
	"bottle": ["Corked Bottle", "Blue Bottle", "Old Bottle", "Green Bottle"]}
## The Far Isles' own places (2026-12-29), laid out last of all (see Gen.run).
const FAR_LANDMARKS := ["The Sleeping Giant", "Storm Cairn", "The Bone Arch"]
const FAR_LOOKOUTS := ["Gannet Head", "Wind Seat"]
# const FAR_SPRINGS := ["Hermit's Well", "Rain Pool"]
# (the Hermit's Isle is full with the Hermitage: the well goes to the next turf, so it is named for the beacon's keepers)
const FAR_SPRINGS := ["Keeper's Well", "Rain Pool"]
## The Saltwind Shore's own places (2026-12-28). They are laid out in a pass of their own, after everything else, so
## the older lands' places stay exactly where they were (see Gen.run).
const SHORE_LANDMARKS := ["The Whale's Ribs", "The Salt Stone", "Gull Rock"]
const SHORE_LOOKOUTS := ["Dune Top", "Tern Knoll"]
const SHORE_SPRINGS := ["Sweetwater Spring", "Reed Spring", "Dune Spring"]

## The 30 special encounters, each [name, what happens]; encounter i shows secret i on the map.
## (34 since 2026-12-28: the last four are the shore's. OLD_MEETS = how many the first lay-out places.)
const OLD_MEETS := 30
const ENCOUNTERS := [
	["The Lone Elder", "An old grey wolf lies in the shade. He watches you a long time, then tells of a pool that holds the moon."],
	["A Fawn Alone", "A fawn calls for a mother who will not come. Upwind you smell a hollow full of old bones."],
	["The Raven's Gift", "A raven drops something shiny at your paws, laughs, and flies off toward an old stump."],
	["The Snared Fox", "A fox is caught in a wire snare. You bite the wire through. It runs, and leaves its hidden den to you."],
	["The Eagle's Kill", "An eagle tears at a hare on a rock. It shrieks at you, then lifts away toward its nest."],
	["The Hermit Bear", "An old bear, too slow to chase you, sniffs the air and turns away. Its winter cave is close."],
	["The Lost Pup", "A pup from another pack whimpers in the grass. You lead it to its mother's tracks. She nods, once."],
	["The Singing Ice", "Ice on the stream groans and sings. The sound runs uphill, to a frozen fall."],
	["The Old Trap", "A rusty trap, sprung long ago, still holds a wolf's paw bone. Someone buried the rest nearby."],
	["Two Stags Fighting", "Two stags lock antlers and roar. When they part, one limps off toward a hidden glade."],
	["The White Hare", "A pure white hare sits still, looks at you, and is gone. Its tracks lead to a ring of mushrooms."],
	["The Badger's Warning", "A badger hisses from its sett. Under its tunnels lies an older one: a wolf's."],
	["The Drowned Cart", "A cart lies on its side in the reeds. Spilled grain leads off to a forgotten store."],
	["The Storm Oak", "Lightning split this oak in two. Bees hum in the crack, and the hum leads on."],
	["The Howling Stones", "The wind howls through these stones like a pack. Far off, another set answers."],
	["The Runaway Dog", "A farm dog has run away. It wags at you, unsure. It came from a shed hidden in the woods."],
	["The Salmon Leap", "Fish leap up the falls again and again. Upstream is a pool where the big ones rest."],
	["The Moth Cloud", "A cloud of moths rises from a dead tree and drifts away toward a glow in the dark."],
	["The Lost Calf", "A bison calf has lost its herd. Its mother's bellow comes from a hidden gully."],
	["The Sleeping Bones", "A wolf's bones, curled as if asleep, nose toward the mountain. Toward something."],
	["The Smell of Smoke", "The wind carries smoke, iron and old fear. It comes from a ruin."],
	["The Grouse Dance", "Grouse dance in a clearing, puffing and drumming. A hidden spring keeps the grass green here."],
	["The Hawk and the Snake", "A hawk drops a snake on the rocks. Beneath them, a crack in the hill breathes cold air."],
	["The Bear Cubs", "Two bear cubs tumble in the berries. Their mother is close: back away. They know a bramble no one else does."],
	["The Shepherd's Bell", "A lost bell lies in the grass, ringing in the wind. A shepherd's old hut is near."],
	["The Northern Lights", "Green fire ripples over the peaks. Under it one ledge shines brighter than the snow."],
	["The Otter Slide", "Otters slide down the bank into the river, again and again. Their home is downstream."],
	["The Resting Herd", "A whole herd sleeps in a ring, calves inside. They came from a meadow you have never seen."],
	["The Melting Bank", "A great tusk sticks out of a melting bank. Something huge lies under the ice."],
	["The Worn Stones", "Paw prints worn into the stone: a path wolves used before there were roads."],
	# 2026-12-28: the shore's four.
	["The Otters at Play", "Two otters slide down the wet bank into the creek. One looks back at you, then at a hole under the bank."],
	["The Shore Raven", "A raven picks along the tide line, takes something bright, and flies inland, low and heavy."],
	["The Grey Wolf on the Dune", "A thin grey wolf stands on the dune and watches the sea. You blink, and it is gone. Its tracks climb higher."],
	["The Fisher's Dog", "An old dog waits by the water for a boat that does not come. It walks you along the sand, and lies down."],
]
## The 30 hidden secrets, each [name, what you find]; secret i is shown on the map by encounter i (or found by chance).
const SECRETS := [
	["The Moon Pool", "Still water that holds the moon even by day. The pack's oldest stories began here."],
	["Bone Hollow", "Many winters lie here, picked clean. Every wolf of Stonewater came here once."],
	["The Raven's Hoard", "Bottle caps, a ring, a little bell: the raven's treasure, hidden in a hollow stump."],
	["The Fox's Hollow", "A dry den under roots, lined with fur. The fox will not be back."],
	["The Eagle's Eyrie", "A nest of sticks as wide as a wolf is long. The whole valley lies below."],
	["The Hermit's Cave", "The bear's cave smells of honey and sleep. Its walls are scratched with years of claws."],
	["The Pups' Hideaway", "A dip under a fallen tree where pups of many packs have hidden from storms."],
	["The Frozen Harp", "A waterfall caught in ice, hanging like strings. The wind plays it."],
	["The Trapper's Grave", "A cairn of stones with a wolf's skull on top. Someone was sorry."],
	["Stag Glade", "A sunny glade where stags rest their wounds. The grass is flattened in rings."],
	["The Fairy Ring", "Mushrooms in a perfect circle. The air inside is very quiet."],
	["The First Den", "The oldest den in Stonewater. Your ancestors' scent is still in the stone."],
	["The Grain Store", "A sunken store of grain, forgotten. Mice everywhere: a feast for a patient wolf."],
	["The Honey Tree", "A hollow trunk dripping with old honey. The bees are slow with the cold."],
	["The Answering Stones", "A second ring of stones, facing the first. When the wind blows, they talk."],
	["The Poachers' Shed", "A shed of planks, wire and bad smells. Nobody has come here in a long time."],
	["The Kingfish Pool", "A deep, quiet pool. The biggest fish of the river rest here."],
	["The Glowing Hollow", "Fungus glows green on every log. The night is bright here."],
	["The Hidden Gully", "A narrow gully, sheltered from every wind. The herds calve here."],
	["The Wolf Stone", "A rock carved by the wind into a wolf's head. Wolves have marked it for a thousand years."],
	["The Burnt Cabin", "Black beams and a chimney standing alone. The fire was long ago."],
	["The Warm Spring", "Water that never freezes, warm as breath. The snow melts round it all winter."],
	["The Breathing Crack", "Cold air sighs out of the hill. Somewhere far below, water runs."],
	["The Secret Bramble", "The sweetest berries in Stonewater, behind a wall of thorns."],
	["The Shepherd's Hut", "A stone hut with a fallen roof. A crook leans by the door."],
	["The Crystal Ledge", "Ice crystals as long as a leg grow from the rock. They ring when you pass."],
	["The Otter Holt", "A holt in the roots of the bank, full of fish bones and otter smell."],
	["The Sleeping Meadow", "A deep meadow ringed by hills. Every herd in Stonewater rests here once."],
	["The Ice Giant", "A mammoth frozen in the bank, older than every story. Not even the elders have seen this."],
	["The Ancient Way", "The old wolf path, stone worn smooth by paws. It runs all the way round Stonewater."],
	# 2026-12-28: the shore's four.
	["The Otters' Larder", "Under a cut bank the otters keep their catch on a flat stone. They share with no one. Almost no one."],
	["The Wrecker's Hoard", "Bits of ships, sorted by a careful beak: rope, brass, blue glass. A treasure with no use at all."],
	["The Sea Wolf's Rest", "A wolf's bones, high on the dune, nose to the water. It came as far as land goes, and stayed."],
	["The Keeper's Bench", "A bench of driftwood faces the sea. Somebody sat here every evening, for a very long time."],
]

## Which land a point is in: north / east / south / west by the map's regions (stretched), else the home valley.
static func land_of(p: Vector2, map_d: Dictionary) -> String:
	for rg in map_d.get("regions", []):
		if (rg.rect as Rect2).has_point(p):
			return str(rg.id)
	return "valley"

## The places of a built land, kept with it: the same map always gets the same ones (wolf_pack_prep.gd makes them ahead).
## A copy each time, as a game marks what it has found on them.
static func ready_for(t, map_d: Dictionary) -> Dictionary:
	var key: int = map_d.hash()
	if t.places_for != key or t.places_made.is_empty():
		var made := generate(t, map_d)
		if t.halt:
			return made                    # cut short: nobody wants it
		t.places_made = made
		t.places_for = key
	return (t.places_made as Dictionary).duplicate(true)

static func generate(t, map_d: Dictionary) -> Dictionary:
	var g := Gen.new()
	g.t = t
	g.map_d = map_d
	g.run()
	return g.out

class Gen:
	var t
	var map_d: Dictionary
	var rng := RandomNumberGenerator.new()
	var out := {"places": [], "herds": [], "fish": [], "finds": [], "carcasses": [], "berries": [], "posts": [], "rivals": []}
	var taken_big: Array = []      # [point, keep-clear radius px] of the big ones (more than a grid square)
	var grid := {}                 # Vector2i square -> [[point, radius]]: everything else placed so far (and the map's own)
	var gs: float = 1.0            # grid square, px
	var counts := {}               # kind -> places of it so far (their ids)
	var by_tier := {}              # tier -> Array of points, for spreading each tier on its own
	var wet_cells := PackedVector2Array()
	var size := Vector2.ZERO
	var box := Rect2()             # the shore's pass draws its spots inside this (empty: the whole of `size`)
	var later: Array = []          # [point, radius] kept clear only after the first lay-out
	var shore_wet := PackedVector2Array()
	var shore_on: Dictionary = {}   # the shore's cells by ground: marsh, dune, beach
	var far_later: Array = []      # [point, radius] kept clear only after the shore is laid out too (the Far Isles' own)
	var far_y: float = INF         # the Far Isles' first map y (INF: this map has none)

	## The outer script's land_of (an inner class can't call its outer script's functions).
	func land_of(p: Vector2, md: Dictionary) -> String:
		for rg in md.get("regions", []):
			if (rg.rect as Rect2).has_point(p):
				return str(rg.id)
		return "valley"

	func run() -> void:
		rng.seed = int(map_d.get("seed", 77)) * 7919 + 13
		size = Vector2(float(map_d.w), float(map_d.h))
		# 2026-12-28, the Saltwind Shore: every spot below is drawn from ONE run of random numbers, so a taller land
		# (or one more thing kept clear) would move every place there is, and with them saved finds and found places.
		# So the first pass still sees the land as it was (no shore: `size` is the old land's, the shore's own sites
		# wait in `later`), and the shore is laid out after it from its own run of numbers (_shore_pass).
		# 2026-12-29, the Far Isles: the same again, one step further. `full` is the land with the shore and without
		# the isles; they are laid out last of all (_far_pass), and their own sites wait in `far_later`.
		# var full: Vector2 = size
		var far_h: float = float(map_d.get("far", 0.0))
		var full: Vector2 = Vector2(size.x, size.y - far_h)
		if far_h > 0.0:
			far_y = full.y
		var shore_h: float = float(map_d.get("shore", 0.0))
		size = Vector2(full.x, full.y - shore_h)
		# var old_rows: int = t.gh - int(t.shore_rows)
		var old_rows: int = int(t.shore_y0) if int(t.shore_rows) > 0 else int(t.gh)
		var u: float = size.x / 100.0   # one hundredth of the land's width (~16 m on the home map)
		gs = 6.0 * u
		# What the map already has stays clear.
		_take(map_d.den as Vector2, 10.0 * u)
		_take(map_d.landmark as Vector2, 8.0 * u)
		for st in map_d.get("sites", []):
			_take0(st.at as Vector2, 9.0 * u)
		for bd in map_d.get("bears", []):
			_take0(bd.den as Vector2, 7.0 * u)
		for rg in map_d.get("regions", []):
			# _take0(rg.pass as Vector2, 6.0 * u)
			# (the Far Isles' pass stands on the shore: kept clear only after the shore is laid out, like their sites)
			if (rg.rect as Rect2).position.y >= far_y:
				far_later.append([rg.pass as Vector2, 6.0 * u])
			else:
				_take0(rg.pass as Vector2, 6.0 * u)
		for cv in map_d.get("caves", []):
			_take0(cv.at as Vector2, 6.0 * u)
		for rv in map_d.get("rivals", []):
			_take0(rv.at as Vector2, 8.0 * u)
		# for y in range(0, t.gh, 2):
		for y in range(0, old_rows, 2):
			for x in range(0, t.gw, 2):
				var w: float = t.water[y * t.gw + x]
				if w > 0.3 and w < 0.85:
					wet_cells.append(Vector2(x, y) * t.CELL)
		# The great mountain: its summit and the foot of its trail.
		if t.peak.x >= 0.0:
			_add("peak", "major", "Skyfang", t.peak, {"view": size.x * 0.45, "r": 600.0})
			_take(t.peak, t.peak_r * 0.95)
			if t.peak_trail.size() > 0:
				_add("trailhead", "minor", "Foot of Skyfang", t.peak_trail[0], {})
				_take(t.peak_trail[0], 4.0 * u)
		# Major places.
		for i in LANDMARKS.size():
			_spread("landmark", "major", LANDMARKS[i], ["any"], 7.0 * u, {"view": 16.0 * u})
		for i in 14:
			_spread("lookout", "minor", LOOKOUTS[i % LOOKOUTS.size()], ["any"], 5.0 * u, {"view": 9.0 * u})
		for i in OLD_DENS.size():
			_spread("oldden", "major", OLD_DENS[i], ["valley", "west", "north", "south", "east"][i % 5], 6.0 * u, {})
		for i in CAVES.size():
			_spread("cave", "major", CAVES[i], ["west", "north", "east", "valley", "south"][i % 5], 6.0 * u, {"hidden": true})
		for i in RIVAL_DENS.size():
			var rp = _spread("danger", "major", RIVAL_DENS[i], ["north", "west"][i], 8.0 * u, {})
			if rp != null:
				out.rivals.append({"at": rp, "n": 2})
		for i in CAMPS.size():
			var cp = _spread("hcamp", "major", CAMPS[i], ["south", "west", "east"][i], 7.0 * u, {})
			if cp != null:
				out.carcasses.append({"at": cp + Vector2(2.2 * u, 1.2 * u), "sp": "deer"})   # scraps the hunters left
		# Minor places: springs, rare plants, border marks (scent posts too), old kills.
		for i in 28:
			_spread("spring", "minor", SPRINGS[i % SPRINGS.size()], ["any"], 3.5 * u, {})
		var lands := ["valley", "west", "north", "east", "south"]
		for i in 26:
			var ld: String = lands[i % lands.size()]
			var pl: Array = PLANTS[ld]
			_spread("plant", "minor", pl[(i / lands.size()) % pl.size()], ld, 3.0 * u, {})
		for i in 28:
			var bp = _spread("border", "minor", "Border Mark", ["any"], 3.5 * u, {})
			if bp != null:
				out.posts.append(bp)
		for i in 9:
			var kp = _spread("carcass_spot", "minor", "", lands[i % lands.size()], 3.0 * u, {"no_place": true})
			if kp != null:
				out.carcasses.append({"at": kp, "sp": ["deer", "elk", "bison", "caribou", "deer"][i % 5]})
		# Territories: hunting grounds on the map's own herds, migration routes with new herds, fish and food spots.
		var seen_g := {}
		for hd in map_d.get("herds", []):
			var sp := str(hd.sp)
			if not GROUND_NAMES.has(sp):
				continue   # farm animals live at the farm
			var at: Vector2 = t.dry_spot(hd.at)
			var key := "%s_%d_%d" % [sp, int(at.x / (6.0 * u)), int(at.y / (6.0 * u))]
			if seen_g.has(key):
				continue
			seen_g[key] = true
			_add("hunt", "ground", str(GROUND_NAMES[sp]), at, {"r": 300.0})
		for m in MIGRATIONS:
			var mp = null
			for cl in [9.0, 6.0, 4.0, 2.5]:   # crowded lands: a smaller clear ring rather than no route at all
				mp = _spread("migration", "ground", str(m[0]), str(m[2]), cl * u, {"r": 500.0})
				if mp != null:
					break
			if mp != null:
				# The route the herd walks by day, there and back (2026-12-16): five stops across its land.
				var pl: Dictionary = out.places.back()
				var route := _route(mp, str(m[2]), 11.0 * u)
				pl["route"] = route
				out.herds.append({"at": mp, "n": int(m[3]), "sp": str(m[1]), "weak": 2, "route": route, "pid": str(pl.id)})
		for i in 8:
			_fish_spot(3.0 * u)
		for i in 8:
			var bb = _spread("berry_spot", "ground", "", lands[i % lands.size()], 3.0 * u, {"no_place": true})
			if bb != null:
				out.berries.append(bb)
		# Collectibles.
		var kinds := ["antler", "skull", "feather", "bone"]
		for i in 110:
			var kd: String = kinds[i % 4]
			var names: Array = FIND_NAMES[kd]
			var fp = _spread("find", "find", "", ["any"], 1.6 * u, {"no_place": true})
			if fp != null:
				out.finds.append({"id": "g%d" % i, "kind": kd, "name": names[(i / 4) % names.size()], "at": fp})
		# Encounters and secrets: hidden; an encounter shows its secret.
		for i in OLD_MEETS:
			_spread("encounter", "encounter", str(ENCOUNTERS[i][0]), ["any"], 4.0 * u, {"hidden": true, "n": i})
		# for i in ENCOUNTERS.size():   (until 2026-12-28; the four after OLD_MEETS are the shore's, laid in its pass)
		# for i in SECRETS.size():
		for i in OLD_MEETS:
			_spread("secret", "secret", str(SECRETS[i][0]), ["any"], 4.0 * u, {"hidden": true, "n": i})
		# ---- everything after this line is newer than the first lay-out and uses its own random numbers ----
		for tk in later:
			_take(tk[0], tk[1])
		if shore_h > 0.0:
			_shore_pass(full, shore_h, u)
		_more_finds(u)
		if far_h > 0.0:
			for tk in far_later:
				_take(tk[0], tk[1])
			_far_pass(Vector2(full.x, full.y + far_h), far_h, u)

	## The Saltwind Shore (2026-12-28): its places, herds, pack, food and collectibles, each on its own kind of ground
	## (`on`: marsh, dune, beach). Added after the older lands' (ids and list places go on from theirs).
	func _shore_pass(full: Vector2, shore_h: float, u: float) -> void:
		rng.seed = int(map_d.get("seed", 77)) * 7919 + 4201
		var top: float = full.y - shore_h
		box = Rect2(full.x * 0.03, top + shore_h * 0.06, full.x * 0.94, shore_h * 0.92)
		size = full
		# for y in range(t.gh - int(t.shore_rows), t.gh, 2):
		for y in range(int(t.shore_y0), int(t.shore_y0) + int(t.shore_rows), 2):   # (2026-12-29: not the Far Isles' rows)
			for x in range(0, t.gw, 2):
				var w: float = t.water[y * t.gw + x]
				if w > 0.3 and w < 0.85:
					shore_wet.append(Vector2(x, y) * t.CELL)
		# The beach is a thin strip: a blind throw into the whole shore hardly ever lands on it (the seals found no
		# ground at all). Every cell of each kind of ground is listed once, and a place that asks for one is drawn
		# from its list.
		shore_on = {"marsh": [], "dune": [], "beach": []}
		# for y in range(t.gh - int(t.shore_rows), t.gh):
		for y in range(int(t.shore_y0), int(t.shore_y0) + int(t.shore_rows)):
			for x in t.gw:
				var cp: Vector2 = Vector2(x, y) * t.CELL
				if not box.has_point(cp):
					continue
				for what in shore_on:
					if _on(cp, what):
						(shore_on[what] as Array).append(cp)
		for i in SHORE_LANDMARKS.size():
			_spread("landmark", "major", SHORE_LANDMARKS[i], "shore", 7.0 * u, {"view": 16.0 * u, "on": ["beach", "marsh", "dune"][i]})
		for i in SHORE_LOOKOUTS.size():
			_spread("lookout", "minor", SHORE_LOOKOUTS[i], "shore", 5.0 * u, {"view": 9.0 * u, "on": "dune"})
		_spread("oldden", "major", "Dune Den", "shore", 6.0 * u, {"on": "dune"})
		var rp = _spread("danger", "major", "Saltfang Den", "shore", 8.0 * u, {"on": "dune"})
		if rp != null:
			out.rivals.append({"at": rp, "n": 3})
		for i in SHORE_SPRINGS.size():
			_spread("spring", "minor", SHORE_SPRINGS[i], "shore", 3.5 * u, {"on": ["marsh", "marsh", "dune"][i]})
		var pl: Array = PLANTS["shore"]
		for i in 5:
			_spread("plant", "minor", pl[i % pl.size()], "shore", 3.0 * u, {"on": ["dune", "marsh", "beach"][i % 3]})
		for i in 6:
			var bp = _spread("border", "minor", "Border Mark", "shore", 3.5 * u, {})
			if bp != null:
				out.posts.append(bp)
		for i in 2:
			var kp = _spread("carcass_spot", "minor", "", "shore", 3.0 * u, {"no_place": true, "on": ["beach", "marsh"][i]})
			if kp != null:
				out.carcasses.append({"at": kp, "sp": ["seal", "deer"][i]})
		# Who lives here: [species, how many, weak ones, ground, the place's reach]. Each herd's ground is a place.
		for hd in [["moose", 2, 1, "marsh", 420.0], ["seal", 5, 2, "beach", 320.0], ["crab", 5, 2, "beach", 260.0],
				["crab", 4, 2, "beach", 260.0], ["deer", 4, 2, "dune", 300.0], ["seal", 4, 1, "beach", 320.0],
				["rabbit", 4, 2, "dune", 300.0], ["moose", 1, 0, "marsh", 420.0], ["crab", 4, 2, "beach", 260.0]]:
			var hp = _spread("hunt", "ground", str(GROUND_NAMES[hd[0]]), "shore", 5.0 * u, {"r": float(hd[4]), "on": str(hd[3])})
			if hp != null:
				out.herds.append({"at": hp, "n": int(hd[1]), "sp": str(hd[0]), "weak": int(hd[2])})
		for i in 3:
			_fish_spot(3.0 * u, true)
		for i in 2:
			var bb = _spread("berry_spot", "ground", "", "shore", 3.0 * u, {"no_place": true, "on": "dune"})
			if bb != null:
				out.berries.append(bb)
		# (the meetings and secrets go before the collectibles: with thirty-four small things on it the beach was too
		# full for the raven)
		for i in range(OLD_MEETS, ENCOUNTERS.size()):
			_spread("encounter", "encounter", str(ENCOUNTERS[i][0]), "shore", 4.0 * u, {"hidden": true, "n": i, "on": ["marsh", "beach", "dune", "dune"][(i - OLD_MEETS) % 4]})
		for i in range(OLD_MEETS, SECRETS.size()):
			_spread("secret", "secret", str(SECRETS[i][0]), "shore", 4.0 * u, {"hidden": true, "n": i})
		# Collectibles: shells and sea glass on the sand, the rest anywhere.
		var kinds := ["shell", "glass", "relic", "shell", "feather", "glass", "bone", "amber", "shell", "tooth"]
		for i in 34:
			var kd: String = kinds[i % kinds.size()]
			var names: Array = FIND_NAMES[kd]
			var ex := {"no_place": true}
			if kd == "shell" or kd == "glass":
				ex["on"] = "beach"
			var fp = _spread("find", "find", "", "shore", 1.4 * u, ex)
			if fp != null:
				out.finds.append({"id": "s%d" % i, "kind": kd, "name": names[(i / kinds.size() + i) % names.size()], "at": fp})
		box = Rect2()

	## More to pick up in the older lands (2026-12-28, owner: "make more collectibles"): the new kinds, from a run of
	## random numbers of their own. Ids x0.., after every other find.
	func _more_finds(u: float) -> void:
		rng.seed = int(map_d.get("seed", 77)) * 7919 + 5303
		# size = Vector2(float(map_d.w), float(map_d.h) - float(map_d.get("shore", 0.0)))
		size = Vector2(float(map_d.w), float(map_d.h) - float(map_d.get("shore", 0.0)) - float(map_d.get("far", 0.0)))
		box = Rect2()
		var kinds := ["amber", "crystal", "relic", "tooth", "crystal", "relic", "amber", "tooth"]
		var lands := ["valley", "west", "north", "east", "south"]
		for i in 40:
			var kd: String = kinds[i % kinds.size()]
			var names: Array = FIND_NAMES[kd]
			var fp = _spread("find", "find", "", lands[i % lands.size()], 1.6 * u, {"no_place": true})
			if fp != null:
				out.finds.append({"id": "x%d" % i, "kind": kd, "name": names[(i / kinds.size() + i) % names.size()], "at": fp})
		size = Vector2(float(map_d.w), float(map_d.h))

	## Kept clear, but not before the first lay-out is done if it lies in the shore (see run).
	func _take0(p: Vector2, r: float) -> void:
		if p.y >= far_y:
			far_later.append([p, r])   # (2026-12-29: the Far Isles' own, after the shore's lay-out)
		elif p.y >= size.y:
			later.append([p, r])
		else:
			_take(p, r)

	## The Far Isles (2026-12-29, owner: "make the map bigger"): laid out last of all, from its own run of numbers,
	## each thing on its own kind of ground (`on`: isle = any island's dry ground, ibeach = an island's sand, iwood =
	## the big island's woods and turf, iskerry = bare rock).
	func _far_pass(whole: Vector2, far_h: float, u: float) -> void:
		rng.seed = int(map_d.get("seed", 77)) * 7919 + 6101
		var top: float = whole.y - far_h
		box = Rect2(whole.x * 0.03, top + far_h * 0.04, whole.x * 0.94, far_h * 0.93)
		size = whole
		shore_on = {"isle": [], "ibeach": [], "iwood": [], "iskerry": [], "icliff": [], "iheath": []}
		for y in range(int(t.far_y0), t.gh):
			for x in t.gw:
				if t.shore_s[(y - int(t.shore_y0)) * t.gw + x] > 0.0:
					continue   # sea
				var cp: Vector2 = Vector2(x, y) * t.CELL
				if not box.has_point(cp):
					continue
				for what in shore_on:
					if _on(cp, what):
						(shore_on[what] as Array).append(cp)
		_far_things(u)
		box = Rect2()

	## One of the isles' things. Polish 2026-12-29: the one heath island and the one cliff island are small and soon
	## full (four things found no spot), so a thing asked for on heath or cliff falls back to the nearest like ground.
	func _far_spread(kind: String, tier: String, name: String, clear: float, extra: Dictionary):
		var got = _spread(kind, tier, name, "isles", clear, extra)
		var back: String = {"iheath": "iwood", "icliff": "iskerry"}.get(str(extra.get("on", "")), "")
		if got == null and back != "":
			var e2: Dictionary = extra.duplicate()
			e2["on"] = back
			got = _spread(kind, tier, name, "isles", clear, e2)
		return got

	func _far_things(u: float) -> void:
		for i in FAR_LANDMARKS.size():
			_spread("landmark", "major", FAR_LANDMARKS[i], "isles", 6.0 * u, {"view": 16.0 * u, "on": ["iwood", "icliff", "ibeach"][i]})
		for i in FAR_LOOKOUTS.size():
			_spread("lookout", "minor", FAR_LOOKOUTS[i], "isles", 4.0 * u, {"view": 12.0 * u, "on": ["icliff", "iwood"][i]})
		_spread("oldden", "major", "Storm Den", "isles", 5.0 * u, {"on": "iwood"})
		for i in FAR_SPRINGS.size():
			# _spread("spring", "minor", FAR_SPRINGS[i], "isles", 3.0 * u, {"on": ["iheath", "icliff"][i]})
			_far_spread("spring", "minor", FAR_SPRINGS[i], 3.0 * u, {"on": ["iheath", "icliff"][i]})
		var pl: Array = PLANTS["isles"]
		for i in 4:
			# _spread("plant", "minor", pl[i % pl.size()], "isles", 2.5 * u, {"on": ["iwood", "icliff", "iheath", "iwood"][i]})
			_far_spread("plant", "minor", pl[i % pl.size()], 2.5 * u, {"on": ["iwood", "icliff", "iheath", "iwood"][i]})
		for i in 2:
			var kp = _spread("carcass_spot", "minor", "", "isles", 2.5 * u, {"no_place": true, "on": ["ibeach", "iwood"][i]})
			if kp != null:
				out.carcasses.append({"at": kp, "sp": ["seal", "deer"][i]})
		# Who lives here: [species, how many, weak ones, ground, the place's reach].
		for hd in [["goat", 5, 2, "iwood", 320.0], ["puffin", 5, 2, "icliff", 260.0], ["seal", 5, 2, "iskerry", 320.0],
				["walrus", 3, 1, "iskerry", 340.0], ["goat", 4, 1, "iheath", 320.0], ["crab", 5, 2, "ibeach", 260.0],
				["puffin", 4, 2, "icliff", 260.0], ["rabbit", 4, 2, "iwood", 300.0], ["seal", 4, 1, "ibeach", 320.0],
				["crab", 4, 2, "ibeach", 260.0]]:
			# var hp = _spread("hunt", "ground", str(GROUND_NAMES[hd[0]]), "isles", 4.0 * u, {"r": float(hd[4]), "on": str(hd[3])})
			var hp = _far_spread("hunt", "ground", str(GROUND_NAMES[hd[0]]), 4.0 * u, {"r": float(hd[4]), "on": str(hd[3])})
			if hp != null:
				out.herds.append({"at": hp, "n": int(hd[1]), "sp": str(hd[0]), "weak": int(hd[2])})
		# Fishing pools in the shallows round the islands.
		shore_wet = PackedVector2Array()
		for y in range(int(t.far_y0), t.gh, 2):
			for x in range(0, t.gw, 2):
				var w: float = t.water[y * t.gw + x]
				if w > 0.3 and w < 0.85 and box.has_point(Vector2(x, y) * t.CELL):
					shore_wet.append(Vector2(x, y) * t.CELL)
		for i in 3:
			_fish_spot(3.0 * u, true)
		for i in 2:
			# var bb = _spread("berry_spot", "ground", "", "isles", 2.5 * u, {"no_place": true, "on": ["iwood", "iheath"][i]})
			var bb = _far_spread("berry_spot", "ground", "", 2.5 * u, {"no_place": true, "on": ["iwood", "iheath"][i]})
			if bb != null:
				out.berries.append(bb)
		# Collectibles: shells, glass and bottles on the sand, the rest on the islands' ground.
		var kinds := ["shell", "pearl", "glass", "coin", "bottle", "shell", "feather", "tooth", "relic", "pearl"]
		for i in 30:
			var kd: String = kinds[i % kinds.size()]
			var names: Array = FIND_NAMES[kd]
			var ex := {"no_place": true, "on": "ibeach" if kd in ["shell", "glass", "bottle"] else "isle"}
			var fp = _spread("find", "find", "", "isles", 1.2 * u, ex)
			if fp != null:
				out.finds.append({"id": "i%d" % i, "kind": kd, "name": names[(i / kinds.size() + i) % names.size()], "at": fp})

	## The shore's kinds of ground.
	func _on(p: Vector2, what: String) -> bool:
		var s: float = t.coast_at(p)
		match what:
			"isle":
				return s < -0.012 and t.water_at(p) < 0.03 and t.rock_at(p) < 0.5 and t.sheer_at(p) < 0.05
			"ibeach":
				return p.y >= float(t.far_y0) * t.CELL and s > -0.06 and s < -0.008 and t.sand_at(p) > 0.5
			"iwood":
				return s < -0.07 and t.rock_at(p) < 0.3 and t.sand_at(p) < 0.4 and not t.isle_at(p).is_empty() and str(t.isle_at(p).kind) in ["wood", "heath"]
			"iskerry":
				return s < -0.004 and t.rock_at(p) > 0.5 and t.sheer_at(p) < 0.05
			"icliff":
				return s < -0.05 and t.sand_at(p) < 0.4 and not t.isle_at(p).is_empty() and str(t.isle_at(p).kind) == "cliff"
			"iheath":
				return s < -0.06 and t.sand_at(p) < 0.4 and not t.isle_at(p).is_empty() and str(t.isle_at(p).kind) == "heath"
			"marsh":
				return t.salt_at(p) > 0.6
			"dune":
				return t.sand_at(p) > 0.5 and s < -0.1
			"beach":
				return s > -0.075 and s < -0.006
		return true

	func _add(kind: String, tier: String, name: String, p: Vector2, extra: Dictionary) -> Dictionary:
		var id := "%s%d" % [kind, int(counts.get(kind, 0))]
		counts[kind] = int(counts.get(kind, 0)) + 1
		var d := {"id": id, "kind": kind, "tier": tier, "name": name, "p": p, "r": float(extra.get("r", 0.0)),
			"hidden": bool(extra.get("hidden", false)), "view": float(extra.get("view", 0.0)), "n": int(extra.get("n", -1))}
		out.places.append(d)
		_mark(tier, p)
		return d

	func _mark(tier: String, p: Vector2) -> void:
		if not by_tier.has(tier):
			by_tier[tier] = []
		by_tier[tier].append(p)

	## A spot for one place: the best of a dozen candidates on good ground in the wanted land (`want` = a land id or a
	## list of them, "any" for all), the one furthest from its own tier, never inside another place's clear ring.
	func _spread(kind: String, tier: String, name: String, want, clear: float, extra: Dictionary):
		if t.halt:
			return null
		var lands: Array = want if want is Array else [want]
		var best = null
		var best_d := -1.0
		for k in 60:
			if k >= 12 and best != null:
				break
			var p := Vector2(rng.randf_range(0.03, 0.97), rng.randf_range(0.03, 0.97)) * size
			if box.size.x > 0.0:   # the shore's pass: inside its own box (the same two numbers drawn)
				var f01: Vector2 = (p / size - Vector2(0.03, 0.03)) / 0.94
				p = box.position + f01 * box.size
				var cells: Array = shore_on.get(str(extra.get("on", "")), [])
				if not cells.is_empty():
					p = (cells[mini(cells.size() - 1, int(f01.x * cells.size()))] as Vector2) + Vector2(f01.y - 0.5, fposmod(f01.y * 7.0, 1.0) - 0.5) * t.CELL * 0.8
			if not ("any" in lands or str(land_of(p, map_d)) in lands):
				continue
			if extra.has("on") and not _on(p, str(extra.on)):
				continue
			if not _ground_ok(p) or _crowded(p, clear):
				continue
			var d := 1e18
			for q in by_tier.get(tier, []):
				d = minf(d, (q as Vector2).distance_squared_to(p))
			if d > best_d:
				best_d = d
				best = p
		if best == null:
			return null
		_take(best, clear)
		if bool(extra.get("no_place", false)):
			_mark(tier, best)
		else:
			_add(kind, tier, name, best, extra)
		return best

	## A migration route from `from`: four more stops about `leg` apart, each on good ground in the same land, turning
	## gently so the herd sweeps across the country instead of pacing a line.
	func _route(from: Vector2, land: String, leg: float) -> Array:
		var pts: Array = [from]
		var dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
		for k in 4:
			var last: Vector2 = pts.back()
			var got = null
			for tries in 16:
				var a: float = rng.randf_range(-0.7, 0.7) + (PI if tries >= 8 else 0.0)
				var q: Vector2 = last + dir.rotated(a) * leg * rng.randf_range(0.8, 1.2)
				q = q.clamp(size * 0.03, size * 0.97)
				if str(land_of(q, map_d)) == land and t.water_at(q) < 0.03 and t.sheer_at(q) < 0.05:
					got = q
					dir = (q - last).normalized()
					break
			if got == null:
				break
			pts.append(got)
		return pts

	func _ground_ok(p: Vector2) -> bool:
		return t.water_at(p) < 0.03 and t.slope_at(p) < 0.06 and t.sheer_at(p) < 0.05 and t.trail_at(p) < 0.4

	## A spot nothing else may come within 0.6 x r of.
	func _take(p: Vector2, r: float) -> void:
		if r * 0.6 > gs:
			taken_big.append([p, r])
			return
		var c := Vector2i(floori(p.x / gs), floori(p.y / gs))
		if not grid.has(c):
			grid[c] = []
		grid[c].append([p, r])

	## Too near something placed: its ring, or this place's own `clear` ring (both count at 0.6).
	func _crowded(p: Vector2, clear: float) -> bool:
		for tk in taken_big:
			var r: float = maxf(float(tk[1]), clear) * 0.6
			if (tk[0] as Vector2).distance_squared_to(p) < r * r:
				return true
		var reach := int(ceil(clear * 0.6 / gs))
		var c := Vector2i(floori(p.x / gs), floori(p.y / gs))
		for dy in range(-1 - reach, 2 + reach):
			for dx in range(-1 - reach, 2 + reach):
				for tk in grid.get(c + Vector2i(dx, dy), []):
					var r: float = maxf(float(tk[1]), clear) * 0.6
					if (tk[0] as Vector2).distance_squared_to(p) < r * r:
						return true
		return false

	## A fishing pool: a wet spot (river or lake, not the deepest) away from the others.
	func _fish_spot(clear: float, shore: bool = false) -> void:
		var pool: PackedVector2Array = shore_wet if shore else wet_cells
		if pool.is_empty():
			return
		var best = null
		var best_d := -1.0
		for k in 16:
			# var p: Vector2 = wet_cells[rng.randi() % wet_cells.size()]
			var p: Vector2 = pool[rng.randi() % pool.size()]
			if _crowded(p, clear):
				continue
			var d := 1e18
			for q in by_tier.get("fish", []):
				d = minf(d, (q as Vector2).distance_squared_to(p))
			if d > best_d:
				best_d = d
				best = p
		if best != null:
			_take(best, clear)
			_mark("fish", best)
			out.fish.append(best)
