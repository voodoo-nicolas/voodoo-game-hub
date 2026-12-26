extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "tower_drop"
const TITLE := "Ball Drop"   # was "Tower Drop" (renamed 2026-12-01; id unchanged)
const GOAL := "Drop down as many floors as you can before the crusher catches you."
const HOW := [
	"The ball sits on a floor that slides sideways. Each floor has one trapdoor (the black gap).",
	"Drag left or right (or use the arrow keys / A and D) to move the ball across the floor.",
	"Tap without dragging (or press Space) to slam the ball down. Over the trapdoor it drops to the next floor. On plain floor it just thuds.",
	"Deeper down, floors carry spikes. Slam onto spikes and you lose a heart; at zero hearts the run is over.",
	"A crusher comes down from the top of the tower and speeds up. Each drop buys you a floor of room. If it reaches the ball, the run is over.",
	"The small mark under the ball turns green over the trapdoor and red over spikes.",
	"Drop again within a second for a combo: up to 5 points a floor.",
	"🌀 Reloaded: the ball bounces on its own down a 3D screw-shaped pillar. Drag left or right to turn the pillar so a gap comes under the ball. Red spiked slabs are traps: landing on one costs a heart. Fall through three rings in a row and the ball smashes through the next slab. Reach the gold ring at the bottom to clear the level; each level is longer, with narrower gaps, more traps and, from level 3, rings that turn on their own.",
	"🛒 Shop: earn coins in both modes (Classic 1 per 5 floors; Reloaded 1 per 4 rings, plus 5 + the level for clearing it). Buy ball skins, Jump Power (Reloaded bounces higher) and Ball Speed (the ball slides and the pillar turns faster).",
	"❤ Continue: when a run ends, carry on from the same floor with a heart, once a run. Your records stay as they were before it.",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it, with its coins and floors kept. Reloaded remembers which level you are on; a level restarts from its top.",
]
const TIPS := [
	"Watch the trapdoor, not the ball: tap just before it slides under.",
	"A thud costs nothing but time. A spike costs a heart.",
	"Chain quick drops: combos score far more than single floors.",
	"Reloaded: turn the pillar while the ball is high in its bounce, not as it lands.",
]
const STATS := ["Best floors", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Best combo", "Floors dropped", "Best level (Reloaded)", "Levels cleared", "Games played"]

const ACHIEVEMENTS := [
	{"id": "deep_fifty", "icon": "🗼", "title": "Fifty Down", "key": "Best floors", "at": 50, "xp": 30},
	{"id": "combo_five", "icon": "⚡", "title": "Combo Five", "key": "Best combo", "at": 5, "xp": 25},
	{"id": "reloaded_ten", "icon": "🌀", "title": "Screw Loose", "key": "Best level (Reloaded)", "at": 10, "xp": 35},
	{"id": "thousand_floors", "icon": "🕳", "title": "Bottomless", "key": "Floors dropped", "at": 1000, "xp": 40},
]
