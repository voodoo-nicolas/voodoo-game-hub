extends Node

## Autoload `Settings`: the app-wide options from the hub's ⚙ Options screen,
## saved in `user://settings.json` and applied the moment they change.
##
## - text_size: scales EVERYTHING drawn (text, buttons, boards) through the
##   root window's content_scale_factor -- one setting that reaches every
##   game, including packs that predate it, with no game code involved.
##   Many games have fixed-size parts (keyboards, card rows) laid out for the
##   720-wide design, so each new screen is measured (`_fit_scene`) and the
##   scale backed off just enough for its layout to fit -- never below 1.0,
##   the original look. A game that fits gets the full size.
## - theme: "dark" / "light" for the hub and Options screen (`palette()`).
##   Games keep their own colors.
## - sound: "Mute all" -- mutes the Master bus, so every sound obeys it.
## - volume: overall loudness 0..100 (the Master bus volume).
## - sound groups (SOUND_GROUPS): each kind of sound has its own on/off and
##   volume 0..100 -- `group_on(id)`, `group_volume(id)`; Sfx asks
##   `group_db(id)` before playing (null = that group is off).
## - vibrate: `buzz()` -- every button press gives a short tick (hooked up
##   here, app-wide), and GameInfo buzzes on wins and losses.
## - keep_awake: stops the screen dimming/locking while the app is open.
## - intro_video: the short Viral brand video when a game is opened (intro_video.gd); default on.
## - invites (since v0.25): when friends' game invites pop up -- INVITE_MODES
##   "all", "hub" (not while playing a game) or "off". Social asks
##   `invites_allowed()`.
## Skull mode (Voodoo) keeps its own file -- see voodoo.gd.
##
## Also app-wide, with no game code:
## - Safe area: every screen's root Control is inset from the phone's camera
##   cutout (`_apply_safe_area`), so titles aren't hidden under it.
## - Resume: when the app goes to the background inside a game, that game is
##   remembered in `user://resume.json`; if Android then kills the app, the
##   hub reopens the game on the next launch (`take_resume_scene`). Games
##   that save their state (`_save_game`) pick up where they were.
##
## Games must not reference `Settings` directly (packs also run on apps
## without it): `var s = get_node_or_null("/root/Settings")`, then `if s:`.

