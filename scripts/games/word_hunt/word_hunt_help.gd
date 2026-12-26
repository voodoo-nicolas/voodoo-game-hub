extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "word_hunt"
const TITLE := "Word Hunt"
const GOAL := "Find as many words as you can in the letter grid before the 3 minutes run out."
const HOW := [
	"Drag across touching letters to make a word. Diagonals count.",
	"Each letter can be used only once in a word.",
	"Words need at least 3 letters. They're checked against an English dictionary.",
	"3–4 letters score 1 point, 5 letters 2, 6 letters 3, 7 letters 5, and 8 or more 11.",
	"When time's up you'll see how many words were hiding in the grid. Tap Show missed words, then any word, to see its path on the board.",
	"⏸ pauses the clock and hides the letters. A round is only 3 minutes, so it isn't saved for later.",
	"A round where you used ⏱ +20 seconds sets no records and counts for no badges.",
]
const TIPS := [
	"Once you find a word, try adding S, ED or ER to the end.",
	"Hunt around the vowels — most words go through them.",
	"Long words are worth far more than short ones.",
]
const STATS := ["Best score", "Most words found", "Rounds played"]

## Score goals (app v0.25+ shows them as achievements; see achievements.gd).
const ACHIEVEMENTS := [
	{"id": "goal1", "icon": "🔎", "title": "Word Spotter", "key": "Best score", "at": 20},
	{"id": "goal2", "icon": "📖", "title": "Lexicon", "key": "Best score", "at": 50},
	{"id": "goal3", "icon": "🏅", "title": "Word Hunter", "key": "Best score", "at": 100},
]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"The word list here is ENABLE, a free public-domain list used by many word games.",
]
