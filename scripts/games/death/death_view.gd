extends Node2D

## DEATH world view: draws what the engine holds.
## - Sky (gradient, moon, stars, two parallax graveyard hill lines) in
##   screen space behind everything.
## - Terrain: one Sprite2D of the engine's mask image, painted by
##   TERRAIN_SHADER (earth with a moss crust, stone blocks, wood grain,
##   buried bones, burnt rings round craters). Only the mask is uploaded,
##   so a crater costs one texture update.
## - Skeletons: Sprite2D frames from games/death/sprites/skeleton.png
##   (baked by tools/death_bake.py from the 3D model); TINT_SHADER turns the
##   key-green armour into the team colour. Animation follows the engine:
##   idle, walk (frames advance with the distance walked: no gliding),
##   turn (a real turn-around before walking the other way), jump/air/land,
##   tumbling when thrown, hit, death (then a bone pile), cheer, shrug,
##   punch, aim poses.
## - Weapons in the hand, projectiles, explosions, smoke, debris, splashes,
##   damage numbers, names and health over heads, the sea in front.
## - M1 (2026-12-14): the new shots (soul wisp, bone shards, raven bombs,
##   the falling headstone, a tossed trap), set traps (jaws; red eye once
##   armed, flashing when sprung), the Chain Hook's chain, Bat Wings on the
##   flyer, the Rib Rifle's tracer, ravens crossing over a strike, the Soul
##   Swap swirl, the target marker and the plank's ghost (`target_ui`).
## The camera is this node's own transform (set by the game).
## Layers (z_index): ground -2, skeletons -1, this node's own drawing 0
## (weapons in hand, shots, effects), `front` 5 (names, numbers, the sea).

const Icons = preload("res://scripts/games/death/death_icons.gd")
const SHEET := "res://games/death/sprites/skeleton.png"
const META := "res://games/death/sprites/skeleton.json"
const SCALE := 0.62
const TEAM_COLORS := [Color(0.92, 0.27, 0.22), Color(0.28, 0.55, 0.98), Color(0.36, 0.82, 0.32), Color(0.97, 0.78, 0.2),
		Color(0.68, 0.38, 0.95), Color(0.2, 0.85, 0.85), Color(1.0, 0.55, 0.15), Color(0.98, 0.45, 0.75), Color(0.85, 0.85, 0.8)]

const TERRAIN_SHADER := """
shader_type canvas_item;
uniform sampler2D scorch_tex : filter_nearest;
uniform vec2 px;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec4 m = texture(TEXTURE, UV);
	if (m.a < 0.5) { discard; }
	vec2 wp = UV / px;
	int mat = int(m.r * 255.0 / 64.0 + 0.5);
	float above = 9.0;
	for (int k = 1; k <= 8; k++) {
		if (texture(TEXTURE, UV - vec2(0.0, float(k)) * px).a < 0.5) { above = float(k); break; }
	}
	float edge = 0.0;
	if (texture(TEXTURE, UV + vec2(2.0, 0.0) * px).a < 0.5 || texture(TEXTURE, UV - vec2(2.0, 0.0) * px).a < 0.5
			|| texture(TEXTURE, UV + vec2(0.0, 2.0) * px).a < 0.5) { edge = 1.0; }
	float n = noise(wp / 16.0);
	float n2 = noise(wp / 4.0);
	vec3 col;
	if (mat == 1) {
		float row = floor(wp.y / 13.0);
		float off = mod(row, 2.0) * 11.0;
		col = vec3(0.47, 0.47, 0.54) * (0.82 + 0.25 * n2) * (0.9 + 0.2 * hash(vec2(floor((wp.x + off) / 22.0), row)));
		if (mod(wp.y, 13.0) < 1.4 || mod(wp.x + off, 22.0) < 1.4) { col *= 0.55; }
	} else if (mat == 2) {
		col = vec3(0.40, 0.26, 0.15) * (0.78 + 0.35 * noise(vec2(wp.x / 1.5, wp.y / 26.0)));
	} else if (mat == 3) {
		col = vec3(0.86, 0.82, 0.70) * (0.9 + 0.12 * n2);
	} else {
		col = mix(vec3(0.27, 0.19, 0.21), vec3(0.38, 0.27, 0.25), n);
		col *= 0.84 + 0.3 * n2;
		if (hash(floor(wp / 3.0)) > 0.988) { col = vec3(0.46, 0.42, 0.42); }
		col *= mix(1.0, 0.72, clamp((above - 8.0) / 1.0, 0.0, 1.0) * clamp(wp.y / 1600.0, 0.0, 0.5) * 2.0);
	}
	float s = texture(scorch_tex, UV).a;
	if (mat == 0 && above <= 2.0 + 3.0 * noise(wp / 3.0) && s < 0.3) {
		col = mix(vec3(0.30, 0.40, 0.24), vec3(0.20, 0.29, 0.18), n2);
		if (above <= 1.0) { col *= 1.25; }
	}
	col = mix(col, vec3(0.10, 0.07, 0.07), s * 0.8);
	if (edge > 0.0) { col *= 0.72; }
	COLOR = vec4(col, 1.0);
}
"""

const TINT_SHADER := """
shader_type canvas_item;
uniform vec4 team : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform float flash = 0.0;
void fragment() {
	vec4 c = COLOR;   // already the texture pixel (times modulate)
	if (c.g > c.r * 1.35 && c.g > c.b * 1.35 && c.g > 0.12) {
		float lum = c.g;
		c.rgb = team.rgb * (0.25 + lum * 1.05);
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c;
}
"""

var engine                   # DeathEngine
var meta := {}
var sheet: Texture2D
var terrain_tex: ImageTexture
var scorch_tex: ImageTexture
var terrain_sprite: Sprite2D
var sky: Node2D              # screen-space backdrop (child of the game, behind this node)
var front: Node2D            # names, numbers, sea: drawn over the skeletons
var sprites := []            # one Sprite2D per unit
var anim := []               # per unit: {name, t, frame, last_x, spin, thrown, done}
var fx := []                 # effects: {k, pos, vel, t, life, ...}
var font: Font
var time := 0.0
var disc: Texture2D          # soft round puff
var power := -1.0            # charging power (0..1), -1 = not charging
var arc_power := -1.0        # Easy: the power the dotted flight arc is drawn for (-1 = no arc)
var show_aim := true
var winner_side := -2
var target_ui := false       # the player is picking a spot: draw the target marker / plank ghost
# 2026-12-16 ("DOOM AND GLOOM"): the map's lights (lanterns, windows, fires, a cauldron, a rose window: <map>.json
# "lights", made by tools/death_maps.py) glow, added on top (`glow`, z 3), until the ground holding them is blown
# away; banks of fog drift over the battlefield with the wind (`fog_layer`, z 4; engine.fog: 0 off, 1 light, 2 thick).
var glow: Node2D
var fog_layer: Node2D
var lights := []             # [pos, r, kind, anchor]
var banks := []              # fog banks: {x, y, w, h, a, sp}
const FOG_COL := {"night": Color(0.62, 0.58, 0.78), "dusk": Color(0.78, 0.56, 0.6), "gloom": Color(0.66, 0.7, 0.68)}