const PATH := "user://settings.json"
const HubData = preload("res://scripts/common/hub_data.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const WEB := preload("res://scripts/common/web.gd")

## content_scale_factor per text size. 1.0 is the original look; players
## worldwide found it too small, so new installs start at Large.
const TEXT_SCALES := [1.0, 1.2, 1.4]
const TEXT_SIZE_NAMES := ["Normal", "Large", "Extra large"]
const DEFAULT_TEXT_SIZE := 1

const DEFAULT_VOLUME := 80
## The kinds of sound players can turn on/off and set the volume of, each
## [id, title, hint]. Which sound is in which group is Sfx.GROUP_OF.
const SOUND_GROUPS := [
	["taps", "👆 Taps & keys", "Button taps and keyboard clicks."],
	["game", "🎲 Game sounds", "Cards, dice, pieces, arcade action."],
	["results", "🏆 Wins & losses", "The fanfare at the end of a game."],
	["alerts", "🔔 Notifications", "Your-turn chimes and warning buzzes."],
	["music", "🎵 Music", "Background music in games."],
]

## Friend invite pop-ups (Minigame standard: "block notifications").
const INVITE_MODES := ["all", "hub", "off"]
const INVITE_MODE_NAMES := ["Always", "Not during games", "Off"]

const TAP_BUZZ_MS := 12
const RESULT_BUZZ_MS := 70

const RESUME_PATH := "user://resume.json"
## A game left in the background longer than this opens on the hub instead.
const RESUME_MAX_AGE_SEC := 12 * 3600
const GAMES_DIR := "res://scenes/games/"
## Space kept clear at the top of portrait screens on phones that report no
## cutout, so a title never sits flush against the camera / status area.
const MIN_TOP_INSET := 24.0

signal changed

## Set once the hub has had its chance to reopen a game after a restart.
var resume_checked: bool = false

var text_size: int = DEFAULT_TEXT_SIZE
var theme: String = "dark"
var sound: bool = true
var volume: int = DEFAULT_VOLUME
## group id -> {"on": bool, "vol": int}; filled from SOUND_GROUPS by _load().
var sound_groups: Dictionary = {}
var vibrate: bool = true
var keep_awake: bool = false
var intro_video: bool = true
## Hub transitions (slides, fades) are skipped when on; Options > Vibration & screen.
var reduce_motion: bool = false
## Game Browser look: "strip" (category bar + sliding tiles, the default) or "grid"
## (every game in a grid, divided by category). The old accordion list is retired.
## "lite" (Superlite, owner 2026-11-13): the grid look with no image files at all,
## only art drawn in code -- for old phones and slow connections.
var hub_layout: String = "strip"
var invites: String = "all"
## Layout D's side rail (owner 2026-11-21): false = hides after 15 s idle, comes back with a
## swipe from the left edge (the default since 0.43.1); true = always shown (the 0.43.0 menu).
var rail_fixed: bool = false
## Menu decoration (embers, smoke, drifting backdrop) -- Options > Display.
## Separate from reduce_motion, which also stops slides and fades.
var menu_fx: bool = true
## The small mode icons on game tiles (🤖 vs computer, 👥 same phone, 🌐 online, 🎉 party) --
## Options > Display (owner 2026-12-15: a switch to hide them).
var tile_modes: bool = true
## Options > Safety (owner 2026-11-13, all off by default). max_age 0 = off,
## else games rated above it are greyed out with a padlock. The rest hide a
## kind of game (Catalog.SAFETY_TAGS lists which game is which); "occult" also
## keeps Skull mode off. "public_names" hides other players' names on boards.
const SAFETY_KEYS := ["occult", "gambling", "horror", "violence", "online", "public_names"]
var safety: Dictionary = {"max_age": 0}
## Safety lock (STANDARDS §2 "Safety lock", owner 2026-12-14): {"salt", "hash"} of a 4-digit PIN, plus
## "fails" / "wait_until" (unix s) for the 1-minute wait after 5 wrong PINs. Empty = no lock.
## Device only: never the digits, never sent anywhere.
var safety_pin: Dictionary = {}
const PIN_TRIES := 5
const PIN_WAIT_SEC := 60

# ---------- PC: Esc = Android back (STANDARDS §19c, audit 2026-12-15) ----------
## Every screen already answers Android's back (NOTIFICATION_WM_GO_BACK_REQUEST: Landing -> hub,
## play -> pause menu). On a computer an Esc nobody used sends the same notification, so every
## game gets it without a pack update. Games that read Esc themselves are skipped, or one press
## would count twice.
const ESC_OWN_GAMES := ["evolution", "hesperia", "ink_ninja", "last_shift", "turned", "turned2"]

func _unhandled_input(e: InputEvent) -> void:
	if OS.has_feature("mobile") or not (e is InputEventKey) or not e.pressed or e.echo \
			or (e as InputEventKey).keycode != KEY_ESCAPE:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://scenes/hub/hub.tscn":
		return   # the hub reads Esc itself; its back on Home would quit the app
	var social = get_node_or_null("/root/Social")
	if social != null and str(social.get("current_game")) in ESC_OWN_GAMES:
		return
	get_viewport().set_input_as_handled()
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The PC window title shows the brand. project.godot's config/name stays
	# "Voodoo": on PC it names the save folder (CLAUDE.md "Rename safety").
	DisplayServer.window_set_title(preload("res://scripts/common/brand.gd").NAME)
	if WEB.active():
		WEB.install_fonts()
		# In a browser the engine names the tab after config/name once it's
		# up, after this runs: name it again a frame later.
		DisplayServer.window_set_title.call_deferred(preload("res://scripts/common/brand.gd").NAME)
	_load()
	_apply()
	# A gamepad drives a pointer that taps like a finger on every screen (Pad games: the Pad).
	add_child(load("res://scripts/common/gamepad_cursor.gd").new())
	# Every button, in every scene (packs included), ticks when pressed.
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_fit_scene)
	get_tree().scene_changed.connect(_on_scene_changed)
	# A rotation changes which way is "landscape": rescale and re-inset.
	get_tree().root.size_changed.connect(_on_root_resized)

## Only a real window change (rotation) refits. The root also reports
## size_changed when _fit_scene itself changes the content scale, and
## refitting on that would loop forever.
var _last_window := Vector2i.ZERO

func _on_root_resized() -> void:
	var win := DisplayServer.window_get_size()
	if win == _last_window:
		return
	_last_window = win
	_fit_scene()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_remember_scene()
	# Play time (Profile, since v0.30): counted while a game screen is open
	# and the app is in front.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_end_play_clock()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_start_play_clock()

