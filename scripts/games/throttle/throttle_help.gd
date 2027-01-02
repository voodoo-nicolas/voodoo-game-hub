extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from throttle_engine.gd / throttle_game.gd; keep it in step with them.

const ID := "throttle"
const TITLE := "Muddy Throttle"
const GOAL := "Race a dirt bike over hills, jumps, mud and water, and finish ahead of five rivals."
const HOW := [
	"Hold the phone sideways. The stick steers; GAS, BRAKE, SLIDE and NITRO are the four buttons. With 'Accelerate by itself' on (Options), the bike rides without GAS.",
	"⌨ On a computer: A / D or the arrows steer, W or Up is gas, S or Down brakes. Q leans back, E leans forward, Space slides and does tricks, Shift is nitro.",
	"🚦 The start: hold GAS on the grid and bring the needle into the yellow. Keep it there until the green light for a rocket start. Touch the red and the back wheel only spins.",
	"⛰ Jumps: pull the stick back at the edge to fly high and far. Push it forward to stay low, which is quicker over small ones. The little picture at the top shows your bike against the ground below: green means the wheels will meet it flat.",
	"🛬 Land with the bike level with the ground, going downhill if you can. A clean landing gives a push; land on your nose or your back wheel and you come off.",
	"🌀 Tricks, 13 of them: press SLIDE in the air. By itself: whichever of six there is time for, from a Can-Can to a Handstand on the bars. Stick back: Backflip. Forward: Frontflip. Sideways: Whip. Back and sideways: Barrel Roll. Forward and sideways: Tailwhip, the bike goes round under you.",
	"🔥 Press SLIDE again early in a Backflip and it becomes a Double Backflip; early in a Whip, a Full Spin. They need a big jump. Finish the trick before you land. Every trick fills the nitro.",
	"⬇ Long ways down: a sign with a falling slope warns you. Too fast and the bike starts to shake; if the bar fills, it throws you off. Brake, lean back, and let it settle.",
	"⬆ Climbs: lean forward, or the front wheel comes up and the speed is gone. Lean far back with the gas open and you go over backwards. Come in fast and keep some nitro for it.",
	"🌊 Streams and rivers push you to the side: steer against the current. Rocks shake the bike and spoil your steering: lean back and ease off. A gorge has to be jumped, like lava.",
	"↪ Bends: hold SLIDE and steer. The back wheel swings out and the bike turns much tighter.",
	"💨 Nitro: hold NITRO for speed while the tank lasts. Tricks and clean landings fill it.",
	"🟤 The ground matters. Mud and deep sand are slow and slippery, ice hardly lets you turn, and the grass beside the trail costs speed. Look for the dry line.",
	"🧭 Two sorts of course. Some are laps. Others go one way, from A to B, up and over the mountains on a narrow trail: no second lap to make up for a mistake. The top corner shows how many metres are left.",
	"🏆 Championship: ten cups, from the forest to the volcano. Every race is quicker than the one before it and the rivals ride it better; every cup starts above the last. The Wilderness Cup is open from the start: three narrow trails, all from A to B. Points for each finish (10, 7, 5, 3, 2, 1). Finish a cup in the top three to open the next one and put its trophy on the mountain. A cup is saved, even in the middle of a race: RESUME carries on.",
	"🏁 Single Race: any course, against five rivals. Race type Knockout: each lap the last one over the line is out; from A to B it is the last one at each checkpoint.",
	"⏱ Practice: you, the course and the clock, for as many laps as you like. On a trail from A to B you are put back at the start after each run. Your best time is kept and rides again as a blue ghost. Lap times win gold, silver and bronze medals, and coins. New here? The Training Ground (Arena) tells you what to do as you ride. Leave with Pause > Home.",
	"👥 Multiplayer > Same screen: the screen splits, left half Player 1, right half Player 2, with four rivals. Each half has ◀ ▶ (slide that thumb down to lean back, up to lean forward), SLIDE and NITRO; the bikes accelerate by themselves. On a keyboard: Player 1 = W A S D, Q / E lean, Left Shift slides, F nitro; Player 2 = arrows, , / . lean, Right Shift slides, Enter nitro.",
	"🌐 Online: 2 to 4 people, each on their own phone. One hosts (picks the course and the speed) and shares the 5-letter code; the others join with it. Computer riders fill the grid; if the host drops out, the race goes on. The pause menu does not stop an online race.",
	"🏍 Garage (the bike on the main screen): everything you own. Tap a thing to put it on.",
	"🛒 Shop (beside the Garage): what you can still get. Some things cost coins, which races, medals and tricks pay. Those with a ★ cannot be bought, only earned. Every bike rides the same: they only look different. Coins are won by playing, never sold.",
	"Race speed (Easy, Normal, Hard) sets how fast the bikes are and how well the rivals ride: change it on the course screen or in Options. 'Balance help in the air' (Options) keeps the bike level when you let go of the stick.",
	"🚀 Help: fills your nitro tank.",
]
const TIPS := [
	"Let go of the gas before a jump you do not know: too fast is as bad as too slow.",
	"Look for the downhill side of the next hump and land on it.",
	"One trick finished beats two that are not.",
	"Save the nitro for a climb or for soft ground.",
	"Ride round a puddle of mud, even if the way is longer.",
	"Brake before the way down, not on it: a bike that already shakes stops badly.",
	"On a big jump, start the trick at once. The second press for a double comes early too.",
]
const STATS := ["Wins", "Races", "Podiums", "Cups won", "Tricks landed", "Flips landed", "Best jump (points)", "Lap medals", "Practice laps", "Holeshots", "Rocket starts", "Clean wins", "Knockouts won", "2-player races", "Online races", "Online wins", "Coins earned", "Bikes bought"]
const NO_TIER_BADGES := ["Tricks landed", "Podiums", "Flips landed", "Best jump (points)", "Lap medals", "Practice laps", "Holeshots", "Rocket starts", "Clean wins", "Knockouts won", "2-player races", "Online races", "Online wins", "Coins earned", "Bikes bought"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🏁", "title": "First Across", "key": "Wins", "at": 1, "xp": 30},
	{"id": "first_cup", "icon": "🏆", "title": "Trophy on the Mountain", "key": "Cups won", "at": 1, "xp": 60},
	{"id": "airborne", "icon": "🌀", "title": "Airborne", "key": "Tricks landed", "at": 50, "xp": 40},
	{"id": "flipper", "icon": "🙃", "title": "Upside Down", "key": "Flips landed", "at": 25, "xp": 40},
	{"id": "holeshot", "icon": "🚦", "title": "Holeshot", "key": "Holeshots", "at": 5, "xp": 30},
	{"id": "medals", "icon": "🥇", "title": "Against the Clock", "key": "Lap medals", "at": 10, "xp": 50},
	{"id": "clean", "icon": "✨", "title": "Not a Scratch", "key": "Clean wins", "at": 3, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"In the air, opening the throttle spins the back wheel faster and lifts the front of the bike; the back brake drops it. Riders level their jumps that way.",
	"Motocross grew out of cross-country 'scrambles' held in Britain in the 1920s.",
	"The 'holeshot' is the lead into the first bend. It matters because passing on a narrow, rough track is hard.",
	"Knobbly tyres bite because their blocks sink into soft ground and push against it.",
	"Landing on a downhill slope is softer than landing on the flat: the ground falls away with you, so the bike stops falling more slowly.",
	"When a motorbike gets too fast for the ground, the bars can start to flap from side to side by themselves. Riders call it a tank slapper.",
]
