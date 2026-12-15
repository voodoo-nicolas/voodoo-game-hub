extends RefCounted

## DEATH weapon icons, drawn in code (M1, 2026-12-14): the weapon grid, the
## weapon button and the help. draw(ci, w, c, s) draws weapon `w` on any
## CanvasItem centred at c, about 2*s across. Bone, wood, iron and soul
## colours, one dark outline, readable at 40 px. Few arcs/circles each (UI
## only: a handful of buttons, not a per-frame world cost).

const BONE := Color(0.92, 0.88, 0.76)
const INK := Color(0.08, 0.05, 0.07)
const WOOD := Color(0.58, 0.36, 0.18)
const IRON := Color(0.52, 0.54, 0.6)
const SOUL := Color(0.45, 1.0, 0.75)
const RED := Color(0.95, 0.3, 0.25)
const PURPLE := Color(0.75, 0.45, 1.0)

static func draw(ci: CanvasItem, w: String, c: Vector2, s: float) -> void:
	match w:
		"launcher":
			_bone(ci, c + Vector2(-s * 0.8, s * 0.5), c + Vector2(s * 0.8, -s * 0.5), s * 0.28)
		"grenade":
			_skull(ci, c, s * 0.62)
		"scatter":
			_skull(ci, c + Vector2(0, s * 0.15), s * 0.48)
			for k in 3:
				var a := -PI / 2.0 + (k - 1) * 0.9
				var p := c + Vector2(cos(a), sin(a)) * s * 0.82
				_bone(ci, p - Vector2(cos(a), sin(a)) * s * 0.16, p + Vector2(cos(a), sin(a)) * s * 0.16, s * 0.1)
		"seeker":
			for k in 4:
				var t := float(k) / 4.0
				ci.draw_circle(c + Vector2(-s * 0.8 + t * s * 0.6, s * 0.45 - t * s * 0.3), s * (0.1 + t * 0.08), Color(SOUL, 0.25 + t * 0.2))
			ci.draw_circle(c + Vector2(s * 0.15, -s * 0.05), s * 0.5, Color(SOUL, 0.35))
			ci.draw_circle(c + Vector2(s * 0.15, -s * 0.05), s * 0.32, SOUL)
			ci.draw_rect(Rect2(c + Vector2(s * 0.02, -s * 0.15), Vector2(s * 0.1, s * 0.12)), INK)
			ci.draw_rect(Rect2(c + Vector2(s * 0.22, -s * 0.15), Vector2(s * 0.1, s * 0.12)), INK)
		"rifle":
			var a2 := c + Vector2(-s * 0.9, s * 0.25)
			var b2 := c + Vector2(s * 0.9, -s * 0.15)
			ci.draw_line(a2, b2, INK, s * 0.32)
			ci.draw_line(a2, b2, BONE, s * 0.18)
			for k in 4:
				var p2 := a2.lerp(b2, 0.2 + k * 0.14)
				ci.draw_line(p2 + Vector2(0, -s * 0.2), p2 + Vector2(-s * 0.06, s * 0.22), BONE, s * 0.08)
			ci.draw_line(c + Vector2(-s * 0.5, s * 0.2), c + Vector2(-s * 0.6, s * 0.7), WOOD, s * 0.2)
		"ravens":
			for k in 3:
				var p3 := c + Vector2((k - 1) * s * 0.62, (k % 2) * s * 0.35 - s * 0.2)
				_bird(ci, p3, s * 0.42)
		"tomb":
			_headstone(ci, c + Vector2(0, s * 0.1), s * 0.78)
		"keg":
			ci.draw_rect(Rect2(c - Vector2(s * 0.5, s * 0.7), Vector2(s, s * 1.4)), INK)
			ci.draw_rect(Rect2(c - Vector2(s * 0.42, s * 0.62), Vector2(s * 0.84, s * 1.24)), WOOD)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.42, -s * 0.36), Vector2(s * 0.84, s * 0.12)), IRON)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.42, s * 0.24), Vector2(s * 0.84, s * 0.12)), IRON)
			ci.draw_line(c + Vector2(0, -s * 0.62), c + Vector2(s * 0.25, -s * 0.95), Color(1, 0.8, 0.3), s * 0.1)
		"trap":
			_trap(ci, c + Vector2(0, s * 0.2), s * 0.8, true)
		"shovel":
			ci.draw_line(c + Vector2(-s * 0.7, -s * 0.7), c + Vector2(s * 0.25, s * 0.25), INK, s * 0.26)
			ci.draw_line(c + Vector2(-s * 0.7, -s * 0.7), c + Vector2(s * 0.25, s * 0.25), WOOD, s * 0.14)
			var bl := PackedVector2Array([c + Vector2(s * 0.12, s * 0.12), c + Vector2(s * 0.5, s * 0.02), c + Vector2(s * 0.85, s * 0.85),
				c + Vector2(s * 0.02, s * 0.5)])
			ci.draw_colored_polygon(bl, IRON)
			ci.draw_polyline(bl + PackedVector2Array([bl[0]]), INK, s * 0.06)
		"shove":
			ci.draw_circle(c, s * 0.55, INK)
			ci.draw_circle(c, s * 0.46, BONE)
			for k in 3:
				var x := c.x - s * 0.24 + k * s * 0.24
				ci.draw_line(Vector2(x, c.y - s * 0.3), Vector2(x, c.y + s * 0.05), INK, s * 0.07)
			ci.draw_line(c + Vector2(-s * 1.0, 0), c + Vector2(-s * 0.65, 0), BONE, s * 0.1)
			ci.draw_line(c + Vector2(-s * 0.95, -s * 0.3), c + Vector2(-s * 0.65, -s * 0.2), BONE, s * 0.08)
		"hook":
			for k in 4:
				ci.draw_circle(c + Vector2(-s * 0.8 + k * s * 0.22, s * 0.7 - k * s * 0.22), s * 0.09, IRON)
			ci.draw_line(c + Vector2(-s * 0.05, -s * 0.05), c + Vector2(s * 0.35, -s * 0.45), IRON, s * 0.16)
			ci.draw_arc(c + Vector2(s * 0.25, -s * 0.05), s * 0.42, -0.2, PI * 0.95, 12, IRON, s * 0.16)
			ci.draw_line(c + Vector2(s * 0.67, -s * 0.13), c + Vector2(s * 0.55, -s * 0.35), IRON, s * 0.14)
		"wings":
			_wing(ci, c, s, 1.0, 0.0)
			_wing(ci, c, s, -1.0, 0.0)
			ci.draw_circle(c, s * 0.16, INK)
		"swap":
			ci.draw_arc(c, s * 0.62, 0.3, PI - 0.3, 14, PURPLE, s * 0.16)
			ci.draw_arc(c, s * 0.62, PI + 0.3, TAU - 0.3, 14, PURPLE, s * 0.16)
			_tip(ci, c + Vector2(-s * 0.6, s * 0.2), Vector2(0, -1), s * 0.28, PURPLE)
			_tip(ci, c + Vector2(s * 0.6, -s * 0.2), Vector2(0, 1), s * 0.28, PURPLE)
			ci.draw_circle(c, s * 0.2, Color(PURPLE, 0.6))
		"plank":
			var t := Transform2D(-0.35, c)
			ci.draw_set_transform_matrix(t)
			ci.draw_rect(Rect2(-s * 0.95, -s * 0.22, s * 1.9, s * 0.44), INK)
			ci.draw_rect(Rect2(-s * 0.88, -s * 0.15, s * 1.76, s * 0.3), WOOD)
			ci.draw_line(Vector2(-s * 0.7, 0), Vector2(s * 0.7, 0), WOOD.darkened(0.3), s * 0.05)
			ci.draw_circle(Vector2(-s * 0.7, 0), s * 0.06, IRON)
			ci.draw_circle(Vector2(s * 0.7, 0), s * 0.06, IRON)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		"skip":
			for k in 2:
				var x0 := c.x - s * 0.7 + k * s * 0.6
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, c.y - s * 0.5), Vector2(x0 + s * 0.55, c.y),
					Vector2(x0, c.y + s * 0.5)]), BONE)
			ci.draw_rect(Rect2(c.x + s * 0.5, c.y - s * 0.5, s * 0.16, s), BONE)

