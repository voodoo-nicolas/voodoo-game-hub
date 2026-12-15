extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "sky_archers"
const TITLE := "Archery Clash 2D"
# const GOAL := "Survive as long as you can: shoot the archers on the floating islands before they shoot you."
const GOAL := "Clear 10 waves: shoot the archers on the floating islands before they shoot you. Defeat 5 archers to clear a wave."
const HOW := [
	"This is real time, not turns: the enemy archers keep reloading and firing while you aim.",
	"Press anywhere and drag back, like a slingshot. The arrow flies the opposite way; the dotted line shows its path.",
	"Drag further for more power. Let go to fire.",
	"Each shot uses Arm Power. It refills by itself, so you cannot fire without a pause.",
	"A hit on the head defeats an archer at once. Body hits take their health down.",
	"Defeating archers earns coins and unlocks new arrows along the bottom bar: Fire (double damage), Ice (freezes the archer) and Blast (hurts everyone nearby).",
	"Spend coins on the left: Shield blocks 3 hits, Triple fires three arrows (10 shots), Helmet halves headshot damage.",
	"Clearing a wave sends its last archers home and gives you a short breather, coins and some health back.",
	"Each wave brings more archers at once, tougher and faster to shoot. Clear wave 10 to win.",
	"After the win you can keep going, endless, for a bigger Best kills record.",
	# "A run is short, so it isn't saved: ⏸ pauses it, but leaving ends it." (before 2026-12-13)
	"⏸ pauses. Leaving keeps your run: PLAY on the menu picks it up at the same wave, coins and arrows.",
]
const TIPS := [
	"Aim for the head: one clean shot beats three body hits.",
	"Freeze the archer who aims best with an Ice arrow, then deal with the others.",
	"Buy the Shield early: it buys you time when several archers shoot at once.",
]
const STATS := ["Best kills", "Archers defeated", "Headshots", "Games played"]
const FACTS := [
	"Arrows fly in an arc because gravity pulls them down from the moment they leave the bow.",
	"In longbow archery the strongest shots were launched at about 45 degrees to get the longest range.",
]
