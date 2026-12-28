extends Node2D
const Cond = preload("res://scripts/games/hesperia/core/cond.gd")
const Art = preload("res://scripts/games/hesperia/game/art.gd")
const Data = preload("res://scripts/games/hesperia/data.gd")
const WorldState = preload("res://scripts/games/hesperia/world_state.gd")
## One map (overworld area, interior or dungeon room) built from data/slice_maps.json.
## Tiles are drawn in code (placeholder art; swap in a TileSet later). Collision is a tile grid + entity rects,
## so it is cheap and deterministic. Overlay worlds (Aurea) later load res://maps/aurea/<cell> over this layout.

signal warp(map_id, tx, ty)
signal edge(dir)
signal talk(npc_id)
signal read_text(text)
signal boss_won(boss_id)

const T := 16
const ENEMY := preload("res://scripts/games/hesperia/game/enemy.gd")
const CRAB := preload("res://scripts/games/hesperia/game/boss_crab.gd")
const HYDRA := preload("res://scripts/games/hesperia/game/boss_hydra.gd")
const Fx := preload("res://scripts/games/hesperia/game/fx.gd")
const Sounds := preload("res://scripts/games/hesperia/hesperia_sounds.gd")
const GROUND := preload("res://scripts/games/hesperia/game/ground.gd")
const ROOM_SHADE := preload("res://scripts/games/hesperia/game/room_shade.gd")

## Visual pass: everything that must draw above the y-sorted actors (sparks, slashes, bolts, flames, rings).
class TopLayer extends Node2D:
	var a
	func _draw() -> void:
		a.draw_top(self)

const COLORS := {
	".": Color(0.30, 0.55, 0.28), ",": Color(0.86, 0.79, 0.56), "F": Color(0.40, 0.38, 0.43), "=": Color(0.52, 0.37, 0.21),
	"#": Color(0.30, 0.28, 0.29), "T": Color(0.30, 0.55, 0.28), "H": Color(0.62, 0.44, 0.34), "~": Color(0.13, 0.28, 0.58),
	"m": Color(0.28, 0.48, 0.68), "M": Color(0.26, 0.33, 0.19), "D": Color(0.10, 0.08, 0.08),
}
const SOLID := ["#", "T", "H", "~"]
const WALL_UP := 10            # px a house front rises above its bottom tile row (drawn over the roof)
const TRIAL_POOL := ["e08", "e02", "e04", "e01", "e07", "e03"]   # Trial of Tides: who comes, wave by wave
const PROP_WALK := ["rug", "rubble"]   # props you can walk over; every other prop in a map's "props" list is solid

var map_id: String = ""
var trial: bool = false        # the Trial of Tides (map flag "trial"): waves until you fall
var wave: int = 0
var wave_wait: float = 2.5
var wave_paid: bool = true
var def: Dictionary = {}
var w: int = 0
var h: int = 0
var rows: Array = []
var player
var blocks: Array = []        # Vector2i tile positions
var drops: Array = []
var bolts: Array = []
var fx: Array = []
var boss_node = null
var boss_def: Dictionary = {}
var portal: Dictionary = {}   # {tile:Vector2i, to, tx, ty} after a boss falls
var push_acc: float = 0.0
var push_frame: int = -10
var shake_t: float = 0.0
var fire_overlay: bool = false
var t_anim: float = 0.0
var parts: Array = []         # visual-only particles {p, v, t, m, c, g, s}
var rings: Array = []         # expanding shock rings {p, t, m, c, r}
var top: Node2D
var marsh: bool = false       # mostly marsh tiles -> ambience / grade
var chimneys: Array = []      # roof positions found while drawing, smoke drawn after the tiles
var lite: bool = false        # 3D view on: the land, houses and props are drawn by world3d.gd, not here
var npc3d := false             # 3D view shows the villagers as models (world3d.gd): their sprites are not noted
var shade: Node2D = null      # indoor shade pass (room_shade.gd)
var ground: Node2D = null     # outdoor maps: shader-painted natural ground (ground.gd); null = tile pictures

func setup(id: String, p) -> void:
	map_id = id
	player = p
	def = Data.maps[id]
	w = int(def["w"])
	h = int(def["h"])
	rows = def["rows"]
	var mc := 0
	for r in rows:
		mc += String(r).count("m") + String(r).count("M")
	marsh = mc > w * h / 8
	if def.get("kind", "") == "outdoor" and GROUND.available():
		ground = GROUND.new()
		add_child(ground)
		ground.setup(rows, w, h, marsh, id.hash() % 100000)
	elif def.get("kind", "") != "outdoor" and ROOM_SHADE.available():
		var rs: Node2D = ROOM_SHADE.new()
		shade = rs
		add_child(rs)
		var fires: Array = []
		for pr in def.get("props", []):
			var pk := String(pr["k"])
			if pk == "brazier" or (pk == "hearth" and WorldState.has_flag("s01_hearth")):
				fires.append(Vector2((float(pr["x"]) + float(pr.get("w", 1)) * 0.5) * T, (float(pr["y"]) + 0.5) * T))
		rs.setup(rows, w, h, def.get("kind", "") == "dungeon", fires)
	top = TopLayer.new()
	top.a = self
	top.z_index = 20
	add_child(top)
	blocks = []
	for b in def.get("blocks", []):
		blocks.append(Vector2i(int(b["x"]), int(b["y"])))
	for e in def.get("enemies", []):
		var en := Node2D.new()
		en.set_script(ENEMY)
		add_child(en)
		en.position = tile_center(Vector2i(int(e["x"]), int(e["y"])))
		en.setup(e["id"], self, p)
	if def.has("boss"):
		_spawn_boss()
	trial = bool(def.get("trial", false))
	if def.has("enter"):
		WorldState.notify_event("enter:" + String(def["enter"]))

func pixel_size() -> Vector2:
	return Vector2(w * T, h * T)

func tile_center(t: Vector2i) -> Vector2:
	return Vector2(t.x * T + T * 0.5, t.y * T + T * 0.5)

func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / T)), int(floor(p.y / T)))

