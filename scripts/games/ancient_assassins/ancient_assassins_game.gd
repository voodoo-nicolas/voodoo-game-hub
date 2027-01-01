extends Control

## Amazonia (was Ancient Assassins; renamed 2026-11-23, the id stays
## ancient_assassins): turn-based throwing duels in 3D, over the shoulder (portrait).
## Since the rename: aim locked on the rival (drag up / down only), power always
## the weapon's own, wind along the line, and a see-through ghost arc + angle of
## your previous throw to correct from.
## Your assassin stands on a rock island in the foreground; the rival waits on
## another island across the lagoon. Hold, drag to aim (up / down = elevation,
## sideways = direction), release: javelin, throwing axe or chakram fly in an arc
## that gravity bends and the crosswind pushes. Head ×2, body ×1, legs ×0.6.
## Six assassins, 8 Contracts, vs Computer (Easy-Expert), 2 Players on one
## phone, Online. A finishing blow plays in slow motion beside the victim.
##
## Landing (2026-11-26): own animated Landing, aa_landing.gd (owner: Single player /
## Multiplayer drawers, Shop, Game Options). Was: S4 Monument (docs/MENU_STYLES.md) -- not used by the last
## 2 games (Arrow Pop and Block Escape use S10 Bento); the hero art is a render
## of the game (games/ancient_assassins/landing_bg.jpg, tools/shot_ancient_assassins.gd).
## Shared pieces: Landing kit, GameInfo, OnlineMatch, SoundLib, Music. Own 3D:
## aa_world.gd (arena, camera, effects) + aa_character.gd (the assassins, from
## Quaternius' CC0 base characters and animations); Kenney's CC0 Retro Fantasy
## Kit for columns and trees (STANDARDS §16: no shared 3D library exists yet).

const AaEngine = preload("res://scripts/games/ancient_assassins/ancient_assassins_engine.gd")
const AaWorld = preload("res://scripts/games/ancient_assassins/aa_world.gd")
const AaCharacter = preload("res://scripts/games/ancient_assassins/aa_character.gd")
const AaContracts = preload("res://scripts/games/ancient_assassins/aa_contracts.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/ancient_assassins/menu_styles.gd")
const HomeKit = preload("res://scripts/games/ancient_assassins/home_kit.gd")
const SoundLib = preload("res://scripts/games/ancient_assassins/sound_lib.gd")
## Not preloaded: older apps don't have them (packs run on any app version).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const ONLINE_MATCH_PATH := "res://scripts/common/online_match.gd"
const HELP := preload("res://scripts/games/ancient_assassins/ancient_assassins_help.gd")
const SAVE_PATH := "user://ancient_assassins_save.json"
const PROGRESS_PATH := "user://ancient_assassins_progress.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [NEW 2026-11-24] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null
const LANDING_ART := "res://games/ancient_assassins/landing_bg.jpg"

