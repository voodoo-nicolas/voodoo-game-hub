extends RefCounted

## Tank Clash (rebuilt 2026-11-30, owner: "a LOT like Amazonia, but tanks, and
## aiming to the sides allowed"): two tanks on hills across a valley take turns
## firing shells at each other. Hold and drag to aim: left / right turns the
## turret, up / down sets the barrel's elevation. Gravity bends the arc and the
## wind blows in any direction (along the line AND across it), so you aim to the
## side to beat a crosswind. Turret ×1.5, hull ×1, tracks ×0.6; shells also
## splash: a near miss still hurts. Rocks and walls block shots.
## Forked from Amazonia's engine (ancient_assassins_engine.gd): same fixed ticks,
## predict()/path() and the sliced CPU search, plus the yaw search it had locked.
## Pure simulation in metres (x = sideways, y = up, z = from tank 0 towards tank 1).

const DT := 1.0 / 120.0
const SUB := 3
const MAX_HP := 120
const WIND_MAX := 2.2           # m/s² at the strongest, times the shell's wind factor
## The tank (metres, from the ground under its centre): hull box, turret dome, tracks.
const HULL := Vector3(2.4, 0.7, 3.2)      # width, height (from TRACK_H), length
const TRACK_H := 0.45
const TURRET_Y := 1.15 + 0.3              # turret centre height
const TURRET_R := 0.62
const MUZZLE_Y := 1.5
const ZONE_MULT := {"turret": 1.5, "hull": 1.0, "tracks": 0.6}
const SPLASH_R := 2.6           # a shell bursting this close still hurts (falls off with distance)
const SPLASH_MAX := 0.45        # at the edge of the tank, splash = 45% of a hull hit
## speed m/s, gravity, wind factor, damage, ammo (-1 = unlimited), splash factor.
const WEAPONS := [
	{"name": "Shell", "speed": 38.0, "g": 9.8, "wind": 1.0, "dmg": 30, "ammo": -1, "splash": 1.0},
	{"name": "Heavy Shell", "speed": 35.0, "g": 9.8, "wind": 0.45, "dmg": 44, "ammo": 2, "splash": 1.5},
	{"name": "Dart", "speed": 46.0, "g": 7.0, "wind": 1.6, "dmg": 24, "ammo": 3, "splash": 0.4},
	{"name": "Cluster Bomb", "speed": 35.0, "g": 9.8, "wind": 0.8, "dmg": 20, "ammo": 0, "splash": 0.9, "cluster": true},
]
## Cluster Bomb (Shop, owner 2026-12-01): one per fight once bought; where it lands it
## scatters 3 + rank bomblets in a ring (a fixed pattern, the same on both phones).
const BOMBLET_DMG := 6
const BOMBLET_R := 2.4          # the ring of bomblets around the impact
## UAV (Shop, owner 2026-12-01): sent with your shot, a drone flies over after it lands
## and strikes the enemy for DRONE_DMG + rank (armour and flares don't stop it).
const DRONE_DMG := 5
const DRONES_PER_FIGHT := 2
## Map styles: 0 = open valley, 1 = rocks in the valley, 2 = a ridge to fire over.
const STYLES := 3
## The land (owner 2026-12-09: "more realistic land, NO straight lines"): rolling
## ground from a seeded integer-hash noise (the same on every phone), each tank's hill
## a round plateau easing down into it. Shells burst where they meet ground_h().
const GROUND_AMP := 1.4
const HILL_SLOPE := 8.0         # metres from a plateau's edge down to the valley
## Distance between the tanks (owner 2026-12-09: "more space"; was 32..42, shells got faster to match).
## Doubled again the same day (owner: "maybe double or triple"): 46..56 -> 95..115 m.
const DIST_RANGE := [95.0, 115.0]
## Flights got ~2x longer and wind drift grows with the square of the time, so the
## wind is scaled down to keep its pull about what it was at 32..42 m.
const WIND_SCALE := 0.35
const PITCH_RANGE := [-8.0, 75.0]
const YAW_RANGE := [-30.0, 30.0]

