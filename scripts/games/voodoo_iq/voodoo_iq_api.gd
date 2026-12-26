extends Node

## Calls the Voodoo IQ Edge Functions (supabase/functions/) as the signed-in
## player, or as a nameless guest (the free test; see "guest" below). The server generates and scores every item; this only carries
## requests and replies. One HTTPRequest per call, freed when it answers, and
## children of this node, so nothing calls back into a scene that's gone.
##
## call_fn(name, body, callback): callback(ok: bool, status: int, data: Dictionary)
## `data` is the parsed JSON reply ({error: "<code>", ...} on failure; code
## "offline" when there was no reply, "signed_out" when there's no session).

const Config = preload("res://scripts/common/config.gd")

## Blitz session-start builds a 200-item batch; give the server time.
const TIMEOUT := 25.0

## ---- guest (the free test needs no account) ----
## With nobody signed in, the game may play as a nameless guest: a Supabase anonymous
## sign-in kept in GUEST_PATH and used by this file only. The Auth autoload never sees
## it, so nothing else in the app (cloud save, the account screens) treats the player as
## signed in. The server gives a guest a bare profile and never ranks them.
const GUEST_PATH := "user://iq_guest.json"
const SaveUtil = preload("res://scripts/common/save_util.gd")

var _guest: Dictionary = {}       # {access, refresh, expires} ({} = none yet)
var _guest_loaded := false
var _guest_waiters: Array[Callable] = []

## The signed-in player's access token from the Auth autoload ("" when signed out).
func access_token() -> String:
	var auth = get_node_or_null("/root/Auth")
	if auth == null or not auth.has_method("is_logged_in") or not auth.is_logged_in():
		return ""
	return str(auth.get("access_token"))

## Signed in with a real account (a guest is not).
func is_signed_in() -> bool:
	return access_token() != ""

func _guest_state() -> Dictionary:
	if not _guest_loaded:
		_guest_loaded = true
		var d = SaveUtil.read(GUEST_PATH)
		if d is Dictionary and str(d.get("refresh", "")) != "":
			_guest = d
	return _guest

## A guest session exists on this device (made by an earlier guest_ready()).
func has_guest() -> bool:
	return not _guest_state().is_empty()

## The guest was deleted on the server: the next test starts as a new one.
func forget_guest() -> void:
	_guest = {}
	_guest_loaded = true
	SaveUtil.write(GUEST_PATH, {})

## Playing as the guest right now: nobody signed in, and a guest session exists.
func is_guest() -> bool:
	return not is_signed_in() and has_guest()

## Make sure calls can go out: a signed-in account, or else a guest session (created
## now if there is none). callback(ok: bool); false = offline, or the server has
## guests switched off.
func guest_ready(callback: Callable) -> void:
	if is_signed_in():
		callback.call(true)
		return
	_guest_token(func(token: String) -> void:
		if callback.is_valid():
			callback.call(token != ""))

## The guest's access token, refreshed or created as needed ("" = couldn't).
func _guest_token(on_token: Callable) -> void:
	var g := _guest_state()
	if not g.is_empty() and int(g.get("expires", 0)) - 90 > int(Time.get_unix_time_from_system()):
		on_token.call(str(g.get("access", "")))
		return
	_guest_waiters.append(on_token)
	if _guest_waiters.size() > 1:
		return   # one request at a time: Supabase rotates refresh tokens
	var req := HTTPRequest.new()
	req.timeout = Config.HTTP_TIMEOUT
	add_child(req)
	req.request_completed.connect(_on_guest_reply.bind(req))
	var headers := PackedStringArray(["apikey: " + Config.SUPABASE_ANON_KEY, "Content-Type: application/json"])
	var url := Config.SUPABASE_URL + "/auth/v1/signup"
	var body := {"data": {}}
	if not g.is_empty():
		url = Config.SUPABASE_URL + "/auth/v1/token?grant_type=refresh_token"
		body = {"refresh_token": str(g.get("refresh", ""))}
	if req.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		req.queue_free()
		_guest_done("")

func _on_guest_reply(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray, req: HTTPRequest) -> void:
	req.queue_free()
	var parsed = JSON.parse_string(raw.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else null
	if parsed is Dictionary and code >= 200 and code < 300 and str(parsed.get("access_token", "")) != "":
		_guest = {"access": str(parsed.access_token), "refresh": str(parsed.get("refresh_token", "")),
			"expires": int(Time.get_unix_time_from_system()) + int(parsed.get("expires_in", 3600))}
		SaveUtil.write(GUEST_PATH, _guest)
		_guest_done(str(_guest.access))
		return
	# the server no longer knows this guest (deleted, or its refresh token is spent): start over next time
	if result == HTTPRequest.RESULT_SUCCESS and code >= 400 and code < 500 and not _guest.is_empty():
		_guest = {}
		SaveUtil.write(GUEST_PATH, {})
	_guest_done("")

func _guest_done(token: String) -> void:
	var waiting := _guest_waiters
	_guest_waiters = []
	for cb in waiting:
		if cb.is_valid():
			cb.call(token)

func call_fn(fn_name: String, body: Dictionary, callback: Callable) -> void:
	var auth = get_node_or_null("/root/Auth")
	if access_token() == "":
		if has_guest():
			_guest_token(_send_as.bind(fn_name, body, callback))
		else:
			callback.call(false, 401, {"error": "signed_out"})
		return
	# Auth refreshes the hourly token first when it's about to expire (single-flight,
	# since Supabase rotates refresh tokens); every app version with accounts has it.
	if auth.has_method("_ensure_fresh_token"):
		auth._ensure_fresh_token(_send.bind(fn_name, body, callback))
	else:
		_send(true, fn_name, body, callback)

func _send(fresh: bool, fn_name: String, body: Dictionary, callback: Callable) -> void:
	var token := access_token()
	if not fresh or token == "":
		callback.call(false, 401 if token == "" else 0, {"error": "signed_out" if token == "" else "offline"})
		return
	_send_as(token, fn_name, body, callback)

func _send_as(token: String, fn_name: String, body: Dictionary, callback: Callable) -> void:
	if token == "":
		if callback.is_valid():
			callback.call(false, 0, {"error": "offline"})
		return
	var req := HTTPRequest.new()
	req.timeout = TIMEOUT
	add_child(req)
	req.request_completed.connect(_on_done.bind(req, callback))
	var headers := PackedStringArray([
		"apikey: " + Config.SUPABASE_ANON_KEY,
		"Authorization: Bearer " + token,
		"Content-Type: application/json",
	])
	var err := req.request(Config.SUPABASE_URL + "/functions/v1/" + fn_name, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		req.queue_free()
		callback.call(false, 0, {"error": "offline"})

func _on_done(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray, req: HTTPRequest, callback: Callable) -> void:
	req.queue_free()
	if not callback.is_valid():
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		callback.call(false, 0, {"error": "offline"})
		return
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	callback.call(code >= 200 and code < 300, code, data)
