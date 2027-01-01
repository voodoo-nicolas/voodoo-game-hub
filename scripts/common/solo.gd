extends Node

## Standalone ("solo") apps: one game shipped as its own Google Play app
## (docs/STANDALONE_PLAN.md; the first is Ink Ninja, com.viral.inkninja).
##
## A solo app is an export flavor of this project, never a fork: its preset
## carries the feature tags `solo` and `solo_<game id>`, project.godot points
## the main scene at the game, and Config.SOLO holds the rest (package, the
## one in-app product, how many levels are free). On a PC, HUB_SOLO=<game id>
## plays the same flavor from source (with HUB_FAKE_BILLING=1 a purchase
## succeeds at once).
##
## What changes in a solo app:
## - No hub: every "go to the hub" lands on the game's Landing (hub_scene());
##   the Landing's "← Hub" becomes the one "more games" door (open_hub_page()).
## - The first Config.SOLO free_levels levels play with no account and no
##   purchase. After them the game asks locked(level) and shows the unlock
##   card (build_unlock()).
## - One product, bought ONCE (an in-app product, not a subscription). The
##   price shown is always the one Google Play reports, never a number typed
##   here. Play keeps the purchase on the Google account: Restore finds it.
##   It is confirmed (acknowledged) from the app; there is no server step.
## - A hub subscriber who signs in plays the whole game while subscribed
##   (Config.SOLO_HUB_UNLOCK): the hub's own store_status answer says so.
##   The hub store itself (trials, paywall, promo cards) stays off.
##
## Games reach this file the pack-safe way (packs run on older apps too):
##     var solo = load(SOLO_PATH) if ResourceLoader.exists(SOLO_PATH) else null
##     if solo != null and solo.active(): ...
## The node (instance()) lives under the Store autoload, made in Store._ready.

