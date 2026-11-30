extends RefCounted

## Word Wheel: the letters of a word sit on a wheel; join them with one swipe to
## spell words and fill the small crossword above. Extra words the letters make
## count as bonus words. Levels: word_wheel_levels.gd (generated from the game's
## own EN / ES word lists by tools/word_wheel/make_levels.py). Pure logic.

const Levels = preload("res://scripts/games/word_wheel/word_wheel_levels.gd")

var lang := "en"
var index := 0
var letters := ""
var words: Array = []        # [word, x, y, dir]
var bonus: Array = []
var found := {}              # word -> true
var bonus_found := {}
var revealed := {}           # Vector2i -> true (hint letters)
var w := 0
var h := 0
var cells := {}              # Vector2i -> letter

static func levels_for(l: String) -> Array:
	return Levels.ES if l == "es" else Levels.EN

static func count(l: String) -> int:
	return levels_for(l).size()

func load_level(l: String, i: int) -> void:
	lang = l
	var all := levels_for(l)
	index = clampi(i, 0, all.size() - 1)
	var lv: Dictionary = all[index]
	letters = str(lv.letters)
	words = lv.words
	bonus = lv.bonus
	found = {}
	bonus_found = {}
	revealed = {}
	cells = {}
	w = 0
	h = 0
	for e in words:
		var word: String = e[0]
		for k in word.length():
			var c := Vector2i(int(e[1]) + (k if int(e[3]) == 0 else 0), int(e[2]) + (k if int(e[3]) == 1 else 0))
			cells[c] = word[k]
			w = maxi(w, c.x + 1)
			h = maxi(h, c.y + 1)

## Shows a cell's letter: found in a word, or revealed by a hint.
func shown(c: Vector2i) -> bool:
	if revealed.has(c):
		return true
	for e in words:
		if found.has(e[0]) and _covers(e, c):
			return true
	return false

static func _covers(e: Array, c: Vector2i) -> bool:
	var word: String = e[0]
	for k in word.length():
		if Vector2i(int(e[1]) + (k if int(e[3]) == 0 else 0), int(e[2]) + (k if int(e[3]) == 1 else 0)) == c:
			return true
	return false

## Returns "found", "bonus", "again" or "no".
func try_word(word: String) -> String:
	word = word.to_upper()
	for e in words:
		if e[0] == word:
			if found.has(word):
				return "again"
			found[word] = true
			return "found"
	if bonus.has(word):
		if bonus_found.has(word):
			return "again"
		bonus_found[word] = true
		return "bonus"
	return "no"

## Reveals one hidden letter (the first unshown cell of the first unfound word).
func hint() -> bool:
	for e in words:
		if found.has(e[0]):
			continue
		var word: String = e[0]
		for k in word.length():
			var c := Vector2i(int(e[1]) + (k if int(e[3]) == 0 else 0), int(e[2]) + (k if int(e[3]) == 1 else 0))
			if not shown(c):
				revealed[c] = true
				_auto_complete()
				return true
	return false

## A word whose every letter is shown counts as found.
func _auto_complete() -> void:
	for e in words:
		if found.has(e[0]):
			continue
		var all := true
		var word: String = e[0]
		for k in word.length():
			if not shown(Vector2i(int(e[1]) + (k if int(e[3]) == 0 else 0), int(e[2]) + (k if int(e[3]) == 1 else 0))):
				all = false
		if all:
			found[e[0]] = true

func done() -> bool:
	return found.size() == words.size()

func to_dict() -> Dictionary:
	var rv: Array = []
	for c in revealed:
		rv.append([c.x, c.y])
	return {"lang": lang, "index": index, "found": found.keys(), "bonus": bonus_found.keys(), "revealed": rv}

func from_dict(d: Dictionary) -> void:
	load_level(str(d.get("lang", "en")), int(d.get("index", 0)))
	for k in d.get("found", []):
		found[str(k)] = true
	for k in d.get("bonus", []):
		bonus_found[str(k)] = true
	for c in d.get("revealed", []):
		revealed[Vector2i(int(c[0]), int(c[1]))] = true
