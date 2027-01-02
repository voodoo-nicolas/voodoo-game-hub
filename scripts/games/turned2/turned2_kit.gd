extends RefCounted

## Turned (3D): the pieces Vellmoor is made of: sash windows, panelled doors, whole house fronts, shop
## fronts with awnings, gas lamps, railings, trees, ivy, and the furniture the prop kit does not have.
## Everything goes through a turned2_mesh.gd builder `b`. A front is built in its own space: it stands on
## z = 0, looks towards +z, and runs from x = 0 to its width; move it with b.xf.

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")

const CREAM := Color("d8ccb0")
const STONE := Color("cfc6b4")
const DARK := Color("2a2522")
const LAMP := Color("ffb866")

var b: Build
var rng := RandomNumberGenerator.new()
var rooms: Array = []          # [Rect2, y, h, xf] of every room() made here ...
var walls: Array = []          # ... and [a, c, y, h, holes, xf] of its walls: shade() makes the outer ones thick for the sun
var lamps: Array = []          # {"pos", "color", "energy", "range", "flicker", "kind"}: turned2_look.gd makes the lights
var signs: Array = []          # {"text", "xf", "size", "color"}
var rugs: Array = []           # where carpets lie (Rect2 in x and z)
var smoke: Array = []          # chimneys that smoke (Vector3)
var lit := 0.35                # how many windows have a lamp behind them

## The front doors of the houses that have a name (o.who): name -> [where one stands before it, the way in (yaw), the middle of the door].
var doors := {}

func _init(builder: Build, seed_: int = 7) -> void:
	b = builder
	rng.seed = seed_

func at(x: float, y: float, z: float, yaw: float = 0.0) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

func lamp(p: Vector3, energy: float = 1.0, range_: float = 7.0, color: Color = LAMP, kind: String = "gas") -> void:
	lamps.append({"pos": b.xf * p, "color": color, "energy": energy, "range": range_, "kind": kind})

func flame(p: Vector3, h: float = 0.12) -> void:
	var m := b.mat
	b.mat = "flame"
	b.tint(Color(1, 1, rng.randf()))
	for q in 2:
		var d := Vector3(h * 0.35, 0, 0) if q == 0 else Vector3(0, 0, h * 0.35)
		b.panel(p - d, p + d, p + d + Vector3(0, h, 0), p - d + Vector3(0, h, 0))
	b.mat = m

func sign_text(text: String, p: Vector3, height: float, color: Color, yaw: float = 0.0) -> void:
	signs.append({"text": text, "xf": b.xf * Transform3D(Basis(Vector3.UP, yaw), p), "size": height, "color": color, "group": b.group})

# ---------------------------------------------------------------- windows and doors

func glass(p0: Vector3, p1: Vector3, lit_: float = -1.0, curtain: float = -1.0, lace: float = -1.0) -> void:
	var m := b.mat
	b.mat = "glass"
	var on := 1.0 if rng.randf() < (lit if lit_ < 0.0 else lit_) else 0.0
	var c := Color(rng.randf(), on, rng.randf() if curtain < 0.0 else curtain, 1.0)
	var la := (1.0 if rng.randf() < 0.45 else 0.0) if lace < 0.0 else lace
	var w := absf(p1.x - p0.x) + absf(p1.z - p0.z)
	b.tint(c)
	b.quad(Vector3(p0.x, p0.y, p0.z), Vector3(p1.x, p0.y, p1.z), Vector3(p1.x, p1.y, p1.z), Vector3(p0.x, p1.y, p0.z),
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], la, la)
	# the pane's size rides in UV2
	var part = b._part(b.xf * ((p0 + p1) * 0.5))
	for i in 4:
		part.u2[part.u2.size() - 1 - i] = Vector2(w, p1.y - p0.y)
	b.mat = m

## The sash window itself, in a hole that is already in the wall (its middle x, sill height, size).
func sash(x: float, y: float, w: float, h: float, paint: Color = CREAM, z: float = -0.12, bars: int = 2, glazed: bool = true) -> void:
	b.use("paintwood", paint)
	var f := 0.055
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + s * (w * 0.5 - f * 0.5), y + h * 0.5, z), Vector3(f, h, 0.09), 0.008)
	b.box(Vector3(x, y + h - f * 0.5, z), Vector3(w, f, 0.09), 0.008)
	b.box(Vector3(x, y + f * 0.6, z), Vector3(w, f * 1.2, 0.10), 0.008)
	b.box(Vector3(x, y + h * 0.5, z + 0.012), Vector3(w - f, 0.045, 0.07), 0.006)
	for i in range(1, bars):
		b.box(Vector3(x - w * 0.5 + w * float(i) / float(bars), y + h * 0.5, z + 0.005), Vector3(0.022, h - f, 0.035), 0.0, Basis.IDENTITY, ["-z", "+y", "-y"])
	for k in [0.25, 0.75]:
		b.box(Vector3(x, y + h * k, z + 0.005), Vector3(w - f, 0.022, 0.035), 0.0, Basis.IDENTITY, ["-z", "+x", "-x"])
	if glazed:
		glass(Vector3(x - w * 0.5 + f, y + f, z + 0.004), Vector3(x + w * 0.5 - f, y + h - f, z + 0.004))

## Stone round a window: a sill, and over it "flat" lintel with keystone, "hood" on brackets, "arch" or "brick".
func surround(x: float, y: float, w: float, h: float, kind: String, stone: Color = STONE) -> void:
	b.use("ashlar", stone, 1.0)
	b.box(Vector3(x, y - 0.06, 0.045), Vector3(w + 0.24, 0.12, 0.20), 0.018)
	match kind:
		"flat":
			b.box(Vector3(x, y + h + 0.13, 0.012), Vector3(w + 0.30, 0.26, 0.07), 0.012)
			b.box(Vector3(x, y + h + 0.15, 0.035), Vector3(0.17, 0.34, 0.10), 0.014)
		"hood":
			for s in [-1.0, 1.0]:
				b.box(Vector3(x + s * (w * 0.5 + 0.09), y + h * 0.5, 0.02), Vector3(0.16, h, 0.07), 0.012)
				b.box(Vector3(x + s * (w * 0.5 + 0.09), y + h + 0.05, 0.07), Vector3(0.13, 0.24, 0.16), 0.02)
			b.sweep(Vector3(x - w * 0.5 - 0.24, y + h + 0.17, 0), Vector3(x + w * 0.5 + 0.24, y + h + 0.17, 0), Vector3(0, 0, 1),
				[Vector2(0, 0), Vector2(0.10, 0), Vector2(0.12, 0.05), Vector2(0.20, 0.09), Vector2(0.20, 0.13), Vector2(0, 0.17)])
		"pediment":
			for s in [-1.0, 1.0]:
				b.box(Vector3(x + s * (w * 0.5 + 0.09), y + h * 0.5, 0.02), Vector3(0.16, h, 0.07), 0.012)
			b.box(Vector3(x, y + h + 0.11, 0.05), Vector3(w + 0.44, 0.20, 0.16), 0.014)
			var hw := w * 0.5 + 0.26
			b.poly([Vector3(x - hw, y + h + 0.22, 0.16), Vector3(x + hw, y + h + 0.22, 0.16), Vector3(x, y + h + 0.54, 0.16)])
			b.quad(Vector3(x - hw, y + h + 0.22, 0.18), Vector3(x, y + h + 0.56, 0.18), Vector3(x, y + h + 0.56, 0), Vector3(x - hw, y + h + 0.22, 0))
			b.quad(Vector3(x, y + h + 0.56, 0.18), Vector3(x + hw, y + h + 0.22, 0.18), Vector3(x + hw, y + h + 0.22, 0), Vector3(x, y + h + 0.56, 0))
		"brick":
			b.use("brick_red", Color(0.86, 0.74, 0.70))
			var n := 9
			for i in n:
				var t := (float(i) / float(n - 1) - 0.5) * 2.0
				b.box(Vector3(x + t * (w * 0.5 + 0.06), y + h + 0.13 - absf(t) * 0.02, 0.012), Vector3((w + 0.2) / n - 0.012, 0.25, 0.05), 0.0, Basis(Vector3(0, 0, 1), -t * 0.22), ["-z"])

## Slatted shutters folded back on both sides of a window.
func shutters(x: float, y: float, w: float, h: float, paint: Color) -> void:
	b.use("paintwood", paint)
	var sw := w * 0.46
	for s in [-1.0, 1.0]:
		var cx: float = x + s * (w * 0.5 + sw * 0.5 + 0.05)
		b.box(Vector3(cx, y + h * 0.5, 0.035), Vector3(sw, h, 0.04), 0.006)
		for i in int(h / 0.11):
			b.box(Vector3(cx, y + 0.09 + i * 0.11, 0.062), Vector3(sw - 0.10, 0.012, 0.05), 0.0, Basis(Vector3(1, 0, 0), 0.7), ["-z"])

## A panelled front door in its hole: middle x, floor y.
func door(x: float, y: float, w: float, h: float, paint: Color, z: float = -0.16, fan: bool = true, brass: bool = true) -> void:
	var dh := h - (0.46 if fan else 0.0)
	b.use("paintwood", paint)
	b.box(Vector3(x, y + dh * 0.5, z), Vector3(w - 0.10, dh, 0.06), 0.006)
	for col in [-1.0, 1.0]:
		for r in [[0.10, 0.34], [0.42, 0.62], [0.68, 0.94]]:
			var ph: float = (r[1] - r[0]) * dh
			b.box(Vector3(x + col * (w - 0.10) * 0.225, y + (r[0] + r[1]) * 0.5 * dh, z + 0.034), Vector3((w - 0.10) * 0.33, ph, 0.030), 0.014)
	for s in [-1.0, 1.0]:
		b.box(Vector3(x + s * (w * 0.5 - 0.03), y + h * 0.5, z + 0.03), Vector3(0.07, h, 0.12), 0.008)
	if fan:
		b.box(Vector3(x, y + dh + 0.035, z + 0.02), Vector3(w, 0.07, 0.11), 0.008)
		glass(Vector3(x - w * 0.5 + 0.06, y + dh + 0.07, z), Vector3(x + w * 0.5 - 0.06, y + h - 0.02, z), 1.0, 0.0, 0.0)
		b.use("paintwood", CREAM)
		for i in range(1, 6):
			var a := PI * float(i) / 6.0
			b.box(Vector3(x + cos(a) * w * 0.2, y + dh + 0.07 + sin(a) * 0.17, z + 0.014), Vector3(0.016, 0.36, 0.016), 0.0, Basis(Vector3(0, 0, 1), a - PI * 0.5))
	if brass:
		b.use("iron", Color(2.6, 1.9, 0.85))
		b.lathe(Vector3(x + (w - 0.10) * 0.39, y + dh * 0.46, z + 0.03), [Vector2(0.012, 0), Vector2(0.012, 0.03), Vector2(0.030, 0.045), Vector2(0.026, 0.068), Vector2(0, 0.075)], 10, Basis(Vector3(1, 0, 0), PI * 0.5))
		b.lathe(Vector3(x, y + dh * 0.66, z + 0.055), [Vector2(0.045, 0), Vector2(0.045, 0.012), Vector2(0.015, 0.02), Vector2(0, 0.03)], 12, Basis(Vector3(1, 0, 0), PI * 0.5))
		b.box(Vector3(x, y + dh * 0.52, z + 0.036), Vector3(0.24, 0.055, 0.012), 0.004)

