extends Node3D

## Pool in real 3D (owner 2026-12-30: "make it so the game isnt viewed from above only, make the graphics better"):
## the table, the balls and the cue in a pool hall. Lives in a SubViewport of pool_game.gd, which owns the rules
## engine, the HUD and the kit; this node only shows the engine's table and moves the camera.
##
## The rules engine is flat and unchanged: its units (W x H = 500 x 1000) are laid out at S metres each, the middle
## of the cloth is the world's origin, y is up, the rack's end is -z and the player's end +z.
##
## Views (`mode`): "cue" = behind the white ball, looking along the shot; "stand" = the whole table from where a
## player stands; "top" = straight down. `stage` says what is going on: "aim", "place" (ball in hand, before it is
## put down), "wait" (the computer's turn) or "roll"; in "cue" the camera goes up to see the table in all but "aim".
##
## Cheap on phones: one light with shadows, meshes built in code and joined per material (pool_mesh.gd), the shine
## of balls and wood worked out in the shader (`hall`: three lamps, the cloth, the dark room) instead of a real one.

const Engine_ = preload("res://scripts/games/pool/pool_engine.gd")
const MeshKit = preload("res://scripts/games/pool/pool_mesh.gd")
const TEX := "res://games/pool/tex/"

const S := 0.00224                   # metres per engine unit: an 8 ft table, 57 mm balls
const HW := Engine_.W * S / 2.0
const HL := Engine_.H * S / 2.0
const BALL := Engine_.R * S
const CUSHION := 22.0                # engine units: cushion, then wood out to EDGE
const EDGE := 70.0
const RAIL_Y := 0.046                # top of the wood
const NOSE_Y := 0.040                # top of the cushions
const HOLE_CORNER := 27.5
const HOLE_SIDE := 24.5
const FLOOR_Y := -0.80
const LAMP_Y := 1.0
const ROOM := Vector2(3.4, 4.0)      # half width, half length
const CUE_LEN := 1.45

const FELT := {"classic": Color("1b6a3f"), "voodoo": Color("171544")}

var mode := "cue"
var stage := "aim"
var safe := Rect2()                  # the part of the view no button covers (px)
var frozen := false                  # the camera holds still (the white ball is being dragged)
var pitch := deg_to_rad(20.0)        # "cue": how high the camera sits
var voodoo := false
var built := false

var cam: Camera3D
var env: Environment
var lamps: Array = []                # SpotLight3D
var fixture: Node3D                  # the lamps you see; pulled up out of the way of a high camera
var mats := {}                       # name -> Material
var sign_mats: Array = []            # the neon sign: tube, glow
var balls: Array = []                # MeshInstance3D per number
var ball_mats: Array = []
var blobs: MultiMesh                 # the soft dark spot under each ball
var cue: Node3D
var cue_mats: Array = []             # butt, rings
var guide: ImmediateMesh
var guide_node: MeshInstance3D
var ghost: MeshInstance3D

var _last: Array = []                # where each ball was (engine units), or null
var _fall := {}                      # number -> {"p", "v", "y", "vy", "c"}: dropping into a pocket
var _drop := {}                      # number -> height left, a ball put back on the table
var _aim := -PI / 2.0
var _cue_pull := 0.05
var _strike := -1.0                  # seconds since the cue hit; < 0 = not striking
var _strike_from := 0.05
var _pose := Transform3D()
var _fov := 60.0
var _rate := 4.0
var _key := ""
var _laid := Vector2.ZERO
var _snap := true
var _yaw := 0.0                      # of the raised camera in "cue"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # builds while the Landing pauses the tree
	for i in 16:
		_last.append(null)

# ---------- first drawing, one shader at a time ----------
# As in Air Hockey: the first drawing of a shader compiles it, up to seconds each on a slow PC, so the pieces
# start hidden and come in group by group behind the Landing. Eight shaders in all: a new material should be one of
# `_shader_mat` below, `_plain` (lit) or `_flat_mat` (unshaded, see-through), not a new kind.

var _todo: Array = [_build_env, _shader_mat.bind(CLOTH), _shader_mat.bind(_shiny(WOOD)), _shader_mat.bind(_shiny(BALL_SH)),
	_shader_mat.bind(FLOOR), _shader_mat.bind(WALL), _keep_plain, _keep_flat,
	_build_table, _build_balls, _build_cue, _build_room, _build_lamps]
var _kept: Array = []                # one of each built-in kind, so that its shader stays loaded
var _groups := {}
var _warm: Array = []

## Builds the next part, or shows the next group; false when all is in.
func warm_step() -> bool:
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
		for g in find_children("*", "GeometryInstance3D", true, false):
			if g.has_meta("warm"):
				continue
			g.set_meta("warm", true)
			var key := _shader_key(g)
			if not _groups.has(key):
				_groups[key] = []
				_warm.append(_groups[key])
			_groups[key].append(g)
			g.visible = false
		if _todo.is_empty():
			built = true
			set_skin(voodoo)
		return true
	if _warm.is_empty():
		return false
	for g in _warm.pop_front():
		g.visible = true
	return true

static func _shader_key(g: GeometryInstance3D) -> String:
	var m: Material = g.material_override
	if m is ShaderMaterial:
		return str(m.shader.get_instance_id())
	if m is StandardMaterial3D:
		return "%d %d %s" % [m.transparency, m.shading_mode, m.emission_enabled]
	return g.get_class()

## The small graphics chips built into cheap Intel PCs (same rule as Air Hockey and Mini Golf 3D).
static func weak_gpu() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

static func old_adreno() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Adreno" in gpu and gpu.to_int() < 700

# ---------- public ----------

## Table point (engine units) -> world, h metres above the cloth.
static func w3(p: Vector2, h := 0.0) -> Vector3:
	return Vector3((p.x - Engine_.W / 2.0) * S, h, (p.y - Engine_.H / 2.0) * S)

## Screen point (px of the view) -> engine units, at the height of the balls' middle.
func screen_to_table(p: Vector2) -> Vector2:
	if cam == null:
		return Vector2(Engine_.W, Engine_.H) / 2.0
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var w: Vector3
	if d.y > -0.02:                  # at or above the horizon: far away, that way
		w = o + Vector3(d.x, 0, d.z).normalized() * 30.0
	else:
		w = o + d * ((BALL - o.y) / d.y)
	return Vector2(w.x / S + Engine_.W / 2.0, w.z / S + Engine_.H / 2.0)

## Engine units -> screen px.
func table_to_screen(p: Vector2) -> Vector2:
	return cam.unproject_position(w3(p, BALL)) if cam else Vector2.ZERO

func set_mode(m: String) -> void:
	mode = m

## Straight to where it should be, no glide (a new game, a resumed one).
func snap() -> void:
	_snap = true

## The next change of view or aim is a slow glide.
func glide() -> void:
	_rate = 3.0

func forget_balls() -> void:
	_strike = -1.0
	_fall.clear()
	_drop.clear()
	for i in 16:
		_last[i] = null
	for i in balls.size():
		balls[i].basis = _start_basis(i)