var _play_started_msec := -1

func _start_play_clock() -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	_play_started_msec = Time.get_ticks_msec() if scene and _is_game_scene(scene.scene_file_path) else -1

func _end_play_clock() -> void:
	if _play_started_msec >= 0:
		HubData.add_play_seconds((Time.get_ticks_msec() - _play_started_msec) / 1000.0)
	_play_started_msec = -1

func set_text_size(i: int) -> void:
	text_size = clampi(i, 0, TEXT_SCALES.size() - 1)
	_commit()

func set_theme(t: String) -> void:
	theme = "light" if t == "light" else "dark"
	_commit()

func set_sound(on: bool) -> void:
	sound = on
	_commit()

## `save` = false while a slider is being dragged: applied live, written once
## on release.
func set_volume(v: int, save: bool = true) -> void:
	volume = clampi(v, 0, 100)
	_apply_audio()
	if save:
		_save()

func group_on(id: String) -> bool:
	return bool(sound_groups.get(id, {}).get("on", true))

func group_volume(id: String) -> int:
	return int(sound_groups.get(id, {}).get("vol", 100))

func set_group_on(id: String, on: bool) -> void:
	if sound_groups.has(id):
		sound_groups[id]["on"] = on
		_save()

func set_group_volume(id: String, v: int, save: bool = true) -> void:
	if sound_groups.has(id):
		sound_groups[id]["vol"] = clampi(v, 0, 100)
		if save:
			_save()

## Extra volume (dB) for a sound in this group, or null if it shouldn't play.
func group_db(id: String) -> Variant:
	var v := group_volume(id)
	if not group_on(id) or v <= 0:
		return null
	return linear_to_db(v / 100.0)

func set_rail_fixed(on: bool) -> void:
	rail_fixed = on
	_commit()

func set_hub_layout(layout: String) -> void:
	hub_layout = layout if layout in ["grid", "lite"] else "strip"
	_commit()

## Superlite: no image files anywhere in the hub (HubArt, Brand.backdrop, banner).
func is_lite() -> bool:
	return hub_layout == "lite"

func set_menu_fx(on: bool) -> void:
	menu_fx = on
	_commit()

func set_tile_modes(on: bool) -> void:
	tile_modes = on
	_commit()

func safety_on(key: String) -> bool:
	return bool(safety.get(key, false))

func safety_max_age() -> int:
	return int(safety.get("max_age", 0))

func set_safety(key: String, value: Variant) -> void:
	safety[key] = value
	_commit()

# ---------- Safety lock ----------

func has_safety_lock() -> bool:
	return str(safety_pin.get("hash", "")) != ""

## Would this change show more than now? (a switch going off, a higher or no age limit)
func safety_loosens(key: String, value: Variant) -> bool:
	if key == "max_age":
		var cur := safety_max_age()
		var want := int(value)
		return cur != 0 and (want == 0 or want > cur)
	return safety_on(key) and not bool(value)

## Must this change ask for the PIN first?
func safety_needs_pin(key: String, value: Variant) -> bool:
	return has_safety_lock() and safety_loosens(key, value)

static func _pin_hash(salt: String, pin: String) -> String:
	return (salt + ":" + pin).sha256_text()

func set_safety_pin(pin: String) -> void:
	var salt := "%x%x" % [randi(), Time.get_ticks_usec()]
	safety_pin = {"salt": salt, "hash": _pin_hash(salt, pin), "fails": 0, "wait_until": 0}
	_save()
	changed.emit()

func clear_safety_pin() -> void:
	safety_pin = {}
	_save()
	changed.emit()

## Seconds before another PIN try is allowed (0 = now).
func pin_wait_left() -> int:
	return maxi(0, int(safety_pin.get("wait_until", 0)) - int(Time.get_unix_time_from_system()))

## True if `pin` is right. Wrong PINs count; the 5th starts a 1-minute wait (no tries then).
func check_safety_pin(pin: String) -> bool:
	if not has_safety_lock():
		return true
	if pin_wait_left() > 0:
		return false
	if _pin_hash(str(safety_pin.get("salt", "")), pin) == str(safety_pin.get("hash", "")):
		safety_pin["fails"] = 0
		_save()
		return true
	safety_pin["fails"] = int(safety_pin.get("fails", 0)) + 1
	if int(safety_pin.fails) >= PIN_TRIES:
		safety_pin["fails"] = 0
		safety_pin["wait_until"] = int(Time.get_unix_time_from_system()) + PIN_WAIT_SEC
	_save()
	return false