static func _bone(ci: CanvasItem, a: Vector2, b: Vector2, r: float) -> void:
	ci.draw_line(a, b, INK, r * 1.6)
	ci.draw_line(a, b, BONE, r)
	var n := (b - a).normalized().orthogonal() * r * 0.6
	for p in [a, b]:
		ci.draw_circle(p + n, r * 0.62, BONE)
		ci.draw_circle(p - n, r * 0.62, BONE)

static func _skull(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r * 1.12, INK)
	ci.draw_circle(c, r, BONE)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.55), Vector2(r, r * 0.5)), BONE)
	ci.draw_circle(c + Vector2(-r * 0.38, r * 0.05), r * 0.24, INK)
	ci.draw_circle(c + Vector2(r * 0.38, r * 0.05), r * 0.24, INK)

static func _bird(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s * 0.35), c + Vector2(-s * 0.3, -s * 0.1), c + Vector2(0, s * 0.25),
		c + Vector2(s * 0.3, -s * 0.1), c + Vector2(s, -s * 0.35), c + Vector2(s * 0.2, s * 0.25), c + Vector2(0, s * 0.45),
		c + Vector2(-s * 0.2, s * 0.25)]), Color(0.12, 0.1, 0.14))
	ci.draw_circle(c + Vector2(0, s * 0.05), s * 0.07, RED)

