extends SceneTree

## GameInfo (scripts/common/game_info.gd) without a game: a made-up help script with
## id "zz_test_info" (its stats file is deleted at the end; no real save is touched).
##   godot --headless --path . --script res://tools/test_game_info.gd
## Checks: stat formatting (m:ss only for the key's own "time" words), records and
## counters, the How to Play card opening/pausing and Android back closing it, and a
## big win's party drawing without errors. Nothing reaches the account: the Auth autoload
## is renamed while the test runs (no cloud push, no score), and the hub badge file is put back.

const STATS_PATH := "user://stats_zz_test_info.json"
const HUB_FILES := ["user://achievements.json", "user://awards_synced.json"]
var failures := 0

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	DirAccess.remove_absolute(STATS_PATH)
	var auth := root.get_node_or_null("Auth")
	if auth:
		auth.name = "AuthOffForTest"
	var kept := {}
	for f in HUB_FILES:
		if FileAccess.file_exists(f):
			kept[f] = FileAccess.get_file_as_bytes(f)
	var help := GDScript.new()
	help.source_code = "extends RefCounted\nconst ID := \"zz_test_info\"\nconst TITLE := \"Test\"\n" \
		+ "const GOAL := \"Win.\"\nconst HOW := [\"Play.\"]\nconst TIPS := [\"Think.\"]\n" \
		+ "const STATS := [\"Wins\", \"Best time\", \"Best score (Time Attack)\"]\n"
	ok(help.reload() == OK, "help script compiles")
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var info = load("res://scripts/common/game_info.gd").new(help)
	host.add_child(info)
	await _frames(3)

	info.high("Best score (Time Attack)", 1234)
	info.low("Best time", 75)
	info.low("Best time (Hard)", 125)
	ok(info._value_text("Best score (Time Attack)") == "1234", "a score with Time in its mode stays a number (%s)" % info._value_text("Best score (Time Attack)"))
	ok(info._value_text("Best time") == "1:15", "Best time shows m:ss (%s)" % info._value_text("Best time"))
	ok(info._value_text("Best time (Hard)") == "2:05", "Best time (Hard) shows m:ss (%s)" % info._value_text("Best time (Hard)"))
	ok(not info.high("Best score (Time Attack)", 1000) and info.high("Best score (Time Attack)", 2000), "high() keeps the best")
	info.result("win")
	info.result("loss")
	ok(int(info.get_stat("Wins")) == 1 and int(info.get_stat("Losses")) == 1, "result() counts wins and losses")
	ok(info.summary().contains("1234") == false and info.summary().contains("2000"), "summary shows the new record: " + info.summary())

	info.open()
	await _frames(2)
	ok(info.overlay.visible and paused, "the card opens and pauses the game")
	info.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	ok(not info.overlay.visible and not paused, "Android back closes the card and unpauses")

	# The first win unlocked a badge, and a badge toast replaces the win show (by design): clear it.
	info._toasts.clear()
	if info._toast_panel:
		info._toast_panel.queue_free()
		info._toast_panel = null
	info.level_start(1)
	for i in 6:
		info.fail()
	info.celebrate("Solved!")
	await _frames(20)
	ok(info._party != null and info._party.get_meta("big", false), "6 failed tries: the big show plays")
	await _frames(10)

	host.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(STATS_PATH)
	DirAccess.remove_absolute(STATS_PATH + ".tmp")
	for f in HUB_FILES:
		if kept.has(f):
			var w := FileAccess.open(f, FileAccess.WRITE)
			w.store_buffer(kept[f])
			w.close()
		else:
			DirAccess.remove_absolute(f)
	if auth:
		auth.name = "Auth"
	print("game info: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

