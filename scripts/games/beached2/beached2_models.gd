extends RefCounted

## Beached 2: which 3D models make up each thing on the island. Models live in
## games/beached2/models/<kit>/ (tools/beached2_models.py copies them from the owner's library):
##   ksurv = Kenney Survival Kit, kpir = Kenney Pirate Kit, knat = Kenney Nature Kit, qpir = Quaternius Pirate Kit,
##   qsurv = Quaternius Survival Pack (FBX), qships = Quaternius Ships Pack (FBX), kwater = Kenney Watercraft Kit.
## A part is [model, x, y, z, turn (degrees round the up axis), size, tilt (degrees, optional), tint (optional)].
##   size > 0: the model is scaled to that HEIGHT in metres; size < 0: to that WIDTH (its longest side on the ground).
##   x, y, z in metres from the thing's own spot (x east, y up, z towards the camera).
## A model name starting with "#" is a shape made in code by the world (see beached2_world.gd `_shape`).

const BASE := "res://games/beached2/models/"

## Built structures (D.CAMP ids). The campfire is its own node (beached2_fire.gd); the hammock is a cloth
## hung between palms A and B (world `_hammock`).
const STRUCT := {
	# "frond_bed": a bedroll and "frond_shelter": a canvas tent, until 2026-12-30; now both are made of fronds (Flora)
	"frond_bed": [["#bed", 0, 0, 0, 0, -2.2], ["#driftwood0", 0, 0, 0.72, 4, -2.0], ["#driftwood2", 0, 0, -0.74, -3, -2.0]],
	"frond_shelter": [["#shelter", 0, 0, 0, 0, 1.95]],
	"crafting_stump": [["knat/stump_roundDetailed", 0, 0, 0, 0, 0.6], ["ksurv/tool-axe", 0.45, 0, 0.15, 40, 0.75, 18.0], ["qsurv/Knife", -0.05, 0.56, 0, 60, 0.30]],
	"rain_catcher": [["#barrel_open", 0, 0, 0, 0, 0.95], ["ksurv/bucket", 0.7, 0, 0.3, 0, 0.4]],
	"drying_rack": [["ksurv/campfire-fishing-stand", 0, 0, 0, 0, 1.5]],
	"fish_trap": [["ksurv/fence", 0, -0.15, 0.6, 0, 0.8], ["ksurv/fence", 0, -0.15, -0.6, 0, 0.8], ["ksurv/fence", 0.6, -0.15, 0, 90, 0.8],
		["ksurv/fence", -0.6, -0.15, 0, 90, 0.8], ["ksurv/fish", 0.1, 0.1, 0, 30, -0.45]],
	"sos_flag": [["kpir/flag-high", 0, 0, 0, 0, 3.4], ["ksurv/rock-sand-a", 0.3, 0, 0.2, 0, 0.35]],
	"garden_plot": [["knat/crops_dirtDoubleRow", 0, 0, 0, 0, -2.2], ["knat/crops_dirtDoubleRow", 0, 0, 1.0, 0, -2.2]],
	"canopy": [["ksurv/structure-canvas", 0, 0, 0, 0, 2.5]],
	"tent": [["ksurv/tent", 0, 0, 0, 180, 2.1]],
	"water_still": [["ksurv/campfire-stand", 0, 0, 0, 0, 1.0], ["ksurv/bottle-large", 0.55, 0, 0.2, 0, 0.6], ["qsurv/Pot_Small", -0.5, 0, 0.3, 0, 0.3]],
	"smokehouse": [["ksurv/structure", 0, 0, 0, 0, 2.6], ["ksurv/fish-large", 0.9, 0.9, 0.9, 90, -0.6]],
	"kiln": [["knat/stone_largeA", 0, 0, 0, 0, 1.1], ["knat/campfire_stones", 0, 0, 0.8, 0, -0.9], ["knat/pot_large", 0.9, 0, 0.5, 0, 0.6], ["qsurv/Pot", -0.9, 0, 0.5, 30, 0.4]],
	"sundial": [["ksurv/rock-flat", 0, 0, 0, 0, -1.3], ["#stick", 0, 0.15, 0, 0, 0.8, 25.0]],
	"raft_section": [["qsurv/Raft", 0, 0.02, 0, 10, -2.8], ["qsurv/Raft_Paddle", 0.3, 0.3, 0.2, 60, -1.6]],
	# 2026-12-16: a chest for the camp stash (+bag space), a bamboo cage for the pet parrot (Nature puts it in)
	"wood_chest": [["ksurv/chest", 0, 0, 0, 15, -0.9]],
	"birdcage": [["#cage", 0, 0, 0, 0, 1.0]],
	"treehouse": [["kpir/structure-platform", 0, 0, 0, 0, -3.0], ["ksurv/structure", 0, 1.05, 0, 0, 2.2], ["knat/grass_leafsLarge", 0.9, 1.05, 1.0, 0, 0.4]],
	"spyglass_tower": [["kpir/tower-watch", 0, 0, 0, 0, 3.4], ["#stick", 0, 3.4, 0, 0, 0.9, 70.0]],
	"shellphone": [["ksurv/signpost", 0, 0, 0, 0, 1.3], ["#shell", 0.1, 1.05, 0.12, 0, 0.3]],
	"coconut_radio": [["ksurv/workbench", 0, 0, 0, 0, 0.9], ["qsurv/Radio", -0.05, 0.9, 0, -15, 0.38], ["#coconut", 0.3, 0.9, 0.1, 0, 0.24], ["#stick", 0.12, 1.1, 0, 0, 0.9, 12.0]],
	"windmill": [["kpir/mast", 0, 0, 0, 0, 5.0], ["#blades", 0, 4.3, 0.35, 0, 3.2]],
	"lighthouse": [["kpir/tower-complete-small", 0, 0, 0, 0, 6.5], ["#lamp", 0, 6.2, 0, 0, 0.5]],
	"glider": [["#wing", 0, 1.1, 0, 20, -3.4], ["#stick", -0.6, 0, 0, 0, 1.1], ["#stick", 0.6, 0, 0, 0, 1.1]],
	"submarine": [["#hull", 0, -0.1, 0, 15, -3.4], ["#stick", 0.3, 0.6, 0, 0, 1.0]],
	"desalinator": [["ksurv/barrel", 0, 0, 0, 0, 1.0], ["ksurv/bottle-large", 0.7, 0, 0.1, 0, 0.6], ["ksurv/bucket", -0.65, 0, 0.3, 0, 0.4],
		["ksurv/metal-panel", 0, 1.0, 0, 0, -1.1, 70.0]],
	"cellar": [["ksurv/floor-hole", 0, 0.02, 0, 0, -1.8], ["ksurv/resource-planks", 1.1, 0, 0.2, 30, -1.0]],
	"museum": [["ksurv/structure-canvas", 0, 0, 0, 0, 2.5], ["ksurv/chest", 0, 0, 0.3, 0, 0.6], ["knat/statue_head", 0.9, 0, 0.6, -20, 0.8]],
	"shrine": [["knat/statue_obelisk", 0, 0, 0, 0, 2.3], ["knat/statue_ring", 0, 0, 0.7, 0, 0.5], ["qpir/Environment_Skulls", -0.7, 0, 0.5, 20, -0.9]],
	# GP09-GP12, 2026-12-16 (the gull on the post is Nature's)
	"slingshot": [["#slingshot", 0, 0, 0, 0, 2.0], ["kpir/bottle", 0.6, 0, 0.5, 30, 0.35], ["kpir/bottle", 0.85, 0, 0.2, 0, 0.35],
		["#barrel", -0.85, 0, 0.3, 0, 0.8]],
	"seagull_post": [["#stick", 0, 0, 0, 0, 2.2], ["ksurv/box", 0, 2.1, 0, 0, 0.35], ["#bell", 0.32, 1.55, 0, 0, 0.3],
		["#stick", 0.18, 1.85, 0, 90, 0.42, 90.0], ["ksurv/rock-sand-a", 0.2, 0, 0.2, 0, 0.35]],
	"arcade": [["#cabinet", 0, 0, 0, 0, 1.8], ["ksurv/resource-planks", 0.95, 0, 0.3, 20, -0.8], ["knat/stump_round", 0, 0, 0.95, 0, 0.45]],
	"cinema": [["#sheet", 0, 0, 0, 0, -2.6], ["knat/log", 0, 0, 1.7, 0, -1.7], ["#candle", -1.45, 0, 0.45, 0, 0.32],
		["#candle", 1.45, 0, 0.45, 0, 0.32], ["#candle", -0.5, 0, 2.2, 0, 0.26]],
}

