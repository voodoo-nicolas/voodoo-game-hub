# The Runner — menu map

**Tier: flagship** (menu-redesign skill §6 step 0, 2026-12-15): a long story game with one run, one
save, no modes. Landing and pause are on the shared `menu_carousel.gd`; screens in
`scripts/games/the_runner/the_runner_carousel.gd` (ported from The Runner 2 the same day). The canvas
is the owner's Landing painting (`games/the_runner/art/landing.webp`), drifting slowly, with a dark
band on the left for the words. The shop screens are `the_runner_shop.gd`.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | carry on the run | Landing PLAY reads RESUME (sub line: day · port) |
| Landing 🚀 New run ("Make a captain, owe Mother Kessel") | new captain | Landing PLAY (no save: sub line "New captain"); with a save: NEW RUN secondary |
| Landing 🏆 Leaderboard / 🏅 Achievements / 📊 Statistics | records | Landing 🏆 (one screen, three tabs) |
| Landing ❓ How to Play | rules | first play, Pause ❓, Records |
| Landing ⚙ Options | sound, text, 3D / flat space, view, fire button | Landing ⚙ |
| Landing Skull Mode badge | look | same badge, top-right |
| Landing ← Hub | back to the hub | ← corner, top-left |
| Landing version / rating rows | info | Landing footer: developer · age rating · version · month made |
| Dock: one column of up to 13 buttons | every port service | same column, same buttons, in four groups under small headings: WORK (Job board, Fixer, Crew for hire, Search the wrecks) · MONEY (Market, The laundry, Kessel's collector, Borrow) · YOUR SHIP (Shipyard, Refuel, Repair) · FACTION (Faction office). Hand-ins and deliveries stay on top in green; 🚀 Launch stays pinned at the bottom |
| Market (text rows) | buy / sell, ×1 ×5 Max, 💡 tip | Market: header ‹ · ×1 ×5 Max · 💡 · credits; hold bars; two columns of good cards (crate, name, price, LOW / HIGH chip, Sell, green Buy); one legend line |
| Shipyard (text list) | modules, repair, refit | Shipyard: the ship on a turntable + Hull / Hold bars on the left; slot tabs and part cards on the right; Hull tab = repair and refits |
| ☰ Menu (ship computer) | status, cargo, crew, quests, map | unchanged |
| Pause (old stack) | Resume / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | carousel pause: RESUME, Restart, Records, Options, Home; ❓ 📸 corners |

The old Landing's logo drawing (`_draw_home_logo`) and the old `_market()` / `_shipyard()` lists stay
in the code, unused.

## Screens

| Screen | Budget line | Keyword | Camera | Thread |
|---|---|---|---|---|
| Landing | title · PLAY · 0-1 secondary (NEW RUN) · 🏆 ⚙ · ← · footer | THE RUNNER | the painting, slow drift | — |
| Records / Options / How to Play | kit cards, blue | — | — | small ship mark top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | the play screen, blurred | — |
| Market | 1 header row, 2 bars, 6-11 cards, 1 legend line | MARKET | port picture, dimmed | — |
| Shipyard | turntable + 2 bars, 6 tabs, ≤ 4 cards a tab | SHIPYARD | port picture, dimmed | the player's own ship |

## Checklist notes (skill §6)
- Landing → play: 1 tap with a save; a new run asks for a captain first.
- Not done: contact sheet at text scale 1.4; the fixer, job board, crew, office, laundry and collector
  pages are still the old text lists.

## Art requests
None.
