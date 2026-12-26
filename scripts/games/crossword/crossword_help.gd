extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "crossword"
const TITLE := "Crossword"
const GOAL := "Fill in every word in the grid using the clues."
const HOW := [
	"Tap a square to choose a word. The clue for it appears above the keyboard.",
	"Tap the same square again to switch between the Across and Down word.",
	"Type letters with the keyboard — the cursor moves to the next square by itself.",
	"◀ and ▶ jump between clues.",
	"Check shows any wrong letters. 💡 fills in the current square if you're stuck.",
	"📅 Crossword of the day: the same crossword for everybody, a new one at midnight.",
	"🎯 Expert: as many words as fit in the grid, and no Check button.",
	"A crossword solved with a 💡 Hint sets no records and counts for no badges.",
	"Leave whenever you like: Resume carries on from there. The puzzle is hidden while paused.",
]
const TIPS := [
	"Fill in the words you're sure of first — every letter helps the words that cross it.",
	"Short words are often the easiest way in.",
	"Every puzzle is new, built fresh from a big list of clues.",
]
const STATS := ["Puzzles solved", "Expert puzzles solved"]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"The first modern crossword was published by Arthur Wynne in a New York newspaper in 1913.",
]