## Pilasters and a small roof round a door.
func porch(x: float, y: float, w: float, h: float, stone: Color = STONE) -> void:
	b.use("ashlar", stone)
	for s in [-1.0, 1.0]:
		var px: float = x + s * (w * 0.5 + 0.17)
		b.box(Vector3(px, y + 0.16, 0.10), Vector3(0.34, 0.32, 0.24), 0.02)
		b.box(Vector3(px, y + h * 0.5 + 0.1, 0.08), Vector3(0.27, h - 0.35, 0.18), 0.02)
		b.box(Vector3(px, y + h + 0.02, 0.10), Vector3(0.34, 0.16, 0.24), 0.03)
	b.box(Vector3(x, y + h + 0.24, 0.10), Vector3(w + 0.80, 0.30, 0.24), 0.02)
	b.sweep(Vector3(x - w * 0.5 - 0.52, y + h + 0.38, 0), Vector3(x + w * 0.5 + 0.52, y + h + 0.38, 0), Vector3(0, 0, 1),
		[Vector2(0, 0), Vector2(0.24, 0), Vector2(0.27, 0.06), Vector2(0.38, 0.11), Vector2(0.38, 0.17), Vector2(0, 0.22)])

## Steps up to a door, with iron rails.
func stoop(x: float, w: float, rise: float, n: int = 3, rails: bool = true) -> void:
	b.use("flagstone", Color(1.08, 1.05, 1.0))
	var st := rise / n
	var tr := 0.30
	for i in n:
		var d := tr * (n - i) + 0.35
		b.box(Vector3(x, st * (i + 0.5), d * 0.5), Vector3(w, st, d), 0.02)
	var run := tr * n + 0.35
	var a := atan2(rise, tr * n)
	b.solids.append([b.xf * Transform3D(Basis(Vector3(1, 0, 0), a), Vector3(x, rise * 0.5 - 0.10, 0.35 + tr * n * 0.5)), Vector3(w, 0.2, sqrt(rise * rise + tr * tr * n * n)), false])
	b.solid(Vector3(x, rise * 0.5, 0.17), Vector3(w, rise, 0.36))
	if rails:
		b.use("iron", Color(0.55, 0.55, 0.58))
		for s in [-1.0, 1.0]:
			var rx: float = x + s * (w * 0.5 - 0.05)
			for i in n + 1:
				var pz := 0.12 + (run - 0.2) * float(i) / float(n)
				var py := rise * (1.0 - float(i) / float(n))
				b.tube([Vector3(rx, py, pz), Vector3(rx, py + 0.92, pz)], 0.013, 0.013, 5)
			b.tube([Vector3(rx, rise + 0.92, 0.05), Vector3(rx, 0.92, run - 0.08), Vector3(rx, 0.84, run + 0.02)], 0.020, 0.018, 6)
			b.solid(Vector3(rx, 0.6, run * 0.5), Vector3(0.06, 1.2, run))

# ---------------------------------------------------------------- whole fronts

## A town house. o: w, floors, layer, tint, stone, paint, cols, door (column or -1), door_paint, hood, roof
## ("mansard", "parapet", "gable"), gh, fh, depth, shop ({} or see shopfront), lit, base, shut (Color), rise.
func house(o: Dictionary) -> void:
	var w: float = o.get("w", 9.0)
	var floors: int = o.get("floors", 3)
	var gh: float = o.get("gh", 3.7)
	var fh: float = o.get("fh", 3.15)
	var cols: int = o.get("cols", 3)
	var stone: Color = o.get("stone", STONE)
	var paint: Color = o.get("paint", CREAM)
	var layer: String = o.get("layer", "brick_red")
	var tint: Color = o.get("tint", Color.WHITE)
	var dcol: int = o.get("door", 0)
	var rise: float = o.get("rise", 0.45)
	var shop: Dictionary = o.get("shop", {})
	var depth: float = o.get("depth", 9.0)
	var hood: String = o.get("hood", "flat")
	var win_w: float = o.get("win_w", 1.05)
	var was := lit
	lit = o.get("lit", lit)
	var top := gh + fh * (floors - 1)
	var pitch := w / cols
	# upper floors
	var holes: Array = []
	var wins: Array = []
	for f in range(1, floors):
		var wh := 1.95 - 0.18 * (f - 1)
		for c in cols:
			var wx := pitch * (c + 0.5)
			var sy := gh + fh * (f - 1) + 0.72
			holes.append([wx - win_w * 0.5, wx + win_w * 0.5, sy - gh, sy - gh + wh])
			wins.append([wx, sy, win_w, wh, f])
	b.use(layer, tint)
	b.blocks_sun = true
	b.wall(Vector2(0, 0), Vector2(w, 0), gh, top, holes, 0.16, 1.0)
	b.blocks_sun = false
	for q in wins:
		sash(q[0], q[1], q[2], q[3], paint)
		surround(q[0], q[1], q[2], q[3], hood if q[4] == 1 or hood != "pediment" else "flat", stone)
		if o.has("shut"):
			shutters(q[0], q[1], q[2], q[3], o.shut)
	# ground floor
	if shop.is_empty():
		var gholes: Array = []
		var gw: Array = []
		var base := 0.75
		for c in cols:
			var wx := pitch * (c + 0.5)
			if c == dcol:
				gholes.append([wx - 0.56, wx + 0.56, rise, rise + 2.65])
			else:
				gholes.append([wx - win_w * 0.5, wx + win_w * 0.5, 1.15, 3.05])
				gw.append(wx)
		b.use(o.get("base_layer", "ashlar"), stone.darkened(0.12))
		b.blocks_sun = true
		b.wall(Vector2(0, 0), Vector2(w, 0), 0.0, gh, gholes, 0.18, 0.55)
		b.blocks_sun = false
		for wx in gw:
			sash(wx, 1.15, win_w, 1.90, paint)
			surround(wx, 1.15, win_w, 1.90, "flat", stone)
		if dcol >= 0:
			var dx := pitch * (dcol + 0.5)
			door(dx, rise, 1.12, 2.65, o.get("door_paint", Color("3a1416")))
			porch(dx, rise, 1.12, 2.65, stone)
			if rise > 0.05:
				stoop(dx, 1.9, rise, maxi(2, roundi(rise / 0.16)))
			if o.has("who"):
				door_of(o.who, dx, 0.75 + 0.30 * maxi(2, roundi(rise / 0.16)) if rise > 0.05 else 0.75, rise)
		b.use("ashlar", stone.darkened(0.2))
		if dcol < 0:
			b.sweep(Vector3(0, base - 0.12, 0), Vector3(w, base - 0.12, 0), Vector3(0, 0, 1), [Vector2(0, -0.6), Vector2(0.07, -0.6), Vector2(0.07, 0.06), Vector2(0.03, 0.12), Vector2(0, 0.12)], false)
	else:
		shopfront(w, gh, shop, o)
		if o.has("who"):
			door_of(o.who, shop.get("door", w * 0.5), 0.55, 0.0)
	# string course, corner stones, cornice
	b.use("ashlar", stone)
	b.sweep(Vector3(0, gh - 0.08, 0), Vector3(w, gh - 0.08, 0), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.11, 0.06), Vector2(0.11, 0.14), Vector2(0, 0.20)], false)
	for i in int((top - gh) / 0.62):
		var qw := 0.42 if i % 2 == 0 else 0.28
		for s in [0.0, 1.0]:
			b.box(Vector3(qw * 0.5 if s == 0.0 else w - qw * 0.5, gh + 0.40 + i * 0.62, 0.012), Vector3(qw, 0.56, 0.05), 0.012)
	b.sweep(Vector3(0, top - 0.30, 0), Vector3(w, top - 0.30, 0), Vector3(0, 0, 1),
		[Vector2(0, 0), Vector2(0.06, 0), Vector2(0.06, 0.16), Vector2(0.16, 0.24), Vector2(0.42, 0.34), Vector2(0.46, 0.46), Vector2(0.46, 0.54), Vector2(0, 0.58)])
	var n := int(w / 0.62)
	for i in n:
		b.box(Vector3((i + 0.5) * w / n, top - 0.02, 0.21), Vector3(0.13, 0.18, 0.28), 0.0, Basis.IDENTITY, ["-z", "+y"])
	# the side and back walls, plain
	b.use(layer, tint.darkened(0.15))
	b.blocks_sun = true
	b.wall(Vector2(w, 0), Vector2(w, -depth), 0, top)
	b.wall(Vector2(0, -depth), Vector2(0, 0), 0, top)
	b.wall(Vector2(w, -depth), Vector2(0, -depth), 0, top)
	_roof(str(o.get("roof", "mansard")), w, depth, top + 0.26, layer, tint, stone, paint)
	b.blocks_sun = false
	b.solid(Vector3(w * 0.5, top * 0.5, -depth * 0.5), Vector3(w, top, depth - 0.02))
	# a rain pipe
	if o.get("pipe", true):
		b.use("iron", Color(0.7, 0.72, 0.75))
		b.tube([Vector3(w - 0.16, 0.1, 0.09), Vector3(w - 0.16, top - 0.4, 0.09)], 0.045, 0.045, 7)
		for i in 4:
			b.box(Vector3(w - 0.16, 0.6 + i * (top - 1.4) / 3.0, 0.07), Vector3(0.15, 0.05, 0.13))
	lit = was

## Notes a door: its middle x, how far out one stands, how high its sill is.
func door_of(who: String, x: float, out: float, rise: float) -> void:
	var f := b.xf.basis * Vector3(0, 0, 1)
	doors[who] = [b.xf * Vector3(x, 0, out), atan2(-f.x, -f.z), b.xf * Vector3(x, rise + 1.45, -0.05)]

