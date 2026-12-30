"""The Hunt (id sniper_hold): sculpts every animal from its measurements (hunt_species.py): hide, skeleton, and where the organs lie.

    python tools/hunt_beasts.py <work folder> [ids...]     sculpt (all, or some): <id>.bin + <id>.json + preview_<n>.png
    then tools/hunt_beasts.gd turns the .bin files into games/sniper_hold/beasts/*.res (fewer triangles, packed) and
    beasts.json (joints, hit shapes, organs).

A body is a smooth union of round cones and ellipsoids (a distance field), meshed with surface nets. The same shapes are the
hit shapes in the game, and bones and organs are placed from the same joints, so what the see-through view shows is what a
bullet meets. x = forward, y = up, z = the animal's right side. All self-made: no outside model is read.
"""
import json
import math
import os
import struct
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hunt_species as SP

BONES = ["root", "hips", "chest", "neck1", "neck2", "head", "tail1", "tail2",
	"fr1", "fr2", "fr3", "fl1", "fl2", "fl3", "hr1", "hr2", "hr3", "hl1", "hl2", "hl3"]
B = {n: i for i, n in enumerate(BONES)}


def v3(x, y, z=0.0):
	return np.array([x, y, z], float)


def unit(v):
	return v / max(1e-9, float(np.linalg.norm(v)))


def hexc(s):
	return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- distance field

class Ell:
	"""Ellipsoid turned by `a` about z."""
	def __init__(s, c, r, bone, a=0.0, k=.05):
		s.c, s.r, s.bone, s.a, s.k = np.array(c, float), np.array(r, float), bone, a, k

	def d(s, p):
		q = p - s.c
		if s.a:
			ca, sa = math.cos(s.a), math.sin(s.a)
			q = np.stack([q[..., 0] * ca + q[..., 1] * sa, -q[..., 0] * sa + q[..., 1] * ca, q[..., 2]], -1)
		k0 = np.linalg.norm(q / s.r, axis=-1)
		k1 = np.linalg.norm(q / (s.r * s.r), axis=-1)
		return np.where(k0 < 1e-6, -s.r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-9))

	def box(s):
		m = max(s.r)
		return s.c - m, s.c + m


class Cone:
	"""Round cone from a (radius ra) to b (rb); zs squeezes it sideways."""
	def __init__(s, a, b, ra, rb, bone, zs=1.0, k=.03):
		s.a, s.b, s.ra, s.rb, s.bone, s.zs, s.k = np.array(a, float), np.array(b, float), ra, rb, bone, zs, k

	def d(s, p):
		q = p - s.a
		ba = s.b - s.a
		if s.zs != 1.0:
			q = q * np.array([1, 1, 1.0 / s.zs])
			ba = ba * np.array([1, 1, 1.0 / s.zs])
		l2 = float(ba @ ba)
		t = np.clip((q @ ba) / max(l2, 1e-9), 0, 1)
		w = q - t[..., None] * ba
		return (np.linalg.norm(w, axis=-1) - (s.ra + (s.rb - s.ra) * t)) * min(1.0, s.zs)

	def box(s):
		m = max(s.ra, s.rb)
		return np.minimum(s.a, s.b) - m, np.maximum(s.a, s.b) + m


NEAR = .16                      # a shape is only looked at this close to it (further off it cannot matter)


def join(d, e, k):
	h = np.maximum(k - np.abs(d - e), 0) / k
	return np.minimum(d, e) - h * h * k * .25


def field(prims, p):
	d = np.ones(len(p))
	for q in prims:
		lo, hi = q.box()
		m = np.flatnonzero(((p > lo - NEAR) & (p < hi + NEAR)).all(1))
		if len(m):
			d[m] = join(d[m], q.d(p[m]), q.k)
	return d


def gradient(prims, p, e):
	g = np.zeros_like(p)
	for o in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
		o = np.array(o, float)
		g += o * field(prims, p + o * e * .577)[:, None]
	return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def surface_nets(prims, cell):
	lo = np.min([q.box()[0] for q in prims], 0) - cell * 3
	hi = np.max([q.box()[1] for q in prims], 0) + cell * 3
	n = np.ceil((hi - lo) / cell).astype(int) + 1
	ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
	F = np.ones(n)
	for q in prims:
		a, b = q.box()
		m = q.k + cell * 3
		i0 = np.maximum(((a - m - lo) / cell).astype(int), 0)
		i1 = np.minimum(((b + m - lo) / cell).astype(int) + 2, n)
		sl = tuple(slice(i0[i], i1[i]) for i in range(3))
		g = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing="ij"), -1)
		F[sl] = join(F[sl], q.d(g), q.k)
	S = F < 0
	c = [S[a:n[0] - 1 + a, b:n[1] - 1 + b, d:n[2] - 1 + d] for a in (0, 1) for b in (0, 1) for d in (0, 1)]
	cnt = sum(x.astype(np.int8) for x in c)
	cells = np.argwhere((cnt > 0) & (cnt < 8))
	idx = -np.ones(n - 1, np.int32)
	idx[tuple(cells.T)] = np.arange(len(cells))
	acc = np.zeros((len(cells), 3))
	num = np.zeros(len(cells))
	corner = [(a, b, d) for a in (0, 1) for b in (0, 1) for d in (0, 1)]
	for a in corner:
		for axis in range(3):
			if a[axis]:
				continue
			b = list(a)
			b[axis] = 1
			fa = F[tuple((cells + a).T)]
			fb = F[tuple((cells + b).T)]
			m = (fa < 0) != (fb < 0)
			t = fa[m] / (fa[m] - fb[m])
			q = np.tile(np.array(a, float), (int(m.sum()), 1))
			q[:, axis] = t
			acc[m] += q
			num[m] += 1
	V = lo + (cells + acc / num[:, None]) * cell
	T = []
	for axis in range(3):
		u, w = (axis + 1) % 3, (axis + 2) % 3
		sl0 = [slice(None)] * 3
		sl1 = [slice(None)] * 3
		sl0[axis] = slice(0, n[axis] - 1)
		sl1[axis] = slice(1, n[axis])
		s0, s1 = S[tuple(sl0)], S[tuple(sl1)]
		e = np.argwhere(s0 != s1)
		e = e[(e[:, u] > 0) & (e[:, w] > 0)]
		inside = s0[tuple(e.T)]
		def cellat(du, dw):
			q = e.copy()
			q[:, u] -= du
			q[:, w] -= dw
			return idx[tuple(q.T)]
		a, b, c2, d = cellat(1, 1), cellat(0, 1), cellat(0, 0), cellat(1, 0)
		q1 = np.stack([a, b, c2, a, c2, d], 1)
		q2 = np.stack([a, c2, b, a, d, c2], 1)
		T.append(np.where(inside[:, None], q1, q2).reshape(-1, 3))
	T = np.concatenate(T)
	T = T[(T >= 0).all(1)]
	for _ in range(2):
		d = field(prims, V)
		V = V - gradient(prims, V, cell * .4) * np.clip(d, -cell, cell)[:, None]
	N = gradient(prims, V, cell * .7)
	return V, N, T


# ---------------------------------------------------------------- tubes, leaves, balls (ears, horns, bones)

