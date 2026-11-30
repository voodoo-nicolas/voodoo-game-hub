extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "knot_untie"
const TITLE := "Knot Untie"
const GOAL := "Move the rope ends until no two ropes cross."
const HOW := [
	"Coloured ropes are stretched between pegs. Some cross each other: their ends wobble.",
	"Drag a rope's end to any free peg. A rope may not cross another rope, and may not run over a peg that holds another rope's end.",
	"The board is untied when no ropes cross. The top bar shows your moves, the par and how many crossings are left.",
	"Ends with a grey nail can't move: plan the other ropes around them (from level 12).",
	"Stars: 3 at par or fewer moves, 2 up to twice the par, 1 for any finish. ↶ takes a move back.",
	"💡 Loosen a rope moves one tangled end to a better peg for you, free of charge on your move count (3 helps; one comes back 24 hours after the last use).",
	"▶ Levels: boards that grow bigger and busier. 📅 Daily knot: one big board a day, the same for everyone.",
	"⏸ pauses; Resume on the Landing carries on the same board.",
]
const TIPS := [
	"Start with the rope that crosses the most others.",
	"Short ropes are easy to tuck away: move them to the edge of the board.",
	"Nailed ends never move, so the ropes around them have to.",
]
const STATS := ["Knots untied", "Highest level", "Par or better", "Daily streak", "Games played"]
const NO_TIER_BADGES := ["Highest level", "Daily streak"]

const ACHIEVEMENTS := [
	{"id": "first_knot", "icon": "🪢", "title": "First Knot", "key": "Knots untied", "at": 1, "xp": 15},
	{"id": "rigger", "icon": "⛵", "title": "Rigger", "key": "Knots untied", "at": 50, "xp": 30},
	{"id": "neat_hands", "icon": "✋", "title": "Neat Hands", "key": "Par or better", "at": 25, "xp": 30},
	{"id": "knot_master", "icon": "🏅", "title": "Knot Master", "key": "Highest level", "at": 240, "xp": 60},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Mathematicians call a drawing of dots and lines with no crossings a planar graph.",
	"Every planar map can be coloured with only four colours so that no two neighbours share one: the four colour theorem, proved in 1976 with the help of a computer.",
]
