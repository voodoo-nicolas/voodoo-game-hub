extends Node

## First-ever autoload in this project. Wraps Supabase Auth + PostgREST calls
## over plain HTTPRequest -- there's no official Godot Supabase SDK. Every
## network call follows hub.gd's established convention: an ephemeral
## HTTPRequest child, queue_free() from inside its own completion callback
## (never free() -- see CLAUDE.md's crash gotcha about freeing mid-signal),
## every parse guarded by a type check, every failure silent/graceful so a
## flaky network never blocks play.
##
## The publishable/anon key below is meant to be public (it ships inside the
## APK either way) -- it only grants what Row Level Security policies on the
## Supabase project allow. Never put the secret/service_role key here.

const SaveUtil = preload("res://scripts/common/save_util.gd")
const Config = preload("res://scripts/common/config.gd")

const SUPABASE_URL := Config.SUPABASE_URL
const SUPABASE_ANON_KEY := Config.SUPABASE_ANON_KEY
const SESSION_PATH := "user://auth_session.json"

signal signed_in(user_id: String, display_name: String)
signal signed_out()
signal auth_error(context: String, message: String)

var access_token: String = ""
var refresh_token: String = ""
var expires_at: int = 0
var user_id: String = ""
var display_name: String = ""

## Callbacks waiting on the refresh currently in flight. Supabase rotates the
## refresh token on every use, so two overlapping refreshes would spend the
## same token twice -- the second is rejected as reuse and can revoke the
## whole session. Every caller joins the one refresh instead.
var _refresh_waiters: Array[Callable] = []

func _ready() -> void:
	# Keep working while a game is paused (GameInfo pauses the tree).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_session()
	# Launched with a saved session: hold uploads at once if this device's progress isn't
	# this account's yet (the question shows once the screens are up).
	if is_logged_in():
		_check_progress_owner.call_deferred()
	if refresh_token != "":
		_refresh_session(Callable())  # silent background refresh on launch

func is_logged_in() -> bool:
	return access_token != "" and user_id != ""

func get_display_name() -> String:
	return display_name

## Pure reconciliation rule, pulled out for headless testing: the higher of
## the two always wins, so neither a fresh local high score nor an existing
## cloud one is ever silently lost.
func merge_stat(local_value: int, cloud_value: int) -> int:
	return max(local_value, cloud_value)

## Pure expiry check, pulled out for headless testing. The 60s grace period
## means a token that's about to expire gets refreshed proactively rather
## than failing mid-request.
func needs_refresh(now: int, token_expires_at: int) -> bool:
	return now >= token_expires_at - 60

# ---------- public API ----------

func sign_up(email: String, password: String, chosen_display_name: String) -> void:
	var body := {"email": email, "password": password, "data": {"display_name": chosen_display_name}}
	_request(HTTPClient.METHOD_POST, "/auth/v1/signup", body, PackedStringArray(), func(ok, parsed, code):
		if code == 0:   # 2026-12-23: offline is not "Sign up failed."
			auth_error.emit("sign_up", "No internet connection. Connect and try again.")
			return
		if not ok or typeof(parsed) != TYPE_DICTIONARY:
			auth_error.emit("sign_up", _extract_error(parsed, "Sign up failed."))
			return
		if not parsed.has("access_token"):
			auth_error.emit("sign_up", "Check your email to confirm your account, then sign in.")
			return
		_apply_session(parsed, chosen_display_name)
	)

func sign_in(email: String, password: String) -> void:
	var body := {"email": email, "password": password}
	_request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password", body, PackedStringArray(), func(ok, parsed, code):
		if code == 0:   # 2026-12-23: never reached the server; it used to say "Invalid email or password."
			auth_error.emit("sign_in", "No internet connection. Connect and try again.")
			return
		if not ok or typeof(parsed) != TYPE_DICTIONARY or not parsed.has("access_token"):
			auth_error.emit("sign_in", _extract_error(parsed, "Invalid email or password."))
			return
		_apply_session(parsed, _extract_display_name(parsed))
	)

func sign_out() -> void:
	# A remembered account (this device's quick sign-in) only leaves this screen: its token
	# stays valid and stored, so signing back in is two taps. Forget it to revoke it.
	if user_id != "" and is_remembered(user_id):
		_clear_session()
		signed_out.emit()
		return
	if access_token != "":
		var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
		_request(HTTPClient.METHOD_POST, "/auth/v1/logout", {}, headers, func(_ok, _parsed, _code): pass)
	_clear_session()
	signed_out.emit()