const Config = preload("res://scripts/common/config.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Brand = preload("res://scripts/common/brand.gd")

const PATH := "res://scripts/common/solo.gd"
const NODE_NAME := "Solo"
const SAVE_PATH := "user://solo.json"
const HUB_SCENE := "res://scenes/hub/hub.tscn"
const ACCOUNT_SCENE := "res://scenes/account/account.tscn"
## Tree meta: the game asked for the unlock card on its Landing (set before it reloads to the Landing).
const PENDING_META := "solo_unlock_pending"

## The purchase state or the price changed: redraw.
signal changed()
## Something to tell the player ("" = nothing, e.g. they backed out).
signal message(text: String)

static var _id_cache: String = "?"

var owned: bool = false
var comp: bool = false   # opened with the reviewer code (review_unlock)
var price: String = ""
var _token: String = ""
var _acked: bool = false
var _restoring: bool = false

# ---------- which app is this ----------

## The game this app is ("" in the hub).
static func game_id() -> String:
	if _id_cache == "?":
		_id_cache = ""
		var forced := OS.get_environment("HUB_SOLO")
		for id in Config.SOLO:
			if OS.has_feature("solo_" + str(id)) or forced == str(id):
				_id_cache = str(id)
	return _id_cache

static func active() -> bool:
	return game_id() != ""

static func info() -> Dictionary:
	return Config.SOLO.get(game_id(), {})

## Where "the hub" is: the game's own scene in a solo app.
static func hub_scene() -> String:
	return str(info().get("scene", HUB_SCENE)) if active() else HUB_SCENE

static func free_levels() -> int:
	return int(info().get("free_levels", 0))

## The node that holds the purchase (null in the hub, and before Store is ready).
static func instance() -> Node:
	var loop := Engine.get_main_loop()
	if not active() or not loop is SceneTree:
		return null
	return (loop as SceneTree).root.get_node_or_null("Store/" + NODE_NAME)

## Is this level behind the unlock? Never in the hub.
static func locked(level: int) -> bool:
	if not active() or level <= free_levels():
		return false
	var n := instance()
	return n == null or not n.unlocked()

## The one "more games" door: the hub's Play page (Play shows Open when it is installed).
## The referrer tells the hub's Play statistics which app sent the player.
static func open_hub_page() -> void:
	OS.shell_open(Config.HUB_PLAY_URL + "&referrer=" + ("utm_source=" + game_id() + "&utm_medium=solo").uri_encode())

# ---------- the purchase ----------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d = SaveUtil.read(SAVE_PATH)
	if d is Dictionary and str(d.get("game", "")) == game_id():
		owned = bool(d.get("owned", false))
		comp = bool(d.get("comp", false))
		_token = str(d.get("token", ""))
		_acked = bool(d.get("acked", false))
		price = str(d.get("price", ""))   # the last price Play gave, shown until the fresh one arrives
	var b := _billing()
	if b != null:
		b.prices_ready.connect(_on_prices)
		b.purchased.connect(_on_purchased)
		b.failed.connect(_on_failed)
		b.restored.connect(_on_restored)
		b.synced.connect(_on_synced)
		if b.available:
			b.query_inapp([product()])
			b.sync_quietly()
	var store := get_parent()
	if store != null and store.has_signal("changed"):
		store.changed.connect(_on_store_changed)
	var auth := get_node_or_null("/root/Auth")
	if auth != null:
		auth.signed_in.connect(_on_signed_in.unbind(2))
		if auth.is_logged_in():
			_refresh_hub()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var b := _billing()
		if b != null and b.available:
			b.sync_quietly()   # a pending payment paid while the app was closed
			if price == "":
				b.query_inapp([product()])
		_refresh_hub()

func product() -> String:
	return str(info().get("product", ""))

func unlocked() -> bool:
	return owned or comp or hub_member()

## Google's reviewers (and the owner's own test phones) cannot buy: a code typed into the hidden
## field under the version line opens the full game on this phone, exactly as the purchase does.
## Only the code's SHA-256 is in the app (Config.SOLO "review"); Play Billing is not touched.
func review_unlock(code: String) -> bool:
	var want := str(info().get("review", ""))
	if want == "" or (str(info().get("package", "")) + ":" + code.strip_edges()).sha256_text() != want:
		return false
	comp = true
	_save()
	changed.emit()
	return true

func version_text() -> String:
	return "%s %s (%d)" % [str(info().get("title", "")), str(info().get("version", "")), int(info().get("build", 0))]

## Signed in with an account whose hub subscription is live.
func hub_member() -> bool:
	if not Config.SOLO_HUB_UNLOCK:
		return false
	var auth := get_node_or_null("/root/Auth")
	var store := get_parent()
	return auth != null and auth.is_logged_in() and store != null and store.has_method("is_subscribed") and store.is_subscribed()

func can_buy() -> bool:
	var b := _billing()
	return b != null and b.available

func buy() -> void:
	var b := _billing()
	if b == null or not b.available:
		message.emit(tr("Purchases work in the Google Play version of this game."))
		return
	var auth := get_node_or_null("/root/Auth")
	b.buy(product(), str(auth.user_id) if auth != null and auth.is_logged_in() else "")

func restore() -> void:
	var b := _billing()
	if b == null or not b.available:
		message.emit(tr("Purchases work in the Google Play version of this game."))
		return
	_restoring = true
	_refresh_hub()
	b.restore()

func _billing() -> Node:
	var store := get_parent()
	return store.get("billing") if store != null else null

func _refresh_hub() -> void:
	var store := get_parent()
	if Config.SOLO_HUB_UNLOCK and store != null and store.has_method("refresh"):
		store.refresh(true)

func _on_signed_in() -> void:
	_refresh_hub()
	_tell_hub()

## The hub account learns that this game is OWNED (owner 2026-12-31, docs/BILLING.md "Owned games"): signed in
## with the hub account, the purchase goes to our server once, which checks it with Google. In the hub that
## opens what owning this game gives (a chess set in Chess 3D). A refund takes it away again (Google tells the server).
func _tell_hub() -> void:
	var store := get_parent()
	var auth := get_node_or_null("/root/Auth")
	if owned and _token != "" and not _token.begins_with("fake-") and auth != null and auth.is_logged_in() \
			and store != null and store.has_method("report_purchase"):
		store.report_purchase(product(), _token)

## For a player who does not sign in here: our server checks this phone's purchase with Google and gives out a
## code; typed into the hub (Chess 3D > Sets > I have a code) it marks the game as owned on that account, once.
## `on_done.call(code: String)`, "" = no purchase or no connection.
func hub_code(on_done: Callable) -> void:
	if not owned or _token == "" or _token.begins_with("fake-"):
		on_done.call("")
		return
	var http := HTTPRequest.new()
	http.timeout = Config.HTTP_TIMEOUT
	add_child(http)
	http.request_completed.connect(_on_hub_code.bind(http, on_done))
	var headers := PackedStringArray(["apikey: " + Config.SUPABASE_ANON_KEY, "Authorization: Bearer " + Config.SUPABASE_ANON_KEY, "Content-Type: application/json"])
	if http.request(Config.SUPABASE_URL + "/functions/v1/owned-code", headers, HTTPClient.METHOD_POST,
			JSON.stringify({"action": "issue", "product_id": product(), "token": _token})) != OK:
		http.queue_free()
		on_done.call("")

func _on_hub_code(result: int, code: int, _h: PackedStringArray, raw: PackedByteArray, http: HTTPRequest, on_done: Callable) -> void:
	http.queue_free()
	var data = JSON.parse_string(raw.get_string_from_utf8())
	on_done.call(str(data.get("code", "")) if result == HTTPRequest.RESULT_SUCCESS and code < 300 and data is Dictionary else "")

func _on_store_changed() -> void:
	changed.emit()

func _on_prices(p: Dictionary) -> void:
	var mine := str(p.get(product(), ""))
	if mine != "" and mine != price:
		price = mine
		_save()
		changed.emit()

func _on_purchased(product_id: String, token: String) -> void:
	if product_id != product():
		return
	var b := _billing()
	if not token.begins_with("fake-") and b != null and (token != _token or not _acked):
		b.acknowledge(token)   # Play refunds a purchase nobody confirms within 3 days
		_acked = true
	var was := owned
	owned = true
	_token = token
	_save()
	_tell_hub()
	if not was:
		changed.emit()
		message.emit(tr("Unlocked. Thank you!"))

func _on_failed(text: String, cancelled: bool) -> void:
	_restoring = false
	if cancelled:
		message.emit("")
	elif text == "unavailable":
		message.emit(tr("Purchases work in the Google Play version of this game."))
	elif text == "pending":
		message.emit(tr("Your payment is still pending. The game unlocks as soon as Google confirms it."))
	else:
		message.emit(tr("Google Play couldn't finish the purchase. Try again in a moment."))

func _on_restored(_found: int) -> void:
	if not _restoring:
		return
	_restoring = false
	if not owned:
		message.emit(tr("No purchase found for this Google account."))

## Play listed this account's purchases (at launch, on resume, on Restore). When the
## answer is good and the unlock is not in it, it was refunded: lock again.
func _on_synced(ids: Array, ok: bool) -> void:
	if ok and owned and not _token.begins_with("fake-") and not ids.has(product()):
		owned = false
		_token = ""
		_acked = false
		_save()
		changed.emit()

func _save() -> void:
	SaveUtil.write(SAVE_PATH, {"game": game_id(), "owned": owned, "token": _token, "acked": _acked, "price": price, "comp": comp})

# ---------- the unlock card ----------

## Fills `body` (a VBoxContainer, e.g. the Landing kit's card body) with the unlock
## offer: what is free, what the unlock buys, the price from Play, Restore, the hub
## member sign-in and the one door to the hub. `opts`:
##   "pitch": String      what the full game holds (already translated)
##   "main": Callable     func(Button): styles the one main button
##   "bare": Callable     func(Button): styles the text-only buttons
##   "text": Callable     func(Label): styles the lines
##   "on_unlocked": Callable   called once the game is unlocked (purchase, restore or hub member)
## Returns the main button.
func build_unlock(body: Control, opts: Dictionary = {}) -> Button:
	var pitch := Label.new()
	pitch.text = str(opts.get("pitch", ""))
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.add_theme_font_size_override("font_size", 24)
	_style(opts, "text", pitch)
	body.add_child(pitch)
	var main := Button.new()
	main.custom_minimum_size = Vector2(0, 70)
	main.add_theme_font_size_override("font_size", 28)
	main.set_meta("menu_role", "dominant")
	main.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # Spanish + a long local price ("ARS 12.499,00") is wider than a phone
	_style(opts, "main", main)
	main.pressed.connect(buy)
	body.add_child(main)
	var terms := Label.new()
	terms.text = tr("One payment. Yours for good. No subscription, no ads.")
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	terms.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	terms.add_theme_font_size_override("font_size", 19)
	_style(opts, "text", terms)
	body.add_child(terms)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 22)
	_style(opts, "text", note)
	note.visible = false
	body.add_child(note)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 22)
	row.add_theme_constant_override("v_separation", 0)
	body.add_child(row)
	var links: Array = [[tr("Restore purchase"), restore]]
	if Config.SOLO_HUB_UNLOCK:
		var auth := get_node_or_null("/root/Auth")
		if auth == null or not auth.is_logged_in():
			links.append([tr("%s member? Sign in") % Brand.NAME, open_account])
	links.append([tr("More games: %s") % Brand.NAME, open_hub_page])
	for l in links:
		var b := Button.new()
		b.text = str(l[0])
		b.flat = true
		b.custom_minimum_size = Vector2(0, 48)
		b.add_theme_font_size_override("font_size", 20)
		_style(opts, "bare", b)
		b.pressed.connect(l[1])
		row.add_child(b)
	# Bought here, playing in the hub on another account (or not signed in here): a code from our server
	# marks this game as owned there (hub_code()).
	var code_btn := Button.new()
	code_btn.text = tr("Code for %s") % Brand.NAME
	code_btn.flat = true
	code_btn.custom_minimum_size = Vector2(0, 48)
	code_btn.add_theme_font_size_override("font_size", 20)
	_style(opts, "bare", code_btn)
	code_btn.visible = false
	row.add_child(code_btn)
	var show_code := func(code: String) -> void:
		if is_instance_valid(note):
			note.text = (tr("Your code: %s. Type it in %s: Chess 3D > Sets > I have a code. It works once.") % [code, Brand.NAME]) if code != "" \
				else tr("No connection. Try again in a moment.")
			note.visible = true
	code_btn.pressed.connect(func() -> void: hub_code(show_code))
	var state := {"done": false}
	var redraw := func() -> void:
		if not is_instance_valid(main):
			return
		code_btn.visible = owned and not _token.begins_with("fake-") and _token != ""
		if unlocked():
			main.text = tr("Unlocked. Play on")
			if not state.done:
				state.done = true
				var cb: Callable = opts.get("on_unlocked", Callable())
				# One tap more: the player sees it worked, then goes on.
				for c in main.pressed.get_connections():
					main.pressed.disconnect(c.callable)
				if cb.is_valid():
					main.pressed.connect(cb)
		elif price != "":
			main.text = tr("Unlock the full game · %s") % price
		else:
			main.text = tr("Unlock the full game")
		main.disabled = not unlocked() and not can_buy()
		if main.disabled:
			note.text = tr("Purchases work in the Google Play version of this game.")
			note.visible = true
	var say := func(text: String) -> void:
		if is_instance_valid(note):
			note.text = text
			note.visible = text != ""
	redraw.call()
	# Lambdas on this long-lived node's signals: dropped with the card (CLAUDE.md gotcha).
	changed.connect(redraw)
	message.connect(say)
	body.tree_exiting.connect(func() -> void:
		if changed.is_connected(redraw):
			changed.disconnect(redraw)
		if message.is_connected(say):
			message.disconnect(say))
	var b := _billing()
	if price == "" and b != null and b.available:
		b.query_inapp([product()])
	return main

