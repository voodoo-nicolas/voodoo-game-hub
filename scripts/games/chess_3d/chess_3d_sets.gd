extends RefCounted

## Chess 3D's sets. A set is a folder of DATA, no code: games/chess_3d/sets/<id>/ with `set.json` (its name, how it
## is unlocked, its pieces, fights and sounds) and the baked figures it names (docs/chess_3d/ADD_A_SET.md).
## Anything a set leaves out comes from the basic set: a set may be six new figures and nothing else.
##   all()      the manifests, read once: small text, no models
##   kit(id)    ONE set made whole (every piece of both armies, fights, looks, sounds) for the 3D view; the
##              figures themselves are loaded by chess_3d_figure.gd, and only those of the set in use
##   problems() what is wrong with a set's folder (tools/test_chess_3d.gd -- sets)
## Who may use a set: `open(id, ...)` below (the unlock list; any one entry is enough).

const ROOT := "res://games/chess_3d/sets/"
const BASIC := "basic"
const NAMES := {1: "pawn", 2: "knight", 3: "bishop", 4: "rook", 5: "queen", 6: "king"}
const ARMIES := {1: "light", -1: "dark"}
const LOOK_KEYS := ["cloth", "metal", "deep", "edge"]
## What a fight may ask of a figure; a set's clips may have other names (`clips` in set.json: ours -> theirs).
const CLIPS := ["idle", "idle2", "guard", "walk", "run", "jump", "chop", "leap", "slash", "slice", "stab", "chop2", "slice2", "spin2",
	"punch", "block", "cast", "shoot", "summon", "hit", "hit2", "death", "death2", "cheer", "butt"]
## A clip a set's figures do not have: the first of these they do have is played instead.
const INSTEAD := {
	"idle2": ["idle"], "guard": ["idle"], "run": ["walk"], "jump": ["run", "walk"], "cheer": ["idle"],
	"chop": ["slash"], "leap": ["chop", "slash"], "slice": ["slash", "chop"], "stab": ["slash", "chop"], "slash": ["chop", "punch"],
	"chop2": ["chop", "slash"], "slice2": ["slice", "slash", "chop"], "spin2": ["slice2", "slice", "slash", "chop"],
	"punch": ["slash", "chop"], "butt": ["punch", "slash", "chop"], "block": ["hit", "guard", "idle"],
	"cast": ["cheer", "idle"], "shoot": ["slash", "chop", "punch"], "summon": ["cast", "cheer", "idle"],
	"hit": ["block", "idle"], "hit2": ["hit", "idle"], "death": ["hit"], "death2": ["death", "hit"],
}

## Where sets are looked for (a test adds its own folder).
static var roots: Array = [ROOT]
static var _all: Array = []
static var _read := false

static func reset() -> void:
	_all = []
	_read = false

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

## Every set's manifest, the basic set first, then by "order". Each has "dir" (its folder, with the last slash).
static func all() -> Array:
	if _read:
		return _all
	_read = true
	_all = []
	var seen := {}
	for root in roots:
		for folder in DirAccess.get_directories_at(root):
			var dir := str(root).path_join(folder) + "/"
			var m := _json(dir + "set.json")
			if m.is_empty() or str(m.get("id", "")) != folder or seen.has(folder):
				continue
			seen[folder] = true
			m["dir"] = dir
			_all.append(m)
	_all.sort_custom(func(a, b):
		if (str(a.id) == BASIC) != (str(b.id) == BASIC):
			return str(a.id) == BASIC
		return float(a.get("order", 100)) < float(b.get("order", 100)))
	return _all

static func manifest(id: String) -> Dictionary:
	for m in all():
		if str(m.id) == id:
			return m
	return {}

static func has(id: String) -> bool:
	return not manifest(id).is_empty()

## The set's name or line in the player's language ("name", "name_es"; the data brings its own Spanish).
static func text(m: Dictionary, key: String = "name") -> String:
	var lang := TranslationServer.get_locale().substr(0, 2)
	return str(m.get(key + "_" + lang, m.get(key, "")))

