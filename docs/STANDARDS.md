# Hub & Minigame Standards — v3 (testable edition, 2026-12-21)

**How to read this file**
- Every rule has an id: `§8.6` = section 8, rule 6. Section numbers are the same as in v2, so old references
  (`§19f`, `§6b`, `§17`...) still point to the right place. Navigation rules keep their names N1-N8.
- Every rule is a number, a list or a yes/no. The tag at its end says how it is checked:
  - `[lint E]` / `[lint W]`: `python tools/hub.py check` fails / warns. `python tools/hub.py check <id>` shows one game.
  - `[boxes]`: `python tools/hub.py boxes <id>` (counts, then `check` reads the report).
  - `[shot]`: look at a screenshot at the three window sizes of §8.3.
  - `[todo]`: `python tools/hub.py todo <id>` lists it. `[test: file]`: that test covers it. `[review]`: a person checks it.
- "(not built)" = decided, no code yet. Everything else applies to every game that is audited or touched.
- Only decided rules are here. Open questions: `docs/HUB_V2_PLAN.md`. Bugs behind the rules: `docs/audit/LESSONS.md`.
- The full v2 text (history, retired systems, who said what, how each thing was built) is kept unchanged in
  `docs/STANDARDS_HISTORY.md`. When this file and the history disagree, this file wins.

---

## 0. Hard rules (owner; never traded away)
- **0.1** No ads, ever. `[review]`
- **0.2** Owner art is untouchable: §9.1-§9.3. `[lint E]`
- **0.3** At most 3 boxes on any screen: §19f. `[boxes]` `[lint E]`
- **0.4** A description says what the game is and what you do, with no counts: §18.4. `[lint E]`
- **0.5** Every text the player reads exists in English and Spanish: §11. `[lint E/W]`
- **0.6** An audit, restyle or menu redesign never changes gameplay: rules, scoring, levels and balance stay as they are. `[review]`
- **0.7** Never delete code or comments the owner marked (`//`, `/* */`, `#`): move them. `[review]`
- **0.8** No alcohol promotion: §2a.1-§2a.4. `[review]`
- **0.9** Every asset is credited and its licence allows commercial use; never NC or ND: §10.13-§10.15. `[lint E]`
- **0.10** Never rename: package id `com.viral.voodoo`, keystore `voodoo-release.*`, the repo name, tag `packs-v1`,
  game ids, Supabase names, save keys, the skin id `voodoo`. `[review]`
- **0.11** The brand name is read from `scripts/common/brand.gd` (`Brand.NAME`, `Brand.DEVELOPER`), never typed. `[lint E]`
- **0.12** `manifest.json` is committed last, only after the packs are uploaded. `[review]`
- **0.13** Packs must work on older apps: §12.2-§12.4. `[review]`
- **0.14** Changing a standard = change this file in the same commit. A request that contradicts a rule here:
  say so and propose the fix, never pick silently. `[review]`

## 1. Navigation model
```
Hub ──► Game Landing ──┬─► setup (≤ 2 slides) ──► Play ──► pause menu
            ▲    │     ├─► 🏆 Records (Leaderboard · Achievements · Stats)
            │    │     └─► ⚙ Options (game)
   🏠 Home ─┘    └─► ← Hub   (ONLY from the Landing)
```
- **N1** The Game Landing is the only screen in a game with a "← Hub" control. `[review]`
- **N2** Every other screen in a game shows 🏠 Home (→ that game's Landing). A screen more than one level deep
  also shows ‹ Back (one step up). `[review]`
- **N3** Selecting a game anywhere in the hub opens its Landing directly. Pack not downloaded yet: the Landing
  still opens (art + title from the manifest) with the download progress; Play enables once the pack is mounted. `[review]`
- **N4** Android back (and Esc / gamepad B) = one step up. Landing → Hub. During play → opens the pause menu, never exits. `[review]`
- **N5** Leaving play by any route saves with `SaveUtil` (local games). Online games offer "Leave match" with a forfeit warning. `[review]`
- **N6** From Landing to playing: at most 2 screens. Resume / PLAY is 1 tap. `[review]`
- **N7** Navigation is built once, in the Landing kit (`tools/templates/home_kit.gd`; `hub.py sync` copies it into
  every pack). Games register screens and modes; they never hand-roll back buttons. A stale copy fails. `[lint E]`
- **N8** Opening a game plays the Viral intro video (~3 s, `intro_video.gd`, APK-side) from the moment of the tap, while it loads; a tap skips it;
  it is not a screen for N6. Off: Options ▸ 🎬 Intro video, Reduce motion, the web build, and when Android reopens a
  killed game. Games carry no video. `[review]`

## 2. Hub screen
What the hub shows is Layout D (§2L). The old hub home and the Game Browser are retired (history file §2, §2a).
- **2.1** Loading cover (`scripts/hub/boot_cover.gd`): the Viral wordmark over dark mist, shown at app start, at every
  game launch and on return to the hub, for at least 0.7 s and at most 4 s (at a game launch: until the game has loaded). Never two skulls on screen. `[review]`
- **2.2** Hub decoration (embers, smoke; `hub_fx.gd`) is off when Options ▸ Display ▸ ✨ Menu animations is off or
  Reduce motion is on. `[review]`
- **2.3** The hub's Profile / Friends / Options buttons are green, blue or grey, never orange or red. `[review]`

### 2L. Layout D: the main menu
Code `scripts/hub/layout_d.gd` + `categories.gd`. Tests `tools/test_layout_d.gd`, timings `tools/perf_layout_d.gd`,
screenshots `tools/shot_layout_d.gd`. How each part was built: history file §2L.
- **2L.1 Rail order** (left, full height): Profile & settings (pinned) · Search · Home · Favorites · the categories
  in `categories.gd` order. `[test: test_layout_d.gd]`
- **2L.2** A category with fewer than 6 live games (`MIN_GAMES_TO_SHOW`) is hidden; the layout file may set another
  minimum for one category (2L.15). `[test]`
- **2L.3** A game in the `dev` category ("In development") shows only there: never in New, Recently updated,
  Continue playing, Favorites, the banner, search or the Multiplayer screen. `[test]`
- **2L.4** Phone rail: icons only (long-press shows the name). Tablet / PC: icon + label, 160-250 dp wide. `[shot]`
- **2L.5 Auto-hide** (default): the rail slides away after 15 s without a touch on it; a press within 24 dp of the
  left edge dragged inward pulls it back over the games; it leaves again 3 s after the pointer leaves it. Not while
  Options, a dialog or the game card is up. Options ▸ Display ▸ Side menu style: Auto-hide or Always shown. `[test]`
- **2L.6** While the rail is away the left edge shows a pulsing line with wavy ripples every 1.2 s; a still line
  under Reduce motion or with Menu animations off. `[review]`
- **2L.7 Device class** comes from the screen's short side in dp, never from pixels or orientation: phone < 600 dp
  ≤ tablet < 1000 dp ≤ PC; a desktop window of 600 dp or more is PC. dp base: 160 on Android / iOS apps, 96 on
  Windows and in every browser. `[test]`
- **2L.8 Home**, top to bottom: Featured banner (manifest `featured`, advances every 5 s) · Continue playing (or
  Start here from manifest `starter` on a first launch) · New · Recently updated · ★ Favorites (when any) · one row
  per shown category. A row shows up to 10 tiles; See all › opens the full grid. `[test]`
- **2L.9 Grids**: header "<name> · N games", N always counted from the list, never typed. Columns: phone 3
  (landscape 5-6), tablet 4 (landscape 5-6), PC 5-8. `[shot]`
- **2L.10 Search**: one field; matches every word against the EN + ES name, category and tags; chips Multiplayer,
  Quick play, Offline (= tagged offline AND downloaded). No keyboard pops up by itself on a phone. `[test]`
- **2L.11** Tap a tile = the game card (picture, title, ★, category · age, description, modes, ▶ Play). Long-press = ★.
  Back: card → Home → leaves the app. Keyboard / gamepad: tiles show a focus ring; Enter / A opens, Esc / B goes back. `[review]`
- **2L.12 Speed**: switching to an already built view takes 2-3 ms on a PC; a first-time category stays under 100 ms. `[test: perf_layout_d.gd]`
- **2L.13** Options ▸ Display ▸ Games menu look: Standard or Superlite (code-drawn logos instead of pictures; a game
  with no drawn logo shows its real pictures). `[review]`
- **2L.14 Manifest fields**: per game `category` (one id of `categories.gd`), `tags` (lowercase words), `added`
  (YYYY-MM-DD); pack entry `updated` (YYYY-MM-DD, stamped by `bump-pack`); top level `featured` and `starter` (live,
  not archived, game ids). `[lint E; missing category = W]`
- **2L.15 Layout file** (owner 2026-12-23): `hub_layout.json` beside the manifest decides, with no app update, the
  banner (each game may carry its own line and `from` / `until` dates), Start here, the Home rows and their order
  (built-in rows, one category placed by hand, hand-picked or tag rows with EN + ES titles and dates), and changes
  to the category list (new category with labels, hidden, `min_games`, games placed `first`, rail order) plus
  `also_in` (a game shown in more categories). Format: header of `scripts/common/hub_layout.gd`. The app reads the
  live file, else its cache, else its bundled copy; a file it can't read changes nothing. 2L.3 holds whatever the
  file says. `sync` copies today's banner and Start here into the manifest for apps from before the file.
  To change the hub: edit the file, `python tools/hub.py check`, push to master. `[lint E; test: test_hub_layout.gd]`
- **2L.16 Core pack** (owner 2026-12-23): the hub's shared code (`scripts/common`, `scripts/hub`, `scripts/account`,
  `scenes/hub`) can reach phones as a downloaded pack instead of a new APK. `docs/claude/core-pack.md` has the rules;
  the hard ones: Boot is the first autoload; `boot.gd` and `version.gd` are never in a core pack; a core pack goes to
  testers first; it never changes what an app's store listing, permissions or payments promise (that needs a
  release); ask the owner before `publish-core`. `[lint E; test: test_hub_layout.gd]`