func _style(opts: Dictionary, key: String, node: Control) -> void:
	var c: Callable = opts.get(key, Callable())
	if c.is_valid():
		c.call(node)

## The account screen (sign in / create); it comes back to the game's Landing.
func open_account() -> void:
	if ResourceLoader.exists(ACCOUNT_SCENE):
		get_tree().paused = false
		get_tree().change_scene_to_file(ACCOUNT_SCENE)

## The account section for the game's ⚙ Options in a solo app (the hub has it in its own
## Options): who is signed in, sign in for cloud save, sign out, delete the account.
func build_account(body: Control, opts: Dictionary = {}) -> void:
	var auth := get_node_or_null("/root/Auth")
	if auth == null:
		return
	var who := Label.new()
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_theme_font_size_override("font_size", 22)
	_style(opts, "text", who)
	body.add_child(who)
	var links: Array = []
	if auth.is_logged_in():
		who.text = tr("Signed in as %s. Your progress is saved to your account.") % str(auth.display_name)
		links.append([tr("Sign out"), auth.sign_out])
		links.append([tr("Delete my account"), _ask_delete])
	else:
		who.text = tr("Sign in to save your progress to the cloud and post scores. Free.")
		links.append([tr("Sign in or create an account"), open_account])
	if not owned:
		links.append([tr("Restore purchase"), restore])
	var play_games := get_node_or_null("/root/Store/PlayGames")
	if play_games != null:
		links.append([tr("Google Play achievements"), play_games.show_achievements])
	links.append([tr("Privacy policy"), _open_privacy])
	links.append([tr("Credits & licences"), _show_credits])
	var mine: Array = []
	for l in links:
		var b := Button.new()
		b.text = str(l[0])
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 24)
		_style(opts, "bare", b)
		b.pressed.connect(l[1])
		body.add_child(b)
		if auth.is_logged_in() and l[1] in [auth.sign_out, _ask_delete]:
			mine.append(b)
	# signed out (or the account deleted) with this section open: it must not go on saying "Signed in as"
	var out := func() -> void:
		if not is_instance_valid(who):
			return
		who.text = tr("You are signed out.")
		for b in mine:
			b.visible = false
	auth.signed_out.connect(out)
	body.tree_exiting.connect(func() -> void:
		if auth.signed_out.is_connected(out):
			auth.signed_out.disconnect(out))
	_version_line(body, opts)

