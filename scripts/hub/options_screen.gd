extends Control

## The ⚙ Options screen, opened from the hub. Every value lives in the
## `Settings` autoload (text size, theme, sound -- drawn by sound_options.gd,
## shared with the in-game drawer -- vibration, keep screen on),
## `Lang` (language) or voodoo.gd (skull mode); this file only draws them.
##
## Text size, theme and language reload this scene to apply (sizes and
## translated text are fixed when a scene is built); the on/off rows just
## restyle their own button.

const Orientation = preload("res://scripts/common/orientation.gd")
const Version = preload("res://scripts/common/version.gd")
const Config = preload("res://scripts/common/config.gd")
const Voodoo = preload("res://scripts/common/voodoo.gd")
const DragScroll = preload("res://scripts/common/drag_scroll.gd")
const Mist = preload("res://scripts/common/mist.gd")
const Brand = preload("res://scripts/common/brand.gd")
const OldApkNotice = preload("res://scripts/common/old_apk_notice.gd")
const SoundOptions = preload("res://scripts/common/sound_options.gd")
const SafetyPin = preload("res://scripts/hub/safety_pin.gd")

const FEEDBACK_URL := Config.REPO_URL + "/issues/new"
const Consent = preload("res://scripts/common/consent.gd")
const LAYOUTS := ["strip", "grid", "lite"]
## Options > Safety age slider: 0 = off, else the highest rating shown.
const AGE_STEPS := [0, 3, 7, 12, 16]
## Which sections are open; kept while the app runs (a text-size change reloads the scene).
static var _open_sections: Dictionary = {}
var _now_playing: Label
var _music_btn: Button
var _age_label: Label
var _age_slider: HSlider
var _pin_open := false
var _ratings_box: Label

var pal: Dictionary
var drag: Node
var account_label: Label
var account_btn: Button
var update_label: Label
var update_btn: Button
var update_url: String = ""
var games_update_label: Label
var games_update_btn: Button
var _game_updates: Array = []   # ids waiting for "Update N games"
var _game_updates_total := 0
var _game_update_failed: Array = []
var _game_updates_running := false

## Opened by the hub as a layer over itself (hub.gd _open_options): back closes it.
var as_overlay := false
var _closing := false
signal closed
const OVERLAY_FADE := 0.16

var _content_margin: MarginContainer
var storage_box: VBoxContainer
var credits_box: VBoxContainer
var member_label: Label
var member_btn: Button

func _ready() -> void:
	Orientation.lock_sensor()
	pal = Settings.palette()
	_build_ui()
	# Plain method callables (see CLAUDE.md): freed with this scene.
	Auth.signed_in.connect(_update_account.unbind(2))
	Auth.signed_out.connect(_update_account)
	Store.changed.connect(_update_membership)
	Store.purchase_failed.connect(_on_purchase_message)

## Landscape: the scrolling content keeps a phone-width column in the middle.
const CONTENT_MAX_WIDTH := 760.0

