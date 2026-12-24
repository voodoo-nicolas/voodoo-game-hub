extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "frog_crossing"
const TITLE := "Road Hopper"
const GOAL := "Get your frog across the road and the river into all five homes at the top."
const HOW := [
	"Swipe, tap the arrows or use the arrow keys to hop one square. A quick tap on the field hops forward.",
	"On the road, dodge the cars. On the river, ride the logs — the water is deadly.",
	"Each life has 30 seconds. Getting hit, falling in or running out of time costs a life.",
	"Fill all five homes to reach the next, faster level. You have three lives.",
	"⏸ pauses the game. Leave it and Resume on the Home screen carries on the same game.",
]
const TIPS := [
	"Every new row you reach is 10 points; a home is worth 50 plus a bonus for the time left.",
	"Wait on the grass strip in the middle to time the river.",
	"Logs carry you sideways — don't ride one off the edge of the screen.",
]
const STATS := ["Best score", "Highest level", "Games played"]

## Score goals (app v0.25+ shows them as achievements; see achievements.gd).
const ACHIEVEMENTS := [
	{"id": "goal1", "icon": "🐸", "title": "Road Hopper", "key": "Best score", "at": 500},
	{"id": "goal2", "icon": "🚗", "title": "Traffic Dodger", "key": "Best score", "at": 1500},
	{"id": "goal3", "icon": "👑", "title": "Frog Prince", "key": "Best score", "at": 4000},
]