func set_cue_look(look: Array) -> void:
	if cue_mats.is_empty():
		return
	cue_mats[0].albedo_color = look[1]
	cue_mats[1].albedo_color = look[2]
	for m in cue_mats:
		m.emission = look[3]
		m.emission_energy_multiplier = 1.1 if voodoo else 0.0

## Ball colours by number (1-7) of the look in use.
func set_ball_colors(cols: Dictionary) -> void:
	for i in range(1, ball_mats.size()):
		var c: Color = Color("121214") if i == 8 else cols[i if i < 8 else i - 8]
		if voodoo:
			c = Color.from_hsv(c.h, minf(1.0, c.s * 1.25), c.v * 0.72)   # the neon colours are made for a flat screen: deeper under a lamp
		ball_mats[i].set_shader_parameter("col", c)

func set_skin(on: bool) -> void:
	voodoo = on
	if not built:
		return
	var id := "voodoo" if on else "classic"
	var felt: Color = FELT[id]
	var light := Color("cdb8ff") if on else Color("ffe9c8")
	mats.cloth.set_shader_parameter("felt", felt)
	mats.cloth.set_shader_parameter("logo", load(TEX + "logo_%s.jpg" % id))
	mats.cloth.set_shader_parameter("logo_base", Color("1a1849") if on else Color("297d4b"))
	mats.cloth.set_shader_parameter("logo_glow", 0.55 if on else 0.0)
	mats.cushion.set_shader_parameter("felt", felt.darkened(0.12))
	mats.wood.set_shader_parameter("tint", Vector3(0.42, 0.36, 0.52) if on else Vector3(0.80, 0.62, 0.56))
	mats.body.set_shader_parameter("tint", Vector3(0.24, 0.2, 0.32) if on else Vector3(0.50, 0.38, 0.34))
	mats.trim.albedo_color = Color("3b2c66") if on else Color("c79a4a")
	mats.strip.emission = Color("9b4dff")
	mats.strip.emission_energy_multiplier = 2.4 if on else 0.0
	mats.strip.albedo_color = Color("9b4dff") if on else Color("8a6530")
	mats.wall.set_shader_parameter("paint", Color("241046") if on else Color("1f4437"))
	mats.wall.set_shader_parameter("light_col", Color("c04dff") if on else Color("ffc27a"))
	mats.wall.set_shader_parameter("wood_k", 0.35 if on else 0.8)
	mats.floor.set_shader_parameter("tint", Color("6a5aa8") if on else Color("c9b49c"))
	mats.sconce.albedo_color = Color("ff5ce0") if on else Color("ffd9a0")
	mats.sconce.emission = mats.sconce.albedo_color
	mats.shade.albedo_color = Color("2a1650") if on else Color("0f4a34")
	mats.picture.albedo_texture = load(TEX + "logo_%s.jpg" % id)
	for m in [mats.wood, mats.body] + ball_mats:
		m.set_shader_parameter("felt", felt)
		m.set_shader_parameter("lamp", light)
		m.set_shader_parameter("room", Color("1c0f38") if on else Color("33211a"))
	for i in ball_mats.size():
		ball_mats[i].set_shader_parameter("glow", (0.16 if i != 8 else 0.0) if on else 0.0)
		ball_mats[i].set_shader_parameter("rim", Color("5aa8ff") * 1.8 if on else Color.BLACK)
	for i in lamps.size():
		lamps[i].light_color = light
		lamps[i].light_energy = (1.75 if i == 0 else 0.7) * (1.1 if on else 1.0)
	env.ambient_light_color = Color("6a55b8") if on else Color("b89a80")
	env.ambient_light_energy = 0.42 if on else 0.30
	env.background_color = Color("05030b") if on else Color("0a0705")
	var tube := Color("ff4fe0") if on else Color("ff5a3a")
	sign_mats[0].albedo_color = Color(tube.lerp(Color.WHITE, 0.55) * 1.3, 1.0)
	sign_mats[1].albedo_color = Color(tube, 0.9)
	_snap = true

## Everything on the table, every frame. `aiming`: show the cue along `aim`, pulled back by `power`, at `spin`.
func show_table(engine, aim: float, power: float, spin: Vector2, aiming: bool, delta: float) -> void:
	_aim = aim
	if not built:
		return
	for i in 16:
		var b: Dictionary = engine.balls[i]
		var node: MeshInstance3D = balls[i]
		var p: Vector2 = b.p
		if b.in:
			_fall.erase(i)
			var was = _last[i]
			if was == null and _strike >= 0.0:
				_drop[i] = 0.05       # put back on the table: it is set down
			if was != null:
				_roll(node, i, p - (was as Vector2), engine)
			var up: float = _drop.get(i, 0.0)
			if up > 0.0:
				up = maxf(0.0, up - delta * 0.22)
				_drop[i] = up
			node.position = w3(p, BALL + up)
			node.visible = true
			_last[i] = p
			blobs.set_instance_transform(i, Transform3D(Basis(), w3(p, 0.0008)))
		else:
			if _last[i] != null:      # just went in
				_fall[i] = _pocket_fall(_last[i], node, delta)
				_last[i] = null
			if _fall.has(i):
				_step_fall(i, node, delta)
			else:
				node.visible = false
			blobs.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -5, 0)))
	_place_cue(engine.balls[0].p, power, spin, aiming, delta)

func strike(power: float) -> void:
	_strike = 0.0
	_strike_from = _pull(power)
	_yaw = _good_yaw(_aim)

## Lines and rings on the cloth. lines: [from, to, colour, px]; rings: [middle, radius, colour, px] (engine units).
func set_guide(lines: Array, rings: Array, ghost_at = null, ghost_col := Color.WHITE) -> void:
	if not built:
		return
	guide.clear_surfaces()
	ghost.visible = ghost_at != null
	if ghost_at != null:
		ghost.position = w3(ghost_at, BALL)
		(ghost.material_override as StandardMaterial3D).albedo_color = Color(ghost_col, 0.16)
	_guide_open = false               # opened by the first piece: an empty surface is an error
	for l in lines:
		var a := w3(l[0], 0.0016)
		var b := w3(l[1], 0.0016)
		var d := (b - a)
		if d.length() < 0.001:
			continue
		var side := Vector3(-d.z, 0, d.x).normalized()
		# cut in pieces, each as wide as it takes to look the same from the camera
		var parts := 6
		for k in parts:
			var p := a.lerp(b, float(k) / parts)
			var q := a.lerp(b, float(k + 1) / parts)
			_strip(p, q, side * _px(p) * l[3], side * _px(q) * l[3], l[2])
	for r in rings:
		var c := w3(r[0], 0.0018)
		var rr: float = r[1] * S
		var w: float = _px(c) * r[3]
		for k in 36:
			var u := Vector3(cos(TAU * k / 36.0), 0, sin(TAU * k / 36.0))
			var u2 := Vector3(cos(TAU * (k + 1) / 36.0), 0, sin(TAU * (k + 1) / 36.0))
			_strip(c + u * rr, c + u2 * rr, u * w, u2 * w, r[2])
	if _guide_open:
		guide.surface_end()