class Bag:
	def __init__(s):
		s.V, s.N, s.T, s.C, s.B = [], [], [], [], []
		s.n = 0

	def add(s, V, N, T, col, bone):
		V, N, T = np.asarray(V, float), np.asarray(N, float), np.asarray(T, int)
		# every triangle looks the way its normals do
		f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
		flip = (f * N[T].mean(1)).sum(1) < 0
		T = np.where(flip[:, None], T[:, [0, 2, 1]], T)
		s.V.append(V)
		s.N.append(N)
		s.T.append(T + s.n)
		col = np.asarray(col, float)
		s.C.append(np.tile(col, (len(V), 1)) if col.ndim == 1 else col)
		b = np.asarray(bone)
		s.B.append(np.full(len(V), int(b)) if b.ndim == 0 else b)
		s.n += len(V)

	def tube(s, P, R, col, bone, sides=6, flat=None, tipcol=None):
		"""P: points, R: radii. flat = (wide factor, direction of the wide side)."""
		P = np.asarray(P, float)
		m = len(P)
		R = np.broadcast_to(np.asarray(R, float), (m,)).copy()
		tan = np.gradient(P, axis=0)
		tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
		ref = v3(0, 0, 1) if flat is None else np.asarray(flat[1], float)
		if flat is None and abs(tan[0] @ ref) > .9:
			ref = v3(1, 0, 0)
		V, N, C = [], [], []
		u = ref - tan[0] * (ref @ tan[0])
		u = unit(u)
		wide = 1.0 if flat is None else flat[0]
		for i in range(m):
			u = unit(u - tan[i] * (u @ tan[i]))
			w = np.cross(tan[i], u)
			for j in range(sides):
				a = 2 * math.pi * j / sides
				n = u * math.cos(a) / wide + w * math.sin(a)
				V.append(P[i] + (u * math.cos(a) * wide + w * math.sin(a)) * R[i])
				N.append(unit(n))
				c = np.asarray(col, float)
				if tipcol is not None:
					c = c + (np.asarray(tipcol) - c) * (i / (m - 1)) ** 2
				C.append(c)
		T = []
		for i in range(m - 1):
			for j in range(sides):
				a, b = i * sides + j, i * sides + (j + 1) % sides
				T += [(a, b, b + sides), (a, b + sides, a + sides)]
		for end, i in ((-1, 0), (1, m - 1)):
			k = len(V)
			V.append(P[i] + tan[i] * end * R[i] * .5)
			N.append(tan[i] * end)
			C.append(C[i * sides])
			for j in range(sides):
				T.append((k, i * sides + j, i * sides + (j + 1) % sides))
		b = np.asarray(bone)
		if b.ndim:
			b = np.concatenate([np.repeat(b, sides), b[[0, -1]]])
		s.add(V, N, T, np.array(C), b)

	def ball(s, c, r, col, bone, n=6, a=0.0):
		c, r = np.asarray(c, float), np.broadcast_to(np.asarray(r, float), (3,))
		V, N, T = [], [], []
		ca, sa = math.cos(a), math.sin(a)
		for i in range(n + 1):
			t = math.pi * i / n
			for j in range(n * 2):
				p = 2 * math.pi * j / (n * 2)
				u = v3(math.sin(t) * math.cos(p), math.cos(t), math.sin(t) * math.sin(p))
				q, m = u * r, unit(u / r)
				V.append(c + v3(q[0] * ca - q[1] * sa, q[0] * sa + q[1] * ca, q[2]))
				N.append(v3(m[0] * ca - m[1] * sa, m[0] * sa + m[1] * ca, m[2]))
		w = n * 2
		for i in range(n):
			for j in range(w):
				a0, b0 = i * w + j, i * w + (j + 1) % w
				T += [(a0, b0, b0 + w), (a0, b0 + w, a0 + w)]
		s.add(V, N, T, col, bone)

	def leaf(s, base, axis, wide, normal, L, W, col, inner, bone, round_=0.0, cup=.35):
		"""An ear: both sides."""
		axis, normal = unit(axis), unit(normal)
		wide = unit(wide)
		nu, nv = 7, 5
		for side in (1, -1):
			V, C = [], []
			for i in range(nu + 1):
				t = i / nu
				w = (math.sin(math.pi * min(1.0, .16 + t * .84)) ** (.55 if round_ else .8)) * W
				if round_:
					w = W * math.sqrt(max(0.0, 1 - max(0.0, (t - .35) / .65) ** 2))
				for j in range(nv):
					q = (j / (nv - 1) - .5) * 2
					V.append(base + axis * t * L + wide * q * w - normal * (cup * w * (1 - q * q)) + normal * side * W * .05)
					k = (1 - abs(q)) * min(1.0, 2.2 * (1 - t) + .2)
					C.append(col + (inner - col) * (k if side > 0 else 0.0) if side > 0 else col)
			V = np.array(V)
			T = []
			for i in range(nu):
				for j in range(nv - 1):
					a = i * nv + j
					T += [(a, a + 1, a + nv + 1), (a, a + nv + 1, a + nv)]
			T = np.array(T)
			N = np.tile(normal * side, (len(V), 1)) + np.array([wide * ((j / (nv - 1) - .5) * 1.1 * side) for _ in range(nu + 1) for j in range(nv)])
			N /= np.linalg.norm(N, axis=1, keepdims=True)
			s.add(V, N, T, np.array(C), bone)

	def done(s):
		return np.concatenate(s.V), np.concatenate(s.N), np.concatenate(s.T), np.concatenate(s.C), np.concatenate(s.B)


# ---------------------------------------------------------------- one body