const LEAF := Color("7fe08a")
const LEVELS := ["Easy", "Normal", "Hard", "Expert"]
## The six assassins (original characters; names are data, never translated).
## c1 = her colour (outfit), c2 = trim (bracers, headband), hair3d = hairstyle,
## skin3d = skin tint over the base texture.
## Amazonia (2026-11-23): jungle warriors after the owner's reference sheet --
## red / spear, blue / blonde braid, gold / curls, green / red hair, purple / bun,
## teal / feathers; no capes, leather headbands.
const CHARS := [
	# stance = degrees per bone turned in MODEL space on top of the clip (aa_character.gd _overlay notes);
	# scale = her build; pace = her breathing speed; drop = metres she sinks so bent knees still touch the ground.
	{"name": "Yara", "c1": Color("b8262c"), "c2": Color("7a4a24"), "hair3d": "long", "hair_col": Color("140e0c"), "skin3d": Color(0.86, 0.66, 0.5), "circlet": false, "cape": false,
		"scale": Vector3(1.0, 1.0, 1.0), "pace": 1.0, "drop": 0.0,   # the proud one: feet wide, chest out, chin turned
		"stance": {"pelvis": Vector3(0, 0, 3), "thigh_l": Vector3(0, 0, 7), "thigh_r": Vector3(0, 0, -7), "spine_03": Vector3(-3, 0, -2), "Head": Vector3(-3, 8, 0), "upperarm_l": Vector3(0, 0, 7), "upperarm_r": Vector3(0, 0, -7)}},
	{"name": "Ilka", "c1": Color("2a5d9a"), "c2": Color("7a5a3a"), "hair3d": "long", "hair_col": Color("e2c06a"), "skin3d": Color(1.05, 0.93, 0.84), "circlet": false, "cape": false,
		"scale": Vector3(0.98, 1.0, 0.98), "pace": 0.9, "drop": 0.02,   # the model: a hip popped, one knee soft, head tilted
		"stance": {"pelvis": Vector3(0, 0, 7), "spine_01": Vector3(0, 0, -5), "spine_03": Vector3(0, 0, -4), "Head": Vector3(0, -6, 7), "thigh_l": Vector3(-12, 0, 3), "calf_l": Vector3(22, 0, 0), "thigh_r": Vector3(0, 0, -3)}},
	{"name": "Amani", "c1": Color("e0a020"), "c2": Color("6a4020"), "hair3d": "short", "hair_col": Color("100a08"), "skin3d": Color(0.45, 0.32, 0.25), "circlet": true, "cape": false,
		"scale": Vector3(1.04, 1.06, 1.04), "pace": 0.85, "drop": 0.0,   # the tall one: straight back, chin high, arms easy
		"stance": {"spine_01": Vector3(-2, 0, 0), "spine_03": Vector3(-4, 0, 0), "Head": Vector3(-5, 0, 0), "thigh_l": Vector3(0, 0, 4), "thigh_r": Vector3(0, 0, -4), "upperarm_l": Vector3(0, 0, 4), "upperarm_r": Vector3(0, 0, -4)}},
	{"name": "Rubí", "c1": Color("4f7a2a"), "c2": Color("6a4a26"), "hair3d": "long", "hair_col": Color("b8441a"), "skin3d": Color(1.0, 0.86, 0.76), "circlet": false, "cape": false,
		"scale": Vector3(0.97, 0.95, 0.97), "pace": 1.18, "drop": 0.015,   # the lively one: leaning in, head cocked, a foot forward
		"stance": {"spine_01": Vector3(7, 0, 0), "Head": Vector3(-9, 0, -9), "pelvis": Vector3(0, -6, -4), "thigh_r": Vector3(-10, 0, 2), "calf_r": Vector3(14, 0, 0), "upperarm_l": Vector3(0, 0, 4), "upperarm_r": Vector3(0, 0, -3)}},
	{"name": "Nayra", "c1": Color("5e2e86"), "c2": Color("5a3a24"), "hair3d": "buns", "hair_col": Color("1a120e"), "skin3d": Color(0.9, 0.72, 0.58), "circlet": false, "cape": false,
		"scale": Vector3(0.98, 1.0, 0.98), "pace": 0.8, "drop": 0.0,   # the calm one: hips turned, a foot crossed in front, arms in
		"stance": {"pelvis": Vector3(0, 8, 2), "spine_02": Vector3(0, -6, 0), "Head": Vector3(-2, -5, 3), "thigh_l": Vector3(0, 0, -4), "thigh_r": Vector3(-9, 0, 3), "upperarm_l": Vector3(0, 0, -3), "upperarm_r": Vector3(0, 0, 3)}},
	{"name": "Tainá", "c1": Color("1f9a96"), "c2": Color("e0b040"), "hair3d": "parted", "hair_col": Color("120c0a"), "skin3d": Color(0.8, 0.6, 0.45), "circlet": true, "cape": false,
		"scale": Vector3(1.0, 1.02, 1.0), "pace": 1.1, "drop": 0.05,   # the hunter: knees bent, weight forward, eyes up
		"stance": {"thigh_l": Vector3(-14, 0, 9), "thigh_r": Vector3(-14, 0, -9), "calf_l": Vector3(25, 0, 0), "calf_r": Vector3(25, 0, 0), "spine_01": Vector3(12, 0, 0), "spine_03": Vector3(4, 0, 0), "Head": Vector3(-12, 0, 0)}},
]
## The 8 Contracts: place, computer level, distance (m), strongest crosswind (m/s²), map style, rival health.
const CONTRACTS := [
	{"place": "The Lagoon", "level": 0, "dist": 22.0, "wind": 0.8, "style": 0, "hp": 88},
	{"place": "The Tall Grass", "level": 1, "dist": 23.0, "wind": 1.1, "style": 1, "hp": 100},
	{"place": "The Red Cliffs", "level": 1, "dist": 24.0, "wind": 1.3, "style": 2, "hp": 113},
	{"place": "The River Bend", "level": 2, "dist": 25.0, "wind": 1.5, "style": 1, "hp": 125},
	{"place": "The Stone Islands", "level": 2, "dist": 26.0, "wind": 1.7, "style": 0, "hp": 125},
	{"place": "The Sun Hills", "level": 2, "dist": 27.0, "wind": 1.9, "style": 2, "hp": 125},
	{"place": "The Waterfall", "level": 3, "dist": 28.0, "wind": 2.0, "style": 1, "hp": 125},
	{"place": "The Great Falls", "level": 3, "dist": 30.0, "wind": 2.2, "style": 2, "hp": 125},
]
## The Shop (2026-11-25): wins pay ⭐ stars (the wallet, not the Contract ★ ratings),
## spent on outfits, hair dyes and upgrades. Upgrades count only against the computer
## (Contracts and vs Computer), never in 2 Players or online; looks are yours everywhere.
## Stars per win vs the computer by level; a flawless win adds FLAWLESS_BONUS.
const WIN_STARS := [3, 5, 7, 9]
const ONLINE_WIN_STARS := 5
const LOSS_STARS := 1
const FLAWLESS_BONUS := 2
## Outfits (owner 2026-11-25): colours 50 ⭐, bikinis 75 ⭐, costumes 100 ⭐ (Belly Dancer, 2026-11-27),
## Angel, Devil and Dominatrix 150 ⭐. Hair styles, emotes and dances 25 ⭐, tattoos 15 ⭐ (2026-11-27).
## c1 = the cloth colour of her base outfit; "bikini" = a pattern on it (aa_character.gd:
## 0 solid, 1 three bands across, 2 stripes, 3 smileys, 4 polka dots, 5 stars & stripes) and
## no skirt; "costume" = pieces added by aa_character.gd _costume().
const OUTFITS := [
	{"id": "jaguar", "name": "Jaguar Gold", "c1": Color("d99a2b"), "c2": Color("3a2412"), "price": 50},
	{"id": "night", "name": "Midnight", "c1": Color("1c2340"), "c2": Color("9aa6b8"), "price": 50},
	{"id": "ember", "name": "Ember", "c1": Color("e0552a"), "c2": Color("2a1a12"), "price": 50},
	{"id": "orchid", "name": "Orchid", "c1": Color("c04a9a"), "c2": Color("f0d070"), "price": 50},
	{"id": "ivory", "name": "Ivory", "c1": Color("e8e0cc"), "c2": Color("8a5a2a"), "price": 50},
	{"id": "obsidian", "name": "Obsidian", "c1": Color("222226"), "c2": Color("d4a840"), "price": 50},
	{"id": "emerald", "name": "Emerald", "c1": Color("128a5a"), "c2": Color("e8c860"), "price": 50},
	{"id": "rosegold", "name": "Rose Gold", "c1": Color("e0a090"), "c2": Color("6a3a30"), "price": 50},
	{"id": "lagoon", "name": "Lagoon", "c1": Color("1a8ac8"), "c2": Color("f4f2ee"), "price": 50},
	# "sub": for subscribers only (money model, owner 2026-12-23); looks, never power
	{"id": "sunstone", "name": "Sunstone", "c1": Color("ff8a3d"), "c2": Color("ffe08a"), "price": 0, "sub": true},
	{"id": "moonpearl", "name": "Moon Pearl", "c1": Color("b9c6f2"), "c2": Color("6a4fb0"), "price": 0, "sub": true},
	{"id": "bk_argentina", "name": "Bikini: Argentina", "tier": "Bikinis", "c1": Color("75aadb"), "price": 75, "bikini": {"pattern": 2, "cols": [Color("75aadb"), Color("ffffff"), Color("75aadb")]}},
	{"id": "bk_usa", "name": "Bikini: USA", "tier": "Bikinis", "c1": Color("b22234"), "price": 75, "bikini": {"pattern": 5, "cols": [Color("3c3b6e"), Color("b22234"), Color("ffffff")]}},
	{"id": "bk_brazil", "name": "Bikini: Brazil", "tier": "Bikinis", "c1": Color("009c3b"), "price": 75, "bikini": {"pattern": 4, "cols": [Color("009c3b"), Color("ffdf00"), Color("002776")]}},
	{"id": "bk_spain", "name": "Bikini: Spain", "tier": "Bikinis", "c1": Color("c60b1e"), "price": 75, "bikini": {"pattern": 2, "cols": [Color("c60b1e"), Color("ffc400"), Color("c60b1e")]}},
	{"id": "bk_italy", "name": "Bikini: Italy", "tier": "Bikinis", "c1": Color("009246"), "price": 75, "bikini": {"pattern": 1, "cols": [Color("009246"), Color("ffffff"), Color("ce2b37")]}},
	{"id": "bk_france", "name": "Bikini: France", "tier": "Bikinis", "c1": Color("0055a4"), "price": 75, "bikini": {"pattern": 1, "cols": [Color("0055a4"), Color("ffffff"), Color("ef4135")]}},
	{"id": "bk_germany", "name": "Bikini: Germany", "tier": "Bikinis", "c1": Color("000000"), "price": 75, "bikini": {"pattern": 2, "cols": [Color("111111"), Color("dd0000"), Color("ffce00")]}},
	{"id": "bk_colombia", "name": "Bikini: Colombia", "tier": "Bikinis", "c1": Color("fcd116"), "price": 75, "bikini": {"pattern": 1, "cols": [Color("fcd116"), Color("003893"), Color("ce1126")]}},
	{"id": "bk_sweden", "name": "Bikini: Sweden", "tier": "Bikinis", "c1": Color("006aa7"), "price": 75, "bikini": {"pattern": 2, "cols": [Color("006aa7"), Color("fecc00"), Color("006aa7")]}},
	{"id": "bk_jamaica", "name": "Bikini: Jamaica", "tier": "Bikinis", "c1": Color("009b3a"), "price": 75, "bikini": {"pattern": 2, "cols": [Color("009b3a"), Color("fed100"), Color("111111")]}},
	{"id": "bk_smiley", "name": "Bikini: Smileys", "tier": "Bikinis", "c1": Color("ff5fa8"), "price": 75, "bikini": {"pattern": 3, "cols": [Color("ff5fa8"), Color("ffd83a"), Color("2a1a10")]}},
	{"id": "bk_smiley_night", "name": "Bikini: Night Smileys", "tier": "Bikinis", "c1": Color("141418"), "price": 75, "bikini": {"pattern": 3, "cols": [Color("141418"), Color("ffd83a"), Color("141418")]}},
	{"id": "bk_polka", "name": "Bikini: Polka Dots", "tier": "Bikinis", "c1": Color("e02040"), "price": 75, "bikini": {"pattern": 4, "cols": [Color("e02040"), Color("ffffff"), Color("ffffff")]}},
	{"id": "bk_hotpink", "name": "Bikini: Hot Pink", "tier": "Bikinis", "c1": Color("ff2d8a"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "bk_white", "name": "Bikini: White", "tier": "Bikinis", "c1": Color("f4f2ee"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "bk_black", "name": "Bikini: Black", "tier": "Bikinis", "c1": Color("141418"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "bk_turquoise", "name": "Bikini: Turquoise", "tier": "Bikinis", "c1": Color("1fc8c0"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "bk_gold", "name": "Bikini: Gold", "tier": "Bikinis", "c1": Color("e8b84a"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "bk_neon_dots", "name": "Bikini: Neon Dots", "tier": "Bikinis", "c1": Color("2a2a34"), "price": 75, "bikini": {"pattern": 4, "cols": [Color("2a2a34"), Color("39ff88"), Color("39ff88")]}},
	{"id": "bk_lilac", "name": "Bikini: Lilac", "tier": "Bikinis", "c1": Color("b89ae8"), "price": 75, "bikini": {"pattern": 0}},
	{"id": "maid", "name": "Sexy Maid", "tier": "Costumes", "c1": Color("16161a"), "price": 100, "costume": "maid"},
	{"id": "nurse", "name": "Sexy Nurse", "tier": "Costumes", "c1": Color("f4f2ee"), "price": 100, "costume": "nurse"},
	{"id": "cop", "name": "Sexy Cop", "tier": "Costumes", "c1": Color("121216"), "price": 100, "costume": "cop"},
	{"id": "secretary", "name": "Sexy Secretary", "tier": "Costumes", "c1": Color("f4f2ee"), "price": 100, "costume": "secretary"},
	{"id": "belly_dancer", "name": "Belly Dancer", "tier": "Costumes", "c1": Color("0aa6a8"), "price": 100, "costume": "belly"},
	{"id": "angel", "name": "Sexy Angel", "tier": "Legendary", "c1": Color("fbfaf6"), "price": 150, "costume": "angel"},
	{"id": "devil", "name": "Sexy Devil", "tier": "Legendary", "c1": Color("c01818"), "price": 150, "costume": "devil"},
	{"id": "domina", "name": "Dominatrix", "tier": "Legendary", "c1": Color("0a0a0d"), "price": 150, "costume": "domina"},
]
const HAIR_DYES := [
	{"id": "silver", "name": "Silver", "col": Color("c8ccd4"), "price": 15},
	{"id": "fire", "name": "Fire Red", "col": Color("c2361c"), "price": 15},
	{"id": "honey", "name": "Honey", "col": Color("d8a04a"), "price": 15},
	{"id": "violet", "name": "Violet", "col": Color("6a3aa8"), "price": 20},
]
## Hair styles (owner 2026-11-27, 25 ⭐): "base" = the hair model (long / buns / parted / short),
## "extra" = pieces added by aa_character.gd _hair_extra(). The dye still colours them.
const HAIR_STYLES := [
	{"id": "ponytail", "name": "Ponytail", "base": "parted", "extra": "ponytail", "price": 25},
	{"id": "pigtails", "name": "Pigtails", "base": "parted", "extra": "pigtails", "price": 25},
	{"id": "braids", "name": "Side Braids", "base": "parted", "extra": "braids", "price": 25},
	{"id": "topknot", "name": "Top Knot", "base": "parted", "extra": "topknot", "price": 25},
	{"id": "afro", "name": "Afro Puff", "base": "short", "extra": "afro", "price": 25},
	{"id": "mohawk", "name": "Mohawk", "base": "short", "extra": "mohawk", "price": 25},
	{"id": "waves", "name": "Long Waves", "base": "long", "extra": "", "price": 25},
	{"id": "buns", "name": "Twin Buns", "base": "buns", "extra": "", "price": 25},
	{"id": "pixie", "name": "Pixie Cut", "base": "short", "extra": "", "price": 25},
]
## Emotes (25 ⭐): a gesture you trigger with the 😀 button during a fight (aa_character.gd EMOTES).
const EMOTES := [
	{"id": "wave", "name": "Wave", "price": 25},
	{"id": "kiss", "name": "Blow a Kiss", "price": 25},
	{"id": "hips", "name": "Hands on Hips", "price": 25},
	{"id": "flex", "name": "Flex", "price": 25},
	{"id": "flip", "name": "Hair Flip", "price": 25},
	{"id": "salute", "name": "Salute", "price": 25},
	{"id": "beckon", "name": "Come Here", "price": 25},
	{"id": "bow", "name": "Bow", "price": 25},
	{"id": "clap", "name": "Clap", "price": 25},
]
## Victory dances (25 ⭐): what she does when she wins (aa_character.gd DANCES).
const DANCES := [
	{"id": "samba", "name": "Samba", "price": 25},
	{"id": "belly", "name": "Belly Dance", "price": 25},
	{"id": "twirl", "name": "Twirl", "price": 25},
	{"id": "strut", "name": "Catwalk", "price": 25},
	{"id": "pump", "name": "Fist Pump", "price": 25},
	{"id": "hula", "name": "Hula", "price": 25},
	{"id": "disco", "name": "Disco Point", "price": 25},
	{"id": "cheer", "name": "Cheer Jump", "price": 25},
]
## Tattoos (15 ⭐): ink painted on her skin (aa_character.gd shader `tat`); one at a time.
const TATTOOS := [
	{"id": "tribal", "name": "Tribal Armbands", "tat": 1, "price": 15},
	{"id": "rose", "name": "Rose", "tat": 2, "price": 15},
	{"id": "butterfly", "name": "Butterfly", "tat": 3, "price": 15},
	{"id": "sun", "name": "Sun", "tat": 4, "price": 15},
	{"id": "vines", "name": "Ankle Vines", "tat": 5, "price": 15},
	{"id": "sleeve", "name": "Tribal Sleeve", "tat": 6, "price": 15},
]
## Upgrades (owner 2026-11-28): 100 ranks each, they count everywhere (vs computer and online; not 1-phone 2 players).
## Sharp Edges +1% damage a rank (additive, +100% at 100); Jaguar Hide takes 1% off the damage you take a rank,
## compounding (0.99^rank: -63% at 100, never invulnerable); Quick Feet +0.5% dodge chance a rank (50% at 100).
## A rank costs 10 stars + 1 per ten ranks already bought (10..19; 1450 in all per upgrade).
const MAX_RANK := 100
const UPGRADES := [
	{"id": "edge", "name": "🗡 Sharp Edges", "desc": "+1% damage per rank"},
	{"id": "hide", "name": "🛡 Jaguar Hide", "desc": "−1% damage taken per rank"},
	{"id": "dodge", "name": "💨 Quick Feet", "desc": "+0.5% dodge chance per rank"},
]
const WEAPON_ICONS := ["🗡", "🪓", "⭕"]
const GOLD := Color("ffc24a")
const P_BLUE := Color("2f8cff")
const P_RED := Color("ff3b3b")
## Drag sensitivity: degrees per pixel (the screen's width is ~720 px).
const YAW_PER_PX := 0.06
const PITCH_PER_PX := 0.09
const HOLD_MIN := 0.18     # a shorter touch is not a throw

var info = null      # GameInfo; null on apps without it
var home             # HomeKit
var online = null    # OnlineMatch; null on apps without it
var engine
var world            # AaWorld
var view3d: SubViewport
var skin := "classic"
var mode := "cpu"    # cpu, contract, 2p, online
var cpu_level := 1
var contract := 0
var my_char := 0
var my_seat := 0     # online: 0 = host, 1 = guest
var progress := {"stars": [0, 0, 0, 0, 0, 0, 0, 0], "char": 0,
	"wallet": 0, "earned": 0, "owned": [], "outfit": "", "hair": "", "style": "", "emote": "", "dance": "", "tattoo": "", "up": {}, "up_v": 2}
var shop_btn: Button
var started := false
var result_recorded := false
var phase := "aim"   # aim, cpu, fly, settle, over, wait (online: the other phone)
var phase_t := 0.0
var cpu_plan: Dictionary = {}
var cpu_ready := false
var held: Dictionary = {}
var holding := false
var hold_t := 0.0
var drag_from := Vector2.ZERO
var aim_from := Vector2.ZERO     # (yaw, pitch) when the finger went down
var turn_snap: Dictionary = {}
var pending_state = null
## Kill cam: a throw that will finish someone slows time and closes in.
var kill_target := -1
var tscale := 1.0
var slow_t := 0.0
var kill_zoom := 0.0
var hurt := [0.0, 0.0]
var throw_t := [9.0, 9.0]
var floats: Array = []    # [text, world pos, age, color]
var banner := ""
var banner_t := 0.0
var red_flash := 0.0
var shake := 0.0
## Look (2026-11-23 visual pass): fonts, the health bars' trailing "ghost",
## bar shakes, a brief freeze on every hit, banner timing.
const TITLE_FONT := "res://games/ancient_assassins/title.ttf"     # Cinzel Decorative Black (OFL)
const UI_FONT := "res://games/ancient_assassins/cinzel.ttf"       # Cinzel (OFL), variable weight
var title_font: Font
var ui_font: Font
var ui_bold: Font
var hp_disp := [100.0, 100.0]
var hp_ghost := [100.0, 100.0]
var bar_shake := [0.0, 0.0]
var hitstop := 0.0
var banner_age := 0.0
var aim_disp := 15.0
var stars_t := -1.0
var end_title: Label
var end_stars := 0

var touch: Control
var hud: Control
var pause_btn: Button
var emote_btn: Button
var weapon_row: HBoxContainer
var weapon_btns: Array = []
var end_panel: Control
var end_margin: MarginContainer
var end_label: Label
var end_next: Button
var results_chip: Button
var picker_view: SubViewport
var picker_char: Node3D

func _ready() -> void:
	preload("res://scripts/games/ancient_assassins/ancient_assassins_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = AaEngine.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("ancient_assassins", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	my_char = int(progress.get("char", 0))
	engine.reset(-1, {"chars": [my_char, (my_char + 1) % CHARS.size()]})
	_build_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and started and phase != "over" and not engine.is_over() and not _is_online() and home:
			_on_pause()

# ---------- UI ----------

## 3D dots to suit the chip and the window (AaWorld.fine).
func _fit_3d() -> void:
	view3d.scaling_3d_scale = AaWorld.fine(Vector2(view3d.size))

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	# The 3D arena fills the screen; the HUD floats on top.
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_fonts()
	view3d = SubViewport.new()
	view3d.own_world_3d = true
	AaCharacter.smooth(view3d)
	vc.add_child(view3d)
	vc.resized.connect(_fit_3d)
	_fit_3d()
	world = AaWorld.new()
	view3d.add_child(world)
	world.setup(engine, false)
	world.shaders_in.connect(_on_her.bind(false))
	world.her_ready.connect(_on_her.bind(true))
	if DisplayServer.get_name() == "headless":
		world.build_now(_defs)
	# The Landing pauses the tree, and the arena is made behind it.
	var loader := AaTick.new()
	loader.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(loader)
	loader.ticked.connect(_load_tick)
	# A soft vignette over the 3D view: draws the eye to the middle.
	var vig := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.05, 1.0)
	var vg := Gradient.new()
	vg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	vg.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.05), Color(0, 0, 0, 0.42)])
	gt.gradient = vg
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	touch = Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(_on_touch)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	pause_btn = Button.new()
	pause_btn.text = "II"
	_style_button(pause_btn, false, 22, 26)
	pause_btn.custom_minimum_size = Vector2(52, 52)
	pause_btn.position = Vector2(12, 32)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)
	# 😀 plays the emote you wear (Shop, 25 ⭐); only others on this phone see it, not online players.
	emote_btn = Button.new()
	emote_btn.text = "😀"
	_style_button(emote_btn, false, 24, 26)
	emote_btn.custom_minimum_size = Vector2(52, 52)
	emote_btn.position = Vector2(12, 96)   # under the pause button, clear of the health bars
	emote_btn.focus_mode = Control.FOCUS_NONE
	emote_btn.visible = false
	emote_btn.pressed.connect(_on_emote)
	add_child(emote_btn)

	var wm := MarginContainer.new()
	wm.add_theme_constant_override("margin_bottom", 22)
	add_child(wm)
	wm.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	wm.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wm.grow_horizontal = Control.GROW_DIRECTION_BOTH
	weapon_row = HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 12)
	wm.add_child(weapon_row)
	for w in AaEngine.WEAPONS.size():
		var b := Button.new()
		_style_button(b, false, 22, 32)
		b.custom_minimum_size = Vector2(98, 64)
		b.pivot_offset = Vector2(49, 32)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_weapon.bind(w))
		weapon_row.add_child(b)
		weapon_btns.append(b)

	_build_end_panel()

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	if ResourceLoader.exists(ONLINE_MATCH_PATH):
		online = load(ONLINE_MATCH_PATH).new("ancient_assassins", tr("Amazonia"), _online_state)
		online.started.connect(_on_online_started)
		online.remote_move.connect(_on_remote_move)
		online.remote_state.connect(_on_remote_state)
		online.remote_new_game.connect(_on_remote_new_game)
		online.status_changed.connect(_update_ui)
		add_child(online)
	var modes: Array = [
		{"text": "📜 Contracts", "sub": "Each rival is tougher than the last", "key": "contract", "action": _start_contract},
	]
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Normal", "😈 Hard", "👑 Expert"][i], "row": "cpu",
			"key": "cpu_%d" % i, "action": _new_vs_cpu.bind(i)})
	modes.append({"text": "👥 2 Players", "sub": "Take turns on one phone", "multi": true, "key": "2p", "action": _new_two_player})
	if online:
		modes.append({"text": "🌐 Online", "sub": "Fight a friend on another phone", "multi": true, "key": "online", "action": online.open_lobby})
	var cfg := {
		# Menu style (docs/MENU_STYLES.md): was S4 Monument; since 2026-11-26 the game's own
		# animated Landing (aa_landing.gd, owner's four rows). Sunlit gold + crimson kept.
		#"landing": "monument",
		#"landing_style": MenuStyles,
		"landing": "amazonia",
		"landing_style": load("res://scripts/games/ancient_assassins/aa_landing.gd"),
		"title_font": TITLE_FONT,
		"title_colors": [Color("ffd77a"), Color("e8452f")],
		"landing_colors": [Color("0d2a44"), Color("2f78d0")],
		"menu_color": GOLD,
		"help": HELP,
		"info": info,
		"play_look": "plank", "play_color": Color("c0692e"),  # STANDARDS §9.8a
		"accent": GOLD,
		"solo_heading": "Single player",
		"subtitle": "Hold, aim, release. Mind the drop.",
		"modes": modes,
		# Own animated Landing (owner, 2026-11-26): aa_landing.gd. The char picker moved
		# from the setup screen ("extra") into ⚙ Game Options, with the difficulty.
		"options": _add_game_options,
		"aa_shop": _open_shop,
		"aa_contracts": _open_contracts,   # the Contracts ladder (2026-12-13)
		# One 🏆 Records screen (Top · Badges · Stats) from the Landing and the pause menu (STANDARDS §3a);
		# they used to be three rows inside ⚙ Game Options.
		"records": true,
		"aa_wallet": _wallet,
		"aa_quick": _quick_key,
		"aa_avatar": _avatar_info,
		"aa_avatar_at": func() -> int: return clampi(world.step - world.ASK, 0, 2),   # 0 = not yet, 1 = make her hidden, 2 = show her
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		# No help in a duel (money model, owner 2026-12-23; until 2026-12-24: 🦅 Eagle Eye, the whole flight of a throw).
		"board": "Wins",
		"board_note": "Fights won against the computer, Contracts included.",
		"online": online,
	}
	if ResourceLoader.exists(LANDING_ART):
		cfg["art"] = LANDING_ART
		cfg["landing_art"] = true          # the render is the hero art: barely dimmed
		cfg["landing_art_alpha"] = 0.8   # was 0.92: the painted art is busier than the old render
	home = HomeKit.new(cfg)
	add_child(home)
	home.home.visibility_changed.connect(_fit_view)
	_fit_view()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())  # older kits used it; the kit frees it

