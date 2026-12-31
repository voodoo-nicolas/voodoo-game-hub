extends RefCounted

## How to Play text, stats and achievements for GameInfo (scripts/common/game_info.gd), written from
## techwars_engine.gd / techwars_data.gd. Run `hub.py i18n` after editing.

const ID := "techwars"
const TITLE := "Rust Pilot"
const GOAL := "You are the pilot of a walking suit of armor. Fight through 75 long missions in five ruined places, with a boss on every fifth, and bring back the Rustbloom, the last plant on Earth. Or meet other pilots online."
const HOW := [
	"Hold the phone sideways. The left thumb walks, the right thumb looks around. You can also aim with the thumb that holds a gun button. Push the stick all the way to run: that uses the green RUN bar.",
	"The word at the top says what to do: DESTROY is red, PROTECT is blue, REACH is yellow, GATHER is pink. The same sign stands on the compass and on the round map; red dots are robots, a yellow box is a crate.",
	"Your cockpit: the round screen shows your suit with ARMOR inside and SHIELD around it; an arm turns red when its ammo is gone. The dial is heat, the flat screen lists your weapons, and a range turns green when the target is close enough. Top left is your target, piece by piece: red pieces are about to break off.",
	"Each arm carries a weapon. The right arm fires by itself while the cross is on a robot (you can switch that off in Options); the second button fires the left arm.",
	"DASH throws the suit to the side, or forward into a robot: that hurts it and knocks small ones off their feet. Missiles lose you when you dash.",
	"JETS: tap to jump, hold to fly. Both use the blue JETS bar to the left of the cross.",
	"Shooting makes the guns hot, the bar to the right of the cross. If it fills up, the guns stop until they are cool again. Under it is the ammo of each arm: an empty arm slowly makes new rounds, and robots drop ammo packs.",
	"Hits take the blue shield first, then the armor. The shield comes back after a few seconds without a hit. The armor only comes back from green repair packs that some robots leave behind.",
	"Robots come apart. Head: the most damage, and it shoots badly afterwards. Right arm: it cannot shoot. Legs: it limps. A Warden's shield plate has to come off first, unless you get round it.",
	"The biggest robots carry a reactor on their back. Break it and they stand still for a moment.",
	"Red line: a beam is aimed at you. When DASH! appears, dash to the side. Wave on the ground: jump over it.",
	"Every mission is a chain of objectives: destroy every wave, keep the Beacon standing until the time is up, blow up the Reactors, walk with a Hauler, gather Rustblooms on a long walk, touch the lights before the time is up, or bring down one big machine.",
	"Each objective you finish mends a third of your armor and is a checkpoint: if your suit goes down, you go on from there with whole armor.",
	"Every mission has three stars: win it, end with more than half your armor without going down on the way, and be quick (or keep the Beacon over half).",
	"The Rustbloom eats rust and leaves clean soil. The more missions you win in a place, the more of it grows there. After every boss the story goes on; you can read it again with Story on the Campaign screen.",
	"Survival has no end: each wave is stronger than the last. It takes place anywhere you have already won. You find it on the Campaign screen.",
	"Everything you destroy pays XP, also in a lost mission. The Hangar is where you build your own mech: helmet, torso, backpack, legs, a weapon for each arm, drone, paint and trim. Tap a part, go through what fits, buy it or fit it. A mech heavier than its legs can carry walks slowly.",
	"Upgrades, in the Hangar, only ever make your suit better: more armor, speed, damage, shield, ammo, cooling, jets or aim. The numbers show before and after. Armor Plates weigh a little; the Engine carries more.",
	"One yellow crate is hidden in every mission. It holds a chip. Fit up to three chips in the Hangar, under Upgrades; the same chip found again gets stronger.",
	"Drones: the Eagle shows the whole field from above, the Wasp you fly yourself into a robot, the Wingman picks the nearest robot by itself and shoots it, the others mend you or draw fire. After a flight a drone needs some time.",
	"Shoot the foot of a building and it falls away from you: robots under it are crushed, and its rubble blocks the street. Bridges can be blown up too, then robots have to go round. Lamp posts and trees fall across the road.",
	"Some missions begin outside the city. A map shows the ways in: the main gate is heavily guarded, other ways have fewer machines, a marksman or a swarm, and some hide ammo or repairs. Tap one and press GO IN. The guards stand still until they see or hear you.",
	"Learn the machines. Mites come in swarms and bite. Leapers jump to where you stand. Jet Troopers fall out of the sky when they lose a leg. A Coil eats your jets, a Hurler throws cars at the red ring, a Digger comes up where the ground shakes, a Hive lets Mites out until its core breaks, and some wrecks are not dead.",
	"A machine with a golden crest is a captain: bigger, tougher, worth more XP, and it always leaves a repair pack. When it falls, the others get slower with their guns.",
	"At night you see little, and so do they: stay out of the lamps and they find you late. Night vision shows everything in green, but a bright flash blinds it. Shoot a street lamp and its light goes out.",
	"The song's name stands on the screen when it starts. Play it less there or in the pause menu and it comes up rarely; Never and More are there too.",
	"Some things are never sold: a feat brings them, like shooting off 150 robot parts or winning an online battle. The Hangar shows each feat and how far you are.",
	"A module changes how the suit works, for example armor that mends itself. You can carry one at a time.",
	"Online battle: 2 to 4 pilots, everyone against everyone, for five minutes. The first to take down 10 wins. One pilot hosts and shares the code. Shot down, you are back after a few seconds; the green stations on the ground repair you.",
	"Online, the host chooses: equal mechs (everyone has the same armor and shield; you bring your own weapons, module and paint) or everyone with their own upgrades.",
	"🔧 Repair Kit, in the pause menu, gives back 60% of your armor and the whole shield (not online).",
	"PC: W A S D walk, the mouse looks, left button right arm, right button or E left arm, Shift held to run, Shift tapped to dash, Space jets, F drone, V night vision, N next song, B play it less, Esc pause.",
	"Gamepad: left stick walks, right stick looks, RT right arm, LT left arm, RB or B dash, A jets, Y or LB drone, X night vision.",
	"⏸ pauses and saves; Resume on the Landing carries on the same fight.",
]
const TIPS := [
	"Keep moving sideways: most shots go where you were.",
	"Houses stop bullets, theirs too.",
	"Tear the gun arm off a big robot first.",
	"Let the guns cool before a wave lands.",
	"A tower that falls on three robots saves you a lot of ammo.",
	"Send the Eagle up before you walk into a new street.",
	"Two different weapons: one for far away, one for close by.",
]
const STATS := ["Best score", "Missions won", "Stars", "Best wave", "Robots destroyed", "Parts shot off", "Missions played", "Survival runs", "Online battles", "Online wins", "Pilots taken down", "Dashes", "Drones launched"]
const NO_TIER_BADGES := ["Dashes", "Drones launched", "Survival runs", "Missions played", "Stars", "Best wave", "Missions won", "Online battles", "Online wins", "Pilots taken down"]

