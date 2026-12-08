extends SceneTree

## Walks every row of games/video_poker/MENU_MAP.md headless (menu-redesign skill §6 step 8).
##   APPDATA=<throwaway> godot --headless --path . --script res://tools/menu_walk_video_poker.gd
## Prints "ok <row>" / "FAIL <row>" and exits 1 on any failure. It plays hands and writes saves:
## run it with a throwaway APPDATA (games-notes.md gotcha).

var g: Node
var kit: Node
var st: Node   # the carousel (kit._style)
var fails := 0

func _initialize() -> void:
	change_scene_to_file("res://scenes/games/video_poker/video_poker.tscn")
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

func _any_text(root: Node, needle: String) -> bool:  # visible or not (folded sections)
	for n in root.find_children("*", "", true, false):
		if (n is Button or n is Label) and needle in str(n.text):
			return true
	return false

## Back to the Landing from wherever a row left us.
func _home() -> void:
	g.cpu_timer.stop()
	g.next_timer.stop()
	g._close_sheet()
	g._show_screen("")
	g.mode = ""
	kit._close_overlays()
	kit.show_home()
	await _wait()

func _run() -> void:
	await _wait(30)
	g = current_scene
	kit = g.home
	st = kit._style
	_ok("Carousel Landing installed", st != null and kit.current_screen() in ["", "landing"])
	# Landing
	_ok("Landing PLAY present", st.play_btn.visible)
	_ok("Landing carousel: 8 variants + Video Poker + Training", st.slides.size() == 10 and st.slides[8] == "vp" and st.slides[9] == "training")
	_ok("Landing chips pill", "🪙" in st.chips_pill.text)
	_ok("Landing 🏆 + ⚙ icons", _has_text(st.screens.landing, "🏆") and _has_text(st.screens.landing, "⚙"))
	var c0: int = st.cur
	st._show_slide(1)
	await _wait()
	_ok("Landing ‹ › moves the carousel", st.cur != c0)
	# variant via the carousel
	st.cur = st.slides.find("draw")
	st._open_slide()
	await _wait()
	_ok("Tap the hand -> VARIANT", kit.current_screen() == "variant" and g.menu_variant == "draw")
	_ok("VARIANT title is the game", st.v_word.text == g.tr(load("res://scripts/games/video_poker/video_poker_table.gd").rules_for("draw").short_title()).to_upper())
	kit.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait()
	_ok("Android back: variant -> landing", kit.current_screen() == "landing")
	st.open_variant("holdem")
	await _wait()
	st.v_play.pressed.emit()
	await _wait()
	_ok("VARIANT PLAY -> cash table", g.mode == "cash" and not kit.is_home_visible())
	# pause
	kit.pause()
	await _wait()
	_ok("Pause opens, RESUME dominant", kit.pause_overlay.visible and _has_text(kit.pause_overlay, "RESUME"))
	_ok("Pause Restart / Records / Options / Home", _has_text(kit.pause_overlay, "Restart") and _has_text(kit.pause_overlay, "Records") and _has_text(kit.pause_overlay, "Options") and _has_text(kit.pause_overlay, "Home"))
	_ok("Pause ❓ and 📸 corner icons", _has_text(kit.pause_overlay, "❓") and _has_text(kit.pause_overlay, "📸"))
	kit.resume_play()
	await _wait()
	_ok("Pause RESUME -> play", not kit.pause_overlay.visible and g.mode == "cash")
	await _home()
	# career
	st.open_variant("holdem")
	await _wait()
	st._open_career()
	await _wait()
	_ok("VARIANT ▸ CAREER", g.career_screen.visible)
	await _home()
	# tables -> stakes -> START
	st.open_variant("holdem")
	kit.go_screen("tables")
	await _wait()
	_ok("VARIANT ▸ TABLES", kit.current_screen() == "tables")
	kit.go_screen("stakes")
	await _wait()
	_ok("TABLES ▸ CASH ▸ STAKES (3)", kit.current_screen() == "stakes" and st.stake_btns.size() == 3)
	st._pick_stake(0)
	st._start_cash()
	await _wait()
	_ok("STAKES ▸ LOW ▸ START -> cash table", g.mode == "cash" and int(g.prefs.stakes) == 0)
	await _home()
	for i in 3:
		st.open_variant("holdem")
		kit.go_screen("tables")
		kit.go_screen("format")
		await _wait()
		st._pick_fmt(i)
		st._start_tourney()
		await _wait()
		_ok("TABLES ▸ TOURNAMENT ▸ FORMAT %s ▸ START" % ["CLASSIC", "SIT & GO", "HEADS-UP"][i], g.mode == "tourney" and int(g.prefs.tfmt) == i)
		await _home()
	# friends
	st.open_variant("holdem")
	kit.go_screen("friends")
	await _wait()
	_ok("VARIANT ▸ FRIENDS: LOCAL / TABLE / ONLINE", st.friend_btns.has("local") and st.friend_btns.has("table") and st.friend_btns.has("online"))
	_ok("FRIENDS TABLE shown only with table_net", st.friend_btns.table.visible == (g.table_net != null))
	_ok("ONLINE shown only with online", st.friend_btns.online.visible == (g.online != null))
	st._friend("local")
	await _wait()
	_ok("LOCAL -> PLAYERS", kit.current_screen() == "players")
	st._step_players(1)
	_ok("PLAYERS stepper", st.players == 3)
	st._start_local()
	await _wait()
	_ok("PLAYERS ▸ START -> pass and play", g.mode == "local" and int(g.prefs.players) == 3)
	await _home()
	# video poker + training slides
	st.cur = st.slides.find("vp")
	st._open_slide()
	await _wait()
	_ok("Carousel ▸ VIDEO POKER", g.machine.visible)
	await _home()
	st.cur = st.slides.find("training")
	st._open_slide()
	await _wait()
	_ok("Carousel ▸ TRAINING", g.training.visible)
	await _home()
	# records
	for t in 3:
		kit.show_records(t)
		await _wait()
		var o: Control = [kit.lb_overlay, kit.ach_overlay, kit.stats_overlay][t]
		_ok("RECORDS tab %s" % ["Top", "Badges", "Stats"][t], o != null and o.visible and _has_text(o, "Stats"))
		kit._close_overlays()
	kit.show_records(2)
	await _wait()
	_ok("RECORDS ❓ How to Play reachable", _has_text(kit.stats_overlay, "❓"))
	_ok("RECORDS ▸ Stats ▸ All stats ▸ 📈 My stats", _any_text(kit.stats_overlay, "My stats"))
	g._open_stats_from_records()
	await _wait()
	_ok("📈 My stats opens the stats screen", g.stats_screen.visible)
	await _home()
	# options
	kit.go_screen("options")
	await _wait()
	var ov: Array = kit._open_overlays()
	var opts: Control = ov[-1] if not ov.is_empty() else null
	_ok("OPTIONS: Betting + Table (opponents, level, chips, speed)", opts != null and _has_text(opts, "BETTING") and _any_text(opts, "Opponents") and _any_text(opts, "Computer level") and _any_text(opts, "Tournament chips") and _any_text(opts, "Blinds go up"))
	_ok("OPTIONS chips + level line", opts != null and _any_text(opts, "1,000") or _any_text(opts, "🪙"))
	kit._close_overlays()
	g._set_pref(1, "level", 0)
	_ok("Options pref persists (level)", int(g.prefs.level) == 1)
	kit.go_screen("howto")
	await _wait()
	_ok("How to Play opens with illustrated steps", kit.info_overlay.visible and _any_text(kit.info_overlay, "BEST HAND"))
	kit._close_overlays()
	_ok("Landing ← Hub wired", kit.has_method("_on_hub_pressed"))
	print("menu walk: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