# ---------- loading the arena (2026-12-30, aa_world.gd "loading") ----------

var _when_built: Array[Callable] = []   # what waits for the arena, in order
var load_card: Control
var _warm_rect: ColorRect
var load_bar: ProgressBar
var load_note: Label
var load_t := 0.0

## The arena is only drawn when it can be seen: the Landing covers it whole.
func _fit_view() -> void:
	view3d.render_target_update_mode = SubViewport.UPDATE_DISABLED if home.home.visible else SubViewport.UPDATE_WHEN_VISIBLE

## The Landing's amazon: made when her shaders are there, shown when the driver is through with her.
func _on_her(show_her: bool) -> void:
	if home and home._style:
		if show_her:
			home._style.show_hero()
		else:
			home._style._refresh_hero()

## `then` starts a fight: at once when the arena is there, else behind the loading card.
func _with_arena(then: Callable) -> void:
	if world.built and _when_built.is_empty():
		then.call()
		return
	_when_built.append(then)
	world.wanted = true
	if load_card == null:
		_show_load_card()

func _load_tick(delta: float) -> void:
	if world.built and _when_built.is_empty():
		return
	if world.step == world.MENU:
		_warm_pause()
	elif _warm_rect:
		_warm_rect.queue_free()
		_warm_rect = null
	world.load_tick(_defs)
	if load_card:
		load_t += delta
		load_bar.value = maxf(load_bar.value, world.load_progress())
		load_note.visible = load_t > 3.0
	if not world.built:
		return
	if load_card:
		load_card.queue_free()
		load_card = null
	var left: bool = home.home.visible   # gone back to the Landing meanwhile: nothing to start
	var todo := _when_built.duplicate()
	_when_built.clear()
	if not left:
		for c in todo:
			c.call()

## Draws one dot with the pause menu's blur before the arena's shaders are asked for: it would wait behind them all
## (10 s of standing still when Back was pressed during a first load).
func _warm_pause() -> void:
	if _warm_rect or home == null or home.pause_overlay == null or home.pause_overlay.get_child_count() == 0:
		return
	var blur := home.pause_overlay.get_child(0) as CanvasItem
	if blur == null or blur.material == null:
		return
	_warm_rect = ColorRect.new()
	_warm_rect.material = blur.material
	_warm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warm_rect.size = Vector2(1, 1)
	_warm_rect.z_index = 100
	add_child(_warm_rect)

func _show_load_card() -> void:
	load_t = 0.0
	load_card = Control.new()
	load_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("0a140e")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_card.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(LANDING_ART):
		var art := TextureRect.new()
		art.texture = load(LANDING_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(1, 1, 1, 0.35)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		load_card.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	load_card.add_child(box)
	box.anchor_left = 0.12
	box.anchor_right = 0.88
	box.anchor_bottom = 1.0
	var title := Label.new()
	title.text = tr("Preparing the jungle...")
	title.add_theme_font_override("font", ui_bold)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)
	load_bar = ProgressBar.new()
	load_bar.max_value = 1.0
	load_bar.step = 0.001
	load_bar.show_percentage = false
	load_bar.custom_minimum_size = Vector2(0, 14)
	for part in [["background", Color(0, 0, 0, 0.55)], ["fill", GOLD]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = part[1]
		sb.set_corner_radius_all(7)
		load_bar.add_theme_stylebox_override(part[0], sb)
	box.add_child(load_bar)
	load_note = Label.new()
	load_note.text = tr("The first time takes longest. After that it is quick.")
	load_note.add_theme_font_override("font", ui_font)
	load_note.add_theme_font_size_override("font_size", 22)
	load_note.visible = false
	box.add_child(load_note)
	for l in [title, load_note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(load_card)
	load_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(load_card, home.get_index())   # under the menus

func _defs() -> Array:
	var mine := my_seat if _is_online() else 0
	var out: Array = []
	for i in 2:
		var d: Dictionary = CHARS[int(engine.fighters[i].char)]
		out.append(_dressed(d) if i == mine else d)
	return out

## A character with the outfit and hair dye picked in the Shop (only on this phone).
## `look` ({"outfit": id} / {"hair": id}) overrides what she wears: the Shop's try-on.
func _dressed(d: Dictionary, look: Dictionary = {}) -> Dictionary:
	var o := _find(OUTFITS, str(look.get("outfit", _worn("outfit"))))
	var h := _find(HAIR_DYES, str(look.get("hair", _worn("hair"))))
	var st := _find(HAIR_STYLES, str(look.get("style", _worn("style"))))
	var tt := _find(TATTOOS, str(look.get("tattoo", _worn("tattoo"))))
	if o.is_empty() and h.is_empty() and st.is_empty() and tt.is_empty():
		return d
	var c := d.duplicate()
	if not o.is_empty():
		c["c1"] = o.c1
		c["c2"] = o.get("c2", d.c2)
		c["bikini"] = o.get("bikini", {})
		c["costume"] = o.get("costume", "")
	if not h.is_empty():
		c["hair_col"] = h.col
	if not st.is_empty():
		c["hair3d"] = st.base
		c["hair_extra"] = st.extra
	if not tt.is_empty():
		c["tattoo"] = int(tt.tat)
	return c

## Looks are free while subscribed (money model, owner 2026-12-23); bought ones stay for good.
func _has(id: String) -> bool:
	return (progress.owned as Array).has(id) or HomeKit.full_access()

## What she wears in a slot; a borrowed look is put away when the subscription ends.
func _worn(slot: String) -> String:
	var id := str(progress.get(slot, ""))
	return id if id == "" or _has(id) else ""

func _find(list: Array, id: String) -> Dictionary:
	for it in list:
		if it.id == id:
			return it
	return {}

func _build_end_panel() -> void:
	end_panel = ColorRect.new()
	# No dimming and no bubble (owner, 2026-11-26): the victory dance stays in full view;
	# the results stand at the side as outlined text (_layout_end).
	(end_panel as ColorRect).color = Color(0, 0, 0, 0)
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	end_panel.visible = false
	# Has its own "👁 See field" + "📋 Results" (STANDARDS §6b): tell GameInfo's
	# safety net (APK 0.41.1+) not to add a second "See board".
	end_panel.set_meta("_tamed", true)
	add_child(end_panel)
	end_margin = MarginContainer.new()
	end_margin.add_theme_constant_override("margin_left", 18)
	end_margin.add_theme_constant_override("margin_right", 18)
	end_margin.add_theme_constant_override("margin_bottom", 26)
	end_margin.add_theme_constant_override("margin_top", 26)
	end_panel.add_child(end_margin)
	end_panel.resized.connect(_layout_end)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	end_margin.add_child(box)
	end_title = Label.new()
	end_title.add_theme_font_size_override("font_size", 44)
	if title_font:
		end_title.add_theme_font_override("font", title_font)
	end_title.add_theme_color_override("font_color", GOLD)
	end_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	end_title.add_theme_constant_override("outline_size", 8)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_title)
	var stars_box := Control.new()
	stars_box.name = "Stars"
	stars_box.draw.connect(_draw_end_stars.bind(stars_box))
	box.add_child(stars_box)
	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 22)
	if ui_bold:
		end_label.add_theme_font_override("font", ui_bold)
	end_label.add_theme_color_override("font_color", Color("f3e6c8"))
	end_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	end_label.add_theme_constant_override("outline_size", 7)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(end_label)
	end_next = HomeKit.neon_button(tr("Play Again"), HomeKit.GO, 26, 62)
	end_next.pressed.connect(_on_end_next)
	box.add_child(end_next)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	box.add_child(r)
	var see := HomeKit.neon_button(tr("👁 See field"), HomeKit.BUTTON, 22, 56)
	_bare(see, Color("f3e6c8"))
	end_see = see
	see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	see.pressed.connect(_see_field)
	r.add_child(see)
	var hb := HomeKit.neon_button(tr("🏠 Home"), HomeKit.BUTTON, 22, 56)
	_bare(hb, Color("f3e6c8"))
	end_home = hb
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.pressed.connect(_go_home)
	r.add_child(hb)
	results_chip = HomeKit.neon_button(tr("📋 Results"), GOLD, 22, 56)
	results_chip.custom_minimum_size = Vector2(190, 56)
	add_child(results_chip)
	results_chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	results_chip.position.y -= 30
	results_chip.visible = false
	results_chip.pressed.connect(_show_results)

## Results beside the dancer: a column on the right in landscape (the camera
## shifts her left), a strip along the bottom in portrait.
func _layout_end() -> void:
	if end_margin == null:
		return
	var sz := end_panel.size
	var wide := sz.x > sz.y
	if wide:
		end_margin.anchor_left = 0.6
		end_margin.anchor_top = 0.0
	else:
		end_margin.anchor_left = 0.0
		end_margin.anchor_top = 0.54   # was 0.58: See field / Home ran off the bottom of a phone
	end_margin.anchor_right = 1.0
	end_margin.anchor_bottom = 1.0
	end_margin.offset_left = 0
	end_margin.offset_top = 0
	end_margin.offset_right = 0
	end_margin.offset_bottom = 0
	world.win_side = -1.0 if wide else 0.0

# ---------- setup: pick your assassin (a turning 3D preview) ----------

## ⚙ Game Options (owner, 2026-11-26): your amazon (turning 3D preview + six names)
## and the single-player difficulty (Quick Play's level), above the kit's usual options.
func _add_game_options(box: VBoxContainer) -> void:
	_add_char_picker(box)
	box.add_child(home.section("Single player difficulty"))
	box.add_child(home.choice_row(["🙂 Easy", "😐 Normal", "😈 Hard", "👑 Expert"], int(progress.get("level", 1)), _pick_level))
	var n := HomeKit.label(tr("Quick Play fights the computer at this level."), 20, Color(1, 1, 1, 0.7))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(n)

func _pick_level(i: int) -> void:
	progress["level"] = i
	_save_progress()

## What the Landing shows on the right: your amazon as she is dressed now + your emote.
func _avatar_info() -> Dictionary:
	return {"ch": _dressed(CHARS[my_char]), "emote": _worn("emote")}

func _wallet() -> int:
	return int(progress.get("wallet", 0))

func _quick_key() -> String:
	return "cpu_%d" % int(progress.get("level", 1))

func _add_char_picker(box: VBoxContainer) -> void:
	box.add_child(home.section("Your amazon"))
	_preview_box(box, 300)
	# Two rows of three names (six don't fit across a phone).
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var group := ButtonGroup.new()
	for i in CHARS.size():
		var b := HomeKit.neon_button(str(CHARS[i].name), HomeKit.BUTTON, 22, 54)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == my_char
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# §19f: bare names, a gold line under yours (framed toggles until 2026-12-24)
		HomeKit.bare_button(b, Color("f3e6c8"))
		var line := StyleBoxFlat.new()
		line.bg_color = Color(0, 0, 0, 0)
		line.border_color = GOLD
		line.border_width_bottom = 3
		for st in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, line)
		for key in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(key, GOLD)
		b.pressed.connect(_pick_char.bind(i))
		grid.add_child(b)

## A turning 3D preview of your amazon (Options and the Shop); sets picker_view.
## `interactive` (the Shop, owner 2026-11-27): drag the picture to turn her, two curved arrows
## turn her, two straight arrows zoom in and out (the wheel zooms too).
var preview_yaw := 0.0
var preview_zoom := 1.12
var preview_idle := 9.0       # seconds since the player last touched the preview
var preview_hold := ""        # the arrow being held: "rot_l" "rot_r" "zoom_in" "zoom_out"
var preview_ui := false
var preview_drag := false

func _preview_box(parent: Control, h: float, interactive: bool = false) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, h)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	if interactive:   # a lighter backdrop, so dark outfits show up
		var bg := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.2, 0.23, 0.3, 1.0)
		sb.border_color = Color(GOLD, 0.35)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(18)
		bg.add_theme_stylebox_override("panel", sb)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker_view = AaCharacter.make_stage(holder, h)
	var vc := picker_view.get_parent() as Control
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_ui = interactive
	preview_yaw = 0.0
	preview_zoom = 1.12
	preview_hold = ""
	preview_drag = false
	# The menus pause the game tree: this node keeps the preview turning.
	var tk := AaTick.new()
	tk.process_mode = Node.PROCESS_MODE_ALWAYS
	holder.add_child(tk)
	tk.ticked.connect(_preview_step)
	if interactive:
		preview_idle = 9.0
		vc.mouse_filter = Control.MOUSE_FILTER_STOP
		vc.gui_input.connect(_on_preview_input)
		# bottom corners: turn; right edge: zoom in (up) / out (down)
		_arrow(holder, "rot_l", Control.PRESET_BOTTOM_LEFT, Vector2(8, -72))
		_arrow(holder, "rot_r", Control.PRESET_BOTTOM_RIGHT, Vector2(-72, -72))
		_arrow(holder, "zoom_in", Control.PRESET_CENTER_RIGHT, Vector2(-72, -76))
		_arrow(holder, "zoom_out", Control.PRESET_CENTER_RIGHT, Vector2(-72, 8))
	_show_picker_char()
	return holder

func _arrow(holder: Control, kind: String, preset: int, off: Vector2) -> void:
	var a := AaArrow.new()
	a.kind = kind
	a.custom_minimum_size = Vector2(64, 64)
	a.size = Vector2(64, 64)
	holder.add_child(a)
	a.set_anchors_preset(preset)
	a.position = Vector2.ZERO
	a.offset_left = off.x
	a.offset_top = off.y
	a.offset_right = off.x + 64.0
	a.offset_bottom = off.y + 64.0
	if preset == Control.PRESET_BOTTOM_LEFT:
		a.anchor_top = 1.0
		a.anchor_bottom = 1.0
		a.anchor_left = 0.0
		a.anchor_right = 0.0
	elif preset == Control.PRESET_BOTTOM_RIGHT:
		a.anchor_top = 1.0
		a.anchor_bottom = 1.0
		a.anchor_left = 1.0
		a.anchor_right = 1.0
	else:
		a.anchor_top = 0.5
		a.anchor_bottom = 0.5
		a.anchor_left = 1.0
		a.anchor_right = 1.0
	a.down.connect(_preview_press)
	a.up.connect(_preview_release)

func _preview_press(kind: String) -> void:
	preview_hold = kind
	preview_idle = 0.0

func _preview_release(_kind: String) -> void:
	preview_hold = ""

func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			preview_drag = mb.pressed
			preview_idle = 0.0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			preview_zoom = clampf(preview_zoom * 1.12, 0.55, 3.2)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			preview_zoom = clampf(preview_zoom / 1.12, 0.55, 3.2)
	elif ev is InputEventMouseMotion and preview_drag:
		preview_yaw += (ev as InputEventMouseMotion).relative.x * 0.011
		preview_idle = 0.0

