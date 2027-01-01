extends RefCounted

## Menu styles: six Landing layouts from docs/MENU_STYLES.md (owner 2026-11-13: "so the menus
## aren't all alike"), with a big, bold, many-coloured title in the game's own font.
##
## GENERATED COPY: `python tools/hub.py sync` copies tools/templates/menu_styles.gd to
## scripts/games/<id>/menu_styles.gd for every game whose scripts mention it, so each pack
## carries its own copy and runs on any app version (like home_kit.gd, N7). Edit the template.
## Self-contained on purpose: it needs no other landing style file and no effects helper.
##
## A game opts in through the kit's cfg:
##     const MenuStyles = preload("res://scripts/games/<id>/menu_styles.gd")
##     HomeKit.new({..., "landing": "slabs", "landing_style": MenuStyles, ...})
## The kit then builds the Landing through `build()` instead of its stacked buttons. Same actions
## in the same order (STANDARDS §3, MENU_STYLES §0.1): T1 Resume / Quick Play / ways to play,
## T2 ❓ 🏆 🏅 📊 ⚙, T3 ← Hub (N1: only here). Only the layout changes.
##
## Styles (MENU_STYLES.md):
##   "ghost"     S1 Corner Ghost: title top-left, plain text rows, hexagon icons top-right, art right
##   "ring"      S2 Center Ring: centred title and rows inside a faint ring, the chosen row gold and big
##   "rail"      S3 Rail List: two-tone title, every action a flush-left row, one glowing box
##   "monument"  S4 Monument: a huge title, two or three small rows under it, the art huge at the right
##   "slabs"     S6 Stone Slabs: chunky tapered slab buttons, centred; icons in the corners, mascot
##   "cinema"    S7 Diegetic Cinema: black bars, a drifting scene, tiny caps rows bottom-left
##   "split"     S8 Diagonal Split: a bold slanted colour band holds the title; slanted tab buttons
##   "marquee"   S9 Arcade Marquee: the title in a sign of chasing bulbs, neon pill buttons, round tokens
##   "bento"     S10 Bento Grid: one big Play tile and smaller coloured tiles, like a lunch box
##   "stickers"  S11 Sticker Board: tilted die-cut stickers with thick outlines on a dotted board
## Second set (owner's "Menu2" folder, 2026-11-30; layouts only, every shape drawn in code):
##   "crest"     S12 Filigree Crest: a big centred title between drawn flourishes, small caps rows,
##               the chosen row framed by two diamonds; mist and light shafts
##   "holo"      S13 Holo Panel: a cut-corner hologram frame holding slanted bars (the chosen one
##               amber), chip icons in a side column, scanlines, a glowing projector pad
##   "ransom"    S14 Cut-out: every title letter on its own tilted paper tile, a red / pale diagonal
##               split, tilted black slabs (the chosen one red)
##   "tavern"    S15 Tavern Board: wood planks, a parchment board of framed buttons, candle glow
##   "brass"     S16 Brass Plaque: a riveted badge for the title, dark plaques with gold rims,
##               slow-turning gears either side
##   "stagger"   S17 Staircase: rows step down and right, each smaller; the chosen one is a bar
##               from the left edge; plate columns with leader lines; a bottom bar of chip icons
##   "diamond"   S18 Diamond Tree: rows are diamonds on a zig-zag line tree, label beside each,
##               small diamond icons, hero art at the side
##   "scroll"    S5 Ornate Scroll (built 2026-12-18): centred title between flourishes, a left-aligned list
##               with a hairline under each label, the picked one a lit diamond, a gold rail on the left,
##               icons over a bottom ornament, hero art on the right
## (The orb Landing file's "list" layout is an older take on S5, Tarot only; never write that file's name here:
## sync would copy it into every game that names it.)
##
## cfg (all optional):
##   "title_font": "res://games/<id>/title.ttf"   the title's font (falls back to the theme font when a
##                                                 letter of the translated title is missing)
##   "title_colors": [Color, ...]   letters cycle through these (default: accent + white)
##   "title_scale": 0.8 / "title_dx": 60   (ghost) a smaller title, moved right
##   "title_outline": Color         thick outline under the letters (default near-black)
##   "menu_font": true              the buttons use the title font too
##   "hide_title": true             no big title (the art already shows the name)
##   "cover": true                  (slabs) the logo drawing is a 4:3 cover picture across the top in
##                                  the title's place (pair with "hide_title"); "cover_badge": a
##                                  Callable returning a Control set on the cover's top-right corner
##   "menu_color": Color            the highlight colour (default the kit accent)
##   "landing_colors": [top, bottom]  the backdrop gradient
##   "landing_stars": 60            how many stars in the backdrop (style default otherwise)
##   "landing_art": true            show the game's cfg "art" picture over the gradient (dimmed;
##                                  "landing_art_alpha": 0.45). 2026-12-23: on by default when cfg
##                                  names "art" (Minesweeper and Snake named a picture that never
##                                  showed); "landing_art": false keeps the picture off.
##   "art_title": [top, bottom]     the band of the picture (fractions of its height) holding a title
##                                  painted in the art: while that band is whole on screen the text
##                                  title hides (not Marquee / Brass: theirs sits in a drawn sign) and
##                                  Corner Ghost starts its rows under it
## The game's cfg "logo" drawing is the hero art (big in "monument" / "cinema", a mascot in "slabs").

const STYLES := ["ghost", "ring", "rail", "monument", "scroll", "slabs", "cinema", "split", "marquee", "bento", "stickers",
	"crest", "holo", "ransom", "tavern", "brass", "stagger", "diamond"]

static func build(kit, home: Control) -> Control:
	var st := str(kit.cfg.get("landing", ""))
	if not st in STYLES:
		return null
	var node := MenuLanding.new(kit, st)
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

## The kit calls this inside ⚙ Options: nothing extra here (motion obeys user://fx.json "reduce",
## which the Options of any orb/list Landing sets).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## ---------- the big title: one colour per letter, outline, shadow, a gentle bob ----------

