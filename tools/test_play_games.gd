extends SceneTree

## Google Play Games achievements (scripts/common/play_games.gd) without a phone:
## - docs/standalone/<id>/play_games/achievements.json lists exactly the badges the game has, with the
##   same points and the same Spanish / English titles for the game's own ones;
## - solo/<id>/play_games.json (once filled) knows every one of them;
## - with a stand-in for the Android plugin: nothing is sent before sign-in, everything earned is sent
##   after it, once, and only this game's.
##   godot --headless --path . --script res://tools/test_play_games.gd [-- voodoo_iq]

const PlayGames = preload("res://scripts/common/play_games.gd")
const Achievements = preload("res://scripts/common/achievements.gd")
var ID := "ink_ninja"

class FakePlugin extends RefCounted:
	signal signed_in(ok: bool)
	var answer := false
	var unlocked: Array = []
	var shown := 0
	func check() -> void:
		signed_in.emit(answer)
	func signIn() -> void:
		signed_in.emit(answer)
	func unlock(id: String) -> void:
		unlocked.append(id)
	func showAchievements() -> void:
		shown += 1

var fails := 0

func _check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: " + text)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		ID = args[0]
	var consts: Dictionary = (load("res://scripts/games/%s/%s_help.gd" % [ID, ID]) as Script).get_script_constant_map()
	var defs := {}
	for d in Achievements.defs_for(consts, {}):
		defs[d.id] = d
	for c in consts.get("CHALLENGES", []):   # paid by the game itself, kept as "c_<id>"
		defs["c_" + str(c.id)] = {"id": "c_" + str(c.id), "title": c.title, "xp": int(c.xp)}
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://docs/standalone/%s/play_games/achievements.json" % ID))
	var map := {}
	for r in rows:
		_check(defs.has(r.badge), "the game has no badge " + str(r.badge))
		if defs.has(r.badge):
			var d: Dictionary = defs[r.badge]
			var xp := int(d.get("xp", Achievements.xp_for(str(d.id))))
			_check(xp == int(r.points), "%s: %d points, the game gives %d" % [r.badge, r.points, xp])
			_check(str(r.name).begins_with(str(d.title)), "%s: name %s, in the game %s" % [r.badge, r.name, d.title])
		map[r.badge] = "G_" + str(r.badge)
	_check(rows.size() == defs.size(), "%d achievements listed, the game has %d" % [rows.size(), defs.size()])
	var cfg := PlayGames.config(ID)
	if cfg.is_empty():
		print("NOTE: solo/%s/play_games.json has no project id yet: the build carries no Play Games" % ID)
	else:
		for b in defs:
			_check(str(cfg.achievements.get(b, "")) != "", "no Google id for " + str(b))
	_check(PlayGames.create(ID) == null, "no plugin on the PC: there must be no node")
	var fake := FakePlugin.new()
	var node: Node = PlayGames.new()
	map = {"g_boss1": "G_g_boss1", "Games played_1": "G_played", "new": "G_new", "c_own": "G_own"}
	node.setup("test_pg", map, fake)
	root.add_child(node)
	await process_frame
	await process_frame
	var stats := {"_ach": {"g_boss1": [1], "Games played_1": [1], "not_on_google": [1]}}
	node.push("test_pg", stats)
	_check(fake.unlocked.is_empty(), "sent before sign-in")
	const SAVE := "user://stats_test_pg.json"
	preload("res://scripts/common/save_util.gd").write(SAVE, stats)
	fake.answer = true
	node.show_achievements()
	await process_frame
	await process_frame
	_check(fake.unlocked.size() == 2 and fake.unlocked.has("G_g_boss1"), "after sign-in: %s" % str(fake.unlocked))
	_check(fake.shown == 1, "the achievements screen opened %d times" % fake.shown)
	stats._ach["new"] = [1]
	var sent := fake.unlocked.size()
	node.push("test_pg", stats)
	node.push("other_game", {"_ach": {"g_parry50": [1]}})
	_check(fake.unlocked.size() == sent + 1 and fake.unlocked[-1] == "G_new", "a new badge goes once: %s" % str(fake.unlocked))
	# a badge the game pays itself (CHALLENGES) goes too, once
	const DONE := "user://challenges_test_pg.json"
	preload("res://scripts/common/save_util.gd").write(DONE, {"done": {"c_own": [1, "", "", "", 40]}, "rep": {}})
	node.push_challenges("other_game")
	_check(fake.unlocked.size() == sent + 1, "another game's own badge was sent")
	node.push_challenges("test_pg")
	node.push_challenges("test_pg")
	_check(fake.unlocked.size() == sent + 2 and fake.unlocked[-1] == "G_own", "the game's own badge goes once: %s" % str(fake.unlocked))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DONE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("PLAY GAMES OK" if fails == 0 else "PLAY GAMES FAILED: %d" % fails)
	quit(0 if fails == 0 else 1)
