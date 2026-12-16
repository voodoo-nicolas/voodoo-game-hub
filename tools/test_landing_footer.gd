extends SceneTree

## STANDARDS §19b: the Landing footer (tools/templates/home_kit.gd make_footer) on real games' Landings,
## in the current window size. For each scene: the footer (the kit's, or a game's own pre-§19b "Footer")
## is shown on the Landing, inside the screen (floating ones; the stack Landing's inline one scrolls with
## it), over no button, and the kit's text has a version. A game whose intro film plays first (Bridge
## Master) reports "not visible": check its screenshot.
## Needs a window (not --headless) so sizes are real; saves a screenshot of each Landing into <out_dir>:
##
##   godot --path . --resolution 720x1280 --script res://tools/test_landing_footer.gd -- <out_dir> res://scenes/games/sudoku/sudoku.tscn ...

var failures := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <out_dir> <scene> [scene...]")
		quit(2)
		return
	_run(args[0], args.slice(1))

func _fail(msg: String) -> void:
	failures += 1
	print("FAIL: ", msg)

func _find_kit(n: Node) -> Node:
	if n.has_method("make_footer") and n.has_method("footer_text"):
		return n
	for c in n.get_children():
		var k := _find_kit(c)
		if k != null:
			return k
	return null

func _run(out_dir: String, scenes: Array) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for scene in scenes:
		change_scene_to_file(str(scene))
		for i in 90:   # the kit places the footer again 0.7 s after the Landing shows
			await process_frame
		var gid := str(scene).get_file().get_basename()
		var kit := _find_kit(root)
		if kit == null:
			_fail("%s: no Landing kit" % gid)
			continue
		var home: Control = kit.home
		var own: Control = home.find_child("Footer", true, false)
		var f: Control = own if own != null else kit._footer
		if f == null or not is_instance_valid(f):
			_fail("%s: no footer" % gid)
			continue
		if not f.is_visible_in_tree():
			_fail("%s: footer not visible on the Landing" % gid)
		var hr := home.get_global_rect()
		var fr := f.get_global_rect()
		var inline: bool = own == null and not kit._footer_floats   # the stack Landing: it scrolls with the stack
		if not inline and not hr.grow(1.0).encloses(fr):
			_fail("%s: footer outside the screen: %s in %s" % [gid, fr, hr])
		var how := "game's own" if own != null else ("floating" if kit._footer_floats else "inline")
		var text: Label = f.get_node_or_null("FooterText")
		var t := text.text if text != null and text.visible else ""
		if own == null:
			if t != "" and not t.contains("v"):
				_fail("%s: footer text has no version: %s" % [gid, t])
			if kit._footer_floats:
				var inv: Transform2D = home.get_global_transform().affine_inverse()
				var local := Rect2(inv * fr.position, fr.size)
				for b in kit._footer_blockers():
					if (b as Rect2).intersects(local):
						_fail("%s: footer %s covers a button at %s" % [gid, local, b])
		print("%s: footer %s, \"%s\", at %s" % [gid, how, t, fr])
		var img := root.get_texture().get_image()
		img.save_png(out_dir.path_join("%s_footer.png" % gid))
	print("test_landing_footer: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)
