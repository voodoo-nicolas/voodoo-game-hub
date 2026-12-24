extends ColorRect

## The result card of both modes (STANDARDS §6b.6, §19f; Dec-2026 re-audit): docked in the
## bottom-right corner, no dim, so the town stays in view. The first button is the one boxed
## action; the others are bare text. Also the bare looks the play screens share.

const HomeKit = preload("res://scripts/games/city_defense/home_kit.gd")
const INK := Color("ffcf3a")

var panel: PanelContainer
var slid := false

## `buttons`: [{"text", "action"}...], the main one first.
## `note`: a quiet line over the buttons (out of helps); `on_note`: what a tap on it does.
func _init(title: String, msg: String, buttons: Array, note: String = "", on_note: Callable = Callable()) -> void:
	name = "Result"
	color = Color(0, 0, 0, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the finished game under it can't be played
	set_meta("_tamed", true)   # already docked and see-through: GameInfo's safety net leaves it alone
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.13, 0.93)
	sb.border_color = Color(INK, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size.x = 400
	panel.add_child(box)
	box.add_child(HomeKit.label(title, 34, INK, true, true))
	box.add_child(HomeKit.label(msg, 22, Color(1, 1, 1, 0.92), true, true))
	if note != "":
		var n := HomeKit.label(note, 17, Color(1, 1, 1, 0.75), true)
		n.name = "Note"
		if on_note.is_valid():
			n.mouse_filter = Control.MOUSE_FILTER_STOP
			n.gui_input.connect(_on_note_input.bind(on_note))
		box.add_child(n)
	var foot: HBoxContainer = null
	for i in buttons.size():
		var b := Button.new()
		b.text = buttons[i].text
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(buttons[i].action)
		if i == 0:
			b.name = "Main"
			b.custom_minimum_size = Vector2(0, 74)
			b.add_theme_font_size_override("font_size", 28)
			HomeKit.style_button(b, HomeKit.LIME)
			box.add_child(b)
			foot = HBoxContainer.new()
			foot.alignment = BoxContainer.ALIGNMENT_CENTER
			foot.add_theme_constant_override("separation", 8)
			box.add_child(foot)
		else:
			b.custom_minimum_size = Vector2(0, 64)
			b.add_theme_font_size_override("font_size", 21)
			bare(b, INK)
			foot.add_child(b)

func _on_note_input(event: InputEvent, action: Callable) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		action.call()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.resized.connect(_place)
	resized.connect(_place)
	panel.minimum_size_changed.connect(_shrink)
	_shrink()

## As tall as its text: wrapped lines are measured once the width is known.
func _shrink() -> void:
	panel.reset_size.call_deferred()
	_place.call_deferred()

func _place() -> void:
	var to := size - panel.size - Vector2(16, 14)
	to = Vector2(maxf(8.0, to.x), maxf(8.0, to.y))
	if slid or size.x <= 0.0:
		panel.position = to
		return
	slid = true
	panel.position = to
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.35).set_delay(0.3)

# ---------- shared bare looks ----------

## Bare text button (§19f): no frame in any state, bright when it can be pressed.
static func bare(b: Button, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	HomeKit.bare_button(b, col)
	b.alignment = align as HorizontalAlignment
	b.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.45))
	b.add_theme_color_override("font_focus_color", col.lerp(Color.WHITE, 0.45))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.42))

## The pause button: two drawn bars (an emoji glyph shows as a coloured tile, §20.14).
static func bare_pause(b: Button) -> void:
	b.text = ""
	b.tooltip_text = ""
	b.focus_mode = Control.FOCUS_NONE
	bare(b, INK)
	b.draw.connect(_draw_pause.bind(b))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)

static func _draw_pause(b: Button) -> void:
	var c := b.size / 2.0
	var col := Color.WHITE if b.is_hovered() else Color(1, 1, 1, 0.88)
	for x in [-13.0, 4.0]:
		b.draw_rect(Rect2(c + Vector2(x - 2.0, -18.0), Vector2(13, 36)), Color(0, 0, 0, 0.55))
		b.draw_rect(Rect2(c + Vector2(x, -16.0), Vector2(9, 32)), col)
