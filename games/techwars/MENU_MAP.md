# Rust Pilot (id techwars): menu map

Tier: **flagship** (own screens on the shared `menu_carousel.gd` base: a mission path on the picture of its place, a live 3D shop).

| Action | Where |
|---|---|
| Play the next mission | LANDING: PLAY > CAMPAIGN opens on it > START (2 taps) |
| Resume a fight | LANDING: PLAY reads RESUME + the mission's name (1 tap) |
| Pick another mission | CAMPAIGN: ◀ ▶, or a tap on its node |
| Easy / Normal / Hard | CAMPAIGN and SURVIVAL: three words over START |
| Survival in any place already reached | CAMPAIGN: the word Survival between ◀ ▶ > ◀ ▶ > START |
| Read the story again | CAMPAIGN: the word Story beside Survival > ◀ ▶ through the chapters so far; a tap closes it |
| Host an online battle (2 to 4) | LANDING: ONLINE > place ◀ ▶, Equal mechs / Own upgrades > HOST (then the hub's table lobby) |
| Join one | LANDING: ONLINE > JOIN WITH A CODE; an invite from a friend opens the same lobby |
| Weapons of both arms: look, buy, take | LANDING > SHOP > Right arm / Left arm: ◀ ▶, BUY n then CONFIRM n, SELECT / IN USE |
| Parts (armor, shield, cooling, jets, targeting; 5 steps for XP, the sixth from a feat) | SHOP > Parts, same button |
| Modules (one at a time) | SHOP > Modules, same button |
| Paint | SHOP > Paint, same button |
| Feats: what each brings and how far you are | SHOP > Feats; also on the locked thing itself |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records) |
| Look speed, right arm by itself (touch), picture quality | LANDING: ⚙ (kit Options), also in Pause |
| Skull mode, sound, text size | ⚙ Options (kit) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Repair Kit (help) | Pause (kit helps) |
| Restart, Home | Pause; after a fight: NEXT MISSION / GO ON (from the last objective) / TRY AGAIN, Shop, Home; online NEXT BATTLE (host only), Shop, Home |

## Screens
- **LANDING**: the owner's picture (`landing_bg.jpg`, 2026-12-30), whole, its name painted in, the same in both looks.
- **CAMPAIGN** (setup): the picture of the place, five missions as a path, the fifth a boss; fifteen dots, three pages to a place.
- **STORY** (no menu: one picture, a title, two or three sentences): before the first fight, and after a boss when the end card is left.
- **SHOP** (setup): six words, then one arm, or the whole suit in its paint, turning in 3D.
- **SURVIVAL**, **ONLINE** (setup): the picture of the place.
- Thread: two cogs. They turn beside each screen's title; the mission you stand on sits in a bigger one.
