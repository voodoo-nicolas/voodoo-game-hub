extends Control

## Crypt Crawler: a first-person crawl through torch-lit crypts. Walk with the
## left stick, look with the right one (or drag on the view), blast the dead
## with the wand, find the glowing exit on every floor.
## Walls are pixel textures from the shared sprite library, drawn one column per
## ray; floor and ceiling are a shader (FLOOR_SHADER) fed the same camera.
## 2026-12-12: 📖 Story (the Warden of Hollowmere: 4 chapters, 12 floors, a boss per chapter,
## shrine checkpoints, 3 lives per chapter; STORY_TEXT) beside the old endless descent, plus
## weapons (the weapon button in the top bar swaps), keys, spike traps and new monsters.
## 2027-01-01 (owner: "go over and do the graphics. make quests, collectables, everything"):
## Classic is pixel art throughout (crypt_crawler_art.gd: monsters, pickups, the weapon in your hand),
## wall torches light the floor, walls and sprites (the engine's `light`), sparks, a Landing picture
## in the game's own stone; a side quest on every floor (QUEST_TEXT); a chest on every floor and the
## bosses hold the RELICS you keep in the 👑 Relics collection. Skull mode keeps its neon drawings.
## Second pass of 2027-01-01 (owner: "improve the graphics. make more quests variety, add in armor, weapons,
## special items, etc. crafting. improve graphics again"). Graphics: the walls are drawn by the shader too,
## a pixel at a time (VIEW_SHADER; the game still casts a ray per column, but only to tell the shader which
## wall face each column sees and to hide sprites behind walls), with shadows where walls meet floor and
## ceiling, haze in each stone's own colour and a wet floor in the catacombs; a shadow under everything that
## stands, the dead fall apart instead of vanishing, a blow shows its number, dust drifts in the torchlight
## and sparks rise from the torches. Gear: the Forge (the anvil in the top bar, or F) turns what the dead
## and the urns leave into armor, three more weapons, usable items (tap their pictures, or 1-4) and charms.

const CcEngine = preload("res://scripts/games/crypt_crawler/crypt_crawler_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
## Landing menu style: S1 Corner Ghost (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/crypt_crawler/menu_styles.gd")
const HomeKit = preload("res://scripts/games/crypt_crawler/home_kit.gd")
const SpriteLib = preload("res://scripts/games/crypt_crawler/sprite_lib.gd")
const SoundLib = preload("res://scripts/games/crypt_crawler/sound_lib.gd")
## The crypt's own pixel art, made in code (2027-01-01 graphics pass).
const Art = preload("res://scripts/games/crypt_crawler/crypt_crawler_art.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/crypt_crawler/crypt_crawler_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://crypt_crawler_save.json"
## Story progress: chapters unlocked, story finished, the story's difficulty.
const STORY_PATH := "user://crypt_crawler_story.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded

const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const COLS := 120              # rays across the view at least (a narrow window)...
const COLS_MAX := 240          # ...and at most (a wide one): one for every 5 pixels in between
const WALL_X := Color("9b4dff")
const WALL_Y := Color("3a8cff")
const SKULL := Color("ff2bd6")
const WRAITH := Color("29e6ff")
const BRUTE := Color("ff4f9a")
const EXIT := Color("7dff3a")
const BOLT := Color("ffae2b")
const PAUSE_AFTER := 1.8
const DRAG_TURN := 0.0065
const EYE := 0.5               # eye height above the floor (wall units)
const UP := 1.1                # ceiling height above the eye: walls are 1.6 high, like the 64x128 textures
const STEP_EVERY := 0.42       # seconds of walking per footstep

## Every two floors the crypt changes stone: [wall, wall variant, rare wall, floor, ceiling, fog].
const THEMES := [
	["textures/wall_brick_stone_center", "textures/wall_brick_stone_center_depth", "textures/wall_brick_stone_center_banner",
		"textures/floor_stone_pattern", "textures/floor_stone_pattern_small", 8.5],
	["textures/wall_stone", "textures/wall_stone_depth", "textures/wall_brick_small_stone",
		"textures/floor_stone", "textures/floor_stone_trimsheet", 8.0],
	["textures/wall_rock", "textures/wall_rock_structure", "textures/wall_rock",
		"textures/floor_ground_dirt", "textures/floor_ground_dirt", 7.0],
	["textures/wall_brick_sand_center", "textures/wall_brick_sand_center_depth", "textures/wall_brick_sand_center_banner",
		"textures/floor_tiles_sand_small_damaged", "textures/floor_stone_sand_random", 8.5],
]
## Sprite monsters and props: kind -> [sprite id, height, lift off the floor (-1 = hangs from the ceiling)].
## Skulls, wraiths and brutes stay drawn in code (glowing spirits).
const SPRITES := {
	"rat": ["dungeon/rat", 0.24, 0.0],
	"bat": ["gothic/demon_bat", 0.4, 0.5],
	"skeleton": ["gothic/bone_revenant", 0.95, 0.0],
	"specter": ["gothic/shadow_specter", 0.95, 0.06],
	"gargoyle": ["gothic/gargoyle_awakened", 0.85, 0.0],
	"monk": ["gothic/hooded_monk", 0.9, 0.0],
	"skull_pile": ["dungeon/skull_pile", 0.22, 0.0],
	"candelabra": ["gothic/iron_candelabra", 0.8, 0.0],
	"tomb": ["gothic/stone_tomb", 0.3, 0.0],
	"web": ["dungeon/spider_web", 0.45, -1.0],
	"chains": ["dungeon/hanging_chain", 0.9, -1.0],
	"knight": ["gothic/knight_templar", 0.95, 0.0],
	"spore": ["dungeon/glow_mushroom", 0.5, 0.0],
	"warden": ["gothic/bone_revenant", 1.5, 0.0],
	"queen": ["gothic/shadow_specter", 1.45, 0.08],
	"colossus": ["gothic/gargoyle_awakened", 1.5, 0.0],
	"abbot": ["gothic/fallen_angel", 1.5, 0.0],
	"key": ["gothic/silver_key", 0.3, 0.18],
	"shrine": ["gothic/stone_altar", 0.5, 0.0],
	"charge": ["dungeon/magic_crystal", 0.32, 0.04],
	"trap": ["dungeon/spike_trap", 0.22, 0.0],
	# 2027-01-01: "art:<name>" = a picture of crypt_crawler_art.gd (".n" = only its top n rows).
	# Classic draws these; Skull mode keeps the neon skull / wraith / brute / cross / gem / bolt / rings.
	"skull": ["art:skull", 0.36, 0.34],
	"wraith": ["art:wraith", 0.85, 0.1],
	"brute": ["art:brute", 1.1, 0.0],
	"health": ["art:potion", 0.3, 0.03],
	"gem": ["art:gem", 0.22, 0.14],
	"bolt": ["art:fireball", 0.2, 0.4],
	"w_staff": ["art:staff.25", 0.5, 0.06],
	"w_crossbow": ["art:crossbow.19", 0.38, 0.1],
	"w_tome": ["art:tome.13", 0.26, 0.14],
	"wisp": ["art:wisp", 0.3, 0.26],
	"torch": ["dungeon/wall_torch", 0.55, 0.42],
	"chest": ["dungeon/treasure_chest", 0.36, 0.0],
	"candle": ["gothic/votive_candles", 0.2, 0.0],
	"cage": ["dungeon/iron_cage_sm", 0.85, 0.0],
	"exit": ["gothic/crypt_entrance", 1.05, 0.0],
	# Second pass of 2027-01-01: urns, armor plates, what the dead leave, the offering bowl, more props,
	# the three weapons of the Forge.
	"urn": ["art:urn", 0.46, 0.0],
	"urn_broken": ["art:urn_broken", 0.12, 0.0],
	"shard": ["art:shard", 0.26, 0.08],
	"mat_bone": ["art:m_bone", 0.2, 0.05],
	"mat_iron": ["art:m_iron", 0.16, 0.05],
	"mat_essence": ["art:m_essence", 0.24, 0.06],
	"mat_gem": ["art:gem", 0.2, 0.08],
	"bowl": ["dungeon/cauldron", 0.42, 0.0],
	"lost": ["art:wisp", 0.3, 0.3],
	"pillar": ["gothic/pillar", 1.6, 0.0],
	"barrel": ["dungeon/barrel", 0.42, 0.0],
	"vine": ["dungeon/hanging_vine", 0.8, -1.0],
	"rack": ["dungeon/weapon_rack", 0.62, 0.0],
	"w_maul": ["art:maul.27", 0.5, 0.06],
	"w_scepter": ["art:scepter.23", 0.46, 0.06],
	"w_cannon": ["art:cannon.19", 0.34, 0.1],
}
## Things that throw no shadow on the floor: they hang, glow, lie flat or are light themselves.
const NO_SHADOW := ["torch", "web", "chains", "vine", "bolt", "wisp", "lost", "exit", "urn_broken", "trap", "skull_pile", "candle"]
## Drawn as neon lines in Skull mode, as before the 2027 graphics pass.
const NEON_KINDS := ["skull", "wraith", "brute", "health", "gem", "bolt", "exit"]
## The weapon in your hand (Classic): [height as a share of the view, where across the view, lean in radians].
## Kept low and to the right, its tip beside the crosshair: the weapon never hides what you aim at.
# (until the second pass of 2027-01-01 only the first four)
const HAND := {"wand": [0.42, 0.74, -0.24], "staff": [0.54, 0.76, -0.2], "crossbow": [0.36, 0.5, 0.0], "tome": [0.3, 0.64, -0.08],
	"maul": [0.58, 0.72, -0.16], "scepter": [0.46, 0.73, -0.2], "cannon": [0.38, 0.5, 0.0]}
## Sparks when a monster is hit or falls: bone, spirit blue, blood red, stone, spores, fur.
const SPARK_COLORS := {
	"skull": Color("e8e0cc"), "skeleton": Color("e8e0cc"), "warden": Color("e8e0cc"),
	"wraith": Color("9fe4f2"), "specter": Color("b59cff"), "queen": Color("b59cff"),
	"brute": Color("d8321e"), "gargoyle": Color("9a98a2"), "colossus": Color("9a98a2"), "knight": Color("b4bcc4"),
	"spore": Color("5ad05a"), "rat": Color("8a5a2b"), "bat": Color("6a4a8a"), "monk": Color("8a5a2b"), "abbot": Color("ffc845"),
	"urn": Color("c47a4a"), "bomb": Color("ff8a3c"), "cannon": Color("ff8a3c"),
}
## What the torches on the walls add to the light: warm in Classic, magenta in Skull mode.
const TORCH_CLASSIC := Color(1.0, 0.6, 0.28)
const TORCH_VOODOO := Color(0.95, 0.3, 1.0)
const FX_MAX := 90             # sparks alive at once
const MOTES := 36              # specks of dust drifting in the torchlight
const GHOST_LIFE := 0.38       # seconds a fallen monster takes to fall apart
const FLOAT_LIFE := 0.7        # seconds a blow's number floats up
const NOTE_LIFE := 2.0         # seconds a line about what you just picked up stays
## Haze in the distance and how wet the floor is, for each of THEMES: the ossuary's grey dust, the
## catacombs' cold damp (puddles), the caverns' green, the temple's warm sand.
const THEME_FOG := [Color(0.04, 0.034, 0.045), Color(0.018, 0.04, 0.06), Color(0.02, 0.046, 0.03), Color(0.06, 0.044, 0.02)]
const THEME_WET := [0.0, 1.0, 0.3, 0.0]
const RELIC_SHOW := 3.4        # seconds a found relic is held up

## Side quests (engine QUESTS): what the floor asks of you.
const QUEST_TEXT := {
	"candles": "Light the candles",
	"rescue": "Free the caged soul",
	"hunt": "Destroy the %s",
	"gems": "Gather every soul gem",
	"swift": "Reach the way out in time",
	"purge": "Leave no monster standing",
	# Second pass of 2027-01-01 (offering: how many, of what; careful: how many blows).
	"urns": "Smash the burial urns",
	"bounty": "Slay the champion",
	"offering": "Bring %d × %s to the bowl",
	"guide": "Find the lost soul",
	"careful": "Take no more than %d blows",
}
const QUEST_GUIDE_OUT := "Lead the soul to the way out"
## The Forge's pages and what each thing it makes does (engine RECIPES; names in the engine's tables).
const FORGE_TAB_NAMES := ["Armor", "Weapons", "Items", "Charms"]
const RECIPE_TEXT := {
	"bonemail": "Takes 40% of every blow. 60 points.",
	"plate": "Takes half of every blow. 100 points.",
	"shroud": "Takes half of every blow and mends itself. 80 points.",
	"mend": "Gives 40 armor points back.",
	"maul": "Crushes what stands right before you. Never runs out.",
	"scepter": "Its cold slows whatever it hits.",
	"cannon": "Its shot bursts and burns all around.",
	"charges": "Charges for the weapon in your hand.",
	"elixir": "Drink it for 50 health.",
	"bomb": "Burns every monster near you.",
	"eye": "Shows the whole floor on the map.",
	"bell": "Every monster stands still for 5 seconds.",
	"vial": "25 more health for the whole run.",
	"boots": "You walk faster for the whole run.",
	"sigil": "The wand hits twice as hard.",
}
## Pictures (crypt_crawler_art.gd) of what you carry.
const MAT_ART := {"bone": "m_bone", "iron": "m_iron", "essence": "m_essence", "gem": "gem"}
const ARMOR_ART := {"coat": "a_coat", "bonemail": "a_bone", "plate": "a_plate", "shroud": "a_shroud"}
const GEAR_ART := {"elixir": "i_elixir", "bomb": "i_bomb", "eye": "i_eye", "bell": "i_bell"}
const CHARM_ART := {"vial": "c_vial", "boots": "c_boots", "sigil": "c_sigil"}
const OLD_WEAPONS := ["wand", "staff", "crossbow", "tome"]   # these have a neon drawing for Skull mode
const MONSTER_NAMES := {"skull": "skulls", "rat": "rats", "bat": "bats", "wraith": "wraiths", "skeleton": "skeletons",
	"brute": "brutes", "specter": "specters", "gargoyle": "gargoyles", "monk": "monks", "knight": "knights"}
## Relics of Hollowmere (original, 2027-01-01), four to a chapter: "floor" = the chest on that story
## floor (0-11) holds it, "boss" = that guardian drops it. Endless chests sometimes hold one of the
## stone's chapter too. Kept in the story file ("relics"), so they follow the account.
const RELICS := [
	{"id": "lantern", "art": "r_lantern", "ch": 0, "floor": 0, "name": "The First Warden's Lantern",
		"lore": "It burned for three hundred years, and went out the night the bell rang."},
	{"id": "flute", "art": "r_flute", "ch": 0, "floor": 1, "name": "Bone Flute",
		"lore": "The gravediggers played it so the dead would know the living meant no harm."},
	{"id": "ring", "art": "r_ring", "ch": 0, "floor": 2, "name": "Gravekeeper's Ring",
		"lore": "It opened every door of the ossuary. Most of those doors are gone now."},
	{"id": "crown", "art": "r_crown", "ch": 0, "boss": "warden", "name": "The Bone Warden's Crown",
		"lore": "The crypt's old guard wore it on duty, and never left its post, not even after death."},
	{"id": "chalice", "art": "r_chalice", "ch": 1, "floor": 3, "name": "Drowned Chalice",
		"lore": "Still full of cold water. It never spills, however you turn it."},
	{"id": "beads", "art": "r_beads", "ch": 1, "floor": 4, "name": "Chanting Beads",
		"lore": "The monks counted their prayers on them. The count is long past a million."},
	{"id": "tideglass", "art": "r_tideglass", "ch": 1, "floor": 5, "name": "Tide Glass",
		"lore": "Its sand runs upward whenever the catacombs flood."},
	{"id": "mask", "art": "r_mask", "ch": 1, "boss": "queen", "name": "The Shadow Queen's Mask",
		"lore": "There was never a face behind it, only more shadow."},
	{"id": "sporelamp", "art": "r_sporelamp", "ch": 2, "floor": 6, "name": "Spore Lamp",
		"lore": "A glowing cap sealed in glass. The miners read by its light."},
	{"id": "dagger", "art": "r_dagger", "ch": 2, "floor": 7, "name": "Fallen Knight's Dagger",
		"lore": "Sworn to guard the way down. The oath never said against whom."},
	{"id": "heartroot", "art": "r_heartroot", "ch": 2, "floor": 8, "name": "Heartroot",
		"lore": "A knot of the great root. It is warm, and it beats slowly."},
	{"id": "eye", "art": "r_eye", "ch": 2, "boss": "colossus", "name": "Eye of the Colossus",
		"lore": "A stone eye the size of a fist. It still turns to follow you."},
	{"id": "sundisc", "art": "r_sundisc", "ch": 3, "floor": 9, "name": "Temple Sun Disc",
		"lore": "Gold from before the abbey. The sun on it has a tired face."},
	{"id": "book", "art": "r_book", "ch": 3, "floor": 10, "name": "The Abbot's Book of Hours",
		"lore": "Every page shows the same hour: midnight."},
	{"id": "seal", "art": "r_seal", "ch": 3, "floor": 11, "name": "The Founder's Seal",
		"lore": "Hollowmere's founder pressed it under one word: forever."},
	{"id": "bellshard", "art": "r_bellshard", "ch": 3, "boss": "abbot", "name": "Shard of the Bell",
		"lore": "A piece of the cracked bell. Hold it to your ear and it still hums."},
]
const ENDLESS_RELIC_CHANCE := 0.4   # an endless chest holds a relic you lack this often
## Weapon colours (the bolt, the pickup, the weapon in hand) and their HUD icons.
const WEAPON_COLORS := {"wand": Color("ffae2b"), "staff": Color("ff5a1e"), "crossbow": Color("e8e4d8"), "tome": Color("7fd8ff"),
	"maul": Color("c8ccd4"), "scepter": Color("9fe0ff"), "cannon": Color("ff8a3c")}
const WEAPON_ICONS := {"wand": "🔮", "staff": "🔥", "crossbow": "🏹", "tome": "⚡", "maul": "🔨", "scepter": "❄", "cannon": "💥"}
const BOSS_NAMES := {"warden": "The Bone Warden", "queen": "The Shadow Queen", "colossus": "The Stone Colossus", "abbot": "The Hollow Abbot"}
const CHAPTER_NAMES := ["The Ossuary", "The Drowned Catacombs", "The Root Caverns", "The Sunken Temple"]
const CHAPTER_SUBS := [
	"Floors 1-3 · the Bone Warden",
	"Floors 4-6 · the Shadow Queen",
	"Floors 7-9 · the Stone Colossus",
	"Floors 10-12 · the Hollow Abbot",
]
## The story, told on a card at the start of each chapter and at the end (original, 2026-12-12).
const STORY_INTRO := "For three hundred years the Wardens of Hollowmere kept the crypt under the old abbey shut. Last night its bell rang by itself, at midnight, from deep under the ground. By morning the graves stood open.\n\nYou are the last Warden. Take your grandmother's wand, go down, and find out who is ringing the bell."
const STORY_TEXT := [
	"The first halls are old brick and bone. The dead here are restless, not yet angry. Something big walks the lowest hall: the Bone Warden, the crypt's old guard, who now serves whoever rings the bell.",
	"Below the ossuary the catacombs are cold and wet. Shadows slip through the walls, and monks who vanished a hundred years ago still walk here, chanting. Their Shadow Queen waits at the bottom.",
	"The crypt gives way to raw rock, split by roots of something growing far below. Glowing spore caps burst when you pass. Fallen knights guard the way down, and a Stone Colossus guards the knights.",
	"At the bottom lies a temple older than the abbey, its sandstone halls lit by the bell's cold glow. The Hollow Abbot rings it: the founder of Hollowmere, who wanted to live forever and nearly did.",
]
const STORY_END := "The Abbot falls and the bell cracks in two. Up above, the graves close and the morning is quiet.\n\nThe Wardens of Hollowmere have kept their promise once more. The crypt still goes deeper, though: Endless is waiting."

const GARGOYLE_STONE := "gothic/gargoyle"   # a gargoyle before it wakes
## Classic = warm torchlight; Voodoo = cold violet light plus the old neon edges.
const TINT_CLASSIC := Color(1.0, 0.86, 0.68)
const TINT_VOODOO := Color(0.72, 0.58, 1.0)

## (until the second pass of 2027-01-01 this was FLOOR_SHADER: floor and ceiling only, the walls were
##  120 texture strips drawn by the game. Those strips showed as steps along every wall edge, and a
##  wall could only be lit a whole strip at a time.)
## One pass draws the whole crypt. For each pixel: col_tex (a texel per ray the game cast: r = the x
## or y the wall face lies on, g = 0 for a face across x, 1 across y, b = where between this ray and
## the next the face ends) says which face the pixel's own ray meets; where exactly follows from
## the face's line, so walls are exact to the pixel and their edges fall between the rays.
## light_tex: r = torchlight (the engine's `light`), g = 1 in wall cells; read smoothly, g near a
## wall is the shadow where floor, ceiling and walls meet.
const VIEW_SHADER := """shader_type canvas_item;
uniform sampler2D floor_tex : filter_nearest, repeat_enable;
uniform sampler2D ceil_tex : filter_nearest, repeat_enable;
uniform sampler2D wall_a : filter_nearest, repeat_disable;
uniform sampler2D wall_b : filter_nearest, repeat_disable;
uniform sampler2D wall_c : filter_nearest, repeat_disable;
uniform sampler2D col_tex : filter_nearest, repeat_disable;
uniform float cols = 120.0;
uniform float walls_on = 0.0;
uniform vec2 view_size = vec2(720.0, 800.0);
uniform float horizon = 400.0;
uniform float proj = 560.0;
uniform float eye = 0.5;
uniform float up = 1.1;
uniform vec2 cam_pos;
uniform vec2 cam_dir = vec2(1.0, 0.0);
uniform vec2 cam_plane = vec2(0.0, 0.66);
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform float fog = 8.0;
uniform vec3 fog_col = vec3(0.0);
uniform vec2 exit_cell = vec2(-9.0);
uniform float time = 0.0;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float map_size = 15.0;
uniform vec3 torch_col = vec3(1.0, 0.6, 0.28);
uniform float torch_k = 0.0;
uniform float wet = 0.0;
uniform float level_seed = 1.0;
uniform vec3 neon_x = vec3(0.0);
uniform vec3 neon_y = vec3(0.0);
uniform float neon_k = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = UV * view_size;
	float camx = 2.0 * px.x / view_size.x - 1.0;
	vec2 ray = cam_dir + cam_plane * camx;
	float wd = 1000000.0;
	float side = 0.0;
	float plane = 0.0;
	if (walls_on > 0.5) {
		float fx = px.x / view_size.x * cols - 0.5;
		int last = int(cols) - 1;
		int i0 = clamp(int(floor(fx)), 0, last);
		int i1 = clamp(int(floor(fx)) + 1, 0, last);
		vec4 ca = texelFetch(col_tex, ivec2(i0, 0), 0);
		vec4 cb = texelFetch(col_tex, ivec2(i1, 0), 0);
		vec4 pick = (ca.rg == cb.rg || fract(fx) < ca.b) ? ca : cb;
		plane = pick.r;
		side = pick.g;
		float den = side < 0.5 ? plane - cam_pos.x : plane - cam_pos.y;
		float rc = side < 0.5 ? ray.x : ray.y;
		if (abs(rc) > 0.00001 && den / rc > 0.0) {
			wd = den / rc;
		}
	}
	float top = horizon - proj * up / wd;
	float bot = horizon + proj * eye / wd;
	vec3 c;
	float dist;
	if (px.y >= top && px.y <= bot) {
		dist = wd;
		vec2 hp = cam_pos + ray * wd;
		float u = side < 0.5 ? fract(hp.y) : fract(hp.x);
		float v = clamp((px.y - top) / max(bot - top, 0.001), 0.0, 0.999);
		vec2 cell = side < 0.5 ? vec2(ray.x > 0.0 ? plane : plane - 1.0, floor(hp.y)) : vec2(floor(hp.x), ray.y > 0.0 ? plane : plane - 1.0);
		float which = floor(hash(cell + vec2(level_seed * 7.13, level_seed * 3.7)) * 23.0);
		vec2 wuv = vec2(u, v);
		vec3 tex;
		if (which < 1.0) {
			tex = textureLod(wall_c, wuv, 0.0).rgb;
		} else if (which < 6.0) {
			tex = textureLod(wall_b, wuv, 0.0).rgb;
		} else {
			tex = textureLod(wall_a, wuv, 0.0).rgb;
		}
		float face = side < 0.5 ? 1.0 : 0.78;
		float own = clamp(1.25 - wd / fog, 0.04, 1.0) + flash * clamp(1.0 - wd / 5.0, 0.0, 1.0);
		vec2 lp = hp;
		if (side < 0.5) {
			lp.x = plane + (ray.x > 0.0 ? -0.5 : 0.5);
		} else {
			lp.y = plane + (ray.y > 0.0 ? -0.5 : 0.5);
		}
		vec4 lm = textureLod(light_tex, lp / map_size, 0.0);
		float h = 1.0 - v;
		float tl = lm.r * torch_k * face * (1.14 - 0.55 * abs(h - 0.45));
		vec3 lightc = mix(tint * own * face, (side < 0.5 ? neon_x : neon_y) * own * face, neon_k);
		lightc = min(lightc + torch_col * tl, vec3(1.35));
		float ao = mix(0.5, 1.0, smoothstep(0.0, 0.14, h)) * mix(0.7, 1.0, smoothstep(0.0, 0.22, 1.0 - h));
		ao *= 1.0 - 0.42 * smoothstep(0.2, 0.5, lm.g);
		c = tex * lightc * ao;
	} else {
		float dy = px.y - horizon;
		bool is_floor = dy > 0.0;
		float d = (is_floor ? eye : up) * proj / max(abs(dy), 0.5);
		dist = d;
		vec2 w = cam_pos + ray * d;
		c = is_floor ? textureLod(floor_tex, fract(w), 0.0).rgb : textureLod(ceil_tex, fract(w), 0.0).rgb * 0.7;
		float own = clamp(1.25 - d / fog, 0.04, 1.0) + flash * clamp(1.0 - d / 5.0, 0.0, 1.0);
		vec4 lm = textureLod(light_tex, w / map_size, 0.0);
		float tl = lm.r * torch_k * (is_floor ? 1.0 : 0.8);
		float ao = 1.0 - 0.5 * smoothstep(0.12, 0.5, lm.g);
		c *= min(tint * own + torch_col * tl, vec3(1.35)) * ao;
		if (is_floor && wet > 0.0) {
			float pud = smoothstep(0.5, 0.64, vnoise(w * 1.6 + vec2(level_seed * 5.0))) * wet;
			vec3 sheen = (tint * own * 0.3 + torch_col * tl) * (0.8 + 0.2 * sin(time * 1.3 + w.x * 3.0 + w.y * 2.0));
			c = mix(c, c * 0.4 + sheen * 0.32, pud);
		}
		if (is_floor && floor(w) == exit_cell) {
			c = mix(c, vec3(0.45, 1.0, 0.25), 0.3 + 0.15 * sin(time * 4.0));
		}
	}
	c += fog_col * (1.0 - clamp(1.25 - dist / fog, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
"""

const LOOK_PATH := "user://crypt_crawler_look.json"
## Torch colours a subscriber can pick (looks only: all three are equally bright). Skull mode keeps its violet.
const TORCHES := [["Classic", TINT_CLASSIC], ["Emerald", Color(0.62, 1.0, 0.74)], ["Ice", Color(0.72, 0.9, 1.0)]]
var torch := 0                # ⚙ Options (subscribers)
var pad_room: MarginContainer
var plane_k := 1.0            # how much wider than a phone the view looks (a wide window sees more to the sides)
var info = null  # GameInfo; null on apps without it, so guard every use
var cloud: Node = null  # CloudSave: Story chapters reached follow the account
var home  # HomeKit
var engine
var started := false
var held: Dictionary = {}
var drag_turn: float = 0.0
var after: float = 0.0
var banner := ""
var flash_t: float = 0.0
var walk_t: float = 0.0
var zbuf: PackedFloat32Array = PackedFloat32Array()
## Second pass of 2027-01-01: the rays of this frame for the shader, four numbers a ray (the wall
## face's plane, its side, where between this ray and the next the face ends, unused).
var cols: int = COLS
var col_data: PackedFloat32Array = PackedFloat32Array()
var col_img: Image
var col_tex: ImageTexture
var walls_in_shader := false   # false when a wall picture is missing: the game draws strips as before
var ghosts: Array = []         # the dead falling apart: {"pos", "kind", "t"}
var floaters: Array = []       # numbers over a blow: {"p", "h", "text", "col", "t"}
var notes: Array = []          # what you just picked up: {"text", "art", "t"}
var motes: Array = []          # dust in the torchlight: {"p", "h", "v", "vh"}
var gear_rects: Dictionary = {}   # usable item -> where its picture is drawn on the view (a tap uses it)
var forge_told: int = 0        # times this run the game said the Forge can make something
var forge_can := false
var view_drag_index: int = -2
var skin := "classic"
var tint := TINT_CLASSIC
var proj: float = 500.0        # pixels for one wall unit at distance 1
var theme_i: int = -1
var wall_tex: Array = []       # this theme's three wall textures
var fog: float = 8.0
var step_t: float = 0.0
var big_map := false           # the Pad's map pill shows the map large
var floor_rect: ColorRect
var floor_mat: ShaderMaterial
var pause_btn: Button

var view: Control
var score_label: Label
var hud_label: Label
var end_dialog: Control
var weapon_btn: Button
var story_card: Control        # the story's own card over the view (play waits under it)
var story_title: Label
var story_body: Label
var story_then: Callable       # what Continue does
var toast := ""                # a short line over the view (sealed exit, new weapon...)
var toast_t: float = 0.0
var toast_q: Array = []        # lines waiting their turn: [text, seconds]
var torch_col := TORCH_CLASSIC
var torch_k: float = 0.6       # how strong the wall torches are this frame (they flicker)
var light_tex: ImageTexture    # the engine's `light` as a picture for the floor shader
var light_seen: int = -1       # the engine's light_rev that picture was made from
var fx: Array = []             # sparks in the crypt: {"p", "h", "v", "vh", "t", "life", "col", "sz"}
var shake_t: float = 0.0       # the view jolts when you are hit
var relic_show := ""           # the relic just found, held up over the view
var relic_t: float = 0.0
var relic_note: Label          # the Relics card's line about the relic tapped
var logo_node: Control         # the Landing picture (the kit's LogoArt), redrawn so its torches flicker

func _ready() -> void:
	preload("res://scripts/games/crypt_crawler/crypt_crawler_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CcEngine.new()
	engine.reset(1)
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		torch = clampi(int(look.get("torch", 0)), 0, TORCHES.size() - 1)
	zbuf.resize(COLS)
	col_data.resize(COLS * 4)
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("crypt_crawler", STORY_PATH, _cloud_score)
		add_child(cloud)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and home:
			held.clear()
			_close_forge()
			home.pause()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_close_forge()   # Android back: out of the Forge (the kit then shows its pause menu)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	pause_btn = Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	hud_label = Label.new()
	hud_label.custom_minimum_size = Vector2(240, 64)   # 170 until the second pass of 2027-01-01 (armor is shown too)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hud_label)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 38)
	score_label.add_theme_color_override("font_color", EXIT.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(EXIT, 0.45))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	# The Forge (second pass of 2027-01-01): its anvil is bright when there is something you can make.
	forge_btn = Button.new()
	forge_btn.custom_minimum_size = Vector2(76, 64)
	forge_btn.add_theme_font_size_override("font_size", 28)
	forge_btn.focus_mode = Control.FOCUS_NONE
	forge_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if Art.has("anvil"):
		forge_btn.icon = Art.texture("anvil")
		forge_btn.expand_icon = true
		forge_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		forge_btn.text = "🔨"
	forge_btn.tooltip_text = tr("The Forge")
	HomeKit.bare_button(forge_btn, Color("ffc845"))
	forge_btn.pressed.connect(_open_forge)
	bar.add_child(forge_btn)
	# The weapon in hand and its charges; a tap swaps to the next one you carry.
	weapon_btn = Button.new()
	weapon_btn.custom_minimum_size = Vector2(150, 64)
	weapon_btn.add_theme_font_size_override("font_size", 22)
	weapon_btn.focus_mode = Control.FOCUS_NONE
	HomeKit.bare_button(weapon_btn, Color.WHITE)
	weapon_btn.pressed.connect(_switch_weapon)
	bar.add_child(weapon_btn)

	var vm := MarginContainer.new()
	vm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vm.add_theme_constant_override("margin_left", 8)
	vm.add_theme_constant_override("margin_right", 8)
	root.add_child(vm)
	var stage := Control.new()
	stage.clip_contents = true
	vm.add_child(stage)
	floor_rect = ColorRect.new()
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIEW_SHADER
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = sh
	floor_rect.material = floor_mat
	stage.add_child(floor_rect)
	floor_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = Control.new()
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel-art walls and sprites
	view.draw.connect(_draw_view)
	view.gui_input.connect(_on_view_input)
	stage.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cm := MarginContainer.new()
	pad_room = cm
	cm.add_theme_constant_override("margin_bottom", 28)
	cm.add_theme_constant_override("margin_top", 4)
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_right", 12)
	root.add_child(cm)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 20)
	cm.add_child(controls)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	controls.add_child(pad)
	for spec in [["⟲", "tl"], ["▲", "fw"], ["⟳", "tr"], ["◀", "sl"], ["▼", "bk"], ["▶", "sr"]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(100, 88)
		b.add_theme_font_size_override("font_size", 40)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("sfx", "")
		b.button_down.connect(_hold.bind(spec[1], true))
		b.button_up.connect(_hold.bind(spec[1], false))
		pad.add_child(b)
	var fire := Button.new()
	fire.text = "✴\n" + tr("Fire")
	fire.custom_minimum_size = Vector2(190, 184)
	fire.add_theme_font_size_override("font_size", 32)
	fire.focus_mode = Control.FOCUS_NONE
	fire.set_meta("sfx", "")
	HomeKit.style_button(fire, BOLT)
	fire.button_down.connect(_hold.bind("fire", true))
	fire.button_up.connect(_hold.bind("fire", false))
	controls.add_child(fire)

	if ResourceLoader.exists(PAD_PATH):
		controls.visible = false                    # the shared Pad draws the stick and the button
		resized.connect(_layout)
	_build_story_card()
	_build_forge()
	end_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _restart})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	_find_over_buttons()
	_bare_dialog()
	if ResourceLoader.exists(PAD_PATH):
		_add_pad()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in DIFF_NAMES.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard"][i], "row": "diff",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S1 Corner Ghost; colours analogous torchlight amber/orange/red.
		"landing": "ghost",
		"landing_style": MenuStyles,
		"title_font": "res://games/crypt_crawler/title.ttf",
		"title_colors": [Color("ffc845"), Color("ff7a1e"), Color("d8321e")],
		"landing_colors": [Color("0c0806"), Color("241510")],
		"menu_color": Color("ff7a1e"),
		"retro": false,   # until 2026-12-24 true; both looks set their own light
		"help": HELP,
		"info": info,
		"play_look": "stone", "play_color": Color("8d86a8"),  # STANDARDS §9.8a
		"accent": WALL_X,
		"solo_heading": "Endless",
		# Owner 2026-12-12: a story with levels, checkpoints, weapons and bosses, before the endless descent.
		# (until 2027-01-01: "play": [{"text": "📖  " + tr("Story"), "sub": "Silence the bell under the abbey", "action": _open_story, "card": true}],)
		"play": [{"text": "📖  " + tr("Story"), "sub": "Silence the bell under the abbey", "action": _open_story, "card": true},
			{"text": "👑  " + tr("Relics"), "sub": "What you brought back from the crypt", "action": _open_relics, "card": true, "after": true}],
		"subtitle": "Down into the crypts. Blast the dead, find the way out.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"records": true,       # one 🏆 screen: leaderboard, badges, stats
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _add_torch_options,
		# (until 2026-12-24: "helps": [{"text": "❤ Heal", "how": "Heals you to full health.", "action": _help_heal}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After your last fall, you get back up at the start of the floor (or its lit altar) with full health. Once a run. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board": "Best score",
	})
	add_child(home)
	_layout()
	if info:
		add_child(info)
	# The Landing picture's torches flicker: the tree is paused there, so a timer of its own redraws it.
	var lt := Timer.new()
	lt.wait_time = 0.09
	lt.autostart = true
	lt.process_mode = Node.PROCESS_MODE_ALWAYS
	lt.timeout.connect(_tick_logo)
	add_child(lt)
	_dress_hud()
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)  # beside the score, above the view
	add_child(drawer)