func tile_at(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h:
		return "#"
	return rows[y][x]

## Footstep surface under a point: grass / sand / wood / stone / wet.
func ground_at(p: Vector2) -> String:
	var c := tile_at(tile_of(p).x, tile_of(p).y)
	match c:
		",":
			return "sand"
		"=":
			return "wood"
		"m", "M":
			return "wet"
		"F", "D":
			return "wood" if def.get("kind", "") == "interior" else "stone"
	return "grass"

func speed_at(p: Vector2) -> float:
	var c := tile_at(tile_of(p).x, tile_of(p).y)
	return 0.6 if (c == "m" or c == "M") else 1.0

# -- spawn bosses ---------------------------------------------------------------------------------
func _spawn_boss() -> void:
	boss_def = def["boss"]
	var bid: String = boss_def["id"]
	if WorldState.has_flag("boss_" + bid):
		_open_portal()
		return
	var pos := tile_center(Vector2i(int(boss_def["x"]), int(boss_def["y"])))
	if bid == "b00":
		boss_node = Node2D.new()
		boss_node.set_script(CRAB)
		add_child(boss_node)
		boss_node.position = pos
		boss_node.setup(self, player)
	elif bid == "b01":
		boss_node = Node2D.new()
		boss_node.set_script(HYDRA)
		add_child(boss_node)
		boss_node.setup(self, player, pos)
	boss_node.defeated.connect(_on_boss_defeated)

func boss_alive() -> bool:
	return boss_node != null and is_instance_valid(boss_node)

func _on_boss_defeated() -> void:
	var bid: String = boss_def["id"]
	WorldState.set_flag("boss_" + bid)
	WorldState.notify_event("kill:" + bid)
	var after: Dictionary = boss_def.get("after", {})
	if after.get("item", "") != "":
		WorldState.add_item(after["item"])
		WorldState.bus.emit_signal("toast", "%s %s" % [Data.tr_ui("got_item"), Data.name_of(after["item"])])
	if after.get("heart", false):
		WorldState.max_half_hearts += 2
		WorldState.half_hearts = WorldState.max_half_hearts
		WorldState.bus.emit_signal("toast", Data.tr_ui("level_up"))
	if boss_node != null and is_instance_valid(boss_node):
		var bp: Vector2 = boss_node.position if bid != "b01" else tile_center(Vector2i(int(boss_def["x"]), int(boss_def["y"])))
		for k in 3:
			burst(bp + Vector2(randf_range(-10, 10), randf_range(-8, 8)), Color(1.0, 0.85, 0.5), 16, 90.0, 0.8, 0.0, 2.0)
		ring(bp, Color(1, 0.9, 0.6), 40.0, 0.6)
		shake_t = 0.5
		Sounds.boss_down(self)
	boss_node = null
	_open_portal()
	emit_signal("boss_won", bid)

func _open_portal() -> void:
	var after: Dictionary = boss_def.get("after", {})
	if after.has("exit"):
		portal = {"tile": Vector2i(12, 6), "to": after["exit"]["to"], "tx": int(after["exit"]["tx"]), "ty": int(after["exit"]["ty"])}

# -- collision ------------------------------------------------------------------------------------
func _npc_visible(n: Dictionary) -> bool:
	return Cond.eval(n.get("show_if", ""), WorldState) and not (n.has("hide_if") and Cond.eval(n["hide_if"], WorldState))

func _chest_visible(c: Dictionary) -> bool:
	return _npc_visible(c)

func blocked(r: Rect2, who, push_dir: Vector2i = Vector2i.ZERO, is_enemy: bool = false) -> bool:
	if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > w * T or r.end.y > h * T:
		return true
	var x0 := int(floor(r.position.x / T))
	var x1 := int(floor((r.end.x - 0.01) / T))
	var y0 := int(floor(r.position.y / T))
	var y1 := int(floor((r.end.y - 0.01) / T))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if SOLID.has(tile_at(tx, ty)):
				return true
	for g in def.get("gates", []):
		if not WorldState.has_flag(g["flag"]):
			if r.intersects(Rect2(Vector2(g["x"], g["y"]) * T, Vector2(T, T))):
				return true
	for n in def.get("npcs", []):
		if _npc_visible(n) and r.intersects(Rect2(Vector2(n["x"], n["y"]) * T + Vector2(2, 2), Vector2(T - 4, T - 4))):
			return true
	for c in def.get("chests", []):
		if _chest_visible(c) and c.get("look", "") != "sparkle" and r.intersects(Rect2(Vector2(c["x"], c["y"]) * T + Vector2(1, 3), Vector2(T - 2, T - 5))):
			return true
	for s in def.get("signs", []):
		if r.intersects(Rect2(Vector2(s["x"], s["y"]) * T + Vector2(3, 3), Vector2(T - 6, T - 6))):
			return true
	for pr in def.get("props", []):
		if PROP_WALK.has(pr["k"]):
			continue
		var pw := int(pr.get("w", 1))
		var ph := int(pr.get("h", 1))
		if r.intersects(Rect2(Vector2(pr["x"], pr["y"]) * T + Vector2(1, 3), Vector2(pw * T - 2, ph * T - 4))):
			return true
	for i in blocks.size():
		var br := Rect2(Vector2(blocks[i]) * T, Vector2(T, T))
		if r.intersects(br):
			if who == player and push_dir != Vector2i.ZERO:
				_try_push(i, push_dir)
			return true
	return false

func _try_push(i: int, dir_v: Vector2i) -> void:
	var frame := Engine.get_process_frames()
	if frame - push_frame > 3:
		push_acc = 0.0
	push_frame = frame
	push_acc += get_process_delta_time()
	if push_acc < 0.35:
		return
	push_acc = 0.0
	var to: Vector2i = blocks[i] + dir_v
	if SOLID.has(tile_at(to.x, to.y)) or to in blocks:
		return
	for g in def.get("gates", []):
		if not WorldState.has_flag(g["flag"]) and Vector2i(int(g["x"]), int(g["y"])) == to:
			return
	for c in def.get("chests", []):
		if Vector2i(int(c["x"]), int(c["y"])) == to:
			return
	blocks[i] = to
	Sounds.push(self)

# -- per-frame ------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	t_anim += dt
	if shake_t > 0.0:
		shake_t -= dt
	if trial:
		_trial_tick(dt)
	# plates
	for pl in def.get("plates", []):
		var tl := Vector2i(int(pl["x"]), int(pl["y"]))
		var pressed: bool = (tl in blocks) or tile_of(player.position) == tl
		if pressed and not WorldState.has_flag(pl["flag"]):
			WorldState.set_flag(pl["flag"])
			WorldState.bus.emit_signal("toast", Data.tr_ui("opened_gate"))
			shake_t = 0.3
			Sounds.gate(self)
			burst(tile_center(tl), Color(0.85, 0.75, 0.5), 10, 45.0, 0.5, 0.0, 1.5)
			ring(tile_center(tl), Color(1, 0.9, 0.5), 14.0, 0.4)
	# bolts
	var keep: Array = []
	for b in bolts:
		b["pos"] += b["vel"] * dt
		b["ttl"] -= dt
		var tl := tile_of(b["pos"])
		var dir_v := Vector2i(int(signf(b["vel"].x)), int(signf(b["vel"].y)))
		if b["ttl"] <= 0.0 or SOLID.has(tile_at(tl.x, tl.y)) and tile_at(tl.x, tl.y) != "~":
			burst(b["pos"], Color(1.0, 0.6, 0.2), 8, 50.0, 0.35)
			continue
		if attack(Rect2(b["pos"] - Vector2(4, 4), Vector2(8, 8)), dir_v, 2, b["src"]):
			burst(b["pos"], Color(1.0, 0.7, 0.25), 12, 70.0, 0.4)
			ring(b["pos"], Color(1.0, 0.6, 0.2), 12.0, 0.25)
			continue
		if randf() < 0.7:
			parts.append({"p": b["pos"] + Vector2(randf_range(-2, 2), randf_range(-2, 2)), "v": -b["vel"] * 0.08, "t": 0.3, "m": 0.3, "c": Color(1.0, 0.55, 0.15), "g": -20.0, "s": 2.0})
		keep.append(b)
	bolts = keep
	# fx
	var fk: Array = []
	for f in fx:
		f["ttl"] -= dt
		if f["ttl"] > 0.0:
			fk.append(f)
	fx = fk
	# visual particles / rings
	var damp := pow(0.04, dt)
	var pk: Array = []
	for q in parts:
		q["t"] -= dt
		if q["t"] <= 0.0:
			continue
		q["v"] = q["v"] * damp + Vector2(0, float(q["g"]) * dt)
		q["p"] += q["v"] * dt
		pk.append(q)
	parts = pk
	var rk: Array = []
	for q in rings:
		q["t"] -= dt
		if q["t"] > 0.0:
			rk.append(q)
	rings = rk
	if fire_overlay and randf() < 0.5:
		var fp := Vector2(randf() * w * T, randf() * h * T)
		parts.append({"p": fp, "v": Vector2(randf_range(-6, 6), -randf_range(15, 30)), "t": 0.9, "m": 0.9, "c": Color(1.0, 0.5, 0.12), "g": -10.0, "s": 2.0})
	if top != null:
		top.queue_redraw()
	# drops
	var dk: Array = []
	for d in drops:
		d["ttl"] -= dt
		if d["ttl"] <= 0.0:
			continue
		if d["pos"].distance_to(player.position) < 10.0:
			_collect(d["kind"])
			if d["kind"] == "obol":
				Sounds.coin(self)
			else:
				Sounds.heart(self)
			var cc := Color(1.0, 0.4, 0.5) if d["kind"] == "heart" else (Color(1.0, 0.88, 0.4) if d["kind"] == "obol" else Color(0.45, 0.85, 1.0))
			burst(d["pos"], cc, 9, 40.0, 0.45, -30.0, 1.0)
			ring(d["pos"], cc, 9.0, 0.3)
			continue
		dk.append(d)
	drops = dk
	queue_redraw()

func _collect(kind: String) -> void:
	match kind:
		"heart":
			WorldState.heal(2)
		"obol":
			WorldState.add_item("obol", 1 + randi() % 3)
		"magic":
			WorldState.magic = min(WorldState.max_magic, WorldState.magic + 4)
			WorldState.bus.emit_signal("changed")

func spawn_bolt(p: Vector2, v: Vector2, src: String) -> void:
	bolts.append({"pos": p, "vel": v, "ttl": 0.9, "src": src})

func flame_fx(p: Vector2) -> void:
	fx.append({"pos": p, "ttl": 0.25})
	Sounds.fire(self)
	burst(p, Color(1.0, 0.55, 0.15), 14, 55.0, 0.45, -60.0, 2.0)
	burst(p, Color(1.0, 0.9, 0.5), 5, 30.0, 0.3, -40.0, 1.0)

## Visual-only particle burst (sparks, dust, puffs). Capped so a busy fight stays cheap on mid-range phones.
func burst(p: Vector2, col: Color, n: int, spd: float = 40.0, life: float = 0.45, grav: float = 0.0, sz: float = 1.5) -> void:
	for i in n:
		if parts.size() > 240:
			return
		var v := Vector2.from_angle(randf() * TAU) * spd * randf_range(0.35, 1.0)
		var l := life * randf_range(0.6, 1.0)
		parts.append({"p": p, "v": v, "t": l, "m": l, "c": col, "g": grav, "s": sz})

func ring(p: Vector2, col: Color, r: float, life: float = 0.3) -> void:
	rings.append({"p": p, "t": life, "m": life, "c": col, "r": r})

## Weapon contact: white-hot sparks + a small ring. Called by enemies/bosses when a hit lands.
func hit_spark(p: Vector2, blocked_hit: bool = false) -> void:
	if blocked_hit:
		burst(p, Color(0.85, 0.85, 0.95), 6, 60.0, 0.25, 0.0, 1.0)
		Sounds.block(self)
		return
	if boss_alive():
		Sounds.boss_hit(self)
	else:
		Sounds.hit(self)
	burst(p, Color(1.0, 0.95, 0.7), 8, 85.0, 0.28, 0.0, 1.0)
	burst(p, Color(1.0, 0.55, 0.3), 4, 40.0, 0.35, 0.0, 2.0)
	ring(p, Color(1, 1, 1), 10.0, 0.18)

func shake(sec: float) -> void:
	shake_t = sec

## Run a hit rect against everything hittable. Returns true if anything was hit.
func attack(r: Rect2, dir_v: Vector2i, dmg: int, src: String) -> bool:
	var hit := false
	if src == "fire":
		_light_cold(r)
	for n in get_children():
		if n.is_in_group("hittable") and is_instance_valid(n) and not n.is_queued_for_deletion():
			if n.hit_rect(r, dir_v, dmg, src):
				hit = true
	return hit

## Cold braziers (prop "cold_brazier" with a "flag"): any fire lights them for good. A hidden chest may wait on
## that flag ("show_if": "flag:..."); chests whose own flag starts with "secret_" count as secrets.
func _light_cold(r: Rect2) -> void:
	for pr in def.get("props", []):
		if String(pr["k"]) != "cold_brazier" or WorldState.has_flag(String(pr.get("flag", ""))):
			continue
		if not r.grow(5.0).intersects(Rect2(Vector2(pr["x"], pr["y"]) * T, Vector2(T, T))):
			continue
		WorldState.set_flag(String(pr["flag"]))
		var c := tile_center(Vector2i(int(pr["x"]), int(pr["y"])))
		flame_fx(c + Vector2(0, -6))
		ring(c, Color(1.0, 0.8, 0.4), 24.0, 0.5)
		shake(0.15)
		Sounds.gate(self)
		WorldState.bus.emit_signal("toast", Data.tr_ui("secret_found"))
		for ch in def.get("chests", []):
			if String(ch.get("show_if", "")).contains(String(pr["flag"])):
				burst(tile_center(Vector2i(int(ch["x"]), int(ch["y"]))), Color(1.0, 0.92, 0.6), 18, 50.0, 0.7, -20.0, 2.0)

## Trial of Tides: when the room is empty the next wave rises; each cleared wave pays obols and a heart.
func _trial_tick(dt: float) -> void:
	if player == null or player.dead:
		return
	for n in get_children():
		if n.is_in_group("hittable") and not n.is_queued_for_deletion():
			return
	var mid := Vector2(w * T * 0.5, h * T * 0.5)
	if not wave_paid:
		wave_paid = true
		WorldState.add_item("obol", 4 + wave * 2)
		drops.append({"pos": mid, "kind": "heart", "ttl": 12.0})
		ring(mid, Color(0.5, 0.85, 1.0), 40.0, 0.6)
		Sounds.quest(self)
		if wave > int(WorldState.records.get("trial", 0)):
			WorldState.records["trial"] = wave
			WorldState.bus.emit_signal("best", "Best trial wave", wave)
		if wave >= 5 and not WorldState.has_flag("trial_prize"):
			WorldState.set_flag("trial_prize")
			WorldState.add_item("xiphos")
			WorldState.bus.emit_signal("toast", "%s %s" % [Data.tr_ui("got_item"), Data.name_of("xiphos")])
	wave_wait -= dt
	if wave_wait > 0.0:
		return
	wave += 1
	wave_paid = false
	wave_wait = 2.2
	var count := mini(2 + wave, 8)
	for i in count:
		var eid: String = TRIAL_POOL[(i + wave) % mini(TRIAL_POOL.size(), 1 + wave)]
		var ang := TAU * float(i) / float(count) + float(wave) * 0.7
		var pos := mid
		for shrink in [1.0, 0.75, 0.5, 0.3]:
			pos = mid + Vector2(cos(ang) * 130.0, sin(ang) * 68.0) * shrink
			if pos.distance_to(player.position) < 44.0:
				pos = mid - (pos - mid)
			if not blocked(Rect2(pos - Vector2(7, 7), Vector2(14, 14)), null):
				break
		var en := Node2D.new()
		en.set_script(ENEMY)
		add_child(en)
		en.position = pos
		en.setup(eid, self, player)
		burst(pos, Color(0.5, 0.85, 1.0), 10, 40.0, 0.5, -20.0, 2.0)
	shake(0.2)
	Sounds.gate(self)

func enemy_died(e) -> void:
	var roll := randf()
	var kind := ""
	if roll < 0.25:
		kind = "heart"
	elif roll < 0.55:
		kind = "obol"
	elif roll < 0.65:
		kind = "magic"
	if kind != "":
		drops.append({"pos": e.position, "kind": kind, "ttl": 12.0})
	WorldState.notify_event("kill:" + e.id)
	burst(e.position, Color(0.92, 0.9, 0.85), 12, 45.0, 0.55, -15.0, 2.0)   # death puff
	Sounds.enemy_die(self)
	burst(e.position, Color(1.0, 0.85, 0.45), 6, 70.0, 0.35, 0.0, 1.0)
	ring(e.position, Color(1, 1, 1), 12.0, 0.25)
	e.queue_free()

# -- interaction ----------------------------------------------------------------------------------
func interact(p) -> bool:
	var probe: Vector2 = p.position + Vector2(p.facing) * 11.0
	var best = null
	var bestd := 9999.0
	for n in def.get("npcs", []):
		if _npc_visible(n):
			var c := tile_center(Vector2i(int(n["x"]), int(n["y"])))
			var d := c.distance_to(probe)
			if d < 12.0 and d < bestd:
				best = {"k": "npc", "d": n}
				bestd = d
	for c in def.get("chests", []):
		if _chest_visible(c) and not WorldState.has_flag(c.get("flag", "")):
			var cc := tile_center(Vector2i(int(c["x"]), int(c["y"])))
			var d := cc.distance_to(probe)
			if d < 12.0 and d < bestd:
				best = {"k": "chest", "d": c}
				bestd = d
	for s in def.get("signs", []):
		var sc := tile_center(Vector2i(int(s["x"]), int(s["y"])))
		var d := sc.distance_to(probe)
		if d < 12.0 and d < bestd:
			best = {"k": "sign", "d": s}
			bestd = d
	if best == null:
		return false
	match best["k"]:
		"npc":
			emit_signal("talk", best["d"]["id"])
		"sign":
			emit_signal("read_text", best["d"]["text"])
		"chest":
			_open_chest(best["d"])
	return true

func _open_chest(c: Dictionary) -> void:
	WorldState.set_flag(c.get("flag", "chest_" + str(c["x"]) + "_" + str(c["y"])))
	if String(c.get("flag", "")).begins_with("secret_"):
		WorldState.bus.emit_signal("stat", "Secrets found", 1)
	if c.has("item"):
		WorldState.add_item(c["item"], int(c.get("n", 1)))
		var nm := Data.name_of(c["item"])
		var n := int(c.get("n", 1))
		WorldState.bus.emit_signal("toast", "%s %s%s" % [Data.tr_ui("got_item"), nm, (" x" + str(n)) if n > 1 else ""])
	var chp := tile_center(Vector2i(int(c["x"]), int(c["y"])))
	Sounds.chest(self)
	burst(chp, Color(1.0, 0.9, 0.45), 16, 50.0, 0.7, -40.0, 1.0)
	ring(chp, Color(1.0, 0.9, 0.5), 14.0, 0.4)
	if c.has("msg"):
		emit_signal("read_text", c["msg"])

## Called every frame by the player: doors, portals, edges.
func check_player_tile(p) -> void:
	var tl := tile_of(p.position)
	for d in def.get("doors", []):
		if Vector2i(int(d["x"]), int(d["y"])) != tl:
			continue
		if d.has("show_if") and not Cond.eval(d["show_if"], WorldState):
			continue
		if d.get("lock_in_boss", false) and boss_alive():
			continue
		if d.has("req") and not Cond.eval(d["req"], WorldState):
			_door_msg(d)
			# p.position += Vector2(0, 14) if tl.y == 4 or tl.y == 0 else Vector2(0, -14)
			# 2026-12-27: step back to the open side, whatever row the door is in (the Trial's door is in row 3)
			p.position += Vector2(0, 14) if not SOLID.has(tile_at(tl.x, tl.y + 1)) else Vector2(0, -14)
			return
		if d.has("locked"):
			var fl := "door_%s_%d_%d" % [map_id, int(d["x"]), int(d["y"])]
			if not WorldState.has_flag(fl):
				if WorldState.item_count(d["locked"]) > 0:
					WorldState.remove_item(d["locked"])
					WorldState.set_flag(fl)
					WorldState.bus.emit_signal("toast", Data.tr_ui("used_key"))
				else:
					_door_msg(d)
					p.position += Vector2(0, 14)
					return
		emit_signal("warp", d["to"], int(d["tx"]), int(d["ty"]))
		return
	if not portal.is_empty() and tl == portal["tile"]:
		emit_signal("warp", portal["to"], portal["tx"], portal["ty"])
		return
	# edges (overworld): leaving the map on a side that has a neighbour
	var edges: Dictionary = def.get("edges", {})
	if p.position.y < 6.5 and edges.has("n"):
		emit_signal("edge", "n")
	elif p.position.y > h * T - 6.5 and edges.has("s"):
		emit_signal("edge", "s")
	elif p.position.x < 6.5 and edges.has("w"):
		emit_signal("edge", "w")
	elif p.position.x > w * T - 6.5 and edges.has("e"):
		emit_signal("edge", "e")

func _door_msg(d: Dictionary) -> void:
	if d.has("msg"):
		emit_signal("read_text", d["msg"])

# -- drawing --------------------------------------------------------------------------------------
## Autotile: edge art (art/e_|c_|d_<what>_<dir>.png, tools/slice_art.py) when a neighbour is one of `other`.
## e_ = one side, c_ = two sides (corner), d_ = diagonal only. null = no edge (or no art for this case).
func _edge_tex(x: int, y: int, other: String, what: String) -> Texture2D:
	var hit := func(dx: int, dy: int) -> bool:
		var nx := x + dx
		var ny := y + dy
		return nx >= 0 and ny >= 0 and nx < w and ny < h and other.contains(rows[ny][nx])
	var n: bool = hit.call(0, -1)
	var s: bool = hit.call(0, 1)
	var e: bool = hit.call(1, 0)
	var wv: bool = hit.call(-1, 0)
	var ids: Array[String] = []
	if (n or s) and (e or wv):
		ids.append("c_%s_%s%s" % [what, "n" if n else "s", "e" if e else "w"])
	for d in [[n, "n"], [s, "s"], [e, "e"], [wv, "w"]]:
		if d[0]:
			ids.append("e_%s_%s" % [what, d[1]])
	if ids.is_empty():
		for d in [[-1, -1, "nw"], [1, -1, "ne"], [-1, 1, "sw"], [1, 1, "se"]]:
			if hit.call(d[0], d[1]):
				ids.append("d_%s_%s" % [what, d[2]])
	for id in ids:
		var t := Art.tex(id)
		if t != null:
			return t
	return null

func _draw() -> void:
	var trees: Array = []
	chimneys.clear()
	for y in (0 if lite else h):
		for x in w:
			var c: String = rows[y][x]
			var col: Color = COLORS.get(c, Color.MAGENTA)
			var j := float((x * 7 + y * 13) % 3) * 0.015
			col = Color(col.r + j, col.g + j, col.b + j)
			# ground tile art (art/tile_*.png, see tools/slice_art.py); falls back to the flat colours below
			var outdoor: bool = def.get("kind", "") == "outdoor"
			if ground != null and ".,~mMT#".contains(c):
				# natural ground: the shader already painted this tile; only sprites and small details go on top
				if c == "T":
					var hv := _hash(x, y)
					var jit := Vector2(float(hv % 7) - 3.0, float((hv >> 4) % 6) - 3.0)   # trees leave the grid a little
					trees.append([Vector2(x * T, y * T) + jit, Art.tex("tile_tree2" if hv % 4 == 0 else "tile_tree")])
				elif c == "M":
					_draw_mud_detail(x, y)
				elif c == ",":
					_draw_sand_detail(x, y)
				continue
			var tt: Texture2D = null
			var over: Texture2D = null
			# scattered (hashed) variants: the old (x*7+y*13) % 11 lined flower tiles up in diagonal stripes
			var v := _hash(x, y) % 23
			var grass_id := "tile_flowers" if v == 0 else ("tile_flowers2" if v == 1 else ("tile_grass2" if v < 9 else "tile_grass"))
			match c:
				".": tt = _edge_tex(x, y, "~,", "sand"); tt = tt if tt != null else Art.tex(grass_id)
				"T": tt = Art.tex("tile_mud" if marsh else "tile_grass"); over = Art.tex("tile_tree2" if _hash(x, y) % 4 == 0 else "tile_tree")
				",": tt = _edge_tex(x, y, "~", "sea"); tt = tt if tt != null else Art.tex("tile_sand")
				"~": tt = Art.tex("tile_sea")
				"m": tt = Art.tex("tile_marsh_water")
				"M": tt = Art.tex("tile_mud")
				"=": tt = Art.tex("tile_boardwalk")
				"F": tt = Art.tex("tile_floor")
				"H": tt = Art.tex("tile_roof") if outdoor else Art.tex("tile_dwall")
				"#":
					if outdoor:
						tt = Art.tex(grass_id); over = Art.tex("tile_cliff")
					else:
						tt = Art.tex("tile_dwall")
				"D": tt = Art.tex("tile_floor") if not outdoor else Art.tex("tile_roof"); over = Art.tex("tile_door")
			if c == "=":
				tt = null
				_draw_boards(x, y)
			elif tt != null:
				# homes and shops: the flagstone picture warmed to sun-baked clay (dungeons keep cold stone)
				var warm: bool = (c == "F" or c == "D") and def.get("kind", "") == "interior"
				draw_texture(tt, Vector2(x * T, y * T), Color(1.0, 0.84, 0.66) if warm else Color.WHITE)
			elif c != "=":
				draw_rect(Rect2(x * T, y * T, T, T), col)
			if outdoor and (c == "H" or c == "D"):
				_draw_building(x, y, c)
			if over != null:
				if c == "T":
					trees.append([Vector2(x * T, y * T), over])   # drawn after the ground: the canopy overhangs neighbours
					continue
				draw_texture(over, Vector2(x * T + (T - over.get_width()) * 0.5, y * T + T - over.get_height()))
				if c == "T" or c == "#" or c == "D":
					continue
			if c == "T":
				draw_circle(Vector2(x * T + 8, y * T + 7), 7.0, Color(0.12, 0.35, 0.16))
				draw_rect(Rect2(x * T + 7, y * T + 11, 2, 5), Color(0.35, 0.22, 0.12))
			elif c == "~" or c == "m":
				# (2026-12-12: the full-width light line on every water tile made stripes across pools; gone)
				# var o := sin(t_anim * 2.0 + x + y) * 0.04
				# draw_rect(Rect2(x * T, y * T + 6, T, 1), Color(0.5, 0.7, 1.0, 0.25 + o))
				var sh := (x * 13 + y * 29) % 7
				var dr := fposmod(t_anim * 3.0 + float(sh) * 5.0, 22.0) - 3.0
				draw_rect(Rect2(x * T + dr, y * T + 3 + sh * 2 % 11, 4, 1), Color(0.7, 0.9, 0.95, 0.16))
				# visual pass: sun glints on the sea, slow ripples on marsh water
				var hsh := (x * 31 + y * 17) % 9
				if c == "~":
					var g := sin(t_anim * 1.6 + float(hsh) * 1.9)
					if g > 0.82:
						var gp := Vector2(x * T + 2 + (hsh * 5) % 11, y * T + 3 + (hsh * 3) % 10)
						draw_rect(Rect2(gp, Vector2(2 if g > 0.93 else 1, 1)), Color(1, 1, 0.92, (g - 0.82) * 6.0))
					var ws := fposmod(t_anim * 6.0 + float(hsh) * 4.0, 20.0) - 4.0
					draw_rect(Rect2(x * T + ws, y * T + 11 + hsh % 3, 3, 1), Color(0.75, 0.9, 1.0, 0.18))
				elif hsh == 0 or hsh == 5:
					var ph := fposmod(t_anim * 0.45 + float(x + y) * 0.13, 1.0)
					var rr := roundf(1.0 + ph * 5.0)
					var rc := Color(0.8, 1.0, 0.9, 0.35 * (1.0 - ph))
					var o2 := Vector2(x * T + 8, y * T + 9)
					draw_rect(Rect2(o2 + Vector2(-rr, -1), Vector2(1, 2)), rc)          # ripple ring as 4 short strokes
					draw_rect(Rect2(o2 + Vector2(rr - 1, -1), Vector2(1, 2)), rc)       # (draw_arc costs ~100 us each)
					draw_rect(Rect2(o2 + Vector2(-1, -rr * 0.6), Vector2(2, 1)), rc)
					draw_rect(Rect2(o2 + Vector2(-1, rr * 0.6 - 1), Vector2(2, 1)), rc)
			elif c == "M":
				_draw_mud_detail(x, y)
			elif c == "," and tt == Art.tex("tile_sand"):
				_draw_sand_detail(x, y)
			elif c == "H":
				draw_rect(Rect2(x * T, y * T, T, 1), Color(0.4, 0.28, 0.2))
	for pr in (def.get("props", []) if not lite else []):
		_draw_prop(pr)
	for cp in chimneys:
		_draw_chimney(cp)
	for tr in trees:
		Fx.shadow(self, tr[0] + Vector2(8, T - 1), 8.0, 0.32)
	for tr in trees:
		var ot: Texture2D = tr[1]
		if ot == null:
			continue
		draw_texture(ot, tr[0] + Vector2(floorf((T - ot.get_width()) * 0.5), T - ot.get_height()))
	for g in def.get("gates", []):
		var open: bool = WorldState.has_flag(g["flag"])
		if not open:
			# bronze portcullis: shaded bars, cross-bar, spiked tips (was 4 flat grey bars)
			var gx: float = float(g["x"]) * T
			var gy: float = float(g["y"]) * T
			draw_rect(Rect2(gx, gy + T - 2, T, 2), Color(0, 0, 0, 0.3))
			for k in 4:
				var bx := gx + 2 + k * 4
				draw_rect(Rect2(bx, gy + 1, 2, T - 1), Color(0.62, 0.5, 0.32))
				draw_rect(Rect2(bx, gy + 1, 1, T - 1), Color(0.9, 0.78, 0.5))
				draw_rect(Rect2(bx, gy, 2, 1), Color(1, 0.9, 0.6))
			draw_rect(Rect2(gx + 1, gy + 6, T - 2, 2), Color(0.45, 0.35, 0.22))
			draw_rect(Rect2(gx + 1, gy + 6, T - 2, 1), Color(0.75, 0.62, 0.4))
	for pl in def.get("plates", []):
		var on: bool = WorldState.has_flag(pl["flag"])
		var pr := Rect2(pl["x"] * T + 2, pl["y"] * T + 2, T - 4, T - 4)
		draw_rect(pr.grow(1), Color(0, 0, 0, 0.35))
		Fx.bevel(self, pr if not on else pr.grow(-1), Color(0.8, 0.68, 0.3) if on else Color(0.55, 0.5, 0.28), 0.3 if not on else 0.1, 0.4)
		if on:
			draw_rect(Rect2(pr.get_center() - Vector2(1, 1), Vector2(2, 2)), Color(1, 0.95, 0.6, 0.6 + 0.4 * sin(t_anim * 4.0)))
	for s in def.get("signs", []):
		var sp := Vector2(s["x"] * T, s["y"] * T)
		Fx.shadow(self, sp + Vector2(8, 15), 4.0, 0.25)
		draw_rect(Rect2(sp + Vector2(7, 9), Vector2(2, 6)), Color(0.4, 0.28, 0.16))
		Fx.bevel(self, Rect2(sp + Vector2(3, 2), Vector2(10, 8)), Color(0.72, 0.55, 0.32), 0.3, 0.45)
		draw_rect(Rect2(sp + Vector2(5, 4), Vector2(6, 1)), Color(0.4, 0.28, 0.16, 0.7))
		draw_rect(Rect2(sp + Vector2(5, 6), Vector2(4, 1)), Color(0.4, 0.28, 0.16, 0.7))
	for c in def.get("chests", []):
		if not _chest_visible(c):
			continue
		var opened: bool = WorldState.has_flag(c.get("flag", ""))
		var cp := Vector2(c["x"] * T, c["y"] * T)
		if c.get("look", "") == "sparkle":
			if not opened:
				_draw_pickup(cp, String(c.get("icon", c.get("item", ""))), float(c["x"]))
			continue
		Fx.shadow(self, cp + Vector2(8, 14), 7.0, 0.3)
		if not opened:
			Fx.bevel(self, Rect2(cp + Vector2(1, 6), Vector2(T - 2, T - 8)), Color(0.5, 0.32, 0.16), 0.2, 0.4)
			Fx.bevel(self, Rect2(cp + Vector2(1, 3), Vector2(T - 2, 4)), Color(0.62, 0.4, 0.2), 0.3, 0.3)
			draw_rect(Rect2(cp + Vector2(3, 3), Vector2(2, 11)), Color(0.85, 0.7, 0.3))
			draw_rect(Rect2(cp + Vector2(11, 3), Vector2(2, 11)), Color(0.85, 0.7, 0.3))
			Fx.bevel(self, Rect2(cp + Vector2(6, 6), Vector2(4, 4)), Color(0.95, 0.8, 0.35), 0.3, 0.4)
			var tw := fposmod(t_anim * 0.7 + float(c["x"]) * 0.3, 1.0)       # occasional glint
			if tw < 0.12:
				var gp := cp + Vector2(4 + tw * 60.0, 4)
				draw_rect(Rect2(gp, Vector2(1, 1)), Color(1, 1, 0.9))
		else:
			Fx.bevel(self, Rect2(cp + Vector2(1, 6), Vector2(T - 2, T - 8)), Color(0.32, 0.22, 0.13), 0.1, 0.3)
			draw_rect(Rect2(cp + Vector2(2, 6), Vector2(T - 4, 2)), Color(0.08, 0.05, 0.04))
			draw_rect(Rect2(cp + Vector2(1, 1), Vector2(T - 2, 4)), Color(0.4, 0.27, 0.15))
	for d in def.get("doors", []):
		if d.has("show_if") and not Cond.eval(d["show_if"], WorldState):
			continue
		if d.get("lock_in_boss", false) and boss_alive():
			draw_rect(Rect2(d["x"] * T, d["y"] * T, T, T), Color(0.6, 0.6, 0.65))
	for b in blocks:
		# carved stone block: drop shadow, bevel, crack line (was flat grey square)
		var br := Rect2(b.x * T + 1, b.y * T + 1, T - 2, T - 2)
		draw_rect(Rect2(br.position + Vector2(1, 2), br.size), Color(0, 0, 0, 0.35))
		Fx.bevel(self, br, Color(0.58, 0.57, 0.6), 0.3, 0.45)
		draw_rect(br, Color(0.22, 0.21, 0.24), false, 1.0)
		draw_rect(Rect2(br.position + Vector2(3, 6), Vector2(5, 1)), Color(0.4, 0.4, 0.43))
		draw_rect(Rect2(br.position + Vector2(8, 7), Vector2(1, 3)), Color(0.4, 0.4, 0.43))
	if not portal.is_empty():
		# swirling blue gate: glow, two counter-rotating arcs, rising motes
		var pc := tile_center(portal["tile"])
		Fx.glow(self, pc, 14.0 + sin(t_anim * 4.0) * 1.5, Color(0.4, 0.8, 1.0, 0.45), 5)
		draw_arc(pc, 7.0, t_anim * 3.0, t_anim * 3.0 + PI * 1.3, 16, Color(0.8, 0.95, 1.0, 0.9), 1.0)
		draw_arc(pc, 4.5, -t_anim * 4.0, -t_anim * 4.0 + PI * 1.1, 12, Color(0.6, 0.9, 1.0, 0.9), 1.0)
		for k in 4:
			var ph := fposmod(t_anim * 0.8 + float(k) * 0.25, 1.0)
			draw_rect(Rect2(pc + Vector2(sin(float(k) * 2.3) * 6.0, 6.0 - ph * 18.0), Vector2.ONE), Color(0.85, 1.0, 1.0, 1.0 - ph))
	for n in def.get("npcs", []):
		if not _npc_visible(n):
			continue
		var c := tile_center(Vector2i(int(n["x"]), int(n["y"])))
		var ntex := Art.tex(n["id"])
		var feet := (ntex.get_height() * 0.5 - 1.0) if ntex != null else 6.0
		Fx.shadow(self, c + Vector2(0, feet), 5.0, 0.3)
		# idle: 1px breathing bob, desynced per NPC (visual only; collision uses the tile)
		var bob := -1.0 if fposmod(t_anim * 0.9 + float(int(n["x"]) * 3 + int(n["y"])) * 0.37, 1.0) < 0.5 else 0.0
		if not npc3d:
			Art.actor(self, n["id"], c + Vector2(0, bob), 12.0, Art.color_for(n["id"]))
		if c.distance_to(player.position) < 26.0:
			# talk prompt: little speech bubble bobbing above the head
			var top_y := (ntex.get_height() * 0.5) if ntex != null else 8.0
			var bp := (c + Vector2(0, -top_y - 7.0 + sin(t_anim * 5.0) * 1.0)).round()
			draw_rect(Rect2(bp + Vector2(-4, -5), Vector2(9, 8)), Color(0.08, 0.06, 0.08))
			draw_rect(Rect2(bp + Vector2(-3, -4), Vector2(7, 6)), Color(1, 0.96, 0.85))
			draw_colored_polygon(PackedVector2Array([bp + Vector2(-1, 2), bp + Vector2(2, 2), bp + Vector2(0, 4)]), Color(1, 0.96, 0.85))
			draw_rect(Rect2(bp + Vector2(0, -3), Vector2(1, 3)), Color(0.75, 0.4, 0.1))
			draw_rect(Rect2(bp + Vector2(0, 1), Vector2(1, 1)), Color(0.75, 0.4, 0.1))
	for d in drops:
		var col2 := Color(0.9, 0.2, 0.3) if d["kind"] == "heart" else (Color(0.9, 0.8, 0.3) if d["kind"] == "obol" else Color(0.3, 0.7, 0.9))
		# bobbing pickup with shadow, highlight and a blink when about to expire
		var dp: Vector2 = d["pos"]
		var hover := roundf(sin(t_anim * 4.0 + dp.x) * 1.5) - 2.0
		if d["ttl"] < 3.0 and int(d["ttl"] * 8.0) % 2 == 0:
			continue
		Fx.shadow(self, dp + Vector2(0, 3), 3.0, 0.3)
		var dc := dp + Vector2(0, hover)
		match d["kind"]:
			"heart":
				Fx.heart(self, dc + Vector2(0, -1), 3.4, col2.darkened(0.5))
				Fx.heart(self, dc + Vector2(0, -1), 2.8, col2)
				draw_rect(Rect2(dc + Vector2(-2, -2), Vector2(1, 1)), Color(1, 0.8, 0.8))
			"obol":
				var sq := absf(sin(t_anim * 3.0 + dp.y))          # spinning coin
				Fx.ellipse(self, dc, 3.0 * sq + 0.6, 3.0, Color(0.55, 0.38, 0.1))
				Fx.ellipse(self, dc, 2.3 * sq + 0.4, 2.3, col2)
			_:
				draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -4), dc + Vector2(3, 0), dc + Vector2(0, 4), dc + Vector2(-3, 0)]), col2)
				draw_rect(Rect2(dc + Vector2(-1, -2), Vector2(1, 2)), Color(0.85, 1, 1))
	# bolts and flame fx are drawn in draw_top() so they sit above actors
	if fire_overlay:
		for i in 14:
			var hx := float((i * 53) % (w * T))
			var hy := float((i * 97) % (h * T))
			draw_circle(Vector2(hx, hy), 3.0 + sin(t_anim * 9.0 + i) * 1.5, Color(1.0, 0.45, 0.1, 0.55))
			Fx.glow(self, Vector2(hx, hy), 9.0 + sin(t_anim * 7.0 + i) * 2.0, Color(1.0, 0.5, 0.15, 0.3), 3)

