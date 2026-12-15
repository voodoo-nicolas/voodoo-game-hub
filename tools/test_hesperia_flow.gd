extends SceneTree
## Scripted playthrough of Hesperia's story logic (no rendering): every quest must be completable in order,
## each step's text must name a place that exists, and every map must load.
##   godot --headless --path . --script res://tools/test_hesperia_flow.gd
const Data = preload("res://scripts/games/hesperia/data.gd")
const WS = preload("res://scripts/games/hesperia/world_state.gd")
const Cond = preload("res://scripts/games/hesperia/core/cond.gd")

var fails: Array = []

func check(c: bool, msg: String) -> void:
	if not c:
		fails.append(msg)

## Talk to an NPC: pick the first matching entry, run its node chain (taking choice `pick` if any;
## an Array of picks walks nested choice menus in order).
func talk(npc: String, pick = 0) -> String:
	var picks: Array = pick if pick is Array else [pick]
	var dlg: Dictionary = Data.dialogue[npc]
	var node := ""
	for e in dlg["entries"]:
		if Cond.eval(e.get("if", ""), WS):
			node = e["node"]
			break
	var first := node
	var guard := 0
	while node != "" and guard < 30:
		guard += 1
		var n: Dictionary = dlg["nodes"][node]
		run(n.get("do", []))
		if n.has("choices"):
			var shown: Array = n["choices"].filter(func(c): return Cond.eval(c.get("if", ""), WS))
			var pk: int = picks[0]
			if picks.size() > 1:
				picks.pop_front()
			var c: Dictionary = shown[min(pk, shown.size() - 1)]
			run(c.get("do", []))
			node = c.get("goto", "")
		else:
			node = n.get("next", "")
	return first

func run(list: Array) -> void:
	for a in list:
		var p: PackedStringArray = String(a).split(":")
		match p[0]:
			"flag": WS.set_flag(p[1])
			"quest": WS.start_quest(p[1])
			"give": WS.add_item(p[1], int(p[2]) if p.size() > 2 else 1)
			"obol": WS.add_item("obol", int(p[1]))
			"heal": WS.heal(int(p[1]))
			"event": WS.notify_event(p[1])
			"take": WS.remove_item(p[1], int(p[2]) if p.size() > 2 else 1)

func chest(map_id: String, flag: String) -> void:
	for c in Data.maps[map_id]["chests"]:
		if c.get("flag", "") == flag:
			if c.has("item"):
				WS.add_item(c["item"], int(c.get("n", 1)))
			WS.set_flag(flag)
			return
	check(false, "chest %s missing in %s" % [flag, map_id])

