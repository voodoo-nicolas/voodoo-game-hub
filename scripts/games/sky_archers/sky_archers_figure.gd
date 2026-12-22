extends RefCounted

## Archery Clash 2D: one archer, drawn the same way in the fight, on the level map and in the Armory
## (2026-12-22, owner: "Looks basic. give the player some armor or something"). Neon stick figure with bent
## knees and elbows, a scarf, worn armour (art/armor.webp: helmet, chest, greaves in six looks) that shows
## cracks and disappears piece by piece, and a bow that changes with the Bow upgrade. Lines and textures only
## (circles and polygons cost 60-110 us each every frame, CLAUDE.md).

const ARMOR_TEX := preload("res://games/sky_archers/art/armor.webp")
const CELL := 128.0
const COL := {"helmet": 0, "chest": 1, "greaves": 2}
const SCARF := [Color("e8473c"), Color("e8473c"), Color("3d8bff"), Color("8fd0ff"), Color("ffd23a"), Color("ff3b5c")]
const BOWS := [Color("d9a05a"), Color("e08a3a"), Color("c2ccdc"), Color("7ec4ff"), Color("ffd23a"), Color("ff5a4a")]
const BONE := Color(0.9, 0.87, 0.76)

static var _disc: Texture2D = null
static var _glow: Texture2D = null
static var _isles := {}

## Island pictures, kept: one loaded inside a _draw() and then let go is drawn white.
static func isle(region_name: String, big: bool) -> Texture2D:
	var key := region_name + ("_big" if big else "_small")
	if not _isles.has(key):
		_isles[key] = load("res://games/sky_archers/art/island_%s.webp" % key)
	return _isles[key]

static func region(piece: String, tier: int) -> Rect2:
	return Rect2(int(COL[piece]) * CELL, clampi(tier, 0, 5) * CELL, CELL, CELL)

