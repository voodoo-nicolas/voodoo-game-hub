extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "moon_lander"
const TITLE := "Moon Lander"
const GOAL := "Land on the green pads, gently and upright, as many times as you can."
const HOW := [
	"Push the stick left or right to tilt the lander. Hold the flame button (or push the stick up) to fire the engine: it pushes the way the nose points and burns fuel.",
	"Gravity always pulls you down. Without fuel the engine stops.",
	"To land safely: touch down on a green pad, slowly and nearly upright. The Down, Sideways and Tilt numbers turn green when they're safe.",
	"The first levels are forgiving: wide pads, lots of fuel, gentle limits, and the lander straightens itself when you let go of ⟲ / ⟳. It gets stricter with every landing until level 6.",
	"Narrow pads pay more: ×2, ×3 and ×5. Fuel left over and a soft touchdown add to the score.",
	"Each landing brings new mountains, narrower pads, a little less fuel and a little more gravity. A crash costs one of your 3 landers.",
	"🚀 RELOADED: huge maps three screens wide that scroll with you, deep canyons, mesas, spires, craters and cliff staircases. Every level is the same map each time. The ×5 pad hides at the lowest point; the minimap shows where the pads are.",
	"❤ Continue gives you three landers back on the same level after your last crash, once a game. Your best score stays as it was before.",
	"⏸ pauses; Resume on the Home screen keeps your score, level and landers, and starts a fresh descent.",
]
const TIPS := [
	"Use short bursts of the engine — long burns waste fuel and shoot you upwards.",
	"Kill your sideways speed first, high up, then come straight down over the pad.",
	"Straighten up just before touchdown: the tilt counts as much as the speed.",
]
const STATS := ["Best score", "Highest level", "Landings", "Landings on ×5 pads", "Games played", "RELOADED best score", "RELOADED highest level", "RELOADED games"]
## No tier badges for these (the game's badges stay under the 1000-point cap, STANDARDS §3b).
const NO_TIER_BADGES := ["RELOADED best score", "RELOADED highest level", "RELOADED games"]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"Gravity on the Moon is about one sixth of Earth's.",
	"When Apollo 11 landed in 1969, it had less than a minute of landing fuel left.",
]
