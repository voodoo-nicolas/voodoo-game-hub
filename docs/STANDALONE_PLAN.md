# Standalone games: plan (draft 2026-12-15, waiting for the owner's OK)

Goal: a few of the hub's best games also ship as their own small Google Play apps. Each one is a
free, ad-free, complete game that sends players to the hub. One codebase: a standalone is a new
**export flavor** of this Godot project, never a fork or a second repo.

Status: nothing built. Google Play listings wait for the DUNS number (organization account).
Per-game store checklist: the `standalone-game-release` skill.

## 1. Which games

Picked for: polish (pack version, `hub.py todo`), a distinct hook that makes a good store page,
no IP risk in the name, works offline, no content that complicates the rating.

**Wave 1** (closest to ready)

| Game (id) | Why | Gaps (`hub.py todo`, 2026-12-15) |
|---|---|---|
| Neon Blast (`geometry_wars`) | Most polished arcade game (pack v35); trailer-friendly | none |
| Ink Ninja (`ink_ninja`) | Featured; missions, secrets, night stages | desc, Skull badge |
| Beached (`wilson`) | Nothing like it on the store: castaway life on the real clock, daily return | none |
| Bridge Master (`bridge_master`) | Physics puzzle, broad audience, levels | per-level fail count |
| Water Flow (`water_flow`) | 66 levels, broad audience, "water puzzle" searches | none |

**Wave 2** (search-volume funnels, or still has gaps)

| Game (id) | Why | Gaps |
|---|---|---|
| Voodoo IQ (`voodoo_iq`) | "IQ test" is a huge search; the hub's one priced game ($1.99 plan) | Landing, Skull, sounds, cloud save, desc; store text must not claim a certified IQ |
| Sudoku (`sudoku`) | Keyword magnet, crowded market, cheap to ship | none |
| Chess (`chess`) | Keyword magnet; puzzles + Daily games | none (chess_daily SQL not run) |
| Evolution (`evolution`) | Original | sounds, cloud save, desc |
| Stonewater (`wolf_pack`) | Open-world 3D wolves, strong screenshots | Skull, cloud save, desc; 3D size and phone speed unknown |

**Not as standalones**: party / Truth or Dare (drinking-game history, Families policy); casino games
(Video Poker, Blackjack: "simulated gambling" rating; the Casino split in `docs/claude/poker-revamp.md`
is a separate decision); Turned (bar setting, first slice only); Camera Hunter (camera permission);
dev-category games (DEATH, Beached 2); anything whose title is someone's trademark
(the `wordle` id, Geometry Wars: only the Neon Blast name ever shows).

**Hard rule from Play policy**: no clones. Google's spam / repetitive-content policy can suspend
the whole developer account (and the hub with it) for many near-identical template apps. A few
distinct, complete games; never "one app per game".

**Every one is not phone-tested.** A standalone faces store review and fresh players with no hub
around it: phone-test each on the A52 before its closed test.

## 2. How each standalone draws players to the hub

1. **Landing "← Hub" becomes "More games"** (N1 keeps its place): opens the hub if installed
   (deep link to this game's spot), else the hub's Play page with an install referrer
   (`utm_source=<id>`) so we can see which standalone brings players.
2. **One gentle card at a natural stop** (after a win or a finished day, max once a session, never
   mid-play): "Liked this? N more games free, no ads: Get the hub". N from the manifest.
   Not an ad (our own app, no ad network), so the no-ads rule holds.
3. **Progress follows the player**: same Supabase account and CloudSave keys as the hub; sign in in
   the hub and your Beached island / Ink Ninja missions are already there. Same leaderboards
   ("top players across Viral").
4. **Sister-game shelf** on the Options/Credits screen: 3-4 hub game tiles that open the hub.
5. **Store pages**: title "<Game> by Viral" (from `Brand`), first line of the description
   "Part of <hub>: N free games, no ads". Same icon frame on every app so the developer page reads as
   one family; Play's "More by Viral" row does the rest.
6. **No rewards for installing the hub** (Play restricts incentivised installs). Skins stay free.
7. Each standalone takes its own keywords (sudoku, IQ test, castaway survival...) the hub listing
   can't rank for: that's the main reason to do this.

## 3. What has to change

**Build (APK-side, one-time)**
- A `solo` mode: feature tag `solo_<id>` per standalone preset; `run/main_scene.solo_<id>` (like
  the existing `trace_dev`) boots a small `solo_boot` scene: brand intro → the game's Landing.
  No hub home, browser, profile, friends, store.
- `Config.SOLO_GAME` (read from the feature tag) so the kit knows: `home_kit.gd go_hub()` and
  `ui.gd` / `settings_drawer.gd` hub links go to "More games" instead of `hub.tscn`.
- Game bundled in the app (like the PC/web presets: game folder + shared kit + its media tiers);
  no pack download. Updates go through Play. This also stays clear of Play's rule on downloading
  code, which the hub's pack system has to keep in mind anyway.
- `hub.py`: a `STANDALONE` table (id → package id, app name, version code), `sync` writes one
  preset each, `hub.py solo <id>` builds the signed `.aab`, `check` lints the table. Version codes
  per standalone, separate from the hub's `BUILD_NUMBER`.
- Target API 36 (Play's rule since 2026-08-31): check what Godot 4.7.2's Android template sets.
  Strip unused permissions (INTERNET stays only if sign-in/leaderboards are in).
- Sign-in: Supabase OAuth redirect + Google sign-in need each new package id (and its SHA-1)
  registered; deep-link scheme per app.

**Per game**
- Close its `hub.py todo` gaps (table above); standalone players see the game cold.
- Icon 512, adaptive icon layers, feature graphic 1024×500, 4-8 screenshots, EN+ES store text
  (owner approves store-listing text), privacy policy section, Data Safety answers (Supabase
  account, leaderboards), IARC rating.
- Credits screen from `media/CREDITS.json` (licences already recorded).

**Account / timing**
- DUNS → organization account. Check before it lands: whether the hub app (`com.viral.gamehub`) moves
  to it by Play's app transfer (package id kept) or the personal account stays.
- If the apps stay on the personal account, each new app needs its own closed test: **12 testers
  opted in for 14 days**. One Google Group of testers can join every app at once, so all wave-1
  closed tests can run in parallel while we wait for DUNS. Organization accounts are reported to
  be exempt (not confirmed on Google's page).

## 4. Open decisions (owner)
1. Package ids: permanent once uploaded. Proposal `com.viral.<name>` (e.g. `com.viral.neonblast`),
   next to the hub's `com.viral.gamehub`. (The release skill says `com.viralgamehub.<name>`: pick one.)
2. Wave 1 list as above?
3. Standalones: sign-in + cloud save + leaderboards in (stronger hub link, needs INTERNET and
   Data Safety "account data"), or fully offline?
4. Personal account closed tests now, or wait for the organization account?

## Order of work once agreed
1. `solo` boot + kit "More games" + `hub.py solo` (APK-side; one app release later carries the kit change).
2. First standalone end to end: Water Flow or Neon Blast (fewest gaps), internal test on the A52.
3. Remaining wave 1, store assets, closed tests.
