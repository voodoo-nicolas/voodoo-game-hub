extends RefCounted

## How to Play text, stats and achievements for GameInfo (scripts/common/game_info.gd).
## Rebuilt 2026-11-30 with the 3D game (tank_clash_engine.gd / _game.gd).

const ID := "tank_clash"
const TITLE := "Tank Clash"
const GOAL := "Take turns firing across the valley and bring the enemy tank's armour to zero before it does the same to you."
const HOW := [
	"You see the valley from behind your tank; the enemy waits on the hill across it. Tanks take turns.",
	"On your turn, hold anywhere and drag: left and right turn the turret (the ruler at the top), up and down raise the barrel (the ruler on the left). ◀ ▲ ▼ ▶ fine-tune by a fifth of a degree. Press 🔥 FIRE when you are ready.",
	"The striped line shows the whole flight of the shot down to a ring on the ground. It does not show the wind: that part is up to you.",
	"The wind (top middle) can blow any way: towards the enemy, back at you or from the side. Aim to the side to beat a crosswind. It changes every turn.",
	"After your first shot, its flight stays on screen as a see-through arc and its angles are marked on both rulers: correct from there.",
	"Where it hits matters: turret ×1.5 damage, hull ×1, tracks ×0.6. A shell that bursts close by still does some damage. Both tanks start with 120 armour.",
	"Shells, at the bottom: 💣 Shell (30, unlimited), 🧨 Heavy Shell (44, 2 per fight; slow, the wind barely moves it, big blast) and ➹ Dart (24, 3 per fight; fast and flat, but the wind throws it around).",
	"Rocks, walls and ridges block shots: fire over them.",
	"📜 Contracts: 8 rivals in a row, each tougher than the last, with stars for the armour you keep. Vs CPU: Easy, Normal, Hard or Expert. 2 Players: pass the phone each turn.",
	"🌐 Online: fight a friend on another phone. Host a game and share the code, or join with theirs. Your Shop upgrades and paint come with you.",
	"🛒 Shop: every fight pays coins (a win more than a loss). Spend them on paints, graffiti and flags for your tank, Armour Plating, Gun Power, a Reinforced Hull, more Heavy Shells and Darts, Flares, the Cluster Bomb and the UAV Drone. Upgrades count against the computer and online, not with 2 players on one phone.",
	"🎆 Flares (from the Shop): tick the flare button before you fire. The flare goes up with your shot and decoys the enemy's next direct hit; a near miss still splashes. The computer uses them too from Hard up.",
	"✳ Cluster Bomb (from the Shop): one per fight. Where it lands it scatters bomblets in a ring all around; more ranks, more bomblets.",
	"🛸 UAV Drone (from the Shop): two per fight. Tick the drone button before you fire: after your shot lands, the drone flies over and strikes the enemy. Armour and flares don't stop it.",
	"PC: arrow keys or WASD aim, Space fires, 1 2 3 4 pick the shell.",
	"🎯 Spotter shows the whole path of your next shot, wind included; 🔧 Repair gives back 40 armour (3 helps; one comes back 24 hours after the last use).",
	"⏸ pauses; Resume on the Landing carries on the same fight.",
]
const TIPS := [
	"Fire once, then correct from the see-through arc: short, go higher; long, lower; wide, turn the turret.",
	"Into a strong wind, take the heavy shell: it hardly drifts.",
	"The turret is small but worth half again: aim for it once your shots land close.",
	"A near miss still splashes: when in doubt, aim a little short rather than long.",
]
const STATS := ["Wins", "Losses", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Wins (Expert)", "Turret hits",
	"Flawless wins", "Contracts completed", "Contract stars", "2-player games", "Online wins", "Online losses", "Flares fired", "Cluster bombs dropped", "Drone strikes", "Games played"]
const NO_TIER_BADGES := ["Losses", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Wins (Expert)", "Contract stars",
	"2-player games", "Contracts completed", "Flawless wins", "Flares fired", "Cluster bombs dropped", "Drone strikes"]

const ACHIEVEMENTS := [
	{"id": "first_victory", "icon": "🛡", "title": "First Victory", "key": "Wins", "at": 1, "xp": 15},
	{"id": "all_contracts", "icon": "📜", "title": "Campaign Won", "key": "Contracts completed", "at": 8, "xp": 80},
	{"id": "all_stars", "icon": "⭐", "title": "Perfect Record", "key": "Contract stars", "at": 24, "xp": 45},
	{"id": "turret_ace", "icon": "🎯", "title": "Turret Ace", "key": "Turret hits", "at": 25, "xp": 40},
	{"id": "untouched", "icon": "✨", "title": "Untouched", "key": "Flawless wins", "at": 1, "xp": 30},
	{"id": "tank_ace", "icon": "🎖", "title": "Beat the Expert", "key": "Wins (Expert)", "at": 1, "xp": 50},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"With no air resistance, a shell flies furthest when fired at 45 degrees.",
	"A crosswind pushes a slow shell further sideways than a fast one, because it spends longer in the air.",
]
