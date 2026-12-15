extends RefCounted

## Small JSON-file save/load helper shared by every game.
## Note: JSON has no int type, so everything numeric comes back as float on load --
## callers must cast back to int themselves (see sudoku/solitaire `_load_game`).

## Writes to a temp file first and renames it over the real one, so the app
## being killed mid-write (low battery, swiped away) leaves the previous save
## intact instead of a truncated file that no longer parses.
static func write(path: String, data: Dictionary) -> bool:
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(data))
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp_path)
		return false
	return DirAccess.rename_absolute(tmp_path, path) == OK

## Returns the saved Dictionary, or null if there's no save / it's corrupt.
## Falls back to the write's ".tmp" copy when the file itself is missing or broken: on Windows (PC
## build) Godot deletes the old file before renaming the new one in, so a crash between the two left
## only the .tmp (audit 2026-12-14).
static func read(path: String) -> Variant:
	var parsed = _parse(path)
	if parsed == null:
		parsed = _parse(path + ".tmp")
	return parsed

static func _parse(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed

static func delete(path: String) -> void:
	for p in [path, path + ".tmp"]:   # a left-over .tmp would bring the save back (read() falls back to it)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
