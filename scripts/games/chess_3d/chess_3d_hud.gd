extends RefCounted

## Chess 3D: what is drawn round the board during a game, as bare marks (STANDARDS §19f: no boxes).
## SideRow: one army's clock, the pieces it has lost and how far it is ahead. MoveLine: the last moves in
## notation. EvalBar: who stands better (copied from Chess's evaluation bar). The screen (chess_3d_game.gd)
## places them and fills them from the match; they know nothing about the rules.

const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const INK := Color("fff3dc")
const DIM := Color("e6c583")
const ACCENT := Color("e6b04a")
const RED := Color("ff6a5a")
const SHADE := Color(0, 0, 0, 0.75)

## Shared by the parts below (an inner class reaches its neighbours, not the file's own functions).
class T:
	static func clock_text(secs: float, counts_down: bool) -> String:
		var whole := int(ceil(secs)) if counts_down else int(secs)
		if whole >= 3600:
			return "%d:%02d:%02d" % [whole / 3600, (whole / 60) % 60, whole % 60]
		return "%d:%02d" % [whole / 60, whole % 60]

	static func text(c: Control, at: Vector2, words: String, fs: int, ink: Color) -> void:
		var font := c.get_theme_default_font()
		c.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, SHADE)
		c.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)

## One army's line: [clock] fallen pieces [+lead]. `mirror` = from the right edge (the player's own row on a phone).
## In a narrow column (beside the board on a PC) the clock stands over the pieces, which wrap.
class SideRow extends Control:
	var clock := ""              # "" = no clock shown
	var running := false
	var low := false
	var fallen: Array = []       # piece types this army has lost
	var light := true
	var look := {}
	var lead := 0
	var mirror := false
	var show_fallen := true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font := get_theme_default_font()
		var column := size.x < 300.0
		var fs := 34
		var cw := 0.0
		if clock != "":
			cw = font.get_string_size("0:00:00" if clock.length() > 5 else "00:00", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14.0
			var ink := RED if low else (INK if running else Color(DIM, 0.75))
			var tw := font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := 14.0 if not mirror or column else size.x - 14.0 - tw
			T.text(self, Vector2(x, 31.0), clock, fs, ink)
			if running:
				draw_rect(Rect2(x, 37.0, tw, 3.0), Color(ACCENT, 0.9))
		if not show_fallen:
			return
		var list := fallen.duplicate()
		var step := 30.0
		var x0 := 14.0 + (cw if not column else 0.0)
		var y0 := 3.0 if not column or clock == "" else 44.0
		var room := size.x - x0 - 14.0 - (46.0 if lead > 0 else 0.0)
		var per := maxi(1, int(room / step)) if column else 99
		if not column and list.size() > 1:
			step = clampf((room - 32.0) / (list.size() - 1), 12.0, 30.0)
		var last_x := x0
		var last_y := y0
		for i in list.size():
			var dx := (i % per) * step
			var y := y0 + (i / per) * 36.0
			var x := x0 + dx if not mirror or column else size.x - x0 - 32.0 - dx
			Signs.draw(self, list[i], light, Rect2(x, y, 32, 32), look)
			last_x = x + (34.0 if not mirror or column else -44.0)
			last_y = y
		if lead > 0:
			if list.is_empty():
				last_x = x0 if not mirror or column else size.x - x0 - 40.0
			T.text(self, Vector2(last_x, last_y + 26.0), "+%d" % lead, 24, INK)

## The last moves that fit on one line: "12. Nf3 Nc6 13. Bb5". In a column it wraps and shows the last lines.
class MoveLine extends Control:
	var sans: Array = []
	var first_ply := 0           # a game from a set-up position may start with Black
	var empty_text := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func words() -> Array:
		var out: Array = []
		for i in sans.size():
			var ply := first_ply + i
			if ply % 2 == 0:
				out.append("%d." % (ply / 2 + 1))
			elif i == 0:
				out.append("%d..." % (ply / 2 + 1))
			out.append(str(sans[i]))
		return out

	func _draw() -> void:
		var font := get_theme_default_font()
		var fs := 24
		var all := words()
		if all.is_empty():
			if empty_text != "":
				var w := font.get_string_size(empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				T.text(self, Vector2(maxf(8.0, (size.x - w) * 0.5), 26.0), empty_text, fs, Color(DIM, 0.7))
			return
		var lines := maxi(1, int(size.y / 30.0))
		var rows: Array = []          # from the last line up
		var row := ""
		for i in range(all.size() - 1, -1, -1):
			var tryout: String = str(all[i]) + (" " + row if row != "" else "")
			if font.get_string_size(tryout, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 16.0 and row != "":
				rows.append(row)
				if rows.size() >= lines:
					row = ""
					break
				row = str(all[i])
			else:
				row = tryout
		if row != "" and rows.size() < lines:
			rows.append(row)
		rows.reverse()
		for k in rows.size():
			var w := font.get_string_size(rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := (size.x - w) * 0.5 if lines == 1 else 8.0
			T.text(self, Vector2(maxf(8.0, x), 26.0 + k * 30.0), rows[k], fs, INK if k == rows.size() - 1 else Color(DIM, 0.85))

## Who stands better: White's share from the left (from the right when Black sits at the bottom), with the number
## at the leading side. Copied from Chess.
class EvalBar extends Control:
	var score := 0.0
	var mate := 0
	var over := 99               # after the game: the winner (1 / -1 / 0 draw); 99 = still playing
	var flipped := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var frac: float
		var text: String
		if over != 99:
			frac = 0.5 + 0.5 * over
			text = "1-0" if over == 1 else ("0-1" if over == -1 else "½-½")
		elif mate != 0:
			frac = 1.0 if mate > 0 else 0.0
			text = "M1"
		else:
			frac = 0.5 + clampf(score, -8.0, 8.0) / 16.0
			text = ("+%.1f" % score) if score >= 0.05 else ("%.1f" % score if score <= -0.05 else "0.0")
		if over == 99:
			frac = clampf(frac, 0.03, 0.97)  # a sliver of the losing side always shows
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.08, 0.09, 0.85))
		var w: float = size.x * frac
		var white_rect := Rect2(Vector2(size.x - w, 0), Vector2(w, size.y)) if flipped else Rect2(Vector2.ZERO, Vector2(w, size.y))
		draw_rect(white_rect, Color(0.94, 0.92, 0.88))
		draw_line(Vector2(size.x / 2.0, 0), Vector2(size.x / 2.0, size.y), Color(0.85, 0.3, 0.2, 0.7), 2.0)
		var font := get_theme_default_font()
		var fs := int(maxf(12.0, size.y * 0.75))
		var white_ahead: bool = (mate > 0) or (mate == 0 and score >= 0.0)
		var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var on_left: bool = white_ahead != flipped
		var x: float = 6.0 if on_left else size.x - tw - 6.0
		draw_string(font, Vector2(x, size.y / 2.0 + font.get_ascent(fs) * 0.38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(0.1, 0.1, 0.1) if white_ahead else Color(0.95, 0.93, 0.88))
