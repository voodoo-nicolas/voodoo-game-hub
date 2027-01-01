extends RefCounted

## The land, made on a thread of its own (2026-12-31). Until then PLAY stood still for a minute and more on the owner's
## PC, on every start: it was all sums in one frame. They are the same sums, from the same numbers; only who does them
## and when has changed:
##   - behind the menu (the game's _prep_ahead) or under the loading card: the terrain, its places, the shapes of the
##     ground and the water (the whole land coarse, the squares round the wolf fine), the hills past the edge, and the
##     picture for the map (M);
##   - the game then only makes the nodes, a few milliseconds a frame (world.breath).
## The land never changes, so the first time it is made it is also kept on disk (STORE, about the size of a picture); the
## next start reads it back in under a second. The file names the map and a hash of the scripts that make the land:
## change one of those and it is made afresh, nobody has to remember anything.
## A thread, not a job for the WorkerThreadPool: warm_start.gd asks that pool whether the shaders are done.
## While it runs it has the world's ground functions for itself (world.lt, _wnx, _wny): the game does not run then.

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const T = preload("res://scripts/games/wolf_pack/wolf_pack_terrain.gd")
const Places = preload("res://scripts/games/wolf_pack/wolf_pack_places.gd")
const STORE := "user://wolf_pack_land.bin"
const MAKERS := ["wolf_pack_terrain", "wolf_pack_places", "wolf_pack_world", "wolf_pack_data", "wolf_pack_prep"]
const MAP_W := 480                    # the map's picture, px across

var world                             # wolf_pack_world.gd
var map_raw: Dictionary               # as it stands in wolf_pack_data.gd
var spots: Array = []                 # where the wolf may stand when it is shown (world px)
var autumn := false                   # the open world: its map shows the turned leaves
var t = null                          # the terrain
var coarse := {}                      # square -> [ground arrays, water arrays] ([] = none)
var fine := {}
var rim: Array = []                   # the hills past the edge, arrays
var map_img: Image = null
var season := PackedByteArray()       # world._sea, and the pictures the ground's shader reads
var info_img: Image = null
var coast_img: Image = null
var part := 0.0                       # 0..1 (without the map's picture)
var ready := false                    # everything but the map's picture is there
var over := false                     # the thread has nothing more to do
var halt := false
var _th: Thread = null

func _init(w, raw: Dictionary, at: Array, leaves: bool) -> void:
	world = w
	map_raw = raw
	spots = at
	autumn = leaves

func start() -> void:
	T.halt = false
	_th = Thread.new()
	if OS.has_feature("web") or _th.start(run) != OK:
		_th = null
		run()

## Waits for it. `cut` = it is not wanted any more: it stops at the next row.
func join(cut: bool = false) -> void:
	halt = halt or cut
	T.halt = T.halt or cut
	if _th != null:
		_th.wait_to_finish()
		_th = null
	T.halt = false

## Is this the land, with the ground round `at` done?
func fits(raw: Dictionary, at: Vector2) -> bool:
	return raw == map_raw and not halt and at in spots

func run() -> void:
	_run()
	over = true