func _roof(kind: String, w: float, d: float, y: float, layer: String, tint: Color, stone: Color, paint: Color) -> void:
	match kind:
		"mansard":
			var h := 2.3
			var inn := 0.85
			b.use("slate")
			b.quad(Vector3(0, y, 0.10), Vector3(w, y, 0.10), Vector3(w, y + h, -inn), Vector3(0, y + h, -inn))
			b.quad(Vector3(0, y + h, -inn), Vector3(w, y + h, -inn), Vector3(w, y + h + 0.7, -d * 0.5), Vector3(0, y + h + 0.7, -d * 0.5))
			b.quad(Vector3(w, y, -d), Vector3(0, y, -d), Vector3(0, y + h + 0.7, -d * 0.5), Vector3(w, y + h + 0.7, -d * 0.5))
			b.use(layer, tint.darkened(0.15))
			b.poly([Vector3(w, y, 0.10), Vector3(w, y, -d), Vector3(w, y + h + 0.7, -d * 0.5), Vector3(w, y + h, -inn)])
			b.poly([Vector3(0, y, -d), Vector3(0, y, 0.10), Vector3(0, y + h, -inn), Vector3(0, y + h + 0.7, -d * 0.5)])
			var n := maxi(1, int(w / 3.4))
			for i in n:
				_dormer(w * (i + 0.5) / n, y + 0.35, paint)
		"ridge":                                              # plain slates, the ridge along the street: a row of small houses
			var hr := d * 0.36
			b.use("slate")
			b.quad(Vector3(0, y - 0.05, 0.32), Vector3(w, y - 0.05, 0.32), Vector3(w, y + hr, -d * 0.5), Vector3(0, y + hr, -d * 0.5))
			b.quad(Vector3(w, y - 0.05, -d - 0.2), Vector3(0, y - 0.05, -d - 0.2), Vector3(0, y + hr, -d * 0.5), Vector3(w, y + hr, -d * 0.5))
			b.use(layer, tint.darkened(0.15))
			b.poly([Vector3(w, y - 0.26, 0.0), Vector3(w, y - 0.26, -d), Vector3(w, y + hr - 0.05, -d * 0.5)])
			b.poly([Vector3(0, y - 0.26, -d), Vector3(0, y - 0.26, 0.0), Vector3(0, y + hr - 0.05, -d * 0.5)])
		"gable":
			var h2 := w * 0.42
			b.use(layer, tint)
			b.poly([Vector3(0, y - 0.3, 0.02), Vector3(w, y - 0.3, 0.02), Vector3(w * 0.5, y - 0.3 + h2, 0.02)])
			b.poly([Vector3(w, y - 0.3, -d), Vector3(0, y - 0.3, -d), Vector3(w * 0.5, y - 0.3 + h2, -d)])
			b.use("slate")
			var e := 0.35
			var dy := e * h2 / (w * 0.5)
			b.quad(Vector3(-e, y - 0.25 - dy, -d - 0.2), Vector3(-e, y - 0.25 - dy, 0.35), Vector3(w * 0.5, y - 0.25 + h2, 0.35), Vector3(w * 0.5, y - 0.25 + h2, -d - 0.2))
			b.quad(Vector3(w + e, y - 0.25 - dy, 0.35), Vector3(w + e, y - 0.25 - dy, -d - 0.2), Vector3(w * 0.5, y - 0.25 + h2, -d - 0.2), Vector3(w * 0.5, y - 0.25 + h2, 0.35))
			b.use("paintwood", paint)
			for s in [-1.0, 1.0]:
				var ang := atan2(h2, w * 0.5)
				b.box(Vector3(w * 0.5 + s * (w * 0.25 + e * 0.5), y - 0.32 + h2 * 0.5 - dy * 0.5, 0.33), Vector3(sqrt(h2 * h2 + w * w * 0.25) + 0.4, 0.22, 0.05), 0.0, Basis(Vector3(0, 0, 1), -s * ang))
		_:
			b.use(layer, tint)
			b.wall(Vector2(0, 0.02), Vector2(w, 0.02), y, y + 0.95)
			b.wall(Vector2(w, -0.30), Vector2(0, -0.30), y, y + 0.95)
			b.use("ashlar", stone)
			b.box(Vector3(w * 0.5, y + 1.0, -0.14), Vector3(w + 0.1, 0.12, 0.46), 0.02)
			b.use("slate")
			b.quad(Vector3(0, y, -0.3), Vector3(w, y, -0.3), Vector3(w, y + 0.5, -d), Vector3(0, y + 0.5, -d))
	var bs := b.blocks_sun
	b.blocks_sun = false
	chimney(rng.randf_range(0.6, 1.0) if rng.randf() < 0.5 else w - rng.randf_range(0.6, 1.0), y + (2.0 if kind != "parapet" else 0.2), -d * 0.5 + 0.6)
	b.blocks_sun = bs

func _dormer(x: float, y: float, paint: Color) -> void:
	var w := 1.0
	var h := 1.35
	b.use("paintwood", paint.darkened(0.1))
	b.wall(Vector2(x - w * 0.5 - 0.14, 0.02), Vector2(x + w * 0.5 + 0.14, 0.02), y, y + h + 0.2, [[0.14, 0.14 + w, 0.1, 0.1 + h - 0.12]], 0.10, 1.0)
	b.use("slate")
	b.wall(Vector2(x + w * 0.5 + 0.14, 0.02), Vector2(x + w * 0.5 + 0.14, -1.0), y, y + h + 0.2, [], 0.0, 1.0)
	b.wall(Vector2(x - w * 0.5 - 0.14, -1.0), Vector2(x - w * 0.5 - 0.14, 0.02), y, y + h + 0.2, [], 0.0, 1.0)
	var hw := w * 0.5 + 0.26
	b.quad(Vector3(x - hw, y + h + 0.12, -1.2), Vector3(x - hw, y + h + 0.12, 0.18), Vector3(x, y + h + 0.62, 0.18), Vector3(x, y + h + 0.62, -1.2))
	b.quad(Vector3(x + hw, y + h + 0.12, 0.18), Vector3(x + hw, y + h + 0.12, -1.2), Vector3(x, y + h + 0.62, -1.2), Vector3(x, y + h + 0.62, 0.18))
	b.use("paintwood", paint)
	b.poly([Vector3(x - hw, y + h + 0.12, 0.10), Vector3(x + hw, y + h + 0.12, 0.10), Vector3(x, y + h + 0.60, 0.10)])
	var o := b.xf
	b.xf = o * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.02))
	sash(x, y + 0.1, w, h - 0.12, paint, -0.08)
	b.xf = o

func chimney(x: float, y: float, z: float) -> void:
	b.use("brick_red", Color(0.8, 0.74, 0.72))
	b.box(Vector3(x, y + 1.0, z), Vector3(0.75, 3.6, 1.15), 0.0, Basis.IDENTITY, ["-y"])
	b.use("ashlar", STONE.darkened(0.25))
	b.box(Vector3(x, y + 2.85, z), Vector3(0.95, 0.16, 1.35), 0.03)
	b.use("brick_red", Color(1.25, 0.95, 0.8))
	for i in 3:
		b.lathe(Vector3(x, y + 2.92, z + (i - 1) * 0.36), [Vector2(0.13, 0), Vector2(0.10, 0.12), Vector2(0.10, 0.48), Vector2(0.13, 0.52), Vector2(0.13, 0.58), Vector2(0.07, 0.58)], 9)
	if rng.randf() < 0.5:
		smoke.append(b.xf * Vector3(x, y + 3.6, z))

## A timber shop front: s = {"name", "paint", "gold", "awning": [Color, Color], "door": x, "goods": "bread" / "books" / ..., "open": bool}
func shopfront(w: float, gh: float, s: Dictionary, o: Dictionary) -> void:
	var paint: Color = s.get("paint", Color("1f3a2e"))
	var gold: Color = s.get("gold", Color("d9b45a"))
	var dx: float = s.get("door", w * 0.5)
	b.use("ashlar", (o.get("stone", STONE) as Color).darkened(0.12))
	b.blocks_sun = true
	b.wall(Vector2(0, -0.35), Vector2(w, -0.35), 0, gh, [[0.35, w - 0.35, 0.02, gh - 0.75]], 0.0, 0.8)
	b.blocks_sun = false
	var top := gh - 0.78
	b.use("paintwood", paint)
	b.box(Vector3(w * 0.5, top + 0.35, -0.02), Vector3(w, 0.70, 0.36), 0.015)      # fascia
	b.sweep(Vector3(0, top + 0.68, 0.15), Vector3(w, top + 0.68, 0.15), Vector3(0, 0, 1), [Vector2(-0.3, 0), Vector2(0.03, 0), Vector2(0.10, 0.07), Vector2(0.22, 0.10), Vector2(0.22, 0.15), Vector2(-0.3, 0.19)])
	b.box(Vector3(w * 0.5, top + 0.35, 0.165), Vector3(w - 0.9, 0.46, 0.02), 0.008)
	if str(s.get("name", "")) != "":
		var pale: bool = paint.get_luminance() > 0.42 and gold.get_luminance() > 0.42      # gold on cream cannot be read
		sign_text(str(s.name), Vector3(w * 0.5, top + 0.35, 0.185), 0.34, Color(0.23, 0.075, 0.045) if pale else gold)
	var posts: Array[float] = [0.0, w]
	posts.append(dx - 0.62)
	posts.append(dx + 0.62)
	posts.sort()
	for p in posts:
		var px := clampf(p, 0.16, w - 0.16)
		b.box(Vector3(px, top * 0.5, 0.05), Vector3(0.26, top, 0.18), 0.012)
		b.box(Vector3(px, 0.16, 0.08), Vector3(0.32, 0.32, 0.24), 0.02)
		b.box(Vector3(px, top - 0.10, 0.11), Vector3(0.30, 0.22, 0.26), 0.04)
	for i in posts.size() - 1:
		var a := posts[i] + 0.15
		var c := posts[i + 1] - 0.15
		if c - a < 0.4:
			continue
		if absf((a + c) * 0.5 - dx) < 0.2:                       # the door, set back
			var z := -0.55
			b.use("paintwood", paint.darkened(0.15))
			b.wall(Vector2(a, 0.0), Vector2(a, z), 0, top)
			b.wall(Vector2(c, z), Vector2(c, 0.0), 0, top)
			b.box(Vector3(dx, top - 0.05, z * 0.5), Vector3(c - a, 0.1, -z))
			b.box(Vector3(dx, 0.45, z), Vector3(c - a, 0.9, 0.06), 0.008)
			b.box(Vector3(dx, 0.48, z + 0.035), Vector3((c - a) * 0.66, 0.55, 0.03), 0.014)
			for q in [-1.0, 1.0]:
				b.box(Vector3(dx + q * ((c - a) * 0.5 - 0.06), top * 0.5, z), Vector3(0.12, top, 0.07), 0.008)
			b.box(Vector3(dx, 2.25, z), Vector3(c - a, 0.12, 0.07), 0.008)
			b.box(Vector3(dx, 1.0, z), Vector3(c - a, 0.14, 0.075), 0.008)
			glass(Vector3(a + 0.1, 1.05, z), Vector3(c - 0.1, 2.2, z), 1.0 if s.get("open", true) else 0.0, 0.0, 0.0)
			glass(Vector3(a + 0.1, 2.3, z), Vector3(c - 0.1, top - 0.1, z), 1.0 if s.get("open", true) else 0.0, 0.0, 0.0)
			b.use("iron", Color(2.6, 1.9, 0.85))
			b.box(Vector3(c - 0.16, 1.1, z + 0.07), Vector3(0.03, 0.22, 0.03), 0.01)
			b.use("flagstone")
			b.quad(Vector3(a, 0.02, 0.1), Vector3(c, 0.02, 0.1), Vector3(c, 0.02, z), Vector3(a, 0.02, z))
			b.solid(Vector3(dx, 1.5, z - 0.1), Vector3(c - a, 3.0, 0.2))
		else:
			b.use("paintwood", paint)
			b.box(Vector3((a + c) * 0.5, 0.36, 0.0), Vector3(c - a, 0.72, 0.12), 0.01)
			var np := maxi(1, roundi((c - a) / 1.0))
			for j in np:
				b.box(Vector3(a + (c - a) * (j + 0.5) / np, 0.37, 0.065), Vector3((c - a) / np - 0.18, 0.46, 0.03), 0.014)
			b.box(Vector3((a + c) * 0.5, 0.75, 0.05), Vector3(c - a, 0.07, 0.24), 0.012)
			for j in range(1, np):
				b.box(Vector3(a + (c - a) * j / np, (0.78 + top) * 0.5, 0.0), Vector3(0.045, top - 0.78, 0.06), 0.008)
			b.box(Vector3((a + c) * 0.5, top - 0.55, 0.0), Vector3(c - a, 0.05, 0.06), 0.008)
			_goods(str(s.get("goods", "")), a, c, 0.80, -0.30)
			if s.has("goods"):                      # the bay's own sides and top, or the street would show through behind the bars
				b.use("varnish", Color(0.30, 0.19, 0.12))
				for q in [a - 0.02, c + 0.02]:
					b.box(Vector3(q, (0.76 + top) * 0.5, -0.33), Vector3(0.05, top - 0.72, 0.66), 0.0)
				b.box(Vector3((a + c) * 0.5, top + 0.01, -0.33), Vector3(c - a, 0.05, 0.66), 0.0)
			var m := b.mat
			glass(Vector3(a, 0.78, -0.62 if s.has("goods") else 0.0), Vector3(c, top, -0.62 if s.has("goods") else 0.0), 1.0 if s.get("open", true) else 0.0, 0.0, 0.0)
			b.mat = m
	if s.has("awning"):
		awning(0.25, w - 0.25, top + 0.02, 1.35, s.awning[0], s.awning[1])

