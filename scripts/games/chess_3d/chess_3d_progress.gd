extends RefCounted

## Chess 3D's own copy of Chess's chess_progress.gd (copied 2026-12-31; the two games share no file, no save
## and no cloud name: this one is user://chess_3d_progress.json and the account's "chess_3d").
## What the player has built up in Chess 3D: lesson points and the shop, which lesson boards are solved, the
## daily-lesson streak, a rating from games against the computer, wins by colour, which info panels show,
## and THE SETS THE PLAYER HAS UNLOCKED ("sets", see chess_3d_sets.gd). It is not the game save, so a new
## game never touches it. Device and account copies are merged, never replaced: nothing earned is lost.

const CLOUD_NAME := "chess_3d"
const PATH := "user://chess_3d_progress.json"
const STYLES = preload("res://scripts/games/chess_3d/chess_3d_styles.gd")

## Info panels around the board (⚙ Options → Show). The move list, the bar and the letters start off:
## the 3D board is the picture, and a first game should show it bare.
const PANELS := ["clocks", "captured", "moves", "eval", "coords", "takebacks"]
const PANEL_NAMES := {
	"clocks": "Game clocks",
	"captured": "Captured pieces and material",
	"moves": "Move list",
	"eval": "Evaluation bar",
	"coords": "Coordinates (a-h, 1-8)",
	"takebacks": "Take-backs",
}
const PANEL_OFF := ["moves", "eval", "coords"]

## Points for a solved lesson board (first time), finishing a lesson, the
## daily lesson, and wins against the computer per level.
const POINTS_BOARD := 10
const POINTS_HARD_BOARD := 20
const POINTS_LESSON := 20
const POINTS_DAILY := 30
const POINTS_STREAK_STEP := 5
const POINTS_STREAK_MAX := 10
const POINTS_WIN := [5, 15, 40]

## Ratings: everyone starts at START_RATING; the computer's levels have the
## fixed ratings below (rough guides), and each game against it moves yours.
const START_RATING := 1200
const CPU_RATINGS := [800, 1200, 1600]
const K_FACTOR := 32

var data: Dictionary = {}
## Where it's kept (a test points it elsewhere, so it never touches the real one).
var path: String = PATH

func _init(p_path: String = PATH) -> void:
	path = p_path
	load_file()

func load_file() -> void:
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text) if text != "" else null
	data = parsed if parsed is Dictionary else {}
	for key in ["owned", "solved_list"]:
		if not (data.get(key) is Array):
			data[key] = []
	for key in ["view", "done_lessons", "daily", "sets", "record"]:
		if not (data.get(key) is Dictionary):
			data[key] = {}
	if not data.owned.has("board:wood"):
		data.owned.append("board:wood")
	if not data.owned.has("pieces:staunton"):
		data.owned.append("pieces:staunton")

func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
	# STANDARDS §18: the game's cloud-save node (cloud_save.gd joins "cloud_save").
	var tree := Engine.get_main_loop() as SceneTree
	if tree and path == PATH:
		for n in tree.get_nodes_in_group("cloud_save"):
			if str(n.get("game")) == CLOUD_NAME:
				n.saved()

## How much a copy holds: lessons and boards solved, things owned, sets unlocked, games played.
static func score(d: Dictionary) -> int:
	var n := 0
	for key in ["solved_list", "owned"]:
		if d.get(key) is Array:
			n += (d[key] as Array).size() * (10 if key == "solved_list" else 1)
	if d.get("done_lessons") is Dictionary:
		n += (d.done_lessons as Dictionary).size() * 50
	if d.get("sets") is Dictionary:
		n += (d.sets as Dictionary).size() * 100
	if d.get("record") is Dictionary:
		for k in d.record:
			n += int(d.record[k])
	return n

## Device and account copy made one (cloud_save.gd's merge): the fuller copy is the base, and whatever the
## other one has on top is added: things owned, boards and lessons solved, unlocked sets, the better record.
## An unlocked set is never dropped by a merge; only the server's word that a purchase was refunded locks it
## again (chess_3d_sets.gd).
static func merge(local: Dictionary, cloud: Dictionary) -> Dictionary:
	if cloud.is_empty():
		return local
	if local.is_empty():
		return cloud
	var base: Dictionary = (cloud if score(cloud) > score(local) else local).duplicate(true)
	var other: Dictionary = local if score(cloud) > score(local) else cloud
	for key in ["owned", "solved_list"]:
		var list: Array = base.get(key, []) if base.get(key) is Array else []
		if other.get(key) is Array:
			for v in other[key]:
				if not list.has(v):
					list.append(v)
		base[key] = list
	for key in ["done_lessons", "sets"]:
		var had: Dictionary = base.get(key, {}) if base.get(key) is Dictionary else {}
		if other.get(key) is Dictionary:
			for k in other[key]:
				if not had.has(k):
					had[k] = other[key][k]
		base[key] = had
	var rec: Dictionary = base.get("record", {}) if base.get("record") is Dictionary else {}
	if other.get("record") is Dictionary:
		for k in other.record:
			rec[k] = maxi(int(rec.get(k, 0)), int(other.record[k]))
	base["record"] = rec
	base["earned"] = maxi(int(base.get("earned", 0)), int(other.get("earned", 0)))
	return base

# ---------- points and shop ----------

func points() -> int:
	return int(data.get("points", 0))

func earn(n: int) -> void:
	data["points"] = points() + n
	data["earned"] = int(data.get("earned", 0)) + n
	save()

func owns(kind: String, id: String) -> bool:
	return data.owned.has(kind + ":" + id)

## A subscriber may use every board and piece set (looks only, tier perks 2026-12-24). They are not
## written into "owned": when the subscription ends, what was bought with points stays, the rest goes back.
var all_looks: Callable = Callable()