## Tall: the sticks sit under the view. Wide: the view fills the window and the sticks lie over its corners
## (until 2026-12-24 the room under it was kept there too, which left a letterbox slit).
func _layout() -> void:
	if not ResourceLoader.exists(PAD_PATH):
		return
	var wide := size.x > size.y
	pad_room.custom_minimum_size.y = 0.0 if wide else PAD_ROOM
	pad_room.add_theme_constant_override("margin_bottom", 8 if wide else 28)
	if story_card:
		var sm: MarginContainer = story_card.get_child(0)
		sm.add_theme_constant_override("margin_top", 28 if wide else 80)
		sm.add_theme_constant_override("margin_bottom", 24 if wide else 44)
		(sm.get_child(0) as BoxContainer).add_theme_constant_override("separation", 12 if wide else 28)

func _hold(key: String, on: bool) -> void:
	if on:
		held[key] = true
	else:
		held.erase(key)

## The shared Pad (scripts/common/pad/, docs/claude/pad.md). Older apps do not have it and keep the
## on-screen buttons below.
const PAD_PATH := "res://scripts/common/pad/pad_controller.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const PAD_ROOM := 285.0        # height kept free under the playfield for the Pad's stick + button
const LOOK_TURN := 1.25        # the look stick at full tilt turns this much faster than TURN
var touch_pad: Control = null
var pad_twin := false          # twin sticks (walk + look) with Fire between them, pause and map pills
var _pad_held := {"fw": false, "bk": false, "sl": false, "sr": false, "fire": false}

func _add_pad() -> void:
	touch_pad = load(PAD_PATH).new()
	# Apps whose Pad takes a game's own layout (custom_layout) get twin sticks; older ones keep
	# stick + A with turning by dragging the view.
	if "custom_layout" in touch_pad and ResourceLoader.exists(PAD_LAYOUTS_PATH):
		var Layouts = load(PAD_LAYOUTS_PATH)
		touch_pad.custom_layout = Layouts.variant("dual_stick", ["aim", "a", "b"], [
			{"type": "stick", "id": "aim", "side": "right", "off": [200, 190], "r": 130, "knob": 60},
			{"type": "button", "id": "a", "side": "center", "off": [0, 190], "r": 62},
		], "crypt_crawler")
		pad_twin = true
	else:
		touch_pad.layout_override = "stick_4"
	touch_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(touch_pad)
	if pad_twin:
		touch_pad.set_state("info", {"icon": "menu"})
		touch_pad.button_pressed.connect(_on_pad_button)
		pause_btn.visible = false          # the Pad's pause pill does it
	else:
		for part in ["b", "x", "y", "pause", "info"]:
			touch_pad.set_hidden(part, true)   # walk with the stick, fire with A, drag the view to turn
	touch_pad.set_state("a", {"glyph": "bolt", "sub": tr("Fire")})

func _on_pad_button(id: String) -> void:
	if not started:
		return
	match id:
		"pause":
			_on_pause()
		"info":
			big_map = not big_map
			view.queue_redraw()

