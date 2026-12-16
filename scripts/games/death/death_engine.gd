extends RefCounted

## DEATH engine: turn-based artillery on destructible pixel ground (pure
## logic, no Nodes, headless-testable). Units = skeletons; teams take turns,
## one skeleton per turn: walk, jump, aim, pick a weapon, fire. Blasts carve
## the ground, hurt and throw skeletons; the sea kills at once.
##
## World units = map pixels (games/death/maps/*.png, 2048 x 1024).
## A unit's `pos` is its feet; its body is a circle of UNIT_R round
## pos + (0, -UNIT_C).
##
## step(dt) advances everything and returns events for the view:
##   {"t": "explode", "pos", "r"}     {"t": "splash", "pos", "u"?}
##   {"t": "damage", "u", "n"}        {"t": "death", "u"}
##   {"t": "fire", "u", "w"}          {"t": "turn", "u"}
##   {"t": "land", "u", "hard"}       {"t": "bounce", "pos"}
##   {"t": "punch", "u"}              {"t": "over", "winner"}
##   {"t": "timeout"}                 {"t": "jump", "u"}
##   {"t": "sudden"} (first rise)     {"t": "rise", "y"}
## M1 (2026-12-14):
##   {"t": "shot", "from", "to", "u"} (Rib Rifle tracer)
##   {"t": "strike", "w", "x"} (ravens / a tombstone on the way)
##   {"t": "shards", "pos"}            {"t": "trap_set", "pos"} {"t": "trap_click", "pos"}
##   {"t": "dig", "pos"}               {"t": "hook", "u", "at"} {"t": "hook_miss", "u", "to"}
##   {"t": "release", "u"}             {"t": "wings", "u", "on"}
##   {"t": "swap", "u", "from", "to"}  {"t": "plank", "a", "b"}
##   {"t": "refused", "why"} (no ammo / no target / bad spot: the game shows why)
## M3 (online, 2026-12-14): every phone runs the match. The phone whose crew is
## up drives it; the others watch with `hold` on (no turn ends, no resolving:
## the driver's end-of-turn state, from_dict, takes them on), follow the
## skeleton with live_state() / apply_live() and play each shot themselves.

const Terrain = preload("res://scripts/games/death/death_terrain.gd")

const GRAVITY := 620.0
const WALK_SPEED := 44.0
const CLIMB := 6
const UNIT_R := 7.0
const UNIT_C := 11.0
const JUMP_V := Vector2(150.0, -250.0)
const TURN_TIME := 45.0
const RETREAT := 3.0
const SAFE_FALL := 340.0
const WIND_ACC := 140.0          # px/s^2 at full wind
const INTRO_TIME := 1.1
const TURN_DELAY := 0.3          # a skeleton turning round before it walks
const SUDDEN_TURN := 30          # from this turn on the sea rises (sudden death) ...
const RISE := 28.0               # ... this much every turn, so every match ends
const ROPE_SWING := 520.0        # px/s^2 sideways push on the Chain Hook
const ROPE_CLIMB := 110.0        # px/s up / down the chain
const WING_LIFT := 900.0         # px/s^2 up while Bat Wings flap (gravity is 620)
const WING_STEER := 420.0
const DIG_SPEED := 40.0          # px/s through the ground with the Shovel
const PLANK_W := 9.0
## M4 crates (2026-12-15): between turns a crate may drift down from the sky on a little bat-wing
## parachute. A skeleton touching it takes it: "hp" heals CRATE_HP, "ammo" gives the crew one more of
## a limited weapon. A blast breaks a crate (an ammo crate goes off: CRATE_BLAST). Saved with the match.
const CRATE_CHANCE := 0.4        # per turn, while fewer than CRATE_MAX lie about
const CRATE_MAX := 3
const CRATE_HP := 25
const CRATE_FALL := 90.0         # px/s under the parachute
const CRATE_R := 9.0
const CRATE_BLAST := [34.0, 26.0]  # r, dmg
## Fossil skulls (owner 2026-12-15: "destroying the skull to the fossil can give a power up"): each map has two
## fossils with a skull (tools/death_maps.py writes <map>.json next to the map). A blast, a rifle hit or the
## Shovel that reaches a skull breaks it: the crew whose turn it is gets +RELIC_AMMO of a limited weapon
## (one the match has unlocked; picked without the rng so every phone online agrees), or +RELIC_HP health
## for the skeleton playing when there is none.
const RELIC_AMMO := 2
const RELIC_HP := 30

const MAPS := [
	{"id": "bone_hill", "name": "Bone Hill", "path": "res://games/death/maps/bone_hill.png", "water": 930.0},
	{"id": "twin_crypts", "name": "Twin Crypts", "path": "res://games/death/maps/twin_crypts.png", "water": 930.0},
	# M2 (campaign; also in Options' map list)
	{"id": "lantern_cliffs", "name": "Lantern Cliffs", "path": "res://games/death/maps/lantern_cliffs.png", "water": 930.0},
	{"id": "ossuary_steps", "name": "Ossuary Steps", "path": "res://games/death/maps/ossuary_steps.png", "water": 930.0},
	{"id": "drowned_chapel", "name": "Drowned Chapel", "path": "res://games/death/maps/drowned_chapel.png", "water": 930.0},
	{"id": "bell_tower", "name": "Bell Tower", "path": "res://games/death/maps/bell_tower.png", "water": 930.0},
	# after pack v4: a wrecked ship in the bay, a hill hollowed into catacombs
	{"id": "ghost_ship", "name": "Ghost Ship", "path": "res://games/death/maps/ghost_ship.png", "water": 930.0},
	{"id": "catacombs", "name": "Catacombs", "path": "res://games/death/maps/catacombs.png", "water": 930.0},
	# after pack v10 (2026-12-16, Heather's ideas: a cemetery, the huts, all kinds of ruins; tools/death_maps.py).
	# Always add at the end: saves, missions and online tables keep the map's index.
	{"id": "cemetery", "name": "Old Cemetery", "path": "res://games/death/maps/cemetery.png", "water": 930.0},
	{"id": "witch_hut", "name": "Witch's Hut", "path": "res://games/death/maps/witch_hut.png", "water": 930.0},
	{"id": "witch_doctor", "name": "Witch Doctor's Hut", "path": "res://games/death/maps/witch_doctor.png", "water": 930.0},
	{"id": "cathedral_ruins", "name": "Cathedral Ruins", "path": "res://games/death/maps/cathedral_ruins.png", "water": 930.0},
	{"id": "castle_ruins", "name": "Castle Ruins", "path": "res://games/death/maps/castle_ruins.png", "water": 930.0},
	{"id": "temple_ruins", "name": "Sunken Temple", "path": "res://games/death/maps/temple_ruins.png", "water": 930.0},
]
## The sky over a battle (2026-12-16, "DOOM AND GLOOM"): night (moon, stars, bats), dusk (a red sun going
## down), gloom (grey overcast, a pale sun, lightning far off). Fog: 0 off, 1 light, 2 thick (death_view.gd).
const SKIES := ["night", "dusk", "gloom"]

## kind: rocket (flies straight, wind pushes it, bursts on contact),
## grenade (bounces, fuse), keg (placed at the feet, fuse), melee, skip.
## M1 kinds: rifle (two straight shots, no flight), seeker (a rocket that
## turns toward the tapped target), strike (drops from the sky over the
## tapped spot), trap (set at the feet, arms, waits for anyone to come near),
## dig (tunnels ahead), hook / wings (tools: the turn goes on), swap
## (teleport to the tapped spot), plank (a wooden beam at the tapped spot).
## "ammo": uses per crew per match (-1 = unlimited). "unlock": the campaign
## mission that hands it out (M2); a match passes max_unlock (99 = all).
## "target": needs a tapped world point. "tool": using it does not end the turn.
const WEAPONS := {
	"launcher": {"name": "Bone Launcher", "kind": "rocket", "r": 46.0, "dmg": 50.0, "speed": 820.0, "ammo": -1, "unlock": 0},
	"grenade": {"name": "Skull Grenade", "kind": "grenade", "r": 44.0, "dmg": 48.0, "speed": 620.0, "bounce": 0.5, "ammo": -1, "unlock": 0},
	"scatter": {"name": "Bone Scatter", "kind": "grenade", "r": 32.0, "dmg": 28.0, "speed": 600.0, "bounce": 0.45, "shards": 5,
			"shard_r": 22.0, "shard_dmg": 18.0, "ammo": 3, "unlock": 2},
	"seeker": {"name": "Soul Seeker", "kind": "seeker", "r": 42.0, "dmg": 46.0, "speed": 640.0, "target": true, "ammo": 2, "unlock": 5},
	"rifle": {"name": "Rib Rifle", "kind": "rifle", "dmg": 18.0, "r": 10.0, "range": 900.0, "shots": 2, "ammo": -1, "unlock": 1},
	"ravens": {"name": "Raven Swarm", "kind": "strike", "r": 30.0, "dmg": 26.0, "drops": 3, "target": true, "ammo": 1, "unlock": 6},
	"tomb": {"name": "Tombstone Drop", "kind": "strike", "r": 54.0, "dmg": 62.0, "drops": 1, "target": true, "ammo": 1, "unlock": 7},
	"keg": {"name": "Powder Keg", "kind": "keg", "r": 72.0, "dmg": 72.0, "fuse": 4.0, "retreat": 5.0, "ammo": 2, "unlock": 1},
	"trap": {"name": "Bone Trap", "kind": "trap", "r": 40.0, "dmg": 44.0, "arm": 3.0, "ammo": 2, "unlock": 3},
	"shovel": {"name": "Shovel", "kind": "dig", "time": 2.6, "ammo": 2, "unlock": 4},
	"shove": {"name": "Shove", "kind": "melee", "dmg": 20.0, "reach": 26.0, "ammo": -1, "unlock": 0},
	"hook": {"name": "Chain Hook", "kind": "hook", "range": 380.0, "tool": true, "ammo": -1, "unlock": 1},
	"wings": {"name": "Bat Wings", "kind": "wings", "fuel": 4.0, "tool": true, "ammo": 2, "unlock": 3},
	"swap": {"name": "Soul Swap", "kind": "swap", "target": true, "ammo": 2, "unlock": 2},
	"plank": {"name": "Coffin Plank", "kind": "plank", "target": true, "len": 76.0, "reach": 260.0, "ammo": 3, "unlock": 4},
	"skip": {"name": "Skip turn", "kind": "skip", "ammo": -1, "unlock": 0},
}
const WEAPON_ORDER := ["launcher", "grenade", "scatter", "seeker", "rifle", "ravens", "tomb", "keg",
		"trap", "shovel", "shove", "hook", "wings", "swap", "plank", "skip"]
