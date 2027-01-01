# Chess 3D: audit and plan (2026-12-31)

Owner's work order 2026-12-31: build Chess 3D (id `chess_3d`) into a complete chess game with swappable animated sets, by copying what
the original Chess (id `chess`) does well. Basic set free, other sets paid or unlockable. **No code until the owner says OK to this plan.**

Hard rules (owner): the original Chess is read-only and stays live as it is; everything is COPIED into Chess 3D, nothing imported or
shared; Chess 3D stays in the dev category until the owner says it passed testing; own save keys and own cloud-save name.

Open decisions are marked **D1-D7** and listed once in section 8.

---

## 1. Audit: the original Chess (read only, pack v31 live)

**Files.** `scripts/games/chess/`, 13 own scripts + 3 kit copies (`home_kit.gd`, `menu_carousel.gd`, `sound_lib.gd`):

| File | Size | What |
|---|---|---|
| `chess_engine.gd` | 39 KB | rules, computer player, FEN / SAN / UCI / PGN. `RefCounted`, no drawing code |
| `chess_game.gd` | 128 KB | the whole game screen: every mode, clocks, save, shop, archive, replay, online |
| `chess_board_view.gd` + `chess_pieces.gd` + `chess_styles.gd` | 14 + 9 + 4 KB | the flat board, drawn pieces, 8 board looks, 6 piece colour sets |
| `chess_lessons.gd`, `chess_progress.gd` | 18 + 8 KB | lessons; points, owned looks, rating, panel switches |
| `chess_slots.gd`, `chess_archive.gd` | 2 + 1 KB | 6 games at once; the last 50 finished games |
| `chess_puzzle_bank.gd` | 6 KB | puzzles (out of scope) |
| `chess_carousel.gd`, `chess_help.gd`, `chess_i18n.gd` | 20 + 6 + 46 KB | menus, How to Play + stats + badges, Spanish |

Assets `games/chess/`: `landing_bg.jpg` (owner art), `pieces.png`, `grain.png`, `puzzles.json` (366 KB).
Tests: `tools/test_chess_game.gd` (27 checks), `_phase_a` (33), `_slots` (14), `_lessons`, `_puzzles`, `_daily`, `_perks`. No perft test.

**Rules coverage** (checked 2026-12-31 on a scratch copy of the engine: 20 perft counts on the 6 standard positions, up to 197,281
positions, all equal to the published numbers; 14 more checks on the draw rules; 0 failures):