## What the garden plot grows (added on top of its dirt rows).
const GARDEN := {
	"growing": [["knat/crops_leafsStageA", -0.6, 0.1, 0, 0, 0.3], ["knat/crops_leafsStageA", 0.5, 0.1, 0, 0, 0.3],
		["knat/crops_leafsStageA", -0.6, 0.1, 1.0, 0, 0.3], ["knat/crops_leafsStageA", 0.5, 0.1, 1.0, 0, 0.3]],
	"ready": [["knat/crops_leafsStageB", -0.6, 0.1, 0, 0, 0.5], ["knat/crop_melon", 0.5, 0.1, 0, 0, 0.35],
		["knat/crops_cornStageC", -0.6, 0.1, 1.0, 0, 1.2], ["knat/crop_pumpkin", 0.5, 0.1, 1.0, 0, 0.4]],
}

## Wreck debris on Day 1 (D.DEBRIS ids).
const DEBRIS := {
	"planks": [["ksurv/resource-planks", 0, 0, 0, 25, -1.7], ["ksurv/resource-planks", 0.5, 0.12, 0.3, -40, -1.5], ["ksurv/floor-old", -0.7, 0, 0.5, 15, -1.2]],
	"crate": [["kpir/crate", 0, -0.08, 0, 20, 0.8, 8.0], ["qsurv/Backpack", 0.8, 0, 0.3, -30, 0.5, 12.0]],
	# "barrel": [["ksurv/barrel", 0, -0.06, 0, 0, 1.05, 10.0]],      # an orange oil drum; now a staved barrel (2026-12-30)
	"barrel": [["#barrel", 0, -0.06, 0, 0, 1.05, 10.0]],
	"sailcloth": [["#cloth", 0, 0.03, 0, 15, -2.6], ["kpir/mast", 0.2, 0.1, -0.5, 80, 3.0, 88.0]],
	"oar": [["kpir/tool-paddle", 0, 0.1, 0, 35, 1.9, 86.0]],
}