## Things in a shop window, on a sloping shelf behind the bars.
func _goods(kind: String, a: float, c: float, y: float, z: float) -> void:
	if kind == "":
		return
	b.use("varnish", Color(0.42, 0.27, 0.16))
	b.box(Vector3((a + c) * 0.5, y - 0.02, z), Vector3(c - a, 0.05, 0.55), 0.0)
	b.box(Vector3((a + c) * 0.5, y + 0.50, z - 0.12), Vector3(c - a, 0.03, 0.26), 0.0)
	var x := a + 0.16
	while x < c - 0.12:
		match kind:
			"bread":
				loaf(Vector3(x, y + 0.02, z + 0.10), rng.randf_range(0.85, 1.15))
				loaf(Vector3(x + 0.05, y + 0.53, z - 0.10), rng.randf_range(0.7, 0.95))
				x += 0.33
			"books":
				b.prop(["BookGroup_Small_1", "BookGroup_Small_2", "BookGroup_Small_3", "Book_Stack_1", "Book_Stack_2"][rng.randi() % 5], Vector3(x + 0.05, y + 0.02, z + 0.05), rng.randf_range(-0.2, 0.2))
				b.prop(["BookGroup_Small_1", "BookGroup_Small_2", "BookGroup_Small_3"][rng.randi() % 3], Vector3(x + 0.05, y + 0.53, z - 0.12), 0.0, 0.9)
				x += 0.42
			"bottles":
				bottle(Vector3(x, y + 0.02, z + rng.randf_range(-0.05, 0.12)), rng.randf_range(0.85, 1.1))
				if rng.randf() < 0.7:
					bottle(Vector3(x, y + 0.52, z - 0.12), rng.randf_range(0.8, 1.0))
				else:
					jar(Vector3(x, y + 0.52, z - 0.12))
				x += 0.16
			"cigars":
				cigar_box(Vector3(x + 0.08, y + 0.02, z + 0.05), rng.randf() < 0.6)
				cigar_box(Vector3(x + 0.08, y + 0.53, z - 0.12), false)
				x += 0.36
			"cloth":
				b.use("cloth", [Color("6a2a2c"), Color("2c3f55"), Color("7a6a48"), Color("3a4a38")][rng.randi() % 4])
				b.lathe(Vector3(x + 0.1, y + 0.09, z - 0.15), [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.085, 0.45), Vector2(0, 0.45)], 10, Basis(Vector3(1, 0, 0), PI * 0.5))
				x += 0.24
			_:
				x += 1.0

func loaf(p: Vector3, k: float = 1.0) -> void:
	b.use("sack", Color(1.0, 0.62, 0.32), 0.8)
	b.lathe(p + Vector3(0, 0.055 * k, -0.14 * k), [Vector2(0.0, 0.0), Vector2(0.055 * k, 0.03 * k), Vector2(0.075 * k, 0.14 * k), Vector2(0.055 * k, 0.25 * k), Vector2(0.0, 0.28 * k)], 9, Basis(Vector3(1, 0, 0), PI * 0.5).scaled(Vector3(1, 0.8, 1)))

func cigar_box(p: Vector3, open: bool) -> void:
	b.use("varnish", Color(0.62, 0.34, 0.18))
	b.box(p + Vector3(0, 0.03, 0), Vector3(0.24, 0.06, 0.16), 0.004)
	if open:
		b.box(p + Vector3(0, 0.13, -0.085), Vector3(0.24, 0.16, 0.012), 0.003, Basis(Vector3(1, 0, 0), -0.25))
		b.use("leaves", Color(0.95, 0.62, 0.42), 0.4)
		for i in 7:
			b.tube([p + Vector3(-0.095 + i * 0.032, 0.066, -0.07), p + Vector3(-0.095 + i * 0.032, 0.066, 0.07)], 0.013, 0.012, 6)

## A striped awning from a to c, falling forward; it throws real shade.
func awning(a: float, c: float, y: float, out: float, c1: Color, c2: Color) -> void:
	var n := maxi(4, roundi((c - a) / 0.42))
	var drop := 0.62
	b.blocks_sun = true
	for i in n:
		var x0 := a + (c - a) * i / n
		var x1 := a + (c - a) * (i + 1) / n
		b.use("cloth", c1 if i % 2 == 0 else c2)
		var sag := 0.05
		var p0 := Vector3(0, y + 0.02, 0.18)
		var pm := Vector3(0, y - drop * 0.5 - sag, 0.18 + out * 0.5)
		var p1 := Vector3(0, y - drop, 0.18 + out)
		for pr in [[pm, p0], [p1, pm]]:
			b.quad(Vector3(x0, pr[0].y, pr[0].z), Vector3(x1, pr[0].y, pr[0].z), Vector3(x1, pr[1].y, pr[1].z), Vector3(x0, pr[1].y, pr[1].z), [], 1.0, 0.8)
			b.quad(Vector3(x1, pr[0].y - 0.012, pr[0].z), Vector3(x0, pr[0].y - 0.012, pr[0].z), Vector3(x0, pr[1].y - 0.012, pr[1].z), Vector3(x1, pr[1].y - 0.012, pr[1].z), [], 0.6, 0.6)
		var xm := (x0 + x1) * 0.5
		b.poly([Vector3(x0, p1.y - 0.14, p1.z), Vector3(xm, p1.y - 0.24, p1.z), Vector3(x1, p1.y - 0.14, p1.z), Vector3(x1, p1.y, p1.z), Vector3(x0, p1.y, p1.z)], Vector3(1, 0, 0))
		b.poly([Vector3(x1, p1.y - 0.14, p1.z - 0.01), Vector3(xm, p1.y - 0.24, p1.z - 0.01), Vector3(x0, p1.y - 0.14, p1.z - 0.01), Vector3(x0, p1.y, p1.z - 0.01), Vector3(x1, p1.y, p1.z - 0.01)], Vector3(-1, 0, 0))
	b.blocks_sun = false
	b.use("iron", Color(0.6, 0.6, 0.62))
	for x in [a + 0.05, c - 0.05]:
		b.tube([Vector3(x, y - drop, 0.18 + out), Vector3(x, y - drop - 0.05, 0.16)], 0.014, 0.014, 5)

## A hanging sign on an iron arm. draw(c) builds the picture; text goes under it.
func hanging_sign(x: float, y: float, text: String, paint: Color, gold: Color) -> void:
	b.use("iron", Color(0.5, 0.5, 0.52))
	b.tube([Vector3(x, y, 0), Vector3(x, y, 1.25)], 0.022, 0.018, 6)
	b.tube([Vector3(x, y - 0.55, 0.02), Vector3(x, y - 0.35, 0.25), Vector3(x, y - 0.02, 0.75)], 0.014, 0.012, 6)
	for z in [0.38, 1.12]:
		b.tube([Vector3(x, y, z), Vector3(x, y - 0.14, z)], 0.007, 0.007, 4)
	b.use("paintwood", paint)
	b.box(Vector3(x, y - 0.50, 0.75), Vector3(0.05, 0.72, 0.92), 0.012)
	b.use("paintwood", gold)
	for q in [[0.0, 0.34, 0.86, 0.03], [0.0, -0.34, 0.86, 0.03]]:
		b.box(Vector3(x, y - 0.50 + q[1], 0.75), Vector3(0.062, 0.03, 0.86), 0.004)
	if text.begins_with("@"):
		_emblem(text.substr(1), Vector3(x, y - 0.50, 0.75))
	elif text != "":
		sign_text(text, Vector3(x + 0.036, y - 0.50, 0.75), 0.13, gold, PI * 0.5)
		sign_text(text, Vector3(x - 0.036, y - 0.50, 0.75), 0.13, gold, -PI * 0.5)

