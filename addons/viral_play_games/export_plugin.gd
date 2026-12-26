@tool
extends EditorPlugin

## Google Play Games achievements (owner 2026-12-25), standalone apps only (feature solo_<id>) and
## only when solo/<id>/play_games.json holds the Play Games project id. Every other export (the hub,
## the packs, a standalone without the id) gets no library, no manifest line and no network use.
## Android source: tools/play_games_plugin/. Runtime: scripts/common/play_games.gd.

var export_plugin: PlayGamesExportPlugin

func _enter_tree() -> void:
	export_plugin = PlayGamesExportPlugin.new()
	add_export_plugin(export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null

class PlayGamesExportPlugin extends EditorExportPlugin:
	## Google wants the project id as a string resource: written into the Gradle template for this
	## export and taken out again by every export that does not use it.
	const RES := "res://android/build/res/values/viral_play_games.xml"
	## Play Console's own "Get resources" file (solo/<id>/games-ids.xml), copied in the same way.
	const IDS := "res://android/build/res/values/games-ids.xml"
	const SDK := "com.google.android.gms:play-services-games-v2:22.1.0"
	var _project := ""

	func _supports_platform(platform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		_project = ""
		var ids := ""
		for f in features:
			if f.begins_with("solo_"):
				ids = "res://solo/%s/games-ids.xml" % f.trim_prefix("solo_")
				var d = JSON.parse_string(FileAccess.get_file_as_string("res://solo/%s/play_games.json" % f.trim_prefix("solo_")))
				if d is Dictionary:
					_project = str(d.get("project_id", ""))
		if _project != "" and _project.is_valid_int():
			var out := FileAccess.open(RES, FileAccess.WRITE)
			if out == null:
				push_error("Play Games: cannot write " + RES)
				_project = ""
				return
			out.store_string('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <string name="game_services_project_id" translatable="false">%s</string>\n</resources>\n' % _project)
			out.close()
			_remove(IDS)
			if FileAccess.file_exists(ids):
				var copy := FileAccess.open(IDS, FileAccess.WRITE)
				if copy == null:
					push_error("Play Games: cannot write " + IDS)
				else:
					copy.store_string(FileAccess.get_file_as_string(ids))
		else:
			_project = ""
			_remove(RES)
			_remove(IDS)

	func _remove(path: String) -> void:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	func _get_android_libraries(_platform, _debug) -> PackedStringArray:
		return PackedStringArray(["viral_play_games/bin/viral_play_games.aar"]) if _project != "" else PackedStringArray()

	func _get_android_dependencies(_platform, _debug) -> PackedStringArray:
		return PackedStringArray([SDK]) if _project != "" else PackedStringArray()

	func _get_android_manifest_application_element_contents(_platform, _debug) -> String:
		if _project == "":
			return ""
		return '        <meta-data android:name="com.google.android.gms.games.APP_ID" android:value="@string/game_services_project_id" />\n'

	func _get_name() -> String:
		return "ViralPlayGames"
