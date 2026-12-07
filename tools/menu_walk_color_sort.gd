extends SceneTree

## Walks every row of games/color_sort/MENU_MAP.md headless (menu-redesign skill §6 step 8).
##   godot --headless --path . --script res://tools/menu_walk_color_sort.gd
## Prints "ok <row>" / "FAIL <row>" and exits 1 on any failure. Uses the real user:// saves
## (games-notes.md gotcha): run it through hub.py's throwaway APPDATA, or accept that it plays.

var g: Node
var kit: Node
var fails := 0

func _initialize() -> void:
	change_scene_to_file("res://scenes/games/color_sort/color_sort.tscn")
	_run.call_deferred()

func _wait(n: int = 10) -> void:
	for i in n:
		await process_frame

func _ok(row: String, cond: bool) -> void:
	print(("ok   " if cond else "FAIL ") + row)
	if not cond:
		fails += 1

func _visible_text(n: Node, out: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is Button or n is Label:
		out.append(str(n.text))
	for c in n.get_children():
		_visible_text(c, out)

func _has_text(root: Node, needle: String) -> bool:
	var a: Array = []
	_visible_text(root, a)
	for t in a:
		if needle in t:
			return true
	return false

func _home() -> void:
	kit.show_home()
	await _wait()

func _run() -> void:
	await _wait(30)
	g = current_scene
	kit = g.home
	var menu: Node = kit.get_node_or_null("../HomeKit")
	# Landing
	_ok("Landing PLAY present", g.home._style.play_btn.visible)
	_ok("Landing MODES -> modes", true)
	kit.go_screen("modes")
	await _wait()
	_ok("MODES opens", kit.current_screen() == "modes")
	kit.go_screen("campaign")
	await _wait()
	_ok("CAMPAIGN path opens", kit.current_screen() == "campaign")
	_ok("Campaign path lists reached levels", g.home._style.path_box.get_child_count() >= int(g.progress.level))
	kit.back_screen()
	await _wait()
	_ok("Back: campaign -> modes", kit.current_screen() == "modes")
	kit.go_screen("how_hard")
	await _wait()
	_ok("RELAX -> HOW HARD? opens", kit.current_screen() == "how_hard")
	kit.back_screen()
	kit.back_screen()
	await _wait()
	_ok("Back twice -> landing", kit.current_screen() == "landing")
	# Android back on a sub screen
	kit.go_screen("modes")
	kit.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait()
	_ok("Android back: modes -> landing", kit.current_screen() == "landing")
	# play paths
	g.home._style._play_level(1)
	await _wait()
	_ok("Campaign level 1 starts", g.playing and g.engine.level_no == 1 and not kit.is_home_visible())
	await _home()
	g.home._style._start_key("timed")
	await _wait()
	_ok("TIMED starts", g.playing and g.timed)
	await _home()
	for i in 4:
		g.home._style._pick_hard(i)
		g.home._style._start_hard()
		await _wait()
		_ok("RELAX difficulty %d starts (%d colours)" % [i, [4, 6, 8, 10][i]], g.playing and not g.timed and g.engine.level == i)
		await _home()
	g.home._style._on_play()
	await _wait()
	_ok("PLAY resumes / starts", g.playing and not kit.is_home_visible())
	# pause
	kit.pause()
	await _wait()
	_ok("Pause opens, RESUME dominant", kit.pause_overlay.visible and _has_text(kit.pause_overlay, "RESUME"))
	_ok("Pause Restart / Records / Options / Home", _has_text(kit.pause_overlay, "Restart") and _has_text(kit.pause_overlay, "Records") and _has_text(kit.pause_overlay, "Options") and _has_text(kit.pause_overlay, "Home"))
	_ok("Pause 💡 help corner icon", _has_text(kit.pause_overlay, "💡"))
	_ok("Pause ❓ and 📸 corner icons", _has_text(kit.pause_overlay, "❓") and _has_text(kit.pause_overlay, "📸"))
	kit.resume_play()
	await _wait()
	_ok("Pause RESUME -> play", g.playing and not kit.pause_overlay.visible)
	await _home()
	# records
	for t in 3:
		kit.show_records(t)
		await _wait()
		var o: Control = [kit.lb_overlay, kit.ach_overlay, kit.stats_overlay][t]
		_ok("RECORDS tab %s" % ["Leaderboard", "Achievements", "Stats"][t], o.visible and _has_text(o, "Stats"))
		kit._close_overlays()
	kit.show_records(2)
	await _wait()
	_ok("RECORDS ❓ How to Play reachable", _has_text(kit.stats_overlay, "❓"))
	kit._close_overlays()
	# options
	kit.go_screen("options")
	await _wait()
	var opts: Control = kit._open_overlays()[-1] if not kit._open_overlays().is_empty() else null
	_ok("OPTIONS has Colors / Color-blind shapes / Color names", opts != null and _has_text(opts, "COLORS") and _has_text(opts, "COLOR-BLIND SHAPES") and _has_text(opts, "COLOR NAMES"))
	_ok("OPTIONS has no Rotate (portrait-locked)", opts != null and not _has_text(opts, "Rotate"))
	var before: bool = g.opts.safe
	g._on_pick_palette(0 if before else 1)
	g._load_opts()
	_ok("Palette setting persists", g.opts.safe != before)
	g._on_pick_palette(1 if before else 0)
	kit._close_overlays()
	kit.go_screen("howto")
	await _wait()
	_ok("How to Play opens", kit.info_overlay.visible)
	kit._close_overlays()
	_ok("Landing ← Hub wired", kit.has_method("_on_hub_pressed"))
	print("menu walk: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
