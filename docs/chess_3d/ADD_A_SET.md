# Chess 3D: how to add a set

A set is a folder of data: `games/chess_3d/sets/<id>/`. No game code changes. The game finds the folder by itself,
shows it on the SETS card, and loads its figures only while it is the set on the board.

## 1. The folder
```
games/chess_3d/sets/<id>/
  set.json            the set: name, how it is unlocked, its pieces, fights, colours, board
  pawn.scn ...        one baked figure per piece the set brings (any file names; set.json names them)
  <id>_anims.res      its clips, ONLY if its figures have a skeleton of their own
  preview.webp        its picture on the SETS card (made by a tool, §3)
```
The folder name is the id (lower-case letters, digits, `_`). A folder whose `set.json` says another id is skipped.

**A set names only what it has.** Everything else comes from the basic set (`sets/basic/`):
- a piece it leaves out is the basic figure, in the set's colours;
- a figure on the basic skeleton (KayKit Rig_Medium) needs no clips: it uses the basic set's;
- a clip its own list lacks is replaced by the nearest it has (`chess_3d_sets.gd` `INSTEAD`: no "stab" plays "slash"...).
  The least a figure needs: `idle`, `walk`, `death` (or something `INSTEAD` can play for them).

## 2. set.json
```json
{
  "id": "pirates",
  "name": "Pirates", "name_es": "Piratas",
  "about": "One line for the card.", "about_es": "La misma línea.",
  "order": 30,
  "unlock": [{"type": "purchase"}],
  "recolour": true,
  "anims": "pirates_anims",
  "pieces": {
    "pawn":   {"model": "pawn", "size": 0.53, "room": 0.36, "height": 0.80},
    "knight": {"model": "knight", "size": 0.62, "room": 0.42, "height": 1.0, "leaps": true},
    "bishop": {"model": "bishop", "size": 0.66, "room": 0.40, "height": 1.05, "ranged": true}
  },
  "dark": {"pieces": {"pawn": {"model": "pawn_dark"}}},
  "look": {"light": {"cloth": "2f6fe0", "metal": "e3d8bd", "deep": "6f6654", "edge": "ffd98a"},
           "dark":  {"cloth": "b3202c", "metal": "4a4a5c", "deep": "15131d", "edge": "ff5a3c"}},
  "fight": {"pawn": [["punch", "block"], ["slash", "kill"]]},
  "answer": {"queen": "slash"},
  "signature": {"queen>queen": [["slash", "block"], ["punch", "hit"], ["slash", "kill"]]},
  "deaths": ["death"],
  "hit": {"shoot": 0.28},
  "board": {"light": "d9c79a", "dark": "2f6a78"},
  "sfx": {}
}
```
| Key | Means |
|---|---|
| `name`, `about` (+ `_es`) | the card's words; the data brings its own Spanish |
| `order` | place on the card (basic is always first) |
| `unlock` | ANY entry opens the set, see §4 |
| `recolour` | `true`: the player's army colour (MODES > level > army) dyes the cloth; `false`: the set's `look` colours stay |
| `anims` | the set's own clip file, for figures with their own skeleton. One piece may say otherwise: `"anims": ""` on a piece = it stands on the basic skeleton and plays the basic clips (the pirates' keg) |
| `preview` | the card picture's file name, if it is not `preview.webp` |
| `pieces.<name>` | `pawn knight bishop rook queen king`. `model` = the `.scn`; `size` = scale (a board square is 1.25 wide; a pawn stands about 0.8 tall, a king 3.7); `room` = half its width in a fight; `height` = where its top is; `idle` = its standing clip |
| `variants` | more figures for the same piece: `["pawn", "pawn_b", "pawn_c"]`, dealt out by column and kept for the game |
| `tall` | stretches the body without the head (king 1.7, queen 1.5, rook 1.4 to 1.6, bishop 1.35). Owner's heights 2027-01-01 (pawn 0.81): bishop 2.0, rook 2.2, queen 2.8, king 3.7 to 3.9; `height` must say where the top really is |
| `calm` | speed of the standing clip (0.45 if left out; animals 0.6) |
| `bolt` | what a `ranged` piece sends: `{"shape": "orb" / "ball" / "star", "color": "f4f4f0"}` |
| piece flags | `leaps` (jumps over pieces: a knight on foot), `ranged` (attacks from where it stands, with a bolt), `heavy` (thudding steps, its blows shake the board), `stone` (falls to blocks when taken), `quiet` (no grunt when hit), `guard` / `block` (the clips it stands guard and parries with), `deaths` (the clips it may fall with) |
| `mount` | a rider's animal: `{"model", "anims", "size": [x, y, z], "seat": [x, y, z], "bone", "clips": {ours: [rider clip, mount clip]}, "calm", "at": [x, y, z]}` ("clips" left out = the usual ones, `RIDE` in `_sets`; `at` moves the animal; see `sets/basic/set.json`) |
| `clips` (set or piece) | our clip name -> the name in the set's file, when the baked names differ |
| `dark.pieces` | another figure for the dark army (two different armies in one set); only what differs: `{"bishop": {"bolt": {...}}}` is enough. A piece with a `model` of its own here does not inherit the light army's `variants`. A piece neither army names is the basic set's, light or dark |
| `look` | per army: `cloth`, `metal` (light and dark of armour), `deep`, `edge` (glow), `robe` (the bishops' plain colour: soft beige / near black) |
| `"../basic/people"` | a file of another set may be named by its path: `anims`, `model` |
| `fight.<attacker>` | rounds `[clip, "block" / "hit" / "kill"]`; the last must be `"kill"` |
| `answer.<defender>` | the clip a strong defender hits back with once |
| `signature."a>v"` | special rounds when that piece takes that piece |
| `hit` | clip -> second at which its blow lands, when the baked measure is wrong |
| `board` | the set's own board colours (left out: the player's shop board) |
| `sfx` | our sound id -> another sound-library id (`docs/claude/sfx-library.md`); `hub.py sync` puts named sounds in the pack |