## The stick walks (forward / back / strafe) and A fires, like the keys do; written only when it
## changes, so the keyboard still works. Turning is still a drag on the view (or Q / E).
func _pad_tick() -> void:
	if touch_pad == null:
		return
	touch_pad.visible = started and not end_dialog.visible and not story_card.visible and not forge_card.visible
	if pad_twin:
		# Walking is read analog in _process; only Fire goes through `held`.
		var f: bool = touch_pad.is_down("a")
		if f != _pad_held.fire:
			_hold("fire", f)
		_pad_held.fire = f
		return
	var v: Vector2 = touch_pad.get_vector("move")
	var now := {"fw": v.y < -0.35, "bk": v.y > 0.35, "sl": v.x < -0.35, "sr": v.x > 0.35, "fire": touch_pad.is_down("a")}
	for k in now:
		if now[k] != _pad_held[k]:
			_hold(k, now[k])
	_pad_held = now

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var map := {KEY_W: "fw", KEY_UP: "fw", KEY_S: "bk", KEY_DOWN: "bk", KEY_A: "sl", KEY_D: "sr",
			KEY_LEFT: "tl", KEY_RIGHT: "tr", KEY_Q: "tl", KEY_E: "tr", KEY_SPACE: "fire"}
		if pad_twin and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			return   # the Pad already reads the arrows as its look stick
		if map.has(event.keycode):
			_hold(map[event.keycode], event.pressed)
		elif event.pressed and event.keycode in [KEY_TAB, KEY_X] and started:
			_switch_weapon()
		elif event.pressed and event.keycode == KEY_F and started:
			if forge_card.visible:
				_close_forge()
			else:
				_open_forge()
		elif event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_4 and started:
			_use_gear(CcEngine.GEAR[event.keycode - KEY_1])

## Dragging sideways on the 3D view turns; a tap on it fires.
func _on_view_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# A tap on the picture of an item you carry uses it (a phone sends the tap as a click too).
		for id in gear_rects:
			if (gear_rects[id] as Rect2).grow(10.0).has_point(event.position):
				_use_gear(str(id))
				view.accept_event()
				return
	if event is InputEventScreenTouch:
		view_drag_index = event.index if event.pressed else -2
	elif event is InputEventScreenDrag:
		drag_turn += event.relative.x * DRAG_TURN
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and view_drag_index == -2:
		drag_turn += event.relative.x * DRAG_TURN

# ---------- game flow ----------

func _new_game(d: int) -> void:
	helped = false
	SaveUtil.delete(SAVE_PATH)
	engine.reset(d)
	_begin()

## Play Again / Restart: the same way down again (a story run restarts its chapter).
func _restart() -> void:
	if engine.mode == "story":
		_new_story(maxi(engine.chapter(), 0))
	else:
		_new_game(engine.diff)

## 📖 Story from `ch` (0-3), told first.
func _new_story(ch: int) -> void:
	helped = false
	SaveUtil.delete(SAVE_PATH)
	engine.reset(int(_story_progress().diff), -1, "story", ch)
	_begin()
	_tell_chapter()

# ---------- story ----------

## relics = ids of RELICS found, quests = story floors (0-11) whose side quest was done (2027-01-01).
static func _story_default() -> Dictionary:
	# (until 2027-01-01: return {"unlocked": 1, "done": false, "diff": 1})
	return {"unlocked": 1, "done": false, "diff": 1, "relics": [], "quests": []}

func _story_progress() -> Dictionary:
	var d = SaveUtil.read(STORY_PATH)
	var out := _story_default()
	if d is Dictionary:
		out.unlocked = clampi(int(d.get("unlocked", 1)), 1, CcEngine.CHAPTERS)
		out.done = bool(d.get("done", false))
		out.diff = clampi(int(d.get("diff", 1)), 0, DIFF_NAMES.size() - 1)
		var rel = d.get("relics", [])
		if rel is Array:
			for r in rel:
				if not _relic(str(r)).is_empty() and not out.relics.has(str(r)):
					out.relics.append(str(r))
		var qs = d.get("quests", [])
		if qs is Array:
			for q in qs:
				if int(q) >= 0 and int(q) < CcEngine.STORY.size() and not out.quests.has(int(q)):
					out.quests.append(int(q))
	return out

func _story_write(p: Dictionary) -> void:
	SaveUtil.write(STORY_PATH, p)
	if cloud:
		cloud.saved()

## [Dec-2026 audit] CloudSave: the Story copy with more chapters wins (finished beats unfinished).
## _story_progress() reads the file fresh, so a pulled copy needs no reload.
func _cloud_score(d: Dictionary) -> int:
	# (until 2027-01-01: return int(d.get("unlocked", 1)) * 10 + (5 if bool(d.get("done", false)) else 0))
	# Chapters first, then the finished story, then relics and quests.
	var rel = d.get("relics", [])
	var qs = d.get("quests", [])
	return int(d.get("unlocked", 1)) * 1000 + (500 if bool(d.get("done", false)) else 0) \
		+ (rel.size() * 10 if rel is Array else 0) + (qs.size() if qs is Array else 0)

## The 📖 Story card on the Landing: the difficulty, then the chapters reached so far.
func _open_story() -> void:
	var parts: Array = home.card("📖 " + tr("Story"))
	var body: Control = parts[1]
	var p := _story_progress()
	body.add_child(HomeKit.label(tr("The Warden of Hollowmere goes down into the crypt to silence the bell. Each chapter: three floors, a shrine checkpoint on every floor, three lives and a boss at the bottom."), 18, Color(1, 1, 1, 0.75), true))
	body.add_child(home.choice_row(DIFF_NAMES, int(p.diff), _story_diff))   # §19f: words with an underline (three boxes until 2026-12-24)
	for i in CcEngine.CHAPTERS:
		var open: bool = i < int(p.unlocked)
		var b := Button.new()
		b.text = ("%d · " % (i + 1)) + tr(CHAPTER_NAMES[i]) + ("" if open else "  🔒")
		b.disabled = not open
		b.custom_minimum_size = Vector2(0, 72)
		b.add_theme_font_size_override("font_size", 24)
		HomeKit.bare_button(b, Color("ffc845"), i == int(p.unlocked) - 1)
		b.pressed.connect(_pick_chapter.bind(i, parts[0]))
		body.add_child(b)
		# (until 2027-01-01: body.add_child(HomeKit.label(tr(CHAPTER_SUBS[i]), 16, Color(1, 1, 1, 0.6), true)))
		var quests_done := 0
		for q in p.quests:
			if int(CcEngine.STORY[int(q)].ch) == i:
				quests_done += 1
		body.add_child(HomeKit.label(tr(CHAPTER_SUBS[i]) + ("   ·   ★ " + tr("Quests: %d of %d") % [quests_done, 3] if open else ""), 16, Color(1, 1, 1, 0.6), true))
	if bool(p.done):
		body.add_child(HomeKit.label("✔ " + tr("Story complete!"), 20, EXIT, true))
	home.show_card(parts[0])

func _story_diff(i: int) -> void:
	var p := _story_progress()
	p.diff = i
	_story_write(p)

func _pick_chapter(i: int, c: Control) -> void:
	home.close_card(c)
	home.play_now(_new_story.bind(i))

func _build_story_card() -> void:
	story_card = ColorRect.new()
	(story_card as ColorRect).color = Color(0.02, 0.01, 0.0, 0.88)
	story_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	story_card.mouse_filter = Control.MOUSE_FILTER_STOP
	story_card.visible = false
	add_child(story_card)
	story_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 40)
	m.add_theme_constant_override("margin_top", 120)
	m.add_theme_constant_override("margin_bottom", 80)
	story_card.add_child(m)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 28)
	m.add_child(box)
	story_title = Label.new()
	story_title.add_theme_font_size_override("font_size", 40)
	story_title.add_theme_color_override("font_color", Color("ffc845"))
	story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ResourceLoader.exists("res://games/crypt_crawler/title.ttf"):
		story_title.add_theme_font_override("font", load("res://games/crypt_crawler/title.ttf"))
	box.add_child(story_title)
	story_body = Label.new()
	story_body.add_theme_font_size_override("font_size", 26)
	story_body.add_theme_color_override("font_color", Color(0.95, 0.9, 0.82))
	story_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_body.custom_minimum_size = Vector2(300, 0)
	# The text scrolls when it is long, so Continue is always on screen (until 2026-12-24 a wide window
	# with large text pushed the button below the edge).
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	story_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_body.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	scroll.add_child(story_body)
	var go := Button.new()
	go.name = "StoryGo"
	go.text = tr("Continue")
	go.custom_minimum_size = Vector2(320, 96)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_size_override("font_size", 30)
	HomeKit.style_button(go, HomeKit.GO)
	go.pressed.connect(_close_story)
	box.add_child(go)

func _show_story(title: String, text: String, then: Callable = Callable()) -> void:
	held.clear()
	story_title.text = title
	story_body.text = text
	story_then = then
	move_child(story_card, -1)   # over the Pad and the dialogs
	story_card.visible = true

func _close_story() -> void:
	story_card.visible = false
	if story_then.is_valid():
		var f := story_then
		story_then = Callable()
		f.call()

## The card for the chapter just begun (the first one opens with the intro).
func _tell_chapter() -> void:
	var ch: int = engine.chapter()
	var title := tr("Chapter %d") % (ch + 1) + "\n" + tr(CHAPTER_NAMES[ch])
	var text := tr(STORY_TEXT[ch])
	if ch == 0:
		text = tr(STORY_INTRO) + "\n\n" + text
	_show_story(title, text)

## A chapter reached is a chapter you can start from on the 📖 Story card.
func _story_unlock(ch: int) -> void:
	var p := _story_progress()
	if ch + 1 > int(p.unlocked):
		p.unlocked = ch + 1
		_story_write(p)

func _story_victory() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var p := _story_progress()
	p.done = true
	p.unlocked = CcEngine.CHAPTERS
	_story_write(p)
	if info:
		info.add("Games played")
		info.add("Story completed")
		info.add("Chapters cleared")
		if not helped:   # a run with a Continue finishes the story, but sets no record
			info.high("Best score", engine.score)
			info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
	_show_story(tr("The bell is silent"), tr(STORY_END), _story_end_dialog)

func _story_end_dialog() -> void:
	var msg := tr("Story complete!") + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Kills: %d") % engine.kills
	if info:
		info.result("win")   # once per story run; it celebrates too
	end_dialog.get_meta("message_label").text = msg + _helped_note()
	_set_over_buttons()
	end_dialog.visible = true

func _switch_weapon() -> void:
	if not started:
		return
	var before: String = engine.weapon
	if engine.switch_weapon() != before:
		_sfx("tap")
		_flash_toast(tr(CcEngine.WEAPON_NAMES[engine.weapon]))
	_update_hud()

## A line over the view. While one is still up, the next waits its turn (two at most).
func _flash_toast(text: String, t: float = 1.6) -> void:
	if toast_t > 0.3 and toast != "" and toast != text:
		if toast_q.size() < 2:
			toast_q.append([text, t])
		return
	toast = text
	toast_t = t

## The floor's side quest, said once as the floor begins.
func _tell_quest() -> void:
	if engine.quest.is_empty() or engine.quest.done or engine.quest.failed:
		return
	_flash_toast(tr("Quest: %s") % _quest_text(), 2.8)

func _quest_text() -> String:
	var q: Dictionary = engine.quest
	if q.is_empty():
		return ""
	var kind: String = str(q.kind)
	var text: String = tr(QUEST_TEXT.get(kind, ""))
	match kind:
		"hunt":
			text = text % tr(MONSTER_NAMES.get(str(q.target), "monsters"))
		"offering":
			text = text % [int(q.need), tr(CcEngine.MAT_NAMES.get(str(q.mat), ""))]
		"careful":
			text = text % int(q.max)
		"guide":
			if bool(q.get("with", false)):
				text = tr(QUEST_GUIDE_OUT)
	return text

## "2/3", or the time left on the sand-glass.
func _quest_count() -> String:
	var q: Dictionary = engine.quest
	if q.is_empty() or q.done or q.failed:
		return ""
	match str(q.kind):
		"swift":
			var left := int(ceilf(engine.quest_time_left()))
			return "  %d:%02d" % [left / 60, left % 60]
		"rescue", "guide", "bounty":
			return ""
		"offering":
			return "  %d/%d" % [mini(int(engine.mats.get(str(q.mat), 0)), int(q.need)), int(q.need)]
		"careful":
			return "  %d/%d" % [int(q.hits), int(q.max)]
	return "  %d/%d" % [int(q.have), int(q.need)]

# ---------- relics ----------

static func _relic(id: String) -> Dictionary:
	for r in RELICS:
		if r.id == id:
			return r
	return {}

## The relic this floor's chest holds ("" = only treasure): the story floor's own; in endless,
## now and then one you lack from the chapter this stone belongs to.
func _chest_relic() -> String:
	var have: Array = _story_progress().relics
	if engine.mode == "story":
		for r in RELICS:
			if int(r.get("floor", -1)) == engine.level - 1 and not have.has(r.id):
				return r.id
		return ""
	if randf() > ENDLESS_RELIC_CHANCE:
		return ""
	var lack: Array = []
	for r in RELICS:
		if r.has("floor") and int(r.ch) == engine.theme_index(THEMES.size()) and not have.has(r.id):
			lack.append(r.id)
	return "" if lack.is_empty() else str(lack[randi() % lack.size()])

## A new relic: kept at once (it stays even if the run ends badly) and held up over the view.
func _give_relic(id: String) -> bool:
	var p := _story_progress()
	if _relic(id).is_empty() or p.relics.has(id):
		return false
	p.relics.append(id)
	_story_write(p)
	relic_show = id
	relic_t = RELIC_SHOW
	_snd("reward/accomplished")
	_snd("impact/bell_heavy", -8.0)
	if info:
		info.high("Relics found", p.relics.size())
	return true

## 👑 Relics on the Landing: the collection by chapter; a tap tells a relic's story, or where a missing one lies.
func _open_relics() -> void:
	_show_relics(_story_progress().relics)

## The card itself, for the relic ids in `have` (the screenshot tools pass a sample: nothing is saved).
func _show_relics(have: Array) -> void:
	var parts: Array = home.card("👑 " + tr("Relics"))
	var body: Control = parts[1]
	body.add_child(HomeKit.label(tr("Relics found: %d of %d") % [have.size(), RELICS.size()], 24, Color("ffc845"), true, true))
	relic_note = HomeKit.label(tr("Every floor hides a chest, and every guardian carries something. Tap a relic to read about it."), 19, Color(1, 1, 1, 0.8), true, true)
	relic_note.custom_minimum_size = Vector2(300, 84)
	body.add_child(relic_note)
	# A wide screen shows the chapters two side by side, so all of them fit without scrolling.
	var grid := GridContainer.new()
	grid.columns = 2 if size.x > size.y else 1
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for ch in CcEngine.CHAPTERS:
		var col := VBoxContainer.new()
		grid.add_child(col)
		col.add_child(HomeKit.label(tr(CHAPTER_NAMES[ch]), 17, Color(1, 1, 1, 0.55), false, true))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		col.add_child(row)
		for r in RELICS:
			if int(r.ch) != ch:
				continue
			var found: bool = have.has(r.id)
			var b := Button.new()
			b.custom_minimum_size = Vector2(104, 92) if size.x > size.y else Vector2(120, 104)
			b.focus_mode = Control.FOCUS_NONE
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.icon = Art.texture(r.art) if found else Art.shadow(r.art)
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = tr(r.name) if found else ""
			HomeKit.bare_button(b, Color("ffc845"))   # §19f: the picture alone, no frame
			b.pressed.connect(_on_relic.bind(r.id, found))
			row.add_child(b)
	home.show_card(parts[0])

func _on_relic(id: String, found: bool) -> void:
	if relic_note == null or not is_instance_valid(relic_note):
		return
	var r := _relic(id)
	if found:
		relic_note.text = tr(r.name) + "\n" + tr(r.lore)
		relic_note.add_theme_color_override("font_color", Color("ffe9b0"))
	else:
		var where: String = tr("The guardian of this chapter carries it.") if r.has("boss") else tr("In the chest on floor %d.") % (int(r.floor) + 1)
		relic_note.text = "? ? ?\n" + where
		relic_note.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_sfx("tap")

func _begin() -> void:
	started = true
	after = 0.0
	banner = ""
	big_map = false
	held.clear()
	tint = _tint()
	end_dialog.visible = false
	story_card.visible = false
	toast_t = 0.0
	toast_q.clear()
	fx.clear()
	shake_t = 0.0
	relic_t = 0.0
	engine.spots.clear()
	engine.gains.clear()
	ghosts.clear()
	floaters.clear()
	notes.clear()
	motes.clear()
	forge_card.visible = false
	forge_told = 0
	forge_can = _can_forge()
	_update_hud()
	_music("lively")
	_tell_quest()

func _update_hud() -> void:
	score_label.text = str(engine.score)
	hud_label.text = tr("Floor %d") % engine.level + "\n♥ %d" % engine.hp
	if engine.armor_kind != "":
		hud_label.text += "   ⛨ %d" % engine.armor
	if engine.mode == "story":
		hud_label.text += "   ✚%d" % engine.lives
	hud_label.add_theme_color_override("font_color", HomeKit.WHITE if engine.hp > 30 else BRUTE)
	var a: int = engine.ammo()
	weapon_btn.text = WEAPON_ICONS[engine.weapon] + " " + ("∞" if a < 0 else str(a))
	# HomeKit.style_button(weapon_btn, WEAPON_COLORS[engine.weapon])   # off 2026-12-24 (§19f): the colour is on the words
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		weapon_btn.add_theme_color_override(key, WEAPON_COLORS[engine.weapon])
	# The anvil lights up when the Forge can make something; the first times the game says so.
	var can := _can_forge()
	if forge_btn:
		forge_btn.modulate = Color(1, 1, 1, 1) if can else Color(1, 1, 1, 0.45)
	if can and not forge_can and started and forge_told < 2:
		forge_told += 1
		_flash_toast(tr("You have enough to forge something."), 2.4)
	forge_can = can

func _process(delta: float) -> void:
	_pad_tick()
	if forge_card.visible:
		_forge_fit()
	if not started or story_card.visible or forge_card.visible:
		return
	delta = minf(delta, 0.05)
	flash_t = maxf(0.0, flash_t - delta)
	toast_t = maxf(0.0, toast_t - delta)
	if toast_t <= 0.0 and not toast_q.is_empty():
		var nx: Array = toast_q.pop_front()
		toast = str(nx[0])
		toast_t = float(nx[1])
	shake_t = maxf(0.0, shake_t - delta)
	relic_t = maxf(0.0, relic_t - delta)
	_step_fx(delta)
	_step_looks(delta)
	if after > 0.0:
		after -= delta
		if after <= 0.0:
			var was_dead: bool = engine.state == "dead"
			engine.next()
			banner = ""
			if engine.state == "over":
				_game_over()
				return
			if engine.state == "victory":
				_story_victory()
				return
			if was_dead and engine.state == "play":
				_flash_toast(tr("Back at the shrine. Lives left: %d") % engine.lives, 2.4)
			elif engine.state == "play" and engine.chapter_start():
				_story_unlock(engine.chapter())
				if info:
					info.add("Chapters cleared")
				_tell_chapter()
			elif engine.state == "play" and engine.boss != null:
				_flash_toast(tr(BOSS_NAMES[engine.boss.kind]) + " " + tr("waits by the exit"), 2.6)
			if not was_dead and engine.state == "play":
				_tell_quest()
			if info and engine.state == "play" and engine.mode == "endless" and not helped:
				info.high("Deepest floor", engine.level)
			_update_hud()
		view.queue_redraw()
		return
	var fwd := (1.0 if held.has("fw") else 0.0) - (1.0 if held.has("bk") else 0.0)
	var strafe := (1.0 if held.has("sr") else 0.0) - (1.0 if held.has("sl") else 0.0)
	var turn := ((1.0 if held.has("tr") else 0.0) - (1.0 if held.has("tl") else 0.0)) * CcEngine.TURN * delta + drag_turn
	drag_turn = 0.0
	if pad_twin and touch_pad:
		var mv: Vector2 = touch_pad.get_vector("move")
		if mv.length() > 0.15:
			fwd = -mv.y
			strafe = mv.x
		var look: float = touch_pad.get_vector("aim").x
		turn += signf(look) * pow(absf(look), 1.6) * CcEngine.TURN * LOOK_TURN * delta   # gentle near the middle for aiming
	if fwd != 0.0 or strafe != 0.0:
		walk_t += delta
		step_t += delta * clampf(Vector2(fwd, strafe).length(), 0.3, 1.0)
		if step_t >= STEP_EVERY:
			step_t = 0.0
			_snd("rpg/footstep", -14.0)
	var ev: Array = engine.step(delta, fwd, strafe, turn, held.has("fire"))
	_handle_events(ev)
	_after_events(ev)

