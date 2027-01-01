# Chess 3D: menus

Tier: **flagship** since 2026-12-31 (second work order: a complete chess game with sets; many ways to play). Base
`menu_carousel.gd`; the game's own board is the Landing's picture. Before: stock (one mode, two choices).
Built up step by step with the game (docs/claude/chess-3d.md "Where the build stands"); rows marked *(coming)* have no door yet.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing PLAY / RESUME | Play / resume | Landing, PLAY / RESUME (the saved game, else the last way played: level or 2 Players, clock) |
| Landing > NEW GAME > LEVEL | Pick the level | Landing > MODES > COMPUTER > LEVEL (three doors; a door starts the game) |
| LEVEL > YOUR ARMY (started the game) | Pick the army | LEVEL > army chip > YOUR ARMY (two doors; picks and goes back) |
| YOUR ARMY, < shield > | Pick the colour | same place (kept; the enemy's colour follows); all six at once in Options > Chess 3D |
| (new) | Two players on one phone | MODES > 2 PLAYERS (starts) |
| (new) | Clock | MODES > clock chip > CLOCK (four doors: No limit / Blitz 3+2 / Rapid 10+0 / Classic 30+0); all twelve in Options > Chess 3D > Clock |
| (new) | Offer a draw, resign | play screen, More |
| (new) | Clocks, captured pieces, move list, evaluation bar, coordinates, take-backs: on / off | Options > Chess 3D > Show |
| Landing 🏆, pause | Records, achievements, stats | same |
| Options > Chess 3D | Fights full / short, fight camera, piece signs | same |
| play screen, bottom row | Undo, hint, camera | same (Undo hides with Show > Take-backs off) |
| first play, pause ❓, Records | How to Play | same |
| Landing ← | Back to the hub | same |
| (new) | Ongoing games (six at once): open, delete | MODES > ONGOING (a list card) |
| (new) | My Games (last 50): replay on the board, paste PGN / FEN, play a pasted position | 🏆 Records > All stats > My Games |
| (new) | Replay: first, back, play / stop, on, last; copy PGN / FEN | the play screen's bottom row while a finished game is watched; result card > Replay |
| (new) | Copy PGN, copy FEN | play screen, More |
| (new) | Board view 3D / 2D; Animation Full / Fast / Off | ⚙ Options (top two rows) |
| (new) | Lessons (43 boards in 10 lessons) | MODES > LEARN > LESSONS (a list card; a lesson starts) |
| (new) | Daily Lesson (three boards) | MODES > LEARN > DAILY (starts) |
| (new) | Points shop: boards, flat piece sets | MODES > LEARN > SHOP (a card) |
| (new) | In a lesson: Hint (free), Retry, Next | the play screen's bottom row, in place of Undo / Hint / More |
| (new) | After a lesson: Next lesson, Lessons, Home | the lesson's end card |
| (new) | Skull mode (the neon board) | the Landing's 💀 badge; ⚙ Options > Look |
| (new) | Sets: use one, try one for a game, every way to get one, buy, a code from a game's own app | Landing > SETS (a card) |

## Screens

| Screen | Budget | Picture | Thread |
|---|---|---|---|
| Landing | PLAY + 2 (MODES, SETS) + 2 icons | the live board, a battle playing itself | the figures |
| MODES | 4 doors, 2 x 2, + clock chip | rook and knight / a light and a dark king / three pawns / a bishop under a star | knight |
| LEARN | 3 doors | a pawn under a star / a calendar leaf / a corner of a board with a coin | knight |
| LEVEL | 3 doors + army chip | pawn / knight + bishop / rook + queen + king | knight |
| CLOCK | 4 doors, 2 x 2 | clock faces: the red slice is the time | knight |
| YOUR ARMY | 2 arrows + 2 doors | a light king, a dark king in the picked colour | the kings |
| Records, Options, Pause | kit cards | kit | knight |

Boxes (§19f, 2026-12-31): every slide, play, pause 0; More, promotion and result cards 2 (the card and its main button).
