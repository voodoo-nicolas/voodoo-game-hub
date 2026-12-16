extends SceneTree

## DEATH: renders a picture of every map for the menus (the MAP slide and the mission briefing), in the
## game's own look (sky, terrain shader) with the two crews standing small on it, no names, no HUD. Needs a window, not --headless:
##   godot --path . --resolution 1280x640 -s res://tools/death_map_thumbs.gd
## Writes games/death/maps/thumbs/<map id>.webp (960 x 480). Re-run after changing a map, then
## `hub.py run_godot --import` (any Godot import) so the game sees the new pictures.
## Removes the DEATH save it may leave.

const OUT := "res://games/death/maps/thumbs"
const W := 960
const H := 480

var g
var mi := 0
var wait := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():   # `-- from=8`: only the maps from that index on (keeps the older pictures)
		if a.begins_with("from="):
			mi = int(a.substr(5))
	root.size = Vector2i(1280, 640)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	g = load("res://scenes/games/death/death.tscn").instantiate()
	root.add_child(g)

func _setup_map() -> void:
	if g.info and g.info.has_method("close"):
		g.info.close()
	g.map_choice = mi
	g.home.start_mode({"key": "2p", "action": g._start_local})

func _frame() -> void:
	# the whole map in view, nothing but the ground and the sky
	g.zoom = 0.625
	g.focus = Vector2(1024, 512)
	g.manual_t = 60.0
	g.engine.phase = "intro"
	g.engine.sky = "night"     # (2026-12-16: battles pick a sky; the pictures keep the night one, no fog)
	g.engine.fog = 0
	g.view.front.visible = false
	g.view.fx = []
	g.view.show_aim = false
	if g.hud:
		g.hud.visible = false
	for c in g.get_children():
		if c is CanvasLayer:
			c.visible = false
	for c in g.view.get_children():
		if c is CanvasItem and c != g.view.terrain_sprite and c != g.view.front:
			c.visible = false

func _snap() -> void:
	var img: Image = root.get_texture().get_image()
	img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	var id := str(g.engine.MAPS[mi]["id"])
	img.save_webp(ProjectSettings.globalize_path(OUT.path_join(id + ".webp")), true, 0.82)
	print("map ", id)

func _process(_dt: float) -> bool:
	wait += 1
	if wait == 20:
		_setup_map()
	elif wait > 40 and wait < 80:
		_frame()
	elif wait == 80:
		_snap()
		mi += 1
		wait = 0
		if mi >= g.engine.MAPS.size():
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://death_save.json"))
			quit()
	return false
