# Hub & Minigame Standards — v2 (HISTORY: the full text as it stood on 2026-12-21)

> **Not the rules any more.** The rules are in `docs/STANDARDS.md` (v3, same section numbers, one testable rule per
> bullet). This file keeps the v2 wording unchanged: who decided what and when, how each thing was built, and the
> retired systems (old hub home, Game Browser, old Landing). When the two disagree, `STANDARDS.md` wins.

Status legend: **[CURRENT]** already true in code · **[NEW]** decided, to implement · **[CHANGED]** replaces an old rule.
Anything still undecided lives in `docs/HUB_V2_PLAN.md`, not here. Only decided rules belong in this file.

---

## 1. Navigation model [NEW]

```
Hub ──► Game Browser ──► Game Landing ──┬─► Single-player setup ──► Play
 │                          ▲    │      ├─► Multiplayer setup ────► Lobby/Play
 ├─► Profile                │    │      ├─► Leaderboards
 ├─► Friends                │    │      ├─► Achievements
 └─► Options (app)          │    │      ├─► How to Play
                            │    │      └─► Options (game)
                    (every screen inside a game has 🏠 Home → Landing)
                                 └─► ← Hub   (ONLY from Landing)
```

Rules (apply to every game, no exceptions):
- **N1** The **Game Landing** is the only screen in a game with a "← Hub" control.
- **N2** Every other screen inside a game shows **🏠 Home** (→ that game's Landing). Screens deeper than one
  level also show **‹ Back** (one step up).
- **N3** Selecting a game anywhere in the hub (browser, Continue, Favorites, invite) opens its **Landing directly**.
  If the pack isn't downloaded yet, the Landing opens anyway (art + title from manifest) and shows the
  download progress; Play buttons enable once the pack is mounted.
- **N4** Android back button/gesture = one step up. From Landing → Hub. During play → opens the pause menu (never exits).
- **N5** Leaving play by any route saves via `SaveUtil` (local games). Online games offer "Leave match" with a forfeit warning.
- **N6** Max depth from Landing to playing: 2 screens (setup → play). **Resume** and **Quick Play** are 1 tap.
- **N7** Navigation is implemented once, in the **Landing kit** (`tools/templates/home_kit.gd`; `hub.py sync`
  copies it into every pack as `scripts/games/<id>/home_kit.gd`, so it works on every installed app version).
  [CHANGED 2026-10-06: was "APK-side game_router.gd + landing_kit.gd"; per-pack copies need no `min_build` and no
  fallback. The kit's screen handling and Android back cover the router's job.]
  Games register screens/modes; they don't hand-roll back buttons.
- **N8** [NEW 2026-10-14] Opening a game from the hub plays the short Viral intro video (`intro_video.gd`, APK-side, ~3 s,
  portrait or landscape clip by window shape) over the game while it loads; tap skips it, and it does not count as a
  screen for N6. Off in Options (🎬 Intro video), under Reduce motion and in the web build; skipped when the app reopens
  a game after Android killed it. Games carry no video.

## 2. Hub screen [CURRENT since v0.30.0, 2026-10-06]
Goal: fewer buttons, no scrolling on the hub home.
- Top bar: **Profile** (avatar) · **Friends** (badge = pending invites/requests) · **⚙ Options**.
- Body: a small **Continue** card (last game, 1 tap → that game's Landing with Resume highlighted),
  one big **🎮 Games** button (no count) → Game Browser (slides in). [2026-10-07: Favorites moved into the browser,
  above the categories.]
- Hub home must fit one phone screen at text scale 1.4 without vertical scroll.
- [2026-11-13, owner] Top-bar buttons only in green / blue / grey (never orange or red). Signed out, the
  Profile button reads **🔑 SIGN IN TO YOUR PROFILE NOW** in green and Friends is hidden.
- [2026-11-13] **Loading cover** (`scripts/hub/boot_cover.gd`): the Viral wordmark over a dark mist with orbiting
  dots, on its own CanvasLayer under the root, covers app start, every game launch and the return to the hub until
  the window stops changing (min 0.7 s, max 4 s). Landscape home crops the background art so its skull sits behind
  the wordmark (`Brand.Backdrop.follow`), never two skulls.
- [2026-11-13] Hub decoration: embers + slow smoke (`hub_fx.gd`), off with Options > Display > ✨ Menu animations
  (`Settings.menu_fx`) or Reduce motion.

### 2L. Layout D: the main menu [CURRENT since v0.43.0, 2026-11-20, owner]
Replaces the hub home (§2 top bar + Continue card + 🎮 Games) and the Game Browser (§2a) as what the hub shows.
The Game Browser (§2a) was retired 2026-12-14 (owner; code kept in `reference/retired/hub_game_browser/`, no
`HUB_OLD_MENU` any more); the old home view stays in hub.gd but is not built. §2 / §2a describe that old menu.
Code: `scripts/hub/layout_d.gd` (+ `categories.gd`; tiles, the game card and the scroller are the Game Browser's
`game_tile.gd`, `game_detail.gd`, `touch_scroll.gd`). Tests: `tools/test_layout_d.gd` (headless),
`tools/perf_layout_d.gd` (window: switch / rotation timings), screenshots `tools/shot_layout_d.gd` → `docs/screens/hub_layout_d/`.
- **Rail** (left, full height), top to bottom: **Profile & settings** (pinned; avatar + name, or 🔑 Sign in; opens
  Options as a layer) · divider · **Search** · **Home** · **Favorites** · divider · the categories of
  `scripts/hub/categories.gd`, in its order. A category with fewer than `MIN_GAMES_TO_SHOW` (= 6) live games is
  hidden (Puzzle / Action / Sports at launch: intended). **A game in the "In development" category (`dev`, testers
  only) shows ONLY there** [owner 2026-12-14]: never in another list (New, Recently updated, Continue playing,
  Favorites, the banner, search, the Multiplayer screen). `Catalog.is_dev()`; `layout_d.gd` `_listed()`. The selected item: tinted, accent bar on its left.
  Phone: icons only (long-press shows the name); tablet / PC: icon + label, rail as wide as the longest label
  (160-250 dp). Phone landscape: the list scrolls under the pinned Profile, a fade + chevron says there is more.
  **Auto-hide** [owner 2026-11-21]: 15 s (`RAIL_IDLE`) with no touch on the rail → it slides away and the games
  take the full width (one re-layout, the first time). Then a press within 24 dp (`EDGE_DP`) of the left edge
  dragged toward the centre pulls it back (it follows the finger; let go past a third = open) **over** the games,
  and it slides away again after 15 s idle, or **3 s after the pointer leaves it** (`RAIL_LEAVE`: the mouse moves
  off it, or a tap lands on the games; owner 2026-11-21). While it is out over the games the view's title (a
  category's name, "N games") moves right so the rail never covers it. While it is away the left edge shows a glowing line that pulses, with
  ripples leaving it toward the centre every 1.2 s (`edge_hint.gd`; still line only with Reduce motion or Menu
  animations off). [owner 2026-12-15] The ripples are wavy lines down the edge, not half circles, and the hint
  fades out as the menu opens and back in when it closes. **Options > Display > Side menu style**: **Auto-hide** (default, labelled "new" in its hint) or
  **Always shown** (the 0.43.0 rail, never hides; `Settings.rail_fixed`). Switching back to Auto-hide: the rail goes
  3 s after Options closes, so the change shows (a dialog / Options up re-checks every 3 s). PC: the
  mouse pushed against the left edge opens it; keyboard / pad focus on the rail opens it and keeps it out.
  Not while Options, a dialog or the game card is up. Tests: `tools/test_layout_d.gd`.
- **Device class** from the screen's SHORT side in dp, never from pixels or orientation: phone < 600 dp ≤ tablet
  < 1000 dp ≤ PC; a desktop OS window of 600 dp or more counts as PC. dp = pixels × base ÷ the reported dpi, base 160
  on Android / iOS apps, 96 on Windows **and in every browser** (a browser reports 96 × devicePixelRatio; with 160
  an iPhone in Safari came out 655 dp = tablet, fixed 2026-11-21; `short_side_dp()`, tested). It doesn't change on rotation; the layout
  follows the orientation. Sizes are in dp, so text size 1.0-1.4 grows only the text. Fake a device for
  screenshots with `HUB_DEVICE=phone|tablet|pc` + `HUB_DP_SHORT=<dp>`.
- **Home**, top to bottom: **Featured** banner (manifest top-level `"featured"`: game ids, auto-advances every 5 s,
  ‹ › arrows / swipe, ▶ Play; phone landscape: banner left of the next row) · **Continue playing** (recently opened,
  newest first) or, on a first launch, **Start here** (manifest top-level `"starter"`) · **New** (per-game `"added"`,
  newest first) · **Recently updated** (pack `"updated"`; becomes "Popular this week" once Supabase counts plays)
  · **★ Favorites** (when any) · then **one row per shown category**, in `categories.gd` order (owner 2026-11-21:
  fills the phone screen; their **See all ›** opens Favorites / the category grid itself).
  A row shows up to 10 tiles (phone portrait 3 visible, tablet portrait 5, else 6-8, the next one peeks out) and
  **See all ›** opens the full list as a grid with "‹ Home".
- **Category / Favorites / See all**: a grid with a header "<name> · N games" (always counted from the list,
  never typed). Columns: phone 3 (landscape 5-6), tablet 4 (landscape 5-6), PC 5-8.
- **Search**: one field (placeholder "Search N games"; matches every word against the EN + ES name, the category
  and the tags in EN + ES) + chips **Multiplayer** (tag `multiplayer`), **Quick play** (tag `quick` or `quick: true`),
  **Offline** (tag `offline` AND downloaded: playable right now with no connection). PC: the field takes focus;
  phones: no surprise keyboard.
- Tap a tile = the game card (picture, title, ★, category · age, description, modes, ▶ Play = the hub's usual
  age / update / store / download / launch flow); long-press = ★ favourite. Back (Android / Esc / B): card →
  Home → leaves the app. Keyboard / controller: the first arrow focuses the rail; tiles show a focus ring; Enter / A
  opens, Esc / B goes back.
- **Smooth**: views are cached (Home + the last few, `MAX_PARKED` = 4, parked off-screen) so going back is instant;
  the first categories build in the background after Home shows; a new grid builds half a screen at once and the
  rest a few tiles per frame; tile pictures load on a worker thread, only near the screen. Rail switch to a built
  view ≈ 2-3 ms on a PC (`tools/perf_layout_d.gd`); keep a first-time category under 100 ms there.
- **Options > Display > Games menu look**: **Standard** or **Superlite** (code-drawn logos and teasers instead of pictures, each logo drawn once into a cached picture, `GameArt.logo_texture`; a game with no drawn logo shows its real tile and preview pictures [owner 2026-12-15]).
  (Sliding / Grid belonged to the retired Game Browser.)
- **Manifest fields** (since 0.43; older apps ignore them and keep reading the old `categories` groups):
  per game `"category"` (one id of `categories.gd`; missing = Arcade + a check warning), `"tags"` (lowercase
  words: `multiplayer`, `online`, `offline`, `quick`, `original`...), `"added"` (YYYY-MM-DD, from git history for the
  first 130); pack entry `"updated"` (YYYY-MM-DD, stamped by `hub.py bump-pack`); top level `"featured"` and
  `"starter"` (live game ids). `hub.py new-game` writes the per-game fields.
- **Lint** (`hub.py check`, `lint_layout_d`): every live game's category is a known id (missing = warning), tags
  are lowercase words, `added` / `updated` are real dates, `featured` / `starter` name only live (not archived) games.

### 2a. Game Browser [CURRENT since v0.30.0 — except ratings, "Top rated", "New", Newest sort, size badge: no data yet]
- Search box + **Filters** button (chips and sort fold away until tapped; shows "Filters (N)" while any are on) + filter chips: Single player · Same phone · Online · Party · Category ▾ · Top rated ·
  Never played · Downloaded · Favorites · New.
- Sort: A–Z · Recently played · Rating · Newest.
- Ratings: show stars only for well-rated games; **never surface which game is rated worst**.
- Tile: landing art thumbnail, title, mode icons (Options > Display > Game mode icons hides them; owner 2026-12-15), downloaded/size badge, trial-days/owned badge (from `store.gd`).
- Drinking Games category is **archived** (hidden everywhere; see `HUB_V2_PLAN.md` §6; 8 games, incl. Spin the Bottle
  and Would You Rather). No live game may reference alcohol, **except Turned** (owner decision 2026-10-23): alcohol may appear there only as a story location (a bar) and never promoted. Turned's manifest `content.descriptors` must then include `alcohol_reference` and the Play/IARC answers must match (`python tools/rating_report.py`).
  **Why the rule exists (owner, 2026-10-26):** the Drinking Games made drinking the *consequence* of play, almost obliging the player to drink. That is what is banned: drinking as a mechanic, penalty, reward, dare or goal; text or art that urges anyone to drink or to drink heavily; alcohol brands or labels; marketing built on drinking. **Incidental scenery is fine:** a plain glass with an amber drink on a casino or lounge table is just a prop, it tells nobody to drink (e.g. the Poker revamp art). Keep such props in the background, never a feature, never labelled, never tied to gameplay. Follow local laws, be smart, be responsible. If a prop makes a game's rating questionable, run `python tools/rating_report.py` and tell the owner.

**[RETIRED 2026-12-14: replaced by Layout D §2L; code in `reference/retired/hub_game_browser/`]** **Game Browser look (since v0.37; the old accordion list is retired).** Options > Games menu look: **Sliding** (default) or **Grid**. Both: full-screen art, `← Hub` top-left, 🔍 + Filtros, Continuar jugando first (ONLY the last game played; hidden when empty), ★ Favoritos second, then every manifest category with its count, in alphabetical order of the name shown (Spanish names sort in Spanish, "In development" last; `Categories.ids()`, since 2026-11-30). *Sliding*: a category bar and ONE strip of 16:9 tiles at the bottom (‹ › arrows in landscape, drag + momentum + snap, wheel, edge fades, next tile peeks). Opening Games shows the hub landing art; choosing a category crossfades the background to that category's art (`media/hub/categories`); selecting a game NEVER changes the background. *Grid*: every game in a grid divided by category. Tap a tile = detail (title + ★ favourite toggle, the version line under the title (`Catalog.version_text`: "Version N", or the newer version waiting and how to get it; since 2026-10-25), category · age, description, mode badges, ✕ Back, ▶ Play, the game's picture at the right; a card over the grid in Grid look); tap again or ▶ Play opens the game; long-press = favourite; Android back closes Filtros, then the detail, then leaves. Search/Filtros results: a "Results" tab / heading. [2026-11-13] Third look **Superlite** (`hub_layout = "lite"`): the Grid with no image files anywhere in the hub (code-drawn logos, gradients and mist only). Grid category headings fold / unfold on tap. Sliding rows: portrait bar + tiles x1.25; landscape bar text x1.15, tiles x1.05. A locked game (age bracket or Options > Safety) stays listed, greyed out under a drawn padlock, and can't be opened. The hub screens follow the sensor (`Orientation.lock_sensor()`): landscape = text over a left gradient; portrait = text above the bars. A downloaded game with a newer published pack shows 🔄 on its tile. Tile picture order: manifest `tile_art` (real art) > the game's code-drawn logo on its category-colour gradient (`scripts/common/game_art.gd`, since 2026-10-13) > `media/hub/game_art/<id>/tile.webp` placeholder (320x180; `hero.webp` is no longer used) > emoji on the gradient. The enlarged picture in the detail view is the manifest `hero_art` picture when the game has one (the owner's 16:9 preview art in `media/hub/game_art/<id>/hero.webp`, rounded frame, cover-cropped; since 2026-11-05), else the code-drawn teaser (`GameArt.draw_teaser`); no teaser = the bare logo/emoji on a transparent box. Optional manifest `desc` / `desc_es`. Code: `scripts/hub/netflix_browser.gd` (+ category_bar, game_strip, game_tile, game_detail, touch_scroll, hub_art, hub_look).

### 2b. Profile [CURRENT since v0.30.0 — ownership waits for the store; Delete account needs docs/delete_my_account.sql run once]
Nickname, avatar, hub-wide stats (games played, time, wins), achievements across all games, ownership /
subscription status, account (sign in/out, sync, delete account), language.
- [NEW 2026-10-29, owner] **The hub avatar carries into games.** A game with a player avatar (its own player,
  seat, piece or character) uses the hub profile avatar, if applicable. A game without one ignores it.

### 2c. Friends [NEW]
Friend list with online status, requests, add by username or friend code, invite to a game (pick game →
goes through that game's multiplayer setup), recent opponents, pending invites (accept → game Landing → lobby).

### 2d. Options (app-wide) [CURRENT since v0.30.0 — Storage + Credits added; 🎵 Music on/off + volume since v0.33.0]
Sound on/off + SFX volume, **Music on/off + volume** (new), vibration, UI theme (light/dark), text size,
language, notifications (invites), rotate screen, keep screen on, **Game updates** (since 2026-10-25: "Check for
game updates" fetches the live manifest, lists every downloaded game with a newer pack (v old → v new), then
"Update N games" downloads them one by one; games opened this session update after a restart; About's "Check for
updates" also runs it; not on the web build), **Storage** (downloaded games + version + sizes, 🔄 = update waiting,
delete), account & privacy, About / Credits / Licences (renders `CREDITS.json`).
[2026-11-13, owner] **Order and shape:** every section is a collapsible card, in this order: Profile, Friends,
Notifications, Display (text size, theme, language, menu look, menu animations, reduce motion, intro video, keep
screen on, Skull mode), Audio (now playing + ⏸/▶ and the sound options), Vibration, **Safety**, Updates (app +
games), Storage (incl. "Free up space"), About (Facebook, YouTube, ✉ Contact us, 🐞 Report a bug = a mailto with
version, device and the log tail; nothing is uploaded; Game ratings explained, Help, Terms, Privacy, Credits).
**Safety** (all off by default, on this device only): highest age rating (slider), hide the occult (`Catalog.SAFETY_IDS`;
also keeps Skull mode off), gambling, horror, violence (manifest `content.descriptors` + ids), no online play
(no lobby, invites or Friends), hide other players' names on leaderboards. Permissions are asked only by the
game that needs them (camera in Trace It), never at hub start.
**Safety lock** [NEW 2026-12-14, owner]. Options ▸ Safety offers 🔒 **Lock with a PIN** (4 digits, typed twice; off by
default). While locked: turning any Safety switch **off** or raising the age limit asks for the PIN; turning switches **on**
or lowering the limit never asks (tightening is always allowed); turning the lock off asks too. Skull mode stays off while
"Hide the occult" is on, and the section shows "🔒 Locked". After 5 wrong PINs the next try waits 1 minute. **Forgot PIN:**
a grown-up check (a number written in words, typed in digits) clears the PIN and leaves every Safety setting as it is;
clearing the app's data also clears it. The PIN stays on this device only (`settings.json`, salted SHA-256, never the
digits), not on the account, never sent. It is no promise of child safety: no "parental control" wording in the store
listing. Built in `settings.gd` (`set_safety_pin` / `check_safety_pin` / `safety_loosens`) + `scripts/hub/safety_pin.gd`;
test `tools/test_settings.gd`. Hub-side only: ships with the app, packs need nothing.

## 3. Game Landing page [NEW — replaces "Home screen per game"]
**[CHANGED 2026-12-07, owner — menu overhaul; overrides the older lines below where they disagree]**
- Landing icons: **🏆 RECORDS + ⚙ OPTIONS only**. The separate 🏆 Leaderboards · 🏅 Achievements · ❓ How to Play
  buttons become **one 🏆 RECORDS** destination (tabs: Leaderboard · Achievements · Stats, §3a).
- Resume and Quick Play merge into **one dominant PLAY** (Resume when a save exists, else Quick Play), showing context ("Level 28").
- No tagline on the Landing (it lives in the store listing / How to Play).
- ❓ How to Play: auto-shown on first play (GameInfo already does the first-play pause); reachable from Pause and Records.
- Budget and all other screens: `.claude/skills/menu-redesign/SKILL.md` §3 (carousel rules §2, process §6).
  Games not yet redesigned keep their current Landing until they are touched (no sweep across games).

Older text (kept for games not yet redesigned):
Built with the **Landing kit** (`home_kit.gd`, copied into every pack; see N7) [CURRENT since 2026-10-06].
Contents (show only what applies to the game):
- Per-game hero artwork (one per skin), title, short tagline. [CURRENT 2026-10-07] Kit config `"art":
  "res://games/<id>/landing_bg.jpg"` fills the Landing behind everything (cropped, darker toward the bottom;
  the subtitle gets an outline). First: Neon Blast and Sky Strike (one shared owner image, a copy in each pack).
  [NEW 2026-10-20] Art with the title painted in sets `"art_title": [top, bottom]` (the title's band as fractions
  of the art's height): the kit hides its own title (and the drawn `logo`, which would sit on the painted letters) while that band is on screen and puts the tagline just
  under the painted title; when the crop cuts the band off (sideways), the kit's title shows. First: Evolution.
- [NEW 2026-11-13, prototype] A game may lay the Landing out differently: kit cfg `"landing": "orbs"` + `"landing_style"` (round,
  uneven, floating buttons; the ways to play along the bottom). Same actions and nav rules (N1-N7); `docs/claude/landing-styles.md`.
- [NEW 2026-11-13, owner] Menu styles, reference only: `docs/MENU_STYLES.md` (S1-S18; S12-S18 added 2026-11-30). A new game picks one (not used by the last 2
  games) and notes it in its `<id>_game.gd` header; when editing an existing game, offer the owner a style change. Same items and nav rules.
  Optional smoke/glitter obey ⚙ Options ▸ ✨ Effects (Reduced), app-wide. First: Tarot of Destiny.
- [NEW 2026-12-15, owner] **Repeated styles in a big category.** Pick a style no other game in the category uses while one is
  left. Once every built style is used there (Puzzle & Board reached that on 2026-12-15: 17 built styles, ~40 games), a style
  may repeat when the game has its own palette, its own title font and its own art, and the style is not the one used by
  the previous 2 games audited or changed. Record it in `docs/audit/layouts.csv` as "(kept; also <other game>)".
  Only pick styles that are built (`MenuStyles.STYLES`; S5 Ornate Scroll is built as `"scroll"` since 2026-12-18).
  `hub.py check` fails on a cfg `"landing"` its style file does not build (it used to fall back to the stacked buttons).
- [NEW 2026-11-20, owner] A **minimal Landing**: only Resume / the one way to play / ⚙ Options / ← Hub on screen; 🏆 🏅 📊 ❓
  move to the top of ⚙ Options ("More"), one tap deeper (the style's `options()` hook). First: Beached (`wilson_landing.gd`).
- **Resume** (only if a save exists) · **Quick Play** (last-used mode + difficulty).
  A game whose save is one lasting world rather than a paused round may call the line **Continue** (cfg `"resume_label"`; owner 2026-12-13, Stonewater). Everything else about it stays the same.
  [NEW 2026-10-14] A game where starting a new game deletes the save (story games: Last Shift) sets kit
  `"quick_with_save": false`: no Quick Play while Resume shows (Resume is the 1-tap then, N6), so one wrong tap
  can't throw away a long run.
- [NEW 2026-10-14] Kit `"compact": true` for games whose key art should stay visible (owner: "keep those menu
  options small, or in trees"): small buttons in a column on the left, the More cards folded behind one
  "☰ More" button, the art veiled only behind the column. Same buttons and navigation as the full Landing.
  First: Last Shift.
- **Single player** · **Multiplayer**.
- [NEW 2026-10-24, owner] A game's **own ways to play** may sit beside them as big Landing buttons (kit
  `"play"`): one either opens a card over the Landing (`"card": true`, e.g. a lesson list) or starts play;
  it doesn't change Quick Play. First: Chess's 📚 Lessons and 📅 Daily Lesson (owner: on the Landing, not
  inside Single player).
- [NEW 2026-10-24] A game's own cards (shop, lesson list...) use the kit's `card()` / `show_card()`, so they get
  🏠 Home / ‹ Back and Android back like the kit's own (N2, N4).
- **🏆 Leaderboards** · **🏅 Achievements**.
- **❓ How to Play** (Goal / How / Tips / Stats — from GameInfo).
- **⚙ Options** (game).
- **← Hub** (only here — rule N1).
- Trial/purchase state from `store.gd` (badge + paywall entry) when the game is locked.
- Exceptions: Sudoku and Voodoo IQ may keep custom visuals but must expose the same buttons and obey §1.
- Back-compat: packs check `ResourceLoader.exists(LANDING_KIT_PATH)`; on older APKs fall back to the old Home kit.
  If a pack truly needs a newer APK: `"min_build": <BUILD_NUMBER>` on its `games` entry in `manifest.json`.

**Menu review [ADDED 2026-12-07]** (menu-redesign skill §6-§7a): a redesigned menu is reviewed on its contact sheet. Measured
layout blockers come first and are fixed before any reviewer round: MENU007 text that does not fit its box, MENU008
tap targets under 48 dp, MENU009 overlapping buttons, MENU010 a title under 4.5% of the screen height (a title
picture counts when it is a TextureRect named `TitleArt`, at 0.7 of its height [2026-12-14]) (`hub.py
contact-sheet` prints them; `check` warns). Then at most 2 independent review rounds; a screen passes with no
blockers; leftover nits go to the owner. Carousel menus build on the shared `menu_carousel.gd` (docs/claude/menu-carousel.md). Tiers [ADDED 2026-12-08]: simple games
use the stock carousel (no bespoke screens, one review round); only flagship games get bespoke screens (skill §6 step 0).

### 3a. RECORDS [CHANGED 2026-12-07 — replaces 3a/3b as separate destinations]
Leaderboards, Achievements (§3b) and Stats are **tabs of one Records screen**. Existing rules for each tab unchanged.

#### Leaderboards tab [CURRENT → extended]
- Every game with a score/counter has 🏆 (Everyone / Friends). Lower-is-better games use a growing counter.
- [NEW] Boards split by mode and difficulty where it changes the score meaning. Pin "your rank" row.

### 3b. Achievements [CHANGED] (a tab of 🏆 Records, §3a)
- Filter: **All / Earned / Locked**. Progress bars for counters. Hidden achievements show "???" until earned.
- Generic badges come free from GameInfo stats; game-specific ones in `<id>_help.gd`.
- [NEW 2026-10-28, owner] A game offers **at most 1000 achievement points** (Viral XP) in all: generic badges +
  `ACHIEVEMENTS` + `CHALLENGES` (repeatable ones x 10). `hub.py check` adds them up (`game_xp`) and warns;
  games already over it are trimmed as each is touched. The server's own cap stays 1500 as a safety net.
  [NEW 2026-11-08] Trim with `NO_TIER_BADGES := ["stat", ...]` in `<id>_help.gd` (those counters get no
  generic tier badges, app v0.40+; badges already earned keep their XP) and/or an explicit lower `"xp"` on the
  game's own badges (works on any app). `hub.py check` counts both.

## 4. Single-player setup [CHANGED 2026-12-07]
**One decision per slide**, ≤ 4 options each, no vertical scroll, max 2 slides before play (N6). Remembers last choice (feeds PLAY).
Settings that don't change the rules (colour-blind palette/shapes, colour names, skin, sound) are **not** setup choices → Options (§7).
(Old rule, retired: "One screen: pick mode → difficulty → mode options → Start.")
Mode vocabulary (use these names/strings so i18n and leaderboards stay consistent; offer only what fits):
Classic · Campaign / Levels · Time Trial · Survival / Endless · Zen / Practice (no score) · Daily Challenge ·
Vs CPU · Custom. Difficulty: Easy · Normal · Hard (+ Expert where meaningful).
[NEW 2026-10-24, owner] A game that teaches may call its daily puzzle **Daily Lesson** and its levels
**Lessons** (Chess); same date seed for everyone, points once a day, a streak.

## 5. Multiplayer setup [NEW]
- **Local**: pass-and-play / same screen; player count + names (party games).
- **Online**: Invite friend · Create room (shows code + share link + QR) · Join with code · Rejoin current match.
- Then mode / difficulty / rules: host chooses, guests see them read-only.
- Online games **rejoin** instead of resuming locally [CURRENT].
- Join links: `https://<domain>/j/<CODE>` → Android App Link into the app; fallback page sends to the Play Store.
  [CURRENT since v0.31.0, no domain yet] The lobby shows the room code, a QR of
  `https://voodoo-nicolas.github.io/voodoo-game-hub/j/?g=<id>&c=<CODE>` (GitHub Pages, `docs/j/index.html`: code +
  how to join + get the app, EN/ES) and 📋 Copy invite / 💬 WhatsApp (wa.me share link). QR: `scripts/common/qr.gd`
  (pure GDScript, level M, versions 1-6, checked with OpenCV via `tools/test_qr.gd`). App Links wait for a domain.

## 6. In-game: pause / exit / resume [CURRENT → extended]
- Visible pause button inside the safe area.
- [CHANGED 2026-12-07] Pause menu: **RESUME (dominant)** · Restart · 🏆 Records · ⚙ Options · 🏠 Home; ❓ How to Play and
  📸 as small corner icons; helps (§17) stay. Gameplay stays visible behind, blurred/dimmed.
  (No Hub link — rule N1.) Online matches: same menu without Restart, game keeps running, "Leave match" replaces Home.
  Old list (games not yet redesigned): Resume · [helps, §17] · Restart · How to Play · 🏆 Leaderboard · 📊 Stats · 📸 Screenshot · ⚙ Options · 🏠 Home.
- Save on pause/exit with `SaveUtil`; Resume appears on the Landing.
- [CHANGED] **The floating ⚙ SettingsDrawer is removed.** Its items moved: How to Play, 🏆, 📊, 📸 → pause menu;
  🔊 Sound, 📺 Rotate → Options; 🏠 Hub → dropped (rule N1).
- [CURRENT 2026-10-06] Every Landing-kit game: the kit frees the drawer the game still adds. Sudoku and the IQ Test
  (custom screens) still show it until they get the same pause menu.
- Back-compat: old packs still call `add_child(SettingsDrawer.new())`, so `settings_drawer.gd` stays in the APK as a
  **no-op stub** (keeps the class name, builds nothing, `queue_free()`s itself) until every pack is migrated.
  Never delete the class while any published pack references it.

### 6b. Game-over / result screen [NEW 2026-11-20]
- Must fit a 360-dp-wide phone at text scale 1.4: every label in it uses `autowrap_mode = AUTOWRAP_WORD_SMART`
  (put stats on their own line), no button wider than the screen minus margins.
- Must not hide how the game ended for good: offer a way to see the board (dock the card at the bottom, or a
  "👁 See board" button that hides the card and leaves a "📋 Results" chip to bring it back).
- Safety net: on APK ≥ 0.41.1 `game_info.gd` does both automatically for any visible full-screen dim card holding a
  `PanelContainer` when the game reports its end (`result()`, `celebrate()`, `add("Games played")`). New games
  should still get it right themselves — older APKs don't have the net.
- **Win presentation [NEW 2026-12-02, owner]** — one thing at a time, never ~10 stacked:
  - Default win: a short word at the top ("You win!" or a random Victory! / Great job! / Congrats! / Good job!)
    plus the options card. No confetti, no flash, no light rays.
  - Confetti + light show only when the player failed that level more than 5 times before winning. Level games
    call `info.level_start(n)` at every try (guard `info.has_method("level_start")`); `result("loss")` or
    `info.fail()` counts a failed try; `celebrate()` reads and clears it (`stats._fails`).
  - A badge unlocking at the same moment wins: only the achievement toast, no word, no show.
  - Options card (stars, level, Next level / Play again / Home / Map): small (~3/4), rounded, docked bottom-right
    inside the safe area, slides in from the edge, no dim over the board. `game_info.gd` docks any end card it
    finds (meta `keep_center` opts out); a game drawing its own word sets `info.set("show_word", false)`.
    Reference: Archery Master. `hub.py todo` item `level_fails` lists level games still to adopt it.

## 7. Options: global vs per-game [CHANGED — resolves a conflict]
App-wide settings stay in the `Settings` autoload (one source of truth). The game Options screen shows
them too, but editing them changes the global value. Per-game items are stored per game.

| Setting | Scope | Notes |
|---|---|---|
| Sound on/off, SFX volume | Global | `Settings` + `Sfx` groups |
| Music on/off, music volume | Global | `Settings` sound group "music" + the `Music` bus [CURRENT since v0.33.0] |
| Vibration | Global | |
| UI theme light/dark | Global | applies to menus/chrome |
| Text size (1.0–1.4) | Global | `Settings.content_scale_factor` |
| Rotate screen, keep screen on | Global | |
| Notifications (invites) | Global | |
| **On-screen controller** (layout, look, size, opacity, handedness) | Global (`user://pad.json`) | Only for games on the shared Pad (`scripts/common/pad/`, `docs/claude/pad.md`). The kit's Options shows "🎮 Controls" for every game with a Pad in its scene (group `viral_pad`; `_pad()` still overrides), with opacity, Show joystick / Show buttons (§19a, 2026-12-14). Default layout stick + 4 buttons, shooters twin sticks, no D-pad. [NEW 2026-10-23] |
| **Skin: Classic / Voodoo** | Per game; **default = Classic** (global "Voodoo mode" switch can flip all games) | §9 |
| **Default difficulty / mode** | Per game | feeds Quick Play |
| Game-specific toggles (hints, timer, auto-complete…) | Per game | declared by the game: kit `"options"` adds the game's own section to ⚙ Options (after Look) [NEW 2026-10-24; first: Chess's Show on/off per info panel, all on by default] |

## 8. Layout [CURRENT]
- Everything inside the safe area (camera cutout ≈ 24 units top). Nothing important clipped.
- Fit viewport width, not a fixed 720. Landscape scales 1280/720. Test at text scale 1.0 and 1.4.
- [NEW 2026-12-15, owner] **Never size a game board from the width alone**: cap the cell/tile size by the height left
  after the HUD too, and check a PC window (~1540 x 720). `hub.py check` warns (board width lint); a size that really
  follows the width only (one row) carries `# width-only ok: <reason>` on its line.
- [NEW 2026-12-07] Navigation screens never scroll vertically (exceptions: level select horizontal, Options).
- [NEW 2026-12-07] Every menu screen follows the carousel rules in the menu-redesign skill §2; screens register with
  the Landing kit (`register_screen(id, type)`) and `hub.py check` lints them (MENU001-MENU006);
  `hub.py contact-sheet <id>` renders them for review.

## 9. Skins & art [CHANGED — "games hard-code dark only" is retired; CURRENT for 4 pilots since 2026-10-06]
Every game ships two skins when feasible. **Classic mode is the default**; Skull mode is opt-in. Classic always uses the
game's traditional colours (it does not follow the app's light/dark theme; only menus do).
- [NEW 2026-10-29, owner] **Display names: "Classic mode" and "Skull mode".** Skull mode = the neon colours, skulls and
  other effects added in. Code id stays `voodoo` (saves and manifests use it; renaming needs owner OK).
- [NEW 2026-12-15, owner] **Games without a Skull mode**: a game whose own look already is skulls and bones all the
  way through ships one look and no Skull mode. Listed with the owner's reason in `hub.py` `NO_SKULL_MODE` (`todo`
  stops asking). First: DEATH ("skull mode is not necessary. its all skull mode!").
- **Classic mode**: the normal classic visual theme, the game's traditional look (e.g. Solitaire = red/blue card backs, white faces, green felt).
- **Skull mode**: neon on near-black, per `reference/art/ART_STYLE.md`; pieces → skulls/bones, card backs →
  voodoo doll, accents → owner-provided **Lips** motif (`media/common/art/lips.*`, pending delivery).
- [CHANGED 2026-10-06] Implemented in the Landing kit (copied into every pack, like N7) rather than an APK-side
  `skin.gd`/`SkinDef`: `HomeKit.CLASSIC` colour tokens, ⚙ Options → Look (per game, saved in `user://landing_<ID>.json`),
  the game's `_set_skin("classic"|"voodoo")` re-skins in place; `_current_skin()` for a game that kept its own choice;
  older `_set_voodoo(on)` games still work. Games declare `"skins": ["classic","voodoo"]` in the manifest.
  Guides: `reference/art/skins/CLASSIC.md`, `VOODOO.md`. (Was: Implemented through a `SkinDef` resource (colour tokens + texture overrides), APK-side `skin.gd`   (evolution of `voodoo.gd`: load, don't preload). Games declare `"skins": ["classic","voodoo"]` in the manifest.)
- [NEW 2026-10-06, owner: "less rainbow"] The kit's own screens (Landing, setup, Options, pause, cards) use **one
  neon-blue button colour** (`HomeKit.BUTTON`), green (`HomeKit.GO`) only for ▶ Start / Resume; a game's per-mode
  `"color"` and `choice_row` colours are ignored there. Picked / pressed buttons keep white text. The retro-arcade
  Classic filter covers the game, never the kit's screens (it turned their buttons into flat blocks and wiped out
  the picked button's text).
- [NEW 2026-10-07, owner] **Default backgrounds** (Landing + play) for a game with no art of its own: the **green felt**
  photo for every card game (`HomeKit.FELT_GAMES`), the **dark leather** photo for every other game. Both in the APK
  (`media/hub/backgrounds/felt.jpg`, `leather.jpg`; kit `bg_texture()`, used by the Landing and `backdrop()`); on an
  app without them the kit keeps the flat colour + grid. A game with its own `"art"` keeps it.
  [NEW 2026-10-07, owner] **Arcade games never take the shared felt / leather**: each keeps a background of its own
  (`HomeKit.OWN_BG_GAMES` = the manifest's Arcade + Adventure categories; `hub.py check` fails if a new arcade game is missing).
- [NEW 2026-11-17, owner] **Poker has its own backgrounds** (exception to the shared felt above): its table,
  game menus, Career and Stats sit in the look's casino room (the owner's table art, a slow drift, a wandering
  light, a vignette, a few dust motes; `video_poker_fx.gd`, motion off under ⚙ ✨ Effects Reduced). Poker stays
  in `FELT_GAMES` so older packs keep working; the felt is simply not used by its screens. Poker's own screens
  (game picker, per-game menus) may use game tiles in the look's felt and gold beside the kit-blue buttons;
  the kit's own screens keep one blue. Future Casino games may follow the same pattern (owner to confirm each).
- [NEW 2026-10-24, owner] Looks a game sells for points earned in play (Chess's 🛒 Shop: boards, piece sets) are
  **variants of the Classic look**; Voodoo keeps its own neon look. Points are per game, earned by playing
  (lessons, daily, wins), and the first item of each kind is free and owned.
- Readability: text contrast ≥ 4.5:1; colour is never the only cue (shape/icon too) — neon palettes fail
  colour-blind players otherwise.
- Art references library: `reference/art/` (`ART_STYLE.md` = the Voodoo skin's guide, `skins/CLASSIC.md`,
  `skins/VOODOO.md`, palette tokens, motif sheet; brand sources in `reference/art/brand/`). All art must be
  original or licensed (see `IP_AUDIT.md`).

## 10. Media libraries (3 tiers) [NEW]
Goal: players with many games download shared media once.

| Tier | Pack | `res://` root | Examples |
|---|---|---|---|
| 0 Hub | in APK | `res://media/hub/` | hub music (`res://media/hub/music/hub/`, hub screens only, rule below), UI stingers (prefer synthesized `Sfx`) |
| 1 Common | `media-common.v<N>.pck` | `res://media/common/` | menu music, win/lose stingers, skull/bone/doll/lips sprites |
| 2 Category | `media-cat-<cat>.v<N>.pck` | `res://media/cat/<cat>/` | cards: deck art, shuffle/deal/flip; word: tiles; arcade: lasers/explosions; board: piece clacks; dice: rolls |
| 3 Game | `<id>.pck` | `res://games/<id>/` | that game's hero art, unique sounds, its own music (`res://games/<id>/music/`, rule below; was "music: shared library only" until 2026-11-20). [CURRENT 2026-10-07] pack presets include `games/<id>/*`; the APK / HubOnly / TraceDev presets exclude `games/*`; `hub.py check` wants a CREDITS.json entry for every file there; images import Lossy (0.85) like the brand art |

Rules:
- Promote an asset to Tier 2 only when ≥ 3 games in the category use it; to Tier 1 when ≥ 2 categories do.
- Manifest: `media_packs` block (version, url, size, sha256) + per game `requires_media: ["media-common>=3", ...]`.
  `catalog.gd` downloads dependencies before the game pack and reference-counts them for Storage deletion.
- Never overwrite a mounted media pack (new filename per version; mount next launch).
- Audio: OGG Vorbis; music ~64–96 kbps with loop points; SFX synthesized via `Sfx` where possible (0 bytes).
- [NEW 2026-10-24, owner] **Recorded sound effects come from the shared sound library** `res://media/common/sfx/<set>/`
  (the Tier 1 root; catalog `docs/claude/sfx-library.md`, filled from the owner's `D:/dev/audio` by
  `tools/sfx_import.py`). Until media packs exist, **each game's pack carries the library files it names**: the game
  plays them with its `sound_lib.gd` copy (`SoundLib.play(self, "<set>/<name>")`, ids as full string literals) and
  `hub.py sync` adds exactly those files to its pack preset; the APK excludes the library. UI sounds (taps, results,
  alerts) stay synthesized `Sfx`. A game's own `games/<id>/` sound only when the library has nothing that fits.
  Existing games switch their synth action sounds to library recordings with their next update
  (`docs/claude/i18n-gameinfo-sfx.md` lists the swaps).
- [NEW 2026-10-24] A `CREDITS.json` entry whose `"file"` ends in `/` covers every file in that folder (one licence
  for a whole sound set); `hub.py check` accepts it.
- [NEW 2026-10-24, owner] **Ready-made sprites come from the shared sprite library** `res://media/common/sprites/<set>/`
  (catalog `docs/claude/sprite-library.md`, pictures `docs/claude/sprite-sheets/<set>.jpg`, filled from the owner's
  `D:/dev/sprites` by `tools/sprite_import.py`): space shooter, smoke/explosions, isometric dungeon and library,
  gothic / village / forest / dungeon / cyberpunk pixel art, anime and RPG characters, retro textures. Same rules as
  the sound library: the game draws them with its `sprite_lib.gd` copy (`SpriteLib.texture("<set>/<name>")`, ids as
  full string literals), `hub.py sync` puts exactly those files in its pack preset, the APK excludes the library, and
  the all-games builds (Web, WindowsTest) leave out the sets no game uses. Pixel-art sets need
  `texture_filter = TEXTURE_FILTER_NEAREST`. Arcade games keep their own look (§ skins); a library sprite is an
  option, not a requirement. Nothing with an alcohol reference goes in the library (the importer renames or leaves
  it out); sound and sprite set names never clash (`check`).
- [NEW 2026-11-18, owner] **Height-field land comes from the shared terrain generator** (`tools/templates/terrain_gen.gd`,
  copied by `hub.py sync` as `scripts/games/<id>/terrain_gen.gd` into every game that names it, like the kits in N7).
  Rolling, domain-warped hills over broad highlands and basins, full 0..1 height range; `max_slope` keeps every hill
  crossable, `remap_shares` keeps a game's share of water / walls fixed. Games pass their own knobs; never fork the
  generator into a game. Users: Thrust (hover_duel), Wolf Pack. Test: `tools/test_terrain_gen.gd`.
  [2026-12-12, owner: "make that terrain generator better"] More tools, all off by default so older maps do not
  change: `island` (coasts), `terrace` (plateaus), `fit(h, pins)` (bends the hills through a hand-drawn map: sea
  low, cliffs high, village flat), `flow(h)` (where rain gathers: streams, damp ground), `scatter(h, ...)` (trees /
  rocks / flowers in natural clumps by height, slope and a mask). A game with drawn maps keeps its own art and
  takes hills, damp ground and scatter spots from the generator (Hesperia: `game/ground.gd`).
- ~~[NEW 2026-10-07, owner] **Every game's music comes from the hub's shared library** (APK autoload `Music`,
  `scripts/common/music.gd`; CLAUDE.md "Music library"): a game picks a style (calm / lively / techno) and a track
  number, it never synthesizes or ships its own music. Real tracks are added to the library
  (`res://media/common/music/<style>/` or `res://media/hub/music/<style>/`), never to one game's pack.~~
  [CHANGED 2026-11-20, owner — replaced by the next rule; the shared library stays for games without own tracks]
- [NEW 2026-11-20, owner, APK ≥ 0.43.0] **Hub music and game music never mix or carry over.**
  - **Hub music plays only in the hub**: style `hub` (`Music.HUB_STYLE`), files in the APK at
    `res://media/hub/music/hub/` (loop on). Games can't ask for it (`play()` only takes calm / lively / techno).
    It fades out within 0.5 s (`Music.HUB_FADE`) the moment a game's scene opens (or the game asks for music, whichever
    is first) and resumes where it was when the player is back on a hub screen.
  - **A game may ship its own tracks** in its pack at `res://games/<id>/music/<name>.ogg` (namespaced, so packs never
    collide), credited in `media/CREDITS.json` like any game media (CC BY: shown with its link in Options → Credits).
    It plays them through `Music.play_stream(stream, owner, fade, then)` (🎵 switch, volume, pause dip, fade-out on
    leaving; `then` follows a one-shot). Each game keeps a `<id>_music.gd` helper that guards the call
    (`get_node_or_null("/root/Music")` + `has_method("play_stream")`); on older apps it stops their `Music` and plays
    the track on a player of its own, on the `Music` bus. Those games are set to `"off"` in `music.json` `"play"`, so
    an older app never starts library music over them.
  - Games without own tracks keep using the shared library (calm / lively / techno, next rule); the hub never
    shares a track with them.
  - Loop is set in the `.import` (`loop=true`); a one-shot (e.g. Beached's `tropoix_arrival`) has `loop=false`.
  - `hub.py check`: game music is `.ogg` under a real game id; hub tracks loop; no game script names
    `res://media/hub/music/` or another game's `music/`; every `play_stream(` call is guarded with
    `has_method("play_stream")`.
- [NEW 2026-10-07, owner] **Music is the exception to media packs: downloaded tracks.** The usual way to add a
  real track is **Viral Music Drop** (`tools/music_drop/`, run by the owner on the PC, no Claude): it converts to the
  rules below (OGG Vorbis ~96 kbps, −16 LUFS, true peak −1.5 dB), uploads the OGG to the GitHub pre-release
  `music-v1` and lists it in `media/music/music.json` with its genre and pace (slow / moderate / fast = calm /
  lively / techno). A phone downloads a track only when a game wants that pace / genre (`music_library.gd`), so no
  APK, pack or code change is needed per track. **A track's credit** (author, licence, source, AI tool + plan,
  "commercial use OK", proof in `media/licenses/music/`) **lives in `music.json` instead of `CREDITS.json`**;
  `hub.py check` checks it and Options → Credits shows it. Where music plays (per category / game: a style that
  plays by itself, genres, or off) is `music.json` `"play"`, set in the tool. Browser build: no downloads (GitHub
  release CORS), synthesized music only.
- Audio buses: Master / Music / SFX / UI. Music ducks under important SFX.
- Every asset has an entry in `media/CREDITS.json` (file, source, author, licence, URL, date). Allowed: own work,
  CC0, CC-BY (with credit shown in About). **Not allowed: NC or ND licences** (the app is commercial).
  AI-generated assets: record tool + plan; only use tiers whose terms allow commercial use.
- "Royalty-free" ≠ "no licence": keep the licence text/receipt in `media/licenses/` and check app/game use is allowed.
  Proprietary tracks need a written licence (or are owned by Viral) — file it there too.
- Music prep: encode OGG before import (Godot imports OGG without re-encoding, so the file size is what ships);
  music ~96 kbps stereo, set loop + `loop_offset` in the import settings; normalise loudness so tracks match
  (target ≈ −16 LUFS integrated).

## 11. i18n [CURRENT]
- Source of truth `tools/i18n/es.json` (EN string → ES). Generate with `python tools/hub.py i18n`
  → `strings_es.gd` (hub) + each game's `<id>_i18n.gd` (pack).
- Labels auto-translate when the string exists in `es.json`. Formatted: `tr("Score: %d") % score`.
- Never `tr()` data (names, stats, logic). All caps: `tr("Code").to_upper()`.
- New screens (Landing, setup, browser, profile, friends) add every string to `es.json` in the same commit.

## 12. Code patterns [CURRENT]
```gdscript
func _ready():
    Orientation.lock_portrait()            # or lock_landscape(); lock_sensor() (guarded: older apps lack it) when the layout fits both
    # ... build UI ...
    preload("res://scripts/games/<id>/<id>_i18n.gd").install(self)
    # No SettingsDrawer in new/migrated games — pause menu + Options come from the Landing kit.
```
- [2026-11-19] `project.godot` `window/handheld/orientation` stays `6` (sensor, an int). Any fixed value makes Android imply a required `android.hardware.screen.*` feature and Play restricts installs (build 56 pre-review). Orientation is locked per screen at runtime only. `hub.py check` enforces this.
Guarded calls into APK systems (packs run on older apps):
```gdscript
if info:
    info.result("win")          # "win" | "loss" | "draw"
    info.high(key, value)
    info.summary()
if voodoo:
    voodoo._set_voodoo(on)
if Auth.is_logged_in():
    Auth.reconcile_stat(key, value)
    Auth.submit_score(key, value)
    Auth.fetch_leaderboard(game_id, limit)
btn.set_meta("sfx", "win")      # every press plays "tap"; "" silences
if ResourceLoader.exists(ONLINE_LOBBY_PATH):
    var online = OnlineMatch.new(...)
    online.send_move(state_json)
```
- [NEW 2026-10-06] **The web build (iPhone / Safari) has no threads**: `Thread.start()` never runs its function
  there and `WorkerThreadPool` tasks block. Prefer no `Thread`; a game that needs one adds an
  `OS.has_feature("web")` branch that does the work in place (`hub.py check` enforces it). CLAUDE.md "Web version".

## 13. Shared systems (APK-side, reach every game with no game code) [CURRENT + NEW]
| System | File | Purpose |
|---|---|---|
| Auth | `auth.gd` | sign up/in/out, reset, sync, leaderboards; [NEW 2026-11-20, APK ≥ 0.43.0] **Remember me / quick sign-in**: "Remember me on this device" (on by default) keeps up to 5 accounts' refresh tokens in `user://known_accounts.dat`, encrypted with a device-bound key; the Account screen lists them first (tap → confirm card → signed in; the form folds behind "Sign in another way"). Signing out of a remembered account is local only (token kept); ✕ Forget revokes it on the server (`logout?scope=local`) and deletes it; account deletion forgets it. Never show a full email on that list (`Auth.email_hint`). Test: `tools/test_known_accounts.gd`. [NEW 2026-11-20, APK ≥ 0.43.0, owner: ask first] **Whose progress is on this device**: game saves are per device, not per account, so `user://progress_owner.json` records whose they are (an account, or a guest who played signed out). When someone else signs in and there is progress to give, every upload (`submit_score`, `push_stat`, `xp_report`, `save_game_progress`) is held until they answer Social's card "Add the progress on this device to NAME?". Yes = as before; No = the device's badges are never sent for that account and each leaderboard only gets scores beyond the device's best at that moment. Fresh devices are never asked. Test: `tools/test_progress_owner.gd` |
| Catalog | `catalog.gd` | manifest, download/mount packs, versions; [NEW] media deps + ref counts |
| HubData | `hub_data.gd` | ★ favorites, recently played, play time. [NEW 2026-11-20, APK ≥ 0.43.0] **Favorites follow the account**: `user_favorites` table (`supabase/migrations/20261120000000_favorites.sql`, run once), synced on sign-in, on every hub entry and on each ★ tap; the newest change wins (removals too); a guest's ★ join the account on first sign-in; another account's list on the device is replaced by the signed-in one's. No table / offline = device-only, as before. Test: `tools/test_favorites_sync.gd` |
| IntroVideo | `intro_video.gd` | Viral brand video when a game opens (N8); clips in `media/hub/intro/` |
| GameInfo | `game_info.gd` | How to Play card, first-play pause, results/stats |
| Sfx | `sfx.gd` | synthesized sounds, grouped volume |
| Music | `music.gd` [CURRENT since v0.33.0 — ducking under SFX not built] | the shared music library: styles, `Music` bus, owner fade-out, pause dip; every game's music |
| Settings | `settings.gd` | global options, safe area, landscape boost |
| Skin | `skin.gd` [NEW, from `voodoo.gd`] | Classic/Voodoo skins |
| Online | `online_match.gd`, `online_lobby.gd`; tables of 2-6: `online_table.gd`, `online_room.gd`, `online_table_lobby.gd` [NEW v0.39] | Supabase Realtime rooms, rejoin |
| Social | `social.gd` | friends, invites, online launch |
| Achievements | `achievements.gd` | generic + per-game badges, toasts |
| Lang | `lang.gd` | EN/ES picker |
| Store | `store.gd`, `store_billing.gd`, `paywall.gd` | trials, purchases, entitlements |
| Router | in the Landing kit (N7) | screens, N1–N7 rules, Android back |
| Landing kit | `tools/templates/home_kit.gd` → each pack | Landing, setup screens, pause menu, game Options |
| SettingsDrawer | `settings_drawer.gd` | **retired** — no-op stub kept only for old packs |
| Brand | `brand.gd` [NEW] | hub name, links, store text keys |

**User data and account deletion (since 2026-11-19, Google Play requirement).** Every Supabase table that
stores anything about a player must be listed in `supabase/functions/delete-account/handler.ts` (`USER_ROWS`)
and in `docs/ACCOUNT_DELETION.md` in the same commit that creates it. Deletion keeps nothing (owner
2026-11-19). The in-app path is Profile -> red "Delete account" at the bottom -> type DELETE; the web path is
`https://viralgamehub.github.io/delete.html`. Store products are subscriptions only; their ids live in
`Config.STORE_*` and `docs/BILLING.md`. The paywall always shows price, trial length, trial end date and
"cancel any time in Google Play".

## 14. IP / copyright [NEW]
No game may use a trademarked game name, logo, character, card/board art, or copied rules text.
Mechanics are fine; names and look are not. Full checklist: `docs/IP_AUDIT.md`. Every new or modified
game passes it before publishing.

## 15. Learning hook [CURRENT since v0.32.0, 2026-10-06 — except learning stats/achievements in Profile and bone labels]
- Built: manifest `"learn"` tags (60 games), the Game Browser's **🧠 Learn** chip, and `FACTS` in 55 games'
  `<id>_help.gd`: the Landing kit (and Sudoku's own Home) shows one as a "💡 Did you know?" card, a tap shows
  the next. Facts go through es.json like other text; only well-established, checkable facts.
"Learn by playing, never homework." If a game can teach something naturally, it should; if it can't, skip it.
- Each game declares its hooks in the manifest: `"learn": ["vocab","math","logic","memory","art","music","geo","science"]`
  (empty is fine). The Game Browser gets a **Learn** filter chip.
- Hooks live inside the mechanics, not bolted on: word games teach meanings and the *other* language (EN↔ES is
  built in); dice/cards show odds; puzzles name the logic technique used; drawing teaches proportion/colour.
- Never block play, never pop quizzes into arcade games, max one optional "Did you know?" per game over/loading screen.
- Voodoo skin may label bones (skull, femur, ribs…) as a light anatomy hook.
- Facts and translations must be verified; wrong "educational" content is worse than none.
- Track it: generic achievements for learning stats (e.g. "100 new words"), shown in Profile.
- **Do not market the hub as kids' education.** Google Play's Families policy then applies, and it conflicts with
  the Drinking Games category. Position it as "brain-boosting for everyone", rated for teens/adults.

## 16. Shared libraries first [NEW 2026-10-29, owner]
Share anything that more than one game can use. A game builds its own only when no shared piece fits, and
says so in its notes.
- **Art and design**: shared sprite library (§10, `media/common/sprites/`), shared backgrounds (§9), the
  Classic and Skull mode tokens (`reference/art/skins/`). One look per mode across the hub.
- **Sound effects and music**: shared sound library (§10, `media/common/sfx/`) and the shared `Music` autoload
  (§10, `music.json`). Synthesized `Sfx` for UI sounds.
- **Game engines and code**: the Landing kit (N7), the Pad controller (§7), `Auth`, `OnlineMatch` / `OnlineTable`,
  `Social`, `Achievements`, `GameInfo`, `SaveUtil` (§13). A game copies a shared template only through `hub.py sync`,
  never its own fork of a shared system.
- **Full gaming controller option, if the game can use one**: the on-screen Pad (§7, `docs/claude/pad.md`) is the
  shared controller. Physical gamepad support is [OPEN]: no shared input layer exists yet (`HUB_V2_PLAN.md`
  decides). Until then a game offers controller options only where it has a mode for them.
- A new shared piece goes in the shared folder the first time a second game needs it, not later.

## 17. Helps: hints, extra lives, skips [NEW 2026-11-08, owner]
Every game gives the player **helps**: a 💡 hint, ❤ extra life, ⏭ skip level, ↩ undo, 🎲 reroll... whatever
fits the game. Purpose: bring players back daily, without ads.
- **One pool per game, 3 max.** All of a game's helps draw on it. **One comes back 24 h after the LAST help was
  used** (using one restarts the clock), then one more every 24 h, up to 3. A game never played has 3.
- Shared code only: the Landing kit (cfg `"helps"`, `home.help_button()`, `home.try_help()`,
  `home.track_help_button()`; `HomeKit.helps_left(id)` / `use_help(id)` for games without kit screens).
  Stored in `user://helps.json` per game id. No game keeps its own hint clock.
- Each help is in the ⏸ pause menu with its count (or the wait) and in How to Play (🛟 Helps: what each does,
  plus the rule). A game may also put a 💡 button in its own bar. A help that can't do anything right now
  costs nothing ("No help needed right now").
  **Exception (owner 2026-11-16): Ink Ninja** has no pause-menu buttons and no Helps lines in How to Play: its 3 helps
  are extra lives that the game spends by itself when the last heart goes (`HomeKit.helps_left` / `use_help`, shown
  as the number beside the headband on the HUD).
- Online matches and scored tests never offer helps (they would change someone else's result or the score's
  meaning): Voodoo IQ is exempt. Party games with nothing to help with are exempt too; the exempt list is in
  `tools/hub.py` (`NO_HELPS`) with the reason for each.
  In-match **power-ups** that every player gets by the match's own rules (Camera Hunter: max 3 per match, extras to
  trailing players) are game mechanics, not helps, and don't use the kit pool (owner 2026-11-26).
- Cross-device sync and the anonymous "who sits at 3 / who waits" counter are not built (APP_BUILD_BACKLOG).

## 18. Cloud progress, level select, no level counts [NEW 2026-11-24, owner]
- Every game with lasting progress (levels, stars, unlocks, campaign) mirrors its progress file to the
  account with the shared kit `scripts/common/cloud_save.gd` (loaded guarded: older APKs stay local-only).
  On open and on sign-in the copy with the most progress (the game's own score: levels cleared, stars...)
  wins; ties keep the device copy. The in-play board save (resume) stays on the device.
  Games with nothing to keep beyond stats go in `hub.py` `NO_CLOUD_SAVE` with a reason (drops them from
  `hub.py todo`) [2026-12-01].
- Campaigns offer a level select over every level already reached; replaying an old level never lowers
  progress, and Continue / Quick Play always goes to the furthest level.
- Every game's GameInfo stats + badges (`user://stats_<id>.json`) sync too, merged key by key (counts and
  highs keep the bigger, times / fewest the smaller; cloud row `stats_<id>`). Test: `tools/test_cloud_save.gd`.
- Never state how many levels a game has ("300 levels!"): `hub.py check` warns (`lint_level_counts`) and
  each game drops the number when touched.
- **Game descriptions** [NEW 2026-12-19, owner, after Neon Blast's hub description said "72 levels"]: a
  game's description (manifest `desc` / `desc_es`, and any tagline or blurb) is **what the game is + what you
  do, in 1-2 short sentences, with no counts** (no levels, stages, mazes, puzzles, missions, worlds, holes,
  chapters...). E.g. "Fast-paced twin-stick shooter. Pilot a ship and destroy your enemies!" `hub.py check`
  fails on a count in any of those fields (`lint_description_counts`). How long one round is ("10 questions a
  round") is not a content count and may stay.
- 80 % alert: level games call `report_completion(done, total)`; the owner reads
  `public.completion_alerts` (migration 20261124000000). Adventure / story games (Turned, Beached, The
  Runner, Stonewater, Voyage of Aeneas, Adventure modes) don't report.

## 19. Owner additions, Dec 2026 [NEW 2026-12-14, owner]
### 19a. Controls: opacity and hide
- Every game on the shared Pad (`scripts/common/pad/`) shows 🎮 Controls in ⚙ Options (§7 row "On-screen controller"; this
  replaces "no game does yet"). It has: **UI opacity** slider 0-100 % (step 5, live preview), **Show joystick** on/off and
  **Show buttons** on/off, set independently. Global, stored in `user://pad.json`.
- Hidden or 0 % controls still work (touch zones stay live; keyboard / gamepad on PC keep working). The pause button is never
  hidden and never below 40 % opacity.
- Games with their own on-screen buttons (not the Pad) offer the same opacity slider when they are touched; moving them to the Pad
  is preferred (§16).
### 19b. Landing footer
- The Landing kit draws one small footer at the bottom of every game's Landing, inside the safe area, low contrast, never over a
  button: the small Viral skull logo (`res://media/hub/brand/viral_skull_gray.png`, a copy of `D:/Dev/hub/skull icon gray
  transparent.png`, ~28 dp tall), the age rating ("Ages 12+" from manifest `content.min_age`, the hub's own rating), the version
  ("v" + the installed pack's version) and the month-year the game was added (manifest `"added"`, shown as e.g. "Oct 2026"; EN/ES
  month names). No separate `rating` / `created` fields (2026-12-14: the manifest already holds both, and older apps' Catalog
  passes `min_age` / `added` but would drop new keys).
- Missing `content.min_age` or `added` = that part is left out; `hub.py check` warns.
- Built once in the kit (`make_footer()`, template + `hub.py sync`), never per game. Stack Landings: the last line of the stack.
  Every styled Landing (menu styles, carousel, orbs/list, a game's own style): floating at the bottom, in the first spot clear of
  buttons. Each game gets it with its next pack (`tools/kit_rollout.json` `landing_footer`, done in the Dec-2026 game audit);
  games with their own earlier footer move to the kit's then.
### 19c. PC hub fit
- On the PC build every screen (hub, Landing, setup, play, pause, results) fits the window at 16:9, 16:10, 21:9 and a portrait
  window: nothing clipped or stretched, extra space filled with the game's background, not black bars.
- Mouse hover state on every button; Esc = Android back (N4): built app-wide 2026-12-15 (`Settings._unhandled_input` sends
  the back notification for an Esc nobody used; skips the hub and the games that read Esc themselves, `ESC_OWN_GAMES`). Check with `tools/test_pc_overlay.gd` at 1280x720, 1920x1080
  and 720x1280.
### 19e. Gamepad (Xbox / XInput) [NEW 2026-12-15, owner: "for ALL GAMES"]
- Every game plays with a gamepad, built once on the APK side, no per-game code: a game on the shared Pad gets the sticks and
  buttons from the Pad (left stick + D-pad move, right stick aims, A B X Y, RT fire, Start pause, View info; the on-screen
  controller hides while the gamepad is used); every other screen (hub, Landings, menus, pause menu, tap / drag games) gets the
  gamepad pointer (`scripts/common/gamepad_cursor.gd`: stick / D-pad move it, A taps or drags, right stick scrolls, B / Start =
  back, N4). A game reading the gamepad itself during play joins `GAMEPAD_OWN_GAMES` there.
- New controls go on the Pad (§16) rather than custom touch buttons: that is what makes them gamepad-ready. Details:
  `docs/claude/pad.md` "Gamepad".
### 19d. Skull-mode logo toggle
- The animated "Skull Mode" badge on the Landing of games with the Voodoo/Reloaded skin: one click/tap toggles Skull mode for
  THAT game at once, the same per-game pick as ⚙ Options ▸ Look (§9): the game's `_set_skin()` / `_set_voodoo()`, no scene
  reload. A short animation and sound confirm it; the badge shows its state (lit = on). The app-wide switch stays in hub
  Options ("💀 Skull mode", the default for games with no pick of their own); the hub shows no skull logo to tap.
  [CHANGED 2026-12-14, owner: was app-wide `Voodoo.set_on()`; built in `home_kit.gd` `_SkullBadge`.]
- When ⚙ Options ▸ Safety ▸ occult is on, the logo is hidden (Skull mode stays off).


### 13.2 Store products [CHANGED 2026-12-31, owner: chess sets are sold one by one, subscribers do NOT get them]
- Was: "Store products are subscriptions only; their ids live only in `Config.STORE_*` and `docs/BILLING.md`."
- Now: the subscription plus one-time items (`chess_set_<id>`), and "owns a game" from a standalone app's purchase (§13.2-13.2c).

### 19f. Box budget: no wall of boxes [NEW 2026-12-18, owner: "ERADICATE BOXES"]
A "box" is any framed or filled rectangle around a control: a neon_button, a toggle tab, a card, a pill, a panel, a pop-up's buttons. The owner counted ~20 on Neon Blast's campaign screen (Home, two tabs, five familiars, Upgrade, arrow, then a pop-up with four upgrade buttons and Close) after asking for boxes to go.
- **Budget: at most 3 boxes visible on any one screen or pop-up** (pop-up and the screen under it count together). Over 3 is an audit **Fail**, not a note.
- **Swapping the shape is not a fix.** A circle, pill, rounded chip or outlined badge around every control is still a box. Never apply one treatment to everything.
- **Use a mix of methods, none overdone**: bare text with a glow or colour change (Home, Close, Back); a drawn picture with its name underneath (characters, familiars, modes); an underline or colour for the picked option of a set; a bare animated arrow or chevron; a tap on the thing itself (a star on a map, a picture) instead of a separate button; a small icon next to a value (⬆ next to a stat, not a button per stat). Keep a box only for the one or two main actions (PLAY, RESUME).
- **The pause menu is included**: RESUME may keep its box; Restart, Records, Options, Home are plain text.
- **How to check**: open every menu screen in the game, every pop-up and the pause menu, and count the boxes on a screenshot (menu contact sheet, menu-redesign skill §6). Fix until each is at 3 or fewer.
