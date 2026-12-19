extends Node2D

## Draws the world in one of two skins (the Landing's ⚙ Options -> Look):
## Classic is the original neon-geometry look (darts, shapes, yellow geoms
## -- the `_classic` functions, kept exactly as before the re-theme), Voodoo
## pins, spirits and souls. Both fly the owner's demon-skull ship (owner,
## 2026-10-07: the old claw ship is gone). It sits inside the game's clipped view and is moved by
## -camera, so every draw call here uses world coordinates (the same as the
## entity positions in `game`). Only what's near the view is drawn.
## Everything is glowing vector lines: each outline is stroked three times
## (wide faint, medium, thin bright) to fake the neon bloom.
var game: Control

const Core = preload("res://scripts/games/geometry_wars/geometry_wars_core.gd")
const Bosses = preload("res://scripts/games/geometry_wars/geometry_wars_bosses.gd")
const Drones = preload("res://scripts/games/geometry_wars/geometry_wars_drones.gd")
const Ship = preload("res://scripts/games/geometry_wars/geometry_wars_ship.gd")
## The Voodoo ship is drawn this much bigger than its data (2.3 squares
## nose to horns); the hitbox doesn't change.
const SHIP_SCALE := 1.3

const SPRING := 30.0
const DAMPING := 2.6
const COUPLING := 55.0
## After a bomb the sheet rings for longer.
const BOMB_DAMPING := 1.1
const MAX_OFFSET := 3.2  # squares
## How far beyond the view the springs keep moving (in grid nodes).
const SIM_MARGIN := 4

# The background grid: a sheet of springs that ripples when things explode.
var grid_color := Color(0.18, 0.4, 0.9)
var grid_nx := 0
var grid_ny := 0
var grid_step := Vector2.ONE
var grid_off := PackedVector2Array()
var grid_vel := PackedVector2Array()
var grid_awake := 0.0
var loose_t := 0.0  # seconds of low damping left (after a bomb)
var flash := 0.0  # the grid lights up after a bomb
## Expanding shockwave rings: {pos, t, speed, strength}.
var shocks: Array = []
## The Classic skin (set by the game's _set_skin).
var classic := false
## The Voodoo ship's flame: `flame` follows your speed (slowly, so it grows
## as you speed up), `flame_boost` is the extra burst while it catches up.
var flame := 0.0
var flame_boost := 0.0
## The ship's outline and slits as packed arrays, and whether each one can
## be filled (both worked out once, on first use).
var _ship_body := PackedVector2Array()
var _ship_slits: Array = []
var _ship_fill: Array = []
var _font: Font

func reset_grid() -> void:
	var u: float = Core.U
	grid_nx = int(round(game.arena_size.x / u)) + 1
	grid_ny = int(round(game.arena_size.y / u)) + 1
	grid_step = Vector2(game.arena_size.x / float(grid_nx - 1), game.arena_size.y / float(grid_ny - 1))
	grid_off = PackedVector2Array()
	grid_off.resize(grid_nx * grid_ny)
	grid_vel = PackedVector2Array()
	grid_vel.resize(grid_nx * grid_ny)
	grid_awake = 0.0
	shocks.clear()
	_font = ThemeDB.fallback_font

