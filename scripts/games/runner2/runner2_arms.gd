extends RefCounted

## The Runner 2's guns on foot (plan step 4, owner 2026-12-16): constants only.
## The walk view (runner2_walk.gd) shows the gun in the captain's hand and shoots with these numbers;
## the Armourer's page (runner2_dock.gd _arms) sells them. What the captain owns lives in the engine's
## flags: "r2_guns" (ids owned besides the sidearm), "r2_gun" (the one in hand), "r2_nades" (grenades).
##   dmg    damage per hit (the walk view scales it a little with the hull tier)
##   cool   seconds between shots        range  metres        aim  chance to hit standing still
##   spread how many enemies one shot hits (the nearest ones in range)
##   pierce the shot goes through every enemy on its line
##   len    the model's length in metres in the hand

const WEAPONS := {
	"pistol": {"name": "Sidearm", "icon": "🔫", "model": "Ess_Gun_Pistol", "len": 0.34, "dmg": 12.0, "cool": 0.24, "range": 18.0, "aim": 0.9,
		"price": 0, "col": Color(0.4, 0.9, 1.0), "note": "Marrow's old sidearm. Steady, quick, never jams."},
	"scatter": {"name": "Scatter gun", "icon": "💥", "model": "Ess_Gun_Revolver", "len": 0.42, "dmg": 11.0, "cool": 0.62, "range": 9.5, "aim": 0.95,
		"spread": 3, "price": 1800, "col": Color(1.0, 0.7, 0.3), "note": "Short range. One shot hits up to three enemies."},
	"rifle": {"name": "Pulse rifle", "icon": "⚡", "model": "Ess_Gun_Rifle", "len": 0.85, "dmg": 9.0, "cool": 0.11, "range": 16.0, "aim": 0.8,
		"price": 3200, "col": Color(0.5, 1.0, 0.6), "note": "Very fast fire. Less steady than the sidearm."},
	"lance": {"name": "Long lance", "icon": "🎯", "model": "Ess_Gun_Sniper", "len": 1.05, "dmg": 46.0, "cool": 0.9, "range": 28.0, "aim": 0.97,
		"pierce": true, "price": 6500, "col": Color(1.0, 0.4, 0.9), "note": "Slow and heavy. The shot goes through every enemy in its line."},
}
const ORDER := ["pistol", "scatter", "rifle", "lance"]
const GRENADE_PRICE := 250
const GRENADE_MAX := 3
const GRENADE_DMG := 55.0
const GRENADE_REACH := 5.0       # metres round the blast
const GRENADE_THROW := 13.0      # how far it can be thrown

static func owned(flags: Dictionary) -> Array:
	var out := ["pistol"]
	for id in ORDER:
		if id != "pistol" and (flags.get("r2_guns", []) as Array).has(id):
			out.append(id)
	return out

static func in_hand(flags: Dictionary) -> String:
	var id := str(flags.get("r2_gun", "pistol"))
	return id if owned(flags).has(id) else "pistol"
