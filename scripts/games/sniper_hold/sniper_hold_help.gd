extends RefCounted

## How to Play text, stats and achievements for GameInfo (scripts/common/game_info.gd), written from
## sniper_hold_engine.gd / sniper_hold_data.gd. Run `hub.py i18n` after editing.

const ID := "sniper_hold"
const TITLE := "The Hunt"
const GOAL := "Find the animals of seven regions of the world, take them with a clean shot to the heart or lungs, and spend your points on bigger rifles and new regions."
const HOW := [
	"Hold the phone sideways. The left thumb walks, the right thumb looks around. SPRINT is fast but loud; CROUCH is slow, quiet and hard to see.",
	"Find them: follow tracks (the arrow shows where the animal went), listen for voices (a mark at the top of the screen shows the direction), and look through the scope. Look at an animal in the scope to learn its name and what rifle it needs.",
	"Animals smell you when the wind blows from you to them, hear you when you run, and see you when you stand up. Come from downwind, crouched, from tree to tree.",
	"SCOPE raises the rifle; then the left thumb aims too. BREATH holds your breath and steadies the sight for a few seconds. The bullet falls on long shots and the wind pushes it: use the marks under the centre of the scope.",
	"A hit turns the animal to glass: you see its skeleton, its heart and lungs, and the way the bullet went. The heart pays the most (x3), then the brain (x2.5), the lungs (x2) and the backbone (x1.5). Other organs pay little.",
	"Aim just behind the front leg, low in the chest: that is where the heart and lungs are.",
	"Big animals need big rifles. With a rifle one size too small only the heart and the brain count; two sizes too small never does. With a rifle two sizes too big you get half the points.",
	"Points also grow with distance, with an animal that never noticed you, and with the first of its kind.",
	"Each hunt gives you 4 tags, 12 rounds and one day (9 minutes). It ends when one of them runs out, or when you go home.",
	"Rare animals are protected by law: learn them and leave them alone. Shooting one costs 300 points and ends the hunt.",
	"Some big animals charge when they are hurt or cornered. Shoot straight or get away: if one runs you down you keep 70% of the points.",
	"Every region has five goals that pay extra points. Points open new regions and buy rifles and gear in the Shop.",
	"The Guide shows every animal: SEE INSIDE makes it glass and names its organs.",
	"🦅 Eagle Eye marks the nearest animal your rifles can take for 30 seconds.",
	"PC: WASD walks, the mouse looks, Shift runs, C crouches, the right button is the scope, the wheel zooms, Shift in the scope holds your breath, the left button shoots, Q calls, 1 to 6 or R change the rifle.",
	"Gamepad: left stick walks, right stick looks, RT shoots, LT or B is the scope, X crouches or holds your breath, Y calls or zooms, LB runs, RB changes the rifle.",
	"⏸ pauses; Resume on the Landing carries on the same hunt.",
]
const TIPS := [
	"Wait until the animal stands side-on: then the heart and lungs are easy to reach.",
	"Shoot at the end of a held breath, before your lungs run empty.",
	"If they lift their heads, stand still. Many go back to eating.",
	"No tracks? Stop and listen: a voice tells you which way to go.",
]
const STATS := ["Best score", "Hunts played", "Animals taken", "Clean shots", "Longest shot (m)", "Kinds of animals", "Animals seen", "Points earned", "Shots fired"]
const NO_TIER_BADGES := ["Shots fired", "Points earned", "Kinds of animals", "Hunts played", "Animals seen", "Longest shot (m)"]

const CHALLENGES := [
	{"id": "first_take", "icon": "🦌", "title": "First Take", "desc": "Take your first animal.", "xp": 20},
	{"id": "heart", "icon": "❤", "title": "Heart Shot", "desc": "Hit the heart.", "xp": 20},
	{"id": "no_waste", "icon": "🎯", "title": "Nothing Wasted", "desc": "Fill all your tags without missing a shot.", "xp": 60},
	{"id": "long_clean", "icon": "🔭", "title": "Three Hundred", "desc": "A heart or lung shot from 300 metres or more.", "xp": 60},
	{"id": "big_game", "icon": "🐘", "title": "Big Game", "desc": "Take an animal of the largest size.", "xp": 60},
	{"id": "world", "icon": "🌍", "title": "World Hunter", "desc": "Open every region.", "xp": 100},
	{"id": "all_contracts", "icon": "🏆", "title": "Master Hunter", "desc": "Reach every goal of one region.", "xp": 150},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Hunters aim for the heart and lungs, just behind the front leg, because it is the quickest and most humane shot.",
	"The heart lies low between the lungs, close behind the front legs.",
	"Red deer stags grow a new set of antlers every year and shed them in late winter or spring.",
	"Hares are born with fur and open eyes and can move about within hours; rabbits are born blind and hairless.",
	"Wild boar have a keen sense of smell but rather poor eyesight.",
	"A bullet starts falling the moment it leaves the barrel, like a dropped stone; sights are angled slightly up so the path crosses the line of sight at the zero distance.",
	"A mil (milliradian) is one thousandth of a radian: it covers about 1 metre at 1000 metres, so shooters use it to judge distance and to hold over.",
]
