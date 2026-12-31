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
	"🚀 RELOADED flies through eight worlds in 3D. In the Campaign every mission asks something else: land, collect crystals, pick up people, carry crates, fly through gates, or reach the ×5 pad with little fuel.",
	"You have a hull: a knock or a hard landing takes some of it, and at zero the lander is lost. A pad fills up fuel and mends the hull while you stand on it.",
	"You have a Shield from the start: it keeps everything off for a moment. The first missions add Hover, which stops you in mid-air, and Boost, a huge push the way you point. A battery in the air recharges them.",
	"The map at the top right shows the whole place: the green decks are pads you can use, with what they pay, and the corners frame what you see now. The line straight down shows what lies below you, the small white arrow where you will come down. The Height reading is the distance from your feet to the surface below.",
	"Each world has its own danger: meteors, ice jets, lava jets, whirlwinds, gravity wells, gas and lightning. A mark on the ground shows where a meteor or lightning will come down.",
	"Lava and acid burn: they eat the hull as long as you are in them. Give full engine to get out, or use the Shield. The Height reading turns red when one of them lies below you.",
	"Expedition: three landers, one map after another, for the highest score. Rescue: save as many people as you can before the time runs out. Gate Race: every gate as fast as you can, a crash costs 3 seconds. Daily Flight: one new mission a day, the same for everyone.",
	"Flying earns credits. In the Hangar they buy other landers, upgrades and paint.",
	"❤ Continue takes you on from the last safe place after a crash, once a flight. Your best score stays as it was before.",
	"⏸ pauses; Resume on the Home screen takes you back into your flight. Classic keeps your score, level and landers, and starts a fresh descent.",
]
const TIPS := [
	"Use short bursts of the engine — long burns waste fuel and shoot you upwards.",
	"Kill your sideways speed first, high up, then come straight down over the pad.",
	"Straighten up just before touchdown: the tilt counts as much as the speed.",
	"The dotted line shows where you would fall with the engine off.",
]
const STATS := ["Best score", "Highest level", "Landings", "Landings on ×5 pads", "Games played", "RELOADED best score", "RELOADED highest level", "RELOADED games",
	"RELOADED landings", "Campaign stars", "People rescued", "Best rescue", "Race gold medals", "Daily flights"]
## No tier badges for these (the game's badges stay under the 1000-point cap, STANDARDS §3b).
const NO_TIER_BADGES := ["RELOADED best score", "RELOADED highest level", "RELOADED games", "RELOADED landings", "Campaign stars",
	"People rescued", "Best rescue", "Race gold medals", "Daily flights"]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"Gravity on the Moon is about one sixth of Earth's.",
	"When Apollo 11 landed in 1969, it had less than a minute of landing fuel left.",
]
