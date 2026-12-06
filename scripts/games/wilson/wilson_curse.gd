extends Control

## Beached Skull mode (2026-12-02): giant spiders that now and then crawl across the bottom of the
## screen, over the island and under the HUD. Art: the owner's Hesperia cave sheet (games/wilson/art/curse/).
## Draws nothing unless `cursed`.

var cursed := false
var _frames: Array = []
var _t := 0.0
var _walkers: Array = []   # [x, dir, speed, y_frac, scale]
var _next := 3.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		var p := "res://games/wilson/art/curse/spider_%d.png" % i
		if ResourceLoader.exists(p):
			_frames.append(load(p))

func _process(dt: float) -> void:
	if not cursed or _frames.is_empty():
		if not _walkers.is_empty():
			_walkers.clear()
			queue_redraw()
		return
	_t += dt
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(9.0, 20.0)
		var dir := 1.0 if randf() < 0.5 else -1.0
		var w := size.x
		_walkers.append([-80.0 if dir > 0 else w + 80.0, dir, randf_range(60.0, 110.0), randf_range(0.82, 0.95), randf_range(0.5, 0.8)])
	for s in _walkers:
		s[0] += s[1] * s[2] * dt
	_walkers = _walkers.filter(func(s): return s[0] > -150.0 and s[0] < size.x + 150.0)
	queue_redraw()

func _draw() -> void:
	if not cursed:
		return
	var k := size.y / 720.0
	for s in _walkers:
		var tex: Texture2D = _frames[int(_t * 10.0 + s[0] * 0.01) % _frames.size()]
		var sz := tex.get_size() * float(s[4]) * k
		var r := Rect2(Vector2(s[0], size.y * float(s[3])) - sz / 2.0, sz)
		if s[1] < 0.0:
			r.size.x = -r.size.x   # the sheet faces left: flip when walking right
			r.position.x += sz.x
		draw_texture_rect(tex, r, false)
