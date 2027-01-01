extends RefCounted

## Crypt Crawler's own pixel art, made in code (2027-01-01, owner: "go over and do the graphics"):
## the monsters, pickups, weapons in hand and relic icons that used to be neon line drawings, as
## small pixel pictures that sit with the stone walls and the library sprites. Each picture is a
## few rows of letters (PAL says which colour a letter is), baked once into a texture; nothing
## here is a file, so there is no licence to record. Draw with TEXTURE_FILTER_NEAREST.
## The rows of a picture sit in one """ block, one row a line (not a list of quoted rows: `hub.py
## i18n` reads every quoted string with two letters in it as text to translate).
##
##     const Art = preload("res://scripts/games/crypt_crawler/crypt_crawler_art.gd")
##     c.draw_texture_rect(Art.texture("skull"), rect, false)
##     Art.glow()      # a soft round light (white, fading out): tint it with modulate
##     Art.vignette()  # dark corners for the 3D view
##
## Picture check: `godot --headless --path . --script res://tools/shot_crypt_crawler_art.gd -- <out.png>`.

const PAL := {
	".": Color(0, 0, 0, 0),
	"k": Color("140c10"),   # outline
	"w": Color("e8e0cc"), "W": Color("b8ac90"), "b": Color("7c705c"),   # bone
	"r": Color("d8321e"), "R": Color("8a1c14"),                          # red
	"o": Color("ff7a1e"), "O": Color("b85410"),                          # orange
	"y": Color("ffc845"), "Y": Color("fff0a8"),                          # gold
	"g": Color("5ad05a"), "G": Color("2a7a3a"),                          # green
	"c": Color("9fe4f2"), "C": Color("4a9ab0"), "D": Color("1c3a4c"),   # cold spirit blue
	"p": Color("9b5de5"), "P": Color("4a2a7a"),                          # purple
	"n": Color("8a5a2b"), "N": Color("4a2e18"),                          # wood
	"s": Color("b4bcc4"), "S": Color("5a6270"),                          # steel
	"e": Color("6c6a72"), "E": Color("3a3840"),                          # stone
	"t": Color("d8a878"), "T": Color("a87850"),                          # a hand
	"v": Color("4a3e6a"), "V": Color("2c2444"),                          # a sleeve
	"m": Color("ff4f9a"),
	"x": Color("ffffff"),
}