## Furniture and village props from a map's "props" list: {k, x, y, w?, h?}. Drawn in code (pixel bevels),
## so interiors are lived-in rooms instead of empty floors. Kinds: rug, table, bench, barrel, crate, amphora,
## bed, hearth, shelf, counter, well, boat, nets, fence, pots.
func _draw_prop(pr: Dictionary) -> void:
	var o := Vector2(int(pr["x"]) * T, int(pr["y"]) * T)
	var pw := int(pr.get("w", 1))
	var ph := int(pr.get("h", 1))
	var W := float(pw * T)
	var H := float(ph * T)
	var wood := Color(0.55, 0.36, 0.2)
	var dark := Color(0.22, 0.13, 0.08)
	match String(pr["k"]):
		"rug":
			draw_rect(Rect2(o + Vector2(1, 1), Vector2(W - 2, H - 2)), Color(0.36, 0.13, 0.11))
			draw_rect(Rect2(o + Vector2(3, 3), Vector2(W - 6, H - 6)), Color(0.5, 0.2, 0.14))
			draw_rect(Rect2(o + Vector2(5, 5), Vector2(W - 10, H - 10)), Color(0.68, 0.52, 0.28))
			draw_rect(Rect2(o + Vector2(6, 6), Vector2(W - 12, H - 12)), Color(0.5, 0.2, 0.14))
			for k in range(10, int(H) - 9, 6):          # woven rows
				draw_rect(Rect2(o + Vector2(8, k), Vector2(W - 16, 1)), Color(0.42, 0.16, 0.12))
			for k in range(4, int(W) - 4, 4):          # meander border, Greek key in two pixels
				draw_rect(Rect2(o + Vector2(k, 2), Vector2(2, 1)), Color(0.74, 0.58, 0.32))
				draw_rect(Rect2(o + Vector2(k, H - 3), Vector2(2, 1)), Color(0.74, 0.58, 0.32))
		"table":
			Fx.shadow(self, o + Vector2(W * 0.5, H - 1), W * 0.5, 0.3)
			draw_rect(Rect2(o + Vector2(2, 9), Vector2(2, 6)), dark)
			draw_rect(Rect2(o + Vector2(W - 4, 9), Vector2(2, 6)), dark)
			Fx.bevel(self, Rect2(o + Vector2(0, 3), Vector2(W, 7)), wood, 0.35, 0.45)
			draw_rect(Rect2(o + Vector2(W * 0.5 - 5, 4), Vector2(3, 2)), Color(0.9, 0.85, 0.75))   # bowl
			draw_rect(Rect2(o + Vector2(W * 0.5 + 3, 3), Vector2(2, 3)), Color(0.7, 0.45, 0.25))  # cup
		"bench":
			Fx.shadow(self, o + Vector2(W * 0.5, H - 2), W * 0.45, 0.25)
			Fx.bevel(self, Rect2(o + Vector2(1, 8), Vector2(W - 2, 4)), wood.darkened(0.1), 0.3, 0.4)
			draw_rect(Rect2(o + Vector2(2, 12), Vector2(2, 3)), dark)
			draw_rect(Rect2(o + Vector2(W - 4, 12), Vector2(2, 3)), dark)
		"barrel":
			Fx.shadow(self, o + Vector2(8, 15), 6.0, 0.3)
			Fx.bevel(self, Rect2(o + Vector2(3, 3), Vector2(10, 12)), Color(0.5, 0.32, 0.18), 0.3, 0.4)
			draw_rect(Rect2(o + Vector2(3, 5), Vector2(10, 1)), Color(0.35, 0.33, 0.33))
			draw_rect(Rect2(o + Vector2(3, 12), Vector2(10, 1)), Color(0.35, 0.33, 0.33))
			draw_rect(Rect2(o + Vector2(4, 3), Vector2(8, 2)), Color(0.62, 0.44, 0.26))
		"crate":
			Fx.shadow(self, o + Vector2(8, 15), 7.0, 0.3)
			Fx.bevel(self, Rect2(o + Vector2(2, 3), Vector2(12, 12)), Color(0.66, 0.5, 0.3), 0.3, 0.45)
			draw_line(o + Vector2(3, 4), o + Vector2(13, 14), Color(0.45, 0.32, 0.18))
			draw_rect(Rect2(o + Vector2(2, 8), Vector2(12, 1)), Color(0.45, 0.32, 0.18))
		"amphora", "pots":
			var n := 1 if pr["k"] == "amphora" else 2
			for i in n:
				var a := o + Vector2(8 + (i * 6 - 3) * (n - 1), 0)
				Fx.shadow(self, a + Vector2(0, 15), 4.0, 0.3)
				draw_rect(Rect2(a + Vector2(-3, 7), Vector2(6, 7)), Color(0.72, 0.38, 0.2))
				draw_rect(Rect2(a + Vector2(-2, 5), Vector2(4, 2)), Color(0.72, 0.38, 0.2))
				draw_rect(Rect2(a + Vector2(-1, 3), Vector2(2, 2)), Color(0.62, 0.32, 0.18))
				draw_rect(Rect2(a + Vector2(-3, 9), Vector2(6, 1)), Color(0.12, 0.08, 0.06))        # black-figure band
				draw_rect(Rect2(a + Vector2(-2, 7), Vector2(1, 4)), Color(0.88, 0.56, 0.32))        # light
		"bed":
			Fx.bevel(self, Rect2(o + Vector2(1, 1), Vector2(W - 2, H - 2)), wood.darkened(0.15), 0.3, 0.4)
			draw_rect(Rect2(o + Vector2(2, 2), Vector2(W - 4, H - 4)), Color(0.86, 0.82, 0.7))       # linen
			draw_rect(Rect2(o + Vector2(2, H * 0.45), Vector2(W - 4, H * 0.55 - 2)), Color(0.36, 0.45, 0.62))   # blanket
			draw_rect(Rect2(o + Vector2(2, H * 0.45), Vector2(W - 4, 1)), Color(0.5, 0.6, 0.78))
			draw_rect(Rect2(o + Vector2(4, 3), Vector2(W - 8, 4)), Color(0.96, 0.94, 0.88))          # pillow
		"hearth":
			Fx.bevel(self, Rect2(o + Vector2(0, 0), Vector2(W, H)), Color(0.48, 0.44, 0.42), 0.25, 0.45)
			draw_rect(Rect2(o + Vector2(3, 5), Vector2(W - 6, H - 6)), Color(0.08, 0.05, 0.04))
			var lit: bool = WorldState.has_flag("s01_hearth")
			if lit:
				for k in 4:
					var fh := 4.0 + 3.0 * absf(sin(t_anim * 7.0 + k * 1.7))
					draw_rect(Rect2(o + Vector2(5 + k * (W - 12) / 3.0, H - 2 - fh), Vector2(2, fh)), Color(1.0, 0.55 + 0.1 * k, 0.15))
				draw_rect(Rect2(o + Vector2(4, H - 3), Vector2(W - 8, 2)), Color(1, 0.85, 0.4))
				Fx.glow(self, o + Vector2(W * 0.5, H - 4), 14.0, Color(1, 0.6, 0.2, 0.25), 3)
			else:
				draw_rect(Rect2(o + Vector2(5, H - 3), Vector2(W - 10, 2)), Color(0.25, 0.22, 0.2))   # cold ash
		"shelf":
			Fx.bevel(self, Rect2(o + Vector2(0, 0), Vector2(W, H - 2)), wood.darkened(0.2), 0.25, 0.4)
			for row in [4, 10]:
				draw_rect(Rect2(o + Vector2(1, row + 3), Vector2(W - 2, 1)), wood.lightened(0.2))
				var hv := _hash(int(pr["x"]), row)
				for k in range(2, int(W) - 3, 4):
					var cc: Color = [Color(0.72, 0.38, 0.2), Color(0.85, 0.8, 0.65), Color(0.4, 0.55, 0.7), Color(0.9, 0.75, 0.3)][(hv + k) % 4]
					draw_rect(Rect2(o + Vector2(k, row), Vector2(2, 3)), cc)
		"counter":
			Fx.shadow(self, o + Vector2(W * 0.5, H - 1), W * 0.5, 0.3)
			Fx.bevel(self, Rect2(o + Vector2(0, 5), Vector2(W, 10)), wood, 0.3, 0.45)
			Fx.bevel(self, Rect2(o + Vector2(0, 3), Vector2(W, 3)), wood.lightened(0.2), 0.3, 0.3)
			draw_rect(Rect2(o + Vector2(3, 1), Vector2(3, 3)), Color(0.9, 0.75, 0.3))                # wares
			draw_rect(Rect2(o + Vector2(W - 7, 0), Vector2(3, 4)), Color(0.5, 0.7, 0.85))
		"well":
			Fx.shadow(self, o + Vector2(8, 15), 8.0, 0.35)
			Fx.bevel(self, Rect2(o + Vector2(1, 6), Vector2(14, 9)), Color(0.62, 0.6, 0.58), 0.3, 0.45)
			draw_rect(Rect2(o + Vector2(3, 7), Vector2(10, 3)), Color(0.08, 0.12, 0.2))
			draw_rect(Rect2(o + Vector2(2, 0), Vector2(1, 7)), dark)
			draw_rect(Rect2(o + Vector2(13, 0), Vector2(1, 7)), dark)
			draw_rect(Rect2(o + Vector2(1, 0), Vector2(14, 2)), Color(0.66, 0.3, 0.18))
			draw_rect(Rect2(o + Vector2(7, 2), Vector2(1, 5)), Color(0.75, 0.65, 0.45))               # rope
		"boat":
			Fx.shadow(self, o + Vector2(W * 0.5, H - 2), W * 0.48, 0.3)
			draw_rect(Rect2(o + Vector2(3, 5), Vector2(W - 6, 9)), Color(0.38, 0.24, 0.14))
			draw_rect(Rect2(o + Vector2(1, 6), Vector2(2, 6)), Color(0.38, 0.24, 0.14))
			draw_rect(Rect2(o + Vector2(W - 3, 6), Vector2(2, 6)), Color(0.38, 0.24, 0.14))
			draw_rect(Rect2(o + Vector2(3, 5), Vector2(W - 6, 2)), Color(0.62, 0.42, 0.24))
			draw_rect(Rect2(o + Vector2(5, 7), Vector2(W - 10, 5)), Color(0.24, 0.15, 0.09))       # hull inside
			draw_rect(Rect2(o + Vector2(3, 12), Vector2(W - 6, 1)), Color(0.2, 0.42, 0.62))          # painted stripe
			draw_rect(Rect2(o + Vector2(W * 0.5 - 1, 7), Vector2(2, 5)), Color(0.55, 0.38, 0.22))    # thwart
			draw_rect(Rect2(o + Vector2(2, 7), Vector2(2, 2)), Color(0.95, 0.95, 0.9))               # painted eye
			draw_rect(Rect2(o + Vector2(2, 7), Vector2(1, 1)), Color(0.1, 0.1, 0.15))
		"nets":
			draw_rect(Rect2(o + Vector2(1, 2), Vector2(1, 13)), dark)
			draw_rect(Rect2(o + Vector2(W - 2, 2), Vector2(1, 13)), dark)
			draw_rect(Rect2(o + Vector2(1, 2), Vector2(W - 2, 1)), dark)
			for yy in range(4, 13, 3):
				for xx in range(3, int(W) - 3, 3):
					draw_rect(Rect2(o + Vector2(xx, yy), Vector2(1, 1)), Color(0.85, 0.8, 0.62))
			draw_rect(Rect2(o + Vector2(3, 13), Vector2(W - 6, 1)), Color(0.85, 0.8, 0.62, 0.6))
		"pillar":
			Fx.shadow(self, o + Vector2(8, 15), 7.0, 0.35)
			Fx.bevel(self, Rect2(o + Vector2(2, 12), Vector2(12, 4)), Color(0.62, 0.6, 0.56), 0.3, 0.45)   # base
			draw_rect(Rect2(o + Vector2(4, -6), Vector2(8, 18)), Color(0.72, 0.7, 0.66))                  # fluted shaft
			for k in [5, 8, 10]:
				draw_rect(Rect2(o + Vector2(k, -6), Vector2(1, 18)), Color(0.56, 0.54, 0.52))
			draw_rect(Rect2(o + Vector2(4, -6), Vector2(1, 18)), Color(0.86, 0.84, 0.8))
			Fx.bevel(self, Rect2(o + Vector2(2, -9), Vector2(12, 3)), Color(0.74, 0.72, 0.68), 0.3, 0.45)   # capital
		"cold_brazier":
			Fx.shadow(self, o + Vector2(8, 15), 5.0, 0.35)
			draw_rect(Rect2(o + Vector2(7, 8), Vector2(2, 7)), Color(0.4, 0.4, 0.44))
			draw_rect(Rect2(o + Vector2(5, 14), Vector2(6, 1)), Color(0.4, 0.4, 0.44))
			Fx.bevel(self, Rect2(o + Vector2(3, 5), Vector2(10, 4)), Color(0.45, 0.47, 0.52), 0.35, 0.4)
			if WorldState.has_flag(String(pr.get("flag", ""))):
				for k in 3:
					var ch := 3.0 + 3.0 * absf(sin(t_anim * 8.0 + float(k) * 2.1 + float(pr["x"])))
					draw_rect(Rect2(o + Vector2(5 + k * 2, 5 - ch), Vector2(2, ch)), Color(0.45, 0.8 + 0.08 * k, 1.0))
			else:
				draw_rect(Rect2(o + Vector2(5, 4), Vector2(6, 1)), Color(0.2, 0.2, 0.22))     # dead coals
		"brazier":
			Fx.shadow(self, o + Vector2(8, 15), 5.0, 0.35)
			draw_rect(Rect2(o + Vector2(7, 8), Vector2(2, 7)), Color(0.45, 0.32, 0.18))
			draw_rect(Rect2(o + Vector2(5, 14), Vector2(6, 1)), Color(0.45, 0.32, 0.18))
			Fx.bevel(self, Rect2(o + Vector2(3, 5), Vector2(10, 4)), Color(0.7, 0.5, 0.25), 0.35, 0.4)
			for k in 3:
				var fh := 3.0 + 3.0 * absf(sin(t_anim * 8.0 + float(k) * 2.1 + float(pr["x"])))
				draw_rect(Rect2(o + Vector2(5 + k * 2, 5 - fh), Vector2(2, fh)), Color(1.0, 0.5 + 0.15 * k, 0.12))
			draw_rect(Rect2(o + Vector2(6, 3), Vector2(4, 2)), Color(1, 0.9, 0.5))
			draw_rect(Rect2(o + Vector2(-4, -4), Vector2(24, 20)), Color(1.0, 0.6, 0.2, 0.07 + 0.02 * sin(t_anim * 6.0)))   # warm halo
		"rubble":
			var hv2 := _hash(int(pr["x"]), int(pr["y"]))
			for k in 4:
				var rp := o + Vector2(2 + (hv2 >> (k * 3)) % 11, 4 + (hv2 >> (k * 3 + 2)) % 9)
				draw_rect(Rect2(rp, Vector2(3 - k % 2, 2)), Color(0.42, 0.4, 0.42))
				draw_rect(Rect2(rp, Vector2(1, 1)), Color(0.62, 0.6, 0.6))
		"fence":
			for k in range(0, int(W), 4):
				draw_rect(Rect2(o + Vector2(k + 1, 5), Vector2(2, 10)), Color(0.6, 0.45, 0.28))
				draw_rect(Rect2(o + Vector2(k + 1, 5), Vector2(2, 1)), Color(0.75, 0.6, 0.4))
			draw_rect(Rect2(o + Vector2(0, 8), Vector2(W, 2)), Color(0.5, 0.36, 0.22))
			draw_rect(Rect2(o + Vector2(0, 12), Vector2(W, 1)), Color(0.5, 0.36, 0.22))