## Sends the reset email whose link opens Config.RESET_PAGE_URL (without
## redirect_to the link lands on the project's Site URL and the reset never
## works). Supabase answers 200 whether or not the email has an account, so the
## UI can say "check your email" on success; real failures (offline, rate
## limit) are reported through `reset_requested` instead of being swallowed.
signal reset_requested(ok: bool, message: String)

func request_password_reset(email: String) -> void:
	var body := {"email": email}
	var path := "/auth/v1/recover?redirect_to=" + Config.RESET_PAGE_URL.uri_encode()
	_request(HTTPClient.METHOD_POST, path, body, PackedStringArray(), _on_reset_reply)

func _on_reset_reply(ok: bool, parsed: Variant, code: int) -> void:
	if ok:
		reset_requested.emit(true, "")
	elif code == 429:
		reset_requested.emit(false, "Too many reset emails. Wait a few minutes and try again.")
	elif code == 0:
		reset_requested.emit(false, "No connection. Check your internet and try again.")
	else:
		reset_requested.emit(false, _extract_error(parsed, "Couldn't send the reset email. Try again later."))

# ---------- Google / Facebook (OAuth through Supabase) ----------
#
# The app has no deep link, so the browser can't hand the session back
# directly. Flow: open `oauth_url(provider)` in the browser; Supabase signs the
# player in with the provider and redirects to docs/auth-callback.html, which
# shows (and copies) a one-time sign-in code "VGH1.<refresh token>". Back in the
# app, `sign_in_with_code()` swaps that for a session. The providers must be
# enabled in the Supabase dashboard (Authentication > Sign In / Providers).

const CODE_PREFIX := "VGH1."
const PROVIDERS := ["google", "facebook"]

func oauth_url(provider: String) -> String:
	return "%s/auth/v1/authorize?provider=%s&redirect_to=%s" % [SUPABASE_URL, provider, Config.AUTH_CALLBACK_URL.uri_encode()]

## Asks the server whether `provider` is switched on (Authentication > Sign In /
## Providers). Without this the browser opens on a bare "provider is not
## enabled" error page. on_done.call(true/false), or null when the answer is
## unknown (offline, odd reply): callers then just try the browser.
func provider_enabled(provider: String, on_done: Callable) -> void:
	_request(HTTPClient.METHOD_GET, "/auth/v1/settings", {}, PackedStringArray(), func(ok, parsed, _code):
		var external = parsed.get("external", null) if typeof(parsed) == TYPE_DICTIONARY else null
		if not ok or typeof(external) != TYPE_DICTIONARY or not external.has(provider):
			_safe_call(on_done, [null])
			return
		_safe_call(on_done, [bool(external[provider])])
	)

static func looks_like_code(text: String) -> bool:
	return text.strip_edges().begins_with(CODE_PREFIX) and text.strip_edges().length() > CODE_PREFIX.length() + 8

func sign_in_with_code(code: String) -> void:
	var token := code.strip_edges().trim_prefix(CODE_PREFIX)
	if token == "":
		auth_error.emit("sign_in", "That sign-in code isn't valid.")
		return
	var body := {"refresh_token": token}
	_request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", body, PackedStringArray(), func(ok, parsed, _code):
		if not ok or typeof(parsed) != TYPE_DICTIONARY or not parsed.has("access_token"):
			auth_error.emit("sign_in", "That sign-in code expired or was already used. Start again.")
			return
		_apply_session(parsed, _extract_display_name(parsed))
	)

## Browser URL that connects `provider` to the account that's signed in now
## (needs "Manual linking" on in the dashboard). on_done.call(url or "", message).
func link_identity_url(provider: String, on_done: Callable) -> void:
	_ensure_fresh_token(_link_with_token.bind(provider, on_done))

func _link_with_token(ok: bool, provider: String, on_done: Callable) -> void:
	if not ok:
		_safe_call(on_done, ["", "Sign in first."])
		return
	var path := "/auth/v1/user/identities/authorize?provider=%s&skip_http_redirect=true&redirect_to=%s" \
		% [provider, (Config.AUTH_CALLBACK_URL + "?mode=link").uri_encode()]
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
	_request(HTTPClient.METHOD_GET, path, {}, headers, func(ok2, parsed, _code):
		if ok2 and typeof(parsed) == TYPE_DICTIONARY and str(parsed.get("url", "")) != "":
			_safe_call(on_done, [str(parsed["url"]), ""])
		else:
			_safe_call(on_done, ["", _extract_error(parsed, "Couldn't start linking. Try again later.")])
	)