static func _headstone(ci: CanvasItem, c: Vector2, s: float) -> void:
	var col := Color(0.6, 0.6, 0.66)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.58, -s * 0.2), Vector2(s * 1.16, s * 1.0)), INK)
	ci.draw_circle(c + Vector2(0, -s * 0.2), s * 0.58, INK)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.5, -s * 0.2), Vector2(s, s * 0.92)), col)
	ci.draw_circle(c + Vector2(0, -s * 0.2), s * 0.5, col)
	ci.draw_line(c + Vector2(0, -s * 0.45), c + Vector2(0, s * 0.25), INK, s * 0.1)
	ci.draw_line(c + Vector2(-s * 0.22, -s * 0.2), c + Vector2(s * 0.22, -s * 0.2), INK, s * 0.1)

## A set of bone jaws on the ground; `open` false = snapped shut.
static func _trap(ci: CanvasItem, c: Vector2, s: float, open: bool) -> void:
	ci.draw_rect(Rect2(c + Vector2(-s * 0.7, s * 0.05), Vector2(s * 1.4, s * 0.18)), IRON)
	var lift := s * (0.55 if open else 0.12)
	for side in [-1.0, 1.0]:
		var base := c + Vector2(side * s * 0.6, s * 0.05)
		var top := c + Vector2(side * s * 0.15, -lift)
		ci.draw_line(base, top, INK, s * 0.2)
		ci.draw_line(base, top, BONE, s * 0.12)
		for k in 3:
			var p := base.lerp(top, 0.25 + k * 0.25)
			ci.draw_line(p, p + Vector2(-side * s * 0.16, -s * 0.05), BONE, s * 0.07)
	ci.draw_circle(c + Vector2(0, s * 0.12), s * 0.1, RED)

## One bat wing (side +1 right, -1 left); flap 0..1 lifts it.
static func _wing(ci: CanvasItem, c: Vector2, s: float, side: float, flap: float) -> void:
	var up := -s * (0.55 + 0.35 * flap)
	var pts := PackedVector2Array([c, c + Vector2(side * s * 0.45, up), c + Vector2(side * s * 1.0, up * 0.8),
		c + Vector2(side * s * 0.82, s * 0.05), c + Vector2(side * s * 0.6, -s * 0.05), c + Vector2(side * s * 0.4, s * 0.12),
		c + Vector2(side * s * 0.2, s * 0.0)])
	ci.draw_colored_polygon(pts, Color(0.2, 0.12, 0.2))
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.55, 0.4, 0.5), maxf(1.0, s * 0.06))

static func _tip(ci: CanvasItem, p: Vector2, d: Vector2, s: float, col: Color) -> void:
	var n := d.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([p + d * s, p - d * s * 0.3 + n * s * 0.7, p - d * s * 0.3 - n * s * 0.7]), col)