## ci = who draws; base = transform of the world it stands in; feet in that world. o (all optional):
## col, dir (where the bow points), pull 0..1, kick 0..1, t (clock), phase, k (size), tip (falling over, radians),
## alpha, skull, bow (0..5), scarf (tier or -1), armor {piece: hits left}, armor_max, tiers {piece: look}.
static func draw(ci: CanvasItem, base: Transform2D, feet: Vector2, o: Dictionary = {}) -> void:
	var k: float = o.get("k", 1.0)
	var xf := base * Transform2D(float(o.get("tip", 0.0)), Vector2(k, k), 0.0, feet)
	var col: Color = o.get("col", Color("ff8a1e"))
	var al: float = o.get("alpha", 1.0)
	col.a = al
	var dir: Vector2 = o.get("dir", Vector2(1, -0.35).normalized())
	var pull: float = o.get("pull", 0.0)
	var t: float = o.get("t", 0.0) + float(o.get("phase", 0.0)) * 1.7
	var side := 1.0 if dir.x >= 0.0 else -1.0
	var breathe := sin(t * 2.2) * 1.6
	var back: Vector2 = -dir * float(o.get("kick", 0.0)) * 8.0
	var hip := Vector2(-side * 2.0, -46)
	var neck := Vector2(0, -86 + breathe) + back * 0.5
	var head := Vector2(side * 1.5, -104 + breathe) + back * 0.6
	ci.draw_set_transform_matrix(xf)
	var glow := Color(col, 0.26 * al)
	ci.draw_texture_rect(glow_tex(), Rect2(-70, -150, 140, 160), false, Color(col, 0.2 * al))
	ci.draw_texture_rect(disc_tex(), Rect2(-30, -5, 60, 10), false, Color(0, 0, 0, 0.35 * al))   # shadow on the turf
	# scarf in the wind
	var sc: int = o.get("scarf", -1)
	if sc >= 0:
		var p0 := neck + Vector2(-side * 2.0, 3)
		var c1 := Color(SCARF[clampi(sc, 0, 5)], al)
		for i in 6:
			var u := float(i + 1) / 6.0
			var p1 := neck + Vector2(-side * (2.0 + u * 36.0), 5.0 + u * 12.0 + sin(t * 6.0 - u * 5.0) * 6.0 * u)
			var wd := 9.0 - 6.0 * u
			ci.draw_line(p0, p1, c1, wd)
			ci.draw_texture_rect(disc_tex(), Rect2(p1 - Vector2(wd, wd) * 0.5, Vector2(wd, wd)), false, c1)
			p0 = p1
	# legs: an archer's stance, front knee bent
	var foot_f := Vector2(side * 19.0, 0)
	var foot_b := Vector2(-side * 17.0, 0)
	var knee_f := Vector2(side * 15.0, -25.0 + breathe * 0.4)
	var knee_b := Vector2(-side * 11.0, -23.0 + breathe * 0.4)
	for l in [[hip, knee_b], [knee_b, foot_b], [hip, knee_f], [knee_f, foot_f]]:
		ci.draw_line(l[0], l[1], glow, 13.0)
	for l in [[hip, knee_b, 0.18], [knee_b, foot_b, 0.18], [hip, knee_f, 0.0], [knee_f, foot_f, 0.0]]:
		ci.draw_line(l[0], l[1], col.darkened(l[2]), 7.5)
	for j in [knee_b, knee_f, hip]:
		ci.draw_texture_rect(disc_tex(), Rect2(j - Vector2(4, 4), Vector2(8, 8)), false, col)
	for f in [foot_b, foot_f]:
		ci.draw_line(f + Vector2(-side * 3.0, -2.5), f + Vector2(side * 8.0, -2.5), col.darkened(0.35), 6.0)
	ci.draw_line(hip, neck, glow, 16.0)
	ci.draw_line(hip, neck, col, 10.0)
	if bool(o.get("skull", false)):
		for i in 3:
			var y := neck.y + 9.0 + i * 9.0
			ci.draw_line(Vector2(hip.x - 12.0 + i * 2.0, y), Vector2(hip.x + 12.0 - i * 2.0, y), col, 3.0)
		_skull(ci, head, col)
	else:
		ci.draw_texture_rect(disc_tex(), Rect2(head - Vector2(22, 22), Vector2(44, 44)), false, glow)
		ci.draw_texture_rect(disc_tex(), Rect2(head - Vector2(16, 16), Vector2(32, 32)), false, col)
		ci.draw_texture_rect(disc_tex(), Rect2(head + Vector2(-side * 3.0 - 7.0, -12), Vector2(12, 10)), false, Color(1, 1, 1, 0.35 * al))
		# eyes: they watch where the arrow goes
		for ex in [3.0, 9.0]:
			ci.draw_line(head + Vector2(side * ex, -4.0), head + Vector2(side * ex, 2.0), Color(0.08, 0.05, 0.12, al), 3.0)
	# worn armour
	var worn: Dictionary = o.get("armor", {})
	var amax: int = o.get("armor_max", 1)
	var looks: Dictionary = o.get("tiers", {})
	if int(worn.get("greaves", 0)) > 0:
		for l in [[knee_b, foot_b], [knee_f, foot_f]]:
			var v: Vector2 = l[1] - l[0]
			_piece(ci, xf, "greaves", int(looks.get("greaves", 0)), (l[0] + l[1]) * 0.5 + Vector2(0, -3), v.angle() - PI / 2, 37.0, side, al, amax - int(worn.greaves))
	if int(worn.get("chest", 0)) > 0:
		_piece(ci, xf, "chest", int(looks.get("chest", 0)), hip.lerp(neck, 0.5) + Vector2(0, -1), (hip - neck).angle() - PI / 2, 60.0, side, al, amax - int(worn.chest))
	if int(worn.get("helmet", 0)) > 0:
		_piece(ci, xf, "helmet", int(looks.get("helmet", 0)), head + Vector2(0, -2), -asin(clampf(-dir.y, -0.7, 0.9)) * 0.35 * side, 56.0, side, al, amax - int(worn.helmet))
	ci.draw_set_transform_matrix(xf)
	# arms and bow
	var sh := neck + Vector2(0, 10)
	var n := dir.orthogonal()
	var bow_c := sh + dir * 40.0 + back
	var bl: int = clampi(int(o.get("bow", 0)), 0, 5)
	var bowc := Color(BOWS[bl], al)
	if bl >= 3:
		ci.draw_texture_rect(glow_tex(), Rect2(bow_c - Vector2(46, 46), Vector2(92, 92)), false, Color(bowc, 0.35 * al))
	var span := 44.0 + bl * 1.6
	var prev := Vector2.ZERO
	var tips := []
	for i in 11:
		var u := float(i) / 10.0 * 2.0 - 1.0
		# Grip forward at bow_c, limb tips curving back toward the archer (was the other way round: a
		# backwards bow, owner 2026-12-02). Better bows flick forward again at the tips.
		var p := bow_c + n * u * (span - pull * 5.0) - dir * (u * u * (16.0 + pull * 9.0) - (maxf(0.0, absf(u) - 0.75) * 34.0 if bl > 0 else 0.0))
		if i > 0:
			ci.draw_line(prev, p, bowc.lightened(0.15) if i % 2 else bowc, 5.5 - 2.0 * absf(u))
		else:
			tips.append(p)
		prev = p
	tips.append(prev)
	ci.draw_line(bow_c - n * 6.0, bow_c + n * 6.0, Color(0.25, 0.14, 0.08, al), 7.5)
	var nock := sh + dir * (24.0 - pull * 28.0) + back  # string rests across the tips, pulls back toward the body
	var sc2 := Color(1, 1, 1, 0.8 * al)
	ci.draw_line(tips[0], nock, sc2, 2.0)
	ci.draw_line(tips[1], nock, sc2, 2.0)
	ci.draw_line(sh, bow_c, glow, 11.0)
	ci.draw_line(sh, bow_c, col, 6.5)               # bow arm
	var elbow := (sh + nock) * 0.5 - dir * (6.0 + pull * 14.0) + Vector2(0, 7.0 - pull * 9.0)
	ci.draw_line(sh, elbow, col.darkened(0.1), 6.5)
	ci.draw_line(elbow, nock, col.darkened(0.1), 6.0)                # string arm
	for h in [bow_c, nock]:
		ci.draw_texture_rect(disc_tex(), Rect2(h - Vector2(4.5, 4.5), Vector2(9, 9)), false, col.lightened(0.25))
	if pull > 0.02:
		ci.draw_line(nock, bow_c + dir * 18.0, Color("f2d08a", al), 3.0)
		ci.draw_line(bow_c + dir * 14.0, bow_c + dir * 24.0, Color(0.9, 0.94, 1.0, al), 5.0)
	ci.draw_set_transform_matrix(base)