func _cap_width() -> void:
	if _content_margin == null:
		return
	var side := maxi(16, int((size.x - CONTENT_MAX_WIDTH) / 2.0))
	_content_margin.add_theme_constant_override("margin_left", side)
	_content_margin.add_theme_constant_override("margin_right", side)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_to_hub()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	if Settings.is_light():
		var bg := ColorRect.new()
		bg.color = pal.bg
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	else:
		add_child(Brand.backdrop())

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 28)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_margin.add_child(top_bar)

	var hub_btn := _pill_button(tr("← Hub"), false)
	hub_btn.custom_minimum_size.x = 130
	hub_btn.pressed.connect(_go_to_hub)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("Options")
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", pal.accent)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	# balances the Hub button so the title stays centered
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(130, 0)
	top_bar.add_child(spacer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	drag = DragScroll.new()
	scroll.add_child(drag)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(margin)
	_content_margin = margin
	resized.connect(_cap_width)
	_cap_width()

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	margin.add_child(list)

	# Owner 2026-11-13: one collapsible card per topic, in this order:
	# Profile, Friends, Notifications, Display, Audio, Vibration, Safety,
	# Updates, Storage, About. (Before: Display, Games, Sound, Vibration &
	# screen, Notifications, Account, Game updates, Storage, About.)

	# ---- Profile ----
	var account := _section(list, tr("👤 Profile"))
	account_label = _body_label("")
	account.add_child(account_label)
	account_btn = _pill_button("", true)
	account_btn.pressed.connect(_on_account_pressed)
	account.add_child(account_btn)
	var bracket := Consent.bracket()
	if bracket != "":
		account.add_child(_body_label(tr("Age group: %s (kept only on this device)") % bracket))
	_update_account()

	# ---- Membership (only while the store is switched on) ----
	if Store.enabled():
		var member := _section(list, tr("⭐ Membership"))
		member_label = _body_label("")
		member.add_child(member_label)
		member_btn = _pill_button("", true)
		member_btn.pressed.connect(_on_member_pressed)
		member.add_child(member_btn)
		var restore_btn := _pill_button(tr("Restore purchases"), false)
		restore_btn.pressed.connect(_on_restore_pressed)
		member.add_child(restore_btn)
		_update_membership()

	# ---- Friends ----
	if not Catalog.online_blocked():
		var friends := _section(list, tr("👥 Friends"))
		friends.add_child(_body_label(tr("Add friends, see who is online and invite them to a game.")))
		var friends_btn := _pill_button(tr("Open Friends"), true)
		friends_btn.pressed.connect(_open_scene.bind("res://scenes/hub/friends.tscn"))
		friends.add_child(friends_btn)

	# ---- Notifications ----
	var notes := _section(list, tr("🔔 Notifications"))
	var invite_names: Array = []
	for n in Settings.INVITE_MODE_NAMES:
		invite_names.append(tr(n))
	_choice_row(notes, tr("Game invites from friends"), tr("When a friend invites you to an online game."),
			invite_names, maxi(0, Settings.INVITE_MODES.find(Settings.invites)), _on_invites)

	# ---- Display (video + screen) ----
	var display := _section(list, tr("🖥 Display"))
	var size_names: Array = []
	for n in Settings.TEXT_SIZE_NAMES:
		size_names.append(tr(n))
	_choice_row(display, tr("Text & button size"), tr("Makes text, buttons and boards bigger in every game."),
			size_names, Settings.text_size, _on_text_size)
	_choice_row(display, tr("Theme"), tr("The hub and menus. Games keep their own colors."),
			[tr("Dark"), tr("Light")], 1 if Settings.is_light() else 0, _on_theme)
	# Each language's own name, so anyone can find theirs.
	var codes: Array = Lang.SUPPORTED
	var names: Array = []
	for c in codes:
		names.append(Lang.NAMES[c])
	_choice_row(display, tr("Language"), "", names, codes.find(Lang.current), _on_language)
	# Since 0.43 the main menu is Layout D (scripts/hub/layout_d.gd): Sliding / Grid no longer
	# apply, only Superlite (no pictures) does. The Game Browser (and its three pills) was retired 2026-12-14.
	# _choice_row(display, tr("Games menu look"), tr("Sliding tiles, every game in a grid, or Superlite: the grid with no pictures, for older phones."),
	# 		[tr("Sliding"), tr("Grid"), tr("Superlite")], maxi(0, LAYOUTS.find(Settings.hub_layout)), _on_hub_layout)
	_choice_row(display, tr("Games menu look"), tr("Standard, or Superlite: no pictures, for older phones."),
			[tr("Standard"), tr("Superlite")], 1 if Settings.is_lite() else 0, _on_menu_look)
	# _choice_row(display, tr("Side menu"), tr("Hides after 15 seconds; swipe in from the left edge to bring it back. Or always shown."),
	# 		[tr("Hides"), tr("Always shown")], 1 if Settings.rail_fixed else 0, _on_rail_fixed)
	# 2026-11-23 owner couldn't find the way back to the new menu: "Hides" didn't read as a style.
	_choice_row(display, tr("Side menu style"), tr("Auto-hide (new): slides away when you leave it; swipe in from the left edge to bring it back. Always shown: the menu stays on screen."),
			[tr("Auto-hide"), tr("Always shown")], 1 if Settings.rail_fixed else 0, _on_rail_fixed)
	_toggle_row(display, tr("✨ Menu animations"), tr("Smoke, floating sparks and the slowly moving background in the menus."),
			Settings.menu_fx, _on_menu_fx)
	_toggle_row(display, tr("🎮 Game mode icons"), tr("The small icons on game pictures: vs computer, two on one phone, online, party."),
			Settings.tile_modes, Settings.set_tile_modes)
	_toggle_row(display, tr("🎞 Reduce motion"), tr("Menus switch instantly instead of sliding and fading."),
			Settings.reduce_motion, Settings.set_reduce_motion)
	_toggle_row(display, tr("🎬 Intro video"), tr("A short %s logo video when you open a game.") % Brand.DEVELOPER,
			Settings.intro_video, Settings.set_intro_video)
	_toggle_row(display, tr("☀ Keep screen on"), tr("The screen won't turn off while you play."),
			Settings.keep_awake, Settings.set_keep_awake)
	if not Settings.safety_on("occult"):
		_toggle_row(display, tr("💀 Skull mode"),
				tr("Skulls, crossbones and voodoo dolls in Tic-Tac-Toe, Connect Four and Reversi."),
				Voodoo.is_on(), _on_skull_mode)

	# ---- Audio ----
	var sound := _section(list, tr("🔊 Audio"))
	var np := HBoxContainer.new()
	np.add_theme_constant_override("separation", 12)
	sound.add_child(np)
	_now_playing = _body_label("")
	_now_playing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	np.add_child(_now_playing)
	_music_btn = _pill_button("", true)
	_music_btn.custom_minimum_size.x = 130
	_music_btn.pressed.connect(_on_music_pause)
	np.add_child(_music_btn)
	_update_now_playing()
	var sound_opts := SoundOptions.new(pal)
	sound_opts.drag = drag
	sound.add_child(sound_opts)

	# ---- Vibration ----
	var feel := _section(list, tr("📳 Vibration"))
	_toggle_row(feel, tr("Vibration"), tr("A buzz when you tap, win or lose."), Settings.vibrate, Settings.set_vibrate)

	# ---- Safety (owner 2026-11-13; everything off by default) ----
	var safety := _section(list, tr("🛡 Safety"))
	safety.add_child(_body_label(tr("Hide kinds of games on this device. Hidden games show greyed out with a padlock.")))
	safety.add_child(_title_label(tr("Highest age rating")))
	_age_label = _body_label("")
	safety.add_child(_age_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = AGE_STEPS.size() - 1
	slider.step = 1
	slider.tick_count = AGE_STEPS.size()
	slider.ticks_on_borders = true
	slider.custom_minimum_size.y = 48
	slider.value = maxi(0, AGE_STEPS.find(Settings.safety_max_age()))
	slider.value_changed.connect(_on_age_limit)
	safety.add_child(slider)
	_age_slider = slider
	_show_age_limit()
	_toggle_row(safety, tr("🔮 Hide the occult"), tr("Spirit Board, Tarot, Fortune Ball. Also keeps Skull mode off."),
			Settings.safety_on("occult"), _on_safety.bind("occult"))
	_toggle_row(safety, tr("🎰 Hide gambling games"), tr("Blackjack, Video Poker and anything with betting."),
			Settings.safety_on("gambling"), _on_safety.bind("gambling"))
	_toggle_row(safety, tr("👻 Hide horror"), tr("Scary stories and monsters (Turned, Last Shift, Spirit Board)."),
			Settings.safety_on("horror"), _on_safety.bind("horror"))
	_toggle_row(safety, tr("💥 Hide violence"), tr("Shooting and fighting games, cartoon or realistic."),
			Settings.safety_on("violence"), _on_safety.bind("violence"))
	_toggle_row(safety, tr("🌐 No online play"), tr("No online games, invites or friends list."),
			Settings.safety_on("online"), _on_safety.bind("online"))
	_toggle_row(safety, tr("🙈 Hide other players' names"), tr("Leaderboards show ranks and scores only."),
			Settings.safety_on("public_names"), _on_safety.bind("public_names"))
	# Safety lock (STANDARDS §2, owner 2026-12-14): loosening asks for the PIN, tightening never does.
	if Settings.has_method("has_safety_lock"):
		var locked: bool = Settings.has_safety_lock()
		_toggle_row(safety, tr("🔒 Lock with a PIN"),
				tr("🔒 Locked: turning a switch off asks for the PIN.") if locked
				else tr("Turning a switch off or raising the age limit will ask for a 4-digit PIN."),
				locked, _on_safety_lock)

	# ---- Updates (app + games together) ----
	var updates := _section(list, tr("🔄 Updates"))
	update_btn = _pill_button(tr("Check for app updates"), true)
	update_btn.pressed.connect(_on_update_pressed)
	updates.add_child(update_btn)
	update_label = _body_label("")
	update_label.visible = false
	updates.add_child(update_label)
	# ---- Game updates: the live manifest vs the packs on this device ----
	# (tapping a game also updates it; this checks and updates them all at once).
	# The web build can't download packs, so it has nothing to show here.
	if not OS.has_feature("web"):
		games_update_label = _body_label(tr("Tapping a game installs its newest version. You can also check them all here."))
		updates.add_child(games_update_label)
		games_update_btn = _pill_button(tr("Check for game updates"), true)
		games_update_btn.pressed.connect(_on_games_update_pressed)
		updates.add_child(games_update_btn)

	# ---- Storage (STANDARDS §2d, since v0.30) ----
	var storage := _section(list, tr("💾 Storage"))
	storage_box = VBoxContainer.new()
	storage_box.add_theme_constant_override("separation", 18)
	storage.add_child(storage_box)
	_fill_storage()
	# Old installers: the browser keeps every downloaded update (~100 MB each) and Android
	# won't let the app delete them, so we point at the Downloads screen. Not on Google Play.
	if OS.has_feature("android") and not OS.has_feature("play"):
		storage.add_child(_body_label(tr("Each update you installed left an installer file in your Downloads (%s, about 100 MB each). The old ones are safe to delete.") % OldApkNotice.FILE_HINT))
		var downloads_btn := _pill_button(tr("Free up space: open Downloads"), false)
		downloads_btn.pressed.connect(OldApkNotice.open_downloads)
		storage.add_child(downloads_btn)

	# ---- About ----
	var about := _section(list, tr("ℹ About"))
	about.add_child(_body_label(tr("%s v%s (build %d)") % [Brand.NAME, Version.VERSION, Version.BUILD_NUMBER]))
	# The shared code's own number: it can be newer than the app (core pack, scripts/common/boot.gd).
	var core_line: String = Catalog.core_text() if Catalog.has_method("core_text") else ""
	if core_line != "":
		about.add_child(_body_label(core_line))
	about.add_child(_body_label(Brand.tagline()))
	var web_btn := _pill_button(tr("🌐 Website"), true)
	web_btn.pressed.connect(_open_url.bind(Brand.WEBSITE_URL))
	about.add_child(web_btn)
	var ig_btn := _pill_button(tr("Instagram"), true)
	ig_btn.pressed.connect(_open_url.bind(Brand.INSTAGRAM_URL))
	about.add_child(ig_btn)
	var tt_btn := _pill_button(tr("TikTok"), true)
	tt_btn.pressed.connect(_open_url.bind(Brand.TIKTOK_URL))
	about.add_child(tt_btn)
	var fb_btn := _pill_button(tr("Facebook"), true)
	fb_btn.pressed.connect(_open_url.bind(Brand.FACEBOOK_URL))
	about.add_child(fb_btn)
	var yt_btn := _pill_button(tr("YouTube"), true)
	yt_btn.pressed.connect(_open_url.bind(Brand.YOUTUBE_URL))
	about.add_child(yt_btn)
	var contact_btn := _pill_button(tr("✉ Contact us"), true)
	contact_btn.pressed.connect(_on_contact)
	about.add_child(contact_btn)
	var bug_btn := _pill_button(tr("🐞 Report a bug"), false)
	bug_btn.pressed.connect(_on_report_bug)
	about.add_child(bug_btn)
	var ratings_btn := _pill_button(tr("Game ratings explained"), false)
	ratings_btn.pressed.connect(_toggle_ratings)
	about.add_child(ratings_btn)
	_ratings_box = _body_label(_ratings_text())
	_ratings_box.visible = false
	about.add_child(_ratings_box)
	var feedback_btn := _pill_button(tr("Send feedback"), false)
	feedback_btn.pressed.connect(_on_feedback_pressed)
	about.add_child(feedback_btn)
	var help_btn := _pill_button(tr("🆘 Help"), false)
	help_btn.pressed.connect(_open_help)
	about.add_child(help_btn)
	var terms_btn := _pill_button(tr("Terms and EULA"), false)
	terms_btn.pressed.connect(_open_legal.bind("terms"))
	about.add_child(terms_btn)
	var privacy_btn := _pill_button(tr("Privacy Policy"), false)
	privacy_btn.pressed.connect(_open_legal.bind("privacy"))
	about.add_child(privacy_btn)
	var credits_btn := _pill_button(tr("Credits & licences"), false)
	credits_btn.pressed.connect(_show_credits)
	about.add_child(credits_btn)
	credits_box = VBoxContainer.new()
	credits_box.visible = false
	about.add_child(credits_box)

## Downloaded games and their sizes; each can be removed (its saves stay)
## unless it was opened this session (Godot is still reading that file).
func _fill_storage() -> void:
	for c in storage_box.get_children():
		c.queue_free()
	var packs: Array = Catalog.downloaded_packs()
	var total := 0
	for pk in packs:
		total += int(pk.bytes)
	storage_box.add_child(_body_label(tr("%d games downloaded · %s") % [packs.size(), _size_text(total)]))
	storage_box.add_child(_body_label(tr("Removing a game frees its space; its saves and records stay, and it downloads again the next time you open it.")))
	for pk in packs:
		var game: Dictionary = Catalog.get_game(str(pk.id))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_text := Lang.pick(game, "title") if not game.is_empty() else str(pk.id)
		var version := Catalog.local_version(str(pk.id))
		if version > 0:
			name_text += "  ·  v%d" % version
		if Catalog.has_update(str(pk.id)):
			name_text += " 🔄"
		var name_label := _body_label("%s  ·  %s" % [name_text, _size_text(int(pk.bytes))])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var del := _pill_button(tr("Remove") if Catalog.can_remove(str(pk.id)) else tr("In use"), false)
		del.disabled = not Catalog.can_remove(str(pk.id))
		del.pressed.connect(_on_remove_pack.bind(str(pk.id)))
		row.add_child(del)
		storage_box.add_child(row)
	# The shared music library's downloads (since v0.33, music_library.gd).
	var lib := _music_library()
	if lib:
		var st: Dictionary = lib.storage()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var label := _body_label((tr("🎵 Music: %d track · %s") if int(st.count) == 1 else tr("🎵 Music: %d tracks · %s")) % [int(st.count), _size_text(int(st.bytes))])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var del := _pill_button(tr("Remove"), false)
		del.disabled = int(st.count) == 0
		del.pressed.connect(_on_remove_music)
		row.add_child(del)
		storage_box.add_child(row)
		storage_box.add_child(_body_label(tr("Each track downloads the first time a game plays it.")))

## The Music autoload's downloaded library, or null (apps before v0.33, the
## browser build).
func _music_library() -> Node:
	var m = get_node_or_null("/root/Music")
	var lib = m.get("library") if m else null
	return lib if lib is Node and lib.get("enabled") else null

func _on_remove_music() -> void:
	if drag.moved:
		return
	var lib := _music_library()
	if lib:
		lib.clear()
	_fill_storage()

func _size_text(bytes: int) -> String:
	if bytes >= 1024 * 1024:
		return "%.1f MB" % (bytes / 1048576.0)
	return "%d KB" % maxi(1, int(bytes / 1024))

func _on_remove_pack(id: String) -> void:
	if drag.moved:
		return
	Catalog.remove_pack(id)
	_fill_storage()

## Every asset and its licence, from media/CREDITS.json (STANDARDS §10).
func _show_credits() -> void:
	if drag.moved:
		return
	credits_box.visible = not credits_box.visible
	if not credits_box.visible or credits_box.get_child_count() > 0:
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://media/CREDITS.json"))
	var assets: Array = data.get("assets", []) if data is Dictionary else []
	credits_box.add_child(_body_label(tr("Code and games: %s. Sounds and most art are made in code.") % Brand.DEVELOPER))
	for a in assets:
		# credits_box.add_child(_body_label("• %s — %s (%s)" % [str(a.get("what", a.get("file", ""))), str(a.get("author", "")), str(a.get("licence", ""))]))
		var line := "• %s — %s (%s)" % [str(a.get("what", a.get("file", ""))), str(a.get("author", "")), str(a.get("licence", ""))]
		# CC BY needs the source with the credit (owner 2026-11-20: the four CC BY music tracks).
		if str(a.get("licence", "")).to_upper().replace(" ", "-").begins_with("CC-BY") and str(a.get("url", "")) != "":
			line += " · " + str(a.url)
		credits_box.add_child(_body_label(line))
	# Third-party software and data (scripts/common/third_party.gd).
	credits_box.add_child(_body_label(tr("Third-party software and data")))
	for item in preload("res://scripts/common/third_party.gd").ITEMS:
		credits_box.add_child(_body_label("• %s — %s (%s) · %s" % [item[0], tr(item[1]), item[2], item[3]]))
	# Godot's own licence text and the notices of the libraries inside the engine.
	var engine_btn := _pill_button(tr("Godot Engine licence and notices"), false)
	var engine_text := _body_label(Engine.get_license_text() + "\n\n" + _engine_notices())
	engine_text.visible = false
	engine_btn.pressed.connect(_toggle_engine_text.bind(engine_text))
	credits_box.add_child(engine_btn)
	credits_box.add_child(engine_text)
	# Music tracks carry their credit in the live music list (media/music/
	# music.json), so a CC BY track is credited the moment it reaches phones.
	var lib := _music_library()
	var music: Array = lib.credits() if lib else []
	if not music.is_empty():
		credits_box.add_child(_body_label(tr("🎵 Music")))
		for c in music:
			var line := "• " + str(c.text)
			if str(c.url) != "":
				line += " · " + str(c.url)
			credits_box.add_child(_body_label(line))

func _open_help() -> void:
	if drag.moved:
		return
	var consent = preload("res://scripts/common/consent.gd")
	consent.help_back_scene = "res://scenes/hub/options.tscn"
	get_tree().change_scene_to_file(consent.HELP_SCENE)

func _open_legal(doc: String) -> void:
	if drag.moved:
		return
	var consent = preload("res://scripts/common/consent.gd")
	consent.reading_doc = doc
	get_tree().change_scene_to_file(consent.LEGAL_SCENE)

func _toggle_engine_text(label: Label) -> void:
	if not drag.moved:
		label.visible = not label.visible

## The engine's bundled third-party components and their copyright holders.
func _engine_notices() -> String:
	var out := PackedStringArray()
	for part in Engine.get_copyright_info():
		out.append("%s: %s" % [str(part.name), str(part.parts[0].license) if part.parts.size() > 0 else ""])
	return "\n".join(out)

# ---------- building blocks ----------

## A titled card; returns the VBox to put rows in.
## Collapsible (owner 2026-11-13): the heading is a button that opens / closes its card.
func _section(list: VBoxContainer, title_text: String) -> VBoxContainer:
	# var heading := Label.new()
	# heading.text = title_text.to_upper()
	# heading.add_theme_font_size_override("font_size", 22)
	# heading.add_theme_color_override("font_color", pal.link)
	var heading := Button.new()
	heading.flat = true
	heading.focus_mode = Control.FOCUS_NONE
	heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.custom_minimum_size.y = 56
	heading.add_theme_font_size_override("font_size", 26)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		heading.add_theme_color_override(c, pal.link)
	list.add_child(heading)

	var card := PanelContainer.new()
	var sb := _card_style(pal.card_fill, pal.link_dim)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", sb)
	list.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	card.add_child(box)
	card.visible = bool(_open_sections.get(title_text, false))
	_heading_text(heading, title_text, card.visible)
	heading.pressed.connect(_on_section_heading.bind(heading, card, title_text))
	return box

func _heading_text(heading: Button, title_text: String, open: bool) -> void:
	heading.text = ("▾  " if open else "▸  ") + title_text.to_upper()

func _on_section_heading(heading: Button, card: Control, title_text: String) -> void:
	if drag.moved:
		return
	card.visible = not card.visible
	_open_sections[title_text] = card.visible
	_heading_text(heading, title_text, card.visible)

func _title_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", pal.text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _body_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", pal.text_dim)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## Title, optional hint, and a row of tabs -- one per choice, the current one lit.
func _choice_row(box: VBoxContainer, title_text: String, hint: String, choices: Array, selected: int, on_pick: Callable) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)
	col.add_child(_title_label(title_text))
	if hint != "":
		col.add_child(_body_label(hint))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for i in range(choices.size()):
		var b := _pill_button(str(choices[i]), i == selected)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		# three tabs share one row: tighter, so "Extra large" fits at that size
		b.add_theme_font_size_override("font_size", 21)
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(state)
			sb.content_margin_left = 6
			sb.content_margin_right = 6
		b.pressed.connect(_on_choice.bind(on_pick, i))
		row.add_child(b)

