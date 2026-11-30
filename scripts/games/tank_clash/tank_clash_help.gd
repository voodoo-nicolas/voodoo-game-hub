extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "tank_clash"
const TITLE := "Tank Clash"
const GOAL := "Win three rounds before the other tank does."
const HOW := [
	"You drive the blue tank. Put a finger down and drag: the tank turns and drives that way (the ring under your finger is the stick). Let go to stop.",
	"A quick tap fires a shell straight ahead. Shells bounce off a wall once, so you can shoot round corners. Reloading takes about a second.",
	"A hit takes 25 armour; at zero the round is lost. Crates break after two hits. Red barrels explode and hurt everything close, tanks included.",
	"First to win 3 rounds wins the match. Vs CPU: Easy, Normal or Hard.",
	"2 Players on one phone: lay it flat between you. The bottom half is Blue, the top half is Red; each drives and taps in their own half.",
	"PC: arrow keys or WASD drive, Space fires.",
	"🔧 Repair brings your tank back to full armour (3 helps; one comes back 24 hours after the last use).",
	"A match lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it.",
]
const TIPS := [
	"Hide behind walls while you reload.",
	"Bank a shell off a wall when the straight line is blocked.",
	"Lure the other tank next to a red barrel, then shoot the barrel.",
]
const STATS := ["Matches won", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Multiplayer matches", "Games played"]
const NO_TIER_BADGES := ["Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Multiplayer matches"]

const ACHIEVEMENTS := [
	{"id": "first_victory", "icon": "🛡", "title": "First Victory", "key": "Matches won", "at": 1, "xp": 15},
	{"id": "tank_ace", "icon": "🎖", "title": "Tank Ace", "key": "Wins (Hard)", "at": 10, "xp": 40},
	{"id": "commander", "icon": "⭐", "title": "Commander", "key": "Matches won", "at": 50, "xp": 30},
]