func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	_commit()

## A transition length: 0 when the player turned animations off.
func anim_time(t: float) -> float:
	return 0.0 if reduce_motion else t

func set_vibrate(on: bool) -> void:
	vibrate = on
	_commit()
	buzz(RESULT_BUZZ_MS)  # so turning it on shows what it does

func set_keep_awake(on: bool) -> void:
	keep_awake = on
	_commit()

func set_intro_video(on: bool) -> void:
	intro_video = on
	_commit()

func set_invites(mode: String) -> void:
	invites = mode if INVITE_MODES.has(mode) else "all"
	_commit()

## May a friend's invite pop up right now?
func invites_allowed() -> bool:
	if invites == "off":
		return false
	if invites == "hub" and is_inside_tree() and get_tree().current_scene and _is_game_scene(get_tree().current_scene.scene_file_path):
		return false
	return true

func buzz(ms: int = TAP_BUZZ_MS) -> void:
	if vibrate:
		Input.vibrate_handheld(ms)

func is_light() -> bool:
	return theme == "light"

## Colors for the hub and Options screen in the current theme.
func palette() -> Dictionary:
	return LIGHT if is_light() else DARK

## The dark theme: electric blue headers, green games, fiery orange titles,
## near-black blue (no purple, owner 2026-10-07). Fills are see-through so the
## hub's drifting mist shows behind the panels.
const DARK := {
	"bg": Color(0.012, 0.02, 0.05),
	"text": Color(1, 1, 1),
	"text_dim": Color(0.72, 0.8, 0.9),
	"accent": Color(1.0, 0.6, 0.22),         # fiery orange: titles, dialogs, "on"
	"accent_fill": Color(0.5, 0.2, 0.06, 0.85),
	"link": Color(0.3, 0.68, 1.0),           # electric blue: category headers, links
	"link_dim": Color(0.16, 0.38, 0.65),
	"ready": Color(0.25, 1.0, 0.6),
	"download": Color(0.3, 0.62, 0.5),         # muted green: a game that downloads first
	"soon": Color(0.46, 0.5, 0.56),
	"update": Color(1.0, 0.78, 0.25),
	"header_fill": Color(0.02, 0.05, 0.12, 0.78),
	"header_open_text": Color(1, 1, 1),
	"count": Color(0.6, 0.78, 0.95),
	"count_open": Color(0.92, 0.97, 1.0),
	"soon_fill": Color(0.04, 0.05, 0.08, 0.8),
	"soon_border": Color(0.26, 0.3, 0.36),
	"soon_text": Color(0.5, 0.55, 0.6),
	"version": Color(0.58, 0.72, 0.88),
	"account": Color(0.8, 0.9, 1.0),
	"card_fill": Color(0.03, 0.06, 0.13, 0.92),
	"card_message": Color(0.88, 0.93, 0.97),
	"off_fill": Color(0.09, 0.12, 0.18, 0.9),
	"off_border": Color(0.3, 0.38, 0.48),
	"overlay": Color(0, 0, 0, 0.8),
	"glow": 1.0,
}

const LIGHT := {
	"bg": Color(0.94, 0.95, 0.94),
	"text": Color(0.08, 0.1, 0.12),
	"text_dim": Color(0.35, 0.4, 0.42),
	"accent": Color(0.0, 0.5, 0.27),
	"accent_fill": Color(0.75, 0.93, 0.83),
	"link": Color(0.03, 0.36, 0.75),
	"link_dim": Color(0.62, 0.74, 0.86),
	"ready": Color(0.0, 0.55, 0.3),
	"download": Color(0.25, 0.42, 0.7),
	"soon": Color(0.55, 0.58, 0.6),
	"update": Color(0.72, 0.45, 0.0),
	"header_fill": Color(1, 1, 1),
	"header_open_text": Color(0.02, 0.15, 0.35),
	"count": Color(0.3, 0.45, 0.6),
	"count_open": Color(0.05, 0.2, 0.4),
	"soon_fill": Color(0.9, 0.9, 0.9),
	"soon_border": Color(0.75, 0.77, 0.78),
	"soon_text": Color(0.5, 0.52, 0.53),
	"version": Color(0.3, 0.45, 0.38),
	"account": Color(0.1, 0.4, 0.25),
	"card_fill": Color(1, 1, 1),
	"card_message": Color(0.2, 0.25, 0.22),
	"off_fill": Color(0.88, 0.89, 0.9),
	"off_border": Color(0.65, 0.67, 0.7),
	"overlay": Color(0, 0, 0, 0.45),
	"glow": 0.35,
}

