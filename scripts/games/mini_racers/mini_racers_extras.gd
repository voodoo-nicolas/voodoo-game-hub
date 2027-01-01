extends Node3D

## Mini Racers: checkpoint gates, Coin Rush coins, the Knockout's red flags and the wind lines of the slipstream
## (coins, gate and wind from Road Rage's road_rage_extras.gd, 2026-12-31). `w` = mini_racers_world.gd.

const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const COINS_A_GROUP := 24
const STREAKS := 26

var w
var coin_mm: Array = []
var coin_mat: ShaderMaterial
var star_mm: MultiMesh = null
var halo_mm: MultiMesh = null
var stars := {}
var gate: Node3D = null
var gate_for := -1
var streaks: Array = []

func build() -> void:
	if w.engine.rule not in ["coins", "ko"]:      # (a Knockout has its red flags instead)
		_checks()
	if not w.engine.coins.is_empty():
		_coins()

## A checkpoint: two clothes pegs hold a string of paper flags across, with its number on the middle one.
func _checks() -> void:
	var tr: Dictionary = w.track
	var pal := [Color("e23b2e"), Color("f5c21a"), Color("2f8fe0"), Color("3fae5a"), Color("ff8a2a")]
	if w.skull():
		pal = [Color("39ff14"), Color("8a4ad8"), Color("e8e4f4"), Color("39ff14"), Color("b48cff")]
	for c in tr.checks.size():
		var i := int(tr.checks[c])
		var d: Vector2 = tr.dir[i]
		var hw: float = float(tr.lims[i]) + 1.4
		var foot: float = -0.14 if tr.pos[i].y < 1.2 else tr.pos[i].y - 1.0
		var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), tr.pos[i])
		var st: SurfaceTool = w.new_st()
		for sx in [-1.0, 1.0]:      # drinking straws in a lump of modelling clay
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.6, 1)), Vector3(sx * hw, foot - tr.pos[i].y + 0.3, 0)), 1.2, pal[c % 5], 12, 7)
			for k in 7:
				w.cyl(st, w.at(sx * hw, foot - tr.pos[i].y + 0.5 + k * 1.2, 0), 0.34, 0.34, 1.2, Color("f7f4ec") if k % 2 == 0 else pal[c % 5], 12)
		var high: float = foot - tr.pos[i].y + 8.4
		var last := Vector3(-hw, high, 0)
		var hung: bool = not w.engine.hunted()      # nothing across the road that the cat would run into
		for k in (range(1, 13) if hung else []):
			var u: float = k / 12.0
			var p := Vector3(lerpf(-hw, hw, u), high - 1.5 * sin(u * PI), 0)
			w.rod(st, last, p, 0.06, Color("e9dfc8"), 4)
			if k != 7 and k != 6:
				var m := (last + p) / 2.0
				var x := (p.x - last.x) * 0.40
				w.quad(st, m + Vector3(-x, -0.05, 0), m + Vector3(x, -0.05, 0), m + Vector3(0, -1.9, 0), m + Vector3(0, -1.9, 0), pal[k % 5], Vector3.BACK)
			last = p
		if hung:
			w.rbox(st, w.at(0, high - 2.3, 0), Vector3(2.9, 2.5, 0.16), Color("fbf6e8"), 0.07)
		else:
			for sx in [-1.0, 1.0]:
				w.rbox(st, w.at(sx * (hw + 1.7), high - 1.4, 0), Vector3(2.9, 2.5, 0.16), Color("fbf6e8"), 0.07)
		w.mesh_of(st, w.lit_mat, self).transform = xf
		for back in [0.0, PI]:
			for sx in ([0.0] if hung else [-1.0, 1.0]):
				w.word(str(c + 1), xf * Transform3D(Basis(Vector3.UP, back), Vector3(sx * (hw + 1.7), high - (2.3 if hung else 1.4), 0.12 if back == 0.0 else -0.12)), 2.0, Color("c03a22"), self)
		var ln: SurfaceTool = w.new_st()
		var half: float = tr.half
		for k in 12:
			var a := lerpf(-half + 0.4, half - 0.4, (k + 0.1) / 12.0)
			var b := lerpf(-half + 0.4, half - 0.4, (k + 0.6) / 12.0)
			var up := Vector3(0, 0.03, 0)
			w.quad(ln, Tracks.at(tr, i, a) + up, Tracks.at(tr, i, b) + up, Tracks.at(tr, i + 0.24, b) + up, Tracks.at(tr, i + 0.24, a) + up, Color("f4f8ff"), Vector3.UP)
		w.mesh_of(ln, w.lit_mat, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------- Coin Rush ----------

func _coins() -> void:
	var st: SurfaceTool = w.new_st()
	var turn := Basis(Vector3.RIGHT, PI / 2.0)
	w.cyl(st, Transform3D(turn, Vector3(0, 0, -0.09)), 0.62, 0.62, 0.18, Color.WHITE, 16)
	w.cyl(st, Transform3D(turn, Vector3(0, 0, -0.12)), 0.42, 0.42, 0.24, Color(0.82, 0.82, 0.82), 14)
	var back := Basis(Vector3.RIGHT, -PI / 2.0)
	w.cyl(st, Transform3D(back, Vector3(0, 0, 0.09)), 0.62, 0.62, 0.1, Color.WHITE, 16)
	w.cyl(st, Transform3D(back, Vector3(0, 0, 0.12)), 0.42, 0.42, 0.1, Color(0.82, 0.82, 0.82), 14)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
varying vec3 tint;
void vertex() {
	float a = TIME * 3.2 + float(INSTANCE_ID) * 0.35;
	mat3 r = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	VERTEX = r * VERTEX;
	NORMAL = r * NORMAL;
	tint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.3;
	SPECULAR = 0.7;
	EMISSION = tint * 0.45;
}
"""
	coin_mat = ShaderMaterial.new()
	coin_mat.shader = sh
	var all: Array = w.engine.coins
	for c0 in range(0, all.size(), COINS_A_GROUP):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = mini(COINS_A_GROUP, all.size() - c0)
		for i in mm.instance_count:
			var c: Dictionary = all[c0 + i]
			var big: bool = int(c.v) > 1
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.001 if big else 1.0)), (c.pos as Vector3) + Vector3(0, 0.95, 0)))
			mm.set_instance_color(i, Color("ffc926"))       # (the big ones were red until 2026-12-27: they looked like something to avoid)
			if big:
				stars[c0 + i] = stars.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = coin_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		coin_mm.append(mm)

	_star_coins(all)

## The ones worth five: twice as big, deep gold with a silver star and beads round the rim, in a halo of light.
func _star_coins(all: Array) -> void:
	if stars.is_empty():
		return
	var st: SurfaceTool = w.new_st()
	var gold := Color("ffb400")
	var pale := Color("ffe88a")
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, s * PI / 2.0)
		w.cyl(st, Transform3D(turn, Vector3(0, 0, -s * 0.13)), 1.0, 1.0, 0.26, gold, 26)
		w.cyl(st, Transform3D(turn, Vector3(0, 0, s * 0.13)), 0.76, 0.74, 0.02, Color("d98a00"), 24)
		var z := s * 0.17
		for k in 10:           # a star of ten facets
			var a0 := PI / 2.0 + TAU * k / 10.0
			var a1 := PI / 2.0 + TAU * (k + 1) / 10.0
			var r0 := 0.68 if k % 2 == 0 else 0.3
			var r1 := 0.3 if k % 2 == 0 else 0.68
			var p0 := Vector3(cos(a0) * r0, sin(a0) * r0, z)
			var p1 := Vector3(cos(a1) * r1, sin(a1) * r1, z)
			var tip := Vector3(0, 0, z + s * 0.12)
			w.quad(st, p0, p1, tip, tip, Color("ffffff") if k % 2 == 0 else Color("d6dde8"), Vector3(0, 0, s))
		for k in 16:
			var a := TAU * k / 16.0
			w.ball(st, w.at(cos(a) * 0.88, sin(a) * 0.88, s * 0.14), 0.06, pale, 5, 3)
	star_mm = MultiMesh.new()
	star_mm.transform_format = MultiMesh.TRANSFORM_3D
	star_mm.use_colors = true
	star_mm.mesh = st.commit()
	star_mm.instance_count = stars.size()
	var halo := MultiMesh.new()          # the light round it: a disc that always looks at the camera
	halo.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 4.6
	halo.mesh = q
	halo.instance_count = stars.size()
	for ci in stars:
		var p: Vector3 = (all[ci].pos as Vector3) + Vector3(0, 1.45, 0)
		star_mm.set_instance_transform(stars[ci], Transform3D(Basis.from_scale(Vector3.ONE * 1.25), p))
		star_mm.set_instance_color(stars[ci], Color.WHITE)
		halo.set_instance_transform(stars[ci], Transform3D(Basis.IDENTITY, p))
	halo_mm = halo
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = 0.55 + 0.45 * sin(a * 9.0 + TIME * 1.6) * sin(a * 5.0 - TIME * 1.1);
	float g = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * (0.45 + 0.75 * rays) * (0.85 + 0.15 * sin(TIME * 5.0));
	ALBEDO = vec3(1.0, 0.74, 0.22) * g;
}
"""
	var hm := ShaderMaterial.new()
	hm.shader = sh
	for pair in [[star_mm, coin_mat], [halo, hm]]:
		var node := MultiMeshInstance3D.new()
		node.multimesh = pair[0]
		node.material_override = pair[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

## Coin `ci` has been taken: gone, with a wink of light.
func take_coin(ci: int, quiet: bool = false) -> void:
	var g := ci / COINS_A_GROUP
	if g < coin_mm.size():
		coin_mm[g].set_instance_transform(ci % COINS_A_GROUP, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		if stars.has(ci) and star_mm != null:
			for mm in [star_mm, halo_mm]:
				mm.set_instance_transform(stars[ci], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		if quiet:
			return
		var c: Dictionary = w.engine.coins[ci]
		w.blast(Vector2(c.pos.x, c.pos.z), float(c.pos.y) + 0.6, 0.55 if int(c.v) == 1 else 1.5, Color(1.0, 0.85, 0.3, 0.45) if int(c.v) == 1 else Color(1.0, 0.92, 0.55, 0.85))

# ---------- Knockout ----------

func _gate(dt: float) -> void:
	var e = w.engine
	if e.rule != "ko":
		return
	if gate == null:
		gate = Node3D.new()      # a tall red flag on each side and a red line: the cat eats whoever is last here
		var hw: float = float(w.track.half) + 2.6
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		for sx in [-1.0, 1.0]:
			w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.6, 1)), Vector3(sx * hw, 0.2, 0)), 1.4, Color("3a2a30"), 12, 7)
			for k in 9:
				w.cyl(st, w.at(sx * hw, k * 1.35, 0), 0.36, 0.36, 1.35, Color("f7f4ec") if k % 2 == 0 else Color("d8281f"), 10)
			for k in 6:          # the cloth, in waves
				var x0: float = sx * (hw + k * 0.95)
				var x1: float = sx * (hw + (k + 1) * 0.95)
				var z0 := 0.35 * sin(k * 1.2)
				var z1 := 0.35 * sin((k + 1) * 1.2)
				w.quad(gl, Vector3(x0, 12.0 - k * 0.12, z0), Vector3(x1, 12.0 - (k + 1) * 0.12, z1), Vector3(x1, 7.6 + (k + 1) * 0.12, z1), Vector3(x0, 7.6 + k * 0.12, z0), Color("e02418").darkened(0.12 * (k % 2)), Vector3.BACK)
			var eye := Vector3(sx * (hw + 2.6), 9.8, 0.55)      # the cat's head on it, in white
			w.ball(gl, Transform3D(Basis.from_scale(Vector3(1.15, 1.0, 0.2)), eye), 1.15, Color.WHITE, 14, 8)
			for q in [-1.0, 1.0]:
				w.quad(gl, eye + Vector3(q * 0.35, 0.75, 0), eye + Vector3(q * 1.15, 0.45, 0), eye + Vector3(q * 1.12, 1.75, 0), eye + Vector3(q * 1.12, 1.75, 0), Color.WHITE, Vector3.BACK)
				w.ball(gl, Transform3D(Basis.from_scale(Vector3(0.6, 1.0, 0.3)), eye + Vector3(q * 0.45, 0.1, 0.22)), 0.3, Color("5a0a08"), 8, 6)
		var half: float = w.track.half
		w.quad(gl, Vector3(-half, 0.05, -0.8), Vector3(half, 0.05, -0.8), Vector3(half, 0.05, 0.8), Vector3(-half, 0.05, 0.8), Color("e02418"), Vector3.UP)
		w.mesh_of(st, w.lit_mat, gate)
		w.mesh_of(gl, w.lit_mat, gate).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gate)
	if gate_for != int(e.ko_next):
		gate_for = int(e.ko_next)
		var i := int(round(e.ko_at(gate_for)))
		var last: bool = i >= int(e.race_len()) - 2
		var si := posmod(i, int(w.track.n))
		var d: Vector2 = w.track.dir[si]
		gate.transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), w.track.pos[si])
		gate.visible = not last and gate_for < e.karts.size() - 1     # the last one is the finish line itself

