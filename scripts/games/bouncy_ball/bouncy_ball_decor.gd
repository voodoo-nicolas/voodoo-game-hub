extends RefCounted

## Ball Climb: what hangs on the walls of the 20 places (windows, banners, gears, vines, books, crystals...).
## Every kind is one small mesh (bouncy_ball_geo.gd), placed many times where no ledge is in the way.
## x = out of the wall (the wall is at 0, keep below ~0.35: the ball rolls at 0.7), y = up, z = along the wall.

const Geo = preload("res://scripts/games/bouncy_ball/bouncy_ball_geo.gd")

## half width, half height (room it needs), and how it sits: "" anywhere, "low" stands on y = 0 of its spot
const SIZE := {
	"slit": [0.5, 0.75], "banner": [0.5, 1.1], "torch": [0.3, 0.6], "shield": [0.45, 0.5], "townwindow": [0.75, 0.8], "awning": [0.95, 0.75],
	"drainpipe": [0.2, 1.4], "aircon": [0.5, 0.4], "vines": [0.6, 1.2], "fern": [0.5, 0.45], "boulder": [0.6, 0.5], "drybush": [0.4, 0.4], "ladder": [0.4, 1.4],
	"lantern": [0.3, 0.5], "gear": [0.75, 0.75], "clock": [0.8, 0.8], "pipe": [0.9, 0.9], "gauge": [0.35, 0.35], "neon": [0.7, 0.6], "billboard": [1.0, 0.7],
	"dish": [0.45, 0.45], "icicles": [0.8, 0.7], "libladder": [0.35, 1.7], "painting": [0.6, 0.75], "bookpile": [0.45, 0.4], "bust": [0.35, 0.55],
	"lavafall": [0.45, 1.5], "chain": [0.15, 1.3], "waterspout": [0.35, 1.3], "lolly": [0.5, 0.8], "cane": [0.35, 0.8], "gumdrop": [0.35, 0.3],
	"halfcolumn": [0.35, 1.8], "sundisc": [0.6, 0.6], "porthole": [0.5, 0.5], "lifebuoy": [0.45, 0.45], "rope": [0.7, 0.7], "waterjet": [0.45, 1.4],
	"hatch": [0.6, 0.7], "warnsign": [0.45, 0.45], "gems": [0.55, 0.6], "mushrooms": [0.5, 0.5], "solar": [0.9, 0.55], "branch": [0.7, 0.6], "treedoor": [0.5, 0.75],
	"emptywindow": [0.7, 0.8], "worklamp": [0.35, 0.4], "rebar": [0.5, 0.4], "tarp": [0.8, 0.9],
}