## Something lying on the ground to pick up (quest items, laurel leaves): bobbing icon + twinkle, walkable.
func _draw_pickup(o: Vector2, icon: String, seed_x: float) -> void:
	var c := o + Vector2(8, 9 + roundf(sin(t_anim * 3.0 + seed_x) * 1.0))
	Fx.shadow(self, o + Vector2(8, 14), 4.0, 0.25)
	match icon:
		"heart_piece":     # laurel leaf
			draw_rect(Rect2(c + Vector2(-3, -1), Vector2(6, 2)), Color(0.2, 0.45, 0.18))
			draw_rect(Rect2(c + Vector2(-2, -2), Vector2(4, 4)), Color(0.32, 0.62, 0.26))
			draw_rect(Rect2(c + Vector2(-1, -3), Vector2(2, 6)), Color(0.32, 0.62, 0.26))
			draw_rect(Rect2(c + Vector2(-2, 0), Vector2(5, 1)), Color(0.62, 0.85, 0.4))      # midrib
			draw_rect(Rect2(c + Vector2(3, 1), Vector2(1, 2)), Color(0.45, 0.3, 0.15))       # stem
		"reed":
			for k in 3:
				draw_rect(Rect2(c + Vector2(-2 + k * 2, -4 + k % 2), Vector2(1, 7)), Color(0.5, 0.62, 0.26))
			draw_rect(Rect2(c + Vector2(-3, 1), Vector2(7, 1)), Color(0.85, 0.75, 0.45))       # tie
		"gold_mask":
			draw_rect(Rect2(c + Vector2(-3, -3), Vector2(6, 6)), Color(0.95, 0.75, 0.25))
			draw_rect(Rect2(c + Vector2(-2, 3), Vector2(4, 1)), Color(0.95, 0.75, 0.25))
			draw_rect(Rect2(c + Vector2(-3, -3), Vector2(6, 1)), Color(1, 0.92, 0.6))
			draw_rect(Rect2(c + Vector2(-2, -1), Vector2(1, 1)), Color(0.1, 0.06, 0.04))     # eyes
			draw_rect(Rect2(c + Vector2(1, -1), Vector2(1, 1)), Color(0.1, 0.06, 0.04))
			draw_rect(Rect2(c + Vector2(-1, 2), Vector2(2, 1)), Color(0.6, 0.42, 0.12))
		"toy_boat":
			draw_rect(Rect2(c + Vector2(-4, 0), Vector2(8, 2)), Color(0.55, 0.32, 0.16))
			draw_rect(Rect2(c + Vector2(-3, 2), Vector2(6, 1)), Color(0.4, 0.22, 0.12))
			draw_rect(Rect2(c + Vector2(0, -5), Vector2(1, 5)), Color(0.35, 0.22, 0.12))
			draw_rect(Rect2(c + Vector2(1, -5), Vector2(3, 4)), Color(0.95, 0.92, 0.85))       # sail
			draw_rect(Rect2(c + Vector2(1, -3), Vector2(3, 1)), Color(0.8, 0.3, 0.2))
		_:
			draw_rect(Rect2(c + Vector2(-2, -2), Vector2(4, 4)), Color(1, 0.88, 0.4))
	var tw := fposmod(t_anim * 0.9 + seed_x * 0.37, 1.0)                                  # twinkle
	if tw < 0.25:
		var sp := c + Vector2(3, -4)
		var a := 1.0 - tw * 4.0
		draw_rect(Rect2(sp + Vector2(-1, 0), Vector2(3, 1)), Color(1, 1, 0.9, a))
		draw_rect(Rect2(sp + Vector2(0, -1), Vector2(1, 3)), Color(1, 1, 0.9, a))

