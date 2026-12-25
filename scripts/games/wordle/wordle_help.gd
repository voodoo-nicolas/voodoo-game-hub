extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "wordle"
const TITLE := "Five Letters"
const GOAL := "Guess the hidden five-letter word in six tries."
const HOW := [
	"Type a five-letter word on the keyboard and tap Enter.",
	"🟩 Green means the letter is in the word, in that spot.",
	"🟨 Yellow means the letter is in the word, but in a different spot.",
	"⬜ Grey means the letter isn't in the word at all.",
	"The keyboard shows what you've learned about each letter.",
	"📅 Word of the day: the same word for everybody, a new one at midnight.",
	"🎯 Expert: five tries, and every clue you have found must be used in the next word.",
	"Two players: one types a secret 5-letter word and presses Enter, then hands the phone over to guess.",
	"⏸ pauses and keeps the word; Resume on the Home screen carries on.",
]
const TIPS := [
	"Start with a word full of common letters, like CRANE, SLATE or AUDIO.",
	"Use your second guess to try five new letters.",
	"Remember that letters can appear twice.",
]
const STATS := ["Wins", "Losses", "Best streak", "Fewest guesses", "Words of the day solved", "Expert wins", "Words guessed (2 players)", "Words kept (2 players)"]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"A first guess with common letters (E, A, R, S, T in English) rules out the most words.",
]