## Providers already connected to this account ("email", "google", ...):
## on_done.call(Array of String), or null offline / signed out.
func fetch_identities(on_done: Callable) -> void:
	_ensure_fresh_token(_identities_with_token.bind(on_done))

func _identities_with_token(ok: bool, on_done: Callable) -> void:
	if not ok:
		_safe_call(on_done, [null])
		return
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
	_request(HTTPClient.METHOD_GET, "/auth/v1/user", {}, headers, func(ok2, parsed, _code):
		if not ok2 or typeof(parsed) != TYPE_DICTIONARY:
			_safe_call(on_done, [null])
			return
		var found: Array = []
		var ids = parsed.get("identities", [])
		if typeof(ids) == TYPE_ARRAY:
			for i in ids:
				if typeof(i) == TYPE_DICTIONARY:
					found.append(str(i.get("provider", "")))
		_safe_call(on_done, [found])
	)

## Reads the caller's own `field_name` from player_stats, merges with
## `local_value` by taking the max (so pre-login local progress is never
## lost), pushes the merged value back if the cloud was behind, and reports
## the merged value via `on_done`. Falls back to `local_value` unchanged if
## not logged in or the network is unavailable.
func reconcile_stat(field_name: String, local_value: int, on_done: Callable) -> void:
	_ensure_fresh_token(func(ok):
		if not ok:
			_safe_call(on_done, [local_value])
			return
		var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
		_request(HTTPClient.METHOD_GET, "/rest/v1/player_stats?select=" + field_name, {}, headers, func(ok2, parsed, _code):
			var cloud_value := 0
			if ok2 and typeof(parsed) == TYPE_ARRAY and parsed.size() > 0 and typeof(parsed[0]) == TYPE_DICTIONARY:
				cloud_value = int(parsed[0].get(field_name, 0))
			var merged: int = merge_stat(local_value, cloud_value)
			if merged > cloud_value:
				push_stat(field_name, merged)
			_safe_call(on_done, [merged])
		)
	)

func push_stat(field_name: String, value: int) -> void:
	if progress_pending:
		return   # this device's progress isn't this account's yet (asked on sign-in)
	_ensure_fresh_token(func(ok):
		if not ok:
			return
		var body := {}
		body[field_name] = value
		var headers: PackedStringArray = ["Authorization: Bearer " + access_token, "Prefer: return=minimal"]
		_request(HTTPClient.METHOD_PATCH, "/rest/v1/player_stats", body, headers, func(_ok2, _parsed, _code): pass)
	)

# ---------- leaderboards ----------
#
# One row per player per game in the public `scores` table (set up by
# docs/leaderboards.sql, run once in the Supabase SQL editor). Anyone can
# read it; a signed-in player can only write their own row, and a trigger
# keeps the higher of the old and new score.

## Posts `score` as this player's best for `game` (ignored if lower than
## what's there). Does nothing when signed out or offline.
func submit_score(game: String, score: int) -> void:
	if not _score_allowed(game, score):
		return   # held, or only the device's older (declined) best: see whose-progress below
	_ensure_fresh_token(_post_score.bind(game, score))

func _post_score(ok: bool, game: String, score: int) -> void:
	if not ok:
		return
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token,
		"Prefer: resolution=merge-duplicates,return=minimal"]
	var body := {"user_id": user_id, "game": game, "score": score,
		"display_name": display_name if display_name != "" else "Player"}
	_request(HTTPClient.METHOD_POST, "/rest/v1/scores?on_conflict=user_id,game", body, headers, _ignore_reply)

func _ignore_reply(_ok: bool, _parsed: Variant, _code: int) -> void:
	pass

## Top `limit` rows for `game`: on_done.call(rows) with rows an Array of
## {display_name, score, user_id}, or null if leaderboards aren't set up or
## the network is down. Works signed out too.
func fetch_leaderboard(game: String, limit: int, on_done: Callable) -> void:
	var path := "/rest/v1/scores?select=display_name,score,user_id&game=eq.%s&order=score.desc,updated_at.asc&limit=%d" \
		% [game.uri_encode(), limit]
	_request(HTTPClient.METHOD_GET, path, {}, PackedStringArray(), _on_leaderboard.bind(on_done))