func _run() -> void:
	var map_d: Dictionary = E.stretched(map_raw)
	var key := _key(map_d)
	var land := {}                     # what goes to the disk
	t = T.made(map_d)
	if t == null:
		land = _read(key)
		if not land.is_empty():
			t = T.restored(map_d, land.t)
			t.places_made = land.places
			t.places_for = map_d.hash()
			world.kept = {"t": t, "coarse": land.coarse, "rim": land.rim, "season": land.season, "map": land.map, "info": land.info, "coast": land.coast}
			land = {}
	var fresh: bool = t == null
	if fresh:
		t = T.get_map(map_d)
		if halt or T.halt:
			return
		land = {"key": key, "t": t.packed()}
	t.set("autumn", autumn)
	part = 0.4
	if bool(map_d.get("poi", false)):
		Places.ready_for(t, map_d)
	if halt or T.halt:
		return
	part = 0.55
	world.land_is(t)
	var n: Vector2i = world.squares()
	var store := {}
	var kept: Dictionary = world.kept
	if kept.get("t") == t:             # from the disk, or made before in this session
		coarse = kept.coarse
		rim = kept.rim
		season = kept.season
		info_img = kept.info
		coast_img = kept.coast
		map_img = kept.map
	else:
		for y in n.y:
			for x in n.x:
				if halt:
					return
				coarse[Vector2i(x, y)] = world.square_arrays(Vector2i(x, y), false, store)
			part = 0.55 + 0.25 * float(y + 1) / float(n.y)
		rim = world.rim_arrays(t, int(map_d.seed))
		if halt:
			return
		season = world.season_bytes(t, map_d)
		info_img = t.info_image()
		coast_img = t.coast_image()
		if halt:
			return
		world.kept = {"t": t, "coarse": coarse, "rim": rim, "season": season, "map": null, "info": info_img, "coast": coast_img}
	part = 0.85
	for at in spots:
		for c in world.fine_round(at):
			if halt:
				return
			if not fine.has(c):
				fine[c] = world.square_arrays(c, true, store)
	part = 1.0
	ready = true
	if map_img == null:
		_map_picture()
		if halt:
			return
		world.kept.map = map_img
	if fresh and autumn:               # the open world; the others are small, and another one each time
		land.merge({"places": t.places_made, "coarse": coarse, "rim": rim, "season": season, "map": map_img, "info": info_img, "coast": coast_img})
		_write(land)

## Which land this is, and who made it.
func _key(map_d: Dictionary) -> String:
	var s := "%d %s %d" % [map_d.hash(), Engine.get_version_info().string, world.land_key()]
	for m in MAKERS:
		for e in [".gdc", ".gd"]:
			var p: String = "res://scripts/games/wolf_pack/" + m + e
			if FileAccess.file_exists(p):
				s += " " + FileAccess.get_md5(p)
				break
	return s.md5_text()

func _read(key: String) -> Dictionary:
	if not autumn or not FileAccess.file_exists(STORE):
		return {}
	var f := FileAccess.open_compressed(STORE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_pascal_string() != key:
		return {}
	var d = f.get_var()
	if f.get_error() != OK or not (d is Dictionary) or not d.has_all(["t", "places", "coarse", "rim", "season", "map", "info", "coast", "end"]):
		return {}
	for k in ["map", "info", "coast"]:
		var q: Array = d[k]
		d[k] = null if q.is_empty() else Image.create_from_data(q[0], q[1], false, q[2], q[3])
	return d

## Into a file of its own first: a start cut off halfway leaves no half land behind.
func _write(d: Dictionary) -> void:
	var key: String = d.key
	for k in ["map", "info", "coast"]:
		var im: Image = d[k]
		d[k] = [] if im == null else [im.get_width(), im.get_height(), im.get_format(), im.get_data()]
	d["end"] = true
	var f := FileAccess.open_compressed(STORE + ".new", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_pascal_string(key)
	f.store_var(d)
	var bad: bool = f.get_error() != OK
	f.close()
	var dir := DirAccess.open("user://")
	if bad or dir == null:
		if dir != null:
			dir.remove(STORE + ".new")
		return
	dir.rename(STORE + ".new", STORE)

## The whole land from above, for the map. It was painted when the map was opened for the first time (a standstill too).
func _map_picture() -> void:
	var ih: int = maxi(8, int(round(MAP_W * float(t.world.y) / float(t.world.x))))
	var img := Image.create(MAP_W, ih, false, Image.FORMAT_RGBA8)
	var stp: float = float(t.world.x) / float(MAP_W)
	for yy in ih:
		if halt:
			return
		for xx in MAP_W:
			img.set_pixel(xx, yy, t.map_color((Vector2(xx, yy) + Vector2(0.5, 0.5)) * stp))
	map_img = img
