extends SceneTree
## Turns the raw renders of the harder game's enemies and towns 6-11 into game pictures. The same steps as bake.py
## (cut, shrink, outline, pack, bloom), in Godot alone: no Python picture library needed, and the pictures and
## numbers of the first six missions (sprites.webp, city_defense_art_data.gd) stay as they are.
##   godot --path tools/city_defense_art --rendering-method forward_plus --script res://bake.gd -- <raw> war,city6,...
##   godot --path tools/city_defense_art --rendering-method forward_plus --script res://finish_war.gd -- <raw> <repo> [sheet.png]
## Writes games/city_defense/art/{war,boss_*,city6..11,city6..11_light}.webp + city_defense_art_war.gd. What has no raw render is left alone.

const War := preload("res://sprites_war.gd")
const PLANES := ["jammer", "ironclad", "ace", "diver", "hive"]
const SMALL := 2.6      # picture dots per game unit, as in bake.py
const BIG := 2.2
const BLOOM := [0.5, 0.6, 0.75, 0.8, 0.7, 0.6]      # how far each town's lamps shine into the air
const IMPORT := "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[deps]\n\nsource_file=\"res://%s\"\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/lossy_quality=%s\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/size_limit=0\ndetect_3d/compress_to=0\n"
## Colours + mask -> clean see-through edges (the backdrop's colour taken out of the rim), colours times solidness.
const CUT := "shader_type canvas_item; render_mode blend_disabled; uniform sampler2D mask : filter_nearest; uniform vec3 back;
void fragment() { float a = texture(mask, UV).r; vec3 c = texture(TEXTURE, UV).rgb;
	COLOR = vec4(clamp(c - (1.0 - a) * back, 0.0, 1.0), a); }"
## Colours back to full strength; `wide` > 0 also brightens and draws the fine pale line round what flies.
const RIM := "shader_type canvas_item; render_mode blend_disabled; uniform float wide = 0.0; uniform float power = 0.0; uniform vec3 line = vec3(0.86, 0.91, 1.0);
vec4 at(sampler2D t, vec2 uv) { return any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))) ? vec4(0.0) : texture(t, uv); }
void fragment() { vec4 q = at(TEXTURE, UV); vec3 c = q.a > 0.004 ? clamp(q.rgb / q.a, 0.0, 1.0) : vec3(0.0); float al = q.a;
	if (wide > 0.0) {
		float o = 0.0;
		for (int i = -3; i <= 3; i++) for (int j = -3; j <= 3; j++)
			if (at(TEXTURE, UV + vec2(float(i), float(j)) * TEXTURE_PIXEL_SIZE).a >= 0.5) o = max(o, clamp(wide + 0.5 - length(vec2(float(i), float(j))), 0.0, 1.0));
		o *= power;
		c = clamp(pow(c, vec3(0.84)) * 1.08, 0.0, 1.0);
		float a2 = al + o * (1.0 - al);
		c = (c * al + line * o * (1.0 - al)) / max(a2, 0.001);
		al = a2;
	}
	COLOR = vec4(c, al); }"
const BLUR := "shader_type canvas_item; render_mode blend_disabled; uniform vec2 dir; uniform float sigma = 2.0;
void fragment() { vec3 s = vec3(0.0); float w = 0.0; float hop = max(1.0, sigma / 6.0);
	for (int i = -20; i <= 20; i++) { float d = float(i) * hop; if (abs(d) > sigma * 3.0) continue; float g = exp(-0.5 * d * d / (sigma * sigma)); s += texture(TEXTURE, UV + dir * d * TEXTURE_PIXEL_SIZE).rgb * g; w += g; }
	COLOR = vec4(s / w, 1.0); }"
