extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from wave_kings_engine.gd / wave_kings_game.gd; keep it in step with them.

const ID := "wave_kings"
const TITLE := "Wave Kings"
const GOAL := "Race powerboats over lakes, canals, rivers and open sea, and finish ahead of five rivals."
const HOW := [
	"Hold the phone sideways. The stick steers; GAS, BRAKE, DRIFT and NITRO are the four buttons. With 'Accelerate by itself' on (Options), the boat runs without GAS.",
	"⌨ On a computer: A / D or the arrows steer, W or Up is gas, S or Down brakes. Q lifts the nose, E puts it down, Space drifts and does tricks, Shift is nitro.",
	"🚦 The start: hold GAS and bring the needle into the yellow. Keep it there until the green light for a rocket start. Touch the red and the propeller only slips.",
	"⚓ The nose: stick back lifts it. Less hull in the water means more speed, on calm water. Hold it up in waves or with nitro and the wind gets under the boat: when the bar is full, it blows over backwards. Stick forward puts the nose down: a little slower, but it cuts through waves and turns better.",
	"↪ Bends: hold DRIFT and steer. The stern swings out, the boat comes round tighter, and the wall of water fills the nitro a little.",
	"⛵ Ramps: stick back at the lip flies higher, stick forward stays low. The little picture at the top shows your hull against the water below: green means it will come down flat. A clean landing gives a push; land on the nose and you crash.",
	"🌀 Tricks, seven of them: press DRIFT in the air. By itself: a Flat Spin, or a Wing Wave when there is little time. Sideways: Barrel Roll. Back: Backflip. Forward: Nose Dive Flip.",
	"🔥 Press DRIFT again early in a Barrel Roll and it becomes a Double Roll; early in a Flat Spin, a Corkscrew. They need a big jump. Finish the trick before you land. Every trick fills the nitro.",
	"💨 Nitro: hold NITRO for speed while the tank lasts. Tricks, power turns, clean landings and the blue cans on the water fill it.",
	"🌊 Wakes: straight behind another boat the water is flat and pulls you along. The two ridges beside its wake throw you up.",
	"🌀 Rivers carry everybody along. White water shakes the boat and has rocks in it; over a waterfall every boat flies. A whirlpool pulls you in: go round it with speed.",
	"🪨 Rocks, posts, stumps and ice: a glancing touch only slows you, head on is a wreck. Beside the course the water is shallow and slow.",
	"🚤 Three hulls, all three yours from the start. Speedboat: steady in waves. Hydroplane: the fastest, but it hates waves and lifts off easily. Jet boat: a little slower, but it turns and starts quicker, and the shallows hardly bother it.",
	"🧭 Two sorts of course. Some are laps. Three go one way, from A to B, down a river: no second lap to make up for a mistake. The top corner shows how many metres are left.",
	"🏆 Championship: six cups, from the lake to the Kings Cup. Every race is quicker than the one before it and the rivals drive it better. Points for each finish (10, 7, 5, 3, 2, 1). Finish a cup in the top three to open the next one. A cup is saved, even in the middle of a race: RESUME carries on.",
	"🏁 Single Race: any course, against five rivals. Race type Knockout: each lap the last one over the line is out; from A to B it is the last one at each checkpoint.",
	"⏱ Practice: you, the course and the clock, for as many laps as you like. On a river you are put back at the start after each run. Your best time is kept and races you as a blue ghost. Lap times win gold, silver and bronze medals, and coins. New here? The Training Bay (Calm Water) tells you what to do as you drive. Leave with Pause > Home.",
	"👥 Multiplayer > Same Screen: the screen splits, left half Player 1, right half Player 2, with four rivals. Each half has ◀ ▶ (slide that thumb down to lift the nose, up to put it down), DRIFT and NITRO; the boats accelerate by themselves. On a keyboard: Player 1 = W A S D, Q / E nose, Left Shift drifts, F nitro; Player 2 = arrows, , / . nose, Right Shift drifts, Enter nitro.",
	"🌐 Online: 2 to 4 people, each on their own phone. One hosts (picks the course and the speed) and shares the 5-letter code; the others join with it. Computer drivers fill the grid; if the host drops out, the race goes on. The pause menu does not stop an online race.",
	"⚙ Garage (the boat on the main screen): everything you own. Tap a thing to put it on.",
	"🛒 Shop (beside the Garage): what you can still get. Some things cost coins, which races, medals and tricks pay. Those with a ★ cannot be bought, only earned. A bought boat is no quicker than the free one with the same hull: it only looks different. Coins are won by playing, never sold.",
	"Race speed (Easy, Normal, Hard) sets how fast the boats are and how well the rivals drive: change it on the course screen or in Options. 'Balance help in the air' (Options) keeps the hull level when you let go of the stick.",
	"🚀 Help: fills your nitro tank.",
]
const TIPS := [
	"Nose up on the calm straight, nose down before the waves start.",
	"Let the stick go as soon as the bar over your boat appears: it settles by itself.",
	"One trick finished beats two that are not.",
	"Save the nitro for calm water: in waves it helps the wind to turn you over.",
	"Sit in the wake of the boat ahead, then swing out and pass.",
	"Start the power turn before the bend, not in it: a boat keeps going the old way for a while.",
	"On a big ramp, start the trick at once. The second press for a double comes early too.",
]
const STATS := ["Wins", "Races", "Podiums", "Cups won", "Tricks landed", "Flips landed", "Best jump (points)", "Lap medals", "Practice laps", "Holeshots", "Rocket starts", "Clean wins", "Knockouts won", "2-player races", "Online races", "Online wins", "Coins earned", "Boats bought"]
const NO_TIER_BADGES := ["Tricks landed", "Podiums", "Flips landed", "Best jump (points)", "Lap medals", "Practice laps", "Holeshots", "Rocket starts", "Clean wins", "Knockouts won", "2-player races", "Online races", "Online wins", "Coins earned", "Boats bought"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🏁", "title": "First Home", "key": "Wins", "at": 1, "xp": 30},
	{"id": "first_cup", "icon": "🏆", "title": "Cup on the Pontoon", "key": "Cups won", "at": 1, "xp": 60},
	{"id": "airborne", "icon": "🌀", "title": "Flying Boat", "key": "Tricks landed", "at": 50, "xp": 40},
	{"id": "flipper", "icon": "🙃", "title": "Keel to the Sky", "key": "Flips landed", "at": 25, "xp": 40},
	{"id": "holeshot", "icon": "🚦", "title": "First to the Buoy", "key": "Holeshots", "at": 5, "xp": 30},
	{"id": "medals", "icon": "🥇", "title": "Against the Clock", "key": "Lap medals", "at": 10, "xp": 50},
	{"id": "clean", "icon": "✨", "title": "Dry Seat", "key": "Clean wins", "at": 3, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"At speed a powerboat climbs up on top of the water instead of pushing through it. This is called planing: much less hull touches the water, so there is much less drag.",
	"A hydroplane rides on a cushion of air between its two side floats. At racing speed only small parts of the boat still touch the water.",
	"If the nose of a hydroplane rises too far, the air under it lifts the whole boat and it flips over backwards. Racers call it a blowover.",
	"When a propeller spins too fast for the water around it, bubbles of water vapour form on its blades and it loses its grip. This is called cavitation.",
	"A jet boat has no propeller under the hull. A pump throws a jet of water out of the back, so it can run in very shallow water.",
	"Behind a moving boat the waves spread out in a V. In deep water that V always has about the same angle, however fast the boat goes, until it is really quick.",
	"Motorboat racing was part of the Olympic Games once, in 1908.",
]
