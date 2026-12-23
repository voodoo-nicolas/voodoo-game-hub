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

## 2026-12-23: the owner's picture, courses (owner request)
Landing: the owner's painted garden course (`landing_bg.jpg`, whole, never cropped) replaces the drawn
island; its painted "Minigolf 3D" is the title (the kit title label is hidden). Upright window: the
picture across the top, turf below it with a putt rolling to a flag, PLAY and 🏆 ⚙ on the turf. Wide
window (PC): the picture as tall as the window, PLAY and the icons on its plain grass at the lower
right. Cherry petals fall over both. Without the picture in the pack the drawn island shows as before.
PLAY's line names the course ("Candy Clouds"); RESUME reads "Hole 12/18". One course so far: a course
picker (one door per course) belongs on a setup screen between PLAY and play once a second exists.
A hole's result: the score card shows the nine the hole is in (1-9 or 10-18), "=" sums the round.

## 2026-12-23 (later): course 2, the course row (owner: "make course 2")
Two courses: Candy Clouds and Pirate Cove. The Landing has a course row under PLAY (wide window: above
it): bare words "‹  Pirate Cove  ›", no box; a tap moves on to the next course, and the pick is kept
(`user://mini_golf_3d_prefs.json`). PLAY's line reads "New round". RESUME shows only while the picked
course is the one the saved round is on; picking the other course turns it into PLAY (a new round
there replaces the saved one). No setup screen was added (N6: Landing -> play stays one tap); with
more than three or four courses the row should become a door-per-course slide.