## What the engine's events sound and look like (a step's, or those of an item just used).
func _handle_events(ev: Array) -> void:
	for e in ev:
		match e:
			"fire":
				flash_t = 0.12
				# (until the second pass of 2027-01-01 every weapon sounded the same: _snd("scifi/laser_retro", -6.0))
				match str(engine.weapon):
					"maul":
						_snd("sword/swing_rpg", -2.0)
					"cannon":
						_snd("scifi/low_frequency_explosion", -6.0)
						shake_t = maxf(shake_t, 0.15)
					"scepter":
						_snd("impact/glass_light", -4.0)
					_:
						_snd("scifi/laser_retro", -6.0)
				if engine.weapon != "maul" and engine.weapon != "cannon" and not (ev.has("hit_monster") or ev.has("kill") or ev.has("block") or ev.has("smash")):
					# A miss: sparks where the shot meets the wall.
					var wh: Dictionary = engine.cast(engine.pos, engine.dir(), 30.0)
					_burst(engine.pos + engine.dir() * maxf(0.1, float(wh.dist) - 0.06), 0.5, 5, WEAPON_COLORS[engine.weapon], 0.5, 0.8)
			"hit_monster":
				_snd("impact/soft_medium")
			"kill":
				_snd("scifi/explosion_crunch", -8.0)
				if info:
					info.add("Monsters destroyed")
			"hurt":
				_snd("impact/punch_medium")
				_buzz()
				shake_t = 0.3
			"health":
				_snd("reward/powerup", -4.0)
			"gem":
				_snd("reward/coin_short")
				if info:
					info.add("Soul gems")
			"wake":
				_snd("impact/mining", -2.0)
			"summon":
				_snd("scifi/force_field", -8.0)
			"exit":
				_snd("rpg/door_open")
				banner = tr("Way out! Floor %d cleared") % engine.level
				after = PAUSE_AFTER
				if info:
					info.add("Floors cleared")
					if engine.mode == "story":
						info.high("Story floor", engine.level)
			"dead":
				_snd("jingles/lose_failed", -4.0)
				banner = tr("The crypt claims you…")
				after = PAUSE_AFTER
			"block":
				_snd("impact/metal_light", -4.0)
			"burst":
				_snd("impact/soft_heavy", -2.0)
			"weapon":
				_snd("reward/powerup", -2.0)
				_flash_toast(tr("New weapon: %s") % tr(CcEngine.WEAPON_NAMES[engine.weapon]), 2.4)
			"charge":
				_snd("reward/coin_plingy", -4.0)
			"empty":
				_flash_toast(tr("Out of charges: back to the wand"))
			"key":
				_snd("reward/coin_plingy")
				_flash_toast(tr("The silver key! The exit is open."), 2.2)
			"checkpoint":
				_snd("reward/accomplished", -4.0)
				_flash_toast(tr("Shrine lit: you will come back here"), 2.2)
			"sealed":
				_snd("impact/wood_heavy", -4.0)
				_flash_toast(tr("Sealed. Find the silver key.") if engine.sealed == "key" else tr("Sealed until the guardian falls."), 2.2)
			"boss_down":
				_snd("jingles/win_victory", -4.0)
				_flash_toast(tr("The guardian falls! The exit is open."), 2.6)
				if info:
					info.add("Bosses defeated")
				# Every guardian carries a relic (2027-01-01): the engine's spots say which one just fell.
				for sp0 in engine.spots:
					if str(sp0.what) == "kill":
						for r in RELICS:
							if str(r.get("boss", "")) == str(sp0.kind):
								_give_relic(r.id)
			"trap":
				_snd("impact/metal_heavy", -6.0)
			"chest":
				_snd("rpg/creak", -2.0)
				_snd("rpg/handle_coins", -2.0)
				_burst(_ahead(), 0.3, 14, Color("ffc845"), 0.7, 1.4)
				if info:
					info.add("Chests opened")
				if not _give_relic(_chest_relic()):
					_flash_toast(tr("Treasure! +%d") % CcEngine.CHEST_SCORE, 2.0)
			"candle":
				_snd("rpg/metal_click", -2.0)
				_burst(_ahead(), 0.25, 8, Color("ffc845"), 0.5, 1.2)
			"freed":
				_snd("rpg/metal_latch")
				_burst(_ahead(), 0.4, 16, Color("9fe4f2"), 0.5, 2.2)
				_flash_toast(tr("The soul slips out of the cage, free."), 2.2)
			"quest_step":
				_snd("reward/coin_short", -4.0)
			"quest_done":
				_snd("impact/bell_heavy", -4.0)
				_flash_toast(tr("Quest done! +%d") % (CcEngine.QUEST_SCORE + engine.level * CcEngine.QUEST_SCORE_FLOOR), 2.4)
				if info:
					info.add("Quests completed")
				if engine.mode == "story":
					var sp := _story_progress()
					if not sp.quests.has(engine.level - 1):
						sp.quests.append(engine.level - 1)
						_story_write(sp)
			"quest_fail":
				_snd("rpg/book_close")
				# (until the second pass of 2027-01-01 only the sand-glass could be lost)
				_flash_toast(tr("One blow too many.") if str(engine.quest.get("kind", "")) == "careful" else tr("The sand has run out."), 2.0)
			"smash":
				_snd("impact/glass_medium", -4.0)
			"mat":
				_snd("reward/coin_short", -6.0)
			"shard":
				_snd("rpg/cloth_belt", -2.0)
			"armor_hit":
				_snd("impact/metal_light", -6.0)
			"armor_broke":
				_snd("impact/metal_heavy", -4.0)
				_flash_toast(tr("Your armor is spent."), 2.0)
			"lost_found":
				_snd("reward/accomplished", -6.0)
				_burst(_ahead(), 0.4, 12, Color("9fe4f2"), 0.5, 1.8)
				_flash_toast(tr("The lost soul follows you."), 2.2)
			"offering":
				_snd("impact/bell_heavy", -8.0)
				_burst(_ahead(), 0.4, 16, Color("b59cff"), 0.6, 2.0)
			"bowl_wants":
				_snd("rpg/metal_click", -4.0)
				var bq: Dictionary = engine.quest
				if str(bq.get("kind", "")) == "offering" and not bq.done:
					_flash_toast(tr("The bowl wants %d × %s.") % [int(bq.need), tr(CcEngine.MAT_NAMES.get(str(bq.mat), ""))], 2.2)

## Sparks, numbers and notes for what the engine says just happened; then the HUD and the view.
func _after_events(ev: Array) -> void:
	# Sparks where the engine says something was hit, fell or burst.
	for sp2 in engine.spots:
		var scol: Color = SPARK_COLORS.get(str(sp2.kind), Color("e8e0cc"))
		match str(sp2.what):
			"hit":
				_burst(sp2.pos, 0.5, 5, scol, 0.8, 1.0)
				if int(sp2.get("n", 0)) > 0:
					_float(sp2.pos, 0.95, str(int(sp2.n)), Color("ffe9a0"))
			"kill":
				_burst(sp2.pos, 0.45, 26 if CcEngine.MONSTERS[sp2.kind].get("boss", false) else 14, scol, 1.3, 1.8, 0.045)
				ghosts.append({"pos": sp2.pos, "kind": str(sp2.kind), "t": 0.0})
			"burst":
				if str(sp2.kind) in ["bomb", "cannon"]:
					# Grave fire and the cannon: a big burst, a jolt and a flash of light.
					_burst(sp2.pos, 0.5, 30, scol, 2.6, 2.0, 0.055)
					_burst(sp2.pos, 0.5, 10, Color("fff0a8"), 1.2, 1.2, 0.07)
					shake_t = maxf(shake_t, 0.22)
					flash_t = 0.12
				else:
					_burst(sp2.pos, 0.3, 18, scol, 1.8, 1.6, 0.04)
	engine.spots.clear()
	for g in engine.gains:
		_note_gain(str(g[0]), int(g[1]))
	engine.gains.clear()
	if not ev.is_empty():
		_update_hud()
	view.queue_redraw()

func _game_over() -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := tr("You fell on floor %d.") % engine.level + "\n" + tr("Score: %d") % engine.score + "   ·   " + tr("Kills: %d") % engine.kills
	if engine.mode == "story":
		msg += "\n" + tr("Play Again starts chapter %d again.") % (engine.chapter() + 1)
	msg += _helped_note()
	if info and not helped:   # a run with a Continue never reaches a record: counted at its first end
		info.add("Games played")
		if engine.mode == "endless":
			info.high("Deepest floor", engine.level)
		info.high("Best score (%s)" % DIFF_NAMES[engine.diff], engine.score)
		if info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	_set_over_buttons()
	end_dialog.visible = true

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this round used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

func _over_box() -> Node:
	return end_dialog.get_meta("message_label").get_parent()

## Result card (§19f): only the first button keeps its box; the rest, and anything the app adds later, is bare text.
func _bare_dialog() -> void:
	_bare_dialog_buttons()
	_over_box().child_entered_tree.connect(_on_dialog_child)

func _on_dialog_child(_c: Node) -> void:
	_bare_dialog_buttons.call_deferred()

func _bare_dialog_buttons() -> void:
	var first := true
	for c in _over_box().get_children():
		if c is Button:
			if not first and not c.has_meta("cc_bare"):
				c.set_meta("cc_bare", true)
				HomeKit.bare_button(c, Color.WHITE)
			first = false

func _find_over_buttons() -> void:
	var box := _over_box()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 24, Color(0.85, 0.9, 1.0), true)
	help_out.custom_minimum_size = Vector2(320, 0)
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	help_out.gui_input.connect(_on_help_out_input)
	box.add_child(help_out)
	box.move_child(help_out, over_main.get_index())

func _on_help_out_input(ev: InputEvent) -> void:
	home._help_offer_input(ev)

func _helped_note() -> String:
	return "\n" + tr("Record counted before the Continue.") if helped else ""

func _may_continue() -> bool:
	return not helped and engine.state == "over"

func _can_continue() -> bool:
	return _may_continue() and HomeKit.helps_left(home._game_id()) > 0

func _set_over_buttons() -> void:
	help_out.visible = false
	var n: int = HomeKit.helps_left(home._game_id())
	over_main.text = tr("Continue").to_upper() + "  ❤ %d" % n if _can_continue() else tr("Play Again")
	over_second.text = tr("Play Again") if _can_continue() else tr("❤ Continue")
	over_second.visible = _may_continue()
	over_second.modulate.a = 1.0 if _can_continue() else 0.65

func _on_over_main() -> void:
	if _can_continue():
		home.try_help(_help_continue)
	else:
		_restart()

func _on_over_second() -> void:
	if _can_continue():
		_restart()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true
	end_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score   # room for the lines above
	over_second.visible = false
	end_dialog.visible = true

## Back up with full health, from the floor's start or its lit altar. Once a run.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	_begin()
	_sfx("powerup")
	_save_game()
	return true

# ---------- looks ----------

func _tint() -> Color:
	if skin == "voodoo":
		return TINT_VOODOO
	return TORCHES[torch][1] if HomeKit.full_access() else TINT_CLASSIC

func _relight() -> void:
	tint = _tint()
	view.queue_redraw()

## Quiet effects: the app's Reduce motion switch stills the flicker, the jolt and most sparks.
func _calm() -> bool:
	var st = get_node_or_null("/root/Settings")
	return st != null and "reduce_motion" in st and bool(st.reduce_motion)

## The colour a thing is lit: your own light (`own`, 0..1) plus the wall torches reaching it.
func _lit(own: float, torchlight: float) -> Color:
	var k := torchlight * torch_k
	own *= _own_k()
	return Color(minf(tint.r * own + torch_col.r * k, 1.35), minf(tint.g * own + torch_col.g * k, 1.35), minf(tint.b * own + torch_col.b * k, 1.35))

## Your own light is a little lower by torchlight (Classic), so the pools of light under the wall
## torches stand out; Skull mode keeps its even violet light.
func _own_k() -> float:
	return 1.0 if skin == "voodoo" else 0.84

## A step in front of you: where the sparks of something you just picked up fly.
func _ahead() -> Vector2:
	return engine.pos + engine.dir() * 0.55

## The score in the top bar: gold by torchlight, the old neon green in Skull mode.
func _dress_hud() -> void:
	if score_label == null:
		return
	var col: Color = EXIT if skin == "voodoo" else Color("ffc845")
	score_label.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.6 if skin == "voodoo" else 0.25))
	score_label.add_theme_color_override("font_outline_color", Color(col, 0.45) if skin == "voodoo" else Color(0.25, 0.1, 0.02, 0.9))

# ---------- sparks ----------

## `n` sparks flying out of a point in the crypt (p in cells, h = height above the floor).
func _burst(p: Vector2, h: float, n: int, col: Color, spread: float = 1.0, up: float = 1.2, sz: float = 0.03) -> void:
	if _calm():
		n = n / 3
	for i in n:
		if fx.size() >= FX_MAX:
			fx.pop_front()
		var a := randf() * TAU
		fx.append({"p": p, "h": h, "v": Vector2(cos(a), sin(a)) * randf_range(0.2, 1.0) * spread, "vh": randf_range(0.2, 1.0) * up,
			"t": 0.0, "life": randf_range(0.35, 0.85), "col": col.lerp(Color.WHITE, randf() * 0.35), "sz": sz * randf_range(0.7, 1.4)})

func _step_fx(delta: float) -> void:
	if fx.is_empty():
		return
	var keep: Array = []
	for f in fx:
		f.t += delta
		if f.t >= f.life:
			continue
		f.p += f.v * delta
		# (until the second pass of 2027-01-01 every spark fell: f.vh -= 2.8 * delta)
		f.vh -= float(f.get("g", 2.8)) * delta   # a torch's ember has its own, and rises
		f.h = clampf(f.h + f.vh * delta, 0.0, UP + EYE - 0.04)
		keep.append(f)
	fx = keep

## The looks that live on their own clock: the dead falling apart, numbers, notes, embers, dust.
func _step_looks(delta: float) -> void:
	if not ghosts.is_empty():
		var gk: Array = []
		for g in ghosts:
			g.t += delta
			if g.t < GHOST_LIFE:
				gk.append(g)
		ghosts = gk
	if not floaters.is_empty():
		var fk: Array = []
		for f in floaters:
			f.t += delta
			if f.t < FLOAT_LIFE:
				fk.append(f)
		floaters = fk
	if not notes.is_empty():
		var nk: Array = []
		for n in notes:
			n.t += delta
			if n.t < NOTE_LIFE:
				nk.append(n)
		notes = nk
	if _calm():
		motes.clear()
		return
	# Embers off the torches near you.
	if fx.size() < 50:
		for tch in engine.torches:
			if (tch.pos as Vector2).distance_squared_to(engine.pos) < 49.0 and randf() < delta * 2.4:
				fx.append({"p": tch.pos, "h": 0.98, "v": Vector2(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)), "vh": randf_range(0.25, 0.55),
					"g": -0.15, "t": 0.0, "life": randf_range(0.7, 1.3), "col": Color(1.0, randf_range(0.5, 0.85), 0.2), "sz": 0.016})
	# Dust: a few specks around you, seen only where torchlight falls on them.
	while motes.size() < MOTES:
		motes.append({"p": engine.pos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)), "h": randf_range(0.1, 1.45),
			"v": Vector2(randf_range(-0.07, 0.07), randf_range(-0.07, 0.07)), "vh": randf_range(-0.04, 0.04)})
	for m in motes:
		m.p += m.v * delta
		m.h += m.vh * delta
		if m.h < 0.06 or m.h > 1.5:
			m.vh = -m.vh
		if (m.p as Vector2).distance_squared_to(engine.pos) > 36.0:
			m.p = engine.pos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))

## A number rising from a point in the crypt.
func _float(p: Vector2, h: float, text: String, col: Color) -> void:
	if floaters.size() >= 14:
		floaters.pop_front()
	floaters.append({"p": p + Vector2(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08)), "h": h, "text": text, "col": col, "t": 0.0})

## A line for what the engine says you just got (engine.gains): a plus sign, how many, its name.
func _note_gain(id: String, n: int) -> void:
	var text := ""
	var art := ""
	if CcEngine.MAT_NAMES.has(id):
		text = "+%d %s" % [n, tr(CcEngine.MAT_NAMES[id])]
		art = MAT_ART[id]
	elif id.begins_with("gear:"):
		var gid := id.substr(5)
		text = "+%d %s" % [n, tr(CcEngine.GEAR_NAMES.get(gid, ""))]
		art = GEAR_ART.get(gid, "")
	elif id == "armor":
		text = "+%d %s" % [n, tr("Armor")]
		art = "shard"
	if text == "":
		return
	# The same thing again within a moment: one line, counted together.
	for nt in notes:
		if str(nt.art) == art and float(nt.t) < 0.6:
			nt.n = int(nt.n) + n
			nt.text = text.replace("+%d " % n, "+%d " % int(nt.n))
			nt.t = 0.0
			return
	if notes.size() >= 5:
		notes.pop_front()
	notes.append({"text": text, "art": art, "t": 0.0, "n": n})

## Sparks are small squares (draw_rect costs next to nothing), hidden behind walls like the sprites.
func _draw_fx(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, cw: float) -> void:
	if fx.is_empty():
		return
	var inv := 1.0 / (pl.x * dir.y - dir.x * pl.y)
	for f in fx:
		var rel: Vector2 = f.p - engine.pos
		var depth: float = inv * (-pl.y * rel.x + pl.x * rel.y)
		if depth < 0.12:
			continue
		var sx: float = s.x / 2.0 * (1.0 + inv * (dir.y * rel.x - dir.x * rel.y) / depth)
		var ci := int(sx / cw)
		if ci < 0 or ci >= cols or zbuf[ci] < depth:
			continue
		var px: float = maxf(2.0, f.sz * proj / depth)
		var y: float = horizon + (EYE - f.h) * proj / depth
		c.draw_rect(Rect2(sx - px / 2.0, y - px / 2.0, px, px), Color(f.col, 1.0 - f.t / f.life))

func _add_torch_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Torchlight"))
	var names: Array = []
	for i in TORCHES.size():
		names.append(TORCHES[i][0] if sub or i == 0 else "★ " + tr(TORCHES[i][0]))
	body.add_child(home.choice_row(names, torch if sub else 0, _on_torch))

func _on_torch(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_torch.bind(i))
		return
	torch = i
	SaveUtil.write(LOOK_PATH, {"torch": i})
	_relight()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(4)
	home.play_now(_new_game.bind(1))

func review_over() -> void:
	engine.score = 2100
	engine.state = "over"
	_game_over()

## The 👑 Relics card with a sample collection (box count, screenshots): reads and writes no save.
func review_relics() -> void:
	_show_relics(["lantern", "flute", "crown", "chalice", "beads", "dagger", "sundisc"])

## The Forge with a pack that shows every kind of row (box count, screenshots): in a game started
## by review_play, nothing is saved.
func review_forge() -> void:
	engine.mats = {"bone": 7, "iron": 4, "essence": 2, "gem": 5}
	engine.armor_kind = "coat"
	engine.armor = 25
	engine.gear = {"bomb": 1, "elixir": 2}
	_open_forge()

func review_forge_close() -> void:
	_close_forge()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- the 3D view ----------