class Body:
	def __init__(s, sid):
		s.id = sid
		s.p = dict(SP.SPECIES[sid])
		s.h = s.p["h"]
		s.joints()
		s.shapes()

	def T(s, x, y, z=0.0):
		"""Torso point: turned about the rump for a body that stands up."""
		if not s.pitch:
			return v3(x, y, z)
		dx, dy = x - s.piv[0], y - s.piv[1]
		k = sstep(0.0, .35 * s.p["L"], dx + .1 * s.p["L"])
		a = s.pitch * float(k)
		return v3(s.piv[0] + dx * math.cos(a) - dy * math.sin(a), s.piv[1] + dx * math.sin(a) + dy * math.cos(a), z)

	def joints(s):
		p = s.p
		L, cd, hd, hh = p["L"], p["cd"], p["hd"], p["hh"]
		s.pitch = math.radians(p.get("pitch", 0))
		s.top = 1.0 if not s.pitch else hh
		s.piv = (-L / 2, hh - hd * .5)
		xs, xh = L / 2, -L / 2
		J = {}
		mid = s.T(0, s.top - cd * .35)
		J["root"] = J["hips"] = J["chest"] = mid
		zf, zh = p["cw"] * .33, p["hw"] * .34
		# front leg
		sh = s.T(xs + .03, s.top - cd * .62)
		if s.pitch:
			el = sh + v3(.01, -.11, .0)
			ca = el + v3(.10, -.05, 0)
			ho = ca + v3(.055, -.045, 0)
		else:
			ye = max(.30, 1.0 - cd * .98)
			el = v3(xs - .055, ye)
			ca = v3(xs - .005, ye * (.50 if not p["paw"] else .36))
			ho = v3(xs + .012, 0)
		# back leg
		hip = v3(xh + .05, hh - hd * .42)
		if s.pitch:
			kn = v3(xh + .30, .36)
			hk = v3(xh - .03, .13)
			toe = v3(xh + .30, .0)
		else:
			kn = v3(xh + .13, max(.36, hh - hd * 1.05))
			hk = v3(xh - .085, kn[1] * (.56 if not p["paw"] else .42))
			toe = v3(xh - .035, 0)
		if p.get("col"):
			el, ca, ho = v3(xs - .02, ye), v3(xs + .0, ye * .48), v3(xs, 0)
			kn, hk, toe = v3(xh + .08, .44), v3(xh + .0, .20), v3(xh + .02, 0)
		for side, sg in (("r", 1), ("l", -1)):
			for n, q, z in (("f1", sh, zf), ("f2", el, zf * .95), ("f3", ca, zf * .85), ("f4", ho, zf * .85),
					("h1", hip, zh), ("h2", kn, zh * 1.1), ("h3", hk, zh * .9), ("h4", toe, zh * .9)):
				J[n[0] + side + n[1]] = v3(q[0], q[1], z * sg)
		# neck and head
		n0 = s.T(xs - .02, s.top - cd * .30)
		na = math.radians(p["na"])
		C = n0 + v3(math.cos(na), math.sin(na)) * p["nl"]
		J["neck1"], J["neck2"], J["head"] = n0, n0 + (C - n0) * .5, C
		ha = math.radians(p["ha"])
		s.hd = v3(math.cos(ha), math.sin(ha))
		s.hu = v3(-math.sin(ha), math.cos(ha))
		s.nose = C + s.hd * p["hl"]
		# tail
		t0 = v3(xh - p["hd"] * (.34 if p["hd"] < .55 else .20), hh - hd * .22)
		ta = math.radians(p["ta"])
		if s.pitch:
			t0 = v3(xh - .04, hh - hd * .55)
		td = v3(-math.cos(ta), math.sin(ta))
		J["tail1"], J["tail2"] = t0, t0 + td * p["tl"] * .45
		s.tailend = t0 + td * p["tl"]
		if s.pitch:          # a kangaroo's tail bends down to the ground
			s.tailend = v3(J["tail2"][0] - p["tl"] * .55, p["tr"] * .5)
		s.J = J

	def shapes(s):
		p, J = s.p, s.J
		L, cd, cw, bd, bw, hd, hw, hh = (p[k] for k in ("L", "cd", "cw", "bd", "bw", "hd", "hw", "hh"))
		xs, xh, a = L / 2, -L / 2, s.pitch
		P = []
		tp = s.top
		# torso
		P.append(Ell(s.T(xs - .06 * L, tp - cd * .5), (.32 * L, cd * .5, cw * .5), B["chest"], a, .10))
		P.append(Ell(s.T(.06 * L, tp * .5 + hh * .5 - bd * .5 + .01, 0), (.44 * L, bd * .5, bw * .5), B["root"], a * .7, .10))
		P.append(Ell(s.T(xh + .06 * L, hh - hd * .5), (.27 * L, hd * .5, hw * .5), B["hips"], 0, .10))
		if p["hump"]:
			hx = p.get("hx", xs - .10)
			P.append(Ell(s.T(hx, tp - .03), (.20 if "hx" not in p else .15, p["hump"] + .03, cw * .30), B["chest"] if hx > .1 else B["root"], 0, .09))
		# neck
		nk = p["n0"], p["n1"]
		n0, C = J["neck1"], J["head"]
		nb = s.T(xs - .05, tp - cd * .42)
		m = n0 + (C - n0) * .5
		P.append(Cone(nb, m, nk[0], (nk[0] + nk[1]) * .5, B["neck1"], .74, .09))
		P.append(Cone(m, C, (nk[0] + nk[1]) * .5, nk[1], B["neck2"], .80, .05))
		if p["mane"]:
			q = p["mane"]
			up = unit(np.cross(v3(0, 0, 1), C - n0)) if (C - n0)[0] > 0 else v3(0, 1)
			if up[1] < 0:
				up = -up
			if p.get("crest"):
				P.append(Cone(nb + up * nk[0] * .8, C + up * (nk[1] * .7 + q), nk[0] * .3 + q, nk[1] * .4 + q, B["neck1"], .30, .02))
			else:
				P.append(Cone(nb - up * q * .3, m, nk[0] + q, (nk[0] + nk[1]) * .5 + q, B["neck1"], .80, .06))
				P.append(Cone(m, C - (C - n0) * .12, (nk[0] + nk[1]) * .5 + q, nk[1] + q * .8, B["neck2"], .86, .05))
		if p["beard"]:
			b = p["beard"]
			th = C + s.hd * p["hl"] * .25 - s.hu * nk[1] * .8
			P.append(Cone(th, th + v3(-.02, -b), .035 + b * .15, .012 + b * .06, B["head"], .7, .05))
		# head
		hr, mr, hl = p["hr"], p["mr"], p["hl"]
		cat = p["mr"] / p["hr"] > .52 and p["paw"]
		P.append(Ell(C + s.hd * hr * .25, (hr * 1.12, hr, hr * (.88 if not cat else 1.0)), B["head"], math.radians(p["ha"]), .04))
		P.append(Cone(C + s.hd * hr * .5 - s.hu * hr * .18, C + s.hd * (hl - mr), hr * .74, mr, B["head"], .82, .04))
		P.append(Cone(C + s.hd * hr * .2 - s.hu * hr * .55, C + s.hd * (hl - mr * 1.6) - s.hu * mr * .75, hr * .52, mr * .55, B["head"], .72, .03))
		if p.get("snout"):
			q = C + s.hd * (hl - mr * .6)
			P.append(Cone(q, q + v3(p["snout"] * .55, -p["snout"]), mr * .85, mr * .5, B["head"], .9, .03))
		if p.get("trunk"):
			q = [C + s.hd * (hl - mr * .8), C + v3(hl * 1.05, -.30), C + v3(hl * 1.0, -.52), C + v3(hl * 1.15, -.68), C + v3(hl * 1.55, -.74)]
			r = [.095, .066, .050, .042, .034]
			for i in range(4):
				P.append(Cone(q[i], q[i + 1], r[i], r[i + 1], B["head"], 1.0, .03))
			P.append(Ell(C + v3(-.02, .10), (.13, .10, .12), B["head"], 0, .05))
		# legs
		lr, lf, ft = p["lr"], p["lf"], p["foot"]
		for sd, sg in (("r", 1), ("l", -1)):
			f = [J["f%s%d" % (sd, i)] for i in (1, 2, 3, 4)]
			h = [J["h%s%d" % (sd, i)] for i in (1, 2, 3, 4)]
			fb = [B["f%s%d" % (sd, i)] for i in (1, 2, 3)]
			hb = [B["h%s%d" % (sd, i)] for i in (1, 2, 3)]
			if s.pitch:
				P.append(Cone(f[0], f[1], .046, .030, fb[0], 1, .03))
				P.append(Cone(f[1], f[2], .028, .018, fb[1], 1, .015))
				P.append(Cone(f[2], f[3], .020, .014, fb[2], 1, .01))
				P.append(Ell((h[0] + h[1]) * .5 + v3(-.02, .02, 0), (.21, .15, .075), hb[0], -.55, .05))
				P.append(Cone(h[1], h[2], .068, .034, hb[1], 1, .03))
				P.append(Cone(h[2] + v3(-.01, 0, 0), h[3] + v3(-.04, .028, 0), .034, .026, hb[2], 1, .02))
				P.append(Cone(h[3] + v3(-.04, .026, 0), h[3] + v3(.05, .018, 0), .026, .014, hb[2], 1, .02))
				continue
			sc = s.T(xs - .03, tp - cd * .42, cw * .30 * sg)
			P.append(Ell(sc, (.115 * (cd / .44), cd * .40, cw * .17), fb[0], -.25, .05))
			P.append(Cone(f[0], f[1], lr * 1.15, lr * .80, fb[0], .85, .05))
			P.append(Cone(f[1], f[2], lr * .78, lf * 1.28, fb[1], .9, .025))
			end = f[3] + v3(0, ft * 1.35 if not p["paw"] else ft * .8, 0)
			P.append(Cone(f[2], end, lf * 1.22, lf, fb[2], 1, .012))
			P.append(Ell((h[0] + h[1]) * .5 + v3(-.03, .03, -.01 * sg), (hd * .36, hd * .50, hw * .22), hb[0], .35, .06))
			P.append(Cone(h[0], h[1], lr * 1.35, lr * .95, hb[0], .8, .05))
			P.append(Cone(h[1], h[2], lr * .92, lf * 1.25, hb[1], .85, .03))
			hend = h[3] + v3(0, ft * 1.35 if not p["paw"] else ft * .8, 0)
			P.append(Cone(h[2], hend, lf * 1.35, lf * 1.05, hb[2], .95, .012))
			for q, e, bn in ((f[3], end, fb[2]), (h[3], hend, hb[2])):
				if p["paw"]:
					P.append(Ell(q + v3(ft * .55, ft * .62, 0), (ft * 1.35, ft * .62, ft * .85), bn, 0, .015))
				else:
					P.append(Cone(e, q + v3(ft * .45, ft * .42, 0), lf * 1.05, ft * .72, bn, .85, .012))
		# tail
		tm = J["tail2"]
		if p["tl"] > .04:
			tr = p["tr"]
			fat = 1.25 if p["paw"] and not s.pitch and tr > .05 else (.8 if not s.pitch else .72)
			P.append(Cone(J["tail1"], tm, tr * (.75 if fat > 1 else 1.0 if not s.pitch else 1.25), tr * fat, B["tail1"], 1, .03))
			P.append(Cone(tm, s.tailend, tr * fat, tr * (.30 if not s.pitch else .35), B["tail2"], 1, .02))
			if p["tuft"]:
				P.append(Cone(s.tailend + (tm - s.tailend) * .22, s.tailend, tr * 1.1 + .008, tr * 1.7 + .010, B["tail2"], 1, .02))
		s.prims = P

	# ------------------------------------------------ coat

	def weights(s, V):
		D = np.full((len(V), 20), 9.0)
		for q in s.prims:
			D[:, q.bone] = np.minimum(D[:, q.bone], q.d(V))
		# the trunk of the body bends in the middle: hips <-> chest by x
		t = np.minimum(np.minimum(D[:, 0], D[:, 1]), D[:, 2])
		L = s.p["L"]
		x = V[:, 0]
		if s.pitch:
			x = x + (V[:, 1] - s.J["root"][1]) * .5
		k = sstep(-.22 * L, .22 * L, x)
		D[:, 0], D[:, 1], D[:, 2] = 9.0, 9.0, 9.0
		m = np.minimum(D.min(1), t)
		W = np.exp(-np.clip(D - m[:, None], 0, 5) / .028)
		wt = np.exp(-np.clip(t - m, 0, 5) / .028)
		W[:, 1] = wt * (1 - k)
		W[:, 2] = wt * k
		W[W < .02] = 0
		o = np.argsort(-W, 1)[:, :4]
		w = np.take_along_axis(W, o, 1)
		w /= w.sum(1, keepdims=True)
		return o, w

	def paint(s, V, N, o, w):
		c = s.p["coat"]
		p = s.p
		col = {k: (hexc(v) if isinstance(v, str) and len(v) == 6 and k not in ("pat",) else None) for k, v in c.items()}
		out = np.tile(col["base"], (len(V), 1))

		def mix(mask, to):
			nonlocal out
			if to is None:
				return
			m = np.clip(mask, 0, 1)[:, None]
			out = out * (1 - m) + to * m
		W = np.zeros((len(V), 20))
		np.put_along_axis(W, o, w, 1)
		tor = W[:, 1] + W[:, 2]
		neck = W[:, 3] + W[:, 4]
		head = W[:, 5]
		J = s.J
		y = V[:, 1]
		mid = s.top - p["bd"] * .5
		wob = .03 * np.sin(V[:, 0] * 23) + .02 * np.sin(V[:, 0] * 51 + V[:, 2] * 30)
		if s.pitch:
			mix((tor + neck) * sstep(-.1, -.75, N[:, 1] * .5 - N[:, 0] * .75), col["belly"])
			mix((tor + neck) * sstep(.1, .7, N[:, 1] * .7 - N[:, 0] * .6), col["back"])
		else:
			mix((tor + neck * .6) * sstep(-.15, -.75, N[:, 1] + wob) * sstep(mid + .12, mid - .12, y), col["belly"])
			mix((tor + neck) * sstep(.35, .95, N[:, 1] + wob * 2), col["back"])
		if col["chest"] is not None:
			if c["pat"] == "panda":
				mix(sstep(p["L"] * .27, p["L"] * .36, V[:, 0]) * sstep(.62, .5, np.abs(V[:, 0] - .62)) * (1 - head) * sstep(J["head"][0] - .05, J["head"][0] - .16, V[:, 0]), col["chest"])
			else:
				mix((neck + W[:, 2] * .8) * sstep(.1, .75, N[:, 0] - N[:, 1] * .8), col["chest"])
		if p["mane"]:
			nd = unit(J["head"] - J["neck1"])
			t = (V - J["neck1"]) @ nd
			if p.get("crest"):
				up = np.abs(V[:, 2])
				mix(neck * sstep(.022 + p["mane"] * .3, .012, up) * sstep(.1, .6, N[:, 1] - N[:, 0] * .5 + (up < .012) * .6), col["mane"])
			else:
				mix(np.clip(neck * 1.5, 0, 1) * sstep(-.18, -.05, t) + W[:, 2] * sstep(p["L"] * .22, p["L"] * .42, V[:, 0]) * .8, col["mane"])
		low = sum(W[:, B[k]] for k in ("fr2", "fr3", "fl2", "fl3", "hr2", "hr3", "hl2", "hl3"))
		mix(np.clip(low * 1.15, 0, 1) * sstep(.60, .42, y), col["legs"])
		if col["rump"] is not None:
			r = np.linalg.norm((V - v3(-p["L"] / 2 - p["hd"] * .36, p["hh"] - p["hd"] * .40)) * v3(1, .85, 1.1), axis=1)
			mix(sstep(p["hd"] * .46, p["hd"] * .36, r + wob * .3) * (1 - low), col["rump"])
		tl = W[:, 6] + W[:, 7]
		mix(np.clip(tl * 1.4, 0, 1), col["tail"])
		if p.get("tip"):
			mix(sstep(.70, .82, ((V - J["tail1"]) @ unit(s.tailend - J["tail1"])) / p["tl"]) * tl, np.array([.95, .93, .9]))
		if p["tuft"]:
			mix(sstep(.70, .80, ((V - J["tail1"]) @ unit(s.tailend - J["tail1"])) / p["tl"]) * tl, hexc("1c1613"))
		# face
		q = V - J["head"]
		f = q @ s.hd / p["hl"]
		u = q @ s.hu / p["hr"]
		hh = np.clip(head * 1.6, 0, 1) * sstep(-.75, -.2, f * 2)
		mix(hh, col["face"])
		if c["pat"] == "mask":
			dark = sstep(.26, .16, np.abs(u - .15 - (.9 - f) * .25)) * sstep(.05, .2, f) * sstep(.95, .8, f)
			mix(hh * dark * sstep(.15, .5, np.abs(N[:, 2])), col["pc"])
		mix(hh * sstep(.58, .80, f + (-u) * .10), col["muzzle"])
		mix(hh * sstep(-.35, -.75, N[:, 1]) * .8 * sstep(1, .1, abs(0)), col["muzzle"])
		if c["pat"] == "panda":
			e = np.linalg.norm(q - (s.hd * p["hl"] * .36 + s.hu * p["hr"] * .28) - np.sign(V[:, 2])[:, None] * v3(0, 0, p["hr"] * .50), axis=1)
			mix(sstep(p["hr"] * .40, p["hr"] * .30, e) * hh, col["pc"])
		if p.get("trunk") is None and p.get("snout") is None:
			tip = np.linalg.norm(V - (J["head"] + s.hd * (p["hl"] - p["mr"] * .35) + s.hu * p["mr"] * .45), axis=1)
			mix(sstep(p["mr"] * .72, p["mr"] * .52, tip), col["nose"])
		if not p["paw"]:
			mix(sstep(p["foot"] * 1.15, p["foot"] * .95, y) * low, col["foot"])
		# where the shader may put its pattern
		mask = np.clip(tor + neck + tl * .8 + sum(W[:, B[k]] for k in ("fr1", "fl1", "hr1", "hl1")) + low, 0, 1)
		pat = c["pat"]
		if pat in ("stripes", "rosette", "spots", "zebra"):
			mask = np.clip(mask + hh * sstep(.62, .35, f), 0, 1)
			if pat != "zebra":
				mask *= 1 - .85 * sstep(-.2, -.8, N[:, 1])
		elif pat == "dots":
			mask = np.clip(tor + W[:, B["hr1"]] + W[:, B["hl1"]] + W[:, B["fr1"]] * .7 + W[:, B["fl1"]] * .7, 0, 1) * sstep(-.35, .1, N[:, 1])
		elif pat == "thin":
			mask = np.clip(tor + W[:, B["hr1"]] * .8 + W[:, B["hl1"]] * .8 + neck * .3, 0, 1) * sstep(-.5, -.1, N[:, 1])
		elif pat == "flank":
			mask = np.clip(tor + (W[:, B["hr1"]] + W[:, B["hl1"]]) * .6 + (W[:, B["fr1"]] + W[:, B["fl1"]]) * .6, 0, 1)
		elif pat == "patches":
			mask = np.clip(tor + neck + sum(W[:, B[k]] for k in ("fr1", "fl1", "hr1", "hl1", "fr2", "fl2", "hr2", "hl2")), 0, 1) * sstep(.16, .32, y)
		elif pat == "ringtail":
			mask = tl
		else:
			mask *= 0
		# soft shade where the body folds in on itself
		ao = np.zeros(len(V))
		for d in (.03, .07, .14):
			ao += np.clip(1 - (field(s.prims, V + N * d) / d), 0, 1) * .33
		out = out * (1 - .55 * np.clip(ao, 0, 1))[:, None]
		return np.concatenate([out, np.clip(mask, 0, 1)[:, None]], 1)

	# ------------------------------------------------ ears, eyes, horns

	def extras(s):
		p, J, c = s.p, s.J, s.p["coat"]
		bag = Bag()
		C, hr, hl = J["head"], p["hr"], p["hl"]
		hb = B["head"]
		eye = hexc(c["eye"])
		cat = p["mr"] / hr > .52 and p["paw"]
		for sg in (1, -1):
			at = C + s.hd * (hr * .72 if p["paw"] else hr * .80) + s.hu * hr * .30 + v3(0, 0, hr * (.62 if p["paw"] and not cat else .60 if cat else .70) * sg)
			# onto the skin
			for _ in range(4):
				d = field(s.prims, at[None])[0]
				g = gradient(s.prims, at[None], .004)[0]
				at = at - g * d
			r = max(.0075, hr * .125) if s.h > .5 else hr * .15
			bag.ball(at - g * r * .35, r, eye, hb, 5)
			bag.ball(at + g * r * .52 + v3(r * .2, r * .35, 0), r * .22, (.95, .95, .95), hb, 3)
			es = math.radians(p["es"])
			col, inn = hexc(c["ear"]), hexc(c["ear"]) * .45 + np.array([.62, .46, .40]) * .5
			if p.get("trunk"):
				base = C + v3(-.05, .04, .125 * sg)
				bag.leaf(base, v3(-.80, -.14, .55 * sg), v3(.05, 1, .10 * sg), v3(.5, 0, .85 * sg), p["el"], p["ew"], col, col * .92, hb, 1, .10)
			else:
				base = C + s.hu * hr * .62 + v3(-hr * .12, 0, hr * .50 * sg)
				ax = v3(-.18, math.cos(es), math.sin(es) * sg)
				if p["tl"] < .3 and p["el"] > .3 and s.h < .4:
					ax = v3(-.45, math.cos(es), math.sin(es) * sg)
				nr = unit(v3(1, .1, .55 * sg))
				nr = unit(nr - unit(ax) * (nr @ unit(ax)))
				bag.leaf(base, ax, np.cross(nr, unit(ax)), nr, p["el"], p["ew"], col, inn, hb, 1 if (p["paw"] and p["el"] < .13) else 0)
				if p.get("tufts"):
					e = base + unit(ax) * p["el"] * .92
					bag.tube([e, e + unit(ax) * .06], [.008, .002], (.08, .06, .05), hb, 4)
			if p.get("tusk"):
				t = p["tusk"]
				q = C + s.hd * (hl * .78) - s.hu * p["mr"] * .35 + v3(0, 0, p["mr"] * .75 * sg)
				P = [q + v3(t * .15 * math.sin(a * 1.5), t * (a - .15), t * (.25 + .55 * math.sin(a * 1.9)) * sg) for a in np.linspace(0, 1, 6)]
				bag.tube(P, np.linspace(.018, .004, 6) * (t / .12) ** .4, (.93, .89, .80), hb, 6)
		if p.get("horn"):
			s.horns(bag)
		return bag

	def horns(s, bag):
		p, C = s.p, s.J["head"]
		hr = p["hr"]
		kind, z = p["horn"][0], p["horn"][1]
		col = hexc(p["coat"]["horn"])
		tip = np.minimum(col * 1.5 + .12, 1)
		hb = B["head"]
		o = C + s.hu * hr * .80 + s.hd * hr * .10
		lin = np.linspace

		def tube(P, r0, r1, sides=7, flat=None, tc=None, pw=1.0):
			t = lin(0, 1, len(P))
			bag.tube(P, r0 + (r1 - r0) * t ** pw, col, hb, sides, flat, tip if tc is None else tc)
		for sg in (1, -1):
			b = o + v3(0, 0, hr * .42 * sg)
			if kind in ("antler", "roe"):
				n, sp = (p["horn"][2], p["horn"][3]) if kind == "antler" else (2, .35)
				def beam(t):
					return b + v3(z * (-.52 * math.sin(math.pi * min(1, t * 1.02)) + .10 * t), z * .92 * t ** .85, z * sp * .60 * math.sin(t * math.pi * .72) * sg)
				if kind == "roe":
					def beam(t):
						return b + v3(-z * .15 * t, z * t, z * .28 * math.sin(t * 2.2) * sg)
				r = .020 + z * .016
				tube([beam(t) for t in lin(0, 1, 11)], r, .006)
				for i in range(n - 1):
					t = .05 + .80 * (i / max(1, n - 1)) if kind == "antler" else (.45 + .27 * i)
					q = beam(t)
					ln = z * (.36 - .16 * t) if kind == "antler" else z * .28
					fw = 1 if kind == "antler" or i == 0 else -1
					tube([q + v3(ln * (.80 * a) * fw, ln * (.25 * a + .75 * a * a), ln * .12 * a * sg) for a in lin(0, 1, 5)], r * .72 * (1 - t * .45), .004, 5)
			elif kind == "rein":
				def beam(t):
					return b + v3(z * (-.62 * math.sin(math.pi * min(1, t * .95)) + .30 * t * t), z * (.95 * t ** 1.05), z * .50 * math.sin(t * math.pi * .62) * sg)
				tube([beam(t) for t in lin(0, 1, 12)], .030, .010)
				for t, ln in ((.03, .42), (.16, .30), (.55, -.16), (.80, .22), (.90, .22), (1.0, .20)):
					q = beam(t)
					tube([q + v3(ln * z * a, abs(ln) * z * (.35 * a + .5 * a * a), .02 * a * sg) for a in lin(0, 1, 5)], .020, .006, 5, (1.8, v3(0, 1, 0)))
			elif kind == "palm":
				d = v3(-.10, .22, 1.0 * sg)
				q = b + unit(d) * z * .30
				tube([b, (b + q) * .5 + v3(0, -.01, 0), q], .034, .034)
				up = v3(-.35, 1, .30 * sg)
				P = [q + unit(v3(-.30, .55, .75 * sg)) * z * .68 * a for a in lin(0, 1, 7)]
				w = np.array([.034, .085, .115, .125, .115, .085, .03]) * z / .62
				bag.tube(P, w * .16, col, hb, 8, (6.0, np.cross(unit(P[-1] - P[0]), unit(v3(.2, .8, -.55 * sg)))), tip)
				edge = np.cross(unit(P[-1] - P[0]), unit(v3(.2, .8, -.55 * sg)))
				for i, a in enumerate(lin(.12, 1.0, 7)):
					e = q + unit(v3(-.30, .55, .75 * sg)) * z * .68 * a
					for side in (1, -1):
						if side < 0 and i % 2:
							continue
						e2 = e + unit(edge) * side * float(np.interp(a, lin(0, 1, 7), w)) * .85
						dr = unit(unit(edge) * side + unit(up) * .9)
						tube([e2, e2 + dr * z * .10, e2 + dr * z * .17 + v3(0, z * .05, 0)], .017, .004, 5)
				q3 = b + unit(d) * z * .12
				tube([q3 + v3(z * .30 * a, z * .10 * a * a, z * .10 * a * sg) for a in lin(0, 1, 5)], .024, .005, 5)
			elif kind == "spike":
				tube([b + v3(-z * .30 * a, z * a, z * .10 * a * sg) for a in lin(0, 1, 5)], .020 + z * .03, .003)
			elif kind == "hook":
				P = [b + v3(z * .10 * a, z * a, z * .16 * a * sg) for a in lin(0, .75, 6)]
				P += [P[-1] + v3(-z * .24 * math.sin(a), z * .16 * math.sin(a) - z * .22 * (1 - math.cos(a)), 0) for a in lin(.5, 2.2, 5)]
				tube(P, .018, .004)
			elif kind == "ram":
				P = []
				for a in lin(0, 1, 18):
					th = math.radians(75 + 330 * a)
					r = z * (.46 - .10 * a)
					P.append(b + v3(-z * .40 + r * math.cos(math.radians(75)) * 0 + r * math.cos(th) + z * .28, r * math.sin(th) - z * .30, (z * .06 + z * .58 * a) * sg))
				P = [q - P[0] + b for q in P]
				tube(P, z * .17, z * .03, 9, None, None, 1.2)
			elif kind == "sweep":
				P = [b + v3(-z * (.10 * a + .75 * a * a), z * (.60 * math.sin(a * 2.0)), z * .95 * math.sin(a * 1.45) * sg) for a in lin(0, 1, 9)]
				tube(P, .044, .010)
			elif kind == "back":
				P = [b + v3(-z * .95 * math.sin(a * 1.5), z * .75 * math.sin(a * 2.3), z * .30 * a * sg) for a in lin(0, 1, 8)]
				tube(P, .040, .006, 7, (1.5, v3(1, 0, 0)))
			elif kind == "lyre":
				P = [b + v3(-z * .30 * math.sin(a * 2.6), z * a, z * .42 * math.sin(a * 2.5) * (1.0 - .25 * a) * sg) for a in lin(0, 1, 11)]
				tube(P, .024, .005)
			elif kind == "spiral":
				P = []
				for a in lin(0, 1, 26):
					th = a * math.pi * 4.6
					r = z * .085 * (1 - a * .35) * min(1, a * 5)
					P.append(b + v3(-z * .52 * a + r * math.sin(th), z * .84 * a, (z * .40 * a + r * math.cos(th)) * sg))
				tube(P, .036, .006, 7)
			elif kind == "bison":
				b2 = b + v3(-.02, -hr * .25, hr * .45 * sg)
				P = [b2 + v3(-z * .15 * a, z * (.95 * a * a - .05 * a), z * .75 * math.sin(a * 2.1) * sg) for a in lin(0, 1, 8)]
				tube(P, .036, .006)
			elif kind in ("boss", "gnu"):
				b2 = b + v3(0, .0, -hr * .30 * sg)
				if kind == "boss":
					P = [b2 + v3(-z * .10 * math.sin(a * 3), z * (.10 - .62 * math.sin(min(1, a * 1.25) * 2.3) + 1.02 * max(0, a - .45)), z * 1.05 * math.sin(a * 1.85) * sg) for a in lin(0, 1, 13)]
					bag.tube(P, np.interp(lin(0, 1, 13), [0, .18, .4, 1], [.075, .070, .046, .006]) * (z / .5) ** .3, col, hb, 9, (1.35, v3(1, 0, 0)), tip * .8)
				else:
					P = [b2 + v3(z * .12 * a, z * (.05 - .35 * math.sin(a * 2.6) + .95 * max(0, a - .35)), z * .88 * math.sin(a * 2.35) * sg) for a in lin(0, 1, 11)]
					tube(P, .044, .006)
			elif kind == "crescent":
				P = [b + v3(-z * (.18 * a + .62 * a * a), z * (.03 + .42 * a * a), z * .98 * math.sin(a * 1.75) * sg) for a in lin(0, 1, 11)]
				tube(P, .052, .008, 7, (1.5, v3(1, 0, 0)), None, .9)
			elif kind == "tusk":
				q = C + s.hd * p["hl"] * .75 + v3(0, -.03, p["mr"] * .85 * sg)
				P = [q + v3(z * (.12 * a + .80 * a * a), z * (-.62 * a + .52 * a * a), z * .18 * math.sin(a * 2.2) * sg) for a in lin(0, 1, 9)]
				bag.tube(P, lin(.026, .007, 9), col, hb, 8, None, col * .85)
			elif kind == "knob":
				tube([b, b + v3(-.006, z, .004 * sg)], .014, .013)
		if kind == "rhino":
			for f, l, r in ((.90, z, .062), (.60, z * .42, .052)):
				q = C + s.hd * p["hl"] * f + s.hu * p["mr"] * (.75 if f > .7 else 1.05)
				tube([q + s.hu * l * a - s.hd * l * (.34 * a * a - .10 * a) for a in lin(0, 1, 8)], r, .006, 9)

	# ------------------------------------------------ inside

	def skeleton(s):
		p, J = s.p, s.J
		bag = Bag()
		iv = np.array([.93, .88, .76])
		L, cd, cw, bd, hd, hh = (p[k] for k in ("L", "cd", "cw", "bd", "hd", "hh"))
		big = .30 + .70 * min(1.0, p["lf"] / .03)
		bo = lambda x: B["chest"] if x > 0 else B["hips"]

		def spine(x):
			t = (x + L / 2) / L
			return s.T(x, (hh * (1 - t) + s.top * t) - .085 - .03 * math.sin(math.pi * np.clip(t, 0, 1)))
		s.spine_pts = [spine(x) for x in np.linspace(-L / 2 - .02, L / 2 + .01, 9)]
		n = 19
		for i in range(n):
			x = -L / 2 - .02 + (L + .03) * i / (n - 1)
			q = spine(x)
			w = L / n * .40
			bag.ball(q, (w, .022, .022), iv, bo(x), 3)
			sp = .030 + (.075 + p["hump"] * .8 if p.get("hx") is None else .05) * math.exp(-((x - L * .36) / (.17 * L)) ** 2)
			up = s.T(x - .025, 0) - s.T(x, 0)
			d = unit(v3(-.3, 1)) if not s.pitch else unit(v3(-.3 - math.sin(s.pitch * .7), math.cos(s.pitch * .7)))
			bag.tube([q, q + d * (sp + .02)], [.010, .006], iv * .97, bo(x), 4, (1.7, v3(1, 0, 0)))
		# neck
		a, C = J["neck1"], J["head"]
		st = spine(L / 2 + .01)
		for i in range(7):
			t = (i + .5) / 7
			q = st * (1 - t) ** 2 + 2 * t * (1 - t) * (a * .5 + (a + C) * .25) + C * t * t
			r = .030 * big * (1.15 - .3 * t)
			bag.ball(q, (p["nl"] / 7 * .50, r, r), iv, B["neck1"] if t < .5 else B["neck2"], 4, math.radians(p["na"]))
		# tail
		if p["tl"] > .1:
			t0, t1, t2 = spine(-L / 2), J["tail2"], s.tailend
			for i in range(10):
				t = i / 10
				q = t0 * (1 - t) ** 2 + 2 * t * (1 - t) * t1 + (t2 + (t1 - t2) * .1) * t * t
				bag.ball(q, (.020 + p["tl"] * .02, .012 * (1.2 - t), .012 * (1.2 - t)), iv, B["tail1"] if t < .5 else B["tail2"], 3, math.radians(-p["ta"]))
		# ribs: hoops just inside the chest
		nr = 13
		c0, r0 = s.prims[0], s.prims[1]
		s.ribs = []
		for i in range(nr):
			x = L * .42 - i * (L * .56 / (nr - 1))
			top = spine(x)
			yb = s.top - cd * (.90 if i < 8 else .90 - (i - 7) * .085)
			half = cw * .43 * math.sqrt(max(.2, 1 - ((x - L * .30) / (L * .62)) ** 2)) * (1.0 if i > 2 else .72 + .1 * i)
			for sg in (1, -1):
				P = []
				for u in np.linspace(0, 1, 9):
					th = u * math.pi * (.94 if i < 8 else .74)
					y0 = (hh * (.5 - x / L) + s.top * (.5 + x / L)) - .085
					y = y0 + (yb - y0) * (1 - math.cos(th)) / 2
					P.append(s.T(x - .05 * math.sin(th) * (1 + i * .05) - .015 * i * u * .4, y, half * math.sin(th) * sg))
				bag.tube(P, np.linspace(.0115, .0085, 9) * (.8 + .3 * big), iv, np.array([bo(x)] * 9), 5, (1.5, v3(1, 0, 0)))
				if sg > 0:
					s.ribs.append([q.tolist() for q in P])
		bag.tube([s.T(L * .42, s.top - cd * .84), s.T(L * .25, s.top - cd * .91), s.T(L * .02, s.top - cd * .90)], [.012, .014, .010], iv, B["chest"], 5)

		def bone(a0, b0, r, bn, knob=1.6):
			d = b0 - a0
			t = np.array([0, .07, .16, .5, .84, .93, 1])
			bag.tube([a0 + d * k for k in t], np.array([.75 * knob, knob, 1.05, .85, 1.05, knob, .75 * knob]) * r, iv, bn, 7)
		for sd, sg in (("r", 1), ("l", -1)):
			f = [J["f%s%d" % (sd, i)] for i in (1, 2, 3, 4)]
			h = [J["h%s%d" % (sd, i)] for i in (1, 2, 3, 4)]
			fb = [B["f%s%d" % (sd, i)] for i in (1, 2, 3)]
			hb = [B["h%s%d" % (sd, i)] for i in (1, 2, 3)]
			lr, lf, ft = p["lr"], p["lf"], p["foot"]
			sc = s.T(L / 2 - .11, s.top - .045, cw * .27 * sg)
			bag.tube([sc, sc * .5 + f[0] * .5, f[0]], np.array([.058, .036, .014]) * (cd / .44), iv, fb[0], 8, (1, v3(1, 0, 0)) if 0 else (.0 + 1, v3(1, 0, 0)))
			bone(f[0], f[1], lr * .34, fb[0])
			bone(f[1], f[2], max(lf * .50, lr * .22), fb[1])
			bag.tube([f[1] + v3(-lr * .55, .025, 0), f[1] * .45 + f[2] * .55 + v3(-lr * .30, 0, 0), f[2]], [lr * .20, lr * .13, lr * .08], iv, fb[1], 5)
			foot = f[3] + v3(0, ft * .9, 0) if not s.pitch else f[3]
			bone(f[2], foot, lf * .52, fb[2], 1.45)
			sac = spine(-L / 2 + .06)
			bag.tube([sac + v3(.03, .0, .02 * sg), (sac + h[0]) * .5 + v3(0, .02, .012 * sg), h[0], h[0] + v3(-hd * .33, -.02, -.02 * sg)], np.array([.036, .024, .028, .018]) * (hd / .38), iv, B["hips"], 7, (1.4, v3(0, 1, 0)))
			bone(h[0], h[1], lr * .38, hb[0])
			bone(h[1], h[2], lr * .29, hb[1])
			bag.ball(h[1] + v3(lr * .55, .01, 0), lr * .22, iv, hb[1], 4)
			hf = h[3] + v3(0, ft * .9, 0) if not s.pitch else h[3] + v3(0, .02, 0)
			bone(h[2], hf, lf * .56, hb[2], 1.45)
			bag.ball(h[2] + v3(-lf * .8, lf * .5, 0), (lf * .8, lf * .55, lf * .5), iv, hb[2], 4, .6)
			for q, e, bn in ((f[3], foot, fb[2]), (h[3], hf, hb[2])):
				if s.pitch:
					continue
				ex = ft * (1.7 if p["paw"] else .6)
				for k in ((-1, 1) if not p["paw"] else (-1.2, -.4, .4, 1.2)):
					bag.tube([e, q + v3(ex * .5, ft * .45, k * ft * .30), q + v3(ex, ft * .22, k * ft * .34)], [lf * .34, lf * .30, lf * .16], iv, bn, 4)
		# skull
		hr, mr, hl = p["hr"], p["mr"], p["hl"]
		sk = [Ell(C + s.hd * hr * .15 + s.hu * hr * .05, (hr * .92, hr * .74, hr * .64), B["head"], math.radians(p["ha"]), hr * .3),
			Cone(C + s.hd * hr * .5, C + s.hd * (hl - mr * .9), hr * .48, mr * .60, B["head"], .72, hr * .35)]
		for sg in (1, -1):
			sk.append(Cone(C + s.hd * hr * .0 - s.hu * hr * .25 + v3(0, 0, hr * .60 * sg), C + s.hd * hr * 1.05 - s.hu * hr * .10 + v3(0, 0, hr * .52 * sg), hr * .13, hr * .15, B["head"], 1, hr * .15))
		V, N, T = surface_nets(sk, hr / 7.5)
		eyes = C + s.hd * hr * .74 + s.hu * hr * .22
		d = np.minimum(np.linalg.norm(V - eyes - v3(0, 0, hr * .50), axis=1), np.linalg.norm(V - eyes + v3(0, 0, hr * .50), axis=1))
		nz = np.linalg.norm(V - (C + s.hd * (hl - mr * .55) + s.hu * mr * .25), axis=1)
		dk = np.clip(sstep(hr * .30, hr * .20, d) + sstep(mr * .55, mr * .35, nz), 0, 1)
		V = V - N * (sstep(hr * .32, hr * .12, d) * hr * .16)[:, None]
		bag.add(V, N, T, iv * (1 - .82 * dk[:, None]), B["head"])
		for sg in (1, -1):
			bag.tube([C - s.hu * hr * .25 - s.hd * hr * .10 + v3(0, 0, hr * .52 * sg), C - s.hu * hr * .92 + s.hd * hr * .05 + v3(0, 0, hr * .46 * sg),
				C + s.hd * hl * .55 - s.hu * (mr * .8 + hr * .20) + v3(0, 0, mr * .55 * sg), C + s.hd * (hl - mr * .6) - s.hu * mr * .85 + v3(0, 0, mr * .15 * sg)],
				np.array([.12, .16, .13, .08]) * hr, iv * .97, B["head"], 6, (1.6, s.hu))
			for t in np.linspace(.42, .92, 7):
				q = C + s.hd * hl * t - s.hu * (mr * .42) + v3(0, 0, (mr * .55 + (1 - t) * hr * .25) * sg)
				ln = mr * (.75 if (p["paw"] and .82 < t < .9) else .36)
				bag.tube([q, q - s.hu * ln], [mr * .16, mr * .08], (.98, .96, .90), B["head"], 4)
		return bag

	def organs(s):
		"""name -> [centre, radii, turn about z, bone]; the shapes themselves are hunt_organs()."""
		p, J = s.p, s.J
		L, cd, cw, bd, bw, hh = (p[k] for k in ("L", "cd", "cw", "bd", "bw", "hh"))
		tp = s.top
		O = {}

		def put(n, x, y, r, a=0.0, z=0.0):
			O[n] = [s.T(x, y, z).tolist(), [float(q) for q in r], a + s.pitch * (1 if x > 0 else .5), B["chest"] if x > -.02 * L else B["hips"]]
		put("lung_r", L * .22, tp - cd * .47, (L * .215, cd * .30, cw * .185), -.10, cw * .205)
		put("lung_l", L * .22, tp - cd * .47, (L * .215, cd * .30, cw * .185), -.10, -cw * .205)
		put("heart", L * .30, tp - cd * .70, (cd * .150, cd * .175, cw * .19), .25, -cw * .03)
		put("liver", -L * .015, tp - cd * .56, (L * .070, cd * .27, cw * .33), .22, cw * .05)
		y1 = (tp + hh) * .5
		put("stomach", -L * .165, y1 - bd * .60, (L * .125, bd * .29, bw * .30), .0, -bw * .08)
		put("guts", -L * .34, hh - p["hd"] * .56, (L * .125, p["hd"] * .27, p["hw"] * .30), .0, .0)
		put("kidney_r", -L * .10, y1 - bd * .20, (L * .050, bd * .075, bw * .085), .0, bw * .15)
		put("kidney_l", -L * .17, y1 - bd * .20, (L * .050, bd * .075, bw * .085), .0, -bw * .15)
		C, hr = J["head"], p["hr"]
		O["brain"] = [(C + s.hd * hr * .10 + s.hu * hr * .12).tolist(), [hr * .62, hr * .46, hr * .46], math.radians(p["ha"]), B["head"]]
		return O