## Each frame: the auto-turn (paused for a few seconds after a touch), the held arrow, the camera.
func _preview_step(real: float) -> void:
	if picker_char == null or not is_instance_valid(picker_char) or picker_view == null or not is_instance_valid(picker_view):
		return
	if preview_ui:
		preview_idle += real
		match preview_hold:
			"rot_l":
				preview_yaw -= real * 2.2
			"rot_r":
				preview_yaw += real * 2.2
			"zoom_in":
				preview_zoom = clampf(preview_zoom * (1.0 + real * 1.2), 0.55, 3.2)
			"zoom_out":
				preview_zoom = clampf(preview_zoom / (1.0 + real * 1.2), 0.55, 3.2)
		if preview_idle > 3.0 and not preview_drag:
			preview_yaw += real * 0.5
		AaCharacter.frame_cam(picker_view, preview_zoom)
	else:
		preview_yaw += real * 0.5
	picker_char.rotation.y = preview_yaw

## `look` = an outfit / hair dye / style / tattoo to try on (the Shop's preview), else what she wears.
func _show_picker_char(look: Dictionary = {}) -> void:
	if picker_view == null or not is_instance_valid(picker_view):
		return
	weapon_row.visible = kill_zoom < 0.05 and world.intro_t < 0.0
	if picker_char and is_instance_valid(picker_char):
		picker_char.queue_free()
	picker_char = AaCharacter.new()
	picker_view.add_child(picker_char)
	picker_char.build(_dressed(CHARS[my_char], look), skin == "voodoo")
	picker_char.set_weapon(0, world.weapon_mesh)
	picker_char.upright = true   # stands straight in the preview (owner 2026-12-09)
	picker_char.play("idle", 0.0)   # was "ready" (a crouch)
	picker_char.rotation.y = preview_yaw

## Calls back every frame, even while the game tree is paused (menus).
class AaTick extends Node:
	signal ticked(delta: float)

	func _process(delta: float) -> void:
		ticked.emit(minf(delta, 0.05))

## A round button drawn in code (so no glyph can be missing on a phone): a curved arrow that
## turns her, or a straight arrow that zooms. Reports press and release while held.
class AaArrow extends Control:
	signal down(kind: String)
	signal up(kind: String)
	var kind := "rot_l"
	var _on := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_on = (ev as InputEventMouseButton).pressed
			queue_redraw()
			if _on:
				down.emit(kind)
			else:
				up.emit(kind)
			accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _on:
			_on = false
			queue_redraw()
			up.emit(kind)

	func _draw() -> void:
		var c := size * 0.5
		var gold := Color("ffc24a")
		draw_circle(c, 30.0, Color(0.05, 0.04, 0.03, 0.78 if not _on else 0.95))
		draw_arc(c, 30.0, 0.0, TAU, 40, Color(gold, 0.95 if _on else 0.7), 2.5, true)
		var col := gold if _on else Color(1, 1, 1, 0.92)
		if kind == "rot_l" or kind == "rot_r":
			var dirn := -1.0 if kind == "rot_l" else 1.0
			# a three-quarter circle with an arrowhead at its end
			var a0 := -PI * 0.5 - dirn * 0.1
			var a1 := a0 + dirn * PI * 1.45
			var r := 15.0
			draw_arc(c, r, minf(a0, a1), maxf(a0, a1), 28, col, 4.0, true)
			var tip := c + Vector2(cos(a1), sin(a1)) * r
			var tang := Vector2(-sin(a1), cos(a1)) * dirn
			var nrm := Vector2(cos(a1), sin(a1))
			draw_colored_polygon(PackedVector2Array([tip + tang * 9.0, tip + nrm * 8.0, tip - nrm * 8.0]), col)
		else:
			var upward := kind == "zoom_in"
			var s := -1.0 if upward else 1.0
			# a vertical arrow: shaft and head
			var tip := c + Vector2(0, s * 14.0)
			draw_line(c + Vector2(0, -s * 12.0), c + Vector2(0, s * 4.0), col, 4.0, true)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-10, -s * 11.0), tip + Vector2(10, -s * 11.0)]), col)

func _pick_char(i: int) -> void:
	my_char = i
	progress["char"] = i
	_save_progress()
	_show_picker_char()

func _update_ui() -> void:
	if engine.fighters.is_empty():
		return
	var mine := phase == "aim" and _my_turn()
	var f: Dictionary = engine.fighters[engine.turn]
	for w in weapon_btns.size():
		var b: Button = weapon_btns[w]
		var ammo: int = f.ammo[w]
		b.text = WEAPON_ICONS[w] + " " + ("∞" if ammo < 0 else str(ammo))
		b.disabled = not mine or ammo == 0
	_style_weapons()
	var tw := weapon_row.create_tween()
	tw.tween_property(weapon_row, "modulate:a", (1.0 if mine else 0.3) if phase != "over" else 0.0, 0.25)
	hud.queue_redraw()

# ---------- flow ----------

func _start_contract() -> void:
	mode = "contract"
	# The ladder's pick (2026-12-13); without one, the next contract still open (as before).
	contract = contract_pick if contract_pick >= 0 else _next_contract()
	contract_pick = -1
	_restart()

# ---------- the Contracts ladder (aa_contracts.gd) ----------

var contract_pick := -1
var ladder_info: Label

func _contract_open(i: int) -> bool:
	return i == 0 or int(progress.stars[i - 1]) > 0

func _open_contracts() -> void:
	var parts: Array = home._overlay(tr("Contracts"), GOLD, true)
	var ov: Control = parts[0]
	var col: VBoxContainer = parts[2]
	((parts[1] as Control).get_parent() as Control).visible = false   # the card's scrolling list: this screen never scrolls
	# The Landing picture, dimmed, behind the trail.
	if ResourceLoader.exists(LANDING_ART):
		var art := TextureRect.new()
		art.texture = load(LANDING_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.3, 0.32, 0.29)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.add_child(art)
		ov.move_child(art, 0)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stops: Array = []
	for i in CONTRACTS.size():
		var rc: Dictionary = CHARS[(my_char + 1 + i) % CHARS.size()]
		stops.append({"place": tr(CONTRACTS[i].place), "name": rc.name, "col": rc.c1,
			"stars": int(progress.stars[i]), "open": _contract_open(i)})
	var trail = AaContracts.new()
	trail.setup(stops, _next_contract(), _on_ladder_pick, title_font, ui_bold)
	col.add_child(trail)
	ladder_info = HomeKit.label("", 22, Color("f3e6c8"))
	ladder_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ladder_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ui_bold:
		ladder_info.add_theme_font_override("font", ui_bold)
	var low := size.y < 620.0   # a low window (large text): the words and Start share a line
	var go := HomeKit.neon_button(tr("Start"), HomeKit.GO, 26 if low else 30, 56 if low else 84)
	if low:
		trail.custom_minimum_size.y = 128
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 16)
		col.add_child(foot)
		foot.add_child(ladder_info)
		foot.add_child(go)
		ladder_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ladder_info.add_theme_font_size_override("font_size", 19)
		go.custom_minimum_size.x = 260
	else:
		col.add_child(ladder_info)
		col.add_child(go)
	go.pressed.connect(_on_ladder_start.bind(ov))
	home.dress_play.call_deferred(go)   # the main action of this screen wears the game's own plank, not green (STANDARDS §9.8a)
	_on_ladder_pick(_next_contract())
	home._show_overlay(ov)

func _on_ladder_pick(i: int) -> void:
	contract_pick = i
	if ladder_info and is_instance_valid(ladder_info):
		var c: Dictionary = CONTRACTS[i]
		ladder_info.text = tr("Contract %d of 8") % (i + 1) + " · " + tr(c.place) + "\n" \
			+ tr("vs %s") % str(CHARS[(my_char + 1 + i) % CHARS.size()].name) + " · " + tr(LEVELS[int(c.level)])

func _on_ladder_start(ov: Control) -> void:
	home._close_overlay(ov)
	for m in home.cfg.get("modes", []):
		if str(m.get("key", "")) == "contract":
			home.start_mode(m)
			return
	home.play_now(_start_contract)

func _new_vs_cpu(level: int) -> void:
	mode = "cpu"
	cpu_level = level
	_restart()

func _new_two_player() -> void:
	mode = "2p"
	_restart()

func _next_contract() -> int:
	var st: Array = progress.stars
	for i in st.size():
		if int(st[i]) == 0:
			return i
	for i in st.size():
		if int(st[i]) < 3:
			return i
	return st.size() - 1

func _rival_char() -> int:
	return (my_char + 1 + (contract if mode == "contract" else 0)) % CHARS.size()

func _restart() -> void:
	if not world.built:
		_with_arena(_restart)
		return
	if _is_online():
		online.new_game()
		if online.is_host():
			_online_reset()
		else:
			_wait_for_host()
		return
	SaveUtil.delete(SAVE_PATH)
	var opts := {"chars": [my_char, _rival_char()]}
	if _vs_cpu():   # Shop upgrades count against the computer and online, not on 1 phone with 2 players
		var st := _my_stats()
		opts.merge({"pow": [st.pow, 100], "armor": [st.armor, 0], "dodge": [st.dodge, 0]})
	if mode == "contract":
		var c: Dictionary = CONTRACTS[contract]
		opts.merge({"dist": c.dist, "wind_max": c.wind, "style": c.style, "hp": [AaEngine.MAX_HP, c.hp]})
		cpu_level = int(c.level)
	engine.reset(-1, opts)
	_begin()
	if mode == "contract":
		_show_banner(tr("Contract %d of 8") % (contract + 1) + "\n" + tr(CONTRACTS[contract].place))

func _begin() -> void:
	_reset_fx()
	_music("play", "lively", 2)
	_start_turn()
	world.snap_camera(_view_seat())
	_start_intro()

## The VS card over a camera flyover from the rival to your shoulder; a tap skips it.
func _start_intro() -> void:
	world.start_intro(_view_seat())
	_sound("voice/fight", -4.0)

## A fresh fight on screen: the arena and assassins rebuilt, effects cleared.
func _reset_fx() -> void:
	started = true
	result_recorded = false
	kill_target = -1
	tscale = 1.0
	slow_t = 0.0
	kill_zoom = 0.0
	floats.clear()
	held.clear()
	holding = false
	hurt = [0.0, 0.0]
	throw_t = [9.0, 9.0]
	end_panel.visible = false
	results_chip.visible = false
	world.rebuild(_defs())
	world.hide_projectile()
	world.celebrate(0, false)
	hp_disp = [float(engine.fighters[0].hp), float(engine.fighters[1].hp)]
	hp_ghost = hp_disp.duplicate()
	bar_shake = [0.0, 0.0]
	hitstop = 0.0
	stars_t = -1.0

func _is_online() -> bool:
	return online != null and online.is_online()

func _vs_cpu() -> bool:
	return mode == "cpu" or mode == "contract"

func _my_turn() -> bool:
	if _is_online():
		return engine.turn == my_seat and online.can_act(true)
	return mode == "2p" or engine.turn == 0

## Whose shoulder the camera is over: this phone's player, or in 2 Players the
## one throwing.
func _view_seat() -> int:
	if _is_online():
		return my_seat
	if mode == "2p":
		if not engine.shot.is_empty():
			return int(engine.shot.owner)
		return engine.turn
	return 0

func _name(i: int) -> String:
	return str(CHARS[int(engine.fighters[i].char)].name)

func _who(i: int) -> String:
	if _is_online():
		return tr("You") if i == my_seat else online.opponent_name()
	if _vs_cpu():
		return tr("You") if i == 0 else tr("Computer")
	return tr("Player %d") % (i + 1)

func _start_turn() -> void:
	holding = false
	turn_snap = engine.snapshot()
	if engine.is_over():
		_game_over()
		return
	for i in 2:
		world.chars[i].set_weapon(int(engine.fighters[i].weapon) if i == engine.turn else 0, world.weapon_mesh)
	if _is_online():
		phase = "aim" if engine.turn == my_seat else "wait"
		if phase == "aim":
			_show_banner(tr("Your turn"))
	elif _vs_cpu() and engine.turn == 1:
		phase = "cpu"
		phase_t = 0.0
		cpu_plan = {}
		cpu_ready = false
	else:
		phase = "aim"
		if mode == "2p":
			_show_banner(tr("%s's turn") % _who(engine.turn))
	_update_ui()

func _show_banner(text: String) -> void:
	banner = text
	banner_t = 1.8
	banner_age = 0.0

func _on_weapon(w: int) -> void:
	if phase != "aim" or not _my_turn():
		return
	if engine.pick_weapon(engine.turn, w):
		_sound("sword/draw_rpg", -6.0)
		world.chars[engine.turn].set_weapon(w, world.weapon_mesh)
	_update_ui()

func _throw() -> void:
	held.clear()
	holding = false
	var i: int = engine.turn
	var w: int = engine.fighters[i].weapon
	if engine.fighters[i].ammo[w] == 0:
		w = 0
	kill_target = -1
	var r: Dictionary = engine.predict(i, engine.yaw_of(i), engine.angle_of(i), w)
	if r.f >= 0 and r.f != i:
		var dmg: int = engine.damage(i, r.f, AaEngine.WEAPONS[w], r.zone)
		if dmg >= int(engine.fighters[r.f].hp):
			kill_target = r.f
	engine.throw()
	throw_t[i] = 0.0
	world.chars[i].play("throw", 0.08, true)
	world.chars[i].queue_after("idle")
	world.chars[i].set_weapon(-1, world.weapon_mesh)
	world.show_projectile(w)
	if w == 1:
		_sound("sword/swing_axe", -2.0)
	else:
		_sound("sword/swing_katana", -2.0)
	phase = "fly"
	_update_ui()

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_kill_cam(delta)
	var real := delta
	delta *= tscale
	if hitstop > 0.0:   # a few frames' freeze on a hit: the blow lands
		hitstop -= real
		delta *= 0.04
	banner_age += real
	for i in 2:
		if engine.fighters.size() == 2:
			var hp := float(engine.fighters[i].hp)
			hp_disp[i] = move_toward(hp_disp[i], hp, real * 160.0)
			hp_ghost[i] = move_toward(hp_ghost[i], hp_disp[i], real * (12.0 if hp_ghost[i] - hp_disp[i] < 30.0 else 60.0))
		bar_shake[i] = maxf(0.0, bar_shake[i] - real * 2.5)
	if engine.fighters.size() == 2:
		aim_disp = lerpf(aim_disp, engine.angle_of(engine.turn), minf(1.0, real * 14.0))
	weapon_row.visible = kill_zoom < 0.05 and world.intro_t < 0.0
	if emote_btn:
		var me := my_seat if _is_online() else 0
		emote_btn.visible = started and _worn("emote") != "" and phase in ["aim", "cpu", "settle"] and not holding \
			and throw_t[me] > 0.7 and hurt[me] <= 0.0 and world.intro_t < 0.0 and not engine.is_over()
	if stars_t >= 0.0:
		stars_t += real
		var sb := end_panel.find_child("Stars", true, false)
		if sb:
			sb.queue_redraw()
	if not started:
		if world.built:
			world.tick(real, {"view": 0})
		return
	banner_t = maxf(0.0, banner_t - real)
	red_flash = maxf(0.0, red_flash - real * 1.5)
	shake = maxf(0.0, shake - real * 3.0)
	for i in 2:
		hurt[i] = maxf(0.0, hurt[i] - delta)
		throw_t[i] += delta
	for f in floats:
		f[2] += real
	floats = floats.filter(func(f): return f[2] < 1.4)
	if holding:
		hold_t += real
	var in_intro: bool = world.intro_t >= 0.0
	match "intro" if in_intro else phase:
		"intro":
			pass   # the flyover: nobody acts yet
		"aim":
			if _my_turn():
				_keys(real)
		"cpu":
			_cpu_step(delta)
		"fly":
			var shot_v: Vector3 = engine.shot.v if not engine.shot.is_empty() else Vector3.ZERO
			var shot_w: int = engine.shot.w if not engine.shot.is_empty() else 0
			for ev in engine.step(delta):
				_on_landed(ev, shot_v, shot_w)
			if engine.last_dodge >= 0:
				var df: int = engine.last_dodge
				engine.last_dodge = -1
				floats.append([tr("DODGE!"), engine.feet(df) + Vector3(0, 1.4, 0), 0.0, Color("8fe8ff")])
				world.chars[df].knock(0.45)
				_sound("impact/soft_medium", -6.0)
			if engine.shot.is_empty():
				world.hide_projectile()
				phase = "settle"
				phase_t = 1.4   # was 0.9: the chase cam holds on where it landed
		"settle":
			phase_t -= delta
			if phase_t <= 0.0:
				_after_throw()
	_animate()
	var aiming := -1
	if (phase == "aim" and _my_turn() and (holding or not held.is_empty())) or (phase == "cpu" and cpu_ready):
		aiming = engine.turn
	world.view3d_shake = shake
	world.tick(real, {"view": _view_seat(), "aiming": aiming, "show_ribbon": phase == "aim" and aiming >= 0,
		"kill": kill_target, "zoom": kill_zoom,
		"chase": phase in ["fly", "settle"] and not engine.is_over(),
		"ghost": engine.turn if phase == "aim" and _my_turn() else -1,
		"my_aim": phase == "aim" and _my_turn(),
		"winner": engine.winner if phase == "over" and kill_zoom <= 0.01 else -1})
	hud.queue_redraw()

