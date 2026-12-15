extends SceneTree

## DEATH screenshots (needs a window, not --headless):
##   godot --path . --resolution 1280x720 -s res://tools/shot_death.gd -- <out_dir>
## Starts a vs-Computer match, lets the computer play, and saves frames:
## the aim view, a shot in flight / blast, the landing, a zoomed-in skeleton.
## Touches the real saves (deletes the DEATH save): back up first.

var g
var f := 0
var out := "user://"
var shots := 0
var fired_at := -1

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	root.size = Vector2i(1280, 720)
	g = load("res://scenes/games/death/death.tscn").instantiate()
	root.add_child(g)

func _snap(name_: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name_ + ".png"))
	print("shot ", name_)

func _process(_dt: float) -> bool:
	f += 1
	if f == 10:
		if g.info and g.info.has_method("close"):
			g.info.close()
		g.home.visible = false
		paused = false
		g._start_cpu(2)
		# both crews by the computer, so the screenshots show play
		g.engine.teams[0]["cpu"] = 2
	if f == 90:
		_snap("death_1_turn")
	if f == 200:
		_snap("death_2_aim")
	if fired_at < 0 and f > 90 and not g.engine.projectiles.is_empty():
		fired_at = f
	if fired_at > 0 and f == fired_at + 12:
		_snap("death_3_flight")
	if fired_at > 0 and f > fired_at and g.engine.phase == "settle" and shots == 0:
		shots = 1
		_snap("death_4_blast")
	if f == 900:
		g.zoom = 2.2
	if f == 930:
		_snap("death_5_zoom")
	if f == 1500:
		g.zoom = 0.55
	if f == 1530:
		_snap("death_6_wide")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://death_save.json"))
		return true
	return false
