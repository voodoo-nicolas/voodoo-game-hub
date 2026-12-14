extends RefCounted
## Neon Blast look pass (2026-11-25): what sits behind and in front of the
## arena, never the arena itself (arena_canvas.gd draws play).
##   Backdrop  under the grid: deep-space gradient, three parallax star layers
##             that twinkle, slow drifting nebula clouds, tinted per skin.
##   Overlay   over the arena: a soft vignette (depth, keeps eyes centre),
##             full-screen flashes (bomb, boss kill, level cleared) and a red
##             edge pulse when the ship is hit.
## Cheap on phones: every star / cloud is one draw_texture_rect of a shared
## soft-disc texture (~0.5 µs each, docs gotcha on draw_circle), ~150 a frame;
## only 3 big see-through clouds + 1 vignette (GPU fill).
## Also tiny UI helpers: pop() for banners / labels, press squash for buttons.

const Core = preload("res://scripts/games/geometry_wars/geometry_wars_core.gd")
const STAR_TILE := 1400.0  # px; star layers repeat every tile
const LAYERS := [  # [count, parallax, size px min, max, alpha]
	[70, 0.08, 1.2, 2.2, 0.45],
	[45, 0.18, 1.8, 3.2, 0.65],
	[22, 0.32, 2.6, 4.6, 0.9],
]

## Shared textures + colours (inner classes reach these as Art.*).
class Art:
	static var _disc: Texture2D
	static var _vignette: Texture2D

	## A white soft disc (bright core, glow falling off to nothing).
	static func disc() -> Texture2D:
		if _disc == null:
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 1))
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(0.25, Color(1, 1, 1, 0.75))
			var t := GradientTexture2D.new()
			t.gradient = g
			t.fill = GradientTexture2D.FILL_RADIAL
			t.fill_from = Vector2(0.5, 0.5)
			t.fill_to = Vector2(1.0, 0.5)
			t.width = 64
			t.height = 64
			_disc = t
		return _disc

	## Clear in the middle, dark at the edges.
	static func vignette() -> Texture2D:
		if _vignette == null:
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 0))
			g.set_color(1, Color(1, 1, 1, 1))
			g.add_point(0.55, Color(1, 1, 1, 0))
			g.add_point(0.85, Color(1, 1, 1, 0.45))
			var t := GradientTexture2D.new()
			t.gradient = g
			t.fill = GradientTexture2D.FILL_RADIAL
			t.fill_from = Vector2(0.5, 0.5)
			t.fill_to = Vector2(1.08, 0.5)
			t.width = 128
			t.height = 128
			_vignette = t
		return _vignette

	## Skin colours: [top, bottom, nebula A, nebula B, star tint].
	static func palette(classic: bool) -> Array:
		if classic:
			return [Color(0.015, 0.02, 0.06), Color(0.03, 0.01, 0.07),
				Color(0.1, 0.25, 0.8), Color(0.5, 0.15, 0.7), Color(0.75, 0.85, 1.0)]
		return [Color(0.03, 0.01, 0.05), Color(0.07, 0.01, 0.04),
			Color(0.55, 0.08, 0.35), Color(0.2, 0.1, 0.6), Color(1.0, 0.85, 0.85)]