## For whoever cannot read: what the house sells, in gold on both sides of the board that hangs out over the pavement.
func _emblem(what: String, c: Vector3) -> void:
	for s in [-1.0, 1.0]:
		var o := c + Vector3(s * 0.030, 0, 0)
		var at := func(u: float, v: float) -> Vector3: return o + Vector3(0, v, u)
		match what:
			"lantern":                                               # it hangs crooked, as over the door
				b.tube([at.call(-0.02, 0.27), at.call(0.05, 0.22), at.call(0.02, 0.15)], 0.012, 0.012, 5)
				b.box(at.call(0.02, 0.13), Vector3(0.016, 0.035, 0.20), 0.0, Basis(Vector3.RIGHT, 0.2))
				b.box(at.call(-0.055, -0.15), Vector3(0.016, 0.035, 0.24), 0.0, Basis(Vector3.RIGHT, 0.2))
				for u in [-0.09, 0.09]:
					b.tube([at.call(0.02 + u, 0.13 - u * 0.2), at.call(-0.055 + u * 1.15, -0.15 - u * 0.2)], 0.011, 0.011, 5)
				b.lathe(at.call(-0.02, -0.03), [Vector2(0, -0.075), Vector2(0.040, -0.03), Vector2(0.026, 0.02), Vector2(0, 0.095)], 8, Basis.from_scale(Vector3(0.3, 1, 1)))
			"pipe":
				b.tube([at.call(0.30, 0.10), at.call(0.12, 0.05), at.call(-0.06, -0.10), at.call(-0.17, -0.13)], 0.016, 0.028, 6)
				b.box(at.call(-0.20, -0.03), Vector3(0.018, 0.21, 0.13), 0.006, Basis(Vector3.RIGHT, 0.10))
				b.box(at.call(-0.21, 0.085), Vector3(0.022, 0.030, 0.155), 0.004, Basis(Vector3.RIGHT, 0.10))
				b.tube([at.call(-0.21, 0.13), at.call(-0.15, 0.18), at.call(-0.22, 0.22), at.call(-0.14, 0.28)], 0.010, 0.004, 5)
			"scissors":
				for k_ in [-1.0, 1.0]:
					b.tube([at.call(k_ * 0.16, 0.27), at.call(-k_ * 0.055, -0.06)], 0.010, 0.020, 5)
					var ring: Array = []
					for i in 11:
						var a := TAU * i / 10.0
						ring.append(at.call(-k_ * 0.105 + cos(a) * 0.062, -0.155 + sin(a) * 0.085))
					b.tube(ring, 0.014, 0.014, 5)
			"loaf":                                                   # a plaited loaf, and an ear of wheat over it
				for i in 5:
					b.lathe(at.call(-0.20 + i * 0.10, -0.12 + 0.035 * (1.0 - absf(i - 2.0) * 0.6)), [Vector2(0, -0.10), Vector2(0.075, -0.05), Vector2(0.085, 0.03), Vector2(0, 0.10)], 8, Basis(Vector3.RIGHT, 0.45) * Basis.from_scale(Vector3(0.22, 1, 1)))
				b.tube([at.call(-0.22, 0.10), at.call(0.24, 0.22)], 0.008, 0.008, 4)
				for i in 6:
					for k_ in [-1.0, 1.0]:
						b.tube([at.call(-0.02 + i * 0.045, 0.152 + i * 0.012), at.call(0.025 + i * 0.045, 0.165 + i * 0.012 + k_ * 0.045)], 0.012, 0.004, 5)

# ---------------------------------------------------------------- the street's furniture

## A cast-iron gas lamp, 3.4 m high; gives its light to turned2_look.gd.
## With an id it is a lamp that has gone out: its flame is a piece of its own, its light is not in the traced grid.
func gas_lamp(p: Vector3, energy: float = 1.0, id: String = "") -> void:
	b.use("iron", Color(0.42, 0.46, 0.45))
	b.lathe(p, [Vector2(0.20, 0), Vector2(0.20, 0.10), Vector2(0.14, 0.16), Vector2(0.13, 0.55), Vector2(0.16, 0.60), Vector2(0.09, 0.68), Vector2(0.06, 0.80), Vector2(0.048, 2.3), Vector2(0.075, 2.36),
		Vector2(0.045, 2.42), Vector2(0.040, 2.80), Vector2(0.10, 2.88), Vector2(0.14, 2.92)], 10)
	b.tube([p + Vector3(-0.32, 2.52, 0), p + Vector3(0.32, 2.52, 0)], 0.016, 0.016, 6)
	lantern(p + Vector3(0, 2.92, 0), 0.17, 0.27, 0.44, id == "")
	b.solid(p + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))
	lamp(p + Vector3(0, 3.12, 0), 1.25 * energy, 9.0)
	if id != "":
		lamps[-1]["id"] = id
		lamps[-1]["later"] = true

## Four panes leaning outwards, a hat and a flame: r0 below, r1 above.
func lantern(p: Vector3, r0: float, r1: float, h: float, lit_: bool = true) -> void:
	b.use("iron", Color(0.42, 0.46, 0.45))
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var d := Vector3(cos(a), 0, sin(a))
		b.tube([p + d * r0, p + d * r1 + Vector3(0, h, 0)], 0.012, 0.012, 4)
	b.lathe(p + Vector3(0, h, 0), [Vector2(r1 * 1.12, 0), Vector2(r1 * 1.12, 0.03), Vector2(r1 * 0.55, h * 0.32), Vector2(r1 * 0.35, h * 0.36), Vector2(r1 * 0.35, h * 0.46), Vector2(0.03, h * 0.54), Vector2(0.03, h * 0.62), Vector2(0, h * 0.66)], 8, Basis(Vector3.UP, PI * 0.125))
	if lit_:
		flame(p + Vector3(0, h * 0.18, 0), h * 0.42)

## A lantern on a wall arm, on the front plane.
func wall_lamp(p: Vector3, energy: float = 0.8, range_: float = 6.0) -> void:
	b.use("iron", Color(0.42, 0.44, 0.44))
	b.box(p + Vector3(0, 0, 0.02), Vector3(0.12, 0.34, 0.04), 0.01)
	b.tube([p + Vector3(0, -0.05, 0.03), p + Vector3(0, 0.12, 0.20), p + Vector3(0, 0.10, 0.36)], 0.014, 0.012, 6)
	lantern(p + Vector3(0, -0.34, 0.36), 0.09, 0.13, 0.30)
	lamp(p + Vector3(0, -0.20, 0.42), energy, range_)

## Spear-topped iron railings from a to c on a stone kerb.
func railings(a: Vector3, c: Vector3, h: float = 1.15, solid: bool = true) -> void:
	var ln := a.distance_to(c)
	var d := (c - a) / ln
	var yaw := atan2(-d.z, d.x)
	b.use("ashlar", STONE.darkened(0.2))
	b.box((a + c) * 0.5 + Vector3(0, 0.10, 0), Vector3(ln, 0.20, 0.24), 0.02, Basis(Vector3.UP, yaw))
	b.use("iron", Color(0.36, 0.38, 0.40))
	var thick := 1.35 if h > 1.6 else 1.0                    # a tall fence has stouter bars
	for y in [0.32, h - 0.12]:
		b.box((a + c) * 0.5 + Vector3(0, y, 0), Vector3(ln, 0.028, 0.028) * Vector3(1, thick, thick), 0.0, Basis(Vector3.UP, yaw))
	var n := int(ln / 0.14)
	for i in n + 1:
		var p := a + d * (ln * i / n)
		var big := i % 10 == 0
		var r := (0.020 if big else 0.0095) * thick
		b.lathe(p + Vector3(0, 0.2, 0), [Vector2(r, 0), Vector2(r, h - 0.2), Vector2(r * 2.1, h - 0.17), Vector2(0, h - 0.03 if not big else h + 0.02)], 5 if not big else 7)
	if solid:
		b.solid((a + c) * 0.5 + Vector3(0, 0.8, 0), Vector3(ln, 1.6, 0.2), yaw, true)

func bollard(p: Vector3) -> void:
	b.use("iron", Color(0.40, 0.42, 0.44))
	b.lathe(p, [Vector2(0.13, 0), Vector2(0.13, 0.08), Vector2(0.09, 0.12), Vector2(0.08, 0.68), Vector2(0.11, 0.72), Vector2(0.11, 0.76), Vector2(0.06, 0.86), Vector2(0, 0.90)], 9)
	b.solid(p + Vector3(0, 0.45, 0), Vector3(0.24, 0.9, 0.24))

func bench(p: Vector3, yaw: float) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("varnish", Color(0.36, 0.26, 0.17))
	for i in 4:
		b.box(Vector3(0, 0.46, -0.16 + i * 0.115), Vector3(1.7, 0.035, 0.09), 0.01)
	for i in 3:
		b.box(Vector3(0, 0.62 + i * 0.15, -0.235 - i * 0.03), Vector3(1.7, 0.10, 0.03), 0.01, Basis(Vector3(1, 0, 0), -0.18))
	b.use("iron", Color(0.38, 0.40, 0.42))
	for x in [-0.72, 0.72]:
		b.tube([Vector3(x, 0, 0.24), Vector3(x, 0.30, 0.20), Vector3(x, 0.44, 0.22)], 0.022, 0.018, 6)
		b.tube([Vector3(x, 0, -0.28), Vector3(x, 0.44, -0.20), Vector3(x, 0.98, -0.33)], 0.022, 0.018, 6)
		b.tube([Vector3(x, 0.44, -0.20), Vector3(x, 0.44, 0.22), Vector3(x, 0.66, 0.24), Vector3(x, 0.68, -0.24)], 0.016, 0.016, 6)
	b.solid(Vector3(0, 0.45, -0.05), Vector3(1.7, 0.9, 0.55))
	b.xf = o

## gap: the plant leaves the earth in front (+z) free, as if somebody stood in it.
func planter(p: Vector3, gap: bool = false) -> void:
	b.use("ashlar", STONE.darkened(0.15), 0.6)
	b.lathe(p, [Vector2(0.24, 0), Vector2(0.24, 0.08), Vector2(0.16, 0.14), Vector2(0.20, 0.22), Vector2(0.33, 0.50), Vector2(0.36, 0.52), Vector2(0.36, 0.58), Vector2(0.29, 0.58), Vector2(0.28, 0.50), Vector2(0, 0.50)], 12)
	if gap:
		b.use("dirt", Color(0.62, 0.52, 0.44))
		b.lathe(p + Vector3(0, 0.50, 0), [Vector2(0.285, 0), Vector2(0, 0.03)], 14)
		leaf_ball(p + Vector3(-0.02, 0.92, -0.12), 0.24, 11, 1, Color(0.75, 0.85, 0.7), 0.28)
	else:
		leaf_ball(p + Vector3(0, 0.82, 0), 0.34, 14, 1, Color(0.75, 0.85, 0.7), 0.34)
	b.solid(p + Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 0.6))

# ---------------------------------------------------------------- green things

const CELLS := {"oak": 0, "ivy": 1, "twig": 2, "grass": 3, "fern": 4, "ground": 5, "crow": 6, "smoke": 7}

static func cell_uv(i: int) -> Rect2:
	return Rect2((i % 4) * 0.25 + 0.002, (i / 4) * 0.5 + 0.004, 0.246, 0.492)

## One leaf card: middle, half width vector, half height vector. sway: how much the wind moves it.
func card(p: Vector3, u: Vector3, v: Vector3, cell: int, tint: Color, sway: float = 1.0) -> void:
	var m := b.mat
	b.mat = "leaf"
	b.tint(tint)
	var r := cell_uv(cell)
	b.quad(p - u - v, p + u - v, p + u + v, p - u + v, [Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position], sway, sway)
	b.mat = m

func leaf_ball(p: Vector3, r: float, n: int, cell: int, tint: Color, size: float) -> void:
	for i in n:
		var d := Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized() * r * pow(rng.randf(), 0.45)
		var bs := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU)
		var s := size * rng.randf_range(0.75, 1.25)
		var k := rng.randf_range(0.65, 1.1)
		card(p + d, bs.x * s, bs.y * s, cell, Color(tint.r * k, tint.g * k, tint.b * k), 1.0)