func setup(e, font_: Font) -> void:
	engine = e
	font = font_
	if ResourceLoader.exists(META):
		var f := FileAccess.open(META, FileAccess.READ)
		if f:
			meta = JSON.parse_string(f.get_as_text())
	sheet = load(SHEET) if ResourceLoader.exists(SHEET) else null
	disc = _make_disc()
	terrain_sprite = Sprite2D.new()
	terrain_sprite.centered = false
	terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TERRAIN_SHADER
	sm.shader = sh
	terrain_sprite.material = sm
	terrain_sprite.z_index = -2
	add_child(terrain_sprite)
	glow = Node2D.new()
	glow.z_index = 3
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	glow.draw.connect(_draw_glow)
	add_child(glow)
	fog_layer = Node2D.new()
	fog_layer.z_index = 4
	fog_layer.draw.connect(_draw_fog)
	add_child(fog_layer)
	front = Node2D.new()
	front.z_index = 5
	front.draw.connect(_draw_front)
	add_child(front)
	rebuild()

## After a new match or a resume: fresh textures and one sprite per unit.
func rebuild() -> void:
	terrain_tex = ImageTexture.create_from_image(engine.terrain.solid)
	scorch_tex = ImageTexture.create_from_image(engine.terrain.scorch)
	engine.terrain.dirty = false
	terrain_sprite.texture = terrain_tex
	var sm: ShaderMaterial = terrain_sprite.material
	sm.set_shader_parameter("scorch_tex", scorch_tex)
	sm.set_shader_parameter("px", Vector2(1.0 / engine.terrain.w, 1.0 / engine.terrain.h))
	for s in sprites:
		s.queue_free()
	sprites = []
	anim = []
	fx = []
	winner_side = -2
	_load_lights()
	_make_banks()
	var tint := Shader.new()
	tint.code = TINT_SHADER
	for i in engine.units.size():
		var u: Dictionary = engine.units[i]
		var s := Sprite2D.new()
		s.texture = sheet
		s.hframes = int(meta.get("cols", 16))
		s.vframes = int(ceil(float(meta.get("frames", 128)) / s.hframes))
		s.scale = Vector2(SCALE, SCALE)
		s.centered = false
		var m := ShaderMaterial.new()
		m.shader = tint
		m.set_shader_parameter("team", TEAM_COLORS[engine.teams[u["team"]]["color"] % TEAM_COLORS.size()])
		s.material = m
		s.z_index = -1          # over the ground, under this node's own drawing (weapons, shots, effects)
		add_child(s)
		sprites.append(s)
		anim.append({"name": "idle", "t": randf() * 2.0, "frame": 0, "last_x": u["pos"].x, "spin": 0.0,
				"thrown": false, "dir": u["facing"], "turning": 0.0, "stride": 0.0, "pile": not u["alive"]})
	move_child(front, -1)

func team_color(t: int) -> Color:
	return TEAM_COLORS[engine.teams[t]["color"] % TEAM_COLORS.size()]

# -- events from the engine ---------------------------------------------------
func on_events(evs: Array) -> void:
	for ev in evs:
		match ev["t"]:
			"explode":
				_explosion(ev["pos"], ev["r"])
			"splash":
				_splash(ev["pos"])
			"damage":
				var u: Dictionary = engine.units[ev["u"]]
				fx.append({"k": "num", "pos": engine.centre(u) + Vector2(0, -30), "vel": Vector2(0, -40), "t": 0.0,
						"life": 1.6, "text": "-%d" % ev["n"], "col": team_color(u["team"])})
				anim[ev["u"]]["thrown"] = true
				anim[ev["u"]]["flash"] = 0.25
			"death":
				var a: Dictionary = anim[ev["u"]]
				a["name"] = "death"
				a["t"] = 0.0
				if engine.units[ev["u"]]["drowned"]:
					a["gone"] = true
			"land":
				var a2: Dictionary = anim[ev["u"]]
				a2["thrown"] = false
				a2["spin"] = 0.0
				if not (a2["name"] == "walk" and not ev["hard"]):   # a step down mid-walk keeps walking
					_play(ev["u"], "land")
				if ev["hard"]:
					_dust(engine.units[ev["u"]]["pos"], 10)
			"jump":
				_play(ev["u"], "jump")
			"punch":
				_play(ev["u"], "punch")
			"bounce":
				_dust(ev["pos"], 3)
			"timeout":
				if engine.active >= 0:
					_play(engine.active, "shrug")
			"over":
				winner_side = ev["winner"]
			"shot":
				fx.append({"k": "tracer", "a": ev["from"], "b": ev["to"], "t": 0.0, "life": 0.25})
				fx.append({"k": "flash", "pos": ev["from"], "t": 0.0, "life": 0.1, "r": 14.0})
			"strike":
				if ev["w"] == "ravens":
					for k in 3:
						fx.append({"k": "raven", "pos": Vector2(ev["x"] - 520.0 - k * 40.0, -150.0 - k * 22.0), "vel": Vector2(560, 0),
								"t": 0.0, "life": 2.0})
			"shards":
				_dust(ev["pos"], 6)
			"dig":
				_dust(ev["pos"], 3)
				for k in 4:
					var a := randf() * TAU
					fx.append({"k": "bit", "pos": ev["pos"], "vel": Vector2(cos(a), sin(a) - 0.6) * randf_range(60, 160), "t": 0.0,
							"life": 0.6, "col": Color(0.33, 0.24, 0.22), "s": randf_range(2.0, 3.5)})
			"hook_miss":
				var hu: Dictionary = engine.units[ev["u"]]
				fx.append({"k": "chain", "a": engine.centre(hu), "b": ev["to"], "t": 0.0, "life": 0.35})
			"swap":
				_swirl(ev["from"] + Vector2(0, -11))
				_swirl(ev["to"] + Vector2(0, -11))
			"plank":
				_dust((ev["a"] + ev["b"]) / 2.0, 6)
			"trap_click":
				fx.append({"k": "num", "pos": ev["pos"] + Vector2(0, -26), "vel": Vector2(0, -30), "t": 0.0,
						"life": 0.8, "text": "!", "col": Color(1, 0.35, 0.3)})
			"crate_land":
				_dust(ev["pos"], 4)
			"crate_break":
				for k in 6:
					var a3 := randf() * TAU
					fx.append({"k": "bit", "pos": ev["pos"] + Vector2(0, -8), "vel": Vector2(cos(a3), sin(a3) - 0.7) * randf_range(70, 170),
							"t": 0.0, "life": 0.7, "col": Color(0.55, 0.36, 0.2), "s": randf_range(2.5, 4.5)})
			"pickup":
				var pu: Dictionary = engine.units[ev["u"]]
				var txt: String = "+%d" % ev["n"] if ev["kind"] == "hp" else "+1 " + tr(engine.WEAPONS[ev["w"]]["name"])
				fx.append({"k": "num", "pos": engine.centre(pu) + Vector2(0, -34), "vel": Vector2(0, -36), "t": 0.0,
						"life": 1.8, "text": txt, "col": Color(0.55, 1.0, 0.6) if ev["kind"] == "hp" else Color(1.0, 0.85, 0.45)})
				_swirl(engine.centre(pu))
			"relic":   # a fossil skull broken: bone chips, its soul rises, the reward over the crew's skeleton
				var rp: Vector2 = ev["pos"]
				_swirl(rp)
				for k in 10:
					var a4 := randf() * TAU
					fx.append({"k": "bit", "pos": rp, "vel": Vector2(cos(a4), sin(a4) - 0.7) * randf_range(80, 220), "t": 0.0,
							"life": 0.9, "col": Color(0.92, 0.88, 0.76), "s": randf_range(2.5, 4.5)})
				fx.append({"k": "soul", "pos": rp, "vel": Vector2(0, -70), "t": 0.0, "life": 1.6})
				if int(ev["n"]) > 0:
					var ru: int = ev["u"]
					var at: Vector2 = engine.centre(engine.units[ru]) if ru >= 0 and ru < engine.units.size() else rp
					var rtxt: String = ("+%d " % ev["n"]) + tr(engine.WEAPONS[ev["w"]]["name"]) if ev["w"] != "" else "+%d" % ev["n"]
					fx.append({"k": "num", "pos": at + Vector2(0, -34), "vel": Vector2(0, -36), "t": 0.0, "life": 2.2,
							"text": rtxt, "col": Color(0.85, 0.65, 1.0)})

