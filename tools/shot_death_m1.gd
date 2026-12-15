extends SceneTree

## DEATH M1 screenshots (needs a window, not --headless):
##   godot --path . --resolution 1280x720 -s res://tools/shot_death_m1.gd -- <out_dir>
## A 2-player match on one phone; each step puts the skeleton on the move back
## into its aim phase and uses one new weapon or tool, then saves a frame:
## the weapon grid, a Raven Swarm target and strike, the Chain Hook swing, Bat
## Wings, the Coffin Plank ghost and plank, a Soul Seeker in flight, a set Bone
## Trap, the Rib Rifle tracer, the Shovel, a Tombstone Drop. Touches the real
## saves (deletes the DEATH save): back up first.

var g
var f := 0
var out := "user://"
var steps := []
var si := 0
var wait := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	root.size = Vector2i(1280, 720)
	g = load("res://scenes/games/death/death.tscn").instantiate()
	root.add_child(g)
	steps = [
		[20, "start"], [150, "grid"], [10, "snap:m1_01_grid"], [5, "ungrid"],
		[5, "ravens_target"], [10, "snap:m1_02_target"], [5, "fire"], [62, "snap:m1_03_ravens"], [200, "reset"],
		[5, "hook"], [70, "snap:m1_04_hook"], [10, "unhold"], [120, "reset"],
		[5, "wings"], [55, "snap:m1_05_wings"], [10, "unhold"], [150, "reset"],
		[5, "plank_target"], [10, "snap:m1_06_plank_ghost"], [5, "fire"], [40, "snap:m1_07_plank"], [120, "reset"],
		[5, "seeker"], [30, "snap:m1_08_seeker"], [200, "reset"],
		[5, "trap"], [120, "snap:m1_09_trap"], [80, "reset"],
		[5, "rifle"], [4, "snap:m1_10_rifle"], [30, "fire"], [60, "reset"],
		[5, "shovel"], [80, "snap:m1_11_shovel"], [160, "reset"],
		[5, "tomb"], [60, "snap:m1_12_tomb_fall"], [160, "snap:m1_13_tomb"], [10, "end"],
	]

func _snap(name_: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name_ + ".png"))
	print("shot ", name_, " target=", g.engine.target, " ui=", g.view.target_ui, " phase=", g.engine.phase, " w=", g.engine.weapon)

func _foe() -> Dictionary:
	var e = g.engine
	for u in e.units:
		if u["alive"] and u["team"] != e.unit()["team"]:
			return u
	return e.units[0]

## The skeleton on the move gets a fresh aim phase (and its crew a full stock).
func _reset() -> void:
	var e = g.engine
	g.held.clear()
	e.projectiles = []
	if e.unit().is_empty() or not e.unit()["alive"]:
		for i in e.units.size():
			if e.units[i]["alive"]:
				e.active = i
				e.turn_team = e.units[i]["team"]
				break
	var u: Dictionary = e.unit()
	u["rope"] = {}
	u["wings"] = 0.0
	u["dig"] = 0.0
	e.teams[e.turn_team]["ammo"] = e._full_ammo()
	e.phase = "aim"
	e.timer = 45.0
	e.target = Vector2.INF
	e.rifle_left = 0
	e.fired_rifle_once = false
	g.zoom = 1.25
	g.manual_t = 0.0

func _do(what: String) -> void:
	var e = g.engine
	if what.begins_with("snap:"):
		_snap(what.substr(5))
		return
	match what:
		"start":
			if g.info and g.info.has_method("close"):
				g.info.close()
			g.home.visible = false
			paused = false
			g._start_local()
		"grid":
			_reset()
			g._toggle_tray()
		"ungrid":
			g.tray.visible = false
		"reset":
			_reset()
		"fire":
			e.fire(1.0)
		"unhold":
			g.held.clear()
		"ravens_target":
			_reset()
			e.set_weapon("ravens")
			e.set_target(_foe()["pos"])
		"hook":
			_reset()
			e.set_weapon("hook")
			e.unit()["aim"] = 70.0
			e.fire(1.0)
			g.held["right"] = true
		"wings":
			_reset()
			e.set_weapon("wings")
			e.fire(1.0)
			g.held["up"] = true
			g.held["right"] = true
		"plank_target":
			_reset()
			e.set_weapon("plank")
			e.turn_plank(30.0)
			e.set_target(e.centre(e.unit()) + Vector2(e.unit()["facing"] * 70.0, -50.0))
		"seeker":
			_reset()
			e.set_weapon("seeker")
			e.set_target(e.centre(_foe()))
			e.unit()["facing"] = 1 if _foe()["pos"].x > e.unit()["pos"].x else -1
			e.unit()["aim"] = 60.0
			e.fire(0.75)
		"trap":
			_reset()
			e.set_weapon("trap")
			e.fire(1.0)
		"rifle":
			_reset()
			e.set_weapon("rifle")
			var d: Vector2 = e.centre(_foe()) - e.centre(e.unit())
			e.unit()["facing"] = 1 if d.x >= 0 else -1
			e.unit()["aim"] = clampf(rad_to_deg(atan2(-d.y, absf(d.x))), -85.0, 89.0)
			e.fire(1.0)
		"shovel":
			_reset()
			e.set_weapon("shovel")
			e.unit()["aim"] = -20.0
			e.fire(1.0)
		"tomb":
			_reset()
			e.set_weapon("tomb")
			e.fire_at(_foe()["pos"])
		"end":
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://death_save.json"))
			quit()

func _process(_dt: float) -> bool:
	f += 1
	if si >= steps.size():
		return true
	wait += 1
	if wait >= int(steps[si][0]):
		wait = 0
		_do(str(steps[si][1]))
		si += 1
	return false