var hills: Array = []          # {"x", "z", "r", "top"}: the flat-topped hill each tank sits on
var blocks: Array = []         # {"x", "z", "r", "top", "kind": "rock"|"ridge"|"wall"}
var style: int = 0
var tanks: Array = []          # {"x", "y", "z", "hp", "ammo": [..], "weapon", "pow", "armor", "skin"}
var aim: Array = []            # per tank: [yaw tenths (+ = right), pitch tenths]
var turn: int = 0
var winner: int = -1
var seed_: int = 0
var shots: int = 0
var wind := Vector2.ZERO       # x = across (+ = to tank 0's right), y = along (+ = from tank 0 towards tank 1)
var wind_max: float = WIND_MAX
var shot: Dictionary = {}      # {"p", "prev", "v", "w", "owner", "age", "trail"}
var last_hit: Dictionary = {}
var last: Array = [{}, {}]     # per tank: {"yaw", "pitch", "w", "pts", "end"} of its previous shot
var rng := RandomNumberGenerator.new()
var acc: float = 0.0
var ground_top: float = 0.0    # no ground is higher than this (skips ground_h() up in the air)

## opts: "dist", "style", "wind_max", "hp" ([a, b]), "pow" / "armor" ([a, b] %),
## "extra" ([[heavy, dart], [heavy, dart]] more limited shells, Shop), "flares" ([a, b]),
## "paint" ([a, b]: tank_clash_world.gd PAINTS index), "cluster" / "uav" ([a, b] Shop ranks),
## "graffiti" / "flag" ([a, b]: tank_clash_world.gd GRAFFITI / FLAGS index, looks only).
## Flares (Shop, owner 2026-11-30): armed with your shot, the flare decoys the enemy's
## next shell: a direct hit on you bursts on the flare instead (splash still hurts).
func reset(p_seed: int = -1, opts: Dictionary = {}) -> void:
	if p_seed < 0:
		rng.randomize()
		p_seed = rng.randi() % 1000000000
	seed_ = p_seed
	rng.seed = seed_
	style = int(opts.get("style", rng.randi() % STYLES))
	wind_max = float(opts.get("wind_max", WIND_MAX))
	var dist: float = float(opts.get("dist", rng.randf_range(DIST_RANGE[0], DIST_RANGE[1])))
	var hp: Array = opts.get("hp", [MAX_HP, MAX_HP])
	var pw: Array = opts.get("pow", [100, 100])
	var arm: Array = opts.get("armor", [0, 0])
	var extra: Array = opts.get("extra", [[0, 0], [0, 0]])
	var fl: Array = opts.get("flares", [0, 0])
	var paint: Array = opts.get("paint", [0, 1])
	var cl: Array = opts.get("cluster", [0, 0])
	var uv: Array = opts.get("uav", [0, 0])
	var gf: Array = opts.get("graffiti", [0, 0])
	var fg: Array = opts.get("flag", [0, 0])
	# The enemy hill sits well off to one side: you have to turn the turret.
	var lat := snappedf(rng.randf_range(10.0, 28.0) * (1.0 if rng.randf() < 0.5 else -1.0), 0.1)
	var h0 := snappedf(rng.randf_range(1.0, 2.5), 0.1)
	var h1 := snappedf(rng.randf_range(1.0, 3.0) + (1.5 if style == 2 else 0.0), 0.1)
	hills = [{"x": 0.0, "z": 0.0, "r": 4.2, "top": h0}, {"x": lat, "z": snappedf(dist, 0.1), "r": 4.0, "top": h1}]
	blocks = []
	match style:
		1:
			for k in 4 + rng.randi() % 4:
				var u := rng.randf_range(0.3, 0.72)
				blocks.append({"x": snappedf(lat * u + rng.randf_range(-4.0, 4.0), 0.1), "z": snappedf(dist * u, 0.1),
					"r": snappedf(rng.randf_range(1.0, 1.8), 0.1), "top": snappedf(rng.randf_range(2.5, 5.0), 0.1), "kind": "rock"})
		2:
			var u2 := rng.randf_range(0.45, 0.6)
			blocks.append({"x": snappedf(lat * u2, 0.1), "z": snappedf(dist * u2, 0.1),
				"r": snappedf(rng.randf_range(2.6, 3.4), 0.1), "top": snappedf(rng.randf_range(5.0, 7.0), 0.1), "kind": "ridge"})
		_:
			if rng.randf() < 0.6:
				blocks.append({"x": snappedf(lat * 0.5 + rng.randf_range(-3.0, 3.0), 0.1), "z": snappedf(dist * rng.randf_range(0.4, 0.6), 0.1),
					"r": 1.2, "top": snappedf(rng.randf_range(2.5, 4.0), 0.1), "kind": "wall"})
	ground_top = maxf(h0, h1) + GROUND_AMP * 1.8 + 0.1
	tanks = []
	aim = []
	for i in 2:
		var ammo: Array = []
		for w in WEAPONS.size():
			var a0: int = int(WEAPONS[w].ammo)
			if WEAPONS[w].get("cluster", false):
				ammo.append(1 if int(cl[i]) > 0 else 0)
			else:
				ammo.append(a0 if a0 < 0 or w == 0 else a0 + (int(extra[i][w - 1]) if (extra[i] as Array).size() > w - 1 else 0))
		var h: Dictionary = hills[i]
		tanks.append({"x": h.x, "y": h.top, "z": h.z, "hp": int(hp[i]), "max": int(hp[i]), "ammo": ammo, "weapon": 0,
			"pow": int(pw[i]), "armor": int(arm[i]), "flares": int(fl[i]), "flare_up": 0, "paint": int(paint[i]),
			"cluster": int(cl[i]), "uav": int(uv[i]), "drones": DRONES_PER_FIGHT if int(uv[i]) > 0 else 0, "uav_up": 0,
			"graffiti": int(gf[i]), "flag": int(fg[i])})
		aim.append([0, 120])
	turn = 0
	winner = -1
	shots = 0
	shot = {}
	last_hit = {}
	last = [{}, {}]
	acc = 0.0
	wind = wind_for(0)

