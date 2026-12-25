extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "guess_person"
const TITLE := "Guess the Person"
const GOAL := "Find out which person the CPU picked before it finds yours."
const HOW := [
	"You and the CPU each have a secret person from the same 24. Yours is the card at the top right.",
	# "On your turn, tap ❓ Ask and pick a yes/no question about looks. The answer knocks down every face on your board that doesn't fit.",  (old menu, 2026-12-01)
	"First tap the face you want to be (or 🎲 Random). On your turn, tap a picture button under the board (Hair colour, Eyes, Accessories...) and pick an answer: the yes/no reply knocks down every face on your board that doesn't fit.",
	"In 💀 Voodoo skin it becomes Guess the Killer: mugshots with hoodies, disguises, scars, tattoos and weapons to ask about.",
	"Then the CPU asks about your person. The top bar shows how many faces each side has left.",
	"When you think you know, tap 🎯 Guess and tap that face. Right wins; wrong loses. The CPU guesses as soon as it is sure.",
	"You can also tap a face to knock it down or stand it up again by hand.",
	"Easy CPU asks any useful question; Normal asks good ones; Hard always asks the question that splits its faces most evenly.",
	"💡 Best question asks the most even question for you (1 help; a new one comes 12 hours after you use it). A win with it doesn't count for the leaderboard.",
	"⏸ pauses; Resume on the Landing carries on the same duel.",
]
const TIPS := [
	"The best questions split the faces still standing in half.",
	"Hair colour has six answers: a yes rules out a lot, a no rules out little.",
	"Don't guess early unless you must: a wrong name loses at once.",
]
const STATS := ["Wins", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Fewest questions to win", "Games played"]
const NO_TIER_BADGES := ["Fewest questions to win", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)"]

const ACHIEVEMENTS := [
	{"id": "first_find", "icon": "🕵", "title": "First Find", "key": "Wins", "at": 1, "xp": 15},
	{"id": "sharp_eye", "icon": "👁", "title": "Sharp Eye", "key": "Wins (Hard)", "at": 10, "xp": 40},
	{"id": "detective", "icon": "🔎", "title": "Detective", "key": "Wins", "at": 50, "xp": 30},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"A question that splits the possibilities in half gives the most information: with 24 people, five perfect halvings are enough.",
]
