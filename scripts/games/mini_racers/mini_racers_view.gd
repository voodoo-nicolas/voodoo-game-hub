extends Node3D

## Mini Racers: one car on screen. Body and driver, four wheels, flames, drift sparks, dust, headlamps, a
## soft shadow, the trail it wears. sync() copies the state of an engine Kart; nothing here decides anything.
## Far-off cars swap to a lighter shape by themselves (visibility ranges), so each player's camera picks its own.

const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Fx = preload("res://scripts/games/mini_racers/mini_racers_fx.gd")

const TURBO := [Color("4fc3ff"), Color("ff9a2e"), Color("c86bff")]
const NEAR := 34.0            # units from the camera to which a car keeps its fine shape
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var id := 0
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

var ghost := false            # Time Trial: see-through, no dust
var ghost_mat: ShaderMaterial = null
var w                         # the world
var tilt: Node3D
var body: Node3D = null
var wheels: Array = []
var flames: Array = []
var sparks: Array = []
var spark_mat: StandardMaterial3D
var beam: MeshInstance3D = null
var brake_glow: MeshInstance3D
var shadow: MeshInstance3D
var dust: CPUParticles3D
var smoke: CPUParticles3D
var dirt: CPUParticles3D
var dirt_mat: StandardMaterial3D
var trail: CPUParticles3D = null
var trail_kind := "none"
var scrape := 0.0             # seconds of sparks left after rubbing a wall
var squash := 0.0             # the springs after a landing
var spin := 0.0
var lean := 0.0
var skid_from := Vector2.ZERO
var skidding := false
var slope := 0.0

func setup(world, p_id: int) -> void:
	w = world
	id = p_id
	tilt = Node3D.new()
	add_child(tilt)
	shadow = w.spot(Vector2(3.1, 4.7), Color(0, 0, 0, 0.9 if w.quality < 2 else 0.55), false, self)
	shadow.position.y = 0.05
	build()
	spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 14
		p.lifetime = 0.3
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 1, 0.6)
		p.spread = 35.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 6.0
		p.gravity = Vector3(0, -14, 0)
		p.mesh = w.clod_mesh
		p.material_override = spark_mat
		p.position = Vector3(sx * 0.7, 0.1, 0.9)
		tilt.add_child(p)
		sparks.append(p)
	dust = _puffs(16, 0.8, 0.7, 2.2, 1.4)
	smoke = _puffs(14, 0.6, 0.5, 1.6, 0.9)
	dirt = CPUParticles3D.new()
	dirt.amount = 12
	dirt.lifetime = 0.5
	dirt.emitting = false
	dirt.local_coords = false
	dirt.direction = Vector3(0, 1, 0.9)
	dirt.spread = 28.0
	dirt.initial_velocity_min = 4.0
	dirt.initial_velocity_max = 8.0
	dirt.gravity = Vector3(0, -18, 0)
	dirt.mesh = w.clod_mesh
	dirt_mat = StandardMaterial3D.new()
	dirt.material_override = dirt_mat
	dirt.position = Vector3(0, 0.15, 1.1)
	tilt.add_child(dirt)
	if w.is_night() and not ghost and w.engine != null:       # headlamps: a warm pool on the road in front
		beam = w.spot(Vector2(5.0, 11.0), Color(1.0, 0.86, 0.58, 0.34), true, self)
		beam.position = Vector3(0, 0.07, -6.2)
	brake_glow = w.spot(Vector2(2.4, 2.2), Color(1.0, 0.12, 0.08, 0.6), true, self)
	brake_glow.position = Vector3(0, 0.07, 2.0)
	brake_glow.visible = false

## A cloud of soft puffs behind the rear axle that grow and fade.
func _puffs(amount: int, life: float, size0: float, size1: float, rise: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.5, 1)
	p.spread = 30.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, rise, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.7, 0.05, 0.2)
	p.scale_amount_min = size0
	p.scale_amount_max = size0 * 1.5
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, size1 / size0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.6))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.mesh = w.puff_mesh
	p.material_override = w.puff_mat
	p.cast_shadow = OFF
	p.position = Vector3(0, 0.2, 1.0)
	tilt.add_child(p)
	return p

