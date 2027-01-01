extends RefCounted

## Turned (3D): the iron hatches between the streets and the sewer (turned2_sewer.gd). One table for everybody: the streets draw a
## lid, the sewer a ladder, turned2_city.gd what A does there, the map its marks.

## id -> [place, where the lid lies, where one faces after climbing out (yaw), where the ladder stands below, the way to its wall (yaw)]
const ALL := {
	"lane": ["street", Vector2(31.9, -13.2), 0.0, Vector2(38.6, -12.0), -PI * 0.5],
	"square": ["street", Vector2(109.0, -12.4), 0.0, Vector2(104.0, -15.3), PI],
	"quay": ["street", Vector2(-22.6, 40.2), PI, Vector2(-40.0, 28.6), PI],
	"mill": ["works", Vector2(46.0, 78.0), 0.0, Vector2(41.4, 80.0), PI * 0.5],
	"garden": ["works", Vector2(101.0, 67.6), PI, Vector2(102.6, 58.0), -PI * 0.5],
	"chapter": ["hill", Vector2(-38.0, -29.0), PI, Vector2(-20.0, -49.4), PI],
	"cloister": ["hill", Vector2(-56.3, -34.1), PI, Vector2(-83.3, -48.0), -PI * 0.5],
	"graves": ["hill", Vector2(46.0, -93.4), 0.0, Vector2(60.0, -89.4), PI],
	"station": ["rail", Vector2(-80.0, 97.4), PI * 0.75, Vector2(-72.0, 121.4), 0.0],
	"gas": ["rail", Vector2(-92.4, 120.6), -PI * 0.5, Vector2(-91.3, 120.0), -PI * 0.5],
	"cinder": ["rail", Vector2(-26.4, 141.0), 0.0, Vector2(-30.0, 145.3), 0.0],
	"harbor": ["harbor", Vector2(36.0, -3.4), 0.0, Vector2(149.3, 66.0), PI * 0.5],
}

static func of(place: String) -> Array:
	return ALL.keys().filter(func(h): return ALL[h][0] == place)

## The lids of a place, and where she stands when she has climbed out.
static func draw(a, b, k) -> void:
	for h in of(a.id):
		var q: Array = ALL[h]
		var y: float = a.ground(Vector3(q[1].x, 0, q[1].y))
		if y < -50.0:
			y = 0.0
		var p := Vector3(q[1].x, y, q[1].y)
		b.xf = Transform3D(Basis(Vector3.UP, 0.3), p)
		b.use("ashlar", Color(0.60, 0.59, 0.56))
		b.lathe(Vector3.ZERO, [Vector2(0.60, 0.0), Vector2(0.58, 0.022), Vector2(0.44, 0.026), Vector2(0.43, 0.012)], 20)
		b.use("iron", Color(0.30, 0.29, 0.28))
		b.lathe(Vector3.ZERO, [Vector2(0.43, 0.012), Vector2(0.42, 0.024), Vector2(0.0, 0.026)], 20)
		b.use("iron", Color(0.52, 0.49, 0.46))
		for r in [0.34, 0.20]:
			b.lathe(Vector3.ZERO, [Vector2(r + 0.018, 0.024), Vector2(r, 0.034), Vector2(r - 0.018, 0.024)], 18)
		for i in 8:
			var t := TAU * i / 8.0
			b.box(Vector3(cos(t) * 0.27, 0.030, sin(t) * 0.27), Vector3(0.10, 0.012, 0.022), 0.0, Basis(Vector3.UP, -t))
		b.xf = Transform3D.IDENTITY
		var yaw: float = q[2]
		a.spawn("hatch_" + h, q[1].x + sin(yaw) * 0.75, q[1].y + cos(yaw) * 0.75, yaw)
