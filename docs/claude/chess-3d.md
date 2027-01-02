# Chess 3D (id `chess_3d`, in development)

Owner 2026-12-31: "Start making a 3d chess, that's animated, where the pieces actually attack each other. For now, just a simple player vs computer
game. Send to IN DEV category." The 2D game keeps id `chess` and is untouched. Two looks since 2027-01-01 (Classic, Skull), portrait on phones, any window on PC.

**Owner 2026-12-31, second work order: a complete chess game with swappable animated sets.** Plan, his answers and the build order:
`docs/chess_3d/AUDIT_AND_PLAN.md`; his set ideas: `docs/chess_3d/SET_IDEAS.md`. Hard rules: **the original Chess is read-only** (never
edit, move or refactor its files); everything is COPIED into Chess 3D, **nothing imported or shared between the two games**; Chess 3D
stays in the dev category until he says it passed testing; own save files and own cloud-save name. "Where the build stands" below.

**Pack v3 LIVE 2027-01-01 in the dev category** (owner: "publish to in dev category"), on master: everything below (full game, four sets,
lessons, 2D view, Skull look, first start without a stop). Packs v4 and v5 LIVE in dev the same day ("Publish v4", "Publish v5"; see "v4" and "v5" below). It still waits for his test before it leaves dev. Not hand-played,
not tried on a phone, sounds unheard.

## Files (`scripts/games/chess_3d/`)
- `_engine`: rules and computer player. Copied from Chess and Chess 3D's OWN file since 2026-12-31: a change here never goes into Chess.
  It differs in `position_key` (an en-passant square counts only when a pawn can take there) and `cpu_move` (answer carries `promo`;
  the computer takes a knight or a rook when that is better). `_signs` = Chess's drawn pieces (doors, fallen pieces, Piece signs option).
- `_match`: ONE game as data and events, no nodes: moves, notation, clocks, take-back, resign, save. Every move is a turn
  `{ply, side, uci, san, events}`; its events (`move`, `capture` with attacker and victim, `castle`, `promote`, `check`, `mate`, `draw`)
  also go out on their own signals, then `turn`, then `ended`. The screen and the views listen; nothing else tells them about a move.
- `_world`: board, camera, fights, touch. It knows squares, not rules: `show_board(board)`, `play(turn)`, `set_marks({square: Mark})`,
  signals `tapped(square)` / `settled`. **A move is a plan**: a list of [second, Callable] plus walks, one clock. `rush()` = a tap during a fight (4x),
  `finish()` = all of it now, `clear_plan()` = drop it. No tweens or awaits: add a step with `_at(t, func)`, `_walk`, `_blow`, `_sound`.
- `_figure`: one piece; `play(clip)`, the knight's horse and rider translate clips into their own. Standing figures step every `lazy`-th frame.
- `_progress`: what the player has built up (points, rating, record by colour, panels on / off, unlocked sets), merged with the account copy.
  `_hud`: the drawn rows, move line and evaluation bar. `_shelf` + `_slots` + `_archive`: kept games (see "Where the build stands").
- `_game`: the screen round a `_match` (`game`), the computer in a thread (it thinks while the figures still fight; `_token` throws away late
  answers), the Landing's battle (`SHOW`, a match of its own in the same world and SubViewport), undo = `game.take_back()`.

## Fights
`FIGHT` (attacker -> blows; the last one kills), `ANSWER` (strong defenders hit back once), `_spell` (wizard: from a distance), `_kill` (rook: falls to
pieces; the others fall and dissolve). The second a blow lands is measured by the bake tool (fastest hand) and kept in `people.res` meta "hit".
Options: Fights Full / Short, Fight camera, Piece signs.