const PICS := {
	# ---------- monsters ----------
	"skull": """
		....kkkkkkkk....
		..kkwwwwwwwwkk..
		.kwwwwwwwwwwwwk.
		.kwwwwwwwwwwwWk.
		kwwwwwwwwwwwwWWk
		kwwkkkwwwwkkkWWk
		kwkkrkkwwkkrkkWk
		kwkkrkkwwkkrkkWk
		kwwkkkwkkwkkkWWk
		.kwwwwkkkkwwWWk.
		.kWwwwwwwwwWWWk.
		..kkwkwkwkwkWk..
		...kwkwkwkwkk...
		...kWkWkWkWk....
		....kkkkkkk.....
	""",
	"wraith": """
		......kkkkkk......
		....kkCCCCCCkk....
		...kCCccccccCCk...
		..kCCccccccccCCk..
		..kCccccccccccCk..
		.kCCcckkcckkccCCk.
		.kCcckxxkkxxkccCk.
		.kCcckxxkkxxkccCk.
		.kCccckkcckkcccCk.
		.kCCccccccccccCCk.
		.kCCcccckkccccCCk.
		.kDCccccccccccCDk.
		kDCCccccccccccCCDk
		kDCcccccccccccccDk
		kDCcccccCCcccccCDk
		kDCCcccCCCCcccCCDk
		kDDCcccCDDCcccCDDk
		.kDCCccCDDCccCCDk.
		.kDDCccCDkDCcCDDk.
		.kDkDCcDkkDCcDkDk.
		..k.kDCDk.kDCDk.k.
		.....kDk...kDk....
		......k.....k.....
	""",
	"brute": """
		.kk................kk.
		.kyk..............kyk.
		.kyyk............kyyk.
		..kyyk..kkkkkk..kyyk..
		...kyykkrrrrrrkkyyk...
		....kkrrrrrrrrrrkk....
		....krrrrrrrrrrrrk....
		...krrkkkrrrrkkkrrk...
		...krrkYYkrrkYYkrrk...
		...krrrkkrrrrkkrrrk...
		...kRrrrrrkkrrrrrRk...
		....kRrrkxkkxkrrRk....
		....kRRrkkkkkkrRRk....
		..kkkkRRrrrrrrRRkkkk..
		.krrrrkkRRRRRRkkrrrrk.
		krrrrrrrkkkkkkrrrrrrrk
		krrRrrrrrrrrrrrrrrRrrk
		krrRkrrrrrrrrrrrrkRrrk
		krrRkrrrrRRRRrrrrkRrrk
		kRRRkrrrrrrrrrrrrkRRRk
		.kRk.krrrRRRRrrrk.kRk.
		.kRk.krrrrrrrrrrk.kRk.
		.kyk.kRrrrkkrrrRk.kyk.
		.....kRRrk..krRRk.....
		.....kRRRk..kRRRk.....
		....kkkkkk..kkkkkk....
	""",
	# ---------- pickups ----------
	"potion": """
		...kkkk...
		...knnk...
		...kssk...
		...kssk...
		..kksskk..
		.krrrrrrk.
		krrxrrrrrk
		krxrrrrrrk
		krrrrrrrrk
		krrrrrrrRk
		krrrrrrRRk
		.kRrrrRRk.
		..kkkkkk..
	""",
	"gem": """
		....k....
		...kYk...
		..kYyyk..
		.kYyyyok.
		kYyxyyook
		kyyyyoook
		kyyyooOOk
		.kyooOOk.
		..koOOk..
		...kOk...
		....k....
	""",
	"fireball": """
		...ooo...
		..oyyyo..
		.oyYYYyo.
		oyYxxxYyo
		oyYxxxYyo
		oyYxxxYyo
		.oyYYYyo.
		..oyyyo..
		...ooo...
	""",
	"heart": """
		.kk...kk.
		krrk.krrk
		krxrkrrrk
		krrrrrrrk
		krrrrrrRk
		.krrrrRk.
		..krrRk..
		...kRk...
		....k....
	""",
	"hourglass": """
		.kkkkkkkkkk.
		.knnnnnnnnk.
		..kcyyyyck..
		..kcyyyyck..
		...kcyyck...
		....kcyk....
		....kcyk....
		...kc.yck...
		..kc..y.ck..
		..kcyyyyck..
		.knnnnnnnnk.
		.kkkkkkkkkk.
	""",
	"wisp": """
		...kccck...
		..kcxxxck..
		.kcxxxxxck.
		.kcxkxkxck.
		.kcxxxxxck.
		..kcxxxck..
		..kccxcck..
		...kcxck...
		...kcck....
		....kck....
		.....k.....
	""",
	# ---------- weapons, as you hold them (tip at the top, your hand at the bottom) ----------
	"wand": """
		.....kYk.....
		....kYxYk....
		....kyYyk....
		.....kyk.....
		.....knk.....
		.....knk.....
		.....knk.....
		.....kNk.....
		.....knk.....
		.....knk.....
		.....knk.....
		.....kNk.....
		.....knk.....
		.....knk.....
		.....knk.....
		.....kNk.....
		.....knk.....
		.....knk.....
		...kkknkkk...
		..kttttttk...
		.kttttttttk..
		.kttTttTttk..
		.kttttttttk..
		.kTttttttTk..
		..kTTTTTTk...
		..kVVVVVVk...
		.kVvVVVVVVk..
		.kVVVVvVVVk..
		kVVVVVVVVVVk.
		kVVvVVVVVvVk.
		kVVVVVVVVVVk.
	""",
	"staff": """
		....kk.....kk....
		...knk.....knk...
		..knk..koo..knk..
		..knk.koyyo.knk..
		..knkkoyYYyoknk..
		..knkoyYxxYyonk..
		..knkkoyYYyoknk..
		..knk.koyyok.nk..
		...knk.kook.knk..
		...knnk.kk.knnk..
		....knnkkkknnk...
		.....knnnnnnk....
		......knnnnk.....
		.......knnk......
		.......knNk......
		.......knnk......
		.......knnk......
		.......kNnk......
		.......knnk......
		.......knnk......
		.......knNk......
		.......knnk......
		.......knnk......
		.......kNnk......
		.......knnk......
		.....kkknnkkk....
		....kttttttttk...
		...kttttttttttk..
		...kttTttttTttk..
		...kttttttttttk..
		...kTttttttttTk..
		....kTTTTTTTTk...
		....kVVVVVVVVk...
		...kVvVVVVVVVVk..
		...kVVVVVvVVVVk..
		..kVVVVVVVVVVVVk.
		..kVVvVVVVVVvVVk.
		..kVVVVVVVVVVVVk.
	""",
	"crossbow": """
		.................ksk.................
		.................ksk.................
		........kkkkkkkkkksskkkkkkkkk........
		.....kkknnnnnnnnnkssNnnnnnnnnkkk.....
		...kknnNkkkkkkkkkksskkkkkkkkkNnnkk...
		..knnNkk.........kssk........kkNnnk..
		.knNkk...........kssk..........kkNnk.
		knNk.............kssk............kNnk
		kNk..............kssk.............kNk
		.www.............kWWk.............www
		....www..........knnk..........www...
		.......www.......knnk.......www......
		..........www....knnk....www.........
		.............wwwwknnkwwww............
		.................knnk................
		.................kNnk................
		.................knnk................
		................knnnnk...............
		...............knnNNnnk..............
		..............kttttttttk.............
		.............kttttttttttk............
		.............kttTttttTttk............
		.............kTttttttttTk............
		..............kTTTTTTTTk.............
		..............kVVVVVVVVk.............
		.............kVvVVVVVVVVk............
		............kVVVVVVvVVVVVk...........
		............kVVvVVVVVVVVVk...........
	""",
	"tome": """
		..kkkkkkkkkkkkk.kkkkkkkkkkkkk..
		.kPPPPPPPPPPPPPkPPPPPPPPPPPPPk.
		kPwwwwwwwwwwwwWkWwwwwwwwwwwwwPk
		kPwwcwwwccwwwwWkWwwwwcwwwwcwwPk
		kPwcccwwwwcwwwWkWwwwcccwwccwwPk
		kPwwcwwccwwwwwWkWwwwwcwwwwwcwPk
		kPwwwwwwwwwcwwWkWwwcwwwwccwwwPk
		kPwwccwwcwwwwwWkWwwwwwcwwwwwwPk
		kPwwwwwccwwccwWkWwwccwwwwcwwwPk
		kPwwcwwwwwwwwwWkWwwwwwwccwwwwPk
		kPwwwwwwwwwwwwWkWwwwwwwwwwwwwPk
		kPPWWWWWWWWWWWWkWWWWWWWWWWWWPPk
		.kPPPPPPPPPPPPPkPPPPPPPPPPPPPk.
		..kkkkkkkkkttttkttttkkkkkkkkk..
		..........kttttttttttk.........
		..........kttTttttTttk.........
		..........kTttttttttTk.........
		...........kTTTTTTTTk..........
		...........kVVVVVVVVk..........
		..........kVvVVVVVVVVk.........
		.........kVVVVVVvVVVVVk........
		.........kVVvVVVVVVVVVk........
	""",
	# ---------- relics (12 x 12) ----------
	"r_lantern": """
		....kkkk....
		...kssssk...
		....kssk....
		...kkkkkk...
		..kSyyyySk..
		..kSyYYySk..
		..kSyYxySk..
		..kSyYYySk..
		..kSyyyySk..
		...kkkkkk...
		..kSSSSSSk..
		...kkkkkk...
	""",
	"r_flute": """
		.........kk.
		........kwwk
		.......kwkwk
		......kwwwk.
		.....kwkwk..
		....kwwwk...
		...kwkwk....
		..kwwwk.....
		.kwWwk......
		kwWwk.......
		kWwk........
		.kk.........
	""",
	"r_ring": """
		....kkkk....
		...krrrrk...
		...kkrrkk...
		..kyykkyyk..
		.kyyk..kyyk.
		.kyk....kyk.
		.kyk....kyk.
		.kyk....kyk.
		.kyyk..kyOk.
		..kyykkyOk..
		...kyyOOk...
		....kkkk....
	""",
	"r_crown": """
		............
		.k...kk...k.
		kwk.kwwk.kwk
		kwwkkwwkkwwk
		kwwwwwwwwwwk
		kwrwwwrwwwrk
		kwwwwwwwwwwk
		kWWWWWWWWWWk
		kbbbbbbbbbbk
		.kkkkkkkkkk.
		............
		............
	""",
	"r_chalice": """
		.kkkkkkkkkk.
		.kCccccccCk.
		.kCcxccccCk.
		.kCccccccCk.
		..kCccccCk..
		...kCccCk...
		....kCCk....
		....kCCk....
		....kCCk....
		...kCCCCk...
		..kCCCCCCk..
		..kkkkkkkk..
	""",
	"r_beads": """
		....kkkk....
		..kknkknkk..
		.knk....knk.
		.kk......kk.
		knk......knk
		kk........kk
		.knk....knk.
		..kknkknkk..
		....knnk....
		...kkyykk...
		....kyyk....
		....kkkk....
	""",
	"r_tideglass": """
		.kkkkkkkkkk.
		.kSSSSSSSSk.
		..kc....ck..
		..kc.cc.ck..
		...kcCCck...
		....kcCk....
		....kcCk....
		...kcCCck...
		..kcCCCCck..
		..kcCCCCck..
		.kSSSSSSSSk.
		.kkkkkkkkkk.
	""",
	"r_mask": """
		..kkkkkkkk..
		.kPPPPPPPPk.
		kPPPPPPPPPPk
		kPkkkPPkkkPk
		kPkxkPPkxkPk
		kPPkkPPkkPPk
		kPPPPppPPPPk
		kPPPPppPPPPk
		.kPPPPPPPPk.
		.kPPkkkkPPk.
		..kPPPPPPk..
		...kkkkkk...
	""",
	"r_sporelamp": """
		....kkkk....
		...kssssk...
		....kssk....
		...kkkkkk...
		..kSggggSk..
		..kSgxxgSk..
		..kSgGGgSk..
		..kSgwwgSk..
		..kSgwwgSk..
		...kkkkkk...
		..kSSSSSSk..
		...kkkkkk...
	""",
	"r_dagger": """
		.....kk.....
		....kssk....
		....kxsk....
		....kxsk....
		....kxsk....
		....kxsk....
		....kssk....
		..kkkkkkkk..
		..kyyyyyyk..
		...kknnkk...
		....knnk....
		....kyyk....
	""",
	"r_heartroot": """
		..kk....kk..
		.kggk..kggk.
		.kgGgkkgGgk.
		..kgrrrrgk..
		.kgrrRRrrgk.
		.kgrRrrRrgk.
		.kgrrRRrrgk.
		..kgrrrrgk..
		.kgGkrrkGgk.
		.kgk.kk.kgk.
		..k......k..
		............
	""",
	"r_eye": """
		............
		...kkkkkk...
		.kkeeeeeekk.
		keewwwwwweek
		kewwCCCCwwek
		kewCCkkCCwek
		kewCCkkCCwek
		kewwCCCCwwek
		keewwwwwweek
		.kkeeeeeekk.
		...kkkkkk...
		............
	""",
	"r_sundisc": """
		.....kk.....
		..k.kyyk.k..
		.kykyyyykyk.
		..kyyyyyyk..
		.kyykyykyyk.
		kyyyyyyyyyyk
		kyyyyyyyyyyk
		.kyykkkkyyk.
		..kyyyyyyk..
		.kykyyyykyk.
		..k.kyyk.k..
		.....kk.....
	""",
	"r_book": """
		..kkkkkkkkk.
		.kRRRRRRRRwk
		.kRrrrrrrRwk
		.kRrryyrrRwk
		.kRryyyyrRwk
		.kRrryyrrRwk
		.kRrryyrrRwk
		.kRrrrrrrRwk
		.kRrrrrrrRwk
		.kRRRRRRRRwk
		.kwwwwwwwwwk
		..kkkkkkkkk.
	""",
	"r_seal": """
		...kkkkkk...
		..krrrrrrk..
		.krrRRRRrrk.
		krrRrrrrRrrk
		krRrryyrrRrk
		krRryyyyrRrk
		krRryyyyrRrk
		krRrryyrrRrk
		krrRrrrrRrrk
		.krrRRRRrrk.
		..krrrrrrk..
		...kkkkkk...
	""",
	"r_bellshard": """
		.....kk.....
		....kyyk....
		...kyYyyk...
		..kyYyyyOk..
		..kyYyyOk...
		.kyYyyOkk...
		.kyyyOk.....
		kyYyyOkkk...
		kyyyyyyyOk..
		kkOOOOOOOOk.
		..kkkkkkkkk.
		............
	""",
}

