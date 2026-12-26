# Standalone games: plan (2026-12-15; owner decisions added 2026-12-23; building started with Ink Ninja)

## 0. Owner decisions, 2026-12-14 to 2026-12-23 (these win over anything older below)

- **Hold lifted (2026-12-23):** standalone builds start now, in parallel with the game audit.
- **Model = PREMIUM:** a short trial OR free first level(s) OR a free demo, then paid. Picked per
  game and confirmed with the owner. The "$1.99/month for every standalone" line in §1 is no longer
  the rule; it is one of the prices under test.
- **Price test:** Ink Ninja = **one-time unlock** (in-app product, not a subscription);
  Beached 2 = $1.99/month subscription. Then decide the rest.
- **Hub subscribers get every standalone free while subscribed** (confirmed 2026-12-14). Access
  ends when the hub subscription ends.
- **Package ids:** `com.viral.<game>` (confirmed with the owner before each first upload).
- **Hub prices today:** 15-day free trial, then $2.99/month for 3 months, then $4.99/month.
- Subscription standalones: trial the same as the hub (15 days); after it the first levels / daily
  mode stay free forever.
- **Cloud save and skins stay free for everyone.**
- **No third-party ads, ever.** First-party promotion of the hub only: one clear "more in the hub" door.
- **No Play Games Services at first.**
- **Owner art:** never remove, replace, redraw or re-crop the landing art, thumbnail or teaser art.
- **Play rule:** every new app needs a closed test with 12 opted-in testers for 14 days before
  production, so the first signed `.aab` per game is the bottleneck.
- **Standalone list (2026-12-23, replaces §2):** IQ Test, Ink Ninja, Neon Blast, Creation, Evolution,
  Wire Up, Stonewater, DEATH, Beached 2 (replaces Beached), Road Rage, Chess, Poker, Camera Hunter,
  The Runner 2 (replaces The Runner). First the already-audited ones: Ink Ninja, Neon Blast,
  Stonewater, Beached 2, The Runner 2, IQ Test.

| App | Package | Model | Free part | Product | Status |
|---|---|---|---|---|---|
| Ink Ninja (`ink_ninja`) | `com.viral.inkninja` (Play app created 2026-12-23) | one-time unlock, USD 3.99 (owner 2026-12-23) | Act 1 = stages 1-4 (first boss included), no account needed | `inkninja_unlock` (in-app product, bought once) | see `docs/standalone/ink_ninja/PLAN.md` |
| IQ Test (`voodoo_iq`) | `com.viral.iqtest` (Play app created 2026-12-23) | one-time unlock, USD 2.99 (owner 2026-12-26; was 4.99) | ONE scored all-sections test with its full result + Practice, no account needed (guest) | `iqtest_unlock` (in-app, one-time) |

§5 answers: (1) `com.viral.<game>`; (2) 15 days for subscription standalones; (4) Ink Ninja first;
(5) first levels / daily mode stay free. (3) Thrust multiplayer is still open.

---
(Below: the 2026-12-15 plan as written. Where it differs from §0, §0 wins.)


Business model (owner, 2026-12-15): the hub holds every game, with a trial, then a subscription.
Games that are **not** standalone exist **only in the hub**. A few games **also** ship as their own
Google Play apps; they are the shop window that pushes players to the hub subscription.
One codebase: a standalone is an **export flavor** of this Godot project, never a fork or a second repo.

Status: nothing built. Start on the current (personal) Play account now; don't wait for DUNS.
Per-game store checklist: the `standalone-game-release` skill.

## 1. Prices (owner, 2026-12-15)

| What | Price | Where it's defined |
|---|---|---|
| Hub, all games | $4.99/month; Play offer: 7-day free trial, then $2.99 for the first 3 months | `config.gd` `STORE_*`, `docs/BILLING.md` (unchanged) |
| One paid game inside the hub | $1/month (our 3-day trial) | same (unchanged) |
| **Standalone app** | **$1.99/month** | new: one subscription product per standalone app |

- Why someone switches: "this game alone $1.99/month, **or every game for $2.99**" (intro), then $4.99 for 150+.
- A game is cheaper inside the hub ($1) than as a standalone ($1.99). That's on purpose: it
  also pulls people to the hub.
- A Play subscription only works inside the app that sold it. **Supabase entitlements bridge
  it:** a hub subscriber who signs in to a standalone gets it unlocked. So "subscribe to the hub,
  get this game too" is true. It needs sign-in in the standalone.
- Billing is not live: `feature/launch-billing` is not merged. Paid standalones depend on it.
- When this is built: new product ids go in `config.gd` + `docs/BILLING.md` + `_shared/store.ts`
  (`hub.py check` keeps them in step), and STANDARDS gets the standalone rule in the same commit.

## 2. Which games (owner's list, 2026-12-15)

Gaps = `python tools/hub.py todo <id>` on 2026-12-15. **None is phone-tested.**

**Wave 1**: our own ideas, or games nobody owns (chess, poker, pipe puzzles).