## Wind for the n-th shot: the same on every phone (from the seed). Any direction.
func wind_for(n: int) -> Vector2:
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 31 + n * 7919 + 17
	var a := r.randf() * TAU
	var s := pow(r.randf(), 0.8) * wind_max * WIND_SCALE
	return Vector2(snappedf(cos(a) * s, 0.1), snappedf(sin(a) * s, 0.1))

func is_over() -> bool:
	return winner != -1

func base(i: int) -> Vector3:
	var t: Dictionary = tanks[i]
	return Vector3(t.x, t.y, t.z)

## Level direction from tank i straight at the other.
func forward(i: int) -> Vector3:
	var d := base(1 - i) - base(i)
	d.y = 0.0
	return d.normalized()

## The wind as a world vector (m/s²), the same for both tanks (it is the valley's wind).
func wind_vec() -> Vector3:
	var fw := forward(0)
	var right := fw.cross(Vector3.UP).normalized()
	return right * wind.x + fw * wind.y

# ---------- aiming ----------

func yaw_of(i: int) -> float:
	return aim[i][0] / 10.0

func angle_of(i: int) -> float:
	return aim[i][1] / 10.0

func set_aim(i: int, yaw: float, pitch: float) -> void:
	aim[i] = [int(roundf(clampf(yaw, YAW_RANGE[0], YAW_RANGE[1]) * 10.0)), int(roundf(clampf(pitch, PITCH_RANGE[0], PITCH_RANGE[1]) * 10.0))]

func direction(i: int, yaw: float, pitch: float) -> Vector3:
	var fw := forward(i)
	var right := fw.cross(Vector3.UP).normalized()
	var y := deg_to_rad(yaw)
	var flat := fw * cos(y) + right * sin(y)
	var p := deg_to_rad(pitch)
	return (flat * cos(p) + Vector3.UP * sin(p)).normalized()