## One armour piece, centred on `at`, `sz` across; `lost` hits show as cracks.
static func _piece(ci: CanvasItem, xf: Transform2D, piece: String, tier: int, at: Vector2, rot: float, sz: float, side: float, al: float, lost: int) -> void:
	ci.draw_set_transform_matrix(xf * Transform2D(rot, Vector2(side, 1.0), 0.0, at))
	draw_piece(ci, piece, tier, sz, al, lost)

## The bare picture at the current transform's origin (also used by the pieces that fall off).
static func draw_piece(ci: CanvasItem, piece: String, tier: int, sz: float, al: float, lost: int) -> void:
	var dark := 1.0 - 0.07 * mini(lost, 4)
	ci.draw_texture_rect_region(ARMOR_TEX, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), region(piece, tier), Color(dark, dark, dark, al))
	if lost <= 0:
		return
	var r := sz * 0.26
	var ln := PackedVector2Array()
	for i in mini(lost, 4):
		var p := Vector2([0.35, -0.5, 0.1, -0.2][i], [-0.5, 0.1, 0.55, -0.7][i]) * r
		var q := p + Vector2([-0.5, 0.45, -0.35, 0.3][i], [0.45, 0.4, -0.5, 0.5][i]) * r
		var z := q + Vector2([0.25, -0.35, -0.3, 0.4][i], [0.5, 0.45, -0.3, 0.35][i]) * r
		ln.append_array([p, q, q, z, q, q + Vector2(0.4, -0.1) * r])
	ci.draw_multiline(ln, Color(0.05, 0.02, 0.05, 0.85 * al), 2.0)

## Skull mode head, from cheap pieces (the shared Voodoo skull costs ~10 polygon / circle calls).
static func _skull(ci: CanvasItem, c: Vector2, col: Color) -> void:
	var ink := Color(0.08, 0.02, 0.1, col.a)
	ci.draw_texture_rect(disc_tex(), Rect2(c - Vector2(16, 18), Vector2(32, 30)), false, col)
	ci.draw_rect(Rect2(c.x - 9, c.y + 8, 18, 9), col)
	ci.draw_texture_rect(disc_tex(), Rect2(c + Vector2(-11, -6), Vector2(9, 10)), false, ink)
	ci.draw_texture_rect(disc_tex(), Rect2(c + Vector2(2, -6), Vector2(9, 10)), false, ink)
	ci.draw_rect(Rect2(c.x - 1.5, c.y + 5, 3, 4), ink)
	for x in [-5.0, 0.0, 5.0]:
		ci.draw_line(Vector2(c.x + x, c.y + 11), Vector2(c.x + x, c.y + 16), ink, 1.5)

static func disc_tex() -> Texture2D:
	if _disc == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(31.5 - d, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	return _disc

static func glow_tex() -> Texture2D:
	if _glow == null:
		var gt := GradientTexture2D.new()
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.4, Color(1, 1, 1, 0.45))
		gt.gradient = gr
		_glow = gt
	return _glow