## Half a line's width at p, in metres, for a line of one unit: about 1/700 of the screen, wherever the camera is.
func _px(p: Vector3) -> float:
	return clampf(cam.global_position.distance_to(p) * tan(deg_to_rad(cam.fov) / 2.0) / 500.0, 0.0005, 0.006)

var _guide_open := false

func _strip(a: Vector3, b: Vector3, wa: Vector3, wb: Vector3, col: Color) -> void:
	if not _guide_open:
		_guide_open = true
		guide.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [a - wa, a + wa, b + wb, a - wa, b + wb, b - wb]:
		guide.surface_set_color(col)
		guide.surface_add_vertex(p)

# ---------- balls ----------

## Numbers mostly up, each a little turned.
static func _start_basis(i: int) -> Basis:
	var b := Basis(Vector3.RIGHT, -PI / 2.0 + 1.05 * sin(i * 2.4 + 1.0))
	return Basis(Vector3.UP, 1.1 * sin(i * 5.1)) * Basis(Vector3.BACK, 0.8 * sin(i * 3.7)) * b

func _roll(node: MeshInstance3D, i: int, dp: Vector2, engine) -> void:
	var l := dp.length()
	if l < 0.0005 or l > 160.0:       # still, or picked up and put elsewhere
		return
	var k := 1.0
	if i == 0:                        # the white ball shows its spin
		k = clampf(engine.roll / Engine_.NATURAL_ROLL, -1.6, 2.2)
		node.basis = Basis(Vector3.UP, engine.side * l * S / BALL * 0.5) * node.basis
	node.basis = (Basis(Vector3(dp.y, 0, -dp.x) / l, l * S / BALL * k) * node.basis).orthonormalized()

func _pocket_fall(p: Vector2, node: MeshInstance3D, delta: float) -> Dictionary:
	var best := INF
	var c := Vector2.ZERO
	for k in Engine_.POCKETS:
		if p.distance_to(k) < best:
			best = p.distance_to(k)
			c = k
	return {"p": p, "v": (c - p) * 7.0, "y": node.position.y, "vy": 0.0, "c": c, "t": 0.0, "d": delta}

func _step_fall(i: int, node: MeshInstance3D, delta: float) -> void:
	var f: Dictionary = _fall[i]
	f.t += delta
	f.vy -= 6.0 * delta
	f.p += f.v * delta
	var off: Vector2 = f.p - f.c
	var room := (HOLE_CORNER if absf(f.c.y - Engine_.H / 2.0) > 10.0 else HOLE_SIDE) - Engine_.R
	if off.length() > room and f.y < BALL * 0.6:   # against the inside of the pocket
		f.p = f.c + off.normalized() * room
		f.v = -f.v * 0.3
	if off.length() < room + 6.0 or f.t > 0.12:
		f.y += f.vy * delta
	node.position = w3(f.p, f.y)
	node.basis = Basis(Vector3(1, 0, 0.4).normalized(), delta * 9.0) * node.basis
	if f.y < -0.13:
		_fall.erase(i)
		node.visible = false

# ---------- the cue ----------

static func _pull(power: float) -> float:
	return (10.0 + power * 60.0) * S

func _place_cue(ball: Vector2, power: float, spin: Vector2, aiming: bool, delta: float) -> void:
	if aiming:
		_strike = -1.0
		_cue_pull = lerpf(_cue_pull, _pull(power), minf(1.0, delta * 16.0))
		_put_cue(ball, _aim, _cue_pull, spin, 0.0)
		cue.visible = true
		return
	if _strike < 0.0:
		cue.visible = false
		return
	# The hit: forward in a blink, a short follow-through, then up and away.
	_strike += delta
	if _strike > 0.42:
		cue.visible = false
		return
	if _strike < 0.06:
		_cue_pull = lerpf(_strike_from, -0.03, _strike / 0.06)
	else:
		_cue_pull = lerpf(-0.03, 0.35, smoothstep(0.12, 0.42, _strike))
	_put_cue(_hit_at, _hit_aim, _cue_pull, Vector2.ZERO, smoothstep(0.12, 0.42, _strike) * 0.25)

var _hit_at := Vector2.ZERO
var _hit_aim := 0.0

func _put_cue(ball: Vector2, aim: float, pull: float, spin: Vector2, lift: float) -> void:
	if _strike < 0.0:
		_hit_at = ball
		_hit_aim = aim
	var d2 := Vector2.RIGHT.rotated(aim)
	# How steep the cue must lie to clear the cushion (or wood) behind the white ball.
	var back := _edge_distance(ball, -d2) * S
	var need := atan2(RAIL_Y + 0.016 - BALL, maxf(back, 0.03))
	var tilt := clampf(maxf(deg_to_rad(4.0), need), 0.0, deg_to_rad(38.0))
	var f := Vector3(d2.x, 0, d2.y)
	var right := Vector3(-d2.y, 0, d2.x)
	var ahead := (f * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
	var up := right.cross(ahead)
	var at := w3(ball, BALL + lift) + right * spin.x * BALL * 0.6 + Vector3.UP * spin.y * BALL * 0.6
	cue.transform = Transform3D(Basis(right, up, -ahead), at - ahead * (BALL + pull))

## From p along d to the cushions (engine units).
static func _edge_distance(p: Vector2, d: Vector2) -> float:
	var t := INF
	if absf(d.x) > 0.0001:
		t = minf(t, ((Engine_.W if d.x > 0.0 else 0.0) - p.x) / d.x)
	if absf(d.y) > 0.0001:
		t = minf(t, ((Engine_.H if d.y > 0.0 else 0.0) - p.y) / d.y)
	return maxf(t, 0.0)

# ---------- camera ----------

func _process(delta: float) -> void:
	if cam == null:
		return
	var s := get_viewport().get_visible_rect().size
	if s.x < 10.0 or s.y < 10.0:
		return
	if s != _laid:
		_laid = s
		_snap = true
	var low := mode == "cue" and stage == "aim"
	var key := "low" if low else mode
	if key != _key:
		_key = key
		_rate = 2.6                   # a new view: glide there, then follow closely
	_rate = minf(_rate + delta * 9.0, 18.0)
	if frozen and not _snap:
		return
	var want := _cue_pose(s) if low else _table_pose(s)
	var fov := _lens(s) if low else 34.0
	if _snap:
		_snap = false
		_pose = want
		_fov = fov
	else:
		var k := 1.0 - exp(-_rate * delta)
		_pose = Transform3D(Basis(_pose.basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), k)), _pose.origin.lerp(want.origin, k))
		_fov = lerpf(_fov, fov, k)
	cam.transform = _pose
	cam.fov = _fov
	if fixture:
		var up := smoothstep(0.75, 1.25, _pose.origin.y)
		fixture.position.y = up * 1.6
		fixture.visible = up < 1.0