## Kinds that burst when they touch ground or a skeleton (no fuse).
const CONTACT := ["rocket", "seeker", "shard", "bomb", "tomb"]
## Kinds the skeleton aims (arm pose, aim cross).
const AIMED := ["rocket", "grenade", "seeker", "rifle", "hook", "dig"]

## Up to 9 crews since the quick / custom games (owner 2026-12-15: "insane 1 vs 7-8 computers").
const TEAM_NAMES := ["Bone Brigade", "Grave Diggers", "Rattlebones", "Crypt Kickers", "Marrow Gang", "Tomb Rats",
		"Skull Lords", "Night Howlers", "Ossuary Crew"]
const UNIT_NAMES := [
	["Femur", "Tibia", "Rattles", "Marrow"],
	["Ulna", "Sternum", "Skully", "Jawbone"],
	["Patella", "Ribsy", "Coccyx", "Clavicle"],
	["Radius", "Mandible", "Bonnie", "Spine"],
	["Hipster", "Knuckles", "Vertebra", "Pelvis"],
	["Scapula", "Phalanx", "Cranky", "Molar"],
	["Hyoid", "Talus", "Grin", "Socket"],
	["Carpal", "Fibula", "Hollow", "Sacrum"],
	["Ilium", "Rib Eye", "Dusty", "Tarsal"],
]

var terrain := Terrain.new()
var rng := RandomNumberGenerator.new()
var map_index := 0
var water_y := 930.0
var teams := []          # {name, cpu (0 = human, 1..3 = level), side, next}
var units := []          # see _new_unit
var projectiles := []    # {kind, w, pos, vel, fuse, owner, age, rest}
var phase := "intro"     # intro, aim, retreat, settle, over
var timer := TURN_TIME
var phase_t := 0.0
var calm_t := 0.0
var wind := 0.0
var turn_team := 0
var active := -1         # index into units
var weapon := "launcher"
var fuse := 3
var turn_no := 0
var winner := -2         # -2 playing, -1 draw, else side
var fired := false
var hurt_active := false
var events := []
# M1
var max_unlock := 99
# M2
var sudden_turn := SUDDEN_TURN   # a campaign mission may bring the rising sea sooner
# M3
var hold := false        # a watching phone online: the turn ends and resolves only on the driver's phone
var mines := []          # set Bone Traps: {pos, arm, fuse (-1 waiting), owner}
var crates := []         # M4: {pos, kind "hp"|"ammo", w (ammo crates: the weapon), air}
var crates_on := true    # a match may switch crates off (opts "crates": false)
var relics := []         # fossil skulls: {pos, r, gone}; saved with the match
## M4 mission goals besides "wipe them out" (opts "goal"), always for side 0 (you):
##   {"k": "protect", "vip": name}  your skeleton with that name must live (it falls: you lose)
##   {"k": "limit", "n": N}         win before your Nth turn is over, or lose
##   {"k": "survive", "n": N}       still standing when your Nth turn is over: you win
##   {"k": "relics", "n": N}        (after pack v6) break N fossil skulls: you win; too few left
##                                  for you (the foes broke them): you lose. "got" = yours broken
## "used" counts side 0's turns begun. {} = no goal.
var goal := {}
## Campaign with rival foe crews (owner 2026-12-15: "the other 2 teams only attacked me"): each foe crew is
## its own side, so they fight each other too; "solo" ends the match as soon as side 0 (you) is out,
## won by the side with the most health left, instead of letting the computers play on.
var solo := false
## CREATE GAME rules (owner 2026-12-15 "and other factors of the game"): wind strength (opts "wind": 0 off,
## 1 normal, 2 strong), fossil skulls on the map (opts "relics": false = none), limited weapons' ammo
## (opts "ammo": 2 = double); starting health is each team's "hp", sea rising "sudden", weapons unlock_upto.
var wind_k := 1.0
var sky := "night"         # SKIES; picked per battle (CREATE GAME "Sky"), saved with the match
var fog := 1               # 0 off, 1 light, 2 thick (CREATE GAME "Fog"); only drawn
var turn_time := TURN_TIME   # M4: ⚙ Options turn time (30 / 45 / 60 s; opts "turn_time"), saved with the match
var target := Vector2.INF    # the tapped world point for "target" weapons (INF = none yet)
var plank_deg := 0.0     # the Coffin Plank's tilt
var rifle_left := 0      # Rib Rifle shots left this turn after the first
var rope_swing := 0      # set each frame by the player / computer while on the Chain Hook
var rope_climb := 0
var fly_x := 0           # ... and while the Bat Wings are out
var fly_up := false

## team_cfg entries: name, cpu (0 = a person, 1-3 = computer level), side, color, and (M2, campaign)
## "crew" (this team's size, else per_team) and "hp" (each skeleton's starting health, else 100).
## opts (M2): "sudden" = the turn the sea starts rising (else SUDDEN_TURN).
func new_match(map_i: int, team_cfg: Array, per_team: int, seed_: int = -1, unlock_upto: int = 99, opts: Dictionary = {}) -> bool:
	events = []
	max_unlock = unlock_upto
	sudden_turn = int(opts.get("sudden", SUDDEN_TURN))
	mines = []
	crates = []
	crates_on = bool(opts.get("crates", true))
	turn_time = clampf(float(opts.get("turn_time", TURN_TIME)), 15.0, 120.0)
	solo = bool(opts.get("solo", false))
	goal = (opts.get("goal", {}) as Dictionary).duplicate()
	wind_k = [0.0, 1.0, 1.8][clampi(int(opts.get("wind", 1)), 0, 2)]
	if not goal.is_empty():
		goal["used"] = 0
		if goal.get("k", "") == "relics":
			goal["got"] = 0
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	map_index = clampi(map_i, 0, MAPS.size() - 1)
	var m: Dictionary = MAPS[map_index]
	water_y = m["water"]
	if not terrain.load_map(m["path"]):
		return false
	relics = _load_relics(map_index) if bool(opts.get("relics", true)) else []
	# the sky: as asked, else one from the seed without drawing from rng (the battle itself stays as it was)
	sky = str(opts.get("sky", ""))
	if not sky in SKIES:
		sky = SKIES[posmod(hash(str(rng.state) + ":" + str(map_index)), SKIES.size())]
	fog = clampi(int(opts.get("fog", 1)), 0, 2)
	teams = []
	units = []
	projectiles = []
	for i in team_cfg.size():
		var c: Dictionary = team_cfg[i]
		teams.append({"name": c.get("name", TEAM_NAMES[i % TEAM_NAMES.size()]), "cpu": int(c.get("cpu", 0)),
				"side": int(c.get("side", i)), "color": int(c.get("color", i)), "next": 0, "ammo": _full_ammo(),
				"owner": int(c.get("owner", 0)), "played": 0,   # M3: the online player number who plays it (0 = nobody / the host's computer)
				"hp0": int(c.get("hp", 100))})   # hp0: each skeleton's starting health (the health bar's full)
		var ak := clampi(int(opts.get("ammo", 1)), 1, 3)   # CREATE GAME "Ammo: Double"
		if ak > 1:
			var am: Dictionary = teams[-1]["ammo"]
			for w in am:
				am[w] = int(am[w]) * ak
	var sizes := []
	var total := 0
	for c in team_cfg:
		sizes.append(clampi(int(c.get("crew", per_team)), 1, 4))
		total += sizes[-1]
	var spots := terrain.spawn_spots(total, water_y, 150.0, rng)
	# spots.shuffle()  (used the global random: a seeded match could start differently each time)
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	var k := 0
	for n in 4:
		for t in teams.size():
			if n >= sizes[t]:
				continue
			var p: Vector2 = spots[k] if k < spots.size() else Vector2(200 + k * 120, 200)
			k += 1
			var u := _new_unit(t, UNIT_NAMES[t % UNIT_NAMES.size()][n % 4], p)
			u["hp"] = int(team_cfg[t].get("hp", 100))
			units.append(u)
	for u in units:
		u["facing"] = 1 if u["pos"].x < terrain.w / 2.0 else -1
	if goal.get("k", "") == "protect":   # your first skeleton takes the name and the halo
		for u in units:
			if int(teams[u["team"]]["side"]) == 0:
				u["name"] = str(goal.get("vip", "Bellkeeper"))
				u["vip"] = true
				break
	turn_team = rng.randi_range(0, teams.size() - 1)
	turn_no = 0
	winner = -2
	_new_wind()
	_begin_turn()
	return true