func _draw_view() -> void:
	var c := view
	var s := view.size
	if s.x < 10:
		return
	# (until 2027-01-01: var horizon := s.y * 0.5 + sin(walk_t * 9.0) * 3.0)
	var calm := _calm()
	var now := Time.get_ticks_msec() / 1000.0
	var horizon := s.y * 0.5 + sin(walk_t * 9.0) * 3.0 + (0.0 if calm else sin(now * 70.0) * shake_t * 26.0)
	torch_col = TORCH_VOODOO if skin == "voodoo" else TORCH_CLASSIC
	torch_k = 0.8 if calm else 0.8 * (0.9 + 0.1 * sin(now * 11.0) * sin(now * 7.3))
	# Wide: the walls keep a normal height and you see further to the sides (up to about 100 degrees).
	proj = minf(s.x / (2.0 * CcEngine.FOV_PLANE), maxf(s.y * 0.85, s.x / 2.4)) if s.x > s.y else s.x / (2.0 * CcEngine.FOV_PLANE)
	plane_k = s.x / (2.0 * proj * CcEngine.FOV_PLANE)
	_use_theme()
	_use_light()
	var flash := flash_t / 0.12 * 0.35
	var dir: Vector2 = engine.dir()
	var pl: Vector2 = engine.plane() * plane_k
	# Second pass of 2027-01-01: the rays only say what each column sees; the shader draws the walls
	# (until then this function cast COLS rays and drew a strip for each: now _draw_walls_cpu, kept
	# for a pack without its wall pictures).
	_set_cols(clampi(int(s.x / 5.0), COLS, COLS_MAX))
	_cast_columns(dir, pl)
	_feed_floor(s, horizon, flash)
	if skin == "voodoo":
		# Faint neon bands over the floor and ceiling, as the crypt looked before it had stone.
		var phase := fmod(walk_t * 2.6, 1.0)
		for i in 8:
			var d := 1.0 + i - phase
			var y := horizon + proj * EYE / d
			c.draw_line(Vector2(0, y), Vector2(s.x, y), Color(WALL_X, 0.16 / (1.0 + i * 0.4)), 1.5)
			c.draw_line(Vector2(0, horizon - proj * UP / d), Vector2(s.x, horizon - proj * UP / d), Color(WALL_Y, 0.08 / (1.0 + i * 0.4)), 1.0)
	var cw := s.x / cols
	if not walls_in_shader:
		_draw_walls_cpu(c, s, horizon, dir, pl, flash)
	elif skin == "voodoo":
		_draw_neon_edges(c, horizon, cw)
	_draw_motes(c, s, horizon, dir, pl, cw)
	_draw_sprites(c, s, horizon, dir, pl, cw)
	_draw_fx(c, s, horizon, dir, pl, cw)
	_draw_floaters(c, s, horizon, dir, pl, cw)
	c.draw_texture_rect(Art.vignette(), Rect2(Vector2.ZERO, s), false, Color(1, 1, 1, 0.6))   # dark corners
	if engine.hp <= 30 and engine.state == "play" and not calm:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.0, 0.05, 0.06 + 0.04 * sin(now * 5.0)))   # low on health: the view throbs red
	_draw_wand(c, s)
	if engine.hurt_t > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.0, 0.2, engine.hurt_t * 0.8))
	_draw_minimap(c, s)
	_draw_status(c, s)
	if banner != "":
		HomeKit.glow_text(c, Vector2(s.x / 2.0, s.y * 0.3), banner, int(clampf(s.x / 18.0, 22, 40)), EXIT if engine.state == "won" else SKULL)

## How many rays this frame casts (more on a wide view, so sprites are cut finer against the walls).
func _set_cols(n: int) -> void:
	if n == cols and zbuf.size() == n:
		return
	cols = n
	zbuf.resize(n)
	col_data.resize(n * 4)
	col_img = null

## A ray for every column: how far its wall is (zbuf, for the sprites) and which wall face it meets
## (col_data, for the shader). Where two neighbours meet different faces, a few more rays between
## them find where the one face ends, so wall edges are not held to the columns.
func _cast_columns(dir: Vector2, pl: Vector2) -> void:
	var e = engine
	var px: float = e.pos.x
	var py: float = e.pos.y
	var n := cols
	for i in n:
		var camx := 2.0 * (i + 0.5) / n - 1.0
		e.cast_fast(px, py, dir.x + pl.x * camx, dir.y + pl.y * camx, 40.0)
		zbuf[i] = e.hit_dist
		col_data[i * 4] = e.hit_plane
		col_data[i * 4 + 1] = float(e.hit_side)
		col_data[i * 4 + 2] = 0.5
	for i in n - 1:
		var k := i * 4
		if col_data[k] == col_data[k + 4] and col_data[k + 1] == col_data[k + 5]:
			continue
		var lo := 0.0
		var hi := 1.0
		for step in 4:
			var mid := (lo + hi) * 0.5
			var camx := 2.0 * (i + 0.5 + mid) / n - 1.0
			e.cast_fast(px, py, dir.x + pl.x * camx, dir.y + pl.y * camx, 40.0)
			if e.hit_plane == col_data[k] and float(e.hit_side) == col_data[k + 1]:
				lo = mid
			else:
				hi = mid
		col_data[k + 2] = (lo + hi) * 0.5
	if floor_mat == null:
		return
	if col_img == null or col_tex == null:
		col_img = Image.create_from_data(n, 1, false, Image.FORMAT_RGBAF, col_data.to_byte_array())
		col_tex = ImageTexture.create_from_image(col_img)
		floor_mat.set_shader_parameter("col_tex", col_tex)
		floor_mat.set_shader_parameter("cols", float(n))
	else:
		col_img.set_data(n, 1, false, Image.FORMAT_RGBAF, col_data.to_byte_array())
		col_tex.update(col_img)

## Skull mode's glowing edges along the top and foot of the walls, and a post at every corner.
func _draw_neon_edges(c: CanvasItem, horizon: float, cw: float) -> void:
	var tops := PackedVector2Array()
	var bots := PackedVector2Array()
	var seg_col := WALL_X
	var seg_d := 1.0
	var prev_d := 1.0
	for i in cols:
		var dist: float = zbuf[i]
		var k := i * 4
		var top := horizon - proj * UP / dist
		var bot := horizon + proj * EYE / dist
		var col: Color = WALL_X if col_data[k + 1] < 0.5 else WALL_Y
		var x0 := i * cw
		if i > 0 and (col_data[k] != col_data[k - 4] or col_data[k + 1] != col_data[k - 3]):
			# A corner: close the run of edges, and stand a glowing post on the nearer face.
			_flush_edges(c, tops, bots, seg_col, seg_d)
			var nearer: float = minf(prev_d, dist)
			HomeKit.glow_line(c, Vector2(x0, horizon - proj * UP / nearer), Vector2(x0, horizon + proj * EYE / nearer), Color(col, clampf(1.15 - nearer / 11.0, 0.08, 1.0)), 1.5)
			tops = PackedVector2Array()
			bots = PackedVector2Array()
		if tops.is_empty():
			tops.append(Vector2(x0, top))
			bots.append(Vector2(x0, bot))
		tops.append(Vector2(x0 + cw, top))
		bots.append(Vector2(x0 + cw, bot))
		seg_col = col
		seg_d = dist
		prev_d = dist
	_flush_edges(c, tops, bots, seg_col, seg_d)

## The walls as the game drew them until the second pass of 2027-01-01: a texture strip for every
## column. Still used when a wall picture is missing (the shader needs all three).
func _draw_walls_cpu(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, flash: float) -> void:
	var cw := s.x / cols
	var tops := PackedVector2Array()
	var bots := PackedVector2Array()
	var prev: Dictionary = {}
	var seg_col := WALL_X
	var seg_d := 1.0
	for i in cols:
		var camx := 2.0 * (i + 0.5) / cols - 1.0
		var hit: Dictionary = engine.cast(engine.pos, dir + pl * camx, 40.0)
		var dist: float = hit.dist
		zbuf[i] = dist
		var top := horizon - proj * UP / dist
		var bot := horizon + proj * EYE / dist
		var col: Color = WALL_X if hit.side == 0 else WALL_Y
		var x0 := i * cw
		var tex: Texture2D = _wall_for(hit.cell)
		if tex:
			var tw := tex.get_width()
			var tx := clampi(int(hit.u * tw), 0, tw - 1)
			# (until 2027-01-01, your own light only:
			#  var shade := _light(dist, flash) * (1.0 if hit.side == 0 else 0.78)
			#  var m := Color(tint.r * shade, tint.g * shade, tint.b * shade))
			# The torchlight of the open cell this face looks into, read at the hit along the face.
			var ray: Vector2 = dir + pl * camx
			var lp: Vector2 = engine.pos + ray * dist
			if hit.side == 0:
				lp.x = hit.cell.x + (-0.5 if ray.x > 0.0 else 1.5)
			else:
				lp.y = hit.cell.y + (-0.5 if ray.y > 0.0 else 1.5)
			var face := 1.0 if hit.side == 0 else 0.78
			var m := _lit(_light(dist, flash) * face, engine.light_at(lp) * face)
			if skin == "voodoo":
				var shade := _light(dist, flash) * face
				m = m.lerp(Color(col.r * shade, col.g * shade, col.b * shade), 0.35)
			c.draw_texture_rect_region(tex, Rect2(x0, top, cw + 0.6, bot - top), Rect2(tx, 0, 1, tex.get_height()), m)
		else:
			var fade := clampf(1.15 - dist / 11.0, 0.08, 1.0)
			c.draw_rect(Rect2(x0, top, cw + 0.6, bot - top), Color(0.02, 0.012, 0.045).lerp(col.darkened(0.62), 0.55 * fade + 0.1))
		if skin != "voodoo":
			prev = hit
			continue   # Classic: plain stone, no neon edges
		var new_face: bool = prev.is_empty() or prev.cell != hit.cell or prev.side != hit.side
		if new_face and not prev.is_empty():
			# A corner: close the run of edges, and stand a glowing post on the nearer face.
			_flush_edges(c, tops, bots, seg_col, seg_d)
			var px := x0
			var nearer: float = minf(prev.dist, dist)
			HomeKit.glow_line(c, Vector2(px, horizon - proj * UP / nearer), Vector2(px, horizon + proj * EYE / nearer), Color(col, clampf(1.15 - nearer / 11.0, 0.08, 1.0)), 1.5)
			tops = PackedVector2Array()
			bots = PackedVector2Array()
		if tops.is_empty():
			tops.append(Vector2(x0, top))
			bots.append(Vector2(x0, bot))
		tops.append(Vector2(x0 + cw, top))
		bots.append(Vector2(x0 + cw, bot))
		seg_col = col
		seg_d = dist
		prev = hit
	if skin == "voodoo":
		_flush_edges(c, tops, bots, seg_col, seg_d)

## Dust in the torchlight: each speck a dot, as bright as the light that falls on it.
func _draw_motes(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, cw: float) -> void:
	if motes.is_empty():
		return
	var inv := 1.0 / (pl.x * dir.y - dir.x * pl.y)
	var col := torch_col.lerp(Color.WHITE, 0.5)
	for m in motes:
		var rel: Vector2 = m.p - engine.pos
		var depth: float = inv * (-pl.y * rel.x + pl.x * rel.y)
		if depth < 0.3 or depth > 6.0:
			continue
		var sx: float = s.x / 2.0 * (1.0 + inv * (dir.y * rel.x - dir.x * rel.y) / depth)
		var ci := int(sx / cw)
		if ci < 0 or ci >= cols or zbuf[ci] < depth:
			continue
		var a: float = engine.light_at(m.p) * torch_k * 0.6
		if a < 0.05:
			continue
		var px: float = clampf(0.012 * proj / depth, 1.5, 4.0)
		c.draw_rect(Rect2(sx - px / 2.0, horizon + (EYE - m.h) * proj / depth - px / 2.0, px, px), Color(col, minf(a, 0.55)))

## The numbers over a blow, rising and fading, hidden behind walls like the sprites.
func _draw_floaters(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, cw: float) -> void:
	if floaters.is_empty():
		return
	var font := get_theme_default_font()
	var inv := 1.0 / (pl.x * dir.y - dir.x * pl.y)
	for f in floaters:
		var rel: Vector2 = f.p - engine.pos
		var depth: float = inv * (-pl.y * rel.x + pl.x * rel.y)
		if depth < 0.2:
			continue
		var sx: float = s.x / 2.0 * (1.0 + inv * (dir.y * rel.x - dir.x * rel.y) / depth)
		var ci := int(sx / cw)
		if ci < 0 or ci >= cols or zbuf[ci] < depth - 0.3:
			continue
		var k: float = f.t / FLOAT_LIFE
		var y: float = horizon + (EYE - f.h - k * 0.35) * proj / depth
		var fs := int(clampf(0.17 * proj / depth, 14.0, 34.0))
		var a := 1.0 - k * k
		c.draw_string_outline(font, Vector2(sx - 50.0, y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, fs, 5, Color(0, 0, 0, 0.8 * a))
		c.draw_string(font, Vector2(sx - 50.0, y), f.text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, fs, Color(f.col, a))

## Torchlight: full near you, fading into the dark (the floor shader uses the same curve).
func _light(d: float, flash: float = 0.0) -> float:
	return clampf(1.25 - d / fog, 0.04, 1.0) + flash * clampf(1.0 - d / 5.0, 0.0, 1.0)

## Load this floor's stone (every two floors a new one).
func _use_theme() -> void:
	var t: int = engine.theme_index(THEMES.size())
	if t == theme_i:
		return
	theme_i = t
	var th: Array = THEMES[t]
	wall_tex = [SpriteLib.texture(th[0]), SpriteLib.texture(th[1]), SpriteLib.texture(th[2])]
	fog = float(th[5])
	walls_in_shader = floor_mat != null and not wall_tex.has(null)
	if floor_mat:
		floor_mat.set_shader_parameter("floor_tex", SpriteLib.texture(th[3]))
		floor_mat.set_shader_parameter("ceil_tex", SpriteLib.texture(th[4]))
		if walls_in_shader:
			floor_mat.set_shader_parameter("wall_a", wall_tex[0])
			floor_mat.set_shader_parameter("wall_b", wall_tex[1])
			floor_mat.set_shader_parameter("wall_c", wall_tex[2])
		var fc: Color = THEME_FOG[t % THEME_FOG.size()]
		floor_mat.set_shader_parameter("fog_col", Vector3(fc.r, fc.g, fc.b))
		floor_mat.set_shader_parameter("wet", float(THEME_WET[t % THEME_WET.size()]))

## The engine's torchlight as a small picture (one pixel a cell) for the floor shader; made again
## when the light changes (a new floor, a candle or an altar lit).
func _use_light() -> void:
	if floor_mat == null or (light_tex != null and light_seen == engine.light_rev):
		return
	var n: int = engine.size
	if engine.light.size() != n * n:
		return
	light_seen = engine.light_rev
	# (until the second pass of 2027-01-01 the picture held the light alone, one byte a cell; the second
	#  byte now says where the walls are, for the shadows along their foot)
	var bytes := PackedByteArray()
	bytes.resize(n * n * 2)
	for i in n * n:
		bytes[i * 2] = int(clampf(engine.light[i], 0.0, 1.0) * 255.0)
		bytes[i * 2 + 1] = 255 if engine.grid[i] == 1 else 0
	light_tex = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RG8, bytes))
	floor_mat.set_shader_parameter("light_tex", light_tex)
	floor_mat.set_shader_parameter("map_size", float(n))

## Which wall picture a cell shows: mostly the plain one, some variants, a rare banner.
func _wall_for(cell: Vector2i) -> Texture2D:
	if wall_tex.is_empty():
		return null
	var h := absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (engine.level * 83492791)) % 23
	if h == 0:
		return wall_tex[2]
	return wall_tex[1] if h < 6 else wall_tex[0]

func _feed_floor(s: Vector2, horizon: float, flash: float) -> void:
	if floor_mat == null:
		return
	floor_mat.set_shader_parameter("view_size", s)
	floor_mat.set_shader_parameter("horizon", horizon)
	floor_mat.set_shader_parameter("proj", proj)
	floor_mat.set_shader_parameter("eye", EYE)
	floor_mat.set_shader_parameter("up", UP)
	floor_mat.set_shader_parameter("cam_pos", engine.pos)
	floor_mat.set_shader_parameter("cam_dir", engine.dir())
	floor_mat.set_shader_parameter("cam_plane", engine.plane() * plane_k)
	# (until 2027-01-01: Vector3(tint.r, tint.g, tint.b))
	floor_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b) * _own_k())
	floor_mat.set_shader_parameter("flash", flash)
	floor_mat.set_shader_parameter("fog", fog)
	floor_mat.set_shader_parameter("exit_cell", Vector2(engine.exit_cell))
	floor_mat.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)
	floor_mat.set_shader_parameter("torch_col", Vector3(torch_col.r, torch_col.g, torch_col.b))
	floor_mat.set_shader_parameter("torch_k", torch_k)
	floor_mat.set_shader_parameter("walls_on", 1.0 if walls_in_shader else 0.0)
	floor_mat.set_shader_parameter("level_seed", float(engine.level))
	# Skull mode: the stone takes some of the old neon wall colours.
	floor_mat.set_shader_parameter("neon_k", 0.35 if skin == "voodoo" else 0.0)
	floor_mat.set_shader_parameter("neon_x", Vector3(WALL_X.r, WALL_X.g, WALL_X.b))
	floor_mat.set_shader_parameter("neon_y", Vector3(WALL_Y.r, WALL_Y.g, WALL_Y.b))

## The Home kit calls this with the player's look (Options): Classic = torch-lit stone,
## Voodoo = violet light with the neon edges.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	tint = _tint()
	_dress_hud()
	if view:
		view.queue_redraw()
	if logo_node != null and is_instance_valid(logo_node):
		logo_node.queue_redraw()

func _flush_edges(c: CanvasItem, tops: PackedVector2Array, bots: PackedVector2Array, col: Color, dist: float) -> void:
	if tops.size() < 2:
		return
	var a := clampf(1.15 - dist / 11.0, 0.08, 1.0)
	HomeKit.glow_polyline(c, tops, Color(col, a), 1.8)
	HomeKit.glow_polyline(c, bots, Color(col, a), 1.8)