func _on_leaderboard(ok: bool, parsed: Variant, _code: int, on_done: Callable) -> void:
	_safe_call(on_done, [parsed if ok and typeof(parsed) == TYPE_ARRAY else null])

## Best rows for `game` among `user_ids` (friends + me), same shape as
## fetch_leaderboard. Since v0.25.
func fetch_leaderboard_for(game: String, user_ids: Array, on_done: Callable) -> void:
	if user_ids.is_empty():
		_safe_call.call_deferred(on_done, [[]])
		return
	var path := "/rest/v1/scores?select=display_name,score,user_id&game=eq.%s&user_id=in.(%s)&order=score.desc,updated_at.asc&limit=100" \
		% [game.uri_encode(), ",".join(PackedStringArray(user_ids))]
	_request(HTTPClient.METHOD_GET, path, {}, PackedStringArray(), _on_leaderboard.bind(on_done))

## This player's rank on every board, for the hub's leaderboard screen:
## on_done.call(rows) with rows [{game, score}] (or null offline).
func fetch_my_scores(on_done: Callable) -> void:
	if not is_logged_in():
		_safe_call.call_deferred(on_done, [null])
		return
	var path := "/rest/v1/scores?select=game,score&user_id=eq.%s" % user_id
	_request(HTTPClient.METHOD_GET, path, {}, PackedStringArray(), _on_leaderboard.bind(on_done))

## My Terms/Privacy acceptances on the server, newest first (Consent.restore):
## on_done.call(rows) with rows [{doc_type, doc_version, age_bracket}] (or null
## offline / signed out / before 20261013020000_user_consents.sql is run).
func fetch_my_consents(on_done: Callable) -> void:
	if not is_logged_in():
		_safe_call.call_deferred(on_done, [null])
		return
	_ensure_fresh_token(_fetch_consents_with_token.bind(on_done))

func _fetch_consents_with_token(ok: bool, on_done: Callable) -> void:
	if not ok:
		_safe_call(on_done, [null])
		return
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
	var path := "/rest/v1/user_consents?select=doc_type,doc_version,age_bracket&user_id=eq.%s&order=accepted_at.desc" % user_id
	_request(HTTPClient.METHOD_GET, path, {}, headers, _on_consents.bind(on_done))

func _on_consents(ok: bool, parsed: Variant, _code: int, on_done: Callable) -> void:
	_safe_call(on_done, [parsed if ok and typeof(parsed) == TYPE_ARRAY else null])

## Calls a Postgres function (`/rest/v1/rpc/<fn>`) as the signed-in player:
## on_done.call(ok, result). ok is false when signed out, offline, or the
## function doesn't exist yet (its SQL not run). Since v0.25.
func db_call(fn: String, args: Dictionary, on_done: Callable) -> void:
	if progress_pending and HELD_FNS.has(fn):
		_safe_call(on_done, [false, null])   # held until the player answers; callers retry later
		return
	_ensure_fresh_token(_db_call_with_token.bind(fn, args, on_done))

func _db_call_with_token(ok: bool, fn: String, args: Dictionary, on_done: Callable) -> void:
	if not ok:
		_safe_call(on_done, [false, null])
		return
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
	_request(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, args, headers, _on_db_call.bind(on_done))

func _on_db_call(ok: bool, parsed: Variant, _code: int, on_done: Callable) -> void:
	_safe_call(on_done, [ok, parsed])

## Calls an Edge Function (`/functions/v1/<fn>`) as the signed-in player:
## on_done.call(ok, parsed, code). code 0 = no connection. Since v0.42
## (account deletion).
func fn_call(fn: String, body: Dictionary, on_done: Callable) -> void:
	_ensure_fresh_token(_fn_call_with_token.bind(fn, body, on_done))

func _fn_call_with_token(ok: bool, fn: String, body: Dictionary, on_done: Callable) -> void:
	if not ok:
		_safe_call(on_done, [false, null, 0])
		return
	var headers: PackedStringArray = ["Authorization: Bearer " + access_token]
	_request(HTTPClient.METHOD_POST, "/functions/v1/" + fn, body, headers, _on_fn_call.bind(on_done))

func _on_fn_call(ok: bool, parsed: Variant, code: int, on_done: Callable) -> void:
	_safe_call(on_done, [ok, parsed, code])

