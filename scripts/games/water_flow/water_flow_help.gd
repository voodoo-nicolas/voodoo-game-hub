extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "water_flow"
const TITLE := "Water Flow"
const GOAL := "Draw lines that lead the water from the tap into the glass."
const HOW := [
	"Draw with your finger: each stroke becomes a solid line. Water rolls along lines and walls.",
	"Tap 💧 Pour. The tap lets out the water, which falls and flows. Fill the glass up to the dashed line to win.",
	"Ink is limited: the bar at the top shows what is left. ↶ removes your last line, 🧽 Clear removes them all (before you pour).",
	"Stars: 3 using at most half the ink, 2 using at most 80%, 1 otherwise.",
	"💡 Show a line draws a faint guide you can trace.",
	"Some levels have funnels, tubes and gates. A pressure plate flips the gate of its colour once a few drops rest on it: a closed gate opens, an open one shuts.",
	"LEVELS on the Landing shows the pipe map: tap a droplet to replay any level you have reached. Signed in, your progress is kept in the cloud too.",
	"A level solved with a 💡 opens the next one, but wins no stars and counts for no badges.",
	"Leave whenever you like: Resume carries on from there. Your lines are kept; a pour starts again.",
]
const TIPS := [
	"A gentle slope keeps the water together; a steep one splashes.",
	"Close off the far side of the glass with a short wall so drops don't fly past.",
	"Short lines save ink for the stars.",
]
const STATS := ["Levels solved", "Stars", "Games played"]
const NO_TIER_BADGES := ["Levels solved", "Stars"]

const ACHIEVEMENTS := [
	{"id": "first_glass", "icon": "💧", "title": "First Glass", "key": "Levels solved", "at": 1, "xp": 15},
	{"id": "plumber", "icon": "🔧", "title": "Plumber", "key": "Levels solved", "at": 20, "xp": 40},
	{"id": "thrifty_ink", "icon": "✒", "title": "Thrifty Ink", "key": "Stars", "at": 50, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Water molecules cling to each other (cohesion), which is why water forms drops and beads up.",
]