## Monsters, items, bolts and the exit, far to near, hidden behind walls.
func _draw_sprites(c: CanvasItem, s: Vector2, horizon: float, dir: Vector2, pl: Vector2, cw: float) -> void:
	var list: Array = []
	for m in engine.monsters:
		list.append({"pos": m.pos, "kind": m.kind, "m": m})
	for it in engine.items:
		# (until 2027-01-01: list.append({"pos": it.pos, "kind": it.kind, "w": it.get("w", ""), "lit": it.get("lit", false)}))
		var ik: String = str(it.kind)
		# (until the second pass of 2027-01-01: if ik == "weapon" and skin != "voodoo":)
		if ik == "weapon" and (skin != "voodoo" or not (str(it.w) in OLD_WEAPONS)):
			ik = "w_" + str(it.w)   # Classic: the weapon itself lies there (Skull mode too, for the Forge's three)
		elif ik == "mat":
			ik = "mat_" + str(it.m)
		list.append({"pos": it.pos, "kind": ik, "w": it.get("w", ""), "lit": it.get("lit", false), "open": it.get("open", false), "done": it.get("done", false)})
		if ik == "cage" and not it.open:
			# The soul inside, a hair further off so the bars are drawn over it.
			list.append({"pos": (it.pos as Vector2) + ((it.pos as Vector2) - engine.pos).normalized() * 0.02, "kind": "wisp"})
	for tch in engine.torches:
		if (tch.pos as Vector2).distance_squared_to(engine.pos) < 196.0:
			list.append({"pos": tch.pos, "kind": "torch"})
	for b in engine.bolts:
		list.append({"pos": b.pos, "kind": "bolt"})
	for d in engine.decor:
		list.append({"pos": d.pos, "kind": d.kind})
	for tr_ in engine.traps:
		list.append({"pos": Vector2(tr_.cell) + Vector2(0.5, 0.5), "kind": "trap", "up": engine.trap_up(tr_)})
	list.append({"pos": Vector2(engine.exit_cell) + Vector2(0.5, 0.5), "kind": "exit"})
	for g in ghosts:
		list.append({"pos": g.pos, "kind": g.kind, "die": clampf(float(g.t) / GHOST_LIFE, 0.0, 1.0)})
	var gq: Dictionary = engine.quest
	if str(gq.get("kind", "")) == "guide" and bool(gq.get("with", false)) and not gq.done:
		# The lost soul keeps a step ahead of you, to your right.
		list.append({"pos": engine.pos + dir * 0.8 + Vector2(-dir.y, dir.x) * 0.34, "kind": "lost"})
	var inv := 1.0 / (pl.x * dir.y - dir.x * pl.y)
	for e in list:
		var rel: Vector2 = e.pos - engine.pos
		e.tx = inv * (dir.y * rel.x - dir.x * rel.y)
		e.ty = inv * (-pl.y * rel.x + pl.x * rel.y)
	list.sort_custom(func(a, b): return a.ty > b.ty)
	var t := Time.get_ticks_msec() / 1000.0
	for e in list:
		var depth: float = e.ty
		if depth < 0.15:
			continue
		var sx: float = s.x / 2.0 * (1.0 + e.tx / depth)
		var sz: float = proj / depth
		var col_i := int(sx / cw)
		var visible := false
		for k in [col_i - 2, col_i, col_i + 2]:
			if k >= 0 and k < cols and zbuf[k] > depth:
				visible = true
		if not visible:
			continue
		var fade := clampf(1.2 - depth / 12.0, 0.15, 1.0)
		# (until 2027-01-01: if SPRITES.has(e.kind):)
		if SPRITES.has(e.kind) and not (skin == "voodoo" and e.kind in NEON_KINDS):
			_draw_sprite(c, e, sx, horizon, depth, cw, t)
			continue
		if e.has("die"):
			continue   # Skull mode's neon dead just vanish in their sparks
		match e.kind:
			"weapon":
				_draw_weapon_pickup(c, Vector2(sx, horizon + sz * (0.26 + sin(t * 2.5) * 0.03)), sz * 0.11, str(e.w), fade)
			"skull", "wraith", "brute":
				_draw_monster(c, Vector2(sx, horizon), sz, e.m, fade)
				if e.m.get("elite", false) and Art.has("crown_mark"):
					# The champion's crown, in Skull mode too.
					var ctex: Texture2D = Art.texture("crown_mark")
					var ch: float = sz * 0.13
					var cwd: float = ch * ctex.get_width() / ctex.get_height()
					c.draw_texture_rect(ctex, Rect2(sx - cwd / 2.0, horizon - sz * 0.42 + sin(t * 3.0) * ch * 0.15, cwd, ch), false, Color(1.2, 1.1, 0.9, fade))
			"health":
				var p := Vector2(sx, horizon + sz * 0.32)
				var r := sz * 0.09
				HomeKit.glow_line(c, p - Vector2(r, 0), p + Vector2(r, 0), Color(EXIT, fade), maxf(2.0, r * 0.5))
				HomeKit.glow_line(c, p - Vector2(0, r), p + Vector2(0, r), Color(EXIT, fade), maxf(2.0, r * 0.5))
			"gem":
				var p := Vector2(sx, horizon + sz * (0.22 + sin(t * 3.0 + sx) * 0.03))
				var r := sz * 0.08
				var pts := PackedVector2Array([p + Vector2(0, -r * 1.3), p + Vector2(r, 0), p + Vector2(0, r * 1.3), p + Vector2(-r, 0)])
				c.draw_colored_polygon(pts, Color(BOLT, 0.3 * fade))
				HomeKit.glow_polyline(c, pts, Color(BOLT, fade), 1.6, true)
			"bolt":
				var p := Vector2(sx, horizon)
				c.draw_circle(p, sz * 0.06, Color(1, 1, 1, fade))
				HomeKit.glow_circle(c, p, sz * 0.08, Color(BOLT, fade), 2.0, 0.4)
			"exit":
				var p := Vector2(sx, horizon + sz * 0.05)
				for k in 3:
					var rr := sz * (0.18 + 0.07 * k + 0.02 * sin(t * 4.0 + k))
					c.draw_arc(p, rr, t * (1.5 + k) , t * (1.5 + k) + TAU * 0.75, 32, Color(EXIT, fade * (1.0 - k * 0.25)), maxf(1.5, sz * 0.012), true)
				c.draw_circle(p, sz * 0.12, Color(EXIT, 0.15 * fade))

## A pixel-art monster or prop standing in the crypt, cut column by column where walls are nearer.
func _draw_sprite(c: CanvasItem, e: Dictionary, sx: float, horizon: float, depth: float, cw: float, t: float) -> void:
	var spec: Array = SPRITES[e.kind]
	var m = e.get("m")
	var id: String = spec[0]
	var height: float = spec[1]
	var lift: float = spec[2]
	var squash := 1.0
	# (until 2027-01-01: var mod := tint * _light(depth))
	var mod := _lit(_light(depth), engine.light_at(e.pos))
	mod.a = 1.0   # light dims the colour, never the opacity
	# A soft light behind the sprite: its colour (alpha 0 = none), size and height, in wall units.
	var glow := Color(0, 0, 0, 0)
	var glow_r := 0.3
	var glow_h := 0.3
	var crown := false             # the floor's champion wears one
	match e.kind:
		"shard":
			lift += sin(t * 2.8 + sx * 0.01) * 0.02
			mod = mod * 1.5
			glow = Color(0.75, 0.85, 1.0, 0.32)
			glow_r = 0.22
			glow_h = lift + 0.13
		"mat_bone", "mat_iron", "mat_essence", "mat_gem":
			lift += absf(sin(t * 3.2 + sx * 0.02)) * 0.05
			mod = mod * 1.6
			glow = Color(1.0, 0.9, 0.6, 0.3) if e.kind != "mat_essence" else Color(0.6, 0.9, 1.0, 0.4)
			glow_r = 0.16
			glow_h = lift + 0.1
		"bowl":
			if e.get("done", false):
				mod = mod.darkened(0.35)
			else:
				mod = mod * 1.3
				glow = Color(0.7, 0.5, 1.0, 0.4 + 0.12 * sin(t * 2.6))
				glow_r = 0.36
				glow_h = 0.34
		"lost":
			lift += sin(t * 2.4) * 0.05
			mod = Color(1.3, 1.5, 1.6, 0.9)
			glow = Color(0.6, 0.95, 1.0, 0.45 + 0.1 * sin(t * 3.0))
			glow_r = 0.3
			glow_h = lift + 0.15
		"torch":
			mod = Color(1.25, 1.12, 0.95)
			squash = 0.94 + 0.08 * sin(t * 13.0 + sx * 0.05)
			glow = Color(torch_col, 0.5 + 0.08 * sin(t * 9.0 + sx * 0.03))
			glow_r = 0.55
			glow_h = lift + height * 0.8
		"chest":
			if e.get("open", false):
				mod = mod.darkened(0.45)
			else:
				mod = mod * 1.35
				glow = Color(1.0, 0.8, 0.3, 0.3 + 0.12 * sin(t * 3.0))
				glow_r = 0.34
				glow_h = 0.18
		"candle":
			if e.get("lit", false):
				mod = Color(1.3, 1.2, 1.0)
				glow = Color(1.0, 0.75, 0.35, 0.55 + 0.08 * sin(t * 10.0 + sx))
				glow_r = 0.32
				glow_h = 0.2
			else:
				mod = mod * Color(0.6, 0.65, 0.9)
		"cage":
			if e.get("open", false):
				mod = mod.darkened(0.3)
			else:
				glow = Color(0.5, 0.9, 1.0, 0.4 + 0.15 * sin(t * 2.4))
				glow_r = 0.34
				glow_h = 0.4
		"wisp":
			lift += sin(t * 2.4) * 0.04
			mod = Color(1.3, 1.5, 1.6, 0.9)
		"exit":
			mod = mod * 1.25 + Color(0.08, 0.08, 0.08, 0.0)
			glow = Color(1.0, 0.25, 0.2, 0.5) if engine.sealed != "" else Color(EXIT, 0.55 + 0.15 * sin(t * 4.0))
			glow_r = 0.5
			glow_h = 0.45
		"health":
			lift += sin(t * 2.6 + sx * 0.01) * 0.02
			mod = mod * 1.5
			glow = Color(1.0, 0.3, 0.25, 0.3)
			glow_r = 0.22
			glow_h = lift + 0.15
		"gem":
			lift += sin(t * 3.0 + sx) * 0.03
			mod = Color(1.25, 1.2, 1.05)
			glow = Color(1.0, 0.75, 0.2, 0.4)
			glow_r = 0.18
			glow_h = lift + 0.11
		"bolt":
			mod = Color(1.4, 1.3, 1.2)
			glow = Color(BOLT, 0.7)
			glow_r = 0.24
			glow_h = 0.5
		"w_staff", "w_crossbow", "w_tome", "w_maul", "w_scepter", "w_cannon":
			lift += sin(t * 2.5) * 0.03
			mod = mod * 1.5
			glow = Color(WEAPON_COLORS.get(str(e.w), BOLT), 0.45)
			glow_r = 0.36
			glow_h = lift + height * 0.5
		"shrine":
			mod = mod * (1.6 if e.get("lit", false) else 0.8)
			if e.get("lit", false):
				mod = mod.lerp(Color(1.6, 1.4, 0.8), 0.3)
		"key", "charge":
			mod = mod * 1.6   # small and precious: make them catch the eye
			lift += sin(t * 3.0) * 0.03
		"trap":
			if not e.get("up", false):
				height *= 0.35   # spikes down: only the plate shows
				mod = mod.darkened(0.3)
	if m != null:
		# Second pass of 2027-01-01: right under a torch a pale monster turned one flat orange. Its
		# light is now less coloured and never brighter than the picture itself.
		var top: float = maxf(mod.r, maxf(mod.g, mod.b))
		mod = mod.lerp(Color(top, top, top), 0.4)
		if top > 1.0:
			mod = Color(mod.r / top, mod.g / top, mod.b / top)
		if CcEngine.MONSTERS[e.kind].get("boss", false):
			mod = mod * 1.25 + Color(0.15, 0.1, 0.1, 0.0)   # bosses stand out in the dark
		# Second pass of 2027-01-01: the skull, the wraith and the brute have a second picture they
		# change to and back as they come at you.
		if id.begins_with("art:") and m.awake and int(float(m.bob) * 0.9) % 2 == 1 and Art.has(id.substr(4) + "_b"):
			id += "_b"
		match e.kind:
			"skull":
				lift += sin(m.bob) * 0.05
				glow = Color(1.0, 0.15, 0.1, 0.28)
				glow_r = 0.24
				glow_h = lift + height * 0.55
			"wraith":
				lift += sin(m.bob) * 0.04
				mod = Color(1.25, 1.5, 1.7, 0.88)   # a spirit gives its own cold light
			"brute":
				lift += absf(sin(m.bob * 1.2)) * 0.03 if m.awake else 0.0
			"knight":
				mod = mod * Color(0.75, 0.6, 0.65)   # a fallen knight: dulled armour
				lift += absf(sin(m.bob * 1.4)) * 0.02 if m.awake else 0.0
			"spore":
				var pulse := 0.5 + 0.5 * sin(m.bob * 2.0)
				mod = mod * (1.4 + pulse * 0.8)
				squash = 0.92 + pulse * 0.1
			"colossus":
				if not m.awake:
					id = GARGOYLE_STONE
					mod = mod.darkened(0.15)
			"queen":
				lift += sin(m.bob) * 0.05
				mod = Color(1.9, 1.3, 2.4, 0.85)
			"warden", "abbot":
				lift += absf(sin(m.bob * 1.2)) * 0.03
			"gargoyle":
				if not m.awake:
					id = GARGOYLE_STONE
					mod = mod.darkened(0.15)
			"bat":
				lift += sin(m.bob * 1.7) * 0.06
				squash = 0.75 + 0.25 * absf(sin(m.bob * 4.0))   # wing beats
				mod = mod * 1.35
			"skeleton", "monk":
				lift += absf(sin(m.bob * 1.4)) * 0.025 if m.awake else 0.0
			"specter":
				lift += sin(m.bob) * 0.04
				mod = Color(1.6, 1.3, 2.2, 0.8)   # its own cold light: a shadow on dark stone would vanish
			"rat":
				mod = mod * 1.35
		if m.get("elite", false):
			# The champion: bigger, gold in its own light, a crown over it.
			height *= 1.22
			mod = mod * Color(1.12, 1.04, 0.8)
			glow = Color(1.0, 0.8, 0.25, 0.42 + 0.1 * sin(t * 3.0))
			glow_r = height * 0.55
			glow_h = lift + height * 0.5
			crown = true
		if CcEngine.MONSTERS[e.kind].dmg > 0 and float(m.cool) > 0.55 and m.awake and depth < 1.4 and e.kind != "spore":
			height *= 1.0 + 0.12 * clampf((float(m.cool) - 0.55) / 0.3, 0.0, 1.0)   # it lunges as it strikes
		if float(m.get("stun", 0.0)) > 0.0:
			mod = mod * Color(1.0, 0.95, 0.7)   # held by the still bell
		elif float(m.get("slow", 0.0)) > 0.0:
			mod = mod * Color(0.6, 0.85, 1.4)   # chilled by the scepter
		if m.hurt > 0.0:
			mod = Color(4, 4, 4, mod.a)   # a white flash where the wand hits
	if e.has("die"):
		# Falling apart: it flashes white, sinks, spreads and fades.
		var dk: float = e.die
		mod = Color(3.0, 3.0, 3.0, 1.0 - dk)
		height *= 1.0 - 0.45 * dk
		squash *= 1.0 + 0.5 * dk
		glow = Color(0, 0, 0, 0)
	# (until 2027-01-01: var tex: Texture2D = SpriteLib.texture(id))
	var tex: Texture2D = _art(id) if id.begins_with("art:") else SpriteLib.texture(id)
	if tex == null:
		return
	if glow.a > 0.0:
		var gc := int(sx / cw)
		if gc >= 0 and gc < cols and zbuf[gc] > depth:
			var gr: float = glow_r * proj / depth
			var gy: float = horizon + (EYE - glow_h) * proj / depth
			c.draw_texture_rect(Art.glow(), Rect2(sx - gr, gy - gr, gr * 2.0, gr * 2.0), false, glow)
	var hpx: float = height * proj / depth
	var wpx: float = hpx * tex.get_width() / tex.get_height() * squash
	# A soft shadow on the floor under everything that stands or hovers (second pass of 2027-01-01).
	if lift >= 0.0 and depth < 10.0 and not (e.kind in NO_SHADOW) and not e.has("die"):
		var sc := int(sx / cw)
		if sc >= 0 and sc < cols and zbuf[sc] > depth:
			var sw: float = minf(wpx, 0.8 * proj / depth) * (1.15 - minf(lift, 0.5) * 0.8)
			var sh: float = maxf(2.0, sw * 0.26)
			var fy: float = horizon + EYE * proj / depth
			c.draw_texture_rect(Art.glow(), Rect2(sx - sw / 2.0, fy - sh * 0.55, sw, sh), false, Color(0, 0, 0, 0.62 * clampf(1.0 - lift * 1.1, 0.3, 1.0)))
	var bottom: float
	if lift < 0.0:
		bottom = horizon - UP * proj / depth + hpx   # hangs from the ceiling
	else:
		bottom = horizon + (EYE - lift) * proj / depth
	var x0 := sx - wpx / 2.0
	var c0 := maxi(0, int(floorf(x0 / cw)))
	var c1 := mini(cols - 1, int(floorf((x0 + wpx) / cw)))
	var run := -1
	for col in range(c0, c1 + 2):
		var vis := col <= c1 and zbuf[col] > depth
		if vis and run < 0:
			run = col
		elif not vis and run >= 0:
			var a := maxf(x0, run * cw)
			var b := minf(x0 + wpx, col * cw)
			if b > a:
				var tw := float(tex.get_width())
				var src := Rect2((a - x0) / wpx * tw, 0, (b - a) / wpx * tw, tex.get_height())
				c.draw_texture_rect_region(tex, Rect2(a, bottom - hpx, b - a, hpx), src, mod)
			run = -1
	if crown and Art.has("crown_mark"):
		var cc := int(sx / cw)
		if cc >= 0 and cc < cols and zbuf[cc] > depth:
			var ctex: Texture2D = Art.texture("crown_mark")
			var ch: float = 0.13 * proj / depth
			var cwd: float = ch * ctex.get_width() / ctex.get_height()
			c.draw_texture_rect(ctex, Rect2(sx - cwd / 2.0, bottom - hpx - ch * 1.5 + sin(t * 3.0) * ch * 0.15, cwd, ch), false, Color(1.2, 1.1, 0.9))

## A picture of crypt_crawler_art.gd by its SPRITES id: "art:skull", or "art:staff.25" = the top 25 rows.
func _art(id: String) -> Texture2D:
	var parts := id.substr(4).split(".")
	return Art.top(parts[0], int(parts[1])) if parts.size() > 1 else Art.texture(parts[0])

func _draw_monster(c: CanvasItem, base: Vector2, sz: float, m: Dictionary, fade: float) -> void:
	var col: Color = SKULL if m.kind == "skull" else (WRAITH if m.kind == "wraith" else BRUTE)
	if m.hurt > 0.0:
		col = Color.WHITE
	col = Color(col, fade)
	var w := maxf(1.5, sz * 0.012)
	match m.kind:
		"skull":
			var p := base + Vector2(0, sin(m.bob) * sz * 0.05 - sz * 0.02)
			var r := sz * 0.13
			c.draw_circle(p, r, Color(col.darkened(0.7), 0.6 * fade))
			HomeKit.glow_circle(c, p, r, col, w)
			for sd in [-1, 1]:
				c.draw_circle(p + Vector2(sd * r * 0.4, -r * 0.05), r * 0.24, Color(0, 0, 0, 0.9))
				c.draw_circle(p + Vector2(sd * r * 0.4, -r * 0.05), r * 0.09, Color(1, 0.3, 0.4, fade))
			var jaw := PackedVector2Array([p + Vector2(-r * 0.55, r * 0.6), p + Vector2(-r * 0.45, r * 1.15), p + Vector2(r * 0.45, r * 1.15), p + Vector2(r * 0.55, r * 0.6)])
			HomeKit.glow_polyline(c, jaw, col, w)
			for k in 4:
				var x := -r * 0.3 + k * r * 0.2
				c.draw_line(p + Vector2(x, r * 0.75), p + Vector2(x, r * 1.1), col, w * 0.7)
		"wraith":
			var p := base + Vector2(0, sin(m.bob) * sz * 0.04 - sz * 0.05)
			var r := sz * 0.15
			var pts := PackedVector2Array()
			for k in 9:
				var a := PI + PI * k / 8.0
				pts.append(p + Vector2(cos(a) * r, sin(a) * r))
			for k in 7:
				var x := r - k * (2.0 * r / 6.0)
				pts.append(p + Vector2(x, r * 1.9 + sin(m.bob * 2.0 + k * 1.3) * r * 0.18 * (1 if k % 2 == 0 else -1)))
			c.draw_colored_polygon(pts, Color(col.darkened(0.6), 0.45 * fade))
			HomeKit.glow_polyline(c, pts, col, w, true)
			for sd in [-1, 1]:
				c.draw_circle(p + Vector2(sd * r * 0.35, r * 0.1), r * 0.13, Color(1, 1, 1, fade))
		"brute":
			var p := base + Vector2(0, sz * 0.02)
			var r := sz * 0.2
			var body := PackedVector2Array([p + Vector2(-r, -r * 0.6), p + Vector2(r, -r * 0.6), p + Vector2(r * 0.8, r * 1.7), p + Vector2(-r * 0.8, r * 1.7)])
			c.draw_colored_polygon(body, Color(col.darkened(0.7), 0.6 * fade))
			HomeKit.glow_polyline(c, body, col, w, true)
			var head := p + Vector2(0, -r * 1.0)
			HomeKit.glow_circle(c, head, r * 0.5, col, w)
			for sd in [-1, 1]:
				HomeKit.glow_polyline(c, PackedVector2Array([head + Vector2(sd * r * 0.4, -r * 0.3), head + Vector2(sd * r * 0.9, -r * 0.95), head + Vector2(sd * r * 0.55, -r * 0.15)]), col, w)
				c.draw_circle(head + Vector2(sd * r * 0.18, 0), r * 0.09, Color(1, 0.8, 0.2, fade))

