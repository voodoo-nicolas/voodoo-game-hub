# Evolution — menu map (menu-redesign skill §6)

**Tier: flagship** (skill §6 step 0 names Evolution). A headline game with an hours-long run, so the Landing has to
carry RESUME, and it plays sideways: the first landscape game on the shared base `menu_carousel.gd`, so each screen
has its own layout (`evolution_carousel.gd` `layout_extra`). Bespoke parts: the three pond heroes, the difficulty
door pictures, the creature picker. Code: `evolution_carousel.gd`; the in-game 🧬 screen (tree + creature) is
`evolution_screens.gd` and is not a menu screen (it is game UI, opened in play).

Before (2026-12-13): the kit's stack Landing over `landing_bg.jpg` (Easy / Normal / Hard as three Quick Play
buttons, "🎨 Your creature" under More, the usual 🏆 🏅 📊 ❓ ⚙ rows), a scrolling setup page (three colour rows
with a preview, "When you die: Normal / Hardcore" and a two-line note), a colour picker that opened by itself
before the first run, and the old 9-button pause grid. No Resume: a run was lost when you left.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing Easy / Normal / Hard | Start a run at that difficulty | Landing PLAY (last difficulty) · NEW RUN → DIFFICULTY doors |
| Setup "When you die": Normal / Hardcore | One life or come back | DIFFICULTY: the fourth door HARDCORE (the other three come back) |
| Setup note under "When you die" | Explains Normal / Hardcore | How to Play ("When you die: ...") ; the doors show 3 hearts / 1 heart |
| Setup colour rows + preview | Your three colours | Landing CREATURE → CREATURE slide |
| Landing More > 🎨 Your creature | Your three colours | Landing CREATURE |
| Colour picker before the first run | Forced colour choice | Removed: the first PLAY opens DIFFICULTY; colours stay under CREATURE |
| (none) | Continue a run | Landing RESUME "Size 6 · Predator" (new: the run is saved) |
| Landing 🏆 / 🏅 / 📊 | Boards, badges, stats | 🏆 RECORDS (kit tabs) |
| Landing ❓ How to Play | Rules | 🏆 RECORDS and ⏸ Pause ❓ |
| Landing ⚙ Options | Skin, app settings | ⚙ OPTIONS (kit) |
| Landing ← Hub | Back to the hub (N1) | Landing ← corner |
| Pause: Resume / ❤ Extra life / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | — | Kit pause: RESUME / Restart / Records / Options / Home, ❤ ❓ 📸 corners |
| Pause Restart | New run at once | Asks first ("Start a new run? Your creature (size N) will be gone.") once you are past the blob |
| In play 🧬 (creature screen, then "Evolution tree") | Stats, abilities, tree | In play 🧬: opens on the tree; tabs Evolution tree / Your creature |
| (none) | Look at the creatures that reached size 10 | Landing MY FISHTANK (shown once you have one) → TANK; tap a creature: name, Stats, Evolution tree |
| Android back | One step up | DIFFICULTY / CREATURE → Landing; Landing → hub; play → pause; 🧬 screen → play |

## Screen plan

| Screen | Type | Budget | Title | Hero (camera on the pond) | Thread | Back |
|---|---|---|---|---|---|---|
| landing | landing | PLAY / RESUME + context, NEW RUN (DIFFICULTY when no run is saved), CREATURE, 🏆 ⚙ | EVOLUTION | bright shallows: your creature (as saved) after a shoal, a shark far below | the creature swims in from the left | ← Hub |
| difficulty | setup | one decision, 4 doors: EASY / NORMAL / HARD / HARDCORE; a tap starts; the last one has a green word (no frames, STANDARDS §19f); a one-line warning when a run is saved | DIFFICULTY | deep water, a great white passing under the doors | small creature, top right; in each door it flees 1 / 2 / 3 hunters | ← |
| creature | options | three rows of 8 colour swatches | CREATURE | a calm spot of light | the creature itself, big, recoloured live | ← |
| tank | options | ← only; the creatures themselves are the controls | MY FISHTANK | a fish tank on a shelf, drawn in code | every creature of yours that reached size 10 | ← |
| records, options, howto, pause | kit | kit cards in cyan (`card_look` / `pause_look`) | — | — | the creature, top right | ← / 🏠 |

Landing layout: sideways two-column (title + pond left, button column right); not one of the portrait MENU_STYLES
layouts, which do not fit a landscape game.

## Box budget (STANDARDS §19f, 2026-12-19)
Landing: only PLAY / RESUME is a box (NEW RUN, CREATURE, 🏆 ⚙, ← are glowing words). DIFFICULTY: frameless doors.
CREATURE: colour dots, the picked one underlined. Pause: the kit's `pause_plain`. In-game 🧬 screen: underlined tabs,
branch names as coloured words, bare zoom glyphs, icon rows under "You can evolve"; only Grow and Evolve are boxes.
Dialogs: one boxed answer each. Pictures: `tools/shot_evolution_boxes.gd`.