## Where the shell leaves the barrel (the barrel turns with the aim).
func muzzle(i: int) -> Vector3:
	var flat := direction(i, yaw_of(i), 0.0)
	return base(i) + Vector3(0, MUZZLE_Y, 0) + direction(i, yaw_of(i), angle_of(i)) * 2.0 + flat * 0.3

## Arms a flare for the enemy's next shot (fire right after). False if none left / already up.
func arm_flare(i: int) -> bool:
	var t: Dictionary = tanks[i]
	if int(t.get("flares", 0)) <= 0 or int(t.get("flare_up", 0)) == 1:
		return false
	t.flares = int(t.flares) - 1
	t.flare_up = 1
	return true

## Sends the drone with this shot (fire right after). False if none left / already sent.
func arm_uav(i: int) -> bool:
	var t: Dictionary = tanks[i]
	if int(t.get("drones", 0)) <= 0 or int(t.get("uav_up", 0)) == 1:
		return false
	t.drones = int(t.drones) - 1
	t.uav_up = 1
	return true

## After the shot lands, before settle(): the shooter's drone (if sent) strikes the
## other tank. Returns the damage (0 = no drone / target already destroyed).
func drone_strike() -> int:
	var t: Dictionary = tanks[turn]
	if int(t.get("uav_up", 0)) != 1:
		return 0
	t.uav_up = 0
	var j := 1 - turn
	if int(tanks[j].hp) <= 0:
		return 0
	var dmg := DRONE_DMG + int(t.get("uav", 0))
	tanks[j].hp = maxi(0, int(tanks[j].hp) - dmg)
	return dmg

func pick_weapon(i: int, w: int) -> bool:
	if w < 0 or w >= WEAPONS.size() or tanks[i].ammo[w] == 0:
		return false
	tanks[i].weapon = w
	return true

# ---------- firing ----------

func _new_shot(i: int, w: int) -> Dictionary:
	var p := muzzle(i)
	var v := direction(i, yaw_of(i), angle_of(i)) * float(WEAPONS[w].speed)
	return {"p": p, "prev": p, "v": v, "w": w, "owner": i, "age": 0.0}

func fire() -> void:
	var t: Dictionary = tanks[turn]
	var w: int = t.weapon
	if t.ammo[w] == 0:
		w = 0
	if t.ammo[w] > 0:
		t.ammo[w] -= 1
	shot = _new_shot(turn, w)
	shot["trail"] = [shot.p]
	var pts := path(turn, w)
	last[turn] = {"yaw": int(aim[turn][0]), "pitch": int(aim[turn][1]), "w": w, "pts": pts}
	acc = 0.0
	last_hit = {}
	shots += 1
	if t.ammo[t.weapon] == 0:
		t.weapon = 0

## Whole DT ticks only, so a shot lands in the same spot at any frame rate.
## Returns: {"kind": "hit", "f", "zone", "dmg", "p"} · {"kind": "burst", "p",
## "surface", "splash": [[tank, dmg], ...]} · {"kind": "out"}.
func step(dt: float) -> Array:
	var out: Array = []
	acc = minf(acc + dt, 0.25)
	while acc >= DT and not shot.is_empty():
		acc -= DT
		var res := _tick(shot, true)
		if not res.is_empty():
			out.append(res)
			if last[int(shot.owner)] is Dictionary and not (last[int(shot.owner)] as Dictionary).is_empty():
				last[int(shot.owner)]["end"] = res.get("p", shot.p)
			shot = {}
	return out

func _tick(s: Dictionary, real: bool) -> Dictionary:
	var wpn: Dictionary = WEAPONS[s.w]
	s.prev = s.p
	s.v += (wind_vec() * float(wpn.wind) + Vector3(0.0, -float(wpn.g), 0.0)) * DT
	s.p += s.v * DT
	s.age += DT
	if real:
		var tr: Array = s.trail
		if (tr[tr.size() - 1] as Vector3).distance_to(s.p) > 0.5:
			tr.append(s.p)
			if tr.size() > 160:
				tr.pop_front()
	var p: Vector3 = s.p
	if absf(p.x) > 140.0 or p.z < -40.0 or p.z > 200.0:
		return {"kind": "out"}
	for k in SUB:
		var q: Vector3 = (s.prev as Vector3).lerp(p, float(k + 1) / SUB)
		var r := _hit_at(q, s, wpn, real)
		if not r.is_empty():
			return r
	return {}

