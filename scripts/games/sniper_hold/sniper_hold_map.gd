extends Control

## The Hunt: the map of the world the regions are picked on. Outlines drawn by hand from longitude and latitude
## (rough on purpose), the region you look at lit in gold, a trail of hoof prints from the last one to it.

const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const GOLD := Color("ffc857")
const OWNED := Color("6f8a4e")
const SHUT := Color("4a4f45")
const NOBODY := Color("3a4038")

signal picked(i: int)

## region id ("" = nobody's) -> outlines as lon, lat, lon, lat...
const LANDS := {
	"north_america": [
		[-168,66,-162,70,-156,71,-141,70,-128,70,-115,68,-108,68,-95,68,-94,72,-85,70,-82,67,-87,64,-94,61,-94,58,-92,57,-85,55,-82,53,-79,51,-79,55,-77,57,-78,62,-73,62,-69,60,-65,60,-61,56,-56,52,-60,50,-66,50,-65,48,-61,46,-66,44,-70,43,-70,41,-74,40,-76,37,-76,35,-81,31,-80,26,-82,28,-84,30,-90,29,-97,27,-97,22,-94,18,-91,19,-87,21,-88,16,-83,15,-83,10,-79,9,-78,8,-83,8,-86,11,-92,14,-97,16,-105,20,-106,23,-112,29,-114,31,-110,24,-115,29,-118,34,-122,37,-124,42,-124,48,-130,54,-136,58,-146,61,-152,59,-160,55,-163,55,-158,58,-165,61,-162,64],
		[-90,73,-78,73,-67,69,-62,66,-66,62,-73,65,-80,70], [-125,72,-117,75,-105,73,-105,69,-117,70], [-90,81,-65,82,-78,76,-90,77]],
	"south_america": [
		[-78,8,-72,12,-62,10,-52,5,-50,0,-44,-2,-35,-6,-35,-9,-39,-13,-39,-18,-41,-22,-48,-26,-49,-29,-54,-34,-58,-34,-57,-38,-62,-39,-65,-42,-67,-46,-66,-48,-69,-52,-68,-55,-72,-54,-75,-50,-74,-42,-73,-37,-71,-30,-70,-18,-76,-14,-81,-5,-80,-2,-80,1,-77,4]],
	"africa": [
		[-6,36,10,37,11,34,20,31,23,33,32,31,34,28,37,21,43,12,51,12,48,5,42,-2,39,-6,41,-15,35,-20,35,-24,32,-28,27,-34,19,-35,17,-29,12,-18,13,-9,9,-1,9,4,4,6,-8,4,-13,8,-17,14,-16,21,-10,29],
		[49,-12,50,-16,47,-25,44,-24,44,-17]],
	"europe": [
		[-9,43,-2,43.5,-1,46,-5,48,2,51,8,54,8,57,10.5,57.5,10,55,14,54,20,54.5,21,57,24,57,24,59,28,59.5,28,56,31,53,35,51,40,49,38,47,33,46,31,46,28,43,29,41,26,40.5,23,38,21,37,19,41,13,45.5,12,44,18,40,16,38,10,44,3,43,0,40,-2,37,-6,36,-9,37],
		[5,59,5,62,14,68,25,71,30,69.5,30,62,28,60.5,22,60,21,63,25,65.5,22,66,17,61,19,60,16,56.5,13,55.5,11,59,8,58],
		[-5,50,1,51,1,53,-2,56,-3,58.5,-5,58.5,-5,55,-3,53.5,-5,52], [-10,52,-6,52,-6,55,-9,54.5], [-24,65.5,-14,65,-19,63.4,-22,64]],
	"russia": [
		[28,60,30,62,30,69,40,67,44,68.5,54,69,60,69,68,69,70,73,80,73,88,75,104,77.5,113,74,130,71,140,72.5,160,70,178,69,180,66,178,63,170,60,163,60,163,57,157,51,156,57,162,61,155,59,142,59,136,54.5,141,53,140,48,135,43.5,131,43,131,48,127,50,120,53,117,49.5,108,50,98,50.5,87,49,80,51,71,54,61,53.5,60,51,52,51,48,46,47,43,40,43.5,38,47,40,49,35,51,31,53,28,56],
		[142,54,143.5,50,142,46], [55,71,58,75.5,68,77,60,74]],
	"asia": [
		[29,41,36,42,41,41.5,47,43,48,46,52,51,60,51,61,53.5,71,54,80,51,87,49,98,50.5,108,50,117,49.5,120,53,127,50,131,48,131,43,127,39.5,129,36,126,34.5,125,39,121,40.5,118,39,122,37,119,35,122,31,121,28,116,23,108,21.5,106,19,109,13,105,9,100,13,103,3,101,3,98,9,98,16,94,16,91,22,87,21,80,15,80,11,77,8,73,17,72,21,67,25,57,27,50,30,48,29,51,25,56,26,59,22,52,16,43,12.5,39,20,35,28,36,36,28,36.5,26,39],
		[131,32,135,34,140,35.5,141,41,145,43.5,142,45,140,42,140,38.5,136,36,131,34], [95,5,104,-3,105,-6,101,-2], [109,1,117,7,118,1,116,-4,110,-3], [105,-6,114,-7,114,-8.5,106,-7.5], [120,0,125,1,121,-5], [120,18,122,17,126,7,122,7,121,13], [80,9.5,82,7,80,6]],
	"australia": [
		[114,-22,122,-18,129,-15,132,-11,136,-12,136,-15,140,-17.5,142,-11,146,-19,153,-26,150,-37,146,-39,140,-38,136,-34.5,131,-31.5,124,-33,118,-35,115,-34,114,-27],
		[145,-41,148,-41,147,-43.5]],
	"": [[-55,81,-20,80,-20,72,-32,68,-42,60,-50,63,-54,70,-68,76], [131,-1,141,-3,150,-10,141,-9,138,-8], [173,-35,178,-38,175,-41.5,173,-39.5], [172,-41,174,-42,168,-46.5,167,-45]],
}
## Where the mark of a region stands.
const MARK := {"north_america": [-108, 46], "south_america": [-60, -8], "africa": [32, -4], "europe": [12, 48], "russia": [98, 62], "asia": [84, 31], "australia": [134, -25]}

