extends Control

## The store's one screen: a card over whatever is showing, built and styled like the hub's own
## dialogs (neon card, Settings.palette()), sized from the viewport.
##
## Two tiers (owner 2026-12-23, app 0.53.0): it sells ONE thing, the hub subscription (Play's
## 15-day trial, then the intro price, then the full price; the numbers come from Play).
## Never shown at launch: it opens when a player taps something locked.
##   a game      -> its demo is over / a locked part was tapped (Store.demo(id))
##   {} (no game) -> Options' Membership, or a subscriber extra tapped in a free game
## When the purchase is verified the card closes and `on_allowed` runs.

const Brand = preload("res://scripts/common/brand.gd")

var game: Dictionary
var on_allowed: Callable
var pal: Dictionary
var box: VBoxContainer
var status_label: Label
var _buttons: Array = []
var _later: Button
var _center: CenterContainer
var _panel: PanelContainer
var _done: bool = false
var _waiting: bool = false   # Google Play has the purchase: the buttons stay off until it answers

func _init(for_game: Dictionary, allowed: Callable = Callable()) -> void:
	game = for_game
	on_allowed = allowed

## A game's own first line for the card, shown once (already translated): the game sets it with
## get_tree().set_meta("hub_card_note", ...) right before it opens the card (Camera Hunter: "more tomorrow").
const NOTE_META := "hub_card_note"
var _note := ""

func _ready() -> void:
	if get_tree().has_meta(NOTE_META):
		_note = str(get_tree().get_meta(NOTE_META))
		get_tree().remove_meta(NOTE_META)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 200   # some games raise their Landing (DEATH: 10): the card would open unseen behind it
	add_to_group("modal_overlay")  # the hub list behind doesn't drag-scroll
	pal = Settings.palette()
	Store.changed.connect(_on_store_changed)
	Store.purchase_failed.connect(_on_failed)
	_build()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	_buttons.clear()
	_waiting = false
	var dim := ColorRect.new()
	dim.color = pal.overlay
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal.card_fill
	sb.border_color = pal.accent
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.shadow_color = Color(pal.accent, 0.45 * float(pal.glow))
	sb.shadow_size = 22
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	_center = center
	_panel = panel
	panel.resized.connect(_fit)
	var view := get_viewport_rect().size
	var wide := view.x > view.y   # games in landscape: a wide, low card

	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8 if wide else 16)
	box.custom_minimum_size = Vector2(minf(860.0 if wide else 560.0, view.x - 80.0), 0)
	panel.add_child(box)

	var a: Dictionary = Store.access(game) if not game.is_empty() else {"state": "hub"}
	var title := Lang.pick(game, "title") if not game.is_empty() else ""

	if not game.is_empty():
		if not wide:
			_label(str(game.get("icon", "🎮")), 64, pal.text)
		_label(title, 40, pal.accent)

	if Store.is_subscribed():
		_label(tr("You're a member. Thanks for supporting %s!") % Brand.NAME, 28, pal.card_message)
		_button(tr("Manage subscription"), "link", Store.manage_subscription)
	elif not game.is_empty() and Store.FULL.has(str(a.state)):
		_label(tr("You have the full game."), 28, pal.card_message)
	else:
		if game.is_empty():
			_label("⭐ " + Brand.NAME, 40, pal.accent)
		else:
			_label(tr("This part is in the full game.") if _note == "" else _note, 28, pal.card_message)
		_offer()

	status_label = _label("", 24, pal.update)
	status_label.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var restore := _button(tr("Restore purchases"), "", _restore, row)
	restore.add_theme_font_size_override("font_size", 22)
	var later := _button(tr("Not now"), "", _close, row)
	later.add_theme_font_size_override("font_size", 22)
	_later = later

## Never taller than the screen: a card that would not fit shrinks, so its last row stays in reach.
func _fit() -> void:
	if not is_instance_valid(_panel) or _panel.size.y <= 0.0:
		return
	var view := get_viewport_rect().size
	var k := minf(1.0, (view.y - 24.0) / _panel.size.y)
	_center.scale = Vector2(k, k)
	_center.position = (view - _center.size * k) / 2.0