### 2a. Content rules (was "Game Browser": the browser itself is retired, history file §2a)
- **2a.1** The Drinking Games category is archived and hidden everywhere. No live game references alcohol. `[review]`
- **2a.2** Banned: drinking as a mechanic, penalty, reward, dare or goal; text or art urging anyone to drink;
  alcohol brands or labels; marketing built on drinking. (Why: the old Drinking Games made drinking the consequence of play.) `[review]`
- **2a.3** Allowed: a plain glass with an amber drink as background scenery, never a feature, never labelled, never
  tied to gameplay. If a prop makes a rating questionable, run `python tools/rating_report.py` and tell the owner. `[review]`
- **2a.4** Only exception: Turned may show a bar as a story location, never promoted. Its manifest
  `content.descriptors` then holds `alcohol_reference` and the Play / IARC answers match. `[lint E: rating_report]`
- **2a.5** Ratings (not built: no data yet): show stars only for well-rated games; never show which game is rated worst. `[review]`
- **2a.6** A locked game (age bracket or Options ▸ Safety) stays listed, greyed out under a padlock, and cannot be opened. `[review]`

### 2b. Profile
- **2b.1** Shows: nickname, avatar, hub-wide stats (games played, time, wins), achievements across all games,
  subscription status, account (sign in / out, sync, delete account), language. `[review]`
- **2b.2** A game that has a player avatar (its own player, seat, piece or character) uses the hub profile avatar. `[review]`