# ---------- the slipstream ----------

func _slip(dt: float) -> void:
	while streaks.size() < w.cams.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var qm := BoxMesh.new()
		qm.size = Vector3(0.04, 0.04, 1.0)
		mm.mesh = qm
		mm.instance_count = STREAKS
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 800, 8000))
		node.visible = false
		add_child(node)
		streaks.append({"node": node, "mm": mm, "on": 0.0, "of": -1})
	for ci in w.cams.size():
		var s: Dictionary = streaks[ci]
		var k = w.engine.kart(int(w.cams[ci].kart))
		if k.drafting and k.draft_of >= 0:
			s.of = k.draft_of
		s.on = move_toward(float(s.on), 1.0 if k.drafting else 0.0, dt * (3.0 if k.drafting else 2.2))
		s.node.visible = float(s.on) > 0.01 and int(s.of) >= 0
		if not s.node.visible:
			continue
		var o = w.engine.kart(int(s.of))
		var a := Vector3(o.pos.x, o.y, o.pos.y)          # from the kart in front...
		var b := Vector3(k.pos.x, k.y, k.pos.y)          # ...back to this one
		var run := b - a
		var far := run.length()
		if far < 1.0 or far > 30.0:
			s.node.visible = false
			continue
		var dir := run / far
		var side := dir.cross(Vector3.UP).normalized()
		var basis_ := Basis(side, Vector3.UP, -dir).orthonormalized()
		# the nearer the pull is to paying out, the quicker and clearer they stream
		var charge := clampf(k.draft_t / 1.4, 0.0, 1.0)
		for i in STREAKS:
			var seed_ := float(i) * 0.618034
			var u := fposmod(seed_ * 3.7 + w.clock * (1.5 + 1.1 * charge) * (0.8 + 0.4 * fposmod(seed_, 1.0)), 1.0)
			var ang := TAU * fposmod(seed_, 1.0)
			# round the tail of the one, drawing in to the nose of the other
			var wide := lerpf(1.0, 1.75, u)      # they part around the kart behind, or its own body would hide them
			var len := lerpf(1.4, 3.2, fposmod(seed_ * 5.3, 1.0)) * (0.8 + 0.5 * charge)
			var p := a + dir * lerpf(1.4, far + 0.6, u) + side * cos(ang) * wide + Vector3(0, 0.95 + sin(ang) * lerpf(0.6, 0.85, u), 0)
			s.mm.set_instance_transform(i, Transform3D(basis_.scaled_local(Vector3(1, 1, len)), p))
			s.mm.set_instance_color(i, Color(0.85, 0.95, 1.0, sin(u * PI) * (0.42 + 0.33 * charge) * float(s.on)))

func update(dt: float) -> void:
	if w.engine == null:
		return
	_gate(dt)
	_slip(dt)
