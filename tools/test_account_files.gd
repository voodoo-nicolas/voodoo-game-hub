extends SceneTree
## Account files written safely + Social's retry after a failed call (shared systems audit 15, 2026-12-15).
##   godot --headless --path . --script res://tools/test_account_files.gd
## Touches the real user://avatar.json and known_accounts.dat only to read them back: both are
## restored byte for byte. Nothing is sent: the presence check runs signed out in memory.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Avatar = preload("res://scripts/common/avatar.gd")
var fails := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", what)

func _bytes(p: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()

func _initialize() -> void:
	await process_frame
	var auth = root.get_node("Auth")
	var social = root.get_node("Social")

	# Avatar: written through SaveUtil (same JSON as before), read back, .tmp fallback.
	var av_before := _bytes(Avatar.PATH)
	var had_av := FileAccess.file_exists(Avatar.PATH)
	var mine_before: String = Avatar.mine()
	SaveUtil.write(Avatar.PATH, {"avatar": "zz_test_avatar"})
	ok(Avatar.mine() == "zz_test_avatar", "avatar reads back")
	DirAccess.rename_absolute(Avatar.PATH, Avatar.PATH + ".tmp")   # a write cut off before the rename
	ok(Avatar.mine() == "zz_test_avatar", "avatar falls back to its .tmp")
	DirAccess.remove_absolute(Avatar.PATH + ".tmp")
	if had_av:
		var f := FileAccess.open(Avatar.PATH, FileAccess.WRITE)
		f.store_buffer(av_before)
		f.close()
	ok(Avatar.mine() == mine_before, "avatar restored")

	# Remembered accounts: the real file still loads (format unchanged), and loads from a .tmp alone.
	var kp: String = auth.KNOWN_PATH
	var known_before := _bytes(kp)
	var n: int = auth.known_accounts().size()
	if FileAccess.file_exists(kp):
		ok(n > 0, "remembered accounts still load")
		DirAccess.rename_absolute(kp, kp + ".tmp")
		auth._known_loaded = false
		auth._known = []
		ok(auth.known_accounts().size() == n, "remembered accounts load from the .tmp alone")
		DirAccess.rename_absolute(kp + ".tmp", kp)
		ok(_bytes(kp) == known_before, "remembered accounts file untouched")
	else:
		print("(no remembered accounts on this PC: .tmp check skipped)")

	# Social: a failed xp_report pauses, then a later heartbeat tries again.
	social._awards_ok = true
	social._awards_busy = true
	social._on_awards(false, null, [])
	ok(not social._awards_ok, "a failed xp_report pauses sync")
	ok(social._awards_retry_at > social._now(), "and sets a retry time")
	social._on_presence(false, null)
	ok(not social._presence_ok and social._presence_retry_at > social._now(), "a failed presence call pauses too")
	social._presence_retry_at = 0.0
	var tok: String = auth.access_token
	auth.access_token = ""   # signed out in memory only: nothing is sent for the real account
	social._send_presence()
	ok(social._presence_ok, "presence comes back after the retry time")
	auth.access_token = tok

	print("account files: %d failure(s)" % fails)
	quit(1 if fails else 0)
