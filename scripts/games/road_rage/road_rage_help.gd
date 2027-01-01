extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from road_rage_engine.gd / road_rage_game.gd; keep it in step with them.

const ID := "road_rage"
const TITLE := "Karting Chaos"
const GOAL := "Finish ahead of five rivals, using the items you pick up on the way."
const HOW := [
	"Hold the phone sideways. The stick steers; GAS, BRAKE, DRIFT and ITEM are the four buttons. With 'Accelerate by itself' on (Options), the kart drives without GAS.",
	"⌨ On a computer: A / D or the arrows steer, W or Up is gas, S or Down brakes and reverses, Space drifts, E uses your item.",
	"🎮 With a gamepad: the left stick steers, the right trigger is gas, the left trigger brakes and reverses, A is the handbrake (drift), X, B or Y uses your item.",
	"🚦 The start: three red lights, then green. Hold GAS on the grid and the rev counter climbs. Bring the needle into the yellow and keep it there until the green light for a rocket start; the middle of the yellow is best. Touch the red and the engine floods: you stand still while the others leave.",
	"↪ Drift: hold DRIFT while turning at speed. The kart hops and slides round the bend; steer into it for a tighter line. Sparks turn blue, then orange, then purple: let go for a mini-turbo, bigger for each colour.",
	"💨 Slipstream: stay close behind another kart. Faint lines of air appear between you; hold on for a moment and they pull you past it. Every second in a slipstream also pays a coin.",
	"🎁 Drive through the spinning boxes for an item. The further back you are, the stronger it is; the leader gets small defensive ones.",
	"Nitro and Triple Nitro: bursts of speed. Seeker: a rocket that hunts the kart ahead. Bouncer: flies straight and bounces off barriers. Oil Slick and Decoy Crate: dropped behind you (the crate looks almost like a real box). Bubble Shield: stops one hit.",
	"RAGE (back of the field): your kart drives itself flat out for a few seconds, nothing can hurt it and it knocks rivals aside. Storm: strikes every kart ahead of you and slows them. Skyfall: a shell lands on the leader.",
	"Arrows on the road are boost pads. Grass, sand and snow beside the road slow you down; puddles of mud, sand or slush on it do too. A boost carries you through.",
	"Every cup is one region, and the gentle ones come first: green fields, beaches, desert. Frostbite Pass is icy, the city has barriers right at the road's edge, and the lava and sky tracks have no edges at all: drive off and you lose time being put back. The big tours (Silk Road, The Long Way and others) are one huge lap, driven twice.",
	"🏁 Blue arches are checkpoints: each one tells you how far you are behind whoever came through first. The finish has a chequered beam. Both are marked on your map.",
	"🌿 Hidden shortcuts: every track has a few. They start behind the bushes, crates or snow at the roadside, or in a ditch or a dark opening, and some run through a sewer, a cave or a tomb. Drive straight in to find one. A shortcut you have found is drawn on your map from then on.",
	"⭐ Viral Lap (the bonus round of the Grand Prix, or pick it as a single race): eight stretches, each a nod to another game of the hub. Read the gantries.",
	"🚗 Garage (the car on the main screen): everything you own. ‹ › puts on another vehicle, racer, color or trail.",
	"🛒 Shop (beside the Garage): what you can still get. Some things cost coins, which every race pays: more for a better place, a harder speed class or a later cup. Those with a ★ cannot be bought: win cups, find shortcuts, win Knockouts or beat your ghost, and they are yours. All vehicles drive the same: they only look different. Coins are won by playing, never sold.",
	"🏆 Championship: thirteen cups. Nine regions first, then the Grand Prix with a track from every region. After it comes a second season, longer and harder: the Mountain Cup, the Marathon Cup with laps of five kilometres, and the Legends Cup. Points for each finish (10, 7, 5, 3, 2, 1). Finish a cup in the top three to open the next one and put its trophy on your shelf. A cup is saved, even in the middle of a race: RESUME carries on.",
	"💥 Knockout: at every red gate the kart in last place is out. The last one left wins. You meet it in the cups, or pick it on the track screen for a single race.",
	"🪙 Coin Rush: the bonus round after every cup. You are alone, for one lap against the clock: grab all the coins you can, they are yours to keep. The big ones with a star count five.",
	"🏁 Single Race: any track, against five rivals.",
	"⏱ Time Trial: alone, with three nitros, at the same speed for everybody. Your best run is kept and drives again as a blue ghost. Signed in, you also race the world's fastest run (gold) and the dev team's best (pink), once somebody has set them. Turn the ghosts off in Options.",
	"💥 Every hit on a rival with an item pays 5 coins.",
	"👥 Multiplayer > Same screen: the screen splits, left half Player 1, right half Player 2, with four rivals. Each half has ◀ ▶, DRIFT and ITEM; the karts accelerate by themselves. On a keyboard: Player 1 = W A S D, Left Shift, E; Player 2 = arrows, Right Shift, Enter.",
	"🌐 Online: 2 to 4 people, each on their own phone. One hosts (picks the track and the speed class) and shares the 5-letter code; the others join with it. Computer drivers fill the grid; if the host drops out, the race goes on. After a race the host starts the next track. The pause menu does not stop an online race.",
	"Speed class (Easy, Normal, Hard) sets how fast every kart is and how well the rivals drive: change it on the cup or track screen, or in Options.",
	"🚀 Help: puts a Triple Nitro in your empty item slot.",
]
const TIPS := [
	"Start a drift before the bend, not in it.",
	"Keep an Oil Slick or a shield while you lead: the rockets come from behind.",
	"Use Nitro on a straight, or to cut across grass.",
	"A Decoy Crate never changes colour. The real boxes do.",
	"Behind someone on a long straight? Tuck in and take the slipstream.",
]
const STATS := ["Wins", "Races", "Podiums", "Cups won", "Mini-turbos", "Rocket starts", "Hits landed", "Time trials", "2-player races", "Online races", "Online wins", "Coins earned", "Vehicles owned", "Knockouts won", "Shortcuts found", "Bonus rounds"]
const NO_TIER_BADGES := ["Knockouts won", "Shortcuts found", "Bonus rounds", "Coins earned", "Vehicles owned", "Time trials", "2-player races", "Online races", "Online wins", "Rocket starts", "Hits landed", "Mini-turbos", "Podiums"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🏁", "title": "Chequered Flag", "key": "Wins", "at": 1, "xp": 30},
	{"id": "first_cup", "icon": "🏆", "title": "Cup Winner", "key": "Cups won", "at": 1, "xp": 60},
	{"id": "drifter", "icon": "↪", "title": "Sideways", "key": "Mini-turbos", "at": 50, "xp": 40},
	{"id": "launch", "icon": "🚦", "title": "Off the Line", "key": "Rocket starts", "at": 10, "xp": 30},
	{"id": "survivor", "icon": "💥", "title": "Last One Standing", "key": "Knockouts won", "at": 1, "xp": 40},
	{"id": "pathfinder", "icon": "🌿", "title": "Off the Map", "key": "Shortcuts found", "at": 8, "xp": 50},
	{"id": "collector", "icon": "🚗", "title": "Collector", "key": "Vehicles owned", "at": 5, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Slipstreaming is real: a car close behind another meets less air, so it needs less power to hold the same speed.",
	"In a drift the rear tyres slide while the front ones point where the driver wants to go; the driver balances the slide with steering and throttle.",
	"Kart racing began in California in 1956, when Art Ingels built a small kart around a lawnmower engine.",
	"A racing line uses the full width of the road to make a bend as wide, and so as fast, as possible.",
]