### 2c. Friends
- **2c.1** Shows: friend list with online status, requests, add by username or friend code, invite to a game
  (through that game's multiplayer setup), recent opponents, pending invites (accept → Landing → lobby). `[review]`

### 2d. Options (app-wide)
- **2d.1** Every section is a collapsible card, in this order: Profile, Friends, Notifications, Display, Audio,
  Vibration, Safety, Updates, Storage, About. `[review]`
- **2d.2 Display** holds: text size, theme, language, menu look, menu animations, reduce motion, intro video, keep
  screen on, Skull mode. **Updates**: "Check for game updates" lists every downloaded game with a newer pack and
  updates them one by one (not on the web build). **Storage**: downloaded games with version and size, delete,
  "Free up space". **About**: Facebook, YouTube, ✉ Contact us, 🐞 Report a bug (a mailto; nothing is uploaded), game
  ratings explained, Help, Terms, Privacy, Credits (renders `CREDITS.json`). `[review]`
- **2d.3 Safety** (all off by default, this device only): highest age rating, hide the occult (also keeps Skull mode
  off), gambling, horror, violence, no online play, hide other players' names on leaderboards. `[test: test_settings.gd]`
- **2d.4** A permission is asked only by the game that needs it (camera: Trace It), never at hub start. `[review]`
- **2d.5 Safety lock**: a 4-digit PIN, off by default. While locked, loosening (a switch off, a higher age limit,
  the lock off) asks for the PIN; tightening never asks. 5 wrong PINs = wait 1 minute. Forgot PIN: a grown-up check
  clears the PIN and leaves the Safety settings as they are. The PIN stays on the device (salted SHA-256), never sent. `[test: test_settings.gd]`
- **2d.6** No "parental control" wording in the store listing (the lock is no promise of child safety). `[review]`

## 3. Game Landing page
- **3.1** The Landing shows exactly: one dominant **PLAY** (Resume when a save exists, else Quick Play, with a
  context line such as "Level 28"), at most 2 secondary ways to play, 🏆 RECORDS, ⚙ OPTIONS, ← Hub. `[lint E: MENU001 = max 1 dominant / 3 primary / 2 icons]`
- **3.2** No tagline on the Landing. No separate 🏆 Leaderboards / 🏅 Achievements / ❓ How to Play buttons: they
  are tabs of Records (§3a). `[shot]`
- **3.3** ❓ How to Play shows by itself on first play and is reachable from Pause and Records. `[review]`
- **3.4** The Landing never scrolls vertically. `[lint E: MENU002]` `[shot]`
- **3.5** Minimal Landing (allowed; first: Beached): only Resume / the one way to play / ⚙ Options / ← Hub; Records
  and How to Play move to the top of ⚙ Options ("More"). `[review]`
- **3.6** The Resume line may read **Continue** when the save is one lasting world (cfg `"resume_label"`). A game
  where a new game deletes the save sets `"quick_with_save": false` (no Quick Play while Resume shows). `[review]`
- **3.7** A game's own ways to play (lessons, daily...) are Landing buttons through kit cfg `"play"`; its own cards
  (shop, lesson list) use the kit's `card()` / `show_card()` so they get 🏠 Home, ‹ Back and Android back. `[review]`
- **3.8 Landing art**: kit cfg `"art"` fills the Landing behind everything. Art with the title painted in sets
  `"art_title": [top, bottom]` (the title's band as fractions of the art's height): the kit hides its own title
  while that band is on screen and shows it when the crop cuts the band. `[review]`
- **3.9** A painted title is whole at all three window sizes of §8.3, or the kit's text title shows instead. A
  landscape painting on a phone always gets the text title. Fix by anchoring the art or showing the text title,
  never by re-cropping or replacing the art (§9.1). `[lint W]` `[shot]`
- **3.10** With `"art_title"`, cfg `"title"` is the real title, never blank (the crop fallback needs it). `[lint E]`
- **3.11 Menu style**: the Landing uses a style from `docs/MENU_STYLES.md` that is built (`MenuStyles.STYLES`), or the
  carousel (`menu_carousel.gd`), or the game's own designed Landing. An unknown cfg `"landing"` fails. `[lint E]` `[todo: landing]`
- **3.12 Variety**: pick a style no other game in the category uses while one is left. When every built style is
  used there, a style may repeat if the game has its own palette, its own title font and its own art, and the style
  is not the one used by the previous 2 games audited or changed. Write the choice in `docs/audit/layouts.csv`
  (a repeat as "(kept; also <other game>)") and in the `<id>_game.gd` header. `[review]`
- **3.13** Two tiers (owner 2026-12-23, docs/BILLING.md): a free game locks nothing; a standalone-tier game opens for everyone as a demo and locks the rest from inside: `HomeKit.demo("<id>")` asks, `home.open_full("<id>")` opens the hub's card (in the game's own app: `solo.gd`'s unlock card). The locked part stays visible with a 🔒; the card opens on a tap, never by itself at launch. `[review]`
- **3.14** A pack that truly needs a newer app sets `"min_build": <BUILD_NUMBER>` on its `games` entry (older apps
  then show "Update app"). Only when unavoidable. `[review]`
- **3.15 Old Landing** (games not yet audited only): Resume · Quick Play · Single player · Multiplayer · 🏆 · 🏅 · ❓ ·
  ⚙ · ← Hub from the kit's stacked list. An audited game meets §3.1-§3.4 and §19f. `[todo: landing]`
- **3.16** Sudoku and Voodoo IQ may keep custom visuals but show the same buttons and obey §1. `[review]`

**Menu review** (menu-redesign skill §6-§7a)
- **3.17** A redesigned menu is reviewed on its contact sheet (`python tools/hub.py contact-sheet <id>`; missing or
  older than the menu scripts fails). `[lint E: MENU005]`
- **3.18** Measured blockers are fixed before any reviewer looks: text that does not fit its box (MENU007), tap
  target under 48 dp (MENU008), overlapping buttons (MENU009), title under 4.5% of the screen height (MENU010; a
  `TextureRect` named `TitleArt` counts at 0.7 of its height). `[lint W]`
- **3.19** At most 2 review rounds; a screen passes with no blockers; leftover nits go to the owner. `[review]`
- **3.20 Tiers**: simple games use the stock carousel (no bespoke screens, 1 review round); only flagship games get
  bespoke screens. `[review]`

### 3a. RECORDS
- **3a.1** One Records screen with three tabs: Leaderboard · Achievements · Stats. `[review]`
- **3a.2** Every game with a score or counter has a leaderboard with Everyone / Friends. A lower-is-better game
  posts a growing counter. `[review]`
- **3a.3** Boards split by mode and difficulty where that changes what the score means; the player's own rank row is pinned. `[review]`

### 3b. Achievements (a tab of Records)
- **3b.1** Filter All / Earned / Locked; progress bars for counters; hidden achievements show "???" until earned. `[review]`
- **3b.2** Generic badges come from GameInfo stats; a game's own are in `<id>_help.gd`. `[review]`
- **3b.3** A game offers at most **1000 achievement points** in all: generic badges + `ACHIEVEMENTS` + `CHALLENGES`
  (a repeatable one counts x 10). Trim with `NO_TIER_BADGES := ["stat", ...]` or a lower `"xp"`. (The server's own
  cap is 1500, a safety net.) `[lint W]`

## 4. Single-player setup
- **4.1** One decision per slide, at most 4 options each, no vertical scroll, at most 2 slides before play. `[lint E: MENU002, MENU003]`
- **4.2** The last choice is remembered and feeds PLAY. `[review]`
- **4.3** A setting that does not change the rules (colour-blind palette, colour names, skin, sound) is never a
  setup choice: it lives in Options (§7). `[review]`
- **4.4** Mode names (only these, so translations and leaderboards match): Classic · Campaign / Levels · Time Trial ·
  Survival / Endless · Zen / Practice (no score) · Daily Challenge · Vs CPU · Custom. Difficulty: Easy · Normal ·
  Hard (+ Expert). A game that teaches may say Daily Lesson and Lessons. `[review]`

## 5. Multiplayer setup
- **5.1** Local: pass-and-play / same screen, with player count and names. `[review]`
- **5.2** Online offers: Invite friend · Create room (code + share link + QR) · Join with code · Rejoin current match. `[review]`
- **5.3** The host chooses mode, difficulty and rules; guests see them read-only. `[review]`
- **5.4** An online game rejoins its match; it never resumes locally. `[review]`
- **5.5** The lobby shows the room code, a QR of the join page
  (`https://voodoo-nicolas.github.io/voodoo-game-hub/j/?g=<id>&c=<CODE>`), 📋 Copy invite and 💬 WhatsApp. App Links
  (`https://<domain>/j/<CODE>`) are not built: no domain yet. `[test: test_qr.gd]`

## 6. In-game: pause, exit, resume
- **6.1** A pause button is always visible, inside the safe area, never hidden and never under 40% opacity (§19a.3). `[shot]`
- **6.2 Pause menu**: RESUME (dominant) · the game's helps (§17) · Restart · 🏆 Records · ⚙ Options · 🏠 Home; ❓ How to
  Play and 📸 as small corner icons. No Hub link (N1). Only RESUME may keep a box (§19f.4). `[boxes]`
- **6.3** The game stays visible behind the pause menu, blurred or dimmed. `[shot]`
- **6.4** Online match: the same menu without Restart; the game keeps running; "Leave match" replaces Home. `[review]`
- **6.5** Pause and exit save with `SaveUtil`; the Landing then shows Resume. `[review]`
- **6.6** No floating ⚙ SettingsDrawer in any game. `settings_drawer.gd` stays in the app as an empty stub and its
  class is never deleted (old packs still name it). `[review]`
- **6.7 Old pause list** (games not yet audited only): Resume · helps · Restart · How to Play · 🏆 Leaderboard · 📊
  Stats · 📸 Screenshot · ⚙ Options · 🏠 Home. §19f applies to it too. `[boxes]`

- **6.8 No other game is offered during play** (owner 2026-12-31). From the moment a round starts until its result
  screen, pause, pop-ups, loading between levels and tutorials included, nothing suggests or links to another game.
  Allowed: the hub, the Landing's "← Hub", and a result screen the player is still looking at. GameInfo's promo card
  (2 s after a round ends) does not come once the player has pressed anything, and goes away when he presses beside it
  (the kit does the same on older apps). `[review]`

### 6b. Game-over / result screen
- **6b.1** Fits a 360-dp-wide phone at text scale 1.4: every label wraps (`AUTOWRAP_WORD_SMART`), no button wider
  than the screen minus margins. `[shot]`
- **6b.2** The player can still see how the game ended: the card is docked at the bottom, or a "👁 See board" button
  hides it and leaves a "📋 Results" chip. `[shot]`
- **6b.3 Default win**: one short word at the top ("You win!", Victory!, Great job!, Congrats!, Good job!) plus the
  options card. No confetti, no flash, no light rays. `[review]`
- **6b.4** Confetti + light show only when the player failed that level more than 5 times before winning. Level games
  call `info.level_start(n)` at every try (guard `info.has_method("level_start")`) and `info.fail()` or
  `result("loss")` on a failed try. `[todo: level_fails]`
- **6b.5** A badge unlocking at the same moment wins: only the achievement toast shows. `[review]`
- **6b.6 Options card** (stars, level, Next level / Play again / Home / Map): about 3/4 size, rounded, docked
  bottom-right inside the safe area, slides in, no dim over the board. Reference: Archery Master. `[shot]`

## 7. Options: global vs per game
- **7.1** App-wide settings live in the `Settings` autoload only. A game's Options screen may show them; editing
  them there changes the global value. `[review]`

| Setting | Scope |
|---|---|
| Sound on/off, SFX volume; Music on/off, music volume | Global |
| Vibration; UI theme light / dark (menus only); text size 1.0-1.4 | Global |
| Rotate screen; keep screen on; notifications | Global |
| On-screen controller: layout, look, size, opacity, handedness, show joystick / buttons (§19a) | Global (`user://pad.json`) |
| Skin Classic / Skull mode | Per game; default Classic; the app-wide switch is the default for games with no pick |
| Default difficulty / mode | Per game (feeds PLAY) |
| Game-specific toggles (hints, timer, auto-complete...) | Per game, declared with kit cfg `"options"` |

- **7.1a One Options menu, the same in every game** (owner 2026-12-31, UX sweep). The kit builds it (`home_kit.gd`
  `_show_options`): folding sections, bare headers with an icon and an arrow, all closed when it opens, one open at a
  time, always in this order. A section with nothing in it is not shown. `[shot]` `[boxes: max 3 with a section open]`

| Section | What is in it |
|---|---|
| Display | Look (Classic / Skull mode), effects, reduce motion, keep screen on, fullscreen (PC), rotate screen |
| Text & buttons | text and button size |
| Audio | sound, volume, one slider per kind of sound (0 = off), vibration; Song: next, more / normal / less / never; its title always shown here; title pop-up when a new song starts (in a free, calm place near the chosen edge: never on words, buttons or a pad; no free place = no pop-up): off (default) / top / bottom |
| Controls (games with the shared Pad) | show joystick, show buttons, opacity, size, layout, look, right-handed, floating sticks, 8-way, button map, dead zone, reset |
| Profile & social | who is signed in, game invites |
| General | language, sign in, the way to the hub's account / notifications / credits (these from the Landing only: a round is never lost), terms and privacy |
| *the game's name* | the game's own choices: kit cfg `"options": func(body)`, built with `home.section()`, `choice_row()`, `opt_switch()`, `opt_slider()`, `opt_cycle()` |

- **7.1b** A game never builds a second Options screen, and a setting has one place only. A new app-wide setting goes
  into its section in the kit, never into one game. At most 2 levels; 2 taps from the Landing and from pause. `[review]`
- **7.1c Songs**: what the player thinks of a song is kept by title in `user://music_taste.json` (1 more often,
  -1 less, -2 never) for all games together; `Music` obeys it (older apps: the kit does). `[review]`
- **7.2** Default controller layout: stick + 4 buttons; shooters twin sticks; no D-pad. `[review]`

## 8. Layout
- **8.1** Everything sits inside the safe area (camera cutout ≈ 24 units at the top); nothing important is clipped. `[shot]`
- **8.2** Layouts fit the viewport, never a fixed 720 width (landscape scales from 1280 x 720), and work at text scale 1.0 and 1.4. `[shot]`
- **8.3 The three window sizes** every screen (Landing, setup, play, pause, result, pop-ups) is looked at in:
  phone **405x720**, phone sideways **1280x720**, PC window **1540x720**. (A 720x1280 window does not fit the PC
  screen: Windows clamps it and the shot comes out the wrong shape. Check the saved picture is 9:16.) `[shot]`
- **8.4** Never size a board, cell or tile from the width alone: cap it by the height left after the HUD. A size
  that really follows the width only (one row) carries `# width-only ok: <reason>` on its line. `[lint W]`
- **8.5** Navigation screens never scroll vertically. Exceptions: level select (horizontal) and Options. `[lint E: MENU002]`
- **8.6** A game that locks portrait has a layout for a wide window (board left, controls right), or
  `# portrait-only ok: <reason>` in its script. `[lint W]`
- **8.7** A 3D camera distance fits the narrower side of the view, never the height alone (opt-out on the line:
  `# height-fit ok: <reason>`). `[lint W]`
- **8.8** Every menu screen registers with the kit (`register_screen(id, type)`) and has a hero / canvas node. `[lint E: MENU004]`

## 9. Skins & art
**Owner art (hard rule, owner 2026-12-21)**
- **9.1** Every picture is the owner's (owner 2026-12-21). Never remove, replace, redraw, move or re-crop landing
  art, thumbnails (`tile.webp`) or teaser pictures (`hero.webp`); animation on top is fine, the picture stays. A change to `games/<id>/landing*`, `games/<id>/art/landing*`,
  `media/hub/game_art/<id>/tile.*` or `hero.*`, or to a game's manifest `tile_art` / `hero_art`, fails unless the
  owner asked for it and the path is listed in `tools/owner_art_ok.json` with the owner's words and the date. `[lint E]`
- **9.2** To add life, animate around or on top of the art: particles, fog, glow, light sweeps, parallax of
  cut-out pieces, animated buttons and menus. `[review]`
- **9.3** A title painted in the art stays fully visible (§3.8-§3.10). `[lint E/W]`

**Skins**
- **9.4** Every game ships two looks, **Classic mode** (default) and **Skull mode** (opt-in), declared in the
  manifest as `"skins": ["classic","voodoo"]`. Exception: a game whose own look already is skulls and bones all
  through is listed in `hub.py` `NO_SKULL_MODE` with the owner's reason (first: DEATH).
  Any other exemption is the owner's decision, in the same list (IQ Test, 2026-12-22; Last Shift, 2026-12-23). `[todo: skull_mode]`
- **9.5** Classic = the game's traditional colours (Solitaire: red / blue backs, white faces, green felt). It does
  not follow the app's light / dark theme; only menus do. `[review]`
- **9.6** Skull mode = neon on near-black per `reference/art/ART_STYLE.md`: pieces → skulls / bones, card backs →
  voodoo doll. (The Lips motif is not built: art not delivered.) `[review]`
- **9.7** Skins live in the Landing kit: ⚙ Options ▸ Look per game; the game's `_set_skin("classic"|"voodoo")`
  re-skins in place, with no scene reload. Guides: `reference/art/skins/CLASSIC.md`, `VOODOO.md`. `[review]`
- **9.8** The kit's own screens use one blue button colour (`HomeKit.BUTTON`). ▶ Start (setup), RESUME (pause) and the
  result card's main action wear the same look and colour as the game's PLAY (§9.8a; was: green, until the UX sweep of
  2026-12-31). Picked or pressed buttons keep white text. `[shot]`
- **9.8a The Landing's PLAY / Resume button varies** (owner 2026-12-29: "vary it up, I'm tired of it"). Never
  the big green button. Its shape is one of the kit's looks (`HomeKit.PLAY_LOOKS`: ticket, arrow, ribbon, slash,
  keycap, plaque, brush, chevrons, medal; and, since 2026-12-31, things from the games' own worlds: chip, card, plank,
  stone, pencil, tiles, bubble, neon, bulbs, scroll, hazard, pixel, candy, die, gem, wave, flag, target, chalk, patch,
  rope, paper, bolt, planet, leaf, bone, hud, domino, brick, book, crown, bar, kerb, film, carton, piece, bullet, coffin, buzzer, cell, gostone, rack, fan, heart, fish, hexes, photo, marble, candle, wheel, grid, path, clue, pads, synapse, cord, flame, cup, lamps, mahjong, seeds, dots, signpost, pair, mine, tee, sonar, palette, pool, pyramid, discs, signal, scope, lily, asteroid, helm, cloud, pig, calc, flaps, snake, jet, planchette, warp, nine, tank, arcana, lodge, pipe, wire, rungs, bonfire, portal, discs3, xo, web, slabs, peaks, chain, ringed, recall) or a button designed for that game, and its colour is the game's own,
  not the old green. The kit does both by itself from the game's id; a new or edited game checks the result and
  sets cfg `"play_look"` / `"play_color"` when another suits its art better (`"own"` = the game draws it;
  `"play_dress": func(button)` = the game dresses all of them itself, Start and RESUME too). A
  designed Landing with its own button calls `kit.dress_play(button)` or draws something else again. Two games
  in one category should not end up with the same look and colour. `[lint E: hard-coded green PLAY]` `[shot]`