## The version, small, at the end of the account section. Seven taps on it show a code field
## (no hint anywhere): the reviewer unlock.
func _version_line(body: Control, opts: Dictionary) -> void:
	var ver := Label.new()
	ver.text = version_text()
	ver.add_theme_font_size_override("font_size", 18)
	ver.modulate.a = 0.6
	ver.mouse_filter = Control.MOUSE_FILTER_STOP
	_style(opts, "text", ver)
	body.add_child(ver)
	var row := HBoxContainer.new()
	row.visible = false
	var field := LineEdit.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size = Vector2(0, 56)
	field.add_theme_font_size_override("font_size", 22)
	row.add_child(field)
	var ok := Button.new()
	ok.text = tr("OK")
	ok.custom_minimum_size = Vector2(90, 56)
	ok.add_theme_font_size_override("font_size", 22)
	row.add_child(ok)
	body.add_child(row)
	var state := {"taps": 0}
	ver.gui_input.connect(func(e: InputEvent) -> void:
		# phones send a tap twice (touch + emulated mouse): count the mouse one only
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			state.taps += 1
			if state.taps >= 7:
				row.visible = true
				field.grab_focus())
	var send := func() -> void:
		if review_unlock(field.text):
			row.visible = false
			ver.text = version_text() + " ✓"
		field.text = ""
	ok.pressed.connect(send)
	field.text_submitted.connect(send.unbind(1))