static func _colour(v, fallback: Color) -> Color:
	return Color(str(v)) if v is String and Color.html_is_valid(str(v)) else fallback

static func _vec(v, fallback: Vector3) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	if v is float or v is int:
		return Vector3.ONE * float(v)
	return fallback

static func _file(dir: String, name: String, ext: String) -> String:
	return dir + name + ("" if name.ends_with(ext) else ext)

## One piece of one army, made whole: the set's own entry (the dark army may have another) over the basic set's.
static func _piece(base: Dictionary, own: Dictionary, name: String, army: String) -> Dictionary:
	var b: Dictionary = base.get("pieces", {}).get(name, {})
	var o: Dictionary = {}
	if own.get("pieces") is Dictionary and own.pieces.get(name) is Dictionary:
		o = (own.pieces[name] as Dictionary).duplicate()
	if army == "dark" and own.get("dark") is Dictionary and own.dark.get("pieces") is Dictionary and own.dark.pieces.get(name) is Dictionary:
		o.merge(own.dark.pieces[name], true)
	var mine: bool = o.has("model")            # else the whole figure is the basic set's, with ITS clips
	var src: Dictionary = own if mine else base
	var d: Dictionary = o if mine else b
	var p := {
		"name": name,
		"scene": _file(str(src.dir), str(d.get("model", name)), ".scn"),
		"anims": "",
		"clips": {},
		"size": float(d.get("size", b.get("size", 0.45))),
		"idle": str(d.get("idle", "idle")),
		"room": float(d.get("room", b.get("room", 0.41))),
		"height": float(d.get("height", b.get("height", 1.1))),
		"ranged": bool(o.get("ranged", b.get("ranged", false))),
		"stone": bool(d.get("stone", false)),
		"heavy": bool(o.get("heavy", b.get("heavy", false))),
		"leaps": bool(o.get("leaps", b.get("leaps", false))),
		"quiet": bool(d.get("quiet", false)),
		"guard": str(d.get("guard", "guard")),
		"block": str(d.get("block", "block")),
		"deaths": d.get("deaths", src.get("deaths", ["death"])),
		"mount": {},
	}
	# its clips: the piece's own list, else the set's, else the basic set's (figures on the same skeleton need none of their own)
	var lib: String = str(d.get("anims", src.get("anims", "")))
	p.anims = _file(str(src.dir), lib, ".res") if lib != "" else _file(str(base.dir), str(base.get("anims", "people")), ".res")
	if src.get("clips") is Dictionary:
		p.clips = (src.clips as Dictionary).duplicate()
	if d.get("clips") is Dictionary:
		p.clips.merge(d.clips, true)
	if d.get("mount") is Dictionary:
		var m: Dictionary = d.mount
		p.mount = {
			"scene": _file(str(src.dir), str(m.get("model", "horse")), ".scn"),
			"anims": _file(str(src.dir), str(m.get("anims", "horse_anims")), ".res"),
			"size": _vec(m.get("size"), Vector3.ONE * 0.2),
			"seat": _vec(m.get("seat"), Vector3(0, 0.44, 0)),
			"bone": str(m.get("bone", "")),
			"clips": m.get("clips", {}),
		}
	return p