| Rule | State | Note |
|---|---|---|
| Castling | correct | both sides; not out of, through or into check; rights lost when king or rook moves or the rook is taken |
| En passant | correct | including the pinned-pawn cases (perft position 3) |
| Promotion choice | correct | queen, rook, bishop or knight for the player. The computer always takes a queen |
| Stalemate | correct | |
| Threefold repetition | correct, automatic | ends the game at the third time (no claim). The position key counts an en-passant square after every double step, even when no pawn can take: in rare cases the draw comes one repeat late |
| 50-move rule | correct, automatic | at 100 half-moves (no claim) |
| Insufficient material | correct | K v K, K + one minor, K + two knights, bishops all on one colour. Also ends K+N v K+N as a draw (mate there needs the loser's help): the usual app convention |
| Out of time | in the game, not the rules core | `flag_fall`: a loss, or a draw when the other side has no mating material |
| Resign, agreed draw | yes | `resign`, `agree_draw` |

**Computer player.** Alpha-beta search with iterative deepening, capture-only search at the leaves, move ordering, in a thread.
Easy / Medium / Hard = depth 1 / 3 / 5, time limit 0.4 / 0.7 / 1.6 s, random-move chance 35% / 5% / 0%. No opening book, no memory of
positions. About 3,100 positions a second on this PC. The search does not see repetition or the 50-move rule. In the original the
computer always plays Black.

**Save / undo.** Game in progress: `user://chess_save.json` (whole position + move lists + clocks). Six games at once:
`user://chess_slots.json`. Finished games: `user://chess_games.json` (50). Progress: `user://chess_progress.json`.
Take-back replays the move list (vs computer: your move and the answer); a game with a take-back earns no rating or points.

**Modes and features.** vs computer (3 levels), two players on one phone, online, daily games with friends, lessons, daily lesson,
puzzles; clocks (12 presets with increment); drag or tap to move; flip board; resign; draw offer; move list; evaluation bar; captured
pieces with the material lead; coordinates; My Games archive with a move-by-move replay; copy PGN / FEN, start from a pasted PGN / FEN;
rating against the computer.

**Hub integrations.**

| System | Original Chess |
|---|---|
| Landing / menus | kit carousel, flagship tier, owner picture |
| Shared Options | yes: panels on / off, look, clock |
| Records | leaderboard "Wins", 6 badges, 14 stats |
| Helps | 💡 Hint from the kit counter (the computer plays your move) |
| Sfx / sound library | yes (`Sfx` autoload, `sound_lib.gd`: wood, coins, book) |
| Music | yes (shared `Music` autoload) |
| Cloud save | yes: name `chess`, file `chess_progress.json` |
| Shop | a points shop, no money: 8 boards + 6 piece colour sets bought with points earned in lessons and wins; a subscriber may use all |
| Shared pad | not used (tap and drag; a gamepad gets the hub's pointer) |
| Skull look | yes (Voodoo board and pieces) |
| Online / friends | yes (out of scope for Chess 3D) |

---

## 2. Audit: Chess 3D (dev category, pack v2 live 2026-12-31)

**Files.** `scripts/games/chess_3d/`, 8 own scripts (147 KB) + the same 3 kit copies:
`_engine` (39 KB), `_game` (28 KB), `_world` (35 KB: board, camera, fights, touch), `_figure` (9 KB), `_signs` (7 KB),
`_carousel`, `_help`, `_i18n`. Models `games/chess_3d/models/`: 7 `.scn` + 2 `.res` = 1.43 MB, no pictures.
Tools: `tools/chess_3d_bake.gd`, `tools/test_chess_3d.gd` (`world`, `rules`, `game`), `tools/look_chess_3d.py`.

**Rules and computer.** `chess_3d_engine.gd` is the original's engine word for word (3 comment lines added), so the table above holds
for it unchanged. Step 1 of the build order ("copy engine + AI") is therefore already done; what is missing is a test of its own.
Today `test_chess_3d.gd -- rules` only checks that the two files are identical, which ties the two games together: see 4.1.

**What it has.** vs computer only, 3 levels, play either army, 6 cloth colours, promotion choice, undo (free, any number), 💡 Hint
(a good move glows), save and resume (`user://chess_3d_save.json` = the move list, replayed on load; prefs in
`user://chess_3d_prefs.json`), fallen pieces strip, three cameras + free turn and zoom, the Landing plays a battle by itself.
Both save files and the stats file (`stats_chess_3d`) are separate from the original's already.

**Renderer / library.** Godot 4.7.2, real 3D in one `SubViewport` with its own world. Phones: Godot's Mobile renderer (Vulkan);
PC build: Forward+. FXAA, no MSAA. One sun with a shadow, 4 brazier lamps + 1 spell lamp, custom shaders for the board, flames,
rings and the figures, small particle bursts. Board and stage are built in code inside `_world`.

**Model format.** Baked Godot scenes, not `.glb`: `tools/chess_3d_bake.gd` reads `.glb` from `D:/dev/3d` (KayKit Adventurers 2.0,
KayKit Character Animations 1.1, Quaternius horse; all CC0, credited) and writes one skinned mesh + one material per figure with no
pictures (the colours sit in the mesh; a marker says what an army recolours), plus ONE shared animation file (`people.res`, 27
clips on KayKit's medium skeleton) and the horse's. The rook is built block by block on the same skeleton.

**How animations are triggered.** `_game` hands the engine's move record (from, to, piece, captured piece and square, castle, en
passant, promotion, plus check and game over) to `world.play_move(record)`. The world turns it into a timed plan: walk, then a fight
chosen by the attacker's type (table `FIGHT`), one hit back by a strong defender (`ANSWER`), the bishop casts a spell from a
distance, the rook falls to pieces, castling hop, promotion, the checked king flinches, the beaten king falls. A tap runs it at 4x.
Each figure's clips advance by hand; standing figures move every 3rd frame. The fight tables are code today, keyed by piece type.

**Performance on low-end Android: not measured, never run on a phone.** Measured only on the owner's PC (Intel UHD 600, exported
build): about 20 pictures a second at 1280x720; the very first start stands still 14.9 s + 5.5 s while shaders are built, later
starts 1.8 s. Risks on a weak phone: 32 skinned figures (36 meshes with the four horses) each drawn twice (picture + shadow), the sun's
shadow, 5 lamps, a shader on every pixel of the board, no quality levels. The shared `warm_start.gd` (built 2026-12-31 for five
other games) is the way to hide the first-start stop.

**Hub integrations.**

| System | Chess 3D |
|---|---|
| Landing / menus | kit carousel, stock tier; tile and hero are the original's pictures |
| Shared Options | yes: colour, fights Full / Short, fight camera, piece signs |
| Records | leaderboard "Wins", 4 badges, 6 stats |
| Helps | 💡 Hint from the kit counter |
| Sfx / sound library / Music | yes / yes / yes (`calm`) |
| Cloud save | **no** |
| Shop | **no** |
| Shared pad | not used (hub pointer) |
| Skull look | **no** (`"skull": false`) |

---

## 3. Gap list: what the original has and Chess 3D lacks

In scope (build order step 2, one at a time, each copied, never shared):

| # | Feature | Size | Note |
|---|---|---|---|
| G1 | Cloud save under its own name `chess_3d` | small | also carries the unlocked sets (section 5) |
| G2 | Two players on one phone | small | the 3D camera turns to the side to move, or stays (option) |
| G3 | Clocks: 12 presets, increment, out of time (loss, or draw without mating material) | medium | |
| G4 | Resign and draw offer | small | |
| G5 | Move list, captured pieces with the material lead, evaluation bar, coordinates switch | medium | as Options panels, like the original |
| G6 | Six games at once (Ongoing Games) | medium | |
| G7 | My Games: archive of 50, move-by-move replay, copy PGN / FEN, start from a pasted PGN / FEN | medium | replay runs in both views |
| G8 | Flat 2D board with drag to move and flip | medium | this IS the "2D classic" view of section 4.2 |
| G9 | Take-backs switch in Options | small | undo itself exists |
| G10 | Stats: wins as White / Black | small | |
| G11 | Lessons, Daily Lesson, points, the points shop for boards | large | **D4**: in or out? |
| G12 | Skull look | medium | **D4**: the original has it; Chess 3D was started with one look |
| G13 | Own tile, hero and Landing pictures | owner art | uses the original's today |

Out of scope by the work order: online play, daily games with friends, rating, opening book, puzzles.
Chess 3D already has things the original lacks: play either army, hint as a glow instead of a played move.

---

## 4. Plan: engine and views

### 4.1 Engine
- The engine file stays as copied. It has no drawing code today and gets none.
- New `chess_3d_match.gd` (no nodes, no drawing): owns the engine, the move list, clocks, take-back, save data. It emits the events
  both views listen to: `moved`, `captured(attacker, victim)`, `checked`, `castled`, `promoted`, `mated`, `drawn(reason)`. Each carries
  the engine's move record, so a view needs nothing else.
- **The "two files must be identical" test goes.** It makes a change in the original fail Chess 3D's tests, which the hard rule
  forbids. It is replaced by a test that proves the rules on their own: `tools/test_chess_3d.gd -- perft` with the 6 standard
  positions (the 20 counts run on 2026-12-31) + the draw, promotion and mate positions. From then on the two engines may differ.
  Cost: a later rule fix in the original is no longer flagged for Chess 3D automatically.
- Small fixes inside Chess 3D's copy only, each with a test: the computer may underpromote when it is the only winning move; the
  repetition key ignores an en-passant square no pawn can use.

### 4.2 Two views on the same events
- **3D animated**: today's `_world`, fed by events instead of a direct call.
- **2D classic**: a copy of the original's `chess_board_view.gd` + `chess_pieces.gd` (+ `grain.png`, `pieces.png`, about 430 KB).
- Both offer the same few calls (`show_board`, `play(event)`, `set_marks`, `finish`; signals `tapped`, `settled`), so the game code
  does not know which one is up. Switch: **⚙ Options > View: 3D / 2D** (shared Options menu), kept in the prefs; it can change in
  the middle of a game.
- **Animation speed** in Options from the first build: **Full** (today's whole fight) / **Fast** (only the last blow, twice as
  fast) / **Off** (the piece walks over and the victim is gone: no fight, no camera move). It replaces today's "Fights Full / Short".
  First start: Off when the hub's "Reduce motion" setting is on.
- Never gated: rules, computer levels, undo, both views, the speed setting.

---

## 5. Plan: sets

### 5.1 What a set is
A folder of data, no code: `games/chess_3d/sets/<id>/`

```
manifest.json   id, name (EN + ES), preview picture, unlock [...], earnOnly, linked game,
                per piece: model, size, idle clip, attack = [[clip, effect], ...], answer clip,
                death = fall | crumble | <clip>, ranged (spell from a distance), mount (knight),
                signature kills {"queen>king": [...]} (optional), sounds (names from the sound library),
                board: square colours, frame, lamps, backdrop colours
preview.webp
pawn / knight / bishop / rook / queen / king   (models)
anims           (the set's clips)
```

- The fight tables move out of `_world` into the basic set's manifest. Anything a set leaves out falls back to the basic set:
  a missing attack, death, idle or sound never breaks a game.
- **D3, model format.** The work order says `.glb`. Recommended instead: the `.glb` files stay the SOURCE (in `D:/dev/3d` or the
  set's folder), and a general bake tool (today's `chess_3d_bake.gd`, driven by the manifest instead of fixed lists) writes what the
  pack carries: one mesh + one material per figure and one clip file. Why: a phone draws 32 figures; a raw `.glb` character is
  several meshes, materials and pictures (2-5 MB a set against 1.4 MB, several times the draw work), and Godot cannot read a `.glb`
  out of a pack without its import step. A set stays "drop in files + write a manifest + run one tool"; still no code per set.
- **Sounds**: the standing rule says recorded sounds come from the shared sound library. A set names library sounds in its manifest;
  it carries its own files only when the library has nothing fitting (then they are added to the library, credited).
- **Lazy loading**: all sets travel in the one `chess_3d` pack (the hub knows one pack per game; a download per set would need an
  app change). Only the active set's models and clips are loaded; switching frees the old one. A set costs about 1.5 MB of pack.
  If the pack passes about 15 MB, sets move to their own downloads (app change, later).
- IP: only our own games or generic themes. Every model: `media/CREDITS.json` + licence proof; CC BY models keep their credit line
  on the set card; packs marked "Repo = no" in the model library never go in.

### 5.2 Unlocks
`unlock` is a list; a set is open when ANY entry is true. `chess_3d_sets.gd` (pure logic, tested without the hub) answers
"open or not, and through which entry" from four facts:

| Entry | Fact it needs | Exists today? |
|---|---|---|
| `free` | nothing | yes |
| `subscriber` | `HomeKit.full_access()` | yes |
| `achievement` (game, flag) | the flag is on the player's account | partly: see 5.4 |
| `purchase` (sku `chess_set_<id>`) | an entitlement for that product | **no**: see 5.5 |
| `ownsGame` (game) | a verified full-version purchase of that game | **no**: see 5.3 |

- Only sets based on our own games get `ownsGame` or `achievement`. Generic sets are purchase-only.
- An earnable set keeps its `purchase` entry unless the manifest says `earnOnly: true`.
- What is open is written into Chess 3D's own cloud save (name `chess_3d`; two devices merge by union), each with its source.
  `achievement` and `free` stay for good. `purchase` and `ownsGame` are asked again from the server whenever the phone is online:
  a refund closes the set again; offline, the last answer holds.

### 5.3 `ownsGame`: how a paid game tells the hub (**D1**)
Today nothing does. A full-version purchase in a standalone app lives on that phone and in Google's record; our server does not
store it, and the only existing link runs the other way (a hub subscriber gets the standalone in full). There is no hub bridge.

| Route | How | For | Against |
|---|---|---|---|
| **A. Shared account, checked by our server (recommended)** | Signed in with the hub account, the standalone sends its Play purchase to our `purchase-verify` function, which asks Google and writes the row the hub already reads (`store_entitlements`). Google's refund notice sets it to "revoked" | Cannot be faked; a refund closes it with no app running; survives uninstalling; no extra cloud-save step; same table and read path as the subscription | Server work (the function handles one app today; one database rule changes); each standalone needs an update and its Play notices pointed at our server; the player must sign in to the same account in both apps |
| B. Shared cloud-save flag | The standalone writes "full version bought" into a cloud-save key the hub reads | No server work; quickest | Written by the app, so it can be faked; a refund is only seen when that app runs again; same sign-in need |
| C. Hub bridge on the phone | The hub asks the installed game directly | No sign-in | Native Android code in every app; works only while both are installed on one phone; cannot see a refund; still needs A or B to survive an uninstall |

Faster: B (about half a day, guessed from the size of the code it touches) against A (about two days plus the owner's deploy and a
new build of each standalone). Recommended all the same: A, because it is the only one where "owned" means a purchase Google
confirms and where a refund re-locks by itself. The set card says "Sign in to both with the same account" when the fact is missing.

### 5.4 `achievement`: a free hub game opens a set
- The game reports the flag through the hub's existing badge system (`Achievements.report_challenge(game, flag)`): it is kept on the
  phone and, signed in, on the player's account on the server, and comes back on a new phone. Chess 3D reads it from there and then
  writes the unlock into its own cloud save. Nothing new on the server.
- Limit to know: badges are reported by the app (they can be faked by someone who edits files; acceptable for a look earned by
  play), and one earned signed out reaches the account at the next sign-in.
- Toast in the awarding game: "You unlocked the <Set> chess set" with a button **Open chess**. The kit has text-only toasts today;
  the button and the "open another game" step are new kit pieces (the hub already has the route: the same one the promo card uses).
  They reach a game with its next pack (`tools/kit_rollout.json`), no sweep.
- Progress on the set card ("Level 41 of 72") only where the game already counts it.

### 5.5 `purchase`: money for a set (**D2**)
- The hub sells one thing today, the subscription. A one-time product is new everywhere: the shared store code (a public "buy item",
  its price, "owned?"), a kit call for games, the server (`purchase-verify` accepts only the subscription; the entitlements table
  allows two kinds), `hub.py` product list and lint, `docs/BILLING.md`, and the products in Play Console (owner).
- Store code is hub-side: it ships with the next app release or a core pack (both need the owner's go). Server changes: written as
  files for the owner to run, as always.
- Until then Chess 3D is built and tested with the existing test switch (`HUB_STORE=1 HUB_FAKE_BILLING=1`).
- Buying works only in the Google Play build. On PC, the web / iPhone build and the sideloaded APK the card says
  "Buy in the Google Play version"; a set bought there is open everywhere the player signs in.
- **This changes a standard.** CLAUDE.md and `docs/BILLING.md` say "two tiers, no single-game sale", and the money model of
  2026-12-23 says "vanity items free for subscribers". Paid sets are a third kind of sale, and a set is a vanity item. Needed from
  the owner: OK to add one-time `chess_set_<id>` products; whether subscribers get every set (`subscriber` entry on all, as the
  money model says) or must buy them (then the money model's vanity line changes); the price. `docs/STANDARDS.md` and
  `docs/BILLING.md` are updated in the same commit as the decision.

### 5.6 Shop (set picker)
One card per set: live preview (the set's king and a knight on its board), name, and every way to get it, one line each:
price · "Free if you own <Game>" · "Beat <Game> to unlock" (+ progress where the game has it) · "Included in your subscription".
- Already qualifies: shown open, price crossed out, the line that opened it marked.
- Linked game not released: "<Game>, coming soon" instead of the "free with" line.
- Locked: **Try this set for one game** (one game against the computer in that set, then back to the player's own).
- Box budget and carousel rules as in the `menu-redesign` skill; EN + ES.

---

## 6. Which hub games can be "beaten"

Survey of all **164** games in `manifest.json` (2026-12-31): **40** have a real end (a last level, a story ending, a final
ladder step), **124** are endless or match-based (28 with a character of their own + 96 generic card, dice, board, word, party and
score games). No game writes a "finished" flag that another game reads today; the nearest thing is a badge, which already travels
with the player's account (5.4).

**6.1 End state, and the code already marks it with a badge** (usable as an `achievement` entry as they are)

| id | Game | Tier | End | Badge |
|---|---|---|---|---|
| `crypt_crawler` | Crypt Crawler | free | 4-chapter story | `story` |
| `red_mist` | Red Mist | free | 30 contracts | `every_valley` |
| `techwars` | Rust Pilot | free | 75 missions | `free_world` |
| `sniper_shot` | Deadly Divas | free | ladder of 12 rivals | `top` |
| `ancient_assassins` | Amazonia | free | 8 contracts | `all_contracts` |
| `tank_clash` | Tank Clash | free | 8 contracts | `all_contracts` |
| `hover_duel` | Thrust | free | 12 battles | `all_lands` |
| `last_shift`, `last_shift2` | Last Shift, Last Shift 3D (dev) | free | escape by one of 3 exits | `front_door` / `back_door` / `fire_drill` / `three_ways` |
| `wolf_pack` | Stonewater (dev) | standalone | 25 missions | `whole_tale` |
| `runner2`, `the_runner` | The Runner (dev), The Runner 2D (dev) | standalone / none | story endings | `ending` |
| `sky_archers` | Archery Clash 2D | free | 20 levels | `lvl20` |
| `bridge_master`, `knot_untie`, `maze_trail`, `tilt_maze`, `maze_paint`, `bolt_towers`, `arrow_cube`, `arrow_pop`, `block_escape`, `bug_chain` | level puzzles | free | last level (30 to 500) | one "all levels" badge each |

**6.2 End state, but no flag for it yet** (a new badge is needed; the place in the code is known)

| id | Game | Tier | End | Today |
|---|---|---|---|---|
| `ink_ninja` | Ink Ninja | standalone | 24 stages, last boss | badge `stage10` fires on REACHING stage 24, also on a loss |
| `geometry_wars` | Neon Blast | standalone | 72 levels | stars counted, no "all cleared" |
| `death` | DEATH | standalone | 23 missions | badge `m15` stops at 15 |
| `sniper_hold` | The Hunt | free | 7 regions x 5 goals | `world` = all regions open, not all goals |
| `moon_lander` | Moon Lander | free | 64 missions (RELOADED) | none |
| `city_defense` | City Defense | free | 12 missions (Reloaded) | stat only |
| `pipe_flow`, `water_flow`, `lot_escape`, `arrows`, `rectangles`, `digit_danger`, `paint_numbers`, `word_wheel` | Wire Up, Water Flow, Lot Escape, Arrows, Gridmaster, Digit Danger, Paint by Numbers, Word Wheel | free | last level or full gallery | badges stop short of the end |
| `turned`, `turned2`, `hesperia` | TURNED 2D, Turned, Hesperia (all dev) | none | story (unfinished or unverified) | none |

**6.3 Endless, with a character of their own: they need a milestone instead**

| id | Game | Tier | Natural milestone | Exists? |
|---|---|---|---|---|
| `road_rage`, `throttle`, `wave_kings`, `mini_racers` | Road Rage, Throttle, Wave King, Mini Racers | standalone / free | a podium in every cup (13 / 10 / 6 / 7) | counted, no badge |
| `evolution` | Evolution | standalone | all five bosses in one run | badge `boss5` |
| `creation` | Creation | standalone | 600 discoveries | badge `goal7` |
| `voodoo_iq` | IQ Test | standalone | a genius medal | `genius_*` |
| `hue_hunt` | Camera Hunter | standalone | 100 colours found | badge `found100` |
| `trace_it`, `beached2`, `wilson` | Trace It, Beached, Beached 2D | standalone / dev | none fits (Beached: "he never escapes") | stats only |
| `sky_raider`, `ball_run`, `bouncy_ball`, `tower_drop`, `color_sort`, `video_poker`, `guess_person`, `chess` | Sky Strike, Ball Run, Ball Climb, Ball Drop, Color Sort, Poker, Guess the Person, Chess | free | stage 8 / 1 km / level 10 / level 10 / 150 levels / career ladder / 10 Hard wins / 43 lessons | a badge each |
| `star_runner`, `sky_hop`, `barrel_climb`, `box_pusher`, `archery`, `mini_golf`, `mini_golf_3d`, `cannon_duel` | | free | none ready | stats at most |

The other 96 are generic and get no themed set. Not verified in code: the level totals of Digit Danger, Word Wheel, Paint by Numbers,
Color Sort, Box Pusher and the Poker ladder; whether Hesperia has an ending.

**6.4 Three candidates for the first extra set (D6)**

| | Set | Unlock | Models | Work | What it proves |
|---|---|---|---|---|---|
| 1 | **Pirates** (generic) | `purchase` only | Quaternius Pirate Kit, CC0, in the library: Captain Barbarossa, Anne, Henry, Mako, Sharky, two skeletons; each has Idle, Walk, Run, Sword, Punch, HitReact, Death | largest, about 3-4 days: other skeletons than today's, so the bake tool must handle any rig; a rook and a ship-deck board to build | a set with its OWN clips, and fewer of them (2 attacks, 1 death): the fallbacks. Real buying waits for D2 |
| 2 | **Ink Ninja clan** | `ownsGame: ink_ninja` (+ `purchase`) | KayKit Rogue, Hooded Rogue, Barbarian, Mage re-dressed in ink black, white and red with katanas; CC0, in the library, SAME skeleton as the basic set, so all 27 clips work | about 1.5 days for the set; plus D1 (about 2 days, a server deploy and Ink Ninja build 4) before "free if you own it" can be tested | the `ownsGame` route end to end. Ink Ninja is the standalone closest to Play. Alternative tie: DEATH's own skeleton model as a "Bone Crew" (DEATH has no Play app yet, so it would show "coming soon") |
| 3 | **Hollowmere crypt** (undead) | `achievement: crypt_crawler / story` (+ `purchase`) | best: KayKit Skeletons (free, CC0, same skeleton as the basic set; **not in `D:/dev/3d` yet**, one download). From the library only: Quaternius skeleton + graveyard kit, about a day more | smallest, about 1-1.5 days, plus the toast with a button in Crypt Crawler's next pack | earn-by-play end to end with nothing new on the server, no store code and no app release: the only one that can be tested fully right away |

Fastest to a working, fully tested proof: **3**. Most complete test of the set format: **1**. Recommended order: 3 first, then 2
once D1 is in, then 1 once buying works. Day figures are guesses from the size of today's bake tool and figure code.

---

## 7. Build order

1. **Engine test.** Perft + known positions in `tools/test_chess_3d.gd`; the identity test removed; `chess_3d_match.gd` with events.
2. **Gap list** G1-G10 one at a time (G11-G12 by D4), each with its test, `hub.py check chess_3d` + `hub.py test chess_3d`, commit.
3. **Both views** on the events with the free basic set; View and Animation speed in Options.
4. **Sets**: manifest, loader, fight tables as data, fallbacks, picker, unlock logic, shop cards, try-for-one-game, cloud save of unlocks.
5. **One extra set** as proof (owner picks from section 6's three candidates).
6. `docs/chess_3d/ADD_A_SET.md`: how to add a set.
7. **Bug-test pass**: full games against every level in both views, every special move, every draw type, save / resume, speed
   settings, a phone (owner's A52 through the debug test app; first-start time and pictures a second measured). Report.
8. `new-game-requirements` run. Not published; the owner is told it is ready.

PC test builds are named `pc-test/chess_3d-v<pack>-test<n>` and carry a visible version number. Nothing is published to the public
list; the game stays in the dev category throughout.

What does not wait for the owner: steps 1-4 with test billing. What waits: D1 and D2 (server + store code + Play products) before a
real purchase or `ownsGame` can be tested; D6 before step 5.

---

## 8. Decisions for the owner

**Owner 2026-12-31: "yes, start on building it all"**, with a list of set ideas (`docs/chess_3d/SET_IDEAS.md`), then his answers:

| # | Decision | Owner's answer 2026-12-31 |
|---|---|---|
| D1 | `ownsGame` route | **A**, checked by our server ("go with ur suggestion"). He asked whether a one-time code is feasible: yes, as a code OUR SERVER issues after it has checked the purchase with Google (typed into the hub once; for players who do not sign in inside the paid game). A code the app makes by itself is not used: it can be copied, one code would open the set for everyone, and a refund could not re-lock it. Both ways are built: same account, or the code |
| D2 | One-time `chess_set_<id>` products | Yes. **Subscribers do NOT get all sets.** So no `subscriber` entry on sets, and the money model's "vanity items free for subscribers" does not cover chess sets: `docs/STANDARDS.md` + `docs/BILLING.md` are changed in the commit that adds the products. Price: still open |
| D3 | Baked models from `.glb` sources | Yes ("sure") |
| D4 | Lessons, Daily Lesson, points shop for boards; Skull look | **Yes, copy them. Yes, Skull look** |
| D5 | Does a subscriber count as owning a game | No |
| D6 | First extra set | **All three**: Hollowmere crypt, Ink Ninja clan, Pirates |
| D7 | Own tile, hero, Landing pictures | "Copy the ones we are using now, for now": Chess 3D gets its own copies of the pictures it shows today |

Still open: the price of a set; for holiday sets, whether the set is free to play in its season or only on sale then (SET_IDEAS.md).
The server and store work for D1 and D2 is written as files for the owner to deploy (no access to the live database from here) and
ships with an app release or core pack, each on his go.

The table below is the list as it was put to him.

| # | Decision | Recommended |
|---|---|---|
| D1 | `ownsGame` route: A server-checked / B cloud flag / C phone bridge (5.3) | A |
| D2 | One-time `chess_set_<id>` products in the hub: OK? Do subscribers get all sets? Price? (5.5) | yes; subscribers get all (matches the money model); price open |
| D3 | Sets carry baked models made from `.glb` sources, not raw `.glb` (5.1) | baked |
| D4 | Copy Lessons + Daily Lesson + points shop for boards (G11)? Skull look (G12)? | lessons later, after the sets; no Skull look |
| D5 | Does a hub subscriber count as "owns <Game>" for a set tied to a standalone? | no: `subscriber` is its own entry |
| D6 | Which extra set is built first (section 6) | see there |
| D7 | Own tile, hero and Landing pictures for Chess 3D (owner art) | before it leaves dev |
