extends RefCounted

## Free and full version (owner, 2026-12-23: IQ Test is a Standalone-tier game).
##
## Free, for everyone, with no account: ONE complete scored test with every section
## mixed, its whole result, and Practice (the unscored test that shows the answers)
## as often as the player likes. The full version adds more scored tests, one-section
## tests and the Speed Round.
##
## Full = any of: the one-time unlock bought (standalone app), a live hub subscription
## or a comp account (the hub's store answers for both), or an app with no store at
## all (old hub apps, a hub whose store is switched off): nothing is locked there.
##
## The free test counts as used once a scored test ends with a result (leaving a test
## midway with nothing scored does not use it). It is kept on the device.
##
## Also here: the result as a picture for the phone's own share sheet.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const T = preload("res://scripts/games/voodoo_iq/voodoo_iq_text.gd")
const Art = preload("res://scripts/games/voodoo_iq/voodoo_iq_art.gd")

const GAME_ID := "voodoo_iq"
const SAVE_PATH := "user://voodoo_iq_tier.json"
const SOLO_PATH := "res://scripts/common/solo.gd"
## The share picture (4:5, the shape most apps show whole).
const CARD := Vector2i(1080, 1350)

## The APK's solo.gd when this is the standalone app, else null (also on older hub apps).
static func solo() -> GDScript:
	if not ResourceLoader.exists(SOLO_PATH):
		return null
	var s = load(SOLO_PATH)
	return s if s != null and s.has_method("active") and s.active() else null

static func _store(node: Node) -> Node:
	var store := node.get_node_or_null("/root/Store")
	return store if store != null and store.has_method("enabled") and store.enabled() else null

static func _catalog_game(node: Node) -> Dictionary:
	var cat := node.get_node_or_null("/root/Catalog")
	var g = cat.get_game(GAME_ID) if cat != null and cat.has_method("get_game") else {}
	if not (g is Dictionary) or g.is_empty():
		g = {"id": GAME_ID}
	return g

## Does this player have the full version?
static func full(node: Node) -> bool:
	var s := solo()
	if s != null:
		var n = s.instance()
		return n != null and n.unlocked()
	var store := _store(node)
	if store == null:
		return true
	if store.has_method("is_subscribed") and store.is_subscribed():
		return true
	if not store.has_method("access"):
		return false
	# The hub lists this game as free (everyone gets in; the lock is in here), and "free" is
	# answered before a bought game or a trial: ask again as if it were not.
	var g := _catalog_game(node).duplicate()
	g["free"] = false
	return str(store.access(g).get("state", "")) in ["subscribed", "owned", "trial"]

static func free_used() -> bool:
	var d = SaveUtil.read(SAVE_PATH)
	return d is Dictionary and bool(d.get("free_used", false))

static func mark_used() -> void:
	if not free_used():
		SaveUtil.write(SAVE_PATH, {"free_used": true, "at": int(Time.get_unix_time_from_system())})

## Why this start is behind the unlock ("" = it may start).
##   "speed"    the Speed Round          "section"  a scored one-section test
##   "again"    a second scored test
static func lock_reason(node: Node, iq_mode: bool, scored: bool, scope: String) -> String:
	if full(node):
		return ""
	if not iq_mode:
		return "speed"
	if not scored:
		return ""
	if scope != "ALL":
		return "section"
	return "again" if free_used() else ""

## A scored test that reached a result: the free one is used now.
static func note_result(node: Node, res: Dictionary) -> void:
	var scored := bool(res.get("ranked", false)) or bool(res.get("exam", false))
	if scored and not bool(res.get("blitz", false)) and not bool(res.get("dropped", false)) and res.get("secs") is Dictionary and not (res.secs as Dictionary).is_empty() and not full(node):
		mark_used()

# ================================================================== SHARE

## The headline number of a result: the mixed test's overall estimate, else its one section.
static func headline(res: Dictionary) -> Dictionary:
	if res.get("composite", null) is Dictionary:
		return res.composite
	var secs: Dictionary = res.get("secs", {}) if res.get("secs") is Dictionary else {}
	for s in secs:
		return secs[s]
	return {}

static func share_text(res: Dictionary, app_name: String) -> String:
	var h := headline(res)
	if h.is_empty():
		return app_name
	return node_tr("My result in %s: %s") % [app_name, T.fmt_iq(float(h.get("theta", 0.0)))]

static func node_tr(text: String) -> String:
	return str(TranslationServer.translate(text))

