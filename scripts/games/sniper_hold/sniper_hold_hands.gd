extends SubViewport

## The Hunt: the rifle in your hands, drawn ONCE at full sharpness into a see-through picture that the game lays over the
## view and moves about (so it costs nothing while you hunt, and stays sharp where the land is drawn coarser).

const Rifle = preload("res://scripts/games/sniper_hold/sniper_hold_rifle.gd")
const Look = preload("res://scripts/games/sniper_hold/sniper_hold_look.gd")
const FOV := 52.0
const MORE := 1.25                   # the picture reaches this far past the screen, so that the rifle can move
const REST := Vector3(0.150, -0.158, -0.40)
const CLOTH := {"rockies": ["6d6a44", "3d4128", "a08a52"], "alps": ["566a3e", "2f3d26", "7f8a5a"], "jungle": ["4c6232", "26361c", "77804a"], "outback": ["a5774a", "6e4a2e", "c9a172"],
	"himalaya": ["7a7450", "474630", "a89c70"], "taiga": ["d3d8de", "9aa4ae", "f2f5f8"], "savanna": ["a48c56", "6c5a38", "cdb880"]}

var part := Rect2()                  # which piece of the picture holds something
var muzzle := Vector2.ZERO           # where the barrel ends in it
var _key := ""
var _age := 0
var _mi := MeshInstance3D.new()

func _init() -> void:
	size = Vector2i(2, 2)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	gui_disable_input = true

## `r` = the rifle's row in the data, `look` = the region's light, `px` = the screen in dots.
func make(r: Dictionary, look: Dictionary, land: String, px: Vector2) -> void:
	var tall := clampi(int(px.y * MORE), 300, 1350)
	var key := "%s|%s|%s|%s|%d" % [r.id, land, look.neon, look.sun[2], tall]
	if key == _key:
		return
	_key = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	size = Vector2i(int(tall * 1.5), tall)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(look.amb[0])
	env.ambient_light_energy = float(look.amb[1]) * 0.80
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.7
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV * 0.5)) * MORE))
	cam.near = 0.03
	add_child(cam)
	for q in [[Color(look.sun[0]), 1.25 if not look.neon else 0.7, Vector3(0.55, -0.85, -0.25), 0.6], [Color(look.amb[0]), 0.40, Vector3(-0.7, -0.15, -0.6), 0.2], [Color(look.sky[2]), 0.65, Vector3(-0.2, -0.6, 0.8), 1.4]]:
		var d := DirectionalLight3D.new()     # the sun over your shoulder, the sky, the bright land ahead along the barrel
		d.light_color = q[0]
		d.light_energy = q[1]
		d.light_specular = q[3]
		add_child(d)
		d.look_at_from_position(Vector3.ZERO, q[2], Vector3.UP)
	var mesh := Rifle.mesh(r, true)
	_mi = MeshInstance3D.new()
	_mi.mesh = mesh
	_mi.material_override = Rifle.material(CLOTH.get(land, CLOTH.rockies))
	_mi.transform = Transform3D(Basis.from_euler(Vector3(0.045, 0.10, 0.0)), REST)
	add_child(_mi)
	if is_inside_tree():
		cam.current = true
		var lo := Vector2(size)
		for i in 8:
			var p := _mi.transform * mesh.get_aabb().get_endpoint(i)
			if p.z < -0.04:
				lo = lo.min(cam.unproject_position(p))
		lo = (lo - Vector2(12, 12)).clamp(Vector2.ZERO, Vector2(size) * 0.8)
		part = Rect2(lo, Vector2(size) - lo)
		muzzle = cam.unproject_position(_mi.transform * Rifle.tip(r))
	_age = 0
	set_process(true)

## Drawn a few times over the first second or two: the very first picture can come before its shader is ready.
func _process(_dt: float) -> void:
	_age += 1
	if _age in [1, 4, 12, 30, 70, 150]:
		render_target_update_mode = SubViewport.UPDATE_ONCE
	if _age > 150:
		set_process(false)

## Where that piece belongs on a screen of `s`.
func place(s: Vector2) -> Rect2:
	var k := s.y * MORE / size.y
	var at := s * 0.5 + (part.position - Vector2(size) * 0.5) * k
	return Rect2(at, part.size * k)
