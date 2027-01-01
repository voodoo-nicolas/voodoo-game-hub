extends Control

## Poker: Texas Hold'em, Omaha, Five Card Draw and Seven Card Stud against
## the computer (cash tables and tournaments), on one phone (pass and play)
## or online (heads-up, or a friends table of up to six phones), plus the
## Video Poker machine and 🎓 Training (a
## coach, hand rankings and drills). Play chips only, kept between visits.
##
## The pack id stays video_poker: Poker grew out of the Video Poker game,
## and its stats and leaderboard carry on.
##
## The table is video_poker_table.gd (pure logic and JSON-safe: it is the
## save and the online state), drawn by video_poker_view.gd. The computer
## players and the coach think on a worker thread (video_poker_ai.gd).

const Table = preload("res://scripts/games/video_poker/video_poker_table.gd")
const AI = preload("res://scripts/games/video_poker/video_poker_ai.gd")
const Eval = preload("res://scripts/games/video_poker/video_poker_eval.gd")
const Cards = preload("res://scripts/games/video_poker/video_poker_cards.gd")
const DailyChips = preload("res://scripts/games/video_poker/daily_chips.gd")
const Chips = preload("res://scripts/games/video_poker/video_poker_chips.gd")
const SoundLib = preload("res://scripts/games/video_poker/sound_lib.gd")
const View = preload("res://scripts/games/video_poker/video_poker_view.gd")
const Machine = preload("res://scripts/games/video_poker/video_poker_machine.gd")
const Training = preload("res://scripts/games/video_poker/video_poker_training.gd")
const History = preload("res://scripts/games/video_poker/video_poker_history.gd")
const Profile = preload("res://scripts/games/video_poker/video_poker_profile.gd")
const Characters = preload("res://scripts/games/video_poker/video_poker_characters.gd")
const Career = preload("res://scripts/games/video_poker/video_poker_career.gd")
const CareerScreen = preload("res://scripts/games/video_poker/video_poker_career_screen.gd")
const StatsScreen = preload("res://scripts/games/video_poker/video_poker_stats_screen.gd")
const Look = preload("res://scripts/games/video_poker/video_poker_look.gd")
const Menu = preload("res://scripts/games/video_poker/video_poker_menu.gd")
const Carousel = preload("res://scripts/games/video_poker/video_poker_carousel.gd")  # the menus (carousel standard, MENU_MAP.md)
const PokerFx = preload("res://scripts/games/video_poker/video_poker_fx.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/video_poker/home_kit.gd")
const LANDING_ART := "res://games/video_poker/art/classic/landing.webp"
const HELP := preload("res://scripts/games/video_poker/video_poker_help.gd")
## Not preloaded: apps before v0.20 / v0.14 don't have them.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const ONLINE_MATCH_PATH := "res://scripts/common/online_match.gd"
## Tables of 2-6 friends (apps from v0.39): without it, online stays heads-up.
const ONLINE_TABLE_PATH := "res://scripts/common/online_table.gd"
const TITLE_FOR_HOME := HELP.TITLE

## The table in progress (cash, tournament, pass and play).
const SAVE_PATH := "user://video_poker_save.json"
## The Video Poker machine's hand in progress.
const VP_SAVE_PATH := "user://video_poker_machine.json"
## The player's chips and their last choices.
const CHIPS_PATH := "user://video_poker_chips.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded

const START_CHIPS := 1000
## Below this (and nothing at a table) you are out until the day's new chips (daily_chips.gd). Until 2026-12-24
## the house topped you up at once.
const BROKE_BELOW := 10
## Cash tables: [small blind, big blind, buy-in]. You can sit with 40% of it.
const STAKES := [[10, 20, 1000], [50, 100, 5000], [250, 500, 25000]]
const STAKE_NAMES := ["Low stakes", "Mid stakes", "High stakes"]
const MIN_BUYIN := 0.4
## Tournaments, pass and play and online matches: everyone starts with
## MATCH_STACK and the blinds climb these levels.
const MATCH_STACK := 1500
const BLIND_LEVELS := [[10, 20], [15, 30], [25, 50], [50, 100], [75, 150], [100, 200], [150, 300],
	[200, 400], [300, 600], [400, 800], [600, 1200], [1000, 2000], [1500, 3000], [2500, 5000], [4000, 8000]]
const HANDS_PER_LEVEL := {"tourney": 6, "local": 8, "online": 8}
const PRACTICE_STACK := 1000
## Tournament formats: [title, what it is, opponents (0 = the player picks), stack index, speed index].
const FORMATS := [
	["🏆 Tournament", "You pick the table: 1 to 5 computer players.", 0, 1, 1],
	["⚡ Sit & Go", "A full table of six, fast blinds. Over in a few minutes.", 5, 0, 0],
	["🥊 Heads-up", "You against one computer player, fast blinds. Winner takes all.", 1, 1, 0],
]
const STACKS := [1000, 1500, 3000]
## Hands per blind level: Fast, Normal, Slow.
const SPEEDS := [4, 6, 10]
const SPEED_NAMES := ["Fast", "Normal", "Slow"]
## Online: the host deals the next hand after this many seconds.
const NEXT_DELAY := 6.0
## Friends table: formats, turn timer choices (seconds, 0 = off), and how
## long the host waits for a player who dropped out before checking or
## folding for them.
const TABLE_FORMATS := ["🏆 Tournament", "💰 Cash"]
const TURN_TIMES := [0, 30, 60]
const AWAY_SEC := 4.0
## Preset emotes (no free text, by the owner's rule).
const EMOTES := ["👍", "😂", "😮", "😎", "🤔", "😬", "🙏", "🍀", "Nice hand!", "Good luck!", "Well played!", "Your turn!"]
const EMOTE_GAP_MS := 2000

const LIMIT_NAMES := {"nl": "No limit", "pl": "Pot limit", "fl": "Limit"}
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]

var info = null   # GameInfo; null on apps without it, so guard every use
var home          # HomeKit
var online: Control = null      # OnlineMatch: heads-up, any app since v0.14
var table_net: Control = null   # OnlineTable: 2-6 friends, apps since v0.39
var net: Control = null         # whichever of the two the current online game uses
var rng := RandomNumberGenerator.new()
var started := false

var t = Table.new()
var history = History.new()   # every hand played, to user://video_poker_history.jsonl
## "" (Home) | cash | tourney | local | online | practice | vp | training
var mode := ""
var chips := START_CHIPS
var purse := {}             # the day's chips (daily_chips.gd), saved with them
var prefs := {"variant": "holdem", "limit": "nl", "opps": 3, "level": 1, "coach": false, "stakes": 0, "players": 2,
	"four_color": false, "odds": false, "piles": true, "tfmt": 0, "tstack": 1, "tspeed": 1,
	"ofmt": 0, "oseats": 4, "ofill": true, "ostack": 1, "ospeed": 1, "oturn": 1, "emotes": true}
var ai_level := 1
var stakes := 0
var buyin := 0
var coach_on := false
var odds_on := false        # Options: show my win chance (a help, like the coach)
var viewer := 0
## Tournament / match bookkeeping: hands dealt, blind level, the order
## seats went out in, how many started.
var meta := {"hands": 0, "level": 0, "out": [], "start": 0}
var handled_hand := -1      # hand_no whose end was already counted
var result_recorded := false
var my_player := 0          # online: 1 host, 2.. guests
var away_sec := AWAY_SEC    # (a test shortens it)
var turn_key := ""          # host: the decision the turn timer is set for
var turn_seen_key := ""     # everyone: the decision the countdown counts for
var turn_seen_ms := 0
var last_emote_ms := -EMOTE_GAP_MS
var friends := {}           # host: the friends table it opened (_friends_cfg)

var think_task := -1
var think_result: Dictionary = {}
var think_key := ""
var coach_task := -1
var coach_result: Dictionary = {}
var coach_key := ""
var coach_note := ""
var speech := ""            # a character's line for the status (once)
var note := ""              # one-off message for the status line

var raise_to := 0
var discards: Array = []
var cover_seat := -1

# ---------- nodes ----------
var table_screen: BoxContainer   # vertical in portrait; in landscape the table left, the controls in side_box
var top_box: MarginContainer
var top_bar: BoxContainer
var bar_gap: Control
var top_col: VBoxContainer
var title_box: VBoxContainer
var pm_box: MarginContainer
var bottom_margin: MarginContainer
var side_box: VBoxContainer
var table_land := false
var pause_btn: Button
var table_compact := false   # landscape on a short screen (big text size): smaller type so the column fits
var title_label: Label
var info_label: Label
var coach_btn: Button
var view: Control
var coach_panel: PanelContainer
var coach_label: Label
var status_label: Label
var size_row: HBoxContainer
var action_row: BoxContainer
var fold_btn: Button
var call_btn: Button
var raise_btn: Button
var next_btn: Button
var leave_btn: Button
var machine: Control
var training: Control
var stats_screen: Control
var career_screen: Control
var menu: Control             # one game's own menu (video_poker_menu.gd)
var menu_variant := ""        # the game whose menu the player came from ("" = the Landing)
var picker: Control           # the Landing's "Choose your game" tiles
var landing_chips: Label
var profile = Profile.new()   # XP, level and lifetime numbers (user://video_poker_profile.json)
var cloud: Node = null        # CloudSave for the profile
var cover: ColorRect
var cover_label: Label
var end_dialog: ColorRect
var sheet: Control = null
var chips_label: Label
var variant_btns: Array = []
var limit_btns: Array = []
var cpu_timer: Timer
var next_timer: Timer
var turn_timer: Timer       # friends table, host: the turn timer and away players
var tick_timer: Timer       # friends table: the countdown in the top line
var emote_btn: Button
var emote_panel: Control
var chip_stream: AudioStreamWAV

func _ready() -> void:
	preload("res://scripts/games/video_poker/video_poker_i18n.gd").install(self)
	Orientation.lock_portrait()
	rng.randomize()
	_load_chips()
	_daily_chips()  # before the Landing is built, which shows them
	_build_ui()
	note = ""
	if info:
		info.high("Most chips", DailyChips.fair(purse, chips + _saved_table_chips()))
	started = false
	_show_screen("")
	# [Dec-2026 audit] CloudSave: the profile (XP, level, career stars) follows the account;
	# the copy with more XP wins. Chips go up and down, so they stay on the device.
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("video_poker", Profile.PATH, _cloud_score, _on_cloud_profile)
		add_child(cloud)
		profile.on_saved = _on_profile_saved
	_table_music()  # [Dec-2026 audit] music from the shared library (owner OK 2026-12-17)

## Background music from the hub's Music library (lively); apps without Music play none.
func _table_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 1, 2.0)

func _cloud_score(p: Dictionary) -> int:
	return int(p.get("xp", 0))

func _on_cloud_profile() -> void:
	profile.load_file()

func _on_profile_saved() -> void:
	if cloud:
		cloud.saved()

func _exit_tree() -> void:
	for task in [think_task, coach_task]:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)
	think_task = -1
	coach_task = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

# ---------- chips and choices ----------

func _load_chips() -> void:
	var d = SaveUtil.read(CHIPS_PATH)
	if d != null:
		chips = int(d.get("chips", START_CHIPS))
		var pu = d.get("purse", {})
		purse = pu if pu is Dictionary else {}
		var p: Dictionary = d.get("prefs", {})
		for k in prefs:
			if p.has(k):
				prefs[k] = p[k]
	prefs.opps = clampi(int(prefs.opps), 1, 5)
	prefs.level = clampi(int(prefs.level), 0, 2)
	prefs.players = clampi(int(prefs.players), 2, 6)
	prefs.stakes = clampi(int(prefs.stakes), 0, STAKES.size() - 1)
	prefs.coach = bool(prefs.coach)
	prefs.four_color = bool(prefs.four_color)
	prefs.odds = bool(prefs.odds)
	prefs.piles = bool(prefs.piles)
	prefs.tfmt = clampi(int(prefs.tfmt), 0, FORMATS.size() - 1)
	prefs.tstack = clampi(int(prefs.tstack), 0, STACKS.size() - 1)
	prefs.tspeed = clampi(int(prefs.tspeed), 0, SPEEDS.size() - 1)
	prefs.ofmt = clampi(int(prefs.ofmt), 0, TABLE_FORMATS.size() - 1)
	prefs.oseats = clampi(int(prefs.oseats), 2, 6)
	prefs.ofill = bool(prefs.ofill)
	prefs.ostack = clampi(int(prefs.ostack), 0, STACKS.size() - 1)
	prefs.ospeed = clampi(int(prefs.ospeed), 0, SPEEDS.size() - 1)
	prefs.oturn = clampi(int(prefs.oturn), 0, TURN_TIMES.size() - 1)
	prefs.emotes = bool(prefs.emotes)
	Cards.four_color = prefs.four_color
	odds_on = prefs.odds
	if not Table.VARIANTS.has(str(prefs.variant)):
		prefs.variant = "holdem"
	if not Table.LIMITS.has(str(prefs.limit)):
		prefs.limit = "nl"
	coach_on = prefs.coach
	# The old Video Poker kept its credits in the table save: bring them over
	# (a coin is now 10 chips).
	var old = SaveUtil.read(SAVE_PATH)
	if old != null and not old.has("v") and old.has("credits"):
		chips += int(old.get("credits", 0)) * 10
		SaveUtil.delete(SAVE_PATH)
		_save_chips()
	if d == null:
		_save_chips()

