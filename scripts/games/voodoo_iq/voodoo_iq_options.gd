extends "res://scripts/games/voodoo_iq/home_kit.gd"

## The hub's one Options menu (STANDARDS §7) for IQ Test. This game has screens of its own instead of the
## shared Landing kit, so only the kit's Options page is used: folding sections, the same rows and words as in
## every other game. It lies over the whole screen while open and is empty otherwise.
##   open(over_landing, section)   over_landing: from the brain screen (Home, language, account, the test's own
##                                 choices); else over the pause card (‹ Back, none of those)
## cfg "display" / "social": func(body), the game's own rows in those two sections.

signal closed

var _own: Callable   # cfg "options": the test's own choices, shown over the brain screen only

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_own = cfg.get("options", Callable())
	_load_prefs()
	home = Control.new()   # stand-ins for the kit's Landing and pause menu: the page asks which one it lies on
	pause_overlay = Control.new()
	for c in [home, pause_overlay]:
		c.visible = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	var songs := Timer.new()   # the song title pop-up and "play less / never"
	songs.wait_time = 0.5
	songs.autostart = true
	songs.timeout.connect(_song_watch)
	add_child(songs)

func open(over_landing: bool, section: String = "") -> void:
	home.visible = over_landing
	pause_overlay.visible = not over_landing
	if over_landing:
		cfg["options"] = _own
	else:
		cfg.erase("options")
	_show_options(section)
	for s in _opt_secs:
		if s.key == section:   # opened straight at one section: bring it to the top once it has its place
			for i in 2:
				await get_tree().process_frame
			_opt_scroll_to(s.head)
			return

func is_open() -> bool:
	return _any_overlay_open()

func close() -> void:
	_close_overlays()

func _show_options(open_at: String = "") -> void:
	super(open_at)
	_opt_overlay.tree_exited.connect(_on_page_gone)

func _on_page_gone() -> void:
	if not is_inside_tree() or _any_overlay_open():
		return
	home.visible = false
	pause_overlay.visible = false
	closed.emit.call_deferred()

## The test's own section again after a pick, where the player is looking.
func refill() -> void:
	for s in _opt_secs:
		if s.key == "game" and is_instance_valid(s.box):
			for c in s.box.get_children():
				s.box.remove_child(c)
				c.queue_free()
			cfg.options.call(s.box)

func _opt_display(box: Control) -> void:
	super(box)
	if cfg.has("display"):
		cfg.display.call(box)

func _opt_social(box: Control) -> void:
	super(box)
	if cfg.has("social"):
		cfg.social.call(box)

# The test pauses and leaves by itself.
func pause() -> void:
	pass

func resume_play() -> void:
	pass

func go_hub() -> void:
	pass