# ---------- session lifecycle ----------

func _apply_session(parsed: Dictionary, name_hint: String) -> void:
	access_token = str(parsed.get("access_token", ""))
	refresh_token = str(parsed.get("refresh_token", ""))
	var expires_in: int = int(parsed.get("expires_in", 3600))
	expires_at = int(Time.get_unix_time_from_system()) + expires_in
	if parsed.has("user") and typeof(parsed.user) == TYPE_DICTIONARY:
		user_id = str(parsed.user.get("id", ""))
	display_name = name_hint if name_hint != "" else "Player"
	_save_session()
	# Every new session (sign-in, refresh: Supabase rotates the token each time) keeps a
	# remembered account's stored token current.
	_load_known()
	if remember_me or is_remembered(user_id):
		var email := ""
		if parsed.has("user") and typeof(parsed.user) == TYPE_DICTIONARY:
			email = str(parsed.user.get("email", ""))
		_remember(user_id, display_name, email, refresh_token)
	_check_progress_owner()   # before signed_in: syncs that start on it are already held
	signed_in.emit(user_id, display_name)

func _extract_display_name(parsed: Dictionary) -> String:
	if parsed.has("user") and typeof(parsed.user) == TYPE_DICTIONARY:
		var meta = parsed.user.get("user_metadata", {})
		if typeof(meta) == TYPE_DICTIONARY:
			# Google/Facebook put the name in full_name / name instead.
			for key in ["display_name", "full_name", "name"]:
				if str(meta.get(key, "")) != "":
					return str(meta[key])
	return ""

func _extract_error(parsed, fallback: String) -> String:
	if typeof(parsed) == TYPE_DICTIONARY:
		for key in ["error_description", "msg", "message"]:
			if parsed.has(key) and str(parsed[key]) != "":
				return friendly_error(parsed, str(parsed[key]))
	return fallback

## Supabase answers in its own English. The ones a player can meet get our words, which are
## translated (es.json); anything else stays as the server said it.
static func friendly_error(parsed: Dictionary, message: String) -> String:
	var code := str(parsed.get("error_code", ""))
	var m := message.to_lower()
	if code == "invalid_credentials" or m.contains("invalid login credentials"):
		return "Invalid email or password."
	if code == "email_not_confirmed" or m.contains("email not confirmed"):
		return "Check your email to confirm your account, then sign in."
	if code in ["user_already_exists", "email_exists"] or m.contains("already registered"):
		return "This email already has an account. Sign in instead."
	if code == "weak_password" or m.contains("password should be"):
		return "That password is too weak. Use a longer one."
	if code in ["validation_failed", "email_address_invalid"] and m.contains("email") or m.contains("invalid format"):
		return "That email address doesn't look right."
	if code.begins_with("over_") or m.contains("rate limit") or m.contains("for security purposes"):
		return "Too many tries. Wait a few minutes and try again."
	return message

## Only a definite rejection from Supabase (4xx: token revoked, expired or
## already used) signs the player out. A network failure -- offline, timeout,
## server hiccup -- keeps the stored session so it can refresh next time;
## launching the app on a plane must not log anyone out.
func _refresh_session(on_done: Callable) -> void:
	_refresh_waiters.append(on_done)
	if _refresh_waiters.size() > 1:
		return  # a refresh is already in flight; wait for its result
	var body := {"refresh_token": refresh_token}
	_request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", body, PackedStringArray(), func(ok, parsed, code):
		var success: bool = ok and typeof(parsed) == TYPE_DICTIONARY and parsed.has("access_token")
		if success:
			_apply_session(parsed, display_name)
		# elif code >= 400 and code < 500:
		# 2026-12-23: 429 (too many requests) and 408 (timeout) are not a refused token; signing
		# the player out on them also erased the remembered account.
		elif code >= 400 and code < 500 and code != 429 and code != 408:
			_forget_local(user_id)   # its stored quick sign-in token is dead too
			_clear_session()
			signed_out.emit()
		var waiters := _refresh_waiters
		_refresh_waiters = []
		for cb in waiters:
			_safe_call(cb, [success])
	)

## Refreshes first if the access token is expired or about to be (60s grace),
## then calls on_ready(true/false). false means "not logged in or refresh
## failed" -- callers should degrade to local-only behavior, never block play.
func _ensure_fresh_token(on_ready: Callable) -> void:
	if not is_logged_in():
		on_ready.call(false)
		return
	var now := int(Time.get_unix_time_from_system())
	if needs_refresh(now, expires_at):
		_refresh_session(on_ready)
	else:
		on_ready.call(true)