- **9.9** The retro-arcade Classic filter covers the game, never the kit's screens. `[shot]`
- **9.10 Default backgrounds** for a game with no art of its own: green felt for card games (`HomeKit.FELT_GAMES`),
  dark leather for the rest. A game with its own `"art"` keeps it. `[review]`
- **9.11** Arcade and Adventure games never take the shared felt / leather: each has its own background
  (`HomeKit.OWN_BG_GAMES`). `[lint E]`
- **9.12** Poker has its own casino-room backgrounds and may use felt-and-gold tiles on its own screens; the kit's
  screens stay blue. Other Casino games may follow only when the owner confirms each. `[review]`
- **9.13** Looks sold for points earned in play (Chess shop) are variants of Classic; Skull mode keeps its own look;
  points are per game; the first item of each kind is free. `[review]`
- **9.14 Readability**: text contrast at least 4.5:1; colour is never the only cue (add a shape or icon). `[shot in both skins]`
- **9.15** All art is original or licensed (`docs/IP_AUDIT.md`). `[review]`
- **9.16 Classic and Reloaded** (owner 2026-12-29): in a game that has both, a request to improve graphics or play
  means **Reloaded only**, unless the owner says otherwise. Classic stays as classic as possible (look, rules, controls),
  so players can see how much has improved; only faults are fixed there. `[review]`

