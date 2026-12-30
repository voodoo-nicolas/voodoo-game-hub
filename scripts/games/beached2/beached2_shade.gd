extends RefCounted

## Beached: the shade on the sand, painted into one small picture the sand shader reads (owner 2026-12-30).
## On weak chips the game runs without real shadows (World.quality 2): palms, rocks and camp things floated on a
## plain beach. Here every standing thing leaves a soft dark patch where it touches the ground (always), and, when
## there are no real shadows, the shadow the sun would cast, crown and all. The picture is painted again only when
## the sun has moved a few degrees or something was built or felled: a frame pays for one texture read.
## All stamping is Image.blend_rect (native), never a loop over pixels.

const X0 := -36.0      # the picture's corner and size, in metres
const Z0 := -28.0
const W := 72.0
const H := 42.0
const PX := 7.0        # pixels per metre
const CONTACT := 0.62  # how dark a patch gets where a thing meets the ground
const CAST := 0.72     # how dark a cast shadow is

var tex: ImageTexture
var _img: Image
var _discs := {}       # radius in pixels -> soft disc
var _crowns := {}      # kind -> the star a palm's crown throws

func _init() -> void:
	_img = Image.create(int(W * PX), int(H * PX), false, Image.FORMAT_RGBA8)
	_img.fill(Color.WHITE)
	tex = ImageTexture.create_from_image(_img)

func rect() -> Vector4:
	return Vector4(X0, Z0, 1.0 / W, 1.0 / H)

func _disc(r: int, soft: float) -> Image:
	var key := r * 100 + int(soft * 10.0)
	if not _discs.has(key):
		var g := GradientTexture2D.new()
		g.width = r * 2
		g.height = r * 2
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 1.0 - soft, 1.0 - soft * 0.5, 1.0])
		gr.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 1), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0)])
		g.gradient = gr
		var im := g.get_image()
		im.convert(Image.FORMAT_RGBA8)
		_discs[key] = im
	return _discs[key]

func _stamp(src: Image, at: Vector2, alpha: float) -> void:
	var im := src
	if alpha < 0.995:      # the alpha channel carries the strength
		var key := "%d:%d" % [src.get_instance_id(), int(alpha * 20.0)]
		if not _discs.has(key):
			var c: Image = src.duplicate()
			var b := c.get_data()
			var a := int(alpha * 20.0) / 20.0
			for i in range(3, b.size(), 4):
				b[i] = int(b[i] * a)
			_discs[key] = Image.create_from_data(c.get_width(), c.get_height(), false, Image.FORMAT_RGBA8, b)
		im = _discs[key]
	var p := Vector2((at.x - X0) * PX, (at.y - Z0) * PX) - Vector2(im.get_width(), im.get_height()) / 2.0
	_img.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(p.round()))

## The star of fronds under palm kind `k`, 6.4 m across; `turn` in twelfths of a circle.
func _crown(k: int, turn: int) -> Image:
	var key := k * 12 + posmod(turn, 12)
	if not _crowns.has(key):
		var n := int(6.4 * PX)
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)      # black, see-through
		var rng := RandomNumberGenerator.new()
		rng.seed = 50 + k
		var mid := Vector2(n, n) / 2.0
		im.blend_rect(_disc(6, 0.7), Rect2i(0, 0, 12, 12), Vector2i(mid - Vector2(6, 6)))
		for f in 13:      # each frond = a row of soft dots, widest a third of the way out
			var dir := Vector2.from_angle(f * 2.39996 + rng.randf_range(-0.2, 0.2) + TAU * turn / 12.0)
			var reach := n * 0.5 * rng.randf_range(0.80, 0.96)
			for q in 9:
				var u := (q + 1.0) / 9.0
				var r := maxi(1, int(round(3.4 * sin(PI * pow(u, 0.6)) + 0.4)))
				im.blend_rect(_disc(r, 0.7), Rect2i(0, 0, r * 2, r * 2), Vector2i((mid + dir * reach * u - Vector2(r, r)).round()))
		_crowns[key] = im
	return _crowns[key]

## Paints everything again. `things` = [{"p": Vector2 metres, "r": radius, "h": height}], palms also {"kind", "top":
## Vector2 the crown's offset from the foot, "turn": radians}. `way` = where shadows fall on the ground, metres per metre of height;
## `sun` = 0 (no cast shadows) .. 1.
func paint(things: Array, way: Vector2, sun: float) -> void:
	_img.fill(Color.WHITE)
	for t in things:
		var p: Vector2 = t.p
		if sun > 0.05:
			var s := CAST * sun
			if t.has("kind"):
				var top: Vector2 = p + t.top + way * float(t.h)
				var from := p
				var n := int(from.distance_to(top) / 0.16)
				for i in n:      # the trunk's thin line
					_stamp(_disc(2, 0.5), from.lerp(top, float(i) / n), s * 0.8)
				_stamp(_crown(int(t.kind), int(round(-float(t.turn) * 12.0 / TAU))), top, s)
			else:
				var hh := minf(float(t.h), 5.0)
				var n := clampi(int(way.length() * hh / maxf(float(t.r) * 0.7, 0.12)), 1, 9)
				for i in n:
					var f := float(i + 1) / n
					_stamp(_disc(maxi(2, int(float(t.r) * PX * (1.05 - 0.35 * f))), 0.5), p + way * hh * f * 0.8, 1.0 - pow(1.0 - s, 1.0 / n * 1.6))
		_stamp(_disc(maxi(3, int((float(t.r) * 1.25 + 0.30) * PX)), 0.75), p, CONTACT)
	tex.update(_img)