static func _hash(x: int, y: int) -> int:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)

## Marsh mud: reed tufts, puddles and stones on some tiles, so Lerna is not one flat brown sheet.
func _draw_mud_detail(x: int, y: int) -> void:
	var hv := _hash(x, y)
	var o := Vector2(x * T, y * T)
	match hv % 7:
		0, 1:   # reed tuft (sways a pixel in the wind)
			var px := 3 + (hv >> 3) % 9
			var sway := 1.0 if sin(t_anim * 1.3 + float(x) * 0.7) > 0.6 else 0.0
			for k in 3:
				var hh := 5 + (hv >> (5 + k)) % 4
				var bx := px + k * 2
				draw_rect(Rect2(o + Vector2(bx, 14 - hh), Vector2(1, hh)), Color(0.36, 0.46, 0.2))
				draw_rect(Rect2(o + Vector2(bx + sway, 14 - hh - 1), Vector2(1, 2)), Color(0.55, 0.62, 0.28))
			draw_rect(Rect2(o + Vector2(px + 2, 14 - 9), Vector2(1, 3)), Color(0.42, 0.28, 0.16))   # cattail head
		2:      # dark puddle with a glint
			var pp := o + Vector2(3 + (hv >> 4) % 6, 5 + (hv >> 7) % 6)
			draw_rect(Rect2(pp, Vector2(6, 3)), Color(0.16, 0.2, 0.16, 0.7))
			draw_rect(Rect2(pp + Vector2(1, -1), Vector2(4, 1)), Color(0.16, 0.2, 0.16, 0.7))
			draw_rect(Rect2(pp + Vector2(1, 0), Vector2(2, 1)), Color(0.6, 0.75, 0.7, 0.5))
		3:      # pebbles
			var sp := o + Vector2(4 + (hv >> 4) % 8, 6 + (hv >> 8) % 7)
			draw_rect(Rect2(sp, Vector2(2, 2)), Color(0.42, 0.38, 0.32))
			draw_rect(Rect2(sp, Vector2(1, 1)), Color(0.6, 0.55, 0.46))
			draw_rect(Rect2(sp + Vector2(4, 2), Vector2(1, 1)), Color(0.42, 0.38, 0.32))

