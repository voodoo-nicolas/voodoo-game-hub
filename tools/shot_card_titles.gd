extends SceneTree

## Do the Landing kit's card titles (Options, How to Play, Leaderboard) keep every word whole?
## EN + ES, text size 1.0 and 1.4, one window size per run. Run it through
## `python tools/card_titles.py` (throwaway user:// folder, Godot lock), not by hand:
##   godot --path . --resolution 405x720 --script res://tools/shot_card_titles.gd -- <out_dir> <scene>...
## Saves <out_dir>/<game>_<lang>_<scale>_<card>.png and prints one TITLE line per card; a title whose
## longest word is wider than its label prints BROKEN.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	_run.call_deferred(args[0], args.slice(1))

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _find_kit(n: Node) -> Node:
	if n.name == "HomeKit" and n.has_method("go_screen"):
		return n
	for c in n.get_children():
		var k := _find_kit(c)
		if k:
			return k
	return null

func _title(card: Node) -> Label:
	for l in card.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			return l  # the title is the first label of a card
	return null

func _run(out_dir: String, scenes: Array) -> void:
	await _wait(3)
	var st := root.get_node("Settings")
	var bad := 0
	for scene in scenes:
		for lang in ["en", "es"]:
			root.get_node("Lang").set_language(lang)
			change_scene_to_file(scene)
			await _wait(40)
			var kit: Node = null
			for i in 600:  # a 3D game builds its world before its Landing
				kit = _find_kit(current_scene) if current_scene else null
				if kit:
					break
				await process_frame
			if kit == null:
				print("TITLE ", str(scene).get_file().get_basename(), "_", lang, " BROKEN: no Landing kit found")
				bad += 1
				continue
			await _wait(10)
			for ch in current_scene.get_children():
				if ch is CanvasLayer and ch.layer == 99:
					ch.queue_free()  # the first-play How to Play card
			for size in [0, 2]:
				st.set_text_size(size)
				await _wait(10)
				for card in ["options", "howto", "leaderboard"]:
					match card:
						"options": kit._show_options()
						"howto": kit._show_overlay(null, "info")
						"leaderboard": kit._show_leaderboard()
					await _wait(8)
					var open: Control = null
					for c in kit.get_children():
						if c is Control and c.visible and c.has_meta("nav"):
							open = c
					var t := _title(open) if open else null
					var tag := "%s_%s_%s_%s" % [str(scene).get_file().get_basename(), lang, "1.0" if size == 0 else "1.4", card]
					if t == null:
						print("TITLE ", tag, " BROKEN: no title found")
						bad += 1
						continue
					var fs := t.get_theme_font_size("font_size")
					var wide := 0.0
					for w in t.text.split(" ", false):
						wide = maxf(wide, t.get_theme_font("font").get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
					var ok := wide <= t.size.x + 0.5
					bad += 0 if ok else 1
					print("TITLE %s %s [%s] font %d, word %d of %d, lines %d, scale %.2f" % [tag, "ok" if ok else "BROKEN", t.text, fs, wide, t.size.x, t.get_line_count(), root.content_scale_factor])
					root.get_texture().get_image().save_png(out_dir.path_join(tag + ".png"))
					kit._close_top_overlay()
					await _wait(3)
	print("CARD TITLES: %d broken" % bad)
	quit(1 if bad else 0)