## v = 0..1, a different one for each variant (each kind is built in 2).
static func build(kind: String, place: Dictionary, v: int) -> Object:
	var g = Geo.new()
	var band := Color(place.band)
	var edge := Color(place.edge)
	var win := Color(place.win)
	var dark := Color("241c30")
	var iron := Color("3c3c48")
	var wood := Color("8a5a34")
	match kind:
		"slit":   # an arched window with a stone frame
			g.box(Vector3(0.02, -0.05, 0), Vector3(0.05, 0.95, 0.46), Geo.glow(win, 0.75))
			g.tube(Vector3(-0.02, 0.42, 0), Vector3(0.045, 0.42, 0), 0.23, 0.23, Geo.glow(win, 0.75), 12)
			for z in [-0.29, 0.29]:
				g.box(Vector3(0.07, -0.05, z), Vector3(0.16, 0.96, 0.13), band.lightened(0.15))
			g.ring(Vector3(0.07, 0.42, 0), Vector3.RIGHT, 0.29, 0.075, band.lightened(0.22), 8, 4, PI, _arc_from(PI))
			g.box(Vector3(0.12, -0.58, 0), Vector3(0.28, 0.12, 0.86), band.lightened(0.3))
			g.box(Vector3(0.06, -0.05, 0), Vector3(0.05, 0.94, 0.05), dark)
			g.box(Vector3(0.06, 0.1, 0), Vector3(0.05, 0.05, 0.44), dark)
		"banner":
			var cols := [Color("c8283c"), Color("e8b83c")] if v == 0 else [Color("2f58c8"), Color("f0f0ff")]
			g.tube(Vector3(0.12, 0.95, -0.46), Vector3(0.12, 0.95, 0.46), 0.04, 0.04, Color("d8a840"), 6)
			for z in [-0.46, 0.46]:
				g.ball(Vector3(0.12, 0.95, z), Vector3.ONE * 0.07, Color("ffd860"), 6, 4)
			for i in 6:   # hangs in soft waves
				var y0 := 0.93 - i * 0.28
				var y1 := y0 - 0.28
				var x0 := 0.11 + 0.035 * sin(i * 1.3)
				var x1 := 0.11 + 0.035 * sin((i + 1) * 1.3)
				var sh := 1.0 - 0.05 * i
				g.quad(Vector3(x1, y1, -0.36), Vector3(x1, y1, 0.36), Vector3(x0, y0, 0.36), Vector3(x0, y0, -0.36), cols[0] * Color(sh, sh, sh), Vector3.RIGHT)
				for z in [-0.31, 0.31]:
					g.quad(Vector3(x1 + 0.01, y1, z - 0.035), Vector3(x1 + 0.01, y1, z + 0.035), Vector3(x0 + 0.01, y0, z + 0.035), Vector3(x0 + 0.01, y0, z - 0.035), cols[1], Vector3.RIGHT)
			for z in [-0.18, 0.18]:
				g.tri(Vector3(0.11, -0.75, z - 0.18), Vector3(0.11, -0.75, z + 0.18), Vector3(0.12, -1.05, z), cols[0].darkened(0.2), Vector3.RIGHT)
			g.tube(Vector3(0.15, 0.15, 0), Vector3(0.17, 0.15, 0), 0.19, 0.19, cols[1], 12)
			if v == 0:
				g.box(Vector3(0.18, 0.15, 0), Vector3(0.02, 0.2, 0.2), cols[0], Basis(Vector3.RIGHT, PI / 4))
			else:
				g.tube(Vector3(0.17, 0.15, 0), Vector3(0.19, 0.15, 0), 0.09, 0.09, cols[0], 5)
		"torch":
			g.box(Vector3(0.04, -0.25, 0), Vector3(0.08, 0.34, 0.16), iron)
			g.tube(Vector3(0.05, -0.32, 0), Vector3(0.24, 0.05, 0), 0.04, 0.06, wood, 6)
			g.tube(Vector3(0.23, 0.02, 0), Vector3(0.27, 0.14, 0), 0.1, 0.13, iron, 8)
			var hot := Color(place.get("glow", "ff9a30"))
			g.ball(Vector3(0.27, 0.27, 0), Vector3(0.12, 0.2, 0.12), Geo.glow(hot, 0.95), 7, 5, 0.18, 3, null)
			g.ball(Vector3(0.28, 0.24, 0), Vector3(0.07, 0.13, 0.07), Geo.glow(Color("fff0a0"), 1.0), 6, 4)
			g.tube(Vector3(0.27, 0.38, 0.01), Vector3(0.25, 0.58, -0.03), 0.06, 0.0, Geo.glow(hot, 0.95), 5, false)
		"shield":
			for k in [[-1.0, Color("8a3a4a")], [1.0, Color("3a5a9a")]]:
				g.box(Vector3(0.05, 0.05, 0), Vector3(0.035, 1.05, 0.07), Color("c8d0dc"), Basis(Vector3.RIGHT, k[0] * 0.7))
			var c1 := Color("3a68c8") if v == 0 else Color("b03040")
			g.tube(Vector3(0.06, 0.02, 0), Vector3(0.13, 0.02, 0), 0.37, 0.33, Color("d8a840"), 14)
			g.tube(Vector3(0.12, 0.02, 0), Vector3(0.155, 0.02, 0), 0.30, 0.27, c1, 14)
			g.ball(Vector3(0.15, 0.02, 0), Vector3(0.08, 0.11, 0.11), Color("ffd860"), 8, 5)
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4
				g.ball(Vector3(0.14, 0.02 + sin(a) * 0.32, cos(a) * 0.32), Vector3.ONE * 0.035, Color("fff0a0"), 5, 3)
		"townwindow":
			var lit := v == 0
			g.box(Vector3(0.0, 0.05, 0), Vector3(0.06, 1.1, 0.78), Geo.glow(win, 0.6) if lit else Color("4a6a9a"))
			for z in [-0.42, 0.42]:
				g.box(Vector3(0.06, 0.05, z), Vector3(0.12, 1.2, 0.08), Color("fff4e0"))
			for y in [-0.52, 0.62]:
				g.box(Vector3(0.06, y, 0), Vector3(0.14, 0.09, 0.95), Color("fff4e0"))
			g.box(Vector3(0.05, 0.05, 0), Vector3(0.05, 1.1, 0.05), Color("fff4e0"))
			g.box(Vector3(0.05, 0.2, 0), Vector3(0.05, 0.05, 0.8), Color("fff4e0"))
			g.box(Vector3(0.07, 0.72, 0), Vector3(0.18, 0.13, 1.1), band)
			var sc := Color("3a8a7a") if v == 0 else Color("3a5a9a")
			for z in [-0.62, 0.62]:
				g.box(Vector3(0.05, 0.05, z), Vector3(0.07, 1.12, 0.3), sc)
				for k in 6:
					g.box(Vector3(0.09, -0.38 + k * 0.17, z), Vector3(0.02, 0.05, 0.22), sc.darkened(0.3))
			g.box(Vector3(0.17, -0.62, 0), Vector3(0.26, 0.18, 0.86), Color("a85a34"))
			for k in 9:   # flowers
				var z2 := -0.36 + k * 0.09
				g.ball(Vector3(0.17 + 0.05 * sin(k * 2.0), -0.49 + 0.03 * cos(k * 3.0), z2), Vector3(0.08, 0.07, 0.08), Color("4a9a40"), 5, 3)
				g.ball(Vector3(0.22 + 0.05 * sin(k * 2.7), -0.42 + 0.03 * cos(k * 5.0), z2), Vector3.ONE * 0.05, [Color("ff5a7a"), Color("ffd23d"), Color("ffffff")][k % 3], 5, 3)
		"awning":
			g.box(Vector3(0.0, -0.3, 0), Vector3(0.05, 0.85, 1.3), Geo.glow(win, 0.55))
			for z in [-0.68, 0.0, 0.68]:
				g.box(Vector3(0.05, -0.3, z), Vector3(0.1, 0.9, 0.07), wood.darkened(0.2))
			g.box(Vector3(0.05, -0.74, 0), Vector3(0.16, 0.1, 1.5), wood)
			for k in 8:
				var z0 := -0.88 + k * 0.22
				var cc := (Color("e03a48") if v == 0 else Color("2f8ad0")) if k % 2 == 0 else Color("fff8ee")
				g.quad(Vector3(0.42, 0.12, z0), Vector3(0.42, 0.12, z0 + 0.22), Vector3(0.0, 0.5, z0 + 0.22), Vector3(0.0, 0.5, z0), cc, Vector3(0.7, 0.75, 0))
				g.quad(Vector3(0.43, -0.02, z0 + 0.02), Vector3(0.43, -0.02, z0 + 0.20), Vector3(0.42, 0.13, z0 + 0.22), Vector3(0.42, 0.13, z0), cc.darkened(0.08), Vector3.RIGHT)
		"drainpipe":
			g.tube(Vector3(0.1, -1.4, 0), Vector3(0.1, 1.4, 0), 0.07, 0.07, Color("6a7a80"), 8)
			for y in [-1.1, 0.0, 1.1]:
				g.tube(Vector3(0.1, y - 0.05, 0), Vector3(0.1, y + 0.05, 0), 0.1, 0.1, Color("8a9aa0"), 8)
				g.box(Vector3(0.03, y, 0), Vector3(0.06, 0.06, 0.26), Color("8a9aa0"))
		"aircon":
			g.box(Vector3(0.17, 0, 0), Vector3(0.32, 0.55, 0.8), Color("dcdcd4"))
			g.tube(Vector3(0.33, 0, 0.12), Vector3(0.345, 0, 0.12), 0.22, 0.22, dark, 14)
			for k in 4:
				g.box(Vector3(0.35, 0, 0.12), Vector3(0.015, 0.40, 0.05), Color("8a8a90"), Basis(Vector3.RIGHT, k * PI / 4))
			for k in 4:
				g.box(Vector3(0.335, -0.15 + k * 0.1, -0.24), Vector3(0.015, 0.03, 0.22), Color("8a8a88"))
			for z in [-0.28, 0.28]:
				g.box(Vector3(0.14, -0.33, z), Vector3(0.28, 0.06, 0.06), iron)
		"vines":
			var r := _rng(kind, v)
			for s in 5:
				var z := -0.45 + s * 0.22 + r.randf_range(-0.06, 0.06)
				var len_ := r.randf_range(1.1, 2.2)
				var y := 1.1
				var zz := z
				while y > 1.1 - len_:
					var nz := zz + r.randf_range(-0.06, 0.06)
					g.tube(Vector3(0.05, y, zz), Vector3(0.06, y - 0.2, nz), 0.018, 0.016, Color("4a5a2a"), 4, false)
					for k in 2:
						var side := 1.0 if k == 0 else -1.0
						var gc := Color("3f9a3a").lerp(Color("9ad84a"), r.randf())
						var root := Vector3(0.06, y - 0.1 * k, zz)
						g.leaf(root, root + Vector3(r.randf_range(0.08, 0.2), r.randf_range(-0.2, -0.05), side * r.randf_range(0.1, 0.2)), Vector3(0.02, 0.05, side * 0.06), gc.darkened(0.25), gc)
					y -= 0.2
					zz = nz
				if v == 1 or s % 2 == 0:
					g.ball(Vector3(0.12, 1.1 - len_ * 0.6, z), Vector3.ONE * 0.06, Color("ff7ab0") if v == 1 else Color("ffe070"), 6, 4)
		"fern":
			var r := _rng(kind, v)
			for k in 11:
				var a := lerpf(-1.25, 1.25, k / 10.0)
				var gc := Color("2f8a40").lerp(Color("8ad860"), r.randf())
				var l := r.randf_range(0.35, 0.6)
				var tip := Vector3(0.12 + 0.2 * cos(a), cos(a) * l * 0.75 - 0.12, sin(a) * l)
				g.leaf(Vector3(0.02, -0.2, 0), tip, Vector3(0, 0.05, 0.05), gc.darkened(0.3), gc)
		"boulder":
			var bc := Color("c8623c") if place.wall == "canyon" else Color("8a8a90")
			g.ball(Vector3(0.0, 0, 0), Vector3(0.30, 0.42, 0.58), bc, 8, 6, 0.22, 5 + v * 9)
			g.ball(Vector3(0.0, -0.25, 0.35), Vector3(0.22, 0.24, 0.3), bc.lightened(0.12), 7, 5, 0.25, 11 + v)
			if v == 1:
				g.ball(Vector3(0.02, 0.2, -0.4), Vector3(0.2, 0.2, 0.26), bc.darkened(0.12), 7, 5, 0.25, 21)
		"drybush":
			var r := _rng(kind, v)
			for k in 13:
				var a := r.randf_range(-1.3, 1.3)
				var l := r.randf_range(0.25, 0.5)
				var tip := Vector3(r.randf_range(0.1, 0.3), cos(a) * l - 0.1, sin(a) * l)
				g.tube(Vector3(0.0, -0.2, 0), tip, 0.016, 0.006, Color("8a6a3a"), 4, false)
				g.leaf(tip, tip + Vector3(0.05, 0.10, 0.03), Vector3(0, 0.02, 0.05), Color("a8a040"), Color("d8d060"))
		"ladder":
			for z in [-0.24, 0.24]:
				g.tube(Vector3(0.12, -1.35, z), Vector3(0.12, 1.35, z * 0.92), 0.04, 0.035, wood, 6)
			for k in 8:
				g.tube(Vector3(0.13, -1.15 + k * 0.33, -0.3), Vector3(0.13, -1.13 + k * 0.33, 0.3), 0.03, 0.03, wood.lightened(0.15), 6)
		"lantern":
			g.box(Vector3(0.02, 0.38, 0), Vector3(0.05, 0.16, 0.12), iron)
			g.tube(Vector3(0.0, 0.40, 0), Vector3(0.24, 0.40, 0), 0.025, 0.025, iron, 5)
			g.tube(Vector3(0.22, 0.40, 0), Vector3(0.22, 0.2, 0), 0.012, 0.012, iron, 4)
			g.tube(Vector3(0.22, 0.10, 0), Vector3(0.22, 0.22, 0), 0.17, 0.05, iron, 6, true, false)
			g.tube(Vector3(0.22, -0.16, 0), Vector3(0.22, 0.10, 0), 0.10, 0.13, Geo.glow(win, 0.95), 6, true, false)
			g.tube(Vector3(0.22, -0.21, 0), Vector3(0.22, -0.16, 0), 0.13, 0.12, iron, 6, true, false)
			for k in 6:
				var a := TAU * k / 6.0
				g.tube(Vector3(0.22 + cos(a) * 0.105, -0.16, sin(a) * 0.105), Vector3(0.22 + cos(a) * 0.135, 0.1, sin(a) * 0.135), 0.012, 0.012, iron, 3, false)
		"gear":   # turns (bouncy_ball_world.gd spins these round x)
			var gr := 0.62 if v == 0 else 0.42
			var gc := Color("d8a040") if v == 0 else Color("b86a3c")
			var teeth := 12 if v == 0 else 9
			g.tube(Vector3(0.05, 0, 0), Vector3(0.15, 0, 0), gr * 0.86, gr * 0.86, gc, 20)
			for k in teeth:
				var a := TAU * k / teeth
				g.box(Vector3(0.10, sin(a) * gr * 0.92, cos(a) * gr * 0.92), Vector3(0.10, gr * 0.24, gr * 0.24), gc.darkened(0.08), Basis(Vector3.RIGHT, -a))
			g.tube(Vector3(0.14, 0, 0), Vector3(0.17, 0, 0), gr * 0.66, gr * 0.64, gc.darkened(0.45), 20)
			for k in 5:
				var a := TAU * k / 5.0
				g.box(Vector3(0.17, sin(a) * gr * 0.34, cos(a) * gr * 0.34), Vector3(0.05, gr * 0.16, gr * 0.62), gc.lightened(0.1), Basis(Vector3.RIGHT, -a))
			g.tube(Vector3(0.12, 0, 0), Vector3(0.23, 0, 0), gr * 0.2, gr * 0.17, gc.lightened(0.25), 10)
		"clock":
			g.tube(Vector3(0.0, 0, 0), Vector3(0.12, 0, 0), 0.78, 0.74, Color("6a3c1c"), 24)
			g.tube(Vector3(0.12, 0, 0), Vector3(0.14, 0, 0), 0.68, 0.68, Geo.glow(Color("fff0cc"), 0.35), 24)
			g.ring(Vector3(0.13, 0, 0), Vector3.RIGHT, 0.71, 0.045, Color("f0c050"), 24, 5)
			for k in 12:
				var a := TAU * k / 12.0
				g.box(Vector3(0.15, sin(a) * 0.56, cos(a) * 0.56), Vector3(0.02, 0.05, 0.14 if k % 3 == 0 else 0.08), dark, Basis(Vector3.RIGHT, -a))
			for h in [[0.44, 0.045, 1.1 + v], [0.30, 0.07, 2.9 - v]]:
				g.box(Vector3(0.17, sin(h[2]) * h[0] * 0.45, cos(h[2]) * h[0] * 0.45), Vector3(0.02, h[1], h[0]), dark, Basis(Vector3.RIGHT, -h[2]))
			g.ball(Vector3(0.18, 0, 0), Vector3.ONE * 0.06, Color("f0c050"), 6, 4)
		"pipe":
			var pc := Color("b8703c") if place.wall == "brass" else Color("8a98a4")
			g.tube(Vector3(0.14, -0.9, -0.55), Vector3(0.14, 0.25, -0.55), 0.1, 0.1, pc, 8, false)
			g.ball(Vector3(0.14, 0.25, -0.55), Vector3.ONE * 0.13, pc.lightened(0.1), 8, 5)
			g.tube(Vector3(0.14, 0.25, -0.55), Vector3(0.14, 0.25, 0.55), 0.1, 0.1, pc, 8, false)
			g.ball(Vector3(0.14, 0.25, 0.55), Vector3.ONE * 0.13, pc.lightened(0.1), 8, 5)
			g.tube(Vector3(0.14, 0.25, 0.55), Vector3(0.14, 0.9, 0.55), 0.1, 0.1, pc, 8, false)
			g.tube(Vector3(0.14, -0.35, -0.55), Vector3(0.14, -0.25, -0.55), 0.14, 0.14, pc.darkened(0.2), 8)
			g.ring(Vector3(0.27, 0.25, 0), Vector3.RIGHT, 0.2, 0.028, Color("d8403a"), 12, 4)
			for k in 3:
				g.box(Vector3(0.27, 0.25, 0), Vector3(0.03, 0.03, 0.4), Color("d8403a"), Basis(Vector3.RIGHT, k * PI / 3))
			g.tube(Vector3(0.14, 0.25, 0), Vector3(0.27, 0.25, 0), 0.03, 0.03, iron, 5)
		"gauge":
			g.tube(Vector3(0.0, 0, 0), Vector3(0.12, 0, 0), 0.3, 0.28, Color("c8983c") if v == 0 else Color("8a98a8"), 16)
			g.tube(Vector3(0.12, 0, 0), Vector3(0.13, 0, 0), 0.23, 0.23, Geo.glow(Color("f8f4e0"), 0.25), 16)
			for k in 7:
				var a := lerpf(-0.6, PI + 0.6, k / 6.0)
				g.box(Vector3(0.137, sin(a) * 0.18, cos(a) * 0.18), Vector3(0.01, 0.018, 0.06), dark if k > 1 else Color("e03030"), Basis(Vector3.RIGHT, -a))
			g.box(Vector3(0.145, 0.05, 0.05), Vector3(0.012, 0.024, 0.2), Color("e03030"), Basis(Vector3.RIGHT, -0.8 - v))
		"neon":   # plain signs: an arrow, a star, waves
			var nc := [Color("ff4ad0"), Color("4af0ff")] if v == 0 else [Color("ffe04a"), Color("6aff7a")]
			g.box(Vector3(0.05, 0, 0), Vector3(0.08, 1.0, 1.2), Color("181830"))
			for y in [-0.46, 0.46]:
				g.tube(Vector3(0.12, y, -0.55), Vector3(0.12, y, 0.55), 0.028, 0.028, Geo.glow(nc[0], 1.0), 5)
			for z in [-0.56, 0.56]:
				g.tube(Vector3(0.12, -0.45, z), Vector3(0.12, 0.45, z), 0.028, 0.028, Geo.glow(nc[0], 1.0), 5)
			if v == 0:
				for k in 3:
					for s in [-1.0, 1.0]:
						g.tube(Vector3(0.12, -0.3 + k * 0.24, s * 0.28), Vector3(0.12, -0.08 + k * 0.24, 0), 0.03, 0.03, Geo.glow(nc[1], 1.0), 5)
			else:
				for k in 5:
					var a := -PI / 2 + TAU * k / 5.0
					var b := a + TAU * 2.0 / 5.0
					g.tube(Vector3(0.12, -sin(a) * 0.32, cos(a) * 0.32), Vector3(0.12, -sin(b) * 0.32, cos(b) * 0.32), 0.026, 0.026, Geo.glow(nc[1], 1.0), 5)
		"billboard":
			g.box(Vector3(0.10, 0, 0), Vector3(0.10, 1.1, 1.8), Color("20243c"))
			var bc := [Color("ff7a3a"), Color("ffd84a"), Color("3ac8ff")] if v == 0 else [Color("6a3ae0"), Color("ff5ab0"), Color("fff4a0")]
			g.box(Vector3(0.155, 0, 0), Vector3(0.02, 0.96, 1.66), Geo.glow(bc[0], 0.55))
			g.tube(Vector3(0.165, -0.05, 0.35), Vector3(0.175, -0.05, 0.35), 0.32, 0.32, Geo.glow(bc[1], 0.8), 18)
			for k in 3:
				g.box(Vector3(0.17, 0.25 - k * 0.22, -0.42), Vector3(0.012, 0.10, 0.6 - k * 0.12), Geo.glow(bc[2], 0.8))
			for z in [-0.6, 0.6]:
				g.box(Vector3(0.0, -0.4, z), Vector3(0.2, 0.08, 0.08), iron)
		"dish":
			g.tube(Vector3(0.0, -0.15, 0), Vector3(0.2, 0.0, 0), 0.05, 0.04, iron, 6)
			for k in 3:
				g.tube(Vector3(0.20 + k * 0.03, 0.02 + k * 0.012, 0), Vector3(0.23 + k * 0.03, 0.035 + k * 0.012, 0), 0.16 + k * 0.10, 0.26 + k * 0.09, Color("e8ecf4").darkened(k * 0.05), 14, k == 0)
			g.tube(Vector3(0.22, 0.03, 0), Vector3(0.40, 0.12, 0), 0.015, 0.015, iron, 4)
			g.ball(Vector3(0.40, 0.12, 0), Vector3.ONE * 0.045, Geo.glow(Color("ff4a4a"), 0.9), 6, 4)
		"icicles":
			var r := _rng(kind, v)
			g.ball(Vector3(0.02, 0.5, 0), Vector3(0.24, 0.16, 0.78), Color("ffffff"), 10, 5)
			for k in 11:
				var z := -0.66 + k * 0.132
				var l := r.randf_range(0.3, 1.0) * (1.0 - absf(z) * 0.5)
				var ic := Color("bfeaff").lerp(Color("eafaff"), r.randf())
				g.tube(Vector3(0.12, 0.45, z), Vector3(0.10, 0.45 - l, z), 0.065, 0.0, Geo.glow(ic, 0.12), 6, false)
		"libladder":
			g.tube(Vector3(0.14, 1.62, -0.5), Vector3(0.14, 1.62, 0.5), 0.035, 0.035, Color("e8b84a"), 6)
			for z in [-0.22, 0.22]:
				g.box(Vector3(0.17, 0, z), Vector3(0.07, 3.2, 0.07), Color("b87840"))
			for k in 10:
				g.box(Vector3(0.18, -1.42 + k * 0.31, 0), Vector3(0.09, 0.045, 0.44), Color("d89a58"))
		"painting":
			g.box(Vector3(0.04, 0, 0), Vector3(0.08, 1.4, 1.1), Color("e0a83c"))
			g.box(Vector3(0.075, 0, 0), Vector3(0.05, 1.24, 0.94), Color("8a5a20"))
			var pc := [Color("8ac8f0"), Color("4a9a5a"), Color("f0d880")] if v == 0 else [Color("f0a878"), Color("7a5ab0"), Color("fff0c8")]
			g.box(Vector3(0.095, 0.2, 0), Vector3(0.02, 0.76, 0.84), pc[0])
			g.box(Vector3(0.096, -0.36, 0), Vector3(0.02, 0.42, 0.84), pc[1])
			g.tube(Vector3(0.10, 0.3, 0.18), Vector3(0.11, 0.3, 0.18), 0.12, 0.12, pc[2], 12)
			g.tri(Vector3(0.112, -0.17, -0.38), Vector3(0.112, -0.17, 0.12), Vector3(0.112, 0.28, -0.14), pc[1].darkened(0.3), Vector3.RIGHT)
			g.tri(Vector3(0.114, -0.17, 0.0), Vector3(0.114, -0.17, 0.36), Vector3(0.114, 0.1, 0.18), pc[1].lightened(0.15), Vector3.RIGHT)
		"bookpile":
			var r := _rng(kind, v)
			g.box(Vector3(0.18, -0.36, 0), Vector3(0.36, 0.06, 0.8), Color("8a5630"))
			for k in 5:
				var bc: Color = [Color("8c2f39"), Color("2f5d8c"), Color("3f7a4a"), Color("c9943a"), Color("5a3a7a")][(k + v) % 5]
				var tw := r.randf_range(0.42, 0.6)
				g.box(Vector3(0.19, -0.27 + k * 0.115, r.randf_range(-0.05, 0.05)), Vector3(0.28, 0.105, tw), bc, Basis(Vector3.UP, r.randf_range(-0.2, 0.2)))
				g.box(Vector3(0.20, -0.27 + k * 0.115, 0.02), Vector3(0.28, 0.07, tw - 0.06), Color("f4e8cc"), Basis(Vector3.UP, r.randf_range(-0.05, 0.05)))
		"bust":
			var sc := Color("f0ece4") if place.wall == "books" else Color("f0c878")
			g.box(Vector3(0.16, -0.46, 0), Vector3(0.32, 0.14, 0.5), band)
			g.tube(Vector3(0.17, -0.4, 0), Vector3(0.17, -0.25, 0), 0.14, 0.09, sc, 10)
			g.ball(Vector3(0.17, -0.14, 0), Vector3(0.15, 0.17, 0.26), sc, 10, 6)
			g.tube(Vector3(0.17, -0.08, 0), Vector3(0.17, 0.12, 0), 0.075, 0.07, sc, 8)
			g.ball(Vector3(0.18, 0.24, 0), Vector3(0.15, 0.19, 0.14), sc, 10, 7)
			g.tube(Vector3(0.30, 0.25, 0), Vector3(0.37, 0.20, 0), 0.025, 0.035, sc, 5)
			g.ball(Vector3(0.14, 0.34, 0), Vector3(0.16, 0.13, 0.17), sc.darkened(0.08), 9, 5, 0.12, 4)
			if v == 1:
				g.ring(Vector3(0.16, 0.36, 0), Vector3.UP, 0.165, 0.028, Color("ffd048"), 12, 4)
		"lavafall":
			for k in 7:
				var y0 := 1.5 - k * 0.43
				var w0 := 0.16 + 0.09 * sin(k * 1.9 + v)
				var w1 := 0.16 + 0.09 * sin((k + 1) * 1.9 + v)
				var hc := Color("ff5a10").lerp(Color("ffd040"), 0.5 + 0.5 * sin(k * 2.3))
				g.quad(Vector3(0.10, y0 - 0.43, -w1), Vector3(0.10, y0 - 0.43, w1), Vector3(0.10, y0, w0), Vector3(0.10, y0, -w0), Geo.glow(hc, 0.95), Vector3.RIGHT)
				for s in [-1.0, 1.0]:
					g.ball(Vector3(0.04, y0 - 0.2, s * (w0 + 0.09)), Vector3(0.12, 0.26, 0.12), Color("3a262a"), 6, 4, 0.25, k * 3 + int(s))
			g.ball(Vector3(0.05, -1.45, 0), Vector3(0.2, 0.12, 0.36), Geo.glow(Color("ff8a20"), 0.9), 8, 4)
		"chain":
			for k in 13:
				g.ring(Vector3(0.09, 1.2 - k * 0.19, 0), Vector3.RIGHT if k % 2 == 0 else Vector3.BACK, 0.075, 0.022, Color("5a5a64") if v == 0 else Color("8a6a3a"), 7, 4)
			g.tube(Vector3(0.09, -1.24, 0), Vector3(0.09, -1.34, 0), 0.05, 0.12, iron, 8)
		"waterspout", "waterjet":
			var wc := Color("bfefff")
			g.tube(Vector3(-0.05, 1.05, 0), Vector3(0.24, 1.05, 0), 0.16, 0.16, Color("6a7a7c") if kind == "waterspout" else Color("98a4a8"), 10)
			g.tube(Vector3(0.24, 1.05, 0), Vector3(0.26, 1.05, 0), 0.19, 0.19, Color("8a9a9c"), 10)
			var blues := [Color("ffffff"), Color("7cc8ea"), Color("d4f4ff"), Color("58aedc"), Color("c0ecff"), Color("8ad4f0"), Color("ffffff")]
			for i in 7:   # a bundle of thin streams that spread as they fall
				var side := (i - 3) / 3.0
				var prev := Vector3(0.26, 1.02 + 0.05 * (1.0 - absf(side)), side * 0.10)
				for k in 6:
					var t := (k + 1) / 6.0
					var nx := Vector3(0.26 + (0.10 + 0.05 * (i % 3)) * sqrt(t), 1.02 - (1.9 + 0.22 * ((i * 5) % 4)) * t * t - 0.05 * t, side * (0.10 + 0.13 * t))
					g.tube(prev, nx, 0.045, 0.045 - 0.022 * t * t, Geo.glow(blues[i].darkened(0.06 * (k % 2)), 0.15), 5, false)
					prev = nx
				g.ball(prev, Vector3(0.05, 0.10, 0.05), Geo.glow(Color.WHITE, 0.15), 5, 4)
		"lolly":
			var lc: Color = [Color("ff5a9a"), Color("6ad0ff")][v]
			g.tube(Vector3(0.12, -0.75, 0), Vector3(0.12, 0.2, 0), 0.04, 0.04, Color("fffaf4"), 6)
			g.tube(Vector3(0.06, 0.32, 0), Vector3(0.18, 0.32, 0), 0.42, 0.42, lc, 22)
			for k in 22:   # the swirl
				var a := k * 0.62
				var b := (k + 1) * 0.62
				g.tube(Vector3(0.19, 0.32 + sin(a) * k * 0.0175, cos(a) * k * 0.0175), Vector3(0.19, 0.32 + sin(b) * (k + 1) * 0.0175, cos(b) * (k + 1) * 0.0175), 0.03, 0.03, Color("ffffff"), 4, false)
			g.ball(Vector3(0.14, -0.14, 0.13), Vector3(0.05, 0.09, 0.13), Color("ffd84a"), 6, 4)
			g.ball(Vector3(0.14, -0.14, -0.13), Vector3(0.05, 0.09, 0.13), Color("ffd84a"), 6, 4)
		"cane":
			for k in 12:
				var cc := Color("f03a50") if (k / 1) % 2 == 0 else Color.WHITE
				var p := []
				for q in [k, k + 1]:
					var t: float = q / 12.0
					if t < 0.6:
						p.append(Vector3(0.12, -0.75 + t * 1.9, -0.15))
					else:
						var a := (t - 0.6) / 0.4 * PI
						p.append(Vector3(0.12, 0.39 + sin(a) * 0.2, -0.15 + (1.0 - cos(a)) * 0.2))
				g.tube(p[0], p[1], 0.075, 0.075, cc, 8)
		"gumdrop":
			var gc: Color = [Color("8ae05a"), Color("b06aff")][v]
			g.ball(Vector3(0.0, 0, 0), Vector3(0.26, 0.24, 0.26), Geo.glow(gc, 0.18), 10, 7)
			var r := _rng(kind, v)
			for k in 14:
				var d := Vector3(r.randf_range(0.3, 1.0), r.randf_range(-0.8, 1.0), r.randf_range(-0.9, 0.9)).normalized()
				g.box(d * 0.255, Vector3.ONE * 0.022, Color.WHITE)
		"halfcolumn":
			var cc := Color("fffaf0") if place.wall == "marble" else (Color("ffe0a0") if place.wall == "temple" else Color("ffd870"))
			g.box(Vector3(0.12, -1.7, 0), Vector3(0.36, 0.2, 0.66), cc.darkened(0.12))
			g.tube(Vector3(0.05, -1.6, 0), Vector3(0.05, 1.45, 0), 0.25, 0.21, cc, 14, false)
			for k in 7:
				var a := lerpf(-1.3, 1.3, k / 6.0)
				g.tube(Vector3(0.05 + cos(a) * 0.245, -1.6, sin(a) * 0.245), Vector3(0.05 + cos(a) * 0.207, 1.45, sin(a) * 0.207), 0.018, 0.016, cc.darkened(0.22), 4, false)
			g.tube(Vector3(0.05, 1.4, 0), Vector3(0.05, 1.56, 0), 0.22, 0.32, band.lightened(0.1), 14)
			g.box(Vector3(0.12, 1.64, 0), Vector3(0.38, 0.16, 0.72), cc)
		"sundisc":
			var gc := Color("ffc83c")
			for k in 14:
				var a := TAU * k / 14.0
				var l := 0.2 if k % 2 == 0 else 0.12
				g.tube(Vector3(0.07, sin(a) * 0.36, cos(a) * 0.36), Vector3(0.05, sin(a) * (0.38 + l), cos(a) * (0.38 + l)), 0.055, 0.0, gc, 5, false)
			g.tube(Vector3(0.0, 0, 0), Vector3(0.13, 0, 0), 0.38, 0.34, gc, 20)
			g.tube(Vector3(0.13, 0, 0), Vector3(0.15, 0, 0), 0.25, 0.24, Geo.glow(Color("ff8a30") if v == 0 else Color("40c8e0"), 0.5), 16)
			g.ball(Vector3(0.15, 0, 0), Vector3(0.05, 0.1, 0.1), Color("fff0b0"), 8, 5)
		"porthole":
			g.tube(Vector3(0.0, 0, 0), Vector3(0.09, 0, 0), 0.44, 0.40, Color("b87a3a"), 18)
			g.tube(Vector3(0.09, 0, 0), Vector3(0.10, 0, 0), 0.30, 0.30, Geo.glow(win, 0.75) if v == 0 else Color("3a5a7a"), 16)
			g.ring(Vector3(0.10, 0, 0), Vector3.RIGHT, 0.33, 0.035, Color("e8b060"), 16, 4)
			for k in 8:
				var a := TAU * k / 8.0
				g.ball(Vector3(0.09, sin(a) * 0.375, cos(a) * 0.375), Vector3.ONE * 0.028, Color("ffe0a0"), 5, 3)
		"lifebuoy":
			for k in 8:
				g.ring(Vector3(0.10, 0, 0), Vector3.RIGHT, 0.32, 0.09, Color("f03a3a") if k % 2 == 0 else Color("fffaf0"), 3, 7, TAU / 8.0, TAU * k / 8.0)
			g.ring(Vector3(0.12, 0, 0), Vector3.RIGHT, 0.42, 0.016, Color("d8c8a0"), 14, 3)
		"rope":
			for k in 10:
				var t0 := k / 10.0
				var t1 := (k + 1) / 10.0
				g.tube(Vector3(0.09, 0.3 - sin(t0 * PI) * 0.55, -0.65 + t0 * 1.3), Vector3(0.09, 0.3 - sin(t1 * PI) * 0.55, -0.65 + t1 * 1.3), 0.035, 0.035, Color("d8b878") if k % 2 == 0 else Color("b8985a"), 5, false)
			for z in [-0.65, 0.65]:
				g.tube(Vector3(0.0, 0.3, z), Vector3(0.16, 0.3, z), 0.05, 0.05, iron, 6)
				g.ball(Vector3(0.16, 0.3, z), Vector3.ONE * 0.07, iron, 6, 4)
		"hatch":
			g.box(Vector3(0.03, 0, 0), Vector3(0.10, 1.35, 1.1), Color("4a5670"))
			g.box(Vector3(0.08, 0, 0), Vector3(0.06, 1.16, 0.9), Color("dfe6f2") if place.wall == "station" else Color("e8b030"))
			g.ring(Vector3(0.14, -0.05, 0), Vector3.RIGHT, 0.2, 0.03, Color("e84a3a"), 12, 4)
			for k in 2:
				g.box(Vector3(0.14, -0.05, 0), Vector3(0.03, 0.03, 0.4), Color("e84a3a"), Basis(Vector3.RIGHT, k * PI / 2))
			g.box(Vector3(0.115, 0.42, 0), Vector3(0.02, 0.12, 0.4), Geo.glow(win, 0.95))
			for y in [-0.52, 0.52]:
				for z in [-0.4, 0.4]:
					g.ball(Vector3(0.11, y, z), Vector3.ONE * 0.035, Color("8a94a8"), 5, 3)
		"warnsign":   # a yellow triangle
			for d in [[0.42, Color("20242c"), 0.04], [0.36, Color("ffc828"), 0.055]]:
				var rr: float = d[0]
				g.tube(Vector3(0.0, -0.05, 0), Vector3(d[2], -0.05, 0), rr, rr, d[1], 3, true, false)
			g.box(Vector3(0.07, 0.03, 0), Vector3(0.02, 0.22, 0.06), Color("20242c"))
			g.box(Vector3(0.07, -0.14, 0), Vector3(0.02, 0.06, 0.06), Color("20242c"))
		"gems":
			var r := _rng(kind, v)
			for k in 8:
				var a := r.randf_range(-1.2, 1.2)
				var l := r.randf_range(0.3, 0.72)
				var gc: Color = [Color("6af0ff"), Color("ff7af0"), Color("a88aff")][(k + v) % 3]
				var d := Vector3(r.randf_range(0.25, 0.5), cos(a), sin(a)).normalized()
				var w := r.randf_range(0.07, 0.12)
				g.tube(Vector3(0, -0.15, 0), Vector3(0, -0.15, 0) + d * l * 0.75, w * 0.8, w, Geo.glow(gc.darkened(0.25), 0.35), 6, false, false, Geo.glow(gc, 0.6))
				g.tube(Vector3(0, -0.15, 0) + d * l * 0.75, Vector3(0, -0.15, 0) + d * l, w, 0.0, Geo.glow(gc.lightened(0.3), 0.7), 6, false, false)
		"mushrooms":
			for m in [[0.0, -0.1, 0.36], [0.32, 0.22, 0.24], [-0.3, 0.14, 0.2]]:
				var cave: bool = place.wall == "crystal"
				var mc := Geo.glow(Color("4af0d0"), 0.6) if cave else (Color("e8483a") if v == 0 else Color("e8a03a"))
				var at := Vector3(0.10, m[1], m[0])
				g.tube(Vector3(0.0, m[1] - m[2] * 0.8, m[0]), at, m[2] * 0.2, m[2] * 0.24, Color("fff0d8"), 7)
				g.ball(at + Vector3(0.02, 0, 0), Vector3(minf(0.25, m[2] * 0.8), m[2] * 0.62, m[2]), mc, 12, 7)
				for k in 5:
					var a := lerpf(-1.0, 1.0, k / 4.0)
					g.ball(at + Vector3(minf(0.25, m[2] * 0.8) * 0.75, m[2] * (0.25 + 0.15 * (k % 2)), sin(a) * m[2] * 0.6), Vector3.ONE * m[2] * 0.11, Color("fff8ea"), 5, 3)
		"solar":
			g.tube(Vector3(0.0, 0, 0), Vector3(0.2, 0, 0), 0.07, 0.05, iron, 6)
			g.box(Vector3(0.2, 0, 0), Vector3(0.04, 0.9, 1.7), Color("c8d0e0"), Basis(Vector3.BACK, 0.12))
			for i in 4:
				for j in 2:
					g.box(Vector3(0.225 - (j - 0.5) * 0.05, -0.21 + j * 0.42, -0.62 + i * 0.41), Vector3(0.03, 0.38, 0.37), Color("2a4ac0") if (i + j) % 2 == 0 else Color("3a62e0"), Basis(Vector3.BACK, 0.12))
		"branch":
			var r := _rng(kind, v)
			var tip := Vector3(0.26, 0.28, 0.5 if v == 0 else -0.5)
			g.tube(Vector3(-0.1, -0.3, 0), tip * 0.6, 0.11, 0.07, Color("6a4428"), 7, false)
			g.tube(tip * 0.6, tip, 0.07, 0.03, Color("7a5230"), 6, false)
			for k in 22:
				var at := tip * r.randf_range(0.5, 1.1) + Vector3(r.randf_range(-0.06, 0.06), r.randf_range(-0.1, 0.24), r.randf_range(-0.22, 0.22))
				var gc := Color("4a9a34").lerp(Color("b0e050"), r.randf())
				g.leaf(at, at + Vector3(r.randf_range(0.02, 0.14), r.randf_range(-0.12, 0.14), r.randf_range(-0.2, 0.2)), Vector3(0.0, 0.05, 0.05), gc.darkened(0.2), gc)
		"treedoor":
			g.tube(Vector3(-0.02, 0.1, 0), Vector3(0.05, 0.1, 0), 0.46, 0.42, Color("5a3418"), 16)
			g.box(Vector3(0.02, -0.28, 0), Vector3(0.08, 0.8, 0.9), Color("5a3418"))
			var dc := Color("3a8a5a") if v == 0 else Color("b8483a")
			g.tube(Vector3(0.04, 0.1, 0), Vector3(0.08, 0.1, 0), 0.35, 0.35, dc, 16)
			g.box(Vector3(0.06, -0.28, 0), Vector3(0.04, 0.76, 0.7), dc)
			for z in [-0.17, 0.0, 0.17]:
				g.box(Vector3(0.085, -0.13, z), Vector3(0.01, 1.05, 0.02), dc.darkened(0.35))
			g.tube(Vector3(0.08, 0.15, 0), Vector3(0.095, 0.15, 0), 0.13, 0.13, Geo.glow(win, 0.9), 10)
			g.ball(Vector3(0.11, -0.25, 0.22), Vector3.ONE * 0.045, Color("ffd048"), 6, 4)
			g.box(Vector3(0.14, -0.70, 0), Vector3(0.28, 0.08, 0.9), Color("8a6a48"))
		"emptywindow":
			g.box(Vector3(0.0, 0, 0), Vector3(0.04, 1.2, 1.0), Color("2c3444"))
			for z in [-0.54, 0.54]:
				g.box(Vector3(0.04, 0, z), Vector3(0.12, 1.3, 0.10), Color("d8d4cc"))
			for y in [-0.64, 0.64]:
				g.box(Vector3(0.05, y, 0), Vector3(0.16, 0.12, 1.26), Color("d8d4cc"))
			if v == 0:
				for s in [-1.0, 1.0]:
					g.box(Vector3(0.06, 0, 0), Vector3(0.04, 1.5, 0.12), Color("d0a060"), Basis(Vector3.RIGHT, s * 0.68))
			else:
				g.quad(Vector3(0.05, -0.55, -0.45), Vector3(0.05, -0.55, 0.45), Vector3(0.05, 0.55, 0.45), Vector3(0.05, 0.55, -0.45), Color("9ad0e8"), Vector3.RIGHT)
				g.box(Vector3(0.06, 0, 0), Vector3(0.02, 0.05, 0.9), Color("ffffff"), Basis(Vector3.RIGHT, 0.7))
		"worklamp":
			g.tube(Vector3(0.0, -0.2, 0), Vector3(0.2, 0.0, 0), 0.03, 0.03, iron, 5)
			g.box(Vector3(0.22, 0.05, 0), Vector3(0.14, 0.32, 0.46), Color("f0b020"))
			g.box(Vector3(0.30, 0.04, 0), Vector3(0.03, 0.24, 0.38), Geo.glow(Color("fff6d0"), 1.0))
		"rebar":
			for k in 7:
				var z := -0.42 + k * 0.14
				g.tube(Vector3(0.0, 0.1 * sin(k * 2.0), z), Vector3(0.30, 0.1 * sin(k * 2.0) + 0.05 * cos(k * 3.0), z + 0.03), 0.022, 0.022, Color("a85a34"), 5)
			g.box(Vector3(0.0, 0, 0), Vector3(0.08, 0.5, 1.0), Color("8a8780"))
		"tarp":
			var tc := Color("2f78c8") if v == 0 else Color("e88a2a")
			for i in 12:   # cloth hanging in folds from two hooks, longer in the middle
				for j in 3:
					var p := func(a: int, b: int) -> Vector3:
						var u := a / 12.0
						return Vector3(0.09 + 0.05 * sin(a * 1.9 + b * 0.5), 0.8 - 0.16 * sin(u * PI) - b * (0.5 + 0.05 * sin(a * 0.9)), -0.75 + u * 1.5)
					g.quad(p.call(i, j + 1), p.call(i + 1, j + 1), p.call(i + 1, j), p.call(i, j), tc.darkened(0.16 + 0.16 * sin(i * 1.9 + 1.2)), Vector3(1.0, 0.0, 0.5 * cos(i * 1.9)))
			for z in [-0.75, 0.75]:
				g.ball(Vector3(0.12, 0.8, z), Vector3.ONE * 0.05, Color("d8d8d8"), 5, 3)
	return g

## Half rings start where the arch should: over the top.
static func _arc_from(_a: float) -> float:
	return PI

static func _rng(kind: String, v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + v * 977
	return r
