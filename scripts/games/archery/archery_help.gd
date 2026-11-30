extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "archery"
const TITLE := "Archery Master"
const GOAL := "Out-shoot your opponent: most points after six arrows each wins."
const HOW := [
	"You and your opponent take turns. Each of you fires six arrows at the target.",
	"Put a finger down anywhere and drag to move the crosshair. Let go to fire.",
	"The wind pushes the arrow sideways: the pill shows its strength and direction. Aim into the wind to cancel it out.",
	"Your hands shake a little, and the longer you hold the more it shakes. Aim, then release.",
	"The middle ring is worth 10, the outer ring 1. Miss the rings and you score 0.",
	"If you tie, a sudden-death shoot-off decides it.",
	"Play the computer (Easy, Normal, Hard) or pass the phone for two players.",
	"A match is short, so it isn't saved: ⏸ pauses it, but leaving ends it.",
]
const TIPS := [
	"Aim slightly upwind: if the wind blows right, put the crosshair left of the middle.",
	"Don't hold too long: the shake grows the longer you wait.",
	"Strong wind is worth reading carefully; calm turns are a chance to score big.",
]
const STATS := ["Wins", "Losses", "Draws", "Best match score", "Wins (Hard)", "2-player games"]
const FACTS := [
	"Modern Olympic archery targets have ten scoring rings, and the gold centre is worth 10.",
	"Archers read the wind by watching flags and grass, then aim off to cancel the drift.",
]