## Draws the result card into a picture. `host` is any node in the tree (the card is
## drawn in its own small viewport and removed again). done.call(image) - null on failure.
static func render_card(host: Node, res: Dictionary, app_name: String, by_line: String, done: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = CARD
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var card := Control.new()
	card.size = Vector2(CARD)
	var font: Font = host.get_theme_default_font() if host is Control else ThemeDB.fallback_font
	if font == null:
		font = ThemeDB.fallback_font
	card.draw.connect(_draw_card.bind(card, res, app_name, by_line, font))
	vp.add_child(card)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image() if is_instance_valid(vp) else null
	if is_instance_valid(vp):
		vp.queue_free()
	if done.is_valid():
		done.call(img)

static func _text(ci: CanvasItem, font: Font, text: String, y: float, size: int, color: Color, x := 0.0, w := float(CARD.x), align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	ci.draw_string(font, Vector2(x, y), text, align, w, size, color)

static func _draw_card(ci: CanvasItem, res: Dictionary, app_name: String, by_line: String, font: Font) -> void:
	var w := float(CARD.x)
	var hgt := float(CARD.y)
	var bg := Color("#0B0B14")
	var fg := Color("#F2F2F7")
	var fg2 := Color("#9A9AB2")
	var accent := Color("#29E6FF")
	ci.draw_rect(Rect2(0, 0, w, hgt), bg)
	ci.draw_rect(Rect2(0, 0, w, 14), accent)
	ci.draw_rect(Rect2(0, hgt - 14, w, 14), Color("#FF3D8B"))
	_text(ci, font, app_name.to_upper(), 130, 64, fg)
	var h := headline(res)
	var th := float(h.get("theta", 0.0))
	var se := float(h.get("se", 1.0))
	var mixed := res.get("composite", null) is Dictionary
	var secs: Dictionary = res.get("secs", {}) if res.get("secs") is Dictionary else {}
	var title := node_tr("My result")
	if not mixed and secs.size() == 1:
		title = T.t("sec_" + str(secs.keys()[0]))
	_text(ci, font, title, 215, 40, fg2)
	_text(ci, font, T.fmt_iq(th), 470, 250, accent)
	var lo := int(round(clampf(T.iq(th - 1.96 * se), 40, 160)))
	var hi := int(round(clampf(T.iq(th + 1.96 * se), 40, 160)))
	_text(ci, font, T.band_label(T.iq(th)), 560, 50, fg)
	_text(ci, font, T.t("range", {"lo": lo, "hi": hi}), 625, 36, fg2)
	# one bar per section of a mixed test: 70..145 on the bar
	var y := 720.0
	if mixed and secs.size() > 1:
		var rows: Array = []
		for s in T.secs():
			if secs.has(s):
				rows.append(s)
		var step := minf(64.0, 470.0 / maxf(1.0, rows.size()))
		for s in rows:
			var r: Dictionary = secs[s]
			var v := float(T.iq(float(r.get("theta", 0.0))))
			var col: Color = T.sec_color(s)
			_text(ci, font, T.t("short_" + str(s)), y + 30, 34, col, 90, 330, HORIZONTAL_ALIGNMENT_LEFT)
			var bar := Rect2(430, y + 6, 440, 28)
			ci.draw_rect(bar, Color(1, 1, 1, 0.08))
			ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf((v - 70.0) / 75.0, 0.04, 1.0), bar.size.y)), col)
			_text(ci, font, T.fmt_iq(float(r.get("theta", 0.0))), y + 32, 36, fg, 890, 110, HORIZONTAL_ALIGNMENT_RIGHT)
			y += step
	else:
		Art.bell(ci, Rect2(140, 720, 800, 290), th, se, accent, fg, fg2)
	_text(ci, font, by_line, hgt - 70, 34, fg2)

## Hands the picture to the phone's own share sheet. Returns "shared" (the sheet is
## open), "saved:<folder>" (no share sheet here, e.g. a PC: the picture is in that
## folder) or "" (nothing worked).
static func share(img: Image, text: String, chooser_title: String) -> String:
	if img == null:
		return ""
	var png := img.save_png_to_buffer()
	var name := "iq-test-%d.png" % int(Time.get_unix_time_from_system())
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		return "shared" if _share_android(png, name, text, chooser_title) else ""
	for dir in [OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), OS.get_user_data_dir()]:
		if str(dir) == "":
			continue
		var path: String = str(dir).path_join(name)
		if img.save_png(path) == OK and FileAccess.file_exists(path):
			return "saved:" + str(dir).get_file()
	return ""

## Android: the picture goes into the phone's own picture store (Pictures/IQ Test; no
## permission needed from Android 10 on), and its content address goes to the share
## sheet. If the picture can't be stored, the text alone is shared.
static func _share_android(png: PackedByteArray, name: String, text: String, chooser_title: String) -> bool:
	var rt = Engine.get_singleton("AndroidRuntime")
	var activity = rt.getActivity() if rt else null
	var intent_class = JavaClassWrapper.wrap("android.content.Intent")
	if activity == null or intent_class == null:
		return false
	var uri = null
	var values_class = JavaClassWrapper.wrap("android.content.ContentValues")
	var media = JavaClassWrapper.wrap("android.provider.MediaStore$Images$Media")
	var resolver = activity.getContentResolver()
	if values_class != null and media != null and resolver != null:
		var values = values_class.ContentValues()
		if values != null:
			values.put("_display_name", name)
			values.put("mime_type", "image/png")
			values.put("relative_path", "Pictures/IQ Test")
			uri = resolver.insert(media.EXTERNAL_CONTENT_URI, values)
		if uri != null:
			var out = resolver.openOutputStream(uri)
			if out != null:
				out.write(png)
				out.close()
			else:
				uri = null
	var intent = intent_class.Intent("android.intent.action.SEND")
	if intent == null:
		return false
	if uri != null:
		intent.setType("image/png")
		intent.putExtra("android.intent.extra.STREAM", uri)
		intent.addFlags(1)   # FLAG_GRANT_READ_URI_PERMISSION
	else:
		intent.setType("text/plain")
	intent.putExtra("android.intent.extra.TEXT", text)
	var chooser = intent_class.createChooser(intent, chooser_title)
	if chooser == null:
		return false
	activity.startActivity(chooser)
	return true