static var _tex: Dictionary = {}   # id -> ImageTexture (kept, or a picture only drawn would be freed)
static var _glow: Texture2D = null
static var _vignette: Texture2D = null

static func has(id: String) -> bool:
	return PICS.has(id)

## The picture of `id` as a texture (null with a warning if there is none).
static func texture(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	if not PICS.has(id):
		push_warning("CryptArt: no picture '%s'" % id)
		return null
	var t := ImageTexture.create_from_image(image(id))
	_tex[id] = t
	return t

## The rows of letters of a picture (empty if there is none).
static func rows(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for line in str(PICS.get(id, "")).split("\n"):
		var r := line.strip_edges()
		if r != "":
			out.append(r)
	return out

## Rows of letters -> an image; short rows are padded, unknown letters stay clear.
static func image(id: String) -> Image:
	var rows := rows(id)
	var w := 0
	for r in rows:
		w = maxi(w, r.length())
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var col: Color = PAL.get(row[x], Color(0, 0, 0, 0))
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	return img

## Only the top `rows` rows of a picture: a weapon without the hand that holds it.
static func top(id: String, rows: int) -> Texture2D:
	var key := "%s#%d" % [id, rows]
	if _tex.has(key):
		return _tex[key]
	if not PICS.has(id):
		push_warning("CryptArt: no picture '%s'" % id)
		return null
	var img := image(id)
	var t := ImageTexture.create_from_image(img.get_region(Rect2i(0, 0, img.get_width(), mini(rows, img.get_height()))))
	_tex[key] = t
	return t

## A picture's shape in one dim colour: a relic not found yet.
static func shadow(id: String) -> Texture2D:
	var key := id + "?"
	if _tex.has(key):
		return _tex[key]
	if not PICS.has(id):
		push_warning("CryptArt: no picture '%s'" % id)
		return null
	var img := image(id)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, Color(0.26, 0.23, 0.3))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

## A round gradient that stays smooth under a NEAREST-filtered node (CanvasTexture sets its own filter).
static func _soft(colors: PackedColorArray, offsets: PackedFloat32Array, reach: float) -> Texture2D:
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(reach, 0.5)
	t.width = 64
	t.height = 64
	var ct := CanvasTexture.new()
	ct.diffuse_texture = t
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return ct

## A soft round light: white in the middle, clear at the rim. Tint it with modulate.
static func glow() -> Texture2D:
	if _glow == null:
		_glow = _soft(PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0)]), PackedFloat32Array([0.0, 0.35, 1.0]), 1.0)
	return _glow

## Dark corners over the 3D view: clear in the middle, black at the rim.
static func vignette() -> Texture2D:
	if _vignette == null:
		_vignette = _soft(PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.85)]), PackedFloat32Array([0.0, 0.55, 1.0]), 1.1)
	return _vignette
