extends Control

## Road Rage: the ceremony after a cup's last race (2026-12-27, owner: "at the end of cup, there can be more fanfare").
## It is built on the finish straight of the track just raced: three blocks rise under the FINISH arch, the best three
## karts on them (third, second, first), the region's trophy comes down to the winner, fireworks, confetti, searchlights
## and the crowd on both sides. About nine seconds, then the result card slides in while it all goes on; a tap skips.
## Everything of the cup is already counted and saved when it starts (road_rage_game.gd _show_result).

const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Trophies = preload("res://scripts/games/road_rage/road_rage_trophies.gd")
const Crowd = preload("res://scripts/games/road_rage/road_rage_crowd.gd")
const SoundLib = preload("res://scripts/games/road_rage/sound_lib.gd")

const RISE := [2.3, 1.35, 0.6]           # when first, second, third come up
const HIGH := [2.5, 1.6, 1.0]            # how high their blocks are
const PLACE_X := [0.0, 4.7, -4.7]        # first in the middle
const PRIZE_AT := 3.5
const LASTS := 9.5
const METALS := [Color(1.0, 0.68, 0.16), Color(0.82, 0.86, 0.92), Color(0.84, 0.44, 0.2)]

var game
var t := 0.0
var ids: Array = []            # kart ids, best first
var title := ""
var word := ""                 # "YOU WIN THE CUP!", or your place
var over := false              # the card is up; the show goes on behind it
var _done: Callable
var _stage: Node3D
var _blocks: Array = []
var _cam: Camera3D
var _prize: Node3D
var _boom := 1.0
var _shot := 0
var _rose := [false, false, false]
var _env_was := {}
var _rng := RandomNumberGenerator.new()
var _chatter: AudioStreamPlayer
var _beams: Array = []

func start(p_game, p_ids: Array, p_title: String, p_word: String, cup: String, metal: int, done: Callable) -> void:
	game = p_game
	ids = p_ids
	title = p_title
	word = p_word
	_done = done
	_rng.seed = 11
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build(cup, metal)
	_chatter = _cheer()

## The crowd: Road Rage's own cheering, made by tools/road_rage_sounds.py. Until 2026-12-28 the library's
## "ambient/crowd_chatter" played here, a recording of people talking in a bar (owner: "strange audio of people talking?").
func _cheer() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(player)
	var stream: AudioStream = game.audio._load("crowd_cheer", true) if game.audio != null else null
	var settings = get_node_or_null("/root/Settings")
	var extra = settings.group_db("game") if settings and settings.has_method("group_db") else 0.0
	if stream == null or extra == null:        # an older pack's files, or sound effects switched off
		return player
	player.stream = stream
	player.volume_db = -40.0
	player.play()
	create_tween().tween_property(player, "volume_db", -3.0 + float(extra), 0.5)
	return player

