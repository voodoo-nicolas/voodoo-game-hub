extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## The Runner 2 = The Runner's rules in 3D, on foot too (runner2_walk.gd, runner2_shop.gd, runner2_levels.gd).
## Written from the game's code (runner2_engine.gd, runner2_battle.gd, runner2_game.gd, runner2_flight.gd, runner2_battle3d.gd,
## runner2_dock.gd, runner2_computer.gd, runner2_create.gd): design doc v2 and the Quest
## Expansion v2.2 (Acts I to III, the Hollow Deep, the endings). FACTS are checked astronomy (the worlds and hazards of the game)
## and one economics fact (the markets); STANDARDS §15.

const ID := "runner2"
const TITLE := "The Runner"   # with a 2 at the end until 2026-12-23
const GOAL := "Make a Terran captain, walk your ship and the ports of the Spiral, fly a broke courier's ship, run cargo the law doesn't like, pick your side (or both) and grow rich without getting caught."
const HOW := [
	"A new run starts with your captain: a name, a home faction and two perks of your choice. For now every captain is a Terran; the other races crew your ship and run the ports.",
	"Hold the phone sideways. Docked, you stand in the port: walk with the stick and drag anywhere else to look around (right stick on a gamepad, arrow keys on a PC). Walk up to something: when a gold ring lights at its foot, press A or tap it. A gold star shows the way to what your job needs. In port you will find a market, a job board, a fixer, a faction office, a shipyard, and the port desk for fuel, repairs, hand-ins and a quick launch.",
	"The green door leads aboard your ship. Walk her decks: the Helm launches (or takes the controls back in flight), the cargo hold shows what you carry, the consoles open the ship computer. In flight, 🚶 leaves the helm.",
	"Fights on foot: after a dogfight you win you can board the wreck, and the Port desk sometimes has a security job on the cargo deck. Hold A to shoot the nearest enemy you can see, B rolls clear (nothing hits you while you roll), green packs heal. Win for credits; lose and your hull pays.",
	"Your gun is in your hand in a fight. The Armourer in most ports sells three more guns and grenades: X (or Q) changes gun, Y (or G) throws a grenade at the nearest enemy. Stand close behind a crate or a barrel and shots from its far side mostly miss. Two of your crew fight beside you. A story fight ends with a boss: when its thin red line finds you, roll or get behind a crate before it fires.",
	"On the map you fly the ship in 3D. Tap a world to see its law level, fuel cost, flight time and the raider risk on the way, then Set course: trips take 20 to 45 seconds. Or fly by hand: the stick turns the nose and pushes the ship on (pull back to brake); near a world, A docks. 🔭 shows the whole sector as a chart.",
	"Out in space every world has its own station to fly round, and other ships work the lanes. Press A near a world and the ship makes its docking approach (A again goes straight in). Each sector also has two asteroid fields and two drifting wrecks: fly into one and press A to cut ore (three loads a day from a field) or to strip the wreck (credit chips and parts; a stripped wreck is empty for six days). Moving the stick breaks the work off.",
	"The factions use the lanes too. Fly up to a convoy's freighter by hand and its captain hails you: fly escort (raiders may come; clean credits and better standing with that faction) or raid it (two escorts to beat, then cargo; that faction turns colder). Some days warships of a rival bloc blockade a world: prices inside are up 30%. At their line you can pay the toll, pass free as their friend (25% rep), slip through on your flee chance, fight, or turn back. Beat the line and the blockade is over.",
	"Something that lasts: at any open port the Port desk sells you a berth of your own. It gives you a warehouse there (20 crates: buy low, leave it, sell when the price is right) and fuel and repairs 20% cheaper. Your first berth is home: a door in the hall leads to your quarters, and the house terminal sells eight pieces of furniture (a bed to sleep a day and cheer the crew, a chart desk, a strongbox for 20 more crates, a fish tank...). Factions give you a rank as your rep grows: from 25% their office lets you wear their uniform, from 50% fly their colours on your ship.",
	"Two views: outside the ship or from the cockpit. Switch with 🎥, the Y button or the V key, any time, also in a battle.",
	"Buy low, sell high. Each world makes some goods cheap and pays well for others. Prices move when you trade and when news breaks.",
	"◆ Contraband pays far more, but only black markets buy it, and it pays in dirty credits. Dirty credits count only 30% toward your net worth: wash them at a laundry.",
	"Accord patrols scan ships that dock at lawful worlds. Keep contraband in the hidden hold. A failed scan: bribe, bluff, dump the cargo, run, fight or take the fine.",
	"Battles are 3D dogfights: the stick turns the ship and sets its speed (up = full burn, which also dodges better). Hold FIRE (A) while the target is in front of you; X or a tap on an enemy changes target, B raises shields. Evade and Flee have cooldowns. Lose and they take your cargo and half your dirty credits.",
	"⚙ Options: 3D space or the flat map of before, the view you start in, and FIRE button or auto-fire.",
	"Ten factions keep a rep with you (−50% to 100%). Quests change only the factions they list. At 10% a faction gives you work, at 25% and 50% discounts, at 50 / 75 / 100% a bonus each. Below −25% their ships attack you.",
	"Quests also fill one of two bars, Paragon or Outlaw. They never go down, and each gives titles and bonuses at 10, 30, 50, 75 and 100.",
	"Crew: do someone's quest on their planet, then hire them there. Each brings two perks and half a flaw, needs a free slot and a wage, and won't share a ship with a race they hate. After three quests together they offer their own ♥ quest: their perk goes to Rank II.",
	"Old Marrow's Runner can be refitted at a shipyard: Skiff, Courier, Corvette, Cruiser. Bigger hulls carry more crew, guns, engines, shields and special parts, and you see each part on the ship.",
	"The gate at the edge of a sector opens once you hold a Rift Key (Act I). The story runs through three Blind Nodes to the Hollow Deep, where one of three endings waits, depending on your bars, your rep and your crew.",
	"☰ Menu opens the ship computer: Inventory, Skill Tree, Missions, Map, Ship Layout, Stats, Factions, Crew and Captain.",
	"Stuck with no money, nothing to sell and no fuel? Mother Kessel lends 500 (you owe 600). The game saves every time you pause.",
	"A new captain opens with a one-minute film (Skip is always there; watch it again from ⚙ Options). Signed in, your run is also kept on your account: the copy saved last wins, on any device.",
]
const TIPS := [
	"The Fixer's tip (💡 in the Market) names the best trade from where you stand. 3 tips, one more every day.",
	"The same perk from two sources counts half the second time, and a stat's bonus stops at +60%: spread your perks.",
	"A Paragon and an Outlaw crew member on one ship each lose 15 loyalty. Playing both sides has a price.",
	"Donating at a faction office buys rep up to 50%; the rest you earn.",
	"Blind spots like Scrapyard Gamma cool your heat twice as fast, and their wrecks hide cargo.",
	"Moving fast in a battle makes you harder to hit.",
	"Talk to your crew at their posts aboard. The first talk of a day with each one raises their loyalty a little.",
	"In a 3D battle, keep the enemy inside the ring ahead of your nose: the brackets turn green when your guns can hit.",
]
const STATS := ["Best net worth", "Runs", "Scans passed", "Most contracts done", "Most fights won on foot", "Ledger shards found"]
## No generic tier badges for these: the game's own achievements below cover them (1000-point cap).
## Every counter the game records is listed, not only STATS: the app gives tier badges to any counter it
## has seen (scripts/common/achievements.gd defs_for), while `hub.py check` adds up STATS alone.
const NO_TIER_BADGES := ["Most fights won on foot", "Ledger shards found", "Scans passed", "Most contracts done", "Best net worth", "Runs",
	"Act I", "Runner", "Debt paid", "Fights won", "Skills learned", "Laundered", "Office nine cleared", "Brig cleared", "Ledger Core cleared",
	"Bosses beaten", "Guns owned", "Crew talked to in a day", "Ore mined", "Wrecks stripped in space", "Berths owned", "Furniture owned", "Blockades slipped", "Blockades broken", "Convoys escorted", "Convoys raided", "Times the cat was petted",
	"Ending: unify", "Ending: off", "Ending: rule", "Ending: quiet", "Ending: ghost", "Wins", "Games played", "Best streak"]