func _play(i: int, name_: String) -> void:
	var a: Dictionary = anim[i]
	a["name"] = name_
	a["t"] = 0.0

func _explosion(p: Vector2, r: float) -> void:
	fx.append({"k": "flash", "pos": p, "t": 0.0, "life": 0.22, "r": r * 1.5})
	fx.append({"k": "ring", "pos": p, "t": 0.0, "life": 0.4, "r": r})
	for i in 14:
		var a := randf() * TAU
		var sp := randf_range(0.3, 1.0) * r * 2.2
		fx.append({"k": "smoke", "pos": p + Vector2(cos(a), sin(a)) * r * 0.3, "vel": Vector2(cos(a), sin(a) - 0.6) * sp * 0.35,
				"t": 0.0, "life": randf_range(0.9, 1.6), "r": randf_range(0.35, 0.6) * r})
	for i in 26:
		var a := randf() * TAU
		var sp := randf_range(120.0, 420.0)
		var col: Color = [Color(0.33, 0.24, 0.22), Color(0.25, 0.18, 0.17), Color(0.86, 0.82, 0.7), Color(1.0, 0.7, 0.25)][i % 4]
		fx.append({"k": "bit", "pos": p, "vel": Vector2(cos(a), sin(a) - 0.5) * sp, "t": 0.0,
				"life": randf_range(0.6, 1.3), "col": col, "s": randf_range(2.0, 4.5)})
	fx.append({"k": "shake", "t": 0.0, "life": 0.35, "amp": clampf(r / 6.0, 4.0, 14.0)})

func _splash(p: Vector2) -> void:
	for i in 18:
		var a := randf_range(-PI * 0.85, -PI * 0.15)
		fx.append({"k": "bit", "pos": p, "vel": Vector2(cos(a), sin(a)) * randf_range(90, 300), "t": 0.0,
				"life": randf_range(0.5, 1.0), "col": Color(0.6, 0.85, 1.0, 0.9), "s": randf_range(2.0, 4.0)})

func _swirl(p: Vector2) -> void:
	fx.append({"k": "flash", "pos": p, "t": 0.0, "life": 0.4, "r": 40.0, "col": Color(0.75, 0.45, 1.0)})
	for i in 14:
		var a := TAU * i / 14.0
		fx.append({"k": "bit", "pos": p + Vector2(cos(a), sin(a)) * 18.0, "vel": Vector2(-sin(a), cos(a)) * 120.0 + Vector2(0, -40),
				"t": 0.0, "life": 0.7, "col": Color(0.8, 0.55, 1.0, 0.9), "s": 3.0, "float": true})

func _dust(p: Vector2, n: int) -> void:
	for i in n:
		fx.append({"k": "smoke", "pos": p + Vector2(randf_range(-6, 6), -2), "vel": Vector2(randf_range(-40, 40), randf_range(-30, -5)),
				"t": 0.0, "life": 0.6, "r": randf_range(5, 9)})

# -- per frame ------------------------------------------------------------------
func tick(dt: float) -> void:
	time += dt
	var t = engine.terrain
	if t.dirty:
		terrain_tex.update(t.solid)
		scorch_tex.update(t.scorch)
		t.dirty = false
	for i in engine.units.size():
		_animate(i, dt)
	var keep := []
	for f in fx:
		f["t"] += dt
		if f.has("vel"):
			if f["k"] == "bit" and not f.get("float", false):
				f["vel"].y += 600.0 * dt
			elif f["k"] == "raven" or f["k"] == "soul":
				pass
			else:
				f["vel"] *= 0.92
			f["pos"] += f["vel"] * dt
		if f["t"] < f["life"]:
			keep.append(f)
	fx = keep
	if engine.fog > 0:
		var drift: float = 8.0 + engine.wind * 46.0
		var span: float = engine.terrain.w + 1400.0
		for b in banks:
			b["x"] = fposmod(b["x"] + drift * b["sp"] * dt + 700.0, span) - 700.0
	queue_redraw()
	front.queue_redraw()
	glow.queue_redraw()
	fog_layer.queue_redraw()

func shake() -> Vector2:
	for f in fx:
		if f["k"] == "shake":
			var k: float = 1.0 - f["t"] / f["life"]
			return Vector2(randf_range(-1, 1), randf_range(-1, 1)) * f["amp"] * k
	return Vector2.ZERO

## A clip's numbers as ints (JSON gives floats).
func _clip(name_: String) -> Dictionary:
	var c: Dictionary = meta.get("anims", {}).get(name_, {"start": 0, "count": 1, "fps": 1, "loop": true})
	return {"start": int(c["start"]), "count": maxi(1, int(c["count"])), "fps": float(c["fps"]), "loop": c["loop"]}