func _build(cup: String, metal: int) -> void:
	var w = game.world
	var tr: Dictionary = w.track
	for k in w.karts:
		k.visible = false
	# dusk, so the fireworks and the lights show
	_env_was = {"sun": w._sun.light_energy, "amb": w._env.ambient_light_energy, "bg": w._env.background_energy_multiplier}
	if not w.is_night():
		w._sun.light_energy *= 0.55
		w._env.ambient_light_energy *= 0.7
		w._env.background_energy_multiplier = 0.42
	_stage = Node3D.new()
	w._root.add_child(_stage)
	var spot := posmod(-9, int(tr.n))           # 18 m before the line: the arch and its FINISH stand behind the winners
	var d: Vector2 = tr.dir[spot]
	# the stage's +z looks back down the road at the camera
	_stage.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), tr.pos[spot] + Vector3(0, 0.05, 0))
	var skull: bool = w._voodoo()
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	w.box(st, w.at(0, 0.12, 0), Vector3(15.2, 0.24, 7.4), Color("20223a"))
	w.box(gl, w.at(0, 0.14, 3.72), Vector3(15.2, 0.1, 0.08), Color("ffc81e") * 0.7 if not skull else Color("39ff14") * 0.6)
	for x in 5:                 # a red carpet in front
		w.box(st, w.at(0, 0.03 + 0.001 * x, 5.4 + x * 1.6), Vector3(3.4, 0.05, 1.6), Color("b5202a") if x % 2 == 0 else Color("a51a26"))
	_static(st, gl)
	for i in 3:
		var b := Node3D.new()
		_stage.add_child(b)
		b.position = Vector3(PLACE_X[i], -HIGH[i] - 1.7, 0)
		_blocks.append(b)
		var s2: SurfaceTool = w.new_st()
		var g2: SurfaceTool = w.new_st()
		var face: Color = [Color("ffc81e"), Color("d5dbe4"), Color("d0803f")][i]
		w.box(s2, w.at(0, HIGH[i] / 2.0, 0), Vector3(4.4, HIGH[i], 5.6), Color("2b2e4c"))
		w.box(s2, w.at(0, HIGH[i] - 0.08, 0), Vector3(4.6, 0.18, 5.8), face)
		w.box(s2, w.at(0, HIGH[i] * 0.48, 2.83), Vector3(3.6, HIGH[i] * 0.74, 0.08), face.darkened(0.12))
		_digit(w, s2, i + 1, HIGH[i] * 0.48, HIGH[i] * 0.52)
		for x: float in [-2.25, 2.25]:
			w.box(g2, w.at(x, HIGH[i] * 0.45, 2.85), Vector3(0.1, HIGH[i] * 0.8, 0.1), face * 0.7)
		_mesh(b, s2.commit(), w._lit)
		_mesh(b, g2.commit(), w._glow)
		if i < ids.size():
			var kv = w.KartView.new()
			kv.setup(w, int(ids[i]))
			b.add_child(kv)
			kv.position = Vector3(0, HIGH[i], -0.2)
			kv.rotation.y = PI + [0.5, -0.35, 0.35][i]      # (a kart's nose is -z: they face the crowd)
			if kv.trail != null:
				kv.trail.emitting = false
	# the trophy, a big one, over the winner; gold, or the metal the player won
	_prize = Node3D.new()
	_stage.add_child(_prize)
	_prize.position = Vector3(0, 30.0, 1.2)
	var parts: Array = Trophies.meshes(cup)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = METALS[clampi(metal, 0, 2)]
	gold.metallic = 0.75
	gold.roughness = 0.24
	gold.emission_enabled = true
	gold.emission = (METALS[clampi(metal, 0, 2)] as Color) * 0.38
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("1a1116")
	wood.roughness = 0.3
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(_prize, parts[0], gold)
	_mesh(_prize, parts[1], wood)
	_prize.scale = Vector3.ONE * 1.15
	# searchlights: cones of light that swing over the sky
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.vertex_color_use_as_albedo = true
	bm.disable_fog = true
	for i in 4:
		var c := SurfaceTool.new()
		c.begin(Mesh.PRIMITIVE_TRIANGLES)
		var col: Color = [Color("ff4a6a"), Color("ffd23f"), Color("4ac0ff"), Color("b46bff")][i] if not skull else Color("39ff14")
		for k in 12:
			var a0 := TAU * k / 12.0
			var a1 := TAU * (k + 1) / 12.0
			for v in [[a0, 0], [a1, 0], [a1, 1], [a0, 0], [a1, 1], [a0, 1]]:
				var r := 0.35 + 4.6 * float(v[1])
				c.set_color(Color(col.r, col.g, col.b, 0.2 * (1.0 - float(v[1]))))
				c.add_vertex(Vector3(cos(v[0]) * r, 46.0 * float(v[1]), sin(v[0]) * r))
		var beam := Node3D.new()
		_stage.add_child(beam)
		beam.position = Vector3([-9.5, -5.0, 5.0, 9.5][i], 0.2, -7.0)
		_mesh(beam, c.commit(), bm)
		_beams.append(beam)
	for x: float in [-6.0, 6.0]:        # two lamps on the winners
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(x, 9.0, 12.0)
		_stage.add_child(lamp)
		lamp.look_at(_stage.to_global(Vector3(0, 2.4, 0)))
		lamp.spot_range = 26.0
		lamp.spot_angle = 30.0
		lamp.light_energy = 5.0
		lamp.light_color = Color("fff0d0")
	# more people, right beside the stage
	var theme: String = w.theme_at(spot)
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var pair: Array = w.Fx.keep("podium|%s|%d" % [theme, q], Crowd.row.bind(w, 5, 300 + q, 0.0 if not skull else 0.4, false, theme))
			var mi := _mesh(_stage, pair[0], Crowd.cheer(w))
			mi.transform = Transform3D(Basis(Vector3.UP, -s * 0.95), Vector3(s * (10.2 + 0.5 * q), 0.0, 2.0 + q * 3.7))
	_cam = Camera3D.new()
	_stage.add_child(_cam)
	_cam.far = 900.0
	_aim()
	_cam.make_current()
	_rain()