## Gather spots (D.SPOTS ids): the pieces disappear one by one as the stock runs down.
const SPOTS := {
	# 2026-12-30: real pebbles, driftwood, fallen fronds and kelp made in code (Land.rock, Flora) instead of the
	# kits' orange pyramids, logs and paper leaves
	"stones": [["#pebble1", -0.4, 0, 0.1, 0, -0.42], ["#pebble2", 0.22, 0, -0.15, 40, -0.55], ["#pebble3", 0.62, 0, 0.32, 0, -0.34],
		["#pebble4", -0.05, 0, 0.5, 90, -0.36], ["#pebble5", -0.75, 0, -0.28, 0, -0.32], ["#pebble6", 0.28, 0, 0.42, 200, -0.24],
		["#pebble3", -0.3, 0, -0.42, 130, -0.28], ["#pebble1", 0.05, 0, 0.12, 70, -0.22]],
	"sticks": [["#driftwood0", 0, 0, 0, 20, -1.25], ["#driftwood1", 0.5, 0, 0.3, 70, -1.0], ["#driftwood2", -0.5, 0, 0.25, -30, -1.1],
		["#driftwood1", 0.1, 0.10, 0.1, 150, -0.9]],
	"fronds": [["#frond", -0.2, 0, 0, 15, -2.0], ["#frond", 0.3, 0.05, 0.25, 110, -1.8], ["#frond", 0.1, 0.10, 0.1, 235, -1.7], ["#frond", -0.3, 0.12, 0.35, 310, -1.5]],
	"dry_fronds": [["#dry_frond", -0.2, 0, 0, 30, -1.8], ["#dry_frond", 0.2, 0.05, 0.2, 140, -1.6], ["#dry_frond", 0.0, 0.10, 0.2, 265, -1.5]],
	"shells": [["#shell", -0.4, 0.05, 0, 0, 0.22], ["#shell", 0.2, 0.05, 0.25, 70, 0.18], ["#shell", 0.5, 0.05, -0.2, 140, 0.2],
		["#shell", -0.1, 0.05, -0.35, 200, 0.16], ["#shell", -0.6, 0.05, 0.4, 20, 0.15]],
	# "bamboo": [["knat/crops_bambooStageB", 0, 0, 0, 0, 2.8], ["knat/crops_bambooStageB", 0.7, 0, 0.3, 70, 2.4], ["knat/crops_bambooStageA", -0.6, 0, 0.3, 30, 1.6],
	# 	["knat/crops_bambooStageB", -0.2, 0, -0.6, 140, 3.1]],
	# 2026-12-22: thin canes with leaves, made in code (Land.bamboo); the kit's bamboo was four fat green posts
	"bamboo": [["#bamboo", 0, 0, 0, 0, 4.2], ["#bamboo", 0.55, 0, 0.25, 70, 3.6], ["#bamboo", -0.5, 0, 0.3, 200, 3.0],
		["#bamboo", -0.15, 0, -0.5, 140, 4.6], ["#bamboo", 0.3, 0, -0.35, 300, 3.9]],
	"seaweed": [["#kelp", 0, 0, 0, 0, -1.0], ["#kelp", 0.6, 0, 0.3, 60, -0.8], ["#kelp", -0.6, 0, 0.2, 120, -0.75]],
}