func _animate(i: int, dt: float) -> void:
	var u: Dictionary = engine.units[i]
	var a: Dictionary = anim[i]
	var s: Sprite2D = sprites[i]
	a["t"] += dt
	if a.has("flash"):
		a["flash"] = maxf(0.0, a["flash"] - dt)
		(s.material as ShaderMaterial).set_shader_parameter("flash", a["flash"] * 3.0)
	var name_: String = a["name"]
	var frame := 0
	var rot := 0.0
	var flip: bool = u["facing"] < 0
	if a.get("gone", false):
		s.visible = false
		return
	s.visible = true
	if not u["alive"] or name_ == "death":
		var c := _clip("death")
		var k := mini(int(a["t"] * c["fps"]), c["count"] - 1)
		frame = c["start"] + k
		if not u["alive"]:
			a["name"] = "death"
	elif u["air"] and a["thrown"]:
		var c2 := _clip("hit")
		frame = c2["start"] + mini(3, c2["count"] - 1)
		a["spin"] += dt * 9.0 * (1.0 if u["vel"].x >= 0 else -1.0)
		rot = a["spin"]
	elif u["air"] and name_ == "walk" and a.get("walk_hold", 0.0) > 0.0 and float(u.get("air_t", 0.0)) < 0.2:
		# stepping off a little ledge while walking: keep the stride (it flickered to the falling pose)
		a["walk_hold"] = a["walk_hold"] - dt
		frame = a.get("frame", _clip("walk")["start"])
	elif u["air"]:
		if name_ == "jump" and a["t"] < 0.4:
			var cj := _clip("jump")
			frame = cj["start"] + mini(int(a["t"] * cj["fps"]), cj["count"] - 1)
		else:
			var ca := _clip("air")
			frame = ca["start"] + int(a["t"] * ca["fps"]) % ca["count"]
	else:
		if a["thrown"]:   # on the ground: never spinning, whether a land event came or not
			a["thrown"] = false
			a["spin"] = 0.0
		# facing changed: play the turn-around first
		if a["dir"] != u["facing"]:
			a["dir"] = u["facing"]
			a["turning"] = 0.3
			a["turn_to"] = u["facing"]
		var moved: float = absf(u["pos"].x - a["last_x"])
		if a["turning"] > 0.0:
			a["turning"] -= dt
			var ct := _clip("turn")
			var k2 := clampi(int((0.3 - a["turning"]) / 0.3 * ct["count"]), 0, ct["count"] - 1)
			if a["turn_to"] > 0:
				k2 = ct["count"] - 1 - k2
			frame = ct["start"] + k2
			flip = false
		elif moved > 0.01 and i == engine.active:
			var cw := _clip("walk")
			a["stride"] += moved * 12.0 / 38.0
			frame = cw["start"] + int(a["stride"]) % cw["count"]
			a["name"] = "walk"
			a["walk_hold"] = 0.15
		elif name_ == "walk" and a.get("walk_hold", 0.0) > 0.0 and i == engine.active:
			# Owner 2026-12-16 "walking forward sometimes makes the skele shake": the engine moves whole
			# pixels (44 px/s = 0.7 px a frame), so every few frames nothing moved and the idle pose
			# flashed between two walk frames. Hold the stride a moment over those frames.
			a["walk_hold"] = a["walk_hold"] - dt
			frame = a.get("frame", _clip("walk")["start"])
		elif name_ in ["land", "punch", "shrug", "cheer", "hit", "jump", "wave"] and a["t"] < _len(name_):
			var cl := _clip(name_ if name_ != "jump" else "land")
			frame = cl["start"] + mini(int(a["t"] * cl["fps"]), cl["count"] - 1)
		elif i == engine.active and engine.can_act() and show_aim and _aims():
			frame = _clip("aim_%d" % _aim_index(u["aim"]))["start"]
		else:
			if engine.phase == "over" and engine.teams[u["team"]]["side"] == winner_side:
				var cc := _clip("cheer")
				frame = cc["start"] + int(a["t"] * cc["fps"]) % cc["count"]
			else:
				var ci := _clip("idle")
				frame = ci["start"] + int(a["t"] * ci["fps"]) % ci["count"]
				if name_ != "idle":
					a["name"] = "idle"
	a["last_x"] = u["pos"].x
	a["frame"] = frame
	s.frame = clampi(frame, 0, s.hframes * s.vframes - 1)
	s.flip_h = flip
	var piv: Array = meta.get("pivot", [64, 118])
	var cell: Array = meta.get("cell", [128, 128])
	# rotate round the body centre, keep the feet at pos
	var centre_off := Vector2(0, -float(engine.UNIT_C))
	s.rotation = rot
	var local_piv := Vector2((cell[0] - piv[0]) if flip else piv[0], piv[1]) * SCALE
	var body: Vector2 = u["pos"] + centre_off
	s.position = body - (local_piv + centre_off).rotated(rot)

## Easy battles: the shot's flight as fading dots (disc texture: draw_circle is slow on Godot 4.7).
func _draw_arc_dots(pw: float) -> void:
	var pts: PackedVector2Array = engine.aim_path(pw)
	var n := pts.size()
	if n < 2:
		return
	var total := 0.0
	for k in range(1, n):
		total += pts[k - 1].distance_to(pts[k])
	# a dot every 16 px along the flight (the steps are far apart at full power), fading out
	var gap := 16.0
	var next := 22.0   # (the first one clear of the launcher)
	var run := 0.0
	for k in range(1, n):
		var a := pts[k - 1]
		var seg := a.distance_to(pts[k])
		while next <= run + seg and seg > 0.0:
			var q := a.lerp(pts[k], (next - run) / seg)
			var f := 1.0 - next / maxf(total, 1.0)
			draw_texture_rect(disc, Rect2(q - Vector2(7, 7), Vector2(14, 14)), false, Color(0, 0, 0, 0.35 * f + 0.1))
			draw_rect(Rect2(q - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1.0, 0.95, 0.7, 0.45 + 0.5 * f))
			next += gap
		run += seg
	var e := pts[n - 1]   # where it bursts
	draw_texture_rect(disc, Rect2(e - Vector2(12, 12), Vector2(24, 24)), false, Color(1.0, 0.85, 0.4, 0.8))

func _len(name_: String) -> float:
	var c := _clip(name_ if name_ != "jump" else "land")
	return float(c["count"]) / float(c["fps"])

func _aims() -> bool:
	return engine.WEAPONS[engine.weapon]["kind"] in engine.AIMED and not engine.on_rope() and not engine.flying()

func _aim_index(deg: float) -> int:
	var angs: Array = meta.get("aim_angles", [0.0])
	var best := 0
	for k in angs.size():
		if absf(angs[k] - deg) < absf(angs[best] - deg):
			best = k
	return best

## Where the active skeleton's hand is (world), from the baked hand points.
func hand_pos(i: int, key: String = "hand") -> Vector2:
	var s: Sprite2D = sprites[i]
	var hands: Array = meta.get(key, [])
	var f: int = anim[i]["frame"]
	if f >= hands.size():
		return engine.centre(engine.units[i])
	var cell: Array = meta.get("cell", [128, 128])
	var h := Vector2(hands[f][0], hands[f][1])
	if s.flip_h:
		h.x = cell[0] - h.x
	return s.position + h * SCALE