## Lamps and signs with their glow in the air, near and far; a large sign keeps its own colours.
const GLOW := "shader_type canvas_item; render_mode blend_disabled; uniform sampler2D b1; uniform sampler2D b2; uniform sampler2D b3; uniform sampler2D near; uniform float power;
void fragment() { vec3 a = texture(TEXTURE, UV).rgb; vec3 n = texture(near, UV).rgb;
	vec3 halo = power * (0.55 * texture(b1, UV).rgb + 0.6 * texture(b2, UV).rgb + 0.55 * texture(b3, UV).rgb);
	float sign_ = clamp(max(n.r, max(n.g, n.b)) * 1.7, 0.0, 1.0);
	COLOR = vec4(clamp(a + halo * (1.0 - 0.92 * sign_), 0.0, 1.0), 1.0); }"

var raw := ""
var repo := ""
var art := ""
var vp: SubViewport

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	raw = a[0]
	repo = a[1]
	art = repo.path_join("games/city_defense/art")
	_run(a[2] if a.size() > 2 else "")

## One picture through one shader.
func _pass(im: Image, code: String, o := {}) -> Image:
	var v := SubViewport.new()
	v.size = im.get_size()
	v.transparent_bg = true
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(im)
	t.size = im.get_size()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	for k in o:
		m.set_shader_parameter(k, ImageTexture.create_from_image(o[k]) if o[k] is Image else o[k])
	t.material = m
	v.add_child(t)
	root.add_child(v)
	await process_frame
	await RenderingServer.frame_post_draw
	var out := v.get_texture().get_image()
	v.queue_free()
	return out

func _open(n: String) -> Image:
	var im := Image.load_from_file(raw.path_join(n + ".png"))
	im.convert(Image.FORMAT_RGBA8)
	return im

func _cut(n: String) -> Image:
	var c := _open(n + "_c")
	var p := c.get_pixel(0, 0)
	return await _pass(c, CUT, {"mask": _open(n + "_m"), "back": Vector3(p.r, p.g, p.b)})

func _save(im: Image, n: String, q: float, keep: float) -> void:
	im.fix_alpha_edges()
	var f := art.path_join(n + ".webp")
	im.save_webp(f, true, q)
	if not FileAccess.file_exists(f + ".import"):
		var note := FileAccess.open(f + ".import", FileAccess.WRITE)
		note.store_string(IMPORT % ["games/city_defense/art/%s.webp" % n, keep])
	print("  %s.webp %s %d KB" % [n, im.get_size(), FileAccess.get_file_as_bytes(f).size() / 1024])

## A sprite at its game size without its empty border: [picture, zero point x, y].
func _sprite(n: String, px: float, wide: float, power: float) -> Array:
	var s: Dictionary = War.WAR[n]
	var size: Vector2 = s.size
	var mid: Vector2 = s.get("mid", Vector2.ZERO)
	var im: Image = await _cut(n)
	im.convert(Image.FORMAT_RGBAF)
	im.resize(roundi(size.x * 10.0 * px), roundi(size.y * 10.0 * px), Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGBA8)
	var big := Image.create(im.get_width() + 10, im.get_height() + 10, false, Image.FORMAT_RGBA8)
	big.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(5, 5))
	big = await _pass(big, RIM, {"wide": wide, "power": power})
	var ox := im.get_width() / 2.0 - mid.x * 10.0 * px + 5.0
	var oy := im.get_height() / 2.0 + mid.y * 10.0 * px * cos(deg_to_rad(float(s.pitch))) + 5.0
	var box := big.get_used_rect()
	if box.position.x < 6 or box.position.y < 6 or box.end.x > big.get_width() - 6 or box.end.y > big.get_height() - 6:
		print("TOUCHES THE EDGE: ", n, " ", box, " of ", big.get_size())
	return [big.get_region(box), snappedf(ox - box.position.x, 0.1), snappedf(oy - box.position.y, 0.1)]