func _lens(s: Vector2) -> float:
	return 52.0 if s.y > s.x else 38.0

func _white() -> Vector3:
	return w3(_last[0], BALL) if _last[0] != null else Vector3(0, BALL, HL * 0.64)

## Behind the white ball, along the shot; the ball sits two thirds down the free part of the screen.
func _cue_pose(s: Vector2) -> Transform3D:
	var d2 := Vector2.RIGHT.rotated(_aim)
	var f := Vector3(d2.x, 0, d2.y)
	var dist := lerpf(0.78, 1.55, clampf(pitch / deg_to_rad(62.0), 0.0, 1.0))
	var pos := _white() - f * cos(pitch) * dist + Vector3.UP * sin(pitch) * dist
	var area := safe if safe.size.x > 10.0 else Rect2(Vector2.ZERO, s)
	var y := (area.position.y + area.size.y * 0.70) / s.y
	var down := atan((y * 2.0 - 1.0) * tan(deg_to_rad(_lens(s)) / 2.0))
	return Transform3D(_look(atan2(-f.x, -f.z), pitch - down), pos)

## Right, up and back of a camera turned `yaw` round the table and tilted down by `tilt`.
static func _look(yaw: float, tilt: float) -> Basis:
	var fwd := Vector3(-sin(yaw) * cos(tilt), -sin(tilt), -cos(yaw) * cos(tilt))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	return Basis(right, right.cross(fwd), -fwd)

## The raised camera stays on the shooter's side, but turned so that the long table fits the screen.
func _good_yaw(aim: float) -> float:
	var d2 := Vector2.RIGHT.rotated(aim)
	var yaw := atan2(-d2.x, -d2.y)
	var wide := safe.size.x > safe.size.y
	var home := snappedf(yaw - (PI / 2.0 if wide else 0.0), PI) + (PI / 2.0 if wide else 0.0)
	return home + clampf(wrapf(yaw - home, -PI, PI), -0.45, 0.45)

## The whole table in the free part of the screen.
func _table_pose(s: Vector2) -> Transform3D:
	var area := safe if safe.size.x > 10.0 else Rect2(Vector2.ZERO, s)
	area = area.grow(-6.0)
	var wide := area.size.x > area.size.y
	var yaw := PI / 2.0 if wide else 0.0
	var tilt := deg_to_rad(89.9)
	if mode == "stand":
		tilt = deg_to_rad(38.0)
	elif mode == "cue":
		tilt = deg_to_rad(42.0)
		yaw = _yaw if stage != "place" else yaw
	var b := _look(yaw, tilt)
	var t := tan(deg_to_rad(34.0) / 2.0)
	var pts: Array = []
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			pts.append(Vector3(x * (HW + EDGE * S), RAIL_Y, z * (HL + EDGE * S)))
			pts.append(Vector3(x * (HW + EDGE * S), -0.04, z * (HL + EDGE * S)))
	var mid := Vector3.ZERO
	var dist := 4.0
	for i in 14:
		var pos := mid + b.z * dist
		var lo := Vector2(INF, INF)
		var hi := -lo
		for p in pts:
			var q: Vector3 = (p - pos) * b      # into the camera's axes
			var depth := maxf(-q.z, 0.05)
			var px := Vector2(q.x, -q.y) / (depth * t) * s.y / 2.0 + s / 2.0
			lo = lo.min(px)
			hi = hi.max(px)
		var size := hi - lo
		var off := (lo + hi) / 2.0 - area.get_center()
		var mpp := 2.0 * dist * t / s.y
		mid += (b.x * off.x - b.y * off.y) * mpp
		dist *= maxf(size.x / area.size.x, size.y / area.size.y)
	return Transform3D(b, mid + b.z * dist)

# ---------- building ----------

func _tex(name_: String) -> Texture2D:
	return load(TEX + name_)