func _new_unit(team: int, name_: String, p: Vector2) -> Dictionary:
	return {"team": team, "name": name_, "pos": p, "vel": Vector2.ZERO, "hp": 100, "alive": true,
			"air": true, "facing": 1, "aim": 20.0, "walk_acc": 0.0, "turn_t": 0.0, "drowned": false,
			"rope": {}, "wings": 0.0, "dig": 0.0, "dig_dir": Vector2.RIGHT, "dig_cut": 0.0}

## A fresh crew's stock of the limited weapons.
func _full_ammo() -> Dictionary:
	var a := {}
	for w in WEAPONS:
		if int(WEAPONS[w]["ammo"]) >= 0:
			a[w] = int(WEAPONS[w]["ammo"])
	return a

# -- queries ----------------------------------------------------------------
func unit() -> Dictionary:
	return units[active] if active >= 0 and active < units.size() else {}

## How far p is from a skeleton's body: a stroke from 4 px over the feet to 20 px over them (the skull).
func _body_dist(p: Vector2, u: Dictionary) -> float:
	var f: Vector2 = u["pos"]
	var y := clampf(p.y, f.y - 20.0, f.y - 4.0)
	return p.distance_to(Vector2(f.x, y))

func centre(u: Dictionary) -> Vector2:
	return u["pos"] + Vector2(0, -UNIT_C)

func team_hp(t: int) -> int:
	var s := 0
	for u in units:
		if u["team"] == t and u["alive"]:
			s += maxi(0, u["hp"])
	return s

func alive_in(t: int) -> int:
	var n := 0
	for u in units:
		if u["team"] == t and u["alive"]:
			n += 1
	return n

func sudden_death() -> bool:
	return turn_no > sudden_turn

func is_cpu_turn() -> bool:
	return phase in ["intro", "aim"] and teams[turn_team]["cpu"] > 0

func can_act() -> bool:
	return phase == "aim" and not unit().is_empty() and unit()["alive"]

func can_move() -> bool:
	return phase in ["aim", "retreat"] and not unit().is_empty() and unit()["alive"] and not unit()["air"]

## In this match at all (campaign unlocks, M2).
func unlocked(w: String) -> bool:
	return WEAPONS.has(w) and int(WEAPONS[w]["unlock"]) <= max_unlock

## Uses left for the crew on the move (-1 = unlimited, 0 = none).
func ammo_left(w: String, t: int = -1) -> int:
	if not unlocked(w):
		return 0
	if int(WEAPONS[w]["ammo"]) < 0:
		return -1
	var team: int = turn_team if t < 0 else t
	return int(teams[team]["ammo"].get(w, 0))

func has_ammo(w: String) -> bool:
	return ammo_left(w) != 0

func _use_ammo(w: String) -> void:
	if int(WEAPONS[w]["ammo"]) >= 0:
		var a: Dictionary = teams[turn_team]["ammo"]
		a[w] = maxi(0, int(a.get(w, 0)) - 1)

func on_rope() -> bool:
	return not unit().is_empty() and not unit()["rope"].is_empty()

func flying() -> bool:
	return not unit().is_empty() and float(unit()["wings"]) > 0.0

func needs_target(w: String) -> bool:
	return WEAPONS[w].get("target", false)

## The Coffin Plank's two ends if placed at `at` (current tilt).
func plank_ends(at: Vector2) -> Array:
	var d := Vector2.from_angle(deg_to_rad(plank_deg)) * WEAPONS["plank"]["len"] / 2.0
	return [at - d, at + d]

func aim_dir(u: Dictionary) -> Vector2:
	var a := deg_to_rad(u["aim"])
	return Vector2(cos(a) * u["facing"], -sin(a))

func muzzle(u: Dictionary) -> Vector2:
	return centre(u) + aim_dir(u) * 16.0

# -- player actions -----------------------------------------------------------
func set_weapon(w: String) -> void:
	if not WEAPONS.has(w) or not phase in ["intro", "aim"] or not unlocked(w):
		return
	if rifle_left > 0 and weapon == "rifle":
		return            # the second Rib Rifle shot is still to come
	weapon = w

func set_target(p: Vector2) -> void:
	if phase in ["intro", "aim"]:
		target = p

func turn_plank(step_deg: float = 30.0) -> void:
	plank_deg = fposmod(plank_deg + step_deg, 180.0)

func set_fuse(f: int) -> void:
	fuse = clampi(f, 1, 5)

func aim_by(delta_deg: float) -> void:
	if not can_act():
		return
	var u := unit()
	u["aim"] = clampf(u["aim"] + delta_deg, -85.0, 89.0)

func set_aim(deg: float) -> void:
	if can_act():
		unit()["aim"] = clampf(deg, -85.0, 89.0)

func face(dir: int) -> void:
	if not can_move() or dir == 0:
		return
	var u := unit()
	if u["facing"] != dir:
		u["facing"] = dir
		u["turn_t"] = TURN_DELAY

## Walks the active skeleton; returns true while it actually moved.
func walk(dir: int, dt: float) -> bool:
	if not can_move() or dir == 0:
		return false
	var u := unit()
	if u["facing"] != dir:
		face(dir)
		return false
	if u["turn_t"] > 0.0:
		return false
	u["walk_acc"] += WALK_SPEED * dt
	var moved := false
	while u["walk_acc"] >= 1.0:
		u["walk_acc"] -= 1.0
		if not _step_walk(u, dir):
			u["walk_acc"] = 0.0
			break
		moved = true
		if u["air"]:
			break
	return moved

func jump() -> void:
	if on_rope():
		release()
		return
	if not can_move():
		return
	var u := unit()
	u["air"] = true
	u["vel"] = Vector2(JUMP_V.x * u["facing"], JUMP_V.y)
	u["pos"].y -= 2
	events.append({"t": "jump", "u": active})

## Launch speed for a power 0..1. Rockets (owner 2026-12-14: "full power on the rockets should make a
## rocket go off screen"): as before up to 60 %, then the top of the bar climbs to twice the speed,
## so a full-power Bone Launcher shot leaves the map (range ~4 map widths at 45°).
func launch_speed(w_id: String, power: float) -> float:
	var w: Dictionary = WEAPONS[w_id]
	var p := clampf(power, 0.08, 1.0)
	if w["kind"] == "rocket":
		p += pow(maxf(0.0, (p - 0.6) / 0.4), 2.0)
	return float(w["speed"]) * p

## Fires the chosen weapon; power 0..1.
func fire(power: float) -> void:
	if not can_act():
		return
	var u := unit()
	# on the Chain Hook FIRE lets go; with the Bat Wings out it folds them
	if on_rope():
		release()
		return
	if flying():
		u["wings"] = 0.0
		events.append({"t": "wings", "u": active, "on": false})
		return
	if not has_ammo(weapon):
		events.append({"t": "refused", "why": "ammo"})
		return
	var w: Dictionary = WEAPONS[weapon]
	var kind: String = w["kind"]
	if needs_target(weapon) and target == Vector2.INF:
		events.append({"t": "refused", "why": "target"})
		return
	match kind:
		"skip":
			_end_turn()
			return
		"rocket", "grenade", "seeker":
			var v: Vector2 = aim_dir(u) * launch_speed(weapon, power)
			var pr := {"kind": kind, "w": weapon, "pos": muzzle(u), "vel": v,
					"fuse": float(fuse), "owner": active, "age": 0.0, "rest": false}
			if kind == "seeker":
				pr["target"] = target
			projectiles.append(pr)
		"keg", "trap":
			# the keg is set down at the feet; a Bone Trap is tossed a little way ahead
			var p: Vector2 = u["pos"] + Vector2(10 * u["facing"], -8)
			var v0 := Vector2(30 * u["facing"], -40) if kind == "keg" else Vector2(130 * u["facing"], -150)
			projectiles.append({"kind": kind, "w": weapon, "pos": p, "vel": v0,
					"fuse": float(w.get("fuse", 99.0)), "owner": active, "age": 0.0, "rest": false})
		"melee":
			_shove(u, w)
		"rifle":
			_rifle_shot(u, w)
			if rifle_left == 0 and not fired_rifle_once:
				rifle_left = int(w["shots"]) - 1
				fired_rifle_once = true
				_use_ammo(weapon)
				events.append({"t": "fire", "u": active, "w": weapon})
				if rifle_left > 0:
					return        # the second shot: the turn goes on
			else:
				rifle_left -= 1
				events.append({"t": "fire", "u": active, "w": weapon})
				if rifle_left > 0:
					return
			fired = true
			phase = "retreat"
			phase_t = RETREAT
			return
		"strike":
			_strike(weapon, w)
		"dig":
			var a := deg_to_rad(clampf(u["aim"], -50.0, 50.0))
			u["dig"] = float(w["time"])
			u["dig_dir"] = Vector2(cos(a) * u["facing"], -sin(a))
			u["dig_cut"] = 0.0
			_use_ammo(weapon)
			events.append({"t": "fire", "u": active, "w": weapon})
			fired = true
			phase = "act"
			return
		"hook":
			_throw_hook(u, w)
			return
		"wings":
			u["wings"] = float(w["fuel"])
			u["air"] = true
			u["vel"] = Vector2(0, -80)
			u["pos"].y -= 2
			_use_ammo(weapon)
			events.append({"t": "wings", "u": active, "on": true})
			events.append({"t": "fire", "u": active, "w": weapon})
			return
		"swap":
			if not _swap(u):
				return
			phase_t = 0.4
			_use_ammo(weapon)
			events.append({"t": "fire", "u": active, "w": weapon})
			fired = true
			phase = "retreat"
			return
		"plank":
			if not _plank(u, w):
				return
	_use_ammo(weapon)
	events.append({"t": "fire", "u": active, "w": weapon})
	fired = true
	phase = "retreat"
	phase_t = float(w.get("retreat", RETREAT))