func _hit_at(q: Vector3, s: Dictionary, wpn: Dictionary, real: bool) -> Dictionary:
	for i in tanks.size():
		var t: Dictionary = tanks[i]
		if t.hp <= 0 or (i == s.owner and s.age < 0.3):
			continue
		if absf(q.x - t.x) > 2.2 or absf(q.z - t.z) > 2.2:
			continue
		var zone := zone_at(i, q)
		if zone != "" and real and int(t.get("flare_up", 0)) == 1 and i != int(s.owner):
			t.flare_up = 0   # the flare takes the hit (predictions ignore it: the CPU doesn't know)
			return {"kind": "flare", "f": i, "p": q + Vector3(0, 1.2, 0)}
		if zone != "":
			var dmg := damage(int(s.owner), i, wpn, zone)
			if real:
				t.hp = maxi(0, t.hp - dmg)
				last_hit = {"f": i, "zone": zone, "dmg": dmg}
			return _with_cluster({"kind": "hit", "f": i, "zone": zone, "dmg": dmg, "p": q}, Vector3(q.x, t.y, q.z), s, wpn, real)
	var surface := ""
	var at := q
	for b in blocks:
		if q.y <= b.top and Vector2(q.x - b.x, q.z - b.z).length() <= b.r:
			surface = "rock"
			break
	if surface == "" and q.y <= ground_top:
		var gh := ground_h(q.x, q.z)
		if q.y <= gh:
			surface = "ground"
			at = Vector3(q.x, gh, q.z)
	if surface == "":
		return {}
	var splash: Array = []
	for i in tanks.size():
		var t2: Dictionary = tanks[i]
		if t2.hp <= 0:
			continue
		var d := at.distance_to(base(i) + Vector3(0, 0.8, 0)) - 1.6
		if d < SPLASH_R:
			var k := clampf(1.0 - maxf(d, 0.0) / SPLASH_R, 0.0, 1.0)
			var dmg2 := maxi(1, int(roundf(float(wpn.dmg) * SPLASH_MAX * k * float(wpn.splash) * _mods(int(s.owner), i))))
			if real:
				t2.hp = maxi(0, t2.hp - dmg2)
			splash.append([i, dmg2])
	return _with_cluster({"kind": "burst", "p": at, "surface": surface, "splash": splash}, at, s, wpn, real)

## A cluster bomb: 3 + rank bomblets in a ring around where it landed, each a small
## splash. Adds "bomblets" (points) and "cluster" ([[tank, dmg], ...]) to the result.
func _with_cluster(res: Dictionary, at: Vector3, s: Dictionary, wpn: Dictionary, real: bool) -> Dictionary:
	if not wpn.get("cluster", false):
		return res
	var o := int(s.owner)
	var n: int = 3 + clampi(int(tanks[o].get("cluster", 1)), 1, 9)
	var pts: Array = []
	var hits: Array = []
	var turn0 := float(shots % 7) * 0.37
	for k in n:
		var a := turn0 + TAU * k / n
		var b := at + Vector3(cos(a), 0.0, sin(a)) * BOMBLET_R
		pts.append(b)
		for i in tanks.size():
			var t: Dictionary = tanks[i]
			if t.hp <= 0:
				continue
			var d := b.distance_to(base(i) + Vector3(0, 0.8, 0)) - 1.6
			if d < SPLASH_R * 0.8:
				var kk := clampf(1.0 - maxf(d, 0.0) / (SPLASH_R * 0.8), 0.0, 1.0)
				var dmg := maxi(1, int(roundf(float(BOMBLET_DMG) * (0.4 + 0.6 * kk) * _mods(o, i))))
				if real:
					t.hp = maxi(0, int(t.hp) - dmg)
				hits.append([i, dmg])
	res["bomblets"] = pts
	res["cluster"] = hits
	return res

