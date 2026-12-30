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
	"Reloaded: the ball bounces on its own down a 3D screw-shaped pillar. Drag left or right to turn the pillar so a gap comes under the ball. Red spiked slabs are traps: landing on one costs a heart. Fall through three rings in a row and the ball catches fire and smashes through the next slab. Reach the gold ring at the bottom to clear the level.",
	"Reloaded has eight worlds of ten levels, each with its own trick: cracked slabs that break after one bounce, green springs, shutters that slide open and shut, electric slabs that are safe only while the current is off, portals that shoot the ball through three rings, a pillar that glides on ice, low gravity under the sea and rings that turn on every tick of the clock. After the eighth world they come round again, harder and mixed together.",
	"Stars: one for clearing a level, one for losing no heart, one for all five crystals. A ring you smash through gives you its crystal. Hearts give one back (three at most); a blue shield swallows the next trap.",
	"🌀 The Abyss: rings without end, a new world every 20 rings, and a laser grid that comes down behind you faster and faster. If it reaches the ball, the run is over.",
	"🛒 Shop: earn coins in every mode (Classic 1 per 5 floors; Reloaded and The Abyss 1 per 4 rings and 1 per crystal; a cleared level pays 5 + its number, each new star 5). Buy balls, trails, Jump Power (Reloaded bounces higher), Ball Speed (the ball slides and the pillar turns faster) and the Crystal Magnet (crystals fly to the ball from further away).",
	"❤ Continue: when a run ends, carry on from the same floor with a heart, once a run. Your records stay as they were before it.",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it, with its coins and floors kept. Reloaded remembers which level you are on; a level restarts from its top.",
]
const TIPS := [
	"Watch the trapdoor, not the ball: tap just before it slides under.",
	"A thud costs nothing but time. A spike costs a heart.",
	"Chain quick drops: combos score far more than single floors.",
	"Reloaded: turn the pillar while the ball is high in its bounce, not as it lands.",
	"Reloaded: a cracked slab is a way down too: bounce on it twice.",
	"The Abyss: the laser waits for no one. Take the gap you have, not the perfect one.",
]
const STATS := ["Best floors", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Best combo", "Floors dropped", "Best level (Reloaded)", "Best depth (Abyss)", "Levels cleared", "Stars", "Crystals", "Games played"]

## Stats without the automatic 1/10/50/100 badges (points cap, STANDARDS 3b; stars have their own badge).
const NO_TIER_BADGES := ["Stars", "Crystals"]

const ACHIEVEMENTS := [
	{"id": "deep_fifty", "icon": "🗼", "title": "Fifty Down", "key": "Best floors", "at": 50, "xp": 30},
	{"id": "combo_five", "icon": "⚡", "title": "Combo Five", "key": "Best combo", "at": 5, "xp": 25},
	{"id": "reloaded_ten", "icon": "🌀", "title": "Screw Loose", "key": "Best level (Reloaded)", "at": 10, "xp": 35},
	{"id": "thousand_floors", "icon": "🕳", "title": "Bottomless", "key": "Floors dropped", "at": 1000, "xp": 40},
	{"id": "abyss_hundred", "icon": "🌌", "title": "Into the Abyss", "key": "Best depth (Abyss)", "at": 100, "xp": 40},
	{"id": "sixty_stars", "icon": "⭐", "title": "Star Diver", "key": "Stars", "at": 60, "xp": 35},
]