# ---------- internals ----------

func _commit() -> void:
	_save()
	_apply()
	changed.emit()

func _apply() -> void:
	_fit_scene()
	_apply_audio()
	DisplayServer.screen_set_keep_on(keep_awake)

func _apply_audio() -> void:
	AudioServer.set_bus_mute(0, not sound or volume <= 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 1) / 100.0))

## Starts each screen at the chosen size, then -- once its layout has
## settled -- shrinks the scale just enough that the screen's content fits
## the window, if it doesn't already.
func _fit_scene() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	var wanted: float = TEXT_SCALES[text_size] * _landscape_boost()
	root.content_scale_factor = wanted
	_apply_safe_area()
	if wanted <= 1.0:
		return
	var scene := get_tree().current_scene
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(scene) or scene != get_tree().current_scene:
		return
	var m := safe_margins()
	var view: Vector2 = root.get_visible_rect().size - Vector2(m[0] + m[2], m[1] + m[3])
	var need := Vector2.ZERO
	for c in scene.get_children():
		if c is Control and c.visible:
			need = need.max(c.get_combined_minimum_size())
	var fit := 1.0
	if need.x > view.x:
		fit = minf(fit, view.x / need.x)
	if need.y > view.y:
		fit = minf(fit, view.y / need.y)
	if fit < 1.0:
		root.content_scale_factor = maxf(1.0, wanted * fit * 0.99)
		_apply_safe_area()  # margins are in canvas units, which just changed

## The design is 720 wide x 1280 tall, and "expand" stretch keeps the 1280
## when the phone turns sideways -- so a landscape screen got a 1280-tall
## canvas and everything drawn on it shrank to ~56% (Geometry Wars' Pause
## button was barely visible). Turned sideways, scale up by 1280/720 so the
## short side is 720 units again, like portrait.
func _landscape_boost() -> float:
	var win := Vector2(DisplayServer.window_get_size())
	if win.y <= 0.0 or win.x <= win.y:
		return 1.0
	var w := float(ProjectSettings.get_setting("display/window/size/viewport_width", 720))
	var h := float(ProjectSettings.get_setting("display/window/size/viewport_height", 1280))
	return maxf(1.0, h / w)

## [left, top, right, bottom] the screen's cutouts cover, in canvas units.
## Zero on desktop. VOODOO_SAFE_INSET="l,t,r,b" fakes it for PC testing.
func safe_margins() -> Array:
	var fake := OS.get_environment("VOODOO_SAFE_INSET")
	if fake != "":
		var p := fake.split(",")
		if p.size() == 4:
			return [float(p[0]), float(p[1]), float(p[2]), float(p[3])]
	if not OS.has_feature("mobile"):
		return [0.0, 0.0, 0.0, 0.0]
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0 or win.y <= 0:
		return [0.0, 0.0, 0.0, 0.0]
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k: float = get_tree().root.get_visible_rect().size.y / win.y
	var m := [
		maxf(safe.position.x, 0.0) * k,
		maxf(safe.position.y, 0.0) * k,
		maxf(win.x - safe.end.x, 0.0) * k,
		maxf(win.y - safe.end.y, 0.0) * k,
	]
	if win.y > win.x:
		m[1] = maxf(m[1], MIN_TOP_INSET)
	return m

## Insets the current screen's root Control by the safe margins. The band
## left uncovered shows the clear color, so it's black like a status bar.
func _apply_safe_area() -> void:
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if not scene is Control:
		return
	var m := safe_margins()
	if m[0] + m[1] + m[2] + m[3] > 0.0:
		RenderingServer.set_default_clear_color(Color.BLACK)
	var c := scene as Control
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = m[0]
	c.offset_top = m[1]
	c.offset_right = -m[2]
	c.offset_bottom = -m[3]

# ---------- resume after the app is killed in the background ----------

func _is_game_scene(path: String) -> bool:
	return path.begins_with(GAMES_DIR)

