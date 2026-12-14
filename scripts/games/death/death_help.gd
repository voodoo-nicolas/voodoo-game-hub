extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from death_engine.gd / death_game.gd; run `hub.py i18n` after edits.

const ID := "death"
const TITLE := "DEATH"
const GOAL := "Wipe out the other skeleton crew: knock their health to zero or blast them into the sea."
const HOW := [
	"Crews take turns. On your turn one skeleton (the arrow over its head) has 45 seconds to move, aim and fire. The other crew then gets a turn, and so on.",
	"◀ ▶ walk (a skeleton turns round before walking the other way), ⤴ jumps. Long falls hurt, and getting hurt on your own turn ends it.",
	"▲ ▼ aim, or drag from your skeleton. Hold 🔥 to charge the power and let go to fire. The weapon button picks a weapon.",
	"🦴 Bone Launcher: a rocket that bursts on contact. The wind (top of the screen, new every turn) pushes it.",
	"💀 Skull Grenade: bounces and goes off when its fuse runs out (⏱ 1-5 seconds). Wind does not move it.",
	"🛢 Powder Keg: put it at your feet, then run. Big blast after 4 seconds. 👊 Shove: knock a skeleton next to you away. ⏭ Skip turn.",
	"Blasts dig craters, throw skeletons and hurt the closer they are. Stone resists blasts. The sea at the bottom finishes any skeleton at once.",
	"vs Computer: you are the Bone Brigade. 2 Players: take turns on one phone. Drag the world to look around, pinch to zoom.",
	"⏸ pauses; Resume on the game's start screen carries on from the start of the turn.",
]
const TIPS := [
	"A shot that falls short? Change only the power, a little at a time.",
	"Rockets into the wind need more power; with the wind behind, less.",
	"Skeletons near the water's edge are one good blast from the sea.",
	"Dig into a hill to hide from rockets.",
]
const STATS := ["Wins", "Losses", "Draws", "Best streak", "Wins (Easy)", "Wins (Normal)", "Wins (Hard)", "Skeletons buried", "2-player games"]
const NO_TIER_BADGES := ["Wins (Easy)", "Wins (Normal)", "2-player games"]
