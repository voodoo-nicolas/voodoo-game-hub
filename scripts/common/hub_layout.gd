extends RefCounted

## hub_layout.json: what goes where in the hub, editable without an app update (owner
## 2026-12-23, STANDARDS §2 "Layout file"). The file sits beside manifest.json; Catalog reads the
## best of: the live copy on GitHub, user://hub_layout_cache.json, the copy bundled in the app.
## Edit it, run `python tools/hub.py check`, push to master: phones show it within minutes.
##
## {
##   "format": 1,
##   "banner":  ["ink_ninja", {"id": "wilson", "tag": "New", "tag_es": "Nuevo",
##                             "from": "2026-12-24", "until": "2027-01-06"}],
##   "starter": ["solitaire", "sudoku"],              first-launch "Start here" row
##   "home": [                                        Home rows under Continue playing, in order
##     "new", "updated", "favorites",
##     {"id": "together", "title": "Play together", "title_es": "Jugar juntos", "tag": "multiplayer"},
##     {"id": "picks", "title": "Our picks", "title_es": "Nuestra selección", "games": ["chess", "wordle"],
##      "from": "2026-12-24", "until": "2027-01-06"},
##     "category:puzzle",                             one category's row, placed by hand
##     "categories"                                   every other shown category, in rail order
##   ],
##   "category_order": "alpha" | "listed",            rail order: by label, or as listed below
##   "categories": [                                  changes to scripts/hub/categories.gd's list
##     {"id": "sports", "min_games": 3},
##     {"id": "racing", "en": "Racing", "es": "Carreras", "icon": "device-gamepad-2", "art": "arcade"},
##     {"id": "dice", "hidden": true},
##     {"id": "puzzle", "first": ["sudoku", "wordle"]}        these games lead the category
##   ],
##   "also_in": {"chess": ["brain"]}                  a game shown in more categories than its own
## }
## Every part is optional; a missing part keeps the app's built-in behaviour. A row or banner
## entry with "from" / "until" (YYYY-MM-DD, both inclusive, the device's own date) shows only
## then. Titles need EN + ES (lint). Unknown game ids are skipped, never an error on the phone.
## Whatever this file says, a game in development shows only under In development (§2).

const FORMAT := 1
const BUILT_IN_ROWS := ["new", "updated", "favorites", "categories"]
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_"

static func _is_id(s: Variant) -> bool:
	if not (s is String) or s == "":
		return false
	for ch in s:
		if not ID_CHARS.contains(ch):
			return false
	return true

static func _date(v: Variant) -> String:
	var s := str(v) if v is String else ""
	return s if s.length() == 10 and s[4] == "-" and s[7] == "-" else ""

static func _ids(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			if _is_id(x) and not out.has(x):
				out.append(x)
	return out

## The cleaned layout, or {} when `raw` isn't a layout this app understands (a newer "format",
## not an object): the caller then keeps what it had.
static func parse(raw: Variant) -> Dictionary:
	if not (raw is Dictionary) or int(raw.get("format", 0)) != FORMAT:
		return {}
	var out := {"banner": [], "has_banner": raw.get("banner") is Array, "starter": _ids(raw.get("starter")),
		"has_starter": raw.get("starter") is Array, "home": [], "has_home": false, "categories": [],
		"order": "listed" if str(raw.get("category_order", "")) == "listed" else "alpha", "also_in": {}}
	if raw.get("banner") is Array:
		for x in raw.banner:
			var e: Dictionary = {"id": x} if x is String else (x if x is Dictionary else {})
			if _is_id(e.get("id")):
				out.banner.append({"id": str(e.id), "tag": str(e.get("tag", "")), "tag_es": str(e.get("tag_es", "")),
					"from": _date(e.get("from")), "until": _date(e.get("until"))})
	if raw.get("home") is Array:
		var seen := {}
		for x in raw.home:
			var row := _row(x)
			if not row.is_empty() and not seen.has(row.key):
				seen[row.key] = true
				out.home.append(row)
		out.has_home = not out.home.is_empty()
	if raw.get("categories") is Array:
		for x in raw.categories:
			if x is Dictionary and _is_id(x.get("id")):
				var c := {"id": str(x.id)}
				for k in ["en", "es", "es_short", "icon", "art"]:
					if x.get(k) is String and x[k] != "":
						c[k] = str(x[k])
				if x.has("min_games"):
					c["min_games"] = clampi(int(x.min_games), 1, 999)
				if x.has("hidden"):
					c["hidden"] = x.hidden == true
				if x.get("first") is Array:
					c["first"] = _ids(x.first)
				out.categories.append(c)
	if raw.get("also_in") is Dictionary:
		for gid in raw.also_in:
			var cats := _ids(raw.also_in[gid])
			if _is_id(gid) and not cats.is_empty():
				out.also_in[str(gid)] = cats
	return out

## One "home" entry -> {key, title, title_es, games, tag, from, until} or {}.
## key: "new" | "updated" | "favs" | "cats" | "cat:<id>" | "row:<id>".
static func _row(x: Variant) -> Dictionary:
	if x is String:
		if x == "favorites":
			return {"key": "favs"}
		if x == "categories":
			return {"key": "cats"}
		if x == "new" or x == "updated":
			return {"key": x}
		if x.begins_with("category:") and _is_id(x.trim_prefix("category:")):
			return {"key": "cat:" + x.trim_prefix("category:")}
		return {}
	if not (x is Dictionary) or not _is_id(x.get("id")) or str(x.get("title", "")) == "":
		return {}
	var games := _ids(x.get("games"))
	var tag := str(x.get("tag", "")).to_lower()
	if games.is_empty() and tag == "":
		return {}
	return {"key": "row:" + str(x.id), "title": str(x.title), "title_es": str(x.get("title_es", "")),
		"games": games, "tag": tag, "from": _date(x.get("from")), "until": _date(x.get("until"))}

## A banner entry or row is shown on `today` ("YYYY-MM-DD").
static func active(e: Dictionary, today: String) -> bool:
	var from := str(e.get("from", ""))
	var until := str(e.get("until", ""))
	return (from == "" or today >= from) and (until == "" or today <= until)

static func today() -> String:
	return Time.get_date_string_from_system()