func _remember_scene() -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var path := get_tree().current_scene.scene_file_path
	if not _is_game_scene(path):
		return
	var f := FileAccess.open(RESUME_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scene": path, "t": int(Time.get_unix_time_from_system())}))

func _forget_scene() -> void:
	if FileAccess.file_exists(RESUME_PATH):
		DirAccess.remove_absolute(RESUME_PATH)

## Leaving a game normally (to the hub, Options...) means there's nothing
## to resume. Not before the hub has checked, or launch would erase it.
func _on_scene_changed() -> void:
	_end_play_clock()
	_start_play_clock()
	var scene := get_tree().current_scene
	if resume_checked and scene and not _is_game_scene(scene.scene_file_path):
		_forget_scene()

## The game scene the app was last in when Android killed it, or "". Only
## the first call per app run answers; it also clears the record.
func take_resume_scene() -> String:
	if resume_checked:
		return ""
	resume_checked = true
	if not FileAccess.file_exists(RESUME_PATH):
		return ""
	var data = JSON.parse_string(FileAccess.get_file_as_string(RESUME_PATH))
	_forget_scene()
	if typeof(data) != TYPE_DICTIONARY:
		return ""
	var age: float = Time.get_unix_time_from_system() - float(data.get("t", 0))
	if age < 0 or age > RESUME_MAX_AGE_SEC:
		return ""
	return str(data.get("scene", ""))

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		# A method Callable, not a lambda: freed with the button automatically.
		# (Not twice: a node moved to another parent is "added" again.)
		var tap := buzz.bind(TAP_BUZZ_MS)
		if not node.pressed.is_connected(tap):
			node.pressed.connect(tap)

func _load() -> void:
	for g in SOUND_GROUPS:
		sound_groups[g[0]] = {"on": true, "vol": 100}
	# SaveUtil: atomic write + .tmp fallback. A crash while writing used to leave an empty or
	# half file and every setting, Safety included, went back to the defaults (audit 2026-12-14).
	var data = SaveUtil.read(PATH)
	if typeof(data) != TYPE_DICTIONARY:
		return
	volume = clampi(int(data.get("volume", DEFAULT_VOLUME)), 0, 100)
	var saved = data.get("sound_groups", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for id in sound_groups:
			var g = saved.get(id)
			if typeof(g) == TYPE_DICTIONARY:
				sound_groups[id] = {"on": bool(g.get("on", true)), "vol": clampi(int(g.get("vol", 100)), 0, 100)}
	text_size = clampi(int(data.get("text_size", DEFAULT_TEXT_SIZE)), 0, TEXT_SCALES.size() - 1)
	theme = "light" if str(data.get("theme", "dark")) == "light" else "dark"
	sound = bool(data.get("sound", true))
	vibrate = bool(data.get("vibrate", true))
	keep_awake = bool(data.get("keep_awake", false))
	intro_video = bool(data.get("intro_video", true))
	reduce_motion = bool(data.get("reduce_motion", false))
	hub_layout = "grid" if str(data.get("hub_layout", "strip")) == "grid" else "strip"   # "classic" / "new" from v0.36 become "strip"
	if str(data.get("hub_layout", "")) == "lite":
		hub_layout = "lite"
	menu_fx = bool(data.get("menu_fx", true))
	tile_modes = bool(data.get("tile_modes", true))
	rail_fixed = bool(data.get("rail_fixed", false))
	var sf = data.get("safety", {})
	if typeof(sf) == TYPE_DICTIONARY:
		safety = {"max_age": clampi(int(sf.get("max_age", 0)), 0, 18)}
		for k in SAFETY_KEYS:
			safety[k] = bool(sf.get(k, false))
	var sp = data.get("safety_pin", {})
	safety_pin = sp if typeof(sp) == TYPE_DICTIONARY and str(sp.get("hash", "")) != "" else {}
	invites = str(data.get("invites", "all"))
	if not INVITE_MODES.has(invites):
		invites = "all"

func _save() -> void:
	SaveUtil.write(PATH, {
			"text_size": text_size, "theme": theme, "sound": sound,
			"volume": volume, "sound_groups": sound_groups,
			"vibrate": vibrate, "keep_awake": keep_awake, "intro_video": intro_video, "reduce_motion": reduce_motion, "hub_layout": hub_layout, "invites": invites,
			"menu_fx": menu_fx, "tile_modes": tile_modes, "rail_fixed": rail_fixed, "safety": safety,
			"safety_pin": safety_pin,
		})