## Target weapons from a tap: sets the target and fires (power 1).
func fire_at(p: Vector2) -> void:
	set_target(p)
	fire(1.0)

var fired_rifle_once := false

## One Rib Rifle shot: a straight line from the muzzle; the first skeleton or
## ground it meets takes it (ground: a small bite).
func _rifle_shot(u: Dictionary, w: Dictionary) -> void:
	var d := aim_dir(u)
	var from := muzzle(u)
	var p := centre(u)
	var hit_u := -1
	var dist := -16.0   # (from the shooter's middle: a skeleton pressed against the muzzle is hit too)
	# Owner 2026-12-16 "rib rifle didn't hit the person at point blank range": only a 7 px circle round the
	# middle of a skeleton counted, and the line (aimed 20° up by default) passed over it at close range.
	# Now the whole body counts: a stroke from the shins to the skull (_body_dist).
	while dist < w["range"]:
		p += d * 3.0
		dist += 3.0
		if dist > 0.0 and (terrain.is_solid(p.x, p.y) or p.y > water_y):
			break
		for i in units.size():
			if i == active or not units[i]["alive"]:
				continue
			if _body_dist(p, units[i]) < UNIT_R + 1.5:
				hit_u = i
				break
		if hit_u >= 0:
			break
	events.append({"t": "shot", "from": from, "to": p, "u": active})
	if hit_u >= 0:
		var o: Dictionary = units[hit_u]
		_hurt(hit_u, int(w["dmg"]))
		o["air"] = true
		o["vel"] = d * 190.0 + Vector2(0, -90)
	elif terrain.is_solid(p.x, p.y):
		terrain.carve(p, w["r"])
		events.append({"t": "explode", "pos": p, "r": w["r"]})
		_hit_relics(p, w["r"])

## Raven Swarm / Tombstone Drop: drops from above the target.
func _strike(w_id: String, w: Dictionary) -> void:
	var n := int(w["drops"])
	var kind := "tomb" if w_id == "tomb" else "bomb"
	for k in n:
		var x: float = target.x + (k - (n - 1) / 2.0) * 34.0
		projectiles.append({"kind": kind, "w": w_id, "pos": Vector2(x, -60.0 - k * 26.0),
				"vel": Vector2(0, 140.0 if kind == "bomb" else 260.0), "fuse": 0.0, "owner": -1, "age": 0.0, "rest": false})
	events.append({"t": "strike", "w": w_id, "x": target.x})

func _throw_hook(u: Dictionary, w: Dictionary) -> void:
	var d := aim_dir(u)
	var from := centre(u)
	var p := from
	var dist := 0.0
	while dist < w["range"]:
		p += d * 3.0
		dist += 3.0
		if terrain.is_solid(p.x, p.y):
			u["rope"] = {"a": p, "len": maxf(20.0, from.distance_to(p) - 4.0)}
			u["air"] = true
			u["vel"] = Vector2.ZERO
			u["turn_t"] = 0.0
			events.append({"t": "hook", "u": active, "at": p})
			events.append({"t": "fire", "u": active, "w": "hook"})
			return
	events.append({"t": "hook_miss", "u": active, "to": p})

## Lets go of the Chain Hook: flies on with the swing's speed.
func release() -> void:
	var u := unit()
	if u.is_empty() or u["rope"].is_empty():
		return
	u["rope"] = {}
	u["air"] = true
	u["air_t"] = 0.0
	events.append({"t": "release", "u": active})

## Soul Swap: the skeleton appears at the target if it fits there.
func _swap(u: Dictionary) -> bool:
	var feet := target
	if feet.x < 8 or feet.x > terrain.w - 8 or feet.y < -200 or feet.y > water_y - 24.0 \
			or _body_hits(feet) or terrain.circle_hits(feet + Vector2(0, -UNIT_C), UNIT_R):
		events.append({"t": "refused", "why": "spot"})
		return false
	var from: Vector2 = u["pos"]
	u["pos"] = feet
	u["air"] = true
	u["vel"] = Vector2.ZERO
	u["air_t"] = 0.0
	events.append({"t": "swap", "u": active, "from": from, "to": feet})
	return true

## Coffin Plank: a wooden beam at the target, within reach, clear of skeletons.
func _plank(u: Dictionary, w: Dictionary) -> bool:
	if target.distance_to(centre(u)) > w["reach"] or target.y > water_y - 10.0:
		events.append({"t": "refused", "why": "far"})
		return false
	var ends := plank_ends(target)
	for o in units:
		if o["alive"] and Geometry2D.get_closest_point_to_segment(centre(o), ends[0], ends[1]).distance_to(centre(o)) < UNIT_R + PLANK_W:
			events.append({"t": "refused", "why": "spot"})
			return false
	terrain.fill_segment(ends[0], ends[1], PLANK_W, Terrain.WOOD)
	events.append({"t": "plank", "a": ends[0], "b": ends[1]})
	return true

func _shove(u: Dictionary, w: Dictionary) -> void:
	events.append({"t": "punch", "u": active})
	for i in units.size():
		var o: Dictionary = units[i]
		if i == active or not o["alive"]:
			continue
		var d: Vector2 = centre(o) - centre(u)
		if d.length() < w["reach"] and d.x * u["facing"] >= -4.0:
			_hurt(i, int(w["dmg"]))
			o["air"] = true
			o["vel"] = Vector2(270.0 * u["facing"], -210.0)

# -- the clock --------------------------------------------------------------
## Events from player actions since the last step are returned too.
func step(dt: float) -> Array:
	if phase == "over":
		_step_units(dt)
		return _take_events()
	dt = minf(dt, 0.05)
	match phase:
		"intro":
			phase_t -= dt
			if phase_t <= 0.0:
				phase = "aim"
		"aim":
			timer -= dt
			if timer <= 0.0:
				timer = 0.0
				if not hold:
					events.append({"t": "timeout"})
					_end_turn()
		"act":
			# the Shovel at work: no moving or firing until it's done
			var du := unit()
			if du.is_empty() or not du["alive"] or float(du["dig"]) <= 0.0:
				phase = "retreat"
				phase_t = 2.0
		"retreat":
			phase_t -= dt
			if phase_t <= 0.0 and projectiles.is_empty():
				_end_turn()
		"settle":
			phase_t += dt
			if projectiles.is_empty() and _all_still() and not _mine_ticking():
				calm_t += dt
				if calm_t > 0.45 and not hold:
					_resolve()
			else:
				calm_t = 0.0
				if phase_t > 12.0:
					projectiles = []          # safety net: a stuck shot never blocks the match
				if phase_t > 15.0:            # hard cap: whatever still moves is put to rest; the turn always ends
					for i in units.size():
						if units[i]["alive"] and units[i]["air"]:
							_rest(i)
					for c in crates:
						c["air"] = false
						c["pin"] = terrain.changes
					for m in mines:
						if m["fuse"] >= 0.0:
							m["fuse"] = 0.0
	var u := unit()
	if not u.is_empty() and u["turn_t"] > 0.0:
		u["turn_t"] -= dt
	_step_projectiles(dt)
	_step_units(dt)
	_step_mines(dt)
	_step_crates(dt)
	rope_swing = 0
	rope_climb = 0
	fly_x = 0
	fly_up = false
	return _take_events()

func _take_events() -> Array:
	var out := events
	events = []
	return out

func _all_still() -> bool:
	for u in units:
		if u["alive"] and u["air"]:
			return false
	for c in crates:
		if c["air"]:
			return false
	return true

func _end_turn() -> void:
	var u := unit()
	if not u.is_empty():
		if not u["rope"].is_empty():
			u["rope"] = {}
			u["air"] = true
		u["wings"] = 0.0
		u["dig"] = 0.0
	phase = "settle"
	calm_t = 0.0
	phase_t = 0.0

## Everything has stopped: dead skeletons fall, a winner is checked, next turn.
func _resolve() -> void:
	# sudden death: the sea rises between turns and takes whoever it reaches
	if turn_no >= sudden_turn:
		if turn_no == sudden_turn:
			events.append({"t": "sudden"})
		water_y -= RISE
		events.append({"t": "rise", "y": water_y})
		for i in units.size():
			if units[i]["alive"] and units[i]["pos"].y > water_y + 4.0:
				_drown(i)
	for i in units.size():
		var u: Dictionary = units[i]
		if u["alive"] and u["hp"] <= 0:
			u["alive"] = false
			u["hp"] = 0
			events.append({"t": "death", "u": i})
	if _goal_over():
		return
	var sides := {}
	for t in teams.size():
		if alive_in(t) > 0:
			sides[teams[t]["side"]] = true
	if sides.size() <= 1:
		phase = "over"
		winner = sides.keys()[0] if sides.size() == 1 else -1
		events.append({"t": "over", "winner": winner})
		return
	if solo and not sides.has(0):   # you are out: the strongest rival crew takes the night
		var best_hp := -1
		for sd in sides:
			var hp := 0
			for u in units:
				if u["alive"] and int(teams[u["team"]]["side"]) == int(sd):
					hp += int(u["hp"])
			if hp > best_hp:
				best_hp = hp
				winner = int(sd)
		phase = "over"
		events.append({"t": "over", "winner": winner})
		return
	_next_team()
	_new_wind()
	_drop_crate()
	_begin_turn()

