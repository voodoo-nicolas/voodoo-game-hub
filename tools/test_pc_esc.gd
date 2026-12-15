extends SceneTree
## PC: an unused Esc reaches the screen as Android's back (STANDARDS §19c, audit 2026-12-15);
## the hub and games that read Esc themselves are left alone. Also PcUpdater's length check.
##   godot --headless --path . --script res://tools/test_pc_esc.gd

var fails := 0
var backs := 0

class Probe extends Control:
	var hits := 0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			hits += 1

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", what)

func _esc() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)

func _initialize() -> void:
	await process_frame
	var probe := Probe.new()
	root.add_child(probe)
	current_scene = probe
	var social = root.get_node("Social")
	var was: String = social.current_game
	social.current_game = "sudoku"
	_esc()
	await process_frame
	ok(probe.hits == 1, "Esc in a game = one back (got %d)" % probe.hits)
	social.current_game = "ink_ninja"
	_esc()
	await process_frame
	ok(probe.hits == 1, "a game that reads Esc itself gets no extra back")
	social.current_game = was

	var p := "user://zz_pc_len.bin"
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([1, 2, 3, 4, 5]))
	f.close()
	var U = load("res://scripts/common/pc_updater.gd")
	ok(U._complete(p, 5) and not U._complete(p, 9) and U._complete(p, -1), "download length check")
	DirAccess.remove_absolute(p)
	print("pc esc: %d failure(s)" % fails)
	quit(1 if fails else 0)