func _on_emote() -> void:
	var me := my_seat if _is_online() else 0
	var id := _worn("emote")
	if id != "" and me < world.chars.size():
		world.chars[me].play_emote(id)

## Each assassin's animation from the state of play.
func _animate() -> void:
	var mine := my_seat if _is_online() else 0
	for i in 2:
		var c = world.chars[i]
		var f: Dictionary = engine.fighters[i]
		c.set_dance(_worn("dance") if i == mine else "")   # your Shop dance
		if int(f.hp) <= 0:
			c.play("death", 0.15)
		elif phase == "over" and engine.winner == i:
			c.play("win", 0.4)
		elif hurt[i] > 0.0 or throw_t[i] < 0.5:
			pass   # hit / throw clips play out
		elif engine.turn == i and ((phase == "aim" and _my_turn() and holding) or (phase == "cpu" and cpu_ready)):
			c.play("aim", 0.2)
		elif engine.turn == i and phase in ["aim", "cpu"]:
			c.play("ready", 0.3)
		else:
			c.play("idle", 0.4)

func _keys(delta: float) -> void:
	if held.is_empty():
		return
	var i: int = engine.turn
	var y: float = engine.yaw_of(i)
	var p: float = engine.angle_of(i)
	if held.has("up"):
		p += 15.0 * delta
	if held.has("down"):
		p -= 15.0 * delta
	# Left / right no longer aim (locked on the rival); y stays 0.
	engine.set_aim(i, y, p)

func _on_landed(ev: Dictionary, v: Vector3, w: int) -> void:
	var p: Vector3 = ev.p if ev.has("p") else Vector3.ZERO
	match ev.kind:
		"hit":
			var f: int = ev.f
			hurt[f] = 0.45
			var head: bool = ev.zone == "head"
			hitstop = 0.11 if head else 0.07
			bar_shake[f] = 1.0
			world.chars[f].flash()
			world.chars[f].knock(1.5 if head else 1.0, int(engine.fighters[f].hp) <= 0)
			if int(engine.fighters[f].hp) <= 0:
				world._delay(0.9, world.burst.bind(engine.feet(f) + Vector3(0, 0.1, 0), "ko"))
			world.chars[f].play("hit_head" if head else "hit", 0.05, true)
			if int(engine.fighters[f].hp) > 0:
				world.chars[f].queue_after("idle")
			world.burst(p, "hit_head" if head else "hit")
			_sound("impact/punch_heavy", 0.0)
			if head:
				_sound("sword/clash_spear", -4.0)
			var txt := "−%d" % ev.dmg
			if head:
				txt = tr("HEADSHOT!") + "  " + txt
			floats.append([txt, p + Vector3(0, 0.4, 0), 0.0, GOLD if head else Color("fff3dc")])
			if f == _view_seat():
				red_flash = 1.0
				shake = 1.0
			if f == kill_target and int(engine.fighters[f].hp) <= 0:
				slow_t = 1.3
				_show_banner(tr("Finishing blow!"))
				_sound("sword/clash_spear", 0.0)
			if head and info and f != engine.turn and _counts_for_me(engine.turn):
				info.add("Headshots")
		"stick":
			world.burst(p, ev.surface)
			world.leave_stuck(p, v, w, ev.surface)
			match ev.surface:
				"stone":
					_sound("sword/clash_spear", -6.0)
				"water":
					_sound("impact/soft_heavy", -4.0)
				_:
					_sound("impact/soft_medium", -2.0)

## The kill cam (real time): near the finishing blow and a moment after it,
## time runs at a fifth and the camera moves beside the victim.
func _kill_cam(delta: float) -> void:
	var want := false
	if kill_target >= 0 and phase in ["fly", "settle", "over"] and not engine.fighters.is_empty():
		var head: Vector3 = engine.feet(kill_target) + Vector3(0, 1.4, 0)
		if not engine.shot.is_empty() and (engine.shot.p as Vector3).distance_to(head) < 9.0:
			want = true
		elif engine.shot.is_empty() and slow_t > 0.0:
			slow_t -= delta
			want = true
	tscale = move_toward(tscale, 0.2 if want else 1.0, delta * 4.0)
	kill_zoom = move_toward(kill_zoom, 1.0 if want else 0.0, delta * (3.0 if want else 1.2))

## Does a throw by fighter i count for this phone's stats? (not the computer's)
func _counts_for_me(i: int) -> bool:
	if _is_online():
		return i == my_seat
	return mode == "2p" or i == 0

func _after_throw() -> void:
	engine.settle()
	if pending_state != null:
		var st = pending_state
		pending_state = null
		_apply_state(st)
	else:
		_start_turn()
	if _is_online() and online.is_host():
		online.push_state()  # the host's copy is the one that counts

func _cpu_step(delta: float) -> void:
	phase_t += delta
	var i: int = engine.turn
	if phase_t < 0.6:
		return
	if cpu_plan.is_empty():
		cpu_plan = engine.cpu_plan(i, cpu_level)
		engine.pick_weapon(i, cpu_plan.weapon)
		world.chars[i].set_weapon(int(cpu_plan.weapon), world.weapon_mesh)
		_update_ui()
		return
	if not cpu_ready:
		cpu_ready = engine.cpu_think(cpu_plan)  # a slice per frame: no freeze
		return
	# Swing the aim towards the plan, hold a moment, let go.
	var y: float = engine.yaw_of(i)
	var p: float = engine.angle_of(i)
	var dy: float = cpu_plan.yaw - y
	var dp: float = cpu_plan.pitch - p
	engine.set_aim(i, y + clampf(dy, -30.0 * delta, 30.0 * delta), p + clampf(dp, -40.0 * delta, 40.0 * delta))
	if absf(dy) < 0.15 and absf(dp) < 0.15 and phase_t > 2.2:
		engine.set_aim(i, cpu_plan.yaw, cpu_plan.pitch)
		_throw()

func _game_over() -> void:
	phase = "over"
	started = true
	if not _is_online():
		SaveUtil.delete(SAVE_PATH)
	if result_recorded:
		return
	result_recorded = true
	var w: int = engine.winner
	var msg := ""
	end_next.text = tr("Play Again")
	if _is_online():
		var won: bool = w == my_seat
		msg = online.result_text(won)
		_pay(ONLINE_WIN_STARS if won else LOSS_STARS)
		msg += "\n" + _paid_text()
		if info:
			info.result("win" if won else "loss", true)
			msg += "\n" + info.summary(["Online wins", "Online losses"])
		_sound("voice/you_win" if won else "voice/you_lose")
	elif _vs_cpu():
		var won: bool = w == 0
		var hp: int = engine.fighters[0].hp
		msg = tr("You win!") if won else tr("The computer wins!")
		if mode == "contract":
			msg = tr("Contract %d of 8") % (contract + 1) + " · " + tr(CONTRACTS[contract].place) + "\n" + msg
			if won:
				var stars := 1 + (1 if hp >= AaEngine.MAX_HP / 2 else 0) + (1 if hp >= AaEngine.MAX_HP else 0)
				progress.stars[contract] = maxi(int(progress.stars[contract]), stars)
				_save_progress()
				# msg += "\n" + "★".repeat(stars) + "☆".repeat(3 - stars)   # the big stars above show it
				if contract < CONTRACTS.size() - 1:
					end_next.text = tr("Next contract")
		if info:
			info.result("win" if won else "loss")
			if won:
				info.add("Wins (%s)" % LEVELS[cpu_level])
				if hp >= AaEngine.MAX_HP:
					info.add("Flawless wins")
			if mode == "contract":
				var done := 0
				var total := 0
				for s in progress.stars:
					done += 1 if int(s) > 0 else 0
					total += int(s)
				info.high("Contracts completed", done)
				info.high("Contract stars", total)
			msg += "\n" + info.summary(["Wins", "Losses", "Best streak"])
		_pay((WIN_STARS[clampi(cpu_level, 0, 3)] + (FLAWLESS_BONUS if hp >= AaEngine.MAX_HP else 0)) if won else LOSS_STARS)
		msg += "\n" + _paid_text()
		if won and hp >= AaEngine.MAX_HP:
			_sound("voice/flawless_victory")
		else:
			_sound("voice/you_win" if won else "voice/you_lose")
	else:
		msg = tr("%s wins!") % (_who(w) + " (" + _name(w) + ")")
		_sound("voice/winner")
		if info:
			info.add("2-player games")
			info.celebrate(msg)
	var low := size.y < 620.0   # a low window (large text): the title says who won, the totals are in 🏆 Records
	if low and mode != "2p":
		if info:
			msg = msg.replace("\n" + info.summary(["Wins", "Losses", "Best streak"]), "")
		for line in ["You win!", "The computer wins!"]:
			msg = msg.replace("\n" + tr(line), "").trim_prefix(tr(line) + "\n")
	end_label.add_theme_font_size_override("font_size", 18 if low else 22)
	end_title.add_theme_font_size_override("font_size", 34 if low else 44)
	(end_label.get_parent() as VBoxContainer).add_theme_constant_override("separation", 6 if low else 12)
	for b in [end_see, end_home]:
		(b as Button).add_theme_font_size_override("font_size", 17 if low else 22)
	end_label.text = msg
	# The headline, the Contract stars, petals round the winner.
	var won_here: bool = (w == my_seat) if _is_online() else (w == 0 if _vs_cpu() else true)
	end_title.text = (tr("Victory") if won_here else tr("Defeat")).to_upper() if mode != "2p" else _name(w).to_upper()
	end_title.add_theme_color_override("font_color", GOLD if won_here else Color("ff6a5a"))
	end_stars = 0
	if mode == "contract" and w == 0:
		var hp0: int = engine.fighters[0].hp
		end_stars = 1 + (1 if hp0 >= AaEngine.MAX_HP / 2 else 0) + (1 if hp0 >= AaEngine.MAX_HP else 0)
	stars_t = 0.0
	world.celebrate(w, true)
	_layout_end()
	end_panel.visible = true
	end_panel.modulate.a = 0.0
	var tw := end_panel.create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(end_panel, "modulate:a", 1.0, 0.35)
	results_chip.visible = false
	_update_ui()

func _on_end_next() -> void:
	if mode == "contract" and engine.winner == 0 and contract < CONTRACTS.size() - 1:
		contract += 1
	_restart()

func _see_field() -> void:
	end_panel.visible = false
	results_chip.visible = true

func _show_results() -> void:
	results_chip.visible = false
	end_panel.visible = true

# ---------- input: hold, drag to aim, release ----------

func _on_touch(event: InputEvent) -> void:
	if world.intro_t >= 0.0:
		if event is InputEventMouseButton and event.pressed:
			world.skip_intro()
		return
	if phase != "aim" or not _my_turn() or not started:
		return
	var i: int = engine.turn
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			holding = true
			hold_t = 0.0
			drag_from = event.position
			aim_from = Vector2(engine.yaw_of(i), engine.angle_of(i))
			world.chars[i].play("aim_in", 0.1, true)
			world.chars[i].queue_after("aim")
		elif holding:
			holding = false
			if hold_t >= HOLD_MIN:
				if _is_online():
					online.send_move({"y": engine.aim[i][0], "p": engine.aim[i][1], "w": engine.fighters[i].weapon})
				_throw()
	elif event is InputEventMouseMotion and holding:
		var d: Vector2 = event.position - drag_from
		var k := 720.0 / maxf(size.x, 1.0)
		# Up / down only: left / right is locked on the rival (was aim_from.x + d.x * k * YAW_PER_PX).
		engine.set_aim(i, 0.0, aim_from.y - d.y * k * PITCH_PER_PX)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var map := {KEY_UP: "up", KEY_DOWN: "down", KEY_RIGHT: "right", KEY_LEFT: "left"}
	if map.has(event.keycode):
		if event.pressed:
			held[map[event.keycode]] = true
		else:
			held.erase(map[event.keycode])
	elif event.pressed and not event.echo and phase == "aim" and _my_turn() and started:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			var i: int = engine.turn
			if _is_online():
				online.send_move({"y": engine.aim[i][0], "p": engine.aim[i][1], "w": engine.fighters[i].weapon})
			_throw()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_3:
			_on_weapon(event.keycode - KEY_1)

# ---------- online ----------

func _online_state() -> Dictionary:
	return turn_snap

func _on_online_started(my_player: int) -> void:
	mode = "online"
	my_seat = 0 if my_player == 1 else 1
	home.hide_home()  # an online fight never touches the local save
	_with_arena(_online_begin)

func _online_begin() -> void:
	if not _is_online():
		return   # left while the arena was loading
	if online.is_host():
		_online_reset()
	else:
		_wait_for_host()
		online.send_move({"char": my_char, "stats": _my_stats()})

var guest_stats := {"pow": 100, "armor": 0, "dodge": 0}   # host side: what the guest's ranks do (arrives with their character)

func _online_reset() -> void:
	var me := _my_stats()
	engine.reset(-1, {"chars": [my_char, (my_char + 1) % CHARS.size()],
		"pow": [me.pow, guest_stats.pow], "armor": [me.armor, guest_stats.armor], "dodge": [me.dodge, guest_stats.dodge]})
	_begin()
	online.push_state()

func _wait_for_host() -> void:
	started = true
	phase = "wait"
	end_panel.visible = false
	results_chip.visible = false
	_show_banner(tr("Waiting for the other player..."))
	_update_ui()

func _on_remote_new_game() -> void:
	if not world.built:
		_with_arena(_on_remote_new_game)
		return
	if online.is_host():
		_online_reset()
	else:
		_wait_for_host()