func _add(m: Mesh, mat: Material, shadow := true, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _shader_mat(code: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	m.shader = _shaders[code]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static var _shaders := {}

## A shader that uses `hall`: HALL first, then the rest of the code.
static func _shiny(code: String) -> String:
	return HALL + code.trim_prefix("shader_type spatial;")

## Plain material; emission is always on (black = off) so all of them share one shader.
func _plain(col: Color, rough := 0.6, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = glow
	return m

## Unshaded and see-through, coloured by the corners: the aiming lines, the ghost ball, the shade under the balls.
func _flat_mat(order: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = order
	return m

func _keep_plain() -> void:
	_kept.append(_plain(Color.WHITE))
	_kept.back().get_rid()

func _keep_flat() -> void:
	_kept.append(_flat_mat(0))
	_kept.back().get_rid()

func _build_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	# Glow loses the Vulkan device on older Adreno drivers (Galaxy A52); too heavy for small Intel chips.
	env.glow_enabled = not old_adreno() and not weak_gpu()
	env.glow_intensity = 0.7
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.near = 0.04
	cam.far = 24.0
	cam.current = true
	add_child(cam)
	for z in [0.0, -0.8, 0.8]:
		var l := SpotLight3D.new()
		l.position = Vector3(0, 1.5 if z == 0.0 else LAMP_Y + 0.1, z)
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.spot_range = 4.2 if z == 0.0 else 2.4
		l.spot_angle = 52.0 if z == 0.0 else 60.0
		l.spot_attenuation = 0.55
		l.spot_angle_attenuation = 0.7
		l.light_specular = 0.25
		if z == 0.0:
			l.shadow_enabled = true
			l.shadow_blur = 1.6
			l.shadow_bias = 0.02
			l.shadow_normal_bias = 0.6
		add_child(l)
		lamps.append(l)

## Engine units -> metres, for the outlines below.
static func _m(p: Vector2) -> Vector2:
	return (p - Vector2(Engine_.W, Engine_.H) / 2.0) * S

## An outline drawn for the top left quarter, turned over into quarter (fx, fy).
static func _quarter(pts: Array, fx: bool, fy: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(_m(Vector2(Engine_.W - p.x if fx else p.x, Engine_.H - p.y if fy else p.y)))
	return out

static func _arc(c: Vector2, r: float, from: Vector2, via: Vector2, to: Vector2, steps := 16) -> Array:
	var a0 := (from - c).angle()
	var av := wrapf((via - c).angle() - a0, 0.0, TAU)
	var a1 := wrapf((to - c).angle() - a0, 0.0, TAU)
	if av > a1:
		a1 -= TAU
	var out: Array = []
	for i in steps + 1:
		out.append(c + Vector2.RIGHT.rotated(a0 + a1 * i / steps) * r)
	return out

func _build_table() -> void:
	var W := Engine_.W
	var H := Engine_.H
	mats["cloth"] = _shader_mat(CLOTH, {"weave": _tex("cloth.jpg"), "kitchen": 0.0})
	mats["cushion"] = _shader_mat(CLOTH, {"weave": _tex("cloth.jpg"), "bed": 0.0})
	mats["wood"] = _shader_mat(_shiny(WOOD), {"wood": _tex("wood.jpg"), "gloss": 1.0})
	mats["body"] = _shader_mat(_shiny(WOOD), {"wood": _tex("wood.jpg"), "gloss": 0.5})
	mats["leather"] = _plain(Color("20120c"), 0.42)
	mats["hole"] = _plain(Color("050404"), 0.9)
	mats["trim"] = _plain(Color("c79a4a"), 0.32, 0.8)
	mats["pearl"] = _plain(Color("efe6cf"), 0.25, 0.0, 0.12)
	mats["strip"] = _plain(Color("8a6530"), 0.4)

	# The cloth, with the six holes cut out of its edge.
	var bed: Array = [PackedVector2Array([Vector2(-CUSHION, -CUSHION), Vector2(W + CUSHION, -CUSHION), Vector2(W + CUSHION, H + CUSHION), Vector2(-CUSHION, H + CUSHION)])]
	for k in Engine_.POCKETS.size():
		var r := HOLE_SIDE if k == 2 or k == 3 else HOLE_CORNER
		var hole := PackedVector2Array()
		for i in 40:
			hole.append((Engine_.POCKETS[k] as Vector2) + Vector2.RIGHT.rotated(TAU * i / 40.0) * r)
		var next: Array = []
		for piece in bed:
			next.append_array(Geometry2D.clip_polygons(piece, hole))
		bed = next
	var cloth := MeshKit.new()
	for piece in bed:
		var out := PackedVector2Array()
		for p in piece:
			out.append(_m(p))
		cloth.flat(out, 0.0)
	_add(cloth.mesh(), mats.cloth, false)

	var cushions := MeshKit.new()
	var wood := MeshKit.new()
	var leather := MeshKit.new()
	var trim := MeshKit.new()
	var holes := MeshKit.new()
	var c0: Vector2 = Engine_.POCKETS[0]
	var c2: Vector2 = Engine_.POCKETS[2]
	var cm := Engine_.CORNER_MOUTH
	var sm := H / 2.0 - Engine_.SIDE_MOUTH      # where the long cushion ends at the side pocket
	var e := EDGE
	var q := CUSHION
	for fx in [false, true]:
		for fy in [false, true]:
			cushions.prism(_quarter([Vector2(0, cm), Vector2(0, sm), Vector2(-q, sm + 4), Vector2(-q, cm - 14)], fx, fy), 0.0, NOSE_Y, 0.012)
			wood.prism(_quarter([Vector2(-q, 40), Vector2(-q, H / 2.0 - 34), Vector2(-e, H / 2.0 - 34), Vector2(-e, 40)], fx, fy), -0.07, RAIL_Y, 0.007)
			# the leather cap round the corner pocket
			var a := Vector2(-q, cm - 14)
			var b := Vector2(cm - 14, -q)
			var cap: Array = [Vector2(40, -e)]
			for i in 7:                       # the table's rounded corner
				var t := PI * 1.5 - PI / 2.0 * i / 6.0
				cap.append(Vector2(-e + 24, -e + 24) + Vector2(cos(t), sin(t)) * 24.0)
			cap.append_array([Vector2(-e, 40), Vector2(-q, 40), a])
			cap.append_array(_arc(c0, HOLE_CORNER, a, c0 - Vector2.ONE, b))
			cap.append_array([b, Vector2(40, -q)])
			leather.prism(_quarter(cap, fx, fy), -0.07, RAIL_Y + 0.002, 0.007)
		# side pocket
		var s0 := Vector2(-q, H / 2.0 + 22)
		var s1 := Vector2(-q, H / 2.0 - 22)
		var side: Array = [Vector2(-e, H / 2.0 - 34), Vector2(-e, H / 2.0 + 34), Vector2(-q, H / 2.0 + 34), s0]
		side.append_array(_arc(c2, HOLE_SIDE, s0, c2 - Vector2.RIGHT, s1))
		side.append_array([s1, Vector2(-q, H / 2.0 - 34)])
		leather.prism(_quarter(side, fx, false), -0.07, RAIL_Y + 0.002, 0.007)
	for fy in [false, true]:
		cushions.prism(_quarter([Vector2(cm, 0), Vector2(W - cm, 0), Vector2(W - cm + 14, -q), Vector2(cm - 14, -q)], false, fy), 0.0, NOSE_Y, 0.012)
		wood.prism(_quarter([Vector2(40, -q), Vector2(W - 40, -q), Vector2(W - 40, -e), Vector2(40, -e)], false, fy), -0.07, RAIL_Y, 0.007, false)
	for k in Engine_.POCKETS.size():
		var r := (HOLE_SIDE if k == 2 or k == 3 else HOLE_CORNER) * S
		var at := w3(Engine_.POCKETS[k])
		holes.lathe([Vector2(0.001, -0.15), Vector2(r, -0.15), Vector2(r, 0.0)], Transform3D(Basis(), at), 28, true)
	_add(cushions.mesh(), mats.cushion)
	_add(wood.mesh(), mats.wood)
	_add(leather.mesh(), mats.leather)
	_add(holes.mesh(), mats.hole, false)

	# Diamonds: quarters of the short rail, eighths of the long ones.
	var pearl := MeshKit.new()
	for sgn in [-1.0, 1.0]:
		for i in range(1, 4):
			_diamond(pearl, Vector3((i / 4.0 - 0.5) * W * S, RAIL_Y + 0.0006, sgn * (HL + (q + e) / 2.0 * S)))
		for i in range(1, 8):
			if i != 4:
				_diamond(pearl, Vector3(sgn * (HW + (q + e) / 2.0 * S), RAIL_Y + 0.0006, (i / 8.0 - 0.5) * H * S))
	_add(pearl.mesh(), mats.pearl, false)

	# Body, legs, a band of trim under the rails.
	var body := MeshKit.new()
	var bw := HW + EDGE * S - 0.02
	var bl := HL + EDGE * S - 0.02
	for sgn in [-1.0, 1.0]:
		body.box(Vector3(sgn * (bw - 0.02), -0.15, 0), Vector3(0.04, 0.17, bl * 2.0))
		body.box(Vector3(0, -0.15, sgn * (bl - 0.02)), Vector3(bw * 2.0, 0.17, 0.04))
		trim.box(Vector3(sgn * (bw + 0.001), -0.215, 0), Vector3(0.01, 0.012, bl * 2.0 + 0.01))
		trim.box(Vector3(0, -0.215, sgn * (bl + 0.001)), Vector3(bw * 2.0 + 0.01, 0.012, 0.01))
	body.box(Vector3(0, -0.23, 0), Vector3(bw * 2.0 - 0.02, 0.01, bl * 2.0 - 0.02))
	var h := -FLOOR_Y
	for x in [-1.0, 1.0]:
		for z in [-1.0, 0.0, 1.0]:
			body.lathe([Vector2(0.045, -h), Vector2(0.06, -h + 0.03), Vector2(0.06, -h + 0.06), Vector2(0.035, -h + 0.09), Vector2(0.05, -h + 0.22), Vector2(0.075, -h + 0.36), Vector2(0.06, -h + 0.42), Vector2(0.085, -h + 0.46), Vector2(0.085, -0.22)],
				Transform3D(Basis(), Vector3(x * (bw - 0.12), 0, z * (bl - 0.14))), 16)
	_add(body.mesh(), mats.body)
	_add(trim.mesh(), mats.strip, false)

	# What is drawn on the cloth: aiming lines, the ghost ball.
	guide = ImmediateMesh.new()
	guide_node = _add(guide, _flat_mat(2), false)
	guide_node.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 2, 8))

func _diamond(k: MeshKit, at: Vector3) -> void:
	var r := 0.0085
	var up := Vector3.UP
	k.quad(at + Vector3(r * 0.62, 0, 0), at + Vector3(0, 0, r), at - Vector3(r * 0.62, 0, 0), at - Vector3(0, 0, r), up, up, up, up)

func _build_balls() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = BALL
	sphere.height = BALL * 2.0
	sphere.radial_segments = 36
	sphere.rings = 18
	var digits := _tex("balls.png")
	for i in 16:
		var m := _shader_mat(_shiny(BALL_SH), {"digits": digits, "num": float(i), "stripe": 1.0 if i > 8 else 0.0, "col": Color("f4efe2")})
		ball_mats.append(m)
		var b := _add(sphere, m)
		b.basis = _start_basis(i)
		balls.append(b)
	blobs = MultiMesh.new()
	blobs.transform_format = MultiMesh.TRANSFORM_3D
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * BALL * 3.6
	blobs.mesh = quad
	blobs.instance_count = 16
	var bn := MultiMeshInstance3D.new()
	bn.multimesh = blobs
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.62))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.45, Color(0, 0, 0, 0.30))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var shade := _flat_mat(1)
	shade.albedo_texture = gt
	bn.material_override = shade
	bn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bn.custom_aabb = AABB(Vector3(-4, -6, -4), Vector3(8, 8, 8))
	add_child(bn)
	ghost = _add(sphere, _flat_mat(3), false)