## Sides take turns (M2: two foe crews on one side do not get twice the turns); a side
## with several crews moves the one that has played least ("played", kept in the save).
func _next_team() -> void:
	var side := int(teams[turn_team]["side"])
	var nxt := -1
	for k in range(1, teams.size() + 1):
		var t := (turn_team + k) % teams.size()
		if alive_in(t) > 0 and int(teams[t]["side"]) != side:
			nxt = t
			break
	if nxt < 0:   # only this side is left (the match is over anyway)
		return
	var best := nxt
	for t in teams.size():
		if alive_in(t) > 0 and teams[t]["side"] == teams[nxt]["side"] \
				and int(teams[t].get("played", 0)) < int(teams[best].get("played", 0)):
			best = t
	turn_team = best
	teams[turn_team]["played"] = int(teams[turn_team].get("played", 0)) + 1

func _begin_turn() -> void:
	var t: Dictionary = teams[turn_team]
	var mine := []
	for i in units.size():
		if units[i]["team"] == turn_team:
			mine.append(i)
	active = -1
	for k in mine.size():
		var i: int = mine[(t["next"] + k) % mine.size()]
		if units[i]["alive"]:
			active = i
			t["next"] = (mine.find(i) + 1) % mine.size()
			break
	turn_no += 1
	timer = turn_time
	if not goal.is_empty() and int(teams[turn_team]["side"]) == 0:
		goal["used"] = int(goal.get("used", 0)) + 1
	phase = "intro"
	phase_t = INTRO_TIME
	fired = false
	hurt_active = false
	rifle_left = 0
	fired_rifle_once = false
	target = Vector2.INF
	# owner 2026-12-15: "ALWAYS have the basic weapon selected, the bone launcher" (the computer's last
	# weapon used to stay picked for the player's turn). Was: kept unless skip / out of ammo.
	weapon = "launcher"
	events.append({"t": "turn", "u": active})

func _new_wind() -> void:
	wind = clampf(rng.randfn(0.0, 0.45 * wind_k), -1.0, 1.0)   # (wind_k 0: calm all match)
	wind = snappedf(wind, 0.05)

# -- units -------------------------------------------------------------------
func _body_hits(feet: Vector2) -> bool:
	for k in [0, 4, 8, 12, 16, 20]:
		if terrain.is_solid(feet.x, feet.y - k):
			return true
	for k in [7, 13, 18]:
		if terrain.is_solid(feet.x - 4, feet.y - k) or terrain.is_solid(feet.x + 4, feet.y - k):
			return true
	return false

func _step_walk(u: Dictionary, dir: int) -> bool:
	var nx: float = u["pos"].x + dir
	var y: float = u["pos"].y
	if nx < 2 or nx > terrain.w - 3:
		return false
	for up in range(0, CLIMB + 1):
		var ny := y - up
		if _body_hits(Vector2(nx, ny)):
			continue
		var fy := ny
		var d := 0
		while d < CLIMB and not terrain.is_solid(nx, fy + 1):
			fy += 1
			d += 1
		u["pos"] = Vector2(nx, fy)
		if not terrain.is_solid(nx, fy + 1):
			u["air"] = true
			u["vel"] = Vector2(dir * WALK_SPEED, 0)
		return true
	return false

## Standing on something: ground under the feet, or the body wedged against
## a slope (so a skeleton on a steep bank rests instead of bouncing forever).
func _on_ground(u: Dictionary) -> bool:
	var p: Vector2 = u["pos"]
	for dx in [0, -3, 3, -6, 6]:
		if terrain.is_solid(p.x + dx, p.y + 1) or terrain.is_solid(p.x + dx, p.y + 3):
			return true
	return false

func _wedged(u: Dictionary) -> bool:
	return terrain.circle_hits(centre(u) + Vector2(0, 2), UNIT_R + 1.0)

func _step_units(dt: float) -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"]:
			continue
		if u["pos"].y > water_y + 4.0:
			_drown(i)
			continue
		if float(u["dig"]) > 0.0:
			_step_dig(i, u, dt)
			continue
		if not u["rope"].is_empty():
			_step_rope(i, u, dt)
			continue
		if not u["air"]:
			# put to rest by a safety net (pin = the ground as it was then): stays until the ground changes
			if not _on_ground(u) and not _wedged(u) and int(u.get("pin", -1)) != terrain.changes:
				u["air"] = true
				u["vel"] = Vector2.ZERO
			continue
		u["air_t"] = u.get("air_t", 0.0) + dt
		if u["air_t"] > 10.0 or (u["air_t"] > 6.0 and u["vel"].length() < 60.0):
			# safety net: never wait forever on a skeleton that can't settle (owner 2026-12-15: one thrown
			# skeleton spun on the spot forever and the turn never ended: it was put down here, found no
			# floor next frame, went back up, 6 s later the same, ... now it stays put and lands for the view)
			_rest(i)
			continue
		u["vel"].y += GRAVITY * dt
		if float(u["wings"]) > 0.0 and i == active:
			u["vel"].x = clampf(u["vel"].x + fly_x * WING_STEER * dt, -190.0, 190.0)
			if fly_up:
				u["vel"].y -= WING_LIFT * dt
				u["wings"] = maxf(0.0, float(u["wings"]) - dt)
				if float(u["wings"]) <= 0.0:
					events.append({"t": "wings", "u": i, "on": false})
			u["vel"].y = maxf(u["vel"].y, -230.0)
			u["vel"].x *= 1.0 - 0.6 * dt
			u["air_t"] = 0.0
		var v: Vector2 = u["vel"]
		var n := int(ceil(v.length() * dt)) + 1
		var h := dt / n
		for s in n:
			var np: Vector2 = u["pos"] + u["vel"] * h
			var c := np + Vector2(0, -UNIT_C)
			if terrain.circle_hits(c, UNIT_R):
				var nrm := terrain.normal_at(c, UNIT_R + 2.0)
				if nrm.y < -0.55 and u["vel"].y > 0.0:
					_land(i)
				else:
					u["vel"] = u["vel"].bounce(nrm) * 0.35
					if u["vel"].length() < 25.0:
						_land(i)
				break
			u["pos"] = np
		_unstick(u)
		if u["air"] and (u["pos"].y > water_y or u["pos"].x < -150 or u["pos"].x > terrain.w + 150):
			_drown(i)

## On the Chain Hook: a pendulum round the anchor. Swing pushes sideways,
## climb shortens / lengthens the chain; ground knocks the swing back.
func _step_rope(i: int, u: Dictionary, dt: float) -> void:
	var r: Dictionary = u["rope"]
	var a: Vector2 = r["a"]
	if not terrain.is_solid(a.x, a.y) and not terrain.is_solid(a.x, a.y - 2) and not terrain.is_solid(a.x, a.y + 2):
		release()            # the ground it hung from was blown away
		return
	if i == active:
		r["len"] = clampf(r["len"] + rope_climb * ROPE_CLIMB * dt, 18.0, WEAPONS["hook"]["range"])
	u["vel"].y += GRAVITY * dt
	var c: Vector2 = centre(u)
	var radial: Vector2 = (c - a).normalized() if c.distance_to(a) > 0.5 else Vector2.DOWN
	var tangent := Vector2(-radial.y, radial.x)
	if i == active and rope_swing != 0:
		u["vel"] += tangent * signf(tangent.x) * rope_swing * ROPE_SWING * dt
	u["vel"] *= 1.0 - 0.15 * dt
	var n := int(ceil(u["vel"].length() * dt / 2.0)) + 1
	var h := dt / n
	for k in n:
		var nc: Vector2 = c + u["vel"] * h
		var d := nc - a
		if d.length() > r["len"]:
			nc = a + d.normalized() * r["len"]
			var rad := d.normalized()
			u["vel"] -= rad * maxf(0.0, u["vel"].dot(rad))   # the chain only pulls
		if terrain.circle_hits(nc, UNIT_R):
			var nrm := terrain.normal_at(nc, UNIT_R + 2.0)
			u["vel"] = u["vel"].bounce(nrm) * 0.3
			break
		c = nc
	u["pos"] = c + Vector2(0, UNIT_C)
	u["air"] = true
	u["air_t"] = 0.0

## The Shovel: the skeleton walks into the ground along dig_dir, cutting a
## tunnel ahead of itself (a bite every 0.12 s keeps the uploads few).
func _step_dig(i: int, u: Dictionary, dt: float) -> void:
	u["dig"] = maxf(0.0, float(u["dig"]) - dt)
	u["dig_cut"] -= dt
	var d: Vector2 = u["dig_dir"]
	if u["dig_cut"] <= 0.0:
		u["dig_cut"] = 0.12
		var at: Vector2 = centre(u) + d * 9.0
		terrain.carve(at, 13.0)
		events.append({"t": "dig", "pos": at})
		_hit_relics(at, 13.0)
	var np: Vector2 = u["pos"] + d * DIG_SPEED * dt
	if np.x > 4 and np.x < terrain.w - 4 and not terrain.circle_hits(np + Vector2(0, -UNIT_C), UNIT_R - 2.0):
		u["pos"] = np
	u["air"] = false
	u["vel"] = Vector2.ZERO
	if float(u["dig"]) <= 0.0:
		u["air"] = not _on_ground(u)