const CHALLENGES := [
	{"id": "first_win", "icon": "🤖", "title": "Awake", "desc": "Win your first mission.", "xp": 20},
	{"id": "crusher", "icon": "🚗", "title": "Bad Parking", "desc": "Step on a car.", "xp": 10},
	{"id": "airborne", "icon": "🚀", "title": "Heavy Metal Bird", "desc": "Destroy a robot while you are in the air.", "xp": 20},
	{"id": "chain", "icon": "💥", "title": "Scrapyard", "desc": "Destroy five robots, each within six seconds of the last.", "xp": 30},
	{"id": "three_stars", "icon": "⭐", "title": "Clean Work", "desc": "Win a mission with all three stars.", "xp": 30},
	{"id": "boss", "icon": "👑", "title": "Kingbreaker", "desc": "Bring down a boss.", "xp": 40},
	{"id": "wave10", "icon": "🌊", "title": "Still Standing", "desc": "Reach wave 10 in Survival.", "xp": 50},
	{"id": "net_win", "icon": "📡", "title": "Live Wire", "desc": "Win an online battle.", "xp": 30},
	{"id": "timber", "icon": "🏚️", "title": "Timber!", "desc": "Crush a robot under a falling building.", "xp": 20},
	{"id": "wasp", "icon": "🐝", "title": "Bee Sting", "desc": "Destroy a robot with a Wasp Drone.", "xp": 10},
	{"id": "own_mech", "icon": "🔧", "title": "Made at Home", "desc": "Win a mission in a mech with four parts of your own choice.", "xp": 10},
	{"id": "night_owl", "icon": "🌙", "title": "Night Owl", "desc": "Win a night mission.", "xp": 20},
	{"id": "hard_boss", "icon": "🔥", "title": "Iron Nerves", "desc": "Bring down a boss on Hard.", "xp": 70},
	{"id": "free_world", "icon": "🌍", "title": "Off Switch", "desc": "Win every mission of the campaign.", "xp": 70},
	{"id": "all_stars", "icon": "🏆", "title": "All of Them", "desc": "Win every star of every mission.", "xp": 90},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"The word robot comes from the Czech word robota, forced labor. It was first used in a play by Karel Čapek, printed in 1920.",
	"A railgun fires with magnetism instead of gunpowder: a strong current runs through two rails and the piece between them.",
	"Rust is iron that has joined with oxygen. Water makes it happen faster, and salt water faster still.",
	"Exoskeletons are real: people wear powered frames in rehabilitation, so that they can stand and walk again.",
	"Night vision goggles do not see in total darkness: they make the little light of moon and stars many thousand times stronger.",
	"Green is used for night vision because the human eye can tell more shades of green apart than of any other color.",
]
