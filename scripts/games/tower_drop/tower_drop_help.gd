extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "tower_drop"
const TITLE := "Tower Drop"
const GOAL := "Drop down as many floors as you can before the crusher catches you."
const HOW := [
	"The ball sits on a floor that slides sideways. Each floor has one trapdoor (the black gap).",
	"Tap anywhere (or press Space) to slam the ball down. Over the trapdoor it drops to the next floor. On plain floor it just thuds.",
	"Deeper down, floors carry spikes. Slam onto spikes and you lose a heart; at zero hearts the run is over.",
	"A crusher comes down from the top of the tower and speeds up. Each drop buys you a floor of room. If it reaches the ball, the run is over.",
	"The small mark under the ball turns green over the trapdoor and red over spikes.",
	"Drop again within a second for a combo: up to 5 points a floor.",
	"❤ Extra heart and ⏫ Push back help in a run (3 helps; one comes back 24 hours after the last use).",
	"A run lasts a few minutes, so it isn't saved: ⏸ freezes it, and leaving to the Landing ends it.",
]
const TIPS := [
	"Watch the trapdoor, not the ball: tap just before it slides under.",
	"A thud costs nothing but time. A spike costs a heart.",
	"Chain quick drops: combos score far more than single floors.",
]
const STATS := ["Best floors", "Best score (Easy)", "Best score (Normal)", "Best score (Hard)", "Best combo", "Floors dropped", "Games played"]

const ACHIEVEMENTS := [
	{"id": "deep_fifty", "icon": "🗼", "title": "Fifty Down", "key": "Best floors", "at": 50, "xp": 30},
	{"id": "combo_five", "icon": "⚡", "title": "Combo Five", "key": "Best combo", "at": 5, "xp": 25},
	{"id": "thousand_floors", "icon": "🕳", "title": "Bottomless", "key": "Floors dropped", "at": 1000, "xp": 40},
]