## Set Bone Traps: fall with the ground, arm, then go off 0.6 s after anyone
## comes near (or when a blast reaches them).
func _step_mines(dt: float) -> void:
	var keep := []
	for m in mines:
		var p: Vector2 = m["pos"]
		if not terrain.is_solid(p.x, p.y + 2):
			p.y += 180.0 * dt
			m["pos"] = p
			if p.y > water_y:
				events.append({"t": "splash", "pos": Vector2(p.x, water_y)})
				continue
		m["arm"] = maxf(0.0, float(m["arm"]) - dt)
		if m["fuse"] < 0.0 and m["arm"] <= 0.0:
			for u in units:
				if u["alive"] and centre(u).distance_to(p + Vector2(0, -6)) < 24.0:
					m["fuse"] = 0.6
					events.append({"t": "trap_click", "pos": p})
					break
		if m["fuse"] >= 0.0:
			m["fuse"] -= dt
			if m["fuse"] <= 0.0:
				var w: Dictionary = WEAPONS["trap"]
				explode(p + Vector2(0, -4), w["r"], w["dmg"])
				continue
		keep.append(m)
	mines = keep

func _mine_ticking() -> bool:
	for m in mines:
		if m["fuse"] >= 0.0:
			return true
	return false

## Pushes a unit up out of ground that formed round it.
func _unstick(u: Dictionary) -> void:
	var k := 0
	while k < 24 and terrain.circle_hits(u["pos"] + Vector2(0, -UNIT_C), UNIT_R - 1.0):
		u["pos"].y -= 1
		k += 1

func _land(i: int) -> void:
	var u: Dictionary = units[i]
	var vy: float = u["vel"].y
	var k := 0
	while k < 14 and not terrain.is_solid(u["pos"].x, u["pos"].y + 1):
		u["pos"].y += 1
		k += 1
		if _body_hits(u["pos"]):
			u["pos"].y -= 1
			break
	if not _on_ground(u) and not (_wedged(u) and u["vel"].length() < 40.0):
		# no floor where it touched down: slide on. Four misses in a row = it is caught on something
		# (the owner's endless spin, 2026-12-15): put it down there.
		u["land_miss"] = int(u.get("land_miss", 0)) + 1
		if int(u["land_miss"]) >= 4:
			_rest(i)
			return
		u["vel"] = Vector2(u["vel"].x * 0.5, 30.0)
		return
	u["air"] = false
	u["vel"] = Vector2.ZERO
	u["air_t"] = 0.0
	u.erase("pin")
	u["land_miss"] = 0
	if float(u["wings"]) > 0.0:
		u["wings"] = 0.0          # wings fold on landing; a flown landing never hurts
		events.append({"t": "wings", "u": i, "on": false})
		vy = minf(vy, SAFE_FALL)
	var hard := vy > SAFE_FALL
	events.append({"t": "land", "u": i, "hard": hard})
	if hard:
		_hurt(i, mini(40, int((vy - SAFE_FALL) * 0.12) + 4))

## Puts a skeleton down where it is (safety nets): still, landed for the view, and pinned so it
## stays down until the ground round it changes.
func _rest(i: int) -> void:
	var u: Dictionary = units[i]
	u["air"] = false
	u["vel"] = Vector2.ZERO
	u["air_t"] = 0.0
	u["pin"] = terrain.changes
	u["land_miss"] = 0
	if not u["rope"].is_empty():
		u["rope"] = {}
	u["wings"] = 0.0
	events.append({"t": "land", "u": i, "hard": false})

func _drown(i: int) -> void:
	var u: Dictionary = units[i]
	u["rope"] = {}
	u["wings"] = 0.0
	u["dig"] = 0.0
	u["alive"] = false
	u["hp"] = 0
	u["drowned"] = true
	events.append({"t": "splash", "pos": Vector2(u["pos"].x, water_y), "u": i})
	events.append({"t": "death", "u": i})
	if i == active and phase in ["aim", "intro"]:
		_end_turn()

func _hurt(i: int, n: int) -> void:
	if n <= 0:
		return
	var u: Dictionary = units[i]
	u["hp"] -= n
	events.append({"t": "damage", "u": i, "n": n})
	if i == active and phase in ["aim", "intro"]:
		hurt_active = true
		_end_turn()

# -- projectiles ------------------------------------------------------------
func _step_projectiles(dt: float) -> void:
	var keep := []
	for p in projectiles:
		if _step_projectile(p, dt, true):
			keep.append(p)
	projectiles = keep

## One projectile tick. `live` false = a dry run for the computer's aim
## (no blasts, returns false when it would have burst; p["hit"] = where).
func _step_projectile(p: Dictionary, dt: float, live: bool) -> bool:
	p["age"] += dt
	var kind: String = p["kind"]
	var w: Dictionary = WEAPONS[p["w"]]
	if kind in ["grenade", "keg"]:
		p["fuse"] -= dt
		if p["fuse"] <= 0.0:
			return _burst(p, p["pos"], live)
	if p["age"] > 9.0:
		return _burst(p, p["pos"], live)       # nothing flies for ever
	if p["rest"]:
		if kind == "trap":
			# a Bone Trap that has settled becomes a set trap (stays between turns)
			if live:
				mines.append({"pos": p["pos"], "arm": float(w["arm"]), "fuse": -1.0, "owner": p["owner"]})
				events.append({"t": "trap_set", "pos": p["pos"]})
			p["hit"] = null
			return false
		if not terrain.is_solid(p["pos"].x, p["pos"].y + 4):
			p["rest"] = false
		else:
			return true
	if kind == "seeker" and p["age"] > 0.45 and p.get("target", Vector2.INF) != Vector2.INF:
		# homing: no gravity, no wind; turns toward the target at up to 3.4 rad/s
		var want: Vector2 = (p["target"] - p["pos"]).normalized()
		var spd := maxf(p["vel"].length(), 420.0)
		var cur: Vector2 = p["vel"].normalized()
		var ang := cur.angle_to(want)
		var turn := clampf(ang, -3.4 * dt, 3.4 * dt)
		p["vel"] = cur.rotated(turn) * minf(spd + 200.0 * dt, 700.0)
	elif kind == "tomb":
		p["vel"].y += GRAVITY * 1.4 * dt
	else:
		p["vel"].y += GRAVITY * dt
	if kind in ["rocket", "bomb"] or (kind == "seeker" and p["age"] <= 0.45):
		p["vel"].x += wind * WIND_ACC * dt
	var n := int(ceil(p["vel"].length() * dt / (1.5 if live else 3.0))) + 1   # dry runs: coarser, twice as cheap
	var h := dt / n
	for s in n:
		var np: Vector2 = p["pos"] + p["vel"] * h
		if kind in CONTACT:
			if terrain.is_solid(np.x, np.y) or _hits_unit(np, p["owner"], p["age"]):
				return _burst(p, np, live)
		elif terrain.is_solid(np.x, np.y):
			var nrm := terrain.normal_at(np, 4.0)
			var bounce: float = 0.2 if kind in ["keg", "trap"] else w.get("bounce", 0.5)
			var speed: float = p["vel"].length()
			p["vel"] = p["vel"].bounce(nrm) * bounce
			if live and speed > 90.0:
				events.append({"t": "bounce", "pos": np})
			if p["vel"].length() < 22.0 and nrm.y < -0.4:
				p["vel"] = Vector2.ZERO
				p["rest"] = true
			break
		p["pos"] = np
	var q: Vector2 = p["pos"]
	if q.y > water_y or q.x < -300 or q.x > terrain.w + 300:
		if live:
			events.append({"t": "splash", "pos": Vector2(q.x, water_y)})
		p["hit"] = null
		return false
	return true

func _hits_unit(pos: Vector2, owner: int, age: float) -> bool:
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"] or (i == owner and age < 0.25):
			continue
		if pos.distance_to(centre(u)) < UNIT_R + 3.0:
			return true
	return false

func _burst(p: Dictionary, at: Vector2, live: bool) -> bool:
	p["hit"] = at
	if live:
		var w: Dictionary = WEAPONS[p["w"]]
		if p["kind"] == "shard":
			explode(at, w["shard_r"], w["shard_dmg"])
		else:
			explode(at, w["r"], w["dmg"])
		if p["kind"] == "tomb":
			# the headstone stays standing in its crater
			var base := Vector2(at.x, at.y + w["r"] * 0.55)
			terrain.fill_rect(Rect2(base.x - 10, base.y - 30, 20, 30), Terrain.STONE)
			terrain.fill_circle(base + Vector2(0, -30), 10.0, Terrain.STONE)
		if w.has("shards") and p["kind"] == "grenade":
			events.append({"t": "shards", "pos": at})
			for k in int(w["shards"]):
				var a := deg_to_rad(-90.0 + (k - (int(w["shards"]) - 1) / 2.0) * 26.0 + rng.randf_range(-8.0, 8.0))
				projectiles.append({"kind": "shard", "w": p["w"], "pos": at + Vector2(0, -6),
						"vel": Vector2(cos(a), sin(a)) * rng.randf_range(260.0, 360.0), "fuse": 0.0,
						"owner": -1, "age": 0.0, "rest": false})
	return false

