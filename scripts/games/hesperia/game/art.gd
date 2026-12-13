extends RefCounted
## Art pipeline hook: if res://games/hesperia/art/<id>.png exists it is used, otherwise a coloured placeholder is drawn.
## Drop real sprites in art/ with the same ids (hero_m, hero_f, npc ids, enemy ids, tile ids) - no code change needed.
## Record every asset licence in CREDITS.json.

const UiTheme := preload("res://scripts/games/hesperia/game/ui_theme.gd")
static var _cache: Dictionary = {}

static func tex(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var p := "res://games/hesperia/art/%s.png" % id
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p)
	_cache[id] = t
	return t

static func color_for(id: String) -> Color:
	var h := id.hash()
	return Color.from_hsv(float(h % 360) / 360.0, 0.45, 0.85)

## 3D view (world3d.gd): while capture_on, every sprite an actor draws through actor() / anim() is also noted
## here (canvas item id -> {"f": frame, "items": [[texture, source rect, drawn rect, flipped, modulate], ...]}),
## so the same sprite can be shown standing in the 3D world.
static var capture_on: bool = false
static var captured: Dictionary = {}

## Things drawn without actor() / anim() (boss bodies, necks, health bars) call these next to their own
## draw call. `ground` = the y (in the item's own coordinates) where the thing stands; anything above it is
## shown raised off the floor in 3D. Left out = it stands on its lower edge.
static func note_tex(ci: CanvasItem, tx: Texture2D, top_left: Vector2, mod: Color = Color.WHITE, ground: float = INF) -> void:
	if capture_on and tx != null:
		_note(ci, tx, Rect2(Vector2.ZERO, tx.get_size()), Rect2(top_left, tx.get_size()), false, mod, ground)

static var _white: Texture2D = null
static func note_rect(ci: CanvasItem, r: Rect2, col: Color, ground: float = INF) -> void:
	if not capture_on:
		return
	if _white == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	_note(ci, _white, Rect2(0, 0, 2, 2), r.abs(), false, col, ground)

static func _note(ci: CanvasItem, tx: Texture2D, src: Rect2, dst: Rect2, flip: bool, mod: Color, ground: float = INF) -> void:
	var id := ci.get_instance_id()
	var f := Engine.get_process_frames()
	var e = captured.get(id)
	if e == null or int(e["f"]) != f:
		e = {"f": f, "items": []}
		captured[id] = e
	(e["items"] as Array).append([tx, src, dst, flip, mod, ground])

## Draw an actor centred on `pos` (feet at pos + (0, size/2)).
static func actor(ci: CanvasItem, id: String, pos: Vector2, size: float, col: Color, facing: Vector2i = Vector2i(0, 1)) -> void:
	var t := tex(id)
	if t != null:
		ci.draw_texture(t, pos - t.get_size() * 0.5)
		if capture_on:
			_note(ci, t, Rect2(Vector2.ZERO, t.get_size()), Rect2(pos - t.get_size() * 0.5, t.get_size()), false, Color.WHITE)
		return
	ci.draw_rect(Rect2(pos - Vector2(size * 0.5, size * 0.5), Vector2(size, size)), col)
	ci.draw_rect(Rect2(pos - Vector2(size * 0.5, size * 0.5), Vector2(size, size)), col.darkened(0.5), false, 1.0)
	var eye := Vector2(facing) * size * 0.28
	ci.draw_circle(pos + eye, 1.5, Color.WHITE)

static var _anims: Dictionary = {}
static var _anims_loaded: bool = false

## Animation strip res://games/hesperia/art/<key>.png + metadata in res://games/hesperia/art/anims.json (written by tools/slice_art.py).
## Draws frame for time `t` with feet at pos + (0, feet). want_dir: "left"/"right"/"" - mirrors if the source faces the other way.
## frame < 0 = animate by time; frame >= 0 = hold that frame. Returns false if the strip doesn't exist (caller falls back).
## Frame count of an animation strip, 0 if it doesn't exist.
static func anim_frames(key: String) -> int:
	_load_anims()
	if not _anims.has(key) or tex(key) == null:
		return 0
	return int(_anims[key]["n"])

static func _load_anims() -> void:
	if not _anims_loaded:
		_anims_loaded = true
		if FileAccess.file_exists("res://games/hesperia/art/anims.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://games/hesperia/art/anims.json"))
			if d is Dictionary:
				_anims = d

## One frame of a strip as a texture (for UI previews). null if missing.
static func anim_frame_tex(key: String, frame: int = 0) -> Texture2D:
	if anim_frames(key) == 0:
		return null
	var m: Dictionary = _anims[key]
	var at := AtlasTexture.new()
	at.atlas = tex(key)
	at.region = Rect2(frame * float(m["fw"]), 0, float(m["fw"]), float(m["fh"]))
	return at

static func anim(ci: CanvasItem, key: String, pos: Vector2, t: float, want_dir: String = "", frame: int = -1, mod: Color = Color.WHITE, feet: float = 4.0) -> bool:
	if not _anims_loaded:
		_anims_loaded = true
		if FileAccess.file_exists("res://games/hesperia/art/anims.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://games/hesperia/art/anims.json"))
			if d is Dictionary:
				_anims = d
	if not _anims.has(key):
		return false
	var tx := tex(key)
	if tx == null:
		return false
	var m: Dictionary = _anims[key]
	var n := int(m["n"])
	var fw := float(m["fw"])
	var fh := float(m["fh"])
	var f := frame if frame >= 0 else int(t * float(m["fps"])) % n
	var flip: bool = want_dir != "" and (m["faces"] == "left" or m["faces"] == "right") and want_dir != m["faces"]
	# keep the body (head centre, "ax" from tools/slice_art.py) on pos.x, so mirrored or wide frames don't jump
	var ax := 0.0
	if m.has("ax") and f < (m["ax"] as Array).size():
		ax = float(m["ax"][f])
	var dst := Rect2(pos + Vector2(-fw * 0.5 - ax, feet - fh), Vector2(fw, fh))
	if capture_on:
		_note(ci, tx, Rect2(f * fw, 0, fw, fh), Rect2(Vector2(2.0 * pos.x - dst.end.x, dst.position.y), dst.size) if flip else dst, flip, mod)
	if flip:
		# mirror about pos.x with a transform: a negative-width rect is normalised by the renderer and lands a
		# whole frame-width to the right (that was the "body jumps sideways when hitting left" bug)
		ci.draw_set_transform(Vector2(2.0 * pos.x, 0.0), 0.0, Vector2(-1, 1))
		ci.draw_texture_rect_region(tx, dst, Rect2(f * fw, 0, fw, fh), mod)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return true
	ci.draw_texture_rect_region(tx, dst, Rect2(f * fw, 0, fw, fh), mod)
	return true

static func label(ci: CanvasItem, text: String, pos: Vector2, size: int = 8, col: Color = Color.WHITE) -> void:
	ci.draw_string(UiTheme.font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