func _on_remote_move(p: Dictionary) -> void:
	if not world.built:
		_with_arena(_on_remote_move.bind(p))
		return
	if p.has("char"):
		if online.is_host():
			var c := clampi(int(p.char), 0, CHARS.size() - 1)
			if c == my_char:
				c = (c + 1) % CHARS.size()
			engine.fighters[1].char = c
			var gs = p.get("stats", {})
			if gs is Dictionary:   # the most a legit rank set can reach: +100% damage, -63% taken, 50% dodge
				guest_stats = {"pow": clampi(int(gs.get("pow", 100)), 100, 100 + MAX_RANK), "armor": clampi(int(gs.get("armor", 0)), 0, 64),
					"dodge": clampi(int(gs.get("dodge", 0)), 0, 5 * MAX_RANK)}
				engine.fighters[1].pow = guest_stats.pow
				engine.fighters[1].armor = guest_stats.armor
				engine.fighters[1].dodge = guest_stats.dodge
			world.rebuild(_defs())
			if phase == "aim" or phase == "wait":
				turn_snap = engine.snapshot()
			online.push_state()
		return
	if not p.has("y") or engine.is_over() or engine.turn == my_seat:
		return
	if phase != "wait" and phase != "aim":
		return
	var i: int = engine.turn
	engine.pick_weapon(i, int(p.get("w", 0)))
	engine.aim[i] = [clampi(int(p.y), -350, 350), clampi(int(p.p), -100, 800)]
	_throw()

func _on_remote_state(st: Dictionary) -> void:
	if not world.built:
		_with_arena(_on_remote_state.bind(st))
		return
	if phase == "fly" or phase == "settle":
		pending_state = st  # after this throw lands
		return
	_apply_state(st)

func _apply_state(st: Dictionary) -> void:
	var same: bool = engine.seed_ == int(st.get("seed", -1))
	var chars_before := [int(engine.fighters[0].char), int(engine.fighters[1].char)] if engine.fighters.size() == 2 else []
	if not engine.from_dict(st):
		return
	if not same:
		_reset_fx()
		_sound("voice/fight", -4.0)
		world.snap_camera(_view_seat())
	elif chars_before != [int(engine.fighters[0].char), int(engine.fighters[1].char)]:
		world.rebuild(_defs())
	_start_turn()

# ---------- pause / save ----------

func _on_pause() -> void:
	held.clear()
	holding = false
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or engine.is_over() or _is_online() or phase == "over":
		return
	if phase == "settle" and (int(engine.fighters[0].hp) <= 0 or int(engine.fighters[1].hp) <= 0):
		engine.settle()   # left in the slow motion after the last hit: the fight is decided, so it counts
		_game_over()
		return
	var e = engine
	if phase == "fly" or phase == "settle":
		# Left while a throw is on its way: it lands in the saved copy (2026-12-24; before, Resume gave the throw back).
		e = AaEngine.new()
		e.from_dict(engine.to_dict())
		e.shot = engine.shot.duplicate(true)
		for n in 1200:
			if e.shot.is_empty():
				break
			e.step(1.0 / 60.0)
		e.settle()
	SaveUtil.write(SAVE_PATH, {"engine": e.to_dict(), "mode": mode, "level": cpu_level, "contract": contract, "v": 2})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	match str(d.get("mode", "cpu")):
		"2p":
			return tr("2 Players")
		"contract":
			return tr("Contract %d of 8") % (int(d.get("contract", 0)) + 1)
	return tr("vs Computer") + " (" + tr(LEVELS[clampi(int(d.get("level", 1)), 0, 3)]) + ")"

func _load_saved_game() -> void:
	if not world.built:
		_with_arena(_load_saved_game)
		return
	var d = SaveUtil.read(SAVE_PATH)
	# Saves from the 2D version (no "v": 2) can't be resumed: a new fight instead.
	if d == null or int(d.get("v", 1)) < 2 or not d.has("engine") or not engine.from_dict(d.engine):
		_new_vs_cpu(1)
		return
	mode = str(d.get("mode", "cpu"))
	if mode == "online":
		mode = "cpu"
	cpu_level = clampi(int(d.get("level", 1)), 0, 3)
	contract = clampi(int(d.get("contract", 0)), 0, CONTRACTS.size() - 1)
	if engine.is_over():   # the throw in the air when the game was left ended the fight
		_reset_fx()
		world.snap_camera(_view_seat())
		_game_over()
		return
	_begin()

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary and d.get("stars") is Array and (d.stars as Array).size() == CONTRACTS.size():
		var st: Array = []
		for s in d.stars:
			st.append(clampi(int(s), 0, 3))
		var owned: Array = []
		for o in d.get("owned", []):
			owned.append(str(o))
		var up := {}
		var du = d.get("up", {})
		if du is Dictionary:
			for k in du:
				up[str(k)] = clampi(int(du[k]), 0, MAX_RANK)
		var wallet := maxi(0, int(d.get("wallet", 0)))
		if int(d.get("up_v", 1)) < 2:
			# The old 3-level upgrades (+5% a level) become ranks (5 ranks = 5%); the Quiver is gone: its stars come back.
			up = {"edge": 5 * int(up.get("edge", 0)), "hide": 5 * int(up.get("hide", 0))}
			wallet += [0, 30, 90][clampi(int((du as Dictionary).get("quiver", 0)) if du is Dictionary else 0, 0, 2)]
		progress = {"stars": st, "char": clampi(int(d.get("char", 0)), 0, CHARS.size() - 1),
			"wallet": wallet, "earned": maxi(0, int(d.get("earned", 0))),
			"owned": owned, "outfit": str(d.get("outfit", "")), "hair": str(d.get("hair", "")),
			"style": str(d.get("style", "")), "emote": str(d.get("emote", "")), "dance": str(d.get("dance", "")), "tattoo": str(d.get("tattoo", "")), "up": up, "up_v": 2,
			"level": clampi(int(d.get("level", 1)), 0, LEVELS.size() - 1)}

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		var n := 0
		for v in progress.stars:
			if int(v) > 0:
				n += 1
		cloud.report_completion(n, CONTRACTS.size())

## Cloud vs device (STANDARDS §18): the copy with more contracts cleared (then stars) wins.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", [])
	var n := 0
	if st is Array:
		for v in st:
			n += (4 + int(v)) if int(v) > 0 else 0
	# Then the stars ever earned (Shop, 2026-11-25): a tie goes to the copy that played more.
	return n * 1000000 + mini(int(d.get("earned", 0)), 999999)

# ---------- shop (2026-11-25) ----------

## What your ranks do, as the engine takes them: damage %, damage taken off %, dodge in tenths of a percent.
func _my_stats() -> Dictionary:
	return {"pow": 100 + _up("edge"), "armor": int(roundf(100.0 * (1.0 - pow(0.99, _up("hide"))))), "dodge": 5 * _up("dodge")}

## A rank's price: 10 stars, +1 for every ten ranks already bought (10 up to 19; 1450 per upgrade, 4350 for all three).
func _rank_cost(rank: int) -> int:
	return 10 + rank / 10

func _ranks_cost(rank: int, n: int) -> int:
	var t := 0
	for k in n:
		t += _rank_cost(rank + k)
	# Upgrades are gear: subscribers pay 25% fewer stars (money model, owner 2026-12-23).
	return ceili(t * 0.75) if HomeKit.full_access() else t

func _up(id: String) -> int:
	return int((progress.get("up", {}) as Dictionary).get(id, 0))

var _last_paid := 0

func _pay(n: int) -> void:
	_last_paid = n
	if n <= 0:
		return
	progress["wallet"] = int(progress.get("wallet", 0)) + n
	progress["earned"] = int(progress.get("earned", 0)) + n
	_save_progress()
	_update_shop_btn()

func _paid_text() -> String:
	return tr("+%d ⭐ for the Shop (%d ⭐)") % [_last_paid, int(progress.get("wallet", 0))]

func _update_shop_btn() -> void:
	if shop_btn and is_instance_valid(shop_btn):
		shop_btn.text = tr("🛒 Shop") + "   ⭐ %d" % int(progress.get("wallet", 0))

## The Shop (owner, 2026-11-26): a turning preview of your amazon stays at the top.
## Tapping a row's name (left) puts that outfit / hair dye on her in the preview;
## only the price button (right) buys, after a "Buy ... for N ⭐?" confirmation.
var shop_body: VBoxContainer
var shop_wallet: Label
var shop_overlay: Control
var shop_try := {}             # {"outfit": id} / {"hair": id}: what the preview wears
var shop_try_label: Label
var shop_group: ButtonGroup
var shop_confirm: Control

func _open_shop() -> void:
	var parts: Array = home._overlay(tr("🛒 Shop"), GOLD, true)
	shop_overlay = parts[0]
	shop_body = parts[1]
	var col: VBoxContainer = parts[2]
	(shop_overlay.get_meta("nav") as Button).text = tr("‹ Back")
	shop_overlay.tree_exited.connect(_after_shop)
	shop_try = {}
	# the preview, pinned between the title bar and the scrolling list
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	var vs := get_viewport_rect().size
	if vs.x > vs.y * 1.1:
		# PC / landscape (owner 2026-12-09): the list along the left, her on the right half.
		var scroll := shop_body.get_parent() as Control
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(row)
		col.move_child(row, scroll.get_index())
		col.remove_child(scroll)
		row.add_child(scroll)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_stretch_ratio = 1.0
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.size_flags_stretch_ratio = 1.0
		row.add_child(pv)
		var holder := _preview_box(pv, 340, true)
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		col.add_child(pv)
		col.move_child(pv, 1)
		_preview_box(pv, 340, true)
	shop_try_label = HomeKit.label("", 20, GOLD)
	shop_try_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(shop_try_label)
	shop_overlay.show()
	_fill_shop()
	_show_try()

func _after_shop() -> void:
	shop_try = {}
	_update_shop_btn()
	if home and is_instance_valid(home):
		home.refresh()
	if world and world.built and not started:
		world.rebuild(_defs())

func _wallet_text() -> String:
	return tr("You have %d ⭐") % int(progress.get("wallet", 0))

func _fill_shop() -> void:
	if shop_body == null or not is_instance_valid(shop_body):
		return
	for c in shop_body.get_children():
		c.queue_free()
	shop_group = ButtonGroup.new()
	shop_group.allow_unpress = true
	shop_wallet = HomeKit.label(_wallet_text(), 30, GOLD)
	shop_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(shop_wallet)
	var how := HomeKit.label(tr("Win fights to earn stars: Easy 3, Normal 5, Hard 7, Expert 9, +2 flawless; online win 5; a loss 1."), 20, Color(1, 1, 1, 0.7))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(how)
	var tip := HomeKit.label(tr("Tap a name to try it on; tap the price to buy."), 20, Color(1, 1, 1, 0.7))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_body.add_child(tip)
	# Folders (owner 2026-11-28): each group opens and closes; Upgrades first, since they matter most.
	var hc: Color = CHARS[my_char].hair_col
	_group("up", tr("Upgrades"))
	var note := HomeKit.label(tr("Upgrades count against the computer and online, not on 1 phone with 2 players."), 20, Color(1, 1, 1, 0.7))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_into.add_child(note)
	if HomeKit.full_access():
		shop_into.add_child(HomeKit.label("★ " + tr("Your prices are 25% lower while you subscribe."), 20, LEAF, true))
	for u in UPGRADES:
		_upgrade_row(u)
	_group("colours", tr("Outfit colours · 50 ⭐"))
	_shop_row(tr("Her own colours"), tr("Wearing") if str(progress.outfit) == "" else tr("Wear"), CHARS[my_char].c1, str(progress.outfit) == "", _wear.bind("outfit", ""), {"outfit": "-"})
	var tier := ""
	for o in OUTFITS:
		var t: String = o.get("tier", "")
		if t != tier and t != "":
			tier = t
			_group("tier_" + t, tr({"Bikinis": "Bikinis · 75 ⭐", "Costumes": "Costumes · 100 ⭐", "Legendary": "Legendary · 150 ⭐"}[t]))
		_look_row("outfit", o, o.c1)
	_group("dye", tr("Hair dye"))
	_shop_row(tr("Natural"), tr("Wearing") if str(progress.hair) == "" else tr("Wear"), CHARS[my_char].hair_col, str(progress.hair) == "", _wear.bind("hair", ""), {"hair": "-"})
	for h in HAIR_DYES:
		_look_row("hair", h, h.col)
	_group("style", tr("Hair styles · 25 ⭐"))
	_shop_row(tr("Her own style"), tr("Wearing") if str(progress.style) == "" else tr("Wear"), hc, str(progress.style) == "", _wear.bind("style", ""), {"style": "-"})
	for h in HAIR_STYLES:
		_look_row("style", h, hc)
	_group("tattoo", tr("Tattoos · 15 ⭐"))
	_shop_row(tr("No tattoo"), tr("Wearing") if str(progress.tattoo) == "" else tr("Wear"), Color("3a3a44"), str(progress.tattoo) == "", _wear.bind("tattoo", ""), {"tattoo": "-"})
	for t in TATTOOS:
		_look_row("tattoo", t, Color("1a1a24"))
	_group("emote", tr("Emotes · 25 ⭐"))
	var ne := HomeKit.label(tr("Wear one, then tap 😀 during a fight."), 20, Color(1, 1, 1, 0.7))
	ne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_into.add_child(ne)
	_shop_row(tr("No emote"), tr("Wearing") if str(progress.emote) == "" else tr("Wear"), Color("3a3a44"), str(progress.emote) == "", _wear.bind("emote", ""), {"emote": "-"})
	for e in EMOTES:
		_look_row("emote", e, Color("ff9ac0"))
	_group("dance", tr("Victory dances · 25 ⭐"))
	_shop_row(tr("Classic dance"), tr("Wearing") if str(progress.dance) == "" else tr("Wear"), Color("7fe08a"), str(progress.dance) == "", _wear.bind("dance", ""), {"dance": "-"})
	for dn in DANCES:
		_look_row("dance", dn, Color("7fe08a"))
	shop_into = null

var end_see: Button
var end_home: Button
var shop_into: VBoxContainer          # where _shop_row adds rows: the open folder
var shop_open := {}                   # folder id -> open? (kept while the Shop is open)

