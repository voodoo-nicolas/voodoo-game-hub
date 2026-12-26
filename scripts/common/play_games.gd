extends Node

## Google Play Games achievements in a standalone app (owner 2026-12-25). Store adds this node as
## /root/Store/PlayGames when the app has solo/<id>/play_games.json with a project id and the
## Android plugin (addons/viral_play_games) is in the build; everywhere else it does not exist.
##
## One way only: a badge earned in the game is unlocked on Google Play too. The game's own badges
## stay the truth, so nothing here can add, remove or block one. What was earned before signing in
## (or offline) is sent at the next sign-in: sending a badge twice does nothing.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const NODE_NAME := "PlayGames"
const PLUGIN := "ViralPlayGames"

signal changed()

var game := ""
var ids: Dictionary = {}       # our badge id -> Google's achievement id
var signed_in := false
var _plugin: Object = null
var _sent: Dictionary = {}     # sent in this run of the app
var _show_after := false

static func config(game_id: String) -> Dictionary:
	var path := "res://solo/%s/play_games.json" % game_id
	if game_id == "" or not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary and str(d.get("project_id", "")) != "" and d.get("achievements") is Dictionary else {}

## The node for this app, or null when it has no Play Games.
static func create(game_id: String) -> Node:
	var d := config(game_id)
	if d.is_empty() or not Engine.has_singleton(PLUGIN):
		return null
	var n: Node = load("res://scripts/common/play_games.gd").new()
	n.name = NODE_NAME
	n.setup(game_id, d.achievements, Engine.get_singleton(PLUGIN))
	return n

func setup(game_id: String, map: Dictionary, plugin: Object) -> void:
	game = game_id
	ids = map
	_plugin = plugin
	_plugin.connect("signed_in", _on_signed_in)

func _ready() -> void:
	_plugin.check()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _plugin != null and not signed_in:
		_plugin.check()

func _on_signed_in(ok: bool) -> void:
	# The plugin answers on Android's own thread.
	_apply_signed_in.call_deferred(ok)

func _apply_signed_in(ok: bool) -> void:
	var was := signed_in
	signed_in = ok
	if ok:
		var stats = SaveUtil.read("user://stats_%s.json" % game)
		if stats is Dictionary:
			push(game, stats)
		push_challenges(game)
		if _show_after:
			_plugin.showAchievements()
	_show_after = false
	if was != ok:
		changed.emit()

## Every earned badge Google does not have from this run yet.
func push(game_id: String, stats: Dictionary) -> void:
	if not signed_in or game_id != game or not stats.get("_ach") is Dictionary:
		return
	_send(stats._ach)

## The badges a game pays itself (its CHALLENGES: IQ Test's genius medals, Prepper, Fixer) are kept
## in a file of their own (Achievements.report writes it, then calls this).
func push_challenges(game_id: String) -> void:
	if not signed_in or game_id != game:
		return
	var d = SaveUtil.read("user://challenges_%s.json" % game)
	if d is Dictionary and d.get("done") is Dictionary:
		_send(d.done)

func _send(earned: Dictionary) -> void:
	for badge in earned:
		var gid := str(ids.get(badge, ""))
		if gid != "" and not _sent.has(badge):
			_sent[badge] = true
			_plugin.unlock(gid)

## Options > Account: Google's achievements screen, signing in first when needed.
func show_achievements() -> void:
	if signed_in:
		_plugin.showAchievements()
	else:
		_show_after = true
		_plugin.signIn()