## The cue lies along +z from its tip.
func _build_cue() -> void:
	cue = Node3D.new()
	add_child(cue)
	var along := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)   # the lathe's y -> +z
	var parts: Array = [
		[_plain(Color("3f7fd0"), 0.9), [Vector2(0.0, 0.0), Vector2(0.0042, 0.0005), Vector2(0.0058, 0.004), Vector2(0.006, 0.008)]],
		[_plain(Color("f4efe4"), 0.3), [Vector2(0.006, 0.008), Vector2(0.0062, 0.030)]],
		[_plain(Color("dcbd84"), 0.28), [Vector2(0.0062, 0.030), Vector2(0.0098, 0.86)]],
		[_plain(Color("4a2a16"), 0.22), [Vector2(0.0102, 0.90), Vector2(0.0145, CUE_LEN - 0.02)]],
		[_plain(Color("d8b25a"), 0.25, 0.6), [Vector2(0.0100, 0.86), Vector2(0.0108, 0.865), Vector2(0.0108, 0.895), Vector2(0.0102, 0.90)]],
		[_plain(Color("15110f"), 0.8), [Vector2(0.0145, CUE_LEN - 0.02), Vector2(0.0138, CUE_LEN - 0.004), Vector2(0.0, CUE_LEN)]],
	]
	for i in parts.size():
		var k := MeshKit.new()
		k.lathe(parts[i][1], along, 14)
		if i == 4:                    # two more rings on the butt
			for z in [1.12, 1.36]:
				k.lathe([Vector2(0.0118, z), Vector2(0.0150, z + 0.002), Vector2(0.0150, z + 0.010), Vector2(0.0118, z + 0.012)], along, 14)
		_add(k.mesh(), parts[i][0], true, cue)
	cue_mats = [parts[3][0], parts[4][0]]
	cue.visible = false

func _build_room() -> void:
	mats["floor"] = _shader_mat(FLOOR, {"wood": _tex("floor.jpg")})
	mats["wall"] = _shader_mat(WALL, {"wood": _tex("wood.jpg")})
	mats["sconce"] = _plain(Color("ffd9a0"), 0.6, 0.0, 2.2)
	mats["frame"] = _plain(Color("120b08"), 0.4)
	mats["seat"] = _plain(Color("5c1518"), 0.45)
	mats["steel"] = _plain(Color("8d8a86"), 0.3, 0.7)
	mats["maple"] = _plain(Color("c9a56a"), 0.4)
	var fl := PlaneMesh.new()
	fl.size = ROOM * 2.0
	_add(fl, mats.floor, false).position.y = FLOOR_Y
	var walls := MeshKit.new()
	var top := 3.0
	for sgn in [-1.0, 1.0]:
		for ax in 2:
			var nn := Vector3(0, 0, -sgn) if ax == 0 else Vector3(-sgn, 0, 0)
			var mid := -nn * (ROOM.y if ax == 0 else ROOM.x)
			var side := Vector3(ROOM.x, 0, 0) if ax == 0 else Vector3(0, 0, ROOM.y)
			var lo := Vector3(0, FLOOR_Y, 0)
			var hi := Vector3(0, top, 0)
			walls.quad(mid - side + lo, mid + side + lo, mid + side + hi, mid - side + hi, nn, nn, nn, nn)
	_add(walls.mesh(), mats.wall, false)

	var glow := MeshKit.new()
	var frames := MeshKit.new()
	var seat := MeshKit.new()
	var steel := MeshKit.new()
	var maple := MeshKit.new()
	var butts := MeshKit.new()
	# wall lamps: the wall's shader paints their light in the same places (every 2.2 m)
	for sgn in [-1.0, 1.0]:
		for x in [-1.1, 1.1]:
			_sconce(glow, steel, Vector3(x, FLOOR_Y + 1.85, sgn * (ROOM.y - 0.06)))
		for z in [-3.3, -1.1, 1.1, 3.3]:
			_sconce(glow, steel, Vector3(sgn * (ROOM.x - 0.06), FLOOR_Y + 1.85, z))
	# cue racks on both long walls
	for sgn in [-1.0, 1.0]:
		var x: float = sgn * (ROOM.x - 0.05)
		frames.box(Vector3(x, FLOOR_Y + 1.62, 0), Vector3(0.07, 0.09, 1.1))
		frames.box(Vector3(x, FLOOR_Y + 0.42, 0), Vector3(0.12, 0.06, 1.1))
		for i in 6:
			var at := Transform3D(Basis(), Vector3(x - sgn * 0.05, FLOOR_Y + 0.45, (i - 2.5) * 0.17))
			butts.lathe([Vector2(0.015, 0.0), Vector2(0.011, 0.62)], at, 8)
			maple.lathe([Vector2(0.011, 0.62), Vector2(0.006, 1.42)], at, 8)
	# framed skull pictures, between the lamps of the short walls and on the long ones
	var pic := MeshKit.new()
	for sgn in [-1.0, 1.0]:
		for z in [-2.2, 2.2]:
			_picture(frames, pic, Vector3(sgn * (ROOM.x - 0.02), FLOOR_Y + 1.75, z), Vector3(-sgn, 0, 0), 0.36)
		for px in [-2.2, 2.2]:
			_picture(frames, pic, Vector3(px, FLOOR_Y + 1.75, sgn * (ROOM.y - 0.02)), Vector3(0, 0, -sgn), 0.36)
	var pm := StandardMaterial3D.new()
	pm.roughness = 0.5
	pm.emission_enabled = true
	pm.emission = Color.BLACK
	pm.albedo_color = Color(0.9, 0.9, 0.9)
	mats["picture"] = pm
	_add(pic.mesh(), pm, false)
	# bar stools along the long walls
	for sgn in [-1.0, 1.0]:
		for z in [-2.6, -1.75, 1.75, 2.6]:
			var at := Transform3D(Basis(), Vector3(sgn * (ROOM.x - 0.5), FLOOR_Y, z))
			steel.lathe([Vector2(0.20, 0.0), Vector2(0.20, 0.015), Vector2(0.03, 0.035), Vector2(0.025, 0.68)], at, 14)
			seat.lathe([Vector2(0.17, 0.68), Vector2(0.19, 0.70), Vector2(0.19, 0.74), Vector2(0.15, 0.765), Vector2(0.001, 0.77)], at, 16)
	_add(glow.mesh(), mats.sconce, false)
	_add(frames.mesh(), mats.frame, false)
	_add(steel.mesh(), mats.steel, false)
	_add(seat.mesh(), mats.seat, false)
	_add(maple.mesh(), mats.maple, false)
	_add(butts.mesh(), mats.seat, false)
	# the neon sign at the rack's end: a picture (as 3D text its outlines took seconds to draw the first time)
	var lang := "es" if TranslationServer.get_locale().begins_with("es") else "en"
	for part in ["tube", "glow"]:
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 1.0)
		var m := _flat_mat(1 if part == "tube" else 0)
		m.albedo_texture = _tex("sign_%s_%s.png" % [part, lang])
		_add(q, m, false).position = Vector3(0, FLOOR_Y + 1.78, -ROOM.y + (0.06 if part == "tube" else 0.03))
		sign_mats.append(m)

