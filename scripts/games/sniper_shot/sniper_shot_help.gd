extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from sniper_shot_engine.gd / sniper_shot_game.gd; keep it in step with them.

const ID := "sniper_shot"
const TITLE := "Deadly Divas"
const GOAL := "Drop the woman on the other shore before she drops you. Three shots each, turn about."
const HOW := [
	"🎯 Your shot: drag anywhere to aim, or use the stick. FIRE shoots, ZOOM lifts and lowers the scope. Hold still for a moment and the scope calms down.",
	"🧱 Take cover: the stick moves her left and right. DUCK crouches, then lies flat; RISE gets her up again. Lying down is the smallest target from the front, but slow.",
	"The red line is where your rival points. When it swells she is about to fire: that is the moment to move.",
	"Cover breaks and never comes back. A bullet knocks a hole in a wall, bricks with nothing under them fall, and a crate goes after two hits.",
	"A hit makes her stumble back and slows her for a moment. A head hit does double damage, a leg or arm hit a little over half. If she stands right behind the brick you hit, the bullet goes through and hurts a little.",
	"🛢 Red barrels explode: they hurt anyone near them and blow the wall open. Do not hide beside one.",
	"💰 Coins lie in the open while you hide. Run for them if you dare.",
	"You have a few seconds for your three shots; bullets not fired are lost. After twelve rounds the healthier one wins.",
	"🪜 The Ladder: computer rivals, each better than the last. Beating one opens the next and pays its prize; beating her again pays less.",
	"⚡ Quick Duel: pick a place and how good the computer is.",
	"🌐 With a friend: one hosts and shares the 5-letter code, the other joins. Online everybody has the same health and the same rifle numbers; only the looks differ. The pause menu does not stop an online duel.",
	"🛒 Shop: tap a thing to see it on your own sniper, then BUY and CONFIRM. Snipers and outfits only look different. Rifles trade one strength for another. Gear adds max HP, damage, steadiness, speed, zoom and a softer recoil against the computer. Coins are won by playing, never sold.",
	"🎁 The free crate, once a day: 75 coins (1 in 2), 200 coins (3 in 10), 500 coins (1 in 20), 1000 coins (1 in 100), or an outfit you do not have yet (about 1 in 7).",
	"⌨ On a computer: move the mouse to aim, click to fire, right-click or the wheel to zoom; Esc pauses and frees the pointer (Options can switch mouse aim off). Space also fires, Z zooms. A / D or the arrows move, S goes down, W gets up.",
]
const TIPS := [
	"She starts every turn out in the open: watch which way she runs before you zoom.",
	"Open the wall in the middle first. After that every step she takes shows.",
	"Leave a barrel standing until she is next to it.",
	"Do not stay where the last bullet hit.",
]
const STATS := ["Wins", "Duels", "Headshots", "Barrels blown", "Bricks broken", "Rivals beaten", "Online wins", "Coins earned", "Things bought"]
const NO_TIER_BADGES := ["Duels", "Barrels blown", "Bricks broken", "Rivals beaten", "Online wins", "Coins earned", "Things bought"]

const ACHIEVEMENTS := [
	{"id": "first_win", "icon": "🎯", "title": "First One Down", "key": "Wins", "at": 1, "xp": 30},
	{"id": "heads", "icon": "💥", "title": "Between the Eyes", "key": "Headshots", "at": 25, "xp": 50},
	{"id": "barrels", "icon": "🛢", "title": "Boom", "key": "Barrels blown", "at": 20, "xp": 40},
	{"id": "bricks", "icon": "🧱", "title": "Demolition", "key": "Bricks broken", "at": 1000, "xp": 40},
	{"id": "half", "icon": "🪜", "title": "Halfway Up", "key": "Rivals beaten", "at": 6, "xp": 60},
	{"id": "top", "icon": "👑", "title": "Top of the Ladder", "key": "Rivals beaten", "at": 12, "xp": 120},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"A bullet starts to fall the moment it leaves the barrel, exactly as fast as one dropped from the hand.",
	"Lyudmila Pavlichenko, a Soviet sniper of the Second World War, is credited with 309 kills, more than any other woman.",
	"A scope makes your hand's shake look bigger too: that is why shooters rest the rifle on something.",
	"Biathlon mixes skiing with rifle shooting: athletes shoot with their hearts racing, at targets 50 metres away.",
]