class Backdrop extends Control:
	var game: Control
	var classic := false
	var _stars: Array = []  # [pos, size, alpha, layer, twinkle phase]
	var _grad: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7071
		for li in LAYERS.size():
			var l: Array = LAYERS[li]
			for i in int(l[0]):
				_stars.append([Vector2(rng.randf() * STAR_TILE, rng.randf() * STAR_TILE),
					rng.randf_range(l[2], l[3]), float(l[4]) * rng.randf_range(0.6, 1.0), li, rng.randf() * TAU])
		_grad = GradientTexture2D.new()
		_grad.gradient = Gradient.new()
		_grad.fill_from = Vector2(0.5, 0.0)
		_grad.fill_to = Vector2(0.5, 1.0)
		_grad.width = 4
		_grad.height = 64
		_set_colors()

	func set_classic(c: bool) -> void:
		classic = c
		_set_colors()
		queue_redraw()

	func _set_colors() -> void:
		var p := Art.palette(classic)
		_grad.gradient.set_color(0, p[0])
		_grad.gradient.set_color(1, p[1])

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var s := size
		draw_texture_rect(_grad, Rect2(Vector2.ZERO, s), false)
		var cam: Vector2 = game.cam if game else Vector2.ZERO
		var t := Time.get_ticks_msec() / 1000.0
		var p := Art.palette(classic)
		var tex := Art.disc()
		# Nebula clouds: huge, faint, barely moving (furthest layer).
		var clouds := [[Vector2(0.25, 0.3), 0.9, p[2]], [Vector2(0.8, 0.7), 1.1, p[3]], [Vector2(0.55, 0.05), 0.7, p[3]]]
		for c in clouds:
			var r: float = float(c[1]) * maxf(s.x, s.y) * (1.0 + 0.04 * sin(t * 0.21 + float(c[1]) * 5.0))
			var centre: Vector2 = Vector2(c[0]) * s - cam * 0.04 + Vector2(sin(t * 0.05), cos(t * 0.04)) * 30.0
			draw_texture_rect(tex, Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c[2], 0.16))
		# Stars, three parallax depths, wrapped over the view.
		for st in _stars:
			var par: float = LAYERS[int(st[3])][1]
			var q: Vector2 = Vector2(st[0]) - cam * par
			q = Vector2(fposmod(q.x, STAR_TILE), fposmod(q.y, STAR_TILE))
			var tw := 0.65 + 0.35 * sin(t * (1.3 + float(st[3])) + float(st[4]))
			var sz: float = float(st[1]) * 3.0
			var col := Color(p[4], float(st[2]) * tw)
			var x := q.x
			while x < s.x + sz:
				var y := q.y
				while y < s.y + sz:
					draw_texture_rect(tex, Rect2(Vector2(x, y) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, col)
					y += STAR_TILE
				x += STAR_TILE
		# 2026-12-14 overhaul: a shooting star now and then (one every ~6 s, 0.8 s long, far layer),
		# and a few slow dust motes on a nearer layer than the grid's stars, for depth.
		var cyc := fmod(t, 6.3)
		if cyc < 0.8:
			var n := int(t / 6.3)
			var k := cyc / 0.8
			var from := Vector2(fposmod(n * 467.0, s.x), fposmod(n * 211.0, s.y * 0.5))
			var dir := Vector2(1.0, 0.35 + 0.2 * sin(n)).normalized() * (1.0 if n % 2 == 0 else -1.0)
			dir.y = absf(dir.y)
			var head := from + dir * s.x * 0.45 * k
			for i in 9:
				var q := head - dir * i * 9.0
				var sz := 7.0 - i * 0.6
				draw_texture_rect(tex, Rect2(q - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(p[4], (1.0 - k) * (1.0 - i / 9.0) * 0.9))
		for i in 14:
			var q := Vector2(fposmod(i * 251.0 - cam.x * 0.55 + sin(t * 0.3 + i) * 18.0, s.x + 40.0) - 20.0,
				fposmod(i * 173.0 - cam.y * 0.55 - t * (6.0 + i % 4), s.y + 40.0) - 20.0)
			var sz := 3.0 + i % 3
			draw_texture_rect(tex, Rect2(q - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(p[2].lightened(0.5), 0.35))


class Overlay extends Control:
	var flash_col := Color.WHITE
	var flash_a := 0.0
	var hurt_a := 0.0
	var tint := Color(0, 0, 0)
	## A run starting: the arena opens out of black (0.55 s, ease out).
	var open_a := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Full-screen flash fading out (bomb, boss down, level cleared).
	func flash(col: Color, strength: float = 0.35) -> void:
		flash_col = col
		flash_a = maxf(flash_a, strength)

	## The ship was hit: the screen edges burn red.
	func hurt() -> void:
		hurt_a = 1.0

	## A run starts: fade in from black.
	func open_in() -> void:
		open_a = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		var busy := flash_a > 0.0 or hurt_a > 0.0 or open_a > 0.0
		flash_a = maxf(0.0, flash_a - delta * 1.6)
		hurt_a = maxf(0.0, hurt_a - delta * 1.4)
		open_a = maxf(0.0, open_a - delta * 1.8)
		if busy:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_texture_rect(Art.vignette(), r, false, Color(tint, 0.75))
		if hurt_a > 0.0:
			draw_texture_rect(Art.vignette(), r, false, Color(1.0, 0.1, 0.15, hurt_a * 0.8))
		if flash_a > 0.0:
			draw_rect(r, Color(flash_col, flash_a * flash_a))
		if open_a > 0.0:
			draw_rect(r, Color(0.0, 0.0, 0.02, open_a * open_a))


## A quick scale pop from the centre (banner, score...).
static func pop(c: Control, amount: float = 0.25, time: float = 0.35) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	c.scale = Vector2.ONE * (1.0 + amount)
	tw.tween_property(c, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Buttons squash on press and spring back.
static func squash_on_press(b: BaseButton) -> void:
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2(0.92, 0.92), 0.06))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Visual overhaul (2026-12-14): an additive light layer over the arena (child of arena_canvas, so it
## shares the camera; world coordinates). It only adds light, never shapes, so hit circles and what
## you can read stay exactly as the arena draws them:
##   - every burst of sparks lights the grid round it for a moment (game.lights, one per burst)
##   - the ship carries a soft aura and an engine glow that follows the flame
##   - pins, enemy shots and souls get a bloom halo; sparks a hot dot at their head
##   - a bomb lights the whole view, fading with its shockwave
## All soft-disc texture rects with an ADD blend (~0.5 µs each; a busy frame ~300 of them).
class Glow extends Node2D:
	var game: Control
	var classic := false

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _glow(p: Vector2, r: float, c: Color) -> void:
		draw_texture_rect(Art.disc(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, c)

	func _draw() -> void:
		if game == null or not game.game_active and game.ending < 0.0:
			return
		var u: float = Core.U
		var vis := Rect2(game.cam - Vector2(4, 4) * u, game.view_size + Vector2(8, 8) * u)
		# Light pools from explosions: quick in, slow out.
		for l in game.lights:
			if not vis.has_point(l.pos):
				continue
			var k: float = float(l.age) / float(l.life)
			var a: float = (1.0 - k) * (1.0 - k) * minf(1.0, float(l.age) * 30.0 + 0.3)
			_glow(l.pos, float(l.r) * (0.7 + 0.5 * k), Color(l.col, 0.33 * a))
			_glow(l.pos, float(l.r) * 0.28, Color(l.col.lightened(0.5), 0.5 * a))
		# A bomb floods the view with light that fades with the ring.
		if game.shockwave_t >= 0.0:
			var bk: float = game.shockwave_t / game.SHOCKWAVE_TIME
			var bc := Color(1.0, 0.75, 0.4) if classic else Color(1.0, 0.3, 0.4)
			_glow(game.bomb_pos, game.view_size.length() * (0.4 + 0.8 * bk), Color(bc, 0.35 * (1.0 - bk)))
		# Souls breathe a little light.
		var t := Time.get_ticks_msec() / 1000.0
		for c in game.crystals:
			if vis.has_point(c.pos):
				var big: bool = int(c.get("v", 1)) > 1
				var sc := (Color(0.35, 1.0, 0.45) if big else Color(1.0, 0.9, 0.3)) if not classic else Color(1.0, 0.8, 0.25)
				_glow(c.pos, (1.1 if big else 0.7) * u * (0.9 + 0.1 * sin(t * 4.0 + c.pos.x)), Color(sc, 0.22))
		# Pins: a hot bloom at the head; enemy shots a pink halo.
		for b in game.bullets:
			if vis.has_point(b.pos):
				var gold: bool = b.get("gold", false)
				var hc := Color(1.0, 0.8, 0.25) if gold else (Color(0.55, 0.75, 1.0) if b.get("drone", false) else Color(1.0, 0.55, 0.2))
				if classic:
					hc = Color(0.5, 0.9, 1.0) if not gold else Color(1.0, 0.85, 0.3)
				_glow(b.pos, 0.55 * u, Color(hc, 0.35))
		for b in game.ebullets:
			if vis.has_point(b.pos):
				_glow(b.pos, float(b.get("r", 0.25)) * u * 3.2, Color(1.0, 0.2, 0.5, 0.4))
		# Sparks: a hot dot riding each head.
		for p in game.particles:
			if vis.has_point(p.pos):
				var pk: float = p.age / p.lifetime
				_glow(p.pos, 0.32 * u, Color(p.color, 0.45 * (1.0 - pk)))
		# The ship: a cold aura round the skull, a warm glow behind it from the flame.
		if (game.lives > 0 or game.rules.lives == 0) and game.respawn_t <= 0.0:
			var pos: Vector2 = game.player_pos
			var d: Vector2 = game.ship_dir
			var th := clampf(float(game.thrust), 0.0, 1.0)
			_glow(pos, 2.4 * u, Color(0.35, 0.7, 1.0, 0.16))
			_glow(pos - d * (0.9 + 0.6 * th) * u, (1.0 + 0.9 * th) * u, Color(1.0, 0.3, 0.2, 0.22 + 0.25 * th))


## The HUD's glass strip across the top (2026-12-14 overhaul): dark see-through glass fading into
## the arena, a thin neon rule along its bottom edge in the skin's colour, a soft highlight on top.
## One gradient texture + two lines: free to draw. Redrawn only when resized or re-skinned.
class HudPlate extends Control:
	var col := Color(0.3, 1.0, 1.0)
	var _g: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_g = GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0.02, 0.03, 0.08, 0.96))
		gr.set_color(1, Color(0.02, 0.02, 0.06, 0.72))
		_g.gradient = gr
		_g.fill_from = Vector2(0.5, 0.0)
		_g.fill_to = Vector2(0.5, 1.0)
		_g.width = 4
		_g.height = 32
		resized.connect(queue_redraw)

	func set_color(c: Color) -> void:
		col = c
		queue_redraw()

	func _draw() -> void:
		var s := size
		draw_texture_rect(_g, Rect2(Vector2.ZERO, s), false)
		draw_rect(Rect2(0, 0, s.x, 1.5), Color(1, 1, 1, 0.06))
		# the rule: bright in the middle, fading to the sides, with a soft glow under it
		var n := 16
		for i in n:
			var x0 := s.x * i / n
			var k := 1.0 - absf((i + 0.5) / n - 0.5) * 1.7
			draw_rect(Rect2(x0, s.y - 2.0, s.x / n + 1.0, 2.0), Color(col, 0.25 + 0.6 * k))
			draw_rect(Rect2(x0, s.y, s.x / n + 1.0, 5.0), Color(col, 0.08 * k))
