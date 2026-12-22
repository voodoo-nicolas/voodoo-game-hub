# Stonewater open world: the owner's brief (2026-12-13)

What the owner asked for and sent on 2026-12-13, kept so later slices can be built from it. The long idea
bank (section 3) is the owner's pasted list, shortened to its contents; nothing in it is decided until the
owner picks it. What is built so far is in `docs/claude/stonewater.md`.

## 1. Decided by the owner

- ONE map that grows, not a list of maps. The den in the middle. North: snowy mountains. East: tundra.
  West: forest. South: a large river with an abandoned cabin, and past it farmland (easy prey, but a
  dangerous human guards his sheep). "The map should be much bigger."
- Land opens by marking passes: reach a pass, mark it, the land behind it joins the territory. Each
  direction can be its own mission.
- Open world: the alpha waits at the Howl Point nearest the main den and gives the next mission. The player
  can explore alone or speak with the alpha.
- The first mission explains the screen and the play.
- Hunger, thirst and energy bars. Small game for hunger, water for thirst, not sprinting refills energy; at
  zero energy the wolf walks slowly until 50% is back.
- Early on, hunting alone is hard: small game, fish, rabbits. Bigger prey needs the pack.
- A map the player can open, where finds get marked: passes, Howl Points ("which need some specific use?"),
  drinking spots, secondary dens.
- Day / night timer.
- What slows a wolf: climbing, sneaking, deep water, deep snow; none as much as the old hill slowdown.
  Shallow water does not slow, it splashes.
- Achievement idea: one of each animal.
- Skills raised by use ("ideas?"): Agility (jump distance, by jumping), Strength (bite damage, by hunting),
  Speed (by sprinting), Sneak (harder to detect, by successful sneaking), Pack (how far a howl finds wolves,
  how far orders carry, how obedient the pack is; by howling, following orders, group hunts).

- **Season (owner, 2026-12-22)**: "right in the change from autumn to winter... lots of color on the trees in
  the warmer section of the map, and in the colder areas, snow".
- **Direction (owner, 2026-12-22)**: "an actual wolf-life simulation wrapped in an open-world adventure, rather
  than simply another animal exploration game": a living ecosystem (herds move between grazing and water,
  predators compete, tracks, scent and sound, weather moves animals, each land its own wildlife) and long-term
  progression (den, building a pack, recruiting, raising pups, holding territory, abilities, story chapters).
  Separate what the engine can do from what needs an architectural change; if it needs one, make it.

## 2. Food and dens (owner's lists)

- Large prey: deer, elk, moose, caribou, wild boar.
- Small prey: rabbits, hares, rodents, squirrels, ground birds. Fish in the river.
- Scavenged: animal carcasses, leftover kills, dead livestock.
- Main den: an underground burrow dug into a hillside with a chamber inside; a large den with several
  chambers; later, pups grow up in the chambers.
- Snowy mountains: a rocky cave dug into the mountainside, narrow opening, refuge from the weather.
- Forest: a fallen tree whose lifted roots make a tree-root den, covered by dense vegetation.

## 3. The idea bank (owner's paste, "heres ideas for the map")

Guiding thought: an ecosystem, not a collection of hunting grounds; alive when the player does nothing.
"Make the map dense with possibilities, but don't make it dense with icons."

Five kinds of place: survival (dens, water, food, shelter), wildlife (hunting grounds, migration routes,
nesting), exploration (caves, ruins, cabins, landmarks), wolf territory (rival packs, scent markers,
rendezvous sites), collectibles and discoveries.

- **Terrain**: valleys, cliffs, plateaus, ravines, canyons, marsh, swamp, wetlands, meadows, tall grass
  (cover for stalking), alpine tundra, rocky slopes, sandbars (river crossings), deltas, waterfalls (hidden
  caves), frozen lakes, glaciers, hot springs, sinkholes, natural arches, thickets, burned forest, dead
  forest, flowering fields, snowfields, coastal cliffs, islands.
- **Large prey by habitat**: elk (meadows, forest; group hunts), deer (forest edge; stealth), moose
  (wetlands; dangerous alone), bison (grassland), wild boar (forest; aggressive), mountain goat and bighorn
  (rock), caribou (tundra; migration), musk ox (arctic; group defence).
- **Small and medium prey**: rabbit, hare, beaver, raccoon, fox, badger, porcupine, groundhog, squirrel,
  marmot, wild turkey, pheasant, grouse, ducks, geese.