## A town or forest tree grown from the trunk up. leaves 0 bare .. 1 full.
func tree(p: Vector3, h: float, leaves: float = 1.0, tint: Color = Color(1, 1, 1), collide: bool = true, detail: int = 2) -> void:
	b.use("bark", Color(0.95, 0.92, 0.9))
	var r := h * 0.028 + 0.05
	var path: Array = [p - Vector3(0, 0.2, 0)]
	var q := p
	var lean := Vector3(rng.randf_range(-0.10, 0.10), 0, rng.randf_range(-0.10, 0.10))
	for i in 5:
		q += Vector3(rng.randf_range(-0.08, 0.08), 0.09, rng.randf_range(-0.08, 0.08)) * h + lean * h * 0.06
		path.append(q)
	b.lathe(p - Vector3(0, 0.1, 0), [Vector2(r * 2.3, 0), Vector2(r * 1.55, 0.16), Vector2(r * 1.16, 0.45), Vector2(r * 0.9, 0.9)], 8)
	b.tube(path, r, r * 0.62, 8)
	for i in 4 + detail:
		var a := TAU * i / float(4 + detail) + rng.randf_range(-0.4, 0.4)
		var k := rng.randi_range(3, 5)
		_branch(path[k], Vector3(cos(a), rng.randf_range(0.5, 1.2), sin(a)).normalized(), h * rng.randf_range(0.30, 0.44), r * 0.46, detail, leaves, tint, h)
	_branch(q, Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)).normalized(), h * 0.42, r * 0.55, detail, leaves, tint, h)
	if collide:
		b.solid(p + Vector3(0, 1.5, 0), Vector3(r * 2.4, 3.0, r * 2.4))

func _branch(p: Vector3, d: Vector3, ln: float, r: float, depth: int, leaves: float, tint: Color, h: float) -> void:
	var path: Array = [p]
	var q := p
	for i in 3:
		d = (d + Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.05, 0.22), rng.randf_range(-0.28, 0.28))).normalized()
		q += d * ln / 3.0
		path.append(q)
	b.use("bark", Color(0.85, 0.82, 0.8))
	b.tube(path, r, r * 0.45, 5 if depth > 0 else 4)
	if depth <= 0:
		if leaves > 0.05:
			leaf_ball(q, ln * 0.55, int(ceil(4.0 * leaves)), 0, tint, h * 0.075 + 0.16)
		else:
			for i in 2:
				var s := ln * 0.95
				var side := d.cross(Vector3.UP).normalized().rotated(d, PI * 0.5 * i + rng.randf())
				card(q + d * s * 0.7, side * s, d * s, 2, Color(0.9, 0.9, 0.9), 0.5)
		return
	for i in 2 + (1 if rng.randf() < 0.5 else 0):
		var nd := (d + Vector3(rng.randfn(), rng.randfn() * 0.5 + 0.15, rng.randfn()).normalized() * 0.85).normalized()
		_branch(path[rng.randi_range(2, 3)], nd, ln * rng.randf_range(0.55, 0.78), r * 0.55, depth - 1, leaves, tint, h)

## Wet blood on the ground: a dark, shining patch with small ones round it. q: the builder to draw into.
func splash(q, p: Vector3, r: float, drops: int) -> void:
	q.use("porcelain", Color(0.115, 0.006, 0.007))
	var own := RandomNumberGenerator.new()                  # (not the kit's: nothing else in the place moves for it)
	own.seed = int(absf(p.x * 131.0 + p.z * 977.0) * 10.0) + drops
	for d in drops + 1:
		var rr := r if d == 0 else r * own.randf_range(0.10, 0.30)
		var t := own.randf() * TAU
		var at := p + (Vector3.ZERO if d == 0 else Vector3(cos(t), 0, sin(t)) * r * own.randf_range(1.15, 2.1)) + Vector3(0, 0.0012 * d, 0)
		var pts: Array = []
		var seg := 20 if d == 0 else 9
		for i in seg:
			var u := -TAU * i / seg
			pts.append(at + Vector3(cos(u), 0, sin(u)) * rr * (1.0 + (0.13 if d == 0 else 0.05) * sin(u * 3.0 + p.x * 5.0) + (0.07 if d == 0 else 0.02) * sin(u * 5.0 + 1.0 + d)))
		if d > 0:
			q.poly(pts)
			continue
		for i in seg:                                       # (from the middle: its edge goes in and out)
			q.poly([at, pts[i], pts[(i + 1) % seg]])

## Ivy over a wall patch (a, b along the wall, both on the front plane z = 0).
func ivy(x0: float, x1: float, y0: float, y1: float, z: float = 0.03, dense: float = 1.0) -> void:
	var n := int((x1 - x0) * (y1 - y0) * 7.0 * dense)
	for i in n:
		var u := rng.randf()
		var v := pow(rng.randf(), 1.25)
		var p := Vector3(lerpf(x0, x1, u), lerpf(y0, y1, v * (0.75 + 0.25 * sin(u * 9.0 + x0))), z + rng.randf() * 0.10)
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.20, 0.36)
		var k := rng.randf_range(0.55, 1.05)
		var tilt := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.5, 0.1), 1).normalized()
		var side := Vector3.UP.cross(tilt).normalized().rotated(tilt, a)
		card(p, side * s, tilt.cross(side) * s, 1, Color(k, k * 1.05, k), 0.35)

func grass(p: Vector3, size: float, cell: int = 3, tint: Color = Color(0.8, 0.8, 0.75)) -> void:
	var a := rng.randf() * PI
	for i in 2:
		var u := Vector3(cos(a + PI * 0.5 * i), 0, sin(a + PI * 0.5 * i)) * size * 0.5
		var m := b.mat
		b.mat = "leaf"
		b.tint(tint)
		var r := cell_uv(cell)
		var up := Vector3(0, size * 0.85, 0)
		b.quad(p - u, p + u, p + u + up, p - u + up, [Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position], 0.0, 0.9)
		b.mat = m

func fallen(p: Vector3, size: float) -> void:
	var a := rng.randf() * TAU
	var u := Vector3(cos(a), 0, sin(a)) * size * 0.5
	var v := Vector3(sin(a), 0, -cos(a)) * size * 0.5
	card(p + Vector3(0, 0.012 + rng.randf() * 0.01, 0), u, v, 5, Color(0.9, 0.86, 0.8), 0.0)

# ---------------------------------------------------------------- rooms

## Walls round a room, looking inwards. holes: {"n": [[from, to, bottom, top]...], "e", "s", "w"}, measured
## clockwise (n from the west, e from the north, s from the east, w from the south).
## o: low / up = [layer, tint] under and over the dado rail (dado = its height, 0 none), skirt, cornice Color, ceiling [layer, tint], floor [layer, tint], skip "n".."w"
func room(x0: float, z0: float, x1: float, z1: float, y: float, h: float, holes: Dictionary, o: Dictionary) -> void:
	var sides := {"n": [Vector2(x0, z0), Vector2(x1, z0)], "e": [Vector2(x1, z0), Vector2(x1, z1)], "s": [Vector2(x1, z1), Vector2(x0, z1)], "w": [Vector2(x0, z1), Vector2(x0, z0)]}
	var dado: float = o.get("dado", 0.95)
	var up: Array = o.get("up", ["damask", Color("4a6a66")])
	var low: Array = o.get("low", ["varnish", Color(0.36, 0.24, 0.15)])
	var wood: Color = o.get("wood", Color(0.34, 0.22, 0.14))
	var t: float = o.get("thick", 0.14)
	rooms.append([Rect2(x0, z0, x1 - x0, z1 - z0), y, h, b.xf])
	for k in sides:
		if k in str(o.get("skip", "")):
			continue
		var a: Vector2 = sides[k][0]
		var c: Vector2 = sides[k][1]
		var ln := a.distance_to(c)
		var d := (c - a) / ln
		var hs: Array = holes.get(k, [])
		walls.append([a, c, y, h, hs, b.xf])
		if dado > 0.0:
			var lo: Array = []
			var hi: Array = []
			for q in hs:
				if q[2] < dado:
					lo.append([q[0], q[1], q[2], minf(q[3], dado)])
				if q[3] > dado:
					hi.append([q[0], q[1], maxf(0.0, q[2] - dado), q[3] - dado])
			b.use(low[0], low[1])
			b.wall(a, c, y, y + dado, lo, t, 0.6)
			b.use(up[0], up[1])
			b.wall(a, c, y + dado, y + h, hi, t, 1.0)
		else:
			b.use(up[0], up[1])
			b.wall(a, c, y, y + h, hs, t, 0.65)
		# skirting, dado rail, cornice: broken at the holes
		var inw := Vector3(-d.y, 0, d.x)
		for r in [[0.0, o.get("skirt", 0.20), 0.028, 0.0, true], [dado - 0.03, 0.07, 0.035, dado, dado > 0.0], [h - 0.17, 0.17, 0.14, h, true]]:
			if not r[4]:
				continue
			var cuts: Array = []
			for q in hs:
				if q[2] < r[0] + 0.02 and q[3] > r[0] + r[1] or (q[2] < r[0] + r[1] and q[3] > r[0] + 0.01):
					cuts.append([q[0] - 0.10, q[1] + 0.10])
			cuts.sort_custom(func(m, n): return m[0] < n[0])
			cuts.append([ln, ln])
			var s := 0.0
			for q in cuts:
				if q[0] - s > 0.03:
					var pa := Vector3(a.x + d.x * s, y + r[0], a.y + d.y * s)
					var pb := Vector3(a.x + d.x * q[0], y + r[0], a.y + d.y * q[0])
					if r[2] > 0.1:
						b.use("limewash", o.get("cornice", Color(0.95, 0.92, 0.85)))
						b.sweep(pa, pb, inw, [Vector2(0, 0), Vector2(0.03, 0.0), Vector2(0.05, 0.06), Vector2(0.12, 0.11), Vector2(0.14, 0.17)], false)
					else:
						b.use("varnish", wood)
						b.sweep(pa, pb, inw, [Vector2(0, 0), Vector2(r[2], 0), Vector2(r[2], r[1] * 0.75), Vector2(r[2] * 0.4, r[1]), Vector2(0, r[1])], true)
				s = maxf(s, q[1])
		if o.get("solid", true):
			_wall_solids(a, c, y, h, hs)
	if o.has("floor"):
		b.use(o.floor[0], o.floor[1])
		b.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0))
	if o.has("ceiling"):
		b.use(o.ceiling[0], o.ceiling[1])
		b.quad(Vector3(x0, y + h, z0), Vector3(x1, y + h, z0), Vector3(x1, y + h, z1), Vector3(x0, y + h, z1))
		b.solid(Vector3((x0 + x1) * 0.5, y + h + 0.06, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.12, z1 - z0))      # (the camera stays in the room)

