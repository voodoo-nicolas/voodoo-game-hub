extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "word_wheel"
const TITLE := "Word Wheel"
const GOAL := "Spell every word of the crossword from the letters on the wheel."
const HOW := [
	"Put a finger on a letter of the wheel and slide through the others to spell a word; let go to try it. Slide back to drop the last letter.",
	"Words in the crossword fill in green. Find them all to finish the level.",
	"Other real words the letters make are bonus words (shown in gold). The top line counts them.",
	"Words are at least three letters. Each letter on the wheel can be used once per word.",
	"🔀 shuffles the wheel. 💡 Reveal a letter shows one hidden letter.",
	"The words follow the app language: English or Spanish (Spanish words are written without accents). Each language keeps its own progress.",
	"A level where you used 💡 opens the next one, but it doesn't count on the board or for badges.",
	"Leave whenever you like: Resume carries on from there. The letters are hidden while paused.",
]
const TIPS := [
	"Short words first: they give you letters for the long ones.",
	"Look for endings like -S, -ED or -ING (in Spanish -AR, -OS, -AS).",
	"Stuck? Shuffle: a new order shows new words.",
]
const STATS := ["Levels solved", "Words found", "Bonus words", "Games played"]
const NO_TIER_BADGES := ["Levels solved"]

const ACHIEVEMENTS := [
	{"id": "first_wheel", "icon": "🔤", "title": "First Spin", "key": "Levels solved", "at": 1, "xp": 15},
	{"id": "wordsmith", "icon": "📖", "title": "Wordsmith", "key": "Words found", "at": 500, "xp": 30},
	{"id": "bonus_hunter", "icon": "⭐", "title": "Bonus Hunter", "key": "Bonus words", "at": 100, "xp": 30},
	{"id": "full_circle", "icon": "🏆", "title": "Full Circle", "key": "Levels solved", "at": 100, "xp": 50},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Words made by rearranging all the letters of another word are called anagrams, like LISTEN and SILENT.",
]
