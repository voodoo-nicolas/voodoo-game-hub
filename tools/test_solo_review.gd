extends SceneTree

## The hidden reviewer unlock of a standalone app (solo.gd review_unlock): a wrong code does
## nothing, 7 taps on the version line show the field, the right code opens the full game and
## stays after a restart of the node. The code comes from the environment (never from the repo):
##   SOLO_REVIEW_CODE=<code> python tools/solo_run.py <id> res://tools/test_solo_review.gd <out_dir>

const Solo = preload("res://scripts/common/solo.gd")
var fails := 0

func _check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
		print("SOLO FAIL: " + text)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 3:
		await process_frame
	var code := OS.get_environment("SOLO_REVIEW_CODE")
	var node: Node = Solo.instance()
	_check(node != null and Solo.active(), "not a standalone run")
	_check(code != "", "SOLO_REVIEW_CODE not set")
	if node == null or code == "":
		quit(1)
		return
	node.owned = false
	node.comp = false
	_check(not node.unlocked(), "must start locked")
	for bad in ["", "1234", code + "x", code.to_lower() + "!", code.left(23)]:
		_check(not node.review_unlock(bad) and not node.unlocked(), "a wrong code unlocked: '%s'" % bad.left(4))
	# the hidden field: 7 taps on the version line
	var body := VBoxContainer.new()
	root.add_child(body)
	node.build_account(body, {})
	var ver: Label = null
	var field: LineEdit = null
	for c in body.find_children("*", "", true, false):
		if c is Label and c.text == node.version_text():
			ver = c
		if c is LineEdit:
			field = c
	_check(ver != null and field != null, "no version line / code field in the account section")
	if ver != null and field != null:
		_check(not field.is_visible_in_tree(), "the code field must be hidden at first")
		_check(not body.find_children("*", "Label", true, false).any(func(l): return "code" in l.text.to_lower()), "a hint about the code is on screen")
		for i in 7:
			_check(not field.is_visible_in_tree(), "the field showed after %d taps" % i)
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ver.gui_input.emit(ev)
			var touch := InputEventScreenTouch.new()   # the phone's second copy of the tap: not counted
			touch.pressed = true
			ver.gui_input.emit(touch)
		_check(field.is_visible_in_tree(), "7 taps did not show the code field")
		field.text = "wrong"
		field.text_submitted.emit("wrong")
		_check(not node.unlocked(), "a wrong code typed in the field unlocked")
		field.text = "  " + code + " "
		field.text_submitted.emit(field.text)
		_check(node.unlocked() and node.comp and not node.owned, "the right code did not unlock (or touched the purchase flag)")
	# stays after a restart; a purchase listing without the product does not lock it again
	var again: Node = Solo.new()
	root.add_child(again)
	await process_frame
	_check(again.comp and again.unlocked(), "the unlock was not saved")
	node._on_synced([], true)
	_check(node.unlocked(), "Play's purchase list locked the reviewer unlock again")
	print("VERSION ", node.version_text())
	print("SOLO OK" if fails == 0 else "SOLO FAILED: %d" % fails)
	quit(0 if fails == 0 else 1)