## 10. Media libraries
| Tier | Where | Holds |
|---|---|---|
| 0 Hub | in the app, `res://media/hub/` | hub music, brand art, default backgrounds |
| 1 Common | `res://media/common/` | shared sound library, sprite library, shared music |
| 2 Category | `res://media/cat/<cat>/` (not built) | deck art, shuffle sounds, tiles... |
| 3 Game | the game's pack, `res://games/<id>/` | that game's art, own sounds, own music |

- **10.1** Recorded sound effects come from the shared sound library `media/common/sfx/<set>/` through the game's
  `sound_lib.gd` (`SoundLib.play(self, "<set>/<name>")`, ids as full string literals). A sound of the game's own
  only when the library has nothing that fits. An unknown id fails. `[lint E]` `[todo: sound_lib]`
- **10.2** UI sounds (taps, results, alerts) are synthesized `Sfx`. `[review]`
- **10.3** Ready-made sprites come from the shared sprite library `media/common/sprites/<set>/` through the game's
  `sprite_lib.gd`. Pixel-art sets use `TEXTURE_FILTER_NEAREST`. Nothing with an alcohol reference goes in the
  library. An unknown id, or a set name that is both a sound set and a sprite set, fails. `[lint E]`
- **10.4** Height-field land comes from the shared terrain generator (`tools/templates/terrain_gen.gd`); a game
  passes its own settings and never forks it. `[test: test_terrain_gen.gd]`
- **10.5** 3D models come from the model library (`docs/claude/model-library.md`); copy only what the game uses into
  `games/<id>/models/`; packs marked "Repo = no" never enter the repo. `[review]`
- **10.6** Media packs for tiers 1-2 are not built: until then each game's pack carries the library files it
  names (`hub.py sync` adds exactly those). Never overwrite a mounted pack. `[review]`
- **10.7 Music** plays only through the shared `Music` autoload: a game picks a style (calm / lively / techno) or
  plays its own track with `Music.play_stream(...)`, guarded with `has_method("play_stream")`. `[lint E]`
- **10.8** A game's own tracks are `.ogg` files in `res://games/<id>/music/`, credited like any media; the game is
  then `"off"` in `music.json` `"play"`. `[lint E]`
- **10.9** Hub music plays only in the hub and fades out within 0.5 s when a game opens: the app's own tracks
  (`res://media/hub/music/hub/`) plus, since 2026-12-28 (owner: more hub music without an app update), the downloaded
  tracks of genre `menu` in `music.json` (any pace), each played once, then the next. Games are never offered `menu` tracks. No game script names the hub's music folder or another game's. `[lint E]`
- **10.10** New shared tracks are added with Viral Music Drop (`tools/music_drop/`, run by the owner). A track's
  credit lives in `music.json`, not `CREDITS.json`. The browser build downloads no tracks. `[lint E]`
- **10.11 Audio format**: OGG Vorbis, encoded before import; music ~96 kbps stereo, −16 LUFS, true peak −1.5 dB;
  loop set in the `.import`. `[review]`
- **10.12** Audio buses: Master / Music / SFX / UI. (Music ducking under SFX: not built.) `[review]`
- **10.13** Every asset has a `media/CREDITS.json` entry (file, source, author, licence, URL, date); an entry whose
  `"file"` ends in `/` covers that folder. A listed file that does not exist fails. `[lint E]`
- **10.14** Allowed licences: own work, CC0, CC-BY (credit shown in Credits). Never NC or ND. AI-made assets record
  the tool and plan, and only plans that allow commercial use. `[lint E for music]` `[review]`
- **10.15** The licence text or receipt of every bought or royalty-free asset is filed in `media/licenses/`. `[review]`
- **10.16** Promote an asset to tier 2 when 3 or more games in a category use it; to tier 1 when 2 or more categories do. `[review]`

## 11. i18n
- **11.1** Every text the player reads exists in English and Spanish. Manifest `title` / `title_es` and `desc` /
  `desc_es` come in pairs. `[lint E; same text in both = W]`
- **11.2** `tools/i18n/es.json` (English → Spanish; `null` = not text the player reads) is the source. After any
  text change run `python tools/hub.py i18n`. A string of a game missing from the file is listed. `[lint W]`
- **11.3** New screens add their strings to `es.json` in the same commit. `[review]`
- **11.4** Formatted text: `tr("Score: %d") % score`. All caps: `tr("Code").to_upper()`. Never `tr()` data
  (names, stats, logic). `[review]`

## 12. Code patterns
- **12.1** `_ready()` locks the orientation (`Orientation.lock_portrait()`, `lock_landscape()`, or guarded
  `lock_sensor()`), builds the UI, then installs the translations
  (`preload("res://scripts/games/<id>/<id>_i18n.gd").install(self)`). `project.godot`
  `window/handheld/orientation` stays `6`. `[lint E]`
- **12.2** The app holds only shared code (`scripts/common/`, `scripts/hub/`, `scripts/account/`); games live in
  packs and never reference hub internals. `[review]`
