extends RefCounted

## Things to work in open space (plan step 6): each sector has two asteroid fields to mine and two
## drifting wrecks to strip. Where they are is worked out from the sector's name, so they are in the same
## place every run and need no data of their own; they keep clear of the worlds, the star, the gate and
## each other. The flight view shows them (runner2_flight.gd); the game pays out (runner2_game.gd).
## A site: {"id": "<sector>_f0", "kind": "field" / "wreck", "pos": Vector2 (map px), "r": reach in px}.

const D = preload("res://scripts/games/runner2/runner2_data.gd")

const FIELDS := 2
const WRECKS := 2
const FIELD_PULLS := 3        # loads of ore a field gives in one day
const WRECK_DAYS := 6         # days until something new drifts into a stripped wreck's place
const FIELD_R := 46.0
const WRECK_R := 34.0

static func make(engine) -> Array:
	var sector: String = engine.sector
	var size: Vector2 = engine.map_size()
	var keep := []            # [pos, distance to keep]
	for w in engine.worlds_in(sector):
		keep.append([engine.pos_of(w), float(D.WORLDS[w].r) + 95.0])
	for h in D.SECTORS[sector].hazards:
		keep.append([Vector2(float(h.pos[0]), float(h.pos[1])), float(h.r) + 80.0])
	keep.append([engine.gate_pos(), 110.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sector + "sites")
	var out := []
	for i in FIELDS + WRECKS:
		var field := i < FIELDS
		for attempt in 400:
			var p := Vector2(rng.randf_range(90.0, size.x - 90.0), rng.randf_range(80.0, size.y - 80.0))
			var ok := true
			for k in keep:
				if p.distance_to(k[0]) < float(k[1]):
					ok = false
					break
			if ok:
				out.append({"id": "%s_%s%d" % [sector, "f" if field else "w", i], "kind": "field" if field else "wreck",
					"pos": p, "r": FIELD_R if field else WRECK_R})
				keep.append([p, 150.0])
				break
	return out