## The car itself (again when its look changes).
func build() -> void:
	if body != null:
		body.queue_free()
	body = Node3D.new()
	tilt.add_child(body)
	wheels.clear()
	flames.clear()
	var look: Dictionary = w.look_of(id)
	var spec: Dictionary = Cars.car(str(look.get("car", "stripe")))
	var alone: bool = w.engine == null
	if ghost and ghost_mat == null:
		ghost_mat = Looks.material(Looks.GHOST, {"tint": look.col})
	var mat: Material = ghost_mat if ghost else w.car_mat
	var close := MeshInstance3D.new()
	close.mesh = Cars.body(look, 2 if alone else 1, w.skull())
	close.material_override = mat
	close.cast_shadow = OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(close)
	if not alone and not ghost:
		close.visibility_range_end = NEAR if w.quality < 2 else NEAR * 2.0
		var far := MeshInstance3D.new()
		far.mesh = Cars.body(look, 0, w.skull())
		far.material_override = mat
		far.visibility_range_begin = close.visibility_range_end
		body.add_child(far)
	for q in Cars.wheels(str(spec.id)):
		var pivot := Node3D.new()
		pivot.position = q
		body.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = w.wheel_mesh
		mi.material_override = mat
		mi.cast_shadow = OFF
		mi.scale = Vector3(0.9, q.y, q.y)
		var side := Node3D.new()        # turned, not mirrored: a mirrored mesh shows its inside
		side.rotation.y = 0.0 if q.x > 0.0 else PI
		pivot.add_child(side)
		side.add_child(mi)
		wheels.append(pivot)
	for f in spec.pipes:
		var fl := MeshInstance3D.new()
		fl.mesh = w.flame_mesh
		fl.material_override = w.glow_mat
		fl.cast_shadow = OFF
		fl.position = f
		fl.visible = false
		body.add_child(fl)
		flames.append(fl)
	_trail(str(look.get("trail", "none")))

func _trail(kind: String) -> void:
	if kind == trail_kind and trail != null:
		return
	trail_kind = kind
	if trail != null:
		trail.queue_free()
		trail = null
	if kind != "none" and not ghost:
		trail = Fx.trail(w, kind)
		trail.position = Vector3(0, 0.5, 1.5)
		tilt.add_child(trail)

## The Garage's saucer: no race, the car just turns.
func turn(dt: float) -> void:
	if trail != null:
		trail.emitting = true
	rotation.y += dt * 0.8
	_roll(dt * 4.0)

func _roll(by: float) -> void:
	spin = fmod(spin + by, TAU)
	for pivot in wheels:
		var side: Node3D = pivot.get_child(0)
		side.get_child(0).rotation.x = -spin if side.rotation.y == 0.0 else spin