- **12.3** Every call from a pack into an app system is guarded (`get_node_or_null()`, `has_method()`,
  `ResourceLoader.exists()`; `load()` never `preload()` for app-side scripts):
  ```gdscript
  if info: info.result("win")              # "win" | "loss" | "draw"; also info.high(key, value), info.summary()
  if Auth.is_logged_in(): Auth.submit_score(key, value)
  if ResourceLoader.exists(ONLINE_LOBBY_PATH): var online = OnlineMatch.new(...)
  btn.set_meta("sfx", "win")               # every press plays "tap"; "" silences
  ```
  `[review]`
- **12.4** No threads in the web build: a script that starts a `Thread` has an `OS.has_feature("web")` branch that
  does the work in place. `[lint E]`
- **12.5** A string literal never holds a real line break: write `\n`. (On a Windows checkout the break becomes
  `\r\n` and the text no longer matches `es.json`.) `[lint E]`
- **12.6** Virtual-keyboard calls are guarded with
  `DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)`. `[lint E]`
- **12.7** The engine gotchas in `CLAUDE.md` ("Gotchas") are rules too: `queue_free()` in signal handlers, no
  lambdas on autoload signals, `HTTPRequest.timeout`, taps arrive twice on phones, draw-call costs, and the rest. `[review]`

## 13. Shared systems (app-side; reach every game with no game code)
| System | File | Purpose |
|---|---|---|
| Auth | `auth.gd` | sign up / in / out, sync, leaderboards, remembered accounts (up to 5), whose progress is on this device |
| Catalog | `catalog.gd` | manifest, download / mount packs, versions |
| Boot | `boot.gd` | first autoload: mounts a downloaded core pack over the app's shared code, falls back when it fails (§2L.16) |
| CoreUpdate | `core_update.gd` | downloads and checks the core pack the manifest names (child of Catalog) |
| HubLayout | `hub_layout.gd` | reads `hub_layout.json`: banner, Home rows, category changes (§2L.15) |
| HubData | `hub_data.gd` | ★ favorites (follow the account), recently played, play time |
| IntroVideo | `intro_video.gd` | brand video when a game opens (N8) |
| GameInfo | `game_info.gd` | How to Play, first-play pause, results, stats |
| Sfx / Music | `sfx.gd`, `music.gd` | synthesized sounds; the shared music library |
| Settings | `settings.gd` | global options, safe area, Esc = back |
| Voodoo | `voodoo.gd` | the app-wide Skull mode switch (per-game skins are in the kit, §9.7) |
| Online | `online_match.gd`, `online_lobby.gd`, `online_table.gd`, `online_room.gd`, `online_table_lobby.gd` | Realtime rooms of 2-6, rejoin |
| Social / Achievements / Lang | `social.gd`, `achievements.gd`, `lang.gd` | friends and invites; badges and toasts; EN / ES |
| Store | `store.gd`, `store_billing.gd`, `paywall.gd` | trials, subscriptions, entitlements |
| CloudSave | `cloud_save.gd` | progress on the account (§18) |
| Pad / gamepad | `scripts/common/pad/`, `gamepad_cursor.gd` | on-screen controller, Xbox controller (§19a, §19e) |
| Landing kit | `tools/templates/home_kit.gd` → each pack | Landing, setup, pause, game Options, navigation (N7) |
| SettingsDrawer | `settings_drawer.gd` | retired: empty stub for old packs (§6.6) |
| Brand | `brand.gd` | hub name, developer name, links |

- **13.1** Every Supabase table that stores anything about a player is listed in
  `supabase/functions/delete-account/handler.ts` (`USER_ROWS`) and in `docs/ACCOUNT_DELETION.md` in the commit that
  creates it. Deletion keeps nothing. `[review]`
- **13.2** The hub sells the subscription and **one-time items** (owner 2026-12-31; first: Chess 3D's sets,
  `chess_set_<id>`). Product ids live only in `Config.STORE_*` and `docs/BILLING.md`; `tools/hub.py` and the server's
  `_shared/store.ts` carry copies. `[lint E: lint_store, lint_store_items]`
- **13.2a** A one-time item is a look, never play: it is bought once and kept, it is NOT part of the subscription
  (a subscriber buys it like anyone else), and it never locks rules, levels, difficulty or take-backs. `[review]`
- **13.2b** "Owned" is the store's word only: a one-time item, or a game bought in its own Play app (told to the
  hub account by our server, which checks the purchase with Google). An installed app or pack is not owned; a
  subscriber does not own the games. A refund takes the item back. `[test: store_test.ts, test_chess_3d.gd sets]`
- **13.2c** What a one-time item or another game's badge unlocks is kept in the unlocking game's cloud save with how
  it was got; a badge's unlock stays for good, a purchase's is asked again whenever the store has answered. `[review]`
- **13.3** The paywall always shows price, trial length, trial end date and "cancel any time in Google Play". `[review]`
- **13.4** The remembered-accounts list never shows a full email. `[test: test_known_accounts.gd]`
- **13.5** When another account signs in on a device with progress, uploads wait until the player answers "Add the
  progress on this device to NAME?". `[test: test_progress_owner.gd]`
- **13.6** Any app-side change (or hub art in `media/hub/`) adds one line to `docs/NEXT_APP_RELEASE.md`. `[review]`

## 14. IP / copyright
- **14.1** No game uses a trademarked game name, logo, character, card or board art, or copied rules text.
  Mechanics are fine. Every new or changed game passes `docs/IP_AUDIT.md` before publishing. `[review]`

## 15. Learning hook
"Learn by playing, never homework."
- **15.1** A game that can teach something naturally declares it in the manifest: `"learn": ["vocab","math",
  "logic","memory","art","music","geo","science"]` (empty is fine). `[review]`
- **15.2** Hooks live inside the mechanics: word games teach meanings and the other language; dice and cards show
  odds; puzzles name the technique used. `[review]`
- **15.3** Never block play, never quiz inside an arcade game; at most one optional "💡 Did you know?" per game-over
  or loading screen (`FACTS` in `<id>_help.gd`, shown by the kit). `[review]`
- **15.4** Facts and translations are well established and checked before they ship. `[review]`
- **15.5** Never market the hub as kids' education (Google Play's Families policy would apply). Position:
  "brain-boosting for everyone", rated for teens and adults. `[review]`
- **15.6** Not built: learning stats and achievements in Profile; bone labels in Skull mode. The 🧠 Learn filter
  chip was part of the retired Game Browser; Layout D search has none.

## 16. Shared libraries first
- **16.1** Anything more than one game can use is shared: sprite and sound libraries (§10), backgrounds and skin
  tokens (§9), `Music`, the Landing kit, the Pad, `Auth`, `OnlineMatch` / `OnlineTable`, `Social`, `Achievements`,
  `GameInfo`, `SaveUtil`, `CloudSave`. A game builds its own only when no shared piece fits, and says so in its notes. `[review]`
- **16.2** A game gets a shared template only through `hub.py sync`, never as its own fork. A stale copy fails. `[lint E]`
- **16.3** A new shared piece goes into the shared folder the first time a second game needs it. `[review]`
- **16.4** New controls go on the shared Pad rather than custom touch buttons (§19e.3). `[review]`

## 17. Helps: hints, extra lives, skips
Purpose: bring players back daily, without ads.
- **17.1** Every game offers helps (💡 hint, ❤ extra life, ⏭ skip, ↩ undo, 🎲 reroll...). Games with none are listed
  in `hub.py` `NO_HELPS` with a reason. `[lint E]`