func _load_session() -> void:
	var data = SaveUtil.read(SESSION_PATH)
	if data == null:
		return
	access_token = str(data.get("access_token", ""))
	refresh_token = str(data.get("refresh_token", ""))
	expires_at = int(data.get("expires_at", 0))
	user_id = str(data.get("user_id", ""))
	display_name = str(data.get("display_name", ""))

func _save_session() -> void:
	SaveUtil.write(SESSION_PATH, {
		"access_token": access_token,
		"refresh_token": refresh_token,
		"expires_at": expires_at,
		"user_id": user_id,
		"display_name": display_name,
	})

func _clear_session() -> void:
	progress_pending = false   # signed out before answering: nothing was given
	access_token = ""
	refresh_token = ""
	expires_at = 0
	user_id = ""
	display_name = ""
	SaveUtil.delete(SESSION_PATH)

# ---------- whose progress is on this device (owner 2026-11-20: ask first) ----------
# Games keep one set of saves per device, not per account. Before 0.43 whatever was played
# signed out (or by another account on this phone) went up to whoever signed in next. Now:
# the device remembers whose progress it holds; when someone else signs in and there is
# progress to give, nothing goes up until they answer "Add the progress on this device to
# NAME?" (Social shows the card). Add = as before. Keep it off = the badges already on the
# device are never sent for this account, and each leaderboard only gets scores beyond the
# device's best at that moment. Game saves themselves stay on the device either way.

const PROGRESS_PATH := "user://progress_owner.json"
const AchievementsLib = preload("res://scripts/common/achievements.gd")
## Server calls that carry the device's progress (packs call them too: one gate covers all).
const HELD_FNS := ["xp_report", "save_game_progress"]
## Raised while waiting for the answer (name = who just signed in).
signal progress_question(name: String)
signal progress_answered(added: bool)
var progress_pending := false

func _progress() -> Dictionary:
	var d = SaveUtil.read(PROGRESS_PATH)
	return d if d is Dictionary else {}

## A game opened while signed out: the device now holds a guest's progress.
func note_play() -> void:
	if is_logged_in():
		return
	var d := _progress()
	if str(d.get("uid", "")) != "" or not bool(d.get("dirty", false)):
		SaveUtil.write(PROGRESS_PATH, {"uid": "", "dirty": true})

func _check_progress_owner() -> void:
	var d := _progress()
	var owner := str(d.get("uid", ""))
	if owner == user_id:
		return   # mine (a token refresh lands here too)
	var someone := owner != "" or bool(d.get("dirty", false))
	if not someone or not _device_has_progress():
		_set_owner(user_id, {})   # a fresh device: nothing to give, nothing to ask
		return
	progress_pending = true
	progress_question.emit(display_name)

## Anything a game recorded: badges, or a game opened at all. Fresh installs have neither.
## Tests set this to 0 / 1 to fake a fresh or a played-on device (-1 = look at the files).
var _test_has_progress := -1

func _device_has_progress() -> bool:
	if _test_has_progress >= 0:
		return _test_has_progress == 1
	if not AchievementsLib.collect_awards([]).is_empty():
		return true
	return FileAccess.file_exists("user://recent_games.json") and FileAccess.get_file_as_string("user://recent_games.json").length() > 2

## The player's answer (Social's card). added = give the device's progress to this account.
func answer_progress(added: bool) -> void:
	if not is_logged_in():
		progress_pending = false
		return
	var extra := {}
	if not added:
		extra = {"declined": true, "floors": _device_bests()}
	_set_owner(user_id, extra)
	progress_pending = false
	progress_answered.emit(added)

func _set_owner(uid: String, extra: Dictionary) -> void:
	var d := {"uid": uid, "dirty": false}
	d.merge(extra, true)
	SaveUtil.write(PROGRESS_PATH, d)

## Scores while declined: each leaderboard only gets scores beyond the device's best at the
## moment of the answer (that best wasn't this player's).
func _score_allowed(game: String, score: int) -> bool:
	if progress_pending:
		return false
	var d := _progress()
	if not bool(d.get("declined", false)) or str(d.get("uid", "")) != user_id:
		return true
	var floors: Dictionary = d.get("floors", {}) if d.get("floors") is Dictionary else {}
	return score > int(floors.get(game, -1))