class BigTitle extends Control:
	var text := ""
	var font: Font
	var colors: Array = []
	var outline := Color(0.02, 0.02, 0.06)
	var align := HORIZONTAL_ALIGNMENT_LEFT
	var t := 0.0
	var bob := true
	var tiles := false            # S14: each letter on its own tilted paper tile
	var _lines: PackedStringArray = []
	var _fs := 40

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_fit)

	func _w(s: String, fs: int) -> float:
		return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fs * 0.14

	## The biggest size at which the title fits the box: one line, or two if that is bigger.
	func _fit() -> void:
		if font == null or size.x < 10.0 or size.y < 10.0:
			return
		var best_fs := 8
		var best: PackedStringArray = [text]
		var options: Array = [PackedStringArray([text])]
		var words := text.split(" ")
		if words.size() > 1:
			var best_split := PackedStringArray()
			var best_w := INF
			for i in range(1, words.size()):
				var a := " ".join(words.slice(0, i))
				var b := " ".join(words.slice(i))
				var w := maxf(_w(a, 40), _w(b, 40))
				if w < best_w:
					best_w = w
					best_split = PackedStringArray([a, b])
			options.append(best_split)
		for lines in options:
			var lo := 8
			var hi := 400
			while lo < hi:
				var mid := (lo + hi + 1) / 2
				var ok := float(lines.size()) * font.get_height(mid) * 0.92 <= size.y
				for l in lines:
					ok = ok and _w(l, mid) <= size.x
				if ok:
					lo = mid
				else:
					hi = mid - 1
			if lo > best_fs:
				best_fs = lo
				best = lines
		_fs = best_fs
		_lines = best
		queue_redraw()

	## Height actually used (the box may be taller than the letters).
	func used_height() -> float:
		return float(_lines.size()) * font.get_height(_fs) * 0.92 if font else 0.0

	## The letter's own ink round its baseline point (the font's line height is much taller than most letters).
	func _ink(ch: String) -> Rect2:
		var ts := TextServerManager.get_primary_interface()
		var cp := ch.unicode_at(0)
		var key := Vector2i(_fs, 0)
		for rid in font.get_rids():
			if ts.font_has_char(rid, cp):
				var g := ts.font_get_glyph_index(rid, _fs, cp, 0)
				var sz := ts.font_get_glyph_size(rid, key, g)
				if sz.x > 0.0 and sz.y > 0.0:
					return Rect2(ts.font_get_glyph_offset(rid, key, g), sz)
				break
		return Rect2(0.0, -font.get_ascent(_fs), font.get_char_size(cp, _fs).x, font.get_height(_fs))

	## Top (x) and bottom (y) of the drawn letters as they stand on the menu, tilt included, counting only the
	## letters between x0 and x1. No letter there: (INF, -INF). Walks the letters the way _draw does.
	func ink_span(x0 := -INF, x1 := INF) -> Vector2:
		var out := Vector2(INF, -INF)
		if font == null:
			return out
		var lh := font.get_height(_fs) * 0.92
		var asc := font.get_ascent(_fs)
		var xf := get_transform()
		for li in _lines.size():
			var line: String = _lines[li]
			var x := 0.0
			if align == HORIZONTAL_ALIGNMENT_CENTER:
				x = (size.x - _w(line, _fs)) * 0.5
			elif align == HORIZONTAL_ALIGNMENT_RIGHT:
				x = size.x - _w(line, _fs)
			for i in line.length():
				var adv := font.get_char_size(line.unicode_at(i), _fs).x
				if line[i] != " ":
					var r: Rect2
					if tiles:   # the paper tile, a little tilted itself, and its shadow
						var pad := _fs * 0.06
						r = Rect2(-pad, -asc * 0.86 - pad, adv + pad * 2.0, asc * 0.98 + pad * 2.0)
						r = r.grow_individual(r.size.y * 0.065, r.size.x * 0.065, r.size.y * 0.065, r.size.x * 0.065 + _fs * 0.05)
					else:       # the letter, its outline and its shadow
						r = _ink(line[i]).grow(float(maxi(4, int(_fs * 0.12))))
						r = r.grow_individual(0.0, 0.0, _fs * 0.05, _fs * 0.07)
					if bob:
						r = r.grow_individual(0.0, _fs * 0.035, 0.0, _fs * 0.035)
					r.position += Vector2(x, float(li) * lh + asc)
					r = xf * r
					if r.end.x > x0 and r.position.x < x1:
						out = Vector2(minf(out.x, r.position.y), maxf(out.y, r.end.y))
				x += adv
		return out

	func _draw() -> void:
		if font == null or _lines.is_empty():
			return
		var lh := font.get_height(_fs) * 0.92
		var asc := font.get_ascent(_fs)
		var ol := maxi(4, int(_fs * 0.12))
		var k := 0
		for li in _lines.size():
			var line: String = _lines[li]
			var lw := _w(line, _fs)
			var x := 0.0
			if align == HORIZONTAL_ALIGNMENT_CENTER:
				x = (size.x - lw) * 0.5
			elif align == HORIZONTAL_ALIGNMENT_RIGHT:
				x = size.x - lw
			var y := float(li) * lh + asc
			for i in line.length():
				var ch := line.substr(i, 1)
				var adv := font.get_char_size(line.unicode_at(i), _fs).x
				if ch == " ":
					x += adv
					continue
				var dy := sin(t * 2.2 + float(k) * 0.55) * _fs * 0.035 if bob else 0.0
				var p := Vector2(x, y + dy)
				var c: Color = colors[k % colors.size()] if not colors.is_empty() else Color.WHITE
				if tiles:
					_tile_char(ch, p, adv, asc, c, k)
					x += adv
					k += 1
					continue
				draw_char_outline(font, p + Vector2(_fs * 0.05, _fs * 0.07), ch, _fs, ol, Color(0, 0, 0, 0.55))
				draw_char_outline(font, p, ch, _fs, ol, outline)
				draw_char(font, p, ch, _fs, c)
				draw_char(font, p + Vector2(0, -_fs * 0.02), ch, _fs, Color(c.lightened(0.45), 0.35))
				x += adv
				k += 1


	## S14: the letter on a tilted paper tile; dark letters on light tiles, light on dark.
	func _tile_char(ch: String, p: Vector2, adv: float, asc: float, fill: Color, k: int) -> void:
		var pad := _fs * 0.06
		var r := Rect2(p.x - pad, p.y - asc * 0.86 - pad, adv + pad * 2.0, asc * 0.98 + pad * 2.0)
		var c := r.get_center()
		draw_set_transform(c + Vector2(_fs * 0.04, _fs * 0.05), sin(float(k) * 1.7) * 0.13, Vector2.ONE)
		draw_rect(Rect2(-r.size * 0.5, r.size), Color(0, 0, 0, 0.5))
		draw_set_transform(c, sin(float(k) * 1.7) * 0.13, Vector2.ONE)
		draw_rect(Rect2(-r.size * 0.5, r.size), fill)
		draw_rect(Rect2(-r.size * 0.5, r.size), Color(0.03, 0.03, 0.03), false, maxf(2.0, _fs * 0.03))
		var ink := Color(0.05, 0.05, 0.05) if fill.get_luminance() > 0.55 else Color.WHITE
		draw_char(font, p - c, ch, _fs, ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## ---------- the backdrop: gradient, stars, bokeh, hills, rays, ring, letterbox ----------

class Backdrop extends Control:
	var top := Color("0a0d24")
	var bottom := Color("1b1450")
	var accent := Color.WHITE
	var stars := 0
	var bokeh := 0
	var hills := false
	var rays := false
	var ring := Rect2()           # a faint circle (S1 arc, S2 ring); size 0 = none
	var ring_color := Color.WHITE
	var bars := 0.0               # letterbox bar height (S7)
	var drift := false            # stars drift sideways (S7 scene)
	var band := PackedVector2Array()   # S8: the slanted colour band
	var band_color := Color.WHITE
	var bulbs := Rect2()          # S9: chasing bulbs around this rect
	var bulb_color := Color.WHITE
	var dots := false             # S11: a dotted board
	var deco := ""                # S12-S18: the style's own drawn scenery (see _draw_deco)
	var deco_rect := Rect2()      # the style's panel / title box
	var deco_rect2 := Rect2()     # a second box (S16 title badge, S18 emblem)
	var deco_lines := PackedVector2Array()   # line pairs (S17 leaders, S18 tree)
	var deco_pts := PackedVector2Array()     # points (S17 plate columns: x, top / bottom)
	var t := 0.0
	var _seed: Array = []
	var _blob: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blob = _make_blob()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 160:
			_seed.append(Vector4(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		resized.connect(queue_redraw)

	func _make_blob() -> Texture2D:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tx := GradientTexture2D.new()
		tx.gradient = g
		tx.fill = GradientTexture2D.FILL_RADIAL
		tx.fill_from = Vector2(0.5, 0.5)
		tx.fill_to = Vector2(1.0, 0.5)
		tx.width = 64
		tx.height = 64
		return tx

	func _draw() -> void:
		var W := size.x
		var H := size.y
		var n := 24
		for i in n:
			var a := float(i) / float(n)
			draw_rect(Rect2(0, H * a, W, H / float(n) + 1.0), top.lerp(bottom, a))
		if rays:
			var c := Vector2(W * 0.78, H * 0.1)
			for i in 9:
				var ang := -0.3 + float(i) * 0.33
				var d := Vector2(cos(ang + PI * 0.5), sin(ang + PI * 0.5))
				var side := Vector2(-d.y, d.x)
				var L := maxf(W, H) * 1.4
				draw_colored_polygon(PackedVector2Array([c, c + d * L + side * L * 0.07, c + d * L - side * L * 0.07]),
					Color(accent, 0.05 if i % 2 == 0 else 0.025))
		for i in bokeh:
			var s: Vector4 = _seed[i]
			var r := (0.04 + s.z * 0.1) * maxf(W, H)
			var cc := Color(accent.lerp(Color(1, 0.75, 0.4), s.w), 0.08 + s.w * 0.1)
			draw_texture_rect(_blob, Rect2(s.x * W - r, s.y * H - r, r * 2.0, r * 2.0), false, cc)
		for i in mini(stars, _seed.size()):
			var s: Vector4 = _seed[i]
			var x := s.x * W
			if drift:
				x = fposmod(x - t * (8.0 + s.z * 30.0), W)
			var tw := 0.55 + 0.45 * sin(t * (1.0 + s.w * 2.0) + s.z * 9.0)
			var sz := 1.0 + s.z * 2.2
			draw_rect(Rect2(x, s.y * H, sz, sz), Color(1, 1, 1, (0.25 + s.w * 0.6) * tw))
		if ring.size.x > 0.0:
			var c2 := ring.get_center()
			var r2 := ring.size.x * 0.5
			draw_arc(c2, r2, 0, TAU, 96, Color(ring_color, 0.22), 2.0, true)
			draw_arc(c2, r2 * 0.93, 0, TAU, 96, Color(ring_color, 0.1), 1.0, true)
		if hills:
			for layer in 3:
				var pts := PackedVector2Array()
				var base := H * (0.78 + 0.07 * float(layer))
				var amp := H * (0.08 - 0.02 * float(layer))
				pts.append(Vector2(0, H))
				for i in 13:
					var x := W * float(i) / 12.0
					pts.append(Vector2(x, base - amp * (0.5 + 0.5 * sin(float(i) * (1.3 + layer * 0.7) + layer * 2.0))))
				pts.append(Vector2(W, H))
				draw_colored_polygon(pts, bottom.darkened(0.25 + 0.2 * float(layer)).lerp(accent, 0.08))
		if dots:
			var step := 26.0
			var y := step * 0.5
			var row := 0
			while y < H:
				var x := step * (0.25 if row % 2 == 0 else 0.75)
				while x < W:
					draw_rect(Rect2(x - 1.5, y - 1.5, 3.0, 3.0), Color(1, 1, 1, 0.09))
					x += step
				y += step
				row += 1
		if band.size() >= 3:
			draw_colored_polygon(band, band_color)
			draw_line(band[3], band[2], band_color.lightened(0.5), 6.0)
		if bulbs.size.x > 0.0:
			var r := bulbs
			var per := (r.size.x + r.size.y) * 2.0
			var nb := int(per / 26.0)
			var bs := 11.0
			for i in nb:
				var d := per * float(i) / float(nb)
				var p := Vector2()
				if d < r.size.x:
					p = r.position + Vector2(d, 0)
				elif d < r.size.x + r.size.y:
					p = r.position + Vector2(r.size.x, d - r.size.x)
				elif d < r.size.x * 2.0 + r.size.y:
					p = r.end - Vector2(d - r.size.x - r.size.y, 0)
				else:
					p = Vector2(r.position.x, r.end.y - (d - r.size.x * 2.0 - r.size.y))
				var on := (i + int(t * 6.0)) % 3 == 0
				var c := bulb_color if on else bulb_color.darkened(0.55)
				if on:
					draw_texture_rect(_blob, Rect2(p - Vector2(bs, bs) * 1.4, Vector2(bs, bs) * 2.8), false, Color(c, 0.4))
				draw_rect(Rect2(p - Vector2(bs, bs) * 0.35, Vector2(bs, bs) * 0.7), c)
		if bars > 0.0:
			draw_rect(Rect2(0, 0, W, bars), Color.BLACK)
			draw_rect(Rect2(0, H - bars, W, bars), Color.BLACK)
		if deco != "":
			_draw_deco(W, H)

	## A gear: a toothed polygon and a hub hole (S16).
	func _gear(c: Vector2, r: float, teeth: int, rot: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in teeth * 4:
			var a := rot + float(i) * TAU / float(teeth * 4)
			var rr := r if (i % 4) in [1, 2] else r * 0.82
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, col)
		draw_arc(c, r * 0.6, 0, TAU, 32, col.lightened(0.25), maxf(2.0, r * 0.06), true)
		draw_circle(c, r * 0.22, top.darkened(0.3))

	## A filigree flourish: a line with curls at both ends and a diamond in the middle (S12).
	func _flourish(cx: float, y: float, half: float, col: Color, up: bool) -> void:
		var curl := clampf(half * 0.09, 6.0, 22.0)
		var sgn := -1.0 if up else 1.0
		draw_line(Vector2(cx - half + curl * 2.0, y), Vector2(cx - curl * 1.4, y), col, 2.0, true)
		draw_line(Vector2(cx + curl * 1.4, y), Vector2(cx + half - curl * 2.0, y), col, 2.0, true)
		draw_arc(Vector2(cx - half + curl, y + sgn * curl * 0.0), curl, PI * 0.0, PI * 1.6 * sgn, 16, col, 2.0, true)
		draw_arc(Vector2(cx + half - curl, y), curl, PI, PI + PI * 1.6 * -sgn, 16, col, 2.0, true)
		var d := curl * 0.9
		draw_colored_polygon(PackedVector2Array([Vector2(cx, y - d), Vector2(cx + d, y), Vector2(cx, y + d), Vector2(cx - d, y)]), col)
		for k in [-1.0, 1.0]:
			draw_arc(Vector2(cx + k * half * 0.45, y + sgn * curl * 0.7), curl * 0.7, 0, TAU, 14, Color(col, 0.6), 1.5, true)

	func _cut_poly(r: Rect2, cut: float) -> PackedVector2Array:
		return PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - cut),
			r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + cut)])

	func _draw_deco(W: float, H: float) -> void:
		match deco:
			"scroll":   # S5: flourishes round the title, a left rail with diamond end-caps, a bottom ornament
				var gold := Color(accent.lerp(Color("f2d68a"), 0.6), 0.9)
				var r := deco_rect
				if r.size.x > 0.0:
					_flourish(r.get_center().x, r.position.y - 8.0, r.size.x * 0.28, gold, true)
					_flourish(r.get_center().x, r.end.y + 10.0, r.size.x * 0.42, gold, false)
				if deco_lines.size() >= 2:   # [rail top, rail bottom, ornament left, ornament right]
					var a := deco_lines[0]
					var b := deco_lines[1]
					draw_line(a, b, Color(gold, 0.55), 1.5, true)
					for p in [a, b]:
						var d := 6.0
						draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), gold)
				if deco_lines.size() >= 4:
					var l := deco_lines[2]
					var rr := deco_lines[3]
					var mid := (l + rr) * 0.5
					draw_line(l, mid - Vector2(12, 0), Color(gold, 0.6), 1.5, true)
					draw_line(mid + Vector2(12, 0), rr, Color(gold, 0.6), 1.5, true)
					var d2 := 7.0
					draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -d2), mid + Vector2(d2, 0), mid + Vector2(0, d2), mid + Vector2(-d2, 0)]), gold)
			"crest":
				for i in 5:   # soft vertical light shafts
					var x := W * (0.2 + 0.15 * float(i))
					var w := W * (0.05 + 0.03 * float(i % 2))
					var a := 0.035 + 0.02 * sin(t * 0.4 + float(i))
					draw_rect(Rect2(x - w * 0.5, 0, w, H * 0.75), Color(accent.lerp(Color.WHITE, 0.6), a))
				var r := deco_rect
				if r.size.x > 0.0:
					var col := Color(accent.lerp(Color.WHITE, 0.55), 0.9)
					_flourish(r.get_center().x, r.position.y - 10.0, r.size.x * 0.32, col, true)
					_flourish(r.get_center().x, r.end.y + 12.0, r.size.x * 0.46, col, false)
			"holo":
				var r := deco_rect
				var cyan := accent
				if r.size.x > 0.0:
					var cut := minf(r.size.x, r.size.y) * 0.08
					var poly := _cut_poly(r, cut)
					draw_colored_polygon(poly, Color(cyan, 0.07))
					var outline := poly.duplicate()
					outline.append(poly[0])
					draw_polyline(outline, Color(cyan, 0.75), 2.0, true)
					var lines := PackedVector2Array()
					var y := r.position.y + 3.0
					while y < r.end.y:
						lines.append(Vector2(r.position.x + 4.0, y))
						lines.append(Vector2(r.end.x - 4.0, y))
						y += 5.0
					draw_multiline(lines, Color(cyan, 0.05))
					var sweep := r.position.y + fposmod(t * 60.0, r.size.y)
					draw_rect(Rect2(r.position.x + 4.0, sweep, r.size.x - 8.0, 2.0), Color(cyan, 0.18))
					draw_rect(Rect2(r.position.x + cut, r.position.y - 4.0, r.size.x * 0.3, 3.0), Color(Color("ffb547"), 0.9))
				var pad := deco_rect2
				if pad.size.x > 0.0:
					var c := pad.get_center()
					draw_set_transform(c, 0.0, Vector2(1.0, 0.28))
					for i in 4:
						var rr := pad.size.x * 0.5 * (1.0 - 0.22 * float(i))
						draw_arc(Vector2.ZERO, rr, 0, TAU, 48, Color(cyan, 0.25 + 0.15 * float(i)), 3.0, true)
					draw_texture_rect(_blob, Rect2(-pad.size * 0.5, pad.size), false, Color(cyan, 0.35))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					draw_colored_polygon(PackedVector2Array([c + Vector2(-pad.size.x * 0.32, 0), c + Vector2(pad.size.x * 0.32, 0),
						c + Vector2(pad.size.x * 0.2, -H * 0.25), c + Vector2(-pad.size.x * 0.2, -H * 0.25)]), Color(cyan, 0.05))
			"ransom":
				var red := accent
				draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W * 0.62, 0), Vector2(W * 0.38, H), Vector2(0, H)]), Color(red, 0.92))
				draw_colored_polygon(PackedVector2Array([Vector2(W * 0.62, 0), Vector2(W, 0), Vector2(W, H), Vector2(W * 0.38, H)]), Color(0.88, 0.87, 0.85))
				var step := 16.0
				var y := step * 0.5
				while y < H:   # halftone on the pale side
					var x0 := W * 0.62 - (W * 0.24) * (y / H)
					var x := x0 + step
					while x < W:
						draw_rect(Rect2(x - 2.0, y - 2.0, 4.0, 4.0), Color(0, 0, 0, 0.13))
						x += step
					y += step
				draw_line(Vector2(W * 0.62, 0), Vector2(W * 0.38, H), Color.BLACK, 6.0)
			"tavern":
				var plank := maxf(48.0, W / 7.0)
				var x := 0.0
				var i := 0
				var lines := PackedVector2Array()
				while x < W:
					draw_rect(Rect2(x, 0, plank, H), top.lerp(bottom, 0.3 + 0.25 * float(i % 3) / 2.0))
					lines.append(Vector2(x, 0))
					lines.append(Vector2(x, H))
					x += plank
					i += 1
				draw_multiline(lines, Color(0, 0, 0, 0.45), 3.0)
				var r := deco_rect
				if r.size.x > 0.0:
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color("dcc290")
					sb.border_color = Color("4a2c14")
					sb.set_border_width_all(10)
					sb.set_corner_radius_all(14)
					sb.shadow_color = Color(0, 0, 0, 0.55)
					sb.shadow_size = 16
					sb.shadow_offset = Vector2(0, 8)
					sb.draw(get_canvas_item(), r)
					draw_rect(r.grow(-16.0), Color("8a5a2b", 0.6), false, 2.0)
					for cpt in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
						draw_circle(cpt, 9.0, Color("c9a24a"))
						draw_circle(cpt, 4.0, Color("4a2c14"))
			"brass":
				var gold := Color("c9a24a")
				var r := deco_rect
				if r.size.x > 0.0:
					var gr := clampf(r.size.y * 0.24, 40.0, 140.0)
					_gear(Vector2(r.position.x + gr * 0.2, r.position.y + r.size.y * 0.3), gr, 12, t * 0.25, gold.darkened(0.35))
					_gear(Vector2(r.end.x - gr * 0.15, r.position.y + r.size.y * 0.62), gr * 0.8, 10, -t * 0.31, gold.darkened(0.25))
					_gear(Vector2(r.position.x + gr * 0.35, r.end.y - gr * 0.3), gr * 0.6, 9, -t * 0.4, gold.darkened(0.45))
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color(0.1, 0.08, 0.07, 0.88)
					sb.border_color = gold
					sb.set_border_width_all(4)
					sb.set_corner_radius_all(10)
					sb.draw(get_canvas_item(), r)
					for cpt in [r.position + Vector2(12, 12), Vector2(r.end.x - 12, r.position.y + 12), r.end - Vector2(12, 12), Vector2(r.position.x + 12, r.end.y - 12)]:
						draw_circle(cpt, 5.0, gold.lightened(0.2))
				var b2 := deco_rect2
				if b2.size.x > 0.0:
					var sb2 := StyleBoxFlat.new()
					sb2.bg_color = Color("3a2a1c")
					sb2.border_color = gold.lightened(0.15)
					sb2.set_border_width_all(6)
					sb2.set_corner_radius_all(int(b2.size.y * 0.3))
					sb2.shadow_color = Color(0, 0, 0, 0.6)
					sb2.shadow_size = 10
					sb2.draw(get_canvas_item(), b2)
			"stagger":
				var ink := Color(0, 0, 0, 0.16) if top.get_luminance() > 0.5 else Color(1, 1, 1, 0.12)
				var plates := PackedVector2Array()
				for i in range(0, deco_pts.size() - 1, 2):
					var x := deco_pts[i].x
					var y0 := deco_pts[i].y
					var y1 := deco_pts[i + 1].y
					var w := deco_pts[i + 1].x
					var y := y0
					var k := 0
					while y < y1:
						var sway := sin(float(k) * 0.35 + float(i)) * w * 0.12
						plates.append(Vector2(x - w * 0.5 + sway, y))
						plates.append(Vector2(x + w * 0.5 + sway, y - w * 0.12))
						y += 5.0
						k += 1
				if plates.size() >= 2:   # a column whose top is below the bar draws nothing (empty = engine error)
					draw_multiline(plates, ink, 2.0)
				if deco_lines.size() >= 2:
					draw_multiline(deco_lines, Color(ink, ink.a * 3.5), 1.5)
				if deco_rect.size.x > 0.0:
					draw_rect(deco_rect, Color(0, 0, 0, 0.55) if top.get_luminance() > 0.5 else Color(0, 0, 0, 0.4))
			"diamond":
				if deco_lines.size() >= 2:
					draw_multiline(deco_lines, Color(accent.lerp(Color.WHITE, 0.4), 0.45), 2.0)
				var e := deco_rect2
				if e.size.x > 0.0:
					var c := e.get_center()
					var h := e.size.x * 0.5
					var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
					draw_colored_polygon(pts, Color(accent, 0.85))
					pts.append(pts[0])
					draw_polyline(pts, Color.WHITE, 3.0, true)
				var r := deco_rect
				if r.size.x > 0.0:
					var c2 := r.get_center()
					var h2 := minf(r.size.x, r.size.y) * 0.5
					var big := PackedVector2Array([c2 + Vector2(0, -h2), c2 + Vector2(h2, 0), c2 + Vector2(0, h2), c2 + Vector2(-h2, 0), c2 + Vector2(0, -h2)])
					draw_polyline(big, Color(accent, 0.18), 2.0, true)