- **17.2** One counter per game (money model, owner 2026-12-23): a free player has 1 help, back 12 h after it was
  used; a subscriber (or comp account) has 5 a day, new at local midnight. Switched on game by game with cfg
  `"daily_helps": true`; until its turn a game keeps the old pool (3 at most, one back 24 h after the LAST use). `[review]`
- **17.2b** Out of helps never blocks play. The message shows the wait and, for free players only, one line that
  subscribers get 5 a day; a tap opens the hub offer. That line is the only door a free game shows (owner
  2026-12-23: "when they go to use that help, and see its already been used.. thats when it needs to mention"). `[review]`
- **17.2c** A help never improves a ranked result, for free players and subscribers alike: the score from before the
  help is the one that counts (Archery Clash 2D), or the run does not post. `[review]`
- **17.3** Shared code only: kit cfg `"helps"`, `home.help_button()`, `home.try_help()`, `HomeKit.helps_left(id)` /
  `use_help(id)`; stored in `user://helps.json`. No game keeps its own hint clock. `[review]`
- **17.4** Each help is in the pause menu with its count (or the wait) and in How to Play (🛟 Helps); a Continue sits
  on the game-over card instead (help entry `"pause": false`). A help that
  can do nothing right now costs nothing. `[review]`
- **17.5** Exception: Ink Ninja's 3 helps are extra lives it spends by itself; no pause buttons, no Helps lines. `[review]`
- **17.6** Online matches and scored tests (Voodoo IQ) never offer helps. `[review]`
- **17.7** Power-ups every player gets by the match's own rules (Camera Hunter) are game mechanics, not helps. `[review]`
- **17.8** Not built: cross-device sync of helps.

## 18. Cloud progress, level select, no counts
- **18.1** Every game with lasting progress (levels, stars, unlocks, campaign) mirrors it to the account with
  `scripts/common/cloud_save.gd`, loaded guarded. The copy with the most progress wins; a tie keeps the device
  copy. The in-play resume save stays on the device. Games with nothing to keep are in `hub.py` `NO_CLOUD_SAVE`
  with a reason. `[todo: cloud_save]`
- **18.2** A campaign has a level select over every level already reached; replaying an old level never lowers
  progress; Continue / PLAY goes to the furthest level. `[review]`
- **18.3** Player-facing text never states how many levels a game has ("300 levels!"). `[lint W]`
- **18.4 Descriptions** (manifest `desc` / `desc_es`, any tagline or blurb): what the game is + what you do, in
  1-2 short sentences, **with no counts** of content (levels, stages, mazes, puzzles, missions, worlds, holes,
  chapters...), in digits or in words ("72 levels", "nine holes"). Example: "Fast-paced twin-stick shooter. Pilot a
  ship and destroy your enemies!" How long one round is ("10 questions a round") and the number of
  difficulty levels ("play the computer at three levels"; owner 2026-12-21) may stay. `[lint E]` `[todo: desc]`