func can_use(kind: String, id: String) -> bool:
	return owns(kind, id) or (all_looks.is_valid() and bool(all_looks.call()))

## Spends the points and equips it. false if it costs more than the player has.
func buy(kind: String, id: String) -> bool:
	if can_use(kind, id):   # was: owns()
		equip(kind, id)
		return true
	var item: Dictionary = STYLES.board(id) if kind == "board" else STYLES.pieces(id)
	var price := int(item.get("price", 0))
	if price > points():
		return false
	data["points"] = points() - price
	data.owned.append(kind + ":" + id)
	equip(kind, id)
	return true

func equip(kind: String, id: String) -> void:
	data[kind] = id
	save()

func board_id() -> String:
	var id := str(data.get("board", "wood"))
	return id if can_use("board", id) else "wood"

func pieces_id() -> String:
	var id := str(data.get("pieces", "staunton"))
	return id if can_use("pieces", id) else "staunton"

# ---------- lessons ----------

func is_solved(board_key: String) -> bool:
	return data.solved_list.has(board_key)

## Marks a lesson board solved; true the first time.
func mark_solved(board_key: String) -> bool:
	if is_solved(board_key):
		return false
	data.solved_list.append(board_key)
	save()
	return true

func lesson_done(lesson_id: String) -> bool:
	return data.done_lessons.has(lesson_id)

## Marks a whole lesson done; true the first time.
func mark_lesson_done(lesson_id: String) -> bool:
	if lesson_done(lesson_id):
		return false
	data.done_lessons[lesson_id] = true
	save()
	return true

# ---------- daily lesson ----------

## Today's date as "2026-10-24" (the phone's own calendar).
static func today() -> String:
	return Time.get_date_string_from_system()

static func day_number(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(date + "T12:00:00") / 86400)

func daily_done_today() -> bool:
	return str(data.daily.get("done", "")) == today()

## The streak as it stands today: it lapses when yesterday was missed.
func daily_streak() -> int:
	var last := str(data.daily.get("done", ""))
	if last == "":
		return 0
	var gap: int = day_number(today()) - day_number(last)
	return int(data.daily.get("streak", 0)) if gap <= 1 else 0

## Today's daily lesson finished: returns the points it earned (0 if it was
## already done today).
func finish_daily() -> int:
	if daily_done_today():
		return 0
	var streak := daily_streak() + 1
	data.daily["streak"] = streak
	data.daily["best"] = maxi(streak, int(data.daily.get("best", 0)))
	data.daily["done"] = today()
	var pts := POINTS_DAILY + POINTS_STREAK_STEP * mini(streak - 1, POINTS_STREAK_MAX)
	earn(pts)
	return pts

# ---------- rating ----------

func rating() -> int:
	return int(data.get("rating", START_RATING))

## After a game against the computer at `level`: score 1 win, 0.5 draw, 0
## loss. Returns the change.
func rate(level: int, score: float) -> int:
	var opp: int = CPU_RATINGS[clampi(level, 0, CPU_RATINGS.size() - 1)]
	var expected := 1.0 / (1.0 + pow(10.0, (opp - rating()) / 400.0))
	var change := int(round(K_FACTOR * (score - expected)))
	data["rating"] = maxi(100, rating() + change)
	save()
	return change

## A word for the rating, shown next to the name (our own ranks, not titles
## from any chess federation).
static func rank_name(r: int) -> String:
	if r < 1000:
		return "Novice"
	if r < 1300:
		return "Club player"
	if r < 1600:
		return "Strong player"
	if r < 1900:
		return "Expert"
	return "Master"

# ---------- what shows around the board ----------

func panel_on(key: String) -> bool:
	return bool(data.view.get(key, not PANEL_OFF.has(key)))

func set_panel(key: String, on: bool) -> void:
	data.view[key] = on
	save()

## Clock picked on the setup screens: an index into the game's TIME_CONTROLS.
func clock_index() -> int:
	return int(data.get("clock", 0))

func set_clock_index(i: int) -> void:
	data["clock"] = i
	save()

## [Phase A 2026-11-25] Clock preset (an index into the game's CLOCK_PRESETS);
## -1 = never picked yet (the game then maps the old clock_index()).
func clock_preset() -> int:
	return int(data.get("clock2", -1))

func set_clock_preset(i: int) -> void:
	data["clock2"] = i
	save()

# ---------- games won, by colour ----------

## A finished game against the computer: key = "white_win", "white_draw", "white_loss", "black_win", ...
func count_game(as_white: bool, result: String) -> void:
	var key := ("white_" if as_white else "black_") + result
	data.record[key] = int(data.record.get(key, 0)) + 1
	save()

func record(key: String) -> int:
	return int(data.record.get(key, 0))

# ---------- sets ----------

## The set on the board ("" or one that is gone = the basic set). Whether it may be USED is chess_3d_sets.gd's word.
func set_id() -> String:
	return str(data.get("set", "basic"))

func use_set(id: String) -> void:
	data["set"] = id
	save()

## How a set was unlocked for good: {"how": "purchase" | "achievement" | "ownsGame" | ..., "at": unix seconds}.
func set_record(id: String) -> Dictionary:
	var r = data.sets.get(id)
	return r if r is Dictionary else {}

func unlock_set(id: String, how: String) -> bool:
	if data.sets.has(id):
		return false
	data.sets[id] = {"how": how, "at": int(Time.get_unix_time_from_system())}
	save()
	return true

## Only for a purchase the server says was refunded or never made.
func lock_set(id: String) -> void:
	if data.sets.has(id):
		data.sets.erase(id)
		save()
