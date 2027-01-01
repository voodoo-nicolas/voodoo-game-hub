extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "chess_3d"
const TITLE := "Chess 3D"
const GOAL := "Checkmate the enemy king. Every capture is a fight on the board."
const HOW := [
	"Tap one of your pieces. Dots show where it can go, rings show whom it can attack.",
	"The foot soldiers are the pawns, the riders the knights, the wizards the bishops, the stone towers the rooks. The queen and the king wear crowns: the king is the old man with the big sword.",
	"When a piece captures, it walks over and fights. The attacker always wins, as in any chess game.",
	"Tap during a fight to speed it up. Options has shorter fights and the fight camera.",
	"A red square under a king means check: the next move must save him.",
	"A pawn that reaches the far side becomes a queen, rook, bishop or knight.",
	"Castling and en passant work as usual: tap the king, then the square two steps to the side.",
	"Drag to turn the board, pinch or use the wheel to zoom. View switches between three cameras.",
	"↶ Undo takes back your last move. 💡 Hint shows a good move. A game with either of them does not count as a win.",
	"Modes has two players on one phone: White sits at the bottom, and View has a camera from the other seat.",
	"The ⏱ chip in Modes sets a clock, such as 3+2: three minutes each and two seconds added after every move. Run out of time and you lose. A fight costs nobody time.",
	"More has the draw offer and Resign. The computer takes a draw when it stands worse, or in a long game that is level.",
	"A clean win against the computer moves your rating and earns points.",
	"Up to six games stay where you left them: Modes > Ongoing. Starting a new game keeps the others; Restart in the pause menu replaces the one on the board.",
	"Your last 50 finished games are in Records > My Games. Tap one to watch it again on the board, fights and all, or paste a game (PGN) or a position (FEN) copied from another chess app.",
	"More also copies the game (PGN) or the position (FEN) for other chess apps.",
	"Sets on the first screen changes the armies of the 3D board. The Royal Guard is free. A locked set says every way to get it, and you can try it for one game first. Sets change the look only: rules, levels and take-backs are the same with all of them.",
	"Options > Board view switches between the 3D battle and a classic flat board, also in the middle of a game. Animation: Full, Fast, or Off for pieces that simply move.",
	"Modes > Learn has 43 lesson boards, from how each piece moves to checkmate in two, and a Daily Lesson of three boards. A hint is free there and halves the board's points.",
	"Points buy boards and flat piece sets in Modes > Learn > Shop. A board shows in both views. They never buy anything that changes the game.",
	"💀 Skull mode on the first screen (or Options > Look) turns the board to neon.",
]
const TIPS := [
	"Bring out knights and bishops before the queen.",
	"Castle early: the king is safer in the corner.",
	"Before you move, look at what the enemy's last move attacks.",
	"Not sure who is who? Turn on Piece signs in Options.",
]
const STATS := ["Wins", "Losses", "Draws", "Best streak", "Captures", "Wins on Hard", "White wins", "Black wins",
	"Lessons solved", "Daily lessons"]
## STANDARDS §3b (1000 points per game): these counters get no tier badges.
## "White wins" / "Black wins" count games of two players on one phone.
const NO_TIER_BADGES := ["Captures", "Losses", "Draws", "Wins on Hard", "White wins", "Black wins", "Lessons solved", "Daily lessons"]

const ACHIEVEMENTS := [
	{"id": "first", "icon": "⚔", "title": "First Strike", "desc": "Win a fight on the board", "key": "Captures", "at": 1},
	{"id": "win1", "icon": "👑", "title": "The King Falls", "desc": "Win a game", "key": "Wins", "at": 1},
	{"id": "cap100", "icon": "🛡", "title": "Battle Hardened", "desc": "Win 100 fights", "key": "Captures", "at": 100},
	{"id": "hard1", "icon": "🏰", "title": "Warlord", "desc": "Win a game on Hard", "key": "Wins on Hard", "at": 1},
]

## Learning hook (STANDARDS §15). Checked facts only.
const FACTS := [
	"The word checkmate comes from the Persian shah mat: the king is helpless.",
	"The rook takes its name from the Persian rukh, a chariot.",
	"In early chess the queen was a counsellor who moved only one square at a time.",
]