## A ripple: positive `strength` shoves the grid away from `pos`, negative
## pulls it in. `radius` is in pixels.
func pulse(pos: Vector2, strength: float, radius: float) -> void:
	if grid_nx == 0:
		return
	var i0 := maxi(1, int((pos.x - radius) / grid_step.x))
	var i1 := mini(grid_nx - 2, int((pos.x + radius) / grid_step.x) + 1)
	var j0 := maxi(1, int((pos.y - radius) / grid_step.y))
	var j1 := mini(grid_ny - 2, int((pos.y + radius) / grid_step.y) + 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var idx := j * grid_nx + i
			var p := Vector2(i * grid_step.x, j * grid_step.y) + grid_off[idx]
			var off := p - pos
			var d := off.length()
			if d < radius and d > 0.01:
				grid_vel[idx] += off / d * strength * (1.0 - d / radius)
	grid_awake = maxf(grid_awake, 2.5)

## A bomb: a ring that races outward, shoving the grid as it passes, and a
## few seconds of loose, wobbling springs.
func shock(pos: Vector2, strength: float = 1.0) -> void:
	shocks.append({"pos": pos, "t": 0.0, "speed": 38.0 * Core.U, "strength": 2600.0 * strength})
	pulse(pos, 1400.0 * strength, 7.0 * Core.U)
	loose_t = 3.5
	flash = 1.0
	grid_awake = 6.0

func _process(delta: float) -> void:
	var th: float = clampf(float(game.thrust), 0.0, 1.0) if game else 0.0
	flame = move_toward(flame, th, minf(delta, 0.05) * 1.5)
	flame_boost = maxf(flame_boost - minf(delta, 0.05) * 1.2, th - flame)
	flash = maxf(0.0, flash - delta * 1.2)
	loose_t = maxf(0.0, loose_t - delta)
	if grid_awake <= 0.0 or grid_nx == 0:
		return
	grid_awake -= delta
	var dt := minf(delta, 0.033)
	var u: float = Core.U
	# Only the part of the sheet near the view moves.
	var cam: Vector2 = game.cam
	var vs: Vector2 = game.view_size
	var i0 := maxi(1, int(cam.x / grid_step.x) - SIM_MARGIN)
	var i1 := mini(grid_nx - 2, int((cam.x + vs.x) / grid_step.x) + SIM_MARGIN)
	var j0 := maxi(1, int(cam.y / grid_step.y) - SIM_MARGIN)
	var j1 := mini(grid_ny - 2, int((cam.y + vs.y) / grid_step.y) + SIM_MARGIN)
	for si in range(shocks.size() - 1, -1, -1):
		var s: Dictionary = shocks[si]
		s.t = float(s.t) + dt
		var r: float = float(s.t) * float(s.speed)
		if r > vs.length() * 1.2:
			shocks.remove_at(si)
			continue
		var band := 2.2 * u
		var fade: float = 1.0 - r / (vs.length() * 1.2)
		var c: Vector2 = s.pos
		for j in range(maxi(j0, int((c.y - r - band) / grid_step.y)), mini(j1, int((c.y + r + band) / grid_step.y) + 1) + 1):
			for i in range(maxi(i0, int((c.x - r - band) / grid_step.x)), mini(i1, int((c.x + r + band) / grid_step.x) + 1) + 1):
				var idx := j * grid_nx + i
				var p := Vector2(i * grid_step.x, j * grid_step.y)
				var off := p - c
				var d := off.length()
				if absf(d - r) < band and d > 0.01:
					grid_vel[idx] += off / d * float(s.strength) * fade * (1.0 - absf(d - r) / band) * dt
	var damp := DAMPING if loose_t <= 0.0 else lerpf(DAMPING, BOMB_DAMPING, minf(1.0, loose_t / 2.0))
	var max_off := MAX_OFFSET * u
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var idx := j * grid_nx + i
			var o := grid_off[idx]
			var f := -o * SPRING
			f += (grid_off[idx - 1] - o) * COUPLING
			f += (grid_off[idx + 1] - o) * COUPLING
			f += (grid_off[idx - grid_nx] - o) * COUPLING
			f += (grid_off[idx + grid_nx] - o) * COUPLING
			grid_vel[idx] = (grid_vel[idx] + f * dt) * maxf(0.0, 1.0 - damp * dt)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var idx := j * grid_nx + i
			grid_off[idx] = (grid_off[idx] + grid_vel[idx] * dt).limit_length(max_off)

func _draw_grid() -> void:
	if grid_nx == 0:
		return
	var u: float = Core.U
	var cam: Vector2 = game.cam
	var vs: Vector2 = game.view_size
	var i0 := maxi(0, int(cam.x / grid_step.x) - 2)
	var i1 := mini(grid_nx - 1, int((cam.x + vs.x) / grid_step.x) + 2)
	var j0 := maxi(0, int(cam.y / grid_step.y) - 2)
	var j1 := mini(grid_ny - 1, int((cam.y + vs.y) / grid_step.y) + 2)
	var lines := PackedVector2Array()
	var colors := PackedColorArray()
	var hot := Color(1.0, 0.95, 0.8).lerp(grid_color.lightened(0.6), 0.4)
	var base := grid_color.lerp(Color(1.0, 0.75, 0.4), flash * 0.6)
	var stretch := 1.0 / (1.2 * u)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var idx := j * grid_nx + i
			var o := grid_off[idx]
			var p := Vector2(i * grid_step.x, j * grid_step.y) + o
			var k := minf(1.0, o.length() * stretch)
			var col := Color(base.lerp(hot, k), 0.42 + 0.5 * k + flash * 0.3)
			if i < i1:
				var o2 := grid_off[idx + 1]
				lines.append(p)
				lines.append(Vector2((i + 1) * grid_step.x, j * grid_step.y) + o2)
				colors.append(col)
			if j < j1:
				var o3 := grid_off[idx + grid_nx]
				lines.append(p)
				lines.append(Vector2(i * grid_step.x, (j + 1) * grid_step.y) + o3)
				colors.append(col)
	draw_multiline(lines, Color(base, 0.1 + flash * 0.15), 4.0)
	draw_multiline_colors(lines, colors, 1.2)

func _draw() -> void:
	if game == null:
		return
	var u: float = Core.U
	var t := Time.get_ticks_msec() / 1000.0
	var vis := Rect2(game.cam - Vector2(3, 3) * u, game.view_size + Vector2(6, 6) * u)

	_draw_grid()
	_neon(PackedVector2Array([Vector2.ZERO, Vector2(game.arena_size.x, 0), game.arena_size, Vector2(0, game.arena_size.y)]), grid_color.lightened(0.35), true, 3.0)

	for z in game.zones:
		_draw_zone(z, t, u)

	for r in game.blocks:
		if vis.grow(2.0 * u).intersects(r):
			_draw_tombstone(r, u)
	for pts in game.wall_pieces:
		_draw_wall(pts)

	if game.shockwave_t >= 0.0:
		var k: float = game.shockwave_t / game.SHOCKWAVE_TIME
		var r: float = lerpf(20.0, game.view_size.length() * 1.1, k)
		_arc(game.bomb_pos, r, 0, TAU, 128, Color(1, 0.7, 0.3, 1.0 - k) if classic else Color(1.0, 0.25, 0.35, 1.0 - k),
			14.0 * (1.0 - k) + 2.0, true)
		_arc(game.bomb_pos, r * 0.85, 0, TAU, 128, Color(1, 1, 1, (1.0 - k) * 0.6), 4.0, true)
		_arc(game.bomb_pos, r * 0.6, 0, TAU, 96, Color(0.5, 0.8, 1.0, (1.0 - k) * 0.35), 3.0, true)

	for m in game.mines:
		if vis.has_point(m.pos):
			if classic:
				_draw_mine(m, t, u)
			else:
				_draw_charm(m, t, u)

	# Souls (Classic: geoms, tiny crystals) that flicker out in their last
	# second. Voodoo souls are bright yellow / green with a halo, so they
	# stand out on the grid (owner, 2026-10-06: the blue ones were hard to see).
	for c in game.crystals:
		if not vis.has_point(c.pos):
			continue
		var left: float = Core.CRYSTAL_LIFE - c.age
		var a: float = 1.0 if left > 1.0 else (0.35 + 0.65 * absf(sin(left * 18.0)))
		var big: bool = int(c.get("v", 1)) > 1
		if classic:
			_draw_gem(c.pos, (0.5 if big else 0.2) * u, t * 3.0 + c.pos.x, Color(1.0, 0.65, 0.15, a) if big else Color(1.0, 0.92, 0.25, a), big)
		else:
			var sc := Color(0.35, 1.0, 0.45, a) if big else Color(1.0, 0.96, 0.3, a)
			var sr: float = (0.46 if big else 0.27) * u
			_disc(c.pos, sr * 1.7, Color(sc, 0.16 * a))
			_draw_soul(c.pos, sr, t * 3.0 + c.pos.x, sc)

	for e in game.enemies:
		if vis.grow(3.0 * u).has_point(e.pos) or e.type == "snake":
			_draw_enemy(e, t, u)

	for b in game.bosses:
		_draw_boss(b, t, u)
	_draw_beams(t, u)

	# Sparks from explosions.
	for p in game.particles:
		if not vis.has_point(p.pos):
			continue
		var k: float = p.age / p.lifetime
		var dir: Vector2 = p.vel.normalized()
		var tail: Vector2 = p.pos - dir * (p.len * (1.0 - k) + 2.0)
		var col: Color = p.color
		_seg(tail, p.pos, Color(col, (1.0 - k) * 0.25), 6.0)
		_seg(tail, p.pos, Color(col.lightened(0.5), 1.0 - k), 2.0)

	# Pins: a silver needle with a glowing round head at the back (golden
	# after bouncing off a seal, pale blue from a familiar).
	for b in game.bullets:
		if not vis.has_point(b.pos):
			continue
		var d: Vector2 = b.vel.normalized()
		var gold: bool = b.get("gold", false)
		if classic:
			_draw_dart(b, d, gold, u)
			continue
		var head := Color(1.0, 0.85, 0.2) if gold else (Color(0.6, 0.8, 1.0) if b.get("drone", false) else Color(1.0, 0.68, 0.17))
		var tip: Vector2 = b.pos + d * 0.55 * u
		var back: Vector2 = b.pos - d * 0.3 * u
		_seg(back, back - d * 1.3 * u, Color(head, 0.18), 0.22 * u)
		_seg(back, tip, Color(0.85, 0.9, 1.0, 0.35), 4.0)
		_seg(back, tip, Color(1, 1, 1), 1.4)
		_disc(back, 0.15 * u, Color(head, 0.35))
		_disc(back, 0.1 * u, head)
		_disc(back, 0.045 * u, Color(1, 1, 0.9))

	# Enemy shots: hot pink orbs.
	for b in game.ebullets:
		if not vis.has_point(b.pos):
			continue
		var r: float = float(b.get("r", 0.25)) * u
		_disc(b.pos, r * 2.0, Color(1.0, 0.2, 0.5, 0.18))
		_disc(b.pos, r, Color(1.0, 0.35, 0.6))
		_disc(b.pos, r * 0.45, Color(1, 0.95, 0.95))

	for d in game.drones:
		if float(d.get("down", 0.0)) > 0.0:
			continue  # knocked out: back by your side in a few seconds
		_draw_familiar_flame(d, t, u)
		var hurt: float = d.get("hurt", 0.0)
		if hurt > 0.0 and int(hurt * 16.0) % 2 == 0:
			continue
		if classic:
			_draw_drone(d, t, u)
		else:
			_draw_familiar(d, t, u)
		_draw_familiar_health(d, u)
	# Ship upgrades: sentry towers (a gold turret, spinning, fading at the end) and the flare.
	for s in game.sentries:
		var fade: float = clampf(float(s.life), 0.0, 1.0)
		var sc := Color(1.0, 0.82, 0.35, fade)
		_ring(s.pos, 0.55 * u, sc, 2.0, 16)
		_neon(_poly(s.pos, 0.32 * u, 4, t * 2.0), sc, true, 1.6)
		_disc(s.pos, 0.14 * u, Color(1.0, 0.95, 0.8, fade))
	if not game.flare.is_empty():
		var fp: Vector2 = game.flare.pos
		var fk := 0.7 + 0.3 * sin(t * 40.0)
		_disc(fp, 0.9 * u * fk, Color(1.0, 0.6, 0.25, 0.25))
		_disc(fp, 0.35 * u, Color(1.0, 0.85, 0.5, 0.95))
		_disc(fp, 0.16 * u, Color(1, 1, 1))
	for ray in game.rays:
		var k: float = float(ray.age) / 0.25
		_seg(ray.from, ray.to, Color(0.4, 1.0, 1.0, (1.0 - k) * 0.3), 8.0)
		_seg(ray.from, ray.to, Color(0.85, 1.0, 1.0, 1.0 - k), 2.0)

	if game.lives > 0 or game.rules.lives == 0:
		if game.respawn_t <= 0.0:
			_draw_player(t, u)

	_flush()
	for p in game.popups:
		var k: float = float(p.age) / 1.2
		var col: Color = p.color
		var pos: Vector2 = p.pos + Vector2(0, -1.5 * u * k)
		var fs := int(p.get("size", 22))
		var w := _font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(_font, pos - Vector2(w / 2.0, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, (1.0 - k) * 0.8))
		draw_string(_font, pos - Vector2(w / 2.0, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, 1.0 - k))

# ---------- cheap drawing (2026-10-29) ----------
# In Godot 4.7 every draw_circle / draw_arc / draw_polyline / draw_colored_polygon call costs 60-110 µs (each one
# makes its own GPU buffer), while a texture rect costs 0.5 µs and one draw_multiline ~12 µs however many segments
# it holds. Each neon outline was three draw_polylines: the Voodoo skin made ~2,000 such calls a frame with 80
# enemies (15 fps on a weak GPU). So circles are a white disc texture, and every line (outlines, arcs, draw_line)
# goes into a batch: one draw_multiline_colors per line width, widest first (the glow under the bright core).
# The batch is drawn before anything solid (disc, polygon, rect, text), so what covers what stays the same.
# Lines keep their antialiasing (the soft edge is part of the neon glow), except the faintest ones, the wide outer
# glow of each stroke: antialiased see-through segments are costly (all of them: 34 fps instead of 39, none: 44 but
# visibly crisper), so those are drawn FEATHER px wider instead, as wide as their soft edge was. Very wide bent
# lines (the shield halo, bomb rings, the arena edge: a few a frame) are still real polylines, because separate
# segments show notches at their joints. Same signatures as the CanvasItem calls.

const WIDE_STRIP := 8.0  # px
## Godot's antialiased lines have a soft edge this wide (px); a faint line drawn without it is this much wider.
const FEATHER := 1.25
## Lines fainter than this (alpha; the outer glow of each neon stroke) skip antialiasing.
const FAINT := 0.3
var _seg_pts := {}  # Vector2(width, antialiased 0/1) -> PackedVector2Array of segment ends
var _seg_cols := {}  # same key -> PackedColorArray, one per segment
static var _disc_tex: Array = []  # white discs, 16 / 64 / 256 px (the closest size keeps the edge sharp)

func _disc_texture(px: float) -> Texture2D:
	if _disc_tex.is_empty():
		for s in [16, 64, 256]:
			var g := Gradient.new()
			g.set_offset(0, 0.0)
			g.set_color(0, Color.WHITE)
			g.set_offset(1, 1.0)
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(1.0 - 2.0 / float(s), Color.WHITE)  # solid to one texel from the rim
			var tex := GradientTexture2D.new()
			tex.gradient = g
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(0.5, 0.5)
			tex.fill_to = Vector2(1.0, 0.5)
			tex.width = s
			tex.height = s
			_disc_tex.append(tex)
	if px <= 16.0:
		return _disc_tex[0]
	return _disc_tex[1] if px <= 64.0 else _disc_tex[2]

## Draws the batched lines (widest first) and empties the batch.
func _flush() -> void:
	if _seg_pts.is_empty():
		return
	var keys: Array = _seg_pts.keys()
	keys.sort_custom(_wider)
	for k in keys:
		draw_multiline_colors(_seg_pts[k], _seg_cols[k], k.x, k.y > 0.5)
	_seg_pts.clear()
	_seg_cols.clear()

static func _wider(a: Vector2, b: Vector2) -> bool:
	return a.x > b.x

## A line through the points (like draw_polyline), batched (drawn at once if wider than WIDE_STRIP).
func _strip(pts: PackedVector2Array, col: Color, w: float = -1.0, aa: bool = false) -> void:
	var n := pts.size()
	if n < 2:
		return
	if n > 2 and w > WIDE_STRIP:
		_flush()
		draw_polyline(pts, col, w, aa)
		return
	var key := Vector2(w, 1.0)
	if aa and col.a < FAINT:
		key = Vector2(w + FEATHER, 0.0) if w > 0.0 else Vector2(w, 0.0)
	elif not aa:
		key.y = 0.0
	if not _seg_pts.has(key):
		_seg_pts[key] = PackedVector2Array()
		_seg_cols[key] = PackedColorArray()
	var sp: PackedVector2Array = _seg_pts[key]
	var sc: PackedColorArray = _seg_cols[key]
	for i in range(1, n):
		sp.append(pts[i - 1])
		sp.append(pts[i])
		sc.append(col)

## One line (like draw_line), batched.
func _seg(a: Vector2, b: Vector2, col: Color, w: float = -1.0, aa: bool = false) -> void:
	_strip(PackedVector2Array([a, b]), col, w, aa)

## An arc outline (like draw_arc: `n` points from angle a0 to a1), batched.
func _arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float = -1.0, aa: bool = false) -> void:
	if n < 2:
		return
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a := lerpf(a0, a1, float(i) / float(n - 1))
		pts[i] = c + Vector2(cos(a), sin(a)) * r
	_strip(pts, col, w, aa)