## The daily shore delivery.
const SHORE := [["ksurv/box-open", 0, -0.05, 0, 25, 0.6, 6.0], ["ksurv/bottle", 0.6, 0, 0.2, 0, 0.35, 80.0], ["ksurv/resource-planks", -0.5, 0, 0.3, 60, -1.0]]

## The six palms the game uses: [model, height in metres, turn].
## 2026-12-30: ["#palm<kind>" (Flora.palm, leans to its own east), ...]. A and B lean away from each other, the hammock hangs between.
const PALMS := {"A": ["#palm0", 7.0, 170], "B": ["#palm3", 7.4, -25], "C": ["#palm2", 6.6, 60], "D": ["#palm1", 7.8, -35],
	"E": ["#palm2", 9.2, 300], "F": ["#palm0", 4.6, 20]}
const STUMP := ["knat/stump_round", 0.5]

## Scenery only: scattered with a fixed seed by the world.
const JUNGLE_TREES := ["qpir/Environment_PalmTree_1", "qpir/Environment_PalmTree_2", "qpir/Environment_PalmTree_3",
	"knat/tree_palmTall", "knat/tree_palmBend", "knat/tree_palmDetailedTall", "knat/tree_palm"]
const BUSHES := ["knat/plant_bush", "knat/plant_bushLarge", "knat/plant_bushDetailed", "knat/plant_bushSmall", "knat/plant_flatTall"]
const FLOWERS := ["knat/flower_redA", "knat/flower_yellowA", "knat/flower_purpleA", "knat/grass_leafs", "knat/grass_leafsLarge"]
const ROCKS := ["qpir/Environment_Rock_1", "qpir/Environment_Rock_2", "qpir/Environment_Rock_3", "qpir/Environment_Rock_4", "qpir/Environment_Rock_5"]
const CLIFFS := ["qpir/Environment_Cliff1", "qpir/Environment_Cliff2", "qpir/Environment_Cliff3", "qpir/Environment_Cliff4"]

## Tools held in the right hand while working: pose / job -> [model, length in metres].
const HAND := {"chop": ["ksurv/tool-axe", 0.8], "split_kindling": ["ksurv/tool-axe", 0.8], "dig": ["ksurv/tool-shovel", 1.0],
	"dig_clay": ["ksurv/tool-shovel", 1.0], "plant": ["ksurv/tool-hoe", 1.0]}