| Game (id) | Gaps | Notes |
|---|---|---|
| Ink Ninja (`ink_ninja`) | desc, Skull badge | achievements pay 2140 pts (cap 1000) |
| Beached (`wilson`) | none | real-clock castaway sim |
| Wire Up (`pipe_flow`) | sounds, per-level fail count, desc, Skull badge | |
| Chess (`chess`) | none | `chess_daily` SQL not run (Daily games) |
| Poker (`video_poker`) | cloud save, desc | Play "simulated gambling": declare it, rating likely Teen / PEGI 12+; no real money, no buying chips (already so) |
| Camera Hunter (`hue_hunt`) | none | CAMERA permission + Data Safety; check no picture leaves the phone; torch needs native code (not built) |
| Stonewater (`wolf_pack`) | Skull, cloud save, desc | 3D: app size and phone speed unknown |

**Wave 2**: modelled on a specific known game (owner, 2026-12-15). Before listing, each gets an
IP review (`docs/IP_AUDIT.md`): rules and genre are free to use; names, art, level layouts, the
other game's look and lists (e.g. alchemy recipes) are not.

| Game (id) | Gaps | Notes |
|---|---|---|
| Neon Blast (`geometry_wars`) | none | only "Neon Blast" may show anywhere (the id is a trademark); package id from the title |
| Water Flow (`water_flow`) | none | |
| Bridge Master (`bridge_master`) | per-level fail count | |
| Creation (`creation`) | sounds, cloud save, desc | check its recipe list is ours |
| Evolution (`evolution`) | sounds, cloud save, desc | |
| DEATH (`death`) | dev category, M0-M2 only | once complete |

**Later**: Thrust (`hover_duel`, gap: desc) after online multiplayer is added.

14 apps in all. That's fine under Play's spam / repetitive-content policy because every one is a
different game. It is still the ceiling: never template-clone apps, the whole account (hub
included) is at stake.

**Before each one's closed test:** close its gaps, phone-test on the A52; a standalone player sees
the game cold, with no hub around it.

## 3. How each standalone pushes players to the hub

1. **Landing "← Hub" becomes "More games"** (same place, N1): opens the hub if installed, else
   the hub's Play page with an install referrer (`utm_source=<id>`) to see which app brings players.
2. **The trial-end / paywall screen** shows both prices side by side: $1.99 this game, or the hub
   (7 days free, $2.99 for 3 months, 150+ games).
3. **One gentle card at a natural stop** (after a win or a finished day, max once a session, never
   mid-play): "N more games, no ads: Get the hub". Our own app, no ad network: no-ads rule holds.
4. **Progress follows the player**: same Supabase account, CloudSave keys and leaderboards as the
   hub. Install the hub, sign in, your save is already there.
5. **Sister-game shelf** in Options/Credits: a few hub-only game tiles that open the hub.
6. **Store pages**: "<Game> by Viral" (names from `Brand`), first line "Part of <hub>: 150+ games,
   no ads"; same icon frame on every app so the developer page reads as one family.
7. **No reward for installing the hub** (Play restricts incentivised installs).
8. Each standalone ranks for its own keywords (chess, poker, castaway survival...) the hub can't.

## 4. What has to change (when planning ends)

**Build (APK-side, once for all standalones)**
- `solo` flavor: feature tag `solo_<id>` per preset; `run/main_scene.solo_<id>` (like `trace_dev`)
  boots a small brand intro → the game's Landing. No hub home, browser, profile, friends.
- `Config.SOLO_GAME` from the feature tag: `home_kit.gd go_hub()`, `ui.gd`, `settings_drawer.gd`
  send "More games" to the hub instead of `hub.tscn`.
- Game bundled in the app (like the PC/web presets: game folder + shared kit + its media tiers); no
  pack download; updates through Play.
- Store in solo mode: one product `solo_<id>_monthly`, trial, the side-by-side hub offer, entitlement
  check against Supabase for hub subscribers.
- `hub.py`: `STANDALONE` table (id → package id, app name, version code); `sync` writes the presets;
  `hub.py solo <id>` builds the signed `.aab`; `check` lints it.
- Target API 36 (Play rule since 2026-08-31): check Godot 4.7.2's template. Only the permissions
  each app uses (INTERNET for sign-in/billing; CAMERA for Camera Hunter).
- Sign-in: each new package id (+ SHA-1) registered for Google sign-in and the Supabase redirect.

**Per game**: gaps above; 512 icon + adaptive layers, 1024×500 feature graphic, 4-8 screenshots,
EN+ES store text (owner approves), privacy policy section, Data Safety, IARC rating, credits screen
from `media/CREDITS.json`.

**Account / timing**: personal account → each app: closed test, 12 testers opted in 14 days. One
Google Group joins every app, so all clocks run at once. When DUNS comes, Play's app transfer moves
apps to the organization account, keeping package ids.

## 5. Still open (owner)
1. Package ids (permanent): proposal `com.viral.<name>` (`com.viral.neonblast`), beside
   `com.viral.gamehub`. The release skill says `com.viralgamehub.<name>`: pick one.
2. Standalone trial: 3 days like paid hub games, or 7 like the hub?
3. Thrust multiplayer: its own planning task.
4. Which wave-1 game goes first (proposal: Beached or Chess, fewest gaps).
5. What's free forever in a standalone after the trial (nothing, or first levels)?