## Every game's "Best score" on this device (GameInfo's user://stats_<id>.json), and the badge
## count for the badges board: the floors when the player keeps the device's progress off.
func _device_bests() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("stats_") and f.ends_with(".json"):
			var s = SaveUtil.read("user://" + f)
			if s is Dictionary and s.has("Best score"):
				out[f.trim_prefix("stats_").trim_suffix(".json")] = int(s["Best score"])
	out[AchievementsLib.BOARD_ID] = AchievementsLib.total_unlocked()
	return out

# ---------- this device's accounts: "remember me" (owner 2026-11-20) ----------
# "A remember me / quick log-in option for trusted devices: select them, hit confirm."
# Signing in with Remember me on (the default) keeps that account's refresh token in an
# encrypted file on this device. The sign-in screen lists them: tap one, confirm, done.
# The file never leaves the device; Forget revokes the token on the server and deletes it.

const KNOWN_PATH := "user://known_accounts.dat"
const KNOWN_MAX := 5
signal known_changed

## The sign-in screen's "Remember me on this device" box (kept between launches).
var remember_me: bool = true
var _known: Array = []   # [{user_id, name, email, token, last}] newest first
var _known_loaded := false

## This device's remembered accounts, newest first, without their tokens.
func known_accounts() -> Array:
	_load_known()
	return _known.map(func(e): return {"user_id": e.user_id, "name": e.name,
		"email_hint": email_hint(str(e.email)), "last": e.last})

func is_remembered(uid: String) -> bool:
	_load_known()
	return uid != "" and _known.any(func(e): return e.user_id == uid)

func set_remember_me(on: bool) -> void:
	_load_known()
	remember_me = on
	_save_known()

## "nico@gmail.com" -> "ni•••@gmail.com": enough to tell two accounts apart on a shared screen.
static func email_hint(email: String) -> String:
	var at := email.find("@")
	if at <= 0:
		return ""
	return email.substr(0, mini(2, at)) + "•••" + email.substr(at)

## Two-tap sign-in with a remembered account. on_done(ok: bool, why: String):
## why = "" (ok), "offline" (kept, try again), "expired" (forgotten: sign in again once).
func quick_sign_in(uid: String, on_done: Callable) -> void:
	_load_known()
	var found: Array = _known.filter(func(e): return e.user_id == uid)
	if found.is_empty():
		_safe_call(on_done, [false, "expired"])
		return
	var e: Dictionary = found[0]
	_request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": e.token},
		PackedStringArray(), _on_quick_reply.bind(e, on_done))

func _on_quick_reply(ok: bool, parsed: Variant, code: int, e: Dictionary, on_done: Callable) -> void:
	if ok and typeof(parsed) == TYPE_DICTIONARY and parsed.has("access_token"):
		_apply_session(parsed, str(e.name))
		_safe_call(on_done, [true, ""])
	elif code >= 400 and code < 500 and code != 429 and code != 408:   # 2026-12-23: see _refresh
		_forget_local(str(e.user_id))   # revoked / used up elsewhere: sign in once more to remember it again
		_safe_call(on_done, [false, "expired"])
	else:
		_safe_call(on_done, [false, "offline"])

## Removes an account from this device and revokes its stored token on the server.
func forget_account(uid: String) -> void:
	_load_known()
	var found: Array = _known.filter(func(e): return e.user_id == uid)
	_forget_local(uid)
	if uid == user_id:
		sign_out()   # not remembered any more: a real sign-out (revokes the session)
		return
	if not found.is_empty():
		# Swap the stored token for an access token, then end that session (scope=local: only it).
		_request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": found[0].token},
			PackedStringArray(), _on_forget_token)

func _on_forget_token(ok: bool, parsed: Variant, _code: int) -> void:
	if ok and typeof(parsed) == TYPE_DICTIONARY and parsed.has("access_token"):
		var headers: PackedStringArray = ["Authorization: Bearer " + str(parsed.access_token)]
		_request(HTTPClient.METHOD_POST, "/auth/v1/logout?scope=local", {}, headers, _ignore_reply)