# ---------------------------------------------------------------- the organs' own shapes (unit size: they fill -1..1)

def hunt_organs():
	out = {}
	rnd = np.random.default_rng(4)

	def make(name, prims, col, cell=.085, bump=0.0, freq=6.0, extra=None):
		V, N, T = surface_nets(prims, cell)
		c = np.tile(hexc(col), (len(V), 1))
		if bump:
			w = np.sin(V[:, 0] * freq * 1.3 + 3 * np.sin(V[:, 1] * freq * .7)) * np.sin(V[:, 1] * freq + 2.5 * np.sin(V[:, 2] * freq * .8)) * np.sin(V[:, 2] * freq * 1.1 + 1)
			V = V + N * (w * bump)[:, None]
			c = c * (1 + np.clip(w, -1, 1) * bump * 6)[:, None]
		if extra:
			c = extra(V, N, c)
		out[name] = (V, N, T, np.clip(c, 0, 1))
	E, K = Ell, Cone
	# heart: a cone, point down and back, with the great vessels on top
	h = [E((0, .05, 0), (.62, .60, .62), 0, 0, .3), K((0, 0, 0), (-.18, -.72, 0), .56, .22, 0, 1, .3),
		E((.34, .42, .30), (.36, .32, .32), 0, 0, .12), E((-.34, .42, -.26), (.36, .32, .32), 0, 0, .12),
		K((.05, .45, 0), (.08, .92, 0), .20, .17, 0, 1, .06), K((.08, .92, 0), (-.42, 1.0, 0), .17, .13, 0, 1, .06), K((-.30, .45, .25), (-.38, .92, .35), .13, .11, 0, 1, .05)]
	def hc(V, N, c):
		up = sstep(.50, .66, V[:, 1])[:, None]
		c = c * (1 - up) + hexc("d8584a") * up
		g = np.abs(np.sin(V[:, 0] * 2.2 + V[:, 1] * 1.4 + .4))
		return c * (.72 + .28 * sstep(.02, .22, g))[:, None]
	make("heart", h, "b3202a", .075, extra=hc)
	l = [E((.12, .0, 0), (.88, .90, .72), 0, 0, .2), E((-.55, -.30, 0), (.50, .62, .55), 0, 0, .25), E((.52, .35, -.05), (.46, .55, .52), 0, 0, .2)]
	def lc(V, N, c):
		g = np.minimum(np.abs(V[:, 0] * .8 + V[:, 1] * .35 + .30), np.abs(V[:, 0] * .8 - V[:, 1] * .25 - .42))
		return c * (.62 + .38 * sstep(.0, .09, g))[:, None]
	make("lung", l, "e88f98", .085, .012, 15.0, lc)
	li = [E((.05, .25, 0), (.60, .70, .92), 0, 0, .25), E((-.15, -.42, .42), (.62, .52, .50), 0, 0, .15), E((-.10, -.38, -.40), (.55, .50, .48), 0, 0, .12), E((-.42, -.5, .1), (.2, .28, .18), 0, 0, .05)]
	def lic(V, N, c):
		g = sstep(.30, .18, np.linalg.norm((V - v3(-.46, -.52, .1)) * v3(1, .8, 1.2), axis=1))[:, None]
		return c * (1 - g) + hexc("5f8a35") * g
	make("liver", li, "7a2a20", .085, extra=lic)
	st = [E((.05, .10, 0), (.82, .80, .85), 0, 0, .15), E((-.42, -.42, .15), (.52, .50, .62), 0, 0, .10), E((.55, -.42, .15), (.40, .42, .50), 0, 0, .08)]
	make("stomach", st, "c9a27a", .09, .02, 7.0)
	bag = Bag()
	t = np.linspace(0, 1, 120)
	P = np.stack([np.sin(t * 34) * .62 * (.75 + .25 * np.cos(t * 9)), .78 - 1.56 * t + .10 * np.cos(t * 34), np.cos(t * 17) * .62], 1)
	bag.tube(P, .17, hexc("d79a86"), 0, 7)
	V, N, T, c, _ = bag.done()
	c = c * (.80 + .20 * np.abs(np.sin(np.arange(len(V)) * .22)))[:, None]
	out["guts"] = (V, N, T, c)
	make("kidney", [E((0, .15, 0), (.95, .62, .72), 0, 0, .1), K((-.55, -.1, 0), (-.7, -.4, 0), .38, .30, 0, 1, .2), K((.55, -.1, 0), (.7, -.4, 0), .38, .30, 0, 1, .2)], "8a3228", .11)
	br = [E((0, .05, .40), (.92, .78, .50), 0, 0, .04), E((0, .05, -.40), (.92, .78, .50), 0, 0, .04), E((-.72, -.45, 0), (.36, .34, .50), 0, 0, .05)]
	make("brain", br, "e6b0a4", .075, .05, 11.0)
	return out


