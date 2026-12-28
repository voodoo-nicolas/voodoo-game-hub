extends SceneTree

## Turned (3D): writes the shape of every place for the light tracer (tools/turned2_light.py starts this, headless).
##   ... --script res://tools/turned2_light_dump.gd -- <out dir> [place ...]
## <place>.geo: u32 vertices, u32 triangles, then positions (3 x f32), indices (3 x u32) and 6 bytes a triangle:
## tint r g b, surface layer, kind (0 solid, 1 leaves, 2 window, 3 greenhouse glass, 4 water), window lit 0/1.
## <place>.json: its box and its lamps.

const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const PLACES := {"street": "Town", "works": "Works", "harbor": "Town", "night_road": "Town", "priest_house": "Act2", "greenhouse": "Act2",
	"house": "Rooms", "bar": "Rooms", "cigar_shop": "Rooms", "bakery": "Rooms", "apothecary": "Act3", "church": "Act3",
	"library": "Act4", "institute": "Act4", "sanatorium": "Act4", "mill": "Act4", "hunter_home": "Act4", "vampires": "Act4", "research": "Act4", "devotees": "Act4", "home_a": "Act4", "home_b": "Act4", "home_c": "Act4"}
const PLAN := {"Town": preload("res://scripts/games/turned2/turned2_town.gd"), "Works": preload("res://scripts/games/turned2/turned2_works.gd"), "Rooms": preload("res://scripts/games/turned2/turned2_rooms.gd"),
	"Act2": preload("res://scripts/games/turned2/turned2_act2_rooms.gd"), "Act3": preload("res://scripts/games/turned2/turned2_act3_rooms.gd"),
	"Act4": preload("res://scripts/games/turned2/turned2_act4_rooms.gd")}
const KINDS := {"s": 0, "leaf": 1, "glass": 2, "pane": 3, "water": 4}
const KEPT := ["vine_door", "front_shut"]            # a loose piece that stands there while the place is played in; the others come and go

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var ids: Array = Array(a.slice(1)) if a.size() > 1 else PLACES.keys()
	for id in ids:
		var t := Time.get_ticks_msec()
		var ar := Area.new()
		PLAN[PLACES[id]].new().plan(ar, id)
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		var info := PackedByteArray()
		_take(ar.b, Transform3D.IDENTITY, v, ix, info)
		for n in ar.singles:
			if n in KEPT:
				_take(ar.singles[n][0], ar.singles[n][1], v, ix, info)
		var f := FileAccess.open(a[0].path_join(id + ".geo"), FileAccess.WRITE)
		f.store_32(v.size())
		f.store_32(ix.size() / 3)
		f.store_buffer(v.to_byte_array())
		f.store_buffer(ix.to_byte_array())
		f.store_buffer(info)
		f.close()
		var lamps: Array = []
		for l in ar.k.lamps:
			if l.get("later", false):                                # (a lamp somebody may light: not in the picture yet)
				continue
			var p: Vector3 = l.pos
			var c: Color = l.color.srgb_to_linear()
			lamps.append({"pos": [p.x, p.y, p.z], "color": [c.r, c.g, c.b], "energy": l.energy, "range": l.range, "kind": l.kind})
		var bo: AABB = ar.bounds
		var j := FileAccess.open(a[0].path_join(id + ".json"), FileAccess.WRITE)
		j.store_string(JSON.stringify({"id": id, "indoor": ar.indoor, "lo": [bo.position.x, bo.position.y, bo.position.z],
			"hi": [bo.end.x, bo.end.y, bo.end.z], "lamps": lamps}))
		j.close()
		print("DUMP ", id, " ", ix.size() / 3, " triangles, ", lamps.size(), " lamps, ", Time.get_ticks_msec() - t, " ms")
		ar.free()
	quit()

## The number the light file of a place carries: another one = the place was changed after its light was worked out.
static func mark(id: String) -> int:
	var ar := Area.new()
	PLAN[PLACES[id]].new().plan(ar, id)
	var builds: Array = [ar.b]
	for n in ar.singles:
		if n in KEPT:
			builds.append(ar.singles[n][0])
	var tris := 0
	for b in builds:
		for key in b._parts:
			if KINDS.has(str(key).get_slice("|", 0)):
				tris += b._parts[key].i.size() / 3
	var out := tris * 31 + ar.k.lamps.filter(func(l): return not l.get("later", false)).size()
	ar.free()
	return out

func _take(b, xf: Transform3D, v: PackedVector3Array, ix: PackedInt32Array, info: PackedByteArray) -> void:
	for key in b._parts:
		var kind := str(key).get_slice("|", 0)
		if not KINDS.has(kind):
			continue
		var p = b._parts[key]
		var k := v.size()
		v.append_array(p.v if xf == Transform3D.IDENTITY else xf * (p.v as PackedVector3Array))
		var code: int = KINDS[kind]
		var pi: PackedInt32Array = p.i
		for i in range(0, pi.size(), 3):
			var a: int = pi[i]
			ix.append(k + a)
			ix.append(k + pi[i + 1])
			ix.append(k + pi[i + 2])
			var c: Color = p.c[a]
			info.append(clampi(int(c.r * 100.0), 0, 255))         # (a tint may be brighter than 1: brass)
			info.append(clampi(int(c.g * 100.0), 0, 255))
			info.append(clampi(int(c.b * 100.0), 0, 255))
			info.append(int(p.u2[a].x) if code != 2 else 0)
			info.append(code)
			info.append(1 if code == 2 and c.g > 0.5 else 0)
