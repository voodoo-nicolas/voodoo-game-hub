# The Runner 2 — menu map

**Tier: flagship** (menu-redesign skill §6 step 0, 2026-12-15): a long story game with one run, one
save, no modes. Landing and pause are on the shared `menu_carousel.gd`; screens in
`scripts/games/runner2/runner2_carousel.gd`. The canvas is live 3D: a ship over a planet with a station
and drifting dust (no sound, no save). The shop screens are `runner2_shop.gd`.

## Action map (old = The Runner's menus, which this game copied)

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | carry on the run | Landing PLAY reads RESUME (sub line: day · port) |
| Landing 🚀 New run | new captain | Landing PLAY (no save: sub line "New captain"); with a save: NEW RUN secondary |
| Landing 🏆 / 🏅 / 📊 | records | Landing 🏆 (one screen, three tabs) |
| Landing ❓ How to Play | rules | first play, Pause ❓, Records |
| Landing ⚙ Options | sound, text, 3D / flat space, view, fire button | Landing ⚙ |
| Landing ← Hub | back to the hub | ← corner, top-left |
| Dock list (one long list of buttons) | market, shipyard, fixer, jobs, office, crew, laundry, collector | walk to the sign in the port, A or tap. The list survives as the **Port desk** (fuel, repair, hand-ins, quick launch, security job) |
| Market (text rows, two buttons a row) | buy / sell | Market: header ‹ · ×1 ×5 Max · 💡 · credits; hold bars; two columns of good cards (crate, name, price, LOW / HIGH chip, Sell, green Buy); one legend line |
| Shipyard (text list) | modules, repair, refit | Shipyard: ship on a turntable + Hull / Hold bars on the left; slot tabs (Hull, Engines, Cargo racks, Shields, Scanner, Special) and part cards on the right |
| ☰ Menu (ship computer) | status, cargo, crew, quests, map | same ☰ in the HUD; also the consoles aboard |
| Pause (old stack) | Resume / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | carousel pause: RESUME, Restart, Records, Options, Home; ❓ 📸 corners |

## Screens

| Screen | Budget line | Keyword | Camera | Thread |
|---|---|---|---|---|
| Landing | title · PLAY · 0-1 secondary (NEW RUN) · 🏆 ⚙ · ← · footer | THE RUNNER 2 | ship drifting over the planet | — |
| Records / Options / How to Play | kit cards, blue | — | — | small ship mark top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | the play screen, blurred | — |
| Market | 1 header row, 2 bars, 6-11 cards, 1 legend line | MARKET | port behind, dimmed | — |
| Shipyard | turntable + 2 bars, 6 tabs, ≤ 4 cards a tab | SHIPYARD | port behind, dimmed | the player's own ship |

## Checklist notes (skill §6)
- Landing → play: 1 tap with a save; a new run asks for a captain first (name, faction, two perks).
- No vertical scroll on Landing / pause. The market scrolls only on worlds that sell more than 8 goods.
- Not done: contact sheet at text scale 1.4; Skull look (the game has one look; the Skull badge on the
  Landing flips the kit's filter only).

## Art requests
None for the menus. Own tile and browser pictures exist (`media/hub/game_art/runner2/`); the manifest names them once an app release carries them.

## Box budget (STANDARDS §19f, audit 2026-12-23)
One framed card and one framed main action a screen; everything else is bare words, underlines and hairlines.
- Landing: PLAY only (← NEW RUN 🏆 ⚙ bare). Pause: RESUME only (`pause_plain`).
- Status bar: no frame. Port signs: bare words. Port desk: card + Launch. Market / Shipyard: the page is the backdrop; rows have a hairline, Buy / Sell / prices are coloured words, ×1 ×5 Max and the slot tabs are underlined.
- Job board, crew, computer tabs, captain creation: rows and underlined tabs; Next / Start the run / Hand it over / Continue are the framed ones.
- Counts per screen and size: `games/runner2/review/box_report.json` (`python tools/hub.py boxes runner2`).