## "turret", "hull", "tracks" or "" for a point near tank i (the tank is treated as
## round in plan: the turret turns, the hull is near enough square).
func zone_at(i: int, q: Vector3) -> String:
	var t: Dictionary = tanks[i]
	var y: float = q.y - t.y
	var d := Vector2(q.x - t.x, q.z - t.z).length()
	if Vector2(d, y - TURRET_Y).length() <= TURRET_R:
		return "turret"
	if y >= TRACK_H and y < TRACK_H + HULL.y and d <= 1.45:
		return "hull"
	if y >= 0.0 and y < TRACK_H and d <= 1.6:
		return "tracks"
	return ""

func _mods(a: int, b: int) -> float:
	var pw: float = float(tanks[a].get("pow", 100)) / 100.0 if a >= 0 and a < tanks.size() else 1.0
	var arm: float = float(tanks[b].get("armor", 0)) / 100.0
	return pw * (1.0 - arm)

func damage(a: int, b: int, wpn: Dictionary, zone: String) -> int:
	return maxi(1, int(roundf(float(wpn.dmg) * float(ZONE_MULT[zone]) * _mods(a, b))))

## After a shot lands: someone may be destroyed, else the other side's turn with new wind.
func settle() -> void:
	shot = {}
	for i in tanks.size():
		if tanks[i].hp <= 0:
			winner = 1 - i
			return
	turn = 1 - turn
	tanks[turn].flare_up = 0   # it guarded the shot just fired; now it's this tank's turn again
	wind = wind_for(shots)

# ---------- the land ----------

