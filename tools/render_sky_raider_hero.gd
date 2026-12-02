extends SceneTree

## Renders Sky Strike's 16:9 hero picture from the real RELOADED 3D world
## (self-made, no outside art). Needs a window (not --headless):
##   godot --path . -s tools/render_sky_raider_hero.gd
## Writes media/hub/game_art/sky_raider/hero.webp. Touches the real save: back up first.

var g
var f := 0

func _init() -> void:
	root.size = Vector2i(1280, 720)
	g = load("res://scenes/games/sky_raider/sky_raider.tscn").instantiate()
	root.add_child(g)

func _process(_dt: float) -> bool:
	f += 1
	if f == 5:
		g.home.visible = false
		paused = false
		g._new_game(1, true)
		g.engine.invuln = 999.0
	if f == 140:
		g.rl.reveal()
		g.rl.open_k = 0.3
	if f == 150:
		g.engine.invuln = 0.0
	if f == 152:
		var img: Image = g.rl.vp.get_texture().get_image()
		img.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://media/hub/game_art/sky_raider/hero.webp", true, 0.85)
		print("hero written")
		return true
	return false
