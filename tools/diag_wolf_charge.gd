extends SceneTree
## Diagnostic: does the herd's charge happen in a real chase? Hero starts 500 px off, sprints at the leader with Bite held.
const E := preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D := preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")
func _initialize() -> void:
	for rank in [1, 4]:
		var e = E.new()
		e.start(D.MAPS.home, D.WORLD_MISSION, rank, D.campaign_role(rank), D.rank(rank).roster)
		var leads: Array = []
		for a in e.herd:
			if bool(a.get("prime", false)):
				leads.append(a)
		var tried := 0
		for lead in leads:
			if tried >= 6:
				break
			tried += 1
			e.hero.p = (lead.p as Vector2) + Vector2(500, 0)
			e.hero.hp = e.hero.max_hp
			e.hero.stam = e.hero.get("max_stam", 100.0)
			var holds := 0
			var hold_s := 0.0
			var warns := 0
			var hits := 0
			var dodg := 0
			var killed := false
			var near_at_hold := -1
			var prev := -1
			for i in 60 * 90:
				var to: Vector2 = (lead.p as Vector2) - (e.hero.p as Vector2)
				var evs: Array = e.step(1.0 / 60.0, {"move": to.normalized(), "sprint": to.length() > 120.0, "bite": true})
				e.hero.hp = maxf(e.hero.hp, 40.0)
				if e.hold_id == int(lead.id):
					hold_s += 1.0 / 60.0
					if prev != int(lead.id):
						holds += 1
						if near_at_hold < 0:
							near_at_hold = 0
							for b in e.herd:
								if b.alive and int(b.g) == int(lead.g) and int(b.id) != int(lead.id) and not bool(b.weak) and (b.p as Vector2).distance_to(e.hero.p) < 900.0:
									near_at_hold += 1
				prev = e.hold_id
				for ev in evs:
					match str(ev[0]):
						"charge_warn": warns += 1
						"charge": hits += 1
						"blocked", "dodge": dodg += 1
				if not lead.alive:
					killed = true
					break
			print("DIAG rank %d %s: holds %d (%.1f s), mates near at first hold %d, warns %d, charges %d, killed %s" % [rank, str(lead.sp), holds, hold_s, near_at_hold, warns, hits, str(killed)])
	quit()