## Figures (`games/chess_3d/sets/<id>/`, no pictures, need no import)
`tools/chess_3d_bake.gd` (runs from an empty project): parts of KayKit adventurers and Quaternius animals and skeletons, and a good deal made by code
(since v4: crowns, capes, gowns, animals' trappings, whole people). Each is one mesh, one material: the palette is in the corner
colours, their alpha says what an army recolours (KEEP / ROBE / CLOTH / METAL / GLOW; `LOOK` in `_figure`).

## Tests and pictures
- `tools/test_chess_3d.gd -- world <seed>` (random games through the match's events: figures = pieces after every move, about 35 s),
  `-- rules` (perft on the six standard positions + every draw and special move, about 40 s; `rules full` = all 20 counts, 2.5 min),
  `-- match` (events, take-back, clocks, resign, save), `-- lessons` (every lesson board), `-- flat <seed>`, `-- game` (real scene, throwaway
  APPDATA; its waits on a Timer need tens of real seconds: without a window a frame counts as 1/60 s however long it took).
- `python tools/chess_3d_copy.py` makes a small copy of the game (default `D:/code/worktrees/_chess3d/proj`) that Godot runs at once, with
  no import and no shared lock: all four tests run there (`godot --headless --audio-driver Dummy --path <copy> --script res://tools/test_chess_3d.gd -- match`).
- `python tools/look_chess_3d.py <name> "<shots>"`: board and any fight from a FEN + move at given seconds, hidden desktop. `--project <folder>` with a
  copy of the game's files runs without import and without the shared lock.

## Not built
Playing a friend or online, puzzles, own hub pictures (tile and hero are Chess's), more fight variants. Not hand-played,
not tried on a phone, sounds unheard.

## First start (measured 2026-12-31, blanca, exported PC build, Forward+)
True first start: the Landing stands still 14.9 s + 5.5 s once (shaders), then the first fight's longest stop is 1.0 s. Second start: 1.8 s. About 20 pictures a second at 1280x720 on the UHD 600. The shared kit `warm_start.gd` (not on master yet on that day) is the way to hide it.

**Fixed 2027-01-01** (owner: "Do the fix"). Measured again first, on the project itself in a window (no export), an honest
first start each time (a new `roughness_layers` value and an empty user folder): the picture stood still **15.4 s** at the
Landing and **9.0 s** more when the Landing's battle had its first fight. Now: no stop of 0.4 s or more in three runs
(Landing, a game, a fight, a win; a fourth run had one of 0.48 s at PLAY); the board appears after about 21 to 34 s, and until then the Landing is there and works,
with "Setting up the board…" and a bar where the board will stand. Menu taps during that time can answer slowly (one run:
2.3 s when the first-play card was closed, 0.7 s at PLAY): every processor core is compiling. A later start shows the
board a moment (under 1.7 s) after the Landing instead of with it.
- The world is there from the start (the Landing shows it), so the game uses the kit's `begin()` / `take()` pair (new in
  `warm_start.gd` with this fix), not `ahead()` / `first()`: `warm.begin()` before `World.new()`, `_warm_take()` at the end
  of `_ready`.
- For that **every material in the world is a ShaderMaterial** whose shader goes through `Warm.code` (`World._shader`,
  `Figure.shader`): SOLID (rim, stone, gold, chunks, the letters with `glow` 1), SOFT (sparks, dust, the spell's ball),
  SIGN (the flat signs), next to board, flame, ring and the two figure shaders. **No StandardMaterial3D, Label3D or
  Sprite3D in this world** (each brings an engine shader the first draw waits for): the rim letters are `TextMesh`es, the
  signs quads. A new one = a stop of seconds on a first start.
- `World.stand_ins()`: two hidden pawns (everyday paint and the paint of a falling figure), the twelve sign paints and one
  hidden sign, so that the shaders a fight or an option would bring are made with the rest; dropped when the board is shown.
- While it lasts: `world.held` (no `_process`, no taps, `Figure.quiet`: no figure gets a paint of its own, which would
  stop the picture until that shader is done), the game's `_process` returns, `_apply_view` leaves the view's drawing to
  the kit. The line and the bar are `draw_wait`, drawn by the `Veil` (under the menus, takes every tap) and by the
  Landing's own picture (`Carousel.Hero`, which lies over it).
- **A view that was never drawn must not be shown**: its picture is whatever lay in the graphics memory before (in the
  real project the Landing showed the hub's start picture cut into stripes; the bare copy project showed nothing, so
  only the box pictures caught it). `_veiled` hides the view and the Landing's picture of it (`Hero.pic`) from `begin()`
  on; `_unveil_soon()` lets the view draw for 0.15 s first, then shows it.
- Picture tools: `review_ready()`; the box steps begin with `until:review_ready` (`hub.py boxes` now runs leading
  `until:` steps before it shoots the Landing), `contact_sheet.gd` waits for it.
- How it was measured: `tools/first_start.gd` (new: a SceneTree script that prints every gap of 0.4 s or more between
  two frames and can call the `review_*` hooks at set seconds). **Printing is slow while shaders compile** (85 ms a line,
  and a stop of 2 s showed up wherever the first print fell): measure without extra prints.
- Not measured: an exported PC build, the mobile renderer, a phone.

## v2 (owner 2026-12-31: slimmer bishop hats, bigger board, taller king / queen / knights, pick your colour)
- Hat: `_slim_hat` in `tools/chess_3d_bake.gd` draws the brim in (re-bake, then only bishop.scn changes).
- Knight's crest (owner 2027-01-01: "the 3d pawn and 3d knight ... from above, they look very similar"): `_crest` in the bake tool puts a
  fin of horsehair on the rider's helmet, in the army's colour; the pawn's helmet stays bare. A re-bake changes a few bytes in every file:
  copy only the file that was meant to change (here rider.scn). Pictures from above: `look_chess_3d.py <name> top`.
- Sizes: `SIZE`, `HORSE_SIZE`, `SEAT` in `chess_3d_figure.gd`; `half()` = room in a fight.
- Bigger board: thinner frame, a longer lens (30 degrees) and, on a wide window, words and buttons beside the board (`_fit` / `SIDE` in `chess_3d_game.gd`) so it gets the whole height.
- Colours: `COLORS` in `chess_3d_figure.gd` (name, cloth, the enemy's colour); `paint(color, army)` dyes both armies, `sign_look` the flat signs. White keeps light armour, Black dark. Pref `color`.

## v5 (owner 2027-01-01: "now make the boards 25% bigger")
- A square is `CELL` = 1.25 wide in `chess_3d_world.gd` (was 1); the figures keep their size, so all eight sets get the room. The
  board and its frame are still built for squares of 1, under `_stage`, which is scaled by `CELL`; `spot()` and `pick()` use it too.
- On a phone the board already filled the width: there the change shows as more room and figures about a fifth smaller on the screen.
- Two fighters may now stand up to a whole `CELL` apart (`_fight`), walks are longer by the same 25%. `tools/test_chess_3d.gd -- flat`
  plays as many moves as fit in 30 s: on a busy computer it makes far fewer checks.

## v4 (owner 2027-01-01: every set redone, four new ones)
His words, in short: calmer and slower idling; "a more dramatic change in sizes" (rook 2x, bishop 1.8x, queen 2x, king 2.5x the old
heights); Royal Guard, Crypt and Ink Clan redressed after his chess-set photo; "start making some of the other sets" (soccer,
holidays, mythology, war). Eight sets now: `basic ninja crypt pirates soccer holiday myth war`.
- **Sizes are data**: in `set.json` `size` x `tall` (see ADD_A_SET.md). `tall` stretches the body only; the head keeps its own
  proportions (`_keep_head` in `_figure`). Height = size x (1.24 x tall + what is above the head bone at y 1.24).
- **Tall pieces hide small ones**, so: the start view looks down more steeply (`World.HOME_PITCH`), and a tall figure gets a soft
  see-through **window** where it stands before a smaller piece or a legal square (`_windows` / `_who_hides`, ten times a second),
  and before the two fighters during a fight (`_duel_windows`). The window is cut in the "gone" shader (`hole[2]`, screen
  positions), so it costs no shader of its own. A tap goes to what is seen in the window (`pick`); a second tap on the picked
  piece reaches the one behind it. `plain_windows = true` = none (pictures of a set).
- **Idle**: each piece's `calm` (0.45 = under half speed; animals 0.6), blended in over half a second. Figures now step every
  frame (`world.lazy` 1; was every second one, which made them jerk).
- **Variants**: a piece may have several figures (`"variants"`), one per column; they stay with their piece for the whole game.
  Guard: shield shapes and armour shades; Crypt: one without a head; soccer: numbers and faces; holiday, myth, war: what they carry.
- **Wear and tear** is painted by the figure shader from two numbers in the mesh (UV2: how worn, how much warmer or colder), so it
  needs no picture. Bishops have a colour band of their own (`robe` in `look`: soft beige / near black), trimmed in the team's.
- Castling: the rook now walks round its king along the edge of the board; it no longer jumps over someone four times a pawn's height.
- **The bake tool is five files**, each extending the one before: `chess_3d_shapes.gd` (lathes, tubes, balls, boxes, letters),
  `chess_3d_parts.gd` (library parts, crowns, capes, gowns, weapons), `chess_3d_beasts.gd` (animals), `chess_3d_folk.gd` (`_doll`: a
  whole person from code with a library head; soccer, holiday, myth, war), `chess_3d_bake.gd` (recipes `SETS`, saving).
- Not from any real club, country, army or film: no crests, badges or real names (docs/chess_3d/SET_IDEAS.md).

## Where the build stands (second work order; update after every step)
- 2027-01-01 step 12 (bug-test pass + new-game-requirements): two screen tests joined `tools/test_chess_3d.gd`.
  `-- levels <seed> [1 / 2 = one half]`: a bot taps a WHOLE game against Easy, Normal and Hard, each in the 3D and the 2D view, at every animation
  speed and with every shipped set, leaves and resumes each game once (about 12 minutes). `-- ends`: every special move and
  every way a game ends (mate, stalemate, three times the same position, 50 moves, too little to mate, both castlings for both
  armies, taking in passing, a pawn becoming each piece) tapped on the screen in 3D, 3D without animation and 2D.
  **Found and fixed by them**: after the first counted game no result card ever came again (the kit docks the card by moving its
  panel; the screen looked the title up by position: now `_dialog_box`, docs/audit/LESSONS.md 2027-01-01).
  **Also found in this pass** (all in docs/audit/LESSONS.md 2027-01-01): the SETS card crashed Godot in a square window (the
  picture's height followed its width inside the scrolling card and chased the scrollbar: the height is now worked out once;
  never `EXPAND_FIT_HEIGHT_PROPORTIONAL` there); the line under the title was cut at text size 1.4 (fitted before the hub
  shrank the screen: `_fit_lines` runs on every resize); the Daily Lesson paid its points twice (copied from Chess, which
  still does); a game that ended while the app was closed during the last move was never counted (`_count_if_over`).
  `CHESS_TEST_TRACE=1` makes the test print every check, to find where a crash comes.
  Pictures of the play screens at text size 1.4 and in Spanish come from a throwaway settings folder (APPDATA with
  `settings.json` `{"text_size": 2}` / `language.json`), steps `review_play`, `review_two`, `review_film`, `review_lesson`, `review_win`.
  From the LESSONS check: no 💡 with two players; the Daily Lesson paid its points twice (copied from Chess, which still does);
  a promotion hint names the piece; the fallen-pieces rows wait for the blow; an app closed during the last move still counts
  the game (`_count_if_over`); lesson boards count wrong tries for the kit (`level_start` / `fail`); Spanish: fights
  "Full-length" = "Completas", the long clock "Classical" = "Clásica".
  Own copies of the two hub pictures: `media/hub/game_art/chess_3d/` (the manifest still names the Chess files until an app
  release carries them). **Open** (closed 2027-01-01, see "First start"): the first start still stands still;
  text size 1.4 and Spanish not looked at on every screen; no phone, no sound check, not hand-played.
- 2027-01-01 step 11 done: three more sets, all from free (CC0) models, and the SETS card as a shop. How to add one:
  `docs/chess_3d/ADD_A_SET.md`. **Hollowmere Crypt** (`crypt`: badge `crypt_crawler/story`, or bought): skeletons of the
  Quaternius Pirate Kit on their own skeleton and clips (`crypt_anims.res`): pawn, a headless knight on foot (`leaps`), a bishop
  with a pointed hat and a staff, queen, king; the rook is the basic stone tower. **Ink Clan** (`ninja`: owns Ink Ninja, or
  bought): KayKit adventurers on the basic skeleton, so no clips of its own: hooded pawn, knight under a straw hat (on foot),
  a monk, queen, king. **Pirates** (`pirates`: bought only): captain, queen, bard, shark knight, bony deckhands with a head
  cloth in the army's colour, and a powder keg on legs as the rook (made by code on the basic skeleton: `"anims": ""`).
  Recipes are `SETS` in `tools/chess_3d_bake.gd` (`kay` / `quat` / `made`); the basic set's path there is untouched.
  **The card** (`_wardrobe`) shows ONE set per page: its picture (`preview.webp`, made by `tools/look_chess_3d.py <id> --preview`:
  the six light figures over the six dark ones), name, every way to get it, Use / Buy / Try, the code box only on a set an owned
  game opens; arrows and a swipe turn the page. Tests: `-- world <seed> <set id>` plays whole games with a set.
  Still to do when the game goes live: `"gifts": [{"game": "crypt", ...}]` on the `chess_3d` manifest entry (the banner in
  Crypt Crawler), the Play products, the server. A better crypt needs KayKit Skeletons (not in `D:/dev/3d`).
- 2027-01-01 step 10 done: who may use a set. **The rule** is in `_sets` (`entries`, `met`, `open_by`, `sku`, `in_season`): a set's
  `"unlock"` list, ANY entry opens it: `free`, `purchase` (one-time product `chess_set_<id>`), `ownsGame {game}`,
  `achievement {game, flag}`, `season {from, to}`; `"earnOnly": true` drops the purchase. No `subscriber` entry: the subscription
  opens no set, and a subscriber does not own games (owner). **The facts** are gathered by `_wardrobe` (the SETS card): `Store.owns_item`
  / `owns_game` asked with `has_method` (an app without them = nothing bought, the card says "Buy it in the Google Play version"), badges
  read from the other game's stats file (`user://stats_<game>.json` `_ach`), released = in the catalog and not in dev. `sync()` writes
  what is open into `_progress` (`sets: {id: {how, at}}`, cloud-saved): a badge's unlock stays for good; a purchase, an owned game and
  a season are asked again whenever the store answered from the server in this run (`items_fresh`), so a refund locks the set and the
  board goes back to the basic set. "Try it for one game" = one game against the computer with `trial_set` on the board; nothing is kept.
  Hub side (next app release or a core pack; docs/BILLING.md "One-time items", "Owned games"): `store.gd`, `solo.gd`, `game_info.gd`
  (a badge that opens a set shows a banner with "Open <game>" when the game's manifest entry lists it under `"gifts"`), server
  `purchase-verify` / `play-rtdn` / `owned-code` + migration `20270101000000_store_items.sql`. NOT deployed, NOT in any app yet.
  Tests: `-- sets` (the rule with made-up facts), `-- game` (the card on the real screen: try, buy, refund, badge), `tools/test_store.gd`,
  `supabase/functions/_tests/store_test.ts` (runs under Node: `node supabase/functions/_tests/node/run.mjs store_test.ts`).
- 2027-01-01 step 9 done: sets as data. `games/chess_3d/sets/<id>/set.json` + the baked figures it names; `_sets` reads them
  (`all()` = the manifests only; `kit(id)` = one set made whole; `problems(id)` = what is wrong with a folder). The old
  `models/` folder is now `sets/basic/`, and everything `_figure` and `_world` had as tables (sizes, idle clips, the horse, FIGHT,
  ANSWER, who is stone / heavy / ranged / leaps, blow times) is in its `set.json`. **A set names only what it has**: a piece it
  leaves out is the basic set's figure with the basic set's clips; a piece with its own figure and no clips of its own uses the
  basic set's clips (same skeleton); a clip its list lacks is replaced by the nearest it has (`Sets.INSTEAD`). `dark` = other
  figures for the dark army; `signature` = rounds for one piece taking another; `board` = its own squares; `sfx` = its own sound
  for any of ours (`hub.py` reads `sets/*/set.json` for sound ids too). `Figure.use(kit)` keeps only the set in use in memory;
  `world.use_set(kit)` swaps figures where they stand. Test: `-- sets` (made-up sets in user://, whole games with one).
- 2027-01-01 step 8 done: lessons, the Daily Lesson, the points shop and Skull mode. `_school` (controller, like `_shelf`) over `_lessons`
  (the 43 boards, Chess 3D's own copy; its daily seed differs from Chess's). **A lesson board is a match** started `"free"` from the
  board's position (no kings needed), so either view shows it and a capture is a fight. `_apply` hands the move to `school.move`, which
  plays it and keeps a verdict; the verdict is spoken in `school.settled()` once the view is done; a wrong move goes back after 0.9 s
  (`_restore` also trims the match's lists). On "collect" boards the turn is handed back to White after every move. While a lesson is on
  nothing is saved, counted or kept as an ongoing game (`_on_turn` / `_on_ended` leave early). Stars = `Mark.STAR` (7) in both views.
  Shop: a board look sets the 3D board's colours through the shader's `light_a/b`, `dark_a/b` (`world.set_board_look`; "wood" = the board
  as built); piece sets are the flat board's. Skull mode: `_set_skin` -> `apply_look()` (neon board in both views, colder sky).
  Test: `-- lessons` (every board as data and through a match; 9,829 checks).
- 2026-12-31 step 7 done: the second view. `_flat` (the classic flat board, with `_pieces` and the pictures `games/chess_3d/pieces.png`,
  `grain.png`: Chess 3D's own copies) answers to the same calls as `_world`; the screen talks to `stage`, which is the flat board when
  Options > Board view is 2D and the world otherwise (always the world under the Landing). The flat board keeps its own copy of the
  position and changes it only from a move's events (`flat <seed>` test: whole random games). While it is up the 3D picture is not made
  (`_apply_view`). Options > Animation: Full, Fast (`pace` 2.5 on both views), Off (`plain`: the move is made and everything stands at
  its end a frame later; one knock of wood instead of the fight's sounds). Not chosen = Off when the hub's Reduce motion is on.
- 2026-12-31 step 6 done: `_shelf` (the kit cards for Ongoing Games and My Games, paste PGN / FEN) over `_slots` (six games at once;
  `slot_id` = the one on the board; a new game from the menus keeps the old one, Restart replaces it, an ended game frees its slot and
  RESUME points at the most recent one left) and `_archive` (50 finished games). "The film" (`film` in `_game`): a finished game played
  again on the same board by the same match and view, fights and all; nothing is counted or saved while it runs. Copy PGN / FEN under More.
  Found on the way: the engine copy's `parse_pgn` loaded Chess's engine file (the one link between the two games); it now loads its own,
  and the `rules` test reads a PGN back.
- 2026-12-31 steps 4 + 5 of the plan done (gap list, first half): `_progress` (points, rating, record by colour, unlocked sets; merged with
  the account copy under the cloud name `chess_3d`), two players on one phone, twelve clocks (`CLOCK_PRESETS`; the time runs only while
  nothing moves on the board), resign and draw offer (play screen > More), `_hud` (each army's row with clock, fallen pieces and lead;
  move line; evaluation bar), Options > Show, board letters on / off. Menus: MODES, LEVEL + army chip, CLOCK.
  `_styles`, `_slots`, `_archive` are copied in and not used yet.
- 2026-12-31 step 1 done: own engine test (93 checks with `rules full`), two rule fixes in the copy, `_match` with events, the screen and the
  3D view run on it. Next: gap list (cloud save, two players, clocks, resign / draw, panels, six games at once, archive + replay + PGN / FEN),
  the flat view + View / Animation speed options, lessons + points shop + Skull look, sets as data, unlocks + shop, three extra sets.

