extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "ball_run"
const TITLE := "Ball Run"
const GOAL := "Roll as far as you can down the neon corridor."
const HOW := [
	"The ball rolls forward on its own and keeps speeding up. Drag left and right anywhere on the screen to steer (or use the arrow keys / A and D).",
	"Tap to jump (or press Space): jump over the black gaps in the floor. Fall in and the run is over.",
	"Steer round the blocks: hitting one ends the run. There is always a way through.",
	"Collect the blue gems for points.",
	"After 400 m, colour gates appear: a gate lets only a ball of its own colour through. Roll over the coloured orb before it to take its colour. Each gate also has a shape (circle, triangle, square) that matches its orb.",
	"Score = metres + 10 per gem + 25 per gate. Easy starts slower; Hard is faster and busier.",
	"🛡 Shield forgives your next crash or fall once (3 helps; one comes back 24 hours after the last use).",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it.",
]
const TIPS := [
	"Keep to the middle: from there both sides are one short drag away.",
	"Jump a moment before the gap, not on its edge.",
	"Look ahead for the next gate's orb before you need it.",
]
const STATS := ["Best distance", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Gems collected", "Gates passed", "Games played"]

const ACHIEVEMENTS := [
	{"id": "km_runner", "icon": "🔮", "title": "One Kilometre", "key": "Best distance", "at": 1000, "xp": 30},
	{"id": "gem_bag", "icon": "💎", "title": "Gem Bag", "key": "Gems collected", "at": 500, "xp": 30},
	{"id": "gatekeeper", "icon": "🚪", "title": "Gatekeeper", "key": "Gates passed", "at": 100, "xp": 30},
]