func _open_delete_page() -> void:
	OS.shell_open(Config.DELETE_ACCOUNT_URL)

# ---------- delete the account, inside the app (2026-12-26) ----------
## The web page's steps name the hub's Profile screen, which a standalone app does not have, and
## Google Play asks for a way inside the app. Same server function and rules as the hub's Profile.

const DELETE_FN := "delete-account"
const ACCOUNT_FILES := ["user://store.json", "user://awards_synced.json", "user://consent.json",
		"user://online_room.json", "user://online_table.json", "user://social_prefs.json"]
var _card: CanvasLayer = null

func _ask_delete() -> void:
	var box := _open_card(tr("Delete account?"))
	_card_text(box, tr("This can't be undone. We delete everything stored online for this account: profile, friends and invites, scores and leaderboards, achievements, cloud progress, trials and purchase records, and your sign-in."))
	_card_text(box, tr("It is the same account in every %s app. A %s subscription is NOT cancelled by this: cancel it in Google Play first.") % [Brand.DEVELOPER, Brand.NAME])
	_card_text(box, tr("Type DELETE to confirm."))
	var edit := LineEdit.new()
	edit.custom_minimum_size = Vector2(0, 56)
	edit.add_theme_font_size_override("font_size", 24)
	box.add_child(edit)
	var yes := _card_button(box, tr("Delete account"), _delete_account)
	yes.add_theme_color_override("font_color", Color("#FF6B6B"))
	yes.disabled = true
	edit.text_changed.connect(func(t: String) -> void: yes.disabled = t.strip_edges().to_upper() != "DELETE")
	_card_button(box, tr("Cancel"), _close_card)

func _delete_account() -> void:
	var auth := get_node_or_null("/root/Auth")
	if auth == null or not auth.is_logged_in():
		_close_card()
		return
	var box := _open_card(tr("Deleting your account..."))
	_card_text(box, tr("Don't close the app."))
	auth.fn_call(DELETE_FN, {}, _on_account_deleted)