## A folder: a header button that opens / closes the rows under it. Rows go into shop_into until the next folder.
func _group(id: String, title: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.visible = bool(shop_open.get(id, false))
	var head := HomeKit.neon_button(("▾  " if box.visible else "▸  ") + title, GOLD, 24, 60)
	_bare(head, GOLD)
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.pressed.connect(_toggle_group.bind(id, head, box, title))
	shop_body.add_child(head)
	shop_body.add_child(box)
	shop_into = box

func _toggle_group(id: String, head: Button, box: Control, title: String) -> void:
	box.visible = not box.visible
	shop_open[id] = box.visible
	head.text = ("▾  " if box.visible else "▸  ") + title

## One upgrade: rank n / 100, what it does now, and +1 / +10 buttons.
func _upgrade_row(u: Dictionary) -> void:
	var lv := _up(u.id)
	var now := ""
	match u.id:
		"edge":
			now = "+%d%%" % lv
		"hide":
			now = "−%d%%" % int(roundf(100.0 * (1.0 - pow(0.99, lv))))
		"dodge":
			now = "%s%%" % str(snappedf(0.5 * lv, 0.5))
	var left := tr(u.name) + "\n" + tr(u.desc) + "\n" + tr("Rank %d / %d") % [lv, MAX_RANK] + "  ·  " + now
	var maxed := lv >= MAX_RANK
	var n1 := 1
	var row := _shop_row(left, tr("Maxed") if maxed else "+1  %d ⭐" % _ranks_cost(lv, 1), Color.WHITE, maxed,
		_ask_buy.bind(tr(u.name) + " +1", _ranks_cost(lv, 1), _buy_upgrade.bind(u.id, n1)), {})
	if not maxed:
		var n := mini(10, MAX_RANK - lv)
		if n > 1:
			var b10 := HomeKit.neon_button("+%d  %d ⭐" % [n, _ranks_cost(lv, n)], HomeKit.BUTTON, 18, 54)
			_bare(b10, LEAF)
			b10.custom_minimum_size.x = 110
			b10.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b10.pressed.connect(_ask_buy.bind(tr(u.name) + " +%d" % n, _ranks_cost(lv, n), _buy_upgrade.bind(u.id, n)))
			row.add_child(b10)

func _look_row(slot: String, it: Dictionary, col: Color) -> void:
	var owned := _has(it.id)
	var on: bool = _worn(slot) == it.id
	if it.get("sub", false) and not owned:   # a subscriber look: ★ opens the offer
		if home.can_offer():
			_shop_row(tr(it.name), "★", col, false, home.open_offer.bind({}, _wear.bind(slot, it.id)), {slot: it.id})
		return
	var right: String = tr("Wearing") if on else (tr("Wear") if owned else "%d ⭐" % int(it.price))
	var act: Callable = _wear.bind(slot, it.id) if owned else _ask_buy.bind(tr(it.name), int(it.price), _buy_look.bind(slot, it.id))
	_shop_row(tr(it.name), right, col, on, act, {slot: it.id})

## One row: the left part (colour chip + name) tries the look on; the button on the right buys / wears.
func _shop_row(left: String, right: String, chip: Color, done: bool, action: Callable, look: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var pick := Button.new()
	pick.toggle_mode = true
	pick.button_group = shop_group
	pick.focus_mode = Control.FOCUS_NONE
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size = Vector2(0, 58)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		var on: bool = state in ["pressed", "hover_pressed"]
		# §19f: bare rows, a gold line under the one she is trying on (a framed plate each until 2026-12-24)
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = GOLD
		sb.border_width_bottom = 3 if on else 0
		pick.add_theme_stylebox_override(state, sb)
	if not look.is_empty():
		pick.pressed.connect(_try.bind(look, left))
		if look == shop_try:
			pick.set_pressed_no_signal(true)
	else:
		pick.mouse_filter = Control.MOUSE_FILTER_PASS
		pick.disabled = true
		pick.add_theme_stylebox_override("disabled", pick.get_theme_stylebox("normal"))
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick.add_child(inner)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 12
	inner.offset_right = -8
	var sw := ColorRect.new()
	sw.color = chip
	sw.custom_minimum_size = Vector2(28, 28)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sw)
	sw.visible = not look.is_empty()   # an upgrade has no colour to show
	var l := HomeKit.label(left, 22, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(l)
	# the row grows with a two-line name
	pick.custom_minimum_size.y = maxf(58.0, 22.0 * 1.5 * (left.count("\n") + 1) + 20.0)
	row.add_child(pick)
	var b := HomeKit.neon_button(right, HomeKit.BUTTON, 22, 54)
	_bare(b, LEAF)
	b.custom_minimum_size.x = 110
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = done
	b.add_theme_color_override("font_disabled_color", GOLD)
	b.pressed.connect(action)
	row.add_child(b)
	(shop_into if shop_into and is_instance_valid(shop_into) else shop_body).add_child(row)
	return row

## Try a look on in the preview (nothing is bought or worn).
func _try(look: Dictionary, name: String) -> void:
	var off := look == shop_try
	shop_try = {} if off else look
	_show_try(name if not off else "")

func _show_try(name: String = "") -> void:
	var look := {}
	for k in shop_try:
		look[k] = "" if str(shop_try[k]) == "-" else shop_try[k]
	_show_picker_char(look)
	if picker_char and is_instance_valid(picker_char):
		if shop_try.has("emote") and str(shop_try.emote) != "-":
			_loop_emote(str(shop_try.emote))
		elif shop_try.has("dance"):
			picker_char.start_dance("" if str(shop_try.dance) == "-" else str(shop_try.dance))
	if shop_try_label and is_instance_valid(shop_try_label):
		shop_try_label.text = (tr("Trying on: %s") % name.get_slice("\n", 0)) if name != "" else tr("Wearing now")
	if picker_char and is_instance_valid(picker_char):
		picker_char.scale = Vector3(0.92, 0.92, 0.92)
		var tw := picker_char.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(picker_char, "scale", Vector3.ONE, 0.3)

## The preview repeats an emote it is trying on, with a pause between.
func _loop_emote(id: String) -> void:
	if picker_char == null or not is_instance_valid(picker_char):
		return
	picker_char.play_emote(id)
	if not picker_char.emote_done.is_connected(_emote_again.bind(id)):
		picker_char.emote_done.connect(_emote_again.bind(id), CONNECT_ONE_SHOT)

func _emote_again(id: String) -> void:
	if picker_char and is_instance_valid(picker_char):
		var tw := picker_char.create_tween()
		tw.tween_interval(0.7)
		tw.tween_callback(_loop_emote.bind(id))

## Every purchase asks first: "Buy <name> for N ⭐?" Buy / Cancel.
func _ask_buy(name: String, price: int, buy: Callable) -> void:
	if int(progress.get("wallet", 0)) < price:
		_sound("ui/wrong", -6.0)
		if shop_wallet:
			shop_wallet.text = tr("Not enough stars: win more fights!")
		return
	_close_confirm()
	shop_confirm = ColorRect.new()
	(shop_confirm as ColorRect).color = Color(0, 0, 0, 0.6)
	shop_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_overlay.add_child(shop_confirm)
	shop_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	shop_confirm.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.07, 0.05, 0.04, 0.97)
	ps.border_color = Color(GOLD, 0.85)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(18)
	ps.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", ps)
	pc.custom_minimum_size.x = minf(560.0, size.x - 48.0)
	cc.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	pc.add_child(box)
	var q := HomeKit.label(tr("Buy %s for %d ⭐?") % [name.get_slice("\n", 0), price], 28, Color.WHITE, true, true)
	box.add_child(q)
	box.add_child(HomeKit.label(tr("You will have %d ⭐ left.") % (int(progress.wallet) - price), 22, GOLD, true, true))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	box.add_child(r)
	var no := HomeKit.neon_button(tr("Cancel"), HomeKit.BUTTON, 24, 60)
	_bare(no, Color.WHITE)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(_close_confirm)
	r.add_child(no)
	var yes := HomeKit.neon_button(tr("Buy"), HomeKit.GO, 24, 60)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(_confirm_buy.bind(buy))
	r.add_child(yes)
	# pop in
	pc.pivot_offset = pc.custom_minimum_size * 0.5
	pc.scale = Vector2(0.85, 0.85)
	shop_confirm.modulate.a = 0.0
	var tw := shop_confirm.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(shop_confirm, "modulate:a", 1.0, 0.15)
	tw.tween_property(pc, "scale", Vector2.ONE, 0.25)

func _confirm_buy(buy: Callable) -> void:
	_close_confirm()
	buy.call()

func _close_confirm() -> void:
	if shop_confirm and is_instance_valid(shop_confirm):
		shop_confirm.queue_free()
	shop_confirm = null

func _spend(price: int) -> bool:
	if int(progress.get("wallet", 0)) < price:
		_sound("ui/wrong", -6.0)
		if shop_wallet:
			shop_wallet.text = tr("Not enough stars: win more fights!")
		return false
	progress["wallet"] = int(progress.wallet) - price
	_sound("reward/coin_plingy", -4.0)
	return true

func _buy_upgrade(id: String, n: int) -> void:
	var lv := _up(id)
	n = mini(n, MAX_RANK - lv)
	if _find(UPGRADES, id).is_empty() or n <= 0 or not _spend(_ranks_cost(lv, n)):
		return
	progress.up[id] = lv + n
	_save_progress()
	_fill_shop()

func _buy_look(slot: String, id: String) -> void:
	var it := _find(_items(slot), id)
	if it.is_empty():
		return
	if not _has(id):
		if it.get("sub", false) or not _spend(int(it.price)):
			return
		progress.owned.append(id)
	_wear(slot, id)

func _items(slot: String) -> Array:
	match slot:
		"outfit":
			return OUTFITS
		"hair":
			return HAIR_DYES
		"style":
			return HAIR_STYLES
		"emote":
			return EMOTES
		"dance":
			return DANCES
		"tattoo":
			return TATTOOS
	return []

## Bought or picked: she wears it from now on (the preview drops the try-on).
func _wear(slot: String, id: String) -> void:
	progress[slot] = id
	_save_progress()
	shop_try = {}
	_fill_shop()
	_show_try()

# ---------- skins ----------

func _set_skin(name: String) -> void:
	skin = name
	if world:
		world.set_skull(name == "voodoo")
	_show_picker_char()

func _current_skin() -> String:
	return skin

# ---------- sound / music ----------

func _sound(id: String, db: float = 0.0) -> void:
	# Ids are full literals at every call site (hub.py sync packs exactly those).
	SoundLib.play(self, id, db)

func _music(what: String, style: String, index: int = 0, fade: float = 1.5) -> void:
	var m = get_node_or_null("/root/Music")
	if m == null:
		return
	if what == "play":
		m.play(style, self, index, fade)
	elif m.has_method("stop"):
		m.stop(fade)

# ---------- the HUD (drawn; Cinzel fonts, gold on dark glass) ----------

func _load_fonts() -> void:
	if ResourceLoader.exists(TITLE_FONT):
		title_font = load(TITLE_FONT)
	if ResourceLoader.exists(UI_FONT):
		var base: Font = load(UI_FONT)
		var reg := FontVariation.new()
		reg.base_font = base
		reg.variation_opentype = {"wght": 500}
		ui_font = reg
		var bold := FontVariation.new()
		bold.base_font = base
		bold.variation_opentype = {"wght": 800}
		ui_bold = bold
	var fb := ThemeDB.fallback_font
	# Cinzel has no emoji, arrows or ∞: fall back to the default font for those.
	for f in [ui_font, ui_bold]:
		if f:
			f.fallbacks = [fb]
	if ResourceLoader.exists(TITLE_FONT):
		var tf := FontVariation.new()
		tf.base_font = load(TITLE_FONT)
		tf.fallbacks = [fb]
		title_font = tf
	if ui_font == null:
		ui_font = fb
		ui_bold = fb
	if title_font == null:
		title_font = ui_bold

## Dark glass, round, gold edge when picked; pressed sinks a little.
func _style_button(b: Button, picked: bool, fs: int, _radius: int) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		# §19f: no chip behind it (a framed one until 2026-12-24); the weapon in hand has a gold line under it
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = GOLD
		sb.border_width_bottom = 4 if picked else 0
		sb.set_content_margin_all(6)
		if st == "pressed":
			sb.content_margin_top = 9
		if st == "focus":
			sb.draw_center = false
			sb.set_border_width_all(0)
		b.add_theme_stylebox_override(st, sb)
	if ui_bold:
		b.add_theme_font_override("font", ui_bold)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 7)
	b.add_theme_color_override("font_color", GOLD if picked else Color("f3e6c8"))
	b.add_theme_color_override("font_hover_color", GOLD if picked else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.focus_mode = Control.FOCUS_NONE

## A menu button as bare text (§19f), readable over the picture.
func _bare(b: Button, col: Color) -> void:
	HomeKit.bare_button(b, col)
	for key in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(key, col)

## The weapon chips: icon + ammo, the one in hand gold and a touch bigger.
func _style_weapons() -> void:
	if engine.fighters.is_empty():
		return
	var f: Dictionary = engine.fighters[engine.turn]
	for w in weapon_btns.size():
		var b: Button = weapon_btns[w]
		var picked: bool = w == int(f.weapon)
		_style_button(b, picked, 22, 32)
		var target := Vector2.ONE * (1.08 if picked else 1.0)
		if b.scale != target:
			var tw := b.create_tween()
			tw.tween_property(b, "scale", target, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Result stars (Contracts): they pop in one after another.
func _draw_end_stars(c: Control) -> void:
	if end_stars <= 0 or stars_t < 0.0:
		c.custom_minimum_size.y = 0
		return
	c.custom_minimum_size.y = 64
	var mid := c.size.x / 2.0
	for k in 3:
		var t := clampf((stars_t - 0.25 - k * 0.22) / 0.3, 0.0, 1.0)
		var pop := 1.0 + sin(t * PI) * 0.35
		var centre := Vector2(mid + (k - 1) * 64.0, 32)
		var lit := k < end_stars and t > 0.0
		_star(c, centre, 24.0 * (pop if lit else 1.0), GOLD if lit else Color(1, 1, 1, 0.18), lit)

func _star(c: CanvasItem, centre: Vector2, r: float, col: Color, glow: bool) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(centre + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	if glow:
		c.draw_circle(centre, r * 1.25, Color(col, 0.18))
	c.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, Color(0, 0, 0, 0.5), 1.5, true)

## The largest size up to fs at which `text` fits in w (text size Large / Extra large makes the
## screen narrower in units, and Spanish runs longer): names, labels and banners never clip.
func _fit(font: Font, text: String, fs: int, w: float) -> int:
	while fs > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

func _text(c: CanvasItem, font: Font, pos: Vector2, text: String, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, w: float = 640.0, outline: int = 6) -> void:
	var p := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	if outline > 0:
		c.draw_string_outline(font, p, text, align, w, fs, outline, Color(0, 0, 0, col.a * 0.72))
	c.draw_string(font, p, text, align, w, fs, col)

## Kept for older call sites: centred, outlined text in the UI font.
func _outlined(c: CanvasItem, center: Vector2, text: String, fs: int, col: Color, w: float = 640.0) -> void:
	_text(c, ui_bold, center + Vector2(0, fs / 3.0), text, fs, col, HORIZONTAL_ALIGNMENT_CENTER, w)

func _glass(c: CanvasItem, r: Rect2, radius: int = 14, alpha: float = 0.5, border: Color = Color(1, 1, 1, 0.16)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.035, 0.03, alpha)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	c.draw_style_box(sb, r)

func _draw_hud() -> void:
	var c := hud
	var sz := hud.size
	var skull := skin == "voodoo"
	if red_flash > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.8, 0, 0, red_flash * 0.22))
	# Kill cam letterbox.
	if kill_zoom > 0.01:
		var lb := sz.y * 0.085 * kill_zoom
		c.draw_rect(Rect2(0, 0, sz.x, lb), Color.BLACK)
		c.draw_rect(Rect2(0, sz.y - lb, sz.x, lb), Color.BLACK)
	if not started or engine.fighters.is_empty():
		return
	var in_intro: bool = world.intro_t >= 0.0
	var mid := sz.x / 2.0
	if in_intro:
		_draw_vs(c, sz)
		return
	if kill_zoom > 0.3:
		_draw_floats(c)
		_draw_banner(c, sz)
		return
	_draw_bars(c, sz, skull)
	# _draw_wind(c, Vector2(mid, 128), skull)   # wind removed (owner 2026-12-09)
	var show_ruler: bool = phase in ["aim", "cpu", "fly"] and not engine.is_over()
	if show_ruler:
		_draw_ruler(c, sz, skull)
	if phase == "aim" and _my_turn():
		var f: Dictionary = engine.fighters[engine.turn]
		# The weapon in hand and what a body hit with it takes off (2026-12-13 audit: the chips showed ammo only).
		var wpn: Dictionary = AaEngine.WEAPONS[int(f.weapon)]
		var body_dmg: int = engine.damage(engine.turn, 1 - engine.turn, wpn, "body")
		_text(c, ui_bold, Vector2(mid, sz.y - 104), tr(str(wpn.name)).to_upper() + "  ·  −%d" % body_dmg, 22, GOLD.lightened(0.45), HORIZONTAL_ALIGNMENT_CENTER, 400, 9)
		if not holding and held.is_empty():
			var pulse := 0.86 + 0.14 * sin(Time.get_ticks_msec() / 320.0)   # was down to 0.4: lost on bright grass
			var hint := tr("Hold, drag up or down, let go to throw")
			var hfs := _fit(ui_bold, hint, 20, sz.x - 60.0)
			_text(c, ui_bold, Vector2(mid, minf(sz.y * 0.78 + 5, sz.y - 142.0)), hint, hfs, Color(1, 0.97, 0.9, pulse), HORIZONTAL_ALIGNMENT_CENTER, 600, 9)
	if _is_online() and not engine.is_over():
		_text(c, ui_font, Vector2(mid, sz.y - 136), online.status_text(engine.turn == my_seat, _name(engine.turn)), 18, Color.WHITE)
	_draw_floats(c)
	_draw_banner(c, sz)

