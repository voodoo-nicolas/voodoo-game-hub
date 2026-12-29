# Stonewater overhaul: audit, roadmap, log

Started 2026-12-22 from the owner's "complete game overhaul" directive and the Dec-2026 audit. Owner's direction:
"an actual wolf-life simulation wrapped in an open-world adventure, rather than simply another animal exploration
game"; "distinguish between improvements that are actually possible with the current engine and hardware and
improvements that would require a fundamental architectural change... if that's the situation, then do the
architectural change"; season = "right in the change from autumn to winter... lots of color on the trees in the
warmer section of the map, and in the colder areas, snow". What is built is described in `docs/claude/stonewater.md`.

## 1. Audit (2026-12-22, pack v25 as live)

### What the engine can do, and what needed a new structure

| Area | Finding | Kind |
|---|---|---|
| Animals | 219 fixed slots in 36 herds. Every animal hunted came back at dawn; hunting changed nothing past the day. No drinking, no births, no other predator ever took prey. | **Structure** |
| Pack | Five fixed wolves handed out by rank. No ages, no recruits, no pups, nobody could join or leave. | **Structure** |
| Territory | A border mark was a tick that stayed for ever. Rival packs refilled every dawn whatever the wolf did. | **Structure** |
| Save | Pack saved by place in the list, no version number. | **Structure** |
| Drawing | Every tree at full detail (1,570-2,950 triangles) out to 110-230 m and again in the shadow passes; land drawn to 450 m with day haze solid at 140 m; no automatic low setting for weak chips. | Engine can do it |
| Look | One summer palette for the whole land; snow only by a hard 32 m step. | Engine can do it |

The structural items are answered by the **life layer** (`wolf_pack_life.gd`, section 3). The flat engine itself
(one step function, no nodes, testable headless) stays: it is not the limit.

### Bugs found
- **Progress blocker**: the Challenger's roster has no Sable; a world reloaded after task 8 had lost her, and tasks
  9 and 10 could not be given. Fixed: one land, one pack (everyone who joined stays), and the pack is saved by name.
- Map screen: four framed buttons (STANDARDS §19f allows three boxes). Now bare.
- Caribou wore the elk's coat; moss on rocks swayed like leaves (drawing stream).
- The browser description was a long list (§18.4). Now two short sentences.

### Baseline speed
See section 4 (filled from `tools/bench_wolf_pack.gd`).

## 2. Roadmap

Done in round 1 (this log, section 3-4): the life layer, the Sable fix, the pack page, faster drawing, the season.

Next rounds, in order of what they give the player:
1. **Seen, not only told**: pups at the den mouth in 3D, the come-and-go kills as bodies in 3D, a lone wolf's own
   coat, packmates of different sizes by age.
2. **The pack lives by itself**: packmates hunt, eat and rest when not ordered; a hurt wolf limps until dawn;
   greeting at the den.
