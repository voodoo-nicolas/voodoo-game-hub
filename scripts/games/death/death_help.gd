extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from death_engine.gd / death_game.gd; run `hub.py i18n` after edits.

const ID := "death"
const TITLE := "DEATH"
const GOAL := "Wipe out the other skeleton crew: knock their health to zero or blast them into the sea."
const HOW := [
	"Crews take turns. On your turn one skeleton (the arrow over its head) has 45 seconds to move, aim and fire. The other crew then gets a turn, and so on.",
	"◀ ▶ walk (a skeleton turns round before walking the other way), ⤴ jumps. Long falls hurt, and getting hurt on your own turn ends it.",
	"▲ ▼ aim, or drag from your skeleton. Hold 🔥 to charge the power and let go to fire. The weapon button opens the weapon grid; ×2 means your crew has 2 left this match.",
	"🦴 Bone Launcher: a rocket that bursts on contact. The wind (top of the screen, new every turn) pushes it. The top of the power bar is much stronger: at full power it flies off the map.",
	"💀 Skull Grenade: bounces and goes off when its fuse runs out (⏱ 1-5 seconds). Wind does not move it.",
	"🛢 Powder Keg: put it at your feet, then run. Big blast after 4 seconds. 👊 Shove: knock a skeleton next to you away. ⏭ Skip turn.",
	"Bone Scatter: a grenade that breaks into 5 bone shards when its fuse runs out. Rib Rifle: two straight shots in one turn, no wind, no charging.",
	"Soul Seeker: tap a target first, then aim and fire; after a moment it turns toward the target.",
	"Raven Swarm (3 bombs) and Tombstone Drop (one heavy stone that stays as a headstone): tap where they fall from the sky, then press 🔥.",
	"Bone Trap: tossed a short way ahead. It arms after 3 seconds and goes off when any skeleton comes near. Shovel: digs a tunnel the way you aim.",
	"Chain Hook and Bat Wings do not end your turn. Hook: fire it at the ground above, then ◀ ▶ swing, ▲ ▼ climb, 🔥 let go. Wings: ▲ flap, ◀ ▶ steer, 4 seconds of flight.",
	"Soul Swap: tap a spot and press 🔥 to appear there. Coffin Plank: ⟳ turns it; tap where the wooden beam goes (near you), then press 🔥.",
	"Blasts dig craters, throw skeletons and hurt the closer they are. Stone resists blasts. The sea at the bottom finishes any skeleton at once. Each battle has its sky: night (bats under the moon), dusk or gloom, often with fog drifting on the wind.",
	"From turn 31 the sea rises a little between turns, so the match always ends (Create Game: your choice of turn, or never).",
	"Campaign: 23 missions across the maps, each with the weapons it hands out (new ones are shown before the fight); some have a goal of their own, shown at the top. Win to open the next one. Stars: 3 if no skeleton of yours fell, 2 if at least half came home, 1 for any win.",
	"Quick Game: pick how hard (Easy to Insane) and a random battle starts: up to 8 computer crews, each for itself, all against you or in two packs, sometimes with a computer ally. Create Game: your own crews (players taking turns on this phone, or computers), their teams and sizes, the map and the RULES (turn time, crates, health, wind, when the sea rises, fossil skulls, weapons, ammo, the sky and the fog). Drag the world to look around, pinch to zoom.",
	"Crates: now and then a crate drifts down between turns. Walk a skeleton into it: a green cross heals 25, a gold skull gives your crew one more of a limited weapon. A blast breaks crates, and a weapon crate goes off.",
	"Fossil skulls: every map hides two fossils in the ground, each skull glowing faintly purple. Break a skull with a blast, a Rib Rifle shot or the Shovel and the crew whose turn it is gets 2 more of a limited weapon.",
	"Online (CREATE GAME ▸ ONLINE), each friend on their own phone. HOST GAME puts your Create Game setup at a table: friends take its Player crews in order, the computer crews stay. Free for all: a crew each. Team up: you all fight the host's computer crews together. The host's map and rules go to everyone; share the 5-letter code, the others tap JOIN. 💬 sends a quick message (Nice shot!, Oops!...) over your skeleton.",
	"Online, every phone shows the whole battle; you only move on your own crew's turn. If someone drops out, their turn runs out on its own and they can rejoin. Online battles are not saved and leave your saved battle alone.",
	"PC: A D walk, W or Space jumps. Tab switches to aiming: W S aim, A D turn round, Q E (or the slider over 🔥) set the power, Space fires. Tab again to move. C picks the next weapon, 1-5 the fuse, R tilts the plank.",
	"⏸ pauses; Resume on the game's start screen carries on from the start of the turn.",
]
const TIPS := [
	"A shot that falls short? Change only the power, a little at a time.",
	"Rockets into the wind need more power; with the wind behind, less.",
	"Skeletons near the water's edge are one good blast from the sea.",
	"Dig into a hill to hide from rockets.",
	"The sea is rising and you are low? Soul Swap or the Chain Hook gets you to high ground.",
	"A Coffin Plank laid across a gap is a bridge; stood on its end, a wall.",
	"Weapons with a number run out: keep the Raven Swarm for a crew bunched together.",
]
const STATS := ["Wins", "Losses", "Draws", "Best streak", "Missions won", "Mission stars", "Flawless missions",
		"Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Skeletons buried", "2-player games", "Wins (Insane)"]   # (Insane: quick games, 2026-12-15)
const NO_TIER_BADGES := ["Wins (Easy)", "Wins (Normal)", "2-player games", "Missions won", "Mission stars", "Flawless missions",
		"Losses", "Wins (Insane)"]   # (Insane: no tier badges either, the 1000-point cap)   # M4: no "10 losses" badge either, to stay under the 1000-point cap with missions 13-15
const ACHIEVEMENTS := [
	{"id": "m1", "icon": "💀", "title": "First Night", "desc": "Win your first mission", "key": "Missions won", "at": 1},
	{"id": "m6", "icon": "🕯", "title": "Halfway to Dawn", "desc": "Win 6 missions", "key": "Missions won", "at": 6},
	{"id": "m12", "icon": "🔔", "title": "The Last Bell", "desc": "Win 12 missions", "key": "Missions won", "at": 12},
	{"id": "flawless5", "icon": "🦴", "title": "Not a Bone Lost", "desc": "Win 5 missions without losing a skeleton", "key": "Flawless missions", "at": 5},
	{"id": "stars36", "icon": "⭐", "title": "Night Watch", "desc": "Earn 36 campaign stars", "key": "Mission stars", "at": 36},
	# M4 (2026-12-15): missions 13-15 (ids above kept: they are save keys; texts changed from "all 12" / "all 36")
	# after pack v6: 17 missions / 51 stars; texts changed from "all 15" / "all 45" (no new badge: 975 of the 1000-point cap)
	{"id": "m15", "icon": "🌅", "title": "Dawn", "desc": "Win 15 missions", "key": "Missions won", "at": 15},
	{"id": "stars45", "icon": "🌟", "title": "Bone Perfect", "desc": "Earn 45 campaign stars", "key": "Mission stars", "at": 45},
]