## A hexagon (S1 icons) or a stone slab (S6): drawn under an icon button.
class Frame extends Control:
	var kind := "hex"
	var color := Color.WHITE
	var lit := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var c := size * 0.5
		# [§19f box budget, 2026-12-18] icons are bare glyphs now: a short stroke under the glyph in the
		# style's colour. The old hex / diamond / chip / round / tile / sticker frames below are kept for
		# reference but no style picks them for icons any more (each one was a box: 5-6 per Landing).
		if kind == "mark":
			var w := size.x * 0.34
			draw_line(Vector2(c.x - w * 0.5, size.y - 5.0), Vector2(c.x + w * 0.5, size.y - 5.0), Color(color, 0.9), 3.0, true)
			return
		if kind == "uline":       # the picked row of a set, without a box: a line under its text
			if not lit:
				return
			var b0 := get_parent() as Button
			var fs0 := b0.get_theme_font_size("font_size")
			var tw0 := b0.get_theme_font("font").get_string_size(b0.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs0).x
			tw0 = minf(tw0, size.x - 8.0)
			var x0 := c.x - tw0 * 0.5
			if b0.alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var sb0 := b0.get_theme_stylebox("normal")
				x0 = maxf(0.0, sb0.content_margin_left) if sb0 != null else 0.0
			var y0 := minf(size.y - 3.0, c.y + fs0 * 0.62)
			draw_line(Vector2(x0, y0), Vector2(x0 + tw0, y0), color, 3.0, true)
			return
		if kind == "scroll_row":  # S5: a hairline under the label; the picked row gets a lit diamond left of it
			var b1 := get_parent() as Button
			var fs1 := b1.get_theme_font_size("font_size")
			var tx := float(get_meta("text_x", 40.0))
			var y1 := c.y + fs1 * 0.66
			draw_line(Vector2(tx, y1), Vector2(minf(size.x - 4.0, tx + maxf(size.x * 0.55, 60.0)), y1), Color(color, 0.85 if lit else 0.4), 1.5, true)
			var d1 := clampf(fs1 * 0.3, 5.0, 9.0)
			var p1 := Vector2(tx - d1 * 2.6, c.y)
			var dia := PackedVector2Array([p1 + Vector2(0, -d1), p1 + Vector2(d1, 0), p1 + Vector2(0, d1), p1 + Vector2(-d1, 0)])
			if lit:
				draw_colored_polygon(dia, color)
			else:
				dia.append(dia[0])
				draw_polyline(dia, Color(color, 0.6), 1.5, true)
			return
		if kind == "hex":
			var r := minf(size.x, size.y) * 0.5 - 2.0
			var pts := PackedVector2Array()
			for i in 7:
				var a := PI / 6.0 + float(i) * TAU / 6.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts.slice(0, 6), Color(color, 0.32 if lit else 0.14))
			draw_polyline(pts, Color(color, 1.0 if lit else 0.75), 2.0, true)
		elif kind == "diamond":
			var r := minf(size.x, size.y) * 0.5 - 3.0
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			draw_colored_polygon(pts, Color(color.darkened(0.45), 0.9) if not lit else color)
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, 0.9 if lit else 0.55), 2.0, true)
		elif kind == "chip":
			var r2 := Rect2(Vector2(2, 2), size - Vector2(4, 4))
			var cut := minf(size.x, size.y) * 0.22
			var poly := PackedVector2Array([r2.position + Vector2(cut, 0), Vector2(r2.end.x, r2.position.y), Vector2(r2.end.x, r2.end.y - cut),
				r2.end - Vector2(cut, 0), Vector2(r2.position.x, r2.end.y), Vector2(r2.position.x, r2.position.y + cut)])
			draw_colored_polygon(poly, Color(color.darkened(0.6), 0.75))
			poly.append(poly[0])
			draw_polyline(poly, Color(color, 0.9), 2.0, true)
		elif kind == "crest_row":     # S12: the chosen row between two small diamonds and hairlines
			if not lit:
				return
			var b := get_parent() as Button
			var tw := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			var d := clampf(size.y * 0.12, 4.0, 8.0)
			for k in [-1.0, 1.0]:
				var p := Vector2(c.x + k * (tw * 0.5 + d * 3.0), c.y)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), color)
				draw_line(p + Vector2(k * d * 1.6, 0), p + Vector2(k * d * 6.0, 0), Color(color, 0.7), 1.5, true)
		elif kind == "stair_row":     # S17: a small square marker left of the text
			var m := clampf(size.y * 0.16, 6.0, 12.0)
			var x := float(get_meta("text_x", 20.0)) - m - 10.0
			draw_rect(Rect2(x, c.y - m * 0.5, m, m), Color.WHITE if lit else color, false, 2.0)
		elif kind == "diamond_row":   # S18: a diamond holding the glyph, left of the label
			var r3 := size.y * 0.5 - 2.0
			var cc := Vector2(r3 + 2.0, c.y)
			if not lit:
				# [§19f] only the picked row's glyph sits in a diamond; the others are a small diamond knot
				# on the tree line (a diamond round every glyph was one box per row)
				var k3 := r3 * 0.3
				draw_colored_polygon(PackedVector2Array([cc + Vector2(0, -k3), cc + Vector2(k3, 0), cc + Vector2(0, k3), cc + Vector2(-k3, 0)]), Color(color.lightened(0.3), 0.9))
				return
			var pts3 := PackedVector2Array([cc + Vector2(0, -r3), cc + Vector2(r3, 0), cc + Vector2(0, r3), cc + Vector2(-r3, 0)])
			if lit:
				draw_colored_polygon(pts3, Color(color, 0.95))
			else:
				draw_colored_polygon(pts3, Color(0.05, 0.07, 0.1, 0.75))
			pts3.append(pts3[0])
			draw_polyline(pts3, Color(1, 1, 1, 0.95 if lit else 0.5), 2.0, true)
			var g := str(get_meta("glyph", ""))
			if g != "":
				var f := get_theme_default_font()
				var fs := int(r3 * 0.8)
				var gs := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(f, cc + Vector2(-gs.x * 0.5, f.get_ascent(fs) * 0.5 - fs * 0.08), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		elif kind in ["round", "tile", "sticker"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = color.darkened(0.25) if kind != "round" else Color(0.03, 0.03, 0.08, 0.85)
			sb.border_color = color if kind == "round" else (Color.WHITE if kind == "sticker" else color.darkened(0.6))
			sb.set_border_width_all(3 if kind != "sticker" else 5)
			sb.set_corner_radius_all(2000 if kind != "tile" else 16)
			sb.shadow_color = Color(color, 0.45) if kind == "round" else Color(0, 0, 0, 0.4)
			sb.shadow_size = 10 if kind == "round" else 4
			sb.shadow_offset = Vector2.ZERO if kind == "round" else Vector2(0, 4)
			sb.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


## ---------- the Landing ----------

class MenuLanding extends Control:
	const LOGO_BASE := Vector2(240, 170)
	## styles whose rows used to be boxes (see _leads(), STANDARDS §19f)
	const BOX_STYLES := ["slabs", "holo", "ransom", "tavern", "brass", "split", "marquee", "bento", "stickers"]
	var kit
	var style := ""
	var entries: Array = []
	var title: BigTitle
	var sub_title: Label           # S3: the accent word ("MAIN MENU")
	var tagline: Label
	var back: Backdrop
	var art_rect: TextureRect     # the cfg "art" picture when it is drawn (see painted_title_band())
	var logo: Control
	var cover_badge: Control      # cfg "cover_badge": a Callable that makes it (slabs + cover)
	var caption: Label
	var sel := 0
	var hi := Color.WHITE
	var menu_font: Font
	var _active := false
	var _reduced := false

	func _init(p_kit, p_style: String) -> void:
		kit = p_kit
		style = p_style
		name = "StyleLanding"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		kit.resume_btn = _dummy()
		kit.quick_btn = _dummy()
		kit._split_modes()

	func _dummy() -> Button:
		var b := Button.new()
		b.visible = false
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		return b

	func _ready() -> void:
		hi = kit.cfg.get("menu_color", kit.accent)
		_reduced = _reduced_check()
		_build_backdrop()
		_build_logo()
		_build_title()
		_collect()
		for e in entries:
			_make(e)
		caption = kit.label("", 18, Color(1, 1, 1, 0.85), false, true)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(caption)
		resized.connect(_layout)
		call_deferred("_layout")

	func _reduced_check() -> bool:
		if OS.has_feature("web"):
			return true
		var f := FileAccess.open("user://fx.json", FileAccess.READ)
		if f == null:
			return OS.get_processor_count() <= 4 and OS.has_feature("mobile")
		var d: Variant = JSON.parse_string(f.get_as_text())
		return d is Dictionary and bool(d.get("reduce", false))

	# ----- building -----

	func _build_backdrop() -> void:
		back = Backdrop.new()
		var cols: Array = kit.cfg.get("landing_colors", [Color("0a0d24"), Color("1b1450")])
		back.top = cols[0]
		back.bottom = cols[1]
		back.accent = hi
		back.ring_color = hi
		match style:
			"ghost":
				back.stars = 50
			"ring":
				back.stars = 90
				back.hills = true
			"rail":
				back.bokeh = 18
			"monument":
				back.rays = true
				back.stars = 20
			"slabs":
				back.stars = 40
				back.hills = true
			"cinema":
				back.stars = 140
				back.drift = true
			"split":
				back.stars = 30
			"marquee":
				back.stars = 70
				back.bokeh = 8
			"stickers":
				back.dots = true
			"scroll":
				back.bokeh = 10
				back.stars = 50
				back.deco = "scroll"
			"crest":
				back.bokeh = 14
				back.stars = 30
				back.deco = "crest"
			"holo":
				back.stars = 60
				back.deco = "holo"
			"ransom":
				back.deco = "ransom"
			"tavern":
				back.bokeh = 10
				back.deco = "tavern"
			"brass":
				back.bokeh = 16
				back.deco = "brass"
			"stagger":
				back.deco = "stagger"
			"diamond":
				back.stars = 40
				back.bokeh = 6
				back.deco = "diamond"
		back.stars = int(kit.cfg.get("landing_stars", back.stars))
		add_child(back)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# "landing_art": true keeps the game's own cfg "art" picture (arcade games keep their own
		# backgrounds, STANDARDS), dimmed under the gradient's tint so the title and rows stay readable.
		var art_path := str(kit.cfg.get("art", ""))
		#if bool(kit.cfg.get("landing_art", false)) and art_path != "" and ResourceLoader.exists(art_path):
		# 2026-12-23: a picture the game names is drawn unless it says "landing_art": false (Minesweeper
		# and Snake named the owner's picture and never showed it).
		if bool(kit.cfg.get("landing_art", kit.cfg.has("art"))) and art_path != "" and ResourceLoader.exists(art_path):
			var art := TextureRect.new()
			art.texture = load(art_path)
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.modulate = Color(1, 1, 1, float(kit.cfg.get("landing_art_alpha", 0.45)))
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(art)
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art_rect = art

	## cfg "art_title": where the title painted in the Landing picture is on screen now, as
	## Vector2(top, bottom) in this Landing's own pixels; Vector2(-1, -1) when there is none: no
	## picture drawn, no "art_title", the picture too dim to read a title in, or the crop cuts the
	## band (same test as the kit's _fit_art_title and the lint title_band_crop: the band inside the
	## screen and at least 90% of the picture's width showing). Reads the picture where it really is,
	## so a game that places the picture itself (Stonewater on a phone) gets the right band.
	func painted_title_band() -> Vector2:
		var none := Vector2(-1.0, -1.0)
		var band: Variant = kit.cfg.get("art_title", null)
		if art_rect == null or not is_instance_valid(art_rect) or art_rect.texture == null or not art_rect.visible:
			return none
		if not (band is Array) or (band as Array).size() < 2 or float(band[1]) <= float(band[0]):
			return none
		if art_rect.modulate.a < 0.6:
			return none
		var tsize := Vector2(art_rect.texture.get_size())
		if tsize.x <= 0.0 or tsize.y <= 0.0 or art_rect.size.x <= 0.0 or art_rect.size.y <= 0.0:
			return none
		var pic := Rect2(art_rect.position, art_rect.size)     # the whole picture, as drawn
		if art_rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED:
			var k: float = maxf(art_rect.size.x / tsize.x, art_rect.size.y / tsize.y)
			pic = Rect2(art_rect.position + (art_rect.size - tsize * k) * 0.5, tsize * k)
		var top_y: float = pic.position.y + float(band[0]) * pic.size.y
		var bottom_y: float = pic.position.y + float(band[1]) * pic.size.y
		var shown_w: float = (minf(pic.end.x, size.x) - maxf(pic.position.x, 0.0)) / pic.size.x
		if top_y < -pic.size.y * 0.005 or bottom_y > size.y + pic.size.y * 0.005 or shown_w < 0.9:
			return none
		return Vector2(top_y, bottom_y)

	func _build_logo() -> void:
		var cb: Variant = kit.cfg.get("logo", null)
		if not (cb is Callable) or not (cb as Callable).is_valid():
			return
		logo = Control.new()
		logo.name = "LogoArt"
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.draw.connect((cb as Callable).bind(logo))
		logo.resized.connect(logo.queue_redraw)
		add_child(logo)
		if style == "rail":
			logo.modulate.a = 0.35
		elif style in ["ring", "crest"]:
			logo.modulate.a = 0.14      # a watermark inside the ring, under the rows
		elif style == "holo":
			logo.modulate = Color(0.75, 1.0, 1.0, 0.8)   # a hologram over the projector pad
		elif style == "stagger":
			logo.modulate.a = 0.5
		elif style == "scroll":
			logo.modulate.a = 0.6   # the glowing hero on the right, behind nothing

	func _title_text() -> String:
		var raw: String = str(kit.tr(kit.cfg.get("title", kit.consts.get("TITLE", ""))))
		var t := raw.strip_edges()
		var i := t.find(" ")
		if i > 0 and t.unicode_at(0) > 255:
			t = t.substr(i).strip_edges()
		return t.to_upper()

	func _build_title() -> void:
		title = BigTitle.new()
		title.name = "TitleText"
		title.text = _title_text()
		var f: Font = null
		var path := str(kit.cfg.get("title_font", ""))
		if path != "" and ResourceLoader.exists(path):
			f = load(path)
			for i in title.text.length():
				var cp := title.text.unicode_at(i)
				if cp != 32 and not f.has_char(cp):
					f = null
					break
		title.font = f if f != null else get_theme_default_font()
		menu_font = title.font if bool(kit.cfg.get("menu_font", false)) else get_theme_default_font()
		title.colors = kit.cfg.get("title_colors", [hi.lightened(0.2), Color.WHITE])
		if style == "ransom":
			title.tiles = true
			if not kit.cfg.has("title_colors"):
				title.colors = [Color.WHITE, Color(0.06, 0.06, 0.06), Color.WHITE, hi]
		title.outline = kit.cfg.get("title_outline", Color(0.02, 0.02, 0.06))
		title.bob = not _reduced
		title.align = HORIZONTAL_ALIGNMENT_CENTER if style in ["ring", "slabs", "marquee", "stickers", "crest", "tavern", "brass", "scroll"] else HORIZONTAL_ALIGNMENT_LEFT
		add_child(title)
		# "hide_title": the hero art already carries the name (Red Mist key art, owner 2026-11-28).
		title.visible = not bool(kit.cfg.get("hide_title", false))
		if style == "rail":
			sub_title = kit.label(str(kit.tr("Menu")).to_upper(), 30, hi, false, false)
			sub_title.add_theme_font_override("font", title.font)
			sub_title.add_theme_color_override("font_outline_color", Color(hi, 0.45))
			sub_title.add_theme_constant_override("outline_size", 10)
			add_child(sub_title)
		var sub_text: String = str(kit.cfg.get("subtitle", kit.consts.get("GOAL", "")))
		tagline = kit.label(str(kit.tr(sub_text)), 20, Color(1, 1, 1, 0.82), true, style in ["ring", "slabs", "marquee", "stickers", "crest", "tavern", "brass", "scroll"])
		tagline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tagline.add_theme_constant_override("outline_size", 6)
		tagline.visible = sub_text != "" and style != "cinema"
		add_child(tagline)

	func _add(kind: String, glyph: String, nm: String, cb: Callable) -> void:
		entries.append({"kind": kind, "glyph": glyph, "nm": nm, "cb": cb, "shown": kind != "resume" and kind != "quick"})

	static func split_glyph(text: String) -> Array:
		var t := text.strip_edges()
		var i := t.find(" ")
		if i > 0 and t.unicode_at(0) > 255:
			return [t.substr(0, i), t.substr(i).strip_edges()]
		return ["", t]

	func _add_play_items(after: bool) -> void:
		for p in kit.cfg.get("play", []):
			if bool(p.get("after", false)) == after:
				var pp: Array = split_glyph(str(kit.tr(str(p.get("text", "")))))
				_add("main", pp[0], pp[1], Callable(kit, "_on_play_item").bind(p))

	func _collect() -> void:
		_add("resume", "▶", str(kit.tr("Resume")), Callable(kit, "_on_resume"))
		_add("quick", "⚡", str(kit.tr("Quick Play")), Callable(kit, "_on_quick"))
		# A play item with "after": true (Level Select, a shop) stands below the ways to play, so the
		# button in the game's PLAY look is the one that starts a game.
		_add_play_items(false)
		var solo: Array = kit._solo
		# A few solo ways to play: one row each (one tap, N6); more, or with pickers: one group row.
		if not solo.is_empty() and solo.size() <= 3 and not kit.cfg.has("extra"):
			for m in solo:
				var mp: Array = split_glyph(str(kit.tr(str(m.get("text", "")))))
				_add("main", mp[0], mp[1], Callable(kit, "_on_mode").bind(m))
		elif not solo.is_empty():
			_add("main", "🎮", str(kit.tr("Single player")), Callable(kit, "_on_group").bind(false))
		_add_play_items(true)
		if not kit._multi.is_empty():
			_add("main", "👥", str(kit.tr("Multiplayer")), Callable(kit, "_on_group").bind(true))
		for it in kit.cfg.get("more", []):
			var mp2: Array = split_glyph(str(kit.tr(str(it[0]))))
			_add("main", mp2[0], mp2[1], it[2])
		var utils: Array = [[kit.tr("❓ How to Play"), Callable(kit, "_show_overlay").bind(null, "info")]]
		if kit._board_key() != "none":
			utils.append([kit.tr("🏆 Leaderboard"), Callable(kit, "_show_leaderboard")])
		if kit.info and kit.info.has_method("achievement_rows"):
			utils.append([kit.tr("🏅 Achievements"), Callable(kit, "_show_achievements")])
		utils.append([kit.tr("📊 Statistics"), Callable(kit, "_show_stats")])
		utils.append([kit.tr("⚙ Options"), Callable(kit, "_show_options")])
		for u in utils:
			var up: Array = split_glyph(str(u[0]))
			_add("util", up[0], up[1], u[1])
		if kit.has_method("solo") and kit.solo() != null:
			# A standalone app has no hub to go back to: the entry is the one door to the hub's
			# store page, a worded row after the game's own ("More games →"), never a bare arrow.
			_add("main", "", str(kit.hub_label()) + " →", Callable(kit, "_on_hub_pressed"))
		else:
			_add("hub", "←", str(kit.tr("Hub")), Callable(kit, "_on_hub_pressed"))

	## Does this style show the utilities as icons (else as text rows)?
	func _util_icons() -> bool:
		return style in ["ghost", "ring", "monument", "slabs", "split", "marquee", "bento", "stickers",
			"crest", "holo", "ransom", "tavern", "brass", "stagger", "diamond", "scroll"]

	func _make(e: Dictionary) -> void:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = false               # flat buttons skip their stylebox; the boxes below are empty or drawn
		b.clip_text = true
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(e.cb)
		var icon: bool = (e.kind == "util" and _util_icons()) or (e.kind == "hub" and style in ["ghost", "monument", "split", "marquee", "bento", "crest", "holo", "ransom", "stagger", "diamond", "stickers"])
		e["icon"] = icon
		if icon:
			b.tooltip_text = str(e.nm)   # only a glyph needs its name; on a worded button the tip covered the words
			var fr := Frame.new()
			#fr.kind = {"ghost": "hex", "marquee": "round", "bento": "tile", "stickers": "sticker", "split": "tile",
			#	"crest": "round", "holo": "chip", "ransom": "sticker", "tavern": "round", "brass": "round",
			#	"stagger": "chip", "diamond": "diamond"}.get(style, "none")
			# [§19f box budget, 2026-12-18] a frame round every icon made 5-6 boxes per Landing: bare glyphs
			# with a short stroke under them in the style's colour instead.
			fr.kind = "mark"
			fr.color = hi
			b.add_child(fr)
			fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			e["frame"] = fr
			b.text = str(e.glyph) + " " + str(e.nm)    # real text for tests and screen readers
			b.add_theme_font_size_override("font_size", 1)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, Color(0, 0, 0, 0))
			var g: Label = kit.label(str(e.glyph), 28, Color.WHITE, false, true)
			g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))   # bare glyph: readable on any art
			g.add_theme_constant_override("outline_size", 8)
			b.add_child(g)
			g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			e["glyph_l"] = g
			b.mouse_entered.connect(_show_caption.bind(str(e.nm)))
			b.mouse_exited.connect(_show_caption.bind(""))
			b.button_down.connect(_show_caption.bind(str(e.nm)))
		else:
			var label := str(e.nm)
			if e.kind == "hub":
				label = "← " + label
			elif style in ["slabs", "ghost", "rail", "split", "marquee", "bento", "stickers", "holo", "ransom", "tavern", "brass"] and str(e.glyph) != "":
				label = str(e.glyph) + "  " + label
			if style in ["rail", "cinema", "ghost", "ring", "split", "marquee", "crest", "holo", "ransom", "brass", "stagger", "diamond", "scroll"]:
				label = label.to_upper()
			b.text = label
			b.add_theme_font_override("font", menu_font)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER if style in ["ring", "slabs", "marquee", "stickers", "crest", "brass"] else HORIZONTAL_ALIGNMENT_LEFT
			var row_kind: String = {"crest": "crest_row", "stagger": "stair_row", "diamond": "diamond_row", "scroll": "scroll_row"}.get(style, "")
			if row_kind == "" and style in BOX_STYLES:
				row_kind = "uline"      # §19f: rows past the lead ones carry no box; the picked one is underlined
			if row_kind != "" and e.kind != "hub":
				var rf := Frame.new()
				rf.kind = row_kind
				rf.color = hi
				rf.set_meta("glyph", str(e.glyph) if str(e.glyph) != "" else "◆")
				b.add_child(rf)
				rf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				e["row_frame"] = rf
			b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
			b.add_theme_constant_override("outline_size", 6 if style != "slabs" else 8)
		b.mouse_entered.connect(_on_hover.bind(e))
		add_child(b)
		e["btn"] = b

	func _show_caption(text: String) -> void:
		caption.text = text

	func _on_hover(e: Dictionary) -> void:
		var i := entries.find(e)
		if i != sel and not e.icon:
			sel = i
			_paint()
			if style in ["ring", "stagger"]:
				_layout()

	# ----- the look of each row (the highlighted one differs) -----

	func _box(fill: Color, border: Color, bw: int, radius: int, glow: float = 0.0) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(radius)
		sb.shadow_color = Color(border, glow)
		sb.shadow_size = int(glow * 24.0)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		return sb

	## STANDARDS §19f (owner 2026-12-18, "ERADICATE BOXES"): at most 3 framed or filled controls on
	## the Landing. The styles whose rows were all boxes keep a box only on these lead rows: the first
	## way in, plus the next one when the first is Resume (Resume + the main way to play).
	func _leads() -> Array:
		var mains: Array = []
		for i in entries.size():
			if entries[i].shown and entries[i].kind in ["resume", "quick", "main"]:
				mains.append(i)
		if mains.is_empty():
			return []
		if entries[mains[0]].kind == "resume" and mains.size() > 1:
			return [mains[0], mains[1]]
		return [mains[0]]

	func _paint() -> void:
		var first_row := _first_row()
		if sel < 0 or sel >= entries.size() or not entries[sel].shown or entries[sel].icon:
			sel = first_row
		var leads := _leads()
		for i in entries.size():
			var e: Dictionary = entries[i]
			var b: Button = e.btn
			if e.icon:
				continue
			if leads.is_empty() or i != leads[0]:
				_undress(b)   # 2026-12-31: a button that led before Resume showed kept the PLAY look under its own words
			var on := i == sel
			var col := Color.WHITE
			var normal: StyleBox = StyleBoxEmpty.new()
			match style:
				"ghost":
					col = hi.lightened(0.35) if on else Color(1, 1, 1, 0.9)
					b.add_theme_color_override("font_outline_color", Color(hi, 0.6) if on else Color(0, 0, 0, 0.85))
				"ring":
					col = Color("ffd25e") if on else Color(1, 1, 1, 0.85)
				"rail":
					col = Color.WHITE
					if on:
						normal = _box(Color(0.04, 0.02, 0.02, 0.55), hi, 2, 6, 0.55)
				"monument":
					col = Color.WHITE if on else Color(0.72, 0.72, 0.72, 0.85)
				"slabs":
					var base: Color = e.get("slab", hi)
					normal = _slab(base, false)
					b.add_theme_stylebox_override("pressed", _slab(base, true))
					b.add_theme_stylebox_override("hover", _slab(base.lightened(0.08), false))
				"cinema":
					col = hi.lightened(0.3) if on else Color(1, 1, 1, 0.88)
				"crest":
					col = Color.WHITE if on else Color(0.82, 0.84, 0.88, 0.8)
					b.add_theme_color_override("font_outline_color", Color(hi, 0.55) if on else Color(0, 0, 0, 0.85))
				"holo":
					normal = _box(Color("ffb547") if on else Color(0.02, 0.08, 0.1, 0.65), Color("ffd28a") if on else Color(hi, 0.7), 2, 3, 0.5 if on else 0.0)
					(normal as StyleBoxFlat).skew = Vector2(-0.3, 0)
					(normal as StyleBoxFlat).content_margin_left = 26
					col = Color(0.08, 0.05, 0.02) if on else hi.lightened(0.45)
					b.add_theme_color_override("font_outline_color", Color(1, 0.9, 0.7, 0.3) if on else Color(0, 0, 0, 0.85))
				"ransom":
					normal = _box(hi if on else Color(0.05, 0.05, 0.05), Color.WHITE, 4, 0, 0.0)
					(normal as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.55)
					(normal as StyleBoxFlat).shadow_size = 2
					(normal as StyleBoxFlat).shadow_offset = Vector2(6, 6)
					col = Color.WHITE
				"tavern":
					normal = _box(Color("f2e3bd") if on else Color("e6d1a1"), Color("c9a24a") if on else Color("6b4220"), 4, 10, 0.45 if on else 0.0)
					(normal as StyleBoxFlat).shadow_color = Color(Color("ffcf6b"), 0.5) if on else Color(0, 0, 0, 0.3)
					(normal as StyleBoxFlat).shadow_size = 12 if on else 3
					(normal as StyleBoxFlat).shadow_offset = Vector2.ZERO if on else Vector2(0, 3)
					col = Color("3b2210")
					b.add_theme_color_override("font_outline_color", Color(1, 0.95, 0.8, 0.4))
					b.add_theme_constant_override("outline_size", 2)
				"brass":
					normal = _box(Color("4a3a2a") if on else Color("1e1916"), Color("e8c66a") if on else Color("a07c35"), 3, 6, 0.5 if on else 0.0)
					col = Color("fff1c8") if on else Color("e9d6a4")
				"stagger":
					var light := back.top.get_luminance() > 0.5
					if on:
						normal = _box(hi, hi, 0, 0, 0.0)
						(normal as StyleBoxFlat).content_margin_left = b.get_meta("text_x", 20.0)
						col = Color.WHITE
					else:
						normal = StyleBoxEmpty.new()
						(normal as StyleBoxEmpty).content_margin_left = b.get_meta("text_x", 20.0)
						col = Color(0.1, 0.1, 0.12) if light else Color(1, 1, 1, 0.88)
						b.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.5) if light else Color(0, 0, 0, 0.85))
				"scroll":
					normal = StyleBoxEmpty.new()
					(normal as StyleBoxEmpty).content_margin_left = b.get_meta("text_x", 20.0)
					col = Color("fff4d6") if on else Color(0.93, 0.89, 0.8, 0.82)
					b.add_theme_color_override("font_outline_color", Color(Color("f2d68a"), 0.45) if on else Color(0, 0, 0, 0.85))
				"diamond":
					normal = StyleBoxEmpty.new()
					(normal as StyleBoxEmpty).content_margin_left = b.size.y + 14.0
					col = Color.WHITE if on else Color(0.85, 0.9, 0.95, 0.75)
			if e.has("row_frame"):
				(e.row_frame as Frame).lit = on
				(e.row_frame as Frame).set_meta("text_x", b.get_meta("text_x", 20.0))
				(e.row_frame as Frame).queue_redraw()
			var tint: Color = e.get("tint", hi)
			match style:
				"split":
					normal = _box(tint.darkened(0.3), Color.WHITE if on else tint.lightened(0.3), 3, 4, 0.4 if on else 0.0)
					(normal as StyleBoxFlat).skew = Vector2(0.28, 0)
					(normal as StyleBoxFlat).content_margin_left = 30
				"marquee":
					normal = _box(Color(tint, 0.85) if on else Color(0.03, 0.02, 0.08, 0.8), tint, 3, 2000, 0.6)
				"bento":
					normal = _box(tint.darkened(0.2), tint.lightened(0.25) if on else tint.darkened(0.5), 3, 22, 0.0)
					# [2026-11-23] raised-key look: thick darker lip underneath, so the tile isn't flat
					(normal as StyleBoxFlat).border_width_bottom = 10
					(normal as StyleBoxFlat).border_color = tint.darkened(0.55)
					(normal as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.35)
					(normal as StyleBoxFlat).shadow_size = 6
					(normal as StyleBoxFlat).shadow_offset = Vector2(0, 5)
				"stickers":
					normal = _box(tint, Color.WHITE, 6, 26, 0.0)
					(normal as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.45)
					(normal as StyleBoxFlat).shadow_size = 3
					(normal as StyleBoxFlat).shadow_offset = Vector2(4, 6)
			var bare: bool = style in BOX_STYLES and not leads.has(i)
			if bare:
				# [§19f box budget] past the one or two lead rows (Resume + the main way to play) a row is
				# bare text in the style's colours; the picked one is underlined (Frame "uline").
				var m := normal.content_margin_left if normal != null else -1.0
				normal = StyleBoxEmpty.new()
				if m > 0.0:
					normal.content_margin_left = m
				var oc := Color(0, 0, 0, 0.85)
				var osz := 7
				match style:
					"slabs":
						var sc: Color = e.get("slab", hi)
						col = sc.lightened(0.5) if e.kind != "hub" else Color(0.85, 0.87, 0.9)
						oc = sc.darkened(0.65)
						osz = 9
					"holo":
						col = hi.lightened(0.45)
					"ransom":
						col = Color(0.05, 0.05, 0.05)
						oc = Color(1, 1, 1, 0.9)
					"tavern":
						col = Color("3b2210")
						oc = Color(1, 0.95, 0.8, 0.5)
						osz = 3
					"brass":
						col = Color("e9d6a4")
					"marquee":
						col = tint.lightened(0.35)
						oc = Color(tint, 0.6)
						osz = 10
					"stickers":
						col = tint if e.kind != "hub" else Color(0.2, 0.22, 0.28)
						oc = Color.WHITE
						osz = 10
					_:
						col = tint.lightened(0.3)
				if on:
					col = col.lightened(0.2) if style != "ransom" and style != "tavern" else hi.darkened(0.2)
				b.add_theme_color_override("font_outline_color", oc)
				b.add_theme_constant_override("outline_size", osz)
				b.add_theme_stylebox_override("normal", normal)
				b.add_theme_stylebox_override("hover", normal)
				b.add_theme_stylebox_override("pressed", normal)
			if e.has("row_frame") and (e.row_frame as Frame).kind == "uline":
				(e.row_frame as Frame).lit = on and bare
				(e.row_frame as Frame).color = col
				(e.row_frame as Frame).queue_redraw()
			if bare:
				pass
			elif style in ["split", "marquee", "bento", "stickers"]:
				col = Color.WHITE
				# a light tile (white, pale grey) gets dark text
				if style != "marquee" and tint.get_luminance() > 0.62:
					col = Color(0.08, 0.08, 0.12)
					b.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.5))
			elif e.kind == "resume" and not style in ["slabs", "holo", "ransom", "tavern", "stagger"]:
				col = kit.play_colour() if not on else kit.play_colour().lightened(0.3)
			if style == "tavern" and e.kind == "hub":   # it hangs on the dark planks, off the parchment: brown ink was unreadable
				col = Color("f0ddb4")
			b.add_theme_stylebox_override("normal", normal)
			if style != "slabs" and not bare:
				b.add_theme_stylebox_override("hover", normal)
				var dn: StyleBox = normal.duplicate()
				if dn is StyleBoxFlat:
					(dn as StyleBoxFlat).bg_color = (dn as StyleBoxFlat).bg_color.lightened(0.15)
				b.add_theme_stylebox_override("pressed", dn)
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			for c in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(c, col)
			b.add_theme_color_override("font_pressed_color", col.lightened(0.3))
			b.add_theme_color_override("font_hover_pressed_color", col.lightened(0.3))
		# §9.8 (2026-12-29): the dominant way in wears the game's PLAY look, not one more tile.
		var lead := _leads()
		# 2026-12-31: the line-of-text styles (ghost, monument, cinema, rail, ring, brass...) too, once the game names its look.
		var boxy := style in ["bento", "marquee", "stickers", "slabs", "split", "ransom", "holo", "stagger"]
		if not lead.is_empty() and kit.has_method("dress_play") and (boxy or kit.cfg.has("play_look") or kit.cfg.has("play_dress")):
			var le: Dictionary = entries[lead[0]]
			if le.has("row_frame"):
				(le.row_frame as CanvasItem).visible = false
			(le.btn as Button).set_meta("fit", true)
			kit.dress_play(le.btn)

	## Takes the PLAY look off a button that is no longer the main one.
	func _undress(b: Button) -> void:
		var plate := b.get_node_or_null("PlayPlate")
		if plate == null:
			return
		b.remove_child(plate)
		plate.queue_free()
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 6 if style != "slabs" else 8)

	## S6: a chunky stone slab: bevel (light top, dark bottom), dark outline.
	func _slab(c: Color, down: bool) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c.darkened(0.15) if down else c
		sb.border_color = c.darkened(0.55)
		sb.set_border_width_all(4)
		sb.border_width_bottom = 4 if down else 10
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 2 if down else 8
		sb.shadow_offset = Vector2(0, 2 if down else 6)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		return sb

	func _first_row() -> int:
		for i in entries.size():
			if entries[i].shown and not entries[i].icon and entries[i].kind != "hub":
				return i
		return 0

	# ----- the kit's hooks -----

	func refresh() -> void:
		for e in entries:
			if e.kind == "resume":
				e["shown"] = kit.resume_btn.visible
			elif e.kind == "quick":
				e["shown"] = kit.quick_btn.visible
		sel = _first_row()
		_paint()
		_layout()

	func set_active(on: bool) -> void:
		_active = on
		set_process(on and not _reduced)
		if on:
			_layout()
			_intro()

	func _process(delta: float) -> void:
		title.t += delta
		title.queue_redraw()
		if back.drift or back.stars > 0 or back.deco in ["crest", "holo", "brass"]:
			back.t += delta
			back.queue_redraw()
		if logo and style in ["cinema", "monument", "slabs"] and not logo.has_meta("cover"):
			logo.position.y = logo.get_meta("y", logo.position.y) + sin(title.t * 0.8) * 6.0

	func _intro() -> void:
		var i := 0
		for e in entries:
			if not e.shown:
				continue
			var b: Button = e.btn
			b.modulate.a = 0.0
			var tw := b.create_tween()
			tw.tween_interval(0.04 + 0.05 * float(i))
			tw.tween_property(b, "modulate:a", 1.0, 0.25)
			i += 1
		title.modulate.a = 0.0
		title.create_tween().tween_property(title, "modulate:a", 1.0, 0.4)

	# ----- layout -----

	func _put(b: Control, r: Rect2) -> void:
		b.position = r.position
		b.size = r.size
		b.custom_minimum_size = Vector2.ZERO

	func _put_logo(r: Rect2) -> void:
		if logo == null:
			return
		logo.visible = r.size.x > 40.0 and r.size.y > 40.0
		# A game's logo drawing caps its own size (it was made for a small slot), so it is drawn at a
		# fixed size and scaled up to fill the rect.
		var base := LOGO_BASE
		var k := minf(r.size.x / base.x, r.size.y / base.y)
		logo.size = base
		logo.scale = Vector2(k, k)
		logo.position = r.position + (r.size - base * k) * 0.5
		logo.set_meta("y", logo.position.y)

	## cfg "cover": the logo drawn at the rect's own size (no scaling, no bob), plus the optional
	## cfg "cover_badge" (a Callable returning a game-made Control, e.g. a Skull Mode toggle) on its top-right corner.
	func _put_cover(r: Rect2) -> void:
		if logo != null:
			logo.visible = true
			logo.scale = Vector2.ONE
			logo.position = r.position
			logo.size = r.size
			logo.set_meta("y", r.position.y)
			logo.set_meta("cover", true)
		if cover_badge == null:
			var f: Variant = kit.cfg.get("cover_badge", null)
			if f is Callable and (f as Callable).is_valid():
				cover_badge = (f as Callable).call()
				if cover_badge != null:
					add_child(cover_badge)
		if cover_badge != null:
			# Mostly above the cover, in the empty top-right corner (the icons are top-left).
			var bs := minf(r.size.y * 0.6, r.position.y + r.size.y * 0.35)
			cover_badge.position = Vector2(r.end.x - bs * 0.95, maxf(0.0, r.position.y - bs * 0.62))
			cover_badge.size = Vector2(bs, bs)

	func _of(kinds: Array) -> Array:
		return entries.filter(func(e): return e.kind in kinds and e.shown)

	## Text rows down from y: returns the bottom. `fs` font size, `pitch` row height (>= 48 hit area).
	func _rows(list: Array, x: float, y: float, w: float, pitch: float, fs: int) -> float:
		for e in list:
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2(x, y, w, maxf(pitch - 4.0, 48.0)))
			y += pitch
		return y

	## Icon buttons in a row starting at x (centred when `center`).
	func _icons(list: Array, x: float, y: float, s: float, gap: float) -> void:
		for e in list:
			var b: Button = e.btn
			_put(b, Rect2(x, y, s, s))
			(e.glyph_l as Label).add_theme_font_size_override("font_size", int(s * 0.44))
			x += s + gap

	func _layout() -> void:
		if not is_inside_tree() or size.x < 40.0 or size.y < 40.0:
			return
		var W := size.x
		var H := size.y
		var wide := W > H * 1.1
		for e in entries:
			(e.btn as Button).visible = e.shown
		back.ring = Rect2()
		back.bars = 0.0
		back.band = PackedVector2Array()
		back.bulbs = Rect2()
		back.deco_rect = Rect2()
		back.deco_rect2 = Rect2()
		back.deco_lines = PackedVector2Array()
		back.deco_pts = PackedVector2Array()
		# 2026-12-23: cfg "art_title": the text title hides while the title painted in the picture is
		# whole on screen, and shows when the crop cuts it. Marquee and Brass keep theirs (in a drawn sign).
		if kit.cfg.has("art_title") and not style in ["marquee", "brass"]:
			title.visible = not bool(kit.cfg.get("hide_title", false)) and painted_title_band().x < 0.0
		call("_lay_" + style, W, H, wide)
		_grow_lead(W, H, wide)
		_paint()
		back.queue_redraw()

	## The styles whose way in was one more line of text: with a PLAY look (cfg "play_look", §9.8a) it is a
	## real button, taller and wider than the lines; the lines under it move down as far as there is room.
	func _grow_lead(W: float, H: float, wide: bool) -> void:
		if style in BOX_STYLES or not (kit.cfg.has("play_look") or kit.cfg.has("play_dress")):
			return
		var lead := _leads()
		if lead.is_empty() or entries[lead[0]].icon:
			return
		var b: Button = entries[lead[0]].btn
		var r := Rect2(b.position, b.size)
		var below: Array = []
		var last := r.end.y
		var floor_y := H - 22.0
		for e in entries:
			var o: Button = e.btn
			if not e.shown or o == b or o.position.y < r.position.y + 4.0:
				continue
			if e.icon:
				floor_y = minf(floor_y, o.position.y - 24.0)
			elif absf(o.position.x - r.position.x) < r.size.x:
				below.append(o)
				last = maxf(last, o.position.y + o.size.y)
		var room := maxf(0.0, floor_y - last)
		var d := minf(maxf(0.0, clampf(minf(W, H) * 0.16, 84.0, 124.0) - r.size.y), room)
		for o in below:
			_put(o, Rect2(o.position + Vector2(0, d + minf(8.0, room - d)), o.size))
		if style == "diamond" and below.is_empty():
			back.deco_rect = Rect2()
		r.size.y += d
		var w := maxf(r.size.x, minf(W * (0.4 if wide else 0.7), r.size.y * 4.4))
		if absf(r.get_center().x - W * 0.5) < 20.0 or b.alignment == HORIZONTAL_ALIGNMENT_CENTER:
			r.position.x = maxf(16.0, r.position.x - (w - r.size.x) * 0.5)
		var stop := W - 16.0
		for e in entries:   # a second column beside it (a low wide window): stay out of it
			var o: Button = e.btn
			if e.shown and o != b and o.position.x > r.position.x + 40.0 and o.position.y < r.end.y and o.position.y + o.size.y > r.position.y:
				stop = minf(stop, o.position.x - 14.0)
		r.size.x = minf(w, stop - r.position.x)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", int(r.size.y * 0.36))
		_put(b, r)

	func _place_title(r: Rect2) -> float:
		title.position = r.position
		title.size = r.size
		title._fit()
		return r.position.y + title.used_height()

	## 2026-12-24: turns the placed title a little (Sticker Board, Cut-out). A wide title's far end rises a lot
	## (39 px at 1540 wide) and left the window, so the title comes down by what is missing at the top.
	## A title hidden for the one painted in the picture changes nothing.
	func _tilt_title(pivot: Vector2) -> void:
		title.pivot_offset = pivot
		title.rotation = deg_to_rad(-3.0)
		if title.visible:
			title.position.y += maxf(0.0, 12.0 - title.ink_span().x)

	## Where something from x0 to x1 can start: y, or lower when the tilted title hangs below y there.
	func _under_title(y: float, x0: float, x1: float) -> float:
		return maxf(y, title.ink_span(x0, x1).y) if title.visible else y

	## Where the words of a left-aligned tagline end.
	func _tagline_end(x: float, w: float, fs: int) -> float:
		return x + minf(w, tagline.get_theme_font("font").get_string_size(tagline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)

	## The same for the tagline's own words (they are much shorter than their box).
	func _tagline_under_title(y: float, x: float, w: float, fs: int) -> float:
		if not tagline.visible:
			return y
		var tw := minf(w, tagline.get_theme_font("font").get_string_size(tagline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if tagline.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x += (w - tw) * 0.5
		return _under_title(y, x, x + tw)

	func _place_tagline(x: float, y: float, w: float, fs: int) -> float:
		if not tagline.visible:
			return y
		tagline.add_theme_font_size_override("font_size", fs)
		tagline.position = Vector2(x, y)
		tagline.size = Vector2(w, 0)
		return y + tagline.get_combined_minimum_size().y

	## S1 Corner Ghost
	func _lay_ghost(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var s := clampf(minf(W, H) * 0.1, 52.0, 76.0)
		var gap := 8.0
		var util_w := float(utils.size()) * (s + gap) - gap
		var tw := W * 0.48 if wide else W - pad * 2.0
		var ty := pad + (0.0 if wide else s + 26.0)
		var tsc: float = float(kit.cfg.get("title_scale", 1.0))   # optional: a smaller title (ghost layout)
		var tdx: float = float(kit.cfg.get("title_dx", 0.0))      # optional: the title (and tagline) moved right
		var bottom := _place_title(Rect2(pad + 6.0 + tdx, ty, tw * tsc, H * (0.24 if wide else 0.17) * tsc))
		# 2026-12-23: a title painted in the picture (cfg "art_title"): the tagline and the rows start under it
		var band := painted_title_band()
		if band.x >= 0.0:
			bottom = maxf(bottom, band.y)
		bottom = _place_tagline(pad + 8.0 + tdx, bottom + 4.0, tw, 18 if wide else 20)
		var pitch := clampf((H - bottom - pad - 20.0) / float(maxi(1, mains.size())), 48.0, H * 0.09)
		var fs := int(clampf(pitch * 0.42, 18.0, 30.0))
		var end := _rows(mains, pad + 10.0, bottom + 18.0, tw, pitch, fs)
		# T2 + ← Hub: hexagons top-right
		_icons(utils, W - pad - util_w, pad, s, gap)
		caption.position = Vector2(W - pad - util_w, pad + s + 2.0)
		caption.size = Vector2(util_w, 24.0)
		if wide:
			_put_logo(Rect2(W * 0.52, H * 0.22, W * 0.44, H * 0.7))
			back.ring = Rect2(W * 0.74 - H * 0.36, H * 0.57 - H * 0.36, H * 0.72, H * 0.72)
		else:
			var lh := H - end - pad
			_put_logo(Rect2(W * 0.2, end + 6.0, W * 0.6, lh))
			if lh > 80.0:
				back.ring = Rect2(W * 0.5 - lh * 0.5, end + 6.0, lh, lh)

	## S2 Center Ring
	func _lay_ring(W: float, H: float, wide: bool) -> void:
		var pad := 20.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util"])
		var hub: Array = _of(["hub"])
		var tw := minf(W - pad * 2.0, 760.0)
		var bottom := _place_title(Rect2((W - tw) * 0.5, H * 0.04, tw, H * (0.2 if wide else 0.15)))
		bottom = _place_tagline((W - tw) * 0.5, bottom, tw, 18 if wide else 20)
		var s := clampf(minf(W, H) * 0.085, 48.0, 64.0)
		var foot := H - pad - s - 28.0
		var top := bottom + 14.0
		foot -= float(kit.cfg.get("ring_foot", 0.0))   # optional: room the game keeps for its own switch above the icons
		var few := mains.size() <= 2   # 2026-12-24: one or two rows get a big ring with the drawing beside or above it (was a tiny ring on an empty screen)
		var ltop := top
		if few and not wide:
			top += (foot - top) * 0.52
		var pitch := clampf((foot - top) / (float(maxi(1, mains.size())) + 0.6), 48.0, H * 0.1)
		var fs := int(clampf(pitch * 0.4, 18.0, 30.0))
		if few:
			top += maxf(0.0, (foot - top - pitch * (float(mains.size()) + 0.3)) * 0.5)
		var y := top
		var rw := minf(W * 0.8, 520.0)
		for i in mains.size():
			var e: Dictionary = mains[i]
			var on: bool = entries.find(e) == sel
			var b: Button = e.btn
			var p := pitch * (1.3 if on else 1.0)
			b.add_theme_font_size_override("font_size", int(fs * (1.3 if on else 0.9)))
			_put(b, Rect2((W - rw) * 0.5, y, rw, maxf(p - 4.0, 48.0)))
			y += p
		var mid := (top + y) * 0.5
		var d := minf(minf(W * 0.92, (y - top) * 1.35), H * 0.8)
		if few:
			d = minf(foot - (ltop if wide else ltop + (foot - ltop) * 0.5), W * 0.6)
		back.ring = Rect2(W * 0.5 - d * 0.5, mid - d * 0.5, d, d)
		if few and logo:
			logo.modulate.a = 1.0   # it stands free, nothing on top of it
		if not few:
			_put_logo(Rect2(W * 0.5 - d * 0.3, mid - d * 0.3, d * 0.6, d * 0.6))
		elif wide:
			_put_logo(Rect2(pad, ltop, W * 0.5 - d * 0.5 - pad * 2.0, foot - ltop))
		else:
			_put_logo(Rect2(pad, ltop, W - pad * 2.0, (foot - ltop) * 0.48))
		var util_w := float(utils.size()) * (s + 10.0) - 10.0
		_icons(utils, (W - util_w) * 0.5, H - pad - s - 22.0, s, 10.0)
		caption.position = Vector2(0, H - pad - 22.0)
		caption.size = Vector2(W, 22.0)
		for e in hub:
			(e.btn as Button).add_theme_font_size_override("font_size", 18)
			_put(e.btn, Rect2(pad * 0.5, pad * 0.5, 110.0, 48.0))

	## S3 Rail List
	func _lay_rail(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var rows := _of(["resume", "quick", "main", "util", "hub"])
		var tw := W * 0.5 if wide else W - pad * 2.0
		var bottom := _place_title(Rect2(pad, pad, tw, H * (0.16 if wide else 0.12)))
		var sfs := int(clampf(H * 0.035, 18.0, 34.0))
		sub_title.add_theme_font_size_override("font_size", sfs)
		sub_title.position = Vector2(pad + 4.0, bottom)
		sub_title.size = Vector2(tw, 0)
		bottom += sub_title.get_combined_minimum_size().y
		tagline.visible = false
		var pitch := clampf((H - bottom - pad - 10.0) / float(maxi(1, rows.size())), 48.0, H * 0.085)
		var fs := int(clampf(pitch * 0.4, 16.0, 26.0))
		var rw := W * 0.38 if wide else minf(W - pad * 2.0, 480.0)
		# A low wide window (large text): the list does not fit one column, so 🏆 ⚙ and Hub stand beside the
		# modes (until 2026-12-24 they fell off the bottom).
		if wide and bottom + 12.0 + pitch * rows.size() > H - 8.0:
			var half: Array = [_of(["resume", "quick", "main"]), _of(["util", "hub"])]
			var most := maxi(half[0].size(), half[1].size())
			pitch = clampf((H - bottom - pad - 10.0) / float(maxi(1, most)), 40.0, 62.0)
			fs = int(clampf(pitch * 0.4, 16.0, 26.0))
			var cw := W * 0.32
			for i in 2:
				_rows(half[i], pad + i * (cw + 14.0), bottom + 12.0, cw, pitch, fs)
		else:
			_rows(rows, pad, bottom + 12.0, rw, pitch, fs)
		if wide:
			_put_logo(Rect2(W * 0.46, H * 0.1, W * 0.52, H * 0.85))
		else:
			#_put_logo(Rect2(W * 0.4, H * 0.45, W * 0.6, H * 0.5))
			# [Dec-2026 audit] the picture starts right of the longest label (at text size 1.4 it
			# covered "ACHIEVEMENTS" / "STATISTICS" in Gin Rummy) and is left out when no room is left.
			var label_end := 0.0
			for e in rows:
				var rb: Button = e.btn
				label_end = maxf(label_end, menu_font.get_string_size(rb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			var lx := maxf(W * 0.4, pad + label_end + 56.0)
			if W - lx > W * 0.22:
				_put_logo(Rect2(lx, H * 0.45, W - lx, H * 0.5))
			else:
				_put_logo(Rect2())

	## S4 Monument
	func _lay_monument(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var tw := W * 0.52 if wide else W - pad * 2.0
		var bottom := _place_title(Rect2(pad, pad, tw, H * (0.34 if wide else 0.22)))
		bottom = _place_tagline(pad + 4.0, bottom, tw, 18)
		var s := clampf(minf(W, H) * 0.075, 48.0, 60.0)
		var pitch := clampf(H * 0.075, 52.0, 72.0)
		var fs := int(clampf(pitch * 0.46, 22.0, 32.0))
		var bw := minf(tw * 0.7, 340.0)
		var cx := pad + tw * 0.5
		var end := _rows(mains, cx - bw * 0.5, bottom + 14.0, bw, pitch, fs)
		for e in mains:
			(e.btn as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
		_icons(utils, pad, H - pad - s, s, 6.0)
		caption.position = Vector2(pad, H - pad - s - 26.0)
		caption.size = Vector2(W * 0.5, 22.0)
		if wide:
			_put_logo(Rect2(W * 0.5, H * 0.14, W * 0.46, H * 0.86))
		else:
			_put_logo(Rect2(W * 0.05, end + 4.0, W * 0.9, H - end - s - pad * 2.0))

	## S5 Ornate Scroll (portrait-native; MENU_STYLES §S5). Title centred with flourishes; rows left at
	## x ≈ 22 % with a hairline under each (Frame "scroll_row"), the picked one a lit diamond (the spec's
	## diamond round every icon would be a box per row, §19f); a gold rail at x ≈ 7 %; ❓🏆🏅📊⚙ bare over
	## a bottom ornament; ← Hub small, top-left; the hero art on the right half.
	func _lay_scroll(W: float, H: float, wide: bool) -> void:
		var pad := 20.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util"])
		var hub: Array = _of(["hub"])
		for e in hub:
			(e.btn as Button).add_theme_font_size_override("font_size", 17)
			_put(e.btn, Rect2(pad * 0.5, pad * 0.5, 110.0, 48.0))
		var tw := minf(W * (0.56 if wide else 0.8), 760.0)
		var tx := (W * (0.5 if not wide else 0.36)) - tw * 0.5
		var ty := H * (0.1 if wide else 0.085) + 20.0
		var bottom := _place_title(Rect2(tx, ty, tw, H * (0.2 if wide else 0.13)))
		back.deco_rect = Rect2(tx, ty, tw, bottom - ty)
		bottom = _place_tagline(tx, bottom + 22.0, tw, 17 if wide else 19)
		var s := clampf(minf(W, H) * 0.08, 48.0, 60.0)
		var foot := H - pad - s - 20.0
		var top := bottom + 22.0
		var n := maxi(1, mains.size())
		var pitch := clampf((foot - top - 24.0) / float(n), 50.0, H * 0.087 if not wide else H * 0.12)
		var fs := int(clampf(pitch * 0.38, 17.0, 26.0))
		var rail_x := W * (0.07 if not wide else 0.05)
		var text_x := W * (0.15 if not wide else 0.1)
		var rw := W * (0.62 if not wide else 0.5)
		var used := pitch * float(mains.size())
		var y := top + maxf(0.0, (foot - top - used) * (0.3 if mains.size() > 2 else 0.4))
		var y0 := y
		for e in mains:
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			b.set_meta("text_x", text_x - rail_x)
			var nb := StyleBoxEmpty.new()
			nb.content_margin_left = text_x - rail_x
			b.add_theme_stylebox_override("normal", nb)
			_put(b, Rect2(rail_x, y, rw, maxf(pitch - 4.0, 48.0)))
			if e.has("row_frame"):
				(e.row_frame as Frame).set_meta("text_x", text_x - rail_x)
			y += pitch
		back.deco_lines = PackedVector2Array([Vector2(rail_x, y0 - 10.0), Vector2(rail_x, y - 6.0)])
		# T2 over the bottom ornament
		var uw := float(utils.size()) * (s + 12.0) - 12.0
		var ux := (W - uw) * 0.5
		_icons(utils, ux, H - pad - s - 14.0, s, 12.0)
		back.deco_lines.append(Vector2(W * 0.12, H - pad - 6.0))
		back.deco_lines.append(Vector2(W * 0.88, H - pad - 6.0))
		caption.position = Vector2(0, H - pad - s - 40.0)
		caption.size = Vector2(W, 22.0)
		if wide:
			_put_logo(Rect2(W * 0.56, H * 0.14, W * 0.4, H * 0.66))
		else:
			var lx := text_x + rw * 0.55
			_put_logo(Rect2(lx, top, W - lx - pad * 0.5, minf(foot - top, (W - lx) * 1.2)))

	## S6 Stone Slabs
	func _lay_slabs(W: float, H: float, wide: bool) -> void:
		var pad := 18.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util"])
		var hub: Array = _of(["hub"])
		var s := clampf(minf(W, H) * 0.09, 48.0, 64.0)
		_icons(utils, pad, pad, s, 6.0)
		caption.position = Vector2(pad, pad + s)
		caption.size = Vector2(float(utils.size()) * (s + 6.0), 22.0)
		var top := pad + s + 22.0
		var bottom := 0.0
		var cover_rect := Rect2()
		if bool(kit.cfg.get("cover", false)):
			# cfg "cover": true: the logo drawing is a cover picture (title painted in) that takes the
			# title's place at the top, as wide as the screen (Guess the Person, owner 2026-12-01).
			var cw := W - pad * 2.0
			var ch := minf(cw * 0.75, H * (0.5 if wide else 0.36))
			var w := minf(cw, ch / 0.75)
			cover_rect = Rect2(pad + (cw - w) * 0.5, top, w, ch)
			bottom = cover_rect.end.y
		else:
			bottom = _place_title(Rect2(pad, top, W - pad * 2.0, H * (0.22 if wide else 0.17)))
		bottom = _place_tagline(pad, bottom, W - pad * 2.0, 18 if wide else 20)
		var hub_h := 56.0
		var avail := H - bottom - pad - hub_h - 24.0
		# portrait: the kit's Skull Mode badge (bottom-right, up to 224 units high) would sit on the last slabs
		var skull: Variant = kit.get("_skull_badge")
		if not wide and skull != null and not bool(kit.cfg.get("cover", false)):
			avail = minf(avail, H - 232.0 - bottom - 16.0)
		var n := maxi(1, mains.size())
		var gap := clampf(avail * 0.04, 8.0, 18.0)
		var sh := clampf((avail - gap * float(n)) / float(n), 52.0, 96.0)
		var base_w := minf(W * (0.4 if wide else 0.78), 460.0)
		var fs := int(clampf(sh * 0.36, 18.0, 34.0))
		var used := float(mini(n, mains.size())) * (sh + gap) - gap
		var y := bottom + 16.0 + maxf(0.0, (avail - used) * 0.4)
		var palette: Array = kit.cfg.get("title_colors", [hi])
		for i in n:
			if i >= mains.size():
				break
			var e: Dictionary = mains[i]
			var w := base_w * (1.0 - 0.07 * float(mini(i, 4)))
			e["slab"] = kit.play_colour().darkened(0.25) if e.kind == "resume" else (palette[i % palette.size()] as Color).darkened(0.35)
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2((W - w) * 0.5, y, w, sh))
			y += sh + gap
		for e in hub:
			(e.btn as Button).add_theme_font_size_override("font_size", 18)
			e["slab"] = Color("5a5f6e")
			_put(e.btn, Rect2(pad, H - pad - hub_h, minf(150.0, W * 0.34), hub_h))
		if cover_rect.has_area():
			_put_cover(cover_rect)
		else:
			#var ms := minf(W * 0.3, H * 0.24)
			#_put_logo(Rect2(W - pad - ms, H - pad - ms, ms, ms))
			# [2026-12-18, owner] the mascot sat bottom-right, under the kit's Skull Mode badge (bottom-right,
			# 94-224 units up, 134 wide). Landscape: the empty left middle; portrait: centred between the
			# last slab and ← Hub, narrow enough to clear the badge, else left out.
			var badge_w := 140.0
			if wide:
				var ms := minf(minf(W * 0.24, H * 0.42), (W - base_w) * 0.5 - pad * 2.0)
				_put_logo(Rect2(pad * 2.0, maxf((H - ms) * 0.5, bottom + 14.0), ms, ms) if ms > 60.0 else Rect2())   # never on the tagline
			else:
				var y_end := y - gap + 8.0
				var room := H - pad - hub_h - 8.0 - y_end
				var ms := minf(minf(room, W * 0.3), (W * 0.5 - badge_w - pad) * 2.0)
				_put_logo(Rect2((W - ms) * 0.5, y_end + (room - ms) * 0.5, ms, ms) if ms > 60.0 else Rect2())

	## S7 Diegetic Cinema
	func _lay_cinema(W: float, H: float, wide: bool) -> void:
		var bar := H * (0.11 if wide else 0.06)
		back.bars = bar
		var ph := H - bar * 2.0
		var rows := _of(["resume", "quick", "main", "util", "hub"])
		var x := W * 0.06
		var pitch := clampf(ph * 0.06, 48.0, 54.0)
		var fs := int(clampf(pitch * 0.34, 15.0, 20.0))
		var list_h := pitch * float(rows.size())
		var tw := W * 0.5 if wide else W * 0.88
		var th := clampf(ph - list_h - 24.0, 60.0, ph * (0.3 if wide else 0.2))
		var ty := bar + ph - list_h - th - 12.0
		ty = maxf(ty, bar + 8.0)
		var bottom := _place_title(Rect2(x + W * 0.04, ty, tw, th))
		# A low wide window (large text): 🏆 ⚙ and Hub stand beside the modes, and the drawing makes room for
		# them (until 2026-12-24 the last rows fell off the bottom).
		var two := wide and bottom + 8.0 + pitch * rows.size() > H - 8.0
		if two:
			var half: Array = [_of(["resume", "quick", "main"]), _of(["util", "hub"])]
			pitch = clampf((H - bottom - 20.0) / float(maxi(half[0].size(), half[1].size())), 40.0, 54.0)
			for i in 2:
				_rows(half[i], x + i * W * 0.32, bottom + 8.0, W * 0.3, pitch, fs)
			_put_logo(Rect2())
		else:
			_rows(rows, x, bottom + 8.0, W * (0.36 if wide else 0.7), pitch, fs)
		if two:
			pass
		elif wide:
			_put_logo(Rect2(W * 0.5, bar + ph * 0.08, W * 0.46, ph * 0.84))
		else:
			_put_logo(Rect2(W * 0.18, bar + 10.0, W * 0.64, maxf(0.0, ty - bar - 20.0)))


	## The colour of item i: the title palette, Resume in the PLAY colour.
	func _tint(e: Dictionary, i: int) -> Color:
		var pal: Array = kit.cfg.get("title_colors", [hi])
		var c: Color = kit.play_colour().darkened(0.2) if e.kind == "resume" else pal[i % pal.size()]
		e["tint"] = c
		return c

	func _tint_icons(list: Array) -> void:
		for i in list.size():
			var e: Dictionary = list[i]
			var c := _tint(e, i + 1)
			if e.has("frame"):
				(e.frame as Frame).color = c
				(e.frame as Frame).queue_redraw()

	## S8 Diagonal Split
	func _lay_split(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		_tint_icons(utils)
		var band_h := H * (0.4 if wide else 0.28)
		var slope := H * 0.07
		var bc: Color = (kit.cfg.get("title_colors", [hi]) as Array)[0]
		back.band = PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, band_h - slope), Vector2(0, band_h + slope)])
		back.band_color = Color(bc.darkened(0.6), 0.95)
		var tw := W * (0.62 if wide else 1.0) - pad * 2.0
		var bottom := _place_title(Rect2(pad, pad, tw, band_h * 0.6))
		_place_tagline(pad, bottom, tw, 18 if wide else 19)
		var s := clampf(minf(W, H) * 0.085, 48.0, 62.0)
		var top := band_h + slope + 18.0
		var foot := H - pad - s - 34.0
		var pitch := clampf((foot - top) / float(maxi(1, mains.size())), 58.0, 96.0)
		var fs := int(clampf(pitch * 0.34, 18.0, 30.0))
		var bw := minf(W * (0.46 if wide else 0.8), 520.0)
		var y := top
		for i in mains.size():
			var e: Dictionary = mains[i]
			_tint(e, i)
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			# each tab steps left a little, following the slant
			_put(b, Rect2(W - pad - bw - float(i) * pad * 0.7, y, bw, pitch - 12.0))
			y += pitch
		_icons(utils, pad, H - pad - s, s, 8.0)
		caption.position = Vector2(pad, H - pad - s - 26.0)
		caption.size = Vector2(W * 0.6, 22.0)
		if wide:
			_put_logo(Rect2(W * 0.03, top, W * 0.4, foot - top))
		else:
			_put_logo(Rect2())

	## S9 Arcade Marquee
	func _lay_marquee(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		_tint_icons(utils)
		var sw := minf(W - pad * 2.0, 760.0)
		var sh := H * (0.24 if wide else 0.17)
		var sign := Rect2((W - sw) * 0.5, pad + 6.0, sw, sh)
		back.bulbs = sign
		back.bulb_color = Color("ffe9a0")
		_place_title(sign.grow(-24.0))
		title.position.y = sign.position.y + (sign.size.y - title.used_height()) * 0.5
		var y0 := _place_tagline(pad, sign.end.y + 12.0, W - pad * 2.0, 18 if wide else 20)
		var s := clampf(minf(W, H) * 0.095, 50.0, 70.0)
		var foot := H - pad - s - 34.0
		var cols := 2 if (wide or mains.size() > 4) and mains.size() > 1 else 1
		var rows := ceili(float(mains.size()) / float(cols))
		var gap := 14.0
		var bh := clampf((foot - y0 - 14.0 - gap * float(rows)) / float(maxi(1, rows)), 54.0, 84.0)
		var bw := minf((W - pad * 2.0 - gap * float(cols - 1)) / float(cols), 360.0 if cols == 2 else 460.0)
		var total_w := bw * float(cols) + gap * float(cols - 1)
		var total_h := bh * float(rows) + gap * float(rows - 1)
		var top := y0 + maxf(14.0, (foot - y0 - total_h) * 0.45)
		var fs := int(clampf(bh * 0.32, 18.0, 28.0))
		# [Dec-2026 audit] at text size 1.4 two columns get narrow and the label was cut
		# ("QUICK PLA" in Speed): shrink the one shared size until the widest label fits its pill.
		var room := bw - 40.0
		for e in mains:
			var b0: Button = e.btn
			while fs > 13 and menu_font.get_string_size(b0.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
				fs -= 1
		for i in mains.size():
			var e: Dictionary = mains[i]
			_tint(e, i)
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2((W - total_w) * 0.5 + float(i % cols) * (bw + gap), top + float(i / cols) * (bh + gap), bw, bh))
		var uw := float(utils.size()) * (s + 12.0) - 12.0
		_icons(utils, (W - uw) * 0.5, H - pad - s, s, 12.0)
		caption.position = Vector2(0, H - pad - s - 26.0)
		caption.size = Vector2(W, 22.0)
		var ls := minf(W, H) * 0.24
		var free_top := top + total_h + 10.0
		if foot - free_top > ls * 0.6:
			_put_logo(Rect2((W - ls * 1.4) * 0.5, free_top, ls * 1.4, foot - free_top))
		else:
			_put_logo(Rect2())

	## S10 Bento Grid
	func _lay_bento(W: float, H: float, wide: bool) -> void:
		var pad := 18.0
		var gap := 12.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		_tint_icons(utils)
		var tw := W * (0.46 if wide else 1.0) - pad * 2.0
		var bottom := _place_title(Rect2(pad, pad, tw, H * (0.24 if wide else 0.14)))
		bottom = _place_tagline(pad, bottom, tw, 18 if wide else 19)
		var area: Rect2
		if wide:
			area = Rect2(W * 0.48, pad, W * 0.52 - pad, H - pad * 2.0)
			_put_logo(Rect2(pad, bottom + 10.0, W * 0.42, H - bottom - pad - 54.0))   # 44 of it: the footer line under the drawing
		else:
			area = Rect2(pad, bottom + 14.0, W - pad * 2.0, H - bottom - pad - 14.0)
			_put_logo(Rect2())
		# the first tile spans the width and is taller; the rest two per row; then one row of small tiles
		var n := mains.size()
		var main_rows := 1 + ceili(float(maxi(0, n - 1)) / 2.0)
		var urow := clampf(area.size.y * 0.13, 52.0, 76.0)
		var unit := clampf((area.size.y - urow - 24.0 - gap * float(main_rows)) / (float(main_rows) + 0.6), 52.0, 112.0)  # [2026-11-23] not so big
		var y := area.position.y
		var cw := (area.size.x - gap) * 0.5
		for i in n:
			var e: Dictionary = mains[i]
			_tint(e, i)
			var b: Button = e.btn
			var r: Rect2
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			if i == 0:
				r = Rect2(area.position.x, y, area.size.x, unit * 1.3)
				y += unit * 1.3 + gap
				b.add_theme_font_size_override("font_size", int(clampf(unit * 0.4, 22.0, 44.0)))
			else:
				var c := (i - 1) % 2
				var alone := c == 0 and i == n - 1
				r = Rect2(area.position.x + float(c) * (cw + gap), y, area.size.x if alone else cw, unit)
				if c == 1 or alone:
					y += unit + gap
				b.add_theme_font_size_override("font_size", int(clampf(unit * 0.28, 16.0, 26.0)))
			_put(b, r)
		var uc := utils.size()
		var us := minf((area.size.x - gap * float(uc - 1)) / float(maxi(1, uc)), urow)
		var uw := us * float(uc) + gap * float(uc - 1)
		var uy := area.end.y - us
		if not wide and uy - y > 110.0:
			_put_logo(Rect2(area.position.x, y + 6.0, area.size.x, uy - y - 40.0))   # the art fills the gap
		_icons(utils, area.position.x + (area.size.x - uw) * 0.5, uy, us, gap)
		caption.position = Vector2(area.position.x, uy - 24.0)
		caption.size = Vector2(area.size.x, 22.0)

	## S11 Sticker Board
	func _lay_stickers(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		# (until 2026-12-24 the Hub button was a sticker under PLAY: it landed on the faces in the owner's pictures)
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		_tint_icons(utils)
		var tw := W - pad * 2.0
		var bottom := _place_title(Rect2(pad, pad + 4.0, tw, H * (0.22 if wide else 0.16)))
		_tilt_title(title.size * 0.5)
		var tfs := 18 if wide else 20
		bottom = _place_tagline(pad, _tagline_under_title(bottom, pad, tw, tfs) + 8.0, tw, tfs)
		var s := clampf(minf(W, H) * 0.1, 52.0, 72.0)
		var foot := H - pad - s - 34.0
		var n := mains.size()
		var cols := 2 if wide and n > 2 else 1
		var rows := ceili(float(n) / float(cols))
		var gap := 18.0
		var bw := minf(W * (0.34 if cols == 2 else 0.72), 440.0)
		var half := bw * 0.5 * float(cols) + gap * float(cols - 1) + W * 0.03   # half the width the buttons take
		bottom = _under_title(bottom, W * 0.5 - half, W * 0.5 + half)
		var bh := clampf((foot - bottom - 20.0 - gap * float(rows)) / float(maxi(1, rows)), 54.0, 90.0)
		var total_h := bh * float(rows) + gap * float(rows - 1)
		var top := bottom + 20.0 + maxf(0.0, (foot - bottom - 20.0 - total_h) * (0.12 if n == 1 else 0.4))   # one button: high up, clear of the picture
		var fs := int(clampf(bh * 0.34, 18.0, 30.0))
		for i in n:
			var e: Dictionary = mains[i]
			var b: Button = e.btn
			if e.kind == "hub":
				e["tint"] = Color("5a5f6e")
			else:
				_tint(e, i)
			b.add_theme_font_size_override("font_size", fs if e.kind != "hub" else int(fs * 0.75))
			var col := i % cols
			var row := i / cols
			var w := bw * (0.6 if e.kind == "hub" else 1.0)
			var cx := W * 0.5 + (float(col) - float(cols - 1) * 0.5) * (bw + gap * 2.0) + sin(float(i) * 2.3) * W * 0.03
			var r := Rect2(cx - w * 0.5, top + float(row) * (bh + gap), w, bh)
			_put(b, r)
			b.pivot_offset = r.size * 0.5
			b.rotation = deg_to_rad(-4.0 if i % 2 == 0 else 3.5)
		var uw := float(utils.size()) * (s + 12.0) - 12.0
		_icons(utils, (W - uw) * 0.5, H - pad - s, s, 12.0)
		for i in utils.size():
			var ub: Button = utils[i].btn
			ub.pivot_offset = Vector2(s, s) * 0.5
			ub.rotation = deg_to_rad(6.0 if i % 2 == 0 else -6.0)
		caption.position = Vector2(0, H - pad - s - 26.0)
		caption.size = Vector2(W, 22.0)
		var ls := minf(W, H) * 0.22
		if wide:
			_put_logo(Rect2(W - pad - ls * 1.2, H * 0.42, ls * 1.2, ls * 1.2))
		else:
			_put_logo(Rect2(W - pad - ls, minf(top + total_h + 4.0, foot - ls), ls, ls))

	## S12 Filigree Crest
	func _lay_crest(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var tw := minf(W * (0.62 if wide else 0.86), 820.0)
		var ty := H * (0.1 if wide else 0.12)
		var bottom := _place_title(Rect2((W - tw) * 0.5, ty, tw, H * (0.22 if wide else 0.14)))
		back.deco_rect = Rect2((W - tw) * 0.5, ty, tw, bottom - ty)
		bottom = _place_tagline((W - tw) * 0.5, bottom + 26.0, tw, 17 if wide else 19)
		var s := clampf(minf(W, H) * 0.075, 48.0, 58.0)
		var foot := H - pad - s - 30.0
		var top := bottom + 22.0
		var pitch := clampf((foot - top) / (float(maxi(1, mains.size())) + 0.5), 48.0, 60.0)
		var fs := int(clampf(pitch * 0.4, 17.0, 24.0))
		var rw := minf(W * 0.7, 440.0)
		var used := pitch * float(mains.size())
		var y := top + maxf(0.0, (foot - top - used) * 0.35)
		var end := _rows(mains, (W - rw) * 0.5, y, rw, pitch, fs)
		_put_logo(Rect2(W * 0.5 - (end - y) * 0.6, y - 10.0, (end - y) * 1.2, end - y + 20.0))
		# T2 bottom-left, ← Hub bottom-right
		var u := utils.filter(func(e): return e.kind == "util")
		_icons(u, pad, H - pad - s, s, 8.0)
		for e in utils:
			if e.kind == "hub":
				_icons([e], W - pad - s, H - pad - s, s, 0.0)
		caption.position = Vector2(pad, H - pad - s - 26.0)
		caption.size = Vector2(W * 0.6, 22.0)

	## S13 Holo Panel
	func _lay_holo(W: float, H: float, wide: bool) -> void:
		var pad := 20.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var tw := W * (0.5 if wide else 1.0) - pad * 2.0
		var bottom := _place_title(Rect2(pad + 6.0, pad, tw, H * (0.17 if wide else 0.11)))
		bottom = _place_tagline(pad + 8.0, bottom, tw, 17 if wide else 18)
		var s := clampf(minf(W, H) * 0.085, 48.0, 62.0)
		var pad_h := H * (0.0 if wide else 0.2)
		var panel: Rect2
		if wide:
			panel = Rect2(pad, bottom + 14.0, W * 0.6, H - bottom - pad - 28.0)
		else:
			panel = Rect2(pad, bottom + 16.0, W - pad * 2.0, H - bottom - pad - 16.0 - pad_h)
		# [2026-12-18, owner] with one or two rows the frame stayed full height, nearly empty: it now
		# hugs its rows (never shorter than the chip column in two columns), centred in its old room in
		# landscape; in portrait the art below gets the space back.
		var chip_rows := ceili(float(utils.size()) / 2.0)
		var need := maxf(float(mains.size()) * 78.0, float(chip_rows) * (s + 8.0)) + 36.0
		if need < panel.size.y:
			if wide:
				panel.position.y += (panel.size.y - need) * 0.4
			else:
				pad_h += panel.size.y - need
			panel.size.y = need
		back.deco_rect = panel
		var inner := panel.grow(-18.0)
		# var col_w := s + 8.0
		# 2026-12-23: the rows make room for every chip column. With one column reserved, a second
		# column of chips (five or six icons beside four rows) sat on top of the first rows.
		var per_col := maxi(1, int((inner.size.y + 8.0) / (s + 8.0)))
		var col_w := float(ceili(float(utils.size()) / float(per_col))) * (s + 8.0)
		var rows_w := inner.size.x - col_w - 14.0
		var pitch := clampf(inner.size.y / float(maxi(1, mains.size())), 52.0, 78.0)
		var fs := int(clampf(pitch * 0.34, 17.0, 26.0))
		var used := pitch * float(mains.size())
		var y := inner.position.y + maxf(0.0, (inner.size.y - used) * 0.15)
		for i in mains.size():
			var b: Button = mains[i].btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2(inner.position.x + 10.0 + float(i) * 4.0, y, rows_w - 10.0, pitch - 12.0))
			y += pitch
		# chips: a column at the panel's right edge (two columns when they don't fit)
		for i in utils.size():
			var cx := inner.end.x - s - float(i / per_col) * (s + 8.0)
			var cy := inner.position.y + float(i % per_col) * (s + 8.0)
			_icons([utils[i]], cx, cy, s, 0.0)
		caption.position = Vector2(panel.position.x, panel.end.y + 4.0)
		caption.size = Vector2(panel.size.x, 22.0)
		if wide:
			var lx := panel.end.x + 20.0
			var lw := W - lx - pad
			back.deco_rect2 = Rect2(lx, H * 0.78, lw, lw * 0.4)
			_put_logo(Rect2(lx + lw * 0.1, H * 0.2, lw * 0.8, H * 0.55))
		else:
			var pw := W * 0.6
			back.deco_rect2 = Rect2((W - pw) * 0.5, H - pad - pw * 0.25, pw, pw * 0.25)
			_put_logo(Rect2(W * 0.2, panel.end.y + 6.0, W * 0.6, maxf(0.0, pad_h - pw * 0.12 - 10.0)))   # was W * 0.3 .. 0.4 wide

	## S14 Cut-out
	func _lay_ransom(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		_tint_icons(utils)
		for e in utils:
			if e.has("frame"):
				(e.frame as Frame).color = Color(0.06, 0.06, 0.06)
				(e.frame as Frame).queue_redraw()
		var tw := W * (0.55 if wide else 0.9) - pad
		var bottom := _place_title(Rect2(pad + 6.0, pad + 8.0, tw, H * (0.36 if wide else 0.24)))
		_tilt_title(Vector2(0, title.size.y * 0.5))
		var tfs := 18 if wide else 19
		bottom = _place_tagline(pad + 8.0, _tagline_under_title(bottom, pad + 8.0, tw, tfs) + 10.0, tw, tfs)
		var s := clampf(minf(W, H) * 0.09, 50.0, 66.0)
		var foot := H - pad - s - 34.0
		var bw := minf(W * (0.4 if wide else 0.72), 440.0)
		var bx := W - pad - bw   # the left end of the leftmost button (the same steps as `x` below)
		for i in mains.size():
			bx = minf(bx, W - pad - bw - float(i % 2) * W * 0.05 - float(i) * W * 0.015)
		bottom = _under_title(bottom, bx, W - pad)
		var top := bottom + 18.0
		# 2026-12-25: a long list ran into the icons in a wide window (Dots and Boxes, text 1.4). The buttons stand
		# beside the title there, so the list may start higher: under the letters above it, not under the tagline.
		var need := 56.0 * float(mains.size())
		if wide and top + need > foot and (not tagline.visible or _tagline_end(pad + 8.0, tw, tfs) < bx):
			top = minf(top, maxf(_under_title(pad, bx, W - pad) + 18.0, foot - need))
		var pitch := clampf((foot - top) / float(maxi(1, mains.size())), 56.0, 86.0)
		var fs := int(clampf(pitch * 0.34, 18.0, 30.0))
		var y := top + maxf(0.0, (foot - top - pitch * float(mains.size())) * 0.3)
		for i in mains.size():
			var b: Button = mains[i].btn
			b.add_theme_font_size_override("font_size", fs)
			var x := W - pad - bw - float(i % 2) * W * 0.05 - float(i) * W * 0.015
			var r := Rect2(x, y, bw, pitch - 14.0)
			if i == 0:
				b.alignment = HORIZONTAL_ALIGNMENT_CENTER   # the word in the middle of its PLAY look
			elif not wide:
				# 2026-12-31: black words stood on the coloured side of a phone; they start right of the slash
				var pale := W * (0.62 - 0.24 * y / H) + 12.0
				if W - 8.0 - pale >= b.get_combined_minimum_size().x:
					r = Rect2(maxf(x, pale), y, W - 8.0 - maxf(x, pale), r.size.y)
					# a long word (MULTIJUGADOR) in smaller letters, not cut off (its minimum size says nothing: clip_text)
					var f := b.get_theme_font("font")
					var small := fs
					var icon_w := (float(fs) * 1.7 if b.icon != null else 0.0) + 28.0
					while small > 16 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + icon_w > r.size.x:
						small -= 1
					b.add_theme_font_size_override("font_size", small)
			_put(b, r)
			b.pivot_offset = r.size * 0.5
			b.rotation = deg_to_rad(-3.0 if i % 2 == 0 else 2.5)
			y += pitch
		var uw := float(utils.size()) * (s + 10.0) - 10.0
		_icons(utils, (W - uw) * 0.5, H - pad - s, s, 10.0)
		for i in utils.size():
			var ub: Button = utils[i].btn
			ub.pivot_offset = Vector2(s, s) * 0.5
			ub.rotation = deg_to_rad(5.0 if i % 2 == 0 else -5.0)
		caption.position = Vector2(0, H - pad - s - 26.0)
		caption.size = Vector2(W, 22.0)
		var ls := minf(W, H) * 0.3
		if wide:
			_put_logo(Rect2(pad, H * 0.45, W * 0.32, H * 0.4))
		else:
			_put_logo(Rect2(pad, foot - ls * 0.9, ls, ls * 0.9))

	## S15 Tavern Board
	func _lay_tavern(W: float, H: float, wide: bool) -> void:
		var pad := 20.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util"])
		var hub: Array = _of(["hub"])
		for e in utils:
			_tint(e, 0)
			if e.has("frame"):
				(e.frame as Frame).color = Color("c9a24a")
				(e.frame as Frame).queue_redraw()
		var tw := minf(W - pad * 2.0, 760.0)
		var bottom := _place_title(Rect2((W - tw) * 0.5, pad + 34.0, tw, H * (0.2 if wide else 0.13)))
		bottom = _place_tagline((W - tw) * 0.5, bottom, tw, 17 if wide else 19)
		var s := clampf(minf(W, H) * 0.08, 48.0, 60.0)
		var bw := minf(W * (0.5 if wide else 0.88), 540.0)
		var board := Rect2((W - bw) * 0.5, bottom + 14.0, bw, H - bottom - pad - s * 0.5 - 28.0)
		if wide and logo:
			board.position.x = W * 0.08
		# [2026-12-18, owner] one or two rows on a full-height board looked empty: the board hugs its
		# rows (84 a row + its frame + the icons on its edge); landscape centres it, portrait puts the
		# art in the room left under it.
		var room_h := board.size.y
		var need := float(mains.size()) * 96.0 + 56.0 + s * 0.5 + 20.0
		var art_below := Rect2()
		if need < board.size.y:
			if wide:
				board.position.y += (board.size.y - need) * 0.4
			board.size.y = need
			if not wide and room_h - need > 110.0:
				art_below = Rect2(W * 0.2, board.end.y + s * 0.5 + 30.0, W * 0.6, room_h - need - s * 0.5 - 20.0)
		back.deco_rect = board
		var inner := board.grow(-28.0)
		inner.size.y -= s * 0.5
		var gap := 12.0
		var bh := clampf((inner.size.y - gap * float(mains.size() - 1)) / float(maxi(1, mains.size())), 52.0, 84.0)
		var fs := int(clampf(bh * 0.36, 18.0, 30.0))
		var y := inner.position.y + maxf(0.0, (inner.size.y - (bh + gap) * float(mains.size()) + gap) * 0.2)
		for e in mains:
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2(inner.position.x, y, inner.size.x, bh))
			y += bh + gap
		# T2 icons sit on the board's bottom edge
		var uw := float(utils.size()) * (s + 10.0) - 10.0
		_icons(utils, board.get_center().x - uw * 0.5, board.end.y - s * 0.5, s, 10.0)
		caption.position = Vector2(board.position.x, board.end.y + s * 0.5 + 2.0)
		caption.size = Vector2(board.size.x, 22.0)
		for e in hub:
			(e.btn as Button).add_theme_font_size_override("font_size", 18)
			_put(e.btn, Rect2(pad * 0.5, pad * 0.5, 120.0, 48.0))
			(e.btn as Button).add_theme_color_override("font_color", Color("f2e3bd"))
		if wide:
			_put_logo(Rect2(board.end.x + 20.0, H * 0.25, W - board.end.x - pad - 20.0, H * 0.6))
		else:
			_put_logo(art_below)   # was Rect2(): no art in portrait

	## S16 Brass Plaque
	func _lay_brass(W: float, H: float, wide: bool) -> void:
		var pad := 20.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util"])
		var hub: Array = _of(["hub"])
		for e in utils:
			if e.has("frame"):
				(e.frame as Frame).color = Color("c9a24a")
				(e.frame as Frame).queue_redraw()
		var s := clampf(minf(W, H) * 0.08, 48.0, 60.0)
		var pw := minf(W * (0.5 if wide else 0.84), 520.0)
		var px := (W - pw) * 0.5
		var badge_h := H * (0.2 if wide else 0.13)
		var badge := Rect2(px - pw * 0.06, pad + 40.0, pw * 1.12, badge_h)
		back.deco_rect2 = badge
		var bottom := _place_title(badge.grow_individual(-24.0, -12.0, -24.0, -12.0))
		title.position.y = badge.position.y + (badge.size.y - title.used_height()) * 0.5
		var plate := Rect2(px, badge.end.y - 10.0, pw, H - badge.end.y - pad - s - 36.0)
		# [2026-12-18, owner] the plate hangs under the badge only as deep as its rows need (it stayed full
		# height round one or two plaques); in portrait the art takes the room left under it.
		var room_h := plate.size.y
		var need := 22.0 + 56.0 + float(mains.size()) * 76.0 + 44.0
		var art_below := Rect2()
		if need < plate.size.y:
			plate.size.y = need
			if not wide and room_h - need > 110.0:
				art_below = Rect2(W * 0.2, plate.end.y + 16.0, W * 0.6, room_h - need - 26.0)
		back.deco_rect = plate
		bottom = _place_tagline(plate.position.x + 20.0, plate.position.y + 22.0, pw - 40.0, 16 if wide else 18)
		var inner := Rect2(plate.position.x + 30.0, bottom + 10.0, pw - 60.0, plate.end.y - bottom - 34.0)
		var gap := 10.0
		var bh := clampf((inner.size.y - gap * float(mains.size() - 1)) / float(maxi(1, mains.size())), 48.0, 66.0)
		var fs := int(clampf(bh * 0.38, 17.0, 26.0))
		var y := inner.position.y + maxf(0.0, (inner.size.y - (bh + gap) * float(mains.size()) + gap) * 0.45)
		for e in mains:
			var b: Button = e.btn
			b.add_theme_font_size_override("font_size", fs)
			_put(b, Rect2(inner.position.x, y, inner.size.x, bh))
			y += bh + gap
		var uw := float(utils.size()) * (s + 10.0) - 10.0
		_icons(utils, (W - uw) * 0.5, H - pad - s, s, 10.0)
		caption.position = Vector2(0, H - pad - s - 26.0)
		caption.size = Vector2(W, 22.0)
		for e in hub:
			(e.btn as Button).add_theme_font_size_override("font_size", 18)
			_put(e.btn, Rect2(pad * 0.5, pad * 0.5, 120.0, 48.0))
		if wide:
			_put_logo(Rect2(plate.end.x + 30.0, H * 0.3, W - plate.end.x - pad - 30.0, H * 0.5))
		else:
			_put_logo(art_below)   # was Rect2(): no art in portrait

	## S17 Staircase
	func _lay_stagger(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var tw := W * (0.5 if wide else 0.9)
		var bottom := _place_title(Rect2(pad, pad, tw, H * (0.14 if wide else 0.1)))
		bottom = _place_tagline(pad + 2.0, bottom, tw, 16 if wide else 18)
		var s := clampf(minf(W, H) * 0.08, 48.0, 58.0)
		var bar_h := s + 16.0
		back.deco_rect = Rect2(0, H - bar_h, W, bar_h)
		var foot := H - bar_h - 14.0
		var top := bottom + 20.0
		var n := maxi(1, mains.size())
		var pitch := clampf((foot - top) / float(n), 54.0, H * 0.16)
		var step := minf(W * (0.12 if wide else 0.09), (W * 0.5) / float(n))
		# [2026-12-18, owner] one or two steps sat at the top of an empty screen: the stair drops to
		# about a third of the free height (the plate columns still run down to the bar)
		var y := top + maxf(0.0, (foot - top - pitch * float(n)) * 0.35)
		var plates := PackedVector2Array()
		var leaders := PackedVector2Array()
		for i in mains.size():
			var e: Dictionary = mains[i]
			var b: Button = e.btn
			var k := 1.0 - 0.1 * float(mini(i, 5))
			var fs := int(clampf(pitch * 0.42 * k, 16.0, 40.0))
			b.add_theme_font_size_override("font_size", fs)
			var text_x := W * 0.06 + step * float(i) + 30.0
			b.set_meta("text_x", text_x)
			var tsz := menu_font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var bh := maxf(pitch * 0.72 * k, 48.0)
			var on := entries.find(e) == sel
			var bw := text_x + tsz + 26.0
			_put(b, Rect2(0, y + (pitch - bh) * 0.5, minf(bw, W - 8.0), bh))
			# a plate column right of the label, a leader line from the marker
			var col_x := minf(W - pad - 20.0, text_x + tsz + W * 0.12 + (0.0 if on else 0.0))
			var cw := clampf(W * 0.1 * k, 26.0, 90.0)
			plates.append(Vector2(col_x, y - pitch * 0.4))
			plates.append(Vector2(cw, foot))
			leaders.append(Vector2(text_x + tsz + 8.0, y + pitch * 0.5))
			leaders.append(Vector2(col_x - cw * 0.5, y + pitch * 0.5))
			y += pitch
		back.deco_pts = plates
		back.deco_lines = leaders
		_icons(utils, pad, H - bar_h + 8.0, s, 8.0)
		for e in utils:
			if e.has("frame"):
				(e.frame as Frame).color = hi
				(e.frame as Frame).queue_redraw()
		caption.position = Vector2(pad + float(utils.size()) * (s + 8.0) + 8.0, H - bar_h * 0.5 - 11.0)
		caption.size = Vector2(W * 0.4, 22.0)
		if wide:
			_put_logo(Rect2(W * 0.6, H * 0.12, W * 0.36, foot - H * 0.12))
		else:
			_put_logo(Rect2())

	## S18 Diamond Tree
	func _lay_diamond(W: float, H: float, wide: bool) -> void:
		var pad := 22.0
		var mains := _of(["resume", "quick", "main"])
		var utils := _of(["util", "hub"])
		var em := clampf(minf(W, H) * 0.12, 56.0, 96.0)
		back.deco_rect2 = Rect2(pad, pad, em, em)
		var tx := pad + em + 16.0
		var tw := W * (0.5 if wide else 1.0) - tx - pad
		var bottom := _place_title(Rect2(tx, pad + 4.0, tw, em * 0.72))
		bottom = _place_tagline(tx + 2.0, bottom, tw, 15 if wide else 17)
		bottom = maxf(bottom, pad + em)
		var s := clampf(minf(W, H) * 0.075, 48.0, 58.0)
		var foot := H - pad - s - 34.0
		var top := bottom + 20.0
		var area_w := W * (0.55 if wide else 1.0) - pad * 2.0
		var pitch := clampf((foot - top) / float(maxi(1, mains.size())), 54.0, 92.0)
		var dh := clampf(pitch * 0.9, 50.0, 80.0)
		var fs := int(clampf(dh * 0.32, 16.0, 26.0))
		var y := top + maxf(0.0, (foot - top - pitch * float(mains.size())) * 0.35)
		var tree := PackedVector2Array()
		var prev := Vector2(-1, -1)
		var y0 := y
		for i in mains.size():
			var b: Button = mains[i].btn
			b.add_theme_font_size_override("font_size", fs)
			var x := pad + (area_w * 0.16 if i % 2 == 1 else 0.0)
			_put(b, Rect2(x, y, area_w * (0.84 if wide else 0.58), dh))
			var c := Vector2(x + dh * 0.5, y + dh * 0.5)
			if prev.x >= 0.0:
				tree.append(prev)
				tree.append(c)
			prev = c
			y += pitch
		back.deco_lines = tree
		back.deco_rect = Rect2(pad, y0 - 10.0, area_w * 0.5, y - y0)
		var uw := float(utils.size()) * (s + 6.0) - 6.0
		_icons(utils, pad, H - pad - s, s, 6.0)
		for e in utils:
			if e.has("frame"):
				(e.frame as Frame).color = hi
				(e.frame as Frame).queue_redraw()
		caption.position = Vector2(pad, H - pad - s - 26.0)
		caption.size = Vector2(maxf(uw, W * 0.5), 22.0)
		if wide:
			_put_logo(Rect2(W * 0.56, H * 0.08, W * 0.42, H * 0.84))
		else:
			_put_logo(Rect2(W * 0.58, top, W * 0.4, minf(foot - top, W * 0.5)))