func sync(k, dt: float) -> void:
	var h = w.engine.hunter if w.engine != null else null
	var held: bool = k.out and h != null and int(h.prey) == id and str(h.mode) == "leap"      # under the paws
	if k.out and not held:
		if h == null or int(h.prey) != id or str(h.mode) != "eat":      # (between its teeth: mini_racers_hunter.gd)
			visible = false
		return
	visible = not k.gone      # (online: its phone stopped sending)
	var t: Dictionary = w.track
	position = Vector3(k.pos.x, k.y, k.pos.y)
	# nose up the slope while it is on the road, along its flight while it is not
	var want := 0.0
	if k.air > 0.05:
		want = clampf(atan2(k.vy, maxf(absf(k.f), 8.0)), -0.5, 0.5)
	elif k.fall_t <= 0.0:
		var n := int(t.n)
		var a: float = (t.pos[posmod(k.idx - 1, n)] as Vector3).y + float(t.rise[posmod(k.idx - 1, n)])
		var b: float = (t.pos[posmod(k.idx + 1, n)] as Vector3).y + float(t.rise[posmod(k.idx + 1, n)])
		if absf(b - a) < 2.6:
			want = atan((b - a) / (2.0 * float(t.step))) * Vector2(cos(k.a), sin(k.a)).dot(t.dir[k.idx])
	slope = lerpf(slope, want, clampf(dt * 14.0, 0.0, 1.0)) if dt > 0.0 else want
	rotation = Vector3(slope, -k.a - PI / 2.0, 0)
	var looping: bool = k.loop_s >= 0.0 and t.rail[k.idx] == 1
	if looping:                    # upside down and all: the road says which way is up
		var up_ := Tracks.up_at(t, float(k.idx) + k.along)
		var side := Vector3(t.right[k.idx].x, 0, t.right[k.idx].y)
		basis = Basis(side, up_, side.cross(up_))
		slope = 0.0
	if k.air > 0.25:
		squash = 1.0
	elif squash > 0.0:
		squash = maxf(0.0, squash - dt * 3.4)
	var lift: float = -0.10 * sin(squash * PI) if k.air <= 0.0 else 0.0
	var rot := Vector3.ZERO
	if k.hop_t > 0.0:
		lift = sin((0.22 - k.hop_t) / 0.22 * PI) * 0.4
	lean = lerpf(lean, -0.09 * k.in_steer * clampf(k.f / k.top, 0.0, 1.0), clampf(dt * 8.0, 0.0, 1.0))
	rot.z = lean
	if k.drift != 0:
		rot.y = -0.42 * k.drift
		rot.z = -0.10 * k.drift
	if k.spin_t > 0.0:
		rot.y = (1.0 - k.spin_t) * TAU * 2.0
	if k.flip_t > 0.0:
		var u: float = 1.0 - k.flip_t / 1.3
		rot.x = u * TAU
		lift = sin(u * PI) * 2.6
	if k.fall_t > 0.0 and k.fall_t < 9.0:
		var u: float = 1.3 - k.fall_t
		lift = -u * u * 12.0
		rot.x = -u * 2.4
	if k.slip_t > 0.0 and k.spin_t <= 0.0:          # on slime or soap the tail swings out
		rot.y += 0.34 * sin(w.clock * 13.0) * clampf(k.slip_t * 2.0, 0.0, 1.0)
	var rough: float = float(k.shake) * clampf(absf(k.f) / k.top, 0.0, 1.0) if k.air <= 0.0 and k.hop_t <= 0.0 else 0.0
	if rough > 0.0:
		lift += rough * 0.16 * sin(w.clock * 47.0 + id)
		rot.x += rough * 0.07 * sin(w.clock * 39.0 + id * 2.0)
		rot.z += rough * 0.09 * sin(w.clock * 53.0 + id * 3.0)
	tilt.position.y = lift
	tilt.rotation = rot
	_roll(k.f * dt / 0.33)
	for i in 2:
		wheels[i].rotation.y = -0.42 * k.in_steer
	var grounded: bool = k.hop_t <= 0.0 and k.air <= 0.0
	if not ghost:
		# the shadow stays on the ground when the car leaves it
		var g: float = w.engine.ground(float(k.idx) + k.along)
		var high: float = k.y - g
		shadow.visible = k.fall_t <= 0.0 and high < 14.0 and not looping
		shadow.position.y = 0.05 - maxf(0.0, high)
		shadow.scale = Vector3.ONE * clampf(1.0 - high * 0.05, 0.4, 1.0)
	var fast: bool = k.boost_t > 0.0
	for fl in flames:
		fl.visible = fast and not ghost
		if fast:
			var burn := clampf(k.boost_t / 0.5, 0.12, 1.0)
			fl.scale = Vector3(1.0 + 0.15 * sin(w.clock * 53.0 + id), 1.0 + 0.15 * cos(w.clock * 47.0), 0.8 + 0.5 * sin(w.clock * 40.0 + id)) * Vector3(sqrt(burn), sqrt(burn), burn)
	if ghost:
		shadow.visible = false
		return
	var lv: int = k.turbo_level()
	for p in sparks:
		p.emitting = (k.drift != 0 and k.hop_t <= 0.0) or scrape > 0.0
	scrape = maxf(0.0, scrape - dt)
	spark_mat.albedo_color = TURBO[lv - 1] if lv > 0 else Color("fff3c0")
	var moving: bool = absf(k.f) > 5.0 and k.fall_t <= 0.0 and k.flip_t <= 0.0 and not k.gone and not k.finished
	var off: bool = absf(k.d) > float(t.half) + 0.6 and t.fall[k.idx] == 0
	var sliding: bool = k.drift != 0 or k.spin_t > 0.0 or (k.in_brake and k.f > 12.0) or (w.engine.t < 0.6 and k.in_gas and k.f < 6.0 and w.engine.t > -3.0)
	var on: String = Tracks.surf_at(t, k.idx)
	var loose: bool = on in ["dirt", "rock", "grass"]
	dust.emitting = moving and grounded and not k.mud and (off or (loose and k.f > 8.0))
	if dust.emitting:
		dust.color = w.ground_dust(on)
	if trail != null:
		trail.emitting = moving and k.f > 9.0
	smoke.emitting = grounded and sliding and not off and (moving or w.engine.t < 0.6)
	dirt.emitting = moving and grounded and (k.mud or loose or k.slip_t > 0.0)
	if dirt.emitting:
		dirt_mat.albedo_color = Color("9fd0e8") if k.slip_t > 0.0 and not k.mud else ({"dirt": Color("7a5230"), "rock": Color("9a948a"), "grass": Color("6a9a3a")}.get(on, Color("8a5a3a")) as Color).darkened(0.25 if k.mud else 0.0)
	var lay: bool = moving and grounded and sliding and not off and not loose
	if lay:
		if not skidding or skid_from.distance_to(k.pos) > 6.0:
			skid_from = k.pos
		var gone_by: float = skid_from.distance_to(k.pos)
		if gone_by > 0.9:
			var mid: Vector2 = (skid_from + k.pos) / 2.0
			var fwd := Vector2(cos(k.a), sin(k.a))
			for sx in [-1.0, 1.0]:
				var q: Vector2 = mid - fwd * 0.9 + Vector2(-fwd.y, fwd.x) * 0.6 * sx
				w.lay_skid(Vector3(q.x, k.y + 0.03, q.y), (k.pos - skid_from).angle(), gone_by + 0.1)
			skid_from = k.pos
	skidding = lay
	if beam != null:
		beam.visible = k.fall_t <= 0.0 and k.flip_t <= 0.0 and k.air <= 0.0
	brake_glow.visible = k.in_brake and k.f > 2.0 and grounded and k.fall_t <= 0.0
	# safe after a hit: the car blinks, and stays solid for longer and longer as that wears off
	tilt.visible = not (k.safe_t > 0.0 and k.spin_t <= 0.0 and k.flip_t <= 0.0 and fmod(w.clock * 7.0, 1.0) < 0.5 * clampf(k.safe_t / 0.9, 0.15, 1.0))