func explode(at: Vector2, r: float, dmg: float) -> void:
	terrain.carve(at, r)
	events.append({"t": "explode", "pos": at, "r": r})
	var reach := r * 1.35
	for i in units.size():
		var u: Dictionary = units[i]
		if not u["alive"]:
			continue
		var d: Vector2 = centre(u) - at
		var dist := d.length()
		if dist >= reach:
			continue
		var k := 1.0 - dist / reach
		_hurt(i, int(ceil(dmg * k)))
		var dir := d.normalized() if dist > 0.5 else Vector2.UP
		dir = (dir + Vector2(0, -0.55)).normalized()
		u["air"] = true
		u["vel"] = dir * (dmg * 6.5 * k + 70.0)
		u["land_miss"] = 0
	for p in projectiles:
		var d2: Vector2 = p["pos"] - at
		if d2.length() < reach:
			p["rest"] = false
			p["vel"] += (d2.normalized() if d2.length() > 0.5 else Vector2.UP) * 260.0 * (1.0 - d2.length() / reach)
	for m in mines:
		if m["fuse"] < 0.0 and (m["pos"] as Vector2).distance_to(at) < reach:
			m["fuse"] = 0.35        # a blast sets set traps off
	_hit_relics(at, r)
	var gone := []
	for c in crates:
		if (c["pos"] as Vector2).distance_to(at) < r + CRATE_R:
			gone.append(c)
	for c in gone:   # taken out first, so a crate's own blast can't break it twice
		crates.erase(c)
		events.append({"t": "crate_break", "pos": c["pos"], "kind": c["kind"]})
	for c in gone:
		if c["kind"] == "ammo":
			explode(c["pos"] + Vector2(0, -CRATE_R), CRATE_BLAST[0], CRATE_BLAST[1])

## Where a shot would burst (null = lost in the sea), for the computer.
func predict(w: String, from: Vector2, vel: Vector2, fuse_s: float, owner: int, aim_at: Vector2 = Vector2.INF) -> Variant:
	var wd: Dictionary = WEAPONS[w]
	var kind: String = wd["kind"]
	if kind == "strike":
		kind = "tomb" if w == "tomb" else "bomb"
	var p := {"kind": kind, "w": w, "pos": from, "vel": vel, "fuse": fuse_s, "owner": owner,
			"age": 0.0, "rest": false, "target": aim_at}
	var t := 0.0
	while t < 6.0:
		if not _step_projectile(p, 1.0 / 24.0, false):
			return p.get("hit")
		t += 1.0 / 24.0
	return p["pos"]