## A second skin 9 cm behind every wall with nothing but the street behind it. It is never seen and only throws shadow: a wall is one
## thin sheet, and right behind a thin sheet the sun leaves a bright line along the skirting and in the corners. null = no such wall.
func shade() -> ArrayMesh:
	var v := PackedVector3Array()
	for w in walls:
		var a: Vector2 = w[0]
		var ln: float = a.distance_to(w[1])
		var d: Vector2 = ((w[1] as Vector2) - a) / ln
		var out := Vector2(d.y, -d.x) * 0.09
		var cuts := [0.0, ln]
		for q in w[4]:
			cuts += [clampf(q[0], 0.0, ln), clampf(q[1], 0.0, ln)]
		cuts.sort()
		for i in cuts.size() - 1:
			var s0: float = cuts[i]
			var s1: float = cuts[i + 1]
			if s1 - s0 < 0.01:
				continue
			var mid := (s0 + s1) * 0.5
			if _in_a_room(w[5] * Vector3(a.x + d.x * mid + out.x, w[2] + 0.5, a.y + d.y * mid + out.y)):
				continue
			var ys := [[w[2], w[2] + w[3]]]
			for q in w[4]:
				if q[0] < mid and q[1] > mid:
					ys = [[w[2], w[2] + q[2]], [w[2] + q[3], w[2] + w[3]]]
			# (round the corners it reaches out as far as it stands off)
			var e0 := s0 - (0.09 if i == 0 else 0.0)
			var e1 := s1 + (0.09 if i == cuts.size() - 2 else 0.0)
			var p := a + d * e0 + out
			var r := a + d * e1 + out
			for y in ys:
				if y[1] - y[0] < 0.01:
					continue
				var c := [Vector3(p.x, y[0], p.y), Vector3(r.x, y[0], r.y), Vector3(r.x, y[1], r.y), Vector3(p.x, y[1], p.y)]
				for n in [0, 1, 2, 0, 2, 3]:
					v.append(w[5] * (c[n] as Vector3))
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _in_a_room(p: Vector3) -> bool:
	for r in rooms:
		var q: Vector3 = (r[3] as Transform3D).affine_inverse() * p
		if (r[0] as Rect2).has_point(Vector2(q.x, q.z)) and q.y > float(r[1]) and q.y < float(r[1]) + float(r[2]):
			return true
	return false

func _wall_solids(a: Vector2, c: Vector2, y: float, h: float, hs: Array) -> void:
	var ln := a.distance_to(c)
	var d := (c - a) / ln
	var yaw := atan2(-d.y, d.x)
	var cuts: Array = []
	for q in hs:
		if q[2] < 0.3:                         # a doorway: open below
			cuts.append([q[0], q[1], q[3]])
	cuts.sort_custom(func(m, n): return m[0] < n[0])
	cuts.append([ln, ln, 0.0])
	var s := 0.0
	var out := Vector2(d.y, -d.x) * 0.1
	for q in cuts:
		if q[0] - s > 0.02:
			var m: Vector2 = a + d * (s + q[0]) * 0.5 + out
			b.solid(Vector3(m.x, y + h * 0.5, m.y), Vector3(q[0] - s, h, 0.2), yaw)
		if q[2] > 0.0:
			var m2: Vector2 = a + d * (q[0] + q[1]) * 0.5 + out
			b.solid(Vector3(m2.x, y + (q[2] + h) * 0.5, m2.y), Vector3(q[1] - q[0], h - q[2], 0.2), yaw)
		s = q[1]

## A wooden frame round an opening of a room, on the plane given by a yaw at its middle bottom.
func casing(p: Vector3, w: float, h: float, yaw: float, wood: Color, bottom: bool = false) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("varnish", wood)
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * (w * 0.5 + 0.045), h * 0.5, 0.012), Vector3(0.11, h, 0.05), 0.012)
		b.box(Vector3(s * (w * 0.5 + 0.045), 0.12 if not bottom else -0.02, 0.018), Vector3(0.13, 0.24 if not bottom else 0.06, 0.065), 0.012)
	b.box(Vector3(0, h + 0.06, 0.014), Vector3(w + 0.24, 0.13, 0.055), 0.012)
	b.box(Vector3(0, h + 0.14, 0.03), Vector3(w + 0.30, 0.04, 0.09), 0.012)
	if bottom:
		b.box(Vector3(0, -0.03, 0.05), Vector3(w + 0.26, 0.05, 0.16), 0.012)
	b.xf = o

## Heavy curtains hanging at both sides of a window (same plane rules as casing).
func drapes(p: Vector3, w: float, h: float, yaw: float, c: Color, open: float = 0.72) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("iron", Color(2.0, 1.5, 0.75))
	b.tube([Vector3(-w * 0.5 - 0.34, h + 0.13, 0.13), Vector3(w * 0.5 + 0.34, h + 0.13, 0.13)], 0.017, 0.017, 7)
	b.use("cloth", c)
	for s in [-1.0, 1.0]:
		var n := 15
		var wide: float = w * 0.5 * (1.0 - open) + 0.36
		var pts: Array = []
		for i in n:
			var t := float(i) / (n - 1)
			pts.append(Vector2(s * (w * 0.5 + 0.30 - wide * t), 0.10 + 0.045 * sin(t * 26.0) + 0.02 * sin(t * 11.0)))
		for i in n - 1:
			var a: Vector2 = pts[i]
			var q: Vector2 = pts[i + 1]
			var pinch: float = 0.55
			var ys: Array[float] = [-0.86, h * 0.36, h + 0.11]
			for j in 2:
				var ka := pinch if j == 0 else 1.0
				var kb := pinch if j == 1 else 1.0
				var edge: float = s * (w * 0.5 + 0.30)
				var f := func(v: Vector2, yy: float, k: float) -> Vector3: return Vector3(edge + (v.x - edge) * k, yy, v.y)
				var kl: float = 0.8 if j == 0 else pinch
				var kh: float = pinch if j == 0 else 1.0
				var A: Vector3 = f.call(a, ys[j], kl)
				var B: Vector3 = f.call(q, ys[j], kl)
				var C: Vector3 = f.call(q, ys[j + 1], kh)
				var D: Vector3 = f.call(a, ys[j + 1], kh)
				if s < 0.0:
					b.quad(A, B, C, D)
					b.quad(B + Vector3(0, 0, -0.01), A + Vector3(0, 0, -0.01), D + Vector3(0, 0, -0.01), C + Vector3(0, 0, -0.01))
				else:
					b.quad(B, A, D, C)
					b.quad(A + Vector3(0, 0, -0.01), B + Vector3(0, 0, -0.01), C + Vector3(0, 0, -0.01), D + Vector3(0, 0, -0.01))
	b.xf = o

## A room door in a doorway: hinge side s (-1 / 1), open angle.
func room_door(p: Vector3, w: float, h: float, yaw: float, wood: Color, open: float = 0.0, s: float = -1.0) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p) * Transform3D(Basis(Vector3.UP, open * s), Vector3(s * w * 0.5, 0, -0.07))
	b.use("varnish", wood)
	var cx := -s * w * 0.5
	b.box(Vector3(cx, h * 0.5, 0), Vector3(w - 0.02, h - 0.01, 0.045), 0.005)
	for f in [1.0, -1.0]:
		for q in [[0.10, 0.42], [0.50, 0.94]]:
			for c in [-1.0, 1.0]:
				b.box(Vector3(cx + c * w * 0.22, h * (q[0] + q[1]) * 0.5, f * 0.022), Vector3(w * 0.32, h * (q[1] - q[0]), 0.018), 0.008)
	b.use("iron", Color(2.4, 1.8, 0.9))
	for f in [1.0, -1.0]:
		b.lathe(Vector3(cx - s * w * 0.40, h * 0.46, f * 0.022), [Vector2(0.024, 0), Vector2(0.010, 0.012), Vector2(0.010, 0.035), Vector2(0.027, 0.05), Vector2(0.022, 0.07), Vector2(0, 0.076)], 9, Basis(Vector3(1, 0, 0), PI * 0.5 * f))
	if open < 0.1:
		b.solid(Vector3(cx, h * 0.5, 0), Vector3(w, h, 0.1))
	b.xf = o

## which: 0 the harbour, 1 the sheds, 2 the bridge, 3 the stones, 4 the house in the vines, 5 the family, 6 the old man
## (the owner's paintings of Turned 2D: layer "paintings", tools/turned2_textures.py).
const CANVAS := [Rect2(0, 0, 0.5, 0.333), Rect2(0.5, 0, 0.5, 0.333), Rect2(0, 0.333, 0.5, 0.333), Rect2(0.5, 0.333, 0.5, 0.333), Rect2(0, 0.666, 0.5, 0.333),
	Rect2(0.5, 0.666, 0.25, 0.333), Rect2(0.75, 0.666, 0.25, 0.333)]

func picture(p: Vector3, w: float, h: float, yaw: float, which: int = 0) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	var dark := which >= 5                 # the portraits hang in black
	for q in [[0.075, 0.050, 0.030, Color(0.20, 0.14, 0.10) if dark else Color(1.10, 0.74, 0.30)], [0.030, 0.026, 0.052, Color(1.15, 0.80, 0.34)], [0.016, 0.0, 0.036, Color(0.55, 0.38, 0.16)]]:
		b.use("varnish", q[3])
		var t: float = q[0]                # its width, how far out it begins, how thick it is
		var e: float = q[1]
		var d: float = q[2]
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * (w * 0.5 + e), 0, d * 0.5), Vector3(t, h + e * 2.0 + t, d), 0.010)
			b.box(Vector3(0, s * (h * 0.5 + e), d * 0.5), Vector3(w + e * 2.0 + t, t, d), 0.010)
	var r: Rect2 = CANVAS[which]
	var a := w / h                         # cut to the frame, not squeezed into it
	var ca := r.size.x / r.size.y
	if a > ca:
		r = r.grow_individual(0, -r.size.y * (1.0 - ca / a) * 0.5, 0, -r.size.y * (1.0 - ca / a) * 0.5)
	else:
		r = r.grow_individual(-r.size.x * (1.0 - a / ca) * 0.5, 0, -r.size.x * (1.0 - a / ca) * 0.5, 0)
	r = r.grow(-0.003)
	b.use("paintings")
	b.quad(Vector3(-w * 0.5, -h * 0.5, 0.012), Vector3(w * 0.5, -h * 0.5, 0.012), Vector3(w * 0.5, h * 0.5, 0.012), Vector3(-w * 0.5, h * 0.5, 0.012),
		[Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position])
	b.xf = o

func rug(x: float, z: float, w: float, d: float, y: float, layer: String = "rug_red", yaw: float = 0.0) -> void:
	var turned := absf(sin(yaw)) > 0.7
	var hw := (d if turned else w) * 0.5
	var hd := (w if turned else d) * 0.5
	rugs.append(Rect2(x - hw, z - hd, hw * 2.0, hd * 2.0))
	b.use(layer)
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y + 0.012, z))
	b.panel(Vector3(-w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, -d * 0.5), Vector3(-w * 0.5, 0, -d * 0.5))
	b.use("cloth", Color(0.82, 0.74, 0.6))
	for s in [-1.0, 1.0]:                # fringes
		for i in int(d / 0.05):
			b.box(Vector3(s * (w * 0.5 + 0.03), -0.004, -d * 0.5 + 0.025 + i * 0.05), Vector3(0.07, 0.006, 0.014), 0.0, Basis.IDENTITY, ["-y", "+x", "-x", "+z", "-z"])
	b.xf = o