## Ground height at (x, z): the hills' plateaus (exactly their top under the tanks)
## easing into rolling ground. Deterministic: integer hashing, no engine noise.
func ground_h(x: float, z: float) -> float:
	var h := -INF
	var flat := 0.0
	for hl in hills:
		var dx: float = x - float(hl.x)
		var dz: float = z - float(hl.z)
		var d := sqrt(dx * dx + dz * dz)
		var k := clampf((float(hl.r) + HILL_SLOPE - d) / HILL_SLOPE, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		h = maxf(h, float(hl.top) * k)
		flat = maxf(flat, k)
	# three scales: long swells, mounds, small bumps (2026-12-09: bigger landforms for the wider valley)
	var n := (_vnoise(x * 0.028, z * 0.028, 3) - 0.5) * 2.0 * GROUND_AMP 		+ (_vnoise(x * 0.075, z * 0.075, 1) - 0.5) * 1.1 * GROUND_AMP 		+ (_vnoise(x * 0.21, z * 0.21, 2) - 0.5) * 0.3 * GROUND_AMP
	return h + n * (1.0 - flat)

func _hash(ix: int, iz: int, salt: int) -> float:
	var n: int = ix * 374761393 + iz * 668265263 + (seed_ + salt * 7919) * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0

func _vnoise(x: float, z: float, salt: int) -> float:
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := lerpf(_hash(ix, iz, salt), _hash(ix + 1, iz, salt), fx)
	var b := lerpf(_hash(ix, iz + 1, salt), _hash(ix + 1, iz + 1, salt), fx)
	return lerpf(a, b, fz)

# ---------- prediction ----------

## Where a shot would end (no side effects).
func predict(i: int, yaw: float, pitch: float, w: int) -> Dictionary:
	var keep: Array = aim[i]
	set_aim(i, yaw, pitch)
	var s := _new_shot(i, w)
	aim[i] = keep
	var res := {}
	for n in 1500:
		res = _tick(s, false)
		if not res.is_empty():
			break
	if res.is_empty() or res.kind == "out":
		return {"p": s.p, "f": -1, "zone": "", "out": true, "surface": ""}
	return {"p": res.p, "f": int(res.get("f", -1)), "zone": str(res.get("zone", "")), "out": false, "surface": str(res.get("surface", "")), "splash": res.get("splash", [])}

func path(i: int, w: int) -> PackedVector3Array:
	var s := _new_shot(i, w)
	var pts := PackedVector3Array([s.p])
	for n in 1500:
		var res := _tick(s, false)
		if n % 4 == 0 or not res.is_empty():
			pts.append(s.p)
		if not res.is_empty():
			break
	return pts

# ---------- the computer ----------
## Smarter than the first Tank Clash CPU (owner 2026-11-30): it solves the full
## shot (elevation by bisection, then turret turn for the drift, repeated), knows
## to lob over rocks and ridges, picks the weapon for the wind, aims at the turret
## on the higher levels, and like a gunner "walks in" its fire: its error shrinks
## after every shot of the match. Levels 0..3 = Easy..Expert.

func cpu_plan(i: int, level: int) -> Dictionary:
	var j := 1 - i
	var ammo: Array = tanks[i].ammo
	var wl := wind.length()
	var weapon := 0
	if level >= 1:
		if wl >= 1.4 and ammo[1] != 0 and rng.randf() < 0.75:
			weapon = 1   # the heavy shell barely drifts
		elif wl <= 0.6 and ammo[2] != 0 and rng.randf() < 0.5:
			weapon = 2   # the dart is fast and flat when the air is still
		elif tanks[j].hp <= 44 and ammo[1] != 0:
			weapon = 1   # finish it off
	var want_turret := level >= 2 and rng.randf() < (0.45 if level == 2 else 0.8)
	var t := base(j) + Vector3(0, TURRET_Y if want_turret else TRACK_H + HULL.y * 0.5, 0)
	return {"i": i, "j": j, "level": level, "weapon": weapon, "target": t, "yaw": 0.0, "pitch": 15.0,
		"round": 0, "arc": 0, "best": {"yaw": 0.0, "pitch": 15.0, "d": INF}}

func cpu_think(plan: Dictionary) -> bool:
	var i: int = plan.i
	var best: Dictionary = plan.best
	if plan.round < 8:
		var lo: float = -6.0 if plan.arc == 0 else 42.0
		var hi: float = 42.0 if plan.arc == 0 else 74.0
		var fw := direction(i, plan.yaw, 0.0)
		var right := fw.cross(Vector3.UP).normalized()
		var tgt: Vector3 = plan.target
		var r := {}
		for n in 10:
			var mid := (lo + hi) / 2.0
			r = predict(i, plan.yaw, mid, plan.weapon)
			var d := _miss(r, plan.j, tgt)
			if d < best.d:
				best.yaw = plan.yaw
				best.pitch = mid
				best.d = d
			if r.f == plan.j and r.zone != "tracks":
				break
			var along: float = ((r.p as Vector3) - muzzle(i)).dot(fw) - (tgt - muzzle(i)).dot(fw)
			var short: bool = along < 0.0 or r.surface == "rock"
			if plan.arc == 0:
				if short:
					lo = mid
				else:
					hi = mid
			else:
				if short:
					hi = mid
				else:
					lo = mid
			plan.pitch = mid
		var side: float = ((r.p as Vector3) - tgt).dot(right)
		var dist: float = maxf(2.0, (tgt - muzzle(i)).dot(fw))
		plan.yaw = clampf(plan.yaw - rad_to_deg(atan2(side, dist)), YAW_RANGE[0], YAW_RANGE[1])
		plan.round += 1
		if plan.round == 4 and best.d > 1.5:
			plan.arc = 1   # the flat shot is blocked: lob it
		return false
	# Deliberate error in degrees (yaw, pitch); a tank is ~3.5° wide at 38 m.
	var noise: Array = [[2.4, 3.6], [1.3, 1.9], [0.7, 1.0], [0.3, 0.45]][clampi(plan.level, 0, 3)]
	@warning_ignore("integer_division")
	var mine := (shots + (1 if i == 0 else 0)) / 2
	var sharpen := maxf(0.4, 1.3 - 0.22 * mine)
	plan.yaw = best.yaw + rng.randf_range(-1.0, 1.0) * noise[0] * sharpen
	plan.pitch = best.pitch + rng.randf_range(-1.0, 1.0) * noise[1] * sharpen
	return true

func cpu_aim(i: int, level: int) -> Dictionary:
	var plan := cpu_plan(i, level)
	while not cpu_think(plan):
		pass
	return {"yaw": plan.yaw, "pitch": plan.pitch, "weapon": plan.weapon}

func _miss(r: Dictionary, j: int, target: Vector3) -> float:
	if r.f == j:
		return 0.0 if r.zone == "turret" else target.distance_to(r.p) * 0.2
	if r.f >= 0:
		return 500.0
	return target.distance_to(r.p) + (25.0 if r.out else 0.0)

# ---------- save / load ----------

func to_dict() -> Dictionary:
	var ts: Array = []
	for t in tanks:
		ts.append({"x": t.x, "y": t.y, "z": t.z, "hp": t.hp, "max": t.get("max", MAX_HP), "ammo": (t.ammo as Array).duplicate(), "weapon": t.weapon,
			"pow": t.get("pow", 100), "armor": t.get("armor", 0), "flares": t.get("flares", 0), "flare_up": t.get("flare_up", 0), "paint": t.get("paint", 0),
			"cluster": t.get("cluster", 0), "uav": t.get("uav", 0), "drones": t.get("drones", 0), "uav_up": t.get("uav_up", 0),
			"graffiti": t.get("graffiti", 0), "flag": t.get("flag", 0)})
	return {"hills": hills.duplicate(true), "blocks": blocks.duplicate(true), "style": style, "tanks": ts,
		"turn": turn, "winner": winner, "seed": seed_, "shots": shots, "wind": [wind.x, wind.y], "wind_max": wind_max,
		"aim": aim.duplicate(true)}

func from_dict(d: Dictionary) -> bool:
	if not (d.get("hills") is Array) or (d.hills as Array).size() != 2 or not (d.get("tanks") is Array) or (d.tanks as Array).size() != 2:
		return false
	hills = []
	for h in d.hills:
		hills.append({"x": float(h.x), "z": float(h.z), "r": float(h.r), "top": float(h.top)})
	blocks = []
	for b in d.get("blocks", []):
		blocks.append({"x": float(b.x), "z": float(b.z), "r": float(b.r), "top": float(b.top), "kind": str(b.get("kind", "rock"))})
	style = int(d.get("style", 0))
	tanks = []
	for t in d.tanks:
		var ammo: Array = []
		for a in t.ammo:
			ammo.append(int(a))
		while ammo.size() < WEAPONS.size():
			ammo.append(0)   # a save / an older phone from before the Cluster Bomb
		tanks.append({"x": float(t.x), "y": float(t.y), "z": float(t.z), "hp": int(t.hp), "ammo": ammo, "weapon": int(t.weapon),
			"pow": int(t.get("pow", 100)), "armor": int(t.get("armor", 0)), "max": int(t.get("max", MAX_HP)),
			"flares": int(t.get("flares", 0)), "flare_up": int(t.get("flare_up", 0)), "paint": int(t.get("paint", tanks.size())),
			"cluster": int(t.get("cluster", 0)), "uav": int(t.get("uav", 0)), "drones": int(t.get("drones", 0)), "uav_up": int(t.get("uav_up", 0)),
			"graffiti": int(t.get("graffiti", 0)), "flag": int(t.get("flag", 0))})
	turn = int(d.get("turn", 0))
	winner = int(d.get("winner", -1))
	seed_ = int(d.get("seed", 0))
	shots = int(d.get("shots", 0))
	var wv: Array = d.get("wind", [0, 0])
	wind = Vector2(float(wv[0]), float(wv[1]))
	wind_max = float(d.get("wind_max", WIND_MAX))
	var am: Array = d.get("aim", [[0, 120], [0, 120]])
	aim = [[int(am[0][0]), int(am[0][1])], [int(am[1][0]), int(am[1][1])]]
	shot = {}
	acc = 0.0
	last = [{}, {}]
	ground_top = 0.0
	for h in hills:
		ground_top = maxf(ground_top, float(h.top))
	ground_top += GROUND_AMP * 1.8 + 0.1
	return true
