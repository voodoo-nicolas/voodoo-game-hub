extends RefCounted

## Evolution: all creature drawing, in code (no image assets). Every function
## draws into any CanvasItem `ci` in local space: +x is "forward", so the body
## is rotated by `heading` with draw_set_transform and the transform is reset
## at the end.

const HALO := {
	"prey": Color("7dff3a"), "hunter": Color("ff4f9a"), "equal": Color("d8e4ff"),
	"toxic": Color("d7ff2a"), "rare": Color("ffd23f"),
}

static func _reset(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- graphics pass (2026-12-29) ----------
## How deep the player is, 0 (sunlit) .. 1 (the dark): the game sets it each frame. Creatures give off a faint
## light of their own down there, so the deep is never just dark shapes on dark water.
static var deep: float = 0.0
## This individual's own build (set by draw_creature from its seed, 1.0 for the player): longer / taller body.
static var _vl: float = 1.0
static var _vh: float = 1.0
static var _soft_tex: Texture2D

## A soft round light (white centre fading to nothing); `size` may be an ellipse. One texture rect: ~0.5 µs.
static func soft(ci: CanvasItem, c: Vector2, size: Vector2, col: Color) -> void:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.4, Color(1, 1, 1, 0.38))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_soft_tex = tex
	ci.draw_texture_rect(_soft_tex, Rect2(c - size, size * 2.0), false, col)

## Fin rays: every fin of one creature adds its rays here and they go out as ONE multiline (`_flush_rays`).
static var _fin_hue: float = 0.0     # this individual's fins: hue shift from its body colour (0 = the same)
static var _mark: int = 0            # this individual's own markings (fish with none of their kind's): see _fish

