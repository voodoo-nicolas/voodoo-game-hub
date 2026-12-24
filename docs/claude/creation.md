# Creation (id `creation`, category Intelligence) — alchemy / combine-to-discover

Working title **Creation** (display name only: `manifest.json` `title`/`title_es`, `creation_help.gd` `TITLE`; the id never changes). Spec: the owner's "alchemy game" Drive folder (`SPEC.md`, placeholder name "Primordia"). Candidates if the owner wants another name: Elementum, Fusewright, Forgeling (check Play + INPI/EUIPO/USPTO first; "Alchemix" is an existing DeFi project).

## Data pipeline (never edit the JSON by hand)
- `tools/creation/build.py` is the source of truth (`ITEMS`, `RECIPES`, `TIERS` blocks; `#` lines are ignored inside them). `python tools/creation/build.py` validates (undefined ids, duplicate pairs, reachability, sources, every item has a tier, **free tiers completable without a paid-tier ingredient**) and writes `tools/creation/game_data.json` + `scripts/games/creation/creation_data.json` (the copy the pack ships). Exit 1 on any error.
- Now **1141 items, 4065 recipe pairs** (2026-10-30: 532 items + ~3,200 pairs imported from the owner's `Documents/lil alch.txt` list; pairs may give several results. 2026-11-02: 72 owner-themed items: government/democracy, war & peace, plague/virus/vaccine, empires and long-dead historical leaders, crime/police, AI, food, music; then batch 2, 274 more: sports, science & tech, body, seasons, animals, fruit & veg, world dishes, transport, buildings, jobs & arts, fantasy, space, toys, human progress (numbers → maths, writing, cement → concrete, computer virus → antivirus), the unreal, courts & jails. New items' tiers = max(theme floor, lowest tier that can make them). Easter egg (owner): Computer + Human = Developer, Developer + Fun = the hub itself, item `hub_brand`, whose name `creation_engine.gd` reads from `Brand.NAME` at load; the data's name is only the fallback). Dropped on purpose: alcohol items (docs/claude/creation.md + CLAUDE.md rule), trademarked characters (Batman, Darth Vader, Yoda, Jedi, lightsaber, Godzilla, Ninja Turtle, Roomba, Doge, Keyboard Cat, One Ring, Little Alchemy). Tiers of imported items are computed (lowest tier that can make them). `docs/creation_combinations.md` lists every pair.
- **Tiers are themed, not by depth** (the old depth band is kept as `depth_band`): 1 Nature 115, 2 Life 296, 3 Early Civilization 496, 4 Industry & Modern Life 178, 5 Space & Future 56 (2026-11-02). Free = tiers 1-3 (907 items), Full Game = tiers 4-5 (234).
- Item names EN/ES live in the data (not `es.json`); `lang` only changes names, never ids.

## Early-game stall (checked 2026-10-19)
`tool` (stone + stick) was depth 9 and gated 128 of 263 items; `life` (depth 5) gates 150 (natural: it is the "spark" step). Added in `build.py`: `earthquake+mountain=ore` (metal route without Tool) and `stone+tree=tool` (a second way to Tool). Now Tool is depth 8 and gates 78 items. Wood (`tree+tool`), Human (`monkey+tool`) still need Tool by design. A simulated greedy player completes all 263 with no dead moment (`tools/test_creation.gd`).

## Code
- `creation_engine.gd`: pure `RefCounted` (combine, `try_combine` statuses new/known/locked/miss/failed_before, failed pairs, shelf search/sort/filter, hints, versioned save with migrate, validator). `creation_gate.gd`: monetization seam. `creation_game.gd`: UI in code (Table + Chip + ShelfDrag inner classes). Tests: `godot --headless --path . --script res://tools/test_creation.gd` (logic, ~1 s) and `tools/test_creation_game.gd` (real mouse events through the scene; WRITES `user://creation_save.json`, delete it after).
- Input: single taps handle `MouseButton` only. Shelf: tap adds to the table; mouse drags at once; touch = hold 0.28 s then drag, otherwise scroll (`ShelfDrag` reads raw input, `scroll_deadzone` is huge so the built-in touch scroll doesn't fight it). Table chips: drag onto another to combine, tap one then another, double-tap duplicates (350 ms), drag to 🗑.
- Save `user://creation_save.json` (autosave on every move/discovery, on pause and exit): found ids, failed pairs, locked silhouettes, table layout (fractions), hints (3/day, resets by local date), settings (`lang` auto/en/es item names; `theme` auto/dark/light), purchase flag. Pause-menu Restart only clears the table; progress reset is ⚙ > Reset progress (confirmed).
- Top bar shows the banner `games/creation/banner.webp` (owner's art, 2026-10-28) instead of the text title (`title_label` stays as a hidden fallback if the file is missing). Shelf checkbox **Hide used-up items** (`settings.hide_spent`, saved) hides found items with `unfound_uses == 0`; silhouettes stay.
- Screen (2026-11-04): follows the phone (`lock_sensor`, guarded; older apps stay portrait); landscape puts table and shelf side by side. The shelf tools (sort/view/tier) clip their text instead of growing to their longest item, which had pushed the table's **Clear all** button and the header's 📖 ⚙ off a 720-wide phone.
- Skins: Classic (light/dark theme per setting or the app's) and Voodoo (neon, always dark). Modals are children of the kit (`home`) so Android back closes them.

## Content rules for new items (owner 2026-11-02)
- Historical figures only (Caesar, Cleopatra, Genghis Khan, Napoleon, Lincoln): no living or recent politicians, and no recipe that makes a real person's death (no "president + gun"). Lincoln = President + Top Hat.
- Generic over real or trademarked: Pandemic / Virus, not COVID; Rogue Robot, not Terminator; music genres (Rock, Heavy Metal), never band names. Empires and peoples-in-history (Roman Empire, Vikings), never a recipe that stereotypes a group.
- The manifest says min age 3: keep war/crime items mild (no gore, nothing graphic).

## Achievements and wording (owner 2026-11-02)
- 🏅 goals in `creation_help.gd` are fixed Discoveries counts (25 / 75 / 150 / 220 / 400 / 600), all under the item total. No "find them all" badge: the item list keeps growing (goal5 "Everything" at 263 retired; its id is not reused). The How to Play goal names no total.
- Never use the words alchemy / alchemist in player-facing text (the `alchemist` item shows as Chemist / Químico; the id stays). Internal docs may still say "alchemy game".

## Monetization (NOT LIVE; owner decision needed)
- **In the hub since 2026-12-24 (owner):** the first 50 items found, from any tier, are the demo (`creation_gate.gd` `FREE_ITEMS`; the on-screen count, starters included); the rest comes with the hub subscription (`HomeKit.demo("creation")`). Bigger old saves keep their items. Pack v12 had tier 1 (114 items) as the demo. Below = the older one-time plan, not live.
- SPEC §7: one-time **Full Game** (free = tiers 1-3 + 3 hints/day; paid = tiers 4-5 + unlimited hints). Daily challenge is v1.1 and is not listed as a benefit until it exists. No ads.
- `creation_gate.gd` `LIVE = false`: every tier open today; `VOODOO_CREATION_PAYWALL=1` turns the gate on for desktop tests (the Unlock button then fakes the purchase). With it on, paid-tier results are locked silhouettes (`seen_locked`) that become discoveries on unlock.
- **A pack cannot carry the Play Billing plugin** and `docs/monetization/PLAN.md` sells whole games ($0.99 / hub subscription, trials, signed-in only), not in-game unlocks. To sell the Full Game the APK-side `Store` (branch `store`) needs a product kind "unlock" with `has_entitlement("creation_full")` and `buy_product("creation_full")`, a Supabase entitlement row and a Play Console product. The game already calls those guarded (`Gate.store_owns/store_buy`). Open: keep the SPEC one-time unlock, or follow the hub plan (whole-game $0.99 + subscription, then drop the in-game tiers)? Both need `store` merged first.
- SPEC §6 says no accounts/server; the hub does have accounts (leaderboard 🏆 "Discoveries", achievements). Local play needs none.

## Open / not built
- Daily challenge ("Make: Bread"), share card, achievements beyond the discovery goals (v1.1).
- Emoji icons are placeholders; newer emoji (🪨🪵🪙🛞🪈…) may show as boxes on old Android versions. Replace with drawn art later (`media/CREDITS.json` has nothing for this game yet because it ships no assets).
- Check the recipe list against other combine games before launch (mechanic is free; ours is its own, but have the IP lawyer glance at the final store text).
- Published as pack v5 (2026-11-04: phone width, landscape, Clear all); not phone-tested.
