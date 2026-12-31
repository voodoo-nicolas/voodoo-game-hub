---
name: menu-redesign
description: Use for ANY work on a Viral Gaming Hub game's menu screens (Landing, mode select, setup, level select, records, options, pause). Enforces carousel-style screens, hard screen budgets, an action map, a contact sheet of every screen and an independent review. Not for the hub's own library screens.
---

# Menu Redesign — carousel standard

> **The Landing is 20% of the job.** If you only changed the Landing, you are not done.
> A game's menus are done only when **every** screen passes §3 and §6.

## 1. The idea in one line
Every menu screen is **one slide of an Instagram carousel**: one big image, one huge keyword,
few choices, lots of empty space, and a visual thread that carries over to the next slide.

## 2. The five slide rules (every navigation screen)
1. **One hero visual**, specific to this screen (not the Landing art with a dark overlay).
2. **One keyword** as the screen title, ≤ 2 words, big (≥ 8% of screen height). "MODES", "TIMED", "RECORDS".
3. **≤ 4 choices.** More → split into another slide or move to Options.
4. **≥ 40% of the screen free of UI.** Art or emptiness, not buttons.
5. **The thread:** the same game motif (e.g. Color Sort's vials) appears on every screen and *moves* during transitions.

**No vertical scrolling on navigation screens.** Only exceptions: level select (horizontal map/path) and Options.
**No description line under buttons** ("Replay any level you have reached" → delete; the art explains it).

## 3. Screen budgets (hard limits — `hub.py check` enforces them)

| Screen | Budget |
|---|---|
| **Landing** | Title · **1 dominant PLAY** (= Resume if a save exists, else Quick Play; shows context e.g. "Level 28") · ≤ 2 secondary (e.g. MODES, MULTIPLAYER) · **≤ 2 icons: 🏆 RECORDS, ⚙ OPTIONS** · small ← Hub corner arrow. ≤ 10 visible words excluding the title. No tagline. PLAY is never the big green button: a kit look or the game's own design (STANDARDS §9.8a). |
| **Modes** | 2–4 tiles, each with its **own** illustration (not identical rectangles). |
| **Setup** | **One decision per slide**, ≤ 4 options, shown visually (difficulty = 4/6/8/10 vials, not the word only). Start always visible. Last choice remembered (feeds PLAY). Max 2 setup slides before play (STANDARDS N6). |
| **Level select** | Map / path / constellation — never a numbered list or grid of identical boxes. Horizontal scroll OK. Current level centred on open. |
| **Records** | One screen, 3 tabs: **Leaderboard · Achievements · Stats**. Opens on the tab with the most interesting data. The best number is huge (sports-broadcast style), not a table row. |
| **Options** | List allowed, grouped, no hero art needed — but uses the game's font, palette and thread. **All accessibility & display toggles live here** (colour-blind palette, shapes, colour names, skin, language). |
| **Pause** | Gameplay stays visible, blurred/dimmed. **RESUME huge** + ≤ 4: Restart · Records · Options · Home. ❓ How to Play and 📸 as small corner icons. |
| **How to Play** | Shown automatically on first play. Later reachable from Pause (❓) and Records. Not on the Landing. |

**Never on a setup/navigation screen:** settings that don't change the rules (colour-blind, names, sound, skin) → Options.

## 4. Continuity: one canvas, many camera positions
Each game gets **one large menu canvas** (a wide illustrated scene, or the game's own objects arranged as a scene).
Every screen is a **camera position** on it: Landing = wide shot, Modes = pan right, Records = zoom into a corner,
Options = heavy blur of the same canvas. Pause = the live game, blurred.

Implementation:
- Shared helper (APK-side, behaviour only): `scripts/common/menu_canvas.gd` — holds a background node + parallax layers;
  `go_to(screen_id)` tweens position/zoom/blur in **0.35–0.5 s** (ease out), UI elements stagger in (40 ms apart).
  Guard it with `ResourceLoader.exists()` like every APK system. It defines motion, **never look**.
- Each game defines its camera positions + motif animations in `<id>_game.gd`.
- Android back = reverse transition. Any tap during a transition completes it instantly. Never block input.
- Settings screens: minimal motion (fade only).

## 5. Art you can and can't make
You cannot generate images. Do this instead, in order:
1. Reuse the game's own art in new framings (crop, zoom, blur, tint, parallax split).
2. Draw the motif in code (`_draw()`, shaders, particles) — vials, cards, pieces, glyphs from the game itself.
3. If a screen genuinely needs new art: add an entry to `games/<id>/ART_REQUESTS.md`
   (screen, purpose, size + aspect for portrait and landscape, safe zone for UI, mood, a ready-to-paste image prompt),
   and ship the best option from 1–2 meanwhile. **Never** emoji-on-gradient as hero or tile art.

## 6. Process (follow every step, in order)
0. **Pick the tier** (owner, 2026-12-08). **Stock**: simple games (one mode or a few, little setup) use the shared
   `menu_carousel.gd` screens as they are: kit layouts, the game's own art as the thread, no bespoke screens or art
   classes; one review round. **Flagship**: big or headline games (Poker, Chess, Evolution, IQ, story games...) may add
   bespoke screens and art on top of the base; up to 2 review rounds. Write the tier and why at the top of MENU_MAP.md.
1. **Action map.** Read the current menu code. List *every* action/setting the old menus expose in
   `games/<id>/MENU_MAP.md`: `old location → action → new location`. Every row needs a new home. Nothing is lost.
2. **Screen plan.** In the same file: each new screen, its budget line from §3, keyword, camera position, thread motion.
3. **Pick the Landing layout** from `Minigame Art/styles/MENU_STYLES.md` (not used by the last 2 games); its T2 row is now just 🏆 + ⚙.
4. **Implement** on the shared base `menu_carousel.gd` (docs/claude/menu-carousel.md): it already gives the ← corner,
   fitted titles, doors whose labels share one size, START, the standard layout, the Skull badge parked top-right and
   the kit cards' look. You write only the screens and the game's art. Keep `<id>_engine.gd` untouched unless a menu
   needs data it doesn't expose (document why). The kit's redesign defaults (cfg `"records": true`) already put card
   titles on their own row, fit labels, use short Records tabs and keep Records on one screen.
5. **Contact sheet.** `python tools/hub.py contact-sheet <id>` renders **every** screen (each supported orientation,
   text scale 1.0 and 1.4 in one Godot run) into `games/<id>/review/contact_sheet.png`. While iterating, re-shoot only
   what you changed: `--screens stakes,format` (other shots are kept). Open the sheet and look at it.
6. **Measured blockers first.** The sheet run prints `BLOCKER` lines (MENU007 text not fitting, MENU008 tap targets
   < 48 dp, MENU009 overlapping buttons, MENU010 title < 4.5% of the height; also in `hub.py check` as warnings).
   Fix all of them before any reviewer round: a reviewer's time goes on taste, not on measurable mistakes.
   Then fill `games/<id>/review/CHECKLIST.md` (§7) with numbers, not adjectives.
7. **Independent review (§7a protocol).** Max **2 rounds**; pass = **no blockers**. Leftover nits go to the owner.
8. `godot --headless --script test.gd`, `python tools/hub.py test <id>`, `python tools/hub.py check`. Walk every row of MENU_MAP.md.
9. Report: table of screens with before/after screenshot paths, checklist result, open ART_REQUESTS.

## 7. Checklist (per screen)
- [ ] Hero visual unique to this screen (not Landing art + overlay)
- [ ] Keyword title ≤ 2 words, ≥ 8% H
- [ ] Choices ≤ budget · no vertical scroll (unless level select/options)
- [ ] ≥ 40% free of UI
- [ ] Thread motif present and animated on entry
- [ ] One element clearly dominant (squint test: the main action is the first thing you see)
- [ ] No helper text under buttons · ≤ 10 words (Landing/Modes/Setup)
- [ ] Hit areas ≥ 48 dp · safe area · text scale 1.4 no overlap/clipping · both orientations the game supports
- [ ] Every MENU_MAP row reachable and working · Android back correct · settings persist
- [ ] EN + ES strings added (`tools/i18n/es.json`)

### 7a. Reviewer protocol (fast, consistent)
- The reviewer is a subagent that sees **only** the contact sheet + shots, §2, §3, §7, §8 and this list — never code or reasoning.
- It marks each finding **BLOCKER** (breaks a rule in §2/§3/§7/§8: clipped or overlapping text, over budget, no
  thread, no dominant action, scroll on a nav screen, helper text under buttons, title too small, forbidden item)
  or **NIT** (taste: "could be bigger", "art is plain", spacing). A screen **passes when it has no blockers**.
- It opens the individual 1.4 shot before calling any clipping/overlap blocker (the sheet is small).
- Round 2 gets the round-1 report and re-reviews **only the screens that failed**; it judges whether each blocker
  is fixed and lists new blockers only if the fix caused them. Passed screens stay passed.
- After round 2: stop. Report the screens that pass, and give the owner a list of remaining blockers and all nits
  (owner decides). Never loop round after round on new nits.

## 8. Forbidden (fail on sight)
- Centered stack or grid of equal rounded-rect buttons (MENU_STYLES §0.3/0.4)
- Scrolling setup screens; several decisions stacked on one screen
- More than 2 icon buttons on the Landing; separate 🏆 / 🏅 / 📊 / ❓ icons
- Same background on every screen; a dark overlay as the only "design"
- Emoji as primary art; subtitle lines under buttons; "Single player" headers on screens that are obviously single player
- Teleporting game objects in menu animations (things move, tilt, pour, slide — physics stays believable)

## 9. Worked example — Color Sort
**Before:** Landing with 4 equal buttons + tagline + 6 icons. "Single player" = one scrolling page mixing colour-blind
settings, colour names, mode list with descriptions, difficulty, Start.

**After:**
```
LANDING   canvas: shelf of glowing vials (wide)  — title, PLAY "Level 28", MODES, 🏆 ⚙, ← corner
  └ MODES   pan to the lab bench — 3 tiles: CAMPAIGN (vial path art) · TIMED (hourglass vial) · RELAX
       ├ CAMPAIGN → level path drawn as a tube winding up the shelf, horizontal scroll
       └ TIMED   → "HOW HARD?" 4 vials holding 4/6/8/10 colours → Start
  RECORDS  zoom into a corner flask — tabs Leaderboard/Achievements/Stats, best time huge
  OPTIONS  blurred canvas — colours, colour-blind shapes, colour names, sound, skin
  PAUSE    live board blurred — RESUME, Restart, Records, Options, Home, ❓ 📸 corners
Thread: a vial tilts and pours into the next screen on every transition.
```

## 10. Worked example — Poker (`video_poker`, complex)
**Before** (`_game.gd._install_picker()` + `video_poker_menu.gd`):
- Landing = kit stack (Resume / Quick Play) + "Choose your game" grid of **10 tiles** (8 variants + Video Poker + Training), each with a tagline.
- Variant menu = one vertical `ScrollContainer`: Home, chips pill, hand art, title, tagline, record line,
  betting row (NL/PL/Limit), Quick game, then **5–7 tiles each with a subtitle** (Career, Cash, Tournaments,
  My stats, Pass and play, Friends table, Online).
- ≈ 60+ visible words on the variant menu. The good parts to keep: `HandArt` (fanned cards that breathe/lift),
  `_fx.gd` room (table art, drift, light, dust), `pop_in`, `press`, `_shine`.

**After:**
```
LANDING   the room (_fx) wide — title, PLAY (Resume / last table), and the GAME CAROUSEL:
          one variant at a time, huge fanned hand + one word (HOLD'EM, OMAHA, STUD…), swipe left/right,
          dots under it; Video Poker and Training are the last two slides. 🏆 ⚙, ← corner.
  └ tap the hand → VARIANT (camera dollies onto the felt; the same hand flies up, keeps breathing)
       keyword HOLD'EM · PLAY dominant (= Quick game, context "Cash · 1/2 · 5 rivals") ·
       3 doors drawn as chip stacks / objects on the felt:
       ├ CAREER   (★ 14/75 on the door) → existing Career screen restyled as a boss ladder/poster wall
       ├ TABLES   → slide 1: CASH or TOURNAMENT (2 big objects) → slide 2: stakes/format → Start
       │            betting limit NL/PL/Limit lives here (and is remembered), not on the variant menu
       └ FRIENDS  → SAME PHONE · FRIENDS TABLE · ONLINE (3 tiles, hidden ones when unavailable)
  RECORDS  zoom to the chip rack — Leaderboard / Achievements / Stats tabs (My stats per variant = filter)
  OPTIONS  blurred room — four-colour deck, chip piles vs numbers, win chance, effects, sound, skin
  PAUSE    live table blurred — RESUME, Restart (offline), Records, Options, Home / Leave match
Thread: the fanned hand. It is the slide on the Landing, flies up on the variant menu, deals out on Start.
```
Moved, not lost: taglines → How to Play per variant; record line → Records + star count on CAREER;
chips pill → stays (top corner, it is game state); 📈 "Landing > More > My stats" → RECORDS.

