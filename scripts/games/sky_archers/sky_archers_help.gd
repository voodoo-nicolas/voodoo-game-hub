extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "sky_archers"
const TITLE := "Archery Clash 2D"
# const GOAL := "Survive as long as you can: shoot the archers on the floating islands before they shoot you."
# (2026-12-13) "Clear 10 waves: shoot the archers on the floating islands before they shoot you. Defeat 5 archers to clear a wave."
const GOAL := "Shoot the archers off the floating islands before they shoot you, level after level, and gear up between fights."
const HOW := [
	"This is real time, not turns: the enemy archers keep reloading and firing while you aim.",
	"Press anywhere and drag back, like a slingshot. The arrow flies the opposite way; the dotted line shows its path.",
	"Drag further for more power. Let go to fire.",
	"Each shot uses Arm Power. It refills by itself, so you cannot fire without a pause.",
	"A hit on the head defeats an archer at once, unless a helmet takes it. Body hits take their health down.",
	"Your helmet, chest plate and greaves each take the hits that land on them. They crack, then fall off, and that part is bare.",
	"Red guards wear a helmet, purple heavies a helmet and a plate: knock them off first. Captains take several headshots and fire two arrows.",
	"Between waves time stands still. Spend coins there: Shield blocks 3 hits, Triple fires three arrows (10 shots), Repair makes your armor whole.",
	"The coins you keep go to the Armory, win or lose. Armor, bow, quiver and heart upgrades last for good.",
	"Each level has three stars: win, keep half your health, and land enough headshots. New stars pay coins.",
	"Clearing levels opens arrows for good: Fire (double damage), Ice (freezes the archer) and Blast (hurts everyone nearby).",
	"Survival: 10 waves that get tougher, then endless if you like. There the arrows also open as you defeat archers.",
	# "A run is short, so it isn't saved: ⏸ pauses it, but leaving ends it." (before 2026-12-13)
	"⏸ pauses. Leaving keeps your fight: PLAY on the menu picks it up where you left.",
]
const TIPS := [
	"Aim for the head: one clean shot beats three body hits.",
	"Watch the bows: when an archer starts to draw, an arrow is coming.",
	"Repair costs less than a shield and saves all three pieces.",
	"Freeze the archer who aims best with an Ice arrow, then deal with the others.",
]
const STATS := ["Best kills", "Levels cleared", "Stars", "Archers defeated", "Headshots", "Wins", "Losses"]
const NO_TIER_BADGES := ["Levels cleared", "Stars", "Headshots"]
const ACHIEVEMENTS := [
	{"id": "lvl5", "icon": "🌿", "title": "Captain Down", "desc": "Clear level 5", "key": "Levels cleared", "at": 5, "xp": 30},
	{"id": "lvl10", "icon": "🌅", "title": "Cliffhanger", "desc": "Clear level 10", "key": "Levels cleared", "at": 10, "xp": 50},
	{"id": "lvl20", "icon": "🔥", "title": "Keep Breaker", "desc": "Clear level 20", "key": "Levels cleared", "at": 20, "xp": 100},
	{"id": "heads100", "icon": "🎯", "title": "Head Hunter", "desc": "Land 100 headshots", "key": "Headshots", "at": 100, "xp": 50},
]
const FACTS := [
	"Arrows fly in an arc because gravity pulls them down from the moment they leave the bow.",
	"In longbow archery the strongest shots were launched at about 45 degrees to get the longest range.",
]