var progress
var at := 0
var from := 0
var walk := 1.0
var t := 0.0
var _w := Rect2()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func choose(i: int) -> void:
	if i != at:
		from = at
		at = i
		walk = 0.0
	queue_redraw()

func _process(dt: float) -> void:
	if is_visible_in_tree():
		t += dt
		walk = minf(walk + dt * 1.4, 1.0)
		queue_redraw()

func _fit() -> void:
	# the world from 170 west to 180 east, 78 north to 56 south
	var k := minf(size.x / 350.0, size.y / 134.0)
	var s := Vector2(350, 134) * k
	_w = Rect2((size - s) * 0.5, s)

func pt(lon: float, lat: float) -> Vector2:
	return _w.position + Vector2((lon + 170.0) / 350.0, (78.0 - lat) / 134.0) * _w.size

func _shape(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, a.size(), 2):
		p.append(pt(a[i], a[i + 1]))
	return p

func mark(id: String) -> Vector2:
	return pt(MARK[id][0], MARK[id][1])

func _draw() -> void:
	if size.x < 20.0:
		return
	_fit()
	var u := _w.size.x / 780.0
	for lat in [-40, -20, 0, 20, 40, 60]:
		draw_line(pt(-170, lat), pt(180, lat), Color(1, 1, 1, 0.07 if lat != 0 else 0.14), 1.5)
	for lon in range(-150, 180, 30):
		draw_line(pt(lon, 78), pt(lon, -56), Color(1, 1, 1, 0.05), 1.5)
	var here: String = Data.REGIONS[at].id
	for id in LANDS:
		var c := NOBODY
		if id == here:
			c = GOLD.lerp(Color.WHITE, 0.12 + 0.10 * sin(t * 2.4))
		elif id != "":
			c = OWNED if progress != null and progress.has_region(id) else SHUT
		for a in LANDS[id]:
			var p := _shape(a)
			if Geometry2D.triangulate_polygon(p).is_empty():
				continue
			draw_colored_polygon(p, c)
			p.append(p[0])
			draw_polyline(p, c.lightened(0.22) if id != here else Color.WHITE, 1.5 * u, true)
	# the prints from the last region to this one
	if from != at:
		var a := mark(Data.REGIONS[from].id)
		var b := mark(here)
		var bend := (a + b) * 0.5 + Vector2(0, -absf(b.x - a.x) * 0.18 - 14.0)
		var n := maxi(5, int(a.distance_to(b) / (20.0 * u)))
		for i in n:
			var k := (i + 0.5) / n
			if k > walk:
				break
			var p := a.lerp(bend, k).lerp(bend.lerp(b, k), k)
			var q := a.lerp(bend, k + 0.02).lerp(bend.lerp(b, k + 0.02), k + 0.02)
			var d := (q - p).normalized()
			_hoof(self, p + d.orthogonal() * (4.0 if i % 2 == 0 else -4.0) * u, d, 5.5 * u, Color(Color("2b1d0c"), 0.9))
	for i in Data.REGIONS.size():
		var r: Dictionary = Data.REGIONS[i]
		var m := mark(r.id)
		if progress != null and not progress.has_region(r.id):
			var c := Color("20170c") if i == at else Color(1, 1, 1, 0.75)   # a padlock
			draw_arc(m + Vector2(0, -4 * u), 5 * u, PI, TAU, 12, c, 2.6 * u)
			draw_rect(Rect2(m + Vector2(-7, -4) * u, Vector2(14, 11) * u), c)
		else:
			var c := Color("2b1d0c") if i == at else GOLD
			draw_circle(m, (6.0 + (1.5 * sin(t * 3.0) if i == at else 0.0)) * u, c)

## One hoof print: two halves pointing along d.
static func _hoof(c: CanvasItem, o: Vector2, d: Vector2, r: float, col: Color) -> void:
	var s := Vector2(-d.y, d.x)
	for k in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([o + d * r + s * k * r * 0.12, o + d * r * 0.4 + s * k * r * 0.62, o - d * r * 0.7 + s * k * r * 0.60, o - d * r * 0.85 + s * k * r * 0.16]), col)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_fit()
		for i in Data.REGIONS.size():
			for a in LANDS[Data.REGIONS[i].id]:
				if Geometry2D.is_point_in_polygon(e.position, _shape(a)):
					picked.emit(i)
					return