func _save_chips() -> void:
	SaveUtil.write(CHIPS_PATH, {"chips": chips, "prefs": prefs, "purse": purse})

## Chips sitting at a saved cash table (not in `chips` while seated).
func _saved_table_chips() -> int:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or str(d.get("mode", "")) != "cash":
		return 0
	var tt = Table.new()
	tt.from_dict(d.get("t", {}))
	for s in tt.seats:
		if int(s.kind) == 1:
			return int(s.stack)  # chips already in a pot stay there
	return 0

## The day's chips (owner 2026-12-24): once a day the stack is filled up to 1,000, a subscriber's to 3,000.
## Lost = done until tomorrow; tournaments, Career, Training and friends' tables don't need chips.
func _daily_chips() -> bool:
	var day: int = int(purse.get("day", -1))
	var add: int = DailyChips.top_up(purse, chips + _saved_table_chips(), HomeKit.full_access())
	if add > 0:
		chips += add
		note = tr("Today's chips: +%s") % DailyChips.num(add)
	if add > 0 or int(purse.get("day", -1)) != day:
		_save_chips()
	return add > 0

func _is_broke() -> bool:
	return chips < BROKE_BELOW and _saved_table_chips() <= 0

func _broke_text() -> String:
	return tr("Out of chips for today") + ". " + DailyChips.wait_text()

## The quiet subscriber line, where the player ran out (null when there is nothing to offer).
func _chips_offer() -> Button:
	if HomeKit.full_access() or not HomeKit.can_offer():
		return null
	var b := HomeKit.neon_button(tr("★ Subscribers get %s chips a day. Tap to see.") % DailyChips.num(DailyChips.SUB), HomeKit.GOLD, 22, 60)
	HomeKit.bare_button(b, HomeKit.GOLD)
	b.pressed.connect(home.open_offer)
	return b

func _update_most_chips() -> void:
	if not info:
		return
	var total := chips
	if mode == "cash":
		var me := _hero_seat()
		if me >= 0:
			total += int(t.seats[me].stack)
	info.high("Most chips", DailyChips.fair(purse, total))

# ---------- building the screen ----------

## Look (STANDARDS §9): "classic" = traditional ivory cards on green felt (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: Control   # the table screen's room (video_poker_fx.gd): the look's picture, light, dust

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	Look.set_skin(skin)  # the table, seats, chips and cards all read their colours from it
	# the rooms behind the table, menus, Career and Stats follow the look
	for r in find_children("*", "Control", true, false):
		if r.has_method("_apply"):
			r.call("_apply")
	_apply_landing_art()
	_redraw_cards()

## The Landing's background is the table scene of the current look.
func _apply_landing_art() -> void:
	var tex := Look.tex("landing")
	if home == null or tex == null:
		return
	var layer = home.get("home")
	if not (layer is Control) or home.get("_style") != null:  # the carousel draws its own room
		return
	for c in layer.get_children():
		if c is TextureRect and (c as TextureRect).stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED:
			(c as TextureRect).texture = tex
			return