## The weapon in your hand as pixel art, lit by the light around you (Classic; Skull mode keeps
## the neon one in _draw_wand).
func _draw_hand(c: CanvasItem, s: Vector2) -> void:
	var tex: Texture2D = Art.texture(engine.weapon)
	if tex == null:
		return
	var spec: Array = HAND[engine.weapon]
	var wcol: Color = WEAPON_COLORS[engine.weapon]
	var kick := flash_t / 0.12   # 1 as you fire, then back to 0
	var bob := Vector2(sin(walk_t * 5.0) * 8.0, absf(cos(walk_t * 5.0)) * 6.0)
	var k: float = s.y * float(spec[0]) / tex.get_height()
	var high: float = tex.get_height() * k
	var base := Vector2(s.x * float(spec[1]), s.y + high * 0.1) + bob + Vector2(0, kick * 14.0)
	var lean: float = float(spec[2]) - kick * 0.05
	var melee: bool = engine.weapon == "maul"
	if melee:
		# The maul swings across and down instead of kicking back.
		lean = float(spec[2]) - kick * 0.75
		base += Vector2(-kick * s.x * 0.16, -kick * s.y * 0.05)
	var lit := _lit(1.0, engine.light_at(engine.pos))
	c.draw_set_transform(base, lean, Vector2(k, k))
	c.draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()), lit)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tip := base + Vector2(0, -high * 0.95).rotated(lean)
	var gr: float = s.y * (0.045 + 0.09 * kick)
	c.draw_texture_rect(Art.glow(), Rect2(tip - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(wcol, 0.5 + 0.5 * kick))
	var mid := s / 2.0
	if flash_t > 0.0 and not melee:
		# The shot: a bright line to the crosshair (the staff throws three) and a burst where it lands.
		var ends: Array = [mid]
		if engine.weapon == "staff":
			ends = [mid + Vector2(-s.x * 0.18, 0), mid, mid + Vector2(s.x * 0.18, 0)]
		for e in ends:
			c.draw_line(tip, e, Color(wcol, 0.75 * kick), 6.0)
			c.draw_line(tip, e, Color(1, 1, 1, 0.9 * kick), 2.0)
			var br: float = s.y * 0.05 * kick + 8.0
			c.draw_texture_rect(Art.glow(), Rect2((e as Vector2) - Vector2(br, br), Vector2(br, br) * 2.0), false, Color(wcol.lerp(Color.WHITE, 0.5), kick))
	# Crosshair.
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(mid + d * 6.0, mid + d * 14.0, Color(1, 1, 1, 0.55), 2.0)

func _draw_wand(c: CanvasItem, s: Vector2) -> void:
	# (until the second pass of 2027-01-01: if skin != "voodoo":) The Forge's weapons have no neon drawing.
	if skin != "voodoo" or not (engine.weapon in OLD_WEAPONS):
		_draw_hand(c, s)
		return
	var bob := Vector2(sin(walk_t * 5.0) * 8.0, absf(cos(walk_t * 5.0)) * 6.0)
	var kick := flash_t * 160.0
	var base := Vector2(s.x * 0.62, s.y + 10.0) + bob + Vector2(0, kick * 0.3)
	var tip := Vector2(s.x * 0.53, s.y * 0.76) + bob + Vector2(0, kick * 0.2)
	var wcol: Color = WEAPON_COLORS[engine.weapon]
	match engine.weapon:
		"staff":
			# A long staff with an ember in a claw.
			HomeKit.glow_line(c, base + Vector2(20, 0), tip + Vector2(0, -20), Color("8a5a2b"), 9.0)
			HomeKit.glow_circle(c, tip + Vector2(0, -26), 18.0, wcol, 3.0, 0.5)
		"crossbow":
			var mid := tip + Vector2(0, 30)
			HomeKit.glow_line(c, base, mid, Color("b8a888"), 10.0)
			HomeKit.glow_line(c, mid + Vector2(-70, 18), mid + Vector2(0, -6), wcol, 4.0)
			HomeKit.glow_line(c, mid + Vector2(70, 18), mid + Vector2(0, -6), wcol, 4.0)
			c.draw_line(mid + Vector2(-70, 18), mid + Vector2(70, 18), Color(1, 1, 1, 0.6), 1.5)
		"tome":
			var r := Rect2(tip + Vector2(-46, -10), Vector2(92, 66))
			c.draw_rect(r, Color("2b2350"))
			c.draw_rect(r, wcol, false, 3.0)
			HomeKit.glow_line(c, r.position + Vector2(46, 4), r.position + Vector2(46, 62), Color(wcol, 0.6), 2.0)
			HomeKit.glow_polyline(c, PackedVector2Array([tip + Vector2(6, -34), tip + Vector2(-6, -20), tip + Vector2(6, -18), tip + Vector2(-4, -2)]), wcol, 2.5)
		_:
			HomeKit.glow_line(c, base, tip, HomeKit.PURPLE, 6.0)
			HomeKit.glow_circle(c, tip, 14.0, BOLT if flash_t > 0.0 else HomeKit.PURPLE, 2.0, 0.3)
			for sd in [-1, 1]:
				c.draw_line(tip + Vector2(sd * 5, -2), tip + Vector2(sd * 5 + 3 * sd, 2), HomeKit.WHITE, 1.5)
	if flash_t > 0.0:
		var mid := Vector2(s.x / 2.0, s.y / 2.0)
		if engine.weapon == "staff":
			for k in [-1, 0, 1]:
				HomeKit.glow_line(c, tip + Vector2(0, -26), mid + Vector2(k * s.x * 0.18, 0), wcol, 3.0)
		else:
			HomeKit.glow_line(c, tip, mid, wcol, 3.0 if engine.weapon != "crossbow" else 2.0)
		c.draw_circle(mid, 10.0, Color(1, 1, 1, 0.8))
	# Crosshair.
	var m := Vector2(s.x / 2.0, s.y / 2.0)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(m + d * 6.0, m + d * 14.0, Color(1, 1, 1, 0.55), 2.0)

## A weapon lying in the crypt: a glowing rune ring with the weapon's shape inside.
func _draw_weapon_pickup(c: CanvasItem, p: Vector2, r: float, w: String, fade: float) -> void:
	var col := Color(WEAPON_COLORS.get(w, BOLT), fade)
	c.draw_circle(p, r * 1.3, Color(col, 0.18 * fade))
	HomeKit.glow_circle(c, p, r * 1.3, col, maxf(1.5, r * 0.1), 0.4)
	match w:
		"staff":
			HomeKit.glow_line(c, p + Vector2(-r * 0.6, r * 0.8), p + Vector2(r * 0.4, -r * 0.6), col, maxf(2.0, r * 0.14))
			c.draw_circle(p + Vector2(r * 0.45, -r * 0.7), r * 0.25, col)
		"crossbow":
			HomeKit.glow_line(c, p + Vector2(0, r * 0.8), p + Vector2(0, -r * 0.6), col, maxf(2.0, r * 0.14))
			HomeKit.glow_polyline(c, PackedVector2Array([p + Vector2(-r * 0.8, 0), p + Vector2(0, -r * 0.5), p + Vector2(r * 0.8, 0)]), col, maxf(2.0, r * 0.12))
		"tome":
			c.draw_rect(Rect2(p - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.9)), Color(col, 0.6 * fade))
			HomeKit.glow_polyline(c, PackedVector2Array([p + Vector2(r * 0.1, -r * 0.4), p + Vector2(-r * 0.15, 0), p + Vector2(r * 0.15, 0), p + Vector2(-r * 0.1, r * 0.4)]), Color(1, 1, 1, fade), maxf(1.5, r * 0.1))

## Boss health bar, the key you are looking for, and the short messages.
func _draw_status(c: CanvasItem, s: Vector2) -> void:
	var font := get_theme_default_font()
	if engine.boss != null and engine.boss.awake:
		var w := s.x * 0.6
		var r := Rect2(Vector2((s.x - w) / 2.0, s.y * 0.08), Vector2(w, 16))
		c.draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(r.position, Vector2(w * clampf(float(engine.boss.hp) / engine.boss_max, 0, 1), r.size.y)), Color("d8321e"))
		c.draw_rect(r, Color("ffc845"), false, 2.0)
		var bname := tr(BOSS_NAMES.get(engine.boss.kind, ""))
		c.draw_string(font, Vector2(0, r.position.y - 8), bname, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color("ffc845"))
	if engine.sealed == "key":
		# Bottom-left of the map: the key still to find.
		var tex: Texture2D = SpriteLib.texture("gothic/silver_key")
		if tex:
			var map_w := minf(s.x * 0.3, 190.0)
			if not big_map:
				c.draw_texture_rect(tex, Rect2(Vector2(14 + map_w, 14), Vector2(24, 42)), false, Color(1, 1, 1, 0.45 + 0.35 * sin(Time.get_ticks_msec() / 300.0)))
	if not big_map and not engine.quest.is_empty():
		# The side quest, under the map: gold while it is open, green once done, dim when lost.
		var q: Dictionary = engine.quest
		var qcol := Color("ffc845")
		var mark := "★ "
		if q.done:
			qcol = EXIT.lerp(Color.WHITE, 0.3)
			mark = "✔ "
		elif q.failed:
			qcol = Color(1, 1, 1, 0.4)
			mark = "– "
		var qline: String = mark + _quest_text() + _quest_count()
		var qpos := Vector2(14, 10 + minf(s.x * 0.3, 190.0) + 30)
		c.draw_string_outline(font, qpos, qline, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.8))
		c.draw_string(font, qpos, qline, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, qcol)
	_draw_pack(c, s, font)
	if relic_t > 0.0 and relic_show != "":
		# A relic just found, held up in its own light.
		var r := _relic(relic_show)
		var rtex: Texture2D = Art.texture(str(r.art))
		if rtex:
			var ra := clampf(relic_t / 0.5, 0.0, 1.0) * clampf((RELIC_SHOW - relic_t) / 0.25, 0.0, 1.0)
			var rk := floorf(clampf(s.y / 110.0, 4.0, 9.0))
			var rsz := Vector2(rtex.get_size()) * rk
			var rp := Vector2(s.x / 2.0, s.y * 0.36 - (RELIC_SHOW - relic_t) * 4.0)
			var rg := rsz.x * (1.5 + 0.1 * sin(relic_t * 6.0))
			c.draw_texture_rect(Art.glow(), Rect2(rp - Vector2(rg, rg), Vector2(rg, rg) * 2.0), false, Color(1.0, 0.8, 0.35, 0.7 * ra))
			c.draw_texture_rect(rtex, Rect2(rp - rsz / 2.0, rsz), false, Color(1, 1, 1, ra))
			c.draw_string_outline(font, Vector2(0, rp.y - rsz.y / 2.0 - 22), tr("Relic found!"), HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, 6, Color(0, 0, 0, 0.8 * ra))
			c.draw_string(font, Vector2(0, rp.y - rsz.y / 2.0 - 22), tr("Relic found!"), HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color(1, 1, 1, 0.85 * ra))
			c.draw_string_outline(font, Vector2(0, rp.y + rsz.y / 2.0 + 34), tr(str(r.name)), HORIZONTAL_ALIGNMENT_CENTER, s.x, 26, 8, Color(0, 0, 0, 0.8 * ra))
			c.draw_string(font, Vector2(0, rp.y + rsz.y / 2.0 + 34), tr(str(r.name)), HORIZONTAL_ALIGNMENT_CENTER, s.x, 26, Color(1.0, 0.82, 0.4, ra))
	if toast_t > 0.0 and toast != "":
		var a := clampf(toast_t / 0.4, 0.0, 1.0)
		var y := s.y * 0.66
		c.draw_rect(Rect2(Vector2(0, y - 30), Vector2(s.x, 44)), Color(0, 0, 0, 0.5 * a))
		c.draw_string(font, Vector2(0, y), toast, HORIZONTAL_ALIGNMENT_CENTER, s.x, 24, Color(1, 0.95, 0.8, a))

## Top right of the view (second pass of 2027-01-01): health and armor as bars, under them the
## usable items you carry (a tap uses one), and down the left side what you just picked up.
func _draw_pack(c: CanvasItem, s: Vector2, font: Font) -> void:
	gear_rects.clear()
	if big_map:
		return
	var bw := minf(s.x * 0.26, 180.0)
	var bx := s.x - bw - 14.0
	var y := 14.0
	var heart: Texture2D = Art.texture("heart")
	c.draw_rect(Rect2(bx - 2, y - 2, bw + 4, 14), Color(0, 0, 0, 0.6))
	var hk := clampf(float(engine.hp) / maxf(1.0, float(engine.max_hp())), 0.0, 1.0)
	c.draw_rect(Rect2(bx, y, bw * hk, 10), Color("d8321e") if engine.hp > 30 else Color("ff5a3c"))
	c.draw_rect(Rect2(bx, y, bw * hk, 3), Color(1, 1, 1, 0.22))
	if heart:
		c.draw_texture_rect(heart, Rect2(bx - 28, y - 6, 22, 22), false)
	y += 20.0
	if engine.armor_kind != "":
		var ak := clampf(float(engine.armor) / maxf(1.0, float(engine.armor_max())), 0.0, 1.0)
		c.draw_rect(Rect2(bx - 2, y - 2, bw + 4, 12), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(bx, y, bw * ak, 8), Color("b4bcc4"))
		c.draw_rect(Rect2(bx, y, bw * ak, 2), Color(1, 1, 1, 0.3))
		if Art.has(ARMOR_ART[engine.armor_kind]):
			c.draw_texture_rect(Art.texture(ARMOR_ART[engine.armor_kind]), Rect2(bx - 28, y - 7, 22, 22), false)
		y += 18.0
	# The items: their pictures alone (no frame), how many beside each.
	y += 10.0
	var isz := clampf(s.x * 0.085, 44.0, 60.0)
	for id in CcEngine.GEAR:
		var n := int(engine.gear.get(id, 0))
		if n <= 0 or not Art.has(GEAR_ART[id]):
			continue
		var r := Rect2(s.x - isz - 12.0, y, isz, isz)
		gear_rects[id] = r
		var tex: Texture2D = Art.texture(GEAR_ART[id])
		var tw: float = isz * tex.get_width() / maxf(tex.get_width(), tex.get_height())
		var th: float = isz * tex.get_height() / maxf(tex.get_width(), tex.get_height())
		c.draw_texture_rect(Art.glow(), r.grow(8.0), false, Color(0, 0, 0, 0.5))
		c.draw_texture_rect(tex, Rect2(r.position + (r.size - Vector2(tw, th)) / 2.0, Vector2(tw, th)), false)
		var count := "×%d" % n
		c.draw_string_outline(font, Vector2(r.position.x - 44.0, r.end.y - 6.0), count, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 20, 6, Color(0, 0, 0, 0.85))
		c.draw_string(font, Vector2(r.position.x - 44.0, r.end.y - 6.0), count, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 20, Color("fff0c8"))
		y += isz + 8.0
	# What you just picked up, newest last.
	var ny := s.y * 0.44
	for nt in notes:
		var na := clampf((NOTE_LIFE - float(nt.t)) / 0.5, 0.0, 1.0)
		var nx := 16.0 - 10.0 * clampf(1.0 - float(nt.t) / 0.15, 0.0, 1.0)
		if Art.has(str(nt.art)):
			c.draw_texture_rect(Art.texture(str(nt.art)), Rect2(nx, ny - 20.0, 24, 24), false, Color(1, 1, 1, na))
		c.draw_string_outline(font, Vector2(nx + 30.0, ny), str(nt.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.8 * na))
		c.draw_string(font, Vector2(nx + 30.0, ny), str(nt.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.94, 0.78, na))
		ny += 28.0

func _draw_minimap(c: CanvasItem, s: Vector2) -> void:
	var n: int = engine.size
	var cell := minf(s.x * 0.3, 190.0) / n
	var o := Vector2(10, 10)
	if big_map:
		cell = minf(s.x, s.y) * 0.9 / n
		o = (s - Vector2(n, n) * cell) / 2.0
	# Classic: a map in warm ink (2027-01-01); Skull mode keeps the violet one.
	var ink: Color = WALL_X if skin == "voodoo" else Color("c9a36a")
	var me: Color = WRAITH if skin == "voodoo" else Color("fff0c8")
	c.draw_rect(Rect2(o, Vector2(n, n) * cell), Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(o, Vector2(n, n) * cell), Color(ink, 0.35), false, 1.5)
	for y in n:
		for x in n:
			if engine.seen[y * n + x] == 0:
				continue
			var r := Rect2(o + Vector2(x, y) * cell, Vector2(cell, cell))
			if engine.is_wall(x, y):
				c.draw_rect(r, Color(ink, 0.55))
			elif Vector2i(x, y) == engine.exit_cell:
				c.draw_rect(r, EXIT)
			else:
				c.draw_rect(r, Color(1, 1, 1, 0.06))
	for it in engine.items:
		# (until 2027-01-01: only "shrine" and "key")
		# (second pass: the offering bowl and the lost soul too)
		if it.kind in ["shrine", "key", "chest", "candle", "cage", "bowl", "lost"] and engine.seen[int(it.pos.y) * n + int(it.pos.x)] == 1:
			if it.get("open", false) or it.get("done", false) or (it.kind == "candle" and it.lit):
				continue   # done with: off the map
			var col: Color = Color("ffc845") if it.kind == "shrine" else Color(0.85, 0.9, 1.0)
			if it.kind == "chest":
				col = Color("ff9a2e")
			elif it.kind == "candle":
				col = Color("fff0a8")
			elif it.kind == "cage" or it.kind == "lost":
				col = Color("9fe4f2")
			elif it.kind == "bowl":
				col = Color("b59cff")
			c.draw_rect(Rect2(o + (it.pos as Vector2) * cell - Vector2(cell, cell) * 0.35, Vector2(cell, cell) * 0.7), col)
	var p: Vector2 = o + engine.pos * cell
	c.draw_circle(p, maxf(2.5, cell * 0.45), me)
	c.draw_line(p, p + engine.dir() * cell * 2.0, me, 2.0)

## Finds the kit's Landing picture and redraws it a few times a second, so its torches flicker.
func _tick_logo() -> void:
	if started or home == null:
		return
	if logo_node == null or not is_instance_valid(logo_node):
		logo_node = home.find_child("LogoArt", true, false)
		if logo_node == null:
			return
		logo_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo_node.queue_redraw()
	elif logo_node.is_visible_in_tree() and not _calm():
		logo_node.queue_redraw()