const ACHIEVEMENTS := [
	{"id": "kessel", "icon": "💸", "title": "Square with Kessel", "desc": "Pay off Mother Kessel", "key": "Debt paid", "at": 1, "xp": 25},
	{"id": "runner", "icon": "🚀", "title": "Dead Man's Ship", "desc": "Get the Runner", "key": "Runner", "at": 1, "xp": 25},
	{"id": "act1", "icon": "🌌", "title": "Ghost in the Net", "desc": "Finish Act I", "key": "Act I", "at": 1, "xp": 25},
	{"id": "nw10k", "icon": "🪙", "title": "Small Fry", "desc": "Reach a net worth of 10,000", "key": "Best net worth", "at": 10000, "xp": 25},
	{"id": "nw100k", "icon": "💰", "title": "Somebody", "desc": "Reach a net worth of 100,000", "key": "Best net worth", "at": 100000, "xp": 25},
	{"id": "nw1m", "icon": "💎", "title": "Kingpin in the Making", "desc": "Reach a net worth of 1,000,000", "key": "Best net worth", "at": 1000000, "xp": 25},
	{"id": "nw1b", "icon": "👑", "title": "The Billion", "desc": "Reach a net worth of 1,000,000,000", "key": "Best net worth", "at": 1000000000, "xp": 25},
	{"id": "fights10", "icon": "🏴", "title": "Black Flag", "desc": "Win 10 fights", "key": "Fights won", "at": 10, "xp": 25},
	{"id": "skills5", "icon": "🌟", "title": "Specialist", "desc": "Learn 5 skills", "key": "Skills learned", "at": 5, "xp": 25},
	{"id": "laundry", "icon": "🧺", "title": "Squeaky Clean", "desc": "Launder 10,000 credits", "key": "Laundered", "at": 10000, "xp": 25},
	{"id": "crew1", "icon": "🧑‍🚀", "title": "First Mate", "desc": "Have a crew member aboard", "key": "Most crew aboard", "at": 1, "xp": 20},
	{"id": "crew4", "icon": "👥", "title": "Full Crew", "desc": "Have four crew members aboard", "key": "Most crew aboard", "at": 4, "xp": 20},
	{"id": "paragon10", "icon": "☀️", "title": "Respected", "desc": "Reach 10 on the Paragon bar", "key": "Highest Paragon", "at": 10, "xp": 20},
	{"id": "paragon50", "icon": "🌞", "title": "Champion of the Accord", "desc": "Reach 50 on the Paragon bar", "key": "Highest Paragon", "at": 50, "xp": 20},
	{"id": "outlaw10", "icon": "🌙", "title": "Notorious", "desc": "Reach 10 on the Outlaw bar", "key": "Highest Outlaw", "at": 10, "xp": 20},
	{"id": "outlaw50", "icon": "🌑", "title": "Warlord", "desc": "Reach 50 on the Outlaw bar", "key": "Highest Outlaw", "at": 50, "xp": 20},
	{"id": "courier", "icon": "🛠", "title": "Courier Class", "desc": "Refit the Runner into a Courier", "key": "Highest hull tier", "at": 2, "xp": 20},
	{"id": "cruiser", "icon": "🛰", "title": "Cruiser Class", "desc": "Refit the Runner into a Cruiser", "key": "Highest hull tier", "at": 4, "xp": 20},
	{"id": "rep50", "icon": "🤝", "title": "Trusted", "desc": "Reach 50% rep with a faction", "key": "Best faction rep", "at": 50, "xp": 20},
	{"id": "rep100", "icon": "🏛", "title": "Inner Circle", "desc": "Reach 100% rep with a faction", "key": "Best faction rep", "at": 100, "xp": 20},
	{"id": "quests25", "icon": "📜", "title": "Job Hunter", "desc": "Finish 25 quests", "key": "Most quests done", "at": 25, "xp": 20},
	{"id": "office", "icon": "🌊", "title": "Office Nine", "desc": "Clear Marrow's office on Sunken Orbital", "key": "Office nine cleared", "at": 1, "xp": 25},
	{"id": "brig", "icon": "⛓", "title": "Nobody Left Behind", "desc": "Free your dock hand from the raider's brig", "key": "Brig cleared", "at": 1, "xp": 25},
	{"id": "core", "icon": "🪑", "title": "The Keeper's Chair", "desc": "Fight your way to the Keeper's chair", "key": "Ledger Core cleared", "at": 1, "xp": 40},
	{"id": "core_hard", "icon": "🛡", "title": "Untouched Account", "desc": "Clear the Ledger Core with 70 health or more left", "key": "Best health left at the Ledger Core", "at": 70, "xp": 40},
	{"id": "foot25", "icon": "🥾", "title": "Boots on Deck", "desc": "Win 25 fights on foot", "key": "Most fights won on foot", "at": 25, "xp": 30},
	{"id": "shards5", "icon": "💠", "title": "Loose Pages", "desc": "Find 5 Ledger shards", "key": "Ledger shards found", "at": 5, "xp": 20},
	{"id": "shards22", "icon": "📖", "title": "The Whole Ledger", "desc": "Find the Ledger shard in all 22 ports", "key": "Ledger shards found", "at": 22, "xp": 50},
	{"id": "end_off", "icon": "🔌", "title": "Weather Again", "desc": "End the story by switching the Ledger off", "key": "Ending: off", "at": 1, "xp": 30},
	{"id": "end_quiet", "icon": "🎁", "title": "Rich and Gone", "desc": "End the story by giving the Core back", "key": "Ending: quiet", "at": 1, "xp": 20},
	{"id": "end_ghost", "icon": "👻", "title": "Nobody at All", "desc": "End the story as the Ghost", "key": "Ending: ghost", "at": 1, "xp": 40},
	{"id": "boss4", "icon": "👹", "title": "Four Closed Accounts", "desc": "Beat the boss of all four story fights", "key": "Bosses beaten", "at": 4, "xp": 40},
	{"id": "arsenal", "icon": "🔫", "title": "Walking Armoury", "desc": "Own all four guns", "key": "Guns owned", "at": 4, "xp": 30},
	{"id": "nade3", "icon": "💣", "title": "Three for One", "desc": "Down 3 enemies with one grenade", "key": "Most enemies downed by one grenade", "at": 3, "xp": 30},
	{"id": "talk4", "icon": "💬", "title": "Open Door", "desc": "Talk to four of your crew in one day", "key": "Crew talked to in a day", "at": 4, "xp": 10},
	{"id": "cat", "icon": "🐈", "title": "Debt Collector", "desc": "Pet the ship's cat 10 times", "key": "Times the cat was petted", "at": 10, "xp": 10},
	{"id": "ending", "icon": "🌀", "title": "The Ledger's Fate", "desc": "Reach an ending of the story", "key": "Most endings reached", "at": 1, "xp": 50},
]
const FACTS := [
	"A black hole's gravity is so strong that nothing, not even light, escapes from inside its event horizon.",
	"In 2019 the Event Horizon Telescope showed the first picture of a black hole's shadow, in the galaxy M87.",
	"Sunlight takes about 8 minutes and 20 seconds to reach Earth.",
	"Most meteor showers happen when Earth passes through the dust trail left by a comet.",
	"All the asteroids of the main belt, between Mars and Jupiter, add up to only a few percent of the Moon's mass.",
	"Io, a moon of Jupiter, is the most volcanically active body in the Solar System.",
	"Jupiter's moon Europa hides a salty ocean under its ice, likely holding more water than all of Earth's oceans.",
	"The stars of a constellation only look close together: most are at very different distances from us.",
	"A day on Venus (one full turn on its axis) is longer than its year.",
	"Saturn's rings are mostly water ice, from grains of dust to chunks as big as a house, yet in most places they are only about ten metres thick.",
	"A nebula is a cloud of gas and dust in space; many are nurseries where new stars form.",
	"Supply and demand: when many sellers bring the same goods, the price falls; when goods are scarce, it rises.",
]