## A wing-back armchair or sofa in buttoned cloth (n seats).
func armchair(p: Vector3, yaw: float, c: Color, seats: int = 1) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	var w := 0.62 * seats
	b.use("cloth", c)
	b.box(Vector3(0, 0.30, 0.02), Vector3(w + 0.16, 0.20, 0.66), 0.05)
	for i in seats:
		b.box(Vector3((i - (seats - 1) * 0.5) * 0.62, 0.45, 0.06), Vector3(0.60, 0.16, 0.60), 0.06)
	b.box(Vector3(0, 0.80, -0.30), Vector3(w + 0.10, 0.80, 0.17), 0.07, Basis(Vector3(1, 0, 0), -0.13))
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * (w * 0.5 + 0.09), 0.50, 0.03), Vector3(0.17, 0.40, 0.68), 0.07)
		b.box(Vector3(s * (w * 0.5 + 0.06), 0.92, -0.20), Vector3(0.10, 0.50, 0.24), 0.045, Basis(Vector3(1, 0, 0), -0.13))
	b.use("cloth", c.darkened(0.45))
	for i in seats * 3:
		for j in 2:
			b.box(Vector3((i - (seats * 3 - 1) * 0.5) * 0.205, 0.78 + j * 0.20, -0.205 - j * 0.026), Vector3(0.022, 0.022, 0.012), 0.005)
	b.use("varnish", Color(0.30, 0.18, 0.11))
	for x in [-1.0, 1.0]:
		for z in [-0.26, 0.30]:
			b.lathe(Vector3(x * (w * 0.5 + 0.02), 0, z), [Vector2(0.018, 0), Vector2(0.030, 0.10), Vector2(0.034, 0.20)], 7)
	b.solid(Vector3(0, 0.5, 0), Vector3(w + 0.34, 1.0, 0.75))
	b.xf = o

## Shelves full of things against a wall. kind: books, jars, bottles, cigars. Size w x h, d deep.
func shelves(p: Vector3, yaw: float, w: float, h: float, kind: String, rows: int, wood: Color = Color(0.34, 0.21, 0.13), d: float = 0.30, closed: float = 0.0) -> void:
	var o := b.xf
	b.xf = o * Transform3D(Basis(Vector3.UP, yaw), p)
	b.use("varnish", wood)
	for s in [-1.0, 1.0]:
		b.box(Vector3(s * (w * 0.5 - 0.02), h * 0.5, d * 0.5), Vector3(0.04, h, d), 0.006)
	b.box(Vector3(0, h * 0.5, 0.012), Vector3(w, h, 0.02))
	b.sweep(Vector3(-w * 0.5 - 0.04, h - 0.02, d), Vector3(w * 0.5 + 0.04, h - 0.02, d), Vector3(0, 0, 1), [Vector2(-d, 0), Vector2(0.01, 0), Vector2(0.05, 0.05), Vector2(0.06, 0.09), Vector2(-d, 0.10)])
	b.box(Vector3(0, 0.05, d * 0.5 + 0.01), Vector3(w + 0.02, 0.10, d), 0.008)
	if closed > 0.0:
		b.box(Vector3(0, closed * 0.5 + 0.05, d * 0.5 + 0.02), Vector3(w + 0.02, closed, d + 0.05), 0.01)
		var nd := maxi(2, roundi(w / 0.5))
		for i in nd:
			b.box(Vector3(-w * 0.5 + w * (i + 0.5) / nd, closed * 0.5 + 0.05, d + 0.046), Vector3(w / nd - 0.07, closed - 0.10, 0.02), 0.012)
	var y0 := 0.10 + closed
	var sh := (h - y0 - 0.02) / rows
	for r in rows:
		b.use("varnish", wood)
		b.box(Vector3(0, y0 + sh * r, d * 0.5), Vector3(w - 0.04, 0.026, d - 0.01), 0.004)
		var y := y0 + sh * r + 0.013
		var x := -w * 0.5 + 0.06
		while x < w * 0.5 - 0.10:
			match kind:
				"books":
					if rng.randf() < 0.12:
						b.prop(["Book_Stack_2", "Book_Stack_1", "Candle_2"][rng.randi() % 3], Vector3(x + 0.1, y, d * 0.5), rng.randf() * 6, 0.55)
						x += 0.22
					else:
						var bw := rng.randf_range(0.024, 0.055)
						var bh := minf(sh - 0.05, rng.randf_range(0.19, 0.28))
						b.use("sack" if rng.randf() < 0.2 else "cloth", [Color("4a1c1a"), Color("1f3028"), Color("202c40"), Color("5a4422"), Color("33221a"), Color("6a5a40"), Color("191a1e")][rng.randi() % 7])
						var lean := Basis(Vector3(0, 0, 1), rng.randf_range(-0.03, 0.03) if rng.randf() < 0.9 else 0.18)
						b.box(Vector3(x + bw * 0.5, y + bh * 0.5, d * 0.45), Vector3(bw, bh, 0.17), 0.006, lean)
						b.use("iron", Color(2.4, 1.7, 0.7))
						b.box(Vector3(x + bw * 0.5, y + bh * 0.78, d * 0.45 + 0.086), Vector3(bw * 0.8, 0.007, 0.002))
						b.box(Vector3(x + bw * 0.5, y + bh * 0.24, d * 0.45 + 0.086), Vector3(bw * 0.8, 0.007, 0.002))
						x += bw + 0.002
				"jars":
					jar(Vector3(x + 0.07, y, d * 0.48), rng.randf_range(0.8, 1.1) * minf(1.0, (sh - 0.05) / 0.22))
					x += 0.155
				"bottles":
					bottle(Vector3(x + 0.045, y, d * rng.randf_range(0.35, 0.6)), minf(1.0, (sh - 0.03) / 0.32) * rng.randf_range(0.82, 1.0))
					x += 0.095
				"cigars":
					if rng.randf() < 0.7:
						for q in rng.randi_range(1, 3):
							cigar_box(Vector3(x + 0.13, y + q * 0.062 - 0.062, d * 0.5), false)
						x += 0.27
					else:
						jar(Vector3(x + 0.07, y, d * 0.48), 0.9)
						x += 0.17
				_:
					x += 9.0
	b.solid(Vector3(0, h * 0.5, d * 0.5), Vector3(w, h, d))
	b.xf = o

func jar(p: Vector3, k: float = 1.0) -> void:
	var c: Color = [Color(0.34, 0.05, 0.09), Color(0.28, 0.33, 0.10), Color(0.62, 0.36, 0.08), Color(0.22, 0.07, 0.17), Color(0.55, 0.50, 0.36)][rng.randi() % 5]
	b.use("porcelain", c)
	b.lathe(p, [Vector2(0.05 * k, 0), Vector2(0.056 * k, 0.012), Vector2(0.056 * k, 0.13 * k), Vector2(0.038 * k, 0.155 * k)], 9)
	b.use("sack", Color(0.9, 0.82, 0.66))
	b.lathe(p + Vector3(0, 0.150 * k, 0), [Vector2(0.050 * k, -0.012), Vector2(0.044 * k, 0.012), Vector2(0.020 * k, 0.022), Vector2(0, 0.022)], 9)

func bottle(p: Vector3, k: float = 1.0) -> void:
	var c: Color = [Color(0.05, 0.12, 0.06), Color(0.16, 0.07, 0.02), Color(0.28, 0.16, 0.05), Color(0.06, 0.07, 0.08), Color(0.20, 0.24, 0.22)][rng.randi() % 5]
	b.use("porcelain", c)
	b.lathe(p, [Vector2(0.036 * k, 0), Vector2(0.038 * k, 0.01), Vector2(0.038 * k, 0.17 * k), Vector2(0.014 * k, 0.225 * k), Vector2(0.013 * k, 0.29 * k), Vector2(0.017 * k, 0.295 * k), Vector2(0, 0.30 * k)], 8)
	if rng.randf() < 0.6:
		b.use("sack", Color(1.1, 1.0, 0.82))
		b.lathe(p + Vector3(0, 0.05 * k, 0), [Vector2(0.0388 * k, 0), Vector2(0.0388 * k, 0.07 * k)], 8)

func cup(p: Vector3, full: bool) -> void:
	b.use("porcelain", Color(0.95, 0.93, 0.9))
	b.lathe(p, [Vector2(0.075, 0.004), Vector2(0.078, 0.012), Vector2(0.03, 0.008), Vector2(0.022, 0.012), Vector2(0.036, 0.03), Vector2(0.042, 0.065), Vector2(0.039, 0.065), Vector2(0.034, 0.030), Vector2(0, 0.020)], 14)
	b.tube([p + Vector3(0.040, 0.055, 0), p + Vector3(0.062, 0.050, 0), p + Vector3(0.056, 0.030, 0), p + Vector3(0.036, 0.028, 0)], 0.004, 0.004, 5)
	if full:
		b.use("porcelain", Color(0.10, 0.045, 0.02))
		b.lathe(p + Vector3(0, 0.054, 0), [Vector2(0.038, 0), Vector2(0, 0.0005)], 12)

## An oil lamp: brass foot, glass, flame.
func oil_lamp(p: Vector3, energy: float = 0.7, range_: float = 5.0) -> void:
	b.use("iron", Color(2.2, 1.6, 0.75))
	b.lathe(p, [Vector2(0.075, 0), Vector2(0.075, 0.015), Vector2(0.03, 0.03), Vector2(0.02, 0.09), Vector2(0.05, 0.12), Vector2(0.06, 0.16), Vector2(0.045, 0.19), Vector2(0.028, 0.20), Vector2(0.028, 0.225), Vector2(0, 0.225)], 12)
	flame(p + Vector3(0, 0.225, 0), 0.075)
	lamp(p + Vector3(0, 0.33, 0), energy, range_, Color("ffb460"), "oil")

func candles(p: Vector3, energy: float = 0.5) -> void:
	b.prop("CandleStick_Triple", p)
	for x in [-0.17, 0.0, 0.17]:
		flame(p + Vector3(x, 0.45 + (0.02 if x == 0.0 else 0.0), 0), 0.055)
	lamp(p + Vector3(0, 0.55, 0), energy, 4.0, Color("ffa54e"), "candle")

func fire(p: Vector3, energy: float = 1.4, embers: bool = false) -> void:
	b.use("bark", Color(0.35, 0.28, 0.24))
	for i in 4:
		var a := rng.randf_range(-0.4, 0.4)
		b.tube([p + Vector3(-0.24, 0.07 + i * 0.045, 0.06 * (i % 2) - 0.02), p + Vector3(0.24, 0.07 + i * 0.045 + a * 0.05, 0.06 * ((i + 1) % 2) - 0.02)], 0.045, 0.035, 7)
	if not embers:
		for i in 5:
			flame(p + Vector3(-0.18 + i * 0.09, 0.12, rng.randf_range(-0.05, 0.05)), rng.randf_range(0.26, 0.44))
	lamp(p + Vector3(0, 0.4, 0.25), energy, 6.5 if not embers else 2.0, Color("ff8a3a"), "fire")
