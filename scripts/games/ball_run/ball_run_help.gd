extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "ball_run"
const TITLE := "Ball Run"
const GOAL := "Roll as far as you can along the neon roads of the megacity."
const HOW := [
	"The ball rolls forward on its own: it starts slow and keeps getting faster the further you go. Drag left and right anywhere on the screen to steer (or use the arrow keys / A and D).",
	"Tap to jump (or press Space). Jump the gaps in the road: fall in and the run is over. Gold ramps launch you over wider gaps by themselves.",
	"The road rises, dips, curves, twists all the way round (sometimes twice), corkscrews, spirals up and loops the loop (sometimes twice in a row): the ball always sticks to it.",
	"Hazards hurt: blocks, saw blades sliding across the road, and red laser gates (jump them, or pass while they blink off). Each hit takes a chunk of your ❤ health bar, which slowly fills again; three hits close together end the run. Red rings are speed traps: they slow you down for a moment.",
	"You have 3 lives (the dots beside the health bar): when the bar runs out or you fall, you carry on from that same spot. The run ends when all 3 are gone.",
	"Every 250 m you roll under a green checkpoint. When the run ends you can Continue from the last one, with 3 new lives and the score you had there. A continued run doesn't count for Best distance or Best score.",
	"Power-ups: teal rings boost you (and smash through anything while the boost lasts), blue orbs give a shield that smashes the next hazard, gold orbs are magnets that pull gems in.",
	"After 400 m, colour gates appear: a gate lets only a ball of its own colour through. Roll over the coloured orb before it to take its colour. Each colour also has a shape (circle, triangle, square).",
	"Every gem is a coin: spend them in the 🛒 Shop on new balls (2,500 each), special balls like the Skull, Soccer and Smiley balls (5,000) and ball effects like a fire tail or rainbow sparkles (2,500). Score = metres + 10 per gem + 25 per gate + 15 per hazard smashed.",
	"Helps: 🛡 Shield forgives your next crash or fall once; 🧲 Magnet pulls in gems for 15 seconds (3 helps; one comes back 24 hours after the last use).",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it. Your coins and balls are kept, and follow your account when you are signed in.",
	"Skull Mode (Options) rolls a flaming skull through a haunted city full of bats.",
]
const TIPS := [
	"Keep to the middle: from there both sides are one short drag away.",
	"Jump a moment before the gap, not on its edge.",
	"Save a boost for a busy stretch: while it lasts, hazards just break.",
	"Watch the saw's slot on the road: it shows where the blade can go. A saw only sweeps one side, so the other side is always open.",
]
# const STATS := ["Best distance", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Gems collected", "Gates passed", "Games played"]  # [2026-12-02] one Play mode now
const STATS := ["Best distance", "Best score", "Gems collected", "Gates passed", "Games played"]

const ACHIEVEMENTS := [
	{"id": "km_runner", "icon": "🔮", "title": "One Kilometre", "key": "Best distance", "at": 1000, "xp": 30},
	{"id": "gem_bag", "icon": "💎", "title": "Gem Bag", "key": "Gems collected", "at": 500, "xp": 30},
	{"id": "gatekeeper", "icon": "🚪", "title": "Gatekeeper", "key": "Gates passed", "at": 100, "xp": 30},
]