- **18.5** Level games call `report_completion(done, total)` (the owner's 80% alert). Adventure and story games
  (Turned, Beached, The Runner, Stonewater, Voyage of Aeneas, Adventure modes) do not. `[review]`

## 19. Owner additions, Dec 2026
### 19a. Controls: opacity and hide
- **19a.1** Every game on the shared Pad shows 🎮 Controls in ⚙ Options with: UI opacity 0-100% (step 5, live
  preview), Show joystick on/off, Show buttons on/off. Global (`user://pad.json`). `[review]`
- **19a.2** Hidden or 0% controls still work (touch zones stay live; keyboard and gamepad keep working). `[review]`
- **19a.3** The pause button is never hidden and never under 40% opacity. `[shot]`
- **19a.4** A game with its own on-screen buttons offers the same opacity slider; moving to the Pad is preferred. `[review]`

### 19b. Landing footer
- **19b.1** Every Landing has the kit's footer (`make_footer()`), inside the safe area, low contrast, never over a
  button: the small Viral skull logo (~28 dp), the age rating ("Ages 12+" from `content.min_age`), the version
  ("v" + the pack version) and the month-year added (manifest `added`, e.g. "Oct 2026", EN / ES). `[todo: landing_footer]`
- **19b.2** A missing `content.min_age` or `added` leaves that part out. `[lint W]`
- **19b.3** Built once in the kit, never per game; a game's own earlier footer moves to the kit's. `[review]`

### 19c. PC hub fit
- **19c.1** On the PC build every screen (hub, Landing, setup, play, pause, results) fits the window at 16:9,
  16:10, 21:9 and a portrait window: nothing clipped or stretched; spare space shows the game's background, never
  black bars. `[shot]` `[test: test_pc_overlay.gd at 1280x720, 1920x1080, 720x1280]`
- **19c.2** Every button has a mouse hover state. Esc = Android back (N4); games that read Esc themselves are in
  `ESC_OWN_GAMES`. `[test: test_pc_overlay.gd]`
- **19c.3** The PC build draws with Forward+ (`project.godot` `renderer/rendering_method.pc_build`). `[lint E]`

### 19d. Skull-mode badge
- **19d.1** Games with a Skull mode show the animated "Skull Mode" badge on the Landing. One tap toggles Skull mode
  for that game at once (the same pick as ⚙ Options ▸ Look), with no scene reload, a short animation and a sound;
  lit = on. `[todo: skull_badge]`
- **19d.2** The app-wide switch stays in hub Options ("💀 Skull mode"); the hub shows no skull logo to tap. `[review]`
- **19d.3** With Options ▸ Safety ▸ occult on, the badge is hidden and Skull mode stays off. `[review]`

### 19e. Gamepad (Xbox / XInput)
- **19e.1** Every game plays with a gamepad, with no per-game code: a game on the shared Pad gets sticks and
  buttons from the Pad (the on-screen controller hides while the gamepad is used); every other screen gets the
  gamepad pointer (`gamepad_cursor.gd`: stick / D-pad move, A taps or drags, right stick scrolls, B / Start = back). `[review]`
- **19e.2** A game that reads the gamepad itself during play is listed in `GAMEPAD_OWN_GAMES`. `[review]`
- **19e.3** New controls go on the Pad (that is what makes them gamepad-ready). Details: `docs/claude/pad.md`. `[review]`

### 19f. Box budget (owner 2026-12-18: "ERADICATE BOXES")
A **box** is any framed or filled rectangle around a control: a button, a toggle tab, a card, a pill, a panel, a
pop-up's buttons. Game pieces are content, not boxes: dice, tiles, cards, colour swatches (owner 2026-12-21).
- **19f.1** At most **3 boxes** visible on any one screen. A pop-up and the screen under it count together. Over 3
  is an audit **Fail**, not a note. `[boxes]` `[lint E]`
- **19f.2** Swapping the shape is not a fix: a circle, pill, chip or outlined badge around every control is still a
  box. Never apply one treatment to everything. `[shot]`
- **19f.3** Use a mix, none overdone: bare text with a glow or colour change (Home, Close, Back); a drawn picture
  with its name underneath; an underline or colour for the picked option; a bare animated arrow; a tap on the
  thing itself instead of a separate button; a small icon next to a value. `[shot]`
- **19f.4** Keep a box only for the one or two main actions (PLAY, RESUME). Pause menu: RESUME may keep its box;
  Restart, Records, Options, Home are plain text. `[boxes]`
- **19f.5 Every screen is counted** (owner 2026-12-21: play HUD and result overlay included): Landing, setup, level select, play HUD, pause menu, result overlay, every
  pop-up and every in-game screen (tree, shop, creature tab...). List the steps that open them in
  `tools/box_steps.json`, run `python tools/hub.py boxes <id>`, and look at the saved pictures: the tool cannot
  see what a game draws itself. `[boxes]` `[shot]`
  Not counted: the question screens of the IQ Test (id `voodoo_iq`; owner 2026-12-22: "the questions IN GAME
  require there to be boxes"). Its menus, pop-ups, pause card and results are counted like any other.
- **19f.6** A report older than the game's scripts is stale: run the count again. `[lint W]`

**Old hits.** `tools/lint_legacy.json` lists the games that broke §12.5, §3.10 or §18.4 before the lint existed.
For those games the line is a warning; for any other game it is an error. The audit fixes the game and removes
its id from the list. Never add an id.

## 20. Audit checks (from `docs/audit/LESSONS.md`; each cost at least one game a republish)
How to look, not what to build. The audit skill already applies them; they are here so one file holds every check.
- **20.1** Screenshots: 405x720, 1280x720 and 1540x720 (§8.3); 3D games with `--rendering-method forward_plus`.
  In `tools/shot.gd` a `wait` is frames (240 ≈ 4 s) and a `tap` is a fraction of the window. `[review]`
- **20.2** Screenshot and test runs never touch the owner's real saves: use a throwaway user folder (`hub.py boxes`
  and `contact-sheet` do) or copy the save and `stats_<id>.json` first; read a test's header before running it;
  cut a game's `cloud` node in any test that runs the real scene. `[review]`
  `hub.py boxes` and `contact-sheet` run on a hidden desktop and with no sound (2026-12-23; `--show` to watch);
  `boxes` steps `kit:setup_solo`, `kit:setup_multi`, `dialog:<var>` count the kit's setup screens and a game's dialogs.
- **20.3** Look at the Landing, the play screen, the pause menu, the result overlay and every pop-up, each at the
  three sizes; pop-ups also at text scale 1.4. `[shot]`
- **20.4** Play once with sound on: a game with no sound of its own, or a `_sfx` nobody calls, fails. `[review]`
- **20.5** Reread manifest `content` (min_age, descriptors, notes) when a game gains people, weapons or new kinds of harm. `[review]`
- **20.6** A tracker row counts as audited only with a date, the live pack version and a `layouts.csv` row; match
  tracker rows to the manifest by id, never by title. `[review]`
- **20.7** After a failed or timed-out export never publish: revert the version bump at once, export again, check
  the `.pck` date is new, then publish. `[review]`
- **20.8** Before writing a missing feature, search the branches: `git log --all --grep=<feature>`. `[review]`
- **20.9 Landing style fit**: before picking a menu style, look at it with the game's own number of rows on the style
  sheet (`python tools/menu_styles_sheet.py`: full list / two rows / one row, portrait + landscape) and check the
  neighbouring games' `"landing"` values, not only `layouts.csv`. A game's only mode is never marked `"multi"`
  (the kit would name the row "Multiplayer"). `[shot]`
- **20.10 Sizes**: margins and sizes come from the window's short side; a drawn logo is sized by both sides of its
  box; a button's font is fitted to its width as well as its height; art is never placed at a fixed fraction beside
  text rows (measure the text first); nothing is placed a fixed number of pixels under something placed by a share
  of the height. `[shot at text scale 1.4]`
- **20.11** Nothing sits in the bottom-right corner of a kit Landing: the Skull Mode badge lives there. The age
  rating shows once on the Landing, not twice. `[shot]`
- **20.12** A screen's one action button and its result text are never inside a scroll area that can hide them; a
  pop-up's close control never scrolls away; every "can't play here" message has a way out. `[shot]`
- **20.13 Readable in both skins**: text and marks are never the colour of the panel under them; nothing the player
  must read is see-through in a game with `"retro": true`; nothing is signalled through the kit backdrop's colour
  (Classic covers it); a colour chip has a light frame. `[shot in both skins]`
- **20.14** While a result shows, the HUD still describes the round just played, and the overlay covers no control
  the player needs. A bare HUD icon is drawn in code, not an emoji glyph (the font draws it as a coloured tile). `[shot]`
- **20.15** A turn-based game has a `save_path` in its Landing cfg (else no Resume, N5). A level game calls
  `info.level_start()` at each try and `info.fail()` where a try fails without `result("loss")` (§6b.4). `[review]`
- **20.16** A save that New / Restart deletes (story games) does not go on CloudSave (§18.1). A stat whose mode left
  the menus goes into `NO_TIER_BADGES` (§3b.3). `[review]`
- **20.17** A description names only features the game has: write it from the game's How to Play text (§18.4). A
  test never pins a content count without a comment saying where the number comes from. `[review]`
- **20.18** Check both a game's code and the `music.json` play map (game entry, else its category) before calling
  it silent. A game with an on-screen letter keyboard also takes the real keyboard. `[review]`
- **20.19** A template never names another template's file (`hub.py sync` would copy it into every game). Run
  `hub.py sync` right after adding a `sound_lib.gd` preload. `[review]`
- **20.20** 3D: set `directional_shadow_mode` yourself in a small scene (the default is four shadow maps); never
  set a particle node's `amount` or `lifetime` every frame; never add a per-frame offset to a transform another
  function eases (give it a child node); check a held prop from the game camera. `[review]`

## 21. Standalone apps (owner 2026-12-23; plan `docs/STANDALONE_PLAN.md`, code `scripts/common/solo.gd`)
- **21.1** A standalone app is an export flavor of this project (feature tags `solo`, `solo_<id>`; `Config.SOLO` +
  `hub.py` `STANDALONE`), never a fork or a copied kit. Its bundle holds the game, the shared app code and
  nothing of any other game (`hub.py solo <id>` checks). `[lint: lint_solo]`
- **21.2** No hub screens. Every "go to the hub" lands on the game's Landing (`Solo.hub_scene()`); Android back on
  the Landing leaves the app (N4). `[review]`
- **21.3** One door to the hub, worded, on the Landing ("More games →": the hub's Play page); the unlock card may
  repeat it. No other promotion, no third-party ads, no reward for installing the hub. `[review]`
- **21.4** The free part plays with no account and no purchase. The first locked level opens the unlock card on the
  Landing: what was free, what the purchase opens, the price exactly as Google Play reports it (never typed in
  code or text), "Restore purchase", and the sign-in for hub members. `[review]`
- **21.5** Hub subscribers play every standalone free while subscribed (`Config.SOLO_HUB_UNLOCK`). Cloud save
  stays free for everyone. `[review]`
- **21.6** A game reaches `solo.gd` the pack-safe way (`ResourceLoader.exists` + `load`), so the same pack still
  runs in the hub and on older apps. In a standalone the game's ⚙ Options carry the account section
  (`build_account`: sign in, sign out, delete account, privacy policy). `[review]`
- **21.7** Never change the owner's landing art, thumbnail or teaser art for a store page (§9.1): store pictures
  are made from that art and from real play. `[review]`
- **21.8** Reviewer unlock (owner 2026-12-23; Google cannot buy): every standalone has the hidden code field in
  its Options account section (7 taps on the version line, `Solo._version_line`); the right code opens the full
  game on that phone like the purchase (`Solo.comp`), Play Billing untouched. The repo is public: `Config.SOLO`
  holds only the SHA-256 of `<package>:<code>` (`python tools/solo_review.py <id>` makes a new one); the code goes
  to the owner for Play Console "App access", never into the repo, a doc or the board. Test:
  `tools/test_solo_review.gd`. A game where 21.4 cannot hold (IQ Test: the server scores, so an account is
  needed) says so on its first screen and in its listing. [check: `lint_solo` wants `"review"`]