func _sconce(glow: MeshKit, steel: MeshKit, at: Vector3) -> void:
	glow.lathe([Vector2(0.035, -0.09), Vector2(0.06, 0.09), Vector2(0.001, 0.09)], Transform3D(Basis(), at), 12)
	steel.lathe([Vector2(0.001, -0.13), Vector2(0.03, -0.12), Vector2(0.04, -0.09)], Transform3D(Basis(), at), 12)

func _picture(frames: MeshKit, pic: MeshKit, at: Vector3, nn: Vector3, half: float) -> void:
	var side := Vector3.UP.cross(nn)
	frames.box(at, side.abs() * (half + 0.05) * 2.0 + Vector3.UP * (half + 0.05) * 2.0 + nn.abs() * 0.04)
	var c := at + nn * 0.025
	pic.quad(c - side * half - Vector3.UP * half, c + side * half - Vector3.UP * half, c + side * half + Vector3.UP * half, c - side * half + Vector3.UP * half,
		nn, nn, nn, nn, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))

func _build_lamps() -> void:
	fixture = Node3D.new()
	add_child(fixture)
	mats["shade"] = _plain(Color("0f4a34"), 0.25)
	mats["bulb"] = _plain(Color("fff0cf"), 0.5, 0.0, 2.6)
	var shade := MeshKit.new()
	var bulb := MeshKit.new()
	var brass := MeshKit.new()
	for z in [-0.75, 0.0, 0.75]:
		var at := Transform3D(Basis(), Vector3(0, LAMP_Y, z))
		shade.lathe([Vector2(0.185, 0.0), Vector2(0.175, 0.025), Vector2(0.10, 0.10), Vector2(0.05, 0.135), Vector2(0.035, 0.17)], at, 24)
		shade.lathe([Vector2(0.183, 0.0), Vector2(0.173, 0.024), Vector2(0.10, 0.098)], at, 24, true)
		bulb.lathe([Vector2(0.150, 0.012), Vector2(0.001, 0.010)], at, 20, true)
		bulb.lathe([Vector2(0.001, -0.012), Vector2(0.03, 0.0), Vector2(0.04, 0.02)], at, 14)
		brass.lathe([Vector2(0.188, -0.004), Vector2(0.190, 0.004), Vector2(0.183, 0.008)], at, 24)
		brass.lathe([Vector2(0.012, 0.16), Vector2(0.012, 0.32)], at, 8)
	brass.box(Vector3(0, LAMP_Y + 0.32, 0), Vector3(0.03, 0.03, 1.7))
	for z in [-0.4, 0.4]:
		brass.lathe([Vector2(0.006, 0.32), Vector2(0.006, 2.4)], Transform3D(Basis(), Vector3(0, LAMP_Y, z)), 8)
	_add(shade.mesh(), mats.shade, false, fixture)
	_add(bulb.mesh(), mats.bulb, false, fixture)
	_add(brass.mesh(), mats.trim, false, fixture)

# ---------- shaders ----------

## What a shiny thing at p sees in direction r: three round lamps, the cloth below, else the dark hall.
const HALL := "shader_type spatial;
uniform vec3 felt : source_color = vec3(0.1, 0.4, 0.2);
uniform vec3 lamp : source_color = vec3(1.0, 0.9, 0.75);
uniform vec3 room : source_color = vec3(0.2, 0.12, 0.1);
vec3 hall(vec3 p, vec3 r, float size, float soft) {
	if (r.y > 0.0) {
		vec2 q = p.xz + r.xz * ((1.0 - p.y) / max(r.y, 0.02));
		float l = 0.0;
		for (int i = -1; i <= 1; i++) {
			l += 1.0 - smoothstep(size - soft, size + soft, length(q - vec2(0.0, float(i) * 0.75)));
		}
		return room * mix(1.0, 0.25, r.y) + lamp * l * 14.0;
	}
	vec2 q = p.xz + r.xz * (p.y / max(-r.y, 0.02));
	float on = step(abs(q.x), 0.56) * step(abs(q.y), 1.12);
	return mix(room * 0.6, felt * 0.8, on);
}
"

