extends SceneTree

## Red Mist: the lie of the land. Every post, path, road and prop must be in plain view of the hide: not behind a hill,
## not behind a building that stops bullets. Also times how long a place takes to make.
##   godot --headless --path . --script res://tools/test_red_mist_land.gd

const E = preload("res://scripts/games/red_mist/red_mist_engine.gd")
const Land = preload("res://scripts/games/red_mist/red_mist_land.gd")
var bad := 0

func _init() -> void:
	for loc in E.LOCATIONS:
		var e = E.new()
		var t0 := Time.get_ticks_msec()
		e.reset("survival", 1, 0, 5, loc)
		var lay: Dictionary = E.LAYOUT[loc]
		var hi := -999.0
		for v in e.land.h:
			hi = maxf(hi, v)
		print(loc, "  made in ", Time.get_ticks_msec() - t0, " ms, highest ", snappedf(hi, 0.1), " m, waters ", e.land.waters)
		for p in lay.posts:
			var o := {"x": float(p[0]), "d": float(p[1]), "h": float(p[2])}
			_seen(e, o, 1.75 if float(p[3]) <= 0.0 else 1.75, maxf(0.35, float(p[3]) * 1.8), "post %s" % [p])
		for p in lay.paths:
			var hid := 0
			for k in 21:
				var o := {"x": lerpf(p[0], p[1], k / 20.0), "d": float(p[2]), "h": float(p[3]) if p.size() > 3 else 0.0}
				hid += 0 if _hill(e, o, 0.35) else 1
			if hid > 0:
				bad += 1
				print("  path ", p, " behind a hill at ", hid, " of 21")
		for i in range(1, lay.road.size()):
			for k in 11:
				var o := {"x": lerpf(lay.road[i - 1][0], lay.road[i][0], k / 10.0), "d": lerpf(lay.road[i - 1][1], lay.road[i][1], k / 10.0)}
				if not _hill(e, o, 0.8):
					bad += 1
					print("  road hidden at ", o)
		for r in lay.drums:
			_seen(e, {"x": float(r[0]), "d": float(r[1]), "h": float(r[2]) if r.size() > 2 else 0.0}, 0.8, 0.4, "drum %s" % [r])
		_seen(e, {"x": float(lay.dish[0]), "d": float(lay.dish[1]), "h": float(lay.dish[2])}, 0.6, 0.3, "dish")
	print("LAND ", "OK" if bad == 0 else "%d BAD" % bad)
	quit(0 if bad == 0 else 1)

func _hill(e, o: Dictionary, up: float) -> bool:
	var y: float = e.y_of(o, o.x) - up * E.upm(o.d)
	var g: float = e.land.seen_at(o.x, y, 40.0, float(o.d) - 1.0)
	return g == 0.0 or g >= float(o.d) - 1.01

func _seen(e, o: Dictionary, top: float, low: float, what: String) -> void:
	if not _hill(e, o, low):
		bad += 1
		print("  ", what, " behind a hill")
	for up in [top, (top + low) * 0.5]:
		var u := E.upm(float(o.d))
		var w: Dictionary = e._cover_hit(Vector2(o.x, e.y_of(o, o.x) - float(up) * u), float(o.d), float(o.d))
		if not w.is_empty():
			bad += 1
			print("  ", what, " behind the building at ", w.d)
			return