- **Rivals and predators**: grizzly and black bear, cougar, lynx, bobcat, wolverine, coyote, eagles, rival
  packs. Some fight over carcasses, some attack, some keep away.
- **Natural places**: hidden waterfall, ancient hollow tree, stone arch, mountain cave, old groves, fallen
  giants, beaver dams and lodges, eagle cliffs, owl trees, bear caves, salt licks, mud wallows, thermal
  springs, hidden ponds, fossil beds, animal graveyards, narrow passes, natural bridges, boulder fields,
  lightning-struck trees.
- **Human places**: hunting and trapper cabins, ranger station, fire lookout, barns, logging camp, mine,
  railway and tunnel, bridges, wrecked vehicles, farmhouses, homesteads, hunting blinds, campsites, wells,
  fences and pens, abandoned village, cemetery, church ruins, radio tower, weather station, dam, landfill.
- **Wolf places**: abandoned / natural / rival / former dens, pup nursery, rendezvous site, scent-marking
  tree, territory boundary, gathering ground, lone-wolf territory (recruits), wolf grave, pack resting
  area, winter shelter, escape route, alpha's lookout, wolf trail, mating ground, neutral ground, battle
  site. Mechanic: other wolves' scent marks, fresh = wolves near, old = abandoned land.
- **Events that come and go**: migration, fresh kill, another predator's kill, injured or trapped animal,
  rival or lone wolf sighting, distant howling, forest fire, flood, snowstorm, heatwave, drought, lightning,
  avalanche, bear activity, poachers, hunter camp, lost livestock, animal births, territorial invasion,
  pack battle, dead wolf, rare animal. Small encounters: a rabbit bolts from a bush, a bear on a carcass,
  an eagle overhead, a rival watching from a ridge, a wounded wolf calling.
- **Collectibles** (four families): animal remains (skulls, antlers, feathers, teeth, fossils, tracks);
  rare natural finds (mushrooms, herbs, berries, crystals, meteorite, butterflies, amber; some seasonal);
  human artefacts (watch, compass, keys, dog tags, coins, photographs, toys, journals, letters, traps);
  wolf heritage (ancient skulls, old alpha markings, ancestral dens, howling stones, old battlefields).
  Rewards: encyclopedia entries, den decorations, new howls, the land's history.
- **Map marks**: families = dens and shelter, water, wildlife, wolf territory, collectibles, human activity,
  discoveries, danger. Single marks: paw prints, skull, antlers, feather, fish, tree, cave, mountain, flag,
  howling wolf, two wolves, heart, pup, crossed claws, eye, question mark, diamond, cabin, tower, fire,
  warning, snowflake, sun, lightning, hourglass (temporary), crown, compass.
- **Four levels of knowing a place**: undiscovered (fog), explored (terrain shows), discovered (the place is
  marked), known (its resources, dangers and inhabitants are learned). Marks are permanent (dens, caves,
  landmarks), temporary (herds, carcasses, rivals, weather) or conditional (found by scent, tracking,
  howling, quests).
- **Secrets**: a legendary pack's den, a cave behind a waterfall, a forgotten settlement, a wolf graveyard,
  a summit by a dangerous route, an underground river, a mine, a lake ringed by cliffs, a howling clearing,
  a giant hollow tree, a frozen cave, a lodge with a journal, the place a rival pack vanished, an island, a
  legendary animal's ground, a hot spring.
- **Resources**: water, berries, mushrooms, herbs (recovery), bedding for the den (grass, leaves, moss,
  fur), salt licks (draw herbivores), fish, carcasses, burrows.
- **World systems**: seasons, migration, territory, scent, weather, snow shows tracks, rain washes scent
  away, drought, fire and regrowth, prey numbers answer to hunting, predators, human pressure, day / night,
  noise, **wind direction** (approach from downwind or the deer smells you), visibility, wolf reputation,
  pack influence, den condition.
- **Six biomes proposed there**: Oldwood Forest (start), Great Plains, Stone Mountains, Blackwater Marshes,
  Frozen North, Forgotten Valley (ruins, mines, lore).
- **Ways to reveal the map**: explore (terrain), smell (animals, carcasses, wolves), track, howl (wolves
  answer), observe, rest, visit a den, follow an animal. "An extension of the wolf's senses rather than
  just a GPS."
- **Its own top ten**: scent map, migration, territory, den discovery and upkeep, wildlife encyclopedia,
  ancestral finds, carcasses from other predators, howling places that carry far, a changing land, secret
  places.