## Plain sand: a shell, pebbles or a ripple line on some tiles.
func _draw_sand_detail(x: int, y: int) -> void:
	var hv := _hash(x, y)
	var o := Vector2(x * T, y * T)
	match hv % 9:
		0:
			var sp := o + Vector2(4 + (hv >> 4) % 8, 4 + (hv >> 8) % 8)
			draw_rect(Rect2(sp, Vector2(3, 2)), Color(0.98, 0.88, 0.82))       # shell
			draw_rect(Rect2(sp + Vector2(0, 1), Vector2(3, 1)), Color(0.85, 0.62, 0.55))
		1, 2:
			var rp := o + Vector2(2 + (hv >> 4) % 6, 3 + (hv >> 7) % 10)
			draw_rect(Rect2(rp, Vector2(6, 1)), Color(0.76, 0.66, 0.44, 0.55))   # wind ripple
			draw_rect(Rect2(rp + Vector2(2, 1), Vector2(5, 1)), Color(1, 0.95, 0.78, 0.35))
		3:
			var pp := o + Vector2(5 + (hv >> 4) % 7, 6 + (hv >> 8) % 6)
			draw_rect(Rect2(pp, Vector2(1, 1)), Color(0.55, 0.5, 0.42))
			draw_rect(Rect2(pp + Vector2(3, 1), Vector2(1, 1)), Color(0.6, 0.55, 0.45))