3. **Tracks and sign**: prey trails that last (the engine's `trails` list is the start), fresh and old scent,
   tracks in snow in the Snowpeaks (today only on whole-snow maps).
4. **Story chapters** after Sable's tasks, tied to the pack's year (the Greymane boss by name, Ash as a wolf in the
   world, Sable's last walk).
5. **Events that come and go** from the idea bank: fire, flood, drought, a trapped animal, poachers.
6. More species with their own habits (moose in the marsh, goats on Skyfang's flanks, beavers, cougar).
7. Badges for the life layer (the 1000 points are all given: needs a re-split, owner's call).
8. Cloud save for the open world (the fog picture is ~0.9 MB: needs a smaller form first).

## 3. The life layer (2026-12-22)

`scripts/games/wolf_pack/wolf_pack_life.gd`, open world only, `engine.life`, saved under `"life"` (engine save now
carries `"v": 2`). Test: `tools/test_wolf_life.gd` (engine only, writes no user files).

- **Herds are populations.** Each big-game herd has a grazing ground, a watering place (nearest bank within 4200 px)
  and cover (nearest thick forest). It walks to water after sunrise and before dusk, into cover in a storm or
  blizzard, and shifts its grazing patch four times a day. At dawn it grows by its own numbers
  (`GROW_BIG` 0.5 x n x (1 - n / room)): a herd of 7 hunted down to 1 needs about a week; a herd hunted out leaves
  its ground empty for `RETURN_DAYS` 3 dawns, then two newcomers wander in. Farm animals, small game and the four
  migrating herds keep their own ways of moving; all of them breed by the same rule.
- **Other hunters.** At dawn each rival pack that still lives in its land takes one animal (55 %), each bear 25 %.
  What they leave is a kill on the ground with meat for two days (`DYN_KILLS` 8 slots at the end of
  `engine.carcasses`; ravens find them). The wolf's own kill leaves one too.
- **The den's meat store** (`larder`, in meals, max 14). A big kill puts a bellyful (`belly`) in the hero; walking
  into the home den puts it in the store. Grown packmates bring 0.6 meals a dawn each, less when the valley's herds
  are thin. From Hunter up, eating at the den takes from the store (a pup is fed whatever it holds).
- **Wolves are individuals** (`wolves`: id, name, sex, day born, role, bond, state). The five story wolves have
  fixed ids. `engine.pack` entries carry `wid` and `story`.
- **Pups.** With Sable's ten tasks done, a litter (3-5) is born in the den two dawns later. Each pup eats one meal a
  dawn; a hungry pup does not grow that day; three hungry dawns in a row and one is lost. At `ADULT_DAYS` 8 a pup
  runs with the pack (`PACK_MAX` 8 wolves beside the hero); with a full pack it leaves to find its own land. The
  next litter comes 12 dawns after the last has grown.
- **Lone wolves** (from Hunter up, at most two): one turns up by a herd in an open land (40 % a dawn). It is a rival
  record with `lone` (the pack does not fight it, it does not attack). Trust grows by a calm wolf near by (to +30),
  a howl in earshot (+14), a kill near by (+35: it comes to feed); sprinting at it costs trust; a bite ends it. At
  100 it joins with its own name and job. It moves on after five dawns. The compass line shows its name and trust.
  A wolf that came from the wild and reaches full bond with an Alpha becomes the mate (next litters one bigger).
- **Territory.** Every border mark has a freshness that falls to nothing in `FRESH_DAYS` 5 dawns (1.6 x faster
  where a rival pack lives); walking a stale mark renews it. A land is **held** when half its marks are fresh and no
  rival pack lives there. A pack driven off a land with a fresh border stays away (it used to refill every dawn);
  let the border fall under 0.3 and it is back.
- **Raids.** A pack beside a weak home border, or one whose land was never marked while the store is full, grows
  bold; after two such dawns it raids: a warning howl at dusk, two or three raiders after dark. Driven off: the den
  is safe. Left alone at the den for 75 s they eat from the store, halve the home marks and go.
- **The pack's year** (after the tasks): raise a litter, run with a pack of eight, hold every land, drive the
  Greymanes off the steppe. All four: the wolf becomes an Elder (rank 5, which the open world could not reach).
- **Screen**: banners for every event; the map has a second page, "The pack" (wolves with age and bond, the den's
  store and pups, each land's hold, herds and owner, the pack's year), text and thin bars only.
- **Old saves** load: no `"life"` = the land starts its new life from where the save stands (marks made count as
  fresh, the store starts at 4 meals).

In the 3D world (added the same day, `_sync_animals` / `_build_extras` in `wolf_pack_world.gd`): pups are small
wolves at the den (0.36 to 0.82 of a wolf as they grow), a lone wolf has a coat of its own and no glowing eyes, another
hunter's kill lies where it was left and goes when it is old or eaten. Code loads and the scene runs; none of the three
has been looked at in a picture yet (each needs days of play to appear).

Not built in this round (honest list): packmates still do not hunt alone; no badges for the new stats; nothing is
hand-played or phone-tested.

## 4. Drawing speed and the season

Measured on the owner's PC (Intel UHD Graphics 600, Forward+, 1280x720), median ms per frame standing still.
Tool: `tools/bench_wolf_pack.gd`; numbers and pictures in `D:/code/worktrees/_shots_wolf/bench/`.

| Setting | Spot | Before | After | Draw calls | Triangles |
|---|---|---|---|---|---|
| Medium / Medium | meadow | 231.7 | 78.9 | 677 → 482 | 256,659 → 171,025 |
| Medium / Medium | Westwood forest | 232.9 | 73.0 | 451 → 344 | 203,164 → 149,470 |
| Medium / Medium | Snowpeaks | 179.6 | 55.1 | 369 → 304 | 167,909 → 96,425 |
| Low / Near | meadow | 122.3 | 31.7 | 270 → 207 | 102,147 → 73,633 |
| Low / Near | Westwood forest | 118.4 | 36.3 | 194 → 170 | 93,787 → 72,963 |
| Low / Near | Snowpeaks | 82.5 | 30.7 | 163 → 158 | 72,968 → 41,570 |

Read the times with care: other Godot runs were going on the same PC. The same new build measured 104-113 ms (Medium,
forest) in two earlier runs and 60-73 ms in two later ones, and the "before" was taken once. Draw calls and triangles
do not depend on that. The frame is limited by the graphics chip's pixel work, not by the game's own code (2-3 ms).

What changed (all in-engine, no new structure needed):
- Trees: full model only near (30 / 42 / 58 m by quality); further off a stand-in of 94-170 triangles built from the
  model's own outline (pines keep their tiers), grouped per 16 m cell. Near trees no longer cast their own shadow: the
  stand-in shape does.
- Shadows at Medium: one sheet to 45 m (was two to 60 m). Fine ground and small creatures cast none.
- The camera stops drawing where the haze is solid. The rim mountains are cut in pieces so hidden parts are skipped.
- Small props, fence parts and crop fields are drawn only near (a corn field was 457,560 triangles in one piece).
- Rivals, people, bears and dogs out of sight are hidden and their animation stopped.
- `world.auto_gfx()`: on an Intel HD / UHD chip (not Iris / Arc) or a software renderer the game starts at Low / Near
  with the 3D picture at 0.6 scale. Only while the player has never chosen a setting (`_view_load` in the game).

The season (owner 2026-12-22): fixed at autumn turning to winter. `world.cold_at / dry_at / warm_at` give each spot
its share. Warm lands: leaves turned gold, orange and red per plant, leaf litter on the forest floor, autumn grass.
Steppe: dry gold. Toward the Snowpeaks: frost, then patchy first snow, then snow; snow on a tree is decided per tree.
The 2D map follows (`terrain.autumn`, `map_color`).

Bugs fixed on the way: moss on rocks and logs swayed like leaves; wheat took the first map's colour; the caribou's
coat call did nothing (they looked like elk).

Open in this part: falling leaves, snow flurry and cold breath run but were not seen in any still; a few Westwood
broadleaves keep the old lime green; the change from full tree to stand-in was judged from stills only, never watched
moving; High quality and the Far view distances were not measured; no phone or web run.

## 5. Log
- 2026-12-22: audit; owner art untouched (only the owner's own landing picture added 2026-12-13); life layer,
  Sable fix, pack page, Spanish, description, How to Play tips.
- 2026-12-22 (later): drawing speed and season in (section 4). Owner's compass frame (howling wolf / pines, blue howl
  glow, gold scent glow: `games/wolf_pack/art/compass_frame.webp`, `compass_glow.webp`), paw in the round button.
  Audit fixes: Landing (menu line on the painted name; name cut on a phone; Skull badge from an empty `_set_skin`),
  box-free pause and Pause / Options pop, 2D map in autumn. Tests: `tools/test_wolf_life.gd` 57 checks pass,
  `tools/test_wolf_pack.gd` passes (one check rewritten for the new dawn rule).

## 6. Round 2 (2026-12-22, owner: "make it better": look, feel, enemies, the hunt loop)

Feel (engine, tested by `tools/test_wolf_feel.gd`, 24 checks):
- Movement: four rates instead of one (GRIP_GO 6, EASE 8, STOP 11, TURN 12): 22 frames to a trot, 12 to stop. `hero.lean`
  (-1..1) rolls the 3D wolf into a turn; `hero.land_t` squashes it on landing.
- Jump: `jump_h()` rises in 40% of the time and falls faster and faster. A tap is a short hop (JUMP_SHORT 0.55), a held
  press the full one. A Bite pressed in the air waits 0.15 s for the landing. An animal that left the jaws' reach within
  0.14 s can still be bitten (this game has no ledges: that is what "coyote time" became here). The wolf has no physics
  body, so there is no floor snapping to set: it is placed on the ground every frame.
- Hits: the engine sends ["hit", at, direction, weight, who]. The game holds the picture 30-100 ms on its own clock
  (`_hit_stop`; never Engine.time_scale, which is the whole app's), shakes (`world.shake`), and puffs dust the way the
  blow pushes (`world.burst`). Bitten animals and rivals are shoved; a harder blow throws the hero further.
- Rival wolves (`_rival_fight`): close in, take a place on a ring (a different side each), wind up (`r.tele`, shown as a
  crouch and a red arc), lunge in a straight line set when the wind-up ends, recover. A wolf that moved or is in the
  air is missed; a miss leaves the rival open longer; a bite on an open rival counts 1.5x; a bite during the wind-up
  breaks it off. One attacks at a time (two from Challenger, three in a crowd); the warning is 0.6 s at the lowest rank,
  0.36 s at the top, 0.7 s for a boss.
- The hunt loop was the same every time (sense, chase the weak one, hold, eat). New choice: every big herd of four or
  more has a leader (`prime`, 14% bigger, gold ring): twice the meat and experience, a longer hold and a harder kick,
  and while it is held a herd-mate paws the ground and charges (lets go of the hold if it hits). Answers: let go and
  step aside, jump, or have the pack on Guard (a packmate in the way turns the charge).

Look (wolf_pack_world.gd; tiers in `_look_tier`):
- Every tier: AgX tone curve, haze that glows toward the sun, shadows never fully black, rim light, night fill light
  (NIGHT_FILL). Medium and up: surface detail (grain, bumps, moss, bark, slope snow: SURF_SHADER), haze tinted by the
  sky. Glow from High (Medium on other than weak chips). New fourth tier "Ultra quality": SDFGI, SSAO, volumetric fog,
  blended 4-split shadows, only on the PC renderer (elsewhere it is High). VoxelGI is not used: it is baked for one
  fixed box and this land is built as the wolf walks.
- Trees: new leaf shader (gusts, dark inside, light through the leaves, per-tree hue), deeper pines, more orange and
  red, per-tree switch between the full tree and its far shape.
- Camera: damped spring, field of view 62 to 69 at a sprint, shake by trauma, far blur from 60 m on High and up.
- Not built: edge wear (the models carry no curvature data), height fog (Godot applies it at any distance, so it
  would fog low ground next to the camera), GPU particles (CPU ones, so the web build has them too).

Frame time on the owner's PC (UHD 600, Forward+, 1280x720). The PC is noisy (+-8 ms between identical runs), so Low was
measured old code against new code, back to back, twice: the chip's time per frame averaged 28.6 ms old and 29.9 ms new
(meadow 25.7 / 32.9 against 33.5 / 27.8, forest 38.0 / 34.4 against 34.0 / 38.4, snow 20.3 / 20.1 against 23.1 / 22.3).
Low is as fast as before, not faster; snow about 2 ms slower. Medium is faster on weak chips (drawn at 0.8 size: meadow
142 to 71 ms of chip time, one run each). High is not faster. Ultra: 390-670 ms a frame here, for real graphics cards.

Seen in pictures (`D:/code/worktrees/_shots_wolf/round2/`): autumn forest, lake, snowline, night (was black at ground
level, lifted), a rival's warning arc, phone play screen. Not seen: the leader's gold ring, lean, landing squash,
bursts, shake, the tree switch in motion, a charge. Known flaws: crowns next to the camera dissolve into a mesh
pattern; the bare broadleaf model in the snow is flat slabs; one olive bush in the Westwood.

## 7. Round 3 (2026-12-23, owner: "make it better / make the game better")
Not asked for by name: these are the flaws the round-2 pictures and a simulated chase showed.

- **A window on the wolf.** Tree crowns and rocks used to dissolve by distance from the camera (crowns from 6.5 m),
  so a whole wood went thin when the camera stood in it. Now `see_keep()` (in `TIER_GLSL`) opens only a soft round
  hole on the line from the camera to the wolf (`hero_at`, pushed each frame by `_tier_tick`); everything else stays
  solid until it nearly touches the lens. The sun's shadow pass is left whole (`PROJECTION_MATRIX[2][3] == 0`).
- **Trees toward the snow.** The flat-crowned broadleaf model reads as a table when bare; in the cold part of the map
  up to 85% of them are now pines or birches.
- **The herd's leader, measured in a real chase** (`tools/diag_wolf_charge.gd`: the wolf sprints in from 500 px and
  keeps Bite held). Round 2 had only been tested by placing the wolf on the leader.
  | | charges per leader | leaders brought down (of 6) |
  |---|---|---|
  | round 2 as published, rank 1 | 10-16 in 45 s | most holds broken at once |
  | + `CHARGE_REST` 6 s, rank 1 | 6-7 in 45 s | 0 (each kick took 0.2, more than a hold won) |
  | + kick takes back at most half the gain, rank 1 | 4-6 | 6, after 22-45 s of holding |
  | same, rank 4 | 2-8 | 6, after 8-18 s |
- **The leader can be told apart**: a small gold diamond over each leader between 150 and 1500 px (`_draw_tells`).
- **The first snow.** At the snow line the ground was small hard-edged white splotches on mint-green grass; now
  frosted straw-coloured grass with larger, soft-edged drifts (ground shader, the `cold > 0.0` block).
- Not seen in a picture: the charge warning itself (the staged run never got a charge; the simulated chases do).
- Help: the paw (not "the wolf's head") opens the menu; three new tips (rival warnings, the leader, hop and jump).
- Tests: `test_wolf_feel.gd` gained the kick rule and the rest after a charge.

## 8. The Saltwind Shore (2026-12-28, owner: "make the map bigger / more items / more collectibles / more quests /
## graphics better, three times / then polish it")
Merged as PR #20; pack v29 live 2026-12-28.

**Bigger map.** A sixth land, 3072 units deep, under Millbrook: salt marsh, dunes, a beach, the sea, two islands, a
sand bar that leads to the lighthouse island. 27% of the band is sea; of the dry part 29% is sand and 36% marsh.
Every older cell, place and find is bit-identical (proved by `tools/test_wolf_shore.gd`, which builds both worlds),
so old saves keep their discoveries.

**More items.** Four den things (Grey Driftwood, Sailcloth, Fishing Net, Shells: 12 in all), three sites
(lighthouse, fisher's hut, wreck), a sea cave, moose (the biggest prey), seals, shore crabs, the Saltfang Pack.

**More collectibles.** Finds 133 -> 214: shells, sea glass, relics, teeth, amber, crystals, on the shore and
scattered over the older lands (never on an older find's spot). Each kind has its own model and a twinkle that
shows from a distance.

**More quests.** Tasks w11-w16 with nine new stage kinds. Counted stages show their progress, "(2/3)".

**Look, pass 1: coast and water.** Sand with wind ripples and broad tone changes, a wet band along the tide line,
a weed line, salt marsh ground, a sea with swell, surf and foam that goes from turquoise shallows to deep blue,
open sea to the horizon past the map edge.

**Look, pass 2: sky and light.** Cloud shadows drift over all the land. A new sky: clouds lit from the sun's side
with dark cores and a silver rim, high cirrus, stars of several sizes and tints, star dust, the Milky Way, a moon
with seas and a halo, haze glow at the horizon. The lighthouse beam turns from dusk to dawn.

**Look, pass 3: detail.** Marram grass and low bushes on the dunes, bleached driftwood and stones on the beach,
rushes, tussocks and sea lavender in the marsh, new animal and site models, the twinkling finds, gulls wheeling
over the waterline.

**Polish.** The sea is salt (no drinking; one banner says so; the "drink" stage never points at it). No willows on
the beach, no reeds in the sea. A real bug found on the way: a reload in the
middle of a counted stage ("find three things") asked for all of them again.

**Measured.** `test_wolf_shore`, `test_wolf_pack` (all 16 tasks played through), `test_wolf_life`, `test_wolf_feel`,
`test_wolf_pack_game`: 0 failed. Box count 0 on all 24 screens. Frame time on the older lands: no difference
outside the run-to-run noise (see `docs/claude/stonewater.md`).

**Not done.** Badges for the shore (needs a re-split of the 1000 points), sea sounds, swimming animals, a tide.
(Badges and sounds: section 9. Swimming and the tide: section 10.)

## 9. Shore badges and sea sounds (2026-12-28, owner: "add shore badges and sea sounds")
Merged as PR #21; pack v30 live 2026-12-28 (built on the second PC, like v29).

**Badges.** Salt on the Wind (open the fifth land) 10, Lighthouse Keeper (reach the lighthouse) 10, Beachcomber
(12 things found on the shore) 15, The Marsh King (bring down a moose) 15. The 50 points came from six older
badges; the game still pays exactly 1000.

**Sounds.** Surf that grows as the wolf nears the waterline and is gone about 250 m inland, reeds and lapping water
in the salt marsh, gulls crying while the flock wheels, a seal barking when the wolf is close. All computed by
`tools/wolf_pack_sounds.py`, no recordings, 314 KB.

**Not done.** The sounds were measured, not listened to. See `docs/claude/stonewater.md`.

## 10. The tide and swimming (2026-12-29, owner: "add swimming animals and a tide")
Merged as PR #22; pack v31 live 2026-12-29 (built on the second PC, like v29 and v30).

**The tide.** Two low waters and two high waters a day, at the same hours every day (low at mid-morning and in the
night). The water's edge moves about 19 m up and down the sand. At low water the sand bar to the lighthouse island
lies dry and the lowest shells are uncovered; at high water the bar is a swim. Nothing on land moved: every place,
find, animal and post is where pack v30 has it.

**Swimming.** In deep water wolves and animals now ride low in the water, back awash, with ripples round them (they
walked on the bed before, ankle deep). A seal makes for the sea when a wolf comes and swims twice as fast as it
moves on sand; seal herds are out in the sea at high water and on the sand at low water. A moose is not slowed by
water. Crabs walk up the beach ahead of a rising sea.

**Not done.** No frame-rate measurement, no phone or web check, no tide clock on the screen, no new badge.
See `docs/claude/stonewater.md`.

## 11. The Far Isles (2026-12-29, owner: "make it better / make the map bigger / make more items / make the graphics
## better, three times / then polish it, and make it better again")
NOT published: branch `claude/stonewater-far-shore`, pack v31 is still the live one.

**Bigger map.** A second band of 3072 units south of the shore: open sea with twelve islands. The map is now
1610 x 2170 m (was 1610 x 1750 m). Stormwatch is the big island (woods, a hill, a tarn of fresh water); Hermit's
Isle; a bird island; Whalebone Cay; four rock skerries to rest on; four sea stacks. The land opens at the Sea Mark,
a post on the tip of the lighthouse's headland; from there it is a swim. At low water the Drowned Road, a path of
sand, joins Hermit's Isle, the cay and Stormwatch. Nothing on the older land moved (checked item by item).

**More items.** Three places built for it: the Stormwatch Beacon (its fire burns at night once found), the
Hermitage, the Great Whale's bones; the Tide Cave; 34 new places in all. Three animals: wild goats, walruses (a
pack's work, fast in the sea), puffins. Four den things (Whale Rib, Beacon Lantern, Eider Down, Glass Float: 16 now).
40 new finds (254 now) with three new kinds: pearls, old coins, bottles. Two tasks from Sable: "The Far Isles" and
"The Drowned Road" (18 now).

**Graphics, three passes.** (1) The islands' ground: heather, turf, dark jointed sea rock with lichen, barnacles
and weed; low pines, thrift, boulders. (2) The far horizon: on a clear day the isles, the stacks, the lighthouse
and Skyfang stand as outlines beyond the haze; at night the lighthouse's lamp and the beacon's fire show from far
off. (3) The sea's edge: a line of weed on every beach, rock pools, a bigger gull flock that wheels round the
stacks.

**Polish.** A warning when the tide turns under a wolf on a sand bar; "Pass to the The ..." fixed; How to Play
tells about the isles; Spanish for all 66 new texts.

**Not done.** Not published. No phone or web check, no frame-rate measurement, no new badge, no new sounds, no
library models (the model disk is not on this PC: everything new is built in code). The start takes about 10 s in
the tests against 6.7 s before. See `docs/claude/stonewater.md`.
