extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Stonewater: campaign (25 missions in 6 acts) + Quick Mission (map type + role).

const ID := "wolf_pack"
const TITLE := "Stonewater"
# Until 2026-12-22: "Grow from a pup to the alpha: follow orders, scout, hunt with the pack, then beat the alpha and lead." (the campaign; the open world is the game now)
const GOAL := "Live a wolf's life: grow from a pup into the leader of your own pack, raise pups and hold your land."
const HOW := [
	"Campaign: twenty-five missions in six acts. You start as a pup who follows Sable, the alpha, and learns to run and bite. Then you are a scout who finds prey and reports back, then a pack hunter who flanks and cuts the prey off on Sable's orders. After several missions of each, you face Sable at Howl Point. Beat her and you are the alpha: you lead the pack and direct the hunt. In the last act you are the elder, many winters on.",
	"Quick Mission: pick a map type and a role (Leader, Chaser, Striker or Scout) and the game builds a short mission on a new map. Only the Leader gives orders; for the other roles, Sable leads the pack and you play your part.",
	"Move with the stick (or W A S D). Hold Sprint (Shift) to run: it uses stamina, and the bar fills again when you stop. Hills slow you when you climb, cliffs stop you, and wading a river slows you down. On ice your paws slip.",
	"Press Sense (E) to smell the land: a plume of coloured air drifts toward what your nose has found, and its colour tells what that is (gold: a weak animal, blue: prey, red: rival wolves, green: the den). Run along it. It fades a few seconds after the Sense ends: press Sense again.",
	"Sense also drains the colours and shows what a wolf knows: the map, the names of places, each packmate's role, which animals are weak (◆), and the goal of the mission.",
	"Orders: in the early missions Sable calls the orders. When she calls you somewhere, press Sense: her paw prints show the way to a circle of prints. Her call stands at the top of the screen for a few seconds: go there, hold here, find prey, bite, flank wide, or cut the prey off.",
	# (until 2026-12-23 the last sentence said "The wolf's head, top left": the owner made it a paw)
	"The screen: the strip at the top is your compass. Bars show at the bottom only while they matter and fade when they are full: health (red), energy (green), hunger (orange), thirst (blue). Health comes back slowly while hunger and thirst are both above half. The paw, top left, opens the menu.",
	"On a computer: W A S D move, Space bites or jumps, Shift sprints, E is Sense, Q howls (hold it for orders), C sneaks, M or Tab opens the map, V changes the camera, Z the zoom.",
	"Scouting: find the herd with Sense and walk close to spot it, then return to the den and tap Howl (Q) to report. The pack goes hunting where you pointed.",
	"Prey run when wolves come near, and a running animal gets tired. A herd always has a few weak animals, and the strong ones are much harder to catch. Deer are quick but small, elk tougher, bison enormous.",
	"When an animal is tired, get close and hold Bite. A bar fills: each wolf biting helps, and a bigger bite holds faster. A healthy animal kicks, which breaks your hold and hurts; grab it again and the bar carries on.",
	"As the alpha you can tap Howl (Q) for a Rally, or hold Howl to open the command wheel (time slows down) and tap Rally, Hold, Scout ahead, Drive, Flank, Strike or Guard. Drive tires the prey, Flank cuts it off, Strike closes in.",
	"The duel: Sable circles you and lunges. Dodge the lunge, bite when she overreaches, and make her yield. Do not give up: she heals while you are down.",
	"Snow: on winter maps it snows, your paws leave prints, and the ice of frozen lakes is slippery for wolves and prey alike. In a blizzard you can hardly see: follow the scent.",
	"Scent posts: walk to a post to mark it. Rival wolves defend their ground: bite them, and the pack will join in. A rival with little strength left runs away, and that counts as driven off.",
	"Defending the den: raiders walk in from the edge of the map. If they reach the den its bar drains, and when it is empty the mission is lost. Keep the pack close with Guard.",
	"Stars: one for finishing, one for beating the par time, one for no wolf going down. Missions are unlocked in order. Replays pay a third of the renown.",
	"⏸ pauses; Resume on the Home screen carries on the same mission.",
]
const TIPS := [
	"Aim for the weak animal first: use Sense and look for the ◆.",
	"Send the chaser (Drive) first, then Strike when the animal is tired.",
	"Don't sprint straight at a herd: it runs early. Walk close, then sprint.",
	"A kicked bite isn't lost: grab again and the bar carries on.",
	"Drive prey into the mud: it slows them more than you.",
	"Scouts and Sense show you where the herds are; the minimap remembers what you have seen.",
	"Bite is also Jump: with no animal near it is a hop; with one close by it is a leap onto it and a bite; held down it is the hold.",
	"Lost the pack? Howl: they answer, and for a few seconds a ring or an arrow shows where each wolf is.",
	"Roam Stonewater is one open land: howl beside Sable at Howl Point for a task, or go your own way. Drink by standing in water, eat rabbits and fish, and mark a pass to open the land behind it.",
	"The strip at the top is your compass. Dark signs on it are places you have not reached: go there to discover them. Found places go on the map (M, or tap the compass). The gold mark shows the way to your next task.",
	"The open land has day and night. In the dark, prey notices you later: a good hour for a lone hunter.",
	"Skills grow by use: Agility by jumping, Strength by biting and hunting, Speed by sprinting, Sneak by creeping close to prey, Pack by howling, orders and group hunts. The map screen shows their levels.",
	"Keep a downed packmate safe: Rally and they rise again after a few seconds.",
	"Biting: a ring marks the animal your Bite would go for, the nearest one you face. Amber ring: still fresh, a bite is only a nip and it may kick. Green ring: tired enough, so hold Bite and keep holding while the white ring fills. Chase an animal to tire it; weak ones tire fastest.",
	"Sneak (C, or the Sneak button): belly low and slow, and prey notices you only from very close. A Bite out of a sneak is an ambush that takes most of the animal's wind. A sprint ends the sneak.",
	"Lost? Press Sense (E): the plume leads to prey or to the den, and the goal shows again at the top.",
	"The camera (behind the wolf or high above) and the zoom are in ⚙ Options; keys V and Z change them too.",
	"On ice, steer early: your paws slide. Prey slides too, so cut it off instead of chasing it.",
	"Hungry and alone? Bite beside a red berry bush, eat at an old kill (stand still), or catch small game: rabbits, snow hares in the north, and grouse that burst out of the grass. Bushes and old kills fill again at dawn.",
	"Old bones, antlers and feathers lie about the land. Walk up to one to keep it; the map counts what you have found.",
	"North of Howl Point a pass leads into the Snowpeaks. Deep snow slows you off the trail; the Frost Cave is shelter where you mend fast.",
	"Bears sleep at night and roam by day. One that stands up and huffs is warning you: back off, or fight it with the pack beside you until it gives up.",
	"Hunters walk Millbrook's road by day. A red line means one is aiming: get behind trees, into the dark or the fog. At night they sleep at their camp.",
	"Ash asks for things for the den: moss, boughs, straw, wool... Walk over one to pick it up, carry it home. A furnished den mends you faster.",
	"Fog and rain hide you from prey and people. The wind carries your smell: come at prey with the wind in your face (the arrow under the compass).",
	"Gamepad: left stick moves, right stick turns the camera, A Bite, B or RT Sprint, X Sense, Y Howl, LB Sneak, View the map, Start pause.",
	"Sleep (💤, R, or D-pad down) at night or when worn out. Out in the open you wake stiff; in a den you wake Rested, and a bed makes it last longer: energy back faster, sprints cheaper, hunger and thirst slower.",
	"A bed for the home den: Bite by dry grass, moss, pine boughs, the fur a kill leaves or soft down from high places, and carry each bundle inside. Grass bed, then Moss bed, then Fur bed. The home den also has meat and a pool.",
	"Full and standing at a kill? Bite to bury meat for later. Dig it up when hungry: it keeps three days.",
	"Ravens circle over carcasses: follow them to meat. Howl at night and a rival pack may answer, telling you where it lives.",
	# Fights and the herd's leader (2026-12-23).
	"Rival wolves warn before they bite: a crouch and a red ring that fills. Step aside or jump when it is full and the lunge misses. A wolf that missed is off balance: bite it then and the bite counts half as much again.",
	"Every big herd has a leader, marked in gold: twice the meat, but a longer hold and a harder kick. While you hold it another of the herd paws the ground (a red ring) and charges. Let go and step aside or jump, then grab again: what you won of the hold stays. A pack on Guard turns the charge for you.",
	"A tap on Bite is a short hop, a held press the full jump. Press Bite in the air and the wolf bites the moment it lands.",
	# The life layer (2026-12-22).
	"Herds live by their numbers: a herd hunted hard has few young, and one hunted out leaves its ground empty for days. Take the weak ones and move between herds. At dawn and before dusk herds walk to water; in a storm they shelter in the trees.",
	"After a kill you carry meat home: walk into the den and it goes into the den's store. From Hunter up, the meat in the den is that store. The map's pack page (M, then The pack) shows it.",
	"Lone wolves follow the herds. Do not run at one: stay calm near it, howl, and let it feed at your kill. When it trusts you it joins the pack.",
	"When the den is ready a litter is born. Pups eat from the den's store every dawn, grow up in days and then hunt with you. Hungry pups do not grow.",
	"Border marks fade in a few days: walk your posts again to renew them. Drive a rival pack off a land whose marks are fresh and it stays away; let the marks go stale and it comes back, and a bold pack raids the den at night.",
	# The Saltwind Shore (2026-12-28).
	"South of Millbrook a gap in the dunes leads to the Saltwind Shore: salt marsh, dunes, a long beach and the sea. The sea is salt, so drink at a marsh pool, the creek or a spring. A sand bar leads out to an island.",
	"On the shore: crabs run on the wet sand, seals lie on the beach, and a moose stands in the marsh. A moose is a whole pack's work. Shells and sea glass lie along the tide line.",
	"Things worth keeping catch the light now and then: a small star that flashes on the ground. Amber, crystals, old coins, teeth, shells and sea glass joined the bones, antlers and feathers.",
	# The Far Isles (2026-12-29).
	"Out in the sea south of the shore lie the Far Isles. Mark the Sea Mark on the tip of the lighthouse's headland, then swim: rocks on the way give a rest. On a clear day the isles stand on the horizon.",
	"On the isles: wild goats and puffins, walruses on the rocks (a pack's work, and fast in the sea), pearls, old coins and bottles on the sand. At low water the Drowned Road, a path of sand, joins three of the islands. Mind the tide.",
	# The tide and the swimmers (2026-12-29, owner: "add swimming animals and a tide").
	"The sea has a tide: low water twice a day, in the morning and in the night. At low water the sand bar to the island lies dry and the lowest shells are uncovered; at high water the bar is a swim.",
	"Deep water is for swimming. A wolf swims slowly, a moose as fast as it runs, and a seal twice as fast as it moves on the sand: catch a seal before it reaches the sea. At high water the seals are out swimming; at low water they lie on the sand.",
]
const STATS := ["Prey caught", "Missions won", "Rival wolves driven off", "Quick missions won", "Tasks done for Sable", "Kinds of prey caught", "Things found", "Games played",
	"Bears driven off", "Den things", "Lands opened", "Weathers seen", "Butterflies chased", "Places found", "Encounters", "Secrets found",
	"Missions done", "Skyfang climbed", "Nights slept", "Best sleep", "Best bed", "Rival howls heard", "Meat buried",
	"Pups raised", "Wolves joined", "Lands held", "Raids beaten",   # the life layer (2026-12-22): no badges yet (the 1000 points are all given)
	"Shore things found", "Moose caught", "Lighthouse reached"]   # the Saltwind Shore's badges (2026-12-28)