## The flight of the active skeleton's shot at this power, as points (the Easy aim arc, owner 2026-12-16:
## "on easy add a projectile arc"); empty for weapons that don't fly. Ends where it would burst, or after max_t.
func aim_path(power: float, max_t: float = 1.8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if active < 0 or active >= units.size():
		return pts
	var w: Dictionary = WEAPONS[weapon]
	var kind: String = w["kind"]
	if not kind in ["rocket", "grenade", "seeker"]:
		return pts
	var u := unit()
	var p := {"kind": kind, "w": weapon, "pos": muzzle(u), "vel": aim_dir(u) * launch_speed(weapon, power),
			"fuse": float(fuse), "owner": active, "age": 0.0, "rest": false, "target": target}
	pts.append(p["pos"])
	var t := 0.0
	while t < max_t:
		var go := _step_projectile(p, 1.0 / 30.0, false)
		t += 1.0 / 30.0
		if not go:
			var h = p.get("hit")   # (null when it left the map)
			if h is Vector2:
				pts.append(h)
			break
		pts.append(p["pos"])
		if bool(p["rest"]):
			break
	return pts

# -- save / resume ----------------------------------------------------------
func to_dict() -> Dictionary:
	var us := []
	for u in units:
		us.append({"team": u["team"], "name": u["name"], "x": u["pos"].x, "y": u["pos"].y, "hp": u["hp"],
				"alive": u["alive"], "facing": u["facing"], "aim": u["aim"], "drowned": u["drowned"],
				"vip": u.get("vip", false)})
	var ms := []
	for m in mines:
		ms.append({"x": m["pos"].x, "y": m["pos"].y, "arm": m["arm"], "owner": m["owner"]})
	var cs := []
	for c in crates:
		cs.append({"x": c["pos"].x, "y": c["pos"].y, "kind": c["kind"], "w": c["w"], "air": c["air"]})
	var rs := []
	for rl in relics:
		rs.append([rl["pos"].x, rl["pos"].y, rl["r"], rl["gone"]])
	return {"v": 1, "map": map_index, "teams": teams.duplicate(true), "units": us, "turn_team": turn_team,
			"active": active, "wind": wind, "water": water_y, "weapon": weapon, "fuse": fuse, "turn_no": turn_no,
			"mines": ms, "max_unlock": max_unlock, "plank_deg": plank_deg, "sudden": sudden_turn, "winner": winner,
			"crates": cs, "crates_on": crates_on, "goal": goal, "turn_time": turn_time, "relics": rs, "solo": solo, "wind_k": wind_k,
			"sky": sky, "fog": fog,
			"solid": Marshalls.raw_to_base64(terrain.to_png()),
			"scorch": Marshalls.raw_to_base64(terrain.scorch_png())}

func from_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1:
		return false
	events = []
	map_index = int(d["map"])
	water_y = MAPS[clampi(map_index, 0, MAPS.size() - 1)]["water"]
	if not terrain.from_png(Marshalls.base64_to_raw(d["solid"]), Marshalls.base64_to_raw(d["scorch"])):
		return false
	teams = d["teams"]
	for t in teams:
		t["cpu"] = int(t["cpu"])
		t["side"] = int(t["side"])
		t["color"] = int(t["color"])
		t["next"] = int(t["next"])
		t["played"] = int(t.get("played", 0))
		t["owner"] = int(t.get("owner", 0))
		t["hp0"] = int(t.get("hp0", 100))
		var am: Dictionary = t.get("ammo", _full_ammo())   # M0 saves have none: a full stock
		for k in am:
			am[k] = int(am[k])
		t["ammo"] = am
	max_unlock = int(d.get("max_unlock", 99))
	plank_deg = float(d.get("plank_deg", 0.0))
	sudden_turn = int(d.get("sudden", SUDDEN_TURN))
	wind_k = float(d.get("wind_k", 1.0))
	sky = str(d.get("sky", "night")) if str(d.get("sky", "night")) in SKIES else "night"   # (saves from before: the old night sky)
	fog = clampi(int(d.get("fog", 1)), 0, 2)
	mines = []
	for m in d.get("mines", []):
		mines.append({"pos": Vector2(float(m["x"]), float(m["y"])), "arm": float(m["arm"]), "fuse": -1.0, "owner": int(m["owner"])})
	crates = []
	for c in d.get("crates", []):   # M3 and older saves: none
		crates.append({"pos": Vector2(float(c["x"]), float(c["y"])), "kind": str(c["kind"]), "w": str(c.get("w", "")), "air": bool(c.get("air", true))})   # landed ones stay landed (no landing again on every phone)
	crates_on = bool(d.get("crates_on", true))
	relics = []
	if d.get("relics") is Array:
		for e in d["relics"]:
			relics.append({"pos": Vector2(float(e[0]), float(e[1])), "r": float(e[2]), "gone": bool(e[3])})
	else:   # a save from before the fossil skulls: the map's, minus any already blown away
		relics = _load_relics(map_index)
		for rl in relics:
			rl["gone"] = not terrain.is_solid(rl["pos"].x, rl["pos"].y)
	turn_time = float(d.get("turn_time", TURN_TIME))
	solo = bool(d.get("solo", false))
	goal = d.get("goal", {}) if d.get("goal", {}) is Dictionary else {}
	if goal.has("used"):
		goal["used"] = int(goal["used"])
	if goal.has("n"):
		goal["n"] = int(goal["n"])
	if goal.has("got"):
		goal["got"] = int(goal["got"])
	units = []
	for e in d["units"]:
		var u := _new_unit(int(e["team"]), e["name"], Vector2(e["x"], e["y"]))
		u["hp"] = int(e["hp"])
		u["alive"] = e["alive"]
		u["facing"] = int(e["facing"])
		u["aim"] = float(e["aim"])
		u["drowned"] = e.get("drowned", false)
		if e.get("vip", false):
			u["vip"] = true
		units.append(u)
	projectiles = []
	turn_team = int(d["turn_team"])
	active = int(d["active"])
	wind = float(d["wind"])
	water_y = float(d.get("water", water_y))
	weapon = d.get("weapon", "launcher")
	fuse = int(d.get("fuse", 3))
	turn_no = int(d.get("turn_no", 1))
	rifle_left = 0
	fired_rifle_once = false
	target = Vector2.INF
	if not WEAPONS.has(weapon) or not has_ammo(weapon):
		weapon = "launcher"
	winner = int(d.get("winner", -2))
	timer = turn_time
	phase = "intro" if winner == -2 else "over"   # an online match handed over at its end
	phase_t = INTRO_TIME
	fired = false
	return true

# -- online (M3) --------------------------------------------------------------
## The skeleton on the move, small enough to send several times a second.
func live_state() -> Dictionary:
	var u := unit()
	if u.is_empty():
		return {}
	var d := {"turn": turn_no, "x": u["pos"].x, "y": u["pos"].y, "vx": u["vel"].x, "vy": u["vel"].y,
			"air": u["air"], "f": u["facing"], "aim": u["aim"], "w": weapon, "fuse": fuse, "pd": plank_deg,
			"timer": timer, "wings": u["wings"], "dig": u["dig"], "ddx": u["dig_dir"].x, "ddy": u["dig_dir"].y,
			"in": [rope_swing, rope_climb, fly_x, 1 if fly_up else 0]}
	if target != Vector2.INF:
		d["tx"] = target.x
		d["ty"] = target.y
	if not u["rope"].is_empty():
		d["ra"] = [u["rope"]["a"].x, u["rope"]["a"].y, u["rope"]["len"]]
	return d

## A watching phone takes the driver's skeleton as it is now; false if it is another turn's.
func apply_live(d: Dictionary) -> bool:
	var u := unit()
	if u.is_empty() or int(d.get("turn", -1)) != turn_no or phase in ["settle", "over"]:
		return false
	u["pos"] = Vector2(float(d["x"]), float(d["y"]))
	u["vel"] = Vector2(float(d["vx"]), float(d["vy"]))
	u["air"] = bool(d["air"])
	u["facing"] = int(d["f"])
	u["aim"] = float(d["aim"])
	u["turn_t"] = 0.0
	u["wings"] = float(d.get("wings", 0.0))
	u["dig"] = float(d.get("dig", 0.0))
	u["dig_dir"] = Vector2(float(d.get("ddx", 1.0)), float(d.get("ddy", 0.0)))
	var ra = d.get("ra")
	u["rope"] = {"a": Vector2(float(ra[0]), float(ra[1])), "len": float(ra[2])} if ra is Array and ra.size() == 3 else {}
	if WEAPONS.has(str(d.get("w", ""))):
		weapon = str(d["w"])
	fuse = clampi(int(d.get("fuse", fuse)), 1, 5)
	plank_deg = float(d.get("pd", plank_deg))
	target = Vector2(float(d["tx"]), float(d["ty"])) if d.has("tx") else Vector2.INF
	timer = float(d.get("timer", timer))
	if phase == "intro":
		phase = "aim"
	return true

# -- fossil skulls ----------------------------------------------------------------
## The map's fossil skulls from <map>.json (none if the file is missing).
func _load_relics(mi: int) -> Array:
	var out := []
	var path := str(MAPS[clampi(mi, 0, MAPS.size() - 1)]["path"]).get_basename() + ".json"
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary and d.get("skulls") is Array:
		for e in d["skulls"]:
			if e is Array and e.size() >= 3:
				out.append({"pos": Vector2(float(e[0]), float(e[1])), "r": float(e[2]), "gone": false})
	return out

## A blast / bite of radius r at `at`: any skull it reaches breaks and pays out.
func _hit_relics(at: Vector2, r: float) -> void:
	for k in relics.size():
		var rl: Dictionary = relics[k]
		if rl["gone"] or (rl["pos"] as Vector2).distance_to(at) > r + float(rl["r"]) * 0.6:
			continue
		rl["gone"] = true
		var team := -1
		if active >= 0 and active < units.size():
			team = int(units[active]["team"])
		var ev := {"t": "relic", "pos": rl["pos"], "team": team, "u": active, "w": "", "n": 0}
		if team >= 0 and goal.get("k", "") == "relics" and int(teams[team]["side"]) == 0:
			goal["got"] = int(goal.get("got", 0)) + 1
		if team >= 0:
			var pool := []
			for id in WEAPON_ORDER:
				if unlocked(id) and int(WEAPONS[id]["ammo"]) > 0:
					pool.append(id)
			if not pool.is_empty():
				var w: String = pool[(turn_no + k) % pool.size()]
				var a: Dictionary = teams[team]["ammo"]
				a[w] = int(a.get(w, 0)) + RELIC_AMMO
				ev["w"] = w
				ev["n"] = RELIC_AMMO
			elif units[active]["alive"]:
				units[active]["hp"] = int(units[active]["hp"]) + RELIC_HP
				ev["n"] = RELIC_HP
		events.append(ev)

## Fossil skulls still in the ground (for the view's glow and the computer).
func relics_left() -> Array:
	var out := []
	for rl in relics:
		if not rl["gone"]:
			out.append(rl)
	return out

# -- crates (M4) ----------------------------------------------------------------
## Between turns: maybe a crate drifts down somewhere over dry land.
func _drop_crate() -> void:
	if not crates_on or crates.size() >= CRATE_MAX or rng.randf() >= CRATE_CHANCE:
		return
	var x := 0.0
	var ok := false
	for k in 12:   # a column with ground above the sea
		x = rng.randf_range(80.0, terrain.w - 80.0)
		var top := _surface(x)
		if top < water_y - 20.0:
			ok = true
			break
	if not ok:
		return
	var kind := "hp" if rng.randf() < 0.5 else "ammo"
	var w := ""
	if kind == "ammo":
		var pool := []
		for id in WEAPON_ORDER:
			if unlocked(id) and int(WEAPONS[id]["ammo"]) > 0:
				pool.append(id)
		if pool.is_empty():
			kind = "hp"
		else:
			w = pool[rng.randi_range(0, pool.size() - 1)]
	var c := {"pos": Vector2(x, -30.0), "kind": kind, "w": w, "air": true}
	crates.append(c)
	events.append({"t": "crate", "pos": c["pos"], "kind": kind})

## The first solid pixel from the top in a column (terrain.w wide; INF = none).
func _surface(x: float) -> float:
	var y := 0.0
	while y < water_y:
		if terrain.circle_hits(Vector2(x, y), 1.0):
			return y
		y += 4.0
	return INF

func _step_crates(dt: float) -> void:
	var lost := []
	for c in crates:
		var p: Vector2 = c["pos"]
		if not c["air"]:
			if not _crate_floor(p) and int(c.get("pin", -1)) != terrain.changes:   # its ground was blown away
				c["air"] = true
			else:
				continue
		var np := p + Vector2(0, CRATE_FALL * dt)
		if _crate_floor(np):   # the same test both ways, so a crate never flickers between landed and falling
			c["air"] = false
			c["pos"] = np   # on the floor it found (the stay test then finds it too)
			events.append({"t": "crate_land", "pos": np})
		else:
			c["pos"] = np
			if np.y > water_y + 10.0:
				lost.append(c)
	for c in lost:
		crates.erase(c)
		events.append({"t": "splash", "pos": c["pos"]})
	# a skeleton touching a crate takes it
	var taken := []
	for c in crates:
		for i in units.size():
			var u: Dictionary = units[i]
			if u["alive"] and centre(u).distance_to(c["pos"] + Vector2(0, -CRATE_R)) < UNIT_R + CRATE_R + 4.0:
				taken.append(c)
				_take_crate(i, c)
				break
	for c in taken:
		crates.erase(c)

## Ground within 3 px under a crate's bottom middle (pos), or under either bottom corner.
func _crate_floor(p: Vector2) -> bool:
	for dx in [0.0, -6.0, 6.0]:
		for dy in [1.0, 3.0]:
			if terrain.is_solid(p.x + dx, p.y + dy):
				return true
	return false

func _take_crate(i: int, c: Dictionary) -> void:
	var u: Dictionary = units[i]
	if c["kind"] == "hp":
		u["hp"] = int(u["hp"]) + CRATE_HP
		events.append({"t": "pickup", "u": i, "kind": "hp", "n": CRATE_HP})
	else:
		var a: Dictionary = teams[u["team"]]["ammo"]
		a[c["w"]] = int(a.get(c["w"], 0)) + 1
		events.append({"t": "pickup", "u": i, "kind": "ammo", "w": c["w"], "n": 1})

# -- mission goals (M4) ----------------------------------------------------------
## Your turns left under a "limit" / "survive" goal (-1: no such goal).
func goal_turns_left() -> int:
	if not goal.get("k", "") in ["limit", "survive"]:
		return -1
	return maxi(0, int(goal["n"]) - int(goal.get("used", 0)))

## Fossil skulls your side has broken under a "relics" goal.
func relics_got() -> int:
	return int(goal.get("got", 0))

## Checked as a turn resolves (deaths done): ends the match when the goal decides it.
func _goal_over() -> bool:
	var k: String = goal.get("k", "")
	if k == "":
		return false
	var mine := 0
	var foes := 0
	for t in teams.size():
		if int(teams[t]["side"]) == 0:
			mine += alive_in(t)
		else:
			foes += alive_in(t)
	var w := -2
	if k == "protect":
		for u in units:
			if u.get("vip", false) and not u["alive"]:
				w = 1
				events.append({"t": "goal", "k": "vip_lost"})
				break
	if k == "relics" and mine > 0:
		if relics_got() >= int(goal["n"]):
			w = 0
			events.append({"t": "goal", "k": "relics_won"})
		elif relics_got() + relics_left().size() < int(goal["n"]):
			w = 1
			events.append({"t": "goal", "k": "relics_lost"})
	if w == -2 and mine > 0 and foes > 0 and int(teams[turn_team]["side"]) == 0 and goal_turns_left() == 0:
		# your last turn is over
		if k == "limit":
			w = 1
			events.append({"t": "goal", "k": "time_up"})
		elif k == "survive":
			w = 0
			events.append({"t": "goal", "k": "held"})
	if w == -2:
		return false
	phase = "over"
	winner = w
	events.append({"t": "over", "winner": winner})
	return true