func _run(sheet: String) -> void:
	await process_frame
	var data := art.get_base_dir().get_base_dir().get_base_dir().path_join("scripts/games/city_defense/city_defense_art_war.gd")
	var look: Array = []
	var cuts := {}
	var page := Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	var x := 8
	var y := 8
	var row := 0
	for n in PLANES:
		var s: Array = await _sprite(n, SMALL, 1.7, 0.72)
		var im: Image = s[0]
		if x + im.get_width() + 8 > page.get_width():
			x = 8
			y += row + 8
			row = 0
		page.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		cuts[n] = [x, y, im.get_width(), im.get_height(), s[1], s[2]]
		x += im.get_width() + 8
		row = maxi(row, im.get_height())
		look.append(im)
	page.crop(page.get_width(), ceili((y + row + 8) / 4.0) * 4)
	_save(page, "war", 0.88, 0.85)
	var bosses := {}
	for n in War.WAR:
		if n in PLANES:
			continue
		var b: Array = await _sprite(n, BIG, 1.4, 0.45)
		bosses[n] = [0, 0, b[0].get_width(), b[0].get_height(), b[1], b[2]]
		_save(b[0], "boss_" + n, 0.88, 0.85)
		look.append(b[0])
	var spots: Array = []
	var tops: Array = []
	for i in range(6, 12):
		var name_ := "city%d" % i
		if not FileAccess.file_exists(raw.path_join(name_ + "_l.png")):
			print("no raw render of ", name_)
			spots.append({"roofs": []})
			tops.append(0.0)
			continue
		var town: Image = await _pass(await _cut(name_), RIM)
		_save(town, name_, 0.86, 0.8)
		var li := _open(name_ + "_l")
		li.resize(li.get_width() / 2, li.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		var soft: Array = []
		for sig in [2.5, 9.0, 30.0]:
			soft.append(await _pass(await _pass(li, BLUR, {"dir": Vector2(1, 0), "sigma": sig}), BLUR, {"dir": Vector2(0, 1), "sigma": sig}))
		li = await _pass(li, GLOW, {"b1": soft[0], "b2": soft[1], "b3": soft[2], "near": soft[0], "power": BLOOM[i - 6]})
		li.convert(Image.FORMAT_RGB8)
		_save(li, name_ + "_light", 0.8, 0.75)
		spots.append(JSON.parse_string(FileAccess.get_file_as_string(raw.path_join(name_ + ".json"))))
		tops.append(_top(town, li))
	var t := "extends RefCounted\n\n## GENERATED by tools/city_defense_art/finish_war.gd: do not edit. The enemies of the harder game and towns 6-11,\n"
	t += "## laid out like city_defense_art_data.gd: CUTS in war.webp, BOSS in boss_*.webp, SPOTS / TOPS from mission 7 on.\n\nconst CUTS := {\n"
	for n in cuts:
		t += "\t\"%s\": %s,\n" % [n, cuts[n]]
	t += "}\nconst BOSS := {\n"
	for n in bosses:
		t += "\t\"%s\": %s,\n" % [n, bosses[n]]
	t += "}\nconst SPOTS := [\n"
	for s in spots:
		t += "\t" + JSON.stringify(s) + ",\n"
	t += "]\nconst TOPS := %s\n" % [tops]
	var f := FileAccess.open(data, FileAccess.WRITE)
	f.store_string(t)
	if sheet != "":
		_sheet(look, sheet)
	quit()

## The share of empty air at the top of a town (0-1): not drawn.
func _top(town: Image, li: Image) -> float:
	var a := 0
	while a < town.get_height() and town.get_region(Rect2i(0, a, town.get_width(), 1)).get_used_rect().size.x == 0:
		a += 1
	var b := 0
	while b < li.get_height():
		var bytes := li.get_region(Rect2i(0, b, li.get_width(), 1)).get_data()
		if Array(bytes).max() > 8:
			break
		b += 1
	return snappedf(maxf(0.0, minf(float(a) / town.get_height(), float(b) / li.get_height()) - 0.006), 0.001)

func _sheet(ims: Array, path: String) -> void:
	var page := Image.create(1800, 1500, false, Image.FORMAT_RGBA8)
	page.fill(Color(0.38, 0.45, 0.59))
	var x := 6
	var y := 6
	var row := 0
	for im in ims:
		if x + im.get_width() > 1794:
			x = 6
			y += row + 6
			row = 0
		page.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		x += im.get_width() + 6
		row = maxi(row, im.get_height())
	page.crop(1800, y + row + 6)
	page.save_png(path)
