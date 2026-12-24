extends RefCounted

## How to Play text, stats and badges for GameInfo (scripts/common/game_info.gd).

const ID := "digit_danger"
const TITLE := "Digit Danger"
const GOAL := "Keep the right digits and erase the rest, until every row, column and colour adds up."
const HOW := [
	"The number beside a row is what its kept digits must add up to. The number on top does the same for a column.",
	"The small number in the corner of a colour is the sum of the kept digits in that colour.",
	"Pick the pencil and tap a digit to circle it: it stays. Pick the eraser and tap a digit to remove it. On a computer, the right mouse button uses the other tool.",
	"You have 3 hearts. A wrong choice costs one, and the digit is then settled the right way. No hearts left: the level starts again.",
	"The small number beside a sum shows how much you have circled so far.",
	"Every heart you still have at the end is a star. There is no clock: take your time.",
	"A level solved with a hint opens the next one but gives no stars. Play it again without a hint to earn them.",
	"Every tenth level is a danger level: a tougher one.",
]
const TIPS := [
	"Look for digits bigger than their sum: they have to go.",
	"Try the small sums first: there are few ways to make them.",
	"Add up a whole line. If it is only a little over its sum, find the digits that make up the difference and erase them.",
	"Every level can be worked out without guessing.",
]
const STATS := ["Total stars", "Levels solved", "Perfect levels"]

const ACHIEVEMENTS := [
	{"id": "lvl10", "icon": "✏️", "title": "Sharp Pencil", "desc": "Solve 10 levels", "key": "Levels solved", "at": 10},
	{"id": "lvl50", "icon": "🧮", "title": "Number Cruncher", "desc": "Solve 50 levels", "key": "Levels solved", "at": 50},
	{"id": "lvl150", "icon": "⚠️", "title": "Danger Zone", "desc": "Solve 150 levels", "key": "Levels solved", "at": 150},
	{"id": "perf25", "icon": "❤️", "title": "Not a Scratch", "desc": "Solve 25 levels without losing a heart", "key": "Perfect levels", "at": 25},
]

## Learning hook (STANDARDS section 15): adding up and working with sums.
const FACTS := [
	"Adding numbers in any order gives the same total. So you can pick out pairs that make 10 first, and the rest is easier.",
	"The digits from 1 to 9 add up to 45.",
	"A sum is even when it holds an even count of odd digits. That alone can show that a choice is wrong.",
]