# ---------------------------------------------------------------- files and pictures

def write_mesh(f, V, N, T, C, UV, O, W):
	f.write(struct.pack("<ii", len(V), len(T)))
	f.write(np.asarray(V, "<f4").tobytes())
	f.write(np.asarray(N, "<f4").tobytes())
	C = np.asarray(C)
	if C.shape[1] == 3:
		C = np.concatenate([C, np.zeros((len(C), 1))], 1)
	f.write((np.clip(C, 0, 1) * 255 + .5).astype(np.uint8).tobytes())
	f.write(np.asarray(UV, "<f4").tobytes())
	f.write(np.asarray(O, np.uint8).tobytes())
	f.write(np.asarray(W, "<f4").tobytes())
	f.write(np.asarray(T, "<i4").tobytes())


def splat(size, sets, box):
	"""A quick side view: every triangle's points as dots with depth. sets: [(V, N, C, see-through)]"""
	w, h = size
	img = np.full((h, w, 3), .55)
	z = np.full((h, w), -9.0)
	(x0, y0), sc = box
	lt = unit(v3(.35, .75, .55))
	for V, N, T, C, th in sets:
		A = [V[T].mean(1)] + [V[T[:, i]] * .6 + V[T].mean(1) * .4 for i in range(3)] + [V]
		n = np.concatenate([N[T].mean(1)] * 4 + [N])
		c = np.concatenate([C[T].mean(1)] * 4 + [C])[:, :3]
		p = np.concatenate(A)
		sx = ((p[:, 0] - x0) * sc).astype(int)
		sy = (h - 1 - (p[:, 1] - y0) * sc).astype(int)
		ok = (sx >= 0) & (sx < w - 1) & (sy >= 0) & (sy < h - 1) & (n[:, 2] > -.2)
		o = np.argsort(p[ok, 2])
		sx, sy, d = sx[ok][o], sy[ok][o], p[ok, 2][o]
		sh = c[ok][o] * (.45 + .65 * np.clip(n[ok][o] @ lt, 0, 1))[:, None]
		for ax, ay in ((0, 0), (1, 0), (0, 1), (1, 1)):
			tz = z[sy + ay, sx + ax]
			m = d >= tz - 1e-4
			if th:
				img[sy[m] + ay, sx[m] + ax] = img[sy[m] + ay, sx[m] + ax] * .75 + sh[m] * .25
			else:
				img[sy[m] + ay, sx[m] + ax] = sh[m]
				z[sy[m] + ay, sx[m] + ax] = d[m]
	return Image.fromarray((np.clip(img, 0, 1) ** .9 * 255).astype(np.uint8))