# -- drawing ----------------------------------------------------------------------
func _draw() -> void:
	# weapon in the active skeleton's hand + aim cross
	var i: int = engine.active
	if i >= 0 and i < engine.units.size() and engine.units[i]["alive"] and engine.phase in ["aim", "intro"] and not engine.units[i]["air"]:
		var u: Dictionary = engine.units[i]
		if anim[i].get("turning", 0.0) <= 0.0:
			# the launcher rests on the shoulder (aim poses: in the hand); the rest sit in the hand
			var at := hand_pos(i)
			if engine.weapon == "launcher" and not (engine.can_act() and show_aim):
				at = hand_pos(i, "shoulder") + Vector2(0, 2)
			_draw_held(u, at)
		if engine.can_act() and _aims() and show_aim:
			var cross: Vector2 = engine.centre(u) + engine.aim_dir(u) * 70.0
			var pulse := 0.8 + 0.2 * sin(time * 8.0)
			draw_arc(cross, 9.0 * pulse, 0, TAU, 20, Color(1, 0.3, 0.3, 0.95), 2.5)
			draw_line(cross - Vector2(13, 0), cross - Vector2(5, 0), Color(1, 0.3, 0.3), 2.0)
			draw_line(cross + Vector2(13, 0), cross + Vector2(5, 0), Color(1, 0.3, 0.3), 2.0)
			draw_line(cross - Vector2(0, 13), cross - Vector2(0, 5), Color(1, 0.3, 0.3), 2.0)
			draw_line(cross + Vector2(0, 13), cross + Vector2(0, 5), Color(1, 0.3, 0.3), 2.0)
			if power >= 0.0:
				_draw_power(u)
			if arc_power >= 0.0:
				_draw_arc_dots(arc_power)
	for p in engine.projectiles:
		_draw_projectile(p)
	for m in engine.mines:
		_draw_mine(m)
	for c in engine.crates:
		_draw_crate(c)
	# fossil skulls still in the ground glow faintly (owner 2026-12-15: breaking one gives a power-up)
	for rl in engine.relics_left() if engine.has_method("relics_left") else []:
		var gr: float = float(rl["r"]) * (2.2 + 0.25 * sin(time * 2.4))
		draw_texture_rect(disc, Rect2(rl["pos"] - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false,
				Color(0.75, 0.55, 1.0, 0.22 + 0.1 * sin(time * 2.4)))
	_draw_tools()
	for f in fx:
		_draw_fx(f)

func _draw_power(u: Dictionary) -> void:
	var c: Vector2 = engine.centre(u)
	var d: Vector2 = engine.aim_dir(u)
	var n := 12
	for k in n:
		var t0 := float(k) / n
		if t0 > power:
			break
		var col := Color(1.0, 1.0 - t0 * 0.8, 0.2 * (1.0 - t0))
		var p := c + d * (22.0 + t0 * 46.0)
		draw_rect(Rect2(p - Vector2(2.5 + t0 * 3, 2.5 + t0 * 3), Vector2(5 + t0 * 6, 5 + t0 * 6)), col)

func _draw_held(u: Dictionary, hand: Vector2) -> void:
	var w: String = engine.weapon
	var d: Vector2 = engine.aim_dir(u) if _aims() else Vector2(u["facing"], 0)
	match w:
		"launcher":
			# a long bone tube on the shoulder
			var back := hand - d * 12.0
			var tip := hand + d * 20.0
			draw_line(back, tip, Color(0.12, 0.08, 0.1), 9.0)
			draw_line(back, tip, Color(0.88, 0.84, 0.72), 6.0)
			draw_rect(Rect2(tip - Vector2(4, 4), Vector2(8, 8)), Color(0.88, 0.84, 0.72))
			draw_rect(Rect2(back - Vector2(4, 4), Vector2(8, 8)), Color(0.88, 0.84, 0.72))
			draw_line(hand - d * 2.0, hand + d * 5.0, Color(0.45, 0.28, 0.16), 7.0)
		"grenade":
			_draw_skull(hand + d * 4.0, 5.5, 0.0)
		"keg":
			_draw_keg(hand + Vector2(u["facing"] * 6.0, -2.0), 0.0)
		"shove":
			pass
		"scatter":
			_draw_skull(hand + d * 4.0, 5.0, 0.0)
			for k in 3:
				draw_line(hand + Vector2(-5 + k * 5, -7), hand + Vector2(-4 + k * 5, -11), Color(0.92, 0.88, 0.76), 2.0)
		"seeker":
			_draw_wisp(hand + d * 6.0, 0.8)
		"rifle":
			var back := hand - d * 10.0
			var tip := hand + d * 22.0
			draw_line(back, tip, Color(0.12, 0.08, 0.1), 6.0)
			draw_line(back, tip, Color(0.88, 0.84, 0.72), 3.5)
			for k in 3:
				var q := back.lerp(tip, 0.35 + k * 0.18)
				draw_line(q, q + d.orthogonal() * 4.0, Color(0.88, 0.84, 0.72), 1.5)
		"ravens":
			Icons._bird(self, hand + Vector2(0, -6), 6.0)
		"tomb":
			Icons._headstone(self, hand + Vector2(u["facing"] * 4.0, -4), 6.0)
		"trap":
			Icons._trap(self, hand + Vector2(u["facing"] * 4.0, 0), 6.0, true)
		"shovel":
			var sh := Vector2(u["facing"], 0.35).normalized()
			draw_line(hand - sh * 10.0, hand + sh * 10.0, Color(0.45, 0.28, 0.16), 3.0)
			draw_colored_polygon(PackedVector2Array([hand + sh * 10.0 + sh.orthogonal() * 4.0, hand + sh * 17.0,
				hand + sh * 10.0 - sh.orthogonal() * 4.0]), Color(0.55, 0.57, 0.62))
		"hook":
			Icons.draw(self, "hook", hand + d * 4.0, 6.0)
		"swap":
			draw_texture_rect(disc, Rect2(hand - Vector2(9, 9), Vector2(18, 18)), false, Color(0.75, 0.45, 1.0, 0.8))
		"plank":
			draw_line(hand - Vector2(u["facing"] * 10.0, -6), hand + Vector2(u["facing"] * 10.0, -8), Color(0.58, 0.36, 0.18), 4.0)

func _draw_skull(p: Vector2, r: float, rot: float) -> void:
	draw_circle(p, r + 1.5, Color(0.1, 0.07, 0.09))
	draw_circle(p, r, Color(0.92, 0.89, 0.8))
	var e := Vector2(r * 0.42, 0).rotated(rot)
	var dn := Vector2(0, r * 0.12).rotated(rot)
	draw_rect(Rect2(p - e - Vector2(1.6, 1.6) + dn, Vector2(3.2, 3.2)), Color(0.1, 0.05, 0.08))
	draw_rect(Rect2(p + e - Vector2(1.6, 1.6) + dn, Vector2(3.2, 3.2)), Color(0.1, 0.05, 0.08))

func _draw_keg(p: Vector2, rot: float) -> void:
	var t := Transform2D(rot, p)
	draw_set_transform_matrix(t)
	draw_rect(Rect2(-7, -9, 14, 18), Color(0.1, 0.06, 0.05))
	draw_rect(Rect2(-6, -8, 12, 16), Color(0.55, 0.32, 0.16))
	draw_rect(Rect2(-6, -5, 12, 2), Color(0.25, 0.25, 0.28))
	draw_rect(Rect2(-6, 3, 12, 2), Color(0.25, 0.25, 0.28))
	draw_line(Vector2(0, -8), Vector2(3, -13), Color(0.85, 0.8, 0.6), 1.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_projectile(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	match p["kind"]:
		"rocket":
			var d: Vector2 = p["vel"].normalized()
			draw_line(pos - d * 12.0, pos + d * 6.0, Color(0.1, 0.07, 0.09), 8.0)
			draw_line(pos - d * 11.0, pos + d * 5.0, Color(0.92, 0.88, 0.76), 5.0)
			draw_rect(Rect2(pos + d * 5.0 - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.92, 0.88, 0.76))
			if randf() < 0.7:
				fx.append({"k": "smoke", "pos": pos - d * 12.0, "vel": -d * 20.0, "t": 0.0, "life": 0.7, "r": randf_range(4, 7)})
		"grenade":
			_draw_skull(pos, 5.5, p["age"] * 9.0 * signf(p["vel"].x + 0.001))
			_spark(pos + Vector2(0, -7), p["fuse"])
		"keg":
			_draw_keg(pos + Vector2(0, -8), 0.0)
			_spark(pos + Vector2(3, -21), p["fuse"])
		"seeker":
			_draw_wisp(pos, 1.0)
			if randf() < 0.8:
				fx.append({"k": "smoke", "pos": pos, "vel": -p["vel"].normalized() * 20.0, "t": 0.0, "life": 0.6,
						"r": randf_range(4, 7), "col": Color(0.4, 1.0, 0.75, 0.5)})
		"shard":
			var d2: Vector2 = p["vel"].normalized()
			draw_line(pos - d2 * 5.0, pos + d2 * 5.0, Color(0.1, 0.07, 0.09), 4.5)
			draw_line(pos - d2 * 4.0, pos + d2 * 4.0, Color(0.92, 0.88, 0.76), 2.5)
		"bomb":
			draw_circle(pos, 5.5, Color(0.1, 0.07, 0.09))
			draw_circle(pos, 4.2, Color(0.25, 0.22, 0.26))
			_spark(pos + Vector2(0, -7), 1.0)
		"tomb":
			Icons._headstone(self, pos + Vector2(0, -14), 16.0)
		"trap":
			Icons._trap(self, pos + Vector2(0, -4), 8.0, true)
	if p["kind"] in ["grenade", "keg"] and p["fuse"] > 0.0:
		var txt := str(ceili(p["fuse"]))
		draw_string(font, pos + Vector2(-5, -24), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

## A soul wisp: glow, bright core, two dark eyes.
func _draw_wisp(p: Vector2, k: float) -> void:
	var r := 12.0 * k * (0.9 + 0.1 * sin(time * 12.0))
	draw_texture_rect(disc, Rect2(p - Vector2(r, r) * 1.6, Vector2(r, r) * 3.2), false, Color(0.4, 1.0, 0.75, 0.45))
	draw_circle(p, 5.0 * k, Color(0.75, 1.0, 0.88))
	draw_rect(Rect2(p + Vector2(-3, -2) * k, Vector2(1.6, 2.0) * k), Color(0.05, 0.15, 0.1))
	draw_rect(Rect2(p + Vector2(1.4, -2) * k, Vector2(1.6, 2.0) * k), Color(0.05, 0.15, 0.1))

## A set Bone Trap: jaws open; a red eye once armed; shut and flashing when sprung.
func _draw_mine(m: Dictionary) -> void:
	var p: Vector2 = m["pos"]
	var sprung: bool = m["fuse"] >= 0.0
	Icons._trap(self, p + Vector2(0, -5), 8.0, not sprung)
	if m["arm"] <= 0.0:
		var blink := sprung or fmod(time, 1.2) < 0.25
		if blink:
			draw_texture_rect(disc, Rect2(p + Vector2(-7, -11), Vector2(14, 14)), false, Color(1, 0.25, 0.2, 0.8))

## M4: a crate (bottom centre at pos): a coffin-wood box with a bone cross (health: green glow) or
## a skull (weapons: gold), under a tattered bat-wing parachute while it falls.
func _draw_crate(c: Dictionary) -> void:
	var p: Vector2 = c["pos"]
	var bob := sin(time * 3.0 + p.x) * 2.0 if c["air"] else 0.0
	var b := Rect2(p + Vector2(-9, -18 + bob), Vector2(18, 18))
	if c["air"]:
		var top := p + Vector2(0, -44 + bob)
		var wc := Color(0.16, 0.1, 0.16)
		draw_colored_polygon(PackedVector2Array([top + Vector2(-22, 6), top + Vector2(-12, -6), top + Vector2(0, -2),
				top + Vector2(12, -6), top + Vector2(22, 6), top + Vector2(14, 3), top + Vector2(7, 7), top + Vector2(0, 3),
				top + Vector2(-7, 7), top + Vector2(-14, 3)]), wc)
		draw_line(top + Vector2(-20, 5), b.position, Color(0.8, 0.75, 0.6, 0.8), 1.0)
		draw_line(top + Vector2(20, 5), b.position + Vector2(18, 0), Color(0.8, 0.75, 0.6, 0.8), 1.0)
	var glow := Color(0.4, 1.0, 0.5, 0.25) if c["kind"] == "hp" else Color(1.0, 0.8, 0.3, 0.25)
	glow.a *= 0.7 + 0.3 * sin(time * 4.0)
	draw_texture_rect(disc, b.grow(10), false, glow)
	draw_rect(b.grow(1), Color(0.08, 0.05, 0.04))
	draw_rect(b, Color(0.5, 0.31, 0.16))
	draw_rect(Rect2(b.position + Vector2(0, 5), Vector2(18, 2)), Color(0.33, 0.2, 0.1))
	draw_rect(Rect2(b.position + Vector2(0, 11), Vector2(18, 2)), Color(0.33, 0.2, 0.1))
	var m := b.get_center()
	if c["kind"] == "hp":
		draw_rect(Rect2(m + Vector2(-1.5, -6), Vector2(3, 12)), Color(0.92, 0.9, 0.8))
		draw_rect(Rect2(m + Vector2(-6, -1.5), Vector2(12, 3)), Color(0.92, 0.9, 0.8))
		draw_rect(Rect2(m + Vector2(-1, -5), Vector2(2, 10)), Color(0.35, 0.85, 0.45))
		draw_rect(Rect2(m + Vector2(-5, -1), Vector2(10, 2)), Color(0.35, 0.85, 0.45))
	else:
		_draw_skull(m, 5.0, 0.0)

## The chain of the Chain Hook and Bat Wings on whoever has them out.
func _draw_tools() -> void:
	for i in engine.units.size():
		var u: Dictionary = engine.units[i]
		if not u["alive"]:
			continue
		if not u["rope"].is_empty():
			var a: Vector2 = u["rope"]["a"]
			var h: Vector2 = engine.centre(u) + Vector2(0, -4)
			_chain(h, a)
			Icons.draw(self, "hook", a + Vector2(0, 3), 6.0)
		if float(u["wings"]) > 0.0:
			var flap := 0.5 + 0.5 * sin(time * 22.0)
			var back: Vector2 = engine.centre(u) + Vector2(-u["facing"] * 3.0, -6)
			Icons._wing(self, back, 16.0, 1.0, flap)
			Icons._wing(self, back, 16.0, -1.0, flap)

## A chain from a to b: a dark core with links along it (one multiline).
func _chain(a: Vector2, b: Vector2) -> void:
	var n := int(a.distance_to(b) / 7.0)
	var pts := PackedVector2Array()
	for k in n + 1:
		var q := a.lerp(b, float(k) / maxf(1.0, n))
		pts.append(q + Vector2(-1.5, 0))
		pts.append(q + Vector2(1.5, 0))
	draw_line(a, b, Color(0.1, 0.08, 0.1), 3.0)
	draw_line(a, b, Color(0.55, 0.57, 0.62), 1.6)
	if pts.size() >= 2:
		draw_multiline(pts, Color(0.7, 0.72, 0.78), 2.0)

## Where a "target" weapon will land; the Coffin Plank's ghost (red = can't).
## Drawn on `front` so the ground never hides the marker.
func _draw_target() -> void:
	var ci: Node2D = front   # over the ground and the skeletons
	var w: String = engine.weapon
	var t: Vector2 = engine.target
	if t == Vector2.INF or not engine.WEAPONS[w].get("target", false):
		return
	var pulse := 0.85 + 0.15 * sin(time * 7.0)
	if w == "plank":
		var ends: Array = engine.plank_ends(t)
		var u: Dictionary = engine.unit()
		var ok: bool = not u.is_empty() and t.distance_to(engine.centre(u)) <= engine.WEAPONS["plank"]["reach"]
		var col := Color(0.58, 0.36, 0.18, 0.6) if ok else Color(1, 0.3, 0.3, 0.5)
		ci.draw_line(ends[0], ends[1], col, engine.PLANK_W)
		return
	var col2 := Color(0.75, 0.45, 1.0) if w == "swap" else Color(1, 0.3, 0.3)
	ci.draw_arc(t, 14.0 * pulse, 0, TAU, 24, col2, 2.5)
	ci.draw_line(t + Vector2(-20, -20) * pulse, t + Vector2(-8, -8) * pulse, col2, 2.5)
	ci.draw_line(t + Vector2(20, -20) * pulse, t + Vector2(8, -8) * pulse, col2, 2.5)
	ci.draw_line(t + Vector2(-20, 20) * pulse, t + Vector2(-8, 8) * pulse, col2, 2.5)
	ci.draw_line(t + Vector2(20, 20) * pulse, t + Vector2(8, 8) * pulse, col2, 2.5)
	if engine.WEAPONS[w]["kind"] == "strike":
		ci.draw_line(Vector2(t.x, t.y - 26), Vector2(t.x, t.y - 300), Color(col2, 0.25), 2.0)

func _spark(p: Vector2, fuse_left: float) -> void:
	var k := 0.6 + 0.4 * sin(time * 30.0)
	draw_rect(Rect2(p - Vector2(2, 2) * k, Vector2(4, 4) * k), Color(1.0, 0.8, 0.3))

func _draw_fx(f: Dictionary) -> void:
	var k: float = f["t"] / f["life"]
	match f["k"]:
		"flash":
			var r: float = f["r"] * (0.6 + k * 0.6)
			var fc: Color = f.get("col", Color(1.0, 0.85, 0.45))
			fc.a = 1.0 - k
			draw_texture_rect(disc, Rect2(f["pos"] - Vector2(r, r), Vector2(r, r) * 2.0), false, fc)
		"soul":
			_draw_wisp(f["pos"], 1.3 * (1.0 - k * 0.6))
		"tracer":
			draw_line(f["a"], f["b"], Color(1.0, 0.95, 0.7, 1.0 - k), 2.5 * (1.0 - k) + 0.5)
		"chain":
			var cb: Vector2 = f["a"].lerp(f["b"], 1.0 - absf(1.0 - k * 2.0))
			_chain(f["a"], cb)
		"raven":
			Icons._bird(self, f["pos"], 14.0 + 3.0 * sin(f["t"] * 18.0))
		"ring":
			draw_arc(f["pos"], f["r"] * (0.5 + k * 0.9), 0, TAU, 32, Color(1.0, 0.9, 0.6, 1.0 - k), 4.0 * (1.0 - k) + 1.0)
		"smoke":
			var r2: float = f["r"] * (0.7 + k * 0.8)
			var sc: Color = f.get("col", Color(0.25, 0.22, 0.26, 0.55))
			sc.a *= 1.0 - k
			draw_texture_rect(disc, Rect2(f["pos"] - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, sc)
		"bit":
			var s: float = f["s"]
			var c: Color = f["col"]
			c.a *= 1.0 - k * k
			draw_rect(Rect2(f["pos"] - Vector2(s, s) * 0.5, Vector2(s, s)), c)

## Names, health, numbers and the sea, over the skeletons.
func _draw_front() -> void:
	if target_ui:
		_draw_target()
	var fsz := 13
	for i in engine.units.size():
		var u: Dictionary = engine.units[i]
		if not u["alive"]:
			continue
		var col := team_color(u["team"])
		var top: Vector2 = u["pos"] + Vector2(0, -56)
		var hp_txt := str(maxi(0, u["hp"]))
		var nm := tr(u["name"])
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var hw := font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz + 1).x
		var active: bool = i == engine.active and engine.phase in ["intro", "aim", "retreat"]
		if active:
			var bob := sin(time * 5.0) * 3.0
			var tip := top + Vector2(0, -30 + bob)
			front.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -10), tip + Vector2(7, -10)]), col)
		front.draw_rect(Rect2(top + Vector2(-nw / 2.0 - 4, -26), Vector2(nw + 8, 15)), Color(0, 0, 0, 0.55))
		front.draw_string(font, top + Vector2(-nw / 2.0, -14), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col.lightened(0.3))
		front.draw_rect(Rect2(top + Vector2(-hw / 2.0 - 4, -9), Vector2(hw + 8, 16)), Color(0, 0, 0, 0.6))
		front.draw_rect(Rect2(top + Vector2(-hw / 2.0 - 4, -9), Vector2(hw + 8, 16)), col, false, 1.5)
		front.draw_string(font, top + Vector2(-hw / 2.0, 4), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz + 1, Color.WHITE)
		if u.get("vip", false):   # M4: the skeleton a mission says to protect wears a gold bell
			var bc := top + Vector2(nw / 2.0 + 12.0, -19)
			var gold := Color(1.0, 0.8, 0.3)
			front.draw_colored_polygon(PackedVector2Array([bc + Vector2(-6, 5), bc + Vector2(-4, -3), bc + Vector2(0, -6),
					bc + Vector2(4, -3), bc + Vector2(6, 5)]), gold)
			front.draw_rect(Rect2(bc + Vector2(-7, 4), Vector2(14, 2)), gold.darkened(0.3))
			front.draw_rect(Rect2(bc + Vector2(-1.5, 6), Vector2(3, 3)), gold.darkened(0.3))
	for f in fx:
		if f["k"] == "num":
			var k: float = f["t"] / f["life"]
			var c: Color = f["col"].lightened(0.35)
			c.a = 1.0 - k * k
			front.draw_string_outline(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 22, 5, Color(0, 0, 0, c.a))
			front.draw_string(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 22, c)
	_draw_sea()

