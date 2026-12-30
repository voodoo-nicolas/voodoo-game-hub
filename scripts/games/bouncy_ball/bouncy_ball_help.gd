extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "bouncy_ball"
const TITLE := "Ball Climb"
const GOAL := "Bounce as high as you can."
const HOW := [
	"🏰 Reloaded: climb to the flag at the top of 20 places: castles, city blocks, cliffs, shafts, a dam, a space station and more. Hold and drag sideways to roll the ball, tap to jump (or the arrow keys / A and D, and Space).",
	"Crystal spikes cost a heart, wooden planks crumble a moment after you land, yellow ledges slide, green slime bounces you high. Fall too far and you lose a heart and go back to your last safe ledge.",
	"Every place has 5 levels and its own tricks: red and yellow lifts go up and down, striped belts carry you along, pale ice is slippery, white clouds fade away for a moment and come back, and saw blades run along some ledges (touching one costs a heart). After all 20 places you climb them again at night.",
	"Some towers turn: every floor goes the other way, with a walkway to rest on in between. Elsewhere rocks, icicles or books fall (they shake first), or gusts of wind push the ball (arrows show which way).",
	"Pick up coins on the ledges; climbing a level pays 5 + the level more. Each level is steeper: buy Jump Power, Double Jump, Ball Speed, Extra Hearts and the Coin Magnet in the 🛒 Shop.",
	"The 🛒 Shop also has 16 balls (soccer, basketball, eyeball, ringed planet, disco and more) and trails to roll behind them (ribbon, sparkles, fire, star dust, rainbow, comet...).",
	"The dark spot under the ball shows where it will land. The music builds the higher you climb.",
	"Classic (Easy / Normal / Hard): the colour-pad climb below.",
	"The ball bounces on its own. Drag left and right anywhere on the screen to steer it onto the pads above (or use the arrow keys / A and D).",
	"The ball has a colour, and so does every pad (each colour also has a shape: circle, triangle, square). Land on a pad of your colour for a big bounce and a combo.",
	"Land on another colour and the pad cracks; land on a cracked pad again and it breaks. The combo ends.",
	"Fly through a coloured line to repaint the ball in that colour.",
	"Fall off the bottom of the screen and the run is over. Higher up the pads get smaller, further apart and start to slide.",
	"Score = height + combo bonuses.",
	"❤ Continue: when a climb ends, carry on from there with a heart, once a run. Your records stay as they were before it.",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it, with its coins and height kept.",
]
const TIPS := [
	"Reloaded: jump from the edge of a ledge, and roll in mid-air to line up the landing.",
	"On a walkway that goes all the way round you are safe: look up and pick your moment.",
	"Stuck on a level? Double Jump and a couple of Jump Power ranks open the steep ones.",
	"Steer while the ball is still rising: you have more time to line up.",
	"A match bounces you higher: aim for your colour even if it is a bit further.",
	"Change colour at the lines when the pads above are mostly another colour.",
]
const STATS := ["Best level (Reloaded)", "Best height", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Best combo", "Colour matches", "Games played"]

const ACHIEVEMENTS := [
	{"id": "sky_high", "icon": "🏀", "title": "Sky High", "key": "Best height", "at": 300, "xp": 30},
	{"id": "combo_ten", "icon": "🎨", "title": "Colour Streak", "key": "Best combo", "at": 10, "xp": 30},
	{"id": "tower_top", "icon": "🏰", "title": "Tower Top", "key": "Best level (Reloaded)", "at": 10, "xp": 40},
	{"id": "matcher", "icon": "✨", "title": "Matchmaker", "key": "Colour matches", "at": 500, "xp": 30},
]
