extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "memory_grid"
const TITLE := "Memory Grid"
const GOAL := "Remember which tiles lit up, and clear as many levels as you can."
const HOW := [
	"Watch the grid: some tiles light up in gold for a moment.",
	"When they go dark, tap every tile that was lit.",
	"Find them all to clear the level. Each level has more tiles and a bigger grid.",
	"Tapping a tile that wasn't lit costs one of your 3 lives, and you try a new pattern of the same level. Lose all 3 and the game ends.",
	"Your score is the number of levels cleared.",
	"⏸ stops the clock and hides the game. Leave whenever you like: Resume carries on from there.",
	"❤ Extra life gives you one more life in this game. Records then stay as they were before you used it.",
]
const TIPS := [
	"Look for shapes (a line, an L, a corner) instead of memorizing single tiles.",
	"Don't touch the screen while the tiles are lit; take it all in first.",
]
const STATS := ["Best score", "Games played"]

## Score goals (app v0.25+ shows them as achievements; see achievements.gd).
const ACHIEVEMENTS := [
	{"id": "goal1", "icon": "🔲", "title": "Pattern Spotter", "key": "Best score", "at": 5},
	{"id": "goal2", "icon": "🧩", "title": "Grid Mind", "key": "Best score", "at": 10},
	{"id": "goal3", "icon": "🧠", "title": "Photographic", "key": "Best score", "at": 15},
]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"Seeing a pattern as a shape — a line, an L, a corner — is easier to remember than separate squares.",
	"Most people can hold only a handful of things in short-term memory at once.",
]
