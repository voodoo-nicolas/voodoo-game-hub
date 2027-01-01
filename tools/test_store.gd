extends SceneTree

## Headless test for the store (scripts/common/store.gd, paywall.gd, the
## hub's tile tags and GameInfo's promo card):
##   godot --headless --path . --script res://tools/test_store.gd
## Switches the store on in memory only (Catalog.store_config) and puts
## user://store.json back afterwards; never talks to the server or Play.

const DAY := 86400
const CACHE_PATH := "user://store.json"
## Loaded at run time: store.gd and paywall.gd name the Auth / Settings
## autoloads, which a --script test's preloads can't see yet.
var StoreScript: Script
var Paywall: Script

var fails := 0

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _run() -> void:
	await process_frame
	StoreScript = root.get_node("Store").get_script()
	Paywall = load("res://scripts/common/paywall.gd")
	var locale_before := TranslationServer.get_locale()
	TranslationServer.set_locale("en")  # the text checks are in English
	var cache_before := FileAccess.get_file_as_string(CACHE_PATH) if FileAccess.file_exists(CACHE_PATH) else ""
	_pure_rules()
	await _live_autoload()
	_quiet_check()
	if cache_before != "":
		var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
		f.store_string(cache_before)
		f.close()
	else:
		DirAccess.remove_absolute(CACHE_PATH)
	TranslationServer.set_locale(locale_before)
	print("store tests: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)

func _st(trials: Dictionary = {}, ents: Array = []) -> Dictionary:
	return {"now": 1000000, "trials": trials, "entitlements": ents}

func _pure_rules() -> void:
	var on := {"enabled": true, "trial_days": 3}
	var now := 1_000_000
	var chess := {"id": "chess"}
	var a := func(game: Dictionary, st: Dictionary, logged: bool = true, cfg: Dictionary = on, t: int = now) -> String:
		return StoreScript.access_state(game, st, t, cfg, logged).state

	# Switched off (or no manifest block): everything plays.
	ok(a.call(chess, _st(), true, {"enabled": false}) == "open", "store off = open")
	ok(StoreScript.access_state(chess, _st(), now, {}, false).allowed, "no config = allowed")
	# Two tiers (owner 2026-12-23): anything not marked standalone is free, signed out or not.
	ok(a.call({"id": "snake", "free": true}, _st(), false) == "free", "free game, signed out")
	ok(a.call(chess, _st(), false) == "free", "no tier = free")
	ok(a.call(chess, _st({"chess": now - 9 * DAY})) == "free", "a trial that ended locks nothing on a free game")
	# Standalone tier: everyone gets in, to the demo.
	var death := {"id": "death", "tier": "standalone"}
	for logged in [true, false]:
		var d: Dictionary = StoreScript.access_state(death, _st(), now, on, logged)
		ok(d.state == "demo" and d.allowed, "standalone tier = demo (signed in: %s)" % logged)
	ok(a.call(death, _st(), true, {"enabled": false}) == "open", "store off = the full game")
	# An old 3-day trial still running keeps the full game to its last second, then the demo.
	var r: Dictionary = StoreScript.access_state(death, _st({"death": now - 2 * DAY}), now, on, true)
	ok(r.state == "trial" and r.allowed and r.left == DAY, "old trial with a day left")
	ok(a.call(death, _st({"death": now - 3 * DAY + 1})) == "trial", "one second before the end")
	ok(a.call(death, _st({"death": now - 3 * DAY})) == "demo", "old trial over = demo")
	ok(a.call(death, _st({"death": float(now - DAY)})) == "trial", "JSON floats from the cache")
	ok(a.call(death, _st({"chess": now})) == "demo", "trials are per game")
	# Purchases beat trials; the subscription beats everything.
	var owned := [{"kind": "game", "game": "death", "state": "active", "expires": null}]
	ok(a.call(death, _st({}, owned)) == "owned", "a single game bought before keeps it")
	ok(a.call({"id": "creation", "tier": "standalone"}, _st({}, owned)) == "demo", "owning one doesn't unlock another")
	ok(a.call(death, _st({}, owned), false) == "owned", "owned shows even signed out (cached)")
	var sub := [{"kind": "hub", "state": "active", "expires": now + 5 * DAY}]
	ok(a.call(death, _st({}, sub)) == "subscribed", "subscription unlocks all")
	ok(a.call(death, _st({}, sub), true, on, now + 6 * DAY) == "demo", "lapsed subscription (offline)")
	ok(a.call(death, _st({}, [{"kind": "hub", "state": "grace", "expires": now - DAY}])) == "subscribed", "grace period keeps access")
	ok(a.call(death, _st({}, [{"kind": "hub", "product_id": "comp", "state": "active", "expires": null}])) == "subscribed", "free-access list")
	ok(a.call({"id": "_any"}, _st()) != "subscribed" and a.call({"id": "_any"}, _st({}, sub)) == "subscribed", "is_subscribed's question")

	# Time left text.
	ok(StoreScript.left_text(2 * DAY + 5) == "2 days", "days left")
	ok(StoreScript.left_text(DAY + 3600) == "25 hours", "hours under 2 days")
	ok(StoreScript.left_text(30) == "1 min", "never 0 min")

	# Promo cards: frequency caps, members, who can be sold to.
	var mates := [{"id": "sky_hop", "title": "Sky Hop"}]
	var counters := {"games": 3, "last": now - 3600}
	ok(StoreScript.promo_pick("snake", {"games": 2, "last": 0}, now, false, true, mates, "trial").is_empty(), "not before 3 games")
	ok(StoreScript.promo_pick("snake", {"games": 9, "last": now - 60}, now, false, true, mates, "trial").is_empty(), "not within 10 minutes")
	ok(StoreScript.promo_pick("snake", counters, now, false, true, mates, "trial").kind == "sub", "sell the subscription")
	ok(StoreScript.promo_pick("snake", counters, now, false, true, mates, "owned").get("owned", false), "owners hear about the other games")
	ok(StoreScript.promo_pick("snake", counters, now, false, false, mates, "trial").kind == "try", "can't sell (signed out / no Play): cross-promo")
	ok(StoreScript.promo_pick("snake", counters, now, true, true, mates, "subscribed").is_empty(), "members: rarer")
	var p: Dictionary = StoreScript.promo_pick("snake", {"games": 6, "last": 0}, now, true, true, mates, "subscribed")
	ok(p.get("kind", "") == "try", "members never get a sales pitch")
	ok(StoreScript.promo_pick("snake", counters, now, true, true, [], "subscribed").is_empty(), "nothing to suggest")

func _live_autoload() -> void:
	var store = root.get_node_or_null("Store")
	var catalog = root.get_node_or_null("Catalog")
	ok(store != null and catalog != null, "Store and Catalog autoloads")
	if store == null:
		return
	# The live manifest decides (on since 2026-12-11, 9fef250e); HUB_STORE=1 forces it on a PC.
	ok(store.enabled() == (bool(catalog.store_config.get("enabled", false)) if catalog.store_config is Dictionary else false)
			or OS.get_environment("HUB_STORE") == "1", "on only when the manifest says so")
	var was: Dictionary = catalog.store_config
	catalog.store_config = {"enabled": true, "trial_days": 3, "promos": true}
	ok(store.enabled(), "manifest switch")
	ok(store.game_count() >= 100 and store.game_count() < catalog.all_games().size() + 1, "game count from the catalog")
	for g in store._public_games():
		ok(not catalog.is_dev(g), "no game in development is counted: %s" % g.id)
	# Since 2026-11-19: every game $1/month; hub $4.99; 15-day trial since 2026-12-15 (docs/BILLING.md).
	ok(store.price(store.game_product("chess")) == "$1.00" and store.price(store.HUB_PRODUCT) == "$4.99", "fallback prices")
	ok(store.game_product("voodoo_iq") == "game_voodoo_iq_monthly" and store.game_of("game_voodoo_iq_monthly") == "voodoo_iq"
			and store.game_of("hub_monthly") == "", "product ids")
	ok(store.trial_end_text(3) != "", "trial end date")
	ok(store.subscription_terms() == "15 days free, then $2.99/month for 3 months, then $4.99/month", "subscription terms: " + store.subscription_terms())

	# server_now never runs behind the server's last answer.
	var saved_status: Dictionary = store.status
	var local := int(Time.get_unix_time_from_system())
	store.status = {"now": local + 5000, "fetched": local, "trials": {}, "entitlements": []}
	ok(store.server_now() >= local + 5000, "clock behind the server")
	store.status = {"now": local - 100, "fetched": local + 9999, "trials": {}, "entitlements": []}
	ok(store.server_now() == local - 100, "phone clock set back")

	# demo(): the question the games ask. The catalog here may not carry the tiers yet: set one.
	var death: Dictionary = catalog.get_game("death")
	var tier_was: String = str(death.get("tier", ""))
	death["tier"] = "standalone"
	var fresh := func(ents: Array) -> Dictionary: return {"now": local, "fetched": local, "trials": {}, "entitlements": ents}
	var member := [{"kind": "hub", "product_id": "comp", "state": "active", "expires": null}]
	store.status = fresh.call([])
	ok(store.demo("death") and not store.demo("snake") and not store.demo("no_such_game"), "demo(): only the standalone tier")
	ok(store.full_count() >= 1, "full_count")
	ok(str(store.badge(death).get("text", "")) == "✨ Free demo" and store.badge(catalog.get_game("snake")).is_empty(), "tile tags")
	store.status = fresh.call(member)
	ok(not store.demo("death") and store.badge(death).is_empty(), "a member gets the full game, no tag")
	# A friend's guest plays that visit in full; the next game opened ends it.
	store.status = fresh.call([])
	var social = root.get_node("Social")
	var pending_was: Dictionary = social.pending
	var opened := [0]
	social.pending = {"game": "death", "mode": "join"}
	store.gate(death, func(): opened[0] += 1)
	social.pending = {}
	ok(opened[0] == 1 and not store.demo("death"), "guest of a friend: full")
	store.gate(death, func(): opened[0] += 1)
	ok(opened[0] == 2 and store.demo("death"), "opened alone: demo")
	social.pending = pending_was

	# The card in every state: what it says, and its buttons while Google Play works.
	var holder := Control.new()
	root.add_child(holder)
	var texts := func(pw: Control) -> String:
		var t := ""
		for n in pw.box.find_children("*", "Label", true, false) + pw.box.find_children("*", "Button", true, false):
			t += str(n.text) + "\n"
		return t
	for g in [death, {}]:
		for ents in [[], member]:
			store.status = fresh.call(ents)
			var pw = Paywall.new(g, Callable())
			holder.add_child(pw)
			await process_frame
			var t: String = texts.call(pw)
			var who := "%s, %s" % ["game" if g else "hub", "member" if ents else "not a member"]
			ok(not t.contains("$1.00") and not t.contains("3-day"), "no single-game sale (%s)" % who)
			ok(t.contains("$4.99/month") == ents.is_empty(), "terms only for who can subscribe (%s)" % who)
			if ents.is_empty():
				ok(t.contains("15 days free, then $2.99/month for 3 months"), "terms (%s)" % who)
				pw._busy("wait")
				var on_count: int = pw._buttons.filter(func(b): return not b.disabled).size()
				ok(on_count == 1 and not pw._later.disabled, "only Not now works while waiting (%s: %d)" % [who, on_count])
				pw._on_failed("")
				ok(pw._buttons.all(func(b): return not b.disabled) and not pw.status_label.visible, "all back after a cancel (%s)" % who)
			pw.queue_free()
	# The subscription arrives while the card is open: it closes and the game goes on.
	store.status = fresh.call([])
	var went := [false]
	var pw2 = Paywall.new(death, func(): went[0] = true)
	holder.add_child(pw2)
	await process_frame
	pw2._busy("wait")
	store.status = fresh.call(member)
	store.changed.emit()
	ok(went[0], "unlocked: the card runs on_allowed")
	holder.queue_free()
	death["tier"] = tier_was

	# Sign-in errors in our words (translated by the account screen).
	var AuthScript = root.get_node("Auth").get_script()
	ok(AuthScript.friendly_error({"error_code": "invalid_credentials"}, "Invalid login credentials") == "Invalid email or password.", "wrong password")
	ok(AuthScript.friendly_error({}, "User already registered") == "This email already has an account. Sign in instead.", "already registered")
	ok(AuthScript.friendly_error({"error_code": "over_email_send_rate_limit"}, "x") == "Too many tries. Wait a few minutes and try again.", "rate limit")
	ok(AuthScript.friendly_error({}, "Something new") == "Something new", "unknown errors stay")

	# One-time items and owned games (owner 2026-12-31; first user: Chess 3D's sets).
	ok(StoreScript.is_item("chess_set_pirates") and not StoreScript.is_item("chess_set_") and not StoreScript.is_item("hub_monthly")
		and not StoreScript.is_item("game_chess_monthly"), "is_item: only the one-time products")
	store.status = fresh.call(member)
	ok(not store.owns_item("chess_set_pirates") and not store.owns_game("ink_ninja"), "a subscriber owns no set and no game")
	store.status = fresh.call([{"kind": "item", "product_id": "chess_set_pirates", "game": null, "state": "active", "expires": null},
		{"kind": "solo", "product_id": "inkninja_unlock", "game": "ink_ninja", "state": "active", "expires": null}])
	ok(store.owns_item("chess_set_pirates") and not store.owns_item("chess_set_crypt"), "owns_item: the set that was bought")
	ok(store.owns_game("ink_ninja") and not store.owns_game("voodoo_iq"), "owns_game: bought in its own app")
	ok(not store.is_subscribed() and store.demo("death"), "an item or an owned game is no subscription")
	store.status = fresh.call([{"kind": "game", "product_id": "game_chess_monthly", "game": "chess", "state": "active", "expires": local + 1000}])
	ok(store.owns_game("chess") and not store.owns_item("game_chess_monthly"), "a game bought in the hub counts as owned while it runs")
	store.status = fresh.call([{"kind": "game", "product_id": "game_chess_monthly", "game": "chess", "state": "active", "expires": local - 10}])
	ok(not store.owns_game("chess"), "and not once it ran out")
	store.status = fresh.call([])
	store._grant_fake("chess_set_pirates")
	ok(store.owns_item("chess_set_pirates") and not store.is_subscribed(), "the PC test purchase of a set gives the set, nothing else")
	ok(store.item_price("chess_set_pirates") == "", "no price until Play tells one")
	var before: Dictionary = store._pending_purchases.duplicate()
	store.buy_item("hub_monthly")        # not an item: nothing starts
	store.report_purchase("inkninja_unlock", "fake-1")
	store.report_purchase("inkninja_unlock", "")
	ok(store._pending_purchases == before, "a test purchase is never sent to the server")

	store.status = saved_status
	catalog.store_config = was
	await process_frame

## The quiet launch / resume purchase check (audit 2026-12-15): answers go out as `purchased`,
## no "found N" message; a Restore in flight still gets its message; Store skips confirmed tokens.
func _quiet_check() -> void:
	var b = load("res://scripts/common/store_billing.gd").new()
	var got: Array = []
	var msgs: Array = []
	b.purchased.connect(func(pid, tok): got.append([pid, tok]))
	b.restored.connect(func(n): msgs.append(n))
	var one := {"response_code": 0, "purchases": [{"purchase_state": 1, "product_ids": ["hub_monthly"], "purchase_token": "t1"}]}
	b._quiet_left = 2
	b._on_purchases(one)
	b._on_purchases({"response_code": 0, "purchases": []})
	ok(got.size() == 1 and msgs.is_empty() and b._quiet_left == 0, "quiet check: purchase passed on, no message")
	b._restore_left = 2
	b._restore_found = 0
	b._on_purchases(one)
	b._on_purchases({"response_code": 0, "purchases": []})
	ok(msgs == [1], "Restore still reports what it found")
	b.free()
	var store = root.get_node("Store")
	var v_before: Dictionary = store._verified.duplicate()
	var p_before: Dictionary = store._pending_purchases.duplicate()
	store._verified["zz_tok"] = true
	store._on_purchased("hub_monthly", "zz_tok")
	ok(not store._pending_purchases.has("zz_tok"), "a confirmed token is not sent again")
	store._verified = v_before
	store._pending_purchases = p_before