func _remember(uid: String, name: String, email: String, token: String) -> void:
	if uid == "" or token == "":
		return
	_load_known()
	var old: Array = _known.filter(func(e): return e.user_id == uid)
	if email == "" and not old.is_empty():
		email = str(old[0].email)   # a refresh reply may leave the email out
	_known = _known.filter(func(e): return e.user_id != uid)
	_known.push_front({"user_id": uid, "name": name, "email": email, "token": token,
		"last": int(Time.get_unix_time_from_system())})
	if _known.size() > KNOWN_MAX:
		_known.resize(KNOWN_MAX)
	_save_known()
	known_changed.emit()

func _forget_local(uid: String) -> void:
	_load_known()
	var n := _known.size()
	_known = _known.filter(func(e): return e.user_id != uid)
	if _known.size() != n:
		_save_known()
		known_changed.emit()

## The file is encrypted with a key tied to this device, so a copied file is useless elsewhere.
static func _known_key() -> String:
	return "viral-known-v1:" + OS.get_unique_id()

func _load_known() -> void:
	if _known_loaded:
		return
	_known_loaded = true
	var path := KNOWN_PATH
	if not FileAccess.file_exists(path):
		path = KNOWN_PATH + ".tmp"   # a write cut off between delete and rename (Windows) left only this
		if not FileAccess.file_exists(path):
			return
	var f := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, _known_key())
	if f == null:
		return   # another device's file, or damaged: start empty
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	remember_me = bool(data.get("remember", true))
	for e in data.get("accounts", []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("user_id", "")) != "" and str(e.get("token", "")) != "":
			_known.append({"user_id": str(e.user_id), "name": str(e.get("name", "")), "email": str(e.get("email", "")),
				"token": str(e.token), "last": int(e.get("last", 0))})

## Written to a temp file and renamed over the real one (audit 2026-12-15): a write cut off by the
## app being killed used to leave a damaged file, and every remembered account was lost.
func _save_known() -> void:
	var tmp := KNOWN_PATH + ".tmp"
	var f := FileAccess.open_encrypted_with_pass(tmp, FileAccess.WRITE, _known_key())
	if f == null:
		return
	f.store_string(JSON.stringify({"remember": remember_me, "accounts": _known}))
	f.close()
	DirAccess.rename_absolute(tmp, KNOWN_PATH)

# ---------- low-level HTTP helper ----------

## on_done is called as on_done(ok: bool, parsed: Variant, response_code: int).
## `parsed` is a Dictionary or Array on success, {} if the body didn't parse
## as either. `ok` is only true for a 2xx response with a request that
## actually completed -- callers must not assume `parsed` is populated just
## because `ok` is true (a 2xx with an empty/malformed body still reports ok).
func _request(method: HTTPClient.Method, path: String, body: Dictionary, extra_headers: PackedStringArray, on_done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = Config.HTTP_TIMEOUT
	add_child(http)
	http.request_completed.connect(func(result, response_code, _headers, response_body):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			on_done.call(false, {}, response_code)
			return
		var ok: bool = response_code >= 200 and response_code < 300
		# JSON.new().parse, not JSON.parse_string: some replies (a void RPC,
		# a 204) have an empty body, and parse_string logs an ERROR for those.
		var parsed = null
		var text: String = response_body.get_string_from_utf8()
		if not text.strip_edges().is_empty():
			var json := JSON.new()
			if json.parse(text) == OK:
				parsed = json.data
		if typeof(parsed) != TYPE_DICTIONARY and typeof(parsed) != TYPE_ARRAY:
			# A Postgres function can return a plain value ("ABC123", true).
			on_done.call(ok, parsed if parsed != null else {}, response_code)
			return
		on_done.call(ok, parsed, response_code)
	)

	var headers: PackedStringArray = ["apikey: " + SUPABASE_ANON_KEY, "Content-Type: application/json"]
	for h in extra_headers:
		headers.append(h)

	# A POST always carries a JSON body: PostgREST functions with no
	# arguments still want "{}".
	var body_str: String = "" if body.is_empty() and method != HTTPClient.METHOD_POST else JSON.stringify(body)
	var err := http.request(SUPABASE_URL + path, headers, method, body_str)
	if err != OK:
		http.queue_free()
		# Still report failure: request_completed never fires for a request that
		# didn't start, and callers wait on this callback to re-enable their UI.
		# Dropping it silently leaves the sign-in button disabled forever.
		on_done.call(false, {}, 0)

## Game scenes pass lambdas/methods that may belong to a scene the player has
## already left by the time the network answers; skip those quietly.
static func _safe_call(cb: Callable, args: Array) -> void:
	if cb.is_valid():
		cb.callv(args)
