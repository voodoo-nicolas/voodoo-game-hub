# Rust Pilot (id techwars): menu map

Tier: **flagship** (own screens on the shared `menu_carousel.gd` base: a mission path on the picture of its place, a live 3D hangar).

| Action | Where |
|---|---|
| Play the next mission | LANDING: PLAY > CAMPAIGN opens on it > START (2 taps) |
| Resume a fight | LANDING: PLAY reads RESUME + the mission's name (1 tap) |
| Pick another mission | CAMPAIGN: ◀ ▶, or a tap on its node |
| Easy / Normal / Hard | CAMPAIGN and SURVIVAL: three words over START |
| Survival in any place already reached | CAMPAIGN: the word Survival between ◀ ▶ > ◀ ▶ > START |
| Choose the way into the city (some missions) | after START: YOUR WAY IN, seen from above: tap a mark, GO IN; ◀ ▶ / 1 2 3 / Enter on a PC; 🏠 Home |
| Read the story again | CAMPAIGN: the word Story beside Survival > ◀ ▶ through the chapters so far; a tap closes it |
| Host an online battle (2 to 4) | LANDING: ONLINE > place ◀ ▶, Equal mechs / Own upgrades > HOST (then the hub's table lobby) |
| Join one | LANDING: ONLINE > JOIN WITH A CODE; an invite from a friend opens the same lobby |
| Build your own mech: helmet, torso, rear, legs, both arms (any weapon), drone, paint, trim | LANDING or CAMPAIGN > HANGAR: tap the place on the mech, ◀ ▶, BUY n then CONFIRM n, FIT IT / FITTED |
| Parts (armor, engine, gun power, shield, magazines, cooling, jets, targeting; 5 steps for XP, some have a sixth from a feat) | HANGAR > Upgrades > Upgrades, same button |
| Modules (one at a time) | HANGAR > Upgrades > Modules, same button |
| Chips found on missions: fit three, take out, where the next one is | HANGAR > Upgrades > Chips |
| Which song plays, next, less, never, more | in play: N / B (PC); Pause: under the title; Options: Now playing |
| Feats: what each brings and how far you are | HANGAR > Upgrades > Feats; also on the locked thing itself |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records) |
| Look speed, right arm by itself (touch), picture quality | LANDING: ⚙ (kit Options), also in Pause |
| Skull mode, sound, text size | ⚙ Options (kit) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Repair Kit (help) | Pause (kit helps) |
| Restart, Home | Pause; after a fight: NEXT MISSION / GO ON (from the last objective) / TRY AGAIN, Hangar, Home; online NEXT BATTLE (host only), Hangar, Home |

## Screens
- **LANDING**: the owner's picture (`landing_bg.jpg`, 2026-12-30), whole, its name painted in, the same in both looks.
- **CAMPAIGN** (setup): the picture of the place, five missions as a path, the fifth a boss; fifteen dots, three pages to a place.
- **STORY** (no menu: one picture, a title, two or three sentences): before the first fight, and after a boss when the end card is left.
- **YOUR WAY IN** (setup, one decision): the live city from above, three marks on its wall, what guards each and what lies behind it.
- **HANGAR** (setup): the whole mech in 3D, nine places named round it with thin lines; what you look at is on it at once.
- **UPGRADES** (setup): four words, one thing at a time, the mech beside it.
- **SURVIVAL**, **ONLINE** (setup): the picture of the place.
- Thread: two cogs. They turn beside each screen's title; the mission you stand on sits in a bigger one.