func _redraw_cards() -> void:
	for n in find_children("*", "CanvasItem", true, false):
		n.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	# Was: bg = HomeKit.backdrop() (the shared felt, STANDARDS §9 FELT_GAMES); since 2026-11-17 Poker has its own room.
	bg = PokerFx.room(0.4)
	add_child(bg)
	_build_table_screen()

	machine = Machine.new()
	machine.visible = false
	machine.pause_pressed.connect(_on_pause)
	machine.chips_changed.connect(_on_machine_chips)
	machine.hand_finished.connect(_on_machine_hand)
	add_child(machine)

	training = Training.new()
	training.visible = false
	training.back_pressed.connect(_leave_training)
	training.practice_pressed.connect(_start_practice)
	add_child(training)
	stats_screen = StatsScreen.new()
	stats_screen.visible = false
	stats_screen.back_pressed.connect(_leave_stats)
	add_child(stats_screen)
	career_screen = CareerScreen.new()
	career_screen.visible = false
	career_screen.back_pressed.connect(_leave_career)
	career_screen.start_pressed.connect(_start_career)
	add_child(career_screen)
	menu = Menu.new()
	menu.visible = false
	menu.home_pressed.connect(_close_menu)
	menu.action.connect(_on_menu_action)
	menu.limit_picked.connect(_pick_limit)
	add_child(menu)

	_build_cover()
	end_dialog = UI.build_dialog("", [
		{"text": tr("Play again"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)

	cpu_timer = Timer.new()
	cpu_timer.one_shot = true
	cpu_timer.timeout.connect(_on_cpu_timer)
	add_child(cpu_timer)
	next_timer = Timer.new()
	next_timer.one_shot = true
	next_timer.timeout.connect(_on_next_timer)
	add_child(next_timer)
	turn_timer = Timer.new()
	turn_timer.one_shot = true
	turn_timer.timeout.connect(_on_turn_timer)
	add_child(turn_timer)
	tick_timer = Timer.new()
	tick_timer.wait_time = 1.0
	tick_timer.timeout.connect(_on_tick)
	add_child(tick_timer)

	if ResourceLoader.exists(ONLINE_MATCH_PATH):
		online = load(ONLINE_MATCH_PATH).new("video_poker", tr(TITLE_FOR_HOME), _online_state)
		online.started.connect(_on_online_started)
		online.remote_move.connect(_on_remote_move)
		online.remote_state.connect(_on_remote_state)
		online.remote_new_game.connect(_on_remote_new_game)
		online.status_changed.connect(_render)
		add_child(online)
	if ResourceLoader.exists(ONLINE_TABLE_PATH):
		table_net = load(ONLINE_TABLE_PATH).new("video_poker", tr(TITLE_FOR_HOME), _online_state)
		table_net.started.connect(_on_table_started)
		table_net.remote_move.connect(_on_remote_move)
		table_net.remote_state.connect(_on_remote_state)
		table_net.remote_new_game.connect(_on_remote_new_game)
		table_net.remote_event.connect(_on_remote_event)
		table_net.status_changed.connect(_on_net_status)
		add_child(table_net)
		# The kit only knows the heads-up lobby: this one hides / shows Home itself.
		table_net.lobby.cancelled.connect(_on_table_lobby_cancelled)
		table_net.lobby.visibility_changed.connect(_on_table_lobby_shown)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	training.info = info
	var modes: Array = [
		{"text": "💰 Cash game", "sub": "Sit down with the computer. Leave any time.", "action": _ask_cash},
		{"text": "🎯 Career", "sub": "A boss at every table. Beat them to open the next", "action": _open_career},
		{"text": "🏆 Tournaments", "sub": "Tournament, Sit & Go or Heads-up: everyone starts equal, last one standing wins", "action": _ask_tourney},
		{"text": "🎰 Video Poker", "sub": "Jacks or Better, played with your chips", "action": _start_vp, "color": HomeKit.PINK},
		{"text": "🎓 Training", "sub": "A coach at the table, hand rankings and drills", "action": _open_training, "color": HomeKit.LIME},
		{"text": "👥 Pass and play", "sub": "2 to 6 players share one phone", "multi": true, "action": _ask_local},
	]
	if table_net:
		modes.append({"text": "🃏 Friends table", "sub": "2 to 6 friends at one table, each on their own phone", "multi": true,
			"color": HomeKit.PURPLE, "action": _ask_friends})
	if online:
		modes.append({"text": "🌐 Online", "sub": "Heads-up against a friend on another phone", "multi": true,
			"color": HomeKit.PURPLE, "action": online.open_lobby})
	home = HomeKit.new({
		"help": HELP,
		"info": info,
		"play_look": "chip", "play_color": Color("e0384a"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"art": LANDING_ART,  # the Classic picture; _set_skin swaps in the Voodoo one
		"subtitle": "Hold'em, Omaha, Draw, Stud and more. Play chips only.",
		"logo": _draw_home_logo,
		# "extra": _add_home_options,  # was: Landing extras; now in ⚙ Options (carousel standard)
		"landing": "carousel",
		"landing_style": Carousel,
		"records": true,
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"card_look": Callable(Carousel, "card_look"),
		"howto_steps": Callable(Carousel, "howto_steps"),
		"pause_look": Callable(Carousel, "pause_look"),
		"no_rotate": false,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"board": "Most chips",
		"board_note": "The most chips you've ever had. Play chips only. A subscriber's bigger daily stack counts as if it were the free one.",
		"online": online,
		"options": _add_options,
		# "more": [["📈 My stats", HomeKit.PURPLE, _open_all_stats]],  # was: Landing "More"; My stats now under 🏆 Records → Stats
		"records_more": [["📈 My stats", HomeKit.PURPLE, _open_stats_from_records]],
	})
	add_child(home)
	# _install_picker()  # was: the stack Landing's game picker; the carousel Landing replaces it (function kept)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.035)  # the free corner at the end of the top bar
	add_child(drawer)

func _build_table_screen() -> void:
	table_screen = BoxContainer.new()
	table_screen.vertical = true
	table_screen.add_theme_constant_override("separation", 6)
	add_child(table_screen)
	table_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top := MarginContainer.new()
	top_box = top
	top_col = VBoxContainer.new()
	top_col.add_theme_constant_override("separation", 0)
	top.add_child(top_col)
	top.add_theme_constant_override("margin_top", 16)
	top.add_theme_constant_override("margin_left", 14)
	top.add_theme_constant_override("margin_right", 14)
	table_screen.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top_col.add_child(bar)
	top_bar = bar
	pause_btn = Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(72, 60)
	HomeKit.bare_button(pause_btn, HomeKit.GOLD)  # §19f: bare icons in the bar
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var titles := VBoxContainer.new()
	title_box = titles
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	bar.add_child(titles)
	bar_gap = Control.new()  # landscape: pushes 🎓 to the end of the row
	bar_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_gap.visible = false
	bar.add_child(bar_gap)
	title_label = HomeKit.label("", 26, HomeKit.GOLD.lerp(Color.WHITE, 0.4), false, true)
	title_label.clip_text = true
	titles.add_child(title_label)
	info_label = HomeKit.label("", 20, HomeKit.DIM, true, true)  # wraps: a tournament's line is long
	titles.add_child(info_label)
	coach_btn = Button.new()
	coach_btn.text = "🎓"
	coach_btn.custom_minimum_size = Vector2(72, 60)
	coach_btn.toggle_mode = true
	HomeKit.bare_button(coach_btn, HomeKit.LIME)
	coach_btn.pressed.connect(_toggle_coach)
	bar.add_child(coach_btn)
	emote_btn = Button.new()
	emote_btn.text = "💬"
	emote_btn.custom_minimum_size = Vector2(72, 60)
	emote_btn.visible = false
	HomeKit.bare_button(emote_btn, HomeKit.PURPLE)
	emote_btn.pressed.connect(_toggle_emotes)
	bar.add_child(emote_btn)
	# A free corner for the floating ⚙ tab (the whole table below is tappable).
	var tab_space := Control.new()
	tab_space.custom_minimum_size = Vector2(40, 0)
	tab_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(tab_space)

	view = View.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.card_tapped.connect(_on_card_tapped)
	table_screen.add_child(view)

	var pm := MarginContainer.new()
	pm_box = pm
	for side in ["left", "right"]:
		pm.add_theme_constant_override("margin_" + side, 14)
	table_screen.add_child(pm)
	# Turned sideways the bar and the controls move into a column beside the table.
	side_box = VBoxContainer.new()
	side_box.visible = false
	table_screen.add_child(side_box)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_box.add_child(spacer)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	pm.add_child(col)
	coach_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# (a lime frame until 2026-12-24; now a line at its left: §19f)
	sb.bg_color = Color(HomeKit.LIME, 0.0)
	sb.border_color = Color(HomeKit.LIME, 0.6)
	sb.border_width_left = 3
	for side in ["left", "right"]:
		sb.set("content_margin_" + side, 12)
	for side in ["top", "bottom"]:
		sb.set("content_margin_" + side, 6)
	coach_panel.add_theme_stylebox_override("panel", sb)
	col.add_child(coach_panel)
	coach_label = HomeKit.label("", 21, HomeKit.LIME.lerp(Color.WHITE, 0.35), true)
	coach_panel.add_child(coach_label)
	status_label = HomeKit.label("", 24, HomeKit.WHITE, true, true)
	col.add_child(status_label)

	size_row = HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 8)
	col.add_child(size_row)
	var specs := [["−", _step_raise.bind(-1)], ["Min", _size_preset.bind("min")], ["½ Pot", _size_preset.bind("half")],
		["Pot", _size_preset.bind("pot")], ["All in", _size_preset.bind("all")], ["+", _step_raise.bind(1)]]
	for s in specs:
		var b := HomeKit.neon_button(tr(s[0]), HomeKit.MAGENTA, 22, 56)
		HomeKit.bare_button(b, HomeKit.MAGENTA)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.clip_text = true
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:   # narrow margins: "All in" was cut at extra large text
			var narrow: StyleBox = b.get_theme_stylebox(st).duplicate()
			narrow.content_margin_left = 2
			narrow.content_margin_right = 2
			b.add_theme_stylebox_override(st, narrow)
		b.size_flags_stretch_ratio = 0.5 if s[0] in ["−", "+"] else 1.0
		b.pressed.connect(s[1])
		size_row.add_child(b)
		PokerFx.press(b)

	var bm := MarginContainer.new()
	bottom_margin = bm
	bm.add_theme_constant_override("margin_bottom", 26)
	col.add_child(bm)
	action_row = BoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	bm.add_child(action_row)
	fold_btn = _action_button("Fold", HomeKit.DIM, _on_fold)
	fold_btn.set_meta("sfx", "")
	HomeKit.bare_button(fold_btn, HomeKit.GOLD)
	call_btn = _action_button("Call", HomeKit.CYAN, _on_call)
	call_btn.set_meta("sfx", "")
	raise_btn = _action_button("Raise", HomeKit.MAGENTA, _on_raise)
	raise_btn.set_meta("sfx", "")
	leave_btn = _action_button("Leave table", HomeKit.DIM, _on_leave)
	HomeKit.bare_button(leave_btn, HomeKit.GOLD)
	next_btn = _action_button("Next hand ▶", HomeKit.LIME, _on_next)
	next_btn.set_meta("sfx", "")
	get_viewport().size_changed.connect(_fit_table_layout)
	_fit_table_layout()

## Portrait: bar, table, controls stacked. Landscape (wider than tall): the
## table fills the left and the bar and controls stack in a column at the right,
## the action buttons one above the other.
func _fit_table_layout() -> void:
	if table_screen == null or not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var land := vp.x > vp.y * 1.1
	if land != table_land:
		table_land = land
		table_screen.vertical = not land
		table_screen.add_theme_constant_override("separation", 12 if land else 6)
		side_box.visible = land
		# the title and blinds get a line of their own in the narrow column
		bar_gap.visible = land
		title_box.reparent(top_col if land else top_bar, false)
		if not land:
			top_bar.move_child(title_box, 1)
		if land:
			top_box.reparent(side_box, false)
			side_box.move_child(top_box, 0)
			pm_box.reparent(side_box, false)
		else:
			top_box.reparent(table_screen, false)
			table_screen.move_child(top_box, 0)
			pm_box.reparent(table_screen, false)
			table_screen.move_child(pm_box, 2)
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom_margin.add_theme_constant_override("margin_bottom", 6 if table_compact else (14 if land else 26))
	if land:
		side_box.custom_minimum_size.x = clampf(vp.x * 0.32, 330.0, 440.0)
	var compact := land and vp.y < 600.0
	if compact != table_compact:
		table_compact = compact
		for pair in [[title_label, 20, 26], [info_label, 15, 20], [coach_label, 15, 21], [status_label, 17, 24]]:
			(pair[0] as Label).add_theme_font_size_override("font_size", pair[1] if compact else pair[2])
		for b in action_row.get_children():
			(b as Button).add_theme_font_size_override("font_size", 19 if compact else 25)
		for b in size_row.get_children():
			(b as Button).add_theme_font_size_override("font_size", 18 if compact else 22)
			(b as Button).custom_minimum_size.y = 36.0 if compact else 56.0
		for b in [pause_btn, coach_btn, emote_btn]:
			(b as Button).custom_minimum_size.y = 44.0 if compact else 60.0
		top_box.add_theme_constant_override("margin_top", 6 if compact else 16)
		action_row.add_theme_constant_override("separation", 4 if compact else 10)
		size_row.get_parent().add_theme_constant_override("separation", 4 if compact else 8)
		bottom_margin.add_theme_constant_override("margin_bottom", 6 if compact else (14 if land else 26))
	action_row.vertical = land
	var h := 76.0
	if land:
		h = 38.0 if compact else clampf(vp.y * 0.085, 48.0, 64.0)
	for b in [fold_btn, call_btn, raise_btn, leave_btn, next_btn]:
		(b as Button).custom_minimum_size.y = h

func _action_button(text: String, color: Color, action: Callable) -> Button:
	var b := HomeKit.neon_button(tr(text), color, 25, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	PokerFx.press(b)
	action_row.add_child(b)
	return b

## Pass and play: a full-screen cover whenever the phone changes hands.
func _build_cover() -> void:
	cover = ColorRect.new()
	cover.color = HomeKit.BG
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.visible = false
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	cover.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	box.custom_minimum_size = Vector2(560, 0)
	center.add_child(box)
	box.add_child(HomeKit.label("🂠", 90, HomeKit.PURPLE, false, true))
	cover_label = HomeKit.label("", 38, HomeKit.WHITE, true, true)
	box.add_child(cover_label)
	box.add_child(HomeKit.label(tr("Everyone else, look away!"), 24, HomeKit.DIM, true, true))
	var ready := HomeKit.neon_button(tr("I'm ready"), HomeKit.LIME, 32, 84)
	ready.pressed.connect(_on_cover_ready)
	box.add_child(ready)
	var pause := HomeKit.neon_button(tr("⏸ Pause"), HomeKit.DIM, 26, 64)
	HomeKit.bare_button(pause, HomeKit.GOLD)
	pause.pressed.connect(_on_pause)
	box.add_child(pause)

func _show_screen(which: String) -> void:
	table_screen.visible = which == "table"
	machine.visible = which == "vp"
	training.visible = which == "training"
	stats_screen.visible = which == "stats"
	career_screen.visible = which == "career"
	menu.visible = which == "menu"
	if which != "table":
		cover.visible = false

# ---------- Home ----------

func _add_home_options(box: VBoxContainer) -> void:
	_daily_chips()
	chips_label = HomeKit.label("", 30, HomeKit.GOLD.lerp(Color.WHITE, 0.35), false, true)
	box.add_child(chips_label)
	_update_chips_label()
	var grid := GridContainer.new()
	if home.get("_style") == null:  # the carousel Landing picks the game; Options keeps only how it is played
		box.add_child(home.section("Game"))
	else:
		grid.visible = false
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var group := ButtonGroup.new()
	variant_btns = []
	for v in Table.VARIANTS:
		var b := _toggle(tr(Table.rules_for(v).short_title()), HomeKit.GOLD, group)
		b.button_pressed = v == prefs.variant
		b.pressed.connect(_pick_variant.bind(v))
		grid.add_child(b)
		variant_btns.append(b)
	box.add_child(home.section("Betting"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var lgroup := ButtonGroup.new()
	limit_btns = []
	for l in Table.LIMITS:
		var b := _toggle(tr(LIMIT_NAMES[l]), HomeKit.CYAN, lgroup)
		b.pressed.connect(_pick_limit.bind(l))
		row.add_child(b)
		limit_btns.append(b)
	_update_limit_buttons()

func _toggle(text: String, color: Color, group: ButtonGroup) -> Button:
	var b := HomeKit.neon_button(text, color, 24, 62)
	b.toggle_mode = true
	b.button_group = group
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HomeKit.bare_button(b, color)  # §19f: the pick is underlined (a lit box until 2026-12-24)
	return b

func _update_chips_label() -> void:
	if chips_label:
		chips_label.text = "🪙 " + tr("Your chips: %s") % View._chips(chips)
		chips_label.text += "\n" + tr("Level %d · %s") % [profile.level(), tr(Profile.title_for(profile.level()))]
		if note != "":
			chips_label.text += "\n" + note
			note = ""

func _pick_variant(v: String) -> void:
	prefs.variant = v
	var forced: String = Table.rules_for(v).forced_limit()
	if forced != "":
		prefs.limit = forced
	_update_limit_buttons()
	_save_chips()

func _pick_limit(l: String) -> void:
	var forced: String = Table.rules_for(str(prefs.variant)).forced_limit()
	if forced != "" and l != forced:
		_update_limit_buttons()
		return
	prefs.limit = l
	_save_chips()

## A variant played with one structure (Seven Card Stud: Limit) greys out the others.
func _update_limit_buttons() -> void:
	var forced: String = Table.rules_for(str(prefs.variant)).forced_limit()
	for i in limit_btns.size():
		if not is_instance_valid(limit_btns[i]):   # Options was closed: its buttons are gone
			continue
		var l: String = Table.LIMITS[i]
		limit_btns[i].disabled = forced != "" and l != forced
		limit_btns[i].button_pressed = l == prefs.limit

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y * 0.78, 150.0)
	var w := h / 1.42
	var o := c.size / 2.0
	# chip piles either side, in the look's chips
	for side in [-1, 1]:
		Chips.draw_stack(c, o + Vector2(side * (w * 1.25 + 40), h * 0.36), 760 if side < 0 else 1650, 42.0)
	# two hole cards, fanned
	var cards := [0, 13]
	for k in 2:
		var ang := (-0.18 if k == 0 else 0.18)
		var center := o + Vector2((k - 0.5) * w * 0.55, 0)
		c.draw_set_transform(center, ang, Vector2.ONE)
		Cards.draw_card(c, Rect2(Vector2(-w / 2.0, -h / 2.0), Vector2(w, h)), cards[k], true, k == 1)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- the game picker and each game's menu ----------

## The Landing (kit stack) gets a "Choose your game" block right under Resume /
## Quick Play; the kit's Single player / Multiplayer buttons are hidden (their
## modes stay in the cfg so the kit's Quick Play and invites still work). The
## kit itself is not changed (it is synced from tools/templates).
func _install_picker() -> void:
	var qb: Button = home.get("quick_btn")
	if qb == null or qb.get_parent() == null:
		return
	var box: Node = qb.get_parent()
	landing_chips = HomeKit.label("", 26, Look.c("gold").lerp(Color.WHITE, 0.35), true, true)
	landing_chips.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	landing_chips.add_theme_constant_override("outline_size", 8)
	box.add_child(landing_chips)
	box.move_child(landing_chips, qb.get_index() + 1)
	_rebuild_picker()
	# hide the kit's group buttons (they sit between the picker and "More")
	var after := false
	for c in box.get_children():
		if c == picker:
			after = true
			continue
		if after and c is Button:
			(c as Button).visible = false
		elif after:
			break
	home.visibility_changed.connect(_on_landing_shown)

func _rebuild_picker() -> void:
	if landing_chips == null:
		return
	var box: Node = landing_chips.get_parent()
	if picker:
		picker.queue_free()
	picker = Menu.picker(_open_menu, _on_picker_extra, str(prefs.variant))
	box.add_child(picker)
	box.move_child(picker, landing_chips.get_index() + 1)
	_update_landing_chips()

func _update_landing_chips() -> void:
	if landing_chips:
		landing_chips.text = "🪙 " + tr("Your chips: %s") % View._chips(chips) + "  ·  " + tr("Level %d · %s") % [profile.level(), tr(Profile.title_for(profile.level()))]

func _on_landing_shown() -> void:
	if home.visible:
		menu_variant = ""
		_daily_chips()
		_rebuild_picker()

func _on_picker_extra(key: String) -> void:
	match key:
		"vp":
			home.play_now(_start_vp)
		"training":
			home.hide_home()
			_open_training()

## One game's menu: the carousel's variant screen (the old Menu screen stays built, unused).
func _open_menu(v: String) -> void:
	if home.get("_style") != null:
		_show_screen("")
		home.show_home()
		home._style.open_variant(v)
		return
	_pick_variant(v)
	menu_variant = v
	mode = ""
	home.hide_home()
	_show_screen("menu")
	var md: Dictionary = _menu_data(v)
	md["kit"] = home   # its Quick game is dressed like PLAY
	menu.open(v, md)

func _menu_data(v: String) -> Dictionary:
	var hands: Array = History.load_all().filter(func(h): return str(h.get("variant", "holdem")) == v and int(h.get("hero", -1)) >= 0)
	var net := 0
	for h in hands:
		var nets: Array = h.get("net", [])
		var hero := int(h.hero)
		if hero < nets.size():
			net += int(nets[hero])
	var st: int = _affordable_stakes()
	var quick: String = tr("Not enough chips for those stakes.")
	if st >= 0:
		quick = tr("Cash table · %s · %d opponents") % [tr(STAKE_NAMES[st]), int(prefs.opps)]
	return {
		"chips_text": View._chips(chips), "hands": hands.size(), "net_text": ("+" if net > 0 else "") + View._chips(net),
		"stars": Career.ladder_stars(v, profile.d.career), "stars_max": Career.ladder(v).size() * 3,
		"quick": quick, "limit": _limit_for(v), "friends": table_net != null, "online": online != null,
	}

## Options: the old Landing extras, then the game's own options.
func _add_options(body: VBoxContainer) -> void:
	_add_home_options(body)
	# the old setup sheets' extra rows (one decision per slide keeps only stakes / format / players there)
	body.add_child(home.section("Table"))
	body.add_child(HomeKit.label(tr("Opponents"), 24, HomeKit.DIM, false))
	body.add_child(home.choice_row(["1", "2", "3", "4", "5"], int(prefs.opps) - 1, _set_pref.bind("opps", 1)))
	body.add_child(HomeKit.label(tr("Computer level"), 24, HomeKit.DIM, false))
	body.add_child(home.choice_row(LEVEL_NAMES, int(prefs.level), _set_pref.bind("level", 0), HomeKit.MAGENTA))
	body.add_child(HomeKit.label(tr("Tournament chips"), 24, HomeKit.DIM, false))
	body.add_child(home.choice_row(["1,000", "1,500", "3,000"], int(prefs.tstack), _set_pref.bind("tstack", 0), HomeKit.GOLD))
	body.add_child(HomeKit.label(tr("Blinds go up"), 24, HomeKit.DIM, false))
	body.add_child(home.choice_row(_speed_names(), int(prefs.tspeed), _set_pref.bind("tspeed", 0), HomeKit.GOLD))
	_add_game_options(body)

## hub.py contact-sheet: a cash table for the pause shot.
func review_play() -> void:
	home.play_now(_quick_game)

## The out-of-chips message, a cash sheet and Career for hub.py boxes.
func review_out() -> void:
	chips = 0
	home.hide_home()
	_ask_cash()

func review_cash() -> void:
	chips = 3000
	home.hide_home()
	_ask_cash()

func review_career() -> void:
	_close_sheet()
	_open_career()

func review_training() -> void:
	_open_training()

func review_menu() -> void:
	home._style.open_variant("holdem")

func review_stakes() -> void:
	home.go_screen("stakes")
	home._style._pick_stake(0)

func _close_menu() -> void:
	menu_variant = ""
	_show_screen("")
	home.show_home()

## Back from a sheet, Career or Stats: to the game's menu it came from, else the Landing.
func _back_to_menu() -> void:
	if menu_variant != "":
		_open_menu(menu_variant)
	else:
		_show_screen("")
		home.show_home()

func _on_menu_action(key: String) -> void:
	match key:
		"quick":
			_quick_game()
		"cash":
			_ask_cash()
		"tourney":
			_ask_tourney()
		"career":
			_open_career()
		"stats":
			_open_stats()
		"local":
			_ask_local()
		"friends":
			if table_net:
				_ask_friends()
		"online":
			if online:
				menu.visible = false
				online.open_lobby()

## The highest stakes the player can sit at, no higher than the last picked; -1 none.
func _affordable_stakes() -> int:
	var best := -1
	for i in STAKES.size():
		if chips >= int(STAKES[i][2] * MIN_BUYIN):
			best = i
	return mini(best, int(prefs.stakes)) if best >= 0 else -1

## ▶ Quick game: a cash table at the last stakes and opponents, no sheet.
func _quick_game() -> void:
	_daily_chips()
	var st := _affordable_stakes()
	if st < 0:
		return
	prefs.stakes = st
	_sit_cash()

func _open_stats_from_records() -> void:
	home._close_overlays()
	home.hide_home()
	_open_all_stats()

func _open_all_stats() -> void:
	menu_variant = ""
	_open_stats()

# ---------- setup sheets ----------

## A full-screen panel with a title, the given rows and Start / Cancel.
func _open_sheet(title: String, build: Callable, start_text: String, start: Callable) -> void:
	_close_sheet()
	if menu:
		menu.visible = false
	sheet = ColorRect.new()
	(sheet as ColorRect).color = Color(HomeKit.BG, 0.98)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.add_to_group("modal_overlay")
	add_child(sheet)
	move_child(sheet, home.get_index())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 40)
	m.add_theme_constant_override("margin_top", 50)
	m.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(m)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	m.add_child(box)
	var tl := HomeKit.label(title, 44, HomeKit.WHITE, true, true)
	tl.add_theme_color_override("font_outline_color", Color(HomeKit.GOLD, 0.5))
	tl.add_theme_constant_override("outline_size", 10)
	box.add_child(tl)
	box.add_child(HomeKit.label("%s · %s" % [tr(Table.rules_for(str(prefs.variant)).title()), tr(LIMIT_NAMES[_limit_for(prefs.variant)])], 24, HomeKit.DIM, true, true))
	build.call(box)
	box.add_child(HomeKit.gap(8))
	var go := HomeKit.neon_button(tr(start_text), HomeKit.LIME, 32, 84)
	go.pressed.connect(start)
	box.add_child(go)
	home.dress_play(go)   # like PLAY (§9.8a)
	var cancel := HomeKit.neon_button(tr("Cancel"), HomeKit.DIM, 26, 66)
	HomeKit.bare_button(cancel, HomeKit.GOLD)
	cancel.pressed.connect(_cancel_sheet)
	box.add_child(cancel)

func _close_sheet() -> void:
	if sheet:
		sheet.queue_free()
		sheet = null

func _cancel_sheet() -> void:
	_close_sheet()
	_back_to_menu()

func _limit_for(variant: String) -> String:
	var forced: String = Table.rules_for(variant).forced_limit()
	return forced if forced != "" else str(prefs.limit)

func _opponent_rows(box: VBoxContainer) -> void:
	box.add_child(home.section("Computer opponents"))
	box.add_child(home.choice_row(["1", "2", "3", "4", "5"], int(prefs.opps) - 1, _set_pref.bind("opps", 1)))
	box.add_child(home.section("Computer level"))
	box.add_child(home.choice_row(LEVEL_NAMES, int(prefs.level), _set_pref.bind("level", 0), HomeKit.MAGENTA))

func _set_pref(i: int, key: String, offset: int) -> void:
	prefs[key] = i + offset
	_save_chips()

func _ask_cash() -> void:
	_daily_chips()
	_open_sheet(tr("💰 Cash game"), _cash_rows, "Sit down", _sit_cash)

func _cash_rows(box: VBoxContainer) -> void:
	box.add_child(HomeKit.label("🪙 " + tr("Your chips: %s") % View._chips(chips), 28, HomeKit.GOLD, false, true))
	if note != "":
		box.add_child(HomeKit.label(note, 22, HomeKit.LIME, true, true))
		note = ""
	if chips < int(STAKES[0][2] * MIN_BUYIN):
		box.add_child(HomeKit.label(_broke_text() if _is_broke() else DailyChips.wait_text(), 24, HomeKit.WHITE, true, true))
		var offer := _chips_offer()
		if offer != null:
			box.add_child(offer)
	box.add_child(home.section("Stakes"))
	var group := ButtonGroup.new()
	var best := 0
	for i in STAKES.size():
		if chips >= int(STAKES[i][2] * MIN_BUYIN):
			best = i
	if int(prefs.stakes) > best:
		prefs.stakes = best
	for i in STAKES.size():
		var s: Array = STAKES[i]
		var text := tr(STAKE_NAMES[i]) + "\n" + tr("Blinds %s/%s · buy-in %s") % [View._chips(s[0]), View._chips(s[1]), View._chips(s[2])]
		var b := _toggle(text, HomeKit.GOLD, group)
		b.custom_minimum_size.y = 90
		b.disabled = chips < int(s[2] * MIN_BUYIN)
		b.button_pressed = i == int(prefs.stakes)
		b.pressed.connect(_set_pref.bind(i, "stakes", 0))
		box.add_child(b)
	_opponent_rows(box)

func _ask_tourney() -> void:
	_close_sheet()
	_open_sheet(tr(FORMATS[int(prefs.tfmt)][0]), _tourney_rows, "Start", _start_tourney)

func _tourney_rows(box: VBoxContainer) -> void:
	var fmt: Array = FORMATS[int(prefs.tfmt)]
	box.add_child(home.section("Format"))
	var names: Array = []
	for f in FORMATS:
		names.append(f[0])
	box.add_child(home.choice_row(names, int(prefs.tfmt), _set_tfmt))
	box.add_child(HomeKit.label(tr(str(fmt[1])), 22, HomeKit.DIM, true, true))
	if int(fmt[2]) == 0:
		box.add_child(home.section("Computer opponents"))
		box.add_child(home.choice_row(["1", "2", "3", "4", "5"], int(prefs.opps) - 1, _set_pref.bind("opps", 1)))
	box.add_child(home.section("Starting chips"))
	box.add_child(home.choice_row(["1,000", "1,500", "3,000"], int(prefs.tstack), _set_pref.bind("tstack", 0), HomeKit.GOLD))
	box.add_child(home.section("Blinds go up"))
	box.add_child(home.choice_row(_speed_names(), int(prefs.tspeed), _set_pref.bind("tspeed", 0), HomeKit.GOLD))
	var levels: Array = []
	for k in 5:
		levels.append("%d/%d" % [BLIND_LEVELS[k][0], BLIND_LEVELS[k][1]])
	box.add_child(HomeKit.label(tr("Blinds: %s ...") % ", ".join(levels), 21, HomeKit.DIM, true, true))
	box.add_child(home.section("Computer level"))
	box.add_child(home.choice_row(LEVEL_NAMES, int(prefs.level), _set_pref.bind("level", 0), HomeKit.MAGENTA))

## "Fast\nevery 4 hands", ...
func _speed_names() -> Array:
	var out: Array = []
	for k in SPEEDS.size():
		out.append(tr(SPEED_NAMES[k]) + "\n" + tr("every %d hands") % SPEEDS[k])
	return out

## A format picks its table size, starting chips and blind speed; the sheet is rebuilt.
func _set_tfmt(i: int) -> void:
	prefs.tfmt = i
	var f: Array = FORMATS[i]
	if int(f[2]) > 0:
		prefs.opps = int(f[2])
	prefs.tstack = int(f[3])
	prefs.tspeed = int(f[4])
	_save_chips()
	_ask_tourney()

## Hands per blind level at this match.
func _hpl() -> int:
	return maxi(1, int(meta.get("hpl", HANDS_PER_LEVEL.get(mode, 6))))

func _ask_local() -> void:
	_open_sheet(tr("👥 Pass and play"), _local_rows, "Start", _start_local)

func _local_rows(box: VBoxContainer) -> void:
	box.add_child(HomeKit.label(tr("Everyone starts with %s chips; the blinds go up every %d hands. Last one with chips wins.") % [View._chips(MATCH_STACK), HANDS_PER_LEVEL.local], 24, HomeKit.DIM, true, true))
	box.add_child(home.section("Players"))
	box.add_child(home.choice_row(["2", "3", "4", "5", "6"], int(prefs.players) - 2, _set_pref.bind("players", 2)))

# ---------- starting a table ----------

## Ends the saved table (Home's New … buttons): chips at a cash table go
## back to the player.
func _discard_save() -> void:
	var at_table := _saved_table_chips()
	if at_table > 0:
		chips += at_table
		_save_chips()
	SaveUtil.delete(SAVE_PATH)

func _new_table(seat_list: Array, sb: int, bb: int, variant: String = "", limit: String = "") -> void:
	history.abandon()
	t = Table.new()
	t.variant = variant if variant != "" else str(prefs.variant)
	t.limit = limit if limit != "" else _limit_for(t.variant)
	t.sb = sb
	t.bb = bb
	t.seats = seat_list
	t.button = rng.randi_range(0, seat_list.size() - 1)
	meta = {"hands": 0, "level": 0, "out": [], "start": seat_list.size()}
	handled_hand = -1
	result_recorded = false
	viewer = 0
	discards = []
	coach_result = {}
	coach_key = ""
	coach_note = ""
	think_key = ""
	coach_on = bool(prefs.coach)  # the coach table turns it on for itself
	end_dialog.visible = false
	cover.visible = false

func _cpu_seats(n: int, stack_of: Callable) -> Array:
	var names: Array = AI.NAMES.duplicate()
	names.shuffle()
	var out: Array = []
	for i in n:
		out.append(_cpu_seat(str(names[i]), int(stack_of.call())))
	return out

## A computer player: a named character plays its own way and shows its style.
func _cpu_seat(name: String, stack: int) -> Dictionary:
	var who: Dictionary = Characters.find(name)
	var style: int = int(who.style) if not who.is_empty() else rng.randi_range(0, AI.STYLES.size() - 1)
	return Table.new_seat(name, stack, 0, style)

func _sit_cash() -> void:
	_close_sheet()
	_discard_save()
	stakes = int(prefs.stakes)
	var s: Array = STAKES[stakes]
	buyin = mini(int(s[2]), chips)
	if buyin < int(s[2] * MIN_BUYIN):
		note = tr("Not enough chips for those stakes.")
		_back_to_menu()
		return
	chips -= buyin
	_save_chips()
	mode = "cash"
	ai_level = int(prefs.level)
	var seat_list: Array = [Table.new_seat("", buyin, 1)]
	seat_list += _cpu_seats(int(prefs.opps), _cpu_buyin)
	_new_table(seat_list, s[0], s[1])
	_begin()

func _cpu_buyin() -> int:
	var s: Array = STAKES[stakes]
	return int(s[2] * rng.randf_range(0.6, 1.4) / s[1]) * s[1]

func _start_tourney() -> void:
	_close_sheet()
	_discard_save()
	mode = "tourney"
	ai_level = int(prefs.level)
	var fmt: Array = FORMATS[int(prefs.tfmt)]
	var n: int = int(fmt[2]) if int(fmt[2]) > 0 else int(prefs.opps)
	var stack: int = STACKS[int(prefs.tstack)]
	var seat_list: Array = [Table.new_seat("", stack, 1)]
	seat_list += _cpu_seats(n, func(): return stack)
	_new_table(seat_list, BLIND_LEVELS[0][0], BLIND_LEVELS[0][1])
	meta.hpl = SPEEDS[int(prefs.tspeed)]
	meta.format = int(prefs.tfmt)
	_begin()

# ---------- Career ----------

func _open_career() -> void:
	mode = "career"
	home.hide_home()
	_show_screen("career")
	career_screen.kit = home
	career_screen.open(profile, str(prefs.variant))

func _leave_career() -> void:
	mode = ""
	_back_to_menu()

## One Career stage: the boss and the stage's characters at a normal tournament table.
func _start_career(id: String) -> void:
	var st: Dictionary = Career.stage(id)
	if st.is_empty():
		return
	_close_sheet()
	_discard_save()
	mode = "tourney"
	ai_level = int(st.level)
	var seat_list: Array = [Table.new_seat("", Career.START_STACK, 1)]
	var others: Array = []
	for nm in st.others:
		others.append(_cpu_seat(str(nm), Career.START_STACK))
	others.append(_cpu_seat(str(st.boss), int(round(Career.START_STACK * float(st.boss_stack) / 10.0)) * 10))
	others.shuffle()
	seat_list += others
	_new_table(seat_list, BLIND_LEVELS[0][0], BLIND_LEVELS[0][1], str(st.variant), str(st.limit))
	meta.hpl = int(st.hpl)
	meta.career = id
	meta.aids = false
	coach_on = false
	odds_on = bool(prefs.odds)
	_begin()

func _start_local() -> void:
	_close_sheet()
	_discard_save()
	mode = "local"
	var seat_list: Array = []
	for i in int(prefs.players):
		seat_list.append(Table.new_seat(tr("Player %d") % (i + 1), MATCH_STACK, i + 1))
	_new_table(seat_list, BLIND_LEVELS[0][0], BLIND_LEVELS[0][1])
	_begin()

## Training's coach table: practice chips, the coach on, Normal opponents.
func _start_practice() -> void:
	mode = "practice"
	ai_level = 1
	var seat_list: Array = [Table.new_seat("", PRACTICE_STACK, 1)]
	seat_list += _cpu_seats(maxi(2, int(prefs.opps)), func(): return PRACTICE_STACK)
	_new_table(seat_list, 10, 20)
	coach_on = true
	_begin()

func _begin() -> void:
	started = true
	home.hide_home()
	_show_screen("table")
	_deal()

func _deal() -> void:
	next_timer.stop()
	cpu_timer.stop()
	match mode:
		"cash":
			_refresh_cash_seats()
		"practice":
			for s in t.seats:
				if int(s.stack) <= 0:
					s.stack = PRACTICE_STACK
		"online" when str(meta.get("fmt", "")) == "cash":
			# Friends cash table: the blinds stay, a busted player buys back in.
			meta.hands = int(meta.hands) + 1
			for i in t.seats.size():
				if int(t.seats[i].stack) <= 0:
					t.seats[i].stack = int(meta.stack)
					if i < meta.buys.size():
						meta.buys[i] = int(meta.buys[i]) + 1
		"tourney", "local", "online":
			if mode == "online":
				# Who went out, in order (here, not at the hand's end: only a
				# deal may change what every phone shares).
				for i in t.seats.size():
					if int(t.seats[i].stack) <= 0 and not meta.out.has(i):
						meta.out.append(i)
			meta.hands = int(meta.hands) + 1
			var per: int = _hpl()
			meta.level = mini((int(meta.hands) - 1) / per, BLIND_LEVELS.size() - 1)
			t.sb = BLIND_LEVELS[meta.level][0]
			t.bb = BLIND_LEVELS[meta.level][1]
	discards = []
	coach_note = ""
	if not t.start_hand(rng):
		_render()
		return
	_sfx("card_shuffle")
	if mode == "local":
		# The first person to act gets the phone.
		cover.visible = false
	_send({"deal": t.hand_no})
	_after_change()

## Cash: busted computer players leave and someone new sits down.
func _refresh_cash_seats() -> void:
	var taken := {}
	for s in t.seats:
		taken[str(s.name)] = true
	for i in t.seats.size():
		var s: Dictionary = t.seats[i]
		if int(s.kind) != 0 or int(s.stack) > 0:
			continue
		var names: Array = AI.NAMES.filter(func(n): return not taken.has(n))
		var nm: String = names.pick_random() if not names.is_empty() else str(s.name)
		taken[nm] = true
		t.seats[i] = _cpu_seat(nm, _cpu_buyin())

# ---------- whose turn ----------

func _is_online() -> bool:
	return net != null and net.is_online() and mode == "online"

## A friends table (OnlineTable), not the heads-up match.
func _is_table() -> bool:
	return _is_online() and net == table_net

## The local player's seat (for stats): single player's seat, my online seat.
func _hero_seat() -> int:
	for i in t.seats.size():
		var k: int = t.seats[i].kind
		if (_is_online() and k == my_player) or (not _is_online() and mode != "local" and k == 1):
			return i
	return -1

func _hero_can_act() -> bool:
	if t.phase not in ["bet", "draw"] or t.to_act < 0 or cover.visible:
		return false
	var k: int = t.seats[t.to_act].kind
	if _is_online():
		return k == my_player and net.can_act(true)
	if mode == "local":
		return k > 0 and t.to_act == viewer
	return k == 1

func _decision_key() -> String:
	return "%d|%d|%s|%d|%d|%d" % [t.hand_no, t.street, t.phase, t.to_act, t.pot_total(), t.raises]

## After anything changed the table: count a finished hand, start the
## computer thinking, hand the phone over, ask the coach, redraw.
func _after_change() -> void:
	if mode == "tourney" and _has_aids():
		meta["aids"] = true
	var finished: Dictionary = history.observe(t, mode, _hero_seat(), _has_aids())
	if not finished.is_empty():
		_on_hand_recorded(finished)
	_check_my_bust()
	_arm_turn_timer()
	if t.phase == "done":
		if handled_hand != t.hand_no:
			handled_hand = t.hand_no
			_hand_over()
		_render()
		return
	if t.phase in ["bet", "draw"] and t.to_act >= 0:
		var k: int = t.seats[t.to_act].kind
		if k == 0:
			if not _is_online() or net.is_host():
				_schedule_cpu()
		elif mode == "local" and t.to_act != viewer and not cover.visible:
			_show_cover(t.to_act)
		if _hero_can_act():
			_reset_raise()
			_request_coach()
	_render()

func _schedule_cpu() -> void:
	if think_task >= 0 or not cpu_timer.is_stopped():
		return
	var me := _hero_seat()
	var watching: bool = me < 0 or not t.in_hand(me)
	if mode == "local":
		watching = false
	cpu_timer.start(0.22 if watching else rng.randf_range(0.5, 0.85))

func _on_cpu_timer() -> void:
	if think_task >= 0 or t.phase not in ["bet", "draw"] or t.to_act < 0 or int(t.seats[t.to_act].kind) != 0:
		return
	think_key = _decision_key()
	view.thinking = t.to_act
	think_task = WorkerThreadPool.add_task(_think.bind(t.to_dict(), ai_level, rng.randi()))
	view.queue_redraw()

func _think(snapshot: Dictionary, level: int, seed: int) -> void:
	think_result = AI.decide(snapshot, level, seed)

func _process(_delta: float) -> void:
	if think_task >= 0 and WorkerThreadPool.is_task_completed(think_task):
		WorkerThreadPool.wait_for_task_completion(think_task)
		think_task = -1
		view.thinking = -1
		if think_key == _decision_key() and int(t.seats[t.to_act].kind) == 0:
			_apply_cpu(think_result)
		else:
			_after_change()
	if coach_task >= 0 and WorkerThreadPool.is_task_completed(coach_task):
		WorkerThreadPool.wait_for_task_completion(coach_task)
		coach_task = -1
		if coach_result.get("key", "") == _decision_key():
			_render()
		elif _hero_can_act():
			_request_coach()

func _apply_cpu(d: Dictionary) -> void:
	var who: int = t.to_act
	if str(d.get("action", "")) == "draw":
		t.draw(d.get("discards", []))
		_sfx("card_deal")
	else:
		if not t.act(str(d.action), int(d.get("amount", 0))):
			if not t.act("check"):
				t.act("fold")
		_action_sfx()
		if who >= 0 and who < t.seats.size() and bool(t.seats[who].allin) and rng.randf() < 0.6:
			_say(who, "allin")
	_send({"cpu": 1})
	_after_change()

# ---------- your moves ----------

func _on_fold() -> void:
	if not _hero_can_act() or t.phase != "bet":
		return
	_coach_feedback("fold")
	t.act("fold")
	_sfx("card_place")
	_after_move()

func _on_call() -> void:
	if not _hero_can_act():
		return
	if t.phase == "draw":
		_do_draw()
		return
	var l: Dictionary = t.legal()
	_coach_feedback("check" if l.can_check else "call")
	t.act("call")
	_action_sfx()
	_after_move()

func _on_raise() -> void:
	if not _hero_can_act() or t.phase != "bet":
		return
	_coach_feedback("raise")
	t.act("raise", raise_to)
	_action_sfx()
	_after_move()

func _do_draw() -> void:
	if not t.rules().can_discard(t.seats[t.to_act].hole, discards):
		note = tr("Pick the card to throw away.") if t.rules().discard_kind() == "drop" else tr("Swap up to 3 cards (4 if you keep an Ace).")
		_sfx("invalid")
		_render()
		return
	t.draw(discards)
	discards = []
	_sfx("card_deal")
	_after_move()

func _after_move() -> void:
	_send({"me": 1})
	_after_change()

func _on_card_tapped(index: int) -> void:
	if t.phase != "draw" or not _hero_can_act():
		return
	if discards.has(index):
		discards.erase(index)
	elif t.rules().discard_kind() == "drop":
		discards = [index]  # one card goes: picking another changes the pick
	else:
		discards.append(index)
	_sfx("toggle")
	_render()

func _reset_raise() -> void:
	var l: Dictionary = t.legal()
	raise_to = int(l.min_to)

func _step_raise(d: int) -> void:
	var l: Dictionary = t.legal()
	if not l.can_raise:
		return
	raise_to = clampi(raise_to + d * t.bb, l.min_to, l.max_to)
	_render()

func _size_preset(which: String) -> void:
	var l: Dictionary = t.legal()
	if not l.can_raise:
		return
	var after_call: int = t.pot_total() + int(l.to_call)
	match which:
		"min": raise_to = l.min_to
		"half": raise_to = t.current_bet + after_call / 2
		"pot": raise_to = t.current_bet + after_call
		"all": raise_to = l.max_to
	raise_to = clampi(raise_to, l.min_to, l.max_to)
	_render()

# ---------- the end of a hand ----------

func _hand_over() -> void:
	cpu_timer.stop()
	var me := _hero_seat()
	var my_win := 0
	if me >= 0 and info and t.seats[me].hole.size() > 0:
		info.add("Hands played")
		my_win = int(t.seats[me].won)
		if my_win > 0:
			info.add("Hands won")
			info.high("Biggest pot", my_win)
		for r in t.results:
			if int(r.seat) == me and Eval.is_royal(int(r.score)):
				info.add("Royal flushes")
	var shown := false
	for r in t.results:
		shown = shown or bool(r.shown)
	# the biggest winner among the computer characters sometimes gloats
	var top := -1
	var top_won := 0
	for r in t.results:
		if int(t.seats[int(r.seat)].kind) == 0 and int(r.won) > top_won:
			top = int(r.seat)
			top_won = int(r.won)
	if top >= 0 and top_won >= 4 * t.bb and my_win <= 0 and rng.randf() < 0.45:
		_say(top, "win")
	if my_win > 0:
		_sfx("pickup")
	if me >= 0 and int(t.seats[me].won) > 0 and table_screen.visible:
		# a soft glow and a pop on the result line: bigger pots glow more
		PokerFx.win_glow(self, clampf(float(t.seats[me].won) / float(maxi(1, t.bb * 40)), 0.35, 1.0))
		PokerFx.bump(status_label)
	if my_win <= 0 and shown:
		_sfx("card_flip")
	match mode:
		"cash":
			_update_most_chips()
		"tourney", "local":
			_track_eliminations()
			_check_match_over()
		"online":
			_check_match_over()  # changes nothing both phones share
	if _is_online() and net.is_host() and not end_dialog.visible:
		next_timer.start(NEXT_DELAY)
	_save_game()

func _track_eliminations() -> void:
	for i in t.seats.size():
		if int(t.seats[i].stack) <= 0 and not meta.out.has(i):
			meta.out.append(i)
			_say(i, "bust")

## A computer character says one of its lines (shown once in the status).
func _say(seat: int, kind: String) -> void:
	if seat < 0 or seat >= t.seats.size() or int(t.seats[seat].kind) != 0 or _is_online():
		return
	var name := str(t.seats[seat].name)
	var line: String = Characters.line(name, kind)
	if line != "":
		speech = "%s: “%s”" % [name, tr(line)]

func _check_match_over() -> void:
	var left: Array = []
	for i in t.seats.size():
		if int(t.seats[i].stack) > 0:
			left.append(i)
	var me := _hero_seat()
	var msg := ""
	match mode:
		"tourney":
			if left.size() > 1 and (me < 0 or int(t.seats[me].stack) > 0):
				return
			SaveUtil.delete(SAVE_PATH)
			started = false
			if left.size() == 1 and left[0] == me:
				msg = tr("You won the tournament!")
				msg += "  " + _finish_tourney(1)
				_record("win")
			else:
				var place: int = left.size() + 1
				msg = tr("You finished %s of %d.") % [_ordinal(place), int(meta.start)]
				msg += "  " + _finish_tourney(place)
				_record("loss")
			if info:
				msg += "\n" + info.summary(["Wins", "Hands won", "Biggest pot"])
		"local":
			if left.size() > 1:
				return
			SaveUtil.delete(SAVE_PATH)
			started = false
			msg = tr("%s wins the game!") % _name(left[0]) if left.size() == 1 else tr("Game over.")
			if info and not result_recorded:
				result_recorded = true
				info.add("Pass and play games")
				info.celebrate(msg)
		"online":
			if str(meta.get("fmt", "")) == "cash":
				return  # a cash table goes on until people leave
			var people_left := 0
			for i in left:
				if int(t.seats[i].kind) > 0:
					people_left += 1
			if left.size() > 1 and people_left > 0:
				return
			var i_won: bool = left.size() == 1 and left[0] == me
			if _is_table():
				if i_won:
					msg = tr("You win the table!")
				elif left.size() == 1:
					msg = tr("%s wins the table!") % _name(left[0])
				else:
					msg = tr("The computer players outlasted everyone. Game over.")
			else:
				msg = online.result_text(i_won)
			if not result_recorded:
				result_recorded = true
				if info:
					info.result("win" if i_won else "loss", true)
				if _is_table():
					msg += "  " + _table_finish(1 if i_won else left.size() + 1)
			if info:
				msg += "\n" + info.summary(["Online wins", "Online losses"])
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

## The player's tournament is over: the profile keeps the finish (and a Career
## stage's stars). Returns what to add to the end message.
func _finish_tourney(place: int) -> String:
	if result_recorded:
		return ""
	var xp: int = profile.record_tourney(place, int(meta.start), str(t.variant))
	if info and place == 1:
		info.add("Tournaments won")
	var text := tr("+%d XP") % xp
	var id := str(meta.get("career", ""))
	if id != "":
		var st: Dictionary = Career.stage(id)
		var stars: int = Career.stars(id, place == 1, bool(meta.get("aids", false)), int(meta.hands))
		var got: Dictionary = profile.record_career(id, stars, int(st.get("xp", 0)))
		if place == 1:
			text = tr("Stage cleared!") + "  " + "★".repeat(stars) + "☆".repeat(3 - stars)
			if int(got.xp) > 0:
				text += "  " + tr("+%d XP") % int(got.xp)
		else:
			text = tr("Not this time. Try the stage again.") + "  " + text
		if info:
			info.high("Career stages cleared", Career.cleared(profile.d.career))
			info.high("Career stars", Career.total_stars(profile.d.career))
	return text

func _record(outcome: String) -> void:
	if info and not result_recorded:
		result_recorded = true
		info.result(outcome)

## "1st", "2nd", "3rd", "4th"...
func _ordinal(n: int) -> String:
	match n:
		1: return tr("1st")
		2: return tr("2nd")
		3: return tr("3rd")
	return tr("%dth") % n

func _on_next() -> void:
	if t.phase != "done" and t.phase != "idle":
		return
	if _is_online() and not net.is_host():
		return
	if mode == "cash" or mode == "practice":
		var me := _hero_seat()
		if me >= 0 and int(t.seats[me].stack) <= 0:
			_rebuy()
			return
	if end_dialog.visible:
		return
	_deal()

func _on_next_timer() -> void:
	if _is_online() and net.is_host() and t.phase == "done" and not end_dialog.visible:
		_deal()

## Cash: out of chips at the table -- buy back in from your chips.
func _rebuy() -> void:
	var me := _hero_seat()
	if mode == "practice":
		t.seats[me].stack = PRACTICE_STACK
		_deal()
		return
	var s: Array = STAKES[stakes]
	var amount := mini(int(s[2]), chips)
	if amount < int(s[1]) * 10:
		_on_leave()
		return
	chips -= amount
	t.seats[me].stack = amount
	_save_chips()
	_deal()

func _on_leave() -> void:
	if mode == "cash":
		var me := _hero_seat()
		if me >= 0:
			chips += int(t.seats[me].stack)
			t.seats[me].stack = 0
		_save_chips()
		_update_most_chips()
	SaveUtil.delete(SAVE_PATH)
	started = false
	home.go_home()

# ---------- coach ----------

func _toggle_coach() -> void:
	coach_on = not coach_on
	if mode != "practice":
		prefs.coach = coach_on
		_save_chips()
	if coach_on and _hero_can_act():
		_request_coach()
	_render()

## A hand just finished and was written to the history: the profile counts it
## (XP, lifetime numbers) and Poker's own GameInfo counters feed the badges.
func _on_hand_recorded(rec: Dictionary) -> void:
	var out: Dictionary = profile.record_hand(rec)
	if not bool(out.counted):
		return
	if bool(out.level_up):
		note = tr("Level up! You are level %d now: %s.") % [profile.level(), tr(Profile.title_for(profile.level()))]
	if info == null:
		return
	var cat := int(out.cat)
	if cat >= 0 and (bool(out.showdown) or bool(out.won)):
		match cat:
			Eval.STRAIGHT_FLUSH: info.add("Straight flushes")
			Eval.QUADS: info.add("Four of a kind made")
			Eval.FULL_HOUSE: info.add("Full houses made")
	if bool(out.uncontested):
		info.add("Pots won uncontested")
	if bool(out.showdown) and bool(out.won):
		info.add("Showdowns won")
	info.high("Best hand streak", int(profile.d.win_run_best))
	info.high("Poker level", profile.level())
	info.high("Days in a row", int(profile.d.day_run_best))

## The coach or the win chance is on: the hand is marked `aids` in the history.
func _has_aids() -> bool:
	return coach_on or odds_on

func _request_coach() -> void:
	if not _has_aids() or _is_online() or coach_task >= 0 or not _hero_can_act():
		return
	var key := _decision_key()
	if coach_result.get("key", "") == key:
		return
	coach_key = key
	coach_task = WorkerThreadPool.add_task(_coach_think.bind(t.to_dict(), rng.randi(), key))

func _coach_think(snapshot: Dictionary, seed: int, key: String) -> void:
	var r := AI.advise(snapshot, seed)
	r["key"] = key
	coach_result = r

## A word from the coach when your move went against the numbers.
func _coach_feedback(action: String) -> void:
	if not coach_on or coach_result.get("key", "") != _decision_key():
		return
	var eq: float = coach_result.eq
	var need: float = coach_result.need
	var advice: String = coach_result.advice
	if action == "fold" and need > 0.0 and eq >= need + 0.08:
		coach_note = tr("Coach: that fold gave up about %d%% when you only needed %d%%.") % [roundi(eq * 100), roundi(need * 100)]
	elif action == "call" and need > 0.0 and eq < need - 0.08:
		coach_note = tr("Coach: that call needed %d%%; you had about %d%%.") % [roundi(need * 100), roundi(eq * 100)]
	elif (action == "raise" and (advice == "Raise" or advice == "Bet")) or (action == advice.to_lower()):
		coach_note = tr("Coach: 👍 good play.")
		if info:
			info.add("Coach-approved plays")
	else:
		coach_note = ""

# ---------- drawing the screen ----------

## "Win ≈ 36%" under your cards when the Options switch is on and it is your move.
func _win_text() -> String:
	if not odds_on or _is_online() or t.seats.is_empty() or t.phase != "bet" or not _hero_can_act():
		return ""
	if coach_result.get("key", "") != _decision_key():
		return ""
	return tr("Win ≈ %d%%") % roundi(float(coach_result.eq) * 100)

# ---------- Options (the game's own section in ⚙ Options) ----------

func _add_game_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Cards"))
	body.add_child(home.choice_row(["Classic colours", "Four colours"], 1 if prefs.four_color else 0, _on_four_color))
	body.add_child(HomeKit.label(tr("Four colours: clubs green and diamonds blue, so no suit looks like another."), 22, HomeKit.DIM, true))
	body.add_child(home.section("Chips"))
	body.add_child(home.choice_row(["Piles", "Numbers only"], 0 if prefs.piles else 1, _on_piles))
	body.add_child(home.section("Win chance"))
	body.add_child(home.choice_row(["Off", "On"], 1 if prefs.odds else 0, _on_odds))
	body.add_child(HomeKit.label(tr("Shows your chance to win under your cards on your turn. It counts as help: those hands are marked in your history."), 22, HomeKit.DIM, true))
	body.add_child(home.section("Emotes"))
	body.add_child(home.choice_row(["On", "Off"], 0 if prefs.emotes else 1, _on_emotes))
	body.add_child(HomeKit.label(tr("Online: the 💬 button sends a preset emote to the table. Off hides them on this phone."), 22, HomeKit.DIM, true))

func _on_four_color(i: int) -> void:
	prefs.four_color = i == 1
	Cards.four_color = prefs.four_color
	_save_chips()
	_redraw_cards()

func _on_emotes(i: int) -> void:
	prefs.emotes = i == 0
	_save_chips()
	if not prefs.emotes:
		view.bubbles = {}
	if started or _is_online():
		_render()

func _on_piles(i: int) -> void:
	prefs.piles = i == 0
	_save_chips()
	if started:
		_render()

func _on_odds(i: int) -> void:
	prefs.odds = i == 1
	odds_on = prefs.odds
	_save_chips()
	if started and not t.seats.is_empty():
		_request_coach()
		_render()

func _name(i: int) -> String:
	var n: String = str(t.seats[i].name)
	return n if n != "" else tr("You")

func _render() -> void:
	if not is_instance_valid(view):
		return
	view.t = t
	view.viewer = viewer
	view.discards = discards
	view.show_styles = coach_on and not _is_online()
	view.piles = bool(prefs.piles)
	view.win_text = _win_text()
	view.hide_viewer = cover.visible
	view.you_text = "You"
	coach_btn.button_pressed = coach_on
	coach_btn.visible = not _is_online()
	emote_btn.visible = _is_online() and bool(prefs.emotes)
	view.away = []
	if _is_table():
		for i in t.seats.size():
			if int(t.seats[i].kind) > 0 and not table_net.here(int(t.seats[i].kind)):
				view.away.append(i)
	if t.seats.is_empty():
		title_label.text = tr(TITLE_FOR_HOME)
		info_label.text = ""
		status_label.text = tr("Waiting for the host to deal...") if _is_online() else ""
		for b in [fold_btn, call_btn, raise_btn, leave_btn, next_btn]:
			b.visible = false
		size_row.visible = false
		coach_panel.visible = false
		view.queue_redraw()
		return
	title_label.text = "%s · %s" % [tr(t.rules().short_title()), tr(LIMIT_NAMES[t.limit])]
	info_label.text = _info_text()
	status_label.text = _status_text()
	_render_buttons()
	_render_coach()
	view.queue_redraw()

func _info_text() -> String:
	var blinds := tr("Blinds %s/%s") % [View._chips(t.sb), View._chips(t.bb)]
	if not t.rules().has_blinds():
		blinds = tr("Ante %s · bring-in %s · bets %s/%s") % [t.stud_ante(), t.stud_bring_in(), View._chips(t.bb), View._chips(t.bb * 2)]
	var parts: Array = [blinds]
	match mode:
		"cash":
			parts.append(tr("Your chips: %s") % View._chips(chips))
		"online" when str(meta.get("fmt", "")) == "cash":
			var me := _hero_seat()
			parts.append(tr("Cash table"))
			if me >= 0 and me < meta.buys.size() and int(meta.buys[me]) > 0:
				parts.append(tr("Rebuys: %d") % int(meta.buys[me]))
		"tourney", "local", "online":
			var per: int = _hpl()
			var into: int = (int(meta.hands) - 1) % per
			parts.append(tr("Level %d · up in %d") % [int(meta.level) + 1, per - into])
			var alive := 0
			for s in t.seats:
				if int(s.stack) > 0:
					alive += 1
			parts.append(tr("%d of %d left") % [alive, int(meta.start)])
			if str(meta.get("career", "")) != "":
				parts.push_front(tr(str(Career.stage(str(meta.career)).get("title", "Career"))))
		"practice":
			parts.append(tr("Practice chips"))
	var left := _turn_left()
	if left >= 0:
		parts.append("⏱ %d" % left)
	return "  ·  ".join(parts)

func _event_text() -> String:
	var e: Dictionary = t.last_event
	if e.is_empty() or int(e.get("seat", -1)) < 0 or int(e.seat) >= t.seats.size():
		return ""
	var who := _name(int(e.seat))
	var amt := View._chips(int(e.get("amount", 0)))
	var s: Dictionary = t.seats[int(e.seat)]
	match str(s.act):
		"Fold": return tr("%s folds.") % who
		"Check": return tr("%s checks.") % who
		"Call": return tr("%s calls %s.") % [who, amt]
		"Bet": return tr("%s bets %s.") % [who, amt]
		"Raise": return tr("%s raises to %s.") % [who, amt]
		"Complete": return tr("%s completes to %s.") % [who, amt]
		"All in": return tr("%s is all in for %s!") % [who, amt]
		"Draw": return tr("%s draws %d.") % [who, int(e.amount)]
		"Discard": return tr("%s throws a card away.") % who
		"Stand pat": return tr("%s stands pat.") % who
	return ""

func _status_text() -> String:
	var lines: Array = []
	if note != "":
		lines.append(note)
		note = ""
	if speech != "":
		lines.append(speech)
		speech = ""
	if t.phase == "done":
		for r in t.results:
			if int(r.won) <= 0:
				continue
			var mine: bool = str(t.seats[int(r.seat)].name) == "" or (_is_online() and int(r.seat) == _hero_seat())
			var amount := View._chips(int(r.won))
			if View.result_text(r) != "":
				lines.append(tr("You win %s with %s.") % [amount, View.result_text(r)] if mine
					else tr("%s wins %s with %s.") % [_name(int(r.seat)), amount, View.result_text(r)])
			else:
				lines.append(tr("You win %s.") % amount if mine else tr("%s wins %s.") % [_name(int(r.seat)), amount])
		var me := _hero_seat()
		if (mode == "cash" or mode == "practice") and me >= 0 and int(t.seats[me].stack) <= 0:
			lines.append(tr("You're out of chips at this table."))
		elif _is_online() and not net.is_host() and not end_dialog.visible:
			lines.append(tr("Next hand in a moment..."))
		return "\n".join(lines.slice(0, 3))
	if t.phase == "idle":
		return "\n".join(lines)
	var ev := _event_text()
	if ev != "":
		lines.append(ev)
	if _is_table() and not table_net.host_here():
		lines.append(tr("%s (the host) is away — waiting...") % table_net.name_of(1))
	elif _is_online() and not _is_table() and not online.opponent_here:
		lines.append(tr("%s disconnected — waiting...") % online.opponent_name())
	elif _hero_can_act():
		var l: Dictionary = t.legal()
		if t.phase == "draw":
			lines.append(tr(t.rules().discard_prompt()))
		elif int(l.to_call) > 0:
			lines.append(tr("Your turn: %s to call.") % View._chips(int(l.to_call)))
		elif t.current_bet > 0:
			lines.append(tr("Your turn: check or raise."))
		else:
			lines.append(tr("Your turn: check or bet."))
	elif t.to_act >= 0:
		lines.append(tr("%s's turn.") % _name(t.to_act))
	return "\n".join(lines.slice(maxi(0, lines.size() - 2)))

func _render_buttons() -> void:
	call_btn.disabled = false
	for b in [fold_btn, call_btn, raise_btn, leave_btn, next_btn]:
		b.visible = false
	size_row.visible = false
	if t.phase == "done" or t.phase == "idle":
		if end_dialog.visible:
			return
		var host_or_local: bool = not _is_online() or net.is_host()
		next_btn.visible = host_or_local and t.phase == "done"
		var me := _hero_seat()
		var busted: bool = me >= 0 and int(t.seats[me].stack) <= 0
		if (mode == "cash" or mode == "practice") and busted:
			var s: Array = STAKES[stakes]
			var amount := PRACTICE_STACK if mode == "practice" else mini(int(s[2]), chips)
			next_btn.text = tr("Rebuy %s") % View._chips(amount)
			next_btn.visible = mode == "practice" or amount >= int(s[1]) * 10
		else:
			next_btn.text = tr("Next hand ▶")
		leave_btn.visible = mode == "cash"
		return
	if not _hero_can_act():
		return
	var l: Dictionary = t.legal()
	if t.phase == "draw":
		call_btn.visible = true
		if t.rules().discard_kind() == "drop":
			call_btn.text = tr("Discard") if not discards.is_empty() else tr("Pick a card to discard")
			call_btn.disabled = discards.is_empty()
		else:
			call_btn.text = tr("Stand pat") if discards.is_empty() else tr("Swap %d") % discards.size()
			call_btn.disabled = false
		return
	fold_btn.visible = not l.can_check
	call_btn.visible = true
	var me_stack: int = t.seats[t.to_act].stack
	if l.can_check:
		call_btn.text = tr(View.CHECK)
	elif int(l.to_call) >= me_stack:
		call_btn.text = tr("All in %s") % View._chips(int(l.to_call))
	else:
		call_btn.text = tr("Call %s") % View._chips(int(l.to_call))
	if l.can_raise:
		raise_btn.visible = true
		raise_to = clampi(raise_to, l.min_to, l.max_to)
		if raise_to >= int(l.all_in_to):
			raise_btn.text = tr("All in %s") % View._chips(raise_to)
		elif t.current_bet == 0:
			raise_btn.text = tr("Bet %s") % View._chips(raise_to)
		else:
			raise_btn.text = tr("Raise to %s") % View._chips(raise_to)
		size_row.visible = t.limit != "fl" and int(l.max_to) > int(l.min_to)
		if size_row.visible:
			(size_row.get_child(4) as Button).text = tr("All in") if t.limit == "nl" else tr("Max")

func _render_coach() -> void:
	coach_panel.visible = coach_on and not _is_online() and t.phase != "idle"
	if not coach_panel.visible:
		return
	var lines: Array = []
	if _hero_can_act():
		if coach_result.get("key", "") == _decision_key():
			var c: Dictionary = coach_result
			if t.phase == "draw":
				lines.append("🎓 " + str(c.hand))
				lines.append(str(c.why))
			else:
				var head := "🎓 %s · %s" % [str(c.hand), tr("Win ≈ %d%%") % roundi(float(c.eq) * 100)]
				if float(c.need) > 0.0:
					head += " · " + tr("Need %d%%") % roundi(float(c.need) * 100)
				if int(c.outs) > 0:
					head += " · " + tr("Outs %d") % int(c.outs)
				if str(c.tier) != "":
					head += " · " + tr(str(c.tier))
				lines.append(head)
				var adv := str(c.advice)
				lines.append(tr("Coach says: %s.") % tr(View.CHECK if adv == "Check" else adv) + " " + str(c.why))
		else:
			lines.append("🎓 " + tr("The coach is thinking..."))
	elif coach_note != "":
		lines.append(coach_note)
	else:
		lines.append("🎓 " + tr("The coach will help on your turn."))
	coach_label.text = "\n".join(lines)

# ---------- pass and play ----------

func _show_cover(seat: int) -> void:
	cover_seat = seat
	cover_label.text = tr("Pass the phone to %s") % _name(seat)
	cover.visible = true
	view.hide_viewer = true
	_save_game()

func _on_cover_ready() -> void:
	cover.visible = false
	viewer = cover_seat if cover_seat >= 0 else viewer
	discards = []
	coach_result = {}
	if _hero_can_act():
		_reset_raise()
		_request_coach()
	_render()

# ---------- online: heads-up (OnlineMatch) and friends tables (OnlineTable) ----------

func _online_state() -> Dictionary:
	return {"t": t.to_dict(), "meta": meta}

func _on_online_started(p_my_player: int) -> void:
	net = online
	_enter_online(p_my_player)
	if online.is_host():
		_new_online_match()
	else:
		_wait_for_deal()

func _on_table_started(p_my_player: int) -> void:
	net = table_net
	_enter_online(p_my_player)
	if table_net.is_host() and not table_net.adopting:
		_new_friends_table()
	else:
		_wait_for_deal()  # a guest, or a host back after a drop-out: the others send the game

func _enter_online(p_my_player: int) -> void:
	my_player = p_my_player
	mode = "online"
	started = false
	_close_sheet()
	home.hide_home()
	_show_screen("table")
	end_dialog.visible = false
	result_recorded = false
	handled_hand = -1
	coach_on = false
	turn_key = ""
	view.bubbles = {}
	tick_timer.stop()
	if net == table_net:
		tick_timer.start()

## An empty table until the host's state arrives.
func _wait_for_deal() -> void:
	history.abandon()
	t = Table.new()
	viewer = 0
	_render()

## Host: a fresh heads-up match (the guest gets it with the first deal).
func _new_online_match() -> void:
	_new_table([Table.new_seat(online.my_name(), MATCH_STACK, 1), Table.new_seat(online.opponent_name(), MATCH_STACK, 2)],
		BLIND_LEVELS[0][0], BLIND_LEVELS[0][1])
	viewer = 0
	_deal()
	online.push_state()

## Host: a fresh friends table: the people from the lobby (seat kind = their
## player number), computer players in the empty seats when the host asked
## for them, everyone in a random order.
func _new_friends_table() -> void:
	var cfg: Dictionary = friends if not friends.is_empty() else _friends_cfg()
	var stack: int = STACKS[int(cfg.stack)]
	var seat_list: Array = []
	var taken := {}
	var people: Array = table_net.players()
	for p in people:
		seat_list.append(Table.new_seat(str(p.name), stack, int(p.n)))
		taken[str(p.name)] = true
	if bool(cfg.fill):
		var names: Array = AI.NAMES.filter(func(n): return not taken.has(n))
		names.shuffle()
		while seat_list.size() < int(cfg.seats) and not names.is_empty():
			seat_list.append(_cpu_seat(str(names.pop_back()), stack))
	seat_list.shuffle()
	_new_table(seat_list, BLIND_LEVELS[0][0], BLIND_LEVELS[0][1], str(cfg.variant), str(cfg.limit))
	coach_on = false
	ai_level = int(cfg.level)
	meta.fmt = str(cfg.fmt)
	meta.stack = stack
	meta.hpl = SPEEDS[int(cfg.speed)]
	meta.turn = int(TURN_TIMES[int(cfg.turn)])
	meta.people = people.size()
	meta.buys = []
	for s in seat_list:
		meta.buys.append(0)
	_find_viewer()
	_deal()
	table_net.push_state()

## The host's choices on the Friends table sheet.
func _friends_cfg() -> Dictionary:
	return {"fmt": "cash" if int(prefs.ofmt) == 1 else "tourney", "seats": int(prefs.oseats), "fill": bool(prefs.ofill),
		"stack": int(prefs.ostack), "speed": int(prefs.ospeed), "turn": int(prefs.oturn), "level": int(prefs.level),
		"variant": str(prefs.variant), "limit": _limit_for(str(prefs.variant))}

## One line for the lobby: what the host is opening.
func _friends_note(cfg: Dictionary) -> String:
	var parts: Array = [tr(Table.rules_for(str(cfg.variant)).short_title()), tr(LIMIT_NAMES[str(cfg.limit)]),
		tr(TABLE_FORMATS[1 if str(cfg.fmt) == "cash" else 0]), tr("%d seats") % int(cfg.seats)]
	if bool(cfg.fill):
		parts.append(tr("computer players fill the rest"))
	if int(TURN_TIMES[int(cfg.turn)]) > 0:
		parts.append(tr("⏱ %d s a turn") % int(TURN_TIMES[int(cfg.turn)]))
	return " · ".join(parts)

func _find_viewer() -> void:
	viewer = 0
	for i in t.seats.size():
		if int(t.seats[i].kind) == my_player:
			viewer = i

func _adopt(st: Dictionary) -> void:
	if not st.has("t"):
		return
	var before_hand: int = t.hand_no
	t.from_dict(st.t)
	meta = _whole_numbers(st.get("meta", {}))
	for k in ["hands", "level", "start"]:
		meta[k] = int(meta.get(k, 0))
	if typeof(meta.get("out")) != TYPE_ARRAY:
		meta.out = []
	if t.hand_no < before_hand:
		handled_hand = -1  # a new match
	_find_viewer()
	if t.phase != "done":
		end_dialog.visible = false
	_after_change()

## A received state has floats where ours has ints (JSON): back to ints, so the
## states compare equal and `out.has(seat)` works.
static func _whole_numbers(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if float(v) == floorf(v) else v
		TYPE_ARRAY:
			var a: Array = []
			for x in v:
				a.append(_whole_numbers(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _whole_numbers(v[k])
			return d
	return v

func _on_remote_move(p: Dictionary) -> void:
	if p.has("emote"):
		_show_emote(int(p.get("seat", -1)), int(p.emote))
	if typeof(p.get("state")) == TYPE_DICTIONARY:
		_adopt(p.state)

func _on_remote_state(st: Dictionary) -> void:
	_adopt(st)

func _on_remote_event(event: String, _from: int, p: Dictionary) -> void:
	if event == "emote":
		_show_emote(int(p.get("seat", -1)), int(p.get("i", -1)))

func _on_remote_new_game() -> void:
	end_dialog.visible = false
	result_recorded = false
	if net.is_host():
		_new_net_game()
	else:
		history.abandon()
		t = Table.new()
		handled_hand = -1
		_render()

func _new_net_game() -> void:
	if net == table_net:
		_new_friends_table()
	else:
		_new_online_match()

func _send(payload: Dictionary) -> void:
	if _is_online():
		net.send_move(payload)

## "Play again" for online: the host deals the new match.
func _start_new_game() -> void:
	if not _is_online():
		_restart()
		return
	end_dialog.visible = false
	result_recorded = false
	net.new_game()
	if net.is_host():
		_new_net_game()
	else:
		history.abandon()
		t = Table.new()
		handled_hand = -1
		_render()

# ---------- friends table: setup ----------

func _ask_friends() -> void:
	_close_sheet()
	_open_sheet(tr("🃏 Friends table"), _friends_rows, "Host this table", _host_friends)

func _friends_rows(box: VBoxContainer) -> void:
	var join := HomeKit.neon_button(tr("🔑 Join a friend's table"), HomeKit.CYAN, 26, 70)
	HomeKit.bare_button(join, HomeKit.CYAN)
	join.pressed.connect(_join_friends)
	box.add_child(join)
	box.add_child(HomeKit.label(tr("Or host one: pick the table, then share its code. Everyone plays on their own phone."), 22, HomeKit.DIM, true, true))
	box.add_child(home.section("Format"))
	box.add_child(home.choice_row(TABLE_FORMATS, int(prefs.ofmt), _set_ofmt))
	var about := "Tournament: everyone starts equal, the blinds go up, the last one with chips wins."
	if int(prefs.ofmt) == 1:
		about = "Cash: the blinds stay put and a player who runs out buys back in. Table chips only: your own chips stay where they are."
	box.add_child(HomeKit.label(tr(about), 22, HomeKit.DIM, true, true))
	box.add_child(home.section("Seats"))
	box.add_child(home.choice_row(["2", "3", "4", "5", "6"], int(prefs.oseats) - 2, _set_pref.bind("oseats", 2)))
	box.add_child(home.section("Empty seats"))
	box.add_child(home.choice_row(["Computer players", "Leave empty"], 0 if prefs.ofill else 1, _set_ofill))
	box.add_child(home.section("Starting chips"))
	box.add_child(home.choice_row(["1,000", "1,500", "3,000"], int(prefs.ostack), _set_pref.bind("ostack", 0), HomeKit.GOLD))
	if int(prefs.ofmt) == 0:
		box.add_child(home.section("Blinds go up"))
		box.add_child(home.choice_row(_speed_names(), int(prefs.ospeed), _set_pref.bind("ospeed", 0), HomeKit.GOLD))
	box.add_child(home.section("Turn timer"))
	box.add_child(home.choice_row(["Off", "30 s", "60 s"], int(prefs.oturn), _set_pref.bind("oturn", 0)))
	box.add_child(HomeKit.label(tr("When time runs out, or a player drops out, they check if they can, or else fold."), 22, HomeKit.DIM, true, true))
	if prefs.ofill:
		box.add_child(home.section("Computer level"))
		box.add_child(home.choice_row(LEVEL_NAMES, int(prefs.level), _set_pref.bind("level", 0), HomeKit.MAGENTA))

func _set_ofmt(i: int) -> void:
	prefs.ofmt = i
	_save_chips()
	_ask_friends()

func _set_ofill(i: int) -> void:
	prefs.ofill = i == 0
	_save_chips()
	_ask_friends()

func _host_friends() -> void:
	friends = _friends_cfg()
	_close_sheet()
	table_net.host_table(int(friends.seats), _friends_note(friends))

func _join_friends() -> void:
	_close_sheet()
	table_net.open_lobby()

func _on_table_lobby_shown() -> void:
	if table_net.lobby.visible:
		home.hide_home()

func _on_table_lobby_cancelled() -> void:
	if not _is_online():
		home.show_home()

# ---------- friends table: turns, people coming and going ----------

## Someone came, went or dropped out: re-check the turn timer, redraw.
func _on_net_status() -> void:
	turn_key = ""
	_arm_turn_timer()
	_render()

## Host: a person's turn ends by itself when their time runs out, and soon
## after they drop out (they check if they can, or else fold).
func _arm_turn_timer() -> void:
	if not _is_table() or not net.is_host() or t.phase not in ["bet", "draw"] or t.to_act < 0 or end_dialog.visible:
		turn_timer.stop()
		turn_key = ""
		return
	var k: int = int(t.seats[t.to_act].kind)
	if k <= 0:
		turn_timer.stop()
		turn_key = ""
		return
	var away: bool = not table_net.here(k)
	var key := _decision_key() + ("|away" if away else "")
	if key == turn_key:
		return
	turn_key = key
	var secs: float = away_sec if away else float(meta.get("turn", 0))
	if secs <= 0.0:
		turn_timer.stop()
		return
	turn_timer.start(secs if away else secs + 1.0)  # a second's grace for the network

func _on_turn_timer() -> void:
	if not _is_table() or not net.is_host() or t.phase not in ["bet", "draw"] or t.to_act < 0:
		return
	if turn_key.trim_suffix("|away") != _decision_key() or int(t.seats[t.to_act].kind) <= 0:
		return
	var s: Dictionary = t.seats[t.to_act]
	if t.phase == "draw":
		t.draw(t.rules().auto_discard(s.hole, t.board))
	elif not t.act("check"):
		t.act("fold")
	_action_sfx()
	turn_key = ""
	_send({"auto": 1})
	_after_change()

## Seconds left for the person to act (the countdown in the top line), or -1.
func _turn_left() -> int:
	var secs: int = int(meta.get("turn", 0))
	if not _is_table() or secs <= 0 or t.phase not in ["bet", "draw"] or t.to_act < 0 or int(t.seats[t.to_act].kind) <= 0:
		return -1
	var key := _decision_key()
	if key != turn_seen_key:
		turn_seen_key = key
		turn_seen_ms = Time.get_ticks_msec()
	return maxi(0, secs - (Time.get_ticks_msec() - turn_seen_ms) / 1000)

func _on_tick() -> void:
	if _is_table() and table_screen.visible and info_label:
		info_label.text = _info_text()

## Busted at a friends tournament while others play on: the finish counts now.
func _check_my_bust() -> void:
	if not _is_table() or result_recorded or str(meta.get("fmt", "")) == "cash":
		return
	var me := _hero_seat()
	var out: Array = meta.get("out", [])
	if me < 0 or not out.has(me):
		return
	var alive := 0
	for s in t.seats:
		if int(s.stack) > 0:
			alive += 1
	if alive <= 1:
		return  # the end screen tells it
	result_recorded = true
	var place: int = int(meta.start) - out.find(me)
	if info:
		info.result("loss", true)
	note = tr("You finished %s of %d. Watch the rest, or leave with 🏠 Home.") % [_ordinal(place), int(meta.start)] + "  " + _table_finish(place)

## A friends tournament is over for this player: XP and the table counters.
func _table_finish(place: int) -> String:
	var xp: int = profile.record_tourney(place, int(meta.start), str(t.variant))
	if info:
		info.add("Friends tables played")
		if place == 1:
			info.add("Friends tables won")
	return tr("+%d XP") % xp

# ---------- emotes ----------

func _toggle_emotes() -> void:
	if emote_panel != null:
		_close_emotes()
		return
	var layer := ColorRect.new()
	layer.color = Color(0, 0, 0, 0.35)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.gui_input.connect(_on_emote_layer_input)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_style())
	center.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel.add_child(grid)
	for i in EMOTES.size():
		var e: String = EMOTES[i]
		var b := HomeKit.neon_button(tr(e), HomeKit.PURPLE, 36 if e.length() <= 2 else 20, 76)
		HomeKit.bare_button(b, HomeKit.PURPLE)
		b.custom_minimum_size.x = 128
		b.pressed.connect(_send_emote.bind(i))
		grid.add_child(b)
	emote_panel = layer

func _on_emote_layer_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		_close_emotes()

func _close_emotes() -> void:
	if emote_panel != null:
		emote_panel.queue_free()
		emote_panel = null

func _send_emote(i: int) -> void:
	_close_emotes()
	var now := Time.get_ticks_msec()
	if not _is_online() or now - last_emote_ms < EMOTE_GAP_MS:
		return
	last_emote_ms = now
	_show_emote(viewer, i)
	if _is_table():
		table_net.send_event("emote", {"seat": viewer, "i": i})
	else:
		online.send_move({"emote": i, "seat": viewer})  # heads-up rides on a move: works on every app

func _show_emote(seat: int, i: int) -> void:
	if not bool(prefs.emotes) or i < 0 or i >= EMOTES.size() or seat < 0 or seat >= t.seats.size():
		return
	view.show_bubble(seat, tr(EMOTES[i]))
	if seat != viewer:
		_sfx("toggle")

# ---------- Video Poker ----------

func _start_vp() -> void:
	mode = "vp"
	started = true
	_daily_chips()
	_show_screen("vp")
	var saved = SaveUtil.read(VP_SAVE_PATH)
	machine.open(chips, saved if saved != null else {})
	if note != "":
		machine.result_label.text = note
		note = ""
	elif _is_broke():
		machine.result_label.text = _broke_text()

func _on_machine_chips(c: int) -> void:
	chips = c
	_save_chips()
	if info:
		info.high("Most chips", DailyChips.fair(purse, chips + _saved_table_chips()))
	SaveUtil.write(VP_SAVE_PATH, machine.state())

func _on_machine_hand(win: int, hand_name: String) -> void:
	if info:
		info.add("Video poker hands")
		if win > 0:
			info.high("Biggest machine win", win)
		if hand_name == "Royal Flush":
			info.add("Royal flushes")
	SaveUtil.write(VP_SAVE_PATH, machine.state())
	if chips < machine.engine.coin and _daily_chips():
		machine.open(chips, machine.state())
		machine.result_label.text = note
		note = ""
	elif _is_broke():
		machine.result_label.text = _broke_text()

# ---------- Training ----------

func _open_training() -> void:
	mode = "training"
	_show_screen("training")
	training.show_menu()

func _open_stats() -> void:
	mode = "stats"
	home.hide_home()
	_show_screen("stats")
	stats_screen.open(profile, menu_variant)

func _leave_stats() -> void:
	mode = ""
	_back_to_menu()

func _leave_training() -> void:
	mode = ""
	_show_screen("")
	home.show_home()

# ---------- pause / save / resume ----------

func _on_pause() -> void:
	_close_emotes()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Pause menu "Restart" and the end screen's "Play again".
func _restart() -> void:
	end_dialog.visible = false
	match mode:
		"cash":
			var me := _hero_seat()
			if me >= 0 and t.phase in ["done", "idle"]:
				chips += int(t.seats[me].stack)
				t.seats[me].stack = 0
				_save_chips()
			SaveUtil.delete(SAVE_PATH)
			_sit_cash()
		"tourney":
			if str(meta.get("career", "")) != "":
				_start_career(str(meta.career))
			else:
				_start_tourney()
		"local":
			_start_local()
		"practice":
			_start_practice()
		"online":
			_start_new_game()

func _save_game() -> void:
	if mode == "vp":
		SaveUtil.write(VP_SAVE_PATH, machine.state())
		return
	if not started or mode not in ["cash", "tourney", "local"] or end_dialog.visible:
		return
	if t.seats.is_empty() or t.phase == "idle":
		return
	SaveUtil.write(SAVE_PATH, {"v": 2, "mode": mode, "t": t.to_dict(), "meta": meta, "viewer": viewer,
		"level": ai_level, "stakes": stakes, "buyin": buyin, "handled": handled_hand, "hist": history.current()})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var td: Dictionary = d.get("t", {})
	var names := {"cash": "Cash game", "tourney": "Tournament", "local": "Pass and play"}
	var career_stage: Dictionary = Career.stage(str(d.get("meta", {}).get("career", "")))
	var what: String = tr(str(career_stage.title)) if not career_stage.is_empty() else tr(names.get(str(d.get("mode", "")), "Poker"))
	return "%s · %s" % [what, tr(Table.rules_for(str(td.get("variant", "holdem"))).short_title())]

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or not d.has("t"):
		home.show_home()
		return
	mode = str(d.get("mode", "cash"))
	t = Table.new()
	t.from_dict(d.t)
	history.restore(d.get("hist"))  # the hand in progress, so it carries on (absent in older saves)
	var m: Dictionary = d.get("meta", {})
	meta = {"hands": int(m.get("hands", 0)), "level": int(m.get("level", 0)), "out": [], "start": int(m.get("start", t.seats.size()))}
	for k in ["hpl", "format"]:
		if m.has(k):
			meta[k] = int(m[k])
	if str(m.get("career", "")) != "":
		meta.career = str(m.career)
		meta.aids = bool(m.get("aids", false))
	for v in m.get("out", []):
		meta.out.append(int(v))
	viewer = int(d.get("viewer", 0))
	ai_level = clampi(int(d.get("level", 1)), 0, 2)
	stakes = clampi(int(d.get("stakes", 0)), 0, STAKES.size() - 1)
	buyin = int(d.get("buyin", 0))
	handled_hand = int(d.get("handled", -1))
	result_recorded = false
	discards = []
	coach_result = {}
	started = true
	end_dialog.visible = false
	cover.visible = false
	_show_screen("table")
	if t.phase == "idle":
		_deal()
		return
	_after_change()

# ---------- sounds ----------

func _action_sfx() -> void:
	var a := str(t.last_event.get("action", ""))
	if a == "check":
		_sfx("tap")
	elif a == "fold":
		_sfx("card_place")
	else:
		_chips_sfx()

## Chips on the felt: the shared library's recorded chip sounds.
func _chips_sfx() -> void:
	SoundLib.play(self, "casino/chips_stack" if rng.randf() < 0.5 else "casino/chip_lay", -2.0)

func _sfx(sound: String) -> void:
	match sound:
		"card_deal": SoundLib.play(self, "casino/card_slide")
		"card_place": SoundLib.play(self, "casino/card_place")
		"card_shuffle": SoundLib.play(self, "casino/card_shuffle", -4.0)
		"card_flip": SoundLib.play(self, "casino/card_shove", -2.0)
		_:
			var s = get_node_or_null("/root/Sfx")
			if s:
				s.play(sound)