func _draw_sea() -> void:
	var w: float = engine.terrain.w + 1200.0
	var y: float = engine.water_y
	for layer in 2:
		var pts := PackedVector2Array()
		var amp := 5.0 + layer * 2.0
		var off := float(layer) * 9.0
		var x := -600.0
		while x <= w:
			pts.append(Vector2(x, y + off + sin(x / 70.0 + time * (1.4 + layer * 0.5)) * amp))
			x += 24.0
		pts.append(Vector2(w, y + 900))
		pts.append(Vector2(-600, y + 900))
		var col := Color(0.12, 0.25, 0.32, 0.72) if layer == 0 else Color(0.08, 0.17, 0.24, 0.92)
		front.draw_colored_polygon(pts, col)
	# foam crests
	var x2 := -600.0
	var lines := PackedVector2Array()
	while x2 <= w:
		var yy := y + sin(x2 / 70.0 + time * 1.4) * 5.0
		lines.append(Vector2(x2, yy))
		lines.append(Vector2(x2 + 14.0, y + sin((x2 + 14.0) / 70.0 + time * 1.4) * 5.0))
		x2 += 48.0
	front.draw_multiline(lines, Color(0.75, 0.9, 1.0, 0.35), 2.0)

# -- lights and fog (2026-12-16) -----------------------------------------------------
func _load_lights() -> void:
	lights = []
	var path := str(engine.MAPS[clampi(engine.map_index, 0, engine.MAPS.size() - 1)]["path"]).get_basename() + ".json"
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary and d.get("lights") is Array:
		for e in d["lights"]:
			if e is Array and e.size() >= 6:
				lights.append([Vector2(float(e[0]), float(e[1])), float(e[2]), str(e[3]), Vector2(float(e[4]), float(e[5]))])

