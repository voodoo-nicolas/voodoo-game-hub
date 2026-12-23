extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from road_rage_engine.gd / road_rage_game.gd; keep it in step with them.

const ID := "road_rage"
const TITLE := "Road Rage"
const GOAL := "Finish ahead of five rivals, using the items you pick up on the way."
const HOW := [
	"Hold the phone sideways. The stick steers; GAS, BRAKE, DRIFT and ITEM are the four buttons. With 'Accelerate by itself' on (Options), the kart drives without GAS.",
	"⌨ On a computer: A / D or the arrows steer, W or Up is gas, S or Down brakes and reverses, Space drifts, E uses your item.",
	"🚦 Rocket start: press GAS in the last beat before GO for a burst off the line. Hold it through the whole countdown and the wheels just spin.",
	"↪ Drift: hold DRIFT while turning at speed. The kart hops and slides round the bend; steer into it for a tighter line. Sparks turn blue, then orange, then purple: let go for a mini-turbo, bigger for each colour.",
	"💨 Slipstream: stay close behind another kart for a moment and the air pulls you past it.",
	"🎁 Drive through the spinning boxes for an item. The further back you are, the stronger it is; the leader gets small defensive ones.",
	"Nitro and Triple Nitro: bursts of speed. Seeker: a rocket that hunts the kart ahead. Bouncer: flies straight and bounces off barriers. Oil Slick and Decoy Crate: dropped behind you (the crate looks almost like a real box). Bubble Shield: stops one hit.",
	"RAGE (back of the field): your kart drives itself flat out for a few seconds, nothing can hurt it and it knocks rivals aside. Storm: strikes every kart ahead of you and slows them. Skyfall: a shell lands on the leader.",
	"Arrows on the road are boost pads. Grass, sand and snow beside the road slow you down; puddles of mud, sand or slush on it do too. A boost carries you through.",
	"Fourteen tracks, each its own place: Frostbite Pass is icy, Neon Overpass and Skyline Dash have barriers right at the road's edge, Magma Keep, Stratos Loop and the boardwalks of Coconut Cays have no edges at all: drive off and you lose time being put back. Circus Maximus is a plain oval, four laps of it.",
	"⭐ Viral Lap (last race of the Heritage Cup, or pick it as a single race): eight stretches, each a nod to another game of the hub. Read the gantries.",
	"🚗 Garage (the car on the Landing): pick your paint, and spend the coins you win on other vehicles, from a pickup to a rubber duck. Every race pays coins, more for a better place and a harder speed class; a cup trophy pays extra. All vehicles drive the same: they only look different. Coins are won by playing, never sold.",
	"🏆 Grand Prix: a cup of three or four races. Points for each finish (10, 7, 5, 3, 2, 1); most points takes the trophy. A cup is saved between races: RESUME carries on.",
	"🏁 Single Race: any track, against five rivals. ⏱ Time Trial: alone, with three nitros; your best time is kept for each track.",
	"👥 Multiplayer > Same screen: the screen splits, left half Player 1, right half Player 2, with four rivals. Each half has ◀ ▶, DRIFT and ITEM; the karts accelerate by themselves. On a keyboard: Player 1 = W A S D, Left Shift, E; Player 2 = arrows, Right Shift, Enter.",
	"🌐 Online: 2 to 4 people, each on their own phone. One hosts (picks the track and the speed class) and shares the 5-letter code; the others join with it. Computer drivers fill the grid. After a race the host starts the next track. The pause menu does not stop an online race.",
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
const STATS := ["Wins", "Races", "Podiums", "Cups won", "Mini-turbos", "Rocket starts", "Hits landed", "Time trials", "2-player races", "Online races", "Online wins", "Coins earned", "Vehicles owned"]
const NO_TIER_BADGES := ["Coins earned", "Vehicles owned", "Time trials", "2-player races", "Online races", "Online wins", "Rocket starts", "Hits landed", "Mini-turbos", "Podiums"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🏁", "title": "Chequered Flag", "key": "Wins", "at": 1, "xp": 30},
	{"id": "first_cup", "icon": "🏆", "title": "Cup Winner", "key": "Cups won", "at": 1, "xp": 60},
	{"id": "drifter", "icon": "↪", "title": "Sideways", "key": "Mini-turbos", "at": 50, "xp": 40},
	{"id": "launch", "icon": "🚦", "title": "Off the Line", "key": "Rocket starts", "at": 10, "xp": 30},
	{"id": "collector", "icon": "🚗", "title": "Collector", "key": "Vehicles owned", "at": 5, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Slipstreaming is real: a car close behind another meets less air, so it needs less power to hold the same speed.",
	"In a drift the rear tyres slide while the front ones point where the driver wants to go; the driver balances the slide with steering and throttle.",
	"Kart racing began in California in 1956, when Art Ingels built a small kart around a lawnmower engine.",
	"A racing line uses the full width of the road to make a bend as wide, and so as fast, as possible.",
]