# "Quick missions won" joined this list 2026-12-16: Quick Mission has no Landing line, so its 220 tier points were
# out of reach; they went to the collectables and dangers below (owner: "adjust them so they add up to 1000").
const NO_TIER_BADGES := ["Games played", "Tasks done for Sable", "Kinds of prey caught", "Things found", "Quick missions won",
	"Bears driven off", "Den things", "Lands opened", "Weathers seen", "Butterflies chased", "Places found", "Encounters", "Secrets found",
	"Missions won", "Missions done", "Skyfang climbed", "Nights slept", "Best sleep", "Best bed", "Rival howls heard", "Meat buried",
	"Pups raised", "Wolves joined", "Lands held", "Raids beaten",   # the life layer (2026-12-22): no badges yet (the 1000 points are all given)
	"Shore things found", "Moose caught", "Lighthouse reached"]   # 2026-12-28: their badges are in ACHIEVEMENTS
# "Missions won" joined NO_TIER_BADGES 2026-12-16 (third round, owner: "adjust the achievement point distribution"): its
# generic tiers paid 220, 180 of them at 50 and 100 wins of a 25-mission campaign (replays only). Three mission badges
# (70) and seven place badges (150) took those points; the total stays exactly 1000.

const ACHIEVEMENTS := [
	{"id": "first_prey", "icon": "🦌", "title": "First Catch", "key": "Prey caught", "at": 1, "xp": 5},
	{"id": "ten_prey", "icon": "🐺", "title": "Pack Hunters", "key": "Prey caught", "at": 10, "xp": 5},
	{"id": "fifty_prey", "icon": "🍖", "title": "Full Bellies", "key": "Prey caught", "at": 50, "xp": 10},
	{"id": "rank_hunter", "icon": "🦷", "title": "Scout", "key": "Rank", "at": 2, "xp": 5},
	{"id": "rank_tracker", "icon": "👃", "title": "Hunter", "key": "Rank", "at": 3, "xp": 5},
	{"id": "rank_warden", "icon": "🛡", "title": "Challenger", "key": "Rank", "at": 4, "xp": 10},
	{"id": "rank_leader", "icon": "👑", "title": "Alpha", "key": "Rank", "at": 5, "xp": 10},
	{"id": "rank_elder", "icon": "🌕", "title": "Elder", "key": "Rank", "at": 6, "xp": 15},
	{"id": "borders", "icon": "🚩", "title": "Border Keepers", "key": "Rival wolves driven off", "at": 20, "xp": 10},   # 5 for a few hours on 2026-12-16, 10 again with the second round
	# One of Each was at 6 until 2026-12-16 (snow hare and grouse added: 8 kinds)
	{"id": "one_of_each", "icon": "🐾", "title": "One of Each", "key": "Kinds of prey caught", "at": 8, "xp": 10},   # xp 5 until 2026-12-16 (second round)
	{"id": "bone_keeper", "icon": "🦴", "title": "Keeper of Bones", "key": "Things found", "at": 12, "xp": 10},   # xp 5 until 2026-12-16 (second round)
	# The second round (2026-12-16): the steppe, Millbrook, bears, the den's things, the weather.
	{"id": "every_kind", "icon": "🦬", "title": "Every Kind", "key": "Kinds of prey caught", "at": 11, "xp": 15},   # 25 until 2026-12-28 (10 went to The Marsh King)
	{"id": "collector", "icon": "🪶", "title": "Collector", "key": "Things found", "at": 20, "xp": 25},   # 35 until 2026-12-16 (10 went to Butterfly Chaser; 1000 cap)
	{"id": "bear_chaser", "icon": "🐻", "title": "Bear Chaser", "key": "Bears driven off", "at": 1, "xp": 15},
	{"id": "bear_wise", "icon": "🏔", "title": "Bear Wise", "key": "Bears driven off", "at": 5, "xp": 25},
	{"id": "furnisher", "icon": "🌿", "title": "First Furnishing", "key": "Den things", "at": 1, "xp": 10},
	{"id": "home_den", "icon": "🏡", "title": "Home Sweet Den", "key": "Den things", "at": 8, "xp": 30},   # 40 until 2026-12-28 (10 went to Beachcomber)
	{"id": "far_wanderer", "icon": "🧭", "title": "Far Wanderer", "key": "Lands opened", "at": 4, "xp": 25},   # 35 until 2026-12-28 (10 went to Salt on the Wind: a fifth land to open)
	{"id": "butterfly_chase", "icon": "🦋", "title": "Butterfly Chaser", "key": "Butterflies chased", "at": 1, "xp": 10},   # owner 2026-12-16
	{"id": "weathered", "icon": "⛈", "title": "Weathered", "key": "Weathers seen", "at": 5, "xp": 20},
	# The third round (2026-12-16): the campaign by badges, the big land's places, Skyfang.
	{"id": "first_mission", "icon": "🌱", "title": "First Mission", "key": "Missions won", "at": 1, "xp": 10},
	{"id": "ten_missions", "icon": "🌿", "title": "Seasoned", "key": "Missions won", "at": 10, "xp": 20},
	{"id": "whole_tale", "icon": "📜", "title": "The Whole Tale", "key": "Missions done", "at": 25, "xp": 30},   # 40 until 2026-12-28 (10 went to Lighthouse Keeper)
	{"id": "pathfinder", "icon": "🗺", "title": "Pathfinder", "key": "Places found", "at": 25, "xp": 15},
	{"id": "cartographer", "icon": "📍", "title": "Cartographer", "key": "Places found", "at": 150, "xp": 20},
	# 2026-12-17 (den beds): 15 from Cartographer.
	{"id": "fur_bed", "icon": "🌙", "title": "The Softest Den", "key": "Best bed", "at": 3, "xp": 15},
	{"id": "first_meeting", "icon": "👁", "title": "First Encounter", "key": "Encounters", "at": 1, "xp": 10},
	{"id": "tale_gatherer", "icon": "📖", "title": "Tale Gatherer", "key": "Encounters", "at": 30, "xp": 25},   # 30 until 2026-12-28 (5 went to The Marsh King)
	{"id": "secret_finder", "icon": "🔑", "title": "Secret Finder", "key": "Secrets found", "at": 1, "xp": 10},
	{"id": "secret_keeper", "icon": "🗝", "title": "Keeper of Secrets", "key": "Secrets found", "at": 30, "xp": 25},   # 30 until 2026-12-28 (5 went to Beachcomber)
	{"id": "skyfang", "icon": "⛰", "title": "Top of Skyfang", "key": "Skyfang climbed", "at": 1, "xp": 20},
	# The Saltwind Shore (2026-12-28, owner: "add shore badges"): 50 points, taken from six badges above (each line
	# says what it gave); the total stays exactly 1000.
	{"id": "salt_wind", "icon": "🌊", "title": "Salt on the Wind", "key": "Lands opened", "at": 5, "xp": 10},
	{"id": "lighthouse", "icon": "🏝", "title": "Lighthouse Keeper", "key": "Lighthouse reached", "at": 1, "xp": 10},
	{"id": "beachcomber", "icon": "🐚", "title": "Beachcomber", "key": "Shore things found", "at": 12, "xp": 15},
	{"id": "marsh_king", "icon": "🌾", "title": "The Marsh King", "key": "Moose caught", "at": 1, "xp": 15},
	{"id": "quick_five", "icon": "⚡", "title": "Quick Hunters", "key": "Quick missions won", "at": 5, "xp": 0},   # 5 until 2026-12-14: Quick Mission has no Landing line now; its points went to One of Each (1000 cap)
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Most wild wolf packs are families: a mother and father and their young.",
	"Young wolves usually become pack leaders by leaving home, finding a mate and starting their own pack.",
	"Most wolf hunts fail: wolves test a herd and go after the animals that are weak, old or young.",
	"Wolves use scent marks and howls to tell other packs where their land begins.",
	"Elk are the main prey of the wolves in Yellowstone National Park.",
]

## Quotes shown on the Landing, at the start of a hunt, when you go down and at the end.
## [text, who said it]. Gervais and Carlin lines are marked Unknown: no verified source (owner, 2026-11-15).
const QUOTES := [
	["I am not a wolf in sheep's clothing, I'm a wolf in wolf's clothing.", "Unknown"],
	["A gentleman is simply a patient wolf.", "Lana Turner"],
	["There are nights when the wolves are silent and only the moon howls.", "Unknown"],
	["A fox is a wolf who sends flowers.", "Ruth Brown"],
	["All stories are about wolves. All worth repeating, that is. Anything else is sentimental drivel.", "Margaret Atwood"],
	["The lion may be more powerful, but the wolf does not perform in the circus.", "Unknown"],
]