## The Landing picture (Classic, 2027-01-01): a torch-lit hall of the crypt in the game's own stone,
## drawn in columns like the 3D view, with a skull waiting before the way out. The near end stays
## dark, so the picture has no edge against the Landing.
func _draw_logo_crypt(c: Control) -> void:
	var s := c.size
	if s.x < 60.0 or s.y < 60.0:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var flick := 1.0 if _calm() else 0.9 + 0.1 * sin(t * 11.0) * sin(t * 7.3)
	var o := Vector2(s.x / 2.0, s.y * 0.54)
	var half := 1.5                                   # the hall is three cells wide
	var f := minf(s.y * 0.56, s.x * 0.42)             # pixels of one wall unit at distance 1
	var z_fit := maxf(UP * f / maxf(o.y, 1.0), half * f / (s.x / 2.0))   # nearer than this the walls leave the picture
	var z_far := 9.0
	var torches := [[-1.0, z_fit + 1.5], [1.0, z_fit + 2.6], [-1.0, z_fit + 4.4]]
	var wall: Texture2D = SpriteLib.texture("textures/wall_brick_stone_center")
	var wall2: Texture2D = SpriteLib.texture("textures/wall_brick_stone_center_depth")
	var light := func(z: float, side: float) -> float:
		var l := clampf((z - z_fit) / 1.2, 0.0, 1.0) * 0.16
		for tc in torches:
			var d: float = Vector2((side - float(tc[0])) * half, z - float(tc[1])).length()
			l += maxf(0.0, 1.0 - d / 3.4) * maxf(0.0, 1.0 - d / 3.4) * flick
		return minf(l, 1.15)
	# Nearer than z_fit the hall leaves the picture: it fades out there (no hard frame, no black bars).
	var edge := func(z: float) -> float:
		return clampf((z - z_fit) / 0.9, 0.0, 1.0)
	# Floor and ceiling: bands from far to near.
	var bands := 22
	for i in bands:
		var z0: float = lerpf(z_far, z_fit, float(i) / bands)
		var z1: float = lerpf(z_far, z_fit, float(i + 1) / bands)
		var l: float = light.call((z0 + z1) / 2.0, 0.0)
		var hw: float = half * f / z1
		var joint := 0.8 if int(floorf(z0)) != int(floorf(z1)) else 1.0   # a darker line where the flagstones meet
		var fy0: float = o.y + EYE * f / z0
		var ea: float = edge.call((z0 + z1) / 2.0)
		c.draw_rect(Rect2(o.x - hw, fy0, hw * 2.0, EYE * f / z1 - EYE * f / z0 + 1.0), Color(0.5 * l * joint, 0.4 * l * joint, 0.3 * l * joint, ea))
		var cy1: float = o.y - UP * f / z1
		c.draw_rect(Rect2(o.x - hw, cy1, hw * 2.0, UP * f / z1 - UP * f / z0 + 1.0), Color(0.3 * l, 0.23 * l, 0.17 * l, ea))
	# Walls, a column at a time.
	var n := 110
	var cw := s.x / n
	var far_hw: float = half * f / z_far
	if wall:
		for i in n:
			var x: float = (i + 0.5) * cw
			var dx: float = x - o.x
			var z: float = z_far if absf(dx) <= far_hw else half * f / absf(dx)
			if z <= z_fit:
				continue
			var end_wall: bool = absf(dx) <= far_hw
			var l: float = light.call(z, 0.0 if end_wall else signf(dx)) * (0.55 if end_wall else 1.0)
			if l < 0.02:
				continue
			var u: float = (dx / (2.0 * far_hw) + 0.5) * 3.0 if end_wall else z
			var tex: Texture2D = wall2 if wall2 and int(floorf(u)) % 3 == 1 else wall
			var tx := clampi(int((u - floorf(u)) * tex.get_width()), 0, tex.get_width() - 1)
			var top: float = o.y - UP * f / z
			c.draw_texture_rect_region(tex, Rect2(i * cw, top, cw + 0.6, (UP + EYE) * f / z), Rect2(tx, 0, 1, tex.get_height()),
				Color(minf(TINT_CLASSIC.r * l * 0.55 + TORCH_CLASSIC.r * l * 0.6, 1.3), minf(TINT_CLASSIC.g * l * 0.55 + TORCH_CLASSIC.g * l * 0.6, 1.3), minf(TINT_CLASSIC.b * l * 0.55 + TORCH_CLASSIC.b * l * 0.6, 1.3), edge.call(z)))
	# The way out glows green at the far end; the wall torches burn.
	var glow := Art.glow()
	var er: float = f / z_far * 1.5
	c.draw_texture_rect(glow, Rect2(o.x - er, o.y - er, er * 2.0, er * 2.0), false, Color(EXIT, 0.55 + 0.1 * sin(t * 4.0)))
	var ttex: Texture2D = SpriteLib.texture("dungeon/wall_torch")
	for tc in torches:
		var tz: float = float(tc[1])
		var tp := Vector2(o.x + float(tc[0]) * (half - 0.08) * f / tz, o.y - 0.12 * f / tz)
		var gr: float = 0.95 * f / tz * (0.94 + 0.06 * flick)
		c.draw_texture_rect(glow, Rect2(tp - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, Color(TORCH_CLASSIC, 0.5 * flick))
		if ttex:
			var th: float = 0.55 * f / tz
			var tw: float = th * ttex.get_width() / ttex.get_height()
			c.draw_texture_rect(ttex, Rect2(tp.x - tw / 2.0, tp.y - th * 0.7, tw, th), false, Color(1.2, 1.1, 0.95))
	# The skull, bigger than life, bobbing in its own red light.
	var sk: Texture2D = Art.texture("skull")
	var k := floorf(clampf(s.y / 52.0, 3.0, 9.0))
	var ssz := Vector2(sk.get_size()) * k
	var sp := Vector2(o.x, o.y - ssz.y * 0.1 + sin(t * 1.7) * 5.0)
	c.draw_texture_rect(glow, Rect2(sp - ssz * 1.1, ssz * 2.2), false, Color(1.0, 0.2, 0.12, 0.4))
	c.draw_texture_rect(sk, Rect2(sp - ssz / 2.0, ssz), false, Color(1.1, 1.0, 0.9))

func _draw_home_logo(c: Control) -> void:
	if skin != "voodoo":
		_draw_logo_crypt(c)
		return
	var s := c.size
	var o := s / 2.0
	var k := minf(s.y / 160.0, 1.4)
	# A corridor in perspective with a skull at the end.
	var near := Vector2(150, 75) * k
	var far := Vector2(40, 20) * k
	for sd in [-1.0, 1.0]:
		HomeKit.glow_line(c, o + Vector2(sd * near.x, -near.y), o + Vector2(sd * far.x, -far.y), WALL_X, 2.0)
		HomeKit.glow_line(c, o + Vector2(sd * near.x, near.y), o + Vector2(sd * far.x, far.y), WALL_X, 2.0)
		HomeKit.glow_line(c, o + Vector2(sd * far.x, -far.y), o + Vector2(sd * far.x, far.y), WALL_Y, 2.0)
		for t in [0.35, 0.65]:
			var a := (o + Vector2(sd * near.x, -near.y)).lerp(o + Vector2(sd * far.x, -far.y), t)
			var b := (o + Vector2(sd * near.x, near.y)).lerp(o + Vector2(sd * far.x, far.y), t)
			HomeKit.glow_line(c, a, b, Color(WALL_Y, 0.7), 1.4)
	HomeKit.glow_line(c, o + Vector2(-far.x, -far.y), o + Vector2(far.x, -far.y), WALL_Y, 1.6)
	HomeKit.glow_line(c, o + Vector2(-far.x, far.y), o + Vector2(far.x, far.y), WALL_Y, 1.6)
	_draw_monster(c, o + Vector2(0, -6 * k), 150.0 * k, {"kind": "skull", "hurt": 0.0, "bob": 0.0}, 1.0)

# ---------- pause / save ----------

func _on_pause() -> void:
	held.clear()
	_close_forge()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Floor, score, health and kills; Resume starts that floor afresh.
func _save_game() -> void:
	if not started or engine.state == "over":
		return
	if engine.state == "dead":   # left while falling: the fall counts (an older save used to undo it)
		after = 0.0
		banner = ""
		engine.next()
		if engine.state == "over":
			_game_over()
			return
	var lvl: int = engine.level + (1 if engine.state == "won" else 0)
	SaveUtil.write(SAVE_PATH, {"level": lvl, "score": engine.score, "hp": engine.hp, "kills": engine.kills, "diff": engine.diff,
		"mode": engine.mode, "lives": engine.lives, "owned": engine.owned, "weapon": engine.weapon, "helped": helped,
		"carry": engine.carry()})   # second pass of 2027-01-01: materials, armor, items, charms

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var pre := ("📖 " + tr("Story") + "   ·   ") if str(d.get("mode", "")) == "story" else ""
	return pre + tr("Floor %d") % int(d.get("level", 1)) + "   ·   " + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game(1)
		return
	var story: bool = str(d.get("mode", "")) == "story"
	engine.reset(int(d.get("diff", 1)), -1, "story" if story else "endless")
	engine.level = maxi(1, int(d.get("level", 1)))
	if story:
		engine.level = mini(engine.level, CcEngine.STORY.size())
	helped = bool(d.get("helped", false))
	engine.score = int(d.get("score", 0))
	engine.kills = int(d.get("kills", 0))
	var ow = d.get("owned", null)
	if ow is Dictionary:
		engine.owned = {"wand": -1}
		for w in ow:
			if CcEngine.WEAPONS.has(w) and w != "wand":
				engine.owned[w] = int(ow[w])
		var cur := str(d.get("weapon", "wand"))
		engine.weapon = cur if engine.owned.has(cur) and int(engine.owned[cur]) != 0 else "wand"
	engine.lives = clampi(int(d.get("lives", engine.lives)), 1, CcEngine.STORY_LIVES) if story else 1
	var pack = d.get("carry", null)
	if pack is Dictionary:
		engine.set_carry(pack)   # an older save has none: the chapter's starting pack stays
	engine.new_level()
	# (until the second pass of 2027-01-01: clampi(..., 1, CcEngine.MAX_HP))
	engine.hp = clampi(int(d.get("hp", 100)), 1, engine.max_hp())
	_begin()
	if story and engine.chapter_start() and engine.level == 1 and engine.score == 0:
		_tell_chapter()

func _buzz() -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(40)

## Recorded sounds from the shared library (docs/claude/sfx-library.md).
func _snd(id: String, volume_db: float = 0.0) -> void:
	SoundLib.play(self, id, volume_db)

## Music from the shared Music autoload; older apps have none.
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- the Forge and the pack (second pass of 2027-01-01) ----------

var forge_card: Control
var forge_btn: Button
var forge_mats: HBoxContainer
var forge_worn: Label
var forge_tabs: VBoxContainer   # holds the row of pages (made when the Forge opens: it needs the kit)
var forge_rows: GridContainer
var forge_tab: int = 0
var forge_margin: MarginContainer
var forge_box: VBoxContainer
var forge_scroll: ScrollContainer
var forge_go: Button

## The Forge's own card over the view, like the story's: play waits under it.
func _build_forge() -> void:
	forge_card = ColorRect.new()
	(forge_card as ColorRect).color = Color(0.03, 0.018, 0.008, 0.965)
	forge_card.mouse_filter = Control.MOUSE_FILTER_STOP
	forge_card.visible = false
	add_child(forge_card)
	forge_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 28)
	m.add_theme_constant_override("margin_top", 36)
	m.add_theme_constant_override("margin_bottom", 28)
	forge_card.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forge_margin = m
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	m.add_child(box)
	forge_box = box
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	if Art.has("anvil"):
		head.add_child(_pic(Art.texture("anvil"), 56.0))
	var title := HomeKit.label(tr("The Forge"), 40, Color("ffc845"))
	if ResourceLoader.exists("res://games/crypt_crawler/title.ttf"):
		title.add_theme_font_override("font", load("res://games/crypt_crawler/title.ttf"))
	head.add_child(title)
	forge_mats = HBoxContainer.new()
	forge_mats.alignment = BoxContainer.ALIGNMENT_CENTER
	forge_mats.add_theme_constant_override("separation", 22)
	box.add_child(forge_mats)
	forge_worn = HomeKit.label("", 18, Color(1, 1, 1, 0.7), true, true)
	forge_worn.custom_minimum_size = Vector2(300, 0)
	box.add_child(forge_worn)
	forge_tabs = VBoxContainer.new()
	box.add_child(forge_tabs)
	# The recipes scroll when the window is too low for them (sideways at text size 1.4), so the
	# way back under them is always on the screen (docs/audit/LESSONS.md, 2026-12-24).
	forge_scroll = ScrollContainer.new()
	forge_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(forge_scroll)
	forge_rows = GridContainer.new()
	forge_rows.add_theme_constant_override("h_separation", 36)
	forge_rows.add_theme_constant_override("v_separation", 10)
	forge_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forge_scroll.add_child(forge_rows)
	var go := Button.new()
	go.name = "ForgeGo"
	go.text = tr("Back to the crypt")
	go.custom_minimum_size = Vector2(340, 84)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_size_override("font_size", 28)
	HomeKit.style_button(go, HomeKit.GO)
	go.pressed.connect(_close_forge)
	box.add_child(go)
	forge_go = go

## Gives the recipes the height they need, or what the window leaves them (they scroll then).
## Called every frame while the Forge is open: the heights are only known once it is laid out.
func _forge_fit() -> void:
	var wide := size.x > size.y
	var low := wide and size.y < 620.0
	forge_margin.add_theme_constant_override("margin_top", 12 if low else 36)
	forge_margin.add_theme_constant_override("margin_bottom", 10 if low else 28)
	forge_box.add_theme_constant_override("separation", 4 if low else 10)
	forge_go.custom_minimum_size.y = 64.0 if low else 84.0
	var other := 0.0
	for ch in forge_box.get_children():
		if ch != forge_scroll:
			other += (ch as Control).get_combined_minimum_size().y + forge_box.get_theme_constant("separation")
	# Room = the card less its margins (not the column's own height: a column too tall for the card
	# keeps that height, and the recipes would never be asked to shrink).
	var room: float = forge_card.size.y - forge_margin.get_theme_constant("margin_top") - forge_margin.get_theme_constant("margin_bottom") - other
	var want: float = clampf(forge_rows.get_combined_minimum_size().y, 60.0, maxf(60.0, room))
	if absf(forge_scroll.custom_minimum_size.y - want) > 1.0:
		forge_scroll.custom_minimum_size.y = want

## A pixel picture at a fixed size, kept sharp.
func _pic(tex: Texture2D, side: float) -> TextureRect:
	var p := TextureRect.new()
	p.texture = tex
	p.custom_minimum_size = Vector2(side, side)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _can_forge() -> bool:
	for r in CcEngine.RECIPES:
		if engine.craft_state(str(r.id)) == "ok":
			return true
	return false

## True while the pause menu is up (the F and number keys must not reach the game under it).
func _paused() -> bool:
	return home != null and "pause_overlay" in home and home.pause_overlay != null and home.pause_overlay.visible

func _open_forge() -> void:
	if not started or engine.state != "play" or after > 0.0 or story_card.visible or end_dialog.visible or forge_card.visible or _paused():
		return
	held.clear()
	for ch in forge_tabs.get_children():
		forge_tabs.remove_child(ch)
		ch.queue_free()
	forge_tabs.add_child(home.choice_row(FORGE_TAB_NAMES, forge_tab, _forge_page))   # §19f: words with an underline
	_forge_fill()
	move_child(forge_card, -1)   # over the Pad
	forge_card.visible = true
	_snd("rpg/metal_latch", -6.0)

func _close_forge() -> void:
	if forge_card == null or not forge_card.visible:
		return
	forge_card.visible = false
	held.clear()
	_update_hud()
	view.queue_redraw()

func _forge_page(i: int) -> void:
	forge_tab = i
	if forge_tabs.get_child_count() > 0 and i < forge_tabs.get_child(0).get_child_count():
		(forge_tabs.get_child(0).get_child(i) as BaseButton).button_pressed = true   # the row's group lets go of the other
	_forge_fill()
	_sfx("tap")

## What you have (materials, armor, charms) and the page's recipes. Called again after each thing made.
func _forge_fill() -> void:
	var wide := size.x > size.y
	for ch in forge_mats.get_children():
		forge_mats.remove_child(ch)
		ch.queue_free()
	for mat in CcEngine.MATS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		pair.tooltip_text = tr(CcEngine.MAT_NAMES[mat])
		if Art.has(MAT_ART[mat]):
			pair.add_child(_pic(Art.texture(MAT_ART[mat]), 34.0))
		pair.add_child(HomeKit.label(str(int(engine.mats.get(mat, 0))), 26, Color("fff0c8")))
		forge_mats.add_child(pair)
	var worn: String = tr("No armor") if engine.armor_kind == "" else tr(CcEngine.ARMOR_NAMES[engine.armor_kind]) + "  %d/%d" % [engine.armor, engine.armor_max()]
	for cid in engine.charms:
		worn += "   ·   " + tr(CcEngine.CHARM_NAMES[cid])
	forge_worn.text = worn
	for ch in forge_rows.get_children():
		forge_rows.remove_child(ch)
		ch.queue_free()
	forge_rows.columns = 2 if wide and size.x >= 860.0 else 1
	# (before the recipes could scroll: forge_rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if wide else Control.SIZE_FILL)
	var tab: String = CcEngine.FORGE_TABS[clampi(forge_tab, 0, CcEngine.FORGE_TABS.size() - 1)]
	for r in CcEngine.RECIPES:
		if str(r.tab) == tab:
			forge_rows.add_child(_forge_row(r, wide))

## One thing the Forge makes: its picture, name, what it does, what it costs, and the word that makes it.
func _forge_row(r: Dictionary, wide: bool) -> Control:
	var id: String = r.id
	var st: String = engine.craft_state(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	# (before the text-size test: row.custom_minimum_size = Vector2(520 if wide else 0, 0); two of
	#  those side by side were wider than a sideways phone at text size 1.4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pic := _pic(_recipe_art(id), 64.0)
	pic.modulate = Color(1, 1, 1, 1.0 if st == "ok" else 0.5)
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(HomeKit.label(tr(_recipe_name(id)), 23, Color("ffc845") if st == "ok" else Color(1, 1, 1, 0.62)))
	var what := HomeKit.label(tr(RECIPE_TEXT.get(id, "")), 16, Color(1, 1, 1, 0.6), true)
	what.custom_minimum_size = Vector2(170 if wide else 220, 0)
	words.add_child(what)
	var cost := HBoxContainer.new()
	cost.add_theme_constant_override("separation", 4)
	words.add_child(cost)
	for mat in r.cost:
		var enough: bool = int(engine.mats.get(mat, 0)) >= int(r.cost[mat])
		if Art.has(MAT_ART[mat]):
			cost.add_child(_pic(Art.texture(MAT_ART[mat]), 24.0))
		cost.add_child(HomeKit.label("%d   " % int(r.cost[mat]), 19, Color("fff0c8") if enough else Color("ff6a5a")))
	var b := Button.new()
	b.custom_minimum_size = Vector2(124, 68)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 23)
	b.text = {"ok": tr("Make"), "cost": tr("Make"), "have": "✔", "full": tr("Full"), "none": "–"}.get(st, "–")
	b.disabled = st != "ok"
	HomeKit.bare_button(b, Color("ffc845"), st == "ok")   # §19f: a word, underlined when it can be made
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55) if st == "have" else Color(1, 1, 1, 0.28))
	b.pressed.connect(_forge_make.bind(id))
	row.add_child(b)
	return row

func _forge_make(id: String) -> void:
	if not engine.craft(id):
		return
	_snd("impact/metal_heavy", -4.0)
	_snd("reward/powerup", -8.0)
	if info:
		info.add("Things forged")
	_forge_fill()
	_update_hud()

## English names (the caller translates).
func _recipe_name(id: String) -> String:
	if id == "mend":
		return "Mend armor"
	if id == "charges":
		return "Charges"
	for table in [CcEngine.ARMOR_NAMES, CcEngine.WEAPON_NAMES, CcEngine.GEAR_NAMES, CcEngine.CHARM_NAMES]:
		if table.has(id):
			return str(table[id])
	return id

func _recipe_art(id: String) -> Texture2D:
	if ARMOR_ART.has(id):
		return Art.texture(ARMOR_ART[id]) if Art.has(ARMOR_ART[id]) else null
	if id == "mend":
		return Art.texture("shard") if Art.has("shard") else null
	if id == "charges":
		return SpriteLib.texture("dungeon/magic_crystal")
	if SPRITES.has("w_" + id):
		return _art(str(SPRITES["w_" + id][0]))
	var a: String = str(GEAR_ART.get(id, CHARM_ART.get(id, "")))
	return Art.texture(a) if Art.has(a) else null

## Uses an item from the pack (a tap on its picture, or keys 1-4).
func _use_gear(id: String) -> void:
	if not started or engine.state != "play" or after > 0.0 or forge_card.visible or story_card.visible or _paused():
		return
	var ev: Array = engine.use_gear(id)
	if ev.is_empty():
		return
	for e in ev:
		match e:
			"gear_no":
				_flash_toast(tr("You are at full health."))
			"gear_elixir":
				_snd("reward/powerup", -2.0)
				_burst(_ahead(), 0.5, 14, Color("5ad05a"), 0.6, 1.8)
			"gear_bomb":
				_snd("scifi/low_frequency_explosion", -2.0)
			"gear_eye":
				_snd("reward/accomplished", -6.0)
				_flash_toast(tr("The whole floor is on your map."), 2.2)
			"gear_bell":
				_snd("impact/bell_heavy")
				_flash_toast(tr("The dead stand still."), 2.0)
	_handle_events(ev)
	_after_events(ev)
	_update_hud()
	view.queue_redraw()

