extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "knot_untie"
const TITLE := "Knot Untie"
const GOAL := "Untangle the ropes until every one is gone."
const HOW := [
	"Stretchy ropes hang between pegs on boards of many shapes, woven over and under each other. They swing and bend as you move them.",
	"Drag a rope's end to any free peg. The end you carry goes OVER every rope it passes. A rope lying on top comes off that way.",
	"A rope that lies UNDER another can't slip out: carry its end away and it stays hooked around the rope that covers it, more tangled than before. Carry that end back to unhook it, or move the rope on top first.",
	"A rope that is free of every other rope (none crossing it, none hooked on it, and running over no other rope's peg) is sucked away. Clear every rope to win.",
	"Ends with a black bolt are locked and can't move: plan the other ropes around them (from level 6).",
	"Stars: 3 at par or fewer moves, 2 up to twice the par, 1 for any finish. ↶ takes a move back.",
	"Helps on the bottom bar: ✂ cuts the most tangled rope, 🔓 pulls the bolts out of one rope, 💡 moves one tangled end to a better peg (3 helps in all; one comes back 24 hours after the last use).",
	"▶ Levels: boards that grow bigger, busier and stranger in shape. 📅 Daily knot: one big board a day, the same for everyone.",
	"⏸ pauses; Resume on the Landing carries on the same board.",
]
const TIPS := [
	"Start with the rope that crosses the most others.",
	"Free the ropes on top first: each one that vanishes loosens the ones below.",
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