def place_organ(sh, o):
	V, N, T, C = sh
	c, r, a = np.array(o[0]), np.array(o[1]), o[2]
	q = V * r
	n = N / r
	n /= np.linalg.norm(n, axis=1, keepdims=True)
	R = np.array([[math.cos(a), math.sin(a), 0], [-math.sin(a), math.cos(a), 0], [0, 0, 1]])
	return q @ R + c, n @ R, T, C


def sculpt(job):
	sid, out = job
	b = Body(sid)
	p = b.p
	cell = min(.0165, max(.0125, p["lf"] * .62))
	V, N, T = surface_nets(b.prims, cell)
	o, w = b.weights(V)
	C = b.paint(V, N, o, w)
	UV = np.concatenate([V, C[:, 3:4]], 1)
	ex = b.extras()
	eV, eN, eT, eC, eB = ex.done()
	sk = b.skeleton()
	kV, kN, kT, kC, kB = sk.done()
	h = b.h
	one = lambda bn: (np.stack([bn] + [np.zeros_like(bn)] * 3, 1), np.tile([1., 0, 0, 0], (len(bn), 1)))
	with open(os.path.join(out, sid + ".bin"), "wb") as f:
		write_mesh(f, V * h, N, T, C, UV, o, w)
		write_mesh(f, eV * h, eN, eT, eC, np.concatenate([eV, np.zeros((len(eV), 1))], 1), *one(eB))
		write_mesh(f, kV * h, kN, kT, kC, np.concatenate([kV, np.zeros((len(kV), 1))], 1), *one(kB))
	rd = lambda v: [round(float(x), 4) for x in v]
	hit = []
	for q in b.prims:
		if isinstance(q, Ell):
			hit.append([0, q.bone] + rd(q.c * h) + rd(q.r * h) + [round(q.a, 3)])
		else:
			hit.append([1, q.bone] + rd(q.a * h) + rd(q.b * h) + [round(q.ra * h, 4), round(q.rb * h, 4), q.zs])
	org = b.organs()
	J = b.J
	names = {"fr1": "fr1", "fr2": "fr2", "fr3": "fr3", "fl1": "fl1", "fl2": "fl2", "fl3": "fl3"}
	info = {"h": h, "L": p["L"], "paw": p["paw"], "roo": 1 if b.pitch else 0,
		"joints": [rd(J[n] * h) for n in BONES],
		"feet": [rd(J[n] * h) for n in ("fr4", "fl4", "hr4", "hl4")], "nose": rd(b.nose * h),
		"hit": hit, "spine": [rd(q * h) for q in b.spine_pts],
		"organs": {k: [rd(np.array(v[0]) * h), rd(np.array(v[1]) * h), round(v[2], 3), v[3]] for k, v in org.items()},
		"pat": p["coat"]["pat"], "pc": p["coat"]["pc"], "ps": p["coat"]["ps"],
		"belly": round(b.top - p["bd"], 3), "top": b.top,
		"lo": rd(V.min(0) * h), "hi": rd(np.maximum(V.max(0), eV.max(0)) * h)}
	json.dump(info, open(os.path.join(out, sid + ".json"), "w"), separators=(",", ":"))
	# picture: hide, then bones and organs through a thin hide
	lo = np.minimum(V.min(0), eV.min(0))
	hi = np.maximum(V.max(0), eV.max(0))
	sz = (400, 330)
	sc = min((sz[0] - 20) / (hi[0] - lo[0]), (sz[1] - 34) / (hi[1] - lo[1]))
	box = ((lo[0] - (sz[0] / sc - (hi[0] - lo[0])) / 2, lo[1] - 8 / sc), sc)
	im1 = splat(sz, [(V, N, T, C, 0), (eV, eN, eT, eC, 0)], box)
	inner = [place_organ(ORG["lung" if k[:4] == "lung" else "kidney" if k[:4] == "kidn" else k], v) + (0,) for k, v in org.items()]
	im2 = splat(sz, inner + [(kV, kN, kT, kC, 0), (V, N, T, C, 1)], box)
	im = Image.new("RGB", (sz[0], sz[1] * 2))
	im.paste(im1, (0, 0))
	im.paste(im2, (0, sz[1]))
	ImageDraw.Draw(im).text((6, 4), "%s  h %.2f m  %d tri + %d + %d bone" % (sid, h, len(T), len(eT), len(kT)), fill=(255, 255, 0))
	im.save(os.path.join(out, sid + ".png"))
	return sid, len(T)


ORG = {}


def _init():
	global ORG
	ORG = hunt_organs()


def main():
	out = sys.argv[1]
	os.makedirs(out, exist_ok=True)
	ids = sys.argv[2:] or list(SP.SPECIES)
	_init()
	with open(os.path.join(out, "_organs.bin"), "wb") as f:
		for n in ("heart", "lung", "liver", "stomach", "guts", "kidney", "brain"):
			V, N, T, C = ORG[n]
			write_mesh(f, V, N, T, C, np.concatenate([V, np.zeros((len(V), 1))], 1), np.zeros((len(V), 4)), np.tile([1., 0, 0, 0], (len(V), 1)))
	with Pool(2, _init) as pool:
		for sid, n in pool.imap_unordered(sculpt, [(i, out) for i in ids]):
			print(sid, n, flush=True)
	for k in range(0, len(ids), 8):
		part = ids[k:k + 8]
		sheet = Image.new("RGB", (1600, 1320), (40, 40, 40))
		for i, sid in enumerate(part):
			sheet.paste(Image.open(os.path.join(out, sid + ".png")), ((i % 4) * 400, (i // 4) * 660))
		sheet.save(os.path.join(out, "preview_%d.png" % (k // 8)))


if __name__ == "__main__":
	main()
