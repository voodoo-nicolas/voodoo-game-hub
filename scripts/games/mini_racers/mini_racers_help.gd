extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from mini_racers_engine.gd / mini_racers_beasts.gd / mini_racers_game.gd; keep it in step with them.

const ID := "mini_racers"
const TITLE := "Mini Racers"
const GOAL := "You are as small as a sugar cube. Race your convertible round a giant's house and beat five rivals."
const HOW := [
	"Hold the phone sideways. The stick steers; GAS, BRAKE, DRIFT and ITEM are the four buttons. With 'Accelerate by itself' on (Options), the car drives without GAS.",
	"⌨ On a computer: A / D or the arrows steer, W or Up is gas, S or Down brakes and reverses, Space drifts, E uses your item.",
	"🎮 With a gamepad: the left stick steers, the right trigger is gas, the left trigger brakes and reverses, A drifts, X, B or Y uses your item.",
	"🚦 The start: three red lights, then green. Hold GAS and the needle climbs. Bring it into the yellow and keep it there until the green light for a rocket start. Touch the red and the engine floods: you stand still while the others leave.",
	"↪ Drift: hold DRIFT while turning at speed. Sparks turn blue, then orange, then purple: let go for a mini-turbo, bigger for each color.",
	"💨 Slipstream: stay close behind another car for a moment and the air pulls you past it.",
	"🎁 Drive through the presents for an item. The further back you are, the stronger it is.",
	"Fizz Bottle and Triple Fizz: bursts of speed. Wind-Up Mouse: hunts the car ahead. Marble: rolls straight and bounces off the edges. Butter: dropped behind you, whoever drives over it slides. Soap Bubble: stops one hit. Fly Swatter: comes down on the leader.",
	"🐱 The cat sits beside the road and swipes at whatever drives past. A round shadow on the road shows where the paw will land: go round it, or be quick.",
	"🐶 The dog walks across the road and back. Drive between its legs, not into a paw.",
	"🕷 The spider waits until you are not thinking of it. Then it drops from the ceiling right in front of you. Steer, do not brake.",
	"🐜 Ants march across in a line. Bumping one costs you speed, not the race. Roaches, beetles and ladybugs go their own way: look where they are heading.",
	"🍊 Oranges, tomatoes, balls and marbles roll across, the robot vacuum cleans the floor whether you are on it or not, and the toy train never stops. Ramps, books and springs throw you into the air: point the car straight before you leave the ground.",
	"🏁 Small flags are checkpoints: each one tells you how far you are behind whoever came through first.",
	"🏠 House Cups: every room of the house has its own cup of three courses, and the Whole House Cup takes one from each. Points for each finish: 10, 7, 5, 3, 2, 1. Finish a cup in the top three to open the next room and win its thimble. A cup is saved, even in the middle of a race: RESUME carries on.",
	"💥 Knockout: at every red flag the car in last place is out. The last one left wins. You meet it in the cups, or pick it for a single race.",
	"🪙 Coin Rush: the bonus round after every cup. One lap alone against the clock: grab all the coins you can, they are yours to keep.",
	"⏱ Time Trial: alone, with three bottles of fizz, at the same speed for everybody. Your best run is kept and drives again as a blue ghost. Turn the ghosts off in Options.",
	"👥 Multiplayer > Same Screen: the screen splits, left half Player 1, right half Player 2, with four rivals. On a keyboard: Player 1 = W A S D, Left Shift, E; Player 2 = arrows, Right Shift, Enter.",
	"🌐 Online: 2 to 4 people, each on their own phone. One hosts (picks the course and the speed) and shares the 5-letter code; the others join with it. Computer drivers fill the grid. The pause menu does not stop an online race.",
	"🚗 Garage (the car on the main screen): what you own. ‹ › puts on another car, driver, paint or trail. All cars drive the same: they only look different.",
	"🛒 Shop (inside the Garage): what you can still get. Coins are won by racing, never sold. Things with a ★ cannot be bought: win cups, Knockouts and Coin Rushes, or beat your own ghost.",
	"Race speed (Easy, Normal, Hard) sets how fast every car is and how well the rivals drive.",
	"🥤 Help: puts a Triple Fizz in your empty item slot.",
]
const TIPS := [
	"Start a drift before the bend, not in it.",
	"The cat has a rhythm. Count it once and you know it for the whole race.",
	"Keep the Butter while you lead: the mice come from behind.",
	"Use a Fizz Bottle on a straight, never into a bend.",
	"The spider only comes once a race. After that you are safe. From the spider.",
]
const STATS := ["Wins", "Races", "Podiums", "Cups won", "Mini-turbos", "Rocket starts", "Hits landed", "Time trials", "2-player races", "Online races", "Online wins", "Coins earned", "Vehicles owned", "Knockouts won", "Bonus rounds", "Ants bumped", "Spider scares", "Beasts met"]
const NO_TIER_BADGES := ["Knockouts won", "Bonus rounds", "Coins earned", "Vehicles owned", "Time trials", "2-player races", "Online races", "Online wins", "Rocket starts", "Hits landed", "Mini-turbos", "Podiums", "Ants bumped", "Spider scares", "Beasts met"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🏁", "title": "Small but Fast", "key": "Wins", "at": 1, "xp": 20},
	{"id": "first_cup", "icon": "🏆", "title": "First Thimble", "key": "Cups won", "at": 1, "xp": 60},
	{"id": "drifter", "icon": "↪", "title": "Sideways Sugar Cube", "key": "Mini-turbos", "at": 50, "xp": 40},
	{"id": "launch", "icon": "🚦", "title": "Off the Line", "key": "Rocket starts", "at": 10, "xp": 30},
	{"id": "survivor", "icon": "💥", "title": "Last One Standing", "key": "Knockouts won", "at": 1, "xp": 40},
	{"id": "eek", "icon": "🕷", "title": "Not Afraid of Spiders", "key": "Spider scares", "at": 10, "xp": 40},
	{"id": "ants", "icon": "🐜", "title": "Sorry, Ants", "key": "Ants bumped", "at": 50, "xp": 30},
	{"id": "collector", "icon": "🚗", "title": "Collector", "key": "Vehicles owned", "at": 5, "xp": 40},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Ants follow each other in a line because the first ones leave a trail of scent on the ground.",
	"An ant can carry many times its own weight.",
	"A cat's whiskers help it judge whether it fits through a gap.",
	"Ladybugs eat aphids, which is why gardeners like to see them.",
	"Slipstreaming is real: a car close behind another meets less air, so it needs less power to hold the same speed.",
]
