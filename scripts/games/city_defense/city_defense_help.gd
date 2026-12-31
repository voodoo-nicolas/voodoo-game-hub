extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "city_defense"
const TITLE := "City Defense"
const GOAL := "Protect your six cities from falling missiles for as many waves as you can."
const HOW := [
	"Tap anywhere in the sky. The nearest base with ammo fires an interceptor that bursts into a fireball where you tapped.",
	"Any missile that touches a fireball is destroyed — and explodes, which can catch more missiles. Each one is 25 points.",
	"Aim ahead of a missile: the fireball needs a moment to reach its full size.",
	"Each base has 10 shots per wave. A missile that lands on a base wipes out its remaining shots for that wave.",
	"From wave 3, some missiles split into two on the way down.",
	"After each wave, every city left and every unused shot earns a bonus. Every 10,000 points rebuilds a ruined city.",
	"The game ends when the last city falls. ⏸ pauses; Resume on the Home screen restarts the wave you were on, with your cities and score.",
	"❤ Continue, once a game or mission: when everything has fallen, the city stands again and you play on. A Continue never raises a record.",
	# "🔥 RELOADED: four missions, from farm fields at dusk to a neon metropolis. Planes fly over and drop bombs or fire missiles.",
	# "🔥 RELOADED: missions from farm fields at dusk to a capital under siege. Planes fly over and drop bombs or fire missiles.",
	"🔥 RELOADED: twelve missions, from farm fields at dusk to the last city standing. Planes fly over and drop bombs or fire missiles.",
	"RELOADED: pick Easy, Normal or Hard above the mission list. ★ shows the hardest one you have cleared a mission on.",
	"RELOADED: on Normal and Hard, a plane brought down by an automatic gun earns fewer coins than one you shoot yourself, and each automatic gun of a kind costs more than the last.",
	"RELOADED: watch for special enemies. A Jammer silences every automatic gun below it, an Ironclad shrugs off light automatic shells, an Ace weaves past guns that lead it, a Diver crashes into your buildings and a Hive bursts into drones. Your own cannon works against all of them.",
	"RELOADED: from Riverside City on, some rooftops are fortified build pads (🏰). Only they can hold a fortified tower, and anything built up there is armoured (+2 HP).",
	"RELOADED: tap the sky and your nearest ready cannon fires a shell there. A plane shot down is worth coins (most 10), a bomb or missile 1.",
	"RELOADED: tap a build pad on the ground to build a cannon, upgrade it or sell it. Pads glow when you can afford something.",
	"RELOADED: between waves you have time to build and upgrade. The clock waits while a build pad is open; ⚔ Go! starts the next wave at once.",
	"RELOADED: anything that lands damages the city and starts a fire. Fires drain 1 coin at a time (-1) until they burn out; the fire crew puts them out faster.",
	# "RELOADED: Old Town adds the fire crew, Riverside City flak guns and flares (they lure missiles away), the Neon Metropolis SAM launchers.",
	"RELOADED: build a whole defence system. Auto cannons and Civil Defence posts (they slowly repair the city while nothing is hitting it) from the start; Old Town adds drone bays and the fire crew; Riverside City flak guns, fortified towers (a machine-gun nest on the roof, a drone from Lv 3) and flares (they lure missiles away); the Neon Metropolis SAM launchers.",
	"RELOADED: after the waves a boss ship comes in. Destroy it to clear the mission and open the next one. If the city reaches 0% the mission is lost. Leave any time: ▶ Resume takes you back to your last build break.",
]
const TIPS := [
	"One well-placed fireball in the middle of a group beats three rushed shots.",
	"Use the base closest to the missile: its interceptor arrives sooner.",
	"Save a few shots for the end of the wave — that's when the fast ones come.",
	"RELOADED: an upgraded cannon reloads much faster. Two strong cannons can beat four weak ones.",
	"RELOADED: a drone bay works for you while you aim: upgrade it for more ammo, a faster refill, then double damage.",
	"RELOADED: a Jammer first, always: every second it lives, your automatic guns below it do nothing.",
	"RELOADED: automatic guns help, but keep two strong cannons of your own for whatever gets past them.",
	"RELOADED: shoot the plane before it drops its bombs: 10 coins, and no fires to pay for.",
]
const STATS := ["Best score", "Highest wave", "Games played", "Best mission (Reloaded)", "Missions cleared (Reloaded)", "Missions lost (Reloaded)", "Best Reloaded score"]
