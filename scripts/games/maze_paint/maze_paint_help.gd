extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "maze_paint"
const TITLE := "Maze Paint"
const GOAL := "Roll the paint ball over every tile of the maze."
const HOW := [
	"Swipe up, down, left or right (or use the arrow keys). The ball rolls until it hits a wall and paints every tile it passes.",
	"The maze is done when every tile is painted. The bar at the top shows your moves, the par and how much is painted.",
	"Stars: 3 at par or fewer moves, 2 up to half as many again, 1 for any finish. Par is the number of rolls of a route that is known to work.",
	"↶ takes back a roll. 💡 Show the way starts the maze again and rolls the first three moves of a working route.",
	"▶ Levels: mazes that slowly grow. 📅 Daily maze: one big maze a day, the same for everyone; finish days in a row for a streak.",
	"A maze painted with 💡 opens the next one, but wins no stars and counts for no badges.",
	"Leave whenever you like: Resume carries on from there. The maze is hidden while paused.",
]
const TIPS := [
	"Look for dead ends first: the ball can only paint them by rolling in and back out.",
	"A long corridor is painted in one roll; plan the order so you don't cross it twice.",
	"Stuck? Undo is free: try another order.",
]
const STATS := ["Mazes painted", "Highest level", "Stars", "Par or better", "Daily mazes", "Daily streak", "Games played"]
const NO_TIER_BADGES := ["Highest level", "Daily streak", "Stars", "Par or better", "Daily mazes"]

const ACHIEVEMENTS := [
	{"id": "first_coat", "icon": "🎨", "title": "First Coat", "key": "Mazes painted", "at": 1, "xp": 15},
	{"id": "decorator", "icon": "🖌", "title": "Decorator", "key": "Mazes painted", "at": 50, "xp": 30},
	{"id": "clean_lines", "icon": "📏", "title": "Clean Lines", "key": "Par or better", "at": 25, "xp": 30},
	{"id": "master_painter", "icon": "🏛", "title": "Master Painter", "key": "Highest level", "at": 300, "xp": 60},
	{"id": "daily_brush", "icon": "📅", "title": "Daily Brush", "key": "Daily streak", "at": 7, "xp": 30},
]
