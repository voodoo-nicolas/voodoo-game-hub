extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "block_drop"
const TITLE := "Block Drop"
const GOAL := "Fit the falling pieces together to fill complete rows. Keep going as long as you can!"
const HOW := [
	"Drag sideways to move the piece, tap to rotate it, and flick down to drop it.",
	"The ↺ and ↻ buttons turn the piece left or right.",
	"Every game starts Easy. As the level climbs it turns Normal (level 3) and then Hard (level 6), and the pieces fall faster.",
	"Before starting, pick a Board: Big and Huge wells make the pieces smaller, with more room to fit them.",
	"A complete row disappears and everything above it falls down.",
	"Clearing 1, 2, 3 or 4 rows at once scores 100, 300, 500 or 800 points, times the level.",
	"Every 10 rows the level goes up and pieces fall faster.",
	"The game ends when the pieces stack up to the top.",
	"⏸ pauses and keeps the game; Resume on the Home screen picks it up where you left off.",
	"⏳ Reloaded: every piece is one colour and crumbles into sand when it lands. The sand trickles into gaps. Join one colour from the left wall to the right wall and that whole patch clears. It starts with 3 colours and every level adds one more, up to 6.",
	"🎨 Colour Mix (a trial): only red, yellow and blue sand falls. A piece that lands touching another primary mixes with it: blue and yellow make green, red and yellow orange, red and blue purple. Mixed colours never mix again.",
	"Skull mode (the badge on the Home screen, or ⚙ Options) swaps the classic look for neon blocks with little skulls.",
]
const TIPS := [
	"Keep the surface flat and leave one column open at the side for the long piece — four rows at once scores the most.",
	"Check the Next box to plan where the following piece will go.",
	"Avoid covering up holes: a gap under a block is hard to fill later.",
	"Dropping fast earns a few bonus points.",
	"In Reloaded, sand piles into slopes: drop a piece on a slope's high side and its sand runs down to fill the low side.",
	"In Colour Mix, a primary dropped on its own colour stays pure: mix on purpose, where you want the new colour.",
]
const STATS := ["Best score", "Most lines", "Games played", "Reloaded best", "Most sand clears", "Most colours", "Colour Mix best", "Most mixes"]

## Score goals (app v0.25+ shows them as achievements; see achievements.gd).
const ACHIEVEMENTS := [
	{"id": "goal1", "icon": "🧱", "title": "Stacker", "key": "Best score", "at": 2000},
	{"id": "goal2", "icon": "🏗️", "title": "Builder", "key": "Best score", "at": 10000},
	{"id": "goal3", "icon": "🗼", "title": "Architect", "key": "Best score", "at": 30000},
]