## Outdoor buildings: roof edges outlined + ridge highlight; the lowest row becomes the front wall
## (whitewashed plaster, timber sill, shuttered windows), so huts read as houses, not flat roofs.
func _draw_building(x: int, y: int, c: String) -> void:
	var o := Vector2(x * T, y * T)
	var wall := not "HD".contains(tile_at(x, y + 1))
	var hl := "HD".contains(tile_at(x - 1, y))
	var hr := "HD".contains(tile_at(x + 1, y))
	if ground != null and not hr:
		draw_rect(Rect2(o + Vector2(T, 5), Vector2(5, T)), Color(0.03, 0.05, 0.1, 0.22))   # the house's shade, east side
	if not wall:
		# Roof (2026-12-12): staggered clay pantiles from one baked picture (no tile-grid lines), a ridge with
		# a sunlit far slope and a shaded near slope, barge boards on the gable ends, a chimney with smoke.
		var y0 := y
		while "HD".contains(tile_at(x, y0 - 1)):
			y0 -= 1
		var y1 := y
		while "HD".contains(tile_at(x, y1 + 1)):
			y1 += 1
		var top := not "HD".contains(tile_at(x, y - 1))
		draw_texture_rect_region(_roof(), Rect2(o, Vector2(T, T)), Rect2((x % 4) * T, (y % 4) * T, T, T))
		var roof_h := float(y1 - y0) * T - (float(WALL_UP) if y1 - y0 >= 2 else 0.0)   # the wall covers its lowest px
		var ridge := roundf(roof_h * 0.42)                      # px below the roof's top edge
		var ry := float(y - y0) * T
		var far_h := clampf(ridge - ry, 0.0, float(T))
		if far_h > 0.0:
			draw_rect(Rect2(o, Vector2(T, far_h)), Color(1.0, 0.93, 0.75, 0.16))
		if far_h < float(T):
			var deep := clampf((ry + T - ridge) / maxf(1.0, roof_h - ridge), 0.0, 1.0)
			draw_rect(Rect2(o + Vector2(0, far_h), Vector2(T, T - far_h)), Color(0.22, 0.05, 0.05, 0.06 + 0.16 * deep))
		if ridge >= ry and ridge < ry + T:
			draw_rect(Rect2(o + Vector2(0, ridge - ry - 1), Vector2(T, 2)), Color(1.0, 0.86, 0.66, 0.9))
			draw_rect(Rect2(o + Vector2(0, ridge - ry + 1), Vector2(T, 1)), Color(0.3, 0.1, 0.08, 0.55))
		if top:
			draw_rect(Rect2(o, Vector2(T, 1)), Color(0.3, 0.12, 0.08, 0.8))
		if not hl:
			draw_rect(Rect2(o, Vector2(2, T)), Color(0.36, 0.2, 0.13))
			draw_rect(Rect2(o + Vector2(2, 0), Vector2(1, T)), Color(1, 0.9, 0.75, 0.25))
		if not hr:
			draw_rect(Rect2(o + Vector2(T - 2, 0), Vector2(2, T)), Color(0.3, 0.16, 0.1))
		if top and not hl and "HD".contains(tile_at(x + 1, y)):
			chimneys.append(o + Vector2(T + 4, 3))
		return
	# Front wall (2026-12-12, owner: "the houses look short"): the wall rises WALL_UP px into the roof row above
	# it (26 px against the hero's 24), with taller windows and a lit transom over the door. It is drawn from
	# the bottom row upwards, over the roof tile above (rows are drawn top to bottom). Footprint unchanged.
	var up := float(WALL_UP) if ("HD".contains(tile_at(x, y - 1)) and "HD".contains(tile_at(x, y - 2))) else 0.0
	var wo := o - Vector2(0, up)
	var plaster := Color(0.86, 0.8, 0.67)
	draw_rect(Rect2(wo, Vector2(T, T + up)), plaster)
	draw_rect(Rect2(wo, Vector2(T, (T + up) * 0.45)), Color(1, 0.97, 0.88, 0.12))        # sun on the upper wall
	draw_rect(Rect2(wo + Vector2(0, -1), Vector2(T, 4)), Color(0.42, 0.24, 0.15))        # eave overhang
	draw_rect(Rect2(wo + Vector2(0, -1), Vector2(T, 1)), Color(0.62, 0.36, 0.22))
	draw_rect(Rect2(wo + Vector2(0, 3), Vector2(T, 3)), Color(0.2, 0.12, 0.08, 0.4))     # eave shadow
	draw_rect(Rect2(o + Vector2(0, T - 3), Vector2(T, 3)), Color(0.5, 0.36, 0.22))       # timber sill
	draw_rect(Rect2(o + Vector2(0, T - 3), Vector2(T, 1)), Color(0.65, 0.5, 0.32))
	for k in 4:                                                                  # plaster texture
		var hh := (x * 13 + y * 7 + k * 5) % 11
		draw_rect(Rect2(wo + Vector2(2 + hh, 7 + (hh * 5 + k * 6) % int(8 + up)), Vector2(2, 1)), Color(0.74, 0.68, 0.56))
	if c == "H" and (x + y) % 3 == 1:                                           # shuttered window, warm light inside
		var wh := 5.0 + roundf(up * 0.5)
		var wpos := o + Vector2(5, 6 - roundf(up * 0.6))
		draw_rect(Rect2(wpos - Vector2(1, 1), Vector2(8, wh + 2)), Color(0.36, 0.24, 0.14))
		draw_rect(Rect2(wpos, Vector2(6, wh)), Color(0.95, 0.72, 0.35, 0.85 + 0.1 * sin(t_anim * 2.0 + x)))
		draw_rect(Rect2(wpos + Vector2(2, 0), Vector2(1, wh)), Color(0.36, 0.24, 0.14))
		draw_rect(Rect2(wpos + Vector2(0, roundf(wh * 0.5)), Vector2(6, 1)), Color(0.36, 0.24, 0.14))
		draw_rect(Rect2(wpos + Vector2(-3, -1), Vector2(2, wh + 2)), Color(0.3, 0.45, 0.6))   # blue shutters
		draw_rect(Rect2(wpos + Vector2(7, -1), Vector2(2, wh + 2)), Color(0.3, 0.45, 0.6))
		draw_rect(Rect2(wpos + Vector2(-2, wh + 1), Vector2(10, 1)), Color(0.5, 0.36, 0.22))  # window ledge
	if c == "D" and up > 0.0:                                                    # tall doorway: posts, lintel, lit transom
		draw_rect(Rect2(wo + Vector2(1, 5), Vector2(14, up - 4)), Color(0.36, 0.24, 0.14))
		draw_rect(Rect2(wo + Vector2(3, 7), Vector2(10, up - 8)), Color(0.98, 0.76, 0.38, 0.9 + 0.08 * sin(t_anim * 2.3 + x)))
		draw_rect(Rect2(wo + Vector2(7, 7), Vector2(2, up - 8)), Color(0.36, 0.24, 0.14))
		draw_rect(Rect2(wo + Vector2(0, 5), Vector2(T, 1)), Color(0.62, 0.45, 0.28))
	if not hl:
		draw_rect(Rect2(wo, Vector2(2, T + up)), Color(0.5, 0.36, 0.22))               # corner posts
		draw_rect(Rect2(wo, Vector2(1, T + up)), Color(0.66, 0.5, 0.33))
	if not hr:
		draw_rect(Rect2(wo + Vector2(T - 2, 0), Vector2(2, T + up)), Color(0.42, 0.3, 0.18))
	Fx.shadow(self, o + Vector2(8, T + 1), 9.0, 0.18)