## What the subscription opens, its button, and Play's terms under it.
func _offer() -> void:
	_label(tr("The subscription opens the full version of %d games, with more helps and extras in some of the free ones.") % Store.full_count(), 24, pal.card_message)
	var hub_trial := Store.hub_trial_days()
	var go := tr("▶ Start %d-day free trial") % hub_trial if hub_trial > 0 else tr("⭐ Subscribe")
	if Auth.is_logged_in():
		_button(go, "update", _subscribe)
	elif _can_leave():
		_label(tr("Sign in first, so your purchase follows you to every device."), 22, pal.text_dim)
		_button(tr("Sign In"), "ready", _sign_in)
	else:   # over a run in play: signing in would throw it away
		_label(tr("Sign in first: hub → ⚙ Options → Account."), 22, pal.text_dim)
	_label(Store.subscription_terms(), 22, pal.text_dim)
	if hub_trial > 0:
		_label(tr("%d-day free trial, ends %s. You won't be charged if you cancel before then.") % [
				hub_trial, Store.trial_end_text(hub_trial)], 20, pal.text_dim)
	_label(tr("Renews monthly. Cancel any time in Google Play."), 20, pal.text_dim)
	if not Store.can_buy():
		_label(tr("Purchases work in the Play Store version of %s.") % Brand.NAME, 22, pal.update)

## May the card leave for the sign-in screen? From the hub, and from a game's own lock (those are
## tapped in its menus); not from a helps offer, which can sit over a run in play.
func _can_leave() -> bool:
	var scene := get_tree().current_scene
	return not game.is_empty() or (scene != null and scene.scene_file_path.begins_with("res://scenes/hub/"))

# ---------- actions ----------

func _subscribe() -> void:
	_busy(tr("Waiting for Google Play..."))
	Store.subscribe()

func _restore() -> void:
	_busy(tr("Checking your purchases..."))
	Store.restore()

func _sign_in() -> void:
	get_tree().paused = false   # a game may have paused itself behind the card
	get_tree().change_scene_to_file("res://scenes/account/account.tscn")

func _on_store_changed() -> void:
	if _done:
		return
	if not game.is_empty() and not Store.demo(str(game.get("id", ""))):
		_open_game()
	elif _waiting:
		if Store.is_subscribed():
			_build()
	else:
		_build()   # Play's own prices just arrived, or the account changed

func _on_failed(message: String) -> void:
	_show(message)

func _open_game() -> void:
	if _done:
		return
	_done = true
	queue_free()
	if on_allowed.is_valid():
		on_allowed.call()

func _close() -> void:
	_done = true
	queue_free()

## Buttons off while Google Play (or a restore) works, except "Not now". Until 2026-12-24 the
## status line switched them straight back on.
func _busy(text: String) -> void:
	_waiting = true
	for b in _buttons:
		b.disabled = b != _later
	_status(text)

## The answer: "" = the player backed out of Google's sheet, just re-enable.
func _show(text: String) -> void:
	_waiting = false
	for b in _buttons:
		b.disabled = false
	_status(text)

func _status(text: String) -> void:
	status_label.text = text
	status_label.visible = text != ""

# ---------- building blocks ----------

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l

## A neon button in a palette colour ("" = the quiet outline style).
func _button(text: String, color_key: String, action: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(0, 72 if color_key != "" else 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 28)
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var color: Color = pal[color_key] if color_key != "" else pal.text_dim
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(color, 0.22 if state == "pressed" else 0.12) if color_key != "" else Color(0, 0, 0, 0)
		s.border_color = Color(color, 0.4 if state == "disabled" else 1.0)
		s.set_border_width_all(2)
		s.set_corner_radius_all(16)
		s.shadow_color = Color(color, 0.35 * float(pal.glow)) if color_key != "" else Color(0, 0, 0, 0)
		s.shadow_size = 10
		s.content_margin_left = 16
		s.content_margin_right = 16
		b.add_theme_stylebox_override(state, s)
	b.add_theme_color_override("font_color", pal.text)
	b.add_theme_color_override("font_disabled_color", Color(pal.text, 0.4))
	b.pressed.connect(action)
	(parent if parent else box).add_child(b)
	_buttons.append(b)
	return b
