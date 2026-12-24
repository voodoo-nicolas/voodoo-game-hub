extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "bolt_towers"
const TITLE := "Bolt Towers"
const GOAL := "Sort the nuts by colour. A bolt filled with one colour disappears."
const HOW := [
	"Tap a bolt: its top nuts of one colour lift up. Tap another bolt and they screw onto it.",
	"Nuts go onto an empty bolt or onto nuts of their own colour, as many as there is room for.",
	"Nuts always travel in groups of five. If the next group down has the same colour, it comes along.",
	"Fill a whole bolt with one colour and it disappears. Clear every bolt to finish the level.",
	"The two small bolts in front hold one group each, of any colour. Park nuts there while you dig.",
	"Grey nuts with a ? show their colour once everything above them is gone.",
	"Drag sideways to turn the table, up or down to look from higher or lower.",
	"↶ Undo takes back a move, as often as you like, and does not count against you.",
	"💡 Hint makes the next good move glow. If there is no way on, it first goes back to where there was one. A level finished with a hint opens the next one but earns no stars.",
	"Stars: the fewer moves, the more stars. There is no timer.",
]
const TIPS := [
	"Turn the table before you move: the bolt you need may be at the back.",
	"Keep one small bolt free. With both full you can run out of moves.",
	"An empty bolt is worth a lot. Fill it with a colour whose other nuts are easy to reach.",
	"Dig into the bolt with the fewest nuts first: it becomes your next empty bolt.",
	"Bolts in reach light up green while you hold nuts.",
]
const STATS := ["Levels cleared", "Total stars", "3-star levels", "Highest level", "Bolts cleared", "Endless cleared", "Wins"]
## STANDARDS §3b (1000 points per game): these counters get no tier badges.
const NO_TIER_BADGES := ["Total stars", "3-star levels", "Highest level", "Bolts cleared"]

const ACHIEVEMENTS := [
	{"id": "lvl10", "icon": "🔩", "title": "Warm Hands", "desc": "Clear 10 levels", "key": "Levels cleared", "at": 10},
	{"id": "lvl50", "icon": "🔧", "title": "Shop Floor", "desc": "Clear 50 levels", "key": "Levels cleared", "at": 50},
	{"id": "lvl150", "icon": "🏗", "title": "Tower Crew", "desc": "Clear 150 levels", "key": "Levels cleared", "at": 150},
	{"id": "lvl500", "icon": "👑", "title": "Master Fitter", "desc": "Clear every level", "key": "Levels cleared", "at": 500},
	{"id": "star100", "icon": "⭐", "title": "Tight Fit", "desc": "Earn 100 stars", "key": "Total stars", "at": 100},
	{"id": "perfect50", "icon": "💎", "title": "No Wasted Turn", "desc": "Clear 50 levels with 3 stars", "key": "3-star levels", "at": 50},
	{"id": "bolts1000", "icon": "⚙", "title": "Clean Bench", "desc": "Clear 1000 bolts", "key": "Bolts cleared", "at": 1000},
	{"id": "endless25", "icon": "♾", "title": "Night Shift", "desc": "Clear 25 Endless levels", "key": "Endless cleared", "at": 25},
]

## Learning hook (STANDARDS §15). Checked facts only.
const FACTS := [
	"A screw thread is a ramp wrapped around a rod: one full turn moves a nut along by exactly one thread.",
	"Most nuts have six sides because a spanner then only needs a sixth of a turn before it can grip again.",
	"Most bolts tighten clockwise. The left pedal of a bicycle is the other way round, so that riding does not loosen it.",
	"Sorting with only a few free places to park things is a classic computer problem: railway yards sort wagons this way.",
]
