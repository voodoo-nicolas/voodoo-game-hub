extends Control

## Options ▸ Safety lock PIN pad (STANDARDS §2 "Safety lock", owner 2026-12-14). A full-screen layer
## over Options: a dim backdrop, a card with a message, 4 dots and a keypad.
##   mode "set":   type a new PIN twice; done(true) after Settings.set_safety_pin().
##   mode "check": type the PIN; done(true) when Settings.check_safety_pin() says it is right.
##                 "Forgot PIN?" opens the grown-up check: a number in words, typed in digits; right =
##                 the PIN is cleared (Safety settings stay) and done(true).
## done(false) = cancelled. The layer frees itself after done.

signal done(ok: bool)

const LEN := 4
const EN_ONES := ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
const EN_TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
const ES_ONES := ["", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve"]
const ES_TENS := ["", "", "veinte", "treinta", "cuarenta", "cincuenta", "sesenta", "setenta", "ochenta", "noventa"]
const ES_TWENTIES := ["veinte", "veintiuno", "veintidós", "veintitrés", "veinticuatro", "veinticinco",
	"veintiséis", "veintisiete", "veintiocho", "veintinueve"]

var mode := "check"
var pal: Dictionary
var _step := "enter"      # enter | confirm | forgot
var _typed := ""
var _first := ""
var _answer := 0
var _msg: Label
var _dots: Label
var _forgot_btn: Button

func setup(how: String, palette: Dictionary) -> Control:
	mode = how
	pal = palette
	return self

func _ready() -> void:
	add_to_group("modal_overlay")   # drag_scroll.gd: the list under it doesn't scroll
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var dim := ColorRect.new()
	dim.color = pal.get("overlay", Color(0, 0, 0, 0.8))
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal.get("card_fill", Color(0.03, 0.06, 0.13))
	sb.border_color = pal.get("accent", Color.ORANGE)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size.x = 420
	card.add_child(col)
	var title := _label("🔒 " + tr("Safety lock"), 30, pal.get("accent", Color.ORANGE))
	col.add_child(title)
	_msg = _label("", 24, pal.get("card_message", Color.WHITE))
	col.add_child(_msg)
	_dots = _label("", 44, pal.get("text", Color.WHITE))
	col.add_child(_dots)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "✓"]:
		var b := _key(k, k == "✓")
		b.pressed.connect(_on_key.bind(k))
		grid.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var cancel := _key(tr("Cancel"), false)
	cancel.custom_minimum_size = Vector2(180, 60)
	cancel.pressed.connect(_finish.bind(false))
	row.add_child(cancel)
	if mode == "check":
		_forgot_btn = _key(tr("Forgot PIN?"), false)
		_forgot_btn.custom_minimum_size = Vector2(180, 60)
		_forgot_btn.pressed.connect(_on_forgot)
		row.add_child(_forgot_btn)
	_show_step()

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _key(text: String, lit: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 72)
	b.add_theme_font_size_override("font_size", 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal.get("accent_fill", Color(0.5, 0.2, 0.06)) if lit else pal.get("off_fill", Color(0.1, 0.1, 0.2))
	sb.border_color = pal.get("accent", Color.ORANGE) if lit else pal.get("off_border", Color.GRAY)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	var fc: Color = pal.get("text", Color.WHITE)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fc)
	return b

func _show_step(note: String = "") -> void:
	var s := ""
	match _step:
		"enter":
			s = tr("Choose a 4-digit PIN.") if mode == "set" else tr("Enter the PIN to change Safety.")
		"confirm":
			s = tr("Type the same PIN again.")
		"forgot":
			s = tr("Grown-up check: type this number in digits.") + "\n" + number_words(_answer, _is_es())
	if note != "":
		s = note + "\n" + s
	var wait := 0
	var st := get_node_or_null("/root/Settings")
	if mode == "check" and _step == "enter" and st != null:
		wait = st.pin_wait_left()
	if wait > 0:
		s = tr("Too many wrong PINs. Try again in %d s.") % wait
	_msg.text = s
	var n := 2 if _step == "forgot" else LEN
	_dots.text = " ".join(_dot_list(n))
	if _forgot_btn != null:
		_forgot_btn.visible = _step == "enter"

func _dot_list(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(_typed[i] if _step == "forgot" and i < _typed.length() else ("●" if i < _typed.length() else "○"))
	return out

func _process(_d: float) -> void:
	# keep the wait message counting down
	if mode == "check" and _step == "enter" and Engine.get_process_frames() % 30 == 0:
		var st := get_node_or_null("/root/Settings")
		if st != null and st.pin_wait_left() > 0:
			_show_step()

func _on_key(k: String) -> void:
	var need := 2 if _step == "forgot" else LEN
	if k == "⌫":
		_typed = _typed.left(maxi(0, _typed.length() - 1))
		_show_step()
		return
	if k == "✓":
		if _typed.length() == need:
			_submit()
		return
	if _typed.length() < need:
		_typed += k
		_show_step()
		if _typed.length() == need:
			_submit.call_deferred()

func _submit() -> void:
	var st := get_node_or_null("/root/Settings")
	var t := _typed
	_typed = ""
	match _step:
		"enter":
			if mode == "set":
				_first = t
				_step = "confirm"
				_show_step()
			elif st != null and st.pin_wait_left() > 0:
				_show_step()
			elif st == null or st.check_safety_pin(t):
				_finish(true)
			else:
				_show_step(tr("Wrong PIN."))
		"confirm":
			if t == _first:
				if st != null:
					st.set_safety_pin(t)
				_finish(true)
			else:
				_step = "enter"
				_show_step(tr("The PINs didn't match. Start again."))
		"forgot":
			if int(t) == _answer:
				if st != null:
					st.clear_safety_pin()
				_finish(true)
			else:
				_answer = _new_answer()
				_show_step(tr("Not quite. Here is another one."))

func _on_forgot() -> void:
	_step = "forgot"
	_typed = ""
	_answer = _new_answer()
	_show_step()

func _new_answer() -> int:
	var n := randi_range(21, 99)
	while n % 10 == 0 or n == _answer:   # always two words ("forty-seven"), never the same twice
		n = randi_range(21, 99)
	return n

func _is_es() -> bool:
	return TranslationServer.get_locale().begins_with("es")

## 21-99 in words (EN "forty-seven", ES "cuarenta y siete").
static func number_words(n: int, es: bool) -> String:
	var t := n / 10
	var o := n % 10
	if es:
		if t == 2:
			return ES_TWENTIES[o]
		return ES_TENS[t] + ("" if o == 0 else " y " + ES_ONES[o])
	return EN_TENS[t] + ("" if o == 0 else "-" + EN_ONES[o])

func _finish(ok: bool) -> void:
	set_process(false)
	done.emit(ok)
	queue_free()