func _on_account_deleted(ok: bool, result: Variant, code: int) -> void:
	if not ok or not (result is Dictionary and result.get("ok", false) == true):
		var bad := _open_card(tr("Account not deleted"))
		_card_text(bad, tr("No internet connection. Connect and try again.") if code == 0
				else tr("The server couldn't delete your account (error %d). Try again; if it keeps failing, email %s.") % [code, Brand.CONTACT_EMAIL])
		_card_button(bad, tr("Retry"), _delete_account)
		_card_button(bad, tr("Cancel"), _close_card)
		return
	for f in ACCOUNT_FILES:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var auth := get_node("/root/Auth")
	auth.forget_account(auth.user_id)   # also signs out
	changed.emit()
	var box := _open_card(tr("Account deleted"))
	_card_text(box, tr("Your account and its online data were deleted."))
	_card_button(box, tr("OK"), _close_card)

## A plain card over whatever the game shows (each game has its own look; this belongs to none).
func _open_card(title: String) -> VBoxContainer:
	_close_card()
	_card = CanvasLayer.new()
	_card.layer = 120
	add_child(_card)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(mid)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = minf(640.0, get_viewport().get_visible_rect().size.x - 60.0)
	box.add_theme_constant_override("separation", 14)
	mid.add_child(box)
	_card_text(box, title, 30)
	return box

func _card_text(box: VBoxContainer, text: String, size := 21) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(l)

func _card_button(box: VBoxContainer, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func _close_card() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null

func _open_privacy() -> void:
	OS.shell_open(Config.PRIVACY_URL)

# ---------- credits and licences (2026-12-26) ----------
## The hub shows these in its Options; a standalone app has to carry them itself (the engine's MIT
## notice, the fonts' licences, CC BY credits). Only what this app ships: other games are left out.
func _show_credits() -> void:
	var box := _open_card(tr("Credits & licences"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = get_viewport().get_visible_rect().size.y * 0.62
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_card_text(list, tr("Code and games: %s. Sounds and most art are made in code.") % Brand.DEVELOPER, 20)
	for line in credit_lines():
		_card_text(list, line, 17)
	_card_text(list, tr("Third-party software and data"), 20)
	# the engine; the other entries of third_party.gd are word lists of hub games and web fonts
	var engine: Array = preload("res://scripts/common/third_party.gd").ITEMS[0]
	_card_text(list, "%s — %s (%s)" % [engine[0], tr(engine[1]), engine[2]], 17)
	var music: Node = get_node_or_null("/root/Music")
	if music != null and music.get("library") != null and music.library.has_method("credits"):
		for c in music.library.credits():
			if str(c.text) != "":
				_card_text(list, str(c.text) + ("" if str(c.url) == "" else " · " + str(c.url)), 17)
	_card_text(list, tr("Godot Engine licence and notices"), 20)
	_card_text(list, Engine.get_license_text(), 15)
	for c in Engine.get_copyright_info():
		for part in c.get("parts", []):
			_card_text(list, "%s: %s (%s)" % [str(c.get("name", "")), "; ".join(part.get("copyright", [])), str(part.get("license", ""))], 15)
	var texts := Engine.get_license_info()
	for key in texts:
		_card_text(list, "%s\n%s" % [str(key), str(texts[key])], 13)
	_card_button(box, tr("Close"), _close_card)

## The credited assets of this app that are not the studio's own, one line each.
func credit_lines() -> Array:
	var out: Array = []
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://media/CREDITS.json"))
	for a in (data.get("assets", []) if data is Dictionary else []):
		var file := str(a.get("file", ""))
		var licence := str(a.get("licence", ""))
		if licence in ["owner-proprietary", "own work"] or file.begins_with("supabase/"):
			continue
		if file.begins_with("games/") and not file.begins_with("games/%s/" % game_id()):
			continue
		var path := "res://" + file.trim_suffix("/")
		if not (ResourceLoader.exists(path) or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
			continue
		var line := "%s — %s (%s)" % [str(a.get("what", file)), str(a.get("author", "")), licence]
		if licence.to_upper().replace(" ", "-").begins_with("CC-BY") and str(a.get("url", "")) != "":
			line += " · " + str(a.url)
		out.append(line)
	return out
