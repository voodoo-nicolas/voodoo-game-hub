extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "star_runner"
const TITLE := "Star Runner Reloaded"
const GOAL := "Fly as far as you can through the stages and score as much as you can on the way."
const HOW := [
	"Put a thumb down low on the screen: a stick appears and steers the ship (arrow keys on a PC). It flies forward and fires on its own, straight ahead at the green sight.",
	"Fighters come in squadrons and shoot back: 100 each. Aces chase you and take 4 hits: 250. Rocks take 3 hits: 60.",
	"Drones weave in snakes: 50. Divers hang back, then dive straight at you: 150. Mines blow up when you fly close: shoot them first. Gunships hover and pound away, but always drop a power-up: 400.",
	"Glowing towers and sky bridges can't be shot: fly through the gap, over or under them. Green rings give 15 shield and more points for every ring in a row; every 3rd ring in a row gives a power-up.",
	"Power-ups (glowing gems) drift towards you: fly into them. Blue = a weapon: twin lasers, spread shot, pulse cannon, rail gun (goes through everything) or homing missiles; the same one again levels it up to 3. Yellow = rapid fire or wingmen for a while. Green = shield or an extra ship. Orange = a special for the Bomb button.",
	"Getting hit drains your shield. When it's empty you lose a ship — you have 3.",
	"The Bomb button fires your special: 💥 Nova clears everything ahead, ⚡ EMP freezes enemies and stuns the boss, 🚀 Swarm launches homing missiles, 🛡 Barrier makes you untouchable and lets you ram. You get 3 charges, one more after every stage (up to 5).",
	"Losing a ship costs one weapon level and the timed powers.",
	"After about 50 seconds the stage's boss arrives: the Core, the Carrier (launches drones and mines) or the Hydra (three heads, dives at you). Each gets angrier as its armour drops. Empty its armour bar to clear the stage: a big bonus, more for shield left.",
	"Each stage is faster and busier, and on another world: red dunes, an ice moon, a lava world, a jungle moon, a crystal world. You fly a canyon between rock spires, then through the mesas under stone arches, then a rock belt high above the land, then in orbit, and round again.",
	# "🕹 Retro look (under More on the Landing) switches to the Classic flat look and back; the game itself is the same.",   (until 2026-12-22: the switch moved to Options on 2026-12-13)
	"\"3D worlds\" in ⚙ Options switches to the Classic flat look and back; the game itself is the same.",
	"Skull Mode (Options) turns the glow green and violet and sends bats across the sky.",
	"⏸ pauses; Resume on the Home screen keeps your score, ships and bombs and restarts that stage.",
]
const TIPS := [
	"Keep moving: shots are aimed where you are, not where you'll be.",
	"Fly through rings when your shield is low — they're the only way to heal it.",
	"Save a bomb for the boss's fan of fire.",
	"Shoot gunships first: their power-up is guaranteed.",
]
const STATS := ["Best score", "Highest stage", "Enemies shot down", "Bosses beaten", "Rings flown through", "Power-ups collected", "Bombs used", "Games played"]
## Owner 2026-11-08 (STANDARDS §3b, 1000 points per game): these counters get no tier
## badges (app v0.40+; badges already earned keep their XP).
const NO_TIER_BADGES := ["Bombs used", "Power-ups collected"]
