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
| ARMY (was YOUR ARMY until 2027-01-01: two words fitted beside the arrow came out under 8% of the height) | 2 arrows + 2 doors | a light king, a dark king in the picked colour | the kings |
| SETS (card) | one set per page: 2 drawn arrows (and a swipe) + up to 2 actions (Use, or Buy + Try it for one game) + a code box where an owned game opens the set | the set's six figures, its light army over its dark one (`preview.webp`) | the figures |
| Records, Options, Pause | kit cards | kit | knight |

Boxes (§19f, 2027-01-01): every slide, play, pause and the SETS card (a set in use, a locked set) 0; More, promotion and result cards 2 (the card and its main button).

Independent review (menu-redesign §7a, pictures only), 2027-01-01. Round 1: 10 of 14 screens passed. Round 2, on the four that
failed: LEVEL passes (three doors + the army chip = four; one decision is made here), the SETS card passes ("Locked. Ways to
get it:" over the ways, drawn arrows; sideways the arrows stand beside the picture and the buttons under it). Two blockers are
left for the owner to decide, nothing was changed for them:
- MODES: the clock chip is a fifth thing to tap beside the four doors (budget: four). It could live only in Options > Clock.
- ARMY: two decisions on one slide (the army's colour with < >, and WHITE / BLACK). The colour is also in Options > Your color.
Nits from both rounds: the trophy and gear on the Landing are small at text 1.0; the chips on MODES and LEVEL show no sign that
they can be tapped; labels stand far under their pictures at text 1.4; on the SETS card "Try it for one game" reads as plain
text, the check mark shows twice on the set in use, and the picture is smaller on a page with more text.