func _static(st: SurfaceTool, gl: SurfaceTool) -> void:
	_mesh(_stage, st.commit(), game.world._lit)
	_mesh(_stage, gl.commit(), game.world._glow)

func _mesh(to: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	to.add_child(mi)
	return mi

## 1, 2 or 3 on the front of a block, from bars.
func _digit(w, st: SurfaceTool, n: int, y: float, h: float) -> void:
	var k := h / 2.0
	var r := h * 0.27
	var bars: Array = [[[0.0, 0.0, 0.0, 2.0], [-0.7, 0, 0.7, 0], [-0.55, 1.8, 0, 1.8]], [[-1, 2, 1, 2], [1, 1, 1, 2], [-1, 1, 1, 1], [-1, 0, -1, 1], [-1, 0, 1, 0]], [[-1, 2, 1, 2], [1, 0, 1, 2], [-1, 1, 1, 1], [-1, 0, 1, 0]]][n - 1]
	for b in bars:
		var p := Vector2((float(b[0]) + float(b[2])) / 2.0 * r, y - k + (float(b[1]) + float(b[3])) / 2.0 * k)
		w.box(st, w.at(p.x, p.y, 2.9), Vector3(absf(float(b[2]) - float(b[0])) * r + h * 0.17, absf(float(b[3]) - float(b[1])) * k + h * 0.17, 0.1), Color("1a1424"))

# ---------- the show ----------

func _process(delta: float) -> void:
	var dt := minf(delta, 0.12)
	t += dt
	for i in 3:
		var u := clampf((t - RISE[i]) / 0.55, 0.0, 1.0)
		var up := 1.0 - pow(1.0 - u, 3.0) + 0.05 * sin(u * PI)
		(_blocks[i] as Node3D).position.y = lerpf(-HIGH[i] - 1.7, 0.2, up)
		if u >= 1.0 and not _rose[i]:
			_rose[i] = true
			SoundLib.play(self, "impact/metal_heavy", -4.0 - 2.0 * i)
			game._sfx("notify" if i > 0 else "win")
			_burst(Vector3(PLACE_X[i], HIGH[i] + 0.4, 2.4), 60 if i > 0 else 130, 9.0 if i > 0 else 13.0)
	# the trophy sinks down in a beam and turns over the winner
	var v := clampf((t - PRIZE_AT) / 1.5, 0.0, 1.0)
	_prize.position.y = lerpf(22.0, HIGH[0] + 5.2, 1.0 - pow(1.0 - v, 3.0)) + 0.12 * sin(t * 2.0)
	_prize.visible = t > PRIZE_AT
	_prize.rotation.y += dt * 1.1
	if t >= PRIZE_AT + 1.2 and _shot == 0:
		_shot = 1
		SoundLib.play(self, "jingles/win_victory", -2.0)
		for x: float in [-7.0, 7.0]:
			_burst(Vector3(x, 0.6, 3.6), 130, 15.0)
	for i in _beams.size():
		var a := sin(t * (0.7 + 0.13 * i) + i * 1.7) * 0.5
		(_beams[i] as Node3D).rotation = Vector3(-0.28 + 0.16 * cos(t * 0.6 + i), 0, a)
	# rockets, one after the other, thicker once the winner stands
	_boom -= dt
	if _boom <= 0.0 and t > 1.0:
		_boom = _rng.randf_range(0.28, 0.6) if t > RISE[0] and t < 14.0 else _rng.randf_range(0.8, 1.5)
		_firework(Vector3(_rng.randf_range(-26.0, 26.0), _rng.randf_range(15.0, 27.0), _rng.randf_range(-48.0, -26.0)))
	_aim()
	queue_redraw()
	if t > LASTS and not over:
		finish()

func _aim() -> void:
	# down from the arch in one sweep, then a slow swing before the stage
	var u := smoothstep(0.0, 1.0, clampf(t / 2.6, 0.0, 1.0))
	var swing := sin(t * 0.32) * 0.34 * u
	var tall := size.y > size.x
	var far := lerpf(29.0, 17.4, u) * (1.75 if tall else 1.0)
	_cam.position = Vector3(sin(swing) * far + lerpf(-9.0, 0.0, u), lerpf(13.0, 4.6, u), cos(swing) * far)
	_cam.look_at(_stage.to_global(Vector3(0, lerpf(2.0, 3.0, u), 0)))
	_cam.fov = lerpf(62.0, 50.0, u)

func _unlit(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.disable_fog = true
	return m

func _flakes(amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount if game.world.quality > 0 else amount / 2
	p.lifetime = life
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.02, 0.13)
	p.mesh = bm
	p.material_override = _unlit(Color.WHITE)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.17, 0.34, 0.5, 0.67, 0.84])
	g.colors = PackedColorArray([Color("ff3b30"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("ff6bd0"), Color("fff6d8")])
	p.color_initial_ramp = g
	_stage.add_child(p)
	return p

## Confetti that keeps falling over the stage.
func _rain() -> void:
	var p := _flakes(190, 5.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(11.0, 0.5, 6.0)
	p.position = Vector3(0, 13.0, 2.0)
	p.direction = Vector3.DOWN
	p.spread = 30.0
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2

func _burst(at: Vector3, amount: int, fast: float) -> void:
	var p := _flakes(amount, 2.6)
	p.one_shot = true
	p.explosiveness = 0.95
	p.position = at
	p.direction = Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = fast * 0.5
	p.initial_velocity_max = fast
	p.gravity = Vector3(0, -8, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.finished.connect(p.queue_free)
	p.restart()

func _firework(at: Vector3) -> void:
	var col: Color = [Color("ff4a5a"), Color("ffd23f"), Color("4ac0ff"), Color("5fe88a"), Color("ff7ae0"), Color("fff0b0")][_rng.randi() % 6]
	if game.world._voodoo():
		col = [Color("39ff14"), Color("b48cff")][_rng.randi() % 2]
	for ring in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = (90 if game.world.quality > 0 else 45) if ring == 0 else 30
		p.lifetime = 1.7
		p.spread = 180.0
		p.initial_velocity_min = 11.0 if ring == 0 else 4.0
		p.initial_velocity_max = 13.0 if ring == 0 else 7.0
		p.damping_min = 5.0
		p.damping_max = 6.0
		p.gravity = Vector3(0, -3.2, 0)
		var sm := SphereMesh.new()
		sm.radius = 0.24
		sm.height = 0.48
		sm.radial_segments = 5
		sm.rings = 2
		p.mesh = sm
		p.material_override = _unlit((col if ring == 0 else Color.WHITE) * 1.5)
		var c := Curve.new()
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(0.55, 0.8))
		c.add_point(Vector2(1, 0))
		p.scale_amount_curve = c
		_stage.add_child(p)
		p.position = at
		p.finished.connect(p.queue_free)
		p.restart()
	SoundLib.play(self, "scifi/explosion_crunch", -17.0, "game", _rng.randf_range(1.2, 1.7))

# ---------- the words ----------

func _draw() -> void:
	if over:
		return
	var tall := size.y > size.x
	var u := clampf(size.y / 720.0, 0.6, 1.5) if not tall else clampf(size.x / 620.0, 0.6, 1.4)
	var q := smoothstep(0.0, 1.0, clampf(t * 2.0, 0.0, 1.0))
	var hh := 74.0 * u
	var hw := size.x * (0.92 if tall else 0.5)
	var x := (q - 1.0) * hw
	S.fill(self, S.strip(Rect2(x, size.y * 0.05, hw - hh * 0.5, hh), false, true), Color(0.035, 0.05, 0.13, 0.92))
	S.chequers(self, Rect2(x + hw - hh * 0.46, size.y * 0.05, hh * 0.6, hh), 3, 5, Color.WHITE, Color("14121c"))
	S.text(self, Vector2(x + size.x * 0.05, size.y * 0.05 + hh * 0.7), title.to_upper(), int(44 * u), Color.WHITE, hw - hh * 0.9 - size.x * 0.05)
	# names under the karts
	for i in mini(3, ids.size()):
		var a := clampf((t - RISE[i] - 0.4) * 3.0, 0.0, 1.0)
		if a <= 0.0:
			continue
		var at: Vector3 = (_blocks[i] as Node3D).to_global(Vector3(0, -0.15, 3.6))
		if _cam.is_position_behind(at):
			continue
		var view: Vector2 = Vector2(_cam.get_viewport().get_visible_rect().size)
		var p := _cam.unproject_position(at) * size / view
		var w := (190.0 if not tall else 150.0) * u
		var r := Rect2(p.x - w / 2.0, p.y + 12.0 * u + (1.0 - a) * 30.0, w, 40.0 * u)
		var mine: bool = game.is_mine(int(ids[i]))
		S.fill(self, S.strip(r), Color(0.05, 0.07, 0.16, 0.9 * a) if not mine else Color(0.54, 0.36, 0.0, 0.95 * a))
		S.text(self, r.position + Vector2(6.0 * u, 29.0 * u), game.kart_name(int(ids[i])), int(25 * u), Color(S.GOLD if mine else Color.WHITE, a), w - 12.0 * u, HORIZONTAL_ALIGNMENT_CENTER)
	# the big word
	var b := clampf((t - PRIZE_AT - 1.1) * 3.2, 0.0, 1.0)
	if b > 0.0 and word != "":
		var pop := 1.0 + 0.5 * (1.0 - b)
		S.text(self, Vector2(0, size.y * (0.955 if not tall else 0.86)), word, int(66 * u * pop), Color(S.GOLD, b), size.x, HORIZONTAL_ALIGNMENT_CENTER, 0.16)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and t > 0.8 and not over:
		accept_event()
		finish()

func _unhandled_input(e: InputEvent) -> void:
	if t > 0.8 and not over and (e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		finish()

## The card comes; the stage stays behind it.
func finish() -> void:
	if over:
		return
	over = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		(_blocks[i] as Node3D).position.y = 0.2
		_rose[i] = true
	t = maxf(t, PRIZE_AT + 1.6)
	queue_redraw()
	if _done.is_valid():
		_done.call()

## The next race (or the menu) comes: everything as it was.
func leave() -> void:
	over = true
	_done = Callable()
	var w = game.world
	if is_instance_valid(w) and not _env_was.is_empty():
		w._sun.light_energy = _env_was.sun
		w._env.ambient_light_energy = _env_was.amb
		w._env.background_energy_multiplier = _env_was.bg
	if is_instance_valid(_stage):
		_stage.queue_free()
	queue_free()
