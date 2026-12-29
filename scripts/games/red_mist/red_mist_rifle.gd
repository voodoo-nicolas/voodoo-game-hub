extends SubViewport

## The rifle in the shooter's hands at the naked eye: built in code, lit by the place's own light and drawn ONCE into
## a see-through picture, which red_mist_game.gd lays over the view (so it costs nothing while playing).
## No real make. `muzzle` = where the barrel ends in that picture, 0..1.

const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const Look = preload("res://scripts/games/red_mist/red_mist_look.gd")

var muzzle := Vector2(0.2, 0.3)
var _key := ""

func _init() -> void:
	size = Vector2i(768, 768)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	gui_disable_input = true

## `view` = red_mist_world.gd, already built; `kit` = the rifle's upgrades (a suppressor and a bigger scope show).
func make(view, kit: Dictionary) -> void:
	var e = view.engine
	var key := "%s|%s|%s|%s|%s" % [e.loc, e.tod, e.wx, view.skin, kit]
	if key == _key:
		return
	_key = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var neon: bool = view.neon()
	var l: Dictionary = Look.light(e.loc, e.tod, e.wx, view.skin, view.pal)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = l.amb
	env.ambient_light_energy = maxf(l.amb_e, 0.35)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 55.0
	cam.near = 0.03
	add_child(cam)
	cam.look_at_from_position(Vector3(-0.235, 0.20, 0.02), Vector3(-0.115, -0.045, -0.9), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.light_color = l.sun
	sun.light_energy = float(l.sun_e) * 1.1
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(-signf((l.dir as Vector3).x) * 0.5, -0.9, 0.35), Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_color = l.fill
	fill.light_energy = float(l.fill_e) * 1.3 + 0.15
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, Vector3(0.7, -0.35, -0.7), Vector3.UP)

	var m := M.new()
	var iron := Color("565b62")
	var dark := Color("34383d")
	var stock := Color("7d7f60")
	var supp := int(kit.get("supp", 0))
	var glass := int(kit.get("scope", 0))
	# stock, a cheek piece, the forend; the barrel runs down -z
	m.box(Vector3(0, -0.085, 0.02), Vector3(0.050, 0.110, 0.20), M.PLAIN, stock)
	m.box(Vector3(0, 0.010, 0.00), Vector3(0.040, 0.030, 0.15), M.PLAIN, stock.lightened(0.08))
	m.box(Vector3(0, -0.055, -0.16), Vector3(0.044, 0.062, 0.18), M.PLAIN, stock)
	m.rod(Vector3(0, -0.045, -0.20), Vector3(0, -0.150, -0.165), 0.022, M.PLAIN, stock.darkened(0.35), 0.0, 10, 0.019)
	m.box(Vector3(0, -0.045, -0.44), Vector3(0.052, 0.052, 0.42), M.PLAIN, stock)
	m.box(Vector3(0, -0.052, -0.70), Vector3(0.044, 0.046, 0.12), M.PLAIN, stock.darkened(0.08))
	# the works
	m.rod(Vector3(0, 0.022, -0.20), Vector3(0, 0.022, -0.52), 0.0215, M.PLAIN, iron, 1.0, 16)
	m.box(Vector3(0, -0.110, -0.36), Vector3(0.032, 0.070, 0.085), M.PLAIN, dark, 1.0)
	m.rod(Vector3(0.018, 0.020, -0.255), Vector3(0.068, -0.008, -0.238), 0.0062, M.PLAIN, iron.lightened(0.25), 1.0, 10)
	m.blob(Vector3(0.074, -0.012, -0.236), Vector3(0.026, 0.026, 0.026), M.PLAIN, dark, 0.0, 10, 8)
	# barrel, fluted by eye only; brake or suppressor
	m.rod(Vector3(0, 0.022, -0.52), Vector3(0, 0.022, -1.18), 0.0150, M.PLAIN, iron, 1.0, 14, 0.0105)
	var end := -1.25
	if supp > 0:
		end = -1.30 - 0.05 * supp
		m.rod(Vector3(0, 0.022, -1.10), Vector3(0, 0.022, end), 0.0215, M.PLAIN, dark, 1.0, 16)
	else:
		m.rod(Vector3(0, 0.022, -1.17), Vector3(0, 0.022, end), 0.0185, M.PLAIN, dark, 1.0, 12)
		for z in [-1.19, -1.215]:
			m.box(Vector3(0, 0.030, z), Vector3(0.039, 0.007, 0.010), M.PLAIN, Color("08090a"))
	# the scope on its rail
	m.box(Vector3(0, 0.042, -0.37), Vector3(0.022, 0.010, 0.30), M.PLAIN, dark, 1.0)
	for z in [-0.29, -0.45]:
		m.box(Vector3(0, 0.048, z), Vector3(0.036, 0.040, 0.022), M.PLAIN, iron, 1.0)
	var y := 0.088
	var bell := 0.029 + 0.002 * glass
	m.rod(Vector3(0, y, -0.20), Vector3(0, y, -0.56), 0.0165, M.PLAIN, dark, 1.0, 18)
	m.rod(Vector3(0, y, -0.245), Vector3(0, y, -0.165), 0.0165, M.PLAIN, dark, 1.0, 18, 0.0225)
	m.rod(Vector3(0, y, -0.165), Vector3(0, y, -0.150), 0.0235, M.PLAIN, Color("151617"), 0.0, 18)
	m.rod(Vector3(0, y, -0.50), Vector3(0, y, -0.56), 0.0165, M.PLAIN, dark, 1.0, 18, bell)
	m.rod(Vector3(0, y, -0.56), Vector3(0, y, -0.66), bell, M.PLAIN, dark, 1.0, 18)
	m.cyl(Vector3(0, y + 0.012, -0.37), 0.0135, 0.0130, 0.026, M.PLAIN, iron, 1.0, 14)
	m.rod(Vector3(-0.012, y, -0.37), Vector3(-0.040, y, -0.37), 0.0125, M.PLAIN, iron, 1.0, 12)
	# the eyepiece's glass
	m.rod(Vector3(0, y, -0.1505), Vector3(0, y, -0.1495), 0.0195, M.PLAIN, Color("28405a"), 4.0, 18)
	# bipod
	for s in [-1.0, 1.0]:
		m.rod(Vector3(0.012 * s, -0.05, -0.73), Vector3(0.115 * s, -0.270, -0.77), 0.0075, M.PLAIN, iron, 1.0, 8)
		m.rod(Vector3(0.115 * s, -0.270, -0.77), Vector3(0.122 * s, -0.285, -0.772), 0.012, M.PLAIN, dark, 0.0, 8)
	# the right hand on the grip, gloved, and its sleeve
	var glove := Color("4a443a")
	var sleeve: Color = Color("7c8468")
	m.blob(Vector3(0.012, -0.095, -0.175), Vector3(0.080, 0.090, 0.095), M.PLAIN, glove, 0.2, 14, 9)
	for k in 3:
		m.rod(Vector3(0.036, -0.082 - k * 0.022, -0.185), Vector3(-0.022, -0.086 - k * 0.022, -0.222), 0.0115, M.PLAIN, glove.lightened(0.05), 0.0, 9)
	m.rod(Vector3(0.028, -0.058, -0.165), Vector3(0.032, -0.052, -0.262), 0.0105, M.PLAIN, glove.lightened(0.05), 0.0, 9)
	m.rod(Vector3(0.022, -0.110, -0.135), Vector3(0.110, -0.215, 0.06), 0.036, M.PLAIN, sleeve, 0.0, 14, 0.056)
	m.rod(Vector3(0.020, -0.106, -0.145), Vector3(0.030, -0.120, -0.118), 0.038, M.PLAIN, glove.darkened(0.2), 0.0, 14)
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh()
	mi.material_override = view.bare_walls()
	add_child(mi)
	if neon:
		add_child(view.wires(m, Color("29e6ff"), 0.0004))
	if is_inside_tree():
		cam.current = true
		muzzle = cam.unproject_position(Vector3(0, 0.022, end)) / Vector2(size)
	render_target_update_mode = SubViewport.UPDATE_ONCE
