extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "bouncy_ball"
const TITLE := "Bouncy Ball"
const GOAL := "Bounce as high as you can."
const HOW := [
	"The ball bounces on its own. Drag left and right anywhere on the screen to steer it onto the pads above (or use the arrow keys / A and D).",
	"The ball has a colour, and so does every pad (each colour also has a shape: circle, triangle, square). Land on a pad of your colour for a big bounce and a combo.",
	"Land on another colour and the pad cracks; land on a cracked pad again and it breaks. The combo ends.",
	"Fly through a coloured line to repaint the ball in that colour.",
	"Fall off the bottom of the screen and the run is over. Higher up the pads get smaller, further apart and start to slide.",
	"Score = height + combo bonuses. 🪂 Safety net catches your next fall once (3 helps; one comes back 24 hours after the last use).",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it.",
]
const TIPS := [
	"Steer while the ball is still rising: you have more time to line up.",
	"A match bounces you higher: aim for your colour even if it is a bit further.",
	"Change colour at the lines when the pads above are mostly another colour.",
]
const STATS := ["Best height", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Best combo", "Colour matches", "Games played"]

const ACHIEVEMENTS := [
	{"id": "sky_high", "icon": "🏀", "title": "Sky High", "key": "Best height", "at": 300, "xp": 30},
	{"id": "combo_ten", "icon": "🎨", "title": "Colour Streak", "key": "Best combo", "at": 10, "xp": 30},
	{"id": "matcher", "icon": "✨", "title": "Matchmaker", "key": "Colour matches", "at": 500, "xp": 30},
]
