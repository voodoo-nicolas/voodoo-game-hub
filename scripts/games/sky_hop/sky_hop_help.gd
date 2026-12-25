extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "sky_hop"
const TITLE := "Sky Hop"
const GOAL := "Hop from platform to platform and climb as high as you can."
const HOW := [
	"The hopper bounces by itself every time it lands on a platform.",
	"Hold the left or right half of the screen to steer. Go off one side and you come back on the other.",
	"Cyan platforms are solid. Purple ones slide back and forth. Pink ones crumble the moment you land on them. Green springs launch you extra high.",
	"The higher you go, the further apart the platforms are. Fall off the bottom of the screen and the game is over.",
	"Your score is the highest point you reached.",
	"❤ Continue: after a fall ends your climb, a new ledge catches you (Reloaded: three hearts on the last stone). Once a climb. Your best score stays as it was before.",
	"⏸ pauses and keeps the climb; Resume on the Home screen carries on.",
	"🗼 Reloaded: climb a 3D stone tower in the sky. Hold left or right to run round it; reach the golden top with the glowing ring to clear the level. Every level is a taller, harder tower.",
	"Reloaded traps: wooden trapdoors open and shut (open = you drop through), metal spikes pop up (landing on them costs a heart), sandy stones crumble, blue stones slide. Red mushrooms bounce you high.",
	"Reloaded's levels come in worlds, each with its own colours and extra traps: saw blades that circle the tower (touching one costs a heart), slippery ice (you slide on after landing), clouds that fade away and come back, and wind in the storm world.",
	"Reloaded pick-ups: gold rings for points, 🚀 rocket, 🛡 shield (saves you from one hit or fall), 🪶 feather (higher jumps), 🧲 magnet (pulls rings in), ❤ heart. You have 3 hearts; a fall puts you back on the last stone you stood on.",
]
const TIPS := [
	"Steer while you're still going up — by the time you're falling it can be too late.",
	"Use the wrap-around: a platform on the far edge is often closer the other way round.",
	"Never count on a pink platform; there's always a safe one near it.",
	"Reloaded: watch a trapdoor's rhythm before landing on it; there is always a plain stone near every trap.",
]
const STATS := ["Best score", "Games played", "Best level (Reloaded)", "Towers climbed"]
