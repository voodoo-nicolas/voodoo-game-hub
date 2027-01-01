extends SceneTree

## Crypt Crawler's code-made pixel art on one sheet, enlarged, to look it over (runs headless):
##   godot --headless --path . --script res://tools/shot_crypt_crawler_art.gd -- <out.png>
## Also says which pictures have rows of uneven length (a typing slip in crypt_crawler_art.gd).

const Art = preload("res://scripts/games/crypt_crawler/crypt_crawler_art.gd")
const K := 6          # enlargement
const CELL := 260     # one picture's box on the sheet
const COLS := 8

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://crypt_crawler_art.png"
	var ids: Array = Art.PICS.keys()
	var rows := int(ceil(ids.size() / float(COLS)))
	var sheet := Image.create(COLS * CELL, rows * CELL, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("3a3440"))
	var bad := 0
	for i in ids.size():
		var id: String = ids[i]
		var w := -1
		for r in Art.rows(id):
			if w >= 0 and str(r).length() != w:
				print("UNEVEN ROW in '%s': \"%s\" (%d, not %d)" % [id, r, str(r).length(), w])
				bad += 1
			w = str(r).length() if w < 0 else w
		var img: Image = Art.image(id)
		var k := mini(K, mini((CELL - 8) / img.get_width(), (CELL - 8) / img.get_height()))
		img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
		var at := Vector2i((i % COLS) * CELL + (CELL - img.get_width()) / 2, (i / COLS) * CELL + (CELL - img.get_height()) / 2)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	sheet.save_png(out)
	print("crypt_crawler art: %d pictures, %d uneven rows -> %s" % [ids.size(), bad, out])
	quit(1 if bad > 0 else 0)
