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
const LOOK_KEYS := ["cloth", "metal", "deep", "edge", "robe"]
## What a fight may ask of a figure; a set's clips may have other names (`clips` in set.json: ours -> theirs).
const CLIPS := ["idle", "idle2", "guard", "walk", "run", "jump", "chop", "leap", "slash", "slice", "stab", "chop2", "slice2", "spin2",
	"punch", "kick", "block", "cast", "shoot", "summon", "hit", "hit2", "death", "death2", "cheer", "butt"]
## A clip a set's figures do not have: the first of these they do have is played instead.
const INSTEAD := {
	"idle2": ["idle"], "guard": ["idle"], "run": ["walk"], "jump": ["run", "walk"], "cheer": ["idle"],
	"chop": ["slash"], "leap": ["chop", "slash"], "slice": ["slash", "chop"], "stab": ["slash", "chop"], "slash": ["chop", "punch"],
	"chop2": ["chop", "slash"], "slice2": ["slice", "slash", "chop"], "spin2": ["slice2", "slice", "slash", "chop"],
	"punch": ["slash", "chop"], "kick": ["punch", "slash", "chop"], "butt": ["punch", "slash", "chop"], "block": ["hit", "guard", "idle"],
	"cast": ["cheer", "idle"], "shoot": ["slash", "chop", "punch"], "summon": ["cast", "cheer", "idle"],
	"hit": ["block", "idle"], "hit2": ["hit", "idle"], "death": ["hit"], "death2": ["death", "hit"],
}

