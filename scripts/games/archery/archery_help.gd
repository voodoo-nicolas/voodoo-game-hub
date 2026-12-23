extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "archery"
const TITLE := "Archery Master"
const GOAL := "Out-shoot your opponent: most points after six arrows each wins."
const HOW := [
	"You and your opponent take turns. Each of you fires six arrows at the target.",
	"Put a finger down anywhere and drag to move the crosshair. Let go to fire.",
	"The wind pushes the arrow sideways: the red marks by the target show its strength and direction. Aim into the wind to cancel it out.",
	"Your hands shake a little, and the longer you hold the more it shakes. Aim, then release.",
	"The middle ring is worth 10, the outer ring 1. Miss the rings and you score 0.",
	"The shooting line moves back during a match: 18, 30, 50 and 70 metres. The further the target, the more the wind pushes the arrow.",
	"Gold = a 9 or a 10. Golds in a row build a streak 🔥.",
	"If you tie, a sudden-death shoot-off decides it.",
	"🎲 Bingo: you and the computer each have a card with the scores 2 to 10. A hit marks its score on your card. Fill a row, column or diagonal first to win.",
	"⏱ Rush: 60 seconds, every hit counts. From 10 seconds a small bonus target swings above the board, worth 15: lead it, the arrow takes about a second to get there.",
	"🏹 Bows: win and hit golds to earn better bows (⚙ Options): steadier aim or less wind drift. Never sold.",
	"Play the computer (Easy, Normal, Hard) or pass the phone for two players.",
	"⏸ pauses the match. If you leave, it is saved: PLAY on the first screen carries on where you stopped.",
]
const TIPS := [
	"Aim slightly upwind: if the wind blows right, put the crosshair left of the middle.",
	"Don't hold too long: the shake grows the longer you wait.",
	"Strong wind is worth reading carefully; calm turns are a chance to score big.",
	"At 70 metres the same wind pushes almost four times as far as at 18: aim off further.",
	"In Bingo the middle is not always best: aim for the ring your card needs.",
]
## "Best score" = the best Rush score (the 🏆 board).
const STATS := ["Wins", "Losses", "Draws", "Best match score", "Wins (Hard)", "2-player games",
	"Best score", "Best gold streak", "Golds", "Bingo wins", "Rush runs"]
## Counters with their own goals below instead of generic tier badges.
const NO_TIER_BADGES := ["Golds", "Rush runs"]
const ACHIEVEMENTS := [
	{"id": "streak3", "icon": "🔥", "title": "Hat Trick", "desc": "Three golds in a row", "key": "Best gold streak", "at": 3, "xp": 20},
	{"id": "streak6", "icon": "🌟", "title": "Golden Hand", "desc": "Six golds in a row", "key": "Best gold streak", "at": 6, "xp": 40},
	{"id": "golds100", "icon": "🥇", "title": "Gold Rain", "desc": "Hit 100 golds", "key": "Golds", "at": 100, "xp": 40},
	{"id": "bingo1", "icon": "🎲", "title": "Bingo!", "desc": "Win a game of Bingo", "key": "Bingo wins", "at": 1, "xp": 20},
	{"id": "bingo10", "icon": "🃏", "title": "Card Shark", "desc": "Win 10 games of Bingo", "key": "Bingo wins", "at": 10, "xp": 40},
	{"id": "rush150", "icon": "⏱", "title": "Quick Draw", "desc": "Score 150 in Rush", "key": "Best score", "at": 150, "xp": 20},
	{"id": "rush300", "icon": "⚡", "title": "Rush Master", "desc": "Score 300 in Rush", "key": "Best score", "at": 300, "xp": 50},
]
const FACTS := [
	"Modern Olympic archery targets have ten scoring rings, and the gold centre is worth 10.",
	"Archers read the wind by watching flags and grass, then aim off to cancel the drift.",
	"Olympic recurve archers shoot from 70 metres at a target 122 cm across; the 10 ring is only 12.2 cm wide.",
	"The longer an arrow is in the air, the longer the wind has to push it: that is why distance makes wind matter more.",
]
