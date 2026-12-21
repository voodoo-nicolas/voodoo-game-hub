# Mini Golf 3D — menu map (menu-redesign skill §6)

**Tier: stock** (skill §6 step 0). One way to play (a 9-hole round), no setup: the shared base
`menu_carousel.gd` as it is, a ball by a flag as the thread. Code: `mini_golf_3d_carousel.gd`.

Before: S11 "Sticker Board" Landing (`menu_styles.gd`, now unused): ⛳ Play (9 holes), Resume, plus the
kit's usual rows (🏆 / 🏅 / 📊, ❓, ⚙, a subtitle line, a "Did you know?" card). Old kit pause.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ⛳ Play (9 holes) | New round | Landing PLAY (sub "New round"; was "9 holes" until 2026-12-21, STANDARDS §18) |
| Landing Resume | Saved round | Landing PLAY reads RESUME (sub "Hole 4/9") |
| Landing 🏆 / 🏅 / 📊 | Board, badges, stats | 🏆 RECORDS (kit tabs) |
| Landing ❓ How to Play | Rules | Auto on first play; ⏸ Pause ❓; Records ❓ |
| Landing ⚙ Options | Skin (Classic / Voodoo moonlight), app settings | ⚙ OPTIONS (kit) |
| Landing subtitle line | Tagline | Removed (skill §3: no tagline) |
| Landing "Did you know?" | Learning hook | How to Play facts (kit) |
| Landing ← Hub | Back to hub (N1) | Landing ← corner |
| Play ⏸ | Pause | Kit carousel pause: RESUME / ↩ Mulligan / Restart / Records / Options / Home, ❓ 📸 corners |
| Pause Restart | Replay this hole | Pause Restart |
| Android back | One step up | Records/Options → Landing; Landing → hub; play → pause |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | candy island over clouds, a putt arcing into the cup; PLAY, 🏆 ⚙ | MINI GOLF 3D | island (hero) | ← Hub |
| records, options, howto, pause | kit | kit cards, pink card_look | — | ball + flag top-right | ← / 🏠 |

## Play screen (not a menu, changed the same day)
Bottom panel: ◀ [POWER meter, touch/drag anywhere on it] ▶, then a full-width green HIT (reads "…" while the
ball rolls). "Drag the course to aim" shows before the first putt of a round.

## 2026-12-21: box budget (STANDARDS §19f)
Landing: ← 🏆 ⚙ are bare glyphs, PLAY is the only box (1). Wide window (PC): island left, PLAY + icons right.
Play: ⏸ is two drawn bars, ◀ ▶ bare, no panel; power meter + HIT keep a shape (2). A hole's result: score card as bare text, Next hole (1); the meter and HIT hide while it shows. Pause: `pause_plain` (0).