## What a rider and his mount play for what a fight asks (a mount without "clips" of its own in set.json): [rider, mount].
const RIDE := {
	"walk": ["ride", "walk"], "run": ["ride", "run"], "jump": ["ride", "jump"],
	"slash": ["ride_slash", "idle"], "stab": ["ride_slash", "idle"], "slice": ["ride_slash", "idle"],
	"chop": ["ride_chop", "idle"], "leap": ["ride_chop", "idle"], "butt": ["ride", "butt"],
	"hit": ["ride_hit", "hit"], "hit2": ["ride_hit", "hit"], "block": ["ride_hit", "hit"],
	"death": ["death2", "death"], "death2": ["death2", "death"], "cheer": ["ride_cheer", "idle2"],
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

## The set's picture for the SETS card: "preview" in set.json, else preview.webp in its folder ("" = it has none;
## tools/look_chess_3d.py <id> --preview makes one).
static func preview(m: Dictionary) -> String:
	var p := str(m.get("dir", "")) + str(m.get("preview", "preview.webp"))
	return p if ResourceLoader.exists(p) else ""

static func _colour(v, fallback: Color) -> Color:
	return Color(str(v)) if v is String and Color.html_is_valid(str(v)) else fallback

static func _vec(v, fallback: Vector3) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	if v is float or v is int:
		return Vector3.ONE * float(v)
	return fallback

## A file of a set; "../basic/horse_anims" is one of another set's.
static func _file(dir: String, name: String, ext: String) -> String:
	return (dir + name + ("" if name.ends_with(ext) else ext)).simplify_path()

## What a manifest says of one piece of one army: its "pieces" entry, and over it the one under "dark".
static func _entry(m: Dictionary, name: String, army: String) -> Dictionary:
	var d: Dictionary = {}
	if m.get("pieces") is Dictionary and m.pieces.get(name) is Dictionary:
		d = (m.pieces[name] as Dictionary).duplicate()
	if army == "dark" and m.get("dark") is Dictionary and m.dark.get("pieces") is Dictionary and m.dark.pieces.get(name) is Dictionary:
		if m.dark.pieces[name].has("model"):       # another figure: it does not take the light one's variants
			d.erase("variants")
		d.merge(m.dark.pieces[name], true)
	return d

## One piece of one army, made whole: the set's own entry (the dark army may have another) over the basic set's.
static func _piece(base: Dictionary, own: Dictionary, name: String, army: String) -> Dictionary:
	var b := _entry(base, name, army)
	var o := _entry(own, name, army)
	var mine: bool = o.has("model")            # else the whole figure is the basic set's, with ITS clips
	var src: Dictionary = own if mine else base
	var d: Dictionary = o if mine else b
	var p := {
		"name": name,
		"scene": _file(str(src.dir), str(d.get("model", name)), ".scn"),
		"scenes": [],                       # the piece's variants ("variants": ["pawn", "pawn_b", ...]); most have one
		"anims": "",
		"clips": {},
		"size": float(d.get("size", b.get("size", 0.45))),
		"tall": float(d.get("tall", 1.0)),
		"idle": str(d.get("idle", "idle")),
		"calm": float(d.get("calm", 0.45)), # how fast it stands still: 1 = as the clip was made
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
		"bolt": o.get("bolt", b.get("bolt", {})),
	}
	for v in (d.variants if d.get("variants") is Array and not d.variants.is_empty() else [d.get("model", name)]):
		p.scenes.append(_file(str(src.dir), str(v), ".scn"))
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
			"at": _vec(m.get("at"), Vector3.ZERO),
			"calm": float(m.get("calm", 0.6)),
			"bone": str(m.get("bone", "")),
			"clips": m.get("clips", RIDE),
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
			for path in p.scenes + [p.anims] + ([p.mount.scene, p.mount.anims] if not p.mount.is_empty() else []):
				if not ResourceLoader.exists(path):
					out.append("%s: %s is missing" % [what, path])
			if not ResourceLoader.exists(p.scene) or not ResourceLoader.exists(p.anims):
				continue
			var lib: AnimationLibrary = load(p.anims)
			if p.mount.is_empty():
				for need in [p.idle, "walk", "death"]:
					if find_clip(lib, p.clips, need) == "":
						out.append("%s: its clips have no \"%s\" (nor anything to play instead)" % [what, need])
			for file in p.scenes:
				if not ResourceLoader.exists(file):
					continue
				var scene: Node = (load(file) as PackedScene).instantiate()
				if scene.find_children("*", "MeshInstance3D", true, false).is_empty():
					out.append("%s: %s has no mesh" % [what, file])
				if scene.find_children("*", "Skeleton3D", true, false).is_empty():
					out.append("%s: %s has no skeleton" % [what, file])
				scene.free()
	for type in NAMES:
		for round in k.fight[type]:
			if not (round is Array) or round.size() != 2 or not ["block", "hit", "kill"].has(str(round[1])):
				out.append("fight %s: a round is [clip, \"block\" | \"hit\" | \"kill\"]" % NAMES[type])
		if not k.fight[type].is_empty() and str(k.fight[type][-1][1]) != "kill":
			out.append("fight %s: the last round must be a \"kill\"" % NAMES[type])
	return out

# ---------- who may use a set ----------
# "unlock" is a list; ANY entry that is met opens the set (owner's work order 2026-12-31):
#   {"type": "free"}
#   {"type": "purchase"}                      a one-time product, `chess_set_<id>` ("sku" names another); subscribers do NOT get sets
#   {"type": "ownsGame", "game": "<id>"}      the player bought that game of ours (not: is a subscriber)
#   {"type": "achievement", "game": "<id>", "flag": "<badge id>"}     earned in another game of ours
#   {"type": "season", "from": "12-01", "to": "01-06"}                 open on those days of every year
# "earnOnly": true takes the purchase entry away. Only sets built on our own games have ownsGame / achievement.
# The facts come from the screen (chess_3d_wardrobe.gd); here is only the rule, so a test can ask it anything:
#   {"items": {sku: true}, "games": {id: true}, "flags": {"<game>/<flag>": true}, "day": "MM-DD", "live": {game id: true}}
const SKU := "chess_set_%s"
const TYPES := ["free", "purchase", "ownsGame", "achievement", "season"]
## Unlocks that stay once given; the others are asked again (a refund, the end of a season, closes the set).
const FOR_GOOD := ["free", "achievement"]

static func sku(m: Dictionary) -> String:
	for e in m.get("unlock", []):
		if e is Dictionary and str(e.get("type", "")) == "purchase":
			return str(e.get("sku", SKU % str(m.id)))
	return SKU % str(m.get("id", ""))

## The unlock list as it counts: known types only, no purchase on an earn-only set.
static func entries(m: Dictionary) -> Array:
	var out: Array = []
	var list = m.get("unlock", [])
	if not list is Array:
		return out
	for e in list:
		if not e is Dictionary or not TYPES.has(str(e.get("type", ""))):
			continue
		if str(e.type) == "purchase" and bool(m.get("earnOnly", false)):
			continue
		out.append(e)
	return out

static func in_season(day: String, from: String, to: String) -> bool:
	if day.length() != 5 or from.length() != 5 or to.length() != 5:
		return false
	return (day >= from and day <= to) if from <= to else (day >= from or day <= to)      # Dec 1 .. Jan 6 runs over the new year

static func met(e: Dictionary, m: Dictionary, facts: Dictionary) -> bool:
	match str(e.get("type", "")):
		"free":
			return true
		"purchase":
			return bool(facts.get("items", {}).get(sku(m), false))
		"ownsGame":
			return bool(facts.get("games", {}).get(str(e.get("game", "")), false))
		"achievement":
			return bool(facts.get("flags", {}).get("%s/%s" % [str(e.get("game", "")), str(e.get("flag", ""))], false))
		"season":
			return in_season(str(facts.get("day", "")), str(e.get("from", "")), str(e.get("to", "")))
	return false

## "" = locked; else the type of the entry that opens the set (one that stays for good comes first).
static func open_by(m: Dictionary, facts: Dictionary) -> String:
	var found := ""
	for e in entries(m):
		if met(e, m, facts):
			if FOR_GOOD.has(str(e.type)):
				return str(e.type)
			if found == "":
				found = str(e.type)
	return found

## A set every player has: nothing to unlock, nothing to keep.
static func is_free(m: Dictionary) -> bool:
	return entries(m).any(func(e): return str(e.type) == "free")

## Does the linked game of an entry count as released (its set line reads "coming soon" if not)?
static func linked_live(e: Dictionary, facts: Dictionary) -> bool:
	return bool(facts.get("live", {}).get(str(e.get("game", "")), false))

## The clip of `lib` to play for what the fight asks (`want`): the set's own name for it, or the nearest it has. "" = none.
static func find_clip(lib: AnimationLibrary, names: Dictionary, want: String) -> String:
	for w in [want] + INSTEAD.get(want, []):
		var c := str(names.get(w, w))
		if lib.has_animation(c):
			return c
	return ""