## A fin outline with its corners cut round (the two ends, where it joins the body, stay put).
static func _rounded(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size()
	if n < 3 or n > 8:
		return pts
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(1, n - 1):
		out.append(pts[i].lerp(pts[i - 1], 0.3))
		out.append(pts[i].lerp(pts[i - 1], 0.08).lerp(pts[i + 1], 0.08))
		out.append(pts[i].lerp(pts[i + 1], 0.3))
	out.append(pts[n - 1])
	return out

static var _rays := PackedVector2Array()
static var _ray_col := Color.WHITE

static func _add_rays(pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var base := (pts[0] + pts[n - 1]) * 0.5
	_ray_col = Color(col.lightened(0.45), 0.5)
	for i in range(1, n - 1):
		_rays.append(base)
		_rays.append(pts[i])
		# one more ray between this point and the next, so a three-point fin still gets a fan
		var q := pts[i].lerp(pts[i + 1] if i + 1 < n - 1 else pts[i - 1], 0.5)
		_rays.append(base)
		_rays.append(base.lerp(q, 0.92))

static func _flush_rays(ci: CanvasItem, r: float) -> void:
	if _rays.size() >= 2:
		ci.draw_multiline(_rays, _ray_col, maxf(r * 0.018, 1.0))
	_rays.clear()

## This individual's own shade of its species' colour (hue, strength and brightness all shift a little).
static func _own_col(col: Color, sd: float, k: float) -> Color:
	var a := fposmod(sd * 0.6180339, 1.0) - 0.5
	var b := fposmod(sd * 0.3819660 + 0.3, 1.0) - 0.5
	var c := fposmod(sd * 0.7548777 + 0.7, 1.0) - 0.5
	return Color.from_hsv(fposmod(col.h + a * 0.09 * k, 1.0), clampf(col.s * (1.0 + b * 0.3 * k), 0.0, 1.0), clampf(col.v * (1.0 + c * 0.26 * k), 0.0, 1.0), col.a)

## A wobbling closed outline around the origin (local space).
static func _blob(r: float, sides: int, t: float, sd: float, amp: float = 0.035) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var k := 1.0 + amp * sin(ang * 3.0 + t * 2.2 + sd) + amp * 0.7 * sin(ang * 5.0 - t * 3.1 + sd * 1.7)
		pts.append(Vector2.RIGHT.rotated(ang) * r * k)
	return pts

static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var c := pts.duplicate()
	c.append(pts[0])
	return c

# ---------- cheap drawing (2026-10-29) ----------
# In Godot 4.7 every draw_circle / draw_arc / draw_polyline / draw_colored_polygon call costs 60-110 µs (each
# one makes its own GPU buffer), while a texture rect costs 0.5 µs and a draw_multiline ~12 µs. Evolution made
# well over 1,000 such calls a frame (5-15 fps on a weak GPU), so circles are drawn as a white disc texture and
# arcs / polylines as one multiline. Same signatures as the CanvasItem calls, with the canvas item first.
# Antialiased multiline segments overlap at their joints, which shows as bright dots on see-through colours, so
# only solid colours are antialiased.

static var _disc_tex: Array = []    # white discs, 16 / 64 / 256 px (the closest size keeps the edge sharp)

static func _disc_texture(px: float) -> Texture2D:
	if _disc_tex.is_empty():
		for s in [16, 64, 256]:
			var g := Gradient.new()
			g.set_offset(0, 0.0)
			g.set_color(0, Color.WHITE)
			g.set_offset(1, 1.0)
			g.set_color(1, Color(1, 1, 1, 0))
			g.add_point(1.0 - 2.0 / float(s), Color.WHITE)     # solid to one texel from the rim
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

## A filled circle (like draw_circle).
static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	ci.draw_texture_rect(_disc_texture(r * 2.0), Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col)

## An arc outline (like draw_arc: `n` points from angle a0 to a1).
static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float = -1.0, aa: bool = false) -> void:
	if n < 2:
		return
	var segs := PackedVector2Array()
	segs.resize((n - 1) * 2)
	var prev := c + Vector2(cos(a0), sin(a0)) * r
	for i in range(1, n):
		var a := lerpf(a0, a1, float(i) / float(n - 1))
		var p := c + Vector2(cos(a), sin(a)) * r
		segs[(i - 1) * 2] = prev
		segs[(i - 1) * 2 + 1] = p
		prev = p
	ci.draw_multiline(segs, col, w, aa and col.a >= 0.99)

## A line through the points (like draw_polyline).
static func strip(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float = -1.0, aa: bool = false) -> void:
	var n := pts.size()
	if n < 2:
		return
	var segs := PackedVector2Array()
	segs.resize((n - 1) * 2)
	for i in range(1, n):
		segs[(i - 1) * 2] = pts[i - 1]
		segs[(i - 1) * 2 + 1] = pts[i]
	ci.draw_multiline(segs, col, w, aa and col.a >= 0.99)

## A soft glow, nothing more: red for something that can eat you, sickly green for poison, gold for a rare one.
## Everything else gets no marking.
static func draw_halo(ci: CanvasItem, c: Vector2, r: float, kind: String, t: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	match kind:
		"hunter":
			disc(ci, c, r * 2.1, Color(1.0, 0.1, 0.18, 0.05 + 0.02 * pulse))
			disc(ci, c, r * 1.6, Color(1.0, 0.1, 0.18, 0.08 + 0.03 * pulse))
			disc(ci, c, r * 1.25, Color(1.0, 0.15, 0.2, 0.12 + 0.04 * pulse))
		"toxic":
			disc(ci, c, r * 1.6, Color(0.8, 1.0, 0.1, 0.07 + 0.03 * pulse))
		"rare":
			# Rare: a bright golden glow, ripples spreading through the water and sparkles circling it.
			disc(ci, c, r * 2.6, Color(1.0, 0.85, 0.2, 0.05 + 0.03 * pulse))
			disc(ci, c, r * 1.8, Color(1.0, 0.85, 0.2, 0.12 + 0.07 * pulse))
			draw_ripples(ci, c, r, t, 1.0)
			for i in 5:
				var a := t * 1.6 + TAU * float(i) / 5.0
				var p := c + Vector2.RIGHT.rotated(a) * r * (1.45 + 0.12 * sin(t * 5.0 + float(i)))
				var tw := 0.5 + 0.5 * sin(t * 7.0 + float(i) * 2.3)
				disc(ci, p, maxf(r * 0.09, 1.5) * (0.6 + 0.6 * tw), Color(1.0, 0.97, 0.7, 0.55 + 0.45 * tw))

## Rings spreading out from a rare creature, like ripples in the water. `alpha` fades them (the game also
## draws faint ones a little beyond your sight, so you notice something special is near).
static func draw_ripples(ci: CanvasItem, c: Vector2, r: float, t: float, alpha: float) -> void:
	for q in 3:
		var f := fposmod(t * 0.45 + float(q) / 3.0, 1.0)
		var rr := r * (1.3 + 3.2 * f)
		arc(ci, c, rr, 0.0, TAU, 40, Color(1.0, 0.88, 0.4, 0.45 * (1.0 - f) * alpha), maxf(r * 0.06, 2.0), true)

# ---------- other creatures ----------

## Shapes drawn by `_animal` (everything from size 3 on, and the rare creatures).
const ANIMAL_SHAPES := ["fish", "jelly", "squid", "ray", "snake", "octopus", "turtle", "star", "seahorse", "mermaid", "poseidon",
	"crab", "shrimp", "nautilus", "urchin", "slug",       # 2026-12-29: more kinds of body
	"megalodon", "kraken", "leviathan", "serpent", "wyrm", "maw", "titan", "ammonite", "phantom", "isopod"]     # the sea monsters' own

## One creature of species `sp` (evolution_data.gd). `voodoo`: neon wireframe skin. `lvl`: its own size, which
## decides what the toxic and rare ones (sized relative to you) look like: from size 3 on they are animals,
## never giant bacteria. `detail`: draw cell parts (nucleus, vacuoles ...), only while you are size 1-2.
static func draw_creature(ci: CanvasItem, c: Vector2, r: float, sp: Dictionary, heading: float, t: float, sd: float, voodoo: bool, lvl: int = 1, detail: bool = true) -> void:
	if r < 1.5:
		return
	var col: Color = sp.col
	var shape: String = sp.shape
	var plan: Dictionary = sp.get("fish", {})
	if sp.has("adv") and lvl >= 3:
		shape = sp.adv.shape
		plan = sp.adv.get("fish", {})
	# 2026-12-29: no two of a kind look the same: each has its own shade and build (poisonous and rare ones keep
	# nearly their exact colour, it is how you tell them)
	col = _own_col(col, sd, 0.3 if (sp.role == "toxic" or sp.role == "rare") else 1.0)
	# round 3 (2026-12-29): a soft shadow under every animal, a little down and to the side, so it stands off the
	# water behind it (not in the dark deep, not the giants, not the small pictures in menus)
	if not voodoo and deep < 0.7 and r > 7.0 and r < 110.0 and ANIMAL_SHAPES.has(shape):
		soft(ci, c + Vector2(r * 0.16, r * 0.38), Vector2(r * 1.3, r * 1.0), Color(0.0, 0.01, 0.04, 0.3 * (1.0 - deep / 0.7)))
	ci.draw_set_transform(c, heading, Vector2.ONE)
	if deep > 0.05 and not voodoo and r > 5.0 and r < 110.0:      # (not the giants: a see-through patch that big costs the GPU)
		soft(ci, Vector2.ZERO, Vector2(r, r) * 2.2, Color(col.lightened(0.35), 0.18 * deep))
	if ANIMAL_SHAPES.has(shape):
		_vl = 1.0 + (fposmod(sd * 0.447, 1.0) - 0.5) * 0.16
		_vh = 1.0 + (fposmod(sd * 0.829 + 0.2, 1.0) - 0.5) * 0.2
		# round 2: every other individual has fins of another tint, and plain fish get markings of their own
		# (poisonous and rare creatures stay exactly as they are: their look is how you know them)
		if sp.role != "toxic" and sp.role != "rare":
			var fh := fposmod(sd * 0.911 + 0.13, 1.0)
			_fin_hue = (fh - 0.75) * 0.5 if fh > 0.5 else 0.0          # -0.125 .. +0.125
			_mark = int(fposmod(sd * 0.713 + 0.4, 1.0) * 7.0)
		_animal(ci, r, col, shape, plan, t, sd, lvl, voodoo)
		_fin_hue = 0.0
		_mark = 0
		_vl = 1.0
		_vh = 1.0
		_reset(ci)
		return
	if voodoo:
		_creature_voodoo(ci, r, col, shape, t, sd)
		_reset(ci)
		return
	var feats: Array = sp.get("feats", [])
	_feats_back(ci, r, col, t, sd, feats)
	match shape:
		"blob":
			_amoeba(ci, r, col, t, sd, detail)
		"spiral":
			_spiral(ci, r, col, t, sd)
		"beads":
			_beads(ci, r, col, t, sd, detail)
		"rod":
			_rod(ci, r, col, t, sd, detail)
		"chain":
			_chain(ci, r, col, t, sd)
		"bumpy":
			_bumpy(ci, r, col, t, sd)
		"spiky":
			_spiky(ci, r, col, t, sd, sp.role)
		"corona":
			_corona(ci, r, col, t, sd, detail)
		"worm":
			_worm(ci, r, col, t, sd)
		"tailed":
			_tailed(ci, r, col, t, sd, detail)
		"eyed":
			_eyed(ci, r, col, t, sd, detail)
		"phage":
			_phage(ci, r, col, t, sd)
		"trumpet":
			_trumpet(ci, r, col, t, sd, detail)
		"radio":
			_radio(ci, r, col, t, sd)
		"rotifer":
			_rotifer(ci, r, col, t, sd, detail)
		"bear":
			_bear(ci, r, col, t, sd)
		"copepod":
			_copepod(ci, r, col, t, sd)
	_feats_front(ci, r, col, t, sd, feats)
	_reset(ci)

static func _shade(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col.darkened(0.55))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(p * 0.84)
	ci.draw_colored_polygon(inner, col.darkened(0.12))
	var core := PackedVector2Array()
	for p in pts:
		core.append(p * 0.5 + Vector2(-0.06, -0.08) * pts[0].length())
	ci.draw_colored_polygon(core, col.lightened(0.3))
	var cl := _closed(pts)
	strip(ci, cl, col.lightened(0.35), maxf(pts[0].length() * 0.06, 1.4), true)
	_gloss(ci, pts)

## 2026-12-29: a wet shine on a body: a soft light patch toward the front and a small bright glint (two texture rects).
static func _gloss(ci: CanvasItem, pts: PackedVector2Array) -> void:
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var half := (hi - lo) * 0.5
	if half.x < 3.0 or half.y < 3.0:
		return
	var mid := (hi + lo) * 0.5
	if half.x < 130.0:           # on a giant only the small glint: big see-through patches cost the GPU
		soft(ci, mid + Vector2(half.x * 0.18, -half.y * 0.3), Vector2(half.x * 0.62, half.y * 0.42), Color(1, 1, 1, 0.15))
	soft(ci, mid + Vector2(half.x * 0.4, -half.y * 0.38), Vector2(half.x * 0.2, half.y * 0.16), Color(1, 1, 1, 0.42))

static func _beads(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var pts := _blob(r, 24, t, sd)
	_shade(ci, pts, col)
	for j in (5 if detail else 0):
		var a := sd + float(j) * 1.3
		disc(ci, Vector2.RIGHT.rotated(a) * r * (0.25 + 0.4 * fmod(float(j) * 0.37, 1.0)), r * 0.09, col.darkened(0.5))
	for i in range(0, 24, 3):
		var d := pts[i].normalized()
		ci.draw_line(pts[i], pts[i] + d.rotated(sin(t * 7.0 + i) * 0.3) * r * 0.2, Color(col, 0.7), maxf(r * 0.03, 1.0), true)

static func _rod(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var half := r * 1.35
	var th := r * 0.55
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + PI * float(i) / 9.0
		pts.append(Vector2(half - th, 0) + Vector2(cos(a), sin(a)) * th)
	for i in 10:
		var a2 := PI / 2.0 + PI * float(i) / 9.0
		pts.append(Vector2(-half + th, 0) + Vector2(cos(a2), sin(a2)) * th)
	_shade(ci, pts, col)
	for j in (4 if detail else 0):
		disc(ci, Vector2(lerpf(-half * 0.6, half * 0.6, float(j) / 3.0), sin(sd + float(j) * 2.0) * th * 0.3), th * 0.18, col.darkened(0.5))

static func _chain(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var n := 5
	var br := r * 0.42
	for i in n:
		var f := float(i) / float(n - 1)
		var p := Vector2(lerpf(r * 1.2, -r * 1.2, f), sin(t * 3.0 + f * 4.0 + sd) * r * 0.22)
		var pts := _blob(br, 14, t, sd + float(i))
		for k in pts.size():
			pts[k] += p
		ci.draw_colored_polygon(pts, col.darkened(0.45))
		disc(ci, p, br * 0.72, col.darkened(0.05))
		disc(ci, p + Vector2(-br * 0.2, -br * 0.25), br * 0.3, col.lightened(0.45))
		strip(ci, _closed(pts), col.lightened(0.3), maxf(br * 0.12, 1.2), true)

static func _bumpy(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var pts := _blob(r, 28, t, sd, 0.015)
	ci.draw_colored_polygon(pts, col.darkened(0.45))
	strip(ci, _closed(pts), col.lightened(0.3), maxf(r * 0.08, 1.4), true)
	# Rosette bumps: rings of little hexagonal plates.
	for ring in 3:
		var rad := r * (0.28 + 0.27 * float(ring))
		var cnt := 5 + ring * 4
		for j in cnt:
			var a := TAU * float(j) / float(cnt) + float(ring) * 0.4 + sd
			var p := Vector2.RIGHT.rotated(a) * rad
			var br := r * 0.15
			var hex := PackedVector2Array()
			for k in 6:
				hex.append(p + Vector2.RIGHT.rotated(TAU * float(k) / 6.0) * br)
			ci.draw_colored_polygon(hex, col.lightened(0.1))
			strip(ci, _closed(hex), col.darkened(0.5), maxf(r * 0.025, 1.0), true)
	disc(ci, Vector2.ZERO, r * 0.13, col.lightened(0.4))

static func _spiky(ci: CanvasItem, r: float, col: Color, t: float, sd: float, role: String) -> void:
	var n := 12
	var body := r * 0.78
	for i in n:
		var a := TAU * float(i) / float(n) + sd + sin(t * 1.5 + float(i)) * 0.04
		var d := Vector2.RIGHT.rotated(a)
		var ln := r * (1.0 + 0.06 * sin(t * 4.0 + float(i) * 2.0))
		ci.draw_line(d * body * 0.9, d * ln, col.darkened(0.15), maxf(r * 0.07, 1.4), true)
		disc(ci, d * ln, maxf(r * 0.11, 1.6), col.lightened(0.25))
	var pts := _blob(body, 24, t, sd, 0.03)
	_shade(ci, pts, col)
	if role == "toxic":
		# a sickly skull-like mark: two dark eyes
		for sgn in [-1.0, 1.0]:
			disc(ci, Vector2(body * 0.18, sgn * body * 0.28), body * 0.15, Color(0.04, 0.05, 0.0))
		ci.draw_line(Vector2(-body * 0.3, -body * 0.25), Vector2(-body * 0.3, body * 0.25), Color(0.04, 0.05, 0.0), maxf(r * 0.05, 1.2))
	elif role == "rare":
		disc(ci, Vector2.ZERO, body * 0.5, Color(1, 1, 0.8, 0.35 + 0.25 * sin(t * 6.0)))

static func _corona(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var body := r * 0.8
	var pts := _blob(body, 28, t, sd, 0.02)
	ci.draw_colored_polygon(pts, col.darkened(0.5))
	ci.draw_colored_polygon(_scaled(pts, 0.86), col.darkened(0.1))
	for j in 14:
		var a := TAU * float(j) / 14.0 + sd
		var d := Vector2.RIGHT.rotated(a)
		ci.draw_line(d * body * 0.92, d * r * 0.98, Color("63c5ff"), maxf(r * 0.06, 1.4), true)
		disc(ci, d * r, maxf(r * 0.1, 1.6), Color("63c5ff"))
	for j in (6 if detail else 0):
		var a2 := sd + float(j) * 1.05
		disc(ci, Vector2.RIGHT.rotated(a2) * body * (0.2 + 0.45 * fmod(float(j) * 0.41, 1.0)), body * 0.1, col.lightened(0.45))
	strip(ci, _closed(pts), col.lightened(0.3), maxf(r * 0.05, 1.4), true)

static func _worm(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var pts := PackedVector2Array()
	for j in 22:
		var f := float(j) / 21.0
		pts.append(Vector2(lerpf(r * 1.7, -r * 1.7, f), sin(f * 7.0 - t * 5.0 + sd) * r * 0.55))
	strip(ci, pts, col.darkened(0.5), maxf(r * 0.7, 3.0), true)
	strip(ci, pts, col, maxf(r * 0.5, 2.2), true)
	strip(ci, pts, col.lightened(0.4), maxf(r * 0.14, 1.2), true)
	disc(ci, pts[0], maxf(r * 0.34, 2.0), col.lightened(0.1))

static func _phage(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var head := PackedVector2Array()
	for k in 6:
		head.append(Vector2(r * 0.55, 0) + Vector2.RIGHT.rotated(TAU * float(k) / 6.0 + PI / 6.0) * r * 0.62)
	ci.draw_colored_polygon(head, col.darkened(0.2))
	strip(ci, _closed(head), col.lightened(0.4), maxf(r * 0.06, 1.4), true)
	ci.draw_line(Vector2(r * 0.55, -r * 0.5), Vector2(r * 0.55, r * 0.5), col.lightened(0.2), maxf(r * 0.035, 1.0))
	ci.draw_line(Vector2(0, 0), Vector2(-r * 0.8, 0), col.lightened(0.2), maxf(r * 0.16, 2.0), true)
	for j in 6:
		var f := float(j) / 5.0 - 0.5
		var base := Vector2(-r * 0.8, 0)
		var foot := Vector2(-r * 1.35, f * r * 1.6 + sin(t * 4.0 + float(j) + sd) * r * 0.1)
		strip(ci, PackedVector2Array([base, base + Vector2(-r * 0.2, f * r * 0.5), foot]), col.darkened(0.1), maxf(r * 0.05, 1.2), true)

## A single-celled blob (amoeba): irregular, with a nucleus and a few vacuoles.
static func _amoeba(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var ang := TAU * float(i) / 28.0
		var k := 1.0 + 0.10 * sin(ang * 3.0 + t * 1.6 + sd) + 0.07 * sin(ang * 2.0 - t * 1.1 + sd * 1.3)
		pts.append(Vector2.RIGHT.rotated(ang) * r * 0.9 * k)
	_shade(ci, pts, col)
	if not detail:
		return
	disc(ci, Vector2(-r * 0.1, r * 0.05), r * 0.26, col.darkened(0.5))
	arc(ci, Vector2(-r * 0.1, r * 0.05), r * 0.26, 0.0, TAU, 18, col.lightened(0.4), maxf(r * 0.04, 1.0), true)
	for j in 3:
		var a := sd + float(j) * 2.1
		disc(ci, Vector2.RIGHT.rotated(a) * r * 0.55, r * 0.09, Color(col.lightened(0.5), 0.6))

## A coiled bacterium (spirillum).
static func _spiral(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var pts := PackedVector2Array()
	for j in 26:
		var f := float(j) / 25.0
		pts.append(Vector2(lerpf(r * 1.4, -r * 1.4, f), sin(f * TAU * 2.4 + t * 5.0 + sd) * r * 0.42))
	strip(ci, pts, col.darkened(0.5), maxf(r * 0.5, 3.0), true)
	strip(ci, pts, col, maxf(r * 0.34, 2.0), true)
	strip(ci, pts, col.lightened(0.45), maxf(r * 0.1, 1.0), true)

## Extra body parts drawn behind the body: tail, fins, arms.
static func _feats_back(ci: CanvasItem, r: float, col: Color, t: float, sd: float, feats: Array) -> void:
	if feats.has("tail"):
		var line := PackedVector2Array()
		for j in 14:
			var f := float(j) / 13.0
			line.append(Vector2(-r * 0.8 - r * 1.7 * f, sin(t * 8.0 - f * 5.0 + sd) * r * 0.3 * f))
		_tapered(ci, line, r * 0.3, Color(col, 0.5))
		_tapered(ci, line, r * 0.18, col.lightened(0.2))
	if feats.has("fins"):
		for sgn in [-1.0, 1.0]:
			var w := sin(t * 5.0 + sd + sgn) * r * 0.1
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r * 0.1, sgn * r * 0.7), Vector2(-r * 0.7, sgn * (r * 1.3 + w)), Vector2(-r * 0.9, sgn * r * 0.6)]), Color(col.lightened(0.15), 0.8))
	if feats.has("arms"):
		for k in 5:
			var base_a: float = [1.9, 2.5, 3.14159, 3.78, 4.38][k]
			var dir := Vector2.RIGHT.rotated(base_a)
			var side := dir.orthogonal()
			var line2 := PackedVector2Array()
			for j in 10:
				var f2 := float(j) / 9.0
				line2.append(dir * r * (0.75 + 1.1 * f2) + side * sin(t * 4.0 + float(k) * 1.6 - f2 * 4.0 + sd) * r * 0.26 * f2)
			_tapered(ci, line2, r * 0.2, Color(col, 0.6))
			_tapered(ci, line2, r * 0.11, col.lightened(0.2))

## Extra body parts drawn over the body: cilia, eye.
static func _feats_front(ci: CanvasItem, r: float, col: Color, t: float, sd: float, feats: Array) -> void:
	if feats.has("cilia"):
		for j in 20:
			var a := TAU * float(j) / 20.0
			var d := Vector2.RIGHT.rotated(a)
			ci.draw_line(d * r * 0.88, d.rotated(sin(t * 7.0 + float(j) * 1.9) * 0.35) * r * 1.12, Color(col, 0.8), maxf(r * 0.03, 1.0), true)
	if feats.has("eye"):
		var e := Vector2(r * 0.45, 0)
		disc(ci, e, r * 0.2, Color(1, 1, 1, 0.97))
		disc(ci, e + Vector2(r * 0.04, 0), r * 0.1, Color(0.03, 0.03, 0.08))

## A little cell with a long waving tail: eat it to grow your own.
static func _tailed(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var line := PackedVector2Array()
	for j in 14:
		var f := float(j) / 13.0
		line.append(Vector2(-r * 0.7 - r * 2.0 * f, sin(t * 9.0 - f * 5.0 + sd) * r * 0.32 * f))
	_tapered(ci, line, r * 0.34, Color(col, 0.45))
	_tapered(ci, line, r * 0.2, col.lightened(0.2))
	var pts := _blob(r * 0.8, 22, t, sd)
	_shade(ci, pts, col)
	if detail:
		disc(ci, Vector2(-r * 0.1, 0), r * 0.22, col.darkened(0.5))
		disc(ci, Vector2(r * 0.2, -r * 0.3), r * 0.1, col.lightened(0.5))

## A little cell with a big eye on the front: eat it to grow your own.
static func _eyed(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool = true) -> void:
	var pts := _blob(r * 0.85, 22, t, sd)
	_shade(ci, pts, col)
	var e := Vector2(r * 0.4, 0)
	disc(ci, e, r * 0.38, Color(1, 1, 1, 0.97))
	disc(ci, e + Vector2(r * 0.07 + sin(t * 1.3 + sd) * r * 0.05, 0), r * 0.2, Color(0.03, 0.03, 0.08))
	disc(ci, e + Vector2(r * 0.02, -r * 0.1), r * 0.06, Color.WHITE)
	if detail:
		disc(ci, Vector2(-r * 0.35, r * 0.2), r * 0.16, col.darkened(0.5))

static func _scaled(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p * k)
	return out

## Voodoo skin: any creature as a glowing neon outline with two eye sockets.
static func _creature_voodoo(ci: CanvasItem, r: float, col: Color, shape: String, t: float, sd: float) -> void:
	var pts := _blob(r, 24, t, sd)
	if shape == "worm":
		var line := PackedVector2Array()
		for j in 16:
			var f := float(j) / 15.0
			line.append(Vector2(lerpf(r * 1.7, -r * 1.7, f), sin(f * 7.0 - t * 5.0 + sd) * r * 0.55))
		strip(ci, line, Color(col, 0.3), maxf(r * 0.5, 3.0), true)
		strip(ci, line, col, maxf(r * 0.1, 1.6), true)
		return
	disc(ci, Vector2.ZERO, r * 1.5, Color(col, 0.06))
	ci.draw_colored_polygon(pts, Color(col, 0.14))
	strip(ci, _closed(pts), Color(col, 0.3), maxf(r * 0.14, 4.0), true)
	strip(ci, _closed(pts), col, maxf(r * 0.045, 1.8), true)
	if shape == "spiky" or shape == "corona":
		for j in 10:
			var d := Vector2.RIGHT.rotated(TAU * float(j) / 10.0 + sd)
			ci.draw_line(d * r, d * r * 1.25, col, maxf(r * 0.04, 1.4), true)
	if r > 9.0:
		for sgn in [-1.0, 1.0]:
			var ep := Vector2(r * 0.12, sgn * r * 0.3)
			disc(ci, ep, r * 0.18, Color(0.02, 0.0, 0.05, 0.95))
			arc(ci, ep, r * 0.18, 0.0, TAU, 16, col, maxf(r * 0.04, 1.2), true)

# ---------- animals: fish, jellyfish, squid, rays, snakes, octopus, turtle; the rare starfish, seahorse, merfolk ----------
# Everything from size 3 on. Drawn from above, +x forward. `plan` = the species' `fish` body plan
# (evolution_data.gd); `lvl` = its own size, which adds parts the bigger it is: pelvic fins (5+), glowing
# dots (6+), barbels and tail streamers (7+).

static func _animal(ci: CanvasItem, r: float, col: Color, shape: String, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	match shape:
		"jelly":
			_jelly(ci, r, col, plan, t, sd, lvl, voodoo)
		"squid":
			_squid(ci, r, col, plan, t, sd, lvl, voodoo)
		"ray":
			_ray(ci, r, col, plan, t, sd, lvl, voodoo)
		"snake":
			_snake(ci, r, col, plan, t, sd, lvl, voodoo)
		"octopus":
			_octopus(ci, r, col, plan, t, sd, lvl, voodoo)
		"turtle":
			_turtle(ci, r, col, plan, t, sd, lvl, voodoo)
		"crab":
			_crab(ci, r, col, plan, t, sd, lvl, voodoo)
		"shrimp":
			_shrimp(ci, r, col, plan, t, sd, lvl, voodoo)
		"nautilus":
			_nautilus(ci, r, col, plan, t, sd, lvl, voodoo)
		"urchin":
			_urchin(ci, r, col, plan, t, sd, lvl, voodoo)
		"slug":
			_slug(ci, r, col, plan, t, sd, lvl, voodoo)
		"star":
			_star(ci, r, col, plan, t, sd, lvl, voodoo)
		"seahorse":
			_seahorse(ci, r, col, plan, t, sd, lvl, voodoo)
		"mermaid":
			_merfolk(ci, r, col, t, sd, voodoo, false)
		"poseidon":
			_merfolk(ci, r, col, t, sd, voodoo, true)
		"isopod":
			_isopod(ci, r, col, plan, t, sd, lvl, voodoo)
		"megalodon":
			_megalodon(ci, r, col, plan, t, sd, lvl, voodoo)
		"kraken":
			_kraken(ci, r, col, plan, t, sd, lvl, voodoo)
		"leviathan":
			_leviathan(ci, r, col, plan, t, sd, lvl, voodoo)
		"serpent":
			_serpent(ci, r, col, plan, t, sd, lvl, voodoo)
		"wyrm":
			_wyrm(ci, r, col, plan, t, sd, lvl, voodoo)
		"maw":
			_maw(ci, r, col, plan, t, sd, lvl, voodoo)
		"titan":
			_titan(ci, r, col, plan, t, sd, lvl, voodoo)
		"ammonite":
			_ammonite(ci, r, col, plan, t, sd, lvl, voodoo)
		"phantom":
			_phantom(ci, r, col, plan, t, sd, lvl, voodoo)
		_:
			_fish(ci, r, col, plan, t, sd, lvl, voodoo)
	_flush_rays(ci, r)

## A body part (fin, tail): shaded in the normal skin, a glowing outline in the Voodoo skin.
static func _part(ci: CanvasItem, pts: PackedVector2Array, col: Color, voodoo: bool, w: float, a: float = 0.85) -> void:
	# 2026-12-29 round 2: a thin skin (fin, tail) has rounded corners, not the sharp points of a paper cut-out,
	# and its own tint in some individuals (`_fin_hue`)
	if a < 0.93:
		pts = _rounded(pts)
		if _fin_hue != 0.0:
			col = Color.from_hsv(fposmod(col.h + _fin_hue, 1.0), col.s, col.v, col.a)
	if voodoo:
		ci.draw_colored_polygon(pts, Color(col, 0.10))
		strip(ci, _closed(pts), Color(col, 0.9), maxf(w, 1.4), true)
	else:
		ci.draw_colored_polygon(pts, Color(col.darkened(0.2), a))
		strip(ci, _closed(pts), col.lightened(0.3), maxf(w * 0.8, 1.0), true)
		if a < 0.93:                     # a thin skin (fin, tail): show its rays
			_add_rays(pts, col)

## The main body: shaded, or a neon outline in the Voodoo skin.
static func _torso(ci: CanvasItem, pts: PackedVector2Array, col: Color, voodoo: bool, r: float) -> void:
	_flush_rays(ci, r)                   # the fins drawn so far lie under the body: their rays go first
	if voodoo:
		disc(ci, Vector2.ZERO, r * 1.5, Color(col, 0.05))
		ci.draw_colored_polygon(pts, Color(col, 0.14))
		strip(ci, _closed(pts), Color(col, 0.3), maxf(r * 0.12, 4.0), true)
		strip(ci, _closed(pts), col, maxf(r * 0.045, 1.8), true)
	else:
		_shade(ci, pts, col)

static func _eye_pair(ci: CanvasItem, p: Vector2, er: float, col: Color, voodoo: bool, angry: bool) -> void:
	if voodoo:
		disc(ci, p, er, Color(0.02, 0.0, 0.05, 0.95))
		arc(ci, p, er, 0.0, TAU, 14, col, maxf(er * 0.25, 1.2), true)
		return
	disc(ci, p, er * 1.18, Color(col.darkened(0.6), 0.9))       # the socket
	disc(ci, p, er, Color(1.0, 0.93, 0.85, 0.97) if angry else Color(1, 1, 1, 0.97))
	if er > 2.4:                                                # a coloured iris once the eye is big enough to show it
		var iris := Color("ff6a2a") if angry else Color(1.0, 0.82, 0.3).lerp(col.lightened(0.3), 0.35)     # mostly gold, a little of its own colour
		disc(ci, p + Vector2(er * 0.16, 0), er * 0.76, iris)
	disc(ci, p + Vector2(er * 0.2, 0), er * 0.55, Color(0.03, 0.03, 0.08))
	disc(ci, p + Vector2(er * 0.05, -er * 0.25), er * 0.18, Color.WHITE)

static func _glow_dot(ci: CanvasItem, p: Vector2, rr: float, t: float, k: float) -> void:
	var pulse := 0.55 + 0.45 * sin(t * 3.0 + k * 2.1)
	disc(ci, p, rr * 2.4, Color(0.5, 1.0, 0.9, 0.12 * pulse))
	disc(ci, p, rr, Color(0.7, 1.0, 0.95, 0.5 + 0.5 * pulse))

## Half the height of a fish's body at `u` (0 = nose, 1 = tail root).
static func _fish_h(u: float, hh: float, round_body: bool) -> float:
	if round_body:
		return hh * pow(sin(PI * clampf(u, 0.001, 0.999)), 0.6) * (1.0 - 0.25 * u)
	return hh * sin(PI * pow(clampf(u, 0.0, 1.0), 0.62)) * (1.0 - 0.3 * u)

static func _fish(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var ln: float = r * float(plan.get("len", 1.4)) * 0.85 * _vl      # (kept near the creature's circle: that is what bites and gets eaten)
	var hh: float = r * float(plan.get("hgt", 0.55)) * _vh
	var round_body: bool = plan.get("round", false)
	var n := 16
	var pts := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n)
		var h := _fish_h(u, hh, round_body)
		var bend := sin(t * 5.0 - u * 3.5 + sd) * hh * 0.22 * u * u
		var x := ln - 2.0 * ln * u
		pts.append(Vector2(x, -h + bend))
		bot.append(Vector2(x, h + bend))
	for i in range(n - 1, 0, -1):
		pts.append(bot[i])
	var root := Vector2(-ln, sin(t * 5.0 - 3.5 + sd) * hh * 0.22)
	var wag := sin(t * 5.0 - 4.5 + sd) * hh * 0.35
	# tail
	var tail: String = plan.get("tail", "fork")
	var tl: float = r * (0.95 if tail == "fork" else 0.8)
	var ts: float = hh * (1.1 if tail == "fork" else 0.9)
	var tpts := PackedVector2Array()
	match tail:
		"fan":
			tpts = PackedVector2Array([root + Vector2(0, -hh * 0.12), root + Vector2(-tl * 0.8, -ts * 0.9 + wag), root + Vector2(-tl, wag), root + Vector2(-tl * 0.8, ts * 0.9 + wag), root + Vector2(0, hh * 0.12)])
		"lunate":       # a stiff crescent (hammerhead, tuna-like fast swimmers)
			tpts = PackedVector2Array([root + Vector2(0, -hh * 0.1), root + Vector2(-tl * 0.85, -ts * 1.35 + wag), root + Vector2(-tl * 0.3, wag * 0.4), root + Vector2(-tl * 0.85, ts * 1.35 + wag), root + Vector2(0, hh * 0.1)])
		"fluke":
			ts *= 1.7
			tpts = PackedVector2Array([root + Vector2(0, -hh * 0.15), root + Vector2(-tl * 0.5, -ts + wag), root + Vector2(-tl * 0.9, -ts * 0.7 + wag), root + Vector2(-tl * 0.55, wag * 0.3), root + Vector2(-tl * 0.9, ts * 0.7 + wag), root + Vector2(-tl * 0.5, ts + wag), root + Vector2(0, hh * 0.15)])
		_:
			tpts = PackedVector2Array([root + Vector2(0, -hh * 0.12), root + Vector2(-tl, -ts + wag), root + Vector2(-tl * 0.55, wag * 0.5), root + Vector2(-tl, ts + wag), root + Vector2(0, hh * 0.12)])
	_part(ci, tpts, col, voodoo, r * 0.04, 0.8)
	if lvl >= 7:
		for s in [-1.0, 1.0]:
			var streamer := PackedVector2Array()
			for j in 8:
				var f := float(j) / 7.0
				streamer.append(root + Vector2(-tl * (0.6 + 0.9 * f), s * ts * (0.9 - 0.3 * f) + wag + sin(t * 4.0 + f * 4.0 + s) * r * 0.1 * f))
			strip(ci, streamer, Color(col.lightened(0.2), 0.7), maxf(r * 0.025, 1.0), true)
	# side fins (seen from above) and the long spiny fans of a lionfish
	var u0 := 0.32
	var h0 := _fish_h(u0, hh, round_body)
	var x0 := ln - 2.0 * ln * u0
	# tall fins above and below, swept back (angelfish)
	if plan.get("sails", false):
		var ua := 0.4
		var ub := 0.78
		for s in [-1.0, 1.0]:
			var wv2 := sin(t * 3.0 + sd + s) * r * 0.06
			_part(ci, PackedVector2Array([Vector2(ln - 2.0 * ln * ua, s * _fish_h(ua, hh, round_body) * 0.8), Vector2(ln - 2.0 * ln * ub - r * 0.5, s * (hh + r * 0.95) + wv2), Vector2(ln - 2.0 * ln * ub, s * _fish_h(ub, hh, round_body) * 0.6)]), col.lightened(0.2), voodoo, r * 0.03, 0.8)
	# the long wings of a flying fish
	if plan.get("wings", false):
		for s in [-1.0, 1.0]:
			var wv3 := sin(t * 6.0 + sd + s) * r * 0.1
			_part(ci, PackedVector2Array([Vector2(x0 + r * 0.25, s * h0 * 0.7), Vector2(x0 - r * 0.3, s * (h0 + r * 1.25) + wv3), Vector2(x0 - r * 1.15, s * (h0 + r * 0.95) + wv3), Vector2(x0 - r * 0.6, s * h0 * 0.8)]), col.lightened(0.3), voodoo, r * 0.03, 0.6)
	if plan.get("pect", false) or plan.get("fans", false):
		var fl: float = r * (1.15 if plan.get("fans", false) else 0.8)
		for s in [-1.0, 1.0]:
			var wv := sin(t * 4.0 + sd + s) * r * 0.08
			var fin := PackedVector2Array([Vector2(x0 + r * 0.1, s * h0 * 0.8), Vector2(x0 - fl * 0.9, s * (h0 + fl * 0.8) + wv), Vector2(x0 - fl * 0.7, s * h0 * 0.9)])
			_part(ci, fin, col.lightened(0.1), voodoo, r * 0.03, 0.75)
			if plan.get("fans", false) and not voodoo:
				for q in 5:
					var qf := float(q) / 4.0
					var tip := Vector2(x0 - fl * (0.2 + 0.7 * qf), s * (h0 + fl * (0.9 - 0.3 * qf)) + wv)
					ci.draw_line(Vector2(x0 - fl * 0.1 * qf, s * h0 * 0.9), tip, Color(col.lightened(0.45), 0.9), maxf(r * 0.03, 1.0), true)
	if lvl >= 5 and not round_body:
		var u1 := 0.62
		var h1 := _fish_h(u1, hh, false)
		var x1 := ln - 2.0 * ln * u1
		for s in [-1.0, 1.0]:
			_part(ci, PackedVector2Array([Vector2(x1 + r * 0.1, s * h1 * 0.8), Vector2(x1 - r * 0.45, s * (h1 + r * 0.38)), Vector2(x1 - r * 0.4, s * h1 * 0.85)]), col, voodoo, r * 0.025, 0.7)
	# spines around the body (pufferfish, anglerfish)
	var spines: int = int(plan.get("spines", 0))
	for k in spines:
		var su := 0.14 + 0.72 * float(k) / float(maxi(spines - 1, 1))
		var sx := ln - 2.0 * ln * su
		var sh := _fish_h(su, hh, round_body)
		for s in [-1.0, 1.0]:
			var tipk := Vector2(sx - r * 0.06, s * (sh + r * 0.3))
			ci.draw_line(Vector2(sx, s * sh * 0.9), tipk, col.lightened(0.35) if not voodoo else col, maxf(r * 0.045, 1.2), true)
			disc(ci, tipk, maxf(r * 0.04, 1.2), Color(1, 1, 1, 0.8))
	# the sword
	if plan.get("sword", false):
		var sw := PackedVector2Array()
		for j in 6:
			sw.append(Vector2(ln * 0.95 + r * 1.2 * float(j) / 5.0, 0.0))
		_tapered(ci, sw, r * 0.13, col.lightened(0.35))
	# the wide head of a hammerhead, the toothed blade of a sawfish (both lie under the body)
	var hammer: bool = plan.get("hammer", false)
	if hammer:
		_part(ci, PackedVector2Array([Vector2(ln * 0.8, -hh * 1.75), Vector2(ln * 0.86, -hh * 2.05), Vector2(ln * 0.98, -hh * 1.7), Vector2(ln * 1.07, 0.0), Vector2(ln * 0.98, hh * 1.7), Vector2(ln * 0.86, hh * 2.05), Vector2(ln * 0.8, hh * 1.75), Vector2(ln * 0.9, 0.0)]), col, voodoo, r * 0.03, 0.97)
	if plan.get("saw", false):
		var s0 := ln * 0.92
		var s1 := ln + r * 1.25
		_part(ci, PackedVector2Array([Vector2(s0, -r * 0.1), Vector2(s1, -r * 0.07), Vector2(s1 + r * 0.06, 0.0), Vector2(s1, r * 0.07), Vector2(s0, r * 0.1)]), col.lightened(0.15), voodoo, r * 0.03, 0.97)
		for k in 7:
			var tx := lerpf(s0 + r * 0.12, s1 - r * 0.05, float(k) / 6.0)
			for s in [-1.0, 1.0]:
				ci.draw_line(Vector2(tx, s * r * 0.08), Vector2(tx - r * 0.03, s * r * 0.24), Color(1, 1, 1, 0.9) if not voodoo else col, maxf(r * 0.035, 1.0), true)
	_torso(ci, pts, col, voodoo, r)
	if voodoo:
		for sgn in [-1.0, 1.0]:
			_eye_pair(ci, Vector2(ln * 0.78, sgn * _fish_h(0.1, hh, round_body) * 0.7), maxf(r * 0.13, 1.6), col, true, false)
		return
	# 2026-12-29: a darker back (the middle line, seen from above) so the body reads as round, not flat
	if ln < 170.0:
		soft(ci, Vector2(-ln * 0.15, 0.0), Vector2(ln * 0.8, hh * 0.3), Color(col.darkened(0.7), 0.28))
	# markings
	var dark := Color(col.darkened(0.6), 0.5)
	# round 2: a fish whose kind has no markings wears its own (`_mark` 1..6, 0 = plain), so a shoal is a mix
	var own: int = _mark
	for key in ["stripes", "rings", "neon", "eyespot", "plates", "spots", "scars"]:
		if plan.get(key, false):
			own = 0
	if r < 7.0:
		own = 0
	match own:
		1:      # dark bars across the back
			for k in 5:
				var obu := 0.2 + 0.13 * float(k)
				var obh := _fish_h(obu, hh, round_body) * 0.9
				var obx := ln - 2.0 * ln * obu
				var obb := sin(t * 5.0 - obu * 3.5 + sd) * hh * 0.22 * obu * obu
				ci.draw_line(Vector2(obx, -obh + obb), Vector2(obx - ln * 0.05, obh * 0.1 + obb), dark, maxf(r * 0.1, 1.4), true)
				ci.draw_line(Vector2(obx, obh + obb), Vector2(obx - ln * 0.05, -obh * 0.1 + obb), dark, maxf(r * 0.1, 1.4), true)
		2, 3:   # pale or dark freckles
			var fcol := Color(1, 1, 1, 0.6) if own == 2 else Color(col.darkened(0.65), 0.6)
			for k in 11:
				var fu := 0.16 + 0.065 * float(k)
				var fy := _fish_h(fu, hh, round_body) * sin(float(k) * 2.9 + sd * 1.7) * 0.7
				disc(ci, Vector2(ln - 2.0 * ln * fu, fy + sin(t * 5.0 - fu * 3.5 + sd) * hh * 0.22 * fu * fu), r * (0.035 + 0.03 * fposmod(float(k) * 0.37 + sd, 1.0)), fcol)
		4:      # the back half in another colour
			var tcol := Color.from_hsv(fposmod(col.h + 0.12, 1.0), minf(col.s * 1.2, 1.0), col.v)
			soft(ci, Vector2(-ln * 0.5, sin(t * 5.0 - 2.6 + sd) * hh * 0.1), Vector2(ln * 0.62, hh * 0.72), Color(tcol, 0.6))
		5:      # a pale line down each flank
			for s in [-1.0, 1.0]:
				var fl2 := PackedVector2Array()
				for j in 8:
					var lu := 0.14 + 0.66 * float(j) / 7.0
					fl2.append(Vector2(ln - 2.0 * ln * lu, s * _fish_h(lu, hh, round_body) * 0.55 + sin(t * 5.0 - lu * 3.5 + sd) * hh * 0.22 * lu * lu))
				strip(ci, fl2, Color(col.lightened(0.6), 0.7), maxf(r * 0.06, 1.2), true)
		6:      # a dark mask over the eyes and a pale saddle
			soft(ci, Vector2(ln * 0.72, 0.0), Vector2(ln * 0.2, hh * 0.75), Color(col.darkened(0.75), 0.6))
			soft(ci, Vector2(ln * 0.05, 0.0), Vector2(ln * 0.22, hh * 0.8), Color(col.lightened(0.55), 0.4))
	if plan.get("stripes", false):
		for k in 4:
			var bu := 0.22 + 0.14 * float(k)
			var bh := _fish_h(bu, hh, round_body) * 0.92
			var bx := ln - 2.0 * ln * bu
			ci.draw_line(Vector2(bx, -bh), Vector2(bx, bh), dark, maxf(r * 0.08, 1.4), true)
	# three white bands with dark rims (clownfish)
	if plan.get("rings", false):
		for bu2: float in [0.2, 0.47, 0.76]:
			var rh := _fish_h(bu2, hh, round_body) * 0.94
			var rx := ln - 2.0 * ln * bu2
			var rb := sin(t * 5.0 - bu2 * 3.5 + sd) * hh * 0.22 * bu2 * bu2
			ci.draw_line(Vector2(rx, -rh + rb), Vector2(rx, rh + rb), Color(0.05, 0.05, 0.08, 0.85), maxf(r * 0.2, 2.0), true)
			ci.draw_line(Vector2(rx, -rh * 0.96 + rb), Vector2(rx, rh * 0.96 + rb), Color(1, 1, 1, 0.95), maxf(r * 0.13, 1.4), true)
	# a glowing stripe down each flank (neon tetra)
	if plan.get("neon", false):
		for s in [-1.0, 1.0]:
			var nline := PackedVector2Array()
			for j in 7:
				var nu := 0.14 + 0.62 * float(j) / 6.0
				nline.append(Vector2(ln - 2.0 * ln * nu, s * _fish_h(nu, hh, round_body) * 0.5 + sin(t * 5.0 - nu * 3.5 + sd) * hh * 0.22 * nu * nu))
			strip(ci, nline, Color(0.35, 1.0, 1.0, 0.95), maxf(r * 0.09, 1.4), true)
		soft(ci, Vector2.ZERO, Vector2(ln * 1.1, hh * 1.6), Color(0.3, 0.95, 1.0, 0.16 + 0.06 * sin(t * 3.0 + sd)))
		ci.draw_line(Vector2(-ln * 0.55, 0.0), Vector2(-ln * 0.95, 0.0), Color(1.0, 0.25, 0.2, 0.9), maxf(hh * 0.5, 1.4), true)
	# a false eye near the tail (butterflyfish): hunters strike at the wrong end
	if plan.get("eyespot", false):
		var eu := 0.74
		var ey := Vector2(ln - 2.0 * ln * eu, -_fish_h(eu, hh, round_body) * 0.35 + sin(t * 5.0 - eu * 3.5 + sd) * hh * 0.22 * eu * eu)
		disc(ci, ey, maxf(r * 0.13, 1.6), Color(1, 1, 1, 0.9))
		disc(ci, ey, maxf(r * 0.09, 1.2), Color(0.03, 0.03, 0.08))
	if plan.get("plates", false):
		for a in 7:
			var pu := 0.18 + 0.095 * float(a)
			var ph := _fish_h(pu, hh, round_body)
			var px := ln - 2.0 * ln * pu
			for b in 4:
				var py := ph * (-0.65 + 0.43 * float(b) + (0.2 if a % 2 == 0 else 0.0))
				arc(ci, Vector2(px, py), maxf(r * 0.1, 1.3), PI * 0.5, PI * 1.5, 6, Color(col.lightened(0.4), 0.7), maxf(r * 0.025, 1.0), true)
	if plan.get("spots", false):
		for k in 9:
			var spu := 0.18 + 0.08 * float(k)
			var sy := _fish_h(spu, hh, round_body) * sin(float(k) * 2.3 + sd) * 0.6
			disc(ci, Vector2(ln - 2.0 * ln * spu, sy), r * 0.06, Color(1, 1, 1, 0.75))
	if plan.get("scars", false):
		ci.draw_line(Vector2(ln * 0.1, -hh * 0.5), Vector2(-ln * 0.15, -hh * 0.1), Color(1, 1, 1, 0.45), maxf(r * 0.03, 1.0), true)
		ci.draw_line(Vector2(ln * 0.0, hh * 0.1), Vector2(-ln * 0.3, hh * 0.55), Color(1, 1, 1, 0.45), maxf(r * 0.03, 1.0), true)
	if plan.get("gills", false):
		for k in 3:
			var gx := ln - 2.0 * ln * (0.2 + 0.04 * float(k))
			for s in [-1.0, 1.0]:
				ci.draw_line(Vector2(gx, s * hh * 0.45), Vector2(gx - r * 0.1, s * hh * 0.85), dark, maxf(r * 0.035, 1.0), true)
	# a ridge down the back
	var dorsal: int = int(plan.get("dorsal", 0))
	if dorsal > 0:
		var ridge := PackedVector2Array()
		for j in 8:
			var rf := 0.2 + 0.6 * float(j) / 7.0
			ridge.append(Vector2(ln - 2.0 * ln * rf, sin(t * 5.0 - rf * 3.5 + sd) * hh * 0.22 * rf * rf))
		strip(ci, ridge, Color(col.lightened(0.35), 0.85), maxf(r * 0.07 * float(dorsal), 1.4), true)
	# glowing dots (own flag, or from size 6)
	if plan.get("glow", false) or lvl >= 6:
		for k in 5:
			var gu := 0.2 + 0.14 * float(k)
			var gy := _fish_h(gu, hh, round_body) * 0.55
			_glow_dot(ci, Vector2(ln - 2.0 * ln * gu, gy), maxf(r * 0.035, 1.0), t, float(k))
			_glow_dot(ci, Vector2(ln - 2.0 * ln * gu, -gy), maxf(r * 0.035, 1.0), t, float(k) + 0.5)
	# teeth
	if plan.get("teeth", false):
		for k in 4:
			var tu := 0.01 + 0.03 * float(k)
			for s in [-1.0, 1.0]:
				var tp := Vector2(ln - 2.0 * ln * tu, s * _fish_h(tu, hh, round_body) * 0.9)
				ci.draw_colored_polygon(PackedVector2Array([tp + Vector2(r * 0.02, 0), tp + Vector2(-r * 0.1, -s * r * 0.02), tp + Vector2(r * 0.05, -s * r * 0.13)]), Color(1, 1, 1, 0.95))
	# whiskers
	var barbels: int = int(plan.get("barbels", 0))
	if lvl >= 7 and barbels < 2:
		barbels = 2
	for k in barbels:
		var bs := -1.0 if k % 2 == 0 else 1.0
		var line := PackedVector2Array()
		for j in 8:
			var f := float(j) / 7.0
			line.append(Vector2(ln * 0.88 + r * 0.7 * f, bs * (hh * 0.35 + r * 0.22 * f) + sin(t * 4.0 + float(k) + sd) * r * 0.12 * f))
		_tapered(ci, line, maxf(r * 0.07, 1.2), Color(col.lightened(0.35), 0.85))
	# the lantern of an anglerfish
	if plan.get("lure", false):
		var stalk := PackedVector2Array()
		for j in 9:
			var f := float(j) / 8.0
			stalk.append(Vector2(ln * 0.5 + (ln * 0.5 + r * 0.95) * f, -sin(f * PI) * r * 0.45 + sin(t * 3.0 + sd) * r * 0.1 * f))
		_tapered(ci, stalk, maxf(r * 0.07, 1.4), col.lightened(0.3))
		var bulb: Vector2 = stalk[stalk.size() - 1]
		var lp := 0.6 + 0.4 * sin(t * 4.0 + sd)
		disc(ci, bulb, r * 0.45, Color(0.7, 1.0, 0.9, 0.14 * lp))
		disc(ci, bulb, r * 0.2, Color(0.8, 1.0, 0.95, 0.6 + 0.3 * lp))
		disc(ci, bulb, r * 0.1, Color.WHITE)
	# the spear of a marlin
	if plan.get("bill", false):
		_part(ci, PackedVector2Array([Vector2(ln - r * 0.1, -hh * 0.16), Vector2(ln + r * 1.05, 0.0), Vector2(ln - r * 0.1, hh * 0.16)]), col.lightened(0.15), voodoo, r * 0.03, 0.95)
	# the short beak of a dolphin
	if plan.get("beak", false):
		_part(ci, PackedVector2Array([Vector2(ln - r * 0.14, -hh * 0.24), Vector2(ln + r * 0.36, -hh * 0.07), Vector2(ln + r * 0.36, hh * 0.07), Vector2(ln - r * 0.14, hh * 0.24)]), col.lightened(0.12), voodoo, r * 0.03, 0.97)
	# eyes (a hammerhead's sit at the ends of its head)
	var er := maxf(r * (0.2 if round_body else 0.13), 1.6)
	for sgn in [-1.0, 1.0]:
		var ep0 := Vector2(ln * 0.88, sgn * hh * 1.82) if hammer else Vector2(ln * 0.78, sgn * _fish_h(0.1, hh, round_body) * 0.72)
		_eye_pair(ci, ep0, er, col, false, plan.get("teeth", false))

## A crab seen from above: wide shell, stalk eyes, two pincers that open and close, three legs a side.
static func _crab(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var leg := Color(col.lightened(0.1), 0.95)
	for s in [-1.0, 1.0]:
		for k in 3:
			var x0 := -r * 0.35 + float(k) * r * 0.32
			var sw := sin(t * 5.0 + float(k) * 1.3 + (0.0 if s < 0.0 else 1.6)) * r * 0.12
			var knee := Vector2(x0 + r * 0.05, s * r * 1.0)
			ci.draw_line(Vector2(x0, s * r * 0.55), knee, leg, maxf(r * 0.1, 1.5), true)
			ci.draw_line(knee, Vector2(x0 - r * 0.25 + sw, s * r * 1.3), leg, maxf(r * 0.07, 1.2), true)
	for s in [-1.0, 1.0]:
		var open := 0.2 + 0.12 * sin(t * 2.5 + sd + s)
		var elbow := Vector2(r * 0.75, s * r * 0.55)
		var wrist := Vector2(r * 1.15, s * r * 0.75)
		ci.draw_line(Vector2(r * 0.5, s * r * 0.4), elbow, leg, maxf(r * 0.13, 1.8), true)
		ci.draw_line(elbow, wrist, leg, maxf(r * 0.13, 1.8), true)
		for j in [-1.0, 1.0]:
			var tip := wrist + Vector2(r * 0.55, s * r * 0.08 + j * open * r * 0.9)
			_part(ci, PackedVector2Array([wrist + Vector2(0.0, -r * 0.14), tip, wrist + Vector2(0.0, r * 0.14)]), col.lightened(0.05), voodoo, r * 0.03, 0.95)
	var pts := PackedVector2Array()
	for i in 22:
		var a := TAU * float(i) / 22.0
		pts.append(Vector2(cos(a) * r * 0.95, sin(a) * r * 0.78) * (1.0 + 0.04 * sin(a * 7.0)))
	_torso(ci, pts, col, voodoo, r)
	if not voodoo:
		for q in 3:
			disc(ci, Vector2(-r * 0.3 + float(q) * r * 0.28, 0.0), r * 0.09, Color(col.lightened(0.3), 0.5))
	for s in [-1.0, 1.0]:
		ci.draw_line(Vector2(r * 0.6, s * r * 0.22), Vector2(r * 0.78, s * r * 0.34), leg, maxf(r * 0.05, 1.0), true)
		_eye_pair(ci, Vector2(r * 0.8, s * r * 0.36), maxf(r * 0.13, 1.6), col, voodoo, false)

## What the player looks like once a body plan is chosen: the real animal, no cell parts (owner 2026-10-29: "a green
## lobster with the nucleus and mitochondria still showing is not ok").
const PLAN_LOOK := {
	"marlin": {"shape": "fish", "plan": {"len": 1.75, "hgt": 0.36, "tail": "fork", "pect": true, "dorsal": 2, "bill": true}},
	"lionfish": {"shape": "fish", "plan": {"len": 1.25, "hgt": 0.62, "tail": "fan", "fans": true, "pect": true, "dorsal": 1}},
	"puffer": {"shape": "fish", "plan": {"len": 1.05, "hgt": 0.9, "tail": "fan", "round": true, "pect": true}},
	"crab": {"shape": "crab", "plan": {}},
	"squid": {"shape": "squid", "plan": {}},
	"eel": {"shape": "snake", "plan": {}},
}

static func _jelly(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.0 + sd)
	var arms: int = int(plan.get("arms", 6))
	var br := r * (0.78 + 0.07 * pulse)
	for k in arms:
		var f0 := (float(k) + 0.5) / float(arms) - 0.5
		var base := Vector2(-br * 0.5, f0 * br * 1.5)
		var line := PackedVector2Array()
		for j in 12:
			var f := float(j) / 11.0
			line.append(base + Vector2(-r * 1.9 * f, sin(t * 3.0 - f * 5.0 + float(k) * 1.3 + sd) * r * 0.26 * f + f0 * r * 0.35 * f))
		if voodoo:
			strip(ci, line, Color(col, 0.8), maxf(r * 0.04, 1.4), true)
		elif arms > 8:        # many arms (moon jelly, lion's mane, phantom jelly): a line each, 12 µs, not two polygons, 150 µs
			strip(ci, line, Color(col.lightened(0.25), 0.7), maxf(r * 0.06, 1.4))
		else:
			_tapered(ci, line, maxf(r * 0.1, 1.6), Color(col, 0.55))
			_tapered(ci, line, maxf(r * 0.05, 1.0), col.lightened(0.4))
	# the frilly arms in the middle (a comb jelly has none: plan "bare")
	for k in (0 if plan.get("bare", false) else 3):
		var fl := PackedVector2Array()
		for j in 9:
			var f := float(j) / 8.0
			fl.append(Vector2(-br * 0.2 - r * 1.0 * f, (float(k) - 1.0) * br * 0.22 + sin(t * 4.0 - f * 6.0 + float(k) * 2.0 + sd) * r * 0.2 * f))
		_tapered(ci, fl, maxf(r * 0.22, 2.0), Color(col.lightened(0.15), 0.65) if not voodoo else Color(col, 0.35))
	var pts := _blob(br, 28, t, sd, 0.03)
	if plan.get("dome", false):          # a tall bell, stretched forward (lion's mane, the deep-sea giants)
		for i in pts.size():
			pts[i] = Vector2(pts[i].x * (1.3 if pts[i].x > 0.0 else 0.9), pts[i].y)
	_torso(ci, pts, col, voodoo, r)
	if plan.get("combs", false):         # a comb jelly: rows of beating hairs that shimmer through the rainbow
		for k in 6:
			var cy := (float(k) - 2.5) / 2.5
			var row := PackedVector2Array()
			for j in 9:
				var cf := float(j) / 8.0
				var cx := lerpf(-0.75, 1.1, cf) * br
				row.append(Vector2(cx, cy * br * 0.8 * sqrt(maxf(1.0 - pow(lerpf(-0.8, 0.85, cf), 2.0), 0.0))))
			for j in 8:
				ci.draw_line(row[j], row[j + 1], Color.from_hsv(fposmod(t * 0.5 + float(j) * 0.11 + float(k) * 0.07, 1.0), 0.75 if not voodoo else 0.5, 1.0, 0.9), maxf(r * 0.05, 1.3), true)
	if plan.get("rings", false) and not voodoo:      # the four rings of a moon jelly
		for k in 4:
			var rc := Vector2.RIGHT.rotated(TAU * float(k) / 4.0 + 0.78) * br * 0.3
			arc(ci, rc, br * 0.2, 0.0, TAU, 12, Color(1.0, 0.75, 0.95, 0.8), maxf(r * 0.05, 1.2), false)
	if not voodoo:
		for k in 8:
			var a := TAU * float(k) / 8.0 + sd * 0.1
			ci.draw_line(Vector2.RIGHT.rotated(a) * br * 0.2, Vector2.RIGHT.rotated(a) * br * 0.9, Color(col.lightened(0.5), 0.45), maxf(r * 0.03, 1.0), true)
	if plan.get("glow", false) or lvl >= 6:
		for k in 8:
			_glow_dot(ci, Vector2.RIGHT.rotated(TAU * float(k) / 8.0) * br * 0.92, maxf(r * 0.035, 1.0), t, float(k))

static func _squid(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var big: bool = plan.get("big", false)
	var arms: int = int(plan.get("arms", 8))
	var longn: int = int(plan.get("long", 2))
	var ml: float = r * (1.5 if big else 1.2)
	var head := Vector2(r * 0.25, 0.0)
	# arms and the two long feeding tentacles reach forward
	for k in arms:
		var f0 := (float(k) + 0.5) / float(arms) - 0.5
		var line := PackedVector2Array()
		for j in 10:
			var f := float(j) / 9.0
			line.append(head + Vector2(r * (0.15 + 1.25 * f), f0 * r * (0.6 + 0.5 * f) + sin(t * 4.0 - f * 5.0 + float(k) * 1.4 + sd) * r * 0.2 * f))
		if voodoo:
			strip(ci, line, Color(col, 0.85), maxf(r * 0.04, 1.4), true)
		else:
			_tapered(ci, line, maxf(r * 0.12, 2.0), Color(col, 0.7))
			if plan.get("suckers", false):
				for j in range(2, 9, 2):
					disc(ci, line[j], maxf(r * 0.035, 1.0), Color(col.lightened(0.55), 0.9))
	for k in longn:
		var sg := -1.0 if k % 2 == 0 else 1.0
		var tl := PackedVector2Array()
		for j in 12:
			var f := float(j) / 11.0
			tl.append(head + Vector2(r * (0.2 + 2.1 * f), sg * r * (0.25 + 0.3 * f) + sin(t * 3.0 - f * 6.0 + float(k) * 2.0 + sd) * r * 0.28 * f))
		if voodoo:
			strip(ci, tl, col, maxf(r * 0.05, 1.6), true)
		else:
			_tapered(ci, tl, maxf(r * 0.1, 1.8), Color(col.lightened(0.15), 0.9))
		disc(ci, tl[tl.size() - 1], maxf(r * 0.1, 1.8), col.lightened(0.3) if not voodoo else col)
	# the mantle, with its fins at the back
	var pts := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 15:
		var u := float(i) / 14.0
		var h := r * (0.62 if big else 0.52) * sin(PI * pow(u, 0.55)) * (1.0 - 0.45 * u)
		var x := head.x - (ml + head.x) * u
		pts.append(Vector2(x, -h))
		low.append(Vector2(x, h))
	for i in range(13, 0, -1):
		pts.append(low[i])
	var flap := sin(t * 4.0 + sd) * r * 0.1
	for s in [-1.0, 1.0]:
		_part(ci, PackedVector2Array([Vector2(-ml * 0.45, s * r * 0.3), Vector2(-ml * 0.95, s * (r * 0.85 + flap)), Vector2(-ml * 1.02, s * r * 0.15)]), col, voodoo, r * 0.03, 0.8)
	_torso(ci, pts, col, voodoo, r)
	if not voodoo:
		ci.draw_line(Vector2(head.x, 0.0), Vector2(-ml * 0.9, 0.0), Color(col.lightened(0.4), 0.5), maxf(r * 0.06, 1.2), true)
	if plan.get("glow", false) or lvl >= 6:
		for k in 5:
			_glow_dot(ci, Vector2(-ml * (0.15 + 0.17 * float(k)), (r * 0.3) * (1.0 if k % 2 == 0 else -1.0)), maxf(r * 0.04, 1.0), t, float(k))
	for sgn in [-1.0, 1.0]:
		_eye_pair(ci, head + Vector2(-r * 0.05, sgn * r * 0.46), maxf(r * 0.2, 2.0), col, voodoo, true)

static func _ray(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var span: float = float(plan.get("span", 1.5)) * r * 0.8
	var flap := 1.0 + sin(t * 3.0 + sd) * 0.12
	# the tail first: a long whip, with a stinger on a stingray
	var tail := PackedVector2Array()
	for j in 14:
		var f := float(j) / 13.0
		tail.append(Vector2(-r * 0.95 - r * 2.3 * f, sin(t * 4.0 - f * 5.0 + sd) * r * 0.22 * f))
	if voodoo:
		strip(ci, tail, col, maxf(r * 0.05, 1.6), true)
	else:
		_tapered(ci, tail, maxf(r * 0.14, 2.0), col.darkened(0.15))
	if plan.get("sting", false):
		var tp: Vector2 = tail[tail.size() - 4]
		ci.draw_colored_polygon(PackedVector2Array([tp + Vector2(r * 0.05, -r * 0.07), tp + Vector2(-r * 0.4, 0), tp + Vector2(r * 0.05, r * 0.07)]), Color("ffd9d0"))
	var pts := PackedVector2Array([Vector2(r * 1.05, 0.0)])
	var lower := PackedVector2Array()
	for s in [-1.0, 1.0]:
		var side := PackedVector2Array([Vector2(r * 0.6, s * span * 0.55), Vector2(r * 0.1, s * span * flap), Vector2(-r * 0.5, s * span * 0.72 * flap), Vector2(-r * 0.95, s * span * 0.16)])
		if s < 0.0:
			for p in side:
				pts.append(p)
		else:
			for i in range(side.size() - 1, -1, -1):
				lower.append(side[i])
	pts.append(Vector2(-r * 1.0, 0.0))
	pts.append_array(lower)
	_torso(ci, pts, col, voodoo, r)
	if plan.get("horns", false):
		for s in [-1.0, 1.0]:
			_part(ci, PackedVector2Array([Vector2(r * 0.95, s * r * 0.12), Vector2(r * 1.5, s * r * 0.3), Vector2(r * 1.0, s * r * 0.34)]), col, voodoo, r * 0.03, 0.9)
	if not voodoo:
		ci.draw_line(Vector2(r * 0.8, 0.0), Vector2(-r * 0.9, 0.0), Color(col.lightened(0.4), 0.5), maxf(r * 0.07, 1.2), true)
		for s in [-1.0, 1.0]:
			ci.draw_line(Vector2(r * 0.4, s * span * 0.2), Vector2(r * 0.0, s * span * 0.6 * flap), Color(col.lightened(0.35), 0.4), maxf(r * 0.03, 1.0), true)
	if plan.get("glow", false) or lvl >= 6:
		for k in 6:
			_glow_dot(ci, Vector2(-r * 0.3 * float(k % 3) + r * 0.3, (r * 0.35 + float(k) * r * 0.07) * (1.0 if k % 2 == 0 else -1.0)), maxf(r * 0.035, 1.0), t, float(k))
	for sgn in [-1.0, 1.0]:
		_eye_pair(ci, Vector2(r * 0.62, sgn * r * 0.2), maxf(r * 0.11, 1.5), col, voodoo, plan.get("sting", false))

static func _snake(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var ln: float = r * float(plan.get("len", 1.7)) * 0.85
	var big: bool = plan.get("big", false)
	var w0: float = r * (0.5 if big else 0.4)
	var n := 28
	var line := PackedVector2Array()
	var wid := PackedFloat32Array()
	for j in n + 1:
		var f := float(j) / float(n)
		line.append(Vector2(ln - f * ln * 2.3, sin(f * 7.5 - t * 5.0 + sd) * r * 0.5 * (0.3 + 0.7 * f)))
		wid.append(w0 * (1.0 - 0.9 * pow(f, 1.4)) + r * 0.02)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for j in n + 1:
		var a: Vector2 = line[maxi(j - 1, 0)]
		var b: Vector2 = line[mini(j + 1, n)]
		var nrm := (b - a).normalized().orthogonal()
		left.append(line[j] + nrm * wid[j])
		right.append(line[j] - nrm * wid[j])
	# fins on the sides (a sea serpent), then the body
	if plan.get("fins", false):
		for s in [-1.0, 1.0]:
			var fj := 7
			var fp: Vector2 = line[fj]
			_part(ci, PackedVector2Array([fp + Vector2(r * 0.2, s * wid[fj]), fp + Vector2(-r * 0.5, s * (wid[fj] + r * 0.55)), fp + Vector2(-r * 0.55, s * wid[fj])]), col, voodoo, r * 0.03, 0.8)
	var pts := PackedVector2Array()
	for j in n + 1:
		pts.append(left[j])
	for j in range(n, -1, -1):
		pts.append(right[j])
	if voodoo:
		ci.draw_colored_polygon(pts, Color(col, 0.14))
		strip(ci, left, col, maxf(r * 0.045, 1.8), true)
		strip(ci, right, col, maxf(r * 0.045, 1.8), true)
	else:
		ci.draw_colored_polygon(pts, col.darkened(0.5))
		var mid := PackedVector2Array()
		for j in n + 1:
			mid.append(line[j])
		strip(ci, mid, col, maxf(w0 * 1.15, 3.0), true)
		strip(ci, mid, col.lightened(0.35), maxf(w0 * 0.3, 1.2), true)
		strip(ci, left, col.lightened(0.25), maxf(r * 0.04, 1.2), true)
		strip(ci, right, col.lightened(0.25), maxf(r * 0.04, 1.2), true)
		if plan.get("bands", false):
			for k in 9:
				var bj := 3 + k * 3
				if bj >= n:
					break
				ci.draw_line(left[bj], right[bj], Color(0.05, 0.05, 0.1, 0.75), maxf(r * 0.12, 1.6), true)
		if plan.get("spots", false):
			for k in 8:
				var sj := 3 + k * 3
				if sj >= n:
					break
				disc(ci, line[sj] + Vector2(0, sin(float(k) * 3.1) * wid[sj] * 0.4), maxf(wid[sj] * 0.3, 1.2), Color(0.12, 0.1, 0.05, 0.7))
		if plan.get("crest", false):
			for k in 10:
				var cj := 2 + k * 2
				if cj >= n:
					break
				for s in [-1.0, 1.0]:
					var cp: Vector2 = line[cj]
					ci.draw_colored_polygon(PackedVector2Array([cp + Vector2(r * 0.07, s * wid[cj] * 0.8), cp + Vector2(-r * 0.2, s * (wid[cj] + r * 0.2)), cp + Vector2(-r * 0.12, s * wid[cj] * 0.8)]), Color(col.lightened(0.3), 0.9))
	if plan.get("glow", false) or lvl >= 6:
		for k in 7:
			var gj := 3 + k * 3
			if gj >= n:
				break
			_glow_dot(ci, line[gj], maxf(r * 0.04, 1.0), t, float(k))
	# the head: wide jaws, eyes and fangs
	var hp: Vector2 = line[0]
	var head := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		head.append(hp + Vector2(cos(a) * r * 0.55, sin(a) * r * 0.4))
	_torso(ci, head, col, voodoo, r)
	if plan.get("fangs", false):
		for s in [-1.0, 1.0]:
			var fb := hp + Vector2(r * 0.5, s * r * 0.15)
			ci.draw_colored_polygon(PackedVector2Array([fb + Vector2(-r * 0.05, -s * r * 0.05), fb + Vector2(r * 0.3, 0), fb + Vector2(-r * 0.05, s * r * 0.07)]), Color(1, 1, 1, 0.95))
	if sin(t * 4.0 + sd) > 0.4 and not voodoo:
		var tg := hp + Vector2(r * 0.52, 0)
		ci.draw_line(tg, tg + Vector2(r * 0.4, 0), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
		ci.draw_line(tg + Vector2(r * 0.4, 0), tg + Vector2(r * 0.55, -r * 0.08), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
		ci.draw_line(tg + Vector2(r * 0.4, 0), tg + Vector2(r * 0.55, r * 0.08), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
	for s in [-1.0, 1.0]:
		var ep := hp + Vector2(r * 0.12, s * r * 0.27)
		if voodoo:
			_eye_pair(ci, ep, maxf(r * 0.12, 1.5), col, true, true)
		else:
			disc(ci, ep, maxf(r * 0.13, 1.6), Color("ffd84a"))
			ci.draw_line(ep + Vector2(0, -r * 0.1), ep + Vector2(0, r * 0.1), Color(0.03, 0.03, 0.06), maxf(r * 0.045, 1.2), true)

## An octopus: a round head in front, eight arms curling behind it.
static func _octopus(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var reach: float = 0.85 if plan.get("short", false) else 1.5      # (a dumbo octopus has short arms)
	if plan.get("web", false):           # skin between the arms, like a cloak or an umbrella (vampire squid, dumbo)
		var web := PackedVector2Array([Vector2(-r * 0.15, r * 0.45)])
		var open := 0.8 + 0.2 * sin(t * 1.8 + sd)
		for k in 9:
			var wa := PI + (float(k) - 4.0) * 0.3 * open
			web.append(Vector2(-r * 0.15, 0.0) + Vector2.RIGHT.rotated(wa) * r * (0.35 + reach * (0.72 if k % 2 == 0 else 0.6)))
		web.append(Vector2(-r * 0.15, -r * 0.45))
		_part(ci, web, col.darkened(0.25), voodoo, r * 0.03, 0.95)
	if plan.get("ears", false):          # two fins like ears on the head
		var flap := sin(t * 3.0 + sd) * r * 0.1
		for s: float in [-1.0, 1.0]:
			_part(ci, PackedVector2Array([Vector2(r * 0.35, s * r * 0.45), Vector2(r * 0.5, s * (r * 1.0 + flap)), Vector2(r * 0.05, s * (r * 1.05 + flap)), Vector2(-r * 0.05, s * r * 0.5)]), col.lightened(0.1), voodoo, r * 0.03, 0.85)
	for k in 8:
		var a0 := PI + (float(k) - 3.5) * 0.3
		var curl := 0.9 if k % 2 == 0 else -0.9
		var line := PackedVector2Array()
		for j in 12:
			var f := float(j) / 11.0
			var a := a0 + curl * f * f * (0.8 + 0.4 * sin(t * 2.0 + float(k) + sd))
			#line.append(Vector2(-r * 0.15, 0.0) + Vector2.RIGHT.rotated(a) * r * (0.35 + 1.5 * f))
			line.append(Vector2(-r * 0.15, 0.0) + Vector2.RIGHT.rotated(a) * r * (0.35 + reach * f))
		if voodoo:
			strip(ci, line, Color(col, 0.85), maxf(r * 0.045, 1.4), true)
		else:
			_tapered(ci, line, maxf(r * 0.24, 2.0), col.darkened(0.12))
			if plan.get("suckers", false):
				for j in range(2, 10, 2):
					disc(ci, line[j], maxf(r * 0.035, 1.0), Color(col.lightened(0.55), 0.85))
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		var bulge := 1.0 + 0.18 * maxf(cos(a), 0.0)
		pts.append(Vector2(r * 0.15, 0.0) + Vector2(cos(a) * r * 0.78 * bulge, sin(a) * r * 0.6))
	_torso(ci, pts, col, voodoo, r)
	if plan.get("spots", false) and not voodoo:
		for k in 5:
			disc(ci, Vector2(r * (0.45 - 0.2 * float(k % 3)), r * 0.3 * float(k % 2 * 2 - 1) * (0.5 + 0.2 * float(k))), maxf(r * 0.06, 1.0), Color(col.lightened(0.4), 0.6))
	if plan.get("glow", false) or lvl >= 6:
		for k in 4:
			_glow_dot(ci, Vector2(r * (0.6 - 0.3 * float(k)), r * 0.42 * (1.0 if k % 2 == 0 else -1.0)), maxf(r * 0.035, 1.0), t, float(k))
	for sgn in [-1.0, 1.0]:
		_eye_pair(ci, Vector2(r * 0.55, sgn * r * 0.3), maxf(r * 0.16, 2.0), col, voodoo, true)

## A sea turtle from above: the shell, four paddling flippers and a head.
static func _turtle(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var stroke := sin(t * 2.2 + sd)
	for s in [-1.0, 1.0]:
		var fa := 0.35 * stroke
		_part(ci, PackedVector2Array([Vector2(r * 0.35, s * r * 0.55), Vector2(r * (0.55 + 0.25 * fa), s * r * 1.35), Vector2(r * 0.05, s * r * 0.95)]), col.lightened(0.15), voodoo, r * 0.03, 0.95)
		_part(ci, PackedVector2Array([Vector2(-r * 0.55, s * r * 0.4), Vector2(-r * (0.95 - 0.15 * fa), s * r * 0.75), Vector2(-r * 0.75, s * r * 0.25)]), col.lightened(0.15), voodoo, r * 0.03, 0.95)
	var head := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		head.append(Vector2(r * 0.95, 0.0) + Vector2(cos(a) * r * 0.3, sin(a) * r * 0.22))
	_part(ci, head, col.lightened(0.15), voodoo, r * 0.03, 1.0)
	var shell := PackedVector2Array()
	for i in 22:
		var a := TAU * float(i) / 22.0
		shell.append(Vector2(cos(a) * r * 0.85, sin(a) * r * 0.68))
	_torso(ci, shell, col.darkened(0.1), voodoo, r)
	var line_col := Color(col.lightened(0.45), 0.55) if not voodoo else Color(col, 0.8)
	var plates := [Vector2(r * 0.3, 0.0), Vector2(-r * 0.25, 0.0), Vector2(0.0, r * 0.38), Vector2(0.0, -r * 0.38)]
	for p in plates:
		arc(ci, p, r * 0.22, 0.0, TAU, 6, line_col, maxf(r * 0.035, 1.0), true)
	if plan.get("big", false) or lvl >= 6:
		for k in 4:
			_glow_dot(ci, plates[k], maxf(r * 0.04, 1.0), t, float(k))
	for sgn in [-1.0, 1.0]:
		_eye_pair(ci, Vector2(r * 1.08, sgn * r * 0.11), maxf(r * 0.06, 1.2), col, voodoo, false)

## A starfish (rare): five arms, slowly turning, with little bumps along each arm.
static func _star(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var spin := t * 0.35 + sd
	var pts := PackedVector2Array()
	for i in 10:
		var a := spin + TAU * float(i) / 10.0
		var rr := r * (1.15 if i % 2 == 0 else 0.45) * (1.0 + 0.05 * sin(t * 2.0 + float(i)))
		pts.append(Vector2.RIGHT.rotated(a) * rr)
	_torso(ci, pts, col, voodoo, r)
	var dot := Color(col.lightened(0.6), 0.9) if not voodoo else col
	for k in 5:
		var a := spin + TAU * float(k) / 5.0
		for j in 3:
			disc(ci, Vector2.RIGHT.rotated(a) * r * (0.3 + 0.25 * float(j)), maxf(r * (0.08 - 0.015 * float(j)), 1.0), dot)
	disc(ci, Vector2.ZERO, maxf(r * 0.12, 1.2), col.lightened(0.5) if not voodoo else col)

## A seahorse (rare), seen from the side, nose forward: a curled tail, a crest and a fluttering back fin.
static func _seahorse(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var bob := sin(t * 2.0 + sd) * r * 0.06
	# the body: head at the top front, the belly, then the tail curling under
	var line := PackedVector2Array()
	for j in 16:
		var f := float(j) / 15.0
		var p: Vector2
		if f < 0.55:
			var u := f / 0.55
			p = Vector2(r * (0.35 - 0.25 * sin(u * PI)), r * (-0.75 + 1.35 * u))
		else:
			var u := (f - 0.55) / 0.45
			var a := PI * 0.5 + u * PI * 1.6
			var k := r * 0.3 * (1.0 - 0.5 * u)
			p = Vector2(r * 0.22 - cos(a) * k, r * 0.9 - sin(a) * k)
		line.append(p + Vector2(0.0, bob))
	var fin := PackedVector2Array([line[4] + Vector2(-r * 0.12, 0.0), line[5] + Vector2(-r * (0.45 + 0.08 * sin(t * 9.0 + sd)), 0.0), line[7] + Vector2(-r * 0.15, 0.0)])
	_part(ci, fin, col.lightened(0.2), voodoo, r * 0.03, 0.8)
	if voodoo:
		strip(ci, line, col, maxf(r * 0.08, 1.8), true)
	else:
		_tapered(ci, line, maxf(r * 0.62, 3.0), col)
		for j in range(1, 13, 2):
			ci.draw_line(line[j] + Vector2(-r * 0.12, 0.0), line[j] + Vector2(r * 0.12, 0.0), Color(col.darkened(0.3), 0.6), maxf(r * 0.025, 1.0), true)
	var head: Vector2 = line[0]
	# the long snout and the crest (a little crown)
	ci.draw_line(head, head + Vector2(r * 0.6, r * 0.12), col.darkened(0.05) if not voodoo else col, maxf(r * 0.14, 1.6), true)
	for k in 3:
		var b := head + Vector2(-r * 0.12 + r * 0.1 * float(k), -r * 0.12)
		_part(ci, PackedVector2Array([b, b + Vector2(r * 0.03, -r * 0.18), b + Vector2(r * 0.08, 0.0)]), col.lightened(0.3), voodoo, r * 0.02, 1.0)
	_eye_pair(ci, head + Vector2(r * 0.1, -r * 0.02), maxf(r * 0.1, 1.4), col, voodoo, false)

## Skin and hair colours for the merfolk, picked by each one's seed.
const SKIN := [Color("f2c7a5"), Color("d9a06e"), Color("a8704a"), Color("6e4630")]
const HAIR := [Color("2a1a12"), Color("5a3220"), Color("d8b45a"), Color("101018")]

## A mermaid, or (king = true) a little Poseidon with a crown, a white beard and a trident: both rare. Seen from
## the side, swimming head first (+x): a fish tail with a fluke behind, the upper body in front.
static func _merfolk(ci: CanvasItem, r: float, col: Color, t: float, sd: float, voodoo: bool, king: bool) -> void:
	var skin: Color = SKIN[int(absf(sd) * 7.0) % SKIN.size()]
	var hair: Color = Color("e8e8f0") if king else HAIR[int(absf(sd) * 3.0) % HAIR.size()]
	# the tail: waves behind the hips and ends in a fluke
	var tail := PackedVector2Array()
	for j in 14:
		var f := float(j) / 13.0
		tail.append(Vector2(-r * 0.1 - r * 1.25 * f, sin(t * 4.0 - f * 4.5 + sd) * r * 0.28 * f))
	var tip: Vector2 = tail[tail.size() - 1]
	var dir := (tip - tail[tail.size() - 3]).normalized()
	var nrm := dir.orthogonal()
	_part(ci, PackedVector2Array([tip - dir * r * 0.05, tip + dir * r * 0.4 + nrm * r * 0.38, tip + dir * r * 0.15, tip + dir * r * 0.4 - nrm * r * 0.38]), col.lightened(0.15), voodoo, r * 0.03, 0.95)
	if voodoo:
		strip(ci, tail, col, maxf(r * 0.08, 1.8), true)
	else:
		_tapered(ci, tail, maxf(r * 0.5, 3.0), col)
		for j in range(2, 11, 3):
			arc(ci, tail[j], r * 0.12 * (1.0 - float(j) / 14.0), -PI * 0.5, PI * 0.5, 6, Color(col.lightened(0.45), 0.55), maxf(r * 0.025, 1.0), true)
	# hair streams back over the shoulders
	var hp := Vector2(r * 0.72, 0.0)
	var flow := PackedVector2Array()
	for j in 8:
		var f := float(j) / 7.0
		flow.append(hp + Vector2(-r * (0.1 + (0.35 if king else 0.75) * f), -r * 0.12 + sin(t * 3.0 - f * 4.0 + sd) * r * 0.12 * f))
	if voodoo:
		strip(ci, flow, Color(hair, 0.9), maxf(r * 0.06, 1.4), true)
	else:
		_tapered(ci, flow, maxf(r * 0.42, 2.0), hair)
	# the upper body: a torso with a simple top in the tail colour, the arms stroking forward
	var torso := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		torso.append(Vector2(r * 0.22, 0.0) + Vector2(cos(a) * r * 0.36, sin(a) * r * 0.22))
	_part(ci, torso, skin, voodoo, r * 0.03, 1.0)
	if not king and not voodoo:
		ci.draw_line(Vector2(r * 0.32, -r * 0.2), Vector2(r * 0.32, r * 0.2), col.lightened(0.25), maxf(r * 0.16, 1.6), true)
	var stroke := sin(t * 3.0 + sd)
	var arm_col: Color = skin if not voodoo else Color(skin, 0.9)
	var sh := Vector2(r * 0.45, r * 0.12)
	var hand := sh + Vector2(r * (0.3 + 0.12 * stroke), r * (0.25 - 0.1 * stroke))
	ci.draw_line(sh, hand, arm_col, maxf(r * 0.09, 1.3), true)
	ci.draw_line(Vector2(r * 0.45, -r * 0.12), Vector2(r * (0.7 - 0.12 * stroke), -r * (0.3 - 0.1 * stroke)), arm_col, maxf(r * 0.09, 1.3), true)
	var gold := Color("ffd23f")
	if king:
		# the trident, held forward
		var a2 := hand + Vector2(r * 0.85, -r * 0.05)
		ci.draw_line(hand - Vector2(r * 0.4, 0.0), a2, gold, maxf(r * 0.06, 1.3), true)
		ci.draw_line(a2 + Vector2(0.0, -r * 0.12), a2 + Vector2(0.0, r * 0.12), gold, maxf(r * 0.045, 1.1), true)
		for k in 3:
			var off := (float(k) - 1.0) * r * 0.12
			ci.draw_line(a2 + Vector2(0.0, off), a2 + Vector2(r * 0.25, off * 1.2), gold, maxf(r * 0.045, 1.1), true)
			ci.draw_colored_polygon(PackedVector2Array([a2 + Vector2(r * 0.25, off * 1.2 - r * 0.04), a2 + Vector2(r * 0.34, off * 1.2), a2 + Vector2(r * 0.25, off * 1.2 + r * 0.04)]), gold)
	var head := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		head.append(hp + Vector2(cos(a) * r * 0.2, sin(a) * r * 0.2))
	_part(ci, head, skin, voodoo, r * 0.03, 1.0)
	if king:
		# a white beard and the golden crown
		_part(ci, PackedVector2Array([hp + Vector2(r * 0.05, r * 0.08), hp + Vector2(r * 0.22, r * 0.12), hp + Vector2(r * 0.12, r * 0.42), hp + Vector2(-r * 0.05, r * 0.2)]), hair, voodoo, r * 0.02, 1.0)
		for k in 3:
			var b := hp + Vector2(-r * 0.14 + r * 0.12 * float(k), -r * 0.18)
			ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(r * 0.05, -r * 0.16), b + Vector2(r * 0.1, 0.0)]), gold)
	disc(ci, hp + Vector2(r * 0.09, -r * 0.05), maxf(r * 0.035, 1.0), Color(0.05, 0.05, 0.1) if not voodoo else col)


# ---------- more kinds of body (2026-12-29: "more diversity in the creatures") ----------

## A shrimp, krill or (plan `claws`) a lobster / mantis shrimp, from above: a jointed body that flicks, a tail fan,
## long feelers, legs down both sides and beady eyes on stalks.
static func _shrimp(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var claws: bool = plan.get("claws", false)
	var n := 12
	var flex := sin(t * 6.0 + sd)
	var line := PackedVector2Array()
	var wid := PackedFloat32Array()
	for j in n + 1:
		var f := float(j) / float(n)
		line.append(Vector2(r * 0.85 - f * r * 1.9 * _vl, flex * r * 0.2 * f * f))
		wid.append(r * (0.38 if claws else 0.3) * _vh * (1.0 - 0.62 * pow(f, 1.5)) * (0.7 + 0.3 * sin(minf(f * 5.0, 1.0) * PI * 0.5)))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for j in n + 1:
		var a: Vector2 = line[maxi(j - 1, 0)]
		var b: Vector2 = line[mini(j + 1, n)]
		var nrm := (b - a).normalized().orthogonal()
		left.append(line[j] + nrm * wid[j])
		right.append(line[j] - nrm * wid[j])
	var limb := Color(col.lightened(0.15), 0.95) if not voodoo else col
	# legs, swimming in a wave
	for k in 5:
		var lj := 2 + k
		for s in [-1.0, 1.0]:
			var sw := sin(t * 9.0 - float(k) * 0.9 + sd) * r * 0.1
			ci.draw_line(line[lj] + Vector2(0.0, s * wid[lj] * 0.8), line[lj] + Vector2(-r * 0.14 + sw, s * (wid[lj] + r * 0.32)), limb, maxf(r * 0.045, 1.0), true)
	# feelers: two long ones sweeping out, two short
	for s in [-1.0, 1.0]:
		var feel := PackedVector2Array()
		for j in 8:
			var f := float(j) / 7.0
			feel.append(line[0] + Vector2(r * 1.5 * f, s * (r * 0.08 + r * 0.75 * f * f) + sin(t * 3.0 + f * 3.0 + s + sd) * r * 0.08 * f))
		strip(ci, feel, limb, maxf(r * 0.035, 1.0), true)
		ci.draw_line(line[0], line[0] + Vector2(r * 0.5, s * r * 0.12), limb, maxf(r * 0.035, 1.0), true)
	# the tail fan
	var tp: Vector2 = line[n]
	_part(ci, PackedVector2Array([tp + Vector2(r * 0.05, -r * 0.08), tp + Vector2(-r * 0.4, -r * 0.42), tp + Vector2(-r * 0.52, -r * 0.14), tp + Vector2(-r * 0.56, 0.0), tp + Vector2(-r * 0.52, r * 0.14), tp + Vector2(-r * 0.4, r * 0.42), tp + Vector2(r * 0.05, r * 0.08)]), col.lightened(0.1), voodoo, r * 0.03, 0.85)
	# the big claws of a lobster, the folded clubs of a mantis shrimp
	if claws:
		for s in [-1.0, 1.0]:
			var open := 0.2 + 0.14 * sin(t * 2.5 + sd + s)
			var elbow := Vector2(r * 0.85, s * r * 0.55)
			var wrist := Vector2(r * 1.25, s * r * 0.5)
			ci.draw_line(Vector2(r * 0.55, s * r * 0.2), elbow, limb, maxf(r * 0.12, 1.6), true)
			ci.draw_line(elbow, wrist, limb, maxf(r * 0.12, 1.6), true)
			for j2 in [-1.0, 1.0]:
				_part(ci, PackedVector2Array([wrist + Vector2(0.0, -r * 0.15), wrist + Vector2(r * 0.6, j2 * open * r * 0.8), wrist + Vector2(0.0, r * 0.15)]), col.lightened(0.08), voodoo, r * 0.03, 0.97)
	var pts := PackedVector2Array()
	for j in n + 1:
		pts.append(left[j])
	for j in range(n, -1, -1):
		pts.append(right[j])
	_torso(ci, pts, col, voodoo, r)
	if not voodoo:
		var seg := Color(col.darkened(0.55), 0.55)
		for j in range(3, n, 2):
			ci.draw_line(left[j], right[j], seg, maxf(r * 0.035, 1.0), true)
		if plan.get("stripe", false):         # the white back stripe of a cleaner shrimp
			ci.draw_line(line[1], line[n - 1], Color(1, 1, 1, 0.9), maxf(r * 0.09, 1.2), true)
		if plan.get("rainbow", false):        # a mantis shrimp wears every colour at once
			for j in range(2, n, 2):
				disc(ci, line[j], maxf(wid[j] * 0.45, 1.0), Color.from_hsv(fposmod(float(j) * 0.11 + sd * 0.1, 1.0), 0.8, 1.0, 0.8))
	if lvl >= 6:
		for k in 4:
			_glow_dot(ci, line[2 + k * 2], maxf(r * 0.035, 1.0), t, float(k))
	for s in [-1.0, 1.0]:
		var ep := line[0] + Vector2(r * 0.06, s * (wid[0] + r * 0.1))
		ci.draw_line(line[0] + Vector2(0.0, s * wid[0] * 0.6), ep, limb, maxf(r * 0.04, 1.0), true)
		if voodoo:
			_eye_pair(ci, ep, maxf(r * 0.08, 1.4), col, true, false)
		else:
			disc(ci, ep, maxf(r * 0.09, 1.4), Color(0.03, 0.03, 0.08))
			disc(ci, ep + Vector2(-r * 0.02, -r * 0.03), maxf(r * 0.03, 0.8), Color(1, 1, 1, 0.9))

## A nautilus: a coiled, tiger-striped shell with a hood, an eye and a bunch of short arms at the opening.
static func _nautilus(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var sc := Vector2(-r * 0.12, 0.0)
	var sr := r * 0.88
	var mouth := Vector2(r * 0.62, r * 0.12)
	var limb := Color(col.lightened(0.3), 0.95) if not voodoo else col
	for k in 9:
		var a := (float(k) - 4.0) * 0.16 + sin(t * 3.0 + float(k) * 1.3 + sd) * 0.12
		var d := Vector2.RIGHT.rotated(a)
		var midp := mouth + d * r * 0.35
		ci.draw_line(mouth, midp, limb, maxf(r * 0.07, 1.2), true)
		ci.draw_line(midp, midp + d.rotated(sin(t * 4.0 + float(k)) * 0.5) * r * 0.3, limb, maxf(r * 0.045, 1.0), true)
	var pts := PackedVector2Array()
	for i in 24:
		var a2 := TAU * float(i) / 24.0
		pts.append(sc + Vector2(cos(a2) * sr, sin(a2) * sr * 0.92))
	_torso(ci, pts, col, voodoo, r)
	# the stripes fan out from the coil, then the coil itself
	if not voodoo:
		var stripe_col := Color(Color("b8402a").lerp(col.darkened(0.5), 0.3), 0.75)
		for k in 9:
			var a3 := -2.5 + float(k) * 0.52
			var d2 := Vector2.RIGHT.rotated(a3)
			ci.draw_line(sc + d2 * sr * 0.42, sc + d2.rotated(0.22) * sr * 0.93, stripe_col, maxf(r * 0.09, 1.4), true)
	var coil := PackedVector2Array()
	for j in 26:
		var f := float(j) / 25.0
		coil.append(sc + Vector2.RIGHT.rotated(0.4 + f * TAU * 1.6) * sr * 0.9 * pow(1.0 - f, 1.25))
	strip(ci, coil, Color(col.darkened(0.6), 0.8) if not voodoo else col, maxf(r * 0.05, 1.2), true)
	# the hood over the opening, and the eye
	_part(ci, PackedVector2Array([Vector2(r * 0.35, -r * 0.45), Vector2(r * 0.78, -r * 0.2), Vector2(r * 0.72, r * 0.2), Vector2(r * 0.4, r * 0.05)]), col.darkened(0.15), voodoo, r * 0.03, 0.97)
	if plan.get("glow", false) or lvl >= 6:
		for k in 5:
			_glow_dot(ci, sc + Vector2.RIGHT.rotated(1.2 + float(k) * 0.9) * sr * 0.7, maxf(r * 0.04, 1.0), t, float(k))
	_eye_pair(ci, Vector2(r * 0.5, r * 0.3), maxf(r * 0.12, 1.5), col, voodoo, false)

## A sea urchin: a dark ball bristling with long spines that sway.
static func _urchin(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var body := r * 0.5
	var n := 22
	var spine := col.lightened(0.2) if not voodoo else col
	for i in n:
		var a := TAU * float(i) / float(n) + sd + sin(t * 1.4 + float(i) * 1.9) * 0.07
		var d := Vector2.RIGHT.rotated(a)
		var ln := r * (1.0 + 0.22 * sin(float(i) * 2.7 + sd))
		ci.draw_line(d * body * 0.8, d * ln, spine, maxf(r * 0.05, 1.2), true)
		if not voodoo:
			disc(ci, d * ln, maxf(r * 0.035, 1.0), Color(1, 1, 1, 0.75))
	_torso(ci, _blob(body, 18, t, sd, 0.02), col.darkened(0.25), voodoo, r)
	if not voodoo:
		for k in 5:
			var a2 := TAU * float(k) / 5.0 + sd
			ci.draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(a2) * body * 0.7, Color(col.lightened(0.55), 0.6), maxf(r * 0.04, 1.0), true)
		disc(ci, Vector2.ZERO, maxf(body * 0.16, 1.0), Color.from_hsv(fposmod(col.h + 0.5, 1.0), 0.7, 1.0))
	if lvl >= 6:
		for k in 5:
			_glow_dot(ci, Vector2.RIGHT.rotated(TAU * float(k) / 5.0 + sd + 0.6) * body * 0.5, maxf(r * 0.035, 1.0), t, float(k))

## A sea slug (nudibranch): a soft frilled body in loud colours, two horns in front, a plume of gills behind.
static func _slug(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var other := Color.from_hsv(fposmod(col.h + 0.42 + 0.2 * fposmod(sd, 1.0), 1.0), 0.85, 1.0)    # the clashing second colour
	var ln := r * 1.25 * _vl
	var hw := r * 0.5 * _vh
	var n := 30
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var frill := 1.0 + 0.09 * sin(a * 9.0 + t * 4.0 + sd)
		var crawl := sin(t * 3.0 - cos(a) * 3.0 + sd) * r * 0.06
		pts.append(Vector2(cos(a) * ln * (1.0 if cos(a) > 0.0 else 1.1), sin(a) * hw * frill + crawl * absf(cos(a))))
	# the gill plume, behind
	for k in 6:
		var a2 := PI + (float(k) - 2.5) * 0.3 + sin(t * 2.5 + float(k) + sd) * 0.1
		var base := Vector2(-ln * 0.55, 0.0)
		var tip := base + Vector2.RIGHT.rotated(a2) * r * 0.55
		ci.draw_line(base, tip, other if not voodoo else col, maxf(r * 0.07, 1.2), true)
		if not voodoo:
			disc(ci, tip, maxf(r * 0.06, 1.0), other.lightened(0.5))
	_torso(ci, pts, col, voodoo, r)
	if not voodoo:
		strip(ci, _closed(_scaled(pts, 0.9)), Color(other, 0.9), maxf(r * 0.06, 1.2), true)      # the bright rim of the skirt
		for k in 7:
			var f := float(k) / 6.0
			disc(ci, Vector2(lerpf(ln * 0.55, -ln * 0.6, f), sin(float(k) * 2.4 + sd) * hw * 0.35), maxf(r * (0.09 - 0.03 * absf(f - 0.5)), 1.0), Color(other.lightened(0.2), 0.9))
	# the two horns
	for s in [-1.0, 1.0]:
		var hb := Vector2(ln * 0.72, s * hw * 0.3)
		var ht := hb + Vector2(r * 0.3, s * r * 0.2 + sin(t * 3.0 + s + sd) * r * 0.05)
		ci.draw_line(hb, ht, other if not voodoo else col, maxf(r * 0.07, 1.2), true)
		disc(ci, ht, maxf(r * 0.07, 1.1), other.lightened(0.4) if not voodoo else col)
	if lvl >= 6:
		for k in 4:
			_glow_dot(ci, Vector2(ln * (0.4 - 0.3 * float(k)), 0.0), maxf(r * 0.04, 1.0), t, float(k))

# Tiny life for sizes 1-3: a trumpet cell, a glass star, a wheel animal, a water bear and a copepod.

## A stentor: a trumpet-shaped cell, the wide mouth forward and ringed with beating hairs.
static func _trumpet(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool) -> void:
	var n := 10
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for j in n + 1:
		var f := float(j) / float(n)
		var x := r * 0.8 - f * r * 2.0
		var h := r * (0.08 + 0.72 * pow(1.0 - f, 2.2))
		var sway := sin(t * 2.5 + f * 2.5 + sd) * r * 0.16 * f
		top.append(Vector2(x, -h + sway))
		bot.append(Vector2(x, h + sway))
	var pts := top.duplicate()
	for j in range(n, -1, -1):
		pts.append(bot[j])
	for k in 12:
		var a := -PI * 0.5 + PI * float(k) / 11.0
		var base := Vector2(r * 0.8, sin(a) * r * 0.78)
		ci.draw_line(base, base + Vector2.RIGHT.rotated(a * 0.6 + sin(t * 9.0 + float(k) * 1.4) * 0.5) * r * 0.26, Color(col.lightened(0.3), 0.85), maxf(r * 0.03, 1.0), true)
	_shade(ci, pts, col)
	for s in [-0.45, 0.0, 0.45]:           # the stripes that run its length
		ci.draw_line(Vector2(r * 0.7, s * r * 0.7), bot[n].lerp(top[n], 0.5), Color(col.darkened(0.5), 0.45), maxf(r * 0.03, 1.0), true)
	ci.draw_line(Vector2(r * 0.8, -r * 0.78), Vector2(r * 0.8, r * 0.78), col.lightened(0.5), maxf(r * 0.07, 1.4), true)
	if detail:
		for k in 4:                          # its nucleus is a string of beads
			disc(ci, Vector2(r * (0.45 - 0.22 * float(k)), r * 0.12 * sin(float(k) * 1.7 + sd)), r * 0.09, Color(col.darkened(0.55), 0.85))

## A radiolarian: a glass ball of lattice with long thin needles (no polygons at all: discs and lines).
static func _radio(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var spin := sd + t * 0.25
	for i in 14:
		var a := spin + TAU * float(i) / 14.0
		var d := Vector2.RIGHT.rotated(a)
		ci.draw_line(d * r * 0.3, d * r * (1.15 if i % 2 == 0 else 0.85), Color(col.lightened(0.4), 0.85), maxf(r * 0.035, 1.0), true)
	disc(ci, Vector2.ZERO, r * 0.66, Color(col.darkened(0.6), 0.9))
	disc(ci, Vector2.ZERO, r * 0.6, Color(col, 0.55))
	for ring in 2:
		var cnt := 6 + ring * 5
		for j in cnt:
			var a2 := spin * (1.0 if ring == 0 else -0.6) + TAU * float(j) / float(cnt)
			disc(ci, Vector2.RIGHT.rotated(a2) * r * (0.22 + 0.22 * float(ring)), r * 0.075, Color(col.darkened(0.7), 0.85))
	arc(ci, Vector2.ZERO, r * 0.63, 0.0, TAU, 20, col.lightened(0.5), maxf(r * 0.05, 1.2), true)
	disc(ci, Vector2.ZERO, r * 0.12, Color(1.0, 0.85, 0.5, 0.95))
	soft(ci, Vector2(r * 0.15, -r * 0.2), Vector2(r * 0.35, r * 0.25), Color(1, 1, 1, 0.3))

## A rotifer ("wheel animal"): a vase of a body, two spinning crowns of hairs in front, a foot with two toes behind.
static func _rotifer(ci: CanvasItem, r: float, col: Color, t: float, sd: float, detail: bool) -> void:
	var foot := Vector2(-r * 1.05, sin(t * 3.0 + sd) * r * 0.12)
	for s in [-1.0, 1.0]:
		ci.draw_line(Vector2(-r * 0.7, 0.0), foot, col.darkened(0.1), maxf(r * 0.16, 1.6), true)
		ci.draw_line(foot, foot + Vector2(-r * 0.3, s * r * 0.16), col.lightened(0.2), maxf(r * 0.06, 1.0), true)
	var pts := PackedVector2Array()
	for i in 22:
		var a := TAU * float(i) / 22.0
		var wide := 0.62 + 0.14 * cos(a)            # wider toward the front
		pts.append(Vector2(cos(a) * r * 0.85, sin(a) * r * wide * (1.0 + 0.03 * sin(t * 4.0 + sd))))
	_shade(ci, pts, col)
	for s in [-1.0, 1.0]:
		var wc := Vector2(r * 0.72, s * r * 0.38)
		disc(ci, wc, r * 0.22, Color(col.lightened(0.35), 0.9))
		for k in 8:
			var a2: float = t * 7.0 * s + TAU * float(k) / 8.0
			ci.draw_line(wc + Vector2.RIGHT.rotated(a2) * r * 0.2, wc + Vector2.RIGHT.rotated(a2 + 0.5) * r * 0.42, Color(col.lightened(0.5), 0.9), maxf(r * 0.03, 1.0), true)
	if detail:
		disc(ci, Vector2(r * 0.25, 0.0), r * 0.17, Color(col.darkened(0.55), 0.85))        # its grinding jaws
		disc(ci, Vector2(-r * 0.25, r * 0.08), r * 0.24, Color(col.lightened(0.3), 0.35))
	disc(ci, Vector2(r * 0.55, 0.0), maxf(r * 0.06, 1.0), Color(0.9, 0.15, 0.15))            # the red eyespot

## A water bear (tardigrade): a plump body in rolls, eight stubby clawed legs paddling (discs and lines only).
static func _bear(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var xs := [0.62, 0.28, -0.08, -0.44, -0.76]
	var rs := [0.34, 0.46, 0.5, 0.47, 0.38]
	var wob := sin(t * 3.0 + sd) * r * 0.04
	for k in 4:
		var lx: float = r * (0.38 - 0.34 * float(k))
		for s in [-1.0, 1.0]:
			var step := sin(t * 6.0 + float(k) * 1.6 + (0.0 if s < 0.0 else PI)) * r * 0.12
			var tip := Vector2(lx + step, s * r * 0.78)
			ci.draw_line(Vector2(lx, s * r * 0.3), tip, col.darkened(0.15), maxf(r * 0.16, 1.6), true)
			for c2 in [-1.0, 0.0, 1.0]:
				ci.draw_line(tip, tip + Vector2(c2 * r * 0.07, s * r * 0.12), col.lightened(0.5), maxf(r * 0.025, 1.0), true)
	for i in xs.size():
		disc(ci, Vector2(float(xs[i]) * r, wob * float(i % 2 * 2 - 1)), float(rs[i]) * r * 1.1, col.darkened(0.55))
	for i in xs.size():
		disc(ci, Vector2(float(xs[i]) * r, wob * float(i % 2 * 2 - 1)), float(rs[i]) * r * 0.95, col.darkened(0.08))
	for i in xs.size():
		disc(ci, Vector2(float(xs[i]) * r + r * 0.04, wob * float(i % 2 * 2 - 1) - float(rs[i]) * r * 0.25), float(rs[i]) * r * 0.5, Color(col.lightened(0.35), 0.8))
	disc(ci, Vector2(r * 0.9, 0.0), r * 0.13, col.darkened(0.3))                               # the snout
	for s in [-1.0, 1.0]:
		disc(ci, Vector2(r * 0.72, s * r * 0.16), maxf(r * 0.05, 1.0), Color(0.03, 0.03, 0.08))

## A copepod: a teardrop with one red eye, two very long feelers held out sideways, a forked tail; some carry eggs.
static func _copepod(ci: CanvasItem, r: float, col: Color, t: float, sd: float) -> void:
	var limb := Color(col.lightened(0.25), 0.9)
	var beat := sin(t * 5.0 + sd)
	for s in [-1.0, 1.0]:
		var feel := PackedVector2Array()
		for j in 7:
			var f := float(j) / 6.0
			feel.append(Vector2(r * 0.6 - r * 0.5 * f * f + beat * r * 0.12 * f, s * (r * 0.3 + r * 1.25 * f)))
		strip(ci, feel, limb, maxf(r * 0.05, 1.0), true)
		for j in range(1, 6, 2):
			ci.draw_line(feel[j], feel[j] + Vector2(-r * 0.16, s * r * 0.05), limb, maxf(r * 0.025, 1.0), true)
		for k in 3:
			var lx := r * (0.15 - 0.25 * float(k))
			ci.draw_line(Vector2(lx, s * r * 0.3), Vector2(lx - r * 0.2 - beat * r * 0.06, s * r * 0.62), limb, maxf(r * 0.035, 1.0), true)
		var fork := Vector2(-r * 1.0, s * r * 0.08)
		ci.draw_line(Vector2(-r * 0.75, 0.0), fork, limb, maxf(r * 0.07, 1.2), true)
		ci.draw_line(fork, fork + Vector2(-r * 0.5, s * r * 0.22), limb, maxf(r * 0.03, 1.0), true)
		ci.draw_line(fork, fork + Vector2(-r * 0.55, s * r * 0.02), limb, maxf(r * 0.03, 1.0), true)
		if fposmod(sd, 2.0) > 1.0:               # every other one carries two sacs of eggs
			disc(ci, Vector2(-r * 0.75, s * r * 0.36), r * 0.2, Color(1.0, 0.75, 0.45, 0.85))
			disc(ci, Vector2(-r * 0.72, s * r * 0.33), r * 0.08, Color(1, 1, 1, 0.6))
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		var taper := 0.52 if cos(a) > 0.0 else 0.52 * (1.0 - 0.55 * pow(absf(cos(a)), 1.5))
		pts.append(Vector2(cos(a) * r * (0.78 if cos(a) > 0.0 else 0.85), sin(a) * r * taper))
	_shade(ci, pts, col)
	for k in 3:
		var sx := -r * (0.1 + 0.2 * float(k))
		ci.draw_line(Vector2(sx, -r * 0.36), Vector2(sx, r * 0.36), Color(col.darkened(0.5), 0.4), maxf(r * 0.03, 1.0), true)
	disc(ci, Vector2(r * 0.52, 0.0), maxf(r * 0.1, 1.2), Color(0.92, 0.15, 0.12))
	disc(ci, Vector2(r * 0.5, -r * 0.03), maxf(r * 0.035, 0.8), Color(1, 1, 1, 0.8))

## A giant isopod (deep water): an armoured oval in overlapping plates, like a woodlouse the size of a cat; two long
## feelers, seven legs a side, a fan at the tail.
static func _isopod(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var limb := col.lightened(0.3) if not voodoo else col
	for s: float in [-1.0, 1.0]:
		for k in 7:
			var lx := r * (0.6 - 0.2 * float(k))
			var sw := sin(t * 6.0 + float(k) * 0.9 + s) * r * 0.08
			ci.draw_line(Vector2(lx, s * r * 0.4), Vector2(lx - r * 0.1 + sw, s * r * 0.82), limb, maxf(r * 0.05, 1.2), true)
		var feel := PackedVector2Array()
		for j in 8:
			var f := float(j) / 7.0
			feel.append(Vector2(r * (0.85 + 0.75 * f), s * r * (0.15 + 0.5 * f) + sin(t * 3.0 + f * 3.0 + s + sd) * r * 0.1 * f))
		strip(ci, feel, limb, maxf(r * 0.045, 1.2), true)
		_part(ci, PackedVector2Array([Vector2(-r * 0.8, s * r * 0.1), Vector2(-r * 1.25, s * r * 0.45), Vector2(-r * 1.3, s * r * 0.1)]), col, voodoo, r * 0.03, 0.85)
	var shell := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		shell.append(Vector2(cos(a) * r * 1.0 * (1.0 - 0.12 * maxf(-cos(a), 0.0)), sin(a) * r * 0.58))
	_torso(ci, shell, col, voodoo, r)
	var seam := Color(col.darkened(0.6), 0.75) if not voodoo else Color(col, 0.8)
	for k in 8:
		var px := r * (0.62 - 0.19 * float(k))
		var ph := r * 0.58 * sqrt(maxf(1.0 - pow(px / r, 2.0), 0.0))
		arc(ci, Vector2(px + ph * 0.55, 0.0), ph * 1.15, PI - 1.05, PI + 1.05, 9, seam, maxf(r * 0.04, 1.1), true)
	if not voodoo:
		ci.draw_line(Vector2(r * 0.7, 0.0), Vector2(-r * 0.8, 0.0), Color(col.lightened(0.45), 0.5), maxf(r * 0.05, 1.2), true)
	if lvl >= 6:
		for k in 4:
			_glow_dot(ci, Vector2(r * (0.4 - 0.3 * float(k)), r * 0.36 * (1.0 if k % 2 == 0 else -1.0)), maxf(r * 0.035, 1.0), t, float(k))
	for s: float in [-1.0, 1.0]:
		_eye_pair(ci, Vector2(r * 0.8, s * r * 0.26), maxf(r * 0.1, 1.5), col, voodoo, false)

# ---------- sea monsters (owner 2026-12-29: "give the sea monsters their own body shapes") ----------
# Megalodon, Kraken, Leviathan, Sea serpent, Sea wyrm, Abyss maw, Titan turtle, Ancient nautilus and Phantom jelly
# used to be a bigger shark / squid / snake / turtle / nautilus / jellyfish. Each has its own function now.
# They are giants on the screen: few polygons each, details as lines and discs (cheap), no big see-through patches.

## Left edge, right edge and closed outline of a body `wid[j]` wide (each side) along `line`.
static func _along(line: PackedVector2Array, wid: PackedFloat32Array) -> Array:
	var n := line.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for j in n:
		var a: Vector2 = line[maxi(j - 1, 0)]
		var b: Vector2 = line[mini(j + 1, n - 1)]
		var nrm := (b - a).normalized().orthogonal()
		left.append(line[j] + nrm * wid[j])
		right.append(line[j] - nrm * wid[j])
	var pts := left.duplicate()
	for j in range(n - 1, -1, -1):
		pts.append(right[j])
	return [left, right, pts]

## Fills a long body made by _along: dark rim, the colour down the middle, a light back line.
static func _long_fill(ci: CanvasItem, line: PackedVector2Array, sides: Array, col: Color, w0: float, r: float, voodoo: bool) -> void:
	_flush_rays(ci, r)
	var left: PackedVector2Array = sides[0]
	var right: PackedVector2Array = sides[1]
	if voodoo:
		ci.draw_colored_polygon(sides[2], Color(col, 0.14))
		strip(ci, left, col, maxf(r * 0.045, 1.8), true)
		strip(ci, right, col, maxf(r * 0.045, 1.8), true)
		return
	ci.draw_colored_polygon(sides[2], col.darkened(0.5))
	strip(ci, line, col, maxf(w0 * 1.15, 3.0), true)
	strip(ci, line, col.lightened(0.35), maxf(w0 * 0.3, 1.2), true)
	strip(ci, left, col.lightened(0.25), maxf(r * 0.04, 1.2), true)
	strip(ci, right, col.lightened(0.25), maxf(r * 0.04, 1.2), true)

## A yellow eye with a slit (the hunters among them).
static func _slit_eye(ci: CanvasItem, p: Vector2, er: float, col: Color, voodoo: bool) -> void:
	if voodoo:
		_eye_pair(ci, p, er, col, true, true)
		return
	disc(ci, p, er * 1.2, Color(0.03, 0.03, 0.06, 0.9))
	disc(ci, p, er, Color("ffd84a"))
	ci.draw_line(p + Vector2(0, -er * 0.8), p + Vector2(0, er * 0.8), Color(0.03, 0.03, 0.06), maxf(er * 0.35, 1.2), true)

## Megalodon: a shark as wide as a ship, its jaws open and ringed with teeth, battle scars down its back.
static func _megalodon(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var ln := r * 1.3
	var hh := r * 0.66
	var n := 18
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n)
		var h := hh * pow(sin(PI * pow(clampf(u, 0.001, 0.999), 0.5)), 0.75) * (1.0 - 0.38 * u)
		var bend := sin(t * 4.0 - u * 3.0 + sd) * hh * 0.2 * u * u
		var x := ln - 2.0 * ln * u
		top.append(Vector2(x, -h + bend))
		bot.append(Vector2(x, h + bend))
	var pts := top.duplicate()
	for i in range(n - 1, 0, -1):
		pts.append(bot[i])
	var root: Vector2 = top[n]
	var wag := sin(t * 4.0 - 4.0 + sd) * hh * 0.4
	_part(ci, PackedVector2Array([root + Vector2(0, -hh * 0.12), root + Vector2(-r * 0.75, -hh * 1.45 + wag), root + Vector2(-r * 0.3, wag * 0.4), root + Vector2(-r * 0.6, hh * 1.05 + wag), root + Vector2(0, hh * 0.12)]), col, voodoo, r * 0.04, 0.85)
	for s: float in [-1.0, 1.0]:
		var p0: Vector2 = top[5] if s < 0.0 else bot[5]
		var sweep := sin(t * 2.0 + sd + s) * r * 0.06
		_part(ci, PackedVector2Array([p0 + Vector2(r * 0.25, -s * hh * 0.1), p0 + Vector2(-r * 0.75, s * (r * 0.95) + sweep), p0 + Vector2(-r * 0.6, s * r * 0.15)]), col, voodoo, r * 0.035, 0.85)
		var p1: Vector2 = top[12] if s < 0.0 else bot[12]
		_part(ci, PackedVector2Array([p1 + Vector2(r * 0.1, 0), p1 + Vector2(-r * 0.35, s * r * 0.32), p1 + Vector2(-r * 0.3, 0)]), col, voodoo, r * 0.03, 0.8)
	_torso(ci, pts, col, voodoo, r)
	# the open jaws: a dark mouth across the front of the head, teeth all around it
	var jaw := PackedVector2Array()
	for i in range(3, -1, -1):
		jaw.append(top[i] * Vector2(1.0, 0.86))
	for i in range(1, 4):
		jaw.append(bot[i] * Vector2(1.0, 0.86))
	var inner := PackedVector2Array()
	for i in range(3, 0, -1):
		inner.append(bot[i] * Vector2(1.0, 0.62) - Vector2(r * 0.3, 0.0))
	for i in range(0, 4):
		inner.append(top[i] * Vector2(1.0, 0.62) - Vector2(r * 0.3, 0.0))
	var mouth := jaw.duplicate()
	mouth.append_array(inner)
	if voodoo:
		strip(ci, jaw, col, maxf(r * 0.04, 1.6), true)
	else:
		ci.draw_colored_polygon(mouth, Color(0.25, 0.03, 0.06, 0.95))
	var tooth := Color(1, 1, 1, 0.95) if not voodoo else col
	for i in jaw.size():
		var tp: Vector2 = jaw[i]
		var back := (Vector2(ln * 0.45, 0.0) - tp).normalized()
		ci.draw_line(tp, tp + back * r * 0.16, tooth, maxf(r * 0.06, 1.4), true)
		if i + 1 < jaw.size():
			var tq: Vector2 = tp.lerp(jaw[i + 1], 0.5)
			ci.draw_line(tq, tq + back * r * 0.13, tooth, maxf(r * 0.05, 1.2), true)
	if not voodoo:
		var dark := Color(col.darkened(0.65), 0.6)
		for k in 5:
			var gu := 5 + k
			for s: float in [-1.0, 1.0]:
				var g: Vector2 = top[gu] if s < 0.0 else bot[gu]
				ci.draw_line(g * Vector2(1.0, 0.92) + Vector2(r * 0.34, 0.0), g * Vector2(1.0, 0.55) + Vector2(r * 0.26, 0.0), dark, maxf(r * 0.035, 1.0), true)
		# the back fin (a ridge from above) and old scars
		ci.draw_line(Vector2(ln * 0.15, 0.0), Vector2(-ln * 0.35, 0.0), col.lightened(0.4), maxf(r * 0.07, 1.6), true)
		for k in 3:
			var sx := ln * (0.05 - 0.22 * float(k))
			ci.draw_line(Vector2(sx, -hh * (0.55 - 0.1 * float(k))), Vector2(sx - r * 0.25, -hh * 0.12), Color(1, 1, 1, 0.5), maxf(r * 0.03, 1.0), true)
		ci.draw_line(Vector2(-ln * 0.1, hh * 0.2), Vector2(-ln * 0.4, hh * 0.5), Color(1, 1, 1, 0.45), maxf(r * 0.03, 1.0), true)
	for s: float in [-1.0, 1.0]:
		var ep: Vector2 = (top[3] if s < 0.0 else bot[3]) * Vector2(1.0, 0.72) - Vector2(r * 0.34, 0.0)
		_eye_pair(ci, ep, maxf(r * 0.09, 1.6), col, voodoo, true)

## Kraken: a spiked hood behind, a great head, and a ring of thick arms that curl out in every direction, with two
## hooked clubs reaching past them.
static func _kraken(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var hub := Vector2(r * 0.3, 0.0)
	for k in 8:
		var a0 := (float(k) - 3.5) * 0.42
		var curl := (0.9 if k % 2 == 0 else -0.9) * (0.7 + 0.3 * sin(t * 1.6 + float(k) * 1.9 + sd))
		var line := PackedVector2Array()
		var p := hub
		for j in 13:
			var f := float(j) / 12.0
			line.append(p)
			p += Vector2.RIGHT.rotated(a0 + curl * f * f * 1.7 + sin(t * 2.4 + f * 4.0 + float(k)) * 0.12) * r * 0.16
		if voodoo:
			strip(ci, line, Color(col, 0.85), maxf(r * 0.05, 1.6), true)
		else:
			_tapered(ci, line, maxf(r * 0.3, 2.4), col.darkened(0.1 + 0.12 * float(k % 2)))
			for j in range(2, 12, 2):
				disc(ci, line[j], maxf(r * 0.04, 1.0), Color(col.lightened(0.6), 0.9))
	for s: float in [-1.0, 1.0]:
		var club := PackedVector2Array()
		for j in 14:
			var f := float(j) / 13.0
			club.append(hub + Vector2(r * 2.5 * f, s * r * (0.12 + 0.5 * sin(f * PI) * 0.6) + sin(t * 2.6 - f * 5.0 + s + sd) * r * 0.25 * f))
		if voodoo:
			strip(ci, club, col, maxf(r * 0.05, 1.6), true)
		else:
			_tapered(ci, club, maxf(r * 0.14, 2.0), col.lightened(0.12))
		var tip: Vector2 = club[13]
		var td := (tip - club[11]).normalized()
		_part(ci, PackedVector2Array([tip - td * r * 0.1, tip + td * r * 0.2 + td.orthogonal() * r * 0.17, tip + td * r * 0.55, tip + td * r * 0.2 - td.orthogonal() * r * 0.17]), col.lightened(0.2), voodoo, r * 0.03, 0.97)
		for q in 3:
			var hp2 := tip + td * r * (0.12 + 0.13 * float(q))
			ci.draw_line(hp2 - td.orthogonal() * r * 0.14, hp2 + td.orthogonal() * r * 0.14, Color(1, 1, 1, 0.85) if not voodoo else col, maxf(r * 0.03, 1.0), true)
	# the hood: long, pointed, with a keel and spikes along its edge, and two fins at the back
	var flap := sin(t * 3.0 + sd) * r * 0.08
	for s: float in [-1.0, 1.0]:
		_part(ci, PackedVector2Array([Vector2(-r * 0.9, s * r * 0.3), Vector2(-r * 1.35, s * (r * 0.9 + flap)), Vector2(-r * 1.75, s * r * 0.35), Vector2(-r * 1.6, s * r * 0.08)]), col, voodoo, r * 0.03, 0.8)
	var hood := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		var h := r * 0.62 * pow(sin(PI * pow(clampf(u, 0.001, 0.999), 0.55)), 0.8) * (1.0 - 0.55 * u)
		hood.append(Vector2(r * 0.35 - r * 2.1 * u, -h))
		low.append(Vector2(r * 0.35 - r * 2.1 * u, h))
	var spike := col.lightened(0.45) if not voodoo else col
	for i in range(3, 12, 2):
		for s: float in [-1.0, 1.0]:
			var e: Vector2 = hood[i] if s < 0.0 else low[i]
			ci.draw_line(e, e + Vector2(-r * 0.16, s * r * 0.24), spike, maxf(r * 0.06, 1.4), true)
	for i in range(11, 0, -1):
		hood.append(low[i])
	_torso(ci, hood, col, voodoo, r)
	if not voodoo:
		ci.draw_line(Vector2(-r * 0.1, 0.0), Vector2(-r * 1.6, 0.0), Color(col.lightened(0.4), 0.6), maxf(r * 0.07, 1.4), true)
		for k in 6:
			disc(ci, Vector2(-r * (0.3 + 0.22 * float(k)), r * 0.2 * (1.0 if k % 2 == 0 else -1.0)), maxf(r * 0.06, 1.2), Color(col.darkened(0.5), 0.55))
	# the head between hood and arms, and the eyes
	var head := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		head.append(Vector2(r * 0.32, 0.0) + Vector2(cos(a) * r * 0.42, sin(a) * r * 0.58))
	_part(ci, head, col.lightened(0.08), voodoo, r * 0.035, 1.0)
	if plan.get("glow", false) or lvl >= 6:
		for k in 5:
			_glow_dot(ci, Vector2(-r * (0.2 + 0.3 * float(k)), 0.0), maxf(r * 0.04, 1.0), t, float(k))
	for s: float in [-1.0, 1.0]:
		_slit_eye(ci, Vector2(r * 0.36, s * r * 0.4), maxf(r * 0.16, 2.0), col, voodoo)

## Leviathan: an armoured sea dragon. A long plated body with spines down both flanks, two pairs of paddles, a
## fluke, and a long toothed snout with swept-back horns.
static func _leviathan(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var n := 24
	var ln := r * 1.45
	var w0 := r * 0.5
	var line := PackedVector2Array()
	var wid := PackedFloat32Array()
	for j in n + 1:
		var f := float(j) / float(n)
		line.append(Vector2(ln * 0.7 - f * ln * 2.2, sin(f * 5.0 - t * 3.2 + sd) * r * 0.32 * (0.15 + 0.85 * f)))
		wid.append(w0 * (0.75 + 0.35 * sin(f * PI)) * (1.0 - 0.8 * pow(f, 1.6)) + r * 0.03)
	var sides := _along(line, wid)
	var left: PackedVector2Array = sides[0]
	var right: PackedVector2Array = sides[1]
	var tail: Vector2 = line[n]
	var td := (line[n] - line[n - 2]).normalized()
	_part(ci, PackedVector2Array([tail - td * r * 0.1, tail + td * r * 0.3 + td.orthogonal() * r * 0.6, tail + td * r * 0.2, tail + td * r * 0.3 - td.orthogonal() * r * 0.6]), col, voodoo, r * 0.035, 0.85)
	for pair in [[4, 0.95], [13, 0.7]]:
		var fj: int = pair[0]
		var fl: float = r * float(pair[1])
		var stroke := sin(t * 2.4 + float(fj) + sd) * 0.3
		for s: float in [-1.0, 1.0]:
			var e: Vector2 = left[fj] if s < 0.0 else right[fj]
			var out := (e - line[fj]).normalized()
			var back := (line[fj + 1] - line[fj]).normalized()
			_part(ci, PackedVector2Array([e - back * r * 0.2, e + out * fl * 0.55 - back * r * 0.1, e + out * fl + back * fl * (0.5 + stroke), e + out * fl * 0.3 + back * fl * 0.55, e + back * r * 0.25]), col.lightened(0.1), voodoo, r * 0.035, 0.9)
	# spines along both flanks, drawn before the body so only their tips show
	var spine := col.lightened(0.5) if not voodoo else col
	for j in range(2, n - 2, 2):
		var back2 := (line[j + 1] - line[j]).normalized()
		for s: float in [-1.0, 1.0]:
			var e2: Vector2 = left[j] if s < 0.0 else right[j]
			var out2 := (e2 - line[j]).normalized()
			ci.draw_line(e2 - out2 * r * 0.05, e2 + out2 * r * 0.2 + back2 * r * 0.2, spine, maxf(r * 0.07, 1.4), true)
	_long_fill(ci, line, sides, col, w0, r, voodoo)
	if not voodoo:
		# armour: a dark seam between the plates, a pale boss in the middle of each
		for j in range(2, n - 1, 2):
			ci.draw_line(left[j].lerp(line[j], 0.12), right[j].lerp(line[j], 0.12), Color(col.darkened(0.7), 0.7), maxf(r * 0.045, 1.2), true)
			disc(ci, line[j + 1], maxf(wid[j + 1] * 0.3, 1.2), col.lightened(0.45))
			disc(ci, line[j + 1], maxf(wid[j + 1] * 0.14, 0.8), col.darkened(0.3))
	# the head
	var hp: Vector2 = line[0]
	for s: float in [-1.0, 1.0]:
		_part(ci, PackedVector2Array([hp + Vector2(-r * 0.1, s * r * 0.3), hp + Vector2(-r * 0.95, s * r * 0.75), hp + Vector2(-r * 0.3, s * r * 0.4)]), col.lightened(0.4), voodoo, r * 0.03, 0.97)
	var head := PackedVector2Array([hp + Vector2(-r * 0.4, -r * 0.46), hp + Vector2(r * 0.2, -r * 0.42), hp + Vector2(r * 0.95, -r * 0.17), hp + Vector2(r * 1.08, 0.0), hp + Vector2(r * 0.95, r * 0.17), hp + Vector2(r * 0.2, r * 0.42), hp + Vector2(-r * 0.4, r * 0.46), hp + Vector2(-r * 0.55, 0.0)])
	_torso(ci, head, col, voodoo, r)
	var tooth := Color(1, 1, 1, 0.95) if not voodoo else col
	for k in 6:
		var f2 := float(k) / 5.0
		for s: float in [-1.0, 1.0]:
			var tp := hp + Vector2(lerpf(r * 0.3, r * 0.98, f2), s * lerpf(r * 0.4, r * 0.15, f2))
			ci.draw_line(tp, tp + Vector2(r * 0.03, s * r * 0.13), tooth, maxf(r * 0.045, 1.2), true)
	if not voodoo:
		ci.draw_line(hp + Vector2(-r * 0.3, 0.0), hp + Vector2(r * 0.85, 0.0), Color(col.lightened(0.4), 0.6), maxf(r * 0.05, 1.2), true)
		for s: float in [-1.0, 1.0]:
			disc(ci, hp + Vector2(r * 0.88, s * r * 0.07), maxf(r * 0.03, 1.0), Color(0.03, 0.03, 0.06, 0.9))
	if plan.get("glow", false) or lvl >= 6:
		for k in 6:
			_glow_dot(ci, line[3 + k * 3].lerp(left[3 + k * 3], 0.6), maxf(r * 0.035, 1.0), t, float(k))
	for s: float in [-1.0, 1.0]:
		_slit_eye(ci, hp + Vector2(r * 0.18, s * r * 0.3), maxf(r * 0.1, 1.6), col, voodoo)

## Sea serpent: thin and endless, thrown into great loops, a frilled fin down each side, a cobra's hood behind
## the head.
static func _serpent(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var n := 34
	var ln := r * 1.5
	var w0 := r * 0.24
	var line := PackedVector2Array()
	var wid := PackedFloat32Array()
	var fin := PackedFloat32Array()
	for j in n + 1:
		var f := float(j) / float(n)
		line.append(Vector2(ln * 0.8 - f * ln * 2.5, sin(f * 9.5 - t * 4.2 + sd) * r * 0.78 * minf(f * 3.0, 1.0) * (1.0 - 0.25 * f)))
		wid.append(w0 * (1.0 - 0.85 * pow(f, 1.8)) + r * 0.02)
		fin.append(wid[j] + r * (0.16 + 0.07 * sin(float(j) * 1.9 + t * 3.0)) * sin(minf(f * 1.15, 1.0) * PI))
	var sides := _along(line, wid)
	var frill := _along(line, fin)
	if voodoo:
		strip(ci, frill[0], Color(col, 0.5), maxf(r * 0.03, 1.2), true)
		strip(ci, frill[1], Color(col, 0.5), maxf(r * 0.03, 1.2), true)
	else:
		# (no filled polygon: the loops fold the frill over itself and Godot cannot fill that; ribs and an edge line)
		var fcol := Color.from_hsv(fposmod(col.h + 0.08, 1.0), col.s, minf(col.v * 1.25, 1.0))
		strip(ci, frill[0], Color(fcol, 0.8), maxf(r * 0.035, 1.2))
		strip(ci, frill[1], Color(fcol, 0.8), maxf(r * 0.035, 1.2))
		var ribs := PackedVector2Array()
		for j in range(1, n, 1):
			ribs.append(sides[0][j])
			ribs.append(frill[0][j])
			ribs.append(sides[1][j])
			ribs.append(frill[1][j])
		ci.draw_multiline(ribs, Color(fcol, 0.6), maxf(r * 0.03, 1.0))
	_long_fill(ci, line, sides, col, w0, r, voodoo)
	if not voodoo:
		for j in range(3, n - 2, 3):       # diamonds down the back
			var d := (line[j + 1] - line[j - 1]).normalized()
			var o := d.orthogonal() * wid[j] * 0.75
			ci.draw_line(line[j] - d * r * 0.1, line[j] + o, Color(col.darkened(0.7), 0.7), maxf(r * 0.04, 1.2), true)
			ci.draw_line(line[j] + o, line[j] + d * r * 0.1, Color(col.darkened(0.7), 0.7), maxf(r * 0.04, 1.2), true)
			ci.draw_line(line[j] + d * r * 0.1, line[j] - o, Color(col.darkened(0.7), 0.7), maxf(r * 0.04, 1.2), true)
			ci.draw_line(line[j] - o, line[j] - d * r * 0.1, Color(col.darkened(0.7), 0.7), maxf(r * 0.04, 1.2), true)
	if plan.get("glow", false) or lvl >= 6:
		for k in 8:
			_glow_dot(ci, line[4 + k * 3], maxf(r * 0.035, 1.0), t, float(k))
	# the hood, with its two false eyes, and the narrow head
	var hp: Vector2 = line[0]
	var spread := 0.85 + 0.15 * sin(t * 2.0 + sd)
	var hood := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		hood.append(hp + Vector2(-r * 0.22, 0.0) + Vector2(cos(a) * r * 0.5, sin(a) * r * 0.62 * spread * (1.0 - 0.3 * cos(a))))
	_part(ci, hood, col.darkened(0.1), voodoo, r * 0.035, 0.97)
	if not voodoo:
		for s: float in [-1.0, 1.0]:
			arc(ci, hp + Vector2(-r * 0.3, s * r * 0.32 * spread), r * 0.12, 0.0, TAU, 10, col.lightened(0.6), maxf(r * 0.04, 1.2), true)
			disc(ci, hp + Vector2(-r * 0.3, s * r * 0.32 * spread), maxf(r * 0.05, 1.0), col.darkened(0.6))
	var head := PackedVector2Array()
	for k in 14:
		var a2 := TAU * float(k) / 14.0
		head.append(hp + Vector2(r * 0.15, 0.0) + Vector2(cos(a2) * r * 0.46, sin(a2) * r * 0.24 * (1.0 - 0.25 * cos(a2))))
	_torso(ci, head, col, voodoo, r)
	for s: float in [-1.0, 1.0]:
		ci.draw_line(hp + Vector2(r * 0.52, s * r * 0.1), hp + Vector2(r * 0.78, s * r * 0.07), Color(1, 1, 1, 0.95) if not voodoo else col, maxf(r * 0.045, 1.2), true)
	if sin(t * 4.0 + sd) > 0.2 and not voodoo:
		var tg := hp + Vector2(r * 0.6, 0.0)
		ci.draw_line(tg, tg + Vector2(r * 0.45, 0), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
		ci.draw_line(tg + Vector2(r * 0.45, 0), tg + Vector2(r * 0.62, -r * 0.1), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
		ci.draw_line(tg + Vector2(r * 0.45, 0), tg + Vector2(r * 0.62, r * 0.1), Color("ff5a6a"), maxf(r * 0.03, 1.0), true)
	for s: float in [-1.0, 1.0]:
		_slit_eye(ci, hp + Vector2(r * 0.28, s * r * 0.17), maxf(r * 0.075, 1.4), col, voodoo)

## Sea wyrm: the gentle one. A dragon's body with two pairs of wide wing-fins that beat like a ray's, a leaf on
## the tail, antlers, long whiskers and feathery gills.
static func _wyrm(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var n := 22
	var ln := r * 1.3
	var w0 := r * 0.36
	var line := PackedVector2Array()
	var wid := PackedFloat32Array()
	for j in n + 1:
		var f := float(j) / float(n)
		line.append(Vector2(ln * 0.75 - f * ln * 2.2, sin(f * 4.6 - t * 3.0 + sd) * r * 0.3 * f))
		wid.append(w0 * (0.6 + 0.55 * sin(minf(f * 2.2, 1.0) * PI * 0.5) * (1.0 - f)) * (1.0 - 0.6 * f) + r * 0.02)
	var sides := _along(line, wid)
	var left: PackedVector2Array = sides[0]
	var right: PackedVector2Array = sides[1]
	var tail: Vector2 = line[n]
	var td := (line[n] - line[n - 2]).normalized()
	_part(ci, PackedVector2Array([tail - td * r * 0.15, tail + td * r * 0.25 + td.orthogonal() * r * 0.3, tail + td * r * 0.8, tail + td * r * 0.25 - td.orthogonal() * r * 0.3]), col.lightened(0.15), voodoo, r * 0.03, 0.85)
	var wing_col := Color.from_hsv(fposmod(col.h - 0.08, 1.0), col.s * 0.85, minf(col.v * 1.2, 1.0))
	for pair in [[4, 1.25], [11, 0.75]]:
		var fj: int = pair[0]
		var fl: float = r * float(pair[1])
		var beat := sin(t * 2.6 + float(fj) * 0.4 + sd) * 0.22
		for s: float in [-1.0, 1.0]:
			var e: Vector2 = left[fj] if s < 0.0 else right[fj]
			var out := (e - line[fj]).normalized()
			var back := (line[fj + 1] - line[fj]).normalized()
			_part(ci, PackedVector2Array([e - back * r * 0.3, e + out * fl * (0.8 + beat) - back * r * 0.05, e + out * fl * (1.0 + beat) + back * fl * 0.35, e + out * fl * 0.6 + back * fl * 0.4, e + out * fl * 0.45 + back * fl * 0.7, e + out * fl * 0.2 + back * fl * 0.5, e + back * r * 0.4]), wing_col, voodoo, r * 0.03, 0.8)
	_long_fill(ci, line, sides, col, w0, r, voodoo)
	if not voodoo:
		for j in range(2, n - 1, 2):
			disc(ci, line[j], maxf(wid[j] * 0.22, 1.0), Color(col.lightened(0.6), 0.85))
	if plan.get("glow", false) or lvl >= 6:
		for k in 6:
			_glow_dot(ci, line[3 + k * 3].lerp(right[3 + k * 3], 0.6), maxf(r * 0.035, 1.0), t, float(k))
	# the head: whiskers, feathery gills and antlers first, then the skull over them
	var hp: Vector2 = line[0]
	var soft_col := col.lightened(0.45) if not voodoo else col
	for s: float in [-1.0, 1.0]:
		var wh := PackedVector2Array()
		for j in 10:
			var f2 := float(j) / 9.0
			wh.append(hp + Vector2(r * 0.4 - r * 1.3 * f2 * f2 + r * 0.35 * sin(f2 * PI), s * r * (0.2 + 0.75 * f2) + sin(t * 3.0 - f2 * 4.0 + s + sd) * r * 0.12 * f2))
		strip(ci, wh, soft_col, maxf(r * 0.04, 1.2), true)
		for k in 3:
			var g0 := hp + Vector2(-r * (0.25 + 0.1 * float(k)), s * r * 0.3)
			ci.draw_line(g0, g0 + Vector2(-r * 0.22, s * r * (0.3 - 0.06 * float(k)) + sin(t * 3.0 + float(k)) * r * 0.04), Color("ff8fb0") if not voodoo else col, maxf(r * 0.045, 1.2), true)
		var a0 := hp + Vector2(-r * 0.05, s * r * 0.16)
		var a1 := a0 + Vector2(-r * 0.4, s * r * 0.3)
		ci.draw_line(a0, a1, soft_col, maxf(r * 0.055, 1.3), true)
		ci.draw_line(a1, a1 + Vector2(-r * 0.32, s * r * 0.05), soft_col, maxf(r * 0.045, 1.2), true)
		ci.draw_line(a1, a1 + Vector2(-r * 0.12, s * r * 0.28), soft_col, maxf(r * 0.045, 1.2), true)
		ci.draw_line(a0.lerp(a1, 0.5), a0.lerp(a1, 0.5) + Vector2(r * 0.02, s * r * 0.2), soft_col, maxf(r * 0.04, 1.0), true)
	var head := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		head.append(hp + Vector2(r * 0.12, 0.0) + Vector2(cos(a) * r * 0.5 * (1.0 + 0.2 * maxf(cos(a), 0.0)), sin(a) * r * 0.36 * (1.0 - 0.25 * maxf(cos(a), 0.0))))
	_torso(ci, head, col, voodoo, r)
	for s: float in [-1.0, 1.0]:
		_eye_pair(ci, hp + Vector2(r * 0.22, s * r * 0.24), maxf(r * 0.12, 1.6), col, voodoo, false)

## Abyss maw: almost all mouth. A round gaping jaw ringed with teeth, a red throat that pulses, two tiny eyes
## on the rim, and a thin whip of a tail with a light at its tip.
static func _maw(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var gape := 0.9 + 0.1 * sin(t * 2.2 + sd)
	var whip := PackedVector2Array()
	for j in 16:
		var f := float(j) / 15.0
		whip.append(Vector2(-r * 0.6 - r * 2.0 * f, sin(f * 6.5 - t * 4.0 + sd) * r * 0.3 * f))
	if voodoo:
		strip(ci, whip, col, maxf(r * 0.05, 1.6), true)
	else:
		_tapered(ci, whip, maxf(r * 0.42, 2.4), col.darkened(0.15))
	var bulb: Vector2 = whip[15]
	var lp := 0.6 + 0.4 * sin(t * 4.0 + sd)
	disc(ci, bulb, r * 0.3, Color(0.7, 1.0, 0.9, 0.14 * lp))
	disc(ci, bulb, r * 0.13, Color(0.8, 1.0, 0.95, 0.6 + 0.3 * lp))
	disc(ci, bulb, r * 0.06, Color.WHITE)
	for s: float in [-1.0, 1.0]:
		var wv := sin(t * 3.0 + sd + s) * r * 0.06
		_part(ci, PackedVector2Array([Vector2(-r * 0.25, s * r * 0.8), Vector2(-r * 0.9, s * (r * 1.25) + wv), Vector2(-r * 0.75, s * r * 0.55)]), col, voodoo, r * 0.03, 0.8)
	var body := PackedVector2Array()
	for k in 26:
		var a := TAU * float(k) / 26.0
		body.append(Vector2(r * 0.1, 0.0) + Vector2(cos(a) * r * (0.92 + 0.1 * maxf(-cos(a), 0.0)), sin(a) * r * 0.95))
	_torso(ci, body, col, voodoo, r)
	var mc := Vector2(r * 0.26, 0.0)
	var mr := r * 0.7 * gape
	if voodoo:
		arc(ci, mc, mr, 0.0, TAU, 26, col, maxf(r * 0.045, 1.6), true)
	else:
		disc(ci, mc, mr * 1.07, col.lightened(0.3))          # the lip
		disc(ci, mc, mr, Color(0.1, 0.02, 0.08))
		disc(ci, mc - Vector2(r * 0.1, 0.0), mr * 0.62, Color(0.45, 0.05, 0.12, 0.9))
		disc(ci, mc - Vector2(r * 0.16, 0.0), mr * (0.3 + 0.06 * sin(t * 4.4 + sd)), Color(0.9, 0.2, 0.2, 0.85))
	var tooth := Color(1, 1, 1, 0.95) if not voodoo else col
	for k in 18:
		var a2 := TAU * (float(k) + 0.5) / 18.0
		var d := Vector2(cos(a2), sin(a2))
		var tl := r * (0.26 if k % 2 == 0 else 0.16)
		ci.draw_line(mc + d * mr, mc + d * (mr - tl), tooth, maxf(r * (0.07 if k % 2 == 0 else 0.05), 1.4), true)
	if plan.get("glow", false) or lvl >= 6:
		for k in 6:
			_glow_dot(ci, Vector2(r * 0.1, 0.0) + Vector2.RIGHT.rotated(PI * 0.55 + float(k) * 0.36) * r * 0.86, maxf(r * 0.035, 1.0), t, float(k))
	for s: float in [-1.0, 1.0]:
		_slit_eye(ci, Vector2(r * 0.72, s * r * 0.72), maxf(r * 0.07, 1.4), col, voodoo)

## Titan turtle: a shell like a spiked shield, ringed with horns, a boss on every plate; a beaked, horned head,
## huge front flippers and a club at the end of its tail.
static func _titan(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var stroke := sin(t * 1.8 + sd) * 0.3
	var limb := col.lightened(0.15)
	var tailp := PackedVector2Array()
	for j in 8:
		var f := float(j) / 7.0
		tailp.append(Vector2(-r * 0.8 - r * 0.75 * f, sin(t * 2.0 + f * 3.0 + sd) * r * 0.14 * f))
	if voodoo:
		strip(ci, tailp, col, maxf(r * 0.05, 1.6), true)
	else:
		_tapered(ci, tailp, maxf(r * 0.3, 2.0), limb.darkened(0.1))
	var club: Vector2 = tailp[7]
	var horn := col.lightened(0.55) if not voodoo else col
	for k in 6:
		var ca := TAU * float(k) / 6.0
		ci.draw_line(club, club + Vector2(cos(ca), sin(ca)) * r * 0.26, horn, maxf(r * 0.06, 1.4), true)
	disc(ci, club, maxf(r * 0.16, 1.6), limb.darkened(0.2) if not voodoo else Color(col, 0.4))
	for s: float in [-1.0, 1.0]:
		_part(ci, PackedVector2Array([Vector2(r * 0.5, s * r * 0.5), Vector2(r * 0.95, s * r * 0.95), Vector2(r * (0.75 + 0.3 * stroke), s * r * 1.6), Vector2(r * (0.2 + 0.3 * stroke), s * r * 1.45), Vector2(r * 0.1, s * r * 0.75)]), limb, voodoo, r * 0.035, 0.95)
		_part(ci, PackedVector2Array([Vector2(-r * 0.45, s * r * 0.5), Vector2(-r * (0.75 - 0.15 * stroke), s * r * 1.0), Vector2(-r * (1.1 - 0.15 * stroke), s * r * 0.85), Vector2(-r * 0.8, s * r * 0.35)]), limb, voodoo, r * 0.03, 0.95)
	# head: a wedge with a hooked beak and two horns
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(r * 0.95, s * r * 0.2), Vector2(r * 0.72, s * r * 0.5), horn, maxf(r * 0.07, 1.4), true)
	_part(ci, PackedVector2Array([Vector2(r * 0.7, -r * 0.26), Vector2(r * 1.2, -r * 0.2), Vector2(r * 1.48, 0.0), Vector2(r * 1.2, r * 0.2), Vector2(r * 0.7, r * 0.26)]), limb, voodoo, r * 0.03, 1.0)
	if not voodoo:
		ci.draw_line(Vector2(r * 1.3, -r * 0.1), Vector2(r * 1.46, 0.0), Color(0.95, 0.85, 0.5), maxf(r * 0.05, 1.2), true)
		ci.draw_line(Vector2(r * 1.3, r * 0.1), Vector2(r * 1.46, 0.0), Color(0.95, 0.85, 0.5), maxf(r * 0.05, 1.2), true)
	# horns all around the shell's rim (their roots hide under it), then the shell
	var rim := 14
	var shell := PackedVector2Array()
	for i in rim:
		var a := TAU * (float(i) + 0.5) / float(rim)
		var e := Vector2(cos(a) * r * 0.92, sin(a) * r * 0.76)
		ci.draw_line(e * 0.9, e * 1.24, horn, maxf(r * 0.09, 1.6), true)
	for i in rim * 2:
		var a2 := TAU * float(i) / float(rim * 2)
		var k := 1.0 if i % 2 == 0 else 0.95
		shell.append(Vector2(cos(a2) * r * 0.92 * k, sin(a2) * r * 0.76 * k))
	_torso(ci, shell, col.darkened(0.12), voodoo, r)
	var seam := Color(col.lightened(0.45), 0.6) if not voodoo else Color(col, 0.8)
	var plates: Array = [Vector2(r * 0.42, 0.0), Vector2(0.0, 0.0), Vector2(-r * 0.42, 0.0), Vector2(r * 0.22, r * 0.4), Vector2(-r * 0.22, r * 0.4), Vector2(r * 0.22, -r * 0.4), Vector2(-r * 0.22, -r * 0.4)]
	for k2 in plates.size():
		var pc: Vector2 = plates[k2]
		arc(ci, pc, r * 0.23, 0.0, TAU, 7, seam, maxf(r * 0.035, 1.0), true)
		if not voodoo:
			disc(ci, pc, maxf(r * 0.1, 1.4), col.lightened(0.4))        # a boss: a spike seen from above
			disc(ci, pc + Vector2(-r * 0.015, -r * 0.02), maxf(r * 0.045, 0.8), Color(1, 1, 1, 0.8))
	if not voodoo:
		for k in 5:      # moss and barnacles
			disc(ci, Vector2(cos(float(k) * 2.4 + sd) * r * 0.62, sin(float(k) * 2.4 + sd) * r * 0.5), maxf(r * 0.06, 1.0), Color(0.45, 0.7, 0.4, 0.55))
	if plan.get("big", false) or lvl >= 6:
		for k in 4:
			_glow_dot(ci, Vector2.RIGHT.rotated(0.8 + float(k) * TAU / 4.0) * r * 0.6 * Vector2(1.0, 0.8), maxf(r * 0.04, 1.0), t, float(k))
	for s: float in [-1.0, 1.0]:
		_eye_pair(ci, Vector2(r * 1.12, s * r * 0.15), maxf(r * 0.07, 1.4), col, voodoo, false)

## Ancient nautilus (an ammonite): a great ribbed coil with spines along its back, a bundle of long arms.
static func _ammonite(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var sc := Vector2(-r * 0.15, 0.0)
	var sr := r * 0.95
	var mouth := Vector2(r * 0.6, r * 0.2)
	var limb := Color(col.lightened(0.3), 0.95) if not voodoo else col
	for k in 10:
		var arm := PackedVector2Array()
		var a0 := (float(k) - 4.5) * 0.13
		for j in 9:
			var f := float(j) / 8.0
			arm.append(mouth + Vector2.RIGHT.rotated(a0 + sin(t * 2.6 - f * 4.0 + float(k) * 1.3 + sd) * 0.35 * f) * r * (0.1 + 1.25 * f))
		strip(ci, arm, limb, maxf(r * 0.06, 1.3), true)
	# spines along the outer whorl (behind the shell), then the shell
	var horn := col.lightened(0.5) if not voodoo else col
	for k in 11:
		var a := 0.75 + float(k) * 0.42
		var d := Vector2(cos(a), sin(a) * 0.94)
		ci.draw_line(sc + d * sr * 0.9, sc + d * sr * 1.22, horn, maxf(r * 0.08, 1.5), true)
	var pts := PackedVector2Array()
	for i in 26:
		var a2 := TAU * float(i) / 26.0
		pts.append(sc + Vector2(cos(a2) * sr, sin(a2) * sr * 0.94))
	_torso(ci, pts, col, voodoo, r)
	var coil := PackedVector2Array()
	var turns := 2.6
	for j in 46:
		var f2 := float(j) / 45.0
		coil.append(sc + Vector2.RIGHT.rotated(0.3 + f2 * TAU * turns) * sr * 0.96 * pow(1.0 - f2, 1.1))
	if not voodoo:
		# ribs: short strokes across each whorl, from the coil line outward
		var ribs := PackedVector2Array()
		for j in range(1, 40):
			var f3 := float(j) / 45.0
			var ang := 0.3 + f3 * TAU * turns
			var rad := sr * 0.96 * pow(1.0 - f3, 1.1)
			var nxt := sr * 0.96 * pow(maxf(1.0 - f3 - 1.0 / turns, 0.0), 1.1)
			for q in 2:
				var aa := ang + float(q) * 0.5 * TAU * turns / 45.0
				ribs.append(sc + Vector2.RIGHT.rotated(aa) * rad * 0.97)
				ribs.append(sc + Vector2.RIGHT.rotated(aa - 0.06) * lerpf(rad, nxt, 0.8))
		ci.draw_multiline(ribs, Color(col.darkened(0.55), 0.6), maxf(r * 0.03, 1.0))
	strip(ci, coil, Color(col.darkened(0.65), 0.9) if not voodoo else col, maxf(r * 0.055, 1.3), true)
	_part(ci, PackedVector2Array([Vector2(r * 0.3, -r * 0.3), Vector2(r * 0.82, -r * 0.05), Vector2(r * 0.8, r * 0.42), Vector2(r * 0.4, r * 0.5)]), col.darkened(0.2), voodoo, r * 0.03, 0.97)
	if plan.get("glow", false) or lvl >= 6:
		for k in 6:
			_glow_dot(ci, sc + Vector2.RIGHT.rotated(1.0 + float(k) * 0.8) * sr * 0.78, maxf(r * 0.04, 1.0), t, float(k))
	_eye_pair(ci, Vector2(r * 0.58, r * 0.3), maxf(r * 0.13, 1.6), col, voodoo, false)

## Phantom jelly: no stinging threads at all. A wide dark bell, scalloped at the rim, trailing four broad ribbons
## like sheets of cloth, with two cold lights where eyes might be.
static func _phantom(ci: CanvasItem, r: float, col: Color, plan: Dictionary, t: float, sd: float, lvl: int, voodoo: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 2.4 + sd)
	for k in 4:
		var y0 := (float(k) - 1.5) * r * 0.36
		var line := PackedVector2Array()
		var wid := PackedFloat32Array()
		for j in 16:
			var f := float(j) / 15.0
			line.append(Vector2(-r * 0.3 - r * 2.9 * f, y0 * (1.0 + 0.5 * f) + sin(t * 1.8 - f * 5.5 + float(k) * 1.7 + sd) * r * 0.3 * f))
			wid.append(r * (0.1 + 0.16 * sin(minf(f * 1.6, 1.0) * PI * 0.5) + 0.04 * sin(f * 9.0 + t * 2.0 + float(k))) * (1.0 - 0.75 * pow(f, 3.0)))
		var rib := _along(line, wid)
		if voodoo:
			strip(ci, rib[0], Color(col, 0.8), maxf(r * 0.035, 1.4), true)
			strip(ci, rib[1], Color(col, 0.8), maxf(r * 0.035, 1.4), true)
		else:
			ci.draw_colored_polygon(rib[2], Color(col.darkened(0.25 + 0.1 * float(k % 2)), 0.7))
			strip(ci, line, Color(col.lightened(0.4), 0.5), maxf(r * 0.035, 1.2))
	var br := r * (0.8 + 0.06 * pulse)
	var bell := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		var sc := 1.0 + 0.045 * sin(a * 8.0)          # the scalloped rim
		bell.append(Vector2(cos(a) * br * (1.05 if cos(a) > 0.0 else 0.72) * sc, sin(a) * br * 1.18 * sc))
	_torso(ci, bell, col.darkened(0.2), voodoo, r)
	if not voodoo:
		for k in 12:
			var a2 := TAU * float(k) / 12.0
			ci.draw_line(Vector2(cos(a2) * br * 0.2, sin(a2) * br * 0.25), Vector2(cos(a2) * br * 0.68, sin(a2) * br * 1.05), Color(col.lightened(0.45), 0.4), maxf(r * 0.025, 1.0), true)
		for k in 4:
			disc(ci, Vector2.RIGHT.rotated(TAU * float(k) / 4.0 + 0.78) * br * 0.26, br * 0.2, Color(col.darkened(0.7), 0.6))
	for s: float in [-1.0, 1.0]:
		var ep := Vector2(br * 0.5, s * br * 0.4)
		disc(ci, ep, maxf(r * 0.16, 2.0), Color(0.6, 0.95, 1.0, 0.16 + 0.1 * pulse))
		disc(ci, ep, maxf(r * 0.07, 1.2), Color(0.85, 1.0, 1.0, 0.75 + 0.2 * pulse))

# ---------- the player ----------

## Tail length by movement rank, in radii.
const TAIL_LEN := [0.0, 0.7, 1.1, 1.5, 1.8, 2.1]

## The player's creature. `st`: move_rank, sight_rank, eye_open (0..1), owned {}, specials {},
## ailments {}, speed (0..1 share of top speed), voodoo, dash (bool), lurch (0..1 after a jolt),
## col2 / col3: the two secondary colours (col2: tail, fins, spikes, tentacles, hairs; col3: spots,
## stripes and small details). Without them both are shades of `col`. `cell` (0..1, default 1): how much of the
## cell parts (nucleus, vacuoles, the bean-shaped mitochondrion, the fringe of tiny hairs) shows: the game fades
## them out between size 2 and size 3 (owner 2026-10-23: from size 3 on you are no longer a cell).
static func draw_player(ci: CanvasItem, c: Vector2, r: float, col: Color, heading: float, t: float, st: Dictionary) -> void:
	if r < 1.5:
		return
	var owned: Dictionary = st.get("owned", {})
	var move_rank: int = st.get("move_rank", 0)
	var sight_rank: int = st.get("sight_rank", 1)
	var eye_open: float = st.get("eye_open", 1.0)
	var spd: float = st.get("speed", 0.0)
	var lurch: float = st.get("lurch", 0.0)
	var voodoo: bool = st.get("voodoo", false)
	var col2: Color = st.get("col2", col.lightened(0.15))
	var col3: Color = st.get("col3", col.lightened(0.45))
	var cell: float = st.get("cell", 1.0)
	# a rare look (Data.FINISHES): it replaces or shifts the three colours, some add an effect on top
	var finish: String = "" if voodoo else str(st.get("finish", ""))
	match finish:
		"rainbow":
			var hue := fposmod(t * 0.11, 1.0)
			col = Color.from_hsv(hue, 0.72, 1.0)
			col2 = Color.from_hsv(fposmod(hue + 0.33, 1.0), 0.72, 1.0)
			col3 = Color.from_hsv(fposmod(hue + 0.66, 1.0), 0.6, 1.0)
		"gold":
			col = Color("ffc93a")
			col2 = Color("c98a1e")
			col3 = Color("fff3c4")
		"chrome":
			col = Color("cfdbe6")
			col2 = Color("8496aa")
			col3 = Color.WHITE
		"ember":
			var flick := 0.5 + 0.5 * sin(t * 5.0) * sin(t * 1.7 + 1.0)
			col = Color("ff4a1c").lerp(Color("ffb02e"), flick)
			col2 = Color("ffd23f")
			col3 = Color("5a1408")
		"glow":
			col = col.lightened(0.3)
			col2 = col2.lightened(0.3)
	ci.draw_set_transform(c, heading, Vector2.ONE)
	if finish == "glow":
		disc(ci, Vector2.ZERO, r * 3.0, Color(col, 0.13 + 0.06 * sin(t * 3.0)))
		disc(ci, Vector2.ZERO, r * 2.0, Color(col, 0.2))
	elif finish == "ember":
		disc(ci, Vector2.ZERO, r * 2.2, Color(1.0, 0.45, 0.1, 0.12))
	var plan_id: String = st.get("plan", "")
	if plan_id != "" and PLAN_LOOK.has(plan_id):
		if st.get("ailments", {}).has("glow"):
			disc(ci, Vector2.ZERO, r * 2.6, Color(1, 1, 0.6, 0.10 + 0.05 * sin(t * 5.0)))
		var look: Dictionary = PLAN_LOOK[plan_id]
		var body: Dictionary = look.plan
		if finish == "stripes":      # fish and eel shapes have their own stripes; the others get the bars below
			body = body.duplicate()
			body["stripes"] = true
			body["bands"] = true
		_animal(ci, r, col, look.shape, body, t, 0.0, int(st.get("lvl", 3)), voodoo)
		if finish != "":
			ci.draw_set_transform(c, heading, Vector2.ONE)
			_finish_over(ci, r * 0.62, finish, t, look.shape == "crab" or look.shape == "squid")
		_reset(ci)
		return
	var sides := 36 if r > 24.0 else 22
	var pts := _blob(r, sides, t, 0.0)
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var k := 1.0 + 0.10 * spd * cos(ang) - 0.04 * spd * (1.0 - absf(cos(ang))) + 0.12 * lurch * cos(ang)
		pts[i] *= k
	if st.get("ailments", {}).has("glow"):
		disc(ci, Vector2.ZERO, r * 2.6, Color(1, 1, 0.6, 0.10 + 0.05 * sin(t * 5.0)))
	if st.get("dash", false):
		for j in 4:
			disc(ci, Vector2(-r * (1.2 + 0.5 * float(j)), 0), r * (0.7 - 0.12 * float(j)), Color(col, 0.2 - 0.04 * float(j)))
	_tail(ci, r, col2, t, move_rank, owned, spd, st.get("tail_grow", 1.0))
	if owned.has("fins"):
		_fins(ci, r, col2, t, int(owned.get("fins", 1)))
	if voodoo:
		_player_voodoo(ci, r, col, pts, sight_rank, t)
		_reset(ci)
		return
	# cilia: tiny hairs all round (dense with the cilia coat)
	var hair_a := 1.0 if owned.has("cilia") else cell
	var hairs := (30 if owned.has("cilia") else 14) if hair_a > 0.03 else 0
	var hair_len := 0.26 if owned.has("cilia") else 0.14
	for j in hairs:
		var a := TAU * float(j) / float(hairs)
		var d := Vector2.RIGHT.rotated(a)
		var wav := sin(t * 6.0 + float(j) * 1.7) * 0.35
		ci.draw_line(d * r * 0.98, d.rotated(wav) * r * (1.0 + hair_len), Color(col2, 0.75 * hair_a), maxf(r * 0.03, 1.0), true)
	if owned.has("spikes"):
		for j in 10:
			var a2 := TAU * (float(j) + 0.5) / 10.0
			var d2 := Vector2.RIGHT.rotated(a2)
			ci.draw_colored_polygon(PackedVector2Array([d2 * r * 0.96 + d2.orthogonal() * r * 0.07, d2 * r * 1.28, d2 * r * 0.96 - d2.orthogonal() * r * 0.07]), col2.lightened(0.2))
	if owned.has("tentacles"):
		_tentacles(ci, r, col2, t, owned.has("stinger"))
	disc(ci, Vector2.ZERO, r * 1.9, Color(col, 0.05))
	disc(ci, Vector2.ZERO, r * 1.45, Color(col, 0.09))
	ci.draw_colored_polygon(pts, col.darkened(0.7))
	ci.draw_colored_polygon(_scaled(pts, 0.84), Color(col, 0.42))
	ci.draw_colored_polygon(_scaled(pts, 0.5), Color(col.lightened(0.35), 0.22))
	# markings in the second secondary colour: a stripe across the back and a few spots
	var stripe := PackedVector2Array()
	for k in 12:
		var f := float(k) / 11.0
		stripe.append(Vector2(lerpf(-r * 0.78, r * 0.25, f), -r * (0.62 - 0.1 * sin(f * PI)) + sin(f * 5.0 + t * 1.5) * r * 0.03))
	strip(ci, stripe, Color(col3, 0.75), maxf(r * 0.07, 1.5), true)
	for sp in [Vector2(-0.55, 0.42), Vector2(-0.2, 0.62), Vector2(0.2, 0.5), Vector2(-0.72, 0.05), Vector2(0.38, -0.36)]:
		disc(ci, sp * r, r * 0.075, Color(col3, 0.7))
	if finish != "":
		_finish_over(ci, r * 0.9, finish, t, true)
	soft(ci, Vector2(r * 0.2, -r * 0.34), Vector2(r * 0.55, r * 0.36), Color(1, 1, 1, 0.16))      # 2026-12-29: a wet shine
	soft(ci, Vector2(r * 0.42, -r * 0.45), Vector2(r * 0.17, r * 0.12), Color(1, 1, 1, 0.4))
	# cell parts: nucleus, vacuoles, a bean-shaped mitochondrion (gone from size 3)
	if cell > 0.03:
		var nuc := Vector2(-r * 0.12, r * 0.04)
		disc(ci, nuc, r * 0.28, Color(col.darkened(0.45), 0.9 * cell))
		arc(ci, nuc, r * 0.28, 0.0, TAU, 24, Color(col.lightened(0.3), 0.8 * cell), maxf(r * 0.03, 1.2), true)
		disc(ci, nuc + Vector2(r * 0.04, -r * 0.05), r * 0.08, Color(1, 1, 1, 0.45 * cell))
		for j in 3:
			var va := 1.1 + float(j) * 2.1 + t * 0.12
			disc(ci, Vector2.RIGHT.rotated(va) * r * 0.58, r * (0.07 + 0.015 * float(j)), Color(col3, 0.45 * cell))
			arc(ci, Vector2.RIGHT.rotated(va) * r * 0.58, r * (0.07 + 0.015 * float(j)), 0.0, TAU, 12, Color(col.lightened(0.6), 0.8 * cell), maxf(r * 0.02, 1.0), true)
		var bean := PackedVector2Array()
		for k in 10:
			var ba := TAU * float(k) / 10.0
			bean.append(Vector2(-r * 0.45, -r * 0.42) + Vector2(cos(ba) * r * 0.16, sin(ba) * r * 0.07).rotated(0.6))
		ci.draw_colored_polygon(bean, Color(col3, 0.6 * cell))
	var cl := _closed(pts)
	var rim := maxf(r * (0.16 if owned.has("membrane") else 0.1), 2.5)
	strip(ci, cl, Color(col, 0.35), rim, true)
	strip(ci, cl, col.lightened(0.25), maxf(r * 0.05, 1.8), true)
	if st.get("specials", {}).has("armor"):
		for j in 5:
			var aa := PI * 0.5 + float(j) * 0.5 - 1.0
			arc(ci, Vector2.ZERO, r * 1.07, aa - 0.2, aa + 0.2, 8, Color(0.85, 0.9, 1.0, 0.9), maxf(r * 0.09, 2.0), true)
	_eyes(ci, r, col2, sight_rank, eye_open, owned)
	_reset(ci)

## What a rare look adds on top of a body about `r` wide: dark bars (Striped, when the shape has none of its own)
## and a slow sheen crossing the metals.
static func _finish_over(ci: CanvasItem, r: float, finish: String, t: float, bars: bool) -> void:
	if finish == "stripes" and bars:
		for x in [-0.55, -0.2, 0.15, 0.5]:
			var half: float = sqrt(maxf(1.0 - x * x, 0.0)) * r * 0.95
			ci.draw_line(Vector2(x * r, -half), Vector2(x * r, half), Color(0.04, 0.04, 0.09, 0.72), maxf(r * 0.13, 1.6), true)
	elif finish == "gold" or finish == "chrome":
		var sx := sin(t * 1.3) * r * 0.5
		disc(ci, Vector2(sx, -r * 0.2), r * 0.42, Color(1, 1, 1, 0.16))
		disc(ci, Vector2(sx + r * 0.08, -r * 0.26), r * 0.2, Color(1, 1, 1, 0.3))

## Fins on both sides, a little behind the middle (bigger with the second point).
static func _fins(ci: CanvasItem, r: float, col: Color, t: float, rank: int) -> void:
	var k := 1.0 if rank <= 1 else 1.3
	for sgn in [-1.0, 1.0]:
		var w := sin(t * 5.0 + sgn) * r * 0.08
		var fin := PackedVector2Array([Vector2(r * 0.15, sgn * r * 0.8), Vector2(-r * 0.55, sgn * (r * (1.0 + 0.35 * k) + w)), Vector2(-r * 0.75, sgn * r * 0.7)])
		ci.draw_colored_polygon(fin, Color(col, 0.85))
		strip(ci, _closed(fin), col.lightened(0.3), maxf(r * 0.03, 1.2), true)

## Four waving tentacles around the front of the body (stinging tips once the stinger is owned).
static func _tentacles(ci: CanvasItem, r: float, col: Color, t: float, sting: bool) -> void:
	for k in 4:
		var base_a: float = [-1.25, -0.5, 0.5, 1.25][k]
		var dir := Vector2.RIGHT.rotated(base_a)
		var side := dir.orthogonal()
		var line := PackedVector2Array()
		for j in 12:
			var f := float(j) / 11.0
			line.append(dir * r * (0.85 + 1.4 * f) + side * sin(t * 4.0 + float(k) * 1.7 - f * 4.0) * r * 0.28 * f)
		_tapered(ci, line, maxf(r * 0.16, 2.4), Color(col, 0.55))
		_tapered(ci, line, maxf(r * 0.09, 1.6), col.lightened(0.2))
		if sting:
			disc(ci, line[line.size() - 1], maxf(r * 0.07, 1.8), Color("ff6a4a"))

static func _tail(ci: CanvasItem, r: float, col: Color, t: float, move_rank: int, owned: Dictionary, spd: float, grow: float = 1.0) -> void:
	if move_rank <= 0:
		return
	var ln: float = r * TAIL_LEN[clampi(move_rank, 0, TAIL_LEN.size() - 1)] * clampf(grow, 0.0, 1.0)
	var tails := [0.0]
	if owned.has("flagella"):
		tails = [-0.45, 0.45]
	for off in tails:
		var line := PackedVector2Array()
		for j in 14:
			var f := float(j) / 13.0
			line.append(Vector2(-r * 0.9 - ln * f, off * r * f + sin(t * (8.0 + 9.0 * spd) - f * 5.0 + off * 3.0) * r * (0.22 + 0.08 * spd) * f))
		_tapered(ci, line, maxf(r * 0.2, 2.6), Color(col, 0.35))
		_tapered(ci, line, maxf(r * 0.12, 1.8), col.lightened(0.15))

## A tail drawn as a tapered ribbon: full width at the body, a point at the tip.
static func _tapered(ci: CanvasItem, line: PackedVector2Array, base_w: float, col: Color) -> void:
	var n := line.size()
	if n < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, n - 1)]
		var nrm := (b - a).normalized().orthogonal()
		var f := float(i) / float(n - 1)
		var w := base_w * 0.5 * pow(1.0 - f, 0.85) + 0.3
		left.append(line[i] + nrm * w)
		right.append(line[i] - nrm * w)
	right.reverse()
	left.append_array(right)
	ci.draw_colored_polygon(left, col)

## Rank 1 sees nothing (no eye). Rank 2: one eye lump with a slit that opens.
## Rank 3+: two eyes, rank 4 bigger.
static func _eyes(ci: CanvasItem, r: float, col: Color, sight_rank: int, open: float, owned: Dictionary) -> void:
	if sight_rank < 2:
		return
	var er := r * (0.2 if sight_rank >= 4 else 0.17)
	var spots: Array = [Vector2(r * 0.62, 0.0)] if sight_rank == 2 else [Vector2(r * 0.58, -r * 0.3), Vector2(r * 0.58, r * 0.3)]
	for p in spots:
		disc(ci, p, er * 1.25, Color(col.lightened(0.15), 0.9))    # the lump
		var w := er * open
		var lid := PackedVector2Array()
		for k in 14:
			var a := TAU * float(k) / 14.0
			lid.append(p + Vector2(cos(a) * er * 0.55, sin(a) * maxf(w, 0.3)))
		ci.draw_colored_polygon(lid, Color(1, 1, 1, 0.95))
		disc(ci, p + Vector2(er * 0.12, 0), maxf(w * 0.55, 0.0), Color(0.03, 0.03, 0.08))
		if w > er * 0.5:
			disc(ci, p + Vector2(er * 0.0, -w * 0.25), er * 0.12, Color.WHITE)

static func _player_voodoo(ci: CanvasItem, r: float, col: Color, pts: PackedVector2Array, sight_rank: int, t: float) -> void:
	disc(ci, Vector2.ZERO, r * 1.6, Color(col, 0.06))
	ci.draw_colored_polygon(pts, Color(col, 0.14))
	var closed := _closed(pts)
	strip(ci, closed, Color(col, 0.30), maxf(r * 0.14, 4.0), true)
	strip(ci, closed, col, maxf(r * 0.045, 2.0), true)
	if sight_rank < 2 or r < 10.0:
		return
	for sgn in [-1.0, 1.0]:
		var ep := Vector2(r * 0.12, sgn * r * 0.3)
		disc(ci, ep, r * 0.2, Color(0.02, 0.0, 0.05, 0.95))
		arc(ci, ep, r * 0.2, 0.0, TAU, 20, col, maxf(r * 0.04, 1.4), true)
		disc(ci, ep + Vector2(r * 0.03, 0), r * 0.06, Color(col.lightened(0.5), 0.6 + 0.4 * sin(t * 4.0)))