func _init() -> void:
	# tests share the real save: keep a copy and put it back at the end
	var had := FileAccess.file_exists(WS.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(WS.SAVE_PATH) if had else ""
	Data.load_all()
	WS.new_state()
	WS.hero_name = "Ione"
	WS.start_quest("m01")
	# Every step has EN + ES text and a name
	for qid in Data.quest_defs.keys():
		check(Data.ui.has("name." + qid), "quest name missing for " + qid)
		for s in Data.quest_defs[qid]["steps"]:
			check(s["text"].get("en", "") != "" and s["text"].get("es", "") != "", "step text en/es " + qid)
	# Every map door leads to a real map
	for id in Data.maps.keys():
		for d in Data.maps[id].get("doors", []):
			check(Data.maps.has(d["to"]), "%s door to missing map %s" % [id, d["to"]])
		for e in Data.maps[id].get("edges", {}).values():
			check(Data.maps.has(e), "%s edge to missing map %s" % [id, e])
		for n in Data.maps[id].get("npcs", []):
			check(Data.dialogue.has(n["id"]), "npc without dialogue: " + n["id"])
	# Prologue
	run(Data.dialogue["_prologue"]["nodes"]["p6"]["do"])
	check(WS.quest_state("m01") == "done" and WS.quest_state("m02") == "active", "prologue -> m02 active")
	check(WS.item_count("stick") == 1, "starter club given")
	# Village quest
	check(talk("iolaus", 0) == "offer" and WS.quest_state("s01") == "active", "iolaus offers s01")
	talk("fisher_stavros", 1)   # (declines Stavros' own errand for now)
	check(not WS.has_flag("s01_rope"), "rope needs the pack first")
	chest("b7", "s01_found")
	check(talk("iolaus") == "return", "iolaus return node")
	check(talk("fisher_stavros") == "rope", "stavros gives rope")
	check(talk("baker_dora") == "bread", "dora gives bread")
	check(talk("hestia") == "need_torch", "hestia asks for the torch")
	# Gull Cave
	WS.notify_event("enter:d0")
	chest("d0_r1", "d0_gaff")
	chest("d0_r2", "d0_torch")
	check(WS.quest_state("m02") == "active" and WS.quests.step_of("m02") == 3, "m02 at boss step")
	WS.notify_event("kill:b00")
	check(WS.quest_state("m02") == "done", "m02 done")
	check(WS.quest_state("m03") == "active", "m03 starts after m02")
	check(talk("hestia") == "light" and WS.quest_state("s01") == "done", "hearth lit, s01 done")
	check(WS.has_flag("hamlet_restored") and WS.item_count("nectar") == 1, "s01 reward")
	# Lerna
	WS.notify_event("enter:d1")
	chest("d1_r1", "d1_key")
	chest("d1_r2", "d1_fire_rod")
	WS.notify_event("kill:b01")
	check(WS.quest_state("m03") == "done", "m03 done")
	check(WS.renown == 5, "renown total %d" % WS.renown)
	# Side quests (2026-12-12 audit): every one must be offered, completable and paid
	var hearts0: int = WS.max_half_hearts
	check(talk("fisher_stavros") == "s02_offer" and WS.quest_state("s02") == "active", "stavros offers s02")
	for i in 3:
		check(talk("fisher_stavros") == "s02_active", "s02 waits for the gulls")
		WS.notify_event("kill:e01")
	check(talk("fisher_stavros") == "s02_back" and WS.quest_state("s02") == "done", "s02 done")
	check(talk("child_melia") == "offer" and WS.quest_state("s03") == "active", "melia offers s03")
	chest("b6", "s03_found")
	check(talk("child_melia") == "back" and WS.quest_state("s03") == "done", "s03 done")
	check(talk("old_nonna") == "a", "nonna's gift first")
	check(talk("old_nonna") == "s04_offer" and WS.quest_state("s04") == "active", "nonna offers s04")
	var mm: int = WS.max_magic
	for f in ["s04_reed1", "s04_reed2", "s04_reed3"]:
		check(talk("old_nonna") == "s04_active", "s04 waits for reeds")
		chest("c7", f)
	check(talk("old_nonna") == "s04_back" and WS.quest_state("s04") == "done", "s04 done")
	check(WS.max_magic == mm + 8 and WS.item_count("reed") == 0, "s04 reward: magic +8, reeds handed over")
	check(talk("pyrros_guard") == "s05_offer" and WS.quest_state("s05") == "active", "pyrros offers s05")
	for i in 4:
		WS.notify_event("kill:e03")
	check(talk("pyrros_guard") == "s05_back" and WS.quest_state("s05") == "done", "s05 done")
	check(talk("hermes", [2, 0]) == "hi" and WS.quest_state("s07") == "active", "mercator offers s07")
	check(talk("iolaus", 1) != "s07_letter", "letter only after the parcel")
	check(talk("pyrros_guard") == "s07_parcel", "parcel to pyrros")
	check(talk("iolaus") == "s07_letter", "letter to iolaus")
	check(talk("hermes") == "s07_pay" and WS.quest_state("s07") == "done", "s07 done")
	check(talk("iolaus", 0) == "done_offer" and WS.quest_state("s08") == "active", "iolaus offers s08")
	chest("d0_r2", "s08_mask")
	check(talk("iolaus") == "s08_mask" and WS.quest_state("s08") == "done" and WS.has_flag("knows_order"), "s08 done")
	WS.set_flag("boss_b01")   # (area.gd sets it when the Hydra falls)
	check(talk("iolaus") == "after_hydra", "iolaus epilogue after the hydra")
	for f in [["b7", "laurel_b7"], ["b6", "laurel_b6"], ["c7", "laurel_c7"], ["d0_r2", "laurel_d0"], ["d1_r2", "laurel_d1"]]:
		chest(f[0], f[1])
	check(WS.quest_state("s06") == "done", "s06: 8 laurel leaves (5 hidden + 3 rewards), step %d" % WS.quests.step_of("s06"))
	check(WS.max_half_hearts == hearts0 + 4 and WS.item_count("heart_piece") == 0, "8 leaves = 2 hearts (%d)" % WS.max_half_hearts)
	for qid in Data.quest_defs.keys():
		check(WS.quest_state(qid) == "done", "quest not finished: " + qid)
	# Save roundtrip keeps quests
	check(WS.save_game(), "save")
	WS.new_state()
	check(WS.load_game() and WS.quest_state("m03") == "done", "load keeps m03")
	if had:
		var f := FileAccess.open(WS.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	else:
		DirAccess.remove_absolute(WS.SAVE_PATH)

	if fails.is_empty():
		print("test_hesperia_flow: ALL PASS")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: ", f)
		quit(1)