## 3. The figures: bake, never hand-edit
A figure is ONE skinned mesh with no pictures: colours are in the corners, and the colour's alpha says what an army
recolours (KEEP 0, ROBE 0.2, CLOTH 0.5, GLOW 0.75, METAL 1). `tools/chess_3d_bake.gd` makes them from the model library
(`D:/dev/3d`, `python tools/model_lib.py find <words>`; CC0 / CC BY only, never a pack marked "Repo = no").
1. Write the figure as a function `_fig_<name>(b, ...)` (`b` = bone name -> number) in `tools/chess_3d_folk.gd`; `_doll` makes a
   whole person from colours, `_face` puts a library head on it, `tools/chess_3d_parts.gd` has crowns, capes, gowns, horns, helmets
   and weapons, `tools/chess_3d_shapes.gd` the shapes (`_lathe`, `_tube`, `_ball`, `_block`, `_hoop`, `_number`). Colours: `TEAM`,
   `TEAM_DARK`, `PLAIN` (robe), `SHINE` (glows), any other colour with alpha `KEEP`. In hand: x y z as in `_hand`.
   Then a recipe in `SETS` (`tools/chess_3d_bake.gd`):
   - `"made"`: file -> `[function, arguments...]`; `"at"` as an argument passes where the bones are (walking buildings: `_limbs`);
   - `"beast"`: file -> `[function, arguments...]` (`_beast_<name>` in `tools/chess_3d_beasts.gd`: a library animal, reshaped);
   - `"clips_of"`: an animal's clips, `"stag_anims": ["Stag", HORSE_CLIPS]`; `"quat"` / `"quat_clips"`: Pirate Kit figures.
   An army must be told from the other at a glance, and the knight from the pawn from above.
2. Bake: `godot --headless --path <a small project with the five tools in it> --script res://tools/chess_3d_bake.gd -- D:/dev/3d
   <checkout>/games/chess_3d/sets <id> [clips] [figure,figure]` ("clips" = the animations too; names = only those figures).
   `.scn` and `.res` need no import. `"row:<position>@<turn>@<pitch>@<distance>"` in the look tool shows a row close up.
3. Look: `python tools/look_chess_3d.py <name> "start,top" --set <id>` (pictures in `D:/code/worktrees/_chess3d/look/<name>/`);
   a fight: `"fen:<position with _ for spaces>@<move>@<seconds/...>@<camera turn>"`. From above, the knight and the pawn
   must not look alike (owner 2027-01-01).
4. The card picture: `python tools/look_chess_3d.py <id> --preview` writes `preview.webp` (the six light figures over the
   six dark ones, from the front). Godot imports it on its next run in the checkout; commit the `.import` file with it.

Quick runs without the hub: `python tools/chess_3d_copy.py` makes a small copy of the game in
`D:/code/worktrees/_chess3d/proj` that needs no import and no lock; add `--project D:/code/worktrees/_chess3d/proj` to the
look tool and run the tests there (`--path` that folder).

## 4. Unlock: how a player gets it
`"unlock"` is a list; any one entry is enough.
| Entry | Opens when |
|---|---|
| `{"type": "free"}` | always |
| `{"type": "purchase"}` | the player bought the one-time product `chess_set_<id>` (create it in Play Console, docs/BILLING.md). **The hub subscription does not include sets.** |
| `{"type": "ownsGame", "game": "<id>"}` | the player BOUGHT that game of ours (its own Play app). Not: installed it, not: is a subscriber |
| `{"type": "achievement", "game": "<id>", "flag": "<badge id>", "text": "...", "text_es": "..."}` | that badge was earned in that game (`ACHIEVEMENTS` in its `_help.gd`); stays for good |
| `{"type": "season", "from": "12-01", "to": "01-06"}` | on those days of every year |

- `"earnOnly": true` removes the purchase way.
- Only sets built on OUR OWN games get `ownsGame` / `achievement`; a generic set is purchase-only. Never a set on someone else's characters or brand.
- A set never locks rules, computer levels or take-backs, and every locked set can be tried for one game.
- An `achievement` set should also be listed in the game's manifest entry so the other game shows a banner when the badge
  is earned: `"gifts": [{"game": "<id>", "flag": "<badge id>", "name": "...", "name_es": "..."}]` on `chess_3d`.

## 5. Before it goes in
- `media/CREDITS.json`: one entry per source pack (`"file": "games/chess_3d/sets/<id>/"`), licence proof in `media/licenses/models/`.
- `godot --headless --script res://tools/test_chess_3d.gd -- sets`: every shipped set must have no `problems()`, a name in
  both languages and a known unlock list; whole games are played with a mixed set.
- `... -- world <seed> <id>`: whole random games on the 3D board with YOUR set (every special move, about 29 of the 30
  kinds of capture, no move longer than 12 s).
- `python tools/hub.py check chess_3d` (refuses a product id Play would not take, and a `subscriber` unlock).
- Look at it on the board, from above and in a fight, in both armies.
- Pack size: a set is 0.8 to 3.3 MB. All sets travel in the one Chess 3D pack; only the set in use is in memory.