## The set made whole. An id that is gone gives the basic set.
static func kit(id: String) -> Dictionary:
	var base := manifest(BASIC)
	var own := manifest(id)
	if own.is_empty():
		own = base
	var k := {"id": str(own.id), "dir": str(own.dir), "recolour": bool(own.get("recolour", false)), "pieces": {1: {}, -1: {}},
		"look": {}, "fight": {}, "answer": {}, "signature": {}, "hit": {}, "sfx": {}, "board": {}}
	for army in ARMIES:
		for type in NAMES:
			k.pieces[army][type] = _piece(base, own, NAMES[type], ARMIES[army])
		var lb: Dictionary = base.get("look", {}).get(ARMIES[army], {})
		var lo: Dictionary = own.get("look", {}).get(ARMIES[army], {}) if own.get("look") is Dictionary else {}
		k.look[army] = {}
		for key in LOOK_KEYS:
			k.look[army][key] = _colour(lo.get(key), _colour(lb.get(key), Color.GRAY))
	for type in NAMES:
		var n: String = NAMES[type]
		var f = own.get("fight", {}).get(n) if own.get("fight") is Dictionary else null
		k.fight[type] = f if f is Array and not f.is_empty() else base.get("fight", {}).get(n, [["slash", "kill"]])
		var a = own.get("answer", {}).get(n) if own.get("answer") is Dictionary else null
		k.answer[type] = str(a) if a is String else str(base.get("answer", {}).get(n, ""))
	var sig = own.get("signature", {})
	if sig is Dictionary:
		for pair in sig:               # "queen>rook": the rounds when that one takes that one
			var ends: PackedStringArray = str(pair).split(">")
			if ends.size() == 2 and NAMES.values().has(ends[0]) and NAMES.values().has(ends[1]) and sig[pair] is Array:
				k.signature["%d>%d" % [NAMES.find_key(ends[0]), NAMES.find_key(ends[1])]] = sig[pair]
	k.hit = (base.get("hit", {}) as Dictionary).duplicate()
	if own.get("hit") is Dictionary:
		k.hit.merge(own.hit, true)
	if own.get("sfx") is Dictionary:
		k.sfx = own.sfx
	if own.get("board") is Dictionary:
		for key in own.board:
			k.board[key] = _colour(own.board[key], Color.GRAY)
	return k

## What is wrong with a set's folder, in words (empty = it can go in the game). Loads its figures: for tests.
static func problems(id: String) -> Array:
	var out: Array = []
	var m := manifest(id)
	if m.is_empty():
		return ["no set.json with \"id\": \"%s\" in a folder of that name" % id]
	if text(m) == "":
		out.append("no name")
	if not (m.get("unlock") is Array) or (m.unlock as Array).is_empty():
		out.append("no unlock list (a free set has [{\"type\": \"free\"}])")
	for block in ["pieces", "fight", "answer"]:
		if m.get(block) is Dictionary:
			for n in m[block]:
				if not NAMES.values().has(n):
					out.append("%s: no piece is called \"%s\"" % [block, n])
	var k := kit(id)
	for army in ARMIES:
		for type in NAMES:
			var p: Dictionary = k.pieces[army][type]
			var what := "%s %s" % [ARMIES[army], p.name]
			for path in [p.scene, p.anims] + ([p.mount.scene, p.mount.anims] if not p.mount.is_empty() else []):
				if not ResourceLoader.exists(path):
					out.append("%s: %s is missing" % [what, path])
			if not ResourceLoader.exists(p.scene) or not ResourceLoader.exists(p.anims):
				continue
			var lib: AnimationLibrary = load(p.anims)
			if p.mount.is_empty():
				for need in [p.idle, "walk", "death"]:
					if find_clip(lib, p.clips, need) == "":
						out.append("%s: its clips have no \"%s\" (nor anything to play instead)" % [what, need])
			var scene: Node = (load(p.scene) as PackedScene).instantiate()
			if scene.find_children("*", "MeshInstance3D", true, false).is_empty():
				out.append("%s: %s has no mesh" % [what, p.scene])
			if scene.find_children("*", "Skeleton3D", true, false).is_empty():
				out.append("%s: %s has no skeleton" % [what, p.scene])
			scene.free()
	for type in NAMES:
		for round in k.fight[type]:
			if not (round is Array) or round.size() != 2 or not ["block", "hit", "kill"].has(str(round[1])):
				out.append("fight %s: a round is [clip, \"block\" | \"hit\" | \"kill\"]" % NAMES[type])
		if not k.fight[type].is_empty() and str(k.fight[type][-1][1]) != "kill":
			out.append("fight %s: the last round must be a \"kill\"" % NAMES[type])
	return out

## The clip of `lib` to play for what the fight asks (`want`): the set's own name for it, or the nearest it has. "" = none.
static func find_clip(lib: AnimationLibrary, names: Dictionary, want: String) -> String:
	for w in [want] + INSTEAD.get(want, []):
		var c := str(names.get(w, w))
		if lib.has_animation(c):
			return c
	return ""
