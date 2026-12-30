extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "ball_run"
const TITLE := "Ball Run"
const GOAL := "Roll as far as you can along neon roads through the megacity, over a beach, snowy mountains, a jungle and out into space."
const HOW := [
	"The ball rolls forward on its own: it starts slow and keeps getting faster the further you go. Drag left and right anywhere on the screen to steer (or use the arrow keys / A and D).",
	"Tap to jump (or press Space). Jump the gaps in the road: fall in and you lose a life. A yellow bar and two yellow posts mark where the road stops, green ones where it carries on, and lit rails show its edges across the hole. Gold ramps launch you over wider gaps by themselves.",
	"The road rises, dips, leans hard into banked bends and chicanes, twists all the way round (sometimes twice), corkscrews, spirals up and loops the loop (sometimes twice in a row): the ball always sticks to it.",
	"The road is one long track of levels, 500 m each; a gold arch marks where the next one starts. Nine are in the city: some fly between the towers, Downtown Streets runs along the ground, and Underground dives in and out of subway and sewer tunnels. Between them, a shining portal takes you to another place: Sunny Beach, Snowy Peaks, Jungle Ruins, Red Canyon, Coral Reef, Lava Island and Outer Space. After the last level they come round again, faster.",
	"Each hazard has its own colour. Amber blocks: go round or jump. Red saw blades slide along a grey rail on one side of the road: dodge the blade (the rail itself is harmless). Violet laser gates: jump them, or pass while they blink off. Each hit takes a chunk of your ❤ health bar, which slowly fills again; four hits close together cost a life. Lime rings are speed traps: they slow you down for a moment.",
	"You have 3 lives (the dots beside the health bar): when the bar runs out or you fall, you carry on from that same spot. The run ends when all 3 are gone.",
	"Every 250 m you roll under a green checkpoint. When the run ends you can Continue from the last one, with 3 new lives and the score you had there. A continued run doesn't count for Best distance or Best score.",
	"Power-ups: teal rings boost you (and smash through anything while the boost lasts), blue orbs give a shield that smashes the next hazard, gold orbs are magnets that pull gems in.",
	"After 400 m, colour gates appear: a gate lets only a ball of its own colour through. Roll over the coloured orb before it to take its colour. Each colour also has a shape (circle, triangle, square).",
	"Every gem is a coin: spend them in the 🛒 Shop on new balls (2,500 each), special balls like the Skull, Soccer and Smiley balls (5,000) and ball effects like a fire tail or rainbow sparkles (2,500). Score = metres + 10 per gem + 25 per gate + 15 per hazard smashed.",
	"🛡 Shield (the help, at the top) forgives your next crash or fall once. If it saves you, the metres and points from before it are the ones that count for your records.",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it, with its coins and distance kept. Your coins and balls follow your account when you are signed in.",
	"Skull Mode (Options) rolls a flaming skull through a haunted city full of bats.",
]
const TIPS := [
	"Keep to the middle: from there both sides are one short drag away.",
	"Jump a moment before the gap, not on its edge.",
	"Save a boost for a busy stretch: while it lasts, hazards just break.",
	"Watch the saw's grey rail on the road: it shows where the blade can go. A saw only sweeps one side, so the other side is always open.",
]
# const STATS := ["Best distance", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Gems collected", "Gates passed", "Games played"]  # [2026-12-02] one Play mode now
const STATS := ["Best distance", "Best score", "Gems collected", "Gates passed", "Games played"]

const ACHIEVEMENTS := [
	{"id": "km_runner", "icon": "🔮", "title": "One Kilometre", "key": "Best distance", "at": 1000, "xp": 30},
	{"id": "gem_bag", "icon": "💎", "title": "Gem Bag", "key": "Gems collected", "at": 500, "xp": 30},
	{"id": "gatekeeper", "icon": "🚪", "title": "Gatekeeper", "key": "Gates passed", "at": 100, "xp": 30},
]