## Two framed health bars with medallions; the one taking a hit shakes and a
## white "ghost" chunk drains after the bar.
func _draw_bars(c: CanvasItem, sz: Vector2, skull: bool) -> void:
	var left := _view_seat() if mode != "2p" else 0
	var top := 32.0
	var x0 := 74.0
	var gap := 10.0
	var bw := (sz.x - x0 - 12.0 - gap) / 2.0
	for k in 2:
		var i := left if k == 0 else 1 - left
		var f: Dictionary = engine.fighters[i]
		var ch: Dictionary = CHARS[int(f.char)]
		var jolt := Vector2(sin(Time.get_ticks_msec() * 0.09) * 5.0 * bar_shake[i], 0)
		var x := (x0 if k == 0 else x0 + bw + gap) + jolt.x
		var plate := Rect2(x, top, bw, 54)
		var turn_glow: bool = engine.turn == i and not engine.is_over()
		_glass(c, plate, 14, 0.55, Color(GOLD, 0.75) if turn_glow else Color(1, 1, 1, 0.14))
		# Medallion: her colour, her initial.
		var med := Vector2(plate.position.x + 27 if k == 0 else plate.end.x - 27, plate.position.y + 27)
		var col: Color = ch.c1
		if skull:
			col = HomeKit.CYAN if k == 0 else HomeKit.MAGENTA
		c.draw_circle(med, 21, Color(0, 0, 0, 0.5))
		c.draw_circle(med, 19, col.darkened(0.35))
		c.draw_circle(med + Vector2(-4, -5), 11, Color(col.lightened(0.2), 0.55))
		c.draw_arc(med, 20, 0, TAU, 32, GOLD if turn_glow else Color(1, 1, 1, 0.6), 2.0, true)
		_text(c, title_font, med + Vector2(0, 9), str(ch.name).substr(0, 1), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 40, 4)
		# Name above the bar.
		var who := _who(i) if mode != "2p" else tr("Player %d") % (i + 1)
		var name_x := plate.position.x + 54 if k == 0 else plate.end.x - 54
		var plate_name := str(ch.name).to_upper() + "  ·  " + who
		_text(c, ui_bold, Vector2(name_x, top + 19), plate_name, _fit(ui_bold, plate_name, 17, bw - 66), Color("f3e6c8"),   # was 15: too small on a phone
			HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT, bw - 64, 3)
		# The bar.
		var br := Rect2(plate.position.x + 52 if k == 0 else plate.position.x + 8, top + 26, bw - 60, 18)
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0, 0, 0, 0.6)
		rs.set_corner_radius_all(9)
		c.draw_style_box(rs, br)
		var bar_col: Color = (P_BLUE if k == 0 else P_RED) if not skull else (HomeKit.CYAN if k == 0 else HomeKit.MAGENTA)
		if f.hp <= 30:
			bar_col = bar_col.lerp(Color("ff3b3b"), 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0))
		var g := clampf(hp_ghost[i] / AaEngine.MAX_HP, 0.0, 1.0)
		var d := clampf(hp_disp[i] / AaEngine.MAX_HP, 0.0, 1.0)
		var inner := br.grow(-2)
		var ghost := Rect2(inner.position, Vector2(inner.size.x * g, inner.size.y)) if k == 0 else Rect2(Vector2(inner.end.x - inner.size.x * g, inner.position.y), Vector2(inner.size.x * g, inner.size.y))
		var fill := Rect2(inner.position, Vector2(inner.size.x * d, inner.size.y)) if k == 0 else Rect2(Vector2(inner.end.x - inner.size.x * d, inner.position.y), Vector2(inner.size.x * d, inner.size.y))
		if g > d:
			var gs := StyleBoxFlat.new()
			gs.bg_color = Color(1, 0.95, 0.85, 0.85)
			gs.set_corner_radius_all(7)
			c.draw_style_box(gs, ghost)
		if d > 0.0:
			var fs := StyleBoxFlat.new()
			fs.bg_color = bar_col
			fs.set_corner_radius_all(7)
			c.draw_style_box(fs, fill)
			c.draw_rect(Rect2(fill.position + Vector2(3, 2), Vector2(maxf(0.0, fill.size.x - 6), fill.size.y * 0.3)), Color(1, 1, 1, 0.28))
		for q in [0.25, 0.5, 0.75]:
			var tx: float = inner.position.x + inner.size.x * q
			c.draw_line(Vector2(tx, inner.position.y + 3), Vector2(tx, inner.end.y - 3), Color(0, 0, 0, 0.35), 1.0)
		_text(c, ui_bold, Vector2(br.get_center().x, br.position.y + 15), str(int(ceilf(hp_disp[i]))), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, 4)

## Wind: a glass pill, chevrons flowing the way it blows (faster when stronger).
## It blows along the line now: chevrons up = tailwind (the throw goes further),
## down = headwind (shorter), for whoever is throwing.
func _draw_wind(c: CanvasItem, centre: Vector2, skull: bool) -> void:
	var wv: float = engine.wind / AaEngine.WIND_MAX
	var strength := int(roundf(absf(engine.wind) * 10.0))
	var r := Rect2(centre.x - 92, centre.y - 22, 184, 50)
	_glass(c, r, 25, 0.5)
	var col := Color("f3e6c8") if not skull else HomeKit.LIME
	_text(c, ui_bold, Vector2(centre.x, r.position.y + 15), tr("Wind").to_upper(), 11, Color(col, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 200, 0)
	if strength == 0:
		_text(c, ui_bold, Vector2(centre.x, r.position.y + 40), tr("calm"), 18, col, HORIZONTAL_ALIGNMENT_CENTER, 200, 3)
		return
	# Up the screen = away from the camera's assassin (the thrower's tailwind on her own turn).
	var d := signf(wv) * (1.0 if engine.turn == _view_seat() else -1.0)
	var y := r.position.y + 33
	var t := fposmod(Time.get_ticks_msec() / 1000.0 * (0.6 + absf(wv) * 1.6), 1.0)
	for k in 3:
		var u := fposmod(t + k / 3.0, 1.0)
		var cy := y + 9.0 - u * 18.0 if d > 0 else y - 9.0 + u * 18.0
		var a := sin(u * PI) * (0.4 + 0.6 * absf(wv))
		var tip := Vector2(centre.x - 34, cy - d * 4)
		c.draw_polyline(PackedVector2Array([tip + Vector2(-8, d * 7), tip, tip + Vector2(8, d * 7)]), Color(col, a), 3.0, true)
	_text(c, title_font, Vector2(centre.x + 30, y + 9), str(strength), 24, GOLD if not skull else HomeKit.LIME, HORIZONTAL_ALIGNMENT_CENTER, 80, 4)

## The elevation ruler: a glass strip with ticks, a gold tag that slides.
func _draw_ruler(c: CanvasItem, sz: Vector2, skull: bool) -> void:
	var ry0 := sz.y * 0.27
	var ry1 := sz.y * 0.69
	var rx := 12.0
	_glass(c, Rect2(rx, ry0 - 10, 40, ry1 - ry0 + 20), 12, 0.38)
	var lo := -10.0
	var hi := 80.0   # was 70: the aim goes to 80° (engine PITCH_RANGE), the tag stuck at the top
	var deg := lo
	while deg <= hi:
		var y := lerpf(ry1, ry0, (deg - lo) / (hi - lo))
		var big := int(deg) % 10 == 0
		c.draw_line(Vector2(rx + 4, y), Vector2(rx + (24 if big else 13), y), Color(1, 0.96, 0.88, 0.85 if big else 0.45), 2.0 if big else 1.0)
		if big and int(deg) % 20 == 0:
			_text(c, ui_font, Vector2(rx + 27, y + 4), str(int(deg)), 13, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, 30, 0)
		deg += 5.0
	# The previous throw's angle: a see-through tag to correct from.
	var lt: Dictionary = engine.last[engine.turn]
	if not lt.is_empty():
		var la: float = float(lt.pitch) / 10.0
		var ly := lerpf(ry1, ry0, (clampf(la, lo, hi) - lo) / (hi - lo))
		var gc := Color(1, 1, 1, 0.42)
		var gtag := Rect2(rx + 30, ly - 13, 62, 26)
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(0, 0, 0, 0.35)
		gs.border_color = gc
		gs.set_border_width_all(2)
		gs.set_corner_radius_all(8)
		c.draw_style_box(gs, gtag)
		c.draw_line(Vector2(rx + 4, ly), Vector2(rx + 30, ly), gc, 2.0)
		_text(c, ui_bold, Vector2(gtag.get_center().x, ly + 6), "%d°" % int(roundf(la)), 16, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 62, 0)
	var my := lerpf(ry1, ry0, (clampf(aim_disp, lo, hi) - lo) / (hi - lo))
	var tagc := GOLD if not skull else HomeKit.CYAN
	var tag := Rect2(rx + 30, my - 15, 62, 30)
	var ts := StyleBoxFlat.new()
	ts.bg_color = tagc
	ts.set_corner_radius_all(8)
	ts.shadow_color = Color(tagc, 0.5)
	ts.shadow_size = 8
	c.draw_style_box(ts, tag)
	c.draw_colored_polygon(PackedVector2Array([Vector2(rx + 22, my), Vector2(rx + 31, my - 8), Vector2(rx + 31, my + 8)]), tagc)
	_text(c, ui_bold, Vector2(tag.get_center().x, my + 7), "%d°" % int(roundf(aim_disp)), 19, Color(0.12, 0.07, 0.02), HORIZONTAL_ALIGNMENT_CENTER, 62, 0)
	# (The ◀ / ▶ yaw readout is gone: the aim is locked on the rival.)

## Hit numbers: pop in with an overshoot, rise and fade.
func _draw_floats(c: CanvasItem) -> void:
	for fl in floats:
		var sp = world.screen_of(fl[1])
		if sp == null:
			continue
		var t: float = fl[2] / 1.4
		var pop := 1.0 + 0.6 * exp(-t * 18.0)
		var fs := int(30.0 * pop)
		var pos: Vector2 = (sp as Vector2) + Vector2(0, -60.0 * ease(t, 0.5))
		var a := 1.0 - clampf((t - 0.6) / 0.4, 0.0, 1.0)
		_text(c, title_font, pos, fl[0], fs, Color(fl[3], a), HORIZONTAL_ALIGNMENT_CENTER, 640, 7)

## Banners ("Your turn", contract names, "Finishing blow!"): pop in with an
## overshoot, gold rules grow out to the sides, fade out.
func _draw_banner(c: CanvasItem, sz: Vector2) -> void:
	if banner_t <= 0.0 or banner == "":
		return
	var age := banner_age
	var a := clampf(banner_t * 2.5, 0.0, 1.0) * clampf(age * 6.0, 0.0, 1.0)
	var s := 1.0 + 0.35 * exp(-age * 9.0) * cos(age * 20.0)
	var y := sz.y * 0.33
	var lines := banner.split("\n")
	for j in lines.size():
		var font := title_font if j == 0 else ui_bold
		var line: String = lines[j].to_upper() if j == 0 else lines[j]
		var fs := int(_fit(font, line, 38 if j == 0 else 22, sz.x - 28.0) * s)   # was a fixed 38 / 22
		_text(c, font, Vector2(sz.x / 2.0, y + j * 44), line, fs, Color(GOLD if j == 0 else Color("f3e6c8"), a), HORIZONTAL_ALIGNMENT_CENTER, sz.x, 8)
	var grow := clampf(age * 3.0, 0.0, 1.0)
	var half := sz.x * 0.36 * grow
	var ly := y + 16
	c.draw_line(Vector2(sz.x / 2.0 - half, ly), Vector2(sz.x / 2.0 - 24, ly), Color(GOLD, a * 0.8), 2.0, true)
	c.draw_line(Vector2(sz.x / 2.0 + 24, ly), Vector2(sz.x / 2.0 + half, ly), Color(GOLD, a * 0.8), 2.0, true)
	c.draw_circle(Vector2(sz.x / 2.0, ly), 4, Color(GOLD, a))

## The VS card for the intro flyover: names sweep in from the sides.
func _draw_vs(c: CanvasItem, sz: Vector2) -> void:
	var t: float = world.intro_t
	var end: float = world.INTRO_LEN
	var a := clampf(t * 3.0, 0.0, 1.0) * clampf((end - t) * 2.5, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - clampf(t / 0.6, 0.0, 1.0), 3.0)
	var y := sz.y * 0.42
	c.draw_rect(Rect2(0, y - 70, sz.x, 140), Color(0, 0, 0, 0.45 * a))
	c.draw_line(Vector2(0, y - 70), Vector2(sz.x, y - 70), Color(GOLD, 0.7 * a), 2.0)
	c.draw_line(Vector2(0, y + 70), Vector2(sz.x, y + 70), Color(GOLD, 0.7 * a), 2.0)
	var left := _view_seat() if mode != "2p" else 0
	var n0 := _name(left).to_upper()
	var n1 := _name(1 - left).to_upper()
	_text(c, title_font, Vector2(lerpf(-sz.x * 0.5, sz.x * 0.27, e), y - 14), n0, 30, Color(Color("8fc4ff"), a), HORIZONTAL_ALIGNMENT_CENTER, sz.x * 0.6, 6)
	_text(c, title_font, Vector2(lerpf(sz.x * 1.5, sz.x * 0.73, e), y + 44), n1, 30, Color(Color("ff9a8a"), a), HORIZONTAL_ALIGNMENT_CENTER, sz.x * 0.6, 6)
	var vs_s := 1.0 + 0.8 * exp(-t * 6.0)
	_text(c, title_font, Vector2(sz.x / 2.0, y + 18), "VS", int(46 * vs_s), Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, 200, 8)
	if mode == "contract":
		_text(c, ui_bold, Vector2(sz.x / 2.0, y - 90), tr("Contract %d of 8") % (contract + 1) + " · " + tr(CONTRACTS[contract].place), 18, Color(Color("f3e6c8"), a), HORIZONTAL_ALIGNMENT_CENTER, sz.x, 5)
	_text(c, ui_font, Vector2(sz.x / 2.0, sz.y * 0.8), tr("Tap to skip"), 15, Color(1, 1, 1, 0.55 * a), HORIZONTAL_ALIGNMENT_CENTER, 300, 3)

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_shop() -> void:
	for id in ["up", "colours", "emote"]:
		shop_open[id] = true
	_fill_shop()

func review_ask() -> void:
	progress.wallet = 500
	_ask_buy("Ember", 50, _close_confirm)

func review_play() -> void:
	contract_pick = 0
	home.play_now(_start_contract)
	while not started:   # the arena may still be loading
		await get_tree().process_frame
	world.intro_t = -1.0

func review_result() -> void:
	engine.fighters[1].hp = 0
	engine.settle()
	_game_over()
