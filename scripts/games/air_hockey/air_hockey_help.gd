extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "air_hockey"
const TITLE := "Air Hockey"
const GOAL := "Score 7 goals before your opponent does."
const HOW := [
	"Drag your mallet anywhere in your half of the table and hit the puck into the other goal.",
	"Against the computer you're the red mallet, nearest to you. Pick Easy, Normal or Hard.",
	"⚙ Options → View: First person (you stand at your end of the table) or Top-down.",
	"Two players: hold the phone flat between you. Bottom player is red, top player is blue — both can drag at the same time.",
	"Faster swings send the puck faster. It bounces off the side walls.",
	"After a goal, the player who conceded gets the puck.",
	"⏸ pauses the match. Leave and it is kept: ▶ Resume on the menu picks it up at the same score.",
]
const TIPS := [
	"Bank shots off the side walls get past a defender in the middle.",
	"Stay between the puck and your goal when it's in your half.",
	"Don't chase too far forward — a rebound can fly straight into your goal.",
]
const STATS := ["Wins", "Losses", "Best streak", "Wins (Hard)", "2-player games"]