## Title + hint on the left, a big On/Off pill on the right.
func _toggle_row(box: VBoxContainer, title_text: String, hint: String, on: bool, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(_title_label(title_text))
	if hint != "":
		col.add_child(_body_label(hint))
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 26)
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("on", on)
	_style_toggle(b)
	b.pressed.connect(_on_toggle.bind(b, on_change))
	row.add_child(b)

func _style_toggle(b: Button) -> void:
	var on: bool = b.get_meta("on")
	b.text = tr("On") if on else tr("Off")
	_style_pill(b, on)

func _pill_button(text: String, lit: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	_style_pill(b, lit)
	return b

func _style_pill(b: Button, lit: bool) -> void:
	var sb := _card_style(pal.accent_fill if lit else pal.off_fill, pal.accent if lit else pal.off_border)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, sb)
	var fc: Color = pal.text_dim
	if lit:
		fc = pal.text if Settings.is_light() else Color(1, 1, 1)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fc)

func _card_style(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(2)
	sb.border_color = border
	return sb

# ---------- actions ----------

## Choice tabs: ignore the release that ends a drag-scroll.
func _on_choice(on_pick: Callable, i: int) -> void:
	if drag.moved:
		return
	on_pick.call(i)

func _on_toggle(b: Button, on_change: Callable) -> void:
	if drag.moved:
		return
	var on: bool = not b.get_meta("on")
	b.set_meta("on", on)
	_style_toggle(b)
	on_change.call(on)

func _on_text_size(i: int) -> void:
	if i != Settings.text_size:
		Settings.set_text_size(i)
		_reload()

func _on_hub_layout(i: int) -> void:
	# var layout := "grid" if i == 1 else "strip"
	var layout: String = LAYOUTS[clampi(i, 0, LAYOUTS.size() - 1)]
	if layout != Settings.hub_layout:
		Settings.set_hub_layout(layout)
		_reload()   # lights the chosen pill

## Layout D: 0 = Standard, 1 = Superlite. Standard keeps whatever "strip" / "grid" value was saved
## (the retired Game Browser's looks; Layout D ignores it), coming back from Superlite as "strip".
func _on_menu_look(i: int) -> void:
	var layout: String = "lite" if i == 1 else (Settings.hub_layout if not Settings.is_lite() else "strip")
	if layout != Settings.hub_layout:
		Settings.set_hub_layout(layout)
		_reload()   # lights the chosen pill

func _on_rail_fixed(i: int) -> void:
	if (i == 1) != Settings.rail_fixed:
		Settings.set_rail_fixed(i == 1)
		_reload()   # lights the chosen pill


func _on_theme(i: int) -> void:
	var t := "light" if i == 1 else "dark"
	if t != Settings.theme:
		Settings.set_theme(t)
		_reload()

func _on_language(i: int) -> void:
	var code: String = Lang.SUPPORTED[i]
	if code != Lang.current:
		Lang.set_language(code)
		_reload()

func _on_skull_mode(on: bool) -> void:
	Voodoo.set_on(on)

func _on_invites(i: int) -> void:
	Settings.set_invites(Settings.INVITE_MODES[i])
	_reload()  # relights the chosen tab

func _update_account() -> void:
	if Auth.is_logged_in():
		account_label.text = tr("Signed in as %s") % Auth.get_display_name()
		account_btn.text = tr("Sign Out")
	else:
		account_label.text = tr("Not signed in. Sign in to keep your best scores on every device.")
		account_btn.text = tr("Sign In")

func _on_account_pressed() -> void:
	if drag.moved:
		return
	if Auth.is_logged_in():
		Auth.sign_out()
	else:
		get_tree().change_scene_to_file("res://scenes/account/account.tscn")

func _update_membership() -> void:
	if member_label == null:
		return
	var sub: Dictionary = Store.subscription()
	if not sub.is_empty():
		var exp = sub.get("expires", null)
		var when := Time.get_date_string_from_unix_time(int(exp)) if exp != null else ""
		if exp == null:
			member_label.text = tr("You have every game in full, for good. Thank you!")
		elif str(sub.get("state", "")) == "canceled":
			member_label.text = tr("Every game in full until %s (won't renew).") % when
		else:
			member_label.text = tr("Every game in full. Renews %s.") % when
		member_btn.text = tr("Manage subscription")
		member_btn.visible = exp != null
	else:
		member_label.text = tr("The full version of %d games, with more helps and extras in some of the free ones: %s.") % [Store.full_count(), Store.subscription_terms()]
		member_btn.text = tr("⭐ See the subscription")
		member_btn.visible = true

func _on_member_pressed() -> void:
	if drag.moved:
		return
	if Store.is_subscribed():
		Store.manage_subscription()
	else:
		Store.open_paywall({})

func _on_restore_pressed() -> void:
	if drag.moved:
		return
	member_label.text = tr("Checking your purchases...")
	Store.restore()

func _on_purchase_message(message: String) -> void:
	# The paywall shows its own; this is for Restore pressed here.
	if member_label and message != "" and get_tree().get_nodes_in_group("modal_overlay").is_empty():
		member_label.text = message

func _on_update_pressed() -> void:
	if drag.moved:
		return
	if update_url != "":
		if PcUpdater.is_supported():  # Windows: download the new .pck, swap it in, restart
			update_btn.disabled = true
			update_label.text = tr("Updating %s...") % Brand.NAME
			var updater := PcUpdater.new()
			add_child(updater)
			updater.failed.connect(_on_pc_update_failed)
			updater.start(update_url)
			return
		OS.shell_open(update_url)
		return
	update_btn.disabled = true
	update_label.visible = true
	update_label.text = tr("Checking...")
	Catalog.check_app_update(_on_update_found, _on_no_update)
	# One "Check for updates" covers the games too.
	if games_update_btn != null and _game_updates.is_empty() and not _game_updates_running:
		_check_game_updates()

func _on_update_found(remote_version: String, apk_url: String) -> void:
	update_btn.disabled = false
	update_url = apk_url
	update_label.text = tr("v%s is out (you have v%s)") % [remote_version, Version.VERSION]
	update_btn.text = tr("Update Now")

func _on_pc_update_failed(error: String) -> void:
	update_btn.disabled = false
	update_label.text = error

func _on_no_update(reached: bool) -> void:
	update_btn.disabled = false
	update_label.text = tr("You're up to date!") if reached else tr("Couldn't check. Are you online?")

## Game updates: first tap fetches the live manifest and lists the games with a
## newer pack; the button then offers to update them and downloads them one by one.
func _on_games_update_pressed() -> void:
	if drag.moved or _game_updates_running:
		return
	if _game_updates.is_empty():
		_check_game_updates()
		return
	_game_updates_running = true
	games_update_btn.disabled = true
	_game_updates_total = _game_updates.size()
	_game_update_failed = []
	_update_next_game()

func _check_game_updates() -> void:
	games_update_btn.disabled = true
	games_update_label.text = tr("Checking...")
	Catalog.refresh_manifest(0, _on_game_updates_checked)

func _on_game_updates_checked(ok: bool) -> void:
	games_update_btn.disabled = false
	_game_updates = Catalog.updates_available()
	var after_restart: int = Catalog.updates_available(true).size() - _game_updates.size()
	var lines := PackedStringArray()
	if not ok:
		lines.append(tr("Couldn't check. Are you online?"))
	elif _game_updates.is_empty():
		lines.append(tr("All your games are up to date!"))
	for id in _game_updates:
		var g: Dictionary = Catalog.get_game(id)
		lines.append("🔄 %s: v%d → v%d" % [Lang.pick(g, "title"), Catalog.installed_version(id), int(g.get("version", 0))])
	if after_restart > 0:
		lines.append(tr("Games you opened since the app started update after you restart it: %d") % after_restart)
	games_update_label.text = "\n".join(lines)
	if _game_updates.is_empty():
		games_update_btn.text = tr("Check for game updates")
	else:
		games_update_btn.text = (tr("Update %d game") if _game_updates.size() == 1 else tr("Update %d games")) % _game_updates.size()
	_fill_storage()

func _update_next_game() -> void:
	if _game_updates.is_empty():
		_game_updates_running = false
		games_update_btn.disabled = false
		games_update_btn.text = tr("Check for game updates")
		var done := _game_updates_total - _game_update_failed.size()
		var text := tr("Updated %d of %d games.") % [done, _game_updates_total]
		if not _game_update_failed.is_empty():
			text += "\n" + tr("Couldn't update: %s. Check your connection and try again.") % ", ".join(_game_update_failed)
		games_update_label.text = text
		_fill_storage()
		return
	var id: String = _game_updates.pop_front()
	var n := _game_updates_total - _game_updates.size()
	games_update_label.text = tr("Updating %s... (%d of %d)") % [Lang.pick(Catalog.get_game(id), "title"), n, _game_updates_total]
	Catalog.download(id, _on_game_updated.bind(id))

func _on_game_updated(error: String, id: String) -> void:
	if error != "":
		_game_update_failed.append(Lang.pick(Catalog.get_game(id), "title"))
	_update_next_game.call_deferred()

func _on_feedback_pressed() -> void:
	if drag.moved:
		return
	OS.shell_open(FEEDBACK_URL)

func _on_menu_fx(on: bool) -> void:
	Settings.set_menu_fx(on)
	_reload()  # the backdrop drifts (or stops) from the start

func _on_safety(on: bool, key: String) -> void:
	if Settings.has_method("safety_needs_pin") and Settings.safety_needs_pin(key, on):
		_ask_pin("check", _apply_safety.bind(on, key))
		return
	_apply_safety(on, key)

func _apply_safety(on: bool, key: String) -> void:
	Settings.set_safety(key, on)
	Catalog.refilter()
	if key == "occult" or key == "online":
		_reload()  # hides / shows Skull mode and Friends

func _on_age_limit(v: float) -> void:
	var want: int = AGE_STEPS[int(v)]
	if Settings.has_method("safety_needs_pin") and Settings.safety_needs_pin("max_age", want):
		# back to the current limit until the PIN is right
		_age_slider.set_value_no_signal(maxi(0, AGE_STEPS.find(Settings.safety_max_age())))
		_ask_pin("check", _apply_age_limit.bind(want))
		return
	_apply_age_limit(want)

func _apply_age_limit(want: int) -> void:
	Settings.set_safety("max_age", want)
	Catalog.refilter()
	if _age_slider != null:
		_age_slider.set_value_no_signal(maxi(0, AGE_STEPS.find(want)))
	_show_age_limit()

func _on_safety_lock(on: bool) -> void:
	if on:
		_ask_pin("set", _reload)
	else:
		_ask_pin("check", _clear_safety_lock)

func _clear_safety_lock() -> void:
	Settings.clear_safety_pin()
	_reload()

## The PIN pad over Options. then() runs when it is right; cancelled = the screen rebuilds so every
## switch shows what is saved. "Forgot PIN?" clears the lock but leaves Safety as it was (STANDARDS).
func _ask_pin(mode: String, then: Callable) -> void:
	if _pin_open:
		return
	_pin_open = true
	var pad: Control = SafetyPin.new().setup(mode, pal)
	pad.done.connect(_on_pin_done.bind(mode, then))
	add_child(pad)

func _on_pin_done(ok: bool, mode: String, then: Callable) -> void:
	_pin_open = false
	if ok and mode == "check" and not Settings.has_safety_lock():
		_reload()   # the PIN was cleared by the grown-up check: no other change
		return
	if ok:
		then.call()
	else:
		_reload()

func _show_age_limit() -> void:
	var a := Settings.safety_max_age()
	_age_label.text = tr("Off: every game is shown.") if a == 0 else tr("Games rated above %d+ are locked.") % a

func _update_now_playing() -> void:
	var t: String = Music.now_playing() if Music.has_method("now_playing") else ""
	_now_playing.text = (tr("🎵 Now playing: %s") % t) if t != "" else tr("🎵 No music playing")
	_music_btn.text = tr("▶ Play") if Music.is_paused() else tr("⏸ Pause")
	_music_btn.disabled = t == ""

func _on_music_pause() -> void:
	if drag.moved:
		return
	Music.set_paused(not Music.is_paused())
	_update_now_playing()

func _process(_delta: float) -> void:
	if _now_playing != null and Engine.get_process_frames() % 30 == 0:
		_update_now_playing()  # the next track may start while Options is open

func _open_url(url: String) -> void:
	if drag.moved:
		return
	OS.shell_open(url)

func _open_scene(path: String) -> void:
	if drag.moved:
		return
	get_tree().change_scene_to_file(path)

func _on_contact() -> void:
	if drag.moved:
		return
	OS.shell_open("mailto:%s?subject=%s" % [Brand.CONTACT_EMAIL, (Brand.NAME + " v" + Version.VERSION).uri_encode()])

## Opens an email to us with the app version, the device and the end of the log.
## Nothing is sent until the player presses Send in their own mail app.
func _on_report_bug() -> void:
	if drag.moved:
		return
	var lines := PackedStringArray([
		"%s v%s (build %d)" % [Brand.NAME, Version.VERSION, Version.BUILD_NUMBER],
		"%s %s, %s" % [OS.get_name(), OS.get_version(), OS.get_model_name()],
		"",
		tr("What happened? What did you tap just before?"),
		"", "", "--- log ---",
		_log_tail(1500)])
	var subject := tr("Bug report") + " v" + Version.VERSION
	OS.shell_open("mailto:%s?subject=%s&body=%s" % [Brand.CONTACT_EMAIL, subject.uri_encode(), "\n".join(lines).uri_encode()])

## The last `chars` characters of Godot's log file (debug/file_logging), "" if none.
func _log_tail(chars: int) -> String:
	var path := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	if not FileAccess.file_exists(path):
		return ""
	var t := FileAccess.get_file_as_string(path)
	return t.substr(maxi(0, t.length() - chars))

func _toggle_ratings() -> void:
	if drag.moved:
		return
	_ratings_box.visible = not _ratings_box.visible

func _ratings_text() -> String:
	return "\n".join(PackedStringArray([
		tr("Every game shows its age rating on its page, with the reasons (for example: Cartoon violence)."),
		tr("3+: fine for everyone."),
		tr("7+: mild cartoon violence or mildly scary moments."),
		tr("12+: fantasy violence, horror themes or simulated gambling."),
		tr("16+: realistic violence, blood or strong themes."),
		tr("Ratings answer the same questions as the Google Play (IARC) rating. Options > Safety can lock games above an age or hide kinds of games."),
	]))

func _go_to_hub() -> void:
	if as_overlay:
		_close_overlay()
		return
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")

# ---------- opened over the hub (owner 2026-11-20: menu <-> Options lagged) ----------
# The hub used to be freed on the way in and rebuilt from scratch on the way back
# (~2 s on a PC). Now the hub opens this screen as a layer over itself: back is instant.

## Fades out, then tells the hub (which rebuilds itself only if the look changed).
func _close_overlay() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_STOP   # no taps reach the hub mid-fade
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, OVERLAY_FADE)
	tw.tween_property(self, "position:x", size.x * 0.04, OVERLAY_FADE)
	tw.chain().tween_callback(func():
		closed.emit()
		queue_free())

## Slides in from slightly right, fading up.
func play_open() -> void:
	modulate.a = 0.0
	position.x = size.x * 0.04
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, OVERLAY_FADE)
	tw.tween_property(self, "position:x", 0.0, OVERLAY_FADE)

## A setting that changes how screens are built (text size, theme, language...):
## rebuild this screen in place when it is a layer, else reload the scene as before.
func _reload() -> void:
	if not as_overlay:
		get_tree().reload_current_scene()
		return
	var old_scroll := drag.get_parent() as ScrollContainer if drag != null else null
	var at := old_scroll.scroll_vertical if old_scroll else 0
	for c in get_children():
		remove_child(c)
		c.queue_free()
	pal = Settings.palette()
	_build_ui()
	var new_scroll := drag.get_parent() as ScrollContainer if drag != null else null
	if new_scroll:
		new_scroll.set_deferred("scroll_vertical", at)   # stay where the player was
