extends RefCounted

## How to Play text, stats and badges for GameInfo (scripts/common/game_info.gd).

const ID := "lot_escape"
const TITLE := "Lot Escape"
const GOAL := "Get your car (the one with the ★) out of the car park. Slide the other cars out of its way."
const HOW := [
	"Drag a car along its lane: cars only move forwards and backwards, never sideways. They stop at walls and other cars.",
	"Clear the way in front of your car. When it is open, the car drives out of the exit by itself.",
	"Every slide counts as one move, however far the car goes. Par is the fewest moves that can solve the level: 3 ★ = par or one move over, 2 ★ = within half again (at least 3 spare moves), 1 ★ = out.",
	"Stars earn coins (5 each, plus a first-clear bonus as big as the par). Spend them in the 🛒 Car Shop on cooler cars; your car always has a white ★ on its roof.",
	"🔢 Levels lets you replay any level you have reached. Progress is saved on your account when you are signed in.",
	"Stuck? ↶ Undo is free, and 💡 shows the next car to move.",
	"A level solved with a 💡 Hint opens the next one, but earns no stars or coins and counts for no badges.",
	"Leave whenever you like: Resume carries on from there. The board is hidden while paused.",
]
const TIPS := [
	"Start by looking at which cars sit in the red car's row, then ask what blocks those cars.",
	"Sometimes you have to move a car away first so another can swing out of the way: think two moves ahead.",
	"Long trucks can only move in their own lane: they are often the key to the puzzle.",
]
const STATS := ["Levels cleared", "3-star clears", "Most coins", "Cars bought"]

const ACHIEVEMENTS := [
	{"id": "lvl5", "icon": "🚗", "title": "Out of the Lot", "desc": "Clear 5 levels", "key": "Levels cleared", "at": 5},
	{"id": "lvl25", "icon": "🅿️", "title": "Valet", "desc": "Clear 25 levels", "key": "Levels cleared", "at": 25},
	{"id": "lvl75", "icon": "🏆", "title": "Traffic Master", "desc": "Clear 75 levels", "key": "Levels cleared", "at": 75},
	{"id": "lvl150", "icon": "🚦", "title": "Gridlock Breaker", "desc": "Clear 150 levels", "key": "Levels cleared", "at": 150},
	{"id": "car3", "icon": "🏎", "title": "Collector", "desc": "Buy 3 cars in the Shop", "key": "Cars bought", "at": 3},
	{"id": "stars10", "icon": "⭐", "title": "Perfect Parking", "desc": "Earn 3 ★ on 10 levels", "key": "3-star clears", "at": 10},
]

## Learning hook (STANDARDS section 15): sliding-block puzzles and planning ahead.
const FACTS := [
	"Sliding-block puzzles like this one were popular long before computers. Solvers find the shortest answer by trying every possible move, one step at a time.",
	"Thinking backwards from the exit, asking what must move last, is a good way to plan a route through a jam.",
]