## A filled circle (like draw_circle).
func _disc(c: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	_flush()
	var tex := _disc_texture(r * 2.0)
	r /= 1.0 - 1.0 / float(tex.get_width())  # the texture's soft rim straddles the circle's edge
	draw_texture_rect(tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col)

## A filled polygon (like draw_colored_polygon).
func _fill(pts: PackedVector2Array, col: Color) -> void:
	_flush()
	draw_colored_polygon(pts, col)

## A filled rectangle (like draw_rect).
func _box(r: Rect2, col: Color) -> void:
	_flush()
	draw_rect(r, col)

# ---------- helpers ----------

## A glowing outline.
func _neon(pts: PackedVector2Array, color: Color, closed: bool = true, width: float = 2.0) -> void:
	var line := pts
	if closed:
		line = pts.duplicate()
		line.append(pts[0])
	_strip(line, Color(color, color.a * 0.16), width * 3.6, true)
	_strip(line, Color(color, color.a * 0.45), width * 2.0, true)
	_strip(line, Color(color.lightened(0.35), color.a), width, true)

func _ring(pos: Vector2, r: float, color: Color, width: float = 2.0, segs: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in segs:
		pts.append(pos + Vector2(r, 0).rotated(i * TAU / segs))
	_neon(pts, color, true, width)

func _poly(pos: Vector2, r: float, sides: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		pts.append(pos + Vector2(r, 0).rotated(rot + i * TAU / sides))
	return pts

func _line(a: Vector2, b: Vector2, color: Color, width: float = 1.6) -> void:
	_neon(PackedVector2Array([a, b]), color, false, width)

## A bone from a to b: a shaft with two knobs at each end.
func _bone(a: Vector2, b: Vector2, k: float, color: Color) -> void:
	var d := (b - a).normalized()
	var p := Vector2(-d.y, d.x)
	_line(a, b, color, 1.6)
	for end in [a, b]:
		for s in [-1.0, 1.0]:
			_ring(end + p * s * k * 0.55 - d * k * 0.1 * (1.0 if end == b else -1.0), k * 0.42, color, 1.2, 8)

func _x_mark(c: Vector2, k: float, color: Color, width: float = 1.4) -> void:
	_line(c + Vector2(-k, -k), c + Vector2(k, k), color, width)
	_line(c + Vector2(-k, k), c + Vector2(k, -k), color, width)

## A soul: a little flame that flickers, pointing up like a candle's (not a
## crystal, not a box: nothing like an enemy).
func _draw_soul(pos: Vector2, r: float, phase: float, color: Color) -> void:
	var sway := sin(phase * 2.3) * r * 0.25
	var pts := PackedVector2Array()
	pts.append(pos + Vector2(sway, -r * 1.9))
	for i in 9:
		var a := PI * i / 8.0  # the round bottom, right to left
		pts.append(pos + Vector2(cos(a) * r * 0.8, sin(a) * r * 0.8 + r * 0.2))
	_neon(pts, color, true, 1.3)
	_disc(pos + Vector2(sway * 0.3, r * 0.15), r * 0.33, Color(1, 1, 1, color.a * 0.85))

# ---------- Sanctuary circles, hex charms ----------

func _draw_zone(z: Dictionary, t: float, u: float) -> void:
	var r: float = float(z.r) * u
	var gold := Color(1.0, 0.85, 0.3)
	if z.active:
		var k: float = clampf(float(z.left) / float(z.life), 0.0, 1.0)
		_disc(z.pos, r, Color(gold, 0.07 + 0.05 * sin(t * 6.0)))
		_ring(z.pos, r, gold, 2.4, 64)
		_arc(z.pos, r + 0.35 * u, -PI / 2.0, -PI / 2.0 + TAU * k, 64, Color(1, 1, 1, 0.8), 3.0, true)
	else:
		var dash := 24
		for i in dash:
			if i % 2 == 0:
				var a0 := TAU * i / dash + t * 0.3
				_arc(z.pos, r, a0, a0 + TAU / dash, 6, Color(gold, 0.55), 2.0, true)
		_disc(z.pos, r, Color(gold, 0.03))
	if classic:
		return
	# A five-point star traced inside: the sacred circle.
	var star := PackedVector2Array()
	for i in 5:
		star.append(z.pos + Vector2(0, -r * 0.62).rotated(i * TAU * 2.0 / 5.0 + t * 0.15))
	_neon(star, Color(gold, 0.35 if z.active else 0.18), true, 1.2)

## A hex charm (what spiders lay): a little sigil -- a ring with an X in it.
func _draw_charm(m: Dictionary, t: float, u: float) -> void:
	var armed: bool = float(m.age) >= Core.MINE_ARM
	var col := Color(1.0, 0.3, 0.3) if armed else Color(1.0, 0.6, 0.4, 0.5)
	var left: float = Core.MINE_LIFE - float(m.age)
	if left < 2.0 and int(left * 8.0) % 2 == 0:
		col.a *= 0.4
	var r := Core.MINE_RADIUS * u
	_ring(m.pos, r * 1.3, col, 1.3, 12)
	_x_mark(m.pos, r * 0.6, col, 1.1)
	_disc(m.pos, r * (0.25 + 0.12 * sin(t * 9.0 + m.pos.x)), Color(1, 0.8, 0.7, col.a))

# ---------- enemies ----------

func _draw_enemy(e: Dictionary, t: float, u: float) -> void:
	if classic:
		_draw_enemy_classic(e, t, u)
		return
	var col: Color = Core.color_of(e.type)
	var pos: Vector2 = e.pos
	var r: float = Core.radius_of(e.type)
	var warm: float = e.warm
	if warm > 0.0:
		# Summoned in: a ring of light closing on a dim, growing spark.
		var k: float = clampf(warm / Core.WARM_TIME, 0.0, 1.0)
		if e.type in Core.GATES:
			var ends := Core.gate_ends(e)
			_neon(PackedVector2Array([ends[0], ends[1]]), Color(col, 0.3 + 0.4 * (1.0 - k)), false, 1.2)
			return
		_ring(pos, r * (1.0 + 2.5 * k), Color(col, 0.7 * (1.0 - k) + 0.2), 1.5, 20)
		if e.type != "ufo":
			_disc(pos, r * 0.25 * (1.0 - k), Color(col, 0.6))
		return
	var spin: float = t * 3.0 + float(e.id)
	match e.type:
		"grunt":
			# A stalking eye: its pupil follows you.
			var lid := PackedVector2Array()
			for i in 13:
				var x := -1.0 + i / 6.0
				lid.append(pos + Vector2(x * r * 1.35, -(1.0 - x * x) * r * 0.8))
			for i in range(11, 0, -1):
				var x := -1.0 + i / 6.0
				lid.append(pos + Vector2(x * r * 1.35, (1.0 - x * x) * r * 0.8))
			_neon(lid, col, true, 1.7)
			var look: Vector2 = ((game.player_pos as Vector2) - pos).normalized() * r * 0.3
			_ring(pos + look, r * 0.42, col, 1.4, 14)
			_disc(pos + look, r * 0.18, Color(1, 0.9, 0.95))
		"wanderer":
			# Crossbones, tumbling.
			for i in 2:
				var a := spin * 1.2 + i * PI / 2.0 + PI / 4.0
				var d := Vector2(cos(a), sin(a)) * r * 1.15
				_bone(pos - d, pos + d, r * 0.32, col)
		"duck":
			# A hopping doll head: X eyes, a stitched grin, a pin in the top.
			var hop: float = -absf(sin(float(e.t) * PI)) * r * 0.25
			var c := pos + Vector2(0, hop)
			_ring(c, r * 1.05, col, 1.8, 18)
			_x_mark(c + Vector2(-r * 0.38, -r * 0.18), r * 0.16, col, 1.2)
			_x_mark(c + Vector2(r * 0.38, -r * 0.18), r * 0.16, col, 1.2)
			_line(c + Vector2(-r * 0.45, r * 0.38), c + Vector2(r * 0.45, r * 0.38), col, 1.1)
			for k in 4:
				var x := -r * 0.33 + k * r * 0.22
				_line(c + Vector2(x, r * 0.28), c + Vector2(x, r * 0.48), col, 0.9)
			_line(c + Vector2(r * 0.2, -r * 0.95), c + Vector2(r * 0.55, -r * 1.65), Color(0.85, 0.9, 1.0), 1.1)
			_disc(c + Vector2(r * 0.6, -r * 1.72), r * 0.16, Color(1.0, 0.3, 0.5))
		"rocket":
			# A feathered dart.
			var d: Vector2 = (e.dir as Vector2)
			var p := Vector2(-d.y, d.x)
			var speed_k: float = clampf(float(e.slow), 0.0, 1.0)
			_seg(pos - d * r * 1.0, pos - d * r * (1.2 + 3.5 * speed_k), Color(col, 0.35 * speed_k), r * 0.6)
			_line(pos - d * r * 1.1, pos + d * r * 0.9, col, 1.6)
			_neon(PackedVector2Array([pos + d * r * 1.5, pos + d * r * 0.8 + p * r * 0.35, pos + d * r * 0.8 - p * r * 0.35]), col, true, 1.6)
			for s in [-1.0, 1.0]:
				_neon(PackedVector2Array([pos - d * r * 0.5, pos - d * r * 1.25 + p * s * r * 0.7, pos - d * r * 1.1]), col, false, 1.4)
		"neutron":
			# A rune orb: a ring with a turning triangle sigil inside.
			_ring(pos, r * 1.05, col, 1.8, 20)
			_neon(_poly(pos, r * 0.62, 3, spin * 1.5), col, true, 1.3)
			_disc(pos, r * 0.14, Color(col.lightened(0.5), 0.9))
		"gear":
			# A glutton: a round mouth chomping, faster as it eats.
			var fast: float = 1.0 + float(e.eaten) * 0.5
			var open: float = 0.25 + 0.25 * absf(sin(t * 6.0 * fast))
			_ring(pos, r * 1.1, col, 1.7, 20)
			for s in [-1.0, 1.0]:
				var jaw := PackedVector2Array()
				for i in 7:
					var x := -0.8 + i * 0.8 / 3.0
					var tooth := 0.0 if i % 2 == 0 else 0.3
					jaw.append(pos + Vector2(x * r, s * (open - tooth) * r))
				_neon(jaw, col, false, 1.2)
		"mayfly":
			# A gnat: a dot with flapping wings.
			var flap: float = sin(t * 30.0 + float(e.phase)) * 0.6
			_disc(pos, r * 0.35, Color(col, 0.9))
			for s in [-1.0, 1.0]:
				_line(pos, pos + Vector2(s * r * 1.1, -r * (0.4 + flap)), col, 1.0)
		"weaver":
			# A tiki mask: slit eyes, a toothy mouth, swaying.
			var sway: float = sin(spin * 0.6) * 0.18
			var m := PackedVector2Array([Vector2(-0.85, -0.9), Vector2(0.85, -0.9), Vector2(0.95, 0.1), Vector2(0.55, 1.05),
				Vector2(-0.55, 1.05), Vector2(-0.95, 0.1)])
			var pts := PackedVector2Array()
			for v in m:
				pts.append(pos + (v * r * 1.2).rotated(sway))
			_neon(pts, col, true, 1.8)
			for s in [-1.0, 1.0]:
				_line(pos + (Vector2(s * 0.62, -0.42) * r).rotated(sway), pos + (Vector2(s * 0.18, -0.25) * r).rotated(sway), col, 1.3)
			var mouth := PackedVector2Array()
			for i in 7:
				mouth.append(pos + (Vector2(-0.5 + i / 6.0, 0.45 + (0.18 if i % 2 == 1 else 0.0)) * r).rotated(sway))
			_neon(mouth, col, false, 1.1)
		"spinner", "mini":
			# A splitter: three lobes spinning together (a mini is one lobe).
			if e.type == "spinner":
				for i in 3:
					var a := spin * 1.3 + i * TAU / 3.0
					_ring(pos + Vector2(cos(a), sin(a)) * r * 0.55, r * 0.55, col, 1.6, 14)
				_disc(pos, r * 0.15, Color(col.lightened(0.5), 0.9))
			else:
				_ring(pos, r * 0.95, col, 1.5, 14)
				var a := spin * 2.0
				_line(pos + Vector2(cos(a), sin(a)) * r * 0.95, pos + Vector2(cos(a), sin(a)) * r * 1.6, col, 1.2)
		"snake":
			# A bone serpent: vertebrae with ribs, a fanged skull for a head.
			var segs: Array = e.segs
			var prev: Vector2 = pos
			for k in range(segs.size()):
				var s: Vector2 = segs[k]
				var fade: float = 1.0 - float(k) / segs.size() * 0.6
				var bc := Color(col, fade)
				var d := (prev - s).normalized() if prev.distance_to(s) > 0.01 else Vector2.RIGHT
				var p := Vector2(-d.y, d.x)
				_neon(PackedVector2Array([s + d * 0.22 * u, s + p * 0.14 * u, s - d * 0.22 * u, s - p * 0.14 * u]), bc, true, 1.2)
				_line(s + p * 0.15 * u, s + p * 0.38 * u - d * 0.1 * u, bc, 0.9)
				_line(s - p * 0.15 * u, s - p * 0.38 * u - d * 0.1 * u, bc, 0.9)
				prev = s
			var hd: Vector2 = (e.vel as Vector2).normalized() if (e.vel as Vector2).length() > 1.0 else Vector2.RIGHT
			var hp := Vector2(-hd.y, hd.x)
			_neon(PackedVector2Array([pos + hd * r * 1.3 + hp * r * 0.5, pos + hp * r * 0.95, pos - hd * r * 0.8 + hp * r * 0.6,
				pos - hd * r * 0.8 - hp * r * 0.6, pos - hp * r * 0.95, pos + hd * r * 1.3 - hp * r * 0.5]), col, true, 2.0)
			for s in [-1.0, 1.0]:
				_disc(pos + hd * r * 0.2 + hp * s * r * 0.4, r * 0.2, Color(1, 1, 1, 0.9))
				_line(pos + hd * r * 1.25 + hp * s * r * 0.3, pos + hd * r * 1.75 + hp * s * r * 0.15, col, 1.0)
		"well":
			_draw_well(e, t, u, col, r)
		"proton":
			# A sprite: a little circle with eyes, skittering as it runs.
			var jit := Vector2(sin(t * 31.0 + float(e.id)), cos(t * 27.0 + float(e.id) * 1.7)) * r * 0.15
			_ring(pos + jit, r * 1.1, col, 1.8, 14)
			for s in [-1.0, 1.0]:
				_disc(pos + jit + Vector2(s * r * 0.38, -r * 0.1), r * 0.18, Color(1, 1, 1, 0.9))
		"ufo", "nufo":
			# A phantom (rare, worth a fortune) or a specter (they come in packs):
			# a ghost sheet with a wavy hem.
			var size: float = 1.5 if e.type == "ufo" else 1.15
			var g := PackedVector2Array()
			for i in 9:
				var a := PI + PI * i / 8.0
				g.append(pos + Vector2(cos(a) * r * size * 0.9, sin(a) * r * size * 0.9 - r * size * 0.2))
			for i in 7:
				var x := 1.0 - i / 3.0
				var wave := sin(t * 10.0 + i * 1.7 + float(e.id)) * 0.12 + (0.25 if i % 2 == 0 else 0.0)
				g.append(pos + Vector2(x * r * size * 0.9, r * size * (0.75 + wave)))
			_neon(g, col, true, 1.8 if e.type == "ufo" else 1.4)
			for s in [-1.0, 1.0]:
				_disc(pos + Vector2(s * r * size * 0.32, -r * size * 0.25), r * size * 0.17, Color(0.05, 0.05, 0.1, 0.9))
				_ring(pos + Vector2(s * r * size * 0.32, -r * size * 0.25), r * size * 0.17, col, 1.0, 8)
		"repulsor":
			# A charger: a beetle with a golden shell on its front -- hit it behind.
			var d: Vector2 = e.dir
			var p := Vector2(-d.y, d.x)
			if e.state == "charge":
				_seg(pos - d * r, pos - d * r * 5.0, Color(col, 0.3), r * 1.2)
			var body := PackedVector2Array()
			for i in 12:
				var a := TAU * i / 12.0
				body.append(pos + (d * cos(a) * r * 1.0 + p * sin(a) * r * 0.75) - d * r * 0.25)
			_neon(body, col, true, 1.8)
			var shell := PackedVector2Array()
			for i in 9:
				var a := -PI / 2.0 + PI * i / 8.0
				shell.append(pos + d * (cos(a) * r * 1.15 + r * 0.25) + p * sin(a) * r * 1.05)
			_neon(shell, Color(1.0, 0.75, 0.2), false, 2.6)
			for s in [-1.0, 1.0]:
				_line(pos + d * r * 1.25 + p * s * r * 0.3, pos + d * r * 1.75 + p * s * r * 0.1, Color(1.0, 0.75, 0.2), 1.3)
			if e.state == "aim":
				var k: float = 1.0 - clampf(float(e.st) / Core.REPULSOR_AIM, 0.0, 1.0)
				_disc(pos + d * r * 0.6, r * 0.22, Color(1, 0.8, 0.4, 0.3 + 0.7 * k))
		"gate", "golden":
			# A seal: a bar of runes with spiked orbs on its deadly ends.
			var ends := Core.gate_ends(e)
			var golden: bool = e.type == "golden"
			var bar := Color(1.0, 0.9, 0.4) if golden else Color(0.9, 0.85, 1.0)
			if golden and float(e.life) < 2.0 and int(float(e.life) * 8.0) % 2 == 0:
				bar.a = 0.4
			_neon(PackedVector2Array([ends[0], ends[1]]), Color(bar, bar.a * 0.85), false, 2.0)
			var along: Vector2 = (ends[1] - ends[0])
			var n := Vector2(-along.y, along.x).normalized() * r * 0.35
			for k in range(1, 6):
				var c: Vector2 = ends[0] + along * k / 6.0
				_line(c - n, c + n, Color(bar, bar.a * 0.7), 1.0)
			for end in ends:
				var star := PackedVector2Array()
				for i in 12:
					star.append(end + Vector2(r * (1.3 if i % 2 == 0 else 0.7), 0).rotated(t * 2.5 + i * TAU / 12.0))
				_neon(star, col, true, 1.6)
				_disc(end, r * 0.4, Color(col.lightened(0.4), 0.9))
		"layer":
			# A spider, laying hex charms.
			var hop: float = absf(sin(float(e.t) * PI / 0.6)) * 0.2 * r
			var c := pos - Vector2(0, hop)
			_ring(c, r * 0.7, col, 1.8, 14)
			_ring(c + Vector2(0, -r * 0.85), r * 0.32, col, 1.3, 10)
			for s in [-1.0, 1.0]:
				for k in 4:
					var a := -0.9 + k * 0.6
					var knee := c + Vector2(s * r * 1.05, r * a * 0.9 - r * 0.25)
					var foot := c + Vector2(s * r * 1.5, r * a * 1.2 + sin(float(e.t) * 12.0 + k) * r * 0.12)
					_neon(PackedVector2Array([c + Vector2(s * r * 0.55, r * a * 0.4), knee, foot]), col, false, 1.1)
			_disc(c, r * 0.22, Color(1.0, 0.85, 0.85, 0.9))

## A black hole: its pull shows as a faint field (asleep) or a swirling
## vortex (awake), and it swells with everything it eats. Runes circle it.
func _draw_well(e: Dictionary, t: float, u: float, col: Color, r: float) -> void:
	var pos: Vector2 = e.pos
	var active: bool = e.active
	var grow: float = Core.well_scale(e)
	var pulse_k: float = 0.5 + 0.5 * sin(t * (9.0 if active else 3.0))
	var wc: Color = col if active else Color(col, 0.6)
	var field: float = Core.well_range(e) * u
	if active:
		for arm in 5:
			var pts := PackedVector2Array()
			for k in 14:
				var f: float = 1.0 - k / 13.0
				var a: float = arm * TAU / 5.0 + f * 3.2 - t * 3.5
				pts.append(pos + Vector2(cos(a), sin(a)) * (r * grow * 1.1 + f * field * 0.5))
			_strip(pts, Color(col, 0.18), 2.0, true)
		_ring(pos, field * (0.3 + 0.05 * pulse_k), Color(col, 0.22), 1.2, 40)
	else:
		_ring(pos, field * 0.45, Color(col, 0.08 + 0.05 * pulse_k), 1.0, 32)
	_disc(pos, r * grow * 0.95, Color(0.02, 0.0, 0.03, 0.85))
	for i in 3:
		_ring(pos, r * grow * (0.45 + 0.28 * i + (0.08 * pulse_k if active else 0.0)), wc, 1.6, 28)
	for i in (0 if classic else 6):
		var a := t * (1.5 if active else 0.5) + i * TAU / 6.0
		_x_mark(pos + Vector2(cos(a), sin(a)) * r * grow * 1.3, r * 0.1, Color(wc, 0.8), 1.0)
	if active:
		_disc(pos, r * 0.3, Color(0.9, 0.8, 1.0, 0.9))
		var full: float = float(e.eaten) / Core.WELL_BURST_AT
		if full > 0.6:
			_ring(pos, r * grow * (1.1 + 0.15 * sin(t * 25.0)), Color(1, 0.85, 1.0, full * 0.6), 2.0, 28)

# ---------- bosses ----------

## Bosses are big compound shapes (owner, 2026-10-07: "larger, complex
## geometric formations"): rings within rings, struts, plates and turrets,
## all scaled by the boss's tier (b.scale).
func _draw_boss(b: Dictionary, t: float, u: float) -> void:
	var col: Color = Bosses.color_of(b)
	if float(b.flash) > 0.0:
		col = col.lerp(Color.WHITE, 0.7)
	var pos: Vector2 = b.pos
	var sc: float = float(b.get("scale", 1.0))
	var su := u * sc
	var warm: float = b.warm
	if warm > 0.0:
		# Arriving: a big closing ring and a growing ghost.
		var k: float = clampf(warm / 2.0, 0.0, 1.0)
		_ring(pos, Bosses.body_radius(b) * (1.0 + 3.0 * k), Color(col, 0.8 * (1.0 - k) + 0.1), 3.0, 48)
		_ring(pos, Bosses.body_radius(b) * (1.0 - k), Color(col, 0.4), 2.0, 32)
		if b.kind == "warden":
			_draw_pylons(b, t, u, 1.0 - k)
		return
	match b.kind:
		"queen":
			_draw_queen(b, t, su, col)
		"serpent":
			_draw_serpent(b, t, su, col)
		"scorpion":
			_draw_scorpion(b, t, su, col)
		"lord":
			_draw_lord(b, t, su, col)
		"titan":
			_draw_titan(b, t, su, col)
		"watcher":
			_draw_watcher(b, t, su, col)
		"warden":
			_draw_warden(b, t, u, su, col)

## A ring of `n` points, for star and polygon formations.
func _star(pos: Vector2, r_out: float, r_in: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		pts.append(pos + Vector2(r, 0).rotated(rot + i * PI / n))
	return pts

func _draw_queen(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var rings: Array = b.rings
	var outer := 0.0
	for ring in rings:
		outer = maxf(outer, float(ring.r))
	# A crown of thorns round the outside from tier 4, turning slowly.
	if int(b.get("tier", 1)) >= 4:
		_neon(_star(pos, (outer + 0.9) * su, (outer + 0.45) * su, 12, -t * 0.25), Color(col, 0.35), true, 1.4)
	# Struts from the core out to the last ring.
	for i in 6:
		var a := t * 0.3 + i * TAU / 6.0
		var d := Vector2(cos(a), sin(a))
		_seg(pos + d * Bosses.QUEEN_CORE * su, pos + d * outer * su, Color(col, 0.18), 2.0, true)
	for ring in rings:
		var rr: float = float(ring.r) * su
		_arc(pos, rr, 0, TAU, 64, Color(col, 0.12), 1.5, true)
		var plates: Array = ring.plates
		var n := plates.size()
		var seg := TAU / n
		for i in n:
			var hp: int = plates[i]
			if hp <= 0:
				continue
			var a0: float = float(ring.rot) + i * seg - seg * 0.42
			var pts := PackedVector2Array()
			for k in 7:
				var a := a0 + seg * 0.84 * k / 6.0
				pts.append(pos + Vector2(cos(a), sin(a)) * rr)
			var pc := Color(1.0, 0.75, 0.3).lerp(col, 0.5)
			pc.a = 0.45 + 0.55 * clampf(hp / 4.0, 0.0, 1.0)
			_neon(pts, pc, false, 4.0)
			var mid: float = float(ring.rot) + i * seg
			_disc(pos + Vector2(cos(mid), sin(mid)) * rr, 0.12 * su, Color(1, 0.9, 0.7, pc.a))
	# The core: two hexagons turning against each other round a hexagram.
	_neon(_poly(pos, Bosses.QUEEN_CORE * su, 6, t * 0.8), col, true, 3.0)
	_neon(_poly(pos, Bosses.QUEEN_CORE * su * 0.62, 3, -t * 1.3), col, true, 1.8)
	_neon(_poly(pos, Bosses.QUEEN_CORE * su * 0.62, 3, -t * 1.3 + PI), col, true, 1.8)
	_disc(pos, Bosses.QUEEN_CORE * su * 0.25, Color(1, 0.85, 0.95, 0.7 + 0.3 * sin(t * 6.0)))

func _draw_serpent(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var segs: Array = b.segs
	var hp_max := maxf(1.0, 10.0 * Bosses.hp_k_of(int(b.get("tier", 1))))
	var prev := pos
	for k in segs.size():
		var sp: Vector2 = segs[k]
		var d := (prev - sp).normalized() if prev != sp else Vector2.RIGHT
		var r := Bosses.SERPENT_SEG_R * su * (1.0 - 0.25 * k / maxf(1.0, segs.size()))
		# A hexagon along the body, a rib across it, a heart that dims as it's hit.
		_neon(_poly(sp, r, 6, d.angle()), col, true, 1.6)
		var n := Vector2(-d.y, d.x)
		_line(sp + n * r * 1.35, sp - n * r * 1.35, Color(col, 0.55), 1.1)
		var life := clampf(float(b.seg_hp[k]) / hp_max, 0.0, 1.0)
		_disc(sp, r * 0.35, Color(1, 1, 0.75, 0.25 + 0.6 * life))
		prev = sp
	var hd: Vector2 = b.dir
	var hp := Vector2(-hd.y, hd.x)
	var hr := 0.9 * su
	var bare := segs.is_empty()
	var hcol := Color(1, 1, 0.6) if bare else col
	var head := PackedVector2Array([pos + hd * hr * 1.8, pos + hp * hr * 1.1, pos - hd * hr * 0.8, pos - hp * hr * 1.1])
	_neon(head, hcol, true, 3.0)
	_neon(PackedVector2Array([pos + hd * hr * 1.0, pos + hp * hr * 0.5, pos - hd * hr * 0.3, pos - hp * hr * 0.5]), Color(hcol, 0.6), true, 1.4)
	for s in [-1.0, 1.0]:
		# Horns sweeping back, and the eyes.
		_neon(PackedVector2Array([pos + hp * s * hr * 0.9, pos + hp * s * hr * 1.7 - hd * hr * 0.6, pos + hp * s * hr * 1.5 - hd * hr * 1.3]), hcol, false, 2.0)
		_disc(pos + hd * hr * 0.4 + hp * s * hr * 0.45, hr * 0.18, Color(1, 0.3, 0.3))

func _draw_scorpion(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var f: Vector2 = b.dir
	var sd := Vector2(-f.y, f.x)
	var hr := Bosses.SCORP_HEAD * su
	var step: float = b.get("step", 0.0)
	# Where the tail will land: a red mark while it rears, so you know to move.
	var warn := Bosses.strike_warning(b)
	if warn > 0.0:
		var sp := Bosses.strike_point(b)
		var rr := Bosses.STINGER_OUT_R * su * (2.2 - 1.2 * warn)
		_disc(sp, rr, Color(1, 0.1, 0.15, 0.12 + 0.18 * warn))
		_arc(sp, rr, 0, TAU, 40, Color(1, 0.25, 0.3, 0.5 + 0.5 * warn), 3.0, true)
		_arc(sp, rr * 0.45, 0, TAU, 24, Color(1, 0.5, 0.4, 0.6 * warn), 2.0, true)
		for i in 4:
			var a := i * PI / 2.0 + t * 2.0
			var d := Vector2(cos(a), sin(a))
			_seg(sp + d * rr * 0.6, sp + d * rr * 1.25, Color(1, 0.3, 0.3, 0.8 * warn), 2.5, true)
	# Legs: four a side, arched like a spider's (out and up to the knee, then
	# down and back to the foot), stepping in turn.
	for s in [-1.0, 1.0]:
		for i in 4:
			var base: Vector2 = pos + f * hr * (0.45 - 0.38 * i) + sd * s * hr * 0.7
			var ph := step * 9.0 + i * 1.6 + (0.0 if s > 0 else PI)
			var splay := 0.45 - 0.3 * i  # front legs reach forward, back legs back
			var knee: Vector2 = base + sd * s * hr * 0.65 + f * hr * (splay + 0.35 + 0.12 * sin(ph))
			var foot: Vector2 = knee + sd * s * hr * 0.4 + f * hr * (splay - 0.75 + 0.15 * cos(ph))
			_neon(PackedVector2Array([base, knee, foot]), Color(col, 0.75), false, 1.5)
			_disc(knee, hr * 0.06, Color(col, 0.8))
	# The tail: a chain of plates shrinking to the stinger.
	var tail := Bosses.tail_points(b)
	if tail.size() > 1:
		var line := PackedVector2Array()
		for p in tail:
			line.append(p)
		_neon(line, Color(col, 0.8), false, 2.2)
		for k in range(1, tail.size() - 1):
			var p: Vector2 = tail[k]
			var d: Vector2 = ((tail[k + 1] as Vector2) - (tail[k - 1] as Vector2)).normalized()
			var r := 0.42 * su * (1.0 - 0.35 * k / tail.size())
			_neon(PackedVector2Array([p + d * r, p + Vector2(-d.y, d.x) * r * 0.7, p - d * r, p - Vector2(-d.y, d.x) * r * 0.7]), col, true, 1.5)
		var tip: Vector2 = tail[tail.size() - 1]
		var td: Vector2 = (tip - (tail[tail.size() - 2] as Vector2)).normalized()
		var open := Bosses.stinger_open(b)
		var scol := Color(1.0, 0.95, 0.4) if open else col
		if str(b.get("whip", "")) == "wind" and int(t * 14.0) % 2 == 0:
			scol = Color(1, 0.3, 0.3)  # rattling
		var sr := Bosses.STINGER_R * su
		var n := Vector2(-td.y, td.x)
		_neon(PackedVector2Array([tip - td * sr, tip + n * sr * 0.8, tip + td * sr * 1.6 + n * sr * 0.3, tip - n * sr * 0.8]), scol, true, 2.4)
		if open:
			var pr := Bosses.STINGER_OUT_R * su * (1.0 + 0.08 * sin(t * 12.0))
			_arc(tip, pr, 0, TAU, 32, Color(1, 0.95, 0.5, 0.75), 2.0, true)
			_disc(tip, sr * 0.45, Color(1, 1, 0.8, 0.9))
	# Arms and pincers.
	for i in 2:
		var sh := Bosses.shoulder_pos(b, i)
		var cp := Bosses.claw_pos(b, i)
		var s := -1.0 if i == 0 else 1.0
		var elbow := sh.lerp(cp, 0.5) + sd * s * hr * 0.55
		if int(b.claws[i]) <= 0:
			_neon(PackedVector2Array([sh, sh.lerp(elbow, 0.5)]), Color(col, 0.4), false, 2.0)
			continue
		_neon(PackedVector2Array([sh, elbow, cp - f * Bosses.SCORP_CLAW_R * su * 0.6]), col, false, 2.6)
		# A crab's pincer: a palm and two curved fingers that gape when it snaps.
		var open := clampf(float(b.snap[i]) / 0.25, 0.0, 1.0)
		var cr := Bosses.SCORP_CLAW_R * su
		var palm := PackedVector2Array()
		for k in 10:
			var a := TAU * k / 10.0
			palm.append(cp + f * cos(a) * cr * 0.75 + sd * sin(a) * cr * 0.55)
		_neon(palm, col, true, 2.2)
		for jaw in [-1.0, 1.0]:
			var n: Vector2 = sd * jaw
			var finger := PackedVector2Array([cp + f * cr * 0.55 + n * cr * 0.35,
				cp + f * cr * 1.2 + n * cr * (0.55 + 0.45 * open),
				cp + f * cr * 1.85 + n * cr * (0.35 + 0.55 * open),
				cp + f * cr * 2.2 + n * cr * (0.05 + 0.45 * open)])
			_neon(finger, col, false, 2.4)
	# The head: a carapace with a cluster of eyes; glowing once it's bare.
	var bare := Bosses.claws_left(b) == 0 and int(b.sting) <= 0
	var hcol := Color(1.0, 0.9, 0.45) if bare else col
	var shell := PackedVector2Array([pos + f * hr * 1.15, pos + f * hr * 0.55 + sd * hr * 0.95, pos - f * hr * 0.7 + sd * hr * 0.85,
		pos - f * hr * 1.05, pos - f * hr * 0.7 - sd * hr * 0.85, pos + f * hr * 0.55 - sd * hr * 0.95])
	_neon(shell, hcol, true, 3.0)
	_line(pos - f * hr * 0.2 + sd * hr * 0.8, pos - f * hr * 0.2 - sd * hr * 0.8, Color(hcol, 0.5), 1.2)
	_line(pos - f * hr * 0.6 + sd * hr * 0.75, pos - f * hr * 0.6 - sd * hr * 0.75, Color(hcol, 0.5), 1.2)
	for e in [Vector2(0.75, 0.22), Vector2(0.75, -0.22), Vector2(0.55, 0.45), Vector2(0.55, -0.45)]:
		_disc(pos + f * hr * e.x + sd * hr * e.y, hr * 0.09, Color(1, 0.3, 0.25))
	if bare:
		_disc(pos, hr * 0.3, Color(1, 0.9, 0.6, 0.5 + 0.3 * sin(t * 7.0)))

func _draw_lord(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var r := Bosses.LORD_R * su
	var angry: bool = int(b.phase) >= 2
	for arm in 7:
		var pts := PackedVector2Array()
		for k in 18:
			var f: float = 1.0 - k / 17.0
			var a: float = arm * TAU / 7.0 + f * 4.0 - t * (4.0 if angry else 2.5)
			pts.append(pos + Vector2(cos(a), sin(a)) * (r * 1.05 + f * r * 3.5))
		_strip(pts, Color(col, 0.22), 2.5, true)
	# Orbiting polygons: a triangle, a square and a pentagon on their own tilts.
	for i in 3:
		_neon(_poly(pos, r * (1.35 + 0.35 * i), 3 + i, t * (0.6 - 0.25 * i) * (1.0 if i % 2 == 0 else -1.0)), Color(col, 0.28), true, 1.3)
	_disc(pos, r, Color(0.02, 0.0, 0.0, 0.92))
	for i in 4:
		_ring(pos, r * (0.4 + 0.2 * i + 0.05 * sin(t * 5.0 + i)), col, 2.4 - i * 0.3, 40)
	_disc(pos, r * 0.2, Color(1, 0.85, 0.6, 0.9))

func _draw_titan(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var r := Bosses.TITAN_R * su
	var turrets: Array = b.turrets
	var guns := 0
	for h in turrets:
		if int(h) > 0:
			guns += 1
	# An outer frame: struts out to every turret mount.
	for i in turrets.size():
		var tp := Bosses.turret_pos(b, i)
		_seg(pos, tp, Color(col, 0.22 if int(turrets[i]) > 0 else 0.08), 3.0, true)
	_neon(_poly(pos, Bosses.TITAN_TURRET_OFF * su, turrets.size(), float(b.rot) + PI / turrets.size()), Color(col, 0.25), true, 1.4)
	var body := _poly(pos, r, 8, float(b.rot))
	_neon(body, col, true, 3.2)
	_neon(_poly(pos, r * 0.62, 8, -float(b.rot) * 1.5), col, true, 2.0)
	_neon(_poly(pos, r * 0.4, 4, float(b.rot) * 2.0), Color(col, 0.7), true, 1.6)
	var core_col := Color(1, 0.4, 0.3) if guns == 0 else Color(col, 0.5)
	_disc(pos, r * 0.28, Color(core_col, 0.85 if guns == 0 else 0.4))
	for i in turrets.size():
		if int(turrets[i]) <= 0:
			continue
		var tp := Bosses.turret_pos(b, i)
		var aim: Vector2 = (game.player_pos - tp).normalized()
		_neon(_poly(tp, Bosses.TITAN_TURRET_R * su, 4, float(b.rot) + PI / 4.0), Color(0.9, 0.95, 1.0), true, 2.2)
		_neon(PackedVector2Array([tp, tp + aim * 1.1 * su]), Color(1, 0.5, 0.4), false, 2.4)
	if b.get("state", "") == "charge":
		_seg(pos, pos - (b.dir as Vector2) * r * 2.5, Color(col, 0.3), r * 0.8)

func _draw_watcher(b: Dictionary, t: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var er := Bosses.WATCHER_EYE * su
	var fr := Bosses.WATCHER_FRAME * su
	var rot: float = b.rot
	# The frame: a hexagram turning both ways, ticks round a ring, spokes in.
	_neon(_poly(pos, fr, 3, rot), Color(col, 0.75), true, 2.2)
	_neon(_poly(pos, fr, 3, -rot + PI), Color(col, 0.75), true, 2.2)
	_arc(pos, fr * 1.12, 0, TAU, 72, Color(col, 0.3), 1.5, true)
	for i in 24:
		var a := i * TAU / 24.0 + rot * 0.5
		var d := Vector2(cos(a), sin(a))
		_seg(pos + d * fr * 1.08, pos + d * fr * (1.2 if i % 2 == 0 else 1.15), Color(col, 0.5), 1.5, true)
	for i in 6:
		var a := rot + i * TAU / 6.0
		_seg(pos + Vector2(cos(a), sin(a)) * er * 1.1, pos + Vector2(cos(a), sin(a)) * fr * 0.5, Color(col, 0.25), 1.5, true)
	# The eye looks where it aims.
	var look: Vector2 = b.dir
	var state := str(b.state)
	var lid := 0.12 if state == "watch" else (1.0 if state in ["aim", "fire"] else 0.75)
	var almond := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		almond.append(pos + Vector2(-cos(a) * er * 1.25, -sin(a) * er * lid).rotated(look.angle()))
	for i in range(1, 16):
		var a := PI * i / 16.0
		almond.append(pos + Vector2(cos(a) * er * 1.25, sin(a) * er * lid).rotated(look.angle()))
	if Geometry2D.triangulate_polygon(almond).size() > 0:
		_fill(almond, Color(0.05, 0.0, 0.02, 0.9))
	_neon(almond, col, true, 3.0)
	if state == "watch":
		for i in 5:  # lashes on the shut lid
			var x := (i - 2) * er * 0.45
			var p0 := pos + Vector2(x, er * lid).rotated(look.angle())
			_line(p0, p0 + Vector2(x * 0.15, er * 0.4).rotated(look.angle()), Color(col, 0.7), 1.3)
		return
	var iris := pos + look * er * 0.25
	var ir := er * 0.6 * minf(1.0, lid * 1.2)
	var icol := Color(1, 0.9, 0.4) if state == "daze" else Color(1, 0.2, 0.25)
	_ring(iris, ir, icol, 2.2, 28)
	if state == "daze":
		# Dazed: a slow spiral in the iris (it takes double damage now).
		var sp := PackedVector2Array()
		for k in 24:
			var a := k * 0.5 - t * 3.0
			sp.append(iris + Vector2(cos(a), sin(a)) * ir * k / 24.0)
		_strip(sp, Color(icol, 0.8), 1.6, true)
	else:
		var pulse := 0.6 + 0.4 * sin(t * (22.0 if state == "fire" else 10.0))
		_disc(iris, ir * 0.45, Color(1, 0.15, 0.2, pulse))
		_disc(iris, ir * 0.18, Color(1, 0.95, 0.9))

func _draw_warden(b: Dictionary, t: float, u: float, su: float, col: Color) -> void:
	var pos: Vector2 = b.pos
	var r := Bosses.WARDEN_R * su
	var rot: float = b.rot
	var shield := Bosses.shield_up(b)
	_draw_pylons(b, t, u, 1.0)
	# Links from each standing pylon to the fortress, pulses running inward.
	for p in b.pylons:
		if int(p.hp) <= 0:
			continue
		var a: Vector2 = p.pos
		_seg(a, pos, Color(0.55, 0.9, 1.0, 0.18), 2.0, true)
		var k := fposmod(t * 0.6 + float(p.t) * 0.1, 1.0)
		_disc(a.lerp(pos, k), 0.18 * u, Color(0.7, 0.95, 1.0, 0.7))
	# The fortress: a hexagon with six bastions, a turning square, a core.
	var hexa := _poly(pos, r, 6, rot)
	_neon(hexa, col, true, 3.2)
	for v in hexa:
		_neon(_poly(v, r * 0.2, 4, rot + PI / 4.0), col, true, 1.6)
	_neon(_poly(pos, r * 0.6, 4, -rot * 1.7), col, true, 2.0)
	_neon(_poly(pos, r * 0.6, 4, -rot * 1.7 + PI / 4.0), Color(col, 0.6), true, 1.4)
	var core_col := Color(1, 0.5, 0.4) if not shield else Color(0.7, 0.9, 1.0)
	_disc(pos, r * 0.25, Color(core_col, 0.6 + 0.3 * sin(t * 5.0)))
	if shield:
		var sr := Bosses.shield_r(b)
		_disc(pos, sr, Color(0.5, 0.8, 1.0, 0.07 + 0.03 * sin(t * 3.0)))
		_ring(pos, sr, Color(0.6, 0.9, 1.0, 0.75), 2.2, 64)
		# A lattice of hexagons on the bubble.
		for i in 12:
			var a := i * TAU / 12.0 + t * 0.2
			var c := pos + Vector2(cos(a), sin(a)) * sr * 0.72
			_neon(_poly(c, sr * 0.16, 6, a), Color(0.6, 0.9, 1.0, 0.25), true, 1.0)

## The Warden's pylons: crystals in the map's corners (also while it arrives).
func _draw_pylons(b: Dictionary, t: float, u: float, alpha: float) -> void:
	var pr := Bosses.pylon_r(b)
	for p in b.get("pylons", []):
		var c: Vector2 = p.pos
		if int(p.hp) <= 0:
			for i in 5:  # shards
				var a := i * TAU / 5.0 + 0.4
				var d := Vector2(cos(a), sin(a))
				_line(c + d * pr * 0.4, c + d * pr * 0.9, Color(0.5, 0.7, 0.9, 0.35 * alpha), 1.2)
			continue
		var pc := Color(1, 1, 1, alpha) if float(p.get("flash", 0.0)) > 0.0 else Color(0.6, 0.95, 1.0, alpha)
		var bob := sin(t * 2.0 + float(p.t)) * 0.12 * u
		var crystal := PackedVector2Array([c + Vector2(0, -pr * 1.7 + bob), c + Vector2(pr * 0.8, bob), c + Vector2(0, pr * 1.2 + bob), c + Vector2(-pr * 0.8, bob)])
		_disc(c, pr * 1.9, Color(0.4, 0.8, 1.0, 0.08 * alpha))
		_neon(crystal, pc, true, 2.6)
		_neon(PackedVector2Array([c + Vector2(0, -pr * 0.9 + bob), c + Vector2(pr * 0.35, bob), c + Vector2(0, pr * 0.6 + bob), c + Vector2(-pr * 0.35, bob)]), Color(pc, 0.6 * alpha), true, 1.4)
		var k := clampf(float(p.hp) / maxf(1.0, float(p.max)), 0.0, 1.0)
		_arc(c, pr * 2.2, -PI / 2.0, -PI / 2.0 + TAU * k, 32, Color(0.6, 0.95, 1.0, 0.8 * alpha), 2.5, true)

## The Watcher's beams: a thin sight line while it aims, a blazing beam when
## it fires; both end at the first tombstone.
func _draw_beams(t: float, u: float) -> void:
	for bm in game.beams:
		var a: Vector2 = bm.from
		var b: Vector2 = bm.to
		var half: float = bm.half
		if bm.on:
			_seg(a, b, Color(1.0, 0.15, 0.2, 0.25), half * 4.0)
			_seg(a, b, Color(1.0, 0.3, 0.35, 0.75), half * 2.0)
			_seg(a, b, Color(1.0, 0.95, 0.95), half * 0.7)
			_disc(b, half * (1.6 + 0.3 * sin(t * 40.0)), Color(1, 0.6, 0.5, 0.8))
		elif bm.get("locked", false):
			# Locked on: it fires down this line in a moment -- blinking, as
			# wide as the beam will be.
			var blink := 0.35 if int(t * 16.0) % 2 == 0 else 0.85
			_seg(a, b, Color(1.0, 0.2, 0.25, 0.18 * blink), half * 2.0)
			_seg(a, b, Color(1.0, 0.85, 0.85, blink), 2.5, true)
			_disc(b, 0.25 * u, Color(1, 0.4, 0.4, blink))
		else:
			var flick := 0.45 + 0.35 * sin(t * 25.0)
			_seg(a, b, Color(1.0, 0.25, 0.3, flick), 2.0, true)
			_disc(b, 0.18 * u, Color(1, 0.3, 0.3, flick))

## A tombstone: the Watcher's beam and shots stop at it.
func _draw_tombstone(r: Rect2, u: float) -> void:
	var w := r.size.x
	var top := r.position.y + w * 0.5
	var pts := PackedVector2Array()
	pts.append(Vector2(r.position.x, r.end.y))
	pts.append(Vector2(r.position.x, top))
	for i in 9:
		var a := PI + PI * i / 8.0
		pts.append(Vector2(r.position.x + w * 0.5, top) + Vector2(cos(a), sin(a)) * w * 0.5)
	pts.append(Vector2(r.end.x, r.end.y))
	var stone := Color(0.72, 0.78, 0.92) if not classic else Color(0.6, 0.7, 0.85)
	_fill(pts, Color(0.05, 0.06, 0.1, 0.92))
	_neon(pts, stone, true, 2.2)
	var c := Vector2(r.position.x + w * 0.5, top + r.size.y * 0.12)
	if classic:
		_neon(_poly(c, w * 0.22, 4, PI / 4.0), Color(stone, 0.6), true, 1.4)
	else:
		_line(c + Vector2(0, -w * 0.25), c + Vector2(0, w * 0.35), Color(stone, 0.7), 1.4)
		_line(c + Vector2(-w * 0.18, -w * 0.08), c + Vector2(w * 0.18, -w * 0.08), Color(stone, 0.7), 1.4)

## A wall piece (a level's "walls"): a dark slab with a neon edge.
func _draw_wall(pts: PackedVector2Array) -> void:
	var edge := Color(0.72, 0.78, 0.92) if not classic else Color(0.45, 0.75, 1.0)
	_fill(pts, Color(0.05, 0.06, 0.1, 0.92))
	_neon(pts, edge, true, 2.4)

# ---------- familiars ----------

## A familiar: a small spirit animal drawn upright -- raven, moth, bull, owl,
## bat or wisp.
func _draw_familiar(d: Dictionary, t: float, u: float) -> void:
	var col: Color = Drones.color_of(d.kind)
	var c: Vector2 = d.pos
	var s := 0.55 * u
	if d.kind == "sweep":
		_arc(game.player_pos, Drones.SWEEP_RADIUS * u, 0, TAU, 48, Color(col, 0.12), 2.0, true)
	var flap := sin(t * 14.0) * 0.35
	match d.kind:
		"attack":  # raven: wings in a flapping V, a beak
			_neon(PackedVector2Array([c + Vector2(-s * 1.2, -s * (0.3 + flap)), c, c + Vector2(s * 1.2, -s * (0.3 + flap))]), col, false, 1.4)
			_neon(PackedVector2Array([c + Vector2(-s * 0.2, 0), c + Vector2(0, s * 0.45), c + Vector2(s * 0.2, 0)]), col, true, 1.2)
		"collect":  # moth: two pairs of round wings
			for side in [-1.0, 1.0]:
				_ring(c + Vector2(side * s * 0.55, -s * 0.25), s * (0.5 + flap * 0.3), col, 1.2, 10)
				_ring(c + Vector2(side * s * 0.4, s * 0.4), s * 0.3, col, 1.1, 8)
			_line(c + Vector2(0, -s * 0.6), c + Vector2(0, s * 0.7), col, 1.2)
		"ram":  # bull: a head with two horns
			_ring(c, s * 0.55, col, 1.4, 12)
			for side in [-1.0, 1.0]:
				_neon(PackedVector2Array([c + Vector2(side * s * 0.45, -s * 0.3), c + Vector2(side * s * 1.1, -s * 0.45), c + Vector2(side * s * 1.0, -s * 0.95)]), col, false, 1.3)
		"snipe":  # owl: big ringed eyes, ear tufts
			_ring(c, s * 0.75, col, 1.4, 14)
			for side in [-1.0, 1.0]:
				_ring(c + Vector2(side * s * 0.3, -s * 0.1), s * 0.25, col, 1.1, 10)
				_disc(c + Vector2(side * s * 0.3, -s * 0.1), s * 0.09, Color(1, 1, 1, 0.9))
				_line(c + Vector2(side * s * 0.45, -s * 0.6), c + Vector2(side * s * 0.65, -s * 1.0), col, 1.1)
		"defend":  # bat: scalloped wings
			for side in [-1.0, 1.0]:
				_neon(PackedVector2Array([c, c + Vector2(side * s * 0.6, -s * (0.5 + flap)), c + Vector2(side * s * 1.3, -s * (0.2 + flap)),
					c + Vector2(side * s * 1.0, s * 0.2), c + Vector2(side * s * 0.6, s * 0.05), c + Vector2(side * s * 0.3, s * 0.3)]), col, false, 1.2)
			_ring(c, s * 0.22, col, 1.2, 8)
		"sweep":  # wisp: a little flame
			_draw_soul(c, s * 0.75, t * 4.0, col)

# ---------- player ----------

## Your ship, in both skins (owner, 2026-10-07): the owner's horned demon
## skull, flying mouth first, its carved slits glowing red; a flame leaves
## its back between the horns, leaping when you speed up and settling to
## your cruising speed.
func _draw_player(t: float, u: float) -> void:
	var pos: Vector2 = game.player_pos
	var inv: float = game.invuln_timer
	var d: Vector2 = game.ship_dir
	# Flicker in the last second, as the shield is about to drop.
	if not (inv > 0.0 and inv < 1.0 and int(inv * 12.0) % 2 == 0):
		_draw_flame(pos, d, t, u)
		_draw_ship(pos, d, u)
	if inv > 0.0:
		# The shield halo, pulsing faster as it runs out.
		var rate: float = 5.0 if inv > 1.0 else 16.0
		var pulse_k: float = 0.5 + 0.5 * sin(t * rate)
		var hr: float = (1.5 + 0.12 * pulse_k) * u
		_arc(pos, hr, 0, TAU, 40, Color(0.4, 0.85, 1.0, 0.18), 0.5 * u, true)
		_arc(pos, hr, 0, TAU, 40, Color(0.6, 0.92, 1.0, 0.55 + 0.3 * pulse_k), 2.0, true)
	# Sanctuary: a small crown (Classic) or a candle flame (Voodoo) over
	# your ship while you may shoot.
	if game.rules.king and game.king_zone >= 0 and classic:
		_neon(PackedVector2Array([pos + Vector2(-0.4, -1.0) * u, pos + Vector2(-0.4, -1.4) * u, pos + Vector2(-0.15, -1.2) * u,
			pos + Vector2(0, -1.5) * u, pos + Vector2(0.15, -1.2) * u, pos + Vector2(0.4, -1.4) * u, pos + Vector2(0.4, -1.0) * u]), Color(1, 0.85, 0.3), true, 1.4)
	elif game.rules.king and game.king_zone >= 0:
		_draw_soul(pos + Vector2(0, -1.4 * u), 0.18 * u, t * 4.0, Color(1, 0.85, 0.3))

## The demon skull: a dark body with a neon rim, red-hot slits.
func _draw_ship(pos: Vector2, d: Vector2, u: float) -> void:
	if _ship_body.is_empty():
		_ship_body = PackedVector2Array(Ship.OUTLINE)
		_ship_fill = [Geometry2D.triangulate_polygon(_ship_body).size() > 0]
		for slit in Ship.SLITS:
			var sp := PackedVector2Array(slit)
			_ship_slits.append(sp)
			_ship_fill.append(Geometry2D.triangulate_polygon(sp).size() > 0)
	var k := u * SHIP_SCALE
	var xf := Transform2D(d.angle(), Vector2(k, k), 0.0, pos)
	var body: PackedVector2Array = xf * _ship_body
	if _ship_fill[0]:
		_fill(body, Color(0.03, 0.05, 0.09, 0.92))
	for i in _ship_slits.size():
		var sp: PackedVector2Array = xf * (_ship_slits[i] as PackedVector2Array)
		if _ship_fill[i + 1]:
			_fill(sp, Color(1.0, 0.2, 0.3, 0.95))
		else:
			_neon(sp, Color(1.0, 0.3, 0.38), true, 0.6)
	_neon(body, Color(0.7, 0.95, 1.0), true, 1.0)

## The flame from the skull's back: red fire around a white-hot core. Its
## length is a small pilot flame at rest, your speed while cruising, and
## a long burst while you speed up.
func _draw_flame(pos: Vector2, d: Vector2, t: float, u: float) -> void:
	var p := Vector2(-d.y, d.x)
	var root: Vector2 = pos + d * Ship.FLAME_ROOT.x * SHIP_SCALE * u
	var flick := 1.0 + 0.12 * sin(t * 37.0) + 0.08 * sin(t * 23.0 + 1.3)
	var length := (0.4 + 0.8 * flame + 1.0 * flame_boost) * flick * u
	var width := (0.2 + 0.08 * flame + 0.14 * flame_boost) * u
	for layer in 3:
		var k: float = [1.0, 0.75, 0.45][layer]
		var col: Color = [Color(1.0, 0.12, 0.22, 0.3), Color(1.0, 0.3, 0.35, 0.75), Color(1.0, 0.92, 0.9, 0.95)][layer]
		var pts := PackedVector2Array()
		for i in 9:  # one side, root to tip
			var f := i / 8.0
			var w := width * k * sin(PI * (0.15 + 0.85 * f)) * (0.85 + 0.15 * sin(f * 9.0 + t * 18.0))
			pts.append(root - d * length * k * f + p * (w + sin(t * 29.0 + f * 5.0) * 0.03 * u * f))
		for i in range(7, 0, -1):  # and back down the other side
			var f := i / 8.0
			var w := width * k * sin(PI * (0.15 + 0.85 * f)) * (0.85 + 0.15 * sin(f * 9.0 + t * 18.0 + 1.0))
			pts.append(root - d * length * k * f - p * (w - sin(t * 29.0 + f * 5.0) * 0.03 * u * f))
		_fill(pts, col)

# ---------- the Classic skin (exactly as before the 2026-10-05 re-theme) ----------

## A tiny yellow crystal: a thin elongated gem (not a box, so it can't be
## mistaken for an enemy) that shimmers rather than spins.
func _draw_gem(pos: Vector2, r: float, phase: float, color: Color, big: bool = false) -> void:
	var w := r * (0.55 if not big else 0.7)
	var h := r * 1.5
	var pts := PackedVector2Array([pos + Vector2(0, -h), pos + Vector2(w, -h * 0.2), pos + Vector2(0, h), pos + Vector2(-w, -h * 0.2)])
	_neon(pts, color, true, 1.2)
	var glint: float = 0.5 + 0.5 * sin(phase * 2.0)
	_disc(pos + Vector2(0, -h * 0.25), maxf(1.0, r * 0.18), Color(1, 1, 0.85, color.a * (0.5 + 0.5 * glint)))

func _draw_mine(m: Dictionary, t: float, u: float) -> void:
	var armed: bool = float(m.age) >= Core.MINE_ARM
	var col := Color(1.0, 0.3, 0.3) if armed else Color(1.0, 0.6, 0.4, 0.5)
	var left: float = Core.MINE_LIFE - float(m.age)
	if left < 2.0 and int(left * 8.0) % 2 == 0:
		col.a *= 0.4
	var r := Core.MINE_RADIUS * u
	_neon(_poly(m.pos, r * 1.4, 4, t * 2.0), col, true, 1.3)
	_disc(m.pos, r * (0.35 + 0.15 * sin(t * 9.0 + m.pos.x)), Color(1, 0.8, 0.7, col.a))

## An orange dart that streaks behind it (gold after a gate bounce).
func _draw_dart(b: Dictionary, d: Vector2, gold: bool, u: float) -> void:
	var side := Vector2(-d.y, d.x)
	var front: Vector2 = b.pos + d * 0.5 * u
	var back: Vector2 = b.pos - d * 0.25 * u
	var c1 := Color(1.0, 0.85, 0.2) if gold else (Color(0.6, 0.85, 1.0) if b.get("drone", false) else Color(1.0, 0.65, 0.2))
	_seg(back, back - d * 1.6 * u, Color(c1, 0.25), 0.28 * u)
	_fill(PackedVector2Array([front, back + side * 0.1 * u, back - side * 0.1 * u]), c1)
	_seg(front, back, Color(1.0, 0.95, 0.7), 1.5)

func _draw_enemy_classic(e: Dictionary, t: float, u: float) -> void:
	var col: Color = Core.color_of(e.type)
	var pos: Vector2 = e.pos
	var r: float = Core.radius_of(e.type)
	var warm: float = e.warm
	if warm > 0.0:
		# Spawning in: a ring that closes in on a dim, shrinking-out copy.
		var k: float = clampf(warm / Core.WARM_TIME, 0.0, 1.0)
		if e.type in Core.GATES:
			var ends := Core.gate_ends(e)
			_neon(PackedVector2Array([ends[0], ends[1]]), Color(col, 0.3 + 0.4 * (1.0 - k)), false, 1.2)
			return
		_ring(pos, r * (1.0 + 2.5 * k), Color(col, 0.7 * (1.0 - k) + 0.2), 1.5, 20)
		if e.type != "ufo":
			_disc(pos, r * 0.25 * (1.0 - k), Color(col, 0.6))
		return
	var spin: float = t * 3.0 + float(e.id)
	match e.type:
		"grunt":
			var pts := PackedVector2Array([pos + Vector2(0, -r * 1.2), pos + Vector2(r * 1.2, 0), pos + Vector2(0, r * 1.2), pos + Vector2(-r * 1.2, 0)])
			_neon(pts, col)
			_neon(PackedVector2Array([pos + Vector2(0, -r * 0.5), pos + Vector2(r * 0.5, 0), pos + Vector2(0, r * 0.5), pos + Vector2(-r * 0.5, 0)]), col, true, 1.4)
		"wanderer":
			for i in 4:
				var a := spin * 1.4 + i * PI / 2.0
				var tri := PackedVector2Array([pos, pos + Vector2(r * 1.2, 0).rotated(a), pos + Vector2(r * 1.2, r * 0.9).rotated(a)])
				_neon(tri, col, true, 1.6)
		"duck":
			_neon(_poly(pos, r * 1.35, 4, PI / 4.0), col)
		"rocket":
			var d: Vector2 = (e.dir as Vector2)
			var p := Vector2(-d.y, d.x)
			var pts := PackedVector2Array([pos + d * r * 1.4, pos - d * r * 0.9 + p * r * 0.95, pos - d * r * 0.3, pos - d * r * 0.9 - p * r * 0.95])
			var speed_k: float = clampf(float(e.slow), 0.0, 1.0)
			_seg(pos - d * r * 0.8, pos - d * r * (1.0 + 4.0 * speed_k), Color(1.0, 0.6, 0.2, 0.45 * speed_k), r * 0.9)
			_neon(pts, col)
		"repulsor":
			# A blue rhino: armoured orange front, soft blue back.
			var d: Vector2 = e.dir
			var p := Vector2(-d.y, d.x)
			var charging: bool = e.state == "charge"
			if charging:
				_seg(pos - d * r, pos - d * r * 5.0, Color(0.4, 0.6, 1.0, 0.3), r * 1.2)
			var back := PackedVector2Array([pos + p * r * 1.0, pos - d * r * 1.2 + p * r * 0.6, pos - d * r * 1.2 - p * r * 0.6, pos - p * r * 1.0])
			_neon(back, col, false, 2.0)
			var front := PackedVector2Array([pos + p * r * 1.1, pos + d * r * 0.6 + p * r * 0.7, pos + d * r * 1.6, pos + d * r * 0.6 - p * r * 0.7, pos - p * r * 1.1])
			var orange := Color(1.0, 0.55, 0.15)
			_neon(front, orange, false, 2.4)
			if e.state == "aim":
				var k: float = 1.0 - clampf(float(e.st) / Core.REPULSOR_AIM, 0.0, 1.0)
				_disc(pos + d * r * 0.4, r * 0.25, Color(1, 0.8, 0.4, 0.3 + 0.7 * k))
		"neutron":
			_ring(pos, r * 1.05, col, 1.8)
			for i in 3:
				var a := spin * 1.8 + i * TAU / 3.0
				_ring(pos + Vector2(r * 0.55, 0).rotated(a), r * 0.32, col, 1.3, 10)
		"gear":
			var teeth := PackedVector2Array()
			var fast: float = 1.0 + float(e.eaten) * 0.5
			for i in 16:
				var rr := r * (1.25 if i % 2 == 0 else 0.85)
				teeth.append(pos + Vector2(rr, 0).rotated(t * 2.0 * fast + i * TAU / 16.0))
			_neon(teeth, col, true, 1.6)
			_neon(PackedVector2Array([pos + Vector2(-r * 0.6, 0), pos + Vector2(r * 0.6, 0)]), col, false, 1.4)
		"mayfly":
			var a := (e.vel as Vector2).angle() if (e.vel as Vector2).length() > 1.0 else 0.0
			_neon(_poly(pos, r * 1.3, 3, a), col, true, 1.3)
		"weaver":
			_neon(_poly(pos, r * 1.35, 4, spin * 0.7 + PI / 4.0), col)
			_neon(_poly(pos, r * 0.65, 4, -spin * 0.7 + PI / 4.0), col, true, 1.3)
		"spinner", "mini":
			var sq := _poly(pos, r * 1.35, 4, spin * 0.9 + PI / 4.0)
			_neon(sq, col, true, 1.8 if e.type == "spinner" else 1.4)
			_neon(PackedVector2Array([sq[0], sq[2]]), col, false, 1.2)
			_neon(PackedVector2Array([sq[1], sq[3]]), col, false, 1.2)
		"snake":
			var segs: Array = e.segs
			for k in range(segs.size() - 1, -1, -1):
				var fade: float = 1.0 - float(k) / segs.size() * 0.6
				_ring(segs[k], 0.3 * u, Color(1.0, 0.8, 0.3, fade), 1.4, 8)
			var hd: Vector2 = (e.vel as Vector2).normalized() if (e.vel as Vector2).length() > 1.0 else Vector2.RIGHT
			var hp := Vector2(-hd.y, hd.x)
			_neon(PackedVector2Array([pos + hd * r * 1.5, pos + hp * r * 0.9, pos - hd * r * 0.7, pos - hp * r * 0.9]), col, true, 2.0)
			_disc(pos, r * 0.3, Color(1, 1, 1, 0.9))
		"well":
			_draw_well(e, t, u, col, r)
		"proton":
			# Little skittering circles: they jitter as they run.
			var jit := Vector2(sin(t * 31.0 + float(e.id)), cos(t * 27.0 + float(e.id) * 1.7)) * r * 0.15
			_ring(pos + jit, r * 1.1, col, 1.8, 14)
			_disc(pos + jit, r * 0.3, Color(0.8, 1.0, 1.0, 0.8))
		"ufo":
			var flat := PackedVector2Array()
			for i in 20:
				var a := i * TAU / 20.0
				flat.append(pos + Vector2(cos(a) * r * 1.5, sin(a) * r * 0.8).rotated(spin * 0.4))
			_neon(flat, col, true, 2.0)
			_ring(pos, r * 0.4, col, 1.4, 12)
		"nufo":
			var flat := PackedVector2Array()
			for i in 16:
				var a := i * TAU / 16.0
				flat.append(pos + Vector2(cos(a) * r * 1.45, sin(a) * r * 0.6))
			_neon(flat, col, true, 1.6)
			_arc(pos - Vector2(0, r * 0.25), r * 0.6, PI, TAU, 10, Color(col.lightened(0.4), 0.9), 1.6, true)
			_disc(pos + Vector2(sin(t * 8.0 + float(e.id)) * r * 0.8, r * 0.2), r * 0.15, Color(1, 1, 1, 0.8))
		"gate", "golden":
			var ends := Core.gate_ends(e)
			var golden: bool = e.type == "golden"
			var bar := Color(1.0, 0.9, 0.4) if golden else Color(0.9, 0.95, 1.0)
			if golden and float(e.life) < 2.0 and int(float(e.life) * 8.0) % 2 == 0:
				bar.a = 0.4
			_neon(PackedVector2Array([ends[0], ends[1]]), Color(bar, bar.a * 0.85), false, 2.0)
			for end in ends:
				_neon(_poly(end, r * 1.2, 6, t * 2.5), col, true, 2.0)
				_disc(end, r * 0.45, Color(col.lightened(0.4), 0.9))
		"layer":
			var hop: float = absf(sin(float(e.t) * PI / 0.6)) * 0.2 * r
			var body := _poly(pos - Vector2(0, hop), r * 1.1, 4, PI / 4.0)
			_neon(body, col, true, 1.8)
			for i in 4:
				var a := i * PI / 2.0 + PI / 4.0
				_neon(PackedVector2Array([pos + Vector2(r * 0.8, 0).rotated(a), pos + Vector2(r * 1.5, 0).rotated(a + 0.4)]), col, false, 1.2)
			_disc(pos - Vector2(0, hop), r * 0.3, Color(1.0, 0.3, 0.3, 0.9))

func _draw_drone(d: Dictionary, t: float, u: float) -> void:
	var col: Color = Drones.color_of(d.kind)
	var pos: Vector2 = d.pos
	if d.kind == "sweep":
		_arc(game.player_pos, Drones.SWEEP_RADIUS * u, 0, TAU, 48, Color(col, 0.12), 2.0, true)
	var dir: Vector2 = (d.vel as Vector2).normalized() if (d.vel as Vector2).length() > 1.0 else game.ship_dir
	var p := Vector2(-dir.y, dir.x)
	var s := 0.52 * u
	_neon(PackedVector2Array([pos + dir * s, pos - dir * s * 0.7 + p * s * 0.7, pos - dir * s * 0.3, pos - dir * s * 0.7 - p * s * 0.7]), col, true, 1.5)
	_disc(pos, s * 0.2, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 8.0)))

## A familiar's own flame, out of its back the way it flies, longer the faster
## it goes, in its colour around a white core.
func _draw_familiar_flame(d: Dictionary, t: float, u: float) -> void:
	var v: Vector2 = d.vel
	var sp := clampf(v.length() / (12.0 * u), 0.0, 1.2)
	var dir: Vector2 = d.get("facing", Vector2.UP)
	var col: Color = Drones.color_of(d.kind)
	var root: Vector2 = (d.pos as Vector2) - dir * 0.3 * u
	var p := Vector2(-dir.y, dir.x)
	var flick := 1.0 + 0.15 * sin(t * 41.0 + float(d.get("seed", 0.0)) * 7.0)
	var length := (0.18 + 0.75 * sp) * flick * u
	var width := (0.09 + 0.05 * sp) * u
	for layer in 3:
		var k: float = [1.0, 0.72, 0.42][layer]
		var c: Color = [Color(col, 0.3), Color(col.lightened(0.3), 0.75), Color(1, 1, 1, 0.9)][layer]
		var pts := PackedVector2Array()
		for i in 7:
			var f := i / 6.0
			pts.append(root - dir * length * k * f + p * width * k * sin(PI * (0.15 + 0.85 * f)))
		for i in range(5, 0, -1):
			var f := i / 6.0
			pts.append(root - dir * length * k * f - p * width * k * sin(PI * (0.15 + 0.85 * f)))
		_fill(pts, c)

## A small bar under a familiar that has taken hits.
func _draw_familiar_health(d: Dictionary, u: float) -> void:
	var full := Drones.max_hp(d)
	var hp := int(d.get("hp", full))
	if hp >= full:
		return
	var w := 0.9 * u
	var at: Vector2 = (d.pos as Vector2) + Vector2(-w / 2.0, 0.6 * u)
	_box(Rect2(at, Vector2(w, 0.12 * u)), Color(0, 0, 0, 0.6))
	_box(Rect2(at, Vector2(w * hp / full, 0.12 * u)), Color(0.3, 1.0, 0.5) if hp * 2 > full else Color(1.0, 0.35, 0.35))