static var _plank_tex: Texture2D = null

## 64x64 picture of weathered deck planks (4 px boards running east-west, staggered butt joints, nail heads).
static func _planks() -> Texture2D:
	if _plank_tex != null:
		return _plank_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in 64:
		var board := py / 4
		var in_y := py % 4
		var hb := _hash(board, 91)
		var base := Color(0.60, 0.44, 0.27).lerp(Color(0.72, 0.56, 0.36), float(hb % 100) / 100.0)
		var joint := 6 + hb % 20                              # a butt joint every 32 px, placed per board
		for px in 64:
			var col := base
			var grain := _hash(px / 3 + board * 17, board)
			col = col.darkened(0.07) if grain % 5 == 0 else (col.lightened(0.05) if grain % 7 == 0 else col)
			if in_y == 0:
				col = col.lightened(0.12)
			elif in_y == 3:
				col = col.darkened(0.38)                        # gap between boards
			var jx := (px + 64 - joint) % 32
			if jx == 0 and in_y != 3:
				col = col.darkened(0.3)
			elif (jx == 2 or jx == 30) and in_y == 1:
				col = Color(0.25, 0.2, 0.18)                    # nail
			img.set_pixel(px, py, col)
	_plank_tex = ImageTexture.create_from_image(img)
	return _plank_tex

## Boardwalk / pier / bridge tile: baked planks, a dark edge beam and its shade where the deck ends, and a
## post standing in the water at the free corners (was a grey slab picture with a grid).
func _draw_boards(x: int, y: int) -> void:
	var o := Vector2(x * T, y * T)
	draw_texture_rect_region(_planks(), Rect2(o, Vector2(T, T)), Rect2((x % 4) * T, (y % 4) * T, T, T))
	var n := tile_at(x, y - 1) == "="
	var s := tile_at(x, y + 1) == "="
	var w0 := tile_at(x - 1, y) == "="
	var e := tile_at(x + 1, y) == "="
	var beam := Color(0.33, 0.22, 0.13)
	if not n:
		draw_rect(Rect2(o, Vector2(T, 2)), beam.lightened(0.15))
	if not w0:
		draw_rect(Rect2(o, Vector2(2, T)), beam)
	if not e:
		draw_rect(Rect2(o + Vector2(T - 2, 0), Vector2(2, T)), beam.darkened(0.15))
	if not s:
		draw_rect(Rect2(o + Vector2(0, T - 3), Vector2(T, 3)), beam.darkened(0.2))
		var below := tile_at(x, y + 1)
		if below == "~" or below == "m" or below == ",":
			draw_rect(Rect2(o + Vector2(0, T), Vector2(T, 4)), Color(0.02, 0.05, 0.1, 0.3))   # shade under the deck edge
			if not w0 or not e or (x % 3 == 0):
				draw_rect(Rect2(o + Vector2(2 if not w0 else (T - 5 if not e else 6), T - 2), Vector2(3, 8)), Color(0.24, 0.16, 0.1))

static var _roof_tex: Texture2D = null

## 64x64 picture of clay pantiles (4x4 tiles, so no two neighbouring map tiles repeat): 4 px courses, each
## offset half a tile from the one above, every tile its own shade of terracotta. Baked once.
static func _roof() -> Texture2D:
	if _roof_tex != null:
		return _roof_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in 64:
		var course := py / 4
		var in_y := py % 4
		for px in 64:
			var sx := (px + (2 if course % 2 == 1 else 0)) % 64
			var tile := sx / 4
			var in_x := sx % 4
			var hv := _hash(tile + course * 31, course * 7 + 3)
			var k := float(hv % 100) / 100.0
			var col := Color(0.78, 0.40, 0.25).lerp(Color(0.88, 0.52, 0.31), k)
			if hv % 11 == 0:
				col = Color(0.66, 0.36, 0.26)                       # an older, darker tile
			if in_y == 0:
				col = col.lightened(0.14)                           # lip catches the sun
			elif in_y == 3:
				col = col.darkened(0.3)                             # shadow under the next course
			if in_x == 3:
				col = col.darkened(0.2)                             # gap between tiles
			elif in_x == 0 and in_y != 3:
				col = col.lightened(0.06)
			img.set_pixel(px, py, col)
	_roof_tex = ImageTexture.create_from_image(img)
	return _roof_tex

## Stone chimney on a roof, a few squares of smoke rising and thinning (pixel smoke, 1 draw_rect each).
func _draw_chimney(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(1, 6), Vector2(6, 2)), Color(0.2, 0.08, 0.06, 0.4))
	draw_rect(Rect2(p, Vector2(5, 7)), Color(0.62, 0.58, 0.54))
	draw_rect(Rect2(p, Vector2(1, 7)), Color(0.8, 0.77, 0.72))
	draw_rect(Rect2(p + Vector2(4, 0), Vector2(1, 7)), Color(0.42, 0.39, 0.38))
	draw_rect(Rect2(p + Vector2(-1, 0), Vector2(7, 2)), Color(0.36, 0.33, 0.33))
	draw_rect(Rect2(p + Vector2(1, 0), Vector2(3, 1)), Color(0.08, 0.06, 0.06))
	if fire_overlay:
		return
	for k in 5:
		var ph := fposmod(t_anim * 0.28 + float(k) * 0.2 + p.x * 0.013, 1.0)
		var sz := 2.0 + roundf(ph * 3.0)
		var sp := p + Vector2(2.0 + ph * 9.0 + sin(ph * 5.0 + p.x) * 2.0, -2.0 - ph * 22.0)
		draw_rect(Rect2(sp.round() - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0.93, 0.92, 0.9, 0.42 * (1.0 - ph)))

## Above-actor effects (TopLayer, z 20): particles, shock rings, glowing bolts, layered torch flames.
func draw_top(ci: CanvasItem) -> void:
	for f in fx:
		var k: float = f["ttl"] / 0.25
		Fx.glow(ci, f["pos"], 10.0 * k + 3.0, Color(1.0, 0.55, 0.15, 0.55), 4)
		ci.draw_circle(f["pos"], 3.0 * k + 1.0, Color(1.0, 0.95, 0.7, 0.9))
	for b in bolts:
		Fx.glow(ci, b["pos"], 8.0 + sin(t_anim * 30.0) * 1.0, Color(1.0, 0.5, 0.15, 0.6), 4)
		ci.draw_circle(b["pos"], 2.5, Color(1.0, 0.95, 0.7))
	for q in rings:
		var k2: float = 1.0 - float(q["t"]) / float(q["m"])
		var c: Color = q["c"]
		ci.draw_arc(q["p"], 2.0 + float(q["r"]) * k2, 0.0, TAU, 20, Color(c.r, c.g, c.b, (1.0 - k2) * 0.8), 1.0)
	for q in parts:
		var k3: float = float(q["t"]) / float(q["m"])
		var c2: Color = q["c"]
		var sz: float = maxf(1.0, roundf(float(q["s"]) * (0.5 + 0.5 * k3)))
		ci.draw_rect(Rect2((q["p"] as Vector2).round() - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(c2.r, c2.g, c2.b, minf(1.0, k3 * 1.6)))