## Fog banks hug the ground: most low over the sea and the valleys, some higher up; thick fog has more, denser.
func _make_banks() -> void:
	banks = []
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + engine.map_index
	var n := 10 if engine.fog <= 1 else 18
	for i in n:
		var high := r.randf() < 0.3
		banks.append({"x": r.randf_range(-700.0, engine.terrain.w + 700.0),
				"y": engine.water_y - (r.randf_range(260.0, 520.0) if high else r.randf_range(10.0, 240.0)),
				"w": r.randf_range(520.0, 980.0), "h": r.randf_range(110.0, 210.0), "a": r.randf_range(0.6, 1.0),
				"sp": r.randf_range(0.6, 1.4)})

const LIGHT_COL := {"lantern": Color(1.0, 0.78, 0.4), "window": Color(1.0, 0.62, 0.25), "fire": Color(1.0, 0.5, 0.15),
		"torch": Color(1.0, 0.55, 0.2), "candle": Color(1.0, 0.82, 0.5), "cauldron": Color(0.35, 1.0, 0.45),
		"rose": Color(0.8, 0.35, 0.9)}

func _draw_glow() -> void:
	var t: float = time
	for i in lights.size():
		var l: Array = lights[i]
		if not engine.terrain.is_solid(l[3].x, l[3].y):
			continue                                    # blown away: the light is out
		var p: Vector2 = l[0]
		var r: float = l[1]
		var kind: String = l[2]
		var col: Color = LIGHT_COL.get(kind, Color(1, 0.8, 0.5))
		var flick := 1.0
		if kind in ["fire", "torch", "candle"]:
			flick = 0.85 + 0.1 * sin(t * 11.0 + i * 1.7) + 0.06 * sin(t * 23.0 + i)
		elif kind == "cauldron":
			flick = 0.85 + 0.15 * sin(t * 2.2 + i)
		var rr := r * flick
		var c := col
		c.a = 0.28
		glow.draw_texture_rect(disc, Rect2(p - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, c)
		if kind == "rose":                             # stained glass: red, blue and gold behind the tracery
			for k in 3:
				var cc: Color = [Color(0.9, 0.2, 0.25, 0.35), Color(0.25, 0.35, 1.0, 0.35), Color(1.0, 0.75, 0.3, 0.3)][k]
				var o := Vector2(cos(k * 2.1 + t * 0.3), sin(k * 2.1 + t * 0.3)) * r * 0.18
				glow.draw_texture_rect(disc, Rect2(p + o - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), false, cc)
			continue
		var core := c.lightened(0.4)
		core.a = 0.55
		var cr := 4.0 + r * 0.08
		if kind in ["fire", "torch", "candle"]:       # a little flame licking up
			var fl := cr * (1.0 + 0.3 * sin(t * 17.0 + i))
			glow.draw_texture_rect(disc, Rect2(p + Vector2(-fl, -fl * 2.2), Vector2(fl * 2.0, fl * 3.0)), false, core)
		elif kind == "cauldron":                       # bubbles rising off the brew
			for k in 4:
				var ph := fposmod(t * 0.6 + k * 0.25, 1.0)
				var bp := p + Vector2(sin(k * 2.3 + t) * 14.0, -ph * 50.0)
				var bc := Color(0.5, 1.0, 0.55, 0.6 * (1.0 - ph))
				glow.draw_texture_rect(disc, Rect2(bp - Vector2(4, 4), Vector2(8, 8)), false, bc)
		else:
			glow.draw_texture_rect(disc, Rect2(p - Vector2(cr, cr), Vector2(cr, cr) * 2.0), false, core)

func _draw_fog() -> void:
	if engine.fog <= 0:
		return
	var col: Color = FOG_COL.get(engine.sky, FOG_COL["night"])
	var base := 0.16 if engine.fog == 1 else 0.3
	for b in banks:
		var c := col
		c.a = base * float(b["a"]) * (0.85 + 0.15 * sin(time * 0.4 + float(b["sp"]) * 5.0))
		fog_layer.draw_texture_rect(disc, Rect2(b["x"] - b["w"] / 2.0, b["y"] - b["h"] / 2.0, b["w"], b["h"]), false, c)
	if engine.fog == 2:                                # thick: a veil over the whole field too
		var v := col
		v.a = 0.12
		fog_layer.draw_rect(Rect2(-800, -600, engine.terrain.w + 1600.0, engine.water_y + 600.0), v)

func _make_disc() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