const BALL_SH := "shader_type spatial;
uniform vec3 col : source_color;
uniform float stripe = 0.0;
uniform float num = 0.0;
uniform float glow = 0.0;
uniform vec3 rim : source_color = vec3(0.0);
uniform sampler2D digits : filter_linear_mipmap, repeat_disable;
varying vec3 lp;
varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(lp);
	float aa = fwidth(n.x) + fwidth(n.y) + fwidth(n.z) + 0.002;
	vec3 ivory = vec3(0.82, 0.77, 0.66);
	vec3 c = col;
	float lit = 1.0;
	if (stripe > 0.5) {
		float w = smoothstep(0.55 - aa, 0.55 + aa, abs(n.y));
		c = mix(col, ivory, w);
		lit = 1.0 - w;
	}
	if (num > 0.5) {
		float side = n.z > 0.0 ? 1.0 : -1.0;
		float d = length(n.xy);
		float spot = 1.0 - smoothstep(0.37 - aa, 0.37 + aa, d);
		c = mix(c, ivory, spot);
		lit *= 1.0 - spot;
		vec2 q = vec2(n.x * side, -n.y) / 0.37 * 0.5 + 0.5;
		vec2 dx = dFdx(q) * 0.25;
		vec2 dy = dFdy(q) * 0.25;
		vec2 cell = vec2(mod(num, 4.0), floor(num / 4.0 + 0.01));
		float ink = textureGrad(digits, (cell + clamp(q, 0.02, 0.98)) * 0.25, dx, dy).r * spot;
		c = mix(c, vec3(0.02), ink);
	} else {
		// the white ball: six small red spots, so that its spin can be seen
		vec3 a = abs(n);
		float d = 1.0 - max(a.x, max(a.y, a.z));
		c = mix(c, vec3(0.55, 0.02, 0.02), 1.0 - smoothstep(0.018 - aa * 0.25, 0.018 + aa * 0.25, d));
	}
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float f = 0.045 + 0.6 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.1;
	// the shine, the cloth's colour thrown up on the underside, and a glow of its own in Skull mode
	EMISSION = hall(wp, reflect(-vw, nw), 0.095, 0.012) * f
		+ felt * c * 0.35 * clamp(-nw.y * 0.6 + 0.35, 0.0, 1.0)
		+ c * glow * (0.35 + 0.65 * lit)
		+ rim * glow * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}"

const WOOD := "shader_type spatial;
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float gloss = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(wood, UV * vec2(3.2, 1.5)).rgb;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float f = 0.035 + 0.35 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c * tint;
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
	EMISSION = hall(wp, reflect(-vw, nw), 0.15, 0.10) * f * gloss * (0.6 + c.r);
}"

## The cloth: colour, weave, the owner's skull V in the middle, the line behind which the break starts.
const CLOTH := "shader_type spatial;
uniform vec3 felt : source_color = vec3(0.1, 0.4, 0.2);
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D logo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 logo_base : source_color = vec3(0.16, 0.49, 0.29);
uniform float logo_glow = 0.0;
uniform float kitchen = 0.0;
uniform float bed = 1.0;                // 0 = the cushions: cloth and nothing else
varying vec2 tp;
void vertex() { tp = VERTEX.xz / 0.00224; }
void fragment() {
	float w = texture(weave, tp / 46.0).r * 0.65 + texture(weave, tp.yx / 170.0 + 0.3).r * 0.35;
	if (bed < 0.5) { w = texture(weave, UV * 9.7).r; }
	vec3 c = felt;
	vec2 q = tp / 320.0 + 0.5;
	float m = smoothstep(0.5, 0.43, max(abs(q.x - 0.5), abs(q.y - 0.5))) * bed;
	vec3 l = texture(logo, clamp(q, 0.0, 1.0)).rgb;
	c += (l - logo_base) * m;            // only what the picture adds to its own cloth: no square round it
	c = max(c, vec3(0.0)) * mix(1.06, 0.72, smoothstep(0.35, 1.25, length(tp / vec2(420.0, 640.0))));
	c *= 0.62 + w * 0.76;
	vec2 aa = fwidth(tp) + 0.2;
	float line = 1.0 - smoothstep(0.7, 0.7 + aa.y, abs(tp.y - 250.0));
	float spot = 1.0 - smoothstep(3.0, 3.0 + aa.x, length(tp + vec2(0.0, 250.0)));
	c = mix(c, vec3(0.75, 0.8, 0.75), (line * (0.08 + 0.14 * kitchen) + spot * 0.4) * bed);
	// darker against the cushions
	float edge = min(250.0 - abs(tp.x), 500.0 - abs(tp.y));
	c *= mix(0.55, 1.0, max(1.0 - bed, smoothstep(-6.0, 26.0, edge)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	// the nap catches light at a low angle
	EMISSION = felt * 0.10 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) + l * m * logo_glow * smoothstep(0.12, 0.5, max(l.r, max(l.g, l.b)));
}"

const FLOOR := "shader_type spatial;
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.8);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(wood, wp.xz * vec2(1.6, 0.55)).rgb * tint;
	// a rug under the table
	vec2 q = abs(wp.xz) - vec2(1.45, 2.05);
	float d = max(q.x, q.y);
	float on = 1.0 - step(0.0, d);
	float band = step(-0.16, d) * step(d, -0.11) + step(-0.07, d);
	vec3 rug = mix(vec3(0.16, 0.025, 0.03), vec3(0.34, 0.22, 0.09), band) * tint;
	c = mix(c, rug, on);
	c *= mix(1.0, 0.35, smoothstep(0.25, -0.5, max(abs(wp.x) - 0.65, abs(wp.z) - 1.2)));   // the table's shade
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 1.0, on);
	SPECULAR = 0.25;
	EMISSION = c * 0.10;
}"

## The walls: wooden panels to waist height, paint above, pools of light round the wall lamps.
const WALL := "shader_type spatial;
render_mode unshaded;
uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(0.1, 0.25, 0.2);
uniform vec3 light_col : source_color = vec3(1.0, 0.75, 0.45);
uniform float wood_k = 0.8;
varying vec3 wp;
varying float u;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	u = abs(NORMAL.z) > 0.5 ? wp.x : wp.z;
}
void fragment() {
	float h = wp.y + 0.8;
	vec3 c;
	if (h < 1.05) {
		c = texture(wood, vec2(u * 1.7, h * 0.8)).rgb * wood_k;
		float box = max(abs(fract(u / 0.6) - 0.5) * 0.6 - 0.21, abs(h - 0.54) - 0.33);
		c *= mix(0.4, 1.0, smoothstep(0.004, 0.02, abs(box)));
		c *= box < 0.0 ? 0.82 : 1.0;
		c *= h > 0.97 ? 1.5 : (h < 0.1 ? 0.7 : 1.0);
	} else {
		vec2 g = vec2(u, h) * 6.0;
		float fig = sin(g.x * 3.14159) * sin(g.y * 3.14159);
		c = paint * (0.92 + 0.10 * smoothstep(-0.2, 0.2, abs(fig) - 0.55));
	}
	float du = (fract(u / 2.2) - 0.5) * 2.2;
	float dh = h - 1.85;
	float pool = exp(-(du * du * 2.6 + dh * dh * (dh > 0.0 ? 1.2 : 1.9)));
	ALBEDO = c * (0.16 + light_col * pool * 1.5) * smoothstep(4.2, 2.2, h);
}"
